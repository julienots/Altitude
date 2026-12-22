"""Boucles : ambiances stéréo, moteurs, sirènes, vent de vol. Raccords exacts, sans creux ni bosse."""
import numpy as np

import dsp
from base import Q, R, S, U, one, rubble, son
from dsp import bp, db, drive, env, grains, hp, loopify, lp, mix, n_, noise, peq, pink, slow, slow_loop, sweep_filter, t_
from effets_corps import BIG
from effets_monde import horn

AMB = dict(kind="ogg", bus="Ambiance", loop=True, st=True, pitch=0, vol=0, prio=90, voices=1, ceil=-3.0)


def st(fn, *a, **k):
    """Deux canaux indépendants du même bruit : largeur naturelle."""
    return np.column_stack([fn(*a, **k), fn(*a, **k)])


def tile(x, n, cross=1.0):
    """Prolonge un enregistrement trop court par recouvrement, sans couture."""
    if len(x) >= n:
        return x[:n]
    y = loopify(x, cross)
    k = int(np.ceil(n / len(y)))
    return np.concatenate([y] * k)[:n]


def far(x, wet=-6):
    w = np.column_stack([dsp.signal.fftconvolve(dsp.mono(x), BIG[:, c])[: len(x)] for c in range(2)])
    return dsp.stereo(x) + w * db(wet)


def pan(x, p):
    a = (p + 1) * np.pi / 4
    return np.column_stack([x * np.cos(a), x * np.sin(a)]) * 1.41


def spread(events, d, tail=0.0):
    """Pose des événements (signal mono, instant, panoramique, dB) dans une boucle de durée d ; ce qui dépasse revient au début."""
    n = n_(d)
    out = np.zeros((n, 2))
    for x, at, p, g in events:
        y = pan(x, p) * db(g)
        idx = (n_(at) + np.arange(len(y))) % n
        np.add.at(out, idx, y)
    return out


def level(x, rms_db):
    return x * db(rms_db - 20 * np.log10(x.std() + 1e-12))


@son("ville_jour_boucle", 1, target=-24, gain=1, q=3, **AMB)
def _(i):
    d = 42.0
    a = S("11/high-traffic", "*", 0, 1, d + 3, mono=False)
    b = S("8/amb-outside", "*.wav", 0, 0, None, mono=False)
    b = tile(b[n_(4):n_(28)], n_(d + 3), 2)
    # Les passages trop proches sont écrêtés en douceur : le lit doit rester un lit.
    a = dsp.compress(level(a, -20), -26, 4, .05, .5)
    x = loopify(mix((level(hp(a, 45), -20), 0, 0), (level(lp(b, 4500, 1), -20), 0, -5), dur=d + 3), 3)
    ev = [(lp(horn(R(k, 415, 370, 440), R(k, 520, 466, 554), R(k, .3, .5, .18)), 1500, 2), U(2, d - 3), U(-.9, .9), U(-41, -35)) for k in range(5)]
    ev = [(dsp.reverb_mono(e[0], BIG, 0),) + e[1:] for e in ev]
    return mix((x, 0, 0), (spread(ev, d), 0, 6), dur=d)


@son("ville_nuit_boucle", 1, target=-28, gain=0, q=3, **AMB)
def _(i):
    d = 40.0
    a = S("11/high-traffic", "*", 0, 14, d + 3, mono=False)
    a = lp(dsp.compress(level(a, -20), -28, 5, .05, .8), 700, 1)
    air = st(pink, d + 3, -1.4)
    hum = sum(np.sin(2 * np.pi * Q(f, d) * t_(d)) * g for f, g in ((50, 1), (100, .8), (150, .3), (300, .12)))
    x = loopify(mix((level(a, -20), 0, 0), (level(lp(air, 900, 1), -20), 0, -7), dur=d + 3), 3)
    import effets_monde
    from base import SOUNDS
    ev = [(lp(SOUNDS["voiture_passage"]["fn"](k % 3), 900, 1), 4 + 11 * k + U(0, 4), U(-.8, .8), -17) for k in range(3)]
    ev.append((SOUNDS["chien"]["fn"](1), 27, -.7, -33))
    return mix((x, 0, 0), (np.column_stack([hum, hum]) * .002, 0, 0), (spread(ev, d), 0, 0), dur=d)


