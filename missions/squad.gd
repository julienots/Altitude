extends RefCounted
## Coordination de groupe. Deux jetons d'attaque au plus : qui n'en a pas tourne, menace ou cherche le dos.
const MAX_TOKENS := 2
const LEASE := 4.5            # un jeton oublié (animation coupée, chute) revient tout seul

static var holders := {}      # Enemy -> secondes restantes

static func ask(e: Node) -> bool:
	clean()
	if holders.has(e): return true
	if holders.size() >= MAX_TOKENS: return false
	holders[e] = LEASE
	return true

static func release(e: Node) -> void: holders.erase(e)

static func has(e: Node) -> bool: return holders.has(e)

static func tick(dt: float) -> void:
	for e in holders.keys():
		holders[e] -= dt
		if holders[e] <= 0.0: holders.erase(e)
	clean()

static func clean() -> void:
	for e in holders.keys():
		if not is_instance_valid(e) or not e.is_inside_tree() or e.out: holders.erase(e)

static func count() -> int:
	clean()
	return holders.size()

## Angle de placement autour de la cible : les membres se répartissent, donc quelqu'un finit toujours dans le dos.
static func slot(e: Node3D, target: Node3D, members: Array) -> float:
	var to := e.global_position - target.global_position
	if members.size() < 2: return atan2(to.x, to.z)
	var sorted := members.duplicate()
	sorted.sort_custom(func(a, b): return a.get_instance_id() < b.get_instance_id())
	var i := sorted.find(e)
	var lead: Vector3 = sorted[0].global_position - target.global_position
	return atan2(lead.x, lead.z) + TAU * i / sorted.size()
