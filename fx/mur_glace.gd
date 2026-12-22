extends StaticBody3D
## Rempart de cristaux : bloque le passage et les tirs, se fissure puis éclate sous les coups.
const VIE := 60.0
var vie := 0.0
var _reste := 0.0
var _ids := PackedInt32Array()
var _forme: CollisionShape3D

func _init() -> void:
	name = "MurGlace"
	top_level = true
	collision_layer = 0
	collision_mask = 0
	add_to_group(&"breakables")
	_forme = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(6.4, 3.0, 0.8)
	_forme.shape = b
	_forme.position.y = 1.5
	_forme.disabled = true
	add_child(_forme)

func libre() -> bool: return vie <= 0.0

func dresser(p: Vector3, d: Vector3) -> void:
	if not libre(): tomber()
	vie = VIE
	_reste = 9.0
	global_transform = Transform3D(Basis.looking_at(d, Vector3.UP), p)
	reset_physics_interpolation()
	collision_layer = 1
	_forme.disabled = false
	_ids.clear()
	var fx := FX.courant
	Sound.at(&"glace_mur", p)
	if not fx: return
	var cote := global_basis.x
	for i in 30:
		var x := (i / 29.0 - 0.5) * 6.4
		var h := lerpf(3.5, 2.1, absf(x) / 3.2) * randf_range(0.45, 1.12)
		var e := cote * (x + randf_range(-0.15, 0.15)) + d * randf_range(-0.38, 0.38)
		_ids.append(fx.cristal(p + e - Vector3.UP * 0.15, (Vector3.UP + cote * (x * 0.06 + randf_range(-0.10, 0.10)) + d * randf_range(-0.2, 0.2)).normalized() * h, randf_range(0.20, 0.36), 9.3, absf(x) * 0.05))
	fx.trace(FX.Trace.GIVRE, p, Vector3.UP, 7.4, 11.0, 0.0, 0.4, 1.0)
	fx.gravats(p + Vector3.UP * 0.3, Vector3.UP, 24, 5.0, 0.06, Color(0.62, 0.8, 0.9), &"verre", 0.0, 0.9)
	for i in 6: fx.volute(p + cote * randf_range(-3, 3) + Vector3.UP * 0.5, Vector3.UP * 0.8 + d * randf_range(-1, 1), 0.7, 2.6, 1.8, Color(0.86, 0.93, 1.0, 0.28), 1.5, 0.3, -0.5)
	fx.shake.emit(0.3, p)

func take_hit(hit: Hit) -> void:
	if libre(): return
	vie -= hit.amount * (1.6 if hit.kind in [&"beam", &"fire", &"shock", &"throw"] else 1.0)
	if FX.courant: FX.courant.impact(&"ice", hit.point, -hit.direction, 0.6)
	if vie <= 0.0: tomber()

func tomber() -> void:
	vie = 0.0
	collision_layer = 0
	_forme.set_deferred(&"disabled", true)
	var fx := FX.courant
	Sound.at(&"glace_bris", global_position)
	if not fx: return
	for i in _ids: fx.lots[&"glace"].eteindre(i)
	for i in 5:
		var p := global_position + global_basis.x * (i - 2) * 1.3 + Vector3.UP * 1.3
		fx.gravats(p, Vector3.UP * 0.3, 16, 5.0, 0.22, Color(0.60, 0.78, 0.88), &"verre", 0.0, 1.2)
		fx.volute(p, Vector3(randfn(0, 1), 0.6, randfn(0, 1)), 0.8, 3.0, 1.8, Color(0.86, 0.93, 1.0, 0.34), 1.6, 0.5)

func _physics_process(dt: float) -> void:
	if libre(): return
	_reste -= dt
	if _reste <= 0.0:
		vie = 0.0
		collision_layer = 0
		_forme.disabled = true
