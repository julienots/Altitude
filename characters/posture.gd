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

# --- inertie du corps (repère de l'avatar : x tangage, y lacet, z roulis, en radians)
var ressort_but := Vector3.ZERO         # courbure voulue du buste
var jambes_but := Vector3.ZERO          # traîne des cuisses en vol
var charge := 0.0                       # flexion avant une impulsion
var tangage_vu := 0.0
var _r := Vector3.ZERO; var _rv := Vector3.ZERO; var _rt := Vector3.ZERO; var _j := Vector3.ZERO; var _jv := Vector3.ZERO
var _b := 0.0; var _bv := 0.0; var _charge := 0.0

# --- arme longue tenue à deux mains (repère du modèle : canon vers -Z, origine à la poignée)
const ARME_POIGNEE := Vector3(0.0, -0.062, 0.004); const ARME_FUT := Vector3(0.0, 0.004, -0.335); const ARME_CROSSE := Vector3(0.0, 0.0, 0.275)
var arme := false                       # l'avatar porte une arme longue
var arme_libre := false                 # coup reçu, corps à corps : la main gauche lâche, la droite garde l'arme
var arme_visee := 0.0                   # 0 arme basse prête, 1 épaulée
var arme_recul := 0.0
var _arme_w := 0.0; var _arme_v := 0.0; var _arme_t := 0.0
var bras: Array[PackedInt32Array] = []  # [épaule, coude, poignet] gauche puis droit
var doigts: Array[PackedInt32Array] = []
var lb1 := 0.26; var lb2 := 0.26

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
		bras.append(PackedInt32Array([sk.find_bone(s + "UpperArm"), sk.find_bone(s + "LowerArm"), sk.find_bone(s + "Hand")]))
		var d := PackedInt32Array()
		for f: String in ["Index", "Middle", "Ring", "Little"]:
			for k: String in ["Proximal", "Intermediate", "Distal"]: d.append(sk.find_bone(s + f + k))
		doigts.append(d)
	lb1 = sk.get_bone_rest(bras[0][1]).origin.length(); lb2 = sk.get_bone_rest(bras[0][2]).origin.length()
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
	_souple(sk, dt)
	if pied_actif: _pieds(sk, dt)
	else: _bassin = 0.0; _tenu = [false, false]
	if arme: _arme(sk, dt)

func pousse(v: Vector3) -> void: _rv = (_rv + v).limit_length(7.0)
func pousse_bassin(v: float) -> void: _bv = clampf(_bv + v, -2.6, 2.6)

## Ressorts amortis du buste, des cuisses et du bassin. La tête compense à moitié : le regard reste posé.
func _souple(sk: Skeleton3D, dt: float) -> void:
	var reste := minf(dt, 0.1)
	while reste > 0.0:
		var h := minf(reste, 0.0167); reste -= h
		_rv += ((ressort_but - _r) * 150.0 - _rv * 13.5) * h; _r = (_r + _rv * h).limit_length(0.6)
		_jv += ((jambes_but - _j) * 60.0 - _jv * 9.0) * h; _j = (_j + _jv * h).limit_length(0.5)
		_bv += (-_b * 120.0 - _bv * 15.0) * h; _b = clampf(_b + _bv * h, -0.24, 0.04)
	_rt = _rt.lerp(_r, 1.0 - exp(-dt * 9.0))
	_charge = lerpf(_charge, charge, 1.0 - exp(-dt * (26.0 if charge > _charge else 14.0)))
	# Le squelette regarde vers +Z, l'avatar vers -Z.
	if _r.length_squared() > 4e-6:
		var q := Quaternion.from_euler(Vector3(-_r.x, _r.y, -_r.z) / 3.0)
		for o in colonne: sk.set_bone_pose_rotation(o, _monde(sk, o, q))
		var t := Quaternion.from_euler(Vector3(_rt.x, -_rt.y, _rt.z) * 0.3)
		sk.set_bone_pose_rotation(cou, _monde(sk, cou, t)); sk.set_bone_pose_rotation(tete, _monde(sk, tete, t))
	if _j.length_squared() > 4e-6:
		var q := Quaternion.from_euler(Vector3(-_j.x, _j.y, -_j.z))
		for k in 2: sk.set_bone_pose_rotation(jambes[k][0], _monde(sk, jambes[k][0], q))
	if _charge > 0.01:
		# Bras en arrière, buste en avant : le ressort avant le saut.
		var c := Quaternion(Vector3.RIGHT, 0.62 * _charge / 3.0)
		for o in colonne: sk.set_bone_pose_rotation(o, _monde(sk, o, c))
		for k in 2: sk.set_bone_pose_rotation(bras[k][0], _monde(sk, bras[k][0], Quaternion(Vector3.RIGHT, 0.85 * _charge)))

