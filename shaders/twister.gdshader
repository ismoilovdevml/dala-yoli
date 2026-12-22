shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, diffuse_lambert_wrap, specular_disabled;
// A rope of spinning dust and condensation. Alpha falls off where the surface turns edge-on, so the tube reads as volume.
#include "world.gdshaderinc"
uniform float now = 0.0; uniform float spin = 1.0; uniform float grow = 0.0; uniform float shell = 0.0;
varying vec3 lp;
void vertex() {
	float y = UV.y; float a = atan(VERTEX.z, VERTEX.x) ; lp = vec3(cos(a), y, sin(a));
	float r = (9.0 + 26.0 * y + 120.0 * pow(y, 4.5)) * (1.0 + shell * .55) * (.8 + .4 * vnoise(vec2(a * 1.6 + now * spin, y * 9.0 - now * .6)));
	VERTEX.xz = vec2(cos(a), sin(a)) * r; VERTEX.x += (sin(y * 4.0 + now * .33) * 38.0 + sin(y * 9.0 - now * .6) * 10.0) * y; VERTEX.z += sin(y * 3.1 - now * .27) * 34.0 * y;
	NORMAL = normalize(vec3(cos(a), -.25, sin(a)));
}
void fragment() {
	float a = atan(lp.z, lp.x), k = 6.2832, y = lp.y; float s = now * spin * (1.5 - y * .8);
	vec2 u = vec2(a + s, y * 7.0 - now * .25 + a * .35);
	float n = vnoise(vec2(cos(a + s), sin(a + s)) * 2.2 + y * 14.0) * .5 + vnoise(vec2(cos(a + s * 1.3), sin(a + s * 1.3)) * 5.0 + vec2(y * 34.0, -now)) * .32 + vnoise(vec2(cos(a + s * 1.7), sin(a + s * 1.7)) * 11.0 + y * 70.0) * .18;
	float face = abs(dot(NORMAL, VIEW)); ALPHA = smoothstep(.10, .75, face) * smoothstep(.24 + shell * .16, .62 + shell * .15, n) * mix(.95, .42, shell) * grow * smoothstep(1.0, .86, y);
	ALBEDO = mix(mix(vec3(.20, .165, .13), vec3(.30, .31, .33), smoothstep(.0, .35, y)), vec3(.13, .135, .15), n * .6); ROUGHNESS = 1.0; BACKLIGHT = vec3(.08);
}
