class_name Powers extends Node3D
## Pouvoirs de NOCTIS : solaire, onde, metal, arcane, eveil. Le visuel passe par FX ; ici vivent l'énergie,
## les recharges, la visée assistée, les forces et les dégâts. Tout avance dans tick(), appelé en physique.
signal power_started(p: StringName)
signal power_ended(p: StringName)

const COUT := {&"solaire": 6.0, &"onde": 26.0, &"metal": 14.0, &"arcane": 5.0, &"eveil": 55.0}
const DEBIT := {&"solaire": 19.0, &"metal": 6.0, &"arcane": 7.0}
const RECHARGE := {&"solaire": 0.7, &"onde": 3.2, &"metal": 2.2, &"arcane": 0.9, &"eveil": 45.0}
const REGEN := 10.0
const PORTEE := 150.0
const ASSISTANCE := 0.075        # demi-angle d'aide à la visée, en radians
const PARADE := 0.28             # fenêtre de renvoi après l'appui
const EVEIL_DUREE := 15.0
const M_CORPS := (1 << 1) | (1 << 3) | (1 << 5)
const OR := Color(1.0, 0.74, 0.32)

var energy := 100.0
var cooldowns := {&"solaire": 0.0, &"onde": 0.0, &"metal": 0.0, &"arcane": 0.0, &"eveil": 0.0}
var active: StringName = &""
var eveil_restant := 0.0
var corps: CharacterBody3D
var avatar: Avatar
var cible: Node3D
var point_vise := Vector3.ZERO
var _origine := Vector3.ZERO
var _dir := Vector3.FORWARD
var _exclus: Array[RID] = []
var _age := 0.0
var _repos := 9.0
var _pas := 0.0
var _degats := 0.0
var _visee_t := 0.0
var _lampe: OmniLight3D
var _boucle: AudioStreamPlayer3D
var _boucle_eveil: AudioStreamPlayer3D
# solaire
var _bout := Vector3.ZERO
var _dir_rayon := Vector3.ZERO
var _dernier := Vector3.INF
var _derniere_n := Vector3.ZERO
var _longueur := 0.0
var _trace_t := 0.0
# onde
var _fronts: Array[Dictionary] = []
var _plongee := false
var _plongee_t := 0.0
var _pousse_t := -1.0
# metal
var _tenus: Array[Dictionary] = []
var _lances: Array[Dictionary] = []
var _tir_t := 0.0
# arcane
var _bouclier := 0.0
var _parade := 0.0
var _coups := PackedVector4Array()
var _coup_i := 0
# eveil
var _facteurs := {}
var _arc_t := 0.0
var _g := RandomNumberGenerator.new()

func setup(body: CharacterBody3D, a: Avatar) -> void:
	corps = body
	avatar = a
	_exclus = [body.get_rid()]
	_lampe = OmniLight3D.new()
	_lampe.visible = false
	_lampe.omni_range = 7.0
	_lampe.omni_attenuation = 1.3
	add_child(_lampe)
	for i in 6: _coups.append(Vector4(0, 1, 0, -99))
	_dir = -a.global_basis.z if a.is_inside_tree() else Vector3.FORWARD

func set_aim(origin: Vector3, direction: Vector3) -> void:
	_origine = origin
	if direction.length_squared() > 0.001: _dir = direction.normalized()

func dispo(p: StringName) -> bool:
	return cooldowns.get(p, 1.0) <= 0.0 and energy >= COUT.get(p, 999.0) * _cout()

func press(power: StringName, on: bool) -> void:
	if not corps or not COUT.has(power): return
	if not on:
		if active == power and power in [&"solaire", &"metal", &"arcane"]: _finir()
		return
	if active == power or not dispo(power):
		if active != power: Sound.ui(&"energie_vide")
		return
	if _plongee: return
	if active != &"": _finir()
	energy = maxf(0.0, energy - COUT[power] * _cout())
	match power:
		&"eveil":
			_eveiller()
			return
		&"onde": cooldowns[power] = RECHARGE[power]
	active = power
	_age = 0.0
	_pas = 0.0
	_degats = 0.0
	power_started.emit(power)
	match power:
		&"solaire":
			_dir_rayon = Vector3.ZERO
			_dernier = Vector3.INF
			_longueur = 0.0
			avatar.play(&"cast_beam_loop", 1.0, 0.10)
			_sonner(&"solaire_charge", &"solaire_boucle")
		&"onde":
			if _en_vol(): _plonger()
			else:
				_pousse_t = 0.17
				avatar.play(&"cast_push", 1.25, 0.05)
				Sound.at(&"onde_charge", _centre())
		&"metal":
			avatar.play(&"cast_pull_loop", 1.0, 0.12)
			_sonner(&"metal_soulevement", &"metal_boucle")
			_saisir()
		&"arcane":
			_parade = PARADE
			avatar.play(&"cast_shield_loop", 1.0, 0.08)
			_sonner(&"arcane_ouverture", &"arcane_boucle")

