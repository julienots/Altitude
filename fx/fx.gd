class_name FX extends Node3D
# PROVISOIRE
signal shake(amount: float, point: Vector3)
signal slowmo(scale: float, duration: float)
func impact(_kind: StringName, _point: Vector3, _normal: Vector3, _strength := 1.0) -> void: pass
func explosion(_point: Vector3, _radius: float, _power: float) -> void: pass
func debris(_point: Vector3, _normal: Vector3, _amount: int, _material: StringName) -> void: pass
func crack(_point: Vector3, _normal: Vector3, _size: float) -> void: pass
func speed_effects(_avatar: Avatar, _velocity: Vector3) -> void: pass
func warm_up() -> void: pass
