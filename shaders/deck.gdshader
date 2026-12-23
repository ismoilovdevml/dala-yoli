shader_type spatial;
// Road deck of the crossings: asphalt with white lines and expansion joints. glass: the dry road inside the tunnel, where the sea throws light nets.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#define ONLY_NOISE
#include "world.gdshaderinc"
uniform sampler2DArray alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nra : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool glass = false;
#include "caustic.gdshaderinc"
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float x = UV.x, s = UV.y, d = -VERTEX.z; vec2 p = wp.xz; vec4 a = texture(alb, vec3(p * 1.7, 7.0)), n = texture(nra, vec3(p * 1.7, 7.0));
	float l = dot(a.rgb, vec3(.33)), w = fbm3(vec2(x * 1.2, s * .05)), wear = exp(-pow((abs(abs(x) - 1.6) - .78) / .34, 2.0));
	vec3 c = vec3(.042, .044, .048) * (.62 + 2.2 * l) * mix(.9, 1.3, w) * (1.0 - .16 * wear); float ro = .86 - .12 * wear;
	float fw = max(fwidth(x), .001), e = smoothstep(.07 + fw, .07, abs(abs(x) - 3.42)), m = smoothstep(.06 + fw, .06, abs(x)) * step(fract(s / 9.0), .36), chip = smoothstep(.22, .36, vnoise(p * 9.0) * .6 + vnoise(p * 2.0) * .5);
	c = mix(c, vec3(.60, .60, .57), max(e, m) * mix(chip, .85, smoothstep(12.0, 50.0, d)));
	float j = smoothstep(.10, .07, abs(fract(s / 24.0) - .5) * 24.0) * step(26.0, s) * smoothstep(90.0, 30.0, d); c = mix(c, vec3(.11), j); ro = mix(ro, .45, j);
	float wet = glass ? smoothstep(4.0, 9.0, wp.y) : smoothstep(-6.0, 0.0, wp.y); float r = rain_wet * wet, pud = smoothstep(.62, .72, fbm3(p * .22 + 30.0) + wear * .10) * smoothstep(.5, .9, r);
	c *= 1.0 - r * .45; ro = mix(ro, .32, r); ro = mix(ro, .05, pud);
	float sn = snow_cover * wet * smoothstep(.35, .7, .55 + abs(x) * .16 - wear * .5 + (w - .5) * .6); c = mix(c, vec3(.78, .82, .88), sn); ro = mix(ro, .8, sn);
	vec3 N = NORMAL; vec3 X = normalize((VIEW_MATRIX * vec4(1, 0, 0, 0)).xyz), Z = normalize((VIEW_MATRIX * vec4(0, 0, 1, 0)).xyz);
	NORMAL = normalize(N + (X * (n.r * 2.0 - 1.0) + Z * (1.0 - n.g * 2.0)) * .40 * (1.0 - pud) * smoothstep(60.0, 10.0, d));
	if (glass) c *= 1.0 + 1.6 * caustic(wp, TIME);
	ALBEDO = c * shade_at(p); ROUGHNESS = ro; SPECULAR = .45;
}
