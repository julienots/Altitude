"""Corps : pas, chutes, coups, voix, vol, étoffe."""
import numpy as np

import dsp
from scipy import signal
from base import R, S, U, one, rubble, son, take
from dsp import bp, db, drive, env, expdec, fade, hp, lp, mix, n_, noise, peq, pink, resample, t_, thump

STREET = dsp.ir_street(1.0, 5200, 7)
BIG = dsp.ir_street(3.2, 3200, 11)

# ---------------------------------------------------------------- pas
STONE = ("11/fantozzis", "Fantozzi-Stone*.flac")
SAND = ("11/fantozzis", "Fantozzi-Sand*.flac")


def scuff(sec, a, b, tau=0.05, at=0.02):
    t = t_(sec)
    return bp(noise(sec), a, b, 1) * np.clip(t / at, 0, 1) * np.exp(-t / tau) * dsp.slow(sec, 90, 0.2, 1)


def weight(run, g=0.0):
    """Le poids du corps : grave très court, plus présent en course."""
    return thump(R(run, 95, 120), R(run, 52, 58), 0.16, R(run, 0.022, 0.036), 0.012) * db(g + (2 if run else -4))


def asphalte(i, run):
    x = one(*STONE, i, 0.3, U(.84, .92))
    x = dsp.shelf(lp(x, 6200, 1), 2600, -4)
    grit = scuff(.16, 1800, 6500, R(run, .035, .05), .012)
    k = one("k/impact", "footstep_concrete*", i, .1, U(.8, .95))
    return mix((x, 0, 0), (grit, U(.004, .02), -21), (hp(k, 180), 0, -4), (weight(run), 0, -11))


def beton(i, run):
    x = one(*STONE, i + 2, 0.3, U(.97, 1.07))
    k = one("k/impact", "footstep_concrete*", i + 1, .1, U(.95, 1.1))
    y = mix((x, 0, 0), (k, 0, -7), (scuff(.12, 2500, 8000, .03), .01, -25), (weight(run), 0, -13))
    return dsp.reverb_mono(y, dsp.ir_street(.35, 6500, 21), -20)


def herbe(i, run):
    x = one("k/impact", "footstep_grass*", i, .3, U(.8, .95))
    leaf = one("11/different-steps", "leaves0*", i, .35, U(.85, 1.1), -26)
    brush = dsp.grains(hp(one("11/different-steps", "leaves0*", i + 1, .4, 1, -30), 900), .28, 70, (.012, .05), (.8, 1.5), (-10, 0), env([(0, .2), (.04, 1), (.28, .1)]))
    return mix((lp(x, 5200, 1), .012, -4), (leaf, 0, -3), (brush, 0, R(run, -8, -4)), (weight(run), .01, -9))


def metal(i, run):
    s = one(*STONE, i + 1, .22, U(1, 1.1))
    p = one("k/impact", "impactPlate_light*", i, .4, U(.72, .86))
    ring = dsp.modal([212, 388, 547, 811, 1243, 1790, 2510], [.16, .13, .1, .08, .06, .04, .03], [1, .8, .7, .55, .4, .3, .2], .5) * U(.8, 1.2)
    rattle = one("9/27-metal", "wobble_0[2-6]*", i, .4, U(.8, 1.1)) if run else ring * 0
    return mix((s, 0, -5), (p, 0, -3), (ring, .001, -19), (rattle, .02, -17), (weight(run), 0, -9))


def bois(i, run):
    r = take("10/steps-in-wood", "*", i, .4, 0, U(.95, 1.06), .1, .2)
    k = one("k/impact", "footstep_wood*", i, .25, U(.85, 1))
    s = one(*STONE, i, .14, U(.8, .9))
    creak = one("k/rpg", "creak*", i, .3, U(.9, 1.3)) if i == 3 else r * 0
    return mix((r, 0, 0), (k, 0, -6), (lp(s, 3500), 0, -12), (creak, .06, -26), (weight(run), 0, -12))


