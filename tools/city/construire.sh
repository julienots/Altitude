#!/bin/sh
# Reconstruit toute la ville : plan, sols, immeubles, mobilier, cartes, tuiles, puis empaquetage Godot. Durée : environ 5 minutes.
set -e
cd "$(dirname "$0")"; G=${GODOT:-/tmp/claude-0/s/270480241889/scratchpad/godot/Godot_v4.7.2-stable_linux.x86_64}; T=${VILLE_TMP:-/tmp/claude-0/s/270480241889/scratchpad/ville/data}
for e in ${ETAPES:-plan sol mobilier batiments circulation surfaces foret vegetation objets voitures monde tuiles pack fiche import}; do echo "== $e"; case $e in
 pack) printf '[compression]\nformats/zstd/compression_level=19\nformats/zstd/long_distance_matching=true\n' > ../../override.cfg; timeout 1500 $G --headless --path ../.. --script tools/city/pack.gd -- $T ${PAQUETS:-sol bat arbres objets voitures} 2>&1 | grep -E "fichiers|ERROR.*(city|Paquet)" ; rm -f ../../override.cfg ;;
 fiche) $G --headless --path ../.. --script tools/city/fiche.gd -- $T 2>&1 | grep -E "fiche|ERROR.*city" ;;
 import) $G --headless --path ../.. --import 2>&1 | grep -E "ERROR" || true ;;
 *) python3 $e.py | tail -2 ;; esac; done
