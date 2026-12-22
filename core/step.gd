class_name Step
## Franchit bordures et marches : une capsule bute sur 14 cm dès que l'angle de contact dépasse la pente permise.
const HEIGHT := 0.42

## À appeler juste avant move_and_slide. Rend la hauteur gagnée, pour lisser l'image.
static func climb(body: CharacterBody3D, dt: float) -> float:
	if not body.is_on_floor(): return 0.0
	var flat := Vector3(body.velocity.x, 0, body.velocity.z)
	if flat.length() < 0.2: return 0.0
	var probe := flat.normalized() * maxf(flat.length() * dt, 0.07)
	var from := body.global_transform
	var hit := KinematicCollision3D.new()
	if not body.test_move(from, probe, hit): return 0.0
	if hit.get_normal().y > cos(body.floor_max_angle) or not (hit.get_collider() is StaticBody3D): return 0.0
	var rise := Vector3.UP * HEIGHT
	if body.test_move(from, rise, hit): rise = hit.get_travel()
	var over := from.translated(rise)
	if body.test_move(over, probe): return 0.0
	over = over.translated(probe)
	if not body.test_move(over, -rise, hit): return 0.0
	var gain := rise.y + hit.get_travel().y
	if gain < 0.008: return 0.0
	# Le dessus doit être praticable : on ne grimpe pas un muret en pointe ni un talus.
	var top := hit.get_position() + flat.normalized() * 0.05
	var q := PhysicsRayQueryParameters3D.create(top + Vector3.UP * 0.15, top + Vector3.DOWN * 0.15, 1)
	var r := body.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty() or r.normal.y < 0.7: return 0.0
	body.global_position = over.origin + hit.get_travel()
	return gain
