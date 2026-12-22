shader_type spatial;
// Falling water: streaks stretch as they accelerate; the edges fray into spray.
render_mode cull_disabled, depth_draw_never, diffuse_lambert_wrap, shadows_disabled;
#include "world.gdshaderinc"
uniform float speed = 1.0; uniform float layer = 0.0;
void vertex() { VERTEX += NORMAL * (vnoise(vec2(UV.x * 5.0, UV.y * 6.0 - TIME * 3.0 * speed)) - .5) * .9 * UV.y; }
void fragment() {
	float y = sqrt(UV.y + .02); vec2 u = vec2(UV.x * 26.0 + layer * 9.0, y * 9.0 - TIME * 1.25 * speed);
	float s = vnoise(u) * .5 + vnoise(u * vec2(2.7, 1.6) + 5.0) * .3 + vnoise(u * vec2(6.0, 2.5)) * .2;
	float e = smoothstep(0.0, .16 + .12 * UV.y, UV.x) * smoothstep(1.0, .84 - .12 * UV.y, UV.x);
	ALPHA = clamp(smoothstep(.22 + .16 * UV.y + (1.0 - e) * .35, .62, s) * e * 1.25, 0.0, .96) * smoothstep(0.0, .03, UV.y + .015);
	ALBEDO = mix(vec3(.55, .68, .72), vec3(.90, .94, .96), smoothstep(.35, .7, s)); ROUGHNESS = .55; SPECULAR = .3; BACKLIGHT = vec3(.35, .42, .45);
}
