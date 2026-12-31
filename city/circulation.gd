extends Node3D
## Circulation : voies orientées, distances de sécurité, feux, réservation des carrefours ; voitures garées ; corps physiques près du joueur.
## Une auto n'entre dans un carrefour que si aucun raccordement croisé n'est occupé et si la voie de sortie a la place : ni collision, ni blocage.
const Voiture := preload("res://city/voiture.gd")
const Paquet := preload("res://city/paquet.gd")
enum {ROULE, GARE, LIBRE}
const MODELES: Array[String] = ["citadine", "berline", "break", "suv", "utilitaire", "bus"]
const TEINTES: Array[Color] = [Color("dfe1e0"), Color("dfe1e0"), Color("9da3a6"), Color("5c6266"), Color("5c6266"), Color("1c1e21"), Color("1c1e21"), Color("29405e"), Color("8e1f1d"), Color("3f5648"), Color("b9a98a"), Color("5b2a30")]
const GARES := [0, 0, 1, 2, 3, 3, 4, 0]
class Auto extends RefCounted:
	var modele: String; var m := 0; var teinte: Color; var xf: Transform3D; var hier: Transform3D; var etat := GARE
	var voie := -1; var s := 0.0; var v := 0.0; var a := 0.0; var prec := -1; var suivant := -1; var tenu := -1; var tenus := []; var attente := 0.0; var bloque := 0.0
	var av := 0.9; var ar := 3.4; var roue := 0.0; var braq := 0.0; var tang := 0.0; var roulis := 0.0; var frein := 0.0; var klaxon := 0.0; var vmul := 1.0
	var degats := 0.0; var brule := false; var sale := false; var poussiere := 0.2; var corps: RigidBody3D
var dims: Dictionary
var chemins: Array
var phases: Dictionary
var autos: Array[Auto] = []          # en circulation
var gares: Array[Auto] = []          # en stationnement
var libres: Array[Auto] = []         # frappées, projetées ou soulevées
var obstacles: Array = []            # [position, rayon] : joueur, passants sur la chaussée
var pietons_sur := {}                # passage -> nombre de passants engagés
var demande := {}                    # passage -> instant où une auto patiente
var autos_sur := {}                  # passage -> autos qui ont réservé
var clock := 0.0
var nuit := 0.0
var cible := 40
var rayon := 330.0
var focus := Vector3.ZERO
var vue := Vector3.ZERO
var _cap := Vector3.ZERO
var actif := true
var _res := PackedInt32Array()       # réservations par raccordement
var _vers := PackedFloat32Array()    # longueur attendue dans la voie de sortie
var _tour := 0                       # autos engagées sur le giratoire
var _occ := {}
var _voies: Array = []
var _grille := {}
var _mm := {}
var _corps: Array[Voiture] = []
var _maj := 0.0
var _vu := Vector3.INF
var _gares_sales := true
var _astar: AStar3D
var _emetteurs: Array[Node3D] = []

