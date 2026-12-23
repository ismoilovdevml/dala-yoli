shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The picture behind the car, turned left to right as in a real mirror.
uniform sampler2D rear : source_color, filter_linear, repeat_disable;
uniform float gain = 1.0; // the picture was exposed once already: takes the exposure of the main view out again
uniform vec2 shape = vec2(.226, .06); // of a plate with round corners; zero: the mesh has the shape already
void fragment() {
	float r = 0.0; if (shape.x > 0.0) { vec2 c = abs(UV - .5) * shape * 2.0 - (shape - vec2(.018)); r = length(max(c, 0.0)) / .018; if (r > 1.0) discard; }
	ALBEDO = texture(rear, vec2(1.0 - UV.x, UV.y)).rgb * vec3(.90, .94, .95) * mix(1.0, .25, smoothstep(.75, 1.0, r)) * gain;
}
