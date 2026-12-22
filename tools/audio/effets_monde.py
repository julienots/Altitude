"""Destruction, rue, armes, foule, nature, interface."""
import numpy as np

import dsp
from base import R, S, U, one, rubble, son, take
from dsp import bp, db, drive, env, expdec, fade, grains, hp, lp, mix, modal, n_, noise, peq, pink, reverb_mono, sweep_filter, t_, thump, tone
from effets_corps import BIG, STREET, shape, snap, voice
from effets_pouvoirs import arcs, groan

FAR = dsp.ir_street(3.5, 1500, 17, False)


# ---------------------------------------------------------------- explosions
@son("explosion_proche", 4, "ogg", target=-10, gain=4, pitch=.05, prio=96, voices=3, reach="tres_fort", gap=.05)
def _(i):
    a = one("9/cannon-fire", "*", 0, 3, R(i, .8, .95, .7, .85))
    b = one(*R(i, ("9/explosions-4", "explosion2*"), ("9/explosion-8", "*"), ("9/explosions-4", "explosions4*"), ("k/sci-fi", "explosionCrunch_003*")), 0, 1.6, U(.65, .8))
    c = one("11/chunky", "*", 0, 4, R(i, 1, .85, 1.1, .75))
    f = one("9/fire-staff", "*Staff %s-*" % R(i, "3", "18", "17", "19"), 0, 2.4, .8)
    cr = hp(noise(.12), 1200) * expdec(.12, .014, .0002)
    deb = rubble(2.4, 24, (.6, 1.6), env([(0, 0), (.25, .3), (.7, 1), (2.4, .05)]))
    x = mix((cr, 0, 2), (shape(b, .08, .35, .5), 0, 2), (shape(a, .1, .6, .45), .003, 0), (shape(c, .15, .8, .5), .004, -2), (thump(88, 26, 1.6, .36, .06), 0, 2), (f, .05, -9), (deb, .1, -10))
    return reverb_mono(drive(x * .5, 1.5), BIG, -14)


@son("explosion_lointaine", 3, "ogg", target=-18, gain=2, pitch=.05, prio=70, voices=2, reach="tres_fort", head=False)
def _(i):
    a = one("11/explosion-somewhere", "*", 0, 2.9, R(i, 1, .85, .75), -20)
    b = one("11/muffled", "*", 0, 4, R(i, .9, 1.1, .8), -20)
    c = lp(one("9/cannon-fire", "*", 0, 3, .6), R(i, 420, 300, 550))
    x = mix((a, .01, 0), (b, 0, -3), (c, .03, -1))
    return reverb_mono(lp(x, 900, 1), FAR, -6)


@son("explosion_voiture", 2, "ogg", target=-10, gain=4, prio=95, voices=2, reach="tres_fort")
def _(i):
    a = one("8/mechanical-exp", "*", 0, 1.4, R(i, .7, .6))
    b = one("9/cannon-fire", "*", 0, 3, .8)
    f = one("9/fire-staff", "*Staff 2-*", 0, 2.6, .8)
    cr = one("11/crash", "*", 0, .6, .7)
    parts = [(one("10/75-cc0", "bfh1_metal_falling_0*", i + k, 1.1, U(.5, .9)), .5 + .27 * k + U(0, .1), -7 - 2 * k) for k in range(5)]
    gl = [(one("10/75-cc0", "bfh1_glass_falling_0*", i + k, .8, U(.9, 1.2)), .25 + .3 * k, -11 - 2 * k) for k in range(3)]
    x = mix((shape(a, .1, .5, .5), 0, 1), (shape(b, .1, .7, .5), .002, 0), (cr, 0, -3), (thump(90, 26, 1.5, .35, .06), 0, 2), (f, .06, -7), (snap(), 0, 0), *parts, *gl)
    return reverb_mono(drive(x * .5, 1.5), BIG, -15)


