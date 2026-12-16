"""Reproduce and publish the four inner looks plus the tucked second layer."""
import os,sys,json
os.environ['OPENBLAS_NUM_THREADS']='1'
from flow import *
from workwear import overalls
from drape import Tuck
from net import orient2
from paper import draw
from package import pack,unpack

def publish(n,d,obs,folder=out):
    src=np.load(d/'placement.npz')
    assert np.allclose(src['flat'],n.flat,atol=1e-6) and np.allclose(src['guide'],n.guide,atol=1e-6)
    x=np.load(d/'sewn.npy')
    stats=json.loads((d/'result.json').read_text(encoding='utf8'))
    stats['finish']=watertest(n,x,obs)
    stats['formation']=watertest(n,src['registered'],obs,False)
    stats['paired_intervals']=all(len(s.a)==len(s.b) for s in n.joins)
    stats['positive_quads']=all(float(orient2(n.flat[p.g]).min())>0 for p in n.panels.values())
    stats['cuts']=len({p.parent for p in n.panels.values()})
    stats['domains']=len(n.panels)
    stats['vertices']=len(x)
    stats['quads']=len(n.quad)
    stats['seams']=n.report()
    print(n.body.key,n.key,stats['finish'],stats['residual'],flush=True)
    assert stats['positive_quads'] and stats['paired_intervals']
    assert not any(stats['finish'][k] for k in ['self',*[o.label for o in obs]])
    assert stats['residual']<.025 and stats['ccd_limits']==0 and not stats.get('pre_ccd',0)
    key=n.body.key+'-'+n.key
    draw(n,folder/(key+'-flat.png'))
    pack(n,x,folder/'mesh')
    (folder/(key+'.json')).write_text(json.dumps(stats,indent=2,ensure_ascii=False)+'\n',encoding='utf8')
    return x

def look(key,base=None):
    b=Body(key).take()
    path=work/base/key if base else None
    skin=Obstacle(b.skin)
    first=inside(b)
    d=path/'top' if path else work/('inside03' if key=='hale' else 'inside02')/key
    if path:
        execute(first,d,[skin],steps=8 if key=='hale' else 9,dt=.006 if key=='hale' else .005)
    x=publish(first,d,[skin])
    second={'hale':overalls,'quer':skirt}.get(key,pants)(b)
    if key=='hale':
        obs=[skin,Obstacle(b.shoes,'shoes','both',3.),Obstacle(merge(x,first.tri),'tank',gap=2.8)]
    else:
        obs=[skin,Tuck(first,x,2.5)]
        if key=='quer':
            socks=stockings(b)
            d=path/'stockings' if path else work/'proofC/stockings'
            if path:fit_stockings(socks,d)
            v=publish(socks,d,[skin])
            obs.append(Obstacle(merge(v,socks.tri),'stockings'))
        else:obs.append(Obstacle(b.shoes,'shoes','both',3.))
    d=path/'bottom' if path else work/'bottom01'/('overalls' if key=='hale' else key)
    if path:
        if key=='hale':execute(second,d,obs,steps=10,dt=.006,spacing=34)
        else:execute(second,d,obs,steps=9,dt=.006,extra=.86)
    y=publish(second,d,obs)
    sc=Scene(b,d/'layers')
    for garment in [first.key,second.key]+(['stockings'] if key=='quer' else []):
        sc.add(*unpack(b,garment))
    c=views(586,1180,[881,912,820,928][b.i],[1880,1910,1740,1950][b.i],[0,45,180,-36])
    c[-1].update(model=False,clay=True,stitches=True,wire=True)
    tile(sc.render(c),4,out/(key+'-base.png'))

def fit_stockings(n,d):
    from fem import fit
    fit(n,[Obstacle(n.body.skin)],d,10)

if __name__=='__main__':
    for k in sys.argv[2:] or actors:
        look(k,None if sys.argv[1]=='--publish' else sys.argv[1])
