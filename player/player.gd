class_name Player extends CharacterBody3D
## Le héros : marche, saut, vol, corps à corps, encaissement. L'aspect visuel appartient à Avatar, les pouvoirs à Powers.
signal damaged(hit: Hit)
signal defeated
signal landed(speed: float)
signal suit_changed(suited: bool)
signal combo_changed(n: int)
signal struck(target: Node, hit: Hit)
signal perfect_dodge

const HEIGHT := 1.84
const RADIUS := 0.34
const GRAVITY := 24.0
const WALK := 1.7
const JOG := 4.6
const SPRINT := 8.2           # en civil
const HERO_SPRINT := 13.0     # en armure
const CRUISE := 24.0
const BOOST := 95.0
const BOOST_MAX := 150.0      # atteint après quelques secondes de vol tendu
const CEILING := 620.0
const WORLD_LIMIT := 1480.0

enum State {GROUND, AIR, FLY, ATTACK, DODGE, HURT, DOWN, FROZEN}

var avatar: Avatar
var powers: Powers
var transformation: Transformation
var suited := false
var flying := false
var health := 100.0
var max_health := 100.0
var speed := 0.0
var combo := 0
var lock_target: Node3D
# Réglés par la progression (missions/).
var damage_factor := 1.0
var speed_factor := 1.0
var armor_factor := 1.0
var regeneration := 4.0

var state: int = State.GROUND
var heading := 0.0
var yaw_rate := 0.0
var boost := 0.0
var boost_time := 0.0
var bank := 0.0
var blocking := false
var _state_time := 0.0
var _state_length := 0.0
var _up_time := -1.0
var _air_time := 0.0
var _coyote := 0.0
var _fall_speed := 0.0
var _combo_timer := 0.0
var _combo_step := 0
var _queued: StringName = &""
var _attack_target: Node3D
var _attack_hit_done := true
var _attack_kind: StringName = &"punch"
var _attack_heavy := false
var _attack_fallback := 0.0
var _lunge := Vector3.ZERO
var _lunge_time := 0.0
var _invulnerable := 0.0
var _since_hurt := 99.0
var _block_start := -9.0
var _dodge_dir := Vector3.ZERO
var _safe := Transform3D.IDENTITY
var _safe_timer := 0.0
var _ram_cooldown := 0.0
var _wanted := Vector3.ZERO
var _sonic := false
var _clock := 0.0
var _elan := 0.0              # 0 à l'arrêt, 1 une fois la foulée lancée
var _virage := 0.0            # vitesse angulaire de la trajectoire en vol (rad/s)
var _poussee := Vector3.ZERO  # force de vol en cours : elle monte et retombe, jamais d'un coup
var _step_lag := 0.0          # retard visuel du corps après une marche
var _shape: CollisionShape3D

func _init() -> void:
	name = "Joueur"
	collision_layer = 1 << 2
	collision_mask = 1 | (1 << 1) | (1 << 3) | (1 << 5)
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.45
	max_slides = 5
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	add_to_group(&"player")
	add_to_group(&"combatants")

func _ready() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = HEIGHT
	_shape = CollisionShape3D.new()
	_shape.shape = capsule
	_shape.position.y = HEIGHT * 0.5
	add_child(_shape)
	avatar = Avatar.create(&"noctis")
	add_child(avatar)
	avatar.action_event.connect(_on_action_event)
	avatar.footstep.connect(_on_footstep)
	powers = Powers.new()
	add_child(powers)
	powers.setup(self, avatar)
	transformation = Transformation.new()
	add_child(transformation)
	transformation.setup(avatar)
	transformation.finished.connect(_on_transformed)
	Game.input.pressed.connect(_on_pressed)
	Game.input.released.connect(_on_released)
	_safe = global_transform

# --- Entrées -------------------------------------------------------------------------------------------------------

func _on_pressed(action: StringName) -> void:
	if not Game.input.enabled or state == State.FROZEN or health <= 0.0: return
	match action:
		&"suit": toggle_suit()
		&"attack": _want_attack(false)
		&"heavy": _want_attack(true)
		&"dodge": _dodge()
		&"block":
			_block_start = _clock
		&"lock": _toggle_lock()
		&"up", &"jump": _up_time = 0.0
		&"solaire", &"onde", &"metal", &"arcane", &"eveil":
			if suited and not transformation.busy and state not in [State.HURT, State.DOWN]: powers.press(action, true)

func _on_released(action: StringName) -> void:
	match action:
		&"up", &"jump":
			if _up_time >= 0.0 and _up_time < 0.2: _jump()
			_up_time = -1.0
		&"solaire", &"onde", &"metal", &"arcane", &"eveil": powers.press(action, false)

func toggle_suit() -> void:
	if transformation.busy or state in [State.DOWN, State.HURT]: return
	if suited and (flying or state == State.AIR): return
	transformation.toggle(not suited)
	if not suited: suit_changed.emit(true)
	Game.vibrate(60)

