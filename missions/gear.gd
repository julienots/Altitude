extends RefCounted
## Équipement porté : arme en main, exosquelette, éclat qui annonce un coup, trait de visée. Suit les points d'attache de l'Avatar.
const Models := preload("res://missions/models.gd")

static func _add(e: Enemy, model: String, anchor: StringName, offset: Vector3, follow_body: bool) -> Node3D:
	var n := Models.make(model)
	n.top_level = true
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for m in n.find_children("*", "MeshInstance3D", true, false): m.visibility_range_end = 70.0
	e.add_child(n)
	e._gear.append({"n": n, "a": anchor, "o": offset, "body": follow_body})
	return n

static func weapon(e: Enemy, what: StringName) -> void:
	_add(e, String(what), &"hand_r", Vector3(0, 0, -0.03), true)
	if what == &"fusil" and e.avatar:
		e._gear.back().deux_mains = true
		e.avatar.porter_arme_longue()

static func exo(e: Enemy) -> void:
	_add(e, "casque", &"head", Vector3(0, 0.06, 0), true)
	_add(e, "exo_torse", &"chest", Vector3(0, 0.02, 0), true)

static func follow(e: Enemy) -> void:
	if e._gear.is_empty() or e.avatar == null: return
	var limp := e.avatar.mode == Avatar.Mode.RAGDOLL
	var body := Basis(Vector3.UP, e._heading)
	for g in e._gear:
		var n: Node3D = g.n
		if g.has("deux_mains"):
			var x := e.avatar.arme_transform()
			n.global_transform = Transform3D(x.basis.scaled_local(Vector3.ONE * float(e.spec.taille)), x.origin)
			continue
		var t: Transform3D = e.avatar.anchor_transform(g.a)
		var b := body
		if limp or absf(e.avatar.rotation.x) > 0.3:
			# Corps au sol : l'axe tête-hanches donne l'orientation, sans supposer celle des os.
			var up := (e.avatar.anchor(&"head") - e.avatar.anchor(&"hips")).normalized()
			if up.length() > 0.5 and absf(up.dot(body.z)) < 0.999: b = Basis.looking_at(-body.z.slide(up).normalized(), up)
		elif g.a == &"head" or g.a == &"chest":
			var spine := (e.avatar.anchor(&"head") - e.avatar.anchor(&"hips")).normalized()
			if spine.y > 0.3: b = Basis.looking_at(-body.z.slide(spine).normalized(), spine)
		elif e.avatar.aim_weight > 0.4:
			var d := e.avatar.aim_target - t.origin
			if d.length() > 0.5 and absf(d.normalized().y) < 0.98: b = Basis.looking_at(d.normalized())
		else: b = body * Basis(Vector3.RIGHT, -0.7)
		n.global_transform = Transform3D(b.scaled(Vector3.ONE * float(e.spec.taille)), t.origin + b * g.o)

static func muzzle(e: Enemy) -> Vector3:
	if e.avatar == null: return e.global_position + Vector3.UP
	if not e._gear.is_empty() and e._gear[0].has("deux_mains") and e.avatar.mode != Avatar.Mode.RAGDOLL: return e.avatar.arme_transform() * Vector3(0, 0.042, -0.62)
	return e.avatar.anchor(&"hand_r") + e.facing() * (0.55 if e.spec.get("exo", false) else 0.22) + Vector3.UP * 0.04

static func _quad(color: Color, size: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	m.mesh = q
	m.material_override = Models.halo(color)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return m

## Éclat bref sur la main (ou l'œil du drone) : ambre si parable, rouge s'il faut esquiver.
static func glint(e: Enemy, delay: float, hard: bool) -> void:
	if e.global_position.distance_to(e._player_pos()) > 45.0: return
	var m := _quad(Color(1.0, 0.24, 0.16) if hard else Color(1.0, 0.78, 0.4), 0.9)
	m.name = "Eclat"
	e.add_child(m)
	m.position = Vector3(0, 1.5, 0) if e.avatar else Vector3.ZERO
	if e.avatar: m.global_position = e.avatar.anchor(&"hand_r") + e.facing() * 0.1
	m.scale = Vector3.ONE * 0.1
	var t := m.create_tween()
	t.tween_property(m, "scale", Vector3.ONE * (1.5 if hard else 1.0), delay * 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(m, "scale", Vector3.ONE * 0.05, delay * 0.65).set_ease(Tween.EASE_IN)
	t.tween_callback(m.queue_free)
	Sound.at(&"alerte_attaque", e.chest(), -6.0, 0.8 if hard else 1.0)

static func flash(e: Node, at: Vector3) -> void:
	var m := _quad(Color(1.0, 0.75, 0.4), 0.7)
	e.get_parent().add_child(m)
	m.global_position = at
	m.rotation.z = randf() * TAU
	var t := m.create_tween()
	t.tween_property(m, "scale", Vector3.ONE * 0.2, 0.07)
	t.tween_callback(m.queue_free)

static func laser(e: Enemy, on: bool) -> void:
	var l: MeshInstance3D = e.get_node_or_null(^"Laser")
	if not on:
		if l: l.visible = false
		return
	if l == null:
		l = MeshInstance3D.new()
		l.name = "Laser"
		var c := CylinderMesh.new()
		c.top_radius = 0.006; c.bottom_radius = 0.006; c.height = 1.0; c.radial_segments = 5; c.rings = 1
		l.mesh = c
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_fog = true
		m.albedo_color = Color(1.0, 0.16, 0.08, 0.8)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		l.material_override = m
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		l.top_level = true
		l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		e.add_child(l)
	l.visible = true

static func laser_aim(e: Enemy, from: Vector3, dir: Vector3) -> void:
	var l: MeshInstance3D = e.get_node_or_null(^"Laser")
	if l == null or dir.length() < 0.5: return
	var hit := Enemy.Terrain.ray(from, from + dir * 45.0, 1 | 4 | 32)
	var d := from.distance_to(hit.position) if hit else 45.0
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	l.global_transform = Transform3D(Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, PI / 2).scaled_local(Vector3(1, d, 1)), from + dir * d * 0.5)
