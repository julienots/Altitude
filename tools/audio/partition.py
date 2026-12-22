"""Musique d'Altitude : « Noctis », ré mineur. Une partition de 32 mesures en couches synchrones, un menu, un triomphe, un accent.

partition.py DOSSIER_DES_SOURCES DOSSIER_DE_SORTIE [couche…]
Motif de Noctis : ré – la (quinte qui se redresse), sol, la, puis si bémol – la – fa.
"""
import os
import sys

import numpy as np

import dsp
import orchestre as o
from dsp import db, n_

SRC, OUT = sys.argv[1], sys.argv[2]
ONLY = sys.argv[3:]
VS, VC = os.path.join(SRC, "VSCO-2-CE"), os.path.join(SRC, "VCSL")
BPM, BARS = 100, 32
HALL = dsp.ir_hall(2.8, 6000, 3)
ROOM = dsp.ir_hall(1.5, 7500, 5, 0.008)

_v = {}


def V(name):
    if name not in _v:
        S, B = VS + "/Strings/", VS + "/Brass/"
        d = {
            "vln": lambda: o.Voice(S + "Violin Section/susVib", "*.wav", 1, -0.45, 0, 0.45),
            "vln_sp": lambda: o.Voice(S + "Violin Section/Spic", "*.wav", 1, -0.45, 0, 0.12, 0.15),
            "vln_tr": lambda: o.Voice(S + "Violin Section/Trem", "*.wav", 1, -0.4, 0, 0.5),
            "vla": lambda: o.Voice(S + "Viola Section/susvib", "*.wav", 1, 0.15, 0, 0.45),
            "vla_sp": lambda: o.Voice(S + "Viola Section/spic", "*.wav", 1, 0.15, 0, 0.12, 0.15),
            "vc": lambda: o.Voice(S + "Cello Section/susvib", "*.wav", 1, 0.4, 0, 0.5),
            "vc_sp": lambda: o.Voice(S + "Cello Section/spic", "*.wav", 1, 0.35, 0, 0.14, 0.15),
            "vc_pz": lambda: o.Voice(S + "Cello Section/pizzT", "*.wav", 1, 0.35, 0, 0.3, 0.2),
            "cb": lambda: o.Voice(S + "Solo Contrabass/SusVib", "*.wav", 1, 0.3, 0, 0.5),
            "cb_sp": lambda: o.Voice(S + "Solo Contrabass/Spic", "*.wav", 1, 0.3, 0, 0.2, 0.15),
            "hn": lambda: o.Voice(B + "F Horn/sus", "*.wav", 1, -0.25, 0, 0.35),
            "hn_st": lambda: o.Voice(B + "F Horn/stac", "*.wav", 1, -0.25, 0, 0.2, 0.15),
            "tbn": lambda: o.Voice(B + "Tenor Trombone/sus", "*.wav", 1, 0.3, 0, 0.3),
            "tbn_st": lambda: o.Voice(B + "Tenor Trombone/stac", "*.wav", 1, 0.3, 0, 0.2, 0.15),
            "tpt": lambda: o.Voice(B + "Trumpet/sus", "*.wav", 1, 0.05, 0, 0.3),
            "tba": lambda: o.Voice(B + "Tuba/sus", "*.wav", 1, 0.35, 0, 0.35),
            "harp": lambda: o.Voice(VC + "/Chordophones/Composite Chordophones/Concert Harp", "*.wav", 0, -0.5, 0, 1.6, 0.4),
            "piano": lambda: o.Voice(VC + "/Chordophones/Zithers/Grand Piano, Steinway B/Sus", "*.wav", 0, 0.0, 0, 1.2, 0.4),
        }
        _v[name] = d[name]()
    return _v[name]


# ---------------------------------------------------------------- percussions
_p = {}


