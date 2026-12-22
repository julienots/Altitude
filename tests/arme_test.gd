extends Node
## Le fusil reste tenu à deux mains : les deux paumes touchent la poignée et le garde-main au repos, en course, en visée et en provocation.
func _ready() -> void:
	var v := Avatar.create(&"voyou_1"); add_child(v); v.porter_arme_longue(); var rates := 0
	for cas in ["repos", "course", "visee", "visee_haute", "taunt", "point", "kick_2"]:
		v.stop_action(); v.aim_weight = 0.0; v.move_velocity = Vector3.ZERO
		if cas == "course": v.move_velocity = -v.global_basis.z * 5.5
		if cas.begins_with("visee"): v.aim_weight = 1.0
		v.aim_target = v.global_position + Vector3(0, 6.0 if cas == "visee_haute" else 1.5, -8)
		if v.has_action(StringName(cas)): v.play(StringName(cas))
		var pire := 0.0
		for i in 50:
			v.avance(1.0 / 60.0, true)
			if i < 25: continue
			var x := v.arme_transform(); var g: Transform3D = v.skeleton.global_transform * v.os_final(v._os[&"LeftHand"])
			pire = maxf(pire, (x * Avatar.Posture.prise_gauche()).origin.distance_to(g.origin))
		var canon := -v.arme_transform().basis.z; var but := (v.aim_target - v.arme_transform().origin).normalized()
		var ok: bool = pire < 0.06 and (not cas.begins_with("visee") or canon.dot(but) > 0.97)
		print("%s  %s : main gauche à %.1f cm du garde-main, canon %.2f" % ["OK   " if ok else "ÉCHEC", cas, pire * 100.0, canon.dot(but)]); rates += int(not ok)
	get_tree().quit(rates)
