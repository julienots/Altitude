extends Node
## Cadrages de cinématique. Prend la caméra du jeu, évite les murs, rend la main sans saut.
const Terrain := preload("res://missions/terrain.gd")
var running := false
var loop := false
var _shots: Array = []
var _i := -1
var _t := 0.0
var _resolve: Callable
var _shake := 0.0

func _init() -> void: process_priority = 60

## Un plan : {sur: cible, de: décalage local, a: décalage final, vise: décalage visé, sujet: autre cible visée, duree, fov}
func play(shots: Array, resolve: Callable, turn := false) -> void:
	if shots.is_empty(): return
	loop = turn
	_shots = shots
	_resolve = resolve
	_i = 0
	_t = 0.0
	running = true
	if Game.camera is HeroCamera: Game.camera.cinematic = true
	if Game.player and Game.player.avatar: Game.player.avatar.visible = true
	_place(0.0)

func length() -> float:
	var s := 0.0
	for k in _shots: s += float(k.get("duree", 3.0))
	return s

func stop() -> void:
	if not running: return
	running = false
	_shots = []
	if Game.camera is HeroCamera:
		Game.camera.cinematic = false
		Game.camera.fov = 58.0
		Game.camera.snap()

func _process(dt: float) -> void:
	if not running or get_tree().paused: return
	_t += dt / maxf(Engine.time_scale, 0.05)
	var d := float(_shots[_i].get("duree", 3.0))
	if _t >= d and (_i < _shots.size() - 1 or loop):
		_i = (_i + 1) % _shots.size()
		_t = 0.0
		d = float(_shots[_i].get("duree", 3.0))
	_place(clampf(_t / d, 0.0, 1.0))

func _place(u: float) -> void:
	if Game.camera == null: return
	var s: Dictionary = _shots[_i]
	var t: Transform3D = _resolve.call(s.get("sur", &"joueur"))
	var u2 := smoothstep(0.0, 1.0, u) if s.get("doux", true) else u
	var off: Vector3 = s.get("de", Vector3(0.8, 1.7, -2.4))
	off = off.lerp(s.get("a", off), u2)
	var aim: Vector3 = s.get("vise", Vector3(0, 1.5, 0))
	aim = aim.lerp(s.get("vise_fin", aim), u2)
	var focus := (_resolve.call(s.sujet) as Transform3D).origin + aim if s.has("sujet") else t * aim
	var eye := t * off
	if s.get("mur", true) and Terrain:
		var r := Terrain.ray(focus, eye, 1)
		if r: eye = focus + (r.position - focus) * 0.88
	if eye.distance_to(focus) < 0.05: eye += Vector3(0.1, 0.1, 0.4)
	var dir := (focus - eye).normalized()
	Game.camera.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT), eye)
	Game.camera.fov = lerpf(s.get("fov", 42.0), s.get("fov_fin", s.get("fov", 42.0)), u2)
