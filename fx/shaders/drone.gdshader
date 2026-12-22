shader_type spatial;
#include "res://characters/shaders/lampes_ville.gdshaderinc"
// Peinture blindée usée, hélices en rotation (alpha de sommet 0,5), œil rouge (alpha 0).
uniform sampler2D metal : source_color, filter_linear_mipmap, repeat_enable;
varying vec4 c;
varying vec3 lp;
void vertex() {
	c = COLOR;
	if (c.a > 0.3 && c.a < 0.7) {
		vec2 moyeu = vec2(UV2.x, -(1.0 - UV2.y));
		float a = TIME * 73.0, s = sin(a), k = cos(a);
		vec2 d = VERTEX.xz - moyeu;
		VERTEX.xz = moyeu + vec2(d.x * k - d.y * s, d.x * s + d.y * k);
	}
	lp = VERTEX;
}
void fragment() {
	float u = texture(metal, lp.xz * 1.7 + lp.y).r;
	ALBEDO = c.rgb * (0.55 + 0.9 * u) + smoothstep(0.62, 0.9, u) * 0.06;
	METALLIC = 0.55;
	ROUGHNESS = 0.42 + 0.3 * (1.0 - u);
	EMISSION = c.a < 0.2 ? vec3(2.0, 0.12, 0.05) : vec3(0.0);
	EMISSION += eclairage_lampes(VERTEX, NORMAL, VIEW, INV_VIEW_MATRIX, ALBEDO, ROUGHNESS, METALLIC);
}
