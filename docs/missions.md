# Aventure et interface

Modules `missions/` et `ui/`. Lire `CONTRATS.md` d'abord ; ce fichier dit ce que l'aventure attend des autres modules et comment écrire une mission.

## Vue d'ensemble

| Fichier | Rôle |
|---|---|
| `missions/missions.gd` | chef d'orchestre : partie, dialogues, repères, interactions, progression, sauvegarde. L'interface ne lit que lui. |
| `missions/runner.gd` | joue une liste d'étapes : points de reprise, échec expliqué, relance |
| `missions/steps.gd` | les types d'étapes |
| `missions/story.gd` | prologue et dix missions, uniquement des données |
| `missions/world.gd`, `lore.gd` | délits, objets cachés, défis, habitants reconnaissants, textes |
| `missions/enemy.gd`, `drone.gd`, `boss.gd`, `squad.gd` | adversaires, boss, jetons d'attaque |
| `missions/progress.gd`, `save.gd` | niveaux, aptitudes, teintes, réputation, difficulté ; fichier de partie |
| `ui/hud.gd` | point d'entrée de l'interface, sous-titres, objectif, messages |
| `ui/controls.gd`, `stick.gd`, `touch_button.gd` | commandes tactiles |
| `ui/overlay.gd` | boussole, repères, menaces, viseur, jauges, boss |
| `ui/menus.gd`, `map.gd`, `widgets.gd`, `credits.gd` | écrans |

## Écrire une mission

```gdscript
{"id": &"fumee", "titre": "Fumée noire", "acte": "Acte I", "lieu": &"appartement_noe", "appel": "Écouter la radio", "xp": 150, "reputation": 10,
 "resume": "…", "decor": func(r): …,          # rejoué à chaque relance
 "etapes": [ {"type": &"aller", …}, … ]}
```

Un point s'écrit `&"lieu"`, `[&"lieu", Vector3(x, 0, z)]` (décalage dans le repère du lieu, ramené au sol et hors des murs), `[lieu, décalage, rayon_libre]`, un `Vector3`, une fonction, ou le nom d'un acteur en scène.

