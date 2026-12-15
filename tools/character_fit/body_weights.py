"""Export fitted A-pose positions, verify native vertex order and all weights."""
from pathlib import Path
import sys
import bpy
import numpy as np

here=Path(__file__).resolve().parent
sys.path.insert(0,str(here))
from soma_fit import source
seed=source()
root=here.parents[1]
work=root/'artifacts/figure_fit'
work.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.open_mainfile(filepath=str(root/'docs/design/character_fit/models/Transfer.blend'),load_ui=False)
fitted={}
for key in ('detective','hale','quer','lucian'):
    body=next(o for o in bpy.data.collections[key].all_objects
              if o.get('anatomy') and o['fit_states']=='4')
    mesh=body.data
    assert np.array_equal([f.vertices[:] for f in mesh.polygons],seed['quads'])
    assert [g.name for g in body.vertex_groups]==list(seed['bones'])
    weights=np.zeros_like(seed['weights'])
    for v in mesh.vertices:
        for group in v.groups:
            weights[v.index,group.group]=group.weight
    np.testing.assert_allclose(weights,seed['weights'],rtol=0,atol=1.e-6)
    p=np.empty((len(mesh.vertices),3),np.float32)
    mesh.vertices.foreach_get('co',p.ravel())
    fitted[key]=p
    print(key, 'native influences',np.count_nonzero(weights),'max per point',(weights>0).sum(1).max())
np.savez(work/'fitted_A.npz',**fitted)
