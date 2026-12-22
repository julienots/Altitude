class_name City extends Node3D
# PROVISOIRE : sol plat et quelques volumes
signal load_progress(ratio: float)
var spawn_point := Transform3D(Basis(), Vector3(0, 6, 0))
var time_of_day := 17.5
var weather: StringName = &"clair"
func setup() -> void:
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-.7, .6, 0); sun.shadow_enabled = true; add_child(sun)
	var we := WorldEnvironment.new(); we.environment = Environment.new(); we.environment.background_mode = Environment.BG_SKY
	we.environment.sky = Sky.new(); we.environment.sky.sky_material = ProceduralSkyMaterial.new(); add_child(we)
	_box(Vector3(0, 5.5, 0), Vector3(1000, 1, 1000))
	for i in 24:
		var h := 30.0 + i * 7 % 40
		_box(Vector3((i % 6 - 2.5) * 60, 6 + h / 2, (floori(i / 6.0) - 1.5) * 60 - 30), Vector3(28, h, 28))
	load_progress.emit(1.0)
func _box(p: Vector3, s: Vector3) -> void:
	var b := StaticBody3D.new(); b.position = p; add_child(b)
	var shape := BoxShape3D.new(); shape.size = s
	var c := CollisionShape3D.new(); c.shape = shape; b.add_child(c)
	var mesh := BoxMesh.new(); mesh.size = s
	var m := MeshInstance3D.new(); m.mesh = mesh; b.add_child(m)
func floor_height(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP, Vector3(p.x, -50, p.z), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.y if r else 0.0
func district(_p: Vector3) -> String: return "Port Azur"
func street_name(_p: Vector3) -> String: return "Avenue du Parc"
func surface(_p: Vector3) -> StringName: return &"asphalte"
func water_height(_p: Vector3) -> float: return 0.0
func update_focus(_p: Vector3, _velocity: Vector3) -> void: pass
func set_time(h: float, _duration := 0.0) -> void: time_of_day = h
func set_weather(w: StringName, _duration := 4.0) -> void: weather = w
func place(id: StringName) -> Transform3D:
	var a := float(hash(id) % 628) / 100.
	return Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * 25, 6, sin(a) * 25 + 5))
func random_street_point(c: Vector3, rmin: float, rmax: float) -> Vector3:
	var a := randf() * TAU
	return Vector3(c.x, 6, c.z) + Vector3(cos(a), 0, sin(a)) * randf_range(rmin, rmax)
func path_on_sidewalks(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, b])
func scare(_p: Vector3, _radius: float) -> void: pass
func map_texture() -> Texture2D: return null
func world_to_map(p: Vector3) -> Vector2: return Vector2(p.x, p.z) / 1200. + Vector2(.5, .5)
