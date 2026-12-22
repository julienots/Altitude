"""Échantillonneur d'orchestre : joue des partitions avec de vrais instruments (VSCO-2-CE et VCSL, CC0) et quelques synthés."""
import glob
import os
import re

import numpy as np
from scipy import signal

import dsp
from dsp import SR, db, n_

NOTES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
FLAT = {"Db": "C#", "Eb": "D#", "Gb": "F#", "Ab": "G#", "Bb": "A#"}


def midi(name):
    m = re.match(r"([A-G][#b]?)(-?\d)$", name)
    n = FLAT.get(m[1], m[1])
    return NOTES[n] + 12 * (int(m[2]) + 1)


class Voice:
    """Un instrument : couches de nuance, alternance des prises, transposition vers la note demandée."""

    def __init__(self, root, pattern, octave=0, pan=0.0, level=0.0, release=0.3, win=0.4, layers=None, tone=None, regex=r"_([A-G]#?)(-?\d)"):
        self.pan, self.level, self.release, self.tone = pan, level, release, tone
        self.zones = {}
        self.cache = {}
        self.turn = {}
        for f in sorted(glob.glob(os.path.join(glob.escape(root), pattern))):
            b = os.path.basename(f)
            m = re.search(regex, b)
            if not m:
                continue
            v = re.search(r"_(?:v|vl|dyn)(\d)", b)
            v = int(v[1]) if v else (3 if re.search(r"_f+\d", b) else 1)
            if layers and v not in layers:
                continue
            self.zones.setdefault(NOTES[m[1]] + 12 * (int(m[2]) + 1 + octave), {}).setdefault(v, []).append(f)
        assert self.zones, (root, pattern)
        self.win = win

    def _sample(self, path):
        if path not in self.cache:
            x = dsp.load(path)
            x = dsp.trim_head(x, -34.0, 0.004)
            x = dsp.hp(x, 28)
            x = x * db(-20 - dsp.loud_short(x[: n_(6)], self.win))
            self.cache[path] = x
        return self.cache[path]

    def play(self, note, dur, vel=0.7, attack=0.0, soft=0.0):
        """Rend une note mono. vel choisit la couche ; attack adoucit l'entrée ; soft assombrit."""
        root = min(self.zones, key=lambda r: (abs(r - note), r))
        lay = sorted(self.zones[root])
        v = lay[min(len(lay) - 1, int(vel * len(lay) * 0.999))]
        takes = self.zones[root][v]
        k = self.turn.get((root, v), 0)
        self.turn[(root, v)] = k + 1
        x = self._sample(takes[k % len(takes)])
        r = 2 ** ((note - root) / 12 + dsp.RNG.normal(0, 0.012) / 12)
        need = int((n_(dur) + n_(self.release)) * r) + 16
        x = dsp.resample(x[:need], r)
        n = n_(dur) + n_(self.release)
        if len(x) < n:
            rel = min(len(x), n_(0.25))
            x = dsp.fade(x, 0, rel / SR)
        else:
            x = x[:n].copy()
            m = n_(self.release)
            x[-m:] *= np.cos(np.linspace(0, np.pi / 2, m)) ** 2
        if attack:
            m = min(len(x), n_(attack))
            x[:m] *= np.sin(np.linspace(0, np.pi / 2, m)) ** 1.5
        if soft:
            x = dsp.lp(x, 9000 * (1 - soft) + 900, 1)
        if self.tone:
            x = self.tone(x)
        return x * db(self.level + (vel - 0.7) * 22)


