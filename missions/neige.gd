extends Node3D
## Tempête de neige artificielle : flocons autour de la caméra, brume froide, givre au sol. Appartient à la mission, disparaît avec elle.
var _p: GPUParticles3D
var _env: Environment
var _before := {}
var force := 1.0
var _wind: AudioStreamPlayer3D

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_p = GPUParticles3D.new()
	_p.amount = 900
	_p.lifetime = 2.6
	_p.preprocess = 2.6
	_p.visibility_aabb = AABB(Vector3(-22, -14, -22), Vector3(44, 28, 44))
	_p.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(18, 8, 18)
	pm.direction = Vector3(1, -0.45, 0.3)
	pm.spread = 14.0
	pm.initial_velocity_min = 6.0
	pm.initial_velocity_max = 13.0
	pm.gravity = Vector3(0, -1.5, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.4
	pm.turbulence_noise_scale = 3.0
	pm.scale_min = 0.5
	pm.scale_max = 1.5
	_p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.075, 0.075)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = preload("res://missions/models.gd").soft()
	m.albedo_color = Color(0.92, 0.96, 1.0, 0.9)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	_p.draw_pass_1 = q
	_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_p)
	_wind = Sound.loop(&"glace_blizzard_boucle", self, -2.0)
	_env = get_world_3d().environment
	if _env:
		for k in ["fog_enabled", "fog_light_color", "fog_density", "fog_sky_affect"]: _before[k] = _env.get(k)
		_env.fog_enabled = true
		_env.fog_light_color = Color(0.68, 0.76, 0.86)
		_env.fog_density = 0.022
		_env.fog_sky_affect = 0.75

func _process(_dt: float) -> void:
	if Game.camera: global_position = Game.camera.global_position + Vector3(-4, 4, -1)

func calm_down() -> void:
	_p.emitting = false
	if _env: create_tween().tween_property(_env, "fog_density", float(_before.get("fog_density", 0.001)), 3.0)

func _exit_tree() -> void:
	if _env: for k in _before: _env.set(k, _before[k])
