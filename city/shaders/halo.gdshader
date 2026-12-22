shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Halos des lampadaires, feux tricolores : disques lumineux tournés vers la caméra. Personnalisé = (rayon, force de jour, force de nuit).
#include "ville.gdshaderinc"
varying flat vec4 c; varying flat vec3 col;
void vertex() {
	c = INSTANCE_CUSTOM; col = COLOR.rgb; vec3 o = MODEL_MATRIX[3].xyz; vec3 v = CAMERA_POSITION_WORLD - o; float d = length(v); float r = c.x * (1.0 + d * 0.004); 
	vec3 p = (VIEW_MATRIX * vec4(o + v / d * 0.25, 1.0)).xyz + vec3(VERTEX.xy * r, 0.0); float f = mix(c.y, c.z, nuit) * smoothstep(620.0, 260.0, d); if (f < 0.01) p = vec3(0, 0, 10.0);
	c.w = f; POSITION = PROJECTION_MATRIX * vec4(p, 1.0);
}
void fragment() { float d = length(UV - 0.5) * 2.0; float g = max(0.0, 1.0 - d); ALBEDO = col * col * c.w * (g * g * g * 0.55 + smoothstep(0.22, 0.10, d) * 2.2); }
