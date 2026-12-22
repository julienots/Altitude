extends Node
## Son du jeu : effets 2D/3D à voix comptées, ambiance en couches, vent de vol, musique adaptative synchronisée.
## Les fichiers et leurs réglages viennent de audio/catalogue.gd ; la liste commentée est dans docs/audio.md.

const Cat := preload("res://audio/catalogue.gd")
const MUTE := -60.0
const MAX_3D := 24
const MAX_UI := 5
const LOOP_ONCE := 3.0          # durée d'une boucle appelée par erreur avec at()
const LIFT := 5.0               # la spatialisation répartit l'énergie : on rend ce qu'elle retire
const MUSIC_TRIM := -7.0        # la musique accompagne, les coups passent devant
const BURST := 8                # départs par image ; au-delà, seuls les sons importants passent
const FAR_BLAST := 130.0        # au-delà, une explosion devient un grondement

# --------------------------------------------------------------- musique
const BAR := 2.4                # 100 à la noire, quatre temps
const BEAT := 0.6
const LAYERS: Array[StringName] = [&"nappe", &"theme", &"pulse", &"ostinato", &"percussions", &"cuivres", &"boss", &"tension"]
const MIX: Dictionary[StringName, Dictionary] = {
	&"calme": {&"nappe": -3.0, &"theme": 0.0},
	&"tension": {&"nappe": -4.0, &"tension": 0.0, &"pulse": -8.0},
	&"combat": {&"nappe": -8.0, &"pulse": -3.0, &"ostinato": 0.0, &"percussions": 0.0, &"cuivres": -1.0},
	&"boss": {&"pulse": -4.0, &"ostinato": -1.0, &"percussions": 1.0, &"boss": 0.0},
}
const HEAT: Dictionary[StringName, int] = {&"silence": 0, &"menu": 0, &"calme": 1, &"triomphe": 1, &"tension": 2, &"combat": 3, &"boss": 4}

## Sons qui creusent la musique : [dB retirés, tenue en secondes]
const DUCK: Dictionary[StringName, Array] = {
	&"explosion_proche": [7.0, 0.5], &"explosion_voiture": [8.0, 0.6], &"mur_du_son": [8.0, 0.6], &"onde_detonation": [9.0, 0.7], &"eveil": [10.0, 1.6],
	&"transfo_impulsion": [7.0, 0.8], &"transfo_complete": [6.0, 0.6], &"beton_effondrement": [6.0, 1.2], &"seisme": [7.0, 1.4], &"impulsion": [7.0, 0.7],
	&"feu_nova": [7.0, 0.7], &"frappe_sol": [5.0, 0.3], &"voiture_choc": [3.0, 0.2], &"metal_choc": [4.0, 0.25], &"parade_parfaite": [4.0, 0.3], &"ui_mission": [4.0, 0.8],
	&"ui_reussite": [5.0, 1.2], &"ui_echec": [6.0, 1.2],
}

const BEDS: Array[StringName] = [&"ville_jour_boucle", &"ville_nuit_boucle", &"ville_haute_boucle", &"mer_boucle", &"port_boucle", &"oiseaux_boucle", &"grillons_boucle", &"vent_boucle", &"pluie_boucle"]
const WINDS: Array[StringName] = [&"vol_vent_grave_boucle", &"vol_vent_medium_boucle", &"vol_vent_aigu_boucle"]


class Voice:
	var p: AudioStreamPlayer3D
	var id: StringName
	var prio := 0
	var born := 0.0
	var ends := 0.0
	var stop_at := 0.0       # arrêt programmé d'une boucle jouée une seule fois
	var gain := 0.0


var _streams: Dictionary[StringName, Array] = {}
var _bag: Dictionary[StringName, PackedInt32Array] = {}
var _last_variant: Dictionary[StringName, int] = {}
var _last_time: Dictionary[StringName, float] = {}
var _warned: Dictionary[StringName, bool] = {}
var _pending: Array[String] = []          # chemins confiés au chargeur de fond
var _queue: Array[StringName] = []        # sons restant à précharger
var _voices: Array[Voice] = []
var _ui: Array[AudioStreamPlayer] = []
var _rng := RandomNumberGenerator.new()
var _now := 0.0

