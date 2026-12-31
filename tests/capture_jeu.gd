extends Node
## Vues réelles du jeu : tests/run.gd -- res://tests/capture_jeu.gd dossier lieu[:x:y:z[:cap[:tangage]]] … (suffixes : heure=20.5, civil, vol, hud, pluie)
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false      # rendu logiciel : inutile de dessiner le chargement
	var main: Node = load("res://core/main.tscn").instantiate(); get_tree().root.add_child.call_deferred(main)
	while not Game.missions or not Game.hud._ready_done: await get_tree().process_frame
	print("chargé ", Time.get_ticks_msec())
	if a.size() < 3: get_tree().quit(); return
	Game.missions.new_game(1); Game.missions.abandon()
	var p := Game.player; var cam: HeroCamera = Game.camera
	var regule := false; var fly := false; p.set_suited(true); Game.hud.visible = false
	for w in a.slice(2):
		if w.begins_with("heure="): Game.city.set_time(float(w.trim_prefix("heure="))); continue
		if w == "regule": regule = true; continue
		if w.begins_with("rue="):      # rue=x,z : trottoir le plus proche, face à la rue
			var c := w.trim_prefix("rue=").split(","); var q0 := Vector3(float(c[0]), 6.0, float(c[1])); seed(int(c[2]) if c.size() > 2 else 7); var pt: Vector3 = Game.city.random_street_point(q0, 0.0, 30.0)
			var au_loin: Vector3 = Game.city.random_street_point(pt, 40.0, 80.0); var l: PackedVector3Array = Game.city.path_on_sidewalks(pt, au_loin); var v := (l[mini(2, l.size() - 1)] - pt) if l.size() > 1 else au_loin - pt
			await vue(a[1], "rue_%s_%s%s" % ["_".join(c).replace("-", "m"), "regule" if regule else "libre", ""], pt, atan2(-v.x, -v.z), -0.06, regule); continue
		match w:
			"civil": p.set_suited(false); continue
			"armure": p.set_suited(true); continue
			"pluie": Game.city.set_weather(&"pluie", 0.0); continue
			"clair": Game.city.set_weather(&"clair", 0.0); continue
			"hud": Game.missions.state = Game.missions.State.PLAY; Game.hud.menus.close(); Game.hud.visible = true; continue
			"menu": Game.hud.visible = true; continue
			"vol": fly = true; continue
			"sol": fly = false; continue
		var q := w.split(":"); var t: Transform3D = Game.city.place(StringName(q[0]))
		var o := Vector3(float(q[1]), float(q[2]), float(q[3])) if q.size() > 3 else Vector3.ZERO
		var pos := t * o
		if not fly: pos.y = Game.city.floor_height(pos + Vector3.UP * 3.0) + 0.05
		p.freeze(false); p.teleport(Transform3D(t.basis, pos))
		if fly: p._take_off(); p.global_position = pos; p.velocity = Vector3.ZERO
		cam.yaw = t.basis.get_euler().y + (float(q[4]) if q.size() > 4 else 0.0); cam.pitch = float(q[5]) if q.size() > 5 else -0.08
		p.heading = cam.yaw; cam._focus = pos + Vector3.UP * 1.5
		await image(a[1], "%s_%s" % [q[0], "_".join(q.slice(1)).replace("-", "m") if q.size() > 1 else "0"], regule)
	get_tree().quit()

func vue(dossier: String, nom: String, pos: Vector3, cap: float, tangage: float, regule: bool) -> void:
	var p := Game.player; p.freeze(false); p.teleport(Transform3D(Basis(Vector3.UP, cap), Vector3(pos.x, Game.city.floor_height(pos + Vector3.UP * 3.0) + 0.05, pos.z)))
	Game.camera.yaw = cap; Game.camera.pitch = tangage
	await image(dossier, nom, regule)

func image(dossier: String, nom: String, regule: bool) -> void:
	var p := Game.player
	RenderingServer.render_loop_enabled = false
	for i in 60: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 14: await get_tree().process_frame      # la lumière du ciel se cale en une dizaine d'images
	if regule:
		# Le régulateur de core/frame_budget.gd, accéléré : un pas par image dessinée au lieu d'un toutes les 0,4 s.
		for b in Game.player.get_parent().get_children():
			if b.has_method(&"_triangles"):
				for i in 12:
					b._triangles(); Game.city.sectors.update(p.global_position, 0.5); await get_tree().process_frame
		print("serrage ", Game.city.sectors.serrage)
	await RenderingServer.frame_post_draw
	var n := "%s/%s.jpg" % [dossier, nom]
	get_viewport().get_texture().get_image().save_jpg(n, 0.9)
	var v := get_viewport().get_viewport_rid()
	print(n, " joueur ", p.global_position.snappedf(0.1), " cap ", snappedf(Game.camera.yaw, 0.01), " sol ", p.is_on_floor(), " appels ", RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), "+", RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), " tri ", RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), " t ", Time.get_ticks_msec())
