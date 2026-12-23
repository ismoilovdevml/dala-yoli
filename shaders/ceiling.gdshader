shader_type spatial;
// The surface of the sea seen from below: a bright window of sky straight up, a dark mirror further out, both broken up by the waves.
render_mode unshaded, cull_front, shadows_disabled;
#define ONLY_NOISE
#include "world.gdshaderinc"
#include "tube.gdshaderinc"
uniform vec3 sun = vec3(0, 1, 0);
uniform float day = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (in_tube(wp.xz)) discard; vec2 p = wp.xz; float t = TIME, e = .35; vec3 v = normalize(wp - CAMERA_POSITION_WORLD);
	vec2 g = vec2(0.0); for (int i = 0; i < 3; i++) { float k = .16 * pow(2.3, float(i)); vec2 q = p * k + vec2(t * .30, t * .22 * (i == 1 ? -1.0 : 1.0)) * (1.0 + float(i) * .5); float h = vnoise(q); g += vec2(vnoise(q + vec2(e, 0)) - h, vnoise(q + vec2(0, e)) - h) / e * .36; }
	vec3 N = normalize(vec3(g.x, 1.0, g.y)); float c = dot(v, N), win = smoothstep(.60, .74, c); vec3 r = refract(v, -N, 1.33); float s = pow(max(dot(normalize(r + 1e-5), sun), 0.0), 60.0);
	vec3 sky = mix(vec3(.30, .72, .80), vec3(.62, .92, .95), smoothstep(.6, 1.0, c)); ALBEDO = (mix(vec3(.012, .115, .15), sky, win) + vec3(1.0, .96, .85) * s * 5.0 * win) * day;
}
