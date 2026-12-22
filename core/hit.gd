class_name Hit extends RefCounted
## Un coup porté à un combattant ou à un objet destructible.
var amount := 10.0
var kind: StringName = &"punch"   # punch kick slam beam shock throw metal fire ice bullet explosion fall
var direction := Vector3.FORWARD
var point := Vector3.ZERO
var force := 6.0                  # variation de vitesse en m/s
var source: Node = null
var heavy := false

static func make(a: float, k: StringName, dir: Vector3, at: Vector3, f := 6.0, from: Node = null, is_heavy := false) -> Hit:
	var h := Hit.new()
	h.amount = a; h.kind = k; h.direction = dir.normalized() if dir.length() > 0.001 else Vector3.UP
	h.point = at; h.force = f; h.source = from; h.heavy = is_heavy
	return h
