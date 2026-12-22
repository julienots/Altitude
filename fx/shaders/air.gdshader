shader_type spatial;
// Air chaud : seule la réfraction se voit. Lu une fois par image dans la copie d'écran.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;
uniform sampler2D ecran : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
varying flat vec3 f;
void vertex() {
	float t = clock - MODEL_MATRIX[1].x, u = t / max(MODEL_MATRIX[1].y, 0.001);
	if (u < 0.0 || u >= 1.0) { VERTEX = vec3(0.0); }
	else {
		vec3 q = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * t, 1.0)).xyz;
		float s = mix(MODEL_MATRIX[2].x, MODEL_MATRIX[2].y, u);
		q.xy += (UV - 0.5) * s;
		VERTEX = q * (1.0 - min(0.3 * s / max(-q.z, 0.3), 0.3));
		f = vec3(sin(u * 3.14159) * COLOR.a, INSTANCE_CUSTOM.x, clamp(3.0 / max(-q.z, 1.0), 0.05, 1.0));
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float m = clamp(1.0 - dot(q, q), 0.0, 1.0);
	// bruit doux uniquement : l'image ondule, elle ne se déchiquette jamais
	vec2 n = vec2(textureLod(bruit, UV * 0.42 + vec2(f.y, clock * 0.32), 2.0).r + textureLod(bruit, UV * 0.95 - vec2(f.y, clock * 0.55 - f.y), 2.0).r,
		textureLod(bruit, UV * 0.42 + vec2(f.y + 0.37, clock * 0.32 + 0.51), 2.0).r + textureLod(bruit, UV * 0.95 + vec2(f.y * 1.7, 0.23 - clock * 0.55), 2.0).r) - 1.0;
	ALBEDO = texture(ecran, SCREEN_UV + n * m * f.x * f.z * 0.020).rgb;
	ALPHA = smoothstep(0.0, 0.3, m) * min(f.x * 3.0, 1.0);
}
