shader_type sky;
// Quatre ciels photographiés mélangés, tournés pour que leur soleil suive le nôtre ; disque solaire, lune et étoiles.
uniform sampler2D jour : filter_linear_mipmap, repeat_enable;
uniform sampler2D soir : filter_linear_mipmap, repeat_enable;
uniform sampler2D noct : filter_linear_mipmap, repeat_enable;
uniform sampler2D couvert : filter_linear_mipmap, repeat_enable;
uniform vec4 poids = vec4(1, 0, 0, 0);
uniform vec3 soleil = vec3(0, 1, 0);
uniform vec3 soleil_teinte = vec3(1.0);
uniform float derive = 0.0;
uniform float force = 1.0;
uniform float etoiles = 0.0;
uniform vec3 brume : source_color = vec3(0.6, 0.7, 0.8);
vec3 lire(sampler2D t, vec2 uv) { vec3 v = textureLod(t, uv, 0.0).rgb; v *= v; return v / max(vec3(1.0) - v, vec3(0.03)); }
float h1(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
void sky() {
	float az = atan(EYEDIR.x, -EYEDIR.z), as = atan(soleil.x, -soleil.z); vec2 uv = vec2((az - as) / TAU + 0.5, acos(clamp(EYEDIR.y, -1.0, 1.0)) / PI);
	// sous l'horizon, un miroir assombri évite une ceinture claire
	vec2 ud = vec2(uv.x + derive, uv.y); vec3 c = vec3(0.0);
	if (poids.x > 0.002) c += lire(jour, uv) * poids.x;
	if (poids.y > 0.002) c += lire(soir, uv) * poids.y;
	if (poids.z > 0.002) c += lire(noct, ud) * poids.z;
	if (poids.w > 0.002) c += lire(couvert, ud) * poids.w;
	float d = dot(EYEDIR, normalize(soleil)); float net = 1.0 - poids.w;
	if (!AT_CUBEMAP_PASS) c += soleil_teinte * net * (smoothstep(0.99992, 0.99997, d) * 60.0 + pow(max(d, 0.0), 900.0) * 1.6 + pow(max(d, 0.0), 60.0) * 0.12);
	if (etoiles > 0.01 && EYEDIR.y > 0.0) {
		vec3 q = EYEDIR * 220.0, i = floor(q); float e = h1(i); vec3 f = fract(q) - 0.5; float l = smoothstep(0.32, 0.0, length(f)) * step(0.9925, e) * (0.4 + 2.2 * h1(i + 7.0));
		c += l * etoiles * smoothstep(0.02, 0.35, EYEDIR.y) * vec3(0.8, 0.88, 1.0) * net;
		vec3 lune = normalize(vec3(-0.45, 0.62, 0.55)); float m = dot(EYEDIR, lune); c += etoiles * net * vec3(0.95, 0.96, 0.9) * (smoothstep(0.99965, 0.99975, m) * 3.0 + pow(max(m, 0.0), 700.0) * 0.25);
	}
	// l'horizon fond dans la même brume que la mer et les collines
	COLOR = mix(c * force, brume, smoothstep(0.085, -0.004, EYEDIR.y) * 0.92);
}
