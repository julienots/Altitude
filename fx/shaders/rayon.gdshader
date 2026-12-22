shader_type spatial;
// Jet de plasma : cœur saturé, disques de Mach, gaine turbulente qui s'effiloche et refroidit vers le bord.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;
#include "commun.gdshaderinc"
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform vec3 depart;
uniform vec3 arrivee;
uniform float rayon = 0.55;
uniform float force = 1.0;
uniform float graine = 0.0;
varying vec3 uvr;     // distance le long du jet, écart signé, longueur
varying float proche;
void vertex() {
	vec3 d = arrivee - depart;
	float L = max(length(d), 0.01), x = UV.x * UV.x;   // plus de segments près des mains
	vec3 dir = d / L, p = depart + d * x;
	float serre = mix(0.35, 1.0, smoothstep(0.0, 1.4, x * L));
	vec3 q = (VIEW_MATRIX * vec4(p, 1.0)).xyz, s = cross(mat3(VIEW_MATRIX) * dir, normalize(q));
	float l = length(s);
	s = l > 0.02 ? s / l : vec3(1.0, 0.0, 0.0);
	float pix = -q.z * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float bout = L * (1.0 - x);
	float w = max(rayon * serre, abs(pix) * 9.0) * (1.0 + 0.8 * exp(-bout * 6.0));   // le jet s'écrase sur l'obstacle
	VERTEX = q + s * (UV.y - 0.5) * 2.0 * w;
	uvr = vec3(x * L, (UV.y - 0.5) * 2.0, L);
	proche = smoothstep(0.15, 0.9, -q.z);
}
void fragment() {
	float x = uvr.x, r = abs(uvr.y), t = clock;
	vec2 g = vec2(graine, graine * 0.37);
	float n1 = texture(bruit, vec2(x * 0.16 - t * 5.2, uvr.y * 0.22) + g).r;
	float n2 = texture(bruit, vec2(x * 0.42 - t * 9.7, uvr.y * 0.5 + n1 * 0.35) + g.yx).g;
	float n3 = texture(bruit, vec2(x * 0.95 - t * 15.0, uvr.y * 0.9 + n2 * 0.2) + g).a;
	float rr = r * (1.0 + (n1 - 0.5) * 1.1 + (n2 - 0.5) * 0.45);
	float mach = 0.5 + 0.5 * cos(x * 7.5 - 1.2);
	mach = pow(mach, 3.0) * exp(-x * 0.22);
	float coeur = exp(-pow(rr / (0.17 + 0.07 * mach), 2.0));
	float gaine = exp(-pow(rr / 0.38, 2.0)) * (0.30 + 1.15 * n2 * n2);
	float meches = smoothstep(0.62, 0.98, n2) * exp(-pow(rr / 0.62, 2.0)) * (0.4 + n3);
	float voile = pow(max(1.0 - r, 0.0), 2.6) * 0.10;
	float tir = 0.92 + 0.08 * sin(t * 113.0) + 0.12 * (n1 - 0.5);
	float e = (coeur * (1.55 + mach * 0.8) + gaine * 0.62 + meches * 0.42 + voile) * tir * force;
	e *= smoothstep(1.0, 0.82, r);
	float bout = uvr.z - x;
	e *= smoothstep(-0.02, 0.16 + 0.18 * n2, bout) * (1.0 + 0.5 * exp(-bout * 4.0));
	ALBEDO = incandescence(e) * proche * smoothstep(0.0, 0.12, force);
}
