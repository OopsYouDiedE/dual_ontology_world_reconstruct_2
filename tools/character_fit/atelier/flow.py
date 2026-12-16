"""Offline fitting stages, each in a new case directory. Never modify input captures."""
import os,sys,json,traceback
os.environ['OPENBLAS_NUM_THREADS']='1'
from body import np,work,out,Body,norm,merge,actors
from drape import Registry,Obstacle,metrics
from audit import watertest,safe_finish
from separate import close
from fem import BS,percentiles
from upper import inside
from lower import pants,skirt,stockings
from paper import draw
from scene import Scene,tile,views
from package import unpack,pack

def execute(n,d,obs,steps=8,dt=.008,spacing=33,extra=1.1,fabric=None,strict=True,timeout=900):
    print('START',n.body.key,n.key,d.name,flush=True)
    reg=Registry(n,obs)
    x=close(reg,extra=extra,verbose=True)
    stats=watertest(n,x,obs)
    print('ready',stats,flush=True)
    if strict and any(stats[k] for k in ['self',*[o.label for o in obs]]):
        d.mkdir(parents=True,exist_ok=False)
        np.save(d/'reject.npy',x)
        raise RuntimeError('Placement failed intersection test')
    bs=BS(n,obs,x,spacing,reg.contacts)
    raw,info=bs.run(d,steps,fabric=fabric,dt=dt,timeout=timeout)
    info['placement']=stats
    info['hinges']=len(reg.contacts)
    info['mean_contact_spacing']=spacing
    info['registration_pad']=extra
    (d/'solve.json').write_text(json.dumps(info,indent=2))
    return finish(n,d,obs,reg=reg)

def finish(n,d,obs,reg=None):
    data=np.load(d/'placement.npz')
    assert np.allclose(n.flat,data['flat']) and np.allclose(n.guide,data['guide'])
    x=data['registered']
    raw=np.load(d/'raw.npy')
    info=json.loads((d/'solve.json').read_text())
    in_memory=reg is not None
    reg=reg or Registry(n,obs)
    if in_memory and len(reg.contacts):
        np.savez_compressed(d/'contacts.npz',pairs=np.array([(a,b) for a,b,N,H in reg.contacts]),
                            normal=np.array([N for a,b,N,H in reg.contacts]),gap=np.array([H for a,b,N,H in reg.contacts]))
    elif (d/'contacts.npz').is_file():
        table=np.load(d/'contacts.npz')
        reg.contacts=list(zip(*table['pairs'].T,table['normal'],table['gap']))
    if n.detail.get('strain_transfer'):
        from strain import Material
        # Fit the actual spline displacement with fixed registered supports,
        # a principal strain penalty and full triangle contacts.
        mat=Material(n,x)
        mat.target=n.mean@(raw-x)
        sewn,info['strain_transfer']=mat.solve(obs)
        weights=np.ones(len(x))
    else:sewn,weights=safe_finish(reg,raw,x)
    info['finish']=watertest(n,sewn,obs)
    info['correction_mm']=percentiles(norm(sewn-raw))
    info['min_weight']=float(weights.min())
    info['attenuated_vertices']=int(np.count_nonzero(weights<1))
    info['cuts']=len({p.parent for p in n.panels.values()})
    info['vertices']=len(sewn)
    info['quads']=len(n.quad)
    info['seams']=n.report()
    print('finish',n.body.key,info['residual'],info['ccd_limits'],info['finish'],info['correction_mm'],flush=True)
    (d/'result.json').write_text(json.dumps(info,indent=2,ensure_ascii=False)+'\n',encoding='utf8')
    np.save(d/'sewn.npy',sewn)
    return sewn

def trial(tag,task,characters,**opts):
    for k in characters:
        try:
            b=Body(k).take()
            d=work/tag/k
            obs=[Obstacle(b.skin)]
            if task=='tops':
                n=inside(b)
            elif task=='tee':
                n=inside(b,True)
            elif task=='shorts':
                n=pants(b,True)
            else:raise ValueError(task)
            execute(n,d,obs,**opts)
        except Exception:
            traceback.print_exc()
            if len(characters)==1:raise

if __name__=='__main__':
    tag,task,*characters=sys.argv[1:]
    trial(tag,task,characters or actors)