def sable(i, run):
    x = one(*SAND, i, .4, U(.85, 1.0))
    return mix((dsp.shelf(x, 5000, -5), 0, 0), (scuff(.25, 900, 4200, .07, .04), .02, R(run, -24, -18)), (weight(run), .015, -14))


def eau(i, run):
    w = one("12/6-short-water", "water_splash-0[1245]*", i, .5, U(.75, .95), -28)
    d = one("9/100-cc0", "*footstep_wet*", i, .35, U(.85, 1), -28)
    sp = one("10/40-cc0-water", "*splash*", i, .6, U(.9, 1.15), -28)
    return mix((d, 0, -6), (w, 0, R(run, -5, -1)), (sp, .02, R(run, -10, -4)), (weight(run), 0, -12))


def verre(i, run):
    s = one(*STONE, i, .25, U(.95, 1.05))
    g = dsp.grains(hp(S("9/100-cc0", "*glass_0[1-6]*", i), 1500), .3, R(run, 60, 95), (.01, .06), (.9, 1.7), (-14, 0), env([(0, 1), (.06, .8), (.3, .1)]))
    c = one("k/impact", "impactGlass_light*", i, .2, U(1, 1.3))
    return mix((s, 0, -2), (g, 0, -7), (c, U(0, .02), -13), (weight(run), 0, -12))


def gravier(i, run):
    c = one("12/42-snow", "*gravel_and_ice*", i * 3, .5, U(.95, 1.1), -26)
    g = one("11/different-steps", "gravel*", 0, .5, U(.9, 1.1), -26)
    x = one(*SAND, i + 3, .35, U(.7, .8))
    pebbles = dsp.grains(hp(c, 700), .3, 70, (.006, .025), (.7, 1.6), (-12, 0), env([(0, 1), (.1, .6), (.3, 0)]))
    return mix((c, 0, -3), (g, .01, -7), (x, 0, -4), (pebbles, 0, R(run, -9, -5)), (weight(run), 0, -12))


for _n, _f in dict(asphalte=asphalte, beton=beton, herbe=herbe, metal=metal, bois=bois, sable=sable, eau=eau, verre=verre, gravier=gravier).items():
    son("pas_" + _n, 5, target=-27, gain=-3, pitch=.06, vol=2, reach="proche", prio=20, voices=6, gap=.04)(lambda i, f=_f: fade(f(i, 0), 0, .05))
    son("course_" + _n, 5, target=-23, gain=-4, pitch=.05, vol=1.8, reach="proche", prio=28, voices=6, gap=.04)(lambda i, f=_f: fade(f(i + 1, 1), 0, .05))

    def _jump(i, f=_f):
        a = f(i + 2, 1)
        cl = one("k/rpg", "cloth*", i, .35, 1.1)
        return mix((a, 0, 0), (hp(cl, 400), .02, -13), (scuff(.18, 700, 4000, .05, .03), .03, -19))
    son("saut_" + _n, 2, target=-22, gain=-4, reach="proche", prio=30)(_jump)


@son("pas_armure", 5, target=-29, gain=-9, pitch=.05, vol=2, reach="proche", prio=22, voices=6)
def _(i):
    p = one("k/impact", "impactPlate_medium*", i, .25, U(.95, 1.15))
    m = one("11/footsteps-leather", "step_metal*", i, .25, U(.8, .95), -26)
    sv = servo(.16, U(300, 420), U(520, 700))
    return mix((hp(p, 250), 0, -4), (m, 0, -3), (sv, .02, -24), (thump(80, 46, .15, .04), 0, -10))


@son("atterrissage_leger", 4, target=-20, gain=-3, reach="proche", prio=40)
def _(i):
    a = asphalte(i, 1)
    b = asphalte(i + 3, 1)
    cl = one("10/202-more", "Cloth_0*", i, .4, .9)
    return mix((a, 0, 0), (b, U(.035, .06), -3), (thump(105, 48, .3, .07), 0, -5), (cl, .02, -12))


