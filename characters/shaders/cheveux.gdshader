shader_type spatial;
// Cheveux, sourcils et cils : bord alpha adouci, éclat anisotrope discret le long de la mèche (deux bandes), lumière enveloppante.
render_mode cull_disabled, depth_draw_opaque, diffuse_burley;
#include "res://characters/shaders/lampes_ville.gdshaderinc"
uniform sampler2D texture_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 teinte : source_color = vec3(1.0);
uniform float seuil = 0.42;
uniform float eclat = 1.0;
varying vec3 meche;                      // direction de la mèche, repère de la caméra
varying vec3 couleur;
void vertex() {
	// Les mèches descendent et partent en arrière depuis le sommet du crâne.
	vec3 d = vec3(0.0, -1.0, -0.45);
	d -= NORMAL * dot(NORMAL, d);
	meche = (MODELVIEW_MATRIX * vec4(d, 0.0)).xyz;
}
void fragment() {
	vec4 c = texture(texture_albedo, UV);
	// Compense la perte d'opacité des mipmaps pour que la chevelure ne s'amincisse pas au loin.
	vec2 t = UV * vec2(textureSize(texture_albedo, 0));
	float niveau = max(0.0, 0.5 * log2(max(dot(dFdx(t), dFdx(t)), dot(dFdy(t), dFdy(t)))));
	ALPHA = c.a * (1.0 + niveau * 0.28);
	ALPHA_SCISSOR_THRESHOLD = seuil;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = t;
	couleur = c.rgb * teinte;
	ALBEDO = couleur;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.68;
	SPECULAR = 0.22;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.5;
	EMISSION += eclairage_lampes(VERTEX, NORMAL, VIEW, INV_VIEW_MATRIX, ALBEDO, ROUGHNESS, METALLIC) * AO;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 l = LIGHT_COLOR * ATTENUATION;
	DIFFUSE_LIGHT += clamp((nl + 0.25) / 1.5625, 0.0, 1.0) * l * (1.0 / PI);
	vec3 m = normalize(meche);
	vec3 h = normalize(LIGHT + VIEW);
	float a = dot(normalize(m + NORMAL * 0.12), h);
	float b = dot(normalize(m - NORMAL * 0.10), h);
	float s1 = pow(max(1.0 - a * a, 0.0), 32.0);
	float s2 = pow(max(1.0 - b * b, 0.0), 9.0);
	float vis = smoothstep(-0.1, 0.5, nl);
	SPECULAR_LIGHT += (vec3(0.10) * s1 + sqrt(couleur) * 0.16 * s2) * eclat * vis * l;
}