var _sync: AudioStreamSynchronized
var _music: AudioStreamPlayer
var _solo: AudioStreamPlayer              # menu et triomphe
var _accent: AudioStreamPlayer
var _gain: PackedFloat32Array             # niveau courant de chaque couche, dB
var _goal: PackedFloat32Array
var _rate: PackedFloat32Array             # dB par seconde
var _state: StringName = &"silence"
var _next: StringName = &""               # état demandé, attend la mesure
var _next_wait := 0.0
var _solo_goal := MUTE
var _solo_rate := 40.0
var _solo_id: StringName = &""
var _duck := 0.0
var _duck_goal := 0.0
var _duck_hold := 0.0

var _beds: Dictionary[StringName, AudioStreamPlayer] = {}
var _bed_goal: Dictionary[StringName, float] = {}
var _amb := {"hour": 12.0, "altitude": 0.0, "district": "", "rain": 0.0}
var _amb_on := false
var _spot := 4.0                          # attente avant le prochain détail lointain
var _spots: AudioStreamPlayer3D
var _thunder := 12.0
var _winds: Array[AudioStreamPlayer] = []
var _wind := 0.0
var _wind_goal := 0.0
var _wind_seen := -10.0
var _user: Dictionary[StringName, float] = {}
var _asleep := false
var _frame := -1
var _starts := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	_rng.randomize()
	_make_buses()
	for i in MAX_3D:
		var v := Voice.new()
		v.p = AudioStreamPlayer3D.new()
		v.p.name = "Voix%d" % i
		v.p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		v.p.attenuation_filter_db = -26.0
		v.p.panning_strength = 0.9
		v.p.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(v.p)
		_voices.append(v)
	for i in MAX_UI:
		_ui.append(_player("Interface%d" % i, &"Interface"))
	_music = _player("Musique", &"Musique")
	_solo = _player("MusiqueSeule", &"Musique")
	_accent = _player("MusiqueAccent", &"Musique")
	_solo.volume_db = MUTE
	for w in WINDS:
		var p := _player(String(w), &"Vent")
		p.volume_db = MUTE
		p.process_mode = Node.PROCESS_MODE_PAUSABLE
		_winds.append(p)
	for b in BEDS:
		var p := _player(String(b), &"Ambiance")
		p.volume_db = MUTE
		_beds[b] = p
		_bed_goal[b] = MUTE
	_gain.resize(LAYERS.size())
	_goal.resize(LAYERS.size())
	_rate.resize(LAYERS.size())
	_gain.fill(MUTE)
	_goal.fill(MUTE)
	_rate.fill(20.0)
	# Les sons les plus fréquents d'abord, le reste au fil de l'eau, dans le fil de chargement.
	var ids: Array = Cat.SOUNDS.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return _urgency(a) > _urgency(b))
	_queue.assign(ids)


func _player(n: String, bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = n
	p.bus = bus
	add_child(p)
	return p


func _urgency(id: StringName) -> int:
	var s := String(id)
	if s.begins_with("ui_"):
		return 100
	if s.begins_with("pas_") or s.begins_with("course_") or s.begins_with("coup_") or s.begins_with("saut_") or s.begins_with("vol_"):
		return 90
	return int(Cat.SOUNDS[id][Cat.PRIO]) - (40 if s.ends_with("_boucle") else 0)


# ----------------------------------------------------------------- bus
func _make_buses() -> void:
	# Master : limiteur seul. Effets : compresseur léger et rue (réverbération courte). Le reste reste sec.
	_bus(&"Musique", &"Master")
	_bus(&"Effets", &"Master")
	_bus(&"Ambiance", &"Master")
	_bus(&"Vent", &"Effets")
	_bus(&"Interface", &"Master")
	var fx := AudioServer.get_bus_index(&"Effets")
	if AudioServer.get_bus_effect_count(fx) == 0:
		var c := AudioEffectCompressor.new()
		c.threshold = -4.0
		c.ratio = 2.0
		c.attack_us = 15000.0      # laisse passer l'attaque : c'est elle qui donne le choc
		c.release_ms = 140.0
		c.gain = 1.0
		AudioServer.add_bus_effect(fx, c)
		# Une seule réverbération pour tout le jeu : c'est le traitement le plus coûteux sur téléphone.
		_bus(&"Rue", &"Effets")
		var r := AudioEffectReverb.new()
		r.room_size = 0.42
		r.damping = 0.72
		r.spread = 0.8
		r.predelay_msec = 28.0
		r.predelay_feedback = 0.12
		r.hipass = 0.25
		r.dry = 1.0
		r.wet = 0.09
		AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Rue"), r)
	if AudioServer.get_bus_effect_count(0) == 0:
		var l := AudioEffectHardLimiter.new()
		l.ceiling_db = -0.8
		l.pre_gain_db = 0.0
		l.release = 0.12
		AudioServer.add_bus_effect(0, l)


func _bus(n: StringName, send: StringName) -> void:
	var i := AudioServer.get_bus_index(n)
	if i < 0:
		i = AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, n)
	AudioServer.set_bus_send(i, send)


