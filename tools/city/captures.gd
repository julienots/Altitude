extends Node
## Captures de contrôle : tools/godot.sh --path . --script tests/run.gd -- res://tools/city/captures.gd DOSSIER vue…
## Une vue : nom:x,y,z,cap°,tangage°,heure[,météo[,focale]]. Affiche draw calls et triangles de chaque image.
func _ready() -> void: run.call_deferred()
func run() -> void:
	var a := OS.get_cmdline_user_args(); var out: String = a[1]
	var t := Time.get_ticks_msec(); var city: Node3D = load("res://city/city.gd").new(); get_tree().root.add_child(city); await city.setup(); city.day_minutes = 0.0
	print("chargement ms ", Time.get_ticks_msec() - t)
	var cam := Camera3D.new(); cam.far = 6000.0; cam.near = 0.1; add_child(cam); cam.make_current()
	for v in a.slice(2):
		var n: String = v.get_slice(":", 0); var q: PackedStringArray = v.get_slice(":", 1).split(",")
		var p := Vector3(float(q[0]), float(q[1]), float(q[2]))
		if p.y <= 0.0: p.y = city.floor_height(Vector3(p.x, 60, p.z)) - p.y      # hauteur négative : au-dessus du sol
		cam.position = p; cam.rotation = Vector3(deg_to_rad(float(q[4])), deg_to_rad(float(q[3])), 0); cam.fov = float(q[7]) if q.size() > 7 else 65.0
		city.set_time(float(q[5])); city.set_weather(StringName(q[6]) if q.size() > 6 and q[6] != "" else &"clair", 0.0)
		for i in 12: city.update_focus(p, Vector3.ZERO); city.sectors.update(p, 1.0, i < 3); await get_tree().process_frame
		var s := RenderingServer
		print("%s  appels %d  tri %d  objets %d  détail %d" % [n, s.get_rendering_info(s.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), s.get_rendering_info(s.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), s.get_rendering_info(s.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), city.sectors.shown_count()])
		get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
	for z in city.passants.gens.slice(0, 6): print("passant ", z.pos)
	get_tree().quit()
