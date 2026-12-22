extends Node
## Captures des écrans et de l'action. tools/ui/captures.sh LARGEUR HAUTEUR DOSSIER [écrans…]
var G = Game
var out := ""
var only: Array = []
func _ready() -> void: run.call_deferred()
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame
func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	await frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("capture ", n)
	RenderingServer.render_loop_enabled = false      # rendu logiciel : on ne dessine que les images gardées
func want(n: String) -> bool: return only.is_empty() or n in only
func settle(s: float) -> void:
	# Le rendu logiciel est lent : on laisse les animations finir en temps simulé (--fixed-fps).
	await frames(int(s * 20))
func run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[1]
	only = a.slice(2)
	var save = load("res://missions/save.gd")
	save.path = "user://captures.json"
	save.erase()
	var main = load("res://core/main.tscn").instantiate()
	get_tree().root.add_child(main)
	RenderingServer.render_loop_enabled = false
	await frames(1)
	G.hud.menus.progress = 0.62
	if want("chargement"): await settle(1.2); await shot("chargement")
	while not G.missions or not G.hud._ready_done: await get_tree().process_frame
	var m = G.missions
	var menus = G.hud.menus
	await settle(3.0)
	if want("titre"): await shot("titre")
	if want("titre2"): await settle(14.0); await shot("titre2")
	if want("titre3"): await settle(15.0); await shot("titre3")
	if want("nouvelle"): menus.open(&"nouvelle"); await settle(0.8); await shot("nouvelle")
	menus.close()
	m.new_game(1)
	await settle(1.5)
	if want("cinematique"): await shot("cinematique")
	m.skip_all(); await ticks(4)
	await settle(1.0)
	if want("vannes"):
		G.player.teleport(Transform3D(Basis(), m.runner.actor(&"vanne2").global_position + Vector3(0, 0.1, 1.8)))
		await settle(1.6); await shot("vannes")
	m.abandon()
	m.progress.done = {&"prologue": 1, &"fumee": 1, &"fourgon": 1}
	m.progress.gain(900); m.progress.respect(52)
	m.progress.tints[&"cuivre"] = true
	m.progress.skills = {&"poings": true, &"courants": true, &"cellules": true, &"recharge": true}
	for k in ["frag_0", "frag_4", "jour_0", "jour_3", "secret_0", "secret_2"]: m.progress.found[StringName(k)] = true
	m.progress.medals[&"defi_parc"] = 15.2
	for t in G.hud._toasts.get_children(): t.queue_free()
	m._free_roam()
	G.player.set_suited(true)
	m.place_player(&"place_centrale")
	m.world._next = 9999.0
	if want("civil"): G.player.set_suited(false); await settle(1.2); await shot("civil"); G.player.set_suited(true)
	if want("pied"): await settle(1.2); await shot("pied")
	for s in ["pause", "aptitudes", "carnet", "carte", "generique"]:
		if want(s):
			menus.open(StringName(s)); await settle(1.0 if s != "generique" else 9.0); await shot(s); menus.close()
	for i in 4:
		if want("reglages%d" % i): menus._tab = i; menus.open(&"reglages"); await settle(0.8); await shot("reglages%d" % i); menus.close()
	if want("boutons"): menus.open(&"boutons"); await settle(1.2); await shot("boutons"); menus.close()
	if want("choix"): m.ask("Inès tient à peine debout. La police arrive.", load("res://missions/story.gd").chaleur().etapes.filter(func(e): return e.type == &"choix")[0].options, func(_x): pass); await settle(0.8); await shot("choix"); menus.close(); m._choice = Callable()
	if want("combat"):
		var c: Vector3 = G.player.global_position
		var f := Vector3.FORWARD.rotated(Vector3.UP, G.player.heading)
		var side := f.cross(Vector3.UP)
		for e in [[&"voyou", f * 3.0 + side], [&"voyou", f * 4.5 - side * 2.0], [&"costaud", f * 7.0 + side * 3.0], [&"soldat", f * 9.0 - side * 3.0], [&"tireur", f * 12.0], [&"drone", f * 8.0 + Vector3.UP * 3.5 + side * 4]]:
			var k: Enemy = Enemy.create(e[0])
			k.position = c + e[1]
			m.add_child(k)
			k.face(c); k.alert()
		G.player.heading = atan2(-f.x, -f.z)
		await ticks(45)
		G.input.set_held(&"attack", true); await ticks(2); G.input.set_held(&"attack", false)
		await ticks(14)
		await shot("combat1")
		G.hud.controls._open_arc(true)
		await ticks(24); await shot("combat2")
		G.input.set_held(&"lock", true); G.input.set_held(&"lock", false)
		await ticks(50); await shot("combat3")
		for e in get_tree().get_nodes_in_group(&"ennemis"): e.queue_free()
		G.player.lock_target = null
		G.player.revive()
	if want("vol"):
		G.player._take_off(); G.input.set_held(&"up", true); await ticks(80); G.input.set_held(&"up", false); G.input.set_held(&"boost", true); await ticks(60); await shot("vol"); G.input.set_held(&"boost", false)
	if want("mission"):
		m.start_mission(&"fourgon", 2); await settle(2.0); await shot("mission")
		m.abandon()
	if want("boss"):
		m.start_mission(&"chaleur", 4); await ticks(140); await shot("boss"); m.abandon()
	if want("neige"):
		m.start_mission(&"zero", 2); await ticks(120); await shot("neige"); m.abandon()
	if want("feu"):
		m.start_mission(&"fumee", 3); await ticks(100); await shot("feu"); m.abandon()
	if want("defaite"):
		m.start_mission(&"fourgon", 2); await settle(0.5); m.runner.fail("Le fourgon t'a semé."); await settle(1.0); await shot("defaite")
	save.erase()
	get_tree().quit()
