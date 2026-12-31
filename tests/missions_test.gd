extends Node
## Un robot joue toute l'aventure du prologue à la fin, dans les deux branches de Braise, puis vérifie sauvegarde, jetons, délits et fuites.
var G = Game
var m
var p: Player
var fails := 0
var checks := 0
var branch: StringName = &"tendre"
var max_tokens := 0
var lines_seen := {}
var failed_once := {}
var _squad = preload("res://missions/squad.gd")

func _ready() -> void: run.call_deferred()
func ok(c: bool, t: String) -> void:
	checks += 1
	if not c: fails += 1
	if not c or OS.get_environment("DETAIL") != "": print("  ", "ok     " if c else "ÉCHEC  ", t)
func ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame

func run() -> void:
	var save = load("res://missions/save.gd")
	save.path = "user://essai_partie.json"
	save.erase()
	var main = load("res://core/main.tscn").instantiate()
	get_tree().root.add_child(main)
	while not G.missions or not G.hud or not G.hud._ready_done: await get_tree().process_frame
	m = G.missions
	p = G.player
	m.line.connect(func(who: String, text: String, _d: float) -> void: if text != "": lines_seen[who + ":" + text] = true)
	var args := OS.get_cmdline_user_args()
	var want: Array = args.slice(1)
	if want.is_empty() or "sauvegarde" in want: await test_save(save)
	if want.is_empty() or "histoire" in want: await test_story([&"tendre", &"livrer"])
	elif "branche1" in want: await test_story([&"tendre"])
	elif "branche2" in want: await test_story([&"livrer"])
	for w in want: if not m.Story.find(StringName(w)).is_empty(): await one(StringName(w))
	if want.is_empty() or "jetons" in want: await test_tokens()
	if want.is_empty() or "duels" in want: await test_duels()
	if want.is_empty() or "monde" in want: await test_world()
	if want.is_empty() or "defis" in want: await test_races()
	if want.is_empty() or "fuites" in want: await test_leaks()
	save.erase()
	print("missions : %d vérifications, %d échec(s)" % [checks, fails])
	get_tree().quit(mini(fails, 99))

# --- Histoire -------------------------------------------------------------------------------------------------------

func one(id: StringName) -> void:
	if m.state == m.State.TITLE: m.new_game(1); m.abandon()
	m.progress.choices[&"braise"] = branch
	m.start_mission(id)
	await play(id)

func test_story(branches: Array) -> void:
	for b in branches:
		branch = b
		m.quit_to_title()
		m.new_game(1)
		ok(m.current_id == &"prologue", "la nouvelle partie ouvre le prologue")
		await play(&"prologue")
		var n := 1
		while true:
			var d: Dictionary = m.next_mission()
			if d.is_empty(): break
			ok(m.roaming(), "ville libre avant " + String(d.id))
			# Le robot rejoint le repère et appuie sur le bouton, comme un joueur.
			p.teleport(Transform3D(Basis(), m.Terrain.point(d.lieu) + Vector3.UP * 0.1))
			await ticks(20)
			ok(not m.current.is_empty(), "%s se lance depuis son repère" % d.id)
			await press(&"interact", 2)
			await ticks(3)
			if m.current_id != d.id: ok(false, "mission %s non lancée (%s)" % [d.id, m.current.get("label", "rien")]); m.start_mission(d.id)
			await play(d.id)
			if not m.progress.done.has(d.id): break
			n += 1
		ok(m.next_mission().is_empty() and n == 11, "histoire terminée, %d missions (branche %s)" % [n, b])
		ok(m.progress.choices.get(&"braise") == b, "choix retenu : " + String(b))
		ok(m.playing() and not m.runner.active, "après-jeu libre")

func press(a: StringName, n := 3) -> void:
	G.input.set_held(a, true)
	await ticks(n)
	G.input.set_held(a, false)
	await ticks(1)

