"""Transformation, pouvoirs de Noctis, attaques des boss, drones."""
import numpy as np

import dsp
from base import Q, R, S, U, one, rubble, son
from dsp import bp, db, drive, env, expdec, fade, grains, hp, loopify, lp, mix, modal, n_, noise, peq, pink, reverb_mono, sweep_filter, t_, thump, tone
from effets_corps import BIG, STREET, flesh, servo, shape, snap

HALL = dsp.ir_hall(1.8, 7000, 9, .006)


def arcs(sec, rate=40, dens=None, bright=1500, src=None):
    """Décharges électriques : vraies étincelles en grains, claquements secs à intervalles irréguliers."""
    s = src if src is not None else S("9/electricity", "spark.wav")
    s = hp(dsp.trim_head(s, -24), 300)
    out = np.zeros(n_(sec) + n_(.4))
    t = 0.0
    while t < sec:
        t += dsp.RNG.exponential(1 / rate)
        k = min(int(t * dsp.SR), n_(sec) - 1)
        if dens is not None and dsp.RNG.random() > dens[min(k, len(dens) - 1)]:
            continue
        g = dsp.resample(s[: n_(U(.02, .12))], U(.6, 1.8)) * db(U(-18, 0))
        g = fade(g, .0002, .01)
        a = min(k, len(out) - len(g))
        out[a:a + len(g)] += g
    return hp(out[: n_(sec)], bright * .3, 1)


def plasma(sec, f=(55, 110, 165), rough=23, loop=False):
    """Bourdon d'énergie : harmoniques graves battues par une modulation rapide, sans note reconnaissable."""
    t = t_(sec)
    q = (lambda v: Q(v, sec)) if loop else (lambda v: v)
    x = np.zeros(len(t))
    for i, v in enumerate(f):
        for d, a in ((0, 1), (.7, .8), (-1.1, .7)):
            x += a / (i + 1) ** .7 * np.sin(2 * np.pi * q(v + d) * t + U(0, 6.28))
    m = .6 + .4 * np.sin(2 * np.pi * q(rough) * t) * np.sin(2 * np.pi * q(rough * 1.618) * t + 1)
    return drive(x * m * .35, 2.2)


# ---------------------------------------------------------------- transformation
@son("transfo_impulsion", 1, "ogg", target=-13, gain=1, pitch=0, vol=0, prio=92, voices=1, reach="fort")
def _(i):
    # Inspiration inversée, puis battement de cœur mécanique et onde grave.
    rev = one("k/sci-fi", "lowFrequency_explosion_000*", 0, .7, 1)[::-1]
    a = .55
    heart = mix((thump(82, 34, 1.4, .4, .05), 0, 2), (thump(76, 38, .5, .12, .03), .27, -3))
    hum = plasma(1.9, (41, 82, 123), 17) * env([(0, 0), (.05, 1), (.6, .6), (1.9, 0)])
    met = modal([196, 293, 441, 587, 1175], [.9, .8, .6, .4, .2], [1, .7, .6, .4, .25], 1.6)
    air = sweep_filter(pink(1.6, -.5), env([(0, 3500), (.2, 1200), (1.6, 200)]), 1, "band") * env([(0, 0), (.01, 1), (.2, .5), (1.6, 0)])
    x = mix((rev, 0, -7), (heart, a, 0), (hum, a, -9), (met, a, -19), (air, a, -8), (arcs(1.0, 26, env([(0, 1), (1, 0)])), a + .02, -13), (snap(), a, -8))
    return reverb_mono(drive(x * .7, 1.5), HALL, -13)


@son("transfo_filaments_boucle", 1, "ogg", target=-22, gain=-2, loop=True, prio=80, voices=1, bus="Effets")
def _(i):
    d = 4.0
    # Des milliers de brins : clics granulaires minuscules, soie qui glisse, souffle de servo aigu.
    c = S("12/7-mechanical", "mechanical_clicks-03*")
    g1 = grains(hp(c, 1500), d + .8, 170, (.003, .014), (1.2, 3.2), (-20, 0))
    g2 = grains(hp(S("10/202-more", "Velcro_01*"), 900), d + .8, 60, (.02, .09), (.8, 1.6), (-16, 0))
    silk = bp(noise(d + .8), 2500, 9000, 1) * dsp.slow(d + .8, 14, .1, 1) ** 2
    n = loopify(mix((g1, 0, 0), (g2, 0, -5), (silk, 0, -25), dur=d + .8), .8)
    t = t_(d)
    w = np.zeros(n_(d))
    for f, m in ((311, 3), (466, 5), (622, 7), (1244, 11)):
        w += np.sin(2 * np.pi * Q(f, d) * t + 2.2 * np.sin(2 * np.pi * m / d * t)) * dsp.slow_loop(d, 13, 0, 1) ** 2
    return mix((n, 0, 0), (w * .05, 0, -9), (plasma(d, (55, 110), 9, True), 0, -21), dur=d)


@son("transfo_plaque", 6, target=-19, gain=-1, pitch=.05, vol=1.5, prio=74, voices=5, gap=.02)
def _(i):
    sv = servo(R(i, .055, .07, .045, .06, .05, .075), U(380, 520), U(700, 1000))
    at = len(sv) / dsp.SR * .86
    k = one("10/202-more", "Key_Lock_Door_*", R(i, 5, 11, 26, 30, 35, 50), .22, U(.75, .95), -14)
    p = one("k/impact", "impactPlate_medium*", i, .3, U(.8, 1.05))
    d = one("9/27-metal", "dull_metal_collision_0[1-9]*", i, .22, U(.9, 1.15))
    m = modal(np.array([720, 1180, 1930, 2870, 4100]) * U(.9, 1.1), [.07, .06, .04, .03, .02], [1, .8, .6, .4, .3], .3)
    return mix((sv, 0, -15), (k, at, -3), (shape(p, .02, .08), at + .004, -2), (d, at + .002, -5), (m, at, -17), (snap(), at, -9), (thump(170, 75, .14, .025), at, -4))


