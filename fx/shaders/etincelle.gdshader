shader_type spatial;
// Étincelles et braises : filets étirés par leur vitesse, rebonds au sol, refroidissement du blanc au rouge sombre.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;
#include "commun.gdshaderinc"
uniform float clock = 0.0;
varying vec4 chaud;
varying vec2 st;
void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz, v = MODEL_MATRIX[0].xyz;
	float t = clock - MODEL_MATRIX[1].x, u = t / max(MODEL_MATRIX[1].y, 0.001);
	if (u < 0.0 || u >= 1.0) { VERTEX = vec3(0.0); }
	else {
		float r, k = MODEL_MATRIX[1].z, g = MODEL_MATRIX[2].z, sol = p.y + INSTANCE_CUSTOM.x, e = INSTANCE_CUSTOM.y, dt = min(MODEL_MATRIX[2].y, t);
		vec3 a = trajet(p, v, g, k, t, sol, e, r), b = trajet(p, v, g, k, t - dt, sol, e, r);
		float agite = INSTANCE_CUSTOM.z;
		vec3 d = agite * vec3(bruit1(t * 1.7, INSTANCE_CUSTOM.w), bruit1(t * 1.3, INSTANCE_CUSTOM.w + 3.0), bruit1(t * 1.5, INSTANCE_CUSTOM.w + 7.0)) * min(t, 1.0);
		vec3 va = (VIEW_MATRIX * vec4(a + d, 1.0)).xyz, vb = (VIEW_MATRIX * vec4(b + d, 1.0)).xyz;
		vec3 axe = va - vb;
		float l = length(axe);
		vec3 dir = l > 1e-4 ? axe / l : vec3(0.0, 1.0, 0.0);
		vec3 trav = cross(dir, normalize(va));
		float lt = length(trav);
		trav = lt > 0.05 ? trav / lt : vec3(1.0, 0.0, 0.0);
		float pix = -va.z * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
		float w = MODEL_MATRIX[2].x, large = max(w, abs(pix) * 1.1);
		vec3 q = mix(vb - dir * large, va + dir * large, UV.y) + trav * (UV.x - 0.5) * 2.0 * large;
		VERTEX = q;
		float scint = 0.75 + 0.25 * sin(t * 61.0 + INSTANCE_CUSTOM.w * 40.0);
		float chaleur = (1.0 - u) * (1.0 - u) * scint;
		vec3 c = COLOR.a > 0.5 ? incandescence(chaleur * 1.9) * COLOR.rgb : COLOR.rgb * chaleur * 2.0;
		chaud = vec4(c * min(w * 1.6 / large, 1.0) * smoothstep(0.1, 0.6, -va.z), 1.0);
		st = UV;
	}
}
void fragment() {
	float x = abs(st.x - 0.5) * 2.0;
	float f = (1.0 - x) * (1.0 - x) * smoothstep(0.0, 0.75, st.y) * (1.0 - smoothstep(0.85, 1.0, st.y));
	ALBEDO = chaud.rgb * f * 1.6;
	ALPHA = 1.0;
}
