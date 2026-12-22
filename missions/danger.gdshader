shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform float avance = 0.0; uniform float opacite = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p);
	float w = fwidth(r) * 1.5;
	float rim = 1.0 - smoothstep(0.0, 0.018 + w, abs(r - 0.96));
	float front = (1.0 - smoothstep(0.0, 0.05, abs(r - avance * 0.95))) * 0.6;
	float body = step(r, avance * 0.95) * (0.05 + 0.16 * r * r);
	float a = (rim + front + body) * step(r, 1.0) * opacite;
	ALBEDO = vec3(1.0, 0.26, 0.13) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
