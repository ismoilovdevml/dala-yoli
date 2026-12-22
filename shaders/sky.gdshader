shader_type sky;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
render_mode use_half_res_pass;
#endif
// Single-scattering atmosphere, ray-marched moving clouds, moon and stars.
uniform sampler3D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(0.0, .3, 1.0);
uniform vec3 moon_dir = vec3(0.0, .6, -1.0);
uniform float cover = .45;
uniform float storm = 0.0;
uniform vec2 drift = vec2(0.0);
uniform float exposure = 1.0;
uniform vec3 cloud_light = vec3(1.0); // sunlight reaching cloud height, computed once on the CPU
uniform vec3 zenith = vec3(.2, .4, .8);
const vec3 BR = vec3(5.8e-6, 13.5e-6, 33.1e-6); const float BM = 8e-6; const float RP = 6360e3, RA = 6420e3;

vec2 sph(vec3 o, vec3 d, float r) { float b = dot(o, d), c = dot(o, o) - r * r, h = b * b - c; if (h < 0.0) return vec2(-1.0); h = sqrt(h); return vec2(-b - h, -b + h); }
vec3 sun_through(vec3 p) { // transmittance towards the sun
	float t = sph(p, sun_dir, RA).y / 5.0; float r = 0.0, m = 0.0;
	for (int i = 0; i < 5; i++) { float h = length(p + sun_dir * (float(i) + .5) * t) - RP; if (h < -20000.0) return vec3(0.0); h = max(h, 0.0); r += exp(-h / 8000.0) * t; m += exp(-h / 1200.0) * t; }
	return exp(-(BR * r + BM * 1.1 * m) - vec3(.65, 1.88, .085) * 1e-6 * r * .35 * 3.0);
}
vec3 atmos(vec3 d, int N) {
	vec3 o = vec3(0, RP + 150.0, 0); d.y = max(d.y, .0015); d = normalize(d); float T = sph(o, d, RA).y; float r = 0.0, m = 0.0, prev = 0.0; vec3 R = vec3(0), M = vec3(0);
	for (int i = 0; i < N; i++) { float x = (float(i) + 1.0) / float(N), t = T * x * x, dt = t - prev; vec3 p = o + d * (t - dt * .5); prev = t; float h = max(length(p) - RP, 0.0), hr = exp(-h / 8000.0) * dt, hm = exp(-h / 1200.0) * dt; r += hr; m += hm; vec3 a = sun_through(p) * exp(-(BR * r + BM * 1.1 * m)); R += a * hr; M += a * hm; }
	float mu = dot(d, sun_dir), g = .78, pr = .0597 * (1.0 + mu * mu), pm = .1194 * ((1.0 - g * g) * (1.0 + mu * mu)) / ((2.0 + g * g) * pow(1.0 + g * g - 2.0 * g * mu, 1.5));
	vec3 c = (R * BR * pr + M * BM * pm) * 22.0; float day = smoothstep(-.12, .12, sun_dir.y); c += R * BR * 1.1 * day; // cheap multiple scattering
	c *= vec3(1.05, .93, 1.06); return c + vec3(.0010, .0018, .0042) * (1.0 - smoothstep(-.2, 0.0, sun_dir.y));
}
float dens(vec3 p, bool fine) {
	float h = (p.y - 1500.0) / 1700.0; if (h < 0.0 || h > 1.0) return 0.0; vec3 q = vec3(p.x + drift.x, p.y * 1.4, p.z + drift.y);
	float base = texture(noise, q * .000052).r, mid = texture(noise, q * .00019 + .3).r; float n = base * .68 + mid * .32;
	float prof = smoothstep(0.0, .12, h) * smoothstep(1.0, mix(.35, .7, storm), h); float c = mix(.60, .30, clamp(cover, 0.0, 1.0));
	float v = clamp((n * prof - c) / (1.0 - c) * 2.6, 0.0, 1.0); if (v <= 0.0 || !fine) return v;
	float e = texture(noise, q * .0009 + vec3(drift.x * .0002, 0, 0)).r * .65 + texture(noise, q * .0031).r * .35; return clamp(v - (1.0 - e) * .42 * (1.0 - v), 0.0, 1.0);
}
vec4 clouds(vec3 d, vec2 px, int N, int LN) {
	if (d.y < .012) return vec4(0, 0, 0, 1); float t0 = 1500.0 / d.y, t1 = min(3200.0 / d.y, t0 + 14000.0); if (t0 > 60000.0) return vec4(0, 0, 0, 1);
	float dt = (t1 - t0) / float(N), t = t0 + dt * fract(52.9829189 * fract(dot(px, vec2(.06711056, .00583715)))), T = 1.0; vec3 L = vec3(0);
	vec3 light = cloud_light; vec3 l = sun_dir.y > -.09 ? normalize(sun_dir + vec3(0, .06, 0)) : moon_dir;
	vec3 zen = zenith, hor = atmos(normalize(vec3(d.x, .06, d.z)), 6); float mu = dot(d, l); float ph = mix(.10 * (1.0 - .64) / pow(1.64 - 1.6 * mu * .98, 1.5) * .8, .075, .45);
	for (int i = 0; i < N; i++) {
		vec3 p = d * t; float v = dens(p, LN > 3);
		if (v > .003) {
			float s = 0.0, ls = 90.0; vec3 q = p; for (int k = 0; k < LN; k++) { q += l * ls; s += dens(q, false) * ls; ls *= LN > 3 ? 2.0 : 3.2; }
			float sg = mix(.0085, .017, storm), h = (p.y - 1500.0) / 1700.0; float sh = exp(-s * sg) * .8 + exp(-s * sg * .22) * .2; float pow_ = 1.0 - exp(-v * 5.0) * .6;
			vec3 c = light * sh * ph * pow_ * 1.9 + mix(hor, zen, .45) * mix(.5, 1.05, h) * mix(1.0, .55, storm); float a = exp(-v * sg * dt);
			L += T * (1.0 - a) * c; T *= a; if (T < .02) { T = 0.0; break; }
		}
		t += dt;
	}
	float haze = exp(-t0 / 26000.0); L = mix(hor * (1.0 - T), L, haze); return vec4(L, T);
}
void sky() {
	vec3 d = EYEDIR; d.y = abs(d.y);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	{ // no half-resolution pass in this renderer
#else
	if (AT_HALF_RES_PASS) { vec4 c = clouds(d, FRAGCOORD.xy, 30, 4); COLOR = c.rgb; ALPHA = c.a; }
	else {
#endif
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 c = atmos(d, AT_CUBEMAP_PASS ? 6 : 12); vec4 cl = AT_CUBEMAP_PASS ? clouds(d, FRAGCOORD.xy, 8, 2) : clouds(d, FRAGCOORD.xy, 10, 2);
#else
		vec3 c = atmos(d, AT_CUBEMAP_PASS ? 6 : 12); vec4 cl = AT_CUBEMAP_PASS ? clouds(d, FRAGCOORD.xy, 8, 2) : vec4(HALF_RES_COLOR.rgb, HALF_RES_COLOR.a);
#endif
		if (!AT_CUBEMAP_PASS) {
			float mu = dot(d, sun_dir); vec3 st = sun_through(vec3(0, RP + 200.0, 0)); c += st * (smoothstep(.99995, .99998, mu) * 260.0 + pow(max(mu, 0.0), 900.0) * .9);
			float mo = smoothstep(.99990, .99993, dot(d, moon_dir)); float nt = smoothstep(.02, -.12, sun_dir.y); c += vec3(.9, .92, 1.0) * mo * (.25 + nt);
			vec3 q = floor(d * 380.0); float s = fract(sin(dot(q, vec3(12.99, 78.23, 37.72))) * 43758.5); c += vec3(.8, .9, 1.0) * step(.9985, s) * nt * (.06 + .5 * fract(s * 991.0)) * smoothstep(0.0, .3, d.y) * smoothstep(.75, .2, length(fract(d * 380.0) - .5));
		}
		c = mix(c, vec3(dot(c, vec3(.33))) * vec3(.82, .88, .95) * .55, storm * .75); COLOR = (c * cl.a + cl.rgb) * exposure;
	}
}
