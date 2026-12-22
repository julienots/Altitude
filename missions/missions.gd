class_name Missions extends Node3D
## Chef d'orchestre de l'aventure : partie, missions, dialogues, repères, interactions, progression, sauvegarde. L'interface lit cet état et ses signaux.
signal line(who: String, text: String, duration: float)       # réplique qui commence ; who vide = silence
signal choice_asked(question: String, options: Array)
signal cinema_changed(on: bool)
signal mission_started(def: Dictionary)
signal mission_ended(def: Dictionary, reward: Dictionary)
signal mission_failed(reason: String, minor: bool)
signal toast(title: String, text: String, icon: String)
signal tip_shown(text: String)
signal barked(who: Node3D, text: String)
signal found(kind: StringName, title: String, text: String)
signal state_changed(state: int)
signal saved
signal flashed(color: Color, duration: float)

const Save := preload("res://missions/save.gd")
const Progress := preload("res://missions/progress.gd")
const Squad := preload("res://missions/squad.gd")
const Runner := preload("res://missions/runner.gd")
const Cinema := preload("res://missions/cinema.gd")
const Story := preload("res://missions/story.gd")
const World := preload("res://missions/world.gd")
const Terrain := preload("res://missions/terrain.gd")

enum State {TITLE, PLAY, DEFEAT}

var state: int = State.TITLE
var progress := Progress.new()
var runner: Node3D              # histoire
var world: Node3D               # délits, objets, défis
var cinema: Node
var in_cinema := false
var boss: Enemy
var bar := {}                   # jauge d'objectif : {nom, source | valeur, danger}
var suspicion := -1.0
var carrying: Node3D
var markers := {}               # clé -> {pos|node, kind, label, owner}
var interactions := {}          # clé -> {node|pos, r, label, hold, cb, gesture, owner}
var current: Dictionary = {}    # interaction à portée
var current_key: StringName = &""
var hold_ratio := 0.0
var waypoint := Vector3.INF
var current_id: StringName = &""   # mission en cours

var _queue: Array = []
var _line_left := 0.0
var _saying := false
var _choice: Callable
var _choice_options: Array = []
var _autosave := 45.0
var _tint_mats: Array = []
var _pending_warm := true
var _last_bark := ""
var _bark_at := -9.0

func _init() -> void:
	name = "Aventure"

func setup() -> void:
	cinema = Cinema.new()
	cinema.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(cinema)
	runner = Runner.new()
	runner.missions = self
	runner.name = "Histoire"
	add_child(runner)
	runner.succeeded.connect(_on_success)
	runner.failed.connect(_on_failure)
	world = World.new()
	world.missions = self
	world.name = "Monde"
	add_child(world)
	world.setup()
	progress.level_up.connect(func(l: int) -> void:
		toast.emit("Niveau %d" % l, "Un point de compétence à dépenser.", "star")
		Sound.ui(&"ui_niveau")
		_apply_progress()
		Game.player.heal(9999.0))
	progress.reputation_up.connect(func(t: String) -> void: toast.emit(t, "Port Azur te connaît mieux.", "user-bolt"))
	Game.input.pressed.connect(_on_pressed)
	Game.input.released.connect(_on_released)
	var p := Game.player
	p.defeated.connect(_on_player_defeated)
	p.suit_changed.connect(func(_on: bool) -> void: _apply_tint())
	p.combo_changed.connect(_on_combo)
	p.damaged.connect(_on_damaged)
	p.landed.connect(_on_landed)
	Game.settings_changed.connect(_on_settings)
	p.freeze(true)
	title_view()

# --- Partie ---------------------------------------------------------------------------------------------------------

func playing() -> bool: return state == State.PLAY

