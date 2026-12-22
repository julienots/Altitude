extends RefCounted
## Les briques des missions. Chaque étape sait commencer, avancer, s'arrêter proprement et décrire l'objectif.

static func make(t: StringName) -> Base:
	match t:
		&"aller": return Aller.new()
		&"dire": return Dire.new()
		&"scene": return Scene.new()
		&"agir": return Agir.new()
		&"combat": return Combat.new()
		&"boss": return Boss.new()
		&"porter": return Porter.new()
		&"anneaux": return Anneaux.new()
		&"poursuite": return Poursuite.new()
		&"suivre": return Suivre.new()
		&"infiltrer": return Infiltrer.new()
		&"soutenir": return Soutenir.new()
		&"detruire": return Detruire.new()
		&"eteindre": return Eteindre.new()
		&"defendre": return Defendre.new()
		&"tenue": return Tenue.new()
		&"choix": return Choix.new()
		&"attendre": return Attendre.new()
		&"geste": return Geste.new()
		&"code": return Code.new()
	push_error("Étape inconnue : %s" % t)
	return Base.new()

class Base extends RefCounted:
	var run: Node3D          # runner.gd
	var def: Dictionary
	var done := false
	var time := 0.0
	func begin() -> void: done = true
	func tick(_dt: float) -> void: pass
	func end() -> void: pass
	func text() -> String: return def.get("texte", "")
	func count() -> String: return ""
	func m() -> Missions: return run.missions
	func p() -> Player: return Game.player

## Rejoindre un point. en_vol : il faut y passer en volant. a_pied : posé au sol.
class Aller extends Base:
	var goal := Vector3.ZERO
	var radius := 4.0
	func begin() -> void:
		goal = run.at(def.ou)
		goal.y += float(def.get("haut", 0.0))
		radius = def.get("rayon", 4.0)
		m().mark(run, &"but", goal + Vector3.UP * 1.2, def.get("icone", &"but"), def.get("nom", ""))
	func tick(_dt: float) -> void:
		var d := p().global_position - goal
		var near := Vector2(d.x, d.z).length() < radius and absf(d.y) < maxf(radius, 4.0)
		if def.get("a_pied", false) and (p().flying or not p().is_on_floor()): near = false
		if def.get("civil", false) and p().suited: near = false
		if near: done = true
	func text() -> String:
		if def.get("civil", false) and p().suited: return "Retire l'armure"
		return super.text()

## Conversation. Sans « libre », le joueur est arrêté et la caméra cadre ceux qui parlent.
class Dire extends Base:
	var free := false
	func begin() -> void:
		free = def.get("libre", false)
		m().say(def.lignes, true)
		if not free:
			p().freeze(true)
			m().set_cinema(true)
			for l in def.lignes:
				var a: Node3D = run.actor(StringName(l[0]))
				if a:
					a.face(p().global_position)
					p().heading = atan2(-(a.global_position - p().global_position).x, -(a.global_position - p().global_position).z)
			m().line.connect(_frame)
			_frame(def.lignes[0][0], "", 0.0)
	func _frame(who: String, _t: String, _d: float) -> void:
		var a: Node3D = run.actor(StringName(who))
		if a and a.get(&"avatar"):
			if a.avatar.current_action() == &"" and a.avatar.has_action(&"talk_1"): a.avatar.play([&"talk_1", &"talk_2"].pick_random())
			var side := 1.0 if hash(who) % 2 == 0 else -1.0
			m().cinema.play([{"sur": StringName(who), "de": Vector3(0.75 * side, 1.62, -2.0), "a": Vector3(0.66 * side, 1.62, -1.75), "vise": Vector3(0.12 * side, 1.52, 0), "duree": 8.0, "fov": 36.0}], run.frame)
		elif who in ["noe", "noctis"] or a == null:
			if p().avatar and who in ["noe", "noctis"]: p().avatar.play(&"talk_1")
			m().cinema.play([{"sur": &"joueur", "de": Vector3(-0.85, 1.6, -2.3), "a": Vector3(-0.72, 1.6, -2.0), "vise": Vector3(-0.1, 1.5, 0), "duree": 8.0, "fov": 36.0}], run.frame)
	func tick(_dt: float) -> void:
		if not m().talking(): done = true
	func end() -> void:
		if not free:
			if m().line.is_connected(_frame): m().line.disconnect(_frame)
			m().cinema.stop()
			m().set_cinema(false)
			p().freeze(false)