func play(id: StringName) -> void:
	var t0 := Time.get_ticks_msec()
	var guard := 0
	var last := -1
	var at_step := 0
	var surprises := 0
	# Échec volontaire dès la première étape de reprise jouable : écran, raison, relance au bon endroit.
	while m.current_id == id:
		guard += 1
		if guard > 60 * 60 * 9: ok(false, "%s bloquée à l'étape %d (%s) « %s »" % [id, m.runner.index, m.runner.def.etapes[m.runner.index].type, m.runner.text()]); m.abandon(); return
		if m.runner.index != last:
			last = m.runner.index
			at_step = 0
			G.input.set_held(&"interact", false)
			if OS.get_environment("DETAIL") != "": print("    ", id, " étape ", last, " ", m.runner.def.etapes[last].type)
		at_step += 1
		if at_step > 60 * 75:
			ok(false, "%s bloquée à l'étape %d (%s) « %s »" % [id, last, m.runner.def.etapes[last].type, m.runner.text()])
			m.abandon()
			return
		if not failed_once.has(id) and last >= 2 and m.runner.active and m.playing() and not m.in_cinema and m.runner.step and at_step > 30 and p._invulnerable <= 0.0 and p.state not in [p.State.DODGE, p.State.DOWN, p.State.FROZEN] and m.runner.def.etapes[last].type not in [&"choix"]:
			failed_once[id] = true
			var check: int = m.runner.checkpoint
			var avant := "état %d, invulnérable %.2f s, bouclier %s, vie %.0f" % [p.state, p._invulnerable, p.powers.active, p.health]
			p.take_hit(Hit.make(99999, &"punch", Vector3.FORWARD, p.global_position, 0.0, null))
			await ticks(3)
			if m.state != m.State.DEFEAT and p.state != p.State.FROZEN: await ticks(60)
			ok(m.state == m.State.DEFEAT, "%s : la mort du héros mène à l'écran de défaite (%s)" % [id, avant])
			ok(G.hud.menus.current == &"defaite" and String(G.hud.menus._args.raison).length() > 8, "%s : la raison est affichée" % id)
			await ticks(5)
			G.hud.menus.close()
			m.retry()
			await ticks(3)
			ok(m.playing() and m.runner.active and m.runner.index >= check and m.runner.index <= last and p.health > 0.0, "%s : relance au point de reprise %d" % [id, check])
			last = -1
			continue
		if m.state == m.State.DEFEAT:
			surprises += 1
			# Le robot se fait parfois voir par un garde : un échec prévu par le jeu, qu'il rejoue comme un joueur.
			if m.runner.def.etapes[last].type == &"infiltrer" and surprises <= 4:
				G.hud.menus.close(); m.retry(); last = -1
				continue
			if surprises > 5: ok(false, "trop d'échecs : %s" % id); m.abandon(); return
			ok(false, "%s : échec inattendu à l'étape %d, « %s »" % [id, last, G.hud.menus._args.get("raison", "?")])
			if OS.get_environment("STRICT") != "" or guard > 60 * 60 * 6: m.abandon(); return
			G.hud.menus.close()
			m.retry()
			last = -1
		await act(at_step)
		max_tokens = maxi(max_tokens, _squad.count())
	G.input.release_all()
	ok(m.progress.done.has(id), "%s terminée en %.0f s simulées" % [id, guard / 60.0])
	print("  %s : jouée, %.0f s simulées, %.1f s réelles" % [id, guard / 60.0, (Time.get_ticks_msec() - t0) / 1000.0])
	await ticks(5)
	if id == &"aiguilleur" and m.progress.done.has(id):
		for i in 60 * 9:
			if G.hud.menus.current == &"generique": break
			await ticks(1)
		ok(G.hud.menus.current == &"generique", "le générique suit la dernière mission")
		G.hud.menus.back()
		await ticks(30)
		ok(m.roaming() and not get_tree().paused, "la ville reprend après le générique")

func go(at: Vector3) -> void: p.teleport(Transform3D(Basis(Vector3.UP, p.heading), at))

