// Plan of the glass tunnel where it goes through the surface: x, z and half its width there. Inside it there is no sea.
uniform vec4 tube[24];
bool in_tube(vec2 p) {
	for (int i = 0; i < 23; i++) { vec2 a = tube[i].xy, d = tube[i + 1].xy - a; float l = dot(d, d); if (l < .01) continue; float k = clamp(dot(p - a, d) / l, 0.0, 1.0), w = mix(tube[i].z, tube[i + 1].z, k); if (w > .05 && distance(p, a + d * k) < w) return true; }
	return false;
}
