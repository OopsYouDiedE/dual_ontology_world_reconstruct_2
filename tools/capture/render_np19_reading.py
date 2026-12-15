"""Render the four NP-19 sheets in order. Run node tools/capture/np19_print.cjs first."""
import argparse
import json
import re
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageOps

parser = argparse.ArgumentParser()
parser.add_argument('--en', action='store_true', help='Use the English proofs from np19_print.cjs --en')
english = parser.parse_args().en
edition = 'en' if english else ''
size = (1080,1368) if english else (1440,2084)
output = Path('docs/trailer') / ('NP19_reading_EN.mp4' if english else 'NP19_reading.mp4')

root = Path("assets/newspaper/proofs")
issue = next(r for r in json.loads((root / "index.json").read_text(encoding="utf8")) if r["id"]=="NP-19")
sheets = [issue, *issue["continuations"]]
digits = "〇一二三四五六七八九"
groups = re.findall(f"[{digits}]{{4}}",issue["reading"].split("所發僅四字。")[1].split("艇上")[0])
codes = ["".join(str(digits.index(c)) for c in g) for g in groups]
assert len(sheets)==4 and codes==["0132","1170","0013","3954"]

signals = ["-----",".----","..---","...--","....-",".....","-....","--...","---..","----."]
fps, rate, duration = 30, 48000, 31
cuts = [0, 9, 15, 21.5, 28.5]
wire_exit = 4.0
rng = np.random.default_rng(192)


def soundtrack():
    n = duration * rate
    # Air, low river rumble and the light crackle of a record.
    def air(step):
        x = np.arange(0, n+step, step)
        return np.interp(np.arange(n), x, rng.normal(size=len(x)))

    a = 72*air(310) + 30*air(13) + 10*air(2)
    for k in rng.integers(0, n-400, 115):
        a[k:k+400] += rng.normal(size=400)*rng.uniform(45, 165)*np.exp(-np.arange(400)/55)
    for start, base in [(10, 151), (17, 126), (27, 151)]:
        t = np.arange(rate*3)/rate
        phase = 2*np.pi*base*(t+.005*np.exp(-t*6)+.00032*np.sin(6*t))
        horn = np.sin(phase)+.47*np.sin(phase*2.006)+.26*np.sin(phase*3.01)
        a[start*rate:(start+3)*rate] += 610*horn*(1-np.exp(-6*t))*np.exp(-(t/1.5)**4)

    # One continuous transmission. Spacing following each element is 1, 3 or 7 dits.
    unit = 510
    pos = round(wire_exit*rate)-305*unit
    wire = np.zeros(round(wire_exit*rate))
    for group in codes:
        for digit in group:
            for mark in signals[int(digit)]:
                count = unit if mark == "." else 3*unit
                t = np.arange(count)/rate
                env = np.sin(np.minimum(1, np.minimum(t, count/rate-t)/.006)*np.pi/2)**2
                wire[pos:pos+count] = 1050*env*np.sin(2*np.pi*385*t)
                pos += count+unit
            pos += 2*unit
        pos += 4*unit
    assert pos-7*unit == len(wire)
    # Soft keying, a windowed low-pass filter and a short fade on the last digit.
    taps = np.sinc(2*720/rate*np.arange(-96,97))*np.hanning(193)
    wire = np.convolve(wire, taps/taps.sum(), 'same')
    wire[-4800:] *= np.linspace(1,.65,4800)
    a[:len(wire)] += wire

    for cut in cuts[1:-1]:
        t = np.arange(int(.64*rate))/rate
        noise = rng.normal(size=len(t))
        paper = np.convolve(noise, [.25,.5,.25], 'same')-np.convolve(noise, np.ones(25)/25, 'same')
        gain = sum(h*np.exp(-((t-b)/w)**2) for h,b,w in
                   [(900,.08,.035),(1740,.29,.115),(1280,.46,.023),(560,.52,.04)])
        start = round(cut*rate)-int(.3*rate)
        a[start:start+len(t)] += paper*gain*(1+.22*np.sin(t*106))
    a[:4800] *= np.linspace(0,1,4800)
    a[-rate:] *= np.linspace(1,0,rate)
    return a.clip(-32767,32767).astype('<i2').tobytes()


def texture(w, h, colors, amount):
    y,x = np.ogrid[-1:1:h*1j, -1:1:w*1j]
    light = 248 - amount*(x*x+y*y) + rng.normal(0, 2, (h,w))
    return ImageOps.colorize(Image.fromarray(light.clip(0,255).astype('uint8')), *colors)


# Preserve the paper grain seed from the original framing.
rng.normal(0, 2, (2084,1440))
paper = texture(*size,('#9e8058','#fff4da'),12)


