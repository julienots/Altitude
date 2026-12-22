extends Control
## Carte plein écran : glisser, pincer, toucher un repère pour le suivre, toucher ailleurs pour poser le sien.
const S := preload("res://ui/style.gd")
const Overlay := preload("res://ui/overlay.gd")
const World := preload("res://missions/world.gd")
const Lore := preload("res://missions/lore.gd")
signal closed
var _plan: Texture2D
var _voile := _fond()
var zoom := 1.0
var center := Vector2(0.5, 0.5)     # 0..1 sur la carte
var chosen := {}
var _fingers := {}
var _moved := 0.0
var _spread := 0.0
var _a := 0.0
var _hits: Array = []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true

func open() -> void:
	_a = 0.0
	chosen = {}
	if Game.city and Game.player: center = Game.city.world_to_map(Game.player.global_position)
	zoom = 2.6
	_clamp()

func _side() -> float: return size.y * zoom
func _to_screen(uv: Vector2) -> Vector2: return size * 0.5 + (uv - center) * _side()
func _uv(p: Vector2) -> Vector2: return center + (p - size * 0.5) / _side()
func _clamp() -> void:
	zoom = clampf(zoom, 1.0, 9.0)
	center = center.clamp(Vector2.ZERO, Vector2.ONE)

func to_world(uv: Vector2) -> Vector3:
	# L'échelle vient de la ville elle-même : on inverse world_to_map sans connaître ses bornes.
	var o := Game.city.world_to_map(Vector3.ZERO)
	var x := Game.city.world_to_map(Vector3(100, 0, 0)) - o
	var z := Game.city.world_to_map(Vector3(0, 0, 100)) - o
	var d := uv - o
	var det := x.x * z.y - z.x * x.y
	if absf(det) < 0.0000001: return Vector3.ZERO
	return Vector3((d.x * z.y - z.x * d.y) / det * 100.0, 0, (x.x * d.y - d.x * x.y) / det * 100.0)

func _process(dt: float) -> void:
	if not visible: return
	_a = minf(1.0, _a + dt * 5.0)
	queue_redraw()

func handle(e: InputEvent) -> bool:
	if e is InputEventScreenTouch:
		if e.pressed:
			_fingers[e.index] = e.position
			if _fingers.size() == 1: _moved = 0.0
			_spread = _gap()
		else:
			if _fingers.size() == 1 and _moved < 14.0 and _fingers.has(e.index): _tap(e.position - global_position)
			_fingers.erase(e.index)
			_spread = _gap()
		return true
	if e is InputEventScreenDrag and _fingers.has(e.index):
		_fingers[e.index] = e.position
		_moved += e.relative.length()
		if _fingers.size() == 1: center -= e.relative / _side()
		else:
			center -= e.relative / _side() / _fingers.size()
			var g := _gap()
			if _spread > 10.0 and g > 10.0: zoom *= g / _spread
			_spread = g
		_clamp()
		return true
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom *= 1.15 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.87
		_clamp()
		return true
	return false

func _gap() -> float:
	if _fingers.size() < 2: return 0.0
	var v := _fingers.values()
	return v[0].distance_to(v[1])

func _tap(at: Vector2) -> void:
	for h in _hits:
		if at.distance_to(h.at) < 30.0:
			chosen = h
			Game.missions.set_waypoint(h.world)
			Sound.ui(&"ui_notification")
			return
	var w := to_world(_uv(at))
	w.y = Game.city.floor_height(Vector3(w.x, 300, w.z)) if Game.city else 0.0
	if chosen.is_empty() and Game.missions.waypoint.is_finite() and Vector2(w.x, w.z).distance_to(Vector2(Game.missions.waypoint.x, Game.missions.waypoint.z)) * _side() < 30.0: Game.missions.set_waypoint(Vector3.INF)
	else: Game.missions.set_waypoint(w)
	chosen = {}
	Sound.ui(&"ui_notification")

func clear_waypoint() -> void:
	Game.missions.set_waypoint(Vector3.INF)
	chosen = {}

func places() -> Array:
	var l := []
	var m := Game.missions
	for k in m.markers:
		var e: Dictionary = m.markers[k]
		if e.kind in [&"ennemi", &"defi", &"repere"]: continue
		var at: Vector3 = m.marker_pos(e)
		if at.is_finite(): l.append({"world": at, "kind": e.kind, "nom": e.label if e.label != "" else m.runner.text()})
	if m.progress.done.has(&"prologue"):
		for r in Lore.RACES:
			var best = m.progress.medals.get(r[0])
			l.append({"world": m.world._races.get(r[0], Game.city.place(r[2]).origin), "kind": &"defi", "nom": r[1], "note": World.clock(best) if best != null else "À tenter"})
	for i in m.world.visible_items(): l.append({"world": i.pos, "kind": i.kind, "nom": {&"fragment": "Fragment d'armure", &"journal": "Journal d'Hélion", &"secret": "Quelque chose, là-haut"}[i.kind]})
	return l

