class_name VillainPowers extends Node3D
## Attaques des boss. Chacune prévient (signal warn + zone visible au sol), laisse le temps d'esquiver, puis frappe
## une seule fois par victime et par onde. L'IA appelle cast() et attend la durée rendue ; annuler() coupe tout.
signal warn(attack: StringName, point: Vector3, radius: float, delay: float)

const Drone := preload("res://fx/drone.gd")
const Mur := preload("res://fx/mur_glace.gd")
const ATTAQUES := {&"braise": [&"jet", &"boules", &"nova", &"pluie"], &"givre": [&"souffle", &"pics", &"mur", &"blizzard"], &"aiguilleur": [&"metal", &"drones", &"impulsion", &"seisme"]}
const FROID := Color(0.86, 0.93, 1.0)

var corps: CharacterBody3D
var avatar: Avatar
var genre: StringName
var puissance := 1.0              # réglée par la mission (difficulté)
var drones: Array = []
var _murs: Array = []
var _actes: Array[Dictionary] = []
var _boucle: AudioStreamPlayer3D
var _g := RandomNumberGenerator.new()
var _exclus: Array[RID] = []

func setup(body: CharacterBody3D, a: Avatar, kind: StringName) -> void:
	corps = body
	avatar = a
	genre = kind
	_exclus = [body.get_rid()]
	if kind == &"aiguilleur" and drones.is_empty():
		for i in 4:
			var d := Drone.new()
			d.batir(self, i)
			add_child(d)
			drones.append(d)
	if kind == &"givre" and _murs.is_empty():
		for i in 2:
			var m := Mur.new()
			add_child(m)
			_murs.append(m)

func cast(attack: StringName, target: Vector3) -> float:
	if not corps or attack not in ATTAQUES.get(genre, []): return 0.0
	return call("_debut_" + attack, target)

func annuler() -> void:
	_actes.clear()
	_taire()
	for d in drones:
		if d.actif: d._reste = minf(d._reste, 0.0)
	if FX.courant and genre == &"aiguilleur":
		for b in FX.courant.ferrailles:
			if b.tenue and b.get_meta(&"boss", null) == self: b.grab(false)

func _exit_tree() -> void: annuler()

func _physics_process(dt: float) -> void:
	for i in range(_actes.size() - 1, -1, -1):
		if i >= _actes.size(): continue
		var a := _actes[i]
		a.t += dt
		if call(a.f, a, dt): _actes.erase(a)

# --- Outils -----------------------------------------------------------------------------------------------------------

func _acte(f: StringName, d: Dictionary) -> Dictionary:
	d.f = f
	d.t = 0.0
	if not d.has("vus"): d.vus = []
	_actes.append(d)
	return d

func _main() -> Vector3: return (avatar.anchor(&"hand_l") + avatar.anchor(&"hand_r")) * 0.5
func _sol(p: Vector3) -> Vector3:
	var fx := FX.courant
	if not fx: return p
	var h := fx.hauteur_sol(p + Vector3.UP * 0.6, 20.0)
	return Vector3(p.x, h if p.y - h < 19.0 else p.y, p.z)

func _sonner(id: StringName) -> void:
	_taire()
	_boucle = Sound.loop(id, self)
func _taire() -> void:
	if _boucle: _boucle.queue_free()
	_boucle = null

## Victimes possibles : le joueur (couche 3) et les objets cassables ; jamais les autres vilains.
func _victimes() -> Array:
	var l := []
	for n in get_tree().get_nodes_in_group(&"combatants"):
		if n != corps and n is CollisionObject3D and n.collision_layer & (1 << 2): l.append(n)
	return l
func _milieu(n: Node3D) -> Vector3: return n.global_position + Vector3.UP
func _frapper(n: Node, degats: float, type: StringName, dir: Vector3, ou: Vector3, force: float, lourd := false) -> void:
	if is_instance_valid(n) and n.has_method(&"take_hit"): n.take_hit(Hit.make(degats * puissance, type, dir, ou, force, corps, lourd))
func _zone(p: Vector3, r: float, haut: float, degats: float, type: StringName, force: float, vus: Array, lourd := false) -> void:
	var cibles := _victimes()
	if FX.courant: cibles.append_array(FX.courant.corps_proches(p, r, (1 << 1) | (1 << 5), _exclus, 12))
	for n in cibles:
		if n in vus or not n.has_method(&"take_hit"): continue
		var d := _milieu(n) - p
		if Vector2(d.x, d.z).length() > r + 0.35 or n.global_position.y > p.y + haut or d.y < -3.0: continue
		vus.append(n)
		_frapper(n, degats, type, Vector3(d.x, 0.0, d.z).normalized() + Vector3.UP * 0.35, _milieu(n) - d.normalized() * 0.3, force, lourd)
func _libre(a: Vector3, b: Vector3) -> bool:
	return FX.courant == null or FX.courant.toucher(a, b, 1, _exclus).is_empty()

# --- Braise -----------------------------------------------------------------------------------------------------------

