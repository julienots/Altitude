extends Node
## Planche de contrôle des accessoires : tools/godot.sh --path . --script tests/run.gd -- res://tools/missions/planche.gd sortie.png
func _ready() -> void:
	var we := WorldEnvironment.new(); we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_SKY; we.environment.sky = Sky.new(); we.environment.sky.sky_material = ProceduralSkyMaterial.new()
	we.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-.8, .7, 0); sun.light_energy = 1.4; add_child(sun)
	var names := []
	for f in DirAccess.get_files_at("res://missions/models"): if f.ends_with(".glb"): names.append(f)
	for i in names.size():
		var n: Node3D = load("res://missions/models/" + names[i]).instantiate()
		var h := Node3D.new(); add_child(h); h.position = Vector3((i % 6 - 2.5) * 2.0, (1.5 - i / 6) * 1.75, 0); h.rotation = Vector3(.35, PI + .6, 0)
		var b := AABB(); var first := true
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var bb: AABB = m.transform * m.get_aabb(); b = bb if first else b.merge(bb); first = false
		h.add_child(n); n.position = -b.get_center(); h.scale = Vector3.ONE * 1.5 / maxf(b.size.length(), .01)
	var c := Camera3D.new(); add_child(c); c.position = Vector3(0, 0, 9.4); c.fov = 45; c.current = true
	for i in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[1])
	get_tree().quit()
