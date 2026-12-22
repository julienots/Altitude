extends Node3D
## godot --headless --fixed-fps 60 --script tests/run.gd -- res://tests/fx_test.gd
## Cycles complets de chaque pouvoir et attaque, dégâts, énergie, recharges, fuites, transformation, bouclier.
const AvatarEssai := preload("res://tools/fx/avatar_essai.gd")
var echecs := 0
var controles := 0
var fx: FX
var av: Avatar
var corps: Heros
var p: Powers
var tr: Transformation

class Heros extends CharacterBody3D:
	var damage_factor := 1.5
	var speed_factor := 1.0
	var flying := false
	var powers: Powers
	var recu: Array[Hit] = []
	func _init() -> void:
		add_to_group(&"combatants"); add_to_group(&"player")
		collision_layer = 1 << 2; collision_mask = 1
		_forme(self)
	static func _forme(n: Node3D) -> void:
		var s := CollisionShape3D.new(); var k := CapsuleShape3D.new(); k.radius = 0.34; k.height = 1.84; s.shape = k; s.position.y = 0.92; n.add_child(s)
	func take_hit(h: Hit) -> void:
		if powers and powers.shield_filter(h): return
		recu.append(h)

class Cible extends CharacterBody3D:
	var recu: Array[Hit] = []
	var health := 1000.0
	func _init() -> void:
		add_to_group(&"combatants"); collision_layer = 1 << 3; collision_mask = 1; Heros._forme(self)
	func take_hit(h: Hit) -> void: recu.append(h)

class Caisse extends RigidBody3D:
	var recu: Array[Hit] = []
	var prises := 0
	func _init() -> void:
		add_to_group(&"breakables"); collision_layer = 1 << 5; collision_mask = 1 | 2; mass = 1100.0; freeze = true
		var s := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(1.8, 1.4, 4.2); s.shape = b; s.position.y = 0.7; add_child(s)
	func grab(on: bool) -> void:
		freeze = false; gravity_scale = 0.0 if on else 1.0; prises += int(on)
	func take_hit(h: Hit) -> void: recu.append(h)

func ok(v: bool, quoi: String) -> void:
	controles += 1
	if not v:
		echecs += 1
		printerr("ÉCHEC : ", quoi)

func _ready() -> void:
	_monde()
	await get_tree().physics_frame
	await _transformation()
	await _solaire()
	await _onde()
	await _metal()
	await _arcane()
	await _eveil()
	await _boss()
	await _generiques()
	await _fuites()
	print("fx_test : %d contrôles, %d échec(s)" % [controles, echecs])
	get_tree().quit(echecs)

func _boite(t: Vector3, o: Vector3) -> void:
	var b := StaticBody3D.new(); var s := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = t; s.shape = x; b.add_child(s); b.position = o; add_child(b)

func _monde() -> void:
	_boite(Vector3(200, 1, 200), Vector3(0, -0.5, 0))
	_boite(Vector3(30, 10, 1), Vector3(0, 5, -30))
	fx = FX.new()
	Game.fx = fx
	add_child(fx)
	corps = Heros.new()
	add_child(corps)
	av = AvatarEssai.batir()
	corps.add_child(av)
	tr = Transformation.new()
	corps.add_child(tr)
	tr.setup(av)
	p = Powers.new()
	corps.add_child(p)
	p.setup(corps, av)
	corps.powers = p

func tours(t: float, tic := true, but := Vector3(0, 1.2, -20)) -> void:
	for i in ceili(t * 60.0):
		if tic:
			var o := corps.global_position + Vector3(0.5, 1.9, 2.5)
			p.set_aim(o, (but - o).normalized())
			p.tick(1.0 / 60.0)
			corps.move_and_slide()
		await get_tree().physics_frame

func neuf() -> void:
	p.energy = 100.0
	for k in p.cooldowns: p.cooldowns[k] = 0.0
	corps.recu.clear()
	corps.position = Vector3.ZERO
	corps.velocity = Vector3.ZERO