func tick(dt: float) -> void:
	if not corps: return
	_age += dt
	for k in cooldowns: cooldowns[k] = maxf(0.0, cooldowns[k] - dt)
	_visee_t -= dt
	if active != &"" and _visee_t <= 0.0:
		_visee_t = 0.08
		_viser()
	if active == &"": _repos += dt
	else: _repos = 0.0
	if _repos > 0.5: energy = minf(100.0, energy + REGEN * (1.9 if eveil_restant > 0.0 else 1.0) * dt)
	if DEBIT.has(active):
		energy -= DEBIT[active] * _cout() * dt
		if energy <= 0.0:
			energy = 0.0
			_finir()
	match active:
		&"solaire": _solaire(dt)
		&"onde": _onde(dt)
		&"metal": _metal(dt)
	_avancer_bouclier(dt)
	_avancer_fronts(dt)
	_suivre_lances(dt)
	if eveil_restant > 0.0: _eveil(dt)
	if active != &"solaire" and eveil_restant <= 0.0 and _lampe.visible:
		_lampe.light_energy = move_toward(_lampe.light_energy, 0.0, dt * 14.0)
		_lampe.visible = _lampe.light_energy > 0.01

func _finir() -> void:
	var p := active
	if p == &"": return
	active = &""
	match p:
		&"solaire":
			if FX.courant:
				FX.courant.couper_rayons()
				if _dernier != Vector3.INF: FX.courant.trace(FX.Trace.BRULURE, _dernier + _derniere_n * 0.002, _derniere_n, 0.95, 40.0, 1.9)
				_dernier = Vector3.INF
			Sound.at(&"solaire_fin", _centre())
		&"metal": _lancer()
		&"onde":
			_plongee = false
			_pousse_t = -1.0
	if p != &"onde": cooldowns[p] = maxf(cooldowns[p], RECHARGE[p])
	if _boucle:
		_boucle.queue_free()
		_boucle = null
	if avatar.current_action() in [&"cast_beam_loop", &"cast_pull_loop", &"cast_shield_loop"]: avatar.stop_action(0.18)
	power_ended.emit(p)

# --- Outils -----------------------------------------------------------------------------------------------------------

func _cout() -> float: return 0.6 if eveil_restant > 0.0 else 1.0
func _force() -> float:
	var f = corps.get(&"damage_factor")
	return float(f) if f != null else (1.6 if eveil_restant > 0.0 else 1.0)
func _centre() -> Vector3: return corps.global_position + Vector3.UP * 1.15
func _en_vol() -> bool:
	if corps.get(&"flying") == true: return FX.courant == null or corps.global_position.y - FX.courant.hauteur_sol(corps.global_position, 60.0) > 2.5
	return not corps.is_on_floor() and FX.courant != null and corps.global_position.y - FX.courant.hauteur_sol(corps.global_position, 60.0) > 4.0

func _sonner(debut: StringName, boucle: StringName) -> void:
	Sound.at(debut, _centre())
	if _boucle: _boucle.queue_free()
	_boucle = Sound.loop(boucle, self, -3.0)

func _vivant(n: Variant) -> bool:
	return is_instance_valid(n) and n is Node3D and n.is_inside_tree() and not n.is_queued_for_deletion() and (n.get(&"health") == null or float(n.get(&"health")) > 0.0)

func _milieu(n: Node3D) -> Vector3: return n.global_position + Vector3.UP * (1.1 if n is CharacterBody3D else 0.5)

func _rai(a: Vector3, b: Vector3, masque := 1 | M_CORPS) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, masque, _exclus)
	return get_world_3d().direct_space_state.intersect_ray(q)

func _viser() -> void:
	# point sous le viseur, puis aide légère vers l'ennemi le plus proche de l'axe
	var depart := _origine + _dir * maxf(0.0, (_centre() - _origine).dot(_dir))
	var h := _rai(depart, depart + _dir * PORTEE)
	point_vise = h.position if h else depart + _dir * PORTEE
	var mieux := ASSISTANCE * (1.6 if active == &"metal" else 1.0)
	cible = null
	for n in get_tree().get_nodes_in_group(&"combatants"):
		if n == corps or not _vivant(n): continue
		var d := _milieu(n) - depart
		var l := d.length()
		if l > PORTEE or l < 0.5: continue
		var a := d.angle_to(_dir) - minf(0.5 / l, 0.2)
		if a > mieux: continue
		var o := _rai(depart, _milieu(n), 1)
		if o: continue
		mieux = a
		cible = n
	if cible: point_vise = _milieu(cible)

func _toucher(n: Object, degats: float, genre: StringName, dir: Vector3, ou: Vector3, force: float, lourd := false) -> bool:
	if n and is_instance_valid(n) and n != corps and n.has_method(&"take_hit"):
		n.take_hit(Hit.make(degats * _force(), genre, dir, ou, force, corps, lourd))
		return true
	return false

# --- Solaire ----------------------------------------------------------------------------------------------------------

