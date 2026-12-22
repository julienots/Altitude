# Contrats entre modules (à lire en entier avant de coder)

Unités : mètres, secondes. Y en haut. Avant d'un personnage = -Z local. Niveau de la mer y=0, rues à y≈6. Centre-ville en (0,0,0). Monde ±1500 m.
GDScript typé, indentation tabulation, commentaires et textes en français. Pas de `class_name` en dehors de ceux listés ici.
**Chacun n'écrit que dans son dossier**, plus `tests/<module>_*.gd`, `tools/<module>/`, `docs/<module>.md`. Chacun travaille dans sa copie (git worktree) et commite localement sur sa branche ; aucun push, l'intégrateur fusionne.
Besoin d'un changement ailleurs : le signaler dans le rapport final, ne pas l'éditer. Tout module doit tourner sans les autres (vérifier `null`, groupes).

## Couches physiques (Jolt)
1 décor fixe · 2 objets dynamiques · 3 joueur · 4 ennemis · 5 civils · 6 véhicules · 7 déclencheurs

## core/ (intégrateur)
Autoload `Game` (core/game.gd) : références `player`, `city`, `missions`, `hud`, `fx`, réglages, signaux. Classe `Hit` (core/hit.gd).
Tout ce qui encaisse est dans le groupe `combatants` ou `breakables` et possède `take_hit(hit: Hit)`.
Autoload `Sound` (audio/sound.gd).

## characters/ — `class_name Avatar extends Node3D` (characters/avatar.gd)
```
static func create(look: StringName) -> Avatar   # noctis, braise, givre, aiguilleur, voyou_1..4, civil_h_1..6, civil_f_1..6
var move_velocity: Vector3      # vitesse monde, écrite par le contrôleur à chaque tick physique
var mode: int                   # enum Mode {GROUND, AIR, FLY, RAGDOLL}
var boost: float                # 0..1, posture de vol rapide
var bank: float                 # -1..1, virage
var aim_target: Vector3 ; var aim_weight: float   # regard et visée
var suit_progress: float        # noctis seul : 0 civil, 1 armure. Piloté par fx/
var suit_meshes: Array[MeshInstance3D] ; var civil_meshes: Array[MeshInstance3D]
func play(action: StringName, speed := 1.0, blend := 0.12) -> float   # durée réelle ; 0 si inconnue
func stop_action(blend := 0.2) ; func current_action() -> StringName ; func has_action(a) -> bool
func anchor(name: StringName) -> Vector3   # hand_l hand_r head chest hips foot_l foot_r
func anchor_transform(name: StringName) -> Transform3D
func ragdoll(impulse: Vector3, at: Vector3) ; func recover()   # se relève depuis la pose ragdoll
func set_lod(level: int)        # 0 proche, 1 moyen, 2 loin
signal action_event(action: StringName, event: StringName)   # hit, release, end
signal footstep(foot: StringName, position: Vector3, speed: float)
```
L'origine d'Avatar est au sol entre les pieds. Le contrôleur oriente l'Avatar en lacet (rotation.y) ; l'inclinaison de vol est interne.
Actions minimales : jump_start, land_light, land_heavy, takeoff, dodge_l, dodge_r, dodge_b, block_loop, punch_1..4, kick_1..3, uppercut, ground_slam,
hit_front, hit_back, hit_l, hit_r, hit_heavy, knockdown, getup_front, getup_back, death, cast_beam_loop, cast_push, cast_pull_loop, cast_throw,
cast_shield_loop, transform, awaken, talk_1..2, phone_loop, sit_loop, lean_loop, cower_loop, flee (locomotion), cheer, point, taunt, pistol_aim, pistol_shoot.
Position de repos stockée par sommet en CUSTOM0 (rgb, mètres) sur les maillages de noctis, pour les fronts de transformation.

## city/ — `class_name City extends Node3D` (city/city.gd)
```
func setup() -> void                       # construit ; peut émettre load_progress(ratio)
signal load_progress(ratio: float)
var spawn_point: Transform3D
func floor_height(p: Vector3) -> float     # sol/toit sous p (descend depuis p.y+1)
func district(p: Vector3) -> String        # nom affiché ; func street_name(p) -> String
func surface(p: Vector3) -> StringName     # asphalte, beton, herbe, metal, bois, sable, eau, verre, gravier
func water_height(p: Vector3) -> float
func update_focus(p: Vector3, velocity: Vector3) -> void   # chargement par secteurs, LOD, circulation, passants
var time_of_day: float (0..24) ; var weather: StringName (clair, couvert, pluie)
func set_time(h: float, duration := 0.0) ; func set_weather(w: StringName, duration := 4.0)
func place(id: StringName) -> Transform3D  # lieux nommés pour les missions (liste dans docs/city.md)
func random_street_point(center: Vector3, rmin: float, rmax: float) -> Vector3   # trottoir libre
func path_on_sidewalks(a: Vector3, b: Vector3) -> PackedVector3Array
func scare(p: Vector3, radius: float) -> void  # les passants fuient, les voitures freinent
func map_texture() -> Texture2D ; func world_to_map(p: Vector3) -> Vector2   # 0..1
```
Lieux obligatoires : appartement_noe, labo_helion, tour_helion_toit, tour_helion_parvis, caserne, hopital, commissariat, banque, port_grues, entrepot, pont_milieu,
parc_kiosque, place_centrale, metro_entree, stade_toit, phare, villa_quai, chantier.
Voitures : corps couche 6, groupe `breakables`, `take_hit` (bosses, vitres, feu), et `func grab(on: bool)` pour la télékinésie (deviennent RigidBody3D).
Les passants utilisent `Avatar` si characters/avatar.gd existe, sinon une capsule.

