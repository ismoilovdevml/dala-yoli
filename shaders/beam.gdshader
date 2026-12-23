shader_type spatial;
// The beam of a lighthouse in the night air: brightest at the lamp, soft at its edges.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float power = 0.0;
void fragment() { float along = UV.y * 2.0; float rim = pow(abs(dot(NORMAL, VIEW)), 1.6); ALBEDO = vec3(1.0, .90, .68); ALPHA = power * .16 * rim * pow(clamp(along, 0.0, 1.0), 2.2); }
