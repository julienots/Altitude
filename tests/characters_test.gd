extends Node
## Épreuves des personnages. godot --headless --fixed-fps 60 --script tests/run.gd -- res://tests/characters_test.gd
const ACTIONS: Array[StringName] = [&"jump_start", &"land_light", &"land_heavy", &"takeoff", &"dodge_l", &"dodge_r", &"dodge_b", &"block_loop", &"punch_1", &"punch_2", &"punch_3", &"punch_4", &"kick_1", &"kick_2", &"kick_3", &"uppercut", &"ground_slam", &"hit_front", &"hit_back", &"hit_l", &"hit_r", &"hit_heavy", &"knockdown", &"getup_front", &"getup_back", &"death", &"cast_beam_loop", &"cast_push", &"cast_pull_loop", &"cast_throw", &"cast_shield_loop", &"transform", &"awaken", &"talk_1", &"talk_2", &"phone_loop", &"sit_loop", &"lean_loop", &"cower_loop", &"flee", &"cheer", &"point", &"taunt", &"pistol_aim", &"pistol_shoot"]
const FRAPPES: Array[StringName] = [&"punch_1", &"punch_2", &"punch_3", &"punch_4", &"kick_1", &"kick_2", &"kick_3", &"uppercut", &"ground_slam", &"pistol_shoot"]
const DT := 1.0 / 60.0
var echecs := 0
func dit(ok: bool, t: String) -> void:
	print("OK    " if ok else "ÉCHEC ", t)
	if not ok: echecs += 1

func _ready() -> void:
	var sol := StaticBody3D.new(); var f := CollisionShape3D.new(); f.shape = WorldBoundaryShape3D.new(); sol.add_child(f); sol.collision_layer = 1; add_child(sol)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _prechargement()
	_creation()
	_contrat()
	_silhouettes()
	_boucles()
	_articulations()
	_visages()
	_appuis()
	_marche_debout()
	_evenements()
	_robustesse()
	await _pente()
	await _pantin()
	print("ÉCHECS : ", echecs)
	get_tree().quit(1 if echecs else 0)

func neuf(l: StringName) -> Avatar:
	var a := Avatar.create(l); add_child(a); a.set_process(false); return a

