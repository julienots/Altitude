# Sources et licences d'Altitude 2.0

Fichier assemblé par `tools/credits.py` à partir de `docs/credits_*.md`. Aucune ressource sous licence NC, ND, SA, GPL ou AGPL.

Moteur : Godot Engine 4.7.2, licence MIT, © Juan Linietsky, Ariel Manzur et les contributeurs de Godot. Texte complet affiché à la fin du générique.

## Crédits des personnages et des animations

Tout ce qui est livré dans `characters/` vient des sources ci-dessous, transformées par les scripts de `tools/characters/`. Aucune ressource téléchargée n'est sous AGPL, GPL, NC, ND ou SA. Aucun service payant.

| Élément | Source | Licence | Usage |
|---|---|---|---|
| Corps humain de base, morphologies, expressions, yeux, sourcils, cils, dents, chevelures, vêtements, chaussures, textures de peau | MakeHuman et MPFB2 (makehumancommunity.org), lus dans leur conversion publiée par le dépôt NastyFFM/HumanGenWeb | CC0 1.0, selon le README de HumanGenWeb (maillage et morphologies) et le nom du lot « makehuman_system_assets_cc0 » d'où viennent vêtements, chevelures et peaux | Noé, Braise, Givre, l'Aiguilleur, voyous et passants ; morphologie mêlée, atlas refaits, recoloration, costumes ajoutés |
| Marche, marche vive, trot, course, attentes, une conversation | CMU Graphics Lab Motion Capture Database, conversion BVH de Bruce Hahne, dépôt una-dinosauria/cmu-mocap. Prises 09_01, 16_15, 16_21, 18_08, 82_08, 104_48, 137_23, 139_02, 140_01 | Ni CC0 ni licence nommée : « This data is free for use in research and commercial projects worldwide ». L'auteur de la conversion BVH n'ajoute aucune restriction (READMEFIRST.txt du dépôt) | Reciblées, bouclées, appuis verrouillés. Les données brutes ne sont pas dans le dépôt |
| Combat, coups reçus, chutes, relevés, esquives, gestes, sorts, sprint, vol stationnaire, assise | Mesh2Motion (mesh2motion.org), dépôt Mesh2Motion/mesh2motion-app | CC0 1.0 | Reciblées et retouchées |
| Armure et cape de Noctis | Modèle d'origine du projet, `source/noctis_1_14.glb` | Déjà présent dans le dépôt ; aucun fichier n'y documente son origine ni sa licence, à confirmer par Julien | Re-liée au squelette commun, matériaux refaits |
| Costumes de Braise, Givre et de l'Aiguilleur, foulards, bonnet, collants, relief `detail_armure.png`, poses de parade, bras croisés, abri, pointage, vol rapide | Créés pour Altitude par les scripts du dépôt | Ressource du projet | |

Remerciement demandé par l'université Carnegie Mellon :

> The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

Outils de fabrication, non embarqués dans le jeu : NumPy, SciPy, Pillow, meshoptimizer (MIT).

## Crédits de la ville

Toutes les ressources tierces entrant dans les textures de `city/` sont listées ici. Rien d'autre n'est repris : plan, bâtiments, voitures, mobilier, arbres, passants lointains, carte et enseignes sont générés par les outils de `tools/city/`. Les noms d'enseignes et de lieux sont inventés.

### Matières, feuillages, meubles et ciels (CC0 1.0, domaine public)

Obtenus par le miroir public GitHub `zuujis-cc0`. Les images d'origine sont recadrées, réétalonnées et réunies en planches ; les meubles servent uniquement à peindre les pièces vues derrière les fenêtres.