# ---------------------------------------------------------------- matériaux
@son("verre_bris", 4, "ogg", target=-15, gain=0, pitch=.06, prio=68, voices=4)
def _(i):
    a = one("10/75-cc0", "bfh1_glass_breaking_0*", i + 1, .9, U(.8, .95))
    b = one("11/glass-break", "*", 0, 1.3, R(i, 1, .9, 1.1, .82))
    fall = [(one("10/75-cc0", "bfh1_glass_falling_0*", i + k, .8, U(.9, 1.3)), .28 + .17 * k + U(0, .08), -6 - 3 * k) for k in range(4)]
    tink = grains(hp(S("10/75-cc0", "bfh1_glass_falling_04*"), 2500), 1.1, 38, (.02, .09), (.9, 1.8), (-16, 0), env([(0, .3), (.25, 1), (1.1, .05)]))
    return reverb_mono(mix((shape(a, .06, .3, .6), 0, 1), (b, 0, -2), (tink, .1, -7), (thump(180, 70, .15, .03), 0, -7), (snap(), 0, -4), *fall), STREET, -19)


@son("verre_eclats", 3, "ogg", target=-20, gain=-2, pitch=.08, prio=35, voices=4)
def _(i):
    tink = grains(hp(S("10/75-cc0", "bfh1_glass_falling_0*", i), 2000), 1.0, 48, (.02, .1), (.9, 1.8), (-16, 0), env([(0, 1), (1.0, .02)]))
    return reverb_mono(mix((one("10/75-cc0", "bfh1_glass_falling_0*", i, .8, U(.9, 1.2)), 0, 0), (one("9/100-cc0", "*glass_0[1-6]*", i, .5, 1.3), .15, -7), (tink, 0, -5)), STREET, -20)


@son("beton_impact", 4, "ogg", target=-14, gain=1, pitch=.05, prio=66, voices=4)
def _(i):
    a = one("11/impact", "qubodupImpactStone.flac", 0, .5, U(.75, .95))
    b = one("9/breaking-rock", "*", 0, .44, U(.7, .95))
    m = one("k/impact", "impactMining*", i, .8, U(.55, .7))
    d = rubble(1.0, 34, (.8, 1.8), env([(0, 1), (.3, .6), (1, .03)]))
    dust = lp(noise(.8), 2400, 1) * env([(0, 0), (.02, 1), (.8, 0)]) ** 2
    x = mix((shape(a, .04, .15), 0, 1), (shape(b, .05, .2), 0, 1), (lp(m, 1800), 0, -4), (thump(105, 38, .5, .11), 0, 0), (snap(), 0, -5), (d, .05, -7), (dust, .01, -24))
    return reverb_mono(drive(x * .6, 1.2), STREET, -17)


@son("beton_effondrement", 2, "ogg", target=-12, gain=3, pitch=.03, prio=88, voices=1, reach="tres_fort", gap=.2)
def _(i):
    a = one("9/cave-in", "*", 0, 4.1, R(i, .75, .65))
    w = one("9/cannon-hit", "*", 0, 4.4, R(i, .7, .8))
    d = 5.0
    r = rubble(d, 46, (.35, 1.1), env([(0, .5), (.8, 1), (2.2, .8), (d, .03)]))
    lo = lp(pink(d, -2), 75) * env([(0, 0), (.3, 1), (2.4, .7), (d, 0)])
    th = [(thump(80, 27, 1.1, .3), .1 + .45 * k + U(0, .2), -3 * k * .5) for k in range(5)]
    return reverb_mono(drive(mix((a, 0, 0), (lp(w, 3500), 0, -3), (r, 0, -1), (lo, 0, -2), (groan(1.6, 22, 40, -.3), 0, -11), *th) * .5, 1.4), BIG, -16)


@son("tole_impact", 5, "ogg", target=-15, gain=0, pitch=.06, prio=62, voices=4)
def _(i):
    a = one("10/100-cc0-metal", "metal_sheet_0*", i, .9, U(.75, .95))
    b = one("11/hit-sounds", R(i, "Metal Hit 2*", "Plain Metal Hits.*", "Metal Hit.wav", "Metal Hit 4*", "Metal Hit 3*"), 0, .5, U(.7, .9))
    x = mix((shape(a, .08, .3, .6), 0, 0), (shape(b, .05, .16), 0, 0), (one("k/impact", "impactPlate_heavy*", i, .4, .7), 0, -5), (thump(120, 48, .4, .08), 0, -2), (snap(), 0, -6))
    return reverb_mono(x, STREET, -18)