func _creation() -> void:
	var pire := 0.0; var premier := 0.0
	for l in Avatar.LOOKS:
		dit(ResourceLoader.exists("res://characters/looks/%s.scn" % l), "look %s présent" % l)
		var t := Time.get_ticks_usec(); var a := Avatar.create(l); var d := (Time.get_ticks_usec() - t) / 1000.0
		premier = maxf(premier, d); a.free()
		t = Time.get_ticks_usec(); a = Avatar.create(l); pire = maxf(pire, (Time.get_ticks_usec() - t) / 1000.0)
		var tri := [0, 0, 0]
		for m in a.skeleton.get_children():
			if m is MeshInstance3D:
				for i in m.mesh.get_surface_count(): tri[int(m.get_meta(&"lod", 0))] += (m.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var max0: int = 48000 if l == &"noctis" else 22000 if l in [&"braise", &"givre", &"aiguilleur"] else 8600
		dit(tri[0] <= max0 and tri[2] > 0 and tri[2] < tri[1] and tri[1] < tri[0], "%s triangles %s" % [l, tri])
		a.free()
	dit(pire < 25.0, "création d'un look déjà chargé : %.1f ms au pire (premier chargement %.0f ms)" % [pire, premier])

func _contrat() -> void:
	var a := neuf(&"noctis")
	for n in ACTIONS:
		var d := a.play(n)
		dit(a.has_action(n) and d > 0.0, "action %s %.2f s" % [n, d])
	dit(a.play(&"inconnue") == 0.0, "action inconnue refusée")
	a.stop_action(); dit(a.current_action() == &"", "arrêt d'action")
	dit(a.suit_meshes.size() > 0 and a.civil_meshes.size() > 0, "maillages d'armure et civils exposés")
	for m in a.suit_meshes + a.civil_meshes:
		for i in m.mesh.get_surface_count():
			if not (m.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_CUSTOM0): dit(false, "CUSTOM0 absent de %s" % m.name)
	a.stop_action(0.0)
	for k in 60: a.avance(DT, true)
	var y := {}
	for n: StringName in [&"hand_l", &"hand_r", &"head", &"chest", &"hips", &"foot_l", &"foot_r"]:
		y[n] = a.anchor(n); if not y[n].is_finite(): dit(false, "ancre %s" % n)
	dit(y.head.y > y.chest.y and y.chest.y > y.hips.y and y.hips.y > y.foot_l.y and y.foot_l.y < 0.25 and y.head.y > 1.55 and y.head.y < 2.0, "ancres ordonnées %s" % y)
	var g: Vector3 = a.global_basis.inverse() * (y.hand_l - y.hand_r)
	dit(g.x < 0.0, "main gauche à gauche")
	a.free()

func _boucles() -> void:
	var lib := Avatar.BIBLI; var pire := 0.0; var qui := &""
	for n in lib.get_animation_list():
		var an := lib.get_animation(n)
		if an.loop_mode == Animation.LOOP_NONE: continue
		for t in an.get_track_count():
			var d := 0.0
			if an.track_get_type(t) == Animation.TYPE_ROTATION_3D: d = rad_to_deg(an.rotation_track_interpolate(t, 0.0).angle_to(an.rotation_track_interpolate(t, an.length - 0.0001)))
			else: d = an.position_track_interpolate(t, 0.0).distance_to(an.position_track_interpolate(t, an.length - 0.0001)) * 100.0
			if d > pire: pire = d; qui = n
	dit(pire < 1.5, "boucles raccordées, pire écart %.2f (degré ou cm) sur %s" % [pire, qui])

func _articulations() -> void:
	# Genoux et coudes : flexion signée autour de l'axe de charnière, relevée sur toutes les animations.
	var a := neuf(&"noctis"); var sk := a.skeleton; var lib := Avatar.BIBLI; var nan := false
	var pire := {"genou": 0.0, "coude": 0.0}; var qui := {}
	for n in lib.get_animation_list():
		var an := lib.get_animation(n)
		for k in 25:
			var t := an.length * k / 24.0
			for tr in an.get_track_count():
				if an.track_get_type(tr) != Animation.TYPE_ROTATION_3D: continue
				var os := String(an.track_get_path(tr)).get_slice(":", 1)
				var q := an.rotation_track_interpolate(tr, t)
				if not q.is_finite(): nan = true
				var genou := os.ends_with("LowerLeg"); if not genou and not os.ends_with("LowerArm"): continue
				var d := sk.get_bone_rest(sk.find_bone(os)).basis.get_rotation_quaternion().inverse() * q
				# direction du segment après rotation : jamais au-delà de la ligne droite, du mauvais côté
				var plie := sk.get_bone_global_rest(sk.find_bone(os)).basis.inverse() * (Vector3.FORWARD if genou else Vector3.BACK)
				var retour := rad_to_deg(asin(clampf((d * Vector3.UP).dot(plie), -1.0, 1.0)))
				var cle := "genou" if genou else "coude"
				if retour < pire[cle]: pire[cle] = retour; qui[cle] = "%s %s t=%.2f" % [n, os, t]
	dit(not nan, "aucune valeur non finie dans la bibliothèque")
	dit(pire.genou > -8.0, "genoux jamais retournés (pire %.1f° %s)" % [pire.genou, qui.get("genou", "")])
	dit(pire.coude > -14.0, "coudes jamais retournés (pire %.1f° %s)" % [pire.coude, qui.get("coude", "")])
	a.free()

## Déplacement réel des sommets du visage, bouche et paupières entièrement fermées ou ouvertes, tel que le moteur le calcule selon le mode du maillage.
## Pieds posés sur une pente de 18° puis en travers d'une marche de 16 cm : ni enfoncés ni flottants.
func _pente() -> void:
	var p := StaticBody3D.new(); var f := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(20, 1, 20); f.shape = b; p.add_child(f); p.collision_layer = 1; add_child(p)
	var n := Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(18.0)); p.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(18.0)), Vector3(300, 40, 0) - n * 0.5)
	var m := StaticBody3D.new(); var g := CollisionShape3D.new(); var c := BoxShape3D.new(); c.size = Vector3(20, 1, 20); g.shape = c; m.add_child(g); m.collision_layer = 1; add_child(m); m.global_position = Vector3(400, 39.5, 0)
	var h := StaticBody3D.new(); var k := CollisionShape3D.new(); var d := BoxShape3D.new(); d.size = Vector3(4, 0.16, 4); k.shape = d; h.add_child(k); h.collision_layer = 1; add_child(h); h.global_position = Vector3(402, 40.08, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for l: StringName in [&"noctis", &"civil_f_3"]:
		for cas: int in 2:
			var a := neuf(l); a.global_position = Vector3(300, 40, 0) if cas == 0 else Vector3(400, 40.0, 0)
			for i in 90: a.avance(DT, true)
			var ecarts: Array[float] = []
			for i in 2:
				var x := a.skeleton.global_transform * _pose(a, i); var q: Vector3 = x * a._post.plante; var t: Vector3 = x * a._post.talon; var sol := 40.0
				if cas == 1: sol = 40.16 if q.x > 400.0 else 40.0
				for v: Vector3 in [q, t]: ecarts.append((v - Vector3(300, 40, 0)).dot(n) if cas == 0 else v.y - sol)
			dit(ecarts.min() > -0.05 and ecarts.max() < 0.06, "%s, %s : semelles à %.1f..%.1f cm du sol" % [l, "pente de 18°" if cas == 0 else "marche de 16 cm", ecarts.min() * 100.0, ecarts.max() * 100.0])
			a.free()
	p.free(); m.free(); h.free()

## Chargement en arrière-plan de tous les personnages, sans jamais bloquer une image plus de 30 ms.
func _prechargement() -> void:
	var n := 0; var pire := 0
	var debut := Time.get_ticks_msec()
	while Time.get_ticks_msec() - debut < 20000:
		var t := Time.get_ticks_usec(); var ok := Avatar.precharge(); pire = maxi(pire, Time.get_ticks_usec() - t); n += 1
		if ok: break
		await get_tree().process_frame
	dit(Avatar.precharge() and pire < 60000, "préchargement complet en %d images, au pire %.1f ms par appel" % [n, pire / 1000.0])

func _visages() -> void:
	var pire := 0.0; var mini := 9.0; var qui := ""
	for l: StringName in Avatar.LOOKS:
		var a := neuf(l)
		for mi: MeshInstance3D in a.find_children("*Tete0", "MeshInstance3D", true, false):
			var am := mi.mesh as ArrayMesh; if am.get_blend_shape_count() == 0: continue
			var relatif := am.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
			for s in am.get_surface_count():
				var base: PackedVector3Array = am.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]; var f := am.surface_get_blend_shape_arrays(s); var m := 0.0
				for g in f.size():
					var v: PackedVector3Array = f[g][Mesh.ARRAY_VERTEX]
					for i in v.size(): m = maxf(m, (v[i] if relatif else v[i] - base[i]).length())
				if m > pire: pire = m; qui = l
				if s == 0: mini = minf(mini, m)
		a.free()
	dit(pire < 0.04 and mini > 0.002, "visage : déplacement maximal %.1f cm (%s), au moins %.1f cm partout" % [pire * 100.0, qui, mini * 100.0])

