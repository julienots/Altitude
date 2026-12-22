extends Node3D
## Anneau de courant d'air : filets de vent en rotation. Franchi quand le héros traverse son plan à l'intérieur.
const Terrain := preload("res://missions/terrain.gd")
static var _mesh: ArrayMesh
var radius := 5.0
var _last := 0.0
var _mat: ShaderMaterial
var _primed := false

## Pose des anneaux orientés le long du parcours, relevés tant qu'un mur les gêne.
static func course(points: Array[Vector3], parent: Node3D, r := 5.0) -> Array:
	var list := []
	var placed: Array[Vector3] = []
	for q in points:
		var at := q
		for k in 40:
			if Terrain.sphere_free(at, r * 0.9, 1) and (placed.is_empty() or Terrain.sees(placed[-1], at, 1)): break
			at.y += 5.0
		placed.append(at)
	for i in placed.size():
		var n: Node3D = load("res://missions/ring.gd").new()
		n.radius = r
		parent.add_child(n)
		var dir := placed[mini(i + 1, placed.size() - 1)] - placed[maxi(i - 1, 0)]
		if dir.length() < 0.1: dir = Vector3.FORWARD
		dir = dir.normalized()
		n.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT), placed[i])
		list.append(n)
	return list

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := MeshInstance3D.new()
	m.mesh = _ring()
	m.scale = Vector3(radius, radius, radius)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://missions/anneau.gdshader")
	m.material_override = _mat
	add_child(m)

static func _ring() -> ArrayMesh:
	if _mesh: return _mesh
	# Bande cylindrique évasée, u autour, v dans l'épaisseur.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 64
	for i in n + 1:
		var a := TAU * i / n
		for j in 2:
			var r := 1.0 + 0.10 * (j * 2 - 1)
			st.set_uv(Vector2(float(i) / n, j))
			st.add_vertex(Vector3(cos(a) * r, sin(a) * r, (j - 0.5) * 0.34))
	for i in n:
		var k := i * 2
		for t in [k, k + 1, k + 2, k + 2, k + 1, k + 3]: st.add_index(t)
	_mesh = st.commit()
	return _mesh

func set_rank(k: int) -> void:
	visible = k >= 0 and k < 5
	_mat.set_shader_parameter(&"force", 1.0 if k == 0 else 0.34)
	_primed = false

func crossed(p: Player) -> bool:
	var l := to_local(p.global_position + Vector3.UP)
	var before := _last
	_last = l.z
	if not _primed: _primed = true; return false
	return signf(before) != signf(l.z) and Vector2(l.x, l.y).length() < radius * 1.12 and absf(before - l.z) < 12.0

func burst() -> void:
	var t := create_tween().set_parallel()
	t.tween_property(self, "scale", Vector3.ONE * 1.7, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_method(func(v: float) -> void: _mat.set_shader_parameter(&"force", v), 1.6, 0.0, 0.45)
	t.chain().tween_callback(func() -> void: visible = false)
