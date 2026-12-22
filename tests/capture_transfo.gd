extends Node3D
## Planche : transformation avec la teinte demandée. tests/run.gd -- res://tests/capture_transfo.gd sortie.png teinte
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var e := WorldEnvironment.new(); e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.42, 0.47, 0.53)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.7, 0.78, 0.9); e.environment.ambient_light_energy = 0.7
	e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX; add_child(e)
	var l := DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 2.6, 0); l.light_energy = 1.6; add_child(l)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.45, -1.9); cam.fov = 50; add_child(cam); cam.look_at(Vector3(0, 1.3, 0)); cam.make_current()
	var av := Avatar.create(&"noctis"); add_child(av)
	var t := Transformation.new(); add_child(t); t.setup(av); t.instant(false)
	av.teinte_armure(load("res://missions/progress.gd").TINTS[StringName(a[2])].armure)
	for i in 15: await get_tree().process_frame
	t.toggle(true)
	var out: Array[Image] = []
	print("départ ", Time.get_ticks_msec())
	for n in ([8, 14, 12, 12, 14, 30] if a.size() < 4 else [10, 2, 2, 60, 2, 2]):
		for i in n: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		print(Time.get_ticks_msec())
		out.append(get_viewport().get_texture().get_image())
	var w := out[0].get_width(); var h := out[0].get_height()
	var b := Image.create(w * 3, h * 2, false, Image.FORMAT_RGB8)
	for i in 6: out[i].convert(Image.FORMAT_RGB8); b.blit_rect(out[i], Rect2i(0, 0, w, h), Vector2i(i % 3 * w, i / 3 * h))
	b.save_png(a[1]); get_tree().quit()
