shader_type spatial;
render_mode diffuse_burley;
#define NO_MASKS
#include "world.gdshaderinc"
uniform sampler2D far_tex : filter_linear, repeat_disable;
uniform sampler2D ice_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2DArray alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
// the distant land leaves the edge of the map at the height of the map itself, so that no gap opens between them
float fh(vec2 p) {
	vec2 c = clamp(p, vec2(-2048.0), vec2(2047.0)); float f = textureLod(far_tex, (p + 8196.0) / 16384.0, 0.0).r, k = smoothstep(80.0, 0.0, length(p - c));
	return k > 0.0 ? f + (textureLod(height_tex, (c + 2048.5) / 4096.0, 0.0).r - textureLod(far_tex, (c + 8196.0) / 16384.0, 0.0).r) * k : f;
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wp.y = fh(wp.xz); VERTEX.y = wp.y; }
void fragment() {
	vec2 p = wp.xz;
	if (max(abs(p.x), abs(p.y)) < 2045.0) discard;
	vec3 N = normalize(vec3(fh(p - vec2(8, 0)) - fh(p + vec2(8, 0)), 16.0, fh(p - vec2(0, 8)) - fh(p + vec2(0, 8))));
	{ float e = 6.0; float a = abs(fbm3(p * .009) - .5) + .5 * abs(fbm3(p * .031) - .5), bx = abs(fbm3((p + vec2(e, 0)) * .009) - .5) + .5 * abs(fbm3((p + vec2(e, 0)) * .031) - .5), bz = abs(fbm3((p + vec2(0, e)) * .009) - .5) + .5 * abs(fbm3((p + vec2(0, e)) * .031) - .5); N = normalize(N + vec3(a - bx, 0, a - bz) * 9.0 * smoothstep(.02, .25, 1.0 - N.y)); } // gullies finer than the 8 m grid
	float n = fbm3(p * .012), n2 = fbm3(p * .07), slope = 1.0 - N.y;
	float rock = smoothstep(mix(.20, .46, tropic), mix(.36, .62, tropic), slope + (n2 - .5) * .12), snow = snow_on(wp, N, n - .5);
	float forest = smoothstep(.36, .5, n + (n2 - .5) * .25) * max(smoothstep(275.0, 200.0, wp.y), tropic * smoothstep(1300.0, 700.0, wp.y));
	vec3 c = mix(meadow(p, wp.y, 0.0) * .95, mix(vec3(.020, .034, .015), vec3(.16, .085, .02), autumn * smoothstep(.45, .65, n2) * smoothstep(200.0, 90.0, wp.y)) * (.6 + n2), forest);
	vec3 r = texture(alb, vec3(p * .012 + wp.y * .009, 4.0)).rgb; r = mix(r, vec3(dot(r, vec3(.33))), .7) * vec3(.50, .53, .57); r = mix(r, r * vec3(1.65, 1.42, 1.20), smoothstep(1500.0, 500.0, length((p - vec2(-3750.0, 560.0)) * vec2(1.0, .7))) * smoothstep(620.0, 900.0, wp.y)); r = mix(r, moss_col(p * .3), smoothstep(.6, .8, N.y + (n2 - .5) * .4) * smoothstep(260.0, 170.0, wp.y) * .8);
	float dr = desert * smoothstep(-420.0, -200.0, p.x + (n - .5) * 300.0); r = mix(r, red_beds(wp, 0.0) * (.7 + .6 * n2), dr); rock = mix(rock, smoothstep(.10, .22, slope), dr); c = mix(c, mix(vec3(.300, .108, .046), vec3(.400, .205, .105), n) * (.8 + .4 * n2), dr); c = mix(c, vec3(.13, .13, .055), dr * smoothstep(.52, .62, n2) * .45);
	c = mix(c, r, rock); c = mix(c, vec3(.80, .83, .88), snow * (1.0 - forest * .55)); c = mix(c, mix(vec3(.05, .05, .055), vec3(.40, .32, .21), tropic), smoothstep(6.0, 2.0, wp.y));
	float ice = smoothstep(.3, .7, texture(ice_tex, (p + 8196.0) / 16384.0).r + (n2 - .5) * .5); float rough_ = 0.0;
	if (ice > .01) { // broken ice: white crests, blue between them, long bands of ash
		vec2 q = vec2(p.x * .040, p.y * .017) + (fbm3(p * .006) - .5) * 3.0; float a = abs(fbm3(q) - .5) * 2.0, b = abs(fbm3(q * 2.7 + 9.0) - .5) * 2.0, k = a * .6 + b * .4, st = smoothstep(.03, .22, slope); rough_ = ice;
		vec3 ic = mix(vec3(.16, .42, .58), vec3(.74, .82, .87), smoothstep(.04, .26, k)); ic = mix(vec3(.80, .85, .89), ic, .35 + .65 * st); ic = mix(ic, vec3(.30, .32, .34), smoothstep(.60, .70, fbm3(vec2(p.y * .012 + n * 2.0, p.x * .0009))) * .45);
		c = mix(c, ic, ice); N = normalize(N + vec3(a - .3, 0, b - .3) * .55 * st * ice);
	}
	ALBEDO = c * shade_at(wp.xz); ROUGHNESS = .95; SPECULAR = .2;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(N + vec3(n2 - .5, 0, fbm3(p * .07 + 40.0) - .5) * .7 * max(rock, forest) * (1.0 - rough_)), 0.0)).xyz);
}
