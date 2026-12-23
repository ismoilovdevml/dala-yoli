shader_type spatial;
// Curved glass of the undersea tunnel: clear in the middle of the view, bright at a grazing angle, with thin seams and a little dried salt.
render_mode cull_disabled, blend_mix, depth_draw_never, specular_schlick_ggx, shadows_disabled;
#define ONLY_NOISE
#include "world.gdshaderinc"
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 N = FRONT_FACING ? NORMAL : -NORMAL; NORMAL = N; float f = pow(1.0 - clamp(abs(dot(N, VIEW)), 0.0, 1.0), 4.0);
	float seam = smoothstep(.05, .02, abs(fract(UV.y / 6.0 + .5) - .5) * 6.0) * smoothstep(60.0, 20.0, -VERTEX.z), dirt = fbm3(vec2(UV.x * 40.0, UV.y * .7)) * .035 * smoothstep(-.6, .6, wp.y);
	ALBEDO = mix(vec3(.10, .34, .38), vec3(.7), seam * .5); METALLIC = 0.0; ROUGHNESS = .04; SPECULAR = .6; ALPHA = clamp(.035 + f * .30 + seam * .18 + dirt, 0.0, .6);
}