func title_view() -> void:
	_set_state(State.TITLE)
	Game.input.enabled = false
	Sound.music(&"menu")
	if Game.player.avatar: Game.player.avatar.visible = true
	# Le héros attend sur le toit de la tour ; la caméra tourne lentement autour de lui et de la ville.
	Game.player.set_suited(true)
	place_player(&"tour_helion_toit")
	Game.player.freeze(true)
	cinema.play([
		{"sur": &"joueur", "de": Vector3(2.0, 1.2, 3.8), "a": Vector3(-0.6, 1.5, 4.4), "vise": Vector3(1.5, 1.7, -3), "duree": 16.0, "fov": 44.0, "doux": false},
		{"sur": &"tour_helion_toit", "de": Vector3(60, 24, 70), "a": Vector3(20, 30, 92), "vise": Vector3(12, -4, 0), "duree": 16.0, "fov": 46.0, "doux": false, "mur": false},
		{"sur": &"joueur", "de": Vector3(1.2, 1.35, -2.8), "a": Vector3(2.4, 1.5, -2.2), "vise": Vector3(0.9, 1.45, 0), "duree": 14.0, "fov": 34.0, "doux": false}], runner.frame, true)

func has_save() -> bool: return Save.exists()

func new_game(difficulty := 1) -> void:
	_leave_all()
	progress.from_dict({"difficulte": difficulty})
	waypoint = Vector3.INF
	Game.player.set_suited(false)
	_begin_play()
	start_mission(&"prologue")

func continue_game() -> bool:
	var d := Save.read()
	if d.is_empty(): return false
	_leave_all()
	progress.from_dict(d.get("progression", {}))
	if Game.city:
		Game.city.set_time(clampf(float(d.get("heure", 17.5)), 0.0, 24.0))
		Game.city.set_weather(StringName(str(d.get("meteo", "clair"))))
	Game.player.set_suited(bool(d.get("armure", false)))
	_begin_play()
	var id := StringName(str(d.get("mission", "")))
	if Story.find(id).is_empty():
		var at = d.get("position", [])
		if at is Array and at.size() == 3 and Vector3(at[0], at[1], at[2]).is_finite(): place_player(Vector3(at[0], at[1], at[2]))
		else: place_player(&"appartement_noe")
		_free_roam()
	else: start_mission(id, int(d.get("etape", 0)))
	if Save.recovered: toast.emit("Partie récupérée", "Le dernier fichier était abîmé, la copie de secours a pris le relais.", "refresh")
	return true

func _begin_play() -> void:
	cinema.stop()
	_set_state(State.PLAY)
	Game.input.enabled = true
	Game.player.freeze(false)
	Game.player.revive(1.0)
	_apply_progress()
	_autosave = 45.0

func _leave_all() -> void:
	runner.stop()
	world.reset()
	current_id = &""
	hush()
	set_cinema(false)
	cinema.stop()
	bar = {}
	boss = null
	suspicion = -1.0
	carrying = null
	markers.clear()
	interactions.clear()
	_choice = Callable()

func quit_to_title() -> void:
	save()
	_leave_all()
	Game.player.freeze(true)
	title_view()

func snapshot() -> Dictionary:
	var p := Game.player
	var at := p.global_position if p.is_on_floor() else Terrain.ground(p.global_position)
	return {"progression": progress.to_dict(), "position": [at.x, at.y + 0.1, at.z], "armure": p.suited,
		"heure": Game.city.time_of_day if Game.city else 17.5, "meteo": String(Game.city.weather) if Game.city else "clair",
		"mission": String(current_id), "etape": runner.checkpoint if current_id != &"" else 0}

func save() -> bool:
	if state == State.TITLE: return false
	var ok := Save.write(snapshot())
	if ok: saved.emit()
	return ok

func _notification(what: int) -> void:
	# Android peut tuer l'application dès qu'elle passe derrière : on écrit tout de suite.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST] and is_node_ready() and Game.player: save()

func _set_state(s: int) -> void:
	state = s
	state_changed.emit(s)

