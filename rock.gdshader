shader_type spatial;
uniform sampler2D pattern : repeat_enable,filter_linear_mipmap;
uniform sampler2D relief : repeat_enable,filter_linear;
varying vec3 pos;
varying vec3 up;
uniform vec3 hero;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;up=NORMAL;}
void fragment(){
 vec2 uv=pos.xz+pos.y*vec2(.57,.72);
 vec4 grain=texture(pattern,uv*.036)*.6+texture(pattern,vec2(pos.x+pos.z,pos.y)*vec2(.031,.125))*.4;
 vec4 detail=texture(pattern,uv*.27);
 float shadow=texture(relief,pos.xz/1792.+.502232).g;
 float k=texture(pattern,uv*.004).b;
 float slope=up.y+grain.a*.22;
 vec3 cliff=mix(vec3(.055,.078,.115),vec3(.51,.45,.36),grain.b*.6+k*.4);
 vec3 green=mix(vec3(.09,.17,.16),vec3(.52,.54,.27),k*.68+grain.b*.32);
 vec3 c=mix(cliff,green,smoothstep(.66,.93,slope));
 c=mix(c,vec3(.83,.82,.8),smoothstep(81.,115.,pos.y+grain.b*16.)*smoothstep(.68,.92,slope));
 c=mix(vec3(.69,.57,.41),c,smoothstep(.6,3.,pos.y));
 ALBEDO=c*(.30+grain.a*.97+detail.a*.30)*(1.-shadow*.58);
 NORMAL=normalize(NORMAL+vec3(grain.rg+detail.rg-1.,0.)*.29);
 float height=max(hero.y-pos.y-1.,0.);
 float contact=exp(-dot(pos.xz-hero.xz,pos.xz-hero.xz)*3.2-height*1.35);
 ALBEDO*=1.-.59*contact;
 ROUGHNESS=.86;
}
