extends RefCounted
## Répond aux questions sur le plan : quartier, rue, nature du sol, chemins des piétons et des voitures.
const SOLS: Array[StringName] = [&"herbe", &"asphalte", &"beton", &"sable", &"gravier", &"metal", &"bois", &"eau"]
const CASE := 32.0
var astar := AStar3D.new()
var nodes: PackedVector3Array
var links: PackedInt32Array
var zebra := {}                  # clé de lien (a * 100000 + b) -> passage
var _rues := {}                  # case -> [arête, point]
var _aretes: Array
var _sols: PackedByteArray
var _immeubles := {}             # case -> indices
var _info: Array
var _cases := {}                 # case -> nœuds piétons

func setup(d: Dictionary) -> void:
	_sols = d.surfaces; _info = d.batiments; _aretes = d.graphe.aretes; nodes = d.reseau.pn; links = d.reseau.pl
	astar.reserve_space(nodes.size())
	for i in nodes.size(): astar.add_point(i, nodes[i]); _range(_cases, nodes[i], i)
	for i in range(0, links.size(), 3):
		astar.connect_points(links[i], links[i + 1])
		if links[i + 2] >= 0: zebra[_cle(links[i], links[i + 1])] = links[i + 2]
	for i in _aretes.size():
		var p: Array = _aretes[i].p
		for j in range(0, p.size(), 3): _range(_rues, Vector3(p[j][0], p[j][1], p[j][2]), [i, Vector2(p[j][0], p[j][2])])
	for i in _info.size(): _range(_immeubles, Vector3(_info[i].x, 0, _info[i].z), i)

func _cle(a: int, b: int) -> int: return mini(a, b) * 100000 + maxi(a, b)
func _range(d: Dictionary, p: Vector3, v) -> void:
	var k := Vector2i(floori(p.x / CASE), floori(p.z / CASE))
	if not d.has(k): d[k] = []
	d[k].append(v)
func _autour(d: Dictionary, p: Vector3, r: float) -> Array:
	var o := []; var a := Vector2i(floori((p.x - r) / CASE), floori((p.z - r) / CASE)); var b := Vector2i(floori((p.x + r) / CASE), floori((p.z + r) / CASE))
	for x in range(a.x, b.x + 1):
		for z in range(a.y, b.y + 1): if d.has(Vector2i(x, z)): o.append_array(d[Vector2i(x, z)])
	return o

func passage(a: int, b: int) -> int: return zebra.get(_cle(a, b), -1)

func district(p: Vector3) -> String:
	var x := p.x; var z := p.z
	if x < -590.0 and x > -870.0 and absf(z - 85.0) < 60.0: return "Pont des Embruns"
	if x < -700.0: return "Rive des Pins"
	if z > 500.0 and x < 340.0: return "Rade d'Azur"
	if (x > 560.0 and z > -75.0) or (x > 395.0 and z > 55.0) or (z > 300.0 and x > 340.0): return "Les Docks"
	if x > -400.0 and x < -165.0 and z > 25.0 and z < 250.0: return "Parc du Kiosque"
	if x < -90.0 and z > -500.0 and z < 8.0 and not (x > -150.0 and z > -60.0): return "La Butte"
	if z < -650.0: return "Collines d'Azur"
	if z < -440.0 or (z < -300.0 and x < 330.0 and x > -60.0) or x > 560.0: return "Les Jacarandas"
	if x > 90.0 and z < 62.0: return "Quartier Hélion"
	if (z > 262.0 and x < 330.0) or (x < -440.0 and z > 8.0): return "Front de mer"
	return "Centre"

func street_name(p: Vector3) -> String:
	if Vector2(p.x, p.z).length() < 46.0: return "Place de l'Horloge"
	var best := 44.0; var nom := ""; var q := Vector2(p.x, p.z)
	for e in _autour(_rues, p, 44.0):
		var d := q.distance_to(e[1]) - float(_aretes[e[0]].demi) * 0.5
		if d < best: best = d; nom = _aretes[e[0]].nom
	return nom if nom != "" else district(p)

func sol(p: Vector3) -> StringName:
	var x := int(p.x + 1280.0); var z := int(p.z + 1120.0)
	if x < 0 or z < 0 or x >= 2240 or z >= 2240: return &"eau" if p.y < 0.4 else &"herbe"
	return SOLS[_sols[z * 2240 + x]]

func surface(p: Vector3, ground: float) -> StringName:
	if p.y > ground + 1.6:      # façade, toit, tablier du pont
		for i in _autour(_immeubles, p, 40.0):
			var b: Dictionary = _info[i]
			if Vector2(p.x - b.x, p.z - b.z).length() < b.r + 1.5 and p.y < b.top + 0.5: return &"verre" if b.verre and p.y > b.y + 5.0 and p.y < b.top - 1.5 else &"beton"
		if absf(p.x - 474.0) < 60.0 and p.z > 330.0: return &"metal"
		return &"beton" if p.y > 1.0 else &"eau"
	return sol(p)

func proche(p: Vector3, r := 40.0) -> int:
	var best := INF; var id := -1
	for i in _autour(_cases, p, r):
		var d: float = nodes[i].distance_squared_to(p)
		if d < best: best = d; id = i
	return id if id >= 0 else astar.get_closest_point(p)

func path(a: Vector3, b: Vector3) -> PackedVector3Array:
	var o := astar.get_point_path(proche(a), proche(b))
	if o.is_empty(): return PackedVector3Array([a, b])
	# on évite le demi-tour vers le premier nœud quand on l'a déjà dépassé
	if o.size() > 2 and (o[1] - o[0]).dot(a - o[0]) > 0.0: o[0] = a
	else: o.insert(0, a)
	if o.size() > 2 and (o[-2] - o[-1]).dot(b - o[-1]) > 0.0: o[-1] = b
	elif b.distance_to(o[-1]) > 0.3 and b.distance_to(o[-1]) < 40.0: o.append(b)
	return o

func trottoir(c: Vector3, rmin: float, rmax: float) -> Vector3:
	var l := []
	for i in _autour(_cases, c, rmax):
		var d := Vector2(nodes[i].x - c.x, nodes[i].z - c.z).length()
		if d >= rmin and d <= rmax: l.append(i)
	return nodes[l.pick_random()] if l else nodes[proche(c, maxf(rmax, 60.0))]
