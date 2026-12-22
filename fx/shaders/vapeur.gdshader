shader_type spatial;
// Cône de condensation (mur du son) et traînées d'humidité : blanc mat, éclairé par le ciel.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform float force = 1.0;
varying vec2 st;
void vertex() { st = UV; }
void fragment() {
	float n = texture(bruit, vec2(st.x * 3.0, st.y * 0.8 - clock * 2.1)).r * 0.65 + texture(bruit, vec2(st.x * 9.0, st.y * 1.7 - clock * 4.0)).g * 0.45;
	float bord = smoothstep(0.0, 0.08, st.y) * pow(1.0 - st.y, 1.5);
	ALBEDO = vec3(0.92);
	NORMAL = normalize(vec3(0.0, 0.5, 0.8));
	ROUGHNESS = 1.0;
	ALPHA = clamp(bord * smoothstep(0.32, 0.85, n) * force * 0.85, 0.0, 0.8);
}
