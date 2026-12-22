shader_type canvas_item;
uniform float force = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.9, 2.0);
	float r = length(p * vec2(0.92, 1.0));
	COLOR = vec4(0.62, 0.06, 0.03, smoothstep(0.72, 1.45, r) * force * 0.75);
}
