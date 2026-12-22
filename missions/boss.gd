extends Enemy
## Boss à phases : pouvoirs annoncés, armure à percer avec le bon pouvoir, fenêtre de faiblesse après les grosses attaques, vol si le joueur s'envole.
signal phase_changed(boss: Enemy, phase: int)
signal hint(text: String)

const BOSSES := {
	&"braise": {"nom": "Braise", "looks": [&"braise"], "vie": 780.0, "puissance": 0.6, "vitesse": 6.4, "courage": 99.0, "cadence": 2.0, "xp": 120, "vue": 90.0, "esquive": 0.22, "aplomb": 60.0, "taille": 1.0,
		"coups": [{"action": &"punch_2", "degats": 11.0, "allonge": 1.6, "annonce": 0.4, "force": 5.0}, {"action": &"kick_2", "degats": 14.0, "allonge": 1.9, "annonce": 0.5, "force": 8.0}],
		"phases": [
			{"attaques": {&"boules": 3, &"jet": 2}, "tempo": 1.0},
			{"attaques": {&"jet": 3, &"boules": 2, &"nova": 3}, "tempo": 0.85},
			{"attaques": {&"pluie": 3, &"nova": 3, &"jet": 2, &"boules": 1}, "tempo": 0.65}],
		"faible": {&"nova": 2.6, &"pluie": 1.6}, "armure": 0.0, "perce": [], "repli": &"boules", "ideal": 9.0,
		"astuce": "Elle surchauffe après sa nova. Frappe à ce moment-là."},
	&"givre": {"nom": "Givre", "looks": [&"givre"], "vie": 900.0, "vitesse": 5.2, "courage": 99.0, "cadence": 1.8, "xp": 180, "vue": 90.0, "esquive": 0.1, "aplomb": 80.0, "taille": 1.0,
		"coups": [{"action": &"punch_4", "degats": 15.0, "allonge": 1.7, "annonce": 0.5, "force": 8.0}, {"action": &"ground_slam", "degats": 18.0, "allonge": 2.4, "annonce": 0.9, "force": 11.0, "lourd": true, "zone": 3.6}],
		"phases": [
			{"attaques": {&"pics": 3, &"souffle": 2}, "tempo": 1.0},
			{"attaques": {&"mur": 2, &"souffle": 3, &"pics": 2}, "tempo": 0.9},
			{"attaques": {&"blizzard": 3, &"pics": 3, &"souffle": 2, &"mur": 1}, "tempo": 0.7}],
		"faible": {&"blizzard": 2.4, &"mur": 1.4}, "armure": 90.0, "perce": [&"beam", &"fire"], "repli": &"pics", "ideal": 8.0,
		"astuce": "Sa carapace de glace arrête les poings. Le rayon solaire la fait fondre."},
	&"aiguilleur": {"nom": "L'Aiguilleur", "looks": [&"aiguilleur"], "vie": 950.0, "puissance": 0.75, "vitesse": 6.0, "courage": 99.0, "cadence": 1.6, "xp": 300, "vue": 120.0, "esquive": 0.18, "aplomb": 90.0, "taille": 1.0,
		"coups": [{"action": &"punch_3", "degats": 15.0, "allonge": 1.8, "annonce": 0.45, "force": 8.0}, {"action": &"kick_3", "degats": 19.0, "allonge": 2.0, "annonce": 0.65, "force": 12.0, "lourd": true}],
		"phases": [
			{"attaques": {&"metal": 3, &"drones": 1}, "tempo": 1.0},
			{"attaques": {&"impulsion": 3, &"metal": 2, &"seisme": 2}, "tempo": 0.85},
			{"attaques": {&"seisme": 3, &"impulsion": 3, &"metal": 2, &"drones": 1}, "tempo": 0.62}],
		"faible": {&"seisme": 2.4, &"impulsion": 1.5}, "armure": 120.0, "perce": [&"shock", &"metal", &"throw"], "repli": &"metal", "ideal": 11.0,
		"astuce": "Son champ magnétique dévie les coups. Une onde de choc le brise."},
	# Second face-à-face avec Braise, plus court.
	&"braise_tour": {"nom": "Braise", "base": &"braise", "vie": 620.0, "phases": [
			{"attaques": {&"jet": 3, &"nova": 2, &"boules": 2}, "tempo": 0.8},
			{"attaques": {&"pluie": 3, &"nova": 3, &"jet": 2}, "tempo": 0.62}]},
	# Chef de quai : sans pouvoirs, mais en exosquelette lourd.
	&"contremaitre": {"nom": "Vidal, chef de quai", "looks": [&"voyou_3"], "vie": 1050.0, "vitesse": 5.4, "courage": 99.0, "cadence": 1.15, "xp": 90, "vue": 70.0, "esquive": 0.16, "aplomb": 70.0, "taille": 1.22, "exo": true, "charge": true,
		"coups": [{"action": &"punch_3", "degats": 20.0, "allonge": 2.3, "annonce": 0.48, "force": 10.0, "lourd": true}, {"action": &"ground_slam", "degats": 22.0, "allonge": 2.8, "annonce": 0.75, "force": 11.0, "lourd": true, "zone": 4.2},
			{"action": &"kick_2", "degats": 14.0, "allonge": 2.0, "annonce": 0.5, "force": 8.0}],
		"phases": [{"attaques": {}, "tempo": 1.0}, {"attaques": {}, "tempo": 0.7}], "faible": {}, "armure": 0.0, "perce": [], "repli": &"", "ideal": 4.0,
		"astuce": "Quand il charge, mets un mur derrière toi et écarte-toi."},
}

