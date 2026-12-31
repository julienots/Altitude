class_name HUD extends Control
## Interface du jeu : commandes tactiles, informations d'action, dialogues et menus. Reste active en pause.
const S := preload("res://ui/style.gd")
const Controls := preload("res://ui/controls.gd")
const Overlay := preload("res://ui/overlay.gd")
const Menus := preload("res://ui/menus.gd")
const DEFAULTS := {"taille_boutons": 1.0, "opacite_boutons": 1.0, "positions": {}, "dernier_pouvoir": "solaire", "course_joystick": true, "inverser_x": false, "taille_textes": 1, "sous_titres": true, "ambiance": 0.8, "interface": 0.8, "recul_camera": 1.0, "camera_auto": false, "cadence_120": false}

var controls := Controls.new()
var overlay := Overlay.new()
var menus := Menus.new()
var safe := Control.new()          # zone hors encoche et coins
var _line: VBoxContainer
var _who: Label
var _text: Label
var _objective: HBoxContainer
var _objective_text: Label
var _objective_count: Label
var _objective_key := ""
var _objective_a := 0.0
var _toasts: VBoxContainer
var _tip: Label
var _tip_t := 0.0
var _timer: Label
var _shades: Array[TextureRect] = []
var _vignette: ColorRect
var _flash: ColorRect
var _bars := 0.0
var _bar_nodes: Array[ColorRect] = []
var _skip: Button
var _ready_done := false
var _city: City
var _line_a := 0.0

func _init() -> void:
	name = "Interface"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().quit_on_go_back = false
	_load_options()
	_vignette = _full(preload("res://ui/vignette.gdshader"))
	for i in 2:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(b)
		_bar_nodes.append(b)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	overlay.hud = self
	safe.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls.hud = self
	safe.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_texts()
	_flash = ColorRect.new()
	_flash.color = Color.TRANSPARENT
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menus.hud = self
	add_child(menus)
	menus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout)
	_layout()
	menus.open(&"chargement")

func _full(shader: Shader) -> ColorRect:
	var c := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = shader
	c.material = m
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.visible = false
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

## Appelé quand la ville, le joueur et l'aventure existent.
func setup() -> void:
	var m := Game.missions
	overlay.bind()
	m.line.connect(_on_line)
	m.toast.connect(toast)
	m.tip_shown.connect(tip)
	m.choice_asked.connect(func(q: String, o: Array) -> void: menus.open(&"choix", {"question": q, "options": o}))
	m.cinema_changed.connect(func(on: bool) -> void: if on: controls.release_all())
	m.mission_started.connect(_on_mission_started)
	m.mission_ended.connect(func(d: Dictionary, r: Dictionary) -> void: menus.report(d, r))
	m.mission_failed.connect(func(why: String, minor: bool) -> void:
		controls.release_all()
		menus.open(&"defaite", {"raison": why, "mineur": minor}))
	m.found.connect(_on_found)
	m.flashed.connect(flash)
	Game.input.pressed.connect(_on_action)
	_apply_volumes()
	Game.settings_changed.connect(_apply_volumes)
	_ready_done = true
	controls.place(true)
	menus.open(&"titre")

# --- Réglages propres à l'interface ---------------------------------------------------------------------------------

func _load_options() -> void:
	var f := ConfigFile.new()
	var ok := f.load(Game.SETTINGS_PATH) == OK
	for k in DEFAULTS:
		var v = f.get_value("jeu", k, DEFAULTS[k]) if ok else DEFAULTS[k]
		if typeof(v) != typeof(DEFAULTS[k]) and not (v is float and DEFAULTS[k] is int) and not (v is int and DEFAULTS[k] is float): v = DEFAULTS[k]
		Game.settings[k] = v.duplicate() if v is Dictionary else v

func option(k: String): return Game.settings.get(k, DEFAULTS.get(k))

func set_option(k: String, v, store := true) -> void:
	if store: Game.set_setting(k, v)
	else: Game.settings[k] = v

