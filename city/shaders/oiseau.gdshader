shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Mouettes : vol circulaire autour du centre de l'instance, battements puis plané. Personnalisé = (rayon, vitesse, phase, amplitude).
uniform float temps = 0.0; uniform float jour = 1.0;
void vertex() {
	vec4 c = INSTANCE_CUSTOM; float a = temps * c.y / c.x + c.z; vec3 o = MODEL_MATRIX[3].xyz; float r = c.x * (1.0 + 0.25 * sin(temps * 0.07 + c.z * 3.0)); vec3 p = o + vec3(cos(a) * r, sin(temps * 0.21 + c.z * 5.0) * c.w, sin(a) * r * 0.8);
	vec3 f = normalize(vec3(-sin(a), 0.0, cos(a) * 0.8)); vec3 d = normalize(cross(f, vec3(0, 1, 0))); vec3 h = cross(d, f); float ro = 0.45; vec3 d2 = d * cos(ro) - h * sin(ro); vec3 h2 = h * cos(ro) + d * sin(ro);
	vec3 v = VERTEX * 1.15; float bat = smoothstep(-0.2, 0.5, sin(temps * 0.6 + c.z * 7.0)); v.y += abs(v.x) * abs(v.x) * 0.9 * sin(temps * 9.0 + c.z * 11.0) * bat + abs(v.x) * 0.12;
	if (jour < 0.05) p.y = -500.0;
	vec3 w = p + d2 * v.x + h2 * v.y - f * v.z; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * (h2 * sign(NORMAL.y + 0.001)));
}
void fragment() { ALBEDO = pow(COLOR.rgb, vec3(2.2)) * 1.3; ROUGHNESS = 0.9; EMISSION = ALBEDO * 0.10 * jour; }