func setup(d: Dictionary, sec: Node3D) -> void:
	dims = d.voitures_dim; chemins = d.reseau.chemins; phases = d.reseau.phases
	_res.resize(chemins.size()); _vers.resize(chemins.size())
	for i in chemins.size():
		var c: Dictionary = chemins[i]; c.pas = c.L / (c.p.size() - 1); c.anneau = String(c.n).begins_with("O") and (c.g == 1 or int(c.e) < 0); c.za = int(c.za); c.zb = int(c.zb)
		c.rang = 10 * int(c.prio) + (0 if c.tour < -0.6 else (1 if c.tour > 0.6 else 2))
		if c.g == 1: c.rang += 3 if chemins[int(c.de)].cls in ["bd", "av", "pont"] else 0
		if c.g == 0 and c.L > 18.0: _voies.append(i)
	var o: PackedFloat32Array = d.mobilier.o.voiture
	for i in range(0, o.size(), 6):
		var a := Auto.new(); var g := int(o[i + 5]) / 100; a.m = GARES[g]; a.modele = MODELES[a.m]; a.teinte = TEINTES[int(o[i + 5]) % 100]; a.poussiere = randf() * 0.6
		var y := o[i + 1]; a.xf = Transform3D(Basis(Vector3.UP, o[i + 3]), Vector3(o[i], y, o[i + 2])); gares.append(a); _ranger(a)
	var p: Dictionary = Paquet.lire(load("res://city/data/voitures.res")); var mat: ShaderMaterial = sec.mats.voiture
	for k in ["fixe", "mobile"]:
		for m in MODELES:
			if m == "bus" and k == "fixe": continue
			_mm[k + m + "0"] = _multi(p.m[m + "_0"], mat, 40 if k == "fixe" else 14); _mm[k + m + "1"] = _multi(p.m[m + "_1"], mat, 60 if k == "fixe" else 24); _mm[k + m + "2"] = _multi(p.m[m + "_2"], mat, 160 if k == "fixe" else 48)
		_mm[k + "roue0"] = _multi(p.m.roue_0, mat, 160 if k == "fixe" else 80); _mm[k + "roue1"] = _multi(p.m.roue_1, mat, 480 if k == "fixe" else 200)
		var om := _multi(p.m.break_2, sec.mats.ombre, 160 if k == "fixe" else 60); om.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; _mm[k + "ombre"] = om
		var q := QuadMesh.new(); q.size = Vector2(1, 1); q.orientation = PlaneMesh.FACE_Y; _mm[k + "tache"] = _multi(q, sec.mats.tache, 160 if k == "fixe" else 60)
	for i in 30: var c := Voiture.new(); c.process_mode = Node.PROCESS_MODE_DISABLED; c.position.y = -400.0 - i * 6.0; add_child(c); _corps.append(c)
	for i in 3: var e := Node3D.new(); add_child(e); _emetteurs.append(e)