func _apply_volumes() -> void:
	Sound.set_volume(&"Musique", float(Game.settings.musique))
	Sound.set_volume(&"Effets", float(Game.settings.effets))
	Sound.set_volume(&"Ambiance", float(option("ambiance")))
	Sound.set_volume(&"Interface", float(option("interface")))

# --- Mise en page ---------------------------------------------------------------------------------------------------

func insets() -> Vector4:
	# Encoches : la zone sûre d'Android est en pixels d'écran, on la ramène à l'échelle de l'interface.
	var win := Vector2(DisplayServer.window_get_size())
	if win.x < 1.0 or OS.get_name() != "Android": return Vector4(14, 0, 14, 0)
	var s := DisplayServer.get_display_safe_area()
	var k := size.x / win.x
	return Vector4(maxf(14.0, s.position.x * k), maxf(0.0, s.position.y * k), maxf(14.0, (win.x - s.end.x) * k), maxf(0.0, (win.y - s.end.y) * k))

func _layout() -> void:
	var i := insets()
	safe.position = Vector2(i.x, i.y)
	safe.size = size - Vector2(i.x + i.z, i.y + i.w)
	menus.margins = i
	var w := minf(700.0, safe.size.x - 760.0)
	w = maxf(w, 480.0)
	_line.size = Vector2(w, 0)
	_line.custom_minimum_size.x = w
	_text.custom_minimum_size.x = w
	_text.add_theme_font_size_override(&"font_size", [21, 24, 28][clampi(int(option("taille_textes")), 0, 2)])
	controls.place(true)

func _build_texts() -> void:
	for i in 2:
		var n := TextureRect.new()
		n.texture = S.shade()
		n.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		n.stretch_mode = TextureRect.STRETCH_SCALE
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.visible = false
		safe.add_child(n)
		_shades.append(n)
	_line = VBoxContainer.new()
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.add_theme_constant_override(&"separation", 0)
	_line.modulate.a = 0.0
	safe.add_child(_line)
	_who = S.outlined(S.label("", 19, &"nom", S.GOLD))
	_who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text = S.outlined(S.label("", 24, &"texte", S.PAPER, true), 7)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.add_child(_who)
	_line.add_child(_text)
	_objective = HBoxContainer.new()
	_objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective.position = Vector2(20, 74)
	_objective.add_theme_constant_override(&"separation", 10)
	safe.add_child(_objective)
	_objective_text = S.outlined(S.label("", 21, &"texte"))
	_objective_count = S.outlined(S.label("", 21, &"gras", S.GOLD))
	_objective.add_child(_objective_text)
	_objective.add_child(_objective_count)
	_timer = S.outlined(S.label("", 30, &"chiffre"))
	_timer.position = Vector2(20, 104)
	safe.add_child(_timer)
	_tip = S.outlined(S.label("", 20, &"texte", S.PAPER, true))
	_tip.modulate.a = 0.0
	_tip.custom_minimum_size.x = 320
	_tip.size.x = 320
	_tip.position = Vector2(20, 146)
	safe.add_child(_tip)
	_toasts = VBoxContainer.new()
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.add_theme_constant_override(&"separation", 10)
	safe.add_child(_toasts)
	_skip = preload("res://ui/widgets.gd").Entry.new("Passer", 20)
	_skip.visible = false
	_skip.pressed.connect(func() -> void: Game.missions.skip_all())
	add_child(_skip)

# --- Boucle ---------------------------------------------------------------------------------------------------------

func menu_open() -> bool: return menus.current != &"" and menus.current != &"bilan"

