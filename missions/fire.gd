extends Node3D
## Foyer d'incendie : flammes, fumée, lueur. S'éteint par l'onde de choc, par le froid, ou en l'étouffant de près.
signal extinguished
static var _flame: ShaderMaterial
static var _smoke: ShaderMaterial
static var lights := 0
var size := 1.0
var burning := true
var hurts := true
var _light: OmniLight3D
var _parts: Array[GPUParticles3D] = []
var _loop: AudioStreamPlayer3D
var _t := 0.0
var _burn_in := 0.0

static func create(at: Vector3, s := 1.0) -> Node3D:
	var f: Node3D = load("res://missions/fire.gd").new()
	f.position = at
	f.size = s
	return f

static func _noise() -> NoiseTexture2D:
	var t := NoiseTexture2D.new()
	t.width = 128; t.height = 128; t.seamless = true
	t.noise = FastNoiseLite.new()
	t.noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	t.noise.frequency = 0.022
	return t

func _ready() -> void:
	if _flame == null:
		var n := _noise()
		_flame = ShaderMaterial.new(); _flame.shader = preload("res://missions/flamme.gdshader"); _flame.set_shader_parameter(&"bruit", n)
		_smoke = ShaderMaterial.new(); _smoke.shader = preload("res://missions/fumee.gdshader"); _smoke.set_shader_parameter(&"bruit", n)
	_parts.append(_emit(_flame, 16, 0.95, Vector2(1.5, 2.3) * size, 0.25, Vector2(0.75, 1.25)))
	_parts.append(_emit(_smoke, 12, 3.4, Vector2(2.6, 2.6) * size, 2.4, Vector2(0.9, 1.9)))
	_parts[1].position.y = 1.7 * size
	if lights < 4:
		lights += 1
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.5, 0.2)
		_light.omni_range = 11.0 * size
		_light.light_energy = 2.2
		_light.position.y = 1.4
		add_child(_light)
	_loop = Sound.loop(&"feu_boucle", self, -4.0)

func _exit_tree() -> void:
	if _light: lights -= 1; _light = null

func _emit(m: Material, n: int, life: float, quad: Vector2, rise: float, scales: Vector2) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.preprocess = life
	p.visibility_aabb = AABB(Vector3(-4, -1, -4) * size, Vector3(8, 12, 8) * size)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.75 * size
	pm.direction = Vector3.UP
	pm.spread = 8.0
	pm.initial_velocity_min = rise * 0.7
	pm.initial_velocity_max = rise * 1.3
	pm.gravity = Vector3.ZERO
	pm.scale_min = scales.x
	pm.scale_max = scales.y
	pm.angle_min = 0.0; pm.angle_max = 360.0
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = quad
	q.center_offset.y = quad.y * 0.42 if m == _flame else 0.0
	q.material = m
	p.draw_pass_1 = q
	add_child(p)
	return p

func _physics_process(dt: float) -> void:
	_t += dt
	if _light and burning: _light.light_energy = 2.0 + sin(_t * 13.0) * 0.25 + sin(_t * 31.0) * 0.18
	if not burning or not hurts or Game.player == null: return
	_burn_in -= dt
	var d := Game.player.global_position - global_position
	if _burn_in <= 0.0 and Vector2(d.x, d.z).length() < 0.95 * size and absf(d.y) < 1.8:
		_burn_in = 0.7
		Game.player.take_hit(Hit.make(3.0 * float(Game.missions.progress.diff().degats) if Game.missions else 3.0, &"fire", d + Vector3.UP * 0.1, Game.player.global_position + Vector3.UP, 0.0, self))

func put_out() -> void:
	if not burning: return
	burning = false
	for p in _parts: p.emitting = false
	Sound.at(&"feu_impact", global_position)
	if _loop: _loop.stop()
	if _light: create_tween().tween_property(_light, "light_energy", 0.0, 0.6)
	extinguished.emit()
	get_tree().create_timer(4.0, false).timeout.connect(queue_free)
