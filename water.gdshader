shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D pattern : repeat_enable,filter_linear_mipmap;
uniform vec3 shock;
uniform vec4 impact;
uniform vec3 hero;
uniform sampler2D relief : repeat_enable,filter_linear;
varying vec3 world;
void vertex(){ world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment(){
 vec2 uv=world.xz*.011;
 vec3 eye=normalize(CAMERA_POSITION_WORLD-world);
 vec4 d=texture(pattern,uv+TIME*.008);
 vec2 slope=d.rg+texture(pattern,uv*3.2-vec2(.01,.021)*TIME).gr-1.;
 float r=distance(world.xz,shock.xy);
 float ring=(1.-smoothstep(.0,1.3,abs(r-shock.z)))*step(.01,shock.z);
 float ripple=abs(distance(world.xz,impact.xy)-impact.z);
 ring+=impact.w*(1.-smoothstep(.0,1.8,ripple))*(.5+d.b);
 vec3 n=normalize(vec3(slope.x*.22,1.,slope.y*.22+ring*.18));
 vec3 ref=reflect(-eye,n);
 float fres=pow(1.-clamp(dot(n,eye),0.,1.),4.);
 float sun=max(0.,dot(ref,normalize(vec3(.48,.21,-1.))));
 vec3 deep=mix(vec3(.023,.16,.23),vec3(.075,.46,.49),texture(pattern,uv*.14).a);
 vec3 sea=mix(deep,vec3(.69,.78,.85),fres*.85);
 sea+=vec3(1.,.80,.48)*(pow(sun,350.)*.7+pow(sun,1800.)+pow(sun,16.)*.075);
 vec2 depth=texture(relief,(world.xz+(d.rg-.5)*2.)/1792.+.502232).rg;
 float shore=smoothstep(.285,.333,depth.r);
 sea=mix(sea,vec3(.082,.59,.63),shore*.61);
 sea+=smoothstep(.322,.336,depth.r+.009*(d.b-.5))*smoothstep(.29,.64,d.a)*.47;
 sea*=1.-.33*depth.g;
 float wake=distance(world.xz,hero.xz);
 sea*=1.-.55*exp(-wake*wake*.7-hero.y*.18);
 ALBEDO=sea+vec3(.68,.87,1.)*(ring+smoothstep(.65,.94,d.b)*exp(-abs(wake-2.)*.55-hero.y*.38));
}
