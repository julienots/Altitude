#!/bin/sh
# Usage : tools/ui/captures.sh LARGEUR HAUTEUR DOSSIER [écrans…]
G=${GODOT:-/tmp/claude-0/s/270480241889/scratchpad/godot/Godot_v4.7.2-stable_linux.x86_64}
W=$1; H=$2; D=$3; shift 3; mkdir -p "$D"
export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
exec xvfb-run -a -s "-screen 0 ${W}x${H}x24" "$G" --path . --rendering-method mobile --audio-driver Dummy --resolution ${W}x${H} --fixed-fps 20 --script tests/run.gd -- res://tools/ui/captures.gd "$D" "$@"
