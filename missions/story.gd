extends RefCounted
## L'histoire d'Altitude. Un prologue et dix missions sur trois actes. Que des données et de petites mises en scène.
const Terrain := preload("res://missions/terrain.gd")
const Ally := preload("res://missions/ally.gd")

const NAMES := {
	"noe": "Noé", "noctis": "Noctis", "samir": "Samir", "maya": "Maya", "ferrand": "Commissaire Ferrand", "braise": "Braise", "ines": "Inès", "givre": "Givre",
	"anton": "Anton", "helion": "Marc Hélion", "aiguilleur": "L'Aiguilleur", "vidal": "Vidal", "ribes": "Dr Ribes", "garde": "Garde", "civil": "Passant", "civile": "Passante",
	"gamin": "Gamin", "rene": "René", "voyou": "Voyou", "radio": "Radio"}
const COLORS := {
	"noe": Color("e9e4d8"), "noctis": Color("e9e4d8"), "samir": Color("8fc3a3"), "maya": Color("e6a6b4"), "ferrand": Color("9fb4d6"), "braise": Color("ff9a5c"), "ines": Color("ff9a5c"),
	"givre": Color("9fdcff"), "anton": Color("9fdcff"), "helion": Color("c5b3f0"), "aiguilleur": Color("c5b3f0"), "vidal": Color("e0b070")}

static var _cache: Array = []

static func missions() -> Array:
	if _cache.is_empty():
		_cache = [prologue(), fumee(), fourgon(), chaleur(), badge(), ligne3(), quai9(), garde(), zero(), ascension(), aiguilleur()]
	return _cache

static func find(id: StringName) -> Dictionary:
	for d in missions(): if d.id == id: return d
	return {}

static func color(who: String) -> Color: return COLORS.get(who, Color("cfd3d6"))
static func name_of(who: String) -> String: return NAMES.get(who, who)

static func braise_with_us(_r = null) -> bool:
	var c: Dictionary = Game.missions.progress.choices
	return c.get(&"braise", &"") == &"tendre" or c.get(&"braise_tour", &"") == &"pardon"
static func braise_against(_r = null) -> bool: return Game.missions.progress.choices.get(&"braise", &"") == &"livrer"

static func _braise_ally(r, where) -> void:
	var a := Ally.create(&"braise", r.at(where))
	r.put(&"braise", a)
	a.face(Game.player.global_position)

static func _boom(r, where, radius := 6.0, power := 1.0) -> void:
	var at: Vector3 = r.at(where)
	if Game.fx:
		Game.fx.explosion(at + Vector3.UP * 1.5, radius, power)
		Game.fx.shake.emit(0.9, Game.camera.global_position if Game.camera else at)
	Sound.at(&"explosion_proche", at)

