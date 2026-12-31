extends Control
## Écrans : chargement, titre, nouvelle partie, pause, réglages, commandes, aptitudes, carnet, carte, générique, défaite, choix, bilan.
const S := preload("res://ui/style.gd")
const W := preload("res://ui/widgets.gd")
const MapView := preload("res://ui/map.gd")
const Credits := preload("res://ui/credits.gd")
const Story := preload("res://missions/story.gd")
const Lore := preload("res://missions/lore.gd")
const World := preload("res://missions/world.gd")
const TIPS := ["Un appui bref sur la flèche fait sauter. Maintiens-la pour décoller.", "Esquive au dernier moment : le temps ralentit et tu gardes la main.", "Deux adversaires attaquent à la fois. Les autres cherchent ton dos.", "Un costaud qui charge dans un mur reste sonné deux secondes.",
	"Pousse le joystick au-delà du cercle pour courir ou accélérer en vol.", "Double appui à droite : la caméra repasse derrière toi.", "La carte se pince. Touche un point pour y poser un repère.", "L'onde de choc éteint les flammes et grille les drones."]
const PAUSING := [&"pause", &"reglages", &"boutons", &"aptitudes", &"carnet", &"carte", &"generique", &"defaite", &"choix", &"lecture"]

var hud: Control
var margins := Vector4(14, 0, 14, 0)
var current: StringName = &""
var progress := 0.0
var _stack: Array = []            # [nom, arguments]
var _screen: Control
var _veil: ColorRect
var _map: MapView
var _card: Control
var _shown := 0.0
var _tab := 0
var _skill: StringName = &"courants"
var _scroll_to: ScrollContainer

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	_veil = ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://ui/fond.gdshader")
	_veil.material = m
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.modulate.a = 0.0
	add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(func() -> void: if current != &"" and current != &"chargement" and current != &"carte": _rebuild.call_deferred())

func open(n: StringName, args := {}) -> void:
	if n in [&"titre", &"defaite", &"choix"]: _stack.clear()
	elif current != &"" and current != &"chargement": _stack.append([current, _args])
	_args = args
	_show(n)
	if n == &"carte": Sound.ui(&"ui_carte")
	elif n == &"pause": Sound.ui(&"ui_pause")

var _args := {}

func back() -> void:
	if current in [&"titre", &"chargement", &"choix", &"defaite"]: return
	Sound.ui(&"ui_retour")
	if current == &"boutons": hud.controls.editing = false; hud.set_option("positions", hud.option("positions"))
	if _stack.is_empty(): close()
	else:
		var p: Array = _stack.pop_back()
		_args = p[1]
		_show(p[0])

func close() -> void:
	_stack.clear()
	hud.controls.editing = false
	_clear()
	current = &""
	_pause(false)
	Game.input.release_all()

func _pause(on: bool) -> void:
	if is_inside_tree() and get_tree().paused != on: get_tree().paused = on

func _clear() -> void:
	if is_instance_valid(_screen):
		var old := _screen
		_screen = null
		var t := old.create_tween()
		old.process_mode = Node.PROCESS_MODE_ALWAYS
		_deafen(old)
		t.tween_property(old, "modulate:a", 0.0, 0.12)
		t.tween_callback(old.queue_free)

func _deafen(n: Node) -> void:
	if n is Control: n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children(): _deafen(c)

func _rebuild() -> void:
	if current != &"": _show(current, true)