| Ressource | Origine | Licence |
|---|---|---|
| Asphalt024A | https://ambientcg.com/a/Asphalt024A | CC0 |
| Asphalt026C | https://ambientcg.com/a/Asphalt026C | CC0 |
| Bricks044 | https://ambientcg.com/a/Bricks044 | CC0 |
| Bricks060 | https://ambientcg.com/a/Bricks060 | CC0 |
| Bricks066 | https://ambientcg.com/a/Bricks066 | CC0 |
| Bricks073B | https://ambientcg.com/a/Bricks073B | CC0 |
| Concrete007 | https://ambientcg.com/a/Concrete007 | CC0 |
| Concrete042A | https://ambientcg.com/a/Concrete042A | CC0 |
| Concrete044B | https://ambientcg.com/a/Concrete044B | CC0 |
| Concrete047A | https://ambientcg.com/a/Concrete047A | CC0 |
| CorrugatedSteel007A | https://ambientcg.com/a/CorrugatedSteel007A | CC0 |
| CorrugatedSteel007C | https://ambientcg.com/a/CorrugatedSteel007C | CC0 |
| EveningSkyHDRI017B | https://ambientcg.com/a/EveningSkyHDRI017B | CC0 |
| Grass004 | https://ambientcg.com/a/Grass004 | CC0 |
| LeafSet004 | https://ambientcg.com/a/LeafSet004 | CC0 |
| LeafSet010 | https://ambientcg.com/a/LeafSet010 | CC0 |
| LeafSet013 | https://ambientcg.com/a/LeafSet013 | CC0 |
| LeafSet019 | https://ambientcg.com/a/LeafSet019 | CC0 |
| LeafSet022 | https://ambientcg.com/a/LeafSet022 | CC0 |
| LeafSet024 | https://ambientcg.com/a/LeafSet024 | CC0 |
| Paint004 | https://ambientcg.com/a/Paint004 | CC0 |
| PaintedPlaster015 | https://ambientcg.com/a/PaintedPlaster015 | CC0 |
| PavingStones070 | https://ambientcg.com/a/PavingStones070 | CC0 |
| Planks023A | https://ambientcg.com/a/Planks023A | CC0 |
| Plaster003 | https://ambientcg.com/a/Plaster003 | CC0 |
| RoofingTiles014B | https://ambientcg.com/a/RoofingTiles014B | CC0 |
| aerial_rocks_02 | https://polyhaven.com/a/aerial_rocks_02 | CC0 |
| bar_chair_round_01 | https://polyhaven.com/a/bar_chair_round_01 | CC0 |
| BarberShopChair_01 | https://polyhaven.com/a/BarberShopChair_01 | CC0 |
| bark_platanus | https://polyhaven.com/a/bark_platanus | CC0 |
| bark_willow_02 | https://polyhaven.com/a/bark_willow_02 | CC0 |
| belfast_sunset_puresky | https://polyhaven.com/a/belfast_sunset_puresky | CC0 |
| brick_wall_006 | https://polyhaven.com/a/brick_wall_006 | CC0 |
| cliff_side | https://polyhaven.com/a/cliff_side | CC0 |
| coast_sand_01 | https://polyhaven.com/a/coast_sand_01 | CC0 |
| coffee_table_round_01 | https://polyhaven.com/a/coffee_table_round_01 | CC0 |
| concrete_pavement | https://polyhaven.com/a/concrete_pavement | CC0 |
| concrete_slab_wall | https://polyhaven.com/a/concrete_slab_wall | CC0 |
| container_side | https://polyhaven.com/a/container_side | CC0 |
| damaged_plaster | https://polyhaven.com/a/damaged_plaster | CC0 |
| dining_chair_02 | https://polyhaven.com/a/dining_chair_02 | CC0 |
| drawer_cabinet | https://polyhaven.com/a/drawer_cabinet | CC0 |
| floor_pattern_02 | https://polyhaven.com/a/floor_pattern_02 | CC0 |
| granite_tile | https://polyhaven.com/a/granite_tile | CC0 |
| gravel_floor_02 | https://polyhaven.com/a/gravel_floor_02 | CC0 |
| GreenChair_01 | https://polyhaven.com/a/GreenChair_01 | CC0 |
| grey_roof_tiles_02 | https://polyhaven.com/a/grey_roof_tiles_02 | CC0 |
| hanging_industrial_lamp | https://polyhaven.com/a/hanging_industrial_lamp | CC0 |
| japanese_cedar_planks | https://polyhaven.com/a/japanese_cedar_planks | CC0 |
| kloofendal_48d_partly_cloudy_puresky | https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky | CC0 |
| large_grey_tiles | https://polyhaven.com/a/large_grey_tiles | CC0 |
| leafy_grass | https://polyhaven.com/a/leafy_grass | CC0 |
| mid_century_lounge_chair | https://polyhaven.com/a/mid_century_lounge_chair | CC0 |
| modern_arm_chair_01 | https://polyhaven.com/a/modern_arm_chair_01 | CC0 |
| modern_ceiling_lamp_01 | https://polyhaven.com/a/modern_ceiling_lamp_01 | CC0 |
| modern_coffee_table_01 | https://polyhaven.com/a/modern_coffee_table_01 | CC0 |
| modern_wooden_cabinet | https://polyhaven.com/a/modern_wooden_cabinet | CC0 |
| overcast_soil_puresky | https://polyhaven.com/a/overcast_soil_puresky | CC0 |
| painted_metal_shutter | https://polyhaven.com/a/painted_metal_shutter | CC0 |
| painted_wooden_cabinet | https://polyhaven.com/a/painted_wooden_cabinet | CC0 |
| painted_wooden_cabinet_02 | https://polyhaven.com/a/painted_wooden_cabinet_02 | CC0 |
| painted_wooden_chair_01 | https://polyhaven.com/a/painted_wooden_chair_01 | CC0 |
| palm_bark | https://polyhaven.com/a/palm_bark | CC0 |
| park_sand | https://polyhaven.com/a/park_sand | CC0 |
| pine_bark | https://polyhaven.com/a/pine_bark | CC0 |
| potted_plant_01 | https://polyhaven.com/a/potted_plant_01 | CC0 |
| potted_plant_02 | https://polyhaven.com/a/potted_plant_02 | CC0 |
| round_wooden_table_01 | https://polyhaven.com/a/round_wooden_table_01 | CC0 |
| SchoolChair_01 | https://polyhaven.com/a/SchoolChair_01 | CC0 |
| Shelf_01 | https://polyhaven.com/a/Shelf_01 | CC0 |
| side_table_01 | https://polyhaven.com/a/side_table_01 | CC0 |
| Sofa_01 | https://polyhaven.com/a/Sofa_01 | CC0 |
| sofa_02 | https://polyhaven.com/a/sofa_02 | CC0 |
| vintage_cabinet_01 | https://polyhaven.com/a/vintage_cabinet_01 | CC0 |
| wooden_bookshelf_worn | https://polyhaven.com/a/wooden_bookshelf_worn | CC0 |

