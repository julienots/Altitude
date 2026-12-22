extends Node
# PROVISOIRE
func at(_id: StringName, _position: Vector3, _db := 0.0, _pitch := 1.0) -> void: pass
func ui(_id: StringName) -> void: pass
func loop(_id: StringName, parent: Node3D, _db := 0.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new(); parent.add_child(p); return p
func music(_state: StringName) -> void: pass
func ambience(_state: Dictionary) -> void: pass
func wind(_speed: float) -> void: pass
func set_volume(_bus: StringName, _linear: float) -> void: pass
