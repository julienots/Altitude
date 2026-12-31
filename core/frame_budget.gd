extends Node
## Tient la cadence : définition 3D et rayon de détail de la ville s'ajustent par petits pas. L'interface reste en pleine définition.
## Cadence bloquée à 60 par défaut : un écran à 120 Hz alterne sinon des images de 8 et 16 ms, et ça se voit plus que 60 réguliers.
const RANGES := [Vector2(0.42, 0.62), Vector2(0.5, 0.78), Vector2(0.62, 1.0)]
const TRIANGLES := [330000, 440000, 600000]     # budget d'une image par qualité ; la ville entière à l'horizon en prend déjà 276 000
var scale := 0.7
var _average := 1.0 / 60.0
var _wait := 2.0
var _avant := 0.0            # durée d'image avant la dernière baisse de définition
var _vain := 0               # baisses restées sans effet : le processeur limite, pas l'image
var _gel := 0.0              # secondes pendant lesquelles on ne touche plus à la définition
var _mesure := 0.0
var _mobile := OS.get_name() == "Android"

func _ready() -> void:
	Game.settings_changed.connect(_apply)
	_apply()

func _cible() -> float: return 120.0 if Game.settings.get("cadence_120", false) else 60.0
func _plage() -> Vector2: return RANGES[clampi(int(Game.settings.qualite), 0, 2)]

func _apply() -> void:
	var r := _plage()
	scale = clampf(scale, r.x, r.y) if _mobile else 1.0
	get_viewport().scaling_3d_scale = scale
	if _mobile: Engine.max_fps = int(_cible())
	_average = 1.0 / _cible(); _vain = 0; _gel = 0.0; _wait = 2.0

func _process(dt: float) -> void:
	if get_tree().paused: return
	var real := minf(dt / maxf(Engine.time_scale, 0.05), 0.1)
	_mesure -= real
	if _mesure <= 0.0: _mesure = 0.4; _triangles()
	if not _mobile: return
	_average = lerpf(_average, real, 0.04)
	_gel = maxf(0.0, _gel - real)
	_wait -= real
	if _wait > 0.0: return
	_wait = 0.4
	var r := _plage(); var ideal := 1.0 / _cible()
	if _avant > 0.0:
		# La baisse précédente a-t-elle servi ? Sinon on rend la netteté et on allège la ville à la place.
		_vain = _vain + 1 if _average > _avant * 0.97 else 0
		_avant = 0.0
		if _vain >= 2: _vain = 0; _gel = 25.0; _pose(minf(r.y, scale + 0.08)); _serre(0.12)
	if _average > ideal * 1.12:
		if _gel > 0.0 or scale <= r.x + 0.001: _serre(0.05)
		else: _avant = _average; _pose(maxf(r.x, scale - 0.04)); _wait = 1.3
	elif _average < ideal * 1.04 and _gel <= 0.0 and scale < r.y - 0.001: _pose(minf(r.y, scale + 0.02)); _wait = 2.0

func _pose(s: float) -> void:
	scale = s
	get_viewport().scaling_3d_scale = s

func _serre(d: float) -> void:
	if Game.city: Game.city.sectors.serrage = clampf(Game.city.sectors.serrage - d, 0.55, 1.0)

## Une vue trop chargée resserre façades détaillées, arbres proches et portée des ombres ; tout se rouvre quand la vue s'allège.
func _triangles() -> void:
	if Game.city == null: return
	var n := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var budget: int = TRIANGLES[clampi(int(Game.settings.qualite), 0, 2)]
	if n > budget: _serre(clampf(float(n - budget) / budget, 0.02, 0.12))
	elif n < budget * 0.84 and (not _mobile or _average < 1.0 / _cible() * 1.06): _serre(-0.015)