func _on_transformed(on: bool) -> void:
	if on == suited: return
	suited = on
	if not on:
		_release_powers()
		suit_changed.emit(false)

func set_suited(on: bool) -> void:
	transformation.instant(on)
	suited = on
	if not on: _set_flying(false)
	suit_changed.emit(on)

func _release_powers() -> void:
	for p in [&"solaire", &"onde", &"metal", &"arcane", &"eveil"]: powers.press(p, false)

# --- Boucle principale ----------------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	_clock += dt
	_state_time += dt
	_since_hurt += dt
	_invulnerable = maxf(0.0, _invulnerable - dt)
	_ram_cooldown = maxf(0.0, _ram_cooldown - dt)
	if _combo_timer > 0.0:
		_combo_timer -= dt
		if _combo_timer <= 0.0: _set_combo(0)
	if health > 0.0 and _since_hurt > 6.0: heal(regeneration * dt)
	var view := _view_yaw()
	var stick := Game.input.stick if state != State.FROZEN else Vector2.ZERO
	_wanted = Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, view)
	blocking = suited and Game.input.is_held(&"block") and state in [State.GROUND, State.FLY]
	if _up_time >= 0.0:
		_up_time += dt
		if _up_time >= 0.2 and suited and not flying and state in [State.GROUND, State.AIR]: _take_off()
	match state:
		State.GROUND, State.AIR: _move_foot(dt)
		State.FLY: _move_fly(dt)
		State.ATTACK: _move_attack(dt)
		State.DODGE: _move_dodge(dt)
		State.HURT: _move_hurt(dt)
		State.DOWN: _move_down(dt)
		State.FROZEN: _move_frozen(dt)
	speed = velocity.length()
	_guard_world(dt)
	_drive_avatar(dt)
	_drive_powers(dt)
	_validate_lock()

func _view_yaw() -> float:
	return Game.camera.yaw if Game.camera is HeroCamera else 0.0

func _set_state(s: int, length := 0.0) -> void:
	state = s
	_state_time = 0.0
	_state_length = length

func _turn_to(direction: Vector3, rate: float, dt: float) -> void:
	# Le corps tourne avec une accélération limitée : il ne pivote jamais comme une aiguille.
	if direction.length_squared() < 0.0004: 
		yaw_rate = move_toward(yaw_rate, 0.0, dt * 60.0)
	else:
		var delta := angle_difference(heading, atan2(-direction.x, -direction.z))
		var goal := clampf(delta * rate, -14.0, 14.0)
		yaw_rate = move_toward(yaw_rate, goal, dt * 120.0)
		if absf(yaw_rate * dt) > absf(delta) and signf(yaw_rate) == signf(delta): yaw_rate = delta / dt
	heading = wrapf(heading + yaw_rate * dt, -PI, PI)

func _move_foot(dt: float) -> void:
	var amount := _wanted.length()
	var sprinting := Game.input.is_held(&"boost")
	var top := (HERO_SPRINT if suited else SPRINT) * speed_factor if sprinting else JOG
	var target_speed := 0.0
	if amount > 0.12: target_speed = lerpf(WALK, JOG, smoothstep(0.35, 0.85, amount)) if not sprinting else top
	if blocking: target_speed = minf(target_speed, 1.6)
	if transformation.busy: target_speed = minf(target_speed, JOG)
	var flat := Vector3(velocity.x, 0, velocity.z)
	var goal := _wanted.normalized() * target_speed
	if is_on_floor() and velocity.y <= 0.1:
		flat = _stride(flat, goal, dt)
		velocity.y = -1.5
	else:
		flat = flat.move_toward(goal, 9.0 * dt)
		velocity.y -= GRAVITY * dt
		velocity.y = maxf(velocity.y, -62.0)
	velocity.x = flat.x
	velocity.z = flat.z
	if lock_target and blocking: _turn_to(lock_target.global_position - global_position, 12.0, dt)
	else: _turn_to(goal, 10.0 if is_on_floor() else 4.0, dt)
	var was_air := not is_on_floor()
	_fall_speed = -velocity.y
	if velocity.y <= 0.1: _step_lag = minf(_step_lag + Step.climb(self, dt), 0.45)
	move_and_slide()
	_push_objects()
	if is_on_floor():
		_coyote = 0.12
		if was_air and _air_time > 0.12: _land(_fall_speed)
		_air_time = 0.0
		if state == State.AIR: _set_state(State.GROUND)
	else:
		_coyote -= dt
		_air_time += dt
		if _air_time > 0.12 and state == State.GROUND: _set_state(State.AIR)

