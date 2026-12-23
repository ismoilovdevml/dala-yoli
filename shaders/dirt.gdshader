shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// Dirt over paint, tyres and rims. It gathers from the sills up and is washed off only as high as the water reaches.
uniform vec4 bands = vec4(0.0);  // amount of dirt at .35, .75, 1.15 and 1.65 m above the ground
uniform float rim = -1.0;        // 0..1 on wheels, which are dirty all round
uniform float wet = 0.0;
uniform vec3 color : source_color = vec3(.215, .18, .145);
uniform float inside = -99.0;    // from the driver's seat: everything behind this point is cabin trim
uniform float belt = 1.2;        // where the dark lower trim ends and the lining of pillars and roof begins
uniform vec3 lining : source_color = vec3(.30, .29, .27);
uniform mat4 to_car;             // from this mesh to the car
varying vec3 lp;
float h13(vec3 p) { p = fract(p * .1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(mix(h13(i), h13(i + vec3(1,0,0)), f.x), mix(h13(i + vec3(0,1,0)), h13(i + vec3(1,1,0)), f.x), f.y), mix(mix(h13(i + vec3(0,0,1)), h13(i + vec3(1,0,1)), f.x), mix(h13(i + vec3(0,1,1)), h13(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { lp = (to_car * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = n3(lp * 5.0) * .5 + n3(lp * 17.0) * .3 + n3(lp * 60.0) * .2, sp = n3(lp * 85.0) * n3(lp * 38.0 + 5.0), y = lp.y + (n - .5) * .35;
	float mud = y < .75 ? mix(bands.x, bands.y, clamp((y - .35) / .4, 0.0, 1.0)) : (y < 1.15 ? mix(bands.y, bands.z, (y - .75) / .4) : mix(bands.z, bands.w, clamp((y - 1.15) / .5, 0.0, 1.0)));
	float low = rim >= 0.0 ? 1.0 : smoothstep(1.35, .35, y); if (rim >= 0.0) mud = rim;
	float a = max(smoothstep(1.0 - mud * .75, 1.12 - mud * .6, low * .72 + n * .42), smoothstep(.52 - .2 * mud, .60 - .2 * mud, sp) * mix(.45, 1.0, low) * step(.05, mud)), dust = .20 * mud * smoothstep(.2, .9, n);
	ALPHA = clamp(max(a * .96, dust), 0.0, 1.0) * smoothstep(.0, .06, mud); ALBEDO = color * (.65 + .6 * n); ROUGHNESS = mix(.95, .30, wet); SPECULAR = .3;
	if (lp.z < inside && abs(lp.x) < (lp.y < 1.36 ? 1.05 : .93)) { ALPHA = 1.0; float weave = .86 + .28 * n3(lp * 420.0); ALBEDO = mix(vec3(.032, .032, .034), lining * weave, smoothstep(belt - .004, belt + .004, lp.y)); ROUGHNESS = .95; SPECULAR = .15; METALLIC = 0.0; }
}