func _show(n: StringName, quiet := false) -> void:
	_clear()
	current = n
	_pause(n in PAUSING)
	hud.controls.editing = n == &"boutons"
	var root := Control.new()
	root.name = String(n)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE if n in [&"boutons", &"chargement"] else Control.MOUSE_FILTER_STOP
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen = root
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.add_theme_constant_override(&"margin_left", int(margins.x) + 46)
	pad.add_theme_constant_override(&"margin_right", int(margins.z) + 40)
	pad.add_theme_constant_override(&"margin_top", int(margins.y) + 30)
	pad.add_theme_constant_override(&"margin_bottom", int(margins.w) + 26)
	root.add_child(pad)
	var side := 0.0
	match n:
		&"chargement": _loading(root); side = 1.0
		&"titre": _title(pad)
		&"nouvelle": _new_game(pad)
		&"pause": _pause_menu(pad)
		&"reglages": _settings(pad); side = 1.0
		&"boutons": _layout_editor(root); side = 2.0
		&"aptitudes": _skills(pad); side = 1.0
		&"carnet": _journal(pad); side = 1.0
		&"carte": _map_screen(root); side = 1.0
		&"generique": _credits(root); side = 1.0
		&"defaite": _defeat(pad); side = 1.0
		&"choix": _choice(pad); side = 1.0
		&"lecture": _reading(pad); side = 1.0
	(_veil.material as ShaderMaterial).set_shader_parameter(&"cote", side)
	(_veil.material as ShaderMaterial).set_shader_parameter(&"force", 0.86 if n == &"choix" else (1.0 if n != &"boutons" else 0.55))
	(_veil.material as ShaderMaterial).set_shader_parameter(&"pli", 0.62)
	if quiet: return
	root.modulate.a = 0.0
	pad.position.x = -22.0
	var t := root.create_tween().set_parallel()
	t.tween_property(root, "modulate:a", 1.0, 0.22)
	t.tween_property(pad, "position:x", 0.0, 0.32).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

func _process(dt: float) -> void:
	var real := minf(dt / maxf(Engine.time_scale, 0.05), 0.1)
	var on := current != &"" and current != &"bilan" and current != &"carte"
	if is_instance_valid(_card):
		_card.visible = current == &""
		# Un écran ou un combat chasse l'annonce, il ne la recouvre pas.
		if current != &"" or (_card.has_meta(&"titre") and _fighting()): _card.queue_free(); _card = null
	_veil.modulate.a = move_toward(_veil.modulate.a, 1.0 if on else 0.0, real * (4.0 if current != &"chargement" else 99.0))
	_veil.visible = _veil.modulate.a > 0.01
	if current == &"chargement" and is_instance_valid(_screen):
		_shown = minf(progress, _shown + real * 0.9) if progress > _shown else _shown
		_screen.get_node("Trait").queue_redraw()
	if current == &"generique" and is_instance_valid(_scroll_to):
		_roll += real * (34.0 if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 160.0)
		_scroll_to.scroll_vertical = int(_roll)
		if _scroll_to.scroll_vertical < int(_roll) - 40: back()

# --- Petites fabriques ----------------------------------------------------------------------------------------------

func _col(parent: Node, gap := 6, grow := false) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override(&"separation", gap)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if grow: c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(c)
	return c

func _row(parent: Node, gap := 18) -> HBoxContainer:
	var c := HBoxContainer.new()
	c.add_theme_constant_override(&"separation", gap)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c

func _space(parent: Node, h := 0.0, grow := false) -> void:
	var s := Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.custom_minimum_size = Vector2(h, h)
	if grow: s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(s)

func _entry(parent: Node, text: String, cb: Callable, size_px := 28, icon := "", note := "") -> W.Entry:
	var e := W.Entry.new(text, size_px, icon)
	e.note = note
	e.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	e.pressed.connect(cb)
	parent.add_child(e)
	return e

func _header(parent: Node, title: String) -> HBoxContainer:
	var r := _row(parent, 16)
	var b := W.Round.new("chevron-left", 48)
	b.name = "Retour"
	b.pressed.connect(back)
	r.add_child(b)
	r.add_child(S.label(title, 36, &"titre"))
	return r

func _scroller(parent: Node) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.scroll_deadzone = 8
	var bar := s.get_v_scroll_bar()
	bar.custom_minimum_size.x = 3
	var g := StyleBoxLine.new()
	g.color = S.FAINT; g.vertical = true; g.thickness = 2
	for k in [&"grabber", &"grabber_highlight", &"grabber_pressed"]: bar.add_theme_stylebox_override(k, g)
	bar.add_theme_stylebox_override(&"scroll", S.empty())
	parent.add_child(s)
	var c := _col(s, 8, true)
	c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return c

# --- Chargement -----------------------------------------------------------------------------------------------------

