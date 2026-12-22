class_name VillainPowers extends Node3D
# PROVISOIRE
signal warn(attack: StringName, point: Vector3, radius: float, delay: float)
func setup(_body: CharacterBody3D, _avatar: Avatar, _kind: StringName) -> void: pass
func cast(_attack: StringName, _target: Vector3) -> float: return 1.0
