// Éclairage direct : Lambert + GGX compact, avec ombre lointaine pour le soleil.
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float a = ATTENUATION * (LIGHT_IS_DIRECTIONAL ? lit_loin : 1.0);
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0), lh = clamp(dot(LIGHT, h), 0.0, 1.0);
	float r2 = max(ROUGHNESS * ROUGHNESS, 0.004), d = nh * nh * (r2 * r2 - 1.0) + 1.0;
	float spec = r2 * r2 / (d * d * max(0.1, lh * lh) * (ROUGHNESS * 4.0 + 2.0));
	vec3 f0 = mix(vec3(0.04), ALBEDO, METALLIC);
	DIFFUSE_LIGHT += LIGHT_COLOR * a * nl / PI;
	SPECULAR_LIGHT += LIGHT_COLOR * a * nl * min(spec, 24.0) * f0 * 1.0 / PI;
}
