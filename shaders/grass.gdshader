shader_type spatial;
// A fixed carpet of clumps that wraps around the camera; each clump stays put in the world.
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap;
#include "world.gdshaderinc"
uniform float period = 44.0;
uniform vec2 ring = vec2(0.0, 22.0);
uniform float spacing = .5;
uniform int kind = 0;            // 0 grass, 1 lupine, 2 small flowers, 3 pampas, 4 lavender rows, 5 tulip rows
uniform float seed = 0.0;
uniform float patch_scale = .02;
uniform vec2 patch = vec2(.6, .75);
varying vec3 col; varying float tipv; varying float shade;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec3 v = VERTEX - o; v.y = VERTEX.y;
	vec2 p = o.xz; // world.gd moves whole tiles so that the carpet follows the camera
	vec2 r = hash22(p * 1.37 + seed); p += (r - .5) * spacing * 1.2;
	if (kind >= 4) { p.y = (floor(p.y / ROWS) + .5) * ROWS + (r.y - .5) * (kind == 4 ? .5 : .6); if ((p.y < FIELD_Z) != (kind == 4)) p.x = 1e5; }
	float d = distance(p, cam_pos.xz);
	float fit = smoothstep(ring.x - 5.0, ring.x + 4.0, d + r.x * 5.0) * (1.0 - smoothstep(ring.y - ring.y * .28, ring.y, d + r.y * 3.0));
	if (fit < .04) { VERTEX = vec3(p.x, -500.0, p.y); } // outside the ring: skip all the lookups below
	else {
	float h = ground(p); vec3 N = ground_normal(p); vec4 m = textureLod(mask_tex, map_uv(p), 0.0);
	float ok = smoothstep(.55, .15, m.r) * smoothstep(mix(.22, .44, tropic), mix(.12, .28, tropic), 1.0 - N.y) * smoothstep(.45, .1, m.a) * smoothstep(snow_line(p) + 5.0, snow_line(p) - 60.0, h) * smoothstep(2.6, 5.0, h);
	vec4 m2 = textureLod(mask2_tex, map_uv(p), 0.0); ok *= step(max(abs(p.x), abs(p.y)), 2040.0) * (1.0 - .93 * smoothstep(.25, .6, m2.r)) * (1.0 - m2.g); vec4 m3 = textureLod(mask3_tex, map_uv(p), 0.0); ok *= (1.0 - smoothstep(.12, .5, m3.r)) * mix(1.0 - smoothstep(.08, .25, m3.g), 1.0, max(desert, moor)) * (1.0 - smoothstep(.1, .5, m3.b)) * (1.0 - step(.5, m2.b));
	ok *= 1.0 - smoothstep(.35, .9, snow_cover) * (kind == 0 ? .75 : 1.0); if (kind == 1 || kind == 2) ok *= 1.0 - max(autumn * .8, winter); if (kind == 2) ok *= 1.0 + spring * .6;
	float dr = desert * smoothstep(.2, .7, m3.g), heath = moor * m3.g; ok *= 1.0 - dr * (kind == 0 ? step(.13 + .22 * vnoise(p * .09), hash12(p * 3.1)) : .97);
	float rice = tropic * smoothstep(.4, .7, m3.a); if (kind != 0) ok *= 1.0 - rice;
	float big = vnoise(p * .13 + 5.0), s = ok * fit;
	if (kind >= 4) s = fit * step(.6, m3.b) * smoothstep(.45, .2, m.r) * (1.0 - snow_cover * .5) * mix(.8, 1.2, r.x) * (kind == 4 ? 1.0 : 1.35 * in_bloom());
	else if (kind == 0) s *= mix(mix(.62, 1.35, big), 1.45, rice) * mix(1.0, .42, smoothstep(.2, .8, m.b)) * step(r.x * .9, .35 + ok);
	else { float pn = fbm3(p * patch_scale + seed * 3.1); s *= smoothstep(patch.x, patch.y, pn + (r.x - .5) * .16) * smoothstep(.55, .25, m.b) * mix(.75, 1.2, r.y); s *= step(.25, s); }
	if (s < .06) { VERTEX = vec3(p.x, h - 5.0, p.y); }
	else {
		float t = kind == 0 ? UV.y * v.y : v.y;
		v *= kind == 0 ? vec3(mix(1.0, s, .4), s, mix(1.0, s, .4)) : vec3(s);
		vec3 w = gust(p, TIME) * .55 + vec3(sin(TIME * 4.0 + p.x * 3.0 + v.y * 4.0), 0, cos(TIME * 3.4 + p.y * 3.0)) * .05 * wind;
		// flattened by tyres and pushed aside by the body
		vec2 ap = abs(p - car_pos.xz); float tk = max(ap.x, ap.y) < 46.0 ? textureLod(track_tex, (p + v.xz) / TRACK, 0.0).r : 0.0;
		vec2 away = p + v.xz - car_pos.xz; float push = smoothstep(2.6, 1.0, length(away)) * smoothstep(2.5, 0.0, abs(car_pos.y - h));
		vec3 q = vec3(p.x + v.x, h - .03, p.y + v.z);
		q.y += v.y * mix(1.0, .16, max(tk, push * .8)) - dot(v.xz, N.xz) / N.y;
		q += lean(w * v.y * v.y * (kind == 0 ? 1.0 : .55), v.y) * (1.0 - tk); q.xz += normalize(away + .001) * push * v.y * .7;
		VERTEX = q;
	}
	NORMAL = normalize(mix(NORMAL, N, kind == 0 ? .62 : .35));
	if (kind == 0) {
		vec3 g = mix(meadow(p, h, m.b), vec3(.165, .235, .028), rice); g = mix(g, vec3(.30, .225, .105), dr); g = mix(g, mix(vec3(.12, .070, .055), vec3(.30, .085, .22), step(.35, hash12(p * 5.3))), smoothstep(.35, .7, heath + (r.y - .5) * .5) * .85); float dry = step(.86, COLOR.b) * (1.0 - rice);
		col = mix(g * mix(.80, 1.28, COLOR.b), vec3(.26, .21, .10), dry * .5); shade = mix(COLOR.g, 1.0, smoothstep(20.0, 90.0, d) * .6); col = mix(col, col * vec3(1.45, 1.25, .95), UV.y * .5);
	} else { col = COLOR.rgb; if (kind == 4) col = mix(vec3(.075, .10, .055), mix(bloom(p), vec3(.30, .20, .52), r.y * .6) * 1.25, smoothstep(.30, .55, UV.y) * in_bloom()); if (kind == 5) { float fl = smoothstep(.02, .12, max(col.r, col.b) - col.g); col = mix(vec3(.06, .13, .035), bloom(p) * mix(.8, 1.2, r.x), fl); } shade = mix(.45, 1.0, smoothstep(0.0, .35, UV.y)); }
	col = mix(col, vec3(.72, .76, .82), snow_cover * smoothstep(.1, .8, UV.y) * .8); tipv = UV.y; col *= shade_at(p);
	}
}
void fragment() {
	ALBEDO = col * mix(.45, 1.0, shade) * mix(1.0, .82, rain_wet); AO = shade; AO_LIGHT_AFFECT = .5; ROUGHNESS = mix(.78, .40, rain_wet * shade); SPECULAR = kind == 0 ? .10 : .08;
	BACKLIGHT = col * (kind == 0 ? vec3(.8, .95, .35) : vec3(.6)) * shade;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