## Lieu du duel : le boss ne le quitte pas, et y revient d'un bond s'il en est éjecté.
var arena := Vector3.INF
var arena_radius := 34.0
var _leap := -1.0
var _leap_from := Vector3.ZERO
var _leap_to := Vector3.ZERO
var powers: VillainPowers
var phase := 0
var armor := 0.0
var armor_max := 0.0
var weak_left := 0.0
var _casting: StringName = &""
var _sky := false
var _sky_wait := 0.0
var _untouched := 0.0
var _armor_back := 0.0
var _hinted := false
var _shell: MeshInstance3D

func configure(k: StringName, options := {}) -> void:
	kind = k
	spec = BOSSES[k].duplicate(true)
	if spec.has("base"):
		var base: Dictionary = BOSSES[spec.base].duplicate(true)
		base.merge(spec, true)
		kind = spec.base
		spec = base
	display_name = spec.nom
	for o in options: set(o, options[o])
	if look == &"": look = spec.looks[0]
	hostile = &"tous"

func _build() -> void:
	super._build()
	armor_max = spec.armure
	armor = armor_max
	if spec.repli != &"":
		powers = VillainPowers.new()
		add_child(powers)
		powers.setup(self, avatar, kind)
		if &"puissance" in powers: powers.set(&"puissance", float(_diff().degats) * float(spec.get("puissance", 1.0)))
		powers.warn.connect(_on_warn)
	if armor_max > 0.0:
		_shell = MeshInstance3D.new()
		var c := CapsuleMesh.new()
		c.radius = 0.62; c.height = 2.2
		_shell.mesh = c
		_shell.position.y = 1.0
		_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = preload("res://missions/carapace.gdshader")
		m.set_shader_parameter(&"teinte", Color(0.55, 0.85, 1.0) if kind == &"givre" else Color(0.75, 0.7, 1.0))
		_shell.material_override = m
		add_child(_shell)

func phase_count() -> int: return spec.phases.size()

func _on_warn(attack: StringName, point: Vector3, radius: float, delay: float) -> void:
	threat_total = maxf(delay, 0.1)
	threat_left = threat_total
	threat_hard = attack in [&"nova", &"pluie", &"blizzard", &"seisme", &"impulsion"]
	threat.emit(self, delay, threat_hard)
	# Les effets dessinent leur propre zone au sol ; celle-ci ne sert qu'à défaut.
	if Game.missions and not powers.has_method(&"annuler"): Game.missions.warn_ground(point, radius, delay)

