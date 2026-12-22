extends Node3D
## Planche de la prise à deux mains : tests/run.gd -- res://tests/capture_arme.gd fichier.png
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var l := DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 0.5, 0); l.shadow_enabled = true; add_child(l)
	var w := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.42, 0.45, 0.5); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.6; w.environment = e; add_child(w)
	var av: Array[Avatar] = []; var ar: Array[Node3D] = []
	for i in 6:
		var v := Avatar.create(&"garde"); add_child(v); v.position = Vector3(i * 1.25 - 3.1, 0, 0); v.rotation.y = [0.5, -PI / 2, 0.5, -PI / 2, 0.6, -PI / 2][i]; v.porter_arme_longue(); av.append(v)
		var m: Node3D = load("res://missions/models.gd").make("fusil"); add_child(m); ar.append(m)
		if i in [2, 3]: v.aim_weight = 1.0
		if i == 4: v.move_velocity = v.global_basis.z * -4.0 if false else Vector3(sin(v.rotation.y), 0, cos(v.rotation.y)) * -4.0
		if i == 5: v.aim_weight = 1.0
	var c := Camera3D.new(); c.fov = 32; c.position = Vector3(0, 1.25, -7.2); c.rotation.y = PI; add_child(c); c.make_current()
	for k in 60:
		for i in 6:
			var v := av[i]; var av_dir := -v.global_basis.z
			v.aim_target = v.global_position + Vector3(0, 1.45 + (4.0 if i == 5 else 0.0), 0) + av_dir * 10.0
			ar[i].global_transform = v.arme_transform()
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[1]); get_tree().quit()