func place_player(where) -> void:
	var at := Terrain.point(where)
	var yaw := Game.player.heading
	if where is StringName: yaw = Terrain.place(where).basis.get_euler().y
	elif where is Array: yaw = Terrain.place(where[0]).basis.get_euler().y
	Game.player.teleport(Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * 0.05))
	if Game.city: Game.city.update_focus(at, Vector3.ZERO)

# --- Missions -------------------------------------------------------------------------------------------------------

func start_mission(id: StringName, at := 0) -> void:
	var def := Story.find(id)
	if def.is_empty(): return
	world.stop_event()
	current_id = id
	unmark(self, &"histoire")
	clear_interactions(self)
	mission_started.emit(def)
	Sound.ui(&"ui_mission")
	runner.start(def, clampi(at, 0, def.etapes.size() - 1))
	save()

func retry() -> void:
	if state != State.DEFEAT: return
	_revive()
	if current_id != &"": runner.retry()
	else:
		place_player(&"hopital")
		_free_roam()

func abandon() -> void:
	runner.stop()
	current_id = &""
	hush()
	set_cinema(false)
	cinema.stop()
	bar = {}
	boss = null
	suspicion = -1.0
	if state == State.DEFEAT: _revive()
	Game.player.freeze(false)
	_free_roam()
	save()

func _revive() -> void:
	hush()
	bar = {}
	boss = null
	suspicion = -1.0
	carrying = null
	_set_state(State.PLAY)
	Game.input.enabled = true
	Game.player.revive(1.0)
	Game.player.freeze(false)
	if Game.player.powers: Game.player.powers.energy = 100.0

func _on_success(def: Dictionary) -> void:
	var first := not progress.done.has(def.id)
	progress.done[def.id] = int(progress.done.get(def.id, 0)) + 1
	var xp: int = def.get("xp", 100) if first else int(def.get("xp", 100) * 0.4)
	var rep: int = def.get("reputation", 6) if first else 1
	current_id = &""
	var reward := {"xp": xp, "reputation": rep, "duree": runner.elapsed, "essais": runner.attempts, "teinte": ""}
	if first and def.has("teinte") and progress.unlock_tint(def.teinte): reward.teinte = Progress.TINTS[def.teinte].nom
	runner.stop()
	bar = {}
	suspicion = -1.0
	progress.gain(xp)
	progress.respect(rep)
	Sound.music(&"triomphe")
	mission_ended.emit(def, reward)
	_free_roam()
	save()

func _on_failure(reason: String) -> void: _defeat(reason, false)

func _defeat(reason: String, minor: bool) -> void:
	if state != State.PLAY: return
	progress.stats.defaites += 1
	hush()
	set_cinema(false)
	cinema.stop()
	Sound.music(&"silence")
	Sound.ui(&"ui_echec")
	_set_state(State.DEFEAT)
	Game.input.enabled = false
	Game.input.release_all()
	mission_failed.emit(reason, minor)

func _on_player_defeated() -> void:
	if state != State.PLAY: return
	if runner.active: runner.fail("Noctis est à terre.")
	else:
		world.stop_event()
		_defeat("Noctis est à terre.", true)

## Prochaine mission de l'histoire, ou {} si tout est terminé.
func next_mission() -> Dictionary:
	for d in Story.missions():
		if not progress.done.has(d.id): return d
	return {}

func _free_roam() -> void:
	Sound.music(&"calme")
	var d := next_mission()
	unmark(self, &"histoire")
	withdraw(self, &"histoire")
	if d.is_empty(): return
	var at := Terrain.point(d.lieu)
	mark(self, &"histoire", at + Vector3.UP * 1.4, &"histoire", d.titre)
	offer(self, &"histoire", at, 4.5, d.get("appel", "Commencer"), 0.0, func() -> void: start_mission(d.id))

## Avant l'accident, Noé n'a pas d'armure à appeler.
func awakened() -> bool: return progress.done.has(&"prologue") or (current_id == &"prologue" and runner.index >= 6)

