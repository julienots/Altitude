#!/usr/bin/env python3
"""Assemble THIRD_PARTY.md (embarqué dans l'application, lu par le générique) à partir de docs/credits_*.md."""
import pathlib, re
racine = pathlib.Path(__file__).resolve().parent.parent
sortie = ["# Sources et licences d'Altitude 2.0", "",
    "Fichier assemblé par `tools/credits.py` à partir de `docs/credits_*.md`. Aucune ressource sous licence NC, ND, SA, GPL ou AGPL.", "",
    "Moteur : Godot Engine 4.7.2, licence MIT, © Juan Linietsky, Ariel Manzur et les contributeurs de Godot. Texte complet affiché à la fin du générique.", ""]
for nom in ["characters", "city", "fx", "missions", "audio"]:
    texte = (racine / "docs" / f"credits_{nom}.md").read_text(encoding="utf-8").strip()
    sortie += [re.sub(r"^#", "##", texte, flags=re.M), ""]
(racine / "THIRD_PARTY.md").write_text("\n".join(sortie), encoding="utf-8")