func set_volume(bus: StringName, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		_warn(bus, "bus audio inconnu")
		return
	var v := clampf(linear, 0.0, 1.5) if is_finite(linear) else 1.0
	_user[bus] = v
	AudioServer.set_bus_mute(i, v < 0.001)
	if bus != &"Musique":       # celui-ci est aussi piloté par l'effacement, voir _process
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))


# --------------------------------------------------------- chargement
func _warn(id: StringName, why := "son inconnu") -> void:
	if not _warned.has(id):
		_warned[id] = true
		push_warning("Sound : %s « %s »" % [why, id])


func _streams_of(id: StringName) -> Array:
	if _streams.has(id):
		return _streams[id]
	var out: Array = []
	for path in Cat.paths(id):
		if ResourceLoader.exists(path, "AudioStream"):
			out.append(_prepare(load(path) as AudioStream, id))
	if out.is_empty():
		_warn(id, "fichier absent pour")
	_streams[id] = out
	return out


func _prepare(s: AudioStream, id: StringName) -> AudioStream:
	if s is AudioStreamOggVorbis and Cat.SOUNDS[id][Cat.LOOP]:
		(s as AudioStreamOggVorbis).loop = true
	return s


## Fait avancer le préchargement : un son demandé au plus par image, récupéré quand le fil de fond a fini.
func _preload_step() -> void:
	if _queue.is_empty():
		return
	var id := _queue[0]
	if _streams.has(id):
		_queue.pop_front()
		_pending.clear()
		return
	if _pending.is_empty():
		for path in Cat.paths(id):
			if ResourceLoader.exists(path, "AudioStream") and ResourceLoader.load_threaded_request(path, "AudioStream") == OK:
				_pending.append(path)
		if _pending.is_empty():
			_queue.pop_front()
		return
	for path in _pending:
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
	var out: Array = []
	for path in _pending:
		var s := ResourceLoader.load_threaded_get(path) as AudioStream
		if s:
			out.append(_prepare(s, id))
	if not out.is_empty():
		_streams[id] = out
	_pending.clear()
	_queue.pop_front()


## Vrai quand tout est en mémoire (écran de chargement).
func ready_ratio() -> float:
	return 1.0 - float(_queue.size()) / maxf(1.0, Cat.SOUNDS.size())


## Tirage sans remise : toutes les variantes passent avant qu'une revienne, et jamais deux fois la même de suite.
func _pick(id: StringName, count: int) -> int:
	if count <= 1:
		return 0
	var bag: PackedInt32Array = _bag.get(id, PackedInt32Array())
	if bag.is_empty():
		for i in count:
			bag.append(i)
	var k := _rng.randi_range(0, bag.size() - 1)
	if bag[k] == _last_variant.get(id, -1) and bag.size() > 1:
		k = (k + 1) % bag.size()
	var v := bag[k]
	if v == _last_variant.get(id, -1):
		v = (v + 1) % count
	else:
		bag.remove_at(k)
	_bag[id] = bag
	_last_variant[id] = v
	return v


func _resolve(id: StringName) -> StringName:
	var r: StringName = Cat.resolve(id)
	if r == &"":
		_warn(id)
	return r


# ------------------------------------------------------------- effets 3D
func _ear() -> Vector3:
	var vp := get_viewport()
	var l := vp.get_audio_listener_3d() if vp else null
	if l:
		return l.global_position
	var c := vp.get_camera_3d() if vp else null
	return c.global_position if c else Vector3.INF