func roaming() -> bool: return playing() and not runner.active and not in_cinema

# --- Dialogues ------------------------------------------------------------------------------------------------------

func say(lines: Array, urgent := false) -> void:
	if urgent:
		_queue.clear()
		_line_left = 0.0
	for l in lines: _queue.append(l)
	if _line_left <= 0.0: _next_line()

func _next_line() -> void:
	if _queue.is_empty():
		if _saying: line.emit("", "", 0.0)
		_saying = false
		_line_left = 0.0
		return
	var l: Array = _queue.pop_front()
	_line_left = l[2] if l.size() > 2 else clampf(1.1 + String(l[1]).length() * 0.052, 1.8, 7.5)
	_saying = true
	line.emit(l[0], l[1], _line_left)
	Sound.ui(&"ui_dialogue")

func talking() -> bool: return _saying

func skip_line() -> void: if _saying: _next_line()

func skip_all() -> void:
	_queue.clear()
	if _saying: _next_line()
	if runner.step is Runner.Steps.Scene: runner.step.done = true

func hush() -> void:
	tip_shown.emit("")
	_queue.clear()
	_saying = false
	_line_left = 0.0
	line.emit("", "", 0.0)

func tip(text: String) -> void: tip_shown.emit(text)
## Cri lancé par un figurant. Une bande ne parle pas d'une seule voix : un à la fois, jamais deux fois la même phrase de suite.
func bark(who: Node3D, text: String) -> void:
	var now := Time.get_ticks_msec() * 0.001
	if text == _last_bark and now - _bark_at < 12.0 or now - _bark_at < 1.1: return
	_last_bark = text
	_bark_at = now
	barked.emit(who, text)

func flash(c: Color, d: float) -> void: flashed.emit(c, d)

func quake(n: float) -> void:
	if Game.fx and Game.camera: Game.fx.shake.emit(n, Game.camera.global_position)
	Sound.at(&"seisme", Game.player.global_position)

## Zone de danger au sol, remplie au rythme de l'attaque annoncée.
func warn_ground(at: Vector3, radius: float, delay: float) -> void:
	if radius < 0.6: return
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * radius * 2.0
	m.mesh = q
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://missions/danger.gdshader")
	m.material_override = mat
	add_child(m)
	m.global_position = Terrain.ground(at) + Vector3.UP * 0.06
	var t := m.create_tween()
	t.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"avance", v), 0.0, 1.0, maxf(delay, 0.1))
	t.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"opacite", v), 1.0, 0.0, 0.2)
	t.tween_callback(m.queue_free)

func ask(question: String, options: Array, cb: Callable) -> void:
	_choice = cb
	_choice_options = options
	choice_asked.emit(question, options)

func choose(id: StringName) -> void:
	if not _choice.is_valid(): return
	var cb := _choice
	_choice = Callable()
	cb.call(id)

func choosing() -> bool: return _choice.is_valid()

func set_cinema(on: bool) -> void:
	if in_cinema == on: return
	in_cinema = on
	Game.input.enabled = not on and state == State.PLAY
	if on: Game.input.release_all()
	cinema_changed.emit(on)

# --- Repères et interactions ----------------------------------------------------------------------------------------

static func _key(owner_node: Object, id: StringName) -> StringName: return StringName("%d:%s" % [owner_node.get_instance_id(), id])

func mark(o: Object, id: StringName, where, kind: StringName, label: String) -> void:
	var k := _key(o, id)
	if markers.has(k): return
	markers[k] = {"node" if where is Node3D else "pos": where, "kind": kind, "label": label, "owner": o}

func unmark(o: Object, id: StringName) -> void: markers.erase(_key(o, id))
func clear_markers(o: Object) -> void: for k in markers.keys(): if markers[k].owner == o: markers.erase(k)