func _solaire(dt: float) -> void:
	var fx := FX.courant
	var charge := smoothstep(0.0, 0.24, _age)
	var yeux: bool = corps.velocity.length() > 30.0
	var g := avatar.anchor(&"hand_l")
	var d := avatar.anchor(&"hand_r")
	var but := (point_vise - _centre()).normalized()
	_dir_rayon = but if _dir_rayon == Vector3.ZERO else _dir_rayon.slerp(but, 1.0 - exp(-20.0 * dt)).normalized() if _dir_rayon.dot(but) > -0.95 else but
	var foyer := (g + d) * 0.5 + _dir_rayon * 0.55
	if yeux:
		var t := avatar.anchor(&"head") + _dir_rayon * 0.14 + Vector3.UP * 0.05
		var cote := _dir_rayon.cross(Vector3.UP).normalized() * 0.035
		g = t - cote
		d = t + cote
		foyer = t + _dir_rayon * 1.1
	_lampe.visible = true
	_lampe.light_color = Color(1.0, 0.70, 0.38)
	_lampe.global_position = foyer - _dir_rayon * 0.15 + Vector3.UP * 0.1
	_lampe.light_energy = (2.8 * charge * charge + (1.6 if _age > 0.24 else 0.0)) * (0.9 + 0.1 * sin(_age * 91.0))
	_pas -= dt
	if _age < 0.24:
		if fx and _pas <= 0.0:
			_pas = 0.03
			for m: Vector3 in [g, d]:
				fx.eclair(m, 0.10 * charge, 0.34 * charge, 0.07, Color(1.0, 0.66, 0.30, 0.9))
				fx.air_chaud(m, 0.3, 0.6, 0.2, 0.6)
				var o := m + Vector3(_g.randfn(), _g.randfn(), _g.randfn()) * 0.28
				fx.naitre(&"etincelles", o, (m - o) * 6.0, 0.16, 0.0, 0.004, 0.03, 0.0, Color(1, 1, 1, 1), -99.0)
		return
	if _longueur == 0.0:
		if fx: fx.shake.emit(0.22, foyer)
		corps.velocity -= _dir_rayon * (3.0 if _en_vol() else 0.8)
		Sound.at(&"solaire_impact", foyer)
	_longueur = minf(_longueur + 170.0 * dt, PORTEE)
	var h := _rai(foyer - _dir_rayon * 0.4, foyer + _dir_rayon * _longueur)
	_bout = h.position if h else foyer + _dir_rayon * _longueur
	if _en_vol(): corps.velocity -= _dir_rayon * 5.0 * dt
	_degats += dt
	if h:
		_longueur = foyer.distance_to(_bout) + 2.0
		var n: Object = h.collider
		if _degats >= 0.1:
			_degats -= 0.1
			if not _toucher(n, 3.2, &"beam", _dir_rayon, _bout, 1.1) and n is RigidBody3D: n.apply_impulse(_dir_rayon * minf(n.mass * 0.6, 60.0), _bout - n.global_position)
	else: _degats = minf(_degats, 0.1)
	if not fx: return
	var f := 1.0 + (0.35 if eveil_restant > 0.0 else 0.0)
	fx.rayon(0, g, foyer, 0.24 if not yeux else 0.10, 0.85 * f)
	fx.rayon(1, d, foyer, 0.24 if not yeux else 0.10, 0.85 * f)
	fx.rayon(2, foyer - _dir_rayon * 0.12, _bout, 0.58 if not yeux else 0.30, f)
	if _pas <= 0.0:
		_pas = 0.045
		fx.eclair(foyer, 0.22, 0.62, 0.08, Color(1.0, 0.72, 0.38, 0.65))
		var l := foyer.distance_to(_bout)
		fx.air_chaud(foyer + _dir_rayon * minf(l, 12.0) * _g.randf(), 0.8, 1.6, 0.30, 0.55, Vector3.UP * 0.6)
		var s := foyer + _dir_rayon * l * _g.randf()
		fx.etincelles(s, _dir_rayon, 1, 9.0, 0.35, Color(1, 1, 1, 1), 0.35)
		if h:
			var nn: Vector3 = h.normal
			fx.impact(&"beam", _bout, nn, f)
			fx.eclair(_bout + nn * 0.10, 0.9, 1.9, 0.11, Color(1.0, 0.66, 0.32, 2.0))
			fx.etincelles(_bout, (nn + _dir_rayon.bounce(nn)) * 0.5, 7, 11.0, 0.5, Color(1, 1, 1, 1), 0.9, Vector3.ZERO, 0.007)
			fx.lumiere(_bout + nn * 0.45, Color(1.0, 0.62, 0.30), 4.5 * f, 8.0, 0.16)
			_marquer(h, fx)

