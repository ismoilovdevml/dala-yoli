shader_type spatial;
// Soft puffs of sea fog that always face the camera and fade out close to it and against whatever they touch.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#define ONLY_NOISE
#include "world.gdshaderinc"
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 tint = vec3(.8);
uniform float day = 1.0;
varying flat float id;
void vertex() { float s = length(MODEL_MATRIX[0].xyz); id = float(INSTANCE_ID); MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(INV_VIEW_MATRIX[0].xyz * s, 0), vec4(INV_VIEW_MATRIX[1].xyz * s, 0), vec4(INV_VIEW_MATRIX[2].xyz * s, 0), vec4(MODEL_MATRIX[3].xyz + vec3(sin(TIME * .05 + id) * 4.0, 0.0, cos(TIME * .04 + id * 2.0) * 4.0), 1)); }
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float r = length(q), n = fbm3(UV * 3.0 + id * 7.3 + vec2(TIME * .02, 0.0)); float a = smoothstep(1.0, .15, r + (n - .5) * .9);
	float z = textureLod(depth, SCREEN_UV, 0.0).r; vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); float gap = -v.z / v.w + VERTEX.z;
	ALBEDO = tint * mix(.72, 1.06, clamp(1.0 - UV.y + (n - .5) * .5, 0.0, 1.0)); ALPHA = a * .50 * smoothstep(0.0, 14.0, gap) * smoothstep(3.0, 26.0, -VERTEX.z);
}