func act(n: int) -> void:
	if get_tree().paused:
		if m.choosing(): choose()
		else: G.hud.menus.close()
		await get_tree().process_frame
		return
	if p.health < p.max_health: p.heal(500)
	var r = m.runner
	if not r.active or r.step == null: await ticks(1); return
	var s = r.step
	var t: StringName = s.def.type
	if m.in_cinema:
		if n % 25 == 0: m.skip_line()
		await ticks(1)
		return
	match t:
		&"aller":
			if s.def.get("civil", false) and p.suited: await press(&"suit"); await ticks(120)
			if n > 20: go(s.goal + Vector3.UP * 0.1); await ticks(20)
		&"agir", &"porter": await work(n)
		&"infiltrer": await work(n, true)
		&"combat", &"defendre", &"boss":
			if n % 12 == 0: strike()
			if n % 40 == 1:
				var foes: Array = r.foes()
				if m.boss: foes = [m.boss]
				if not foes.is_empty(): go(m.Terrain.free_spot(foes[0].global_position + Vector3(2.5, 0, 0), 0.5, foes[0].global_position.y))
		&"anneaux":
			var g: Node3D = s.rings[s.i]
			if not p.flying: p.suited = true; p._take_off()
			var axis: Vector3 = -g.global_basis.z
			p.global_position = g.global_position - axis * 3.0 - Vector3.UP
			p.velocity = axis * 20.0
			await ticks(2)
			if is_instance_valid(g): p.global_position = g.global_position + axis * 1.5 - Vector3.UP
			await ticks(2)
		&"poursuite":
			if n % 15 == 0 and is_instance_valid(s.van):
				go(s.van.global_position + Vector3(0, 9, 0))
				s.van.take_hit(Hit.make(12, &"punch", s.van.forward(), s.van.global_position + Vector3.UP, 6.0, p))
		&"suivre":
			if n % 6 == 0: go(m.Terrain.ground(s.npc.global_position - Vector3.FORWARD.rotated(Vector3.UP, s.npc.heading) * 14.0) + Vector3.UP * 0.05)
		&"soutenir":
			if n == 5: go(s.goal + Vector3(0.6, 0.1, 0.6))
			if n == 12: G.input.set_held(&"interact", true)
			# Il lâche une seconde au milieu pour vérifier que la jauge pardonne.
			if n == 420: G.input.set_held(&"interact", false)
			if n == 480: G.input.set_held(&"interact", true)
			if s.done: G.input.set_held(&"interact", false)
		&"detruire":
			for id in s.def.quoi:
				var a = r.actor(id)
				if a and not a.gone and n % 10 == 0: a.take_hit(Hit.make(40, &"shock", Vector3.FORWARD, a.global_position + Vector3.UP, 5.0, p)); break
			if n % 30 == 0: strike()
		&"eteindre": await work(n)
		&"tenue": if n % 200 == 20: await press(&"suit")
		&"choix": choose()
		&"geste":
			if n == 20: await press(&"up", 40)
			elif n % 60 == 0: await press(s.def.actions[0], 30)
	await ticks(1)

func strike() -> void:
	var list: Array = m.runner.foes()
	if m.boss: list.push_front(m.boss)
	for e in list:
		if e.out or not e.is_inside_tree(): continue
		e.take_hit(Hit.make(22, &"punch", e.global_position - p.global_position, e.chest(), 6.0, p, true))
		return

func work(n: int, sneak := false) -> void:
	if n % 30 != 10: return
	for k in m.interactions.keys():
		var i: Dictionary = m.interactions[k]
		if i.owner != m.runner: continue
		var at: Vector3 = i.node.global_position if i.has("node") else i.pos
		if sneak:
			# Passer quand tous les gardes proches viennent de lui tourner le dos ; sinon attendre loin de là.
			var clear := true
			for g in m.runner.step.guards:
				if not is_instance_valid(g) or g.global_position.distance_to(at) > 19.0: continue
				if Vector3.FORWARD.rotated(Vector3.UP, g._heading).dot((at - g.global_position).normalized()) > -0.15 or g.global_position.distance_to(g.patrol[g._patrol_i]) < 5.0: clear = false
			if not clear: continue
		var high: bool = at.y - m.Terrain.ground(at).y > 4.0 and not m.Terrain.ray(at + Vector3.UP, at + Vector3.DOWN * 1.5, 1)
		if high: p.suited = true; go(at + Vector3(0, 0, 1.6)); p._take_off(); p.velocity = Vector3.ZERO
		else: go(m.Terrain.free_spot(at + Vector3(0, 0, 1.3), 0.4, at.y) + Vector3.UP * 0.05)
		await ticks(4)
		if m.current.is_empty(): continue
		G.input.set_held(&"interact", true)
		await ticks(int(float(i.hold) * 60) + 6)
		if sneak: go(m.Terrain.point([&"tour_helion_parvis", Vector3(0, 0, 40)]))
		G.input.set_held(&"interact", false)
		await ticks(2)
		return