func _alerte_chaude(id: StringName, p: Vector3, r: float, delai: float) -> void:
	warn.emit(id, p, r, delai)
	var fx := FX.courant
	if not fx: return
	# le bitume se fend et rougit : la zone se lit de jour comme de nuit
	fx.trace(FX.Trace.FISSURES, p, Vector3.UP, r * 2.0, delai + 7.0, -delai, delai * 0.7)
	fx.trace(FX.Trace.BRULURE, p + Vector3.UP * 0.004, Vector3.UP, r * 2.1, delai + 7.0, -delai * 1.4, delai * 0.5, 0.75)
	fx.air_chaud(p + Vector3.UP * r * 0.35, r * 1.4, r * 1.8, delai, 0.8)
	fx.braises(p + Vector3.UP * 0.1, r * 0.8, int(4 + r * 2), 1.6, delai)

func _debut_jet(cible: Vector3) -> float:
	var d := cible - _main()
	_alerte_chaude(&"jet", _sol(corps.global_position + Vector3(d.x, 0, d.z).normalized() * 5.0), 2.6, 0.6)
	avatar.play(&"cast_beam_loop", 1.0, 0.15)
	Sound.at(&"alerte_attaque", _main())
	_acte(&"_jet", {"dir": d.normalized(), "cible": cible, "pas": 0.0, "coup": 0.0})
	return 2.5

func _jet(a: Dictionary, dt: float) -> bool:
	return _souffler_cone(a, dt, 0.6, 1.6, &"fire", 5.0, 11.0)

func _souffler_cone(a: Dictionary, dt: float, delai: float, duree: float, type: StringName, degats: float, portee: float) -> bool:
	var fx := FX.courant
	var o := _main()
	var feu := type == &"fire"
	a.pas -= dt
	if a.t < delai:
		if fx and a.pas <= 0.0:
			a.pas = 0.05
			var q := o + Vector3(_g.randfn(), _g.randfn(), _g.randfn()) * 0.35
			if feu:
				fx.eclair(o, 0.2, 0.5, 0.09, Color(1.0, 0.5, 0.18, 0.7 * a.t / delai))
				fx.naitre(&"etincelles", q, (o - q) * 5.0, 0.2, 0.0, 0.006, 0.03, 0.0, Color(1, 1, 1, 1), -99.0)
			else: fx.volute(q, (o - q) * 3.0, 0.3, 0.1, 0.3, Color(0.86, 0.93, 1.0, 0.3), 0.5)
		return false
	if a.t > delai + duree:
		avatar.stop_action(0.2)
		_taire()
		return true
	if not a.has("parti"):
		a.parti = true
		_sonner(&"feu_jet_boucle" if feu else &"glace_souffle_boucle")
	# la visée suit lentement : on s'en sort en courant de côté
	for n in _victimes(): a.cible = _milieu(n)
	var vers: Vector3 = (a.cible - o).normalized()
	var ang: float = a.dir.angle_to(vers)
	if ang > 0.001: a.dir = a.dir.slerp(vers, minf(1.0, 0.75 * dt / ang)).normalized()
	var dir: Vector3 = a.dir
	if fx and a.pas <= 0.0:
		a.pas = 0.032 if fx.qualite() > 0 else 0.055
		var v := (dir + Vector3(_g.randfn(), _g.randfn(), _g.randfn()) * 0.055) * _g.randf_range(14.0, 19.0)
		if feu:
			fx.naitre(&"boule", o + dir * 0.35, v, _g.randf_range(0.55, 0.85), 1.1, 0.45, _g.randf_range(2.4, 3.6), -2.4, Color(0.08, 0.07, 0.065, 0.7), _g.randf() * TAU, _g.randf_range(-1, 1), -99.0, 1.35)
			fx.eclair(o + dir * 0.2, 0.3, 0.9, 0.06, Color(1.0, 0.62, 0.28, 0.6))
			if _g.randf() < 0.5: fx.etincelles(o + dir, dir, 2, 15.0, 0.7, Color(1, 0.9, 0.8, 1), 0.25, Vector3.ZERO, 0.007, 0.3)
			if _g.randf() < 0.25: fx.volute(o + dir * 8.0 + Vector3.UP * 0.8, dir * 3.0 + Vector3.UP * 2.0, 1.2, 3.6, 2.4, Color(0.07, 0.065, 0.06, 0.45), 1.2, -0.5)
			fx.lumiere(o + dir * 3.0, Color(1.0, 0.52, 0.20), 4.0 + _g.randf(), 11.0, 0.14)
			if _g.randf() < 0.3: fx.air_chaud(o + dir * _g.randf_range(2, 8) + Vector3.UP, 1.5, 3.0, 0.5, 0.9, Vector3.UP * 2.0)
		else:
			fx.volute(o + dir * 0.3, v * 0.9, 0.25, _g.randf_range(1.8, 2.8), 0.85, Color(0.84, 0.92, 1.0, 0.34), 1.2, 0.8)
			fx.gravats(o + dir * 0.4, dir, 3, 16.0, 0.022, Color(0.66, 0.84, 0.95), &"verre", 0.0, 0.10)
			fx.etincelles(o + dir * 0.4, dir, 3, 14.0, 0.6, Color(0.6, 0.78, 0.95, 0.0), 0.15, Vector3.ZERO, 0.004, 0.1)
		var h := fx.toucher(o, o + dir * portee, 1, _exclus)
		if h and _g.randf() < 0.22:
			if feu: fx.trace(FX.Trace.BRULURE, h.position, h.normal, _g.randf_range(1.4, 2.4), 25.0, 1.8)
			else: fx.trace(FX.Trace.GIVRE, h.position, h.normal, _g.randf_range(1.8, 3.0), 14.0, 0.0, 0.8, 0.8)
			if feu and _g.randf() < 0.3: fx.foyer(h.position, 0.35, 2.5)
	a.coup -= dt
	if a.coup <= 0.0:
		a.coup = 0.2
		for n in _victimes():
			var d := _milieu(n) - o
			if d.length() < portee and d.angle_to(dir) < 0.20 + 0.5 / maxf(d.length(), 0.8) and _libre(o, _milieu(n)): _frapper(n, degats, type, dir, _milieu(n) - dir * 0.3, 1.6)
	return false

