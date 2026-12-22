shader_type spatial;
// Carrosseries : couleur par instance ; personnalisé = (dégâts, feux stop, clignotant, salissure).
#include "ville.gdshaderinc"
varying flat vec4 k; varying vec3 w; varying vec3 wn; varying flat vec4 ic; varying vec3 lp; varying vec3 teinte;
void vertex() {
	k = floor(CUSTOM0 * 255.0 + 0.5); ic = INSTANCE_CUSTOM; lp = VERTEX; teinte = COLOR.rgb / 0.735; float dg = ic.x;
	if (dg > 0.01 && k.x < 6.0) { vec3 q = floor(VERTEX * 2.1 + 0.5); float n = h1(q.xz + q.y * 3.7) * 0.6 + h1(floor(VERTEX.xz * 4.0 + 0.5) + 9.0) * 0.4; VERTEX -= NORMAL * n * dg * 0.20; VERTEX.y -= dg * 0.10 * smoothstep(0.9, 1.4, VERTEX.y) * n; }
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	int m = int(k.x + 0.5); vec3 n = normalize(wn), v = normalize(CAMERA_POSITION_WORLD - w); float dist = length(CAMERA_POSITION_WORLD - w); vec4 mo = lire_monde(w + n); float ciel = ciel_visible(mo, w.y);
	vec3 alb = vers_lineaire(teinte); float ru = 0.28, me = 0.0, ao = COLOR.a; vec3 em = vec3(0.0); float fr = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	float sale = ic.w * smoothstep(0.75, 0.2, lp.y) * (0.5 + 0.5 * bruit(lp.zy * 7.0)); float joint = 0.0;
	// optiques dessinées sur la carrosserie : contour lisse à toute distance
	if (m == 0 && k.y > 1.0) {
		float dl = k.y * 0.01, larg = k.w * 0.01, hy = k.z / 150.0; float av = lp.z + dl, ar = dl - lp.z; float ax = abs(lp.x); bool dev = av < ar; float zf = dev ? av : ar;
		float t = (ax - larg * (dev ? 0.24 : 0.26)) + max(zf - 0.03, 0.0) * 0.95; float u = t / (dev ? 0.56 : 0.42); float haut = (dev ? 0.062 : 0.085) * smoothstep(0.0, 0.35, u) * (0.55 + 0.45 * smoothstep(1.05, 0.55, u)); float yc = hy + (dev ? 0.035 : 0.03) * u + (dev ? 0.0 : 0.09);
		float sd = max(abs(lp.y - yc) - haut, abs(u - 0.5) - 0.5); float fw = fwidth(lp.y) + 0.002; float dedans = smoothstep(fw, -fw, sd) * step(zf, 0.62);
		if (dedans > 0.01) {
			float bord = smoothstep(-0.012, -0.004, sd); vec2 q = vec2(t - (dev ? 0.17 : 0.14), lp.y - yc); float o1 = length(q), o2 = length(q - vec2(0.17, 0.0)); float ph = smoothstep(0.052, 0.046, min(o1, o2)); vec3 l; float lr = 0.05, lm = 0.0; vec3 le = vec3(0.0);
			float bande = smoothstep(0.011, 0.004, abs(q.y - haut * 0.55)); if (dev) { l = mix(vec3(0.10, 0.11, 0.12), vec3(0.34, 0.37, 0.40), ph * 0.7); l = mix(l, vec3(0.7), bande); lm = 0.4 * ph; le = vec3(1.0, 0.92, 0.78) * step(0.0, ic.y) * (ph * nuit * 9.0 + bande * (0.5 + 1.5 * nuit)); }
			else { l = vec3(0.16, 0.004, 0.003); le = vec3(0.9, 0.012, 0.004) * (step(0.0, ic.y) * nuit * 0.8 + max(ic.y, 0.0) * 2.6) * (0.35 + 0.65 * ph); }
			le += vec3(1.0, 0.36, 0.02) * 3.5 * step(0.5, abs(ic.z)) * step(0.0, ic.z * lp.x) * smoothstep(0.55, 0.65, u); le *= step(ic.x, 0.6);
			alb = mix(alb, l * (1.0 - 0.7 * bord), dedans); ru = mix(ru, lr, dedans); me = mix(me, lm, dedans); em += le * dedans * (1.0 - bord); m = dedans > 0.5 ? 99 : m;
		}
	}
	if (m == 0 && k.y > 1.0) { // nervure d'épaule et pli de bas de caisse : la lumière accroche le flanc
		float cote = smoothstep(0.55, 0.85, abs(n.x)) * smoothstep(60.0, 25.0, dist); float y1 = k.z / 150.0 + 0.17 + lp.z * 0.018, y2 = 0.40 + lp.z * 0.012; float a1 = (lp.y - y1) / 0.035, a2 = (lp.y - y2) / 0.05;
		n = normalize(n + vec3(0.0, (exp(-a1 * a1) * a1 * 1.1 - exp(-a2 * a2) * a2 * 0.8) * cote, 0.0)); alb *= 1.0 - 0.22 * exp(-a1 * a1 * 2.0) * step(a1, 0.0) * cote;
	}
	if (m == 0) { // joints de portières et de capot
		float z = lp.z; vec2 p = vec2(min(abs(z + 0.52), min(abs(z - 0.42), abs(z - 1.18))), lp.y); joint = smoothstep(0.012, 0.004, p.x) * step(0.36, lp.y) * step(abs(n.y), 0.6) * step(abs(n.z), 0.8) * smoothstep(35.0, 15.0, dist);
		alb *= 1.0 - 0.8 * joint; alb = mix(alb, vec3(0.16, 0.14, 0.11), sale * 0.6); ru = mix(0.26, 0.8, sale); me = 0.10; alb *= 0.86; float g = bruit(lp.xz * 9.0 + lp.y * 5.0); if (ic.x > 0.05) { float ra = smoothstep(0.62, 0.7, g) * ic.x; alb = mix(alb, vec3(0.12), ra); ru = mix(ru, 0.7, ra); } }
	else if (m == 1) { alb = vec3(0.012, 0.015, 0.017); ru = 0.05; if (ic.x > 0.35) { float c = abs(fract(h1(floor(lp.zy * 9.0)) + bruit(lp.zy * 26.0) * 2.0) - 0.5); alb = mix(alb, vec3(0.55, 0.6, 0.62), smoothstep(0.12, 0.02, c) * ic.x); ru = 0.4; } }
	else if (m == 2 || m == 10) { alb = vec3(0.018); ru = 0.6; if (m == 10) ao *= 0.4; }
	else if (m == 3) { alb = vec3(0.52); ru = 0.28; me = 0.85; }
	else if (m == 4) { float b = 0.5 + 0.5 * sin(lp.x * 90.0); alb = vec3(0.62, 0.66, 0.68) * (0.45 + 0.4 * b); ru = 0.08; me = 0.3; em = vec3(1.0, 0.9, 0.72) * nuit * 6.0 * step(ic.x, 0.6) * step(0.0, ic.y); em += vec3(1.0, 0.42, 0.04) * 5.0 * step(0.5, abs(ic.z)) * step(0.0, ic.z * lp.x) * step(0.78 * 0.9, abs(lp.x)); }
	else if (m == 5) { alb = vec3(0.30, 0.008, 0.006); ru = 0.12; em = vec3(1.0, 0.03, 0.01) * (nuit * 0.9 * step(0.0, ic.y) + max(ic.y, 0.0) * 4.0) * step(ic.x, 0.6); em += vec3(1.0, 0.42, 0.04) * 5.0 * step(0.5, abs(ic.z)) * step(0.0, ic.z * lp.x) * step(0.66, abs(lp.x)); }
	else if (m == 6) { alb = vec3(0.016); ru = 0.85; }
	else if (m == 7) { alb = vec3(0.7) * (1.0 - 0.75 * step(0.35, h1(floor(vec2(lp.x * 34.0, 3.0)))) * step(abs(fract(lp.y * 9.0) - 0.5), 0.3)); ru = 0.4; }
	if (mouille > 0.01) ru *= 1.0 - 0.3 * mouille;
	ALBEDO = alb; ROUGHNESS = ru; METALLIC = me; SPECULAR = 0.6; AO = clamp(ao * mix(0.3, 1.0, ciel), 0.0, 1.0); AO_LIGHT_AFFECT = 0.0; EMISSION = em + (alb + vec3(0.02 + 0.3 * fr) * step(ru, 0.3)) * lampes(w, n);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); lit_loin = soleil_lointain(w, n, dist);
}
#include "lumiere.gdshaderinc"
