shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_front, fog_disabled;
uniform sampler2D pattern : repeat_enable, filter_linear_mipmap;
uniform float charge;
uniform float clock;
uniform float flash;
uniform float boost;
varying float height;
void vertex() {
	height = VERTEX.y+.5;
	float a = UV.x*6.2831853;
	float billow = sin(11.*a+clock*4.)*.081+sin(7.*a-clock*3.1)*.096;
	float lift = mix(height,1.-height,boost);
	VERTEX.xz *= .86+.31*lift+billow+flash*.25;
	VERTEX.y += billow*height*height*1.22;
}
void fragment() {
	float h=mix(height,1.-height,boost);
	vec2 uv=vec2(UV.x*2.,h*.46-clock*.49);
	vec4 turbulence=texture(pattern,uv*.5);
	float flow=texture(pattern,uv+vec2(.09*turbulence.a,.08*turbulence.b)).b;
	float flame=.59*flow+.41*turbulence.a;
	float rim=1.-abs(dot(NORMAL,VIEW));
	float tongue=smoothstep(.22,.62,flame+.27*rim-.5*max(h-.52,0.));
	float edge=smoothstep(.06,.48,flame+.21-.76*rim-.18*h);
	float body=smoothstep(.015,.23,h)*(1.-smoothstep(.61,.96,h));
	float density=body*edge*(.04+1.05*tongue*tongue);
	ALBEDO=mix(vec3(1.,.37,.012),vec3(1.,.97,.45),smoothstep(.48,.82,flame));
	ALPHA=charge*density*(.63+flash*.34);
}
