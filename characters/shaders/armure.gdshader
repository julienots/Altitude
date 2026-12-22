shader_type spatial;
// Armure de Noctis : palette par matière et relief fin projeté depuis la position de repos (CUSTOM0), sans dépliage.
// texture_orm.r choisit le relief : 1 maille hexagonale, 0.66 cuir et velours, 0.33 métal brossé.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://characters/shaders/lampes_ville.gdshaderinc"
uniform sampler2D texture_albedo : source_color, filter_nearest, repeat_disable;
uniform sampler2D texture_orm : hint_default_white, filter_nearest, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;   // rg maille, ba cuir
// Teinte débloquée : rgb la couleur voulue, a son emprise (0 = tenue d'origine). Les métaux n'en prennent qu'une partie.
uniform vec4 teinte : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 lueur : source_color = vec3(0.62, 0.86, 1.0);
uniform float lueur_force = 2.6;
varying vec3 repos;
varying flat vec2 pal;                                    // une teinte par triangle : figée, elle ne déborde pas sur sa voisine aux arêtes
void vertex() { repos = CUSTOM0.xyz; pal = UV; }
vec3 incline(vec3 n, vec3 p, vec2 uv, vec2 pente) {
	vec3 dx = dFdx(p), dy = dFdy(p);
	vec2 ux = dFdx(uv), uy = dFdy(uv);
	vec3 ay = cross(dy, n), ax = cross(n, dx);
	vec3 t = ay * ux.x + ax * uy.x, b = ay * ux.y + ax * uy.y;
	float m = inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-12));
	return normalize(n + (t * pente.x + b * pente.y) * m);
}
vec3 teinter(vec3 c, vec4 t, float metal) {
	// La cape, seule matière saturée, prend une nuance profonde ; les pièces sombres restent presque noires.
	float haut = max(c.r, max(c.g, c.b)), sature = smoothstep(0.35, 0.65, (haut - min(c.r, min(c.g, c.b))) / max(haut, 0.001)) * smoothstep(0.02, 0.06, haut);
	float clarte = sqrt(dot(c, vec3(0.2126, 0.7152, 0.0722)));
	vec3 n = t.rgb * clamp(0.18 + clarte * 2.6, 0.0, 1.3);
	return mix(c, n * mix(1.0, 0.42, sature), t.a * (1.0 - 0.75 * metal));
}
void fragment() {
	vec4 c = texture(texture_albedo, pal);
	vec3 o = texture(texture_orm, pal).rgb;
	c.rgb = mix(c.rgb, teinter(c.rgb, teinte, o.b), c.a);
	vec3 g = abs(cross(dFdx(repos), dFdy(repos)));
	vec2 q = g.z >= g.x && g.z >= g.y ? repos.xy : (g.x >= g.y ? repos.zy : repos.xz);
	float maille = step(0.8, o.r), cuir = step(0.5, o.r) * (1.0 - maille), metal = 1.0 - maille - cuir;
	vec2 uv = q * (maille > 0.5 ? 11.0 : (cuir > 0.5 ? 7.0 : 5.0));
	vec4 d = texture(detail, uv);
	float px = max(length(dFdx(uv)), length(dFdy(uv))) * 40.0;
	float pres = 1.0 - smoothstep(0.35, 1.6, px);
	vec2 pente = maille > 0.5 ? d.rg - 0.5 : d.ba - 0.5;
	NORMAL = incline(NORMAL, VERTEX, q, pente * (maille * 1.5 + cuir * 0.9 + metal * 0.12) * mix(0.25, 1.0, pres));
	// Aux plis rasants, la normale interpolée passe derrière l'horizon et reflète tout le ciel d'un coup : on la redresse.
	NORMAL = normalize(NORMAL + VIEW * max(0.0, 0.16 - dot(NORMAL, VIEW)));
	float bord = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = c.rgb * (1.0 + (0.5 - length(pente) * 2.2) * 0.5 * pres * (1.0 - metal));
	ALBEDO += c.rgb * pow(bord, 3.0) * cuir * 2.2;            // duvet du velours
	ROUGHNESS = clamp(o.g + (length(pente) - 0.12) * 0.55 * (1.0 - metal) + metal * (d.b - 0.5) * 0.18, 0.12, 1.0);
	// Un pli plus fin qu'un pixel ne peut pas briller proprement : plus la courbure est serrée à l'écran, plus la matière devient mate.
	vec3 nx = dFdx(NORMAL), ny = dFdy(NORMAL);
	ROUGHNESS = sqrt(clamp(ROUGHNESS * ROUGHNESS + min(dot(nx, nx) + dot(ny, ny), 0.6), 0.0, 1.0));
	METALLIC = o.b;
	SPECULAR = mix(0.5, 0.22, cuir);
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = lueur * lueur_force * (1.0 - c.a);
	EMISSION += eclairage_lampes(VERTEX, NORMAL, VIEW, INV_VIEW_MATRIX, ALBEDO, ROUGHNESS, METALLIC) * AO;
}
