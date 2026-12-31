class_name Enemy extends CharacterBody3D
## Adversaire au sol : perception, placement en groupe, coups annoncés, encaissement, chute, peur, fuite, reddition.
## Les drones (drone.gd) et les boss (boss.gd) en héritent.
signal finished(enemy: Enemy, how: StringName)       # ko, reddition, fuite, eau
signal spotted(enemy: Enemy)                         # le joueur est repéré
signal threat(enemy: Enemy, delay: float, unblockable: bool)
signal hurt(enemy: Enemy, hit: Hit)

const Squad := preload("res://missions/squad.gd")
const Terrain := preload("res://missions/terrain.gd")
const Gear := preload("res://missions/gear.gd")
const Bolt := preload("res://missions/bolt.gd")

enum State {POST, SUSPECT, ALERT, FIGHT, WINDUP, STRIKE, AIM, CHARGE, DODGE, STAGGER, DOWN, RISE, FLEE, YIELD, OUT, HELD, SCRIPT}

const GRAVITY := 24.0
const HEIGHT := 1.82
const KINDS := {
	&"voyou": {"nom": "Voyou", "looks": [&"voyou_1", &"voyou_2", &"voyou_3", &"voyou_4"], "vie": 55.0, "vitesse": 5.4, "courage": 0.7, "cadence": 1.5, "xp": 8, "vue": 26.0,
		"esquive": 0.12, "aplomb": 14.0, "taille": 1.0, "coups": [
			{"action": &"punch_1", "degats": 7.0, "allonge": 1.55, "annonce": 0.42, "force": 3.0},
			{"action": &"punch_2", "degats": 7.0, "allonge": 1.55, "annonce": 0.42, "force": 3.0},
			{"action": &"kick_1", "degats": 10.0, "allonge": 1.8, "annonce": 0.55, "force": 5.0}]},
	&"tireur": {"nom": "Tireur", "looks": [&"voyou_2", &"voyou_4"], "vie": 45.0, "vitesse": 4.8, "courage": 0.55, "cadence": 2.6, "xp": 10, "vue": 38.0,
		"esquive": 0.1, "aplomb": 10.0, "taille": 1.0, "tir": {"degats": 9.0, "rafale": 1, "annonce": 0.85, "portee": 30.0, "pres": 8.0, "arme": &"pistolet"}, "coups": [
			{"action": &"kick_1", "degats": 7.0, "allonge": 1.7, "annonce": 0.5, "force": 6.0}]},
	&"costaud": {"nom": "Costaud", "looks": [&"voyou_3", &"voyou_1"], "vie": 170.0, "vitesse": 4.0, "courage": 1.4, "cadence": 2.2, "xp": 22, "vue": 24.0,
		"esquive": 0.0, "aplomb": 48.0, "taille": 1.16, "charge": true, "coups": [
			{"action": &"punch_3", "degats": 18.0, "allonge": 2.0, "annonce": 0.7, "force": 9.0, "lourd": true},
			{"action": &"ground_slam", "degats": 20.0, "allonge": 2.6, "annonce": 0.95, "force": 10.0, "lourd": true, "zone": 3.4}]},
	&"soldat": {"nom": "Garde d'Hélion", "looks": [&"voyou_1", &"voyou_4"], "vie": 105.0, "vitesse": 6.2, "courage": 1.2, "cadence": 1.9, "xp": 18, "vue": 42.0,
		"esquive": 0.34, "aplomb": 24.0, "taille": 1.03, "exo": true, "garde": 0.35,
		"tir": {"degats": 6.0, "rafale": 3, "annonce": 0.8, "portee": 34.0, "pres": 5.0, "arme": &"fusil"}, "coups": [
			{"action": &"kick_2", "degats": 13.0, "allonge": 1.9, "annonce": 0.5, "force": 7.0},
			{"action": &"punch_4", "degats": 12.0, "allonge": 1.6, "annonce": 0.42, "force": 5.0}]},
	&"drone": {"nom": "Drone d'Hélion", "looks": [], "vie": 32.0, "vitesse": 13.0, "courage": 9.0, "cadence": 2.4, "xp": 9, "vue": 60.0, "esquive": 0.3, "aplomb": 6.0, "taille": 1.0,
		"tir": {"degats": 5.0, "rafale": 2, "annonce": 0.7, "portee": 40.0, "pres": 9.0, "arme": &""}, "coups": []},
}
const BARKS := {
	&"vu": ["C'est lui !", "Là ! Le type en noir !", "On a de la visite.", "Encore toi ?", "Cassez-lui les jambes !"],
	&"ciel": ["Il est là-haut !", "Descends te battre !", "Visez le ciel !"],
	&"peur": ["J'ai pas signé pour ça !", "Je me tire !", "Il a eu tout le monde…"],
	&"reddition": ["C'est bon, c'est bon ! J'arrête !", "Pas la tête ! Pas la tête !", "Je me rends, d'accord ?"],
	&"garde_vu": ["Contact. C'est le prototype.", "Cible confirmée.", "Ne le laissez pas décoller !"],
}

var kind: StringName = &"voyou"
var spec: Dictionary = KINDS[&"voyou"]
var display_name := ""
var look: StringName = &""
var avatar: Avatar
var health := 55.0
var max_health := 55.0
var out := false                    # hors de combat, quelle qu'en soit la raison
var state: int = State.POST
var band: StringName = &""          # groupe qui se prévient
var awareness := 0.0                # 0 rien vu, 1 repéré
var alerted := false
var hostile: StringName = &"armure" # armure : n'attaque que Noctis ; tous : attaque aussi Noé
var blind := false                  # ne réagit à rien (cinématique)
var quarry: Node3D = null           # autre cible à détruire ou attraper (génératrice, civil…)
var patrol: PackedVector3Array = []
var idle: StringName = &""
var courage := 1.0
var reward := true
var threat_left := 0.0
var threat_total := 1.0
var threat_hard := false
var scale_health := 1.0
var scale_damage := 1.0

