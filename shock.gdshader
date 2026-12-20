shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
uniform float charge=1.;
void fragment(){
 float a=abs(dot(NORMAL,VIEW));
 ALBEDO=mix(vec3(.16,.42,1.),vec3(.76,.97,1.),pow(1.-a,6.));
 ALPHA=charge*(pow(1.-a,3.)+.055);
}
