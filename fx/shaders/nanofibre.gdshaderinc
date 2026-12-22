// Ordre d'arrivée des nanofibres : distance suivie le long du corps depuis le sternum, casque en dernier.
uniform vec3 os[9];          // sternum, cou, sommet, épaule, coude, poignet, hanche, genou, cheville (côté positif)
uniform float avant = 1.0;   // signe de l'avant en espace de repos (+1 : le visage regarde +Z)
uniform float front = 0.0;   // -0.1 .. 1.1
uniform sampler2D nano : filter_linear_mipmap, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
vec2 segment(vec3 p, vec3 a, vec3 b) {
	vec3 d = b - a;
	float h = clamp(dot(p - a, d) / max(dot(d, d), 1e-5), 0.0, 1.0);
	return vec2(length(p - a - d * h), h * length(d));
}
float arrivee(vec3 p0) {
	vec3 p = vec3(abs(p0.x), p0.y, p0.z);
	vec3 S = os[0];
	// torse : contournement du thorax, le dos est plus loin que la poitrine
	vec3 d = p - S;
	float dos = clamp(-(p.z - S.z) * avant, 0.0, 0.4), torse = length(vec3(d.x, d.y, 0.0)) + dos * 0.9;
	vec2 b1 = segment(p, os[3], os[4]), b2 = segment(p, os[4], os[5] + (os[5] - os[4]) * 0.8);
	float bras = distance(S, os[3]) + (b1.x < b2.x ? b1.y : distance(os[3], os[4]) + b2.y);
	vec2 j1 = segment(p, os[6], os[7]), j2 = segment(p, os[7], os[8] + vec3(0.0, -0.1, 0.06 * avant));
	float jambe = distance(S, os[6]) + (j1.x < j2.x ? j1.y : distance(os[6], os[7]) + j2.y);
	float axe = segment(vec3(p.x * 0.7, p.y, p.z), os[1], vec3(0.0, os[6].y + 0.05, os[6].z)).x;
	float ds = axe / 0.165, db = min(b1.x, b2.x) / 0.062, dj = min(j1.x, j2.x) / 0.10 + step(os[6].y + 0.12, p.y) * 4.0;
	vec3 w = exp(-vec3(ds, db, dj) * 4.0) + 1e-6;
	w /= w.x + w.y + w.z;
	float corps = torse / 1.10 * w.x + bras / 1.42 * w.y + jambe / 1.78 * w.z;
	// tête : nuque, crâne, front, puis le masque
	float h = os[2].y - os[1].y;
	vec2 q = vec2((p.z - os[1].z) * avant, p.y - mix(os[1].y, os[2].y, 0.48));
	float tour = atan(q.x + 0.015, q.y) / 3.14159 * 0.5 + 0.5;       // 0 sous la nuque, 0,5 au sommet, 1 au menton
	float tete = 0.73 + 0.23 * tour + 0.03 * (1.0 - smoothstep(0.0, 0.05, p.x)) * step(0.6, tour);
	return mix(corps, tete, smoothstep(os[1].y + h * 0.10, os[1].y + h * 0.26, p.y) * step(p.x, 0.17));
}
// Projection sans couture visible : face ou profil selon la normale de repos approchée.
vec4 motif(vec3 p, vec3 n, float e) {
	vec3 k = pow(abs(n), vec3(5.0));
	k /= k.x + k.y + k.z;
	vec4 a = texture(nano, p.xy * e), b = texture(nano, p.zy * e), c = texture(nano, p.xz * e);
	return k.z > k.x ? (k.z > k.y ? a : c) : (k.x > k.y ? b : c);
}
