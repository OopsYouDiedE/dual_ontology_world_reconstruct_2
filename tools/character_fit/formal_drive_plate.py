"""Pair project references with orthographic proofs. No retouching or body warps."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import json,shutil
root=Path(__file__).resolve().parents[2]
src=root/'docs/design/character_fit'
out=src/'evidence'
d=root/'artifacts/figure_fit/formal-trim'
font=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',26)
small=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',21)
def panel(name,index,count):
    img=Image.open(name).convert('RGB')
    w=img.width/count
    return img.crop((round(w*index),0,round(w*(index+1)),img.height))
def board(key,names,refs):
    page=Image.new('RGB',(1800,1780),'#fcf4e6')
    pen=ImageDraw.Draw(page)
    for i,(title,(path,index)) in enumerate(zip(names,refs)):
        x=i*450
        pen.rectangle((x,0,x+449,63),fill=['#252f3f','#354152'][i%2])
        pen.text((x+20,12),title,font=font,fill='white')
        for j,img in enumerate([panel(src/(path+'.png'),index,4),panel(d/(key+'.png'),i,4)]):
            y=64+858*j
            img=img.resize((round(img.width*810/img.height),810),Image.Resampling.LANCZOS)
            page.paste(img,(x+(450-img.width)//2,y))
            pen.rectangle((x,y+810,x+449,y+857),fill=['#ebddc8','#d7e1df'][j])
            pen.text((x+18,y+818),['原画','模型  /  SOMA-X'][j],font=small,fill='#313943')
        pen.line((x,0,x,1780),fill='white',width=3)
    page.save(out/('formal-drive-'+key+'.png'))
board('angles',['01    衬衫','02    外套正面','03    侧面','04    背面'],
      [('plates/detective',1),('plates/detective',0),('plates/turn_detective',0),('plates/turn_detective',1)])
board('knee',['01    抬膝正面','02    斜前','03    侧面','04    斜后'],[('studies/detective_pose',i) for i in range(4)])
for k in ['test','poses']:shutil.copyfile(d/(k+'.png'),out/('formal-drive-'+k+'.png'))
data=json.loads((out/'formal-drive.json').read_text())
final=[v for k,v in data.items() if k.startswith('correct')]
assert len(final)==52 and not any(n for v in final for k,n in v.items() if '-' in k)
print(data['correctwalk0'])
for method in ('nearest','local','smooth','hinge','hybrid','correct'):
    trials=[v for k,v in data.items() if k.startswith(method) and k.endswith(('6','12'))]
    assert len(trials)==8
    hits=[(k,n) for v in trials for k,n in v.items() if '-' in k]
    print(method,sum(n for k,n in hits if 'skin' in k),sum(n for k,n in hits if 'skin' not in k and 'trim' not in k),
          sum(n for k,n in hits if 'trim' in k and 'skin' not in k),sum(v['p95'] for v in trials)/8)