func _think(dt: float) -> void:
	_untouched += dt
	if weak_left > 0.0: weak_left -= dt
	if armor_max > 0.0:
		if armor <= 0.0:
			_armor_back -= dt
			if _armor_back <= 0.0: armor = armor_max; Sound.at(&"arcane_ouverture", chest())
		if _shell:
			_shell.visible = armor > 0.0
			(_shell.material_override as ShaderMaterial).set_shader_parameter(&"solidite", armor / armor_max)
	super._think(dt)

func _should_break() -> bool: return false

func _fight(dt: float) -> void:
	if target == null: _brake(dt); return
	var gap := _flat(target.global_position - global_position)
	var dist := gap.length()
	var above := target.global_position.y - global_position.y
	# Prend l'air si le joueur y reste, redescend quand il se pose.
	_sky_wait = _sky_wait + dt if (above > 4.0) != _sky and powers else 0.0
	if _sky_wait > 1.3: _set_sky(not _sky)
	_watch_powers(dist)
	if state != State.FIGHT: return
	if weak_left > 0.0:
		_brake(dt)
		if avatar.current_action() == &"": _play(&"cower_loop")
		return
	if avatar.current_action() == &"cower_loop": avatar.stop_action()
	if _cool <= 0.0:
		var close := dist < 3.4 and absf(above) < 2.0
		if close and (powers == null or randf() < 0.45) or powers == null and not _sky:
			super._fight_close(dt, gap, dist, false)
			return
		if powers and _sees:
			_cast(_choose(dist))
			return
	if _sky: _fly_around(dt, dist)
	elif powers == null: super._fight_close(dt, gap, dist, above > 3.0)
	else:
		var a := atan2(-gap.x, -gap.z) + _side * 0.5
		var goal := target.global_position + Vector3(sin(a), 0, cos(a)) * float(spec.ideal)
		goal.y = global_position.y
		if _t > 4.0: _side = -_side; _t = 0.0
		if _sees: _walk_to(goal, float(spec.vitesse) * 0.75, dt, true)
		else: _walk_to(target.global_position, spec.vitesse, dt)

func _interrupt() -> void:
	if powers and _casting != &"" and powers.has_method(&"annuler"): powers.call(&"annuler")
	super._interrupt()

## Un boss ébranlé retrouve aussitôt son aplomb : impossible de le bloquer dans un coin sans fin.
func _stagger(hit: Hit) -> void:
	super._stagger(hit)
	_poise = spec.aplomb

func _choose(dist: float) -> StringName:
	var pool: Dictionary = spec.phases[phase].attaques
	var total := 0.0
	var w := {}
	for a in pool:
		var k := float(pool[a])
		if a in [&"nova", &"impulsion"] and dist > 7.0: k *= 0.25
		if a in [&"souffle"] and dist > 9.0: k *= 0.3
		if a == &"drones" and _live_drones() > 1: k = 0.0
		if a in [&"seisme", &"mur"] and _sky: k *= 0.15
		w[a] = k
		total += k
	var r := randf() * total
	for a in w:
		r -= w[a]
		if r <= 0.0: return a
	return spec.repli

func _live_drones() -> int:
	return get_tree().get_nodes_in_group(&"ennemis").filter(func(e): return e.kind == &"drone").size()

func _cast(attack: StringName) -> void:
	_casting = attack
	Squad.ask(self)
	threat_total = 0.8
	threat_left = 0.8
	var l := powers.cast(attack, target.global_position)
	_go(State.SCRIPT, maxf(l, 0.9))

func _strike_tick(dt: float) -> void: super._strike_tick(dt)

func _physics_process(dt: float) -> void:
	if _leap >= 0.0: _leaping(dt); return
	if arena.is_finite() and not out and state not in [State.DOWN, State.HELD] and avatar.mode != Avatar.Mode.RAGDOLL:
		var away := _flat(global_position - arena).length()
		if global_position.y < arena.y - 5.0 or away > arena_radius * 1.6: _leap_back(); return
	# L'incantation bloque le pas mais reste vulnérable, contrairement à une cinématique.
	if state == State.SCRIPT and _casting != &"" and not blind:
		if target: _turn(target.global_position - global_position, 3.5, dt)
		if _sky: velocity = velocity.move_toward(Vector3.ZERO, 20.0 * dt)
		if _t >= _length:
			var w: float = spec.faible.get(_casting, 0.0)
			_casting = &""
			_go(State.FIGHT)
			Squad.release(self)
			_cool = float(spec.cadence) * float(spec.phases[phase].tempo) * float(_diff().cadence) * randf_range(0.8, 1.2)
			if w > 0.0:
				weak_left = w
				_poise = 0.0
				if not _hinted: _hinted = true; hint.emit(spec.astuce)
	super._physics_process(dt)

