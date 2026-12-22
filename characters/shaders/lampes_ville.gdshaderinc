// Lumière des lampadaires et des vitrines sur les personnages, lue dans la carte de la ville (1792 m centrés sur l'origine).
// Elle vient d'en haut et du côté où la carte s'éclaircit ; core/main.gd fournit la carte et l'heure.
global uniform sampler2D ville_lampes : source_color, filter_linear_mipmap, repeat_disable;
global uniform float ville_nuit;
vec3 _lampe(vec2 p) { vec3 l = textureLod(ville_lampes, p / 1792.0 + 0.5, 0.0).rgb; return l * l; }
vec3 eclairage_lampes(vec3 v, vec3 n, vec3 vue, mat4 inv_vue, vec3 albedo, float rugosite, float metal) {
	vec3 w = (inv_vue * vec4(v, 1.0)).xyz;
	vec3 nw = normalize(mat3(inv_vue) * n), vw = normalize(mat3(inv_vue) * vue);
	// Lueur de la ville renvoyée par les nuages : elle remplit les ombres et détache la silhouette, même loin des lampes ou à contre-jour.
	float rasant = 1.0 - clamp(dot(nw, vw), 0.0, 1.0);
	float ciel_haut = 0.55 + 0.45 * nw.y;
	vec3 ciel = max(ville_nuit, 0.42) * vec3(0.62, 0.74, 1.0) * ciel_haut * (albedo * (1.0 - metal * 0.6) * 0.34 + 0.006 + 0.085 * rasant * rasant * rasant);
	float haut = exp(-max(w.y - 7.5, 0.0) * 0.17) * step(5.0, w.y);
	if (haut < 0.01 || ville_nuit < 0.01) return ciel;
	vec3 l0 = _lampe(w.xz);
	const float ECART = 4.0;
	const vec3 GRIS = vec3(0.3, 0.6, 0.1);
	float c = dot(l0, GRIS);
	vec2 g = vec2(dot(_lampe(w.xz + vec2(ECART, 0.0)), GRIS), dot(_lampe(w.xz + vec2(0.0, ECART)), GRIS)) - c;
	vec3 dir = normalize(vec3(g.x, 0.0, g.y) * 2.2 / max(c + 0.02, 0.02) + vec3(0.0, 0.75, 0.0));
	float nl = clamp((dot(nw, dir) + 0.35) / 1.35, 0.0, 1.0);
	vec3 lum = (l0 + 0.012 * vec3(1.0, 0.78, 0.5) * smoothstep(0.0, 0.004, c)) * ville_nuit * 3.6 * haut;
	float r = clamp(rugosite, 0.15, 1.0), nh = clamp(dot(nw, normalize(dir + vw)), 0.0, 1.0);
	float brillance = 2.0 / (r * r * r * r) - 1.0;
	float eclat = pow(nh, min(brillance, 220.0)) * (min(brillance, 220.0) + 8.0) * 0.04 * clamp(dot(nw, dir) * 4.0, 0.0, 1.0);
	return ciel + lum * (albedo * (1.0 - metal) * nl * 1.15 + mix(vec3(0.04), albedo, metal) * (eclat + 0.35 * nl));
}
