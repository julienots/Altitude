shader_type spatial;
// Fumées et feux volumiques cuits : planche 8x8 éclairable, images reliées par vecteurs de mouvement.
// La matrice d'instance ne place rien : elle transporte l'état de naissance (voir fx/lot.gd).
render_mode blend_premul_alpha, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, specular_disabled, fog_disabled;
#include "commun.gdshaderinc"
uniform sampler2D planche_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D planche_b : filter_linear, repeat_disable;
uniform float clock = 0.0;
uniform float feu = 1.0;
uniform bool boucle = false;
uniform float cadence = 40.0;
uniform float hate = 1.0;                // < 1 : la planche défile vite au départ, puis traîne
uniform vec3 vent = vec3(0.35, 0.0, 0.2);
uniform vec4 lueur = vec4(0.0);          // position et puissance de la flamme la plus proche
uniform vec3 lueur_teinte = vec3(1.0, 0.5, 0.2);
// Le brouillard du moteur s'ajoute sans tenir compte de l'opacité en alpha prémultiplié (carrés clairs) :
// il est coupé et refait ici, pondéré par l'opacité. Réglé par FX._suivre_brume().
uniform vec3 brume : source_color = vec3(0.7);
uniform vec4 brume_loi = vec4(0.0);      // densité, début, fin, courbe (fin <= début : loi exponentielle)
varying flat vec4 etat;                  // image A, image B, mélange, émission
varying flat vec4 repere;                // axes de la vignette en espace vue
varying vec4 teinte;
varying flat vec4 local;                 // éclairage par la flamme : direction dans la vignette, intensité
varying float sol_f;
varying flat float voile;                // part de brouillard
varying vec4 cote;                       // lumière droite, gauche, haut, devant (fragment -> light)

void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz, v = MODEL_MATRIX[0].xyz;
	float t = clock - MODEL_MATRIX[1].x, vie = MODEL_MATRIX[1].y, u = t / max(vie, 0.001);
	if (u < 0.0 || u >= 1.0) { VERTEX = vec3(0.0); }
	else {
		float k = max(MODEL_MATRIX[1].z, 0.01), chute = MODEL_MATRIX[2].z;
		float frein = (1.0 - exp(-k * t)) / k;
		p += v * frein + vent * (t - frein);
		p.y -= chute * (t - frein) / k;
		float s = mix(MODEL_MATRIX[2].x, MODEL_MATRIX[2].y, 1.0 - pow(1.0 - u, 2.2)) * 0.5;
		float a = INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.y * t, c = cos(a), d = sin(a);
		repere = vec4(c, d, -d, c);
		vec3 q = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
		vec2 coin = (UV * 2.0 - 1.0) * vec2(1.0, -1.0);
		vec2 o = (coin.x * repere.xy + coin.y * repere.zw) * s;
		// une bouffée lancée s'étire le long de sa course, puis redevient ronde en freinant
		vec2 vv = (mat3(VIEW_MATRIX) * v).xy;
		float vit = length(vv);
		if (vit > 0.5) o += vv / vit * dot(o, vv / vit) * min(vit * exp(-k * t) * 0.16, 1.5);
		q.xy += o;
		// un peu vers la caméra : le volume ne s'enfonce pas dans le mur qui le porte
		q *= 1.0 - min(0.35 * s / max(-q.z, 0.3), 0.3);
		float f = boucle ? mod(t * cadence + INSTANCE_CUSTOM.x * 10.0 + 640.0, 64.0) : pow(u, hate) * 62.99;
		etat = vec4(floor(f), boucle ? mod(floor(f) + 1.0, 64.0) : min(floor(f) + 1.0, 63.0), fract(f), INSTANCE_CUSTOM.w);
		float fin = boucle ? smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.72, 1.0, u)) : 1.0 - smoothstep(0.62, 1.0, u);
		teinte = vec4(COLOR.rgb, COLOR.a * fin * smoothstep(0.25, 1.6, -q.z));
		etat.w *= boucle ? fin : 1.0;
		vec3 w = (INV_VIEW_MATRIX * vec4(q, 1.0)).xyz;
		sol_f = INSTANCE_CUSTOM.z < -90.0 ? 1.0 : (w.y - (MODEL_MATRIX[3].y + INSTANCE_CUSTOM.z)) / (0.10 + 0.28 * s);
		vec3 l = lueur.xyz - p;
		float dl = dot(l, l);
		vec3 lv = mat3(VIEW_MATRIX) * (l / sqrt(dl + 0.01));
		local = vec4(dot(lv.xy, repere.xy), dot(lv.xy, repere.zw), lv.z, lueur.w / (1.0 + dl * 0.12));
		float dist = length(q);
		float br = brume_loi.z > brume_loi.y ? pow(smoothstep(brume_loi.y, brume_loi.z, dist), brume_loi.w) * brume_loi.x : 1.0 - exp(-dist * brume_loi.x);
		voile = clamp(br, 0.0, 1.0);
		VERTEX = q;
		NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 0.8, 0.0) + vec3(0.0, 0.0, 0.6));
	}
}

vec2 case_uv(vec2 uv, float n) { return (clamp(uv, 0.004, 0.996) + vec2(mod(n, 8.0), floor(n / 8.0))) * 0.125; }
float direct(vec4 c, vec3 l) {
	vec3 q = l * l;
	float dessous = (c.x + c.y) * 0.24, derriere = 1.0 - c.w;
	return q.x * (l.x > 0.0 ? c.x : c.y) + q.y * (l.y > 0.0 ? c.z : dessous) + q.z * (l.z > 0.0 ? (c.x + c.y + c.z) * 0.36 + 0.06 : derriere * 0.9);
}
void fragment() {
	vec2 ma = (texture(planche_b, case_uv(UV, etat.x)).gb * 2.0 - 1.0) * 0.06;
	vec2 mb = (texture(planche_b, case_uv(UV, etat.y)).gb * 2.0 - 1.0) * 0.06;
	vec2 ua = case_uv(UV - ma * etat.z, etat.x), ub = case_uv(UV + mb * (1.0 - etat.z), etat.y);
	vec4 a = mix(texture(planche_a, ua), texture(planche_a, ub), etat.z);
	float e = mix(texture(planche_b, ua).r, texture(planche_b, ub).r, etat.z);
	float doux = clamp(sol_f, 0.0, 1.0);
	float op = a.a * teinte.a * doux;
	if (op < 0.004 && e < 0.02) discard;
	cote = vec4(a.rgb, a.a);
	ALBEDO = teinte.rgb * op * (1.0 - voile);
	AO = 0.45 + 0.55 * a.b;
	EMISSION = incandescence(e * e * 4.0 * feu * etat.w) * doux * min(teinte.a * 1.6, 1.0) + teinte.rgb * op * lueur_teinte * local.w * direct(cote, local.xyz);
	EMISSION = EMISSION * (1.0 - voile) + brume * (op * voile);
	ALPHA = op;
	ROUGHNESS = 1.0;
}
void light() {
	vec3 l = vec3(dot(LIGHT.xy, repere.xy), dot(LIGHT.xy, repere.zw), LIGHT.z);
	DIFFUSE_LIGHT += direct(cote, l) * ATTENUATION * LIGHT_COLOR * 0.36;
}
