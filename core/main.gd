extends Node3D
## Assemble les modules dans l'ordre, puis rend la main.
var _slow_left := 0.0
var _slow_scale := 1.0
var _ambience_wait := 0.0
var _chargement := false      # des personnages se chargent encore en tâche de fond

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.name = "Interface"
	layer.layer = 10
	add_child(layer)
	Game.hud = HUD.new()
	Game.hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(Game.hud)
	await get_tree().process_frame
	_chargement = not Avatar.precharge()      # les personnages se chargent en tâche de fond pendant que la ville se construit
	Game.city = City.new()
	Game.city.name = "Ville"
	_pausable(Game.city)
	add_child(Game.city)
	await Game.city.setup()
	RenderingServer.global_shader_parameter_set(&"ville_lampes", load("res://city/tex/lampes.png"))
	Game.fx = FX.new()
	_pausable(Game.fx)
	add_child(Game.fx)
	Game.fx.slowmo.connect(slow)
	var cam := HeroCamera.new()
	Game.camera = cam
	add_child(cam)
	Game.fx.shake.connect(cam.add_trauma)
	Game.player = Player.new()
	_pausable(Game.player)
	add_child(Game.player)
	cam.target = Game.player
	Game.player.teleport(Game.city.spawn_point)
	cam.make_current()
	await get_tree().physics_frame
	while not Avatar.precharge(): await get_tree().process_frame
	await Game.fx.warm_up()
	add_child(preload("res://core/frame_budget.gd").new())
	Game.missions = Missions.new()
	_pausable(Game.missions)
	add_child(Game.missions)
	Game.missions.setup()
	Game.hud.setup()
	Game.ready_to_play.emit()

func _pausable(n: Node) -> void:
	n.process_mode = Node.PROCESS_MODE_PAUSABLE

func slow(scale: float, duration: float) -> void:
	# Le ralenti le plus marqué l'emporte ; sa durée est en temps réel.
	if _slow_left > 0.0 and scale > _slow_scale: return
	_slow_scale = clampf(scale, 0.05, 1.0)
	_slow_left = duration

func _process(dt: float) -> void:
	if _chargement: _chargement = not Avatar.precharge()
	var real := dt / maxf(Engine.time_scale, 0.05)
	if _slow_left > 0.0:
		_slow_left -= real
		Engine.time_scale = _slow_scale
	elif Engine.time_scale < 1.0: Engine.time_scale = minf(1.0, Engine.time_scale + real * 7.0)
	if not Game.player or get_tree().paused: return
	var p := Game.player.global_position
	Game.city.update_focus(p, Game.player.velocity)
	RenderingServer.global_shader_parameter_set(&"ville_nuit", Game.city.sky.night)
	Sound.wind(Game.player.speed if Game.player.flying else Game.player.speed * 0.4)
	_ambience_wait -= real
	if _ambience_wait <= 0.0:
		_ambience_wait = 0.5
		Sound.ambience({"hour": Game.city.time_of_day, "altitude": p.y - 6.0, "district": Game.city.district(p), "rain": Game.city.weather == &"pluie"})