@son("transfo_casque", 1, "ogg", target=-16, gain=0, pitch=0, vol=0, prio=90, voices=1)
def _(i):
    sv = servo(.38, 260, 880)
    p = one("k/impact", "impactPlate_medium*", 2, .3, .8)
    lk = [one("10/202-more", "Key_Lock_Door_*", k, .2, .8, -14) for k in (5, 26, 35)]
    hiss = hp(one("12/steam", "*", 1, 1.0, 1.0), 900)
    seal = thump(120, 55, .3, .07)
    on = tone(env([(0, 330), (.5, 660)]), .5) * env([(0, 0), (.1, 1), (.5, 0)]) * .3
    x = mix((sv, 0, -12), (p, .33, 0), (lk[0], .335, -3), (seal, .335, -2), (lk[1], .45, -7), (lk[2], .55, -5), (hiss, .56, -11), (on, .62, -20), (snap(), .33, -8))
    return reverb_mono(x, dsp.ir_street(.4, 5000, 31), -16)


@son("transfo_complete", 1, "ogg", target=-14, gain=1, pitch=0, vol=0, prio=92, voices=1, reach="fort")
def _(i):
    a, b = one("k/impact", "impactPlate_heavy*", 0, .5, .7), one("9/27-metal", "dull_metal_collision_1[0-4]*", 1, .5, .55)
    up = plasma(1.8, (55, 110, 165, 220), 31) * env([(0, 0), (.35, 1), (.7, .7), (1.8, 0)])
    sh = sweep_filter(noise(1.4), env([(0, 700), (.35, 6500), (1.4, 1200)]), 1.4, "band") * env([(0, 0), (.3, 1), (1.4, 0)]) ** 2
    x = mix((shape(a, .06, .2), 0, 0), (b, .002, -4), (thump(100, 32, 1.2, .3, .04), 0, 2), (snap(), 0, -5), (up, .04, -8), (sh, .04, -14), (arcs(.9, 30, env([(0, .2), (.3, 1), (.9, 0)])), .1, -14))
    return reverb_mono(drive(x * .7, 1.4), HALL, -12)


@son("transfo_retour", 1, "ogg", target=-16, gain=0, pitch=0, vol=0, prio=88, voices=1)
def _(i):
    d = 1.9
    hiss = hp(one("12/steam", "*", 0, 1.4, .8), 500)
    dn = servo(.9, 780, 170)
    pl = [(shape(one("k/impact", "impactPlate_light*", k, .2, U(.9, 1.2)), .02, .06), .12 + .16 * k ** .92 + U(0, .02), -9 - k) for k in range(9)]
    lk = [(one("10/202-more", "Key_Lock_Door_*", 7 + 5 * k, .16, 1, -14), .1 + .19 * k, -10 - k) for k in range(7)]
    g = grains(hp(S("12/7-mechanical", "mechanical_clicks-03*"), 1500), d, 120, (.003, .015), (1, 2.8), (-20, 0), env([(0, .2), (.4, 1), (d, 0)]))
    x = mix((hiss, 0, -8), (dn, .05, -13), (g, 0, -7), (thump(70, 36, .8, .22), 1.45, -3), (plasma(.9, (55, 82), 13) * env([(0, 1), (.9, 0)]), .6, -15), *pl, *lk)
    return reverb_mono(x, HALL, -17)


@son("armure_servo", 4, target=-26, gain=-9, pitch=.08, vol=2, reach="proche", prio=18, voices=2, gap=.1)
def _(i):
    return mix((servo(U(.14, .24), U(260, 420), U(420, 760)), 0, 0), (one("k/impact", "impactPlate_light*", i, .12, 1.2), .12, -11))


# ---------------------------------------------------------------- solaire
@son("solaire_charge", 1, "ogg", target=-16, gain=0, prio=84, voices=1, head=False)
def _(i):
    d = 1.0
    e = env([(0, 0), (.85, 1), (.97, .9), (d, 0)]) ** 1.8
    f = env([(0, 180), (.9, 1500), (d, 1700)])
    w = sweep_filter(noise(d), f * 2.2, 2.5, "band") * e
    h = sum(np.sin(2 * np.pi * np.cumsum(env([(0, 42 * k), (.9, 74 * k), (d, 78 * k)])) / dsp.SR + k) / k ** .8 for k in (1, 2, 3, 5, 8, 13)) * e
    fl = lp(one("9/fire-staff", "*Staff 25-*", 0, d, 1), 3500) * e
    return mix((w, 0, -5), (drive(h * .3, 2), 0, -4), (fl, 0, -7), (arcs(d, 45, e), 0, -11))


@son("solaire_boucle", 1, "ogg", target=-17, gain=0, loop=True, prio=88, voices=2, reach="fort")
def _(i):
    d = 4.0
    # Un four : grondement de flamme réelle, bourdon de plasma, sifflement d'air ionisé, micro-crépitements.
    roar = S("9/fire-staff", "*Staff 25-*", 0, .6, d + 1)
    roar = dsp.compress(roar, -22, 3)
    hiss = bp(noise(d + 1), 3500, 9500, 1) * dsp.slow(d + 1, 26, .35, 1)
    crack = arcs(d + 1, 30, None, 2500)
    n = loopify(mix((peq(roar, 900, 4, .7), 0, 0), (hiss, 0, -25), (crack, 0, -15), dur=d + 1), 1.0)
    p = plasma(d, (49, 98, 147, 294), 27, True)
    t = t_(d)
    wh = np.sin(2 * np.pi * Q(1180, d) * t + 3 * np.sin(2 * np.pi * Q(5.5, d) * t)) * dsp.slow_loop(d, 17, .1, 1)
    return drive(mix((n, 0, 0), (p, 0, -7), (wh * .1, 0, -15), dur=d) * .6, 1.3)


