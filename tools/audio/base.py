"""Registre des sons et accès aux sources. Chaque recette note d'elle-même les enregistrements qu'elle emploie (crédits)."""
import fnmatch
import glob
import os

import numpy as np

import dsp
from dsp import db, n_

SRC = os.environ.get("ALTITUDE_SOURCES", "/tmp/claude-0/s/270480241889/scratchpad/son/src")
SOUNDS = {}      # id -> dict
USED = {}        # id -> {chemin source}
_cur = [None]
_index = {}
_cache = {}


def son(name, n=1, kind="wav", target=-18.0, gain=0.0, pitch=0.04, vol=1.2, reach="moyen", prio=50, voices=4, gap=0.03, bus="Effets", loop=False, st=False, head=True, win=0.4, ceil=-1.0, q=4.0):
    """Déclare un son. target : niveau de fabrication ; gain : place dans le mixage (dB) ; reach : portée ; gap : écart minimal entre deux lectures."""
    def deco(fn):
        SOUNDS[name] = dict(fn=fn, n=n, kind=kind, target=target, gain=gain, pitch=pitch, vol=vol, reach=reach, prio=prio, voices=voices, gap=gap,
                            bus=bus, loop=loop, st=st, head=head, win=win, ceil=ceil, q=q)
        return fn
    return deco


def _files(pack):
    """pack : « 12/37-hits » = dépôt opengameart-sound-effect-12, dossier commençant par 37-hits ; « k/impact » = Kenney."""
    if pack not in _index:
        num, name = pack.split("/", 1)
        if name.startswith("sci-fi"):
            root = SRC + "/opengameart-kenney-sound-effect/sci-fi*"
        elif num == "k":
            root = SRC + "/soundcn/assets/kenney_" + name + "*"
        elif num == "vcsl":
            root = SRC + "/VCSL/*/*/" + glob.escape(name)
        elif num == "vsco":
            root = SRC + "/VSCO-2-CE/" + name
        else:
            root = SRC + "/opengameart-sound-effect" + ("-" + num if num != "1" else "") + "/" + name + "*"
        out = []
        for r in glob.glob(root):
            for d, _, fs in os.walk(r):
                out += [os.path.join(d, f) for f in fs if f.lower().endswith((".wav", ".ogg", ".mp3", ".flac"))]
        assert out, "source introuvable : " + pack
        _index[pack] = sorted(out)
    return _index[pack]


def S(pack, pat="*", i=0, start=0.0, dur=None, mono=True, raw=False):
    """Charge la i-ième prise (cyclique) correspondant au motif ; crête ramenée à 0 dB sauf raw."""
    fs = [f for f in _files(pack) if fnmatch.fnmatch(os.path.basename(f), pat)]
    assert fs, (pack, pat)
    f = fs[i % len(fs)]
    USED.setdefault(_cur[0], set()).add(os.path.relpath(f, SRC))
    k = (f, start, dur, mono)
    if k not in _cache:
        if len(_cache) > 60:
            _cache.clear()
        x = dsp.load(f, mono, start, dur)
        if dur:
            x = dsp.pad(x, n_(dur))
        _cache[k] = dsp.hp(x, 20, 1) if len(x) > 64 else x
    x = _cache[k]
    return x.copy() if raw else x / (np.abs(x).max() + 1e-9)


def one(pack, pat="*", i=0, dur=0.6, pitch=1.0, thr=-30.0, rel=0.08, **k):
    """Une attaque nette tirée d'une prise : tête coupée, fin fondue."""
    x = dsp.trim_head(S(pack, pat, i, **k), thr)
    x = dsp.resample(x, pitch) if pitch != 1.0 else x
    return dsp.fade(x[: n_(dur)], 0.0004, min(rel, dur / 2))


def take(pack, pat, k, dur, i=0, pitch=1.0, thr=0.12, gap=0.09, pre=0.002, rel=0.06, **kw):
    """Le k-ième coup d'un enregistrement qui en contient plusieurs."""
    x = S(pack, pat, i, **kw)
    o = dsp.onsets(x, thr, gap)
    a = o[k % len(o)]
    y = dsp.cut(x, a, dur * pitch, pre, rel)
    y = dsp.resample(y, pitch) if pitch != 1.0 else y
    return y / (np.abs(y).max() + 1e-9)


def R(i, *vals):
    return vals[i % len(vals)]


def U(a, b):
    return dsp.RNG.uniform(a, b)


def Q(f, sec):
    """Fréquence arrondie pour tenir un nombre entier de périodes dans la boucle."""
    return max(1, round(f * sec)) / sec


def build(name, i):
    s = SOUNDS[name]
    _cur[0] = name
    dsp.seed("%s_%d" % (name, i))
    x = np.asarray(s["fn"](i), float)
    if not s["st"]:
        x = dsp.mono(x)
    if s["loop"]:
        n = len(x)
        x = dsp.hp(np.concatenate([x, x, x]), 28)[n:2 * n]
        x = x * db(s["target"] - dsp.lufs(np.concatenate([x, x])))
        # Limiteur appliqué sur trois tours, on garde celui du milieu : le raccord reste exact.
        return dsp.limit(np.concatenate([x, x, x]), s["ceil"], 0.002, 0.08)[n:2 * n]
    x = dsp.hp(x, 25, 1)
    if s["head"]:
        x = dsp.trim_head(x, -36.0, 0.0006)
    x = dsp.trim_tail(x, -58)
    x = dsp.fade(x, 0.0003 if s["head"] else 0.004, min(0.05, len(x) / dsp.SR * 0.3))
    x = dsp.normalize(x, s["target"], s["ceil"], s["win"])
    return dsp.fade(x, 0.0003, 0.012)


def rubble(sec, rate=22, pitch=(.6, 1.3), dens=None, pack=("10/75-cc0", "bfh1_rock_*"), gain=(-16, 0), big=0):
    """Éboulis : une pluie de vrais chocs de pierre, serrée puis clairsemée, du gros au petit."""
    dens = dens if dens is not None else dsp.env([(0, .4), (.12, 1), (sec * .35, .6), (sec, .03)])
    out = np.zeros(n_(sec) + n_(1.6))
    for _ in range(int(sec * rate)):
        at = U(0, sec)
        if dsp.RNG.random() > dens[min(int(at * dsp.SR), len(dens) - 1)]:
            continue
        x = one(*pack, dsp.RNG.integers(0, 40), .8, U(*pitch) * (1 + .5 * at / sec))
        if at > sec * .4:
            x = dsp.hp(x, 300)
        a = n_(at)
        out[a:a + len(x)] += x * db(U(*gain) - 8 * at / sec)
    return out