func _multi(mesh: Mesh, mat: Material, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = n; mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new(); i.multimesh = mm; i.material_override = mat; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.custom_aabb = AABB(Vector3(-2000, -20, -2000), Vector3(4000, 400, 4000)); i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(i); return i

func _ranger(a: Auto) -> void:
	var k := Vector2i(floori(a.xf.origin.x / 40.0), floori(a.xf.origin.z / 40.0))
	if not _grille.has(k): _grille[k] = []
	_grille[k].append(a)

# --- feux : 0 vert, 1 orange, 2 rouge
func feu(noeud: String, arete: int, bout: int) -> int:
	if not phases.has(noeud): return 0
	var n := int(phases[noeud]); var t := fmod(clock + float(hash(noeud) % 60), 20.0 * n); var g := int(phases.get("%d_%d" % [arete, bout], 0))
	var u := t - g * 20.0
	return 0 if u >= 0.0 and u < 14.5 else (1 if u >= 0.0 and u < 17.5 else 2)
func _vert(c: Dictionary) -> bool:
	if not phases.has(c.n): return true
	return feu(c.n, c.za >> 1, c.za & 1) == 0

func point(id: int, s: float) -> Vector3:
	var c: Dictionary = chemins[id]; var p: PackedVector3Array = c.p; var u := clampf(s / c.pas, 0.0, p.size() - 1.001); var i := int(u); return p[i].lerp(p[i + 1], u - i)
func _point(a: Auto, s: float) -> Vector3:
	if s < 0.0:
		if a.prec >= 0: return point(a.prec, chemins[a.prec].L + s)
		var p: PackedVector3Array = chemins[a.voie].p; return p[0] + (p[0] - p[1]).normalized() * -s
	return point(a.voie, s)

func ajouter(voie: int, s: float, modele := "") -> Auto:
	var a := Auto.new(); a.modele = modele if modele != "" else MODELES[[0, 0, 0, 1, 1, 2, 3, 3, 4, 5].pick_random()]
	if a.modele in ["bus", "utilitaire"] and chemins[voie].cls in ["ruelle", "rue"]: a.modele = "citadine"
	a.m = MODELES.find(a.modele); a.etat = ROULE; a.teinte = TEINTES.pick_random() if a.modele != "bus" else [Color("1f6f8b"), Color("d8d8d2")].pick_random(); var d: Dictionary = dims[a.modele]
	a.av = d.L * 0.5 + d.wb[0]; a.ar = d.L - a.av; a.voie = voie; a.s = s; a.vmul = randf_range(0.86, 1.06); a.v = chemins[voie].v[0] * 0.7; a.poussiere = randf() * 0.7
	_choisir(a); _placer(a, 0.0); autos.append(a); return a

func _choisir(a: Auto) -> void:
	var l: PackedInt32Array = chemins[a.voie].suite
	if a.modele == "bus" and l.size() > 1:   # l'autobus évite les ruelles et les virages serrés
		var o := []; for i in l: if chemins[int(chemins[i].vers)].cls in ["bd", "av", "pont", "dock"] and absf(chemins[i].tour) < 1.9: o.append(i)
		if o: a.suivant = o.pick_random(); return
	a.suivant = l[randi() % l.size()] if l.size() > 1 else l[0]

func _rendre_resa(id: int) -> void:
	var c: Dictionary = chemins[id]; _res[id] -= 1
	for z in [c.za, c.zb]: if z >= 0: autos_sur[z] = autos_sur.get(z, 1) - 1

func _reserver(a: Auto, reste: float) -> bool:
	var id := a.suivant; var c: Dictionary = chemins[id]
	if not _vert(c): return false
	if a.attente > 5.0: for z in [c.za, c.zb]: if z >= 0: demande[z] = clock
	if c.anneau and int(c.prio) == 0 and _tour >= 4: return false
	for z in [c.za, c.zb]: if z >= 0 and pietons_sur.get(z, 0) > 0: return false
	for x in c.conf: if _res[x] > 0: return false
	var but := int(c.vers); var place: float = chemins[but].L; var libre := true
	for q: Array in _occ.get(but, []): if q[0] - q[1].ar < place: place = q[0] - q[1].ar; libre = q[1].v > 5.0
	if chemins[but].anneau and chemins[but].L < 12.0:
		if place < chemins[but].L or _vers[but] > 0.1: return false
	elif place - _vers[but] < a.av + a.ar + 2.5: return false
	if a.attente < 7.0:
		for x in c.conf:
			var y: Dictionary = chemins[x]
			if y.rang <= c.rang or not _vert(y): continue
			var de: Dictionary = chemins[int(y.de)]
			for q: Array in _occ.get(int(y.de), []): if q[1].voie == int(y.de) and q[1].suivant == x and de.L - q[0] < 20.0 and (q[1].v > 2.0 or q[1].attente > a.attente): return false
	# équité : qui patiente depuis bien plus longtemps passe d'abord
	for x in c.conf:
		var de := int(chemins[x].de)
		if de == a.voie or not _vert(chemins[x]): continue
		for q: Array in _occ.get(de, []):
			if q[1].voie == de and q[1].suivant == x and q[1].attente > a.attente + 14.0 and q[1].attente < 50.0: return false
	if c.anneau and int(c.prio) == 0: _tour += 1
	_res[id] += 1; _vers[but] += a.av + a.ar + 2.0; a.tenu = id; a.tenus.append([id, INF])
	for z in [c.za, c.zb]: if z >= 0: autos_sur[z] = autos_sur.get(z, 0) + 1
	return true

func pas(dt: float) -> void:
	clock += dt; _occ.clear(); _tour = 0
	for a in autos:
		if chemins[a.voie].anneau: _tour += 1
		if not _occ.has(a.voie): _occ[a.voie] = []
		_occ[a.voie].append([a.s, a])
		if a.prec >= 0 and a.s < a.ar + 1.0:
			if not _occ.has(a.prec): _occ[a.prec] = []
			_occ[a.prec].append([chemins[a.prec].L + a.s, a])
	for a in autos: _conduire(a, dt)
	for a in autos: _avancer(a, dt)

func _conduire(a: Auto, dt: float) -> void:
	var c: Dictionary = chemins[a.voie]; var v0: float = c.v[mini(int(a.s / c.pas), c.v.size() - 1)] * a.vmul; var gap := INF; var dv := 0.0
	for q: Array in _occ[a.voie]:
		if q[0] > a.s + 0.01 and q[1] != a:
			var g: float = q[0] - q[1].ar - a.s - a.av
			if g < gap: gap = g; dv = a.v - q[1].v
	if c.g == 1:
		for x: int in chemins[int(c.de)].suite:
			if x == a.voie: continue
			for q: Array in _occ.get(x, []):
				if q[1].voie != x or q[0] <= a.s or q[0] - q[1].ar >= 7.0: continue
				var g: float = q[0] - q[1].ar - a.s - a.av
				if g < gap: gap = g; dv = a.v - q[1].v
	var reste: float = c.L - a.s
	# voies suivantes
	var id := a.suivant; var dist: float = reste; var k := 0
	while dist < 10.0 + a.v * 3.0 and k < 3 and id >= 0:
		var n: Dictionary = chemins[id]
		v0 = minf(v0, sqrt(n.v[0] * n.v[0] * a.vmul * a.vmul + 4.0 * maxf(dist - 0.5, 0.0)))
		for q: Array in _occ.get(id, []):
			if q[1] == a: continue
			var g: float = dist + q[0] - q[1].ar - a.av
			if g < gap: gap = g; dv = a.v - q[1].v
		dist += n.L; k += 1; id = n.suite[0] if n.g == 1 else -1
	# ligne d'arrêt
	if c.g == 0 and a.tenu != a.suivant:
		var arret := reste - a.av - 0.3
		if arret < a.v * a.v / 4.4 + 5.0:
			var premier := true
			for q: Array in _occ[a.voie]: if q[1] != a and q[0] > a.s and q[1].voie == a.voie: premier = false; break
			if not premier or not _reserver(a, arret):
				if arret < gap: gap = maxf(arret + 1.4, 0.05); dv = a.v
				if a.v < 0.5: a.attente += dt
	# obstacles sur la chaussée
	var gene := false
	if obstacles and a.xf.origin.distance_squared_to(focus) < 10000.0:
		var dem: float = dims[a.modele].W * 0.5
		for o in obstacles:
			var op: Vector3 = o[0]
			if absf(op.y - a.xf.origin.y) > 2.4 or op.distance_squared_to(a.xf.origin) > 900.0: continue
			var u := 0.0
			while u < 20.0:
				var p := _devant(a, u); var e := Vector2(p.x - op.x, p.z - op.z).length()
				if e < dem + o[1] + 0.45:
					var g: float = u - a.av - o[1] - 0.4
					if g > -a.ar * 0.4 and g + 0.6 < gap: gap = maxf(g, 0.05); dv = a.v; gene = true
					break
				u += 1.5
	if a.frein > 0.0: a.frein -= dt; v0 = 0.01
	var acc := 1.9 * (1.0 - pow(a.v / maxf(v0, 0.1), 4.0)) if a.v < v0 else -minf((a.v - v0) * 2.5, 5.0 if a.frein > 0.0 else 3.4)
	if gap < 60.0:
		var g2 := maxf(gap, 0.05); var etoile := 1.4 + maxf(0.0, a.v * 1.05 + a.v * dv / 4.2); acc = minf(acc, 1.9 * (1.0 - pow(a.v / maxf(v0, 0.1), 4.0) - (etoile / g2) * (etoile / g2)))
		if gap < 0.6: acc = -9.0
	a.a = clampf(acc, -9.0, 2.2)
	if gene and a.v < 0.6:
		a.klaxon += dt
		if a.klaxon > 2.2: a.klaxon = -randf_range(3.0, 9.0); Sound.at(&"voiture_klaxon", a.xf.origin + Vector3.UP, -3.0)
	a.bloque = a.bloque + dt if a.v < 0.2 else 0.0

func _devant(a: Auto, u: float) -> Vector3:
	var s := a.s + u; var c: Dictionary = chemins[a.voie]
	if s <= c.L: return point(a.voie, s)
	s -= c.L
	if a.suivant >= 0: return point(a.suivant, s)
	return c.p[-1]

func _avancer(a: Auto, dt: float) -> void:
	var v := maxf(a.v + a.a * dt, 0.0); a.s += (a.v + v) * 0.5 * dt; a.v = v
	var c: Dictionary = chemins[a.voie]
	if a.s >= c.L and (c.g == 1 or a.tenu == a.suivant):
		a.s -= c.L; a.prec = a.voie; a.voie = a.suivant; a.attente = 0.0
		if c.g == 1:
			_vers[a.voie] = maxf(_vers[a.voie] - a.av - a.ar - 2.0, 0.0); a.tenu = -1
			for t in a.tenus: if t[0] == a.prec: t[1] = a.ar + 0.3
		_choisir(a)
	elif a.s > c.L: a.s = c.L; a.v = 0.0
	for i in range(a.tenus.size() - 1, -1, -1):
		var t: Array = a.tenus[i]
		if t[1] == INF: continue
		t[1] -= v * dt
		if t[1] <= 0.0: _rendre_resa(t[0]); a.tenus.remove_at(i)
	_placer(a, dt)

func _placer(a: Auto, dt: float) -> void:
	var d: Dictionary = dims[a.modele]; var e: float = d.wb[1] - d.wb[0]; var pf := _point(a, a.s); var pr := _point(a, a.s - e); var f := pf - pr
	if f.length_squared() < 0.01: f = -a.xf.basis.z
	f = f.normalized(); var r := f.cross(Vector3.UP).normalized(); var anc := -a.xf.basis.z
	a.xf = Transform3D(Basis(r, r.cross(f), -f), pf + f * float(d.wb[0]))
	if dt > 0.0:
		var t := (_devant(a, 0.8) - pf).normalized(); a.braq = lerpf(a.braq, clampf(asin(clampf(f.cross(t).y, -1, 1)), -0.6, 0.6), minf(dt * 8.0, 1.0)); a.roue = fmod(a.roue + a.v * dt / float(d.r), TAU)
		a.tang = lerpf(a.tang, clampf(a.a * 0.006, -0.035, 0.02), minf(dt * 5.0, 1.0)); a.roulis = lerpf(a.roulis, clampf(anc.cross(f).y / dt * a.v * 0.006, -0.04, 0.04), minf(dt * 4.0, 1.0))

# --- vie autour du joueur
func update(p: Vector3, vel: Vector3, cam: Camera3D) -> void:
	focus = p
	if not actif: return
	for i in range(autos.size() - 1, -1, -1):
		var a := autos[i]; var d := a.xf.origin.distance_to(p)
		if d > rayon + 60.0 or (a.bloque > 40.0 and d > 60.0 and not _visible(cam, a.xf.origin)): retirer(a)
	var n := int(cible * lerpf(1.0, 0.6, nuit)); var essais := 0
	while autos.size() < n and essais < 6:
		essais += 1; var v: int = _voies.pick_random(); var c: Dictionary = chemins[v]; var s := randf_range(8.0, c.L - 6.0); var q := point(v, s); var d := q.distance_to(p)
		if d > rayon or d < 45.0 or (d < 190.0 and _visible(cam, q)): continue
		var ok := true
		for a in autos: if a.xf.origin.distance_squared_to(q) < 260.0: ok = false; break
		if ok: ajouter(v, s)
	_maj -= 1.0
	if _maj <= 0.0 or p.distance_to(_vu) > 9.0: _maj = 14.0; _vu = p; _attribuer(p + vel * 0.35); _dessiner_fixes(p)
	elif _gares_sales or vue.dot(_cap) < 0.95: _dessiner_fixes(p)

func _visible(cam: Camera3D, q: Vector3) -> bool: return cam != null and cam.is_position_in_frustum(q + Vector3.UP)

func remplir(p: Vector3) -> void:
	focus = p; var garde := 0
	while autos.size() < cible and garde < 1500:
		garde += 1; var v: int = _voies.pick_random(); var s := randf_range(6.0, chemins[v].L - 5.0); var q := point(v, s); var d := q.distance_to(p)
		if d > rayon or d < 22.0: continue
		var ok := true
		for a in autos: if a.xf.origin.distance_squared_to(q) < 230.0: ok = false; break
		if ok: ajouter(v, s)

func retirer(a: Auto) -> void:
	for t in a.tenus:
		if t[1] == INF: var w := int(chemins[t[0]].vers); _vers[w] = maxf(_vers[w] - a.av - a.ar - 2.0, 0.0)
		_rendre_resa(t[0])
	a.tenus.clear(); a.tenu = -1; autos.erase(a); _rendre(a)

func _rendre(a: Auto) -> void:
	if a.corps: var c: Voiture = a.corps; c.auto = null; a.corps = null; c.freeze = true; c.process_mode = Node.PROCESS_MODE_DISABLED; c.global_position = Vector3(0, -400.0 - _corps.find(c) * 6.0, 0)

func sortir(a: Auto) -> void:
	if a.etat == LIBRE: return
	if a.etat == ROULE:
		var k := a.corps; a.corps = null; retirer(a); a.corps = k
		if get_parent().has_method(&"conducteur"): get_parent().conducteur(a.xf)
	else: _grille[Vector2i(floori(a.xf.origin.x / 40.0), floori(a.xf.origin.z / 40.0))].erase(a); gares.erase(a); _gares_sales = true
	a.etat = LIBRE; a.v = 0.0; libres.append(a)
func effacer(a: Auto) -> void: libres.erase(a); _rendre.call_deferred(a)

func _attribuer(p: Vector3) -> void:
	# les corps physiques vont aux voitures les plus proches
	var l := []
	for a in autos: var d: float = a.xf.origin.distance_squared_to(p); if d < 60.0 * 60.0: l.append([d * 0.6, a])
	for x in range(floori((p.x - 42.0) / 40.0), floori((p.x + 42.0) / 40.0) + 1):
		for z in range(floori((p.z - 42.0) / 40.0), floori((p.z + 42.0) / 40.0) + 1):
			for a: Auto in _grille.get(Vector2i(x, z), []): var d: float = a.xf.origin.distance_squared_to(p); if d < 42.0 * 42.0: l.append([d, a])
	for i in range(libres.size() - 1, -1, -1):
		var a := libres[i]
		if a.xf.origin.distance_to(p) > 130.0 or (libres.size() > 14 and a.xf.origin.distance_to(p) > 30.0 and not (a.corps and a.corps.held)): effacer(a)
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0]); l.resize(mini(l.size(), _corps.size() - libres.size()))
	var garde := {}
	for q in l: garde[q[1]] = true
	for c in _corps: if c.auto and c.auto.etat != LIBRE and not garde.has(c.auto): _rendre(c.auto)
	for q in l:
		if q[1].corps: continue
		for c in _corps: if c.auto == null: c.process_mode = Node.PROCESS_MODE_INHERIT; c.attacher(q[1], self); break