## La course a une masse : la foulée se lance, le corps décrit un arc d'autant plus large qu'il va vite, un demi-tour se freine d'abord.
func _stride(flat: Vector3, goal: Vector3, dt: float) -> Vector3:
	var s := flat.length()
	var want := goal.length()
	if want < 0.05:
		_elan = move_toward(_elan, 0.0, dt * 5.0)
		return flat.move_toward(Vector3.ZERO, lerpf(11.0, 21.0, smoothstep(3.0, 12.0, s)) * dt)
	_elan = move_toward(_elan, 1.0, dt * 6.0)
	if s < 0.7: return flat.move_toward(goal, lerpf(7.0, 15.0, _elan) * dt)
	var angle := flat.signed_angle_to(goal, Vector3.UP)
	if absf(angle) > 2.2 and s > 2.4: return flat.move_toward(Vector3.ZERO, 27.0 * dt)
	var turn := lerpf(13.0, 5.6, smoothstep(2.5, 12.5, s))
	var dir := (flat / s).rotated(Vector3.UP, clampf(angle, -turn * dt, turn * dt))
	# On lève le pied dans les virages serrés.
	want *= lerpf(1.0, 0.5, smoothstep(0.35, 1.9, absf(angle)))
	var gain := lerpf(8.0, 14.0, _elan) if s < 5.0 else 12.0
	return dir * move_toward(s, want, (gain if want > s else 17.0) * dt)

## Retard visuel du corps sur une marche, que la caméra suit aussi.
func step_offset() -> float: return _step_lag

func _jump() -> void:
	if state == State.FLY or state == State.FROZEN: return
	if state == State.GROUND and _coyote > 0.0:
		velocity.y = 11.5 if suited else 7.2
		_coyote = 0.0
		_set_state(State.AIR)
		_air_time = 0.13
		avatar.play(&"jump_start")
		Sound.at(&"saut", global_position)
	elif state == State.AIR and suited: _take_off()

func _land(fall: float) -> void:
	landed.emit(fall)
	var n := get_floor_normal()
	if suited and fall > 17.0:
		avatar.play(&"land_heavy")
		velocity *= 0.15
		if Game.fx: Game.fx.impact(&"landing", global_position, n, clampf(fall / 26.0, 0.7, 2.2))
		Sound.at(&"atterrissage_lourd", global_position)
		Game.vibrate(70)
		if fall > 26.0: _ground_shock(fall)
	elif fall > 4.0:
		avatar.play(&"land_light")
		Sound.at(&"atterrissage_leger", global_position)
	if fall > 3.0:
		avatar.tasse(minf(fall, 24.0))
		if Game.camera is HeroCamera: Game.camera.kick(Vector3.DOWN * minf(fall * 0.13, 3.0))
	if not suited and fall > 15.0:
		take_hit(Hit.make((fall - 14.0) * 5.0, &"fall", Vector3.UP, global_position, 0.0, self, fall > 20.0))

func _ground_shock(fall: float) -> void:
	for body in _bodies_in(global_position + Vector3.UP, 5.0):
		if body == self: continue
		var d: Vector3 = body.global_position - global_position
		_deal(body, Hit.make(18.0 * damage_factor, &"slam", d + Vector3.UP * 2.0, body.global_position + Vector3.UP, minf(fall * 0.5, 16.0), self, true))

# --- Vol -----------------------------------------------------------------------------------------------------------

func _set_flying(on: bool) -> void:
	if flying == on: return
	flying = on
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING if on else CharacterBody3D.MOTION_MODE_GROUNDED
	floor_snap_length = 0.0 if on else 0.45

func _take_off() -> void:
	if not suited or transformation.busy: return
	var grounded := state == State.GROUND
	_set_flying(true)
	_set_state(State.FLY)
	velocity.y = maxf(velocity.y, 23.0 if grounded else 6.0)
	boost_time = 0.0
	_poussee = Vector3.UP * 30.0
	_virage = 0.0
	if Game.camera is HeroCamera: Game.camera.kick(Vector3.DOWN * (3.4 if grounded else 0.8))
	avatar.play(&"takeoff")
	Sound.at(&"decollage", global_position)
	if grounded and Game.fx: Game.fx.impact(&"landing", global_position, Vector3.UP, 0.55)
	Game.vibrate(35)