func choose() -> void:
	var o: Array = m._choice_options
	var id: StringName = o[0][0]
	for k in o: if k[0] == branch: id = k[0]
	if branch == &"livrer": for k in o: if k[0] in [&"laisser"]: id = k[0]
	ok(G.hud.menus.current == &"choix", "l'écran de choix est ouvert")
	G.hud.menus._choose(id)

# --- Sauvegarde -----------------------------------------------------------------------------------------------------

func test_save(save) -> void:
	print("Sauvegarde")
	ok(not m.has_save(), "aucune partie au départ")
	m.new_game(2)
	await ticks(5)
	ok(m.has_save(), "sauvegarde automatique au lancement d'une mission")
	m.progress.gain(500)
	m.progress.choices[&"braise"] = &"tendre"
	m.progress.done[&"prologue"] = 1
	m.abandon()
	p.teleport(Transform3D(Basis(), m.Terrain.point(&"hopital") + Vector3.UP * 0.1))
	await ticks(20)
	ok(m.buy_skill(&"poings"), "aptitude apprise")
	ok(m.save(), "écriture")
	var lvl: int = m.progress.level
	var at := p.global_position
	m.quit_to_title()
	ok(m.continue_game(), "reprise")
	await ticks(5)
	ok(m.progress.level == lvl and m.progress.has(&"poings") and m.progress.difficulty == 2 and m.progress.choices.get(&"braise") == &"tendre", "niveau, aptitude, difficulté et choix retrouvés")
	ok(p.global_position.distance_to(at) < 3.0, "position retrouvée (%.1f m)" % p.global_position.distance_to(at))
	m.start_mission(&"fumee", 3)
	await ticks(5)
	m.quit_to_title()
	m.continue_game()
	await ticks(5)
	ok(m.current_id == &"fumee" and m.runner.index == 3, "reprise au point de contrôle d'une mission")
	m.abandon()
	m.save()
	m.save()
	# Coupure pendant l'écriture : le fichier principal est tronqué.
	var f := FileAccess.open(save.path, FileAccess.READ_WRITE)
	f.seek(30); f.store_string("XXXXXXXX"); f.close()
	ok(not save.read().is_empty() and save.recovered, "fichier abîmé : la copie de secours est relue")
	f = FileAccess.open(save.path, FileAccess.WRITE); f.store_string(""); f.close()
	ok(not save.read().is_empty(), "fichier vide : récupération")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save.path))
	ok(m.has_save() and not save.read().is_empty(), "fichier disparu : récupération")
	for q in [save.path, save.path + ".bak", save.path + ".tmp"]:
		f = FileAccess.open(q, FileAccess.WRITE); f.store_string("{pas du json"); f.close()
	ok(save.read().is_empty(), "tout est abîmé : aucune partie, aucun plantage")
	m.quit_to_title()
	ok(not m.continue_game() or m.playing(), "continuer ne plante pas")
	save.erase()
	# Mise en pause par Android.
	m.new_game(1)
	save.erase()
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	ok(save.exists(), "sauvegarde quand l'application passe derrière")
	m.abandon()

# --- Combat ---------------------------------------------------------------------------------------------------------