@son("solaire_impact", 3, "ogg", target=-15, gain=0, prio=72, voices=3, gap=.08)
def _(i):
    f = one("9/fire-staff", "*Staff %s-*" % R(i, "6", "9", "20"), 0, 1.2, U(.85, 1))
    b = one("9/25-cc0-bang", "bang_0*", i * 3, .7, .8)
    sz = hp(noise(.9), 3000) * expdec(.9, .16, .003) * dsp.slow(.9, 60, .2, 1)
    x = mix((shape(f, .12, .4, .6), 0, 0), (lp(b, 3500), 0, -5), (thump(130, 42, .5, .1), 0, -2), (sz, .004, -19), (arcs(.6, 50, env([(0, 1), (.6, 0)])), .01, -10), (snap(), 0, -8))
    return reverb_mono(x, STREET, -18)


@son("solaire_brulure_boucle", 1, "ogg", target=-21, gain=-3, loop=True, prio=60, voices=2)
def _(i):
    d = 4.0
    a = S("9/fire-staff", "*Staff 24-*", 0, 1, d + 1)
    sizz = hp(noise(d + 1), 4000) * dsp.slow(d + 1, 40, 0, 1) ** 2
    pop = grains(hp(S("12/5-break", "impactcrunch02*"), 800), d + 1, 22, (.004, .03), (.9, 2.2), (-18, 0))
    return loopify(mix((a, 0, 0), (sizz, 0, -22), (pop, 0, -4), (arcs(d + 1, 14), 0, -15), dur=d + 1), 1.0)


@son("solaire_fin", 1, "ogg", target=-17, gain=-1, prio=80, voices=1)
def _(i):
    d = 1.2
    e = env([(0, 1), (.08, .7), (d, 0)]) ** 1.7
    f = env([(0, 5200), (.5, 900), (d, 200)])
    h = sum(np.sin(2 * np.pi * np.cumsum(env([(0, 74 * k), (d, 30 * k)])) / dsp.SR) / k ** .8 for k in (1, 2, 3, 5)) * e
    hiss = hp(one("12/steam", "*", 2, 1.1, 1), 1500)
    x = mix((sweep_filter(pink(d, -.3), f, 1) * e, 0, 0), (drive(h * .3, 2), 0, -6), (hiss, .05, -15), (one("9/fire-staff", "*Staff 7-*", 0, .8), 0, -4))
    return reverb_mono(x, STREET, -16)


# ---------------------------------------------------------------- onde
@son("onde_charge", 1, "ogg", target=-16, gain=0, prio=84, voices=1, head=False)
def _(i):
    d = .8
    e = env([(0, 0), (.7, 1), (.78, .2), (d, 0)]) ** 2
    # L'air aspiré : tout converge vers un silence de deux centièmes avant la détonation.
    a = sweep_filter(pink(d, -.4), env([(0, 300), (.72, 3400), (d, 3400)]), 1.6, "band") * e
    r = one("k/sci-fi", "lowFrequency_explosion_001*", 0, .75)[::-1]
    return mix((a, 0, 0), (r, .02, -4), (tone(env([(0, 34), (d, 66)]), d) * e, 0, -3), (rubble(.6, 30, (1.2, 2.2), env([(0, 0), (.6, 1)])), .1, -21))


@son("onde_detonation", 2, "ogg", target=-10, gain=3, pitch=.02, vol=.5, prio=95, voices=2, reach="tres_fort", gap=.1)
def _(i):
    c = one("9/cannon-fire", "*", 0, 2.6, R(i, .75, .85))
    b = one("12/37-hits", R(i, "hit37*", "hit21*"), 0, .8, .6)
    e = one("9/explosions-4", "explosion1_0*", 0, 2.5, .7)
    pr = sweep_filter(pink(1.2, -.5), env([(0, 6000), (.1, 2400), (1.2, 200)]), .8) * env([(0, 0), (.004, 1), (.12, .5), (1.2, 0)])
    x = mix((shape(b, .06, .25), 0, 3), (shape(c, .07, .55, .4), .002, 1), (shape(lp(e, 3000), .1, .7), .004, -5), (thump(95, 23, 1.8, .38, .06), 0, 1), (shape(pr, .06, .3), 0, 0), (snap(), 0, -3), (rubble(1.6, 26, (.6, 1.4)), .15, -13))
    return reverb_mono(drive(x * .5, 1.25), BIG, -14)


@son("onde_queue", 2, "ogg", target=-20, gain=0, pitch=.03, prio=60, voices=2, reach="tres_fort", head=False)
def _(i):
    r = S("9/rain-long", "*", 0, 22.0 + i * 4, 4.5)
    r = lp(r, 700) * env([(0, 0), (.5, 1), (4.5, 0)]) ** 1.5
    w = sweep_filter(pink(3.5, -1), env([(0, 1500), (3.5, 150)]), .8) * env([(0, 0), (.4, 1), (3.5, 0)]) ** 2
    return mix((r, 0, 0), (w, 0, -8), (hp(rubble(3, 9, (1, 2), env([(0, 1), (3, .1)])), 700), .1, -14))


# ---------------------------------------------------------------- métal
def groan(sec, f0, f1, seed_shift=0, rough=.5):
    """Plainte de tôle : frottement par à-coups (dent de scie irrégulière) à travers des résonances d'acier."""
    n = n_(sec)
    t = np.linspace(0, 1, n)
    f = (f0 + (f1 - f0) * t) * (1 + .12 * (dsp.slow(sec, 6, -1, 1)) + rough * .1 * dsp.slow(sec, 60, -1, 1))
    ph = np.cumsum(f) / dsp.SR
    ex = np.diff(np.floor(ph), prepend=0) * (0.6 + .4 * dsp.RNG.random(n)) + noise(sec) * .012
    out = np.zeros(n)
    for fr, q, a in ((187, 14, 1), (341, 18, .9), (522, 22, .8), (863, 26, .7), (1377, 30, .5), (2210, 30, .35), (3480, 26, .2)):
        fr *= 1 + seed_shift
        w = 2 * np.pi * fr / dsp.SR
        al = np.sin(w) / (2 * q)
        out += a * dsp.signal.lfilter([al / (1 + al), 0, -al / (1 + al)], [1, -2 * np.cos(w) / (1 + al), (1 - al) / (1 + al)], ex)
    out *= dsp.slow(sec, 9, .25, 1)
    return out / (np.abs(out).max() + 1e-9)


