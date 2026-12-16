"""Sample the quadratic shirt at every saved step and compare to prescribed skin."""
import sys,json,re
import numpy as np
from bs_plate import convert,root,evaluate,array
from cut_chart import read
from scipy.spatial import cKDTree
base=root/'artifacts/figure_fit/lab'/sys.argv[1]
meta,v,faces,_=read('detective','Shirt')
skin=np.vstack([faces[g['offset']//3:(g['offset']+g['count'])//3] for g in meta['batches']
                 if g['piece'] in ('neck','head','hands','limbs','anatomy')])
def obj(path):
    return np.array([x.split()[1:] for x in path.read_text().splitlines() if x.startswith('v ')],float)
def deformation(p,out):
    # Principal stretches in each triangle's rest tangent frame.
    tri=np.fromfile(out/'cloth.tri','<u4').reshape(-1,3)
    now=np.fromfile(out/'cloth.xyz','<f4').reshape(-1,3).astype(float)
    rest=[];groups=[]
    for k,(i,h,w) in enumerate(json.loads((p/'layout.json').read_text())):
        q=array(p/f'models/flat{k}.yaml').reshape(h,w,2)
        a=evaluate(q,*[np.linspace(0,1,(d-2)*3+1) for d in (h,w)]).reshape(-1,2)
        rest.extend(a)
        groups.extend([i]*len(a))
    def tangent(x):
        return (x[tri[:,1:]]-x[tri[:,0:1]]).transpose(0,2,1)
    F=tangent(now)@np.linalg.inv(tangent(np.array(rest)))
    sv=np.linalg.svd(F,compute_uv=False)
    a,b=F.transpose(2,0,1)
    shear=np.degrees(np.arcsin(np.clip(np.abs((a*b).sum(1))/np.linalg.norm(a,axis=1)/np.linalg.norm(b,axis=1),0,1)))
    tags=np.array(groups)[tri[:,0]]
    stats={}
    for label,mask in [('all',tags>=0),('sleeve',np.isin(tags,[4,5])),('yoke',tags==1),('front',np.isin(tags,[0,3])),('cuff',tags>=8)]:
        stats[label]=dict(extension_p95_pct=float(np.percentile(sv[mask,0]-1,95)*100),
                          compression_p95_pct=float(np.percentile(1-sv[mask,1],95)*100),
                          shear_p95_deg=float(np.percentile(shear[mask],95)))
    return stats
ids=np.unique(skin)
tree=cKDTree(v[ids])
pants=np.unique(np.vstack([faces[g['offset']//3:(g['offset']+g['count'])//3]
                           for g in meta['batches'] if g['piece']=='pants']))
attached=ids[tree.query(v[pants])[1]]
assert not np.intersect1d(ids,pants).size
for name in sys.argv[2:]:
    p=base/name
    res={}
    log=(p/'run.log').read_text(errors='replace')
    for e in re.finditer(r'BSIPC: (step (\d+)|residue: ([\d.e+-]+))',log):
        if e[2]:j=int(e[2])
        else:res[j]=float(e[3])
    # Check for quadrature fallbacks and parse per-frame residuals once per trial.
    assert not re.search(r'\bnan\b|reach max iter\.|type_error',log,re.I)
    n=int(re.search(r'max_steps: (\d+)',(p/'config.yaml').read_text())[1])-1
    dt=float(re.search(r'timestep: (.+)',(p/'config.yaml').read_text())[1])
    for j in range(n+1):
        if j not in res or not (p/f'ipc_surf/surf_{j+1}.obj').exists():break
        out=p/f'f{j}'
        out.mkdir(exist_ok=True)
        if (out/'report.json').exists() and 'ms' in json.loads((out/'report.json').read_text()):continue
        m=convert(p,j+1,out,residual=res[j])
        m['ms']=round(dt*1000*j,5)
        actual=obj(p/f'ipc_surf/surf_{j+1}.obj')[m['contact_nodes']:]
        target=obj(p/f'models/poses/{j}.obj')
        err=np.linalg.norm(actual-target,axis=1)*1000
        m['collider_max_mm']=float(err.max())
        m['collider_p95_mm']=float(np.percentile(err,95))
        m['regions']=deformation(p,out)
        delta=np.fromfile(p/f'{j}.bin','<f4').reshape(-1,3)
        body=v.copy()
        body[:len(delta)]+=delta
        # Display only. Move trouser vertices with their closest skin vertex.
        body[pants]=v[pants]+delta[attached]
        body.astype('<f4').tofile(out/'body.xyz')
        skin.astype('<u4').tofile(out/'body.tri')
        print(name,j,round(m['collider_max_mm'],2),round(m['edge_p90_pct'],2),round(m['last_residue'],3))
        (out/'report.json').write_text(json.dumps(m,indent=2,allow_nan=False))