func test_tokens() -> void:
	print("Combat à la main")
	if m.state == m.State.TITLE: m.new_game(1); m.abandon()
	m.world._next = 9999.0
	p.set_suited(true)
	p.revive(1.0)
	go(m.Terrain.point(&"place_centrale") + Vector3.UP * 0.1)
	await ticks(10)
	var gang: Array = []
	var top := 0
	for i in 6:
		var e: Enemy = Enemy.create([&"voyou", &"voyou", &"tireur", &"soldat", &"costaud", &"voyou"][i], {"reward": false})
		var a := TAU * i / 6.0
		e.position = m.Terrain.free_spot(p.global_position + Vector3(cos(a), 0, sin(a)) * 6.0, 0.5, p.global_position.y)
		m.add_child(e)
		gang.append(e)
		e.alert()
	var hurt := [0]
	var count_hurt := func(_h) -> void: hurt[0] += 1
	p.damaged.connect(count_hurt)
	var solid := 0
	for i in 60 * 14:
		if p.health < 60.0: p.heal(100)
		await ticks(1)
		top = maxi(top, _squad.count())
		for e in gang: if is_instance_valid(e) and e.is_inside_tree() and not m.Terrain.is_free(e.global_position + Vector3.UP * 0.25, 0.18, 1.5): solid += 1
	p.damaged.disconnect(count_hurt)
	ok(top <= 2 and top > 0, "jamais plus de deux attaquants (max %d)" % top)
	ok(hurt[0] >= 3, "ils frappent vraiment un héros immobile (%d coups en 14 s)" % hurt[0])
	ok(solid < 20, "aucun adversaire dans un mur (%d)" % solid)
	# Le joueur se bat avec les seuls boutons.
	var alive := func() -> int:
		var n := 0
		for e in gang: if is_instance_valid(e) and not e.out: n += 1
		return n
	var t := 0
	while alive.call() > 0 and t < 60 * 90:
		if p.health < 60.0: p.heal(100)
		var near: Node3D = null
		for e in gang: if is_instance_valid(e) and not e.out and (near == null or e.global_position.distance_to(p.global_position) < near.global_position.distance_to(p.global_position)): near = e
		if near:
			var d: Vector3 = near.global_position - p.global_position
			G.camera.yaw = atan2(-d.x, -d.z)
			G.input.touch_stick = Vector2(0, -1) if Vector2(d.x, d.z).length() > 2.0 else Vector2.ZERO
		if t % 24 == 0: G.input.set_held(&"attack", true)
		if t % 24 == 3: G.input.set_held(&"attack", false)
		t += 1
		await ticks(1)
	G.input.touch_stick = Vector2.ZERO
	G.input.release_all()
	ok(alive.call() == 0, "le héros les met hors combat avec les boutons (%.0f s, reste %d)" % [t / 60.0, alive.call()])
	for e in gang: if is_instance_valid(e): e.queue_free()
	await ticks(3)
	ok(_squad.count() == 0, "jetons rendus")