@son("tole_froissement", 3, "ogg", target=-15, gain=1, prio=68, voices=3)
def _(i):
    a = one("11/crash", "*", 0, .58, R(i, .6, .72, .5))
    b = one("9/ship-rams", "*", 0, 2, R(i, 1.1, 1.3, .95), start=1.2 + i * .7)
    g = groan(.8, 70, 34, R(i, 0, .2, -.2)) * env([(0, 1), (.8, 0)])
    k = grains(hp(S("9/27-metal", "rapid_clangs*"), 250), .9, 34, (.02, .1), (.5, 1), (-14, 0), env([(0, 1), (.9, 0)]))
    return reverb_mono(mix((shape(a, .1, .3, .6), 0, 0), (shape(b, .15, .5, .6), 0, -4), (g, .02, -8), (k, 0, -4), (thump(100, 38, .5, .12), 0, -1)), STREET, -18)


@son("debris", 4, "ogg", target=-18, gain=-1, pitch=.08, prio=40, voices=4)
def _(i):
    return reverb_mono(mix((rubble(1.6, 34, (.6, 1.5), env([(0, .7), (.2, 1), (1.6, .03)])), 0, 0), (hp(rubble(1.8, 40, (1.6, 2.6), env([(0, .4), (.4, 1), (1.8, .03)])), 1200), 0, -9)), STREET, -18)


@son("bois_bris", 3, "ogg", target=-15, gain=0, pitch=.06, prio=58, voices=3)
def _(i):
    a = one("12/35-wooden", "*", 3 + i * 11, .9, U(.75, .95))
    b = one("10/75-cc0", "bfh1_wood_breaking_0*", i, .5, .8)
    f = [(one("10/75-cc0", "bfh1_wood_falling_0*", i + k, .7, U(.8, 1.2)), .2 + .2 * k, -7 - 3 * k) for k in range(3)]
    return reverb_mono(mix((shape(a, .08, .3, .6), 0, 0), (b, 0, -2), (thump(130, 55, .3, .06), 0, -3), (snap(), 0, -7), *f), STREET, -20)


# ---------------------------------------------------------------- voitures
def doppler(x, sec, near, v0=1.09, v1=.92, sharp=7.0, dist=.13):
    """Passage : hauteur qui bascule et niveau en cloche au moment où la source croise l'auditeur."""
    t = t_(sec) - near
    r = v0 + (v1 - v0) * (.5 + .5 * np.tanh(t * sharp))
    y = dsp.warp(x, r)
    t = t[: len(y)]
    a = dist / np.sqrt(dist ** 2 + (t * .55) ** 2)
    y = y * a ** 1.35
    return y * .75 * a + lp(y, 1500, 1) * (1 - a) * 1.4


@son("voiture_passage", 3, "ogg", target=-18, gain=-1, pitch=.06, prio=40, voices=3, reach="fort", head=False)
def _(i):
    d = 3.4
    if i < 2:
        # Deux vrais passages isolés dans un enregistrement d'avenue : on cherche les sommets de niveau.
        x = S("11/high-traffic", "*")
        e = dsp.uniform_filter1d(np.abs(hp(x, 250)), n_(.6))
        pk = []
        while len(pk) < 3:
            k = int(np.argmax(e))
            pk.append(k)
            e[max(0, k - n_(5)):k + n_(5)] = 0
        k = max(n_(2.4), pk[i])
        y = hp(x[k - n_(2.4):k + n_(2.6)], 60)
        return y * env([(0, 0), (1.3, .6), (2.1, 1), (2.8, 1), (3.8, .5), (5, 0)])[: len(y)]
    n = 1.3 * d
    eng = S("8/car-sound", "Car_Engine_Loop.ogg")
    eng = np.tile(dsp.loopify(eng, .4), 4)[: n_(n)]
    tyre = bp(pink(n, -.4), 350, 5200, 1) * dsp.slow(n, 20, .7, 1)
    x = mix((dsp.resample(np.tile(eng, 2), R(i, 1, 1.25, 1.55))[: n_(n)], 0, -6), (tyre / tyre.std() * .22, 0, 0))
    return fade(doppler(x, d, 1.6, sharp=R(i, 7, 6, 9)), .3, .6)


