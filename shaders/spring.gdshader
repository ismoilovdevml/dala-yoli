shader_type spatial;
// A hot spring: deep blue where it is too hot for life, then rings of green, yellow and rust where bacteria grow.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "world.gdshaderinc"
uniform float big = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz; float depth = wp.y - ground(p); if (depth < .0) discard;
	float r = length(UV * 2.0 - 1.0) + (fbm3(p * .35) - .5) * .16;
	vec3 c = mix(vec3(.004, .07, .17), vec3(.010, .23, .33), smoothstep(.0, .55, r)); c = mix(c, vec3(.05, .34, .26), smoothstep(.50, .70, r)); c = mix(c, vec3(.42, .36, .05), smoothstep(.68, .82, r)); c = mix(c, vec3(.46, .17, .025), smoothstep(.80, .93, r)); c = mix(c, vec3(.27, .09, .025), smoothstep(.92, 1.02, r));
	float t = TIME, bub = 0.0; vec2 g = p * .9, id = floor(g), h = hash22(id); float q = fract(t * (.35 + h.y * .4) + h.x), l = length(fract(g) - .3 - .4 * h.yx); if (h.x > .6) bub = sin((l - q * .7) * 38.0) * smoothstep(.10, .0, abs(l - q * .7)) * (1.0 - q); // rising bubbles make rings
	vec2 n = vec2(vnoise(p * 1.6 + t * .5) - vnoise(p * 1.6 + vec2(.4, 0) + t * .5), vnoise(p * 1.6 + t * .5) - vnoise(p * 1.6 + vec2(0, .4) + t * .5)) * .22 + bub * .12 * normalize(fract(g) - .5 + .001);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(n.x, 1.0, n.y)), 0.0)).xyz);
	ALBEDO = c * shade_at(p); ROUGHNESS = .06; SPECULAR = .5; ALPHA = smoothstep(.0, .12, depth);
}
