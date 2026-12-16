"""Portable panel archives retain the independent cut topology and exact correspondence."""
from pathlib import Path
import json
import numpy as np
from body import out, work, norm, merge
from net import orient2
from paper import draw
from audit import watertest,safe_finish
from fem import percentiles,Registry

def pack(n,x,folder=out/'mesh'):
    folder.mkdir(exist_ok=True,parents=True)
    meta=dict(units='millimetres',up='Z',front='-Y',actor=n.body.key,name=n.title,garment=n.key,fabric=n.fabric,
              panels=[dict(id=p.key,cut=p.parent,label=p.label,color=p.cloth,flip=p.flip,
                           sign=p.sign,shape=p.g.shape,offset=int(p.g.min())) for p in n.panels.values()],
              seams=[dict(label=j.name,kind=j.kind,a=j.a.tolist(),b=j.b.tolist(),note=j.note) for j in n.joins],
              marks=[(label,g.tolist(),kind) for label,g,kind in n.marks],pins=n.freezes)
    d=folder/(n.body.key+'-'+n.key+'.npz')
    np.savez_compressed(d,flat=n.flat,guide=n.guide,xyz=x,quads=n.quad.astype('<i4'),
                        weld=n.group.astype('<i4'),meta=json.dumps(meta,ensure_ascii=False))
    with np.load(d,allow_pickle=False) as data:
        assert np.array_equal(data['xyz'],x)
        assert np.array_equal(data['quads'],n.quad)
        assert len(json.loads(str(data['meta']))['seams'])==len(n.joins)
    return d

def unpack(b,key,folder=out/'mesh'):
    from net import Net,Panel,Stitch
    with np.load(folder/(b.key+'-'+key+'.npz'),allow_pickle=False) as data:
        meta=json.loads(str(data['meta']))
        assert meta['actor']==b.key and meta['garment']==key
        n=Net(b,key,meta['name'],meta.get('fabric','twill'),'')
        for panel in meta['panels']:
            w=panel['offset']
            ids=np.arange(w,w+np.prod(panel['shape'])).reshape(panel['shape'])
            n.add(panel['id'],panel['label'],data['flat'][ids],data['guide'][ids],panel['sign'],
                  panel['color'],panel['flip'],panel['cut'])
        for j in meta['seams']:
            n.join(j['label'],j['a'],j['b'],j['kind'],j['note'])
        n.marks=[(name,np.array(ids),kind) for name,ids,kind in meta['marks']]
        n.freezes=meta['pins']
        n.end()
        assert np.array_equal(n.group,data['weld']) and np.array_equal(n.quad,data['quads'])
        return n,data['xyz']

def finalize(n,d,obs,repair=True,folder=out):
    # Preserve both raw displacement and the contact-corrected physical mesh.
    placement=np.load(d/'placement.npz')
    assert np.allclose(n.flat,placement['flat'],atol=1e-6)
    assert np.allclose(n.guide,placement['guide'],atol=1e-6)
    raw=np.load(d/'raw.npy')
    if repair:
        x,w=safe_finish(Registry(n,obs),raw,placement['registered'])
    else:
        x=np.load(d/'sewn.npy')
        w=np.ones(len(x))
    stats=json.loads((d/'solve.json').read_text())
    stats['finish']=watertest(n,x,obs)
    stats['correction_mm']=percentiles(norm(x-raw))
    stats['attenuated_vertices']=int(np.count_nonzero(w<1))
    stats['min_weight']=float(w.min())
    stats['cuts']=len({p.parent for p in n.panels.values()})
    stats['domains']=len(n.panels)
    stats['vertices']=len(x)
    stats['quads']=len(n.quad)
    stats['seams']=n.report()
    stats['positive_quads']=bool(all(orient2(n.flat[p.g]).min()>0 for p in n.panels.values()))
    stats['paired_intervals']=all(len(s.a)==len(s.b) for s in n.joins)
    print(n.body.key,n.key,stats['finish'],flush=True)
    key=n.body.key+'-'+n.key
    if folder:
        folder.mkdir(exist_ok=True,parents=True)
        draw(n,folder/(key+'-flat.png'))
        pack(n,x,folder/'mesh')
        (folder/(key+'.json')).write_text(json.dumps(stats,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    return x,stats
