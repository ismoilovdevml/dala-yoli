shader_type spatial;
render_mode cull_back;
// One layer of a coat. The same mesh is drawn several times, each a little further out, and only the strands are kept.
// UV and UV2.x hold the resting position, so strands stay put while the animal moves. COLOR.a is the length of the fur in 10 cm.
uniform float h = 0.0;      // 0 skin .. 1 tips; below 0: a plain coat for the distance
uniform float dens = 170.0; // strands per metre
varying vec3 rest;
varying vec3 col;
varying float len;
float hash(vec3 p) { p = fract(p * vec3(.1031, .1030, .0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float vn(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
void vertex() {
	rest = vec3(UV.x, 1.0 - UV.y, UV2.x) + 8.0; col = COLOR.rgb * COLOR.rgb; len = COLOR.a * .1; float k = max(h, 0.);
	vec3 c = vec3(0, -.55, -.60) + (vec3(vn(rest * 11.), vn(rest * 11. + 40.), vn(rest * 11. + 80.)) - .5) * 1.5; // combed back and down, in loose tufts
	c.x += sin(TIME * 2.1 + rest.z * 6.) * .10; c -= NORMAL * dot(c, NORMAL) * .8; VERTEX += (NORMAL * k * .85 + c * k * k) * len;
}
void fragment() {
	float shade = 1.;
	if (h > 0.) {
		if (len < .0025) discard;
		vec3 p = rest * dens, i = floor(p); float r = hash(i); vec3 o = vec3(hash(i + 7.), hash(i + 19.), hash(i + 31.)) * .3 + .35;
		if (h > .30 + .70 * r || length(fract(p) - o) > .62 * (1. - h * .80)) discard;
		shade = (.42 + .75 * h) * (.78 + .44 * r);
	} else if (h == 0.) shade = mix(1., .42, smoothstep(.002, .02, len));
	else shade = .86 + .28 * vn(rest * 38.);
	ALBEDO = col * shade * (.80 + .40 * vn(rest * 7.)); ROUGHNESS = .82; SPECULAR = .22;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO *= 2.1; // the sky lights shaded sides only weakly in the browser
#endif
}
