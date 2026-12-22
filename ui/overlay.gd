extends Control
## Tout ce qui se dessine par-dessus l'action : boussole, repères, viseur, verrouillage, coups reçus, menaces, combo, vie, énergie, boss.
const S := preload("res://ui/style.gd")
const KINDS := {
	&"but": ["target", S.GOLD], &"action": ["hand-finger", S.GOLD], &"histoire": ["star", S.GOLD], &"civil": ["heart", S.GOOD], &"abri": ["shield", S.GOOD], &"feu": ["flame", Color("ff9a5c")],
	&"ennemi": ["", S.DANGER], &"garde": ["eye", S.DANGER], &"cible": ["crosshair", S.DANGER], &"anneau": ["anneau", S.SKY], &"defi": ["trophy", S.SKY], &"repere": ["map-pin", S.PAPER]}
const CARDINALS := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SO", 270: "O", 315: "NO"}

var hud: Control
var alpha := 0.0
var _health := 1.0
var _ghost := 1.0            # traînée de vie perdue
var _energy := 1.0
var _vital := 1.0            # visibilité des jauges
var _hits: Array = []        # {dir, t}
var _marks := []             # coups portés
var _combo := 0
var _combo_t := 0.0
var _barks: Array = []
var _low := 0.0
var _lock_a := 0.0
var _boss_a := 0.0
var _boss_health := 1.0
var _boss: Enemy
var _dodge_t := 0.0
var _saved_t := 0.0
var _place := ""
var _place_t := 0.0
var _place_in := 0.0
var _speed := 0.0
var _suspicion := 0.0

func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE

func bind() -> void:
	var p := Game.player
	p.damaged.connect(_on_hit)
	p.struck.connect(func(_t: Node, h: Hit) -> void: _marks.append({"t": 0.0, "heavy": h.heavy}))
	p.combo_changed.connect(func(n: int) -> void:
		if n > _combo: _combo_t = 1.0
		_combo = n)
	p.perfect_dodge.connect(func() -> void: _dodge_t = 1.0)
	Game.missions.barked.connect(func(w: Node3D, t: String) -> void:
		_barks = _barks.filter(func(b): return b.who != w)
		_barks.append({"who": w, "text": t, "t": 3.2}))
	Game.missions.saved.connect(func() -> void: _saved_t = 1.6)

func _on_hit(h: Hit) -> void:
	if h.kind == &"fall": return
	var from: Vector3 = h.source.global_position if h.source is Node3D and h.source != Game.player else Game.player.global_position - h.direction * 4.0
	_hits.append({"from": from, "t": 0.0, "heavy": h.heavy})
	if _hits.size() > 5: _hits.pop_front()

func _process(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, 0.05)
	var m := Game.missions
	var on: bool = m != null and m.playing() and not m.in_cinema and not hud.menu_open()
	alpha = move_toward(alpha, 1.0 if on else 0.0, real * 5.0)
	visible = alpha > 0.01 or not _barks.is_empty()
	if not visible or Game.player == null: return
	var p := Game.player
	var h := p.health / maxf(p.max_health, 1.0)
	_health = lerpf(_health, h, 1.0 - exp(-18.0 * real))
	_ghost = maxf(_health, move_toward(_ghost, _health, real * 0.35))
	_energy = lerpf(_energy, (p.powers.energy / 100.0) if p.powers else 1.0, 1.0 - exp(-12.0 * real))
	var needed: bool = h < 0.995 or _energy < 0.97 or hud.controls.combat
	_vital = move_toward(_vital, 1.0 if needed else 0.75, real * 2.0)
	_low = move_toward(_low, 1.0 if h < 0.28 and h > 0.0 else 0.0, real * 2.0)
	for l in [_hits, _marks]: for e in l: e.t += real
	_hits = _hits.filter(func(e): return e.t < 1.1)
	_marks = _marks.filter(func(e): return e.t < 0.28)
	for b in _barks: b.t -= real
	_barks = _barks.filter(func(b): return b.t > 0.0 and is_instance_valid(b.who))
	_combo_t = maxf(0.0, _combo_t - real * 3.0)
	_dodge_t = maxf(0.0, _dodge_t - real)
	_saved_t = maxf(0.0, _saved_t - real)
	_lock_a = move_toward(_lock_a, 1.0 if p.lock_target else 0.0, real * 7.0)
	if m.boss != null: _boss = m.boss
	_boss_a = move_toward(_boss_a, 1.0 if m.boss != null else 0.0, real * 2.5)
	if is_instance_valid(_boss): _boss_health = lerpf(_boss_health, _boss.health / _boss.max_health, 1.0 - exp(-10.0 * real))
	_speed = lerpf(_speed, p.speed, 1.0 - exp(-6.0 * real))
	_suspicion = lerpf(_suspicion, maxf(m.suspicion, 0.0), 1.0 - exp(-10.0 * real))
	_place_in -= real
	if _place_in <= 0.0 and Game.city:
		_place_in = 1.0
		var d := Game.city.district(p.global_position)
		if d != _place: _place = d; _place_t = 4.5
	_place_t = maxf(0.0, _place_t - real)
	queue_redraw()

