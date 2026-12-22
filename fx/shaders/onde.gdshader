shader_type spatial;
// Front de pression : une coquille mince dont l'indice courbe l'arrière-plan, épaissie au limbe, voilée de condensation.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D ecran : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float force = 1.0;
uniform float vapeur = 0.5;
uniform vec3 clarte = vec3(0.8);
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	vec3 n = normalize(NORMAL);
	float f = abs(dot(n, VIEW)), limbe = pow(1.0 - f, 2.6);
	float grain = texture(bruit, lp.xz * 0.7 + lp.y * 0.4).r + 0.5 * texture(bruit, lp.zy * 2.1 + lp.x).g;
	float coup = limbe * smoothstep(0.0, 0.10, f);
	vec2 dec = n.xy * vec2(1.0, -1.0) * coup * force * 0.085 * (0.7 + 0.5 * grain);
	vec3 fond = texture(ecran, SCREEN_UV - dec).rgb;
	float v = clamp(coup * vapeur * smoothstep(0.35, 1.0, grain) * force, 0.0, 0.75);
	ALBEDO = mix(fond * (1.0 + coup * force * 0.22), clarte, v);
	ALPHA = clamp(coup * 5.0 * force, 0.0, 1.0);
}
