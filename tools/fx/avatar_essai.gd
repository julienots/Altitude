extends Avatar
## Avatar du banc d'essai : Noctis et le civil 1.14 sur un seul squelette, posés à la main (course, chute, bras au sternum).
var sk: Skeleton3D
var pose: StringName = &"debout"
var phase := 0.0
var figer := false
var _act: StringName = &""

static func batir() -> Avatar:
	var a: Avatar = load("res://tools/fx/avatar_essai.gd").new()
	a.look = &"noctis"
	a._construire()
	return a

func _charger(f: String) -> Node3D:
	var d := GLTFDocument.new()
	var e := GLTFState.new()
	d.append_from_file(ProjectSettings.globalize_path("res://source/" + f), e)
	return d.generate_scene(e)

func _construire() -> void:
	var n := _charger("noctis_1_14.glb")
	add_child(n)
	n.rotation.y = PI          # le modèle regarde +Z, l'avatar -Z
	sk = n.find_children("*", "Skeleton3D", true, false)[0]
	for m in n.find_children("*", "MeshInstance3D", true, false):
		suit_meshes.append(m)
		for i in m.mesh.get_surface_count(): (m.get_active_material(i) as StandardMaterial3D).vertex_color_use_as_albedo = true
	var c := _charger("civil_1_14.glb")
	for m: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
		var skin := m.skin
		m.owner = null
		m.get_parent().remove_child(m)
		sk.add_child(m)
		m.skeleton = NodePath("..")
		m.skin = skin
		(m.get_active_material(0) as StandardMaterial3D).vertex_color_use_as_albedo = true
		civil_meshes.append(m)
		m.visible = false
	c.queue_free()

func has_action(_a: StringName) -> bool: return true
func play(a: StringName, _s := 1.0, _b := 0.12) -> float:
	_act = a
	return 1.0
func current_action() -> StringName: return _act
func stop_action(_b := 0.2) -> void: _act = &""

func _plier(n: String, e: Vector3) -> void:
	var i := sk.find_bone(n)
	sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion.from_euler(e))

func viser(n: String, enfant: String, dir: Vector3) -> void:
	# oriente un os pour que son enfant parte dans la direction donnée (espace du squelette)
	var i := sk.find_bone(n)
	var j := sk.find_bone(enfant)
	var g := sk.get_bone_global_pose(i)
	var d := (sk.get_bone_global_pose(j).origin - g.origin).normalized()
	var q := Quaternion(d, dir.normalized())
	var b := Basis(q) * g.basis
	var p := sk.get_bone_global_pose(sk.get_bone_parent(i)).basis
	sk.set_bone_pose_rotation(i, (p.inverse() * b).get_rotation_quaternion())

func _process(dt: float) -> void:
	if not figer: phase += dt
	for i in sk.get_bone_count(): sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion())
	var t := phase * 9.0
	match pose:
		&"course":
			for c in [["L", 0.0], ["R", PI]]:
				var s := sin(t + c[1])
				viser("Thigh" + c[0], "Knee" + c[0], Vector3(0, -1, 0.75 * s + 0.15))
				viser("Knee" + c[0], "Foot" + c[0], Vector3(0, -1, 0.75 * s + 0.15 - 0.9 * (0.6 + 0.5 * cos(t + c[1]))))
				var x := 0.18 if c[0] == "L" else -0.18
				viser("Arm" + c[0], "Elbow" + c[0], Vector3(x, -1, -0.8 * s))
				viser("Elbow" + c[0], "Wrist" + c[0], Vector3(-x, -0.25, -0.8 * s + 1.0))
			_plier("Spine", Vector3(0.18, 0, 0))
		&"chute", &"vol":
			for c in [["L", 1.0], ["R", -1.0]]:
				viser("Arm" + c[0], "Elbow" + c[0], Vector3(c[1] * 0.9, 0.35 + 0.1 * sin(t), -0.1))
				viser("Elbow" + c[0], "Wrist" + c[0], Vector3(c[1] * 0.5, 0.7, 0.3))
				viser("Thigh" + c[0], "Knee" + c[0], Vector3(c[1] * 0.25, -1, 0.35 * c[1] + 0.2))
				viser("Knee" + c[0], "Foot" + c[0], Vector3(0, -0.7, -0.6))
		&"tir", &"onde":
			for c in [["L", 1.0], ["R", -1.0]]:
				viser("Arm" + c[0], "Elbow" + c[0], Vector3(c[1] * 0.12, -0.18, 1))
				viser("Elbow" + c[0], "Wrist" + c[0], Vector3(-c[1] * 0.12, 0.08, 1))
			viser("ThighR", "KneeR", Vector3(-0.1, -1, 0.35)); viser("KneeR", "FootR", Vector3(0, -1, -0.25)); viser("ThighL", "KneeL", Vector3(0.15, -1, -0.3))
		&"tk":
			for c in [["L", 1.0], ["R", -1.0]]:
				viser("Arm" + c[0], "Elbow" + c[0], Vector3(c[1] * 0.8, -0.2, 0.6)); viser("Elbow" + c[0], "Wrist" + c[0], Vector3(c[1] * 0.25, 0.8, 0.7))
	if _act == &"transform":
		viser("ArmR", "ElbowR", Vector3(-0.35, -0.85, 0.35)); viser("ElbowR", "WristR", Vector3(0.75, 0.55, 0.45))

func anchor_transform(n: StringName) -> Transform3D:
	var o: String = {&"hand_l": "WristL", &"hand_r": "WristR", &"head": "Head", &"chest": "Chest", &"hips": "Hips", &"foot_l": "FootL", &"foot_r": "FootR"}.get(n, "Chest")
	var t := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(o))
	if o.begins_with("Wrist"): t.origin = t * Vector3(0, -0.1, 0.01)
	if o == "Head": t.origin += Vector3.UP * 0.1
	return t