# =====================================================================================================================
static func prologue() -> Dictionary:
	return {"id": &"prologue", "titre": "Service de nuit", "acte": "Prologue", "lieu": &"labo_helion", "xp": 120, "reputation": 5, "musique": &"calme",
		"resume": "Une vanne à fermer, vingt minutes de travail. C'est ce que Noé croyait.",
		"decor": func(r) -> void:
			for i in 3: r.prop(StringName("vanne%d" % i), "vanne", [&"labo_helion", [Vector3(-7, 0, 5), Vector3(7, 0, 5), Vector3(0, 0, 11)][i], 0.8], {}, [0.3, -0.4, PI][i]),
		"etapes": [
			{"type": &"scene", "reprise": true, "retour": [&"labo_helion", Vector3(3, 0, 26)], "heure": 21.8, "meteo": &"clair", "musique": &"calme",
				"avant": func(_r) -> void: Game.player.set_suited(false),
				"plans": [
					{"sur": &"tour_helion_toit", "de": Vector3(34, 26, 46), "a": Vector3(20, 12, 40), "vise": Vector3(0, -8, 0), "duree": 5.0, "fov": 46.0, "doux": false, "mur": false},
					{"sur": &"labo_helion", "de": Vector3(-16, 7, 30), "a": Vector3(-10, 3.5, 26), "vise": Vector3(0, 4, 0), "duree": 5.0, "fov": 44.0},
					{"sur": &"joueur", "de": Vector3(1.1, 1.5, -2.6), "a": Vector3(0.8, 1.55, -2.1), "vise": Vector3(0, 1.5, 0), "duree": 6.5, "fov": 36.0}],
				"lignes": [["samir", "Noé ? T'es où ?"], ["noe", "Devant le labo. Je mange."], ["samir", "À dix heures du soir."], ["noe", "Je suis d'astreinte, Samir. C'est ça ou la soupe de la machine."],
					["samir", "La pression monte sur le circuit trois. Tu purges les vannes et tu rentres chez toi."]]},
			{"type": &"agir", "texte": "Purge les trois vannes", "points": [
					{"ou": &"vanne0", "alors": func(r) -> void: _wheel(r, &"vanne0"); Game.missions.say([["noe", "Une."]])},
					{"ou": &"vanne1", "alors": func(r) -> void: _wheel(r, &"vanne1"); Game.missions.say([["samir", "Attends… le réacteur tourne déjà à cent dix pour cent. Qui a lancé ça ?"]])},
					{"ou": &"vanne2", "alors": func(r) -> void: _wheel(r, &"vanne2")}],
				"label": "Tourner", "duree": 1.4, "rayon": 2.4,
				"avant": func(_r) -> void: Game.missions.tip("Pouce gauche pour marcher, pouce droit pour regarder. Approche-toi d'une vanne et maintiens le bouton.")},
			{"type": &"dire", "avant": func(r) -> void: r.npc(&"helion", &"civil_h_6", [&"labo_helion", Vector3(1.5, 0, 7)]),
				"lignes": [["helion", "Vous êtes qui, vous ?"], ["noe", "La maintenance. Il faut couper, monsieur. Tout de suite."], ["helion", "On ne coupe rien. On y est presque."],
					["samir", "Cent quarante. Noé, sors de là."]]},
			{"type": &"agir", "reprise": true, "retour": [&"labo_helion", Vector3(2, 0, 9)], "texte": "Une pompière est coincée, dégage-la", "limite": 45.0, "trop_tard": "Le labo a explosé avant que tu la rejoignes.",
				"musique": &"tension", "label": "Soulever la poutre", "duree": 2.2, "geste": &"cast_pull_loop", "rayon": 2.8,
				"avant": func(r) -> void:
					if r.actor(&"helion"): r.actor(&"helion").run_from(r.at(&"tour_helion_toit"))
					r.npc(&"ines", &"civil_f_2", [&"labo_helion", Vector3(-11, 0, 9)], &"cower_loop")
					r.prop(&"poutre", "poutrelles", [&"labo_helion", Vector3(-11.6, 0, 7.6)], {}, 0.5)
					r.fire(&"f1", [&"labo_helion", Vector3(-15, 0, 6)], 1.2)
					r.fire(&"f2", [&"labo_helion", Vector3(9, 0, 2)], 1.3)
					_boom(r, [&"labo_helion", Vector3(9, 0, 2)], 4.0, 0.6),
				"radio": [["ines", "Ici ! J'ai la jambe prise !"], ["noe", "J'arrive !"]],
				"points": [{"ou": [&"labo_helion", Vector3(-10.4, 0, 9.6)]}]},
			{"type": &"scene", "plans": [
					{"sur": &"ines", "de": Vector3(2.4, 1.3, -3.2), "a": Vector3(1.9, 1.2, -2.6), "vise": Vector3(0.4, 1.0, 0), "duree": 3.4, "fov": 38.0},
					{"sur": &"labo_helion", "de": Vector3(-9, 5, 24), "a": Vector3(-14, 7, 34), "vise": Vector3(0, 4, 0), "duree": 3.2, "fov": 52.0, "doux": false}],
				"lignes": [["ines", "Vous êtes pas pompier."], ["noe", "Non. Courez."]],
				"temps_forts": [
					[3.5, func(r) -> void: if r.actor(&"ines"): r.actor(&"ines").run_from(r.at(&"labo_helion"))],
					[4.6, func(r) -> void: _boom(r, [&"labo_helion", Vector3(0, 0, 4)], 14.0, 2.0)],
					[5.1, func(_r) -> void: Game.missions.flash(Color(1, 0.93, 0.8), 2.4)]]},
			{"type": &"scene", "reprise": true, "retour": [&"labo_helion", Vector3(0, 0, 16)], "musique": &"silence",
				"avant": func(r) -> void:
					for i in 3: if r.actor(StringName("vanne%d" % i)): r.actor(StringName("vanne%d" % i)).queue_free()
					for i in 4: r.fire(StringName("feu%d" % i), [&"labo_helion", [Vector3(-9, 0, 6), Vector3(8, 0, 7), Vector3(-4, 0, 2), Vector3(12, 0, 14)][i]], 1.1)
					Game.player.set_suited(false)
					if Game.player.avatar: Game.player.avatar.play(&"awaken"),
				"plans": [
					{"sur": &"joueur", "de": Vector3(1.6, 0.5, -2.4), "a": Vector3(1.0, 0.8, -2.0), "vise": Vector3(0, 0.8, 0), "duree": 4.0, "fov": 34.0},
					{"sur": &"joueur", "de": Vector3(-1.7, 1.3, -2.6), "a": Vector3(0.9, 1.5, -2.7), "vise": Vector3(0, 1.2, 0), "duree": 4.6, "fov": 40.0},
					{"sur": &"joueur", "de": Vector3(0.0, 0.9, -4.4), "a": Vector3(0.0, 1.2, -3.6), "vise": Vector3(0, 1.25, 0), "duree": 3.4, "fov": 44.0}],
				"lignes": [["noe", "Mes mains… je sens plus mes mains."], ["noe", "C'est pas mes mains."]],
				"temps_forts": [[4.0, func(_r) -> void: Game.player.toggle_suit()]],
				"fin": func(_r) -> void: if not Game.player.suited: Game.player.set_suited(true)},
			{"type": &"combat", "reprise": true, "retour": [&"labo_helion", Vector3(0, 0, 16)], "texte": "Des pilleurs fouillent les décombres", "musique": &"combat",
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					_flames(r)
					Game.missions.tip("Le poing pour frapper. Les coups s'enchaînent si tu gardes le rythme."),
				"radio": [["samir", "Noé ! Réponds !"], ["noctis", "Je suis là. Je crois. Samir… il y a un truc sur moi."], ["samir", "Un truc ?"], ["noctis", "Un truc vivant."]],
				"vagues": [[[&"voyou", 2, [&"labo_helion", Vector3(5, 0, 20)]]], [[&"voyou", 3, [&"labo_helion", Vector3(-8, 0, 19)]]]],
				"annonces": [null, ["voyou", "Hé ! Venez voir ça ! Y en a un qui brille !"]],
				"apres": [["noctis", "Ils pesaient rien. Samir, ils pesaient rien du tout."]]},
			{"type": &"eteindre", "reprise": true, "retour": [&"labo_helion", Vector3(0, 0, 16)], "texte": "Souffle les foyers", "feux": [&"feu0", &"feu1", &"feu2"], "musique": &"tension",
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					_flames(r)
					Game.missions.tip("Touche l'onde de choc près des flammes. Sans énergie, étouffe-les de près."),
				"radio": [["noctis", "Ça pousse. Dans les bras. Comme si je retenais une porte."], ["samir", "Alors ouvre-la."]]},
			{"type": &"geste", "reprise": true, "retour": [&"labo_helion", Vector3(0, 0, 18)], "texte": "Décolle", "actions": [&"up", &"jump"], "jusqua": func(_r) -> bool: return Game.player.flying,
				"avant": func(_r) -> void:
					Game.player.set_suited(true)
					Game.missions.tip("Maintiens la flèche du haut pour quitter le sol. Un appui bref fait seulement sauter."),
				"radio": [["samir", "Les secours arrivent. Et la police. Si on te voit comme ça…"], ["noctis", "Par où je sors ?"], ["samir", "J'en sais rien, moi. Par le haut ?"]]},
			{"type": &"anneaux", "texte": "Suis les courants jusqu'à la tour", "rayon": 7.0, "musique": &"calme",
				"avant": func(_r) -> void: Game.missions.tip("Garde Accélérer enfoncé pour filer. Tu vas là où tu regardes."),
				"points": func(r) -> Array: return arc(r.at([&"labo_helion", Vector3(0, 0, 18)]) + Vector3.UP * 16.0, Terrain.place(&"tour_helion_toit").origin + Vector3.UP * 9.0, 6, 26.0),
				"radio": [["noctis", "Oh."], ["noctis", "Oh non non non. Oh oui."]]},
			{"type": &"aller", "texte": "Pose-toi sur le toit de la tour", "ou": &"tour_helion_toit", "rayon": 14.0, "a_pied": true, "nom": "Tour Hélion",
				"avant": func(_r) -> void: Game.missions.tip("Flèche du bas pour descendre et te poser.")},
			{"type": &"scene", "musique": &"calme", "plans": [
					{"sur": &"joueur", "de": Vector3(1.6, 1.9, 3.4), "a": Vector3(2.6, 3.2, 6.5), "vise": Vector3(0, 1.4, -4), "duree": 7.0, "fov": 48.0, "doux": false},
					{"sur": &"joueur", "de": Vector3(-1.0, 1.6, -2.4), "a": Vector3(-0.8, 1.6, -2.0), "vise": Vector3(0, 1.5, 0), "duree": 7.0, "fov": 34.0}],
				"lignes": [["samir", "Alors ?"], ["noctis", "Alors je vois ma fenêtre d'ici. J'ai laissé la lumière."], ["samir", "Ils annoncent quatre disparus au labo. Toi. Marc Hélion. Un cryogéniste. Et une pompière."],
					["noctis", "Quatre."], ["samir", "Noé… s'il t'est arrivé ça à toi, il leur est arrivé quoi, à eux ?"]]},
		]}

static func _wheel(r, id: StringName) -> void:
	var v: Node3D = r.actor(id)
	if v == null: return
	var w: Node3D = v.find_child("volant", true, false)
	if w: w.create_tween().tween_property(w, "rotation:z", w.rotation.z + 5.0, 0.9).set_trans(Tween.TRANS_CUBIC)
	Sound.at(&"feu_impact", v.global_position)

static func _flames(r) -> void:
	for i in 4:
		var id := StringName("feu%d" % i)
		if r.actor(id) == null: r.fire(id, [&"labo_helion", [Vector3(-9, 0, 6), Vector3(8, 0, 7), Vector3(-4, 0, 2), Vector3(12, 0, 14)][i]], 1.1)

## Courbe de vol entre deux points, bombée vers le ciel.
static func arc(a: Vector3, b: Vector3, n: int, lift := 20.0) -> Array:
	var l := []
	for i in n:
		var t := float(i + 1) / n
		l.append(a.lerp(b, t) + Vector3.UP * sin(t * PI) * lift)
	return l

