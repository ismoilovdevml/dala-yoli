shader_type spatial;
render_mode diffuse_burley, cull_disabled; // the cliff scans are open shells: a glimpse of the back must be rock, not sky
#define NO_MASKS
#include "world.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nra : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool triplanar = false;
uniform float moss = .6;
uniform bool column = false; // basalt columns: long vertical streaks, cross joints, no repeating bands
varying flat float cid;
uniform vec3 tint = vec3(1.0);
uniform float beds = 0.0; // 1 = red sandstone in layers
varying vec3 wp; varying vec3 wn;
void vertex() { cid = hash12(floor(MODEL_MATRIX[3].xz * 7.0)); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec3 c, N = normalize(wn) * (FRONT_FACING ? 1.0 : -1.0); float r = .9, a = 1.0;
	if (triplanar) {
		vec3 b = pow(abs(N), vec3(4.0)); b /= b.x + b.y + b.z; vec3 q = wp * (column ? vec3(.30, .085, .30) : vec3(.34)) + (column ? cid * vec3(3.1, 7.7, 5.3) : vec3(0.0)); vec3 t = vec3(0); c = vec3(0); r = 0.0; a = 0.0;
		for (int i = 0; i < 3; i++) { vec2 u = i == 0 ? q.zy : (i == 1 ? q.xz : q.xy); vec4 x = texture(alb, vec3(u, 4.0)), y = texture(nra, vec3(u, 4.0)); vec2 k = (y.rg * 2.0 - 1.0) * 1.4; c += x.rgb * b[i]; r += y.b * b[i]; a += y.a * b[i]; t += (i == 0 ? vec3(0, -k.y, k.x) : (i == 1 ? vec3(k.x, 0, -k.y) : vec3(k.x, -k.y, 0))) * b[i]; }
		N = normalize(N + t); NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	} else { c = texture(tex, UV).rgb; vec3 x = texture(arm, UV).rgb; r = x.g; a = x.r; NORMAL_MAP = texture(nrm, UV).rgb; }
	c = mix(c, vec3(dot(c, vec3(.33))) * vec3(.92, .97, 1.04), .65) * .62; if (column) { float jy = wp.y * (.42 + cid * .3) + cid * 9.0; c *= mix(.62, 1.15, cid) * mix(.45, 1.0, smoothstep(.0, .05, abs(fract(jy) - .5) * 2.0)) * (.75 + .5 * fbm3(vec2(wp.x + wp.z, wp.y * .12) * .6)); }
	c *= tint; float n = fbm3(wp.xz * 1.7 + wp.y), dr = desert * max(beds, textureLod(mask3_tex, map_uv(wp.xz), 0.0).g); c = mix(c, red_beds(wp, 1.0) * (.35 + 5.0 * dot(c, vec3(.33))), dr);
	float ms = smoothstep(.45, .8, N.y + (n - .5) * .9) * moss * (1.0 - dr) * smoothstep(265.0, 180.0, wp.y) * smoothstep(3.0, 8.0, wp.y);
	c = mix(c, moss_col(wp.xz) * (.6 + n * .8), ms); r = mix(r, .95, ms);
	float sn = snow_on(wp, N, n - .5) * (1.0 - textureLod(mask3_tex, map_uv(wp.xz), 0.0).r); c *= 1.0 - rain_wet * .35; r = mix(r, r * .5, rain_wet); c = mix(c, vec3(.82, .85, .9), sn);
	float gh = wp.y - ground(wp.xz); c *= mix(.5, 1.0, smoothstep(-.1, .5, gh));
	ALBEDO = c * shade_at(wp.xz); ROUGHNESS = clamp(r, .2, 1.0); AO = a * mix(.5, 1.0, smoothstep(-.1, .6, gh)); SPECULAR = .4;
}
