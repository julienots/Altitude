"""Boîte à outils de traitement du signal pour la bande son d'Altitude.

Tout est en flottants 64 bits, 44,1 kHz. Mono : tableau (n,), stéréo : (n, 2).
"""
import os
import subprocess
import wave

import numpy as np
from scipy import signal
from scipy.ndimage import maximum_filter1d, uniform_filter1d

SR = 44100
RNG = np.random.default_rng(20260)


def seed(text):
    """Graine reproductible par son : relancer la fabrication redonne le même fichier."""
    global RNG
    h = 2166136261
    for c in text.encode():
        h = ((h ^ c) * 16777619) & 0xFFFFFFFF
    RNG = np.random.default_rng(h)
    return RNG


# ---------------------------------------------------------------- fichiers
def load(path, mono=True, start=0.0, dur=None):
    cmd = ["ffmpeg", "-v", "error", "-nostdin"]
    if start:
        cmd += ["-ss", str(start)]
    cmd += ["-i", path]
    if dur:
        cmd += ["-t", str(dur)]
    cmd += ["-vn", "-f", "f32le", "-ar", str(SR), "-ac", "1" if mono else "2", "-"]
    raw = subprocess.run(cmd, stdout=subprocess.PIPE, check=True).stdout
    x = np.frombuffer(raw, "<f4").astype(np.float64)
    return x if mono else x.reshape(-1, 2)


def save_wav(path, x):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    x = np.clip(x, -1, 1)
    d = RNG.random(x.shape) - RNG.random(x.shape)
    tail = np.abs(x) > 0
    pcm = np.clip(np.round(x * 32767 + d * 0.5 * tail), -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1 if x.ndim == 1 else 2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def save_ogg(path, x, quality=4.0, ceil=-0.6):
    """Encode puis relit : Vorbis dépasse la crête d'origine, on resserre le limiteur d'autant et on recommence."""
    top = ceil
    src = x
    for _ in range(6):
        _encode(path, x, quality)
        over = peak_db(load(path, x.ndim == 1)) - ceil
        if over <= 0:
            return
        top -= over + 0.15
        n = len(src)
        # Trois tours pour que le raccord d'une boucle reçoive le même gain des deux côtés.
        x = limit(np.concatenate([src, src, src]), top)[n:2 * n]


def _encode(path, x, quality):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    ch = 1 if x.ndim == 1 else 2
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", "-",
                    "-c:a", "libvorbis", "-q:a", str(quality), "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", path],
                   input=np.clip(x, -1, 1).astype("<f4").tobytes(), check=True)


# ---------------------------------------------------------------- bases
def db(v):
    return 10.0 ** (v / 20.0)


def n_(sec):
    return int(round(sec * SR))


def t_(sec):
    return np.arange(n_(sec)) / SR


def mono(x):
    return x if x.ndim == 1 else x.mean(axis=1)


def stereo(x):
    return x if x.ndim == 2 else np.column_stack([x, x])


def pad(x, n):
    if len(x) >= n:
        return x[:n]
    z = np.zeros((n,) + x.shape[1:])
    z[:len(x)] = x
    return z


def mix(*parts, dur=None):
    """parts : (signal, départ en s, gain dB)."""
    end = max(n_(p[1]) + len(p[0]) for p in parts)
    if dur:
        end = n_(dur)
    st = any(p[0].ndim == 2 for p in parts)
    out = np.zeros((end, 2) if st else end)
    for x, at, g in parts:
        a = n_(at)
        x = stereo(x) if st else x
        m = min(len(x), end - a)
        if m > 0:
            out[a:a + m] += x[:m] * db(g)
    return out


def _axis(x, f):
    return f if x.ndim == 1 else f[:, None]


def fade(x, a=0.002, r=0.02):
    x = x.copy()
    na, nr = min(n_(a), len(x)), min(n_(r), len(x))
    if na > 1:
        x[:na] *= _axis(x, 0.5 - 0.5 * np.cos(np.pi * np.arange(na) / na))
    if nr > 1:
        x[-nr:] *= _axis(x, 0.5 + 0.5 * np.cos(np.pi * np.arange(1, nr + 1) / nr))
    return x


