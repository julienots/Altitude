extends RefCounted
## Tableau des sons. Les lignes SONS sont produites par tools/audio/fabriquer.py : modifier les recettes, pas ce fichier.
## ALIAS se complète à la main dans tools/audio/catalogue.modele.gd.

enum {N, EXT, DB, PITCH, VOL, REACH, PRIO, VOICES, GAP, BUS, LOOP}

## Portée : [unit_size, distance maximale, distance où l'air commence à étouffer les aigus]
const REACH_TABLE: Dictionary[StringName, Array] = {
	&"proche": [3.5, 38.0, 14.0],
	&"moyen": [7.0, 90.0, 35.0],
	&"fort": [13.0, 190.0, 60.0],
	&"tres_fort": [22.0, 700.0, 140.0],
}

const SOUNDS: Dictionary[StringName, Array] = {
	# SONS
}

const ALIAS: Dictionary[StringName, StringName] = {
	# Genres de FX.impact
	&"punch": &"coup_chair", &"kick": &"pied_chair", &"beam": &"solaire_impact", &"shock": &"onde_detonation", &"metal": &"metal_choc",
	&"fire": &"feu_impact", &"ice": &"glace_impact", &"bullet": &"balle_impact", &"landing": &"atterrissage_lourd", &"glass": &"verre_bris",
	&"concrete": &"beton_impact", &"stone": &"beton_impact", &"wood": &"bois_bris", &"water": &"plouf", &"electric": &"decharge", &"arcane": &"arcane_impact",
	&"impact_punch": &"coup_chair", &"impact_kick": &"pied_chair", &"impact_beam": &"solaire_impact", &"impact_shock": &"onde_detonation",
	&"impact_metal": &"metal_choc", &"impact_fire": &"feu_impact", &"impact_ice": &"glace_impact", &"impact_bullet": &"balle_impact",
	&"impact_landing": &"atterrissage_lourd", &"impact_glass": &"verre_bris", &"impact_concrete": &"beton_impact",
	# Attaques des boss
	&"braise_jet": &"feu_jet_boucle", &"braise_boules": &"feu_boule", &"braise_nova": &"feu_nova", &"braise_pluie": &"feu_pluie",
	&"jet": &"feu_jet_boucle", &"boules": &"feu_boule", &"nova": &"feu_nova", &"feu_jet": &"feu_jet_boucle",
	&"givre_souffle": &"glace_souffle_boucle", &"givre_pics": &"glace_pic", &"givre_mur": &"glace_mur", &"givre_blizzard": &"glace_blizzard_boucle",
	&"souffle": &"glace_souffle_boucle", &"pics": &"glace_pic", &"mur": &"glace_mur", &"blizzard": &"glace_blizzard_boucle",
	&"glace_souffle": &"glace_souffle_boucle", &"glace_blizzard": &"glace_blizzard_boucle",
	&"aiguilleur_metal": &"metal_lancer", &"aiguilleur_drones": &"drone_alerte", &"aiguilleur_impulsion": &"impulsion", &"aiguilleur_seisme": &"seisme",
	&"drones": &"drone_alerte", &"drone": &"drone_boucle",
	# Pouvoirs et transformation
	&"solaire": &"solaire_boucle", &"onde": &"onde_detonation", &"arcane_bouclier": &"arcane_boucle", &"bouclier": &"arcane_boucle",
	&"solaire_brulure": &"solaire_brulure_boucle", &"transformation": &"transfo_impulsion", &"transfo_filaments": &"transfo_filaments_boucle",
	&"transfo_debut": &"transfo_impulsion", &"transfo_fin": &"transfo_complete", &"casque": &"transfo_casque", &"plaque": &"transfo_plaque",
	# Noms employés par fx/
	&"solaire_tir": &"solaire_impact", &"onde_impact": &"onde_detonation", &"plongeon_onde": &"frappe_sol", &"metal_leve": &"metal_soulevement", &"metal_lance": &"metal_lancer",
	&"arcane_brise": &"arcane_fermeture", &"pouvoir_refuse": &"energie_vide", &"verre_brise": &"verre_bris", &"vitres_tremblent": &"verre_eclats",
	&"transfo_contact": &"transfo_plaque", &"transfo_plaques": &"transfo_plaque", &"transfo_nanofibres": &"transfo_filaments_boucle", &"transfo_cape": &"cape_claquement", &"transfo_inverse": &"transfo_retour",
	&"braise_souffle_charge": &"feu_boule", &"braise_boule": &"feu_boule", &"braise_nova_charge": &"solaire_charge",
	&"givre_inspire": &"onde_charge", &"givre_craque": &"glace_pic", &"givre_pic": &"glace_pic", &"givre_brise": &"glace_bris",
	&"drone_moteur": &"drone_boucle", &"drone_vise": &"drone_alerte", &"drone_appel": &"drone_alerte", &"drone_abattu": &"drone_destruction",
	&"aiguilleur_charge": &"impulsion_charge", &"aiguilleur_grondement": &"seisme_boucle",
	# Déplacements et combat
	&"atterrissage": &"atterrissage_leger", &"land_light": &"atterrissage_leger", &"land_heavy": &"atterrissage_lourd", &"takeoff": &"decollage",
	&"boom": &"mur_du_son", &"bang": &"mur_du_son", &"cape": &"cape_claquement", &"accelere": &"vol_acceleration", &"pas": &"pas_asphalte", &"course": &"course_asphalte",
	&"saut": &"saut_asphalte", &"coup": &"coup_chair", &"pied": &"pied_chair", &"uppercut": &"coup_lourd", &"ground_slam": &"frappe_sol", &"dodge": &"esquive", &"block": &"parade",
	&"voix_effort": &"voix_effort_h", &"voix_douleur": &"voix_douleur_h", &"voix_mort": &"voix_mort_h", &"cri": &"cri_peur_f", &"cri_peur": &"cri_peur_f", &"chute": &"chute_corps",
	# Monde
	&"explosion": &"explosion_proche", &"klaxon": &"voiture_klaxon", &"coup_feu": &"pistolet_tir", &"tir": &"pistolet_tir", &"pistolet": &"pistolet_tir",
	&"sirene": &"sirene_police_boucle", &"sirene_police": &"sirene_police_boucle", &"sirene_pompier": &"sirene_pompier_boucle", &"sirene_ambulance": &"sirene_ambulance_boucle",
	&"alarme": &"alarme_boucle", &"voiture_alarme": &"voiture_alarme_boucle", &"voiture_moteur": &"voiture_moteur_boucle", &"moteur": &"voiture_moteur_boucle",
	&"helicoptere": &"helicoptere_boucle", &"foule": &"foule_boucle", &"foule_panique": &"foule_panique_boucle", &"pluie": &"pluie_boucle", &"mer": &"mer_boucle",
	&"vent": &"vent_boucle", &"feu": &"feu_boucle", &"incendie": &"feu_boucle", &"verre": &"verre_bris", &"vitre": &"verre_bris", &"beton": &"beton_impact", &"tole": &"tole_impact",
	&"effondrement": &"beton_effondrement", &"freinage": &"voiture_freinage", &"ricochet": &"balle_ricochet", &"oiseaux": &"oiseaux_boucle", &"tremblement": &"seisme",
	&"impact_beton": &"beton_impact", &"coup_metal": &"tole_impact", &"coup_beton": &"beton_impact", &"coup_verre": &"verre_bris", &"coup_bois": &"bois_bris", &"impact_verre": &"verre_bris",
	&"plongeon": &"plouf", &"chat": &"miaou",
	# Interface
	&"clic": &"ui_valide", &"click": &"ui_valide", &"valide": &"ui_valide", &"retour": &"ui_retour", &"refus": &"ui_refus", &"survol": &"ui_survol", &"notification": &"ui_notification",
	&"mission": &"ui_mission", &"objectif": &"ui_objectif", &"reussite": &"ui_reussite", &"echec": &"ui_echec", &"collecte": &"ui_collecte", &"niveau": &"ui_niveau",
	&"ui_clic": &"ui_valide", &"ui_ouvrir": &"ui_valide", &"ui_fermer": &"ui_retour", &"ui_erreur": &"ui_refus", &"ui_succes": &"ui_reussite", &"ui_objet": &"ui_collecte", &"sauvegarde": &"ui_sauvegarde",
}


static func resolve(id: StringName) -> StringName:
	if SOUNDS.has(id):
		return id
	if ALIAS.has(id):
		return ALIAS[id]
	# Surface inconnue d'une ville encore en chantier : on marche quand même.
	for p in ["pas_", "course_", "saut_"]:
		if String(id).begins_with(p):
			return StringName(p + "asphalte")
	var loop := StringName(String(id) + "_boucle")
	return loop if SOUNDS.has(loop) else &""


static func paths(id: StringName) -> PackedStringArray:
	var s: Array = SOUNDS[id]
	var out := PackedStringArray()
	for i in int(s[N]):
		out.append("res://audio/sons/%s%s.%s" % [id, "_%d" % (i + 1) if int(s[N]) > 1 else "", s[EXT]])
	return out