## fx/ — pouvoirs, transformation, destruction, particules
`fx/fx.gd` (`class_name FX extends Node3D`, un seul, référencé par Game.fx) :
```
func impact(kind: StringName, point: Vector3, normal: Vector3, strength := 1.0)   # punch, beam, shock, metal, fire, ice, bullet, landing, glass, concrete
func explosion(point: Vector3, radius: float, power: float)
func debris(point: Vector3, normal: Vector3, amount: int, material: StringName)
func crack(point: Vector3, normal: Vector3, size: float)
func speed_effects(avatar: Avatar, velocity: Vector3)   # chaque image, par le joueur
func warm_up() -> void    # compile tous les matériaux au chargement
signal shake(amount: float, point: Vector3)   # caméra
signal slowmo(scale: float, duration: float)
```
`fx/powers.gd` (`class_name Powers extends Node3D`, enfant du joueur) :
```
func setup(body: CharacterBody3D, avatar: Avatar)
func press(power: StringName, on: bool)     # solaire, onde, metal, arcane, eveil
func set_aim(origin: Vector3, direction: Vector3)   # viseur caméra, chaque tick
func tick(dt: float) ; var energy: float (0..100) ; var cooldowns: Dictionary ; var active: StringName
func shield_filter(hit: Hit) -> bool        # true si absorbé
signal power_started(p) ; signal power_ended(p)
```
`fx/transformation.gd` (`class_name Transformation extends Node3D`) : `func setup(avatar)`, `func toggle(to_suit: bool)`, `func instant(to_suit: bool)`, `var busy: bool`, `signal finished(suited: bool)`.
Pouvoirs des boss dans fx/villain_powers.gd : `VillainPowers`, `func setup(body, avatar, kind)`, `func cast(attack: StringName, target: Vector3) -> float`,
attaques : braise {jet, boules, nova, pluie}, givre {souffle, pics, mur, blizzard}, aiguilleur {metal, drones, impulsion, seisme}. Signal `warn(attack, point, radius, delay)`.

## missions/ et ui/
`missions/missions.gd` (`class_name Missions extends Node3D`) : histoire, délits, IA des ennemis (missions/enemy.gd `class_name Enemy extends CharacterBody3D`),
boss, civils à sauver, objets, progression, sauvegarde (`missions/save.gd`). `ui/hud.gd` (`class_name HUD extends Control`) : commandes tactiles, menus, carte, dialogues.
Commandes produites par HUD, lues par le joueur via `Game.input` :
```
Game.input.stick: Vector2 (y<0 = avancer) ; look_delta: Vector2 (consommé par la caméra) ; held: Dictionary[StringName,bool] ; signal pressed(a) ; signal released(a)
actions : boost up down jump attack heavy dodge block solaire onde metal arcane eveil suit lock interact pause map camera
```
Le HUD appelle `Game.input.set_held(action, on)`. Le clavier et la souris passent par le même objet (core/player_input.gd, intégrateur).

## player/ (intégrateur)
`class_name Player extends CharacterBody3D` : `avatar, powers, transformation, suited: bool, flying: bool, health, max_health, speed, combo: int, lock_target: Node3D`,
signaux `damaged(hit)`, `defeated`, `landed(speed)`, `suit_changed(suited)`, `combo_changed(n)`. Méthodes `teleport(t: Transform3D)`, `heal(n)`, `freeze(on: bool)`.

## audio/ — autoload `Sound`
```
func at(id: StringName, position: Vector3, db := 0.0, pitch := 1.0) ; func ui(id: StringName)
func loop(id: StringName, parent: Node3D, db := 0.0) -> AudioStreamPlayer3D   # l'appelant règle volume/pitch et le libère
func music(state: StringName)   # menu, calme, tension, combat, boss, triomphe, silence
func ambience(state: Dictionary)  # {hour, altitude, district, rain}
func wind(speed: float) ; func set_volume(bus: StringName, linear: float)
```
Un id inconnu ne plante jamais : avertissement unique, silence. Liste des ids dans docs/audio.md.

## Ressources
CC0 (ou domaine public, MIT, OFL, CC-BY créditée). Jamais AGPL/GPL/NC/ND/SA. Chaque source est inscrite dans `docs/credits_<module>.md` avec lien et licence.
Rien de payant : aucun outil de génération facturé.