var target: Node3D
var _t := 0.0
var _length := 0.0
var _cool := 1.0
var _sense_in := 0.0
var _seen_at := Vector3.ZERO
var _since_seen := 99.0
var _sees := false
var _heading := 0.0
var _steer_dir := Vector3.ZERO
var _steer_in := 0.0
var _side := 1.0
var _stuck := 0.0
var _path: PackedVector3Array = []
var _path_in := 0.0
var _patrol_i := 0
var _wait := 0.0
var _move: Dictionary = {}
var _hit_due := -1.0
var _struck := false
var _combo_left := 0
var _shots := 0
var _aim_dir := Vector3.FORWARD
var _aim_locked := false
var _poise := 0.0
var _guarding := false
var _guard_time := 0.0
var _guard_hits := 0
var _charge_dir := Vector3.ZERO
var _dodge_dir := Vector3.ZERO
var _dodge_cool := 0.0
var _falling_from := 0.0
var _down_speed := 0.0
var _settle := 0.0
var _bark_in := 0.0
var _shape: CollisionShape3D
var _gear: Array = []
var _slow_tick := 0
var _air_annoy := 0.0
var _yield_t := 0.0

static func create(k: StringName, options := {}) -> Enemy:
	var e: Enemy = load("res://missions/drone.gd").new() if k == &"drone" else Enemy.new()
	e.configure(k, options)
	return e

func configure(k: StringName, options := {}) -> void:
	kind = k
	spec = KINDS.get(k, KINDS[&"voyou"])
	display_name = spec.nom
	for o in options: set(o, options[o])
	if look == &"" and not spec.looks.is_empty(): look = spec.looks.pick_random()

func _init() -> void:
	collision_layer = 1 << 3
	collision_mask = 1 | (1 << 1) | (1 << 2) | (1 << 3) | (1 << 5)
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.4
	add_to_group(&"combatants")
	add_to_group(&"ennemis")

func _ready() -> void:
	max_health = spec.vie * scale_health * float(_diff().vie)
	health = max_health
	courage = spec.courage * randf_range(0.8, 1.2)
	_poise = spec.aplomb
	_cool = randf_range(0.6, 1.8)
	_side = 1.0 if randf() < 0.5 else -1.0
	_heading = rotation.y
	rotation = Vector3.ZERO
	_build()

func _build() -> void:
	var c := CapsuleShape3D.new()
	c.radius = 0.34 * spec.taille
	c.height = HEIGHT * spec.taille
	_shape = CollisionShape3D.new()
	_shape.shape = c
	_shape.position.y = c.height * 0.5
	add_child(_shape)
	avatar = Avatar.create(look)
	avatar.scale = Vector3.ONE * float(spec.taille)
	add_child(avatar)
	avatar.rotation.y = _heading
	avatar.action_event.connect(_on_event)
	avatar.footstep.connect(_on_step)
	if spec.get("exo", false): Gear.exo(self)
	if spec.has("tir") and spec.tir.arme != &"": Gear.weapon(self, spec.tir.arme)
	if idle != &"": avatar.play(idle)

# --- Accès pour le reste du jeu -------------------------------------------------------------------------------------

func chest() -> Vector3:
	if state in [State.DOWN, State.OUT] and avatar and avatar.has_action(&"getup_front"): return avatar.anchor(&"chest")
	return global_position + Vector3.UP * 1.25 * float(spec.taille)

func facing() -> Vector3: return Vector3.FORWARD.rotated(Vector3.UP, _heading)

