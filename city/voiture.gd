extends RigidBody3D
## Voiture physique : fiche de couche 6 liée à une auto de la circulation ou du stationnement. Figée tant que rien ne la frappe.
const Circulation := preload("res://city/circulation.gd")
var auto: Circulation.Auto
var trafic: Circulation
var held := false
var _choc := 0.0
var _feu := -1.0
var _fume: Node3D
var _son: Node
var _vit := Vector3.ZERO

func _init() -> void:
	collision_layer = 1 << 5; collision_mask = 1 | 2 | (1 << 2) | (1 << 3) | (1 << 5); mass = 1250.0; freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC; freeze = true
	contact_monitor = true; max_contacts_reported = 3; can_sleep = true; angular_damp = 0.6; linear_damp = 0.05
	var m := PhysicsMaterial.new(); m.friction = 0.65; m.bounce = 0.08; physics_material_override = m
	add_to_group(&"breakables"); body_entered.connect(_heurt); set_meta(&"matiere", &"metal")

func attacher(a: Circulation.Auto, t: Circulation) -> void:
	auto = a; trafic = t; a.corps = self
	var d: Dictionary = t.dims[a.modele]; mass = 1250.0 * d.L / 4.2 * (6.0 if a.modele == "bus" else 1.0)
	for c in get_children(): if c is CollisionShape3D: c.queue_free()
	var bas := BoxShape3D.new(); bas.size = Vector3(d.W - 0.06, d.H * 0.46, d.L - 0.1); var c1 := CollisionShape3D.new(); c1.shape = bas; c1.position.y = 0.24 + d.H * 0.23; add_child(c1)
	var p := PackedVector3Array(); var y: float = 0.22 + d.H * 0.44; var bus: bool = a.modele in ["bus", "utilitaire"]
	for s in [-1.0, 1.0]: p.append_array([Vector3(s * d.W * 0.47, y, -d.L * (0.49 if bus else 0.26)), Vector3(s * d.W * 0.47, y, d.L * (0.49 if bus else 0.42)), Vector3(s * d.W * 0.36, d.H, -d.L * (0.46 if bus else 0.08)), Vector3(s * d.W * 0.36, d.H, d.L * (0.49 if bus else 0.34))])
	var h := ConvexPolygonShape3D.new(); h.points = p; var c2 := CollisionShape3D.new(); c2.shape = h; add_child(c2)
	global_transform = a.xf; freeze = a.etat != Circulation.LIBRE

func liberer() -> void:
	if not freeze: return
	trafic.sortir(auto); freeze = false; sleeping = false; linear_velocity = _vit

func grab(on: bool) -> void:
	held = on
	if on: liberer(); trafic.effrayer(global_position, 14.0)
	sleeping = false

func take_hit(hit: Hit) -> void:
	if auto == null: return
	var lourd := hit.heavy or hit.amount >= 24.0 or hit.kind in [&"slam", &"explosion", &"shock", &"throw"]
	auto.degats = minf(auto.degats + hit.amount / (260.0 if hit.kind in [&"punch", &"kick", &"bullet"] else 190.0), 1.4); _montrer()
	if Game.fx and hit.kind not in [&"punch", &"kick"]: Game.fx.impact(&"metal", hit.point, -hit.direction, clampf(hit.amount / 25.0, 0.4, 2.0))
	Sound.at(&"voiture_choc", hit.point, -4.0 if not lourd else 0.0)
	if lourd or hit.amount > 8.0:
		liberer(); var j := hit.direction * hit.force * mass * (0.5 if lourd else 0.16) + Vector3.UP * mass * hit.force * (0.16 if lourd else 0.02)
		apply_impulse(j, (hit.point - global_position).limit_length(1.4))
	if hit.kind == &"fire": _feu = maxf(_feu, 4.5) if _feu < 0.0 else _feu
	trafic.effrayer(hit.point, 16.0)
	if auto.degats >= 1.0 and _feu < 0.0 and not auto.brule: _feu = randf_range(1.6, 3.2)

func _montrer() -> void:
	auto.sale = true
	if auto.degats > 0.55 and _fume == null and not auto.brule: _fume = trafic.fumee(self, false)

func _physics_process(dt: float) -> void:
	if auto == null: return
	if _feu > 0.0:
		_feu -= dt
		if _feu <= 0.0: _exploser()
	if freeze: return
	auto.xf = global_transform; _choc = maxf(_choc - dt, 0.0); _vit = linear_velocity
	if global_position.y < -3.0: linear_damp = 2.5
	if global_position.y < -14.0: trafic.effacer(auto)

func _heurt(b: Node) -> void:
	if freeze or _choc > 0.0 or auto == null: return
	var v := _vit.length()
	if v < 5.0: return
	_choc = 0.25; auto.degats = minf(auto.degats + v / 90.0, 1.4); _montrer(); var n := _vit / v
	if Game.fx: Game.fx.impact(&"metal", global_position + n, -n, clampf(v / 14.0, 0.5, 2.0))
	Sound.at(&"voiture_choc", global_position, clampf(v * 0.4 - 8.0, -8.0, 3.0))
	if b.has_method(&"take_hit") and not (b is StaticBody3D): b.take_hit(Hit.make(v * 2.2, &"throw", n, global_position + n * 1.5, v * 0.5, self, v > 12.0))
	if auto.degats >= 1.0 and _feu < 0.0 and not auto.brule: _feu = randf_range(0.8, 2.4)

func _exploser() -> void:
	_feu = -1.0; auto.brule = true; auto.degats = 1.4; auto.sale = true; liberer(); var p := global_position + Vector3.UP * 0.6
	if is_instance_valid(_fume): _fume.queue_free()
	_fume = trafic.fumee(self, true)
	if Game.fx: Game.fx.explosion(p, 6.0, 1.0)
	Sound.at(&"explosion_voiture", p, 4.0); apply_impulse(Vector3(randf_range(-1, 1), 6.5, randf_range(-1, 1)) * mass, Vector3(randf_range(-0.5, 0.5), 0, randf_range(-1, 1)))
	var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = 6.0; q.shape = s; q.transform.origin = p; q.collision_mask = 2 | 8 | 16 | 32; q.exclude = [get_rid()]
	for r in get_world_3d().direct_space_state.intersect_shape(q, 12):
		var c: Object = r.collider
		if c and c.has_method(&"take_hit"): var d: Vector3 = c.global_position + Vector3.UP - p; c.take_hit(Hit.make(lerpf(45.0, 12.0, clampf(d.length() / 6.0, 0, 1)), &"explosion", d, p, 9.0, self, true))
	trafic.effrayer(p, 45.0)

func _exit_tree() -> void:
	if auto: auto.corps = null