func effrayer(p: Vector3, r: float) -> void:
	for a in autos: if a.xf.origin.distance_squared_to(p) < r * r: a.frein = maxf(a.frein, randf_range(1.5, 3.5))
	if get_parent().has_method(&"affoler"): get_parent().affoler(p, r)

func _physics_process(dt: float) -> void:
	if not actif: return
	for a in autos: a.hier = a.xf
	for a in libres: a.hier = a.xf
	pas(dt)
	for a in autos: if a.corps: a.corps.global_transform = a.xf; a.corps._vit = -a.xf.basis.z * a.v

# --- dessin
## Entre deux pas de physique, pour que les voitures glissent aussi régulièrement que la caméra.
func _process(_dt: float) -> void:
	if actif: _dessiner_mobiles()
func _entre(a: Auto, f: float) -> Transform3D:
	var h := a.hier; var x := a.xf
	if h.origin.distance_squared_to(x.origin) > 9.0 or h.basis.x.dot(x.basis.x) < 0.9: return x      # déplacée d'un coup : rien à relier
	return Transform3D(Basis(h.basis.x.lerp(x.basis.x, f), h.basis.y.lerp(x.basis.y, f), h.basis.z.lerp(x.basis.z, f)), h.origin.lerp(x.origin, f))
func _perso(a: Auto, mobile: bool) -> Color:
	var cl := 0.0
	if mobile and fmod(clock * 1.5, 1.0) < 0.55:
		var c: Dictionary = chemins[a.voie]; var t: float = c.tour if c.g == 1 else (chemins[a.suivant].tour if a.suivant >= 0 and c.L - a.s < 32.0 else 0.0)
		if absf(t) > 0.6: cl = signf(t)
	return Color(a.degats, (1.0 if mobile and a.a < -0.7 or (mobile and a.v < 0.3) else 0.0) if mobile else -1.0, cl, a.poussiere)

