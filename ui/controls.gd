extends Control
## Commandes tactiles à deux pouces. Chaque doigt garde sa fonction du début à la fin ; les boutons changent selon la situation.
const S := preload("res://ui/style.gd")
const Btn := preload("res://ui/touch_button.gd")
const Stick := preload("res://ui/stick.gd")

const ICONS := {&"attack": "poing", &"heavy": "lourd", &"dodge": "esquive", &"block": "parade", &"up": "arrow-up", &"down": "arrow-down", &"boost": "chevrons-up", &"solaire": "solaire", &"onde": "onde",
	&"metal": "metal", &"arcane": "arcane", &"eveil": "eveil", &"suit": "masque", &"lock": "crosshair", &"interact": "hand-finger", &"pause": "player-pause", &"map": "map-2"}
const NAMES := {&"attack": "Frapper", &"heavy": "Coup lourd", &"dodge": "Esquiver", &"block": "Parer", &"up": "Sauter, monter", &"down": "Descendre", &"boost": "Accélérer", &"solaire": "Rayon solaire", &"onde": "Onde de choc",
	&"metal": "Métal", &"arcane": "Bouclier arcanique", &"eveil": "Éveil", &"suit": "Armure", &"lock": "Verrouiller", &"interact": "Agir", &"pause": "Pause", &"map": "Carte"}
const POWERS := [&"solaire", &"onde", &"metal", &"arcane", &"eveil"]
const LOOK_ON := [&"attack", &"heavy", &"block", &"boost", &"solaire", &"onde", &"metal", &"arcane", &"up", &"down"]

var hud: Control
var stick := Stick.new()
var buttons := {}
var fingers := {}                # indice -> {kind, button, at}
var editing := false
var combat := false
var tapped := {}                 # actions déjà utilisées, pour les noms affichés au début
var _boost_button := false
var _last_tap := 0.0
var _last_tap_at := Vector2.ZERO
var _combat_in := 0.0
var _combat_left := 0.0
var _cool_max := {}
var _edit_finger := -1
var _edit_button: Btn

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	add_child(stick)
	for a in ICONS:
		var b := Btn.new()
		b.action = a
		b.icon = ICONS[a]
		if S.POWER.has(a): b.accent = S.POWER[a]
		add_child(b)
		buttons[a] = b

func factor() -> float: return clampf(float(hud.option("taille_boutons")), 0.75, 1.35)

## Emplacements, depuis le coin bas droit. Un décalage choisi par le joueur s'ajoute à chacun.
func place(snap := false) -> void:
	var k := factor()
	var w := size.x
	var h := size.y
	var c := Vector2(w - 124 * k, h - 134 * k)
	var spots := {&"attack": [Vector2.ZERO, 56.0], &"up": [Vector2(10, -126), 40.0], &"heavy": [Vector2(-90, -92), 40.0], &"dodge": [Vector2(-130, 4), 40.0], &"block": [Vector2(-98, 92), 35.0], &"down": [Vector2(-98, 92), 35.0],
		&"boost": [Vector2(-90, -92), 40.0]}
	if editing or (combat and Game.player and Game.player.suited): spots[&"boost"] = [Vector2(-224, 42), 34.0]
	elif Game.player and Game.player.flying: spots[&"boost"] = [Vector2(-90, -92), 46.0]
	for i in POWERS.size():
		var a := deg_to_rad(168.0 - i * 20.0)
		spots[POWERS[i]] = [Vector2(cos(a), -sin(a)) * 226.0, 31.0]
	for a in spots:
		buttons[a].goal = c + spots[a][0] * k
		buttons[a].radius = spots[a][1] * k
	_fix(&"suit", Vector2(w - 58, h - 436 * k), 29 * k)
	_fix(&"lock", Vector2(w - 58 - 76 * k, h - 446 * k), 29 * k)
	_fix(&"interact", Vector2(w - 470 * k, h - 214 * k), 42 * k)
	_fix(&"pause", Vector2(w - 34, 34), 22)
	_fix(&"map", Vector2(w - 92, 34), 22)
	var moves: Dictionary = hud.option("positions")
	if moves.has("block"): moves = moves.merged({"down": moves.block})
	for a in buttons:
		var m = moves.get(String(a))
		if m is Array and m.size() == 2: buttons[a].goal += Vector2(m[0], m[1])
		buttons[a].goal = buttons[a].goal.clamp(Vector2(24, 24), size - Vector2(24, 24))
		buttons[a].opacity = float(hud.option("opacite_boutons"))
		if snap: buttons[a].position = buttons[a].goal
	stick.home = Vector2(150 * k, h - 140 * k)
	stick.size_factor = k
	stick.opacity = float(hud.option("opacite_boutons"))
	if snap and not stick.active: stick.base = stick.home