@son("atterrissage_lourd", 4, "ogg", target=-13, gain=2, pitch=.03, reach="fort", prio=80, voices=3)
def _(i):
    h = one("12/37-hits", R(i, "hit25*", "hit37*", "hit33*", "hit21*"), 0, .8, U(.7, .8))
    c = one("10/75-cc0", "bfh1_rock_hit*", i, .8, U(.65, .8)) if i % 2 == 0 else one("k/impact", "impactMining*", i, .9, .6)
    sub_ = thump(92, 31, .9, .26, .035)
    deb = rubble(1.1, 26, (.7, 1.3))
    dust = lp(noise(1.6), 1800, 1) * env([(0, 0), (.03, 1), (.3, .35), (1.6, 0)]) ** 1.5
    metal_ = one("9/27-metal", "dull_metal_collision_1*", i, .7, .6)
    x = mix((h, 0, 0), (c, .002, -3), (sub_, 0, 1), (deb, .09, -10), (dust, 0, -28), (metal_, .003, -14))
    return dsp.reverb_mono(drive(x * .7, 1.7), BIG, -17)


@son("plouf", 3, "ogg", target=-16, gain=0, reach="fort", prio=60)
def _(i):
    a = one("9/ocean-splash", "*", 0, 2.2, R(i, .85, 1, .72)) if i != 1 else one("9/water-splash", "splash1*", 0, 2.4, .8)
    b = one("9/water-splash", "splash*", i, 1.7, U(.7, .9))
    return mix((a, 0, 0), (b, .05, -4), (thump(80, 34, .5, .14, .05), 0, -5), (lp(noise(1.8), 1400) * env([(0, 0), (.08, 1), (1.8, 0)]) ** 2, .05, -26))


# ---------------------------------------------------------------- combat
def swing(sec, f0, f1, peak=.45, q=1.4, air=.6):
    """Déplacement d'air : bruit rose filtré autour d'une fréquence qui monte puis retombe avec la vitesse du membre."""
    t = np.linspace(0, 1, n_(sec))
    v = np.exp(-((t - peak) / .2) ** 2)
    x = dsp.sweep_filter(pink(sec, -.6), f0 + (f1 - f0) * v, q, "band")
    y = dsp.sweep_filter(noise(sec), f1 * 1.2 + f1 * 2.4 * v, .9, "band") * air * .4
    return (x + y) * v ** 1.6


@son("coup_air", 5, target=-23, gain=-4, pitch=.08, vol=2, prio=35, head=True)
def _(i):
    sw = one("12/swish-bamboo", R(i, "swosh-01*", "swosh-11*", "swosh-16*", "swosh-26*", "swosh-36*"), 0, .34, U(.75, .9), -22)
    cl = one("k/rpg", "cloth*", i, .25, 1.25)
    return mix((sw, 0, -3), (swing(.26, 260, U(900, 1300)), 0, 0), (hp(cl, 700), .03, -16))


@son("pied_air", 4, target=-22, gain=-3, pitch=.07, vol=2, prio=35)
def _(i):
    sw = one("12/swish-bamboo", R(i, "swosh-06*", "swosh-21*", "swosh-02*", "swosh-12*"), 0, .4, U(.55, .7), -22)
    cl = one("10/202-more", "Cloth_0*", i + 2, .35, 1.1)
    return mix((sw, 0, -2), (swing(.36, 170, U(560, 800), .5), 0, 1), (cl, .05, -12))


def snap(g=1.0):
    return hp(noise(.02), 2200) * expdec(.02, .0035, .0003) * g


def shape(x, fast=.03, slow_=.13, k=.38):
    """Redonne du relief à un choc : pointe brève, corps qui s'éteint vite."""
    t = np.arange(len(x)) / dsp.SR
    return x * ((1 - k) * np.exp(-t / fast) + k * np.exp(-t / slow_))


