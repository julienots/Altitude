shader_type spatial;
uniform sampler2D pattern : repeat_enable,filter_linear_mipmap;
uniform sampler2D relief : repeat_enable,filter_linear;
varying vec3 pos;
varying vec3 up;
uniform vec3 hero;
uniform vec3 boot_l;
uniform vec3 boot_r;
float sole(vec3 boot) {
 vec3 v=pos-boot;
 return exp(-dot(v.xz,v.xz)*47.-max(0.,-v.y-.14)*10.);
}
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;up=NORMAL;}
void fragment(){
 vec2 uv=pos.xz+pos.y*vec2(.57,.72);
 vec4 grain=texture(pattern,uv*.036)*.6+texture(pattern,vec2(pos.x+pos.z,pos.y)*vec2(.031,.125))*.4;
 vec4 detail=texture(pattern,uv*.27);
 float shadow=texture(relief,pos.xz/1792.+.502232).g;
 float k=texture(pattern,uv*.004).b;
 float slope=up.y+grain.a*.22;
 vec3 cliff=mix(vec3(.054,.074,.104),vec3(.38,.34,.31),grain.b*.6+k*.4);
 vec3 green=mix(vec3(.025,.083,.086),vec3(.25,.36,.15),k*.68+grain.b*.32);
 vec3 c=mix(cliff,green,smoothstep(.66,.93,slope));
 c=mix(c,vec3(.64,.66,.68),smoothstep(81.,115.,pos.y+grain.b*16.)*smoothstep(.68,.92,slope));
 c=mix(vec3(.53,.44,.32),c,smoothstep(.6,3.,pos.y));
 ALBEDO=c*(.23+grain.a*.85+detail.a*.34)*(1.-shadow*.65);
 NORMAL=normalize(NORMAL+vec3(grain.rg+detail.rg-1.,0.)*.29);
 float height=max(hero.y-pos.y-1.,0.);
 float contact=exp(-dot(pos.xz-hero.xz,pos.xz-hero.xz)*3.2-height*1.35);
 ALBEDO*=1.-.39*contact;
 if (distance(pos,hero)<3.) ALBEDO*=1.-.63*max(sole(boot_l),sole(boot_r));
 ROUGHNESS=.86;
}
