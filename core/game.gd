extends Node
## Point de rencontre des modules. Aucune logique de jeu ici.
signal ready_to_play
signal settings_changed

var player: Player
var city: City
var missions: Missions
var hud: HUD
var fx: FX
var camera: Camera3D
var input := PlayerInput.new()
var settings := {"sensibilite": 1.0, "inverser_y": false, "qualite": 1, "vibrations": true, "musique": 0.7, "effets": 1.0, "secousses": 1.0, "recul_camera": 1.0, "camera_auto": false, "cadence_120": false}
const SETTINGS_PATH := "user://reglages.cfg"

func _ready() -> void:
	add_child(input)
	var f := ConfigFile.new()
	if f.load(SETTINGS_PATH) == OK:
		for k in settings:
			var v = f.get_value("jeu", k, settings[k])
			if typeof(v) == typeof(settings[k]) or (v is float and settings[k] is int): settings[k] = v

func set_setting(key: String, value) -> void:
	settings[key] = value
	var f := ConfigFile.new()
	for k in settings: f.set_value("jeu", k, settings[k])
	f.save(SETTINGS_PATH)
	settings_changed.emit()

func vibrate(ms: int) -> void:
	if settings.vibrations and OS.get_name() == "Android": Input.vibrate_handheld(ms)
