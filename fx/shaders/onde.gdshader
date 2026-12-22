shader_type spatial;
// Front de pression : une coquille mince dont l'indice courbe l'arrière-plan, épaissie au limbe, voilée de condensation.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D ecran : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float force = 1.0;
uniform float vapeur = 0.5;
uniform vec3 clarte = vec3(0.8);
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	vec3 n = normalize(NORMAL);
	float f = abs(dot(n, VIEW)), limbe = pow(1.0 - f, 1.9);
	float grain = texture(bruit, lp.xz * 0.7 + lp.y * 0.4).r + 0.5 * texture(bruit, lp.zy * 2.1 + lp.x).g;
	float coup = limbe * smoothstep(0.0, 0.30, f);
	vec2 dec = n.xy * vec2(1.0, -1.0) * coup * force * 0.085 * (0.7 + 0.5 * grain);
	vec3 fond = texture(ecran, SCREEN_UV - dec).rgb;
	float v = clamp(coup * vapeur * smoothstep(0.1, 1.5, grain) * force, 0.0, 0.75);
	// la buée n'éclaire pas : elle renvoie la clarté ambiante, donc presque rien la nuit
	float jour = clamp(dot(textureLod(ecran, SCREEN_UV, 5.0).rgb, vec3(0.45)), 0.01, 1.0);
	ALBEDO = mix(fond * (1.0 + coup * force * 0.12), clarte * jour, v);
	ALPHA = clamp(coup * 3.0 * force, 0.0, 1.0);
}