# =====================================================================================================================
static func fumee() -> Dictionary:
	return {"id": &"fumee", "titre": "Fumée noire", "acte": "Acte I", "lieu": &"appartement_noe", "appel": "Écouter la radio", "xp": 150, "reputation": 10,
		"resume": "Un immeuble brûle place Centrale et les camions sont bloqués.",
		"decor": func(r) -> void:
			for i in 5: r.fire(StringName("feu%d" % i), [&"place_centrale", [Vector3(-9, 0, -8), Vector3(8, 0, -10), Vector3(0, 0, -13), Vector3(13, 0, -2), Vector3(-14, 0, -1)][i], 0.9], [1.2, 1.3, 1.7, 1.0, 1.1][i])
			var looks := [&"civil_f_3", &"civil_h_2", &"civil_f_5"]
			for i in 3: r.npc(StringName("victime%d" % i), looks[i], [&"place_centrale", [Vector3(-6, 0, -9), Vector3(5, 0, -12), Vector3(11, 0, -5)][i]], &"cower_loop"),
		"etapes": [
			{"type": &"dire", "reprise": true, "retour": &"appartement_noe", "libre": true, "heure": 18.6, "meteo": &"couvert", "musique": &"tension", "lignes": [
				["samir", "Place Centrale. Un immeuble entier. Les pompiers sont coincés derrière un accident."], ["noe", "J'y suis dans une minute."], ["samir", "T'as jamais fait ça."], ["noe", "Personne a jamais fait ça."]]},
			{"type": &"tenue", "texte": "Mets l'armure", "armure": true, "avant": func(_r) -> void: Game.missions.tip("Le masque, à droite de l'écran, appelle l'armure. Au sol, il la retire.")},
			{"type": &"aller", "texte": "File place Centrale", "ou": &"place_centrale", "rayon": 32.0, "limite": 110.0, "trop_tard": "Le toit s'est effondré avant ton arrivée.", "nom": "Incendie"},
			{"type": &"porter", "reprise": true, "retour": [&"place_centrale", Vector3(0, 0, 14)], "texte": "Sors les habitants des flammes", "qui": [&"victime0", &"victime1", &"victime2"],
				"vers": [&"place_centrale", Vector3(0, 0, 16)], "label": "Prendre dans les bras", "limite": 140.0, "trop_tard": "La fumée a été plus rapide. Porte-les en volant, c'est plus court.",
				"musique": &"combat",
				"pris": [["civile", "Mon chat est resté là-haut ! …Non. Non, il est là, sur le trottoir. L'ordure."], ["civil", "Vous êtes brûlant, monsieur. Enfin… monsieur ?"], ["civile", "Me lâchez pas. Même en bas, me lâchez pas."]],
				"apres": [["samir", "Trois sur trois. Le feu, maintenant."]]},
			{"type": &"eteindre", "reprise": true, "retour": [&"place_centrale", Vector3(0, 0, 14)], "texte": "Éteins les foyers", "feux": [&"feu0", &"feu1", &"feu3", &"feu4"]},
			{"type": &"scene", "avant": func(r) -> void: r.npc(&"braise", &"braise", [&"place_centrale", Vector3(4, 0, -6)]),
				"plans": [
					{"sur": &"braise", "de": Vector3(2.6, 1.2, 4.6), "a": Vector3(1.6, 1.7, 3.2), "vise": Vector3(0, 1.3, -3), "duree": 4.0, "fov": 42.0},
					{"sur": &"braise", "de": Vector3(-1.0, 1.6, -2.6), "a": Vector3(-0.7, 1.6, -2.1), "vise": Vector3(0, 1.5, 0), "duree": 4.0, "fov": 34.0}],
				"lignes": [["braise", "Recule."], ["noctis", "Attendez, vous allez vous…"], ["braise", "J'ai dit recule."]],
				"temps_forts": [[2.6, func(r) -> void: if r.actor(&"braise"): r.actor(&"braise").act(&"cast_pull_loop")], [4.2, func(r) -> void: if r.actor(&"feu2"): r.actor(&"feu2").put_out()]],
				"fin": func(r) -> void: if r.actor(&"feu2"): r.actor(&"feu2").put_out()},
			{"type": &"dire", "lignes": [["braise", "Dix ans que j'éteins des feux. Maintenant ils me rentrent dedans."], ["noctis", "Vous étiez au labo. La poutre."],
					["braise", "Et la dernière chose que j'ai vue, c'est un type penché sur les vannes. Toi."], ["noctis", "Je les fermais."], ["braise", "C'est ce que tu dis."]],
				"fin": func(r) -> void: if r.actor(&"braise"): r.actor(&"braise").run_from(Game.player.global_position)},
		]}

# =====================================================================================================================
static func fourgon() -> Dictionary:
	return {"id": &"fourgon", "titre": "Fourgon 12", "acte": "Acte I", "lieu": &"banque", "appel": "Observer la banque", "xp": 160, "reputation": 8,
		"resume": "Un casse à côté de la banque. Pas dedans : à côté.",
		"etapes": [
			{"type": &"dire", "reprise": true, "retour": &"banque", "libre": true, "heure": 20.4, "meteo": &"clair", "musique": &"tension", "lignes": [
				["samir", "Alarme à la banque. Enfin… à côté."], ["noctis", "Comment ça, à côté ?"], ["samir", "Ils ont percé le mur du garde-meuble. Les coffres, ils les ont pas touchés."]]},
			{"type": &"tenue", "texte": "Mets l'armure", "armure": true},
			{"type": &"combat", "reprise": true, "retour": [&"banque", Vector3(0, 0, 10)], "texte": "Arrête les casseurs", "musique": &"combat",
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					for i in 3: r.prop(StringName("caisse%d" % i), "caisse", [&"banque", [Vector3(-4, 0, 4), Vector3(-2.4, 0, 5), Vector3(4, 0, 5)][i], 0.8], {}, i * 0.7)
					Game.missions.tip("Un éclat ambre annonce un coup : esquive ou pare. Rouge, il faut esquiver."),
				"vagues": [[[&"voyou", 3, [&"banque", Vector3(0, 0, 4)], {"idle": &"lean_loop"}]], [[&"voyou", 2, [&"banque", Vector3(8, 0, 6)]], [&"tireur", 1, [&"banque", Vector3(-9, 0, 5)]]]],
				"annonces": [null, ["voyou", "On décolle ! Fais partir le fourgon !"]]},
			{"type": &"poursuite", "reprise": true, "retour": [&"banque", Vector3(0, 0, 10)], "texte": "Arrête le fourgon", "depart": [&"banque", Vector3(6, 0, 14), 1.6], "arrivee": &"port_grues", "vie": 150.0, "limite": 120.0,
				"avant": func(_r) -> void: Game.player.set_suited(true),
				"trop_tard": "Le fourgon a disparu dans le port.", "perdu": "Le fourgon t'a semé.", "radio": [["samir", "Il part vers le port ! Vise la caisse, pas les passants !"]],
				"apres": [["noctis", "Il bouge plus. Eux, si."]]},
			{"type": &"combat", "texte": "Les convoyeurs sortent", "alerte": true,
				"vagues": [[[&"soldat", 2, func() -> Vector3: return _behind_van()]]], "radio": [["samir", "C'est pas des braqueurs, ça. Ils ont des exosquelettes."]]},
			{"type": &"agir", "texte": "Ouvre la caisse", "label": "Forcer la caisse", "duree": 1.2, "points": [{"ou": &"butin"}],
				"avant": func(r) -> void: r.prop(&"butin", "caisse", Terrain.free_spot(_behind_van() + Vector3(1.5, 0, 0)), {}, 0.6)},
			{"type": &"dire", "lignes": [["samir", "Alors, c'est quoi ?"], ["noctis", "Des morceaux du réacteur. Étiquetés à la main."], ["samir", "Tout est censé avoir fondu."], ["noctis", "Quelqu'un trie les restes, Samir. Quelqu'un de très soigneux."]]},
		]}

static func _behind_van() -> Vector3:
	var v: Node3D = Game.missions.runner.actor(&"fourgon") if Game.missions else null
	if v == null: return Terrain.free_spot(Game.player.global_position + Vector3(5, 0, 0))
	return Terrain.free_spot(v.global_position - v.forward() * 6.0, 0.6)

