"""Render the saved SculptPair.blend in background mode, without saving helpers."""
from pathlib import Path
from math import pi
import bpy
import bmesh

out = Path(bpy.data.filepath).parent
scene = bpy.context.scene
camera = scene.camera
scene.render.resolution_x = scene.render.resolution_y = 600
camera.data.ortho_scale = .30
scene.cycles.samples = 6
visible = {'SOMA-X','Iris','Sclera','Pupil','Glint','Limbus','Upper eyelid','Lower eyelid'}
ink = bpy.data.materials.new('Topology')
ink.use_nodes = True
ink.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.042,.061,.07,1)


def wire(body, offset, angle, floor):
    # Trace edges rather than the shader's triangulation diagonals.
    curves = bpy.data.curves.new('Quad edges','CURVE')
    curves.dimensions = '3D'
    curves.bevel_depth = .000125
    curves.bevel_resolution = 0
    curves.materials.append(ink)
    vertices = body.data.vertices
    for edge in body.data.edges:
        a,b = (vertices[i] for i in edge.vertices)
        if min(a.co.z,b.co.z)<floor:
            continue
        line = curves.splines.new('POLY')
        line.points.add(1)
        for point,v in zip(line.points,(a,b)):
            point.co = (*(v.co+v.normal*.000035),1)
    obj = bpy.data.objects.new('Wire',curves)
    scene.collection.objects.link(obj)
    obj.scale = body.scale
    obj.rotation_euler.z = angle
    obj.location = offset
    obj.visible_shadow = False


for col in scene.collection.children:
    female = col.name=='quer'
    height = 1.52 if female else 1.61
    camera.location = (.43 if female else -.43,-5,height)
    for obj in col.objects:
        obj.hide_render = obj.name.split('.')[1] not in visible
    for i in range(2):
        for obj in col.objects:
            obj.rotation_euler.z = -i*pi/2
        scene.render.filepath = str(out/f'{col.name}_detail{i}.png')
        bpy.ops.render.render(write_still=True)
    for obj in col.objects:
        obj.hide_render = True
        if obj.name.split('.')[1] not in visible:
            continue
        if obj.name.endswith("SOMA-X"):
            obj.data = obj.data.copy()
            obj.shape_key_clear()
            bm = bmesh.new()
            bm.from_mesh(obj.data)
            bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
                                   plane_co=(0,0,1.425 if female else 1.526),
                                   plane_no=(0,0,1),clear_inner=True)
            bm.to_mesh(obj.data)
            bm.free()
        for i,angle in enumerate([0,0,-.77]):
            duplicate = obj.copy()
            scene.collection.objects.link(duplicate)
            duplicate.hide_render = False
            duplicate.rotation_euler.z = angle
            duplicate.location.x = (i-1)*.221
            duplicate.location.z += (.115 if not female else -.115)-height
            if i and obj.name.endswith('SOMA-X'):
                wire(obj,duplicate.location,angle,1.399 if female else 1.495)

camera.location = (0,-5,0)
camera.data.ortho_scale = .663
scene.render.resolution_x = 2160
scene.render.resolution_y = 1500
scene.cycles.samples = 32
scene.cycles.use_denoising = True
scene.render.filepath = str(out/'eye_topology.png')
bpy.ops.render.render(write_still=True)
