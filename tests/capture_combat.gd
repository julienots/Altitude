extends Node
## Images d'un vrai combat, avec l'interface : tests/run.gd -- res://tests/capture_combat.gd dossier heure lieu genres(a,b,c) images
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	var main: Node = load("res://core/main.tscn").instantiate(); get_tree().root.add_child.call_deferred(main)
	while not Game.missions or not Game.hud._ready_done: await get_tree().process_frame
	var m := Game.missions; m.new_game(1); m.abandon(); m.progress.done[&"prologue"] = 1; m.progress.done[&"fumee"] = 1; m._apply_progress(); Game.hud.menus.close()
	Game.city.set_time(float(a[2])); Game.player.set_suited(true); m.place_player(StringName(a[3]))
	var p := Game.player; var i := 0
	for g in a[4].split(","):
		var e: Enemy = load("res://missions/enemy.gd").new(); e.configure(StringName(g), {})
		var u := (i - 1) * 0.5; e.position = p.global_position + Basis(Vector3.UP, p.heading) * Vector3(sin(u) * 6.0, 0.1, -cos(u) * 6.0); m.add_child(e); e.face(p.global_position); e.alert.call_deferred(Vector3.INF, false); i += 1
	Game.camera.yaw = p.heading; Game.camera.pitch = -0.1; Game.camera.snap()
	for n in int(a[5]):
		for k in 26:
			var f := _near(p); p.health = 100.0
			if f: var g := f.global_position - p.global_position; Game.camera.yaw = lerp_angle(Game.camera.yaw, atan2(-g.x, -g.z), 0.2); Game.input.touch_stick = Vector2(0, -1) if g.length() > 2.0 else Vector2.ZERO
			Game.input.set_held(&"attack", k % 11 < 2 and n % 4 != 3); Game.input.set_held(&"onde", n % 4 == 3 and k < 3)
			await get_tree().physics_frame
		RenderingServer.render_loop_enabled = true
		for k in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/combat%02d.jpg" % [a[1], n], 0.9); print("image ", n, " état ", p.state, " t ", Time.get_ticks_msec())
		RenderingServer.render_loop_enabled = false
	get_tree().quit()
func _near(p: Player) -> Enemy:
	var b: Enemy = null
	for e in get_tree().get_nodes_in_group(&"ennemis"):
		if e is Enemy and not e.out and (b == null or e.global_position.distance_to(p.global_position) < b.global_position.distance_to(p.global_position)): b = e
	return b
