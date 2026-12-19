"""Shared trailer mix and isolated wing strokes for the player scene."""
import wave

import numpy as np


def smooth(x):
    x = np.clip(x, 0, 1)
    return x*x*(3-2*x)


def sound(work, title_at, stems=None):
    with wave.open(str(work/'overhead.wav'), 'rb') as f:
        assert (f.getframerate(), f.getnchannels(), f.getsampwidth()) == (48000,2,2)
        raw = np.frombuffer(f.readframes(f.getnframes()), '<i2').reshape(-1,2)
    data = np.zeros((9*48000,2))
    data[:len(raw)] = raw
    t = np.arange(len(data))/48000
    rng = np.random.default_rng(1912)
    freq = np.fft.rfftfreq(len(t),1/48000)

    def noise(low, high):
        band = np.exp(-(freq/high)**2)*(1-np.exp(-(freq/low)**4))
        signal = np.fft.irfft(np.fft.rfft(rng.normal(size=len(t)))*band)
        return signal/signal.std()

    # Original street bed, delayed mechanical pitch and wake remain in the stem.
    canvas = np.zeros_like(data)
    for side in (0,1):
        data[:,side] += 86*noise(140,950)*smooth(t/.3)
        for at in (3.32,3.62,4.45,4.68):
            x = t-at-.065*side
            stroke = 760*noise(90,410)*np.exp(-(x/.070)**2)
            canvas[:,side] += stroke
            data[:,side] += stroke
        x = np.maximum(t-5.06-.04*side,0)
        data[:,side] += 510*noise(1700,6800)*smooth(x/.09)*np.exp(-x/.35)
    pressure = np.sin(2*np.pi*(44*t-.88*t*t)) + .28*noise(26,54)
    data += (1480*pressure*np.exp(-((t-4.13)/.66)**2))[:,None]
    if stems is not None:
        stems["canvas"] = canvas
    x = np.maximum(0,t-title_at-.10)
    tone = sum(level*np.sin(2*np.pi*hz*x)*np.exp(-x/decay) for hz,level,decay in
               [(293.66,1,.9),(587.9,.53,.71),(817.3,.19,.42),(1222,.08,.22)])
    data += (tone*(1-np.exp(-x*140))*2900)[:,None]
    for side in (0,1):
        chord = sum(np.sin(2*np.pi*t*(hz+side*.31)+.12*np.sin(3*t))
                    for hz in (146.83,220,293.66))
        data[:,side] += 255*chord*smooth((t-6.05)/1.1)
    data *= smooth((9-t)/.83)[:,None]
    data *= min(1,28500/np.abs(data).max())
    with wave.open(str(work/'release.wav'),'wb') as f:
        f.setparams((2,2,48000,len(t),'NONE','uncompressed'))
        f.writeframes(data.astype('<i2').tobytes())