func _move_fly(dt: float) -> void:
	var boosting := Game.input.is_held(&"boost") and not blocking
	var climb := float(Game.input.is_held(&"up") or Game.input.is_held(&"jump")) - float(Game.input.is_held(&"down"))
	boost = move_toward(boost, float(boosting), dt * (2.2 if boosting else 3.0))
	boost_time = boost_time + dt if boosting else 0.0
	var direction := _wanted
	var target := Vector3.ZERO
	if boosting:
		# En vol tendu, on va là où l'on regarde : le stick infléchit, monter/descendre corrige.
		var pitch: float = Game.camera.pitch if Game.camera is HeroCamera else 0.0
		var ahead := Vector3.FORWARD.rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, _view_yaw())
		direction = _wanted if _wanted.length() > 0.2 else Vector3(ahead.x, 0, ahead.z)
		direction = direction.normalized()
		var forward_share := maxf(0.0, direction.dot(Vector3(ahead.x, 0, ahead.z).normalized()))
		direction.y = tan(pitch) * forward_share + climb * 0.75
		var top := lerpf(BOOST, BOOST_MAX, smoothstep(2.5, 6.0, boost_time)) * speed_factor
		# Le poids compte : un piqué donne de la vitesse, une montée raide en coûte.
		top *= 1.0 - 0.24 * clampf(direction.normalized().y, -1.0, 1.0)
		target = direction.normalized() * top
	else:
		target = direction * CRUISE * speed_factor
		target.y = climb * 17.0
	if blocking: target *= 0.35
	# Traction : vive à basse vitesse, l'inertie domine à haute vitesse.
	var fast := smoothstep(25.0, 90.0, velocity.length())
	var response := lerpf(4.2, 1.9, fast) if boosting else lerpf(5.0, 2.4, fast)
	if velocity.length() > 2.0 and target.length() > 2.0:
		# On entre dans le virage et on en sort en douceur : c'est la vitesse de rotation qui a de l'inertie.
		var angle := velocity.angle_to(target)
		_virage = lerpf(_virage, minf(angle * lerpf(9.0, 3.6, fast), lerpf(9.0, 2.9, fast)), 1.0 - exp(-lerpf(16.0, 7.0, fast) * dt))
		if angle > 0.0005: velocity = _steer(velocity.normalized(), target.normalized(), clampf(_virage * dt / angle, 0.0, 1.0)) * velocity.length()
	else: _virage = move_toward(_virage, 0.0, dt * 20.0)
	var force := ((target - velocity) * response).limit_length(lerpf(60.0, 85.0, boost))
	_poussee = _poussee.move_toward(force, lerpf(420.0, 300.0, fast) * dt)
	velocity += _poussee * dt
	if global_position.y > CEILING - 40.0: velocity.y = minf(velocity.y, (CEILING - global_position.y) * 1.5)
	# Près du sol, on amortit la descente sauf en piqué volontaire.
	var ground := _ground_below(12.0)
	var gap := global_position.y - ground
	if gap < 6.0 and velocity.y < 0.0 and not (boosting and velocity.y < -18.0): velocity.y = maxf(velocity.y, -sqrt(maxf(gap, 0.0) * 46.0 + 9.0))
	var turn_goal := velocity if boosting or velocity.length() > 9.0 else _wanted
	if lock_target and not boosting: turn_goal = lock_target.global_position - global_position
	turn_goal.y = 0.0
	_turn_to(turn_goal, 7.0, dt)
	bank = lerpf(bank, clampf(-yaw_rate * lerpf(0.10, 0.46, boost), -1.0, 1.0), 1.0 - exp(-lerpf(6.0, 4.5, fast) * dt))
	var before := velocity
	move_and_slide()
	_push_objects()
	_resolve_flight_contacts(before, climb, boosting)
	var sonic := velocity.length() > 118.0
	if sonic and not _sonic:
		Sound.at(&"mur_du_son", global_position)
		if Game.fx: Game.fx.impact(&"shock", global_position + Vector3.UP, -velocity.normalized(), 1.6)
		Game.vibrate(90)
	_sonic = sonic or (_sonic and velocity.length() > 100.0)

func _steer(from: Vector3, to: Vector3, weight: float) -> Vector3:
	# Vector3.slerp perd la normalisation de son axe quand les directions sont presque confondues.
	var axis := from.cross(to)
	if axis.length_squared() < 0.000001 or from.dot(to) < -0.98: return from
	return from.rotated(axis.normalized(), from.angle_to(to) * weight).normalized()

func _resolve_flight_contacts(before: Vector3, climb: float, boosting: bool) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		var closing := -before.dot(n)
		var other := c.get_collider()
		if other is Node and (other.is_in_group(&"combatants") or other.is_in_group(&"breakables")) and closing > 14.0:
			if _ram_cooldown <= 0.0:
				_ram_cooldown = 0.5
				_deal(other, Hit.make(minf(closing * 0.9, 90.0) * damage_factor, &"punch", before, c.get_position(), minf(closing * 0.45, 34.0), self, true))
				velocity = before * 0.55
			continue
		if n.y > 0.65:
			var idle := _wanted.length() < 0.2
			if closing > 24.0 or climb < 0.0 or (idle and not boosting):
				_set_flying(false)
				_set_state(State.GROUND)
				boost = 0.0
				_coyote = 0.12
				velocity = Vector3(before.x, 0, before.z).limit_length(HERO_SPRINT)
				_land(maxf(closing, 5.0))
				return
		elif closing > 38.0 and _ram_cooldown <= 0.0:
			_ram_cooldown = 0.6
			if Game.fx:
				Game.fx.impact(&"concrete", c.get_position(), n, clampf(closing / 60.0, 0.6, 2.0))
				Game.fx.crack(c.get_position(), n, clampf(closing / 25.0, 1.5, 5.0))
			Sound.at(&"impact_beton", c.get_position())
			Game.vibrate(80)
			velocity = before.bounce(n) * 0.22
			boost_time = 0.0
			take_hit(Hit.make(clampf((closing - 38.0) * 0.12, 2.0, 12.0), &"fall", n, c.get_position(), 0.0, self))

