"""Compare two integrations at identical step size and exactly matched poses."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import json,sys,subprocess,re
import numpy as np
root=Path(__file__).resolve().parents[2]
lab=root/'artifacts/figure_fit/lab'
pub=root/'docs/design/character_fit/evidence'
fast,slow=[lab/tag/'wave' for tag in sys.argv[1:3]]
def setup(p):
    cfg=(p/'config.yaml').read_text()
    assert 'timestep: 0.008333333333' in cfg
    return re.sub(r'(length|max_steps): \d+',r'\1: N',cfg)
assert setup(fast)==setup(slow)
for part in ('models','seam'):
    for file in (fast/part).glob('*.yaml'):
        assert file.read_bytes()==(slow/part/file.name).read_bytes()
def positions(path):
    return np.array([r.split()[1:] for r in path.read_text().splitlines() if r.startswith('v ')],float)
def collect(p,n):
    # The final patch is the raised arm's barrel cuff. Follow the same
    # transverse band of target skin vertices through the entire motion.
    part,h,w=json.loads((p/'layout.json').read_text())[-1]
    assert part==9
    count=((h-2)*3+1)*((w-2)*3+1)
    def center(d):
        return np.fromfile(d/'cloth.xyz','<f4').reshape(-1,3)[-count:].mean(0)
    c0=center(p/'f0')
    v0=positions(p/'models/poses/0.obj')
    band=(abs(v0[:,2]-.908)<.018)&(v0[:,0]>.24)
    assert band.sum()>10 and c0[0]>.24
    rows=[]
    for j in range(n+1):
        d=p/f'f{j}'
        m=json.loads((d/'report.json').read_text())
        m.update(json.loads((d/'hits.json').read_text()))
        assert abs(m['ms']-1000*j/120)<.0001
        assert sum(m['by_panel'].values())==m['display_target']
        assert m['quad_fallbacks']==0
        arm=positions(p/f'models/poses/{j}.obj')[band].mean(0)
        m['cuff_to_skin_center_mm']=float(np.linalg.norm(center(d)-arm)*1000)
        rows.append(m)
    print(p.parent.name, 'first hits',next(((i,m['by_panel']) for i,m in enumerate(rows) if m['display_target']),None),
          'hit frames',sum(bool(m['display_target']) for m in rows),'converged',sum(m['last_residue']<=.025 for m in rows),
          'max gap',max(m['max_gap_mm'] for m in rows),'max tracking',max(m['collider_max_mm'] for m in rows))
    return rows
a,b=collect(fast,30),collect(slow,120)
def text(im,x,y,s,sz=21,c='#233744'):
    ImageDraw.Draw(im).text((x,y),s,font=ImageFont.truetype('msyh.ttc',sz),anchor='mm',fill=c)
def panel(im,x,y,w,h,p,j,m,wire=False):
    pic=Image.open(p/f'f{j}'/('rear.png' if wire else 'view.png'))
    im.paste(pic.resize((w,h),Image.Resampling.LANCZOS),(x,y))
    text(im,x+68,y+27,f"{m['ms']:.0f} ms")
    if wire:
        label=f"边长变化 P90   {m['edge_p90_pct']:.2f}%"
    else:
        label=f"跟踪误差 {m['collider_max_mm']:.2f} mm    相交 {m['display_target']} 对"
    text(im,x+w//2,y+h+25,label,20,'#9e4027' if not wire and m['display_target'] else '#236257')
for j in range(31):
    assert (fast/f'models/poses/{j}.obj').read_bytes()==(slow/f'models/poses/{4*j}.obj').read_bytes()
    im=Image.new('RGB',(1920,738),'#f8f6ef')
    for k,(p,i,m,title) in enumerate([(fast,j,a[j],'快速   /   0.25 秒'),(slow,4*j,b[4*j],'慢速   /   1 秒'),(slow,4*j,b[4*j],'慢速   /   背面网格')]):
        text(im,320+k*640,38,title,28)
        panel(im,k*640,76,640,600,p,i,m,k==2)
    im.save(slow/f'frame{j}.png')
for wire in [False,True]:
    im=Image.new('RGB',(1456,1156),'#f8f6ef')
    for r,(p,rows,scale,title) in enumerate([(fast,a,1,'快速抬臂    /    0.25 秒'),(slow,b,4,'慢速抬臂    /    1 秒')]):
        text(im,728,39+r*578,title,29)
        for k,j in enumerate([10,15,30]):
            i=scale*j
            panel(im,8+k*480,78+r*578,478,448,p,i,rows[i],wire)
    im.save(pub/('bs-speed-wire.png' if wire else 'bs-speed.png'))
    im.thumbnail((960,780))
    im.save(slow/('small-wire.png' if wire else 'small.png'))
subprocess.run([sys.argv[3],'-v','error','-y','-framerate','6','-i',slow/'frame%d.png','-vf','tpad=stop_mode=clone:stop_duration=1','-c:v','libx264','-threads','3','-crf','16','-pix_fmt','yuv420p','-movflags','+faststart',pub/'bs-speed.mp4'],check=True)
(pub/'bs-speed.json').write_text(json.dumps({'wave30':a,'wave120':b},indent=2,allow_nan=False)+'\n')
