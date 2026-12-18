#version 460 core
#extension GL_GOOGLE_include_directive : require
#define PATTERNED
#include "../../../common_data.glsl"
#include "../bezier_vert_common.glsl"

void main() {
    bezier_vertex_main();
}
