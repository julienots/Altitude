shader_type spatial;
render_mode cull_disabled;
uniform sampler2D asphalt:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
uniform sampler2D paving:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D stone:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D brick:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D signs:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D shade:filter_linear_mipmap,repeat_disable;
uniform sampler2D sky:filter_linear,repeat_enable;
uniform vec3 player;
uniform vec3 district;
uniform float time;
varying vec3 pos;
varying vec3 n;
varying vec3 local;
float noise21(vec2 q){
	vec3 p=fract(vec3(q.xyx)*vec3(.1031,.103,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float strip(float t,float edge){
	float w=max(.0004,fwidth(t)*.67);
	return 1.-smoothstep(edge-w,edge+w,abs(t));
}
void vertex(){
	if(abs(UV2.x-9.)<.1)VERTEX.x+=UV.y*.074*sin(TIME*1.72+VERTEX.y*1.18+MODEL_MATRIX[3].z);
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	pos=p-district;
	local=VERTEX;
	n=normalize(mat3(MODEL_MATRIX)*NORMAL);
}
vec3 sky_glass(vec3 direction,vec3 p){
	// Reflected skyline with a photographed sky above the roof line.
	vec2 ray=normalize(direction.xz+vec2(.0001));
	vec2 v=vec2(atan(ray.x,-ray.y)/6.283185+.528,.5-max(0.,direction.y)*.48);
	vec3 env=texture(sky,v).rgb;
	vec3 daylight=pow(max(env/(.55+env),vec3(.001)),vec3(.64));
	float az=v.x*29.+.009*(p.x+p.z);
	float tower=noise21(vec2(floor(az),.6));
	float line=tower*.61-.24-p.y*.008;
	float shade_tower=1.-smoothstep(line-.015,line+.005,direction.y);
	vec3 reflected=vec3(.093,.143,.186)+tower*.104;
	reflected*=.77+.22*step(.22,fract(direction.y*18.-p.y*.23));
	return mix(daylight*vec3(.71,.875,1.),reflected,shade_tower);
}
void fragment(){
	int kind=int(round(UV2.x));
	float style=round(UV2.y);
	vec3 col=COLOR.rgb;
	vec3 base=col;
	vec3 lit=vec3(0.);
	vec3 sun=texture(shade,pos.xz/416.+.5).rgb;
	vec3 dir=normalize(mat3(INV_VIEW_MATRIX)*(-VIEW));
	vec3 nor=normalize(n);
	vec3 reflected=reflect(dir,nor);
	float fres=pow(max(0.,1.-abs(dot(dir,nor))),3.);
	float gloss=.76;
	float alloy=0.;
	float ao=1.;
	float foggy=smoothstep(56.,210.,length(VERTEX));
	float in_shadow=sun.r*(1.-smoothstep(.2,23.,pos.y));
	if(kind==1 || kind==2 || kind==10){
		bool store=kind==2;
		vec2 f=fract(UV);
		vec2 cell=floor(UV);
		float hash=noise21(cell+style*7.61);
		bool grid=style==0. || style==3. || style==6. || store || kind==10;
		float sill=grid?.055:.19;
		float jamb=grid?.024:.159;
		if(style==5.&&!store){sill=.22;jamb=.08;}
		float frame=min((min(f.x,1.-f.x)-jamb)*.84,min(f.y,1.-f.y)-sill);
		float win=smoothstep(-.006,.005,frame);
		float trim=smoothstep(-.033,-.027,frame);
		vec2 facade=vec2(pos.x+pos.z,-pos.y);
		vec3 painted=col*(texture(stone,facade*.18).r*.86+.54);
		if((style==1.||style==4.)&&!store)painted=texture(brick,facade*.275).rgb*vec3(1.,.88,.8);
		painted*=.86+.12*f.y;
		painted*=1.-.38*strip(f.y-.95,.023);
		vec3 band=mix(painted,vec3(.105,.144,.158),trim);
		band=mix(band,col*.56,strip(frame+.021,.009));
		vec3 room=vec3(.06,.091,.106);
		vec2 inside=f+vec2(dot(dir,vec3(nor.z,0.,-nor.x)),dir.y)*.27;
		float pane=strip(f.x-.5,.009)*(store||!grid?1.:0.);
		float blind=step(.49,hash)*step(f.y,.4+hash*.5)*(.42+.24*step(.55,fract(f.y*23.)));
		vec3 glint=sky_glass(reflected+vec3(hash*.008),pos);
		float bright=step(store?.36:.86,hash);
		// Floor and ceiling bounce, recessed frames, blinds, interior lighting.
		float back=step(.08,inside.x)*step(inside.x,.92)*step(.18,inside.y)*step(inside.y,.86);
		vec3 amber=vec3(.91,.594,.254);
		room+=vec3(.043,.047,.049)*back+vec3(.20,.19,.175)*blind;
		room+=amber*bright*(.11+.18*back);
		float lamp=strip(inside.y-.75,.022)*strip(inside.x-.5,.269);
		lit+=amber*win*bright*(.055+.42*lamp);
		if(store){
			float shelf=step(.55,fract(inside.y*12.))*step(.2,fract(inside.x*6.))*step(inside.y,.49);
			room+=amber*.23*shelf*back;
			pane=max(pane,strip(f.y-.72,.008));
			lit+=vec3(.089,.071,.036)*back;
		}
		vec3 glass=mix(room,glint,clamp(.24+.08*hash+.52*fres+(grid?.12:.0),.0,.90));
		glass=mix(glass,vec3(.07,.085,.09),pane*(1.-foggy));
		base=mix(band,glass,win);
		lit+=glint*win*(.1+.065*fres);
		alloy=.27*win;
		gloss=mix(.78,.203+.071*hash,win);
		ao=.67+.33*smoothstep(0.,17.,pos.y);
		if(store)ao*=.7+.3*smoothstep(.03,1.,pos.y);
	}else if(kind==3){
		vec2 cell=vec2(mod(style,4.),floor(style/4.));
		base=texture(signs,(cell+clamp(vec2(UV.x,1.-UV.y),vec2(.009),vec2(.991)))/vec2(4.,8.)).rgb;
		lit+=base*.52;
		gloss=.43;
	}else if(kind==4 || kind==5 || kind==11){
		vec2 p=pos.xz;
		vec2 near=abs(mod(p+32.,64.)-32.);
		float d=min(near.x,near.y);
		float crossroad=max(near.x,near.y);
		vec2 bump=texture(grain,p*.216).rg*2.-1.;
		if(kind==4) {
			vec2 uv=p/5.37;
			vec3 grit=texture(asphalt,uv).rgb;
			float dirt=texture(stone,p*.043).r;
			float tires=strip(d-1.42,.235)+strip(d-3.,.235);
			base=grit*(.51+dirt*.274)*vec3(.66,.718,.784);
			base*=1.-tires*.13*smoothstep(7.,13.,crossroad);
			float center=strip(d-.108,.049)*smoothstep(10.,10.18,crossroad);
			float broken=strip(d-4.02,.067)*step(.5,fract(crossroad*.21))*smoothstep(10.,11.,crossroad);
			float zebra=strip(crossroad-8.28,1.04)*strip(fract(d*.98)-.49,.28);
			float boundary=strip(crossroad-10.13,.14)*strip(d,4.0);
			float paint=clamp(broken+zebra+boundary,0.,1.);
			float wear=1.0*smoothstep(.12,.48,grit.r+dirt*.28);
			base=mix(base,vec3(.965,.724,.293),center*wear);
			base=mix(base,vec3(.922,.925,.89),paint*wear);
			base*=1.-.48*smoothstep(5.48,6.45,d);
			float wet=smoothstep(.27,.73,dirt)*(.44+.37*smoothstep(3.88,5.99,d));
			gloss=.69-wet*.51+.1*bump.x;
			base+=sky_glass(reflected+vec3(bump.x,0.,bump.y)*.11,pos)*fres*wet*.3;
		}else if(kind==5){
			vec2 uv=p/3.64;
			base=texture(paving,uv).rgb*vec3(.84,.848,.866);
			float tile=strip(fract(p.x*.62)-.5,.007)+strip(fract(p.y*.62)-.5,.007);
			base*=1.-min(tile,1.)*.22;
			base=mix(base,vec3(.85,.55,.186),strip(crossroad-8.28,1.11)*strip(d-6.94,.229)*.8);
			gloss=.68+.14*bump.x;
		}else base=vec3(.28,.37,.163)*(.62+texture(stone,p*.22).g);
		ao=1.-.41*sun.g-.19*sun.b;
		vec3 gap=player-pos;
		ao*=1.-.72*exp(-dot(gap.xz,gap.xz)*3.95-max(0.,gap.y-1.04)*2.3);
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(bump.x,0.,bump.y)*.45);
	}else if(kind==6){
		lit=base*.51;
	}else if(kind==7){
		// Signals and the traffic controller share one clock in seconds.
		if(length(UV-.5)>.49)discard;
		float phase=mod(time+(abs(nor.x)>.5?14.:0.),28.);
		float signal=mod(style,3.);
		bool on=(signal==0.&&phase>=11.)||(signal==1.&&phase>=9.&&phase<11.)||(signal==2.&&phase<9.);
		lit=on?col*1.7:col*.018;
		base=on?col:col*.12;
	}else if(kind==8){
		vec2 plane=abs(nor.y)>.9?pos.xz:vec2(pos.x+pos.z,pos.z-pos.y);
		base*=.49+.74*texture(stone,plane*.213).r;
		if(pos.y>8.&&nor.y>.96){
			base*=.67+.12*noise21(floor(plane*.52));
			base*=1.-.32*max(strip(fract(plane.x*.52)-.5,.008),strip(fract(plane.y*.52)-.5,.008));
		}
	}else if(kind==9){
		vec2 b=(UV-.5)*2.;
		float edge=length(b)+.21*noise21(floor(UV*22.));
		if(edge>1.036 || (edge>.84 && noise21(floor(UV*33.))>.56))discard;
		base*=.85+.12*sin(local.x*7.+local.z*8.);
		lit+=base*.18;
	}else if(kind==12){
		float edge=length((UV-.5)*2.);
		if(edge>1.)discard;
		base=mix(vec3(.073,.073,.064),vec3(.186,.184,.176),edge);
	}
	float soft=(kind==4||kind==5)?.658:((kind==8||kind==11)?.72:.90);
	ALBEDO=base*ao*(1.-.48*in_shadow)*soft;
	SPECULAR=kind==4?.186:.29;
	ROUGHNESS=clamp(gloss,.085,1.);
	METALLIC=alloy;
	EMISSION=lit;
}
