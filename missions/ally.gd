extends CharacterBody3D
## Alliée au combat (Braise ralliée, ou une équipe de police) : suit le héros, choisit une cible, tire, se met à couvert quand elle est touchée. Ne meurt pas.
const Terrain := preload("res://missions/terrain.gd")
const Bolt := preload("res://missions/bolt.gd")
var look: StringName = &"braise"
var who: StringName = &"braise"
var display_name := "Braise"
var avatar: Avatar
var health := 260.0
var max_health := 260.0
var heading := 0.0
var power := 9.0
var style: StringName = &"feu"
var _cool := 1.0
var _down := 0.0
var _target: Node3D
var _release := -1.0
var _sense := 0.0

static func create(l: StringName, at: Vector3, options := {}) -> CharacterBody3D:
	var n: CharacterBody3D = load("res://missions/ally.gd").new()
	n.look = l
	n.position = at
	for o in options: n.set(o, options[o])
	return n

func _init() -> void:
	collision_layer = 1 << 4
	collision_mask = 1 | (1 << 3) | (1 << 5)
	add_to_group(&"allies")
	add_to_group(&"combatants")

func _ready() -> void:
	max_health = health
	var c := CapsuleShape3D.new()
	c.radius = 0.33; c.height = 1.8
	var s := CollisionShape3D.new()
	s.shape = c
	s.position.y = 0.9
	add_child(s)
	avatar = Avatar.create(look)
	add_child(avatar)
	avatar.action_event.connect(func(_a: StringName, e: StringName) -> void: if e in [&"release", &"hit"] and _release > 0.0: _fire())

func face(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05: heading = atan2(-d.x, -d.z)

func take_hit(h: Hit) -> void:
	if h.source == Game.player or _down > 0.0: return
	health -= h.amount
	if health <= 0.0:
		_down = 9.0
		avatar.play(&"cower_loop")
		if Game.missions: Game.missions.say([[String(who), "Donne-moi une seconde… je me relève."]])
	elif avatar.current_action() == &"": avatar.play(&"hit_front")

func _physics_process(dt: float) -> void:
	velocity.y = -1.0 if is_on_floor() else velocity.y - 24.0 * dt
	var want := Vector3.ZERO
	if _down > 0.0:
		_down -= dt
		if _down <= 0.0:
			health = max_health * 0.7
			avatar.stop_action()
	else:
		health = minf(max_health, health + 5.0 * dt)
		_cool -= dt
		_sense -= dt
		if _sense <= 0.0:
			_sense = 0.4
			_target = _pick()
		if _release > 0.0:
			_release -= dt
			if _release <= 0.0: _fire()
		var p := Game.player
		if is_instance_valid(_target):
			var d := _target.global_position - global_position
			face(_target.global_position)
			d.y = 0.0
			if d.length() > 16.0: want = d.normalized() * 6.0
			elif d.length() < 5.0: want = -d.normalized() * 3.5
			if _cool <= 0.0 and _release <= 0.0:
				_cool = randf_range(1.3, 2.2)
				var l := avatar.play(&"cast_push" if style == &"feu" else &"pistol_shoot")
				_release = l * 0.6 if l > 0.0 else 0.3
				avatar.aim_target = _target.global_position + Vector3.UP
		elif p:
			var d := p.global_position - global_position
			d.y = 0.0
			if d.length() > 5.0: want = d.normalized() * clampf(d.length(), 2.0, 9.0)
			if d.length() > 60.0 and not p.flying and p.is_on_floor():
				# Trop loin derrière : elle a pris un raccourci, hors de la vue du joueur.
				global_position = Terrain.free_spot(p.global_position + Vector3.BACK.rotated(Vector3.UP, p.heading) * 9.0)
				reset_physics_interpolation()
	if want.length() > 0.1:
		var dir := want.normalized()
		for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
			var t: Vector3 = dir.rotated(Vector3.UP, a)
			if Terrain.sees(global_position + Vector3.UP * 0.6, global_position + Vector3.UP * 0.6 + t * 1.8, 1 | 32): dir = t; break
		want = dir * want.length()
	var f := Vector3(velocity.x, 0, velocity.z).move_toward(want, 22.0 * dt)
	velocity.x = f.x
	velocity.z = f.z
	if f.length() > 0.4 and not is_instance_valid(_target): heading = rotate_toward(heading, atan2(-f.x, -f.z), 8.0 * dt)
	avatar.rotation.y = rotate_toward(avatar.rotation.y, heading, 9.0 * dt)
	avatar.move_velocity = velocity
	move_and_slide()

func _pick() -> Node3D:
	var best: Node3D = null
	var near := 32.0
	for e in get_tree().get_nodes_in_group(&"ennemis"):
		var d: float = e.global_position.distance_to(global_position)
		if d < near and not e.out and Terrain.sees(global_position + Vector3.UP * 1.5, e.chest(), 1): near = d; best = e
	return best

func _fire() -> void:
	_release = -1.0
	if not is_instance_valid(_target) or _target.out: return
	var from := avatar.anchor(&"hand_r")
	var b := Bolt.new()
	b.setup(self, from, (_target.chest() - from).normalized() * (34.0 if style == &"feu" else 60.0), power, &"fire" if style == &"feu" else &"bullet")
	get_parent().add_child(b)
	Sound.at(&"feu_boule" if style == &"feu" else &"pistolet_tir", from, -3.0)