func _marquer(h: Dictionary, fx: FX) -> void:
	# le point d'impact laisse un sillon vitrifié continu, qui rougeoie puis s'éteint
	if not (h.collider is StaticBody3D):
		_dernier = Vector3.INF
		return
	var p: Vector3 = h.position
	var n: Vector3 = h.normal
	if _dernier == Vector3.INF or n.dot(_derniere_n) < 0.95 or _dernier.distance_to(p) > 5.0:
		_dernier = p
		_derniere_n = n
		_trace_t = 0.0
		fx.trace(FX.Trace.BRULURE, p, n, 1.5, 40.0, 3.0)
		return
	var l := p.distance_to(_dernier)
	_trace_t += 0.045
	if l > 0.22:
		fx.trace(FX.Trace.FONDU, (p + _dernier) * 0.5, n, 0.55, 40.0, 1.9, 0.0, 1.0, Color.WHITE, p - _dernier, l + 0.10, maxf(l * 0.8, 0.05))
		_dernier = p
		_trace_t = 0.0
	elif _trace_t > 0.35:
		_trace_t = 0.0
		fx.trace(FX.Trace.BRULURE, p + n * 0.003, n, _g.randf_range(1.1, 1.9), 40.0, 3.5)

# --- Onde -------------------------------------------------------------------------------------------------------------

func _onde(dt: float) -> void:
	if _plongee:
		_piquer(dt)
		return
	_pousse_t -= dt
	if _pousse_t <= 0.0:
		_decharger(_centre(), 11.0, 26.0, false)
		_finir()

func _decharger(p: Vector3, rayon: float, degats: float, sol: bool) -> void:
	_fronts.append({"p": p, "r": 0.6, "max": rayon, "d": degats, "vus": [corps], "sol": sol})
	Sound.at(&"onde_detonation", p)
	Sound.at(&"onde_queue", p, -4.0)
	if Game.city: Game.city.scare(p, rayon * 3.0)
	var fx := FX.courant
	if not fx: return
	var bas := fx.hauteur_sol(p, 6.0)
	var s := Vector3(p.x, bas, p.z)
	var c := fx.teinte_sol(s)
	fx.onde(p, 0.5, rayon * 1.25, rayon / 30.0, 1.5, 0.40)
	fx.onde(p, 0.2, rayon * 0.7, rayon / 26.0, 0.9, 0.15)
	fx.shake.emit(0.85 if sol else 0.5, p)
	fx.eclair(p, 0.4, 2.2, 0.07, Color(0.9, 0.95, 1.0, 0.45))
	if p.y - bas < 5.0:
		fx.couronne(s, 0.8, 22.0, 26, 1.5, Color(c.r, c.g, c.b, 0.60), 2.2)
		fx.couronne(s, 0.5, 11.0, 14, 1.2, Color(c.r, c.g, c.b, 0.45), 2.8, 0.06)
		fx.gravats(s + Vector3.UP * 0.05, Vector3.UP * 0.35, 40, 9.0, 0.05, c * 0.8, &"gravats", 0.0, 1.0)
		fx.feuilles(s, 3.0, Vector3.UP * 3.0, 8)
		if not sol: fx.trace(FX.Trace.FISSURES, s, Vector3.UP, 3.4, 40.0)
	if sol:
		fx.nappe(s, 0.6, 13.0, 1.9, 4.0, Color(c.r, c.g, c.b, 0.95))
		fx.crack(s, Vector3.UP, 5.2)
		fx.debris(s + Vector3.UP * 0.3, Vector3.UP, 12, &"beton")
		fx.gravats(s, Vector3.UP, 40, 8.0, 0.10, c * 0.8)
		for i in 6: fx.volute(s + Vector3.UP * 0.3 + Vector3(_g.randfn(), 0, _g.randfn()) * 1.3, Vector3(_g.randfn() * 2.5, _g.randf_range(1.5, 5.5), _g.randfn() * 2.5), 1.6, 4.4, _g.randf_range(1.6, 2.8), Color(c.r * 0.8, c.g * 0.8, c.b * 0.8, 0.26), 2.2, 0.35, -0.3)
		fx.slowmo.emit(0.25, 0.16)
	# les vitres proches encaissent la surpression
	var eclats := 0
	for i in 10:
		var a := i * TAU / 10.0 + _g.randf() * 0.4
		var d := Vector3(cos(a), _g.randf_range(0.0, 0.35), sin(a)).normalized()
		var h := _rai(p, p + d * rayon, 1)
		if not h or absf(h.normal.y) > 0.4: continue
		var vitre: bool = h.collider.get_meta(&"verre", false) or (Game.city != null and Game.city.surface(h.position) == &"verre")
		if vitre and eclats < 4:
			eclats += 1
			fx.impact(&"glass", h.position, h.normal, 1.2)
		else: fx.volute(h.position + h.normal * 0.2, h.normal * 1.2 + Vector3.DOWN * 0.6, 0.5, 1.7, 1.5, Color(c.r, c.g, c.b, 0.16), 1.6, 0.5)
	if eclats: Sound.at(&"verre_eclats", p)

