shader_type spatial;
render_mode cull_disabled;
uniform float clock;
uniform float flare;
void vertex() {
	float tip=UV.y;
	VERTEX.x+=.014*sin(clock*7.0+UV.x*21.)*tip*tip;
	VERTEX.z+=.012*cos(clock*8.15+UV.x*19.)*tip*tip;
}
void fragment() {
	float h=UV.y;
	vec3 gold=mix(vec3(.78,.22,.025),vec3(1.,.74,.105),smoothstep(.01,.66,h));
	float face=.40+.60*abs(dot(NORMAL,normalize(vec3(.56,.78,.27))));
	ALBEDO=gold*face;
	ROUGHNESS=.23;
	METALLIC=.52;
	EMISSION=gold*(.27+.54*face*face+.25*flare)+vec3(.60,.54,.27)*smoothstep(.7,1.,h);
}