func _draw() -> void:
	if Game.player == null or Game.camera == null: return
	_draw_barks()
	if alpha <= 0.01: return
	if hud.menus.announcing():
		_draw_vitals()
		return
	_draw_low()
	_draw_markers()
	_draw_threats()
	_draw_reticle()
	_draw_hits()
	_draw_compass()
	_draw_vitals()
	_draw_boss()
	_draw_combo()
	if Game.missions.suspicion >= 0.0: _draw_suspicion()
	if not Game.missions.bar.is_empty(): _draw_bar()
	if _place_t > 0.0 and _boss_a <= 0.01: S.write(self, Vector2(size.x * 0.5, 100), _place.to_upper(), 18, Color(S.PAPER, minf(1.0, _place_t) * minf(1.0, (4.5 - _place_t) * 2.0) * alpha * 0.9), &"nom", HORIZONTAL_ALIGNMENT_CENTER)
	if _saved_t > 0.0: S.write(self, Vector2(size.x - 190, 40), "Sauvegardé", 16, Color(S.PAPER, minf(1.0, _saved_t) * 0.6 * alpha), &"texte", HORIZONTAL_ALIGNMENT_RIGHT)

## Projette un point du monde ; hors champ, ramène au bord sur une ellipse.
func project(at: Vector3, margin := 62.0) -> Dictionary:
	var cam := Game.camera
	var c := size * 0.5
	var behind := cam.is_position_behind(at)
	var s: Vector2 = cam.unproject_position(at) - global_position
	if behind: s = c + (c - s).normalized() * size.length()
	var inside := not behind and s.x > margin and s.x < size.x - margin and s.y > margin and s.y < size.y - margin
	if inside: return {"at": s, "in": true, "angle": 0.0}
	var d := (s - c)
	if d.length() < 1.0: d = Vector2.DOWN
	var a := d.angle()
	var e := Vector2(size.x * 0.5 - margin * 1.6, size.y * 0.5 - margin * 1.5)
	var k := 1.0 / sqrt(pow(cos(a) / e.x, 2) + pow(sin(a) / e.y, 2))
	var at_edge := c + Vector2(cos(a), sin(a)) * k
	# Les pouces occupent les deux coins du bas : on glisse le repère à côté.
	var f: float = hud.controls.factor()
	if at_edge.x > size.x - 402 * f and at_edge.y > size.y - 312 * f: at_edge.x = size.x - 402 * f
	elif at_edge.x > size.x - 172 * f and at_edge.y > size.y - 492 * f: at_edge.x = size.x - 172 * f
	if at_edge.x < 262 * f and at_edge.y > size.y - 252 * f: at_edge.y = size.y - 252 * f
	return {"at": at_edge, "in": false, "angle": a}

