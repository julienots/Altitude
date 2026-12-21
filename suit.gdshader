shader_type spatial;
render_mode cull_disabled;
// These values come from the bind pose, not the current distance to the chest.
// Material travels along a sleeve even when the arm is across the ribs.
uniform float clock;
uniform bool clothing;
uniform bool fabric;
uniform bool eye;
uniform bool colored;
uniform vec3 anchor;
uniform vec3 trail;
uniform vec4 tint:source_color;
uniform float metal;
uniform float rough;
varying vec3 rest_p;
varying float travel;
varying float region;

float schedule(vec3 p,float part) {
	float x=abs(p.x);
	float y=p.y;
	float z=p.z;
	float side=p.x>0.0 ? 0.036 : 0.0;
	if(part>3.5) return 0.49;
	if(part>2.5) {
		// The collar extends up the nape, the temples close over the brow,
		// then the two sides of the faceplate meet down the centre.
		float back=smoothstep(-0.09,0.154,z);
		float crown=clamp((y-1.66)*3.1,0.,1.);
		float visor=1.0-smoothstep(0.0,0.084,x);
		float mask=0.848+0.085*crown+0.209*back+0.081*visor*back+0.051*(1.-crown);
		return mix(0.51,mask,smoothstep(1.663,1.722,y));
	}
	if(part>1.5) return 0.607+0.429*(1.105-y)+0.029*abs(z)+side+0.035*smoothstep(0.02,0.15,z);
	if(part>0.5) return 0.442+0.59*max(0.,1.60-y)+0.17*(x-0.18)+side+0.055*(0.1-z);
	vec3 d=(p-vec3(0.,1.473,0.149))*vec3(1.,1.,0.89);
	return 0.232+length(d)*0.875;
}

void vertex(){
	region=UV2.y;
	rest_p=vec3(UV,UV2.x);
	travel=schedule(rest_p,region);
	if(fabric){
		float depth=clamp((1.56-rest_p.y)/1.53,0.,1.);
		float loose=smoothstep(1.56,1.64,rest_p.y);
		float feed=smoothstep(0.495,1.254,clock-0.071*depth-0.05*rest_p.x);
		float flutter=sin(feed*3.141593);
		// Draw the fabric out of the collar. The hem leaves last and the
		// fold accelerates downwards, following the animated cape bones.
		vec3 rolled=anchor+vec3(rest_p.x*0.25,0.,0.);
		vec3 open=mix(rolled,VERTEX,feed);
		open+=trail*(flutter*(0.147+0.299*depth)+0.024*flutter*sin(rest_p.x*39.+9.*depth));
		open.y+=flutter*depth*0.076;
		VERTEX=mix(open,VERTEX,loose);
	}
}

void fragment(){
	vec3 p=rest_p;
	float x=abs(p.x);
	vec2 grid=vec2((x+0.37*p.z)*26.,(p.y-x*0.31)*40.);
	float row=floor(grid.y);
	grid.x+=0.5*mod(row,2.0);
	vec2 cell=fract(grid);
	float stagger=fract(sin(dot(floor(grid),vec2(12.73,78.233)))*1531.2);
	float t=clock-travel;
	float lock=t+(stagger-0.5)*0.024+0.005*(cell.x+cell.y-1.);
	// Overlap both garments under the rolling edge. This prevents a slit
	// at the shoulder where the jacket and armor have different contours.
	if(fabric){
		if(clock<0.49)discard;
	} else if(clothing ? lock>0.046 : lock< -0.035)discard;
	vec3 base=tint.rgb*(colored ? COLOR.rgb : vec3(1.0));
	// Close the eyelids briefly when the visor approaches the face.
	if(clothing && region>2.5 && p.z>0.09){
		vec2 lid=vec2((x-0.0335)/0.0185,(p.y-1.822)/0.0092);
		float blink=smoothstep(.957,1.035,clock)*(1.-smoothstep(1.17,1.27,clock));
		float cover=smoothstep(0.,.11,lid.y+blink*1.78-.9+.34*lid.x*lid.x);
		float rim=1.-smoothstep(0.61,1.,length(lid));
		float lash=1.-smoothstep(0.,.25,abs(lid.y+.45-.34*lid.x*lid.x));
		base=mix(base,vec3(.371,.177,.109)*(1.-.82*lash),rim*cover*blink);
	}
	float seal=1.-smoothstep(0.016,0.115,abs(lock-0.015));
	float line=1.-smoothstep(0.,0.012,abs(lock-0.022));
	float edge=max(abs(cell.x-0.5),abs(cell.y-0.5));
	float gap=smoothstep(0.395,0.5,edge);
	float facets=clamp(stagger*0.43+0.32*cell.y+0.25*cell.x,0.,1.);
	if(fabric){seal=0.;line=0.;}
	vec3 plating=mix(vec3(0.032,0.042,0.08),vec3(0.34,0.4,0.5),facets);
	ALBEDO=mix(base,plating*(1.-0.8*gap),seal);
	ROUGHNESS=mix(rough,0.28,seal);
	METALLIC=mix(metal,0.8,seal);
	vec3 blue=vec3(0.15,0.64,0.98);
	EMISSION=blue*(line*(0.15+0.65*gap)+0.12*gap*seal);
	if(eye)EMISSION+=vec3(0.44,0.89,1.)*smoothstep(1.188,1.251,clock)*(1.-smoothstep(1.28,1.452,clock))*1.28;
}
