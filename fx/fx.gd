class_name FX extends Node3D
## Effets visuels de tout le jeu. Aucun nœud ni matière n'est créé pendant l'action : tout vient des réserves bâties ici.
## Les gestes de base (étincelles, volutes, traces…) servent aussi aux pouvoirs et aux boss ; voir docs/fx.md.
signal shake(amount: float, point: Vector3)
signal slowmo(scale: float, duration: float)

const Lot := preload("res://fx/lot.gd")
const FERRAILLE := preload("res://fx/ferraille.gd")
const S := "res://fx/shaders/"
const TX := "res://fx/tex/"
const MUR_SON := 118.0
enum Trace {CRATERE, FISSURES, BRULURE, FONDU, GIVRE, PNEU, ECLAT, VERRE}

static var courant: FX
var clock := 0.0
var lots := {}
var rayons: Array[MeshInstance3D] = []
var ondes: Array[MeshInstance3D] = []
var nappes: Array[MeshInstance3D] = []
var _nappe_etat: Array[Dictionary] = []
var boucliers: Array[MeshInstance3D] = []
var ferrailles: Array[RigidBody3D] = []
var modeles := {}
var _lampes: Array[OmniLight3D] = []
var _lampe_fin := PackedFloat32Array()
var _lampe_vie := PackedFloat32Array()
var _lampe_e := PackedFloat32Array()
var _onde_etat: Array[Dictionary] = []
var _debris: Array[RigidBody3D] = []
var _debris_fin := PackedFloat32Array()
var _debris_taille := PackedVector3Array()
var _debris_tete := 0
var _blocs: Array[MultiMeshInstance3D] = []
var _foyers: Array[Dictionary] = []
var _cone: MeshInstance3D
var _cone_t := 9.0
var _ruban: MeshInstance3D
var _pts := PackedVector4Array()
var _pt_t := 0.0
var _ruban_force := 0.0
var _rase := 0.0
var _sonique := false
var _lueur := Vector4.ZERO
var _lueur_teinte := Vector3(1, 0.5, 0.2)
var _g := RandomNumberGenerator.new()
var _bruit: Texture2D
var _requete := PhysicsRayQueryParameters3D.new()

func _init() -> void:
	name = "Effets"
	courant = self

func _ready() -> void:
	add_to_group(&"fx")
	_g.seed = 20
	_bruit = load(TX + "bruit.png")
	var sc: Node = (load("res://fx/modeles.glb") as PackedScene).instantiate()
	for m: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false): modeles[String(m.name)] = m.mesh
	sc.free()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	for d in [["explosion", 14, false, 1.55], ["boule", 72, false, 1.15], ["feu", 40, true, 1.0], ["fumee", 220, false, 0.0]]:
		var m := _mat("volume", {"planche_a": load(TX + d[0] + "_a.png"), "planche_b": load(TX + d[0] + "_b.png"), "boucle": d[2], "feu": d[3], "hate": 0.70 if d[0] == "explosion" else 1.0})
		lots[StringName(d[0])] = Lot.creer(self, "Volutes_" + d[0], q, m, d[1], 2 if d[0] != "fumee" else 1)
	lots[&"etincelles"] = Lot.creer(self, "Etincelles", q, _mat("etincelle", {}), 900, 4)
	lots[&"lueurs"] = Lot.creer(self, "Lueurs", q, _mat("lueur", {}), 48, 5)
	lots[&"air"] = Lot.creer(self, "AirChaud", q, _mat("air", {"bruit": _bruit}), 24, -4)
	lots[&"gravats"] = Lot.creer(self, "Gravats", _petit(modeles.bloc_1), _mat("eclat", {"bruit": _bruit}), 380)
	lots[&"verre"] = Lot.creer(self, "Tessons", modeles.tesson, _mat("eclat", {"bruit": _bruit, "rugosite": 0.05, "metal": 0.25, "reflet": 0.9}), 240)
	lots[&"feuilles"] = Lot.creer(self, "Feuilles", _feuille(), _mat("eclat", {"bruit": _bruit, "rugosite": 0.8, "reflet": 0.2, "planant": 0.35}), 70)
	lots[&"traces"] = Lot.creer(self, "Traces", q, _mat("trace", {"traces_a": load(TX + "traces_a.png"), "traces_n": load(TX + "traces_n.png"), "bruit": _bruit}), 140, -2)
	lots[&"arcs"] = Lot.creer(self, "Arcs", _bande(28), _mat("arc", {}), 96, 5)
	lots[&"glace"] = Lot.creer(self, "Cristaux", modeles.cristal, _mat("glace", {"bruit": _bruit}), 200)
	for i in 5:
		var r := _forme(_bande(56), _mat("rayon", {"bruit": _bruit, "graine": i * 0.37}), 5, "Rayon%d" % i)
		rayons.append(r)
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	sph.radial_segments = 48
	sph.rings = 24
	for i in 3:
		ondes.append(_forme(sph, _mat("onde", {"bruit": _bruit}), -3, "Onde%d" % i))
		_onde_etat.append({"t": 9.0, "vie": 1.0, "r0": 0.0, "r1": 1.0, "force": 1.0, "vapeur": 0.5})
	var tore := _tore()
	for i in 5:
		nappes.append(_forme(tore, _mat("nappe", {"bruit": _bruit}), 0, "Nappe%d" % i))
		nappes[i].custom_aabb = AABB(Vector3(-20, -1, -20), Vector3(40, 8, 40))
		_nappe_etat.append({"t": 9.0, "vie": 1.0, "r0": 0.0, "r1": 1.0, "h": 1.0, "lin": false})
	var hexa := _sphere_hexagonale(9)
	for i in 2:
		var b := _forme(hexa, _mat("bouclier", {"bruit": _bruit}), 4, "Bouclier%d" % i)
		(b.material_override as ShaderMaterial).set_shader_parameter(&"coups", _coups_vides())
		boucliers.append(b)
	_cone = _forme(_tronc(), _mat("vapeur", {"bruit": _bruit}), 1, "ConeVapeur")
	_pts.resize(128)
	_ruban = _forme(_filets(), _mat("ruban", {"bruit": _bruit}), 1, "Filets")
	_ruban.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	for i in 5:
		var l := OmniLight3D.new()
		l.visible = false
		l.omni_attenuation = 1.3
		l.shadow_enabled = false
		l.light_specular = 0.7
		add_child(l)
		_lampes.append(l)
	_lampe_fin.resize(5); _lampe_vie.resize(5); _lampe_e.resize(5)
	_batir_debris()
	_batir_ferraille()

func _exit_tree() -> void:
	if courant == self: courant = null