static func marker_pos(e: Dictionary) -> Vector3:
	if e.has("node"):
		if not is_instance_valid(e.node): return Vector3.INF
		if e.node is Enemy: return e.node.chest() + Vector3.UP * 1.1
		return e.node.global_position + Vector3.UP * (2.0 if e.node is CharacterBody3D else 1.4)
	return e.pos

func offer(o: Object, id: StringName, where, r: float, label: String, hold: float, cb: Callable, gesture: StringName = &"") -> void:
	interactions[_key(o, id)] = {"node" if where is Node3D else "pos": where, "r": r, "label": label, "hold": hold, "cb": cb, "geste": gesture, "owner": o}

func withdraw(o: Object, id: StringName) -> void:
	var k := _key(o, id)
	if current_key == k: _drop_current()
	interactions.erase(k)

func clear_interactions(o: Object) -> void:
	for k in interactions.keys():
		if interactions[k].owner == o:
			if current_key == k: _drop_current()
			interactions.erase(k)

func holding(o: Object, id: StringName) -> bool:
	return current_key == _key(o, id) and Game.input.is_held(&"interact")

func _drop_current() -> void:
	if not current.is_empty() and current.geste != &"" and Game.player.avatar and Game.player.avatar.current_action() == current.geste: Game.player.avatar.stop_action()
	current = {}
	current_key = &""
	hold_ratio = 0.0

func _find_interaction() -> void:
	var p := Game.player.global_position
	var best: StringName = &""
	var score := INF
	if playing() and not in_cinema and not choosing():
		for k in interactions:
			var i: Dictionary = interactions[k]
			if i.has("node") and not is_instance_valid(i.node): continue
			var at: Vector3 = i.node.global_position if i.has("node") else i.pos
			var d := Vector2(at.x - p.x, at.z - p.z).length()
			if d < i.r and absf(at.y - p.y) < 3.0 and d < score: score = d; best = k
	if best != current_key:
		_drop_current()
		if best != &"":
			current_key = best
			current = interactions[best]

func _on_pressed(a: StringName) -> void:
	if a == &"interact" and not current.is_empty() and playing():
		if current.geste != &"" and Game.player.avatar: Game.player.avatar.play(current.geste)
		if float(current.hold) <= 0.0: _fire_interaction()

func _on_released(a: StringName) -> void:
	if a == &"interact":
		hold_ratio = 0.0
		if not current.is_empty() and current.geste != &"" and Game.player.avatar: Game.player.avatar.stop_action()

func _fire_interaction() -> void:
	var cb: Callable = current.cb
	_drop_current()
	if cb.is_valid(): cb.call()

# --- Vie de la partie -----------------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	Squad.tick(dt)
	if state != State.PLAY or Game.player == null: return
	progress.stats.secondes += dt
	_find_interaction()
	if not current.is_empty() and float(current.hold) > 0.0:
		if Game.input.is_held(&"interact"):
			hold_ratio = minf(1.0, hold_ratio + dt / float(current.hold))
			if hold_ratio >= 1.0: _fire_interaction()
		else: hold_ratio = maxf(0.0, hold_ratio - dt * 2.0)
	if _saying:
		_line_left -= dt
		if _line_left <= 0.0: _next_line()
	_autosave -= dt
	if _autosave <= 0.0:
		_autosave = 60.0
		if boss == null and Game.player.is_on_floor(): save()
	_skill_tick(dt)
	if waypoint.is_finite() and Vector2(waypoint.x - Game.player.global_position.x, waypoint.z - Game.player.global_position.z).length() < 14.0: set_waypoint(Vector3.INF)

func set_waypoint(at: Vector3) -> void:
	waypoint = at
	unmark(self, &"repere")
	if at.is_finite(): mark(self, &"repere", at + Vector3.UP * 2.0, &"repere", "")

# --- Effets de la progression ---------------------------------------------------------------------------------------

