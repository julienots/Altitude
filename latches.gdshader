shader_type spatial;
render_mode cull_disabled;
uniform float clock;
uniform bool helmet;
uniform vec2 pivot;
uniform vec2 slope;
varying float dt;

void vertex(){
	dt=clock-UV2.x;
	float unfold=smoothstep(-0.122,0.038,dt);
	float seat=smoothstep(0.054,0.119,dt);
	float merge=smoothstep(0.132,0.26,dt);
	float extra=sin(3.141593*unfold);
	float fit=0.48+0.54*smoothstep(-0.111,-0.014,dt)+0.078*extra-0.053*seat-0.51*merge;
	if(helmet)fit+=.049*(1.-merge);
	vec2 origin=pivot+slope*VERTEX.y;
	float ang=UV2.y*(1.0-unfold)*(1.47-1.42*UV.x);
	float c=cos(ang),s=sin(ang);
	mat2 turn=mat2(vec2(c,-s),vec2(s,c));
	vec2 ratio=helmet ? vec2(1.,1.34) : vec2(1.);
	VERTEX.xz=origin+ratio*(turn*((VERTEX.xz-origin)/ratio))*fit;
	VERTEX.y+=(helmet ? -0.024 : 0.024)*(1.-unfold)+0.004*extra-0.005*seat;
	NORMAL.xz=turn*NORMAL.xz;
}
void fragment(){
	if(dt< -0.116 || dt>0.251)discard;
	float edge=min(min(UV.y,1.-UV.y),min(UV.x,1.-UV.x)*3.2);
	float bevel=1.-smoothstep(.025,.107,edge);
	float trim=1.-smoothstep(.0,.015,abs(UV.y-.82));
	float lock=1.-smoothstep(.0,.077,abs(dt-.048));
	vec3 steel=mix(vec3(.08,.106,.17),vec3(.265,.292,.37),UV.y*.74);
	ALBEDO=mix(steel,vec3(.57,.61,.697),.80*bevel);
	METALLIC=.82;
	ROUGHNESS=.35-.13*bevel;
	EMISSION=vec3(.19,.62,.94)*(trim*.50+bevel*.42)*lock;
}
