"""Publish aligned motion snapshots and numerical evidence. No interpolated cloth frames."""
import sys,json,subprocess
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import numpy as np
root=Path(__file__).resolve().parents[2]
lab=root/'artifacts/figure_fit/lab'
pub=root/'docs/design/character_fit/evidence'
base=lab/sys.argv[1]
names=['wave','brace','signature']
titles=['抬臂屈肘','前倾双臂前伸','高抬膝摆臂']
def load(folder):
    a=json.loads((folder/'report.json').read_text())
    a.update(json.loads((folder/'hits.json').read_text()))
    assert a['quad_fallbacks']==0 and a['controls']==2527 and a['contact_nodes']==9394
    return a
def series(path,n):
    rows=[load(path/f'f{j}') for j in range(n+1)]
    assert rows[-1]['ms']==250 and rows[0]['display_target']==0
    return rows
data={name:series(base/name,10) for name in names}
def text(im,x,y,s,size,color='#213748'):
    ImageDraw.Draw(im).text((x,y),s,font=ImageFont.truetype('msyh.ttc',size),anchor='mm',fill=color)
def panel(im,x,y,folder,m,w,h,wire=False):
    pic=Image.open(folder/('rear.png' if wire else 'view.png'))
    im.paste(pic.resize((w,h),Image.Resampling.LANCZOS),(x,y))
    msg=f"最大跟踪误差  {m['collider_max_mm']:.2f} mm" if not wire else f"边长变化 P90   {m['edge_p90_pct']:.2f}%"
    text(im,x+w//2,y+h+23,msg,20,'#9b3826' if not wire and m['display_target'] else '#226356')
for wire in (False,True):
    im=Image.new('RGB',(1456,1584),'#f8f6ef')
    for i,name in enumerate(names):
        x=480*i+8
        text(im,x+240,36,titles[i],29)
        for r,j in enumerate([3,5,10]):
            y=74+r*502
            panel(im,x,y,base/name/f'f{j}',data[name][j],478,448,wire)
            text(im,x+64,y+26,f'{j*25} ms',19)
    im.save(pub/('bs-motion-wire.png' if wire else 'bs-motion.png'))
    im.thumbnail((870,960))
    im.save(base/('wire-small.png' if wire else 'small.png'))
for j in range(11):
    im=Image.new('RGB',(1920,780),'#f8f6ef')
    text(im,960,38,f'侦探   /   衬衫动态测试      +{25*j} ms      慢放 ×10',31)
    for i,name in enumerate(names):
        x=i*640
        panel(im,x,74,base/name/f'f{j}',data[name][j],640,600)
        text(im,x+320,746,titles[i]+'    相交三角形对  '+str(data[name][j]['display_target']),24)
    im.save(base/f'frame{j}.png')
subprocess.run([sys.argv[2],'-v','error','-y','-framerate','4','-i',base/'frame%d.png','-vf','tpad=stop_mode=clone:stop_duration=1','-c:v','libx264','-threads','3','-crf','16','-pix_fmt','yuv420p','-movflags','+faststart',pub/'bs-motion.mp4'],check=True)
if len(sys.argv)>3:
    fine=lab/sys.argv[3]/'wave'
    data['wave30']=series(fine,30)
    im=Image.new('RGB',(1456,1078),'#f8f6ef')
    for k,j in enumerate([4,5,10]):
        x=8+480*k
        text(im,x+240,36,f'{j*25} ms',28)
        assert (base/'wave'/f'{j}.bin').read_bytes()==(fine/f'{3*j}.bin').read_bytes()
        for row,(folder,label,num) in enumerate([(base/'wave','wave',j),(fine,'wave30',3*j)]):
            y=74+row*502
            panel(im,x,y,folder/f'f{num}',data[label][num],478,448)
            text(im,x+70,y+26,'30 步' if row else '10 步',21)
    im.save(pub/'bs-motion-step.png')
    (pub/'bs-motion.json').write_text(json.dumps(data,indent=2,allow_nan=False)+'\n')
for name,rows in data.items():
    print(name,'first intersection ms',next((a['ms'] for a in rows if a['display_target']),None),'peak tracking mm',max(a['collider_max_mm'] for a in rows),'max gap',max(a['max_gap_mm'] for a in rows),'converged',sum(a['last_residue']<=.025 for a in rows))
