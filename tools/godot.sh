#!/bin/sh
# Usage : tools/godot.sh [--gl] arguments godot…  Rendu logiciel dans un écran virtuel (Vulkan mobile par défaut, --gl = repli OpenGL).
G=${GODOT:-/tmp/claude-0/s/270480241889/scratchpad/godot/Godot_v4.7.2-stable_linux.x86_64}
if [ "$1" = "--gl" ]; then shift; D="--rendering-driver opengl3 --rendering-method gl_compatibility"; else D="--rendering-method mobile"; export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json; fi
# Avec la ville entière, lavapipe plante parfois pendant le chargement (environ une fois sur trois, plus souvent avec
# GALLIUM_OVERRIDE_CPU_CAPS=sse4.1, à réserver aux bancs d'effets isolés) : relancer la commande.
exec xvfb-run -a -s '-screen 0 1280x720x24' "$G" $D --audio-driver Dummy "$@"