func _debut_boules(cible: Vector3) -> float:
	avatar.play(&"cast_throw", 1.0, 0.1)
	for i in 3:
		var p := _sol(cible + (Vector3.ZERO if i == 0 else Vector3(_g.randf_range(-3.5, 3.5), 0, _g.randf_range(-3.5, 3.5))))
		_acte(&"_boule", {"but": p, "retard": 0.35 + i * 0.38, "vol": 0.95, "pas": 0.0})
	return 2.2

func _boule(a: Dictionary, dt: float) -> bool:
	if a.t < a.retard: return false
	var fx := FX.courant
	if not a.has("p0"):
		a.p0 = _main() + Vector3.UP * 0.3
		_alerte_chaude(&"boules", a.but, 2.6, a.vol)
		Sound.at(&"feu_boule", a.p0)
	var u: float = (a.t - a.retard) / a.vol
	var p: Vector3 = a.p0.lerp(a.but, u) + Vector3.UP * 4.0 * u * (1.0 - u) * clampf(a.p0.distance_to(a.but) * 0.22, 1.2, 4.0)
	if u >= 1.0:
		if fx: fx.explosion(a.but + Vector3.UP * 0.3, 1.7, 0.75)
		_zone(a.but, 2.6, 2.4, 17.0, &"fire", 9.0, a.vus)
		return true
	_boule_visuel(fx, a, p, dt, 1.0)
	return false

func _boule_visuel(fx: FX, a: Dictionary, p: Vector3, dt: float, s: float) -> void:
	if not fx: return
	a.pas -= dt
	var v: Vector3 = (p - a.get("prec", p)) / maxf(dt, 0.001)
	a.prec = p
	if a.pas > 0.0: return
	a.pas = 0.028
	# un noyau de matière en fusion qui perd des flammes, pas une boule lisse
	fx.naitre(&"boule", p, v * 0.45, 0.42, 1.5, 0.65 * s, 1.5 * s, -1.5, Color(0.08, 0.07, 0.065, 0.8), _g.randf() * TAU, 1.0, -99.0, 1.5)
	fx.eclair(p, 0.55 * s, 0.75 * s, 0.05, Color(1.0, 0.62, 0.28, 0.7), v)
	fx.etincelles(p, -v.normalized(), 2, 4.0, 0.8, Color(1, 0.9, 0.8, 1), 0.7, v * 0.4, 0.007)
	fx.lumiere(p, Color(1.0, 0.5, 0.2), 2.6 * s, 9.0, 0.1)
	if _g.randf() < 0.35: fx.volute(p, v * 0.15 + Vector3.UP, 0.4 * s, 1.7 * s, 1.5, Color(0.07, 0.065, 0.06, 0.4), 1.2, -0.3)

func _debut_nova(_cible: Vector3) -> float:
	var p := _sol(corps.global_position)
	_alerte_chaude(&"nova", p, 7.0, 0.95)
	avatar.play(&"awaken", 1.2, 0.1)
	Sound.at(&"alerte_attaque", p)
	_acte(&"_nova", {"p": p, "r": 0.8, "pas": 0.0})
	return 1.9

