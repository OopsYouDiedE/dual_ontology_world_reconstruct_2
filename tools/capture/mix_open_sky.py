"""Sound sketch for one 192-frame shot. Only NumPy + ffmpeg, no sampled audio."""
from pathlib import Path
import argparse
import subprocess
import wave

import numpy as np

p = argparse.ArgumentParser()
p.add_argument('--out',type=Path,default=Path('.runtime/pv2257/open_sky'))
p.add_argument('--audio-only',action='store_true')
p.add_argument('--stems', action='store_true', help='Also export dry prologue layers')
args = p.parse_args()
out = args.out.resolve()
sr = 48000
t = np.arange(8*sr)/sr
tau = 2*np.pi
mix = np.zeros((len(t),2))
stems = {}
layer = 'engine'
rng = np.random.default_rng(2257)


def air(n,low,high):
    """Filtered turbulence with smooth spectral edges."""
    f = np.fft.rfftfreq(n,1/sr)
    shape = (1-np.exp(-(f/low)**4))*np.exp(-(f/high)**2)
    a = np.fft.irfft(np.fft.rfft(rng.normal(size=n))*shape,n=n)
    return a/max(a.std(),0.001)


def put(sound,at=0,pan=0):
    start = round(at*sr)
    count = min(len(sound),len(t)-start)
    a = sound[:count]
    left = a*np.sqrt(0.5-pan*0.5)
    right = a*np.sqrt(0.5+pan*0.5)
    mix[start:start+count,0] += left
    mix[start:start+count,1] += right
    if args.stems:
        if layer not in stems:
            stems[layer] = np.zeros_like(mix)
        stems[layer][start:start+count,0] += left
        stems[layer][start:start+count,1] += right


def bell(at,base,volume,pan,decay=0.24):
    x = np.arange(round(decay*5*sr))/sr
    y = np.zeros_like(x)
    for factor,amount in [(1,1),(2.007,0.52),(2.81,0.24),(4.16,0.15),(5.23,0.09)]:
        y += amount*np.sin(tau*x*base*factor)*np.exp(-x*factor**0.48/decay)
    y += air(len(x),1500,6100)*np.exp(-x/0.011)*0.27
    put(y*(1-np.exp(-x*2200))*volume,at,pan)


def gust(center,width,level,low,high,pan):
    put(air(len(t),low,high)*level*np.exp(-((t-center)/width)**2),pan=pan)


# Distance and path delay of the moving gondola relative to the street.
along = 183*t/8-93
distance = np.hypot(along,40)
near = 40/distance
clock = t-(distance-40)/343
travel = np.tanh(along/40)*0.44
# Two slightly asynchronous cylinders and a slower flywheel beat.
for side,hz in [(-1,3.95),(1,4.017)]:
    phase = tau*hz*clock + side*0.85
    beat = (0.5+0.5*np.cos(phase))**5
    roll = sum(np.sin(phase*m+side*m*0.67)/m**0.65 for m in [10,14,20,28,40,56])
    put(near**2.4*(0.14+0.21*beat)*roll,pan=travel+side*0.20)
    put(near**2*(0.04+beat*0.05)*air(len(t),31,154),pan=side*0.52)
    put(near**3*air(len(t),340,970)*(0.009+0.022*beat),pan=side*0.6)
# Low pressure front from the bow, canvas downstroke, then a softer trailing wake.
layer = 'wake'
gust(2.60,0.76,0.095,34,93,-0.28)
gust(3.32,0.72,0.058,110,560,-0.72)
gust(3.57,0.86,0.06,110,600,0.71)
gust(4.30,0.94,0.12,22,75,0.05)
gust(5.74,0.88,0.07,45,222,0.47)
for side in [-1,1]:
    layer = 'wake'
    gust(4.80+side*0.17,1.25,0.013,500,4300,side*0.7)
    gust(2.80+side*0.08,0.27,0.016,800,5900,side*0.68)
    # Quiet street air and a small high, loose metal rattle after the pressure wave.
    layer = 'street'
    put(air(len(t),180,2700)*0.007,pan=side*0.92)
    layer = 'metal'
    for j in range(5):
        bell(4.25+0.19*side+j*0.092,530+17*j,0.027/(1+j*0.3),0.86*side,0.085)
# Friction in the hinge as the load reverses.
for k in range(6):
    bell(3.15+k*0.095+rng.uniform(0,0.02),92+k*1.4,0.055,0.18-0.06*k,0.19)
for at,level,side in [(0.14,0.056,-0.74),(0.41,0.028,-0.65),(6.39,0.054,0.71),(6.78,0.031,0.7)]:
    bell(at,735 if at<1 else 587,level,side,0.49)
# Metal hull resonance, with the same path delay as the machinery.
for hz,level in [(49,0.058),(73.42,0.042),(146.9,0.019),(219.6,0.009)]:
    put(np.sin(tau*clock*hz + 0.24*np.sin(tau*clock*0.85))*level*near**2, pan=travel)
# Short facade returns, then gentle peak control. Leave a tail for the cut.
dry = mix.copy()
for ms,gain in [(43,0.22),(79,0.15),(115,0.078),(178,0.058),(260,0.038)]:
    lag = int(ms*sr/1000)
    mix[lag:] += dry[:-lag,::-1]*gain
mix *= (np.minimum(1,t/0.11)*np.minimum(1,(8-t)/0.50))[:,None]
mix = np.tanh(mix*1.68)
mix *= 0.82/np.max(abs(mix))
with wave.open(str(out/'overhead.wav'),'wb') as wav:
    wav.setparams((2,2,sr,len(t),'NONE','uncompressed'))
    wav.writeframes((mix*32767).astype('<i2').tobytes())
if args.stems:
    np.savez(out/'layers.npz', **stems)
if args.audio_only:
    raise SystemExit
for i in range(1,193):
    assert (out/f'hero{i:04d}.png').stat().st_size>0
subprocess.run(['ffmpeg','-hide_banner','-v','error','-y',
                '-framerate','24','-start_number','1','-i',str(out/'hero%04d.png'),
                '-i',str(out/'overhead.wav'),'-t','8','-c:v','libx264',
                '-vf','scale=out_color_matrix=bt709:out_range=tv,format=yuv420p',
                '-color_primaries','bt709','-color_trc','bt709','-colorspace','bt709',
                '-preset','slow','-crf','15','-c:a','aac','-b:a','256k',
                '-movflags','+faststart',str(out/'Overhead.mp4')],check=True)
