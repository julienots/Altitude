shader_type spatial;
// Remplace la matière d'origine pendant la transformation et la rend à l'identique une fois le front passé.
render_mode cull_disabled;
#include "res://characters/shaders/lampes_ville.gdshaderinc"
#include "nanofibre.gdshaderinc"
#include "commun.gdshaderinc"
uniform int piece = 0;       // 0 armure, 1 vêtement ou peau, 2 cape
uniform vec4 couleur : source_color = vec4(1.0);
uniform sampler2D tex_couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform bool teinte_sommet = false;
uniform bool sommet_srgb = false;
uniform float decoupe = 0.0;
uniform vec4 teinte_armure : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 lueur_armure = vec3(0.0);
uniform vec3 echelle_uv = vec3(1.0);
uniform vec3 decalage_uv = vec3(0.0);
uniform sampler2D tex_normale : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float relief = 0.0;
uniform float rugosite = 0.6;
uniform sampler2D tex_rugosite : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 voie_rugosite = vec4(1.0, 0.0, 0.0, 0.0);
uniform float metallique = 0.0;
uniform sampler2D tex_metal : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 voie_metal = vec4(1.0, 0.0, 0.0, 0.0);
uniform float speculaire = 0.5;
uniform vec3 lumiere = vec3(0.0);
uniform sampler2D tex_lumiere : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 souffle = vec3(0.0, 0.0, -1.0);   // arrière du buste, espace du squelette
uniform vec3 col = vec3(0.0, 1.5, -0.1);       // point d'attache de la cape, animé
uniform float claque = 9.0;                    // temps écoulé depuis la fin du tissage
varying vec3 repos;
varying float ordre;