def P(key, gain=0.0):
    """Coup de percussion : alterne les prises d'un même frappé."""
    M = VC + "/Membranophones/Struck Membranophones/"
    I = VC + "/Idiophones/Struck Idiophones/"
    table = {
        "gc_ff": [M + "Bass Drum 2/bassdrum_hit_ff.wav", M + "Bass Drum 2/bassdrum_hit_f.wav", M + "Bass Drum 1/BDrumNew_hit_v7_rr1_Sum.wav", M + "Bass Drum 1/BDrumNew_hit_v7_rr2_Sum.wav"],
        "gc_mf": [M + "Bass Drum 2/bassdrum_hit_mf1.wav", M + "Bass Drum 2/bassdrum_hit_mf2.wav", M + "Bass Drum 1/BDrumNew_hit_v5_rr1_Sum.wav"],
        "gc_p": [M + "Bass Drum 2/bassdrum_hit_mp1.wav", M + "Bass Drum 2/bassdrum_hit_mp2.wav"],
        "gc_cresc": [M + "Bass Drum 2/bassdrum_cresc_med.wav"],
        "tom_h": [M + "Tom 1/Mallet/TomH_HitM_v4_rr1_Mid.wav", M + "Tom 1/Mallet/TomH_HitM_v4_rr2_Mid.wav"],
        "tom_h_p": [M + "Tom 1/Mallet/TomH_HitM_v2_rr1_Mid.wav", M + "Tom 1/Mallet/TomH_HitM_v2_rr2_Mid.wav"],
        "crash": [I + "Clash Cymbals 1/cymbal_crash1_ff2.wav", I + "Clash Cymbals 1/cymbal_crash1_ff3.wav"],
        "crash_mf": [I + "Clash Cymbals 1/cymbal_crash1_mf1.wav", I + "Clash Cymbals 1/cymbal_crash1_mf2.wav"],
        "sus_f": [I + "Suspended Cymbal 1/susCymb1_hit_f1.wav"],
        "cresc2": [I + "Suspended Cymbal 1/susCymb1_cresc_2s.wav"],
        "cresc4": [I + "Suspended Cymbal 1/susCymb1_cresc_4s.wav"],
        "bow": [I + "Suspended Cymbal 1/susCymb1_bow_7.wav", I + "Suspended Cymbal 1/susCymb1_bow_13.wav"],
        "gong": [I + "Gong 1/gong_f.wav"],
        "gong_mf": [I + "Gong 1/gong_mf.wav"],
        "anvil": [I + "Anvil/Anvil_Hit1_v3_rr1_Mid.wav", I + "Anvil/Anvil_Hit2_v3_rr1_Mid.wav", I + "Anvil/Anvil_Hit3_v3_rr1_Mid.wav"],
    }
    if key not in _p:
        out = []
        for f in table[key]:
            x = dsp.trim_head(dsp.load(f), -30, 0.002) if "cresc" not in key and key != "bow" else dsp.load(f)
            out.append([0, [x * db(-14 - dsp.loud_short(x))]])
        _p[key] = [0, [q[1][0] for q in out]]
    s = _p[key]
    s[0] += 1
    return s[1][s[0] % len(s[1])] * db(gain)


def tom_low():
    x = P("tom_h")
    return dsp.resample(x, 0.62) * db(2)


def timp(note, vel=0.8, roll=0.0):
    """Timbale accordée sur la note demandée."""
    if "timp" not in _v:
        import glob
        z = {}
        for k in "ABCDE":
            fs = sorted(glob.glob(VC + "/Membranophones/Struck Membranophones/Timpani 2/Hit/Timpani1%s_hit_v5_*" % k))
            if fs:
                xs = [dsp.trim_head(dsp.load(f), -30, 0.002) for f in fs]
                z[k] = [x * db(-16 - dsp.loud_short(x)) for x in xs]
        _v["timp"] = {f0_timp(v[0]): v for v in z.values()}
        _v["timp_k"] = 0
    f = o.hz(note)
    z = _v["timp"]
    r = min(z, key=lambda q: abs(np.log2(q / f)))
    _v["timp_k"] += 1
    x = dsp.resample(z[r][_v["timp_k"] % len(z[r])], f / r)
    return dsp.fade(x[: n_(2.6)], 0, 0.6) * db((vel - 0.8) * 26)


def f0_timp(x):
    s = x[n_(0.08): n_(0.9)]
    S = np.abs(np.fft.rfft(s * np.hanning(len(s)), 1 << 18))
    fr = np.fft.rfftfreq(1 << 18, 1 / dsp.SR)
    k = (fr > 55) & (fr < 260)
    return float(fr[k][np.argmax(S[k])])


def kick():
    x = dsp.thump(135, 44, 0.5, 0.16, 0.022) + dsp.bp(dsp.noise(0.5), 1500, 5000) * dsp.expdec(0.5, 0.006) * 0.25
    return dsp.drive(x, 1.6) * 0.5


