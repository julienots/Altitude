extends Node3D
## Banc visuel : tools/godot.sh --path . --fixed-fps 30 --resolution 640x360 --script tests/run.gd -- res://tests/fx_banc.gd dossier effet[,effet…] [nuit]
## Chaque effet produit une bande d'images (6 instants) de près puis de loin.
const AvatarEssai := preload("res://tools/fx/avatar_essai.gd")
var fx: FX
var av: Avatar
var cam: Camera3D
var corps: CharacterBody3D
var pouvoirs: Powers
var transfo: Transformation
var dossier := ""
var nuit := false
var mannequins: Array = []

class Mannequin extends CharacterBody3D:
	var recu: Array[Hit] = []
	func _init(c: Color) -> void:
		add_to_group(&"combatants")
		collision_layer = 1 << 3
		collision_mask = 1
		var s := CollisionShape3D.new()
		var k := CapsuleShape3D.new()
		k.radius = 0.32; k.height = 1.8
		s.shape = k; s.position.y = 0.9
		add_child(s)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c; mat.roughness = 0.75
		for d in [[Vector3(0, 1.62, 0), 0.13, 0.30], [Vector3(0, 1.17, 0), 0.20, 0.66], [Vector3(-0.27, 1.1, 0), 0.06, 0.62], [Vector3(0.27, 1.1, 0), 0.06, 0.62], [Vector3(-0.11, 0.42, 0), 0.085, 0.86], [Vector3(0.11, 0.42, 0), 0.085, 0.86]]:
			var m := MeshInstance3D.new()
			var q := CapsuleMesh.new()
			q.radius = d[1]; q.height = d[2]
			m.mesh = q; m.position = d[0]; m.material_override = mat
			add_child(m)
	func take_hit(h: Hit) -> void:
		recu.append(h)
		velocity += h.direction * h.force
	func _physics_process(dt: float) -> void:
		velocity.y -= 20.0 * dt
		velocity.x = move_toward(velocity.x, 0, 12 * dt); velocity.z = move_toward(velocity.z, 0, 12 * dt)
		move_and_slide()

class Voiture extends RigidBody3D:
	var recu: Array[Hit] = []
	var tenue := false
	func _init(c: Color) -> void:
		add_to_group(&"breakables")
		collision_layer = 1 << 5
		collision_mask = 1 | 2
		mass = 1200.0
		freeze = true
		freeze_mode = FREEZE_MODE_STATIC
		var s := CollisionShape3D.new()
		var b := BoxShape3D.new(); b.size = Vector3(1.8, 1.3, 4.3)
		s.shape = b; s.position.y = 0.7
		add_child(s)
		var p := StandardMaterial3D.new(); p.albedo_color = c; p.metallic = 0.6; p.roughness = 0.25; p.clearcoat_enabled = true
		var v := StandardMaterial3D.new(); v.albedo_color = Color(0.03, 0.035, 0.04); v.metallic = 0.3; v.roughness = 0.05
		var g := StandardMaterial3D.new(); g.albedo_color = Color(0.02, 0.02, 0.02); g.roughness = 0.9
		_boite(Vector3(1.8, 0.62, 4.3), Vector3(0, 0.62, 0), p); _boite(Vector3(1.6, 0.52, 2.2), Vector3(0, 1.18, 0.15), v); _boite(Vector3(1.5, 0.06, 1.7), Vector3(0, 1.46, 0.15), p)
		for x in [-0.8, 0.8]:
			for z in [-1.35, 1.35]:
				var m := MeshInstance3D.new(); var y := CylinderMesh.new(); y.top_radius = 0.34; y.bottom_radius = 0.34; y.height = 0.22
				m.mesh = y; m.rotation.z = PI / 2; m.position = Vector3(x, 0.34, z); m.material_override = g; add_child(m)
	func _boite(t: Vector3, o: Vector3, mat: Material) -> void:
		var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = t; m.mesh = b; m.position = o; m.material_override = mat; add_child(m)
	func grab(on: bool) -> void:
		tenue = on; freeze = false; gravity_scale = 0.0 if on else 1.0
	func take_hit(h: Hit) -> void: recu.append(h)

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	dossier = a[1] if a.size() > 1 else "/tmp"
	nuit = "nuit" in a
	batir()
	await get_tree().process_frame
	cam.global_position = Vector3(0, 2, 6)
	await fx.warm_up()
	for e in (a[2] if a.size() > 2 else "transfo").split(","): await call("essai_" + e)
	get_tree().quit()

