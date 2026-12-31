class_name Avatar extends Node3D
## Personnage animé : un squelette canonique, une bibliothèque de mouvements commune, une couche vivante (posture.gd).
## Contrat : docs/CONTRATS.md. Détails : docs/characters.md.

signal action_event(action: StringName, event: StringName)
signal footstep(foot: StringName, position: Vector3, speed: float)
enum Mode {GROUND, AIR, FLY, RAGDOLL}

const BIBLI: AnimationLibrary = preload("res://characters/mouvements.res")
const Physique := preload("res://characters/physique.gd")
const Posture := preload("res://characters/posture.gd")
const LOOKS: Array[StringName] = [&"noctis", &"braise", &"givre", &"aiguilleur", &"voyou_1", &"voyou_2", &"voyou_3", &"voyou_4", &"civil_h_1", &"civil_h_2", &"civil_h_3", &"civil_h_4", &"civil_h_5", &"civil_h_6", &"civil_f_1", &"civil_f_2", &"civil_f_3", &"civil_f_4", &"civil_f_5", &"civil_f_6"]
const ANCRES := {&"hand_l": &"LeftHand", &"hand_r": &"RightHand", &"head": &"Head", &"chest": &"UpperChest", &"hips": &"Hips", &"foot_l": &"LeftFoot", &"foot_r": &"RightFoot"}
const DECALAGE_ANCRE := {&"hand_l": Vector3(0, 0.09, 0), &"hand_r": Vector3(0, 0.09, 0), &"head": Vector3(0, 0.1, 0.02), &"chest": Vector3(0, 0.12, 0.06)}
const ALLURES: Array[StringName] = [&"marche", &"marche_vive", &"petit_trot", &"trot", &"course", &"foulee_1", &"foulee_2", &"sprint"]
const MOBILES: Array[StringName] = [&"land_light", &"jump_start"]   # écourtées dès que le personnage court
const TIENT: Array[StringName] = [&"knockdown", &"death"]            # la dernière pose est gardée
const LACHE: Array[String] = ["punch", "uppercut", "heavy", "ground_slam", "hit_heavy", "knockdown", "death", "getup", "dodge", "block", "cower", "cast"]   # gestes où la main gauche quitte le fusil
static var _scenes := {}

var look: StringName
var move_velocity := Vector3.ZERO
var mode: int = Mode.GROUND
var boost := 0.0
var bank := 0.0
var aim_target := Vector3.ZERO
var aim_weight := 0.0
var cap := 0.0                          # écart entre le corps et la direction voulue : la tête y va d'abord
var charge := 0.0                       # 0..1 : jambes qui se chargent avant une impulsion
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
var _effort := 0.0; var _souffle_t := 0.0; var _tang_v := 0.0; var _air_t := 0.0   # essoufflement ; vitesse de tangage ; turbulence
var _cumul := 0.0; var _pas_t := 0.0
var _cap := 0.0; var _regard := Vector2.ZERO; var _regard_but := Vector2.ZERO; var _regard_t := 0.0
var _sol := [0.0, 0.0]; var _pente := [Vector3.UP, Vector3.UP]
var _recul := false
var _pantin: PhysicalBoneSimulator3D; var _pose_locale: Array[Quaternion] = []; var _pose_pantin := {}; var _repere_pantin := Transform3D.IDENTITY
var _cape: SpringBoneSimulator3D; var _vent_t := 0.0
var _tetes: Array[MeshInstance3D] = []; var _cil := 0.0; var _cil_t := 2.0; var _bouche := 0.0
var _suivis: PackedInt32Array; var _finaux := {}   # poses définitives (après couches) des os d'ancrage, repère du squelette
var _garde := 0.0                       # secondes de garde de combat restantes
var _repos_l: Array[StringName] = [&"repos", &"repos_2"]
var _repos_vu: StringName = &"repos"
var _rng := RandomNumberGenerator.new()

static func create(l: StringName) -> Avatar:
	var a := Avatar.new()
	a.look = l
	a._batir()
	return a

