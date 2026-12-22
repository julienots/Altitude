extends SkeletonModifier3D
## Couche vivante posée sur l'animation : inertialisation des transitions, orientation des hanches vers la course,
## visée, verrouillage et adaptation des pieds au sol. Un seul script par avatar, éteint au loin.

const TAU_MIN := 0.03
var os_mix: PackedInt32Array            # os inertialisés
var hanches := -1; var colonne: PackedInt32Array; var cou := -1; var tete := -1
var jambes: Array[PackedInt32Array] = [] # [cuisse, tibia, pied, orteils] gauche puis droite
var l1 := 0.45; var l2 := 0.45; var balle := Vector3(0, 0.13, 0); var talon := Vector3.ZERO; var plante := Vector3.ZERO; var cheville := 0.08
const CHEVILLE_REF := 0.0763            # hauteur de cheville du personnage de référence (Noé), à qui les mouvements sont calés
var semelle := 0.0                      # correction : chaque morphologie a sa hauteur de pied

# --- entrées écrites par Avatar
var torsion := 0.0                      # lacet des hanches par rapport au regard (rad)
var vise_lacet := 0.0; var vise_tangage := 0.0; var vise_torse := 0.0; var vise_tete := 0.0
var regard_lacet := 0.0; var regard_tangage := 0.0
var pied_actif := false                 # adaptation au sol en marche
var sol_g := 0.0; var sol_d := 0.0      # hauteur du sol sous chaque pied, repère du squelette
var pente_g := Vector3.UP; var pente_d := Vector3.UP
var appui := [false, false]             # pied porteur d'après la phase
var fige := true
var bras_ecart := 0.0

# --- inertie
var _declenche := false; var _reste := 0.0; var _demi := 0.06
var _q0: Array[Quaternion] = []; var _q1: Array[Quaternion] = []
var _dec: PackedVector3Array; var _vit: PackedVector3Array
var _p0 := Vector3.ZERO; var _p1 := Vector3.ZERO; var _dp := Vector3.ZERO; var _vp := Vector3.ZERO
var _dt0 := 0.0166; var _vu := false
var saut_repere := Transform3D.IDENTITY # correction de repère au réveil d'un ragdoll
var _verrou := [Vector3.ZERO, Vector3.ZERO]; var _tenu := [false, false]; var _talon := [false, false]; var _ecart := [Vector3.ZERO, Vector3.ZERO]
var _bassin := 0.0; var _creux := 0.0
var glisse_max := 0.0

func prepare(sk: Skeleton3D) -> void:
	hanches = sk.find_bone(&"Hips"); cou = sk.find_bone(&"Neck"); tete = sk.find_bone(&"Head")
	colonne = PackedInt32Array([sk.find_bone(&"Spine"), sk.find_bone(&"Chest"), sk.find_bone(&"UpperChest")])
	for s: String in ["Left", "Right"]:
		jambes.append(PackedInt32Array([sk.find_bone(s + "UpperLeg"), sk.find_bone(s + "LowerLeg"), sk.find_bone(s + "Foot"), sk.find_bone(s + "Toes")]))
	for i in sk.get_bone_count():
		if not sk.get_bone_name(i).begins_with("Cape"): os_mix.append(i)
	l1 = sk.get_bone_rest(jambes[0][1]).origin.length(); l2 = sk.get_bone_rest(jambes[0][2]).origin.length()
	balle = sk.get_bone_rest(jambes[0][3]).origin
	# Points porteurs dans le repère du pied : talon et plante, au ras du sol.
	var rp := sk.get_bone_global_rest(jambes[0][2]); var ro := sk.get_bone_global_rest(jambes[0][3]).origin; var av := Vector3(ro.x - rp.origin.x, 0, ro.z - rp.origin.z).normalized()
	talon = rp.affine_inverse() * (Vector3(rp.origin.x, 0, rp.origin.z) - av * 0.055); plante = rp.affine_inverse() * Vector3(ro.x, 0, ro.z)
	cheville = float(sk.get_meta(&"cheville", 0.08)); semelle = clampf(cheville - CHEVILLE_REF * sk.motion_scale, -0.03, 0.04)
	_q0.resize(os_mix.size()); _q1.resize(os_mix.size()); _dec.resize(os_mix.size()); _vit.resize(os_mix.size())

## Demande une transition : la pose affichée rejoint la nouvelle cible avec sa vitesse, sans fondu mou.
func transition(duree: float) -> void:
	if not _vu: return
	_declenche = true
	_demi = maxf(duree * 0.42, TAU_MIN)

