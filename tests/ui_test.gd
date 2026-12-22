extends Node
## Interface : chaque bouton tactile agit, plusieurs doigts cohabitent, une interruption lâche tout, chaque écran s'ouvre, tient dans l'image et se referme.
var G = Game
var m
var h
var p: Player
var fails := 0
var checks := 0
var log_in := []

func _ready() -> void: run.call_deferred()
func ok(c: bool, t: String) -> void:
	checks += 1
	if not c: fails += 1
	if not c or OS.get_environment("DETAIL") != "": print("  ", "ok     " if c else "ÉCHEC  ", t)
func ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func touch(i: int, at: Vector2, on: bool, canceled := false) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i; e.position = at; e.pressed = on; e.canceled = canceled
	get_viewport().push_input(e, true)
func drag(i: int, at: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i; e.position = at; e.relative = rel
	get_viewport().push_input(e, true)
func click(c: Control, at := Vector2.INF) -> void:
	var q := c.get_global_rect().get_center() if not at.is_finite() else at
	for on in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = on; e.position = q; e.global_position = q
		get_viewport().push_input(e, true)
		await frames(1)
func where(a: StringName) -> Vector2: return h.controls.buttons[a].global_position

func run() -> void:
	var save = load("res://missions/save.gd")
	save.path = "user://essai_ui.json"
	save.erase()
	var kept := FileAccess.get_file_as_bytes(G.SETTINGS_PATH) if FileAccess.file_exists(G.SETTINGS_PATH) else PackedByteArray()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(G.SETTINGS_PATH))
	var main = load("res://core/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(1)
	ok(G.hud.menus.current == &"chargement", "l'écran de chargement s'affiche avant la ville")
	while not G.missions or not G.hud._ready_done: await get_tree().process_frame
	m = G.missions; h = G.hud; p = G.player
	G.input.pressed.connect(func(a: StringName) -> void: log_in.append(a))
	for s in [Vector2i(1280, 720), Vector2i(2340, 1080)]:
		get_tree().root.size = s
		await frames(3)
		print("Écran %d x %d" % [s.x, s.y])
		await test_buttons()
		await test_multitouch()
		await test_screens()
	await test_settings()
	save.erase()
	if kept.is_empty(): DirAccess.remove_absolute(ProjectSettings.globalize_path(G.SETTINGS_PATH))
	else:
		var f := FileAccess.open(G.SETTINGS_PATH, FileAccess.WRITE)
		f.store_buffer(kept)
	print("interface : %d vérifications, %d échec(s)" % [checks, fails])
	get_tree().quit(mini(fails, 99))

func free_play() -> void:
	h.menus.close()
	if not m.playing(): m.new_game(1); m.abandon()
	m.world._next = 9999.0
	p.set_suited(true)
	p.revive(1.0)
	p.teleport(Transform3D(Basis(), m.Terrain.point(&"place_centrale") + Vector3.UP * 0.1))
	m.progress.done = {&"prologue": 1}
	await ticks(40)
	await frames(30)

func test_buttons() -> void:
	await free_play()
	var c = h.controls
	var seen := {}
	# Au sol, en civil.
	p.set_suited(false); await frames(20)
	ok(c.buttons[&"suit"].shown and not c.buttons[&"solaire"].shown and not c.buttons[&"attack"].shown, "en civil : ni pouvoirs ni coups")
	await use(&"suit", seen)
	await ticks(200)
	ok(p.suited, "le masque appelle l'armure")
	await frames(10)
	c._remember(&"eveil")
	for a in [&"solaire", &"onde", &"metal", &"arcane", &"eveil"]:
		p.powers.energy = 100.0
		ok(not c.buttons[a].shown, "« %s » rangé dans l'éventail" % a)
		touch(0, where(&"eventail"), true); await frames(1); touch(0, where(&"eventail"), false)
		await frames(20)
		if c.arc: seen[&"eventail"] = true
		ok(not c.buttons[c.last_power].shown, "le pouvoir sous le pouce n'est pas répété dans l'éventail")
		await use(a, seen)
		ok(c.last_power == a and not c.arc, "« %s » passe en accès direct et l'éventail se referme" % a)
		await ticks(30)
	# Accès direct : un appui relance le dernier pouvoir, un maintien le tient.
	log_in.clear()
	touch(0, where(&"pouvoir"), true); await frames(14)
	ok(G.input.held.get(&"eveil", false), "maintenir le bouton tient le pouvoir")
	touch(0, where(&"pouvoir"), false); await frames(2)
	ok(not G.input.held.get(&"eveil", false), "le lâcher l'arrête")
	log_in.clear()
	touch(0, where(&"pouvoir"), true); await frames(1); touch(0, where(&"pouvoir"), false); await frames(8)
	ok(&"eveil" in log_in and not G.input.held.get(&"eveil", false), "un appui bref le lance une fois")
	if &"eveil" in log_in: seen[&"pouvoir"] = true
	# Glisser : l'éventail s'ouvre sous le pouce, lâcher choisit.
	log_in.clear()
	var from := where(&"pouvoir")
	touch(0, from, true); drag(0, from + Vector2(-30, -10), Vector2(-30, -10)); await frames(20)
	ok(c.arc and log_in.is_empty(), "glisser ouvre l'éventail sans rien lancer")
	var there := where(&"onde")
	drag(0, there, there - from); await frames(2); touch(0, there, false); await frames(8)
	ok(log_in == [&"onde"] and c.last_power == &"onde" and not c.arc, "lâcher sur l'onde la lance (%s)" % [log_in])
	log_in.clear()
	touch(0, from, true); drag(0, from + Vector2(-30, -10), Vector2(-30, -10)); await frames(20)
	there = where(&"solaire")
	drag(0, there, there - from); await frames(16)
	ok(G.input.held.get(&"solaire", false), "s'attarder sur le rayon le maintient")
	touch(0, there, false); await frames(3)
	ok(not G.input.held.get(&"solaire", false), "et le lâcher l'arrête")
	for a in [&"up", &"boost", &"attack", &"dodge"]:
		p.powers.energy = 100.0
		await use(a, seen)
		await ticks(30)
	# En combat.
	var e: Enemy = Enemy.create(&"voyou", {"reward": false})
	e.position = p.global_position + Vector3(5, 0, 0)
	m.add_child(e)
	e.alert()
	await ticks(30); await frames(20)
	ok(c.combat, "le combat est reconnu")
	for a in [&"heavy", &"block", &"lock"]: await use(a, seen); await ticks(20)
	ok(p.lock_target == e or e.out, "le verrouillage vise l'adversaire")
	e.queue_free(); p.lock_target = null
	await ticks(150); await frames(20)
	# En vol.
	p.teleport(Transform3D(Basis(), p.global_position + Vector3.UP * 0.1)); await ticks(20)
	touch(0, where(&"up"), true); await ticks(60); touch(0, where(&"up"), false); await frames(20)
	ok(p.flying, "maintenir la flèche fait décoller")
	ok(c.buttons[&"down"].shown and not c.buttons[&"suit"].shown, "en vol : descendre apparaît, l'armure disparaît")
	await use(&"down", seen)
	p.flying = false; await free_play()
	# Une interaction.
	var hit := [false]
	m.offer(self, &"essai", p.global_position, 3.0, "Essai", 0.0, func() -> void: hit[0] = true)
	await ticks(5); await frames(20)
	ok(c.buttons[&"interact"].shown and c.buttons[&"interact"].tag == "Essai", "le bouton d'action porte le bon nom")
	await use(&"interact", seen)
	ok(hit[0], "le bouton d'action agit")
	m.clear_interactions(self)
	await ticks(3)
	await use(&"map", seen)
	await frames(5)
	ok(h.menus.current == &"carte", "le bouton carte ouvre la carte")
	h.menus.back(); await frames(5)
	await use(&"pause", seen)
	await frames(5)
	ok(h.menus.current == &"pause" and get_tree().paused, "le bouton pause met en pause")
	h.menus.close(); await frames(5)
	for a in c.buttons: ok(seen.has(a), "bouton « %s » actionné" % a)
	# Aucun recouvrement entre boutons visibles, à pied, en vol et en combat.
	for mode in ["sol", "vol", "combat", "éventail"]:
		await free_play()
		if mode == "vol": p._take_off()
		c.combat = mode in ["combat", "éventail"]
		c._combat_left = 9.0 if mode in ["combat", "éventail"] else 0.0
		if mode == "éventail": c._open_arc(true)
		await frames(20)
		if mode == "combat": print("  boutons en combat : ", c.buttons.values().filter(func(b): return b.shown).size())
		var on := []
		for a in c.buttons: if c.buttons[a].shown: on.append(c.buttons[a])
		var bad := ""
		for i in on.size():
			ok(Rect2(Vector2.ZERO, h.size).grow(1).has_point(on[i].global_position - Vector2.ONE * on[i].radius) and Rect2(Vector2.ZERO, h.size).grow(1).has_point(on[i].global_position + Vector2.ONE * on[i].radius), "%s entier à l'écran (%s)" % [on[i].action, mode])
			for j in i: if on[i].goal.distance_to(on[j].goal) < on[i].radius + on[j].radius: bad += "%s/%s " % [on[i].action, on[j].action]
		ok(bad == "", "boutons sans recouvrement (%s) %s" % [mode, bad])
	c._combat_left = 0.0

func use(a: StringName, seen: Dictionary) -> void:
	log_in.clear()
	touch(0, where(a), true)
	await frames(2); await ticks(2)
	touch(0, where(a), false)
	await frames(1)
	if a in log_in: seen[a] = true
	ok(a in log_in, "toucher « %s » envoie l'action" % a)
	ok(not G.input.held.get(a, false), "« %s » est relâché avec le doigt" % a)

func test_multitouch() -> void:
	await free_play()
	var c = h.controls
	var base := Vector2(200, h.size.y - 180)
	touch(0, base, true); await frames(1)
	drag(0, base + Vector2(0, -60), Vector2(0, -60)); await frames(2)
	ok(G.input.touch_stick.y < -0.5, "joystick au doigt 0 (%.2f)" % G.input.touch_stick.y)
	var eye := Vector2(h.size.x * 0.55, h.size.y * 0.3)
	var yaw: float = G.camera.yaw
	touch(1, eye, true); drag(1, eye + Vector2(80, 0), Vector2(80, 0)); await frames(3)
	ok(absf(angle_difference(yaw, G.camera.yaw)) > 0.05, "caméra au doigt 1 pendant la marche")
	log_in.clear()
	touch(2, where(&"attack"), true); await frames(2)
	ok(&"attack" in log_in and G.input.touch_stick.y < -0.5, "coup au doigt 2, le joystick tient")
	c._remember(&"onde")
	touch(3, where(&"pouvoir"), true); await frames(12)
	ok(&"onde" in log_in, "pouvoir au doigt 3")
	touch(1, eye, false); touch(3, where(&"pouvoir"), false); await frames(1)
	ok(G.input.held.get(&"attack", false) and G.input.touch_stick.y < -0.5, "lever un doigt ne lâche pas les autres")
	drag(2, where(&"attack") + Vector2(-300, -100), Vector2(-300, -100)); await frames(1)
	ok(G.input.held.get(&"attack", false), "un doigt posé sur un bouton le garde en glissant")
	# Appel entrant.
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT); await frames(1)
	ok(not G.input.held.get(&"attack", false) and G.input.touch_stick == Vector2.ZERO and c.fingers.is_empty() and not c.stick.active, "un appel entrant lâche tout")
	touch(0, base, false); touch(2, where(&"attack"), false); await frames(1)
	touch(5, base, true); await frames(1); touch(5, base, false, true); await frames(1)
	ok(c.fingers.is_empty(), "un toucher annulé par Android est oublié")
	# Double appui à droite.
	log_in.clear()
	for i in 2: touch(0, eye, true); await frames(1); touch(0, eye, false); await frames(1)
	ok(&"camera" in log_in, "double appui : recentrer la caméra")