## Charge des apparences en arrière-plan (écran de chargement ou approche d'un quartier) ; vrai quand toutes sont prêtes.
## À rappeler à chaque image jusqu'à obtenir vrai ; create() est alors instantané.
## Deux cœurs restent toujours libres et les shaders sont compilés d'avance : quand toutes les tâches de fond chargent des matériaux,
## celle qui compile un shader attend des bras que les autres, bloquées derrière elle, ne rendent jamais. Le jeu se figeait.
static var _en_vol := clampi(OS.get_processor_count() - 2, 2, 6)
static var _materiaux: Array[ShaderMaterial] = []
static func precharge(looks: Array[StringName] = LOOKS) -> bool:
	if _materiaux.is_empty():
		for n in ["armure", "corps", "cheveux"]:
			var m := ShaderMaterial.new(); m.shader = load("res://characters/shaders/%s.gdshader" % n); _materiaux.append(m)
	var pret := true; var vol := 0
	for l in looks:
		if _scenes.has(l): continue
		var p := "res://characters/looks/%s.scn" % l
		match ResourceLoader.load_threaded_get_status(p):
			ResourceLoader.THREAD_LOAD_LOADED: _scenes[l] = ResourceLoader.load_threaded_get(p)
			ResourceLoader.THREAD_LOAD_IN_PROGRESS: pret = false; vol += 1
			ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				if ResourceLoader.exists(p):
					pret = false
					if vol < _en_vol: ResourceLoader.load_threaded_request(p); vol += 1
	return pret

static func _scene(l: StringName) -> PackedScene:
	if not _scenes.has(l):
		var p := "res://characters/looks/%s.scn" % l
		if not ResourceLoader.exists(p):
			push_warning("Avatar : look inconnu %s" % l)
			p = "res://characters/looks/civil_h_1.scn"
		_scenes[l] = ResourceLoader.load_threaded_get(p) if ResourceLoader.load_threaded_get_status(p) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED] else load(p)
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
			if m.mesh.get_blend_shape_count() >= 2: _tetes.append(m)
	var l := String(look)
	if l in ["noctis", "braise", "givre", "aiguilleur"]: _repos_l = [&"repos_heros", &"repos_heros", &"repos_regarde"]
	elif l.begins_with("civil_f") or l == "voyou_4": _repos_l = [&"repos_f", &"repos", &"repos_2"]
	elif l.begins_with("voyou"): _repos_l = [&"repos_regarde", &"repos_2", &"repos_heros"]
	_repos_vu = _repos_l[0]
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
	_cape = Physique.cape(skeleton)
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	for n: StringName in ANCRES.values(): _suivis.append(_os[n])
	skeleton.skeleton_updated.connect(_releve)
	_set_suit(suit_progress)
	set_lod(0)

func _graphe() -> AnimationNodeBlendTree:
	var g := AnimationNodeBlendTree.new()
	var al := AnimationNodeBlendSpace1D.new()
	al.min_space = 0.0; al.max_space = 14.0; al.sync = true
	var femme := String(look).begins_with("civil_f") or look == &"voyou_4"
	for n in ALLURES: al.add_blend_point(_noeud(&"marche_f" if femme and n == &"marche" else n), BIBLI.get_animation(n).get_meta(&"vitesse"), -1, n)
	g.add_node(&"allures", al)
	g.add_node(&"cadence", AnimationNodeTimeSeek.new()); g.connect_node(&"cadence", 0, &"allures")
	_n_repos = _noeud(_repos_vu); g.add_node(&"repos", _n_repos)
	g.add_node(&"sol", AnimationNodeBlend2.new()); g.connect_node(&"sol", 0, &"repos"); g.connect_node(&"sol", 1, &"cadence")
	g.add_node(&"recul_anim", _noeud(&"recul")); g.add_node(&"recul_cadence", AnimationNodeTimeSeek.new()); g.connect_node(&"recul_cadence", 0, &"recul_anim")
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
	if action == &"pistol_shoot": recul()
	var an := BIBLI.get_animation(action)
	if _action != &"" and not _act_fini: action_event.emit(_action, &"end")
	_action = action
	var na := String(action)
	if na.begins_with("punch") or na.begins_with("kick") or na.begins_with("hit_") or na.begins_with("block") or na.begins_with("cast") or na.begins_with("dodge") or action == &"uppercut": _garde = 3.5
	_act_d = an.length; _act_t = 0.0; _act_v = maxf(speed, 0.05); _act_fini = false
	_act_boucle = an.loop_mode != Animation.LOOP_NONE
	_act_evts.clear()
	for e: StringName in [&"hit", &"release"]:
		if an.has_meta(e): _act_evts.append([float(an.get_meta(e)), e])
	_act_evts.sort_custom(func(a, b): return a[0] < b[0])
	_haut = _haut_seul()
	_n_action.animation = action
	_n_masque.filter_enabled = _haut
	_arbre.set(&"parameters/action_saut/seek_request", _phase if action == &"flee" else 0.0)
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
	var t := skeleton.global_transform * os_final(b)
	return t.translated_local(DECALAGE_ANCRE.get(n, Vector3.ZERO)).orthonormalized()

