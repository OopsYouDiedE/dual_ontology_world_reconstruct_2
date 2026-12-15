"""Blender BVH checks on both versions, including hidden skin."""
from pathlib import Path
import json
import numpy as np
from mathutils.bvhtree import BVHTree
work=Path(__file__).resolve().parents[2]/'artifacts/figure_fit'
src=work/'cut_detective_Shirt'
m=json.loads(src.with_suffix('.json').read_text())
faces=np.fromfile(src.with_suffix('.tri'),'<u4').reshape(-1,3)
groups={}
for g in m['batches']:
    k=g['piece']
    if k in ('limbs','hands','head','neck','anatomy'):k='body'
    if k=='shirt' and g.get('part')=='button':k='button'
    if k not in ('body','pants','shirt','button','tie','belt'):continue
    groups.setdefault(k,[]).extend(faces[g['offset']//3:(g['offset']+g['count'])//3])
for name in ['cut_detective_Shirt','shirt_drape']:
    v=np.fromfile(work/(name+'.xyz'),'<f4').reshape(-1,3)
    original=np.arange(len(v))
    for i in m['duplicates']:original[i]=original[i-1]
    t={k:BVHTree.FromPolygons(v.tolist(),np.array(f).tolist(),all_triangles=True) for k,f in groups.items()}
    s=t['shirt']
    f=original[np.array(groups['shirt'])]
    pairs=[(i,j) for i,j in s.overlap(s) if i<j and not set(f[i]).intersection(f[j])]
    print(name,len(pairs),'non-adjacent self hits')
    if pairs:
        np.save(work/(name+'_hits.npy'),f[np.array(pairs)])
        from collections import Counter
        print(Counter(tuple(pt) for pt in (v[f[np.array(pairs)[:,0]]].mean(1)*10).round().astype(int).tolist()).most_common(12))
    for k,tree in t.items():
        if k=='shirt':continue
        h=s.overlap(tree)
        print(k,len(h))
        if k=='body' and h:
            print(v[f[np.array(h)[:12,0]]].mean(1))