@son("ville_haute_boucle", 1, target=-27, gain=-2, q=3, **AMB)
def _(i):
    # Vue des toits : la rumeur seule, sans détail, et un air qui bouge.
    d = 32.0
    a = S("11/high-traffic", "*", 0, 5, d + 3, mono=False)
    a = far(lp(dsp.compress(level(a, -20), -28, 5, .1, 1), 420, 2), 0)
    w = np.column_stack([sweep_filter(pink(d + 3, -1), slow(d + 3, .4, 220, 700), 1.2, "band") for _ in range(2)])
    return loopify(mix((level(a, -20), 0, 0), (level(w, -20), 0, -5), dur=d + 3), 3)


@son("mer_boucle", 1, target=-24, gain=-1, q=3, **AMB)
def _(i):
    d = 36.0
    out = np.zeros((n_(d), 2))
    a = S("10/sea-and", "*", 0, 40, d + 3, mono=False)
    bed = loopify(level(lp(hp(a, 60), 5200, 1), -20), 3)
    swell = slow_loop(d, 7, .25, 1)[:, None]
    ev = []
    for k in range(9):
        w = S("11/beach", "wave_0*", k)
        w = dsp.resample(w / np.abs(w).max(), U(.6, .95))
        ev.append((dsp.fade(w, .5, .8), k * d / 9 + U(-1, 1) if k else 0, U(-.8, .8), U(-9, -3)))
    for k in range(7):
        w = S("12/water-waves", "wave_0*", k)
        ev.append((dsp.fade(w, .2, .5), U(0, d), U(-.9, .9), U(-20, -13)))
    return mix((bed * swell, 0, -1), (spread(ev, d), 0, -8), dur=d)


@son("port_boucle", 1, target=-26, gain=-1, q=3, **AMB)
def _(i):
    d = 38.0
    gen = tile(S("4/generator-loop"), n_(d + 2), .5)
    gen = lp(gen, 520, 2)
    w = [S("12/water-waves", "wave_0*", k) for k in range(4)]
    ev = [(dsp.fade(hp(dsp.resample(w[k % 4], U(.6, .9)), 150), .2, .6), k * d / 12 + U(0, 1.5), U(-.9, .9), U(-14, -7)) for k in range(12)]
    for k in range(6):  # drisses et chaînes, loin
        c = one("11/33-metal", "*", 5 * k + 2, 1.2, U(.5, .8))
        ev.append((dsp.reverb_mono(lp(c, 2600), BIG, -2), U(0, d), U(-1, 1), U(-37, -30)))
    for k in range(3):
        c = one("11/hit-sounds", "Metal Hit*", k, .8, .5)
        ev.append((dsp.reverb_mono(lp(c, 1200), BIG, 2), U(0, d), U(-.8, .8), U(-36, -31)))
    from effets_pouvoirs import groan
    for k in range(3):
        ev.append((dsp.reverb_mono(lp(groan(2.2, U(14, 20), U(16, 26), -.3), 900), BIG, 0), U(0, d), U(-.7, .7), -33))
    bed = loopify(mix((level(far(gen, -3), -20), 0, -6), (level(st(pink, d + 2, -1.3), -20), 0, -12), dur=d + 2), 2)
    return mix((bed, 0, 0), (spread(ev, d), 0, 0), dur=d)


@son("pluie_boucle", 1, target=-22, gain=0, q=3, **AMB)
def _(i):
    d = 30.0
    a = S("1/amb-rain", "*.flac", 0, 6, d + 3, mono=False)
    b = S("11/rain-loop", "3.ogg", 0, 2, d + 3, mono=False)
    return loopify(mix((level(hp(a, 70), -20), 0, 0), (level(hp(b, 200), -20), 0, -6), dur=d + 3), 3)


@son("pluie_abri_boucle", 1, target=-25, gain=0, q=3, **AMB)
def _(i):
    d = 20.0
    a = S("8/rain-on", "*", 0, 0, None, mono=False)
    b = S("8/amb-rain", "*.wav", 0, 10, d + 2, mono=False)
    return loopify(mix((level(tile(a, n_(d + 2), 1), -20), 0, -3), (level(lp(b, 1400), -20), 0, 0), dur=d + 2), 2)


@son("vent_boucle", 1, target=-25, gain=-1, q=3, **AMB)
def _(i):
    d = 32.0
    a = S("9/mild-wind", "*", 0, 8, d + 3)
    a = lp(dsp.compress(a, -24, 4, .02, .4), 900, 1)
    b = np.column_stack([sweep_filter(pink(d + 3, -.8), slow(d + 3, .5, 280, 1100), 2.6, "band") * slow(d + 3, .35, .15, 1) for _ in range(2)])
    c = np.column_stack([sweep_filter(pink(d + 3, -.6), slow(d + 3, .7, 700, 2300), 4, "band") * slow(d + 3, .5, 0, 1) ** 2 for _ in range(2)])
    return loopify(mix((level(dsp.widen(a, 14, .4), -20), 0, -3), (level(b, -20), 0, 0), (level(c, -20), 0, -10), dur=d + 3), 3)