func _loading(root: Control) -> void:
	var d := Control.new()
	d.name = "Trait"
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(d)
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tip: String = TIPS.pick_random()
	d.draw.connect(func() -> void:
		var c := d.size * 0.5
		d.draw_rect(Rect2(Vector2.ZERO, d.size), S.INK)
		S.write(d, Vector2(c.x + 11, c.y - 14), "ALTITUDE", 62, S.PAPER, &"logo", HORIZONTAL_ALIGNMENT_CENTER, 0)
		var w := 360.0
		d.draw_line(c + Vector2(-w / 2, 26), c + Vector2(w / 2, 26), S.HAIR, 1.5, true)
		d.draw_line(c + Vector2(-w / 2, 26), c + Vector2(-w / 2 + w * _shown, 26), S.GOLD, 2.0, true)
		S.diamond(d, c + Vector2(-w / 2 + w * _shown, 26), 5, S.GOLD, true)
		S.write(d, Vector2(c.x, d.size.y - 62), tip, 21, S.SOFT, &"texte", HORIZONTAL_ALIGNMENT_CENTER, 0))

# --- Titre ----------------------------------------------------------------------------------------------------------

func _title(pad: Control) -> void:
	var c := _col(pad, 4)
	_space(c, 34)
	c.add_child(S.label("ALTITUDE", 78, &"logo"))
	c.add_child(S.label("Port Azur, la nuit d'après", 24, &"texte", S.SOFT))
	_space(c, 0, true)
	if Game.missions.has_save(): _entry(c, "Continuer", func() -> void: close(); Game.missions.continue_game(), 34)
	_entry(c, "Nouvelle partie", func() -> void: open(&"nouvelle"), 34 if not Game.missions.has_save() else 28)
	_entry(c, "Réglages", func() -> void: open(&"reglages"))
	_entry(c, "Générique", func() -> void: open(&"generique"))
	_space(c, 8)
	c.add_child(S.label("Version " + str(ProjectSettings.get_setting("application/config/version", "2.0")), 16, &"texte", S.FAINT))

func _new_game(pad: Control) -> void:
	var c := _col(pad, 6)
	_header(c, "Nouvelle partie")
	_space(c, 0, true)
	if Game.missions.has_save():
		c.add_child(S.label("La partie en cours sera remplacée.", 21, &"texte", S.DANGER))
		_space(c, 10)
	for i in 3:
		var d: Dictionary = Game.missions.Progress.DIFFICULTIES[i]
		_entry(c, d.nom, func() -> void: close(); Game.missions.new_game(i), 32, "", d.texte)
	_space(c, 6)
	c.add_child(S.label("La difficulté se change à tout moment dans les réglages.", 18, &"texte", S.FAINT))
	_space(c, 0, true)

# --- Pause ----------------------------------------------------------------------------------------------------------

func _pause_menu(pad: Control) -> void:
	var m := Game.missions
	var r := _row(pad, 30)
	var c := _col(r, 4)
	c.add_child(S.label("Pause", 44, &"titre"))
	_space(c, 6)
	_entry(c, "Reprendre", func() -> void: Sound.ui(&"ui_reprise"); close(), 32)
	_entry(c, "Carte", func() -> void: open(&"carte"))
	_entry(c, "Aptitudes" + ("  ·  %d à dépenser" % m.progress.points if m.progress.points > 0 else ""), func() -> void: open(&"aptitudes"))
	_entry(c, "Carnet", func() -> void: open(&"carnet"))
	_entry(c, "Réglages", func() -> void: open(&"reglages"))
	if m.runner.active:
		_entry(c, "Reprendre au dernier point", func() -> void: close(); m.runner.retry(), 24)
		if m.current_id != &"prologue" and not m.progress.done.is_empty(): _entry(c, "Quitter la mission", func() -> void: close(); m.abandon(), 24)
	_entry(c, "Sauvegarder et revenir au titre", func() -> void: _pause(false); m.quit_to_title(); open(&"titre"), 24)
	_space(r, 0, true)
	var i := _col(r, 4)
	i.custom_minimum_size.x = 360
	i.alignment = BoxContainer.ALIGNMENT_END
	var def: Dictionary = Story.find(m.current_id) if m.current_id != &"" else m.next_mission()
	var head := ("En cours" if m.current_id != &"" else "La suite") if not def.is_empty() else "Port Azur"
	i.add_child(S.label(head, 19, &"nom", S.GOLD))
	i.add_child(S.label(def.get("titre", "La ville est à toi"), 32, &"titre", S.PAPER, true))
	i.add_child(S.label(def.get("resume", "L'histoire est finie. Les ennuis, non."), 20, &"texte", S.SOFT, true))
	_space(i, 12)
	i.add_child(S.label("%s   ·   niveau %d" % [m.progress.rank(), m.progress.level], 20, &"texte", S.PAPER, true))

