"""Run the final static layers in wearing order using true fixed KKT supports."""
from pressed import *
from layers import main_parts
from workwear import overalls
from drape import Tuck

def locked(n):
    n.detail['locked']=True
    return n

def inner(b):
    return locked(pleated(b) if b.i==2 else inside(b))

def inside_clothes(b):
    return main_parts[b.i]+(['stockings'] if b.i==2 else [])

def upper_done(b,n,x):
    if b.i==1:return x
    y=fasten(n,x)
    return tuck(n,y) if b.i==2 else y

def lower_block(b):
    return locked([pants,overalls,skirt_on,pants][b.i](b))

def blockers(b,n,x,socks=None):
    skin=Obstacle(b.skin)
    if b.i==1:return [skin,Obstacle(b.shoes,'shoes','both',3.),Wrap(n,x,2.8,lo=-128,hi=49,blocks=('front','back'))]
    if b.i==2:return [skin,Wrap(n,x,3.6,lo=-95,hi=30,blocks=('front','back')),Cloth(*socks)]
    return [skin,Tuck(n,x,2.5),Obstacle(b.shoes,'shoes','both',3.)]

def accept(n,x,obs,d):
    info=json.loads((d/'result.json').read_text(encoding='utf8'))
    assert info['solver'].startswith('atelierFixed')
    assert info['residual']<.025 and info['pre_ccd']==0 and info['ccd_limits']==0
    assert info['fixed_error_mm'][-1]<.001
    m=watertest(n,x,obs)
    assert not any(m[k] for k in ['self',*[o.label for o in obs]]),m
    print('validated',n.key,m,flush=True)
    return x

def calculate(n,obs,d,**params):
    locked(n)
    if not (d/'sewn.npy').exists():
        x=execute(n,d,obs,timeout=1400,**params)
    else:
        data=np.load(d/'placement.npz')
        assert np.allclose(n.flat,data['flat']) and np.allclose(n.guide,data['guide'])
        x=np.load(d/'sewn.npy')
    return accept(n,x,obs,d)

def clothes(key,tag,mode='solve'):
    b=Body(key).take()
    f=work/tag/key
    top=f/'first'
    skin=Obstacle(b.skin)
    n=inner(b)
    params=[dict(steps=10,dt=.004),dict(steps=8,dt=.006),dict(steps=7,dt=.005,extra=.96),dict(steps=9,dt=.005)][b.i]
    x=calculate(n,[skin],top,**params)
    v=upper_done(b,n,x)
    accept(n,v,[skin],top)
    socks=None
    if b.i==2:
        g=stockings(b)
        y=calculate(g,[skin],f/'socks',steps=10,dt=.008)
        socks=g,y
    obs=blockers(b,n,v,socks)
    second=lower_block(b)
    bottom=f/('band' if b.i==2 else 'second')
    if b.i==2:second.detail['midpoint_barriers']=True
    opt=dict(steps=10,dt=.006,spacing=34) if b.i==1 else dict(steps=9,dt=.006,extra=1.4 if b.i==2 else .86)
    if b.i==1:
        # The bib and crossed straps need two-sided contact against the
        # actual tank. At the free hem, switch to the tucked waist envelope
        # when transferring the solved displacement.
        if not (bottom/'sewn.npy').exists():
            execute(second,bottom,obs[:2]+[Obstacle(merge(v,n.tri),'tank',gap=2.8)],**opt)
        y=finish(second,bottom,obs)
        accept(second,y,obs,bottom)
    else:y=calculate(second,obs,bottom,**opt)
    layers=[(n,v,top,[skin]),(second,y,bottom,obs)]
    if socks:layers.append((*socks,f/'socks',[skin]))
    save(b,layers,f,mode)

def save(b,layers,f,mode):
    folder=out/'wardrobe' if mode=='publish' else f/'product'
    folder.mkdir(exist_ok=True,parents=True)
    s=Scene(b,f/'ready')
    for n,x,d,obs in layers:
        deposit(n,x,d,obs,folder)
        s.add(n,x)
    c=views(568,1116,[881,912,820,928][b.i],[1880,1910,1740,1950][b.i],[0,45,180,-36])
    c[-1].update(model=False,clay=True,stitches=True,wire=True)
    tile(s.render(c),4,folder/(b.key+'-layers.png'))

def deposit(n,x,d,obs,folder):
    accept(n,x,obs,d)
    info=json.loads((d/'result.json').read_text(encoding='utf8'))
    src=np.load(d/'placement.npz')
    assert np.allclose(n.flat,src['flat'],atol=1e-6) and np.allclose(n.guide,src['guide'],atol=1.e-6)
    prior=np.load(d/'sewn.npy')
    if not np.array_equal(x,prior):
        info['prior_to_dressing']=info['finish']
        info['dressing_mm']=percentiles(norm(x-prior))
    info['finish']=watertest(n,x,obs)
    info['cuts']=len({p.parent for p in n.panels.values()})
    info['domains']=len(n.panels)
    info['seams']=n.report()
    info['paired_intervals']=all(len(s.a)==len(s.b) for s in n.joins)
    info['positive_quads']=all(float(orient2(n.flat[p.g]).min())>0 for p in n.panels.values())
    assert info['positive_quads'] and info['paired_intervals']
    key=n.body.key+'-'+n.key
    draw(n,folder/(key+'-flat.png'))
    pack(n,x,folder/'mesh')
    (folder/(key+'.json')).write_text(json.dumps(info,indent=2,ensure_ascii=False)+'\n',encoding='utf8')
    n2,v=unpack(n.body,n.key,folder/'mesh')
    assert np.array_equal(x,v) and np.array_equal(n.flat,n2.flat)

if __name__=='__main__':
    tag,mode,*keys=sys.argv[1:]
    for k in keys or actors:
        try:clothes(k,tag,mode)
        except Exception:
            traceback.print_exc()
            if len(keys)==1:raise
