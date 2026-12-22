class_name PlayerInput extends Node
## Entrées unifiées : le HUD tactile, le clavier et la souris écrivent ici, le joueur et la caméra lisent.
signal pressed(action: StringName)
signal released(action: StringName)

const KEYS := {
	KEY_SHIFT: &"boost", KEY_SPACE: &"up", KEY_CTRL: &"down", KEY_J: &"attack", KEY_K: &"heavy", KEY_L: &"dodge", KEY_I: &"block",
	KEY_1: &"solaire", KEY_2: &"onde", KEY_3: &"metal", KEY_4: &"arcane", KEY_5: &"eveil", KEY_T: &"suit", KEY_TAB: &"lock", KEY_E: &"interact",
	KEY_ESCAPE: &"pause", KEY_M: &"map", KEY_C: &"camera"}

var touch_stick := Vector2.ZERO
var stick := Vector2.ZERO
var look_delta := Vector2.ZERO
var held := {}
var enabled := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100

func set_held(action: StringName, on: bool) -> void:
	if held.get(action, false) == on: return
	held[action] = on
	if on: pressed.emit(action)
	else: released.emit(action)

func is_held(action: StringName) -> bool:
	return enabled and held.get(action, false)

func release_all() -> void:
	for a in held.keys(): set_held(a, false)
	touch_stick = Vector2.ZERO
	look_delta = Vector2.ZERO

func take_look() -> Vector2:
	var d := look_delta
	look_delta = Vector2.ZERO
	return d if enabled else Vector2.ZERO

func _process(_dt: float) -> void:
	var k := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	stick = (touch_stick + k).limit_length() if enabled else Vector2.ZERO

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and not e.echo and KEYS.has(e.physical_keycode): set_held(KEYS[e.physical_keycode], e.pressed)

func _notification(what: int) -> void:
	# Un appel téléphonique ne doit pas laisser un doigt « enfoncé ».
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]: release_all()
