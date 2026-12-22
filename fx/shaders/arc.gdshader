shader_type spatial;
// Arcs électriques : canal brisé, réamorcé plusieurs fois par seconde, cœur blanc très fin.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;
#include "commun.gdshaderinc"
uniform float clock = 0.0;
varying vec4 c;
varying float bord;
void vertex() {
	float t = clock - MODEL_MATRIX[1].x, u = t / max(MODEL_MATRIX[1].y, 0.001);
	if (u < 0.0 || u >= 1.0) { VERTEX = vec3(0.0); }
	else {
		vec3 a = MODEL_MATRIX[3].xyz, d = MODEL_MATRIX[0].xyz;
		float L = length(d), x = UV.x, g = MODEL_MATRIX[2].x + floor(clock * 24.0) * 3.7, amp = MODEL_MATRIX[2].y * L;
		vec3 dir = d / max(L, 0.001), n1 = normalize(cross(dir, abs(dir.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))), n2 = cross(dir, n1);
		float env = pow(sin(3.14159 * x), 0.7), f = 5.0 + L * 2.0;
		vec2 o = vec2(bruit1(x * f, g), bruit1(x * f, g + 5.0)) + 0.5 * vec2(bruit1(x * f * 2.7, g + 9.0), bruit1(x * f * 2.7, g + 13.0)) + 0.25 * vec2(bruit1(x * f * 7.0, g + 17.0), bruit1(x * f * 7.0, g + 21.0));
		vec3 p = a + d * x + (n1 * o.x + n2 * o.y) * amp * env + n1 * env * MODEL_MATRIX[2].z * L;
		vec3 q = (VIEW_MATRIX * vec4(p, 1.0)).xyz, s = normalize(cross(mat3(VIEW_MATRIX) * dir, q) + vec3(1e-4));
		float w = MODEL_MATRIX[1].z * (1.0 - 0.55 * x), pix = -q.z * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y), W = max(w * 5.0, abs(pix) * 2.6);
		VERTEX = q + s * (UV.y - 0.5) * 2.0 * W;
		c = vec4(COLOR.rgb, 1.0) * COLOR.a * (1.0 - u) * step(0.22, hasard(g + 2.0)) * min(w * 5.5 / W, 1.0);
		bord = UV.y;
	}
}
void fragment() {
	float r = abs(bord - 0.5) * 2.0, f = 1.0 - r;
	ALBEDO = c.rgb * f * f * f * 0.9 + (c.rgb * 0.5 + vec3(c.a * 0.8)) * pow(f, 14.0) * 5.0;
}