def tick(open_=False):
    s = 0.12 if open_ else 0.05
    return dsp.hp(dsp.noise(s), 7000) * dsp.expdec(s, s * 0.25) * 0.1


# ---------------------------------------------------------------- harmonie
#            vln1  vln2  alto  vcl   basse
CH = {
    "Dm": ("A4", "F4", "D4", "A3", "D2"), "Bb": ("Bb4", "F4", "D4", "Bb3", "Bb1"), "F": ("A4", "F4", "C4", "A3", "F2"),
    "C": ("G4", "E4", "C4", "G3", "C2"), "Gm": ("Bb4", "G4", "D4", "Bb3", "G2"), "A": ("A4", "E4", "C#4", "A3", "A1"),
    "Eb": ("Bb4", "G4", "Eb4", "Bb3", "Eb2"), "F/A": ("A4", "F4", "C4", "A3", "A1"), "Dm/F": ("A4", "F4", "D4", "A3", "F2"),
}
PROG = ("Dm Bb F C Dm Bb Gm A " "Bb C Dm Dm/F Bb F/A Gm A " "Dm Bb F C Dm Bb Gm A " "Dm Eb Dm Eb Bb C Gm A").split()
# (note, départ en temps, durée) sur huit mesures
THEME = [("D4", 0, 1), ("A4", 1, 2), ("G4", 3, .5), ("A4", 3.5, .5), ("Bb4", 4, 1.5), ("A4", 5.5, .5), ("F4", 6, 2),
         ("F4", 8, 1), ("C5", 9, 2), ("Bb4", 11, .5), ("A4", 11.5, .5), ("G4", 12, 3), ("E4", 15, 1),
         ("D4", 16, 1), ("A4", 17, 2), ("G4", 19, .5), ("A4", 19.5, .5), ("D5", 20, 1.5), ("C5", 21.5, .5), ("Bb4", 22, 1), ("D5", 23, 1),
         ("Bb4", 24, 1), ("A4", 25, .5), ("G4", 25.5, .5), ("D5", 26, 2), ("C#5", 28, 2), ("A4", 30, 2)]


def m(n):
    return o.midi(n)


def score():
    return o.Score(BARS, BPM)


def finish(x, target, ceil=-3.0, loop=True):
    """Mastering de couche : grave tenu en mono, niveau intégré fixé, crête limitée. Une boucle est traitée avec son propre
    contexte (la fin avant le début) : sans cela les filtres redémarrent à zéro et le raccord claque."""
    if loop:
        c = dsp.n_(4)
        y = finish(np.concatenate([x[-c:], x, x[:c]]), target, ceil, False)[c:-c]
        return y * db(target - dsp.lufs(y)) if dsp.peak_db(y) + target - dsp.lufs(y) < ceil + .5 else y
    x = dsp.hp(x, 28)
    mid, side = x.mean(axis=1), (x[:, 0] - x[:, 1]) / 2
    side = dsp.hp(side, 140)
    x = np.column_stack([mid + side, mid - side])
    x = x * db(target - dsp.lufs(x))
    return dsp.limit(x, ceil, 0.003, 0.12)


# ---------------------------------------------------------------- couches
def nappe():
    s = score()
    for b, c in enumerate(PROG):
        v = CH[c]
        t = b * 4
        swell = 0.35 + 0.18 * np.sin(b / 8 * np.pi) ** 2
        s.note(V("cb"), m(v[4]) + 12 if m(v[4]) < m("E1") + 12 else m(v[4]), t, 4.1, swell + 0.05, -4, attack=0.3)
        s.note(V("vc"), v[3], t, 4.15, swell, 0, attack=0.45)
        s.note(V("vc"), m(v[4]) + 12, t, 4.15, swell, -2, attack=0.45)
        s.note(V("vla"), v[2], t, 4.15, swell, 0, attack=0.5)
        s.note(V("vln"), v[1], t, 4.15, swell - 0.05, -3, attack=0.6, soft=0.35)
        if b >= 16 and b < 24:
            s.note(V("vln"), v[0], t, 4.15, swell, -4, attack=0.6, soft=0.2)
        s.add(o.pad_synth([m(v[3]), m(v[2]), m(v[1])], 2.4, 700), t, 0, -7, 0)
        s.add(o.sub(m(v[4]) if m(v[4]) > 32 else m(v[4]) + 12, 2.4, 0.25), t, 0, -9, 0)
    return finish(s.audio(HALL, -7), -22)