func _avancer_fronts(dt: float) -> void:
	for i in range(_fronts.size() - 1, -1, -1):
		var f := _fronts[i]
		f.r += 40.0 * dt
		var r := minf(f.r, f.max)
		var fx := FX.courant
		var corps_l: Array = fx.corps_proches(f.p, r, M_CORPS | (1 << 4), _exclus) if fx else []
		for n in corps_l:
			if n in f.vus: continue
			f.vus.append(n)
			var c: Vector3 = _milieu(n)
			var d: Vector3 = c - f.p
			var k := clampf(1.15 - d.length() / f.max, 0.2, 1.0)
			var dir := (d.normalized() + Vector3.UP * (0.55 if f.sol else 0.32)).normalized()
			if n.collision_layer & (1 << 4): continue
			_toucher(n, f.d * k, &"shock", dir, c - d.normalized() * 0.3, 19.0 * k, k > 0.45)
			if n is RigidBody3D:
				if n.freeze and n.has_method(&"grab"):
					n.grab(true)
					n.grab(false)
				if not n.freeze:
					n.sleeping = false
					n.apply_impulse(dir * n.mass * (8.5 if n.mass > 500.0 else 13.0) * k, Vector3(_g.randfn(), _g.randf(), _g.randfn()) * 0.25)
		if f.r >= f.max: _fronts.remove_at(i)

func _plonger() -> void:
	_plongee = true
	_plongee_t = 0.0
	avatar.play(&"ground_slam", 1.0, 0.08)
	Sound.at(&"vol_acceleration", _centre())
	_viser()

func _piquer(dt: float) -> void:
	_plongee_t += dt
	var dir := (point_vise - corps.global_position).normalized()
	if dir.y > -0.5: dir = (Vector3(dir.x, 0, dir.z).normalized() * 0.75 + Vector3.DOWN).normalized()
	var v := lerpf(20.0, 85.0, smoothstep(0.08, 0.35, _plongee_t))
	corps.velocity = dir * v
	var fx := FX.courant
	var h := _rai(_centre(), _centre() + dir * (v * dt * 2.0 + 2.2), 1)
	if fx and _plongee_t > 0.15:
		if fx.qualite() > 0: fx.air_chaud(_centre() + dir * 0.5, 1.2, 2.2, 0.2, 0.8)
		fx.onde(_centre() + dir * 0.6, 0.6, 1.5, 0.12, 0.6, 0.3) if fmod(_plongee_t, 0.1) < dt else null
	if h or (_plongee_t > 0.15 and corps.is_on_floor()):
		if h: corps.global_position = h.position + h.normal * 0.02 - Vector3.UP * (0.0 if h.normal.y > 0.5 else 0.9)
		corps.velocity = Vector3.ZERO
		_plongee = false
		avatar.play(&"land_heavy", 1.0, 0.03)
		_decharger((h.position if h else corps.global_position) + Vector3.UP * 0.4, 14.0, 44.0, true)
		_finir()
	elif _plongee_t > 3.0:
		_decharger(_centre(), 11.0, 26.0, false)
		_finir()

# --- Métal ------------------------------------------------------------------------------------------------------------

func _saisir() -> void:
	_tenus.clear()
	_tir_t = 0.0
	var fx := FX.courant
	if not fx: return
	var c := _centre()
	var vus: Array = []
	var voitures := 0
	var proches := fx.corps_proches(c + _plat(_dir) * 5.0, 13.0, (1 << 1) | (1 << 5), _exclus)
	proches.sort_custom(func(a, b): return a.global_position.distance_squared_to(c) < b.global_position.distance_squared_to(c))
	for n in proches:
		if _tenus.size() >= 5: break
		if not n is RigidBody3D or not n.has_method(&"grab") or n in vus or _deja_lance(n): continue
		var lourd: bool = n.mass > 400.0
		if lourd and voitures >= 2: continue
		voitures += int(lourd)
		_prendre(n, lourd)
	# rien de métallique à portée : on arrache tôles, poutrelles et tuyaux au sol et aux murs
	var i := 0
	while _tenus.size() < (5 if voitures == 0 else 4) and i < 6:
		i += 1
		var a := i * TAU / 6.0 + _g.randf_range(-0.4, 0.4)
		var p := c + Vector3(cos(a), 0, sin(a)) * _g.randf_range(2.4, 4.6)
		var s := Vector3(p.x, fx.hauteur_sol(p, 9.0), p.z)
		if c.y - s.y > 8.5: s = p - Vector3.UP * 1.5
		var b := fx.ferraille(s + Vector3.UP * 0.12)
		if not b: break
		_prendre(b, false)
		var k := fx.teinte_sol(s)
		fx.trace(FX.Trace.ECLAT, s, Vector3.UP, 1.5, 40.0)
		fx.couronne(s, 0.2, 2.6, 6, 0.5, Color(k.r, k.g, k.b, 0.5), 1.3)
		fx.gravats(s, Vector3.UP, 10, 4.0, 0.06, k * 0.8)
	fx.shake.emit(0.18, c)

func _plat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z).normalized()
func _deja_lance(n: Object) -> bool:
	for l in _lances: if l.b == n: return true
	return false