varying flat vec2 pal;
void vertex() {
	repos = CUSTOM0.xyz;
	UV = UV * echelle_uv.xy + decalage_uv.xy;
	pal = UV;
	if (piece == 2) {
		float bas = clamp((os[1].y - repos.y) / (os[1].y - 0.05), 0.0, 1.0);
		ordre = 0.50 + 0.40 * bas;
		// la toile sort roulée du col, tombe, puis l'onde de tension claque jusqu'à l'ourlet
		float sorti = smoothstep(-0.10, 0.06, front - ordre + 0.05), pli = sin(sorti * 3.14159);
		vec3 roule = mix(vec3(col.x + repos.x * 0.55, col.y, col.z), VERTEX, 0.35 + 0.65 * sorti);
		VERTEX = mix(roule, VERTEX, sorti) + souffle * pli * (0.05 + 0.16 * bas);
		float x = bas * 5.5 - claque * 13.0;
		VERTEX += souffle * exp(-x * x * 0.55) * 0.13 * smoothstep(0.05, 0.5, bas) * exp(-claque * 1.6);
		VERTEX += NORMAL * sin(repos.x * 34.0 + bas * 11.0 - clock * 27.0) * 0.012 * bas * exp(-claque * 2.6) * step(0.6, front);
	} else {
		ordre = arrivee(repos);
		float t = front - ordre;
		if (piece == 0) VERTEX += NORMAL * 0.007 * smoothstep(-0.01, 0.02, t) * (1.0 - smoothstep(0.03, 0.13, t));
	}
}
vec3 teinter(vec3 c, vec4 t, float metal) {
	// La cape, seule matière saturée, prend une nuance profonde ; les pièces sombres restent presque noires.
	float haut = max(c.r, max(c.g, c.b)), sature = smoothstep(0.35, 0.65, (haut - min(c.r, min(c.g, c.b))) / max(haut, 0.001)) * smoothstep(0.02, 0.06, haut);
	float clarte = sqrt(dot(c, vec3(0.2126, 0.7152, 0.0722)));
	vec3 n = t.rgb * clamp(0.18 + clarte * 2.6, 0.0, 1.3);
	return mix(c, n * mix(1.0, 0.42, sature), t.a * (1.0 - 0.75 * metal));
}
void fragment() {
	vec2 uvp = piece == 1 ? UV : pal;                       // palette de l'armure et de la cape : une teinte par triangle
	vec3 nr = normalize(cross(dFdx(repos), dFdy(repos)) + vec3(1e-9));
	float t = front - ordre;
	vec4 base = texture(tex_couleur, uvp) * couleur;
	if (teinte_sommet) base.rgb *= sommet_srgb ? pow(COLOR.rgb, vec3(2.2)) : COLOR.rgb;
	if (base.a < decoupe) discard;
	float ru = rugosite * dot(texture(tex_rugosite, uvp), voie_rugosite), me = metallique * dot(texture(tex_metal, uvp), voie_metal);
	vec3 lum = lumiere * texture(tex_lumiere, uvp).rgb;
	if (teinte_armure.a > 0.0) base.rgb = mix(base.rgb, teinter(base.rgb, teinte_armure, me), base.a);
	lum += lueur_armure * (1.0 - base.a);
	vec3 chaud = vec3(0.0);
	NORMAL_MAP = texture(tex_normale, UV).xyz;
	NORMAL_MAP_DEPTH = relief;
	if (piece == 2) {
		float al = texture(bruit, repos.xy * vec2(1.7, 0.4)).r - 0.5;
		float d = t + al * 0.10, px = length(fwidth(repos.xy)) * 170.0;
		vec2 fil = abs(fract(repos.xy * 170.0) - 0.5) * 2.0;
		float loin = smoothstep(0.35, 1.2, px);
		float chaine = step(fil.x, 0.55), trame = step(fil.y, 0.55);
		float g = hasard(floor(repos.x * 170.0)) * 0.10;
		float couvre = max(chaine * step(0.0, d + 0.07 - g), trame * step(0.0, d + 0.01)) + step(0.03, d);
		if (mix(couvre, step(0.0, d) + step(texture(bruit, repos.xy * 6.0).a, 0.5) * step(-0.05, d), loin) < 0.5) discard;
		float bord = exp(-pow(d * 26.0, 2.0));
		chaud = vec3(0.42, 0.66, 1.0) * bord * (0.25 + 0.9 * max(chaine, trame)) * 0.7;
	} else {
		vec4 h = motif(repos, nr, 3.6);
		float d = t - (h.a - 0.5) * 0.035;
		if (piece == 0) {
			if (d < 0.0) discard;
			// alvéole brute, sombre et brillante, puis la vraie matière remonte à la surface
			float neuf = 1.0 - smoothstep(0.02, 0.13, d), joint = 1.0 - smoothstep(0.04, 0.22, h.b), chal = exp(-d * 34.0);
			base.rgb = mix(base.rgb, mix(vec3(0.05, 0.055, 0.07), vec3(0.20, 0.215, 0.25), h.a) * (1.0 - joint * 0.8), neuf);
			ru = mix(ru, 0.24 + 0.2 * h.a, neuf);
			me = mix(me, 0.85, neuf);
			chaud = vec3(0.40, 0.68, 1.0) * chal * (0.10 + 1.6 * joint) + vec3(0.32, 0.20, 0.9) * exp(-d * 13.0) * joint * 0.40;
			lum *= smoothstep(0.05, 0.14, d) * (1.0 + 2.5 * exp(-pow((d - 0.12) * 28.0, 2.0)));
		} else {
			if (d > 0.022) discard;
			// réseau qui rampe en avant du front : grosses fibres d'abord, capillaires ensuite
			vec4 r = motif(repos + 0.004 * nr, nr, 3.1);
			float avance = clamp((t + 0.29) / 0.29, 0.0, 1.0), pousse = clamp(avance * 1.75 - r.g * 0.75, 0.0, 1.0);
			float ep = 0.03 + 0.34 * pousse * pousse, fibre = 1.0 - smoothstep(ep * 0.75, ep + 0.05, r.r);
			fibre *= step(0.001, pousse);
			float pointe = fibre * (1.0 - smoothstep(0.0, 0.22, pousse)), pouls = 0.5 + 0.5 * sin(ordre * 190.0 - clock * 34.0);
			base.rgb = mix(base.rgb * (1.0 - 0.45 * smoothstep(0.0, 0.5, pousse) * (1.0 - fibre)), vec3(0.06, 0.066, 0.085) + 0.10 * r.r, fibre);
			ru = mix(ru, 0.28, fibre);
			me = mix(me, 0.85, fibre);
			chaud = vec3(0.45, 0.72, 1.0) * (pointe * 1.5 + fibre * pow(pouls, 9.0) * 0.45 + exp(-pow((d - 0.012) * 80.0, 2.0)) * 0.6);
		}
	}
	ALBEDO = base.rgb;
	ROUGHNESS = ru;
	METALLIC = me;
	SPECULAR = speculaire;
	EMISSION = lum + chaud + eclairage_lampes(VERTEX, NORMAL, VIEW, INV_VIEW_MATRIX, ALBEDO, ROUGHNESS, METALLIC);
}
