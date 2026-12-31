shader_type spatial;
// Façades : 0 matière photo, 1/3/4 tuile cuite (logement, bureau, commerce), 2 vitrage, 5 métal, 6 panneau solaire.
#include "ville.gdshaderinc"
uniform sampler2DArray mat_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray mat_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tuile_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tuile_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray pieces : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D visible_l1 : filter_nearest, repeat_disable;
uniform vec3 teintes[32];
uniform float heure = 14.0;
uniform vec3 jour_interieur : source_color = vec3(0.5);
uniform bool masse = false;      // niveau 1 : les bâtiments affichés en détail disparaissent
instance uniform float fondu = 1.0;
varying flat vec4 k;
varying vec3 w; varying vec3 wn; varying flat float vis;
void vertex() {
	k = floor(CUSTOM0 * 255.0 + 0.5);
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); vis = 1.0;
	if (masse) { vis = texelFetch(visible_l1, ivec2(UV2 + 0.5), 0).r; if (vis < 0.01) VERTEX = vec3(0.0, -400.0, 0.0); }
}
vec3 interieur(vec2 cell, vec2 f, vec3 v, int room, float seed, float dist, out float eclaire) {
	float a = h1(cell + seed * 1.7), b = h1(cell.yx * 1.3 + seed * 3.1 + 7.0), c = h1(cell + 41.0 + seed);
	vec3 dim = room == 2 ? vec3(3.0, 1.9, 5.5) : (room == 1 ? vec3(1.6, 1.85, 6.0) : (room == 3 ? vec3(4.0, 2.4, 8.0) : vec3(1.65, 1.5, 4.4)));
	vec2 p = f * 2.0 - 1.0; if (a > 0.5 && room != 1) { p.x = -p.x; v.x = -v.x; }
	vec3 d = vec3(v.xy / dim.xy, max(-v.z, 0.02) / dim.z);
	vec2 t2 = (sign(d.xy) - p) / (d.xy + sign(d.xy) * 1e-5); float t = min(min(t2.x, t2.y), 1.0 / d.z);
	vec3 q = vec3(p, 0.0) + d * t; vec2 uv = q.xy / (1.0 + q.z) * 0.5 + 0.5;
	float base = room == 0 ? floor(b * 9.99) : (room == 1 ? 10.0 + floor(b * 4.99) : (room == 2 ? 15.0 + floor(b * 7.99) : 23.0));
	vec3 col = textureLod(pieces, vec3(uv.x, 1.0 - uv.y, base), clamp(log2(dist * 0.045), 0.0, 6.0)).rgb;
	// allumage : logements le soir, bureaux surtout avant 21 h, commerces en soirée
	float h = heure < 12.0 ? heure + 24.0 : heure;
	float part = room == 0 ? mix(0.62, 0.10, smoothstep(22.0, 25.5, h)) : (room == 1 ? mix(0.55, 0.13, smoothstep(19.5, 23.0, h)) : mix(0.92, 0.35, smoothstep(21.0, 24.0, h)));
	eclaire = step(c, part);
	vec3 tl = room == 1 ? mix(vec3(0.86, 0.93, 1.0), vec3(1.0, 0.86, 0.66), step(0.6, b)) : mix(vec3(1.0, 0.72, 0.42), vec3(1.0, 0.86, 0.68), b);
	vec3 allume = col * tl * (0.75 + 0.7 * a);
	vec3 de_jour = col * jour_interieur * (0.10 + 0.42 * (1.0 - q.z) * (1.0 - q.z));
	// store ou voilage selon la pièce
	float store = room == 2 ? 0.0 : (h1(cell * 1.9 + seed) < (room == 1 ? 0.35 : 0.3) ? h1(cell + 9.0 + seed) * 0.75 : 0.0);
	if (f.y > 1.0 - store) { vec3 s = room == 1 ? vec3(0.62) * (0.85 + 0.15 * sin(f.y * 190.0)) : mix(vec3(0.72, 0.68, 0.6), vec3(0.75, 0.6, 0.5), a) * (0.8 + 0.2 * sin(f.x * 70.0)); allume = s * tl * 0.42; de_jour = s * jour_interieur * 0.75; }
	return mix(de_jour, allume, eclaire * max(nuit, 0.0)) + allume * eclaire * 0.12 * (1.0 - nuit) * (room == 2 ? 2.2 : 0.5);
}
void fragment() {
	int mode = int(k.y + 0.5);
	float fd = masse ? vis : fondu;
	if (fd < 0.99) { float tr = trame(FRAGCOORD.xy); if (masse ? 1.0 - tr > fd : tr >= fd) discard; }
	vec3 n = normalize(wn), v = w - CAMERA_POSITION_WORLD; float dist = length(v); v /= dist;
	bool plat = abs(n.y) > 0.75; vec3 t = plat ? vec3(1, 0, 0) : normalize(vec3(n.z, 0, -n.x)); vec3 b = cross(n, t);
	vec3 teinte = vers_lineaire(COLOR.rgb); float ao = COLOR.a; vec4 m = lire_monde(w + n * 2.0); float ciel = ciel_visible(m, w.y);
	vec3 alb; vec3 nt; float ru, vitre = 0.0, met = 0.0; vec3 emi = vec3(0.0); vec2 uvg = UV; int room = 0;
	if (mode == 1 || mode == 3 || mode == 4) {
		vec3 c = vec3(UV.x, -UV.y, k.x); vec4 a = texture(tuile_c, c), e = texture(tuile_n, c);
		float ta = smoothstep(0.7, 0.95, a.a), tb = smoothstep(0.25, 0.45, a.a) * (1.0 - ta);
		alb = a.rgb * mix(vec3(1.0), teinte, ta) * mix(vec3(1.0), teintes[int(k.w)] * 1.1, tb);
		nt = vec3((e.xy - 0.5) * 2.0, 0.0); ru = e.z; vitre = e.a; room = mode == 1 ? 0 : (mode == 3 ? 1 : 2);
	} else if (mode == 2) { vitre = 1.0; alb = vec3(0.02); nt = vec3(0.0); ru = 0.06; room = int(k.w); }
	else {
		vec3 c = vec3(UV, k.x); alb = texture(mat_c, c).rgb * 2.0 * teinte; vec4 e = texture(mat_n, c); nt = vec3((e.xy - 0.5) * 2.0, 0.0); ru = e.z; ao *= mix(1.0, e.a, 0.7);
		if (mode == 6) { ru = 0.12; vec2 g = abs(fract(UV * 12.0) - 0.5); alb = teinte * (max(g.x, g.y) > 0.47 ? 3.0 : 1.0); }
	}
	// salissures : ruissellement sous les appuis, pied de mur, variation large
	float sal = bruit(vec2(dot(w, t) * 1.7, w.y * 0.11) + k.z) * 0.5 + bruit(vec2(dot(w, t) * 0.35, w.y * 0.3)) * 0.5;
	float pied = smoothstep(2.2, 0.0, w.y - 6.1) * 0.35;
	if (!plat && vitre < 0.5) alb *= mix(1.0, 0.62 + 0.55 * sal, 0.5) * (1.0 - pied * (0.4 + 0.6 * sal));
	else if (plat) alb *= 0.72 + 0.5 * bruit(w.xz * 0.35);
	alb *= 1.0 - 0.25 * mouille * (1.0 - vitre); ru = mix(ru, ru * 0.62, mouille * (plat ? 1.0 : 0.6));
	if (vitre > 0.4) {
		vec3 vt = vec3(dot(v, t), dot(v, b), dot(v, n)); float ec; vec2 cell = floor(uvg);
		vec3 it = interieur(cell, fract(uvg), vt, room, k.z * 0.37, dist, ec);
		float fr = pow(1.0 - clamp(-vt.z, 0.0, 1.0), 4.0);
		float fa = h1(vec2(k.z, 3.7)); vec3 vt_ = fa < 0.34 ? vec3(0.72, 0.84, 0.92) : (fa < 0.52 ? vec3(0.86, 0.66, 0.44) : (fa < 0.68 ? vec3(0.62, 0.80, 0.72) : (fa < 0.84 ? vec3(0.42, 0.47, 0.52) : vec3(0.90, 0.92, 0.92)))); if (room != 1) vt_ = vec3(0.75, 0.82, 0.86);
		float refl = (room == 1 ? 0.52 : 0.16); if (room == 1) it *= mix(vt_ * 0.45, vec3(1.0), ec * nuit);
		emi = it * (1.0 - refl) * (1.0 - fr * 0.8) * mix(0.9, 1.0, ec * nuit) * vitre;
		// léger gauchissement du vitrage : chaque vantail renvoie un autre morceau de ciel
		vec2 ga = (vec2(h1(cell + 3.0), h1(cell + 5.0)) - 0.5) * 0.035;
		n = normalize(n + t * ga.x + b * ga.y); alb = vec3(room == 1 ? vec3(0.42, 0.50, 0.55) : vec3(0.6)) * refl * 1.0; met = refl; ru = 0.07; ao = mix(0.35, 1.0, ciel);
		alb = mix(vec3(0.02), vt_, refl);
	} else { n = normalize(n + t * nt.x + b * nt.y); if (mode == 5) met = 0.8; }
	alb = mix(alb, vec3(dot(alb, vec3(0.3, 0.6, 0.1))), 0.12); ALBEDO = alb; ROUGHNESS = clamp(ru, 0.05, 1.0); METALLIC = met; SPECULAR = 0.5;
	AO = clamp(ao * mix(0.25, 1.0, ciel), 0.0, 1.0); AO_LIGHT_AFFECT = 0.0;
	EMISSION = emi + alb * (1.0 - vitre) * (lampes(w, n) + rebond * rebond_force * (1.0 - ciel * 0.6) * ao);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	lit_loin = soleil_lointain(w, n, dist);
}
#include "lumiere.gdshaderinc"
