shader_type spatial;
render_mode cull_back;
#define ONLY_NOISE
#include "world.gdshaderinc"
#include "caustic.gdshaderinc"
uniform vec3 tint : source_color = vec3(.8, .3, .2);
varying vec3 wp; varying vec3 own;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 o = MODEL_MATRIX[3].xyz; float a = fract(sin(dot(o.xz, vec2(12.9, 78.2))) * 43758.5); own = mix(tint, tint.grb, a * .30) * mix(.55, 1.15, fract(a * 7.0)); }
void fragment() { float n = vnoise(wp.xz * 14.0 + wp.y * 11.0), m = vnoise(wp.xz * 3.0 + wp.y * 2.0); ALBEDO = own * (.45 + .6 * n + .4 * m) * (.75 + 1.5 * caustic(wp, TIME)); ROUGHNESS = .85; SPECULAR = .2; }
