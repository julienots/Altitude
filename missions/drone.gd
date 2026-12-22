extends Enemy
## Drone d'Hélion : orbite, plonge de côté, tire deux décharges. Tombe comme une pierre quand il est touché à mort.
const Models := preload("res://missions/models.gd")
var _body: Node3D
var _rotors: Array[Node3D] = []
var _orbit := 0.0
var _height := 4.0
var _tilt := Vector3.ZERO
var _hum: AudioStreamPlayer3D
var _spin := 0.0

func _build() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var s := SphereShape3D.new()
	s.radius = 0.42
	_shape = CollisionShape3D.new()
	_shape.shape = s
	add_child(_shape)
	_body = Models.make("drone")
	_body.scale = Vector3.ONE * 1.15
	add_child(_body)
	for i in 4:
		var r := _body.find_child("helice_%d" % i, true, false)
		if r: _rotors.append(r)
	_orbit = randf() * TAU
	_height = randf_range(2.6, 5.0)
	_hum = Sound.loop(&"drone_boucle", self, -8.0)

func chest() -> Vector3: return global_position
func can_be_grabbed() -> bool: return not out
func bark(_w: StringName) -> void: pass
func muzzle() -> Vector3: return global_position + facing() * 0.4 - Vector3.UP * 0.08

func _think(dt: float) -> void:
	match state:
		State.POST, State.SUSPECT:
			_hover(global_position if patrol.is_empty() else patrol[_patrol_i], 3.0, dt)
			if not patrol.is_empty() and global_position.distance_to(patrol[_patrol_i]) < 1.5: _patrol_i = (_patrol_i + 1) % patrol.size()
			elif patrol.is_empty(): _heading += dt * 0.5
		State.ALERT:
			_hover(global_position, 1.0, dt)
			if _t >= _length: _go(State.FIGHT)
		State.FIGHT: _fight(dt)
		State.AIM: _aim(dt)
		State.DODGE:
			velocity = _dodge_dir * 14.0 * (1.0 - _t / _length)
			if _t >= _length: _go(State.FIGHT)
		State.STAGGER:
			velocity = velocity.move_toward(Vector3.ZERO, 18.0 * dt)
			_heading += dt * 9.0
			if _t >= _length: _go(State.FIGHT)
		State.HELD: pass
		_: velocity = velocity.move_toward(Vector3.ZERO, 12.0 * dt)

func _play(_a: StringName, _s := 1.0, _b := 0.1) -> float: return 0.0

func _fight(dt: float) -> void:
	if target == null: _hover(_seen_at + Vector3.UP * _height, 5.0, dt); return
	var d := target.global_position - global_position
	_watch_powers(d.length())
	if state != State.FIGHT: return
	_orbit += dt * 0.5 * _side
	var goal := target.global_position + Vector3(sin(_orbit), 0, cos(_orbit)) * 9.0 + Vector3.UP * _height
	_hover(goal, spec.vitesse if d.length() > 14.0 else 5.5, dt)
	_turn(d, 6.0, dt)
	if _cool <= 0.0 and _sees and d.length() < float(spec.tir.portee) and Squad.ask(self):
		_shots = int(spec.tir.rafale)
		_aim_locked = false
		_announce(float(spec.tir.annonce), false)
		_go(State.AIM, threat_total)
		Gear.laser(self, true)

func _aim(dt: float) -> void:
	velocity = velocity.move_toward(Vector3.ZERO, 16.0 * dt)
	if target == null: _finish_attack(); return
	if not _aim_locked:
		_aim_dir = (_target_chest() - muzzle()).normalized()
		_turn(_aim_dir, 9.0, dt)
		if _t > _length - 0.2: _aim_locked = true
	Gear.laser_aim(self, muzzle(), _aim_dir)
	if _t < _length: return
	_shoot(muzzle() + _aim_dir * 20.0, 46.0, float(spec.tir.degats), &"bullet_drone")
	Sound.at(&"drone_tir", global_position)
	_shots -= 1
	if _shots > 0:
		_go(State.AIM, 0.24)
		Gear.laser(self, true)
	else:
		_side = -_side
		_finish_attack()

func _hover(goal: Vector3, pace: float, dt: float) -> void:
	var d := goal - global_position
	if d.length() > 0.3 and not Terrain.sees(global_position, global_position + d.limit_length(3.0), 1): d = Vector3.UP * 4.0 + d * 0.3
	for e in mates(2.2): d += (global_position - e.global_position).normalized() * 1.5
	velocity = velocity.move_toward((d * 1.6).limit_length(pace), 15.0 * dt)
	velocity.y += sin(_t * 2.3 + get_instance_id() % 6) * 0.02

func _watch_powers(dist: float) -> void:
	if _dodge_cool > 0.0 or target != Game.player or Game.camera == null: return
	var p := Game.player
	var rush := p.speed > 25.0 and dist < 14.0 and p.velocity.normalized().dot((global_position - p.global_position).normalized()) > 0.9
	if not rush and (p.powers == null or p.powers.active == &""): return
	if not rush and (-Game.camera.global_basis.z).dot((global_position - Game.camera.global_position).normalized()) < 0.97: return
	_dodge_cool = 1.6
	if randf() > float(spec.esquive): return
	_dodge_dir = ((global_position - p.global_position).cross(Vector3.UP).normalized() * _side + Vector3.UP * 0.4).normalized()
	Squad.release(self)
	_go(State.DODGE, 0.45)

func take_hit(hit: Hit) -> void:
	if out: return
	var amount := hit.amount * (2.0 if hit.kind in [&"shock", &"metal"] else 1.0)
	health -= amount
	hurt.emit(self, hit)
	if not alerted: alert(hit.point)
	if health <= 0.0: _defeat(hit); return
	_interrupt()
	velocity += hit.direction * hit.force
	_go(State.STAGGER, 0.6)

func _fall(_push: Vector3, _at := Vector3.INF) -> void: _go(State.FIGHT)

func _defeat(hit: Hit) -> void:
	_interrupt()
	velocity = hit.direction * minf(hit.force, 16.0) + Vector3.UP * 2.0
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	if Game.fx: Game.fx.impact(&"metal", global_position, -hit.direction, 1.2)
	_leave(&"ko")

func _tick_out(dt: float) -> void:
	if _length == 0.0:
		velocity.y -= 20.0 * dt
		_tilt += Vector3(7, 3, 9) * dt
		move_and_slide()
		if is_on_floor() or get_slide_collision_count() > 0 or _t > 4.0:
			_length = 1.0
			if Game.fx: Game.fx.explosion(global_position, 1.6, 0.35)
			Sound.at(&"explosion_voiture", global_position)
			if _hum: _hum.stop()
			visible = false
			_t = 58.0
		_body.rotation = Vector3(_tilt.x, _heading, _tilt.z)
	elif _t > 60.0: queue_free()

func _move_body(_dt: float) -> void: move_and_slide()
func _check_water() -> void: pass

func _drive_avatar(dt: float) -> void:
	var local := velocity.rotated(Vector3.UP, -_heading)
	_tilt = _tilt.lerp(Vector3(clampf(local.z * 0.05, -.5, .5), 0, clampf(-local.x * 0.05, -.5, .5)), 1.0 - exp(-6.0 * dt))
	_body.rotation = Vector3(_tilt.x, _heading, _tilt.z)
	_spin += dt * 47.0
	for r in _rotors: r.rotation.y = _spin