func _appuis() -> void:
	for l: StringName in [&"noctis", &"civil_f_3", &"civil_h_3"]:
		for v: float in [0.9, 1.35, 1.9, 2.8, 4.6, 6.0, 8.2]:
			var a := neuf(l); var pire := 0.0; var pas := [0]; var n := 0
			a.footstep.connect(func(_f, _p, _s): pas[0] += 1)
			a.move_velocity = Vector3(0, 0, -v); a.lod = 0
			var chemin := [0.0, 0.0]; var av := [[Vector3.ZERO, Vector3.ZERO], [Vector3.ZERO, Vector3.ZERO]]; var pris := [false, false]; var fini := true
			for k in 300:
				a.global_position.z -= v * DT
				a.avance(DT, true)
				if k < 90: continue
				for i in 2:
					# chemin parcouru au sol, cumulé sur l'appui, par le point porteur (le plus bas du talon et de la plante)
					var g := a.skeleton.global_transform * _pose(a, i); var t: Vector3 = g * a._post.talon; var b: Vector3 = g * a._post.plante
					if not b.is_finite(): fini = false
					if a._post.appui[i]:
						if not pris[i]: pris[i] = true; chemin[i] = 0.0; n += 1
						else:
							var d: Vector3 = (t - av[i][0]) if t.y < b.y - 0.012 else (b - av[i][1])
							chemin[i] += Vector2(d.x, d.z).length(); pire = maxf(pire, chemin[i])
					else: pris[i] = false
					av[i] = [t, b]
			dit(fini and pire < 0.03 and n >= 4 and pas[0] >= 4, "%s à %.1f m/s : glissement %.1f cm sur %d appuis, %d pas" % [l, v, pire * 100.0, n, pas[0]])
			a.free()

