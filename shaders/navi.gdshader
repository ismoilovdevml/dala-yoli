shader_type spatial;
// The screen in the dashboard: the map turns with the car, which stays in the middle.
render_mode unshaded, shadows_disabled;
uniform sampler2D map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D frame : source_color, filter_linear_mipmap;
uniform vec2 at = vec2(0.0);  // the car on the map, m
uniform vec2 ahead = vec2(0.0, -1.0); // which way it points on the map
uniform float aspect = 1.8;
uniform float day = 1.0;
uniform float span = 420.0;   // metres across
void fragment() {
	vec2 p = (UV - vec2(.5, .60)) * vec2(aspect, 1.0) / aspect * span; vec2 q = at + vec2(-ahead.y, ahead.x) * p.x - ahead * p.y;
	vec3 m = texture(map, (q + 2048.0) / 4096.0).rgb; m = mix(m * 1.5 + .03, m * .55, 1.0 - day);
	vec2 k = (UV - vec2(.5, .60)) * vec2(aspect, 1.0); float a = max(abs(k.x) * .90 - (k.y + .050) * .44, k.y - .045), b = length(k - vec2(0.0, .055)) - .038; float e = fwidth(k.y) * 1.5; float arrow = max(a, -b);
	m = mix(m, vec3(1.0), smoothstep(e, -e, arrow - .012)); m = mix(m, vec3(.95, .25, .08), smoothstep(e, -e, arrow)); vec4 f = texture(frame, UV); m = mix(m, f.rgb * mix(.7, 1.1, day), f.a);
	ALBEDO = m * mix(.55, 1.0, day);
}