func _prendre(b: RigidBody3D, lourd: bool) -> void:
	b.grab(true)
	b.sleeping = false
	b.add_collision_exception_with(corps)
	_tenus.append({"b": b, "lourd": lourd, "p0": b.global_position, "retard": _tenus.size() * 0.07 + (0.25 if lourd else 0.0), "i": _tenus.size(), "axe": Vector3(_g.randfn(), _g.randfn(), _g.randfn()).normalized()})

func _metal(dt: float) -> void:
	var fx := FX.courant
	var c := _centre()
	var avant := _plat(_dir)
	var droite := avant.cross(Vector3.UP)
	_pas -= dt
	var emet := _pas <= 0.0
	if emet: _pas = 0.07
	for k in range(_tenus.size() - 1, -1, -1):
		var o := _tenus[k]
		if not is_instance_valid(o.b):
			_tenus.remove_at(k)
			continue
		var b: RigidBody3D = o.b
		var t: float = _age - o.retard
		var but: Vector3
		if t < 0.42:
			# il résiste : tremblement, puis l'adhérence cède
			var tr := smoothstep(0.0, 0.42, t)
			but = o.p0 + Vector3(_g.randfn(), absf(_g.randfn()), _g.randfn()) * 0.05 * tr + Vector3.UP * 0.12 * tr
		else:
			var a: float = float(o.i) * TAU / maxf(_tenus.size(), 1.0) + _age * (0.55 if o.lourd else 1.25)
			var r: float = 4.6 if o.lourd else 2.5
			but = c + droite * cos(a) * r + avant * sin(a) * r * 0.75 + Vector3.UP * ((3.4 if o.lourd else 1.1) + 0.35 * sin(_age * 2.1 + o.i * 1.7))
		var raide: float = 26.0 if o.lourd else 48.0
		var acc := (but - b.global_position) * raide - (b.linear_velocity - corps.velocity) * (7.5 if o.lourd else 9.0)
		b.linear_velocity += acc.limit_length(70.0 if o.lourd else 140.0) * dt
		b.angular_velocity = b.angular_velocity.lerp(o.axe * (0.6 if o.lourd else 1.9), dt * 2.0)
		if fx and emet:
			if t < 0.9 or _g.randf() < 0.25:
				var k2 := fx.teinte_sol(b.global_position)
				fx.volute(b.global_position + Vector3(_g.randfn(), -0.3, _g.randfn()) * (0.9 if o.lourd else 0.3), Vector3.DOWN * 0.6, 0.18, 0.9 if o.lourd else 0.5, 1.2, Color(k2.r, k2.g, k2.b, 0.30), 1.0, 0.7)
				fx.gravats(b.global_position, Vector3.DOWN, 1, 1.0, 0.03, k2 * 0.7)
			if _g.randf() < 0.22: fx.arc(avatar.anchor(&"hand_l" if _g.randf() < 0.5 else &"hand_r"), b.global_position, Color(0.62, 0.70, 1.0, 0.20), 0.0035, 0.09, 0.07, _g.randf_range(-0.1, 0.1))
	if fx and emet and _g.randf() < 0.5: fx.air_chaud(avatar.anchor(&"hand_l" if _g.randf() < 0.5 else &"hand_r"), 0.3, 0.8, 0.3, 0.7)

func _lancer() -> void:
	_viser()
	var i := 0
	for o in _tenus:
		if is_instance_valid(o.b):
			_lances.append({"b": o.b, "lourd": o.lourd, "retard": i * 0.085, "t": 0.0, "vus": [corps, o.b], "parti": false, "v": Vector3.ZERO, "chocs": 0})
			i += 1
	_tenus.clear()
	if i:
		avatar.play(&"cast_throw", 1.1, 0.06)
		Sound.at(&"metal_lancer", _centre())