# =====================================================================================================================
static func chaleur() -> Dictionary:
	return {"id": &"chaleur", "titre": "Chaleur humaine", "acte": "Acte I", "lieu": &"commissariat", "appel": "Parler à Ferrand", "xp": 220, "reputation": 10, "teinte": &"cuivre",
		"resume": "Trois incendies en une semaine, tous chez Hélion. Le quatrième commence.",
		"etapes": [
			{"type": &"dire", "reprise": true, "retour": [&"commissariat", Vector3(0, 0, 6)], "heure": 19.8, "meteo": &"clair", "musique": &"calme",
				"avant": func(r) -> void: r.npc(&"ferrand", &"civil_h_5", [&"commissariat", Vector3(1.6, 0, 4)], &"", [&"commissariat", Vector3(0, 0, 9)]),
				"lignes": [["ferrand", "On m'a dit que tu passerais. On m'a pas dit que tu serais aussi grand."], ["ferrand", "Trois incendies. Un entrepôt, un garage, un bureau. Tous à la famille Hélion."],
					["noctis", "Et le quatrième ?"], ["ferrand", "Le chantier de la rue du Phare. Il fume depuis dix minutes. Je peux envoyer six hommes, ou toi."], ["noctis", "Gardez vos hommes."]]},
			{"type": &"aller", "texte": "Rejoins le chantier", "ou": &"chantier", "rayon": 26.0, "nom": "Chantier"},
			{"type": &"porter", "reprise": true, "retour": [&"chantier", Vector3(0, 0, 20)], "texte": "Sors le gardien de nuit", "qui": [&"rene"], "vers": [&"chantier", Vector3(3, 0, 24)], "label": "Porter René", "limite": 70.0, "trop_tard": "La fumée a eu le gardien avant toi.", "musique": &"tension",
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					r.fire(&"f1", [&"chantier", Vector3(-9, 0, -4)], 1.4)
					r.fire(&"f2", [&"chantier", Vector3(9, 0, -5)], 1.5)
					r.npc(&"rene", &"civil_h_3", [&"chantier", Vector3(-6, 0, 0)], &"cower_loop"),
				"radio": [["noctis", "Il y a quelqu'un, là-dedans."]], "pris": [["rene", "Je dormais. Je vous jure que d'habitude je dors pas."]], "apres": [["noctis", "Votre nom ?"], ["rene", "René. Elle est encore au fond, la dame. Elle parlait toute seule."]]},
			{"type": &"dire", "reprise": true, "retour": [&"chantier", Vector3(0, 0, 14)], "musique": &"tension",
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					if r.actor(&"f1") == null:
						r.fire(&"f1", [&"chantier", Vector3(-9, 0, -4)], 1.4)
						r.fire(&"f2", [&"chantier", Vector3(9, 0, -5)], 1.5)
					r.npc(&"braise", &"braise", [&"chantier", Vector3(0, 0, 3)], &"", [&"chantier", Vector3(0, 0, 14)]),
				"lignes": [["braise", "Ce chantier est à lui. Comme le labo. Comme tous ceux qui sont morts dedans."], ["noctis", "Et le gardien de nuit ? Il est à lui aussi ?"], ["braise", "…Quel gardien ?"],
					["noctis", "Je l'ai sorti en arrivant. Il s'appelle René."], ["braise", "Je savais pas. J'ai regardé, je te jure que j'ai… Recule. Ça remonte."], ["braise", "Je peux plus l'arrêter. RECULE !"]]},
			{"type": &"boss", "reprise": true, "retour": [&"chantier", Vector3(0, 0, 14)], "texte": "Arrête Braise avant qu'elle se consume", "genre": &"braise", "ou": [&"chantier", Vector3(0, 0, 3)], "musique": &"boss",
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					if r.actor(&"f1") == null:
						r.fire(&"f1", [&"chantier", Vector3(-9, 0, -4)], 1.4)
						r.fire(&"f2", [&"chantier", Vector3(9, 0, -5)], 1.5),
				"phases": [["braise", "Pourquoi tu t'en vas pas ?!"], ["braise", "Assomme-moi. S'il te plaît. Vite."]]},
			{"type": &"dire", "musique": &"calme", "reprise": true, "retour": [&"chantier", Vector3(0, 0, 9)],
				"avant": func(r) -> void: if r.actor(&"braise") == null: r.npc(&"braise", &"braise", [&"chantier", Vector3(0, 0, 3)], &"cower_loop"),
				"lignes": [["braise", "C'est fini ?"], ["noctis", "René va bien. Vous, pas trop."], ["braise", "Inès. Je m'appelle Inès."], ["samir", "Noctis, sirènes à deux rues. Trois voitures."]]},
			{"type": &"choix", "cle": &"braise", "question": "Inès tient à peine debout. La police arrive.",
				"options": [[&"tendre", "L'emmener loin d'ici", "Elle te fera confiance. Ferrand, un peu moins."], [&"livrer", "La laisser à Ferrand", "Une cellule froide et un médecin. Elle ne l'oubliera pas."]]},
			{"type": &"dire", "si": braise_with_us, "lignes": [["noctis", "Vous pouvez marcher ?"], ["braise", "Non."], ["noctis", "Ça tombe bien, j'allais voler."], ["braise", "Si tu me lâches, je te crame."]]},
			{"type": &"dire", "si": braise_against, "lignes": [["noctis", "Ils ont une chambre froide. Ça vous fera du bien."], ["braise", "Tu crois qu'ils vont me soigner ?"], ["noctis", "Je crois qu'ils vont essayer."], ["braise", "Hélion a payé leurs voitures, imbécile."]]},
		]}

# =====================================================================================================================
static func badge() -> Dictionary:
	return {"id": &"badge", "titre": "Badge visiteur", "acte": "Acte II", "lieu": &"appartement_noe", "appel": "Appeler Samir", "xp": 200, "reputation": 5,
		"resume": "Marc Hélion est vivant et donne une conférence. Noé y va sans masque.",
		"etapes": [
			{"type": &"dire", "reprise": true, "retour": &"appartement_noe", "libre": true, "heure": 12.6, "meteo": &"clair", "musique": &"calme", "lignes": [
				["samir", "Allume la télé."], ["noe", "J'ai pas la télé."], ["samir", "Hélion est vivant. Il parle devant sa tour dans une heure. Pas une égratignure."], ["noe", "Alors j'y vais. À pied. Comme tout le monde."]]},
			{"type": &"aller", "texte": "Va au parvis de la tour, sans armure", "ou": [&"tour_helion_parvis", Vector3(0, 0, 14)], "civil": true, "rayon": 12.0, "nom": "Parvis Hélion", "fin": func(_r) -> void: if Game.player.suited: Game.player.set_suited(false)},
			{"type": &"suivre", "reprise": true, "retour": [&"tour_helion_parvis", Vector3(0, 0, 16)], "texte": "Suis le docteur Ribes sans te faire voir", "qui": &"ribes",
				"avant": func(r) -> void:
					Game.player.set_suited(false)
					r.npc(&"ribes", &"civil_f_4", [&"tour_helion_parvis", Vector3(-3, 0, 4)])
					r.actor(&"ribes").watch = null
					Game.missions.tip("L'œil se remplit quand elle te remarque. Marche, et arrête-toi quand elle se retourne."),
				"par": [[&"tour_helion_parvis", Vector3(16, 0, 6)], [&"tour_helion_parvis", Vector3(24, 0, 22)], [&"tour_helion_parvis", Vector3(-6, 0, 26)]],
				"vu": "Le docteur Ribes a appelé la sécurité.", "perdu": "Tu l'as perdue dans la foule.",
				"radio": [["samir", "La femme au dossier, c'est Ribes. Elle ouvre toutes les portes de cette tour."]]},
			{"type": &"agir", "texte": "Copie son badge", "label": "Copier le badge", "duree": 1.6, "rayon": 3.4, "limite": 25.0, "trop_tard": "Elle est rentrée. La porte aussi.",
				"points": [{"ou": &"ribes"}], "apres": [["ribes", "Vous désirez ?"], ["noe", "L'heure ?"], ["ribes", "Il y a une horloge de six mètres derrière vous."]]},
			{"type": &"infiltrer", "reprise": true, "retour": [&"tour_helion_parvis", Vector3(0, 0, 18)], "texte": "Pose les mouchards sur les terminaux", "label": "Poser le mouchard", "duree": 1.8, "rayon": 2.4, "musique": &"tension",
				"avant": func(r) -> void:
					Game.player.set_suited(false)
					for i in 3: r.prop(StringName("terminal%d" % i), "terminal", [&"tour_helion_parvis", [Vector3(-14, 0, 2), Vector3(1, 0, -1), Vector3(15, 0, 3)][i], 0.7], {}, PI)
					Game.missions.tip("Les gardes voient devant eux, à une quinzaine de mètres. Passe dans leur dos."),
				"points": [{"ou": &"terminal0"}, {"ou": &"terminal1"}, {"ou": &"terminal2"}],
				"gardes": [[[&"tour_helion_parvis", Vector3(-20, 0, 7)], [&"tour_helion_parvis", Vector3(-4, 0, 7)]], [[&"tour_helion_parvis", Vector3(21, 0, 8)], [&"tour_helion_parvis", Vector3(6, 0, 5)]]],
				"vu": "Un garde t'a demandé ton badge.", "radio": [["samir", "Trois terminaux. Dix secondes d'avance sur les gardes, pas plus."]], "apres": [["samir", "J'ai la main. Sors."]]},
			{"type": &"dire", "reprise": true, "retour": [&"tour_helion_parvis", Vector3(0, 0, 18)],
				"avant": func(r) -> void: Game.player.set_suited(false); r.npc(&"helion", &"civil_h_6", Terrain.free_spot(Game.player.global_position + Vector3.FORWARD.rotated(Vector3.UP, Game.player.heading) * 2.6), &"", Game.player.global_position),
				"lignes": [["helion", "On se connaît."], ["noe", "J'ai réparé votre climatisation."], ["helion", "Elle est trop froide."], ["helion", "La nuit de l'accident, il y avait un technicien. On n'a jamais retrouvé son corps."],
					["noe", "C'est triste."], ["helion", "C'est surtout incomplet."]],
				"fin": func(r) -> void: if r.actor(&"helion"): r.actor(&"helion").walk_to(r.at(&"tour_helion_parvis"))},
			{"type": &"aller", "texte": "Éloigne-toi, ses drones te suivent", "ou": &"place_centrale", "rayon": 40.0, "civil": true, "limite": 150.0, "trop_tard": "Les drones t'ont identifié.", "nom": "La foule"},
			{"type": &"tenue", "texte": "Mets l'armure, à l'abri des regards", "armure": true},
			{"type": &"combat", "reprise": true, "retour": &"place_centrale", "texte": "Abats les drones", "alerte": true, "musique": &"combat",
				"avant": func(_r) -> void: Game.player.set_suited(true); Game.missions.tip("Verrouille un drone pour ne plus le perdre. L'onde de choc les grille."),
				"vagues": [[[&"drone", 3, [&"place_centrale", Vector3(8, 6, 8)]]], [[&"drone", 4, [&"place_centrale", Vector3(-10, 8, 4)]]]],
				"apres": [["samir", "Noé. J'ai lu ses fichiers. Il reconstruit le réacteur. Sous la tour."], ["noctis", "Dans quel but ?"], ["samir", "C'est écrit nulle part. C'est ça qui me fait peur."]]},
		]}

