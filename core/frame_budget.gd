extends Node
## Ajuste l'échelle de rendu 3D pour tenir la cadence. L'interface reste en pleine définition.
const RANGES := [Vector2(0.42, 0.62), Vector2(0.5, 0.78), Vector2(0.62, 1.0)]
var scale := 0.7
var _average := 1.0 / 60.0
var _wait := 2.0

func _ready() -> void:
	set_process(OS.get_name() == "Android")
	Game.settings_changed.connect(_apply)
	_apply()

func _apply() -> void:
	var r: Vector2 = RANGES[clampi(int(Game.settings.qualite), 0, 2)]
	scale = clampf(scale, r.x, r.y) if OS.get_name() == "Android" else 1.0
	get_viewport().scaling_3d_scale = scale

func _process(dt: float) -> void:
	var real := minf(dt / maxf(Engine.time_scale, 0.05), 0.1)
	_average = lerpf(_average, real, 0.04)
	_wait -= real
	if _wait > 0.0: return
	var r: Vector2 = RANGES[clampi(int(Game.settings.qualite), 0, 2)]
	var next := scale
	if _average > 1.0 / 41.0: next = maxf(r.x, scale - 0.06)
	elif _average < 1.0 / 56.0: next = minf(r.y, scale + 0.03)
	if not is_equal_approx(next, scale):
		scale = next
		get_viewport().scaling_3d_scale = scale
		_wait = 1.2
	else: _wait = 0.4
