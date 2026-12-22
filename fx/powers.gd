class_name Powers extends Node3D
# PROVISOIRE
signal power_started(p: StringName)
signal power_ended(p: StringName)
var energy := 100.0
var cooldowns := {}
var active: StringName = &""
func setup(_body: CharacterBody3D, _avatar: Avatar) -> void: pass
func press(_power: StringName, _on: bool) -> void: pass
func set_aim(_origin: Vector3, _direction: Vector3) -> void: pass
func tick(_dt: float) -> void: pass
func shield_filter(_hit: Hit) -> bool: return false
