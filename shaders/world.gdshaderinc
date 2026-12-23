// Shared by everything that has to agree with the terrain.
// A browser has 16 texture slots and the renderer keeps the last six or so; a shader with too many textures silently reads
// the shadow map instead of its own. So shaders that need little say so before including this file:
// ONLY_NOISE for water, NO_MASKS for rocks and the distant land.
#ifdef ONLY_NOISE
#define NO_MASKS
#endif
global uniform sampler2D noise_tex : filter_linear, repeat_enable; // 256x256 white noise behind vnoise()
#ifndef ONLY_NOISE
global uniform sampler2D height_tex : filter_linear, repeat_disable;
global uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D mask3_tex : filter_linear_mipmap, repeat_disable; // r volcanic ash, g hot spring crust, b flower field, a autumn birches
#endif
#ifndef NO_MASKS
global uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable; // r trail, g wet, b forest, a pebbles
global uniform sampler2D track_tex : filter_linear, repeat_enable;
global uniform sampler2D mask2_tex : filter_linear_mipmap, repeat_disable; // r mossy lava, g glacier ice, b molten lava, a golden sand in the south, asphalt in the north
#endif
global uniform vec3 cam_pos;
global uniform vec3 car_pos;
global uniform float wind;
global uniform vec4 twister_at; // xy = position on the map, z = strength 0..1
global uniform float snow_cover; // 0..1 fresh snow everywhere
global uniform float rain_wet;   // 0..1 soaked ground
global uniform float spring;
global uniform float autumn;
global uniform float winter;
global uniform float tropic;     // 1 on the maps without snow and seasons
global uniform float desert;     // 1 on the American map, where mask3.g says how dry the land is
global uniform float moor;       // 1 on the map of Ireland and Scotland, where mask3.g is heather

global uniform vec4 cloud_shade; // xy = drift, m; z = strength of cloud shadows; w = how much of the sky is covered

const float SNOW_LINE = 262.0;
float snow_line(vec2 p) { return tropic * 9000.0 + SNOW_LINE + 60.0 * smoothstep(520.0, 330.0, length(p + vec2(1400.0, 730.0))); }
const float TRACK = 102.4;     // metres covered by the tyre-track window

float hash12(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec2 hash22(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_tex, (i + f + .5) / 256.0, 0.0).r;
}
float fbm3(vec2 p) { return vnoise(p) * .55 + vnoise(p * 2.3 + 7.1) * .29 + vnoise(p * 5.1 + 3.7) * .16; }
// Shadows of the clouds gliding over the land. Applied to the colour, as the sun lamp itself cannot carry a pattern.
float shade_at(vec2 p) {
	if (cloud_shade.z < .01) return 1.0; vec2 q = (p + cloud_shade.xy) * .0021; float n = vnoise(q) * .62 + vnoise(q * 2.7 + 5.0) * .27 + vnoise(q * 7.1) * .11;
	return 1.0 - cloud_shade.z * smoothstep(0.0, .13, n - (1.0 - cloud_shade.w));
}
vec2 map_uv(vec2 p) { return (p + 2048.5) / 4096.0; }
#ifndef ONLY_NOISE
float ground(vec2 p) { return textureLod(height_tex, map_uv(p), 0.0).r; }
vec3 ground_normal(vec2 p) { vec2 n = textureLod(normal_tex, map_uv(p), 0.0).rg * 2.0 - 1.0; return vec3(n.x, sqrt(max(1.0 - dot(n, n), 0.02)), n.y); }
#endif

