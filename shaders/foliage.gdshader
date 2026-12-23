shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap;
#include "world.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 back : source_color = vec3(.35, .45, .10);
uniform float hue = .25;
uniform float cut = .42;
uniform vec2 lod = vec2(-1.0, 1e6); // visible between these camera distances
uniform float sway = 1.0;
uniform float give = 1.0;            // how easily the trunk bends; on stiff trunks the branches move instead
uniform float conifer = 0.0;
uniform float yield_ = 0.0;          // bushes and ferns are pushed over by the car
uniform bool grown = true;          // uses vertex colour ao/wind authored by gen_plants.py
varying vec3 vc; varying flat float rnd; varying flat float fade; varying vec3 org; varying vec3 wp; varying flat float gold;
void vertex() {
	org = MODEL_MATRIX[3].xyz; gold = textureLod(mask3_tex, map_uv(org.xz), 0.0).a * (1.0 - tropic); rnd = hash12(org.xz); float d = distance(org.xz, cam_pos.xz);
	fade = min(smoothstep(lod.x - 12.0, lod.x, d), 1.0 - smoothstep(lod.y - 12.0, lod.y, d));
	vc = grown ? COLOR.rgb : vec3(UV.y, 1.0, 0.0);
	float h = max(VERTEX.y - org.y, 0.0);
	vec3 g = tree_lean(org.xz, h, TIME, give) + (1.0 - give) * vc.r * min(length(gust(org.xz, TIME)), 5.0) * .07 * vec3(1.0, -.35 + .5 * sin(TIME * 1.3 + org.x + VERTEX.y * .35), .35) + sway * vec3(sin(TIME * 3.1 + VERTEX.x * 1.7 + VERTEX.y), sin(TIME * 2.3 + VERTEX.z * 2.1) * .6, cos(TIME * 2.7 + VERTEX.y * 1.3)) * .035 * vc.r * wind;
	VERTEX += g;
	if (yield_ > 0.0) { vec2 away = VERTEX.xz - car_pos.xz; float k = smoothstep(2.5, 1.0, length(away)) * smoothstep(2.6, 1.6, abs(car_pos.y - org.y)); VERTEX.xz += normalize(away + .001) * k * h * .8; VERTEX.y -= k * h * .7; }
	wp = VERTEX;
	if (fade <= 0.0) VERTEX = org;
}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// textureQueryLod is missing here, so the level is worked out from the derivatives
float mip_level(vec2 t) { vec2 a = dFdx(t), b = dFdy(t); return max(0.5 * log2(max(dot(a, a), dot(b, b))), 0.0); }
#define MIP(s, p) mip_level((p) * vec2(textureSize(s, 0)))
#else
#define MIP(s, p) textureQueryLod(s, p).x
#endif
void fragment() {
	if (!IN_SHADOW_PASS && blocks_view(wp, FRAGCOORD.xy)) discard;
	vec4 t = texture(tex, UV); float lv = MIP(tex, UV);
	float a = t.a * (1.0 + max(lv, 0.0) * .28);
	if (fade < .999 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(.06711056, .00583715)))) > fade) discard;
	ALPHA = a; ALPHA_SCISSOR_THRESHOLD = cut;
	vec3 c = t.rgb * tint * mix(.70, .58, conifer) * (1.0 + (rnd - .5) * .5 + (vc.b - .5) * .25);
	c = mix(c, c * vec3(1.5, 1.12, .6), hue * smoothstep(.45, 1.0, rnd));
	c = season_leaf(c, rnd, conifer); if (conifer < .5 && winter > .01 && fract(vc.b * 37.0 + UV.x * 0.0) < winter * .85) discard;
	if (gold > .1 && (conifer) < .5) { float l = dot(c, vec3(.3, .55, .15)); c = mix(c, l * mix(vec3(2.7, 1.55, .13), vec3(2.6, 1.95, .25), fract(rnd * 7.0)), smoothstep(.1, .3, gold) * (1.0 - winter)); } // the grove that is golden all year
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz; float sn = max(snow_cover, smoothstep(-40.0, 60.0, org.y - SNOW_LINE) * (1.0 - tropic)) * smoothstep(.35, .8, abs(up.y) * vc.g + t.g * .6); c = mix(c, vec3(.78, .82, .88), sn * .85);
	float cs = shade_at(org.xz); c *= mix(1.0, .82, rain_wet); ALBEDO = c * mix(.5, 1.0, vc.g) * cs; AO = vc.g; AO_LIGHT_AFFECT = .55; ROUGHNESS = mix(.78, .34, rain_wet * vc.g); SPECULAR = mix(.25, .5, rain_wet);
	BACKLIGHT = cs * back * c * vec3(2.3, 1.9, 1.3) * vc.g;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
