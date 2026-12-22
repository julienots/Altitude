extends StaticBody3D
## Objet de mission : à manipuler, à détruire ou à défendre.
signal broken(prop: Node3D)
signal damaged(prop: Node3D)
const Models := preload("res://missions/models.gd")
var model := "caisse"
var health := 60.0
var max_health := 60.0
var breakable := false        # le joueur peut le casser
var defended := false         # les adversaires peuvent le casser
var weak: Array = []          # types de coups qui comptent double
var immune: Array = []        # types sans effet
var needs: Array = []         # seuls ces types comptent
var display_name := ""
var body: Node3D
var gone := false
var explode := 0.0

static func create(m: String, at: Vector3, options := {}) -> StaticBody3D:
	var p: StaticBody3D = load("res://missions/prop.gd").new()
	p.model = m
	p.position = at
	for o in options: p.set(o, options[o])
	return p

func _ready() -> void:
	max_health = health
	collision_layer = 1 << 1
	collision_mask = 0
	body = Models.make(model)
	add_child(body)
	add_child(Models.box_shape(body))
	if breakable: add_to_group(&"breakables")

func take_hit(h: Hit) -> void:
	if gone: return
	var from_enemy: bool = h.source is Enemy
	if from_enemy and not defended: return
	if not from_enemy and not breakable: return
	if not needs.is_empty() and h.kind not in needs:
		if Game.fx: Game.fx.impact(&"metal", h.point, -h.direction, 0.4)
		return
	health -= h.amount * (2.0 if h.kind in weak else 1.0)
	damaged.emit(self)
	if health <= 0.0: destroy()

func destroy() -> void:
	if gone: return
	gone = true
	health = 0.0
	collision_layer = 0
	remove_from_group(&"breakables")
	if Game.fx:
		Game.fx.explosion(global_position + Vector3.UP * 0.8, 3.0, maxf(0.4, explode))
		Game.fx.debris(global_position + Vector3.UP * 0.8, Vector3.UP, 14, &"metal")
	Sound.at(&"explosion_voiture", global_position)
	body.visible = false
	broken.emit(self)
	get_tree().create_timer(3.0, false).timeout.connect(queue_free)
