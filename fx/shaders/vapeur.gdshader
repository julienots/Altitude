shader_type spatial;
// Cône de condensation (mur du son) et traînées d'humidité : blanc mat, éclairé par le ciel.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform float force = 1.0;
varying vec2 st;
varying vec3 nv;
void vertex() { st = UV; nv = normalize(mat3(MODELVIEW_MATRIX) * NORMAL); }
void fragment() {
	// voile lisse, plus dense au limbe et juste avant l'arête du choc ; de fines stries suivent l'écoulement
	float n = texture(bruit, vec2(st.x * 2.0, st.y * 0.10 - clock * 0.9)).r;
	float stries = texture(bruit, vec2(st.x * 17.0, st.y * 0.12 - clock * 1.7)).r;
	float f = abs(dot(normalize(nv), VIEW));
	float voile = smoothstep(0.0, 0.55, st.y) * (1.0 - smoothstep(0.86 + 0.10 * n, 1.0, st.y));
	float epais = mix(0.20, 1.0, pow(1.0 - f, 2.2));
	ALBEDO = vec3(0.90, 0.93, 0.97);
	NORMAL = normalize(vec3(nv.xy * 0.7, 0.7));
	ROUGHNESS = 1.0;
	ALPHA = clamp(voile * epais * (0.20 + 0.95 * n * n) * (0.85 + 0.3 * stries) * force * 0.75, 0.0, 0.6);
}