func _draw_markers() -> void:
	var p := Game.player.global_position
	# Un seul départ de défi à la fois dans le champ : le plus proche. La carte montre les autres.
	var near_race := 160.0
	for k in Game.missions.markers:
		var e: Dictionary = Game.missions.markers[k]
		if e.kind == &"defi": near_race = minf(near_race, p.distance_to(Game.missions.marker_pos(e)) + 0.1)
	for k in Game.missions.markers:
		var e: Dictionary = Game.missions.markers[k]
		var at: Vector3 = Game.missions.marker_pos(e)
		if not at.is_finite(): continue
		# En mission ou en plein combat, la suite attend.
		if e.kind in [&"defi", &"histoire"] and (hud.controls.combat or Game.missions.runner.active or Game.missions.world.event_id != &""): continue
		if e.kind == &"defi" and p.distance_to(at) > near_race: continue
		var style: Array = KINDS.get(e.kind, KINDS[&"but"])
		var d := p.distance_to(at)
		var r := project(at)
		var col := Color(style[1], alpha)
		if e.kind == &"ennemi":
			# Un adversaire visible n'a pas besoin d'étiquette ; hors champ, une simple pointe.
			if r["in"]:
				if d > 25.0: draw_circle(r.at, 3.0, col, true, -1.0, true)
			elif d < 90.0 or Game.missions.boss == e.get("node") or e.get("node") is AnimatableBody3D: _pointer(r.at, r.angle, Color(col, 0.75 * alpha))
			if e.get("node") is AnimatableBody3D and r["in"]: S.diamond(self, r.at, 8, col); S.write(self, r.at + Vector2(0, 30), S.meters(d), 17, col, &"gras", HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var near := clampf(inverse_lerp(3.0, 9.0, d), 0.35, 1.0)
		if e.kind in [&"defi", &"repere"]: near *= 0.85
		col.a *= near
		draw_circle(r.at, 17, Color(S.INK, 0.42 * col.a), true, -1.0, true)
		S.diamond(self, r.at, 21, col)
		if style[0] != "": S.draw_icon(self, style[0], r.at, 19, col)
		if not r["in"]: _pointer(r.at + Vector2.from_angle(r.angle) * 27, r.angle, col)
		elif d > 6.0: S.write(self, r.at + Vector2(0, 41), S.meters(d), 17, Color(S.PAPER, col.a), &"gras", HORIZONTAL_ALIGNMENT_CENTER)
		if r["in"] and e.label != "" and d < 400.0: S.write(self, r.at + Vector2(0, -29), e.label, 18, Color(S.PAPER, col.a), &"gras", HORIZONTAL_ALIGNMENT_CENTER)

func _pointer(at: Vector2, a: float, col: Color, s := 9.0) -> void:
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	draw_polyline(PackedVector2Array([at - d * s * 0.5 + n * s, at + d * s * 0.6, at - d * s * 0.5 - n * s]), col, 2.4, true)

func _draw_threats() -> void:
	for e in get_tree().get_nodes_in_group(&"ennemis"):
		if e.threat_left <= 0.0 or e.out: continue
		var u: float = 1.0 - e.threat_left / maxf(e.threat_total, 0.05)
		var col := Color(S.DANGER if e.threat_hard else S.GOLD, alpha * smoothstep(0.0, 0.2, u))
		var r := project(e.chest(), 20.0)
		if r["in"]:
			var d: float = Game.camera.global_position.distance_to(e.chest())
			var rad := clampf(420.0 / maxf(d, 1.0), 16.0, 58.0)
			# Le cercle se referme sur l'adversaire : au contact, le coup part.
			draw_arc(r.at, lerpf(rad * 2.0, rad * 0.75, u), 0, TAU, 56, Color(col, col.a * 0.85), 2.2 if not e.threat_hard else 3.2, true)
		else:
			var a: float = r.angle
			var c := size * 0.5 + Vector2.from_angle(a) * Vector2(size.y * 0.33, size.y * 0.33)
			_pointer(c, a, col, 15.0)
			draw_arc(size * 0.5, size.y * 0.33 - 14, a - 0.16, a + 0.16, 12, col, 2.0 + 2.0 * u, true)

func _draw_reticle() -> void:
	var p := Game.player
	var c := size * 0.5
	if p.suited and p.lock_target == null:
		var aiming := p.powers != null and p.powers.active != &""
		var a := alpha * (0.95 if aiming else (0.6 if hud.controls.combat or p.flying else 0.28))
		draw_circle(c, 1.9, Color(S.PAPER, a), true, -1.0, true)
		if aiming or hud.controls.combat:
			var g := 9.0 if aiming else 14.0
			for i in 4:
				var d := Vector2.from_angle(PI / 2 * i + PI / 4)
				draw_line(c + d * g, c + d * (g + 6), Color(S.PAPER, a * 0.8), 1.6, true)
	for m in _marks:
		var u: float = m.t / 0.28
		for i in 4:
			var d := Vector2.from_angle(PI / 2 * i + PI / 4)
			draw_line(c + d * (8 + 10 * u), c + d * (17 + 13 * u), Color(S.GOLD if m.heavy else S.PAPER, (1.0 - u) * alpha), 2.6 if m.heavy else 1.8, true)
	var t := p.lock_target
	if t and _lock_a > 0.0:
		var at: Vector3 = t.chest() if t is Enemy else t.global_position + Vector3.UP
		var r := project(at, 10.0)
		if r["in"]:
			var rad := clampf(300.0 / maxf(Game.camera.global_position.distance_to(at), 1.0), 18.0, 74.0) * lerpf(1.5, 1.0, _lock_a)
			var col := Color(S.GOLD, _lock_a * alpha)
			for i in 4: draw_arc(r.at, rad, PI / 2 * i + 0.35, PI / 2 * (i + 1) - 0.35, 14, col, 1.8, true)
			if t.get(&"health") != null and t.get(&"max_health") != null and t != Game.missions.boss:
				var h: float = clampf(t.health / t.max_health, 0.0, 1.0)
				draw_arc(r.at, rad + 6, PI * 0.25, PI * 0.75, 24, Color(S.INK, 0.5 * col.a), 4.0, true)
				if h > 0.01: draw_arc(r.at, rad + 6, PI * 0.75 - PI * 0.5 * h, PI * 0.75, 24, Color(S.PAPER, col.a), 2.6, true)
				S.write(self, r.at + Vector2(0, rad + 30), t.display_name if t.get(&"display_name") else "", 17, Color(S.PAPER, col.a * 0.9), &"gras", HORIZONTAL_ALIGNMENT_CENTER)
	if _dodge_t > 0.0: S.write(self, c + Vector2(0, 84 - 12 * (1.0 - _dodge_t)), "Esquive parfaite", 24, Color(S.GOLD, minf(1.0, _dodge_t * 2.0) * alpha), &"nom", HORIZONTAL_ALIGNMENT_CENTER)

func _draw_hits() -> void:
	var c := size * 0.5
	var cam := Game.camera
	for h in _hits:
		var d: Vector3 = h.from - Game.player.global_position
		var f := -cam.global_basis.z
		var a := atan2(d.x, -d.z) - atan2(f.x, -f.z) - PI / 2
		var u: float = h.t / 1.1
		var r := size.y * 0.235 + 10.0 * u
		var col := Color(S.DANGER, (1.0 - u * u) * alpha)
		draw_arc(c, r, a - 0.30, a + 0.30, 24, col, 5.0 if h.heavy else 3.2, true)
		draw_arc(c, r + 7, a - 0.14, a + 0.14, 12, Color(col, col.a * 0.5), 2.0, true)

func _draw_low() -> void:
	if _low <= 0.0: return
	var pulse := 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.006)
	hud.vignette(_low * pulse * alpha)