def flesh(i, low, crack, size=1.0):
    """Impact sur le corps : claquement de peau, masse, grave de choc, parfois un craquement sourd."""
    h = one("12/37-hits", R(i, "hit17*", "hit29*", "hit33*", "hit21*", "hit25*", "hit05*", "hit13*"), 0, .5, U(.92, 1.08) / size)
    w = one("12/37-hits", "hit[01][0-9]*", R(i, 9, 12, 16, 11, 14, 17, 10), .3, U(.8, 1.0) / size)
    m = one("11/impact", "qubodupImpactMeat0*.flac", i, .35, U(.75, .95) / size)
    k = one("k/impact", "impactPunch_heavy*", i, .4, U(.85, 1) / size)
    p = [(shape(h, .035 * size, .12 * size), 0, 1), (shape(w, .02, .09), 0, -3), (shape(m, .03, .1), 0, -5), (shape(k, .04, .11), 0, -6),
         (thump(140, 50, .3, .05 * size, .016), 0, low - 2), (snap(), 0, -8)]
    if crack:
        b = one("12/5-break", "impactcrunch0*", i, .3, .8)
        p.append((lp(b, 4200), .004, -14))
    return drive(peq(mix(*p), 260, 2, .8) * .6, 1.1)


@son("coup_chair", 6, target=-17, gain=0, pitch=.06, vol=1.5, prio=62, voices=5)
def _(i):
    return fade(flesh(i, -4, False), 0, .1)


@son("pied_chair", 5, target=-16, gain=.5, pitch=.05, vol=1.5, prio=63, voices=5)
def _(i):
    return fade(flesh(i + 2, -1, i % 2 == 0, 1.15), 0, .1)


@son("coup_lourd", 4, "ogg", target=-13, gain=2, pitch=.04, prio=78, voices=3, reach="fort")
def _(i):
    x = flesh(i + 1, 1, True, 1.3)
    pre = swing(.1, 200, 700, .8)
    boom = thump(105, 33, .8, .2, .03)
    c = one("9/25-cc0-bang", "cannon_0*", i, .7, .9)
    y = mix((pre, 0, -9), (x, .055, 0), (boom, .055, -1), (lp(c, 1500), .055, -9))
    return dsp.reverb_mono(drive(y * .8, 1.6), STREET, -17)


def plate(i, size=1.0):
    a = one("9/27-metal", "dull_metal_collision_*", R(i, 3, 10, 5, 8, 12, 6), .4 * size, U(.85, 1.05) / size, rel=.25)
    b = one("8/medieval-sound-effects-weapon-impacts", "*", R(i, 4, 11, 20, 27, 33, 40), .34, U(.75, .95) / size, rel=.2)
    c = one("k/impact", "impactPlate_heavy*", i, .5, U(.8, 1) / size)
    ring = dsp.modal(np.array([318, 512, 868, 1290, 1777, 2466, 3390]) / size * U(.94, 1.06), [.22, .19, .15, .12, .09, .06, .04], [.7, 1, .8, .6, .5, .35, .2], .7)
    return a, b, c, ring


@son("coup_armure", 5, target=-16, gain=0, pitch=.05, vol=1.5, prio=62, voices=5)
def _(i):
    a, b, c, r = plate(i)
    return fade(drive(mix((a, 0, 0), (b, 0, -7), (shape(c, .05, .15), 0, -3), (r, 0, -20), (thump(130, 55, .3, .05), 0, -5), (snap(), 0, -8)) * .6, 1.1), 0, .15)


@son("pied_armure", 4, target=-15, gain=.5, pitch=.05, vol=1.5, prio=63, voices=5)
def _(i):
    a, b, c, r = plate(i + 3, 1.25)
    return fade(drive(mix((a, 0, 0), (b, 0, -9), (shape(c, .06, .18), 0, -2), (r, 0, -19), (thump(110, 44, .4, .08), 0, -3), (snap(), 0, -9)) * .6, 1.1), 0, .2)


@son("frappe_sol", 3, "ogg", target=-12, gain=3, pitch=.03, prio=88, voices=2, reach="tres_fort")
def _(i):
    a = one("9/cannon-hit", "*", 0, 2.4, R(i, .8, .7, .9))
    r = one("9/breaking-rock", "*", 0, .5, U(.6, .75))
    h = one("12/37-hits", R(i, "hit37*", "hit21*", "hit25*"), 0, .8, .62)
    d = rubble(1.9, 30, (.5, 1.1))
    x = mix((h, 0, 0), (r, 0, -3), (thump(85, 26, 1.3, .36, .05), 0, 2), (lp(a, 2600), .01, -5), (d, .15, -9))
    return dsp.reverb_mono(drive(x * .75, 1.9), BIG, -14)


