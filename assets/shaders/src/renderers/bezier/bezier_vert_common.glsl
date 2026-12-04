#ifndef BEZIER_VERT_COMMON
#define BEZIER_VERT_COMMON
#extension GL_GOOGLE_include_directive : require
#include "./bezier_common.glsl"

restrict readonly layout(std430, binding = 0) buffer CubicBuffer { mat3x4 cubics[]; };
restrict readonly layout(std430, binding = 1) buffer ColorBuffer { uvec2 curve_colors[]; };
restrict readonly layout(std430, binding = 2) buffer StyleBuffer { uint styles[]; };
#ifdef PATTERNED
restrict readonly layout(std430, binding = 3) buffer LocalArcBuffer    { float local_arcs[]; };
restrict readonly layout(std430, binding = 5) buffer ChainOffsetBuffer { float chain_offsets[]; };
#endif

noperspective layout(location = 0) out vec4  sdf_out;
noperspective layout(location = 1) out vec3  color_out;
flat          layout(location = 2) out vec4  begin_pos_rad_out;
flat          layout(location = 3) out vec4  end_pos_rad_out;
#ifdef PATTERNED
flat          layout(location = 4) out uint  joined_out;
flat          layout(location = 5) out float arc_begin_out;
flat          layout(location = 6) out vec2  arc_shear_out;
#endif

bool clip_segment(inout vec4 start, inout vec4 end, out float t0, out float t1) {
    t0 = 0.0;
    t1 = 1.0;
    if (isnan(start.x) || isnan(end.x)) return false;

    vec4 side_start = get_side_dist(start), side_end = get_side_dist(end);
    vec2 depth_start = get_depth_dist(start), depth_end = get_depth_dist(end);

    if (any(lessThan(min(side_start, side_end), vec4(0.0))) || any(lessThan(min(depth_start, depth_end), vec2(0.0)))) {
        if (any(lessThan(max(side_start, side_end), vec4(0.0))) || any(lessThan(max(depth_start, depth_end), vec2(0.0)))) return false;

        vec4 side_delta = side_end - side_start;
        vec4 side_t = -side_start / side_delta;
        vec4 side_t0 = mix(vec4(0.0), side_t, greaterThan(side_delta, vec4(0.0)));
        vec4 side_t1 = mix(vec4(1.0), side_t, lessThan(side_delta, vec4(0.0)));
        t0 = max(0.0, max(max(side_t0.x, side_t0.y), max(side_t0.z, side_t0.w)));
        t1 = min(1.0, min(min(side_t1.x, side_t1.y), min(side_t1.z, side_t1.w)));

        vec2 depth_delta = depth_end - depth_start;
        vec2 depth_t = -depth_start / depth_delta;
        vec2 depth_t0 = mix(vec2(0.0), depth_t, greaterThan(depth_delta, vec2(0.0)));
        vec2 depth_t1 = mix(vec2(1.0), depth_t, lessThan(depth_delta, vec2(0.0)));
        t0 = max(t0, max(depth_t0.x, depth_t0.y));
        t1 = min(t1, min(depth_t1.x, depth_t1.y));

        if (t0 >= t1) return false;

        vec4 start0 = start, end0 = end;
        start = mix(start0, end0, t0);
        end = mix(start0, end0, t1);
    }
    return true;
}

void pull_in_front(inout vec4 neighbor, vec4 corner) {
    vec2 neighbor_depth = get_depth_dist(neighbor);
    if (min(neighbor_depth.x, neighbor_depth.y) < 0.0) {
        vec2 to_corner = get_depth_dist(corner) - neighbor_depth;
        vec2 t_plane = -neighbor_depth / to_corner;
        float pull = max(0.0, max(to_corner.x > 0.0 ? t_plane.x : 0.0, to_corner.y > 0.0 ? t_plane.y : 0.0));
        if (pull > 0.0) neighbor = mix(neighbor, corner, pull);
    }
}

vec3 neighbor_before(mat3x4 cubic, uint curve_index, uint j, bool has_prev) {
    if (has_prev && j == 0u) return eval(cubics[curve_index - 1u], get_t(BEZIER_SEGMENTS - 1u));
    return eval(cubic, get_t(max(j, 1u) - 1u));
}