func at(id: StringName, position: Vector3, db := 0.0, pitch := 1.0) -> void:
	if _asleep or not position.is_finite():
		return
	id = _resolve(id)
	if id == &"":
		return
	var ear := _ear()
	var dist := ear.distance_to(position) if ear.is_finite() else 0.0
	if id == &"explosion_proche" and dist > FAR_BLAST:
		id = &"explosion_lointaine"
	elif id == &"pistolet_tir" and dist > FAR_BLAST:
		id = &"pistolet_lointain"
	var s: Array = Cat.SOUNDS[id]
	var reach: Array = Cat.REACH_TABLE[s[Cat.REACH]]
	if dist > float(reach[1]):
		return
	if _now - _last_time.get(id, -10.0) < float(s[Cat.GAP]):
		return
	if not db > MUTE:
		return
	var f := Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_starts = 0
	if _starts >= BURST and int(s[Cat.PRIO]) < 75:
		return
	var list := _streams_of(id)
	if list.is_empty():
		return
	var gain := float(s[Cat.DB]) + db + _rng.randf_range(-1.0, 1.0) * float(s[Cat.VOL])
	var v := _free_voice(id, s, dist, gain)
	if v == null:
		return
	_starts += 1
	_last_time[id] = _now
	var p := v.p
	p.stop()
	p.stream = list[_pick(id, list.size())]
	p.pitch_scale = clampf(pitch * (1.0 + _rng.randf_range(-1.0, 1.0) * float(s[Cat.PITCH])), 0.25, 3.0)
	_space(p, reach, dist)
	p.volume_db = gain + LIFT
	p.bus = s[Cat.BUS] if s[Cat.BUS] != &"Effets" else (&"Rue" if dist > 6.0 else &"Effets")
	p.global_position = position
	v.id = id
	v.prio = int(s[Cat.PRIO])
	v.born = _now
	v.gain = gain
	var loops := bool(s[Cat.LOOP])
	v.ends = _now + (LOOP_ONCE if loops else p.stream.get_length() / p.pitch_scale)
	v.stop_at = v.ends if loops else 0.0
	p.play()
	if DUCK.has(id):
		var near := clampf(1.0 - dist / float(reach[1]) * 2.0, 0.0, 1.0)
		duck(float(DUCK[id][0]) * near, float(DUCK[id][1]))


## L'air mange les aigus avec la distance ; un son proche reste clair.
func _space(p: AudioStreamPlayer3D, reach: Array, dist: float) -> void:
	p.unit_size = reach[0]
	p.max_distance = reach[1]
	p.max_db = 3.0
	p.attenuation_filter_cutoff_hz = lerpf(20500.0, 2200.0, smoothstep(float(reach[2]) * 0.3, float(reach[1]) * 0.8, dist))


## Importance d'une voix : priorité d'abord, puis ce qu'on entend vraiment, puis la fraîcheur.
func _worth(prio: int, dist: float, unit: float, gain: float, age: float) -> float:
	return prio + gain + 20.0 * log(minf(1.0, unit / maxf(dist, 0.5))) / log(10.0) - age * 6.0


func _free_voice(id: StringName, s: Array, dist: float, gain: float) -> Voice:
	var same := 0
	var oldest: Voice = null
	var idle: Voice = null
	var weak: Voice = null
	var weak_worth := INF
	var ear := _ear()
	for v in _voices:
		if not v.p.playing:
			idle = v
			continue
		if v.id == id:
			same += 1
			if oldest == null or v.born < oldest.born:
				oldest = v
		var d := ear.distance_to(v.p.global_position) if ear.is_finite() else 0.0
		var w := _worth(v.prio, d, v.p.unit_size, v.gain, _now - v.born)
		if w < weak_worth:
			weak_worth = w
			weak = v
	if same >= int(s[Cat.VOICES]):
		return oldest
	if idle:
		return idle
	var mine := _worth(int(s[Cat.PRIO]), dist, float(Cat.REACH_TABLE[s[Cat.REACH]][0]), gain, 0.0)
	return weak if mine > weak_worth else null


## Pas : choisit marche ou course, le niveau selon l'allure, et ajoute la mécanique de l'armure.
func step(surface: StringName, position: Vector3, speed := 1.5, armored := false) -> void:
	var run := speed > 3.2
	var db := remap(clampf(speed, 0.8, 9.0), 0.8, 9.0, -5.0, 1.5)
	at(StringName(("course_" if run else "pas_") + String(surface)), position, db)
	if armored:
		at(&"pas_armure", position, db - (2.0 if run else 4.0))


