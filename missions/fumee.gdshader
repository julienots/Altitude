shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D bruit : repeat_enable, filter_linear_mipmap;
uniform vec4 teinte : source_color = vec4(0.05, 0.05, 0.055, 1.0);
varying float graine; varying float age;
void vertex() {
	graine = INSTANCE_CUSTOM.x; age = INSTANCE_CUSTOM.y;
	float s = length(MODEL_MATRIX[0].xyz);
	mat4 v = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * v * mat4(vec4(s, 0, 0, 0), vec4(0, s, 0, 0), vec4(0, 0, s, 0), vec4(0, 0, 0, 1));
}
void fragment() {
	vec2 p = UV - 0.5;
	float a = graine * 6.28 + age * 0.9; p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
	float n = texture(bruit, p * 0.6 + graine).r * 0.7 + texture(bruit, p * 1.4 - graine).r * 0.3;
	float d = smoothstep(0.5, 0.05, length(p) + (n - 0.5) * 0.42);
	ALBEDO = mix(teinte.rgb * 1.6, teinte.rgb, n) + vec3(0.32, 0.09, 0.01) * (1.0 - smoothstep(0.0, 0.3, age)) * n;
	ALPHA = d * 0.5 * smoothstep(0.0, 0.15, age) * (1.0 - smoothstep(0.45, 1.0, age));
}
