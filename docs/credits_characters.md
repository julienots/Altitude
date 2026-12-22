# Crédits des personnages et des animations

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
