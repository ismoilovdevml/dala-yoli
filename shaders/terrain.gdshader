shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "world.gdshaderinc"
uniform sampler2DArray alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nra : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
uniform bool fine = false;       // the dense patch around the car, whose vertices sink into the tyre tracks
uniform vec3 patch_at = vec3(1e6, 1e6, 0.0); // centre of that patch and half its size

// Depth of a full-strength track here, m. Matches RUT in scripts/vehicle.gd.
float rut_depth(vec2 p, float h) {
	vec4 m = textureLod(mask_tex, map_uv(p), 0.0); float sn = max(smoothstep(.45, .8, snow_cover), smoothstep(-10.0, 15.0, h - snow_line(p)));
	float d = mix(.013, mix(.02, .11, smoothstep(.45, .62, m.g + rain_wet * .45)), smoothstep(.3, .5, m.r));
	float sand = smoothstep(mix(3.8, 5.8, tropic), mix(3.0, 5.0, tropic), h); if (desert > .5) sand = max(sand, smoothstep(.45, .6, textureLod(mask3_tex, map_uv(p), 0.0).b) * smoothstep(.5, .4, m.r)); // beaches and the dunes of the desert
	return mix(max(d, .06 * sand), .10, sn);
}
float pressed(vec2 p) { return textureLod(track_tex, p / TRACK, 0.0).r; }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wp.y = ground(wp.xz) - COLOR.r * 6.0; vec2 in_patch = abs(wp.xz - patch_at.xy);
	if (fine) {
		vec2 p = wp.xz; float e = .07, w = .27, t = (pressed(p) * 2.0 + pressed(p + vec2(e, 0)) + pressed(p - vec2(e, 0)) + pressed(p + vec2(0, e)) + pressed(p - vec2(0, e))) / 6.0;
		float side = max(max(pressed(p + vec2(w, 0)), pressed(p - vec2(w, 0))), max(pressed(p + vec2(0, w)), pressed(p - vec2(0, w)))); // pushed-up soil along the edges
		float edge = smoothstep(patch_at.z, patch_at.z - 1.5, max(in_patch.x, in_patch.y)); wp.y += (max(side - t, 0.0) * .38 * (.6 + .8 * vnoise(p * 6.0)) - t) * rut_depth(p, wp.y) * edge;
	} else if (max(in_patch.x, in_patch.y) < patch_at.z - .5) wp.y -= .6; // hidden under the patch
	VERTEX.y = wp.y - MODEL_MATRIX[3].y;
	NORMAL = ground_normal(wp.xz);
	TANGENT = vec3(1, 0, 0); BINORMAL = vec3(0, 0, 1);
}

struct Acc { vec3 c; vec3 n; float r; float ao; float w; };
void lay(inout Acc s, float layer, float w, vec2 uv, vec2 dx, vec2 dy, vec3 tint, float keep, float ns, float far) {
	if (w < .02) return;
	vec4 a = textureGrad(alb, vec3(uv, layer), dx, dy);
	vec4 n = textureGrad(nra, vec3(uv, layer), dx, dy);
	if (far > .01) a.rgb = mix(a.rgb, textureGrad(alb, vec3(uv.yx * .137, layer), dx.yx * .137, dy.yx * .137).rgb, far * .6);
	float l = dot(a.rgb, vec3(.3, .55, .15));
	a.rgb = mix(tint * l * 4.0, a.rgb * tint, keep);
	float k = w * w * (.08 + a.a) ; k = pow(k, 1.5);
	s.c += a.rgb * k; s.n += vec3((n.r * 2.0 - 1.0) * ns, 0, -(n.g * 2.0 - 1.0) * ns) * k; s.r += n.b * k; s.ao += n.a * k; s.w += k;
}

