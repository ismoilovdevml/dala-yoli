shader_type spatial;
// One round instrument behind glass: a lit face, a needle that throws a small shadow, a chrome cap and a reflection of the windows.
render_mode unshaded, shadows_disabled;
uniform sampler2D face : source_color, filter_linear_mipmap_anisotropic;
uniform float value = 0.0;   // 0..1 along the scale
uniform float day = 1.0;     // how bright the cabin is
uniform vec3 hand : source_color = vec3(.95, .16, .04);
float seg(vec2 p, vec2 d, float a, float b, float w) { float t = clamp(dot(p, d), a, b); return length(p - d * t) - w; }
void fragment() {
	vec2 p = (UV - .5) * 2.0; float r = length(p); if (r > 1.0) discard; float a = radians(-120.0 + 240.0 * clamp(value, -.02, 1.03)); vec2 d = vec2(sin(a), -cos(a)); float e = fwidth(r) * 1.2;
	vec3 c = texture(face, UV).rgb * mix(1.25, .85, day); c *= 1.0 - .55 * smoothstep(.05, -.01, seg(p - vec2(.025, .035), d, -.16, .74, .016));
	float n = seg(p, d, -.16, .76, mix(.026, .010, clamp(dot(p, d) / .76, 0.0, 1.0))); c = mix(c, hand * mix(1.35, .95, day), smoothstep(e, -e, n)); float cap = smoothstep(e, -e, r - .115); c = mix(c, vec3(.05 + .09 * clamp(.5 - p.y * 4.0, 0.0, 1.0)), cap);
	c *= smoothstep(1.0, .93, r) * .75 + .25; c += vec3(.55, .62, .70) * day * .035 * smoothstep(.1, .9, -p.y + p.x * .4) * smoothstep(1.0, .85, r); ALBEDO = c;
}