# =====================================================================================================================
static func ligne3() -> Dictionary:
	return {"id": &"ligne3", "titre": "Ligne 3", "acte": "Acte II", "lieu": &"metro_entree", "appel": "Descendre voir", "xp": 220, "reputation": 14,
		"resume": "La voûte du métro se fissure à l'heure de pointe.",
		"decor": func(r) -> void:
			for i in 4: r.prop(StringName("etai%d" % i), "etai", [&"metro_entree", [Vector3(-6, 0, 4), Vector3(6, 0, 4), Vector3(-6, 0, 11), Vector3(6, 0, 11)][i], 0.6], {}, i * 0.4)
			for i in 6: r.npc(StringName("usager%d" % i), [&"civil_h_1", &"civil_f_1", &"civil_h_3", &"civil_f_5", &"civil_h_4", &"civil_f_6"][i], [&"metro_entree", Vector3(-3.5 + (i % 3) * 3.5, 0, -1.0 - (i / 3) * 2.0)], &"cower_loop"),
		"etapes": [
			{"type": &"dire", "reprise": true, "retour": [&"metro_entree", Vector3(0, 0, 18)], "libre": true, "heure": 18.1, "meteo": &"couvert", "musique": &"tension",
				"avant": func(r) -> void: _boom(r, [&"metro_entree", Vector3(0, 0, -6)], 3.0, 0.5),
				"lignes": [["samir", "Secousse sur la ligne trois. C'est pas un séisme. C'est sa foreuse."], ["noctis", "Combien de monde en bas ?"], ["samir", "Dix-huit heures. À ton avis ?"]]},
			{"type": &"tenue", "texte": "Mets l'armure", "armure": true},
			{"type": &"agir", "reprise": true, "retour": [&"metro_entree", Vector3(0, 0, 16)], "texte": "Redresse les étais avant que la voûte lâche", "label": "Redresser l'étai", "duree": 1.6, "limite": 75.0, "rayon": 2.4, "geste": &"cast_push",
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					for i in 4: if r.actor(StringName("etai%d" % i)): r.actor(StringName("etai%d" % i)).body.rotation.z = 0.32 * (1.0 if i % 2 else -1.0),
				"trop_tard": "La voûte a cédé avant le dernier étai.",
				"points": [_etai(0), _etai(1), _etai(2), _etai(3)],
				"apres": [["civil", "Ça craque encore ! Ça craque encore !"]]},
			{"type": &"soutenir", "reprise": true, "retour": [&"metro_entree", Vector3(0, 0, 12)], "texte": "Tiens la voûte, ils sortent", "ou": [&"metro_entree", Vector3(0, 0, 7)], "duree": 17.0, "label": "Tenir la voûte", "jauge": "Évacuation", "musique": &"combat",
				"avant": func(_r) -> void: Game.player.set_suited(true),
				"rate": "La voûte s'est effondrée. Garde le bouton enfoncé jusqu'au bout.", "relache": "Reprends la voûte !",
				"pendant": func(r, u: float) -> void: _evacuate(r, u), "radio": [["noctis", "Sortez. Calmement. Mais vite."], ["civile", "Vous pouvez tenir combien de temps ?"], ["noctis", "Aucune idée. Sortez."]],
				"apres": [["civil", "Y a plus personne ! Lâchez !"]]},
			{"type": &"combat", "reprise": true, "retour": [&"metro_entree", Vector3(0, 0, 14)], "texte": "Hélion envoie nettoyer", "alerte": true, "avant": func(_r) -> void: Game.player.set_suited(true),
				"vagues": [[[&"soldat", 2, [&"metro_entree", Vector3(9, 0, 18)]], [&"drone", 1, [&"metro_entree", Vector3(0, 5, 20)]]], [[&"costaud", 1, [&"metro_entree", Vector3(-9, 0, 16)]], [&"soldat", 1, [&"metro_entree", Vector3(9, 0, 14)]]]],
				"annonces": [["garde", "Pas de témoins sur le percement."], ["garde", "Envoyez le gros."]]},
			{"type": &"dire", "lignes": [["samir", "Le tunnel part de la tour et descend vers le port."], ["noctis", "Il fait passer quelque chose."], ["samir", "Ou quelqu'un."]], "libre": true},
		]}

static func _etai(i: int) -> Dictionary:
	var id := StringName("etai%d" % i)
	return {"ou": id, "alors": func(r) -> void:
		var e: Node3D = r.actor(id)
		if e:
			e.create_tween().tween_property(e.body, "rotation:z", 0.0, 0.35).set_trans(Tween.TRANS_BACK)
			Sound.at(&"tole_impact", e.global_position)}

static func _evacuate(r, u: float) -> void:
	for i in 6:
		var a: Node3D = r.actor(StringName("usager%d" % i))
		if a and a.mode == a.Mode.STAND and u > 0.08 + i * 0.13:
			a.run_from(r.at([&"metro_entree", Vector3(0, 0, -9)]))
			Game.missions.progress.stats.sauves += 1

