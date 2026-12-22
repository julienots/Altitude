extends CharacterBody3D
## Personnage de l'histoire ou passant à aider : attend, suit, marche, se cache, se laisse porter, remercie.
const Terrain := preload("res://missions/terrain.gd")
enum Mode {STAND, FOLLOW, WALK, CARRIED, FLEE}
signal arrived
var look: StringName = &"civil_h_1"
var who: StringName = &""
var avatar: Avatar
var mode: int = Mode.STAND
var pose: StringName = &""
var pace := 3.4
var heading := 0.0
var goal := Vector3.ZERO
var leader: Node3D
var watch: Node3D             # suit du regard
var rescued := false
var _dir := Vector3.ZERO
var _think := 0.0
var _path: PackedVector3Array = []
var _stuck := 0.0

static func create(l: StringName, at: Vector3, p: StringName = &"", w: StringName = &"") -> CharacterBody3D:
	var n: CharacterBody3D = load("res://missions/npc.gd").new()
	n.look = l
	n.position = at
	n.pose = p
	n.who = w
	return n

func _init() -> void:
	collision_layer = 1 << 4
	collision_mask = 1 | (1 << 5)
	floor_snap_length = 0.4

func _ready() -> void:
	var c := CapsuleShape3D.new()
	c.radius = 0.3; c.height = 1.75
	var s := CollisionShape3D.new()
	s.shape = c
	s.position.y = 0.88
	add_child(s)
	avatar = Avatar.create(look)
	add_child(avatar)
	avatar.rotation.y = heading
	if pose != &"": avatar.play(pose)

func act(p: StringName) -> void:
	pose = p
	if avatar:
		if p == &"": avatar.stop_action()
		else: avatar.play(p)

func face(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05: heading = atan2(-d.x, -d.z)

func follow(n: Node3D) -> void: mode = Mode.FOLLOW; leader = n; act(&"")
func stand(p: StringName = &"") -> void: mode = Mode.STAND; act(p)
func walk_to(p: Vector3, speed := 1.6) -> void:
	mode = Mode.WALK
	goal = p
	pace = speed
	act(&"")
	_path = PackedVector3Array()
	var direct := global_position.distance_to(p)
	if Game.city == null or direct < 14.0: return
	# Sur une place dégagée on coupe tout droit ; les trottoirs servent quand un mur ou une rue longue s'interpose.
	if direct < 45.0 and Terrain.sees(global_position + Vector3.UP * 0.6, p + Vector3.UP * 0.6, 1 | 32): return
	_path = Game.city.path_on_sidewalks(global_position, p)

func run_from(p: Vector3) -> void:
	mode = Mode.FLEE
	goal = p
	pace = 5.6
	act(&"")

func carry(by: Node3D) -> void:
	mode = Mode.CARRIED
	leader = by
	collision_layer = 0
	act(&"cower_loop")

func drop(at: Vector3) -> void:
	mode = Mode.STAND
	collision_layer = 1 << 4
	global_position = at
	velocity = Vector3.ZERO
	avatar.transform = Transform3D(Basis(Vector3.UP, heading), Vector3.ZERO)
	reset_physics_interpolation()
	act(&"")

func thank(p: Node3D) -> void:
	face(p.global_position)
	act(&"cheer")

func _physics_process(dt: float) -> void:
	if mode == Mode.CARRIED:
		if not is_instance_valid(leader): drop(global_position); return
		var h: float = leader.get(&"heading") if leader.get(&"heading") != null else leader.rotation.y
		var b := Basis(Vector3.UP, h)
		var chest: Vector3 = leader.avatar.anchor(&"chest") if leader.get(&"avatar") else leader.global_position + Vector3.UP * 1.3
		# Porté dans les bras, à l'horizontale devant la poitrine.
		global_position = chest + b * Vector3(0, -0.18, -0.34)
		velocity = Vector3.ZERO
		avatar.move_velocity = Vector3.ZERO
		avatar.transform = Transform3D(b * Basis(Vector3.FORWARD, PI * 0.5 - 0.18), b * Vector3(-0.75, 0.1, 0))
		return
	var want := Vector3.ZERO
	match mode:
		Mode.FOLLOW:
			if is_instance_valid(leader):
				var d := leader.global_position - global_position
				d.y = 0.0
				if d.length() > 2.4: want = d.normalized() * clampf(d.length() * 1.1, 1.4, 6.2)
		Mode.WALK:
			var aim := goal
			if _path.size() > 0:
				aim = _path[0]
				if Vector2(aim.x - global_position.x, aim.z - global_position.z).length() < 1.0: _path.remove_at(0)
			var d := aim - global_position
			d.y = 0.0
			if Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < 0.6:
				mode = Mode.STAND
				if pose != &"": avatar.play(pose)
				arrived.emit()
			else: want = d.normalized() * pace
		Mode.FLEE:
			var d := global_position - goal
			d.y = 0.0
			want = d.normalized() * pace
			if d.length() > 35.0: queue_free()
	_think -= dt
	if want.length() > 0.1:
		if _think <= 0.0:
			_think = 0.12
			_dir = _way(want.normalized())
		want = _dir * want.length()
	elif is_instance_valid(watch) and global_position.distance_to(watch.global_position) < 9.0: face_soft(watch.global_position, dt)
	var f := Vector3(velocity.x, 0, velocity.z).move_toward(want, 14.0 * dt)
	velocity.x = f.x
	velocity.z = f.z
	velocity.y = -1.0 if is_on_floor() else velocity.y - 24.0 * dt
	if f.length() > 0.3: heading = rotate_toward(heading, atan2(-f.x, -f.z), 7.0 * dt)
	avatar.rotation.y = heading
	avatar.move_velocity = velocity
	avatar.mode = Avatar.Mode.GROUND
	Step.climb(self, dt)
	move_and_slide()
	if want.length() > 0.5 and get_real_velocity().length() < want.length() * 0.2: _stuck += dt
	else: _stuck = 0.0
	if _stuck > 2.5:
		# Bloqué par un obstacle imprévu : on contourne par un point libre voisin plutôt que de pousser le mur.
		_stuck = 0.0
		_dir = _dir.rotated(Vector3.UP, 1.6)
		_think = 0.8
	if global_position.y < -20.0 and is_instance_valid(leader): drop(Terrain.free_spot(leader.global_position))

func face_soft(p: Vector3, dt: float) -> void:
	var d := p - global_position
	heading = rotate_toward(heading, atan2(-d.x, -d.z), 3.0 * dt)

func _way(d: Vector3) -> Vector3:
	for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
		var t := d.rotated(Vector3.UP, a)
		if Terrain.sees(global_position + Vector3.UP * 0.5, global_position + Vector3.UP * 0.5 + t * 1.6, 1 | 32): return t
	return d
