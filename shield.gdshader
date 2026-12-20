shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled;
uniform float charge;
uniform float clock;
void fragment() {
	vec2 p = UV * vec2(30., 8.66);
	vec2 spacing = vec2(1.,1.73205);
	vec2 a = mod(p,spacing)-spacing*.5;
	vec2 b = mod(p+spacing*.5,spacing)-spacing*.5;
	vec2 q = abs(dot(a,a)<dot(b,b) ? a : b);
	float edge = max(q.x,dot(q,vec2(.5,.866)));
	float grid = smoothstep(.44,.49,edge);
	float rim = pow(1.-abs(dot(NORMAL,VIEW)),2.25);
	float scan = max(0.,1.-abs(UV.y-fract(clock*.83)) * 14.);
	ALBEDO = mix(vec3(.015,.98,.44),vec3(.57,1.,.84),rim);
	ALPHA = charge * ((.12+rim)*grid+.68*rim+.23*scan*(grid+.13));
}
