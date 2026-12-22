class_name Avatar extends Node3D
## Personnage animé : un squelette canonique, une bibliothèque de mouvements commune, une couche vivante (posture.gd).
## Contrat : docs/CONTRATS.md. Détails : docs/characters.md.

signal action_event(action: StringName, event: StringName)
signal footstep(foot: StringName, position: Vector3, speed: float)
enum Mode {GROUND, AIR, FLY, RAGDOLL}

const BIBLI: AnimationLibrary = preload("res://characters/mouvements.res")
const Posture := preload("res://characters/posture.gd")
const LOOKS: Array[StringName] = [&"noctis", &"braise", &"givre", &"aiguilleur", &"voyou_1", &"voyou_2", &"voyou_3", &"voyou_4", &"civil_h_1", &"civil_h_2", &"civil_h_3", &"civil_h_4", &"civil_h_5", &"civil_h_6", &"civil_f_1", &"civil_f_2", &"civil_f_3", &"civil_f_4", &"civil_f_5", &"civil_f_6"]
const ANCRES := {&"hand_l": &"LeftHand", &"hand_r": &"RightHand", &"head": &"Head", &"chest": &"UpperChest", &"hips": &"Hips", &"foot_l": &"LeftFoot", &"foot_r": &"RightFoot"}
const DECALAGE_ANCRE := {&"hand_l": Vector3(0, 0.09, 0), &"hand_r": Vector3(0, 0.09, 0), &"head": Vector3(0, 0.1, 0.02), &"chest": Vector3(0, 0.12, 0.06)}
const ALLURES: Array[StringName] = [&"marche", &"marche_vive", &"trot", &"course", &"sprint", &"sprint_heros"]
const MOBILES: Array[StringName] = [&"land_light", &"jump_start"]   # écourtées dès que le personnage court
const TIENT: Array[StringName] = [&"knockdown", &"death"]            # la dernière pose est gardée
static var _scenes := {}

var look: StringName
var move_velocity := Vector3.ZERO
var mode: int = Mode.GROUND
var boost := 0.0
var bank := 0.0
var aim_target := Vector3.ZERO
var aim_weight := 0.0
var suit_progress := 0.0: set = _set_suit
var suit_meshes: Array[MeshInstance3D] = []
var civil_meshes: Array[MeshInstance3D] = []
var skeleton: Skeleton3D
var lod := 0

var _pivot := Node3D.new()
var _arbre := AnimationTree.new()
var _lecteur := AnimationPlayer.new()
var _post: Posture
var _n_action: AnimationNodeAnimation
var _n_masque: AnimationNodeBlend2
var _n_repos: AnimationNodeAnimation
var _n_air: AnimationNodeAnimation
var _n_vol: AnimationNodeAnimation
var _os := {}
var _hanches := 0.95
var _action: StringName = &""
var _act_t := 0.0; var _act_d := 0.0; var _act_v := 1.0; var _act_boucle := false; var _act_fini := false
var _act_evts: Array = []
var _haut := false
var _phase := 0.0; var _allure := 0.0; var _cadence := 1.0
var _mode_vu := Mode.GROUND
var _vitesse := Vector3.ZERO; var _acc := Vector3.ZERO; var _penche := Vector3.ZERO
var _lacet := 0.0; var _lacet_v := 0.0
var _vol_t := 0.0; var _vol_mel := 0.0
var _incl := Quaternion.IDENTITY; var _roulis := 0.0
var _cumul := 0.0; var _pas_t := 0.0
var _regard := Vector2.ZERO; var _regard_but := Vector2.ZERO; var _regard_t := 0.0
var _sol := [0.0, 0.0]; var _pente := [Vector3.UP, Vector3.UP]
var _recul := false
var _rng := RandomNumberGenerator.new()

static func create(l: StringName) -> Avatar:
	var a := Avatar.new()
	a.look = l
	a._batir()
	return a

static func _scene(l: StringName) -> PackedScene:
	if not _scenes.has(l):
		var p := "res://characters/looks/%s.scn" % l
		if not ResourceLoader.exists(p):
			push_warning("Avatar : look inconnu %s" % l)
			p = "res://characters/looks/civil_h_1.scn"
		_scenes[l] = load(p)
	return _scenes[l]

