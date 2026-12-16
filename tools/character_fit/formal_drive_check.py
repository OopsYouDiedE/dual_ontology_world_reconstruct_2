"""Blender BVH tests for the exact frames rendered by formal_drive.cjs."""
import numpy as np,json
from pathlib import Path
from mathutils.bvhtree import BVHTree
from itertools import combinations
root=Path(__file__).resolve().parents[2]
d=root/'artifacts/figure_fit/formal-trim'
parts=json.loads((d/'scene.json').read_text())
base=np.fromfile(d/'base.xyz','f').reshape(-1,3)
rest=np.vstack([base]+[np.reshape(a['points'],(-1,3)) for a in parts])
groups={'skin':[np.fromfile(d/'skin.tri','I').reshape(-1,3)]}
n=len(base)
for part in parts:
    key=part['name'].split('_')[0]
    if key not in ['trouser','shirt','tailcoat']:key='trim'
    groups.setdefault(key,[]).append(n+np.reshape(part['faces'],(-1,3)))
    n+=len(part['points'])//3
maps={}
for key,pieces in groups.items():
    ids,t=np.unique(np.vstack(pieces),return_inverse=True)
    maps[key]=(ids,t.reshape(-1,3).tolist())
cloth=['trouser','shirt','tailcoat']
edges=np.vstack(sum([groups[k] for k in cloth],[]))
a,b=edges.ravel(),np.roll(edges,1,axis=1).ravel()
def lengths(p):return np.linalg.norm(p[a]-p[b],axis=1)
L=lengths(rest)
report={}
for file in sorted(d.glob('*.xyz')):
    if file.stem=='base' or (not file.stem.startswith(('hybrid','correct')) and not file.stem.endswith(('6','12'))):continue
    p=np.fromfile(file,'f').reshape(-1,3)
    assert len(p)==n
    trees={k:BVHTree.FromPolygons((p[i]*1000).tolist(),t,all_triangles=True) for k,(i,t) in maps.items()}
    stats={k+'-'+l:len(trees[k].overlap(trees[l])) for k,l in combinations(groups,2)}
    if file.stem.startswith(('hybrid','correct')) and file.stem.endswith('12'):
        for k,l in [('skin','shirt'),('skin','trouser'),('trouser','tailcoat')]:
            pairs=trees[k].overlap(trees[l])
            if pairs:
                ids,t=maps[l]
                x=rest[ids[np.array(t)[np.array(pairs)[:,1]]]].mean(1)*1000
                print(file.stem,k,l,len(pairs),x.min(0).round(),x.max(0).round())
    stats['p95']=round(float(np.percentile(abs(lengths(p)[L>1e-6]/L[L>1e-6]-1),95))*100,2)
    if file.stem.startswith('correct'):
        for k in cloth:
            ids,t=maps[k]
            # Exclude adjacent triangles, including duplicate vertices on sewn boundaries.
            _,same=np.unique(rest[ids],axis=0,return_inverse=True)
            f=same.ravel()[np.array(t)]
            pairs=np.array([(a,b) for a,b in trees[k].overlap(trees[k]) if a<b],dtype=int).reshape(-1,2)
            valid=~(f[pairs[:,0],:,None]==f[pairs[:,1],None,:]).any(axis=(1,2))
            stats[k+'_self']=int(valid.sum())
            centers=rest[ids[np.array(t)[pairs[valid,0]]]].mean(1)
            stats[k+'_height_bins']=np.histogram(centers[:,2],bins=[0,.85,1.12,1.36,2])[0].tolist()
    report[file.stem]=stats
    if file.stem.endswith('12'):print(file.stem,stats)
(root/'docs/design/character_fit/evidence/formal-drive.json').write_text(json.dumps(report,indent=2))
