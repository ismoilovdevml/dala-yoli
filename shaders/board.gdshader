shader_type canvas_item;
// A stained plank of a trail sign: grain, a cut arrow end, worn edges and two bolts.
uniform vec2 size = vec2(400.0, 72.0);
uniform float seed = 0.0;
uniform float tip = 34.0;      // length of the arrow end, 0 for a straight cut
uniform float lit = 0.0;       // 1 when chosen
uniform bool upright = false;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + 1.0), f.x), f.y); }
void fragment() {
	vec2 p = UV * size; vec2 q = upright ? p.yx : p; vec2 s = upright ? size.yx : size;
	float rough = (n(vec2(q.x * .05, seed)) - .5) * 3.0 + (n(vec2(q.x * .4, seed + 7.0)) - .5) * 1.2;
	float e = min(q.y - 2.0 + rough, s.y - q.y - 2.0 + rough); float side = min(q.x - 2.0 + (n(vec2(q.y * .5, seed)) - .5) * 2.0, s.x - q.x - tip * abs(q.y / s.y - .5) * 2.0 - 1.0); e = min(e, side);
	float ring = n(vec2(q.x * .006, q.y * .11) + seed) * 5.0; float g = .5 + .5 * sin((ring + q.y * .05) * 6.0); float fine = n(vec2(q.x * .03, q.y * 1.3)); float crack = smoothstep(.80, .86, n(vec2(q.x * .012, q.y * .55) + 20.0));
	vec3 c = mix(vec3(.205, .128, .078), vec3(.335, .220, .135), g * .55 + fine * .45); c *= 1.0 - .45 * crack; c = mix(c, vec3(.36, .33, .29), .16 * n(q * .02 + seed)); // sun-bleached
	c *= .72 + .28 * smoothstep(0.0, 9.0, e); c += vec3(.10, .08, .05) * smoothstep(3.0, .5, abs(q.y - 3.5)) * .6; c *= 1.0 + .55 * lit;
	if (!upright) { float b = length(p - vec2(24.0, s.y * .5)); c = mix(c, vec3(.10, .09, .08), smoothstep(6.5, 5.5, b)); c = mix(c, vec3(.34, .32, .29), smoothstep(4.0, 1.0, length(p - vec2(22.6, s.y * .5 - 1.6))) * .8); }
	COLOR = vec4(c, smoothstep(0.0, 1.2, e));
}