def horn(f1, f2, sec, shaky=0.0):
    """Klaxon deux tons : membrane riche en harmoniques derrière une calandre."""
    t = t_(sec)
    out = np.zeros(len(t))
    for f in (f1, f2):
        ph = 2 * np.pi * np.cumsum(f * (1 - .03 * np.exp(-t / .02)) * (1 + shaky * dsp.slow(sec, 7, -1, 1))) / dsp.SR
        for h in range(1, 16):
            out += np.sin(h * ph + h * .7) * (1 / h ** .7) * (1.6 if 2 <= h <= 6 else 1)
    out = drive(out * .16, 1.6)
    out = peq(peq(bp(out, 330, 5200, 2), 1200, 5, 1.2), 2600, 3, 1.5)
    return out * env([(0, 0), (.012, 1), (sec - .05, .95), (sec, 0)])


@son("voiture_klaxon", 3, "ogg", target=-16, gain=-3, pitch=.05, prio=42, voices=3, reach="fort", gap=.2)
def _(i):
    x = [lambda: horn(415, 520, .55), lambda: mix((horn(370, 466, .16), 0, 0), (horn(370, 466, .42), .24, 0)), lambda: horn(440, 554, 1.25, .004)][i]()
    return reverb_mono(x, STREET, -14)


@son("voiture_freinage", 2, "ogg", target=-16, gain=-1, pitch=.05, prio=50, voices=3, reach="fort", head=False)
def _(i):
    d = R(i, 1.3, .8)
    e = env([(0, 0), (.06, 1), (d * .7, .8), (d - .06, .5), (d, 0)])
    f0 = env([(0, 1080), (d * .3, 960), (d, 760)]) * (1 + .02 * dsp.slow(d, 35, -1, 1) + .012 * dsp.slow(d, 140, -1, 1))
    ph = 2 * np.pi * np.cumsum(f0) / dsp.SR
    y = sum(np.sin(h * ph + 1.4 * np.sin(ph * .5 + h)) * a for h, a in ((1, 1), (2, .5), (3, .28), (4, .12)))
    y *= dsp.slow(d, 70, .4, 1)
    rub = bp(pink(d, -.3), 600, 4200, 1)
    lo = lp(pink(d, -1), 240)
    x = mix((y * e, 0, -7), (rub / rub.std() * .3 * e, 0, -3), (lo / lo.std() * .2 * e, 0, -6), (thump(70, 45, .3, .07), d - .08, -10))
    return reverb_mono(x, STREET, -15)


@son("voiture_porte", 2, target=-19, gain=-3, prio=35, voices=2)
def _(i):
    if i == 0:
        return mix((one("10/cardoor", "door_closing*", 0, .7), 0, 0), (one("8/car-sound", "Car_Door_Close*", 0, .6), 0, -4))
    return one("10/cardoor", "door_opening*", 0, .8)


@son("voiture_choc", 3, "ogg", target=-12, gain=2, pitch=.05, prio=80, voices=3, reach="fort", gap=.06)
def _(i):
    a = one("11/crash", "*", 0, .58, R(i, .75, .62, .9))
    b = one("8/car-sound", "Car_Hood_Close*", 0, .9, R(i, .6, .7, .55))
    c = one("11/hit-sounds", R(i, "Harder Metal Hits.*", "Metal Hit 6*", "Metal Hit 1*"), 0, .6, .6)
    g = one("10/75-cc0", "bfh1_glass_breaking_0*", i + 2, .8, .9)
    fl = [(one("10/75-cc0", R(k, "bfh1_metal_falling_0*", "bfh1_glass_falling_0*"), i + k, .9, U(.7, 1.1)), .3 + .2 * k, -8 - 2 * k) for k in range(4)]
    x = mix((shape(a, .08, .25, .5), 0, 2), (shape(b, .06, .25), 0, 0), (shape(c, .05, .2), 0, -2), (g, .015, -5), (groan(.5, 80, 40) * env([(0, 1), (.5, 0)]), .02, -11), (thump(100, 34, .7, .16), 0, 1), (snap(), 0, -4), *fl)
    return reverb_mono(drive(x * .55, 1.3), STREET, -16)


