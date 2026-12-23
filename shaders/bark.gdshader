shader_type spatial;
render_mode world_vertex_coords;
#include "world.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float green = .55; // moss at the foot
uniform vec3 tint : source_color = vec3(1.0);
uniform float give = 1.0;  // how easily the trunk bends
uniform vec2 lod = vec2(-1.0, 1e6);
varying float ao; varying flat float fade; varying float hh; varying vec3 wp;
void vertex() {
	vec3 org = MODEL_MATRIX[3].xyz; float d = distance(org.xz, cam_pos.xz); ao = COLOR.g; hh = VERTEX.y - org.y;
	fade = min(smoothstep(lod.x - 12.0, lod.x, d), 1.0 - smoothstep(lod.y - 12.0, lod.y, d));
	VERTEX += tree_lean(org.xz, max(hh, 0.0), TIME, give); wp = VERTEX;
	if (fade <= 0.0) VERTEX = org;
}
void fragment() {
	if (!IN_SHADOW_PASS && blocks_view(wp, FRAGCOORD.xy)) discard;
	if (fade < .999 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(.06711056, .00583715)))) > fade) discard;
	ALBEDO = mix(texture(tex, UV).rgb * tint, vec3(.055, .07, .025), smoothstep(1.4, .1, hh) * green) * mix(.6, 1.0, ao);
	NORMAL_MAP = texture(nrm, UV).rgb; ROUGHNESS = .9; AO = ao; SPECULAR = .25;
}