func _finish_attack() -> void:
	super._finish_attack()
	_cool *= float(spec.phases[phase].tempo)

func _set_sky(on: bool) -> void:
	_sky = on
	_sky_wait = 0.0
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING if on else CharacterBody3D.MOTION_MODE_GROUNDED
	if on:
		_play(&"takeoff")
		Sound.at(&"decollage", global_position)
	elif Game.fx: Game.fx.impact(&"landing", Terrain.ground(global_position), Vector3.UP, 0.6)

func _fly_around(dt: float, _dist: float) -> void:
	var a := atan2(global_position.x - target.global_position.x, global_position.z - target.global_position.z) + _side * 0.5
	var goal := target.global_position + Vector3(sin(a), 0.12, cos(a)) * (float(spec.ideal) + 2.0)
	var d := goal - global_position
	if d.length() > 1.0 and not Terrain.sees(global_position + Vector3.UP, global_position + Vector3.UP + d.limit_length(4.0), 1): d = Vector3.UP * 8.0 + d * 0.3
	velocity = velocity.move_toward((d * 1.4).limit_length(24.0), 34.0 * dt)
	_turn(target.global_position - global_position, 7.0, dt)

func _leap_back() -> void:
	_interrupt()
	_set_sky(false)
	_leap = 0.0
	_leap_from = global_position
	var side := _flat(global_position - arena)
	_leap_to = Terrain.ground(arena + (side.normalized() if side.length() > 0.1 else Vector3.BACK) * arena_radius * 0.45 + Vector3.UP * 1.5)
	velocity = Vector3.ZERO
	_play(&"takeoff")
	Sound.at(&"decollage", global_position)
	if Game.fx: Game.fx.impact(&"landing", global_position, Vector3.UP, 0.8)

func _leaping(dt: float) -> void:
	var length := clampf(_leap_from.distance_to(_leap_to) / 45.0, 0.7, 2.4)
	_leap += dt / length
	var u := smoothstep(0.0, 1.0, _leap)
	var next := _leap_from.lerp(_leap_to, u) + Vector3.UP * sin(u * PI) * 7.0
	# Il longe l'extérieur du bâtiment en montant, puis passe par-dessus le bord.
	if _leap_to.y - _leap_from.y > 8.0:
		var rise := clampf(u * 1.5, 0.0, 1.0)
		var over := clampf((u - 0.55) / 0.45, 0.0, 1.0)
		next = _leap_from.lerp(_leap_to, over * over * (3.0 - 2.0 * over))
		next.y = lerpf(_leap_from.y, _leap_to.y + 6.0, rise) if u < 0.7 else lerpf(_leap_to.y + 6.0, _leap_to.y, smoothstep(0.7, 1.0, u))
	velocity = (next - global_position) / maxf(dt, 0.001)
	global_position = next
	if target: _turn(target.global_position - global_position, 6.0, dt)
	avatar.rotation.y = _heading
	avatar.move_velocity = velocity.limit_length(30.0)
	avatar.mode = Avatar.Mode.FLY
	if _leap < 1.0: return
	_leap = -1.0
	velocity = Vector3.ZERO
	avatar.mode = Avatar.Mode.GROUND
	_play(&"land_heavy")
	Sound.at(&"atterrissage_lourd", global_position)
	if Game.fx: Game.fx.impact(&"landing", global_position, Vector3.UP, 1.1)
	_go(State.FIGHT)

func _move_body(dt: float) -> void:
	# Au bord de l'arène, la vitesse vers l'extérieur s'éteint.
	if arena.is_finite() and state != State.DOWN:
		var off := _flat(global_position - arena)
		if off.length() > arena_radius:
			var n := off.normalized()
			var push := velocity.dot(n)
			if push > -2.0: velocity -= n * (push + 2.0)
	if _sky and state != State.DOWN: move_and_slide()
	else: super._move_body(dt)

