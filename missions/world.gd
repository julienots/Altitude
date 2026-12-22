extends Node3D
## La ville entre les missions : délits, objets à trouver, défis de vol, passants reconnaissants.
const Runner := preload("res://missions/runner.gd")
const Terrain := preload("res://missions/terrain.gd")
const Models := preload("res://missions/models.gd")
const Lore := preload("res://missions/lore.gd")
const Npc := preload("res://missions/npc.gd")
const Cat := preload("res://missions/cat.gd")
const Story := preload("res://missions/story.gd")

const EVENTS := [&"braquage", &"poursuite", &"accident", &"incendie", &"grue", &"chat", &"agression"]
var missions: Missions
var event: Node3D                    # runner du délit ou du défi en cours
var event_id: StringName = &""
var race: Array = []
var _next := 35.0
var _last: StringName = &""
var _center := Vector3.ZERO
var _items := {}                     # id -> {node, pos}
var _scan := 0.0
var _scan_i := 0
var _races := {}
var _crowd: Array = []
var _thanks_in := 0.0

func setup() -> void:
	event = Runner.new()
	event.missions = missions
	event.minor = true
	event.name = "Delit"
	add_child(event)
	event.succeeded.connect(_won)
	event.failed.connect(_lost)

func reset() -> void:
	stop_event()
	for i in _items: if is_instance_valid(_items[i].node): _items[i].node.queue_free()
	_items.clear()
	for r in _races: missions.unmark(self, r); missions.withdraw(self, r)
	_races.clear()
	for c in _crowd: if is_instance_valid(c): c.queue_free()
	_crowd.clear()
	_next = 35.0

func _physics_process(dt: float) -> void:
	if not missions.playing(): return
	_items_tick(dt)
	if missions.runner.active: return
	_races_tick()
	_thank_tick(dt)
	if event.active:
		# Un délit s'abandonne en s'éloignant ; une poursuite se mesure au fourgon, pas à son départ.
		var van: Node3D = event.actor(&"fourgon")
		if van: _center = van.global_position
		var d := Game.player.global_position.distance_to(_center)
		if d > 380.0 and race.is_empty(): stop_event()
		return
	_next -= dt
	if _next <= 0.0:
		_next = randf_range(55.0, 100.0)
		var pool := EVENTS.filter(func(e: StringName) -> bool: return e != _last)
		if not launch(pool.pick_random()): _next = 6.0

func stop_event() -> void:
	if event_id == &"": return
	event.stop()
	event_id = &""
	race = []
	missions.bar = {}
	missions.unmark(self, &"defi")

# --- Délits ---------------------------------------------------------------------------------------------------------

## Rend false quand le quartier ne s'y prête pas : pas de toit pour le chat, pas de grue à portée.
func launch(k: StringName) -> bool:
	stop_event()
	_last = k
	var p := Game.player.global_position
	var c := Terrain.free_spot(Game.city.random_street_point(Terrain.ground(p), 60.0, 130.0), 0.7)
	var def := _build(k, c)
	if def.is_empty(): return false
	event_id = k
	_center = c if not def.has("centre") else def.centre
	missions.toast.emit(def.titre, def.resume, def.icone)
	Sound.ui(&"ui_alerte")
	event.start(def)
	return true

func _hard() -> int: return clampi(int(missions.progress.done.size() / 4.0), 0, 2)