@son("oiseaux_boucle", 1, target=-29, gain=-2, q=3, **AMB)
def _(i):
    d = 34.0
    ev = []
    b = S("10/ambient-bird", "*")
    b = hp(b, 1200, 4)
    ev.append((b[: n_(30)], 1.0, -.4, -6))
    ev.append((np.roll(dsp.resample(b, 1.13), n_(9))[: n_(26)], 5.0, .6, -15))
    for k in range(9):
        x = hp(S("11/forest-bird", "Forest Birds %s.wav" % R(k, "4", "6", "3", "9", "7", "10", "8", "2", "5")), 1000, 4)
        ev.append((dsp.fade(dsp.reverb_mono(x[: n_(4)], BIG, -16), .02, .3), k * d / 9 + U(0, 2.5), U(-1, 1), U(-17, -8)))
    leaves = np.column_stack([bp(pink(d + 2, -.2), 900, 6000, 1) * slow(d + 2, .6, .1, 1) ** 1.5 for _ in range(2)])
    return mix((spread(ev, d), 0, 0), (loopify(level(leaves, -44), 2), 0, 0), dur=d)


@son("grillons_boucle", 1, target=-32, gain=-2, q=3, **AMB)
def _(i):
    # Insectes du Sud : trains d'impulsions, chacun à sa hauteur et à son rythme, dispersés dans l'espace.
    d = 16.0
    t = t_(d)
    out = np.zeros((n_(d), 2))
    for k in range(11):
        f = U(3900, 5300) if k < 8 else U(2500, 2900)
        rate = round(U(1.6, 3.1) * d) / d if k < 8 else round(.8 * d) / d
        ph = (t * rate + U(0, 1)) % 1.0
        puls = np.clip(np.sin(np.pi * np.clip((ph * R(k, 3.2, 4.1, 3.6) * 3) % 1.0, 0, 1)), 0, 1) ** 1.6 * (ph < .28)
        puls = dsp.uniform_filter1d(puls, 90, mode="wrap")
        x = np.sin(2 * np.pi * Q(f, d) * t + .5 * np.sin(2 * np.pi * Q(31, d) * t)) * puls * slow_loop(d, 5, .2, 1)
        out += pan(x, U(-1, 1)) * db(U(-16, 0))
    return out


@son("foule_boucle", 1, "ogg", target=-24, gain=-2, loop=True, prio=45, voices=2, reach="fort", bus="Ambiance", q=3)
def _(i):
    d = 22.0
    c = S("9/crowd", "*", 0, 1, 25)
    # Conversations de terrasse : la même foule ralentie et décalée, adoucie, sans mot saisissable.
    x = mix((dsp.resample(c, .92), 0, 0), (np.roll(dsp.resample(c, .84), n_(7)), 0, -3), (np.roll(c, n_(13)), 0, -6), dur=d + 2)
    return loopify(peq(lp(hp(x, 130), 2600, 1), 420, 3, .8), 2)


@son("foule_panique_boucle", 1, "ogg", target=-20, gain=-1, loop=True, prio=60, voices=1, reach="fort", bus="Ambiance", q=3)
def _(i):
    from base import SOUNDS
    d = 18.0
    c = S("9/crowd", "*", 0, 3, d + 2)
    x = loopify(mix((dsp.resample(np.concatenate([c, c]), 1.1)[: n_(d + 2)], 0, 0), (np.roll(c, n_(5)), 0, -2), dur=d + 2), 2)
    ev = [(lp(SOUNDS["cri_peur_f"]["fn"](k % 3), 4500, 1) * 2, U(0, d), 0, U(-17, -9)) for k in range(7)]
    ev += [(lp(SOUNDS["cri_peur_h"]["fn"](k % 2), 4500, 1) * 2, U(0, d), 0, U(-15, -9)) for k in range(6)]
    feet = [(one("11/fantozzis", "Fantozzi-Stone*.flac", k, .3, U(.8, 1.1)), U(0, d), 0, U(-28, -18)) for k in range(150)]
    return mix((level(x, -18), 0, 0), (dsp.mono(spread(ev + feet, d)), 0, 0), dur=d)


