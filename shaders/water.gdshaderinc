// Shared by the sea, the lake and the rivers: mirror reflections and the rings the car leaves on the water.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(z) ((z) * 2.0 - 1.0) // clip space runs from -1 to 1 in the browser
#else
#define NDC_Z(z) (z)
#endif
vec3 dpos(vec2 uv, mat4 ip) { vec4 q = ip * vec4(uv * 2.0 - 1.0, NDC_Z(textureLod(depth, uv, 0.0).r), 1.0); return q.xyz / q.w; }
// Marches the reflected ray through the depth buffer so shores, trees and mountains mirror in the water.
vec4 mirror(vec3 o, vec3 dir, mat4 P, mat4 ip, float j) {
	float t = .4 + j * .6; vec3 last = o;
	for (int i = 0; i < 28; i++) {
		vec3 p = o + dir * t; if (p.z > -.05) break; vec4 c = P * vec4(p, 1.0); vec2 u = c.xy / c.w * .5 + .5; if (u.x < 0.0 || u.x > 1.0 || u.y < 0.0 || u.y > 1.0) break;
		float gap = dpos(u, ip).z - p.z;
		if (gap > 0.0 && gap < 1.0 + t * .30) {
			vec3 a = last, b = p; for (int k = 0; k < 5; k++) { vec3 m = (a + b) * .5; vec4 cm = P * vec4(m, 1.0); vec2 um = cm.xy / cm.w * .5 + .5; if (dpos(um, ip).z > m.z) b = m; else a = m; u = um; }
			vec2 e = smoothstep(vec2(0), vec2(.10), u) * smoothstep(vec2(1), vec2(.90), u); return vec4(textureLod(screen, u, clamp(t * .004, 0.0, 2.0)).rgb, e.x * e.y);
		}
		last = p; t *= 1.32; t += .25;
	}
	return vec4(0);
}
uniform vec4 rip[20]; // x, z, birth time, strength
// Slope (xy) and foam (z) of the wake. Each ring spreads out and dies within three seconds.
vec3 wake(vec2 p, float clock) {
	vec3 o = vec3(0.0); if (distance(p, car_pos.xz) > 45.0) return o;
	for (int i = 0; i < 20; i++) {
		float age = clock - rip[i].z; if (age < 0.0 || age > 3.2 || rip[i].w <= 0.0) continue;
		vec2 v = p - rip[i].xy; float r = length(v) + .001, R = .35 + age * 2.1, x = (r - R) / (.35 + age * .28), k = rip[i].w * exp(-age * 1.1) * exp(-x * x);
		o.xy += v / r * k * cos(x * 4.2); o.z += rip[i].w * exp(-age * 1.5) * exp(-r * r / (.35 + age * 1.6)) * .55;
	}
	return o;
}
