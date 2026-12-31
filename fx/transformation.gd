class_name Transformation extends Node3D
## Construit et défait l'armure NOCTIS sur le corps en mouvement.
## Tout dépend d'une seule horloge `_t` (0 civil, DUREE armure) : la séquence s'inverse à tout instant sans saut.
signal finished(suited: bool)

const DUREE := 2.2
const DUREE_RETOUR := 1.7
const CONTACT := 0.34          # la main touche le sternum
const ESPACE := 0.034          # distance entre plaques
const FIBRES := 170
const NANO := preload("res://fx/shaders/nanofibre.gdshader")
const PLAQUES := preload("res://fx/shaders/plaques.gdshader")
const T_NANO := preload("res://fx/tex/nanofibres.png")
const T_BRUIT := preload("res://fx/tex/bruit.png")

var busy := false
var avatar: Avatar
var _t := 0.0
var _sens := 0.0
var _squelette: Skeleton3D
var _couches: Array[Dictionary] = []       # {noeud, surface, origine, film, piece}
var _films: Array[ShaderMaterial] = []
var _pieces: MeshInstance3D
var _mat_pieces: ShaderMaterial
var _os := PackedVector3Array()
var _avant := 1.0
var _buste := -1
var _points: Array[Dictionary] = []        # échantillon trié par ordre d'arrivée : {o, b, p}
var _curseur := 0
var _claque := 9.0
var _horloge := 0.0
var _dernier_front := -0.1
var _lampe: OmniLight3D
var _vapeur := 0.0
var _boucle: AudioStreamPlayer3D
var _gestes := {}
var _vus := {}

func setup(a: Avatar) -> void:
	avatar = a
	add_to_group(&"fx_chauffe")
	_lampe = OmniLight3D.new()
	_lampe.light_color = Color(0.62, 0.80, 1.0)
	_lampe.omni_range = 4.5
	_lampe.omni_attenuation = 1.4
	_lampe.light_energy = 0.0
	_lampe.visible = false
	add_child(_lampe)
	_mat_pieces = _materiau(PLAQUES)
	if a.suit_meshes.is_empty() and a.civil_meshes.is_empty(): return
	var premier: MeshInstance3D = a.suit_meshes[0] if not a.suit_meshes.is_empty() else a.civil_meshes[0]
	_squelette = _trouver_squelette(premier)
	_mesurer(premier)
	for m in a.suit_meshes: _doubler(m, 2 if _est_cape(m) else 0)
	for m in a.civil_meshes: _doubler(m, 1)
	_forger()
	_appliquer(0.0)
	_montrer(false)

func toggle(to_suit: bool) -> void:
	if not avatar: return
	var but := 1.0 if to_suit else -1.0
	if busy and _sens == but: return
	if not busy and avatar.suit_progress == float(to_suit): 
		finished.emit.call_deferred(to_suit)
		return
	if not busy:
		_t = 0.0 if to_suit else DUREE
		_vus.clear()
		_gestes.clear()
		_claque = 9.0
		if avatar.has_action(&"transform"): avatar.play(&"transform", 1.0, 0.10)
		_habiller(true)
		Sound.at(&"armure_servo" if to_suit else &"transfo_retour", _ancre(&"chest"))
	else: Sound.at(&"transfo_retour", _ancre(&"chest"))
	_sens = but
	busy = true
	if not _boucle: _boucle = Sound.loop(&"transfo_filaments_boucle", self, -40.0)
	_dernier_front = _front(_t)
	_placer_curseur()

func instant(to_suit: bool) -> void:
	if not avatar: return
	busy = false
	_sens = 0.0
	_t = DUREE if to_suit else 0.0
	_habiller(false)
	_montrer(to_suit)
	_eteindre()
	avatar.suit_progress = float(to_suit)
	finished.emit.call_deferred(to_suit)