def title_over(page):
    """Use the first release's lettering on the shaded final newspaper frame."""
    layer = Image.new('RGBA', (page.width*2, page.height*2))
    draw = ImageDraw.Draw(layer)
    lettering = [
        ('EAST OF BABEL', 'StationRoman', 81, 640, 68, "#ffedc5"),
        ('THE RAILWAY & SCENIC TRAVELLER', 'StationRoman', 25, 735, 19, "#f6d693"),
        ('Alternate-World Indie Game', 'InterfaceSans', 28, 1215, 20, "#fbe8bf"),
    ] if english else [
        ('东方梦华录', 'ShopBrush', 161, 956, 173, "#ffedc5"),
        ('EAST OF BABEL', 'StationRoman', 41, 1090, 37, "#f6d693"),
        ('架空世界独立游戏 · 开发中', 'InterfaceSans', 34, 1860, 40, "#fbe8bf"),
    ]
    for text, font, size, y, pitch, color in lettering:
        face = ImageFont.truetype(str(Path('assets/typography')/(font+'.ttf')), size*2)
        for i, char in enumerate(text):
            x = page.width/2+(i-(len(text)-1)/2)*pitch
            draw.text((2*x,2*y), char, font=face, anchor='mm', fill=color)
    return Image.alpha_composite(page.convert('RGBA'),
                                 layer.resize(page.size,Image.Resampling.LANCZOS)).convert('RGB')


# Left, top and width on the 1000 x 1448 original sheet.
shots = [(328,94,354),(99,32,312),(0,890,385),(640,325,360)]
# Travel from an adjacent column or photograph into the story.
via = [(64,92,360),(0,430,346),(603,872,397),shots[3]]
if english:
    # English columns run down the right-hand side, with the ledger on page four.
    shots = [(561,296,332),(578,638,316),(523,519,368),(505,184,388)]
    via = [(561,101,332),(274,365,356),(11,649,392),shots[3]]


def ease(p):
    p = min(1,max(0,p))
    return p*p*(3-2*p)


def frames():
    prev = None
    for i,(left,top,width) in enumerate(shots):
        page = Image.open(f'artifacts/np19_print{edition}{i}.png').convert('L')
        assert page.size == ((3632,4600) if english else (4000,5792))
        pw,ph = page.width/4,page.height/4
        full = page.resize(paper.size,Image.Resampling.LANCZOS)
        held = None
        for j in range(-6 if i else 0, round((cuts[i+1]-cuts[i])*fps)-(6 if i<3 else 0)):
            if held is not None:
                yield held
                continue
            t = j/fps
            z = ease((t-.72)/1.32)
            pan_start = wire_exit if i == 0 else 2.05
            if english and i == 2:
                pan_start = 2.95  # Let the mail airship notice settle before moving to through fares.
            pan = ease((t-pan_start)/1.65) if i<3 else 1
            if z == 0:
                view = full
            else:
                # Hold the first column until the last mark, then settle on the apprentice's letter.
                vx,vy,vw = via[i]
                w = vw+(width-vw)*pan
                scale = (w/pw)**z
                k = (1-scale)/(1-w/pw)
                x = (vx+(left-vx)*pan)*k
                y = (vy+(top-vy)*pan)*k
                box = (4*x,4*y,min(page.width,4*(x+pw*scale)),min(page.height,4*(y+ph*scale)))
                view = page.resize(paper.size,Image.Resampling.LANCZOS if z==1 and pan in (0,1)
                                   else Image.Resampling.BILINEAR,box=box)
            ink = view.point(lambda v: 17+min(238,v*.97))
            frame = ImageChops.multiply(ink.convert('RGB'),paper)
            if i and j<6:
                offset = int(frame.width*ease((j+6)/12))
                fold = prev.crop((0,0,frame.width-offset,frame.height))
                frame.paste(fold,(offset,0))
                if offset:
                    w = min(90,offset)
                    shade = Image.linear_gradient('L').rotate(90).resize((w,frame.height))
                    frame.paste((35,21,8),(offset-w,0,offset,frame.height),shade.point(lambda v:v*.43))
            if z==1 and pan==1:
                prev = frame
                held = frame.tobytes()
            yield held or frame.tobytes()
    shaded = Image.blend(prev, Image.new('RGB', prev.size, '#03252b'), .86)
    for j in range(fps//2):
        yield Image.blend(prev,shaded,ease((j+1)/(fps//2))).tobytes()
    end = title_over(shaded)
    for j in range(2*fps):
        yield Image.blend(shaded,end,ease((j+1)/10)).tobytes()


with tempfile.TemporaryDirectory() as folder:
    sound = Path(folder)/'wire.wav'
    with wave.open(str(sound),'wb') as out:
        out.setparams((1,2,rate,0,'NONE','NONE'))
        out.writeframes(soundtrack())
    args = ['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{size[0]}x{size[1]}',
            '-r',str(fps),'-i','-','-i',str(sound),'-c:v','libx264','-preset','veryfast',
            '-crf','17','-pix_fmt','yuv420p','-c:a','aac','-b:a','160k','-movflags','+faststart',
            str(output)]
    with subprocess.Popen(args, stdin=subprocess.PIPE) as enc:
        for count,frame in enumerate(frames(),1):
            enc.stdin.write(frame)
        enc.stdin.close()
        assert enc.wait()==0 and count==fps*duration