# ---------------------------------------------------------------- vent de vol (trois couches fondues par la vitesse)
@son("vol_vent_grave_boucle", 1, "ogg", target=-20, gain=0, loop=True, st=True, prio=95, voices=1, ceil=-3, q=3)
def _(i):
    d = 11.0
    x = np.column_stack([lp(pink(d + 2, -1.5), 260, 1) * slow(d + 2, 5, .55, 1) for _ in range(2)])
    w = lp(S("9/mild-wind", "*", 0, 24, d + 2), 220)
    return loopify(mix((level(hp(x, 35), -20), 0, 0), (level(w, -20), 0, -6), dur=d + 2), 2)


@son("vol_vent_medium_boucle", 1, "ogg", target=-21, gain=0, loop=True, st=True, prio=95, voices=1, ceil=-3, q=3)
def _(i):
    d = 13.0
    x = np.column_stack([sweep_filter(pink(d + 2, -.7), slow(d + 2, 3, 380, 1100), 1.1, "band") * slow(d + 2, 8, .55, 1) for _ in range(2)])
    y = np.column_stack([sweep_filter(pink(d + 2, -.7), slow(d + 2, 1.2, 600, 1500), 5, "band") * slow(d + 2, 1.5, .1, 1) for _ in range(2)])
    return loopify(mix((level(x, -20), 0, 0), (level(y, -20), 0, -9), dur=d + 2), 2)


@son("vol_vent_aigu_boucle", 1, "ogg", target=-22, gain=0, loop=True, st=True, prio=95, voices=1, ceil=-3, q=3)
def _(i):
    d = 9.0
    x = np.column_stack([bp(pink(d + 2, -.4), 1500, 8000, 1) * slow(d + 2, 22, .5, 1) for _ in range(2)])
    fl = np.column_stack([bp(pink(d + 2, -.8), 180, 900, 1) * np.clip(slow(d + 2, 26, -.6, 1), 0, 1) for _ in range(2)])  # étoffe qui faseye
    return loopify(mix((level(x, -20), 0, 0), (level(fl, -20), 0, -3), dur=d + 2), 2)


