shader_type spatial;
render_mode cull_disabled;
// Silhouettes d'arbres : un panneau tourné vers la caméra et un disque horizontal vu de dessus, à toutes distances.
#include "ville.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 dims[8];
uniform vec2 passage = vec2(50.0, 58.0);
varying vec3 w; varying vec3 wn; varying vec2 uvv; varying flat float f; varying flat float haut; varying flat vec3 tv; varying flat float hh;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; int e = int(INSTANCE_CUSTOM.x + 0.5); float s = INSTANCE_CUSTOM.y; vec2 d = dims[e] * s; hh = d.y; vec3 vc = CAMERA_POSITION_WORLD - (o + vec3(0, d.y * 0.6, 0)); float dist = length(vc); vc /= dist;
	haut = UV2.x; f = smoothstep(passage.x, passage.y, length(o - CAMERA_POSITION_WORLD)); float pl = smoothstep(0.45, 0.8, abs(vc.y)); f *= haut > 0.5 ? pl : 1.0 - pl * 0.65;
	vec3 r = normalize(vec3(vc.z, 0.0, -vc.x) + vec3(1e-5, 0, 0)); vec2 c = VERTEX.xy;
	if (haut > 0.5) { float a = INSTANCE_CUSTOM.z; w = o + vec3(c.x * cos(a) - c.y * sin(a), 0.0, c.x * sin(a) + c.y * cos(a)) * d.x + vec3(0, d.y * 0.68, 0); wn = normalize(vec3((w - o).x, d.x * 0.7, (w - o).z)); }
	else { vec3 up = normalize(mix(vec3(0, 1, 0), normalize(cross(vc, r)), 0.45 * abs(vc.y))); w = o + r * c.x * d.x + up * (c.y + 0.5) * d.y; wn = normalize(r * c.x * 1.6 + vec3(0, 1, 0) * (c.y * 1.2 + 0.25) + vc * 0.55); }
	uvv = (vec2(float(e % 2) * 2.0 + haut, float(e / 2)) + clamp(vec2(c.x + 0.5, 0.5 - c.y), 0.01, 0.99)) / 4.0; tv = vec3(0.9 + 0.25 * fract(o.x * 0.37), 0.95 + 0.15 * fract(o.z * 0.41), 0.9);
	if (f < 0.01) w = vec3(0.0, -500.0, 0.0); VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	if (f < 0.99 && 1.0 - trame(FRAGCOORD.xy) > f) discard;
	vec4 c = texture(atlas, uvv); if (c.a < 0.38) discard;
	vec3 n = normalize(wn); vec4 m = lire_monde(w); float ciel = ciel_visible(m, w.y); float dist = length(CAMERA_POSITION_WORLD - w);
	vec3 al = mix(c.rgb, vec3(dot(c.rgb, vec3(0.3, 0.6, 0.1))), 0.2); ALBEDO = al * tv * 1.25; ROUGHNESS = 0.9; SPECULAR = 0.15; AO = mix(0.35, 1.0, ciel) * (haut > 0.5 ? 1.0 : 0.72); AO_LIGHT_AFFECT = 0.0; EMISSION = ALBEDO * lampes(w, vec3(0.0)) * 0.6;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); vec2 u = abs(w.xz); lit_loin = max(u.x, u.y) < 880.0 ? soleil_lointain(w + vec3(0, hh * 0.35, 0), n, dist) : 1.0;
}
void light() { float nl = dot(NORMAL, LIGHT); DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? lit_loin : 1.0) * clamp(nl * 0.8 + 0.2, 0.0, 1.0) / PI; }
