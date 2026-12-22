extends Control
## Joystick flottant : naît sous le pouce, suit s'il s'éloigne, et déclenche l'accélération quand on pousse au-delà du cercle.
const S := preload("res://ui/style.gd")
const RADIUS := 74.0
var active := false
var base := Vector2.ZERO
var knob := Vector2.ZERO
var value := Vector2.ZERO
var rushing := false
var home := Vector2.ZERO
var size_factor := 1.0
var opacity := 1.0
var _a := 0.0

func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE

func press(at: Vector2) -> void:
	active = true
	base = at
	knob = at
	value = Vector2.ZERO

func drag(at: Vector2, can_rush: bool) -> void:
	knob = at
	var r := RADIUS * size_factor
	var d := at - base
	if d.length() > r * 2.1: base = at - d.normalized() * r * 2.1
	d = at - base
	var n := d.length() / r
	value = d.normalized() * clampf(inverse_lerp(0.12, 0.96, n), 0.0, 1.0) if n > 0.12 else Vector2.ZERO
	var forward := d.normalized().dot(Vector2.UP) > 0.5
	if not can_rush: rushing = false
	elif rushing: rushing = n > 1.12
	else: rushing = n > 1.5 and forward

func release() -> void:
	active = false
	value = Vector2.ZERO
	rushing = false

func animate(dt: float) -> void:
	_a = move_toward(_a, 1.0 if active else 0.0, dt * 8.0)
	if not active: base = base.lerp(home, 1.0 - exp(-12.0 * dt)); knob = base
	queue_redraw()

func _draw() -> void:
	var r := RADIUS * size_factor
	var o := lerpf(0.34, 1.0, _a) * opacity
	draw_circle(base, r, Color(S.INK, 0.22 * o), true, -1.0, true)
	draw_arc(base, r, 0, TAU, 80, Color(S.PAPER, 0.42 * o), 1.5, true)
	var d := (knob - base).limit_length(r * (1.5 if rushing else 1.0))
	if value.length() > 0.05:
		var a := d.angle()
		draw_arc(base, r, a - 0.42, a + 0.42, 20, Color(S.GOLD if rushing else S.PAPER, 0.95 * o), 3.0, true)
	else:
		for i in 4: draw_arc(base, r - 7, TAU * i / 4 - 0.05, TAU * i / 4 + 0.05, 4, Color(S.PAPER, 0.6 * o), 2.0, true)
	draw_circle(base + d, 25.0 * size_factor, Color(S.PAPER, 0.16 * o), true, -1.0, true)
	draw_arc(base + d, 25.0 * size_factor, 0, TAU, 40, Color(S.GOLD if rushing else S.PAPER, 0.9 * o), 1.8, true)
	if rushing:
		for i in 2: draw_polyline(PackedVector2Array([base + Vector2(-11, -r - 14 - i * 10), base + Vector2(0, -r - 23 - i * 10), base + Vector2(11, -r - 14 - i * 10)]), Color(S.GOLD, o * (0.9 - i * 0.35)), 2.4, true)