@son("metal_soulevement", 2, "ogg", target=-17, gain=0, prio=70, voices=2)
def _(i):
    d = 1.6
    g = groan(d, R(i, 38, 30), R(i, 72, 58), R(i, 0, -.15)) * env([(0, .3), (.4, 1), (d, 0)])
    mv = one("11/hit-sounds", R(i, "Moving Metal Hits 1*", "Moving Metal Hits.*"), 0, 1.6, .8)
    hum = plasma(d, (44, 88, 132), 11) * env([(0, 0), (.5, 1), (d, 0)])
    return reverb_mono(mix((g, 0, -2), (mv, 0, -5), (hum, 0, -8), (rubble(1.0, 14, (1, 1.8)), .1, -15), (thump(70, 36, .6, .15), 0, -4)), STREET, -18)


@son("metal_boucle", 1, "ogg", target=-23, gain=-3, loop=True, prio=60, voices=2)
def _(i):
    d = 5.0
    g = groan(d + 1, 26, 31, -.1, .8) * dsp.slow(d + 1, 1.5, .05, 1) ** 2
    r = grains(hp(S("9/27-metal", "metal_grit_02*"), 200), d + 1, 14, (.05, .25), (.6, 1.2), (-18, -4))
    n = loopify(mix((g, 0, -4), (r, 0, -7), dur=d + 1), 1)
    return mix((n, 0, 0), (plasma(d, (44, 88, 131), 7, True), 0, -5), dur=d)


@son("metal_grincement", 4, "ogg", target=-20, gain=-2, pitch=.07, prio=50, voices=3)
def _(i):
    d = R(i, 1.0, .7, 1.4, .85)
    g = groan(d, R(i, 55, 90, 34, 120), R(i, 88, 60, 52, 70), R(i, 0, .2, -.2, .35)) * env([(0, .1), (.12, 1), (d * .7, .7), (d, 0)])
    m = one("9/27-metal", "metal_grit_0*", i, d, U(.6, .9))
    return reverb_mono(mix((g, 0, 0), (m, 0, -8)), STREET, -17)


@son("metal_lancer", 3, "ogg", target=-16, gain=0, prio=72, voices=2)
def _(i):
    d = .7
    sw = sweep_filter(pink(d, -.6), env([(0, 300), (.18, 1500), (d, 260)]), 1.2, "band") * env([(0, 0), (.14, 1), (.3, .6), (d, 0)]) ** 1.5
    a = one("9/27-metal", "wobble_0[3-9]*", i, .7, U(.6, .75))
    return reverb_mono(mix((sw, 0, 0), (a, .02, -7), (thump(95, 38, .5, .12), 0, -1), (plasma(.5, (55, 110), 19) * env([(0, 1), (.5, 0)]), 0, -11)), STREET, -18)


@son("metal_choc", 4, "ogg", target=-13, gain=1, prio=80, voices=3, reach="fort")
def _(i):
    a = one("11/hit-sounds", R(i, "Metal Hit 1*", "Metal Hit 6*", "Harder Metal Hits.*", "Metal Hit 5*"), 0, .8, U(.65, .8))
    b = one("9/27-metal", "dull_metal_collision_1*", i, 1.0, .6)
    c = one("11/crash", "*", 0, .58, U(.65, .85))
    fl = [(one("10/75-cc0", "bfh1_metal_falling_0*", i + k, .8, U(.6, .9)), .22 + .19 * k, -14 - 3 * k) for k in range(3)]
    x = mix((shape(a, .06, .22), 0, 2), (shape(b, .08, .3), .002, -2), (shape(c, .05, .2), 0, 0), (thump(95, 34, .8, .18), 0, 1), (snap(), 0, -6), *fl)
    return reverb_mono(drive(x * .65, 1.5), STREET, -14)


# ---------------------------------------------------------------- arcane
GLASS = [523, 787, 1046, 1311, 1567, 2093, 3140]


@son("arcane_ouverture", 1, "ogg", target=-17, gain=0, prio=76, voices=1)
def _(i):
    d = 1.3
    b = sum(np.sin(2 * np.pi * f * t_(d) * 1.0 + 2 * np.sin(2 * np.pi * (3 + k) * t_(d))) * env([(0, 0), (.05 + .03 * k, 1), (d, 0)]) ** 1.5 / (k + 1.2) for k, f in enumerate(GLASS[:6]))
    w = sweep_filter(noise(d), env([(0, 400), (.18, 5200), (d, 1200)]), 2.2, "band") * env([(0, 0), (.1, 1), (d, 0)]) ** 2
    ice = grains(hp(S("11/ice-break", "LedasLuzta4*"), 2000), .9, 60, (.01, .05), (.8, 1.7), (-16, 0), env([(0, 1), (.9, 0)]))
    return reverb_mono(mix((b * .25, 0, -7), (w, 0, -4), (ice, .02, -12), (thump(120, 48, .5, .12), .02, -1), (plasma(.9, (65, 130), 21) * env([(0, 0), (.1, 1), (.9, 0)]), 0, -9)), HALL, -12)


