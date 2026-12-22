extends Node3D
## Heure, météo, soleil, ciel, brouillard, ombres lointaines. Les valeurs sont interpolées entre des heures-clés.
const KEYS := [
	# heure, énergie soleil, couleur soleil, poids (jour, soir, nuit), force ciel, ambiant, brouillard couleur, densité, nuit
	[0.0, 0.10, Color("8fa8d8"), Vector3(0, 0, 1), 0.055, 1.0, Color("10182a"), 0.00055, 1.0],
	[5.4, 0.08, Color("8fa8d8"), Vector3(0, 0, 1), 0.09, 1.0, Color("1b2740"), 0.0009, 1.0],
	[6.3, 0.35, Color("ff9a5c"), Vector3(0, 0.6, 0.4), 0.42, 1.0, Color("80706f"), 0.0012, 0.55],
	[7.2, 1.7, Color("ffc48c"), Vector3(0.35, 0.65, 0), 0.72, 1.0, Color("b0a8a4"), 0.0010, 0.05],
	[9.0, 2.9, Color("ffe6c4"), Vector3(1, 0, 0), 0.95, 1.0, Color("a9bccd"), 0.00055, 0.0],
	[13.0, 3.3, Color("fff4e2"), Vector3(1, 0, 0), 1.0, 1.0, Color("a6bdd2"), 0.00042, 0.0],
	[16.8, 3.0, Color("ffe3b8"), Vector3(1, 0, 0), 0.95, 1.0, Color("b2bcc4"), 0.0005, 0.0],
	[18.4, 2.5, Color("ffbf7c"), Vector3(0.45, 0.55, 0), 0.72, 1.0, Color("b9aa9c"), 0.00048, 0.0],
	[19.5, 1.7, Color("ff8d48"), Vector3(0, 1, 0), 0.55, 1.0, Color("a8877a"), 0.00062, 0.30],
	[20.2, 0.45, Color("ff6a3c"), Vector3(0, 0.75, 0.25), 0.42, 1.0, Color("6c6070"), 0.0009, 0.85],
	[21.2, 0.08, Color("8fa8d8"), Vector3(0, 0, 1), 0.13, 1.0, Color("222c46"), 0.0007, 1.0],
	[24.0, 0.10, Color("8fa8d8"), Vector3(0, 0, 1), 0.055, 1.0, Color("10182a"), 0.00055, 1.0]]
var sun := DirectionalLight3D.new()
var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var shadow_view := SubViewport.new()
var shadow_mat := ShaderMaterial.new()
var materials: Array[ShaderMaterial] = []
var hour := 14.0
var wet := 0.0
var cover := 0.0        # part de ciel couvert
var night := 0.0
var clock := 0.0
var _applied := Vector3(-9, -9, -9)
var _shadow_dir := Vector3.ZERO
var _from := 0.0; var _to := 0.0; var _dur := 0.0; var _el := 0.0
var _wf := Vector2.ZERO; var _wt := Vector2.ZERO; var _wd := 0.0; var _we := 0.0
var rain: GPUParticles3D

func setup() -> void:
	var s := Sky.new()
	sky_mat.shader = preload("res://city/shaders/ciel.gdshader")
	for k in ["jour", "soir", "nuit", "couvert"]: sky_mat.set_shader_parameter("noct" if k == "nuit" else k, load("res://city/tex/ciel_%s.webp" % k))
	s.sky_material = sky_mat
	s.radiance_size = Sky.RADIANCE_SIZE_256
	s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.12
	env.fog_enabled = true
	env.fog_aerial_perspective = 0.0
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.12
	env.fog_height = 6.0
	env.fog_height_density = 0.004
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.15
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.22
	sun.directional_shadow_max_distance = 78.0
	sun.directional_shadow_fade_start = 0.75
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	sun.light_angular_distance = 0.0
	add_child(sun)
	shadow_view.size = Vector2i(1024, 1024)
	shadow_view.use_hdr_2d = true
	shadow_view.disable_3d = true
	shadow_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(shadow_view)
	var r := ColorRect.new(); r.size = Vector2(1024, 1024)
	shadow_mat.shader = preload("res://city/shaders/ombre.gdshader")
	shadow_mat.set_shader_parameter("monde", load("res://city/tex/monde.png"))
	r.material = shadow_mat; shadow_view.add_child(r)
	apply(true)

func sun_direction(h: float) -> Vector3:
	# vers le soleil : lever à l'est, midi au sud (mer), coucher à l'ouest
	var u := (h - 6.2) / 14.2
	if u < 0.0 or u > 1.0: return Vector3(-0.45, 0.62, 0.55).normalized()   # lune
	var el := deg_to_rad(maxf(2.2, sin(u * PI) * 52.0)); var az := lerpf(0.10, PI - 0.02, u)
	return Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))