func _process(dt: float) -> void:
	if not busy: return
	_horloge += dt
	_t += dt * _sens * (1.0 if _sens > 0.0 else DUREE / DUREE_RETOUR)
	var fini := _t >= DUREE if _sens > 0.0 else _t <= 0.0
	_t = clampf(_t, 0.0, DUREE)
	_appliquer(dt)
	if fini:
		var arme := _sens > 0.0
		if avatar.current_action() == &"transform": avatar.stop_action(0.2)
		instant(arme)

func _front(t: float) -> float:
	# départ vif au contact, traversée régulière, verrouillage du casque un peu retenu
	var u := clampf((t - CONTACT) / (1.98 - CONTACT), 0.0, 1.0)
	return lerpf(-0.12, 1.16, lerpf(u, 1.0 - pow(1.0 - u, 1.6), 0.22))

func _appliquer(dt: float) -> void:
	var f := _front(_t)
	avatar.suit_progress = clampf(f, 0.001, 0.999) if busy else avatar.suit_progress
	if busy and f > 0.93: _claque = minf(_claque if _claque < 8.0 else 0.0, 8.0) + dt
	elif f < 0.9: _claque = 9.0
	for m in _films:
		m.set_shader_parameter(&"front", f)
		m.set_shader_parameter(&"clock", _horloge)
	if not busy: return
	if _squelette and _buste >= 0:
		var b := _squelette.get_bone_global_pose(_buste)
		var r := _squelette.get_bone_global_rest(_buste)
		var arr := (b.basis * r.basis.inverse() * Vector3(0, 0, -_avant)).normalized()
		var col := b * (r.affine_inverse() * Vector3(0, _os[1].y - 0.03, _os[1].z - 0.09 * _avant))
		for c in _couches:
			if c.piece == 2:
				c.film.set_shader_parameter(&"souffle", arr)
				c.film.set_shader_parameter(&"col", col)
				c.film.set_shader_parameter(&"claque", _claque)
	_effets(f, dt)
	_dernier_front = f

# --- Étincelles, vapeur, lumière et sons calés sur le front ----------------------------------------------------------

