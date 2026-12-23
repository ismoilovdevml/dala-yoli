// Nets of light that waves throw on whatever lies under water. Needs vnoise() from world.gdshaderinc.
float caustic(vec3 p, float t) {
	float under = smoothstep(-.5, -3.0, p.y) * smoothstep(-34.0, -10.0, p.y); if (under <= 0.0) return 0.0;
	vec2 q = p.xz * .42 + p.y * vec2(.12, .07); float a = vnoise(q + vec2(t * .33, t * .21)), b = vnoise(q * 1.37 + vec2(-t * .27, t * .31) + 19.0);
	float k = 1.0 - abs(a - b) * 5.0; return under * pow(max(k, 0.0), 3.0);
}
