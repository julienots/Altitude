extends AnimatableBody3D
## Corps d'un passant proche : couche 5, encaisse un coup (chute puis fuite). Porte un Avatar s'il existe, sinon rien (la silhouette reste dessinée).
var avatar: Node3D
var fiche                     # Passants.Piéton
var groupe: Node3D
func _init() -> void:
	collision_layer = 1 << 4; collision_mask = 0; sync_to_physics = false; add_to_group(&"civils")
	var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = 0.28; s.height = 1.72; c.shape = s; c.position.y = 0.88; add_child(c)
func take_hit(hit: Hit) -> void:
	if fiche: groupe.frapper(fiche, hit)
