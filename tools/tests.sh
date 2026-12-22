#!/usr/bin/env bash
# Lance toutes les suites (ou celles passées en argument), deux à la fois. GODOT=chemin du moteur.
cd "$(dirname "$0")/.."
export GODOT=${GODOT:-godot} OUT=${OUT:-$(mktemp -d)}
one() {
  # « fichier:volet » ne joue qu'un volet ; chaque suite a son propre dossier utilisateur (sauvegardes isolées).
  f=${1%%:*}; volet=; [ "$f" = "$1" ] || volet=${1#*:}
  n=$(basename "$f" .gd)${volet:+_$volet}; t0=$SECONDS; set -- "$f"
  export XDG_DATA_HOME="$OUT/donnees_$n"; mkdir -p "$XDG_DATA_HOME"
  if grep -q '^extends SceneTree' "$1"; then a=(--script "$1"); else a=(--fixed-fps 60 --script tests/run.gd -- "res://$1" $volet); fi
  timeout "${LIMITE:-900}" "$GODOT" --headless "${a[@]}" > "$OUT/$n.log" 2>&1; c=$?
  # En accéléré, le serveur audio de Godot 4.7.2 peut lire un réglage de bus déjà libéré (gardé deux images seulement :
  # audio_server.cpp, bus_details_graveyard). Un plantage du moteur est donc annoncé, puis rejoué une seule fois.
  if [ $c -eq 134 ] || [ $c -eq 139 ]; then
    cp "$OUT/$n.log" "$OUT/$n.plantage.log"; echo "PLANTAGE DU MOTEUR $n (code $c), relancé une fois : $OUT/$n.plantage.log"
    timeout "${LIMITE:-900}" "$GODOT" --headless "${a[@]}" > "$OUT/$n.log" 2>&1; c=$?
  fi
  # Une erreur de script compte comme un échec, même si le test sort à 0.
  e=$(grep -c 'SCRIPT ERROR' "$OUT/$n.log")
  [ $c -eq 0 ] && [ "$e" -eq 0 ] && r=OK || r=ÉCHEC
  echo "$r $n (code $c, erreurs de script $e, $((SECONDS-t0)) s) $OUT/$n.log"
  [ $r = OK ]
}
export -f one
if [ $# -eq 0 ]; then
  for t in tests/*_test.gd; do
    if [ "$t" = tests/missions_test.gd ]; then
      for v in branche1 branche2 sauvegarde jetons duels monde defis fuites; do set -- "$@" "$t:$v"; done
    else set -- "$@" "$t"; fi
  done
fi
printf '%s\n' "$@" | xargs -P "${JOBS:-2}" -I{} bash -c 'one {}'