func _nova(a: Dictionary, dt: float) -> bool:
	var fx := FX.courant
	var c: Vector3 = a.p + Vector3.UP * 1.1
	a.pas -= dt
	if a.t < 0.95:
		if fx and a.pas <= 0.0:
			a.pas = 0.05
			for i in 3:
				var d := Vector3(_g.randfn(), absf(_g.randfn()) * 0.6, _g.randfn()).normalized() * _g.randf_range(1.5, 3.5)
				fx.naitre(&"etincelles", c + d, -d * 2.6, 0.36, 0.0, 0.008, 0.05, 0.0, Color(1, 1, 1, 1), -99.0)
			fx.naitre(&"boule", c + Vector3(_g.randfn(), _g.randfn(), _g.randfn()) * 0.3, Vector3.UP, 0.4, 1.0, 0.8, 0.5 + a.t, -2.0, Color(0.08, 0.07, 0.065, 0.6), _g.randf() * TAU, 2.0, -99.0, 1.2)
			fx.lumiere(c, Color(1.0, 0.5, 0.2), 1.0 + 3.5 * a.t, 9.0, 0.12)
		return false
	if not a.has("parti"):
		a.parti = true
		Sound.at(&"feu_nova", c)
		if fx:
			fx.onde(c, 0.6, 10.0, 0.4, 1.4, 0.2)
			fx.eclair(c, 2.0, 7.0, 0.12, Color(1.0, 0.78, 0.45, 1.2))
			fx.lumiere(c + Vector3.UP, Color(1.0, 0.52, 0.2), 8.0, 20.0, 0.7)
			fx.trace(FX.Trace.BRULURE, a.p, Vector3.UP, 9.0, 40.0, 2.5)
			fx.shake.emit(0.6, c)
			for i in fx._nb(24):
				var ang := i * TAU / 24.0 + _g.randf() * 0.2
				var d := Vector3(cos(ang), 0.05 + _g.randf() * 0.18, sin(ang))
				fx.naitre(&"boule", a.p + Vector3.UP * 0.7 + d * 0.7, d * _g.randf_range(17, 22), _g.randf_range(0.6, 0.85), 2.4, 1.2, _g.randf_range(2.8, 4.0), -1.6, Color(0.08, 0.07, 0.065, 0.85), _g.randf() * TAU, 0.0, -0.7, 1.5, _g.randf() * 0.04)
			fx.couronne(a.p, 1.0, 16.0, 14, 1.4, Color(0.12, 0.11, 0.10, 0.55), 2.4, 0.15)
			fx.etincelles(c, Vector3.UP * 0.2, 50, 14.0, 1.0, Color(1, 1, 1, 1), 1.0, Vector3.ZERO, 0.010)
	a.r += 20.0 * dt
	_zone(a.p, minf(a.r, 7.0), 2.6, 24.0, &"fire", 13.0, a.vus, true)
	return a.r > 7.0

func _debut_pluie(cible: Vector3) -> float:
	avatar.play(&"cast_push", 0.8, 0.1)
	Sound.at(&"feu_pluie", _main())
	for i in 7:
		var p := _sol(cible + (Vector3.ZERO if i == 1 else Vector3(_g.randf_range(-7, 7), 0, _g.randf_range(-7, 7))))
		_acte(&"_meteore", {"but": p, "retard": 0.3 + i * 0.32, "vol": 1.1, "pas": 0.0, "der": Vector3(_g.randf_range(-9, 9), 34, _g.randf_range(-9, 9))})
	return 3.4

func _meteore(a: Dictionary, dt: float) -> bool:
	if a.t < a.retard: return false
	var fx := FX.courant
	if not a.has("avis"):
		a.avis = true
		_alerte_chaude(&"pluie", a.but, 2.4, a.vol)
	var u: float = (a.t - a.retard) / a.vol
	if u >= 1.0:
		if fx:
			fx.explosion(a.but + Vector3.UP * 0.3, 1.8, 0.8)
			fx.debris(a.but + Vector3.UP * 0.3, Vector3.UP, 2, &"beton")
		_zone(a.but, 2.4, 2.4, 16.0, &"fire", 9.0, a.vus, true)
		return true
	_boule_visuel(fx, a, a.but + a.der * (1.0 - u), dt, 1.3)
	return false

# --- Givre ------------------------------------------------------------------------------------------------------------

func _alerte_froide(id: StringName, p: Vector3, r: float, delai: float, duree := 6.0) -> void:
	warn.emit(id, p, r, delai)
	var fx := FX.courant
	if not fx: return
	fx.trace(FX.Trace.GIVRE, p, Vector3.UP, r * 2.15, delai + duree, 0.0, delai, 1.0)
	if r > 3.0: fx.trace(FX.Trace.GIVRE, p + Vector3.UP * 0.004, Vector3.UP, r * 1.5, delai + duree, 0.0, delai * 0.8, 0.9)
	for i in fx._nb(int(3 + r)): fx.volute(p + Vector3(_g.randf_range(-r, r), 0.2, _g.randf_range(-r, r)) * 0.7, Vector3(_g.randfn(), 0.1, _g.randfn()) * 0.4, 0.5, 1.8, delai + 0.9, Color(0.86, 0.93, 1.0, 0.16), 0.8, 0.06, -0.2)

func _debut_souffle(cible: Vector3) -> float:
	var d := cible - _main()
	_alerte_froide(&"souffle", _sol(corps.global_position + Vector3(d.x, 0, d.z).normalized() * 4.5), 2.4, 0.6)
	avatar.play(&"cast_beam_loop", 1.0, 0.15)
	Sound.at(&"alerte_attaque", _main())
	_acte(&"_souffle", {"dir": d.normalized(), "cible": cible, "pas": 0.0, "coup": 0.0})
	return 2.4
