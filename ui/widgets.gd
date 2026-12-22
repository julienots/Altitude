extends RefCounted
## Éléments de menu dessinés au trait : entrée de liste, icône, curseur, bascule, choix en ligne, carte d'aptitude.
const S := preload("res://ui/style.gd")

class Entry extends Button:
	## Ligne de menu : le texte, et un filet doré qui se déploie quand on la touche.
	var icon_name := ""
	var note := "":
		set(v): note = v; _fit()
	var big := 28
	var center := false
	var picked := false
	var _u := 0.0
	var _seen := 0.0
	func _init(t := "", size_px := 28, icon_id := "") -> void:
		text = t
		big = size_px
		icon_name = icon_id
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(120, maxf(52.0, size_px * 1.9))
		for s in [&"normal", &"hover", &"pressed", &"disabled", &"focus", &"hover_pressed"]: add_theme_stylebox_override(s, S.empty())
		for c in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_disabled_color", &"font_focus_color", &"font_hover_pressed_color"]: add_theme_color_override(c, Color.TRANSPARENT)
		add_theme_font_override(&"font", S.font(&"texte"))
		add_theme_font_size_override(&"font_size", size_px)
		pressed.connect(func() -> void: Sound.ui(&"ui_valide"))
		_fit()
	func _fit() -> void:
		var w := S.font(&"texte").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x + (big * 1.5 if icon_name != "" else 0.0) + 30.0
		if note != "": w = maxf(w, S.font(&"texte").get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + (big * 1.5 if icon_name != "" else 0.0) + 24.0)
		custom_minimum_size = Vector2(maxf(120.0, w), maxf(52.0, big * 1.9) + (18.0 if note != "" else 0.0))
	func _process(dt: float) -> void:
		var to := 1.0 if button_pressed or is_pressed() or picked else (0.55 if is_hovered() and not disabled else 0.0)
		if not is_equal_approx(_u, to): _u = move_toward(_u, to, dt * 7.0); queue_redraw()
	func _draw() -> void:
		var x := 1.0 + _u * 12.0
		var col := Color(S.PAPER.lerp(S.GOLD, _u), 0.38 if disabled else 1.0)
		var y := size.y * 0.5 + big * 0.34 - (9.0 if note != "" else 0.0)
		var tw := S.font(&"texte").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
		if center: x = (size.x - tw - (big * 1.4 if icon_name != "" else 0.0)) * 0.5
		if icon_name != "":
			S.draw_icon(self, icon_name, Vector2(x + big * 0.5, size.y * 0.5 - (9.0 if note != "" else 0.0)), big * 1.0, col)
			x += big * 1.45
		draw_string(S.font(&"texte"), Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, col)
		if note != "": draw_string(S.font(&"texte"), Vector2(x, y + 24), note, HORIZONTAL_ALIGNMENT_LEFT, size.x - x, 17, Color(S.PAPER, 0.6))
		var a := Vector2(1 if not center else x, size.y - 5)
		draw_line(a, a + Vector2(24, 0), Color(S.PAPER, 0.16), 1.2, true)
		if _u > 0.01: draw_line(a, a + Vector2((tw + 24) * _u, 0), Color(S.GOLD, 0.95), 1.8, true)

class Round extends Button:
	var icon_name := ""
	var accent := S.PAPER
	var filled := 0.0
	var _u := 0.0
	func _init(i: String, d := 56.0) -> void:
		icon_name = i
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(d, d)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for s in [&"normal", &"hover", &"pressed", &"disabled", &"focus", &"hover_pressed"]: add_theme_stylebox_override(s, S.empty())
		pressed.connect(func() -> void: Sound.ui(&"ui_valide"))
	func _process(dt: float) -> void:
		var to := 1.0 if is_pressed() else 0.0
		if not is_equal_approx(_u, to): _u = move_toward(_u, to, dt * 8.0); queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2
		draw_circle(c, r, Color(S.INK, 0.4), true, -1.0, true)
		if filled > 0.0 or _u > 0.0: draw_circle(c, r, Color(accent, maxf(filled, _u * 0.3)), true, -1.0, true)
		draw_arc(c, r, 0, TAU, 56, Color(accent, 0.6 if not disabled else 0.2), 1.5, true)
		S.draw_icon(self, icon_name, c, r * 1.05, Color(S.PAPER, 1.0 if not disabled else 0.35))

class Slide extends Control:
	signal changed(v: float)
	signal released
	var low := 0.0
	var high := 1.0
	var step := 0.05
	var value := 0.5
	var show := Callable()
	var _hold := false
	func _init(a: float, b: float, v: float, st := 0.05) -> void:
		low = a; high = b; value = v; step = st
		custom_minimum_size = Vector2(300, 52)
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_hold = e.pressed
			if e.pressed: _set_at(e.position.x)
			else: released.emit()
			accept_event()
		elif e is InputEventMouseMotion and _hold: _set_at(e.position.x); accept_event()
	func _set_at(x: float) -> void:
		var v := snappedf(lerpf(low, high, clampf((x - 14.0) / (size.x - 90.0), 0.0, 1.0)), step)
		if is_equal_approx(v, value): return
		value = v
		changed.emit(v)
		queue_redraw()
	func _draw() -> void:
		var w := size.x - 90.0
		var y := size.y * 0.5
		var u := inverse_lerp(low, high, value)
		draw_line(Vector2(14, y), Vector2(14 + w, y), S.HAIR, 2.0, true)
		draw_line(Vector2(14, y), Vector2(14 + w * u, y), S.GOLD, 2.4, true)
		draw_circle(Vector2(14 + w * u, y), 14 if _hold else 11, S.INK, true, -1.0, true)
		draw_arc(Vector2(14 + w * u, y), 14 if _hold else 11, 0, TAU, 36, S.GOLD, 2.2, true)
		var t: String = show.call(value) if show.is_valid() else "%d %%" % int(roundf(u * 100))
		S.write(self, Vector2(size.x - 4, y + 7), t, 20, S.PAPER, &"texte", HORIZONTAL_ALIGNMENT_RIGHT, 0)

