# Altitude · Noctis II

Prototype Android de déplacement au sol et de vol libre en mode paysage. Le personnage fourni a été doté de 40 articulations, dont 21 pour la cape. Le fichier hero.glb contient ce squelette. Les deux tenues partagent le même squelette. Les poses et leurs transitions sont calculées dans actor.gd, flight.gd, movement.gd, launch.gd, gait.gd et arm_pose.gd avec des courbes de mouvement pour la course.

## Pilotage

- Tu démarres en civil, face à la caméra, sur l’avenue du Parc à Port Azur. Touche le torse du personnage pour déployer l’armure et la cape de Noctis. Tu peux aussi garder le joystick poussé et toucher le torse avec un deuxième doigt, même de dos. Glisser le doigt sur le torse sert à orienter la caméra.
- L’armure donne accès au vol et aux pouvoirs. Un autre appui sur le torse au sol, en dehors d’une attaque, permet de redevenir civil. Le civil s’arrête au bord de l’eau.
- Pousser le joystick dans la direction voulue à l’écran, y compris en diagonale. Le haut éloigne Noctis de la caméra, le bas le ramène vers elle. Un appui sur le bord du disque fonctionne dès le premier contact.
- Pousser jusqu’à mi-course pour marcher. Aller plus loin pour accélérer puis courir. Les mentions MARCHE et COURSE sous le joystick indiquent l’allure. Relâcher pour freiner.
- Utiliser les doubles flèches à droite pour décoller et monter ou descendre. Maintenir la descente au-dessus de la rue, d’un toit ou d’une île pour se poser, même en gardant le joystick poussé. En quittant le rivage, Noctis passe en vol rasant.
- Au sol, BOOST permet aussi de décoller. En vol, maintenir BOOST pour accélérer en position allongée, les deux bras devant. Relâcher BOOST pour se redresser, même si le joystick reste poussé. Les commandes de direction et d’altitude restent disponibles.
- Toucher ONDE pour déclencher une onde de choc. Elle crée un anneau lorsqu’elle atteint la mer. La recharge dure 2,5 secondes.
- Glisser au centre pour orienter la caméra. Elle garde cet angle au relâchement, même si Noctis change de direction. Pour la replacer derrière lui, toucher le viseur en haut à droite, près du son.
- Toucher ÉVEIL pour déclencher la transformation dorée. Un deuxième appui rétablit la forme normale.
- Toucher l’icône audio pour couper le son.

Sur ordinateur, appuyer sur T pour changer de tenue. Utiliser W, A, S, D, Espace, Ctrl, Maj et F ou faire glisser la souris sur les commandes.

## Combats à Port Azur en 1.14

Au départ, touche le torse pour revêtir l’armure et avance de quelques pas vers le carrefour. **Braise** arrive sur l’avenue du Parc. Pour rencontrer **Givre**, remonte cette avenue vers le nord, jusqu’au ponton entre les deux villas du quai nord. La boussole indique le cap du personnage. Le pilote reste libre de l’orientation de la caméra dans les deux combats.

- Oriente Noctis vers l’adversaire avec le joystick. Le nom et la barre colorée indiquent l’adversaire visible et son énergie. Quand « TIR » s’affiche, le rival rassemble son énergie entre ses mains. Sors de sa trajectoire ou déclenche ARCANE pour dévier le tir.
- SOLEIL lance un rayon dirigé vers l’adversaire devant toi. MÉTAL l’attire et projette des lames au relâchement. ONDE peut interrompre sa charge. ÉVEIL renforce les dégâts. Tu peux aussi percuter l’adversaire en vol rapide.
- Trois impacts rapprochés épuisent la protection de l’armure. Le combat s’interrompt brièvement pour lui laisser le temps de récupérer. Un rival battu revient au bout de 20 secondes si tu es toujours à proximité. Les adversaires cessent de t’attaquer quand tu redeviens civil ou que tu quittes leur secteur.
- Le quartier des villas comprend deux terrasses accessibles depuis les airs, des brise-soleil, des bassins décoratifs et une promenade. Les façades et la chaussée de la ville reçoivent des ombres un peu plus froides. Les enseignes, le ciel et les personnages gardent leur luminosité. Les intérieurs ne sont pas accessibles.

### Mouvements et références

