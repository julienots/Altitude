extends RefCounted
## Repérage dans la ville : tout passe par les lieux nommés et par la physique, jamais par des coordonnées écrites en dur.

const DECOR := 1 | 32    # couches 1 et 6 : murs et véhicules

static func space() -> PhysicsDirectSpaceState3D:
	return Game.get_viewport().world_3d.direct_space_state

static func place(id: StringName) -> Transform3D:
	if Game.city == null: return Transform3D.IDENTITY
	var t: Transform3D = Game.city.place(id)
	# Le repère d'un lieu ne sert qu'à orienter : on ne garde que le lacet.
	var f := -t.basis.z
	f.y = 0.0
	var b := Basis.looking_at(f.normalized()) if f.length() > 0.05 else Basis.IDENTITY
	return Transform3D(b, t.origin)

static func ground(p: Vector3) -> Vector3:
	if Game.city == null: return p
	return Vector3(p.x, Game.city.floor_height(p), p.z)

## Résout « un point » écrit dans l'histoire : Vector3, lieu, [lieu, décalage, rayon] ou Callable.
static func point(what) -> Vector3:
	if what is Callable: what = what.call()
	if what is Vector3: return what
	if what is Node3D: return what.global_position
	if what is StringName or what is String: return spot(what)
	if what is Array: return spot(what[0], what[1], what[2] if what.size() > 2 else 0.5)
	push_error("Point illisible : %s" % str(what))
	return Vector3.ZERO

## Point libre le plus proche de l'emplacement demandé, posé au sol. Tourne en spirale si un mur ou une voiture occupe la place.
static func spot(id: StringName, offset := Vector3.ZERO, radius := 0.5) -> Vector3:
	var t := place(id)
	return free_spot(t * offset, radius, t.origin.y)

static func free_spot(p: Vector3, radius := 0.5, level := INF) -> Vector3:
	var y0 := p.y if level == INF else level
	var best := ground(Vector3(p.x, y0 + 0.6, p.z))
	for ring in 12:
		var n := 1 if ring == 0 else 8
		for i in n:
			var a := TAU * i / n + ring * 0.4
			var g := ground(Vector3(p.x + cos(a) * ring * 1.1, y0 + 0.6, p.z + sin(a) * ring * 1.1))
			if absf(g.y - y0) < 1.6 and is_free(g, radius): return g
	return best

static func is_free(feet: Vector3, radius := 0.5, mask := DECOR) -> bool:
	var s := CapsuleShape3D.new()
	s.radius = radius
	s.height = maxf(1.7, radius * 2.0 + 0.1)
	return _clear(s, feet + Vector3.UP * (s.height * 0.5 + 0.2), mask)

static func sphere_free(p: Vector3, radius: float, mask := DECOR) -> bool:
	var s := SphereShape3D.new()
	s.radius = radius
	return _clear(s, p, mask)

static func _clear(s: Shape3D, at: Vector3, mask: int) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.collision_mask = mask
	q.transform.origin = at
	return space().intersect_shape(q, 1).is_empty()

static func ray(a: Vector3, b: Vector3, mask := DECOR, skip: Array[RID] = []) -> Dictionary:
	return space().intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask, skip))

static func sees(a: Vector3, b: Vector3, mask := DECOR, skip: Array[RID] = []) -> bool:
	return ray(a, b, mask, skip).is_empty()

## Cherche un toit praticable autour d'un point. Rend INF si le secteur n'en a pas (ou n'est pas encore chargé).
static func roof(around: Vector3, rmin: float, rmax: float, seed_value: int, min_height := 14.0) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 60:
		var a := rng.randf() * TAU
		var r := rng.randf_range(rmin, rmax)
		var g := ground(Vector3(around.x + cos(a) * r, 420.0, around.z + sin(a) * r))
		if g.y < around.y + min_height: continue
		var flat := true
		for d in [Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2)]:
			if absf(ground(Vector3(g.x, 420.0, g.z) + d).y - g.y) > 0.15: flat = false; break
		if flat and is_free(g, 0.6): return g
	return Vector3.INF