func _draw() -> void:
	if Game.city == null: return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.085, 0.115, _a))
	# Le dessin ne garde pas la texture en vie : sans cette référence, elle serait libérée aussitôt et la carte resterait blanche.
	if _plan == null: _plan = Game.city.map_texture()
	var tex := _plan
	var r := Rect2(_to_screen(Vector2.ZERO), Vector2.ONE * _side())
	if tex: draw_texture_rect(tex, r, false, Color(0.86, 0.88, 0.9, _a))
	else: _grid(r)
	# Bords fondus : la carte sort de l'ombre au lieu de s'arrêter net.
	_hits.clear()
	var used: Array[Rect2] = []
	var names := []
	for p in places():
		var at := _to_screen(Game.city.world_to_map(p.world))
		if not Rect2(-40, -40, size.x + 80, size.y + 80).has_point(at): continue
		var st: Array = Overlay.KINDS.get(p.kind, {&"fragment": ["fragment", S.SKY], &"journal": ["notes", Color("ffb070")], &"secret": ["eye", S.PAPER]}.get(p.kind, ["map-pin", S.PAPER]))
		draw_circle(at, 17, Color(S.INK, 0.72 * _a), true, -1.0, true)
		S.diamond(self, at, 21, Color(st[1], _a))
		if st[0] != "": S.draw_icon(self, st[0], at, 19, Color(st[1], _a))
		if zoom > 2.0 or p.kind == &"histoire":
			# Un nom qui en recouvrirait un autre attend que l'on zoome.
			var w := S.font(&"gras").get_string_size(p.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var box := Rect2(at.x - w * 0.5 - 6, at.y + 24, w + 12, 40.0 if p.has("note") else 22.0)
			if not used.any(func(q: Rect2) -> bool: return q.intersects(box)):
				used.append(box)
				names.append([at, p])
		_hits.append(p.merged({"at": at}))
	for e in names:
		# Un voile sombre aux bouts ronds sous le nom : lisible sur un toit clair comme sur la mer.
		var large := S.font(&"gras").get_string_size(e[1].nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		if e[1].has("note"): large = maxf(large, S.font(&"texte").get_string_size(e[1].note, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
		_voile.bg_color = Color(S.INK, 0.66 * _a)
		draw_style_box(_voile, Rect2(e[0].x - large * 0.5 - 11, e[0].y + 25, large + 22, 42.0 if e[1].has("note") else 23.0))
		S.write(self, e[0] + Vector2(0, 41), e[1].nom, 17, Color(S.PAPER, _a), &"gras", HORIZONTAL_ALIGNMENT_CENTER)
		if e[1].has("note"): S.write(self, e[0] + Vector2(0, 60), e[1].note, 15, Color(S.PAPER, 0.82 * _a), &"texte", HORIZONTAL_ALIGNMENT_CENTER)
	if Game.missions.waypoint.is_finite():
		var at := _to_screen(Game.city.world_to_map(Game.missions.waypoint))
		draw_arc(at, 11 + 2 * sin(Time.get_ticks_msec() * 0.005), 0, TAU, 40, Color(S.GOLD, _a), 2.0, true)
		var me := _to_screen(Game.city.world_to_map(Game.player.global_position))
		draw_dashed_line(me, at, Color(S.GOLD, 0.6 * _a), 1.6, 8.0, true, true)
	var here := _to_screen(Game.city.world_to_map(Game.player.global_position))
	var h: float = Game.player.heading
	var f := Vector2(-sin(h), -cos(h))
	var n := f.orthogonal()
	draw_circle(here, 20, Color(S.GOLD, 0.16 * _a), true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([here + f * 14, here + n * 9 - f * 9, here - f * 4, here - n * 9 - f * 9]), Color(S.GOLD, _a))

func _grid(r: Rect2) -> void:
	# Repli tant que la ville ne fournit pas son plan : relief relevé au sol, mis en cache.
	if _relief == null: _relief = _survey()
	if _relief: draw_texture_rect(_relief, r, false, Color(1, 1, 1, _a))

static var _relief: Texture2D
func _survey() -> Texture2D:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var w := to_world(Vector2(x + 0.5, y + 0.5) / n)
			var g := Game.city.floor_height(Vector3(w.x, 400, w.z))
			var c := Color(0.07, 0.13, 0.17)
			if g > 1.0: c = Color(0.17, 0.2, 0.23) if g < 9.0 else Color(0.26, 0.3, 0.34).lerp(Color(0.6, 0.64, 0.66), clampf(g / 120.0, 0.0, 1.0))
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _fond() -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.set_corner_radius_all(11)
	b.anti_aliasing = true
	return b