# ---------------------------------------------------------------- moteurs, sirènes
def engine(d, rpm, cyl=4, rough=.12):
    """Quatre-cylindres : une impulsion par explosion, chacune un peu différente, dans l'échappement et la carrosserie."""
    fire = Q(rpm / 120 * cyl, d)
    k = int(round(fire * d))
    n = n_(d)
    ex = np.zeros(n)
    amp = 1 + rough * dsp.RNG.standard_normal(k) + .25 * np.tile([.6, -.2, .1, -.5], k // 4 + 1)[:k]
    pos = ((np.arange(k) + .012 * dsp.RNG.standard_normal(k)) / k * n).astype(int) % n
    L = min(n_(.05), n)
    pulse = np.exp(-t_(.05) / .0035) - .8 * np.exp(-t_(.05) / .009)
    for p, a in zip(pos, amp):
        np.add.at(ex, (p + np.arange(len(pulse))) % n, pulse * a)
    x3 = np.concatenate([ex, ex, ex])
    y = np.zeros(len(x3))
    for f, q, g in ((62, 2.5, 1), (118, 3, .9), (205, 3.5, .6), (410, 4, .35), (780, 4, .2), (1500, 3, .1)):
        w = 2 * np.pi * f / dsp.SR
        al = np.sin(w) / (2 * q)
        y += g * dsp.signal.lfilter([al / (1 + al), 0, -al / (1 + al)], [1, -2 * np.cos(w) / (1 + al), (1 - al) / (1 + al)], x3)
    return y[n:2 * n] / np.abs(y).max()


@son("voiture_moteur_boucle", 1, "ogg", target=-24, gain=-4, loop=True, prio=30, voices=6)
def _(i):
    d = 5.0
    real = lp(S("11/engine-sounds2", "engine_sound.mp3", 0, 4, d + 1), 1800, 1)
    clat = hp(np.tile(S("8/car-sound", "Car_Engine_Loop_2*"), 3)[: n_(d + 1)], 900)
    return mix((level(engine(d, 820), -20), 0, 0), (loopify(level(real, -20), 1), 0, -6), (loopify(level(clat, -20), 1), 0, -19), dur=d)


@son("voiture_roule_boucle", 1, "ogg", target=-22, gain=-3, loop=True, prio=32, voices=6)
def _(i):
    d = 5.0
    tyre = bp(pink(d + 1, -.5), 280, 3800, 1) * slow(d + 1, 14, .75, 1)
    real = S("8/car-sound", "Car_Engine_Loop.ogg")
    real = tile(real, n_(d + 1), .4)
    return mix((level(engine(d, 1900, 4, .07), -20), 0, -2), (loopify(level(tyre, -20), 1), 0, 0), (loopify(level(lp(real, 1500), -20), 1), 0, -7), dur=d)


def siren(f1, f2, half, cycles=2):
    """Deux-tons français : bascule franche entre deux notes, haut-parleur à pavillon."""
    d = 2 * half * cycles
    n = n_(d)
    t = np.arange(n) / dsp.SR
    f = np.where((t / half).astype(int) % 2 == 0, f1, f2).astype(float)
    f = dsp.uniform_filter1d(f, n_(.012), mode="wrap")
    f *= round(f.sum() / dsp.SR) / (f.sum() / dsp.SR)   # nombre entier de périodes : phase continue au raccord
    ph = 2 * np.pi * np.cumsum(f) / dsp.SR
    x = sum(np.sin(h * ph) * g for h, g in ((1, .8), (2, .55), (3, 1), (4, .4), (5, .6), (7, .35), (9, .2)))
    x = drive(x * .5, 1.5)
    x3 = np.concatenate([x, x, x])
    x3 = peq(peq(bp(x3, 380, 4200, 2), 1300, 5, 1.1), 2600, 3, 1.4)
    w = dsp.signal.fftconvolve(x3, dsp.ir_street(1.0, 4000, 13)[:, 0])[: len(x3)]
    return (x3 + w * db(-13))[n:2 * n]


son("sirene_police_boucle", 1, "ogg", target=-18, gain=-2, loop=True, prio=60, voices=2, reach="tres_fort")(lambda i: siren(435, 580, .545, 3))
son("sirene_pompier_boucle", 1, "ogg", target=-18, gain=-2, loop=True, prio=60, voices=2, reach="tres_fort")(lambda i: siren(435, 488, 1.2, 2))
son("sirene_ambulance_boucle", 1, "ogg", target=-18, gain=-2, loop=True, prio=60, voices=2, reach="tres_fort")(lambda i: siren(435, 651, .545, 3))


@son("voiture_alarme_boucle", 1, "ogg", target=-20, gain=-3, loop=True, prio=40, voices=2, reach="fort")
def _(i):
    d = 3.2
    x = np.zeros(n_(d + 1))
    for k in range(4):  # klaxon haché
        h = horn(440, 554, .24)
        x[n_(k * .4): n_(k * .4) + len(h)] += h
    t = t_(1.6)
    f = 1100 + 700 * (2 * np.abs((t * 5) % 1 - .5))
    s = drive(np.sin(2 * np.pi * np.cumsum(f) / dsp.SR), 2) * env([(0, 0), (.01, 1), (1.57, 1), (1.6, 0)])
    x[n_(1.6): n_(1.6) + len(s)] += s * .55
    y = np.zeros(n_(d))
    w = dsp.reverb_mono(x, dsp.ir_street(.8, 4000, 19), -12)
    for a in range(0, len(w), len(y)):
        c = w[a:a + len(y)]
        y[: len(c)] += c
    return y


@son("alarme_boucle", 1, "ogg", target=-20, gain=-3, loop=True, prio=45, voices=2, reach="fort")
def _(i):
    d = 2.4
    t = t_(d)
    ph = (t / 1.2) % 1
    f = 620 + 580 * ph
    f *= round(f.sum() / dsp.SR) / (f.sum() / dsp.SR)
    x = drive(np.sin(2 * np.pi * np.cumsum(f) / dsp.SR), 3) * np.clip(np.minimum(ph / .01, (1 - ph) / .06), 0, 1)
    x3 = np.concatenate([x] * 3)
    x3 = bp(x3, 450, 3800)
    w = dsp.signal.fftconvolve(x3, dsp.ir_street(1.3, 3500, 29)[:, 0])[: len(x3)]
    return (x3 + w * db(-9))[len(x):2 * len(x)]


@son("helicoptere_boucle", 1, "ogg", target=-19, gain=0, loop=True, prio=55, voices=1, reach="tres_fort")
def _(i):
    d = 6.0
    a = S("9/helicopter-sfx", "*", 0, 13, d + 1)
    # Pales : 11 battements par seconde, claquement grave et souffle ; turbine.
    t = t_(d)
    r = Q(11, d)
    ph = (t * r) % 1
    blade = np.exp(-ph / .16) * np.clip(ph / .02, 0, 1)
    thud = blade * loopify(lp(pink(d + 1, -1.2), 420), 1)
    turb = sum(np.sin(2 * np.pi * Q(f, d) * t) * g for f, g in ((1480, 1), (2220, .5), (2960, .35)))
    return mix((level(loopify(a, 1), -20), 0, 0), (level(thud, -20), 0, -1), (turb * .01, 0, -6), dur=d)
