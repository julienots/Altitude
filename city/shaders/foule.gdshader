shader_type spatial;
// Passants lointains : marche calculée par sommet. Couleur d'instance = haut ; personnalisé = (phase, vitesse, teint et cheveux, bas).
#include "ville.gdshaderinc"
uniform float temps = 0.0;
varying vec3 alb; varying vec3 w; varying vec3 wn;
void vertex() {
	vec4 k = floor(CUSTOM0 * 255.0 + 0.5); vec4 c = INSTANCE_CUSTOM; float ph = temps * c.y * 4.3 + c.x * 6.283; float s = k.z > 0.5 ? 1.0 : -1.0; vec3 v = VERTEX; float amp = clamp(c.y / 1.4, 0.0, 1.6);
	if (k.y > 0.5 && k.y < 1.5) { float a = sin(ph) * s * 0.48 * amp; float g = max(0.0, cos(ph) * s) * 0.75 * amp; float h = 0.92; float l = h - v.y; v.z -= sin(a) * l; v.y = h - cos(a) * l; if (VERTEX.y < 0.5) { float b = (0.5 - VERTEX.y) / 0.5; v.z += g * b * 0.36; v.y += g * b * 0.12; } }
	else if (k.y > 1.5) { float a = -sin(ph) * s * 0.42 * amp; float l = 1.42 - v.y; v.z -= sin(a) * l; v.y = 1.42 - cos(a) * l; }
	v.y += abs(cos(ph)) * 0.025 * amp;
	float t = fract(c.z * 7.13); vec3 peau = mix(vec3(0.62, 0.40, 0.28), vec3(0.18, 0.09, 0.055), t * t); vec3 chev = mix(vec3(0.02, 0.016, 0.012), vec3(0.22, 0.13, 0.06), fract(c.z * 3.7)); float b = fract(c.w * 5.3); vec3 bas = mix(vec3(0.02, 0.025, 0.04), vec3(0.22, 0.18, 0.13), b * b);
	alb = k.x < 0.5 ? vers_lineaire(COLOR.rgb / 0.735) : (k.x < 1.5 ? bas : (k.x < 2.5 ? peau : (k.x < 3.5 ? vec3(0.03) : chev)));
	VERTEX = v; w = (MODEL_MATRIX * vec4(v, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 n = normalize(wn); float dist = length(CAMERA_POSITION_WORLD - w); vec4 m = lire_monde(w); ALBEDO = alb; ROUGHNESS = 0.85; AO = mix(0.3, 1.0, ciel_visible(m, w.y)); AO_LIGHT_AFFECT = 0.0; EMISSION = alb * lampes(w, n);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); lit_loin = soleil_lointain(w, n, dist);
}
#include "lumiere.gdshaderinc"
