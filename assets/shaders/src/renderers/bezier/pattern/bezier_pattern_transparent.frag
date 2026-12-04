#version 460 core
#extension GL_GOOGLE_include_directive : require
#define TRANSPARENT_WEIGHTED_ONLY
#define PATTERNED
#include "../../color_output.glsl"

#define BEZIER_DISCARD alpha > 0.7
#include "../bezier_fragment.glsl"