## Chaque boss affronté avec les seuls boutons : frapper, esquiver les annonces, percer l'armure avec le bon pouvoir. Aucun soin offert.
func test_duels() -> void:
	print("Boss à la main")
	var probe := VillainPowers.new()
	var real := probe.has_method(&"annuler")
	probe.free()
	if not real:
		print("  NON JOUÉ : pouvoirs provisoires, les armures de boss ne peuvent pas être percées")
		return
	if m.state == m.State.TITLE: m.new_game(1); m.abandon()
	m.progress.from_dict({"difficulte": 1})
	m.progress.done[&"prologue"] = 1
	m._apply_progress()
	var blows := {}
	p.damaged.connect(func(h: Hit) -> void: blows[h.kind] = blows.get(h.kind, 0.0) + h.amount)
	var only := OS.get_environment("BOSS")
	for d in [[&"chaleur", &"braise"], [&"quai9", &"contremaitre"], [&"zero", &"givre"], [&"aiguilleur", &"aiguilleur"]]:
		if only != "" and only != String(d[1]): continue
		var def: Dictionary = m.Story.find(d[0])
		var at := 0
		for i in def.etapes.size(): if def.etapes[i].type == &"boss" and def.etapes[i].genre == d[1]: at = i; break
		m.start_mission(d[0], at)
		await ticks(5)
		var t := 0
		var lost := 0
		var taken := 0.0
		var foe := [0, 0.0, 0.0]
		var health := p.health
		while m.runner.active and m.runner.index == at and t < 60 * 300 or m.state == m.State.DEFEAT:
			t += 1
			if m.state == m.State.DEFEAT:
				lost += 1
				if OS.get_environment("DETAIL") != "": print("    défaite à %.0f s, phase %d, vie %.0f, armure %.0f, « %s », altitude %.0f, coups %s" % [t / 60.0, foe[0], foe[1], foe[2], G.hud.menus._args.get("raison", ""), p.global_position.y, blows])
				blows.clear()
				G.hud.menus.close()
				if lost > 6: break
				m.retry()
				await ticks(5)
				health = p.health
				continue
			var b = m.boss
			if b and is_instance_valid(b):
				foe = [b.phase, b.health, b.armor]
				if t % 600 == 0 and OS.get_environment("DETAIL") != "": print("    %d s : phase %d, vie %.0f, armure %.0f, boss %s état %d, joueur %s état %d vol %s, énergie %.0f" % [t / 60, b.phase, b.health, b.armor, b.global_position.snappedf(0.1), b.state, p.global_position.snappedf(0.1), p.state, p.flying, p.powers.energy])
				var gap: Vector3 = b.global_position - p.global_position
				G.camera.yaw = atan2(-gap.x, -gap.z)
				var flat := Vector2(gap.x, gap.z).length()
				var danger: bool = b.threat_left > 0.0 and b.threat_left < 0.3
				G.input.touch_stick = Vector2(0, -1) if flat > 2.2 else Vector2.ZERO
				if danger and t % 3 == 0: G.input.touch_stick = Vector2(1, 0.4); G.input.set_held(&"dodge", true)
				else: G.input.set_held(&"dodge", false)
				if gap.y > 3.0 and not p.flying: G.input.set_held(&"up", t % 60 < 40)
				elif p.flying and gap.y > 1.2:
					# Éjecté du toit : il remonte en s'écartant du mur, comme le ferait un joueur.
					G.input.set_held(&"down", false); G.input.set_held(&"up", true)
					if gap.y > 3.0: G.input.touch_stick = Vector2(0, 0.5)
				elif p.flying and gap.y < 1.0: G.input.set_held(&"up", false); G.input.set_held(&"down", true)
				else: G.input.set_held(&"down", false); G.input.set_held(&"up", false)
				G.input.set_held(&"attack", t % 22 < 3 and flat < 4.0)
				# Une salve de métal se pare au bouclier, elle ne s'esquive pas quatre fois de suite.
				G.input.set_held(&"arcane", b._casting == &"metal" and b._t > 0.5)
				if b.armor > 0.0:
					var beam: bool = d[1] == &"givre"
					G.input.set_held(&"solaire", beam and flat < 25.0 and t % 200 < 120)
					G.input.set_held(&"onde", not beam and flat < 7.0 and t % 90 < 3)
				else: G.input.set_held(&"solaire", false); G.input.set_held(&"onde", t % 400 < 3 and flat < 6.0)
			await ticks(1)
			if p.health < health: taken += health - p.health
			health = p.health
		G.input.touch_stick = Vector2.ZERO
		G.input.release_all()
		print("  %s : %.0f s, %.0f dégâts reçus, %d défaite(s)" % [d[1], t / 60.0, taken, lost])
		ok(t < 60 * 300 and lost <= 4, "%s se bat avec les boutons" % d[1])
		m.abandon()
		await ticks(10)

func test_world() -> void:
	print("Ville vivante")
	if m.state == m.State.TITLE: m.new_game(1); m.abandon()
	m.progress.done[&"prologue"] = 1
	p.set_suited(true)
	go(m.Terrain.point(&"place_centrale") + Vector3.UP * 0.1)
	await ticks(30)
	for k in m.world.EVENTS:
		var won: int = m.progress.stats.delits
		# Une charge de grue n'a de sens qu'à portée d'un chantier.
		go(m.Terrain.point(&"chantier" if k == &"grue" else &"place_centrale") + Vector3.UP * 0.1)
		await ticks(10)
		var tries := 0
		while not m.world.launch(k) and tries < 12: tries += 1; await ticks(10)
		await ticks(4)
		ok(m.world.event.active, "délit %s lancé" % k)
		var keep = m.runner
		var n := 0
		while m.world.event_id != &"" and n < 60 * 120:
			n += 1
			m.runner = m.world.event
			await act(n % 4000 + 1)
			m.runner = keep
		m.runner = keep
		ok(m.progress.stats.delits == won + 1, "délit %s réglé (%.0f s)" % [k, n / 60.0])
		if n >= 60 * 120: m.world.stop_event()
		await ticks(5)
	# Une longue poursuite ne s'annule pas parce qu'on a quitté le quartier de départ.
	m.world.launch(&"poursuite")
	await ticks(4)
	var van: Node3D = m.world.event.actor(&"fourgon")
	m.world._center = van.global_position + Vector3(900, 0, 0)
	go(van.global_position + Vector3(0, 12, 0))
	await ticks(3)
	ok(m.world.event.active, "la poursuite suit le fourgon")
	m.world.stop_event()
	ok(m.progress.stats.delits >= 4, "délits comptés : %d" % m.progress.stats.delits)
	var before: int = m.progress.found.size()
	# Le fourgon s'est arrêté au hasard : on va d'abord vers un objet pas encore trouvé, le temps que le quartier le pose.
	for s in m.world.Lore.SPOTS:
		if m.progress.found.has(s[0]): continue
		go(m.Terrain.place(s[3]).origin + Vector3.UP * 0.2)
		for k in 60 * 8:
			await ticks(1)
			if m.world._items.has(s[0]): break
		if m.world._items.has(s[0]): go(m.world._items[s[0]].pos + Vector3(0, 0, 6)); break
	await ticks(4)
	ok(not m.world.visible_items().is_empty(), "un objet proche est signalé")
	for i in m.world.visible_items().slice(0, 3):
		go(i.pos)
		await ticks(8)
	ok(m.progress.found.size() > before, "objets ramassés en passant dessus")

