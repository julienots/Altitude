"""Generate contact, suit closure and suit retraction. Run with NumPy and SciPy."""
import wave
import numpy as np
from scipy.signal import butter, sosfilt

rng = np.random.default_rng(98)
rate = 48000
t = np.arange(round(1.59 * rate)) / rate
tau = np.pi * 2


def texture(low, high):
    band = butter(2, [low, high], btype="bandpass", fs=rate, output="sos")
    n = sosfilt(band, rng.normal(size=t.size))
    return n / np.std(n)


def impulse(start, freq, gain, decay):
    age = np.maximum(0, t-start)
    # A short drop in pitch accompanies the initial force on the fastener.
    return gain * np.exp(-age*decay) * np.sin(tau*(freq*age+.21*(1-np.exp(-342*age))))


def make(retract):
    low = texture(115, 690)
    click = texture(1560, 7700)
    air = texture(510, 2500)
    # A fabric brush and a muffled knock when the hand reaches the chest.
    v = .023 * air * np.exp(-((t-.155)/.073)**2)
    v += .067 * low * np.exp(-((t-.242)/.017)**2)
    v += impulse(.24, 107, .37, 32) + impulse(.245, 58, .34, 9)
    # Successive ribs, cuffs, boots, jaw and final visor detent.
    beats = [.30, .446, .515, .612, .672, .75, .833, .917, .962, 1.035, 1.108, 1.175, 1.231]
    for i, marker in enumerate(beats):
        start = .244 + (1.47-marker)/1.157 if retract else marker
        weight = (1.0 if i in (0, 3, 6, 9, 12) else .55) * (.79 if retract else 1.)
        key = rng.uniform(.87, 1.23)
        v += weight*.043*air*np.exp(-((t-start+.032)/.019)**2)
        v += weight*.102*click*np.exp(-((t-start)/.0048)**2)
        v += weight*.091*low*np.exp(-((t-start-.006)/.011)**2)
        for freq, amplitude, decay in [(241,.17,69), (728,.12,78), (1553,.054,56), (3150,.033,48)]:
            v += impulse(start, freq*key, weight*amplitude, decay)
    # A softer fabric snap when the cape catches air, a bass tail as it locks.
    v += (.045*low+.012*air)*np.exp(-((t-(.73 if retract else .865))/.175)**2)
    end = 1.255 if retract else 1.23
    v += impulse(end, 68, .36, 12) + impulse(end+.008, 358, .11, 48)
    if not retract:
        v += impulse(1.245, 1473, .037, 15) + impulse(1.246, 2207, .022, 19)
    v += .064*np.roll(v, 1420) + .032*np.roll(v, 2981)
    v *= np.minimum(1, (t[-1]-t)/.068)
    with wave.open("unseal.wav" if retract else "suit.wav", "wb") as out:
        out.setparams((1, 2, rate, 0, "NONE", ""))
        out.writeframes((np.tanh(v*1.49)*30800).astype('<i2').tobytes())


make(False)
make(True)
