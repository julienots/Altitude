class_name HeroCamera extends Camera3D
## Caméra d'épaule, comme tenue à la main : elle respire, encaisse la course, recule avec la vitesse et glisse le long des murs.
## Seul le joueur la fait tourner (choix de Julien). Le retour automatique derrière le héros existe en option (« camera_auto »).
var yaw := 0.0                     # angle voulu par le joueur ; l'image le rejoint en deux ou trois trames
var pitch := -0.12
var target: Player
var cinematic := false:            # une cinématique tient la caméra
	set(v):
		cinematic = v
		_neuve = true
var _vue_l := 0.0; var _vue_t := -0.12
var _focus := Vector3.ZERO
var _reach := 4.2
var _trauma := 0.0
var _noise := FastNoiseLite.new()
var _clock := 0.0
var _recenter := false
var _calme := 9.0                  # secondes depuis le dernier regard du joueur
var _probe := SphereShape3D.new()
var _neuve := true                 # première image : on se place sans amorti
# Cadre : recul, écart d'épaule, hauteur du pivot, focale. Chacun rejoint sa cible sans à-coup (ressort critique).
var _cadre := Vector4(4.0, 0.5, 1.55, 57.0)
var _cadre_v := Vector4.ZERO
var _houle := 0.0                  # intensité du porté : 0 immobile, 1 sprint
var _choc := Vector3.ZERO; var _choc_v := Vector3.ZERO     # déplacement du cadre après une réception ou un coup

func _ready() -> void:
	near = 0.08
	far = 3200.0
	fov = _cadre.w
	process_priority = 50
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_probe.radius = 0.16
	_noise.frequency = 0.9
	Game.input.pressed.connect(func(a: StringName) -> void: if a == &"camera": _recenter = true)

func snap() -> void:
	if not target: return
	yaw = target.heading
	_vue_l = yaw; _vue_t = pitch
	_focus = target.global_position + Vector3.UP * 1.5
	_recenter = false
	_neuve = true

func add_trauma(amount: float, at: Vector3) -> void:
	var fade := clampf(1.0 - global_position.distance_to(at) / 90.0, 0.0, 1.0)
	_trauma = minf(1.0, _trauma + amount * fade * fade * float(Game.settings.secousses))

## Pousse le cadre dans une direction du monde (m/s) ; il revient tout seul. Sert aux réceptions et aux coups.
func kick(v: Vector3) -> void:
	_choc_v += v.limit_length(4.0) * float(Game.settings.secousses)

func aim_point() -> Vector3:
	return global_position - global_basis.z * 60.0

func _cadrer(p: Player, vite: float) -> Vector4:
	var v := p.velocity.length()
	var c := Vector4(3.95, 0.50, 1.56, 57.0)
	if not p.suited: c = Vector4(3.25, 0.46, 1.53, 55.0)
	if p.flying:
		c = Vector4(lerpf(4.2, 4.5, vite), lerpf(0.42, 0.0, vite), lerpf(1.56, 1.45, vite), 58.0 + 14.0 * vite + 4.0 * p.boost)
		# En piqué le monde se rue vers l'objectif.
		c.w += 6.0 * vite * clampf(-p.velocity.y / maxf(v, 1.0) - 0.25, 0.0, 0.6)
	elif p.state == Player.State.AIR:
		var chute := smoothstep(11.0, 34.0, -p.velocity.y)
		c.x += 1.3 * chute; c.w += 9.0 * chute
	else:
		var course := smoothstep(5.0, 12.5, v)
		c.x += 0.55 * course; c.z -= 0.10 * course; c.w += 6.0 * course; c.y -= 0.14 * course
	if p.lock_target: c.x += 0.75; c.y *= 0.6; c.z += 0.08
	elif p.combo > 0 and not p.flying: c.x += 0.45
	if p.powers and p.powers.active in [&"solaire", &"metal"]:
		# Visée à l'épaule : le héros à gauche, la cible au centre.
		c = Vector4(2.55 + 1.6 * vite, 0.66, 1.62, 50.0 + 12.0 * vite)
	c.x *= float(Game.settings.get("recul_camera", 1.0))
	return c