func _dessiner(l: Array, k: String, mobile: bool, p: Vector3) -> void:
	var n := {}; var f := Engine.get_physics_interpolation_fraction()
	for a: Auto in l:
		var e := a.xf.origin - p; var d := e.length()
		if d > 26.0 and e.x * vue.x + e.z * vue.z < (0.42 if mobile else 0.2) * d and vue != Vector3.ZERO: continue
		var pr := 0 if d < 17.0 else (1 if d < 48.0 else 2); var cle: String = k + a.modele + str(pr); var mm: MultiMesh = _mm[cle].multimesh; var i: int = n.get(cle, 0)
		if i >= mm.instance_count: continue
		var ou := _entre(a, f) if mobile else a.xf; var x := ou; var di: Dictionary = dims[a.modele]
		if a.etat == ROULE: x.basis = x.basis * Basis(Vector3.RIGHT, a.tang) * Basis(Vector3.BACK, a.roulis)
		var t := a.teinte * (0.12 if a.brule else 1.0); t.a = 1.0; var per := _perso(a, mobile and a.etat == ROULE)
		mm.set_instance_transform(i, x); mm.set_instance_color(i, t); mm.set_instance_custom_data(i, per); n[cle] = i + 1
		if d < 90.0:
			var kr := k + "roue" + str(mini(pr, 1)); var mr: MultiMesh = _mm[kr].multimesh; var j: int = n.get(kr, 0)
			for w in 4:
				if j >= mr.instance_count: break
				var s := 1.0 if w % 2 else -1.0; var av := w < 2; var r: float = di.r; var b := Basis(Vector3.UP, (a.braq if av else 0.0) + (0.0 if s > 0.0 else PI)) * Basis(Vector3.RIGHT, -a.roue * s)
				mr.set_instance_transform(j, ou * Transform3D(b.scaled_local(Vector3(r * 0.95, r, r)), Vector3(s * di.voie, r, di.wb[0 if av else 1]))); mr.set_instance_color(j, Color.WHITE); mr.set_instance_custom_data(j, Color(0, 0, 0, a.poussiere)); j += 1
			n[kr] = j
		if d < 80.0:
			var ko := k + "ombre"; var kt := k + "tache"; var u: int = n.get(ko, 0)
			if u < _mm[ko].multimesh.instance_count:
				_mm[ko].multimesh.set_instance_transform(u, x * Transform3D(Basis.from_scale(Vector3(di.W / 1.86, di.H / 1.56, di.L / 4.68)), Vector3.ZERO)); n[ko] = u + 1
				var sol := x.basis.y.y > 0.8 and (a.etat != LIBRE or d < 60.0 and absf(a.xf.origin.y - _sol_sous(a)) < 0.6)
				_mm[kt].multimesh.set_instance_transform(u, x * Transform3D(Basis.from_scale(Vector3(di.W * 1.35, 1.0, di.L * 1.16) if sol else Vector3.ONE * 0.001), Vector3(0, 0.035, 0))); n[kt] = u + 1
	for q in _mm: if q.begins_with(k): _mm[q].multimesh.visible_instance_count = n.get(q, 0)

