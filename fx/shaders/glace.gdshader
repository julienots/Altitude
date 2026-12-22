shader_type spatial;
// Cristaux de glace : l'arrière-plan réfracté s'assombrit dans l'épaisseur, givre à la base, fractures internes.
render_mode blend_mix, depth_draw_always, cull_back, skip_vertex_transform, shadows_disabled;
#include "commun.gdshaderinc"
uniform sampler2D ecran : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
varying vec3 lp;
varying flat float g;
void vertex() {
	float t = clock - MODEL_MATRIX[1].x, vie = MODEL_MATRIX[1].y;
	if (t < 0.0 || t >= vie) { VERTEX = vec3(0.0); }
	else {
		vec3 axe = MODEL_MATRIX[0].xyz;
		float H = length(axe), k = clamp(t / 0.16, 0.0, 1.0), pousse = 1.0 - pow(1.0 - k, 3.0), fin = 1.0 - smoothstep(vie - 0.5, vie, t);
		pousse *= 1.0 + 0.06 * sin(t * 40.0) * exp(-t * 14.0);
		vec3 y = axe / max(H, 0.001), x = normalize(cross(y, vec3(0.31, 0.1, 0.94))), z = cross(x, y);
		g = MODEL_MATRIX[2].x;
		float a = g * 6.28;
		mat3 m = mat3(x * cos(a) + z * sin(a), y, z * cos(a) - x * sin(a));
		float R = MODEL_MATRIX[1].z;
		lp = VERTEX * vec3(R, H, R) + g * 7.0;
		VERTEX = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + m * (VERTEX * vec3(R, H, R)) * vec3(1.0) * pousse * fin, 1.0)).xyz;
		NORMAL = mat3(VIEW_MATRIX) * normalize(m * (NORMAL / vec3(R, H, R)));
	}
}
void fragment() {
	float n = texture(bruit, lp.xy * 0.55 + lp.z * 0.3).b, m = texture(bruit, lp.zy * 0.9).r, fin = texture(bruit, lp.xy * 2.3 + lp.z).g;
	float nv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), fr = pow(1.0 - nv, 3.0), base = 1.0 - smoothstep(0.0, 0.42, UV.y + (m - 0.5) * 0.35);
	vec2 dec = NORMAL.xy * vec2(-1.0, 1.0) * 0.055 + (vec2(m, fin) - 0.5) * 0.02;
	vec3 fond = texture(ecran, SCREEN_UV + dec).rgb;
	float veine = (1.0 - smoothstep(0.0, 0.10, n)) * 0.55 + smoothstep(0.72, 1.0, fin) * 0.25;
	float opaque_ = clamp(base * 0.75 + veine + fr * 0.35 + 0.10, 0.0, 0.92);
	ALBEDO = mix(vec3(0.35, 0.62, 0.74), vec3(0.86, 0.94, 0.98), clamp(base + veine, 0.0, 1.0)) * opaque_;
	EMISSION = fond * mix(vec3(0.50, 0.80, 0.90), vec3(0.85, 0.96, 1.0), fr) * (1.0 - opaque_);
	ROUGHNESS = mix(0.06, 0.6, clamp(base + veine * 0.6, 0.0, 1.0));
	SPECULAR = 0.65;
	METALLIC = 0.0;
}