func _mat(nom: String, p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(S + nom + ".gdshader")
	for k in p: m.set_shader_parameter(k, p[k])
	return m

func _forme(maille: Mesh, mat: Material, priorite: int, nom: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = nom
	m.mesh = maille
	mat.render_priority = priorite
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.extra_cull_margin = 400.0 if nom.begins_with("Rayon") else 1.0
	m.visible = false
	add_child(m)
	return m

# --- Boucle ----------------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	clock += dt
	for l in lots.values(): l.avancer(clock)
	_lueur.w = maxf(0.0, _lueur.w - dt * _lueur.w * 5.0)
	for i in _lampes.size():
		if not _lampes[i].visible: continue
		var u := (_lampe_fin[i] - clock) / _lampe_vie[i]
		if u <= 0.0: _lampes[i].visible = false
		else: _lampes[i].light_energy = _lampe_e[i] * u * u * (0.88 + 0.12 * sin(clock * 71.0 + i))
	if clock > _brume_t:
		_brume_t = clock + 0.5
		_suivre_brume()
	for n in [&"fumee", &"explosion"]:
		if lots[n].visible:
			var m: ShaderMaterial = lots[n].material_override
			m.set_shader_parameter(&"lueur", _lueur)
			m.set_shader_parameter(&"lueur_teinte", _lueur_teinte)
	for i in ondes.size():
		var e := _onde_etat[i]
		if not ondes[i].visible: continue
		e.t += dt
		var u: float = e.t / e.vie
		if u >= 1.0:
			ondes[i].visible = false
			continue
		ondes[i].scale = Vector3.ONE * lerpf(e.r0, e.r1, 1.0 - pow(1.0 - u, 1.7))
		var m: ShaderMaterial = ondes[i].material_override
		m.set_shader_parameter(&"force", e.force * pow(1.0 - u, 1.4))
		m.set_shader_parameter(&"vapeur", e.vapeur * (1.0 - u))
	for i in nappes.size():
		var e := _nappe_etat[i]
		if not nappes[i].visible: continue
		e.t += dt
		var u: float = e.t / e.vie
		if u >= 1.0:
			nappes[i].visible = false
			continue
		var m: ShaderMaterial = nappes[i].material_override
		m.set_shader_parameter(&"age", u)
		m.set_shader_parameter(&"rayon", lerpf(e.r0, e.r1, u if e.lin else 1.0 - exp(-4.5 * u)))
		m.set_shader_parameter(&"haut", e.h * (0.25 + 0.95 * pow(u, 0.45)))
	for i in range(_foyers.size() - 1, -1, -1):
		var f := _foyers[i]
		f.t -= dt
		f.pas -= dt
		if f.t <= 0.0: _foyers.remove_at(i)
		elif f.pas <= 0.0:
			f.pas = 0.42
			var g: float = f.r * _g.randf_range(0.75, 1.35)
			naitre(&"feu", f.p + _dans_disque(f.r * 0.35) + Vector3.UP * g * 0.66, Vector3.ZERO, _g.randf_range(1.0, 1.7), 1.0, g * 1.4, g * 1.9, 0.0, Color(0.2, 0.19, 0.18, 0.5), _g.randf_range(-0.14, 0.14), 0.0, -g * 0.70, 0.8 * minf(f.t, 1.0))
			volute(f.p + Vector3.UP * f.r * 1.5, Vector3.UP * 1.5, f.r * 0.8, f.r * 3.2, 3.6, Color(0.07, 0.065, 0.06, 0.42), 0.5, -0.5)
			if _g.randf() < 0.5: lumiere(f.p + Vector3.UP * f.r, Color(1, 0.5, 0.18), 1.6 * f.r, 5.0 * f.r + 2.0, 0.9)
	_suivre_debris()
	_suivre_ruban(dt)
	if _cone.visible:
		_cone_t += dt
		if _cone_t > 0.55: _cone.visible = false
		(_cone.material_override as ShaderMaterial).set_shader_parameter(&"clock", clock)
		(_cone.material_override as ShaderMaterial).set_shader_parameter(&"force", sin(clampf(_cone_t / 0.55, 0.0, 1.0) * PI) * 1.2)

# --- Gestes de base --------------------------------------------------------------------------------------------------

func qualite() -> int: return clampi(int(Game.settings.qualite), 0, 2)
func _nb(n: int) -> int: return maxi(1, int(n * [0.5, 1.0, 1.5][qualite()]))
func _dans_disque(r: float) -> Vector3:
	var a := _g.randf() * TAU
	return Vector3(cos(a), 0, sin(a)) * r * sqrt(_g.randf())
func _autour(n: Vector3, ouverture: float) -> Vector3:
	return (n + Vector3(_g.randfn(), _g.randfn(), _g.randfn()) * ouverture).normalized()

func naitre(lot: StringName, p: Vector3, v: Vector3, vie: float, frein: float, t0: float, t1: float, gravite: float, c: Color, angle := 0.0, tour := 0.0, sol := -99.0, emission := 1.0, retard := 0.0) -> void:
	lots[lot].naitre(p, v, clock + retard, vie, frein, t0, t1, gravite, c, Color(angle, tour, sol, emission))

## Volute de fumée ou de poussière. sol = hauteur du sol par rapport à p (adoucit la coupe), -99 si loin du sol.
func volute(p: Vector3, v: Vector3, t0: float, t1: float, vie: float, c: Color, frein := 1.2, gravite := -0.1, sol := -99.0, retard := 0.0) -> void:
	naitre(&"fumee", p, v, vie, frein, t0, t1, gravite, c, _g.randf_range(-0.6, 0.6) + (PI if _g.randf() < 0.3 else 0.0), _g.randf_range(-0.12, 0.12), sol, 0.0, retard)

func souffle_vapeur(p: Vector3, v: Vector3, t0: float, t1: float, vie: float, op: float) -> void:
	volute(p, v, t0, t1, vie, Color(0.95, 0.97, 1.0, op), 2.2, -0.35)

func etincelles(p: Vector3, n: Vector3, nb: int, vitesse: float, vie: float, c := Color(1, 1, 1, 1), ouverture := 0.6, elan := Vector3.ZERO, largeur := 0.006, rebond := 0.45) -> void:
	var sol := hauteur_sol(p) - p.y if nb > 3 else -99.0
	for i in _nb(nb):
		var v := _autour(n, ouverture) * vitesse * pow(_g.randf_range(0.25, 1.0), 1.4) * 1.3 + elan
		lots[&"etincelles"].naitre(p, v, clock + _g.randf() * 0.02, vie * _g.randf_range(0.45, 1.25), 0.9, largeur * _g.randf_range(0.6, 1.3), 0.032, 9.8, c, Color(sol + 0.01, rebond, 0.0, _g.randf()))

## Braises légères qui montent et dérivent (feu, éveil).
func braises(p: Vector3, r: float, nb: int, montee: float, vie: float, c := Color(1, 0.9, 0.8, 1), v0 := Vector3.ZERO) -> void:
	for i in _nb(nb):
		lots[&"etincelles"].naitre(p + _autour(Vector3.ZERO, 1.0) * r * _g.randf(), v0 + Vector3(_g.randfn() * 0.4, montee * _g.randf_range(0.5, 1.4), _g.randfn() * 0.4), clock + _g.randf() * 0.1, vie * _g.randf_range(0.6, 1.3), 0.5, 0.007, 0.02, 0.0, c, Color(-99, 0, _g.randf_range(0.2, 0.8), _g.randf()))

func eclair(p: Vector3, t0: float, t1: float, vie: float, c: Color, v := Vector3.ZERO) -> void:
	lots[&"lueurs"].naitre(p, v, clock, vie, 0.0, t0, t1, 0.0, c, Color(_g.randf() * 9.0, 0, 0, 0))

func air_chaud(p: Vector3, t0: float, t1: float, vie: float, force: float, v := Vector3.ZERO) -> void:
	if qualite() == 0: return
	lots[&"air"].naitre(p, v, clock, vie, 0.0, t0, t1, 0.0, Color(1, 1, 1, force), Color(_g.randf(), 0, 0, 0))

func gravats(p: Vector3, n: Vector3, nb: int, vitesse: float, taille: float, c: Color, lot: StringName = &"gravats", chaleur := 0.0, ouverture := 0.65) -> void:
	var sol := hauteur_sol(p + n * 0.1) - p.y
	for i in _nb(nb):
		var t := taille * pow(_g.randf_range(0.3, 1.0), 2.0) * 1.5
		var k := c * _g.randf_range(0.7, 1.2)
		k.a = chaleur * _g.randf()
		lots[lot].naitre(p + _autour(Vector3.ZERO, 1.0) * taille, _autour(n, ouverture) * vitesse * _g.randf_range(0.25, 1.2), clock, _g.randf_range(2.6, 5.0), 0.25, t, 0.0, 9.8, k, Color(sol, 0.32 if lot == &"gravats" else 0.2, _g.randf_range(4.0, 22.0), _g.randf()))

func feuilles(p: Vector3, r: float, v: Vector3, nb: int) -> void:
	var sol := hauteur_sol(p) - p.y
	for i in _nb(nb):
		var papier := _g.randf() < 0.3
		var c := Color(0.62, 0.61, 0.57, 0) if papier else Color(0.23, 0.16, 0.06, 0).lerp(Color(0.12, 0.17, 0.05, 0), _g.randf())
		lots[&"feuilles"].naitre(p + _dans_disque(r), v * _g.randf_range(0.3, 1.0) + Vector3(_g.randfn(), _g.randf_range(1.0, 3.5), _g.randfn()), clock + _g.randf() * 0.1, _g.randf_range(3.5, 6.0), 1.6, _g.randf_range(0.18, 0.26) if papier else _g.randf_range(0.06, 0.10), 0.0, 1.6, c, Color(sol, 0.0, _g.randf_range(2.0, 7.0), _g.randf()))

## Marque orientée sur une surface. chaleur = durée du rougeoiement ; pousse = durée d'apparition depuis le centre.
func trace(type: int, p: Vector3, n: Vector3, taille: float, vie := 40.0, chaleur := 0.0, pousse := 0.0, op := 1.0, teinte := Color.WHITE, axe := Vector3.ZERO, longueur := 0.0, repete := 0.0) -> int:
	n = n.normalized()
	var x := axe
	if x == Vector3.ZERO: x = n.cross(Vector3(0.3, 0.2, 0.93) if absf(n.y) < 0.95 else Vector3(1, 0, 0)).rotated(n, _g.randf() * TAU)
	x = (x - n * x.dot(n)).normalized()
	var z := x.cross(n)
	return lots[&"traces"].brut(Transform3D(x * (longueur if longueur > 0.0 else taille), Vector3(clock, chaleur, op), z * taille, p), clock, vie, teinte, Color(type, vie, pousse, repete))

func arc(a: Vector3, b: Vector3, c: Color, largeur := 0.006, vie := 0.12, amplitude := 0.10, courbure := 0.0) -> void:
	lots[&"arcs"].naitre(a, b - a, clock, vie, largeur, _g.randf() * 60.0, amplitude, courbure, c, Color())

func cristal(p: Vector3, axe: Vector3, rayon: float, vie: float, retard := 0.0) -> int:
	return lots[&"glace"].naitre(p, axe, clock + retard, vie, rayon, _g.randf(), 0.0, 0.0, Color.WHITE, Color())

func lumiere(p: Vector3, c: Color, energie: float, portee: float, vie: float) -> void:
	var k := 0
	for i in _lampes.size():
		if not _lampes[i].visible:
			k = i
			break
		if _lampes[i].light_energy < _lampes[k].light_energy: k = i
	if _lampes[k].visible and _lampes[k].light_energy > energie: return
	var l := _lampes[k]
	l.global_position = p
	l.light_color = c
	l.omni_range = portee
	l.light_energy = energie
	l.visible = true
	_lampe_e[k] = energie
	_lampe_vie[k] = vie
	_lampe_fin[k] = clock + vie
	if energie * portee * 0.1 > _lueur.w:
		_lueur = Vector4(p.x, p.y, p.z, minf(energie * portee * 0.1, 7.0))
		_lueur_teinte = Vector3(c.r, c.g, c.b)

func onde(p: Vector3, r0: float, r1: float, vie: float, force: float, vapeur := 0.5) -> void:
	if qualite() == 0 and force < 0.8: return
	var k := 0
	for i in ondes.size():
		if not ondes[i].visible: k = i
	ondes[k].global_position = p
	ondes[k].scale = Vector3.ONE * maxf(r0, 0.05)
	ondes[k].visible = true
	_onde_etat[k] = {"t": 0.0, "vie": vie, "r0": r0, "r1": r1, "force": force, "vapeur": vapeur}

## Gouttes arrachées à un corps mouillé ou à une flaque.
func gouttes(p: Vector3, elan: Vector3, nb := 6) -> void:
	gravats(p, elan.normalized() + Vector3.UP * 0.2, nb, elan.length() * 0.5 + 1.0, 0.022, Color(0.66, 0.77, 0.83), &"verre", 0.0, 0.5)

## Rouleau de poussière continu : une seule surface au ras du sol, sans boules isolées.
func nappe(p: Vector3, r0: float, r1: float, h: float, vie: float, c: Color, regulier := false) -> void:
	var k := 0
	for i in nappes.size():
		if not nappes[i].visible:
			k = i
			break
		if _nappe_etat[i].t / _nappe_etat[i].vie > _nappe_etat[k].t / _nappe_etat[k].vie: k = i
	nappes[k].global_position = p
	nappes[k].visible = true
	_nappe_etat[k] = {"t": 0.0, "vie": vie, "r0": r0, "r1": r1, "h": h, "lin": regulier}
	var m: ShaderMaterial = nappes[k].material_override
	m.set_shader_parameter(&"teinte", c)
	m.set_shader_parameter(&"graine", _g.randf())
	m.set_shader_parameter(&"age", 0.0)
	m.set_shader_parameter(&"rayon", r0)

func foyer(p: Vector3, r: float, duree: float) -> void:
	if _foyers.size() < 6: _foyers.append({"p": p, "r": r, "t": duree, "pas": 0.0})

func hauteur_sol(p: Vector3, profondeur := 14.0) -> float:
	var h := toucher(p + Vector3.UP * 0.4, p + Vector3.DOWN * profondeur, 1)
	return h.position.y if h else p.y - 60.0

func toucher(a: Vector3, b: Vector3, masque := 1, exclus: Array[RID] = []) -> Dictionary:
	_requete.from = a
	_requete.to = b
	_requete.collision_mask = masque
	_requete.exclude = exclus
	return get_world_3d().direct_space_state.intersect_ray(_requete)

func teinte_sol(p: Vector3) -> Color:
	var s: StringName = Game.city.surface(p) if Game.city else &"beton"
	return {&"herbe": Color(0.20, 0.15, 0.09), &"sable": Color(0.60, 0.49, 0.33), &"bois": Color(0.33, 0.24, 0.15), &"asphalte": Color(0.30, 0.29, 0.28), &"gravier": Color(0.45, 0.42, 0.38)}.get(s, Color(0.50, 0.47, 0.43))

## Couronne de poussière rasante chassée par une onde.
func couronne(p: Vector3, r0: float, vitesse: float, nb: int, taille: float, c: Color, vie := 1.8, retard := 0.0) -> void:
	var portee := r0 + vitesse / 2.6
	if retard <= 0.0: nappe(p, r0, portee, taille * 0.8, vie * 1.15, Color(c.r, c.g, c.b, minf(c.a * 1.9, 1.0)))
	# quelques volutes étirées et diaphanes cassent la régularité du rouleau
	nb = _nb(int(nb * 0.6))
	for i in nb:
		var a := (i + _g.randf() * 0.9) * TAU / maxi(nb, 1)
		var d := Vector3(cos(a), 0, sin(a))
		var t := taille * _g.randf_range(0.8, 1.7)
		var q := p + d * r0 * _g.randf_range(0.7, 1.3) + Vector3.UP * t * 0.15
		volute(q, d * vitesse * _g.randf_range(0.45, 1.15) + Vector3.UP * _g.randf_range(0.1, 0.8), t * 0.9, t * 2.6, vie * _g.randf_range(0.7, 1.25), Color(c.r, c.g, c.b, c.a * _g.randf_range(0.25, 0.5)), 2.6, 0.12, -t * 0.15, retard)

# --- API du contrat --------------------------------------------------------------------------------------------------

func impact(kind: StringName, point: Vector3, normal: Vector3, strength := 1.0) -> void:
	var n := normal.normalized() if normal.length_squared() > 0.001 else Vector3.UP
	var s := clampf(strength, 0.15, 3.0)
	var pous := teinte_sol(point)
	match kind:
		&"punch":
			# le choc se lit par l'air chassé et la poussière des vêtements, pas par un flash
			eclair(point, 0.06 * s, 0.42 * s, 0.07, Color(1.0, 0.93, 0.82, 0.30 * s))
			air_chaud(point, 0.25, 1.0 * s, 0.16, 0.9)
			for i in 3: volute(point, _autour(n, 0.8) * 1.6 * s, 0.10, 0.5 * s, 0.55, Color(0.62, 0.58, 0.53, 0.26), 3.5)
			etincelles(point, n, int(4 * s), 4.0, 0.25, Color(0.8, 0.78, 0.72, 0.0), 0.8, Vector3.ZERO, 0.004)
			if s > 1.2: onde(point, 0.1, 1.5 * s, 0.22, 0.55, 0.12)
			shake.emit(0.10 * s, point)
		&"metal":
			eclair(point, 0.08, 0.55 * s, 0.08, Color(1.0, 0.80, 0.52, 0.7))
			etincelles(point, n, int(26 * s), 8.5, 0.55, Color(1, 1, 1, 1), 0.55)
			volute(point, n * 0.7, 0.10, 0.6, 0.8, Color(0.4, 0.4, 0.42, 0.22), 2.5)
			lumiere(point + n * 0.2, Color(1.0, 0.72, 0.4), 1.6 * s, 4.0, 0.12)
			shake.emit(0.10 * s, point)
		&"concrete", &"landing":
			var sol := kind == &"landing"
			var c := Color(pous.r, pous.g, pous.b, 0.62)
			if sol:
				couronne(point, 0.35 * s, 5.0 * s, int(9 + 7 * s), 0.55 + 0.45 * s, c, 1.1 + 0.6 * s)
				if s > 0.62:
					gravats(point + Vector3.UP * 0.06, Vector3.UP, int(16 * s), 3.6 * s, 0.055, pous * 0.8, &"gravats", 0.0, 1.0)
					trace(Trace.CRATERE if s > 1.0 else Trace.ECLAT, point, n, 1.5 + 1.9 * s, 45.0)
					onde(point + Vector3.UP * 0.1, 0.3, 4.5 * s, 0.32, 0.7, 0.10)
				if s > 1.1:
					debris(point + Vector3.UP * 0.1, n, int(5 * s), &"beton")
					couronne(point, 0.6, 9.0 * s, int(10 * s), 0.8 * s, c, 2.4, 0.05)
			else:
				for i in _nb(int(9 + 5 * s)):
					var k := _g.randf()
					volute(point + n * 0.08, _autour(n, 0.55 + 0.5 * k) * lerpf(9.0, 2.5, k) * s, 0.16, lerpf(0.9, 1.9, k) * s, _g.randf_range(0.5, 1.5), Color(pous.r * 0.85, pous.g * 0.85, pous.b * 0.85, lerpf(0.42, 0.22, k)), 4.2, 0.55)
				gravats(point + n * 0.05, n, int(24 * s), 5.0 * s, 0.06, pous * 0.8)
				debris(point + n * 0.15, n, int(3 * s), &"beton")
				trace(Trace.ECLAT, point, n, 0.7 + 0.9 * s, 45.0)
			shake.emit((0.16 if sol else 0.14) * s * s, point)
		&"beam":
			etincelles(point, n, int(9 * s), 7.0, 0.7, Color(1, 1, 1, 1), 0.7, Vector3.ZERO, 0.008)
			gravats(point, n, int(3 * s), 4.0, 0.03, Color(0.06, 0.05, 0.05), &"gravats", 1.4)
			volute(point + n * 0.1, n * 0.8 + Vector3.UP * 0.9, 0.18, 1.3 * s, 1.7, Color(0.18, 0.17, 0.16, 0.42), 1.4, -0.5)
			air_chaud(point + n * 0.2, 0.6, 1.5, 0.4, 0.8, Vector3.UP * 0.8)
		&"shock":
			onde(point, 0.3 * s, 5.0 * s, 0.35, 1.0, 0.45)
			for i in _nb(int(8 * s)):
				var d := n.cross(_autour(n, 1.0)).normalized()
				volute(point + d * 0.4 * s, d * 11.0 * s + n * 2.0, 0.3, 1.7 * s, 0.6, Color(0.9, 0.92, 0.95, 0.20), 4.0)
			shake.emit(0.22 * s, point)
		&"fire":
			naitre(&"boule", point + n * 0.25, n * 1.4, 0.75, 1.5, 1.1 * s, 2.1 * s, -0.8, Color(0.10, 0.09, 0.08, 0.8), _g.randf() * TAU, 0.0)
			etincelles(point, n, int(14 * s), 5.5, 0.7, Color(1, 0.9, 0.8, 1), 0.9)
			braises(point, 0.4 * s, int(6 * s), 1.6, 1.4)
			volute(point + n * 0.4, Vector3.UP * 1.6, 0.5, 2.0 * s, 2.0, Color(0.08, 0.075, 0.07, 0.5), 0.9, -0.5)
			lumiere(point + n * 0.4, Color(1, 0.48, 0.16), 3.0 * s, 6.0, 0.35)
			trace(Trace.BRULURE, point, n, 1.4 * s, 30.0, 0.45)
			shake.emit(0.10 * s, point)
		&"ice":
			for i in _nb(int(4 * s)): volute(point, _autour(n, 0.8) * 2.0, 0.2, 1.3 * s, 1.2, Color(0.86, 0.93, 1.0, 0.36), 2.6, 0.5)
			gravats(point, n, int(16 * s), 4.5, 0.05, Color(0.62, 0.80, 0.90), &"verre")
			etincelles(point, n, int(8 * s), 3.5, 0.5, Color(0.55, 0.75, 0.9, 0.0), 0.8, Vector3.ZERO, 0.004)
			trace(Trace.GIVRE, point, n, 1.8 * s, 16.0, 0.0, 0.5, 0.9)
		&"bullet":
			etincelles(point, n, int(7 * s), 7.0, 0.22, Color(1, 1, 1, 1), 0.5, Vector3.ZERO, 0.004)
			volute(point + n * 0.03, n * 1.6, 0.05, 0.45, 0.7, Color(pous.r, pous.g, pous.b, 0.42), 3.2)
			gravats(point, n, 4, 2.6, 0.018, pous * 0.8)
			trace(Trace.ECLAT, point, n, 0.16, 30.0)
		&"glass":
			gravats(point, n, int(46 * s), 4.6, 0.10, Color(0.50, 0.60, 0.62), &"verre", 0.0, 0.9)
			gravats(point, -n, int(14 * s), 2.0, 0.07, Color(0.50, 0.60, 0.62), &"verre", 0.0, 0.9)
			etincelles(point, n, int(12 * s), 4.0, 0.5, Color(0.7, 0.8, 0.85, 0.0), 0.9, Vector3.ZERO, 0.004)
			volute(point, n, 0.2, 1.2 * s, 0.7, Color(0.85, 0.88, 0.9, 0.18), 2.5)
			trace(Trace.VERRE, point, n, 1.5 * s, 25.0, 0.0, 0.0, 0.8)
			Sound.at(&"verre_bris", point)
		&"water":
			# gerbe : couronne de gouttes, colonne centrale, embruns
			gravats(point, Vector3.UP * 0.9, int(46 * s), 5.5 * s, 0.045, Color(0.62, 0.74, 0.80), &"verre", 0.0, 0.8)
			gravats(point, Vector3.UP, int(18 * s), 8.5 * s, 0.07, Color(0.70, 0.80, 0.85), &"verre", 0.0, 0.18)
			# filets d'eau minces, lancés vite et qui retombent : pas de vapeur en suspension
			for i in _nb(int(30 * s)):
				var an := i * 2.399
				var haut := i % 3 == 0
				var d := Vector3(cos(an), 3.2 if haut else _g.randf_range(1.1, 1.9), sin(an)).normalized()
				volute(point + Vector3(cos(an), 0, sin(an)) * 0.2 * s, d * _g.randf_range(2.2, 4.6) * sqrt(s) * (1.25 if haut else 1.0), 0.06, _g.randf_range(0.16, 0.34) * s, _g.randf_range(0.5, 0.85), Color(0.74, 0.82, 0.87, 0.42), 0.2, 9.8)
			nappe(point, 0.2, 1.8 * s, 0.14 * s, 0.7, Color(0.82, 0.88, 0.92, 0.5))
		_: impact(&"concrete", point, n, s)

func explosion(point: Vector3, radius: float, power: float) -> void:
	var r := maxf(radius, 0.8)
	var dure := clampf(r / 3.0, 0.42, 1.0)      # une petite charge ne bouche pas la vue longtemps
	var sol := hauteur_sol(point, r * 1.6 + 1.0)
	var bas := point.y - sol < r * 1.5
	var rel := sol - point.y if bas else -99.0
	Sound.at(&"explosion_proche", point, minf(linear_to_db(clampf(power, 0.3, 2.0)), 5.0), _g.randf_range(0.92, 1.05))
	# 1. éclair, 2. front de pression, 3. boule de feu, 4. fumée éclairée, 5. débris, 6. poussière qui reste
	eclair(point, r * 1.6, r * 4.6, 0.11, Color(1.0, 0.86, 0.62, 1.4))
	lumiere(point + Vector3.UP * r * 0.35, Color(1.0, 0.56, 0.24), 7.0 * minf(power, 1.6), r * 6.0 + 5.0, 0.75)
	onde(point, r * 0.35, r * 3.4, 0.36, 1.2, 0.35)
	naitre(&"explosion", point + Vector3.UP * r * 0.75, Vector3.UP * 0.9, 4.6 * dure, 0.8, r * 2.9, r * 4.0, -0.25, Color(0.13, 0.12, 0.11, 1.0), _g.randf_range(-0.35, 0.35), 0.0, rel - r * 0.75 if bas else -99.0, 1.25)
	if qualite() > 0:
		var d := _dans_disque(r * 0.6)
		naitre(&"explosion", point + d + Vector3.UP * r * 0.15, d.normalized() * 1.6 + Vector3.UP * 0.9, 3.8 * dure, 1.5, r * 1.7, r * 2.6, -0.3, Color(0.10, 0.095, 0.09, 0.95), _g.randf_range(-1.2, 1.2), 0.0, rel - r * 0.15 if bas else -99.0, 1.1, 0.06)
	for i in _nb(5):
		var v := _autour(Vector3.UP * 0.5, 0.8)
		naitre(&"boule", point + v * r * 0.4, v * r * 2.4, _g.randf_range(0.45, 0.85), 2.6, r * 0.8, r * 1.7, -1.0, Color(0.07, 0.065, 0.06, 0.85), _g.randf() * TAU, 0.0, -99.0, 1.2, _g.randf() * 0.12)
	for i in _nb(4):
		volute(point + _dans_disque(r * 0.5) + Vector3.UP * r * 0.5, Vector3.UP * _g.randf_range(1.0, 2.4) + _dans_disque(1.0), r * 1.3, r * 2.8, _g.randf_range(3.6, 6.0) * dure, Color(0.09, 0.085, 0.08, 0.5), 0.7, -0.35, -99.0, _g.randf_range(0.1, 1.1))
	etincelles(point, Vector3.UP * 0.35, 46, r * 5.0 + 5.0, 1.3, Color(1, 1, 1, 1), 1.0, Vector3.ZERO, 0.012)
	braises(point + Vector3.UP * r * 0.5, r, 16, 2.2, 2.6)
	gravats(point, Vector3.UP * 0.6, 34, r * 3.0 + 3.0, 0.09, Color(0.08, 0.075, 0.07), &"gravats", 1.2, 0.9)
	air_chaud(point + Vector3.UP * r, r * 1.6, r * 3.4, 1.6, 0.9, Vector3.UP * 1.4)
	if bas:
		var s := Vector3(point.x, sol, point.z)
		var pous := teinte_sol(s)
		couronne(s, r * 0.5, r * 4.2, 18, r * 0.8, Color(pous.r, pous.g, pous.b, 0.5), 2.8)
		trace(Trace.BRULURE, s, Vector3.UP, r * 3.0, 60.0, 2.5)
		if power > 0.7: trace(Trace.CRATERE, s, Vector3.UP, r * 2.0, 60.0, 1.2)
		debris(s + Vector3.UP * 0.3, Vector3.UP, int(4 + 4 * minf(power, 2.0)), &"beton")
		if power > 0.6:
			for i in 2: foyer(s + _dans_disque(r * 0.8), 0.5 + 0.12 * r, 3.5 + _g.randf() * 2.5)
	_souffler(point, r * 2.2, 5.0 * power)
	shake.emit(clampf(0.35 * power + r * 0.05, 0.2, 0.9), point)
	if power >= 1.5: slowmo.emit(0.35, 0.12)

## Pousse les corps libres : le décor réagit à toute explosion ou onde.
func _souffler(p: Vector3, r: float, dv: float) -> void:
	for c in corps_proches(p, r, (1 << 1) | (1 << 5)):
		if c is RigidBody3D and not c.freeze:
			var d: Vector3 = c.global_position - p
			var k := clampf(1.0 - d.length() / r, 0.0, 1.0)
			c.apply_impulse((d.normalized() + Vector3.UP * 0.45) * dv * k * c.mass, Vector3(_g.randfn(), _g.randfn(), _g.randfn()) * 0.12)

var _sphere := SphereShape3D.new()
var _forme_req := PhysicsShapeQueryParameters3D.new()
func corps_proches(p: Vector3, r: float, masque: int, exclus: Array[RID] = [], maxi_ := 32) -> Array:
	_sphere.radius = r
	_forme_req.shape = _sphere
	_forme_req.transform = Transform3D(Basis.IDENTITY, p)
	_forme_req.collision_mask = masque
	_forme_req.exclude = exclus
	var vus := []
	for h in get_world_3d().direct_space_state.intersect_shape(_forme_req, maxi_):
		if h.collider and h.collider not in vus: vus.append(h.collider)
	return vus

func debris(point: Vector3, normal: Vector3, amount: int, material: StringName) -> void:
	if material == &"verre":
		gravats(point, normal, amount * 5, 5.0, 0.10, Color(0.5, 0.6, 0.62), &"verre")
		return
	var metal := material == &"metal"
	for i in _nb(mini(amount, 14)):
		var k := _debris_tete
		_debris_tete = (_debris_tete + 1) % _debris.size()
		var b := _debris[k]
		var t := pow(_g.randf_range(0.35, 1.0), 1.6) * 0.52
		_debris_taille[k] = Vector3(t, t * _g.randf_range(0.6, 1.0), t * _g.randf_range(0.7, 1.1)) * (Vector3(1, 0.35, 1) if metal else Vector3.ONE)
		var forme: BoxShape3D = (b.get_child(0) as CollisionShape3D).shape
		forme.size = _debris_taille[k] * 0.72
		b.mass = maxf(1.0, t * t * t * 1600.0)
		b.freeze = false
		b.process_mode = Node.PROCESS_MODE_INHERIT
		b.global_transform = Transform3D(Basis.from_euler(Vector3(_g.randf(), _g.randf(), _g.randf()) * TAU), point + normal * 0.25 + _autour(Vector3.ZERO, 1.0) * 0.35)
		b.reset_physics_interpolation()
		b.linear_velocity = _autour(normal, 0.55) * _g.randf_range(3.0, 8.5)
		b.angular_velocity = Vector3(_g.randfn(), _g.randfn(), _g.randfn()) * 6.0
		_debris_fin[k] = clock + _g.randf_range(7.0, 11.0)
		var teinte := Color(0.30, 0.31, 0.33) if metal else teinte_sol(point) * 1.7
		_blocs[k % 2].multimesh.set_instance_color(k / 2, teinte)
	if amount > 3: Sound.at(&"debris", point, -4.0)

func crack(point: Vector3, normal: Vector3, size: float) -> void:
	trace(Trace.CRATERE if size > 1.6 else Trace.ECLAT, point, normal, size, 60.0)
	if size > 3.0: trace(Trace.FISSURES, point + normal * 0.004, normal, size * 1.7, 60.0)
	var c := teinte_sol(point)
	for i in _nb(int(3 + size)): volute(point + _autour(Vector3.ZERO, 1.0) * size * 0.2, normal * 0.8, 0.3, 0.6 + size * 0.35, 1.8, Color(c.r, c.g, c.b, 0.34), 1.8, 0.1)

## Trace de gomme entre deux points de roulage (à appeler tous les 0,5 m environ pendant un freinage).
func trace_pneu(a: Vector3, b: Vector3, largeur := 0.22, op := 0.8) -> void:
	var d := b - a
	if d.length() < 0.05: return
	trace(Trace.PNEU, (a + b) * 0.5, Vector3.UP, largeur, 40.0, 0.0, 0.0, op, Color.WHITE, d, d.length() * 1.04, d.length() * 0.8)
	# fumée de gomme : filet continu de volutes minces entraînées par la glissade, jamais de bouffées isolées
	for i in 2:
		volute(a.lerp(b, _g.randf()) + Vector3(_g.randf_range(-0.12, 0.12), 0.07, _g.randf_range(-0.12, 0.12)), d.normalized() * _g.randf_range(1.0, 3.5) + Vector3.UP * _g.randf_range(0.15, 0.7), 0.14, _g.randf_range(0.6, 1.5), _g.randf_range(0.7, 1.5), Color(0.74, 0.74, 0.76, 0.13), 1.6, -0.12, -0.07)

func speed_effects(avatar: Avatar, velocity: Vector3) -> void:
	var v := velocity.length()
	var but := smoothstep(38.0, 95.0, v)
	_ruban_force = move_toward(_ruban_force, but, 0.03)
	if _ruban_force > 0.01 or _ruban.visible:
		var pas := clock - _pt_t > 0.022
		if pas: _pt_t = clock
		var i := 0
		# le corps est dessiné entre deux tics de physique : les filets suivent la position affichée
		var ecart := avatar.get_global_transform_interpolated().origin - avatar.global_position if avatar.is_inside_tree() else Vector3.ZERO
		for n in [&"hand_l", &"hand_r", &"foot_l", &"foot_r"]:
			var p := avatar.anchor(n) + ecart
			if pas:
				for k in range(i + 31, i, -1): _pts[k] = _pts[k - 1]
			_pts[i] = Vector4(p.x, p.y, p.z, _ruban_force * (1.0 if i < 64 else 0.6))
			i += 32
	if v > MUR_SON and not _sonique:
		_sonique = true
		var dir := velocity / v
		_cone.visible = true
		_cone_t = 0.0
		_cone.global_transform = Transform3D(_base_vers(dir), avatar.global_position + Vector3.UP + dir * 1.2)
		onde(avatar.global_position + Vector3.UP, 0.8, 16.0, 0.55, 1.4, 0.5)
		shake.emit(0.45, avatar.global_position)
		Sound.at(&"mur_du_son", avatar.global_position)
	elif v < MUR_SON * 0.8: _sonique = false
	if _cone.visible and v > 1.0: _cone.global_transform = Transform3D(_base_vers(velocity.normalized()).scaled_local(Vector3.ONE * (0.75 + _cone_t * 1.3)), avatar.get_global_transform_interpolated().origin + Vector3.UP * 0.9 + velocity.normalized() * 0.3)
	if v > 26.0 and clock > _rase:
		# rase-mottes : le sillage soulève poussière, papiers et feuilles
		_rase = clock + 0.07
		var p := avatar.global_position
		var h := toucher(p, p + Vector3.DOWN * 7.0, 1)
		if h:
			var c := teinte_sol(h.position)
			var f: float = smoothstep(26.0, 90.0, v) * (1.0 - (p.y - h.position.y) / 8.0)
			var cote := velocity.cross(Vector3.UP).normalized()
			for k in [-1.0, 1.0]: volute(h.position + cote * k * 0.7 + Vector3.UP * 0.25, cote * k * 4.0 * f + velocity * 0.12 + Vector3.UP * 0.8, 0.5, 3.2 * f + 0.8, 1.5, Color(c.r, c.g, c.b, 0.42 * f), 1.9, 0.1, -0.25)
			if _g.randf() < 0.35: feuilles(h.position + Vector3.UP * 0.1, 1.6, velocity * 0.25 + cote * _g.randf_range(-4, 4), 3)

func _suivre_ruban(_dt: float) -> void:
	_ruban.visible = _ruban_force > 0.01
	if _ruban.visible: (_ruban.material_override as ShaderMaterial).set_shader_parameter(&"pts", _pts)

var _brume_t := 0.0
## Recopie la loi du brouillard de la scène dans les volutes, qui le mélangent selon leur propre opacité.
func _suivre_brume() -> void:
	var cam := get_viewport().get_camera_3d()
	var e: Environment = cam.environment if cam and cam.environment else get_world_3d().environment
	var loi := Vector4.ZERO
	var c := Color.BLACK
	if e and e.fog_enabled:
		c = e.fog_light_color * e.fog_light_energy
		loi.x = e.fog_density
		if e.fog_mode == Environment.FOG_MODE_DEPTH: loi = Vector4(e.fog_density, e.fog_depth_begin, e.fog_depth_end, e.fog_depth_curve)
	for n in [&"fumee", &"explosion", &"boule", &"feu"]:
		var m: ShaderMaterial = lots[n].material_override
		m.set_shader_parameter(&"brume_loi", loi)
		m.set_shader_parameter(&"brume", c)

func _base_vers(d: Vector3) -> Basis:
	if d.length_squared() < 0.0001: return Basis.IDENTITY      # arrêt net pendant l'effet
	return Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.97 else Vector3.RIGHT)

# --- Rayons et boucliers, tenus par les pouvoirs ---------------------------------------------------------------------

func rayon(i: int, a: Vector3, b: Vector3, largeur: float, force: float) -> void:
	var r := rayons[i]
	r.visible = force > 0.01
	if not r.visible: return
	r.global_position = (a + b) * 0.5
	var m: ShaderMaterial = r.material_override
	m.set_shader_parameter(&"depart", a)
	m.set_shader_parameter(&"arrivee", b)
	m.set_shader_parameter(&"rayon", largeur)
	m.set_shader_parameter(&"force", force)
	m.set_shader_parameter(&"clock", clock)

func couper_rayons(de := 0, a := 3) -> void:
	for i in range(de, a): rayons[i].visible = false

func _coups_vides() -> PackedVector4Array:
	var c := PackedVector4Array()
	for i in 6: c.append(Vector4(0, 1, 0, -99))
	return c

# --- Préchauffage ----------------------------------------------------------------------------------------------------

## Montre chaque matière quelques images devant la caméra, minuscule, pour compiler tous les pipelines.
func warm_up() -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam: return
	var p := cam.global_position - cam.global_basis.z * 2.0
	var q := qualite()
	naitre(&"explosion", p, Vector3.ZERO, 0.3, 1, 0.02, 0.02, 0, Color(1, 1, 1, 0.1))
	naitre(&"boule", p, Vector3.ZERO, 0.3, 1, 0.02, 0.02, 0, Color(1, 1, 1, 0.1))
	naitre(&"feu", p, Vector3.ZERO, 0.3, 1, 0.02, 0.02, 0, Color(1, 1, 1, 0.1))
	volute(p, Vector3.ZERO, 0.02, 0.02, 0.3, Color(1, 1, 1, 0.1))
	etincelles(p, Vector3.UP, 1, 0.1, 0.3)
	eclair(p, 0.02, 0.02, 0.3, Color(0.05, 0.05, 0.05, 0.1))
	lots[&"air"].naitre(p, Vector3.ZERO, clock, 0.3, 0.0, 0.02, 0.02, 0.0, Color(1, 1, 1, 0.1), Color())
	for n in [&"gravats", &"verre", &"feuilles"]: lots[n].naitre(p, Vector3.ZERO, clock, 0.4, 0.1, 0.01, 0.0, 0.1, Color(0.3, 0.3, 0.3, 0), Color(-9, 0, 0, 0))
	trace(Trace.ECLAT, p, cam.global_basis.z, 0.02, 0.3)
	arc(p, p + Vector3.UP * 0.02, Color(0.05, 0.05, 0.05, 0.1), 0.001, 0.3)
	cristal(p, Vector3.UP * 0.02, 0.01, 0.8)
	rayon(4, p, p + Vector3.UP * 0.02, 0.005, 0.05)
	onde(p, 0.02, 0.03, 0.3, 1.0)
	nappe(p, 0.01, 0.02, 0.01, 0.3, Color(0.4, 0.4, 0.4, 0.1))
	var fixes: Array[Node3D] = [_cone, _ruban, boucliers[0]]
	for b in ferrailles: fixes.append(b)
	for m in _blocs: fixes.append(m)
	for f in fixes:
		f.visible = true
		if f is MeshInstance3D and f != _ruban:
			f.global_position = p
			f.scale = Vector3.ONE * 0.01
	(boucliers[0].material_override as ShaderMaterial).set_shader_parameter(&"charge", 0.5)
	for b in ferrailles: b.global_position = p + cam.global_basis.z * -3.0
	_blocs[0].multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.01), p))
	_blocs[1].multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.01), p))
	get_tree().call_group(&"fx_chauffe", &"chauffer", true)
	for i in 4: await get_tree().process_frame
	get_tree().call_group(&"fx_chauffe", &"chauffer", false)
	couper_rayons(0, 5)
	for f in fixes: f.visible = false
	for b in ferrailles: b.ranger()
	_cone.scale = Vector3.ONE
	boucliers[0].scale = Vector3.ONE
	for i in 2: _blocs[i].visible = true
	if q == 0: lots[&"air"].fin = -1.0