func _effets(f: float, dt: float) -> void:
	var fx := FX.courant
	var torse := _ancre(&"chest")
	var devant := -avatar.global_basis.z
	# la lumière suit le front : poitrine, membres, puis visage
	var p := torse + devant * 0.32
	var tete := smoothstep(0.72, 0.98, f)
	p = p.lerp(_ancre(&"head") + devant * 0.42, tete)
	if f > 0.25 and f < 0.75: p.y = lerpf(p.y, _ancre(&"hips").y - 0.25, sin((f - 0.25) * TAU) * 0.6)
	var force := smoothstep(-0.12, 0.0, f) * (1.0 - smoothstep(1.02, 1.14, f))
	var choc := exp(-pow((_t - CONTACT) * 9.0, 2.0))
	_lampe.visible = true
	_lampe.global_position = p
	_lampe.light_energy = (0.20 + 0.09 * sin(_horloge * 47.0) * sin(_horloge * 31.0)) * force + 0.35 * choc + 0.35 * exp(-pow((f - 1.0) * 26.0, 2.0))
	_jalon(&"impulsion", _t >= CONTACT, func() -> void:
		Sound.at(&"transfo_impulsion", torse)
		if fx:
			fx.eclair(torse + devant * 0.16, 0.12, 0.55, 0.16, Color(0.55, 0.78, 1.0, 0.8))
			fx.air_chaud(torse + devant * 0.1, 0.4, 2.0, 0.35, 0.8)
			fx.etincelles(torse + devant * 0.14, devant, 14, 2.6, 0.5, Color(0.75, 0.88, 1.0, 0.0), 0.9, Vector3.ZERO, 0.0035)
			fx.shake.emit(0.10, torse))
	
	_jalon(&"bras", f > 0.55, func() -> void: Sound.at(&"transfo_plaque", torse))
	_jalon(&"jambes", f > 0.68, func() -> void: Sound.at(&"transfo_plaque", _ancre(&"hips"), -3.0, 0.88))
	_jalon(&"cape", f > 0.90, func() -> void: Sound.at(&"cape_claquement", torse))
	_jalon(&"casque", f > 0.985, func() -> void:
		Sound.at(&"transfo_casque", _ancre(&"head"))
		if fx:
			fx.eclair(_ancre(&"head") + devant * 0.17 + Vector3.UP * 0.05, 0.05, 0.34, 0.14, Color(0.6, 0.82, 1.0, 0.7))
			for c in [-1.0, 1.0]: fx.souffle_vapeur(_ancre(&"head") + avatar.global_basis.x * 0.11 * c - Vector3.UP * 0.07, (avatar.global_basis.x * c * 1.5 - devant * 0.5 + Vector3.UP * 0.25), 0.04, 0.40, 0.38, 0.075)
			fx.shake.emit(0.06, torse))
	_jalon(&"scelle", f > 1.06, func() -> void: Sound.at(&"transfo_complete", torse))
	if _boucle: _boucle.volume_db = linear_to_db(clampf(force, 0.001, 1.0)) - 4.0
	if not fx: return
	# points de surface franchis par le front pendant cette image
	var pas := 7 if Game.settings.qualite >= 1 else 14
	var n := 0
	while _curseur >= 0 and _curseur < _points.size():
		var q := _points[_curseur]
		if (_sens > 0.0 and q.o > f) or (_sens < 0.0 and q.o < f): break
		_curseur += int(_sens)
		if n > 5 or _curseur % pas != 0: continue
		n += 1
		var x := _squelette.global_transform * _squelette.get_bone_global_pose(q.b)
		var w: Vector3 = x * (q.p as Vector3)
		var dehors: Vector3 = (x.basis * (q.n as Vector3)).normalized()
		fx.etincelles(w + dehors * 0.02, dehors + Vector3.UP * 0.4, 2, 1.7, 0.42, Color(0.72, 0.86, 1.0, 0.0), 0.7, avatar.move_velocity * 0.75, 0.0032)
		if _curseur % (pas * 22) == 0: fx.souffle_vapeur(w + dehors * 0.03, dehors * 0.5 + Vector3.UP * 0.45 + avatar.move_velocity * 0.6, 0.05, 0.42, 0.6, 0.045)
	_vapeur -= dt
	if _vapeur <= 0.0 and f > 0.05 and f < 1.0:
		_vapeur = 0.22
		fx.air_chaud(torse + Vector3.UP * 0.1, 0.7, 1.1, 0.5, 0.30)

func _jalon(id: StringName, passe: bool, action: Callable) -> void:
	# chaque repère sonne une fois par traversée, dans un sens comme dans l'autre
	var avant: bool = _vus.get(id, _sens < 0.0)
	_vus[id] = passe
	if passe != avant: action.call()

func _placer_curseur() -> void:
	var f := _front(_t)
	_curseur = 0
	while _curseur < _points.size() and _points[_curseur].o < f: _curseur += 1
	if _sens < 0.0: _curseur -= 1

func _eteindre() -> void:
	_lampe.visible = false
	_lampe.light_energy = 0.0
	if _pieces: _pieces.visible = false

func _ancre(n: StringName) -> Vector3: return avatar.anchor(n)

# --- Préparation ----------------------------------------------------------------------------------------------------