class Switch extends Control:
	signal changed(v: bool)
	var value := false
	var _u := 0.0
	func _init(v: bool) -> void:
		value = v
		_u = float(v)
		custom_minimum_size = Vector2(76, 52)
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			value = not value
			changed.emit(value)
			Sound.ui(&"ui_onglet")
			accept_event()
	func _process(dt: float) -> void:
		if not is_equal_approx(_u, float(value)): _u = move_toward(_u, float(value), dt * 7.0); queue_redraw()
	func _draw() -> void:
		var y := size.y * 0.5
		var a := Vector2(18, y)
		var b := Vector2(54, y)
		draw_line(a, b, Color(S.PAPER.lerp(S.GOLD, _u), 0.35 + 0.5 * _u), 2.0, true)
		var c := a.lerp(b, _u)
		draw_circle(c, 11, S.INK.lerp(S.GOLD, _u), true, -1.0, true)
		draw_arc(c, 11, 0, TAU, 32, S.PAPER.lerp(S.GOLD, _u), 2.0, true)

class Segments extends Control:
	signal changed(i: int)
	var items: Array = []
	var index := 0
	func _init(list: Array, i: int) -> void:
		items = list
		index = i
		custom_minimum_size = Vector2(110.0 * list.size(), 52)
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			var i := clampi(int(e.position.x / (size.x / items.size())), 0, items.size() - 1)
			if i != index: index = i; changed.emit(i); queue_redraw()
			Sound.ui(&"ui_onglet")
			accept_event()
	func _draw() -> void:
		var w := size.x / items.size()
		for i in items.size():
			var on := i == index
			var c := Vector2(w * (i + 0.5), size.y * 0.5 + 7)
			S.write(self, c, items[i], 20, S.PAPER if on else Color(S.PAPER, 0.5), &"gras" if on else &"texte", HORIZONTAL_ALIGNMENT_CENTER, 0)
			var half := S.font(&"gras").get_string_size(items[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x * 0.5
			if on: draw_line(c + Vector2(-half, 12), c + Vector2(half, 12), S.GOLD, 2.0, true)

class Skill extends Button:
	var id: StringName
	var _u := 0.0
	var chosen := false
	func _init(k: StringName) -> void:
		id = k
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(92, 92)
		for s in [&"normal", &"hover", &"pressed", &"disabled", &"focus", &"hover_pressed"]: add_theme_stylebox_override(s, S.empty())
	func _process(dt: float) -> void:
		var to := float(chosen)
		if not is_equal_approx(_u, to): _u = move_toward(_u, to, dt * 6.0); queue_redraw()
	func _draw() -> void:
		var pr = Game.missions.progress
		var c := size * 0.5
		var own: bool = pr.has(id)
		var can: bool = pr.can_buy(id)
		var r := 34.0
		var col := S.GOLD if own else (S.PAPER if can else Color(S.PAPER, 0.32))
		draw_circle(c, r, Color(S.GOLD, 0.16) if own else Color(S.INK, 0.45), true, -1.0, true)
		draw_arc(c, r, 0, TAU, 64, col, 2.0 if own else 1.4, true)
		if can and not own: draw_arc(c, r + 5, -PI / 2, -PI / 2 + TAU * 0.2, 24, S.GOLD, 2.0, true)
		if _u > 0.0: draw_arc(c, r + 8.0, 0, TAU, 64, Color(S.PAPER, 0.8 * _u), 1.6, true)
		S.draw_icon(self, pr.SKILLS[id].icone, c, 34, col)

class Swatch extends Button:
	## Teinte d'armure : une plaque facettée, comme un fragment.
	var tint: Dictionary
	var owned := false
	var worn := false
	func _init(t: Dictionary, o: bool, w: bool) -> void:
		tint = t; owned = o; worn = w
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(96, 110)
		for s in [&"normal", &"hover", &"pressed", &"disabled", &"focus", &"hover_pressed"]: add_theme_stylebox_override(s, S.empty())
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 44)
		var p := PackedVector2Array([c + Vector2(-20, -30), c + Vector2(18, -34), c + Vector2(32, 2), c + Vector2(4, 36), c + Vector2(-30, 12)])
		var base: Color = tint.apercu if owned else Color(0.2, 0.22, 0.25)
		for i in 5:
			var tri := PackedVector2Array([c, p[i], p[(i + 1) % 5]])
			draw_colored_polygon(tri, base.lightened(0.16 * (i % 3)) if owned else base.darkened(0.08 * i))
		var edge := p.duplicate()
		edge.append(p[0])
		draw_polyline(edge, S.GOLD if worn else Color(S.PAPER, 0.6 if owned else 0.25), 2.4 if worn else 1.4, true)
		if not owned: S.draw_icon(self, "lock", c, 24, Color(S.PAPER, 0.7))
		S.write(self, Vector2(size.x * 0.5, 104), tint.nom, 16, Color(S.PAPER, 1.0 if owned else 0.5), &"gras" if worn else &"texte", HORIZONTAL_ALIGNMENT_CENTER, 0)
