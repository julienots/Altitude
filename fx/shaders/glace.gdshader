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
		// chaque cristal s'affine à sa façon et ploie un peu
		float h = clamp(VERTEX.y, 0.0, 1.0), affine = 1.0 - (0.45 + 0.30 * fract(g * 5.3)) * pow(h, 0.8 + fract(g * 9.1));
		VERTEX.xz *= affine * vec2(1.0, 0.72 + 0.5 * fract(g * 3.7));
		VERTEX.x += h * h * (fract(g * 7.7) - 0.5) * 0.9;
		lp = VERTEX * vec3(R, H, R) + g * 7.0;
		VERTEX = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + m * (VERTEX * vec3(R, H, R)) * vec3(1.0) * pousse * fin, 1.0)).xyz;
		NORMAL = mat3(VIEW_MATRIX) * normalize(m * (NORMAL / vec3(R, H, R)));
	}
}
void fragment() {
	vec3 N = normalize(NORMAL);
	float n = texture(bruit, lp.xy * vec2(0.9, 0.35) + lp.z * 0.3).b, m = texture(bruit, lp.zy * 0.9).r, fin = texture(bruit, lp.xy * 2.3 + lp.z).g, grain = texture(bruit, lp.xy * 5.0 + lp.zz).a;
	float nv = clamp(dot(N, VIEW), 0.0, 1.0), fr = pow(1.0 - nv, 2.4);
	float base = 1.0 - smoothstep(0.0, 0.38, UV.y + (m - 0.5) * 0.5);
	// deux lectures décalées du fond : la seconde face du prisme
	vec2 d1 = N.xy * vec2(-1.0, 1.0) * 0.10 + (vec2(m, fin) - 0.5) * 0.03, d2 = N.yx * 0.06 + (vec2(fin, n) - 0.5) * 0.04;
	vec3 fond = texture(ecran, clamp(SCREEN_UV + d1, 0.002, 0.998)).rgb * 0.62 + texture(ecran, clamp(SCREEN_UV - d2, 0.002, 0.998)).rgb * 0.38;
	float veine = (1.0 - smoothstep(0.0, 0.035, n)) * 0.55 + smoothstep(0.86, 1.0, fin) * 0.35 * m;
	float givre = clamp(base * (0.55 + 0.45 * grain) + veine, 0.0, 1.0);
	float epais = pow(nv, 0.8) * (0.65 + 0.5 * m);
	vec3 bleu = exp(-vec3(1.05, 0.44, 0.27) * epais);      // absorption de la glace : le rouge part en premier
	ALBEDO = mix(vec3(0.05, 0.13, 0.17), vec3(0.80, 0.90, 0.96), givre) * mix(0.45, 1.0, givre);
	EMISSION = (fond * bleu + vec3(0.02, 0.05, 0.07) * (1.0 - nv * 0.5)) * (1.0 - givre) * (1.0 - fr * 0.6);
	NORMAL = normalize(N + (vec3(m, fin, n) - 0.5) * 0.10);
	ROUGHNESS = mix(0.05, 0.62, givre);
	SPECULAR = 0.8;
	METALLIC = 0.0;
}