func face(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05: _heading = atan2(-d.x, -d.z)
	if avatar: avatar.rotation.y = _heading

func is_attacking() -> bool: return state in [State.WINDUP, State.STRIKE, State.AIM, State.CHARGE]

func alert(at := Vector3.INF, chain := true) -> void:
	if out or blind: return
	if at.is_finite(): _seen_at = at
	elif Game.player: _seen_at = Game.player.global_position
	awareness = 1.0
	_since_seen = 0.0
	if alerted: return
	alerted = true
	if state in [State.POST, State.SUSPECT]:
		_go(State.ALERT, randf_range(0.25, 0.7))
		_play([&"point", &"taunt"].pick_random())
	spotted.emit(self)
	if not chain: return
	bark(&"garde_vu" if spec.get("exo", false) else &"vu")
	for e in mates(26.0):
		if not e.alerted: e.get_tree().create_timer(randf_range(0.15, 0.6), false).timeout.connect(func() -> void: if is_instance_valid(e): e.alert(_seen_at, false))

func mates(radius: float) -> Array:
	var l := []
	for e in get_tree().get_nodes_in_group(&"ennemis"):
		if e != self and not e.out and (e.band == band or band == &"") and e.global_position.distance_to(global_position) < radius: l.append(e)
	return l

func bark(what: StringName) -> void:
	if _bark_in > 0.0 or not Game.missions or not BARKS.has(what): return
	if global_position.distance_to(_player_pos()) > 28.0: return
	_bark_in = 7.0
	Game.missions.bark(self, BARKS[what].pick_random())

## Télékinésie : le pouvoir de métal soulève les gardes en exosquelette et les drones.
func grab(on: bool) -> void:
	if out: return
	if on: _interrupt(); _go(State.HELD)
	elif state == State.HELD: _fall(velocity)

func can_be_grabbed() -> bool: return not out and spec.get("exo", false)

# --- Boucle ---------------------------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if global_position.y < -25.0 or not global_position.is_finite():
		_leave(&"eau")
		return
	_t += dt
	_bark_in = maxf(0.0, _bark_in - dt)
	_dodge_cool = maxf(0.0, _dodge_cool - dt)
	if threat_left > 0.0: threat_left = maxf(0.0, threat_left - dt)
	if state == State.OUT: _tick_out(dt); return
	# Loin du joueur et sans combat : on ne calcule qu'un pas sur six.
	var far := global_position.distance_to(_player_pos()) > 130.0
	if far and state in [State.POST, State.SUSPECT]:
		_slow_tick += 1
		if _slow_tick % 6 != 0: return
		dt *= 6.0
	if avatar: avatar.set_lod(0 if not far else 2)
	_poise = minf(spec.aplomb, _poise + float(spec.aplomb) * 0.25 * dt)
	_cool = maxf(0.0, _cool - dt)
	_sense(dt)
	_think(dt)
	_move_body(dt)
	_drive_avatar(dt)
	_check_water()

func _think(dt: float) -> void:
	match state:
		State.POST: _post(dt)
		State.SUSPECT: _suspect(dt)
		State.ALERT:
			_brake(dt)
			_turn(_seen_at - global_position, 9.0, dt)
			if _t >= _length: _go(State.FIGHT)
		State.FIGHT: _fight(dt)
		State.WINDUP: _windup(dt)
		State.STRIKE: _strike_tick(dt)
		State.AIM: _aim(dt)
		State.CHARGE: _charge(dt)
		State.DODGE:
			var u := _t / _length
			velocity.x = _dodge_dir.x * 8.5 * (1.0 - u * u)
			velocity.z = _dodge_dir.z * 8.5 * (1.0 - u * u)
			if _t >= _length: _go(State.FIGHT)
		State.STAGGER:
			_brake(dt, 14.0)
			if _t >= _length: _go(State.FIGHT)
		State.DOWN: _down(dt)
		State.RISE:
			_brake(dt)
			if _t >= _length: _after_rise()
		State.FLEE: _flee(dt)
		State.YIELD:
			_brake(dt)
			_yield_t += dt
			if _yield_t > 1.4 and not out: _leave(&"reddition")
		State.HELD: pass
		State.SCRIPT: _brake(dt)

func _go(s: int, length := 0.0) -> void:
	if state == State.AIM and s != State.AIM: Gear.laser(self, false)
	state = s
	_t = 0.0
	_length = length

# --- Perception -----------------------------------------------------------------------------------------------------

func _player_pos() -> Vector3: return Game.player.global_position if Game.player else global_position

func _diff() -> Dictionary: return Game.missions.progress.diff() if Game.missions and Game.missions.progress else {"degats": 1.0, "vie": 1.0, "annonce": 1.0, "cadence": 1.0}

func _pick_target() -> Node3D:
	var p: Node3D = Game.player
	var best := p
	if p and (p.health <= 0.0 or (hostile == &"armure" and not p.suited and not alerted)): best = null
	if is_instance_valid(quarry) and (best == null or global_position.distance_to(p.global_position) > 11.0 or (p.flying and p.global_position.y > global_position.y + 5.0)): return quarry
	var near := global_position.distance_to(best.global_position) if best else 18.0
	for a in get_tree().get_nodes_in_group(&"allies"):
		if a == p or not a is Node3D or a.get(&"health") == null or a.health <= 0.0: continue
		var d: float = global_position.distance_to(a.global_position) * 1.5
		if d < near: near = d; best = a
	return best

func _target_chest() -> Vector3:
	if not is_instance_valid(target): return _seen_at + Vector3.UP * 1.2
	return target.global_position + Vector3.UP * (1.2 if target is CharacterBody3D else 0.8)

func _sense(dt: float) -> void:
	_since_seen += dt
	_sense_in -= dt
	if _sense_in > 0.0 or blind: return
	var step := 0.16
	_sense_in = step + randf() * 0.03
	target = _pick_target()
	_sees = false
	if target == null:
		awareness = maxf(0.0, awareness - step * 0.35)
		return
	var from := global_position + Vector3.UP * 1.65
	var to := _target_chest()
	var d := from.distance_to(to)
	var cone := -1.0 if alerted else 0.42
	var ahead := facing().dot((to - from).normalized())
	if d < float(spec.vue) * (1.8 if alerted else 1.0) and (ahead > cone or d < 2.2): _sees = Terrain.sees(from, to, 1)
	if _sees:
		_seen_at = target.global_position
		_since_seen = 0.0
		if not alerted:
			# On reconnaît une silhouette d'autant plus vite qu'elle est proche, en face, et qu'elle bouge.
			var rate := lerpf(2.0, 0.35, clampf(d / float(spec.vue), 0.0, 1.0)) * lerpf(0.6, 1.0, clampf(ahead, 0.0, 1.0))
			if target == Game.player and Game.player.speed > 6.0: rate *= 1.6
			awareness = minf(1.0, awareness + rate * step)
			if awareness >= 1.0: alert(_seen_at)
			elif awareness > 0.35 and state == State.POST: _go(State.SUSPECT)
	elif not alerted: awareness = maxf(0.0, awareness - step * 0.3)
	if alerted and _since_seen > 14.0 and quarry == null: # a perdu la trace
		alerted = false
		awareness = 0.3
		Squad.release(self)
		if state == State.FIGHT: _go(State.SUSPECT)

# --- Avant le combat ------------------------------------------------------------------------------------------------

func _post(dt: float) -> void:
	if patrol.size() < 2:
		_brake(dt)
		return
	if _wait > 0.0:
		_wait -= dt
		_brake(dt)
		if _wait <= 0.0: _patrol_i = (_patrol_i + 1) % patrol.size()
		return
	var goal := patrol[_patrol_i]
	if _flat(goal - global_position).length() < 0.7: _wait = randf_range(1.6, 3.4)
	else: _walk_to(goal, 1.5, dt)

func _suspect(dt: float) -> void:
	if avatar and idle != &"" and avatar.current_action() == idle: avatar.stop_action()
	if awareness <= 0.05 and _t > 3.0: _go(State.POST); return
	var d := _flat(_seen_at - global_position)
	if _t > 0.7 and d.length() > 3.0 and awareness > 0.2: _walk_to(_seen_at, 1.7, dt)
	else:
		_brake(dt)
		_turn(d, 4.0, dt)

# --- Combat ---------------------------------------------------------------------------------------------------------

func _fight(dt: float) -> void:
	if target == null:
		_walk_or_wait(dt)
		return
	var gap := _flat(target.global_position - global_position)
	var dist := gap.length()
	var above := target.global_position.y - global_position.y
	var airborne := above > 3.0
	if _should_break(): return
	_watch_powers(dist)
	if state != State.FIGHT: return
	if _guarding: _guard_tick(dt, gap); return
	if spec.has("tir") and (dist > float(spec.tir.pres) or airborne): _fight_ranged(dt, gap, dist)
	else: _fight_close(dt, gap, dist, airborne)

func _fight_ranged(dt: float, gap: Vector3, dist: float) -> void:
	var gun: Dictionary = spec.tir
	var ideal := lerpf(float(gun.pres) + 3.0, float(gun.portee) * 0.55, 0.5)
	if _cool <= 0.0 and _sees and dist < float(gun.portee) and Squad.ask(self):
		_shots = int(gun.rafale)
		_aim_locked = false
		_announce(float(gun.annonce), false)
		_go(State.AIM, threat_total)
		_play(&"pistol_aim")
		Gear.laser(self, true)
		return
	# Cherche une ligne de tir, sinon se décale en arc de cercle.
	var goal := _seen_at
	if _sees:
		var a := atan2(-gap.x, -gap.z) + _side * 0.35
		goal = target.global_position + Vector3(sin(a), 0, cos(a)) * ideal
		goal.y = global_position.y
	_walk_to(goal, float(spec.vitesse) * (0.55 if _sees else 1.0), dt, _sees)

func _fight_close(dt: float, gap: Vector3, dist: float, airborne: bool) -> void:
	if airborne:
		# Trop haut pour un poing : on s'écarte, on nargue, on finit par jeter ce qu'on trouve.
		_air_annoy += dt
		if _air_annoy > 3.0 and _cool <= 0.0 and _sees and target.global_position.distance_to(global_position) < 24.0 and Squad.ask(self):
			_air_annoy = 0.0
			bark(&"ciel")
			_move = {"action": &"cast_throw", "degats": 6.0, "allonge": 99.0, "annonce": 0.6, "force": 4.0, "jet": true}
			_announce(0.6, false)
			_go(State.WINDUP, threat_total)
			return
		_circle(dt, 7.5)
		return
	_air_annoy = 0.0
	if spec.get("charge", false) and _cool <= 0.0 and _sees and dist > 5.0 and dist < 14.0 and Squad.ask(self):
		_charge_dir = gap.normalized()
		_announce(0.85, true)
		_go(State.CHARGE, threat_total)
		_play(&"taunt")
		return
	if _cool <= 0.0 and dist < 9.0 and Squad.ask(self):
		_move = spec.coups.pick_random()
		if dist > float(_move.allonge) + 0.4: _walk_to(target.global_position, spec.vitesse, dt)
		else:
			_combo_left = 1 if kind == &"voyou" and randf() < 0.35 else 0
			_announce(float(_move.annonce), _move.get("lourd", false))
			_go(State.WINDUP, threat_total)
		return
	if dist > 13.0: _walk_to(_seen_at, spec.vitesse, dt)
	else: _circle(dt, 4.2 if kind != &"costaud" else 4.8)

## Sans jeton : on tourne autour, chacun à sa place, en gardant l'adversaire à l'œil.
func _circle(dt: float, radius: float) -> void:
	var others := mates(16.0).filter(func(e): return e.state in [State.FIGHT, State.WINDUP, State.STRIKE] and e.kind != &"drone")
	others.append(self)
	var a := Squad.slot(self, target, others) + sin(Time.get_ticks_msec() * 0.0004 + get_instance_id() % 7) * 0.35
	var goal := target.global_position + Vector3(sin(a), 0, cos(a)) * radius
	goal.y = global_position.y
	var d := _flat(goal - global_position).length()
	if d > 0.6: _walk_to(goal, minf(float(spec.vitesse), 1.4 + d * 1.1), dt, true)
	else:
		_brake(dt)
		_turn(target.global_position - global_position, 8.0, dt)
		_wait -= dt
		if _wait <= 0.0:
			_wait = randf_range(3.0, 7.0)
			if spec.get("garde", 0.0) > randf(): _guarding = true; _guard_time = randf_range(1.2, 2.4); _guard_hits = 0
			elif avatar and avatar.current_action() == &"" and randf() < 0.5: _play(&"taunt")

func _guard_tick(dt: float, gap: Vector3) -> void:
	_guard_time -= dt
	_brake(dt)
	_turn(gap, 10.0, dt)
	if avatar.current_action() != &"block_loop": _play(&"block_loop")
	if _guard_time <= 0.0: _end_guard()

func _end_guard() -> void:
	_guarding = false
	if avatar.current_action() == &"block_loop": avatar.stop_action()

func _announce(delay: float, hard: bool) -> void:
	var d: float = delay * float(_diff().annonce)
	if Game.missions and Game.missions.progress.has(&"lecture"): d *= 1.34
	threat_total = d
	threat_left = d
	threat_hard = hard
	threat.emit(self, d, hard)
	Gear.glint(self, d, hard)

func _windup(dt: float) -> void:
	if target == null: _go(State.FIGHT); return
	var gap := _flat(target.global_position - global_position)
	_turn(gap, 10.0, dt)
	# Un pas d'élan pour rester à portée sans patiner.
	var reach := float(_move.allonge)
	if gap.length() > reach and gap.length() < reach + 2.5 and not _move.get("jet", false):
		velocity.x = gap.normalized().x * 3.4
		velocity.z = gap.normalized().z * 3.4
	else: _brake(dt)
	if _t >= _length: _start_strike()

func _start_strike() -> void:
	_struck = false
	var l := _play(_move.action, 1.05)
	if l <= 0.0: l = 0.7
	_hit_due = l * 0.62      # filet de sécurité si l'animation n'annonce pas l'impact
	_go(State.STRIKE, l)
	Sound.at(&"coup_air", chest(), -6.0)

func _strike_tick(dt: float) -> void:
	_brake(dt, 9.0)
	if target and _t < _hit_due * 0.5: _turn(target.global_position - global_position, 5.0, dt)
	if not _struck and _t >= _hit_due: _deliver()
	if _t >= _length:
		if _combo_left > 0 and target and _flat(target.global_position - global_position).length() < 2.3:
			_combo_left -= 1
			_announce(0.26, false)
			_go(State.WINDUP, threat_total)
			return
		_finish_attack()

func _finish_attack() -> void:
	Squad.release(self)
	_cool = float(spec.cadence) * float(_diff().cadence) * randf_range(0.8, 1.4)
	_go(State.FIGHT)

func _on_event(action: StringName, event: StringName) -> void:
	if state == State.STRIKE and not _struck and action == _move.get("action", &"") and event in [&"hit", &"release"]: _deliver()

func _deliver() -> void:
	_struck = true
	if _move.get("jet", false):
		_shoot(_target_chest() + Vector3.UP * 0.2, 26.0, float(_move.degats), &"throw")
		return
	var zone: float = _move.get("zone", 0.0)
	if zone > 0.0:
		if Game.fx: Game.fx.impact(&"landing", global_position + facing() * 0.8, Vector3.UP, 1.0)
		for v in _victims(global_position, zone): _hurt_victim(v, _move)
		return
	var center := global_position + Vector3.UP * 1.15 + facing() * float(_move.allonge) * 0.6
	for v in _victims(center, 0.95 * float(spec.taille)): _hurt_victim(v, _move)

func _victims(center: Vector3, radius: float) -> Array:
	var l := []
	for v in [Game.player, quarry] + get_tree().get_nodes_in_group(&"allies"):
		if not is_instance_valid(v) or v in l or not v.has_method(&"take_hit"): continue
		var body := 0.4 if v is CharacterBody3D else 1.2
		var d: Vector3 = v.global_position + Vector3.UP * (1.0 if v is CharacterBody3D else 0.6) - center
		if _flat(d).length() < radius + body and absf(d.y) < 1.9: l.append(v)
	return l

func _hurt_victim(v: Node3D, m: Dictionary) -> void:
	var d := _flat(v.global_position - global_position)
	var dir := (d.normalized() + Vector3.UP * (0.25 if m.get("lourd", false) else 0.05)) if d.length() > 0.05 else facing()
	var at := v.global_position + Vector3.UP * 1.2 - d.normalized() * 0.3
	v.take_hit(Hit.make(damage(float(m.degats)), &"kick" if String(m.action).begins_with("kick") else &"punch", dir, at, float(m.force), self, m.get("lourd", false)))

func damage(base: float) -> float: return base * scale_damage * float(_diff().degats)

# --- Tir ------------------------------------------------------------------------------------------------------------

func _aim(dt: float) -> void:
	_brake(dt)
	if target == null: _finish_attack(); return
	var to := _target_chest()
	if not _aim_locked:
		_aim_dir = (to - muzzle()).normalized()
		_turn(to - global_position, 9.0, dt)
		# Le dernier quart de seconde ne suit plus : un pas de côté suffit pour éviter la balle.
		if _t > _length - 0.22: _aim_locked = true
	Gear.laser_aim(self, muzzle(), _aim_dir)
	avatar.aim_target = muzzle() + _aim_dir * 20.0
	avatar.aim_weight = 1.0
	if _t < _length: return
	_shoot(muzzle() + _aim_dir * 20.0, 62.0, float(spec.tir.degats), &"bullet")
	_play(&"pistol_shoot")
	_shots -= 1
	if _shots > 0 and _sees:
		_aim_locked = false
		_go(State.AIM, 0.2)
		Gear.laser(self, true)
		_aim_dir = (to - muzzle()).normalized()
		_aim_locked = true
	else:
		avatar.aim_weight = 0.0
		_side = -_side
		_finish_attack()

func muzzle() -> Vector3:
	return Gear.muzzle(self)

func _shoot(at: Vector3, speed: float, dmg: float, k: StringName) -> void:
	var from := muzzle()
	var b := Bolt.new()
	b.setup(self, from, (at - from).normalized() * speed, damage(dmg), k)
	get_parent().add_child(b)
	if k == &"bullet":
		Sound.at(&"pistolet_tir", from, 0.0, 1.0 if kind == &"tireur" else 0.86)
		Gear.flash(self, from)
	else: Sound.at(&"coup_air", from)

# --- Charge du costaud ----------------------------------------------------------------------------------------------

func _charge(dt: float) -> void:
	if _t < _length:
		_brake(dt)
		if target and _t < _length - 0.2:
			_charge_dir = _flat(target.global_position - global_position).normalized()
			_turn(_charge_dir, 9.0, dt)
		return
	var run := _t - _length
	_heading = atan2(-_charge_dir.x, -_charge_dir.z)
	velocity.x = _charge_dir.x * 11.5
	velocity.z = _charge_dir.z * 11.5
	for v in _victims(global_position + Vector3.UP + _charge_dir * 0.7, 0.8):
		_hurt_victim(v, {"action": &"punch_3", "degats": 22.0, "force": 13.0, "lourd": true})
		_finish_attack()
		return
	if is_on_wall() and run > 0.1 and get_wall_normal().dot(_charge_dir) < -0.5 and not get_last_slide_collision().get_collider() is Player:
		# Raté : le mur l'assomme, c'est le moment de frapper.
		if Game.fx:
			Game.fx.impact(&"concrete", global_position + Vector3.UP * 1.2 + _charge_dir * 0.6, -_charge_dir, 1.0)
		Sound.at(&"beton_impact", global_position)
		_poise = 0.0
		Squad.release(self)
		_cool = 1.5
		_play(&"hit_heavy")
		_go(State.STAGGER, 2.4)
		return
	if run > 1.35: _finish_attack()

# --- Réagir au joueur -----------------------------------------------------------------------------------------------

func _watch_powers(dist: float) -> void:
	if _dodge_cool > 0.0 or target != Game.player or dist > 30.0: return
	var p := Game.player
	var danger := false
	var toward := (global_position - p.global_position).normalized()
	if p.powers and p.powers.active != &"":
		var aim := -Game.camera.global_basis.z if Game.camera else toward
		danger = aim.dot((chest() - Game.camera.global_position).normalized() if Game.camera else toward) > 0.965
	elif p.state == Player.State.ATTACK and dist < 3.0:
		danger = Vector3.FORWARD.rotated(Vector3.UP, p.heading).dot(toward) > 0.6
	if not danger: return
	_dodge_cool = randf_range(0.9, 1.6)
	if randf() > float(spec.esquive): return
	if spec.get("garde", 0.0) > 0.0 and randf() < 0.5 and dist < 4.0:
		_guarding = true
		_guard_time = 1.1
		_guard_hits = 0
		return
	var side := toward.cross(Vector3.UP) * _side
	if not Terrain.sees(global_position + Vector3.UP, global_position + Vector3.UP + side * 2.6, 1): side = -side
	_dodge_dir = side
	Squad.release(self)
	var right := side.dot(facing().cross(Vector3.UP)) > 0.0
	var l := _play(&"dodge_r" if right else &"dodge_l", 1.1)
	_go(State.DODGE, clampf(l, 0.35, 0.6) if l > 0.0 else 0.42)
	_dodge_cool = 2.2

## Moral : chaque camarade au tapis et chaque coup encaissé le grignotent.
func shaken(n: float) -> void:
	courage -= n

func _should_break() -> bool:
	if courage > 0.0 or health > max_health * 0.6: return false
	courage = 0.0
	var alone := mates(20.0).is_empty()
	if alone and randf() < 0.6 or health < max_health * 0.25:
		Squad.release(self)
		_go(State.YIELD)
		_play(&"cower_loop")
		bark(&"reddition")
	else:
		Squad.release(self)
		_go(State.FLEE)
		bark(&"peur")
	return true

func _flee(dt: float) -> void:
	var away := _flat(global_position - _player_pos())
	_walk_to(global_position + away.normalized() * 14.0, float(spec.vitesse) * 1.12, dt)
	if away.length() > 42.0 or _t > 11.0: _leave(&"fuite")
	elif _t > 2.5 and away.length() < 4.0:
		_go(State.YIELD)
		_play(&"cower_loop")
		bark(&"reddition")

func take_hit(hit: Hit) -> void:
	if out or state == State.SCRIPT: return
	var mine := hit.source == Game.player
	if hit.source is Enemy and not hit.source.is_in_group(&"allies"): hit.amount *= 0.25
	var amount := hit.amount * _resist(hit)
	if mine and Game.missions:
		if hit.kind in [&"beam", &"shock", &"throw", &"metal", &"fire", &"ice"] and Game.missions.progress.has(&"resonance"): amount *= 1.25
	var frontal := hit.direction.dot(facing()) < -0.2
	if _guarding and frontal and not hit.heavy and hit.kind in [&"punch", &"kick", &"bullet"]:
		amount *= 0.15
		_guard_hits += 1
		if Game.fx: Game.fx.impact(&"metal", hit.point, -hit.direction, 0.5)
		if _guard_hits < 4:
			health = maxf(1.0, health - amount)
			hurt.emit(self, hit)
			return
	if _guarding: _end_guard()
	health -= amount
	shaken(0.05 + amount / max_health * 0.4)
	hurt.emit(self, hit)
	if not alerted: alert(hit.point)
	_since_seen = 0.0
	if health <= 0.0: _defeat(hit); return
	if state == State.HELD: return
	_poise -= amount + hit.force * 0.8
	if state in [State.DOWN, State.RISE]:
		if hit.heavy or hit.force > 9.0: _knock(hit)
		return
	if state == State.YIELD: return
	if hit.heavy and (_poise <= 0.0 or hit.force > 11.0) and kind != &"costaud" or _poise <= -float(spec.aplomb): _knock(hit)
	elif _poise <= 0.0 or (kind in [&"voyou", &"tireur"]): _stagger(hit)

func _resist(hit: Hit) -> float:
	if spec.get("exo", false):
		if hit.kind in [&"shock", &"metal"]: return 1.35
		if hit.kind == &"bullet": return 0.4
	if kind == &"costaud" and hit.kind in [&"punch", &"kick"]: return 1.6 if state == State.STAGGER else 0.8
	return 1.0

func _interrupt() -> void:
	Squad.release(self)
	threat_left = 0.0
	_struck = true
	Gear.laser(self, false)
	if _guarding: _end_guard()
	if avatar: avatar.aim_weight = 0.0

func _stagger(hit: Hit) -> void:
	_interrupt()
	_poise = maxf(_poise, float(spec.aplomb) * 0.4)
	var local := hit.direction.rotated(Vector3.UP, -_heading)
	var a := &"hit_front"
	if hit.heavy: a = &"hit_heavy"
	elif absf(local.x) > absf(local.z): a = &"hit_l" if local.x > 0.0 else &"hit_r"
	elif local.z < 0.0: a = &"hit_back"
	if avatar: avatar.encaisse(hit.direction, clampf(hit.amount * 0.14 + hit.force * 0.2, 1.0, 5.0))
	var l := _play(a, 1.0, 0.05)
	velocity += _flat(hit.direction).normalized() * minf(hit.force, 9.0)
	_cool = maxf(_cool, 0.5)
	_go(State.STAGGER, clampf(l * 0.85, 0.32, 0.9) if l > 0.0 else 0.4)

func _knock(hit: Hit) -> void:
	_interrupt()
	_poise = spec.aplomb
	_fall(hit.direction.normalized() * hit.force + Vector3.UP * 1.5, hit.point)

func _fall(push: Vector3, at := Vector3.INF) -> void:
	_go(State.DOWN)
	_settle = 0.0
	_falling_from = global_position.y
	velocity = push
	if avatar.has_action(&"getup_front"):
		_shape.set_deferred(&"disabled", true)
		avatar.ragdoll(push, at if at.is_finite() else chest())

func _limp() -> bool: return avatar.mode == Avatar.Mode.RAGDOLL or avatar.has_action(&"getup_front")

func _down(dt: float) -> void:
	if _limp():
		# Le corps souple vit sa vie ; on suit ses hanches pour savoir quand il a fini de rouler.
		var hips := avatar.anchor(&"hips")
		var v := (hips - _hips_before) / dt if _t > dt * 1.5 else Vector3.ONE * 9.0
		_hips_before = hips
		_settle = _settle + dt if v.length() < 0.7 else 0.0
		_track_fall(hips.y - 0.9)
		if _settle > 0.35 and _t > 0.7 or _t > 5.0: _rise(hips)
	else:
		avatar.rotation.x = move_toward(avatar.rotation.x, 1.4, dt * 7.0)
		_track_fall(global_position.y)
		if is_on_floor() and _t > 0.2:
			_brake(dt, 12.0)
			_settle += dt
		if _settle > 0.7: _rise(global_position)

var _hips_before := Vector3.ZERO

func _track_fall(y: float) -> void:
	_falling_from = maxf(_falling_from, y)
	if _settle > 0.0 and _falling_from - y > 7.0:
		var h := (_falling_from - y - 6.0) * 6.0
		_falling_from = y
		health -= h
		if health <= 0.0: _defeat(Hit.make(h, &"fall", Vector3.UP, global_position, 0.0, Game.player))

func _rise(hips: Vector3) -> void:
	if state == State.OUT: return
	var g := Terrain.ground(Vector3(hips.x, hips.y + 0.4, hips.z))
	_shape.set_deferred(&"disabled", false)
	avatar.rotation.x = 0.0
	var l := 0.9
	if _limp():
		global_position = g if absf(g.y - hips.y) < 3.0 else hips
		reset_physics_interpolation()
		avatar.recover()
		if avatar.mode == Avatar.Mode.RAGDOLL: avatar.mode = Avatar.Mode.GROUND
		l = 1.5
	velocity = Vector3.ZERO
	_go(State.RISE, l)

func _after_rise() -> void:
	if avatar.mode == Avatar.Mode.RAGDOLL: avatar.mode = Avatar.Mode.GROUND
	_cool = maxf(_cool, 0.6)
	_go(State.FIGHT)

func _defeat(hit: Hit) -> void:
	health = 0.0
	_interrupt()
	var push := hit.direction.normalized() * clampf(hit.force, 4.0, 26.0) + Vector3.UP * 2.0
	_hips_before = global_position
	if avatar.has_action(&"getup_front"):
		_shape.set_deferred(&"disabled", true)
		avatar.ragdoll(push, hit.point)
	else: velocity = push
	Sound.at(&"chute_corps", global_position, -4.0)
	_leave(&"ko")

func _leave(how: StringName) -> void:
	if out: return
	out = true
	Squad.release(self)
	threat_left = 0.0
	Gear.laser(self, false)
	remove_from_group(&"combatants")
	remove_from_group(&"ennemis")
	health = 0.0
	collision_layer = 0
	for e in mates(18.0): e.shaken(0.24)
	if how == &"ko": _go(State.OUT)
	elif how == &"reddition": state = State.OUT; _t = 0.0; _length = 1.0
	else:
		state = State.OUT
		_t = 60.0
	if Game.missions: Game.missions.on_foe_down(self, how)
	finished.emit(self, how)

func _tick_out(dt: float) -> void:
	if not _limp() and _length == 0.0:
		avatar.rotation.x = move_toward(avatar.rotation.x, 1.45, dt * 6.0)
		_brake(dt, 8.0)
		_move_body(dt)
	elif _length > 0.0: velocity = Vector3.ZERO
	# On ne fait disparaître un corps que hors du champ, ou après une longue minute.
	if _t > 14.0:
		var cam := Game.camera
		var hidden := cam == null or not cam.is_position_in_frustum(global_position + Vector3.UP) or cam.global_position.distance_to(global_position) > 70.0
		if hidden or _t > 60.0: queue_free()

# --- Corps ----------------------------------------------------------------------------------------------------------

func _flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)

