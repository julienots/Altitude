extends MultiMeshInstance3D
## Réserve circulaire de particules sans état : une naissance = une matrice écrite, tout le mouvement est calculé
## dans le shader à partir de l'horloge. Un seul appel de dessin par lot, aucune allocation en jeu.
## Matrice : x = vitesse ; y = (naissance, vie, frein) ; z = (taille début, taille fin, gravité) ; origine = départ.
var fin := -1.0
var nombre := 0
var emis := 0
var _tete := 0
var _mm: MultiMesh

static func creer(parent: Node, nom: String, maille: Mesh, mat: Material, n: int, priorite := 0) -> MultiMeshInstance3D:
	var l: MultiMeshInstance3D = load("res://fx/lot.gd").new()
	l._preparer(nom, maille, mat, n, priorite)
	parent.add_child(l)
	return l

func _preparer(nom: String, maille: Mesh, mat: Material, n: int, priorite: int) -> void:
	name = nom
	nombre = n
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = maille
	_mm.instance_count = n
	var zero := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	for i in n: _mm.set_instance_transform(i, zero)
	_mm.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	multimesh = _mm
	mat.render_priority = priorite
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = _mm.custom_aabb
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false

func naitre(p: Vector3, v: Vector3, naissance: float, vie: float, frein: float, t0: float, t1: float, gravite: float, couleur: Color, extra: Color) -> int:
	var i := _tete
	_tete = (_tete + 1) % nombre
	_mm.set_instance_transform(i, Transform3D(v, Vector3(naissance, vie, frein), Vector3(t0, t1, gravite), p))
	_mm.set_instance_color(i, couleur)
	_mm.set_instance_custom_data(i, extra)
	fin = maxf(fin, naissance + vie)
	emis += 1
	return i

func brut(t: Transform3D, naissance: float, vie: float, couleur: Color, extra: Color) -> int:
	var i := _tete
	_tete = (_tete + 1) % nombre
	_mm.set_instance_transform(i, t)
	_mm.set_instance_color(i, couleur)
	_mm.set_instance_custom_data(i, extra)
	fin = maxf(fin, naissance + vie)
	emis += 1
	return i

func eteindre(i: int) -> void:
	_mm.set_instance_transform(i, Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO))

func avancer(horloge: float) -> void:
	var vivant := horloge < fin
	if vivant != visible: visible = vivant
	if vivant: (material_override as ShaderMaterial).set_shader_parameter(&"clock", horloge)

## Efface tout (changement de scène, banc d'essai).
func vider() -> void:
	for i in nombre: eteindre(i)
	fin = -1.0