func _materiau(s: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter(&"nano", T_NANO)
	m.set_shader_parameter(&"bruit", T_BRUIT)
	_films.append(m)
	return m

func _est_cape(m: MeshInstance3D) -> bool:
	if String(m.name).to_lower().contains("cape"): return true
	for i in m.mesh.get_surface_count():
		var k := m.get_active_material(i)
		if k and k.resource_name.to_lower().contains("cape"): return true
	return false

func _trouver_squelette(m: MeshInstance3D) -> Skeleton3D:
	var s := m.get_node_or_null(m.skeleton) as Skeleton3D
	var n: Node = m
	while not s and n:
		n = n.get_parent()
		s = n as Skeleton3D
	return s

func _os_repos(noms: Array, defaut: Vector3) -> Vector3:
	if _squelette:
		for i in _squelette.get_bone_count():
			var n := _squelette.get_bone_name(i).to_lower().replace("_", "").replace(".", "").replace(" ", "").replace("-", "").trim_prefix("mixamorig").trim_prefix("def")
			if n in noms: return _squelette.get_bone_global_rest(i).origin
	return defaut

func _mesurer(m: MeshInstance3D) -> void:
	var h := maxf(m.get_aabb().end.y, 1.7) if m.mesh else 1.85
	for x in avatar.suit_meshes: h = maxf(h, x.get_aabb().end.y)
	if _squelette:
		var dir := _squelette.global_basis.inverse() * -avatar.global_basis.z if _squelette.is_inside_tree() else Vector3.BACK
		_avant = 1.0 if dir.z >= 0.0 else -1.0
		for n in ["Chest", "chest", "UpperChest", "Spine2", "spine_03", "Spine1"]:
			_buste = _squelette.find_bone(n)
			if _buste >= 0: break
	var cou := _os_repos(["neck", "neck1", "neck01"], Vector3(0, h * 0.845, 0))
	var g := [
		Vector3(0, cou.y - h * 0.085, cou.z + 0.10 * _avant), cou, Vector3(0, h, cou.z),
		_os_repos(["arml", "leftarm", "upperarml", "leftupperarm", "lupperarm"], Vector3(0.2, h * 0.815, 0)),
		_os_repos(["elbowl", "leftforearm", "lowerarml", "forearml", "leftlowerarm", "llowerarm"], Vector3(0.27, h * 0.66, 0)),
		_os_repos(["wristl", "lefthand", "handl", "lhand"], Vector3(0.31, h * 0.52, 0.02)),
		_os_repos(["thighl", "leftupleg", "upperlegl", "leftupperleg", "lupperleg"], Vector3(0.1, h * 0.52, 0)),
		_os_repos(["kneel", "leftleg", "calfl", "shinl", "lowerlegl", "leftlowerleg", "llowerleg"], Vector3(0.11, h * 0.28, 0)),
		_os_repos(["footl", "leftfoot", "lfoot"], Vector3(0.12, h * 0.05, -0.02))]
	_os.clear()
	for v: Vector3 in g: _os.append(Vector3(absf(v.x), v.y, v.z))
	for k in _films: _regler(k)

func _regler(m: ShaderMaterial) -> void:
	m.set_shader_parameter(&"os", _os)
	m.set_shader_parameter(&"avant", _avant)
	m.set_shader_parameter(&"front", -0.12)

func _doubler(m: MeshInstance3D, piece: int) -> void:
	if not m.mesh: return
	_garantir_repos(m)
	for i in m.mesh.get_surface_count():
		var k := _materiau(NANO)
		_regler(k)
		k.set_shader_parameter(&"piece", piece)
		_copier(m.get_active_material(i), k)
		_couches.append({"noeud": m, "surface": i, "origine": m.get_surface_override_material(i), "film": k, "piece": piece})

func _copier(src: Material, k: ShaderMaterial) -> void:
	if src is BaseMaterial3D:
		var b := src as BaseMaterial3D
		k.set_shader_parameter(&"couleur", b.albedo_color)
		if b.albedo_texture: k.set_shader_parameter(&"tex_couleur", b.albedo_texture)
		k.set_shader_parameter(&"teinte_sommet", b.vertex_color_use_as_albedo)
		k.set_shader_parameter(&"sommet_srgb", b.vertex_color_is_srgb)
		if b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH: k.set_shader_parameter(&"decoupe", b.alpha_scissor_threshold)
		elif b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: k.set_shader_parameter(&"decoupe", 0.4)
		k.set_shader_parameter(&"echelle_uv", b.uv1_scale)
		k.set_shader_parameter(&"decalage_uv", b.uv1_offset)
		if b.normal_enabled and b.normal_texture:
			k.set_shader_parameter(&"tex_normale", b.normal_texture)
			k.set_shader_parameter(&"relief", b.normal_scale)
		var orm := src is ORMMaterial3D
		k.set_shader_parameter(&"rugosite", 1.0 if orm else b.roughness)
		k.set_shader_parameter(&"metallique", 1.0 if orm else b.metallic)
		k.set_shader_parameter(&"speculaire", b.metallic_specular)
		var tr: Texture2D = b.orm_texture if orm else b.roughness_texture
		var tm: Texture2D = b.orm_texture if orm else b.metallic_texture
		if tr:
			k.set_shader_parameter(&"tex_rugosite", tr)
			k.set_shader_parameter(&"voie_rugosite", _voie(1 if orm else b.roughness_texture_channel))
		if tm:
			k.set_shader_parameter(&"tex_metal", tm)
			k.set_shader_parameter(&"voie_metal", _voie(2 if orm else b.metallic_texture_channel))
		if b.emission_enabled:
			var e := b.emission.srgb_to_linear() * b.emission_energy_multiplier
			k.set_shader_parameter(&"lumiere", Vector3(e.r, e.g, e.b))
			if b.emission_texture: k.set_shader_parameter(&"tex_lumiere", b.emission_texture)
	elif src is ShaderMaterial:
		# matière maison : on reprend les noms usuels, le reste garde une valeur neutre
		var s := src as ShaderMaterial
		for couple in [["tex_couleur", ["albedo_texture", "texture_albedo", "albedo_tex", "tex_albedo", "albedo_map", "couleur", "diffuse"]], ["tex_normale", ["normal_texture", "texture_normal", "normal_tex", "tex_normal", "normal_map", "normale"]],
			["tex_rugosite", ["orm_texture", "texture_orm", "orm_tex", "tex_orm", "orm", "roughness_texture", "texture_roughness"]]]:
			for n: String in couple[1]:
				var v = s.get_shader_parameter(n)
				if v is Texture2D:
					k.set_shader_parameter(couple[0], v)
					if couple[0] == "tex_normale": k.set_shader_parameter(&"relief", 1.0)
					if n.contains("orm"):
						k.set_shader_parameter(&"voie_rugosite", _voie(1))
						k.set_shader_parameter(&"rugosite", 1.0)
						k.set_shader_parameter(&"tex_metal", v)
						k.set_shader_parameter(&"voie_metal", _voie(2))
						k.set_shader_parameter(&"metallique", 1.0)
					break
		# Armure : teinte débloquée et lueurs ; cheveux : découpe. Le film doit se confondre avec la matière finale.
		if s.shader.resource_path.ends_with("armure.gdshader"):
			var t = s.get_shader_parameter(&"teinte")
			var l = s.get_shader_parameter(&"lueur")
			var f = s.get_shader_parameter(&"lueur_force")
			k.set_shader_parameter(&"teinte_armure", t if t is Color else Color(1, 1, 1, 0))
			k.set_shader_parameter(&"lueur_armure", (Vector3(l.r, l.g, l.b) if l is Color else Vector3(0.62, 0.86, 1.0)) * (f if f is float else 2.6))
			return
		if s.shader.resource_path.ends_with("cheveux.gdshader"):
			var seuil = s.get_shader_parameter(&"seuil")
			k.set_shader_parameter(&"decoupe", seuil if seuil is float else 0.42)
		for couple in [["couleur", ["albedo", "albedo_color", "tint", "teinte"]], ["rugosite", ["roughness", "rough"]], ["metallique", ["metallic", "metal"]]]:
			for n: String in couple[1]:
				var v = s.get_shader_parameter(n)
				if v is Color or v is float:
					k.set_shader_parameter(couple[0], v)
					break

func _voie(c: int) -> Vector4:
	return [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 0, 0, 1), Vector4(0.33, 0.33, 0.33, 0)][c]