func _process(dt: float) -> void:
	if not target or cinematic: return
	# Le ralenti ne doit pas freiner la main du joueur.
	var real := dt / maxf(Engine.time_scale, 0.05)
	_clock += real
	_regarder(real)
	# L'image rejoint le doigt en une trentaine de millièmes : le grain du tactile disparaît, l'angle ne dépasse jamais.
	var suit := 1.0 if _neuve else 1.0 - exp(-34.0 * real)
	_vue_l = lerp_angle(_vue_l, yaw, suit)
	_vue_t = lerpf(_vue_t, pitch, suit)
	var body := target.get_global_transform_interpolated().origin - Vector3.UP * target.step_offset()
	var v := target.velocity
	var vite := smoothstep(15.0, 110.0, v.length()) if target.flying else 0.0
	var but := _cadrer(target, vite)
	if _neuve: _cadre = but; _cadre_v = Vector4.ZERO
	else:
		var w := 9.0 if but.x < _cadre.x - 0.6 and not target.flying else 5.0      # on se rapproche vite pour viser, on recule doucement
		var pas := minf(real, 0.05)
		_cadre_v += ((but - _cadre) * w * w - _cadre_v * 2.0 * w) * pas
		_cadre += _cadre_v * pas
	# Le point suivi : ferme à l'horizontale, plus doux en hauteur pour que marches et bosses ne secouent pas l'image.
	var goal := body + Vector3.UP * _cadre.z
	if _neuve: _focus = goal
	var plat := 1.0 - exp(-lerpf(15.0, 24.0, vite) * dt)
	var haut := 1.0 - exp(-(11.0 if target.is_on_floor() else lerpf(17.0, 24.0, vite)) * dt)
	_focus.x = lerpf(_focus.x, goal.x, plat); _focus.z = lerpf(_focus.z, goal.z, plat); _focus.y = lerpf(_focus.y, goal.y, haut)
	var lag := goal - _focus
	if lag.length() > 1.4: _focus = goal - lag.normalized() * 1.4
	_choc_v += (-_choc * 190.0 - _choc_v * 19.0) * minf(real, 0.03)
	_choc += _choc_v * minf(real, 0.03)
	var view := Basis(Vector3.UP, _vue_l) * Basis(Vector3.RIGHT, _vue_t)
	# Regarder vers le haut rapproche la caméra du sol et du héros ; regarder vers le bas la fait monter et reculer.
	var recul := _cadre.x * (1.0 - 0.30 * smoothstep(0.0, 1.0, _vue_t) * (1.0 - vite) + 0.14 * smoothstep(0.1, 1.1, -_vue_t))
	var pivot := _cast(_focus + _choc, view.x * _cadre.y + Vector3.UP * 0.16 * smoothstep(0.0, 0.9, _vue_t))
	var free := pivot.distance_to(_cast(pivot, view.z * recul))
	# Deux palpeurs sur les côtés : la caméra se rapproche avant d'être masquée par un angle de mur, sans saut.
	var doux := free
	if free >= recul - 0.01 and vite < 0.5:
		for s: float in [-0.34, 0.34]:
			var d := view.z.rotated(Vector3.UP, s)
			doux = minf(doux, lerpf(recul, pivot.distance_to(_cast(pivot, d * recul)), 0.45))
	_reach = doux if _neuve else lerpf(_reach, doux, 1.0 - exp(-(9.0 if doux < _reach else 4.0) * real))
	_reach = minf(_reach, free)
	_neuve = false
	global_basis = view
	global_position = pivot + view.z * _reach
	_porter(real, v, vite)
	fov = clampf(_cadre.w, 40.0, 100.0)
	target.avatar.visible = _reach > 0.75

