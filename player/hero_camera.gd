class_name HeroCamera extends Camera3D
## Caméra d'épaule. Seul le joueur la fait tourner (choix de Julien) ; elle suit, recule avec la vitesse et évite les murs.
var yaw := 0.0
var pitch := -0.12
var target: Player
var cinematic := false            # une cinématique tient la caméra
var _focus := Vector3.ZERO
var _reach := 4.2
var _side := 0.46
var _trauma := 0.0
var _noise := FastNoiseLite.new()
var _clock := 0.0
var _recenter := false
var _probe := SphereShape3D.new()
var _lens := 58.0

func _ready() -> void:
	near = 0.08
	far = 3200.0
	fov = _lens
	process_priority = 50
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_probe.radius = 0.16
	_noise.frequency = 0.9
	Game.input.pressed.connect(func(a: StringName) -> void: if a == &"camera": _recenter = true)

func snap() -> void:
	if not target: return
	yaw = target.heading
	_focus = target.global_position + Vector3.UP * 1.5
	_recenter = false

func add_trauma(amount: float, at: Vector3) -> void:
	var fade := clampf(1.0 - global_position.distance_to(at) / 90.0, 0.0, 1.0)
	_trauma = minf(1.0, _trauma + amount * fade * fade * float(Game.settings.secousses))

func aim_point() -> Vector3:
	return global_position - global_basis.z * 60.0

func _process(dt: float) -> void:
	if not target or cinematic: return
	# Le ralenti ne doit pas freiner la main du joueur.
	var real := dt / maxf(Engine.time_scale, 0.05)
	_clock += real
	var look := Game.input.take_look() * 0.0042 * float(Game.settings.sensibilite)
	yaw = wrapf(yaw - look.x, -PI, PI)
	pitch = clampf(pitch - look.y * (-1.0 if Game.settings.inverser_y else 1.0), -1.35, 1.2)
	if look.length() > 0.0001: _recenter = false
	if _recenter:
		yaw = lerp_angle(yaw, target.heading, 1.0 - exp(-9.0 * real))
		pitch = lerpf(pitch, -0.12, 1.0 - exp(-9.0 * real))
		if absf(angle_difference(yaw, target.heading)) < 0.01: _recenter = false
	if is_instance_valid(target.lock_target):
		var d: Vector3 = target.lock_target.global_position + Vector3.UP - (target.global_position + Vector3.UP * 1.5)
		yaw = lerp_angle(yaw, atan2(-d.x, -d.z), 1.0 - exp(-4.5 * real))
		pitch = lerpf(pitch, clampf(atan2(d.y, Vector2(d.x, d.z).length()) - 0.1, -1.1, 0.9), 1.0 - exp(-3.5 * real))
	var body := target.get_global_transform_interpolated().origin
	var v := target.velocity
	var fast := smoothstep(15.0, 110.0, v.length())
	var goal := body + Vector3.UP * lerpf(1.52, 1.15, float(target.flying) * fast)
	# Latence faible et bornée : on sent l'accélération sans jamais perdre le héros.
	_focus = _focus.lerp(goal, 1.0 - exp(-lerpf(18.0, 26.0, fast) * dt))
	var lag := goal - _focus
	if lag.length() > 1.4: _focus = goal - lag.normalized() * 1.4
	var view := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var wanted := lerpf(4.0, 6.6, fast) + (0.7 if target.lock_target else 0.0)
	if not target.suited: wanted = 3.4
	if target.powers and target.powers.active == &"solaire": wanted = 3.1
	var side_goal := lerpf(0.46, 0.0, fast)
	_side = lerpf(_side, side_goal, 1.0 - exp(-4.0 * real))
	var pivot := _cast(_focus, view.x * _side)
	var back := view.z * wanted
	var end := _cast(pivot, back)
	var free := pivot.distance_to(end)
	_reach = free if free < _reach else lerpf(_reach, free, 1.0 - exp(-5.0 * real))
	global_basis = view
	global_position = pivot + view.z * _reach
	_lens = lerpf(_lens, 58.0 + 20.0 * fast + 4.0 * target.boost, 1.0 - exp(-3.5 * real))
	_trauma = maxf(0.0, _trauma - real * 1.5)
	var s := _trauma * _trauma
	if s > 0.0001:
		rotate_object_local(Vector3.RIGHT, 0.045 * s * _noise.get_noise_2d(_clock * 28.0, 0.0))
		rotate_object_local(Vector3.UP, 0.045 * s * _noise.get_noise_2d(_clock * 28.0, 50.0))
		rotate_object_local(Vector3.BACK, 0.06 * s * _noise.get_noise_2d(_clock * 28.0, 90.0))
	if fast > 0.6: rotate_object_local(Vector3.BACK, target.bank * 0.12 * fast)
	fov = _lens
	target.avatar.visible = _reach > 0.75

func _cast(from: Vector3, motion: Vector3) -> Vector3:
	if motion.length() < 0.001: return from
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform.origin = from
	q.motion = motion
	q.collision_mask = 1
	var r := get_world_3d().direct_space_state.cast_motion(q)
	return from + motion * (r[0] if r.size() > 0 else 1.0)