vec3 neighbor_after(mat3x4 cubic, uint curve_index, uint j, bool has_next) {
    if (has_next && j + 1u == BEZIER_SEGMENTS) return eval(cubics[curve_index + 1u], get_t(1u));
    return eval(cubic, get_t(min(j + 2u, BEZIER_SEGMENTS)));
}

bool inner_miter_overlaps(float cos_turn, float length_ab, float length_cb, float half_width) {
    if (cos_turn <= -0.9996) return true;
    float l = half_width * sqrt((1.0 - cos_turn) / (1.0 + cos_turn));
    return l > length_ab + half_width || l > length_cb + half_width;
}

void calc_offset_arc(uint vertex_id, vec2 corner, vec2 prev_corner, vec2 next_corner, float half_width) {
    if (isnan(next_corner.x)) next_corner = prev_corner;

    float next_length = distance(next_corner, corner);
    float current_length = distance(corner, prev_corner);
    vec2 dir_out = (next_corner - corner) / next_length;
    vec2 dir_in = (corner - prev_corner) / current_length;

    vec2 right_out = vec2(dir_out.y, -dir_out.x);
    vec2 right_in = vec2(dir_in.y, -dir_in.x);

    float cos_turn = dot(dir_out, dir_in);
    bool overlaps = inner_miter_overlaps(cos_turn, next_length, current_length, half_width);

    bool inner_vertex = vertex_id < 4u && (dot(right_out, dir_in) < 0.0) == (vertex_id == 0u || vertex_id == 3u);
    if (overlaps && current_length < next_length && inner_vertex) vertex_id ^= 1u;
    float side_sign = (vertex_id == 1u || vertex_id == 2u) ? -1.0 : 1.0;

    vec2 offset;
    if (overlaps) {
        offset = dir_in + side_sign * right_in;
    } else if (cos_turn >= 0.0) {
        offset = side_sign * ((right_out + right_in) / (1.0 + cos_turn));
    } else {
        bool inner_on_right = dot(right_out, dir_in) < 0.0;
        bool vertex_on_right = vertex_id == 0u || vertex_id == 3u;
        if (vertex_id == 4u || vertex_on_right != inner_on_right) {
            float tan_quarter = sqrt(0.5 - 0.5 * cos_turn) / (1.0 + sqrt(0.5 + 0.5 * cos_turn));
            bool on_neighbor_edge = vertex_id >= 4u;
            vec2 edge_normal = on_neighbor_edge ? right_out : right_in;
            vec2 edge_dir = on_neighbor_edge ? -dir_out : dir_in;
            offset = (inner_on_right ? -edge_normal : edge_normal) + tan_quarter * edge_dir;
        } else {
            vec2 miter_right = (right_out + right_in) / (1.0 + cos_turn);
            offset = inner_on_right ? miter_right : -miter_right;
        }
    }

    float arc = dot(offset, dir_in) * -half_width;
    if (vertex_id >= 2u) arc = current_length - arc;

    sdf_out.x = vertex_id == 4u ? dot(offset, right_in) * -half_width
                                : ((vertex_id & 1u) == 0u ? half_width : -half_width);
    sdf_out.y = arc;
    sdf_out.zw = vec2(half_width, current_length);
    gl_Position.xy = fma((2.0 * half_width) / resolution(), offset, gl_Position.xy);
}

#ifdef PATTERNED
vec2 safe_direction(vec2 from, vec2 to) {
    vec2 delta = to - from;
    float len = length(delta);
    return len > 1e-6 ? delta / len : vec2(0.0);
}

float joint_shear(vec2 lateral_dir, vec2 dir, vec2 neighbor_dir) {
    const float BISECTOR_MIN_COS = 1e-3;
    const float MAX_ARC_SHEAR = 8.0;
    float denom = 1.0 + dot(neighbor_dir, dir);
    if (!(denom > BISECTOR_MIN_COS)) return 0.0;
    return clamp(dot(lateral_dir, neighbor_dir) / denom, -MAX_ARC_SHEAR, MAX_ARC_SHEAR);
}
#endif