func _suivre_lances(dt: float) -> void:
	var fx := FX.courant
	for i in range(_lances.size() - 1, -1, -1):
		var l := _lances[i]
		l.t += dt
		if not is_instance_valid(l.b):
			_lances.remove_at(i)
			continue
		var b: RigidBody3D = l.b
		if not l.parti:
			b.linear_velocity *= exp(-6.0 * dt)
			if l.t < l.retard: continue
			l.parti = true
			b.grab(false)
			var but := _milieu(cible) if _vivant(cible) else point_vise + Vector3(_g.randfn(), _g.randfn() * 0.5, _g.randfn()) * 0.5
			var d := but - b.global_position
			var vit := 34.0 if l.lourd else 56.0
			var tv := d.length() / vit
			if _vivant(cible) and cible is CharacterBody3D: d += (cible as CharacterBody3D).velocity * tv * 0.8
			var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
			b.linear_velocity = d.normalized() * vit + Vector3.UP * g * tv * 0.5
			b.angular_velocity = Vector3(_g.randfn(), _g.randfn(), _g.randfn()) * (2.0 if l.lourd else 7.0)
			l.v = b.linear_velocity
			l.t = 0.0
			l.retard = 0.0
			if fx:
				fx.onde(b.global_position, 0.3, 1.8 if not l.lourd else 3.5, 0.2, 0.7, 0.2)
				fx.shake.emit(0.28 if l.lourd else 0.10, b.global_position)
			continue
		var p := b.global_position
		if fx:
			for n in fx.corps_proches(p + b.linear_velocity * dt * 0.5, 2.1 if l.lourd else 0.85, M_CORPS, _exclus, 8):
				if n in l.vus or n is RigidBody3D and not n.has_method(&"take_hit"): continue
				l.vus.append(n)
				var dir: Vector3 = l.v.normalized()
				_toucher(n, 58.0 if l.lourd else 21.0, &"throw", dir + Vector3.UP * 0.2, _milieu(n) - dir * 0.3, 15.0 if l.lourd else 9.0, l.lourd or l.v.length() > 30.0)
				fx.impact(&"metal", _milieu(n) - dir * 0.3, -dir, 1.6 if l.lourd else 0.9)
				Sound.at(&"metal_choc", p)
				b.linear_velocity *= 0.45
		var ecart: float = (b.linear_velocity - l.v).length()
		if ecart > 11.0 and l.chocs < 3:
			l.chocs += 1
			if fx:
				var n: Vector3 = (b.linear_velocity - l.v).normalized()
				var h := _rai(p, p - n * 3.0, 1)
				var q: Vector3 = h.position if h else p
				fx.impact(&"metal", q, n, 1.0)
				fx.impact(&"concrete", q, n, clampf(ecart / 30.0, 0.5, 1.8) * (1.4 if l.lourd else 0.8))
				Sound.at(&"metal_choc", p, 0.0 if l.lourd else -4.0, _g.randf_range(0.85, 1.1))
		l.v = b.linear_velocity
		if l.t > 3.0:
			b.remove_collision_exception_with(corps)
			_lances.remove_at(i)

# --- Arcane -----------------------------------------------------------------------------------------------------------

func _avancer_bouclier(dt: float) -> void:
	_parade = maxf(0.0, _parade - dt)
	var ouvert := active == &"arcane"
	_bouclier = move_toward(_bouclier, float(ouvert), dt * (4.5 if ouvert else 5.5))
	var fx := FX.courant
	if not fx: return
	var b := fx.boucliers[0]
	b.visible = _bouclier > 0.01
	if not b.visible: return
	b.global_transform = Transform3D(Basis.from_scale(Vector3(1.12, 1.30, 1.12)), corps.global_position + Vector3.UP * 1.02)
	var m: ShaderMaterial = b.material_override
	m.set_shader_parameter(&"clock", fx.clock)
	m.set_shader_parameter(&"charge", _bouclier)
	m.set_shader_parameter(&"parade", clampf(_parade / PARADE, 0.0, 1.0) if ouvert else 0.0)
	m.set_shader_parameter(&"avant", _plat(_dir))
	m.set_shader_parameter(&"coups", _coups)

func shield_filter(hit: Hit) -> bool:
	if active != &"arcane" or _age < 0.05 or hit.kind == &"fall": return false
	var fx := FX.courant
	var c := corps.global_position + Vector3.UP * 1.02
	var d := (hit.point - c)
	d = d.normalized() if d.length() > 0.1 else -hit.direction
	if fx:
		_coups[_coup_i] = Vector4(d.x, d.y, d.z, fx.clock)
		_coup_i = (_coup_i + 1) % 6
	var p := c + d * 1.2
	if _parade > 0.0:
		_parade = maxf(_parade, 0.06)
		Sound.at(&"arcane_parade", p)
		if hit.source and _vivant(hit.source) and hit.source != corps:
			var s: Node3D = hit.source
			var vers := _milieu(s) - p
			_toucher(s, hit.amount * 1.1, hit.kind, vers, _milieu(s) - vers.normalized() * 0.3, maxf(hit.force, 7.0), true)
			if fx:
				for i in 3: fx.arc(p, _milieu(s), Color(1.0, 0.86, 0.6, 0.8), 0.010, 0.14, 0.03)
				fx.impact(&"metal", _milieu(s) - vers.normalized() * 0.3, -vers, 0.7)
		if fx:
			fx.eclair(p, 0.2, 1.5, 0.12, Color(1.0, 0.86, 0.62, 0.9))
			fx.onde(p, 0.2, 2.4, 0.25, 0.9, 0.15)
			fx.shake.emit(0.25, p)
			fx.slowmo.emit(0.3, 0.12)
		return true
	energy -= hit.amount * 0.65 * _cout()
	Sound.at(&"arcane_impact", p, clampf(hit.amount * 0.2 - 6.0, -6.0, 2.0))
	if fx:
		fx.etincelles(p, d, 5, 4.0, 0.3, Color(0.5, 0.8, 0.9, 0.0), 0.8, Vector3.ZERO, 0.004)
		fx.lumiere(p, Color(0.5, 0.85, 0.95), 1.2, 4.0, 0.15)
		fx.shake.emit(0.10, p)
	corps.velocity += hit.direction * minf(hit.force * 0.15, 2.0)
	if energy <= 0.0:
		energy = 0.0
		cooldowns[&"arcane"] = 5.0
		Sound.at(&"arcane_fermeture", p)
		if fx:
			fx.gravats(c, Vector3.UP * 0.3, 40, 4.5, 0.09, Color(0.35, 0.62, 0.70), &"verre", 0.0, 1.4)
			fx.onde(c, 1.0, 4.0, 0.3, 0.8, 0.1)
		_finir()
	return true