# ---------------------------------------------------------------- armes
@son("pistolet_tir", 4, "ogg", target=-12, gain=2, pitch=.03, prio=78, voices=4, reach="fort", gap=.04)
def _(i):
    a = shape(one("10/gunshots", R(i, "22 Magnum*", "22 Pistol*"), 0, .9, U(.8, .95)), .06, .3, .5)
    b = one("11/the-free", R(i, "A_34P*", "A_42P*", "F_41P*", "F_47P*"), 0, 1.6, 1)
    cr = hp(noise(.05), 1500) * expdec(.05, .006, .0001)
    x = mix((shape(b, .05, .3, .45), 0, 2), (a, 0, -4), (cr, 0, 0), (thump(150, 50, .25, .045, .012), 0, -1), (one("k/impact", "impactMetal_light*", i, .1, 1.4), .02, -22))
    return reverb_mono(drive(x * .6, 1.2), STREET, -13)


@son("pistolet_lointain", 2, "ogg", target=-20, gain=0, prio=45, voices=2, reach="tres_fort")
def _(i):
    b = lp(one("11/the-free", R(i, "A_34P*", "F_41P*"), 0, 1.2, .9), 1400)
    return lp(reverb_mono(b, FAR, 0), 2200, 1)


@son("pistolet_recharge", 2, "ogg", target=-23, gain=-5, prio=30, voices=2, reach="proche")
def _(i):
    return S("9/handgun", "*") if i == 0 else one("9/gun-reload-sounds", "*", 0, 1.6)


@son("balle_ricochet", 4, "ogg", target=-18, gain=-1, pitch=.08, prio=48, voices=3)
def _(i):
    d = R(i, .55, .4, .7, .5)
    f0, f1 = R(i, 3900, 5200, 3100, 4500), R(i, 1500, 2400, 1000, 1900)
    t = t_(d)
    f = f1 + (f0 - f1) * np.exp(-t / (d * .4))
    w = np.sin(2 * np.pi * np.cumsum(f * (1 + .012 * np.sin(2 * np.pi * U(70, 120) * t))) / dsp.SR) * env([(0, .3), (.03, 1), (d, 0)]) ** 2
    st = one("11/impact", R(i, "qubodupImpactMetal.flac", "qubodupImpactStone.flac"), 0, .3, 1.2)
    return reverb_mono(mix((shape(st, .03, .08), 0, 0), (w, .003, -9), (sweep_filter(noise(d), f, 5, "band") * env([(0, 1), (d, 0)]), 0, -4), (snap(), 0, -5)), STREET, -14)


@son("balle_impact", 3, target=-19, gain=-1, pitch=.07, prio=44, voices=4)
def _(i):
    st = one("11/impact", R(i, "qubodupImpactStone.flac", "qubodupImpactWood.flac", "qubodupImpactMetal.flac"), 0, .3, 1.15)
    return mix((shape(st, .025, .08), 0, 0), (rubble(.35, 40, (1.3, 2.2), env([(0, 1), (.35, 0)])), .01, -8), (thump(170, 70, .15, .025), 0, -4), (snap(), 0, -3))


# ---------------------------------------------------------------- foule, divers
@son("foule_acclamation", 2, "ogg", target=-20, gain=-1, prio=50, voices=1, reach="fort", head=False, st=False)
def _(i):
    d = 5.5
    a = S("10/applause", "*", 0, 4 + i * 8, d)
    v = S("9/crowd", "*", 0, 2 + i * 9, d)
    ch = [(dsp.resample(voice(S("8/cheers-0"), 0), U(.8, 1.2)), .2 + .55 * k, -12) for k in range(6)]
    x = mix((a, 0, 0), (peq(v, 1400, 3), 0, -5), *ch, dur=d)
    return reverb_mono(x * env([(0, 0), (.5, 1), (3, .9), (d, 0)]), STREET, -13)


@son("telephone", 1, "ogg", target=-22, gain=-3, pitch=0, prio=70, voices=1, bus="Interface")
def _(i):
    # Vibreur puis deux motifs courts, comme un portable posé sur une table.
    v = lambda s: drive(np.sin(2 * np.pi * 158 * t_(s)) * (1 + .5 * np.sin(2 * np.pi * 26 * t_(s))), 2) * env([(0, 0), (.02, 1), (s - .03, 1), (s, 0)])
    p = lambda f: sum(np.sin(2 * np.pi * f * h * t_(.3)) / h ** 2 for h in (1, 2, 3)) * expdec(.3, .09, .003)
    m = [(p(f), .02 + .13 * k, -5) for k, f in enumerate((880, 1174.7, 1318.5, 1174.7))]
    m += [(p(f), 1.02 + .13 * k, -5) for k, f in enumerate((880, 1174.7, 1318.5, 1760))]
    return reverb_mono(mix((v(.5), 0, -9), (v(.5), 1.0, -9), *m), dsp.ir_street(.4, 6000, 5), -18)


