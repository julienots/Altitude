extends Node
## Le ressenti des commandes, en chiffres : réaction, arcs de course, arrêts, continuité du vol et de l'image, caméra laissée au joueur.
var fails := 0
var G = Game
var p; var cam; var input
func _ready() -> void: run.call_deferred()
func ok(c: bool, what: String) -> void:
	print("OK    " if c else "ÉCHEC ", what)
	if not c: fails += 1
func ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame
func plat() -> Vector2: return Vector2(p.velocity.x, p.velocity.z)
func pose(at: Vector3, cap := 0.0) -> void:
	input.release_all(); p.teleport(Transform3D(Basis(Vector3.UP, cap), at)); cam.yaw = cap; cam.pitch = -0.12; await ticks(30)
func run() -> void:
	var main = load("res://core/main.tscn").instantiate(); get_tree().root.add_child(main)
	while not G.missions: await get_tree().process_frame
	await ticks(20)
	p = G.player; cam = G.camera; input = G.input
	G.missions.new_game(1); G.missions.abandon(); G.missions.world._next = 9999.0
	p.freeze(false); input.enabled = true; p.set_suited(true)
	var place: Vector3 = G.city.place(&"place_centrale").origin
	G.settings.camera_auto = false

	# Départ, arc, arrêt au trot et au sprint.
	for cas in [["trot", false, 4.6], ["sprint", true, 13.0]]:
		await pose(place + Vector3(0, 0.1, 6))
		if cas[1]: input.set_held(&"boost", true)
		input.touch_stick = Vector2(0, -1)
		var t := 0
		while plat().length() < cas[2] * 0.6 and t < 200: await ticks(1); t += 1
		ok(t <= (24 if not cas[1] else 48), "%s : 60 %% de l'allure en %d ms" % [cas[0], t * 1000 / 60.0])
		await ticks(20)
		var avant: Vector2 = plat().normalized(); var bas := 99.0; t = 0
		input.touch_stick = Vector2(1, 0)
		while absf(avant.angle_to(plat())) < PI * 0.44 and t < 200: await ticks(1); t += 1; bas = minf(bas, plat().length())
		ok(t <= (18 if not cas[1] else 30), "%s : virage à 90° en %d ms, allure mini %.1f m/s" % [cas[0], t * 1000 / 60.0, bas])
		ok(bas > cas[2] * 0.4, "%s : le virage ne casse pas l'élan" % cas[0])
		await ticks(25)
		var o: Vector3 = p.global_position; t = 0
		input.touch_stick = Vector2.ZERO
		while plat().length() > 0.3 and t < 200: await ticks(1); t += 1
		var d := o.distance_to(p.global_position)
		ok(d > 0.25 and d < (1.6 if not cas[1] else 5.5), "%s : arrêt en %.2f m et %d ms" % [cas[0], d, t * 1000 / 60.0])
		input.set_held(&"boost", false)

	# La caméra garde l'angle du joueur, quoi que fasse le héros.
	await pose(place + Vector3(0, 0.1, 6))
	var y0: float = cam.yaw; var p0: float = cam.pitch
	for s: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]: input.touch_stick = s; await ticks(50)
	input.touch_stick = Vector2.ZERO; input.set_held(&"up", true); await ticks(70); input.set_held(&"up", false)
	input.touch_stick = Vector2(1, 0); input.set_held(&"boost", true); await ticks(60); input.set_held(&"boost", false)
	ok(is_equal_approx(cam.yaw, y0) and is_equal_approx(cam.pitch, p0), "par défaut, seul le joueur tourne la caméra (écart %.4f)" % absf(angle_difference(cam.yaw, y0)))
	G.settings.camera_auto = true
	await pose(place + Vector3(0, 0.1, 6)); cam._calme = 9.0
	input.touch_stick = Vector2(0.8, -0.6); await ticks(150)
	ok(absf(angle_difference(cam.yaw, 0.0)) > 0.3, "option : la caméra revient d'elle-même derrière la course (%.2f rad)" % absf(cam.yaw))
	G.settings.camera_auto = false

	# Continuité : ni la force du vol ni l'image ne sautent.
	await pose(place + Vector3(0, 0.1, 6))
	var v1: Vector3 = p.velocity; var a1 := Vector3.ZERO; var jerk := 0.0
	var c1: Vector3 = cam.global_position; var cv := Vector3.ZERO; var saut := 0.0; var f1: float = cam.fov; var df := 0.0; var incl := 0.0
	input.set_held(&"up", true); await ticks(40)
	for i in 420:
		if i == 60: input.set_held(&"up", false); input.set_held(&"boost", true)
		if i >= 30 and i < 60: cam.pitch += 0.01      # un doigt qui glisse en une demi-seconde
		if i == 200: input.touch_stick = Vector2(1, -0.2)
		if i == 280: input.touch_stick = Vector2(-1, -0.2)
		if i == 360: input.touch_stick = Vector2.ZERO; input.set_held(&"boost", false)
		await ticks(1); await get_tree().process_frame
		var a: Vector3 = (p.velocity - v1) * 60.0; v1 = p.velocity
		if i > 4: jerk = maxf(jerk, (a - a1).length())
		a1 = a
		var w: Vector3 = (cam.global_position - c1); c1 = cam.global_position
		if i > 4: saut = maxf(saut, (w - cv).length()); df = maxf(df, absf(cam.fov - f1))
		cv = w; f1 = cam.fov; incl = maxf(incl, absf(p.bank))
	ok(jerk < 90.0, "vol : l'accélération ne saute pas (%.0f m/s² d'écart maxi par trame)" % jerk)
	ok(saut < 0.35, "vol : l'image ne saute pas (%.2f m d'écart maxi par trame)" % saut)
	ok(df < 1.2, "vol : la focale glisse (%.2f° maxi par trame)" % df)
	ok(incl > 0.35, "vol : il s'incline dans les virages (%.2f)" % incl)
	input.release_all(); await ticks(100)
	var h: Vector3 = p.global_position; var ymin := INF; var ymax := -INF
	for i in 150: await get_tree().process_frame; var c: float = p.avatar.ragdoll_hips().y; ymin = minf(ymin, c); ymax = maxf(ymax, c)
	ok(ymax - ymin > 0.04 and h.distance_to(p.global_position) < 1.5, "sur place : il flotte (%.2f m d'amplitude)" % (ymax - ymin))

	# Le corps encaisse puis revient.
	await pose(place + Vector3(0, 0.1, 6))
	var post = p.avatar._post
	p.avatar.encaisse(Vector3.BACK, 3.5); var pic := 0.0
	for i in 20: await get_tree().process_frame; pic = maxf(pic, post._r.length())
	await ticks(90)
	ok(pic > 0.08 and post._r.length() < 0.06, "coup : le buste part de %.2f rad puis revient (%.3f)" % [pic, post._r.length()])
	print("ÉCHECS : ", fails)
	main.queue_free(); await get_tree().process_frame
	get_tree().quit(fails)
