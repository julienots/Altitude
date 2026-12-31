class_name City extends Node3D
## Port Azur : assemble le ciel, les secteurs, la circulation et les passants ; répond aux questions des autres modules.
signal load_progress(ratio: float)
const Ciel := preload("res://city/ciel.gd")
const Secteurs := preload("res://city/secteurs.gd")
const Reseau := preload("res://city/reseau.gd")
const Circulation := preload("res://city/circulation.gd")
const Decor := preload("res://city/decor.gd")
const Passants := preload("res://city/passants.gd")
var spawn_point := Transform3D(Basis(), Vector3(0, 6.2, 60))
var time_of_day: float:
	get: return sky.hour
	set(h): set_time(h)
var weather: StringName = &"clair"
var day_minutes := 40.0        # durée d'une journée ; 0 = temps figé
var sky: Ciel = Ciel.new()
var sectors: Secteurs = Secteurs.new()
var data: Dictionary            # fiche générale (bâtiments, rues, lieux…)
var sea: MeshInstance3D
var reseau := Reseau.new()
var trafic: Circulation = Circulation.new()
var decor: Decor = Decor.new()
var passants: Passants = Passants.new()
var _focus := Vector3.ZERO

func setup() -> void:
	load_progress.emit(0.0)
	data = Secteurs.Paquet.fiche(load("res://city/data/ville.res")); var q: int = clampi(int(Game.settings.get("qualite", 1)), 0, 2)
	reseau.setup(data); _qualite(q)
	sectors.info = data.batiments
	sectors.setup(PackedVector3Array(data.teintes))
	add_child(sectors)
	add_child(sky)
	sky.setup()
	var monde: Texture2D = load("res://city/tex/monde.png"); var lampes: Texture2D = load("res://city/tex/lampes.png")
	sectors.mats.mer = sectors.shader_material("mer", {"fonds": load("res://city/tex/fonds.png")}); sectors.mats.mer.set_meta(&"temps", true)
	sky.materials = sectors.common(monde, lampes, sky.shadow_view.get_texture())
	_collisions()
	sectors.progress.connect(func(r: float) -> void: load_progress.emit(0.1 + r * 0.7))
	await sectors.load_base(PackedStringArray(data.bases)); sectors.occlusion(); get_viewport().use_occlusion_culling = true
	var rel: Dictionary = Secteurs.Paquet.lire(load("res://city/data/relief.res"))
	sectors._mesh(self, rel.m.relief, sectors.mats.relief, Vector3.ZERO)
	_sea(); load_progress.emit(0.84)
	add_child(trafic); trafic.setup(data, sectors); add_child(decor); decor.setup(data, sectors, trafic); add_child(passants); passants.setup(reseau, trafic, sectors)
	sky.apply(true); load_progress.emit(0.93)
	trafic.remplir(spawn_point.origin); passants.remplir(spawn_point.origin); decor.update(spawn_point.origin, Vector3.ZERO, 0.0, sky.night, 0.0, true)
	sectors.update(spawn_point.origin, 0.0, true); sectors.update(spawn_point.origin, 0.0, true)
	load_progress.emit(1.0)

func _qualite(q: int) -> void:
	trafic.cible = [26, 40, 54][q]; passants.max_avatars = [5, 9, 14][q]; passants.cible = [36, 60, 84][q]; decor.portee = [0.7, 1.0, 1.25][q]; sectors.detail_radius = [62.0, 85.0, 110.0][q]
	sectors.portee_ombre = [55.0, 78.0, 100.0][q]; sky.sun.directional_shadow_max_distance = sectors.portee_ombre * sectors.serrage; sky.env.glow_enabled = q > 0
	get_viewport().get_tree().root.positional_shadow_atlas_size = 0 if q == 0 else 1024

func _sea() -> void:
	# anneaux de plus en plus lâches, recentrés sous la caméra
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radii := [0.0]; var r := 6.0
	while r < 9000.0: radii.append(r); r *= 1.16
	var n := 72
	for i in radii.size():
		for j in n: var a := TAU * j / n; st.set_normal(Vector3.UP); st.add_vertex(Vector3(cos(a) * radii[i], 0, sin(a) * radii[i]))
	for i in radii.size() - 1:
		for j in n:
			var a := i * n + j; var b := i * n + (j + 1) % n; var c := a + n; var d := b + n
			for k in [a, c, b, b, c, d]: st.add_index(k)
	sea = sectors._mesh(self, st.commit(), sectors.mats.mer, Vector3.ZERO); sea.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; sea.custom_aabb = AABB(Vector3(-9000, -3, -9000), Vector3(18000, 6, 18000))

