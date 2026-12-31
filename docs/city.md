# Port Azur, la ville

`City` (`city/city.gd`) construit et anime toute la ville. Une seule scène suffit : `var v := City.new(); add_child(v); await v.setup()`. L'API est celle de `docs/CONTRATS.md`.

## Plan

Environ 1 km² dense dans un monde de ±1500 m. La place Centrale est à l'origine, le nord vers -Z, les rues à y = 6 et le plateau de La Butte à y = 14.

| Quartier | Situation | Caractère |
|---|---|---|
| Centre | autour de l'origine | immeubles de pierre, boutiques, avenues plantées, giratoire |
| Quartier Hélion | est | tours, parvis, tour Hélion (repère d'environ 260 m) |
| La Butte | nord-ouest | brique et enduit, tuiles, ruelles, escaliers |
| Les Jacarandas | nord-est | résidences, jardins, stade |
| Front de mer | sud | plage courbe, promenade, palmiers |
| Les Docks | sud-est | entrepôts, terminal à conteneurs, portiques, cargo |
| Rive des Pins | ouest, au-delà du bras de mer | villas, pinède, phare, reliée par le pont des Embruns |

## Lieux nommés (`place(id)`)

| Identifiant | Nom | x | y | z |
|---|---|---|---|---|
| `appartement_noe` | Appartement de Noé | -241.5 | 14.1 | -451.8 |
| `banque` | Banque des Arsenaux | 88.9 | 6.1 | -22.6 |
| `caserne` | Caserne des sapeurs-pompiers | 135.4 | 6.1 | -570.0 |
| `commissariat` | Commissariat central | 197.2 | 6.1 | -219.1 |
| `chantier` | Chantier Volta | 468.2 | 6.1 | -90.3 |
| `entrepot` | Entrepôt 7 | 738.0 | 6.1 | 493.0 |
| `hopital` | Hôpital Saint-Elme | 243.4 | 6.1 | -545.9 |
| `labo_helion` | Laboratoires Hélion | 621.0 | 6.1 | 80.0 |
| `metro_entree` | Métro Kiosque | -206.4 | 6.1 | 50.5 |
| `parc_kiosque` | Kiosque du parc | -318.0 | 6.1 | 149.0 |
| `phare` | Phare de la Lône | -1180.0 | 22.6 | 518.0 |
| `place_centrale` | Place de l'Horloge | 0.0 | 6.3 | -13.0 |
| `pont_milieu` | Pont des Embruns | -736.9 | 19.1 | 76.5 |
| `port_grues` | Portiques du port | 528.0 | 6.1 | 436.0 |
| `stade_toit` | Toit du stade | 597.9 | 29.7 | -311.4 |
| `tour_helion_parvis` | Parvis Hélion | 244.0 | 6.1 | -104.0 |
| `tour_helion_toit` | Toit de la tour Hélion | 241.0 | 253.1 | -150.0 |
| `villa_quai` | Villa du quai | -932.7 | 8.0 | 196.1 |

Départ du joueur : (0 ; 6,2 ; 60).

## Méthodes ajoutées au contrat

- `path_on_roads(a, b)` : itinéraire sur les voies, pour un véhicule suivi.
- `affoler(p, rayon)` : fait fuir les passants seulement ; `scare` agit aussi sur les voitures.
- `conducteur(transform)` : fait descendre un conducteur d'une voiture saisie.
- `map_texture()` couvre x de -1280 à 960 et z de -1120 à 1120 ; `world_to_map` donne la position correspondante de 0 à 1.

## Organisation

| Fichier | Rôle |
|---|---|
| `city.gd` | API, chargement, qualité |
| `secteurs.gd` | secteurs de 128 m, détail et masse, fondu tramé, ombres, occlusion |
| `ciel.gd` | heure, météo, soleil, brume, exposition |
| `reseau.gd` | rues, quartiers, surfaces, trottoirs et chemins piétons |
| `circulation.gd`, `voiture.gd` | trafic, feux, stationnement, voitures physiques |
| `passants.gd`, `passant.gd` | passants proches (Avatar) et foule |
| `decor.gd` | mobilier, arbres, halos, oiseaux, pluie |
| `paquet.gd` | lecture des données compressées |
| `data/`, `tex/`, `shaders/` | géométrie, textures, matières |

Chaque secteur a un détail (environ 85 m autour du joueur en qualité 1) et une masse visible à toute distance, dont les menus triangles disparaissent à 260 ou 360 m. Il n'y a pas de troisième maillage de silhouette. Les bâtiments projettent leur ombre réelle de près ; au-delà, l'ombre vient d'une carte des hauteurs.

`Game.settings.qualite` (0, 1, 2) règle le nombre de voitures (26/40/54), d'avatars proches (5/9/14), de passants (36/60/84), le rayon de détail (62/85/110 m) et la portée des ombres (55/78/100 m).

## Régénérer

`tools/city/construire.sh` lance toutes les étapes ; `ETAPES="sol pack fiche import"` n'en lance que certaines, `PAQUETS="bat"` ne réécrit qu'une famille. Les images sources sont attendues dans `VILLE_SRC`, les polices dans `VILLE_FONTS`, les intermédiaires dans `VILLE_TMP`. Le script ne doit pas être modifié pendant qu'il tourne.

## Contrôler

- `godot --headless --fixed-fps 60 --script tests/run.gd -- res://tests/city_test.gd` : sol, lieux, bâtiments, faces coplanaires, API, voitures, 120 s de circulation dans quatre quartiers. `VILLE_TOUT=1` étend la recherche de faces coplanaires à tous les secteurs. Le seuil est de 0,10 m² de recouvrement.
- `tools/godot.sh --path . --script tests/run.gd -- res://tools/city/captures.gd DOSSIER "nom:x,y,z,lacet,tangage,heure[,météo[,champ]]"` : captures et appels de dessin.
- `res://tools/city/mesures.gd` : triangles et appels par famille.