func _ground_below(reach: float) -> float:
	var from := global_position + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (reach + 0.5), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var h: float = r.position.y if r else global_position.y - reach
	if Game.city: h = maxf(h, Game.city.water_height(global_position))
	return h

# --- Combat ---------------------------------------------------------------------------------------------------------

func _want_attack(heavy: bool) -> void:
	if transformation.busy: return
	if state == State.ATTACK:
		if _state_time > _state_length * 0.25: _queued = &"heavy" if heavy else &"light"
		return
	if state in [State.GROUND, State.FLY, State.AIR]: _attack(heavy)

func _attack(heavy: bool) -> void:
	_queued = &""
	_attack_target = _find_target(9.0 if suited else 4.0)
	_attack_heavy = heavy
	var chain: Array = [&"punch_1", &"punch_2", &"kick_1", &"punch_3", &"punch_4", &"kick_2"]
	var action: StringName = chain[_combo_step % chain.size()]
	if heavy: action = &"ground_slam" if state == State.AIR else [&"uppercut", &"kick_3"][_combo_step % 2]
	_combo_step += 1
	_attack_kind = &"kick" if String(action).begins_with("kick") else (&"slam" if action == &"ground_slam" else &"punch")
	var tempo := 1.18 if suited else 1.0
	var length := avatar.play(action, tempo, 0.07)
	if length <= 0.0: length = 0.62 if heavy else 0.44
	_attack_hit_done = false
	_attack_fallback = length * 0.55
	_set_state(State.ATTACK, length)
	Sound.at(&"coup_air", global_position + Vector3.UP * 1.3, -4.0)
	# Fente vers la cible : le corps franchit la distance, il ne se téléporte pas.
	_lunge = Vector3.ZERO
	_lunge_time = minf(length * 0.4, 0.26)
	if _attack_target:
		var gap := _target_point(_attack_target) - (global_position + Vector3.UP * 1.1)
		if not flying: gap.y = 0.0
		var reach := maxf(0.0, gap.length() - 1.15)
		_lunge = gap.normalized() * minf(reach / maxf(_lunge_time, 0.05), 42.0 if suited else 9.0)
	elif _wanted.length() > 0.2: _lunge = _wanted.normalized() * (7.0 if suited else 3.5)

func _move_attack(dt: float) -> void:
	if is_instance_valid(_attack_target): _turn_to(_attack_target.global_position - global_position, 22.0, dt)
	elif _wanted.length() > 0.2: _turn_to(_wanted, 9.0, dt)
	var want := _lunge if _state_time < _lunge_time else Vector3.ZERO
	var y := velocity.y
	velocity = velocity.move_toward(want, (260.0 if _state_time < _lunge_time else 70.0) * dt)
	if not flying: velocity.y = -1.5 if is_on_floor() else y - GRAVITY * dt
	if not flying and velocity.y <= 0.1: _step_lag = minf(_step_lag + Step.climb(self, dt), 0.45)
	move_and_slide()
	if not _attack_hit_done and _state_time > _attack_fallback + 0.12: _strike()
	if _queued != &"" and _state_time > _state_length * 0.62: _attack(_queued == &"heavy")
	elif _state_time >= _state_length: _end_action()

func _on_action_event(_action: StringName, event: StringName) -> void:
	if event == &"hit" and state == State.ATTACK and not _attack_hit_done: _strike()

func _strike() -> void:
	_attack_hit_done = true
	var forward := Vector3.FORWARD.rotated(Vector3.UP, heading)
	var center := global_position + Vector3.UP * 1.15 + forward * 0.95
	var amount := (26.0 if _attack_heavy else 11.0) * (1.0 if suited else 0.45) * damage_factor * (1.0 + minf(combo, 20) * 0.02)
	var hits := 0
	for body in _bodies_in(center, 1.35 if not _attack_heavy else 1.75):
		if body == self: continue
		var d: Vector3 = (body.global_position - global_position)
		d.y = 0.0
		var push := d.normalized() * 1.0 + Vector3.UP * (0.55 if _attack_heavy else 0.12)
		var contact := center.lerp(_target_point(body), 0.55)
		_deal(body, Hit.make(amount, _attack_kind, push, contact, (15.0 if suited else 5.0) if _attack_heavy else (4.5 if suited else 2.0), self, _attack_heavy))
		hits += 1
	if hits > 0:
		if Game.fx: Game.fx.slowmo.emit(0.12 if _attack_heavy else 0.35, 0.07 if _attack_heavy else 0.035)
		Game.vibrate(55 if _attack_heavy else 25)
		_set_combo(combo + hits)
		_combo_timer = 2.6

