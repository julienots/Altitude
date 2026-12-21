shader_type spatial;
render_mode cull_disabled;
uniform sampler2D sky:filter_linear,repeat_enable;
uniform sampler2D shade:filter_linear_mipmap,repeat_disable;
uniform bool economy;
uniform vec3 district;
varying vec3 pos;
varying vec3 n;
varying vec4 paint;
varying vec3 local;
void vertex(){
	paint=INSTANCE_CUSTOM;
	local=VERTEX;
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-district;
	n=normalize(mat3(MODEL_MATRIX)*NORMAL);
}
void fragment(){
	int kind=int(round(UV2.x));
	vec3 base=COLOR.rgb;
	vec3 lit=vec3(0.);
	vec3 nor=normalize(n);
	vec3 dir=normalize(mat3(INV_VIEW_MATRIX)*(-VIEW));
	vec3 r=reflect(dir,nor);
	float shadow=texture(shade,pos.xz/416.+.5).r;
	float gloss=.65;
	float metal=0.;
	if(kind==1||kind==2||kind==3){
		float f=pow(clamp(1.-abs(dot(nor,dir)),0.,1.),2.);
		float a=atan(r.x,-r.z)/6.28318+.528;
		vec3 env=texture(sky,vec2(a,.5-max(0.,r.y)*.49)).rgb;
		env=pow(env/(env+.55),vec3(.62));
		// Dark building shapes crossed by moving highlights in the lacquer.
		float x=a*24.+(pos.x+pos.z)*.015;
		float tower=fract(floor(x)*.618)*.64;
		float ridge=smoothstep(tower-.16,tower-.10,r.y);
		vec3 wall=vec3(.082,.102,.127)+.19*step(.14,fract(x*9.))*step(.41,fract(r.y*18.));
		vec3 reflection=mix(wall,env,ridge);
		if(!economy){
			float strip=1.-smoothstep(.0,.034,abs(r.y-.068));
			reflection+=vec3(.95,.83,.68)*strip*.31;
		}
		if(kind==1){
			base=paint.rgb*(.81+.17*step(.678,local.y));
			lit=reflection*(.097+f*.45);
			gloss=.24;metal=.46;
		}else if(kind==2){
			base=vec3(.027,.053,.077);
			lit=reflection*vec3(.41,.5,.56)*(.52+f*.68);
			gloss=.126;metal=.37;
		}else{lit=reflection*.22;gloss=.18;metal=.76;}
	}else if(kind==4){
		lit=base*(paint.w>1.?.98:.31);
	}else if(kind==5){
		lit=base*.7;
	}else if(kind==6){
		vec2 uv=(UV-.5)*2.;
		float rad=length(uv);
		if(rad>1.)discard;
		float angle=atan(uv.x,uv.y)+fract(paint.w)*6.28318*UV2.y;
		float spoke=abs(cos(angle*2.5));
		base=vec3(.048,.051,.056);
		if(rad<.788){
			base=vec3(.094,.112,.129);
			if(spoke<.344||rad<.212||rad>.724)base=vec3(.67,.707,.726)*(.68+.32*spoke);
			metal=.74;gloss=.29;
		}
	}else if(kind==8){
		if(length((UV-.5)*2.)>1.07)discard;
		base=vec3(.071,.077,.081);
	}
	ALBEDO=base*(1.-shadow*.35);
	ROUGHNESS=gloss;
	METALLIC=metal;
	EMISSION=lit;
}