# --- Éveil ------------------------------------------------------------------------------------------------------------

func _eveiller() -> void:
	cooldowns[&"eveil"] = RECHARGE[&"eveil"]
	eveil_restant = EVEIL_DUREE
	_facteurs.clear()
	for f in [[&"damage_factor", 1.6], [&"speed_factor", 1.3]]:
		var v = corps.get(f[0])
		if v != null:
			_facteurs[f[0]] = [float(v), float(v) * f[1], f[1]]
			corps.set(f[0], float(v) * f[1])
	avatar.play(&"awaken", 1.0, 0.1)
	Sound.at(&"eveil", _centre())
	_boucle_eveil = Sound.loop(&"eveil_boucle", self, -8.0)
	_age = 0.0
	power_started.emit(&"eveil")
	var fx := FX.courant
	if not fx: return
	var c := _centre()
	fx.onde(c, 0.4, 9.0, 0.45, 1.2, 0.25)
	fx.eclair(c, 0.6, 3.4, 0.22, Color(1.0, 0.76, 0.40, 0.75))
	fx.shake.emit(0.45, c)
	fx.slowmo.emit(0.3, 0.25)
	fx.couronne(Vector3(c.x, fx.hauteur_sol(c, 4.0), c.z), 0.6, 9.0, 16, 0.9, Color(0.5, 0.46, 0.4, 0.45), 1.8)
	for i in 8:
		var a := i * TAU / 8.0
		fx.arc(c, c + Vector3(cos(a) * 2.4, -1.1, sin(a) * 2.4), Color(1.0, 0.80, 0.45, 0.8), 0.009, 0.22, 0.12)

func _eveil(dt: float) -> void:
	eveil_restant -= dt
	if eveil_restant <= 0.0:
		eveil_restant = 0.0
		for k in _facteurs:
			var f: Array = _facteurs[k]
			var v := float(corps.get(k))
			# si la progression a changé la valeur entre-temps, on retire seulement notre multiplicateur
			corps.set(k, f[0] if is_equal_approx(v, f[1]) else v / f[2])
		_facteurs.clear()
		if _boucle_eveil: _boucle_eveil.queue_free()
		_boucle_eveil = null
		Sound.at(&"eveil_fin", _centre())
		power_ended.emit(&"eveil")
		return
	var fx := FX.courant
	var c := _centre()
	var u := minf(1.0, eveil_restant / 1.5)
	if active != &"solaire":
		_lampe.visible = true
		_lampe.light_color = OR
		_lampe.global_position = c + _plat(_dir) * 0.35 + Vector3.UP * 0.3
		_lampe.light_energy = u * (0.85 + 0.35 * sin(eveil_restant * 37.0) * sin(eveil_restant * 23.0))
	_arc_t -= dt
	if not fx or _arc_t > 0.0: return
	_arc_t = 0.055
	var noms := [&"hand_l", &"hand_r", &"head", &"chest", &"hips", &"foot_l", &"foot_r"]
	for i in 2:
		var a := avatar.anchor(noms[_g.randi() % 7])
		var b := avatar.anchor(noms[_g.randi() % 7])
		if a.distance_to(b) < 0.15: continue
		var ecart := Vector3(_g.randfn(), _g.randfn(), _g.randfn()) * 0.10
		fx.arc(a + ecart, b - ecart, Color(1.0, 0.80, 0.46, 0.75 * u), 0.0045, 0.10, 0.16, _g.randf_range(-0.35, 0.35))
	if _g.randf() < 0.16:
		var s := c + Vector3(_g.randfn(), 0, _g.randfn()) * 0.8
		s.y = fx.hauteur_sol(c, 3.0)
		if c.y - s.y < 2.5: fx.arc(avatar.anchor(&"foot_l"), s, Color(1.0, 0.80, 0.46, 0.8 * u), 0.005, 0.09, 0.2)
	for i in fx._nb(3):
		# poussière dorée aspirée vers le corps
		var d := Vector3(_g.randfn(), _g.randfn(), _g.randfn()).normalized()
		var r := _g.randf_range(0.9, 1.8)
		var vie := _g.randf_range(0.45, 0.8)
		fx.lots[&"etincelles"].naitre(c + d * r, -d * r * 0.85 / vie + corps.velocity, fx.clock, vie, 0.0, 0.0045, 0.035, 0.0, Color(1.0, 0.66, 0.24, 0.0), Color(-99, 0, 0.12, _g.randf()))
	if _g.randf() < 0.3: fx.air_chaud(c, 1.6, 2.2, 0.35, 0.35, corps.velocity)

func chauffer(on: bool) -> void:
	if _lampe and active == &"": _lampe.visible = on

func _exit_tree() -> void:
	if FX.courant and active == &"solaire": FX.courant.couper_rayons()
