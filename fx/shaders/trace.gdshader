shader_type spatial;
// Marques sur les surfaces : fissures en relief, brûlures, sillons fondus, givre qui pousse, gomme, impacts, verre étoilé.
render_mode blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;
#include "commun.gdshaderinc"
uniform sampler2D traces_a : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D traces_n : filter_linear_mipmap, repeat_disable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
varying vec2 st;
varying flat vec4 info;     // case, pousse, chaleur, opacité
varying flat vec2 bande;
varying vec4 teinte;
varying vec3 oeil;
varying vec3 monde;
void vertex() {
	float t = clock - MODEL_MATRIX[1].x, vie = INSTANCE_CUSTOM.y;
	if (t < 0.0 || t >= vie) { VERTEX = vec3(0.0); }
	else {
		vec3 x = MODEL_MATRIX[0].xyz, z = MODEL_MATRIX[2].xyz, n = normalize(cross(z, x));
		vec3 p = MODEL_MATRIX[3].xyz + (UV.x - 0.5) * x + (UV.y - 0.5) * z + n * 0.012;
		monde = p;
		vec3 q = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
		mat3 v = mat3(VIEW_MATRIX);
		TANGENT = v * normalize(x); BINORMAL = v * -normalize(z); NORMAL = v * n;
		oeil = vec3(dot(q, TANGENT), dot(q, BINORMAL), dot(q, NORMAL));
		VERTEX = q * 0.9965;   // rapproché le long du rayon : même pixel, jamais de scintillement avec le sol
		st = UV;
		float c = INSTANCE_CUSTOM.x;
		float h = MODEL_MATRIX[1].y;   // positif : refroidit ; négatif : chauffe jusqu'à |h| puis refroidit
		float ch = h < -0.021 ? pow(min(t / -h, 1.0), 1.6) * exp(-max(t + h, 0.0) * 0.8) : exp(-t / max(h, 0.02)) * step(0.021, h);
		info = vec4(c, INSTANCE_CUSTOM.z > 0.0 ? clamp(t / INSTANCE_CUSTOM.z, 0.0, 1.0) : 1.0, ch, MODEL_MATRIX[1].z * (1.0 - smoothstep(vie * 0.8, vie, t)));
		bande = vec2(INSTANCE_CUSTOM.w, 0.0);
		teinte = COLOR;
	}
}
void fragment() {
	vec2 org = vec2(mod(info.x, 4.0), floor(info.x / 4.0)), ech = vec2(0.25, 0.5), u = st;
	bool long_ = bande.x > 0.0;
	if (long_) u.x = fract(u.x * bande.x);
	float serpente = 0.5, coeur = 0.5;
	if (long_) {   // sillon fondu : le bruit du monde casse la répétition du motif
		vec2 m = vec2(monde.x + monde.z, monde.y + monde.z * 0.37);
		serpente = texture(bruit, m * 0.55).g;
		coeur = texture(bruit, m * 1.7 + 0.31).g;
		u.y += (serpente - 0.5) * 0.34;
		u.x = fract(u.x + serpente * 0.9);
	}
	vec3 o = normalize(oeil);
	float h = textureLod(traces_n, (clamp(u, 0.01, 0.99) + org) * ech, 1.0).b - 0.5;
	u += o.xy * vec2(1.0, -1.0) * h * 0.11;
	vec2 uv = (clamp(u, 0.006, 0.994) + org) * ech;
	// les dérivées viennent des UV continues : pas de couture aux répétitions
	vec2 dx = dFdx(st) * ech * (long_ ? vec2(bande.x, 1.0) : vec2(1.0)), dy = dFdy(st) * ech * (long_ ? vec2(bande.x, 1.0) : vec2(1.0));
	vec4 a = textureGrad(traces_a, uv, dx * 0.6, dy * 0.6);   // un peu plus net : une fissure doit se lire à quinze mètres
	vec3 n = textureGrad(traces_n, uv, dx, dy).xyz;
	float vis = 1.0, front = 0.0;
	if (info.y < 1.0) {
		float ordre = abs(info.x - 4.0) < 0.5 ? a.b : length(st - 0.5) * 1.9;
		vis = 1.0 - smoothstep(info.y * 1.12 - 0.10, info.y * 1.12, ordre);
		front = vis * (1.0 - smoothstep(0.0, 0.14, info.y * 1.12 - ordre));
	}
	if (long_) {
		float axe = abs(st.y - 0.5 + (serpente - 0.5) * 0.34) * 2.0;
		a.b = mix(a.b, smoothstep(0.62, 0.05, axe + (coeur - 0.5) * 0.7), 0.75);
		a.a *= smoothstep(1.0, 0.55, axe + (coeur - 0.5) * 0.5);
	}
	ALBEDO = a.r * teinte.rgb;
	ROUGHNESS = a.g;
	SPECULAR = 0.35;
	NORMAL_MAP = vec3(n.xy, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	float b = texture(bruit, monde.xz * 0.9 + monde.y * 0.7 + clock * 0.03).g;
	// en refroidissant, une croûte se forme : seules les veines restent rouges
	float braise = max(a.b * (0.55 + 0.9 * b) * mix(smoothstep(0.35, 0.85, b), 1.0, info.z) - (1.0 - info.z) * 0.22, 0.0);
	EMISSION = incandescence(braise * info.z * 1.55) * step(info.x, 3.5) + front * teinte.rgb * 0.10;
	ALPHA = clamp(a.a * info.w * vis * teinte.a, 0.0, 0.97);
}
