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
		while fx.clock - debut < t - 0.001:
			await get_tree().process_frame
			if chaque.is_valid(): chaque.call()
		await RenderingServer.frame_post_draw
		print("t=%.2f image %d ms" % [t, Time.get_ticks_msec()])
		im.append(get_viewport().get_texture().get_image())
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
