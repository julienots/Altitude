extends Node3D
func _ready() -> void:
	Game.city = City.new(); add_child(Game.city); Game.city.setup()
	var c := Camera3D.new(); c.position = Vector3(0, 9, 10); add_child(c)