func _fix(a: StringName, at: Vector2, r: float) -> void:
	buttons[a].goal = at
	buttons[a].radius = r

# --- Situation ------------------------------------------------------------------------------------------------------

func _wanted() -> Array:
	var p := Game.player
	var m := Game.missions
	if editing: return ICONS.keys().filter(func(a: StringName) -> bool: return a != &"down")
	if p == null or m == null or not m.playing() or m.in_cinema or m.choosing() or hud.menu_open(): return []
	var l: Array = [&"pause", &"map", &"boost", &"up"]
	if not m.current.is_empty(): l.append(&"interact")
	if m.carrying != null:
		if p.flying: l.append(&"down")
		return l
	if p.suited:
		l.append_array([&"attack", &"dodge"])
		l.append_array(POWERS)
		if p.flying: l.append(&"down")
		if combat:
			l.append_array([&"heavy", &"lock"])
			if not p.flying: l.append(&"block")
		if not p.flying and not combat and m.awakened(): l.append(&"suit")
	else:
		if m.awakened(): l.append(&"suit")
		if combat: l.append_array([&"attack", &"dodge"])
	return l

func _sense_combat(dt: float) -> void:
	_combat_in -= dt
	_combat_left -= dt
	if _combat_in <= 0.0:
		_combat_in = 0.2
		var p := Game.player
		if p and (p.lock_target != null or Game.missions.boss != null): _combat_left = 1.5
		elif p:
			for e in get_tree().get_nodes_in_group(&"ennemis"):
				if e.alerted and not e.out and e.global_position.distance_to(p.global_position) < 42.0: _combat_left = 2.0; break
	combat = _combat_left > 0.0

func _process(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, 0.05)
	if not editing and Game.player and Game.missions and Game.missions.playing(): _sense_combat(real)
	var want := _wanted()
	place()
	var p := Game.player
	var carrying: bool = Game.missions != null and Game.missions.carrying != null
	for a in buttons:
		var b: Btn = buttons[a]
		b.shown = a in want
		if not b.shown and b.pressed: _let_go(a)
		if a == &"up" and p: b.icon = "envol" if p.suited and not p.flying else "arrow-up"
		elif a == &"suit" and p: b.icon = "civil" if p.suited else "masque"
		elif a == &"boost" and p: b.icon = "chevrons-up" if p.flying else "run"
		elif a == &"lock" and p: b.icon = "focus-2" if p.lock_target else "crosshair"; b.accent = S.GOLD if p.lock_target else S.PAPER
		elif a == &"interact" and Game.missions:
			var c: Dictionary = Game.missions.current
			if not c.is_empty(): b.tag = c.label
			b.accent = S.GOLD
			b.charge = Game.missions.hold_ratio if not c.is_empty() and float(c.hold) > 0.0 and float(c.hold) < 1000.0 else -1.0
		elif a in POWERS and p and p.powers: _power_state(b, a, p.powers)
		if a == &"interact" and editing: b.tag = NAMES[a] if b.pressed else ""
		if a not in [&"interact", &"pause", &"map"]: b.tag = NAMES[a] if (editing and b.pressed) or (int(tapped.get(a, 0)) < 2 and a in [&"suit"] and not carrying) else ""
		b.animate(real)
	stick.visible = not want.is_empty()
	stick.animate(real)

func _power_state(b: Btn, a: StringName, powers: Powers) -> void:
	var left := float(powers.cooldowns.get(a, 0.0))
	if left <= 0.0:
		if b.cooldown > 0.0: b.ready_flash = 1.0; Sound.ui(&"ui_compte")
		b.cooldown = 0.0
		_cool_max[a] = 0.0
	else:
		_cool_max[a] = maxf(float(_cool_max.get(a, 0.0)), left)
		b.cooldown = left / _cool_max[a]
	b.dim = powers.energy < 8.0 and powers.active != a and left <= 0.0

