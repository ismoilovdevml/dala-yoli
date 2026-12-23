shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float power = 0.0;
void fragment() { ALBEDO = mix(vec3(.32), vec3(6.0, 5.2, 4.0), power); }
