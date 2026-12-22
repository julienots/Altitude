extends Control
## Bouton rond dessiné au trait. Le toucher est géré par controls.gd (plusieurs doigts) ; ici, seulement l'état et l'aspect.
const S := preload("res://ui/style.gd")
var action: StringName
var icon := ""
var label := ""
var radius := 40.0
var shown := false
var pressed := false
var cooldown := 0.0        # 1 = vient d'être utilisé, 0 = prêt
var ready_flash := 0.0
var charge := -1.0         # progression d'une action maintenue
var dim := false           # utilisable mais pas maintenant
var accent := S.PAPER
var tag := ""              # texte sous le bouton
var goal := Vector2.ZERO
var opacity := 1.0
var _a := 0.0
var _p := 0.0
var _key := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	visible = false

func hit(at: Vector2) -> bool:
	return shown and _a > 0.35 and at.distance_to(global_position) < maxf(radius * scale.x * 1.18, 34.0)

func animate(dt: float) -> void:
	var to := 1.0 if shown else 0.0
	_a = move_toward(_a, to, dt * (7.0 if shown else 9.0))
	_p = move_toward(_p, float(pressed), dt * (16.0 if pressed else 7.0))
	ready_flash = maxf(0.0, ready_flash - dt * 2.2)
	visible = _a > 0.01
	if not visible: position = goal; return
	position = position.lerp(goal, 1.0 - exp(-14.0 * dt))
	var e := 1.0 - pow(1.0 - _a, 3.0)
	modulate.a = e * opacity * (0.45 if dim else 1.0)
	scale = Vector2.ONE * (lerpf(0.72, 1.0, e) - 0.07 * _p)
	var k := "%s|%s|%.2f|%.2f|%.2f|%.2f|%s|%s" % [icon, tag, _p, cooldown, ready_flash, charge, radius, accent]
	if k != _key: _key = k; queue_redraw()

func _draw() -> void:
	var r := radius
	# Fond : ombre douce, pas un disque plein.
	draw_circle(Vector2.ZERO, r, Color(S.INK, 0.30 + 0.16 * _p), true, -1.0, true)
	draw_circle(Vector2.ZERO, r * 0.86, Color(S.INK, 0.10), true, -1.0, true)
	if _p > 0.01: draw_circle(Vector2.ZERO, r * lerpf(0.5, 0.97, _p), Color(accent, 0.20 * _p), true, -1.0, true)
	var ready := cooldown <= 0.001
	draw_arc(Vector2.ZERO, r, 0, TAU, 72, Color(accent, (0.55 if ready else 0.18) + 0.4 * _p), 1.6, true)
	if not ready: draw_arc(Vector2.ZERO, r, -PI / 2, -PI / 2 + TAU * (1.0 - cooldown), 64, Color(accent, 0.95), 2.6, true)
	if charge >= 0.0: draw_arc(Vector2.ZERO, r + 5.0, -PI / 2, -PI / 2 + TAU * maxf(charge, 0.001), 64, S.GOLD, 3.4, true)
	if ready_flash > 0.0: draw_arc(Vector2.ZERO, r + (1.0 - ready_flash) * 12.0, 0, TAU, 64, Color(accent, ready_flash * 0.8), 1.8, true)
	S.draw_icon(self, icon, Vector2.ZERO, r * 1.08, Color(accent if _p > 0.3 else S.PAPER, 1.0 if ready else 0.42))
	if tag != "": S.write(self, Vector2(0, r + 21), tag, 17, S.PAPER, &"gras", HORIZONTAL_ALIGNMENT_CENTER)