func _souffle(a: Dictionary, dt: float) -> bool: return _souffler_cone(a, dt, 0.6, 1.5, &"ice", 4.0, 10.0)

func _debut_pics(cible: Vector3) -> float:
	var o := _sol(corps.global_position)
	var d := cible - o
	d.y = 0.0
	var l := clampf(d.length() + 3.0, 6.0, 18.0)
	d = d.normalized()
	avatar.play(&"ground_slam", 1.0, 0.1)
	Sound.at(&"alerte_attaque", o)
	var n := int(l / 1.5)
	var vus := []
	for i in n:
		var p := _sol(o + d * (2.0 + i * 1.5) + d.cross(Vector3.UP) * _g.randf_range(-0.35, 0.35))
		_acte(&"_pic", {"p": p, "delai": 0.55 + i * 0.055, "vus": vus, "d": d, "g": 0.75 + 0.6 * float(i) / n, "avis": i * 0.03})
	warn.emit(&"pics", o + d * (l * 0.5 + 1.0), l * 0.5, 0.55)
	return 1.5 + n * 0.055

func _pic(a: Dictionary, _dt: float) -> bool:
	var fx := FX.courant
	if not a.has("fait") and a.t >= a.avis:
		a.fait = true
		if fx: fx.trace(FX.Trace.GIVRE, a.p, Vector3.UP, 2.9, 6.0, 0.0, 0.5, 1.0)
	if a.t < a.delai: return false
	if fx:
		var g: float = a.g
		for i in 8:
			var e := Vector3(_g.randfn(), 0, _g.randfn()) * (0.10 if i == 0 else 0.42)
			var h := (1.0 if i == 0 else _g.randf_range(0.22, 0.75)) * 2.4 * g
			fx.cristal(a.p + e - Vector3.UP * 0.1, (Vector3.UP + e * 1.1 + a.d * 0.35).normalized() * h, h * 0.075 + 0.05, 3.4 + _g.randf(), _g.randf() * 0.05)
		fx.gravats(a.p + Vector3.UP * 0.2, Vector3.UP, 9, 5.5, 0.05, Color(0.62, 0.80, 0.90), &"verre")
		for i in 2: fx.volute(a.p + Vector3.UP * 0.4, Vector3(_g.randfn(), 1.4, _g.randfn()), 0.5, 1.9, 1.3, Color(0.86, 0.93, 1.0, 0.30), 2.0, 0.4, -0.4)
		fx.shake.emit(0.10, a.p)
	Sound.at(&"glace_pic", a.p, -3.0, _g.randf_range(0.9, 1.15))
	_zone(a.p, 1.15, 2.2, 20.0, &"ice", 10.0, a.vus, true)
	return true

func _debut_mur(cible: Vector3) -> float:
	var d := cible - corps.global_position
	d.y = 0.0
	var p := _sol(corps.global_position + d.normalized() * minf(d.length() * 0.45, 4.5))
	_alerte_froide(&"mur", p, 1.8, 0.45, 10.0)
	avatar.play(&"cast_push", 0.9, 0.1)
	Sound.at(&"alerte_attaque", p)
	_acte(&"_mur", {"p": p, "d": d.normalized()})
	return 1.1
func _mur(a: Dictionary, _dt: float) -> bool:
	if a.t < 0.45: return false
	var m: Node = _murs[0] if _murs[0].libre() or not _murs[1].libre() else _murs[1]
	m.dresser(a.p, a.d)
	_zone(a.p, 1.4, 2.4, 8.0, &"ice", 8.0, a.vus)
	return true

func _debut_blizzard(cible: Vector3) -> float:
	var p := _sol(cible)
	_alerte_froide(&"blizzard", p, 7.5, 1.0, 7.0)
	avatar.play(&"cast_pull_loop", 1.0, 0.15)
	_sonner(&"glace_blizzard_boucle")
	_acte(&"_blizzard", {"p": p, "pas": 0.0, "coup": 1.0})
	return 2.0
