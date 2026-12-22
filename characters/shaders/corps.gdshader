shader_type spatial;
// Corps habillé : peau (sous-diffusion approchée), yeux, tissu, cuir, métal dans un seul matériau, donc un seul appel de dessin.
// COLOR.r = peau, COLOR.g = œil, COLOR.b = métal chaud/givre selon le personnage, COLOR.a = occultation.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normale : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float relief = 1.0;
varying float peau;
void vertex() { peau = COLOR.r; }
void fragment() {
	vec3 o = texture(orm, UV).rgb;
	ALBEDO = texture(albedo, UV).rgb;
	NORMAL_MAP = texture(normale, UV).rgb;
	NORMAL_MAP_DEPTH = relief;
	AO = o.r * COLOR.a;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(o.g, 0.06, COLOR.g);
	METALLIC = o.b;
	SPECULAR = mix(mix(0.5, 0.42, COLOR.r), 0.75, COLOR.g);
	// Lueur de bord du tissu (duvet) et voile de sang de la peau aux angles rasants.
	float bord = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO += ALBEDO * bord * mix(0.45, 0.25, COLOR.r) * (1.0 - o.b);
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	// La peau diffuse la lumière au-delà du terminateur : rouge plus loin que vert, vert plus loin que bleu.
	vec3 portee = peau * vec3(0.20, 0.09, 0.05);
	vec3 d = clamp((vec3(nl) + portee) / ((1.0 + portee) * (1.0 + portee)), 0.0, 1.0);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR * (1.0 / 3.14159);
	vec3 h = normalize(VIEW + LIGHT);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0), lh = clamp(dot(LIGHT, h), 0.0, 1.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.003), a2 = a * a;
	float dn = nh * nh * (a2 - 1.0) + 1.0;
	float d_ggx = a2 / (4.0 * 3.14159 * dn * dn * max(lh * lh, 0.1) * (ROUGHNESS + 0.5));
	vec3 f0 = mix(vec3(0.035), ALBEDO, METALLIC);
	SPECULAR_LIGHT += (f0 + (1.0 - f0) * pow(1.0 - lh, 5.0)) * d_ggx * clamp(nl, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR;
}
