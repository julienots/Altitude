shader_type spatial;
render_mode cull_disabled,unshaded;
uniform sampler2D bough : filter_linear_mipmap;
void fragment(){
 vec4 needles=texture(bough,UV);
 if (needles.a<.47) discard;
 ALBEDO=COLOR.rgb*needles.r;
}