## Repart de la pose du pantin : rotations locales et bassin exprimé dans le repère actuel du squelette.
func reprend(sk: Skeleton3D, locales: Array[Quaternion], bassin: Transform3D) -> void:
	for j in os_mix.size(): _q0[j] = locales[os_mix[j]]; _q1[j] = _q0[j]
	_p0 = bassin.origin; _p1 = _p0; _vu = true

func oublie() -> void:
	_vu = false; _reste = 0.0; _declenche = false; _tenu = [false, false]; _ecart = [Vector3.ZERO, Vector3.ZERO]

static func _log(q: Quaternion) -> Vector3:
	if q.w < 0.0: q = -q
	var v := Vector3(q.x, q.y, q.z); var s := v.length()
	return v * 2.0 if s < 1e-5 else v * (2.0 * atan2(s, q.w) / s)
static func _exp(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion(v.x * 0.5, v.y * 0.5, v.z * 0.5, 1.0).normalized() if a < 1e-4 else Quaternion(v / a, a)

func _process_modification_with_delta(dt: float) -> void:
	var sk := get_skeleton()
	if sk == null or hanches < 0: return
	dt = maxf(dt, 0.0005)
	_inertie(sk, dt)
	_corps(sk)
	if pied_actif: _pieds(sk, dt)
	else: _bassin = 0.0; _tenu = [false, false]

func _inertie(sk: Skeleton3D, dt: float) -> void:
	var n := os_mix.size()
	if _declenche:
		_declenche = false
		_reste = _demi * 9.0
		var k := 1.0 / maxf(_dt0, 0.004)
		for j in n:
			var c := sk.get_bone_pose_rotation(os_mix[j])
			_dec[j] = _log(_q0[j] * c.inverse())
			_vit[j] = (_log(_q0[j] * _q1[j].inverse()) * k).limit_length(14.0)
		var p := sk.get_bone_pose_position(hanches)
		_dp = _p0 - p; _vp = ((_p0 - _p1) * k).limit_length(6.0)
	if _reste > 0.0:
		_reste -= dt
		var y := 1.3863 / _demi; var e := exp(-y * dt)
		for j in n:
			var x := _dec[j]
			var j1 := _vit[j] + x * y
			x = (x + j1 * dt) * e
			_vit[j] = (_vit[j] - j1 * (y * dt)) * e
			_dec[j] = x
			if x.length_squared() > 1e-7: sk.set_bone_pose_rotation(os_mix[j], _exp(x) * sk.get_bone_pose_rotation(os_mix[j]))
		var j2 := _vp + _dp * y
		_dp = (_dp + j2 * dt) * e; _vp = (_vp - j2 * (y * dt)) * e
		sk.set_bone_pose_position(hanches, sk.get_bone_pose_position(hanches) + _dp)
	for j in n:
		_q1[j] = _q0[j]; _q0[j] = sk.get_bone_pose_rotation(os_mix[j])
	_p1 = _p0; _p0 = sk.get_bone_pose_position(hanches)
	_dt0 = dt; _vu = true

func _corps(sk: Skeleton3D) -> void:
	if absf(torsion) > 0.005:
		sk.set_bone_pose_rotation(hanches, Quaternion(Vector3.UP, torsion) * sk.get_bone_pose_rotation(hanches))
		var q := Quaternion(Vector3.UP, -torsion * 0.31)
		for b in colonne: sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * q)
	var tl := vise_lacet * vise_torse; var tt := vise_tangage * vise_torse
	if absf(tl) + absf(tt) > 0.003:
		# Exprimé dans le repère du squelette : la visée reste juste même si le bassin est incliné.
		var g := sk.get_bone_global_pose(hanches).basis.get_rotation_quaternion()
		var gi := g.inverse(); var pas := Quaternion(Vector3.UP, tl / 3.0) * Quaternion(Vector3.RIGHT, tt / 3.0)
		var loc := gi * pas * g
		for b in colonne: sk.set_bone_pose_rotation(b, loc * sk.get_bone_pose_rotation(b))
	var hl := vise_lacet * vise_tete + regard_lacet; var ht := vise_tangage * vise_tete + regard_tangage
	if absf(hl) + absf(ht) > 0.003:
		var g2 := sk.get_bone_global_pose(colonne[2]).basis.get_rotation_quaternion()
		var d := g2.inverse() * Quaternion(Vector3.UP, clampf(hl, -1.2, 1.2) * 0.5) * Quaternion(Vector3.RIGHT, clampf(ht, -0.8, 0.7) * 0.5) * g2
		sk.set_bone_pose_rotation(cou, d * sk.get_bone_pose_rotation(cou)); sk.set_bone_pose_rotation(tete, d * sk.get_bone_pose_rotation(tete))

