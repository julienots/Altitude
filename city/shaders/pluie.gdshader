shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Rideau de pluie : traits étirés le long de la chute, position calculée dans un cube qui suit la caméra.
uniform float temps = 0.0; uniform float force = 0.0; uniform float nuit = 0.0; uniform vec3 derive = vec3(0.6, 0.0, 0.3);
varying float a;
float h(float n) { return fract(sin(n * 91.345) * 47453.545); }
void vertex() {
	float i = float(INSTANCE_ID); vec3 b = vec3(h(i), h(i + 0.31), h(i + 0.77)) * vec3(26.0, 16.0, 26.0); float v = 11.0 + 4.0 * h(i + 0.5); vec3 c = CAMERA_POSITION_WORLD; b -= vec3(-derive.x, v, -derive.z) * temps; vec3 s = vec3(26.0, 16.0, 26.0); vec3 p = mod(b - c + s * 0.5, s) - s * 0.5 + c;
	vec3 d = normalize(vec3(derive.x, -v, derive.z)); vec3 r = normalize(cross(d, CAMERA_POSITION_WORLD - p));
	p += r * VERTEX.x * 0.011 + d * VERTEX.y * 0.55; a = step(h(i + 0.9), force) * smoothstep(13.0, 5.0, length(p - c)) * smoothstep(0.4, 1.5, length(p - c)); POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
}
void fragment() { ALBEDO = mix(vec3(0.62, 0.68, 0.74), vec3(0.20, 0.23, 0.28), nuit); ALPHA = a * 0.30 * (1.0 - abs(UV.x - 0.5) * 2.0); }