func batir() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var ciel := Sky.new(); var pm := ProceduralSkyMaterial.new()
	if nuit:
		pm.sky_top_color = Color(0.006, 0.010, 0.022); pm.sky_horizon_color = Color(0.03, 0.035, 0.06); pm.ground_horizon_color = Color(0.03, 0.03, 0.04); pm.ground_bottom_color = Color(0.01, 0.01, 0.012); pm.sun_angle_max = 1
	else:
		pm.sky_top_color = Color(0.16, 0.30, 0.55); pm.sky_horizon_color = Color(0.60, 0.68, 0.76); pm.ground_horizon_color = Color(0.45, 0.45, 0.45); pm.ground_bottom_color = Color(0.2, 0.2, 0.2)
	ciel.sky_material = pm
	ciel.radiance_size = Sky.RADIANCE_SIZE_64
	ciel.process_mode = Sky.PROCESS_MODE_QUALITY
	e.sky = ciel
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.15
	e.glow_enabled = true
	e.glow_intensity = 0.6; e.glow_bloom = 0.04; e.glow_hdr_threshold = 1.0
	env.environment = e
	add_child(env)
	var s := DirectionalLight3D.new()
	s.rotation = Vector3(-0.75, 0.9, 0)
	s.light_energy = 0.06 if nuit else 1.5
	s.light_color = Color(0.6, 0.7, 1.0) if nuit else Color(1.0, 0.94, 0.85)
	s.shadow_enabled = true
	s.directional_shadow_max_distance = 30.0
	s.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	get_tree().physics_interpolation = false
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	add_child(s)
	if nuit:
		for x in [-9.0, 9.0]:
			var l := OmniLight3D.new(); l.position = Vector3(x, 6.5, -7); l.light_color = Color(1.0, 0.72, 0.42); l.light_energy = 5.0; l.omni_range = 18.0; add_child(l)
	var beton := StandardMaterial3D.new()
	beton.albedo_texture = load("res://fx/tex/beton_couleur.jpg"); beton.albedo_color = Color(1.5, 1.5, 1.5); beton.normal_enabled = true; beton.normal_texture = load("res://fx/tex/beton_normale.jpg")
	beton.roughness = 0.9; beton.uv1_triplanar = true; beton.uv1_world_triplanar = true; beton.uv1_scale = Vector3.ONE * 0.35
	mur(Vector3(160, 1, 160), Vector3(0, -0.5, 0), beton)
	mur(Vector3(24, 9, 0.6), Vector3(0, 4.5, -16), beton)
	fx = FX.new()
	Game.fx = fx
	add_child(fx)
	corps = CharacterBody3D.new()
	corps.collision_layer = 1 << 2
	corps.collision_mask = 1
	corps.add_to_group(&"combatants")
	var cs := CollisionShape3D.new(); var k := CapsuleShape3D.new(); k.radius = 0.34; k.height = 1.84; cs.shape = k; cs.position.y = 0.92
	corps.add_child(cs)
	add_child(corps)
	av = AvatarEssai.batir()
	corps.add_child(av)
	transfo = Transformation.new()
	corps.add_child(transfo)
	transfo.setup(av)
	pouvoirs = Powers.new()
	corps.add_child(pouvoirs)
	pouvoirs.setup(corps, av)
	transfo.instant(true)
	cam = Camera3D.new()
	cam.fov = 60
	add_child(cam)
	cam.make_current()

func mur(t: Vector3, p: Vector3, m: Material) -> void:
	var b := StaticBody3D.new(); var s := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = t; s.shape = x; b.add_child(s)
	var v := MeshInstance3D.new(); var y := BoxMesh.new(); y.size = t; v.mesh = y; v.material_override = m; b.add_child(v); b.position = p; add_child(b)

func cible(p: Vector3, c := Color(0.35, 0.12, 0.10)) -> Mannequin:
	var m := Mannequin.new(c); m.position = p; add_child(m); mannequins.append(m); return m
