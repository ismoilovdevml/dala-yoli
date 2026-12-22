shader_type spatial;
// Inside a glacier: scalloped, glassy ice that glows blue with the daylight soaking through from above.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "world.gdshaderinc"
uniform float day = 1.0;
varying vec3 wp; varying vec3 wn;
float cup(vec2 p) { // scallops: hollows with sharp rims, melted out by the wind
	vec2 i = floor(p), f = fract(p); float d = 1.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 g = vec2(float(x), float(y)); d = min(d, length(g + .15 + .7 * hash22(i + g) - f)); }
	return d * d;
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec2 u = UV * vec2(.62, .80); u += (fbm3(UV * .3) - .5) * .9; float e = .05, h = cup(u), hx = cup(u + vec2(e, 0)), hy = cup(u + vec2(0, e));
	vec3 T = dFdx(wp) , N = normalize(wn); vec3 along = normalize(cross(N, vec3(0, 1, 0)) + vec3(.001)), up = cross(along, N);
	N = normalize(N + (along * (hx - h) + up * (hy - h)) / e * .30); NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	float thick = COLOR.r, band = fbm3(vec2(UV.y * .16 + UV.x * .05, UV.x * .09 - UV.y * .07)), dirt = smoothstep(.60, .70, band) * .6;
	float crack = smoothstep(.035, .0, abs(fbm3(UV * .45 + 7.0) - .5)); float thin = 1.0 - smoothstep(.12, .75, h);
	vec3 deep = vec3(.004, .055, .17), clear = vec3(.05, .42, .72), glow = mix(clear, deep, smoothstep(.0, 1.0, thick * .85 + (fbm3(wp.xz * .09 + wp.y * .1) - .5) * .8));
	glow = mix(glow, vec3(.45, .85, 1.0) * .8, crack * .35) * (.55 + .75 * thin); glow *= 1.0 - dirt * .75;
	ALBEDO = mix(vec3(.20, .42, .55), vec3(.06, .065, .07), dirt * .8); ROUGHNESS = mix(.10, .45, dirt); SPECULAR = .6; AO = .35; AO_LIGHT_AFFECT = .0;
	EMISSION = glow * day * .85;
}
