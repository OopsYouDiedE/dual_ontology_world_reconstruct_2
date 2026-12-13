"""Blender 5.3 background builder for the 22:57 street opening. See docs/trailer."""
import argparse
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

p = argparse.ArgumentParser()
p.add_argument('--source', type=Path, default=Path.home() / 'Documents/learn_rebuilt/hill1915_kumotori_video/OurAlley_Kumotori_HisRenderStyle.blend')
p.add_argument('--out', type=Path, default=Path('.runtime/pv2257/open_sky'))
p.add_argument('--frames', default='1,48,82,108,144,192')
p.add_argument('--final', action='store_true')
args = p.parse_args(sys.argv[sys.argv.index('--')+1:])
out = args.out.resolve()
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.open_mainfile(filepath=str(args.source.resolve()))
scene = bpy.context.scene
objects = bpy.data.objects
rig = objects['Kumotori_Armature']
hull = objects['Kumotori_Hull_Gondola']
cam = scene.camera
rad = math.radians
N = 192
scene.frame_start = 1
scene.frame_end = N
scene.render.fps = 24
scene.render.fps_base = 1
scene.frame_set(1)

# Open the mouth of the street into a stepped square. Leave the source kit alone.
for obj in scene.objects:
    if obj.type != 'EMPTY':
        continue
    if 'Skybridge' in obj.name or 'Cupola' in obj.name:
        obj.hide_render = obj.hide_viewport = True
    else:
        obj.location.x += math.copysign(15 if obj.location.x>0 else 10, obj.location.x)
for collection in ['HK_ALLEY_ARCHITECTURE','HK_ALLEY_PROPS']:
    for obj in bpy.data.collections[collection].objects:
        obj.location.y += 7.0
        if obj.name == 'Terraces_StoneBalustrades':
            obj.hide_render = obj.hide_viewport = True
        if obj.name.startswith('RetainingWalls'):
            obj.scale.z = 0.78
for obj in bpy.data.collections['Studio'].objects:
    if obj.type == 'LIGHT' and obj.data.type == 'POINT':
        obj.location.x += math.copysign(15 if obj.location.x>0 else 10, obj.location.x)
    if obj.type == 'LIGHT' and obj.data.type == 'SUN':
        obj.rotation_euler = (rad(-9), rad(8), 0)
        obj.data.angle = rad(5)
        obj.data.energy = 4.6

# The donor model contains dozens of luminous "windows" on the gas envelope.
# Remove those independent lens/bezel islands, retaining the cabins and catwalks.
mesh = hull.data
bm = bmesh.new()
bm.from_mesh(mesh)
seen, remove = set(), []
for a in bm.verts:
    if a in seen:
        continue
    todo, island = [a], []
    while todo:
        v = todo.pop()
        if v not in seen:
            seen.add(v)
            island.append(v)
            todo.extend(e.other_vert(v) for e in v.link_edges)
    center = sum((v.co for v in island), Vector()) / len(island)
    mats = {f.material_index for v in island for f in v.link_faces}
    if abs(center.x)>6 and min(abs(center.z-1.6),abs(center.z+4))<0.03 and mats in ({5},{7}):
        remove.extend(island)
    if center.z>15.9 and mats == {11}:
        remove.extend(island)
print("Removed legacy porthole and pennant vertices", len(remove))
bmesh.ops.delete(bm,geom=remove,context='VERTS')
bm.to_mesh(mesh)
bm.free()
mesh.materials[10] = mesh.materials[2]
# Reserve vermilion for two hull bands. Use woven translucent cloth instead
# of the architectural brick shader on the moving wing surface.
for face in mesh.polygons:
    if face.material_index == 2 and face.center.z < 0 and not (-31.5<face.center.y<-26.5 or 28.5<face.center.y<33):
        face.material_index = int(abs(face.center.x)<4)
for name,base,light in [
        ('Kumotori_Wing_Silk',(0.51,0.29,0.10,1),(0.99,0.83,0.5,1)),
        ('Kumotori_Silk_Light',(0.33,0.21,0.095,1),(0.85,0.64,0.34,1)),
        ('Kumotori_Silk_Mid',(0.15,0.105,0.058,1),(0.45,0.34,0.19,1))]:
    graph = bpy.data.materials[name].node_tree
    graph.nodes.clear()
    def make(kind):
        return graph.nodes.new('ShaderNode'+kind)
    n = make('TexNoise')
    n.inputs['Scale'].default_value=20
    n.inputs['Detail'].default_value=6
    color = make('ValToRGB')
    color.color_ramp.elements[0].color=base
    color.color_ramp.elements[1].color=light
    graph.links.new(n.outputs['Fac'],color.inputs[0])
    paint = make('BsdfPrincipled')
    graph.links.new(color.outputs[0],paint.inputs['Base Color'])
    paint.inputs['Roughness'].default_value=0.77
    tr = make('BsdfTranslucent')
    graph.links.new(color.outputs[0],tr.inputs[0])
    mixed = make('MixShader')
    mixed.inputs[0].default_value=0.27 if 'Wing' in name else 0.0
    graph.links.new(paint.outputs[0],mixed.inputs[1])
    graph.links.new(tr.outputs[0],mixed.inputs[2])
    graph.links.new(mixed.outputs[0],make('OutputMaterial').inputs[0])

