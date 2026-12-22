extends CharacterBody3D
## Drone de l'Aiguilleur : vol à inertie, laser de visée, rafales de trois balles, chute en feu quand il est abattu.
const VIE := 22.0
var actif := false
var vie := 0.0
var health := 0.0
var _boss: VillainPowers
var _i := 0
var _reste := 0.0
var _tir := 0.0
var _vise := -1.0
var _coups := 0
var _chute := false
var _t := 0.0
var _visuel: MeshInstance3D
var _boucle: AudioStreamPlayer3D
var _forme: CollisionShape3D
var _but := Vector3.ZERO

func batir(boss: VillainPowers, i: int) -> void:
	_boss = boss
	_i = i
	name = "Drone%d" % i
	top_level = true
	collision_layer = 0
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_visuel = MeshInstance3D.new()
	var fx := FX.courant
	if fx:
		_visuel.mesh = fx.modeles.drone
		var m := ShaderMaterial.new()
		m.shader = load("res://fx/shaders/drone.gdshader")
		m.set_shader_parameter(&"metal", load("res://fx/tex/metal_couleur.jpg"))
		_visuel.material_override = m
	_visuel.scale = Vector3.ONE * 1.35
	add_child(_visuel)
	_forme = CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.5
	_forme.shape = s
	_forme.disabled = true
	add_child(_forme)
	visible = false
	set_physics_process(false)

func lancer(p: Vector3, duree: float) -> void:
	actif = true
	visible = true
	_chute = false
	vie = VIE
	health = VIE
	_reste = duree
	_tir = 1.6 + _i * 0.7
	_vise = -1.0
	global_position = p
	velocity = Vector3.UP * 3.0
	reset_physics_interpolation()
	collision_layer = 1 << 3
	_forme.disabled = false
	add_to_group(&"combatants")
	set_physics_process(true)
	_boucle = Sound.loop(&"drone_boucle", self, -6.0)
	if FX.courant: FX.courant.onde(p, 0.2, 1.8, 0.25, 0.6, 0.2)

func take_hit(hit: Hit) -> void:
	if not actif or _chute: return
	vie -= hit.amount
	health = maxf(vie, 0.0)
	velocity += hit.direction * minf(hit.force, 14.0)
	if FX.courant: FX.courant.impact(&"metal", hit.point, -hit.direction, 0.5)
	if vie <= 0.0:
		_chute = true
		_reste = 1.6
		remove_from_group(&"combatants")
		Sound.at(&"drone_destruction", global_position)

func _physics_process(dt: float) -> void:
	_t += dt
	_reste -= dt
	var fx := FX.courant
	if _chute:
		velocity += Vector3(sin(_t * 9.0) * 14.0, -13.0, cos(_t * 9.0) * 14.0) * dt
		_visuel.rotate_object_local(Vector3(0.4, 1, 0.2).normalized(), dt * 11.0)
		if fx and fmod(_t, 0.05) < dt:
			fx.volute(global_position, Vector3.UP, 0.3, 1.4, 1.3, Color(0.06, 0.055, 0.05, 0.6), 1.0, -0.3)
			fx.naitre(&"boule", global_position, velocity * 0.4, 0.35, 1.0, 0.4, 0.9, -1.0, Color(0.08, 0.07, 0.06, 0.7), randf() * TAU, 0.0, -99.0, 1.2)
		if move_and_slide() or _reste <= 0.0:
			if fx: fx.explosion(global_position, 1.0, 0.45)
			_ranger()
		return
	if _reste <= 0.0:
		if fx: fx.onde(global_position, 0.2, 1.4, 0.2, 0.5, 0.2)
		_ranger()
		return
	var cible: Node3D = null
	for n in _boss._victimes(): cible = n
	if cible:
		var c := cible.global_position + Vector3.UP * 1.1
		var a := _t * 0.55 + _i * TAU / 4.0
		var but := c + Vector3(cos(a) * 8.0, 4.0 + sin(_t * 1.3 + _i) * 0.7, sin(a) * 8.0)
		velocity += ((but - global_position) * 2.6 - velocity * 1.9).limit_length(24.0) * dt
		var d := c - global_position
		var vers := Basis.looking_at(d.normalized(), Vector3.UP) if absf(d.normalized().y) < 0.98 else _visuel.basis
		var pente := velocity * 0.035
		var q := Quaternion(Vector3.UP, (Vector3.UP + Vector3(pente.x, 0, pente.z)).normalized()) * vers.get_rotation_quaternion()
		_visuel.basis = Basis(_visuel.basis.get_rotation_quaternion().slerp(q, minf(1.0, dt * 7.0))).scaled(Vector3.ONE * 1.35)
		_tir -= dt
		if _tir <= 0.0 and _vise < 0.0 and d.length() < 26.0 and _boss._libre(global_position, c):
			_vise = 0.55
			_coups = 3
			_but = c
			_boss.warn.emit(&"drones", cible.global_position, 0.8, 0.55)
			Sound.at(&"drone_alerte", global_position)
		if _vise >= 0.0:
			_vise -= dt
			var canon := global_position + _visuel.basis.orthonormalized() * Vector3(0, -0.09, -0.46)
			if _vise > 0.12: _but = _but.lerp(c, minf(1.0, dt * 5.0))
			if fx and _coups == 3 and fmod(_t, 0.034) < dt: fx.arc(canon, _but, Color(1.0, 0.10, 0.05, 0.35), 0.003, 0.05, 0.0)
			if _vise < 0.0:
				_coups -= 1
				_vise = 0.09 if _coups > 0 else -1.0
				if _coups <= 0: _tir = randf_range(1.8, 2.8)
				_tirer(canon, _but + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 0.12, fx)
	move_and_slide()

func _tirer(a: Vector3, b: Vector3, fx: FX) -> void:
	var dir := (b - a).normalized()
	var fin := a + dir * 40.0
	Sound.at(&"drone_tir", a, -3.0, randf_range(0.95, 1.06))
	velocity -= dir * 0.8
	if not fx: return
	var h := fx.toucher(a, fin, 1 | (1 << 2) | (1 << 5), [get_rid()])
	if h:
		fin = h.position
		if h.collider.has_method(&"take_hit"): _boss._frapper(h.collider, 4.0, &"bullet", dir, h.position, 1.5)
		else: fx.impact(&"bullet", h.position, h.normal, 1.0)
	fx.eclair(a, 0.12, 0.45, 0.05, Color(1.0, 0.78, 0.45, 0.8))
	fx.naitre(&"etincelles", a, dir * 220.0, a.distance_to(fin) / 220.0 + 0.01, 0.0, 0.010, 0.012, 0.0, Color(1, 1, 1, 1), -99.0)
	fx.lumiere(a, Color(1.0, 0.75, 0.45), 1.6, 5.0, 0.06)

func _ranger() -> void:
	actif = false
	visible = false
	health = 0.0
	collision_layer = 0
	_forme.set_deferred(&"disabled", true)
	if is_in_group(&"combatants"): remove_from_group(&"combatants")
	if _boucle: _boucle.queue_free()
	_boucle = null
	set_physics_process(false)
