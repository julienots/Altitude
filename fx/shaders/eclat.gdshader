shader_type spatial;
// Gravats, tessons, feuilles : vrais petits maillages, vol balistique, rebonds puis repos au sol.
render_mode cull_disabled, skip_vertex_transform, shadows_disabled;
#include "commun.gdshaderinc"
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform float rugosite = 0.92;
uniform float metal = 0.0;
uniform float reflet = 0.4;
uniform float planant = 0.0;
varying vec3 lp;
varying vec4 teinte;
void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz, v = MODEL_MATRIX[0].xyz;
	float t = clock - MODEL_MATRIX[1].x, vie = MODEL_MATRIX[1].y;
	if (t < 0.0 || t >= vie) { VERTEX = vec3(0.0); }
	else {
		float s = MODEL_MATRIX[2].x * smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(vie * 0.86, vie, t)), r, g = INSTANCE_CUSTOM.w;
		vec3 q = trajet(p, v, MODEL_MATRIX[2].z, MODEL_MATRIX[1].z, t, p.y + INSTANCE_CUSTOM.x + s * 0.3, INSTANCE_CUSTOM.y, r);
		float pose = step(r + 0.001, t);
		if (planant > 0.0) {
			float bal = (1.0 - pose) * min(t, 1.0);
			q += bal * planant * vec3(sin(t * 2.3 + g * 40.0), 0.25 * sin(t * 4.6 + g * 11.0), cos(t * 1.9 + g * 23.0));
		}
		vec3 axe = normalize(vec3(hasard(g + 1.0), hasard(g + 2.0), hasard(g + 3.0)) - 0.5 + vec3(0.001));
		float a = INSTANCE_CUSTOM.z * r + g * 6.28, c = cos(a), d = sin(a);
		mat3 m = mat3(axe * axe.x * (1.0 - c) + vec3(c, axe.z * d, -axe.y * d), axe * axe.y * (1.0 - c) + vec3(-axe.z * d, c, axe.x * d), axe * axe.z * (1.0 - c) + vec3(axe.y * d, -axe.x * d, c));
		vec3 etire = vec3(1.0, 0.65 + 0.6 * hasard(g + 5.0), 0.7 + 0.7 * hasard(g + 6.0));
		if (planant > 0.0 || reflet > 0.45) { etire = vec3(1.0); if (pose > 0.5) m = mat3(vec3(c, 0.0, -d), vec3(0.0, 1.0, 0.0), vec3(d, 0.0, c)); }
		lp = VERTEX * MODEL_MATRIX[2].x * 6.0 + g;
		VERTEX = (VIEW_MATRIX * vec4(q + m * (VERTEX * etire) * s, 1.0)).xyz;
		NORMAL = mat3(VIEW_MATRIX) * (m * NORMAL);
		teinte = COLOR;
	}
}
void fragment() {
	float n = texture(bruit, lp.xy + lp.z * 0.7).a * 0.6 + texture(bruit, lp.zy * 0.4).r * 0.7;
	ALBEDO = teinte.rgb * (0.45 + 0.75 * n);
	ROUGHNESS = rugosite;
	METALLIC = metal;
	SPECULAR = reflet;
	EMISSION = incandescence(teinte.a) * n;
}
