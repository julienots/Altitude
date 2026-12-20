shader_type sky;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
void sky(){
 vec3 ray=EYEDIR;
 float h=max(0.,ray.y);
 vec3 light=normalize(vec3(.48,.21,-1.));
 float glow=max(0.,dot(ray,light));
 vec3 base=mix(vec3(.98,.78,.62),vec3(.16,.42,.69),1.-exp(-h*4.8));
 base+=vec3(.23,.17,.1)*pow(glow,12.);
 vec2 uv=ray.xz/(h+.025)*.052;
 float density=texture(pattern,uv).a*.74+texture(pattern,uv*3.1).b*.26;
 float cloud=smoothstep(.43,.75,density)*smoothstep(.025,.25,h);
 vec3 silver=mix(vec3(1.,.92,.82),vec3(.50,.57,.70),smoothstep(.57,.94,density));
 base=mix(base,silver,cloud*.88);
 COLOR=base+vec3(1.,.74,.39)*(pow(glow,260.)*.49+smoothstep(.99989,.99996,glow));
}