func _build(k: StringName, c: Vector3) -> Dictionary:
	var h := _hard()
	var street: String = Game.city.street_name(c)
	match k:
		&"braquage":
			var n := 3 + h
			return {"id": k, "titre": "Braquage", "resume": street, "icone": "alert-triangle", "xp": 45 + h * 15, "reputation": 4,
				"decor": func(r) -> void:
					r.prop(&"butin", "caisse", c + Vector3(1.4, 0, 0))
					r.npc(&"otage", &"civil_f_2", c + Vector3(-1.6, 0, 0.5), &"cower_loop"),
				"etapes": [{"type": &"combat", "texte": "Arrête les braqueurs", "vagues": [[[&"voyou", n - 1, c, {"idle": &"lean_loop"}], [&"tireur", 1 + int(h > 1), c + Vector3(4, 0, 3)]] + ([[&"costaud", 1, c + Vector3(-4, 0, 2)]] if h > 0 else [])],
					"apres": [["civile", ["C'était l'argent des bonbons du loto…", "J'ai eu le temps de compter mes regrets. Merci.", "Ils ont pris mon sandwich, aussi."].pick_random()]]}]}
		&"agression":
			return {"id": k, "titre": "Agression", "resume": street, "icone": "alert-triangle", "xp": 25, "reputation": 3,
				"decor": func(r) -> void: r.npc(&"victime", &"civil_h_4", c, &"cower_loop"),
				"etapes": [{"type": &"combat", "texte": "Dégage les agresseurs", "vagues": [[[&"voyou", 2 + int(h > 0), c + Vector3(0, 0, 1.5), {"idle": &"taunt"}]]],
					"fin": func(r) -> void: if r.actor(&"victime"): r.actor(&"victime").thank(Game.player),
					"apres": [["civil", ["Ils voulaient mon téléphone. Il marche même plus.", "Je faisais semblant d'avoir peur. Enfin, presque.", "Je peux vous raccompagner, moi, si vous voulez."].pick_random()]]}]}
		&"poursuite":
			return {"id": k, "titre": "Course-poursuite", "resume": "Un fourgon volé descend " + _lower(street), "icone": "car", "xp": 55, "reputation": 5,
				"etapes": [{"type": &"poursuite", "texte": "Arrête le fourgon", "depart": c, "arrivee": Game.city.random_street_point(c, 200.0, 420.0), "vie": 110.0 + h * 40, "vitesse": 16.0 + h * 2, "limite": 90.0, "trop_tard": "Le fourgon a filé."},
					{"type": &"combat", "texte": "Ils descendent", "alerte": true, "vagues": [[[&"voyou", 2, func() -> Vector3: return _behind(c)]]]}]}
		&"accident":
			return {"id": k, "titre": "Accident", "resume": street + ", conducteur coincé", "icone": "car", "xp": 40, "reputation": 5,
				"decor": func(r) -> void:
					var v: Node3D = r.prop(&"epave", "fourgon_caisse", c, {"explode": 1.6}, 0.8)
					v.body.position.y = -0.3
					v.body.rotation.z = 0.1
					r.fire(&"feu", c + Basis(Vector3.UP, 0.8) * Vector3(0, 0.6, -2.6), 1.0)
					r.npc(&"chauffeur", &"civil_h_2", Terrain.free_spot(c + Vector3(2.4, 0, 1.0)), &"cower_loop"),
				"etapes": [{"type": &"porter", "texte": "Éloigne le conducteur", "qui": [&"chauffeur"], "vers": Terrain.free_spot(c + Vector3(16, 0, 4)), "label": "Dégager", "limite": 45.0, "trop_tard": "Le réservoir a sauté.",
					"fin": func(r) -> void: r.get_tree().create_timer(1.2, false).timeout.connect(func() -> void: if is_instance_valid(r) and r.actor(&"epave"): r.actor(&"epave").destroy()),
					"apres": [["civil", ["Elle était neuve de mardi.", "J'avais la priorité. Je veux que ce soit écrit.", "Y a mes courses dedans… Laissez. Laissez les courses."].pick_random()]]}]}
		&"incendie":
			return {"id": k, "titre": "Départ de feu", "resume": street, "icone": "flame", "xp": 40, "reputation": 5,
				"decor": func(r) -> void:
					for i in 3: r.fire(StringName("feu%d" % i), Terrain.free_spot(c + [Vector3(-3, 0, 0), Vector3(3.5, 0, 1), Vector3(0, 0, -4)][i]), 1.1),
				"etapes": [{"type": &"eteindre", "texte": "Éteins les foyers", "feux": [&"feu0", &"feu1", &"feu2"], "limite": 75.0, "trop_tard": "Le feu a pris l'immeuble."}]}
		&"grue":
			var sites := [&"chantier", &"port_grues"].filter(func(w: StringName) -> bool: return Terrain.place(w).origin.distance_to(Game.player.global_position) < 330.0)
			if sites.is_empty(): return {}
			var base := Terrain.spot(sites.pick_random(), Vector3(0, 0, 8), 1.0)
			var up := base + Vector3.UP * 17.0
			return {"id": k, "titre": "Charge instable", "resume": "Un câble de grue lâche au-dessus des ouvriers", "icone": "crane", "xp": 50, "reputation": 6, "centre": base,
				"decor": func(r) -> void:
					var load_node: Node3D = r.prop(&"charge", "poutrelles", up, {}, 0.4)
					_cable(load_node)
					for i in 3: r.npc(StringName("ouvrier%d" % i), [&"civil_h_1", &"civil_h_3", &"civil_h_5"][i], Terrain.free_spot(base + Vector3(i * 1.6 - 1.6, 0, 1)), [&"talk_1", &"point", &"phone_loop"][i]),
				"etapes": [{"type": &"agir", "texte": "Rattrape la charge en vol", "points": [{"ou": &"charge"}], "label": "Retenir la charge", "duree": 2.6, "rayon": 5.0, "geste": &"cast_pull_loop", "limite": 70.0, "trop_tard": "Le câble a cédé.",
					"fin": func(r) -> void:
						var l: Node3D = r.actor(&"charge")
						if l: l.create_tween().tween_property(l, "global_position", base + Vector3(7, 0, 0), 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT),
					"apres": [["civil", "On t'avait dit, Gérard. On t'avait dit pour le câble."]]}, {"type": &"attendre", "duree": 2.4}]}
		&"chat":
			var roof := Terrain.roof(c, 4.0, 60.0, randi(), 8.0)
			if not roof.is_finite(): return {}
			return {"id": k, "titre": "Urgence absolue", "resume": "Un chat sur un toit. Un gamin en larmes.", "icone": "cat", "xp": 20, "reputation": 3, "centre": c,
				"decor": func(r) -> void:
					var cat: Node3D = Cat.new()
					cat.position = roof
					r.put(&"chat", cat)
					r.npc(&"gamin", &"civil_h_1", c, &"point"),
				"etapes": [{"type": &"porter", "texte": "Récupère le chat", "texte_porte": "Rends-le au gamin", "qui": [&"chat"], "vers": c + Vector3(1.2, 0, 0), "label": "Prendre le chat",
					"pris": [["noctis", ["Oui, oui. Moi non plus, j'avais pas prévu ça.", "Les griffes. Dans l'armure. Bravo.", "Samir, pas un mot."].pick_random()]],
					"fin": func(r) -> void: if r.actor(&"gamin"): r.actor(&"gamin").thank(Game.player),
					"apres": [["gamin", ["Il s'appelle Turbo ! Il fait ça tous les mardis !", "Merci monsieur ! Il descend tout seul, d'habitude !", "Il t'a griffé ? Il griffe que les gens qu'il aime."].pick_random()]]}]}
	return {}

