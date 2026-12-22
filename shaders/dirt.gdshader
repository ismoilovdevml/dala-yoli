shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform float mud = 0.0; uniform float wet = 0.0; uniform vec3 color : source_color = vec3(.215, .18, .145); uniform float base_y = .35;
uniform mat4 to_car; varying vec3 lp; varying vec3 ln;
float h13(vec3 p) { p = fract(p * .1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(mix(h13(i), h13(i + vec3(1,0,0)), f.x), mix(h13(i + vec3(0,1,0)), h13(i + vec3(1,1,0)), f.x), f.y), mix(mix(h13(i + vec3(0,0,1)), h13(i + vec3(1,0,1)), f.x), mix(h13(i + vec3(0,1,1)), h13(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	float n = n3(lp * 5.0) * .5 + n3(lp * 17.0) * .3 + n3(lp * 60.0) * .2, sp = n3(lp * 85.0) * n3(lp * 38.0 + 5.0);
	float low = smoothstep(1.25, base_y, lp.y + (n - .5) * .7), dust = .16 * mud * smoothstep(.2, .9, n);
	float a = max(smoothstep(1.0 - mud * .75, 1.12 - mud * .6, low * .72 + n * .42), smoothstep(.52 - .2 * mud, .60 - .2 * mud, sp) * low * step(.05, mud));
	ALPHA = clamp(max(a * .96, dust), 0.0, 1.0); ALBEDO = color * (.65 + .6 * n); ROUGHNESS = mix(.95, .35, wet); SPECULAR = .3;
}
