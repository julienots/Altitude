shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Balaye la carte des hauteurs vers le soleil : hauteur sous laquelle chaque point est à l'ombre.
uniform sampler2D monde : filter_linear, repeat_disable;
uniform vec2 vers_soleil = vec2(0.7, 0.7);
uniform float pente = 1.0;
void fragment() {
	float s = -100.0, t = 1.5; float j = fract(sin(dot(floor(UV * 1024.0), vec2(12.9898, 78.233))) * 43758.5453);
	for (int i = 0; i < 72; i++) { float d = t + (t * 0.055) * j; float h = textureLod(monde, UV + vers_soleil * d / 1792.0, 0.0).r * 300.0; s = max(s, h - d * pente); t = t * 1.062 + 1.0; }
	COLOR = vec4(s, 0.0, 0.0, 1.0);
}
