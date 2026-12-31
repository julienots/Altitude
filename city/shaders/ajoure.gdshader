shader_type spatial;
render_mode cull_disabled;
// Ferronneries, stores, enseignes : planche ajourée ; k.w = 1 pour les enseignes lumineuses.
#include "ville.gdshaderinc"
uniform sampler2DArray planche : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D visible_l1 : filter_nearest, repeat_disable;
uniform bool masse = false;
instance uniform float fondu = 1.0;
varying flat vec4 k; varying vec3 w; varying vec3 wn; varying flat float vis;
void vertex() { k = floor(CUSTOM0 * 255.0 + 0.5); w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); vis = 1.0;
	if (masse) { vis = texelFetch(visible_l1, ivec2(UV2 + 0.5), 0).r; if (vis < 0.01) VERTEX = vec3(0.0, -400.0, 0.0); } }
void fragment() {
	float fd = masse ? vis : fondu; if (fd < 0.99) { float tr = trame(FRAGCOORD.xy); if (masse ? 1.0 - tr > fd : tr >= fd) discard; }
	vec2 uv = UV; if (k.x == 8.0 && dot(CAMERA_POSITION_WORLD - w, wn) < 0.0) uv.x = (2.0 * floor(uv.x * 4.0) + 1.0) * 0.25 - uv.x; // enseigne drapeau : lisible des deux côtés
	vec4 c = texture(planche, vec3(uv, k.x)); vec2 dx = dFdx(UV) * 1024.0, dy = dFdy(UV) * 1024.0; float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	// de près : découpe nette ; de loin : couverture moyenne tramée, sinon les ferronneries deviennent des bandes noires
	float seuil = k.w > 0.5 ? 0.42 : mix(0.42, 0.08 + 0.84 * trame(FRAGCOORD.xy + 17.0), smoothstep(0.6, 2.2, lod));
	if (c.a < seuil) discard;
	vec3 n = normalize(wn); if (!FRONT_FACING) n = -n; float dist = length(w - CAMERA_POSITION_WORLD); vec4 m = lire_monde(w + n * 1.5); float ciel = ciel_visible(m, w.y);
	vec3 col = k.w > 0.5 ? c.rgb : c.rgb * vers_lineaire(COLOR.rgb) * 1.15;
	ALBEDO = col; ROUGHNESS = 0.55; AO = mix(0.3, 1.0, ciel); AO_LIGHT_AFFECT = 0.0;
	EMISSION = col * lampes(w, n) + (k.w > 0.5 ? col * nuit * 1.6 : vec3(0.0)); NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); lit_loin = soleil_lointain(w, n, dist);
}
#include "lumiere.gdshaderinc"