# New lower half-frames and triangulated load paths attached to the sprung Hull
# bone. Coordinates are in the armature rest space, with +Y towards the bow.
frame = bmesh.new()
def rod(a,b,r,slot=0,n=9):
    a,b = Vector(a),Vector(b)
    vec = b-a
    result = bmesh.ops.create_cone(frame,cap_ends=True,cap_tris=False,segments=n,
        radius1=r,radius2=r,depth=vec.length)
    rot = vec.to_track_quat('Z','Y').to_matrix()
    for v in result['verts']:
        v.co = rot @ v.co + (a+b)*0.5
        for f in v.link_faces:
            f.material_index = slot

def ring_radius(y):
    u = (y+48)/92.5
    if u>0.70:
        return 11*(1-((u-0.7)/0.30)**2)**0.48
    if u>0.32:
        return 9.4+1.6*math.sin((u-0.32)/0.38*math.pi*0.58)
    return 1.4+8*(u/0.32)**0.76

for y in (-18,-6,4,14,22):
    r = ring_radius(y)+0.10
    pts = [(r*math.sin(rad(t)),y,-r*math.cos(rad(t))) for t in range(-90,91,6)]
    for a,b in zip(pts,pts[1:]):
        rod(a,b,0.20 if y==4 else 0.14,0)
    for side in (-1,1):
        shoulder = (side*r*math.sin(rad(48)),y,-r*math.cos(rad(48)))
        deck = (side*(2.9 if -16<y<20 else 2.45),y,-13.6)
        rod(shoulder,deck,0.15,0)
        rod(shoulder,(deck[0],y+(4 if y<4 else -4),-13.6),0.077,1)
        rod(deck,(deck[0],y,-14.2),0.29,1)
        if y in (-6,14):
            rod((11.0*side,4,-1.4),shoulder,0.22,0)
            rod((10.6*side,4,-1.75),deck,0.105,1)

# Belly rubbing rails, transverse frames, maintenance lamps and a tapered keel.
stations = [(-24,-20.5,0.8),(-21,-21.42,1.65),(-15,-21.99,2.1),
            (12,-22.18,2.25),(18,-21.95,2.08),(26,-21.2,1.5),(29,-20.1,0.5)]
for sign in (-1,1):
    for (y,z,w),(y1,z1,w1) in zip(stations,stations[1:]):
        rod((w*sign,y,z),(w1*sign,y1,z1),0.135,1)
        rod((w*sign,y,z),(w*sign,y,z+1.3),0.12)
    for y in range(-15,13,3):
        z = -22.02-(y+15)*0.007
        rod((sign*2.25,y,z),(0,y,z-0.58),0.11)
        rod((sign*2.25,y,z),(sign*3.53,y,-18.1),0.10,0)
        if y%6==0:
            rod((sign*2.18,y,z),(sign*2.18,y,z-0.20),0.23,1)
            rod((sign*2.18,y,z-0.2),(sign*2.18,y,z-0.34),0.16,2)
# A brass seam, access sills and twin cooling grids on the exposed belly.
for sign in (-1,1):
    for y in (-11,3):
        for j in range(13):
            a = y+j*0.34
            z = -22.23-0.007*(a+15)
            rod((sign*0.53,a,z-0.19),(sign*1.84,a+0.2,z+0.13),0.09,1)
    rod((sign*0.51,-15,-22.48),(sign*0.51,12,-22.68),0.075,1)
rod((0,-15,-22.60),(0,12,-22.8),0.19,0)
rod((0,-15,-22.60),(0,-23,-20.1),0.19,0)
rod((0,12,-22.8),(0,20,-21.3),0.19,0)
newmesh = bpy.data.meshes.new('Keel • ring frames and wing saddles')
frame.to_mesh(newmesh)
frame.free()
for i in (4,5,7):
    newmesh.materials.append(mesh.materials[i])
