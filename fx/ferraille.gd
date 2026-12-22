extends RigidBody3D
## Pièce de métal arrachée au décor : tôle, poutrelle ou tuyau. Réserve tenue par FX, manipulée par la télékinésie.
var fin := -1.0
var tenue := false
var _i := 0
var _dehors := false

func batir(m: Mesh, mat: Material, taille: Vector3, i: int) -> void:
	_i = i
	name = "Ferraille%d" % i
	collision_layer = 1 << 1
	collision_mask = 1 | (1 << 1) | (1 << 5)
	mass = 90.0
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 2
	var v := MeshInstance3D.new()
	v.mesh = m
	v.material_override = mat
	add_child(v)
	var s := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = taille
	s.shape = b
	add_child(s)
	ranger()

var _ecartes: Array = []
## Ne heurte plus ce corps jusqu'au prochain usage de la pièce.
func ecarter(c: PhysicsBody3D) -> void:
	add_collision_exception_with(c)
	_ecartes.append(c)

func libre() -> bool: return not _dehors
func abandonnee() -> bool: return _dehors and not tenue

func sortir(p: Vector3) -> void:
	for c in _ecartes:
		if is_instance_valid(c): remove_collision_exception_with(c)
	_ecartes.clear()
	_dehors = true
	tenue = false
	visible = true
	freeze = false
	process_mode = Node.PROCESS_MODE_INHERIT
	global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), p)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()
	fin = 0.0

func grab(on: bool) -> void:
	tenue = on
	gravity_scale = 0.0 if on else 1.0
	fin = 0.0

func ranger() -> void:
	_dehors = false
	tenue = false
	visible = false
	freeze = true
	gravity_scale = 1.0
	process_mode = Node.PROCESS_MODE_DISABLED
	position = Vector3(_i * 3.0, -320, 40)

func _physics_process(dt: float) -> void:
	if tenue or not _dehors: return
	fin += dt
	if fin > 9.0: ranger()
