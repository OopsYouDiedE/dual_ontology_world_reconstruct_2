"""Build labeled contact sheets and machine-readable results from audited trials."""
from PIL import Image,ImageDraw,ImageFont
import json,sys
from cloth_trial import lab
d=lab/'clothTrial'
out=lab.parents[2]/'docs/design/character_fit/evidence'
def font(n):return ImageFont.truetype('msyh.ttc',n)
results={}
def plate(name,columns):
    W=576
    page=Image.new('RGB',(W*len(columns),1960),'#e9e4dc')
    pen=ImageDraw.Draw(page)
    for j,(key,title) in enumerate(columns):
        x=j*W
        r={**json.loads((d/key/'shared.json').read_text()),**json.loads((d/key/'collisions.json').read_text())}
        results[key]=r
        pen.rectangle((x,0,x+W-1,159),fill=['#222f3c','#32485b'][j%2])
        pen.text((x+22,14),title,font=font(31),fill='white')
        pen.text((x+22,71),f"人体交叉  {r['contact_skin']}    布片内部交叉  {r['interior_pairs']}",font=font(23),fill='#ffe7b0')
        pen.text((x+22,112),f"边长偏差 P90  {r['edge_p90_pct']:.2f}%     缝隙 P95  {r['gap_p95_mm']:.2f} mm",font=font(21),fill='#e1edf4')
        for i in range(3):
            page.paste(Image.open(d/key/f'view{i}.png').convert('RGB'),(x,160+600*i))
        pen.line((x,0,x,page.height),width=2,fill='white')
    page.save(out/('cloth-trials-'+name+'.png'))
plate('bs',[('initial','初始套版'),('old','BS-Cloth  原过滤'),('filtered','BS-Cloth  局部过滤')])
plate('vbd',[('vbd','VBD  最近点缝合'),('projected','VBD  插值缝合 · 3 mm'),('fine','VBD  插值缝合 · 5 mm')])
plate('duration',[(f'frame{i}',f'VBD  /  {i//2} ms') for i in [96,288,480]])
plate('proxy',[('proxy','固定人体网格  /  0.6 mm'),('wide','1.4 mm  /  48 ms'),('wideEnd','1.4 mm  /  240 ms')])
if 'starkBody' in sys.argv:
    plate('main',[('filtered','BS-Cloth  局部过滤'),('proxy','Newton VBD  固定网格'),('starkBody','STARK  人体接触')])
    plate('stark',[('initial','初始套版'),('stark','STARK  固定缝点 · 无人体'),('starkBody','STARK  人体接触')])
for k in ['stark','frame192','frame384']:
    results[k]={**json.loads((d/k/'shared.json').read_text()),**json.loads((d/k/'collisions.json').read_text())}
(out/'cloth-trials.json').write_text(json.dumps(results,indent=2)+'\n')
