"""Composite the dusk render and mix the nine-second shared release."""
import json
from pathlib import Path
import subprocess
import sys
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

work = Path('.runtime/pv2257/open_sky')
frames = work/'twilight'
fonts = Path('assets/typography')
size = (1920, 1080)
ink = '#102937'
title_at = 6.6
tracks = json.loads((frames/'tracks.json').read_text())


def smooth(x):
    x = np.clip(x, 0, 1)
    return x*x*(3-2*x)


def logo(chapter='东方帝国', number='01'):
    layer = Image.new('RGBA', (3840, 2160))
    draw = ImageDraw.Draw(layer)

    def lettering(text, font, height, y, pitch, stroke=0):
        face = ImageFont.truetype(str(fonts/(font+'.ttf')), height*2)
        for i, char in enumerate(text):
            x = 960+(i-(len(text)-1)/2)*pitch
            draw.text((x*2, y*2), char, font=face, anchor='mm', fill=ink,
                      stroke_width=stroke)

    lettering('东方梦华录', 'ShopBrush', 161, 466, 173)
    lettering('EAST OF BABEL', 'StationRoman', 41, 595, 37, 1)
    lettering(f'{chapter} · {number}', 'InterfaceSans', 24, 681, 29)
    for x in (685, 1131):
        draw.line((2*x, 1364, 2*(x+104), 1364), fill=ink, width=2)
    return layer.resize(size, Image.Resampling.LANCZOS)


def note():
    layer = Image.new('RGBA', (800, 150))
    face = ImageFont.truetype(str(fonts/'InterfaceSans.ttf'), 42)
    ImageDraw.Draw(layer).text((780,98),'开发中实机画面 · 非最终效果',
                               font=face, anchor='rs', fill=(255,255,255,195))
    layer = layer.resize((400,75), Image.Resampling.LANCZOS)
    shadow = Image.new('RGBA', layer.size, '#08111f')
    shadow.putalpha(layer.getchannel('A').filter(ImageFilter.GaussianBlur(3)))
    return Image.alpha_composite(shadow, layer)


def sound():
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
    for side in (0,1):
        data[:,side] += 86*noise(140,950)*smooth(t/.3)
        for at in (3.32,3.62,4.45,4.68):
            x = t-at-.065*side
            data[:,side] += 760*noise(90,410)*np.exp(-(x/.070)**2)
        x = np.maximum(t-5.06-.04*side,0)
        data[:,side] += 510*noise(1700,6800)*smooth(x/.09)*np.exp(-x/.35)
    pressure = np.sin(2*np.pi*(44*t-.88*t*t)) + .28*noise(26,54)
    data += (1480*pressure*np.exp(-((t-4.13)/.66)**2))[:,None]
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


def wake(frame, i):
    # Emit in world space from previous stern positions, reproject in this view.
    if not 100 < i < 211:
        return
    mist = Image.new('L', (960,540))
    draw = ImageDraw.Draw(mist)
    projection = np.array(tracks[i][1])
    for j in range(max(100,i-30),i):
        age = (i-j)/30
        for k in range(4):
            phase = 2.4*k+.63*j
            x,y,z = tracks[j][0]
            x += age*(1.5*np.sin(phase)-1.1)
            y += age*4
            z += age*(1.3*np.cos(phase)-1)
            a,b,_,depth = projection @ [x,y,z,1]
            if depth <= 0:
                continue
            u,v = 480*(1+a/depth),270*(1-b/depth)
            r = (9+43*age)/depth*23
            density = 87*smooth(age/.16)*(1-age)**1.6*smooth((j-100)/34)
            draw.ellipse((u-r,v-r,u+r,v+r),fill=round(density))
    frame.paste((237,223,207), (0,0,*size), mist.filter(ImageFilter.GaussianBlur(5)).resize(size))


mark, caption = logo(), note()
y,x = np.ogrid[-540:540,-960:960]
radius = (x/745)**2 + (y/480)**2
veil = Image.fromarray((127*np.exp(-radius)).astype('uint8'))
edge = Image.fromarray((42*smooth((radius-.55)/2)).astype('uint8'))


def compose(i):
    frame = Image.open(frames/f'frame{i:04d}.png').convert('RGB')
    wake(frame, i)
    u = float(smooth((i/30-title_at)/.58))
    if u:
        card = frame.copy()
        card.paste((15,31,59),(0,0,*size),edge)
        card.paste((255,236,214),(0,0,*size),veil)
        card.paste(mark,mask=mark)
        frame = Image.blend(frame,card,u)
    frame.paste(caption,(1470,982),caption)
    return frame


sound()
if '--preview' in sys.argv:
    for i in map(int,sys.argv[2:]):
        compose(i).save(work/f'example{i}.png')
    sys.exit()
with subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24',
                       '-s','1920x1080','-r','30','-i','pipe:0','-i',str(work/'release.wav'),
                       '-vf','scale=out_color_matrix=bt709:out_range=tv,format=yuv420p',
                       '-colorspace','bt709','-color_trc','bt709','-color_primaries','bt709',
                       '-c:v','libx264','-crf','15','-c:a','aac','-b:a','256k','-movflags','+faststart',
                       str(work/'release.mp4')],stdin=subprocess.PIPE) as proc:
    for i in range(270):
        proc.stdin.write(compose(i).tobytes())
    proc.stdin.close()
    if proc.wait():
        raise RuntimeError('ffmpeg failed')