# --- Réglages -------------------------------------------------------------------------------------------------------

func _settings(pad: Control) -> void:
	var c := _col(pad, 10)
	var h := _header(c, "Réglages")
	_space(h, 0, true)
	var tabs := W.Segments.new(["Commandes", "Image", "Son", "Jeu"], _tab)
	tabs.custom_minimum_size.x = 520
	tabs.changed.connect(func(i: int) -> void: _tab = i; _show.call_deferred(&"reglages", true))
	h.add_child(tabs)
	var list := _scroller(c)
	match _tab:
		0:
			_slider(list, "Sensibilité de la caméra", "sensibilite", 0.3, 2.5, func(v: float) -> String: return ("%.2f" % v).replace(".", ","))
			_slider(list, "Recul de la caméra", "recul_camera", 0.75, 1.5)
			_toggle(list, "La caméra revient seule derrière le héros", "camera_auto")
			_toggle(list, "Inverser haut et bas", "inverser_y")
			_toggle(list, "Inverser gauche et droite", "inverser_x")
			_toggle(list, "Pousser le joystick à fond pour courir", "course_joystick")
			_slider(list, "Taille des boutons", "taille_boutons", 0.75, 1.35)
			_slider(list, "Opacité des boutons", "opacite_boutons", 0.35, 1.0)
			_line(list, "Position des boutons", W.Entry.new("Déplacer", 22)).pressed.connect(func() -> void: open(&"boutons"))
			_toggle(list, "Vibrations", "vibrations")
		1:
			_segments(list, "Qualité d'image", ["Fluide", "Équilibrée", "Fine"], int(Game.settings.qualite), func(i: int) -> void: Game.set_setting("qualite", i))
			_note(list, "Fluide baisse la définition de la ville pour garder la cadence. L'interface reste nette.")
			_toggle(list, "Viser 120 images par seconde", "cadence_120")
			_slider(list, "Secousses de la caméra", "secousses", 0.0, 1.0)
			_segments(list, "Taille des sous-titres", ["Petite", "Moyenne", "Grande"], int(hud.option("taille_textes")), func(i: int) -> void: hud.set_option("taille_textes", i); hud._layout())
			_toggle(list, "Sous-titres", "sous_titres")
		2:
			_slider(list, "Musique", "musique", 0.0, 1.0)
			_slider(list, "Effets", "effets", 0.0, 1.0)
			_slider(list, "Ambiance de la ville", "ambiance", 0.0, 1.0)
			_slider(list, "Interface", "interface", 0.0, 1.0)
		3:
			var names := Game.missions.Progress.DIFFICULTIES.map(func(d: Dictionary) -> String: return d.nom)
			var about := S.label(Game.missions.progress.diff().texte, 19, &"texte", S.SOFT, true)
			_segments(list, "Difficulté", names, Game.missions.progress.difficulty, func(i: int) -> void: Game.missions.set_difficulty(i); about.text = Game.missions.progress.diff().texte)
			list.add_child(about)
			_line(list, "Réglages d'origine", W.Entry.new("Rétablir", 22)).pressed.connect(_reset)

func _line(list: Node, text: String, w: Control) -> Control:
	var r := _row(list, 20)
	r.custom_minimum_size.y = 58
	var l := S.label(text, 23)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.clip_text = true
	r.add_child(l)
	w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(w)
	_space(r, 24)
	return w

func _note(list: Node, text: String) -> void: list.add_child(S.label(text, 18, &"texte", S.SOFT, true))

