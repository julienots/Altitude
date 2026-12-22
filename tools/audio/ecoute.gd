extends SceneTree
## Enregistre ce que le jeu envoie réellement au haut-parleur pendant une scène type, pour l'examiner en spectrogramme.
## godot --headless --path . --script res://tools/audio/ecoute.gd -- /chemin/sortie.wav

var sound: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	sound = root.get_node("Sound")
	var world := Node3D.new()
	root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.make_current()
	while sound.ready_ratio() < 1.0:
		await process_frame
	var rec := AudioEffectRecord.new()
	rec.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0, rec)     # après le limiteur
	await process_frame
	rec.set_recording_active(true)
	var scene := [
		[0.0, func() -> void: sound.ambience({hour = 14.0, altitude = 2.0, district = "Vieux-Port", rain = 0.0})],
		[0.5, func() -> void: sound.music(&"calme")],
		[20.0, func() -> void: sound.music(&"combat")],
		[33.0, func() -> void: sound.at(&"explosion_proche", Vector3(8, 0, -4))],
		[34.0, func() -> void: sound.at(&"mur_du_son", Vector3(2, 0, -2))],
		[36.0, func() -> void: sound.music(&"calme")],
		[44.0, func() -> void: rec.set_recording_active(false)],
	]
	var start := Time.get_ticks_msec()
	var i := 0
	var step := 0.0
	var hit := 24.0
	while i < scene.size():
		var t := (Time.get_ticks_msec() - start) / 1000.0
		if t >= float(scene[i][0]):
			(scene[i][1] as Callable).call()
			i += 1
		if t > 4.0 and t < 8.0 and t > step:
			step = t + 0.34
			sound.step(&"beton", Vector3(0, -1.6, 0.3), 5.5, true)
		if t > 8.0 and t < 19.0:     # montée à 200 m/s puis arrêt
			sound.wind(200.0 * clampf((t - 8.0) / 6.0, 0.0, 1.0) if t < 17.0 else 0.0)
			sound.ambience({altitude = clampf((t - 8.0) * 30.0, 2.0, 200.0) if t < 17.0 else 2.0})
		if t > 24.0 and t < 32.0 and t > hit:
			hit = t + 0.38
			sound.at([&"coup_chair", &"pied_chair", &"coup_armure", &"coup_lourd"].pick_random(), Vector3(randf_range(-2, 2), 0, -2.0))
			sound.at(&"voix_effort_h", Vector3(0, 0, -1))
		await process_frame
	rec.get_recording().save_to_wav(OS.get_cmdline_user_args()[0])
	quit()
