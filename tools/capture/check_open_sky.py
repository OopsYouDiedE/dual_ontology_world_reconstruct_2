"""Check actual animated mesh framing. Export a stationary, self-contained flight rig."""
from pathlib import Path
import argparse
import sys

import bpy
import numpy as np
from mathutils import Vector

p = argparse.ArgumentParser()
p.add_argument('--out', type=Path, default=Path('.runtime/pv2257/open_sky'))
p.add_argument('--export',action='store_true')
args = p.parse_args(sys.argv[sys.argv.index('--')+1:])
out = args.out.resolve()
bpy.ops.wm.open_mainfile(filepath=str(out/'Overhead.blend'))
s = bpy.context.scene
cam = s.camera
rig = bpy.data.objects['Kumotori_Armature']
ship = bpy.data.collections['Kumotori_TypeIV_96m']
parts = [o for o in ship.objects if o.type=='MESH']
city = [o for o in s.objects if o.type=='EMPTY' and o.instance_collection and not o.hide_render]
assert len(parts)==29 and all(o.parent==rig for o in parts)
assert not any('Skybridge' in o.name for o in city)
s.frame_set(1)
start = rig.location.copy()
s.frame_set(s.frame_end)
flight = (rig.location - start).normalized()
assert (rig.rotation_euler.to_matrix() @ Vector((0,1,0))).dot(flight)>0.999
w,h = s.render.resolution_x,s.render.resolution_y

# Get normalized device coordinates after skinning, not rest-pose bounds.
def vertices(obj,dep):
    obj = obj.evaluated_get(dep)
    a = np.empty(3*len(obj.data.vertices),dtype=np.float32)
    obj.data.vertices.foreach_get("co",a)
    mx = np.asarray(obj.matrix_world)
    return a.reshape(-1,3) @ mx[:3,:3].T + mx[:3,3]

results = []
for i in range(1,s.frame_end+1):
    s.frame_set(i)
    dep = bpy.context.evaluated_depsgraph_get()
    mx = np.asarray(cam.calc_matrix_camera(dep,x=w,y=h) @ cam.matrix_world.inverted())
    pos = np.vstack([vertices(o,dep) for o in parts])
    a = pos @ mx[:,:3].T + mx[:,3]
    # Once the ship has left the frame, the camera tips back to the street.
    # Its bow then passes behind the camera plane. Do not project across it.
    if i>144:
        results.append([i,np.nan,np.nan,np.nan,np.nan,np.nan,pos[:,2].min()])
        continue
    assert (a[:,3]>0).all(), i
    uv = a[:,:2]/a[:,3:4]
    lo,hi = uv.min(0),uv.max(0)
    edge = np.minimum(1+lo,1-hi) * [w/2,h/2]
    # Sample rays across the projected silhouette, checking only nearer blockers.
    blocked = 0 if i<=75 else np.nan
    if i<=75:
        for angle in np.arange(0,360,10):
            d = np.deg2rad(angle)
            point = Vector(pos[(uv[:,0]*np.cos(d)+uv[:,1]*np.sin(d)).argmax()])
            ray = point-cam.location
            hit,_,_,_,obj,_ = s.ray_cast(dep,cam.location,ray.normalized(),distance=ray.length)
            if hit and obj.name not in ship.objects and not obj.hide_render:
                blocked += 1
    results.append([i, edge[0], edge[1],blocked, *(hi-lo)/2, pos[:,2].min()])
    if i%24==0:
        print('FRAME',i, np.asarray(results[-1]).round(3),flush=True)
table = np.asarray(results)
np.savetxt(out/'framing.csv',table,delimiter=',',fmt='%.4f',comments='',
           header='frame,margin_x_px,margin_y_px,blocked_rays,width_ratio,height_ratio,lowest_z')
last = next(int(r[0]-1) for r in table if min(r[1:3])<0 or r[3]>0)
print('UNOBSTRUCTED START',last, 'WIDTH AT 96',table[95,4],'MIN Z',table[:,6].min(),flush=True)
assert last>=36, last
assert table[95,4]>1.0
if not args.export:
    sys.exit(0)

# Standalone rig retains the synchronized action, without the set or world flight.
for obj in list(s.objects):
    if obj.name not in ship.objects and obj.type not in ('CAMERA','LIGHT'):
        bpy.data.objects.remove(obj,do_unlink=True)
    elif obj.type=='LIGHT' and obj.data.type!='SUN':
        bpy.data.objects.remove(obj,do_unlink=True)
for c in list(s.collection.children):
    if c!=ship and cam.name not in c.objects:
        s.collection.children.unlink(c)
bag = rig.animation_data.action.layers[0].strips[0].channelbag(rig.animation_data.action_slot)
for fc in list(bag.fcurves):
    if fc.data_path=='location':
        bag.fcurves.remove(fc)
rig.location = (0,0,0)
rig.rotation_euler = (0,0,0)
rig.animation_data.action.name = 'Cruise_8s_at_24'
s.name = 'Kumotori IV • inspection'
s.frame_set(26)
cam.animation_data_clear()
cam.data.animation_data_clear()
cam.data.lens=52
cam.location = (151,111,-34)
cam.rotation_euler = (Vector((0,0,-4))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.clip_end=1000
s.world = bpy.data.worlds.new('Slate • studio')
s.world.use_nodes = True
bg = s.world.node_tree.nodes['Background']
bg.inputs[0].default_value = (0.24,0.35,0.46,1)
bg.inputs[1].default_value = 0.7
for light in s.objects:
    if light.type=='LIGHT' and light.data.type=='SUN':
        light.rotation_euler = (0.22,1.22,0.7)
        light.data.angle = 0.22
        light.data.energy = 3.6
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            view = area.spaces.active.region_3d
            view.view_distance=135
            view.view_location=(0,0,-4)
            view.view_rotation=cam.rotation_euler.to_quaternion()
            view.view_perspective='PERSP'
            area.spaces.active.overlay.show_overlays=False
s.render.filepath = '//Kumotori_'
s.render.use_compositing = False
s.render.resolution_y = 720
s.render.resolution_x = 1440
s.render.image_settings.file_format='PNG'
bpy.ops.outliner.orphans_purge(do_recursive=True)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Kumotori_IV.blend'), compress=True)
s.render.filepath = str(out/'inspection.png')
bpy.ops.render.render(write_still=True)