# ---------------------------------------------------------------- nature
@son("tonnerre", 3, "ogg", target=-15, gain=1, pitch=.06, prio=70, voices=1, reach="tres_fort", bus="Ambiance", head=True)
def _(i):
    a = S("9/rain-long", "*", 0, 21.2, 12)
    a = dsp.resample(a, R(i, 1, .82, 1.15))[: n_(R(i, 9.5, 10, 7))]
    cr = shape(arcs(.7, 160, env([(0, 1), (.7, 0)]), 300), .08, .3)
    x = mix((a * env([(0, 1), (2, 1), (len(a) / dsp.SR, 0)]), .03 if i != 1 else 0, 0), (cr, 0, R(i, -4, -14, -7)), (lp(one("9/cannon-fire", "*", 0, 3, .6), 700), .1, -4))
    return reverb_mono(x, BIG, -14)


@son("tonnerre_lointain", 2, "ogg", target=-22, gain=1, pitch=.08, prio=50, voices=1, reach="tres_fort", bus="Ambiance", head=False)
def _(i):
    a = lp(S("9/rain-long", "*", 0, 21.6 + i, 11), R(i, 260, 380), 2)
    a = dsp.resample(a, R(i, .7, .85))[: n_(11)]
    b = lp(pink(11, -1.6), 180) * dsp.slow(11, 1.3, 0, 1) ** 2
    e = env([(0, 0), (1.2, 1), (4, .7), (11, 0)])
    return reverb_mono(mix((a, 0, 0), (b / b.std() * .12, 0, -4), dur=11) * e, FAR, -4)


@son("ressac", 3, "ogg", target=-22, gain=-1, pitch=.08, vol=2, prio=30, voices=3, reach="fort", bus="Ambiance", head=False)
def _(i):
    w = S("11/beach", "wave_0%d*" % R(i, 1, 4, 3))
    w = dsp.stretch(w, 1.5, 2048) if i == 2 else dsp.resample(w, .8)
    d = len(w) / dsp.SR
    s = bp(noise(d), 700, 6500, 1) * env([(0, 0), (d * .35, 1), (d, 0)]) ** 2.2
    return mix((w / np.abs(w).max(), 0, 0), (s, .15, -24), (one("12/water-waves", "wave_0[24]*", i, 2.4, .8, -20), d * .25, -9))


@son("mouette", 5, "ogg", target=-21, gain=-3, pitch=.07, vol=2.5, prio=25, voices=3, reach="fort", bus="Ambiance", head=False)
def _(i):
    x = S("10/solo-sea", R(i, "Seagull Ambient 1.wav", "Seagull Ambient 6*", "Seagull Big Hit.wav", "Seagull Ambient 5*", "Seagull Big Ambient 2*"))
    x = hp(x, 650, 4)
    return reverb_mono(fade(dsp.trim_tail(dsp.trim_head(x, -26, .02), -34), .01, .1), BIG, -22)


@son("oiseau", 5, "ogg", target=-24, gain=-5, pitch=.06, vol=2.5, prio=15, voices=3, reach="moyen", bus="Ambiance", head=False)
def _(i):
    x = S("11/forest-bird", "Forest Birds %s.wav" % R(i, "4", "6", "3", "9", "7"))
    return reverb_mono(fade(hp(x, 900, 4)[: n_(4)], .02, .2), dsp.ir_street(1.4, 6000, 41), -21)


@son("corne_brume", 2, "ogg", target=-18, gain=0, pitch=.02, prio=45, voices=1, reach="tres_fort", bus="Ambiance", head=False)
def _(i):
    d = R(i, 3.2, 2.4)
    f = R(i, 87, 116)
    t = t_(d)
    ph = 2 * np.pi * np.cumsum(f * (1 - .05 * np.exp(-t / .12)) * (1 + .002 * dsp.slow(d, 5, -1, 1))) / dsp.SR
    x = sum(np.sin(h * ph + h) / h ** 1.05 * (1.5 if h in (2, 3, 4) else 1) for h in range(1, 22))
    x += .6 * sum(np.sin(h * ph * 1.4983 + h) / h ** 1.1 for h in range(1, 14))
    x = drive(x * .25, 1.8) + bp(noise(d), 200, 1200, 1) * .04
    x = lp(x, 1300, 1) * env([(0, 0), (.18, .8), (.5, 1), (d - .35, .95), (d, 0)])
    return lp(reverb_mono(x, dsp.ir_street(5, 1300, 23, False), -3), 2600, 1)