@son("parade", 4, target=-18, gain=-1, prio=60)
def _(i):
    s = one("9/10-impactshield", "impact.*", R(i, 0, 3, 6, 8), .6, U(.85, 1))
    f = one("12/37-hits", "hit[01][0-9]*", 11 + i, .25, .8)
    return mix((shape(s, .04, .16, .45), 0, 1), (shape(f, .02, .08), 0, -4), (snap(), 0, -10), (thump(150, 70, .2, .035), 0, -6), (one("k/impact", "impactPlate_medium*", i, .3, .9), 0, -6))


@son("parade_parfaite", 2, "ogg", target=-16, gain=1, prio=75)
def _(i):
    a = one("11/metal-clang-sounds", "*", R(i, 2, 7), 1.2, R(i, .8, .9))
    r = dsp.modal(np.array([640, 1010, 1688, 2540, 3630]) * R(i, 1, 1.09), [.7, .6, .45, .3, .2], [1, .8, .6, .4, .25], 1.6)
    return dsp.reverb_mono(mix((a, 0, 0), (r, 0, -9), (thump(170, 60, .4, .08), 0, -2), (snap(), 0, -8)), STREET, -14)


@son("esquive", 4, target=-21, gain=-3, prio=45)
def _(i):
    cl = one("10/202-more", "Cloth_0*", i, .5, U(.9, 1.1))
    w = one("k/rpg", "cloth*", i + 1, .4, .9)
    return mix((swing(.34, 180, U(620, 860), .4), 0, 0), (cl, .02, -4), (w, .05, -8), (scuff(.2, 900, 4500, .06, .05), .09, -18))


@son("chute_corps", 4, target=-17, gain=0, prio=55)
def _(i):
    a = one("12/37-hits", "hit*", 24 + i * 3, .5, U(.65, .8))
    b = one("10/75-cc0", "bfh1_hit_*", R(i, 2, 5, 8, 11), .4, .75)
    k = one("k/impact", "impactSoft_heavy*", i, .4, .8)
    t2 = U(.09, .16)
    return mix((shape(a, .05, .16), 0, 2), (shape(b, .04, .12), 0, -3), (k, 0, -6), (thump(90, 42, .35, .07), 0, -4), (one("12/37-hits", "hit*", 25 + i * 3, .4, .85), t2, -6), (one("10/202-more", "Cloth_0*", i, .4), .03, -14))


# ---------------------------------------------------------------- voix
def voice(x, body=2.0):
    """Nettoie une voix : passe-haut, présence, compression, bouche close en fin."""
    x = hp(x, 95)
    x = dsp.compress(x / (np.abs(x).max() + 1e-9), -20, 2.6, .003, .08)
    x = peq(peq(x, 240, body, .8), 3200, 2, .8)
    return dsp.trim_tail(dsp.trim_head(x, -17, .012), -34)


@son("voix_effort_h", 6, target=-19, gain=-5, pitch=.035, prio=52, voices=2, gap=.12)
def _(i):
    p = R(i, ("11/male-grunt", "3grunt1*"), ("12/15-vocal", "*-11*"), ("11/male-grunt", "3grunt3*"), ("12/15-vocal", "*-01*"), ("11/male-grunt", "3grunt5*"), ("12/15-vocal", "*-08*"))
    return voice(S(*p), 2.5)[: n_(.62)]


@son("voix_effort_f", 4, target=-19, gain=-5, pitch=.035, prio=52, voices=2, gap=.12)
def _(i):
    return voice(take("8/female-hurt", "*", R(i, 2, 4, 1, 6), .62, 0, 1.03, .1, .35, .02), 0)


@son("voix_douleur_h", 6, target=-18, gain=-5, pitch=.035, prio=56, voices=3, gap=.15)
def _(i):
    p = R(i, ("12/15-vocal", "*-04*"), ("9/pain-sounds", "*Track 2*"), ("12/15-vocal", "*-06*"), ("12/15-vocal", "*-13*"), ("9/pain-sounds", "*Track 4*"), ("12/15-vocal", "*-15*"))
    return voice(S(*p), 1.5)[: n_(.85)]