func _slider(list: Node, text: String, key: String, a: float, b: float, how := Callable()) -> void:
	var s := W.Slide.new(a, b, float(hud.option(key)), 0.05)
	s.custom_minimum_size.x = minf(420.0, size.x * 0.34)
	s.show = how if how.is_valid() or a == 0.0 else func(v: float) -> String: return "%d %%" % int(roundf(v * 100))
	s.changed.connect(func(v: float) -> void: hud.set_option(key, v, false); hud._apply_volumes())
	s.released.connect(func() -> void: hud.set_option(key, s.value))
	s.name = "R_" + key
	_line(list, text, s)

func _toggle(list: Node, text: String, key: String) -> void:
	var s := W.Switch.new(bool(hud.option(key)))
	s.changed.connect(func(v: bool) -> void: hud.set_option(key, v))
	s.name = "R_" + key
	_line(list, text, s)

func _segments(list: Node, text: String, items: Array, i: int, cb: Callable) -> void:
	var s := W.Segments.new(items, i)
	s.changed.connect(cb)
	_line(list, text, s)

func _reset() -> void:
	var base := {"sensibilite": 1.0, "inverser_y": false, "qualite": 1, "vibrations": true, "musique": 0.7, "effets": 1.0, "secousses": 1.0}
	for k in hud.DEFAULTS: base[k] = hud.DEFAULTS[k] if not hud.DEFAULTS[k] is Dictionary else {}
	for k in base: Game.settings[k] = base[k]
	Game.set_setting("qualite", 1)
	hud._apply_volumes()
	hud._layout()
	_show.call_deferred(&"reglages", true)

func _layout_editor(root: Control) -> void:
	var c := VBoxContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	c.position = Vector2(margins.x + 46, margins.y + 34)
	c.add_theme_constant_override(&"separation", 8)
	c.add_child(S.label("Position des boutons", 34, &"titre"))
	c.add_child(S.label("Fais glisser un bouton où tombe ton pouce. Parer et descendre partagent la même place.", 21, &"texte", S.SOFT))
	_entry(c, "C'est bon", back, 28)
	_entry(c, "Remettre en place", func() -> void: hud.set_option("positions", {}), 22)

# --- Aptitudes ------------------------------------------------------------------------------------------------------

func _skills(pad: Control) -> void:
	var pr = Game.missions.progress
	var c := _col(pad, 8)
	var h := _header(c, "Aptitudes")
	_space(h, 0, true)
	var pts := S.label("%d point%s" % [pr.points, "s" if pr.points > 1 else ""], 24, &"texte", S.GOLD if pr.points > 0 else S.SOFT)
	pts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pts)
	var body := _row(c, 34)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tree := _col(body, clampi(int((size.y - 600.0) * 0.12), 8, 30))
	tree.alignment = BoxContainer.ALIGNMENT_CENTER
	var nodes := {}
	for branch in ["Vol", "Combat", "Pouvoirs"]:
		var r := _row(tree, 0)
		var l := S.label(branch, 21, &"nom", S.SOFT)
		l.custom_minimum_size.x = 118
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(l)
		for k in pr.SKILLS:
			if pr.SKILLS[k].branche != branch: continue
			var s := W.Skill.new(k)
			s.chosen = k == _skill
			s.pressed.connect(func() -> void: _skill = k; Sound.ui(&"ui_onglet"); _show.call_deferred(&"aptitudes", true))
			r.add_child(s)
			nodes[k] = s
	_space(tree, 6)
	var tints := _row(tree, 6)
	var tl := S.label("Teinte", 21, &"nom", S.SOFT)
	tl.custom_minimum_size.x = 118
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tints.add_child(tl)
	for t in pr.TINTS:
		var sw := W.Swatch.new(pr.TINTS[t], pr.tints.has(t), pr.tint == t)
		sw.pressed.connect(func() -> void:
			if pr.tints.has(t): Game.missions.wear(t); Sound.ui(&"ui_valide")
			else: Sound.ui(&"ui_refus"); hud.toast(pr.TINTS[t].nom, pr.TINTS[t].texte, "lock")
			_show.call_deferred(&"aptitudes", true))
		tints.add_child(sw)
	var d := _col(body, 8, true)
	d.alignment = BoxContainer.ALIGNMENT_CENTER
	var sk: Dictionary = pr.SKILLS[_skill]
	d.add_child(S.label(sk.nom, 32, &"titre", S.PAPER, true))
	d.add_child(S.label(sk.texte, 22, &"texte", S.PAPER, true))
	_space(d, 6)
	if pr.has(_skill): d.add_child(S.label("Acquise", 21, &"gras", S.GOLD))
	elif pr.can_buy(_skill): _entry(d, "Apprendre pour 1 point", func() -> void: Game.missions.buy_skill(_skill); _show.call_deferred(&"aptitudes", true), 26, "star")
	elif sk.avant != &"" and not pr.has(sk.avant): d.add_child(S.label("Demande d'abord « %s »." % pr.SKILLS[sk.avant].nom, 20, &"texte", S.SOFT, true))
	else: d.add_child(S.label("Il manque un point. Le prochain arrive au niveau %d." % (pr.level + 1), 20, &"texte", S.SOFT, true))
	_space(d, 12)
	d.add_child(S.label("%s  ·  %d / %d XP avant le niveau %d" % [pr.rank(), pr.xp, pr.need(pr.level), pr.level + 1] if pr.level < pr.MAX_LEVEL else pr.rank() + "  ·  niveau maximal", 18, &"texte", S.FAINT, true))

