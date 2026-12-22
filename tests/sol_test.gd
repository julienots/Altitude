extends Node
## Aucun trou dans la collision du sol, à part sous les immeubles : un rayon vertical par mètre sur toute la zone de rues.
func _ready() -> void:
	var city: Node3D = load("res://city/city.gd").new(); get_tree().root.add_child.call_deferred(city)
	await get_tree().process_frame
	await city.setup()
	var sol: StaticBody3D = city.get_node("Sol"); sol.collision_layer = 1 << 20
	for i in 3: await get_tree().physics_frame
	var space := city.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new(); q.collision_mask = 1 << 20
	var trous := {}; var n := 0; var total := 0
	for x in range(-880, 880): for z in range(-880, 880):
		var p := Vector3(x + 0.37, 0, z + 0.41)
		q.from = Vector3(p.x, 200, p.z); q.to = Vector3(p.x, -30, p.z)
		if space.intersect_ray(q): continue
		var s: StringName = city.reseau.sol(p) if city.reseau.has_method("sol") else &""
		if s == &"eau" or s == &"mer" or s == &"": continue
		q.collision_mask = 1; var toit := space.intersect_ray(q); q.collision_mask = 1 << 20
		if toit: continue
		# Un rayon peut passer pile sur l'arête de deux triangles ; un vrai trou laisse aussi passer ses voisins.
		var vide := 0
		for o in [Vector3(0.15, 0, 0.05), Vector3(-0.13, 0, 0.09), Vector3(0.04, 0, -0.16)]:
			q.from += o; q.to += o; vide += int(space.intersect_ray(q).is_empty()); q.from -= o; q.to -= o
		if vide < 2: continue
		total += 1
		if total < 30: print("trou en ", p, " ", s)
		var k := "%s %d %d" % [s, floori(x / 32.0) * 32, floori(z / 32.0) * 32]
		trous[k] = trous.get(k, 0) + 1
	var l := trous.keys(); l.sort_custom(func(a, b) -> bool: return trous[a] > trous[b])
	for k in l.slice(0, 40): print("trou ", k, " : ", trous[k], " m²")
	print("trous : ", total, " m² dans ", l.size(), " cases, sol en ", city.reseau.sol(Vector3(-20, 6, 45)), " temps ", Time.get_ticks_msec())
	get_tree().quit(1 if total else 0)
