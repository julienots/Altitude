"""Écrit docs/credits_audio.md à partir des fichiers réellement employés (sources.json) et des index des dépôts d'origine."""
import collections
import html
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.environ.get("ALTITUDE_SOURCES", sys.argv[1] if len(sys.argv) > 1 else "")
used = json.load(open(os.path.join(HERE, "sources.json")))
packs = collections.defaultdict(lambda: [set(), set()])
for sid, files in used.items():
    for f in files:
        k = f.split("/")
        packs["/".join(k[:3]) if k[0] == "soundcn" else "/".join(k[:2])][0].add(sid)
        packs["/".join(k[:3]) if k[0] == "soundcn" else "/".join(k[:2])][1].add(f)

rows, missing = [], []
for p in sorted(packs):
    repo, name = p.split("/")[0], p.split("/")[-1]
    ids = " ".join("`%s`" % i for i in sorted(packs[p][0]))
    if repo == "soundcn" or "kenney" in repo:
        slug = name.replace("kenney_", "")
        rows.append(("Kenney — " + slug.replace("-", " ").title(), "Kenney", "https://kenney.nl/assets/" + slug, len(packs[p][1]), ids))
        continue
    t = open(os.path.join(SRC, repo, "README.md"), encoding="utf-8").read()
    m = re.search(r'<b><a href="%s">(.*?)</a></b><br><sub>by (.*?) · <a href="(https://opengameart\.org/[^"]+)"' % re.escape(name), t)
    if not m:
        missing.append(p)
        continue
    rows.append((html.unescape(m[1]), html.unescape(re.sub("<.*?>", "", m[2])), m[3], len(packs[p][1]), ids))
assert not missing, missing
rows.sort(key=lambda r: r[0].lower())
synth = sorted(k for k, v in used.items() if not v)
o = open(os.path.join(HERE, "..", "..", "docs", "credits_audio.md"), "w", encoding="utf-8")
o.write("""# Crédits audio

Toutes les sources sont versées au domaine public sous **CC0 1.0** (https://creativecommons.org/publicdomain/zero/1.0/) : aucune attribution n'est exigée, elle est donnée par respect. Aucun fichier d'origine n'est livré tel quel : chacun est découpé, filtré, superposé à d'autres et à de la synthèse par `tools/audio/`. `tools/audio/sources.json` donne, son par son, la liste exacte des fichiers employés.

Copies consultées : `github.com/zuujis-cc0/opengameart-sound-effect*` et `opengameart-kenney-sound-effect` (index avec auteur et page OpenGameArt de chaque lot), `github.com/kapishdima/soundcn` (copies des lots Kenney). Les pages OpenGameArt et Kenney elles-mêmes n'étaient pas accessibles depuis l'atelier : la licence est celle qu'indiquent les dépôts et les fichiers de licence joints aux lots.

Écartés parce que la licence du lot contredit l'index CC0 : « Gunshot sounds » (fichier joint CC-BY 3.0), « 12 / 40 wet towel… » (fichier joint MIT et autres), « Jahrmarkt Athmo » (musique de foire de provenance inconnue).

## Musique
Composée et orchestrée pour le jeu (`tools/audio/partition.py`), jouée avec de vrais instruments échantillonnés :

| Banque | Auteur | Lien | Licence |
|---|---|---|---|
| Versilian Studios Chamber Orchestra 2, édition communautaire | Versilian Studios et contributeurs | https://github.com/sgossner/VSCO-2-CE | CC0 1.0 |
| Versilian Community Sample Library | Versilian Studios et contributeurs | https://github.com/sgossner/VCSL | CC0 1.0 |

## Enregistrements
| Lot | Auteur | Lien | Fichiers | Licence | Sons du jeu |
|---|---|---|---|---|---|
""")
for r in rows:
    o.write("| %s | %s | %s | %d | CC0 1.0 | %s |\n" % tuple(str(c).replace("|", "/") if i < 2 else c for i, c in enumerate(r)))
o.write("\n## Synthèse seule\nCréés pour le jeu, sans enregistrement : %s.\n" % " ".join("`%s`" % s for s in synth))
print(len(rows), "lots,", sum(r[3] for r in rows), "fichiers sources,", len(synth), "sons de synthèse")