Les trois personnages partagent le contrôleur de mouvement de `actor.gd`. Chacun a son propre squelette articulé, ses appuis, sa foulée et sa cape. Le déplacement des pieds suit la vitesse dans le repère du bassin, y compris lorsque le regard et le déplacement divergent. La pose d’attaque décale un pied vers l’arrière et répartit le recul du tir sur les hanches et les épaules. Lorsqu’un coup arrive de côté, le torse absorbe la force, la tête suit légèrement plus tard et les bras retrouvent leur position.

Pour le rythme et les appuis, les références étudiées sont [la démo TPS de Godot](https://github.com/godotengine/tps-demo/tree/master/player) et [Game Animation Sample d’Epic Games](https://dev.epicgames.com/documentation/en-us/unreal-engine/game-animation-sample-project-in-unreal-engine). Les courbes de réaction sont propres à ce jeu. Le modèle et les clips de ces démos ne sont pas inclus. Les références de capture de la course figurent dans THIRD_PARTY.md.

Les tests de `tests/rival_test.gd` suivent les articulations des bras, des jambes et de la cape, la réaction des deux côtés à trois cadences, les tirs, le bouclier, la sortie du combat et les collisions des villas. Les rivaux utilisent une poursuite locale à courte distance et peuvent perdre le joueur derrière un bâtiment.

## Décollage de la version 1.13

À l’arrêt, touche la flèche du haut. Noctis lève le regard, recule les bras et abaisse son bassin d’environ dix centimètres. Les hanches commencent à remonter tant que les pieds prennent encore appui. Le talon arrière se soulève et l’autre jambe part en premier. La cape réagit au déplacement d’air et un bref son accompagne la poussée. Maintiens la flèche pour continuer à monter.

En courant, garde le joystick poussé et touche la flèche du haut ou BOOST. La poussée se cale sur la foulée, avec une jambe d’appel qui dépend du moment où tu appuies. Le personnage conserve sa vitesse de course avant de quitter le sol. La flèche du haut conserve une posture verticale. BOOST allonge progressivement le corps avec les deux bras devant.

Le moteur calcule la dernière pose d’appui au moment où les pieds quittent le sol, même si ce moment tombe entre deux images. Il conserve les rotations des six articulations des jambes et la position du bassin pour la transition vers le vol. Le test `tests/launch_test.gd` suit les articulations du modèle à plusieurs cadences simulées. Il mesure notamment la stabilité de la pointe de la botte, la flexion des genoux et la vitesse verticale du bassin.

## Nouveautés de la version 1.12

Port Azur compte désormais 30 bâtiments aux angles arrondis et 18 terrasses en retrait. Pour en voir quelques-uns, remonte l’avenue du Parc vers la rue du Phare et prends de l’altitude. Un appui maintenu sur la flèche du bas permet de se poser sur un niveau intermédiaire. Les façades vitrées ont des reflets teintés, des stores et un second plan intérieur qui se décale en fonction du point de vue. Les feuilles des arbres forment des branches ajourées. Les parcs ont des allées courbes.

Le joystick commande immédiatement la trajectoire. Le bassin amorce progressivement sa rotation quand on inverse la direction, et les genoux absorbent la transition entre l’appui et le retour du pied. La caméra vérifie la distance libre devant les murs et retrouve progressivement son recul sans changer d’angle. Les passants font un pas de côté au lieu de sauter d’un côté à l’autre du personnage.

La simulation utilise des données typées et un index spatial pour les voitures garées et le mobilier. En vol rasant, les déplacements rapides sont vérifiés en plusieurs étapes. Un personnage qui se retrouve au contact d’une voiture en mouvement peut s’en dégager. Le passage de l’application en arrière-plan efface les commandes tactiles en attente. Quand la cadence baisse durablement sur Android, le jeu réduit aussi les détails des vitrines et des reflets de la chaussée.

Les contrôles de `tests/stability_test.gd` simulent une rotation près d’une vitrine, des inversions au joystick, une traversée rapide près d’un tronc, une reprise après interruption et un atterrissage sur une terrasse. Ils vérifient également les profils des 30 immeubles. Ils ne mesurent pas la cadence réelle d’un téléphone.

## Port Azur

La ville occupe une île de l’archipel. Suis l’avenue du Parc jusqu’à la rue du Phare pour rejoindre les jardins. Le nom de la voie la plus proche apparaît sous le logo. Décolle au-dessus d’une avenue, puis dirige-toi vers un toit dégagé et maintiens la flèche du bas pour te poser. Si une voiture ou un banc occupe le point d’arrivée, décale-toi jusqu’à une surface libre.

Les 36 pâtés de maisons regroupent 92 immeubles et quatre places plantées. Les rues comportent des devantures, des balcons, des lampadaires, des feux, des bancs, des passages piétons et 321 voitures garées. Les shaders simulent les reflets du ciel et des tours sur les vitrages, la peinture des véhicules et les zones humides de l’asphalte. La texture d’ombre précalculée complète les ombres dynamiques de proximité.

Le jeu simule 143 voitures sur 13 circuits à sens unique. Les berlines, SUV et taxis ralentissent avant les virages, gardent leurs distances, marquent l’arrêt aux feux et freinent devant le joueur. Les 208 piétons comprennent 172 passants sur les trottoirs et 36 personnes qui traversent à neuf carrefours. Les passants proches s’interrompent et se tournent vers Noctis pendant sa transformation. Les sons de circulation s’estompent avec l’altitude.

Le moteur regroupe les façades par îlot et le mobilier par zone. Les instances de véhicules et de passants sont filtrées par distance. Les détails de proximité et les distances d’affichage diminuent avec le réglage de qualité adaptatif. Les distances concernent le rendu des objets, les effectifs indiqués concernent toute la simulation du quartier.

Tu peux explorer la ville, voler et utiliser tes pouvoirs contre les rivaux ou les drones de l’archipel. Les bâtiments n’ont pas encore d’intérieurs accessibles. Les voitures suivent des parcours programmés et le joueur ne peut pas les conduire. Les collisions des petits éléments de façade, des antennes et de la cape restent approximatives.

## Transformation en Noctis dans la version 1.10

La zone tactile suit la projection du thorax à l’écran. Le personnage baisse le regard, amène la main droite contre sa poitrine en un quart de seconde, puis se redresse. Le bras vise le plastron dans le repère du thorax, même pendant une foulée. Au repos, la caméra se rapproche légèrement dans l’axe choisi puis retrouve sa distance initiale. En pleine course, la caméra garde sa distance.

Le plastron se déploie à partir du contact. Les pièces des épaules, des avant-bras et des jambes pivotent autour des articulations. La cape se déroule depuis le col. Les dernières pièces se referment autour des yeux avant que la visière s’éclaire. Le son de chaque verrou est calé sur son mouvement. La séquence complète dure 1,5 seconde. Au retour en civil, la tenue se rétracte dans l’ordre inverse après le geste.

Le fichier `latches.gd` crée les pièces articulées une fois au démarrage. Le shader `suit.gdshader` suit les coordonnées de repos des deux tenues pour garder les transitions attachées aux membres. La silhouette finale est celle du modèle Noctis II fourni. Le test `tests/suit_test.gd` contrôle notamment le contact de la main pendant la course, l’ordre des pièces, le retour en civil, la durée de la séquence et l’orientation de la caméra à différentes cadences simulées.

## Course

Les épaules, les coudes, le thorax et la trajectoire des pieds suivent des courbes adaptées de la séquence de course de DeepMimic. Le jeu interpole les échantillons entre les poses, ajuste la longueur des foulées selon la vitesse et maintient chaque pied au sol pendant la phase d’appui. À pleine vitesse, la cadence atteint environ 187 pas par minute.

## Marche et posture

Le bassin suit le dénivelé entre les bottes au repos. À la marche, la jambe de soutien se déplie à mesure que le poids passe au-dessus du pied. La hauteur du bassin varie avec la longueur du pas. Le talon remonte moins haut pendant la course. Le calcul du retour du pied tient compte de la vitesse à laquelle la botte quitte le sol puis y revient. La cape continue à onduler après le freinage.

Le test de foulée suit les positions des hanches, des genoux et des chevilles sur le modèle. Il mesure la flexion pendant les appuis de chaque côté, la hauteur du talon, l’amplitude verticale de la tête et la stabilité des bottes. Le test vérifie aussi la posture debout et le vol stationnaire. Les mesures dépendent de la pente, de l’allure et de la phase de la foulée.

## Pilotage au joystick

Le joystick commande une direction par rapport à la caméra, au sol comme en vol. Quand on le maintient sur le côté, Noctis se tourne puis continue tout droit. La zone neutre couvre 6,5 % du rayon. La vitesse augmente progressivement jusqu’à environ 6 km/h à mi-course, puis atteint 21 km/h en bout de course. Un changement de sens freine d’abord le déplacement en cours.

Le cycle des pas dépend de la vitesse. Chaque botte garde un point d’appui sur le terrain pendant la phase de soutien. La semelle s’incline avec la pente, puis le talon se soulève au moment de la poussée. Les hanches se déplacent latéralement et le haut du corps tourne en sens inverse. La course introduit un temps de suspension, une flexion plus prononcée des coudes et un retour du talon plus haut. La cape et le son des pas suivent l’allure.

## Éveil et caméra

Le bouton ÉVEIL ou la touche E déclenche une montée en puissance. Noctis rapproche les avant-bras, abaisse le buste puis projette les bras vers l’extérieur. Au bout de 0,68 seconde, une impulsion frappe les drones dans un rayon de 24 mètres. Une crête d’énergie suit les mouvements du casque, des éclairs parcourent l’aura et les reflets de l’armure et de la cape changent. La forme reste active jusqu’au prochain appui. Elle augmente de 50 % les dégâts sur les drones une fois la transformation terminée.

Au lancement, le personnage se tient face à la caméra. Elle suit sa position en conservant une orientation fixe dans le monde. Le joueur contrôle l’angle par glissement et peut le réinitialiser avec le viseur ou la touche R. Les virages, les pouvoirs, le recul et le BOOST ne modifient plus cet angle. Le champ de vision et la distance au personnage varient toujours avec le vol et le terrain.

## Pouvoirs

Hors de Port Azur, trois drones d’entraînement gravitent dans l’archipel. Ils se déplacent, encaissent les coups, éclatent en morceaux puis reviennent après quelques secondes. Ils ne tirent pas sur Noctis. Tourner le héros vers un drone pour le viser. Les arcs colorés indiquent la cible sélectionnée pendant le tir. Glisser la caméra sans toucher au joystick permet de regarder l’action sous un autre angle. Si le joystick est maintenu, la direction suit le nouvel angle de vue.

| Bouton | Clavier | Geste et effet | Recharge depuis l’appui |
|---|---|---|---|
| MÉTAL | 1 | Un appui attire une cible et forme une couronne de huit lames. Maintenir pour prolonger le champ et attirer les débris. Relâcher pour lancer les lames. | 2,2 s |
| SOLEIL | 2 | Les mains concentrent un rayon qui suit la cible. Maintenir pour poursuivre le tir jusqu’à 2,85 s. Sans cible, le rayon suit la direction du vol et s’arrête sur le sol ou la mer. | 2,4 s |
| ARCANE | 3 | Deux sceaux lancent six projectiles guidés. Le champ hexagonal détruit les drones au contact pendant la salve. | 3,1 s |
| ONDE | F | L’onde repousse et endommage les drones dans son rayon. | 2,5 s |

Les boutons restent disponibles pendant le vol. Un appui bref suffit pour lancer chaque attaque. Sélectionner un autre pouvoir interrompt la préparation en cours, les projectiles déjà lancés continuent leur course. L’onde peut se combiner aux autres attaques. Un passage au contact en position de BOOST détruit également la cible.

Le script powers.gd gère le ciblage, les projectiles, les impacts et les sons. power_fx.gd regroupe les étincelles, les traînées et les sceaux dans un maillage partagé. Les mains sont repérées sur le squelette animé. Les débris subissent une accélération vers le sol et une résistance de l’air.

## Vol

Une fois en l’air, le joystick seul conserve la posture verticale. Sa courbe de réponse ménage une zone de précision autour du centre. À un quart de sa course vers l’avant, Noctis avance à environ 5 km/h. À pleine course, il atteint 50 km/h. Il penche légèrement le buste et laisse les jambes suivre le déplacement. Une montée ou une descente sans BOOST conserve les mains basses.

BOOST est la seule commande qui fait basculer le corps et tendre les deux bras. La vitesse de pointe en ligne droite est de 324 km/h. Dès le relâchement, le torse commence à se redresser pendant que le personnage continue de freiner. La cape reste soulevée par la vitesse résiduelle.

Les tests suivent les poignets par rapport aux épaules dans le repère du thorax. Le tableau donne les mesures simulées à 60 Hz après stabilisation en vol stationnaire.

| Temps depuis l’appui sur BOOST | Main gauche | Main droite |
|---|---:|---:|
| Déplacement de 5 cm | 67 ms | 67 ms |
| Passage au niveau de l’épaule | 183 ms | 183 ms |
| Poignet à 45 cm au-dessus de l’épaule dans le repère du buste | 300 ms | 300 ms |

Ces mesures excluent la latence tactile et celle de l’écran. Sur Android, le moteur vise 60 images par seconde et peut réduire la résolution 3D, l’anticrénelage, la densité de la végétation puis les ombres si la cadence reste basse. Les boutons conservent leur taille. Le terrain est découpé en secteurs pour que le moteur écarte les zones hors champ.

## Animation du corps

Les épaules amorcent le mouvement ensemble. Les coudes se replient au passage des mains devant le torse. Le solveur de chaque bras utilise les longueurs du modèle et conserve une légère flexion du coude. Les deux côtés du corps gardent des différences de rythme et d’amplitude. Les poignets se relâchent avec un décalage quand Noctis retire ses bras.

Au démarrage et au freinage, le thorax précède le bassin. Les cuisses entraînent ensuite les genoux et les chevilles. Même à vitesse constante, les deux jambes gardent des flexions différentes et le poids se déplace légèrement entre les hanches.

Les tests vérifient notamment que les articulations continuent de bouger à vitesse stabilisée, que les coudes restent souples et que les bras reviennent sans rotation excessive au freinage.

## Vol et appuis

Le regard précède les épaules et le bassin au début du virage. L’inclinaison dépend de l’accélération latérale. La pose change avec la vitesse ascensionnelle, l’allongement du corps et la décélération. Les bras, les poignets et les jambes réagissent avec des délais distincts. Trois chaînes articulées reproduisent les ondulations de la cape.

La poussée vers le haut s’amorce par une flexion des jambes lorsque le personnage se trouve au sol. À l’atterrissage, le jeu règle la flexion des genoux d’après la hauteur du terrain sous chaque botte. Les mouvements utilisent des ressorts amortis et une approximation cinématique des appuis. Les ondulations de la cape sont procédurales.

## Relief et éclairage

La scène utilise les textures [Aerial Grass Rock](https://polyhaven.com/a/aerial_grass_rock), [Grass Path 2](https://polyhaven.com/a/grass_path_2), [Rocky Terrain 02](https://polyhaven.com/a/rocky_terrain_02) et le panorama HDR [Sunflowers Pure Sky](https://polyhaven.com/a/sunflowers_puresky) de Poly Haven, sous [licence CC0](https://polyhaven.com/license). Ces fichiers sont regroupés dans `landscape`. Les matériaux des routes et des bâtiments se trouvent dans `city`. Les liens vers leurs sources figurent dans [THIRD_PARTY.md](THIRD_PARTY.md). Le jeu fonctionne hors ligne.

Les conifères du plateau et leurs branches sont générés par pines.gd. Ils sont décoratifs et ne bloquent pas le personnage. Le jeu réduit le nombre d’arbres et de touffes d’herbe si la cadence reste basse sur Android.

## Développement

Ouvrir project.godot dans Godot 4.7.2 avec le moteur de rendu Compatibility. Pour exécuter les tests depuis ce dossier après importation des ressources, lancer les commandes suivantes.

```sh
godot --headless --editor --quit
godot --headless --script tests/flight_test.gd
godot --headless --script tests/response_test.gd
godot --headless --script tests/powers_test.gd
godot --headless --script tests/awakening_test.gd
godot --headless --script tests/gait_test.gd
godot --headless --script tests/suit_test.gd
godot --headless --script tests/city_test.gd
godot --headless --script tests/stability_test.gd
godot --headless --script tests/launch_test.gd
godot --headless --script tests/rival_test.gd
```

Les tests de la ville, de stabilité, de décollage et de combat utilisent le point de départ normal. Les autres tests conservent leurs positions de référence sur l’archipel. Le test vérifie les trottoirs, les façades, les atterrissages, les réactions et les commandes. Il observe aussi les distances de sécurité et les traversées pendant 72,5 secondes simulées. La démonstration de Port Azur rejoue des gestes tactiles, y compris le déplacement manuel de la caméra.

La démonstration du décollage montre un départ vertical à vitesse normale puis à un tiers de la vitesse, et un départ en course avec BOOST. Chaque plan est filmé depuis un angle fixe.

La démonstration du changement de tenue simule un appui sur le torse à l’arrêt puis en courant. La démonstration de la marche et de la course utilise aussi des événements tactiles simulés, sans toucher à la caméra. La démonstration de l’Éveil fixe une fois l’angle de la caméra avant le premier rendu, puis fait pivoter Noctis au joystick. Les deux autres scénarios pilotent aussi la caméra pour montrer les mouvements de vol et les pouvoirs sous plusieurs angles.

```sh
godot --fixed-fps 24 --script tools/rival_demo.gd
godot --fixed-fps 24 --script tools/launch_demo.gd
godot --fixed-fps 24 --script tools/city_demo.gd
godot --fixed-fps 30 --script tools/suit_demo.gd
godot --fixed-fps 30 --script tools/gait_demo.gd
godot --fixed-fps 30 --script tools/awakening_demo.gd
godot --fixed-fps 60 --script tools/sequence.gd
godot --fixed-fps 30 --script tools/powers_demo.gd
```

Le squelette est déjà inclus dans le projet. Pour régénérer le modèle à partir du fichier original avec Python et NumPy, utiliser un chemin de sortie encore inexistant.

```sh
python tools/rig.py ../Noctis-II-Android.glb ../Noctis-articule.glb
```

Le civil et les courbes de course sont aussi inclus. Les sources et les licences figurent dans [THIRD_PARTY.md](THIRD_PARTY.md). Pour reconstruire ces ressources, lancer `python tools/civilian.py chemin/vers/base.obj` depuis la racine du projet. Une fois les deux modèles produits, exécuter `python tools/seams.py` depuis la racine pour inscrire les coordonnées de repos dans leurs canaux UV. Les fichiers inclus sont déjà préparés. Avec NumPy et SciPy, le script `tools/charge_audio.py` produit les sons de la transformation et `tools/lift_audio.py` celui du décollage. Pour les mouvements, lancer le script `tools/stride.py` depuis le dossier contenant `humanoid3d.txt` et `humanoid3d_run.txt`, avec NumPy et SciPy.

Le projet contient déjà les modèles, atlas et sons de Port Azur. Pour les régénérer, utiliser le civil préparé avec ses coordonnées de repos, Python 3, NumPy, Pillow, SciPy, fast-simplification 0.2.0 et les polices DejaVu de Debian. Les paramètres d’importation Godot inclus assurent la lecture en boucle et le filtrage des textures.

```sh
python3 tools/urban/blocks.py
python3 tools/urban/kit.py
python3 tools/urban/quay.py
python3 tools/urban/ambience.py
godot --headless --editor --quit
```

Pour Android, installer les modèles d’export officiels correspondant à Godot 4.7.2, puis configurer le SDK Android et le JDK dans l’éditeur. Le préréglage Android cible les architectures ARM64, ARMv7 et x86-64. Pour reproduire la variante légère, décocher ARMv7 et x86-64 avant l’export. La version d’essai fournie utilise une signature de test. Utiliser une clé distincte pour distribuer une version de production.

```sh
mkdir -p build
godot --headless --export-debug Android "$PWD/build/Altitude.apk"
```

Le workflow GitHub Actions « Prototype Android » peut être lancé manuellement après dépôt des sources. Il crée un APK de débogage avec une clé temporaire. Une autre signature peut nécessiter la désinstallation de l’ancienne version de test.

## Périmètre

L’archipel se répète tous les 1 792 mètres. Le sol est échantillonné sous le héros et devant lui. Le système de suivi ne résout pas toutes les collisions de la cape ou des pieds sur pente forte. Les drones sont destructibles. Les pouvoirs produisent des impacts sur le relief et des remous sur l’eau sans modifier durablement le terrain. La capture vidéo est un rendu du moteur sur ordinateur à cadence imposée. Les tests fonctionnels ne mesurent pas les performances sur un téléphone.