func _apply_progress() -> void:
	var p := Game.player
	p.max_health = progress.max_health()
	p.damage_factor = (1.0 + (progress.level - 1) * 0.02) * (1.2 if progress.has(&"poings") else 1.0)
	p.speed_factor = 1.12 if progress.has(&"vitesse") else 1.0
	p.armor_factor = 0.8 if progress.has(&"cuirasse") else 1.0
	p.health = minf(p.health, p.max_health)
	_apply_tint()

func buy_skill(s: StringName) -> bool:
	if not progress.buy(s): return false
	_apply_progress()
	Sound.ui(&"ui_reussite")
	save()
	return true

func wear(t: StringName) -> void:
	if not progress.tints.has(t): return
	progress.tint = t
	_apply_tint()
	save()

func set_difficulty(d: int) -> void:
	progress.difficulty = clampi(d, 0, 2)
	progress.changed.emit()

func _skill_tick(dt: float) -> void:
	var p := Game.player
	if p.powers == null: return
	var e := p.powers.energy
	if progress.has(&"courants") and p.flying and p.speed > 40.0: e += 7.0 * dt
	if progress.has(&"cellules") and p.powers.active == &"": e += 5.0 * dt
	p.powers.energy = minf(100.0, e)
	if progress.has(&"recharge"):
		for k in p.powers.cooldowns:
			var c = p.powers.cooldowns[k]
			if (c is float or c is int) and c > 0.0: p.powers.cooldowns[k] = maxf(0.0, c - dt * 0.43)

func _on_combo(n: int) -> void:
	if n >= 5 and progress.has(&"cadence"): Game.player.heal(1.6)

func _on_damaged(h: Hit) -> void:
	# Les pouvoirs des boss viennent d'un autre module : la difficulté s'applique ici.
	if h.source == boss and boss != null and progress.difficulty == 0 and Game.player.health > 0.0: Game.player.heal(h.amount * 0.5)

func _on_landed(fall: float) -> void:
	if not progress.has(&"seisme") or fall < 20.0 or not Game.player.suited: return
	var at := Game.player.global_position
	for e in get_tree().get_nodes_in_group(&"ennemis"):
		var d: Vector3 = e.global_position - at
		if d.length() < 8.0: e.take_hit(Hit.make(30.0, &"slam", d + Vector3.UP * 3.0, e.global_position + Vector3.UP, 13.0, Game.player, true))
	if Game.fx: Game.fx.crack(at, Vector3.UP, 6.0)

func on_foe_down(e: Enemy, how: StringName) -> void:
	if not e.reward: return
	progress.stats.neutralises += 1
	progress.gain(int(e.spec.xp))
	if how == &"reddition": progress.respect(1)
	if progress.has(&"reprise") and Game.player.powers: Game.player.powers.energy = minf(100.0, Game.player.powers.energy + 12.0)

func _on_settings() -> void: pass

## La teinte multiplie la matière de l'armure sans toucher au front de transformation.
func _apply_tint() -> void:
	var a := Game.player.avatar if Game.player else null
	if a == null: return
	var c: Color = Progress.TINTS[progress.tint].couleur
	for m in a.suit_meshes:
		if not is_instance_valid(m) or m.mesh == null: continue
		for i in m.mesh.get_surface_count():
			var mat: Material = m.get_surface_override_material(i)
			if mat == null: mat = m.material_override if m.material_override else m.mesh.surface_get_material(i)
			if mat == null: continue
			# Sur place, jamais sur une copie : Transformation garde ainsi la main sur les mêmes matières.
			if not mat.has_meta(&"teinte_base"): mat.set_meta(&"teinte_base", mat.albedo_color if mat is BaseMaterial3D else Color.WHITE)
			if mat is BaseMaterial3D: mat.albedo_color = mat.get_meta(&"teinte_base") * c
			elif mat is ShaderMaterial:
				for u in [&"teinte", &"tint", &"couleur_armure"]:
					if mat.shader and mat.shader.get_shader_uniform_list().any(func(x: Dictionary) -> bool: return x.name == u): mat.set_shader_parameter(u, c)