func _blizzard(a: Dictionary, dt: float) -> bool:
	var fx := FX.courant
	if a.t > 1.9 and not a.has("fini"):
		a.fini = true
		avatar.stop_action(0.3)
	if a.t < 0.7: return false
	if a.t > 6.0:
		_taire()
		return true
	a.pas -= dt
	if fx and a.pas <= 0.0:
		a.pas = 0.03
		var an := _g.randf() * TAU
		var r := 6.5 * sqrt(_g.randf())
		var d := Vector3(cos(an), 0, sin(an))
		var tour := d.cross(Vector3.UP)
		fx.volute(a.p + d * r + Vector3.UP * _g.randf_range(0.4, 2.8), tour * 12.0 - d * 7.0, 0.7, 2.6, 0.75, Color(0.80, 0.87, 0.95, 0.12), 0.2, 0.1)
		# neige chassée au ras du sol
		fx.volute(a.p + d.rotated(Vector3.UP, 2.0) * r + Vector3.UP * 0.25, tour.rotated(Vector3.UP, 2.0) * 9.0 - d.rotated(Vector3.UP, 2.0) * 4.0, 0.3, 1.5, 0.6, Color(0.88, 0.93, 0.98, 0.30), 0.3, 0.0)
		for i in fx._nb(16):
			var q := Vector3(_g.randf_range(-6, 6), _g.randf_range(0.5, 5.5), _g.randf_range(-6, 6))
			var t2 := Vector3(q.x, 0, q.z).normalized().cross(Vector3.UP)
			fx.naitre(&"etincelles", a.p + q, t2 * 12.0 + Vector3.DOWN * 3.0, 0.7, 0.1, 0.008, 0.026, 0.0, Color(0.85, 0.92, 1.0, 0.0), -99.0, 0.0, 0.5, _g.randf())
		if _g.randf() < 0.3: fx.gravats(a.p + d * r + Vector3.UP * 3.0, tour + Vector3.DOWN * 0.3, 2, 11.0, 0.045, Color(0.62, 0.80, 0.92), &"verre", 0.0, 0.15)
	a.coup -= dt
	if a.coup <= 0.0:
		a.coup = 0.5
		for n in _victimes():
			var e: Vector3 = n.global_position - a.p
			if Vector2(e.x, e.z).length() < 7.5 and e.y < 6.0 and e.y > -2.0:
				_frapper(n, 3.0, &"ice", Vector3(e.x, 0, e.z).normalized(), _milieu(n), 0.0)
				if n is CharacterBody3D: n.velocity *= 0.55
	return false

# --- Aiguilleur -------------------------------------------------------------------------------------------------------

func _alerte_metal(id: StringName, p: Vector3, r: float, delai: float) -> void:
	warn.emit(id, p, r, delai)
	var fx := FX.courant
	if not fx: return
	# la limaille du sol se dresse en couronnes le long des lignes de champ
	for i in fx._nb(int(40 + r * 9)):
		var an := _g.randf() * TAU
		var k := (float(_g.randi() % 4) + 1.0) / 4.0
		var q := p + Vector3(cos(an), 0, sin(an)) * r * k * _g.randf_range(0.96, 1.04) + Vector3.UP * 0.05
		fx.lots[&"gravats"].naitre(q, Vector3.UP * _g.randf_range(0.02, 0.35), fx.clock + _g.randf() * delai * 0.4, delai, 0.1, _g.randf_range(0.04, 0.10), 0.0, 0.0, Color(0.03, 0.032, 0.038, 0.0), Color(-99, 0, _g.randf_range(6, 30), _g.randf()))
	for i in int(6 + r):
		var an := i * TAU / int(6 + r)
		fx.arc(p + Vector3(cos(an) * r, 0.16, sin(an) * r), p + Vector3(cos(an + 0.7) * r, 0.16, sin(an + 0.7) * r), Color(0.55, 0.62, 1.0, 0.9), 0.009, delai, 0.05, 0.05)

func _debut_metal(cible: Vector3) -> float:
	avatar.play(&"cast_pull_loop", 1.0, 0.12)
	Sound.at(&"metal_soulevement", _main())
	var fx := FX.courant
	if not fx: return 1.0
	var lot := []
	for i in 4:
		var a := i * TAU / 4.0 + 0.5
		var s := _sol(corps.global_position + Vector3(cos(a), 0, sin(a)) * 3.0)
		var b := fx.ferraille(s + Vector3.UP * 0.12)
		if not b: break
		b.grab(true)
		b.set_meta(&"boss", self)
		b.ecarter(corps)
		for autre in lot: b.ecarter(autre)
		lot.append(b)
		fx.trace(FX.Trace.ECLAT, s, Vector3.UP, 1.5, 40.0)
		fx.couronne(s, 0.2, 2.6, 6, 0.5, Color(0.5, 0.47, 0.43, 0.5), 1.3)
		_acte(&"_piece", {"b": b, "i": i, "tir": 0.95 + i * 0.28, "but": cible, "vus": [], "p0": s})
	_alerte_metal(&"metal", _sol(cible), 2.4, 0.95)
	return 2.4

