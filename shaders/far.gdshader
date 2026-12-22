shader_type spatial;
render_mode diffuse_burley;
#include "world.gdshaderinc"
uniform sampler2D far_tex : filter_linear, repeat_disable;
uniform sampler2DArray alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
float fh(vec2 p) { return textureLod(far_tex, (p + 8196.0) / 16384.0, 0.0).r; }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wp.y = fh(wp.xz); VERTEX.y = wp.y; }
void fragment() {
	vec2 p = wp.xz;
	if (max(abs(p.x), abs(p.y)) < 2045.0) discard;
	vec3 N = normalize(vec3(fh(p - vec2(8, 0)) - fh(p + vec2(8, 0)), 16.0, fh(p - vec2(0, 8)) - fh(p + vec2(0, 8))));
	{ float e = 6.0; float a = abs(fbm3(p * .009) - .5) + .5 * abs(fbm3(p * .031) - .5), bx = abs(fbm3((p + vec2(e, 0)) * .009) - .5) + .5 * abs(fbm3((p + vec2(e, 0)) * .031) - .5), bz = abs(fbm3((p + vec2(0, e)) * .009) - .5) + .5 * abs(fbm3((p + vec2(0, e)) * .031) - .5); N = normalize(N + vec3(a - bx, 0, a - bz) * 9.0 * smoothstep(.02, .25, 1.0 - N.y)); } // gullies finer than the 8 m grid
	float n = fbm3(p * .012), n2 = fbm3(p * .07), slope = 1.0 - N.y;
	float rock = smoothstep(.20, .36, slope + (n2 - .5) * .12), snow = snow_on(wp, N, n - .5);
	float forest = smoothstep(.36, .5, n + (n2 - .5) * .25) * smoothstep(275.0, 200.0, wp.y);
	vec3 c = mix(meadow(p, wp.y, 0.0) * .95, mix(vec3(.020, .034, .015), vec3(.16, .085, .02), autumn * smoothstep(.45, .65, n2) * smoothstep(200.0, 90.0, wp.y)) * (.6 + n2), forest);
	vec3 r = texture(alb, vec3(p * .012 + wp.y * .009, 4.0)).rgb; r = mix(r, vec3(dot(r, vec3(.33))), .7) * vec3(.50, .53, .57); r = mix(r, moss_col(p * .3), smoothstep(.6, .8, N.y + (n2 - .5) * .4) * smoothstep(260.0, 170.0, wp.y) * .8);
	c = mix(c, r, rock); c = mix(c, vec3(.80, .83, .88), snow * (1.0 - forest * .55)); c = mix(c, vec3(.05, .05, .055), smoothstep(6.0, 2.0, wp.y));
	ALBEDO = c * shade_at(wp.xz); ROUGHNESS = .95; SPECULAR = .2;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(N + vec3(n2 - .5, 0, fbm3(p * .07 + 40.0) - .5) * .7 * max(rock, forest)), 0.0)).xyz);
}