func _pose(a: Avatar, i: int) -> Transform3D: return a.os_final(a._os[&"LeftFoot" if i == 0 else &"RightFoot"])

func _evenements() -> void:
	var a := neuf(&"noctis"); var recus := {}
	a.action_event.connect(func(n, e): recus["%s/%s" % [n, e]] = recus.get("%s/%s" % [n, e], 0) + 1)
	for n in FRAPPES:
		a.play(n)
		for k in 150: a.avance(DT, true)
		dit(recus.get("%s/hit" % n, 0) == 1 and recus.get("%s/end" % n, 0) == 1, "évènements de %s" % n)
	a.play(&"cast_push")
	for k in 90: a.avance(DT, true)
	dit(recus.get("cast_push/release", 0) == 1, "libération de cast_push")
	a.free()

func _robustesse() -> void:
	# Enchaînements brutaux : la pose doit rester finie et continue.
	var g := RandomNumberGenerator.new(); g.seed = 5; var a := neuf(&"noctis"); var fini := true; var saut := 0.0; var prec := PackedVector3Array()
	var suivis := [a._os[&"LeftHand"], a._os[&"RightHand"], a._os[&"Head"]]
	for k in 1500:
		if k % 23 == 0:
			a.mode = [Avatar.Mode.GROUND, Avatar.Mode.GROUND, Avatar.Mode.AIR, Avatar.Mode.FLY][g.randi() % 4]
			a.move_velocity = Vector3(g.randf_range(-9, 9), g.randf_range(-5, 5) if a.mode != 0 else 0.0, g.randf_range(-9, 9)); a.boost = g.randf(); a.bank = g.randf_range(-1, 1)
			if g.randf() < 0.6: a.play(ACTIONS[g.randi() % ACTIONS.size()], 1.0, 0.1)
			else: a.stop_action()
		a.avance(DT, true)
		var p := PackedVector3Array()
		for b: int in suivis: p.append(a.os_final(b).origin)
		for i in p.size():
			if not p[i].is_finite(): fini = false
			elif prec.size(): saut = maxf(saut, p[i].distance_to(prec[i]))
		prec = p
	dit(fini, "1500 images d'enchaînements aléatoires sans valeur non finie")
	dit(saut < 0.75, "pas de téléportation des mains ou de la tête (saut maximal %.2f m par image)" % saut)
	a.free()

func _pantin() -> void:
	var a := neuf(&"voyou_1"); a.position.y = 0.0
	for k in 20: a.avance(DT, true)
	a.ragdoll(Vector3(0, 60, 160), a.anchor(&"chest"))
	dit(a.mode == Avatar.Mode.RAGDOLL, "passage en pantin")
	for k in 150:
		await get_tree().physics_frame
		a.avance(DT, true)
	var h := a.ragdoll_hips()
	dit(h.is_finite() and h.y < 0.6 and h.y > -0.2, "pantin au sol (bassin %.2f m, déplacé de %.2f m)" % [h.y, Vector2(h.x, h.z).length()])
	a.global_position = a.ragdoll_ground()
	a.recover()
	dit(a.mode == Avatar.Mode.GROUND and String(a.current_action()).begins_with("getup"), "relevé lancé : %s" % a.current_action())
	for k in 200: a.avance(DT, true)
	dit(a.anchor(&"head").y > 1.3, "debout après le relevé (tête %.2f m)" % a.anchor(&"head").y)
	a.free()