func _transformation() -> void:
	var finis: Array = []
	tr.finished.connect(func(s): finis.append(s))
	tr.instant(false)
	await tours(0.05, false)
	finis.clear()
	ok(av.suit_progress == 0.0 and av.civil_meshes[0].visible and not av.suit_meshes[0].visible, "civil au départ")
	var avant: Material = av.suit_meshes[0].get_surface_override_material(0)
	tr.toggle(true)
	ok(tr.busy, "transformation en cours")
	await tours(1.0, false)
	ok(av.suit_progress > 0.05 and av.suit_progress < 0.95, "progression intermédiaire")
	ok(av.suit_meshes[0].visible and av.civil_meshes[0].visible, "les deux tenues coexistent pendant le front")
	tr.toggle(false)        # interruption : on repart en arrière depuis le même point
	var g := av.suit_progress
	await tours(0.05, false)
	ok(absf(av.suit_progress - g) < 0.12, "inversion sans saut")
	await tours(2.0, false)
	ok(finis == [false] and not tr.busy and av.suit_progress == 0.0, "retour au civil %s" % [finis])
	ok(av.suit_meshes[0].get_surface_override_material(0) == avant, "matière d'origine rendue")
	finis.clear()
	tr.toggle(true)
	await tours(2.6, false)
	ok(finis == [true] and av.suit_progress == 1.0 and not av.civil_meshes[0].visible, "armure complète %s" % [finis])
	finis.clear()
	tr.toggle(false)
	await tours(0.4, false)
	tr.instant(true)        # coupure sèche au milieu
	await tours(0.1, false)
	ok(finis == [true] and not tr.busy and av.suit_progress == 1.0, "instant() coupe proprement")

func _solaire() -> void:
	neuf()
	var c := Cible.new()
	c.position = Vector3(0, 0, -10)
	add_child(c)
	var debut: Array = []; var fin: Array = []
	p.power_started.connect(func(x): debut.append(x)); p.power_ended.connect(func(x): fin.append(x))
	p.press(&"solaire", true)
	ok(p.active == &"solaire" and debut == [&"solaire"], "solaire démarre")
	await tours(1.25, true, Vector3(0.4, 1.2, -10))
	var n := c.recu.size()
	ok(n >= 7 and n <= 11, "un coup par dixième de seconde (%d)" % n)
	ok(n > 0 and is_equal_approx(c.recu[0].amount, 3.2 * 1.5) and c.recu[0].kind == &"beam", "dégâts du rayon")
	ok(p.energy < 85.0, "énergie dépensée (%.1f)" % p.energy)
	p.press(&"solaire", false)
	ok(p.active == &"" and fin == [&"solaire"] and p.cooldowns[&"solaire"] > 0.0 and not fx.rayons[2].visible, "solaire coupé, recharge lancée")
	var e := p.energy
	p.press(&"solaire", true)
	ok(p.active == &"", "refus pendant la recharge")
	await tours(2.0)
	ok(p.energy > e + 8.0, "énergie qui remonte")
	ok(c.recu.size() == n, "plus aucun dégât après la coupure")
	neuf()
	p.press(&"solaire", true)
	await tours(7.0)
	ok(p.active == &"", "coupure à énergie nulle")
	c.free()

func _onde() -> void:
	neuf()
	var l: Array = []
	for i in 6:
		var c := Cible.new()
		c.position = Vector3(cos(i) * (3.0 + i), 0, sin(i) * (3.0 + i))
		add_child(c)
		l.append(c)
	var v := Caisse.new()
	v.position = Vector3(5, 0, -4)
	add_child(v)
	await tours(0.05)
	p.press(&"onde", true)
	p.press(&"onde", true)
	await tours(1.0)
	for i in 6: ok(l[i].recu.size() == 1, "onde : une seule fois sur la cible %d (%d)" % [i, l[i].recu.size()])
	ok(l[0].recu.size() and l[5].recu.size() and l[0].recu[0].amount > l[5].recu[0].amount, "atténuation avec la distance")
	ok(v.recu.size() == 1 and v.global_position.distance_to(Vector3(5, 0, -4)) > 1.0, "la voiture est projetée")
	ok(p.active == &"" and p.cooldowns[&"onde"] > 1.0, "recharge de l'onde")
	# plongeon depuis le vol
	neuf()
	for c in l: c.recu.clear()
	corps.position = Vector3(0, 25, 0)
	corps.flying = true
	p.press(&"onde", true)
	await tours(1.6, true, Vector3(0, 0, -2))
	corps.flying = false
	ok(corps.position.y < 1.5, "plongeon jusqu'au sol (%.1f)" % corps.position.y)
	ok(l[1].recu.size() == 1 and l[1].recu[0].amount > 20.0, "impact du plongeon une seule fois (%d)" % l[1].recu.size())
	for c in l: c.free()
	v.free()