# ---------------------------------------------------------------- boucles
func loop(id: StringName, parent: Node3D, db := 0.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = "Boucle_" + String(id).validate_node_name()
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.attenuation_filter_db = -26.0
	p.panning_strength = 0.9
	p.volume_db = db
	p.bus = &"Effets"
	var r := _resolve(id)
	if r != &"":
		var s: Array = Cat.SOUNDS[r]
		var list := _streams_of(r)
		if not list.is_empty():
			var st: AudioStream = list[_pick(r, list.size())]
			p.stream = st
			p.volume_db = db + float(s[Cat.DB]) + LIFT
			p.bus = s[Cat.BUS]
			_space(p, Cat.REACH_TABLE[s[Cat.REACH]], float(Cat.REACH_TABLE[s[Cat.REACH]][0]))
			p.attenuation_filter_cutoff_hz = 6500.0
	if is_instance_valid(parent):
		parent.add_child(p)
		if p.stream and p.is_inside_tree():
			# Départ au hasard dans la boucle : deux voitures voisines ne battent pas ensemble.
			p.play(_rng.randf() * maxf(0.0, p.stream.get_length() - 0.1) if Cat.SOUNDS[r][Cat.LOOP] else 0.0)
		elif p.stream:
			p.autoplay = true
	return p


## Coupe un lecteur en fondu puis le libère.
func fade_free(p: Node, seconds := 0.25) -> void:
	if not is_instance_valid(p) or p.is_queued_for_deletion():
		return
	if not (p is AudioStreamPlayer3D or p is AudioStreamPlayer) or not p.is_inside_tree() or not p.playing:
		p.queue_free()
		return
	var t := p.create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(p, "volume_db", MUTE, maxf(seconds, 0.02)).set_ease(Tween.EASE_IN)
	t.tween_callback(p.queue_free)


# -------------------------------------------------------------- interface
func ui(id: StringName) -> void:
	if _asleep:
		return
	id = _resolve(id)
	if id == &"":
		return
	var s: Array = Cat.SOUNDS[id]
	if _now - _last_time.get(id, -10.0) < float(s[Cat.GAP]):
		return
	var list := _streams_of(id)
	if list.is_empty():
		return
	_last_time[id] = _now
	var best := _ui[0]
	for p in _ui:
		if not p.playing:
			best = p
			break
		if p.get_playback_position() > best.get_playback_position():
			best = p
	best.stream = list[_pick(id, list.size())]
	best.volume_db = float(s[Cat.DB])
	best.play()
	if DUCK.has(id):
		duck(float(DUCK[id][0]), float(DUCK[id][1]))


# --------------------------------------------------------------- musique
## Efface la musique (et un peu l'ambiance) sous un événement fort.
func duck(db: float, hold := 0.3) -> void:
	if db <= 0.2:
		return
	_duck_goal = maxf(_duck_goal, minf(db, 14.0))
	_duck_hold = maxf(_duck_hold, hold)


func music(state: StringName) -> void:
	if not HEAT.has(state):
		_warn(state, "état musical inconnu")
		return
	if state == (_next if _next != &"" else _state):
		return
	_next = state
	_next_wait = 0.0
	if not _music.playing or state in [&"menu", &"silence", &"triomphe"] or _state in [&"menu", &"silence"]:
		_apply_music()


func music_state() -> StringName:
	return _next if _next != &"" else _state


func _load_music(n: String) -> AudioStream:
	var path := "res://audio/musique/noctis_%s.ogg" % n
	if not ResourceLoader.exists(path, "AudioStream"):
		_warn(StringName(n), "musique absente")
		return null
	return load(path) as AudioStream


func _start_layers() -> void:
	if _sync == null:
		_sync = AudioStreamSynchronized.new()
		_sync.stream_count = LAYERS.size()
		for i in LAYERS.size():
			var s := _load_music(LAYERS[i])
			if s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = true
			_sync.set_sync_stream(i, s)
		_music.stream = _sync
	for i in LAYERS.size():
		_gain[i] = MUTE
		_sync.set_sync_stream_volume(i, MUTE)
	_music.play()


func _apply_music() -> void:
	var from := _state
	var to := _next
	_next = &""
	_state = to
	var rising: bool = HEAT[to] > HEAT[from]
	if to in [&"menu", &"triomphe"]:
		var s := _load_music(to)
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = to == &"menu"
		_solo_id = to
		_solo.stream = s
		_solo.volume_db = MUTE if to == &"menu" else 0.0
		_solo_goal = 0.0
		_solo_rate = 45.0
		if s:
			_solo.play()
	else:
		_solo_goal = MUTE
		_solo_rate = 25.0
	if MIX.has(to):
		if not _music.playing:
			_start_layers()
		if HEAT[to] >= 3 and HEAT[from] < 3:
			var a := _load_music("accent")
			if a and not _accent.playing:
				_accent.stream = a
				_accent.volume_db = -3.0
				_accent.play()
	var want: Dictionary = MIX.get(to, {})
	for i in LAYERS.size():
		_goal[i] = want.get(LAYERS[i], MUTE)
		# Montée franche quand le danger arrive, retombée longue quand il passe.
		var up := _goal[i] > _gain[i]
		_rate[i] = (110.0 if rising else 22.0) if up else (30.0 if rising else 13.0)
		if to == &"triomphe":
			_rate[i] = 90.0


func _music_process(delta: float) -> void:
	if _next != &"" and _music.playing:
		# Bascule sur la mesure ; vers le combat, le temps suivant suffit.
		var grid := BEAT if HEAT[_next] >= 3 and HEAT[_next] > HEAT[_state] else BAR
		var t := _music.get_playback_position() + AudioServer.get_time_since_last_mix() + delta
		_next_wait += delta
		if fposmod(t, grid) < delta * 1.5 or fposmod(t, grid) > grid - 0.02 or _next_wait > grid * 1.5:
			_apply_music()
	elif _next != &"":
		_apply_music()
	if _sync and _music.playing:
		var heard := false
		for i in LAYERS.size():
			if not is_equal_approx(_gain[i], _goal[i]):
				_gain[i] = _glide(_gain[i], _goal[i], _rate[i] * delta)
				_sync.set_sync_stream_volume(i, _gain[i])
			heard = heard or _gain[i] > MUTE + 0.5
		if not heard and not MIX.has(_state) and _next == &"":
			_music.stop()        # rien à entendre : aucune raison de décoder huit pistes
	if _solo.playing:
		_solo.volume_db = _glide(_solo.volume_db, _solo_goal, _solo_rate * delta)
		if _solo_goal <= MUTE and _solo.volume_db <= MUTE + 0.5:
			_solo.stop()
	elif _state == &"triomphe" and _next == &"":
		_next = &"calme"
		_apply_music()
	# Effacement : descente rapide, remontée lente.
	if _duck_hold > 0.0:
		_duck_hold -= delta
	else:
		_duck_goal = 0.0
	_duck = lerpf(_duck, _duck_goal, 1.0 - exp(-delta / (0.03 if _duck_goal > _duck else 0.55)))
	var u: float = _user.get(&"Musique", 1.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Musique"), linear_to_db(maxf(u, 0.001)) + MUSIC_TRIM - _duck)


## Avance en dB, mais traverse vite la zone inaudible (sous −35 dB).
func _glide(from: float, to: float, amount: float) -> float:
	if from < -35.0 and to > from:
		from = -35.0
	elif from < -35.0 and to < from:
		return to
	return move_toward(from, to, amount)


# -------------------------------------------------------------- ambiance
func ambience(state: Dictionary) -> void:
	for k in ["hour", "altitude", "district", "rain"]:
		if state.has(k) and state[k] != null:
			_amb[k] = state[k]
	var rain: Variant = _amb.rain
	_amb.rain = (1.0 if rain else 0.0) if rain is bool else clampf(float(rain), 0.0, 1.0)
	_amb.hour = fposmod(float(_amb.hour), 24.0)
	_amb.altitude = maxf(0.0, float(_amb.altitude))
	_amb.district = String(_amb.district)
	_amb_on = true
	_mix_beds()


## Coupe l'ambiance (menu, intérieur) ; ambience() la relance.
func ambience_off() -> void:
	_amb_on = false
	for b in BEDS:
		_bed_goal[b] = MUTE


## Part des trois caractères de lieu d'après le nom du quartier : mer, port, verdure.
func _place(d: String) -> Vector3:
	var s := d.to_lower()
	var sea := 0.0
	var port := 0.0
	var green := 0.15
	for w in ["port", "quai", "dock", "marina", "chantier naval"]:
		if s.contains(w) and not s.begins_with("port azur"):
			port = 1.0
			sea = maxf(sea, 0.7)
	for w in ["plage", "mer", "corniche", "phare", "littoral", "promenade", "calanque", "cap", "baie", "digue"]:
		if s.contains(w):
			sea = 1.0
	for w in ["parc", "jardin", "colline", "villa", "résiden", "residen", "hauteurs", "forêt", "pin"]:
		if s.contains(w):
			green = 1.0
	return Vector3(sea, port, green)


func _mix_beds() -> void:
	if not _amb_on:
		return
	var h: float = _amb.hour
	var alt: float = _amb.altitude
	var rain: float = _amb.rain
	var day := smoothstep(5.5, 8.0, h) * (1.0 - smoothstep(20.0, 22.5, h))
	var rush := maxf(exp(-pow((h - 8.5) / 1.3, 2.0)), exp(-pow((h - 18.0) / 1.6, 2.0)))
	var street := exp(-alt / 45.0)          # détail de la rue, s'efface en montant
	var high := smoothstep(25.0, 120.0, alt) * exp(-maxf(0.0, alt - 250.0) / 500.0)
	var place := _place(_amb.district)
	var ear := _ear()
	if ear.is_finite() and ear.y < 14.0 and place.x < 0.4:
		place.x = maxf(place.x, 0.15)
	var birds := smoothstep(5.0, 6.5, h) * (1.0 - smoothstep(18.5, 20.5, h)) * (0.6 + 0.4 * exp(-pow((h - 7.0) / 1.8, 2.0)))
	var bugs := maxf(smoothstep(20.5, 22.0, h), 1.0 - smoothstep(4.0, 5.5, h))
	_bed_goal[&"ville_jour_boucle"] = _db(street * day * (0.7 + 0.3 * rush) * (1.0 - 0.45 * place.x))
	_bed_goal[&"ville_nuit_boucle"] = _db(street * (1.0 - day) * (1.0 - 0.3 * place.x))
	_bed_goal[&"ville_haute_boucle"] = _db(high * (0.65 + 0.35 * day))
	_bed_goal[&"mer_boucle"] = _db(place.x * exp(-alt / 90.0))
	_bed_goal[&"port_boucle"] = _db(place.y * exp(-alt / 60.0))
	_bed_goal[&"oiseaux_boucle"] = _db(birds * place.z * street * (1.0 - rain))
	_bed_goal[&"grillons_boucle"] = _db(bugs * (0.25 + 0.75 * place.z) * street * (1.0 - rain))
	_bed_goal[&"vent_boucle"] = _db(0.12 + 0.88 * smoothstep(15.0, 160.0, alt))
	_bed_goal[&"pluie_boucle"] = _db(rain * (0.35 + 0.65 * exp(-alt / 200.0)))


func _db(linear: float) -> float:
	return linear_to_db(linear) if linear > 0.004 else MUTE


func _ambience_process(delta: float) -> void:
	for b in BEDS:
		var p := _beds[b]
		var goal := _bed_goal[b]
		if goal <= MUTE and not p.playing:
			continue
		if not p.playing:
			var list: Array = _streams.get(b, [])
			if list.is_empty():
				# Pas encore préchargé : on le fait passer devant plutôt que de bloquer l'image.
				if _queue.has(b) and _queue[0] != b:
					_queue.erase(b)
					_queue.insert(1, b)
				continue
			p.stream = list[0]
			p.volume_db = MUTE
			p.play(_rng.randf() * maxf(0.0, p.stream.get_length() - 0.1))
		var now := _glide(p.volume_db - float(Cat.SOUNDS[b][Cat.DB]), goal, 14.0 * delta)
		p.volume_db = now + float(Cat.SOUNDS[b][Cat.DB])
		if goal <= MUTE and now <= MUTE + 0.5:
			p.stop()
	if _amb_on and not get_tree().paused:
		_details(delta)


## Détails espacés et placés autour de l'auditeur : ce qui rend une ville vivante sans jamais se répéter en boucle.
func _details(delta: float) -> void:
	_spot -= delta
	_thunder -= delta
	var ear := _ear()
	if not ear.is_finite():
		return
	var rain: float = _amb.rain
	if rain > 0.6 and _thunder <= 0.0:
		_thunder = _rng.randf_range(14.0, 45.0)
		var near := rain > 0.85 and _rng.randf() < 0.35
		at(&"tonnerre" if near else &"tonnerre_lointain", ear + _around(180.0 if near else 380.0, 120.0), 0.0 if near else 8.0)
	if _spot > 0.0:
		return
	_spot = _rng.randf_range(3.5, 11.0)
	var alt: float = _amb.altitude
	var h: float = _amb.hour
	var place := _place(_amb.district)
	var light := h > 6.0 and h < 20.5
	var pick := _rng.randf()
	if (place.x > 0.3 or alt > 40.0) and light and rain < 0.5 and pick < 0.4:
		at(&"mouette", ear + _around(_rng.randf_range(20.0, 60.0), 14.0), -2.0)
	elif place.x > 0.3 and alt < 40.0 and pick < 0.65:
		at(&"ressac", ear + _around(_rng.randf_range(18.0, 45.0), -3.0), -2.0)
	elif place.y > 0.3 and pick > 0.93:
		at(&"corne_brume", ear + _around(260.0, 0.0), 2.0)
	elif place.z > 0.5 and light and rain < 0.4 and pick < 0.8:
		at(&"oiseau", ear + _around(_rng.randf_range(10.0, 30.0), 6.0))
	elif not light and alt < 60.0 and pick < 0.3:
		at(&"chien", ear + _around(_rng.randf_range(60.0, 130.0), 0.0), 2.0)
	elif alt < 90.0 and pick < 0.62:
		at(&"voiture_klaxon", ear + _around(_rng.randf_range(70.0, 150.0), 0.0), -4.0, _rng.randf_range(0.92, 1.08))


func _around(dist: float, up: float) -> Vector3:
	var a := _rng.randf() * TAU
	return Vector3(cos(a) * dist, up, sin(a) * dist)


# ------------------------------------------------------------ vent de vol
func wind(speed: float) -> void:
	_wind_goal = clampf(absf(speed), 0.0, 400.0) if is_finite(speed) else 0.0
	_wind_seen = _now


func _wind_process(delta: float) -> void:
	# Appelant disparu (mort, changement de scène) : le vent retombe de lui-même.
	if _now - _wind_seen > 0.5:
		_wind_goal = 0.0
	# Lissage : l'air a de l'inertie, et le volume ne saute jamais d'une image à l'autre.
	_wind = lerpf(_wind, _wind_goal, 1.0 - exp(-delta / (0.18 if _wind_goal > _wind else 0.35)))
	if _wind < 0.05 and _wind_goal <= 0.0:
		_wind = 0.0
	var v := _wind
	var g := [
		smoothstep(6.0, 70.0, v) * 0.85 + smoothstep(70.0, 220.0, v) * 0.35,
		smoothstep(3.0, 40.0, v) * 0.75 * (1.0 - 0.35 * smoothstep(120.0, 260.0, v)),
		pow(smoothstep(18.0, 130.0, v), 1.3) * 0.8,
	]
	for i in 3:
		var p := _winds[i]
		var goal: float = g[i]
		if goal < 0.002:
			if p.playing:
				p.volume_db = move_toward(p.volume_db, MUTE, 90.0 * delta)
				if p.volume_db <= MUTE + 1.0:
					p.stop()
			continue
		if not p.playing:
			var list: Array = _streams.get(WINDS[i], [])
			if list.is_empty():
				continue
			p.stream = list[0]
			p.volume_db = MUTE
			p.play(_rng.randf() * maxf(0.0, p.stream.get_length() - 0.1))
		var target := linear_to_db(goal) - 2.5
		p.volume_db = target if absf(target - p.volume_db) < 0.02 else _glide(p.volume_db, target, 90.0 * delta)
		p.pitch_scale = 0.8 + 0.5 * clampf(v / 160.0, 0.0, 1.5) * (0.6 + 0.2 * i)


# ------------------------------------------------------------------ cadence
func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	_now += delta
	_preload_step()
	for v in _voices:
		if v.stop_at > 0.0 and v.p.playing:
			var left := v.stop_at - _now
			if left <= 0.0:
				v.p.stop()
				v.stop_at = 0.0
			elif left < 0.8:
				v.p.volume_db = v.gain + LIFT - (1.0 - left / 0.8) * 45.0
	_music_process(delta)
	_ambience_process(delta)
	_wind_process(delta)


## Nombre de voix 3D actives et sons les plus présents (réglage, tests).
func report() -> Dictionary:
	var n := 0
	for v in _voices:
		n += int(v.p.playing)
	return {"voix": n, "etat": _state, "prechargement": ready_ratio(), "vent": _wind, "effacement": _duck}


func _exit_tree() -> void:
	for c in get_children():
		if c is AudioStreamPlayer or c is AudioStreamPlayer3D:
			c.stop()
			c.stream = null
	# Un chargement de fond abandonné en route garderait ses ressources jusqu'à la fin du programme.
	for path in _pending:
		ResourceLoader.load_threaded_get(path)
	_pending.clear()
	_queue.clear()
	_streams.clear()
	_sync = null


# ------------------------------------------------------ pause d'Android
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_sleep(true)
		NOTIFICATION_APPLICATION_RESUMED:
			_sleep(false)


## Écran éteint ou appel : tout se fige à sa position, rien ne repart de travers au retour.
func _sleep(on: bool) -> void:
	if on == _asleep or _music == null:
		return
	_asleep = on
	AudioServer.set_bus_mute(0, on or _user.get(&"Master", 1.0) < 0.001)
	for p: AudioStreamPlayer in [_music, _solo, _accent] + _beds.values() + _winds + _ui:
		p.stream_paused = on
	for v in _voices:
		if on:
			v.p.stop()          # un impact d'il y a dix minutes n'a plus rien à dire
		v.stop_at = 0.0