func _sol_sous(a: Auto) -> float: return a.xf.origin.y if a.corps == null or a.corps.get_contact_count() > 0 or a.corps.sleeping else -99.0

func _dessiner_fixes(p: Vector3) -> void:
	_gares_sales = false; _cap = vue; var l := []; var r := 145.0
	for x in range(floori((p.x - r) / 40.0), floori((p.x + r) / 40.0) + 1):
		for z in range(floori((p.z - r) / 40.0), floori((p.z + r) / 40.0) + 1): for a: Auto in _grille.get(Vector2i(x, z), []): if a.xf.origin.distance_squared_to(p) < r * r: l.append(a)
	_dessiner(l, "fixe", false, p)
func _dessiner_mobiles() -> void:
	var l: Array = autos + libres; _dessiner(l, "mobile", true, focus)
	for a in gares: if a.sale: a.sale = false; _gares_sales = true
	# moteurs des trois voitures les plus proches
	var pr := []
	for a in autos: var d := a.xf.origin.distance_squared_to(focus); if d < 1600.0: pr.append([d, a])
	pr.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for i in _emetteurs.size():
		var e := _emetteurs[i]
		if i >= pr.size():
			if e.has_meta(&"son"): _couper(e.get_meta(&"son")); e.remove_meta(&"son")
			continue
		var a: Auto = pr[i][1]; e.global_position = a.xf.origin + Vector3.UP * 0.6
		if not e.has_meta(&"son"): var s = Sound.loop(&"voiture_roule_boucle", e); if s: s.volume_db = -14.0; e.set_meta(&"son", s)
		if e.has_meta(&"son") and is_instance_valid(e.get_meta(&"son")): e.get_meta(&"son").pitch_scale = lerpf(0.75, 1.5, clampf(a.v / 15.0, 0, 1))

