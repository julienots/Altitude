extends Node3D
## Passants : marche sur le réseau des trottoirs, traversée aux passages quand la voie est libre, arrêts, fuite. Avatars de près, silhouettes au loin.
const Corps := preload("res://city/passant.gd")
const Paquet := preload("res://city/paquet.gd")
const HAUTS: Array[Color] = [Color("d8d4c8"), Color("2c3a52"), Color("7a2e2a"), Color("4a5d4c"), Color("c9a24b"), Color("8d99a6"), Color("1f2124"), Color("b5654a"), Color("e7e3dc"), Color("5a4a66"), Color("2f6b73"), Color("a8a08e")]
enum {MARCHE, ATTEND, POSE, FUIT, TOMBE}
class Pieton extends RefCounted:
	var a := 0; var b := 0; var u := 0.0; var l := 1.0; var pos := Vector3.ZERO; var vu := Vector3.INF; var ici := Vector3.ZERO; var dir := Vector3.FORWARD; var v := 0.0; var allure := 1.35; var etat := MARCHE; var t := 0.0; var dec := 0.0
	var haut: Color; var perso: Color; var corps: Corps; var passage := -1; var peur := Vector3.ZERO; var geste: StringName = &""; var prec := -1; var look := 0; var lance := Vector3.ZERO
var gens: Array[Pieton] = []
var reseau                      # reseau.gd
var trafic: Node3D
var max_avatars := 10
var cible := 60
var rayon := 150.0
var focus := Vector3.ZERO
var actif := true
var _corps: Array[Corps] = []
var _mm: MultiMesh
var _maj := 0.0
var _avatars := false
var _tic := 0

func setup(res, circ: Node3D, sec: Node3D) -> void:
	reseau = res; trafic = circ; var p: Dictionary = Paquet.lire(load("res://city/data/objets.res"))
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.use_colors = true; _mm.use_custom_data = true; _mm.mesh = p.m.silhouette; _mm.instance_count = 110; _mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new(); i.multimesh = _mm; i.material_override = sec.mats.foule; i.layers = 2; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.custom_aabb = AABB(Vector3(-2000, -20, -2000), Vector3(4000, 300, 4000)); i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(i)
	_avatars = ResourceLoader.exists("res://characters/avatar.gd"); var scr: GDScript = load("res://characters/avatar.gd") if _avatars else null
	for k in max_avatars:
		var c := Corps.new(); c.groupe = self; c.position.y = -300.0 - k * 4.0; add_child(c); _corps.append(c)
		if scr:
			c.avatar = scr.create(StringName("civil_%s_%d" % ["h" if k % 2 else "f", (k / 2) % 6 + 1])); c.avatar.visible = false; c.add_child(c.avatar); c.avatar.process_mode = Node.PROCESS_MODE_DISABLED

func _noeud(p: Pieton) -> void:
	var l: PackedInt64Array = reseau.astar.get_point_connections(p.b); var o := []
	for n in l: if n != p.a: o.append(int(n))
	if o.is_empty(): o.append(p.a)
	var n: int = o.pick_random()
	if p.etat == FUIT:
		var best := -INF
		for q in o: var d: float = reseau.nodes[q].distance_squared_to(p.peur) + randf() * 60.0; if d > best: best = d; n = q
	else:     # préférer continuer tout droit, traverser une fois sur deux
		var best := -INF
		for q in o: var d: float = (reseau.nodes[q] - reseau.nodes[p.b]).normalized().dot(p.dir) + randf() * 1.3 - (0.5 if reseau.passage(p.b, q) >= 0 else 0.0); if d > best: best = d; n = q
	p.prec = p.a; p.a = p.b; p.b = n; p.u = 0.0; p.l = maxf(reseau.nodes[p.a].distance_to(reseau.nodes[n]), 0.05); p.passage = reseau.passage(p.a, n)
	if p.passage >= 0: p.etat = ATTEND if p.etat != FUIT else FUIT; p.t = 0.0
	if p.passage >= 0 and p.etat == FUIT: _engager(p)

func _engager(p: Pieton) -> void: trafic.pietons_sur[p.passage] = trafic.pietons_sur.get(p.passage, 0) + 1
func _degager(p: Pieton) -> void:
	if p.passage >= 0 and p.etat != ATTEND: trafic.pietons_sur[p.passage] = maxi(trafic.pietons_sur.get(p.passage, 1) - 1, 0)
	p.passage = -1

func _libre(z: int, patience: float) -> bool:
	if trafic.autos_sur.get(z, 0) > 0 or (patience < 14.0 and trafic.clock - trafic.demande.get(z, -9.0) < 0.6): return false
	var e: Dictionary = trafic.get_parent().data.graphe.aretes[z >> 1]; var n: String = e.b if z & 1 else e.a
	return not trafic.phases.has(n) or trafic.feu(n, z >> 1, z & 1) == 2