## Arme longue tenue à deux mains : la posture résout les bras, l'arme suit la main droite.
func porter_arme_longue(oui := true) -> void: _post.arme = oui
func arme_transform() -> Transform3D:
	return skeleton.global_transform.orthonormalized() * (os_final(_os[&"RightHand"]).orthonormalized() * _post.prise_droite().affine_inverse())
func recul() -> void: _post.arme_recul = 1.0

## Pose définitive d'un os d'ancrage, telle qu'affichée (animation + couches + physique), dans le repère du squelette.
func os_final(b: int) -> Transform3D:
	return _finaux[b] if _finaux.has(b) else skeleton.get_bone_global_pose(b)

# Le squelette n'expose la pose retouchée que pendant ce signal ; il rend ensuite la pose de l'animation.
func _releve() -> void:
	for b in _suivis: _finaux[b] = skeleton.get_bone_global_pose(b)
	if mode == Mode.RAGDOLL: _note_pantin()

## Pantin physique : le corps hérite de la vitesse courante et reçoit l'impulsion (N·s) au point touché.
func ragdoll(impulse: Vector3, at: Vector3) -> void:
	if mode == Mode.RAGDOLL and _pantin and _pantin.is_simulating_physics():
		_pousse(impulse, at); return
	if _pantin == null: _pantin = Physique.pantin(skeleton)
	if _action != &"":
		var a := _action; _action = &""; action_event.emit(a, &"end")
	var v := move_velocity
	mode = Mode.RAGDOLL; _mode_vu = Mode.RAGDOLL
	_post.pied_actif = false
	_post.active = false
	_pantin.active = true
	_pantin.physical_bones_start_simulation()
	for b in _pantin.get_children():
		if b is PhysicalBone3D: b.linear_velocity = v
	_pousse(impulse, at)

func _pousse(impulse: Vector3, at: Vector3) -> void:
	var pres: PhysicalBone3D = null; var d := INF
	for b in _pantin.get_children():
		if b is PhysicalBone3D:
			var e: float = b.global_position.distance_squared_to(at)
			if e < d: d = e; pres = b
	for b in _pantin.get_children():
		if b is PhysicalBone3D: b.apply_central_impulse(impulse * (0.45 if b == pres else 0.055))

func ragdoll_hips() -> Vector3: return skeleton.global_transform * os_final(_os[&"Hips"]).origin

## Point du sol sous le bassin du pantin : y amener le contrôleur avant recover() évite toute glissade.
func ragdoll_ground() -> Vector3:
	var h := ragdoll_hips()
	if is_inside_tree():
		var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(h + Vector3.UP * 0.4, h + Vector3.DOWN * 3.0, 1))
		if r: return r.position
	return h - Vector3.UP * 0.12

