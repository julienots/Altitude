extends Node3D
## Projectile visible et évitable : balle, décharge de drone ou objet lancé.
static var _meshes := {}
var velocity := Vector3.ZERO
var damage := 5.0
var kind: StringName = &"bullet"
var source: Node
var _life := 2.2
var _near_miss := false

func setup(from: Node, at: Vector3, v: Vector3, dmg: float, k: StringName) -> void:
	source = from
	position = at
	velocity = v
	damage = dmg
	kind = k
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT

func _ready() -> void:
	var m := MeshInstance3D.new()
	m.mesh = _mesh(kind)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	if kind == &"throw": _life = 4.0
	_orient()
	reset_physics_interpolation()

static func _mesh(k: StringName) -> Mesh:
	if _meshes.has(k): return _meshes[k]
	var mat := StandardMaterial3D.new()
	var mesh: PrimitiveMesh
	if k == &"throw":
		var c := CylinderMesh.new()
		c.top_radius = 0.025; c.bottom_radius = 0.045; c.height = 0.26; c.radial_segments = 10; c.rings = 2
		mesh = c
		mat.albedo_color = Color(0.12, 0.3, 0.16)
		mat.roughness = 0.15
	else:
		var c := CapsuleMesh.new()
		c.radius = {&"bullet": 0.018, &"fire": 0.13}.get(k, 0.05)
		c.height = 0.9 if k == &"bullet" else 0.7
		c.radial_segments = 6; c.rings = 2
		mesh = c
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.disable_fog = true
		mat.albedo_color = {&"bullet": Color(1.0, 0.72, 0.35), &"fire": Color(1.0, 0.45, 0.12)}.get(k, Color(0.45, 0.85, 1.0))
	mesh.material = mat
	_meshes[k] = mesh
	return mesh

func _orient() -> void:
	if velocity.length() < 0.1: return
	var up := Vector3.UP if absf(velocity.normalized().y) < 0.98 else Vector3.RIGHT
	basis = Basis.looking_at(velocity.normalized(), up) * Basis(Vector3.RIGHT, PI / 2)

func _physics_process(dt: float) -> void:
	_life -= dt
	if _life <= 0.0 or not is_instance_valid(source): queue_free(); return
	if kind == &"throw":
		velocity.y -= 9.0 * dt
		rotate_object_local(Vector3.RIGHT, dt * 14.0)
	var next := global_position + velocity * dt
	var skip: Array[RID] = []
	if source is CollisionObject3D: skip.append(source.get_rid())
	var q := PhysicsRayQueryParameters3D.create(global_position, next, 1 | 2 | 4 | 8 | 32, skip)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r:
		var c = r.collider
		if c.has_method(&"take_hit") and not (c is Enemy and source is Enemy):
			c.take_hit(Hit.make(damage, kind if kind != &"bullet_drone" else &"bullet", velocity, r.position, 2.0, source))
		if Game.fx: Game.fx.impact(&"fire" if kind == &"fire" else &"bullet", r.position, r.normal, 0.6)
		Sound.at(&"balle_impact", r.position, -4.0)
		queue_free()
		return
	var p := Game.player
	if p and not _near_miss and next.distance_to(p.global_position + Vector3.UP * 1.4) < 1.1:
		_near_miss = true
		Sound.at(&"balle_ricochet", next)
	global_position = next