def theme_doux():
    s = score()
    for b, c in enumerate(PROG):
        v = CH[c]
        t = b * 4
        root = m(v[4]) + 12
        arp = [root, m(v[3]), m(v[2]), m(v[1]), m(v[0]), m(v[1]), m(v[2]), m(v[3])]
        if b < 8 or b >= 24:
            for i in (0, 2, 4, 6):
                s.note(V("harp"), arp[i], t + i / 2, 1.8, 0.42 + 0.08 * (i == 0), -7)
        else:
            for i, k in enumerate(arp):
                s.note(V("harp"), k + (12 if i in (3, 4, 5) else 0), t + i / 2, 1.6, 0.42 + 0.1 * (i in (0, 3)), -6)
        if b % 2 == 0:
            s.note(V("piano"), root, t, 6.5, 0.35, -9)
    for n, at, d in THEME:
        s.note(V("piano"), m(n) + 12, at, d + 0.6, 0.5, -1)
        s.note(V("piano"), m(n) + 12, 64 + at, d + 0.6, 0.62, -1)
        s.note(V("piano"), m(n), 64 + at, d + 0.6, 0.5, -4)
    # réponse sur les mesures 9 à 16, écho du motif sur 25 à 32
    for n, at, d in [("F5", 0, 3), ("D5", 3, 1), ("E5", 4, 3), ("C5", 7, 1), ("D5", 8, 4), ("A4", 12, 2), ("C5", 14, 2), ("F5", 16, 3), ("E5", 19, 1), ("C5", 20, 4), ("Bb4", 24, 2), ("D5", 26, 2), ("C#5", 28, 4)]:
        s.note(V("piano"), n, 32 + at, d + 0.5, 0.45, -3)
        s.note(V("vln"), n, 32 + at, d + 0.15, 0.3, -9, attack=0.3, soft=0.3)
    for k in range(4):
        for n, at, d in THEME[:4]:
            s.note(V("piano"), m(n) + (12 if k % 2 == 0 else 0), 96 + k * 8 + at, d + 1.2, 0.42, -4)
    return finish(s.audio(HALL, -8), -21)


def pulse():
    s = score()
    acc = [1, .35, .5, .35, .7, .35, .85, .4, .6, .35, .85, .4, .7, .4, .55, .5]
    for b, c in enumerate(PROG):
        v = CH[c]
        r = m(v[4])
        r = r + 12 if r < 36 else r
        open_ = 700 + 1900 * (0.5 - 0.5 * np.cos(b / 16 * 2 * np.pi)) + (900 if b >= 24 else 0)
        for i in range(16):
            n = r + (12 if i in (3, 6, 11, 14) else 0) + (7 if i == 13 else 0)
            s.add(o.pluck_synth(n, 0.17, open_ * (0.6 + acc[i]), 160, 0.07) * acc[i], b * 4 + i / 4, 0.25 * (-1) ** i, 0, 0.001)
        s.add(o.sub(r - 12 if r - 12 > 28 else r, 2.3) * np.tile(dsp.env([(0, .25), (.12, 1), (.6, .9)], .6), 4)[: n_(2.3)], b * 4, 0, -3, 0)
        for i in range(8):
            s.add(tick(i % 4 == 3), b * 4 + i / 2 + 0.5 * 0.5, 0.35, -4 if i % 2 else -9, 0.002)
        s.add(kick(), b * 4, 0, -5, 0)
        s.add(kick(), b * 4 + 2.5, 0, -9, 0)
    return finish(s.audio(ROOM, -20), -21)


def ostinato():
    s = score()
    rhythm = [(0, 1), (.5, .55), (.75, .5), (1, .6), (1.5, .95), (2, .55), (2.25, .5), (2.5, .6), (3, .95), (3.5, .6), (3.75, .55)]
    for b, c in enumerate(PROG):
        v = CH[c]
        t = b * 4
        root = m(v[4]) + 12
        for i, (at, a) in enumerate(rhythm):
            up = i in (4, 8)
            s.note(V("vc_sp"), root + (7 if up else 0), t + at, .22, a, 0)
            if m(v[4]) + 12 <= m("G3") and a > .55:
                s.note(V("cb_sp"), root, t + at, .3, a, -3)
            s.note(V("vla_sp"), m(v[2]) if not up else m(v[1]), t + at, .22, a, -1)
            if 8 <= b:
                s.note(V("vln_sp"), (m(v[1]) if i % 3 else m(v[0])) + (12 if b >= 16 else 0), t + at, .2, a * .95, -2)
        if b >= 16:  # doubles croches de violon en mouvement
            fig = [m(v[0]), m(v[1]), m(v[2]), m(v[1])]
            for i in range(16):
                s.note(V("vln_sp"), fig[i % 4] + 12, t + i / 4, .15, .5 + .3 * (i % 4 == 0), -6, pan=-0.7)
    return finish(s.audio(HALL, -11), -20)