# --- Doigts ---------------------------------------------------------------------------------------------------------

func handle(e: InputEvent) -> bool:
	# Les encoches décalent les commandes : tout se compte depuis leur propre coin.
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		e = e.duplicate()
		e.position -= global_position
	if editing: return _edit(e)
	if e is InputEventScreenTouch:
		if e.pressed and not e.canceled: _down(e.index, e.position)
		else: _up(e.index)
		return true
	if e is InputEventScreenDrag:
		_move(e.index, e.position, e.relative)
		return true
	return false

func _down(i: int, at: Vector2) -> void:
	if fingers.has(i): _up(i)
	var b := _button_at(at)
	if b:
		fingers[i] = {"kind": &"bouton", "button": b, "at": at}
		b.pressed = true
		tapped[b.action] = int(tapped.get(b.action, 0)) + 1
		if b.action == &"boost": _boost_button = true; _sync_boost()
		else: Game.input.set_held(b.action, true)
		Game.vibrate(12)
		return
	if not stick.visible: return
	if at.x < size.x * 0.42 and not stick.active and at.y > size.y * 0.24:
		fingers[i] = {"kind": &"stick", "at": at}
		stick.press(at)
		return
	fingers[i] = {"kind": &"regard", "at": at}
	var now := Time.get_ticks_msec() * 0.001
	if now - _last_tap < 0.28 and at.distance_to(_last_tap_at) < 60.0:
		Game.input.set_held(&"camera", true)
		Game.input.set_held(&"camera", false)
	_last_tap = now
	_last_tap_at = at

func _button_at(at: Vector2) -> Btn:
	var best: Btn = null
	var d := INF
	for a in buttons:
		var b: Btn = buttons[a]
		if b.hit(at) and at.distance_to(b.position) < d: d = at.distance_to(b.position); best = b
	return best

func _move(i: int, at: Vector2, rel: Vector2) -> void:
	if not fingers.has(i): return
	var f: Dictionary = fingers[i]
	f.at = at
	match f.kind:
		&"stick":
			stick.drag(at, bool(hud.option("course_joystick")))
			Game.input.touch_stick = stick.value
			_sync_boost()
		&"regard": _look(rel)
		&"bouton": if f.button.action in LOOK_ON: _look(rel)

func _look(rel: Vector2) -> void:
	if hud.option("inverser_x"): rel.x = -rel.x
	Game.input.look_delta += rel

func _up(i: int) -> void:
	if not fingers.has(i): return
	var f: Dictionary = fingers[i]
	fingers.erase(i)
	match f.kind:
		&"stick":
			stick.release()
			Game.input.touch_stick = Vector2.ZERO
			_sync_boost()
		&"bouton": _let_go(f.button.action)

func _let_go(a: StringName) -> void:
	# Deux doigts sur le même bouton : il ne se relâche qu'avec le dernier.
	for k in fingers: if fingers[k].kind == &"bouton" and fingers[k].button.action == a and buttons[a].shown: return
	buttons[a].pressed = false
	if a == &"boost": _boost_button = false; _sync_boost()
	else: Game.input.set_held(a, false)

func _sync_boost() -> void: Game.input.set_held(&"boost", _boost_button or stick.rushing)

func release_all() -> void:
	fingers.clear()
	stick.release()
	_boost_button = false
	for a in buttons: buttons[a].pressed = false
	Game.input.release_all()

# --- Déplacer les boutons -------------------------------------------------------------------------------------------

func _edit(e: InputEvent) -> bool:
	if e is InputEventScreenTouch:
		if e.pressed and _edit_finger < 0:
			_edit_button = _button_at(e.position)
			if _edit_button: _edit_finger = e.index; _edit_button.pressed = true; return true
		elif not e.pressed and e.index == _edit_finger:
			_edit_button.pressed = false
			_edit_button = null
			_edit_finger = -1
			return true
	elif e is InputEventScreenDrag and e.index == _edit_finger and _edit_button:
		var moves: Dictionary = hud.option("positions").duplicate()
		var m: Array = moves.get(String(_edit_button.action), [0.0, 0.0])
		moves[String(_edit_button.action)] = [m[0] + e.relative.x, m[1] + e.relative.y]
		hud.set_option("positions", moves, false)
		return true
	return false