func voiture(p: Vector3, r := 0.5, c := Color(0.45, 0.06, 0.05)) -> Voiture:
	var v := Voiture.new(c); v.position = p; v.rotation.y = r; add_child(v); mannequins.append(v); return v
func vider() -> void:
	for m in mannequins:
		if is_instance_valid(m): m.queue_free()
	mannequins.clear()
	for l in fx.lots.values(): l.vider()
	corps.position = Vector3.ZERO; corps.velocity = Vector3.ZERO; av.set(&"pose", &"debout")

func cadre(o: Vector3, vers: Vector3, fov := 60.0) -> void:
	cam.fov = fov; cam.look_at_from_position(o, vers)

func attendre(t: float, chaque := Callable()) -> void:
	var fin := fx.clock + t
	while fx.clock < fin - 0.001:
		await get_tree().process_frame
		if chaque.is_valid(): chaque.call()

## Lance l'action, prend une image à chaque instant et assemble la bande.
func bande(nom: String, instants: Array, action: Callable, chaque := Callable(), colonnes := 3) -> void:
	var debut := fx.clock
	action.call()
	var im: Array[Image] = []
	for t in instants:
		RenderingServer.render_loop_enabled = false      # seules les images gardées sont dessinées
		while fx.clock - debut < t - 0.001:
			await get_tree().process_frame
			if chaque.is_valid(): chaque.call()
		RenderingServer.render_loop_enabled = true
		if im.is_empty(): await get_tree().process_frame      # la carte d'ombres veut une image d'avance
		await RenderingServer.frame_post_draw
		if OS.has_environment("LAMPES"): print("bande lampes ", fx._lampes.map(func(l): return [l.visible, snappedf(l.light_energy, 0.1), l.global_position.snapped(Vector3.ONE * 0.1), l.omni_range]))
		print("t=%.2f image %d ms" % [t, Time.get_ticks_msec()])
		im.append(get_viewport().get_texture().get_image())
	colonnes = mini(colonnes, im.size())
	var w := im[0].get_width(); var h := im[0].get_height()
	var o := Image.create(w * colonnes, h * ceili(float(im.size()) / colonnes), false, im[0].get_format())
	for i in im.size(): o.blit_rect(im[i], Rect2i(0, 0, w, h), Vector2i(i % colonnes * w, i / colonnes * h))
	o.save_jpg("%s/%s%s.jpg" % [dossier, nom, "_nuit" if nuit else ""], 0.92)
	print("bande ", nom, "  dessins ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

func essai_transfo() -> void:
	vider()
	transfo.instant(false)
	cadre(Vector3(0.9, 1.5, -2.35), Vector3(0, 1.02, 0), 50)
	await attendre(0.2)
	await bande("transfo", [0.36, 0.6, 0.9, 1.2, 1.5, 1.75, 1.95, 2.1, 2.5], func(): transfo.toggle(true))

func essai_transfo_gros() -> void:
	vider()
	transfo.instant(false)
	cadre(Vector3(0.35, 1.62, -1.05), Vector3(0, 1.45, 0), 48)
	await attendre(0.2)
	await bande("transfo_gros", [0.4, 0.55, 0.75, 1.0, 1.4, 1.65, 1.8, 1.92, 2.05], func(): transfo.toggle(true))

func essai_transfo_chute() -> void:
	vider()
	transfo.instant(false)
	corps.position = Vector3(0, 60, 0)
	av.pose = &"chute"
	av.move_velocity = Vector3(0, -18, 0)
	var suivre := func():
		corps.position.y -= 18.0 / 30.0
		cadre(corps.position + Vector3(2.0, 1.9, -2.2), corps.position + Vector3(0, 1.0, 0), 50)
	await attendre(0.2, suivre)
	await bande("transfo_chute", [0.5, 0.9, 1.3, 1.6, 1.9, 2.4], func(): transfo.toggle(true), suivre)
	av.pose = &"debout"
	av.move_velocity = Vector3.ZERO
	corps.position = Vector3.ZERO

func essai_transfo_course() -> void:
	vider()
	transfo.instant(false)
	av.pose = &"course"
	av.move_velocity = Vector3(0, 0, -4.5)
	var suivre := func():
		corps.position.z -= 4.5 / 30.0
		cadre(corps.position + Vector3(2.2, 1.3, -1.9), corps.position + Vector3(0, 1.0, 0), 50)
	corps.position.z = 6
	await attendre(0.2, suivre)
	await bande("transfo_course", [0.5, 0.9, 1.3, 1.6, 1.9, 2.4], func(): transfo.toggle(true), suivre)
	av.move_velocity = Vector3.ZERO

func essai_transfo_detail() -> void:
	vider()
	transfo.instant(false)
	cadre(Vector3(0.30, 1.52, -0.95), Vector3(0, 1.38, 0), 44)
	await attendre(0.2)
	await bande("transfo_detail", [0.75, 1.55], func(): transfo.toggle(true), Callable(), 2)

func _tirer(but: Vector3) -> Callable:
	return func():
		var o := corps.global_position + Vector3(0.6, 1.9, 2.5)
		pouvoirs.set_aim(o, (but - o).normalized())
		pouvoirs.tick(get_process_delta_time())
		corps.move_and_slide()

func essai_solaire() -> void:
	vider()
	av.pose = &"tir"
	pouvoirs.energy = 100
	var v := {"x": -2.0}
	var tic := func():
		v.x += 2.2 / 30.0
		_tirer(Vector3(v.x, 2.4, -15.7)).call()
	cadre(Vector3(2.2, 2.0, 2.6), Vector3(-0.3, 1.5, -6), 60)
	await bande("solaire_dos", [0.18, 0.35, 1.0], func(): pouvoirs.press(&"solaire", true), tic)
	cadre(Vector3(3.8, 1.9, -11.5), Vector3(0.6, 2.0, -15.7), 55)
	await bande("solaire_impact", [0.1, 0.7, 1.4], func(): pass, tic)
	print("bande bout ecran ", cam.unproject_position(pouvoirs._bout), " monde ", pouvoirs._bout)
	pouvoirs.press(&"solaire", false)
	await bande("solaire_apres", [0.1, 0.9, 2.5], func(): pass, tic)

func essai_solaire_profil() -> void:
	vider()
	av.pose = &"tir"
	pouvoirs.energy = 100
	pouvoirs.cooldowns[&"solaire"] = 0.0
	cible(Vector3(0.3, 0, -8))
	cadre(Vector3(3.4, 1.4, -2.2), Vector3(-0.2, 1.3, -2.6), 65)
	await bande("solaire_profil", [0.2, 0.4, 0.8], func(): pouvoirs.press(&"solaire", true), _tirer(Vector3(0.3, 1.2, -8)))
	pouvoirs.press(&"solaire", false)

func essai_onde() -> void:
	vider()
	av.pose = &"onde"
	pouvoirs.energy = 100
	pouvoirs.cooldowns[&"onde"] = 0.0
	for i in 5: cible(Vector3(cos(i * 0.6 + 3.9) * 5.0, 0, sin(i * 0.6 + 3.9) * 5.0))
	voiture(Vector3(5.5, 0, -5.0))
	cadre(Vector3(3.0, 2.6, 6.8), Vector3(0, 1.0, -3), 62)
	await bande("onde", [0.2, 0.27, 0.36, 0.55, 1.0, 1.8], func(): pouvoirs.press(&"onde", true), _tirer(Vector3(0, 1, -12)))

func essai_plongeon() -> void:
	vider()
	av.pose = &"chute"
	corps.position = Vector3(0, 24, 5)
	await attendre(0.1, func(): corps.move_and_slide())
	pouvoirs.energy = 100
	pouvoirs.cooldowns[&"onde"] = 0.0
	for i in 5: cible(Vector3(cos(i * 1.2) * 4.0, 0, sin(i * 1.2) * 4.0 - 4))
	voiture(Vector3(-6, 0, -7.0))
	cadre(Vector3(5.5, 2.4, 5.5), Vector3(0, 1.5, -3.5), 62)
	await bande("plongeon", [0.4, 0.5, 0.6, 0.8, 1.4, 2.6], func(): pouvoirs.press(&"onde", true), _tirer(Vector3(0, 0, -4)))

func essai_impacts() -> void:
	vider()
	cadre(Vector3(0, 1.6, -9.6), Vector3(0, 1.3, -15.7), 62)
	await bande("impacts_mur", [0.05, 0.16, 0.5, 1.1], func():
		var i := 0
		for k in [&"punch", &"metal", &"concrete", &"bullet", &"fire", &"ice", &"glass"]:
			fx.impact(k, Vector3(-4.2 + i * 1.4, 1.5, -15.69), Vector3.BACK, 1.0)
			i += 1, Callable(), 2)

func essai_atterrissage() -> void:
	vider()
	cadre(Vector3(2.8, 1.7, 5.4), Vector3(0, 0.7, 0), 58)
	await bande("atterrissage", [0.05, 0.15, 0.35, 0.8, 1.6, 3.0], func(): fx.impact(&"landing", Vector3.ZERO, Vector3.UP, 1.8))

func essai_explosion() -> void:
	vider()
	voiture(Vector3(0, 0, -5.0))
	cadre(Vector3(3.5, 2.6, 7.5), Vector3(0, 2.2, -5), 60)
	await bande("explosion", [0.05, 0.12, 0.25, 0.5, 0.9, 1.6, 2.4, 3.6, 5.0], func(): fx.explosion(Vector3(0, 1.0, -5), 3.0, 1.4))

## Couches transparentes par pixel (vignettes entières, sans tenir compte des pixels rejetés) et particules vivantes.
func _charge() -> Vector2:
	var total := 0.0
	var vivantes := 0
	var h := 2.0 * tan(deg_to_rad(cam.fov * 0.5))
	var ecran := h * h * 16.0 / 9.0
	for n in fx.lots:
		var l = fx.lots[n]
		if not l.visible: continue
		for i in l.nombre:
			var t: Transform3D = l.multimesh.get_instance_transform(i)
			var age: float = fx.clock - t.basis.y.x
			var vie: float = t.basis.y.y if n not in [&"traces", &"glace"] else l.multimesh.get_instance_custom_data(i).g if n == &"traces" else t.basis.y.y
			if vie <= 0.0 or age < 0.0 or age > vie: continue
			vivantes += 1
			if n in [&"gravats", &"verre", &"feuilles", &"arcs", &"etincelles", &"glace", &"traces"]: continue
			var u := age / vie
			var k: float = maxf(t.basis.y.z, 0.01)
			var p := t.origin + t.basis.x * (1.0 - exp(-k * age)) / k
			var z := -(cam.global_transform.affine_inverse() * p).z
			if z < 0.3: continue
			var c: float = lerpf(t.basis.z.x, t.basis.z.y, 1.0 - pow(1.0 - u, 2.2))
			# part visible de la vignette, bornée à l'écran
			total += minf(c * c / (z * z), ecran) / ecran * (0.0 if cam.is_position_behind(p) else 1.0)
	return Vector2(total, vivantes)

func essai_mesure() -> void:
	RenderingServer.render_loop_enabled = false
	var gestes := {
		"repos": func(): pass,
		"explosion r=3 a 12 m": func(): fx.explosion(Vector3(0, 1, -5), 3.0, 1.4),
		"trois explosions": func(): for i in 3: fx.explosion(Vector3(i * 4 - 4, 1, -6), 2.5, 1.0),
		"onde": func(): pouvoirs.energy = 100; pouvoirs.cooldowns[&"onde"] = 0; pouvoirs.press(&"onde", true),
		"solaire": func(): pouvoirs.energy = 100; pouvoirs.cooldowns[&"solaire"] = 0; pouvoirs.press(&"solaire", true),
		"transformation": func(): transfo.instant(false); transfo.toggle(true),
	}
	for nom in gestes:
		vider()
		corps.position = Vector3.ZERO
		cadre(Vector3(0.8, 2.2, 6.5), Vector3(0, 1.4, -4), 65)
		await attendre(0.1)
		gestes[nom].call()
		var pire := Vector2.ZERO
		var somme := 0.0
		var dessins := 0
		for i in 24:
			for k in 3:
				_tirer(Vector3(0, 1.4, -15)).call()
				await get_tree().process_frame
			var c := _charge()
			pire = pire.max(c)
			somme += c.x
			if i in [3, 9]:
				RenderingServer.render_loop_enabled = true
				await RenderingServer.frame_post_draw
				RenderingServer.render_loop_enabled = false
				dessins = maxi(dessins, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		pouvoirs.press(&"solaire", false)
		print("bande mesure %-22s couches max %.2f moyenne %.2f  particules %d  dessins %d" % [nom, pire.x, somme / 24.0, pire.y, dessins])
	RenderingServer.render_loop_enabled = true

func essai_solaire_pres() -> void:
	vider()
	av.pose = &"tir"
	pouvoirs.energy = 100
	cadre(Vector3(2.4, 1.7, -12.6), Vector3(0.2, 1.7, -15.7), 55)
	var v := {"x": -0.3}
	var tic := func():
		v.x += 0.6 / 30.0
		_tirer(Vector3(v.x, 1.7, -15.7)).call()
	await bande("solaire_pres", [0.6, 1.2], func(): pouvoirs.press(&"solaire", true), tic)
	print("bande bout ecran ", cam.unproject_position(pouvoirs._bout), " monde ", pouvoirs._bout, " rayon ", fx.rayons[2].material_override.get_shader_parameter(&"arrivee"))
	pouvoirs.press(&"solaire", false)
	await bande("solaire_pres_apres", [0.5, 3.0], func(): pass, tic)

func _essai_boss(genre: StringName, att: StringName, temps: Array, de: Vector3, vers: Vector3, fov := 60.0) -> void:
	vider()
	corps.position = Vector3(0, 0, 0)
	if not has_meta(genre):
		var b := CharacterBody3D.new()
		b.position = Vector3(0, 0, -8)
		add_child(b)
		var a: Avatar = AvatarEssai.batir()
		a.rotation.y = PI
		b.add_child(a)
		a.suit_progress = 1.0
		for m in a.civil_meshes: m.visible = false
		var v := VillainPowers.new()
		b.add_child(v)
		v.setup(b, a, genre)
		set_meta(genre, [b, a, v])
	var t: Array = get_meta(genre)
	t[0].visible = true
	t[1].pose = {&"jet": &"tir", &"souffle": &"tir", &"nova": &"onde", &"mur": &"onde", &"impulsion": &"onde"}.get(att, &"tk")
	cadre(de, vers, fov)
	await bande("boss_" + att, temps, func(): t[2].cast(att, corps.global_position + Vector3.UP), Callable(), 3)
	t[2].annuler()
	for m in t[2]._murs: m.tomber()
	t[0].visible = false

func essai_jet() -> void: await _essai_boss(&"braise", &"jet", [0.5, 0.9, 1.6], Vector3(5.5, 2.2, -1.0), Vector3(0, 1.1, -4.5))
func essai_boules() -> void: await _essai_boss(&"braise", &"boules", [0.7, 1.15, 1.45, 1.75, 2.2, 3.0], Vector3(5.0, 2.8, 5.5), Vector3(0, 1.5, -3))
func essai_nova() -> void: await _essai_boss(&"braise", &"nova", [0.6, 1.0, 1.12, 1.3, 1.7, 2.6], Vector3(4.5, 3.2, 5.5), Vector3(0, 1.0, -7))
func essai_pluie() -> void: await _essai_boss(&"braise", &"pluie", [0.9, 1.3, 1.6, 2.2, 3.0, 4.2], Vector3(4.5, 3.2, 10), Vector3(0, 3.0, -4), 70)
func essai_souffle() -> void: await _essai_boss(&"givre", &"souffle", [0.5, 0.9, 1.6], Vector3(5.5, 2.2, -1.0), Vector3(0, 1.1, -4.5))
func essai_pics() -> void: await _essai_boss(&"givre", &"pics", [0.4, 0.75, 1.0, 1.3, 2.4, 4.4], Vector3(4.6, 2.2, 3.5), Vector3(0, 0.9, -3.5))
func essai_mur() -> void: await _essai_boss(&"givre", &"mur", [0.4, 0.6, 0.9, 1.6, 3.0], Vector3(2.6, 1.9, 2.6), Vector3(0, 1.4, -4.5))
func essai_blizzard() -> void: await _essai_boss(&"givre", &"blizzard", [0.8, 1.6, 3.0], Vector3(4.6, 3.0, 9.5), Vector3(0, 1.6, 0))
func essai_ferraille() -> void: await _essai_boss(&"aiguilleur", &"metal", [0.25, 0.8, 1.1, 1.3, 1.6, 2.4], Vector3(4.6, 2.6, 5.5), Vector3(0, 1.8, -5))
func essai_drones() -> void: await _essai_boss(&"aiguilleur", &"drones", [0.5, 1.5, 2.3, 2.7], Vector3(2.0, 2.0, 5.5), Vector3(0, 4.0, -3))
func essai_impulsion() -> void: await _essai_boss(&"aiguilleur", &"impulsion", [0.6, 0.98, 1.1, 1.25, 1.7], Vector3(4.5, 3.2, 5.5), Vector3(0, 1.0, -7))
func essai_seisme() -> void: await _essai_boss(&"aiguilleur", &"seisme", [0.8, 1.1, 1.4, 1.8, 2.6], Vector3(5, 3.6, 7.5), Vector3(0, 0.6, -6))

func essai_drone_pres() -> void:
	vider()
	var d := MeshInstance3D.new()
	d.mesh = fx.modeles.drone
	var m := ShaderMaterial.new()
	m.shader = load("res://fx/shaders/drone.gdshader")
	m.set_shader_parameter(&"metal", load("res://fx/tex/metal_couleur.jpg"))
	d.material_override = m
	d.position = Vector3(0, 1.6, -1.5)
	d.rotation.y = 0.5 + PI
	add_child(d)
	cadre(Vector3(0.5, 1.95, 0.0), d.position, 50)
	await bande("drone_pres", [0.1], func(): pass)
	d.queue_free()

func essai_bouclier() -> void:
	vider()
	av.pose = &"tir"
	pouvoirs.energy = 100
	pouvoirs.cooldowns[&"arcane"] = 0.0
	cadre(Vector3(2.0, 1.7, -3.4), Vector3(0, 1.15, 0), 55)
	var fait := {"n": 0}
	var tic := func():
		_tirer(Vector3(0, 1.2, -12)).call()
		fait.n += 1
		if fait.n in [9, 24, 30]: pouvoirs.shield_filter(Hit.make(10.0, &"bullet", Vector3.BACK, corps.global_position + Vector3(-0.3 + 0.02 * fait.n, 1.3, -1.0), 3.0, null))
	await bande("bouclier", [0.12, 0.34, 0.86, 1.1], func(): pouvoirs.press(&"arcane", true), tic, 2)
	pouvoirs.press(&"arcane", false)

func essai_metal() -> void:
	vider()
	av.pose = &"tk"
	pouvoirs.energy = 100
	pouvoirs.cooldowns[&"metal"] = 0.0
	voiture(Vector3(3.6, 0, -4.0))
	cible(Vector3(0, 0, -11))
	cadre(Vector3(-2.2, 2.2, 5.5), Vector3(0.8, 1.7, -3), 62)
	await bande("metal", [0.3, 0.8, 1.5], func(): pouvoirs.press(&"metal", true), _tirer(Vector3(0, 1.2, -11)))
	await bande("metal_lance", [0.1, 0.3, 0.7], func(): pouvoirs.press(&"metal", false), _tirer(Vector3(0, 1.2, -11)))

func essai_ferraille_joueur() -> void:
	vider()
	av.pose = &"tk"
	pouvoirs.energy = 100
	pouvoirs.cooldowns[&"metal"] = 0.0
	cible(Vector3(0, 0, -11))
	cadre(Vector3(-1.8, 2.0, 4.4), Vector3(0.4, 1.6, -3), 62)
	await bande("metal_ferraille", [0.2, 0.6, 1.4], func(): pouvoirs.press(&"metal", true), _tirer(Vector3(0, 1.2, -11)))
	await bande("metal_ferraille_lance", [0.12, 0.35, 0.7], func(): pouvoirs.press(&"metal", false), _tirer(Vector3(0, 1.2, -11)))

func essai_eveil() -> void:
	vider()
	av.pose = &"onde"
	pouvoirs.energy = 100
	pouvoirs.cooldowns[&"eveil"] = 0.0
	cadre(Vector3(1.6, 1.5, -3.6), Vector3(0, 1.1, 0), 55)
	await bande("eveil", [0.1, 0.3, 0.8, 2.0], func(): pouvoirs.press(&"eveil", true), _tirer(Vector3(0, 1.2, -11)), 2)
	pouvoirs.eveil_restant = 0.01
	await attendre(0.2)

func essai_vitesse() -> void:
	vider()
	av.pose = &"vol"
	corps.position.y = 30
	var v := {"v": 60.0, "z": 0.0}
	var tic := func():
		v.v = minf(v.v + 3.2, 150.0)
		corps.position.z -= v.v / 30.0
		corps.reset_physics_interpolation()
		cadre(corps.position + Vector3(3.2, 1.2, 4.2), corps.position + Vector3(0, 0.2, -1.5), 65)
		fx.speed_effects(av, Vector3(0, 0, -v.v))
	await bande("vitesse", [0.3, 0.55, 0.62, 0.72, 0.95, 1.4], func(): pass, tic)
	for i in 40: fx.speed_effects(av, Vector3.ZERO)

func essai_freinage() -> void:
	vider()
	cadre(Vector3(2.4, 1.5, 3.4), Vector3(0, 0.2, -1.5), 60)
	var v := {"z": 2.0}
	await bande("freinage", [0.5, 1.4], func(): pass, func():
		if v.z > -5.0:
			for x in [-0.8, 0.8]: fx.trace_pneu(Vector3(x, 0, v.z), Vector3(x, 0, v.z - 0.3))
			v.z -= 0.3)

func essai_nappe() -> void:
	vider()
	cadre(Vector3(4.0, 2.4, 9.5), Vector3(0, 0.8, 0), 60)
	await bande("nappe", [0.15, 0.4, 1.0, 2.0], func(): fx.nappe(Vector3.ZERO, 0.6, 10.0, 1.6, 3.5, Color(0.5, 0.47, 0.43, 0.95)), Callable(), 2)

func essai_lumiere() -> void:
	vider()
	cadre(Vector3(4.0, 2.4, 9.5), Vector3(0, 0.8, 0), 60)
	var s: DirectionalLight3D = find_children("*", "DirectionalLight3D", false, false)[0]
	print("bande soleil ", s.light_energy, " ", s.visible, " ", s.rotation, " ", s.light_color)
	await bande("lum_a", [0.1, 0.2], func(): pass)
	s.shadow_enabled = false
	await bande("lum_b", [0.1, 0.2], func(): pass)

func essai_transfo_fin() -> void:
	vider()
	transfo.instant(false)
	cadre(Vector3(0.35, 1.72, -1.45), Vector3(0, 1.45, 0), 48)
	await attendre(0.2)
	await bande("transfo_fin", [0.45, 1.3, 2.12, 2.6], func(): transfo.toggle(true), Callable(), 2)

func essai_transfo_retour() -> void:
	vider()
	transfo.instant(true)
	cadre(Vector3(0.9, 1.5, -2.35), Vector3(0, 1.02, 0), 50)
	await attendre(0.2)
	await bande("transfo_retour", [0.3, 0.6, 0.9, 1.2, 1.3, 1.4, 1.5, 1.6, 1.9], func(): transfo.toggle(false))
	transfo.instant(true)

func essai_eau() -> void:
	vider()
	cadre(Vector3(1.6, 1.5, 4.0), Vector3(0, 0.7, 0), 58)
	corps.position.x = -3.0
	await bande("eau", [0.08, 0.25, 0.6], func(): fx.impact(&"water", Vector3.ZERO, Vector3.UP, 1.3))

func essai_brume() -> void:
	vider()
	var e: Environment = get_world_3d().environment
	e.fog_enabled = true; e.fog_density = 0.035; e.fog_light_color = Color(0.80, 0.84, 0.88)
	cadre(Vector3(3.5, 2.6, 16.5), Vector3(0, 2.2, -5), 60)
	await attendre(0.6)
	await bande("brume", [0.3, 1.2, 2.4], func():
		fx.explosion(Vector3(4.5, 1.0, -5), 3.0, 1.0)
		for i in 5: fx.volute(Vector3(-6 + i * 1.5, 1.2, 6 - i * 7), Vector3.UP * 0.3, 1.5, 3.5, 4.0, Color(0.5, 0.47, 0.43, 0.4)))
	e.fog_enabled = false
	await attendre(0.6)