def percussions():
    s = score()
    for b, c in enumerate(PROG):
        t = b * 4
        r = m(CH[c][4])
        r = r + 12 if r < m("D2") else r
        for at, g in ((0, 0), (1.5, -3), (3, -1.5)):
            s.add(P("gc_ff"), t + at, 0, g + 1, .004)
            s.add(kick(), t + at, 0, g - 3, 0)
            s.add(tom_low(), t + at, 0.3, g - 3, .006)
        for i in range(16):
            if i / 4 not in (0, 1.5, 3):
                s.add(P("tom_h_p") if i % 2 else P("tom_h"), t + i / 4, -0.45 if i % 4 < 2 else 0.5, -12 + 3 * (i % 4 == 0) + dsp.RNG.normal(0, 1), .005)
        s.add(timp(r, .8), t, -0.15, 0, .004)
        s.add(timp(r, .65), t + 1.5, -0.15, 0, .004)
        if b % 4 == 3:
            for i in range(8):
                s.add(P("tom_h") if i % 2 else tom_low(), t + 2 + i / 4, -0.5 + i / 8, -7 + i * .8, .004)
            for i in range(12):
                s.add(timp(m("A2") if c == "A" else r, .45 + i * .035), t + 2.5 + i / 8, -0.15, 0, .003)
        if b % 8 == 0:
            s.add(P("crash"), t, 0.1, -2, .003)
        elif b % 4 == 0:
            s.add(P("crash_mf"), t, 0.1, -5, .003)
        if b % 8 == 7:
            s.add(P("cresc2"), t + 4 - 2.05 / s.beat, 0.2, -5, 0)
        if b >= 16:
            for at in (1, 3):
                s.add(P("anvil"), t + at, .45, -17, .004)
    return finish(s.audio(HALL, -12), -20)


def cuivres():
    s = score()
    for b, c in enumerate(PROG):
        v = CH[c]
        t = b * 4
        low = m(v[4]) + 12
        if b < 8 or 16 <= b < 24:
            s.note(V("tbn"), low, t, 3.9, .7, -6)
            s.note(V("tbn"), m(v[3]), t, 3.9, .65, -7)
            s.note(V("tba"), low - 12 if low - 12 >= m("F1") else low, t, 3.9, .7, -6)
        elif b < 16:
            for n in (v[3], v[2]):
                s.note(V("hn"), n, t, 3.9, .6 + .1 * (b % 4), -4, attack=.25)
            s.note(V("tbn"), low, t, 3.9, .6 + .1 * (b % 4), -5, attack=.2)
            s.note(V("tba"), low - 12 if low - 12 >= m("F1") else low, t, 3.9, .7, -6)
            if b % 4 == 3:
                s.note(V("tpt"), v[1], t + 2, 1.9, .7, -7, attack=.3)
        else:
            for at, d in ((0, .5), (1.5, .4), (3, .7)):
                for n in (v[3], v[2]):
                    s.note(V("hn_st"), n, t + at, d, .9, -2)
                s.note(V("tbn_st"), low, t + at, d, .95, -1)
                s.note(V("tbn_st"), m(v[3]), t + at, d, .9, -3)
                s.note(V("tba"), low - 12 if low - 12 >= m("F1") else low, t + at, d, .8, -5)
    for n, at, d in THEME:
        for k in (0, 1):
            s.note(V("hn"), n, at, d * 1.02, .85, -1, pan=-0.4 + k * .3)
            s.note(V("hn"), n, 64 + at, d * 1.02, .95, -1, pan=-0.4 + k * .3)
        s.note(V("tpt"), n, 64 + at, d * 1.02, .8, -4)
        s.note(V("tbn"), m(n) - 12, 64 + at, d * 1.02, .8, -7)
    for n, at, d in [("D4", 0, 3), ("F4", 3, 1), ("E4", 4, 3), ("G4", 7, 1), ("F4", 8, 2), ("A4", 10, 6), ("D5", 16, 3), ("Bb4", 19, 1), ("C5", 20, 4), ("Bb4", 24, 2), ("G4", 26, 2), ("A4", 28, 4)]:
        s.note(V("hn"), n, 32 + at, d * 1.02, .85, 0, pan=-.3)
    return finish(s.audio(HALL, -8), -20)