# --- Carnet ---------------------------------------------------------------------------------------------------------

func _journal(pad: Control) -> void:
	var m := Game.missions
	var pr = m.progress
	var c := _col(pad, 10)
	var h := _header(c, "Carnet")
	_space(h, 0, true)
	var tab: int = clampi(int(_args.get("onglet", 0)), 0, 3)
	var tabs := W.Segments.new(["Histoire", "Journaux", "Secrets", "Bilan"], tab)
	tabs.custom_minimum_size.x = 520
	tabs.changed.connect(func(i: int) -> void: _args["onglet"] = i; _show.call_deferred(&"carnet", true))
	h.add_child(tabs)
	var list := _scroller(c)
	match tab:
		0:
			var next := m.next_mission()
			for d in Story.missions():
				var done: bool = pr.done.has(d.id)
				if not done and d.id != next.get("id", &"") and d.id != m.current_id: continue
				if done:
					var free_now: bool = m.roaming()
					var e := _entry(list, d.titre, func() -> void: close(); m.start_mission(d.id), 25, "check", d.resume + ("  Toucher pour rejouer." if free_now else ""))
					e.disabled = not free_now
				else: _entry(list, d.titre, func() -> void: _follow(d), 25, "star", d.resume)
		1: _texts(list, &"journal", Lore.JOURNALS, "Aucun journal pour l'instant. Hélion en a laissé dix derrière lui.", "notes")
		2: _texts(list, &"secret", Lore.SECRETS, "Les toits gardent huit secrets. Aucun n'est ici.", "eye")
		3:
			var g := GridContainer.new()
			g.columns = 2
			g.add_theme_constant_override(&"h_separation", 60)
			g.add_theme_constant_override(&"v_separation", 12)
			list.add_child(g)
			var secs: int = int(pr.stats.secondes)
			for k in [["Temps de jeu", "%d h %02d" % [secs / 3600, (secs / 60) % 60]], ["Réputation", "%s (%d)" % [pr.rank(), pr.reputation]], ["Adversaires neutralisés", str(int(pr.stats.neutralises))], ["Personnes sauvées", str(int(pr.stats.sauves))],
				["Délits réglés", str(int(pr.stats.delits))], ["Fragments d'armure", "%d sur 12" % m.world.count(&"fragment")], ["Journaux", "%d sur 10" % m.world.count(&"journal")], ["Secrets", "%d sur 8" % m.world.count(&"secret")]]:
				g.add_child(S.label(k[0], 22, &"texte", S.SOFT))
				g.add_child(S.label(k[1], 22, &"texte"))
			for r in Lore.RACES:
				var best = pr.medals.get(r[0])
				g.add_child(S.label(r[1], 22, &"texte", S.SOFT))
				var md := World.medal(r, best) if best != null else ""
				g.add_child(S.label("%s%s" % [World.clock(best), "  ·  " + md if md != "" else ""] if best != null else "À tenter", 22, &"texte", S.GOLD if md == "or" else S.PAPER))

func _follow(d: Dictionary) -> void:
	Game.missions.set_waypoint(Game.missions.Terrain.point(d.lieu))
	close()

