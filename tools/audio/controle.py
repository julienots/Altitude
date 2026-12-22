"""Contrôle numérique de la banque livrée. Sort en erreur si un fichier est hors tolérance.

controle.py [-v]  — crête, niveau, composante continue, silence de tête, raccord de boucle, écrêtage, spectre, poids.
"""
import json
import os
import sys

import numpy as np

import dsp

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CAT = json.load(open(os.path.join(ROOT, "tools", "audio", "banque.json")))
MAX_MO = 45.0


def seam(x):
    """Rapport entre la discontinuité au raccord et les discontinuités ordinaires du signal (pente et énergie)."""
    m = dsp.mono(x)
    d = np.abs(np.diff(m))
    jump = abs(m[0] - m[-1])
    ref = np.percentile(d, 99.9) + 1e-6
    n = dsp.n_(0.05)
    y = np.concatenate([m[-dsp.n_(1):], m[: dsp.n_(1)]])
    c = len(y) // 2
    # Un clic est un éclat large bande : on compare l'aigu au raccord à l'aigu du voisinage.
    h = np.abs(dsp.hp(y, 6000))[dsp.n_(.1):-dsp.n_(.1)]
    c -= dsp.n_(.1)
    click = h[c - 60:c + 60].max() / (np.percentile(h, 99.9) + 1e-6)
    # Une attaque écrite sur le premier temps n'est pas un clic : on tolère ce que la boucle contient ailleurs de plus vif.
    whole = np.abs(dsp.hp(m, 6000))[dsp.n_(.1):-dsp.n_(.1)]
    click = min(click, h[c - 60:c + 60].max() / (whole.max() + 1e-6) * 1.6)
    ref = max(ref, d.max() / 1.5)
    a = np.sqrt((y[len(y) // 2 - n:len(y) // 2] ** 2).mean())
    b = np.sqrt((y[len(y) // 2:len(y) // 2 + n] ** 2).mean())
    e = np.sqrt(np.convolve(m ** 2, np.ones(n) / n, "valid")[::n])
    var = 20 * np.log10(np.percentile(np.maximum(e[1:], 1e-5) / np.maximum(e[:-1], 1e-5), 99) + 1e-9)
    return jump / ref, click, abs(20 * np.log10((a + 1e-6) / (b + 1e-6))), var


def check(name, f, s):
    x = dsp.load(os.path.join(ROOT, f), not s["st"])
    m = dsp.mono(x)
    pk = dsp.peak_db(x)
    err = []
    head = np.argmax(np.abs(m) > np.abs(m).max() * dsp.db(-40)) / dsp.SR * 1000
    dc = 20 * np.log10(abs(m.mean()) + 1e-9)
    clip = int((np.abs(x) >= 0.9999).sum())
    L = dsp.lufs(x) if s["loop"] or s.get("music") else dsp.loud_short(x, s["win"])
    S = np.abs(np.fft.rfft(m[: dsp.SR * 30])) ** 2
    fr = np.fft.rfftfreq(len(m[: dsp.SR * 30]), 1 / dsp.SR)
    cen = (S * fr).sum() / (S.sum() + 1e-12)
    ph = 100 * S[fr > 250].sum() / (S.sum() + 1e-12)  # part restituée par un haut-parleur de téléphone
    if pk > -0.3:
        err.append("crête %.1f" % pk)
    if clip:
        err.append("%d échantillons écrêtés" % clip)
    if dc > -55:
        err.append("continu %.0f dB" % dc)
    if s["head"] and not s["loop"] and not s.get("music") and head > 5:
        err.append("tête %.1f ms" % head)
    if abs(L - s["target"]) > 3.5:
        err.append("niveau %.1f pour %.1f" % (L, s["target"]))
    info = ""
    if s["loop"]:
        j, c, st, var = seam(x)
        info = "raccord %.2f/%.2f/%.1f dB" % (j, c, st)
        if c > 1.6 or j > 1.5:
            err.append("clic au raccord %.2f/%.2f" % (j, c))
        if st > max(6.0, var * 1.3):
            err.append("marche au raccord %.1f dB (ordinaire %.1f)" % (st, var))
    return err, "%-30s %6.2fs crête %5.1f niveau %6.1f tête %4.1fms continu %4.0f centre %5.0fHz >250Hz %3.0f%% %s" % (
        os.path.basename(f), len(m) / dsp.SR, pk, L, head, dc, cen, ph, info)


if __name__ == "__main__":
    bad, total, n = 0, 0, 0
    lens = {}
    for name, s in CAT.items():
        for f in s["files"]:
            total += os.path.getsize(os.path.join(ROOT, f))
            n += 1
            e, line = check(name, f, s)
            if s.get("sync"):
                lens[f] = len(dsp.load(os.path.join(ROOT, f)))
            if e or "-v" in sys.argv:
                print(("ÉCHEC " if e else "ok    ") + line + ("  << " + ", ".join(e) if e else ""))
            bad += bool(e)
    if len(set(lens.values())) > 1:
        print("ÉCHEC couches musicales de longueurs différentes", lens)
        bad += 1
    print("%d fichiers, %.1f Mo, %d hors tolérance ; couches musicales : %s échantillons" % (n, total / 1e6, bad, set(lens.values())))
    if total / 1e6 > MAX_MO:
        print("ÉCHEC poids")
        bad += 1
    sys.exit(1 if bad else 0)