func _brake(dt: float, rate := 24.0) -> void:
	var f := _flat(velocity).move_toward(Vector3.ZERO, rate * dt)
	velocity.x = f.x
	velocity.z = f.z

func _turn(d: Vector3, rate: float, dt: float) -> void:
	if Vector2(d.x, d.z).length() < 0.05: return
	_heading = rotate_toward(_heading, atan2(-d.x, -d.z), rate * dt)

func _walk_or_wait(dt: float) -> void:
	if _since_seen > 1.0 and _flat(_seen_at - global_position).length() > 2.0: _walk_to(_seen_at, float(spec.vitesse) * 0.6, dt)
	else: _brake(dt)

func _walk_to(goal: Vector3, pace: float, dt: float, look_at_target := false) -> void:
	var aim := goal
	# Long trajet ou coincé : on suit les trottoirs de la ville.
	if _path.size() > 0:
		aim = _path[0]
		if _flat(aim - global_position).length() < 1.6: _path.remove_at(0)
		_path_in -= dt
		if _path_in <= 0.0 or _flat(goal - global_position).length() < 5.0: _path.clear()
	elif _stuck > 1.1 and Game.city:
		_stuck = 0.0
		_side = -_side
		_path = Game.city.path_on_sidewalks(global_position, goal)
		_path_in = 7.0
	_steer_in -= dt
	if _steer_in <= 0.0:
		_steer_in = 0.1
		_steer_dir = _steer(_flat(aim - global_position))
	var want := _steer_dir * pace
	var f := _flat(velocity).move_toward(want, 26.0 * dt)
	velocity.x = f.x
	velocity.z = f.z
	if look_at_target and is_instance_valid(target): _turn(target.global_position - global_position, 8.0, dt)
	elif f.length() > 0.3: _turn(f, 9.0, dt)
	_stuck = _stuck + dt if get_real_velocity().length() < pace * 0.25 else maxf(0.0, _stuck - dt * 2.0)

