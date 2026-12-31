extends Node3D
## Mobilier urbain, arbres, feux, halos, oiseaux et pluie. Chaque type tient dans un MultiMesh rempli autour du joueur, un type par image.
const Paquet := preload("res://city/paquet.gd")
const CASE := 48.0
const ESPECES: Array[String] = ["platane", "tilleul", "jacaranda", "olivier", "pin", "palmier", "arbuste", "massif"]
const GRANDS: Array[String] = ["lampadaire", "lampadaire2", "feu", "abribus", "lanterne", "lanterne2"]
const OMBRES: Array[String] = ["lampadaire", "lampadaire2", "feu", "abribus", "lanterne", "lanterne2", "terrasse0", "terrasse1", "terrasse2", "scooter", "arceaux", "banc", "jardiniere"]
# hauteur ou décalage des ampoules, couleur, force
const AMPOULES := {"lampadaire": [[Vector3(1.9, 8.40, 0)], Color(1, 0.80, 0.52), 1.5], "lampadaire2": [[Vector3(0, 7.05, 0)], Color(1, 0.86, 0.62), 1.4], "lanterne": [[Vector3(0, 3.8, 0)], Color(1, 0.78, 0.5), 1.0], "lanterne2": [[Vector3(-0.5, 3.75, 0), Vector3(0.5, 3.75, 0), Vector3(0, 4.05, 0)], Color(1, 0.78, 0.5), 0.8], "applique": [[Vector3(0.55, -0.25, 0)], Color(1, 0.78, 0.5), 0.8]}
const PASSAGE := Vector2(50.0, 58.0)      # l'arbre modelé cède la place à sa silhouette entre ces deux distances
var _pres := 1.0                          # 0,55 à 1 : suit le serrage des façades (core/frame_budget.gd)
var portee := 1.0
var trafic: Node3D; var _sec: Node3D
var focus := Vector3.ZERO
var vue := Vector3.ZERO      # direction de la caméra à plat ; nulle = tout garder
var _t := {}               # type -> {x: Array[Transform3D], c: cases, o: mm, a: mm, r: portée}
var _ordre: Array = []
var _i := 0
var _vu := {}
var _cap := {}
var _arbres := {}
var _feux: Array = []
var _lent: MultiMesh
var _lent_t := 0.0
var _pluie: MultiMeshInstance3D
var _omnis: Array[OmniLight3D] = []
var _projs: Array[OmniLight3D] = []
var _proj := []                 # projecteurs : mâts du port, terrasse Hélion, horloge
var _bulbes: Array = []
var _bcases := {}
var _omni_t := 0.0

func setup(d: Dictionary, sec: Node3D, circ: Node3D) -> void:
	_sec = sec; trafic = circ; var p: Dictionary = Paquet.lire(load("res://city/data/objets.res")); var pa: Dictionary = Paquet.lire(load("res://city/data/arbres.res")); var o: Dictionary = d.mobilier.o
	var loin: Array = []     # tous les arbres : (transform, espèce, échelle, angle)
	for k in o:
		if k == "voiture": continue
		var l: PackedFloat32Array = o[k]; var xs: Array[Transform3D] = []; var e := ESPECES.find(k)
		for i in range(0, l.size(), 6):
			xs.append(Transform3D(Basis(Vector3.UP, l[i + 3]).scaled(Vector3.ONE * l[i + 4]), Vector3(l[i], l[i + 1], l[i + 2])))
			if e >= 0: loin.append([xs[-1].origin, e, l[i + 4], l[i + 3]])
		if e >= 0: _arbres[k] = xs; continue
		if not p.m.has(k + "_o"): continue
		var r := 135.0 if k in GRANDS else (45.0 if k in ["plaque", "potelet"] else 82.0)
		var t := {"x": xs, "c": _cases(xs), "r": r, "o": _multi(p.m[k + "_o"], sec.mats.detail, 220, k in OMBRES), "a": _multi(p.m[k + "_a"], sec.mats.ajoure, 220, false) if p.m.has(k + "_a") else null}
		_t[k] = t; _ordre.append(k)
		if AMPOULES.has(k): for x in xs: for q in AMPOULES[k][0]: _bulbes.append([x * q, AMPOULES[k][1], AMPOULES[k][2]])
	var f: PackedFloat32Array = d.foret
	for i in range(0, f.size(), 6):
		var e := int(f[i + 3]); var k := ESPECES[e]; var x := Transform3D(Basis(Vector3.UP, f[i + 5]).scaled(Vector3.ONE * f[i + 4]), Vector3(f[i], f[i + 1], f[i + 2])); loin.append([x.origin, e, f[i + 4], f[i + 5]]); _arbres[k].append(x)
	for k in _arbres: _t[k] = {"x": _arbres[k], "c": _cases(_arbres[k]), "r": 54.0, "o": _multi(pa.m[k], sec.mats.arbre, 150, true), "a": null}; _ordre.append(k)
	_silhouettes(loin, sec, d.arbres_dim)
	_collisions(o)
	_proj = d.get("projecteurs", []); _halos(sec)
	for q in d.mobilier.feux: _feux.append([Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[0], q[1], q[2])), int(q[4]), int(q[5]), d.graphe.aretes[int(q[4])].a if int(q[5]) == 0 else d.graphe.aretes[int(q[4])].b])
	var qm := QuadMesh.new(); qm.size = Vector2(0.23, 0.23); var lm := _multi(qm, sec.shader_material("lentille"), 6 * 70, false); _lent = lm.multimesh
	_oiseaux(p.m.oiseau_o, sec.mats.oiseau)
	var rq := QuadMesh.new(); rq.size = Vector2(1, 1); _pluie = _multi(rq, sec.mats.pluie, 1500, false); _pluie.multimesh.visible_instance_count = 1500
	for i in 1500: _pluie.multimesh.set_instance_transform(i, Transform3D())
	_pluie.visible = false
	for i in 5: var l := OmniLight3D.new(); l.omni_range = 11.0; l.light_cull_mask = 1; l.light_energy = 0.0; l.visible = false; add_child(l); _omnis.append(l)
	for i in 4: var l := OmniLight3D.new(); l.light_energy = 0.0; l.visible = false; l.omni_attenuation = 0.7; add_child(l); _projs.append(l)