func _process(dt: float) -> void:
	var real := minf(dt / maxf(Engine.time_scale, 0.05), 0.1)
	if Game.city and Game.city != _city:
		_city = Game.city
		_city.load_progress.connect(func(r: float) -> void: menus.progress = maxf(menus.progress, r))
	if not _ready_done: return
	var m := Game.missions
	_bars = move_toward(_bars, 1.0 if m.in_cinema and m.playing() else 0.0, real * 2.6)
	var bar_h := size.y * 0.095 * smoothstep(0.0, 1.0, _bars)
	_bar_nodes[0].position = Vector2.ZERO
	_bar_nodes[0].size = Vector2(size.x, bar_h)
	_bar_nodes[1].position = Vector2(0, size.y - bar_h)
	_bar_nodes[1].size = Vector2(size.x, bar_h + 1)
	for b in _bar_nodes: b.visible = bar_h > 0.5
	_skip.visible = m.in_cinema and m.playing() and not menu_open()
	if _skip.visible: _skip.position = Vector2(size.x - _skip.size.x - 40, size.y - bar_h * 0.5 - _skip.size.y * 0.5 - 2)
	_line_a = move_toward(_line_a, 1.0 if m.talking() and not menu_open() and option("sous_titres") else 0.0, real * 7.0)
	_line.modulate.a = _line_a
	_line.reset_size()
	_line.position = Vector2(safe.size.x * 0.5 - _line.size.x * 0.5, safe.size.y - 34 - _line.size.y - maxf(0.0, bar_h - 24))
	_objective_tick(real)
	_tip_t = maxf(0.0, _tip_t - real)
	_tip.modulate.a = move_toward(_tip.modulate.a, 1.0 if _tip_t > 0.0 and overlay.alpha > 0.5 else 0.0, real * 4.0)
	_tip.position.y = 146.0 if _timer.visible else 112.0
	_toasts.visible = not menu_open()
	_shade(real)
	_toasts.position = Vector2(safe.size.x - _toasts.size.x - 12, 74)
	if _vig_t > 0.0: _vig_t -= real
	else: _vignette.visible = false

## Ombre douce sous les textes : lisibles sur la neige comme en plein ciel, sans cadre.
func _shade(_dt: float) -> void:
	var r := Rect2()
	for l in [_objective, _timer if _timer.visible else null, _tip if _tip.modulate.a > 0.02 else null]:
		if l == null or l.modulate.a < 0.02 or l.size.x < 4.0: continue
		var b := Rect2(l.position, l.size)
		r = b if r.size == Vector2.ZERO else r.merge(b)
	_shades[0].visible = r.size.x > 24.0 and _objective_key != "" or _tip.modulate.a > 0.02
	r = r.grow_individual(r.size.x * 0.3 + 40, r.size.y * 0.3 + 26, r.size.x * 0.3 + 40, r.size.y * 0.3 + 26)
	_shades[0].position = r.position
	_shades[0].size = r.size
	_shades[0].modulate.a = maxf(_objective.modulate.a, _tip.modulate.a)
	_shades[1].visible = _line_a > 0.01 and _bars < 0.6
	var w := minf(_line.size.x, S.font(&"texte").get_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _text.get_theme_font_size(&"font_size")).x)
	var q := Rect2(_line.position.x + (_line.size.x - w) * 0.5, _line.position.y, w, _line.size.y).grow_individual(w * 0.18 + 60, 38, w * 0.18 + 60, 38)
	_shades[1].position = q.position
	_shades[1].size = q.size
	_shades[1].modulate.a = _line_a

func _objective_tick(dt: float) -> void:
	var m := Game.missions
	var run: Node3D = m.runner if m.runner.active else (m.world.event if m.world.event_id != &"" and m.world.event.active else null)
	var t: String = run.text() if run else ""
	if t != _objective_key:
		_objective_a = move_toward(_objective_a, 0.0, dt * 8.0)
		if _objective_a <= 0.0:
			_objective_key = t
			_objective_text.text = t
	else: _objective_a = move_toward(_objective_a, 1.0 if t != "" else 0.0, dt * 5.0)
	_objective.modulate.a = _objective_a * overlay.alpha
	_objective.position.x = 20.0 - 14.0 * (1.0 - _objective_a)
	_objective_count.text = run.count() if run and t == _objective_key else ""
	_timer.visible = run != null and run.time_left > 0.0
	if _timer.visible:
		var s: float = run.time_left
		_timer.text = "%d:%02d" % [int(s / 60.0), int(s) % 60] if s >= 10.0 else ("%.1f" % s).replace(".", ",")
		_timer.add_theme_color_override(&"font_color", S.DANGER if s < 12.0 else S.PAPER)
		_timer.modulate.a = overlay.alpha