@son("voix_douleur_f", 4, target=-18, gain=-5, pitch=.035, prio=56, voices=3, gap=.15)
def _(i):
    return voice(take("8/female-hurt", "*", R(i, 0, 3, 5, 7), .85, 0, .98, .1, .35, .02), 0)


@son("voix_mort_h", 3, "ogg", target=-18, gain=-2, prio=58, voices=2, gap=.3)
def _(i):
    p = R(i, ("12/15-vocal", "*-10*"), ("12/15-vocal", "*-05*"), ("11/5-hit", "die1.ogg"))
    x = voice(S(*p), 2)
    return dsp.reverb_mono(resample(x, R(i, .93, .9, .97)), STREET, -24)


@son("voix_mort_f", 2, "ogg", target=-18, gain=-2, prio=58, voices=2, gap=.3)
def _(i):
    x = take("8/female-hurt", "*", R(i, 5, 7), 1.3, 0, R(i, .9, .93), .1, .35, .02)
    return dsp.reverb_mono(voice(x, 0), STREET, -24)


@son("cri_peur_h", 2, "ogg", target=-17, gain=-2, reach="fort", prio=50, voices=2, gap=.4)
def _(i):
    x = S("11/male-grunt", R(i, "3yell14*", "2yell11*"))
    return dsp.reverb_mono(voice(x, 0), STREET, -17)


@son("cri_peur_f", 3, "ogg", target=-17, gain=-2, reach="fort", prio=50, voices=2, gap=.4)
def _(i):
    x = [lambda: S("8/female-scream-1"), lambda: S("8/female-exasp"), lambda: resample(S("8/female-scream-1"), 1.12)][i]()
    return dsp.reverb_mono(lp(voice(x, 0), 7000, 1), STREET, -16)


# ---------------------------------------------------------------- vol et étoffe
def servo(sec, f0, f1):
    """Petit moteur : fondamentale qui glisse, denture, souffle d'engrenage."""
    n = n_(sec)
    t = np.linspace(0, 1, n)
    f = f0 + (f1 - f0) * (t * t * (3 - 2 * t))
    ph = 2 * np.pi * np.cumsum(f) / dsp.SR
    x = np.sin(ph) + .5 * np.sin(2 * ph + .4) + .35 * np.sin(5 * ph) + .22 * np.sin(11 * ph)
    x = x * (1 + .3 * np.sin(ph / 3)) + bp(noise(sec), 1800, 6000) * .5
    return x * np.clip(np.minimum(t / .08, (1 - t) / .2), 0, 1) * .4


@son("decollage", 3, "ogg", target=-13, gain=2, pitch=.03, reach="fort", prio=82, voices=2)
def _(i):
    c = one("9/25-cc0-bang", "cannon_0*", i + 1, 1.2, .8)
    rush = dsp.sweep_filter(pink(1.7, -.5), env([(0, 2600), (.12, 3800), (1.7, 260)]), .8) * env([(0, 0), (.02, 1), (.25, .75), (1.7, 0)]) ** 1.6
    air = dsp.sweep_filter(noise(1.5), env([(0, 900), (.5, 2600), (1.5, 700)]), 2.2, "band") * env([(0, 0), (.1, 1), (1.5, 0)]) ** 2
    dust = rubble(.8, 26, (1, 1.9))
    cl = one("10/202-more", "Cloth_0*", i, .5, .8)
    x = mix((thump(120, 34, 1.0, .24, .05), 0, 2), (lp(c, 2200), 0, -3), (rush, 0, -3), (air, .03, -9), (dust, .06, -17), (cl, .02, -10))
    return dsp.reverb_mono(drive(x * .7, 1.7), STREET, -15)


