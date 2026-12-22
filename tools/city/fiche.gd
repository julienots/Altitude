extends SceneTree
## Réunit les fiches JSON et les collisions du sol dans city/data/ville.res (les .json ne sont pas exportés dans l'APK).
func _initialize() -> void:
	var tmp := OS.get_cmdline_user_args()[0]; var d := {}
	d.batiments = JSON.parse_string(FileAccess.get_file_as_string(tmp + "/bat_info.json"))
	for b in d.batiments: b.verre = b.style in ["rideau", "lames", "grille", "bande"]; b.erase("foot"); b.erase("tri"); b.erase("style")
	for k in ["graphe", "lieux", "mobilier", "projecteurs"]: if FileAccess.file_exists(tmp + "/%s.json" % k): d[k] = JSON.parse_string(FileAccess.get_file_as_string(tmp + "/%s.json" % k))
	d.mobilier = _mobilier(d.mobilier); d.reseau = _reseau(JSON.parse_string(FileAccess.get_file_as_string(tmp + "/reseau.json")))
	d.foret = PackedFloat32Array(JSON.parse_string(FileAccess.get_file_as_string(tmp + "/foret.json"))); d.arbres_dim = JSON.parse_string(FileAccess.get_file_as_string(tmp + "/arbres_dim.json")); d.voitures_dim = JSON.parse_string(FileAccess.get_file_as_string(tmp + "/voitures_dim.json"))
	var t: Array = JSON.parse_string(FileAccess.get_file_as_string(tmp + "/teintes.json")); d.teintes = []
	for c in t: d.teintes.append(Vector3(c[0], c[1], c[2]))
	d.surfaces = FileAccess.get_file_as_bytes(tmp + "/surfaces.bin")
	d.bases = []
	for f in DirAccess.get_files_at("res://city/data"): if f.begins_with("base_"): d.bases.append(f)
	d.sol_collision = []
	var f := FileAccess.open(tmp + "/collision.bin", FileAccess.READ)
	while f and f.get_position() < f.get_length(): var n := f.get_32(); d.sol_collision.append(f.get_buffer(n * 12).to_vector3_array())
	var r := Resource.new(); var b := var_to_bytes(d); r.set_meta("z", b.compress(FileAccess.COMPRESSION_ZSTD)); r.set_meta("n", b.size()); ResourceSaver.save(r, "res://city/data/ville.res")
	print("fiche ", FileAccess.get_file_as_bytes("res://city/data/ville.res").size(), " bâtiments ", d.batiments.size(), " bases ", d.bases.size()); quit()

## Mobilier regroupé par type : (x, y, z, lacet, échelle, couleur) par objet.
func _mobilier(l: Array) -> Dictionary:
	var o := {}; var feux := []
	for i in l:
		var k: String = i.t + (str(int(i.g)) if i.has("g") and i.t in ["terrasse", "panneau", "mupi"] else "")
		if i.t == "voiture": k = "voiture"
		if i.t == "feu": feux.append(PackedFloat32Array([i.x, i.y, i.z, i.r, i.arete, i.bout])); 
		if not o.has(k): o[k] = PackedFloat32Array()
		o[k].append_array([i.x, i.y, i.z, i.r, i.s, i.get("c", 0) + 100 * (i.get("g", 0) if i.t == "voiture" else 0)])
	return {"o": o, "feux": feux}
func _v3(a: Array) -> PackedVector3Array:
	var o := PackedVector3Array(); o.resize(a.size() / 3)
	for i in o.size(): o[i] = Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2])
	return o
func _reseau(r: Dictionary) -> Dictionary:
	for c in r.chemins: c.p = _v3(c.p); c.v = PackedFloat32Array(c.v); c.suite = PackedInt32Array(c.suite); c.conf = PackedInt32Array(c.conf)
	return {"chemins": r.chemins, "phases": r.phases, "pn": _v3(r.pn), "pl": PackedInt32Array(r.pl)}
