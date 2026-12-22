extends Node
# fermeture ou destruction de la ville à des instants variés du chargement
func _ready() -> void:
	for n in [1, 4, 12]:
		var c: Node3D = load("res://city/city.gd").new(); add_child(c); c.setup()
		for i in n: await get_tree().process_frame
		c.free(); await get_tree().process_frame; print("détruite après ", n)
	var c: Node3D = load("res://city/city.gd").new(); add_child(c); await c.setup(); c.update_focus(Vector3(300, 8, 200), Vector3.ZERO)
	for i in 3: await get_tree().process_frame
	c.update_focus(Vector3(-300, 8, -200), Vector3.ZERO); print("sortie en plein chargement"); get_tree().quit(0)