func ajouter(id: int, etat := MARCHE) -> Pieton:
	var p := Pieton.new(); p.b = id; p.a = id; p.etat = etat; p.haut = HAUTS.pick_random(); p.perso = Color(randf(), 0, randf(), randf()); p.allure = randf_range(1.1, 1.7); p.dec = randf_range(-0.24, 0.24); p.pos = reseau.nodes[id]; p.dir = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU); p.look = randi() % 12
	if etat == POSE: p.t = randf_range(12, 60); p.geste = [&"talk_1", &"talk_2", &"phone_loop", &"lean_loop", &"phone_loop"].pick_random() if _avatars else &""
	else:
		_noeud(p)
		if p.etat == MARCHE: p.u = randf() * p.l; p.pos = _place(p)
	gens.append(p); return p

func _place(p: Pieton) -> Vector3:
	var a: Vector3 = reseau.nodes[p.a]; var b: Vector3 = reseau.nodes[p.b]; var k := clampf(p.u / p.l, 0, 1); var q := a.lerp(b, k)
	if p.passage >= 0: q.y = maxf(minf(a.y, b.y) - 0.14, q.y - smoothstep(0.0, 0.08, minf(k, 1.0 - k)) * 0.14)
	return q

func retirer(p: Pieton) -> void: _degager(p); _rendre(p); gens.erase(p)
func _rendre(p: Pieton) -> void:
	if p.corps == null: return
	var c := p.corps; p.corps = null; c.fiche = null; c.global_position = Vector3(0, -300.0 - _corps.find(c) * 4.0, 0)
	if c.avatar: c.avatar.visible = false; c.avatar.stop_action(0.0); c.avatar.process_mode = Node.PROCESS_MODE_DISABLED; if c.avatar.mode == 3: c.avatar.mode = 0

func remplir(q: Vector3) -> void:
	focus = q
	for i in cible: _naitre(null, 6.0)
func _naitre(cam: Camera3D, rmin: float) -> void:
	var a := randf() * TAU; var d := sqrt(randf()) * (rayon - rmin) + rmin; var q := focus + Vector3(cos(a) * d, 0, sin(a) * d); q.y = 6.0; var id: int = reseau.proche(q, 20.0); var n: Vector3 = reseau.nodes[id]
	if n.distance_to(q) > 24.0 or n.distance_to(focus) < rmin or (cam and n.distance_to(focus) < 90.0 and cam.is_position_in_frustum(n + Vector3.UP)): return
	ajouter(id, POSE if randf() < 0.2 else MARCHE)

func update(q: Vector3, cam: Camera3D, nuit: float, wet: float) -> void:
	focus = q
	if not actif: return
	for i in range(gens.size() - 1, -1, -1): if gens[i].pos.distance_to(q) > rayon + 40.0: retirer(gens[i])
	if gens.size() < int(cible * lerpf(1.0, 0.45, nuit) * lerpf(1.0, 0.5, wet)): _naitre(cam, 25.0)
	_maj -= 1.0
	if _maj > 0.0: return
	_maj = 12.0; var l := []
	for p in gens: var d := p.pos.distance_squared_to(q); if d < (46.0 * 46.0 if p.corps == null else 54.0 * 54.0): l.append([d * (1.0 if p.corps == null else 0.6), p])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0]); l.resize(mini(l.size(), max_avatars)); var garde := {}
	for e in l: garde[e[1]] = true
	for p in gens: if p.corps and not garde.has(p): _rendre(p)
	for e in l:
		var p: Pieton = e[1]
		if p.corps: if p.corps.avatar: p.corps.avatar.set_lod(0 if e[0] < 150.0 else (1 if e[0] < 700.0 else 2))
		if p.corps: continue
		for c in _corps: if c.fiche == null:
			c.fiche = p; p.corps = c; c.global_transform = Transform3D(Basis(Vector3.UP, atan2(-p.dir.x, -p.dir.z)), p.pos)
			if c.avatar: c.avatar.visible = true; c.avatar.process_mode = Node.PROCESS_MODE_INHERIT; if p.etat == POSE and p.geste != &"": c.avatar.play(p.geste)
			break

func affoler(q: Vector3, r: float) -> void:
	var cri := false
	for p in gens:
		if p.etat == TOMBE or p.pos.distance_squared_to(q) > r * r: continue
		if p.etat != FUIT and not cri and randf() < 0.5: cri = true; Sound.at(&"cri_peur_f" if p.look % 2 else &"cri_peur_h", p.pos + Vector3.UP * 1.5)
		fuir(p, q)
func fuir(p: Pieton, q: Vector3) -> void:
	if p.etat == POSE and p.corps and p.corps.avatar: p.corps.avatar.stop_action()
	if p.etat == ATTEND: _engager(p) if p.passage >= 0 else null
	var deja := p.etat == FUIT; p.etat = FUIT; p.peur = q; p.t = randf_range(6.0, 11.0)
	if not deja and p.passage < 0 and (reseau.nodes[p.b] - p.pos).dot(q - p.pos) > 0.0 and p.a != p.b: var x := p.a; p.a = p.b; p.b = x; p.u = p.l - p.u
