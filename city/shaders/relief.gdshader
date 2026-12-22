shader_type spatial;
// Collines, plages, rochers : mélange selon la pente et l'altitude.
#include "ville.gdshaderinc"
uniform sampler2DArray mat_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray mat_n : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 w; varying vec3 wn;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	vec3 n = normalize(wn); float dist = length(w - CAMERA_POSITION_WORLD); float g = bruit(w.xz * 0.02), f = bruit(w.xz * 0.13);
	vec2 uv = w.xz / 4.0; vec3 herbe = texture(mat_c, vec3(uv * 1.3, 28.0)).rgb, gar = texture(mat_c, vec3(uv, 32.0)).rgb * 1.25, sab = texture(mat_c, vec3(uv, 30.0)).rgb, ter = texture(mat_c, vec3(uv, 29.0)).rgb;
	vec2 ur = abs(n.x) > abs(n.z) ? vec2(w.z, -w.y) : vec2(w.x, -w.y); vec3 roc = texture(mat_c, vec3(ur / 11.0, 35.0)).rgb * vec3(1.15, 1.12, 1.05); vec3 rsol = texture(mat_c, vec3(w.xz / 15.0, 31.0)).rgb * 1.1;
	float sec = clamp(COLOR.g * 0.6 + f * 0.6 - 0.1, 0.0, 1.0); vec3 alb = mix(herbe * vec3(0.95, 0.95, 0.8), gar * vec3(1.1, 1.0, 0.7), smoothstep(0.3, 0.7, sec)); alb = mix(alb, ter * vec3(0.8, 0.75, 0.62), smoothstep(0.66, 0.86, f * 0.6 + g * 0.45));
	float rr = clamp(COLOR.r + (f - 0.5) * 0.6, 0.0, 1.0); alb = mix(alb, n.y > 0.75 ? rsol : roc, smoothstep(0.35, 0.65, rr)); alb = mix(alb, sab * (0.9 + 0.2 * f), smoothstep(0.4, 0.6, COLOR.b + (f - 0.5) * 0.25));
	// deux échelles : matière de près, couvert forestier modelé de loin, grandes nappes de teinte, sentiers
	float nappe = bruit(w.xz * 0.0045), bo = smoothstep(0.50, 0.62, COLOR.g + (f - 0.5) * 0.16) * (1.0 - smoothstep(0.35, 0.65, rr)) * smoothstep(2.5, 5.0, w.y) * (1.0 - smoothstep(0.3, 0.6, COLOR.b));
	float gris = dot(alb, vec3(0.3, 0.6, 0.1)); alb = mix(alb, gris * mix(vec3(0.88, 1.06, 0.66), vec3(1.12, 1.02, 0.72), nappe), 0.62); alb *= 0.82 + 0.3 * nappe;
	float se = smoothstep(0.014, 0.006, abs(bruit(w.xz * 0.0062 + 3.0) - 0.5)) * (1.0 - bo * 0.5) * step(3.0, w.y) * smoothstep(0.8, 0.9, n.y); alb = mix(alb, vec3(0.30, 0.25, 0.18), se * 0.8);
	vec2 q = w.xz * 0.15; float h0 = bruit(q) * 0.55 + bruit(q * 2.3 + 7.0) * 0.45, hx = bruit(q + vec2(0.35, 0.0)) * 0.55 + bruit(q * 2.3 + vec2(7.8, 7.0)) * 0.45, hz = bruit(q + vec2(0.0, 0.35)) * 0.55 + bruit(q * 2.3 + vec2(7.0, 7.8)) * 0.45;
	float loin = smoothstep(45.0, 170.0, dist) * bo * (1.0 - se); vec3 cime = mix(vec3(0.012, 0.022, 0.010), mix(vec3(0.060, 0.085, 0.030), vec3(0.085, 0.092, 0.040), nappe), smoothstep(0.2, 0.8, h0)); alb = mix(alb, cime, loin); alb = mix(alb, alb * vec3(0.6, 0.66, 0.5), bo * (1.0 - loin)); n = normalize(n + vec3(h0 - hx, 0.0, h0 - hz) * 2.2 * loin * smoothstep(1800.0, 500.0, dist));
	float mou = smoothstep(0.9, 0.15, w.y) * 0.45; alb *= (1.0 - mou) * (1.0 - 0.25 * mouille);
	vec4 e = texture(mat_n, vec3(uv, 32.0)); n = normalize(n + vec3((e.x - 0.5), 0, -(e.y - 0.5)) * 1.2 * smoothstep(90.0, 15.0, dist));
	ALBEDO = alb; ROUGHNESS = mix(0.92, 0.45, max(mou * 1.6, mouille * 0.5)); AO = 1.0; EMISSION = alb * lampes(w, n);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); vec2 u = abs(w.xz); lit_loin = max(u.x, u.y) < 880.0 ? soleil_lointain(w, n, dist) : 1.0;
}
#include "lumiere.gdshaderinc"
