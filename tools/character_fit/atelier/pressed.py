"""From the open-slit and untucked stages to buttoned, wearable underlayers."""
import os
os.environ['OPENBLAS_NUM_THREADS']='1'
from basis import *
from fasten import fasten
from waist import pleated,tuck,skirt_on
from layers import Cloth,Wrap
from body import section,profile
from paper import font
from PIL import Image,ImageDraw
from pathlib import Path

fitted=out/'fit'

def garment(b,name):
    folder=fitted if (fitted/'mesh'/(b.key+'-'+name+'.npz')).exists() else out
    return unpack(b,name,folder/'mesh')

def closed(b,path=None):
    fitted.mkdir(exist_ok=True)
    query=b.i==2
    if query:
        n=pleated(b)
        d=(path or work/'tuck03')/'blouse'
        if path:execute(n,d,[Obstacle(b.skin)],steps=7,dt=.005,spacing=33,extra=.96)
        data=np.load(d/'placement.npz')
        assert np.allclose(n.flat,data['flat']) and np.allclose(n.guide,data['guide'])
        info=json.loads((d/'result.json').read_text(encoding='utf8'))
        x=np.load(d/'sewn.npy')
    else:
        n,x=unpack(b,'shirt')
        info=json.loads((out/(b.key+'-shirt.json')).read_text(encoding='utf8'))
    obs=[Obstacle(b.skin)]
    assert info['residual']<.025 and not (info['ccd_limits'] or info.get('pre_ccd',0))
    y=fasten(n,x)
    if query:y=tuck(n,y)
    else:
        obs.append(Cloth(*unpack(b,'pants')))
    key=b.key+'-'+n.key
    info['before_buttons']=info['finish']
    info['finish']=watertest(n,y,obs)
    info['after_fem']=['sleeve opening fastened']+(['waist stay pressure'] if query else [])
    info['dressing_mm']=percentiles(norm(y-x))
    info['seams']=n.report()
    info['paired_intervals']=all(len(j.a)==len(j.b) for j in n.joins)
    info['positive_quads']=all(float(orient2(n.flat[p.g]).min())>0 for p in n.panels.values())
    info['domains']=len(n.panels)
    print(key,info['finish'],flush=True)
    assert info['positive_quads'] and info['paired_intervals']
    assert not any(info['finish'][k] for k in ['self',*[o.label for o in obs]])
    (fitted/(key+'.json')).write_text(json.dumps(info,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    draw(n,fitted/(key+'-flat.png'))
    pack(n,y,fitted/'mesh')
    return n,y

def compare(b):
    groups=[]
    for index in (0,1):
        s=Scene(b,work/'check'/b.key/('waist'+str(index)))
        for typ in ('blouse','skirt','stockings'):
            s.add(*(garment if index else unpack)(b,typ))
        groups.append(s.render(views(565,764,1145,782,[0,51,90,180])))
    pics=[groups[j][i] for i in (0,1,2,3) for j in (0,1)]
    ir=Image.new('RGB',(2260,1664),'#f8f3e7')
    d=ImageDraw.Draw(ir)
    for j,p in enumerate(pics):
        row,c=divmod(j,4)
        x=c*565;y=row*832
        ir.paste(p,(x,y+68))
        d.text((x+24,y+13),['正面','斜前','侧面','背面'][j//2]+('   /   原版' if j%2==0 else '   /   浅腰褶'),font=font(29,True),fill='#374650' if not j%2 else '#116957')
        if c==2:d.line([x,y,x,y+832],fill='#c69d69',width=3)
    ir.save(fitted/'quer-waist.png')
    for z in [1214,1120,1100,1083,1070]:
        row=[]
        for from_disk in [unpack,garment]:
            n,x=from_disk(b,'blouse')
            p=max(section(x[n.tri],z+.114),key=lambda q:np.ptp(q[:,0]))
            row.append(round(profile(p[:,:2])[-1],2))
        print(z,row)

def make(key,path=None):
    b=Body(key).take()
    n,x=closed(b,path)
    if b.i==2:
        m=skirt_on(b)
        obs=[Obstacle(b.skin),Wrap(n,x,2.45,lo=-75,hi=27,blocks=('front','back')),Cloth(*unpack(b,'stockings'))]
        d=(path or work/'tuck03')/'skirt'
        if path:execute(m,d,obs,steps=9,dt=.006,extra=.75)
        u=publish(m,d,obs,fitted)
        compare(b)

if __name__=='__main__':
    for key in ['quer','detective','lucian']:
        make(key,work/sys.argv[1] if key=='quer' and len(sys.argv)>1 else None)
