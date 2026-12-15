"""Reload the distributable Blender file and test evaluated layers and keys."""
from pathlib import Path
from collections import Counter
import sys
import json
import numpy as np

import bpy
import bmesh

ROOT=Path(__file__).resolve().parents[2]
STUDIO=ROOT/'docs/design/character_fit'
BASE=Path(__file__).with_name('soma_mid.npz')
database=np.load(BASE)
cast=json.loads((STUDIO/'atlas.js').read_text('utf8').split('=',1)[1])
bpy.ops.wm.open_mainfile(filepath=str(STUDIO/'models/Transfer.blend'),load_ui=False)
scene=bpy.context.scene
assert len(scene.view_layers)==5
assert len(scene.timeline_markers)==0 or len(scene.timeline_markers)>=2
images=[i for i in bpy.data.images if i.source=='FILE' and i.filepath.endswith('.png')]
assert len(images)==13
for i in images:
    assert i.packed_file and i.packed_file.size>1000,(i.name,i.filepath)
    assert i.filepath.startswith('//'),i.filepath
print('Packed textures',len(images),flush=True)
seen=Counter()
winding=Counter()
degenerate=Counter()
for ob in bpy.data.objects:
    if ob.type!='MESH' or not ob.get('panel'):
        continue
    if ob.get('anatomy') and ob['fit_states']!='4':
        continue
    seen[ob['article']]+=1
    bm=bmesh.new()
    bm.from_mesh(ob.data)
    wrong=sum(e.is_manifold and not e.is_contiguous for e in bm.edges)
    zero=sum(f.calc_area()<1e-13 for f in bm.faces)
    if wrong:winding[ob['panel']]+=wrong
    if zero:degenerate[ob['panel']]+=zero
    assert 'Pigment' in ob.data.uv_layers
    bm.free()
print('Winding',dict(winding),'tiny',dict(degenerate),flush=True)
assert not winding and not degenerate

for actor in cast:
    key=actor['key']
    group=bpy.data.collections[key]
    copies={ob['fit_states']:ob for ob in group.all_objects if ob.get('anatomy')}
    assert len(copies)==4
    body=copies['4']
    assert len(body.vertex_groups)==110
    assert len(body.data.vertices)==18056 and len(body.data.polygons)==18054
    assert len(body.data.uv_layers)==2
    assert all(v.data==body.data for v in copies.values())
    weight=np.zeros_like(database['weights'])
    for v in body.data.vertices:
        for influence in v.groups:
            weight[v.index,influence.group]=influence.weight
    np.testing.assert_allclose(weight,database['weights'],atol=1e-6)
    np.testing.assert_allclose(weight.sum(1),1,atol=1e-5)
    assert body.data.has_custom_normals
    if actor in cast[:4]:
        from importlib import import_module
        sys.path.insert(0,str(Path(__file__).resolve().parent))
        study=import_module('anatomy_fit')
        record=json.loads(study.params.read_text())[key]
        shape=body.data.shape_keys.key_blocks['Bare anatomy study']
        assert shape.value==0.
        points=np.empty((18056,3),dtype='f')
        body.data.vertices.foreach_get('co',points.ravel())
        actual=np.empty_like(points)
        shape.data.foreach_get('co',actual.ravel())
        np.testing.assert_allclose(actual,study.apply(points,record),atol=2.e-7)
    counts=[]
    for i,vl in enumerate(scene.view_layers):
        selected=[v for v in copies.values() if v.name in vl.objects]
        if i==4:
            assert not selected
            continue
        assert selected==[copies[str(i+1)]],(vl.name,[v.name for v in selected])
        ob=selected[0]
        vl.update()
        count=len(ob.evaluated_get(vl.depsgraph).data.polygons)
        if i<3:
            mask=body.data.attributes['covered_'+str(i+1)]
            covered=np.empty(len(body.data.polygons),dtype=bool)
            mask.data.foreach_get('value',covered)
            assert count==len(covered)-covered.sum() and 0<count<len(covered),(key,i,count)
        else:
            assert count==18054
        counts.append(count)
    handle=bpy.data.objects[key+' | Fit']
    if 'Gesture' in handle:
        eyes=[o for o in group.all_objects if o.get('article')=='eyes']
        muscles=[o for o in group.all_objects if o.get('article')=='muscles']
        assert len(eyes)==10 and len(muscles)==12
        assert all(o.name in scene.view_layers[4].objects for o in eyes+muscles)
        assert not any(o.name in scene.view_layers[0].objects for o in muscles)
    print('Reload',key,'visible quads',counts,flush=True)
for frame,value in [(1,0.),(25,1.),(49,0.)]:
    scene.frame_set(frame)
    vl=scene.view_layers[0]
    vl.update()
    n=0
    for ob in vl.objects:
        if ob.type!='MESH' or not ob.data.shape_keys:
            continue
        keys=ob.data.shape_keys.key_blocks
        if 'Gesture' in keys:
            assert abs(keys['Gesture'].value-value)<1e-5,(frame,ob.name,keys['Gesture'].value)
            n+=1
    assert n>=400,n
    count=0
    for mat in bpy.data.materials:
        if not mat.node_tree:continue
        for node in mat.node_tree.nodes:
            if node.label=='Fold transfer':
                assert abs(node.inputs[1].default_value-value)<1e-5,(mat.name,value,node.inputs[1].default_value)
                count+=1
    assert count>=12
    print('Driven visible pieces',frame,n,'material controls',count)
print('OK',sum(seen.values()),'master parts')