func _piece(a: Dictionary, dt: float) -> bool:
	var b: RigidBody3D = a.b
	if not is_instance_valid(b) or not b.visible: return true
	var fx := FX.courant
	if a.t < a.tir:
		var o: Vector3 = corps.global_position + Vector3.UP * 2.6 + Vector3(cos(a.i * 1.57 + a.t * 1.5), 0.2 * sin(a.t * 3.0 + a.i), sin(a.i * 1.57 + a.t * 1.5)) * 2.3
		if a.t < 0.3: o = a.p0 + Vector3(_g.randfn(), absf(_g.randfn()) + 1.0, _g.randfn()) * 0.06
		b.linear_velocity += ((o - b.global_position) * 40.0 - b.linear_velocity * 8.5).limit_length(130.0) * dt
		b.angular_velocity = b.angular_velocity.lerp(Vector3(1.2, 0.6 + a.i * 0.3, 0.9), dt * 2.0)
		if fx and _g.randf() < 4.0 * dt: fx.arc(_main(), b.global_position, Color(0.55, 0.62, 1.0, 0.35), 0.004, 0.1, 0.08)
		return false
	if not a.has("parti"):
		a.parti = true
		b.grab(false)
		for n in _victimes(): a.but = _milieu(n)
		if a.i > 0: _alerte_metal(&"metal", _sol(a.but), 1.8, 0.35)
		var d: Vector3 = a.but - b.global_position
		var tv := d.length() / 34.0
		b.linear_velocity = d.normalized() * 34.0 + Vector3.UP * 4.9 * tv
		b.angular_velocity = Vector3(_g.randfn(), _g.randfn(), _g.randfn()) * 6.0
		a.v = b.linear_velocity
		Sound.at(&"metal_lancer", b.global_position)
		if a.i == 3: avatar.play(&"cast_throw", 1.1, 0.06)
	for n in _victimes():
		if n in a.vus: continue
		if _milieu(n).distance_to(b.global_position) < 1.25 + b.linear_velocity.length() * dt * 0.5:
			a.vus.append(n)
			_frapper(n, 17.0, &"metal", a.v.normalized() + Vector3.UP * 0.2, b.global_position, 9.0, true)
			if fx: fx.impact(&"metal", b.global_position, -a.v.normalized(), 1.0)
			b.linear_velocity *= 0.35
	if (b.linear_velocity - a.v).length() > 10.0 and not a.has("choc"):
		a.choc = true
		if fx:
			var n: Vector3 = (b.linear_velocity - a.v).normalized()
			fx.impact(&"concrete", b.global_position, n, 0.9)
			fx.impact(&"metal", b.global_position, n, 0.9)
		Sound.at(&"metal_choc", b.global_position)
	a.v = b.linear_velocity
	if a.t > a.tir + 1.6 or a.has("choc"):
		return true
	return false

func _debut_drones(cible: Vector3) -> float:
	avatar.play(&"cast_push", 0.8, 0.12)
	Sound.at(&"drone_alerte", corps.global_position)
	warn.emit(&"drones", _sol(cible), 3.0, 1.2)
	var i := 0
	for d in drones:
		if d.actif: continue
		d.lancer(corps.global_position + Vector3(cos(i * 1.7) * 2.5, 7.0 + i, sin(i * 1.7) * 2.5), 18.0)
		i += 1
	return 1.4

func _debut_impulsion(_cible: Vector3) -> float:
	var p := _sol(corps.global_position)
	_alerte_metal(&"impulsion", p, 9.0, 0.95)
	avatar.play(&"cast_pull_loop", 1.2, 0.1)
	Sound.at(&"impulsion_charge", p)
	_acte(&"_impulsion", {"p": p, "r": 0.8, "pas": 0.0})
	return 1.9
func _impulsion(a: Dictionary, dt: float) -> bool:
	var fx := FX.courant
	var c: Vector3 = a.p + Vector3.UP * 1.2
	a.pas -= dt
	if a.t < 0.95:
		if fx and a.pas <= 0.0:
			a.pas = 0.05
			for i in 2:
				var d := Vector3(_g.randfn(), absf(_g.randfn()), _g.randfn()).normalized() * _g.randf_range(1.0, 2.6)
				fx.arc(c + d, c, Color(0.58, 0.66, 1.0, 0.6), 0.006, 0.09, 0.14)
			fx.lumiere(c, Color(0.55, 0.62, 1.0), 0.8 + 2.0 * a.t, 8.0, 0.1)
		return false
	if not a.has("parti"):
		a.parti = true
		avatar.play(&"cast_push", 1.3, 0.05)
		Sound.at(&"impulsion", c)
		if fx:
			fx.onde(c, 0.5, 11.0, 0.36, 1.6, 0.12)
			fx.eclair(c, 1.0, 4.5, 0.10, Color(0.75, 0.82, 1.0, 0.9))
			fx.lumiere(c, Color(0.6, 0.68, 1.0), 6.0, 16.0, 0.4)
			fx.shake.emit(0.5, c)
			for i in fx._nb(18):
				var an := i * TAU / 18.0
				var d := Vector3(cos(an), 0, sin(an))
				fx.arc(a.p + d * 0.6 + Vector3.UP * _g.randf_range(0.3, 1.5), a.p + d * _g.randf_range(6, 9) + Vector3.UP * 0.06, Color(0.6, 0.68, 1.0, 1.2), 0.013, _g.randf_range(0.3, 0.6), 0.07)
			fx.gravats(a.p, Vector3.UP * 0.2, 40, 13.0, 0.03, Color(0.05, 0.05, 0.06), &"gravats", 0.0, 1.0)
			fx.couronne(a.p, 1.0, 17.0, 12, 1.0, Color(0.45, 0.44, 0.43, 0.4), 1.6)
	a.r += 26.0 * dt
	var avant: int = a.vus.size()
	_zone(a.p, minf(a.r, 9.0), 3.0, 14.0, &"shock", 12.0, a.vus)
	for i in range(avant, a.vus.size()):
		# l'impulsion vide une partie de l'énergie du héros
		var p = a.vus[i].get(&"powers")
		if p is Powers: p.energy = maxf(0.0, p.energy - 35.0)
	return a.r > 9.0