func _metal() -> void:
	neuf()
	var c := Cible.new()
	c.position = Vector3(0, 0, -14)
	add_child(c)
	await tours(0.1)
	p.press(&"metal", true)
	await tours(1.4)
	ok(p._tenus.size() == 5, "cinq pièces arrachées faute de métal (%d)" % p._tenus.size())
	var haut := 0
	for o in p._tenus: haut += int(o.b.global_position.y > 1.0)
	ok(haut >= 3, "les pièces lévitent (%d)" % haut)
	p.press(&"metal", false)
	await tours(1.6)
	ok(c.recu.size() >= 2 and c.recu.size() <= 5, "chaque pièce touche au plus une fois (%d)" % c.recu.size())
	ok(c.recu.size() and c.recu[0].kind == &"throw", "dégâts de projection")
	await tours(12.0)
	var libres := 0
	for b in fx.ferrailles: libres += int(b.libre())
	ok(libres == fx.ferrailles.size(), "ferraille rendue à la réserve (%d)" % libres)
	neuf()
	var v := Caisse.new()
	v.position = Vector3(3.5, 0, -4)
	add_child(v)
	await tours(0.1)
	c.recu.clear()
	p.press(&"metal", true)
	await tours(1.8)
	ok(v.prises == 1 and v.global_position.y > 1.0, "la voiture se soulève (%.1f m)" % v.global_position.y)
	p.press(&"metal", false)
	await tours(2.0)
	ok(v.gravity_scale == 1.0, "la voiture est relâchée")
	c.free()
	v.free()
	await tours(4.0)

func _arcane() -> void:
	neuf()
	var c := Cible.new()
	c.position = Vector3(0, 0, -8)
	add_child(c)
	p.press(&"arcane", true)
	await tours(0.1)
	corps.take_hit(Hit.make(12.0, &"bullet", Vector3.BACK, Vector3(0, 1.2, -0.5), 4.0, c))
	ok(corps.recu.is_empty(), "parade : rien ne passe")
	ok(c.recu.size() == 1 and c.recu[0].amount >= 12.0, "parade : le tir est renvoyé une fois")
	await tours(0.8)
	var e := p.energy
	corps.take_hit(Hit.make(20.0, &"fire", Vector3.BACK, Vector3(0, 1.2, -0.5), 4.0, c))
	ok(corps.recu.is_empty() and c.recu.size() == 1, "bouclier : absorbe sans renvoyer")
	ok(is_equal_approx(p.energy, e - 13.0), "bouclier : coût proportionnel")
	corps.take_hit(Hit.make(900.0, &"explosion", Vector3.BACK, Vector3(0, 1.2, -0.5), 4.0, c))
	ok(p.active == &"" and p.cooldowns[&"arcane"] > 3.0, "bouclier brisé par surcharge")
	corps.take_hit(Hit.make(5.0, &"punch", Vector3.BACK, Vector3(0, 1.2, -0.5), 4.0, c))
	ok(corps.recu.size() == 1, "sans bouclier le coup passe")
	c.free()

func _eveil() -> void:
	neuf()
	p.press(&"eveil", true)
	ok(is_equal_approx(corps.damage_factor, 2.4) and corps.speed_factor > 1.2, "éveil : facteurs accrus")
	p.press(&"arcane", true)
	ok(p.active == &"arcane", "les autres pouvoirs restent utilisables")
	p.press(&"arcane", false)
	await tours(15.3)
	ok(is_equal_approx(corps.damage_factor, 1.5) and is_equal_approx(corps.speed_factor, 1.0), "éveil : facteurs rendus")
	ok(p.eveil_restant == 0.0 and p.cooldowns[&"eveil"] > 25.0, "éveil : fin et recharge")

