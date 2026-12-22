class_name Player extends CharacterBody3D
# PROVISOIRE
signal damaged(hit: Hit)
signal defeated
signal landed(speed: float)
signal suit_changed(suited: bool)
signal combo_changed(n: int)
var avatar: Avatar
var powers: Powers
var transformation: Transformation
var suited := false
var flying := false
var health := 100.0
var max_health := 100.0
var speed := 0.0
var combo := 0
var lock_target: Node3D
func teleport(t: Transform3D) -> void: global_transform = t
func heal(n: float) -> void: health = minf(max_health, health + n)
func freeze(_on: bool) -> void: pass
func take_hit(h: Hit) -> void: damaged.emit(h)