## Quitte le pantin et se relève depuis la pose exacte où il s'est arrêté.
func recover() -> void:
	if _pantin == null or not _pantin.active:
		if mode == Mode.RAGDOLL: mode = Mode.GROUND
		return
	if _pose_locale.is_empty(): _note_pantin()
	_incl = Quaternion.IDENTITY; _pivot.transform = Transform3D.IDENTITY
	var h: Transform3D = skeleton.global_transform.affine_inverse() * (_repere_pantin * (_pose_pantin[&"Hips"] as Transform3D))
	var ventre: bool = (skeleton.global_basis * h.basis.z).y < 0.0
	_post.reprend(skeleton, _pose_locale, h)
	_pantin.physical_bones_stop_simulation(); _pantin.active = false; _pose_locale = []
	_post.active = lod < 2 and mode != Mode.RAGDOLL
	if _cape: _cape.active = lod < 2
	mode = Mode.GROUND; _mode_vu = Mode.GROUND
	_arbre.set(&"parameters/air/blend_amount", 0.0); _arbre.set(&"parameters/vol/blend_amount", 0.0)
	_vitesse = Vector3.ZERO
	play(&"getup_front" if ventre else &"getup_back", 1.0, 0.5)

func _note_pantin() -> void:
	# Le simulateur rend la main après chaque image : on garde sa dernière pose pour le relevé.
	if _pose_locale.size() != skeleton.get_bone_count(): _pose_locale.resize(skeleton.get_bone_count())
	for i in skeleton.get_bone_count(): _pose_locale[i] = skeleton.get_bone_pose_rotation(i)
	_repere_pantin = skeleton.global_transform
	_pose_pantin[&"Hips"] = skeleton.get_bone_global_pose(_os[&"Hips"])

func set_lod(level: int) -> void:
	lod = clampi(level, 0, 2)
	for m in skeleton.get_children():
		if m is MeshInstance3D:
			_voir(m)
			# De près, l'ombre est projetée par la version moyenne : même silhouette, sept fois moins de triangles par passe.
			var n := int(m.get_meta(&"lod", 0))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lod > 0 else (GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if n == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	_post.active = lod < 2

## Vrai pour le niveau affiché et, de près, pour le niveau moyen qui projette l'ombre.
func niveau_vu(m: MeshInstance3D) -> bool:
	var n := int(m.get_meta(&"lod", 0))
	return n == lod or (lod == 0 and n == 1)

func _voir(m: MeshInstance3D) -> void: m.visible = niveau_vu(m) and _montre(m)

func _montre(m: MeshInstance3D) -> bool:
	if m in suit_meshes: return suit_progress > 0.001
	if m in civil_meshes: return suit_progress < 0.999
	return true

func _set_suit(p: float) -> void:
	suit_progress = clampf(p, 0.0, 1.0)
	if skeleton == null: return
	for m in suit_meshes: _voir(m)
	for m in civil_meshes: _voir(m)

# --- Animation --------------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	_cumul += dt
	var periode: float = [0.0, 0.032, 0.066][lod]
	if _cumul < periode - 0.002: return
	var d := minf(_cumul, 0.1); _cumul = 0.0
	avance(d)

## Avance l'animation d'un pas. immediat calcule la pose définitive tout de suite (tests, planches) au lieu d'attendre la fin de l'image.
func avance(dt: float, immediat := false) -> void:
	_avance(dt)
	if immediat: skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)

func _avance(dt: float) -> void:
	_visage(dt)
	if mode == Mode.RAGDOLL:
		_souffle_cape(dt)
		skeleton.advance(dt)
		return
	_cinematique(dt)
	_ressorts(dt)
	_suit_action(dt)
	if _action == &"flee": _arbre.set(&"parameters/action_saut/seek_request", _phase)
	match mode:
		Mode.FLY: _vole(dt)
		Mode.AIR: _tombe(dt)
		_: _marche(dt)
	_vise(dt)
	_souffle_cape(dt)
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

## Choc reçu : le buste part avec le coup, revient, et la tête suit avec un temps de retard. force ≈ rad/s.
func encaisse(direction: Vector3, force: float) -> void:
	if not is_inside_tree(): return
	var l := (global_basis.inverse() * direction).normalized()
	_post.pousse(Vector3(-l.z, _rng.randf_range(-0.5, 0.5), l.x) * force)

