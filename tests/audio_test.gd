extends SceneTree
## Contrôle du module son, sans écran : godot --headless --path . --script res://tests/audio_test.gd
## Sort avec un code différent de 0 au premier défaut constaté.

const Cat := preload("res://audio/catalogue.gd")
const CONTRACT := {
	"at": 4, "ui": 1, "loop": 3, "music": 1, "ambience": 1, "wind": 1, "set_volume": 2, "step": 4, "fade_free": 2,
}

var sound: Node
var fails := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("ÉCHEC  ", what)


func wait(sec: float) -> void:
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func voices(id: StringName = &"") -> int:
	var n := 0
	for v in sound._voices:
		if v.p.playing and (id == &"" or v.id == id):
			n += 1
	return n


func layer(n: StringName) -> float:
	return sound._gain[sound.LAYERS.find(n)]


func _run() -> void:
	# On travaille sur l'autoload s'il existe, sinon sur une copie : le module doit vivre seul.
	sound = root.get_node_or_null("Sound")
	if sound == null:
		sound = (load("res://audio/sound.gd") as GDScript).new()
		root.add_child(sound)
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.make_current()
	await process_frame

	_contract()
	_catalogue()
	await _effects(world)
	await _loops(world)
	await _music()
	await _ambience()
	await _wind_test()
	await _pause()
	await _stress()
	# Libération propre : le mélangeur a besoin de quelques images pour rendre les lectures en cours.
	world.queue_free()
	sound.get_parent().remove_child(sound)
	sound.free()
	await create_timer(0.4).timeout
	print("Son : %d contrôles, %d échec(s), %d sons au catalogue" % [checks, fails, Cat.SOUNDS.size()])
	quit(1 if fails > 0 else 0)


func _contract() -> void:
	var methods := {}
	for m in sound.get_method_list():
		methods[m.name] = m.args.size()
	for k: String in CONTRACT:
		ok(methods.get(k, -1) == CONTRACT[k], "contrat : %s/%d" % [k, CONTRACT[k]])
	for b in ["Musique", "Effets", "Ambiance", "Interface"]:
		ok(AudioServer.get_bus_index(b) >= 0, "bus " + b)
	ok(AudioServer.get_bus_effect_count(0) >= 1, "limiteur sur Master")


