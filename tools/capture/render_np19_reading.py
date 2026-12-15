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
    """A seat beside the carriage window. Keep both editions sample-identical."""
    rand = np.random.default_rng(31922)
    n = duration * rate
    clock = np.arange(n)/rate
    mix = np.zeros((n, 2))

    def band(length, lo, hi):
        f = np.fft.rfftfreq(length, 1/rate)
        shape = (f/lo)**2 / (1+(f/lo)**2) / (1+(f/hi)**4)
        x = np.fft.irfft(np.fft.rfft(rand.standard_normal(length))*shape, n=length)
        return x / x.std()

    def place(at, x, pan=0):
        j = round(at*rate)
        mix[j:j+len(x)] += x[:,None]*np.sqrt([1-pan,1+pan])

    def impact(at, freq, decay, level, pan):
        t = np.arange(round(rate*decay*7))/rate
        x = band(len(t),freq*.7,freq*1.45)
        place(at, level*x*np.exp(-t/decay)*(1-np.exp(-t/.0015)), pan)

    # Rolling wheels and window air, growing on the railway spread.
    rise = np.exp(-((clock-13)/5)**2)
    roll = band(n,72,210)
    for c in range(2):
        wind = band(n,240,1050)
        mix[:,c] = (.022*roll+.009*wind+.008*band(n,90,260)) * (
            1+.35*rise+.12*np.sin(clock*2.2+c)+.08*np.sin(clock*4.7))

    at = .22
    while at < 30:
        level = rand.uniform(.043,.063)*(1+.48*rise[int(at*rate)])
        for dt, weight in ((0,1),(.142,.71)):
            impact(at+dt,134,.047,level*weight,-.19)
            impact(at+dt+.008,540,.021,.38*level*weight,.24)
        at += rand.normal(.958,.014)

    # Trim only the carriage ambience and wheel impacts before adding spot effects.
    mix *= 10 ** (-4.0 / 20)

    # One message. A telegraph sounder strikes different stops on make and break.
    unit = 510
    pos = round(wire_exit*rate)-305*unit
    for group in codes:
        for digit in group:
            for mark in signals[int(digit)]:
                count = unit if mark == "." else 3*unit
                t = np.arange(count)/rate
                env = np.sin(np.minimum(1,np.minimum(t,count/rate-t)/.004)*np.pi/2)**2
                place(pos/rate,.036*env*np.sin(2*np.pi*332*t),-.14)
                impact(pos/rate,1050,.003,.046,-.15)
                impact((pos+count)/rate,680,.002,.032,-.12)
                pos += count+unit
            pos += 2*unit
        pos += 4*unit
    assert pos-7*unit == round(wire_exit*rate)

    # Distant station bell, then two small coins laid down at the account.
    for at,base,level,tail,pan in [(5.68,485,.021,.65,.38),(6.45,486,.016,.67,.38),
                                   (23.82,1280,.032,.095,-.19),(24.17,1140,.026,.08,.08)]:
        t = np.arange(round(rate*tail*7))/rate
        tone = sum(np.sin(2*np.pi*base*k*t)*np.exp(-k*t/tail)/k for k in (1,1.51,2.36,3.68))
        place(at,level*tone*(1-np.exp(-t/.003)),pan)
        impact(at,720,.018,level,pan)

    # CC0, yd, https://opengameart.org/content/old-pagesflip-with-sound
    source = Path(__file__).with_name('foley')/'FlippingPages_0.ogg'
    raw = subprocess.check_output(['ffmpeg','-v','error','-i',str(source),'-ac','1','-ar',str(rate),
                                   '-af','highpass=f=95,lowpass=f=4350','-f','f32le','-'])
    sheet = np.frombuffer(raw,'<f4')
    for cut,speed,level in [(.32,.73,.034),(9,.87,.071),(15,.77,.066),(21.5,.94,.073)]:
        x = np.interp(np.arange(0,len(sheet),speed),np.arange(len(sheet)),sheet)
        x *= np.minimum(1,np.arange(len(x))/900)*np.minimum(1,np.arange(len(x))[::-1]/1100)
        place(cut-.20/speed,x*level/x.std(),.08)
        impact(cut+.18,235,.042,level*.74,.16)

    # Early reflections inside the compartment.
    for delay,gain in ((.017,.16),(.031,.10),(.056,.065)):
        j = round(delay*rate)
        mix[j:] += gain*mix[:-j,::-1].copy()
    mix *= (np.clip(clock/.12,0,1)*np.clip((duration-clock)/1.6,0,1))[:,None]
    return (.83*np.tanh(2.65*mix)*32767).astype('<i2').tobytes()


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
        out.setparams((2,2,rate,0,'NONE','NONE'))
        out.writeframes(soundtrack())
    args = ['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{size[0]}x{size[1]}',
            '-r',str(fps),'-i','-','-i',str(sound),'-c:v','libx264','-preset','veryfast',
            '-crf','17','-pix_fmt','yuv420p','-c:a','aac','-b:a','224k','-movflags','+faststart',
            str(output)]
    with subprocess.Popen(args, stdin=subprocess.PIPE) as enc:
        for count,frame in enumerate(frames(),1):
            enc.stdin.write(frame)
        enc.stdin.close()
        assert enc.wait()==0 and count==fps*duration