def braam(notes, sec):
    """Mur de cuivres graves saturé, doublé d'une scie filtrée qui s'ouvre puis se referme."""
    parts = []
    for n in notes:
        for v, g in (("tbn", 0), ("hn", -3), ("tba", 0)):
            q = n
            while q < min(V(v).zones) - 3:
                q += 12
            parts.append((V(v).play(q, sec, .98), 0, g))
    x = dsp.drive(dsp.mix(*parts) * 1.1, 2.2) * .5
    t = dsp.t_(sec + .4)
    y = sum(o.saw(o.hz(n), sec + .4, (-9, 0, 8)) for n in notes)
    y = dsp.sweep_filter(y, 180 + 1500 * np.exp(-((t - .28) / .5) ** 2), 1.1)
    y = dsp.drive(y * .5, 2) * dsp.env([(0, 0), (.05, 1), (sec * .5, .7), (sec + .4, 0)])
    z = dsp.widen(dsp.mix((x, 0, 0), (y, 0, -7)), 13, .3)
    return z * .5


def boss():
    s = score()
    for b, c in enumerate(PROG):
        v = CH[c]
        t = b * 4
        r = m(v[4])
        r = r if r >= m("C2") else r + 12
        if b % 2 == 0:
            s.add(braam([r - 12, r - 5, r], 3.2), t, 0, 0, 0)
            s.add(P("gong") if b % 8 == 0 else P("gong_mf"), t, .3, -10, 0)
        else:
            s.add(braam([r - 12, r], 1.0), t + 2.5, 0, -3, 0)
        # demi-ton insistant des cordes
        for i in range(16):
            n = m(v[2]) + (1 if i in (6, 7, 14, 15) else 0)
            s.note(V("vla_sp"), n, t + i / 4, .15, .6 + .35 * (i % 4 == 0), -5)
            s.note(V("vln_sp"), n + 12, t + i / 4, .15, .55 + .35 * (i % 4 == 0), -6)
        s.note(V("cb"), r if r <= m("B3") else r - 12, t, 4.1, .9, -4)
        for at in (1, 3):
            s.add(P("anvil"), t + at, .4 * (-1) ** int(at / 2), -9, .003)
        if b % 4 == 2:
            s.note(V("vln_tr"), m(v[0]) + 12, t, 4, .75, -8)
            s.note(V("vln_tr"), m(v[0]) + 13, t + 4, 4, .85, -8)
    # motif de l'adversaire : le thème de Noctis tordu (ré – la bémol – sol – mi bémol)
    for k in (0, 32, 64, 96):
        for n, at, d in [("D3", 4, 1), ("Ab3", 5, 2.5), ("G3", 7.5, .5), ("Eb3", 8, 3), ("D3", 11, 1), ("F3", 20, 1), ("Ab3", 21, 2.5), ("G3", 23.5, .5), ("Bb3", 24, 2), ("A3", 26, 1), ("C#4", 28, 4)]:
            s.note(V("tbn"), n, k + at, d, .95, 0)
            s.note(V("hn"), n, k + at, d, .95, -1)
            s.note(V("tpt"), m(n) + 12, k + at, d, .7, -9) if k >= 64 else None
    return finish(s.audio(HALL, -9), -19)


def tension():
    s = score()
    for b, c in enumerate(PROG):
        v = CH[c]
        t = b * 4
        for at, g in ((0, 0), (.38, -5), (2, -1), (2.38, -6)):
            s.add(P("gc_p"), t + at, 0, g, .003)
        if b % 2 == 0:
            s.note(V("vln_tr"), m(v[0]) + 12, t, 8.1, .3 + .2 * (b % 8 == 6), -7, attack=1.2)
            s.note(V("vc"), m(v[3]) - 12, t, 8, .35, -5, attack=1.5, soft=.3)
        if b % 4 == 0:
            s.note(V("piano"), "D2", t, 9, .45, -3)
            s.note(V("piano"), "D1", t, 9, .4, -4)
            s.add(P("bow"), t + 4, -.4, -13, 0)
        if b % 4 == 2:
            s.note(V("piano"), "Eb5", t + 1, 3, .3, -8)
            s.note(V("piano"), "D5", t + 2, 5, .3, -7)
        if b % 4 == 3:
            x = P("cresc4")
            s.add(x, t + 4 - len(x) / dsp.SR / s.beat * .62, .3, -15, 0)
        for i in range(8):
            if i not in (0, 4):
                s.note(V("vc_pz"), m(v[4]) + 12 if i % 3 else m(v[3]), t + i / 2, .3, .45, -9)
    return finish(s.audio(HALL, -8), -22)


