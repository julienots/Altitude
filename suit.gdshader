shader_type spatial;
render_mode cull_disabled;
uniform vec3 origin;
uniform float radius;
uniform float polarity;
uniform bool clothing;
uniform vec4 tint:source_color;
uniform float metal;
uniform float rough;
varying vec3 world_p;
void vertex(){
 world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
 vec3 v=world_p-origin;
 float wave=sin(v.y*49.+v.x*21.)*sin(v.z*64.+v.y*23.);
 float edge=(length(v)+.018*wave-radius)*polarity;
 if(edge>0.)discard;
 float glow=exp(30.*edge);
 vec3 base=clothing ? pow(COLOR.rgb,vec3(.4545)) : tint.rgb;
 ALBEDO=mix(base,vec3(.4,.96,1.),glow);
 ROUGHNESS=rough;
 METALLIC=metal;
 EMISSION=vec3(.12,.77,1.)*glow*1.9+vec3(.93,1.,1.)*pow(glow,3.)*2.;
}
