extends Node
## Coût processeur du jeu entier, sans rendu : tests/run.gd -- res://tests/mesure_cpu.gd (médiane, 95e centile et pire image, en ms).
func _ready() -> void:
	var main: Node = load("res://core/main.tscn").instantiate(); get_tree().root.add_child.call_deferred(main)
	while not Game.missions or not Game.hud._ready_done: await get_tree().process_frame
	var m := Game.missions; m.new_game(1); m.abandon(); m.progress.done[&"prologue"] = 1; m._apply_progress(); Game.hud.menus.close(); Game.city.set_time(17.0)
	var p := Game.player; p.set_suited(true); m.place_player(&"place_centrale")
	for cas in ["immobile", "course", "vol", "vol rapide", "combat"]:
		Game.input.release_all()
		if cas == "course" or cas.begins_with("vol"): Game.input.touch_stick = Vector2(0, -1)
		if cas == "vol": p._take_off(); p.velocity.y = 12.0
		if cas == "vol rapide": Game.input.set_held(&"boost", true); Game.camera.pitch = 0.12
		if cas == "combat":
			m.place_player(&"place_centrale")
			for i in 5: var e: Enemy = load("res://missions/enemy.gd").new(); e.configure([&"soldat", &"voyou"][i % 2], {}); e.position = p.global_position + Vector3(sin(i * 1.2) * 6, 0.1, cos(i * 1.2) * 6); m.add_child(e); e.alert.call_deferred(Vector3.INF, false)
		for i in 60: await get_tree().process_frame
		var a: Array[float] = []; var b: Array[float] = []; var t0 := Time.get_ticks_usec(); var tot: Array[float] = []
		for i in 300:
			await get_tree().process_frame
			p.health = 100.0
			if cas == "combat" and i % 14 == 0: Game.input.set_held(&"attack", i % 28 == 0)
			a.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0); b.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
			var t := Time.get_ticks_usec(); tot.append((t - t0) / 1000.0); t0 = t
		a.sort(); b.sort(); tot.sort()
		print("%-11s image %.1f / %.1f / %.1f   process %.1f / %.1f   physique %.1f / %.1f   nœuds %d" % [cas, tot[150], tot[285], tot[299], a[150], a[285], b[150], b[285], Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	get_tree().quit()