func _batir() -> void:
	_rng.seed = hash(look) + get_instance_id()
	skeleton = _scene(look).instantiate()
	_hanches = float(skeleton.get_meta(&"hanches", 0.95))
	add_child(_pivot)
	_pivot.add_child(skeleton)
	skeleton.rotation.y = PI
	for i in skeleton.get_bone_count(): _os[StringName(skeleton.get_bone_name(i))] = i
	for m in skeleton.get_children():
		if m is MeshInstance3D:
			if String(m.name).begins_with("Civil_"): civil_meshes.append(m)
			elif look == &"noctis": suit_meshes.append(m)
	_lecteur.add_animation_library(&"", BIBLI)
	_pivot.add_child(_lecteur)
	_lecteur.root_node = NodePath("..")
	_arbre.tree_root = _graphe()
	_pivot.add_child(_arbre)
	_arbre.anim_player = NodePath("../" + String(_lecteur.name))
	_arbre.root_node = NodePath("..")
	_arbre.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_arbre.active = true
	_post = Posture.new()
	skeleton.add_child(_post)
	_post.prepare(skeleton)
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	_set_suit(suit_progress)
	set_lod(0)

func _graphe() -> AnimationNodeBlendTree:
	var g := AnimationNodeBlendTree.new()
	var al := AnimationNodeBlendSpace1D.new()
	al.min_space = 0.0; al.max_space = 14.0; al.sync = true
	for n in ALLURES: al.add_blend_point(_noeud(n), BIBLI.get_animation(n).get_meta(&"vitesse"), -1, n)
	g.add_node(&"allures", al)
	g.add_node(&"cadence", AnimationNodeTimeScale.new()); g.connect_node(&"cadence", 0, &"allures")
	_n_repos = _noeud(&"repos"); g.add_node(&"repos", _n_repos)
	g.add_node(&"sol", AnimationNodeBlend2.new()); g.connect_node(&"sol", 0, &"repos"); g.connect_node(&"sol", 1, &"cadence")
	g.add_node(&"recul_anim", _noeud(&"recul")); g.add_node(&"recul_cadence", AnimationNodeTimeScale.new()); g.connect_node(&"recul_cadence", 0, &"recul_anim")
	g.add_node(&"sens", AnimationNodeBlend2.new()); g.connect_node(&"sens", 0, &"sol"); g.connect_node(&"sens", 1, &"recul_cadence")
	_n_air = _noeud(&"chute"); g.add_node(&"air_anim", _n_air)
	g.add_node(&"air", AnimationNodeBlend2.new()); g.connect_node(&"air", 0, &"sens"); g.connect_node(&"air", 1, &"air_anim")
	var v := AnimationNodeBlendSpace1D.new(); v.min_space = 0.0; v.max_space = 2.0
	v.add_blend_point(_noeud(&"vol_repos"), 0.0, -1, &"repos"); v.add_blend_point(_noeud(&"vol_bas"), 1.0, -1, &"bas")
	_n_vol = _noeud(&"vol_deux"); v.add_blend_point(_n_vol, 2.0, -1, &"tendu")
	g.add_node(&"vol_anim", v)
	g.add_node(&"vol", AnimationNodeBlend2.new()); g.connect_node(&"vol", 0, &"air"); g.connect_node(&"vol", 1, &"vol_anim")
	_n_action = _noeud(&"repos"); g.add_node(&"action_anim", _n_action)
	g.add_node(&"action_saut", AnimationNodeTimeSeek.new()); g.connect_node(&"action_saut", 0, &"action_anim")
	g.add_node(&"action_vitesse", AnimationNodeTimeScale.new()); g.connect_node(&"action_vitesse", 0, &"action_saut")
	_n_masque = AnimationNodeBlend2.new(); g.add_node(&"action", _n_masque)
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		var bas := n == "Hips" or n.contains("Leg") or n.contains("Foot") or n.contains("Toes")
		if not bas: _n_masque.set_filter_path(NodePath("Squelette:" + n), true)
	g.connect_node(&"action", 0, &"vol"); g.connect_node(&"action", 1, &"action_vitesse")
	g.connect_node(&"output", 0, &"action")
	return g

func _noeud(n: StringName) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new(); a.animation = n; return a

# --- Contrat : actions ------------------------------------------------------------------------------------------------

func has_action(a: StringName) -> bool: return BIBLI.has_animation(a)
func current_action() -> StringName: return _action

