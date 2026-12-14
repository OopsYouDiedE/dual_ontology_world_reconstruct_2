"""Render the continuous nine-second dusk shot from the untouched Overhead.blend."""
import json
import bpy
import sys
from math import sin, cos, pi, radians
from pathlib import Path
from mathutils import Vector

scene = bpy.context.scene
out = Path(bpy.data.filepath).parent / 'twilight'
out.mkdir(exist_ok=True)
prefs = bpy.context.preferences.addons['cycles'].preferences
prefs.compute_device_type = 'OPTIX'
prefs.refresh_devices()
for device in prefs.devices:
    device.use = device.type == 'OPTIX'
scene.cycles.device = 'GPU' if any(d.use for d in prefs.devices) else 'CPU'
scene.render.use_persistent_data = True
scene.render.resolution_x = 1920
scene.render.resolution_y = 1080
scene.render.resolution_percentage = 100
scene.cycles.samples = 16
scene.cycles.denoiser = 'OPTIX'
scene.cycles.denoising_use_gpu = True
scene.render.use_motion_blur = True
scene.render.motion_blur_shutter = 0.29
scene.frame_end = 217
scene.frame_set(1)
sun = bpy.data.objects['Light']
sun.rotation_euler = (radians(-52), radians(46), radians(-10))
sun.data.energy = 3.1
sun.data.color = (1, .52, .26)
world = scene.world.node_tree
world.nodes['Mix (Legacy)'].inputs[1].default_value = (.27,.34,.53,1)
ramp = world.nodes['Color Ramp'].color_ramp
ramp.elements[0].color = (.075,.18,.38,1)
ramp.elements[1].color = (1.65,.89,.56,1)
ramp.elements.new(.53).color = (.50,.42,.50,1)

# Depth haze over the existing contour pass.
tree = scene.compositing_node_group
depth = tree.nodes.new('ShaderNodeMath')
depth.operation = 'MULTIPLY'
depth.inputs[1].default_value = .0016
cap = tree.nodes.new('ShaderNodeMath')
cap.operation = 'MINIMUM'
cap.inputs[1].default_value = .135
fog = tree.nodes.new('ShaderNodeMix')
fog.data_type = 'RGBA'
fog.inputs[7].default_value = (.32,.34,.47,1)
tree.links.new(tree.nodes['Render Layers'].outputs['Depth'],depth.inputs[0])
tree.links.new(depth.outputs[0],cap.inputs[0])
tree.links.new(cap.outputs[0],fog.inputs[0])
tree.links.new(tree.nodes['Mix'].outputs['Result'],fog.inputs[6])
tree.links.new(fog.outputs[2],tree.nodes['Group Output'].inputs[0])

for z in (13.91,17.31):
    for k in (-1,0,1):
        for dx,dz,w,h in [(.30*k,0,.041,1.29),(0,.32*k,1.21,.044)]:
            bpy.ops.mesh.primitive_cube_add(size=1,location=(-17+dx,17.73,z+dz))
            bar = bpy.context.object
            bar.dimensions = (w,.065,h)
            bar.data.materials.append(bpy.data.materials['Cedar dark'])

