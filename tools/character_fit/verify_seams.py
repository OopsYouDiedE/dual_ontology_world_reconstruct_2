"""Check the saved clothing at rest and at intervals along the fitted movement.

This test distinguishes intersections inside a sewn piece, contacts between
separate layers, and contacts with exposed skin. It does not simulate cloth.
Run in Blender with --factory-startup --python-exit-code 1.
"""
from pathlib import Path
import json
from math import atan2, degrees, hypot
import bpy
import bmesh
from mathutils.bvhtree import BVHTree
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
DOC=ROOT/'docs/design/character_fit'
cast=json.loads((DOC/'atlas.js').read_text('utf8').split('=',1)[1])
bpy.ops.wm.open_mainfile(filepath=str(DOC/'models/Transfer.blend'),load_ui=False)


def mesh_data(ob):
    me=ob.data
    v=np.empty((len(me.vertices),3),'f')
    me.vertices.foreach_get('co',v.ravel())
    dst=v.copy()
    if me.shape_keys and 'Gesture' in me.shape_keys.key_blocks:
        me.shape_keys.key_blocks['Gesture'].data.foreach_get('co',dst.ravel())
    f=np.array([p.vertices[:] for p in me.polygons],int)
    assert f.shape[1]==4
    return v,dst-v,f


def check_seam(ob):
    me=ob.data
    bm=bmesh.new()
    bm.from_mesh(me)
    assert sum(e.seam for e in bm.edges)==ob['stitch_count']
    bm.edges.index_update()
    sewn=[e for e in bm.edges if me.attributes['armhole'].data[e.index].value]
    assert len(sewn)==ob['sewn_edges']
    assert all(e.is_manifold and e.is_contiguous for e in sewn)
    assert not any(len(e.link_faces)>2 or (e.is_manifold and not e.is_contiguous) for e in bm.edges)
    # Each sewn sleeve has a continuous, closed loop. Two linked sleeve
    # rings do not imply that a separate vest has to be closed.
    degrees={}
    for edge in sewn:
        for v in edge.verts:degrees[v]=degrees.get(v,0)+1
    assert all(n==2 for n in degrees.values())
    if sewn:
        assert len(sewn)>=32
        assert sum(e.verts[0].co.x>0 for e in sewn)==len(sewn)//2
    seen=set()
    todo=[next(iter(bm.verts))]
    while todo:
        v=todo.pop()
        if v in seen:continue
        seen.add(v)
        todo.extend(e.other_vert(v) for e in v.link_edges)
    assert len(seen)==len(bm.verts),ob.name
    assert any(e.is_boundary for e in bm.edges),ob.name
    bm.free()
    return len(sewn)


def check_camera(key,controller):
    camera=bpy.data.objects[key+' | yaw 45° down 45°']
    assert camera.data.type=='ORTHO'
    x,y,z=camera.location-controller.location
    assert abs(degrees(atan2(x,-y))-45)<.001
    assert abs(degrees(atan2(z-.93,hypot(x,y)))-45)<.001
    target=controller.location.copy()
    target.z+=.93
    axis=camera.matrix_world.to_3x3().col[2]
    assert (camera.location-target).normalized().dot(axis)>.99999


def test(c):
    key=c['key']
    objects=bpy.data.collections[key].all_objects
    control=bpy.data.objects[key+' | Fit']
    moving='Gesture' in control
    if moving:check_camera(key,control)
    pieces=[o for o in objects if 'sewn_edges' in o and o.get('panel')!='Tucked vest']
    assert len(pieces)>=3
    body=next(o for o in objects if o.get('anatomy') and o['fit_states']=='4')
    p,d,body_faces=mesh_data(body)
    skin={}
    for j in '123':
        covered=np.empty(len(body_faces),bool)
        body.data.attributes['covered_'+j].data.foreach_get('value',covered)
        skin[j]=body_faces[~covered].tolist()
    data={o:mesh_data(o) for o in pieces}
    sides={o:[set(f) for f in data[o][2]] for o in pieces}
    seams=sum(check_seam(o) for o in pieces)
    samples=np.linspace(0,1,13) if moving else [0.]
    results=dict(garments=len(pieces),seamEdges=seams,steps=len(samples),selfPairs=0,
                 waistcoatShirtPairs=0,skinPairMax={})
    for t in samples:
        panels={}
        points=(p+t*d).tolist()
        exposed={s:BVHTree.FromPolygons(points,f) for s,f in skin.items()}
        for ob,(v,offset,f) in data.items():
            name=ob['panel']
            pos=v+t*offset
            assert np.isfinite(pos).all()
            surface=BVHTree.FromPolygons(pos.tolist(),f.tolist())
            panels[name]=surface
            count=sum(i<j and sides[ob][i].isdisjoint(sides[ob][j]) for i,j in surface.overlap(surface))
            if count:print('Self contact',key,name,t,count)
            results['selfPairs']+=count
            for layer in ob['fit_states']:
                if layer not in exposed:continue
                n=len(surface.overlap(exposed[layer]))
                if n:
                    maxima=results['skinPairMax']
                    label=layer+'/'+name
                    maxima[label]=max(n,maxima.get(label,0))
        if 'Waistcoat' in panels and 'Shirt' in panels:
            results['waistcoatShirtPairs']+=len(panels['Waistcoat'].overlap(panels['Shirt']))
    print('Clothing',key,results,flush=True)
    return results


records={a['key']:test(a) for a in cast}
output=ROOT/'artifacts/figure_fit/seams.json'
output.parent.mkdir(exist_ok=True,parents=True)
output.write_text(json.dumps(records,indent=2)+'\n','utf8')
assert not any(m['selfPairs'] or m['waistcoatShirtPairs'] for m in records.values())
print('OK',sum(m['garments']*m['steps'] for m in records.values()),'garment samples',
      sum(m['seamEdges'] for m in records.values()),'edges')