def env(points, sec=None, curve=1.0):
    """Enveloppe par segments [(t, v), …], interpolation adoucie."""
    p = np.array(points, float)
    t = t_(sec or p[-1, 0])
    return np.interp(t, p[:, 0], p[:, 1]) ** curve


def expdec(sec, tau, a=0.0008):
    t = t_(sec)
    return np.exp(-t / tau) * np.clip(t / max(a, 1e-5), 0, 1)


def noise(sec):
    return RNG.standard_normal(n_(sec))


def pink(sec, slope=-1.0):
    n = n_(sec)
    s = np.fft.rfft(RNG.standard_normal(n + 4096))
    f = np.maximum(np.arange(len(s)), 6.0)
    x = np.fft.irfft(s * f ** (slope / 2.0))[:n]
    return x / (x.std() + 1e-12)


def slow(sec, rate, lo=0.0, hi=1.0):
    """Variation aléatoire lente entre lo et hi (rate en Hz)."""
    k = max(4, int(sec * rate) + 4)
    pts = RNG.random(k)
    t = np.linspace(0, k - 3.001, n_(sec))
    i = t.astype(int)
    f = t - i
    f = f * f * (3 - 2 * f)
    return lo + (hi - lo) * (pts[i] * (1 - f) + pts[i + 1] * f)


def slow_loop(sec, count, lo=0.0, hi=1.0):
    """Variation lente périodique : se referme sur elle-même."""
    pts = RNG.random(count)
    t = np.arange(n_(sec)) / n_(sec) * count
    i = t.astype(int) % count
    f = t - np.floor(t)
    f = f * f * (3 - 2 * f)
    return lo + (hi - lo) * (pts[i] * (1 - f) + pts[(i + 1) % count] * f)


# ---------------------------------------------------------------- filtres
def lp(x, f, o=2):
    return signal.sosfilt(signal.butter(o, min(f, SR * 0.49), "low", fs=SR, output="sos"), x, axis=0)


def hp(x, f, o=2):
    return signal.sosfilt(signal.butter(o, f, "high", fs=SR, output="sos"), x, axis=0)


def bp(x, a, b, o=2):
    return signal.sosfilt(signal.butter(o, [a, min(b, SR * 0.49)], "band", fs=SR, output="sos"), x, axis=0)


def peq(x, f, g, q=0.9):
    """Cloche paramétrique."""
    a = 10 ** (g / 40)
    w = 2 * np.pi * f / SR
    al = np.sin(w) / (2 * q)
    b = np.array([1 + al * a, -2 * np.cos(w), 1 - al * a])
    c = np.array([1 + al / a, -2 * np.cos(w), 1 - al / a])
    return signal.lfilter(b / c[0], c / c[0], x, axis=0)


def shelf(x, f, g, high=True):
    a = 10 ** (g / 40)
    w = 2 * np.pi * f / SR
    s, c = np.sin(w), np.cos(w)
    al = s / np.sqrt(2)
    k = 1 if high else -1
    r = 2 * np.sqrt(a) * al
    b = np.array([a * ((a + 1) + k * (a - 1) * c + r), -k * 2 * a * ((a - 1) + k * (a + 1) * c), a * ((a + 1) + k * (a - 1) * c - r)])
    d = np.array([(a + 1) - k * (a - 1) * c + r, k * 2 * ((a - 1) - k * (a + 1) * c), (a + 1) - k * (a - 1) * c - r])
    return signal.lfilter(b / d[0], d / d[0], x, axis=0)


def sweep_filter(x, fc, q=1.0, kind="low"):
    """Filtre à variable d'état dont la fréquence suit fc (tableau), par blocs de 32 échantillons recouvrants."""
    from numpy.lib.stride_tricks import as_strided  # noqa: F401  (documentation de l'intention)
    n = len(x)
    fc = np.broadcast_to(fc, (n,)) if np.ndim(fc) == 0 else fc
    # Banque de filtres fixes entre lesquels on interpole : stable et rapide.
    lo, hi = max(20.0, fc.min()), min(SR * 0.45, fc.max())
    k = max(2, int(np.ceil(np.log2(hi / lo) * 5)) + 1)
    cent = np.geomspace(lo, hi, k)
    pos = np.interp(np.log(np.clip(fc, lo, hi)), np.log(cent), np.arange(k)) if hi > lo * 1.001 else np.zeros(n)
    out = np.zeros(n)
    for i, f in enumerate(cent):
        w = np.clip(1 - np.abs(pos - i), 0, 1)
        if not w.any():
            continue
        g = 2 * np.pi * f / SR
        al = np.sin(g) / (2 * q)
        c = np.cos(g)
        if kind == "low":
            b = [(1 - c) / 2, 1 - c, (1 - c) / 2]
        elif kind == "high":
            b = [(1 + c) / 2, -(1 + c), (1 + c) / 2]
        else:
            b = [al, 0, -al]
        a = [1 + al, -2 * c, 1 - al]
        out += signal.lfilter(np.array(b) / a[0], np.array(a) / a[0], x) * w
    return out


