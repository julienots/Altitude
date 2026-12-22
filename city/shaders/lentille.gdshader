shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Lentilles des feux tricolores, orientées comme le boîtier.
void fragment() { vec2 q = (UV - 0.5) * 2.0; float r = length(q); if (r > 0.96) discard; float g = 0.82 + 0.18 * sin(q.x * 26.0) * sin(q.y * 26.0); ALBEDO = COLOR.rgb * g * (1.0 - 0.35 * r * r) * (COLOR.a > 0.5 ? 3.4 : 0.05); }