## Cinématique à plans écrits.
class Scene extends Base:
	var length := 0.0
	func begin() -> void:
		p().freeze(true)
		m().set_cinema(true)
		m().cinema.play(def.plans, run.frame)
		for k in def.plans: length += float(k.get("duree", 3.0))
		if def.has("lignes"): m().say(def.lignes, true)
		if def.has("temps_forts"):
			for t in def.temps_forts:
				var cue: Callable = t[1]
				run.stage.get_tree().create_timer(t[0], false).timeout.connect(func() -> void: if not done and is_instance_valid(run): cue.call(run))
	func tick(_dt: float) -> void:
		if time >= length and not m().talking(): done = true
	func end() -> void:
		m().cinema.stop()
		m().set_cinema(false)
		m().hush()
		p().freeze(false)

## Un ou plusieurs points où maintenir le bouton d'action.
class Agir extends Base:
	var left := 0
	var total := 0
	func begin() -> void:
		var i := 0
		for pt in def.points:
			var id := StringName("agir%d" % i)
			var where = pt.ou if pt is Dictionary else pt
			var pos: Vector3 = run.at(where)
			var node: Node3D = run.actor(where) if where is StringName else null
			var label: String = pt.get("label", def.get("label", "Utiliser")) if pt is Dictionary else def.get("label", "Utiliser")
			m().mark(run, id, node if node else pos + Vector3.UP * 1.2, def.get("icone", &"action"), "")
			var call_back: Callable = pt.get("alors", Callable()) if pt is Dictionary else Callable()
			m().offer(run, id, node if node else pos, def.get("rayon", 2.6), label, def.get("duree", 0.0), _did.bind(id, call_back), def.get("geste", &""))
			i += 1
		left = i
		total = i
	func _did(id: StringName, call_back: Callable) -> void:
		m().unmark(run, id)
		m().withdraw(run, id)
		left -= 1
		if call_back.is_valid(): call_back.call(run)
		Sound.ui(&"ui_objectif")
		if left <= 0: done = true
	func count() -> String: return "%d / %d" % [total - left, total] if total > 1 else ""

## Vagues d'adversaires. Chaque entrée : [genre, nombre, lieu ou point, options].
class Combat extends Base:
	var wave := -1
	var wait := 0.0
	var beaten := 0
	var total := 0
	func begin() -> void:
		for w in def.vagues: for g in w: total += int(g[1])
		_next_wave()
	func _next_wave() -> void:
		wave += 1
		if wave >= def.vagues.size(): done = true; return
		if def.has("annonces") and def.annonces.size() > wave and def.annonces[wave]: m().say([def.annonces[wave]])
		for g in def.vagues[wave]:
			for i in int(g[1]):
				var center: Vector3 = run.at(g[2])
				var a := TAU * i / maxi(1, int(g[1])) + wave
				var pos: Vector3 = center if g[0] == &"drone" else run.Terrain.free_spot(center + Vector3(cos(a), 0, sin(a)) * (1.8 if int(g[1]) > 1 else 0.0), 0.5, center.y)
				var o: Dictionary = g[3].duplicate() if g.size() > 3 else {}
				var e: Enemy = run.foe(g[0], pos, o)
				if g[0] == &"drone": e.global_position += Vector3(cos(a), 0, sin(a)) * 2.5
				e.band = &"mission"
				e.finished.connect(_down)
				if def.get("alerte", false) or wave > 0: e.alert.call_deferred(Vector3.INF, false)
		wait = 0.0
	func _down(e: Enemy, _how: StringName) -> void:
		beaten += 1
		m().unmark(run, StringName("e%d" % e.get_instance_id()))
	func tick(dt: float) -> void:
		var alive: Array = run.foes()
		for e in alive: m().mark(run, StringName("e%d" % e.get_instance_id()), e, &"ennemi", "")
		if alive.is_empty():
			wait += dt
			if wait > def.get("pause", 1.2): _next_wave()
	func count() -> String: return "%d / %d" % [beaten, total]

class Boss extends Base:
	var boss: Enemy
	var calm := 0.0
	func begin() -> void:
		boss = load("res://missions/boss.gd").new()
		boss.configure(def.genre, def.get("options", {}))
		var id: StringName = def.get("nom", def.genre)
		boss.position = run.at(def.ou) + Vector3.UP * 0.05
		boss.arena = run.at(def.ou)
		boss.arena_radius = def.get("arene", 34.0)
		if run.actor(id):
			# Le personnage est déjà en scène : le combattant prend exactement sa place.
			boss.position = run.actor(id).global_position
			run.actor(id).queue_free()
		run.put(id, boss)
		boss.face(p().global_position)
		boss.finished.connect(_end)
		boss.hint.connect(func(t: String) -> void: m().tip(t))
		boss.phase_changed.connect(_phase)
		boss.alert.call_deferred(Vector3.INF, false)
		m().boss = boss
		m().mark(run, &"boss", boss, &"ennemi", "")
	func _phase(_b: Enemy, n: int) -> void:
		if def.has("phases") and def.phases.size() >= n and def.phases[n - 1]: m().say([def.phases[n - 1]])
		if def.has("a_la_phase"): def.a_la_phase.call(run, n)
	func _end(_b: Enemy, _how: StringName) -> void:
		m().boss = null
		m().unmark(run, &"boss")
		for e in run.foes(): e.take_hit(Hit.make(9999, &"shock", Vector3.UP, e.global_position, 5.0, null))
	func tick(dt: float) -> void:
		if not is_instance_valid(boss) or boss.out:
			calm += dt
			if calm > 1.6: done = true
	func end() -> void: m().boss = null