func _collisions() -> void:
	var ground := StaticBody3D.new(); ground.name = "Sol"; ground.collision_layer = 1; ground.collision_mask = 0; add_child(ground)
	for f in data.sol_collision:
		var s := ConcavePolygonShape3D.new(); s.set_faces(f); var c := CollisionShape3D.new(); c.shape = s; ground.add_child(c)
	var by := {}
	for b in data.batiments:
		if not by.has(b.s):
			var sb := StaticBody3D.new(); sb.collision_layer = 1; sb.collision_mask = 0; add_child(sb); by[b.s] = sb
		for h in b.hulls:
			var c := CollisionShape3D.new()
			if h.has("b"):
				var q: Array = h.b; var bs := BoxShape3D.new(); bs.size = Vector3(q[3], q[4], q[5]); c.shape = bs; c.position = Vector3(q[0], q[1], q[2]); c.rotation.y = -q[6]
			else:
				var pts := PackedVector3Array()
				for v in h.c: pts.append(Vector3(v[0], h.y0, v[1])); pts.append(Vector3(v[0], h.y1, v[1]))
				if h.has("r"): for v in h.r: pts.append(Vector3(v[0], h.yr, v[1]))
				var cs := ConvexPolygonShape3D.new(); cs.points = pts; c.shape = cs
			by[b.s].add_child(c)

func update_focus(p: Vector3, velocity: Vector3) -> void:
	_focus = p
	var dt := get_process_delta_time()
	sectors.update(p + velocity * 0.6, dt)
	var po: float = sectors.portee_ombre * sectors.serrage      # les ombres sont la première dépense d'une rue plantée
	if absf(sky.sun.directional_shadow_max_distance - po) > 0.9: sky.sun.directional_shadow_max_distance = po
	var c := get_viewport().get_camera_3d()
	var av := -c.global_basis.z if c else Vector3.ZERO; av.y = 0.0; av = av.normalized() if av.length() > 0.35 else Vector3.ZERO; trafic.vue = av; decor.vue = av
	trafic.nuit = sky.night; trafic.update(p, velocity, c); passants.update(p, c, sky.night, sky.wet); decor.update(p, velocity, dt, sky.night, sky.wet)
	if sea: var q := c.global_position if c else p; sea.position = Vector3(snappedf(q.x, 4.0), 0, snappedf(q.z, 4.0))

func _process(dt: float) -> void:
	if day_minutes > 0.0 and sky._dur <= 0.0: sky.hour = fposmod(sky.hour + dt * 24.0 / (day_minutes * 60.0), 24.0)
	sky.advance(dt)

func floor_height(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP, Vector3(p.x, -50, p.z), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.y if r else 0.0
func district(p: Vector3) -> String: return reseau.district(p)
func street_name(p: Vector3) -> String: return reseau.street_name(p)
func surface(p: Vector3) -> StringName: return reseau.surface(p, _ground(p))
func _ground(p: Vector3) -> float: return reseau.nodes[reseau.proche(p)].y if absf(p.x) < 1300.0 and p.y > 6.5 else 6.0
func water_height(p: Vector3) -> float: return 5.86 if _bassin(p) else 0.0
func _bassin(p: Vector3) -> bool: return p.y > 4.0 and p.y < 7.0 and Vector2((p.x + 315.0) / 30.0, (p.z - 195.0) / 17.0).length() < 1.0 and reseau.sol(p) == &"eau"
func set_time(h: float, duration := 0.0) -> void: sky.set_hour(h, duration)
func set_weather(w: StringName, duration := 4.0) -> void: weather = w; sky.set_weather(w, duration)
func place(id: StringName) -> Transform3D:
	var l: Dictionary = data.lieux.get(String(id), {})
	if l.is_empty(): push_warning("lieu inconnu : %s" % id); return spawn_point
	return Transform3D(Basis(Vector3.UP, deg_to_rad(l.cap)), Vector3(l.x, l.y, l.z))
func random_street_point(c: Vector3, rmin: float, rmax: float) -> Vector3: return reseau.trottoir(c, rmin, rmax)
func path_on_sidewalks(a: Vector3, b: Vector3) -> PackedVector3Array:
	return PackedVector3Array([a, b]) if _tout_droit(a, b) else reseau.path(a, b)

func _tout_droit(a: Vector3, b: Vector3) -> bool:
	# sur une place ou un parvis, on coupe droit : ni mur, ni chaussée, ni marche à franchir
	var l := a.distance_to(b)
	if l > 60.0 or absf(a.y - b.y) > 1.0: return false
	var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * 0.9, b + Vector3.UP * 0.9, 1)
	if get_world_3d().direct_space_state.intersect_ray(q): return false
	for i in range(1, int(l)):
		if reseau.sol(a.lerp(b, i / l)) in [&"asphalte", &"eau"]: return false
	return true
func path_on_roads(a: Vector3, b: Vector3) -> PackedVector3Array: return trafic.itineraire(a, b)
func scare(p: Vector3, radius: float) -> void: trafic.effrayer(p, radius)
func affoler(p: Vector3, r: float) -> void: passants.affoler(p, r)
func conducteur(x: Transform3D) -> void: passants.conducteur(x)
func map_texture() -> Texture2D: return load("res://city/tex/plan.png")
func world_to_map(p: Vector3) -> Vector2: return Vector2(p.x + 1280.0, p.z + 1120.0) / 2240.0