# --- Débris physiques et ferraille -----------------------------------------------------------------------------------

func _batir_debris() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(TX + "beton_couleur.jpg")
	mat.normal_enabled = true
	mat.normal_texture = load(TX + "beton_normale.jpg")
	mat.roughness = 0.95
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 1.4
	mat.vertex_color_use_as_albedo = true
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _sans_couleur(modeles["bloc_2" if k == 0 else "dalle"])
		mm.instance_count = 14
		mm.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
		var i := MultiMeshInstance3D.new()
		i.name = "Blocs%d" % k
		i.multimesh = mm
		i.material_override = mat
		i.custom_aabb = mm.custom_aabb
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		i.visible = false
		for j in 14: mm.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		add_child(i)
		_blocs.append(i)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.85
	pm.bounce = 0.12
	for k in 28:
		var b := RigidBody3D.new()
		b.name = "Debris%d" % k
		b.collision_layer = 1 << 1
		b.collision_mask = 1 | (1 << 1)
		b.physics_material_override = pm
		b.can_sleep = true
		var s := CollisionShape3D.new()
		s.shape = BoxShape3D.new()
		b.add_child(s)
		b.freeze = true
		b.process_mode = Node.PROCESS_MODE_DISABLED
		b.position = Vector3(k, -300, 0)
		add_child(b)
		_debris.append(b)
		_debris_taille.append(Vector3.ONE)
		_debris_fin.append(-1.0)