def menu():
    s = o.Score(24, 75)
    prog = "Dm Bb F C Dm Bb Gm A Dm Bb F C Dm Bb Gm A Bb C Dm Dm/F Bb C Gm A".split()
    for b, c in enumerate(prog):
        v = CH[c]
        t = b * 4
        g = (.3 if b < 8 else .62 if b < 16 else .45)
        s.note(V("cb"), m(v[4]) if m(v[4]) >= 28 else m(v[4]) + 12, t, 4.1, g + .1, -4, attack=.3)
        for vo, k, q in (("vc", 3, 0), ("vla", 2, -1), ("vln", 1, -3), ("vln", 0, -4)):
            s.note(V(vo), v[k], t, 4.15, g, q, attack=.5, soft=.25 if b < 8 else 0)
        root = m(v[4]) + 12
        arp = [root, m(v[3]), m(v[2]), m(v[1]), m(v[0]), m(v[1]), m(v[2]), m(v[3])]
        for i, k in enumerate(arp):
            s.note(V("harp"), k, t + i / 2, 1.5, .4 + .12 * (i == 0), -8 if b < 16 else -5)
        s.add(o.pad_synth([m(v[3]), m(v[1])], 3.2, 600), t, 0, -9, 0)
        if 8 <= b < 16:
            s.note(V("tba"), root - 12 if root - 12 >= m("F1") else root, t, 3.9, .5, -8, attack=.3)
            s.note(V("tbn"), m(v[3]), t, 3.9, .45, -9, attack=.3)
            s.add(timp(m(v[4]) if m(v[4]) >= m("D2") else m(v[4]) + 12, .6), t, -.15, -2)
            s.add(P("gc_mf"), t, 0, -7)
            s.add(P("gc_p"), t + 2.5, 0, -6)
        if b in (7, 15):
            x = P("cresc4")
            s.add(x, t + 4 - len(x) / dsp.SR / s.beat * .62, .2, -11 if b == 7 else -16, 0)
        if b == 8:
            s.add(P("crash_mf"), t, .1, -7)
    for n, at, d in THEME:
        s.note(V("piano"), m(n) + 12, at, d + .7, .5, 1)
        s.note(V("hn"), n, 32 + at, d * 1.03, .72, 1, pan=-.35)
        s.note(V("hn"), n, 32 + at, d * 1.03, .66, -1, pan=-.05)
        s.note(V("vln"), m(n) + 12, 32 + at, d * 1.06, .6, -1)
    for n, at, d in [("F5", 0, 3), ("D5", 3, 1), ("E5", 4, 3), ("C5", 7, 1), ("D5", 8, 4), ("A4", 12, 2), ("C5", 14, 2), ("F5", 16, 3), ("E5", 19, 1), ("G5", 20, 3), ("E5", 23, 1), ("D5", 24, 2), ("Bb4", 26, 2), ("C#5", 28, 4)]:
        s.note(V("piano"), n, 64 + at, d + .7, .5, 1)
        s.note(V("vc"), m(n) - 12, 64 + at, d + .1, .55, -1, attack=.12)
    return finish(s.audio(HALL, -6.5), -19)


