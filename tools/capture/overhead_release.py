"""Assemble the shared 10-second teaser from the original and extended Cycles frames."""
from pathlib import Path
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
    lettering(layer, '东方梦华录', 'ShopBrush', 110, 335, 116, ink)
    lettering(layer, 'EAST OF BABEL', 'StationRoman', 27, 422, 25, ink)
    return layer.resize(size,Image.Resampling.LANCZOS)


def note():
    layer = canvas()
    face = ImageFont.truetype(str(fonts/'NoticeFang.ttf'), 15*scale)
    ImageDraw.Draw(layer).text((1240*scale,682*scale),'本片为游戏虚构场景',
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
    tone = sum(level*np.sin(2*np.pi*freq*x)*np.exp(-x/decay) for freq,level,decay in
               [(293.66,1,0.9),(587.9,0.53,0.71),(817.3,0.19,0.42),(1222,0.08,0.22)])
    data += (tone*(1-np.exp(-x*140))*2900*np.clip((10-t)/0.42,0,1))[:,None]
    with wave.open(str(work/'release.wav'),'wb') as f:
        f.setparams((2,2,48000,len(t),'NONE','uncompressed'))
        f.writeframes(data.clip(-32767,32767).astype('<i2').tobytes())


mark = logo()
caption = note()
mark.save(work/'title.png')


def compose(i):
    path = work / (('hero' if i<=192 else 'sky') + f'{i:04d}.png')
    frame = Image.open(path).convert('RGBA')
    if i>189:
        u = min(1,(i-189)/17)
        u = u*u*(3-2*u)
        frame = Image.blend(frame, Image.alpha_composite(frame,mark),u)
    return Image.alpha_composite(frame,caption).convert('RGB')


if '--preview' in sys.argv:
    compose(max(int(p.stem[-4:]) for p in work.glob('sky*.png'))).save(work/'example.png')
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
