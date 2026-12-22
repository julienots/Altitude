shader_type spatial;
render_mode blend_add, unshaded, cull_back, shadows_disabled, fog_disabled, depth_draw_never;
// Champ ou carapace d'un boss : liseré, mailles qui se fissurent quand la solidité baisse.
uniform vec4 teinte : source_color = vec4(0.6, 0.85, 1.0, 1.0);
uniform float solidite : hint_range(0.0, 1.0) = 1.0;
varying vec3 pos;
void vertex() { pos = VERTEX; }
vec2 hash2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	vec2 uv = vec2(atan(pos.x, pos.z) * 2.4, pos.y * 3.2);
	vec2 i = floor(uv); vec2 f = fract(uv);
	float d1 = 9.0; float d2 = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		float d = length(g + hash2(i + g) - f);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) d2 = d;
	}
	float edge = 1.0 - smoothstep(0.0, mix(0.22, 0.06, solidite), d2 - d1);
	float a = rim * 0.55 + edge * mix(0.75, 0.16, solidite) * (0.35 + rim);
	ALBEDO = teinte.rgb * a * (0.8 + 0.2 * sin(TIME * 5.0 + pos.y * 6.0));
	ALPHA = clamp(a, 0.0, 1.0);
}