Clés communes à toutes les étapes : `texte` (objectif), `reprise` (point de reprise), `retour` (où replacer le joueur), `limite` et `trop_tard`, `heure`, `meteo`, `musique`, `avant`, `fin`, `radio` et `apres` (répliques), `si` (condition), `surveille` (rend la raison d'un échec, ou "").

| Type | Clés propres |
|---|---|
| `aller` | `ou`, `rayon`, `haut`, `a_pied`, `civil`, `nom` |
| `dire`, `scene` | `lignes` ; `libre` pour parler sans arrêter le joueur ; `plans`, `temps_forts` |
| `agir` | `points`, `label`, `duree`, `geste`, `rayon` |
| `combat`, `defendre` | `vagues` : `[[genre, nombre, point, options]]`, `annonces`, `alerte` ; `quoi` |
| `boss` | `genre`, `ou`, `phases`, `a_la_phase` |
| `porter` | `qui`, `vers`, `label`, `pris` |
| `anneaux` | `points`, `rayon` |
| `poursuite` | `depart`, `arrivee`, `vie`, `vitesse`, `distance` |
| `suivre`, `infiltrer` | `qui`, `par`, `max`, `vu`, `perdu` ; `points`, `gardes` |
| `soutenir` | `ou`, `duree`, `jauge`, `chute`, `pendant`, `rate` |
| `detruire`, `eteindre` | `quoi` ; `feux` |
| `tenue`, `choix`, `geste`, `attendre`, `code` | `armure` ; `cle`, `question`, `options` ; `actions`, `jusqua` ; `duree` ; `f` |

## Ce que l'aventure attend des autres modules

**City**
- `place(id)` pour les treize lieux du contrat, avec environ 25 m dégagés devant (`-Z` du lieu tourné vers la façade, `+Z` vers la rue). `tour_helion_toit` : terrasse plane d'au moins 20 × 20 m, l'arène finale s'y joue.
- `floor_height(p)` sonde vers le bas depuis `p.y` : sur un toit elle rend le toit.
- `random_street_point`, `path_on_sidewalks`, `world_to_map` affine (la carte l'inverse), `map_texture()` ; sans texture, un relief relevé au sol la remplace.
- `path_on_roads(a, b)` est facultatif ; s'il existe, les fourgons roulent sur la chaussée. Sinon ils suivent les trottoirs.
- Le décor autour d'un lieu doit avoir ses collisions quand `update_focus` revient d'une téléportation.

**Avatar**
- `action_event(&"hit")` sur chaque coup : c'est l'instant des dégâts. Sans lui, un délai de secours frappe à 45 % de l'animation.
- `ragdoll(impulsion, point)` puis `recover()`, `has_action`, `anchor(&"head" | &"chest" | &"hand_r" | &"feet")`, `aim_target` et `aim_weight`.
- Actions : `punch_*`, `kick_*`, `heavy_*`, `hit_front`, `hit_heavy`, `dodge_*`, `block_loop`, `pistol_aim`, `pistol_shoot`, `cower_loop`, `talk_1`, `talk_2`, `point`, `phone_loop`, `lean_loop`, `taunt`, `cheer`, `awaken`, `takeoff`, `cast_push`, `cast_pull_loop`, `cast_shield_loop`. Une action absente est ignorée sans erreur.
- Looks : `civil_h_1` à `6`, `civil_f_1` à `6`, `voyou_1` à `4`, `braise`, `givre`, `aiguilleur`, `noctis`.
- `suit_meshes` : la teinte multiplie `albedo_color`, ou un paramètre de shader nommé `teinte` (couleur, blanc par défaut).

**Player** : signaux et facteurs du contrat, `lock_target`, `heading`, `freeze`, `revive`, `set_suited`, `toggle_suit`, `teleport`.

**Powers** : `cooldowns` en secondes restantes par pouvoir, `energy` de 0 à 100, `active`, `power_started`. L'interface dessine la recharge à partir de la plus grande valeur vue.

**VillainPowers** : les coups portent `source = body` (le boss) pour que la difficulté et l'indicateur de coup fonctionnent.

**Sound** : identifiants de `docs/audio.md`, plus `miaou` (le chat). Musiques : menu, calme, tension, combat, boss, triomphe, silence.

## Commandes tactiles

- Moitié gauche : joystick flottant ; poussé au-delà du cercle, il fait courir ou accélérer.
- Moitié droite : glisser pour regarder, y compris depuis un bouton. Double appui : caméra derrière le héros.
- Un seul bouton de pouvoir, celui du dernier utilisé. Appui bref : une fois. Maintien : tant que le doigt reste. Glissement, ou petit chevron : l'éventail des cinq pouvoirs ; lâcher sur l'un le lance, s'y attarder le maintient.
- « Descendre » n'apparaît qu'en vol, « Parer », « Coup lourd » et « Verrouiller » qu'en combat, l'armure qu'une fois Noé transformé.
- Une annonce de titre efface boussole, repères et viseur ; un écran ou un combat efface l'annonce.

## Sauvegarde

`user://partie.json`, version 3, avec empreinte de contrôle. Écriture dans `.tmp`, l'ancien fichier devient `.bak`, puis renommage. À la lecture : le principal, sinon la copie, sinon le temporaire. Écriture au début et à la fin de chaque mission, toutes les 60 s hors combat de boss, et dès qu'Android met l'application en pause.

## Vérifier

```
godot --headless --path . --fixed-fps 60 --script tests/run.gd -- res://tests/missions_test.gd [sauvegarde|histoire|branche1|branche2|jetons|duels|monde|defis|fuites|<mission>]
godot --headless --path . --fixed-fps 60 --script tests/run.gd -- res://tests/ui_test.gd
tools/ui/captures.sh 2340 1080 dossier [écran…]
```

`DETAIL=1` affiche chaque vérification. Le robot se téléporte aux objectifs et frappe par `take_hit` : il prouve que l'histoire s'enchaîne, pas que les combats sont bien dosés. `jetons`, `duels` et `defis` se jouent en revanche avec les seules commandes ; `duels` demande les vrais pouvoirs (`Powers`, `VillainPowers`), les versions provisoires ne perçant pas les armures.