func _texts(list: Node, kind: StringName, source: Array, nothing: String, icon: String) -> void:
	var any := false
	for s in Lore.SPOTS:
		if s[1] != kind or not Game.missions.progress.found.has(s[0]): continue
		any = true
		var t: Array = source[s[2]]
		_entry(list, t[0], func() -> void: open(&"lecture", {"titre": t[0], "texte": t[1]}), 25, icon)
	if not any: list.add_child(S.label(nothing, 22, &"texte", S.SOFT, true))

func _reading(pad: Control) -> void:
	var c := _col(pad, 18)
	_header(c, _args.titre)
	_space(c, 0, true)
	var l := S.label(_args.texte, 28, &"texte", S.PAPER, true)
	l.custom_minimum_size.x = minf(860.0, size.x - 160)
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.add_child(l)
	_space(c, 0, true)

# --- Carte ----------------------------------------------------------------------------------------------------------

func _map_screen(root: Control) -> void:
	_map = MapView.new()
	root.add_child(_map)
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map.open()
	var head := HBoxContainer.new()
	head.position = Vector2(margins.x + 24, margins.y + 20)
	head.add_theme_constant_override(&"separation", 16)
	root.add_child(head)
	var b := W.Round.new("chevron-left", 52)
	b.name = "Retour"
	b.pressed.connect(back)
	head.add_child(b)
	head.add_child(S.outlined(S.label("Port Azur", 34, &"titre"), 8, 0.8))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override(&"separation", 14)
	root.add_child(foot)
	for k in [["plus", func() -> void: _map.zoom *= 1.4; _map._clamp()], ["minus", func() -> void: _map.zoom /= 1.4; _map._clamp()], ["current-location", func() -> void: _map.center = Game.city.world_to_map(Game.player.global_position)], ["x", func() -> void: _map.clear_waypoint()]]:
		var q := W.Round.new(k[0], 52)
		q.name = "Carte_" + k[0]
		q.pressed.connect(k[1])
		foot.add_child(q)
	foot.reset_size()
	foot.position = Vector2(size.x - margins.z - 24 - 52 * 4 - 42, size.y - margins.w - 74)
	_map_ui = [head, foot]

var _map_ui: Array = []
func map_input(e: InputEvent) -> bool:
	if not is_instance_valid(_map): return false
	if (e is InputEventScreenTouch) and e.pressed:
		for u in _map_ui: if is_instance_valid(u) and Rect2(u.global_position, u.size).grow(6).has_point(e.position): return false
	return _map.handle(e)

# --- Générique ------------------------------------------------------------------------------------------------------