## Poignet et orientation de la main dans le repère de l'arme. Os de la main : +Y vers les doigts, +Z vers la paume.
static func _prise(point: Vector3, f: Vector3, paume: Vector3, recul: float, creux: float) -> Transform3D:
	f = f.normalized(); paume = (paume - f * paume.dot(f)).normalized()
	return Transform3D(Basis(f.cross(paume), f, paume), point - f * recul - paume * creux)
static func prise_droite() -> Transform3D: return _prise(ARME_POIGNEE, Vector3(0, -0.30, -0.95), Vector3(-1, 0, 0), 0.085, 0.034)
static func prise_gauche() -> Transform3D: return _prise(ARME_FUT, Vector3(0.22, 0.30, -0.93), Vector3(0.62, 0.78, 0.0), 0.085, 0.030)

func _arme(sk: Skeleton3D, dt: float) -> void:
	_arme_w = move_toward(_arme_w, 0.0 if arme_libre else 1.0, dt * (9.0 if arme_libre else 4.5))
	_arme_v = lerpf(_arme_v, arme_visee, 1.0 - exp(-dt * 13.0)); arme_recul *= exp(-dt * 15.0); _arme_t += dt
	if _arme_w < 0.002: return
	var w := smoothstep(0.0, 1.0, _arme_w); var v := _arme_v
	# L'épaule gauche s'avance, le regard reste sur la cible et la joue vient à la crosse.
	var tour := -0.42 * w * lerpf(0.55, 1.0, v)
	for b in colonne: sk.set_bone_pose_rotation(b, _monde(sk, b, Quaternion(Vector3.UP, tour / 3.0)))
	sk.set_bone_pose_rotation(cou, _monde(sk, cou, Quaternion(Vector3.UP, -tour * 0.8) * Quaternion(Vector3.RIGHT, 0.10 * v * w)))
	sk.set_bone_pose_rotation(tete, _monde(sk, tete, Quaternion(Vector3.BACK, 0.16 * v * w)))
	var ep := sk.get_bone_global_pose(bras[1][0]).origin
	var souffle := sin(_arme_t * 1.7) * 0.010 + sin(_arme_t * 0.63 + 1.0) * 0.008
	var q_vise := Quaternion(Vector3.UP, vise_lacet + souffle * 0.4) * Quaternion(Vector3.RIGHT, vise_tangage + souffle * 0.5 - arme_recul * 0.055)
	var q_bas := Quaternion(Vector3.UP, torsion * 0.5 + 0.62) * Quaternion(Vector3.RIGHT, 0.62 + souffle)
	var q := q_bas.slerp(q_vise, v)
	var b := Basis(q) * Basis(Vector3.UP, PI)          # le modèle vise vers -Z, le squelette regarde vers +Z
	var epaule := ep + (Vector3(0.055, -0.075, 0.075)).lerp(Vector3(0.045, 0.035, 0.055), v) - q * Vector3.BACK * arme_recul * 0.035
	var x := Transform3D(b, epaule - b * ARME_CROSSE)
	# Bras trop court quand le buste se tord : l'arme revient vers le corps, les deux mains restent dessus.
	var eg := sk.get_bone_global_pose(bras[0][0]).origin; var portee := (lb1 + lb2) * 0.985
	for i in 2:
		var dg := (x * prise_gauche()).origin - eg
		if dg.length() > portee: x.origin -= dg.normalized() * (dg.length() - portee)
		var dd := (x * prise_droite()).origin - ep
		if dd.length() > portee: x.origin -= dd.normalized() * (dd.length() - portee)
	_bras(sk, bras[1], x * prise_droite(), Vector3(-0.75, -1.0, -0.15), w)
	_bras(sk, bras[0], x * prise_gauche(), Vector3(0.45, -1.0, 0.05), w)
	for k in 2:
		for j in doigts[k].size():
			var o := doigts[k][j]
			if o < 0: continue
			var a := 0.62 if k == 0 else (0.38 if j < 3 else 1.05)
			sk.set_bone_pose_rotation(o, sk.get_bone_pose_rotation(o).slerp(sk.get_bone_rest(o).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, a), w))