func _draw_compass() -> void:
	var w := minf(440.0, size.x * 0.34)
	var c := Vector2(size.x * 0.5, 36)
	var f := -Game.camera.global_basis.z
	var yaw := fposmod(rad_to_deg(atan2(f.x, -f.z)), 360.0)
	var span := 110.0
	for deg in range(0, 360, 15):
		var x := wrapf(deg - yaw, -180.0, 180.0) / span * w
		var u := absf(x) / (w * 0.5)
		if u > 1.0: continue
		var a := (1.0 - pow(u, 3.0)) * alpha
		if CARDINALS.has(deg): S.write(self, c + Vector2(x, 6), CARDINALS[deg], 19 if deg % 90 == 0 else 14, Color(S.PAPER, a * (0.95 if deg % 90 == 0 else 0.6)), &"nom", HORIZONTAL_ALIGNMENT_CENTER)
		else: draw_line(c + Vector2(x, -4), c + Vector2(x, 4), Color(S.PAPER, a * 0.4), 1.4, true)
	draw_polyline(PackedVector2Array([c + Vector2(-5, 21), c + Vector2(0, 15), c + Vector2(5, 21)]), Color(S.GOLD, alpha), 1.8, true)
	var p := Game.player.global_position
	for k in Game.missions.markers:
		var e: Dictionary = Game.missions.markers[k]
		var at: Vector3 = Game.missions.marker_pos(e)
		if not at.is_finite() or e.kind == &"ennemi" and p.distance_to(at) > 80.0: continue
		var b := rad_to_deg(atan2(at.x - p.x, -(at.z - p.z)))
		var x := clampf(wrapf(b - yaw, -180.0, 180.0) / span * w, -w * 0.5, w * 0.5)
		var col: Color = KINDS.get(e.kind, KINDS[&"but"])[1]
		if e.kind == &"ennemi": draw_circle(c + Vector2(x, -13), 2.4, Color(col, alpha * 0.9), true, -1.0, true)
		else: S.diamond(self, c + Vector2(x, -15), 5.0, Color(col, alpha), true)
	if Game.player.flying:
		var ground: float = p.y - (Game.city.floor_height(p) if Game.city else 0.0)
		S.write(self, Vector2(c.x, 72), "%d km/h   %d m" % [int(_speed * 3.6), int(maxf(0.0, ground))], 17, Color(S.PAPER, alpha * 0.8), &"gras", HORIZONTAL_ALIGNMENT_CENTER)

