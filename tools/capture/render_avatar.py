"""Render the square social portrait from the standalone Kumotori IV scene."""
import sys
from pathlib import Path
import bpy
from mathutils import Vector, Quaternion

s = bpy.context.scene
args = sys.argv[sys.argv.index('--')+1:]
movie = '--movie' in args
s.frame_set(13)
s.render.resolution_x = s.render.resolution_y = 720 if movie else 2048
s.render.resolution_percentage = 100
s.render.image_settings.file_format = 'PNG'
s.render.image_settings.color_mode = 'RGB'
s.render.film_transparent = False
s.render.use_motion_blur = False
s.cycles.samples = 6 if movie else 32
s.cycles.use_denoising = True
prefs = bpy.context.preferences.addons['cycles'].preferences
prefs.compute_device_type = 'OPTIX'
prefs.get_devices()
if any(d.type == 'OPTIX' for d in prefs.devices):
    for d in prefs.devices:
        d.use = d.type == 'OPTIX'
    s.cycles.device = 'GPU'

cam = s.camera
sun = bpy.data.objects['Light']
sun.rotation_euler = Vector((0.6,0.65,0.48)).to_track_quat('Z','Y').to_euler()
sun.data.color = (1,0.66,0.38)
sun.data.energy = 5
sun.data.angle = 0.14

tree = s.world.node_tree
def node(kind):
    return tree.nodes.new('ShaderNode'+kind)

def wire(out, dest, index=0):
    tree.links.new(out, dest.inputs[index])

def ramp(fac, stops):
    n = node('ValToRGB')
    wire(fac,n)
    elements = n.color_ramp.elements
    elements.remove(elements[1])
    for i,(pos,rgb) in enumerate(stops):
        stop = elements.new(pos) if i else elements[0]
        stop.position = pos
        stop.color = (*rgb,1)
    return n.outputs[0]

coord = node('TexCoord').outputs['Window']
split = node('SeparateXYZ')
wire(coord,split)
sky = ramp(split.outputs['Y'],[
    (0,(2.4,0.72,0.24)),(0.38,(1.95,0.98,0.48)),
    (0.66,(0.22,0.46,0.71)),(1,(0.009,0.038,0.11))])
scale = node('VectorMath')
scale.operation = 'MULTIPLY'
wire(coord,scale)
scale.inputs[1].default_value = (2,5,1)
noise = node('TexNoise')
wire(scale.outputs[0],noise)
noise.inputs['Scale'].default_value = 1.45
noise.inputs['Detail'].default_value = 7
noise.inputs['Roughness'].default_value = 0.6
cloud = ramp(noise.outputs[0],[(0.5,(0,0,0)),(0.64,(0.85,0.85,0.85))])
cloud_color = ramp(split.outputs['Y'],[(0.1,(2.2,1.12,0.55)),(0.56,(0.76,0.57,0.46)),(1,(0.1,0.16,0.3))])
mix = node('MixRGB')
wire(cloud,mix)
wire(sky,mix,1)
wire(cloud_color,mix,2)
visible = node('MixRGB')
wire(node('LightPath').outputs['Is Camera Ray'],visible)
visible.inputs[1].default_value = (0.38,0.5,0.7,1)
wire(mix.outputs[0],visible,2)
bg = tree.nodes['Background']
wire(visible.outputs[0],bg)
bg.inputs[1].default_value = 0.95

output = Path('.runtime/airship')
output.mkdir(parents=True, exist_ok=True)
if '--sky' in args:
    s.render.resolution_x, s.render.resolution_y = 4096, 2160
    s.cycles.samples = 2
    s.cycles.use_denoising = False
    for obj in s.objects:
        if obj.type == 'MESH':
            obj.hide_render = True
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from social_skyline import build
    build(s, cam, sun)
    if '--preview' in args:
        s.render.resolution_percentage = 25
    else:
        s.cycles.samples = 12
        s.cycles.use_denoising = True
    s.render.filepath = str((output/'city.png').resolve())
    bpy.ops.render.render(write_still=True)
else:
    from math import sin, cos, tau
    s.render.film_transparent = True
    s.render.image_settings.color_mode = 'RGBA'
    s.render.image_settings.compression = 15
    cam.data.lens = 49
    for i in range(96 if movie else 1):
        a = tau*i/96
        s.frame_set(1+2*i)
        cam.location = (104+6*sin(a), 91-5*sin(a), -49+5*cos(a))
        cam.rotation_euler = ((Vector((0, 0, -1))-cam.location).to_track_quat('-Z','Y')
                              @ Quaternion((0,0,1), -0.06+0.025*sin(a))).to_euler()
        path = Path(f'.runtime/airship/ship{i:03d}.png') if movie else output/'portrait.png'
        s.render.filepath = str(path.resolve())
        bpy.ops.render.render(write_still=True)
