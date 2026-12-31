extends Node
## La transformation dans le jeu, image par image : tests/run.gd -- res://tests/capture_transformation.gd dossier. À lancer avec --fixed-fps 60.
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var dir: String = OS.get_cmdline_user_args()[1]; DirAccess.make_dir_recursive_absolute(dir)
	var main: Node = load("res://core/main.tscn").instantiate(); get_tree().root.add_child.call_deferred(main)
	while not Game.missions or not Game.hud._ready_done: await get_tree().process_frame
	Game.missions.new_game(1); Game.missions.abandon(); Game.missions.world._next = 9999.0
	var p := Game.player; Game.hud.visible = false; p.freeze(false); p.set_suited(false); Game.city.set_weather(&"clair", 0.0); Game.city.set_time(16.5)
	p.teleport(Transform3D(Basis(Vector3.UP, 0.6), Game.city.place(&"place_centrale").origin + Vector3(0, 0.1, 8))); Game.camera.yaw = 0.6 + 2.5; Game.camera.pitch = -0.05; Game.camera.snap()
	for i in 50: await get_tree().physics_frame
	RenderingServer.render_loop_enabled = true
	for i in 14: await RenderingServer.frame_post_draw
	p.toggle_suit()
	for n in 8:
		RenderingServer.render_loop_enabled = true; await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/transfo_%d.jpg" % [dir, n], 0.92); RenderingServer.render_loop_enabled = false
		for i in 24: await get_tree().physics_frame
	var vus := []; for m in p.avatar.skeleton.get_children(): if m is MeshInstance3D and m.visible: vus.append(String(m.name) + ("*" if m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY else ""))
	print("fini ", vus, " armure ", p.avatar.suit_progress); get_tree().quit()
