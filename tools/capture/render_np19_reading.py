"""Render the four NP-19 sheets in order. Run from the repository root with FFmpeg."""
import json
import re
import subprocess
import tempfile
import wave
from pathlib import Path

root = Path("assets/newspaper/proofs")
issue = next(r for r in json.loads((root / "index.json").read_text(encoding="utf8")) if r["id"]=="NP-19")
sheets = [issue, *issue["continuations"]]
digits = "〇一二三四五六七八九"
groups = re.findall(f"[{digits}]{{4}}",issue["reading"].split("所發僅四字。")[1].split("艇上")[0])
codes = ["".join(str(digits.index(c)) for c in g) for g in groups]
assert len(sheets)==4 and codes==["0132","1170","0013","3954"]
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageOps

signals = ["-----",".----","..---","...--","....-",".....","-....","--...","---..","----."]
fps, rate, duration = 30, 48000, 31
cuts = [0, 9, 15, 22, 29]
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
    unit = 960
    pos = int(2.2*rate)
    for group in codes:
        for digit in group:
            for mark in signals[int(digit)]:
                count = unit if mark == "." else 3*unit
                t = np.arange(count)/rate
                env = np.sin(np.minimum(1, np.minimum(t, count/rate-t)/.006)*np.pi/2)**2
                a[pos:pos+count] += 1950*env*np.sin(2*np.pi*440*t)
                pos += count+unit
            pos += 2*unit
        pos += 4*unit
    assert pos < (cuts[1]-.3)*rate

    for cut in cuts[1:-1]:
        t = np.arange(int(.64*rate))/rate
        noise = rng.normal(size=len(t))
        paper = np.convolve(noise, [.25,.5,.25], 'same')-np.convolve(noise, np.ones(25)/25, 'same')
        gain = sum(h*np.exp(-((t-b)/w)**2) for h,b,w in
                   [(900,.08,.035),(1740,.29,.115),(1280,.46,.023),(560,.52,.04)])
        start = cut*rate-int(.3*rate)
        a[start:start+len(t)] += paper*gain*(1+.22*np.sin(t*106))
    a[:4800] *= np.linspace(0,1,4800)
    a[-rate:] *= np.linspace(1,0,rate)
    return a.clip(-32767,32767).astype('<i2').tobytes()


def texture(w, h, colors, amount):
    y,x = np.ogrid[-1:1:h*1j, -1:1:w*1j]
    light = 248 - amount*(x*x+y*y) + rng.normal(0, 2, (h,w))
    return ImageOps.colorize(Image.fromarray(light.clip(0,255).astype('uint8')), *colors)


mat = texture(1080,1920,('#031519','#12434a'),86)
paper = texture(1000,1448,('#9e8058','#fff4da'),12)
font_dir = Path('docs/newspaper/fonts')
gold = '#e2c58c'
ivory = '#fff1d1'


def line(img, y, label, size, color=ivory, latin=False):
    font = ImageFont.truetype(str(font_dir / ('en/Cinzel-Variable.ttf' if latin else
                                               'zh/NotoSerifSC-Regular.ttf')),size)
    draw = ImageDraw.Draw(img)
    assert draw.textlength(label,font=font) < 1030
    draw.text((540,y), label, font=font, fill=color, anchor='mm')


# Left, top and width on the 1000 x 1448 original sheet.
shots = [(94,145,294),(99,32,312),(0,890,385),(0,330,355)]
questions = ['她第一次发电报，写了哪四个字？','火车上，为什么要报江水深浅？',
             '飞艇遇雾停航，联票怎么退？','黑皮箱里的报纸，是哪一年的？']


def layout(i, opening=False):
    frame = mat.copy()
    line(frame,82,'独立游戏《东方梦华录》开发日志',35,gold)
    line(frame,165,'游戏里的一份报纸，能读到什么？' if opening else questions[i],53)
    line(frame,1760,'鐵道與山水遊覽報　／　第'+'一二三四'[i]+'版',37,gold)
    line(frame,1835,'E A S T   O F   B A B E L',23,ivory,True)
    return frame


def ease(p):
    p = min(1,max(0,p))
    return p*p*(3-2*p)


def frames():
    prev = None
    for i,(left,top,width) in enumerate(shots):
        page = Image.open(f'artifacts/np19_print{i}.png').convert('L')
        assert page.size == (4000,5792)
        full = page.resize(paper.size,Image.Resampling.LANCZOS)
        border = layout(i)
        intro = layout(i,True) if i==0 else border
        held = None
        for j in range(-6 if i else 0, (cuts[i+1]-cuts[i])*fps-6 if i<3 else 7*fps):
            if held is not None:
                yield held
                continue
            t = j/fps
            z = ease((t-(.85 if i==0 else .95))/1.30)
            if z == 0:
                view = full
            else:
                scale = (width/1000)**z
                k = (1-scale)/(1-width/1000)
                x,y = left*k,top*k
                box = (4*x,4*y,4*(x+1000*scale),4*(y+1448*scale))
                view = page.resize(paper.size,Image.Resampling.LANCZOS if z==1
                                   else Image.Resampling.BILINEAR,box=box)
            frame = Image.blend(intro,border,ease((t-1.8)/.38)) if i==0 else border.copy()
            ink = view.point(lambda v: 17+min(238,v*.97))
            frame.paste(ImageChops.multiply(ink.convert('RGB'),paper),(40,236))
            if i and j<6:
                offset = int(1000*ease((j+6)/12))
                fold = prev.crop((40,236,1040-offset,1684))
                frame.paste(fold,(40+offset,236))
                if offset:
                    w = min(65,offset)
                    shade = Image.linear_gradient('L').rotate(90).resize((w,1448))
                    frame.paste((35,21,8),(40+offset-w,236,40+offset,1684),shade.point(lambda v:v*.43))
                if j<0:
                    frame.paste(prev.crop((0,0,1080,236)),(0,0))
                    frame.paste(prev.crop((0,1684,1080,1920)),(0,1684))
            if z==1:
                prev = frame
                held = frame.tobytes()
            yield held or frame.tobytes()
    end = mat.copy()
    line(end,865,'东 方 梦 华 录',122,ivory)
    line(end,1030,'E A S T   O F   B A B E L',43,gold,True)
    for j in range(2*fps):
        yield Image.blend(prev,end,ease((j+1)/9)).tobytes()


with tempfile.TemporaryDirectory() as folder:
    sound = Path(folder)/'wire.wav'
    with wave.open(str(sound),'wb') as out:
        out.setparams((1,2,rate,0,'NONE','NONE'))
        out.writeframes(soundtrack())
    args = ['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s','1080x1920',
            '-r',str(fps),'-i','-','-i',str(sound),'-c:v','libx264','-preset','veryfast',
            '-crf','15','-pix_fmt','yuv420p','-c:a','aac','-b:a','160k','-movflags','+faststart',
            'docs/trailer/NP19_reading.mp4']
    with subprocess.Popen(args, stdin=subprocess.PIPE) as enc:
        for count,frame in enumerate(frames(),1):
            enc.stdin.write(frame)
        enc.stdin.close()
        assert enc.wait()==0 and count==fps*duration
