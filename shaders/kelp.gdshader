shader_type spatial;
render_mode cull_disabled;
#define ONLY_NOISE
#include "world.gdshaderinc"
#include "caustic.gdshaderinc"
varying vec3 wp; varying float h;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; h = UV.x; float a = TIME * .55 + wp.x * .07 + wp.z * .05; wp.xz += vec2(sin(a) + .3 * sin(a * 2.3 + UV.y * 3.0), cos(a * .8) * .6) * h * h * 1.7 + vec2(sin(a * 2.0 + UV.x * 20.0), cos(a * 1.7)) * UV.y * .10; VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz; }
void fragment() { if (!FRONT_FACING) NORMAL = -NORMAL; ALBEDO = mix(vec3(.035, .048, .010), vec3(.17, .145, .030), h) * (.8 + 1.5 * caustic(wp, TIME)); ROUGHNESS = .55; BACKLIGHT = vec3(.16, .15, .03); }