## Jauge fine à bouts effilés.
func _gauge(at: Vector2, w: float, u: float, col: Color, t: float, a: float) -> void:
	draw_line(at, at + Vector2(w, 0), Color(S.INK, 0.45 * a), t + 3.0, true)
	draw_line(at, at + Vector2(w, 0), Color(S.PAPER, 0.20 * a), t * 0.5, true)
	if u > 0.004: draw_line(at, at + Vector2(w * clampf(u, 0.0, 1.0), 0), Color(col, a), t, true)

func _draw_vitals() -> void:
	var a := alpha * _vital
	var pr := Game.missions.progress
	var c := Vector2(38, 40)
	draw_circle(c, 21, Color(S.INK, 0.35 * a), true, -1.0, true)
	draw_arc(c, 21, 0, TAU, 48, Color(S.PAPER, 0.25 * a), 1.4, true)
	draw_arc(c, 21, -PI / 2, -PI / 2 + TAU * clampf(float(pr.xp) / pr.need(pr.level), 0.001, 1.0), 48, Color(S.GOLD, a), 2.2, true)
	S.write(self, c + Vector2(0, 7), str(pr.level), 20, Color(S.PAPER, a), &"chiffre", HORIZONTAL_ALIGNMENT_CENTER, 3)
	var w := 190.0 + minf(60.0, (Game.player.max_health - 100.0) * 0.6)
	var at := Vector2(72, 33)
	var hc := S.PAPER.lerp(S.DANGER, clampf(inverse_lerp(0.45, 0.2, _health), 0.0, 1.0))
	_gauge(at, w, 0.0, hc, 5.0, a)
	if _ghost > _health + 0.004: draw_line(at + Vector2(w * _health, 0), at + Vector2(w * _ghost, 0), Color(S.DANGER, 0.7 * a), 5.0, true)
	if _health > 0.004: draw_line(at, at + Vector2(w * _health, 0), Color(hc, a), 5.0, true)
	if Game.player.suited:
		_gauge(at + Vector2(0, 14), w * 0.72, _energy, S.SKY, 3.0, a)
	if pr.points > 0: S.draw_icon(self, "star", at + Vector2(w + 18, 0), 17, Color(S.GOLD, a))