# ---------------------------------------------------------------- matière
def drive(x, g=2.0):
    return np.tanh(x * g) / np.tanh(g)


def resample(x, ratio):
    """ratio > 1 : plus aigu et plus court."""
    if abs(ratio - 1) < 1e-4:
        return x
    n = int(len(x) / ratio)
    if ratio > 1:
        x = signal.sosfiltfilt(signal.butter(6, 0.45 / ratio * 2, output="sos"), x, axis=0) if len(x) > 60 else x
    pos = np.arange(n) * ratio
    i = np.clip(pos.astype(int), 1, len(x) - 3)
    f = pos - i
    f = f if x.ndim == 1 else f[:, None]
    a, b, c, d = x[i - 1], x[i], x[i + 1], x[i + 2]
    return b + 0.5 * f * (c - a + f * (2 * a - 5 * b + 4 * c - d + f * (3 * (b - c) + d - a)))


def warp(x, ratio):
    """Rééchantillonnage à vitesse variable (tableau de ratio par échantillon de sortie)."""
    pos = np.cumsum(ratio)
    pos = pos[pos < len(x) - 3]
    return np.interp(pos, np.arange(len(x)), x)


def stretch(x, factor, win=4096):
    """Étirement par vocodeur de phase aléatoire (textures)."""
    hop = win // 4
    w = np.hanning(win)
    n = int(len(x) * factor)
    out = np.zeros(n + win)
    x = np.pad(x, (0, win * 2))
    for p in range(0, n, hop):
        a = int(p / factor)
        s = np.fft.rfft(x[a:a + win] * w)
        s = np.abs(s) * np.exp(2j * np.pi * RNG.random(len(s)))
        out[p:p + win] += np.fft.irfft(s) * w
    return out[:n] / 1.5


def tone(freq, sec, phase=0.0):
    f = np.broadcast_to(np.asarray(freq, float), (n_(sec),))
    return np.sin(2 * np.pi * np.cumsum(f) / SR + phase)


def thump(f0, f1, sec, tau, drop=0.03):
    """Grave de choc : la membrane part haut et retombe."""
    t = t_(sec)
    f = f1 + (f0 - f1) * np.exp(-t / drop)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / tau) * np.clip(t / 0.0015, 0, 1)


def modal(freqs, taus, amps, sec, strike=0.001):
    """Résonateur modal (métal, verre) : partiels inharmoniques qui s'éteignent chacun à son rythme."""
    t = t_(sec)
    out = np.zeros(len(t))
    for f, tau, a in zip(freqs, taus, amps):
        if f < SR * 0.45:
            out += a * np.sin(2 * np.pi * f * t + RNG.random() * 6.28) * np.exp(-t / tau)
    return fade(out * np.clip(t / strike, 0, 1), 0, sec * .4)


def grains(src, sec, rate, size=(0.03, 0.12), pitch=(0.8, 1.25), gain=(-12, 0), density=None):
    """Nuage de grains pris au hasard dans src. density : enveloppe 0..1 de probabilité."""
    out = np.zeros(n_(sec) + n_(size[1]) + 10)
    for _ in range(int(sec * rate)):
        at = RNG.random() * sec
        if density is not None and RNG.random() > density[min(int(at * SR), len(density) - 1)]:
            continue
        s = n_(RNG.uniform(*size))
        r = RNG.uniform(*pitch)
        need = int(s * r) + 8
        if need >= len(src):
            continue
        a = RNG.integers(0, len(src) - need)
        g = resample(src[a:a + need], r)[:s]
        g = g * np.hanning(len(g)) * db(RNG.uniform(*gain))
        p = n_(at)
        out[p:p + len(g)] += g
    return out[:n_(sec)]