func _couper(s) -> void:
	if not is_instance_valid(s): return
	if Sound.has_method(&"fade_free"): Sound.fade_free(s, 0.4)
	else: s.queue_free()

func fumee(n: Node3D, feu_: bool) -> Node3D:
	var c := CPUParticles3D.new(); c.amount = 14 if not feu_ else 26; c.lifetime = 2.2; c.direction = Vector3.UP; c.spread = 14.0; c.initial_velocity_min = 1.2; c.initial_velocity_max = 2.4; c.gravity = Vector3(0.5, 1.0, 0.2); c.scale_amount_min = 0.7; c.scale_amount_max = 1.5
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; c.emission_box_extents = Vector3(0.5, 0.1, 0.4 if not feu_ else 1.4); c.position = Vector3(0, 1.0, -1.4 if not feu_ else 0.0); c.mesh = fumee_mesh; c.local_coords = false
	var cu := Curve.new(); cu.add_point(Vector2(0, 0.35)); cu.add_point(Vector2(1, 1.6)); cu.max_value = 2.0; c.scale_amount_curve = cu; var g := Gradient.new()
	if feu_: g.offsets = PackedFloat32Array([0, 0.22, 0.4, 1]); g.colors = PackedColorArray([Color(3.2, 1.7, 0.5, 0.9), Color(2.0, 0.6, 0.12, 0.75), Color(0.07, 0.06, 0.06, 0.6), Color(0.09, 0.09, 0.1, 0)])
	else: g.offsets = PackedFloat32Array([0, 0.15, 1]); g.colors = PackedColorArray([Color(0.3, 0.3, 0.32, 0), Color(0.3, 0.3, 0.32, 0.45), Color(0.4, 0.4, 0.42, 0)])
	c.color_ramp = g; n.add_child(c); return c
