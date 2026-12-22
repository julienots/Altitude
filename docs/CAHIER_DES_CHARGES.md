# ALTITUDE 2.0 — cahier des charges

Demande de Julien : refaire le jeu « à mort » au-dessus de la 1.14. Vraie ville ultra détaillée, sans bug, mouvements de personnages
badass, fluides et réalistes, super-pouvoirs réalistes, transformation réaliste. Open world de super-héros, vilains, aventure.
Interdits : rendu « jouet », tout en blocs carrés, textes creux, contenu à moitié fini, bouton qui ne fait rien.

## Pitch
Port Azur, ville portuaire du Sud. Le jour, Noé Vasseur, 24 ans, technicien de maintenance. La nuit de l'explosion du laboratoire Hélion,
il a été fusionné avec NOCTIS, une armure de nanofibres. Trois autres survivants ont changé eux aussi : BRAISE (Inès Karam, pompière,
chaleur), GIVRE (Anton Leduc, cryogéniste, froid) et l'AIGUILLEUR (Marc Hélion, patron du labo, métal et drones). L'Aiguilleur veut
rallumer le réacteur sous la tour Hélion. Ton : film de super-héros au premier degré, sobre, dialogues courts et parlés.

## Cible technique
Samsung Galaxy A26 (Exynos 1380, Mali-G68 MP5, 1080x2340, 6 Go), Android, hors ligne. Godot 4.7.2, rendu **Mobile (Vulkan)**, repli OpenGL.
30 i/s tenus au pire, 60 visés, avec échelle de résolution dynamique.
Budgets par image : 350 draw calls, 400 k triangles, 1 lumière directionnelle ombrée, 8 omni sans ombre. Textures ≤ 350 Mo (ASTC).
APK arm64 ≤ 250 Mo. Aucune compilation de shader pendant l'action (préchauffage au chargement).

## Critères de réception
1. **Personnages** : visage, mains et doigts crédibles, peau et tissus texturés PBR. Aucune pose en T, aucun pied qui glisse (< 3 cm), aucun coude
   retourné, aucune coupure visible entre deux animations. Marche, course, sprint, départ, arrêt, demi-tour, saut, atterrissage léger et lourd
   (genou au sol), stationnaire, vol, vol rapide, virages inclinés, coups enchaînés, esquive, parade, encaissement, chute, relevé.
2. **Ville** : au moins 5 quartiers reconnaissables, rez-de-chaussée modélisés, fenêtres avec intérieurs en parallaxe, matériaux photo, toits équipés,
   mobilier, arbres, circulation, passants, port, parc, pont. Aucun trou, aucun z-fighting, aucun bâtiment flottant, aucun « pop » brutal.
3. **Lumière** : cycle jour, coucher de soleil, nuit avec fenêtres et enseignes allumées, pluie avec sol mouillé.
4. **Pouvoirs** : physiquement motivés (lumière, chaleur, poussière, débris, onde de pression, recul), jamais de « boule de couleur » plate.
5. **Transformation** : l'armure se construit depuis le torse, plaque par plaque, sur le corps en mouvement, avec son et lumière. Réversible.
6. **Aventure** : prologue jouable, au moins 8 missions scénarisées, 3 boss, délits aléatoires, objets à trouver, progression, sauvegarde, carte, fin.
7. **Son** : ville, vent, pas selon la matière, impacts, pouvoirs, musique adaptative.
8. **Stabilité** : suites automatiques vertes, partie complète terminable, pause et reprise Android, sauvegarde corrompue récupérée.
