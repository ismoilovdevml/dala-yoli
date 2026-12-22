shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// Mud and drops on the windscreen, drawn from the picture kept by windscreen.gd.
uniform sampler2D film : filter_linear, repeat_disable;
uniform mat4 to_car;
uniform vec3 base; uniform vec3 along; uniform vec3 outward;
uniform vec3 mud : source_color = vec3(.12, .10, .08);
varying vec3 lp; varying vec3 ln;
void vertex() { ln = normalize((to_car * vec4(NORMAL, 0.0)).xyz); lp = (to_car * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 d = lp - base; vec2 uv = vec2((lp.x + .8) * 120.0 / 192.0, (dot(d, along) + .05) * 120.0 / 116.0);
	if (abs(normalize(ln).x) > .72 || abs(dot(d, outward)) > .33 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) discard;
	vec2 f = texture(film, uv).rg; vec2 px = vec2(1.0 / 192.0, 1.0 / 116.0);
	float gx = texture(film, uv + vec2(px.x, 0.0)).g - texture(film, uv - vec2(px.x, 0.0)).g, gy = texture(film, uv + vec2(0.0, px.y)).g - texture(film, uv - vec2(0.0, px.y)).g;
	float m = smoothstep(.22, .55, f.r), w = smoothstep(.25, .6, f.g) * (1.0 - m), up = clamp(.5 - gy * .9, 0.0, 1.0);
	// a drop is a small lens: it shows the scene upside down, so its lower edge is bright and its upper edge dark
	ALBEDO = mix(mix(vec3(.10, .12, .13), vec3(.62, .68, .74), up), mud * (.7 + .5 * f.r), m); ALPHA = max(m * .95, w * (.16 + .34 * clamp(abs(gx) + abs(gy), 0.0, 1.0)));
	ROUGHNESS = mix(.08, .9, m); SPECULAR = .4; BACKLIGHT = mud * m * 1.6;
}
