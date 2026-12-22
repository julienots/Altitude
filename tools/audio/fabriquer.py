"""Fabrique la banque : fabriquer.py [motif…]  (sans motif : tout). Écrit audio/sons/ et le tableau audio/catalogue.gd."""
import fnmatch
import json
import os
import sys

import base
import dsp
import effets_corps  # noqa: F401
import effets_pouvoirs  # noqa: F401
import effets_monde  # noqa: F401
import effets_boucles  # noqa: F401

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "audio", "sons")
STATE = os.path.join(ROOT, "tools", "audio", "sources.json")

if __name__ == "__main__":
    pats = sys.argv[1:] or ["*"]
    used = json.load(open(STATE)) if os.path.exists(STATE) else {}
    for name, s in base.SOUNDS.items():
        if not any(fnmatch.fnmatch(name, p) for p in pats):
            continue
        base.USED.pop(name, None)
        line = []
        for i in range(s["n"]):
            x = base.build(name, i)
            f = os.path.join(OUT, name + ("_%d" % (i + 1) if s["n"] > 1 else ""))
            for e in (".wav", ".ogg"):
                if os.path.exists(f + e):
                    os.remove(f + e)
            if s["kind"] == "wav":
                dsp.save_wav(f + ".wav", x)
            else:
                dsp.save_ogg(f + ".ogg", x, s["q"])
            x = dsp.load(f + "." + s["kind"], not s["st"])
            line.append("%.2f/%.0f/%.0f" % (len(x) / dsp.SR, dsp.peak_db(x), dsp.lufs(x) if s["loop"] else dsp.loud_short(x, s["win"])))
        used[name] = sorted(base.USED.get(name, []))
        print("%-24s %s" % (name, " ".join(line)), flush=True)
    json.dump({k: used[k] for k in sorted(used) if k in base.SOUNDS}, open(STATE, "w"), indent=1, ensure_ascii=False)

    # Réglages d'import : QOA pour les impacts, boucle inscrite dans la ressource pour les lits et la musique.
    def importer(path, loop):
        f = os.path.join(ROOT, path) + ".import"
        if os.path.exists(f):
            t = open(f).read()
            if path.endswith(".ogg"):
                t2 = t.replace("loop=" + str(not loop).lower() + "\n", "loop=" + str(loop).lower() + "\n")
                if t2 != t:
                    open(f, "w").write(t2)
            return
        if path.endswith(".wav"):
            t = '[remap]\n\nimporter="wav"\ntype="AudioStreamWAV"\n\n[params]\n\nforce/8_bit=false\nforce/mono=false\nforce/max_rate=false\nedit/trim=false\nedit/normalize=false\nedit/loop_mode=1\ncompress/mode=2\n'
        else:
            t = '[remap]\n\nimporter="oggvorbisstr"\ntype="AudioStreamOggVorbis"\n\n[params]\n\nloop=%s\nloop_offset=0.0\nbpm=0\nbeat_count=0\nbar_beats=4\n' % str(loop).lower()
        open(f, "w").write(t)

    # ------------------------------------------------------------ tableau pour le jeu et pour les contrôles
    MUSIC = {"nappe": 1, "theme": 1, "pulse": 1, "ostinato": 1, "percussions": 1, "cuivres": 1, "boss": 1, "tension": 1, "menu": 2, "triomphe": 0, "accent": 0}
    LEVEL = dict(nappe=-22, theme=-21, pulse=-21, ostinato=-20, percussions=-20, cuivres=-20, boss=-19, tension=-22, menu=-19, triomphe=-17, accent=-17)
    bank, rows, missing = {}, [], []
    for name, s in base.SOUNDS.items():
        fs = ["audio/sons/%s%s.%s" % (name, "_%d" % (i + 1) if s["n"] > 1 else "", s["kind"]) for i in range(s["n"])]
        missing += [f for f in fs if not os.path.exists(os.path.join(ROOT, f))]
        bank[name] = dict(files=fs, loop=s["loop"], st=s["st"], head=s["head"], target=s["target"], win=s["win"])
        rows.append('\t&"%s": [%d, "%s", %.1f, %.3f, %.1f, &"%s", %d, %d, %.2f, &"%s", %s],' % (
            name, s["n"], s["kind"], s["gain"], s["pitch"], s["vol"], s["reach"], s["prio"], s["voices"], s["gap"], s["bus"], "true" if s["loop"] else "false"))
    for k, m in MUSIC.items():
        f = "audio/musique/noctis_%s.ogg" % k
        bank["musique_" + k] = dict(files=[f], loop=m > 0, st=True, head=False, target=LEVEL[k], win=.4, music=True, sync=m == 1)
        if not os.path.exists(os.path.join(ROOT, f)):
            missing.append(f)
    for b in bank.values():
        for f in b["files"]:
            importer(f, bool(b["loop"]))
    json.dump(bank, open(os.path.join(ROOT, "tools", "audio", "banque.json"), "w"), indent=0, ensure_ascii=False)
    tpl = open(os.path.join(ROOT, "tools", "audio", "catalogue.modele.gd")).read()
    open(os.path.join(ROOT, "audio", "catalogue.gd"), "w").write(tpl.replace("\t# SONS", "\n".join(rows)))
    print(len(bank), "sons,", sum(len(b["files"]) for b in bank.values()), "fichiers", "; MANQUENT " + str(missing) if missing else "")