func _suivre_debris() -> void:
	var vu := [false, false]
	for k in _debris.size():
		if _debris_fin[k] < 0.0: continue
		var mm := _blocs[k % 2].multimesh
		var reste := _debris_fin[k] - clock
		if reste <= 0.0:
			_debris_fin[k] = -1.0
			mm.set_instance_transform(k / 2, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			var b := _debris[k]
			b.freeze = true
			b.process_mode = Node.PROCESS_MODE_DISABLED
			b.position = Vector3(k, -300, 0)
			continue
		vu[k % 2] = true
		var t := _debris[k].get_global_transform_interpolated()
		mm.set_instance_transform(k / 2, Transform3D(t.basis.orthonormalized().scaled_local(_debris_taille[k] * minf(1.0, reste * 1.5)), t.origin))
	for i in 2: _blocs[i].visible = vu[i]

func _batir_ferraille() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(TX + "metal_couleur.jpg")
	mat.orm_texture = null
	mat.metallic = 1.0
	mat.metallic_specular = 0.5
	mat.metallic_texture = load(TX + "metal_arm.jpg")
	mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	mat.roughness = 1.0
	mat.roughness_texture = load(TX + "metal_arm.jpg")
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.normal_enabled = true
	mat.normal_texture = load(TX + "metal_normale.jpg")
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var forme := {"tole": Vector3(1.3, 0.25, 0.95), "poutrelle": Vector3(0.18, 1.5, 0.25), "tuyau": Vector3(0.13, 1.2, 0.13)}
	for n in ["tole", "poutrelle", "tole", "tuyau", "tole", "poutrelle", "tuyau", "tole", "tole", "poutrelle"]:
		var b: RigidBody3D = FERRAILLE.new()
		b.batir(_sans_couleur(modeles[n]), mat, forme[n], ferrailles.size())
		add_child(b)
		ferrailles.append(b)

## Sort une pièce de métal arrachée du sol ou d'un mur ; null si toutes servent déjà.
func ferraille(p: Vector3) -> RigidBody3D:
	var vieille: RigidBody3D = null
	for b in ferrailles:
		if b.libre():
			b.sortir(p)
			return b
		if b.abandonnee() and (not vieille or b.fin < vieille.fin): vieille = b
	if vieille: vieille.sortir(p)
	return vieille

# --- Maillages --------------------------------------------------------------------------------------------------------

func _sans_couleur(m: Mesh) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	a[Mesh.ARRAY_COLOR] = null
	var r := ArrayMesh.new()
	r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return r

func _petit(_m: Mesh) -> ArrayMesh:
	# éclat à 20 faces plates : assez pour un gravier de quelques centimètres
	var g := RandomNumberGenerator.new()
	g.seed = 6
	var ico := _icosaedre()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var s := PackedVector3Array()
	for q: Vector3 in ico[0]: s.append(q * g.randf_range(0.30, 0.56))
	for i in range(0, ico[1].size(), 3):
		var a := s[ico[1][i]]; var b := s[ico[1][i + 1]]; var c := s[ico[1][i + 2]]
		var d := (b - a).cross(c - a).normalized()
		if d.dot(a) < 0.0: d = -d
		v.append_array([a, b, c])
		n.append_array([d, d, d])
	return _maille(v, n)

func _maille(v: PackedVector3Array, n: PackedVector3Array, uv := PackedVector2Array(), ind := PackedInt32Array(), c := PackedColorArray(), c0 := PackedFloat32Array()) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	if not n.is_empty(): a[Mesh.ARRAY_NORMAL] = n
	if not uv.is_empty(): a[Mesh.ARRAY_TEX_UV] = uv
	if not ind.is_empty(): a[Mesh.ARRAY_INDEX] = ind
	if not c.is_empty(): a[Mesh.ARRAY_COLOR] = c
	var fl := 0
	if not c0.is_empty():
		a[Mesh.ARRAY_CUSTOM0] = c0
		fl = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fl)
	return m

