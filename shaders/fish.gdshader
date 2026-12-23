shader_type spatial;
// A school of fish. Each one follows the same long loop round the middle of the school, some way behind the next, and swims with its whole body.
render_mode cull_disabled, specular_schlick_ggx;
#define ONLY_NOISE
#include "world.gdshaderinc"
#include "caustic.gdshaderinc"
uniform vec3 back : source_color = vec3(.05, .13, .17);
uniform vec3 belly : source_color = vec3(.72, .78, .80);
uniform float bars = 0.0;
uniform float pace = .15;
uniform float turn = 0.0;
uniform vec3 size = vec3(4, 1.5, 9);
varying vec3 wp; varying float up; varying float along;
vec3 way(float a, vec4 c, vec3 o) { float r = c.z + .10 * sin(a * 3.0 + c.w * 6.0); return vec3(cos(a) * size.x * r, sin(a * 2.0 + c.y * 4.0) * size.y * .35, sin(a) * size.z * r) + o * vec3(1.0, size.y * .55, 1.0); }
void vertex() {
	float k = length(MODEL_MATRIX[0].xyz); vec3 o = MODEL_MATRIX[3].xyz - NODE_POSITION_WORLD; float a = TIME * pace * (.96 + .08 * INSTANCE_CUSTOM.y) + INSTANCE_CUSTOM.x;
	o *= vec3(2.0, 1.6, 2.0); vec3 p = way(a, INSTANCE_CUSTOM, o), q = way(a + sign(pace) * .02, INSTANCE_CUSTOM, o), f = normalize(q - p), x = normalize(cross(vec3(0, 1, 0), f)), y = cross(f, x);
	vec3 v = VERTEX * k; up = NORMAL.y; along = UV.x; v.x += sin(UV.x * 5.0 - TIME * (7.0 + 5.0 * INSTANCE_CUSTOM.y) / max(k * 1.0, .5) + INSTANCE_CUSTOM.w * 6.28) * UV.x * UV.x * .075 * (length(size) > 20.0 ? 2.4 : 1.0) * (abs(pace) * 6.0);
	vec3 w = p + x * v.x + y * v.y + f * v.z; float c = cos(turn), s = sin(turn); mat3 T = mat3(vec3(c, 0, -s), vec3(0, 1, 0), vec3(s, 0, c));
	wp = T * w + NODE_POSITION_WORLD; vec3 n = T * (x * NORMAL.x + y * NORMAL.y + f * NORMAL.z); VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz; NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	MODELVIEW_MATRIX = VIEW_MATRIX;
}
void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL; vec3 c = mix(belly, back, smoothstep(-.35, .45, up + (bars > 5.0 ? .25 * sin(along * 60.0) * step(0.0, up) : 0.0)));
	if (bars > 0.0 && bars < 5.0) c = mix(c, vec3(.88), smoothstep(.36, .44, abs(fract(along * bars + .1) - .5)) * step(along, .9));
	float eye = smoothstep(.022, .014, length(vec2(along - .12, (UV.y - .62) * .30))); c = mix(c, vec3(.01), eye);
	ALBEDO = c * (.75 + 1.4 * caustic(wp, TIME)); ROUGHNESS = .32; METALLIC = bars > 5.0 ? .45 : 0.0; SPECULAR = .6;
}