func _garantir_repos(m: MeshInstance3D) -> void:
	# Si CUSTOM0 manque, on le reconstruit une fois à partir des sommets de repos.
	var src := m.mesh as ArrayMesh
	if not src: return
	var manque := false
	for i in src.get_surface_count():
		if not (src.surface_get_format(i) & Mesh.ARRAY_FORMAT_CUSTOM0): manque = true
	if not manque or src.get_blend_shape_count() > 0: return
	var neuf := ArrayMesh.new()
	for i in src.get_surface_count():
		var a := src.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if a[Mesh.ARRAY_CUSTOM0] == null or not (src.surface_get_format(i) & Mesh.ARRAY_FORMAT_CUSTOM0):
			var c := PackedFloat32Array()
			c.resize(v.size() * 3)
			for j in v.size():
				c[j * 3] = v[j].x; c[j * 3 + 1] = v[j].y; c[j * 3 + 2] = v[j].z
			a[Mesh.ARRAY_CUSTOM0] = c
		var fl := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		if a[Mesh.ARRAY_BONES] != null and (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() == v.size() * 8: fl |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		neuf.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fl)
		neuf.surface_set_material(i, src.surface_get_material(i))
	neuf.custom_aabb = src.custom_aabb
	m.mesh = neuf

func _habiller(film: bool) -> void:
	for c in _couches:
		var n: MeshInstance3D = c.noeud
		if not is_instance_valid(n): continue
		if film:
			c.origine = n.get_surface_override_material(c.surface)
			_copier(n.get_active_material(c.surface), c.film)
			n.set_surface_override_material(c.surface, c.film)
			n.visible = avatar.niveau_vu(n)
		elif n.get_surface_override_material(c.surface) == c.film: n.set_surface_override_material(c.surface, c.origine)
	if _pieces: _pieces.visible = film