func _bande(n: int) -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ind := PackedInt32Array()
	for i in n + 1:
		for c in 2:
			v.append(Vector3(float(i) / n - 0.5, c - 0.5, 0))
			uv.append(Vector2(float(i) / n, c))
		if i < n: ind.append_array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 2, i * 2 + 1, i * 2 + 3])
	return _maille(v, PackedVector3Array(), uv, ind)

func _tore() -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ind := PackedInt32Array()
	for i in 97:
		var a := i * TAU / 96.0
		for k in 9:
			v.append(Vector3(cos(a), k / 8.0, sin(a)))
			uv.append(Vector2(i / 96.0, k / 8.0))
			if i < 96 and k < 8:
				var o := i * 9 + k
				ind.append_array([o, o + 1, o + 9, o + 9, o + 1, o + 10])
	return _maille(v, v, uv, ind)

func _filets() -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ind := PackedInt32Array()
	for i in 128:
		for c in 2:
			v.append(Vector3(i, c, 0))
			uv.append(Vector2(i, c))
		if i % 32 < 31: ind.append_array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 2, i * 2 + 1, i * 2 + 3])
	return _maille(v, PackedVector3Array(), uv, ind)

func _feuille() -> ArrayMesh:
	var v := PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(-0.2, 0.05, -0.32), Vector3(0.25, 0.03, -0.26), Vector3(0.5, 0.10, 0), Vector3(0.25, 0.03, 0.26), Vector3(-0.2, 0.05, 0.32), Vector3(0, -0.02, 0)])
	var n := PackedVector3Array()
	for i in 7: n.append(Vector3.UP)
	var ind := PackedInt32Array()
	for i in 6: ind.append_array([6, i, (i + 1) % 6])
	return _maille(v, n, PackedVector2Array(), ind)