func play(action: StringName, speed := 1.0, blend := 0.12) -> float:
	if not BIBLI.has_animation(action): return 0.0
	if mode == Mode.RAGDOLL: return 0.0
	var an := BIBLI.get_animation(action)
	if _action != &"" and not _act_fini: action_event.emit(_action, &"end")
	_action = action
	_act_d = an.length; _act_t = 0.0; _act_v = maxf(speed, 0.05); _act_fini = false
	_act_boucle = an.loop_mode != Animation.LOOP_NONE
	_act_evts.clear()
	for e: StringName in [&"hit", &"release"]:
		if an.has_meta(e): _act_evts.append([float(an.get_meta(e)), e])
	_act_evts.sort_custom(func(a, b): return a[0] < b[0])
	_haut = _haut_seul()
	_n_action.animation = action
	_n_masque.filter_enabled = _haut
	_arbre.set(&"parameters/action_saut/seek_request", 0.0)
	_arbre.set(&"parameters/action_vitesse/scale", _act_v)
	_arbre.set(&"parameters/action/blend_amount", 1.0)
	_post.transition(blend)
	return _act_d / _act_v

func stop_action(blend := 0.2) -> void:
	if _action == &"": return
	var a := _action
	_action = &""
	_arbre.set(&"parameters/action/blend_amount", 0.0)
	_post.transition(blend)
	if not _act_fini: action_event.emit(a, &"end")

func _haut_seul() -> bool:
	var an := BIBLI.get_animation(_action)
	if an.get_meta(&"haut", false): return true
	var s := String(_action)
	if mode == Mode.FLY: return not (s.begins_with("kick") or s in ["takeoff", "knockdown", "death", "ground_slam", "awaken", "dodge_l", "dodge_r", "dodge_b"])
	if mode == Mode.GROUND and Vector2(move_velocity.x, move_velocity.z).length() > 0.7: return s.begins_with("cast_") or s.begins_with("block") or s.begins_with("pistol") or s.begins_with("hit_") and s != "hit_heavy"
	return false

func _suit_action(dt: float) -> void:
	if _action == &"": return
	_act_t += dt * _act_v
	while _act_evts.size() and _act_t >= _act_evts[0][0]:
		var e: StringName = _act_evts.pop_front()[1]
		action_event.emit(_action, e)
		if _action == &"": return
	var h := _haut_seul()
	if h != _haut:
		_haut = h; _n_masque.filter_enabled = h; _post.transition(0.15)
	if _act_boucle or _act_fini: return
	var plat := Vector2(move_velocity.x, move_velocity.z).length()
	var fin := _act_d - 0.03
	if _action in MOBILES and mode == Mode.GROUND and plat > 1.5: fin = minf(fin, 0.16)
	if _act_t >= fin:
		var a := _action
		_act_fini = true
		if not a in TIENT:
			_action = &""
			_arbre.set(&"parameters/action/blend_amount", 0.0)
			_post.transition(0.18)
		action_event.emit(a, &"end")

# --- Contrat : ancres -------------------------------------------------------------------------------------------------

func anchor(n: StringName) -> Vector3: return anchor_transform(n).origin
func anchor_transform(n: StringName) -> Transform3D:
	var b: int = _os.get(ANCRES.get(n, &"Hips"), 0)
	var t := skeleton.global_transform * skeleton.get_bone_global_pose(b)
	return t.translated_local(DECALAGE_ANCRE.get(n, Vector3.ZERO)).orthonormalized()

func ragdoll(_impulse: Vector3, _at: Vector3) -> void: pass
func recover() -> void: pass

func set_lod(level: int) -> void:
	lod = clampi(level, 0, 2)
	for m in skeleton.get_children():
		if m is MeshInstance3D: m.visible = int(m.get_meta(&"lod", 0)) == lod and _montre(m)
	_post.active = lod < 2

func _montre(m: MeshInstance3D) -> bool:
	if m in suit_meshes: return suit_progress > 0.001
	if m in civil_meshes: return suit_progress < 0.999
	return true

func _set_suit(p: float) -> void:
	suit_progress = clampf(p, 0.0, 1.0)
	if skeleton == null: return
	for m in suit_meshes: m.visible = suit_progress > 0.001 and int(m.get_meta(&"lod", 0)) == lod
	for m in civil_meshes: m.visible = suit_progress < 0.999 and int(m.get_meta(&"lod", 0)) == lod