func _catalogue() -> void:
	for id: StringName in Cat.SOUNDS:
		var s: Array = Cat.SOUNDS[id]
		ok(Cat.REACH_TABLE.has(s[Cat.REACH]), "portée de %s" % id)
		ok(AudioServer.get_bus_index(s[Cat.BUS]) >= 0, "bus de %s" % id)
		for path in Cat.paths(id):
			var st := load(path) as AudioStream if ResourceLoader.exists(path) else null
			ok(st != null, "fichier " + path)
			if st == null:
				continue
			ok(st.get_length() > 0.03, "durée de " + path)
			if st is AudioStreamOggVorbis:
				ok((st as AudioStreamOggVorbis).loop == bool(s[Cat.LOOP]), "drapeau de boucle de " + path)
			elif st is AudioStreamWAV:
				ok((st as AudioStreamWAV).format == AudioStreamWAV.FORMAT_QOA, "compression QOA de " + path)
				ok((st as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED, "impact bouclé " + path)
	for a: StringName in Cat.ALIAS:
		ok(Cat.SOUNDS.has(Cat.ALIAS[a]), "alias %s vers %s" % [a, Cat.ALIAS[a]])
	for surf in ["asphalte", "beton", "herbe", "metal", "bois", "sable", "eau", "verre", "gravier"]:
		for p in ["pas_", "course_", "saut_"]:
			ok(Cat.SOUNDS.has(StringName(p + surf)), "surface %s%s" % [p, surf])
	# Tout identifiant annoncé dans la documentation doit exister.
	var doc := FileAccess.get_file_as_string("res://docs/audio.md")
	ok(doc != "", "docs/audio.md lisible")
	var re := RegEx.create_from_string("`([a-z]+(?:_[a-z]+)*)`")
	var known := {}
	for m in RegEx.create_from_string("`([a-z_]+)` × (\\d+)").search_all(doc.get_slice("## Alias", 0)):
		var k := StringName(m.get_string(1))
		if Cat.SOUNDS.has(k):
			ok(int(Cat.SOUNDS[k][Cat.N]) == int(m.get_string(2)), "nombre de variantes annoncé pour %s" % k)
	for m in re.search_all(doc.get_slice("## Alias", 0).get_slice("## Déplacements", 1)):
		var id := StringName(m.get_string(1))
		known[id] = true
		if String(id).contains("_") and not String(id).ends_with("_"):
			ok(Cat.SOUNDS.has(id), "id documenté %s" % id)
	for id: StringName in Cat.SOUNDS:
		var s := String(id)
		if not (s.begins_with("pas_") or s.begins_with("course_") or s.begins_with("saut_") or s.begins_with("vol_vent_")):
			ok(known.has(id), "id %s absent de la documentation" % id)
	var length := -1.0
	for l: StringName in sound.LAYERS:
		var m := load("res://audio/musique/noctis_%s.ogg" % l) as AudioStream
		ok(m != null, "couche " + l)
		if m:
			if length < 0.0:
				length = m.get_length()
			ok(absf(m.get_length() - length) < 0.0005, "couche %s de même durée" % l)
			ok(absf(fposmod(m.get_length() / sound.BAR + 0.5, 1.0) - 0.5) < 0.001, "couche %s : nombre entier de mesures" % l)
	for n in ["menu", "triomphe", "accent"]:
		ok(ResourceLoader.exists("res://audio/musique/noctis_%s.ogg" % n), "musique " + n)


func _effects(_world: Node3D) -> void:
	sound.at(&"coup_chair", Vector3(2, 0, 0))
	ok(voices(&"coup_chair") == 1, "un effet joue")
	sound.at(&"punch", Vector3(2, 0, 0))
	await wait(0.06)
	sound.at(&"identifiant_qui_n_existe_pas", Vector3.ZERO)
	sound.at(&"identifiant_qui_n_existe_pas", Vector3.ZERO)
	sound.ui(&"encore_un_inconnu")
	ok(sound._warned.has(&"identifiant_qui_n_existe_pas"), "avertissement d'inconnu mémorisé")
	sound.at(&"coup_chair", Vector3(NAN, 0, 0))
	# Trop loin : aucune voix dépensée.
	var before := voices(&"verre_bris")
	sound.at(&"verre_bris", Vector3(4000, 0, 0))
	ok(voices(&"verre_bris") == before, "un son hors de portée ne prend pas de voix")
	sound.at(&"explosion_proche", Vector3(300, 0, 0))
	ok(voices(&"explosion_lointaine") == 1 and voices(&"explosion_proche") == 0, "explosion éloignée remplacée par le grondement")
	# Anti-répétition.
	var last := -1
	var repeat := 0
	var seen := {}
	for i in 400:
		var v: int = sound._pick(&"coup_chair", 6)
		repeat += int(v == last)
		last = v
		seen[v] = true
		ok(v >= 0 and v < 6, "variante valide") if v < 0 or v > 5 else null
	ok(repeat == 0, "jamais deux fois la même variante de suite (%d)" % repeat)
	ok(seen.size() == 6, "toutes les variantes servent")
	sound.ui(&"ui_valide")
	var any := false
	for p in sound._ui:
		any = any or p.playing
	ok(any, "l'interface sonne")
	sound.step(&"beton", Vector3(1, 0, 0), 6.0, true)
	ok(voices(&"course_beton") == 1 and voices(&"pas_armure") == 1, "pas de course en armure : deux couches")
	sound.step(&"moquette_inconnue", Vector3(1, 0, 0), 1.2, false)
	ok(voices(&"pas_asphalte") == 1, "surface inconnue : on marche quand même")
	# Une boucle lancée par erreur avec at() s'éteint seule.
	sound.at(&"feu_boucle", Vector3(3, 0, 0))
	ok(voices(&"feu_boucle") == 1, "boucle par at()")
	await wait(3.6)
	ok(voices(&"feu_boucle") == 0, "boucle par at() éteinte d'elle-même")


func _loops(world: Node3D) -> void:
	var p: AudioStreamPlayer3D = sound.loop(&"solaire_boucle", world, -3.0)
	ok(p != null and p.playing and p.get_parent() == world, "boucle attachée et active")
	var q: AudioStreamPlayer3D = sound.loop(&"boucle_inconnue", world)
	ok(q != null and not q.playing, "boucle inconnue : lecteur muet mais valide")
	q.queue_free()
	var orphan := Node3D.new()
	var r: AudioStreamPlayer3D = sound.loop(&"drone_boucle", orphan)
	ok(r != null, "parent hors de l'arbre accepté")
	orphan.free()
	sound.fade_free(p, 0.1)
	await wait(0.3)
	ok(not is_instance_valid(p), "fade_free libère")
	sound.fade_free(null)


func _music() -> void:
	sound.music(&"etat_inconnu")
	sound.music(&"calme")
	await wait(1.5)
	ok(sound._music.playing, "la musique calme joue")
	ok(layer(&"theme") > -20.0 and layer(&"percussions") <= -55.0, "calme : thème audible, percussions muettes (%.0f, %.0f)" % [layer(&"theme"), layer(&"percussions")])
	var t0: float = sound._music.get_playback_position()
	sound.music(&"combat")
	await wait(2.6)
	ok(sound._state == &"combat", "combat appliqué")
	ok(layer(&"percussions") > -6.0 and layer(&"ostinato") > -6.0, "combat : percussions et ostinato présents")
	ok(sound._music.get_playback_position() > t0, "la bascule ne redémarre pas la musique")
	sound.music(&"boss")
	await wait(2.6)
	ok(layer(&"boss") > -6.0, "couche de boss")
	sound.music(&"calme")
	await wait(6.5)
	ok(layer(&"boss") < -30.0 and layer(&"theme") > -10.0, "retour au calme progressif (%.0f, %.0f)" % [layer(&"boss"), layer(&"theme")])
	sound.music(&"triomphe")
	await wait(0.4)
	ok(sound._solo.playing, "triomphe")
	sound.music(&"menu")
	await wait(1.0)
	ok(sound._solo.playing and sound._solo_id == &"menu", "menu")
	sound.music(&"silence")
	await wait(3.5)
	ok(not sound._solo.playing and not sound._music.playing, "silence : plus aucun lecteur musical actif")
	sound.music(&"calme")
	await wait(0.3)
	ok(sound._music.playing, "reprise après silence")
	sound.duck(8.0, 0.1)
	await wait(0.15)
	ok(sound._duck > 4.0, "la musique s'efface sous un choc (%.1f dB)" % sound._duck)
	await wait(2.5)
	ok(sound._duck < 0.7, "puis remonte (%.1f dB)" % sound._duck)
	sound.set_volume(&"Musique", 0.5)
	await wait(0.1)
	ok(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Musique")) + 6.0 - sound.MUSIC_TRIM) < 1.0, "volume Musique")
	sound.set_volume(&"Effets", 0.0)
	ok(AudioServer.is_bus_mute(AudioServer.get_bus_index("Effets")), "volume nul coupe le bus")
	sound.set_volume(&"Effets", 1.0)
	sound.set_volume(&"Musique", 1.0)
	ok(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Effets")), "bus rétabli")
	sound.set_volume(&"Inconnu", 1.0)


func _ambience() -> void:
	# Le préchargement de fond doit aller au bout sans qu'on l'attende.
	var guard := Time.get_ticks_msec() + 60000
	while sound.ready_ratio() < 1.0 and Time.get_ticks_msec() < guard:
		await process_frame
	ok(sound.ready_ratio() >= 1.0, "préchargement complet")
	sound.ambience({"hour": 12.0, "altitude": 2.0, "district": "Vieux-Port", "rain": 0.0})
	await wait(1.5)
	ok(sound._beds[&"ville_jour_boucle"].playing, "rumeur de jour")
	ok(sound._beds[&"mer_boucle"].playing and sound._beds[&"port_boucle"].playing, "quartier du port : mer et quai")
	ok(not sound._beds[&"grillons_boucle"].playing and not sound._beds[&"pluie_boucle"].playing, "ni insectes ni pluie à midi par beau temps")
	sound.ambience({hour = 23.0, altitude = 300.0, district = "Centre", rain = true})
	ok(sound._bed_goal[&"ville_jour_boucle"] < -40.0, "la rue de jour disparaît la nuit en altitude")
	ok(sound._bed_goal[&"ville_haute_boucle"] > -12.0, "rumeur des toits")
	ok(sound._bed_goal[&"pluie_boucle"] > -12.0, "pluie booléenne acceptée")
	sound.ambience({})
	sound.ambience_off()
	await wait(4.5)
	var left := 0
	for b in sound._beds.values():
		left += int(b.playing)
	ok(left == 0, "ambiance coupée (%d lits restants)" % left)


func _wind_test() -> void:
	# Accélération franche puis arrêt : on mesure le plus grand saut de niveau audible entre deux images.
	var jump := 0.0
	var last := [-60.0, -60.0, -60.0]
	var t := 0.0
	var prev := Time.get_ticks_msec()
	while t < 2.5:
		sound.wind(180.0 if t < 1.6 else 0.0)
		await process_frame
		var now := Time.get_ticks_msec()
		var dt := maxf(0.001, (now - prev) / 1000.0)
		prev = now
		t += dt
		for i in 3:
			var v: float = sound._winds[i].volume_db
			if v > -34.0 and last[i] > -34.0:
				jump = maxf(jump, absf(v - last[i]) / maxf(dt, 0.016))
			last[i] = v
		if t > 1.4 and t < 1.6:
			ok(sound._winds[0].playing and sound._winds[2].playing, "vent grave et aigu à 180 m/s") if not sound._winds[2].playing else null
	ok(jump < 260.0, "le vent ne saute pas (%.0f dB/s)" % jump)
	await wait(2.5)
	ok(not sound._winds[0].playing and not sound._winds[1].playing and not sound._winds[2].playing, "vent coupé à l'arrêt")
	sound.wind(120.0)
	await wait(4.0)
	ok(sound._wind < 1.0, "vent oublié par l'appelant : il retombe seul")
	sound.wind(NAN)


func _pause() -> void:
	sound.music(&"calme")
	await wait(0.4)
	sound.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ok(AudioServer.is_bus_mute(0) and sound._music.stream_paused, "mise en veille Android")
	sound.at(&"coup_chair", Vector3.ZERO)
	ok(voices() == 0, "aucun effet pendant la veille")
	var pos: float = sound._music.get_playback_position()
	await wait(0.4)
	ok(absf(sound._music.get_playback_position() - pos) < 0.15, "la musique attend à sa place")
	sound.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await wait(0.3)
	ok(not AudioServer.is_bus_mute(0) and not sound._music.stream_paused and sound._music.playing, "réveil Android")


func _stress() -> void:
	# Bagarre générale : 40 appels par image pendant deux secondes.
	var ids: Array = Cat.SOUNDS.keys()
	var most := 0
	var worst := 0
	var total := 0
	var n := 0
	var end := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < end:
		var a := Time.get_ticks_usec()
		for i in 40:
			sound.at(ids.pick_random(), Vector3(randf_range(-60, 60), randf_range(0, 20), randf_range(-60, 60)))
		var b := Time.get_ticks_usec() - a
		worst = maxi(worst, b)
		total += b
		n += 40
		most = maxi(most, voices())
		await process_frame
	ok(most <= 24, "24 voix au plus (%d)" % most)
	ok(most >= 16, "la réserve de voix sert réellement (%d)" % most)
	print("Charge : %d voix au plus, %.0f µs par appel en moyenne, pire image de 40 appels %.1f ms" % [most, float(total) / maxf(n, 1), worst / 1000.0])
	# Un son capital doit toujours trouver une voix.
	sound.at(&"explosion_proche", Vector3(5, 0, 0))
	await wait(0.1)
	sound.at(&"mur_du_son", Vector3(5, 0, 0))
	ok(voices(&"explosion_proche") >= 1 and voices(&"mur_du_son") >= 1, "les sons prioritaires passent en pleine bagarre")