func frapper(p: Pieton, hit: Hit) -> void:
	p.lance = hit.direction * minf(hit.force, 9.0); p.lance.y = 0.0; _degager(p); p.etat = TOMBE; p.t = 4.5 if hit.heavy else 2.6
	if p.corps and p.corps.avatar: p.corps.avatar.ragdoll(hit.direction * hit.force * 6.0, hit.point) if hit.heavy else p.corps.avatar.play(&"knockdown")
	Sound.at(&"voix_douleur_f" if p.look % 2 else &"voix_douleur_h", hit.point); affoler(p.pos, 18.0)

func _physics_process(dt: float) -> void:
	if not actif: return
	_tic += 1; var ob: Array = []; _a_voir.clear(); var joueur: Node3D = Game.player if Game.player else null; var jp := joueur.global_position if joueur else focus
	if joueur: ob.append([jp, 0.45])
	for p in gens:
		var loin := p.pos.distance_squared_to(focus) > 3600.0
		match p.etat:
			POSE:
				p.v = 0.0; p.t -= dt
				if p.t <= 0.0:
					p.etat = MARCHE; if p.corps and p.corps.avatar: p.corps.avatar.stop_action()
					_noeud(p)
			ATTEND:
				p.v = 0.0; p.t += dt; var f: Vector3 = reseau.nodes[p.b] - p.pos; f.y = 0; if f.length() > 0.1: p.dir = p.dir.slerp(f.normalized(), minf(dt * 5.0, 1.0)) if p.dir.dot(f.normalized()) > -0.98 else f.normalized()
				if _libre(p.passage, p.t): p.etat = MARCHE; _engager(p)
				elif p.t > 30.0: var x := p.a; p.passage = -1; p.etat = MARCHE; p.b = p.prec if p.prec >= 0 else p.a; p.a = x; p.u = 0.0; p.l = maxf(reseau.nodes[p.a].distance_to(reseau.nodes[p.b]), 0.05)
			TOMBE:
				p.t -= dt; p.v = 0.0
				if p.t <= 0.0:
					if p.corps and p.corps.avatar:
						if p.corps.avatar.mode == 3: p.corps.avatar.recover()
						else: p.corps.avatar.play(&"getup_back")
					p.etat = FUIT; p.peur = p.pos - p.lance; p.t = 8.0
			_:
				var but := p.allure if p.etat == MARCHE else 4.4 + p.allure * 0.4
				if p.etat == FUIT: p.t -= dt; if p.t <= 0.0: p.etat = MARCHE
				if p.passage >= 0: but = maxf(but, 1.7)
				var ej := jp - p.pos
				if p.etat == MARCHE and p.passage < 0 and ej.length_squared() < 1.7 and ej.dot(p.dir) > 0.0: but = 0.0
				p.v = move_toward(p.v, but, dt * 4.0); p.u += p.v * dt
				if p.u >= p.l:
					_degager(p); _noeud(p)
				var q := _place(p); var f := q - p.pos; f.y = 0.0
				if f.length() > 0.004: var nd := f.normalized(); p.dir = p.dir.slerp(nd, minf(dt * 7.0, 1.0)).normalized() if absf(p.dir.dot(nd)) < 0.98 else nd
				p.pos = q
		if p.passage >= 0 and p.etat != ATTEND: ob.append([p.pos, 0.35])
		var lat := p.dir.cross(Vector3.UP) * p.dec
		if p.corps:
			p.corps.global_transform = Transform3D(Basis(Vector3.UP, atan2(-p.dir.x, -p.dir.z)), p.pos + lat)
			if p.corps.avatar: p.corps.avatar.move_velocity = p.dir * p.v; continue
		p.vu = p.ici if p.ici.distance_squared_to(p.pos + lat) < 1.0 else p.pos + lat; p.ici = p.pos + lat
		if _a_voir.size() < _mm.instance_count and (not loin or (p.pos - focus).dot(trafic.vue) > 0.0 or trafic.vue == Vector3.ZERO):
			_a_voir.append(p)
	for a in trafic.libres: ob.append([a.xf.origin, 1.7])
	trafic.obstacles = ob

## Dessin entre deux pas de physique : la foule avance aussi régulièrement que la caméra, même à 120 images par seconde.
var _a_voir: Array[Pieton] = []
func _process(_dt: float) -> void:
	if not actif or not _mm: return
	var f := Engine.get_physics_interpolation_fraction()
	for n in _a_voir.size():
		var p := _a_voir[n]
		_mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, atan2(-p.dir.x, -p.dir.z)) * Basis.from_scale(Vector3.ONE * (0.93 + 0.12 * p.perso.b)), p.vu.lerp(p.ici, f)))
		_mm.set_instance_color(n, p.haut); _mm.set_instance_custom_data(n, Color(p.perso.r, p.v, p.perso.b, p.perso.a))
	_mm.visible_instance_count = _a_voir.size()

func conducteur(x: Transform3D) -> void:
	# le conducteur quitte sa voiture et s'enfuit
	var q := x.origin - x.basis.x * 1.6; var id: int = reseau.proche(q, 25.0); var p := ajouter(id); p.etat = FUIT; p.peur = x.origin; p.t = 9.0
	if gens.size() > 105: retirer(gens[0])