## Réception : les jambes absorbent une vitesse de chute (m/s).
func tasse(chute: float) -> void: _post.pousse_bassin(-chute * 0.11)

func phase_pas() -> float: return _phase

# Le buste et les jambes ont leur propre inertie : retard au démarrage, élan à l'arrêt, corps qui se courbe dans les virages.
func _ressorts(dt: float) -> void:
	if lod > 1: return
	var a := global_basis.inverse() * _acc
	var but := Vector3.ZERO; var jambes := Vector3.ZERO
	var s := _vitesse.length()
	_effort = clampf(_effort + dt * (0.16 if s > 6.5 and mode == Mode.GROUND else -0.09), 0.0, 1.0)
	_souffle_t += dt * lerpf(1.5, 4.6, _effort)
	if mode == Mode.FLY:
		var vh := Vector2(_vitesse.x, _vitesse.z).length()
		var tendu := smoothstep(25.0, 80.0, s) * boost
		var tang := atan2(_vitesse.y, maxf(vh, 1.0))
		_tang_v = lerpf(_tang_v, clampf(angle_difference(_post.tangage_vu, tang) / maxf(dt, 0.001), -4.0, 4.0), 1.0 - exp(-dt * 8.0)); _post.tangage_vu = tang
		_air_t += dt
		var air := (sin(_air_t * 17.0) + sin(_air_t * 26.3 + 1.0)) * 0.006 * tendu
		# Debout, on pivote par les épaules ; allongé, tout le corps s'arque vers l'intérieur du virage.
		but = Vector3(_tang_v * 0.16 * tendu + air, _lacet_v * 0.07 * (1.0 - tendu), _lacet_v * 0.20 * tendu)
		jambes = Vector3(-_tang_v * 0.16 * tendu - a.z * 0.004 * (1.0 - tendu) - air * 2.0, 0.0, -_lacet_v * 0.14 * tendu + a.x * 0.004 * (1.0 - tendu))
	else:
		but = Vector3(-a.z * 0.0046, 0.0, a.x * 0.0046)
		but.x += sin(_souffle_t) * lerpf(0.004, 0.026, _effort) * (1.0 - smoothstep(0.5, 3.0, s))
	_post.ressort_but = but; _post.jambes_but = jambes; _post.charge = charge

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
	var ech := skeleton.motion_scale                             # foulée proportionnée aux jambes
	var w := smoothstep(0.0, 1.0, vf)
	_allure = lerpf(_allure, w, 1.0 - exp(-dt * 14.0))
	var i := 0; var vit := _allures_v()
	var vn := vf / ech
	while i < vit.size() - 2 and vn > vit[i + 1]: i += 1
	var u := clampf((vn - vit[i]) / (vit[i + 1] - vit[i]), 0.0, 1.0)
	var fa := _foulees(); var foulee := lerpf(fa[i], fa[i + 1], u) * ech
	var ap := _appuis(); var a0: Array = ap[i]; var a1: Array = ap[i + 1]
	if recule: foulee = _foulee_recul * ech; a0 = _appui_recul(); a1 = a0; u = 0.0
	_cadence = vf / (foulee * maxf(lerpf(0.45, 1.0, _allure), 0.1)) if vf > 0.05 else _cadence * exp(-dt * 6.0)
	var avant := _phase
	_phase = fposmod(_phase + _cadence * dt, 1.0)
	_arbre.set(&"parameters/allures/blend_position", clampf(vn, vit[0], vit[-1]))
	_arbre.set(&"parameters/cadence/seek_request", _phase); _arbre.set(&"parameters/recul_cadence/seek_request", _phase)   # phase imposée : appuis et pieds toujours accordés
	_arbre.set(&"parameters/sol/blend_amount", _allure)
	var plein := _action == &"" or _haut
	for k in 2:
		var on: float = lerpf(a0[k * 2], a1[k * 2], u); var off: float = lerpf(a0[k * 2 + 1], a1[k * 2 + 1], u)
		_post.appui[k] = plein and fposmod(_phase - on, 1.0) < off - on and _allure > 0.05
		if plein and _allure > 0.35 and v > 0.4 and _franchit(avant, _phase, fposmod(on + 0.03, 1.0)):
			footstep.emit(&"foot_l" if k == 0 else &"foot_r", anchor(&"foot_l" if k == 0 else &"foot_r"), v)
	_post.pied_actif = lod == 0 and plein
	_post.fige = v < 20.0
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

