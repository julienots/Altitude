// Outils partagés par les effets.
float hasard(float n) { return fract(sin(n * 78.233) * 43758.5453); }
float bruit1(float x, float g) {
	float i = floor(x), f = fract(x);
	return mix(hasard(i + g * 17.31), hasard(i + 1.0 + g * 17.31), f * f * (3.0 - 2.0 * f)) * 2.0 - 1.0;
}
// Couleur d'un gaz ou d'une matière incandescente ; e = 0 froid, 1 orange vif, 2 et plus blanc chaud.
vec3 incandescence(float e) {
	return vec3(e * 2.6, pow(max(e - 0.035, 0.0), 1.38) * 1.18, pow(max(e - 0.32, 0.0), 1.75) * 0.52);
}
// Trajectoire balistique amortie avec trois rebonds, calculée sans état. repos reçoit la durée de mouvement.
vec3 trajet(vec3 p, vec3 v, float g, float k, float t, float sol, float e, out float repos) {
	k = max(k, 0.01);
	repos = t;
	if (g <= 0.001) return p + v * (1.0 - exp(-k * t)) / k - vec3(0.0, 0.5 * g * t * t, 0.0);
	float y = max(p.y, sol), vy = v.y, f = 1.0;
	vec2 h = vec2(0.0);
	repos = 0.0;
	for (int i = 0; i < 4; i++) {
		float th = (vy + sqrt(vy * vy + 2.0 * g * (y - sol))) / g;
		if (t < th) {
			h += v.xz * f * (1.0 - exp(-k * t)) / k;
			y += vy * t - 0.5 * g * t * t;
			repos += t;
			return vec3(p.x + h.x, y, p.z + h.y);
		}
		h += v.xz * f * (1.0 - exp(-k * th)) / k;
		vy = (g * th - vy) * e;
		y = sol;
		t -= th;
		repos += th;
		f *= exp(-k * th) * 0.55;
		if (vy < 0.25) break;
	}
	return vec3(p.x + h.x, sol, p.z + h.y);
}
