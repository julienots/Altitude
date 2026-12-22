shader_type spatial;
render_mode unshaded, depth_draw_opaque, cull_disabled;
// Volume qui ne sert qu'aux ombres : légèrement rétréci pour ne pas noircir les retraits de fenêtre.
void vertex() { VERTEX -= NORMAL * 0.4; }
void fragment() { ALBEDO = vec3(0.0); }
