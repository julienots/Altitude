extends AnimatableBody3D
## Fourgon en fuite : suit la voirie, bouscule, tire par l'arrière, ralentit sous les coups, s'arrête quand il a son compte.
signal stopped
signal escaped
const Models := preload("res://missions/models.gd")
const Terrain := preload("res://missions/terrain.gd")
const Bolt := preload("res://missions/bolt.gd")
var health := 150.0
var max_health := 150.0
var display_name := "Fourgon d'Hélion"
var top := 17.0
var speed := 0.0
var route: PackedVector3Array = []
var active := true
var heading := 0.0
var shooters := true
var laps := 0
var _i := 0
var _wheels: Array[Node3D] = []
var _spin := 0.0
var _shoot := 3.0
var _body: Node3D
var _engine: AudioStreamPlayer3D
var _up := Vector3.UP
var _skid := 0.0
var _bump_in := 0.0
var smoking: Node3D

func _init() -> void:
	collision_layer = 1 << 5
	collision_mask = 0
	sync_to_physics = false
	add_to_group(&"breakables")

func _ready() -> void:
	_body = Models.make("fourgon_caisse")
	add_child(_body)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(2.0, 2.1, 5.3)
	c.shape = s
	c.position.y = 1.4
	add_child(c)
	for w in [Vector3(.88, .415, -1.72), Vector3(-.88, .415, -1.72), Vector3(.88, .415, 1.62), Vector3(-.88, .415, 1.62)]:
		var r := Models.make("fourgon_roue")
		r.position = w
		add_child(r)
		_wheels.append(r)
	max_health = health
	_engine = Sound.loop(&"voiture_roule_boucle", self, -2.0)
	rotation.y = heading

static func road(a: Vector3, b: Vector3) -> PackedVector3Array:
	if Game.city == null: return PackedVector3Array([a, b])
	if Game.city.has_method(&"path_on_roads"): return Game.city.path_on_roads(a, b)
	return Game.city.path_on_sidewalks(a, b)

func take_hit(h: Hit) -> void:
	if not active or h.source == self or h.source is Enemy: return
	health -= h.amount
	speed *= 0.86 if not h.heavy else 0.55
	_skid = clampf(_skid + randf_range(-0.12, 0.12) * (2.0 if h.heavy else 1.0), -.4, .4)
	if Game.fx: Game.fx.impact(&"metal", h.point, -h.direction, 1.0)
	if health <= 0.0: _stop()

func _stop() -> void:
	active = false
	health = 0.0
	remove_from_group(&"breakables")
	Sound.at(&"voiture_freinage", global_position)
	if Game.fx: Game.fx.explosion(global_position + Vector3.UP * 1.2 + forward() * 2.0, 1.8, 0.3)
	stopped.emit()

func forward() -> Vector3: return Vector3.FORWARD.rotated(Vector3.UP, heading)

func _physics_process(dt: float) -> void:
	if not active:
		speed = move_toward(speed, 0.0, 16.0 * dt)
		heading += _skid * speed * 0.05 * dt
	elif route.size() > 0:
		if _i >= route.size():
			laps += 1
			_i = 0
			route = road(global_position, Terrain.ground(Game.city.random_street_point(global_position, 120.0, 260.0)) if Game.city else global_position)
			if laps > 6: active = false; escaped.emit(); return
			if route.is_empty(): return
		var d := route[_i] - global_position
		d.y = 0.0
		if d.length() < 3.5: _i += 1
		var turn := angle_difference(heading, atan2(-d.x, -d.z)) if d.length() > 0.1 else 0.0
		speed = move_toward(speed, top * (0.55 + 0.45 * health / max_health) * (1.0 - 0.6 * clampf(absf(turn), 0.0, 1.0)), 6.0 * dt)
		heading += clampf(turn, -1.0, 1.0) * dt * 2.6 + _skid * dt
		_skid = move_toward(_skid, 0.0, dt * 0.4)
		_bump_in -= dt
		if _bump_in <= 0.0: _bump()
		_fire_back(dt)
		if Game.city: Game.city.scare(global_position + forward() * 9.0, 9.0)
	if absf(speed) > 0.05:
		var p := global_position + forward() * speed * dt
		if Game.city:
			var y := Game.city.floor_height(p + Vector3.UP * 0.8)
			if absf(y - p.y) < 2.5: p.y = lerpf(p.y, y, 1.0 - exp(-14.0 * dt))
		var yaw := Basis(Vector3.UP, heading)
		var lean := clampf(_skid * 0.2, -.08, .08)
		global_transform = Transform3D(yaw * Basis(Vector3.BACK, lean), p)
	_spin -= speed * dt / 0.415
	for w in _wheels: w.rotation.x = _spin
	if _engine: _engine.pitch_scale = clampf(0.7 + speed / 22.0, 0.6, 1.8)

func _bump() -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.2
	q.shape = s
	q.transform.origin = global_position + forward() * 3.4 + Vector3.UP
	q.collision_mask = (1 << 5) | (1 << 1) | (1 << 2)
	q.exclude = [get_rid()]
	for r in Terrain.space().intersect_shape(q, 3):
		var c = r.collider
		if c and c.has_method(&"take_hit"):
			_bump_in = 0.6
			c.take_hit(Hit.make(8.0, &"metal", forward() + Vector3.UP * 0.2, global_position + forward() * 2.8 + Vector3.UP, 7.0, self, true))

func _fire_back(dt: float) -> void:
	if not shooters or Game.player == null: return
	_shoot -= dt
	var back := global_position - forward() * 2.9 + Vector3.UP * 1.6
	var to := Game.player.global_position + Vector3.UP * 1.2 - back
	if _shoot > 0.0 or to.length() > 55.0 or to.normalized().dot(-forward()) < 0.3: return
	_shoot = 2.2 * float(Game.missions.progress.diff().cadence) if Game.missions else 2.2
	var b := Bolt.new()
	b.setup(self, back, (to + Vector3(randf_range(-1, 1), randf_range(-.6, .6), randf_range(-1, 1))).normalized() * 60.0, 6.0, &"bullet")
	get_parent().add_child(b)
	Sound.at(&"pistolet_tir", back)
