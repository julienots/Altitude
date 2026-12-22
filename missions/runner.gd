extends Node3D
## Exécute une aventure (mission ou délit) étape par étape : points de reprise, échec expliqué, relance.
signal step_changed
signal succeeded(def: Dictionary)
signal failed(reason: String)

const Steps := preload("res://missions/steps.gd")
const Terrain := preload("res://missions/terrain.gd")
const Npc := preload("res://missions/npc.gd")
const Prop := preload("res://missions/prop.gd")
const Fire := preload("res://missions/fire.gd")

var missions: Missions
var def := {}
var step: Steps.Base
var index := -1
var checkpoint := 0
var active := false
var minor := false             # délit : pas d'écran de défaite
var actors := {}               # nom -> Node3D
var points := {}               # points calculés une fois pour toute la mission
var stage: Node3D
var time_left := -1.0
var attempts := 1
var elapsed := 0.0
var _after := false

func start(d: Dictionary, at := 0) -> void:
	def = d
	active = true
	attempts = 1
	elapsed = 0.0
	checkpoint = at
	points = {}
	_enter(at, true)

func retry() -> void:
	attempts += 1
	_enter(checkpoint, true)

func _enter(i: int, rebuild: bool) -> void:
	if rebuild:
		clear_stage()
		stage = Node3D.new()
		stage.name = "Scene"
		add_child(stage)
		if def.has("decor"): def.decor.call(self)
		active = true
	index = i
	if index >= def.etapes.size():
		_finish()
		return
	var d: Dictionary = def.etapes[index]
	if d.has("si") and not d.si.call(self):
		_enter(i + 1, false)
		return
	if d.get("reprise", false) or index == 0: checkpoint = index
	if rebuild and d.has("retour"): missions.place_player(d.retour)
	if d.has("heure") and Game.city: Game.city.set_time(d.heure, 0.0 if rebuild else 6.0)
	if d.has("meteo") and Game.city: Game.city.set_weather(d.meteo)
	if d.has("musique"): Sound.music(d.musique)
	if d.has("avant"): d.avant.call(self)
	time_left = float(d.get("limite", -1.0))
	if time_left > 0.0 and missions.progress: time_left *= [1.4, 1.0, 0.9][missions.progress.difficulty]
	step = Steps.make(d.type)
	step.run = self
	step.def = d
	if d.has("radio"): missions.say(d.radio)
	step.begin()
	step_changed.emit()

func _physics_process(dt: float) -> void:
	if not active or step == null: return
	if not missions.playing(): return
	elapsed += dt
	step.time += dt
	if time_left > 0.0 and not step.done:
		time_left -= dt
		if time_left <= 0.0:
			fail(def.etapes[index].get("trop_tard", "Trop tard."))
			return
	var d: Dictionary = def.etapes[index]
	if d.has("surveille"):
		var why: String = d.surveille.call(self)
		if why != "":
			fail(why)
			return
	step.tick(dt)
	if not active or step == null: return
	if step.done: next()

func next() -> void:
	var d: Dictionary = def.etapes[index]
	step.end()
	missions.clear_markers(self)
	missions.clear_interactions(self)
	time_left = -1.0
	if d.has("fin"): d.fin.call(self)
	if d.has("apres"): missions.say(d.apres)
	_enter(index + 1, false)

func skip_to_done() -> void:
	if step: step.done = true

func fail(reason: String) -> void:
	if not active: return
	active = false
	if step: step.end()
	missions.clear_markers(self)
	missions.clear_interactions(self)
	failed.emit(reason)

func _finish() -> void:
	active = false
	step = null
	time_left = -1.0
	missions.clear_markers(self)
	missions.clear_interactions(self)
	succeeded.emit(def)

func stop() -> void:
	active = false
	if step: step.end()
	step = null
	missions.clear_markers(self)
	missions.clear_interactions(self)
	clear_stage()

func clear_stage() -> void:
	if step:
		step.end()
		step = null
	missions.clear_markers(self)
	missions.clear_interactions(self)
	actors.clear()
	if is_instance_valid(stage): stage.queue_free()
	stage = null

# --- Outils pour écrire l'histoire ----------------------------------------------------------------------------------

func text() -> String: return step.text() if step else ""
func count() -> String: return step.count() if step else ""

## Fige un point aléatoire ou coûteux : les étapes suivantes et les relances retrouvent le même.
func fix(key: StringName, what) -> Vector3:
	if not points.has(key): points[key] = Terrain.point(what)
	return points[key]

func at(what) -> Vector3:
	if what is StringName and points.has(what): return points[what]
	if what is StringName and is_instance_valid(actors.get(what)): return actors[what].global_position
	return Terrain.point(what)

func actor(id: StringName) -> Node3D:
	var a = actors.get(id)
	return a if is_instance_valid(a) else null

func put(id: StringName, n: Node3D) -> Node3D:
	actors[id] = n
	stage.add_child(n)
	if n is Node3D: n.reset_physics_interpolation()
	return n

func npc(id: StringName, look: StringName, where, pose: StringName = &"", face_to = null) -> Node3D:
	var n := Npc.create(look, at(where), pose, id)
	put(id, n)
	if face_to != null: n.face(at(face_to))
	else: n.watch = Game.player
	return n

func prop(id: StringName, model: String, where, options := {}, turn := 0.0) -> Node3D:
	var p := Prop.create(model, at(where), options)
	p.rotation.y = turn
	return put(id, p)

func fire(id: StringName, where, size := 1.0) -> Node3D: return put(id, Fire.create(at(where), size))

func foe(k: StringName, where, options := {}) -> Enemy:
	var o := options.duplicate()
	var face_to = o.get("vers", null)
	o.erase("vers")
	var e := Enemy.create(k, o)
	e.position = at(where) + (Vector3.UP * 4.0 if k == &"drone" else Vector3.UP * 0.05)
	stage.add_child(e)
	e.reset_physics_interpolation()
	if face_to != null: e.face(at(face_to))
	elif Game.player: e.face(Game.player.global_position)
	return e

func foes() -> Array:
	var l := []
	if is_instance_valid(stage):
		for c in stage.get_children(): if c is Enemy and not c.out: l.append(c)
	return l

## Où placer la caméra : acteur, joueur ou lieu.
func frame(what) -> Transform3D:
	if what is Vector3: return Transform3D(Basis.IDENTITY, what)
	if what is StringName:
		if what == &"joueur": return Transform3D(Basis(Vector3.UP, Game.player.heading), Game.player.global_position)
		var a := actor(what)
		if a: return Transform3D(Basis(Vector3.UP, a.heading if a.get(&"heading") != null else (a._heading if a is Enemy else a.rotation.y)), a.global_position)
		if points.has(what): return Transform3D(Basis.IDENTITY, points[what])
		return Terrain.place(what)
	if what is Array: return Transform3D(Terrain.place(what[0]).basis, at(what))
	return Transform3D(Basis.IDENTITY, at(what))
