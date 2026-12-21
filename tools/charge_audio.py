"""Generate the chest pulse and two short metallic locking sounds."""
import wave,numpy as np
rng=np.random.default_rng(98)
t=np.arange(50400)/48000.
u=np.maximum(0,t-.24)
voice=.34*np.sin(2*np.pi*(49*u+2.7*(1-np.exp(-43*u))))*np.exp(-7*u)
voice+=.15*np.sin(2*np.pi*(163*t+462*t*t))*np.minimum(t/.19,1)*np.exp(-17*u)
for a in [.19,.32,.49,.63]:
    w=np.maximum(0.,t-a)
    voice+=.23*np.sin(2*np.pi*1315*w)*np.exp(-52*w)
    voice+=.20*rng.normal(size=len(t))*(t>a)*np.exp(-127*w)
voice+=.058*rng.normal(size=len(t))*np.exp(-20*(t-.40)**2)
with wave.open('suit.wav','wb') as f:
    f.setparams((1,2,48000,0,'NONE',''))
    f.writeframes((np.tanh(voice)*30000).astype('<i2').tobytes())
