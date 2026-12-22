shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform float force = 1.0;
uniform vec4 teinte : source_color = vec4(0.72, 0.9, 1.0, 1.0);
void fragment() {
	float a = 0.0;
	for (int i = 0; i < 4; i++) {
		float k = float(i);
		float y = 0.5 + 0.34 * sin(UV.x * 6.2832 * (2.0 + k) + TIME * (1.4 + k * 0.5) + k * 1.9) * (0.6 + 0.1 * k);
		float line = 1.0 - smoothstep(0.0, 0.085, abs(UV.y - y));
		float run = fract(UV.x * (1.0 + mod(k, 2.0)) - TIME * (0.35 + 0.12 * k) + k * 0.31);
		a += line * smoothstep(0.0, 0.7, run) * smoothstep(1.0, 0.92, run);
	}
	a += 0.10 * (1.0 - abs(UV.y - 0.5) * 2.0);
	ALBEDO = teinte.rgb * a * force * 1.3;
	ALPHA = clamp(a * force, 0.0, 1.0);
}
