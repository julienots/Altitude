extends SceneTree
## Lanceur : godot --headless --fixed-fps 60 --script tests/run.gd -- res://tests/player_test.gd
## Le test est un Node chargé après les autoloads ; il appelle get_tree().quit(nombre_d_échecs).
func _initialize() -> void:
	start.call_deferred()
func start() -> void:
	var s = load(OS.get_cmdline_user_args()[0])
	if s == null or not s.can_instantiate():
		printerr("Script de test illisible")
		quit(99)
		return
	root.add_child(s.new())