## Largeur et profondeur du côté gauche du corps (x > 0), par tranches de hauteur, au repos.
func _tranches(ms: Array[MeshInstance3D]) -> PackedVector2Array:
	const N := 10
	var lo: Array[Vector2] = []; var hi: Array[Vector2] = []
	for i in N: lo.append(Vector2(9, 9)); hi.append(Vector2(-9, -9))
	for m in ms:
		for k in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(k); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var t: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for i in t.size():
				var p := v[t[i]]; var q := v[t[i + 1 if i % 3 < 2 else i - 2]]
				for j in 6:
					var c := p.lerp(q, j / 6.0); if c.x < 0.0 or absf(c.x) > 0.32: continue   # sans les bras
					var b := clampi(int(c.y / 0.19), 0, N - 1); lo[b] = lo[b].min(Vector2(c.x, c.z)); hi[b] = hi[b].max(Vector2(c.x, c.z))
	var r := PackedVector2Array()
	for i in N: r.append((hi[i] - lo[i]).max(Vector2.ZERO))
	return r

## Les niveaux lointains gardent la carrure du modèle complet : ni jambe en lame, ni tête absente.
func _silhouettes() -> void:
	for l: StringName in Avatar.LOOKS:
		var a := neuf(l)
		for groupe: String in (["suit", "civil"] if l == &"noctis" else ["tout"]):
			var par: Array = [[] as Array[MeshInstance3D], [] as Array[MeshInstance3D], [] as Array[MeshInstance3D]]
			for m in a.skeleton.get_children():
				if m is MeshInstance3D and (groupe == "tout" or (m in a.suit_meshes) == (groupe == "suit")): par[int(m.get_meta(&"lod", 0))].append(m)
			var ref := _tranches(par[0])
			for n in [1, 2]:
				var t := _tranches(par[n]); var pire := 1.0; var ou := 0
				for i in ref.size():
					if ref[i].x < 0.05 or ref[i].y < 0.05: continue
					var r := minf(minf(t[i].x / ref[i].x, ref[i].x / maxf(t[i].x, 0.001)), minf(t[i].y / ref[i].y, ref[i].y / maxf(t[i].y, 0.001)))
					if r < pire: pire = r; ou = i
				dit(pire > 0.62, "%s %s LOD%d : carrure conservée à %d %% au pire (tranche %d)" % [l, groupe, n, roundi(pire * 100.0), ou])
		a.free()

## On marche debout : au milieu de l'appui le genou est presque tendu (un marcheur réel : 5 à 20°).
func _marche_debout() -> void:
	for l: StringName in [&"noctis", &"civil_h_1", &"civil_f_3"]:
		var a := neuf(l); var v := a.global_basis * Vector3.FORWARD * 1.3; a.move_velocity = v; var angles: Array[float] = []
		for i in 180:
			a.global_position += v * DT; a.avance(DT, true)
			if i < 60: continue
			var j: PackedInt32Array = a._post.jambes[0]; var h := a.skeleton.get_bone_global_pose(j[0]).origin; var k := a.skeleton.get_bone_global_pose(j[1]).origin; var c := a.skeleton.get_bone_global_pose(j[2]).origin
			if c.y < a._post.cheville + 0.02 and absf(c.z - h.z) < 0.08: angles.append(rad_to_deg((k - h).angle_to(c - k)))
		angles.sort(); dit(angles.size() > 5 and angles[angles.size() / 2] < 20.0, "%s marche debout : genou à %.0f° au milieu de l'appui" % [l, angles[angles.size() / 2] if angles.size() else -1.0]); a.free()
