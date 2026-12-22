shader_type spatial;
// Cheveux, sourcils et cils : découpe nette (alpha scissor + antialiasing), reflet anisotrope en deux bandes.
render_mode cull_disabled, depth_draw_opaque, diffuse_burley;
uniform sampler2D texture_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 teinte : source_color = vec3(1.0);
uniform float seuil = 0.38;
void fragment() {
	vec4 c = texture(texture_albedo, UV);
	// Compense la perte d'opacité des mipmaps pour que la chevelure ne s'amincisse pas au loin.
	vec2 t = UV * vec2(textureSize(texture_albedo, 0));
	float niveau = max(0.0, 0.5 * log2(max(dot(dFdx(t), dFdx(t)), dot(dFdy(t), dFdy(t)))));
	ALPHA = c.a * (1.0 + niveau * 0.28);
	ALPHA_SCISSOR_THRESHOLD = seuil;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = t;
	ALBEDO = c.rgb * teinte;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.5;
}
