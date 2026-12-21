"""Generate the brief sound of a push-off, the cape and the displaced air."""
import wave
import numpy as np
from scipy.signal import butter, sosfilt

rng = np.random.default_rng(413)
rate = 48000
t = np.arange(round(.69 * rate)) / rate


def band(low, high):
    filt = butter(2, (low, high), btype="bandpass", fs=rate, output="sos")
    noise = sosfilt(filt, rng.normal(size=t.size))
    return noise / np.std(noise)


# Sole on the pavement, followed by the crack of loose fabric.
sound = .171 * band(98, 420) * np.exp(-t * 57)
sound += .044 * band(1020, 4950) * np.exp(-((t-.019)/.022)**2)
sound += .112 * band(160, 960) * np.exp(-((t-.069)/.019)**2)
sound += .036 * band(720, 3340) * np.exp(-((t-.097)/.037)**2)
# Separate the lift of the body from the lower, softer rush of air.
sound += .39*np.sin(2*np.pi*(56*t+1.6*(1-np.exp(-53*t))))*np.exp(-t*14)
sound += .14*band(65, 305)*np.exp(-((t-.18)/.125)**2)
sound += .043*band(370, 1470)*np.exp(-((t-.265)/.154)**2)
sound *= np.minimum(1, t/.004)*np.minimum(1, (t[-1]-t)/.052)
with wave.open('liftoff.wav', 'wb') as out:
    out.setparams((1, 2, rate, 0, 'NONE', ''))
    out.writeframes((np.tanh(1.61*sound)*30800).astype('<i2').tobytes())
