class_name Transformation extends Node3D
# PROVISOIRE
signal finished(suited: bool)
var busy := false
var avatar: Avatar
func setup(a: Avatar) -> void: avatar = a
func toggle(to_suit: bool) -> void: instant(to_suit)
func instant(to_suit: bool) -> void:
	avatar.suit_progress = float(to_suit)
	finished.emit.call_deferred(to_suit)