// Meadow colour: lush hollows, sun-bleached crowns. Grass blades and the ground under them both use it.
vec3 meadow(vec2 p, float h, float forest) {
	float a = fbm3(p * .011), b = fbm3(p * .06 + 31.0);
	vec3 lush = vec3(.058, .098, .022), gold = vec3(.175, .150, .055), fresh = vec3(.105, .145, .026);
	vec3 c = mix(lush, fresh, smoothstep(.35, .65, b));
	c = mix(c, gold, smoothstep(.52, .76, a * .72 + b * .34) * .75);
	c = mix(c, mix(vec3(.070, .135, .022), vec3(.115, .175, .030), b), spring * .8);
	c = mix(c, mix(vec3(.185, .070, .022), vec3(.230, .140, .038), b), autumn * .75);
	c = mix(c, vec3(.135, .115, .070), winter * .8);
	c = mix(c, mix(vec3(.120, .118, .045), mix(vec3(.140, .085, .038), vec3(.170, .125, .055), b), smoothstep(200.0, 255.0, h)), smoothstep(130.0, 240.0, h + 60.0 * a) * .9);
	c = mix(c, mix(vec3(.036, .104, .015), vec3(.082, .142, .025), smoothstep(.25, .75, a * .5 + b * .5)), tropic);
	c = mix(c, mix(vec3(.088, .110, .030), vec3(.235, .180, .066), smoothstep(.36, .60, a * .6 + b * .4)), desert * .9); // golden hills
	c = mix(c, mix(vec3(.040, .098, .020), vec3(.120, .135, .040), smoothstep(.40, .66, a * .7 + b * .3)) * mix(vec3(1.0), vec3(1.15, .92, .75), smoothstep(90.0, 260.0, h)), moor * .9);
	return mix(c, vec3(.042, .066, .017), forest * .55);
}
float snow_on(vec3 p, vec3 n, float jit) {
	float alt = smoothstep(-25.0, 30.0, p.y - snow_line(p.xz) + jit * 60.0 + n.z * -40.0);
	return max(alt, smoothstep(.0, .55, snow_cover * 1.5 - .5 + jit * .9) * step(.01, snow_cover)) * smoothstep(.5, .74, n.y + jit * .1);
}
// colour a leaf by season; r is a per-tree random
// The red rock country lies in level beds of red, orange and pale stone.
vec3 red_beds(vec3 p, float fine) {
	float y = p.y + (fbm3(p.xz * .006) - .5) * 16.0 + (vnoise(p.xz * .05) - .5) * 1.6, b = vnoise(vec2(y * .055, 3.5)), s = vnoise(vec2(y * .30, 9.5)), t = vnoise(vec2(y * 1.5, 1.5));
	vec3 c = mix(vec3(.260, .072, .034), vec3(.420, .150, .062), smoothstep(.25, .7, b)); c = mix(c, vec3(.540, .330, .200), smoothstep(.66, .82, s) * .65); c = mix(c, vec3(.170, .050, .030), smoothstep(.30, .16, s) * .6);
	return c * mix(1.0, .74 + .52 * t, fine);
}
vec3 season_leaf(vec3 c, float r, float conifer) {
	float l = dot(c, vec3(.3, .55, .15));
	vec3 fall = l * mix(mix(vec3(2.6, .95, .10), vec3(2.3, 1.55, .20), smoothstep(.2, .6, r)), vec3(1.9, .48, .10), smoothstep(.75, .95, r));
	c = mix(c, fall, autumn * (1.0 - conifer) * smoothstep(-.1, .25, r + .1)); c = mix(c, c * vec3(1.05, 1.22, .75) * 1.1, spring * (1.0 - conifer * .6));
	return mix(c, l * vec3(1.25, 1.0, .72), winter * (1.0 - conifer) * .8);
}
vec3 gust(vec2 p, float t) {
	float g = vnoise(p * .045 - vec2(t * .55, t * .2)), f = sin(t * 2.6 + p.x * .9 + p.y * .7);
	vec3 o = vec3(1.0, 0, .35) * (g * g * 1.5 + .12 * f + .55 * smoothstep(1.8, 3.4, wind)) * wind;
	if (twister_at.z > .01) { // same swirl as Weather.push(): round the funnel and inwards
		vec2 d = p - twister_at.xy; float r = max(length(d), 1.0), k = twister_at.z * smoothstep(300.0, 30.0, r); d /= r;
		vec2 s = (vec2(-d.y, d.x) - d * .55) * k * (7.0 + 5.0 * g + 1.2 * f); o = o * (1.0 - .7 * k) + vec3(s.x, 0.0, s.y);
	}
	return o;
}
// Lean a stem without stretching it: d = wanted sideways shift at height h above the root.
vec3 lean(vec3 d, float h) {
	float l = length(d.xz), top = max(h * .82, .001); if (l < 1e-4) return vec3(0.0);
	float s = l / (1.0 + l / top); return vec3(d.x / l * s, sqrt(max(h * h - s * s, 0.0)) - h, d.z / l * s);
}
// A whole tree: bends with the gusts and rocks back and forth at its own pace when it blows hard.
// give: 1 for a trunk as thick as a forest pine, near 0 for a giant, which stands still while its branches toss.
vec3 tree_lean(vec2 root, float h, float t, float give) {
	float h2 = h < 28.0 ? h * h : 784.0 + (h - 28.0) * 14.0; // the giants hardly move
	vec3 g = gust(root, t); float a = length(g), q = hash12(root) * 6.283;
	return lean(g * (1.0 + smoothstep(1.5, 6.0, a) * (.30 * sin(t * (1.7 + .12 * q) + q) + .12 * sin(t * 4.3 + q * 2.0))) * (1.0 + smoothstep(2.5, 9.0, a) * 1.5) * .0034 * h2 * give, h);
}

// The flower fields: rows along x, 1.5 m apart; lavender north of the track, bands of tulips south of it.
const float ROWS = 1.5, FIELD_Z = 1430.0;
vec3 bloom(vec2 p) {
	if (p.y < FIELD_Z) return vec3(.150, .075, .36);
	float k = mod(floor((p.y - FIELD_Z) / ROWS / 7.0), 5.0); return k < .5 ? vec3(.62, .020, .018) : k < 1.5 ? vec3(.75, .42, .015) : k < 2.5 ? vec3(.62, .10, .22) : k < 3.5 ? vec3(.68, .64, .55) : vec3(.24, .02, .17);
}
float in_bloom() { return clamp(1.0 - autumn * .55 - winter, 0.0, 1.0); }

// Woolly fringe moss: glows yellow-green when dry, deep green when wet or shaded.
vec3 moss_col(vec2 p) { float a = fbm3(p * .05), b = fbm3(p * .6); vec3 c = mix(vec3(.046, .060, .022), vec3(.092, .106, .040), smoothstep(.3, .7, a * .6 + b * .4)); c = mix(c, vec3(.135, .125, .055), autumn * .5 + winter * .5); return mix(c, c * vec3(.55, .75, .5), rain_wet * .6); }

// Branches between the camera and the car open up, so the player is never blind in the woods.
bool blocks_view(vec3 p, vec2 px) {
	vec3 to = car_pos + vec3(0.0, 1.0, 0.0) - cam_pos; float ln = length(to); if (ln > 14.0) return false;
	float k = clamp(dot(p - cam_pos, to) / (ln * ln), 0.0, .9);
	return distance(p, cam_pos + to * k) < 1.1 + 1.2 * k + .8 * fract(52.9829189 * fract(dot(floor(px), vec2(.06711056, .00583715))));
}
