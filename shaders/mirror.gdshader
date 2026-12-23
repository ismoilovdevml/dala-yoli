shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A slice of the picture behind the car, turned left to right as in a real mirror.
uniform sampler2D rear : source_color, filter_linear, repeat_disable;
uniform vec2 part = vec2(.3, .7);
uniform vec2 shape = vec2(.25, .07);
void fragment() {
	vec2 u = UV; float w = (part.y - part.x) * 768.0 / 224.0, h = clamp(w * shape.y / shape.x, .05, 1.0); // keep the proportions
	vec2 s = vec2(mix(part.y, part.x, u.x), .5 + (u.y - .5) * h);
	vec2 c = abs(u - .5) * shape * 2.0 - (shape - vec2(.018)); float r = length(max(c, 0.0)) / .018; if (r > 1.0) discard;
	ALBEDO = texture(rear, s).rgb * vec3(.90, .94, .95) * mix(1.0, .25, smoothstep(.75, 1.0, r));
}
