"""Assemble the shared 10-second teaser from the original and extended Cycles frames."""
from pathlib import Path
from math import pi, sin, cos
import subprocess
import wave
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

work = Path('.runtime/pv2257/open_sky')
fonts = Path('assets/typography')
scale = 4
size = (1280, 720)
ink = '#162636'
red = '#a83120'


def canvas():
    return Image.new('RGBA', tuple(n*scale for n in size))


def lettering(layer, text, font, height, y, pitch, fill):
    face = ImageFont.truetype(str(fonts / (font + '.ttf')), height*scale)
    draw = ImageDraw.Draw(layer)
    for i, char in enumerate(text):
        x = 640 + (i - (len(text)-1)/2)*pitch
        draw.text((x*scale, y*scale), char, font=face, anchor='mm', fill=fill)


def logo():
    layer = canvas()
    d = ImageDraw.Draw(layer)
    def point(r, angle):
        return ((640+r*sin(angle))*scale, (214-r*cos(angle))*scale)
    for r, width in [(48, 1.4), (39, 0.8)]:
        d.ellipse([point(r*2**0.5, -pi/4), point(r*2**0.5, 3*pi/4)],
                  outline=ink, width=round(width*scale))
    for i in range(100):
        a = i*pi/50
        d.line([point(47,a),point(40 if i%5==0 else 44,a)],ink,5 if i%5==0 else 3)
    for side in (-1,1):
        for j, length in enumerate((108, 91, 73)):
            d.line([((640+side*53)*scale,(208+j*6)*scale),
                    ((640+side*length)*scale,(208+j*6)*scale)],ink,5)
    d.polygon([point([59,7,21,7][i%4],i*pi/8) for i in range(16)],fill=ink)
    d.ellipse((632*scale,206*scale,648*scale,222*scale),fill=red,outline='#ffe7ae',width=4)
    lettering(layer, '东方梦华录', 'ShopBrush', 110, 335, 116, ink)
    lettering(layer, 'EAST OF BABEL', 'StationRoman', 27, 422, 25, ink)
    return layer.resize(size,Image.Resampling.LANCZOS)


def note():
    layer = canvas()
    face = ImageFont.truetype(str(fonts/'NoticeFang.ttf'), 15*scale)
    ImageDraw.Draw(layer).text((1240*scale,682*scale),'本项目使用 AI 辅助程序设计与古籍还原',
                               font=face,anchor='rs',fill='white')
    layer = layer.resize(size,Image.Resampling.LANCZOS)
    shadow = Image.new('RGBA',size,ink)
    shadow.putalpha(layer.getchannel('A').filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(1)))
    return Image.alpha_composite(shadow,layer)


def sound():
    with wave.open(str(work/'overhead.wav'),'rb') as f:
        assert (f.getframerate(), f.getnchannels(), f.getsampwidth()) == (48000,2,2)
        raw = np.frombuffer(f.readframes(f.getnframes()), '<i2').reshape(-1,2)
    data = np.zeros((480000,2))
    data[:len(raw)] = raw
    t = np.arange(len(data))/48000
    x = np.maximum(0,t-7.76)
    tone = sum(level*np.sin(2*pi*freq*x)*np.exp(-x/decay) for freq,level,decay in
               [(293.66,1,0.9),(587.9,0.53,0.71),(817.3,0.19,0.42),(1222,0.08,0.22)])
    data += (tone*(1-np.exp(-x*140))*2900*np.clip((10-t)/0.42,0,1))[:,None]
    with wave.open(str(work/'release.wav'),'wb') as f:
        f.setparams((2,2,48000,len(t),'NONE','uncompressed'))
        f.writeframes(data.clip(-32767,32767).astype('<i2').tobytes())


mark = logo()
caption = note()
paper = Image.new('RGBA',size,'#f5f0e4')
mark.save(work/'title.png')
mark_alpha = mark.getchannel('A')
light = Image.new('RGBA',size,'#fff6dc')
light.putalpha(mark_alpha.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(6)))


def compose(i):
    path = work / (('hero' if i<=192 else 'tail') + f'{i:04d}.png')
    frame = Image.open(path).convert('RGBA')
    if i>194:
        v = min(1,(i-194)/19)
        frame = Image.blend(frame,paper,v*v*(3-2*v))
    if i>189:
        u = min(1,(i-189)/17)
        u = u*u*(3-2*u)
        lit = Image.alpha_composite(frame,light)
        frame = Image.blend(frame, Image.alpha_composite(lit,mark),u)
    return Image.alpha_composite(frame,caption).convert('RGB')


if '--preview' in sys.argv:
    compose(max(int(p.stem[-4:]) for p in work.glob('tail*.png'))).save(work/'example.png')
    sys.exit()
sound()
with subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24',
                       '-s','1280x720','-r','24','-i','pipe:0','-i',str(work/'release.wav'),
                       '-vf','scale=out_color_matrix=bt709:out_range=tv,format=yuv420p',
                       '-colorspace','bt709','-color_trc','bt709','-color_primaries','bt709',
                       '-c:v','libx264','-crf','15','-c:a','aac','-b:a','256k','-movflags','+faststart',
                       str(work/'release.mp4')],stdin=subprocess.PIPE) as proc:
    for i in range(1,241):
        proc.stdin.write(compose(i).tobytes())
    proc.stdin.close()
    if proc.wait():
        raise RuntimeError('ffmpeg failed')