@son("chien", 2, "ogg", target=-23, gain=-5, pitch=.06, prio=15, voices=1, reach="fort", bus="Ambiance", gap=2, head=False)
def _(i):
    b = lambda k, p: one("11/dog-sounds", "Dog Bark%s.wav" % R(k, "", " 1", " 3"), 0, .4, p, -24)
    p = U(.9, 1.05)
    x = mix((b(2 * i, p), 0, 0), (b(2 * i, p * 1.02), .42 + .1 * i, -1), (b(2, p), 1.05, -3))
    return lp(reverb_mono(hp(x, 200), BIG, -14), 3800, 1)


@son("miaou", 4, "ogg", target=-23, gain=-3, pitch=.05, prio=50, voices=2, reach="moyen", head=False)
def _(i):
    x = S(*R(i, ("9/cat-purr", "cat_softmew*"), ("10/kitten", "*.wav"), ("9/cat-purr", "cat_mewfood*"), ("11/meow", "*")))
    x = dsp.trim_tail(dsp.trim_head(hp(x, 220, 4), -30, .01), -36)
    return reverb_mono(fade(x[: n_(2.2)], .01, .12), STREET, -20)


# ---------------------------------------------------------------- interface : matière de l'armure (verre, relais, souffle), sobre
AIR = dsp.ir_hall(.7, 8000, 77, .004)


def glass(f, sec=.35, tau=.08, a=.0015, bright=.35):
    t = t_(sec)
    x = np.sin(2 * np.pi * f * t) + bright * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t / (tau * .35)) + bright * .5 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t / (tau * .15))
    return fade(x * np.exp(-t / tau) * np.clip(t / a, 0, 1), 0, sec * .5)


def relay(g=1.0):
    return bp(noise(.02), 1800, 9000, 1) * expdec(.02, .0025, .0002) * g


def ui(name, target=-24, **k):
    return son(name, 1, "wav" if k.pop("short", True) else "ogg", target=target, gain=k.pop("gain", -2), pitch=0, vol=0, prio=k.pop("prio", 65), voices=k.pop("voices", 2), gap=k.pop("gap", .04), bus="Interface")


def wet(x, g=-15):
    return reverb_mono(x, AIR, g)


D4, F4, G4, A4, BB4, C5, D5, F5, A5, D6 = 293.66, 349.23, 392, 440, 466.16, 523.25, 587.33, 698.46, 880, 1174.66