braces = bpy.data.objects.new('Keel • ring frames and wing saddles',newmesh)
hull.users_collection[0].objects.link(braces)
braces.parent = rig
braces.vertex_groups.new(name='Hull').add(list(range(len(newmesh.vertices))),1.0,'REPLACE')
braces.modifiers.new('Ride hull heave','ARMATURE').object = rig

# Preserve piston/crank/feather phase while stretching one stroke over the take.
action = rig.animation_data.action
bag = action.layers[0].strips[0].channelbag(rig.animation_data.action_slot)
for fc in list(bag.fcurves):
    if fc.data_path in ('location','rotation_euler'):
        bag.fcurves.remove(fc)
        continue
    for k in fc.keyframe_points:
        k.co.x = 1+(k.co.x-1)*(N-1)/134
        k.interpolation='LINEAR'
    fc.update()
heading = rad(195)
axis = Vector((-math.sin(heading),math.cos(heading),0))
rig.rotation_euler = (rad(0.8),rad(-1.8),heading)
for f,d in [(1,-93),(N,90)]:
    rig.location = Vector((11,6,64))+d*axis
    rig.keyframe_insert(data_path='location',frame=f)
for fc in bag.fcurves:
    if fc.data_path=='location':
        for k in fc.keyframe_points:
            k.interpolation='LINEAR'

# Euler pitch continues through zenith. A look-at constraint would roll at 90 deg.
cam.animation_data_clear()
cam.data.animation_data_clear()
cam.rotation_mode = 'XYZ'
cam.data.sensor_width = 36
cam.data.clip_end = 900
for f,angle,yaw,lens in [(1,37,11,16.5),(40,54,6,16.0),(96,82,2,18.8),
                         (130,95,0,18.0),(160,86,-2,17),(192,43,-3,16)]:
    t = (f-1)/(N-1)
    cam.location = (0,6+2*t,6.6+0.7*t)
    cam.rotation_euler = (rad(90+angle),0,rad(yaw))
    cam.data.lens = lens
    cam.keyframe_insert(data_path='location',frame=f)
    cam.keyframe_insert(data_path='rotation_euler',frame=f)
    cam.data.keyframe_insert(data_path='lens',frame=f)

# Camera-visible cloud layer, independent of ambient fill.
world = scene.world.node_tree
mix = next(n for n in world.nodes if n.type=='MIX_RGB')
mix.inputs[1].default_value = (0.58,0.70,0.88,1)
def node(kind):
    return world.nodes.new('ShaderNode'+kind)
tex = node('TexCoord')
noise = node('TexNoise')
noise.inputs['Scale'].default_value = 2.0
noise.inputs['Detail'].default_value = 7
noise.inputs['Roughness'].default_value = 0.62
world.links.new(tex.outputs['Normal'],noise.inputs['Vector'])
ramp = node('ValToRGB')
ramp.color_ramp.elements[0].position=0.43
ramp.color_ramp.elements[0].color=(0.18,0.51,0.88,1)
ramp.color_ramp.elements[1].position=0.66
ramp.color_ramp.elements[1].color=(2.25,2.15,1.98,1)
world.links.new(noise.outputs['Fac'],ramp.inputs['Fac'])
world.links.new(ramp.outputs[0],mix.inputs[2])

scene.render.engine='CYCLES'
prefs = bpy.context.preferences.addons['cycles'].preferences
for api in ['OPTIX','CUDA']:
    try:
        prefs.compute_device_type = api
        prefs.refresh_devices()
        for d in prefs.devices:
            d.use = d.type==api
        if any(d.use for d in prefs.devices):
            scene.cycles.device='GPU'
            print('Render device:',api)
            break
    except TypeError:
        continue
scene.render.use_persistent_data=True
scene.render.resolution_x=1280
scene.render.resolution_y=720
scene.render.resolution_percentage=100 if args.final else 50
scene.render.image_settings.file_format='PNG'
scene.render.image_settings.color_mode='RGB'
scene.render.image_settings.compression=15
scene.cycles.samples=10 if args.final else 3
scene.cycles.max_bounces=4
scene.cycles.use_denoising=True
scene.render.film_transparent=False
scene.render.use_compositing=True
scene.frame_set(1)
prefix = 'hero' if args.final else 'draft'
scene.render.filepath = '//'+prefix
if args.final:
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'Overhead.blend'))
frames = range(1,N+1) if args.frames=='all' else map(int,args.frames.split(','))
for f in frames:
    scene.frame_set(f)
    scene.render.filepath = str(out/f'{prefix}{f:04d}.png')
    bpy.ops.render.render(write_still=True)
    print('DONE',f,flush=True)