@son("arcane_boucle", 1, "ogg", target=-24, gain=-3, loop=True, prio=60, voices=2)
def _(i):
    d = 6.0
    t = t_(d)
    x = np.zeros(n_(d))
    for k, f in enumerate((131, 196.5, 262, 393, 524, 787)):
        for dt in (-.5, 0, .67):
            x += np.sin(2 * np.pi * Q(f + dt, d) * t + U(0, 6)) * dsp.slow_loop(d, 7 + k, .2, 1) / (k + 1) ** .8
    sh = loopify(bp(noise(d + 1), 2800, 7000, 1) * dsp.slow(d + 1, 9, .05, 1) ** 2, 1)
    return mix((x * .2, 0, 0), (sh, 0, -21), (plasma(d, (65.5, 131), 5, True), 0, -11), dur=d)


@son("arcane_impact", 3, "ogg", target=-16, gain=0, prio=72, voices=3)
def _(i):
    m = modal(np.array(GLASS) * R(i, 1, .89, 1.12), [.5, .4, .35, .3, .2, .15, .1], [1, .8, .7, .5, .4, .3, .2], 1.0)
    h = flesh(i, -2, False, 1.1)
    x = mix((h, 0, -2), (m, 0, -11), (one("9/10-impactshield", "impact.*", i * 2, .6, .8), 0, -4), (sweep_filter(noise(.4), env([(0, 6000), (.4, 600)]), 1.2, "band") * expdec(.4, .07), 0, -8))
    return reverb_mono(x, HALL, -14)


@son("arcane_parade", 3, "ogg", target=-15, gain=0, prio=76, voices=3)
def _(i):
    s = one("9/10-impactshield", "impact.*", R(i, 9, 2, 5), .8, U(.7, .8))
    m = modal(np.array(GLASS) * R(i, .75, .8, .7), [.8, .6, .5, .35, .25, .2, .1], [1, .9, .7, .5, .4, .3, .2], 1.3)
    x = mix((shape(s, .06, .25, .5), 0, 0), (m, 0, -10), (thump(110, 40, .6, .14), 0, 1), (snap(), 0, -6), (arcs(.4, 40, env([(0, 1), (.4, 0)])), 0, -13))
    return reverb_mono(x, HALL, -13)


@son("arcane_fermeture", 1, "ogg", target=-20, gain=-2, prio=60, voices=1)
def _(i):
    d = .9
    w = sweep_filter(noise(d), env([(0, 3800), (d, 300)]), 2, "band") * env([(0, .6), (.1, 1), (d, 0)]) ** 2
    b = sum(np.sin(2 * np.pi * np.cumsum(env([(0, f), (d, f * .8)])) / dsp.SR) / (k + 1) for k, f in enumerate(GLASS[:4])) * env([(0, 1), (d, 0)]) ** 2
    return reverb_mono(mix((w, 0, 0), (b * .2, 0, -8), (thump(90, 40, .4, .1), 0, -6)), HALL, -14)


# ---------------------------------------------------------------- éveil et jauge
@son("eveil", 1, "ogg", target=-11, gain=3, pitch=0, vol=0, prio=99, voices=1, reach="tres_fort", head=False)
def _(i):
    a = 1.15
    ch = one("k/sci-fi", "lowFrequency_explosion_000*", 0, 1.15, 1)[::-1]
    rise = sweep_filter(pink(a, -.4), env([(0, 200), (a, 5200)]), 1.4, "band") * env([(0, 0), (a - .03, 1), (a, 0)]) ** 2
    boom = one("9/cannon-fire", "*", 0, 3, .65)
    th = S("9/rain-long", "*", 0, 21.3, 5) * env([(0, 1), (5, 0)])
    cho = sum(sweep_filter(dsp.signal.sawtooth(2 * np.pi * f * (1 + .003 * U(-1, 1)) * t_(3.2) + U(0, 6)), 900, .8) for f in (73.4, 110, 146.8, 220, 293.7)) * env([(0, 0), (.05, 1), (3.2, 0)]) ** 1.4
    x = mix((ch, 0, -5), (rise, 0, -4), (arcs(a, 50, env([(0, 0), (a, 1)])), 0, -11), (boom, a, 0), (thump(90, 24, 2.4, .7, .07), a, 4), (snap(), a, -2), (lp(th, 4000), a + .02, -4), (cho * .2, a, -9),
            (arcs(1.8, 40, env([(0, 1), (1.8, 0)])), a, -9), (one("9/fire-staff", "*Staff 5-*", 0, 3), a, -9))
    return reverb_mono(drive(x * .65, 1.6), BIG, -14)


@son("eveil_boucle", 1, "ogg", target=-23, gain=-3, loop=True, prio=70, voices=1)
def _(i):
    d = 6.0
    n = loopify(mix((arcs(d + 1, 16), 0, -4), (S("9/fire-staff", "*Staff 24-*", 0, 1, d + 1), 0, -8), (bp(noise(d + 1), 300, 1200, 1) * dsp.slow(d + 1, 5, .1, 1), 0, -20), dur=d + 1), 1)
    return mix((n, 0, 0), (plasma(d, (36.7, 73.4, 110, 146.8), 6.5, True), 0, -4), dur=d)


@son("eveil_fin", 1, "ogg", target=-15, gain=0, prio=85, voices=1)
def _(i):
    d = 2.0
    e = env([(0, 1), (.2, .6), (d, 0)]) ** 1.6
    h = sum(np.sin(2 * np.pi * np.cumsum(env([(0, 73.4 * k), (d, 27 * k)])) / dsp.SR) / k for k in (1, 2, 3, 4, 6)) * e
    return reverb_mono(mix((drive(h * .4, 2), 0, -2), (sweep_filter(pink(d, -.4), env([(0, 4000), (d, 150)]), 1) * e, 0, -2), (arcs(1.2, 26, env([(0, 1), (1.2, 0)])), 0, -10), (thump(80, 30, 1, .25), 0, 0)), BIG, -15)


