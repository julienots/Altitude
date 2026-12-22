extends SceneTree
## Planches de contrôle : portraits et bandes d'images.
## tools/godot.sh --path . --script tools/characters/planche.gd -- sortie.png portrait look…
## tools/godot.sh --path . --script tools/characters/planche.gd -- sortie.png bande look n_images largeur action|loco:v|recul:v|cote:v|air:vy|vol:v:boost[:bank]|repos …
var monde: Node3D; var vue: SubViewport; var cam: Camera3D
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var a := OS.get_cmdline_user_args()
	vue = SubViewport.new(); vue.own_world_3d = true; vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vue.msaa_3d = Viewport.MSAA_4X
	root.add_child(vue)
	monde = Node3D.new(); vue.add_child(monde)
	var we := WorldEnvironment.new(); var e := Environment.new(); var sky := Sky.new(); var ps := ProceduralSkyMaterial.new()
	ps.sky_top_color = Color(0.32, 0.42, 0.58); ps.sky_horizon_color = Color(0.72, 0.74, 0.76); ps.ground_horizon_color = Color(0.5, 0.48, 0.46); ps.ground_bottom_color = Color(0.22, 0.21, 0.2)
	sky.sky_material = ps; e.sky = sky; e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.3, 0.32, 0.35); e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.ambient_light_energy = 0.8; e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.tonemap_exposure = 1.15; we.environment = e; monde.add_child(we)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-38, 145, 0); s.light_color = Color(1, 0.93, 0.84); s.light_energy = 2.2; s.shadow_enabled = true; s.directional_shadow_max_distance = 40.0; monde.add_child(s)
	var r := DirectionalLight3D.new(); r.rotation_degrees = Vector3(-20, -50, 0); r.light_color = Color(0.6, 0.75, 1); r.light_energy = 0.9; monde.add_child(r)
	var sol := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 30); sol.mesh = pm; var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.36, 0.36, 0.37); sm.roughness = 0.9; sol.material_override = sm; monde.add_child(sol)
	cam = Camera3D.new(); monde.add_child(cam); cam.current = true
	var im: Image
	if a[1] == "portrait": im = await portraits(a.slice(2))
	else: im = await bandes(a[2], int(a[3]), int(a[4]), a.slice(5))
	im.save_png(a[0]); print("planche ", a[0], " ", im.get_size()); quit()
func prend() -> Image:
	for i in 4: await process_frame
	return vue.get_texture().get_image()
func nouveau(l: String) -> Avatar:
	var suit := 1.0; var nom := l.get_slice("@", 0).get_slice("+", 0)   # look+teinte@action
	if nom == "noe": nom = "noctis"; suit = 0.0
	var av := Avatar.create(StringName(nom)); av.suit_progress = suit; monde.add_child(av); av.set_process(false)
	if l.contains("+"): av.teinte_armure(Avatar.TEINTES[StringName(l.get_slice("+", 1).get_slice("@", 0))])
	return av
func portraits(looks: PackedStringArray) -> Image:
	var out := Image.create(1000, 700 * looks.size(), false, Image.FORMAT_RGBA8); var y := 0
	for l in looks:
		var av := nouveau(l); av.rotation.y = PI
		for i in 40: av.avance(1.0 / 30.0, true)
		if l.contains("@"):
			av.play(StringName(l.get_slice("@", 1)))
			for i in 24: av.avance(1.0 / 60.0, true)
		var tete := av.anchor(&"head"); var face := av.anchor_transform(&"head").basis.z; face.y = 0; face = face.normalized()
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE; var ech := (tete.y + 0.15) / 1.82
		for v: Array in [[Vector3(0.25, 1.05, 3.6), Vector3(0, 0.95, 0), 32.0, 300, 0], [Vector3(-0.9, 1.15, -3.5), Vector3(0, 0.95, 0), 32.0, 300, 300], [tete + face * 0.75 + face.cross(Vector3.UP) * 0.25 + Vector3(0, 0.02, 0), tete + Vector3(0, -0.02, 0), 25.0, 400, 600]]:
			vue.size = Vector2i(v[3], 700); cam.fov = v[2]; cam.look_at_from_position(v[0] * (ech if v[2] > 30.0 else 1.0), v[1] * (ech if v[2] > 30.0 else 1.0))
			var im := await prend(); im.convert(Image.FORMAT_RGBA8); out.blit_rect(im, Rect2i(0, 0, v[3], 700), Vector2i(v[4], y))
		av.free(); y += 700
	return out
func bandes(l: String, n: int, w: int, acts: PackedStringArray) -> Image:
	var h := int(w * 1.3); var out := Image.create(n * w, h * acts.size(), false, Image.FORMAT_RGBA8); var y := 0
	vue.size = Vector2i(n * w, h); var pas := 1.9
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.keep_aspect = Camera3D.KEEP_HEIGHT; cam.size = pas * 1.3
	cam.look_at_from_position(Vector3((n - 1) * pas * 0.5, 1.6, 12.0), Vector3((n - 1) * pas * 0.5, 1.0, 0.0))
	for act in acts:
		var p := act.split(":"); var avs: Array[Avatar] = []; var duree := 1.0
		for i in n:
			var av := nouveau(l); av.position.x = i * pas; av.rotation.y = -PI * 0.5 - 0.35 if p[0] != "face" else PI; avs.append(av)
			var avant := av.global_basis * Vector3.FORWARD; var droite := av.global_basis * Vector3.RIGHT
			match p[0]:
				"loco": av.move_velocity = avant * float(p[1]); duree = 1.4 if float(p[1]) < 2.5 else 0.8
				"recul": av.move_velocity = -avant * float(p[1])
				"cote": av.move_velocity = droite * float(p[1])
				"diag": av.move_velocity = (droite - avant).normalized() * float(p[1])
				"air": av.mode = Avatar.Mode.AIR; av.move_velocity = Vector3(0, float(p[1]), 0)
				"vol": av.mode = Avatar.Mode.FLY; av.move_velocity = avant * float(p[1]); av.boost = float(p[2]); av.bank = float(p[3]) if p.size() > 3 else 0.0; duree = 2.0
			for k in 60: av.avance(1.0 / 60.0, true)
			if av.has_action(p[0]): duree = av.play(p[0]) + (0.25 if av._act_boucle == false else 0.0)
			if p.size() > 1 and p[0].begins_with("cast"): av.aim_weight = 1.0; av.aim_target = av.global_position + avant * 6 + Vector3(0, float(p[1]), 0)
			var t := duree * i / float(n - 1)
			while t > 0.0: av.avance(minf(t, 1.0 / 60.0), true); t -= 1.0 / 60.0
		var im := await prend(); im.convert(Image.FORMAT_RGBA8); out.blit_rect(im, Rect2i(0, 0, n * w, h), Vector2i(0, y)); y += h
		for av in avs: av.free()
	return out
