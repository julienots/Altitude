shader_type spatial;
// Plaques hexagonales et tentacules de fibres : maillage habillé par le même squelette, chaque sommet part du centre de sa pièce.
render_mode cull_disabled;
#include "nanofibre.gdshaderinc"
#include "commun.gdshaderinc"
varying vec4 info;        // bord, refroidissement, genre, longueur
void vertex() {
	vec3 repos = CUSTOM0.xyz, l = CUSTOM1.xyz;
	float genre = CUSTOM1.w, alea = COLOR.r, t = front - arrivee(repos);
	vec3 N = normalize(NORMAL), T = normalize(TANGENT - N * dot(N, TANGENT)), B = cross(N, T);
	if (genre < 0.5) {
		t += (alea - 0.5) * 0.07;
		float vie = smoothstep(-0.105, -0.05, t) * (1.0 - smoothstep(0.075, 0.14, t));
		if (vie <= 0.0) { VERTEX = vec3(0.0, 1.0, 0.0); }
		else {
			float pose = clamp((t + 0.075) / 0.085, 0.0, 1.0), k = 1.0 - pow(1.0 - pose, 2.4);
			float ang = (1.0 - k) * (1.7 + alea) - sin(pose * 9.4) * 0.16 * (1.0 - pose), az = COLOR.g * 6.28;
			vec3 axe = T * cos(az) + B * sin(az), n2 = N * cos(ang) + cross(axe, N) * sin(ang), b2 = cross(n2, axe);
			vec3 q = axe * l.x + b2 * l.y + n2 * l.z * 1.0;
			float haut = 0.052 * (1.0 - k) * (0.5 + alea) + 0.0045 - 0.012 * smoothstep(0.07, 0.14, t);
			VERTEX += N * haut + B * (1.0 - k) * 0.03 * (COLOR.g - 0.5) + q * vie;
			NORMAL = normalize(n2 + (axe * l.x + b2 * l.y) * COLOR.b * 34.0);
			info = vec4(COLOR.b, max(t - 0.004, 0.0), 0.0, 1.0 - k);
		}
	} else {
		float f = t + 0.20, crois = clamp(f / 0.20, 0.0, 1.0), rentre = 1.0 - smoothstep(-0.01, 0.045, t);
		float s = l.y, vit = smoothstep(0.0, 0.10, f) * rentre;
		vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz, cote = normalize(cross(T, cam - VERTEX));
		float onde_ = sin(s * 15.0 - clock * 15.0 + alea * 40.0);
		VERTEX += N * (0.010 + 0.016 * (0.5 + 0.5 * onde_) * (1.0 - crois * 0.6)) + B * 0.010 * sin(s * 11.0 + clock * 9.0 + alea * 20.0);
		float dist = length(cam - VERTEX);
		VERTEX += cote * l.x * max(0.0017 * (1.0 - 0.6 * s), dist * 0.0007) * vit;
		NORMAL = N;
		info = vec4(abs(l.x), 1.0 - smoothstep(0.0, 0.07, f), 1.0, s);
	}
}
void fragment() {
	if (info.z < 0.5) {
		float arete = smoothstep(0.35, 1.0, info.x), froid = exp(-info.y * 30.0);
		ALBEDO = mix(vec3(0.10, 0.108, 0.135), vec3(0.42, 0.45, 0.52), arete * 0.7);
		METALLIC = 0.88;
		ROUGHNESS = 0.27;
		EMISSION = vec3(0.42, 0.70, 1.0) * (arete * froid * 1.25 + info.w * arete * 0.35);
	} else {
		ALBEDO = vec3(0.06, 0.066, 0.08);
		METALLIC = 0.8;
		ROUGHNESS = 0.3;
		EMISSION = vec3(0.45, 0.72, 1.0) * info.y * 1.6;
	}
}