# Each bay has a 7x7 grid. Pin both ribs and the leading spar.
for side,name in enumerate(('Wing_Membrane_L','Wing_Membrane_R')):
    wing = bpy.data.objects[name]
    wing.shape_key_add(name='Basis')
    for j,fn in enumerate((cos,sin)):
        key = wing.shape_key_add(name='Ripple')
        key.slider_min = -1
        for i,v in enumerate(key.data):
            u,w = (i//7 % 7)/6,(i%7)/6
            v.co.z += .15*sin(pi*u)*w*fn(7*w + i//49 + side)
        curve = key.driver_add('value')
        curve.driver.expression = f'sin(frame*0.87+{j*pi/2+side})'

# Sample the original lens and rotation before baking a gentle, unbroken return.
cam = scene.camera
poses = []
for f in range(1,218):
    scene.frame_set(f)
    loc,rot,lens = cam.location.copy(),cam.rotation_euler.copy(),cam.data.lens
    if f >= 160:
        u = (f-160)/56
        ease = u*u*(3-2*u)
        # Hermite return keeps the incoming angular velocity through the title cue.
        if f == 160:
            slope = rot.x-poses[-1][1].x
        rot.x = radians(176-48*ease)+56*slope*u*(1-u)**2
        rot.z = radians(-2-u*1.6+2.6*ease)
        lens = 17-.4*(1-(1-u)**3)
        loc = Vector((0,6+2*159/191+.65*u,6.6+.7*159/191+.20*u*(1-u)))
    t = (f-1)/24
    a = radians(.13)*max(0,1-((t-4.1)/1.35)**2)**2
    rot.x += a*(sin(12*t)+.4*cos(19*t))
    rot.z += a*.68*cos(14*t+.5)
    poses.append((loc,rot,lens))
cam.animation_data_clear()
cam.data.animation_data_clear()
for f,(cam.location,cam.rotation_euler,cam.data.lens) in enumerate(poses,1):
    cam.keyframe_insert(data_path='location',frame=f)
    cam.keyframe_insert(data_path='rotation_euler',frame=f)
    cam.data.keyframe_insert(data_path='lens',frame=f)

# Use the publication proofs at their native aspect ratios, including the margins.
proofs = Path('assets/newspaper/proofs').resolve()


def broadsheet(issue):
    name = f'np_{issue:02d}'
    image = bpy.data.images.load(str(proofs/(name+'.webp')))
    stock = bpy.data.materials.new(name)
    stock.use_nodes = True
    tree = stock.node_tree
    texture = tree.nodes.new('ShaderNodeTexImage')
    texture.image = image
    texture.extension = 'EXTEND'
    shader = tree.nodes['Principled BSDF']
    shader.inputs['Roughness'].default_value = .95
    shader.inputs['Specular IOR Level'].default_value = .1
    tree.links.new(texture.outputs[0], shader.inputs['Base Color'])
    # Transmitted skylight keeps the downward-facing type legible.
    tree.links.new(texture.outputs[0], shader.inputs['Emission Color'])
    shader.inputs['Emission Strength'].default_value = .48
    width = .56
    height = width*image.size[1]/image.size[0]
    verts,faces,uv = [],[],[]
    cols,rows = 24,32
    for j in range(rows+1):
        for i in range(cols+1):
            u,v = i/cols,j/rows
            uv.append((u,v))
            fold = .026*sin(5*u+v) + .012*cos(6*v+u) + .014*abs(u-.5)
            verts.append(((u-.5)*width,(v-.5)*height,fold))
            if i and j:
                n = len(verts)-1
                faces.append((n-cols-2,n-cols-1,n,n-1))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    layer = mesh.uv_layers.new()
    for loop in mesh.loops:
        layer.data[loop.index].uv = uv[loop.vertex_index]
    for face in mesh.polygons:
        face.use_smooth = True
    mesh.materials.append(stock)
    obj = bpy.data.objects.new(name,mesh)
    scene.collection.objects.link(obj)
    obj.shape_key_add(name='Basis')
    curl = obj.shape_key_add(name='Wind')
    for point,(u,v) in zip(curl.data,uv):
        point.co.z += .038*sin(6*v+3*u)*(1-v)
    curl.slider_min = -1
    curl.driver_add('value').driver.expression = f'sin(frame*.32+{issue})'
    return obj


for j,(issue,x,y,z) in enumerate([(19,-6,6,25),(6,7,5,22)]):
    obj = broadsheet(issue)
    obj.scale *= 2.5
    for f in range(1,218,2):
        t = (f-1)/24-5.5
        obj.location = (x+(-1 if x<0 else 1)*(2*t+12*max(0,-t-1)**2)+1.6*sin(3*t+j), y-2*t+.7*cos(t*4+j),
                        z-3*t-2.4*t*t+.6*sin(t*4+j))
        obj.rotation_euler = (4*t+j,1.2*sin(5*t+j),2*t+j)
        obj.keyframe_insert(data_path='location',frame=f)
        obj.keyframe_insert(data_path='rotation_euler',frame=f)

# The near sheet catches an updraft, briefly opens toward the lens and rolls away.
# Positions are in camera space so the masthead clears the passing stern.
near = broadsheet(29)
near.parent = cam
for seconds,x,y,depth,pitch,yaw,roll in [
        (3.6,-7,-4,3.7,220,-130,-65),
        (4.4,-2.4,-1.2,2.6,127,-83,-40),
        (4.95,-.76,-.39,1.23,52,-38,-21),
        (5.34,-.36,-.15,.75,9,-10,-9),
        (5.62,-.31,-.148,.66,3,-5,-5),
        (5.95,-.286,-.13,.62,-2,2,-2),
        (6.18,-.27,-.06,.59,-13,18,6),
        (6.42,-.73,.49,.84,-47,44,29),
        (6.67,-1.8,1.5,1.05,-109,91,52)]:
    near.location = (x,y,-depth)
    near.rotation_euler = tuple(map(radians,(pitch,yaw,roll)))
    for channel in ('location','rotation_euler'):
        near.keyframe_insert(data_path=channel,frame=1+24*seconds)


# Record the moving stern and camera for the translucent wake pass.
prop = bpy.data.objects['Kumotori_Stern_Prop']

tracks = []
for i in range(270):
    frame = 1+i*24/30
    scene.frame_set(int(frame),subframe=frame-int(frame))
    deps = bpy.context.evaluated_depsgraph_get()
    evaluated = prop.evaluated_get(deps)
    mesh = evaluated.to_mesh()
    stern = evaluated.matrix_world @ (sum((v.co for v in mesh.vertices), Vector())/len(mesh.vertices))
    evaluated.to_mesh_clear()
    projection = cam.calc_matrix_camera(deps,x=1920,y=1080) @ cam.matrix_world.inverted()
    tracks.append((list(stern),[list(row) for row in projection]))
(out/'tracks.json').write_text(json.dumps(tracks))

args = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ['all']
frames = range(270) if 'all' in args else map(int,args)
for i in frames:
    path = out / f'frame{i:04d}.png'
    if 'resume' in args and path.exists():
        continue
    # Evaluate at 30 Hz on the source 24 Hz timebase, including shutter samples.
    frame = 1+i*24/30
    scene.frame_set(int(frame),subframe=frame-int(frame))
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    print('DONE',i,flush=True)