func _regarder(real: float) -> void:
	var look := Game.input.take_look() * 0.0042 * float(Game.settings.sensibilite) * clampf(_cadre.w / 57.0, 0.7, 1.15)
	yaw = wrapf(yaw - look.x, -PI, PI)
	pitch = clampf(pitch - look.y * (-1.0 if Game.settings.inverser_y else 1.0), -1.35, 1.2)
	_calme += real
	if look.length() > 0.0001: _recenter = false; _calme = 0.0
	if _recenter:
		yaw = lerp_angle(yaw, target.heading, 1.0 - exp(-9.0 * real))
		pitch = lerpf(pitch, -0.12, 1.0 - exp(-9.0 * real))
		if absf(angle_difference(yaw, target.heading)) < 0.01: _recenter = false
	if is_instance_valid(target.lock_target):
		var d: Vector3 = target.lock_target.global_position + Vector3.UP - (target.global_position + Vector3.UP * 1.5)
		yaw = lerp_angle(yaw, atan2(-d.x, -d.z), 1.0 - exp(-4.5 * real))
		pitch = lerpf(pitch, clampf(atan2(d.y, Vector2(d.x, d.z).length()) - 0.1, -1.1, 0.9), 1.0 - exp(-3.5 * real))
	elif Game.settings.get("camera_auto", false) and _calme > 1.3 and target.powers.active == &"":
		# Option : après un moment sans regard, elle revient se placer derrière la course. Un demi-tour vers l'objectif ne l'entraîne pas.
		var allure := smoothstep(1.5, 9.0, Vector2(target.velocity.x, target.velocity.z).length())
		var ecart := angle_difference(yaw, target.heading)
		var part := allure * smoothstep(1.3, 2.4, _calme) * (1.0 - smoothstep(2.0, 2.7, absf(ecart)))
		yaw = wrapf(yaw + ecart * (1.0 - exp(-1.9 * part * real)), -PI, PI)
		if not target.flying: pitch = lerpf(pitch, -0.12, 1.0 - exp(-0.9 * part * real))

## Le porté : souffle au repos, pas dans la course, vibration de l'air à grande vitesse, puis les secousses des impacts.
func _porter(real: float, v: Vector3, vite: float) -> void:
	var gout := float(Game.settings.secousses)
	var au_sol: bool = target.state == Player.State.GROUND
	var allure := smoothstep(1.0, 12.0, v.length()) if au_sol else 0.0
	_houle = lerpf(_houle, maxf(allure, vite * 0.8), 1.0 - exp(-3.5 * real))
	var a := (0.0022 + 0.0042 * _houle) * gout
	rotate_object_local(Vector3.RIGHT, a * _noise.get_noise_2d(_clock * (1.1 + 1.6 * _houle), 10.0) * 2.0)
	rotate_object_local(Vector3.UP, a * _noise.get_noise_2d(_clock * (0.9 + 1.4 * _houle), 60.0) * 2.0)
	if au_sol and target.avatar:
		# Le pas du héros se sent dans l'image : deux petites chutes par foulée, calées sur ses pieds.
		var f: float = target.avatar.phase_pas() * TAU
		global_position += global_basis.y * (-cos(f * 2.0) * 0.016 * allure * gout) + global_basis.x * (sin(f) * 0.012 * allure * gout)
		rotate_object_local(Vector3.BACK, sin(f) * 0.0035 * allure * gout)
	_trauma = maxf(0.0, _trauma - real * 1.5)
	var s := maxf(_trauma * _trauma, 0.035 * smoothstep(0.55, 1.0, vite) * gout)
	if s > 0.0001:
		rotate_object_local(Vector3.RIGHT, 0.045 * s * _noise.get_noise_2d(_clock * 28.0, 0.0))
		rotate_object_local(Vector3.UP, 0.045 * s * _noise.get_noise_2d(_clock * 28.0, 50.0))
		rotate_object_local(Vector3.BACK, 0.06 * s * _noise.get_noise_2d(_clock * 28.0, 90.0))
	if vite > 0.02: rotate_object_local(Vector3.BACK, target.bank * 0.15 * smoothstep(0.1, 0.8, vite))

func _cast(from: Vector3, motion: Vector3) -> Vector3:
	if motion.length() < 0.001: return from
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform.origin = from
	q.motion = motion
	q.collision_mask = 1
	var r := get_world_3d().direct_space_state.cast_motion(q)
	return from + motion * (r[0] if r.size() > 0 else 1.0)
