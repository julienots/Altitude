shader_type spatial;
uniform sampler2D pattern : repeat_enable,filter_linear_mipmap;
uniform sampler2D relief : repeat_enable,filter_linear;
uniform sampler2D turf : source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D turf_n : repeat_enable,filter_linear_mipmap;
uniform sampler2D scree : source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D gravel : source_color,repeat_enable,filter_linear_mipmap;
varying vec3 pos;
varying vec3 up;
uniform vec3 hero;
uniform vec3 boot_l;
uniform vec3 boot_r;
float sole(vec3 boot) {
 vec3 v=pos-boot;
 return exp(-dot(v.xz,v.xz)*50.-max(0.,-v.y-.14)*12.);
}
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;up=NORMAL;}
void fragment(){
 vec2 uv=pos.xz;
 vec4 mask=texture(pattern,uv*.007);
 vec2 close_up=uv*.197;
 vec3 grass=texture(turf,close_up).rgb;
 vec3 pebbles=texture(gravel,uv*.226).rgb;
 vec3 breakup=texture(turf,vec2(uv.x+uv.y,uv.y-uv.x)*.011).rgb;
 // Stony cuts through the turf, with wider striations over the rock face.
 float footpath=abs(pos.z-148.-.98*sin(pos.x*.22)-.57*sin(pos.x*.43));
 float trail=(1.-smoothstep(.38,1.4,footpath))*(1.-smoothstep(27.,48.,abs(pos.x+376.)));
 float patch=mask.a+.33*(breakup.r-.38)+.31*trail;
 float dust=smoothstep(.53,.80,patch);
 vec3 meadow=mix(grass*vec3(.675,.853,.95),pebbles*vec3(.71,.705,.72),dust);
 meadow*=vec3(.71)+breakup*.73;
 meadow=mix(meadow,vec3(dot(meadow,vec3(.25,.58,.17))),.28);
 vec2 wall=vec2(uv.x+uv.y*.39,pos.y*.67+uv.y*.36);
 vec3 stone=texture(scree,wall*.081).rgb;
 vec3 cliff=stone*vec3(.9,1.03,1.08)*(.49+breakup.g);
 float slope=normalize(up).y+(stone.g-.32)*.37+(.55-mask.b)*.26;
 vec3 land=mix(cliff,meadow,smoothstep(.69,.94,slope));
 land=mix(land,vec3(.69,.71,.74)*(.7+stone.r),smoothstep(79.,108.,pos.y+mask.a*17.)*smoothstep(.60,.94,slope));
 land=mix(pebbles*vec3(1.,.92,.81),land,smoothstep(.6,3.,pos.y));
 float shadow=texture(relief,pos.xz/1792.+.502232).g;
 vec2 bump=texture(turf_n,close_up).rg*2.-1.;
 NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(bump.x,0.,-bump.y)*.65);
 float height=max(hero.y-pos.y-1.,0.);
 float contact=exp(-dot(uv-hero.xz,uv-hero.xz)*3.2-height*1.35);
 ALBEDO=land*(1.-.52*shadow)*(1.-.41*contact);
 if (distance(pos,hero)<3.) ALBEDO*=1.-.72*max(sole(boot_l),sole(boot_r));
 ROUGHNESS=.96;
 SPECULAR=.14;
}
