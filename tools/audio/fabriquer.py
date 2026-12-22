"""Fabrique la banque : fabriquer.py [motif…]  (sans motif : tout). Écrit audio/sons/ et le tableau audio/catalogue.gd."""
import fnmatch
import json
import os
import sys

import base
import dsp
import effets_corps  # noqa: F401
try:
    import effets_pouvoirs  # noqa: F401
    import effets_monde  # noqa: F401
    import effets_boucles  # noqa: F401
except ModuleNotFoundError as e:
    print("module absent :", e.name)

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
            line.append("%.2f/%.0f/%.0f" % (len(x) / dsp.SR, dsp.peak_db(x), dsp.lufs(x) if s["loop"] else dsp.loud_short(x, s["win"])))
        used[name] = sorted(base.USED.get(name, []))
        print("%-24s %s" % (name, " ".join(line)), flush=True)
    json.dump({k: used[k] for k in sorted(used) if k in base.SOUNDS}, open(STATE, "w"), indent=1, ensure_ascii=False)
