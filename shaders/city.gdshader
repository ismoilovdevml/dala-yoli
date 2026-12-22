shader_type spatial;
render_mode world_vertex_coords;
#include "world.gdshaderinc"
uniform float night = 0.0; varying vec3 lp; varying vec3 sc; varying flat float r; varying vec3 on;
void vertex() { lp = VERTEX - MODEL_MATRIX[3].xyz; r = hash12(MODEL_MATRIX[3].xz); on = abs(NORMAL); }
void fragment() {
	vec2 u = vec2(on.x > on.z ? lp.z : lp.x, lp.y) / vec2(4.0, 3.6); vec2 f = fract(u); float w = step(.18, f.x) * step(.28, f.y) * step(on.y, .5);
	vec3 c = mix(vec3(.50, .47, .44), vec3(.28, .30, .34), r); ALBEDO = mix(c, vec3(.06, .08, .1), w * .85); ROUGHNESS = mix(.9, .12, w); METALLIC = w * .3;
	EMISSION = vec3(1.0, .72, .38) * w * step(.52, hash12(floor(u) + r * 91.0)) * night * 2.2;
}