var _roll := 0.0
func _credits(root: Control) -> void:
	_roll = 0.0
	var s := ScrollContainer.new()
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll_to = s
	var c := _col(s, 6, true)
	_space(c, size.y * 0.82)
	for l in Credits.all():
		if l[0] == "poste": _space(c, 26)
		var t := S.label(l[1], {"titre": 60, "poste": 19, "nom": 28, "petit": 18}.get(l[0], 26), {"titre": &"logo", "poste": &"nom", "nom": &"texte"}.get(l[0], &"texte"), {"poste": S.GOLD, "petit": S.SOFT}.get(l[0], S.PAPER), true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		t.custom_minimum_size.x = minf(900.0, size.x - 120)
		c.add_child(t)
	_space(c, size.y * 0.7)
	var b := W.Round.new("x", 52)
	b.name = "Retour"
	b.pressed.connect(back)
	root.add_child(b)
	b.position = Vector2(size.x - margins.z - 86, margins.y + 30)

# --- Défaite, choix -------------------------------------------------------------------------------------------------

func _defeat(pad: Control) -> void:
	var c := _col(pad, 8)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	var t := S.label("À terre" if String(_args.raison).contains("à terre") else "Raté", 58, &"titre")
	c.add_child(t)
	var why := S.label(_args.raison, 26, &"texte", S.PAPER, true)
	why.custom_minimum_size.x = minf(720.0, size.x * 0.6)
	why.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.add_child(why)
	_space(c, 22)
	if Game.missions.current_id != &"":
		_entry(c, "Reprendre", func() -> void: close(); Game.missions.retry(), 34, "refresh")
		if not Game.missions.progress.done.is_empty(): _entry(c, "Quitter la mission", func() -> void: close(); Game.missions.abandon(), 24)
	else: _entry(c, "Se réveiller à l'hôpital", func() -> void: close(); Game.missions.retry(), 32, "refresh")
	if Game.missions.progress.difficulty > 0: _entry(c, "Baisser la difficulté et reprendre", func() -> void: Game.missions.set_difficulty(Game.missions.progress.difficulty - 1); close(); Game.missions.retry(), 22)
	if Game.missions.progress.points > 0: _note(c, "Tu as %d point%s d'aptitude en réserve." % [Game.missions.progress.points, "s" if Game.missions.progress.points > 1 else ""])

func _choice(pad: Control) -> void:
	var c := _col(pad, 12)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	var q := S.label(_args.question, 32, &"titre", S.PAPER, true)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(q)
	_space(c, 26)
	var r := _row(c, 60)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	for o in _args.options:
		var k := _col(r, 4)
		k.custom_minimum_size.x = minf(420.0, size.x * 0.34)
		var e := _entry(k, o[1], func() -> void: _choose(o[0]), 30)
		e.name = "Choix_" + String(o[0])
		e.center = true
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var d := S.label(o[2], 20, &"texte", S.SOFT, true)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.add_child(d)

func _choose(id: StringName) -> void:
	close()
	Game.missions.choose(id)

# --- Cartons par-dessus le jeu --------------------------------------------------------------------------------------

func _float_card(seconds: float, build: Callable) -> void:
	if is_instance_valid(_card): _card.queue_free()
	var c := VBoxContainer.new()
	_card = c
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_theme_constant_override(&"separation", 2)
	add_child(c)
	build.call(c)
	c.reset_size()
	c.position = Vector2((size.x - c.size.x) * 0.5, maxf(size.y * 0.12, 74.0))
	c.modulate.a = 0.0
	var t := c.create_tween()
	t.tween_property(c, "modulate:a", 1.0, 0.5)
	t.tween_interval(seconds)
	t.tween_property(c, "modulate:a", 0.0, 0.7)
	t.tween_callback(c.queue_free)

func _centered(c: Node, text: String, size_px: int, kind: StringName, color: Color) -> void:
	var l := S.outlined(S.label(text, size_px, kind, color, true), 8, 0.5)
	l.custom_minimum_size.x = minf(760.0, size.x - 200)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(l)

## L'annonce est à l'écran : boussole, repères et viseur s'effacent.
func announcing() -> bool: return is_instance_valid(_card) and _card.visible and _card.modulate.a > 0.05

func _fighting() -> bool:
	var st = Game.missions.runner.step
	return hud.controls.combat or Game.missions.boss != null or (st != null and st.def.type in [&"combat", &"boss", &"defendre", &"poursuite", &"soutenir", &"detruire"])

func card(d: Dictionary) -> void:
	# La mission reprend en plein combat : le titre attendra le carnet.
	if _fighting(): return
	_float_card(3.2, func(c: Node) -> void:
		c.set_meta(&"titre", true)
		_centered(c, d.acte, 21, &"nom", S.GOLD)
		_centered(c, d.titre, 58, &"titre", S.PAPER))

func report(d: Dictionary, r: Dictionary) -> void:
	_float_card(5.0, func(c: Node) -> void:
		_centered(c, "Mission accomplie", 21, &"nom", S.GOLD)
		_centered(c, d.titre, 50, &"titre", S.PAPER)
		_centered(c, "+%d XP   ·   réputation +%d   ·   %d:%02d" % [r.xp, r.reputation, int(r.duree / 60.0), int(r.duree) % 60], 22, &"texte", S.PAPER)
		if r.teinte != "": _centered(c, "Teinte d'armure : " + r.teinte, 22, &"texte", S.SKY))
	if d.get("generique", false): get_tree().create_timer(6.0).timeout.connect(func() -> void: if Game.missions.playing() and current == &"": open(&"generique"))

func note(title: String, text: String, _icon: String) -> void:
	_float_card(5.0 + text.length() * 0.025, func(c: Node) -> void:
		_centered(c, title, 26, &"nom", S.GOLD)
		_centered(c, text, 22, &"texte", S.PAPER))
