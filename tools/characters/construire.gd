extends SceneTree
## Assemble les ressources Godot à partir des fichiers produits par personnages.py et mouvements.py.
## Usage : godot --headless --path . --script tools/characters/construire.gd -- dossier_intermédiaire [look…|mouvements]
var bin: PackedByteArray
func f32(a: Array) -> PackedFloat32Array: return bin.slice(a[0], a[0] + a[1] * 4).to_float32_array()
func i32(a: Array) -> PackedInt32Array: return bin.slice(a[0], a[0] + a[1] * 4).to_int32_array()
func v3(a: Array) -> PackedVector3Array:
	var f := f32(a); var o := PackedVector3Array(); o.resize(f.size() / 3)
	for i in o.size(): o[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return o
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var args := OS.get_cmdline_user_args(); var dir := args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://characters/looks"))
	for w in args.slice(1):
		if w == "mouvements": mouvements(dir)
		else: look(dir, w)
	quit()
func look(dir: String, nom: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/" + nom + ".json"))
	bin = FileAccess.get_file_as_bytes(dir + "/" + nom + ".bin")
	var sk := Skeleton3D.new(); sk.name = "Squelette"
	for b in d.squelette:
		var i := sk.add_bone(b.nom)
		sk.set_bone_parent(i, int(b.parent))
		sk.set_bone_rest(i, Transform3D(Basis(Quaternion(b.q[0], b.q[1], b.q[2], b.q[3]).normalized()), Vector3(b.t[0], b.t[1], b.t[2])))
	sk.reset_bone_poses()
	sk.motion_scale = d.echelle
	for k in d.meta: sk.set_meta(k, d.meta[k])
	var mats := {}
	for m in d.materiaux: mats[m] = materiau(d.materiaux[m])
	for M in d.maillages:
		var am := ArrayMesh.new()
		for f in M.formes: am.add_blend_shape(f)
		if M.formes.size(): am.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED   # les formes sont des positions complètes, pas des écarts
		for s in M.surfaces:
			var a := []; a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = v3(s.v); a[Mesh.ARRAY_NORMAL] = v3(s.no); a[Mesh.ARRAY_TANGENT] = f32(s.ta)
			var uf := f32(s.uv); var uv := PackedVector2Array(); uv.resize(s.n)
			var cf := f32(s.co); var co := PackedColorArray(); co.resize(s.n)
			for i in int(s.n):
				uv[i] = Vector2(uf[i * 2], uf[i * 2 + 1]); co[i] = Color(cf[i * 4], cf[i * 4 + 1], cf[i * 4 + 2], cf[i * 4 + 3])
			a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_COLOR] = co
			a[Mesh.ARRAY_BONES] = i32(s.os); a[Mesh.ARRAY_WEIGHTS] = f32(s.po); a[Mesh.ARRAY_INDEX] = i32(s.t)
			var flags := 0
			if s.has("repos"):
				a[Mesh.ARRAY_CUSTOM0] = f32(s.repos); flags = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			var formes: Array[Array] = []
			for g in s.formes:
				var bs := []; bs.resize(Mesh.ARRAY_MAX)
				bs[Mesh.ARRAY_VERTEX] = v3(g[0]); bs[Mesh.ARRAY_NORMAL] = v3(g[1]); bs[Mesh.ARRAY_TANGENT] = a[Mesh.ARRAY_TANGENT]
				formes.append(bs)
			while formes.size() < M.formes.size():
				var bs := []; bs.resize(Mesh.ARRAY_MAX); bs[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX]; bs[Mesh.ARRAY_NORMAL] = a[Mesh.ARRAY_NORMAL]; bs[Mesh.ARRAY_TANGENT] = a[Mesh.ARRAY_TANGENT]; formes.append(bs)
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, formes, {}, flags)
			am.surface_set_material(am.get_surface_count() - 1, mats[s.mat]); am.surface_set_name(am.get_surface_count() - 1, s.mat)
		var peau := Skin.new(); var bd := f32(M.bind)
		for i: int in M.os.size():
			var o: int = i * 12
			peau.add_named_bind(M.os[i], Transform3D(Basis(Vector3(bd[o], bd[o + 4], bd[o + 8]), Vector3(bd[o + 1], bd[o + 5], bd[o + 9]), Vector3(bd[o + 2], bd[o + 6], bd[o + 10])), Vector3(bd[o + 3], bd[o + 7], bd[o + 11])))
		var mi := MeshInstance3D.new(); mi.name = M.nom; mi.mesh = am; mi.skin = peau; mi.set_meta("lod", int(M.lod))
		mi.layers = 1
		sk.add_child(mi); mi.owner = sk; mi.skeleton = NodePath("..")
	var ps := PackedScene.new(); ps.pack(sk)
	var e := ResourceSaver.save(ps, "res://characters/looks/%s.scn" % nom, ResourceSaver.FLAG_COMPRESS)
	print("look ", nom, " ", error_string(e)); sk.free()
func materiau(m: Dictionary) -> Material:
	var s := ShaderMaterial.new(); s.shader = load("res://characters/shaders/%s.gdshader" % m.shader)
	for k in m.textures:
		var t := load(m.textures[k])
		if t == null: printerr("texture absente ", m.textures[k])
		s.set_shader_parameter(k, t)
	for k in m.get("valeurs", {}):
		var v = m.valeurs[k]
		if v is Array: v = Color(v[0], v[1], v[2]) if v.size() == 3 else Color(v[0], v[1], v[2], v[3])
		s.set_shader_parameter(k, v)
	return s
func mouvements(dir: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/mouvements.json"))
	bin = FileAccess.get_file_as_bytes(dir + "/mouvements.bin")
	var lib := AnimationLibrary.new()
	for c in d.clips:
		var an := Animation.new(); an.length = c.duree; an.loop_mode = Animation.LOOP_LINEAR if c.boucle else Animation.LOOP_NONE; an.step = 1.0 / 30.0
		var q := f32(c.q); var h := f32(c.h); var n := int(c.n); var no: int = d.os.size()
		var t := an.add_track(Animation.TYPE_POSITION_3D); an.track_set_path(t, NodePath("%GeneralSkeleton:Hips".replace("%GeneralSkeleton", "Squelette")))
		for k in n: an.position_track_insert_key(t, c.duree * k / float(n - 1), Vector3(h[k * 3], h[k * 3 + 1], h[k * 3 + 2]))
		for b in no:
			t = an.add_track(Animation.TYPE_ROTATION_3D); an.track_set_path(t, NodePath("Squelette:" + d.os[b]))
			var last := Quaternion(); var pend := false
			for k in n:
				var o: int = (k * no + b) * 4
				an.rotation_track_insert_key(t, c.duree * k / float(n - 1), Quaternion(q[o], q[o + 1], q[o + 2], q[o + 3]).normalized())
		an.optimize(0.0015, 0.0025, 3)
		for k in c.meta: an.set_meta(k, c.meta[k])
		lib.add_animation(c.nom, an)
	print("mouvements ", d.clips.size(), " ", error_string(ResourceSaver.save(lib, "res://characters/mouvements.res", ResourceSaver.FLAG_COMPRESS)))
