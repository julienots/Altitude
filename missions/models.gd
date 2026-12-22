extends RefCounted
## Accès aux accessoires modelés. Une seule instance de chaque scène en mémoire, partagée.
static var _cache := {}

static func make(name: String) -> Node3D:
	if not _cache.has(name): _cache[name] = load("res://missions/models/%s.glb" % name)
	var n: Node3D = _cache[name].instantiate() if _cache[name] else Node3D.new()
	return n

static func first_mesh(name: String) -> Mesh:
	var n := make(name)
	var l := n.find_children("*", "MeshInstance3D", true, false)
	var m: Mesh = l[0].mesh if not l.is_empty() else null
	n.free()
	return m

## Une boîte de collision ajustée au modèle.
static func box_shape(n: Node3D) -> CollisionShape3D:
	var b := bounds(n)
	var s := BoxShape3D.new()
	s.size = b.size
	var c := CollisionShape3D.new()
	c.shape = s
	c.position = b.get_center()
	return c

static func bounds(n: Node3D) -> AABB:
	var b := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = m.transform * m.get_aabb()
		b = bb if first else b.merge(bb)
		first = false
	return b

static var _glow: Dictionary = {}
## Matière additive à halo doux, pour les éclats, balises et faisceaux.
static func halo(color: Color, billboard := true) -> StandardMaterial3D:
	var key := [color, billboard]
	if _glow.has(key): return _glow[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_fog = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.albedo_color = color
	m.albedo_texture = soft()
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
	_glow[key] = m
	return m

static var _soft: GradientTexture2D
static func soft() -> GradientTexture2D:
	if _soft == null:
		_soft = GradientTexture2D.new()
		_soft.width = 64; _soft.height = 64
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(.5, .5); _soft.fill_to = Vector2(1.0, .5)
		_soft.gradient = Gradient.new()
		_soft.gradient.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 1.0])
		_soft.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
	return _soft
