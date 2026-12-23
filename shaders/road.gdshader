shader_type spatial;
// Icelandic ring road: worn asphalt, white edge lines and dashes in the middle.
render_mode diffuse_burley, specular_schlick_ggx;
#include "world.gdshaderinc"
uniform sampler2DArray alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nra : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 to = cam_pos - wp; float d = length(to); wp += to / max(d, .1) * min(d * .012, 12.0); VERTEX = wp; } // drawn a little nearer than it is, so that coarse distant ground never covers it
void fragment() {
	float x = UV.x * 3.4, s = UV.y, d = distance(cam_pos, wp); vec2 p = wp.xz; float edge = abs(x) + (fbm3(p * 1.7) - .5) * .35; if (edge > 3.38) discard;
	vec4 a = texture(alb, vec3(p * 1.7, 7.0)), n = texture(nra, vec3(p * 1.7, 7.0)); float l = dot(a.rgb, vec3(.33)), w = fbm3(vec2(x * 1.2, s * .05)), wear = exp(-pow((abs(abs(x) - 1.6) - .78) / .34, 2.0));
	vec3 c = vec3(.040, .042, .047) * (.62 + 2.2 * l) * mix(.9, 1.35, w) * (1.0 - .16 * wear); float ro = .86 - .12 * wear;
	float crack = smoothstep(.016, .0, abs(fbm3(p * .55 + 3.0) - .5)) * smoothstep(.45, .6, vnoise(p * .06)); c *= 1.0 - .55 * crack; c = mix(c, vec3(.022, .022, .024), smoothstep(.985, .99, vnoise(floor(p * .11))) * .5);
	float fw = max(fwidth(x), .001), e = smoothstep(.07 + fw, .07, abs(abs(x) - 3.02)), m = smoothstep(.06 + fw, .06, abs(x)) * step(fract(s / 9.0), .36), chip = smoothstep(.30, .42, vnoise(p * 9.0) * .6 + vnoise(p * 2.0) * .5);
	m = mix(m, smoothstep(.055 + fw, .055, abs(abs(x) - .14)), desert); c = mix(c, mix(vec3(.60, .60, .57), vec3(.58, .36, .035), desert * step(abs(x), 1.0)), max(e, m) * smoothstep(.55, .35, COLOR.r) * mix(chip, .8, smoothstep(12.0, 50.0, d))); c = mix(c, vec3(.11, .10, .085) * (.5 + 2.0 * l), smoothstep(3.1, 3.38, edge) * .8);
	float pud = smoothstep(.62, .72, fbm3(p * .22 + 30.0) + wear * .10) * smoothstep(.5, .9, rain_wet); c *= 1.0 - rain_wet * .45; ro = mix(ro, .32, rain_wet); ro = mix(ro, .04, pud);
	vec3 N = ground_normal(p); float sn = snow_on(vec3(wp.x, min(wp.y, snow_line(p) - 45.0), wp.z), N, w - .5) * (1.0 - wear * .6); c = mix(c, vec3(.78, .82, .88), sn); ro = mix(ro, .8, sn);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(N + vec3(n.r * 2.0 - 1.0, 0, 1.0 - n.g * 2.0) * .45 * (1.0 - pud) * smoothstep(60.0, 10.0, d)), 0.0)).xyz);
	ALBEDO = c * shade_at(p); ROUGHNESS = ro; SPECULAR = .45;
}