@son("energie_vide", 1, target=-22, gain=-4, prio=60, voices=1, gap=.4, bus="Interface")
def _(i):
    h = lambda f: np.sin(2 * np.pi * f * t_(.13)) * expdec(.13, .035, .004)
    return mix((h(196), 0, 0), (h(165), .11, 0), (servo(.2, 300, 140), 0, -10))


@son("energie_pleine", 1, "ogg", target=-22, gain=-4, prio=60, voices=1, bus="Interface")
def _(i):
    x = sum(np.sin(2 * np.pi * f * t_(.8)) * expdec(.8, .22, .03) * db(-3 * k) for k, f in enumerate((294, 440, 587)))
    return reverb_mono(mix((x, 0, 0), (plasma(.5, (73, 147), 21) * env([(0, 0), (.2, 1), (.5, 0)]), 0, -6)), HALL, -12)


# ---------------------------------------------------------------- feu
@son("feu_boucle", 1, "ogg", target=-22, gain=-1, loop=True, prio=45, voices=4)
def _(i):
    d = 9.0
    a = S("9/fire-staff", "*Staff 22-*", 0, 1, d + 1)
    b = S("11/fire-crackling", "fire-1_0*")
    b = np.tile(b, 4)[: n_(d + 1)]
    c = S("9/fire-staff", "*Staff 24-*", 0, 1, d + 1)
    pop = grains(hp(S("9/fireplace", "*", 0, 2, 20), 500), d + 1, 12, (.01, .06), (.8, 1.4), (-10, 6))
    return loopify(mix((a, 0, 0), (hp(b, 300), 0, -6), (c, 0, -11), (pop, 0, -4), dur=d + 1), 1)


@son("feu_jet_boucle", 1, "ogg", target=-16, gain=1, loop=True, prio=80, voices=2, reach="fort")
def _(i):
    d = 5.0
    a = dsp.compress(S("9/fire-staff", "*Staff 25-*", 0, 1, d + 1), -20, 3)
    r = lp(S("4/rocket-engine", "*", 0, .2, d + .6), 1200)
    r = dsp.pad(r, n_(d + 1))
    h = bp(noise(d + 1), 1800, 7000, 1) * dsp.slow(d + 1, 18, .3, 1)
    return drive(loopify(mix((a, 0, 0), (r, 0, -9), (h, 0, -20), dur=d + 1), 1) * .7, 1.2)


@son("feu_boule", 3, "ogg", target=-16, gain=0, prio=70, voices=3)
def _(i):
    a = one("9/fire-staff", "*Staff %s-*" % R(i, "1", "3", "17"), 0, 1.4, U(.85, 1))
    b = one("11/fireball", "*", 0, 1.5, U(.9, 1.15), -20)
    return reverb_mono(mix((a, 0, 0), (b, 0, -5), (thump(110, 44, .5, .12), 0, -3)), STREET, -20)


@son("feu_impact", 3, "ogg", target=-14, gain=1, prio=76, voices=3, reach="fort")
def _(i):
    a = one("9/fire-staff", "*Staff %s-*" % R(i, "8", "11", "6"), 0, 1.5, U(.7, .85))
    e = one("9/explosions-4", "explosion3*", 0, 1.6, U(.75, .95))
    p = grains(hp(S("9/fire-staff", "*Staff 23-*"), 600), 1.2, 30, (.01, .05), (.8, 1.5), (-12, 0), env([(0, 1), (1.2, 0)]))
    return reverb_mono(drive(mix((a, 0, 0), (e, 0, -3), (thump(100, 34, .8, .2), 0, 1), (p, .1, -12), (snap(), 0, -8)) * .7, 1.4), STREET, -16)


@son("feu_nova", 1, "ogg", target=-11, gain=3, pitch=.02, prio=94, voices=1, reach="tres_fort")
def _(i):
    a = one("9/fire-staff", "*Staff 2-*", 0, 2.6, .7)
    e = one("11/chunky", "*", 0, 4, .8)
    f = one("9/fire-staff", "*Staff 18-*", 0, 3.6, .8)
    return reverb_mono(drive(mix((a, 0, 0), (e, 0, 0), (f, .1, -5), (thump(85, 25, 1.8, .5, .06), 0, 3), (snap(), 0, -5)) * .65, 1.5), BIG, -15)


@son("feu_pluie", 2, "ogg", target=-16, gain=0, prio=66, voices=3, reach="fort", head=False)
def _(i):
    d = 1.3
    t = np.linspace(0, 1, n_(d))
    a = sweep_filter(pink(d, -.5), 2600 - 1900 * t, 1.6, "band") * t ** 1.5 * np.clip((1 - t) / .06, 0, 1)
    f = S("9/fire-staff", "*Staff 4-*", 0, .5 + i, d) * t
    wh = tone(env([(0, R(i, 1050, 900)), (d, 420)]), d) * t ** 2 * np.clip((1 - t) / .06, 0, 1)
    return mix((a, 0, 0), (f, 0, -3), (lp(wh, 2500), 0, -17))


# ---------------------------------------------------------------- glace
def frost(sec, rate=70, dens=None, p=(.8, 1.8)):
    return grains(hp(S("11/ice-break", "LedasLuzta5*"), 900), sec, rate, (.008, .05), p, (-18, 0), dens)


@son("glace_souffle_boucle", 1, "ogg", target=-18, gain=0, loop=True, prio=80, voices=2, reach="fort")
def _(i):
    d = 5.0
    w = sweep_filter(pink(d + 1, -.3), dsp.slow(d + 1, 3, 900, 2600), 1.6, "band")
    s = S("3/compressed", "*Leak.ogg")
    s = hp(np.tile(s, 4)[: n_(d + 1)], 2500)
    wind = S("11/wind", "Wind2.ogg")
    wind = np.tile(dsp.loopify(wind[n_(1): n_(5.6)], 1), 3)[: n_(d + 1)]
    return loopify(mix((w, 0, 0), (s, 0, -13), (wind, 0, -6), (frost(d + 1, 45), 0, -5), dur=d + 1), 1)


