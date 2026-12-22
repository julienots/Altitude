class_name Avatar extends Node3D
# PROVISOIRE
signal action_event(action: StringName, event: StringName)
signal footstep(foot: StringName, position: Vector3, speed: float)
enum Mode {GROUND, AIR, FLY, RAGDOLL}
var look: StringName
var move_velocity := Vector3.ZERO
var mode: int = Mode.GROUND
var boost := 0.0
var bank := 0.0
var aim_target := Vector3.ZERO
var aim_weight := 0.0
var suit_progress := 0.0
var suit_meshes: Array[MeshInstance3D] = []
var civil_meshes: Array[MeshInstance3D] = []
static func create(l: StringName) -> Avatar:
	var a := Avatar.new()
	a.look = l
	var m := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.height = 1.85; c.radius = 0.28
	m.mesh = c
	m.position.y = 0.92
	a.add_child(m)
	return a
func play(_action: StringName, _speed := 1.0, _blend := 0.12) -> float: return 0.0
func stop_action(_blend := 0.2) -> void: pass
func current_action() -> StringName: return &""
func has_action(_a: StringName) -> bool: return false
func anchor(n: StringName) -> Vector3: return anchor_transform(n).origin
func anchor_transform(n: StringName) -> Transform3D:
	var o: Vector3 = {&"hand_l": Vector3(-.35, 1.1, -.2), &"hand_r": Vector3(.35, 1.1, -.2), &"head": Vector3(0, 1.7, 0), &"chest": Vector3(0, 1.35, 0),
		&"hips": Vector3(0, 1, 0), &"foot_l": Vector3(-.12, .08, 0), &"foot_r": Vector3(.12, .08, 0)}.get(n, Vector3.UP)
	return global_transform.translated_local(o)
func ragdoll(_impulse: Vector3, _at: Vector3) -> void: pass
func recover() -> void: pass
func set_lod(_level: int) -> void: pass