func _draw_boss() -> void:
	if _boss_a <= 0.01 or not is_instance_valid(_boss): return
	var a := _boss_a * alpha
	var w := minf(460.0, size.x * 0.36)
	var at := Vector2(size.x * 0.5 - w * 0.5, 104)
	S.write(self, Vector2(size.x * 0.5, 92), _boss.display_name, 22, Color(S.PAPER, a), &"nom", HORIZONTAL_ALIGNMENT_CENTER)
	_gauge(at, w, _boss_health, S.DANGER, 4.5, a)
	var n: int = _boss.phase_count() if _boss.has_method(&"phase_count") else 1
	for i in range(1, n): S.diamond(self, at + Vector2(w * i / n, 0), 4.5, Color(S.PAPER, a), true)
	var armor: float = _boss.get(&"armor") if _boss.get(&"armor") != null else 0.0
	var full: float = _boss.get(&"armor_max") if _boss.get(&"armor_max") != null else 0.0
	if full > 0.0 and armor > 0.0: _gauge(at + Vector2(0, 10), w * armor / full, 1.0, S.SKY, 2.6, a)
	elif float(_boss.get(&"weak_left") if _boss.get(&"weak_left") != null else 0.0) > 0.0: S.write(self, at + Vector2(w * 0.5, 27), "À découvert", 17, Color(S.GOLD, a), &"gras", HORIZONTAL_ALIGNMENT_CENTER)

func _draw_bar() -> void:
	var b: Dictionary = Game.missions.bar
	var u: float = b.get("valeur", 0.0)
	var danger: float = b.get("danger", 0.0)
	var col := S.GOLD
	if b.has("source"):
		if not is_instance_valid(b.source): return
		u = b.source.health / b.source.max_health
		danger = 1.0 - u if b.source.get(&"defended") else 0.0
		col = S.GOOD if b.source.get(&"defended") else S.DANGER
	var w := 300.0
	var at := Vector2(size.x * 0.5 - w * 0.5, 104)
	S.write(self, Vector2(size.x * 0.5, 93), b.nom, 18, Color(S.PAPER, alpha), &"gras", HORIZONTAL_ALIGNMENT_CENTER)
	_gauge(at, w, u, col.lerp(S.DANGER, danger), 4.0, alpha)

func _draw_combo() -> void:
	if _combo < 2: return
	var at := Vector2(size.x * 0.5 + minf(330.0, size.x * 0.24), size.y * 0.36)
	var s := 1.0 + 0.35 * _combo_t * _combo_t
	draw_set_transform(at, -0.06, Vector2.ONE * s)
	S.write(self, Vector2.ZERO, str(_combo), 54, Color(S.PAPER.lerp(S.GOLD, clampf(_combo / 12.0, 0.0, 1.0)), alpha), &"titre", HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)
	var left: float = clampf(Game.player._combo_timer / 2.6, 0.0, 1.0) if Game.player.get(&"_combo_timer") != null else 1.0
	draw_line(at + Vector2(-26, 14), at + Vector2(-26 + 52 * left, 14), Color(S.GOLD, alpha * 0.9), 2.0, true)

func _draw_suspicion() -> void:
	var c := Vector2(size.x * 0.5, 108)
	var u := _suspicion
	var col := S.PAPER.lerp(S.DANGER, u)
	var w := 34.0
	var up := PackedVector2Array()
	var down := PackedVector2Array()
	var open := lerpf(3.0, 13.0, u)
	for i in 21:
		var x := lerpf(-w, w, i / 20.0)
		var y := (1.0 - pow(x / w, 2.0)) * open
		up.append(c + Vector2(x, -y))
		down.append(c + Vector2(x, y))
	draw_polyline(up, Color(col, alpha), 2.0, true)
	draw_polyline(down, Color(col, alpha), 2.0, true)
	draw_circle(c, 2.0 + 5.0 * u, Color(col, alpha), true, -1.0, true)

func _draw_barks() -> void:
	for b in _barks:
		var head: Vector3 = b.who.global_position + Vector3.UP * 2.15
		if Game.camera.is_position_behind(head) or Game.camera.global_position.distance_to(head) > 34.0: continue
		var at: Vector2 = Game.camera.unproject_position(head) - global_position
		var f := S.font(&"texte")
		var w := f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x * 0.5 + 12
		if at.x < -w or at.x > size.x + w: continue
		at.x = clampf(at.x, w, size.x - w)
		S.write(self, at, b.text, 18, Color(S.PAPER, minf(1.0, b.t * 2.0) * maxf(alpha, 0.0)), &"texte", HORIZONTAL_ALIGNMENT_CENTER, 6)
