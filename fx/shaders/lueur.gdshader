shader_type spatial;
// Éclairs de contact et halos : décroissance optique, sans bord net.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;
#include "commun.gdshaderinc"
uniform float clock = 0.0;
varying flat vec4 c;
varying flat float g;
void vertex() {
	float t = clock - MODEL_MATRIX[1].x, u = t / max(MODEL_MATRIX[1].y, 0.001);
	if (u < 0.0 || u >= 1.0) { VERTEX = vec3(0.0); }
	else {
		vec3 q = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * t, 1.0)).xyz;
		float s = mix(MODEL_MATRIX[2].x, MODEL_MATRIX[2].y, sqrt(u));
		q.xy += (UV - 0.5) * s;
		VERTEX = q * (1.0 - min(0.4 * s / max(-q.z, 0.3), 0.35));
		c = vec4(COLOR.rgb * COLOR.a * pow(1.0 - u, 1.7), 1.0);
		g = INSTANCE_CUSTOM.x;
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q), a = atan(q.y, q.x);
	float aig = 0.72 + 0.28 * bruit1(a * 4.0 + 13.0, g) + 0.22 * bruit1(a * 11.0 + 40.0, g + 2.0);
	float f = max(0.0, 1.0 - r / clamp(aig, 0.35, 1.0));
	ALBEDO = c.rgb * (f * f * 0.6 + pow(f, 7.0) * 2.4) + vec3(1.0) * dot(c.rgb, vec3(0.3)) * pow(f, 16.0) * 2.0;
}
