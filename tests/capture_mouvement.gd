extends Node
## Le mouvement dans le jeu, image par image : tests/run.gd -- res://tests/capture_mouvement.gd dossier [heure] [scènes…]
## Scènes : course, arret, demitour, decollage, vol, virage, pique, freinage, coup, civil. À lancer avec --fixed-fps 60.
var dir := ""; var p: Player; var cam: HeroCamera; var n := 0; var nom := ""
func ticks(k: int) -> void:
	for i in k: await get_tree().physics_frame
func vue() -> void:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [dir, nom, n], 0.9); n += 1
	RenderingServer.render_loop_enabled = false
func suite(k: int, pas: int) -> void:
	for i in k: await ticks(pas); await vue()
func pose(o: Vector3, cap: float) -> void:
	Game.input.release_all(); p.teleport(Transform3D(Basis(Vector3.UP, cap), o)); cam.yaw = cap; cam.pitch = -0.1; cam.snap(); await ticks(50)
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); dir = a[1]; DirAccess.make_dir_recursive_absolute(dir)
	RenderingServer.render_loop_enabled = false
	var main: Node = load("res://core/main.tscn").instantiate(); get_tree().root.add_child.call_deferred(main)
	while not Game.missions or not Game.hud._ready_done: await get_tree().process_frame
	Game.missions.new_game(1); Game.missions.abandon(); Game.missions.world._next = 9999.0
	p = Game.player; cam = Game.camera; Game.hud.visible = false; p.freeze(false); p.set_suited(true); Game.input.enabled = true
	Game.city.set_weather(&"clair", 0.0); Game.city.set_time(float(a[2]) if a.size() > 2 else 16.5)
	var o: Vector3 = Game.city.place(&"place_centrale").origin + Vector3(0, 0.1, 8); var inp := Game.input
	# La lumière du ciel se calcule sur une dizaine d'images : sans elles, les premières vues ont une teinte fausse.
	RenderingServer.render_loop_enabled = true
	for i in 16: await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	for s in a.slice(3):
		nom = s; n = 0
		match s:
			"course": await pose(o, 0.6); inp.set_held(&"boost", true); inp.touch_stick = Vector2(0, -1); await ticks(6); await suite(2, 12); inp.touch_stick = Vector2(0.9, -0.3); await suite(2, 10)
			"arret": await pose(o, 0.6); inp.set_held(&"boost", true); inp.touch_stick = Vector2(0, -1); await ticks(70); inp.touch_stick = Vector2.ZERO; await suite(4, 9)
			"demitour": await pose(o, 0.6); inp.touch_stick = Vector2(0, -1); inp.set_held(&"boost", true); await ticks(60); inp.touch_stick = Vector2(0, 1); await suite(4, 9)
			"civil": p.set_suited(false); await pose(o, 0.6); inp.touch_stick = Vector2(0, -1); await ticks(50); inp.touch_stick = Vector2(0.8, -0.5); await suite(4, 9); p.set_suited(true)
			"decollage": await pose(o, 0.6); inp.set_held(&"up", true); await suite(4, 8); inp.set_held(&"up", false)
			"vol", "virage", "pique", "freinage":
				await pose(o + Vector3(0, 70, 0), 1.2); p._take_off(); inp.set_held(&"boost", true); cam.pitch = 0.0; await ticks(100)
				if s == "vol": await suite(4, 12)
				elif s == "virage": inp.touch_stick = Vector2(1, -0.15); await suite(4, 11)
				elif s == "pique": cam.pitch = -0.6; await suite(4, 11)
				else: inp.set_held(&"boost", false); await suite(4, 12)
			"coup": await pose(o, 0.6); cam.yaw = 2.6; cam.snap(); cam.yaw = 2.6; await ticks(20); p.take_hit(Hit.make(9, &"punch", Vector3.BACK.rotated(Vector3.UP, 0.6), p.global_position + Vector3.UP, 4.0, null)); await suite(4, 5)
		inp.release_all(); print("scène ", s)
	get_tree().quit()
