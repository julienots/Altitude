"""Loopable stereo city bed with tyres and distant engines."""
import numpy as np
from scipy.io.wavfile import write
from pathlib import Path
rng=np.random.default_rng(411)
rate=24000
length=12
n=length*rate
t=np.arange(n)/rate
hz=np.fft.rfftfreq(n,1/rate)
def noise(low,high):
    spectrum=np.fft.rfft(rng.normal(size=n))
    spectrum*=(1-np.exp(-(hz/low)**2))*np.exp(-(hz/high)**2)
    a=np.fft.irfft(spectrum)
    return a/a.std()
base=noise(45,241)*.43+noise(90,1450)*.14
mix=np.column_stack([base+.15*noise(130,855) for _ in range(2)])
for i in range(11):
    side=1 if i%2 else -1
    delta=(t+rng.uniform(0,length))%length-length*.5
    gap=rng.uniform(.8,2.)
    r=np.hypot(delta,gap)
    fade=np.maximum(0,(gap/r)**2-(gap/6.)**2)
    phase=2*np.pi*rng.uniform(51,111)*(delta-r*.042)
    air=noise(500,3400)*.24+noise(90,550)*.62
    engine=.43*np.sin(phase)+.17*np.sin(phase*2)+.09*np.sin(phase*3)
    mix+=np.column_stack([fade*(air+engine)*(.68+s*side*.44*delta/r) for s in (-1,1)])
write(Path(__file__).resolve().parents[2]/'city'/'street.wav',rate,(mix/np.max(np.abs(mix))*32000).astype('<i2'))