# =====================================================================================================================
static func quai9() -> Dictionary:
	return {"id": &"quai9", "titre": "Quai 9", "acte": "Acte II", "lieu": &"phare", "appel": "Surveiller le port", "xp": 240, "reputation": 10,
		"resume": "Les pièces du réacteur arrivent par la mer, sous la pluie.",
		"decor": func(r) -> void:
			for i in 3: r.prop(StringName("lot%d" % i), "caisse", [&"port_grues", [Vector3(-12, 0, 2), Vector3(4, 0, -7), Vector3(13, 0, 6)][i], 0.8], {}, i * 1.1),
		"etapes": [
			{"type": &"dire", "reprise": true, "retour": &"phare", "libre": true, "heure": 23.2, "meteo": &"pluie", "musique": &"tension", "lignes": [
				["samir", "Quai neuf. Un cargo sans pavillon, déchargé à minuit, sous la flotte."], ["noctis", "Romantique."], ["samir", "Marque les caisses. Je veux savoir où elles vont."]]},
			{"type": &"tenue", "texte": "Mets l'armure", "armure": true},
			{"type": &"aller", "texte": "Rejoins les grues du port", "ou": &"port_grues", "rayon": 34.0, "nom": "Quai 9"},
			{"type": &"agir", "reprise": true, "retour": [&"port_grues", Vector3(0, 0, 24)], "texte": "Marque les caisses", "label": "Poser une balise", "duree": 1.2, "points": [{"ou": &"lot0"}, {"ou": &"lot1"}, {"ou": &"lot2"}],
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					for g in [[&"voyou", Vector3(-9, 0, 5)], [&"tireur", Vector3(5, 0, -3)], [&"voyou", Vector3(10, 0, 3)], [&"tireur", Vector3(0, 0, 12)]]:
						var e: Enemy = r.foe(g[0], [&"port_grues", g[1]], {"idle": [&"lean_loop", &"phone_loop"].pick_random(), "band": &"dockers"})
						e.face(r.at([&"port_grues", Vector3(randf_range(-20, 20), 0, -20)])),
				"radio": [["samir", "Quatre types. Tu peux les contourner, ou pas."]]},
			{"type": &"combat", "reprise": true, "retour": [&"port_grues", Vector3(0, 0, 20)], "texte": "Le quai se réveille", "alerte": true, "musique": &"combat", "avant": func(_r) -> void: Game.player.set_suited(true),
				"vagues": [[[&"voyou", 2, [&"port_grues", Vector3(-10, 0, 10)]], [&"tireur", 1, [&"port_grues", Vector3(10, 0, 0)]]], [[&"soldat", 2, [&"port_grues", Vector3(0, 0, -8)]], [&"costaud", 1, [&"port_grues", Vector3(8, 0, 10)]]]]},
			{"type": &"dire", "avant": func(r) -> void: r.npc(&"vidal", &"voyou_3", [&"port_grues", Vector3(0, 0, 2)], &"", [&"port_grues", Vector3(0, 0, 14)]),
				"lignes": [["vidal", "Minuit dix. Il avait dit minuit dix."], ["noctis", "Qui ça ?"], ["vidal", "Le patron. Il a dit que tu viendrais, il a dit l'heure, et il a dit de te garder un quart d'heure."], ["noctis", "Me garder ?"], ["vidal", "Ouais. Rien de personnel."]]},
			{"type": &"boss", "reprise": true, "retour": [&"port_grues", Vector3(0, 0, 14)], "texte": "Fais taire Vidal", "genre": &"contremaitre", "nom": &"vidal", "ou": [&"port_grues", Vector3(0, 0, 2)], "musique": &"boss",
				"avant": func(_r) -> void: Game.player.set_suited(true),
				"phases": [["vidal", "Encore cinq minutes ! Tu tiens cinq minutes ?"]]},
			{"type": &"dire", "libre": true, "lignes": [["maya", "Noé ? Noé, décroche. C'est Maya. Il y a des hommes armés aux urgences."], ["noctis", "Un quart d'heure…"], ["samir", "C'était un leurre. Fonce à l'hôpital !"]]},
		]}

# =====================================================================================================================
static func garde() -> Dictionary:
	return {"id": &"garde", "titre": "Garde de nuit", "acte": "Acte II", "lieu": &"hopital", "appel": "Défendre l'hôpital", "xp": 260, "reputation": 18,
		"resume": "Hélion veut le dossier des survivants. Maya est entre lui et le dossier.",
		"decor": func(r) -> void:
			r.prop(&"generatrice", "generatrice", [&"hopital", Vector3(0, 0, 9), 1.5], {"health": 240.0, "defended": true, "display_name": "Génératrice", "explode": 1.0})
			r.npc(&"maya", &"civil_f_1", [&"hopital", Vector3(3.5, 0, 5)]),
		"etapes": [
			{"type": &"dire", "reprise": true, "retour": [&"hopital", Vector3(2, 0, 14)], "heure": 0.4, "meteo": &"pluie", "musique": &"tension",
				"avant": func(_r) -> void: Game.player.set_suited(true),
				"lignes": [["maya", "Vous. Vous êtes avec eux ?"], ["noctis", "Contre eux."], ["maya", "Ils veulent couper le courant. J'ai quatorze personnes sous respirateur. Quatorze."], ["noctis", "Où est la génératrice ?"], ["maya", "Vous êtes adossé dessus."]]},
			{"type": &"porter", "reprise": true, "retour": [&"hopital", Vector3(2, 0, 14)], "texte": "Ramène les brancardiers blessés", "qui": [&"b0", &"b1"], "vers": [&"hopital", Vector3(4, 0, 6)], "label": "Porter", "limite": 90.0, "trop_tard": "Ils ont été pris avant toi.",
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					r.npc(&"b0", &"civil_h_4", [&"hopital", Vector3(-20, 0, 20)], &"cower_loop")
					r.npc(&"b1", &"civil_f_6", [&"hopital", Vector3(20, 0, 22)], &"cower_loop"),
				"pris": [["civil", "Ma jambe… regardez pas ma jambe."], ["civile", "Il y en a d'autres qui arrivent. Beaucoup d'autres."]]},
			{"type": &"defendre", "reprise": true, "retour": [&"hopital", Vector3(2, 0, 14)], "texte": "Protège la génératrice", "quoi": &"generatrice", "musique": &"combat", "alerte": true, "perdu": "Le courant est coupé. Reste près de la génératrice.",
				"avant": func(_r) -> void: Game.player.set_suited(true),
				"vagues": [[[&"voyou", 3, [&"hopital", Vector3(-16, 0, 26)]]], [[&"soldat", 2, [&"hopital", Vector3(16, 0, 26)]], [&"drone", 2, [&"hopital", Vector3(0, 7, 28)]]]],
				"annonces": [["maya", "Côté parking !"], ["maya", "Encore ! De l'autre côté !"]]},
			{"type": &"code", "si": braise_with_us, "f": func(r) -> bool:
				if r.actor(&"braise") == null:
					_braise_ally(r, [&"hopital", Vector3(-5, 0, 12)])
					Game.missions.say([["braise", "Tu croyais que j'allais dormir avec ce boucan ?"], ["noctis", "Vous tenez à peine debout."], ["braise", "Je tire assise, s'il faut."]])
				return true},
			{"type": &"defendre", "texte": "Dernière vague", "quoi": &"generatrice", "musique": &"combat", "alerte": true, "perdu": "Le courant est coupé. Reste près de la génératrice.",
				"vagues": [[[&"costaud", 2, [&"hopital", Vector3(0, 0, 28)]], [&"soldat", 1, [&"hopital", Vector3(14, 0, 24)]], [&"tireur", 1, [&"hopital", Vector3(-14, 0, 24)]]]]},
			{"type": &"dire", "musique": &"calme", "lignes": [["maya", "Quatorze sur quatorze."], ["noctis", "Tant mieux. Il faut que j'y aille."], ["maya", "Épaule gauche plus basse que la droite."], ["noctis", "Pardon ?"],
				["maya", "Depuis la chute à vélo. C'est moi qui l'ai remise. Tu avais neuf ans, tu m'as mordue."], ["noctis", "…Maya."], ["maya", "Rentre dormir, Noé. Et mange quelque chose."]]},
		]}