@son("vol_acceleration", 3, "ogg", target=-16, gain=0, pitch=.04, reach="fort", prio=66, voices=2, head=False)
def _(i):
    d = 1.5
    t = t_(d)
    f = 180 + 2100 * np.exp(-((t - .55) / .33) ** 2)
    a = dsp.sweep_filter(pink(d, -.4), f, 1.2, "band") * env([(0, 0), (.45, 1), (.7, .8), (d, 0)]) ** 1.6
    b = dsp.sweep_filter(pink(d, -1), f * .3 + 60, .8) * env([(0, 0), (.5, 1), (d, 0)]) ** 1.4
    fl = one("9/large-wings", "*.flac", 0, .7, R(i, .8, .7, .95))
    return mix((a, 0, 0), (b, 0, -2), (thump(95, 38, .7, .2, .05), .42, -5), (fl, .3, -9))


@son("vol_freinage", 2, "ogg", target=-16, gain=0, reach="fort", prio=60, voices=2)
def _(i):
    d = 1.0
    a = dsp.sweep_filter(pink(d, -.5), env([(0, 2400), (.18, 1500), (d, 180)]), 1.0, "band") * env([(0, .1), (.05, 1), (.3, .5), (d, 0)]) ** 1.4
    cl = one("9/large-wings", "*.flac", 0, .6, R(i, 1.1, .9))
    return mix((a, 0, 0), (cl, .02, -2), (thump(80, 40, .5, .13), .03, -3), (one("10/202-more", "Cloth_0*", i, .5, .7), .05, -5))


@son("vol_frolement", 3, target=-17, gain=0, pitch=.08, prio=55, voices=2, gap=.15, head=False)
def _(i):
    d = R(i, .6, .5, .75)
    t = np.linspace(0, 1, n_(d))
    v = np.exp(-((t - .42) / .13) ** 2)
    f = 1500 - 1000 * signal.savgol_filter(np.clip((t - .3) / .25, 0, 1), 801, 2)
    return dsp.sweep_filter(pink(d, -.4), f, 1.1, "band") * v + dsp.sweep_filter(pink(d, -1), f * .25, .8) * v * .8


@son("mur_du_son", 2, "ogg", target=-10, gain=4, pitch=.02, vol=.5, reach="tres_fort", prio=98, voices=1, gap=.5)
def _(i):
    # Onde en N : saut de pression, détente, second saut. Deux claquements, puis la ville qui répond.
    gap = R(i, .085, .11)
    n = n_(gap)
    nw = np.concatenate([np.linspace(1, -1, n), np.zeros(n_(.05))])
    nw = nw + lp(nw, 120) * .8
    nw = np.concatenate([np.zeros(n_(.002)), nw])
    cr = hp(noise(.06), 900) * expdec(.06, .008, .0003)
    tail = S("9/rain-long", "*", 0, 21.3, 5.0)
    tail = lp(tail, 1500) * env([(0, 0), (.15, .8), (1.2, 1), (5, 0)])
    can = one("9/cannon-fire", "*", 0, 2.8, .8)
    x = mix((lp(nw, 5200, 1), 0, 2), (cr, .002, -5), (cr, gap + .002, -7), (thump(72, 24, 1.4, .42, .07), 0, 2), (thump(66, 24, 1.2, .35, .05), gap, 0), (shape(can, .1, .5), .004, -8), (tail, .25, -19))
    return dsp.reverb_mono(drive(x * .6, 1.2), BIG, -16)[: n_(4.2)]


@son("cape_claquement", 5, target=-24, gain=-6, pitch=.1, vol=2.5, reach="proche", prio=25, voices=3, gap=.05)
def _(i):
    a = one("10/202-more", "Cloth_0*", i + 1, .4, U(.8, 1.05))
    b = mix((one("12/37-hits", "hit[01][0-9]*", 12 + i, .16, 1.3), 0, -4), (one("10/202-more", "Cloth_0*", i, .16, 1.2), 0, 0))
    f = bp(noise(.3), 250, 2600, 1) * expdec(.3, .05, .004) * (1 + .7 * np.sin(2 * np.pi * U(24, 36) * t_(.3)))
    return hp(mix((a, 0, 0), (lp(b, 3800), .01, -9), (f, .01, -9)), 170)