func _tronc() -> ArrayMesh:
	# nappe de condensation : s'évase derrière les épaules puis s'arrête net sur le choc ; avant vers -Z
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var ind := PackedInt32Array()
	for i in 65:
		var a := i * TAU / 64.0
		for j in 11:
			var t := j / 10.0
			var r := 0.30 + 2.1 * pow(t, 0.62)
			v.append(Vector3(cos(a) * r, sin(a) * r, t * 1.7 - 0.5))
			n.append(Vector3(cos(a), sin(a), -1.3 * pow(maxf(t, 0.05), -0.38)).normalized())
			uv.append(Vector2(i / 64.0, t))
			if i < 64 and j < 10:
				var o := i * 11 + j
				ind.append_array([o, o + 1, o + 11, o + 11, o + 1, o + 12])
	return _maille(v, n, uv, ind)

func _icosaedre() -> Array:
	var f: float = (1.0 + sqrt(5.0)) / 2.0
	var s := PackedVector3Array([Vector3(-1, f, 0), Vector3(1, f, 0), Vector3(-1, -f, 0), Vector3(1, -f, 0), Vector3(0, -1, f), Vector3(0, 1, f), Vector3(0, -1, -f), Vector3(0, 1, -f), Vector3(f, 0, -1), Vector3(f, 0, 1), Vector3(-f, 0, -1), Vector3(-f, 0, 1)])
	for i in 12: s[i] = s[i].normalized()
	return [s, PackedInt32Array([0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1])]