static func _lower(s: String) -> String: return s.substr(0, 1).to_lower() + s.substr(1) if not s.is_empty() else "la rue"

func _behind(c: Vector3) -> Vector3:
	var v: Node3D = event.actor(&"fourgon")
	return Terrain.free_spot(v.global_position - v.forward() * 5.5, 0.6) if v else c

func _cable(n: Node3D) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.03; c.bottom_radius = 0.03; c.height = 30.0; c.radial_segments = 6
	m.mesh = c
	m.position.y = 17.7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.08, 0.09)
	m.material_override = mat
	n.add_child(m)

func _won(def: Dictionary) -> void:
	if not race.is_empty(): _race_done(); return
	missions.progress.stats.delits += 1
	missions.progress.gain(def.xp)
	missions.progress.respect(def.reputation)
	missions.toast.emit(def.titre + " : réglé", "+%d XP" % def.xp, "check")
	Sound.ui(&"ui_reussite")
	_cheer()
	_close_later()

func _lost(reason: String) -> void:
	var was_race := not race.is_empty()
	missions.toast.emit("Raté" if not was_race else "Défi manqué", reason, "x")
	if not was_race: missions.progress.respect(-1)
	stop_event()

func _close_later() -> void:
	var id := event_id
	event_id = &""
	# Les acteurs restent le temps de dire merci, puis s'en vont.
	get_tree().create_timer(9.0, false).timeout.connect(func() -> void: if event_id == &"" and not event.active: event.clear_stage())
	if id == &"": return

func _cheer() -> void:
	for c in _crowd: if is_instance_valid(c): c.queue_free()
	_crowd.clear()
	var p := Game.player.global_position
	var n := 2 if missions.progress.reputation < 40 else 4
	for i in n:
		var a := randf() * TAU
		var looks: Array[StringName] = [&"civil_h_1", &"civil_f_1", &"civil_h_6", &"civil_f_4", &"civil_f_3"]
		var at := Terrain.free_spot(Terrain.ground(p) + Vector3(cos(a), 0, sin(a)) * randf_range(5.0, 8.0))
		if at.distance_to(Terrain.ground(p)) > 14.0: continue
		var c := Npc.create(looks.pick_random(), at, &"cheer")
		add_child(c)
		c.watch = Game.player
		_crowd.append(c)
	if not _crowd.is_empty():
		missions.bark(_crowd[0], Lore.THANKS.pick_random())
		if missions.progress.reputation >= 15 and randf() < 0.5: _tip_off(_crowd[-1])
	get_tree().create_timer(12.0, false).timeout.connect(func() -> void:
		for c in _crowd: if is_instance_valid(c): c.walk_to(Game.city.random_street_point(c.global_position, 15.0, 40.0)))

