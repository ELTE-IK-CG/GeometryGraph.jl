#ifndef BEZIER_COMMON
#define BEZIER_COMMON

const uint BEZIER_SAMPLES  = 32u;
const uint BEZIER_SEGMENTS = BEZIER_SAMPLES - 1u;

const uint BEZIER_JOINED_PREV = 0x80u;
const uint BEZIER_JOINED_NEXT = 0x40u;

vec3 eval(mat3x4 c, float t) {
    float s = 1.0 - t;
    float st3 = 3.0 * s * t;
    return vec4(s * s * s, st3 * s, st3 * t, t * t * t) * c;
}

float get_t(uint sample_in_curve) {
    return float(sample_in_curve) / float(BEZIER_SEGMENTS);
}

float get_half_width(uint style) { return float(style >> 24) * 0.25; }

vec4 get_side_dist(vec4 p)  { return vec4(p.x, -p.x, p.y, -p.y) + p.w; }
vec2 get_depth_dist(vec4 p) { return vec2(p.z, -p.z) + p.w; }
float get_near_dist(vec4 p) { return p.w + p.z; }

vec4 clip_to_near(vec4 p, vec4 other) {
    float d = get_near_dist(p);
    return d < 0.0 ? mix(p, other, d / (d - get_near_dist(other))) : p;
}

vec2 to_pixels(vec4 clip) { return fma(clip.xy / clip.w, vec2(0.5), vec2(0.5)) * resolution(); }

float screen_length(vec4 p0, vec4 p1) {
    if (isnan(p0.x) || isnan(p1.x)) return 0.0;
    if (get_near_dist(p0) < 0.0 && get_near_dist(p1) < 0.0) return 0.0;
    float d = distance(to_pixels(clip_to_near(p0, p1)), to_pixels(clip_to_near(p1, p0)));
    return isnan(d) || isinf(d) ? 0.0 : d;
}

#endif
