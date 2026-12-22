extends RefCounted
## Textes et emplacements de ce qui se trouve en ville. Emplacements relatifs aux lieux nommés, résolus quand le joueur approche.
const JOURNALS := [
	["Journal 1 : le nom", "« Mon grand-père posait des rails. Mon père les vendait. Moi, je veux qu'on n'en ait plus besoin. »  M. H."],
	["Journal 2 : le premier essai", "« La limaille s'est levée toute seule, comme des poils sur un bras. Personne n'a parlé pendant une minute. Ribes a dit : on recommence. »"],
	["Journal 3 : la fibre", "« Le textile répond au réacteur. Il se retend quand on le blesse. Anton l'appelle Noctis, parce qu'il ne bouge que la nuit, quand on coupe les lampes. »"],
	["Journal 4 : note de service", "« Le circuit trois fuit encore. La maintenance demande un arrêt de six heures. Refusé. »"],
	["Journal 5 : Anton", "« Leduc dit entendre le réacteur chez lui, à onze kilomètres. Lui conseiller des vacances. »"],
	["Journal 6 : la porte", "« L'accord ne marche que sur ce qui est mort. Il faut un vivant au milieu pour tenir le reste. J'ai rayé cette phrase. Je la réécris. »"],
	["Journal 7 : la caserne", "« Exercice incendie reporté pour la quatrième fois. La capitaine Karam est venue crier dans mon bureau. Elle a raison. Reporté. »"],
	["Journal 8 : la veille", "« Demain. Cent dix pour cent. Si ça tient dix secondes, on n'aura plus jamais d'accident de train dans ce pays. Dix secondes. »"],
	["Journal 9 : après", "« Je me suis réveillé sous quatre tonnes d'acier et elles ne pesaient rien. J'ai pleuré, je crois. De soulagement. »"],
	["Journal 10 : le technicien", "« Il manque un corps et il manque l'armure. Je sais compter jusqu'à un. »"],
]
const SECRETS := [
	["Le transat", "Un transat, une glacière vide, un mot : « Reviens quand tu veux. » Quelqu'un vient ici tous les soirs."],
	["Les pigeons de M. Paul", "Douze pigeons bagués, douze prénoms à la craie. Le huitième s'appelle Noctis. C'est récent."],
	["La fresque", "Une silhouette noire, peinte sur la cheminée. Les épaules sont trop larges. Il faudra lui dire."],
	["Le potager", "Des tomates à quarante mètres du sol. Un panneau : « Servez-vous, laissez-en. »"],
	["Deux alliances", "Gravées sur le parapet : « L. et A., on s'est dit oui ici parce que la mairie était en grève. »"],
	["La radio de Samir", "Un vieux relais bricolé, son écriture sur le scotch. Il écoutait déjà la ville avant toi."],
	["Le ballon", "Un ballon coincé depuis des années. Tu le renvoies dans la cour. En bas, ça hurle de joie."],
	["La vue", "D'ici, on voit le labo, la tour et la fenêtre de Maya. Les trois sont allumés."],
]
const FRAGMENTS := ["Épaule gauche", "Plaque de gorge", "Nervure dorsale", "Rotule", "Phalange", "Maille du cou", "Bord de masque", "Attache de cape", "Plaque sternale", "Coude", "Talon", "Le cœur froid"]
## [identifiant, genre, numéro, lieu, rayon mini, rayon maxi, sur un toit]
const SPOTS := [
	[&"frag_0", &"fragment", 0, &"labo_helion", 8.0, 24.0, false], [&"frag_1", &"fragment", 1, &"place_centrale", 25.0, 90.0, true], [&"frag_2", &"fragment", 2, &"port_grues", 10.0, 40.0, false],
	[&"frag_3", &"fragment", 3, &"hopital", 20.0, 80.0, true], [&"frag_4", &"fragment", 4, &"parc_kiosque", 14.0, 40.0, false], [&"frag_5", &"fragment", 5, &"banque", 20.0, 90.0, true],
	[&"frag_6", &"fragment", 6, &"stade_toit", 2.0, 14.0, false], [&"frag_7", &"fragment", 7, &"phare", 4.0, 18.0, false], [&"frag_8", &"fragment", 8, &"chantier", 6.0, 24.0, false],
	[&"frag_9", &"fragment", 9, &"commissariat", 20.0, 90.0, true], [&"frag_10", &"fragment", 10, &"pont_milieu", 2.0, 16.0, false], [&"frag_11", &"fragment", 11, &"tour_helion_toit", 2.0, 10.0, false],
	[&"jour_0", &"journal", 0, &"labo_helion", 6.0, 18.0, false], [&"jour_1", &"journal", 1, &"entrepot", 6.0, 22.0, false], [&"jour_2", &"journal", 2, &"villa_quai", 5.0, 20.0, false],
	[&"jour_3", &"journal", 3, &"metro_entree", 6.0, 24.0, false], [&"jour_4", &"journal", 4, &"parc_kiosque", 6.0, 26.0, false], [&"jour_5", &"journal", 5, &"tour_helion_parvis", 20.0, 90.0, true],
	[&"jour_6", &"journal", 6, &"caserne", 5.0, 22.0, false], [&"jour_7", &"journal", 7, &"chantier", 8.0, 28.0, false], [&"jour_8", &"journal", 8, &"port_grues", 14.0, 46.0, false], [&"jour_9", &"journal", 9, &"appartement_noe", 20.0, 80.0, true],
	[&"secret_0", &"secret", 0, &"appartement_noe", 15.0, 90.0, true], [&"secret_1", &"secret", 1, &"place_centrale", 40.0, 130.0, true], [&"secret_2", &"secret", 2, &"banque", 40.0, 130.0, true], [&"secret_3", &"secret", 3, &"hopital", 40.0, 130.0, true],
	[&"secret_4", &"secret", 4, &"commissariat", 30.0, 130.0, true], [&"secret_5", &"secret", 5, &"metro_entree", 20.0, 110.0, true], [&"secret_6", &"secret", 6, &"caserne", 20.0, 120.0, true], [&"secret_7", &"secret", 7, &"tour_helion_parvis", 40.0, 140.0, true],
]
## [identifiant, titre, départ, passages, temps or / argent / bronze]
const RACES := [
	[&"defi_parc", "Au ras des arbres", &"parc_kiosque", [&"place_centrale", &"banque"], [16.0, 24.0, 40.0]],
	[&"defi_port", "La ronde des grues", &"port_grues", [&"entrepot", &"phare"], [17.0, 26.0, 42.0]],
	[&"defi_tour", "Plein ciel", &"tour_helion_parvis", [&"tour_helion_toit", &"stade_toit"], [19.0, 28.0, 45.0]],
	[&"defi_pont", "Sous le vent du pont", &"pont_milieu", [&"villa_quai", &"phare"], [19.0, 28.0, 46.0]],
	[&"defi_ville", "Traversée", &"hopital", [&"commissariat", &"chantier", &"caserne"], [26.0, 38.0, 60.0]],
]
const THANKS := ["Hé, merci !", "C'est lui ! C'est vraiment lui !", "Ma mère va jamais me croire.", "On vous doit un café !", "Et la cape, elle vient d'où ?", "Restez dans le quartier !", "Merci. Vraiment."]
