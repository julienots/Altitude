shader_type spatial;
// Champ hexagonal : presque invisible au repos, il se lit au limbe et là où il encaisse.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "commun.gdshaderinc"
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform float charge = 0.0;      // 0 replié, 1 déployé
uniform float parade = 0.0;
uniform vec3 avant = vec3(0.0, 0.0, -1.0);
uniform vec4 coups[6];           // direction, instant
uniform vec3 teinte = vec3(0.36, 0.78, 0.86);
varying vec3 bary;
varying flat vec3 num;
varying vec3 nl;
void vertex() { bary = COLOR.rgb; num = CUSTOM0.xyz; nl = VERTEX; }
void fragment() {
	vec3 b = bary, s = b.x > b.y ? (b.x > b.z ? vec3(b.x, max(b.y, b.z), num.x) : vec3(b.z, b.x, num.z)) : (b.y > b.z ? vec3(b.y, max(b.x, b.z), num.y) : vec3(b.z, b.y, num.z));
	float bord = s.x - s.y, alea = hasard(s.z + 3.0), px = fwidth(bord);
	float trait = 1.0 - smoothstep(0.018, 0.045 + px * 1.5, bord);
	vec3 n = normalize(nl);
	float ouvre = clamp(charge * 2.4 - (1.0 - dot(n, avant)) * 0.62 - alea * 0.28, 0.0, 1.0);
	if (ouvre <= 0.0) discard;
	float limbe = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 3.2);
	float flux = texture(bruit, n.xy * 0.6 + n.z * 0.3 + vec2(clock * 0.05, -clock * 0.11)).g;
	float e = limbe * (0.26 + 0.30 * flux) + trait * (0.035 + 0.30 * limbe) + 0.012 * flux;
	float choc = 0.0;
	for (int i = 0; i < 6; i++) {
		float t = clock - coups[i].w;
		if (t > 0.9 || t < 0.0) continue;
		float a = acos(clamp(dot(n, coups[i].xyz), -1.0, 1.0));
		float anneau = exp(-pow((a - t * 2.4) * 7.0, 2.0)) * exp(-t * 4.5), nappe = exp(-a * a * 11.0) * exp(-t * 6.5);
		choc += anneau * (0.35 + 1.3 * trait) + nappe * (0.7 + 1.3 * trait + 0.8 * step(0.55, alea));
	}
	float naissance = ouvre * (1.0 - ouvre) * 3.0;
	vec3 c = teinte * (e + choc + naissance * (0.10 + trait * 0.7)) + vec3(1.0) * pow(choc, 2.0) * 0.45;
	c += vec3(1.0, 0.82, 0.55) * parade * (limbe * 0.7 + trait * 0.35);
	ALBEDO = c * smoothstep(0.0, 0.25, ouvre) * smoothstep(0.02, 0.1, charge);
}