## Pilotage : on garde la direction voulue si elle est libre, sinon l'écart le plus petit qui passe. Jamais dans un mur ni dans le vide.
func _steer(d: Vector3) -> Vector3:
	if d.length() < 0.1: return Vector3.ZERO
	var dir := d.normalized()
	var look := minf(2.2, d.length() + 0.3)
	for a in [0.0, 0.45, -0.45, 0.9, -0.9, 1.4, -1.4, 2.0, -2.0]:
		var t: Vector3 = dir.rotated(Vector3.UP, a * _side)
		if _open(t, look): return _apart(t)
	return Vector3.ZERO

func _open(dir: Vector3, reach: float) -> bool:
	var feet := global_position
	var skip: Array[RID] = [get_rid()]
	for h in [0.45, 1.3]:
		if not Terrain.sees(feet + Vector3.UP * h, feet + Vector3.UP * h + dir * reach, 1 | 2 | 32, skip): return false
	var over := feet + dir * 1.1 + Vector3.UP * 0.5
	return not Terrain.sees(over, over + Vector3.DOWN * 3.2, 1 | 2 | 32, skip)

func _apart(dir: Vector3) -> Vector3:
	var push := Vector3.ZERO
	for e in mates(1.7):
		var away := _flat(global_position - e.global_position)
		if away.length() > 0.01: push += away.normalized() * (1.7 - away.length())
	return (dir + push * 0.8).normalized()