## Un habitant bien disposé indique un objet caché du quartier.
func _tip_off(who: Node3D) -> void:
	for s in Lore.SPOTS:
		if missions.progress.found.has(s[0]) or missions.progress.found.has(StringName("vu_" + s[0])): continue
		if Terrain.place(s[3]).origin.distance_to(Game.player.global_position) < 500.0:
			missions.progress.found[StringName("vu_" + s[0])] = true
			missions.bark(who, "J'ai vu un truc briller, vers là-bas. Regardez votre carte.")
			return

func _thank_tick(dt: float) -> void:
	_thanks_in -= dt
	if _thanks_in > 0.0: return
	_thanks_in = randf_range(18.0, 40.0)
	if missions.progress.reputation < 40 or not Game.player.suited or Game.player.speed > 6.0: return
	for c in _crowd:
		if is_instance_valid(c) and c.global_position.distance_to(Game.player.global_position) < 12.0:
			missions.bark(c, Lore.THANKS.pick_random())
			return

# --- Objets ---------------------------------------------------------------------------------------------------------

## Position connue d'un objet, ou INF tant que son quartier n'est pas chargé.
func item_pos(id: StringName) -> Vector3: return _items[id].pos if _items.has(id) else Vector3.INF

func visible_items() -> Array:
	var l := []
	for s in Lore.SPOTS:
		if missions.progress.found.has(s[0]) or not _items.has(s[0]): continue
		var at: Vector3 = _items[s[0]].pos
		var d := at.distance_to(Game.player.global_position)
		if d < 45.0 or (d < 400.0 and missions.progress.has(&"rapace")) or missions.progress.found.has(StringName("vu_" + s[0])): l.append({"id": s[0], "kind": s[1], "pos": at})
	return l

func _items_tick(dt: float) -> void:
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.12
		_scan_i = (_scan_i + 1) % Lore.SPOTS.size()
		var s: Array = Lore.SPOTS[_scan_i]
		if not _items.has(s[0]) and not missions.progress.found.has(s[0]):
			var t := Terrain.place(s[3])
			if t.origin.distance_to(Game.player.global_position) < 260.0: _place_item(s, t)
	for id in _items.keys():
		var e: Dictionary = _items[id]
		if not is_instance_valid(e.node): continue
		var d := Game.player.global_position.distance_to(e.pos)
		e.node.visible = d < 120.0
		if d < 120.0:
			e.node.get_child(0).rotation.y += dt * 1.3
			e.node.get_child(0).position.y = 1.0 + sin(Time.get_ticks_msec() * 0.002) * 0.08
		if d < 2.4: _collect(id)
		elif d > 420.0:
			e.node.queue_free()
			_items.erase(id)

func _place_item(s: Array, t: Transform3D) -> void:
	var at := Vector3.INF
	var seed_value: int = hash(String(s[0]))
	if s[6]: at = Terrain.roof(t.origin, s[4], s[5], seed_value)
	if not at.is_finite():
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var a := rng.randf() * TAU
		at = Terrain.free_spot(t.origin + Vector3(cos(a), 0, sin(a)) * rng.randf_range(s[4], minf(s[5], 24.0)), 0.5, t.origin.y)
	var n := Node3D.new()
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := Models.make({&"fragment": "fragment", &"journal": "tablette", &"secret": "fragment"}[s[1]]) if s[1] != &"secret" else Node3D.new()
	n.add_child(m)
	m.scale = Vector3.ONE * 1.5
	var glow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5)
	glow.mesh = q
	glow.material_override = Models.halo({&"fragment": Color(0.35, 0.7, 1.0, 0.6), &"journal": Color(1.0, 0.6, 0.25, 0.5), &"secret": Color(1.0, 0.9, 0.6, 0.6)}[s[1]])
	glow.position.y = 1.0
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(glow)
	add_child(n)
	n.global_position = at
	_items[s[0]] = {"node": n, "pos": at}