func _deal(body: Node, hit: Hit) -> void:
	if not body.has_method(&"take_hit"): return
	body.take_hit(hit)
	struck.emit(body, hit)
	if Game.fx: Game.fx.impact(&"metal" if body.is_in_group(&"breakables") else &"punch", hit.point, -hit.direction, clampf(hit.amount / 18.0, 0.5, 2.0))
	Sound.at(&"coup_metal" if body.is_in_group(&"breakables") else (&"coup_lourd" if hit.heavy else &"coup_chair"), hit.point)

func _set_combo(n: int) -> void:
	if n == combo: return
	combo = n
	if n == 0: _combo_step = 0
	combo_changed.emit(n)

func _target_point(t: Node3D) -> Vector3:
	return t.global_position + Vector3.UP * (1.1 if t is CharacterBody3D else 0.6)

func _bodies_in(center: Vector3, radius: float) -> Array:
	var s := SphereShape3D.new()
	s.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform.origin = center
	q.collision_mask = (1 << 1) | (1 << 3) | (1 << 5)
	q.exclude = [get_rid()]
	var out := []
	for r in get_world_3d().direct_space_state.intersect_shape(q, 16):
		if r.collider and r.collider.has_method(&"take_hit") and r.collider not in out: out.append(r.collider)
	return out

func _alive(n) -> bool:
	return is_instance_valid(n) and n.is_inside_tree() and (n.get(&"health") == null or n.health > 0.0)

func _find_target(reach: float) -> Node3D:
	if _alive(lock_target) and lock_target.global_position.distance_to(global_position) < reach * 1.8: return lock_target
	var ahead := _wanted.normalized() if _wanted.length() > 0.2 else Vector3.FORWARD.rotated(Vector3.UP, heading)
	var best: Node3D = null
	var score := INF
	for n in get_tree().get_nodes_in_group(&"combatants"):
		if n == self or not _alive(n) or n.is_in_group(&"allies"): continue
		var d: Vector3 = n.global_position - global_position
		if d.length() > reach or absf(d.y) > (4.0 if flying else 2.2): continue
		var s := d.length() * (1.6 - Vector3(d.x, 0, d.z).normalized().dot(ahead))
		if s < score:
			score = s
			best = n
	return best

func _toggle_lock() -> void:
	if lock_target:
		lock_target = null
		return
	var best: Node3D = null
	var score := INF
	var cam := Game.camera
	for n in get_tree().get_nodes_in_group(&"combatants"):
		if n == self or not _alive(n) or n.is_in_group(&"allies"): continue
		var d := _target_point(n) - cam.global_position
		var s := d.length() * (1.0 + 4.0 * cam.global_basis.z.angle_to(-d))
		if d.length() < 130.0 and s < score:
			score = s
			best = n
	lock_target = best

func _validate_lock() -> void:
	if lock_target and (not _alive(lock_target) or lock_target.global_position.distance_to(global_position) > 170.0): lock_target = null

func _dodge() -> void:
	if state not in [State.GROUND, State.FLY, State.ATTACK] or transformation.busy: return
	var side := _wanted if _wanted.length() > 0.2 else -Vector3.FORWARD.rotated(Vector3.UP, heading)
	_dodge_dir = side.normalized()
	var local := _dodge_dir.rotated(Vector3.UP, -heading)
	var action := &"dodge_b"
	if absf(local.x) > absf(local.z): action = &"dodge_r" if local.x > 0.0 else &"dodge_l"
	elif local.z < 0.0:
		action = &"dodge_l" if local.x < 0.0 else &"dodge_r"
	var length := avatar.play(action, 1.15, 0.06)
	_set_state(State.DODGE, clampf(length, 0.34, 0.62) if length > 0.0 else 0.42)
	_invulnerable = 0.34
	Sound.at(&"esquive", global_position)

func _move_dodge(dt: float) -> void:
	var u := _state_time / _state_length
	var push := (15.0 if suited else 8.0) * (1.0 - smoothstep(0.35, 1.0, u))
	var y := velocity.y
	velocity = _dodge_dir * push
	if not flying: velocity.y = -1.5 if is_on_floor() else y - GRAVITY * dt
	if not flying and velocity.y <= 0.1: _step_lag = minf(_step_lag + Step.climb(self, dt), 0.45)
	move_and_slide()
	if u >= 1.0: _end_action()

func _end_action() -> void:
	if flying: _set_state(State.FLY)
	else: _set_state(State.GROUND if is_on_floor() else State.AIR)

