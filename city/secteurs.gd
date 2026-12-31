extends Node3D
## Affichage par secteurs : masse toujours présente, détail chargé en tâche de fond autour du joueur, fondu tramé entre les deux.
const CELL := 128.0
const Paquet := preload("res://city/paquet.gd")
var mats := {}                 # nom -> ShaderMaterial
var info: Array = []           # fiches des bâtiments
var origin := {}               # secteur -> infos de chargement
var detail_radius := 85.0
var serrage := 1.0             # 0,55 à 1 : resserre le détail quand la vue ou la cadence le demande (core/frame_budget.gd)
var portee_ombre := 78.0
var fade: Array[Dictionary] = []
var _vis := Image.create(64, 64, false, Image.FORMAT_R8)
var _vis_tex: ImageTexture
var _by_sector := {}           # clé -> indices
var _sector := {}              # clé -> {state, res, nodes}
var _shown := {}               # indice bâtiment -> {n: Array, f: float, dir: float}
var _masses := {}
var _wait := 0.0
var _focus := Vector3.INF
signal progress(r: float)

func shader_material(path: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://city/shaders/%s.gdshader" % path)
	for k in params: m.set_shader_parameter(k, params[k])
	return m

func setup(teintes: PackedVector3Array) -> void:
	_vis.fill(Color.WHITE); _vis_tex = ImageTexture.create_from_image(_vis)
	var mc := load("res://city/tex/materiaux_c.webp"); var mn := load("res://city/tex/materiaux_n.webp")
	var b := {"mat_c": mc, "mat_n": mn, "tuile_c": load("res://city/tex/tuiles_c.png"), "tuile_n": load("res://city/tex/tuiles_n.png"), "pieces": load("res://city/tex/pieces.webp"), "visible_l1": _vis_tex, "teintes": teintes}
	mats.detail = shader_material("batiment", b); mats.masse = shader_material("batiment", b); mats.masse.set_shader_parameter("masse", true)
	var p := {"planche": load("res://city/tex/planches.png"), "visible_l1": _vis_tex}
	mats.ajoure = shader_material("ajoure", p); mats.ajoure_masse = shader_material("ajoure", p); mats.ajoure_masse.set_shader_parameter("masse", true)
	mats.sol = shader_material("sol", {"mat_c": mc, "mat_n": mn}); mats.sol.set_meta(&"temps", true)
	mats.relief = shader_material("relief", {"mat_c": mc, "mat_n": mn}); mats.ombre = shader_material("ombre_portee")
	mats.voiture = shader_material("voiture"); mats.tache = shader_material("tache"); mats.arbre = shader_material("arbre", {"feuillage": load("res://city/tex/feuillage.png")}); mats.arbre_loin = shader_material("arbre_loin", {"atlas": load("res://city/tex/arbres_loin.png")})
	mats.halo = shader_material("halo"); mats.oiseau = shader_material("oiseau"); mats.foule = shader_material("foule"); mats.pluie = shader_material("pluie")
	for k in ["arbre", "oiseau", "foule", "pluie"]: mats[k].set_meta(&"temps", true)

func common(monde: Texture2D, lampes: Texture2D, ombre: Texture2D) -> Array[ShaderMaterial]:
	var l: Array[ShaderMaterial] = []
	for k in mats:
		var m: ShaderMaterial = mats[k]; m.set_shader_parameter(&"carte_monde", monde); m.set_shader_parameter(&"carte_lampes", lampes); m.set_shader_parameter(&"carte_ombre", ombre); m.set_shader_parameter(&"ombre_debut", portee_ombre * 0.62); m.set_shader_parameter(&"ombre_fin", portee_ombre * 0.92); m.set_shader_parameter(&"passage", Vector2(42.0, 50.0)); l.append(m)
	return l

func _mesh(parent: Node, mesh: Mesh, mat: Material, pos: Vector3, shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = mat; i.position = pos; i.layers = 2; i.cast_shadow = shadow; parent.add_child(i); return i

signal _image                  # une image passée ; signal interne : l'attente disparaît avec le nœud s'il est détruit
var _attendus := []            # chemins demandés et pas encore récupérés

func _process(_dt: float) -> void: _image.emit()

func _exit_tree() -> void:
	# rien ne doit survivre au nœud : ni tâche de fond, ni ressource en cours, ni maillage libéré après le moteur de rendu
	for key in _sector:
		var s: Dictionary = _sector[key]
		if s.state == 4: WorkerThreadPool.wait_for_task_completion(s.task)
		elif s.state == 1: _attendus.append(s.path)
	for path in _attendus:
		if ResourceLoader.load_threaded_get_status(path) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]: ResourceLoader.load_threaded_get(path)
	for i in _shown: for n in _shown[i].n: if is_instance_valid(n): n.queue_free()
	_attendus.clear(); _sector.clear(); _shown.clear(); _masses.clear()

func load_base(files: PackedStringArray) -> void:
	for f in files: ResourceLoader.load_threaded_request("res://city/data/" + f); _attendus.append("res://city/data/" + f)
	var n := 0
	for f in files:
		var path := "res://city/data/" + f
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: await _image
		var r: Resource = ResourceLoader.load_threaded_get(path); _attendus.erase(path)
		if r: _add_base(f.get_basename().trim_prefix("base_"), Paquet.lire(r))
		n += 1; progress.emit(float(n) / files.size())
	set_process(false)
	for i in info.size():
		var s: String = info[i].s
		if not _by_sector.has(s): _by_sector[s] = []
		_by_sector[s].append(i)

func _add_base(key: String, r: Dictionary) -> void:
	var m: Dictionary = r.m; var o: Dictionary = r.o; var d := {}
	if m.has("sol"): d.sol = _mesh(self, m.sol, mats.sol, o.sol)
	if m.has("solp"): d.solp = _mesh(self, m.solp, mats.sol, o.solp); d.solp.visibility_range_end = 260.0
	if m.has("mp"): d.mp = _mesh(self, m.mp, mats.masse, o.mp); d.mp.visibility_range_end = 360.0
	if m.has("m"):
		d.m = _mesh(self, m.m, mats.masse, o.m)
		_mesh(self, m.m, mats.ombre, o.m, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY).visibility_range_end = 210.0
	if m.has("ma"): d.ma = _mesh(self, m.ma, mats.ajoure_masse, o.ma); d.ma.visibility_range_end = 320.0
	_masses[key] = d

## Bordures, marquages et corniches lointains : une avenue qui ouvre sur toute la ville en montre des centaines de milliers de triangles.
const PORTEES := {"solp": 260.0, "mp": 360.0, "ma": 320.0}
var _serre := 1.0
func _porter_loin() -> void:
	if absf(_serre - serrage) < 0.04 and not (_serre != serrage and serrage in [0.55, 1.0]): return
	_serre = serrage; var k := remap(serrage, 0.55, 1.0, 0.5, 1.0)
	for m: Dictionary in _masses.values():
		for n: String in PORTEES: if m.has(n): m[n].visibility_range_end = PORTEES[n] * k

func update(p: Vector3, dt: float, now := false) -> void:
	_fade_step(dt if not now else 10.0); _porter_loin()
	_wait -= dt
	if _wait > 0.0 and not now and p.distance_squared_to(_focus) < 64.0: return
	_wait = 0.25; _focus = p
	var r2 := detail_radius * serrage
	for key in _by_sector:
		var c: PackedStringArray = key.split("_"); var cx := (int(c[0]) + 0.5) * CELL; var cz := (int(c[1]) + 0.5) * CELL
		var d := Vector2(maxf(absf(p.x - cx) - 64.0, 0), maxf(absf(p.z - cz) - 64.0, 0)).length()
		var s: Dictionary = _sector.get(key, {})
		if d < r2 + 60.0 and s.is_empty():
			var path := "res://city/data/detail_%s.res" % key
			if ResourceLoader.exists(path): ResourceLoader.load_threaded_request(path); _sector[key] = {"state": 1, "path": path}
			else: _sector[key] = {"state": 3}
		elif not s.is_empty():
			if s.state == 4 and (now or WorkerThreadPool.is_task_completed(s.task)): WorkerThreadPool.wait_for_task_completion(s.task); s.state = 2
			if s.state == 1:
				var st := ResourceLoader.load_threaded_get_status(s.path)
				if now:
					while ResourceLoader.load_threaded_get_status(s.path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: OS.delay_msec(2)
					st = ResourceLoader.THREAD_LOAD_LOADED
				if st == ResourceLoader.THREAD_LOAD_LOADED:
					var r: Resource = ResourceLoader.load_threaded_get(s.path)
					if now: s.res = Paquet.lire(r); s.state = 2
					else: s.state = 4; s.task = WorkerThreadPool.add_task(func() -> void: s.res = Paquet.lire(r))
				elif st != ResourceLoader.THREAD_LOAD_IN_PROGRESS: s.state = 3
			elif d > r2 + 190.0 and s.state == 2:
				var busy := false
				for i in _by_sector[key]: if _shown.has(i): busy = true
				if not busy: _sector.erase(key)
		s = _sector.get(key, {})
		if s.is_empty() or s.state != 2: continue
		for i in _by_sector[key]:
			var b: Dictionary = info[i]
			var dist := maxf(Vector2(p.x - b.x, p.z - b.z).length() - b.r * 0.7, 0.0) + maxf(p.y - b.top, 0.0) * 0.8 + maxf(b.y - p.y, 0.0)
			if not _shown.has(i):
				if dist < r2: _show(i, s.res)
			else: _shown[i].dir = 1.0 if dist < r2 + 14.0 else -1.0
	if now: _fade_step(10.0)

func _show(i: int, res: Dictionary) -> void:
	var m: Dictionary = res.m; var o: Dictionary = res.o; var id := str(int(info[i].id)); var l := []
	for k in [["_o", mats.detail], ["_a", mats.ajoure]]:
		if m.has(id + k[0]):
			var n := _mesh(self, m[id + k[0]], k[1], o[id + k[0]]); n.set_instance_shader_parameter(&"fondu", 0.0); l.append(n)
	_shown[i] = {"n": l, "f": 0.0, "dir": 1.0}

func _fade_step(dt: float) -> void:
	var changed := false
	for i in _shown.keys():
		var s: Dictionary = _shown[i]
		if (s.dir > 0.0 and s.f >= 1.0): continue
		s.f = clampf(s.f + s.dir * dt / 0.45, 0.0, 1.0); changed = true
		for n in s.n: n.set_instance_shader_parameter(&"fondu", s.f)
		var id := int(info[i].id); _vis.set_pixel(id % 64, id >> 6, Color(1.0 - s.f, 0, 0))
		if s.f <= 0.0:
			for n in s.n: n.queue_free()
			_shown.erase(i)
	if changed: _vis_tex.update(_vis)

func shown_count() -> int: return _shown.size()

## Occlusion : boîtes pleines, légèrement rentrées, posées dans les immeubles. Une grille par secteur.
func occlusion() -> void:
	var par := {}
	for b in info:
		if b.top - b.y < 7.0 or b.nom != "": continue
		for h in b.hulls:
			if not h.has("c") or h.y1 - h.y0 < 7.0: continue
			var c := PackedVector2Array(); for v in h.c: c.append(Vector2(v[0], v[1]))
			var g := Geometry2D.offset_polygon(c, -0.6)
			if g.is_empty() or g[0].size() < 3: continue
			var l: Array = par.get_or_add(b.s, [PackedVector3Array(), PackedInt32Array()]); var p: PackedVector2Array = g[0]; var o: int = l[0].size(); var n := p.size()
			for q in p: l[0].append(Vector3(q.x, h.y0 + 0.2, q.y)); l[0].append(Vector3(q.x, h.y1 - 0.6, q.y))
			for i in n: var j := (i + 1) % n; l[1].append_array([o + i * 2, o + j * 2, o + j * 2 + 1, o + i * 2, o + j * 2 + 1, o + i * 2 + 1])
			for i in range(1, n - 1): l[1].append_array([o + 1, o + i * 2 + 1, o + i * 2 + 3])
	for k in par:
		var a := ArrayOccluder3D.new(); a.set_arrays(par[k][0], par[k][1]); var n := OccluderInstance3D.new(); n.occluder = a; add_child(n)
