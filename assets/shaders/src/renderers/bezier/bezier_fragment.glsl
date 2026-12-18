#ifndef BEZIER_FRAGMENT
#define BEZIER_FRAGMENT
#extension GL_GOOGLE_include_directive : require
#include "../line/line_helpers.glsl"

noperspective layout(location = 0) in vec4  sdf_in;
noperspective layout(location = 1) in vec3  color_in;
flat          layout(location = 2) in vec4  begin_pos_rad_in;
flat          layout(location = 3) in vec4  end_pos_rad_in;

#ifdef PATTERNED
flat          layout(location = 4) in uint  joined_in;
flat          layout(location = 5) in float arc_begin_in;
flat          layout(location = 6) in vec2  arc_shear_in;

layout(constant_id = 2) const float REVERSED = 1.0;

float bisector_arc(float local_arc, float lateral, float segment_length, float half_width, vec2 arc_shear) {
    vec2 band = half_width * abs(arc_shear);
    float want = band.x + band.y;
    float allow = segment_length * 0.8;
    band *= want > allow ? allow / max(want, 1e-6) : 1.0;

    float ramp = max(segment_length - band.x - band.y, 1e-3);
    float w = clamp((local_arc - band.x) / ramp, 0.0, 1.0);
    return local_arc + lateral * mix(arc_shear.x, arc_shear.y, w);
}
#endif

float bezier_distance() {
#ifdef PATTERNED
    float total_distance = arc_begin_in + bisector_arc(sdf_in.y, sdf_in.x, sdf_in.w, sdf_in.z, arc_shear_in);
    float arc_lo = (joined_in & 1u) != 0u ? arc_begin_in : -1e30;
    float arc_hi = (joined_in & 2u) != 0u ? arc_begin_in + sdf_in.w : 1e30;
    total_distance = REVERSED * clamp(total_distance, arc_lo, arc_hi);
    return pattern(sdf_in, total_distance);
#else
    return rounding(sdf_in);
#endif
}

void main() {
    float d = bezier_distance();
    float alpha = 1.0 - smoothstep(max(-0.4 * sdf_in.z, -4.0), 0.0, d);
    alpha = alpha >= 0.9 ? 1.0 : alpha;

    if (d > 0.0 || BEZIER_DISCARD) discard;

    vec4 normal_depth = get_normal_depth(begin_pos_rad_in, end_pos_rad_in);
    gl_FragDepth = normal_depth.w;

    vec4 color = get_color(vec4(color_in, alpha), normal_depth.xyz);
    WRITE_COLOR(color, 0, normal_depth.w)
}

#endif
