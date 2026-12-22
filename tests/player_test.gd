extends Node
## Le héros sur la vraie scène : marche, saut, vol, atterrissage, combat, esquive, défaite. Code de sortie = nombre d'échecs.
class Dummy extends CharacterBody3D:
	var health := 100.0
	var hits := 0
	func _init() -> void:
		collision_layer = 1 << 3
		add_to_group(&"combatants")
		var c := CollisionShape3D.new(); c.shape = CapsuleShape3D.new(); c.position.y = 1.0; add_child(c)
	func take_hit(h: Hit) -> void:
		hits += 1; health -= h.amount
var fails := 0
var main: Node
var G = Game
func _ready() -> void: run.call_deferred()
func ok(c: bool, what: String) -> void:
	print("OK    " if c else "ÉCHEC ", what)
	if not c: fails += 1
func ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame
func run() -> void:
	main = load("res://core/main.tscn").instantiate()
	get_tree().root.add_child(main)
	while not G.missions: await get_tree().process_frame
	await ticks(30)
	var p = G.player
	var input = G.input
	p.freeze(false)
	input.enabled = true
	p.set_suited(false)
	p.teleport(G.city.spawn_point)
	await ticks(30)
	ok(p.is_on_floor(), "posé au sol au départ (y=%.2f)" % p.global_position.y)
	var start: Vector3 = p.global_position
	input.touch_stick = Vector2(0, -0.5); await ticks(60)
	ok(p.speed > 1.0 and p.speed < 3.5, "marche %.2f m/s" % p.speed)
	input.touch_stick = Vector2(0, -1); await ticks(60)
	ok(p.speed > 3.5 and p.speed < 5.2, "trot %.2f m/s" % p.speed)
	input.set_held(&"boost", true); await ticks(60)
	ok(p.speed > 6.5, "sprint civil %.2f m/s" % p.speed)
	input.set_held(&"boost", false); input.touch_stick = Vector2.ZERO; await ticks(45)
	ok(p.speed < 1.7, "arrêt complet %.2f" % p.speed)
	ok(start.distance_to(p.global_position) > 5.0, "a parcouru %.1f m" % start.distance_to(p.global_position))
	input.set_held(&"up", true); await ticks(3); input.set_held(&"up", false); await ticks(6)
	ok(not p.is_on_floor() and not p.flying, "saut civil sans vol"); await ticks(90)
	input.set_held(&"up", true); await ticks(30); input.set_held(&"up", false)
	ok(not p.flying, "un civil ne vole pas"); await ticks(60)
	p.set_suited(true); await ticks(5)
	input.set_held(&"up", true); await ticks(90)
	ok(p.flying and p.global_position.y > start.y + 8.0, "décollage, altitude %.1f" % (p.global_position.y - start.y))
	await ticks(180); input.set_held(&"up", false)
	input.set_held(&"boost", true); await ticks(60)
	ok(p.speed > 40.0, "vol tendu %.1f m/s" % p.speed)
	input.set_held(&"boost", false); await ticks(150)
	ok(p.speed < 6.0, "stationnaire après relâchement %.2f" % p.speed)
	p.teleport(G.city.spawn_point); await ticks(10)
	input.set_held(&"up", true); await ticks(60); input.set_held(&"up", false); input.set_held(&"down", true); await ticks(240); input.set_held(&"down", false)
	ok(not p.flying and p.is_on_floor(), "atterrissage")
	var d := Dummy.new(); main.add_child(d)
	d.global_position = p.global_position + Vector3.FORWARD.rotated(Vector3.UP, p.heading) * 4.0
	await ticks(3)
	for i in 4:
		input.set_held(&"attack", true); await ticks(2); input.set_held(&"attack", false); await ticks(46)
	ok(d.hits >= 3, "coups portés : %d" % d.hits)
	ok(p.combo >= 3, "enchaînement : %d" % p.combo)
	var h: float = p.health
	input.set_held(&"dodge", true); await ticks(3); input.set_held(&"dodge", false)
	p.take_hit(Hit.make(20, &"punch", Vector3.BACK, p.global_position, 4.0, d)); ok(p.health == h, "esquive invulnérable")
	await ticks(60)
	p.take_hit(Hit.make(10, &"punch", Vector3.BACK, p.global_position, 4.0, d)); ok(p.health < h, "encaisse un coup")
	await ticks(60)
	p.take_hit(Hit.make(10, &"punch", Vector3.BACK, p.global_position, 9.0, d, true)); await ticks(300)
	ok(p.state in [Player.State.GROUND, Player.State.AIR], "se relève après une chute (état %d)" % p.state)
	var lost := [false]; p.defeated.connect(func() -> void: lost[0] = true)
	p.take_hit(Hit.make(9999, &"punch", Vector3.BACK, p.global_position, 4.0, d)); ok(lost[0], "défaite signalée")
	await ticks(30); p.revive(); await ticks(10); ok(p.health > 0 and p.state == Player.State.GROUND, "réanimation")
	p.teleport(Transform3D(Basis(), Vector3(0, -100, 0))); p._safe = G.city.spawn_point; await ticks(10); ok(p.global_position.y > -5, "repêché sous le monde")
	print("ÉCHECS : ", fails)
	main.queue_free(); await get_tree().process_frame
	get_tree().quit(fails)
