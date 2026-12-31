# Caméra, corps, vol et fluidité

## Caméra (`player/hero_camera.gd`)
- `yaw` et `pitch` sont l'angle demandé par le joueur. L'image les rejoint en une trentaine de millièmes, sans jamais dépasser.
- `_cadrer()` choisit recul, épaule, hauteur et focale selon la situation (civil, héros, sprint, chute, vol, piqué, visée, verrouillage). Un ressort amorti passe de l'un à l'autre.
- `kick(v)` donne un choc à l'image (décollage, atterrissage, coup reçu). `snap()` recale tout après une téléportation.
- La caméra ne tourne jamais seule, sauf si le réglage `camera_auto` est activé : elle revient alors derrière le héros après 1,3 s sans regard.

## Corps (`characters/avatar.gd`, `characters/posture.gd`)
- Buste, cuisses et bassin sont montés sur ressorts : retard au départ, élan à l'arrêt, corps penché dans les virages.
- `encaisse(dir, force)` : réaction à un coup, ajoutée à l'animation en cours. `tasse(chute)` : flexion à la réception.
- `cap` : direction que le regard anticipe. `charge` (0 à 1) : jambes fléchies avant le décollage.

## Vol (`player/player.gd`, `_move_fly`)
- La poussée monte progressivement et la rotation a de l'inertie. Un piqué donne de la vitesse, une montée raide en coûte.

## Fluidité
- `core/frame_budget.gd` règle la définition 3D et `city.sectors.serrage` selon la durée des images et le nombre de triangles. Le serrage rapproche façades détaillées, arbres modelés, bordures et portée des ombres. Plafond de 60 images par seconde sur Android, 120 avec le réglage `cadence_120`.
- La physique tourne à 60 pas par seconde. Tout ce qui bouge doit être soit interpolé par Godot, soit dessiné dans `_process` entre les deux derniers pas (foule, circulation). Un MultiMesh dont les places se redistribuent doit avoir l'interpolation coupée.
- De près, l'ombre d'un personnage est projetée par son niveau moyen (`Avatar.niveau_vu`).
- `Avatar.precharge()` laisse toujours deux cœurs libres. Si toutes les tâches de fond chargent des matériaux, la compilation d'un shader peut attendre pour toujours.

## Vérifier
- `tests/ressenti_test.gd` mesure accélérations, virages, arrêts, écarts de caméra.
- `tests/capture_mouvement.gd` photographie le mouvement ; `tests/capture_jeu.gd … regule lieu` applique le régulateur avant la photo.
- `tests/triangles.gd` dit quels éléments d'une vue coûtent le plus.
