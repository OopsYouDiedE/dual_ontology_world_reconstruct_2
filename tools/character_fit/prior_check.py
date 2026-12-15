"""Re-evaluate the body lab's matched action labels in Blender.

These are the project's earlier rig samples. Their identities, rest angles
and exact poses differ. This cannot establish a universal model ranking.
Only the numerical audit is retained in the report.
"""
from pathlib import Path
import json
import sys

import numpy as np
from mathutils.bvhtree import BVHTree

ROOT=Path(__file__).resolve().parents[2]
CACHE=ROOT/'artifacts/figure_fit'
LAB=Path(sys.argv[sys.argv.index('--')+1]) if '--' in sys.argv and sys.argv[-1]!='--' else (
    ROOT.parent/'learn_rebuilt/body_lab/results')


def pairs(v,f):
    tree=BVHTree.FromPolygons(v.tolist(),f.tolist(),all_triangles=True)
    return sum(1 for i,j in tree.overlap(tree) if i<j and set(f[i]).isdisjoint(f[j]))


def audit(key):
    d=np.load(LAB/(key+'.npz'))
    names=d['labels'].tolist()
    v=np.asarray(d['v'],float)
    assert np.isfinite(v).all() and abs(np.ptp(v[0,:,1])-1.76)<1e-4
    tri=d['tri'].reshape(-1,3)
    # Triangulate ALL candidates for the BVH, even if the source has quads.
    result={name:pairs(verts,tri) for name,verts in zip(names,v)}
    a,b=tri[:,0],tri[:,1]
    lengths=np.linalg.norm(v[:,a]-v[:,b],axis=-1)
    good=lengths[0]>.0001
    stretch=np.abs(lengths[1:,good]/lengths[0,good]-1)
    error=np.round(np.percentile(stretch,95,axis=1)*100,2).tolist()
    print(key,result,flush=True)
    return dict(vertices=v.shape[1],source=list(d['faces'].shape),joints=len(d['names']),
                pairs=result,stretch95=dict(zip(names[1:],error)))


if __name__=='__main__':
    data={key:audit(key) for key in ('SOMA','MHR','Hybrid')}
    assert len(set(tuple(r['pairs']) for r in data.values()))==1
    CACHE.mkdir(exist_ok=True,parents=True)
    (CACHE/'priors.json').write_text(json.dumps(data,indent=1),'utf8')
