shader_type spatial;
// Chaussées, trottoirs, cours : matière photo, marquages analytiques usés, réparations, fissures, flaques.
// k.y : 0 nu, 1 rue à double sens, 2 boulevard, 3 passage piéton, 4/5 ligne d'arrêt, 6 quai portuaire, 20 trottoir, 21 pelouse
#include "ville.gdshaderinc"
uniform sampler2DArray mat_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray mat_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float temps = 0.0;
varying flat vec4 k; varying vec3 w; varying vec3 wn;
void vertex() { k = floor(CUSTOM0 * 255.0 + 0.5); w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
float bande(float x, float demi) { float f = fwidth(x) * 0.75 + 0.002; return clamp((demi + f * 0.5 - abs(x)) / f, 0.0, 1.0) * min(1.0, demi * 2.0 / f); }
float tirets(float s, float plein, float periode) { float x = abs(mod(s, periode) - plein * 0.5); return smoothstep(0.06, -0.06, x - plein * 0.5); }
void fragment() {
	int mode = int(k.y + 0.5); float lay = k.x; vec3 n = normalize(wn); float dist = length(w - CAMERA_POSITION_WORLD); bool plat = n.y > 0.7;
	vec3 teinte = vers_lineaire(COLOR.rgb) / 0.2140; vec4 e = texture(mat_n, vec3(UV, lay)); vec3 alb = texture(mat_c, vec3(UV, lay)).rgb * teinte;
	float gros = bruit(w.xz * 0.055), moyen = bruit(w.xz * 0.32), ru = e.z; float route = (mode < 20 && plat) ? 1.0 : 0.0; bool asphalte = lay > 21.5 && lay < 23.5;
	if (asphalte) {
		// raccords de bitume rectangulaires et traces d'usure dans le sens de circulation
		vec2 g = vec2(UV2.x / 3.3, UV2.y / 7.5), c = floor(g); float r = h1(c + k.z); 
		if (route > 0.5 && mode != 0 && r > 0.80) { vec2 f = fract(g), q = vec2(0.12 + 0.2 * h1(c + 3.0), 0.1 + 0.25 * h1(c + 7.0)); vec2 d = min(f - q, 1.0 - q * 0.8 - f); float s = min(d.x * 3.3, d.y * 7.5); float bo = smoothstep(0.0, 0.03, s); alb = mix(alb, alb * (r > 0.92 ? 1.45 : 0.62), bo); alb *= 1.0 - 0.5 * smoothstep(0.05, 0.0, abs(s)); }
		alb *= 0.78 + 0.32 * gros + 0.22 * moyen;
		if (mode == 1 || mode == 2 || mode == 4 || mode == 5) { float vo = abs(UV2.x) - (mode == 2 ? 3.0 : 1.9); alb *= 1.0 + 0.10 * (1.0 - smoothstep(0.0, 0.9, abs(abs(vo) - 0.75))); }
		// taches d'huile
		alb *= 1.0 - 0.35 * smoothstep(0.80, 0.95, bruit(w.xz * 0.9)) * smoothstep(0.4, 0.7, gros);
	} else alb *= 0.80 + 0.22 * gros + 0.20 * moyen;
	if (mode == 20 && plat) alb *= 1.0 - 0.22 * smoothstep(0.86, 0.93, bruit(w.xz * 5.0)) - 0.12 * smoothstep(0.6, 0.9, moyen);
	if (mode == 21) alb *= mix(vec3(0.75, 0.9, 0.7), vec3(1.25, 1.12, 0.75), gros * 0.7 + moyen * 0.3);
	// marquages
	float mq = 0.0; float x = UV2.x, s = UV2.y, demi = k.z * 0.1, pk = k.w * 0.05, ax = abs(x);
	if (route > 0.5 && mode > 0) {
		if (mode == 1) { mq = bande(x, 0.06) * tirets(s, 3.0, 7.5); if (pk > 0.4) { mq = max(mq, bande(ax - (demi - pk - 0.1), 0.05) * tirets(s, 0.6, 1.2)); mq = max(mq, step(demi - pk - 0.1, ax) * bande(mod(s, 5.6) - 2.8, 0.05)); } }
		else if (mode == 2) { float voie = (demi - pk * 0.5) * 0.5 + pk * 0.5; mq = max(bande(ax - voie, 0.06) * tirets(s, 3.0, 9.0), bande(ax - (demi - 0.75), 0.07)); }
		else if (mode == 3) { mq = smoothstep(0.02, -0.02, abs(mod(x + 0.5, 1.0) - 0.5) - 0.26) * step(ax, demi - 0.5); }
		else if (mode == 4 || mode == 5) { float cote = mode == 5 ? x : -x; mq = max(bande(x, 0.06) * step(1.0, s), step(0.15, cote) * step(cote, demi - 0.5) * bande(s - 0.65, 0.25)); }
		else if (mode == 6) mq = max(bande(x, 0.07) * tirets(s, 3.0, 6.0), bande(ax - (demi - 0.8), 0.08));
		float us = smoothstep(0.18, 0.62, bruit(w.xz * 6.5) * 0.45 + bruit(w.xz * 1.3) * 0.55); mq *= 0.30 + 0.62 * us;
		alb = mix(alb, mode == 6 ? vec3(0.62, 0.42, 0.06) : vec3(0.60, 0.60, 0.57), mq); ru = mix(ru, 0.55, mq);
	}
	// pluie : sol sombre et flaques dans les creux
	vec4 m = lire_monde(w); float ciel = ciel_visible(m, w.y); vec2 nt = (e.xy - 0.5) * 2.0; float fl = 0.0;
	if (mouille > 0.01 && plat && mode != 21) {
		float creux = bruit(w.xz * 0.23) * 0.6 + bruit(w.xz * 0.71) * 0.3 + (1.0 - e.a) * 0.25; if (route > 0.5 && demi > 0.0) creux += 0.16 * smoothstep(1.2, 0.2, demi - ax);
		fl = smoothstep(0.60, 0.70, creux) * mouille; alb *= mix(1.0, 0.52, mouille); ru = mix(mix(ru, ru * 0.45, mouille), 0.03, fl); nt *= 1.0 - fl;
		vec2 gp = w.xz * 2.2, gc = floor(gp); float ph = fract(temps * 1.3 + h1(gc)); float rd = length(fract(gp) - 0.5 - 0.25 * (vec2(h1(gc + 1.0), h1(gc + 2.0)) - 0.5)); nt += fl * normalize(fract(gp) - 0.5 + 1e-3) * sin((rd - ph * 0.5) * 60.0) * smoothstep(0.08, 0.0, abs(rd - ph * 0.5)) * (1.0 - ph) * 0.12 * smoothstep(40.0, 10.0, dist);
	}
	vec3 t, b; if (plat) { vec3 dp1 = dFdx(w), dp2 = dFdy(w); vec2 d1 = dFdx(UV), d2 = dFdy(UV); float det = d1.x * d2.y - d1.y * d2.x; t = normalize((dp1 * d2.y - dp2 * d1.y) * sign(det) + vec3(1e-6, 0, 0)); b = -normalize((dp2 * d1.x - dp1 * d2.x) * sign(det) + vec3(0, 0, 1e-6)); } else { t = normalize(vec3(n.z, 0, -n.x)); b = cross(n, t); }
	n = normalize(n + (t * nt.x + b * nt.y) * smoothstep(120.0, 20.0, dist));
	if (mode == 22) { // bassins : eau calme, fond sombre, rides légères
		vec2 q = w.xz; nt = (vec2(bruit(q * 1.6 + temps * 0.35), bruit(q * 1.6 - temps * 0.3 + 20.0)) - 0.5) * 0.10 + (vec2(bruit(q * 5.0 + temps * 0.8), bruit(q * 5.0 - temps * 0.7 + 9.0)) - 0.5) * 0.05 * smoothstep(60.0, 8.0, dist);
		n = normalize(vec3(nt.x, 1.0, nt.y)); alb = mix(vec3(0.010, 0.022, 0.018), vec3(0.030, 0.045, 0.028), gros) * 1.2; ru = 0.05; fl = 0.6;
	}
	ALBEDO = alb; ROUGHNESS = clamp(ru, 0.03, 1.0); SPECULAR = 0.5; AO = clamp(COLOR.a * mix(1.0, e.a, 0.7) * mix(0.18, 1.0, ciel), 0.0, 1.0); AO_LIGHT_AFFECT = 0.0;
	EMISSION = alb * (lampes(w, n) + rebond * rebond_force * (1.0 - ciel * 0.6)); 
	if (nuit > 0.01 && mouille > 0.01) EMISSION += lampes(w, n) * (0.05 + 0.25 * fl) * mouille;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); lit_loin = soleil_lointain(w, n, dist);
}
#include "lumiere.gdshaderinc"
