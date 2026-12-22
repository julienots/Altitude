shader_type canvas_item;
// Voile des menus : sombre du côté du texte, la ville reste visible de l'autre.
uniform float cote = 0.0;      // 0 gauche, 1 plein, 2 bas
uniform float force = 1.0;
uniform float pli = 0.62;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float g = 1.0 - smoothstep(0.0, pli, UV.x);
	float left = 0.26 + 0.70 * g * g * (3.0 - 2.0 * g) * 0.96;
	float full = 0.84 + 0.10 * length(UV - 0.5);
	float down = smoothstep(0.35, 1.0, UV.y) * 0.85;
	float a = cote < 0.5 ? left : (cote < 1.5 ? full : down);
	a += (h(FRAGCOORD.xy) - 0.5) / 128.0;
	COLOR = vec4(0.030, 0.042, 0.060, clamp(a, 0.0, 1.0) * force);
}