## Porter quelqu'un ou quelque chose d'un point à un autre.
class Porter extends Base:
	var carrying: Node3D
	var i := 0
	var saved := 0
	var goal := Vector3.ZERO
	func begin() -> void:
		goal = run.at(def.vers)
		for id in def.qui: _offer(id)
	func _offer(id: StringName) -> void:
		var a: Node3D = run.actor(id)
		if a == null: return
		m().mark(run, id, a, &"civil", "")
		m().offer(run, id, a, 2.6, def.get("label", "Porter"), 0.0, _take.bind(id))
	func _take(id: StringName) -> void:
		carrying = run.actor(id)
		if carrying == null: return
		for k in def.qui: m().unmark(run, k); m().withdraw(run, k)
		carrying.carry(p())
		m().carrying = carrying
		if def.has("pris"): m().say([def.pris[saved % def.pris.size()]])
		m().mark(run, &"depot", goal + Vector3.UP * 1.2, &"abri", "")
		m().offer(run, &"depot", goal, 4.0, "Déposer", 0.0, _drop)
	func _drop() -> void:
		m().unmark(run, &"depot")
		m().withdraw(run, &"depot")
		m().carrying = null
		carrying.drop(run.Terrain.free_spot(goal + Vector3(1.2 * saved - 1.2, 0, 1.0), 0.4, goal.y))
		carrying.rescued = true
		carrying.thank(p())
		carrying = null
		saved += 1
		m().progress.stats.sauves += 1
		Sound.ui(&"ui_objectif")
		if saved >= def.qui.size(): done = true; return
		for id in def.qui:
			if run.actor(id) and not run.actor(id).rescued: _offer(id)
	func end() -> void: m().carrying = null
	func text() -> String: return def.get("texte_porte", "Dépose à l'abri") if carrying else super.text()
	func count() -> String: return "%d / %d" % [saved, def.qui.size()] if def.qui.size() > 1 else ""

## Traverser des anneaux d'air en vol, dans l'ordre.
class Anneaux extends Base:
	const Ring := preload("res://missions/ring.gd")
	var rings: Array = []
	var i := 0
	func begin() -> void:
		var pts: Array = def.points.call(run) if def.points is Callable else def.points
		var list: Array[Vector3] = []
		for q in pts: list.append(run.at(q) if not q is Vector3 else q)
		rings = Ring.course(list, run.stage, def.get("rayon", 5.0))
		_focus()
	func _focus() -> void:
		for k in rings.size(): rings[k].set_rank(k - i)
		if i < rings.size(): m().mark(run, &"anneau", rings[i], &"anneau", "")
		else:
			m().unmark(run, &"anneau")
			done = true
	func tick(_dt: float) -> void:
		if i < rings.size() and rings[i].crossed(p()):
			rings[i].burst()
			Sound.at(&"vol_frolement", rings[i].global_position, 0.0, 1.0 + 0.04 * i)
			i += 1
			_focus()
	func end() -> void:
		for r in rings: if is_instance_valid(r): r.queue_free()
	func count() -> String: return "%d / %d" % [i, rings.size()]

class Poursuite extends Base:
	const Van := preload("res://missions/van.gd")
	var van: Node3D
	var far := 0.0
	var calm := 0.0
	func begin() -> void:
		van = Van.new()
		var a: Vector3 = run.at(def.depart)
		van.route = Van.road(a, run.at(def.arrivee))
		van.health = def.get("vie", 150.0)
		van.top = def.get("vitesse", 17.0)
		van.shooters = def.get("tireurs", true)
		van.position = a
		if van.route.size() > 1:
			var d: Vector3 = van.route[mini(1, van.route.size() - 1)] - a
			van.heading = atan2(-d.x, -d.z)
		run.put(&"fourgon", van)
		m().mark(run, &"fourgon", van, &"ennemi", "")
		m().bar = {"nom": van.display_name, "source": van}
	func tick(dt: float) -> void:
		if not van.active:
			calm += dt
			if calm > 1.5: done = true
			return
		far = far + dt if van.global_position.distance_to(p().global_position) > def.get("distance", 230.0) else 0.0
		if far > 6.0: run.fail(def.get("perdu", "Le fourgon t'a semé."))
	func end() -> void: m().bar = {}

