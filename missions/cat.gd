extends Node3D
## Le chat. Même usage qu'un passager : se porte, se dépose, ne remercie pas.
const Models := preload("res://missions/models.gd")
var rescued := false
var leader: Node3D
var heading := 0.0
func _ready() -> void:
	add_child(Models.make("chat"))
	Sound.at(&"miaou", global_position)
func carry(by: Node3D) -> void: leader = by; Sound.at(&"miaou", global_position, 0.0, 1.2)
func drop(at: Vector3) -> void:
	leader = null
	global_position = at
	rotation = Vector3.ZERO
	reset_physics_interpolation()
func thank(_p: Node3D) -> void: Sound.at(&"miaou", global_position, 0.0, 0.8)
func face(p: Vector3) -> void: rotation.y = atan2(global_position.x - p.x, global_position.z - p.z)
func _physics_process(_dt: float) -> void:
	if is_instance_valid(leader):
		var b := Basis(Vector3.UP, leader.get(&"heading") if leader.get(&"heading") != null else 0.0)
		global_transform = Transform3D(b * Basis(Vector3.UP, 0.6), leader.avatar.anchor(&"chest") + b * Vector3(0.05, -0.2, -0.3))
