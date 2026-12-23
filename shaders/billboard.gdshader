shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap;
#include "world.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform float near = 300.0;
uniform vec3 size_a = vec3(15.947, 19.826, 10.798); // width of the pictures of the six kinds, m
uniform vec3 size_b = vec3(13.740, 15.298, 13.585);
uniform vec3 give_a = vec3(1.0);  // how easily their trunks bend
uniform vec3 give_b = vec3(1.0);
uniform bool broad = false;     // no conifers among them
varying vec2 uv; varying flat float rnd; varying flat float fade; varying flat float kind; varying flat float cs; varying flat float gold;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; gold = max(abs(o.x), abs(o.z)) < 2040.0 ? textureLod(mask3_tex, map_uv(o.xz), 0.0).a * (1.0 - tropic) : 0.0; float s = length(MODEL_MATRIX[1].xyz); kind = floor(INSTANCE_CUSTOM.x + .5); rnd = hash12(o.xz);
	int k = int(kind); float size = k < 3 ? size_a[k] : size_b[k - 3]; float d = distance(o.xz, cam_pos.xz); fade = smoothstep(near - 12.0, near, d);
	cs = shade_at(o.xz); vec3 f = normalize(vec3(cam_pos.x - o.x, 0.0, cam_pos.z - o.z)), r = vec3(f.z, 0.0, -f.x);
	vec2 q = UV; q.y = 1.0 - q.y; float m = INSTANCE_CUSTOM.y > .5 ? 1.0 : -1.0;
	VERTEX = o + r * (q.x - .5) * size * s * m + vec3(0, q.y * size * s, 0) + tree_lean(o.xz, q.y * size * s, TIME, k < 3 ? give_a[k] : give_b[k - 3]);
	NORMAL = normalize(r * (q.x - .5) * 3.2 * m + vec3(0, .25 + q.y * .5, 0) + f * .55);
	uv = (vec2(mod(kind, 4.0), floor(kind / 4.0)) + clamp(vec2(q.x, 1.0 - q.y), .002, .998)) * vec2(.25, .5);
	if (fade <= 0.0) VERTEX = o;
}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// textureQueryLod is missing here, so the level is worked out from the derivatives
float mip_level(vec2 t) { vec2 a = dFdx(t), b = dFdy(t); return max(0.5 * log2(max(dot(a, a), dot(b, b))), 0.0); }
#define MIP(s, p) mip_level((p) * vec2(textureSize(s, 0)))
#else
#define MIP(s, p) textureQueryLod(s, p).x
#endif
void fragment() {
	vec4 t = texture(atlas, uv); float lv = max(MIP(atlas, uv), 0.0);
	if (fade < .999 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(.06711056, .00583715)))) > fade) discard;
	ALPHA = t.a * (1.0 + lv * .3); ALPHA_SCISSOR_THRESHOLD = .4;
	vec3 c = t.rgb * (1.0 + (rnd - .5) * .5); c = mix(c, c * vec3(1.5, 1.12, .6), .25 * smoothstep(.45, 1.0, rnd));
	float con = broad ? 0.0 : step(kind, 2.5); c = season_leaf(c, rnd, uv.y > .0 ? con : 1.0); c = mix(c, vec3(.62, .67, .74), snow_cover * (con > .5 ? .5 : .3) * smoothstep(.1, .3, t.g + .15));
	if (gold > .1 && con < .5) { float l = dot(c, vec3(.3, .55, .15)); c = mix(c, l * mix(vec3(2.7, 1.55, .13), vec3(2.6, 1.95, .25), fract(rnd * 7.0)), smoothstep(.1, .3, gold) * (1.0 - winter)); } // the grove that is golden all year
	if (con < .5 && winter > .01 && hash12(floor(uv * vec2(700.0, 350.0))) < winter * .5) discard;
	c *= cs; ALBEDO = c * (kind < 2.5 ? 1.25 : 1.15); ROUGHNESS = .9; SPECULAR = .1; BACKLIGHT = c * vec3(.9, 1.1, .4) * (kind < 2.5 ? .5 : 1.4);
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