# =====================================================================================================================
static func zero() -> Dictionary:
	return {"id": &"zero", "titre": "Zéro absolu", "acte": "Acte II", "lieu": &"parc_kiosque", "appel": "Entrer dans la tempête", "xp": 300, "reputation": 14,
		"resume": "Il neige sur le parc. Nulle part ailleurs.",
		"decor": func(r) -> void:
			r.put(&"neige", load("res://missions/neige.gd").new())
			for i in 3: r.prop(StringName("froid%d" % i), "refroidisseur", [&"parc_kiosque", [Vector3(-17, 0, 6), Vector3(16, 0, 9), Vector3(1, 0, -19)][i], 1.2], {"health": 90.0, "breakable": true, "weak": [&"beam", &"fire"], "explode": 0.8, "display_name": "Refroidisseur"}, i * 1.3),
		"etapes": [
			{"type": &"dire", "reprise": true, "retour": [&"parc_kiosque", Vector3(0, 0, 26)], "libre": true, "heure": 16.4, "meteo": &"couvert", "musique": &"tension", "lignes": [
				["samir", "Moins vingt-deux dans le parc. Ailleurs, dix-neuf degrés et des gens en terrasse."], ["noctis", "Le cryogéniste."], ["samir", "Anton Leduc. Le quatrième."]]},
			{"type": &"tenue", "texte": "Mets l'armure", "armure": true},
			{"type": &"detruire", "reprise": true, "retour": [&"parc_kiosque", Vector3(0, 0, 24)], "texte": "Détruis les refroidisseurs", "quoi": [&"froid0", &"froid1", &"froid2"], "musique": &"combat",
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					Game.missions.tip("Le rayon solaire les perce deux fois plus vite.")
					for g in [[&"soldat", Vector3(-13, 0, 9)], [&"soldat", Vector3(12, 0, 6)]]: r.foe(g[0], [&"parc_kiosque", g[1]], {"band": &"parc"})},
			{"type": &"dire", "avant": func(r) -> void: r.npc(&"givre", &"givre", [&"parc_kiosque", Vector3(0, 0, 5)], &"", [&"parc_kiosque", Vector3(0, 0, 16)]),
				"lignes": [["givre", "Vous entendez ?"], ["noctis", "Quoi ?"], ["givre", "Justement. Rien. C'est le seul endroit où je n'entends plus le réacteur."], ["noctis", "Les gens gèlent, Anton. Il y a une école derrière."],
					["givre", "Je sais. J'ai essayé d'arrêter. Il m'a promis de me faire taire ça, si je vous retenais."], ["givre", "Pardonnez-moi."]]},
			{"type": &"boss", "reprise": true, "retour": [&"parc_kiosque", Vector3(0, 0, 16)], "texte": "Brise la glace de Givre", "genre": &"givre", "ou": [&"parc_kiosque", Vector3(0, 0, 5)], "musique": &"boss",
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					for i in 3: if r.actor(StringName("froid%d" % i)) and not r.actor(StringName("froid%d" % i)).gone: r.actor(StringName("froid%d" % i)).queue_free(),
				"phases": [["givre", "Plus froid. Il faut plus froid."], ["givre", "Je l'entends encore. JE L'ENTENDS ENCORE !"]]},
			{"type": &"dire", "reprise": true, "retour": [&"parc_kiosque", Vector3(0, 0, 9)], "musique": &"calme",
				"avant": func(r) -> void:
					if r.actor(&"neige"): r.actor(&"neige").calm_down()
					if r.actor(&"givre") == null: r.npc(&"givre", &"givre", [&"parc_kiosque", Vector3(0, 0, 5)], &"cower_loop"),
				"lignes": [["givre", "Merci. On entend moins, par terre."], ["noctis", "Qu'est-ce qu'il fabrique, sous sa tour ?"], ["givre", "Il n'en a jamais voulu à l'énergie. Le réacteur accorde les choses entre elles. Le métal. Les corps."],
					["givre", "S'il l'allume, tout ce qui est en acier dans cette ville lui obéira. Les ponts, les voitures, vos os."], ["noctis", "Qu'est-ce qu'il attend ?"], ["givre", "Une pièce."], ["noctis", "Laquelle ?"], ["givre", "Vous."]]},
		]}

# =====================================================================================================================
static func ascension() -> Dictionary:
	return {"id": &"ascension", "titre": "L'ascension", "acte": "Acte III", "lieu": &"commissariat", "appel": "Réunir tout le monde", "xp": 320, "reputation": 14,
		"resume": "Il attend Noctis en haut. Autant monter.",
		"decor": func(r) -> void:
			for i in 3: r.prop(StringName("relais%d" % i), "relais", [&"tour_helion_parvis", [Vector3(-18, 0, 8), Vector3(19, 0, 9), Vector3(0, 0, 21)][i], 1.0], {"health": 100.0, "breakable": true, "weak": [&"shock", &"metal"], "explode": 1.0, "display_name": "Relais"}, i * 2.0),
		"etapes": [
			{"type": &"dire", "reprise": true, "retour": [&"commissariat", Vector3(0, 0, 6)], "heure": 5.2, "meteo": &"couvert", "musique": &"tension",
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					r.npc(&"ferrand", &"civil_h_5", [&"commissariat", Vector3(1.6, 0, 4)], &"", [&"commissariat", Vector3(0, 0, 9)]),
				"lignes": [["ferrand", "J'ai évacué quatre rues. Le préfet hurle."], ["noctis", "Vous me croyez, maintenant ?"], ["ferrand", "Mes voitures se sont mises à glisser toutes seules vers la tour. Alors oui."],
					["ferrand", "Il y a trois relais sur le parvis. Tant qu'ils tournent, personne n'approche du toit."]]},
			{"type": &"aller", "texte": "Rejoins le parvis Hélion", "ou": [&"tour_helion_parvis", Vector3(0, 0, 26)], "rayon": 30.0, "nom": "Parvis Hélion"},
			{"type": &"detruire", "reprise": true, "retour": [&"tour_helion_parvis", Vector3(0, 0, 30)], "texte": "Abats les relais", "quoi": [&"relais0", &"relais1", &"relais2"], "musique": &"combat",
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					if braise_with_us(): _braise_ally(r, [&"tour_helion_parvis", Vector3(4, 0, 32)])
					for g in [[&"soldat", Vector3(-14, 0, 12)], [&"soldat", Vector3(14, 0, 12)], [&"drone", Vector3(-6, 6, 16)], [&"drone", Vector3(6, 6, 16)]]: r.foe(g[0], [&"tour_helion_parvis", g[1]], {"band": &"parvis"}),
				"radio": [["samir", "Les relais détestent les ondes de choc. Fais du bruit."]]},
			{"type": &"combat", "reprise": true, "retour": [&"tour_helion_parvis", Vector3(0, 0, 24)], "texte": "Tiens le parvis", "alerte": true, "avant": func(r) -> void:
					Game.player.set_suited(true)
					if braise_with_us() and r.actor(&"braise") == null: _braise_ally(r, [&"tour_helion_parvis", Vector3(4, 0, 28)]),
				"vagues": [[[&"soldat", 3, [&"tour_helion_parvis", Vector3(0, 0, 6)]]], [[&"costaud", 2, [&"tour_helion_parvis", Vector3(-8, 0, 8)]], [&"soldat", 1, [&"tour_helion_parvis", Vector3(9, 0, 6)]], [&"drone", 2, [&"tour_helion_parvis", Vector3(0, 8, 12)]]]],
				"annonces": [["garde", "Dernière ligne ! Il passe pas !"], ["garde", "Tout le monde dehors !"]]},
			{"type": &"dire", "si": braise_against, "reprise": true, "retour": [&"tour_helion_parvis", Vector3(0, 0, 18)], "avant": func(r) -> void: Game.player.set_suited(true); r.npc(&"braise", &"braise", [&"tour_helion_parvis", Vector3(0, 0, 7)], &"", [&"tour_helion_parvis", Vector3(0, 0, 18)]),
				"lignes": [["braise", "Chambre froide, tu disais."], ["noctis", "Inès."], ["braise", "Il est venu me chercher le deuxième soir. Lui. Pas toi."]]},
			{"type": &"boss", "si": braise_against, "reprise": true, "retour": [&"tour_helion_parvis", Vector3(0, 0, 18)], "texte": "Braise garde la porte", "genre": &"braise_tour", "nom": &"braise", "ou": [&"tour_helion_parvis", Vector3(0, 0, 7)], "musique": &"boss",
				"avant": func(_r) -> void: Game.player.set_suited(true), "phases": [["braise", "Tu m'as laissée là-dedans !"]]},
			{"type": &"choix", "si": braise_against, "cle": &"braise_tour", "question": "Inès est à genoux. Elle attend que tu décides, encore.",
				"options": [[&"pardon", "« J'ai eu tort. »", "Lui tendre la main. Pour de bon, cette fois."], [&"seul", "Continuer seul", "Elle a choisi son camp. Toi aussi."]]},
			{"type": &"dire", "si": func(_r) -> bool: return Game.missions.progress.choices.get(&"braise_tour", &"") == &"pardon", "lignes": [["noctis", "J'ai eu tort. J'aurais dû vous emmener."], ["braise", "Ouais. T'aurais dû."], ["braise", "Il est là-haut, ton patron. On y va ou tu fais un discours ?"]]},
			{"type": &"aller", "reprise": true, "retour": [&"tour_helion_parvis", Vector3(0, 0, 14)], "texte": "Monte au sommet", "ou": &"tour_helion_toit", "rayon": 16.0, "limite": 90.0, "trop_tard": "Le réacteur s'est allumé sans toi.", "nom": "Sommet",
				"avant": func(_r) -> void: Game.player.set_suited(true),
				"radio": [["samir", "Le champ est tombé ! Monte, monte, monte !"]]},
		]}

