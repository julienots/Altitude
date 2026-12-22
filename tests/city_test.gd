extends Node
## Contrôle de Port Azur : godot --headless --fixed-fps 60 --script tests/run.gd -- res://tests/city_test.gd
const LIEUX := ["appartement_noe", "labo_helion", "tour_helion_toit", "tour_helion_parvis", "caserne", "hopital", "commissariat", "banque", "port_grues", "entrepot", "pont_milieu", "parc_kiosque", "place_centrale", "metro_entree", "stade_toit", "phare", "villa_quai", "chantier"]
var city: City
var echecs := 0
var sp: PhysicsDirectSpaceState3D

func _ready() -> void: run.call_deferred()
func ok(c: bool, nom: String, detail := "") -> void:
	print(("  ok   " if c else "ÉCHEC  ") + nom + ("  " + detail if detail != "" else ""))
	if not c: echecs += 1
func rayon(a: Vector3, b: Vector3, m := 1) -> Dictionary: return sp.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, m))

func run() -> void:
	seed(7); var t := Time.get_ticks_msec(); city = City.new(); add_child(city); Game.city = city; await city.setup(); city.day_minutes = 0.0
	print("chargement %d ms" % (Time.get_ticks_msec() - t))
	for i in 3: await get_tree().physics_frame
	sp = city.get_world_3d().direct_space_state
	sols(); lieux(); await aires(); immeubles(); coplanaires(); api(); await voitures(); circulation()
	print("RÉSULTAT ville : %s (%d échec)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs]); get_tree().quit(0 if echecs == 0 else 1)

func sols() -> void:
	var trous := []; var n := 0
	for i in 1000:
		var c: Dictionary = city.trafic.chemins.pick_random(); var p: Vector3 = c.p[randi() % c.p.size()]; n += 1; var r := rayon(p + Vector3.UP * 2.5, p + Vector3.DOWN * 3.0)
		if r.is_empty() or absf(r.position.y - p.y) > 0.35: trous.append(["voie", p.snapped(Vector3.ONE * 0.1), r.get("position", Vector3.ZERO).y])
	for i in 1000:
		var p: Vector3 = city.reseau.nodes[randi() % city.reseau.nodes.size()]; n += 1; var r := rayon(p + Vector3.UP * 1.7, p + Vector3.DOWN * 3.0)
		if r.is_empty() or absf(r.position.y - p.y) > 0.45: trous.append(["trottoir", p.snapped(Vector3.ONE * 0.1), r.get("position", Vector3.ZERO).y])
	ok(trous.is_empty(), "sol continu sous %d points de rue" % n, "%d écarts %s" % [trous.size(), str(trous.slice(0, 6))] if trous else "")

func lieux() -> void:
	var cap := CapsuleShape3D.new(); cap.radius = 0.32; cap.height = 1.7
	for id in LIEUX:
		if not city.data.lieux.has(id): ok(false, "lieu " + id, "absent"); continue
		var p: Vector3 = city.place(id).origin; var r := rayon(p + Vector3.UP * 0.6, p + Vector3.DOWN * 1.2); var q := PhysicsShapeQueryParameters3D.new(); q.shape = cap; q.transform.origin = p + Vector3.UP * 1.0; q.collision_mask = 1
		var libre := sp.intersect_shape(q, 1).is_empty(); var d: float = city.reseau.nodes[city.reseau.proche(p, 80.0)].distance_to(p); var haut: bool = id in ["tour_helion_toit", "stade_toit", "pont_milieu", "phare", "villa_quai", "port_grues"]
		ok(not r.is_empty() and libre and (haut or d < 60.0), "lieu " + id, "%s sol %s libre %s trottoir %.0f m" % [p.snapped(Vector3.ONE * 0.1), "%.2f" % (r.position.y - p.y) if r else "AUCUN", libre, d])
	var s := city.spawn_point; var devant := rayon(s.origin + Vector3.UP, s.origin + Vector3.UP - s.basis.z * 22.0, 1 | 2 | 32)
	ok(devant.is_empty() and not rayon(s.origin + Vector3.UP, s.origin + Vector3.DOWN * 1.5).is_empty(), "départ dégagé sur 22 m", str(devant.get("position", "")))

func _poly(h: Dictionary) -> PackedVector2Array:
	var o := PackedVector2Array()
	if h.has("b"):
		var q: Array = h.b; for s in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: o.append(Vector2(q[0], q[2]) + Vector2(s[0] * q[3] * 0.5, s[1] * q[5] * 0.5).rotated(q[6]))
	else: for v in h.c: o.append(Vector2(v[0], v[1]))
	return o
func _aire(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size(): a += p[i].cross(p[(i + 1) % p.size()])
	return absf(a) * 0.5

func aires() -> void:
	# aire de jeu de chaque lieu : x de -14 à 14 m, z de 0 à 26 m dans son repère (disque de 10 m sur les toits), libre de 0,3 à 2 m du sol
	# le pont, large de 21 m, n'est contrôlé que sur son trottoir
	var b := BoxShape3D.new(); b.size = Vector3(0.95, 1.7, 0.95)
	for id in city.data.lieux:
		var t := city.place(StringName(id)); var toit: bool = "toit" in id; var pris := {}; var vide := 0; var n := 0
		city.decor.update(t * Vector3(0, 0, 13), Vector3.ZERO, 0.0, 0.0, 0.0, true); await get_tree().physics_frame; await get_tree().physics_frame
		for i in range(-14, 14):
			for j in range(-10 if toit else 0, 10 if toit else 26):
				var l := Vector3(i + 0.5, 0, j + 0.5)
				if toit and l.length() > 10.0: continue
				if id == "pont_milieu" and (absf(l.x) > 1.0 or l.z > 1.0): continue
				var p := t * l; var r := rayon(p + Vector3.UP * 2.6, p + Vector3.DOWN * 5.0); n += 1
				if r.is_empty(): vide += 1; continue
				var q := PhysicsShapeQueryParameters3D.new(); q.shape = b; q.transform = Transform3D(t.basis, r.position + Vector3.UP * 1.17); q.collision_mask = 3
				for c in sp.intersect_shape(q, 2): pris[l] = c.collider.name
		ok(pris.is_empty() and vide == 0, "aire de jeu libre : %s" % id, "%d cases occupées, %d sans sol sur %d %s" % [pris.size(), vide, n, str(pris).left(180)] if pris or vide else "%d cases" % n)

func immeubles() -> void:
	var l: Array = city.data.batiments; var croise := []; var flotte := []
	for i in l.size():
		var b: Dictionary = l[i]; var bas := INF; var coin := Vector2.ZERO
		for h in b.hulls:
			var y: float = h.b[1] - h.b[4] * 0.5 if h.has("b") else h.y0
			if y < bas: bas = y; coin = _poly(h)[0]
		var r := rayon(Vector3(coin.x, bas + 0.6, coin.y), Vector3(coin.x, bas - 40.0, coin.y)); var c := Vector2(b.x, b.z); var dehors := coin + (coin - c).normalized() * 0.7
		r = rayon(Vector3(dehors.x, maxf(bas + 3.0, b.y + 1.5), dehors.y), Vector3(dehors.x, bas - 40.0, dehors.y))
		if r and r.position.y < bas - 0.35 and not String(b.nom).begins_with("Porte-conteneurs"): flotte.append([int(b.id), b.nom, Vector2(b.x, b.z), snappedf(bas - r.position.y, 0.1)])
		for j in range(i + 1, l.size()):
			var e: Dictionary = l[j]
			if absf(b.x - e.x) > b.r + e.r or absf(b.z - e.z) > b.r + e.r: continue
			for h in b.hulls:
				for k in e.hulls:
					var y0: float = maxf(h.b[1] - h.b[4] * 0.5 if h.has("b") else h.y0, k.b[1] - k.b[4] * 0.5 if k.has("b") else k.y0); var y1: float = minf(h.b[1] + h.b[4] * 0.5 if h.has("b") else h.y1, k.b[1] + k.b[4] * 0.5 if k.has("b") else k.y1)
					if y1 - y0 < 0.3: continue
					var a := 0.0
					for q in Geometry2D.intersect_polygons(_poly(h), _poly(k)): a += _aire(q)
					if a > 1.0: croise.append([int(b.id), b.nom, int(e.id), e.nom, snappedf(a, 0.1), Vector2(b.x, b.z)])
	ok(croise.is_empty(), "%d immeubles sans recouvrement" % l.size(), "%d %s" % [croise.size(), str(croise.slice(0, 8))] if croise else "")
	var publics := []; var fautes := []
	for b in l:
		if b.has("public"): publics.append(b.nom); if b.public[0] > 0 or b.public[1] > 0: fautes.append([b.nom, b.public])
	ok(publics.size() == 4 and fautes.is_empty(), "aucun commerce sous une façade publique", "%s %s" % [publics, fautes])
	ok(flotte.is_empty(), "aucun immeuble flottant", "%d %s" % [flotte.size(), str(flotte.slice(0, 8))] if flotte else "")

func coplanaires() -> void:
	# triangles de même plan (à 1 mm) et de même orientation qui se recouvrent, dans les masses et les sols de quelques secteurs
	var tot := 0; var faux := []; var cles: Array = city.sectors._masses.keys(); cles.shuffle()
	for c in cles.slice(0, 200 if OS.has_environment("VILLE_TOUT") else 14):
		var par := {}
		for cle in city.sectors._masses[c]:
			var n: MeshInstance3D = city.sectors._masses[c][cle]
			var a: Array = n.mesh.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var t: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var cu: PackedByteArray = a[Mesh.ARRAY_CUSTOM0]; var co: PackedColorArray = a[Mesh.ARRAY_COLOR]
			for i in range(0, t.size(), 3):
				var p := [v[t[i]] + n.position, v[t[i + 1]] + n.position, v[t[i + 2]] + n.position]; var nn: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
				if nn.length() < 0.02: continue
				nn = nn.normalized(); var m: Vector3 = (p[0] + p[1] + p[2]) / 3.0; tot += 1; par.get_or_add([(nn * 200.0).round(), roundi(nn.dot(p[0]) * 400.0), (m / 6.0).round()], []).append([p, nn, cle, [cu[t[i] * 4], co[t[i]].to_rgba32() >> 8]])
		for l in par.values():
			for i in l.size():
				for j in range(i + 1, l.size()):
					if l[i][3] == l[j][3]: continue      # même matière et même teinte : le recouvrement ne peut pas scintiller
					if absf(l[i][1].dot(l[j][0][0] - l[i][0][0])) > 0.004: continue      # distance réelle, sans bras de levier depuis l'origine
					var nn: Vector3 = l[i][1]; var ex := nn.cross(Vector3.UP if absf(nn.y) < 0.9 else Vector3.RIGHT).normalized(); var ey := nn.cross(ex); var A := PackedVector2Array(); var B := PackedVector2Array()
					for q in l[i][0]: A.append(Vector2(q.dot(ex), q.dot(ey)))
					for q in l[j][0]: B.append(Vector2(q.dot(ex), q.dot(ey)))
					var s := 0.0
					for q in Geometry2D.intersect_polygons(A, B): s += _aire(q)
					if s > 0.10: faux.append([c, l[i][2], l[j][2], nn.snapped(Vector3.ONE * 0.1), l[i][0][0].snapped(Vector3.ONE * 0.1), snappedf(s, 0.01)])
	if OS.has_environment("VILLE_TOUT"):
		var par := {}
		for f in faux: var k := str([f[1], f[2], f[3], snappedf(f[4].y, 1.0)]); par[k] = [par.get(k, [0])[0] + 1, f[0], f[4], f[5]]
		for k in par: print("   ", k, " ", par[k])
	ok(faux.is_empty(), "aucune face coplanaire sur %d triangles" % tot, "%d %s" % [faux.size(), str(faux.slice(0, 8))] if faux else "")

func api() -> void:
	ok(city.street_name(Vector3(-10, 6, -100)) == "Avenue du Nord", "nom de rue", city.street_name(Vector3(-10, 6, -100))); ok(city.district(Vector3(200, 6, -60)) == "Quartier Hélion", "quartier", city.district(Vector3(200, 6, -60)))
	ok(city.surface(Vector3(-10, 6, -100)) == &"asphalte", "surface chaussée", city.surface(Vector3(-10, 6, -100))); ok(city.surface(Vector3(-250, 6, 100)) in [&"herbe", &"gravier"], "surface parc", city.surface(Vector3(-250, 6, 100))); ok(city.surface(Vector3(0, 0, 700)) == &"eau", "surface mer")
	var p := city.random_street_point(Vector3(100, 6, 100), 20.0, 60.0); var d := Vector2(p.x - 100, p.z - 100).length(); ok(d >= 19.9 and d <= 60.1 and city.surface(p) != &"asphalte", "point de trottoir", "%s à %.0f m" % [p, d])
	var a := city.place(&"commissariat").origin if city.data.lieux.has("commissariat") else Vector3(60, 6, 60); var c := city.path_on_sidewalks(a, city.place(&"hopital").origin); var murs := 0
	for i in c.size() - 1: if rayon(c[i] + Vector3.UP, c[i + 1] + Vector3.UP): murs += 1
	ok(c.size() > 5 and murs <= 1, "chemin piéton vers l'hôpital", "%d points, %d mur" % [c.size(), murs]); ok(city.path_on_roads(a, Vector3(560, 6, 200)).size() > 20, "itinéraire routier")
	ok(city.map_texture() != null and city.world_to_map(Vector3(-1280, 0, -1120)) == Vector2.ZERO, "carte"); ok(absf(city.floor_height(Vector3(0, 8, 60)) - 6.0) < 0.4, "hauteur du sol", str(city.floor_height(Vector3(0, 8, 60))))
	city.set_time(22.0); ok(absf(city.time_of_day - 22.0) < 0.01, "heure"); city.set_weather(&"pluie", 0.0); ok(city.weather == &"pluie" and city.sky.wet > 0.9, "météo"); city.set_weather(&"clair", 0.0); city.set_time(14.0)

func voitures() -> void:
	var t := city.trafic; for i in 40: city.update_focus(Vector3(-4, 6.2, -62), Vector3.ZERO); await get_tree().physics_frame
	var v: RigidBody3D = null
	for c in t._corps: if c.auto and c.auto.etat == 1: v = c; break
	ok(v != null, "voiture garée physique proche")
	if v == null: return
	var p := v.global_position; v.take_hit(Hit.make(40.0, &"slam", Vector3(1, 0.2, 0), p + Vector3(0, 0.6, 0), 12.0, null, true)); for i in 40: await get_tree().physics_frame
	ok(v.is_in_group(&"breakables") and v.collision_layer == 32 and not v.freeze and v.global_position.distance_to(p) > 0.5 and v.auto.degats > 0.1, "coup : bosse et projection", "%.1f m, dégâts %.2f" % [v.global_position.distance_to(p), v.auto.degats])
	v.grab(true); ok(v.held and not v.freeze, "télékinésie"); v.grab(false); v.take_hit(Hit.make(400.0, &"explosion", Vector3.UP, v.global_position, 4.0, null, true)); for i in 240: await get_tree().physics_frame
	ok(v.auto == null or v.auto.brule, "explosion à la destruction"); city.update_focus(Vector3(400, 6, -300), Vector3.ZERO)

func _coins(a) -> PackedVector2Array:
	var d: Dictionary = city.trafic.dims[a.modele]; var o := PackedVector2Array()
	for s in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: var q: Vector3 = a.xf * Vector3(s[0] * (d.W * 0.5 - 0.04), 0, s[1] * (d.L * 0.5 - 0.05)); o.append(Vector2(q.x, q.z))
	return o

func circulation() -> void:
	var t := city.trafic; var g := city.passants
	for lieu in [Vector3(0, 6, 0), Vector3(250, 6, -60), Vector3(420, 6, 180), Vector3(-260, 6, -200)]:
		for a in t.autos.duplicate(): t.retirer(a)
		for q in g.gens.duplicate(): g.retirer(q)
		t.focus = lieu; t.cible = 54; t.remplir(lieu); g.focus = lieu; g.cible = 84; g.remplir(lieu); g._mm.visible_instance_count = 0; t.obstacles = []
		var chocs := {}; var bloque := 0.0; var pis: Variant = null; var murs := {}; var pieds := {}; var dist := 0.0; var ms := Time.get_ticks_usec(); var tp := 0
		for i in 7200:
			t.pas(1.0 / 60.0); g._physics_process(1.0 / 60.0)
			for a in t.autos: dist += a.v / 60.0
			if i % 12: continue
			tp -= Time.get_ticks_usec(); var gr := {}
			for a in t.autos:
				if a.bloque > bloque: bloque = a.bloque; pis = a
				gr.get_or_add(Vector2i((a.xf.origin / 14.0).floor().x, (a.xf.origin / 14.0).floor().z), []).append(a)
			for k in gr:
				for x in range(0, 2): for z in range(-1 if x else 0, 2):
					for a in gr[k]: for b in gr.get(k + Vector2i(x, z), []):
						if a == b or a.xf.origin.distance_squared_to(b.xf.origin) > 150.0 or absf(a.xf.origin.y - b.xf.origin.y) > 2.0: continue
						if not Geometry2D.intersect_polygons(_coins(a), _coins(b)).is_empty(): chocs[[a, b]] = [i / 60, a.modele, b.modele, a.xf.origin.snapped(Vector3.ONE), t.chemins[a.voie].n, t.chemins[a.voie].g, t.chemins[b.voie].g]
			for q in g.gens:
				var pq := PhysicsPointQueryParameters3D.new(); pq.position = q.pos + Vector3.UP * 0.9; pq.collision_mask = 1
				if sp.intersect_point(pq, 1): murs[q] = q.pos.snapped(Vector3.ONE * 0.1)
				for a in t.autos: if a.v > 0.5 and a.xf.origin.distance_squared_to(q.pos) < 30.0 and Geometry2D.is_point_in_polygon(Vector2(q.pos.x, q.pos.z), _coins(a)): pieds[q] = [i / 60, q.pos.snapped(Vector3.ONE * 0.1), q.etat, q.passage]
			tp += Time.get_ticks_usec()
		var cout := (Time.get_ticks_usec() - ms - tp) / 7200.0; var nom := "%s, 120 s" % city.district(lieu)
		ok(chocs.is_empty(), nom + " : %d voitures sans collision" % t.autos.size(), "%d %s" % [chocs.size(), str(chocs.values().slice(0, 4))] if chocs else "vitesse moyenne %.1f m/s, coût %.0f µs par pas" % [dist / 120.0 / maxf(t.autos.size(), 1), cout])
		ok(bloque < 60.0, nom + " : aucun blocage", "attente la plus longue %.0f s%s" % [bloque, "" if bloque < 60.0 else " %s %s voie %s vers %s" % [pis.modele, pis.xf.origin.snapped(Vector3.ONE), pis.voie, t.chemins[pis.voie].n]])
		ok(murs.is_empty(), nom + " : %d passants hors des murs" % g.gens.size(), str(murs.values().slice(0, 5)) if murs else ""); ok(pieds.is_empty(), nom + " : aucun passant renversé", str(pieds.values().slice(0, 5)) if pieds else "")