static var _cv: PackedFloat32Array; static var _cf: PackedFloat32Array; static var _ca: Array = []; static var _cr: Array = []; static var _foulee_recul := 1.0
static func _charge_allures() -> void:
	for n in ALLURES:
		var a := BIBLI.get_animation(n)
		_cv.append(a.get_meta(&"vitesse")); _cf.append(a.get_meta(&"foulee")); var p: Dictionary = a.get_meta(&"appuis")
		_ca.append([p.Left[0], p.Left[1], p.Right[0], p.Right[1]])
	_foulee_recul = absf(BIBLI.get_animation(&"recul").get_meta(&"foulee"))
	var r: Dictionary = BIBLI.get_animation(&"recul").get_meta(&"appuis"); _cr = [r.Left[0], r.Left[1], r.Right[0], r.Right[1]]
static func _allures_v() -> PackedFloat32Array:
	if _cv.is_empty(): _charge_allures()
	return _cv
static func _foulees() -> PackedFloat32Array: return _cf
static func _appuis() -> Array: return _ca
static func _appui_recul() -> Array: return _cr

func _varie_repos(dt: float) -> void:
	_garde = maxf(_garde - dt, 0.0)
	_pas_t += dt
	var but := _repos_vu
	if _garde > 0.0: but = &"repos_combat"
	elif _repos_vu == &"repos_combat": but = _repos_l[0]; _pas_t = 0.0
	elif _pas_t > 9.0 and _action == &"":
		_pas_t = _rng.randf_range(-4.0, 3.0); but = _repos_l[_rng.randi() % _repos_l.size()]
	if but != _repos_vu:
		_repos_vu = but; _n_repos.animation = but; _post.transition(0.5)

## Teintes d'armure à débloquer (rgb la couleur, a l'emprise) ; la première est la tenue d'origine.
const TEINTES: Dictionary[StringName, Color] = {
	&"nuit": Color(1, 1, 1, 0), &"braise": Color(0.50, 0.04, 0.05, 0.92), &"lune": Color(0.72, 0.75, 0.80, 0.92), &"orage": Color(0.05, 0.36, 0.38, 0.92)}

## Change la teinte de l'armure de cet avatar seulement (les autres gardent le matériau partagé).
func teinte_armure(c: Color) -> void:
	for m in suit_meshes:
		for i in m.mesh.get_surface_count():
			var o := (m.get_surface_override_material(i) if m.get_surface_override_material(i) else m.mesh.surface_get_material(i)) as ShaderMaterial
			if o == null or not o.shader.resource_path.ends_with("armure.gdshader"): continue
			if m.get_surface_override_material(i) == null: o = o.duplicate() as ShaderMaterial; m.set_surface_override_material(i, o)
			o.set_shader_parameter(&"teinte", c)

## Paupières et bouche : seulement de près.
func _visage(dt: float) -> void:
	if lod > 0 or _tetes.is_empty(): return
	_cil_t -= dt
	if _cil_t < 0.0: _cil_t = _rng.randf_range(1.8, 5.5) if _rng.randf() > 0.15 else 0.22
	var f := 1.0 - clampf(absf(_cil_t - 0.08) / 0.075, 0.0, 1.0)
	if _action == &"death" or mode == Mode.RAGDOLL: f = 1.0
	var parle := 0.0
	if _action in [&"talk_1", &"talk_2", &"phone_loop"]: parle = clampf(sin(_act_t * 13.0) * 0.5 + sin(_act_t * 7.3) * 0.45 + 0.15, 0.0, 1.0) * 0.5
	elif String(_action).begins_with("hit") or _action in [&"cheer", &"taunt", &"awaken", &"knockdown"]: parle = 0.55
	_bouche = lerpf(_bouche, parle, 1.0 - exp(-dt * 22.0))
	for t in _tetes:
		if t.visible: t.set_blend_shape_value(0, f); t.set_blend_shape_value(1, _bouche)

