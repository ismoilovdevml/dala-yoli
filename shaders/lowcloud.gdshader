shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, cull_disabled;
// A bank of low cloud between two heights, marched in front of the finished picture: valley mist from inside, a sea of cloud from above.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler3D noise : filter_linear_mipmap, repeat_enable;
uniform float amount = 0.0;  // 0..1 how closed the bank is
uniform float lo = 80.0;
uniform float hi = 160.0;
uniform vec2 drift = vec2(0.0);
uniform vec3 light = vec3(1.0);
uniform vec3 ambient = vec3(.4);
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
uniform float thick = .02;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
float dens(vec3 p, bool fine) {
	float h = (p.y - lo) / (hi - lo); if (h < 0.0 || h > 1.0) return 0.0;
	vec3 q = vec3(p.x + drift.x, p.y * 1.7, p.z + drift.y); float n = textureLod(noise, q * .00105, 0.0).r * .62 + textureLod(noise, q * .0037 + .4, 0.0).r * .38;
	if (fine) n += (textureLod(noise, q * .0135, 0.0).r - .5) * .16;
	float top = 1.0 - smoothstep(.45, 1.0, h + (.5 - n) * .9), v = smoothstep(.0, .22, n - mix(.62, .16, amount)); return v * top * mix(.22, 1.0, smoothstep(.0, .45, h));
}
void fragment() {
	float z = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	bool open_sky = z <= 0.0; z = max(z, 1e-7);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = z * 2.0 - 1.0; // clip space runs from -1 to 1 in the browser
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); v.xyz /= v.w;
	vec3 o = INV_VIEW_MATRIX[3].xyz, d = mat3(INV_VIEW_MATRIX) * v.xyz; float far = open_sky ? 16000.0 : length(d); d = normalize(d); if (abs(d.y) < 1e-4) d.y = 1e-4;
	float a = (lo - o.y) / d.y, b = (hi - o.y) / d.y, t0 = max(min(a, b), 5.0), t1 = min(max(a, b), min(far, 16000.0)); if (d.y < 0.0) t1 = min(t1, max(-o.y / d.y, 0.0));
	if (t1 <= t0) discard;
	float T = 1.0, mu = dot(d, sun), ph = .55 + .9 * pow(max(mu, 0.0), 6.0) + 2.2 * pow(max(mu, 0.0), 60.0), len = min(t1 - t0, 5200.0), jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(.06711056, .00583715)))), prev = 0.0; vec3 L = vec3(0.0);
	const int N = 26;
	for (int i = 0; i < N; i++) {
		float x = (float(i) + jit) / float(N), t = len * x * (.35 + .65 * x), dt = max(t - prev, len / float(N) * .35); prev = t; vec3 p = o + d * (t0 + t); float s = dens(p, t0 + t < 2500.0); if (s < .004) continue;
		float h = clamp((p.y - lo) / (hi - lo), 0.0, 1.0), up = dens(p + sun * 26.0, false) + dens(p + sun * 70.0, false) * 1.6; float sh = exp(-up * 1.25) * .85 + .15 * exp(-up * .3);
		vec3 c = light * sh * ph * (1.0 - .45 * exp(-s * 5.0)) + ambient * mix(.55, 1.05, h); float k = exp(-s * thick * dt); L += T * (1.0 - k) * c; T *= k; if (T < .02) { T = 0.0; break; }
	}
	float w = exp(-t0 / 9000.0); ALBEDO = L * w; ALPHA = (1.0 - T) * w;
}
