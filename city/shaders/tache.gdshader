shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// Assise des voitures : occlusion douce sous la caisse.
void fragment() { vec2 q = abs(UV - 0.5) * 2.0; float a = smoothstep(1.0, 0.45, q.x) * smoothstep(1.0, 0.72, q.y); ALBEDO = vec3(0.0); ALPHA = a * 0.72; }