func _montrer(arme: bool) -> void:
	for m in avatar.suit_meshes: m.visible = arme and avatar.niveau_vu(m)
	for m in avatar.civil_meshes: m.visible = not arme and avatar.niveau_vu(m)

# --- Plaques et tentacules : un seul maillage habillé ---------------------------------------------------------------

func _dist_segment(p: Vector3, a: Vector3, b: Vector3) -> Vector2:
	var d := b - a
	var h := clampf((p - a).dot(d) / maxf(d.length_squared(), 1e-5), 0.0, 1.0)
	return Vector2((p - a - d * h).length(), h * d.length())

func _arrivee(p0: Vector3) -> float:
	# jumelle de arrivee() dans nanofibre.gdshaderinc
	var p := Vector3(absf(p0.x), p0.y, p0.z)
	var s := _os[0]
	var d := p - s
	var torse := Vector2(d.x, d.y).length() + clampf(-d.z * _avant, 0.0, 0.4) * 0.9
	var b1 := _dist_segment(p, _os[3], _os[4])
	var b2 := _dist_segment(p, _os[4], _os[5] + (_os[5] - _os[4]) * 0.8)
	var bras := s.distance_to(_os[3]) + (b1.y if b1.x < b2.x else _os[3].distance_to(_os[4]) + b2.y)
	var j1 := _dist_segment(p, _os[6], _os[7])
	var j2 := _dist_segment(p, _os[7], _os[8] + Vector3(0, -0.1, 0.06 * _avant))
	var jambe := s.distance_to(_os[6]) + (j1.y if j1.x < j2.x else _os[6].distance_to(_os[7]) + j2.y)
	var axe := _dist_segment(Vector3(p.x * 0.7, p.y, p.z), _os[1], Vector3(0, _os[6].y + 0.05, _os[6].z)).x
	var w := Vector3(exp(-axe / 0.165 * 4.0), exp(-minf(b1.x, b2.x) / 0.062 * 4.0), exp(-(minf(j1.x, j2.x) / 0.10 + (4.0 if p.y > _os[6].y + 0.12 else 0.0)) * 4.0)) + Vector3.ONE * 1e-6
	w /= w.x + w.y + w.z
	var corps := torse / 1.10 * w.x + bras / 1.42 * w.y + jambe / 1.78 * w.z
	var h := _os[2].y - _os[1].y
	var tour := atan2((p.z - _os[1].z) * _avant + 0.015, p.y - lerpf(_os[1].y, _os[2].y, 0.48)) / PI * 0.5 + 0.5
	var tete := 0.73 + 0.23 * tour + (0.03 * (1.0 - smoothstep(0.0, 0.05, p.x)) if tour > 0.6 else 0.0)
	return lerpf(corps, tete, smoothstep(_os[1].y + h * 0.10, _os[1].y + h * 0.26, p.y) * (1.0 if p.x < 0.17 else 0.0))