## Filature : garder un piéton à portée sans se faire remarquer.
class Suivre extends Base:
	var npc: Node3D
	var i := 0
	var lost := 0.0
	var heat := 0.0
	var pause := 0.0
	func begin() -> void:
		npc = run.actor(def.qui)
		m().mark(run, &"cible", npc, &"civil", "")
		_go()
	func _go() -> void:
		if i >= def.par.size(): done = true; return
		npc.walk_to(run.at(def.par[i]), def.get("allure", 1.7))
	func tick(dt: float) -> void:
		var d := npc.global_position.distance_to(p().global_position)
		if npc.mode == npc.Mode.STAND:
			pause += dt
			# Il marque un arrêt et se retourne : c'est là qu'il faut se faire oublier.
			if pause < 2.6: npc.face_soft(p().global_position if pause > 0.7 else npc.global_position + Vector3.FORWARD.rotated(Vector3.UP, npc.heading), dt)
			else:
				pause = 0.0
				i += 1
				_go()
				if done: return
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, npc.heading).dot((p().global_position - npc.global_position).normalized())
		var seen := d < 5.0 or (ahead > 0.55 and d < 14.0 and p().speed > 2.0) or (p().speed > 6.5 and d < 13.0)
		if p().suited: seen = d < 40.0
		heat = clampf(heat + (0.55 if seen else -0.3) * dt, 0.0, 1.0)
		m().suspicion = heat
		if heat >= 1.0: run.fail(def.get("vu", "Il t'a repéré.")); return
		lost = lost + dt if d > def.get("max", 45.0) else 0.0
		if lost > 5.0: run.fail(def.get("perdu", "Tu l'as perdu de vue."))
	func text() -> String: return "Rapproche-toi" if lost > 0.5 else ("Garde tes distances" if heat > 0.35 else super.text())
	func end() -> void: m().suspicion = -1.0

## En civil, éviter le regard des gardes et atteindre des points.
class Infiltrer extends Base:
	var guards: Array = []
	var inner: Agir
	func begin() -> void:
		for g in def.gardes:
			var e: Enemy = run.foe(&"soldat", g[0], {"hostile": &"tous", "band": &"gardes"})
			e.spec = e.spec.duplicate(true)
			e.spec.vue = 15.0
			for q in g: e.patrol.append(run.at(q))
			e.spotted.connect(func(_e: Enemy) -> void: if not done: run.fail(def.get("vu", "Un garde t'a repéré.")))
			guards.append(e)
		inner = Agir.new()
		inner.run = run
		inner.def = def
		inner.begin()
	func tick(_dt: float) -> void:
		var worst := 0.0
		for g in guards:
			if is_instance_valid(g):
				worst = maxf(worst, g.awareness)
				m().mark(run, StringName("g%d" % g.get_instance_id()), g, &"garde", "")
		m().suspicion = worst
		if p().suited: run.fail("L'armure déclenche tous les capteurs du bâtiment."); return
		if inner.done: done = true
	func end() -> void:
		m().suspicion = -1.0
		for g in guards: if is_instance_valid(g): g.blind = true
	func count() -> String: return inner.count() if inner else ""
	func text() -> String:
		if m().suspicion > 0.4: return "On te regarde, sors de son champ"
		return super.text()

## Tenir une charge : rester en place, bouton maintenu, pendant que la jauge monte. Relâcher la fait redescendre.
class Soutenir extends Base:
	var hold := 0.0
	var strain := 1.0
	var goal := Vector3.ZERO
	var holding := false
	func begin() -> void:
		goal = run.at(def.ou)
		m().mark(run, &"tenir", goal + Vector3.UP * 1.4, &"action", "")
		m().offer(run, &"tenir", goal, def.get("rayon", 3.0), def.get("label", "Soutenir"), 99999.0, Callable(), &"cast_shield_loop")
		m().bar = {"nom": def.get("jauge", "Évacuation"), "valeur": 0.0}
	func tick(dt: float) -> void:
		holding = m().holding(run, &"tenir")
		if holding:
			hold += dt
			strain = minf(1.0, strain + dt * 0.1)
			if int(hold * 6.0) != int((hold - dt) * 6.0) and Game.fx: Game.fx.debris(goal + Vector3(randf_range(-2, 2), 3.4, randf_range(-2, 2)), Vector3.DOWN, 2, &"beton")
		else:
			if time > 6.0: strain -= dt * float(def.get("chute", 0.14))
			if strain <= 0.0: run.fail(def.get("rate", "Tout s'est effondré.")); return
		var u: float = hold / float(def.duree)
		m().bar = {"nom": def.get("jauge", "Évacuation"), "valeur": u, "danger": 1.0 - strain}
		if def.has("pendant"): def.pendant.call(run, u)
		if u >= 1.0: done = true
	func end() -> void: m().bar = {}
	func text() -> String: return super.text() if holding or time < 4.0 else def.get("relache", "Reprends la charge, vite")