func take_hit(hit: Hit) -> void:
	if health <= 0.0 or state in [State.FROZEN, State.DOWN]: return
	if _invulnerable > 0.0:
		if hit.source and hit.source != self and state == State.DODGE and _state_time < 0.22:
			perfect_dodge.emit()
			if Game.fx: Game.fx.slowmo.emit(0.3, 0.45)
		return
	if powers.shield_filter(hit): return
	var facing := hit.direction.dot(Vector3.FORWARD.rotated(Vector3.UP, heading))
	if blocking and facing < 0.35 and hit.kind != &"fall":
		if _clock - _block_start < 0.2:
			Sound.at(&"parade", hit.point)
			if Game.fx: Game.fx.impact(&"metal", hit.point, -hit.direction, 0.8)
			if hit.source and hit.source != self and hit.source.has_method(&"take_hit") and hit.source is Node3D and hit.source.global_position.distance_to(global_position) < 4.0:
				hit.source.take_hit(Hit.make(8.0, &"punch", -hit.direction, hit.point, 6.0, self, true))
			return
		hit.amount *= 0.25
		hit.heavy = false
	health = maxf(0.0, health - hit.amount * (armor_factor if suited else 2.2))
	avatar.encaisse(hit.direction, clampf(hit.amount * 0.16 + hit.force * 0.12, 0.8, 4.5))
	if Game.camera is HeroCamera and hit.kind != &"fall": Game.camera.kick(hit.direction.normalized() * clampf(hit.amount * 0.05, 0.3, 1.6))
	_since_hurt = 0.0
	damaged.emit(hit)
	Game.vibrate(60 if hit.heavy else 30)
	Sound.at(&"coup_armure" if suited else &"coup_chair", hit.point)
	if health <= 0.0:
		_fall_defeated(hit)
		return
	if hit.kind == &"fall": return
	_release_powers()
	var push := hit.direction * hit.force
	if hit.heavy:
		if flying: _set_flying(false)
		velocity = push + Vector3.UP * 3.0
		var l := avatar.play(&"knockdown", 1.0, 0.06)
		_set_state(State.DOWN, maxf(l, 0.9))
		_invulnerable = _state_length + 0.9
	elif state != State.ATTACK or hit.amount > 9.0:
		velocity = push
		var local := hit.direction.rotated(Vector3.UP, -heading)
		var a := &"hit_front"
		if absf(local.x) > absf(local.z): a = &"hit_l" if local.x > 0.0 else &"hit_r"
		elif local.z < 0.0: a = &"hit_back"
		var l := avatar.play(a, 1.1, 0.05)
		_set_state(State.HURT, clampf(l * 0.6, 0.22, 0.5))
		_invulnerable = maxf(_invulnerable, 0.3)

func _move_hurt(dt: float) -> void:
	var y := velocity.y
	velocity = velocity.move_toward(Vector3.ZERO, 30.0 * dt)
	if not flying: velocity.y = -1.5 if is_on_floor() else y - GRAVITY * dt
	move_and_slide()
	if _state_time >= _state_length: _end_action()

func _move_down(dt: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 9.0 * dt)
	velocity.z = move_toward(velocity.z, 0.0, 9.0 * dt)
	velocity.y = -1.5 if is_on_floor() else velocity.y - GRAVITY * dt
	move_and_slide()
	if health > 0.0 and _state_time >= _state_length and (is_on_floor() or _state_time > _state_length + 2.0):
		var l := avatar.play(&"getup_back", 1.35, 0.12)
		if l <= 0.0: _end_action()
		else: _set_state(State.HURT, l * 0.8)

func _fall_defeated(hit: Hit) -> void:
	_release_powers()
	_set_flying(false)
	lock_target = null
	_set_combo(0)
	_set_state(State.DOWN, 9999.0)
	velocity = hit.direction * minf(hit.force, 9.0) + Vector3.UP * 2.0
	if avatar.play(&"death", 1.0, 0.08) <= 0.0: avatar.ragdoll(velocity * 6.0, hit.point)
	defeated.emit()

# --- Divers ---------------------------------------------------------------------------------------------------------

func revive(ratio := 1.0) -> void:
	health = max_health * ratio
	avatar.stop_action(0.0)
	avatar.recover()
	velocity = Vector3.ZERO
	_invulnerable = 2.0
	_since_hurt = 0.0
	_end_action()

func teleport(t: Transform3D) -> void:
	global_position = t.origin
	heading = t.basis.get_euler().y
	avatar.rotation.y = heading
	velocity = Vector3.ZERO
	yaw_rate = 0.0
	boost = 0.0
	_virage = 0.0
	_poussee = Vector3.ZERO
	_elan = 0.0
	_air_time = 0.0
	_fall_speed = 0.0
	_safe = t
	if flying: _set_flying(false)
	if health > 0.0 and state != State.FROZEN: _set_state(State.GROUND)
	reset_physics_interpolation()
	avatar.reset_physics_interpolation()
	if Game.camera is HeroCamera: Game.camera.snap()

func heal(n: float) -> void:
	health = minf(max_health, health + n)

