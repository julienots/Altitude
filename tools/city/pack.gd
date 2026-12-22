extends SceneTree
## Transforme les tableaux bruts des outils Python en maillages Godot compressés : base_*.res (toujours chargés) et detail_*.res (à la demande).
const FLAGS := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
func _initialize() -> void:
	var tmp := OS.get_cmdline_user_args()[0]
	var out := "res://city/data/"
	DirAccess.make_dir_recursive_absolute(out)
	var groups := {}
	for file in OS.get_cmdline_user_args().slice(1):
		var idx: Array = JSON.parse_string(FileAccess.get_file_as_string(tmp + "/" + file + ".json"))
		var f := FileAccess.open(tmp + "/" + file + ".bin", FileAccess.READ)
		for e in idx:
			var g: String = e.g
			var key: String; var name: String
			if g.begins_with("d_"): key = "detail_" + g.substr(2); name = e.n
			elif g in ["relief", "voitures", "arbres", "divers"]: key = g; name = e.n
			else: key = "base_" + e.n; name = g
			if not groups.has(key): groups[key] = {}
			groups[key][name] = {"m": build(f, e), "o": Vector3(e.o[0], e.o[1], e.o[2])}
	for d in DirAccess.get_files_at(out):
		var b := d.get_basename()
		if d.ends_with(".res") and (b.begins_with("base_") or b.begins_with("detail_")) and not groups.has(b) and "bat" in OS.get_cmdline_user_args(): DirAccess.remove_absolute(out + d)
	var total := 0
	for key in groups:
		var r := Resource.new(); var o := {}; var m := {}
		if key.begins_with("base_") and ResourceLoader.exists(out + key + ".res"):
			var old: Resource = ResourceLoader.load(out + key + ".res", "", ResourceLoader.CACHE_MODE_IGNORE); m = old.get_meta("m"); o = old.get_meta("o")
		for n in groups[key]: m[n] = groups[key][n].m; o[n] = groups[key][n].o
		r.set_meta("m", m); r.set_meta("o", o)
		ResourceSaver.save(r, out + key + ".res", ResourceSaver.FLAG_COMPRESS)
		total += FileAccess.get_file_as_bytes(out + key + ".res").size()
	print("fichiers ", groups.size(), " octets ", total)
	quit()
func build(f: FileAccess, e: Dictionary) -> ArrayMesh:
	var n := int(e.v); var a := []; a.resize(Mesh.ARRAY_MAX)
	f.seek(int(e.p)); var p := f.get_buffer(n * 12).to_vector3_array()
	f.seek(int(e.nn)); var nr := f.get_buffer(n * 12).to_vector3_array()
	f.seek(int(e.uv)); var uv := f.get_buffer(n * 8).to_vector2_array()
	f.seek(int(e.uv2)); var uv2 := f.get_buffer(n * 8).to_vector2_array()
	f.seek(int(e.c)); var cb := f.get_buffer(n * 4); var c := PackedColorArray(); c.resize(n)
	for i in n: c[i] = Color8(cb[i * 4], cb[i * 4 + 1], cb[i * 4 + 2], cb[i * 4 + 3])
	f.seek(int(e.k)); var k := f.get_buffer(n * 4)
	f.seek(int(e.t)); var t := f.get_buffer(int(e.i) * 4).to_int32_array()
	a[Mesh.ARRAY_VERTEX] = p; a[Mesh.ARRAY_NORMAL] = nr; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_CUSTOM0] = k; a[Mesh.ARRAY_INDEX] = t
	if e.g in ["sol", "m", "ma"] or e.has("deux"): a[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, FLAGS)
	return m