### Polices (SIL Open Font License 1.1)

Dessinées dans la planche des enseignes et la carte ; aucun fichier de police n'est distribué avec la ville.

- AbrilFatface (Google Fonts)
- BebasNeue (Google Fonts)
- Cinzel (Google Fonts)
- GreatVibes (Google Fonts)
- JosefinSans (Google Fonts)
- Limelight (Google Fonts)
- Lobster (Google Fonts)
- Montserrat (Google Fonts)
- Oswald (Google Fonts)
- Pacifico (Google Fonts)
- PlayfairDisplay (Google Fonts)
- Righteous (Google Fonts)

## Crédits — effets

| Fichier | Source | Licence |
| --- | --- | --- |
| fx/tex/metal_couleur.jpg, metal_arm.jpg, metal_normale.jpg | « Rusty Metal 04 », Poly Haven — https://polyhaven.com/a/rusty_metal_04 (copie : https://github.com/zuujis-cc0/polyhaven-textures-metal), réduit à 512 px | CC0 |
| fx/tex/beton_couleur.jpg, beton_arm.jpg, beton_normale.jpg | « Concrete Wall 006 », Poly Haven — https://polyhaven.com/a/concrete_wall_006 (copie : https://github.com/zuujis-cc0/polyhaven-textures-concrete), réduit à 512 px | CC0 |
| fx/tex/explosion_*, boule_*, fumee_*, feu_* | Simulation maison, `tools/fx/simuler_fumee.py` | œuvre du projet |
| fx/tex/traces_*, bruit.png, nanofibres.png | Calcul maison, `tools/fx/textures.py` | œuvre du projet |
| fx/modeles.glb (gravats, dalle, cristal, tesson, tôle, poutrelle, tuyau, drone) | Modélisation maison, `tools/fx/modeles.py` (Blender) | œuvre du projet |
| Shaders et scripts de fx/ | écrits pour le projet | œuvre du projet |

Aucune ressource sous attribution obligatoire, NC, ND, SA ou GPL.

## Sources de `missions/` et `ui/`

| Élément | Auteur | Origine | Licence |
|---|---|---|---|
| Jost (`ui/fonts/Jost.ttf`) | Owen Earl, The Jost Project Authors | github.com/google/fonts, `ofl/jost` | SIL OFL 1.1, texte joint |
| Barlow (`ui/fonts/Barlow-*.ttf`) | Jeremy Tribby, The Barlow Project Authors | github.com/google/fonts, `ofl/barlow` | SIL OFL 1.1, texte joint |
| Icônes d'interface (`ui/icons/`) | Paweł Kuna, Tabler Icons | github.com/tabler/tabler-icons | MIT, texte joint ; épaisseur et couleur modifiées |
| Icônes de pouvoirs et de combat (`poing`, `lourd`, `esquive`, `parade`, `solaire`, `onde`, `metal`, `arcane`, `eveil`, `masque`, `civil`, `envol`, `fragment`, `anneau`, `grue`) | dessinées pour Altitude | ce dépôt | celle du projet |
| Objets 3D (`missions/models/*.glb`) | fabriqués pour Altitude par `tools/missions/modeles.py` | ce dépôt | celle du projet |
| Shaders, histoire, dialogues | écrits pour Altitude | ce dépôt | celle du projet |

