// Fonctions communes à la ville : ombres portées lointaines, occlusion des rues, halos des lampadaires au sol, pluie, éclairage.
uniform sampler2D carte_monde : filter_linear_mipmap, repeat_disable;   // r : canopée/toits /300, g : ciel visible au sol, b : hauteur des toits voisins /300
uniform sampler2D carte_lampes : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D carte_ombre : filter_linear, repeat_disable;          // r : hauteur sous laquelle on est à l'ombre
uniform float nuit = 0.0;
uniform float mouille = 0.0;
uniform float ombre_debut = 80.0;
uniform float ombre_fin = 110.0;
uniform vec3 rebond : source_color = vec3(0.5, 0.45, 0.4);
uniform float rebond_force = 0.0;
varying float lit_loin;

const float MONDE = 1792.0;
vec2 monde_uv(vec2 p) { return (p + MONDE * 0.5) / MONDE; }
float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float bruit(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float trame(vec2 px) { return fract(52.9829189 * fract(dot(floor(px), vec2(0.06711056, 0.00583715)))); }
vec4 lire_monde(vec3 w) { return texture(carte_monde, monde_uv(w.xz)); }
float ciel_visible(vec4 m, float y) { return mix(m.g, 1.0, smoothstep(6.0, max(m.b * 300.0, 9.0), y)); }
float soleil_lointain(vec3 w, vec3 n, float dist) {
	float s = texture(carte_ombre, monde_uv(w.xz + n.xz * 2.6)).r;
	float l = smoothstep(-0.8, 1.6, w.y - s + n.y * 0.8);
	return mix(1.0, l, smoothstep(ombre_debut, ombre_fin, dist));
}
vec3 lampes(vec3 w, vec3 n) {
	if (nuit < 0.01) return vec3(0.0);
	vec3 l = texture(carte_lampes, monde_uv(w.xz + n.xz * 1.8)).rgb;
	return l * l * nuit * 3.2 * (exp(-max(w.y - 6.0, 0.0) * 0.17)) * (0.62 + 0.38 * n.y);
}
vec3 vers_lineaire(vec3 c) { return pow(c, vec3(2.2)); }
