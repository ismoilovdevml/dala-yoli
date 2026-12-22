shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A lit lamp: a camera-facing glow with a hot core, a soft halo and a faint streak. It is brightest when you look
// straight into the lamp and stays the same size on screen from far away, as real headlights do.
uniform vec3 color : source_color = vec3(1.0, .93, .82);
uniform float power = 0.0;
uniform float size = .34;
uniform float beam = 0.0; // 1 headlamp: blinding on the axis, dim from the side
varying float look;
void vertex() {
	vec3 o = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, f = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	float d = length(o), c = dot(f, -o / d);
	look = smoothstep(.02, .35, c) * mix(1.0, .22 + 1.5 * pow(max(c, 0.0), 10.0), beam) * power;
	float s = size * (1.0 + d * .035) * (1.0 + .5 * beam * pow(max(c, 0.0), 10.0));
	POSITION = PROJECTION_MATRIX * vec4(o * (1.0 - min(.14 / d, .5)) + vec3(VERTEX.xy * s, 0.0), 1.0);
	if (look < .002) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p), e = smoothstep(1.0, .6, r);
	float core = exp(-r * r * 150.0) * 6.0, halo = exp(-r * 7.0) * .42, streak = exp(-abs(p.y) * 46.0) * exp(-abs(p.x) * 4.5) * .35 * beam;
	ALBEDO = (mix(color, vec3(1.0), .55 * beam * exp(-r * r * 90.0)) * (core + halo + streak)) * e * look;
}
