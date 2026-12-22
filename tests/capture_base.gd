extends SceneTree
# Capture de contrôle : tools/godot.sh --path . --script tests/capture_base.gd -- sortie.png
var n := 0
func _initialize() -> void: change_scene_to_file("res://core/main.tscn")
func _process(_d: float) -> bool:
	n += 1
	if n == 6: root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	return n > 6