func test_screens() -> void:
	await free_play()
	m.progress.gain(800)
	for k in m.World.Lore.SPOTS: m.progress.found[k[0]] = true
	for s in [&"pause", &"reglages", &"aptitudes", &"carnet", &"carte", &"generique", &"boutons", &"nouvelle", &"titre", &"defaite", &"choix", &"lecture"]:
		var args := {}
		if s == &"defaite": args = {"raison": "La fumée a été plus rapide. Porte-les en volant, c'est plus court.", "mineur": false}
		if s == &"choix": args = {"question": "Le champ se referme sur Hélion. Il ne crie même pas.", "options": m.Story.aiguilleur().etapes[3].options}
		if s == &"lecture": args = {"titre": m.World.Lore.JOURNALS[0][0], "texte": m.World.Lore.JOURNALS[0][1]}
		var tabs := 4 if s in [&"reglages", &"carnet"] else 1
		for t in tabs:
			if s == &"reglages": h.menus._tab = t
			if s == &"carnet": args = {"onglet": t}
			h.menus.open(s, args)
			await frames(24)
			ok(h.menus.current == s, "écran %s" % s)
			var bad := overflow(h.menus._screen)
			ok(bad == "", "écran %s %d : rien ne déborde %s" % [s, t, bad])
			if s not in [&"titre", &"defaite", &"choix"]:
				h.menus.back(); await frames(4)
			h.menus.close(); await frames(3)
	ok(not get_tree().paused, "le jeu repart après les menus")
	m._set_state(m.State.PLAY)
	# Chaque entrée de menu mène quelque part.
	h.menus.open(&"pause"); await frames(20)
	for t in ["Carte", "Carnet", "Réglages"]:
		var e := find(h.menus._screen, t)
		ok(e != null, "entrée « %s »" % t)
		await click(e); await frames(20)
		ok(h.menus.current != &"pause", "« %s » ouvre un écran" % t)
		var b: Node = h.menus._screen.find_child("Retour", true, false)
		await click(b); await frames(20)
		ok(h.menus.current == &"pause", "retour depuis « %s »" % t)
	await click(find(h.menus._screen, "Reprendre")); await frames(10)
	ok(h.menus.current == &"" and not get_tree().paused, "Reprendre")
	h._go_back(); await frames(5)
	ok(h.menus.current == &"pause", "le bouton retour d'Android met en pause")
	h._go_back(); await frames(5)
	ok(h.menus.current == &"", "et relance le jeu")
	# Carte : glisser, pincer, repère.
	h.menus.open(&"carte"); await frames(10)
	var map = h.menus._map
	var c0: Vector2 = map.center
	var mid: Vector2 = h.size * 0.5
	touch(0, mid, true); drag(0, mid + Vector2(120, 40), Vector2(120, 40)); touch(0, mid + Vector2(120, 40), false)
	ok(map.center.distance_to(c0) > 0.01, "la carte glisse")
	var z0: float = map.zoom
	touch(0, mid, true); touch(1, mid + Vector2(100, 0), true); drag(1, mid + Vector2(220, 0), Vector2(120, 0)); touch(1, mid, false); touch(0, mid, false)
	ok(map.zoom > z0 * 1.5, "la carte se pince (%.2f puis %.2f)" % [z0, map.zoom])
	m.set_waypoint(Vector3.INF)
	touch(0, mid + Vector2(140, 60), true); touch(0, mid + Vector2(140, 60), false)
	ok(m.waypoint.is_finite(), "toucher la carte pose un repère")
	var uv: Vector2 = G.city.world_to_map(m.waypoint)
	ok(map._to_screen(uv).distance_to(mid + Vector2(140, 60)) < 3.0, "au bon endroit")
	for k in ["plus", "minus", "current-location", "x"]:
		var zoom0: float = map.zoom
		var w0: Vector3 = m.waypoint
		var at0: Vector2 = map.center
		await click(h.menus._screen.find_child("Carte_" + k, true, false))
		ok(map.zoom != zoom0 or map.center != at0 or m.waypoint != w0, "bouton de carte « %s »" % k)
	h.menus.close(); await frames(3)

