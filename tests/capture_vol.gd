extends Node3D
## Planche des poses de vol, de profil et de dos : tests/run.gd -- res://tests/capture_vol.gd fichier.png
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var l := DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 0.5, 0); l.shadow_enabled = true; add_child(l)
	var w := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.5, 0.58, 0.68); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.7; w.environment = e; add_child(w)
	var av: Array[Avatar] = []; var cas := [[0.0, 0.0, 0.0], [10.0, 0.0, 0.0], [24.0, 0.0, 0.0], [60.0, 0.6, 0.0], [110.0, 1.0, 0.0], [110.0, 1.0, 0.6]]
	for r in 2:
		for i in 6:
			var v := Avatar.create(&"noctis"); add_child(v); v.suit_progress = 1.0; v.mode = Avatar.Mode.FLY; v.position = Vector3(i * 2.6 - 6.5, 2.6 - r * 2.9, 0); v.rotation.y = -PI / 2 if r == 0 else PI + 0.45
			v.boost = cas[i][1]; v.bank = cas[i][2]; v.set_meta(&"v", cas[i][0]); v.set_meta(&"p", v.position); av.append(v)
	var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = 6.2; c.position = Vector3(0, 2.1, -9); c.rotation.y = PI; add_child(c); c.make_current()
	RenderingServer.render_loop_enabled = false
	for k in 150:
		for v in av:
			if float(v.get_meta(&"v")) == 110.0 and v.bank == 0.0: v._vol_t = 7.0   # variante à un bras
			v.move_velocity = -v.global_basis.z * minf(float(v.get_meta(&"v")), k * 1.2); v.position += v.move_velocity / 60.0
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for k in 3:
		for v in av: v.position += v.move_velocity / 60.0
		await get_tree().process_frame
	# Chacun a volé pour de bon ; on remet la rangée devant la caméra sans laisser à la cape le temps de réagir.
	for v in av: v.position = v.get_meta(&"p"); v.process_mode = Node.PROCESS_MODE_DISABLED
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[1]); get_tree().quit()
