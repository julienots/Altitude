# Crédits des personnages et des animations

Tout ce qui est livré dans `characters/` vient des sources ci-dessous, transformées par les scripts de `tools/characters/`. Aucune ressource AGPL, GPL, NC, ND ou SA. Aucun service payant.

| Élément | Source | Licence | Usage |
|---|---|---|---|
| Corps humain de base, morphologies, expressions, yeux, sourcils, cils, dents, chevelures, vêtements, chaussures, textures de peau | MakeHuman et MPFB2 (makehumancommunity.org), lus dans leur conversion publiée par le dépôt NastyFFM/HumanGenWeb | CC0 1.0 pour les données graphiques | Noé, Braise, Givre, l'Aiguilleur, voyous et passants ; morphologie mêlée, atlas refaits, recoloration, costumes ajoutés |
| Marche, marche vive, trot, course, attentes, une conversation | CMU Graphics Lab Motion Capture Database, conversion BVH de Bruce Hahne, dépôt una-dinosauria/cmu-mocap. Prises 09_01, 16_15, 16_21, 18_08, 82_08, 104_48, 137_23, 139_02, 140_01 | Libre d'usage, y compris commercial ; revente des données brutes interdite | Reciblées, bouclées, appuis verrouillés. Les données brutes ne sont pas dans le dépôt |
| Combat, coups reçus, chutes, relevés, esquives, gestes, sorts, sprint, vol stationnaire, assise | Mesh2Motion (mesh2motion.org), dépôt Mesh2Motion/mesh2motion-app | CC0 1.0 | Reciblées et retouchées |
| Armure et cape de Noctis | Modèle d'origine du projet, `source/noctis_1_14.glb` | Ressource du projet | Re-liée au squelette commun, matériaux refaits |
| Costumes de Braise, Givre et de l'Aiguilleur, foulards, bonnet, collants, relief `detail_armure.png`, poses de parade, bras croisés, abri, pointage, vol rapide | Créés pour Altitude par les scripts du dépôt | Ressource du projet | |

Remerciement demandé par l'université Carnegie Mellon :

> The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

Outils de fabrication, non embarqués dans le jeu : NumPy, SciPy, Pillow, meshoptimizer (MIT).
