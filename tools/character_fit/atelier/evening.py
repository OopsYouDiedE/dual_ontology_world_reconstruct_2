"""Tailcoats, jackets and the waistcoat over the completed underlayers."""
from pressed import *
from layers import main_parts
from coats import coat

def lineup(key,final=False):
    b=Body(key).take()
    n=coat(b,b.i==3 and not final)
    n.detail['locked']=True
    n.detail['midpoint_barriers']=True
    pad=(2.55,3.45) if b.i>=2 else ((2.36,2.36) if b.i==1 else (2.45,3.55))
    obs=[Obstacle(b.skin)]+[Cloth(*garment(b,k),gap) for k,gap in zip(main_parts[b.i],pad)]
    if final and b.i==3:obs.append(Cloth(*garment(b,'vest'),gap=2.5))
    opt=dict(steps=8,dt=.005 if b.i<2 else .004,spacing=32 if b.i<2 else 35,extra=.76,timeout=1250)
    return n,obs,opt

def fitting(key,d,mode,update=None):
    n,obs,opt=lineup('lucian' if key=='frock' else key,key=='frock')
    b=n.body
    d=work/d/key
    if update:opt.update(update)
    if mode=='solve':
        draw(n)
        x=execute(n,d,obs,**opt)
    elif mode=='publish':
        x=publish(n,d,obs)
    elif mode=='pre':
        d.mkdir(exist_ok=True,parents=True)
        reg=Registry(n,obs)
        x=close(reg,extra=opt['extra'],verbose=True)
        print(key,watertest(n,x,obs),flush=True)
        from inspect_fit import inspect
        inspect(BS(n,obs,x,opt['spacing'],reg.contacts))
        draw(n,d/'flat.png')
        np.save(d/'reg.npy',x)
    else:raise ValueError(mode)
    s=Scene(b,d/'preview')
    for o in obs[1:]:s.add(o.n,o.x)
    if b.i==2:s.add(*garment(b,'stockings'))
    s.add(n,x)
    z,span=([961,941,859,984][b.i],[1839,1858,1680,1893][b.i])
    c=views(580,1130,z,span,[0,42,180,-34])
    c[-1].update(clay=True,wire=True,stitches=True,model=False)
    tile(s.render(c),4,(out/(b.key+'-'+n.key+'.png')) if mode=='publish' else d/'view.png')

if __name__=='__main__':
    tag,mode,*keys=sys.argv[1:]
    for key in keys or actors:
        try:fitting(key,tag,mode)
        except Exception:
            traceback.print_exc()
            if len(keys)==1:raise
