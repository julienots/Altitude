shader_type sky;
uniform sampler2D panorama : filter_linear, repeat_enable;
void sky(){
 vec3 ray=EYEDIR;
 // Rotate the photographed sky to the island's sun. Preserve a little of
 // the horizon colour below eye level for reflections in the armour.
 float h=max(.001,ray.y);
 float longitude=atan(ray.x,-ray.z)/TAU+.52842;
 float latitude=.5-atan(h*3.13,max(.0001,length(ray.xz)))/PI;
 vec3 light=texture(panorama,vec2(longitude,latitude)).rgb*1.35;
 vec3 sky=pow(light/(light+vec3(.69)),vec3(.62));
 sky*=vec3(1.,1.055,1.14);
 vec3 haze=vec3(.935,.804,.687);
 sky=mix(haze,sky,smoothstep(.002,.092,h));
 float glow=max(0.,dot(ray,normalize(vec3(.48,.33,-1.))));
 sky+=vec3(.47,.308,.162)*pow(glow,86.);
 sky+=vec3(1.,.87,.69)*smoothstep(.99991,.99999,glow);
 COLOR=mix(vec3(.185,.199,.185),sky,smoothstep(-.25,.0,ray.y));
}
