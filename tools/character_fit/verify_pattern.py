"""Test paired cut edges, seam tension limits and the two fitting mechanisms."""
from pathlib import Path
import json
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

ROOT=Path(__file__).resolve().parents[2]
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'docs/design/character_fit/models/Transfer.blend'),load_ui=False)
out={}
for item in bpy.data.collections['Unsewn panels'].objects:
    ob=bpy.data.objects[item['assembled']]
    m=ob.data
    cut=item.data
    assert cut==ob['cut_mesh'] and len(cut.vertices)>len(m.vertices)
    names=json.loads(ob['cut_names'])
    assert set(x.value for x in cut.attributes['cut_id'].data)==set(range(1,len(names)+1))
    index=np.array([x.value for x in cut.attributes['assembled_vertex'].data])
    pairs={}
    for e,p in zip(cut.edges,cut.attributes['stitch_pair'].data):
        if p.value:pairs.setdefault(p.value,[]).append(tuple(sorted(index[list(e.vertices)])))
    assert all(len(pair)==2 and pair[0]==pair[1] for pair in pairs.values())
    seams={tuple(sorted(e.vertices)) for e in m.edges if e.use_seam}
    assert seams=={x[0] for x in pairs.values()} and len(seams)==ob['stitch_count']
    assert all((b.value==4)==e.use_seam for b,e in zip(m.attributes['bend_factor'].data,m.edges))
    a,b=np.array(sorted(seams)).T
    v=np.array([x.co[:] for x in m.vertices])
    assert np.allclose(v[index],np.array([x.co[:] for x in cut.vertices]))
    r=np.linalg.norm(v[a]-v[b],axis=1)
    assert r.min()>1.e-7
    record=out[ob.name]=dict(cuts=len(names),stitches=len(seams),fabric=ob['fabric'])
    keys=m.shape_keys.key_blocks if m.shape_keys else {}
    if 'Gesture' in keys:
        q=np.array([x.co[:] for x in keys['Gesture'].data])
        rel=np.linalg.norm(q[a]-q[b],axis=1)/r
        # All intermediate edges interpolate linearly, so convexity bounds
        # the maximum extension over the full continuous interval.
        record['tension']=round(float(rel.max()-1),6)
        record['compression']=round(float(1-rel.min()),6)
    if 'Dress' in keys:
        q=np.array([x.co[:] for x in keys['Dress'].data])
        if 'plackets' in ob:
            left,right=json.loads(ob['plackets'])
            assert not set(left).intersection(right)
            assert not any((i in left and j in right) or (j in left and i in right)
                           for i,j in (e.vertices[:] for e in m.edges))
            pair=np.array([x.value for x in m.attributes['button_pair'].data])
            assert sorted(pair[pair>0])==sorted(-pair[pair<0]) and ob['closures']>0
            record['buttons']=ob['closures']
            gap=(q[left,0]-q[right,0])-(v[left,0]-v[right,0])
            record['release_mm']=round(1000*float(np.median(gap)),1)
            assert np.median(gap)>.04
        else:
            assert ob['fabric']=='jersey' and 'neck binding' in names
            bind=names.index('neck binding')+1
            ids=np.unique([p.vertices[:] for p,i in zip(m.polygons,m.attributes['cut_id'].data) if i.value==bind])
            record['neck_width_ratio']=round(float(np.ptp(q[ids,0])/np.ptp(v[ids,0])),3)
            assert record['neck_width_ratio']>1.04
        f=[poly.vertices[:] for poly in m.polygons]
        overlaps=0
        for t in np.linspace(0,1,9):
            tree=BVHTree.FromPolygons((v+t*(q-v)).tolist(),f)
            overlaps+=sum(i<j and set(f[i]).isdisjoint(f[j]) for i,j in tree.overlap(tree))
        record['dress_self']=overlaps
    print(ob.name,record)
path=ROOT/'artifacts/figure_fit/pattern_check.json'
path.parent.mkdir(parents=True,exist_ok=True)
path.write_text(json.dumps(out,indent=2)+'\n','utf8')
print(len(out),'garments',sum(r['cuts'] for r in out.values()),'cuts',sum(r['stitches'] for r in out.values()),'seam edges')
for kind in ('jersey','woven'):
    peak=max(r.get('tension',0) for r in out.values() if r['fabric']==kind)
    print(kind,peak)
assert not any(r.get('dress_self') for r in out.values())
assert all(r.get('tension',0)<=(.095 if r['fabric']=='jersey' else .035)+.00001 for r in out.values())