func freeze(on: bool) -> void:
	if on:
		_release_powers()
		_set_state(State.FROZEN)
	elif state == State.FROZEN: _end_action()

func _move_frozen(dt: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 20.0 * dt)
	velocity.z = move_toward(velocity.z, 0.0, 20.0 * dt)
	if flying: velocity.y = move_toward(velocity.y, 0.0, 30.0 * dt)
	else: velocity.y = -1.5 if is_on_floor() else velocity.y - GRAVITY * dt
	_turn_to(Vector3.ZERO, 0.0, dt)
	move_and_slide()

func _push_objects() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var b := c.get_collider()
		if b is RigidBody3D: b.apply_impulse(-c.get_normal() * minf(b.mass, 60.0) * clampf(speed * 0.25, 0.2, 6.0), c.get_position() - b.global_position)

func _guard_world(dt: float) -> void:
	# Limite du monde : le vent de mer repousse, jamais de mur invisible sec.
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > WORLD_LIMIT:
		var back := -flat.normalized() * (flat.length() - WORLD_LIMIT) * 2.0
		velocity.x += back.x * dt * 6.0
		velocity.z += back.y * dt * 6.0
		if flat.length() > WORLD_LIMIT + 60.0:
			flat = flat.normalized() * (WORLD_LIMIT + 60.0)
			global_position.x = flat.x
			global_position.z = flat.y
	var water: float = Game.city.water_height(global_position) if Game.city else -INF
	if global_position.y < water - 0.4:
		if suited and health > 0.0:
			global_position.y = water - 0.4
			velocity.y = maxf(velocity.y, 9.0)
			if state in [State.GROUND, State.AIR]: _take_off()
			Sound.at(&"plouf", global_position)
		else:
			teleport(_safe)
			return
	if global_position.y < -40.0 or not global_position.is_finite():
		teleport(_safe)
		return
	_safe_timer -= dt
	if _safe_timer <= 0.0 and state == State.GROUND and is_on_floor() and get_floor_normal().y > 0.9 and global_position.y > water + 0.6:
		_safe_timer = 0.5
		_safe = Transform3D(Basis(Vector3.UP, heading), global_position + Vector3.UP * 0.05)

func _drive_avatar(dt: float) -> void:
	_step_lag *= exp(-13.0 * dt)
	avatar.position.y = -_step_lag
	avatar.rotation.y = heading
	avatar.move_velocity = velocity
	if flying: avatar.mode = Avatar.Mode.FLY
	elif state == State.AIR or (state == State.ATTACK and not is_on_floor()): avatar.mode = Avatar.Mode.AIR
	elif avatar.mode != Avatar.Mode.RAGDOLL or health > 0.0: avatar.mode = Avatar.Mode.GROUND
	if not flying:
		boost = move_toward(boost, 0.0, dt * 4.0)
		bank = move_toward(bank, 0.0, dt * 3.0)
		_sonic = false
	avatar.boost = boost
	avatar.bank = bank
	# Le regard part avant les épaules, les épaules avant les pieds.
	avatar.cap = angle_difference(heading, atan2(-_wanted.x, -_wanted.z)) if _wanted.length() > 0.2 and state in [State.GROUND, State.FLY] else 0.0
	# Tant que « monter » est tenu au sol, les jambes se chargent : le départ n'a rien d'un ascenseur.
	avatar.charge = smoothstep(0.02, 0.13, _up_time) if suited and state == State.GROUND and _up_time > 0.0 else 0.0
	var aiming := powers.active != &"" or lock_target != null
	if _alive(lock_target): avatar.aim_target = _target_point(lock_target)
	elif Game.camera is HeroCamera: avatar.aim_target = Game.camera.aim_point()
	avatar.aim_weight = move_toward(avatar.aim_weight, (1.0 if powers.active != &"" else 0.55) if aiming else 0.0, dt * 5.0)
	if blocking and avatar.current_action() == &"": avatar.play(&"block_loop", 1.0, 0.1)
	elif not blocking and avatar.current_action() == &"block_loop": avatar.stop_action(0.15)
	if Game.fx: Game.fx.speed_effects(avatar, velocity)

func _drive_powers(dt: float) -> void:
	if Game.camera is HeroCamera:
		var from: Vector3 = Game.camera.global_position
		var toward: Vector3 = (_target_point(lock_target) - from).normalized() if _alive(lock_target) else -Game.camera.global_basis.z
		powers.set_aim(from, toward)
		if powers.active in [&"solaire", &"metal"] and state in [State.GROUND, State.FLY] and boost < 0.5:
			var flat := Vector3(toward.x, 0, toward.z)
			_turn_to(flat, 12.0, dt)
	powers.tick(dt)

func _on_footstep(_foot: StringName, at: Vector3, how_fast: float) -> void:
	var ground: StringName = Game.city.surface(at) if Game.city else &"beton"
	Sound.step(ground, at, how_fast, suited)
