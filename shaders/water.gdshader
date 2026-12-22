shader_type spatial;
render_mode cull_back, depth_draw_always, specular_schlick_ggx;
#define ONLY_NOISE
#include "world.gdshaderinc"
uniform sampler2D wn : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform bool river = false;
uniform bool two = false;
uniform float rough = 1.0;
uniform vec3 deep : source_color = vec3(.012, .085, .10);
uniform vec3 shallow : source_color = vec3(.10, .34, .32);
varying vec3 wp; varying vec2 fuv; varying float rapid;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; fuv = UV; rapid = river ? COLOR.r : 0.0;
	if (!river) { float d = distance(wp.xz, cam_pos.xz); VERTEX.y += (sin(wp.x * .11 + TIME * .9) + sin(wp.z * .17 - TIME * 1.1 + wp.x * .06)) * .10 * rough * smoothstep(900.0, 100.0, d); }
}
#include "water.gdshaderinc"
uniform sampler2D foam_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float now = 0.0;
void fragment() {
	float d = -VERTEX.z; vec2 n; float t = TIME, cr = 0.0;
	if (river) {
		float sp = 1.2 + rapid * 3.0; vec2 u = vec2(fuv.x * 9.0, fuv.y) * .16;
		float p1 = fract(t * .35), p2 = fract(t * .35 + .5), k = abs(p1 * 2.0 - 1.0);
		vec4 a = texture(wn, u - vec2(0, p1 * sp * .45)), b = texture(wn, u + .37 - vec2(0, p2 * sp * .45)), c = texture(wn, u * 2.7 - vec2(0, t * sp * .12));
		vec4 m = mix(a, b, k); n = (m.rg * 2.0 - 1.0 + (c.rg * 2.0 - 1.0) * .6) * (.45 + rapid * 1.1); cr = m.a * .6 + c.a * .4;
	} else {
		vec4 a = texture(wn, wp.xz * .045 + vec2(t * .018, t * .011)), b = texture(wn, wp.zx * .11 - vec2(t * .03, -t * .02)), c = texture(wn, wp.xz * .009 - vec2(t * .004, 0));
		float f = smoothstep(1500.0, 30.0, d); n = ((a.rg - .5) * 1.1 + (b.rg - .5) * .8 * f + (c.rg - .5) * 1.2) * .55 * rough; cr = a.a * .6 + b.a * .4;
	}
	vec3 wk = wake(wp.xz, now); n += wk.xy * .9;
	vec3 N = normalize(vec3(n.x, 1.0, n.y)); NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	vec2 off = n * .045 * clamp(6.0 / d, .1, 1.0); vec2 suv = SCREEN_UV + off; vec3 q = dpos(suv, INV_PROJECTION_MATRIX);
	if (q.z > VERTEX.z) { suv = SCREEN_UV; q = dpos(suv, INV_PROJECTION_MATRIX); }
	float path = distance(q, VERTEX); vec3 wq = (INV_VIEW_MATRIX * vec4(q, 1.0)).xyz; float dep = max(wp.y - wq.y, 0.0);
	vec3 trans = exp(-path * vec3(.62, .20, .17)); float fre = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 below = textureLod(screen, suv, clamp(path * .12, 0.0, 2.5)).rgb;
	vec3 body = mix(deep, shallow, exp(-dep * .35));
	vec2 fu = vec2(fuv.x * 9.0, fuv.y) * .11; float fs = 1.2 + rapid * 3.0, f1 = fract(t * .3), f2 = fract(t * .3 + .5);
	float lace = mix(texture(foam_tex, fu - vec2(0, f1 * fs * .4)).r, texture(foam_tex, fu + .43 - vec2(0, f2 * fs * .4)).r, abs(f1 * 2.0 - 1.0));
	float cov = clamp(rapid * 1.15 * smoothstep(.15, .7, cr + rapid * .3) + .30 * smoothstep(.10, .0, dep) * smoothstep(120.0, 20.0, d) + wk.z, 0.0, 1.0);
	float foam = smoothstep(1.0 - cov, 1.18 - cov, lace) * smoothstep(0.0, .1, cov);
	float edge = smoothstep(0.0, .06, path);
	ALBEDO = mix(body, vec3(.80, .84, .86), foam) * (foam + (1.0 - foam) * (1.0 - trans.g));
	fre = .02 + .98 * fre; vec3 rd = reflect(-VIEW, NORMAL); vec4 ssr = mirror(VERTEX, rd, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, hash12(FRAGCOORD.xy)); float k = ssr.a * fre * (1.0 - foam) * edge;
	EMISSION = below * trans * (1.0 - foam) * (1.0 - fre) * edge + below * (1.0 - edge) + ssr.rgb * k;
	ROUGHNESS = mix(.04 + smoothstep(100.0, 2500.0, d) * .12, .7, foam); SPECULAR = .5 * edge * (1.0 - ssr.a * .92); METALLIC = 0.0;
}
