extends RefCounted
## Progression du joueur : expérience, compétences, teintes, réputation, objets, choix.
signal changed
signal level_up(level: int)
signal reputation_up(title: String)

const SKILLS := {
	&"courants": {"branche": "Vol", "nom": "Courants porteurs", "texte": "Voler vite recharge l'énergie.", "avant": &"", "icone": "wind"},
	&"vitesse": {"branche": "Vol", "nom": "Fil d'air", "texte": "Course et vol 12 % plus rapides.", "avant": &"courants", "icone": "chevrons-up"},
	&"seisme": {"branche": "Vol", "nom": "Point d'impact", "texte": "Un atterrissage brutal renverse tout dans un rayon de 8 m.", "avant": &"vitesse", "icone": "meteor"},
	&"rapace": {"branche": "Vol", "nom": "Œil de rapace", "texte": "Les objets cachés à moins de 400 m apparaissent sur la carte.", "avant": &"seisme", "icone": "eye"},
	&"poings": {"branche": "Combat", "nom": "Poings denses", "texte": "Coups de poing et de pied 20 % plus forts.", "avant": &"", "icone": "poing"},
	&"lecture": {"branche": "Combat", "nom": "Lire le geste", "texte": "Les attaques adverses s'annoncent un tiers plus tôt.", "avant": &"poings", "icone": "focus-2"},
	&"cadence": {"branche": "Combat", "nom": "Cadence", "texte": "À partir de cinq coups enchaînés, chaque coup rend un peu de vie.", "avant": &"lecture", "icone": "heart"},
	&"cuirasse": {"branche": "Combat", "nom": "Mailles serrées", "texte": "L'armure absorbe 20 % de dégâts en plus.", "avant": &"cadence", "icone": "parade"},
	&"cellules": {"branche": "Pouvoirs", "nom": "Cellules solaires", "texte": "L'énergie remonte plus vite, de jour comme de nuit.", "avant": &"", "icone": "solaire"},
	&"recharge": {"branche": "Pouvoirs", "nom": "Recharge vive", "texte": "Les pouvoirs reviennent 30 % plus tôt.", "avant": &"cellules", "icone": "refresh"},
	&"resonance": {"branche": "Pouvoirs", "nom": "Résonance", "texte": "Pouvoirs 25 % plus puissants.", "avant": &"recharge", "icone": "onde"},
	&"reprise": {"branche": "Pouvoirs", "nom": "Reprise", "texte": "Chaque adversaire neutralisé rend 12 points d'énergie.", "avant": &"resonance", "icone": "bolt"},
}
const TINTS := {
	&"nuit": {"nom": "Nuit", "armure": Color(1, 1, 1, 0), "couleur": Color(1, 1, 1), "apercu": Color("3b4657"), "texte": "La teinte d'origine."},
	&"cuivre": {"nom": "Cuivre brûlé", "armure": Color(0.46, 0.17, 0.07, 0.9), "couleur": Color(1.0, 0.62, 0.45), "apercu": Color("a5573a"), "texte": "Termine l'acte I."},
	&"ivoire": {"nom": "Ivoire", "armure": Color(0.80, 0.76, 0.66, 0.9), "couleur": Color(1.0, 0.94, 0.80), "apercu": Color("e5dcc6"), "texte": "Réunis les 12 fragments d'armure."},
	&"abysse": {"nom": "Abysse", "armure": Color(0.03, 0.30, 0.40, 0.9), "couleur": Color(0.38, 0.82, 1.0), "apercu": Color("1f7f99"), "texte": "Termine l'histoire."},
}
const RANKS := [[0, "Inconnu"], [15, "Rumeur"], [40, "Silhouette"], [80, "Protecteur"], [140, "Gardien de Port Azur"]]
const DIFFICULTIES := [
	{"nom": "Récit", "texte": "Pour suivre l'histoire. Les coups font peu de mal.", "degats": 0.45, "vie": 0.75, "annonce": 1.35, "cadence": 1.3},
	{"nom": "Héros", "texte": "L'équilibre prévu.", "degats": 1.0, "vie": 1.0, "annonce": 1.0, "cadence": 1.0},
	{"nom": "Légende", "texte": "Adversaires vifs, coups lourds, peu de temps pour réagir.", "degats": 1.6, "vie": 1.3, "annonce": 0.75, "cadence": 0.75},
]
const MAX_LEVEL := 20

