shader_type spatial;
render_mode cull_back, depth_draw_always, specular_schlick_ggx;
// Sea, fjord and lake. A map of the distance to the waterline turns ocean swell into surf: waves stand up as the
// bottom rises, break, run up the beach as a thin sheet and drain back, leaving foam lace behind.
#define ONLY_NOISE
#include "world.gdshaderinc"
uniform sampler2D wn : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shore_tex : filter_linear, repeat_disable; // r metres from the waterline (land positive), g open-sea swell
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float now = 0.0;
uniform float swell = 1.0;  // 1 sea, 0 lake
uniform vec3 deep : source_color = vec3(.006, .060, .085);
uniform vec3 shallow : source_color = vec3(.05, .36, .36);
#include "water.gdshaderinc"
#include "tube.gdshaderinc"
uniform vec4 tube_box = vec4(1e6); // the ends of that stretch, so that all other water skips the search
varying vec3 wp;

float power(float v) { return .55 + .45 * v + .6 * max(v - 1.6, 0.0); } // same as World.sea_power
struct Surf { float h; float f; float off; float ex; float amp; };
Surf sea(vec2 p) {
	vec2 sh = textureLod(shore_tex, map_uv(p), 0.0).rg; Surf s; s.off = -sh.r; s.ex = sh.g * swell; float w = power(wind), t = now;
	float n = vnoise(p * .010), n2 = vnoise(p * .031 + 40.0), ph = s.off / 27.0 + t / 7.5 + n * 1.9, id = floor(ph); s.f = ph - id;
	s.amp = s.ex * w * (.30 + .85 * smoothstep(.25, .75, vnoise(vec2(id * 7.3, 0.0) + p * .006) * .7 + n2 * .4));
	float open = s.ex * smoothstep(30.0, 260.0, s.off) * w;
	float o = sin(dot(p, vec2(.079, .017)) + t * .88) * .40 + sin(dot(p, vec2(.120, -.052)) + t * 1.13 + n * 5.0) * .24 + sin(dot(p, vec2(.205, .110)) + t * 1.5) * .11 + sin(dot(p, vec2(.33, -.25)) + t * 2.0 + n2 * 6.0) * .06;
	float face = smoothstep(0.0, .15, s.f), back = 1.0 - smoothstep(.12, .85, s.f); back *= back;
	float a = .85 * smoothstep(150.0, 48.0, s.off) * mix(.10, 1.0, smoothstep(0.0, 34.0, s.off));
	float f0 = fract(t / 7.5 + n * 1.9), run = smoothstep(0.0, .28, f0) * (1.0 - smoothstep(.30, 1.0, f0));
	s.h = open * o + s.amp * a * face * back + (.36 * min(s.amp, 2.4) * run - .05 * s.ex) * smoothstep(38.0, 2.0, s.off) + (1.0 - s.ex) * .018 * sin(t * 1.3 + s.off * 1.1 + n * 9.0);
	return s;
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float d = distance(wp.xz, cam_pos.xz);
	if (d < 1400.0) VERTEX.y += sea(wp.xz).h * smoothstep(1400.0, 500.0, d);
	wp.y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; NORMAL = vec3(0, 1, 0);
}
uniform vec3 beast = vec3(0.0); // x, z of a whale: a body near the surface must not make deep water look shallow
void fragment() {
	float d = -VERTEX.z, t = now; vec2 p = wp.xz; if (distance(p, (tube_box.xy + tube_box.zw) * .5) < distance(tube_box.xy, tube_box.zw) * .5 + 8.0 && in_tube(p)) discard;
	Surf s = sea(p); vec2 g = vec2(0.0);
	float fade = smoothstep(1800.0, 250.0, d);
	if (fade > 0.0) { float e = .45 + d * .006; g = vec2(sea(p + vec2(e, 0)).h - s.h, sea(p + vec2(0, e)).h - s.h) / e * fade; }
	float near = smoothstep(260.0, 20.0, d), w = mix(.35, power(wind), swell);
	vec2 a = texture(wn, p * .043 + vec2(t * .016, t * .010)).rg - .5, b = texture(wn, p.yx * .13 - vec2(t * .034, -t * .022)).rg - .5, c = texture(wn, p * .41 + vec2(t * .07, -t * .05)).rg - .5, l = texture(wn, p * .0083 - vec2(t * .003, 0)).rg - .5;
	vec3 wk = wake(p, now);
	vec2 n = (a * .55 + b * .42 * smoothstep(900.0, 60.0, d) + c * .26 * near + l * .6) * w * .62 + wk.xy * .8 - g;
	vec3 N = normalize(vec3(n.x, 1.0, n.y)); NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	vec2 off = n * .05 * clamp(6.0 / d, .1, 1.0), suv = SCREEN_UV + off; vec3 q = dpos(suv, INV_PROJECTION_MATRIX);
	if (q.z > VERTEX.z) { suv = SCREEN_UV; q = dpos(suv, INV_PROJECTION_MATRIX); }
	vec3 q0 = dpos(SCREEN_UV, INV_PROJECTION_MATRIX); float path = distance(q, VERTEX), dep = max(wp.y - (INV_VIEW_MATRIX * vec4(q, 1.0)).y, 0.0), thin = max(wp.y - (INV_VIEW_MATRIX * vec4(q0, 1.0)).y, 0.0);
	vec3 trans = exp(-path * vec3(.42, .105, .085)); vec3 below = textureLod(screen, suv, clamp(path * .10, 0.0, 2.5)).rgb;
	// foam: how much of the surface it covers, then a lace texture decides where
	float brk = s.amp * smoothstep(58.0, 40.0, s.off) * smoothstep(-14.0, 0.0, s.off), ff = smoothstep(.02, .07, s.f) * (1.0 - smoothstep(.13, .30, s.f)), trail = exp(-s.f * 3.4) * step(.07, s.f);
	float cov = brk * max(ff * 1.25, trail * .72) + s.ex * .16 * smoothstep(50.0, 8.0, s.off) * smoothstep(-14.0, 0.0, s.off);
	float lip = smoothstep(.075, .0, thin) * smoothstep(260.0, 60.0, d); cov = max(cov, lip * mix(.30, .82, s.ex));
	cov += s.ex * smoothstep(1.25, 2.1, wind) * smoothstep(60.0, 200.0, s.off) * smoothstep(.62, .85, vnoise(p * .05 + vec2(t * .25, 0.0))) * .55 + wk.z;
	cov = clamp(cov, 0.0, 1.0); vec2 drift = vec2(sin(t * .21 + s.off * .05), cos(t * .17)) * .5 + g * 2.0;
	vec2 fm = mix(texture(foam_tex, (p + drift) * .115).rg, texture(foam_tex, (p + drift).yx * .037 + .3).rg, .35 + .4 * smoothstep(30.0, 200.0, d));
	float foam = smoothstep(1.0 - cov, 1.22 - cov * .9, mix(fm.r, .62, smoothstep(120.0, 600.0, d) * .5) * .82 + fm.g * .18) * smoothstep(0.0, .08, cov);
	float edge = smoothstep(0.0, .035, thin), fre = .02 + .98 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	float crest = clamp(s.amp * smoothstep(.02, .14, s.f) * (1.0 - smoothstep(.14, .4, s.f)) * smoothstep(120.0, 45.0, s.off) * smoothstep(8.0, 34.0, s.off), 0.0, 1.0); // light shining through a standing wave
	vec3 body = mix(deep, shallow, clamp(exp(-dep * .30) * (1.0 - beast.z * smoothstep(13.0, 8.0, distance(p, beast.xy))) + crest * .7, 0.0, 1.0));
	ALBEDO = mix(body * (1.0 - trans.g), vec3(.84, .88, .90) * (.80 + .20 * fm.r), foam);
	vec4 ssr = mirror(VERTEX, reflect(-VIEW, NORMAL), PROJECTION_MATRIX, INV_PROJECTION_MATRIX, hash12(FRAGCOORD.xy)); float k = ssr.a * fre * (1.0 - foam) * edge;
	EMISSION = mix(below, below * trans * (1.0 - foam) * (1.0 - fre), edge) + ssr.rgb * k; ALBEDO *= edge;
	ROUGHNESS = mix(.045 + smoothstep(80.0, 2500.0, d) * .16 * w, .75, foam); SPECULAR = .5 * edge * (1.0 - ssr.a * .92);
}