var _vig_t := 0.0
func vignette(f: float) -> void:
	_vignette.visible = true
	_vig_t = 0.1
	(_vignette.material as ShaderMaterial).set_shader_parameter(&"force", f)

func flash(c: Color, d: float) -> void:
	_flash.color = c
	var t := create_tween()
	t.tween_interval(d * 0.25)
	t.tween_property(_flash, "color:a", 0.0, d * 0.75).set_ease(Tween.EASE_IN)

# --- Messages -------------------------------------------------------------------------------------------------------

func _on_line(who: String, text: String, _d: float) -> void:
	if who == "": return
	const Story := preload("res://missions/story.gd")
	_who.text = Story.name_of(who)
	_who.add_theme_color_override(&"font_color", Story.color(who))
	_text.text = text

func toast(title: String, text: String, icon: String) -> void:
	while _toasts.get_child_count() > 2: _toasts.get_child(0).free()
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override(&"separation", 12)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", -3)
	var a := S.outlined(S.label(title, 22, &"nom", S.PAPER))
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(a)
	if text != "":
		var b := S.outlined(S.label(text, 18, &"texte", S.SOFT, true))
		b.custom_minimum_size.x = 330
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		col.add_child(b)
	row.add_child(col)
	var i := TextureRect.new()
	i.texture = S.icon(icon)
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	i.custom_minimum_size = Vector2(30, 30)
	i.modulate = S.GOLD
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(i)
	_toasts.add_child(row)
	row.modulate.a = 0.0
	var t := row.create_tween()
	t.tween_property(row, "modulate:a", 1.0, 0.25)
	t.tween_interval(3.6)
	t.tween_property(row, "modulate:a", 0.0, 0.5)
	t.tween_callback(row.queue_free)

func tip(text: String) -> void:
	if text == "": _tip_t = 0.0; return
	_tip.text = text
	_tip_t = 4.0 + text.length() * 0.05

func _on_mission_started(d: Dictionary) -> void: menus.card.call_deferred(d)

func _on_found(kind: StringName, title: String, text: String) -> void:
	if kind == &"fragment": toast(title, text, "fragment")
	else: menus.note(title, text, "notes" if kind == &"journal" else "eye")

# --- Entrées --------------------------------------------------------------------------------------------------------

func _on_action(a: StringName) -> void:
	if not _ready_done: return
	if a == &"pause": toggle_pause()
	elif a == &"map" and Game.missions.playing() and not menu_open(): _tap_release(&"map"); menus.open(&"carte")
	elif a == &"map" and menus.current == &"carte": menus.back()

func _tap_release(_a: StringName) -> void: controls.release_all()

func toggle_pause() -> void:
	if menu_open(): menus.back()
	elif Game.missions.playing():
		controls.release_all()
		menus.open(&"pause")

func _input(e: InputEvent) -> void:
	if not _ready_done: return
	if menus.current == &"carte":
		if menus.map_input(e): get_viewport().set_input_as_handled()
		return
	if menus.current == &"boutons":
		if controls.handle(e): get_viewport().set_input_as_handled()
		return
	if menu_open(): return
	var m := Game.missions
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		if m.in_cinema or not m.playing():
			if e is InputEventScreenTouch and e.pressed and m.talking() and not Rect2(_skip.global_position, _skip.size).grow(10).has_point(e.position): m.skip_line()
			return
		if controls.handle(e): get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST: if _ready_done: _go_back()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			# Appel entrant, volet de notifications : on lâche tout et on met en pause.
			if not _ready_done: return
			controls.release_all()
			if OS.get_name() == "Android" and Game.missions.playing() and not menu_open(): menus.open(&"pause")

func _go_back() -> void:
	if menus.current == &"titre": get_tree().quit()
	else: toggle_pause()