def triomphe():
    s = o.Score(9, 100, False, tail=5.0)
    ch = {"D": ("A4", "F#4", "D4", "A3", "D2"), "Bb": CH["Bb"], "C": CH["C"], "G": ("B4", "G4", "D4", "B3", "G2"), "A": CH["A"]}
    prog = ["D", "G", "Bb", "C", "D", "D"]
    for b, c in enumerate(prog):
        v = ch[c]
        t = b * 4
        d = 3.95 if b < 4 else 4.1
        if b == 5:
            continue
        L = 11 if b == 4 else d
        for vo, k, q in (("vc", 3, 0), ("vla", 2, 0), ("vln", 1, -1), ("vln", 0, 0)):
            s.note(V(vo), v[k], t, L, .8, q)
        s.note(V("cb"), m(v[4]) if m(v[4]) >= 28 else m(v[4]) + 12, t, L, .85, -2)
        for vo, n in (("tbn", m(v[4]) + 12), ("tbn", m(v[3])), ("hn", m(v[2])), ("hn", m(v[1]))):
            s.note(V(vo), n, t, min(L, 7), .85, -2)
        s.note(V("tba"), m(v[4]) if m(v[4]) >= m("F1") else m(v[4]) + 12, t, min(L, 7), .8, -3)
        for at, g in ((0, 0), (1.5, -4), (3, -2)) if b < 4 else ((0, 1),):
            s.add(P("gc_ff"), t + at, 0, g - 1)
            s.add(timp(m(v[4]) if m(v[4]) >= m("D2") else m(v[4]) + 12, .85), t + at, -.15, g)
        s.add(P("crash") if b in (0, 4) else P("crash_mf"), t, .1, -4 if b in (0, 4) else -9)
        for i in range(16 if b < 4 else 0):
            s.note(V("vln_sp"), m(v[i % 3]) + 12, t + i / 4, .15, .65, -6)
    mel = [("D4", 0, 1), ("A4", 1, 2), ("G4", 3, .5), ("A4", 3.5, .5), ("B4", 4, 1.5), ("A4", 5.5, .5), ("D5", 6, 2), ("D5", 8, 1.5), ("C5", 9.5, .5), ("Bb4", 10, 1), ("D5", 11, 1), ("E5", 12, 2), ("C5", 14, 1), ("E5", 15, 1), ("F#5", 16, 7)]
    for n, at, d in mel:
        s.note(V("tpt"), n, at, d * 1.02, .85, 0)
        s.note(V("hn"), m(n) if m(n) < 74 else m(n) - 12, at, d * 1.02, .9, 0)
        s.note(V("vln"), m(n) + 12 if m(n) < 74 else m(n), at, d * 1.03, .8, -2)
    x = P("cresc2")
    s.add(x, 16 - 2.05 / s.beat, .2, -4, 0)
    for i in range(20):
        s.add(timp(m("D2") + 12, .5 + i * .015), 20 + i / 8, -.15, -3)
    s.add(timp(m("D2") + 12, .95), 22.6, -.15, 0)
    s.add(P("gc_ff"), 22.6, 0, 0)
    x = finish(s.audio(HALL, -8), -17, -1.5, False)
    return dsp.fade(dsp.trim_tail(x, -60), .001, .8)


def accent():
    """Bascule de combat : coup d'orchestre bref, posé sur le temps."""
    s = o.Score(1, 100, False, tail=2.5)
    for n in ("D2", "A2", "D3"):
        s.add(V("tbn_st").play(m(n), .5, .98), 0, .2, 0, 0)
    s.add(V("hn_st").play(m("D4"), .5, .98), 0, -.3, 0, 0)
    s.add(P("gc_ff"), 0, 0, 3, 0)
    s.add(tom_low(), 0, .2, 0, 0)
    s.add(kick(), 0, 0, 2, 0)
    s.add(timp(m("D2") + 12, .9), 0, -.1, 0, 0)
    s.add(P("crash_mf"), 0, .1, -5, 0)
    x = finish(s.audio(HALL, -8), -17, -1.5, False)
    return dsp.fade(dsp.trim_tail(dsp.trim_head(x), -55), .0005, .5)


TRACKS = {"nappe": (nappe, 3), "theme": (theme_doux, 3), "pulse": (pulse, 3), "ostinato": (ostinato, 3), "percussions": (percussions, 3),
          "cuivres": (cuivres, 3), "boss": (boss, 3.5), "tension": (tension, 3), "menu": (menu, 4), "triomphe": (triomphe, 4.5), "accent": (accent, 4)}

if __name__ == "__main__":
    for name, (fn, q) in TRACKS.items():
        if ONLY and name not in ONLY:
            continue
        dsp.seed("musique_" + name)
        _p.clear()
        x = fn()
        p = os.path.join(OUT, "noctis_%s.ogg" % name)
        dsp.save_ogg(p, x, q)
        print("%-12s %6.2f s  crête %5.1f  LUFS %5.1f  %4d Kio" % (name, len(x) / dsp.SR, dsp.peak_db(x), dsp.lufs(x), os.path.getsize(p) // 1024), flush=True)
