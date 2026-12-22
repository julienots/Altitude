# Personnages

`Avatar` (characters/avatar.gd) suit le contrat de docs/CONTRATS.md. Tous partagent un squelette de 52 os aux noms de `SkeletonProfileHumanoid`, doigts compris, et une seule bibliothèque `characters/mouvements.res`. Noctis ajoute 21 os de cape.

## Usage

```gdscript
while not Avatar.precharge(): await get_tree().process_frame   # écran de chargement, facultatif
var a := Avatar.create(&"civil_f_3"); add_child(a)
a.move_velocity = vitesse        # monde, m/s, chaque image
a.play(&"punch_1", 1.18, 0.07)
```

Apparences : `noctis`, `braise`, `givre`, `aiguilleur`, `voyou_1` à `voyou_4`, `civil_h_1` à `civil_h_6`, `civil_f_1` à `civil_f_6`. Un nom inconnu donne `civil_h_1` et un avertissement.

Ajouts au contrat :

- `Avatar.precharge(looks)` charge en arrière-plan et renvoie vrai quand tout est prêt.
- `teinte_armure(couleur)` et `Avatar.TEINTES` : `nuit` (origine), puis `braise`, `lune`, `orage` à débloquer. Le shader reçoit `teinte`, rgb pour la couleur et a pour l'emprise.
- `ragdoll_ground()` donne le point du sol sous le pantin. Placer le contrôleur dessus juste avant `recover()`.
- `ragdoll_hips()` suit le bassin du pantin, pour la caméra.
- `avance(dt, immediat)` avance à la main (tests, captures).

## Déplacement

La phase du pas est imposée par la distance parcourue. Appuis, sons et pieds sont donc toujours accordés, et la foulée est proportionnée aux jambes de chacun. Allures naturelles pour Noé, en m/s : marche 1,2, marche vive 1,9, petit trot 2,8, trot 3,9, course 4,8, grandes foulées 6,6 et 8,5, sprint 10,6. Entre deux allures les foulées sont mélangées, au-delà la cadence monte. `flee` se joue par-dessus la course : garder `move_velocity`.

`posture.gd` s'exécute après l'arbre d'animation : inertialisation, hanches vers la course, visée, verrou des pieds au point porteur (talon puis plante), adaptation aux pentes et aux marches. Les pieds sondent la couche physique 1. La cape suit (`SpringBoneSimulator3D`).

Gestes joués sur le haut du corps seul, compatibles avec la marche : `talk_1`, `talk_2`, `phone_loop`, `cheer`, `point`, `taunt`, `pistol_aim`, `pistol_shoot`, `flee`. `lean_loop` est une attente bras croisés qui n'a pas besoin de mur. `sit_loop` demande une assise à environ 45 cm.

## Repères de shader

`CUSTOM0` porte la position de repos en mètres dans le repère du squelette, pose en T, face à +Z, sur les maillages de Noctis et de Noé. Les matériaux exposent `texture_albedo`, `texture_normal`, `texture_orm`. Les chevelures sont découpées par alpha : un effet qui remplace leur matériau doit garder cette découpe. L'ORM des costumes de boss code la lueur dans le rouge (1 − lueur).

## Niveaux de détail

`set_lod(0..2)`. LOD0 : tout. LOD1 : 31 images par seconde, sans pieds ni visage. LOD2 : 15 images par seconde, sans posture. Visage et bouche s'animent en LOD0 seulement.

Le LOD2 (560 triangles pour un passant, 900 pour un boss, 1 040 pour Noctis) est une peau fermée unique, refaite autour de toutes les couches (`enveloppe` dans maillage.py). Il est fait pour être vu à plus de 25 m : de près, les lisières des vêtements sont en dents de scie et les yeux effacés. Le test compare la carrure de chaque niveau à celle du LOD0.

## Fabrication

`tools/characters/` : `mouvements.py` (reciblage), `personnages.py` (corps, tenues, atlas), `construire.gd` (ressources Godot), `importe.py` (compression des textures), `planche.gd` (captures). Les données sources se placent hors du dépôt, chemin réglable par `ALT_HUMAINS`.

```sh
python tools/characters/personnages.py sortie civil_f_3
godot --headless --path . --import
godot --headless --path . --script tools/characters/construire.gd -- sortie civil_f_3
godot --headless --fixed-fps 60 --path . --script tests/run.gd -- res://tests/characters_test.gd
tools/godot.sh --fixed-fps 60 --path . --script tools/characters/planche.gd -- vue.png portrait noctis braise@taunt noctis+lune
```

Autres modes de `planche.gd` : `bande look n largeur actions…` (suite d'images, `look^` de face), `gros "look;action;angle;hauteur;distance;temps"`, `pantin look n`. Suffixes : `look+teinte`, `look/2` pour un niveau de détail. `noe` montre le civil.
