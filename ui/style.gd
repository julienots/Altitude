extends RefCounted
## Identité de l'interface : encre, papier, or solaire. Traits fins, titres espacés, aucun pavé.
const INK := Color("0a0e14")
const PAPER := Color("f2ede1")
const SOFT := Color("f2ede1b0")
const FAINT := Color("f2ede14d")
const HAIR := Color("f2ede126")
const GOLD := Color("f4b94c")
const SKY := Color("86cde6")
const DANGER := Color("ff5d47")
const GOOD := Color("93d8a8")
const POWER := {&"solaire": Color("ffc65a"), &"onde": Color("9fd8ee"), &"metal": Color("c9bdf2"), &"arcane": Color("7fe0c4"), &"eveil": Color("ffe7a8")}

static var _fonts := {}
static var _icons := {}
static var _box: StyleBoxEmpty

static func font(kind: StringName) -> Font:
	if _fonts.has(kind): return _fonts[kind]
	var f: Font
	match kind:
		&"texte": f = preload("res://ui/fonts/Barlow-Medium.ttf")
		&"gras": f = preload("res://ui/fonts/Barlow-SemiBold.ttf")
		_:
			var v := FontVariation.new()
			v.base_font = preload("res://ui/fonts/Jost.ttf")
			v.variation_opentype = {"wght": {&"titre": 300, &"nom": 500, &"chiffre": 400, &"logo": 250}.get(kind, 400)}
			v.spacing_glyph = {&"titre": 3, &"nom": 2, &"chiffre": 0, &"logo": 22}.get(kind, 0)
			f = v
	_fonts[kind] = f
	return f

static func icon(name: String) -> Texture2D:
	if not _icons.has(name):
		var p := "res://ui/icons/%s.svg" % name
		_icons[name] = load(p) if ResourceLoader.exists(p) else null
		if _icons[name] == null: push_warning("Icône absente : " + name)
	return _icons[name]

static func empty() -> StyleBoxEmpty:
	if _box == null: _box = StyleBoxEmpty.new()
	return _box

static func label(text: String, size := 22, kind: StringName = &"texte", color := PAPER, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", font(kind))
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func outlined(l: Label, width := 6, strength := 0.55) -> Label:
	l.add_theme_constant_override(&"outline_size", width)
	l.add_theme_color_override(&"font_outline_color", Color(INK, strength))
	return l

## Halo sombre sans bord visible, étiré derrière un texte.
static var _shade: Texture2D
static func shade() -> Texture2D:
	if _shade: return _shade
	var img := Image.create(128, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 128:
			var u := absf((x + 0.5) / 64.0 - 1.0)
			var v := absf((y + 0.5) / 32.0 - 1.0)
			img.set_pixel(x, y, Color(INK, 0.46 * pow(1.0 - pow(u, 2.6), 2.0) * pow(1.0 - pow(v, 2.6), 2.0)))
	_shade = ImageTexture.create_from_image(img)
	return _shade

static func write(c: CanvasItem, at: Vector2, text: String, size: int, color: Color, kind: StringName = &"texte", align := HORIZONTAL_ALIGNMENT_LEFT, outline := 5) -> void:
	var f := font(kind)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := at.x - (w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (w if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	if outline > 0: c.draw_string_outline(f, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(INK, 0.5 * color.a))
	c.draw_string(f, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

static func draw_icon(c: CanvasItem, name: String, at: Vector2, size: float, color := PAPER) -> void:
	var t := icon(name)
	if t: c.draw_texture_rect(t, Rect2(at - Vector2.ONE * size * 0.5, Vector2.ONE * size), false, color)

static func diamond(c: CanvasItem, at: Vector2, r: float, color: Color, filled := false, width := 1.6) -> void:
	var p := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])
	if filled: c.draw_colored_polygon(p, color)
	p.append(p[0])
	c.draw_polyline(p, color, width, true)

static func meters(d: float) -> String: return "%d m" % int(roundf(d / 5.0) * 5.0 if d > 30.0 else roundf(d)) if d < 1000.0 else ("%.1f km" % (d / 1000.0)).replace(".", ",")