@son("glace_blizzard_boucle", 1, "ogg", target=-18, gain=0, loop=True, prio=75, voices=1, reach="tres_fort")
def _(i):
    d = 10.0
    a = sweep_filter(pink(d + 1.5, -.6), dsp.slow(d + 1.5, .9, 350, 1500), 3.0, "band")
    b = sweep_filter(pink(d + 1.5, -.6), dsp.slow(d + 1.5, .7, 700, 2600), 4.5, "band")
    c = S("9/mild-wind", "*", 0, 20, d + 1.5)
    return loopify(mix((a, 0, 0), (b, 0, -7), (lp(c, 900), 0, -6), (frost(d + 1.5, 14), 0, -14), dur=d + 1.5), 1.5)


@son("glace_pic", 4, "ogg", target=-15, gain=0, prio=72, voices=4)
def _(i):
    a = one("11/ice-break", "LedasLuzta%s*" % R(i, "33", "5", "4", "2"), 0, .8, U(.65, .85), -20)
    r = one("9/breaking-rock", "*", 0, .4, U(.8, 1))
    gr = groan(.35, 120, 300, .5) * env([(0, .3), (.3, 1), (.35, 0)])
    x = mix((gr, 0, -15), (frost(.3, 120, env([(0, .2), (.3, 1)])), 0, -10), (shape(r, .05, .2), .12, -2), (a, .12, 0), (thump(110, 40, .5, .11), .12, 0), (snap(), .12, -6))
    return reverb_mono(x, STREET, -17)


@son("glace_mur", 2, "ogg", target=-14, gain=1, prio=80, voices=1, reach="fort")
def _(i):
    d = 1.8
    fz = frost(d, 150, env([(0, .2), (1.1, 1), (1.5, .3), (d, 0)]), (.5, 1.5))
    cr = rubble(d, 34, (.6, 1.2), env([(0, .3), (1.1, 1), (d, 0)]), ("11/ice-break", "*"))
    s = S("9/moving-boulder", "move*")
    s = np.tile(s, 4)[: n_(1.3)] * env([(0, 0), (.2, 1), (1.3, 0)])
    return reverb_mono(mix((fz, 0, -4), (cr, 0, 0), (s, 0, -4), (thump(75, 32, .9, .25), 1.12, 1), (groan(1.2, 60, 140, .3), 0, -15)), STREET, -15)


@son("glace_bris", 4, "ogg", target=-16, gain=0, prio=66, voices=4)
def _(i):
    a = one("11/ice-break", "*", i, 1.2, U(.8, 1), -22)
    b = one("12/ice-spells", "coldsnap*", 0, 1.6, U(.9, 1.1), -14)
    g = one("10/75-cc0", "bfh1_glass_breaking_0*", i, .7, .75)
    return reverb_mono(mix((a, 0, 0), (b, .02, -8), (g, 0, -5), (frost(.9, 60, env([(0, 1), (.9, 0)])), .08, -8), (thump(130, 55, .3, .06), 0, -5), (snap(), 0, -8)), STREET, -19)


@son("glace_impact", 3, target=-17, gain=0, prio=70, voices=3)
def _(i):
    a = one("11/ice-break", "LedasLuzta%s*" % R(i, "5", "2", "33"), 0, .5, .9, -18)
    return mix((shape(a, .06, .2, .6), 0, 0), (flesh(i, -4, False), 0, -5), (frost(.5, 80, env([(0, 1), (.5, 0)])), .02, -8), (snap(), 0, -7))


# ---------------------------------------------------------------- drones, électricité, séisme
@son("drone_boucle", 1, "ogg", target=-21, gain=-1, loop=True, prio=55, voices=4)
def _(i):
    d = 4.0
    t = t_(d)
    x = np.zeros(n_(d))
    for k, f in enumerate((176, 181.5, 188.25, 193.75)):  # quatre rotors légèrement désaccordés
        ph = 2 * np.pi * Q(f, d) * t + .35 * np.sin(2 * np.pi * Q(1 + k * .75, d) * t)
        for h in range(1, 14):
            x += np.sin(h * ph + k * h) / h ** .85 * (1.4 if h in (2, 4) else 1)
    air = loopify(bp(noise(d + 1), 1500, 7500, 1), 1) * (1 + .5 * np.sin(2 * np.pi * Q(188, d) * t))
    x = lp(hp(x, 140), 5500, 1)
    return mix((x * .1, 0, 0), (air, 0, -23), dur=d)


@son("drone_tir", 4, target=-18, gain=0, pitch=.05, prio=60, voices=4)
def _(i):
    d = .4
    f = 210 + 2400 * np.exp(-t_(d) / .025)
    z = drive(np.sin(2 * np.pi * np.cumsum(f) / dsp.SR), 3) * expdec(d, .06)
    a = one("9/electricity", "spark.wav", 0, .2, U(.8, 1.2), -20)
    g = one("9/25-cc0-bang", "shot_0*", i, .3, 1.1)
    return mix((z, 0, -5), (a, 0, -2), (shape(g, .03, .1), 0, 0), (thump(160, 60, .2, .04), 0, -3), (hp(noise(.3), 2500) * expdec(.3, .05), 0, -17))


@son("drone_alerte", 1, "ogg", target=-20, gain=-2, prio=60, voices=2, gap=.3)
def _(i):
    b = lambda f, s: fade(np.sign(np.sin(2 * np.pi * f * t_(s))) * .5 + np.sin(2 * np.pi * f * 2 * t_(s)) * .3, .003, .012)
    x = mix((b(880, .07), 0, 0), (b(880, .07), .11, 0), (b(1174, .14), .22, 0))
    return reverb_mono(bp(x, 500, 4500), STREET, -16)


