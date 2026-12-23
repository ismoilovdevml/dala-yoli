shader_type spatial;
// Stained planks of a trail sign, the same wood as in the menu.
render_mode diffuse_burley, cull_disabled;
#include "world.gdshaderinc"
uniform float seed = 0.0;
varying vec3 lp;
varying vec3 wp;
void vertex() { lp = VERTEX; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = UV * 100.0 + seed * 17.0; float ring = vnoise(vec2(q.x * .02, q.y * .30)) * 5.0; float g = .5 + .5 * sin((ring + q.y * .12) * 6.0), fine = vnoise(vec2(q.x * .12, q.y * 3.0)), crack = smoothstep(.80, .88, vnoise(vec2(q.x * .04, q.y * 1.4) + 20.0));
	vec3 c = mix(vec3(.050, .027, .014), vec3(.125, .070, .036), g * .5 + fine * .5) * (1.0 - .5 * crack); c = mix(c, vec3(.17, .15, .125), .22 * vnoise(q * .05));
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; c = mix(c, vec3(.045, .070, .020), smoothstep(.3, .9, up) * .35); c *= 1.0 - rain_wet * .35; c = mix(c, vec3(.78, .82, .88), snow_cover * smoothstep(.5, .9, up));
	ALBEDO = c * shade_at(wp.xz); ROUGHNESS = mix(.85, .45, rain_wet); SPECULAR = .3;
}