func _collect(id: StringName) -> void:
	var s: Array = Lore.SPOTS.filter(func(x: Array) -> bool: return x[0] == id)[0]
	var p := missions.progress
	p.found[id] = true
	if is_instance_valid(_items[id].node): _items[id].node.queue_free()
	_items.erase(id)
	Sound.ui(&"ui_collecte")
	match s[1]:
		&"fragment":
			p.gain(20)
			missions.found.emit(&"fragment", "Fragment d'armure : " + Lore.FRAGMENTS[s[2]], "%d sur 12" % count(&"fragment"))
			if count(&"fragment") >= 12 and p.unlock_tint(&"ivoire"): missions.toast.emit("Teinte Ivoire", "Les douze fragments sont réunis.", "fragment")
		&"journal":
			p.gain(15)
			missions.found.emit(&"journal", Lore.JOURNALS[s[2]][0], Lore.JOURNALS[s[2]][1])
		&"secret":
			p.gain(25)
			missions.found.emit(&"secret", Lore.SECRETS[s[2]][0], Lore.SECRETS[s[2]][1])
	missions.save()

func count(kind: StringName) -> int:
	return Lore.SPOTS.filter(func(x: Array) -> bool: return x[1] == kind and missions.progress.found.has(x[0])).size()

# --- Défis de vol ---------------------------------------------------------------------------------------------------

func _races_tick() -> void:
	if not missions.progress.done.has(&"prologue"): return
	for r in Lore.RACES:
		if _races.has(r[0]): continue
		var at := Terrain.spot(r[2], Vector3(9, 0, 5))
		_races[r[0]] = at
		missions.offer(self, r[0], at, 3.5, "Défi : " + r[1], 0.0, start_race.bind(r))
	for r in Lore.RACES:
		var near: bool = _races[r[0]].distance_to(Game.player.global_position) < 90.0 and not event.active
		if near: missions.mark(self, r[0], _races[r[0]] + Vector3.UP * 1.6, &"defi", "")
		else: missions.unmark(self, r[0])

func start_race(r: Array) -> void:
	if event.active: return
	stop_event()
	race = r
	event_id = r[0]
	if not Game.player.suited: Game.player.set_suited(true)
	var pts := func(_run) -> Array:
		var l := []
		var from: Vector3 = _races[r[0]] + Vector3.UP * 14.0
		for w in r[3]:
			var to := Terrain.place(w).origin + Vector3.UP * 16.0
			l.append_array(Story.arc(from, to, clampi(int(from.distance_to(to) / 60.0), 3, 6), 16.0))
			from = l[-1]
		return l
	var goal := times(r)
	event.start({"id": r[0], "titre": r[1], "xp": 30, "reputation": 1, "etapes": [
		{"type": &"anneaux", "texte": r[1], "points": pts, "rayon": 6.5, "limite": goal[2] * 1.5, "trop_tard": "Plus de temps. Recommence quand tu veux."}]})
	missions.toast.emit(r[1], "Or %s · argent %s · bronze %s" % [clock(goal[0]), clock(goal[1]), clock(goal[2])], "anneau")

static func clock(t: float) -> String: return ("%d:%04.1f" % [int(t / 60.0), fmod(t, 60.0)] if t >= 60.0 else "%.1f s" % t).replace(".", ",")

## Temps des médailles, tirés de la longueur réelle du parcours : ils restent justes si la ville bouge.
static func times(r: Array) -> Array:
	var from := Terrain.place(r[2]).origin
	var length := 14.0
	for w in r[3]:
		var to := Terrain.place(w).origin + Vector3.UP * 16.0
		length += from.distance_to(to) * 1.06
		from = to
	return [4.0 + length / 44.0, 6.0 + length / 30.0, 9.0 + length / 18.0]

static func medal(r: Array, t: float) -> String:
	var goal := times(r)
	return "or" if t <= goal[0] else ("argent" if t <= goal[1] else ("bronze" if t <= goal[2] else ""))

func _race_done() -> void:
	var r := race
	var t: float = event.elapsed
	var best := float(missions.progress.medals.get(r[0], INF))
	var m := medal(r, t)
	if t < best:
		missions.progress.medals[r[0]] = t
		missions.progress.gain({"or": 60, "argent": 40, "bronze": 25, "": 10}[m])
	missions.toast.emit("Médaille d'%s" % m if m in ["or", "argent"] else ("Médaille de bronze" if m == "bronze" else "Parcours fini"), clock(t) + ("  nouveau record" if t < best else ""), "trophy")
	Sound.ui(&"ui_reussite")
	stop_event()
	missions.save()