class Detruire extends Base:
	var total := 0
	func begin() -> void:
		total = def.quoi.size()
		for id in def.quoi:
			var a: Node3D = run.actor(id)
			if a: m().mark(run, id, a, &"cible", "")
	func _left() -> int:
		var n := 0
		for id in def.quoi:
			var a: Node3D = run.actor(id)
			if a and not a.gone: n += 1
			else: m().unmark(run, id)
		return n
	func tick(_dt: float) -> void: if _left() == 0: done = true
	func count() -> String: return "%d / %d" % [total - _left(), total] if total > 1 else ""

## Foyers : l'onde de choc les souffle, sinon on les étouffe un par un.
class Eteindre extends Base:
	var total := 0
	func begin() -> void:
		total = def.feux.size()
		if p().powers: p().powers.power_started.connect(_power)
		for id in def.feux:
			var f: Node3D = run.actor(id)
			if f == null: continue
			m().mark(run, id, f, &"feu", "")
			m().offer(run, id, f, 3.4, "Étouffer", 1.1, f.put_out, &"cast_push")
	func _power(k: StringName) -> void:
		if k != &"onde" and k != &"arcane": return
		for id in def.feux:
			var f: Node3D = run.actor(id)
			if f and f.burning and f.global_position.distance_to(p().global_position) < (11.0 if k == &"onde" else 5.0): f.put_out()
	func _left() -> int:
		var n := 0
		for id in def.feux:
			var f: Node3D = run.actor(id)
			if f and f.burning: n += 1
			else:
				m().unmark(run, id)
				m().withdraw(run, id)
		return n
	func tick(_dt: float) -> void: if _left() == 0: done = true
	func end() -> void:
		if p().powers and p().powers.power_started.is_connected(_power): p().powers.power_started.disconnect(_power)
	func count() -> String: return "%d / %d" % [total - _left(), total] if total > 1 else ""

## Vagues d'assaut contre un objet à protéger.
class Defendre extends Combat:
	var ward: Node3D
	func begin() -> void:
		ward = run.actor(def.quoi)
		m().bar = {"nom": def.get("jauge", ward.display_name), "source": ward}
		m().mark(run, &"garde", ward, &"abri", "")
		super.begin()
	func tick(dt: float) -> void:
		for e in run.foes(): if e.quarry == null: e.quarry = ward
		if not is_instance_valid(ward) or ward.gone: run.fail(def.get("perdu", "Il fallait la protéger.")); return
		super.tick(dt)
	func end() -> void: m().bar = {}

class Tenue extends Base:
	func begin() -> void: pass
	func tick(_dt: float) -> void: if p().suited == def.get("armure", true) and not p().transformation.busy: done = true

class Choix extends Base:
	func begin() -> void:
		p().freeze(true)
		m().ask(def.question, def.options, _picked)
	func _picked(id: StringName) -> void:
		m().progress.choices[def.cle] = id
		p().freeze(false)
		done = true
	func end() -> void: p().freeze(false)

class Attendre extends Base:
	func begin() -> void: pass
	func tick(_dt: float) -> void: if time >= def.duree: done = true

## Apprendre un geste : attendre que le joueur appuie (attack, up, boost, onde…). « fois » : nombre de fois.
class Geste extends Base:
	var n := 0
	func begin() -> void: Game.input.pressed.connect(_on)
	func _on(a: StringName) -> void: if a in def.actions: n += 1
	func tick(_dt: float) -> void:
		if def.has("jusqua"): done = def.jusqua.call(run)
		elif n >= def.get("fois", 1): done = true
	func end() -> void: if Game.input.pressed.is_connected(_on): Game.input.pressed.disconnect(_on)
	func count() -> String: return "%d / %d" % [n, def.fois] if def.get("fois", 1) > 1 else ""

class Code extends Base:
	func begin() -> void: pass
	func tick(_dt: float) -> void: if def.f.call(run): done = true