var xp := 0
var level := 1
var points := 0
var skills := {}
var tint: StringName = &"nuit"
var tints := {&"nuit": true}
var reputation := 0
var difficulty := 1
var done := {}            # missions terminées -> nombre de fois
var choices := {}
var found := {}           # objets -> true
var medals := {}          # défi -> meilleur temps
var stats := {"secondes": 0.0, "neutralises": 0, "sauves": 0, "delits": 0, "defaites": 0}

static func need(l: int) -> int: return 120 + (l - 1) * 70

func gain(n: int) -> void:
	if level >= MAX_LEVEL: return
	xp += n
	while level < MAX_LEVEL and xp >= need(level):
		xp -= need(level)
		level += 1
		points += 1
		level_up.emit(level)
	if level >= MAX_LEVEL: xp = 0
	changed.emit()

func has(s: StringName) -> bool: return skills.get(s, false)

func can_buy(s: StringName) -> bool:
	var before: StringName = SKILLS[s].avant
	return points > 0 and not has(s) and (before == &"" or has(before))

func buy(s: StringName) -> bool:
	if not can_buy(s): return false
	points -= 1
	skills[s] = true
	changed.emit()
	return true

func max_health() -> float: return 100.0 + (level - 1) * 6.0

func rank() -> String:
	var r: String = RANKS[0][1]
	for k in RANKS: if reputation >= k[0]: r = k[1]
	return r

func rank_ratio() -> float:
	for i in RANKS.size() - 1:
		if reputation < RANKS[i + 1][0]: return inverse_lerp(RANKS[i][0], RANKS[i + 1][0], reputation)
	return 1.0

func respect(n: int) -> void:
	var before := rank()
	reputation = maxi(0, reputation + n)
	if n > 0 and rank() != before: reputation_up.emit(rank())
	changed.emit()

func unlock_tint(t: StringName) -> bool:
	if tints.get(t, false): return false
	tints[t] = true
	changed.emit()
	return true

func diff() -> Dictionary: return DIFFICULTIES[clampi(difficulty, 0, 2)]

func to_dict() -> Dictionary:
	return {"xp": xp, "niveau": level, "points": points, "competences": _keys(skills), "teinte": String(tint), "teintes": _keys(tints),
		"reputation": reputation, "difficulte": difficulty, "missions": _plain(done), "choix": _plain(choices), "objets": _keys(found), "defis": _plain(medals), "stats": stats.duplicate()}

func from_dict(d: Dictionary) -> void:
	xp = maxi(0, int(d.get("xp", 0)))
	level = clampi(int(d.get("niveau", 1)), 1, MAX_LEVEL)
	points = maxi(0, int(d.get("points", 0)))
	skills = _subset(d.get("competences", []), SKILLS)
	tints = _subset(d.get("teintes", []), TINTS)
	tints[&"nuit"] = true
	tint = StringName(str(d.get("teinte", "nuit")))
	if not tints.has(tint): tint = &"nuit"
	reputation = maxi(0, int(d.get("reputation", 0)))
	difficulty = clampi(int(d.get("difficulte", 1)), 0, 2)
	done = _names(d.get("missions", {}), true)
	choices = _names(d.get("choix", {}), false)
	medals = _names(d.get("defis", {}), false)
	found = {}
	for k in _array(d.get("objets", [])): found[StringName(str(k))] = true
	var s = d.get("stats", {})
	if s is Dictionary:
		for k in stats: stats[k] = type_convert(s.get(k, stats[k]), typeof(stats[k]))
	changed.emit()

static func _array(v) -> Array: return v if v is Array else []
static func _keys(d: Dictionary) -> Array: return d.keys().filter(func(k): return d[k]).map(func(k): return String(k))
static func _plain(d: Dictionary) -> Dictionary:
	var o := {}
	for k in d: o[String(k)] = String(d[k]) if d[k] is StringName else d[k]
	return o
static func _subset(list, allowed: Dictionary) -> Dictionary:
	var o := {}
	for k in _array(list):
		if allowed.has(StringName(str(k))): o[StringName(str(k))] = true
	return o
static func _names(d, whole: bool) -> Dictionary:
	var o := {}
	if d is Dictionary:
		for k in d: o[StringName(k)] = int(d[k]) if whole else d[k]
	return o
