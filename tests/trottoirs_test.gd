extends Node
## Le héros traverse des bordures de trottoir tirées au hasard dans toute la ville, en marchant et en sprintant.
func _ready() -> void:
	var main: Node = load("res://core/main.tscn").instantiate(); get_tree().root.add_child.call_deferred(main)
	while not Game.missions or not Game.hud._ready_done: await get_tree().process_frame
	Game.missions.new_game(1); Game.missions.abandon()
	var p := Game.player; p.freeze(false); Game.input.enabled = true
	var sp := p.get_world_3d().direct_space_state
	seed(7)
	var bad := 0; var n := 0
	for i in 160:
		var c: Vector3 = Game.city.random_street_point(Vector3(randf_range(-300, 300), 6, randf_range(-400, 300)), 0, 60)
		var yaw := TAU * (i % 8) / 8.0
		var dir := Vector3.FORWARD.rotated(Vector3.UP, yaw)
		# seulement les traversées de bordure sans mur
		var h0 := 0.0; var edge := false; var wall := not sp.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3.UP * 0.5, c + Vector3.UP * 0.5 - dir * 9.0, 1 | 2 | 32)).is_empty()
		for k in 18:
			var q := c - dir * k * 0.5; var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 2, q + Vector3.DOWN * 2, 1))
			if r.is_empty(): wall = true; break
			if k > 0 and absf(r.position.y - h0) > 0.08: edge = true
			h0 = r.position.y
		if wall or not edge: continue
		n += 1
		p.set_suited(false); p.teleport(Transform3D(Basis(Vector3.UP, yaw), c - dir * 9.0 + Vector3.UP * 0.1)); Game.camera.yaw = yaw
		await get_tree().physics_frame
		Game.input.touch_stick = Vector2(0, -0.55)
		if n % 2: Game.input.set_held(&"boost", true)
		for k in (300 if n % 2 == 0 else 110): await get_tree().physics_frame
		Game.input.touch_stick = Vector2.ZERO
		Game.input.set_held(&"boost", false)
		var done := (p.global_position - c).dot(dir) + 9.0
		if done < 8.0 and _sol_bloque(p, dir): bad += 1; print("ÉCHEC : bloqué à ", snappedf(done, 0.1), " m près de ", p.global_position.snappedf(0.01), " état ", p.state)
	print("bordures essayées ", n, ", bloquées ", bad)
	if n < 20: bad += 1; print("ÉCHEC : trop peu de bordures essayées")
	get_tree().quit(bad)

## Vrai quand c'est le sol lui-même qui arrête le héros (une voiture ou un banc ont le droit d'être là).
func _sol_bloque(p: Player, dir: Vector3) -> bool:
	var hit := KinematicCollision3D.new()
	return p.test_move(p.global_transform, dir * 0.07, hit) and hit.get_collider().name == &"Sol" and hit.get_normal().y < 0.64
