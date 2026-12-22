# Altitude 2.0

Jeu d'action en monde ouvert pour Android, jouable hors ligne. Tu incarnes Noé Vasseur, technicien d'astreinte à Port Azur, qui devient Noctis : armure de fibres vivantes, cape, vol libre et pouvoirs tirés du soleil. Un prologue et dix missions, des vilains, une ville entière à parcourir à pied ou à 150 m/s.

La version 2.0 est une réécriture complète. La 1.14 reste dans l'historique et sur la branche `main` tant que la 2.0 n'y est pas fusionnée. Les deux applications s'installent côte à côte.

## Commandes

| Geste | Tactile | Clavier |
|---|---|---|
| Se déplacer | joystick à gauche | W A S D |
| Regarder | glisser au centre | souris |
| Sauter, décoller, monter | flèche vers le haut | Espace |
| Descendre | flèche vers le bas, en vol | Ctrl |
| Courir, accélérer en vol | chevrons | Maj |
| Frapper, coup lourd | boutons poing et coup lourd | J, K |
| Esquiver, parer | esquive, bouclier | L, I |
| Pouvoirs | bouton solaire, puis l'éventail | 1 à 5 |
| Verrouiller une cible | viseur | Tab |
| Agir, parler | bouton qui apparaît près de l'objet | E |
| Armure ou civil | bouton masque | T |
| Carte, pause | en haut à droite | M, Échap |

## Contenu

- **Histoire** : prologue et dix missions en trois actes, des choix qui changent la suite, sauvegarde automatique et points de reprise.
- **Ville** : le Centre, la Butte, le quartier Hélion, les Jacarandas, les Docks, le Front de mer, les collines et la rive des Pins ; circulation, passants, vitrines, cycle du jour et météo.
- **Combat** : enchaînements, parade, esquive parfaite au ralenti, ennemis qui se coordonnent, quatre vilains principaux avec leurs phases et leur point faible.
- **Pouvoirs** : rayon solaire, onde de choc, emprise sur le métal, bouclier, éveil. Ils marquent le décor : brûlures, fissures, débris, vitres.
- **Autour de l'histoire** : délits de rue, courses en vol, objets cachés, aptitudes, teintes d'armure, trois difficultés.

## Technique

Godot 4.7.2, rendu mobile Vulkan avec repli OpenGL, physique Jolt. Android arm64, à partir d'Android 7. La résolution interne s'adapte à la température et à la cadence du téléphone.

| Dossier | Rôle | Documentation |
|---|---|---|
| `core/`, `player/` | assemblage, héros, caméra | `docs/CONTRATS.md` |
| `characters/` | corps, visages, animation, posture | `docs/characters.md` |
| `city/` | ville, circulation, ciel | `docs/city.md` |
| `fx/` | pouvoirs, transformation, dégâts | `docs/fx.md` |
| `missions/`, `ui/` | histoire, ennemis, interface | `docs/missions.md` |
| `audio/` | sons, musique, mixage | `docs/audio.md` |

```sh
GODOT=/chemin/vers/godot tools/tests.sh              # toutes les suites, en parallèle
GODOT=/chemin/vers/godot tools/tests.sh tests/player_test.gd
```

L'action GitHub « Android » lance les tests puis construit l'APK. Les sources et licences des ressources sont dans `THIRD_PARTY.md`, affiché aussi dans le générique du jeu.