@son("drone_destruction", 2, "ogg", target=-14, gain=1, prio=76, voices=2, reach="fort")
def _(i):
    e = one("8/mechanical-exp", "*", 0, 1.3, R(i, .9, 1.05))
    dn = drive(np.sin(2 * np.pi * np.cumsum(env([(0, 420), (.7, 60)])) / dsp.SR), 3) * env([(0, 1), (.7, 0)])
    fl = [(one("10/75-cc0", "bfh1_metal_falling_0*", i + k, .8, U(.9, 1.3)), .35 + .2 * k, -7 - 3 * k) for k in range(3)]
    return reverb_mono(mix((e, 0, 0), (dn, 0, -11), (arcs(.8, 45, env([(0, 1), (.8, 0)])), 0, -5), (thump(110, 40, .6, .14), 0, 0), *fl), STREET, -15)


@son("decharge", 4, "ogg", target=-18, gain=3, pitch=.06, prio=70, voices=3)
def _(i):
    d = .7
    s = one("9/electricity", "spark.wav", 0, .3, U(.55, .8), -20)
    a = arcs(d, 90, env([(0, 1), (.15, .6), (d, 0)]), 900)
    bz = S("9/electric-buzz", "*", 0, U(0, .3), d) * env([(0, 1), (.2, .5), (d, 0)])
    c = hp(noise(.08), 700) * expdec(.08, .012, .0002)
    return reverb_mono(mix((s, 0, 0), (c, 0, 2), (a, .004, -2), (bz, 0, -7), (thump(140, 45, .4, .08), 0, -2)), STREET, -17)


@son("decharge_boucle", 1, "ogg", target=-20, gain=-1, loop=True, prio=62, voices=2)
def _(i):
    d = 5.0
    t = t_(d)
    n = loopify(mix((arcs(d + 1, 34), 0, 0), (np.tile(S("9/electric-buzz", "*"), 7)[: n_(d + 1)], 0, -9), dur=d + 1), 1)
    hum = sum(np.sin(2 * np.pi * 100 * h * t) / h for h in (1, 2, 3, 5, 7))  # transformateur, 100 Hz
    return mix((n, 0, 0), (hum * .15, 0, -7), dur=d)


@son("impulsion_charge", 1, "ogg", target=-17, gain=0, prio=78, voices=1, head=False)
def _(i):
    d = 1.4
    e = env([(0, .05), (1.3, 1), (d, 0)]) ** 1.6
    x = sum(np.sin(2 * np.pi * np.cumsum(env([(0, 60 * k), (d, 240 * k)])) / dsp.SR) / k for k in (1, 2, 3, 4, 7)) * e
    return mix((drive(x * .4, 2.5), 0, -5), (arcs(d, 60, e), 0, -3), (sweep_filter(noise(d), env([(0, 800), (d, 7000)]), 3, "band") * e, 0, -8))


@son("impulsion", 1, "ogg", target=-12, gain=2, prio=90, voices=1, reach="tres_fort")
def _(i):
    d = 2.2
    dn = sum(np.sin(2 * np.pi * np.cumsum(40 * k + 320 * k * np.exp(-t_(d) / .09)) / dsp.SR) / k for k in (1, 2, 3)) * expdec(d, .45)
    x = mix((one("9/cannon-fire", "*", 0, 2, 1), 0, -1), (drive(dn * .5, 2), 0, -1), (arcs(1.4, 80, env([(0, 1), (1.4, 0)])), 0, -3), (thump(100, 26, 1.4, .38), 0, 3), (snap(), 0, -3), (sweep_filter(noise(1.2), env([(0, 9000), (1.2, 300)]), 1.5, "band") * expdec(1.2, .2), 0, -6))
    return reverb_mono(drive(x * .65, 1.5), BIG, -15)


@son("seisme", 1, "ogg", target=-12, gain=3, pitch=0, prio=92, voices=1, reach="tres_fort")
def _(i):
    a = S("11/earthquake", "shake*")
    b = one("9/cave-in", "*", 0, 4.1, .8)
    d = 5.2
    lo = lp(pink(d, -2), 60) * env([(0, 0), (.15, 1), (2.5, .8), (d, 0)])
    return reverb_mono(mix((lp(a, 2500), 0, 0), (b, .3, -3), (lo, 0, 0), (rubble(4.4, 24, (.4, 1.1)), .2, -4), (thump(70, 24, 1.6, .5), 0, 2), (groan(3.5, 18, 26, -.3), .4, -12)), BIG, -17)


@son("seisme_boucle", 1, "ogg", target=-17, gain=1, loop=True, prio=78, voices=1, reach="tres_fort")
def _(i):
    d = 7.0
    r = S("5/rumbling", "rumbling22*", 0, 3, d + 1.2)
    k = lp(S("9/cannon-hit", "*", 0, .3, 2.6), 3000)
    k = np.tile(dsp.loopify(k, .5), 5)[: n_(d + 1.2)]
    return loopify(mix((r, 0, -3), (k, 0, -7), (rubble(d, 18, (.4, 1.1), np.ones(n_(d + 1.2))), 0, -4), (lp(pink(d + 1.2, -2), 60) * dsp.slow(d + 1.2, 6, .4, 1), 0, 0), dur=d + 1.2), 1.2)


@son("alerte_attaque", 1, "ogg", target=-18, gain=0, pitch=0, prio=82, voices=2, gap=.25)
def _(i):
    d = .7
    r = one("k/impact", "impactBell_heavy*", 1, .7, .6)[::-1] * env([(0, 0), (.65, 1), (.7, 0)]) ** 2
    x = mix((r, 0, 0), (thump(88, 44, .45, .11), .62, 0), (modal([220, 331, 445, 671], [.35, .3, .2, .15], [1, .7, .5, .3], .7), .62, -11))
    return reverb_mono(x, HALL, -13)
