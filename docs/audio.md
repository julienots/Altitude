# Audio — `Sound` (audio/sound.gd)

Les identifiants ci-dessous sont **fermes** : on peut les appeler dès maintenant, le fichier son suit. Un id inconnu donne un avertissement unique et du silence.

```gdscript
Sound.at(&"coup_chair", point)                     # ponctuel 3D, variante, hauteur et niveau tirés au sort
Sound.at(&"explosion_proche", point, -3.0, 0.9)    # niveau relatif en dB, hauteur
Sound.ui(&"ui_valide")                             # non spatialisé
var p := Sound.loop(&"solaire_boucle", self)       # l'appelant règle volume_db / pitch_scale puis queue_free()
Sound.fade_free(p, 0.25)                           # libération en fondu, sans clic (à préférer à queue_free)
Sound.step(surface, position, speed, armored)      # raccourci : choisit pas_/course_, le niveau et la couche d'armure
Sound.music(&"combat")                             # menu calme tension combat boss triomphe silence
Sound.ambience({hour = 21.5, altitude = 80.0, district = "Port", rain = 0.4})   # rain 0..1 (true accepté)
Sound.wind(speed)                                  # m/s, à chaque image ou moins ; 0 pour couper
Sound.set_volume(&"Musique", 0.8)                  # Musique, Effets, Ambiance, Interface, Master
```
Les ids terminés par `_boucle` (et les sirènes, l'alarme) bouclent : les lancer avec `Sound.loop`. Par `Sound.at`, une boucle est jouée une seule fois sur 3 s environ puis s'éteint.
« × n » = nombre de variantes.

## Déplacements
Surfaces : `asphalte beton herbe metal bois sable eau verre gravier` (les valeurs de `City.surface`).

| id | usage |
|---|---|
| `pas_<surface>` × 5 | marche |
| `course_<surface>` × 5 | course, sprint |
| `saut_<surface>` × 2 | impulsion du saut |
| `pas_armure` × 5 | couche métallique ajoutée au pas de Noctis en armure |
| `atterrissage_leger` × 4 · `atterrissage_lourd` × 4 | réception ; lourd = genou au sol, sol qui cède |
| `plouf` × 3 | entrée dans l'eau |

## Combat
| id | usage |
|---|---|
| `coup_air` × 5 · `pied_air` × 4 | coup dans le vide, à l'élan |
| `coup_chair` × 6 · `pied_chair` × 5 | impact sur un corps |
| `coup_armure` × 5 · `pied_armure` × 4 | impact sur armure, drone, plaque |
| `coup_lourd` × 4 | uppercut, dernier coup de l'enchaînement |
| `frappe_sol` × 3 | ground_slam |
| `parade` × 4 · `parade_parfaite` × 2 | |
| `esquive` × 4 | |
| `chute_corps` × 4 | knockdown, ragdoll |
| `voix_effort_h` × 6 · `voix_effort_f` × 4 | effort du coup |
| `voix_douleur_h` × 6 · `voix_douleur_f` × 4 | encaissement |
| `voix_mort_h` × 3 · `voix_mort_f` × 2 | mise hors de combat |
| `cri_peur_h` × 2 · `cri_peur_f` × 3 | civils |

## Vol
| id | usage |
|---|---|
| `decollage` × 3 | poussée au sol |
| `vol_acceleration` × 3 | passage en vol rapide |
| `vol_freinage` × 2 | arrêt brusque en l'air |
| `mur_du_son` × 2 | franchissement |
| `vol_frolement` × 3 | façade frôlée à grande vitesse |
| `cape_claquement` × 5 | battement de tissu |

Le vent continu est géré par `Sound.wind`.

## Transformation
| id | usage |
|---|---|
| `transfo_impulsion` × 1 | départ, onde grave au torse |
| `transfo_filaments_boucle` | nanofibres qui courent, tant que le front avance |
| `transfo_plaque` × 6 | une plaque se verrouille |
| `transfo_casque` × 1 | fermeture du casque |
| `transfo_complete` × 1 | armure scellée, mise sous tension |
| `transfo_retour` × 1 | l'armure se rétracte |
| `armure_servo` × 4 | petit mouvement d'armure |

## Pouvoirs
| id | usage |
|---|---|
| `solaire_charge` · `solaire_boucle` · `solaire_impact` × 3 · `solaire_brulure_boucle` · `solaire_fin` | faisceau ; brulure = matière qui fond au point d'impact |
| `onde_charge` · `onde_detonation` × 2 · `onde_queue` × 2 | onde de choc |
| `metal_soulevement` × 2 · `metal_boucle` · `metal_grincement` × 4 · `metal_lancer` × 3 · `metal_choc` × 4 | télékinésie |
| `arcane_ouverture` · `arcane_boucle` · `arcane_impact` × 3 · `arcane_parade` × 3 · `arcane_fermeture` | bouclier |
| `eveil` · `eveil_boucle` · `eveil_fin` | éveil |
| `energie_vide` · `energie_pleine` | jauge |

## Boss et ennemis
| id | usage |
|---|---|
| `feu_boucle` · `feu_jet_boucle` · `feu_boule` × 3 · `feu_impact` × 3 · `feu_nova` · `feu_pluie` × 2 | Braise, incendies |
| `glace_souffle_boucle` · `glace_blizzard_boucle` · `glace_pic` × 4 · `glace_mur` × 2 · `glace_bris` × 4 · `glace_impact` × 3 | Givre |
| `drone_boucle` · `drone_tir` × 4 · `drone_alerte` · `drone_destruction` × 2 | drones |
| `decharge` × 4 · `decharge_boucle` · `impulsion_charge` · `impulsion` | électricité, impulsion |
| `seisme` · `seisme_boucle` | séisme |
| `alerte_attaque` | anticipation d'une attaque de boss |

## Destruction
| id | usage |
|---|---|
| `explosion_proche` × 4 · `explosion_lointaine` × 3 | `at` bascule seul vers la version lointaine au-delà de 130 m |
| `explosion_voiture` × 2 | |
| `verre_bris` × 4 · `verre_eclats` × 3 | |
| `beton_impact` × 4 · `beton_effondrement` × 2 | |
| `tole_impact` × 5 · `tole_froissement` × 3 | |
| `debris` × 4 | gravats qui retombent |
| `bois_bris` × 3 | |

## Rue
| id | usage |
|---|---|
| `voiture_moteur_boucle` · `voiture_roule_boucle` | ralenti ; en marche (pitch 0,8 à 1,6 selon la vitesse) |
| `voiture_passage` × 3 · `voiture_klaxon` × 3 · `voiture_freinage` × 2 · `voiture_porte` × 2 · `voiture_choc` × 3 | |
| `voiture_alarme_boucle` | |
| `sirene_police_boucle` · `sirene_pompier_boucle` · `sirene_ambulance_boucle` | deux-tons français |
| `helicoptere_boucle` | |
| `pistolet_tir` × 4 · `pistolet_lointain` × 2 · `pistolet_recharge` × 2 · `balle_ricochet` × 4 · `balle_impact` × 3 | |
| `foule_boucle` · `foule_panique_boucle` · `foule_acclamation` × 2 | |
| `alarme_boucle` | banque, laboratoire |
| `telephone` | vibreur et sonnerie |
| `miaou` × 4 | le chat des petites missions |

## Nature et port
`pluie_boucle` `pluie_abri_boucle` `tonnerre` × 3 `tonnerre_lointain` × 2 `mer_boucle` `ressac` × 3 `mouette` × 5 `oiseau` × 5 `oiseaux_boucle` `grillons_boucle` `port_boucle` `corne_brume` × 2 `vent_boucle` `ville_jour_boucle` `ville_nuit_boucle` `ville_haute_boucle` `chien` × 2

L'ambiance générale les joue déjà : ne les lancer que pour une source précise.

## Interface (`Sound.ui`)
`ui_survol` `ui_valide` `ui_retour` `ui_refus` `ui_onglet` `ui_pause` `ui_reprise` `ui_carte` `ui_dialogue` `ui_notification` `ui_verrouillage` `ui_mission` `ui_objectif` `ui_reussite` `ui_echec` `ui_collecte` `ui_niveau` `ui_alerte` `ui_compte` `ui_sauvegarde`

## Alias
Ces noms sont acceptés et redirigés (tableau `ALIAS` de `audio/catalogue.gd`, à compléter sur demande) :

| nom reçu | joué |
|---|---|
| `punch` `kick` `beam` `shock` `metal` `fire` `ice` `bullet` `landing` `glass` `concrete` (genres de `FX.impact`) | `coup_chair` `pied_chair` `solaire_impact` `onde_detonation` `metal_choc` `feu_impact` `glace_impact` `balle_impact` `atterrissage_lourd` `verre_bris` `beton_impact` |
| `braise_jet` `braise_boules` `braise_nova` `braise_pluie` | `feu_jet_boucle` `feu_boule` `feu_nova` `feu_pluie` |
| `givre_souffle` `givre_pics` `givre_mur` `givre_blizzard` | `glace_souffle_boucle` `glace_pic` `glace_mur` `glace_blizzard_boucle` |
| `aiguilleur_metal` `aiguilleur_drones` `aiguilleur_impulsion` `aiguilleur_seisme` | `metal_lancer` `drone_alerte` `impulsion` `seisme` |
| `impact_beton` `coup_metal` `plongeon` | `beton_impact` `tole_impact` `plouf` |
| `solaire_tir` `onde_impact` `plongeon_onde` `metal_leve` `metal_lance` `arcane_brise` `pouvoir_refuse` `verre_brise` `vitres_tremblent` | `solaire_impact` `onde_detonation` `frappe_sol` `metal_soulevement` `metal_lancer` `arcane_fermeture` `energie_vide` `verre_bris` `verre_eclats` |
| `transfo_contact` `transfo_plaques` `transfo_nanofibres` `transfo_cape` `transfo_inverse` | `transfo_plaque` `transfo_plaque` `transfo_filaments_boucle` `cape_claquement` `transfo_retour` |
| `braise_souffle_charge` `braise_boule` `braise_nova_charge` `givre_inspire` `givre_craque` `givre_pic` `givre_brise` | `feu_boule` `feu_boule` `solaire_charge` `onde_charge` `glace_pic` `glace_pic` `glace_bris` |
| `drone_moteur` `drone_vise` `drone_appel` `drone_abattu` `aiguilleur_charge` `aiguilleur_grondement` | `drone_boucle` `drone_alerte` `drone_alerte` `drone_destruction` `impulsion_charge` `seisme_boucle` |
| `explosion` `klaxon` `coup_feu` `sirene` `foule` `pluie` `mer` `clic` … | l'id évident |

## Conseils d'appel
- Pas : passer par `Sound.step`, sans atténuation supplémentaire ; les pas sont déjà calés sous le reste du mélange, un `db` de −10 les rend inaudibles.
- Boucles tenues (faisceau, souffle, blizzard) : `Sound.loop` puis `Sound.fade_free`, pas `at`.

## Méthodes supplémentaires
`Sound.duck(dB, tenue)` efface la musique · `Sound.ambience_off()` coupe l'ambiance (intérieur, menu) · `Sound.ready_ratio()` 0 à 1, avancement du préchargement · `Sound.music_state()` · `Sound.report()` voix actives et état.

## Mélange
- Bus `Musique`, `Effets` (compresseur léger), `Rue` (courte réverbération, vers Effets), `Vent` (vers Effets), `Ambiance`, `Interface`, puis un limiteur à −0,8 dB sur `Master`. Ils sont créés au lancement ; aucun fichier de bus à maintenir.
- 24 voix 3D : la plus faible (priorité, niveau perçu, âge) cède sa place. Au-delà de 8 départs dans la même image, seuls les sons de priorité 75 et plus passent.
- La musique tient environ 9 dB sous un coup franc et se creuse sous explosions, bang et ondes.
- Quartiers : `ambience` devine la mer, le port et la verdure d'après les mots du nom (`port`, `quai`, `plage`, `corniche`, `parc`, `colline`…). Table dans `_place()`.
- Musique : huit couches de 32 mesures à 100 à la noire, synchronisées à l'échantillon ; changement d'état sur la mesure, sur le temps vers `combat` et `boss`. `triomphe` se joue une fois puis revient à `calme`.
- Mise en veille Android : tout se fige à sa position, les impacts en cours sont abandonnés.

## Fabriquer et contrôler
```
ALTITUDE_SOURCES=<dossier des sources CC0> python3 tools/audio/fabriquer.py [motif…]   # sons, catalogue.gd, réglages d'import
python3 tools/audio/partition.py <sources> audio/musique [couche…]                     # musique
python3 tools/audio/credits.py <sources>                                               # docs/credits_audio.md
python3 tools/audio/controle.py [-v]                                                   # crête, niveau, raccord, silence de tête, poids
godot --headless --path . --script res://tests/audio_test.gd                           # comportement
godot --headless --path . --script res://tools/audio/ecoute.gd -- sortie.wav           # enregistre le vrai mélange d'une scène type
```
`audio/catalogue.gd` est produit : modifier les recettes (`effets_*.py`) ou `catalogue.modele.gd`.