func find(n: Node, t: String) -> Control:
	if n is Button and n.text.begins_with(t): return n
	for c in n.get_children():
		var r := find(c, t)
		if r: return r
	return null

func overflow(n: Node, clip := false) -> String:
	if n == null: return "absent"
	var out := ""
	if n is ScrollContainer: clip = true
	if n is Control and n.is_visible_in_tree() and n.size.x > 0.0 and (n is Label or n is Button or n is Range):
		var r: Rect2 = n.get_global_rect()
		if r.position.x < -1.0 or r.end.x > h.size.x + 1.0: out += "[%s x %d..%d] " % [n.get(&"text") if n.get(&"text") else n.name, r.position.x, r.end.x]
		if not clip and (r.position.y < -1.0 or r.end.y > h.size.y + 1.0): out += "[%s y %d..%d] " % [n.get(&"text") if n.get(&"text") else n.name, r.position.y, r.end.y]
	for c in n.get_children(): out += overflow(c, clip)
	return out

func test_settings() -> void:
	print("Réglages")
	await free_play()
	for t in 4:
		h.menus._tab = t
		h.menus.open(&"reglages"); await frames(20)
		for k in ["sensibilite", "inverser_y", "inverser_x", "course_joystick", "taille_boutons", "opacite_boutons", "vibrations", "secousses", "sous_titres", "musique", "effets", "ambiance", "interface"]:
			var w: Node = h.menus._screen.find_child("R_" + k, true, false)
			if w == null: continue
			var before = h.option(k)
			var r: Rect2 = w.get_global_rect()
			var par: Node = w
			while par and not par is ScrollContainer: par = par.get_parent()
			if par: par.ensure_control_visible(w); await frames(2); r = w.get_global_rect()
			await click(w, r.position + Vector2(r.size.x * (0.3 if float(before) > 0.6 else 0.6), r.size.y * 0.5) if not before is bool else Vector2.INF)
			ok(h.option(k) != before, "réglage « %s » modifiable" % k)
			var f := ConfigFile.new()
			f.load(G.SETTINGS_PATH)
			var kept_value = f.get_value("jeu", k)
			ok(kept_value == h.option(k) or (kept_value is float and is_equal_approx(kept_value, h.option(k))), "réglage « %s » enregistré" % k)
		h.menus.close(); await frames(3)
	h.set_option("taille_boutons", 1.35); await frames(40)
	var big: float = h.controls.buttons[&"attack"].radius
	h.set_option("taille_boutons", 0.75); await frames(40)
	ok(h.controls.buttons[&"attack"].radius < big * 0.7, "la taille des boutons s'applique")
	# Déplacer un bouton.
	h.menus.open(&"boutons"); await frames(20)
	var at := where(&"attack")
	touch(0, at, true); drag(0, at + Vector2(-90, -60), Vector2(-90, -60)); touch(0, at + Vector2(-90, -60), false)
	await frames(30)
	ok(where(&"attack").distance_to(at + Vector2(-90, -60)) < 6.0, "un bouton se déplace")
	h.menus.back(); await frames(20)
	h._load_options()
	ok(h.option("positions").has("attack"), "sa place est enregistrée")
	h.menus._reset(); await frames(30)
	ok(h.option("positions").is_empty() and h.option("taille_boutons") == 1.0, "réglages d'origine")