func set_hour(h: float, dur: float) -> void:
	h = fposmod(h, 24.0)
	if dur <= 0.0: _dur = 0.0; hour = h; apply(true); return
	_from = hour; _to = h if h >= hour else h + 24.0; _dur = dur; _el = 0.0

func set_weather(w: StringName, dur: float) -> void:
	_wf = Vector2(cover, wet); _wt = {&"clair": Vector2(0, 0), &"couvert": Vector2(1, 0), &"pluie": Vector2(1, 1)}.get(w, Vector2.ZERO)
	_wd = maxf(dur, 0.001); _we = 0.0
	if dur <= 0.0: cover = _wt.x; wet = _wt.y; _wd = 0.0; apply(true)

func advance(dt: float) -> void:
	clock = fmod(clock + dt, 3600.0)
	if _dur > 0.0:
		_el += dt; var u := minf(_el / _dur, 1.0); hour = fposmod(lerpf(_from, _to, u * u * (3.0 - 2.0 * u)), 24.0)
		if u >= 1.0: _dur = 0.0
	if _wd > 0.0:
		_we += dt; var u := minf(_we / _wd, 1.0); cover = lerpf(_wf.x, _wt.x, u); wet = lerpf(_wf.y, _wt.y, u)
		if u >= 1.0: _wd = 0.0
	apply(false)
	for m in materials: if m.has_meta(&"temps"): m.set_shader_parameter(&"temps", clock)

func apply(force: bool) -> void:
	var st := Vector3(hour, cover, wet)
	if not force and st.distance_to(_applied) < 0.02: return
	_applied = st
	var i := 0
	while i < KEYS.size() - 2 and KEYS[i + 1][0] <= hour: i += 1
	var a: Array = KEYS[i]; var b: Array = KEYS[i + 1]; var u: float = clampf((hour - a[0]) / (b[0] - a[0]), 0, 1)
	var dir := sun_direction(hour); night = lerpf(a[8], b[8], u)
	var se := lerpf(a[1], b[1], u); var sc: Color = a[2].lerp(b[2], u); var wp: Vector3 = a[3].lerp(b[3], u); var sf := lerpf(a[4], b[4], u); var fc: Color = a[6].lerp(b[6], u)
	var day := clampf(1.0 - night, 0.0, 1.0)
	sun.look_at_from_position(dir * 100.0, Vector3.ZERO, Vector3.UP)
	sun.light_energy = se * lerpf(1.0, 0.10, cover); sun.light_color = sc.lerp(Color("cfd6de"), cover)
	sun.shadow_enabled = cover < 0.9
	var clear := 1.0 - cover
	fc = fc.lerp(Color(0.52, 0.56, 0.6) * (0.12 + 0.88 * day), cover * 0.85)
	sky_mat.set_shader_parameter("poids", Vector4(wp.x * clear, wp.y * clear, wp.z * clear, cover * (1.0 if night < 0.9 else 0.8)))
	sky_mat.set_shader_parameter("soleil", dir if night < 0.95 else Vector3(-1, 0.05, 0.1)); sky_mat.set_shader_parameter("soleil_teinte", Vector3(sc.r, sc.g, sc.b) * (se if night < 0.8 else 0.0))
	sky_mat.set_shader_parameter("brume", fc); sky_mat.set_shader_parameter("force", sf); sky_mat.set_shader_parameter("etoiles", smoothstep(0.85, 1.0, night) * 0.5)
	env.ambient_light_energy = lerpf(1.25, 1.9, night) * lerpf(1.0, 0.85, cover)
	env.fog_light_color = fc; env.fog_light_energy = 1.0; env.fog_density = lerpf(a[7], b[7], u) * (1.0 + cover * 0.9 + wet * 1.4)
	env.tonemap_exposure = lerpf(0.52, 1.35, night) * lerpf(1.0, 1.35, cover * (1.0 - night))
	var ji := fc.lerp(Color.WHITE, 0.5) * (0.1 + 0.9 * day) * lerpf(1.0, 0.7, cover)
	for m in materials:
		m.set_shader_parameter(&"nuit", night); m.set_shader_parameter(&"mouille", wet); m.set_shader_parameter(&"heure", hour)
		m.set_shader_parameter(&"rebond", sc); m.set_shader_parameter(&"rebond_force", se * 0.045 * clear * day)
		m.set_shader_parameter(&"jour_interieur", ji); m.set_shader_parameter(&"jour", day)
		m.set_shader_parameter(&"ciel_teinte", fc); m.set_shader_parameter(&"force", wet); m.set_shader_parameter(&"vent", 0.3 + cover * 0.35 + wet * 0.6)
	if dir.distance_to(_shadow_dir) > 0.012 or force:
		_shadow_dir = dir
		var hz := Vector2(dir.x, dir.z); shadow_mat.set_shader_parameter("vers_soleil", hz.normalized()); shadow_mat.set_shader_parameter("pente", dir.y / maxf(hz.length(), 0.02))
		shadow_view.render_target_update_mode = SubViewport.UPDATE_ONCE
