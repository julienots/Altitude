# Effets, pouvoirs et transformation — `fx/`

`FX` (instance `Game.fx`, aussi `FX.courant`) possède toutes les réserves ; `Transformation` et `Powers` sont enfants du joueur, `VillainPowers` enfant d'un boss.

## API du contrat
```gdscript
fx.impact(kind, point, normal, strength)   # punch beam shock metal fire ice bullet landing glass concrete water ; inconnu -> concrete
fx.explosion(point, radius, strength)      # visuel, son, secousse et poussée des RigidBody ; AUCUN dégât : l'appelant envoie ses Hit
fx.debris(point, normal, count, &"beton")  # ou &"metal" : corps physiques recyclés
fx.crack(point, normal, size)
fx.speed_effects(avatar, velocity)         # chaque image : filets, condensation, mur du son au-delà de 118 m/s
await fx.warm_up()                         # compile chaque matière devant la caméra ; à faire sous l'écran de chargement
signal shake(amount, point) ; signal slowmo(scale, time)
```
En plus : `fx.trace_pneu(a, b)` (freinage, un appel par segment roulé), `fx.foyer(point, rayon, durée)` (petit incendie), `fx.feuilles(point, rayon, élan, nombre)`, `fx.gouttes(point, élan, nombre)`, `fx.nappe(...)` (rouleau de poussière), `fx.volute`, `fx.etincelles`, `fx.arc`, `fx.lumiere`.

`Transformation` : `setup(avatar)`, `toggle(to_suit)` (réversible en plein milieu), `instant(to_suit)`, `busy`, `finished(suited)`. La cape est reconnue au mot « cape » dans le nom du maillage. Les positions au repos viennent de CUSTOM0 ; à défaut elles sont reconstruites.

`Powers` : `setup`, `press(nom, appuyé)`, `set_aim(origine, direction)`, `tick(dt)`, `shield_filter(hit) -> bool`, `energy`, `cooldowns`, `active`, `dispo(nom)`, `eveil_restant`.

| Pouvoir | Coût | Dégâts | Portée | Particularité |
| --- | --- | --- | --- | --- |
| solaire | 6 puis 19/s | 3,2 toutes les 0,1 s | 150 m | sillon fondu sur le décor, visée assistée légère |
| onde | 26 | 26, moins avec la distance | 11 m | en vol : plongeon puis cratère, rayon et dégâts supérieurs |
| metal | 14 puis 6/s | 21 par pièce, 58 pour une voiture | — | prend le métal proche (`grab`), sinon arrache de la ferraille du sol |
| arcane | 5 puis 7/s | — | — | absorbe contre énergie ; un appui juste avant l'impact renvoie le coup |
| eveil | 55 | × 1,6 | — | 15 s, règle puis restaure `player.damage_factor` et `speed_factor` |

`VillainPowers` : `setup(body, avatar, kind)`, `cast(attaque, cible) -> durée`, `annuler()` (à appeler quand le boss est étourdi ou tombe), `puissance`, `warn(attaque, point, rayon, délai)`.

| Boss | Attaque | Esquive |
| --- | --- | --- |
| braise | jet | courir de côté, la visée suit lentement |
| | boules, pluie | quitter les taches rougeoyantes |
| | nova | s'éloigner à plus de 7 m ou s'élever |
| givre | souffle | de côté |
| | pics | un pas de côté hors de la ligne de givre |
| | mur | contourner ou briser (60 points, tirs et feu plus efficaces) |
| | blizzard | sortir du disque de givre, sinon ralenti |
| aiguilleur | metal | quatre pièces lancées l'une après l'autre |
| | drones | laser rouge puis rafale ; 22 points de vie |
| | impulsion | plus de 9 m ; retire 35 d'énergie |
| | seisme | sauter ou voler au passage du front |

## Conventions pour les autres modules
- Vitre : `set_meta(&"verre", true)` sur le corps, ou `City.surface` rend `&"verre"` : l'onde la fait éclater.
- Cassable : groupe `breakables` et `take_hit(hit)`. Métallique : `grab(on)`.
- Matière à compiler d'avance : groupe `fx_chauffe` avec `chauffer(on: bool)`.

## Sons joués
`armure_servo transfo_impulsion transfo_filaments_boucle transfo_plaque cape_claquement transfo_casque transfo_complete transfo_retour`
`solaire_charge solaire_boucle solaire_impact solaire_fin onde_charge onde_detonation onde_queue verre_eclats metal_soulevement metal_boucle metal_lancer metal_choc arcane_ouverture arcane_boucle arcane_impact arcane_parade arcane_fermeture eveil eveil_boucle eveil_fin energie_vide`
`alerte_attaque feu_jet_boucle feu_boule feu_nova feu_pluie glace_souffle_boucle glace_pic glace_mur glace_bris glace_blizzard_boucle drone_alerte drone_boucle drone_tir drone_destruction impulsion_charge impulsion seisme`
`explosion_proche verre_bris debris mur_du_son`

`FX.impact` ne joue pas de son (sauf verre) : l'auteur du coup choisit le sien.

## Fonctionnement
Les particules sont **sans état** : une réserve circulaire (`fx/lot.gd`) écrit une seule fois la naissance dans l'instance du MultiMesh, tout le mouvement vit dans le vertex shader. Rien n'est alloué ni compilé en combat. Les volutes sont des planches 8×8 issues d'une vraie simulation de gaz (`tools/fx/simuler_fumee.py`), éclairées par six directions et reliées par vecteurs de mouvement. L'adoucissement au contact du sol utilise la hauteur connue, jamais la profondeur de l'écran.

Brouillard : `volume.gdshader` (alpha prémultiplié) coupe celui du moteur et le refait lui-même selon l'opacité ; `FX._suivre_brume()` relit l'environnement deux fois par seconde. Tout nouveau shader additif ou prémultiplié doit porter `fog_disabled` (contrôlé par `tests/fx_test.gd`).

`nappe(point, r0, r1, hauteur, vie, couleur, regulier)` : rouleau de poussière au sol, un seul maillage ; `regulier` = vitesse constante, pour suivre un front de dégâts.

## Mesures
Machine d'essai sans carte graphique (rendu logiciel) : les temps par image n'y ont aucun sens et **aucune mesure n'a été faite sur téléphone**. Relevé par `tests/fx_banc.gd`, essai `mesure`, qualité 1. « Couches » = surface cumulée des vignettes de fumée, feu, lueur et air chaud divisée par l'écran, coins transparents compris : c'est une borne haute, qui n'inclut ni le rayon, ni l'onde, ni la nappe, ni le bouclier.

| Scène | Particules | Couches max | Couches moy. | Appels de dessin (scène de 25 comprise) |
|---|---|---|---|---|
| explosion r = 3 m à 12 m | 170 | 2,8 | 2,1 | 33 |
| trois explosions | 418 | 5,6 | 4,2 | 36 |
| onde de choc | 157 | 6,7 | 4,6 | 35 |
| rayon solaire tenu | 328 | 0,1 | 0,05 | 34 |
| transformation | 137 | 0,04 | 0,01 | 30 |

Naissances selon la qualité (une explosion et cinq impacts) : 171 / 334 / 494. Textures : 35 Mo en ASTC.
