shader_type spatial;
// Glacier ice for floating bergs: white weathered crust over deep blue, light bleeding through thin edges.
render_mode diffuse_burley;
#include "world.gdshaderinc"
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec3 N = normalize(wn); float a = fbm3(wp.xz * .9 + wp.y * .7), b = fbm3(vec2(wp.x + wp.z, wp.y * 2.4) * 1.3), v = smoothstep(.46, .5, b) * smoothstep(.56, .5, b);
	float crust = smoothstep(.15, .75, N.y + (a - .5) * .9);
	vec3 c = mix(mix(vec3(.10, .38, .52), vec3(.34, .62, .72), a), vec3(.80, .86, .90), crust); c = mix(c, vec3(.05, .06, .07), v * .35 * (1.0 - crust));
	N = normalize(N + vec3(a - .5, 0, b - .5) * .7); NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	ALBEDO = c; ROUGHNESS = mix(.12, .7, crust); SPECULAR = .5; BACKLIGHT = vec3(.05, .28, .38) * (1.0 - crust * .6);
}
