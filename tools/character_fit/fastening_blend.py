"""Run in Blender after game_export.py. Editable quad pieces and paired seam IDs."""
from collections import defaultdict, Counter
from pathlib import Path
from math import pi
import json

import bpy
from mathutils import Quaternion, Vector

root = Path(__file__).resolve().parents[2]
work = root / 'artifacts/figure_fit'
target = root / 'docs/design/character_fit/models/DetectiveTailoring.blend'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.unit_settings.length_unit = 'MILLIMETERS'
colors = {'Shirt': (.87,.72,.49,1), 'Coat': (.15,.18,.30,1),
          'Collar': (.43,.49,.60,1), 'Buttons': (.84,.48,.12,1)}
materials = {}
for key, color in colors.items():
    materials[key] = bpy.data.materials.new(key)
    materials[key].diffuse_color = color

def collection(name, parent):
    c = bpy.data.collections.new(name)
    parent.children.link(c)
    return c

def convert(p):
    return Vector((p[0],-p[2],p[1]))

for layer, x in [('Shirt',-.42),('Coat',.42)]:
    parent = collection(layer,scene.collection)
    panels = collection(layer+' · 裁片',parent)
    buttons = collection(layer+' · 独立纽扣',parent)
    data = json.loads((work/f'panels_{layer}.json').read_text())
    for item in data:
        if item['piece']!=layer.lower():
            continue
        tag = item['tag']
        hardware = tag in ('button','sleeveButton')
        name = item['name']
        mesh = bpy.data.meshes.new(name)
        xyz = [convert(p) for p in item['positions']]
        origin = sum(xyz, Vector())/len(xyz)
        mesh.from_pydata([p-origin for p in xyz],[],item['faces'])
        mesh.update()
        assert not mesh.validate() and all(len(p.vertices)==4 for p in mesh.polygons)
        obj = bpy.data.objects.new(name,mesh)
        (buttons if hardware else panels).objects.link(obj)
        obj.location = origin+Vector((x,0,0))
        obj.show_wire = obj.show_all_edges = True
        obj['piece'] = layer
        obj['hardware'] = hardware
        obj['tag'] = tag
        material = 'Buttons' if hardware else 'Collar' if tag in ('point','lapel','facing') else layer
        mesh.materials.append(materials[material])
        uv = mesh.uv_layers.new()
        for loop in mesh.loops:
            uv.data[loop.index].uv = item['uv'][loop.vertex_index]
        edge_ids = mesh.attributes.new('stitch_pair','INT','EDGE')
        seams = {tuple(sorted((a,b))):k for a,b,k in item['stitches']}
        for e in mesh.edges:
            key = tuple(sorted(e.vertices))
            if key in seams:
                e.use_seam = True
                edge_ids.data[e.index].value = seams.pop(key)
        assert not seams
        if item['poses']:
            obj.shape_key_add(name='Basis')
            for pose, shape in item['poses'].items():
                key = obj.shape_key_add(name=pose,from_mix=False)
                for point, p in zip(key.data,shape):
                    point.co = convert(p)-origin
                # Timeline inspection poses. Frame 1 closed, 40 open, 80 raised.
                for frame,value in [(1,0),(40,int(pose=='open')),(80,int(pose=='raised'))]:
                    key.value = value
                    key.keyframe_insert('value',frame=frame)
    assert len(buttons.objects)==(9 if layer=='Shirt' else 8)
    assert len(panels.objects)==(12 if layer=='Shirt' else 17)

scene.frame_end = 80
for frame,label in [(1,'扣合'),(40,'衬衫解开'),(80,'翻起衣领')]:
    scene.timeline_markers.new(label,frame=frame)
scene.frame_set(40)
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        view = area.spaces.active
        view.region_3d.view_rotation = Quaternion((1,0,0),pi/2)
        view.region_3d.view_location = (0,0,1.04)
        view.region_3d.view_distance = 1.74
        view.region_3d.view_perspective = 'ORTHO'
        view.shading.color_type = 'MATERIAL'
        view.overlay.show_floor = view.overlay.show_axis_x = view.overlay.show_axis_y = False
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(target),compress=True)
bpy.ops.wm.open_mainfile(filepath=str(target))
scene = bpy.context.scene
assert len(scene.objects)==46
for frame in [1,40,80]:
    scene.frame_set(frame)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    seams = defaultdict(list)
    for obj in scene.objects:
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.data
        if obj['hardware']:
            assert len(mesh.polygons)==4 and len(mesh.vertices)==9 and not any(e.use_seam for e in mesh.edges)
        for e in mesh.edges:
            if e.use_seam:
                pair = mesh.attributes['stitch_pair'].data[e.index].value
                assert pair>0
                a,b = [evaluated.matrix_world @ mesh.vertices[i].co for i in e.vertices]
                seams[obj['piece'],pair].append((obj['tag'],a,b))
    counts = Counter()
    for (piece,i),pair in seams.items():
        (tag,a,b),(other,c,d) = pair
        assert min(max((a-c).length,(b-d).length),max((a-d).length,(b-c).length))<1e-6,(piece,i,tag,other)
        counts[piece,tuple(sorted([tag,other]))]+=1
    print(frame,'matched',len(seams),counts)