func _cases(xs: Array[Transform3D]) -> Dictionary:
	var c := {}
	for i in xs.size():
		var k := Vector2i(floori(xs[i].origin.x / CASE), floori(xs[i].origin.z / CASE))
		if not c.has(k): c[k] = PackedInt32Array()
		c[k].append(i)
	return c

func _multi(mesh: Mesh, mat: Material, n: int, ombre: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = n; mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new(); i.multimesh = mm; i.material_override = mat; i.layers = 2; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombre else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-2000, -20, -2000), Vector3(4000, 500, 4000))
	# Les places se redistribuent à chaque remplissage : interpolé, un arbre glisserait de l'une à l'autre.
	i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(i); return i

func _silhouettes(l: Array, sec: Node3D, dims: Array) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for h in 2: for q in [Vector2(-0.5, -0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]: st.set_uv2(Vector2(h, 0)); st.set_normal(Vector3.UP); st.add_vertex(Vector3(q.x, q.y, 0))
	var m := st.commit(); var v := PackedVector2Array(); for d in dims: v.append(Vector2(d[0], d[1]))
	sec.mats.arbre_loin.set_shader_parameter("dims", v)
	var par := {}
	for a in l: var k := Vector2i(floori(a[0].x / 640.0), floori(a[0].z / 640.0)); par.get_or_add(k, []).append(a)
	for k in par:
		var g: Array = par[k]; var mi := _multi(m, sec.mats.arbre_loin, g.size(), false); mi.multimesh.visible_instance_count = g.size(); mi.custom_aabb = AABB(Vector3(k.x * 640.0 - 8.0, 0, k.y * 640.0 - 8.0), Vector3(656, 280, 656))
		for i in g.size(): mi.multimesh.set_instance_transform(i, Transform3D(Basis(), g[i][0])); mi.multimesh.set_instance_custom_data(i, Color(g[i][1], g[i][2], g[i][3], 0)); mi.multimesh.set_instance_color(i, Color.WHITE)

func _collisions(o: Dictionary) -> void:
	# troncs, mâts et gros objets : couche 2, pour que la caméra ne s'y accroche pas
	var cyl := func(r: float, h: float) -> Shape3D: var c := CylinderShape3D.new(); c.radius = r; c.height = h; return c
	var bo := func(v: Vector3) -> Shape3D: var c := BoxShape3D.new(); c.size = v; return c
	var formes := {"platane": [cyl.call(0.3, 4.0), Vector3(0, 2, 0)], "tilleul": [cyl.call(0.24, 4.0), Vector3(0, 2, 0)], "jacaranda": [cyl.call(0.24, 4.0), Vector3(0, 2, 0)], "olivier": [cyl.call(0.24, 3.0), Vector3(0, 1.5, 0)], "pin": [cyl.call(0.26, 6.0), Vector3(0, 3, 0)], "palmier": [cyl.call(0.24, 7.0), Vector3(0, 3.5, 0)],
		"lampadaire": [cyl.call(0.12, 8.0), Vector3(0, 4, 0)], "lampadaire2": [cyl.call(0.12, 7.0), Vector3(0, 3.5, 0)], "lanterne": [cyl.call(0.12, 4.0), Vector3(0, 2, 0)], "lanterne2": [cyl.call(0.14, 4.0), Vector3(0, 2, 0)], "feu": [cyl.call(0.1, 3.6), Vector3(0, 1.8, 0)],
		"banc": [bo.call(Vector3(1.7, 0.44, 0.5)), Vector3(0, 0.22, 0.1)], "corbeille": [cyl.call(0.25, 0.9), Vector3(0, 0.45, 0)], "coffret1": [bo.call(Vector3(0.95, 1.2, 0.42)), Vector3(0, 0.6, 0)], "coffret2": [bo.call(Vector3(0.6, 1.44, 0.35)), Vector3(0, 0.72, 0)], "bouche_incendie": [cyl.call(0.16, 0.77), Vector3(0, 0.38, 0)],
		"jardiniere": [bo.call(Vector3(0.66, 0.68, 1.66)), Vector3(0, 0.34, 0)], "horodateur": [bo.call(Vector3(0.24, 1.4, 0.22)), Vector3(0, 0.7, 0)], "abribus": [bo.call(Vector3(3.5, 2.6, 0.12)), Vector3(0, 1.3, -0.62)], "scooter": [bo.call(Vector3(1.8, 1.0, 0.45)), Vector3(0, 0.5, 0)], "potelet": [cyl.call(0.055, 1.0), Vector3(0, 0.5, 0)]}
	for i in range(8, 16): formes["mupi%d" % i] = [bo.call(Vector3(0.22, 2.45, 1.34)), Vector3(0, 1.22, 0)]
	for i in 3: formes["terrasse%d" % i] = [bo.call(Vector3(0.7, 0.75, 0.7)), Vector3(0, 0.37, 0)]
	var corps := {}
	for k in o:
		if not formes.has(k): continue
		var l: PackedFloat32Array = o[k]; var fo: Array = formes[k]
		for i in range(0, l.size(), 6):
			var c := Vector2i(floori(l[i] / 128.0), floori(l[i + 2] / 128.0))
			if not corps.has(c): var b := StaticBody3D.new(); b.collision_layer = 2; b.collision_mask = 0; add_child(b); corps[c] = b
			var id: int = corps[c].create_shape_owner(corps[c]); corps[c].shape_owner_set_transform(id, Transform3D(Basis(Vector3.UP, l[i + 3]), Vector3(l[i], l[i + 1], l[i + 2])) * Transform3D(Basis(), fo[1])); corps[c].shape_owner_add_shape(id, fo[0])

func _halos(sec: Node3D) -> void:
	var np := _bulbes.size()
	for q: Array in _proj: _bulbes.append([Vector3(q[0], q[1], q[2]), Color(q[3], q[4], q[5]), q[6]])
	var q := QuadMesh.new(); q.size = Vector2(2, 2); var mi := _multi(q, sec.mats.halo, _bulbes.size(), false); mi.multimesh.visible_instance_count = _bulbes.size()
	for i in _bulbes.size():
		var b: Array = _bulbes[i]; mi.multimesh.set_instance_transform(i, Transform3D(Basis(), b[0])); mi.multimesh.set_instance_color(i, b[1]); mi.multimesh.set_instance_custom_data(i, Color(1.0 + b[2] * 0.35, 0.0, 0.55 * b[2], 0)); if i < np: _bcases.get_or_add(Vector2i(floori(b[0].x / 24.0), floori(b[0].z / 24.0)), []).append(b)

func _oiseaux(m: Mesh, mat: Material) -> void:
	var c := [Vector3(560, 44, 480), Vector3(-60, 30, 540), Vector3(-420, 32, 420), Vector3(-700, 46, 90), Vector3(-280, 40, 170), Vector3(20, 48, 330), Vector3(-1140, 40, 560), Vector3(180, 70, -60)]; var mi := _multi(m, mat, c.size() * 9, false); mi.multimesh.visible_instance_count = c.size() * 9
	for i in c.size() * 9:
		var o: Vector3 = c[i / 9] + Vector3(randf_range(-26, 26), randf_range(-9, 12), randf_range(-26, 26)); mi.multimesh.set_instance_transform(i, Transform3D(Basis(), o)); mi.multimesh.set_instance_color(i, Color.WHITE); mi.multimesh.set_instance_custom_data(i, Color(randf_range(14, 46), randf_range(6.5, 10.0) * (1 if i % 5 else -1), randf() * TAU, randf_range(2, 6)))

func _remplir(k: String, p: Vector3) -> void:
	var t: Dictionary = _t[k]; var r: float = t.r * portee; var n := 0; var mm: MultiMesh = t.o.multimesh; var ma: MultiMesh = t.a.multimesh if t.a else null
	var q := p; var coupe := not k in ESPECES and vue != Vector3.ZERO
	if k in ESPECES: r = PASSAGE.y * _pres + 7.0      # la distance se mesure depuis la caméra, quelques mètres derrière le héros
	for x in range(floori((q.x - r) / CASE), floori((q.x + r) / CASE) + 1):
		for z in range(floori((q.z - r) / CASE), floori((q.z + r) / CASE) + 1):
			for i in t.c.get(Vector2i(x, z), PackedInt32Array()):
				var tr: Transform3D = t.x[i]
				var e := tr.origin - p; var d2 := e.length_squared()
				if n >= mm.instance_count or d2 > r * r or (coupe and d2 > 1200.0 and e.x * vue.x + e.z * vue.z < 0.12 * sqrt(d2)): continue
				mm.set_instance_transform(n, tr); mm.set_instance_color(n, Color.WHITE)
				if ma: ma.set_instance_transform(n, tr); ma.set_instance_color(n, Color.WHITE)
				n += 1
	mm.visible_instance_count = n; t.o.visible = n > 0
	if ma: ma.visible_instance_count = n; t.a.visible = n > 0

func update(p: Vector3, vel: Vector3, dt: float, nuit: float, wet: float, now := false) -> void:
	focus = p; var q := p + vel * 0.4
	if absf(_pres - _sec.serrage) > 0.012 or now:
		_pres = _sec.serrage
		for m: ShaderMaterial in [_sec.mats.arbre, _sec.mats.arbre_loin]: m.set_shader_parameter(&"passage", PASSAGE * _pres)
		for k in ESPECES: _vu.erase(k)
	if now: for k in _ordre: _remplir(k, q); _vu[k] = q
	for _j in 4:
		_i = (_i + 1) % _ordre.size(); var k: String = _ordre[_i]
		if _vu.get(k, Vector3.INF).distance_squared_to(q) > (9.0 if k in ESPECES else 36.0) or (vue.dot(_cap.get(k, Vector3.ZERO)) < 0.94 and not k in ESPECES): _remplir(k, q); _vu[k] = q; _cap[k] = vue
	_lent_t -= dt
	if _lent_t <= 0.0 or now: _lent_t = 0.25; _lentilles(p)
	_pluie.visible = wet > 0.04
	_omni_t -= dt
	if _omni_t <= 0.0 or now: _omni_t = 0.2; _proches(p, nuit)

func _lentilles(p: Vector3) -> void:
	var n := 0
	for f in _feux:
		var x: Transform3D = f[0]
		if x.origin.distance_squared_to(p) > 190.0 * 190.0 or n > 6 * 69: continue
		var e: int = trafic.feu(f[3], f[1], f[2])
		for h in 2:
			var c := Vector3(0, 2.45, -0.264) if h == 0 else Vector3(1.9, 3.5, -0.204)
			for i in 3:
				var on := (e == 0 and i == 0) or (e == 1 and i == 1) or (e == 2 and i == 2); var col: Color = [Color(0.05, 1.0, 0.45), Color(1.0, 0.55, 0.04), Color(1.0, 0.06, 0.03)][i]; col.a = 1.0 if on else 0.0
				_lent.set_instance_transform(n, x * Transform3D(Basis(Vector3.UP, PI), c + Vector3(0, 0.145 + i * 0.29, 0))); _lent.set_instance_color(n, col); n += 1
	_lent.visible_instance_count = n

func _proches(p: Vector3, nuit: float) -> void:
	# quelques vraies lumières pour les personnages ; la ville est déjà éclairée par la carte des lampes
	if nuit < 0.05: for l in _omnis + _projs: l.visible = false
	if nuit < 0.05: return
	var l := []; var k := Vector2i(floori(p.x / 24.0), floori(p.z / 24.0))
	for x in range(-1, 2): for z in range(-1, 2): for b in _bcases.get(k + Vector2i(x, z), []): l.append([b[0].distance_squared_to(p), b])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in _omnis.size():
		_omnis[i].visible = i < l.size()
		if i < l.size(): _omnis[i].global_position = l[i][1][0] + Vector3.DOWN * 0.4; _omnis[i].light_color = l[i][1][1]; _omnis[i].light_energy = 1.1 * nuit * l[i][1][2]; _omnis[i].omni_range = 13.0
	var pr := []
	for q: Array in _proj:
		if q[8] <= 0.0: continue
		var d := Vector3(q[0], q[1], q[2]).distance_to(p)
		if d < q[8] + 6.0: pr.append([d, q])
	pr.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in _projs.size():
		var o := _projs[i]; o.visible = i < pr.size()
		if i < pr.size(): var q: Array = pr[i][1]; o.global_position = Vector3(q[0], q[1], q[2]); o.light_color = Color(q[3], q[4], q[5]); o.light_energy = q[7] * nuit * (0.45 if q[10] > 0.5 else 1.0); o.omni_range = q[8]; o.light_cull_mask = 3 if q[9] > 0.5 else 1
