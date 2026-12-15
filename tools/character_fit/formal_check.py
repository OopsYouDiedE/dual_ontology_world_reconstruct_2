"""Run in Blender background mode. Audit the actual presentation mesh."""
from pathlib import Path
from mathutils.bvhtree import BVHTree
import numpy as np,sys,json
from collections import Counter

tag,key,*cases=sys.argv[sys.argv.index('--')+1:]
root=Path(__file__).resolve().parents[2]
base=root/'artifacts/figure_fit/lab'/tag
data=json.loads((root/'docs/design/character_fit/evidence'/('detective-'+key+'-net.json')).read_text())
tags=json.loads((base/(key+'.parts')).read_text())

def mesh(folder,k):
    p=np.fromfile(folder/(k+'.xyz'),'<f4').reshape(-1,3).astype(float)*1000
    t=np.fromfile(folder/(k+'.tri'),'<u4').reshape(-1,3)
    assert np.isfinite(p).all()
    return p,t,BVHTree.FromPolygons(p.tolist(),t.tolist(),all_triangles=True)

for case in cases or ['']:
    d=base/key/case if case else base
    p,t,tree=mesh(d,key)
    stats={}
    for other in ['body','shirt']+(['trouser'] if key=='tailcoat' else []):
        _,_,ref=mesh(d if (d/(other+'.xyz')).exists() else base,other)
        pairs=ref.overlap(tree)
        stats[other]=len(pairs)
        if pairs:
            centers=p[t[np.array(pairs)[:,1]]].mean(1)
            print(other,'range',centers.min(0).round(),centers.max(0).round())
        print(case,other,len(pairs),Counter(tags[j] for i,j in pairs).most_common(6))
    stats['shirt_skin']=len(mesh(d if (d/'shirt.xyz').exists() else base,'shirt')[2].overlap(mesh(base,'body')[2]))
    ids=np.array(data['points'])
    edges=t.reshape(-1,2,3)[:,[0,0,1,1],[0,1,1,2]]
    edges=np.unique(np.sort(np.stack((edges,np.roll(edges,1,axis=1)),axis=2).reshape(-1,2),axis=1),axis=0)
    def length(q):
        return np.linalg.norm(q[edges[:,0]]-q[edges[:,1]],axis=1)
    strain=np.abs(length(p)/length(ids)-1)*100
    stats['edge_p90_pct'],stats['edge_p99_pct']=np.percentile(strain,[90,99])
    gaps=np.concatenate([np.linalg.norm(p[s['a']]-p[s['b']],axis=1) for s in data['seams']])
    stats['seam_p95_mm'],stats['gap_max_mm']=np.percentile(gaps,[95,100])
    same=[(i,j) for i,j in tree.overlap(tree) if i<j and not set(t[i]).intersection(t[j])]
    stats['self_pairs']=len(same)
    stats['within_panel']=sum(tags[i]==tags[j] for i,j in same)
    _,physical=np.unique(p,axis=0,return_inverse=True)
    physical=physical.reshape(-1)
    actual=[(i,j) for i,j in same if not set(physical[t[i]]).intersection(physical[t[j]])]
    stats['nonadjacent_pairs']=len(actual)
    if key=='tailcoat':
        stats['shirt_trouser']=len(mesh(d if (d/'shirt.xyz').exists() else base,'shirt')[2].overlap(mesh(base,'trouser')[2]))
    print('self',Counter((tags[i],tags[j]) for i,j in actual).most_common(5))
    print(stats)
    if case and (d/'raw').exists():
        rp,rt,raw=mesh(d/'raw',key)
        stats['raw_skin']=len(raw.overlap(mesh(base,'body')[2]))
        # Compare with the same tucked shirt used by the display before putting on the coat.
        ref_shirt=d if key=='trouser' else base
        stats['raw_shirt']=len(raw.overlap(mesh(ref_shirt,'shirt')[2]))
        stats['raw_gap_max_mm']=max(float(np.linalg.norm(rp[s['a']]-rp[s['b']],axis=1).max()) for s in data['seams'])
        stats['correction_p95_mm']=np.percentile(np.linalg.norm(rp-p,axis=1),95)
        stats['raw_edge_p90_pct']=np.percentile(abs(length(rp)/length(ids)-1)*100,90)
    (d/(key+'-metrics.json')).write_text(json.dumps(stats,indent=2))