## Polyèdre de Goldberg : chaque sommet de l'icosaèdre subdivisé devient le centre d'un vrai hexagone.
func _sphere_hexagonale(f: int) -> ArrayMesh:
	var ico := _icosaedre()
	var v := PackedVector3Array(); var c := PackedColorArray(); var c0 := PackedFloat32Array()
	var nums := {}
	var num := func(p: Vector3) -> float:
		var k := Vector3i((p * 500.0).round())
		if not nums.has(k): nums[k] = float(nums.size())
		return nums[k]
	var tri := func(a: Vector3, b: Vector3, d: Vector3) -> void:
		var na: float = num.call(a); var nb: float = num.call(b); var nd: float = num.call(d)
		v.append_array([a, b, d])
		c.append_array([Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1)])
		for i in 3: c0.append_array([na, nb, nd])
	for i in range(0, 60, 3):
		var A: Vector3 = ico[0][ico[1][i]]; var B: Vector3 = ico[0][ico[1][i + 1]]; var C: Vector3 = ico[0][ico[1][i + 2]]
		var P := func(x: int, y: int) -> Vector3: return (A + (B - A) * (float(x) / f) + (C - A) * (float(y) / f)).normalized()
		for x in f:
			for y in f - x:
				tri.call(P.call(x, y), P.call(x + 1, y), P.call(x, y + 1))
				if x + y < f - 1: tri.call(P.call(x + 1, y), P.call(x + 1, y + 1), P.call(x, y + 1))
	return _maille(v, v, PackedVector2Array(), PackedInt32Array(), c, c0)