# --- Animation --------------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	_cumul += dt
	var periode: float = [0.0, 0.032, 0.066][lod]
	if _cumul < periode - 0.002: return
	var d := minf(_cumul, 0.1); _cumul = 0.0
	avance(d)

## Avance l'animation d'un pas (aussi utilisé par les tests et les planches).
func avance(dt: float) -> void:
	_cinematique(dt)
	_suit_action(dt)
	match mode:
		Mode.FLY: _vole(dt)
		Mode.AIR: _tombe(dt)
		_: _marche(dt)
	_vise(dt)
	_arbre.advance(dt)
	skeleton.advance(dt)

func _cinematique(dt: float) -> void:
	var v := move_velocity
	var a := (v - _vitesse) / maxf(dt, 0.001)
	_acc = _acc.lerp(a.limit_length(60.0), 1.0 - exp(-dt * 7.0))
	_vitesse = v
	var y := global_rotation.y if is_inside_tree() else rotation.y
	_lacet_v = lerpf(_lacet_v, wrapf(y - _lacet, -PI, PI) / maxf(dt, 0.001), 1.0 - exp(-dt * 10.0)); _lacet = y
	if mode != _mode_vu:
		var duree := 0.16
		if mode == Mode.FLY: duree = 0.3
		elif _mode_vu == Mode.FLY: duree = 0.2
		_arbre.set(&"parameters/air/blend_amount", 1.0 if mode == Mode.AIR else 0.0)
		_arbre.set(&"parameters/vol/blend_amount", 1.0 if mode == Mode.FLY else 0.0)
		_post.transition(duree)
		_mode_vu = mode as Mode

func _marche(dt: float) -> void:
	var plat := Vector3(_vitesse.x, 0, _vitesse.z)
	var v := plat.length()
	var local := global_basis.inverse() * plat
	var tourne := absf(_lacet_v) * 0.22 if v < 0.4 else 0.0      # pivoter sur place fait piétiner
	var vf := maxf(v, minf(tourne, 0.7))
	var angle := atan2(-local.x, -local.z) if v > 0.25 else 0.0  # 0 = devant
	var recule := absf(angle) > (1.75 if _recul else 2.0)
	if recule != _recul:
		_recul = recule; _post.transition(0.22)
		_arbre.set(&"parameters/sens/blend_amount", 1.0 if recule else 0.0)
	if recule: angle = wrapf(angle + PI, -PI, PI)
	_post.torsion = lerp_angle(_post.torsion, clampf(angle, -1.45, 1.45), 1.0 - exp(-dt * 10.0))
	var v0: float = 1.0
	var w := smoothstep(0.0, v0, vf)
	_allure = lerpf(_allure, w, 1.0 - exp(-dt * 14.0))
	var i := 0; var vit := _allures_v()
	while i < vit.size() - 2 and vf > vit[i + 1]: i += 1
	var u := clampf((vf - vit[i]) / (vit[i + 1] - vit[i]), 0.0, 1.0)
	var fa := _foulees(); var foulee := lerpf(fa[i], fa[i + 1], u)
	var ap := _appuis(); var a0: Array = ap[i]; var a1: Array = ap[i + 1]
	if recule: foulee = 1.2; a0 = _appui_recul(); a1 = a0; u = 0.0
	_cadence = vf / (foulee * maxf(lerpf(0.45, 1.0, _allure), 0.1)) if vf > 0.05 else _cadence * exp(-dt * 6.0)
	var avant := _phase
	_phase = fposmod(_phase + _cadence * dt, 1.0)
	_arbre.set(&"parameters/allures/blend_position", clampf(vf, vit[0], vit[-1]))
	_arbre.set(&"parameters/cadence/scale", _cadence); _arbre.set(&"parameters/recul_cadence/scale", _cadence)
	_arbre.set(&"parameters/sol/blend_amount", _allure)
	var plein := _action == &"" or _haut
	for k in 2:
		var on: float = lerpf(a0[k * 2], a1[k * 2], u); var off: float = lerpf(a0[k * 2 + 1], a1[k * 2 + 1], u)
		_post.appui[k] = plein and fposmod(_phase - on, 1.0) < off - on and _allure > 0.05
		if plein and _allure > 0.35 and v > 0.4 and _franchit(avant, _phase, fposmod(on + 0.03, 1.0)):
			footstep.emit(&"foot_l" if k == 0 else &"foot_r", anchor(&"foot_l" if k == 0 else &"foot_r"), v)
	_post.pied_actif = lod == 0 and plein
	_post.fige = v < 9.0
	if _post.pied_actif: _sonde(dt)
	# Inclinaison : on se penche dans l'accélération et vers l'intérieur du virage.
	var al := global_basis.inverse() * _acc
	var but := Vector3(clampf(al.z * 0.014, -0.16, 0.2), 0, clampf(-al.x * 0.02, -0.3, 0.3)) if v > 0.6 else Vector3.ZERO
	_penche = _penche.lerp(but, 1.0 - exp(-dt * 6.0))
	_roulis = 0.0; _vol_mel = 0.0
	_incl = _incl.slerp(Quaternion.from_euler(_penche), 1.0 - exp(-dt * 14.0))
	_pose_pivot(0.0)
	if _allure < 0.05: _varie_repos(dt)
	else: _pas_t = 0.0

