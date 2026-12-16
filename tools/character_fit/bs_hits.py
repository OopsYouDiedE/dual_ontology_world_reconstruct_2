"""Blender headless check. Compare against both the intended and simulated body."""
import sys,json,numpy as np
from pathlib import Path
from mathutils.bvhtree import BVHTree
sys.path.insert(0,str(Path(__file__).resolve().parent))
from bs_check import read
root=Path(__file__).resolve().parents[2]/'artifacts/figure_fit/lab'
def bvh(v,f):
    return BVHTree.FromPolygons(v.tolist(),f.tolist(),all_triangles=True)
for tag in sys.argv[sys.argv.index('--')+1:]:
    for file in (root/tag).glob('*/f*/report.json'):
        d=file.parent
        if (d/'hits.json').exists() and 'by_panel' in json.loads((d/'hits.json').read_text()):continue
        m=json.loads(file.read_text())
        j=int(d.name[1:])
        n=m['contact_nodes']
        v,f=read(d.parent,f'surf_{j+1}')
        sim=bvh(v,f[f[:,0]>=n])
        coarse=bvh(v,f[f[:,0]<n])
        def mesh(key):
            p=np.fromfile(d/(key+'.xyz'),'<f4').reshape(-1,3)*1000
            t=np.fromfile(d/(key+'.tri'),'<u4').reshape(-1,3)
            return bvh(p,t)
        target=mesh('body')
        shirt=mesh('cloth')
        pairs=shirt.overlap(target)
        layout=json.loads((d.parent/'layout.json').read_text())
        labels=['front_0','yoke','back','front_3','sleeve_4','sleeve_5','stand','leaf','cuff_8','cuff_9']
        panels=np.repeat([i for i,h,w in layout],[18*(h-2)*(w-2) for i,h,w in layout])
        assert len(panels)==(d/'cloth.tri').stat().st_size//12
        by_panel={}
        for a,b in pairs:
            key=labels[panels[a]]
            by_panel[key]=by_panel.get(key,0)+1
        hits=dict(ipc_sim=len(coarse.overlap(sim)),display_sim=len(shirt.overlap(sim)),
                  display_target=len(pairs),by_panel=by_panel)
        print(tag,d.parent.name,j,hits)
        (d/'hits.json').write_text(json.dumps(hits))