class Score:
    """Une piste stéréo en boucle : ce qui dépasse la fin revient au début, la couture est donc exacte."""

    def __init__(self, bars, bpm, loop=True, beats=4, tail=4.0):
        self.beat = 60.0 / bpm
        self.n = int(round(bars * beats * self.beat * SR))
        self.loop = loop
        self.buf = np.zeros((self.n + n_(tail), 2))
        self.beats = beats

    def add(self, x, beat, pan=0.0, gain=0.0, human=0.006):
        at = int(beat * self.beat * SR) + int(dsp.RNG.normal(0, human) * SR if human else 0)
        if x.ndim == 1:
            a = (pan + 1) * np.pi / 4
            x = np.column_stack([x * np.cos(a), x * np.sin(a)]) * np.sqrt(2)
        x = x * db(gain)
        if at < 0:
            if self.loop:
                self._put(x[:-at], self.n + at)
                x = x[-at:]
            else:
                x = x[-at:]
            at = 0
        self._put(x, at)

    def _put(self, x, at):
        while len(x):
            if self.loop:
                at %= self.n
                m = min(len(x), self.n - at)
            else:
                m = min(len(x), len(self.buf) - at)
                if m <= 0:
                    return
            self.buf[at:at + m] += x[:m]
            x = x[m:]
            at += m
            if not self.loop:
                return

    def note(self, voice, name, beat, beats, vel=0.7, gain=0.0, pan=None, **kw):
        m = midi(name) if isinstance(name, str) else name
        self.add(voice.play(m, beats * self.beat, vel, **kw), beat, voice.pan if pan is None else pan, gain)

    def audio(self, ir=None, wet=-10.0):
        x = self.buf[: self.n] if self.loop else self.buf
        if ir is None:
            return x.copy()
        w = np.zeros_like(x)
        for c in range(2):
            if self.loop:  # convolution circulaire : la réverbération aussi se referme
                h = np.zeros(self.n)
                k = min(len(ir), self.n)
                h[:k] = ir[:k, c]
                w[:, c] = np.fft.irfft(np.fft.rfft(x[:, c]) * np.fft.rfft(h), self.n)
            else:
                w[:, c] = signal.fftconvolve(x[:, c], ir[:, c])[: len(x)]
        return x + w * db(wet)


# ---------------------------------------------------------------- synthés
def hz(note):
    return 440.0 * 2 ** ((note - 69) / 12)


def saw(f, sec, detune=(0,), phase=True):
    """Dent de scie à bande limitée (PolyBLEP)."""
    n = n_(sec)
    out = np.zeros(n)
    for c in detune:
        dt = f * 2 ** (c / 1200) / SR
        p = (np.arange(n) * dt + (dsp.RNG.random() if phase else 0)) % 1.0
        y = 2 * p - 1
        a = p < dt
        y[a] -= -(p[a] / dt) ** 2 + 2 * p[a] / dt - 1
        a = p > 1 - dt
        y[a] -= ((p[a] - 1) / dt) ** 2 + 2 * (p[a] - 1) / dt + 1
        out += y
    return out / np.sqrt(len(detune))


def pluck_synth(note, sec, cut0=2600, cut1=220, tau=0.09, q=1.6):
    x = saw(hz(note), sec, (-7, 6)) + 0.5 * saw(hz(note - 12), sec, (0,))
    t = dsp.t_(sec)
    x = dsp.sweep_filter(x, cut1 + (cut0 - cut1) * np.exp(-t / tau), q)
    return dsp.fade(x * np.exp(-t / (sec * 0.45)), 0.002, 0.03) * 0.22


def pad_synth(notes, sec, bright=900, attack=1.2, release=1.4):
    n = sec + release
    out = np.zeros((n_(n), 2))
    for c in range(2):
        for m in notes:
            out[:, c] += saw(hz(m), n, (-11, -4, 5, 12))
        f = bright * (1 + 0.5 * np.sin(2 * np.pi * dsp.t_(n) * 0.11 + c * 1.7))
        out[:, c] = dsp.sweep_filter(out[:, c], f, 0.8)
    e = dsp.env([(0, 0), (attack, 1), (sec, 1), (n, 0)])[: len(out)]
    return out * dsp.pad(e, len(out))[:, None] ** 1.5 * 0.05


def sub(note, sec, release=0.08):
    t = dsp.t_(sec)
    x = np.sin(2 * np.pi * hz(note) * t) + 0.25 * np.sin(4 * np.pi * hz(note) * t) + 0.08 * np.sin(6 * np.pi * hz(note) * t)
    return dsp.fade(x, 0.012, release) * 0.3