# ---------------------------------------------------------------- espace
def ir_street(sec=1.1, bright=5200, seed_=7, early=True):
    """Réponse de rue : quelques échos de façades puis une queue diffuse qui s'assombrit. Stéréo."""
    r = np.random.default_rng(seed_)
    t = t_(sec)
    out = np.zeros((len(t), 2))
    for c in range(2):
        nz = r.standard_normal(len(t))
        hi = lp(nz, bright, 1) * np.exp(-t / (sec * 0.13))
        lo = lp(nz, bright * 0.28, 1) * np.exp(-t / (sec * 0.24))
        tail = (hi + lo * 0.9) * np.clip((t - 0.012) / 0.05, 0, 1)
        out[:, c] = tail * 0.05
        if early:
            for _ in range(9):
                d = r.uniform(0.011, 0.16)
                out[n_(d), c] += r.choice([-1, 1]) * 0.55 * np.exp(-d / 0.06)
    return hp(out, 90, 1)


def ir_hall(sec=2.6, bright=6500, seed_=3, pre=0.018):
    r = np.random.default_rng(seed_)
    t = t_(sec)
    out = np.zeros((len(t) + n_(pre), 2))
    for c in range(2):
        nz = r.standard_normal(len(t))
        e = np.exp(-t * 6.9 / sec)
        a = lp(nz, bright, 1) * np.exp(-t * 6.9 / (sec * 0.55))
        b = lp(nz, bright * 0.35, 1) * e
        out[n_(pre):, c] = (a * 0.6 + b) * np.clip(t / 0.03, 0, 1) * 0.045
    return hp(out, 110, 1)


def reverb(x, ir, wet=-12.0, dry=0.0, tail=True):
    s = stereo(x)
    w = np.column_stack([signal.fftconvolve(s[:, c], ir[:, c]) for c in range(2)])
    if not tail:
        w = w[:len(s)]
    return pad(s, len(w)) * db(dry) + w * db(wet)


def reverb_mono(x, ir, wet=-12.0, dry=0.0):
    w = signal.fftconvolve(x, ir[:, 0])
    return pad(x, len(w)) * db(dry) + w * db(wet)


def widen(x, ms=11.0, amount=0.35, f=300):
    """Élargit un signal mono par décorrélation des aigus."""
    m = mono(x)
    d = n_(ms / 1000)
    s = np.concatenate([np.zeros(d), hp(m, f)[:-d]]) * amount
    return np.column_stack([m + s, m - s])


# ---------------------------------------------------------------- niveaux
def lufs(x, gate=True):
    """Niveau intégré BS.1770 (blocs de 400 ms ; signal court complété)."""
    x = stereo(x)
    if len(x) < n_(0.4):
        x = pad(x, n_(0.4))
    b1, a1 = [1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, 0.73248077421585]
    b2, a2 = [1.0, -2.0, 1.0], [1, -1.99004745483398, 0.99007225036621]
    y = signal.resample_poly(x, 160, 147, axis=0)
    y = signal.lfilter(b2, a2, signal.lfilter(b1, a1, y, axis=0), axis=0)
    w, h = 19200, 4800
    c = np.vstack([np.zeros(2), np.cumsum(y * y, axis=0)])
    st = np.arange(0, len(y) - w + 1, h)
    p = ((c[st + w] - c[st]) / w).sum(axis=1) / 2 * 1.0  # mono diffusé sur deux voies : même valeur qu'un canal seul
    p = p[p > 0]
    if len(p) == 0:
        return -120.0
    l = -0.691 + 10 * np.log10(p)
    if gate:
        k = l > -70
        if not k.any():
            return -120.0
        k = l > max(-70, -0.691 + 10 * np.log10(p[k].mean()) - 10)
        p = p[k]
    return float(-0.691 + 10 * np.log10(p.mean()))


