shader_type spatial;
render_mode cull_disabled;
// Feathers (kind 0) and the wet skin of the whale (kind 1, COLOR.a marks the throat grooves).
uniform int kind = 0;
varying vec3 rest;
varying vec3 col;
varying float wet; // under the surface: no sky to mirror
void vertex() { rest = vec3(UV.x, 1.0 - UV.y, UV2.x); wet = smoothstep(.0, -.8, (MODEL_MATRIX * vec4(VERTEX, 1.0)).y); col = COLOR.rgb * COLOR.rgb; }
void fragment() {
	ALBEDO = col; ROUGHNESS = .72; SPECULAR = .3;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO *= 1.6; // the sky lights shaded sides only weakly in the browser
#endif
	if (kind == 1) {
		float a = atan(rest.x, -rest.y) * 34.; float g = COLOR.a * smoothstep(.35, .95, sin(a)); ALBEDO *= 1. - .72 * g;
		float n = fract(sin(dot(floor(rest.xz * 9.), vec2(12.99, 78.23))) * 43758.5); ALBEDO = mix(ALBEDO, vec3(.45, .47, .46), step(.993, n) * .35);
		ALBEDO *= 1. - .55 * wet; ROUGHNESS = mix(.16, 1., wet); SPECULAR = .6 * (1. - wet);
	}
}
