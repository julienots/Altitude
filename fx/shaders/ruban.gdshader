shader_type spatial;
// Quatre filets de condensation (mains et pieds) dont les points passés sont envoyés en un seul tableau.
render_mode blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, specular_disabled;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform vec4 pts[128];      // position, densité ; 32 points par filet
uniform float largeur = 0.05;
varying vec3 v;
void vertex() {
	int i = int(UV.x + 0.5), f = i - i % 32, a = max(i - 1, f), b = min(i + 1, f + 31);
	vec3 p = (VIEW_MATRIX * vec4(pts[i].xyz, 1.0)).xyz, d = (VIEW_MATRIX * vec4(pts[b].xyz - pts[a].xyz, 0.0)).xyz;
	float age = float(i % 32) / 31.0;
	vec3 s = cross(d, p);
	s /= max(length(s), 1e-4);
	float w = largeur * (0.35 + 2.6 * age), pix = -p.z * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y), W = max(w, abs(pix) * 1.2);
	VERTEX = p + s * (UV.y - 0.5) * 2.0 * W;
	NORMAL = normalize(vec3(0.0, 0.4, 0.8));
	v = vec3(age, UV.y, pts[i].w * min(w / W, 1.0) * pow(1.0 - age, 1.3) * smoothstep(0.3, 1.5, -p.z));
}
void fragment() {
	float r = abs(v.y - 0.5) * 2.0, n = texture(bruit, vec2(v.x * 2.3 + v.z, v.y * 0.4)).r;
	ALBEDO = vec3(0.93);
	ROUGHNESS = 1.0;
	ALPHA = clamp((1.0 - r * r) * (0.25 + n) * v.z, 0.0, 0.7);
}