def loud_short(x, win=0.4):
    """Niveau du passage le plus fort (pondéré K, fenêtre glissante) : la mesure utile pour un effet ponctuel."""
    x = stereo(x)
    x = pad(x, max(len(x), n_(win)))
    b1, a1 = [1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, 0.73248077421585]
    b2, a2 = [1.0, -2.0, 1.0], [1, -1.99004745483398, 0.99007225036621]
    y = signal.lfilter(b2, a2, signal.lfilter(b1, a1, x, axis=0), axis=0)
    p = uniform_filter1d((y * y).mean(axis=1), n_(win), mode="constant")
    return float(-0.691 + 10 * np.log10(p.max() + 1e-12))


def peak_db(x):
    return float(20 * np.log10(np.abs(x).max() + 1e-12))


def limit(x, ceil=-1.0, look=0.0015, rel=0.06):
    """Limiteur à anticipation : jamais au-dessus du plafond, sans écrêtage."""
    c = db(ceil)
    a = np.abs(x) if x.ndim == 1 else np.abs(x).max(axis=1)
    if a.max() <= c:
        return x
    k = n_(look) * 2 + 1
    need = np.minimum(1, c / np.maximum(maximum_filter1d(a, k), 1e-9))
    g = -signal.lfilter([1 - np.exp(-1 / (rel * SR))], [1, -np.exp(-1 / (rel * SR))], 1 - need)
    g = np.minimum(1 + g, need)
    g = uniform_filter1d(g, n_(look) + 1, mode="nearest")
    y = x * _axis(x, g)
    m = np.abs(y).max()
    return y * min(1, c / m)


def compress(x, thr=-18.0, ratio=3.0, att=0.005, rel=0.09, makeup=0.0):
    a = np.abs(x) if x.ndim == 1 else np.abs(x).max(axis=1)
    e = np.sqrt(signal.lfilter([1 - np.exp(-1 / (att * SR))], [1, -np.exp(-1 / (att * SR))], a * a))
    r = np.exp(-1 / (rel * SR))
    e = np.maximum(e, signal.lfilter([1 - r], [1, -r], e))
    l = 20 * np.log10(e + 1e-9)
    g = -np.maximum(0, l - thr) * (1 - 1 / ratio) + makeup
    return x * _axis(x, db(g))


def normalize(x, target=-16.0, ceil=-1.0, win=0.4):
    """Amène le passage le plus fort à target (dB pondérés K), crête limitée."""
    x = x * db(target - loud_short(x, win))
    return limit(x, ceil)


def trim_head(x, thr=-42.0, pre=0.0008):
    a = np.abs(mono(x))
    m = a.max()
    i = int(np.argmax(a > m * db(thr)))
    return x[max(0, i - n_(pre)):]


def trim_tail(x, thr=-56.0):
    a = uniform_filter1d(np.abs(mono(x)), 441)
    idx = np.nonzero(a > a.max() * db(thr))[0]
    return x[:idx[-1] + n_(0.02)] if len(idx) else x


def dc(x):
    return hp(x, 18, 2)


def loopify(x, cross=1.0):
    """Boucle sans couture : la fin est fondue (puissance constante) dans le début."""
    c = n_(cross)
    n = len(x) - c
    th = np.arange(c) / c * np.pi / 2
    y = x[:n].copy()
    y[:c] = x[:c] * _axis(x, np.sin(th)) + x[n:] * _axis(x, np.cos(th))
    return y


def onsets(x, thr=0.12, gap=0.09, win=0.006):
    """Instants d'attaque (s) d'un enregistrement contenant plusieurs coups."""
    a = np.abs(hp(mono(x), 60))
    e = maximum_filter1d(uniform_filter1d(a, n_(win)), n_(win))
    e /= e.max() + 1e-12
    slow_ = uniform_filter1d(e, n_(0.08))
    up = (e > thr) & (e > 1.7 * np.concatenate([np.zeros(n_(0.02)), slow_[:-n_(0.02)]]))
    idx = np.nonzero(up & ~np.concatenate([[False], up[:-1]]))[0]
    out = []
    for i in idx:
        if not out or i - out[-1] > n_(gap):
            out.append(i)
    return [i / SR for i in out]


def cut(x, at, dur, pre=0.003, rel=0.06):
    a = max(0, n_(at - pre))
    return fade(x[a:a + n_(dur)], 0.001, min(rel, dur * 0.5))
