"""Sequential offline dressing and exact post-transfer checks. No runtime imports."""
import os
os.environ['OPENBLAS_NUM_THREADS']='1'
from pathlib import Path
from locked import *
from extras import *
from coats import coat
from inspect_fit import inspect
from audit import crossing,internal

# Input order is physical. Large accessories are real separate pattern nets.
order={
 'detective':['shirt','pants','belt','tailcoat','tie'],
 'hale':['tank','overalls','belt','jacket','towel'],
 'quer':['blouse','skirt','stockings','jacket','overlap','belt','scarf'],
 'lucian':['shirt','pants','spats','vest','frock','cape','cravat']}
pieces=['belt','tie','towel','spats','overlap','scarf','cape','cravat']

def dependencies(b,key):
    # Keep independent branches (shoe covers, headwear) out of torso registration.
    info={
      'belt':main_parts[b.i]+(['jacket','overlap'] if b.i==2 else []),
      'spats':['shirt','pants'],
      'tie':['shirt','pants','belt','tailcoat'],
      'towel':['tank','overalls','belt','jacket'],
      'tailcoat':['shirt','pants','belt'],
      'jacket':main_parts[b.i]+(['belt'] if b.i==1 else []),
      'overlap':['blouse','skirt','jacket'],
      'scarf':['blouse','jacket','overlap'],
      'vest':['shirt','pants'],
      'frock':['shirt','pants','vest'],
      'cape':['shirt','vest','frock'],
      'cravat':['shirt','vest','frock','cape']}
    return info[key]

def foundation(b,tag=None):
    return work/(tag or ('lock02' if b.i==0 else 'lock01'))/b.key/'product'

def latest(b,fixture,name):
    base=fixture if (fixture/'mesh'/(b.key+'-'+name+'.npz')).is_file() else foundation(b)
    return unpack(b,name,base/'mesh')

def configure(b,kind,items):
    n=None
    opt=dict(extra=.85,steps=8,dt=.005,spacing=23)
    obs=[Obstacle(b.skin)]
    if kind in ['tailcoat','jacket','vest','frock']:
        n=coat(b,kind=='vest')
        assert n.key==kind
        tolerance=(2.45,3.55) if b.i==0 else ((2.45,3.2) if b.i==1 else (2.55,3.45))
        for j,(q,x) in enumerate(items):
            if q.key=='belt':obs.append(Wrap(q,x,3.,lo=-57,hi=10))
            else:obs.append(Cloth(q,x,tolerance[min(j,1)] if j<2 else 2.6))
        if kind=='frock':obs.append(Obstacle(merge(b.v,b.faces('hair')),'hair','both',2.2))
        opt=dict(steps=8,dt=.005 if b.i<2 else .004,spacing=32 if b.i==0 else 35,extra=.76)
    else:
        shapes=dict(belt=belt,tie=tie,towel=towel,spats=spats,overlap=doublebreast)
        if kind in ('scarf','cape','cravat'):
            from neckwear import scarf,cape,cravat
            shapes.update(scarf=scarf,cape=cape,cravat=cravat)
        n=shapes[kind](b,items)
        for q,x in items:
            if kind=='spats' and q.key=='shirt':continue
            obs.append(Obstacle(merge(x,q.tri),q.key,'both',2.6 if kind=='spats' else (4. if kind=='scarf' else 2.)))
        if kind in ('scarf','cape','cravat'):
            obs.append(Obstacle(merge(b.v,b.faces('hair')),'hair','both',1.85))
        if kind=='spats':obs.append(Obstacle(b.shoes,'shoes','both',2.3))
        opt.update(dict(belt=dict(spacing=25,dt=.004,steps=6,extra=.93),
                        tie=dict(spacing=19,steps=9),spats=dict(spacing=19,extra=.9),
                        towel=dict(spacing=19,steps=10),overlap=dict(spacing=22,dt=.004),
                        cape=dict(spacing=28),cravat=dict(spacing=16,dt=.004),scarf=dict(spacing=21,dt=.004))[kind])
    locked(n)
    return n,obs,opt

def see(b,s,d,key):
    z,span=([881,912,820,928][b.i],[1880,1910,1740,1950][b.i])
    if key=='spats':span,z=329,142
    if key=='belt':span,z=546,b.waist+33
    if key in ('scarf','cape','vest','cravat','tie','overlap'):span,z=850,b.waist+219
    if key=='towel':span,z=780,b.waist-89
    c=views(575,1030,z,span,[0,40,180,-36]) if span>1000 else views(620,746,z,span,[0,40,180,-36])
    c[-1].update(model=False,clay=True,wire=True,stitches=True)
    tile(s.render(c),4,d/(key+'-view.png'))

def fitone(b,kind,fixture,mode,variant='',changes=None):
    deps=dependencies(b,kind)
    items=[latest(b,fixture,key) for key in deps]
    n,obs,opt=configure(b,kind,items)
    opt.update(changes or {})
    d=fixture/(kind+variant)
    if mode=='pre':
        d.mkdir(exist_ok=True,parents=True)
        reg=Registry(n,obs)
        x=close(reg,extra=opt['extra'],verbose=True)
        print(b.key,kind,watertest(n,x,obs),flush=True)
        if not watertest(n,x,obs,False)['self']:
            inspect(BS(n,obs,x,opt['spacing'],reg.contacts))
        np.save(d/'reg.npy',x)
        draw(n,d/(kind+'-flat.png'))
    else:
        fixture.mkdir(exist_ok=True,parents=True)
        draw(n,fixture/(b.key+'-'+kind+'-flat.png'))
        x=calculate(n,obs,d,**opt)
        deposit(n,x,d,obs,fixture)
    s=Scene(b,d/'preview')
    catalog=dict(zip(deps,items))
    for key in order[b.key][:order[b.key].index(kind)]:
        if key in catalog:pair=catalog[key]
        elif key in inside_clothes(b) or (fixture/'mesh'/(b.key+'-'+key+'.npz')).exists():
            pair=latest(b,fixture,key)
        else:continue
        s.add(*pair,ink=mode!='pre')
    s.add(n,x)
    see(b,s,d,kind)
    return n,x

def run(tag,mode,*requests):
    failed=[]
    for req in requests:
        key,*styles=req.split('/')
        b=Body(key).take()
        for piece in styles:
            try:fitone(b,piece,work/tag/key,mode,'-pre' if mode=='pre' else '')
            except Exception:
                traceback.print_exc()
                if len(requests)==1 and len(styles)==1:raise
                failed.append(key+'/'+piece)
                break
    if failed:raise RuntimeError('Unfinished fittings: '+', '.join(failed))

if __name__=='__main__':run(*sys.argv[1:])
