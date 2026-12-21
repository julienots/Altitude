shader_type spatial;
render_mode cull_disabled;
uniform vec3 district;
uniform sampler2D shade:filter_linear_mipmap,repeat_disable;
varying vec3 pos;
varying vec3 cloth;
mat2 turn(float a){
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}
void vertex(){
	vec4 k=INSTANCE_CUSTOM;
	float phase=k.x;
	float walk=k.y;
	float look=k.z;
	float seed=k.w;
	float side=sign(VERTEX.x);
	float y=VERTEX.y;
	float swing=sin(phase)*side*walk;
	float bend=.53*pow(max(0.,-side*cos(phase)),2.)*walk;
	float sway=.028*sin(phase)*walk;
	int region=int(round(UV2.x));
	vec3 p=VERTEX;
	vec3 c=COLOR.rgb;
	float u=fract(seed*47.);
	vec3 coat=vec3(.165,.23,.313);
	if(u>.14)coat=vec3(.54,.273,.127);
	if(u>.30)coat=vec3(.171,.338,.285);
	if(u>.43)coat=vec3(.542,.533,.46);
	if(u>.59)coat=vec3(.734,.491,.161);
	if(u>.69)coat=vec3(.22,.216,.247);
	if(u>.86)coat=vec3(.41,.116,.153);
	if(region==2){
		p.x-=side*.093*(1.-smoothstep(.05,1.,y));
		float v=1.-smoothstep(.443,.602,y);
		p.yz=vec2(.52,-.02)+turn(bend*v)*(p.yz-vec2(.52,-.02));
		p.yz=vec2(1.015,0.)+turn((-.383*swing-.43*bend)*(1.-smoothstep(.914,1.05,y)))*(p.yz-vec2(1.015,0.));
		p.y-=.059*abs(swing)*v;
		if(y>.18)c*=.46+fract(seed*11.3)*.65;
	}else if(region==1){
		float arm=.32*swing-.064;
		float flex=(.26-.16*swing)*(1.-smoothstep(1.16,1.31,y));
		p.yz=vec2(1.25,-.04)+turn(-flex)*(p.yz-vec2(1.25,-.04));
		p.yz=vec2(1.555,0.)+turn(arm)*(p.yz-vec2(1.555,0.));
		if(y<.982)c*=.47+.48*fract(seed*71.);
		else c=coat*(.53+c.r);
	}else if(region==3){
		p.xz=turn(look)*p.xz;
		float hair=step(.24,c.r);
		float cut=fract(seed*39.);
		p.y+=smoothstep(1.86,1.975,y)*(.074*cut-.027);
		p.x*=.93+.18*cut;
		if(hair<.5 && cut>.71)c=mix(c,vec3(.39,.283,.162),.64);
		c=mix(c*(.8+1.94*fract(seed*83.)),c*(.47+.48*fract(seed*71.)),hair);
	}else if(c.r>c.g*1.36)c=coat*(.53+c.r);
	else if(y>1.05)c*=.37+.43*fract(seed*38.);
	if(region!=2){
		p.xz=turn(-.104*sin(phase)*walk)*p.xz;
		p.z+=.049*walk*max(0.,y-1.);
	}
	p.x+=sway*smoothstep(0.,1.,y);
	p.y-=.031*walk*(sin(phase)*sin(phase))*smoothstep(.16,1.02,y);
	p.y+=.004*cos(phase*2.)*smoothstep(1.,1.62,y);
	VERTEX=p;
	cloth=c;
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-district;
}
void fragment(){
	float shadow=texture(shade,pos.xz/416.+.5).r;
	ALBEDO=cloth*(1.-.33*shadow);
	ROUGHNESS=.79;
}
