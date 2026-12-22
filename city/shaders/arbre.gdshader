shader_type spatial;
render_mode cull_disabled;
// Arbres proches : rameaux ajourés, vent, lumière traversante. S'efface en trame au profit de la silhouette lointaine.
#include "ville.gdshaderinc"
uniform sampler2DArray feuillage : source_color, filter_linear_mipmap, repeat_enable;
uniform float temps = 0.0;
uniform float vent = 0.35;
uniform vec2 passage = vec2(50.0, 58.0);
varying flat vec4 k; varying vec3 w; varying vec3 wn; varying flat float f;
void vertex() {
	k = floor(CUSTOM0 * 255.0 + 0.5); vec3 o = MODEL_MATRIX[3].xyz; w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	float a = k.y / 255.0; a *= a; float ph = o.x * 0.3 + o.z * 0.23;
	w.xz += a * vent * vec2(sin(temps * 1.1 + ph) * 0.28 + sin(temps * 2.7 + ph * 2.0 + w.y) * 0.08, cos(temps * 0.9 + ph) * 0.2 + sin(temps * 3.1 + k.z) * 0.07);
	w.y += k.w * vent * 0.06 * sin(temps * 4.3 + k.z * 1.7);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	f = 1.0 - smoothstep(passage.x, passage.y, length(o - CAMERA_POSITION_WORLD));
}
void fragment() {
	if (f < 0.99 && trame(FRAGCOORD.xy) >= f) discard;
	vec4 c = texture(feuillage, vec3(UV, k.x)); float feuille = k.w; if (feuille > 0.5 && c.a < 0.36) discard;
	vec3 n = normalize(wn); vec3 v = normalize(CAMERA_POSITION_WORLD - w); if (feuille < 0.5 && !FRONT_FACING) n = -n;
	vec4 m = lire_monde(w); float ciel = ciel_visible(m, w.y); float dist = length(CAMERA_POSITION_WORLD - w);
	vec3 al = c.rgb * 2.0 * vers_lineaire(COLOR.rgb); al = mix(al, vec3(dot(al, vec3(0.3, 0.6, 0.1))), feuille > 0.5 ? 0.22 : 0.35) * (feuille > 0.5 ? vec3(0.92, 1.0, 1.02) : vec3(1.05)); ALBEDO = al * mix(1.15, 1.32, feuille) * (1.0 - 0.25 * mouille); ROUGHNESS = mix(0.95, 0.62, feuille); SPECULAR = 0.25;
	AO = mix(0.35, 1.0, COLOR.a) * mix(0.6, 1.0, ciel); AO_LIGHT_AFFECT = 0.0; EMISSION = ALBEDO * lampes(w, vec3(0.0, 0.3, 0.0)) * 0.8;
	n = normalize(n + vec3(0.0, 0.7 * feuille, 0.0)); NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); lit_loin = soleil_lointain(w + vec3(0, 1.5, 0), n, dist) * mix(1.0, COLOR.a, 0.7);
}
void light() {
	float nl = dot(NORMAL, LIGHT); float a = ATTENUATION * (LIGHT_IS_DIRECTIONAL ? lit_loin : 1.0);
	float dos = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 3.0) * 0.30 * k.w;
	DIFFUSE_LIGHT += LIGHT_COLOR * a * (clamp(nl * 0.75 + 0.25 * k.w, 0.0, 1.0) + dos) / PI;
}