func _pieds(sk: Skeleton3D, dt: float) -> void:
	var vers_monde := sk.global_transform
	var vers_local := vers_monde.affine_inverse()
	var g: Array[Transform3D] = [sk.get_bone_global_pose(jambes[0][2]), sk.get_bone_global_pose(jambes[1][2])]
	var sols := [sol_g + semelle, sol_d + semelle]
	var cible: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var bas := minf(sols[0], sols[1])
	for k in 2:
		var bt := g[k] * talon; var bp := g[k] * plante
		var sur_talon := bt.y < bp.y - 0.012
		var b := bt if sur_talon else bp
		if sur_talon != _talon[k]: _talon[k] = sur_talon; _tenu[k] = false   # le pied déroule : nouveau pivot, sans saut
		var p := g[k].origin
		if fige and appui[k]:
			if not _tenu[k]:
				_tenu[k] = true
				_verrou[k] = vers_monde * (b + _ecart[k])
			var w: Vector3 = vers_local * _verrou[k]
			var e := Vector3(w.x - b.x, 0.0, w.z - b.z)
			if e.length() > 0.28: _tenu[k] = false; e = _ecart[k]
			_ecart[k] = e
		else:
			_tenu[k] = false
			_ecart[k] = _ecart[k] * exp(-dt * 16.0)
		p += _ecart[k]
		p.y += sols[k]
		cible[k] = p
	_bassin = lerpf(_bassin, bas, 1.0 - exp(-dt * 12.0))
	# Le bassin descend juste assez pour qu'une jambe porteuse atteigne son appui.
	var portee := (l1 + l2) * 0.994; var creux := 0.0
	for k in 2:
		if not _tenu[k]: continue
		var h := sk.get_bone_global_pose(jambes[k][0]).origin; h.y += _bassin
		var plan := Vector2(cible[k].x - h.x, cible[k].z - h.z).length()
		creux = maxf(creux, h.y - cible[k].y - sqrt(maxf(portee * portee - plan * plan, 0.01)))
	_creux = maxf(minf(creux, 0.12), _creux * exp(-dt * 14.0))
	var racine := sk.get_bone_pose_position(hanches)
	sk.set_bone_pose_position(hanches, racine + Vector3(0, _bassin - _creux, 0))
	for k in 2:
		_jambe(sk, jambes[k], cible[k], g[k].basis, pente_g if k == 0 else pente_d, clampf(1.0 - (g[k].origin.y - cheville) * 6.0, 0.0, 1.0))

func _jambe(sk: Skeleton3D, j: PackedInt32Array, but: Vector3, pied: Basis, pente: Vector3, plat: float) -> void:
	var ga := sk.get_bone_global_pose(j[0]); var gb := sk.get_bone_global_pose(j[1]); var gc := sk.get_bone_global_pose(j[2])
	var a := ga.origin; var b := gb.origin; var c := gc.origin
	if but.distance_squared_to(c) > 1e-7:
		var d := but - a; var dist := clampf(d.length(), 0.2, (l1 + l2) * 0.998); var u := d.normalized()
		var pole := b - a; pole -= u * pole.dot(u)
		var axe_av := (b - a) - (c - a).normalized() * (b - a).dot((c - a).normalized())
		if axe_av.length() < 0.01: axe_av = sk.get_bone_global_pose(hanches).basis.z
		axe_av = (axe_av - u * axe_av.dot(u)).normalized()
		var x := (l1 * l1 + dist * dist - l2 * l2) / (2.0 * dist)
		var h := sqrt(maxf(l1 * l1 - x * x, 0.0))
		var nb := a + u * x + axe_av * h
		var nc := a + u * dist
		var r1 := Quaternion((b - a).normalized(), (nb - a).normalized())
		var qa := r1 * ga.basis.get_rotation_quaternion()
		var par := sk.get_bone_global_pose(sk.get_bone_parent(j[0])).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(j[0], par.inverse() * qa)
		var dir := (r1 * (c - b)).normalized()
		var qb := Quaternion(dir, (nc - nb).normalized()) * r1 * gb.basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(j[1], qa.inverse() * qb)
		var qc := pied.get_rotation_quaternion()
		if pente.y < 0.998: qc = Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, pente), plat) * qc
		sk.set_bone_pose_rotation(j[2], qb.inverse() * qc)
