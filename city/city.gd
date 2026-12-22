class_name City extends Node3D
## Port Azur : assemble le ciel, les secteurs, la circulation et les passants ; répond aux questions des autres modules.
signal load_progress(ratio: float)
const Ciel := preload("res://city/ciel.gd")
const Secteurs := preload("res://city/secteurs.gd")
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
var _focus := Vector3.ZERO

func setup() -> void:
	load_progress.emit(0.0)
	data = load("res://city/data/ville.res").get_meta("d")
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
	await sectors.load_base(PackedStringArray(data.bases))
	var rel: Dictionary = Secteurs.Paquet.lire(load("res://city/data/relief.res"))
	sectors._mesh(self, rel.m.relief, sectors.mats.relief, Vector3.ZERO)
	_sea()
	sky.apply(true)
	sectors.update(spawn_point.origin, 0.0, true); sectors.update(spawn_point.origin, 0.0, true)
	load_progress.emit(1.0)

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
	sea = sectors._mesh(self, st.commit(), sectors.mats.mer, Vector3.ZERO); sea.custom_aabb = AABB(Vector3(-9000, -3, -9000), Vector3(18000, 6, 18000))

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
	var c := get_viewport().get_camera_3d()
	if sea: var q := c.global_position if c else p; sea.position = Vector3(snappedf(q.x, 4.0), 0, snappedf(q.z, 4.0))

func _process(dt: float) -> void:
	if day_minutes > 0.0 and sky._dur <= 0.0: sky.hour = fposmod(sky.hour + dt * 24.0 / (day_minutes * 60.0), 24.0)
	sky.advance(dt)

func floor_height(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP, Vector3(p.x, -50, p.z), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.y if r else 0.0
func district(_p: Vector3) -> String: return "Port Azur"
func street_name(_p: Vector3) -> String: return "Avenue du Parc"
func surface(_p: Vector3) -> StringName: return &"asphalte"
func water_height(_p: Vector3) -> float: return 0.0
func set_time(h: float, duration := 0.0) -> void: sky.set_hour(h, duration)
func set_weather(w: StringName, duration := 4.0) -> void: weather = w; sky.set_weather(w, duration)
func place(id: StringName) -> Transform3D:
	var l: Dictionary = data.lieux.get(String(id), {})
	if l.is_empty(): push_warning("lieu inconnu : %s" % id); return spawn_point
	return Transform3D(Basis(Vector3.UP, deg_to_rad(l.cap)), Vector3(l.x, l.y, l.z))
func random_street_point(c: Vector3, rmin: float, rmax: float) -> Vector3:
	var a := randf() * TAU
	return Vector3(c.x, 6, c.z) + Vector3(cos(a), 0, sin(a)) * randf_range(rmin, rmax)
func path_on_sidewalks(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, b])
func scare(_p: Vector3, _radius: float) -> void: pass
func map_texture() -> Texture2D: return load("res://city/tex/plan.png")
func world_to_map(p: Vector3) -> Vector2: return Vector2(p.x + 1280.0, p.z + 1120.0) / 2240.0