func _boss() -> void:
	for genre in VillainPowers.ATTAQUES:
		var b := Cible.new()
		b.position = Vector3(0, 0, -7)
		add_child(b)
		var a := AvatarEssai.batir()
		a.rotation.y = PI
		b.add_child(a)
		var v := VillainPowers.new()
		b.add_child(v)
		v.setup(b, a, genre)
		var avis: Array = []
		v.warn.connect(func(n, _q, _r, d): avis.append([n, d]))
		for att in VillainPowers.ATTAQUES[genre]:
			neuf()
			avis.clear()
			if att in [&"nova", &"impulsion", &"seisme"]: corps.position = Vector3(0, 0, -3)
			await tours(0.05)
			var d := v.cast(att, corps.global_position + Vector3.UP)
			ok(d > 0.5, "%s : durée rendue" % att)
			await tours(d + 1.2 if att != &"drones" else 6.0)
			ok(avis.size() > 0 and avis[0][0] == att and avis[0][1] >= 0.35, "%s : prévient avant de frapper" % att)
			var n := corps.recu.size()
			var borne: Array = {&"jet": [3, 9], &"boules": [1, 3], &"nova": [1, 1], &"pluie": [1, 7], &"souffle": [3, 9], &"pics": [1, 1], &"mur": [0, 1], &"blizzard": [1, 10], &"metal": [1, 4], &"drones": [1, 40], &"impulsion": [1, 1], &"seisme": [1, 1]}[att]
			ok(n >= borne[0] and n <= borne[1], "%s : %d coups reçus, attendu %s" % [att, n, borne])
			var issus := corps.recu.all(func(h): return h.source == b)
			ok(issus, "%s : la source des coups est le boss" % att)
			ok(b.recu.is_empty(), "%s : le boss ne se blesse pas" % att)
			if att == &"mur":
				ok(v._murs[0].collision_layer == 1, "le mur bloque")
				v._murs[0].take_hit(Hit.make(100.0, &"beam", Vector3.FORWARD, v._murs[0].global_position, 1.0))
				ok(v._murs[0].libre(), "le mur se brise")
			if att == &"drones":
				var dr = v.drones[0]
				dr.take_hit(Hit.make(50.0, &"beam", Vector3.UP, dr.global_position, 2.0))
				await tours(2.0)
				ok(not dr.actif, "drone abattu")
			v.annuler()
			await tours(0.5)
		# puissance : multiplie les dégâts ; annuler : plus aucun coup ensuite
		var att0: StringName = {&"braise": &"nova", &"givre": &"pics", &"aiguilleur": &"impulsion"}[genre]
		var forts: Array[float] = []
		for f in [1.0, 2.0]:
			neuf()
			corps.position = Vector3(0, 0, -3)
			v.puissance = f
			await tours(0.1)
			await tours(v.cast(att0, corps.global_position + Vector3.UP) + 1.0)
			forts.append(corps.recu[0].amount if corps.recu.size() else 0.0)
		v.puissance = 1.0
		ok(forts[0] > 0.0 and is_equal_approx(forts[1], forts[0] * 2.0), "%s : puissance doublée %s" % [att0, forts])
		neuf()
		corps.position = Vector3(0, 0, -3)
		v.cast(att0, corps.global_position + Vector3.UP)
		await tours(0.1)
		v.annuler()
		await tours(2.0)
		ok(corps.recu.is_empty(), "%s : annulée, ne frappe plus" % att0)
		# esquive : hors de la zone annoncée, rien ne touche
		if genre == &"givre":
			neuf()
			await tours(0.3)
			v.cast(&"pics", Vector3(0, 0, 0))
			corps.position = Vector3(6, 0, 0)
			await tours(1.6)
			ok(corps.recu.is_empty(), "pics esquivés de côté")
		v.annuler()
		await tours(0.3)
		b.free()
		await tours(0.2)

