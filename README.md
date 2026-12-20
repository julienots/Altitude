# Altitude · Noctis II

Prototype Android de vol libre en paysage. Le personnage fourni a été doté de 40 articulations, dont 21 pour la cape. Le fichier hero.glb contient ce squelette. Les poses et leurs transitions sont calculées dans flight.gd, movement.gd et arm_pose.gd, sans clips préenregistrés.

## Pilotage

- Glisser à gauche de l’écran pour avancer, ralentir ou tourner. Relâcher pour freiner.
- Maintenir les doubles flèches à droite pour monter ou descendre. Pour se poser, relâcher le joystick et maintenir la descente au-dessus d’une île. La surface de l’eau impose un vol rasant.
- Maintenir BOOST pour accélérer. Les commandes de direction et d’altitude restent disponibles.
- Toucher ONDE pour déclencher une onde de choc. Elle crée un anneau lorsqu’elle atteint la mer. La recharge dure 2,5 secondes.
- Glisser au centre pour observer Noctis sous un autre angle. La caméra revient derrière lui au relâchement.
- Toucher l’icône audio pour couper le son.

Sur ordinateur, utiliser W, A, S, D, Espace, Ctrl, Maj et F ou faire glisser la souris sur les commandes.

## Réactivité de la version 1.3

La commande de vol déclenche la trajectoire du bras et la bascule du buste avant que le personnage atteigne sa vitesse de croisière. L’épaule lance le geste, le coude se replie au passage de la main devant le torse, puis le poignet se stabilise. Le freinage conserve une détente plus lente. La vitesse de rotation des articulations est conservée lorsque le joueur change de direction.

Le test de départ mesure la position du poignet droit par rapport à l’épaule dans le repère du thorax. Pour une commande franche de vol avant après 200 pas de vol stationnaire à 60 Hz, les temps simulés sont les suivants.

| Depuis la commande | Version 1.2 | Version 1.3 |
|---|---:|---:|
| Déplacement de 5 cm | 400 ms | 67 ms |
| Passage au niveau de l’épaule | 683 ms | 200 ms |
| Poignet à 45 cm au-dessus de l’épaule dans le repère du buste | 950 ms | 333 ms |

Ces mesures excluent la latence tactile et celle de l’écran. Sur Android, le moteur vise 60 images par seconde et peut réduire la résolution 3D, l’anticrénelage puis les ombres si la cadence reste basse. Les boutons conservent leur taille. Le terrain est découpé en secteurs pour que le moteur écarte les zones hors champ.

## Animation du corps

Pendant le vol, le bras droit ouvre la trajectoire et le gauche équilibre le corps. La main décrit un arc devant le buste en changeant de posture. Le solveur du bras utilise les longueurs du modèle et conserve une légère flexion du coude. Le poignet se relâche avec un décalage quand Noctis retire son bras.

Au démarrage et au freinage, le thorax précède le bassin. Les cuisses entraînent ensuite les genoux et les chevilles. Même à vitesse constante, les deux jambes gardent des flexions différentes et le poids se déplace légèrement entre les hanches. La caméra suit le personnage depuis la droite pour mieux montrer les mouvements derrière la cape.

Les tests vérifient notamment que les articulations continuent de bouger à vitesse stabilisée, que les coudes restent souples et que les bras reviennent sans rotation excessive au freinage.

## Vol et appuis

Le regard précède les épaules et le bassin au début du virage. L’inclinaison dépend de l’accélération latérale. La pose change avec la vitesse ascensionnelle, l’allongement du corps et la décélération. Les bras, les poignets et les jambes réagissent avec des délais distincts. Trois chaînes articulées reproduisent les ondulations de la cape.

La poussée vers le haut s’amorce par une flexion des jambes lorsque le personnage se trouve au sol. À l’atterrissage, le jeu règle la flexion des genoux d’après la hauteur du terrain sous chaque botte. Les mouvements utilisent des ressorts amortis et une approximation cinématique des appuis. Le système est procédural, sans capture de mouvements ni simulation intégrale du tissu.

## Développement

Ouvrir project.godot dans Godot 4.7.2 avec le moteur de rendu Compatibility. Pour exécuter les tests depuis ce dossier après importation des ressources, lancer les commandes suivantes.

```sh
godot --headless --editor --quit
godot --headless --script tests/flight_test.gd
godot --headless --script tests/response_test.gd
```

Le scénario de démonstration utilise les mêmes commandes que le jeu avec une caméra en orbite. Pour le rejouer à cadence fixe depuis un environnement graphique, exécuter la commande suivante.

```sh
godot --fixed-fps 60 --script tools/sequence.gd
```

Le squelette est déjà inclus dans le projet. Pour régénérer le modèle à partir du fichier original avec Python et NumPy, utiliser un chemin de sortie encore inexistant.

```sh
python tools/rig.py ../Noctis-II-Android.glb ../Noctis-articule.glb
```

Pour Android, installer les modèles d’export officiels correspondant à Godot 4.7.2, puis configurer le SDK Android et le JDK dans l’éditeur. Le préréglage Android cible les architectures ARM64, ARMv7 et x86-64. La version d’essai fournie utilise une signature de test. Utiliser une clé distincte pour distribuer une version de production.

```sh
mkdir -p build
godot --headless --export-debug Android "$PWD/build/Altitude.apk"
```

Le workflow GitHub Actions « Prototype Android » peut être lancé manuellement après dépôt des sources. Il crée un APK de débogage avec une clé temporaire. Une autre signature peut nécessiter la désinstallation de l’ancienne version de test.

## Périmètre

L’archipel se répète tous les 1 792 mètres. Le sol est échantillonné sous le héros et devant lui. Le système de suivi ne résout pas toutes les collisions de la cape ou des pieds sur pente forte. L’onde a un effet visuel et sonore, sans dégâts ni destruction. La capture vidéo est un rendu du moteur sur ordinateur à cadence imposée. Les tests fonctionnels ne mesurent pas les performances sur un téléphone.