## Vent apparent sur la cape : brise irrégulière et traînée de la course ou du vol.
func _souffle_cape(dt: float) -> void:
	if _cape == null or not _cape.active: return
	_vent_t += dt
	var v := move_velocity if mode != Mode.RAGDOLL else Vector3.ZERO
	var s := v.length()
	var raf := 0.35 + 0.25 * sin(_vent_t * 1.7) + 0.18 * sin(_vent_t * 4.3 + 1.0) + minf(s * 0.02, 1.0) * sin(_vent_t * 19.0) * 0.5
	var brise := Vector3(0.38 * sin(_vent_t * 0.43), 0.03, 0.22 + 0.2 * sin(_vent_t * 0.31 + 2.0)) * raf   # la brise tourne : la cape retombe entre deux souffles
	_cape.external_force = brise - v.limit_length(40.0) * 0.045

var _tour := 0
func _sonde(dt: float) -> void:
	if not is_inside_tree(): return
	var e := get_world_3d().direct_space_state
	_tour += 1
	for i in 2:
		if i != _tour % 2 and _vitesse.length() < 6.0 and _tour > 3: continue   # un pied sur deux par image suffit
		var x := skeleton.global_transform * skeleton.get_bone_global_pose(_post.jambes[i][2]); var p := x * (_post.balle * 0.5)
		var y0 := global_position.y
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y0 + 0.55, p.z), Vector3(p.x, y0 - 0.6, p.z), 1)
		var r := e.intersect_ray(q)
		var h := 0.0; var n := Vector3.UP
		if r and r.normal.y > 0.55:
			n = r.normal; var d := x.origin - p
			h = clampf(r.position.y - y0 - (n.x * d.x + n.z * d.z) / n.y, -0.42, 0.42)   # hauteur du sol ramenée sous la cheville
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
	# Sur place, il ne tient pas à un fil : il monte, dérive et se reprend.
	var calme := 1.0 - smoothstep(1.0, 9.0, s)
	_pivot.position += Vector3(sin(_air_t * 0.73) * 0.035, sin(_air_t * 1.31) * 0.06 + sin(_air_t * 0.57 + 1.0) * 0.03, sin(_air_t * 0.91 + 2.0) * 0.03) * calme

func _pose_pivot(centre: float) -> void:
	var q := _incl * Quaternion(Vector3.UP, _roulis) if centre > 0.5 else _incl
	var h := Vector3(0, _hanches * centre, 0)
	var cible_h := h
	_pivot.quaternion = q
	_pivot.position = _pivot.position.lerp(cible_h - q * cible_h, 0.35) if (cible_h - q * cible_h).distance_to(_pivot.position) > 0.02 else cible_h - q * cible_h

func _vise(dt: float) -> void:
	if _post.arme:
		_post.arme_libre = mode == Mode.FLY or LACHE.any(func(d: String) -> bool: return String(_action).begins_with(d))
		_post.arme_visee = 1.0 if aim_weight > 0.4 else 0.0
	_regard_t -= dt
	if _regard_t < 0.0:
		_regard_t = _rng.randf_range(1.2, 4.5)
		_regard_but = Vector2(_rng.randf_range(-0.45, 0.45), _rng.randf_range(-0.08, 0.12)) if _rng.randf() < 0.6 and _action == &"" and mode == Mode.GROUND else Vector2.ZERO
	_regard = _regard.lerp(_regard_but * (1.0 - aim_weight), 1.0 - exp(-dt * 5.0))
	_cap = lerpf(_cap, clampf(cap, -1.1, 1.1) * 0.85 * (1.0 - aim_weight), 1.0 - exp(-dt * 9.0))
	_post.regard_lacet = _regard.x + _cap; _post.regard_tangage = _regard.y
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