func _franchit(a: float, b: float, s: float) -> bool:
	return (s > a and s <= b) if b >= a else (s > a or s <= b)

static var _cv: PackedFloat32Array; static var _cf: PackedFloat32Array; static var _ca: Array = []; static var _cr: Array = []
static func _charge_allures() -> void:
	for n in ALLURES:
		var a := BIBLI.get_animation(n)
		_cv.append(a.get_meta(&"vitesse")); _cf.append(a.get_meta(&"foulee")); var p: Dictionary = a.get_meta(&"appuis")
		_ca.append([p.Left[0], p.Left[1], p.Right[0], p.Right[1]])
	var r: Dictionary = BIBLI.get_animation(&"recul").get_meta(&"appuis"); _cr = [r.Left[0], r.Left[1], r.Right[0], r.Right[1]]
static func _allures_v() -> PackedFloat32Array:
	if _cv.is_empty(): _charge_allures()
	return _cv
static func _foulees() -> PackedFloat32Array: return _cf
static func _appuis() -> Array: return _ca
static func _appui_recul() -> Array: return _cr

func _varie_repos(dt: float) -> void:
	_pas_t += dt
	if _pas_t > 9.0 and _action == &"":
		_pas_t = _rng.randf_range(-4.0, 3.0)
		var choix: Array[StringName] = [&"repos", &"repos_2", &"repos_heros"]
		_n_repos.animation = choix[_rng.randi() % choix.size()]
		_post.transition(0.55)

func _sonde(dt: float) -> void:
	if not is_inside_tree(): return
	var e := get_world_3d().direct_space_state
	var k := Engine.get_process_frames() % 2 if lod == 0 else 0
	for i in 2:
		if i != k and _vitesse.length() < 6.0 and Engine.get_process_frames() > 3: continue
		var p := skeleton.global_transform * (skeleton.get_bone_global_pose(_post.jambes[i][2]) * (_post.balle * 0.5))
		var y0 := global_position.y
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y0 + 0.55, p.z), Vector3(p.x, y0 - 0.6, p.z), 1)
		var r := e.intersect_ray(q)
		var h := 0.0; var n := Vector3.UP
		if r and r.normal.y > 0.55:
			h = clampf(r.position.y - y0, -0.42, 0.42); n = r.normal
		_sol[i] = h; _pente[i] = skeleton.global_basis.inverse() * n
	var c := 1.0 - exp(-dt * 18.0)
	_post.sol_g = lerpf(_post.sol_g, _sol[0], c); _post.sol_d = lerpf(_post.sol_d, _sol[1], c)
	_post.pente_g = _post.pente_g.lerp(_pente[0], c).normalized(); _post.pente_d = _post.pente_d.lerp(_pente[1], c).normalized()

func _tombe(dt: float) -> void:
	_post.pied_actif = false
	_post.torsion = lerpf(_post.torsion, 0.0, 1.0 - exp(-dt * 8.0))
	_n_air.animation = &"chute_libre" if _vitesse.y < -13.0 else &"chute" if _vitesse.y > -11.0 else _n_air.animation
	_allure = 0.0
	var l := global_basis.inverse() * _vitesse
	var b := Vector3(clampf(l.z * 0.02, -0.3, 0.25), 0, clampf(-l.x * 0.02, -0.25, 0.25))
	_incl = _incl.slerp(Quaternion.from_euler(b), 1.0 - exp(-dt * 6.0))
	_pose_pivot(1.0)