ui("ui_survol", -32, prio=30)(lambda i: mix((glass(D6, .12, .018), 0, -4), (relay(), 0, -3)))
ui("ui_valide")(lambda i: wet(mix((relay(), 0, 2), (glass(D5, .3, .06), 0, 0), (glass(A5, .35, .09), .055, -2), (thump(150, 80, .1, .02), 0, -4))))
ui("ui_retour")(lambda i: wet(mix((relay(), 0, 1), (glass(A4, .3, .05), 0, 0), (glass(D4, .3, .08), .055, -1))))
ui("ui_refus")(lambda i: mix((drive(tone(110, .09), 2) * expdec(.09, .04), 0, 0), (drive(tone(104, .14), 2) * expdec(.14, .05), .11, 0), (relay(), 0, -4), (relay(), .11, -4)))
ui("ui_onglet", -28)(lambda i: mix((relay(), 0, 0), (relay(), .022, -5), (glass(F5, .15, .025), 0, -5)))
ui("ui_pause", -23, short=False)(lambda i: wet(mix((thump(120, 48, .5, .12), 0, 0), (sweep_filter(noise(.4), env([(0, 5000), (.4, 250)]), 1, "band") * env([(0, 1), (.4, 0)]) ** 2, 0, -8), (glass(D4, .6, .16), 0, -5)), -11))
ui("ui_reprise", -24, short=False)(lambda i: wet(mix((sweep_filter(noise(.3), env([(0, 300), (.3, 4500)]), 1, "band") * env([(0, 0), (.24, 1), (.3, 0)]) ** 2, 0, -7), (glass(D5, .4, .1), .2, -2), (relay(), .2, 0)), -12))
ui("ui_carte", -24, short=False)(lambda i: wet(mix((sweep_filter(noise(.28), env([(0, 900), (.14, 3800), (.28, 1400)]), 1.2, "band") * env([(0, 0), (.1, 1), (.28, 0)]) ** 1.5, 0, -4), *[(glass(f, .2, .04), .05 + .035 * k, -7 - k) for k, f in enumerate((D5, A5, D6))])))
ui("ui_dialogue", -30, prio=40, gap=.05)(lambda i: mix((relay(), 0, 0), (glass(D5, .1, .015), 0, -8)))
ui("ui_notification", -24, short=False)(lambda i: wet(mix((glass(A5, .5, .13), 0, 0), (glass(D6, .6, .18), .1, -3), (relay(), 0, -4)), -11))
ui("ui_verrouillage", -24, gap=.08)(lambda i: mix((relay(), 0, 2), (relay(), .05, 2), (glass(D6, .16, .03), .05, -2), (bp(noise(.06), 1500, 5000) * env([(0, 0), (.05, 1), (.06, 0)]), 0, -13)))
ui("ui_mission", -19, short=False, gain=-1, prio=85, voices=1)(lambda i: wet(mix((thump(95, 40, .9, .24), 0, 2), *[(glass(f, 1.6, .5, .01, .15), .02 + .16 * k, -3 - k) for k, f in enumerate((D4, A4, BB4, A4))], (sweep_filter(pink(1.4, -.5), env([(0, 300), (.4, 2400), (1.4, 300)]), 1.2, "band") * env([(0, 0), (.4, 1), (1.4, 0)]) ** 2, 0, -9)), -8))
ui("ui_objectif", -22, short=False, gain=-1, prio=75, voices=1)(lambda i: wet(mix((relay(), 0, 0), (glass(D5, .8, .2), 0, 0), (glass(A5, 1.0, .28), .12, -2), (thump(130, 65, .2, .05), 0, -5)), -9))
ui("ui_reussite", -18, short=False, gain=0, prio=90, voices=1)(lambda i: wet(mix((thump(100, 44, .7, .2), 0, 1), *[(glass(f, 1.8, .55, .004, .25), .1 * k, -2 - .6 * k) for k, f in enumerate((D4, A4, D5, 739.99, A5, D6))]), -7))
ui("ui_echec", -19, short=False, gain=0, prio=90, voices=1)(lambda i: wet(mix((thump(80, 30, 1.2, .35), 0, 2), *[(glass(f, 1.8, .6, .02, .1), .22 * k, -3) for k, f in enumerate((F4, 311.13, D4))], (lp(pink(1.6, -1), 500) * env([(0, 1), (1.6, 0)]), 0, -3)), -7))
ui("ui_collecte", -23, short=False, gap=.05, voices=3)(lambda i: wet(mix((relay(), 0, 0), *[(glass(f, .5, .1), .045 * k, -k) for k, f in enumerate((A5, D6, 1760))]), -11))
ui("ui_niveau", -19, short=False, gain=0, prio=88, voices=1)(lambda i: wet(mix((thump(110, 42, .9, .26), .5, 1), (sweep_filter(noise(.55), env([(0, 300), (.55, 6000)]), 1.5, "band") * env([(0, 0), (.5, 1), (.55, 0)]) ** 2, 0, -9), *[(glass(f, 1.7, .5, .004, .2), .5 + .03 * k, -4) for k, f in enumerate((D4, A4, D5, F5, A5))]), -7))
ui("ui_alerte", -21, gap=.2, prio=80)(lambda i: mix(*[(peq(drive(tone(A5 * r, .1), 1.4), 1500, 3) * env([(0, 0), (.004, 1), (.07, .9), (.1, 0)]), .13 * k, 0) for k, r in enumerate((1, 1.0595, 1))]))
ui("ui_compte", -26)(lambda i: mix((relay(), 0, 2), (glass(A4, .18, .035), 0, 0), (thump(170, 90, .08, .015), 0, -4)))
ui("ui_sauvegarde", -27, short=False)(lambda i: wet(mix((glass(F5, .5, .12), 0, 0), (glass(C5, .5, .14), .09, -2)), -10))