var fumee_mesh: Mesh = _mesh_fumee()
func _mesh_fumee() -> Mesh:
	var q := QuadMesh.new(); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.vertex_color_use_as_albedo = true
	var t := GradientTexture2D.new(); t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5); t.width = 64; t.height = 64; var g := Gradient.new(); g.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)]); t.gradient = g; m.albedo_texture = t; q.material = m; return q

# --- itinéraire routier pour les missions
func itineraire(a: Vector3, b: Vector3) -> PackedVector3Array:
	if _astar == null:
		_astar = AStar3D.new()
		for i in chemins.size(): _astar.add_point(i, chemins[i].p[chemins[i].p.size() / 2])
		for i in chemins.size(): for s in chemins[i].suite: _astar.connect_points(i, s, false)
	var ia := _voie_proche(a); var ib := _voie_proche(b); var ids := _astar.get_id_path(ia, ib); var o := PackedVector3Array()
	for i in ids.size():
		var p: PackedVector3Array = chemins[ids[i]].p; var d := 0; var f := p.size()
		if i == 0: d = _indice(p, a)
		if i == ids.size() - 1: f = maxi(_indice(p, b), d) + 1
		for j in range(d, f): o.append(p[j])
	return o
func _indice(p: PackedVector3Array, q: Vector3) -> int:
	var k := 0
	for i in p.size(): if p[i].distance_squared_to(q) < p[k].distance_squared_to(q): k = i
	return k
func _voie_proche(q: Vector3) -> int:
	var best := INF; var id := 0
	for i in _voies: var p: PackedVector3Array = chemins[i].p; var d := p[_indice(p, q)].distance_squared_to(q); if d < best: best = d; id = i
	return id