func _vole(dt: float) -> void:
	_post.pied_actif = false
	_post.torsion = lerpf(_post.torsion, 0.0, 1.0 - exp(-dt * 8.0))
	_allure = 0.0
	var v := _vitesse; var s := v.length()
	var tendu := smoothstep(0.25, 0.9, boost) * smoothstep(9.0, 30.0, s)
	var but := maxf(smoothstep(4.0, 20.0, s) * 0.9, tendu * 2.0)
	_vol_mel = lerpf(_vol_mel, but, 1.0 - exp(-dt * 5.0))
	_arbre.set(&"parameters/vol_anim/blend_position", _vol_mel)
	# Après quelques secondes de vol tendu, un poing revient le long du corps ; il repart devant au virage.
	_vol_t = _vol_t + dt if tendu > 0.7 else 0.0
	var var_vol: StringName = &"vol_un" if fmod(_vol_t, 11.0) > 5.0 else &"vol_deux"
	if _n_vol.animation != var_vol:
		_n_vol.animation = var_vol; _post.transition(0.45)
	# L'axe du corps suit la poussée : traînée + accélération en croisière, direction du vol quand il se tend.
	var inv := global_basis.inverse()
	var pousse := (Vector3.UP + _acc * 0.022 + v * 0.03).normalized()
	var axe := pousse if tendu < 0.01 else pousse.slerp(v.normalized(), tendu * 0.96) if s > 1.0 and pousse.dot(v.normalized()) > -0.95 else pousse
	var cible := Quaternion(Vector3.UP, (inv * axe).normalized()) if (inv * axe).normalized().y > -0.97 else _incl
	_roulis = lerpf(_roulis, -bank * lerpf(0.35, 1.05, tendu), 1.0 - exp(-dt * 6.0))
	_incl = _incl.slerp(cible, 1.0 - exp(-dt * lerpf(5.0, 9.0, tendu)))
	_pose_pivot(1.0)

func _pose_pivot(centre: float) -> void:
	var q := _incl * Quaternion(Vector3.UP, _roulis) if centre > 0.5 else _incl
	var h := Vector3(0, _hanches * centre, 0)
	var cible_h := h
	_pivot.quaternion = q
	_pivot.position = _pivot.position.lerp(cible_h - q * cible_h, 0.35) if (cible_h - q * cible_h).distance_to(_pivot.position) > 0.02 else cible_h - q * cible_h

func _vise(dt: float) -> void:
	_regard_t -= dt
	if _regard_t < 0.0:
		_regard_t = _rng.randf_range(1.2, 4.5)
		_regard_but = Vector2(_rng.randf_range(-0.45, 0.45), _rng.randf_range(-0.08, 0.12)) if _rng.randf() < 0.6 and _action == &"" and mode == Mode.GROUND else Vector2.ZERO
	_regard = _regard.lerp(_regard_but * (1.0 - aim_weight), 1.0 - exp(-dt * 5.0))
	_post.regard_lacet = _regard.x; _post.regard_tangage = _regard.y
	var w := aim_weight
	if w < 0.01: _post.vise_torse = 0.0; _post.vise_tete = 0.0; return
	var o := skeleton.global_transform * skeleton.get_bone_global_pose(_os[&"UpperChest"]).origin
	var d := skeleton.global_basis.orthonormalized().inverse() * (aim_target - o)
	if d.length() < 0.2: return
	var lacet := clampf(atan2(d.x, d.z), -1.3, 1.3); var tang := clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -1.1, 1.1)
	if absf(atan2(d.x, d.z)) > 2.2: w *= 0.0
	var tire := String(_action).begins_with("cast_") or String(_action).begins_with("pistol")
	_post.vise_lacet = lerp_angle(_post.vise_lacet, lacet, 1.0 - exp(-dt * 14.0)); _post.vise_tangage = lerp_angle(_post.vise_tangage, tang, 1.0 - exp(-dt * 14.0))
	_post.vise_torse = lerpf(_post.vise_torse, w * (1.0 if tire else 0.3), 1.0 - exp(-dt * 10.0)); _post.vise_tete = w * (0.15 if tire else 0.6)
