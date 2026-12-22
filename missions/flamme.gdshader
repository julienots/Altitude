shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// Langue de feu : bruit étiré qui monte, cœur presque blanc, bords rouges, base ancrée.
uniform sampler2D bruit : repeat_enable, filter_linear_mipmap;
varying float graine; varying float age;
void vertex() {
	graine = INSTANCE_CUSTOM.x; age = INSTANCE_CUSTOM.y;
	mat4 v = mat4(normalize(INV_VIEW_MATRIX[0]), vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * v * mat4(vec4(s, 0, 0, 0), vec4(0, s, 0, 0), vec4(0, 0, s, 0), vec4(0, 0, 0, 1));
}
void fragment() {
	vec2 uv = UV; uv.y = 1.0 - uv.y;
	float t = TIME * 1.15 + graine * 17.0;
	float n = texture(bruit, vec2(uv.x * 0.55 + graine * 3.1, uv.y * 0.45 - t * 0.62)).r;
	float n2 = texture(bruit, vec2(uv.x * 1.3 - graine, uv.y * 0.9 - t * 1.05)).r;
	float x = (uv.x - 0.5 + (n - 0.5) * 0.55 * uv.y) * 2.0;
	float body = 1.0 - smoothstep(0.0, mix(0.72, 0.12, pow(uv.y, 0.8)), abs(x));
	float f = body * smoothstep(0.0, 0.10, uv.y) - uv.y * 0.72 - (1.0 - n2) * 0.62 * uv.y - 0.08;
	float life = smoothstep(0.0, 0.18, age) * (1.0 - smoothstep(0.6, 1.0, age));
	f = clamp(f * 2.1, 0.0, 1.0) * life;
	vec3 c = mix(vec3(0.75, 0.05, 0.0), vec3(1.0, 0.36, 0.04), smoothstep(0.05, 0.45, f));
	c = mix(c, vec3(1.0, 0.86, 0.48), smoothstep(0.5, 1.0, f));
	ALBEDO = c * f * 1.9;
	ALPHA = f * 0.55;
}
