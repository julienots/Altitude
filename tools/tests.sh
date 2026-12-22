#!/usr/bin/env bash
# Lance toutes les suites (ou celles passées en argument), deux à la fois. GODOT=chemin du moteur.
cd "$(dirname "$0")/.."
export GODOT=${GODOT:-godot} OUT=${OUT:-$(mktemp -d)}
one() {
  n=$(basename "$1" .gd); t0=$SECONDS
  if grep -q '^extends SceneTree' "$1"; then a=(--script "$1"); else a=(--fixed-fps 60 --script tests/run.gd -- "res://$1"); fi
  timeout "${LIMITE:-900}" "$GODOT" --headless "${a[@]}" > "$OUT/$n.log" 2>&1; c=$?
  # Une erreur de script compte comme un échec, même si le test sort à 0.
  e=$(grep -c 'SCRIPT ERROR' "$OUT/$n.log")
  [ $c -eq 0 ] && [ "$e" -eq 0 ] && r=OK || r=ÉCHEC
  echo "$r $n (code $c, erreurs de script $e, $((SECONDS-t0)) s) $OUT/$n.log"
  [ $r = OK ]
}
export -f one
[ $# -gt 0 ] || set -- tests/*_test.gd
printf '%s\n' "$@" | xargs -P "${JOBS:-2}" -I{} bash -c 'one {}'