## Crédits audio

Toutes les sources sont versées au domaine public sous **CC0 1.0** (https://creativecommons.org/publicdomain/zero/1.0/) : aucune attribution n'est exigée, elle est donnée par respect. Aucun fichier d'origine n'est livré tel quel : chacun est découpé, filtré, superposé à d'autres et à de la synthèse par `tools/audio/`. `tools/audio/sources.json` donne, son par son, la liste exacte des fichiers employés.

Copies consultées : `github.com/zuujis-cc0/opengameart-sound-effect*` et `opengameart-kenney-sound-effect` (index avec auteur et page OpenGameArt de chaque lot), `github.com/kapishdima/soundcn` (copies des lots Kenney). Les pages OpenGameArt et Kenney elles-mêmes n'étaient pas accessibles depuis l'atelier : la licence est celle qu'indiquent les dépôts et les fichiers de licence joints aux lots.

Écartés parce que la licence du lot contredit l'index CC0 : « Gunshot sounds » (fichier joint CC-BY 3.0), « 12 / 40 wet towel… » (fichier joint MIT et autres), « Jahrmarkt Athmo » (musique de foire de provenance inconnue).

### Musique
Composée et orchestrée pour le jeu (`tools/audio/partition.py`), jouée avec de vrais instruments échantillonnés :

| Banque | Auteur | Lien | Licence |
|---|---|---|---|
| Versilian Studios Chamber Orchestra 2, édition communautaire | Versilian Studios et contributeurs | https://github.com/sgossner/VSCO-2-CE | CC0 1.0 |
| Versilian Community Sample Library | Versilian Studios et contributeurs | https://github.com/sgossner/VCSL | CC0 1.0 |

### Enregistrements
| Lot | Auteur | Lien | Fichiers | Licence | Sons du jeu |
|---|---|---|---|---|---|
| 10 Impact/Shield Blocks | StarNinjas | https://opengameart.org/content/10-impactshield-blocks | 8 | CC0 1.0 | `arcane_impact` `arcane_parade` `parade` |
| 100 CC0 metal and wood SFX | rubberduck | https://opengameart.org/content/100-cc0-metal-and-wood-sfx | 5 | CC0 1.0 | `tole_impact` |
| 100 CC0 SFX #2 | rubberduck | https://opengameart.org/content/100-cc0-sfx-2 | 9 | CC0 1.0 | `course_eau` `course_verre` `pas_eau` `pas_verre` `saut_eau` `saut_verre` `verre_eclats` |
| 15 vocal male strain/hurt/pain/jump sounds | qubodup | https://opengameart.org/content/15-vocal-male-strainhurtpainjump-sounds | 9 | CC0 1.0 | `voix_douleur_h` `voix_effort_h` `voix_mort_h` |
| 202 More Sound Effects | OwlishMedia | https://opengameart.org/content/202-more-sound-effects | 20 | CC0 1.0 | `atterrissage_leger` `cape_claquement` `chute_corps` `decollage` `esquive` `pied_air` `transfo_casque` `transfo_filaments_boucle` `transfo_plaque` `transfo_retour` `vol_freinage` |
| 25 CC0 bang / firework SFX | rubberduck | https://opengameart.org/content/25-cc0-bang-firework-sfx | 10 | CC0 1.0 | `coup_lourd` `decollage` `drone_tir` `solaire_impact` |
| 27 Metal Audio Samples (SFX) | blacklodgegames | https://opengameart.org/content/27-metal-audio-samples-sfx | 20 | CC0 1.0 | `atterrissage_lourd` `coup_armure` `course_metal` `metal_boucle` `metal_choc` `metal_grincement` `metal_lancer` `pied_armure` `saut_metal` `tole_froissement` `transfo_complete` `transfo_plaque` |
| 33 metal clang sounds from cast iron pans | bart | https://opengameart.org/content/33-metal-clang-sounds-cast-iron-pans | 6 | CC0 1.0 | `port_boucle` |
| 35 wooden cracks/hits/destructions | qubodup | https://opengameart.org/content/35-wooden-crackshitsdestructions | 3 | CC0 1.0 | `bois_bris` |
| 37 hits/punches | qubodup | https://opengameart.org/content/37-hitspunches | 21 | CC0 1.0 | `arcane_impact` `atterrissage_lourd` `cape_claquement` `chute_corps` `coup_chair` `coup_lourd` `frappe_sol` `glace_impact` `onde_detonation` `parade` `pied_chair` |
| 40 CC0 water / splash / slime SFX | rubberduck | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | 6 | CC0 1.0 | `course_eau` `pas_eau` `saut_eau` |
| 42 Snow and Gravel Footsteps | qubodup | https://opengameart.org/content/42-snow-and-gravel-footsteps | 6 | CC0 1.0 | `course_gravier` `pas_gravier` `saut_gravier` |
| 5 break, crunch impacts | qubodup | https://opengameart.org/content/5-break-crunch-impacts | 4 | CC0 1.0 | `coup_lourd` `pied_chair` `solaire_brulure_boucle` |
| 5 Hit Sounds + Dying | TinyWorlds | https://opengameart.org/content/5-hit-sounds-dying | 1 | CC0 1.0 | `voix_mort_h` |
| 6 Short water splashes | qubodup | https://opengameart.org/content/6-short-water-splashes | 4 | CC0 1.0 | `course_eau` `pas_eau` `saut_eau` |
| 7 mechanical clicks and buzzes | qubodup | https://opengameart.org/content/7-mechanical-clicks-and-buzzes | 1 | CC0 1.0 | `transfo_filaments_boucle` `transfo_retour` |
| 75 CC0 breaking / falling / hit sfx | rubberduck | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | 36 | CC0 1.0 | `atterrissage_lourd` `balle_impact` `beton_effondrement` `beton_impact` `bois_bris` `chute_corps` `debris` `decollage` `drone_destruction` `explosion_proche` `explosion_voiture` `frappe_sol` `glace_bris` `metal_choc` `metal_soulevement` `onde_charge` `onde_detonation` `onde_queue` `seisme` `seisme_boucle` `verre_bris` `verre_eclats` `voiture_choc` |
| AMB Outside 1 | Kresiek The Furry | https://opengameart.org/content/amb-outside-1 | 1 | CC0 1.0 | `ville_jour_boucle` |
| AMB Rain Loop 1 | Kresiek The Furry | https://opengameart.org/content/amb-rain-loop-1 | 1 | CC0 1.0 | `pluie_abri_boucle` |
| AMB Rain Loop 2 | Kresiek The Furry | https://opengameart.org/content/amb-rain-loop-2 | 1 | CC0 1.0 | `pluie_boucle` |
| Ambient Bird Sounds | isaiah658 | https://opengameart.org/content/ambient-bird-sounds | 1 | CC0 1.0 | `oiseaux_boucle` |
| Applause in a large hall or church | eXpl0it3r | https://opengameart.org/content/applause-in-a-large-hall-or-church | 1 | CC0 1.0 | `foule_acclamation` |
| Beach Ocean Waves | qubodup | https://opengameart.org/content/beach-ocean-waves | 4 | CC0 1.0 | `mer_boucle` `ressac` |
| Breaking Rock | themightyglider | https://opengameart.org/content/breaking-rock | 1 | CC0 1.0 | `beton_impact` `frappe_sol` `glace_pic` |
| Cannon fire | Thimras | https://opengameart.org/content/cannon-fire | 1 | CC0 1.0 | `eveil` `explosion_lointaine` `explosion_proche` `explosion_voiture` `impulsion` `mur_du_son` `onde_detonation` `tonnerre` |
| Cannon hit wall | Thimras | https://opengameart.org/content/cannon-hit-wall | 1 | CC0 1.0 | `beton_effondrement` `frappe_sol` `seisme_boucle` |
| Car Sound Effects Pack (Low Quality) | GGBotNet | https://opengameart.org/content/car-sound-effects-pack-low-quality | 4 | CC0 1.0 | `ville_nuit_boucle` `voiture_choc` `voiture_moteur_boucle` `voiture_passage` `voiture_porte` `voiture_roule_boucle` |
| Car_door_SFX | looneybits | https://opengameart.org/content/cardoorsfx | 2 | CC0 1.0 | `voiture_porte` |
| Cat Purr & Meow | Kerzoven | https://opengameart.org/content/cat-purr-meow | 2 | CC0 1.0 | `miaou` |
| Cave In | StarNinjas | https://opengameart.org/content/cave-in | 1 | CC0 1.0 | `beton_effondrement` `seisme` |
| Cheers | Nocturnal_Vanguard | https://opengameart.org/content/cheers-0 | 1 | CC0 1.0 | `foule_acclamation` |
| Chunky Explosion | Joth | https://opengameart.org/content/chunky-explosion | 1 | CC0 1.0 | `explosion_proche` `feu_nova` |
| Compressed Gas Leak SFX | 0new4y | https://opengameart.org/content/compressed-gas-leak-sfx | 1 | CC0 1.0 | `glace_souffle_boucle` |
| Crash Collision | qubodup | https://opengameart.org/content/crash-collision | 1 | CC0 1.0 | `explosion_voiture` `metal_choc` `tole_froissement` `voiture_choc` |
| Crowd Shouting/Speaking Ambience | StarNinjas | https://opengameart.org/content/crowd-shoutingspeaking-ambience | 1 | CC0 1.0 | `foule_acclamation` `foule_boucle` `foule_panique_boucle` |
| Different steps on wood, stone, leaves, gravel and mud | TinyWorlds | https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud | 3 | CC0 1.0 | `course_gravier` `course_herbe` `pas_gravier` `pas_herbe` `saut_gravier` `saut_herbe` |
| Dog sounds | pauliuw | https://opengameart.org/content/dog-sounds | 2 | CC0 1.0 | `chien` `ville_nuit_boucle` |
| Earthquake and Open sesame | mieki256 | https://opengameart.org/content/earthquake-and-open-sesame | 1 | CC0 1.0 | `seisme` |
| Electric Buzz | themightyglider | https://opengameart.org/content/electric-buzz | 1 | CC0 1.0 | `decharge` `decharge_boucle` |
| Electricity Sound Effects | BMacZero | https://opengameart.org/content/electricity-sound-effects-0 | 1 | CC0 1.0 | `arcane_parade` `decharge` `decharge_boucle` `drone_destruction` `drone_tir` `eveil` `eveil_boucle` `eveil_fin` `impulsion` `impulsion_charge` `solaire_boucle` `solaire_brulure_boucle` `solaire_charge` `solaire_impact` `tonnerre` `transfo_complete` `transfo_impulsion` |
| Engine sounds(2) | pauliuw | https://opengameart.org/content/engine-sounds2 | 1 | CC0 1.0 | `voiture_moteur_boucle` |
| Explosion | Kutejnikov | https://opengameart.org/content/explosion-8 | 1 | CC0 1.0 | `explosion_proche` |
| Explosion somewhere far | pauliuw | https://opengameart.org/content/explosion-somewhere-far | 1 | CC0 1.0 | `explosion_lointaine` |
| Explosions | EZduzziteh | https://opengameart.org/content/explosions-4 | 4 | CC0 1.0 | `explosion_proche` `feu_impact` `onde_detonation` |
| Fantozzi's Footsteps (Grass/Sand & Stone) | qubodup | https://opengameart.org/content/fantozzis-footsteps-grasssand-stone | 12 | CC0 1.0 | `atterrissage_leger` `course_asphalte` `course_beton` `course_bois` `course_gravier` `course_metal` `course_sable` `course_verre` `foule_panique_boucle` `pas_asphalte` `pas_beton` `pas_bois` `pas_gravier` `pas_metal` `pas_sable` `pas_verre` `saut_asphalte` `saut_beton` `saut_bois` `saut_gravier` `saut_metal` `saut_sable` `saut_verre` |
| Female Exasperated Yell | Nocturnal_Vanguard | https://opengameart.org/content/female-exasperated-yell | 1 | CC0 1.0 | `cri_peur_f` `foule_panique_boucle` |
| Female Hurt Grunts & Groans | Nocturnal_Vanguard | https://opengameart.org/content/female-hurt-grunts-groans | 1 | CC0 1.0 | `voix_douleur_f` `voix_effort_f` `voix_mort_f` |
| Female Scream 1 | Nocturnal_Vanguard | https://opengameart.org/content/female-scream-1 | 1 | CC0 1.0 | `cri_peur_f` `foule_panique_boucle` |
| Fire Crackling | AntumDeluge | https://opengameart.org/content/fire-crackling | 1 | CC0 1.0 | `feu_boucle` |
| Fire Staff Sound Effects | LEGIT Audio | https://opengameart.org/content/fire-staff-sound-effects | 18 | CC0 1.0 | `eveil` `eveil_boucle` `explosion_proche` `explosion_voiture` `feu_boucle` `feu_boule` `feu_impact` `feu_jet_boucle` `feu_nova` `feu_pluie` `solaire_boucle` `solaire_brulure_boucle` `solaire_charge` `solaire_fin` `solaire_impact` |
| Fireball | diligentcircle | https://opengameart.org/content/fireball-1 | 1 | CC0 1.0 | `feu_boule` |
| Fireplace Sound loop | PagDev | https://opengameart.org/content/fireplace-sound-loop | 1 | CC0 1.0 | `feu_boucle` |
| Footsteps Leather, Cloth, Armor | HaelDB | https://opengameart.org/content/footsteps-leather-cloth-armor | 4 | CC0 1.0 | `pas_armure` |
| Forest bird sounds | pauliuw | https://opengameart.org/content/forest-bird-sounds | 9 | CC0 1.0 | `oiseau` `oiseaux_boucle` |
| Generator (loop) | YCbCr | https://opengameart.org/content/generator-loop | 1 | CC0 1.0 | `port_boucle` |
| Glass Break | TinyWorlds | https://opengameart.org/content/glass-break | 1 | CC0 1.0 | `verre_bris` |
| Gun reload sounds | SpringySpringo | https://opengameart.org/content/gun-reload-sounds | 1 | CC0 1.0 | `pistolet_recharge` |
| Gunshots | kurt | https://opengameart.org/content/gunshots | 2 | CC0 1.0 | `pistolet_tir` |
| Handgun Reload Sound Effect | zer0_sol | https://opengameart.org/content/handgun-reload-sound-effect | 1 | CC0 1.0 | `pistolet_recharge` |
| Helicopter SFX | WuxiaScrub | https://opengameart.org/content/helicopter-sfx | 1 | CC0 1.0 | `helicoptere_boucle` |
| High traffic road sounds | IgnasD | https://opengameart.org/content/high-traffic-road-sounds | 1 | CC0 1.0 | `ville_haute_boucle` `ville_jour_boucle` `ville_nuit_boucle` `voiture_passage` |
| Hit sounds | pauliuw | https://opengameart.org/content/hit-sounds | 11 | CC0 1.0 | `metal_choc` `metal_soulevement` `port_boucle` `tole_impact` `voiture_choc` |
| Ice breaking/shattering | IgnasD | https://opengameart.org/content/ice-breakingshattering | 5 | CC0 1.0 | `arcane_ouverture` `glace_blizzard_boucle` `glace_bris` `glace_impact` `glace_mur` `glace_pic` `glace_souffle_boucle` |
| Ice spells | bart | https://opengameart.org/content/ice-spells | 1 | CC0 1.0 | `glace_bris` |
| Impact | qubodup | https://opengameart.org/content/impact | 5 | CC0 1.0 | `arcane_impact` `balle_impact` `balle_ricochet` `beton_impact` `coup_chair` `coup_lourd` `glace_impact` `pied_chair` |
| Kenney — Impact Sounds | Kenney | https://kenney.nl/assets/impact-sounds | 53 | CC0 1.0 | `alerte_attaque` `arcane_impact` `armure_servo` `atterrissage_leger` `atterrissage_lourd` `beton_impact` `chute_corps` `coup_armure` `coup_chair` `coup_lourd` `course_asphalte` `course_beton` `course_bois` `course_herbe` `course_metal` `course_verre` `glace_impact` `parade` `pas_armure` `pas_asphalte` `pas_beton` `pas_bois` `pas_herbe` `pas_metal` `pas_verre` `pied_armure` `pied_chair` `pistolet_tir` `saut_asphalte` `saut_beton` `saut_bois` `saut_herbe` `saut_metal` `saut_verre` `tole_impact` `transfo_casque` `transfo_complete` `transfo_plaque` `transfo_retour` |
| Kenney — Rpg Audio | Kenney | https://kenney.nl/assets/rpg-audio | 6 | CC0 1.0 | `coup_air` `course_bois` `esquive` `pas_bois` `saut_asphalte` `saut_beton` `saut_bois` `saut_eau` `saut_gravier` `saut_herbe` `saut_metal` `saut_sable` `saut_verre` |
| Kenney — Sci Fi Sounds | Kenney | https://kenney.nl/assets/sci-fi-sounds | 3 | CC0 1.0 | `eveil` `explosion_proche` `onde_charge` `transfo_impulsion` |
| Kitten Mew | AntumDeluge | https://opengameart.org/content/kitten-mew | 1 | CC0 1.0 | `miaou` |
| Large Wings Flap | AntumDeluge | https://opengameart.org/content/large-wings-flap | 1 | CC0 1.0 | `vol_acceleration` `vol_freinage` |
| Male Grunt/Yelling sounds | HaelDB | https://opengameart.org/content/male-gruntyelling-sounds | 5 | CC0 1.0 | `cri_peur_h` `foule_panique_boucle` `voix_effort_h` |
| Mechanical Explosion | Spring Spring | https://opengameart.org/content/mechanical-explosion | 1 | CC0 1.0 | `drone_destruction` `explosion_voiture` |
| Medieval sound effects - Weapon impacts | MedicineStorm | https://opengameart.org/content/medieval-sound-effects-weapon-impacts | 6 | CC0 1.0 | `coup_armure` `pied_armure` |
| Meow | IgnasD | https://opengameart.org/content/meow | 1 | CC0 1.0 | `miaou` |
| Metal clang sounds | bart | https://opengameart.org/content/metal-clang-sounds | 2 | CC0 1.0 | `parade_parfaite` |
| Mild Wind Background Noise | Bashar3A | https://opengameart.org/content/mild-wind-background-noise | 1 | CC0 1.0 | `glace_blizzard_boucle` `vent_boucle` `vol_vent_grave_boucle` |
| Moving Boulder | themightyglider | https://opengameart.org/content/moving-boulder | 1 | CC0 1.0 | `glace_mur` |
| Muffled Distant Explosion | NenadSimic | https://opengameart.org/content/muffled-distant-explosion | 1 | CC0 1.0 | `explosion_lointaine` |
| Ocean splash | Thimras | https://opengameart.org/content/ocean-splash | 1 | CC0 1.0 | `plouf` |
| Pain sounds by EmoPreben | EmoPreben | https://opengameart.org/content/pain-sounds-by-emopreben | 2 | CC0 1.0 | `voix_douleur_h` |
| Rain (loopable) | Ylmir | https://opengameart.org/content/rain-loopable | 1 | CC0 1.0 | `pluie_boucle` |
| Rain + Long Thunder | WuxiaScrub | https://opengameart.org/content/rain-long-thunder | 1 | CC0 1.0 | `eveil` `mur_du_son` `onde_queue` `tonnerre` `tonnerre_lointain` |
| Rain on Window Loop | alxl | https://opengameart.org/content/rain-on-window-loop | 1 | CC0 1.0 | `pluie_abri_boucle` |
| Rocket Engine | theMinesAreShakin | https://opengameart.org/content/rocket-engine | 1 | CC0 1.0 | `feu_jet_boucle` |
| Rumbling Sound Effects | bretbernhoft | https://opengameart.org/content/rumbling-sound-effects | 1 | CC0 1.0 | `seisme_boucle` |
| Sea and river wave sounds | RandomMind | https://opengameart.org/content/sea-and-river-wave-sounds | 1 | CC0 1.0 | `mer_boucle` |
| Ship rams ship | Thimras | https://opengameart.org/content/ship-rams-ship | 1 | CC0 1.0 | `tole_froissement` |
| Solo Seagull Sound Effects | Rango Mango | https://opengameart.org/content/solo-seagull-sound-effects | 5 | CC0 1.0 | `mouette` |
| Steam release sounds | bart | https://opengameart.org/content/steam-release-sounds | 3 | CC0 1.0 | `solaire_fin` `transfo_casque` `transfo_retour` |
| Steps in wood floor | mikeask | https://opengameart.org/content/steps-in-wood-floor | 1 | CC0 1.0 | `course_bois` `pas_bois` `saut_bois` |
| Swish - bamboo stick weapon swhoshes | qubodup | https://opengameart.org/content/swish-bamboo-stick-weapon-swhoshes | 9 | CC0 1.0 | `coup_air` `pied_air` |
| The Free Firearm Sound Library | bart | https://opengameart.org/content/the-free-firearm-sound-library | 4 | CC0 1.0 | `pistolet_lointain` `pistolet_tir` |
| Water Splash and sand footsteps | Peludo | https://opengameart.org/content/water-splash-and-sand-footsteps | 2 | CC0 1.0 | `plouf` |
| Water Waves | qubodup | https://opengameart.org/content/water-waves | 4 | CC0 1.0 | `mer_boucle` `port_boucle` `ressac` |
| Wind | IgnasD | https://opengameart.org/content/wind | 1 | CC0 1.0 | `glace_souffle_boucle` |

### Synthèse seule
Créés pour le jeu, sans enregistrement : `alarme_boucle` `arcane_boucle` `arcane_fermeture` `corne_brume` `drone_alerte` `drone_boucle` `energie_pleine` `energie_vide` `grillons_boucle` `sirene_ambulance_boucle` `sirene_police_boucle` `sirene_pompier_boucle` `telephone` `ui_alerte` `ui_carte` `ui_collecte` `ui_compte` `ui_dialogue` `ui_echec` `ui_mission` `ui_niveau` `ui_notification` `ui_objectif` `ui_onglet` `ui_pause` `ui_refus` `ui_reprise` `ui_retour` `ui_reussite` `ui_sauvegarde` `ui_survol` `ui_valide` `ui_verrouillage` `voiture_alarme_boucle` `voiture_freinage` `voiture_klaxon` `vol_frolement` `vol_vent_aigu_boucle` `vol_vent_medium_boucle`.