# =====================================================================================================================
static func aiguilleur() -> Dictionary:
	return {"id": &"aiguilleur", "titre": "L'Aiguilleur", "acte": "Acte III", "lieu": &"tour_helion_toit", "appel": "Affronter Hélion", "xp": 500, "reputation": 30, "teinte": &"abysse", "generique": true,
		"resume": "Tout l'acier de la ville penche déjà vers lui.",
		"decor": func(r) -> void:
			if braise_with_us(): _braise_ally(r, [&"tour_helion_toit", Vector3(-4, 0, 7)]),
		"etapes": [
			{"type": &"dire", "reprise": true, "retour": [&"tour_helion_toit", Vector3(0, 0, 8)], "heure": 5.8, "meteo": &"couvert", "musique": &"tension",
				"avant": func(r) -> void: Game.player.set_suited(true); r.npc(&"aiguilleur", &"aiguilleur", [&"tour_helion_toit", Vector3(0, 0, -3)], &"", [&"tour_helion_toit", Vector3(0, 0, 8)]),
				"lignes": [["aiguilleur", "La climatisation."], ["noctis", "Coupez le réacteur, Hélion."], ["aiguilleur", "J'ai passé ma vie à aiguiller des trains, des bateaux, du courant. Vous savez ce qui déraille, à chaque fois ? Quelqu'un."],
					["aiguilleur", "Plus personne ne déraillera."], ["noctis", "Il y a huit cent mille personnes en bas."], ["aiguilleur", "Justement."]]},
			{"type": &"boss", "reprise": true, "retour": [&"tour_helion_toit", Vector3(0, 0, 8)], "texte": "Arrête l'Aiguilleur", "genre": &"aiguilleur", "arene": 13.0, "ou": [&"tour_helion_toit", Vector3(0, 0, -3)], "musique": &"boss",
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					if braise_with_us() and r.actor(&"braise") == null: _braise_ally(r, [&"tour_helion_toit", Vector3(-4, 0, 7)]),
				"phases": [["aiguilleur", "Vous portez mon armure, technicien. Mon alliage. Il me reconnaît."], ["aiguilleur", "Je vous déplierai pièce par pièce !"]],
				"a_la_phase": func(r, n: int) -> void:
					Game.missions.quake(0.6)
					if n == 1: for i in 2: r.foe(&"drone", [&"tour_helion_toit", Vector3(-6 + i * 12, 4, -4)], {"reward": false}).alert.call_deferred(Vector3.INF, false)},
			{"type": &"soutenir", "reprise": true, "retour": [&"tour_helion_toit", Vector3(0, 0, 4)], "texte": "Contiens le réacteur", "ou": [&"tour_helion_toit", Vector3(0, 0, 0)], "duree": 12.0, "label": "Contenir", "jauge": "Décharge", "chute": 0.2, "geste": &"cast_shield_loop",
				"rate": "Le réacteur a pris la ville. Ne lâche pas le bouton.", "relache": "Reprends-le !",
				"avant": func(r) -> void:
					Game.player.set_suited(true)
					if r.actor(&"aiguilleur") == null: r.npc(&"aiguilleur", &"aiguilleur", [&"tour_helion_toit", Vector3(0, 0, -5)], &"cower_loop"),
				"pendant": func(_r, u: float) -> void: if fmod(u * 12.0, 1.4) < 0.02: Game.missions.quake(0.25 + u * 0.4),
				"radio": [["samir", "Il s'emballe ! Tout remonte vers toi !"], ["noctis", "Laisse-le venir."]]},
			{"type": &"choix", "cle": &"helion", "question": "Le champ se referme sur Hélion. Il ne crie même pas.",
				"options": [[&"sauver", "Le sortir de là", "Il répondra de tout, devant tout le monde."], [&"laisser", "Fermer le champ d'abord", "La ville passe avant lui."]]},
			{"type": &"scene", "si": func(_r) -> bool: return Game.missions.progress.choices.get(&"helion", &"") == &"sauver", "musique": &"calme", "heure": 6.6,
				"plans": [{"sur": &"joueur", "de": Vector3(2.2, 1.4, -3.2), "a": Vector3(1.4, 1.5, -2.6), "vise": Vector3(0, 1.3, 0), "duree": 8.0, "fov": 38.0}],
				"lignes": [["aiguilleur", "Pourquoi ?"], ["noctis", "Parce que vous avez dit que quelqu'un déraille toujours."], ["noctis", "Pas aujourd'hui."]]},
			{"type": &"scene", "si": func(_r) -> bool: return Game.missions.progress.choices.get(&"helion", &"") == &"laisser", "musique": &"calme", "heure": 6.6,
				"plans": [{"sur": &"joueur", "de": Vector3(2.2, 1.4, -3.2), "a": Vector3(1.4, 1.5, -2.6), "vise": Vector3(0, 1.3, 0), "duree": 8.0, "fov": 38.0}],
				"avant": func(r) -> void: Game.missions.flash(Color(0.8, 0.85, 1.0), 2.0); if r.actor(&"aiguilleur"): r.actor(&"aiguilleur").queue_free(),
				"lignes": [["samir", "Hélion ?"], ["noctis", "Il y avait huit cent mille personnes en bas."], ["samir", "…Oui. Je sais."]]},
			{"type": &"scene", "musique": &"triomphe", "heure": 7.1, "meteo": &"clair",
				"plans": [
					{"sur": &"joueur", "de": Vector3(-1.4, 1.8, 3.2), "a": Vector3(-3.4, 4.0, 9.0), "vise": Vector3(0, 1.4, -6), "duree": 9.0, "fov": 46.0, "doux": false},
					{"sur": &"tour_helion_toit", "de": Vector3(30, 14, 40), "a": Vector3(60, 34, 80), "vise": Vector3(0, -6, 0), "duree": 10.0, "fov": 50.0, "doux": false, "mur": false}],
				"lignes": [["maya", "Noé ? Le soleil se lève. Tu le vois, d'où tu es ?"], ["noctis", "Je le vois."], ["maya", "Tu es descendu manger ?"], ["noctis", "Pas encore."], ["maya", "J'ai fait trop de pâtes."], ["noctis", "J'arrive."]]},
		]}
