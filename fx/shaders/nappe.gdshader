shader_type spatial;
// Rouleau de poussière au ras du sol : un tore souple et continu qui s'étale, s'effiloche par le haut et retombe.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform vec4 teinte : source_color = vec4(0.5, 0.46, 0.4, 0.6);
uniform float rayon = 1.0;
uniform float haut = 1.0;
uniform float age = 0.0;     // 0 à 1
uniform float graine = 0.0;
varying vec2 st;
varying vec3 nv;
void vertex() {
	// VERTEX.xz = direction, VERTEX.y = profil 0 (intérieur) à 1 (extérieur)
	vec2 d = VERTEX.xz;
	float a = VERTEX.y * PI;
	st = UV;
	float n = texture(bruit, vec2(UV.x * 5.0 + graine, age * 0.35 + graine)).r;
	float n2 = texture(bruit, vec2(UV.x * 13.0 - graine, UV.y * 0.3 - age * 0.5)).r;
	float h = haut * (0.55 + 0.9 * n) * (0.75 + 0.5 * n2), l = haut * 1.25 * (0.7 + 0.6 * n2);
	float r = max(rayon + (n - 0.5) * haut * 1.6 - cos(a) * l, 0.02);
	VERTEX = vec3(d.x * r, sin(a) * h, d.y * r);
	NORMAL = normalize(vec3(-d.x * cos(a), sin(a) * 1.1, -d.y * cos(a)));
	nv = mat3(MODELVIEW_MATRIX) * NORMAL;
}
void fragment() {
	float f = clamp(dot(normalize(nv), VIEW), 0.0, 1.0);
	float roule = st.y * 0.55 - age * 1.3;
	float n1 = texture(bruit, vec2(st.x * 7.0 + graine, roule)).r;
	float n2 = texture(bruit, vec2(st.x * 19.0 - graine, roule * 2.3 + n1 * 0.12)).r;
	float d = n1 * 0.68 + n2 * 0.42;
	float bas = smoothstep(0.0, 0.22, st.y) * smoothstep(1.0, 0.82, st.y);
	float seuil = mix(0.12, 0.58, age);
	float op = smoothstep(seuil, seuil + 0.34, d) * f * f * (1.6 - 0.6 * f) * bas;
	float rase = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW));   // pas de feuillet vu par la tranche
	op *= smoothstep(0.04, 0.5, rase);
	// creux sombres, crêtes claires : le rouleau se détache même sur un sol de sa couleur
	ALBEDO = teinte.rgb * mix(0.42, 1.55, smoothstep(0.25, 0.75, n2 * 0.6 + n1 * 0.4)) * mix(0.62, 1.1, sin(st.y * PI));
	NORMAL = normalize(nv + vec3(n1 - 0.5, n2 - 0.5, 0.0) * 1.5);
	ALPHA = clamp(op * teinte.a * smoothstep(0.0, 0.04, age) * pow(1.0 - age, 1.3) * smoothstep(0.3, 1.8, -VERTEX.z), 0.0, 1.0);
	ROUGHNESS = 1.0;
}
void light() { DIFFUSE_LIGHT += (0.35 + 0.65 * clamp(dot(NORMAL, LIGHT) * 0.6 + 0.4, 0.0, 1.0)) * ATTENUATION * LIGHT_COLOR * 0.32; }
