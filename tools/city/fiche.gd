extends SceneTree
## Réunit les fiches JSON et les collisions du sol dans city/data/ville.res (les .json ne sont pas exportés dans l'APK).
func _initialize() -> void:
	var tmp := OS.get_cmdline_user_args()[0]; var d := {}
	d.batiments = JSON.parse_string(FileAccess.get_file_as_string(tmp + "/bat_info.json"))
	for b in d.batiments: b.erase("foot"); b.erase("tri"); b.erase("style")
	for k in ["graphe", "lieux", "mobilier"]: if FileAccess.file_exists(tmp + "/%s.json" % k): d[k] = JSON.parse_string(FileAccess.get_file_as_string(tmp + "/%s.json" % k))
	var t: Array = JSON.parse_string(FileAccess.get_file_as_string(tmp + "/teintes.json")); d.teintes = []
	for c in t: d.teintes.append(Vector3(c[0], c[1], c[2]))
	d.bases = []
	for f in DirAccess.get_files_at("res://city/data"): if f.begins_with("base_"): d.bases.append(f)
	d.sol_collision = []
	var f := FileAccess.open(tmp + "/collision.bin", FileAccess.READ)
	while f and f.get_position() < f.get_length(): var n := f.get_32(); d.sol_collision.append(f.get_buffer(n * 12).to_vector3_array())
	var r := Resource.new(); r.set_meta("d", d); ResourceSaver.save(r, "res://city/data/ville.res", ResourceSaver.FLAG_COMPRESS)
	print("fiche ", FileAccess.get_file_as_bytes("res://city/data/ville.res").size(), " bâtiments ", d.batiments.size(), " bases ", d.bases.size()); quit()