func _generiques() -> void:
	for k in [&"punch", &"beam", &"shock", &"metal", &"fire", &"ice", &"bullet", &"landing", &"glass", &"concrete", &"water", &"inconnu"]: fx.impact(k, Vector3(3, 1, 0), Vector3.UP, 1.0)
	fx.gouttes(Vector3(0, 1, 0), Vector3(0, 0, -20))
	fx.explosion(Vector3(4, 1, 0), 3.0, 1.0)
	fx.crack(Vector3.ZERO, Vector3.UP, 4.0)
	fx.debris(Vector3(0, 1, 5), Vector3.UP, 10, &"metal")
	fx.trace_pneu(Vector3.ZERO, Vector3(1, 0, 0))
	for i in 60:
		fx.speed_effects(av, Vector3(0, 0, -130))
		await get_tree().process_frame
	ok(fx._ruban_force > 0.5 and fx._sonique, "traînées et mur du son")
	for i in 60: fx.speed_effects(av, Vector3.ZERO); await get_tree().process_frame
	ok(fx._ruban_force < 0.05, "traînées éteintes")
	# arrêt net pendant le mur du son : jamais de base construite sur un vecteur nul
	fx._sonique = false
	fx.speed_effects(av, Vector3(0, 0, -130))
	ok(fx._cone.visible, "cône de condensation visible")
	fx.speed_effects(av, Vector3.ZERO)
	ok(fx._cone.global_basis.is_finite() and fx._base_vers(Vector3.ZERO) == Basis.IDENTITY, "vitesse nulle pendant le mur du son")
	for d in [Vector3.UP, Vector3.DOWN, Vector3.FORWARD]: ok(fx._base_vers(d).is_finite() and absf(fx._base_vers(d).determinant()) > 0.9, "base vers %s" % d)
	_brouillard()
	await _qualites()
	await tours(1.0)
	var posee := false
	for d in fx._debris: if not d.freeze and d.position.y < 1.0: posee = true
	ok(posee, "les débris retombent")

func _fuites() -> void:
	tr.instant(true)
	neuf()
	await tours(1.0)
	var orph := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var nds := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var noms: Array[StringName] = [&"solaire", &"onde", &"metal", &"arcane"]
	for i in 200:
		p.energy = 100.0
		for k in p.cooldowns: p.cooldowns[k] = 0.0
		p.press(noms[i % 4], true)
		await tours(0.12)
		p.press(noms[i % 4], false)
		await tours(0.03)
	p.press(&"eveil", true)
	await tours(16.0)
	ok(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orph, "aucun nœud orphelin après 200 activations")
	var n2 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	ok(n2 <= nds, "aucun nœud ajouté (%d -> %d)" % [nds, n2])

## Additif ou prémultiplié : le brouillard du moteur y dessinerait des carrés clairs ; il doit y être coupé.
func _brouillard() -> void:
	for f in DirAccess.get_files_at("res://fx/shaders"):
		if not f.ends_with(".gdshader"): continue
		var code := FileAccess.get_file_as_string("res://fx/shaders/" + f)
		var modes := code.get_slice("render_mode", 1).get_slice(";", 0)
		if modes.contains("blend_add") or modes.contains("premul"): ok(modes.contains("fog_disabled"), "%s : brouillard du moteur coupé" % f)
	var e := Environment.new()
	e.fog_enabled = true
	e.fog_density = 0.02
	var avant := get_world_3d().environment
	get_world_3d().environment = e
	fx._suivre_brume()
	var m: ShaderMaterial = fx.lots[&"fumee"].material_override
	ok(is_equal_approx(m.get_shader_parameter(&"brume_loi").x, 0.02), "les volutes suivent le brouillard de la scène")
	get_world_3d().environment = avant
	fx._suivre_brume()
	ok(m.get_shader_parameter(&"brume_loi").x == 0.0, "brouillard levé")

## Les trois niveaux de qualité : tous les effets passent, et le nombre de particules suit le réglage.
func _qualites() -> void:
	var avant: int = Game.settings.qualite
	var nes: Array[int] = []
	for q in 3:
		Game.settings.qualite = q
		var n := 0
		for l in fx.lots.values(): n -= l.emis
		fx.explosion(Vector3(0, 1, -6), 3.0, 1.0)
		for k in [&"concrete", &"metal", &"ice", &"fire", &"water"]: fx.impact(k, Vector3(2, 0, -4), Vector3.UP, 1.0)
		for l in fx.lots.values(): n += l.emis
		nes.append(n)
		await tours(0.1)
	Game.settings.qualite = avant
	print("particules nées par qualité : ", nes)
	ok(nes[0] < nes[1] and nes[1] < nes[2], "la qualité règle le nombre de particules")