## Un parcours en anneaux volé pour de vrai : cap sur l'anneau, accélération tenue.
func test_races() -> void:
	print("Défis de vol")
	if m.state == m.State.TITLE: m.new_game(1); m.abandon()
	m.progress.done[&"prologue"] = 1
	m.world.stop_event()
	m.world._next = 9999.0
	p.set_suited(true)
	await ticks(20)
	for r in m.World.Lore.RACES:
		go(m.world._races[r[0]] + Vector3.UP * 0.1)
		await ticks(20)
		await press(&"interact", 3)
		ok(m.world.event_id == r[0], "défi %s lancé par son bouton" % r[1])
		await press(&"up", 30)
		var t := 0
		while m.world.event_id == r[0] and t < 60 * 150:
			t += 1
			var s = m.world.event.step
			if s and s.i < s.rings.size():
				var d: Vector3 = s.rings[s.i].global_position - p.global_position - Vector3.UP
				# Viser derrière l'anneau quand on est tout près, pour le traverser.
				var axis: Vector3 = -s.rings[s.i].global_basis.z
				if d.length() < 9.0: d += axis * 10.0 * (1.0 if axis.dot(d) >= 0.0 else -1.0)
				G.camera.yaw = atan2(-d.x, -d.z)
				G.camera.pitch = atan2(d.y, Vector2(d.x, d.z).length())
				G.input.touch_stick = Vector2(0, -1)
				var fast: bool = p.flying and d.length() > 26.0
				G.input.set_held(&"boost", fast)
				G.input.set_held(&"up", t % 40 < 25 if not p.flying else (not fast and d.y > 1.5))
				G.input.set_held(&"down", p.flying and not fast and d.y < -1.5)
			await ticks(1)
		G.input.touch_stick = Vector2.ZERO
		G.input.release_all()
		var got = m.progress.medals.get(r[0])
		ok(got != null, "défi %s terminé en volant" % r[1])
		if got != null: print("  %s : %.1f s, médaille « %s », seuils %s" % [r[1], got, m.World.medal(r, got), m.World.times(r).map(func(x): return snappedf(x, 0.1))])
		await ticks(20)

func test_leaks() -> void:
	print("Nœuds")
	if m.state == m.State.TITLE: m.new_game(1); m.abandon()
	await ticks(400)
	var base := get_tree().get_node_count()
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for i in 4:
		m.start_mission(&"fourgon", 2)
		await ticks(90)
		m.start_mission(&"ascension", 3)
		await ticks(90)
		m.abandon()
		G.hud.menus.open(&"pause"); await ticks(3); G.hud.menus.open(&"carnet"); await ticks(3); G.hud.menus.close()
	await ticks(500)
	var after := get_tree().get_node_count()
	ok(after - base < 60, "nœuds stables : %d puis %d" % [base, after])
	ok(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - orphans < 5, "aucun orphelin nouveau (%d)" % (Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - orphans))