func _forger() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 4
	var pris := {}
	var pts: Array[Dictionary] = []
	var peau: Skin
	var ref: MeshInstance3D
	for m in avatar.suit_meshes:
		if _est_cape(m) or not m.mesh: continue
		if not ref:
			ref = m
			peau = m.skin
		if m.skin != peau: continue
		for i in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(i)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			if a[Mesh.ARRAY_BONES] == null: continue
			var b := PackedInt32Array(a[Mesh.ARRAY_BONES])
			var w := PackedFloat32Array(a[Mesh.ARRAY_WEIGHTS])
			var k := b.size() / v.size()
			for e in mini(v.size(), 3500):
				var j := g.randi_range(0, v.size() - 1)
				var c := Vector3i((v[j] / ESPACE).floor())
				if pris.has(c): continue
				pris[c] = pts.size()
				var bb := PackedInt32Array()
				var ww := PackedFloat32Array()
				var gros := 0
				for q in 4:
					bb.append(b[j * k + q])
					ww.append(w[j * k + q])
					if ww[q] > ww[gros]: gros = q
				pts.append({"p": v[j], "n": n[j], "b": bb, "w": ww, "o": _arrivee(v[j]), "c": c, "g": bb[gros]})
	if pts.is_empty(): return
	var V := PackedVector3Array(); var N := PackedVector3Array(); var T := PackedFloat32Array(); var C := PackedColorArray()
	var C0 := PackedFloat32Array(); var C1 := PackedFloat32Array(); var B := PackedInt32Array(); var W := PackedFloat32Array(); var I := PackedInt32Array()
	var sommet := func(q: Dictionary, t: Vector3, l: Vector4, c: Color, p: Vector3) -> void:
		V.append(p); N.append(q.n); C.append(c)
		T.append_array([t.x, t.y, t.z, 1.0]); C0.append_array([p.x, p.y, p.z, 0.0]); C1.append_array([l.x, l.y, l.z, l.w])
		B.append_array(q.b); W.append_array(q.w)
	for q in pts:
		var t: Vector3 = q.n.cross(Vector3.UP if absf(q.n.y) < 0.9 else Vector3.RIGHT).normalized()
		var r := ESPACE * g.randf_range(0.40, 0.66)
		var al := g.randf(); var az := g.randf(); var o := V.size()
		sommet.call(q, t, Vector4(0, 0, 0.0030, 0), Color(al, az, 0), q.p)
		for anneau in 2:
			for s in 6:
				var ang := s * TAU / 6.0
				var rr := r * (0.80 if anneau == 0 else 1.0)
				sommet.call(q, t, Vector4(cos(ang) * rr, sin(ang) * rr, 0.0028 if anneau == 0 else 0.0, 0), Color(al, az, 0.0 if anneau == 0 else 1.0), q.p)
		for s in 6:
			var x := (s + 1) % 6
			I.append_array([o, o + 1 + s, o + 1 + x, o + 1 + s, o + 7 + s, o + 7 + x, o + 1 + s, o + 7 + x, o + 1 + x])
	# tentacules : on remonte de proche en proche vers les points atteints plus tard
	for e in FIBRES:
		var cour: Dictionary = pts[g.randi_range(0, pts.size() - 1)]
		var suite: Array[Dictionary] = [cour]
		for pas in 9:
			var mieux := {}
			var note := 0.004
			for dx in range(-2, 3):
				for dy in range(-2, 3):
					for dz in range(-2, 3):
						var id: int = pris.get(cour.c + Vector3i(dx, dy, dz), -1)
						if id < 0: continue
						var x := pts[id]
						var d: float = x.p.distance_to(cour.p)
						if d < 0.02 or d > 0.085: continue
						var s: float = (x.o - cour.o) / d * 0.05 * g.randf_range(0.3, 1.0)
						if s > note:
							note = s
							mieux = x
			if mieux.is_empty(): break
			suite.append(mieux)
			cour = mieux
		if suite.size() < 4: continue
		var al := g.randf()
		var o := V.size()
		var nb := (suite.size() - 1) * 3
		for i in nb + 1:
			var j := mini(i / 3, suite.size() - 2)
			var f := i / 3.0 - j
			var p0: Vector3 = suite[maxi(j - 1, 0)].p; var p1: Vector3 = suite[j].p; var p2: Vector3 = suite[j + 1].p; var p3: Vector3 = suite[mini(j + 2, suite.size() - 1)].p
			var p := p1.cubic_interpolate(p2, p0, p3, f)
			var t := (p1.cubic_interpolate(p2, p0, p3, minf(f + 0.1, 1.1)) - p1.cubic_interpolate(p2, p0, p3, f - 0.1)).normalized()
			var q: Dictionary = suite[j] if f < 0.5 else suite[j + 1]
			for c in [-1.0, 1.0]: sommet.call(q, t, Vector4(c, float(i) / nb, 0, 1), Color(al, 0, 0), p)
			if i > 0:
				var z := o + i * 2
				I.append_array([z - 2, z - 1, z, z, z - 1, z + 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TANGENT] = T; a[Mesh.ARRAY_COLOR] = C
	a[Mesh.ARRAY_CUSTOM0] = C0; a[Mesh.ARRAY_CUSTOM1] = C1; a[Mesh.ARRAY_BONES] = B; a[Mesh.ARRAY_WEIGHTS] = W; a[Mesh.ARRAY_INDEX] = I
	var maille := ArrayMesh.new()
	maille.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	_pieces = MeshInstance3D.new()
	_pieces.name = "Nanoplaques"
	_pieces.mesh = maille
	_pieces.material_override = _mat_pieces
	_pieces.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pieces.visible = false
	_pieces.extra_cull_margin = 1.0
	ref.get_parent().add_child(_pieces)
	_pieces.transform = ref.transform
	_pieces.skin = peau
	if _squelette: _pieces.skeleton = _pieces.get_path_to(_squelette)
	# version légère pour les étincelles : point exprimé dans l'os dominant
	for q in pts:
		var os: int = q.g
		var bind := Transform3D.IDENTITY
		if peau and q.g < peau.get_bind_count():
			os = peau.get_bind_bone(q.g)
			if os < 0: os = _squelette.find_bone(peau.get_bind_name(q.g))
			bind = peau.get_bind_pose(q.g)
		if os >= 0: _points.append({"o": q.o, "b": os, "p": bind * (q.p as Vector3), "n": bind.basis * (q.n as Vector3)})
	_points.sort_custom(func(x, y): return x.o < y.o)

func chauffer(on: bool) -> void:
	# appelé par FX.warm_up : montre chaque matière une image, sans changer l'état de jeu
	if busy or not avatar: return
	var arme := avatar.suit_progress > 0.5
	_habiller(on)
	if on:
		for m in _films: m.set_shader_parameter(&"front", 0.45)
	else: _montrer(arme)
	_lampe.visible = on
	_lampe.light_energy = 0.0
	if not on and _boucle:
		_boucle.queue_free()
		_boucle = null

func _exit_tree() -> void:
	if busy and avatar: busy = false