void fragment() {
	vec2 p = wp.xz; float d = distance(cam_pos, wp);
	vec2 nn = texture(normal_tex, map_uv(p)).rg * 2.0 - 1.0;
	vec3 N = vec3(nn.x, sqrt(max(1.0 - dot(nn, nn), .02)), nn.y);
	vec4 m = texture(mask_tex, map_uv(p)), m2 = texture(mask2_tex, map_uv(p)), m3 = texture(mask3_tex, map_uv(p));
	float jit = fbm3(p * .35) - .5, slope = 1.0 - N.y;
	float rock = smoothstep(mix(.20, .43, tropic * (1.0 - .6 * moor)), mix(.33, .56, tropic * (1.0 - .6 * moor)), slope + jit * .10 + desert * m3.g * .13);
	float snow = snow_on(wp, N, jit) * mix(1.0, .55, m.r * (1.0 - smoothstep(280.0, 340.0, wp.y))) * smoothstep(.2, 1.2, wp.y); float ash = smoothstep(.3, .7, m3.r + jit * .5), geo = smoothstep(.12, .38, m3.g + jit * .2); snow *= (1.0 - ash * .92) * (1.0 - geo);
	float sand = smoothstep(mix(5.0, 6.6, tropic), mix(2.2, 4.4, tropic), wp.y + jit * mix(3.0, 1.2, tropic)) * max(smoothstep(1500.0, 900.0, -p.x + 1500.0), tropic);
	float peb = smoothstep(.25, .7, m.a + jit * .5) * (1.0 - sand);
	float tr = smoothstep(.25, .75, m.r + jit * .55);
	float mud = tr * smoothstep(.35, .7, m.g + jit * .4), dirt = tr - mud; mud *= 1.0 - sand * tropic; dirt *= 1.0 - sand * tropic; float dr = desert * smoothstep(.2, .8, m3.g + jit * .35), heath = moor * m3.g; if (tropic > .5) { m3.g = 0.0; geo = 0.0; } if (desert > .5) { sand = max(sand * (1.0 - dr), smoothstep(.25, .7, m3.b + jit * .4) * dr); m3.b = 0.0; peb *= 1.0 - sand; }
	float forest = smoothstep(.15, .7, m.b + jit * .5);
	float base = (1.0 - rock) * (1.0 - tr);
	float ice = smoothstep(.3, .6, m2.g + jit * .2), lava = smoothstep(.25, .6, m2.r + jit * .5) * (1.0 - tr) * (1.0 - rock);
	snow *= 1.0 - .85 * ice;
	float g = base * (1.0 - forest) * (1.0 - sand) * (1.0 - peb), f = base * forest * (1.0 - sand) * (1.0 - peb);
	vec2 dx = dFdx(p), dy = dFdy(p); float far = smoothstep(18.0, 120.0, d);
	Acc s = Acc(vec3(0), vec3(0), 0.0, 0.0, 1e-5);
	vec3 md = meadow(p, wp.y, m.b);
	float ns = 1.0 - smoothstep(60.0, 400.0, d) * .7, ik = 1.0 - snow;
	md = mix(md, mix(vec3(.105, .052, .062), vec3(.150, .050, .110), fbm3(p * .35)), smoothstep(.25, .7, heath + jit * .5) * .8); lay(s, 0.0, g * ik * (1.0 - lava) * (1.0 - dr), p * .37, dx * .37, dy * .37, md, 0.0, .9 * ns, far);
	vec3 red = mix(vec3(.300, .108, .046), vec3(.400, .205, .105), smoothstep(.3, .7, fbm3(p * .009) * .6 + fbm3(p * .09) * .4)); // desert soil
	lay(s, 1.0, f * ik, p * .31, dx * .31, dy * .31, mix(vec3(.42, .41, .30), vec3(.25, .25, .13), tropic), 1.0, ns, far);
	lay(s, 2.0, mud * ik, p * .42, dx * .42, dy * .42, mix(vec3(.105, .088, .070), vec3(.27, .105, .052), tropic * (1.0 - moor)), 0.0, 1.2 * ns, far);
	lay(s, 3.0, max(dirt, g * dr) * ik, p * .36, dx * .36, dy * .36, mix(vec3(.128, .118, .105), vec3(.150, .128, .098), fbm3(p * .013)) * mix(vec3(1.0), mix(vec3(1.95, .78, .42), vec3(1.25, 1.05, .85), max(desert, moor)), tropic) * (1.0 - dr) + red * mix(1.0, 1.18, dirt) * dr, 0.0, 1.3 * ns, far);
	lay(s, 5.0, snow, p * .25, dx * .25, dy * .25, vec3(1.22, 1.28, 1.40), 1.0, .6 * ns, 0.0);
	lay(s, 6.0, sand * ik * (1.0 - rock), p * .4, dx * .4, dy * .4, mix(vec3(.040, .040, .044), vec3(.30, .225, .145) * mix(1.0, 1.35, tropic), max(m2.a, tropic)) * (1.0 - dr) + vec3(.470, .225, .095) * dr, 0.0, ns, far); // black volcanic sand, golden in the south
	lay(s, 7.0, peb * base * ik, p * .5, dx * .5, dy * .5, mix(vec3(.112, .114, .118), red * .72, dr), .0, 1.4 * ns, far);
	vec3 col = s.c, nd = s.n; float ro = s.r, ao = s.ao, w = s.w;
	if (rock * ik > .02) { // triplanar scanned rock, at two scales so cliffs read from afar
		vec3 b = pow(abs(N), vec3(3.0)); b /= b.x + b.y + b.z; float k = 0.0; vec3 rc = vec3(0), rn = vec3(0); float rr = 0.0, ra = 0.0;
		vec3 q = wp * .17, qx = dFdx(q), qy = dFdy(q);
		for (int i = 0; i < 3; i++) {
			if (b[i] < .06) continue;
			vec2 u = i == 0 ? q.zy : (i == 1 ? q.xz : q.xy), ux = i == 0 ? qx.zy : (i == 1 ? qx.xz : qx.xy), uy = i == 0 ? qy.zy : (i == 1 ? qy.xz : qy.xy);
			vec4 a = textureGrad(alb, vec3(u, 4.0), ux, uy), n = textureGrad(nra, vec3(u, 4.0), ux, uy);
			vec4 a2 = textureGrad(alb, vec3(u * .16 + .3, 4.0), ux * .16, uy * .16), n2 = textureGrad(nra, vec3(u * .16 + .3, 4.0), ux * .16, uy * .16);
			vec2 t = (n.rg * 2.0 - 1.0) * ns * 1.2 + (n2.rg * 2.0 - 1.0) * 1.3;
			rc += mix(a.rgb, a2.rgb, .3 + .4 * far) * (.55 + .9 * a2.a) * b[i]; rn += (i == 0 ? vec3(0, -t.y, t.x) : (i == 1 ? vec3(t.x, 0, -t.y) : vec3(t.x, -t.y, 0))) * b[i];
			rr += n.b * b[i]; ra += n.a * n2.a * b[i];
		}
		float strata = .82 + .36 * vnoise(vec2(wp.y * .22 + fbm3(p * .02) * 5.0, 3.0));
		rc = mix(rc, vec3(dot(rc, vec3(.33))), .75) * mix(vec3(.50, .53, .57), vec3(.62, .57, .52), fbm3(p * .008)) * strata; float ledge = smoothstep(.52, .78, N.y + (fbm3(p * .5) - .5) * .7 + rn.x * .15) * max(smoothstep(255.0, 170.0, wp.y), tropic) * smoothstep(5.0, 12.0, wp.y); rc = mix(rc, moss_col(p), ledge * .9 * (1.0 - dr) * (1.0 - .6 * desert));
		if (dr > .01) { float lum = dot(rc, vec3(.33)); vec3 bd = red_beds(wp, 1.0 - far * .7) * (.45 + 5.5 * lum); bd *= 1.0 - .45 * smoothstep(.55, .75, vnoise(vec2(p.x + p.y, wp.y * .05) * vec2(.45, 1.0))) * smoothstep(.7, .3, N.y); rc = mix(rc, bd, dr); } // dark streaks where water ran down
		k = pow(rock * rock * ik * .75, 1.5);
		col += rc * k; nd += rn * k; ro += rr * k; ao += ra * k; w += k;
	}
	if (lava * ik > .02) { // hummocks of moss with bare basalt showing in the cracks
		vec4 a = textureGrad(alb, vec3(p * .21, 4.0), dx * .21, dy * .21), n = textureGrad(nra, vec3(p * .21, 4.0), dx * .21, dy * .21); float up = smoothstep(.25, .6, a.a + (N.y - .82) * 1.4 + jit * .5);
		vec4 f1 = textureGrad(alb, vec3(p * 1.1, 0.0), dx * 1.1, dy * 1.1), fn = textureGrad(nra, vec3(p * 1.1, 0.0), dx * 1.1, dy * 1.1); vec3 lc = mix(vec3(dot(a.rgb, vec3(.33))) * .42, moss_col(p) * mix(1.0, dot(f1.rgb, vec3(.33)) * 5.5, .75) * (.7 + .5 * a.a), up); n.rg = mix(n.rg, n.rg * .35 + fn.rg * .65, up); float k = pow(lava * lava * ik, 1.5); col += lc * k; nd += vec3(n.r * 2.0 - 1.0, 0, -(n.g * 2.0 - 1.0)) * 1.1 * ns * k; ro += .95 * k; ao += n.a * k; w += k;
	}
	col /= w; nd /= w; ro /= w; ao /= w;
	if (ice > .01) { // glacier: blue in the crevasses, dirty bands of ash
		float c1 = fbm3(p * .11), hd2 = ground(p) - .25 * (ground(p + vec2(5, 0)) + ground(p - vec2(5, 0)) + ground(p + vec2(0, 5)) + ground(p - vec2(0, 5))); float deep = smoothstep(.15, -1.1, hd2 + (c1 - .5) * .6), ash = smoothstep(.55, .75, fbm3(vec2(dot(p, vec2(.35, .94)) * .09, dot(p, vec2(.94, -.35)) * .006)));
		vec3 ic = mix(vec3(.70, .80, .86), vec3(.05, .30, .47), deep); ic = mix(ic, vec3(.10, .10, .105), ash * .55); col = mix(col, ic, ice * (1.0 - snow * .6)); ro = mix(ro, mix(.55, .18, deep), ice); nd = mix(nd, vec3(c1 - .5, 0, fbm3(p * .13 + 9.0) - .5) * .8, ice * .7);
	}
	{ float pv = smoothstep(.25, .6, m2.a) * max(step(p.y, 400.0), tropic) * smoothstep(25.0, 60.0, d) * (1.0 - smoothstep(.5, .9, snow_cover) * .7); col = mix(col, vec3(.062, .064, .070), pv); ro = mix(ro, .85, pv); } // distant asphalt; close by it is a mesh of its own
	vec3 lit = vec3(0.0);
	if (ash > .01) { // black cinder with a breath of rust near the vents
		vec4 a = textureGrad(alb, vec3(p * .5, 7.0), dx * .5, dy * .5), n = textureGrad(nra, vec3(p * .5, 7.0), dx * .5, dy * .5); float l = dot(a.rgb, vec3(.33)), rust = smoothstep(.52, .72, fbm3(p * .021 + wp.y * .01)) * smoothstep(180.0, 300.0, wp.y);
		vec3 ac = mix(vec3(.030, .029, .031), vec3(.115, .042, .024), rust) * (.45 + 3.2 * l) * mix(1.0, 1.35, tr); float k = ash * (1.0 - snow); col = mix(col, ac, k); ro = mix(ro, .92, k); nd = mix(nd, vec3(n.r * 2.0 - 1.0, 0, -(n.g * 2.0 - 1.0)) * .9 * ns, k * .8);
	}
	if (geo > .01) { // pale sinter with orange mats of bacteria towards the pools
		float a = m3.g + (fbm3(p * .5) - .5) * .30, rim = fbm3(p * 1.9); vec3 gc = mix(vec3(.27, .23, .175), vec3(.37, .345, .30), rim); gc = mix(gc, vec3(.44, .27, .10), smoothstep(.55, .72, a)); gc = mix(gc, vec3(.36, .12, .025), smoothstep(.74, .92, a)); gc *= .72 + .5 * vnoise(p * 6.0);
		float k = geo * (1.0 - tr * .8); col = mix(col, gc, k); ro = mix(ro, mix(.8, .25, smoothstep(.6, .85, a)), k); nd = mix(nd, vec3(rim - .5, 0, fbm3(p * 1.9 + 20.0) - .5) * .5, k * .8);
	}
	if (m3.b > .01) { // flower rows; the plants themselves take over close by
		float row = abs(fract(p.y / ROWS) - .5) * 2.0, fw = clamp(ROWS / max(length(vec2(dFdx(p.y), dFdy(p.y))) * 3.0, .001), 0.0, 1.0), crop = mix(.62, smoothstep(.75, .35, row), fw); vec3 soil = vec3(.085, .060, .040) * (.7 + .6 * vnoise(p * 5.0)), leaf = mix(vec3(.055, .085, .030), vec3(.10, .085, .045), winter);
		vec3 fl = mix(leaf, bloom(p), in_bloom() * mix(.25, .85, smoothstep(25.0, 70.0, d))); float k = m3.b * (1.0 - tr) * (1.0 - snow); col = mix(col, mix(soil, fl * (.8 + .4 * vnoise(p * 3.0)), crop), k); ro = mix(ro, .95, k);
	}
	col = mix(col, mix(vec3(.30, .17, .035), vec3(.42, .27, .05), fbm3(p * 2.3)) * (.35 + 9.0 * dot(col, vec3(.33))) * .8, smoothstep(.2, .7, m3.a + jit * .4) * (1.0 - tropic) * (1.0 - tr) * (1.0 - snow) * .55); // fallen birch leaves
	if (tropic * m3.a > .02) { // rice paddies: standing water between the plants, some fields just flooded
		float k = smoothstep(.3, .6, m3.a), wetf = smoothstep(.42, .5, vnoise(vec2(floor(wp.y / 1.55) * 7.3, floor(wp.y / 1.55) * 3.1) + p * .006)); col = mix(col, mix(vec3(.10, .15, .022), vec3(.050, .046, .026), max(wetf, smoothstep(40.0, 10.0, d) * .7)), k); ro = mix(ro, mix(.55, .05, wetf), k); nd *= 1.0 - k * .95;
	}
	if (m2.b > .02) { // molten rock: black plates drifting apart over the glow
		float hot = smoothstep(.25, .75, m2.b + jit * .25); vec2 dn = N.xz * 2.0; float t = TIME * .10; vec2 q = p * .13; float ph = fract(t), p2 = fract(t + .5), mixk = abs(ph * 2.0 - 1.0);
		vec2 fl = length(dn) > .01 ? normalize(dn) * smoothstep(.0, .2, length(dn)) : vec2(sin(p.y * .05), cos(p.x * .05)) * .25; float a1 = abs(fbm3(q - fl * ph * .9 + 3.0) - .5), a2 = abs(fbm3(q - fl * p2 * .9 + 11.0) - .5), cr = mix(a1, a2, mixk);
		float seam = smoothstep(.075, .0, cr), warm = smoothstep(.2, .0, cr); col = mix(col, vec3(.022, .020, .021), hot); ro = mix(ro, .7, hot); lit = (vec3(1.0, .16, .012) * warm * .7 + vec3(1.0, .42, .07) * seam * 5.0) * hot * (.8 + .2 * sin(TIME * 1.3 + p.x * .1)) + vec3(1.0, .12, .01) * (smoothstep(.02, .4, m2.b) - hot) * .5;
	}
	// tyre tracks around the car, then puddles in wet ruts
	float near = smoothstep(50.0, 40.0, max(abs(p.x - car_pos.x), abs(p.y - car_pos.z)));
	if (near > 0.0) {
		vec2 tu = p / TRACK; float e = 1.0 / 2048.0, t = texture(track_tex, tu).r * near;
		vec2 tg = vec2(texture(track_tex, tu + vec2(e, 0)).r - texture(track_tex, tu - vec2(e, 0)).r, texture(track_tex, tu + vec2(0, e)).r - texture(track_tex, tu - vec2(0, e)).r) * near;
		float soft = 1.0 - rock; nd += vec3(tg.x, 0, tg.y) * (.45 + 5.0 * rut_depth(p, wp.y)) * soft; ao *= 1.0 - t * .35 * soft;
		col *= 1.0 - t * soft * mix(.34, .20, snow); ro = mix(ro, ro * .75, t * m.g);
	}
	float hd = ground(p) - .25 * (ground(p + vec2(2.2, 0)) + ground(p - vec2(2.2, 0)) + ground(p + vec2(0, 2.2)) + ground(p - vec2(0, 2.2)));
	float pud = smoothstep(.02, .075, -hd - .02 + jit * .05 + rain_wet * .035) * smoothstep(.5, .78, m.g + rain_wet * .4) * smoothstep(.55, .9, m.r) * step(.988, N.y + .03) * ik;
	float damp = max(max(m.g * .35, rain_wet * .8), pud) * ik + smoothstep(.9, .15, wp.y) * sand * .7;
	col *= 1.0 - damp * .38; ro = mix(ro, ro * .55, damp);
	col = mix(col, mix(vec3(.045, .035, .024), vec3(.150, .070, .040), tropic * (1.0 - moor)), pud * .85); ro = mix(ro, .04, pud); { vec2 rr = vec2(0.0); if (rain_wet > .3 && pud > .1 && d < 40.0) { vec2 g = p * 5.0, c = floor(g), h = hash22(c); float q = fract(TIME * 1.3 + h.x), l = length(fract(g) - .5); rr = (fract(g) - .5) / max(l, .02) * sin((l - q * .5) * 60.0) * smoothstep(.08, .0, abs(l - q * .5)) * (1.0 - q); } nn += rr * .25; N = normalize(vec3(nn.x, N.y, nn.y)); } nd *= 1.0 - pud * .97;
	col *= .86 + .28 * fbm3(p * .02 + 9.0);
	EMISSION = max(lit, 0.0) * 1.6; ALBEDO = col * shade_at(p); ROUGHNESS = clamp(ro, .03, 1.0); AO = mix(ao, 1.0, .25); SPECULAR = mix(mix(.35, .08, tropic * g), .5, pud);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(N + nd), 0.0)).xyz);
}
