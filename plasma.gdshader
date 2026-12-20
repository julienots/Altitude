shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

// UV is a radial distance on a flare, a signed distance on a ribbon.
void fragment() {
	float r = max(0.0, 1.0 - length(UV));
	float halo = r*r;
	float hot = halo*halo*halo;
	ALBEDO = COLOR.rgb * (0.50 + 0.90*halo) + vec3(1.0,0.98,0.92)*hot*hot;
	ALPHA = COLOR.a * (0.65*halo + 0.55*hot);
}
