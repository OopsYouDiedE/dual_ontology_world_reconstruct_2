"""Check the quantized viewer buffers in Blender, in the fitted A pose."""
import json
from pathlib import Path
import numpy as np
from mathutils.bvhtree import BVHTree

work=Path(__file__).resolve().parents[2]/'artifacts/figure_fit'
results={}
for name in json.loads((work/'look_index.json').read_text()):
    base=work/('look_'+name)
    v=np.fromfile(base.with_suffix('.bin'),'<f4').reshape(-1,3)
    parts=json.loads(base.with_suffix('.json').read_text())
    trees={}
    for key,indices in parts.items():
        ids,f=np.unique(indices,return_inverse=True)
        trees[key]=BVHTree.FromPolygons(v[ids].tolist(),f.reshape(-1,3).tolist(),all_triangles=True)
    body=trees.pop('body')
    hits={k:len(body.overlap(t)) for k,t in trees.items()}
    layers={a+' / '+b:len(t.overlap(u)) for a,t in trees.items() for b,u in trees.items() if a<b}
    results[name]=dict(body=hits,layers=layers)
    if any(hits.values()):print('Skin',name,hits)
    if len(trees)>5:print(name,{k:n for k,n in layers.items() if n})
(work/'look_report.json').write_text(json.dumps(results,indent=2))
print('Checked',len(results),'looks,',sum(len(x['body']) for x in results.values()),'garment samples')
assert all(not any(x['body'].values()) for x in results.values()),'Skin / garment intersections'
