extends RefCounted
## Corps mou d'un avatar : cape et cheveux longs (ressorts), pantin physique (créé au premier usage).

const CORPS := [ # os, os suivant, rayon, masse
	[&"Hips", &"Spine", 0.14, 12.0], [&"Chest", &"Neck", 0.15, 20.0], [&"Head", &"", 0.105, 5.0],
	[&"LeftUpperArm", &"LeftLowerArm", 0.05, 2.5], [&"LeftLowerArm", &"LeftHand", 0.042, 2.0], [&"RightUpperArm", &"RightLowerArm", 0.05, 2.5], [&"RightLowerArm", &"RightHand", 0.042, 2.0],
	[&"LeftUpperLeg", &"LeftLowerLeg", 0.075, 8.0], [&"LeftLowerLeg", &"LeftFoot", 0.055, 4.5], [&"RightUpperLeg", &"RightLowerLeg", 0.075, 8.0], [&"RightLowerLeg", &"RightFoot", 0.055, 4.5]]

static func cape(sk: Skeleton3D) -> SpringBoneSimulator3D:
	if sk.find_bone(&"Cape_M0") < 0: return null
	var s := SpringBoneSimulator3D.new(); s.name = "Cape"; sk.add_child(s)
	s.setting_count = 3
	for i in 3:
		var c: String = ["M", "L", "R"][i]
		s.set_root_bone_name(i, "Cape_%s0" % c); s.set_end_bone_name(i, "Cape_%s6" % c)
		s.set_extend_end_bone(i, true); s.set_end_bone_length(i, 0.12); s.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
		s.set_rotation_axis(i, SkeletonModifier3D.ROTATION_AXIS_ALL)
		s.set_radius(i, 0.035); s.set_stiffness(i, 0.42); s.set_drag(i, 0.34); s.set_gravity(i, 1.6); s.set_gravity_direction(i, Vector3.DOWN)
		var raide := Curve.new(); raide.add_point(Vector2(0, 1)); raide.add_point(Vector2(0.35, 0.45)); raide.add_point(Vector2(1, 0.16)); s.set_stiffness_damping_curve(i, raide)
		s.set_enable_all_child_collisions(i, true)
	for c: Array in [[&"LeftUpperLeg", 0.105, 0.46, 0.22], [&"RightUpperLeg", 0.105, 0.46, 0.22], [&"LeftLowerLeg", 0.085, 0.46, 0.2], [&"RightLowerLeg", 0.085, 0.46, 0.2], [&"Hips", 0.15, 0.36, 0.0], [&"UpperChest", 0.17, 0.42, 0.1]]:
		var k := SpringBoneCollisionCapsule3D.new(); s.add_child(k); k.bone_name = c[0]; k.radius = c[1]; k.height = c[2]; k.position_offset = Vector3(0, c[3], 0)
		if c[0] in [&"Hips", &"UpperChest"]: k.rotation_offset = Quaternion(Vector3.BACK, PI * 0.5)
	return s

static func pantin(sk: Skeleton3D) -> PhysicalBoneSimulator3D:
	var p := PhysicalBoneSimulator3D.new(); p.name = "Pantin"; sk.add_child(p); sk.move_child(p, 0)
	for c: Array in CORPS:
		var b := PhysicalBone3D.new(); b.name = "P_" + String(c[0])
		var i := sk.find_bone(c[0]); var l := 0.2
		if c[1] != &"": l = (sk.get_bone_global_rest(sk.find_bone(c[1])).origin - sk.get_bone_global_rest(i).origin).length()
		var f := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = c[2]; cap.height = maxf(l + c[2] * 0.6, c[2] * 2.05); f.shape = cap
		if c[0] == &"Hips": cap.height = 0.34; f.rotation.z = PI * 0.5
		b.add_child(f)
		b.bone_name = c[0]
		b.body_offset = Transform3D(Basis.IDENTITY, Vector3(0, 0.0 if c[0] == &"Hips" else l * 0.5, 0))
		b.joint_offset = Transform3D(Basis.IDENTITY, Vector3(0, 0.0 if c[0] == &"Hips" else -l * 0.5, 0))
		b.mass = c[3]; b.friction = 0.9; b.linear_damp = 0.05; b.angular_damp = 1.6
		b.collision_layer = 0; b.collision_mask = 1 | 2
		if c[0] == &"Hips": b.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
		elif String(c[0]).contains("LowerArm") or String(c[0]).contains("LowerLeg"):
			# Charnière sur l'axe de flexion : genou vers l'arrière, coude vers l'avant.
			b.joint_type = PhysicalBone3D.JOINT_TYPE_HINGE
			b.joint_rotation = Vector3(0, PI * 0.5, 0)
			b.set("joint_constraints/angular_limit_enabled", true)
			var genou := String(c[0]).contains("Leg")
			b.set("joint_constraints/angular_limit_upper", 130.0 if genou else 2.0); b.set("joint_constraints/angular_limit_lower", -2.0 if genou else -135.0)
		else:
			b.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			b.joint_rotation = Vector3(0, 0, PI * 0.5)
			var libre: float = 28.0 if c[0] in [&"Chest", &"Head"] else 62.0
			b.set("joint_constraints/swing_span", libre); b.set("joint_constraints/twist_span", 22.0)
		p.add_child(b)
	p.active = false
	return p
