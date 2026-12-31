extends Node
## D'où viennent les triangles d'une vue : chaque groupe est masqué à son tour.
## tools/godot.sh … -- res://tests/triangles.gd x,y,z,cap|rue=x,z,tirage [serrage]
func compte() -> Vector2i:
	for i in 3: await RenderingServer.frame_post_draw
	return Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var main: Node = load("res://core/main.tscn").instantiate(); get_tree().root.add_child.call_deferred(main)
	while not Game.missions or not Game.hud._ready_done: await get_tree().process_frame
	Game.missions.new_game(1); Game.missions.abandon(); Game.missions.world._next = 9999.0
	var p := Game.player; Game.hud.visible = false; p.freeze(false); p.set_suited(true); Game.city.set_weather(&"clair", 0.0); Game.city.set_time(15.0)
	var a := OS.get_cmdline_user_args(); var c := a[1].trim_prefix("rue=").split(",")
	if a[1].begins_with("rue="):      # même point et même direction que tests/capture_jeu.gd
		seed(int(c[2])); var pt: Vector3 = Game.city.random_street_point(Vector3(float(c[0]), 6.0, float(c[1])), 0.0, 30.0); var au_loin: Vector3 = Game.city.random_street_point(pt, 40.0, 80.0)
		var l0: PackedVector3Array = Game.city.path_on_sidewalks(pt, au_loin); var v0 := l0[mini(2, l0.size() - 1)] - pt
		c = PackedStringArray([str(pt.x), str(pt.y + 0.1), str(pt.z), str(atan2(-v0.x, -v0.z))]); print("vue ", c)
	Game.city.sectors.serrage = float(a[2]) if a.size() > 2 else 1.0
	p.teleport(Transform3D(Basis(Vector3.UP, float(c[3])), Vector3(float(c[0]), float(c[1]), float(c[2])))); Game.camera.yaw = float(c[3]); Game.camera.pitch = -0.06; Game.camera.snap()
	get_viewport().scaling_3d_scale = 0.3
	for i in 90: await get_tree().process_frame
	get_tree().paused = true; RenderingServer.render_loop_enabled = true
	var tout := await compte(); print("total ", tout.x, " triangles, ", tout.y, " appels, serrage ", Game.city.sectors.serrage)
	Game.city.sky.sun.shadow_enabled = false; var o := await compte(); print("  %7d  %4d  ombres du soleil" % [tout.x - o.x, tout.y - o.y]); Game.city.sky.sun.shadow_enabled = true
	var l := []; var pile: Array = [Game.city, p, Game.fx, Game.missions]; var groupes := {}
	while pile:
		var n: Node = pile.pop_back()
		if n is GeometryInstance3D and n.is_visible_in_tree():
			var m: Mesh = n.mesh if n is MeshInstance3D else (n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null)
			var mat: Material = n.material_override; if mat == null and m and m.get_surface_count(): mat = m.surface_get_material(0)
			var k := "%s %s" % [n.get_parent().get_script().resource_path.get_file() if n.get_parent().get_script() else n.get_parent().name, mat.shader.resource_path.get_file() if mat is ShaderMaterial and mat.shader else "standard"]
			if not groupes.has(k): groupes[k] = []
			groupes[k].append(n)
		pile.append_array(n.get_children())
	for k in groupes:
		for n in groupes[k]: n.visible = false
		var v := await compte(); l.append([tout.x - v.x, tout.y - v.y, k, groupes[k].size()])
		for n in groupes[k]: n.visible = true
	l.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for x in l.slice(0, 14): print("  %7d  %4d  %s (%d)" % x)
	get_tree().quit()
