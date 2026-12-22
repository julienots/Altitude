shader_type spatial;
render_mode cull_disabled;
// Mer : houle multi-ondes, Fresnel, teinte selon la profondeur, écume au rivage et sur les crêtes.
#include "ville.gdshaderinc"
uniform sampler2D fonds : filter_linear, repeat_disable;
uniform float temps = 0.0;
uniform vec3 ciel_teinte : source_color = vec3(0.4, 0.55, 0.7);
uniform float jour = 1.0;
varying vec3 w; varying float crete;
vec3 onde(vec2 p, vec2 d, float l, float a, float v, inout vec2 pente) { float k = TAU / l, ph = dot(p, d) * k + temps * v * k; float s = sin(ph), c = cos(ph); pente += d * k * a * c; return vec3(d.x * a * c * 0.7, a * s, d.y * a * c * 0.7); }
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float dist = length(w.xz - CAMERA_POSITION_WORLD.xz); float att = smoothstep(900.0, 60.0, dist); vec2 pn = vec2(0.0);
	float prof = 1.0 - texture(fonds, (w.xz + 1536.0) / 3072.0).r; float cote = smoothstep(0.18, 0.55, prof);
	vec3 o = onde(w.xz, normalize(vec2(0.25, -1.0)), 46.0, 0.42, 5.2, pn) + onde(w.xz, normalize(vec2(-0.5, -0.8)), 23.0, 0.20, 4.0, pn) + onde(w.xz, normalize(vec2(0.8, -0.45)), 11.0, 0.09, 3.0, pn);
	o *= att * mix(0.25, 1.0, cote); crete = o.y; w += o; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	vec2 fu = (w.xz + 1536.0) / 3072.0; bool dedans = max(abs(w.x), abs(w.z)) < 1530.0; float fond = dedans ? texture(fonds, fu).r * 15.0 - 12.0 : -12.0; float prof = max(0.0, w.y - fond); float dist = length(w - CAMERA_POSITION_WORLD);
	vec2 p = w.xz; vec2 g = vec2(0.0);
	for (int i = 0; i < 5; i++) { float fi = float(i); float a = fi * 2.4 + 0.5; vec2 d = vec2(cos(a), sin(a)); float l = 7.5 / pow(1.75, fi); float k = TAU / l; float q = dot(p, d) * k + temps * sqrt(9.8 * k) + bruit(p * 0.09 + fi * 7.0) * 5.0; g += d * cos(q) * 0.062 * smoothstep(l * 220.0, l * 30.0, dist); }
	g += (vec2(bruit(p * 1.9 + temps * 0.7), bruit(p * 1.9 - temps * 0.6 + 40.0)) - 0.5) * 0.16 * smoothstep(90.0, 5.0, dist);
	g += (vec2(bruit(p * 0.012 + temps * 0.02), bruit(p * 0.012 + 80.0)) - 0.5) * 0.05;
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	vec3 clair = vec3(0.075, 0.140, 0.138), large = vec3(0.012, 0.036, 0.052); vec3 eau = mix(clair, large, 1.0 - exp(-prof * 0.32)); eau = mix(vec3(0.26, 0.235, 0.17), eau, smoothstep(0.0, 2.4, prof));
	eau += vec3(0.006, 0.020, 0.019) * smoothstep(0.1, 0.6, crete);
	float e = bruit(p * 0.55 + temps * 0.15) * 0.6 + bruit(p * 1.7 - temps * 0.2) * 0.4; float ph = sin(prof * 3.4 + temps * 0.9 + bruit(p * 0.08) * 5.0) * 0.5 + 0.5;
	float ecume = smoothstep(1.5, 0.05, prof) * smoothstep(0.32, 0.72, e + ph * 0.38) + smoothstep(0.40, 0.66, crete) * smoothstep(0.62, 0.8, e) * 0.4; ecume = clamp(ecume, 0.0, 1.0) * (dedans ? 1.0 : 0.3);
	ALBEDO = mix(eau, vec3(0.82), ecume); ROUGHNESS = mix(0.07 + 0.16 * smoothstep(50.0, 900.0, dist), 0.8, ecume); SPECULAR = 0.5; METALLIC = 0.0; AO_LIGHT_AFFECT = 0.0; AO = 1.0;
	EMISSION = eau * 0.24 * ciel_teinte * jour + lampes(w, vec3(0, 1, 0)) * 0.10 * smoothstep(0.55, 0.9, bruit(p * vec2(0.9, 0.35) + temps * 0.6)) ;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); vec2 u = abs(w.xz); lit_loin = max(u.x, u.y) < 880.0 ? soleil_lointain(w, n, dist) : 1.0;
}
#include "lumiere.gdshaderinc"