func _drive_avatar(dt: float) -> void:
	super._drive_avatar(dt)
	if avatar.mode != Avatar.Mode.RAGDOLL and _sky: avatar.mode = Avatar.Mode.FLY

func take_hit(hit: Hit) -> void:
	if _leap >= 0.0: return
	if out or blind: return
	_untouched = 0.0
	if armor > 0.0:
		var pierces: bool = hit.kind in spec.perce
		armor -= hit.amount * (2.6 if pierces else (0.35 if hit.heavy else 0.14))
		hit.amount *= 0.3 if pierces else 0.15
		if not pierces and not _hinted: _hinted = true; hint.emit(spec.astuce)
		if armor <= 0.0:
			_armor_back = 13.0 if phase < 2 else 10.0
			if Game.fx: Game.fx.impact(&"ice" if kind == &"givre" else &"glass", chest(), Vector3.UP, 2.0)
			Sound.at(&"glace_bris", chest())
			weak_left = maxf(weak_left, 1.8)
			_poise = 0.0
		elif Game.fx: Game.fx.impact(&"ice" if kind == &"givre" else &"metal", hit.point, -hit.direction, 0.6)
	elif weak_left > 0.0: hit.amount *= 1.55
	var floor_health := 0.0
	var next := phase + 1
	if next < phase_count(): floor_health = max_health * (1.0 - float(next) / phase_count())
	if hit.source == Game.player and Game.missions and hit.kind in [&"beam", &"shock", &"throw", &"metal"] and Game.missions.progress.has(&"resonance"): hit.amount *= 1.25
	health -= hit.amount
	hurt.emit(self, hit)
	if not alerted: alert(hit.point)
	_since_seen = 0.0
	if next < phase_count() and health <= floor_health:
		health = floor_health
		_next_phase()
		return
	if health <= 0.0: _defeat(hit); return
	_poise -= hit.amount + hit.force * 0.5
	if _poise > 0.0 or state in [State.DOWN, State.RISE]: return
	if hit.heavy and state != State.SCRIPT and not _sky and weak_left <= 0.0:
		_knock(hit)
	elif _casting == &"" or hit.heavy or hit.kind == &"shock":
		_interrupt()
		_casting = &""
		_stagger(hit)

func _next_phase() -> void:
	phase += 1
	_interrupt()
	_casting = &""
	weak_left = 0.0
	armor = armor_max
	_poise = spec.aplomb
	_play(&"taunt")
	blind = true
	_go(State.SCRIPT)
	phase_changed.emit(self, phase)
	if Game.fx:
		Game.fx.impact(&"shock", chest(), Vector3.UP, 1.6)
		Game.fx.slowmo.emit(0.35, 0.5)
	get_tree().create_timer(1.9, false).timeout.connect(func() -> void:
		if is_instance_valid(self) and not out:
			blind = false
			_cool = 0.3
			_go(State.FIGHT))

## Un boss ne finit pas en pantin : il tombe à genoux et l'histoire décide.
func _defeat(_hit: Hit) -> void:
	health = 0.0
	_interrupt()
	_casting = &""
	if _sky: _set_sky(false)
	armor = 0.0
	if _shell: _shell.visible = false
	_play(&"cower_loop")
	out = true
	remove_from_group(&"combatants")
	remove_from_group(&"ennemis")
	Squad.release(self)
	if Game.fx: Game.fx.slowmo.emit(0.18, 0.9)
	state = State.OUT
	if Game.missions: Game.missions.on_foe_down(self, &"ko")
	finished.emit(self, &"ko")

func _tick_out(dt: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 20.0 * dt)
	velocity.z = move_toward(velocity.z, 0.0, 20.0 * dt)
	velocity.y = -1.0 if is_on_floor() else maxf(velocity.y - GRAVITY * dt, -40.0)
	move_and_slide()
	avatar.move_velocity = Vector3.ZERO
	avatar.mode = Avatar.Mode.GROUND
	avatar.rotation.y = _heading
	Gear.follow(self)