func _move_body(dt: float) -> void:
	if state == State.HELD: move_and_slide(); return
	if state == State.DOWN and _limp(): return
	if is_on_floor() and velocity.y <= 0.0: velocity.y = -1.0
	else: velocity.y = maxf(velocity.y - GRAVITY * dt, -55.0)
	if _flat(velocity).length() > 0.5 and velocity.y <= 0.1: Step.climb(self, dt)
	move_and_slide()

func _check_water() -> void:
	if Game.city and global_position.y < Game.city.water_height(global_position) - 0.5 and global_position.y < 2.0:
		Sound.at(&"plouf", global_position)
		_leave(&"eau")

func _drive_avatar(_dt: float) -> void:
	avatar.rotation.y = _heading
	avatar.move_velocity = velocity if state != State.DOWN else Vector3.ZERO
	if avatar.mode != Avatar.Mode.RAGDOLL: avatar.mode = Avatar.Mode.GROUND if is_on_floor() or state != State.HELD else Avatar.Mode.AIR
	Gear.follow(self)

func _play(a: StringName, speed := 1.0, blend := 0.1) -> float: return avatar.play(a, speed, blend) if avatar else 0.0

func _on_step(_foot: StringName, at: Vector3, how_fast: float) -> void:
	if at.distance_to(_player_pos()) > 22.0: return
	var ground: StringName = Game.city.surface(at) if Game.city else &"beton"
	if Sound.has_method(&"step"): Sound.step(ground, at, how_fast * 0.7, spec.get("exo", false))
	else: Sound.at(StringName("pas_" + String(ground)), at, lerpf(-20.0, -9.0, clampf(how_fast / 8.0, 0.0, 1.0)), randf_range(0.88, 1.0))