void bezier_vertex_main() {
    uint vertex_id = uint(gl_VertexID);
    bool near_side = vertex_id < 2u;

    uint instance = uint(gl_BaseInstance + gl_InstanceID);
    uint curve_index = instance / BEZIER_SEGMENTS;
    uint j = instance - curve_index * BEZIER_SEGMENTS;

    uint style = styles[curve_index];
    bool has_prev = j > 0u || (style & BEZIER_JOINED_PREV) != 0u;
    bool has_next = j + 1u < BEZIER_SEGMENTS || (style & BEZIER_JOINED_NEXT) != 0u;
    bool has_neighbor = near_side ? has_prev : has_next;

    mat3x4 cubic = cubics[curve_index];
    float t_start = get_t(j);
    float t_end = get_t(j + 1u);
    vec3 start_world = eval(cubic, t_start);
    vec3 end_world = eval(cubic, t_end);

    vec3 before_world = neighbor_before(cubic, curve_index, j, has_prev);
    vec3 after_world = neighbor_after(cubic, curve_index, j, has_next);
    vec3 neighbor_world = near_side ? before_world : after_world;

    vec4 start_clip = VP * vec4(start_world, 1.0);
    vec4 end_clip = VP * vec4(end_world, 1.0);
#ifdef PATTERNED
    vec4 measured_start_clip = clip_to_near(start_clip, end_clip);
#endif

    float t0, t1;
    if (!clip_segment(start_clip, end_clip, t0, t1)) {
        gl_Position = vec4(0.0 / 0.0);
        return;
    }

    vec4 corner_clip = near_side ? start_clip : end_clip;
    vec4 other_clip = near_side ? end_clip : start_clip;
    bool end_kept = near_side ? t0 == 0.0 : t1 == 1.0;
    vec4 neighbor_clip = (has_neighbor && end_kept) ? VP * vec4(neighbor_world, 1.0) : other_clip;
    pull_in_front(neighbor_clip, corner_clip);

    float half_width = get_half_width(style);

    uvec2 colors = curve_colors[curve_index];
    color_out = mix(unpackUnorm4x8(colors.x), unpackUnorm4x8(colors.y), mix(t_start, t_end, near_side ? t0 : t1)).rgb;

    float radius_conversion = 2.0 / P[0][0] * half_width / width();
    begin_pos_rad_out = vec4(mix(start_world, end_world, t0), start_clip.w * radius_conversion);
    end_pos_rad_out   = vec4(mix(start_world, end_world, t1), end_clip.w * radius_conversion);

    vec2 start_px = to_pixels(start_clip);
    vec2 end_px = to_pixels(end_clip);

#ifdef PATTERNED
    arc_begin_out = chain_offsets[curve_index] + local_arcs[curve_index * BEZIER_SAMPLES + j]
                  + distance(to_pixels(measured_start_clip), start_px);
    joined_out = (has_prev ? 1u : 0u) | (has_next ? 2u : 0u);

    {
        vec4 before_clip = (has_prev && t0 == 0.0) ? VP * vec4(before_world, 1.0) : end_clip;
        vec4 after_clip = (has_next && t1 == 1.0) ? VP * vec4(after_world, 1.0) : start_clip;
        pull_in_front(before_clip, start_clip);
        pull_in_front(after_clip, end_clip);
        vec2 segment_dir = safe_direction(start_px, end_px);
        vec2 lateral_dir = vec2(-segment_dir.y, segment_dir.x);
        arc_shear_out = vec2(joint_shear(lateral_dir, segment_dir, safe_direction(to_pixels(before_clip), start_px)),
                             joint_shear(lateral_dir, segment_dir, safe_direction(end_px, to_pixels(after_clip))));
    }
#endif

    gl_Position = vec4(near_side ? start_clip.xyz / start_clip.w : end_clip.xyz / end_clip.w, 1.0);
    calc_offset_arc(vertex_id, near_side ? start_px : end_px, near_side ? end_px : start_px,
                    to_pixels(neighbor_clip), half_width);
}

#endif