# Rotation exprimée dans le repère du squelette, rendue dans celui de l'os.
func _monde(sk: Skeleton3D, o: int, q: Quaternion) -> Quaternion:
	var g := sk.get_bone_global_pose(sk.get_bone_parent(o)).basis.get_rotation_quaternion()
	return g.inverse() * q * g * sk.get_bone_pose_rotation(o)

func _bras(sk: Skeleton3D, j: PackedInt32Array, main: Transform3D, coude: Vector3, w: float) -> void:
	var l0 := sk.get_bone_pose_rotation(j[0]); var l1_ := sk.get_bone_pose_rotation(j[1]); var l2_ := sk.get_bone_pose_rotation(j[2])
	var ga := sk.get_bone_global_pose(j[0]); var gb := sk.get_bone_global_pose(j[1]); var gc := sk.get_bone_global_pose(j[2])
	var d := main.origin - ga.origin; var dist := clampf(d.length(), 0.12, (lb1 + lb2) * 0.997); var u := d.normalized()
	var pole := (coude - u * coude.dot(u)).normalized()
	var x := (lb1 * lb1 + dist * dist - lb2 * lb2) / (2.0 * dist); var h := sqrt(maxf(lb1 * lb1 - x * x, 0.0))
	var nb := ga.origin + u * x + pole * h; var nc := ga.origin + u * dist
	var r1 := Quaternion((gb.origin - ga.origin).normalized(), (nb - ga.origin).normalized())
	var qa := r1 * ga.basis.get_rotation_quaternion()
	var par := sk.get_bone_global_pose(sk.get_bone_parent(j[0])).basis.get_rotation_quaternion()
	var qb := Quaternion((r1 * (gc.origin - gb.origin)).normalized(), (nc - nb).normalized()) * r1 * gb.basis.get_rotation_quaternion()
	var qc := main.basis.get_rotation_quaternion()
	# L'avant-bras prend la moitié de la torsion du poignet, sinon la manche se pince.
	var axe := (nc - nb).normalized(); var ecart := qc * qb.inverse()
	if ecart.w < 0.0: ecart = -ecart
	var t := 2.0 * atan2(Vector3(ecart.x, ecart.y, ecart.z).dot(axe), ecart.w)
	qb = Quaternion(axe, clampf(wrapf(t, -PI, PI), -1.6, 1.6) * 0.5) * qb
	sk.set_bone_pose_rotation(j[0], l0.slerp(par.inverse() * qa, w))
	sk.set_bone_pose_rotation(j[1], l1_.slerp(qa.inverse() * qb, w))
	sk.set_bone_pose_rotation(j[2], l2_.slerp(qb.inverse() * qc, w))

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

func tasse_bassin() -> float: return maxf(_b - 0.34 * _charge, -0.40)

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
		var h := sk.get_bone_global_pose(jambes[k][0]).origin; h.y += _bassin + tasse_bassin()
		var plan := Vector2(cible[k].x - h.x, cible[k].z - h.z).length()
		creux = maxf(creux, h.y - cible[k].y - sqrt(maxf(portee * portee - plan * plan, 0.01)))
	_creux = maxf(minf(creux, 0.12), _creux * exp(-dt * 14.0))
	var racine := sk.get_bone_pose_position(hanches)
	sk.set_bone_pose_position(hanches, racine + Vector3(0, _bassin - _creux + tasse_bassin(), 0))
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