func _debut_seisme(_cible: Vector3) -> float:
	var p := _sol(corps.global_position)
	warn.emit(&"seisme", p, 12.0, 1.0)
	avatar.play(&"ground_slam", 0.9, 0.1)
	Sound.at(&"alerte_attaque", p)
	var fx := FX.courant
	if fx:
		fx.trace(FX.Trace.FISSURES, p, Vector3.UP, 6.0, 40.0, 0.0, 0.6, 1.5)
		for i in 12:
			var an := i * TAU / 6.0 + (0.5 if i > 5 else 0.0) + _g.randf_range(-0.2, 0.2)
			var r := 4.2 if i < 6 else 8.6
			fx.trace(FX.Trace.FISSURES, p + Vector3(cos(an) * r, 0.0006 * i, sin(an) * r), Vector3.UP, _g.randf_range(4.6, 6.0), 40.0, 0.0, 0.7 + r * 0.05, 1.4)
		fx.shake.emit(0.15, p)
	_acte(&"_seisme", {"p": p, "r": 1.0, "pas": 0.0})
	return 2.2
func _seisme(a: Dictionary, dt: float) -> bool:
	var fx := FX.courant
	a.pas -= dt
	if a.t < 1.0:
		if fx and a.pas <= 0.0:
			a.pas = 0.07
			var q: Vector3 = a.p + fx._dans_disque(8.0)
			fx.gravats(q, Vector3.UP, 2, 1.8, 0.04, fx.teinte_sol(q) * 0.8)
			fx.volute(q + Vector3.UP * 0.1, Vector3.UP * 0.5, 0.3, 1.2, 1.0, Color(0.5, 0.47, 0.43, 0.25), 1.5, 0.1, -0.1)
			fx.shake.emit(0.05, a.p)
		return false
	if not a.has("parti"):
		a.parti = true
		a.pas = 0.0
		Sound.at(&"seisme", a.p)
		if fx:
			fx.crack(a.p, Vector3.UP, 4.6)
			fx.shake.emit(0.8, a.p)
			# rouleau calé sur le front réel : ce que l'on voit est ce qui frappe
			fx.nappe(a.p, 1.0, 16.5, 1.5, 1.2, Color(0.5, 0.47, 0.43, 1.0), true)
			fx.nappe(a.p, 0.5, 11.0, 1.3, 3.0, Color(0.5, 0.47, 0.43, 0.8))
	var r0: float = a.r
	a.r += 13.0 * dt
	if fx and a.pas <= 0.0:
		# le front soulève des dalles et une couronne de poussière : on saute par-dessus
		a.pas = 0.09
		var nb := fx._nb(int(5 + a.r))
		for i in nb:
			var an := i * TAU / nb + _g.randf() * 0.5
			var d := Vector3(cos(an), 0, sin(an))
			var q: Vector3 = a.p + d * a.r
			fx.volute(q + Vector3.UP * 0.2, d * 7.0 + Vector3.UP * 2.4, 0.9, 3.0, 1.2, Color(0.40, 0.375, 0.345, 0.20), 2.4, 0.5, -0.3)
			fx.gravats(q, Vector3.UP, 2, 4.6, 0.26, fx.teinte_sol(q) * 0.7)
			if i % 2 == 0: fx.gravats(q, Vector3.UP, 4, 5.5, 0.09, fx.teinte_sol(q) * 0.8)
			if i % 4 == 0: fx.trace(FX.Trace.ECLAT, q, Vector3.UP, _g.randf_range(1.4, 2.4), 30.0)
		if fmod(a.r, 4.0) < 1.3: fx.debris(a.p + fx._dans_disque(1.0) + Vector3(cos(a.r * 3.0), 0.1, sin(a.r * 3.0)) * a.r, Vector3.UP, 2, &"beton")
		fx.shake.emit(0.12, a.p)
	for n in _victimes():
		if n in a.vus: continue
		var e: Vector3 = n.global_position - a.p
		var l := Vector2(e.x, e.z).length()
		if l > r0 - 0.4 and l < a.r + 0.5:
			if e.y > 0.7:
				if l < a.r: a.vus.append(n)      # le front est passé dessous
				continue
			a.vus.append(n)
			_frapper(n, 22.0, &"slam", Vector3(e.x, 0, e.z).normalized() * 0.5 + Vector3.UP, _milieu(n) - Vector3.UP * 0.8, 9.0, true)
	return a.r > 12.0
