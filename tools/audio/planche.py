"""Planche de spectrogrammes : planche.py sortie.png fichier… (fréquence logarithmique 40 Hz–18 kHz, onde au-dessus)."""
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import signal

import dsp


def tile(path, w=300, h=170, start=0.0, dur=None):
    x = dsp.load(path, True, start, dur) if isinstance(path, str) else dsp.mono(path)
    img = np.zeros((h, w, 3), np.uint8)
    if len(x) < 64:
        return img, "vide"
    wh = 40
    # onde
    e = np.array_split(x, w) if len(x) > w else [x]
    for i, s in enumerate(e[:w]):
        if len(s):
            a, b = np.clip([s.min(), s.max()], -1, 1)
            y0, y1 = int((1 - b) * wh / 2), int((1 - a) * wh / 2)
            img[y0:min(y1 + 1, wh), i] = (120, 220, 160)
    nf = 1024 if len(x) < dsp.SR * 3 else 2048
    hop = max(1, len(x) // w)
    f, t, S = signal.stft(np.pad(x, (0, nf)), dsp.SR, nperseg=nf, noverlap=max(0, nf - min(hop, nf // 2)), boundary=None)
    P = 20 * np.log10(np.abs(S) + 1e-7)
    fy = np.geomspace(18000, 40, h - wh)
    yi = np.clip(np.searchsorted(f, fy), 0, len(f) - 1)
    xi = np.clip((np.arange(w) / w * len(x) / dsp.SR / max(t[-1], 1e-6) * len(t)).astype(int), 0, len(t) - 1)
    V = np.clip((P[yi][:, xi] + 90) / 80, 0, 1)
    img[wh:, :, 0] = (np.clip(V * 1.8 - 0.4, 0, 1) * 255)
    img[wh:, :, 1] = (np.clip(V * 1.6 - 0.8, 0, 1) * 255)
    img[wh:, :, 2] = (np.clip(np.sin(V * 3.1) * 0.8, 0, 1) * 255)
    return img, "%.2fs %.0fdB L%.0f" % (len(x) / dsp.SR, dsp.peak_db(x), dsp.loud_short(x))


def sheet(out, files, cols=5, dur=None):
    w, h, lab = 300, 170, 26
    rows = (len(files) + cols - 1) // cols
    im = Image.new("RGB", (cols * (w + 6), rows * (h + lab + 4)), (24, 24, 28))
    dr = ImageDraw.Draw(im)
    for i, p in enumerate(files):
        a, info = tile(p, w, h, dur=dur)
        x, y = (i % cols) * (w + 6), (i // cols) * (h + lab + 4)
        im.paste(Image.fromarray(a), (x, y + lab))
        dr.text((x + 2, y), p.split("/")[-1][-46:], (255, 255, 255))
        dr.text((x + 2, y + 12), info, (255, 210, 120))
    im.save(out)


if __name__ == "__main__":
    sheet(sys.argv[1], sys.argv[2:])
