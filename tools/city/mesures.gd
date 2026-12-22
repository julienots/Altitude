extends Node
## Répartition des triangles et des appels de dessin par famille, pour une vue donnée : … tests/run.gd -- res://tools/city/mesures.gd x,y,z,cap,tangage,heure …
func _ready() -> void: run.call_deferred()
func mes() -> Vector2i:
	for i in 3: await get_tree().process_frame
	return Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
func run() -> void:
	get_window().size = Vector2i(320, 180); var city: Node3D = load("res://city/city.gd").new(); get_tree().root.add_child(city); await city.setup(); city.day_minutes = 0.0
	var cam := Camera3D.new(); cam.far = 6000.0; cam.fov = 65.0; add_child(cam); cam.make_current()
	for v in OS.get_cmdline_user_args().slice(1):
		var q: PackedStringArray = v.split(","); var p := Vector3(float(q[0]), float(q[1]), float(q[2])); cam.position = p; cam.rotation = Vector3(deg_to_rad(float(q[4])), deg_to_rad(float(q[3])), 0); city.set_time(float(q[5]))
		for i in 45: city.update_focus(p, Vector3.ZERO); city.sectors.update(p, 1.0, i < 3); await get_tree().process_frame
		city.trafic.actif = false; city.passants.actif = false; var tot := await mes(); print("vue ", v, " : ", tot)
		var fam := {}
		var add := func(k: String, n: Node3D) -> void: if n and n.visible: fam.get_or_add(k, []).append(n)
		for s in city.sectors._masses.values(): for k in s: add.call(k, s[k])
		for n in city.sectors.get_children():
			if n is MeshInstance3D and n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: add.call("ombres masse", n)
		for s in city.sectors._shown.values(): for n in s.n: add.call("detail", n)
		for n in city.decor.get_children(): if n is MultiMeshInstance3D: add.call("arbres loin" if n.material_override == city.sectors.mats.arbre_loin else ("arbres" if n.material_override == city.sectors.mats.arbre else "mobilier"), n)
		for n in city.trafic.get_children(): if n is MultiMeshInstance3D: add.call("autos", n)
		for n in city.passants.get_children(): add.call("passants", n)
		add.call("mer", city.sea)
		for k in fam:
			for n in fam[k]: n.visible = false
			var m := await mes(); print("   %-14s tri %7d  appels %4d" % [k, tot.x - m.x, tot.y - m.y])
			for n in fam[k]: n.visible = true
		city.sky.sun.shadow_enabled = false; var z := await mes(); print("   %-14s tri %7d  appels %4d" % ["(ombres)", tot.x - z.x, tot.y - z.y]); city.sky.sun.shadow_enabled = true; city.trafic.actif = true; city.passants.actif = true
	get_tree().quit()
