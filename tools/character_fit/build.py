"""Blender foreground-free fitting workshop.

blender -b -t 6 --factory-startup --python-exit-code 1 -P tools/character_fit/build.py -- --render 1
"""
from pathlib import Path
import argparse
import json
import sys
from math import pi,sin,cos
import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
OUT=ROOT/'docs/design/character_fit'
WORK=ROOT/'artifacts/figure_fit'
WORK.mkdir(parents=True,exist_ok=True)
sys.path.insert(0,str(HERE))
from wardrobe import Wardrobe
from tailor import linear
from release import controls,landmarks,pack,verify_keys
from pigment import finish,transfer_light

STATES=['1 Full outfit','2 Daywear','3 Training clothes','4 Anatomy study','5 Eye movement study']


def params():
    p=argparse.ArgumentParser()
    p.add_argument('--cast',nargs='+')
    p.add_argument('--render',type=int,nargs='+',default=[])
    p.add_argument('--save',action='store_true')
    p.add_argument('--export',action='store_true')
    p.add_argument('--angle',type=float,default=0)
    p.add_argument('--size',type=int,default=1100)
    p.add_argument('--samples',type=int,default=3)
    p.add_argument('--face',action='store_true')
    p.add_argument('--tag',default='study')
    return p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])


def point_at(obj,target):
    obj.rotation_euler=(Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()


def studio(makers,args):
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.samples=args.samples
    scene.cycles.use_denoising=True
    scene.cycles.max_bounces=2
    scene.cycles.diffuse_bounces=1
    scene.render.image_settings.file_format='PNG'
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform='Standard'
    scene.view_settings.exposure=0
    scene.world=bpy.data.worlds.new('Paper sky')
    # Blender 5 worlds and materials have node trees by default.
    world=scene.world.node_tree
    bg=world.nodes.get('Background')
    bg.inputs[0].default_value=(.78,.84,1,1)
    bg.inputs[1].default_value=.52
    rays=world.nodes.new('ShaderNodeLightPath')
    paper=world.nodes.new('ShaderNodeBackground')
    paper.inputs[0].default_value=(*linear('f3e7cf'),1)
    shader=world.nodes.new('ShaderNodeMixShader')
    world.links.new(rays.outputs['Is Camera Ray'],shader.inputs[0])
    world.links.new(bg.outputs[0],shader.inputs[1])
    world.links.new(paper.outputs[0],shader.inputs[2])
    world.links.new(shader.outputs[0],world.nodes.get('World Output').inputs['Surface'])
    lights=bpy.data.collections.new('Studio')
    scene.collection.children.link(lights)
    for x,y,z,energy,color in [(-3,-4,5,365,(1,.88,.72)),(3,-3,2.6,95,(.68,.79,1.)),
                        (2,2,4,550,(1,.87,.66))]:
        light=bpy.data.lights.new('Softbox','AREA')
        light.energy=energy
        light.size=3.5
        light.color=color
        obj=bpy.data.objects.new('Softbox',light)
        lights.objects.link(obj)
        obj.location=(x,y,z)
        point_at(obj,(0,0,1.2))
    camera=bpy.data.cameras.new('Orthographic')
    camera.type='ORTHO'
    scene.camera=cam=bpy.data.objects.new('Measure',camera)
    lights.objects.link(cam)
    angle=args.angle*pi/180
    columns=len(makers)
    width=(.65 if args.face else .54)*columns
    view=(.42 if args.face else 1.98)
    target=(0,0,makers[0].height/1000-.148 if args.face else .93)
    camera.ortho_scale=view*max(1,width)
    scene.render.resolution_x=round(args.size*width)
    scene.render.resolution_y=args.size
    cam.location=(8*sin(angle),-8*cos(angle),target[2])
    point_at(cam,target)
    for i,m in enumerate(makers):
        m.handle.location.x=(i-(columns-1)*.5)*(1.03 if not args.face else .27)
        if not hasattr(m,'gesture'):continue
        lens=bpy.data.cameras.new(m.key+' | 45° down')
        lens.type='ORTHO'
        lens.ortho_scale=1.74*max(1,width)
        lens.display_size=.18
        eye=bpy.data.objects.new(m.key+' | yaw 45° down 45°',lens)
        lights.objects.link(eye)
        centre=(m.handle.location.x,0,.93)
        eye.location=(centre[0]+4,-4,centre[2]+32**.5)
        point_at(eye,centre)


def layers(makers):
    scene=bpy.context.scene
    for i,state in enumerate(STATES):
        vl=scene.view_layers[0] if i==0 else scene.view_layers.new(state)
        vl.name=state
        vl.use=(i==0)
        for m in makers:
            lc=vl.layer_collection.children[m.collection.name]
            for sub in lc.children:
                sub.exclude=str(i+1) not in sub.collection['fit_states']
    # Select the occluding contour only. Creases and fine marks live in
    # the UV art so the linework travels with the actual cloth.
    if bpy.app.build_options.freestyle:
        scene.render.use_freestyle=True
        scene.render.line_thickness=max(.55,scene.render.resolution_y/1040)
        for vl in scene.view_layers:
            settings=vl.freestyle_settings
            line=settings.linesets[0] if settings.linesets else settings.linesets.new('Outer contour')
            line.select_crease=False
            line.select_border=True
            line.select_silhouette=True
            if line.linestyle is None:
                line.linestyle=bpy.data.linestyles.new('Fine nib')
            line.linestyle.color=linear('31212a')
            line.linestyle.thickness=1.42
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            sp=area.spaces.active
            sp.overlay.show_overlays=False
            sp.shading.color_type='MATERIAL'
            sp.shading.show_cavity=True
            sp.shading.cavity_type='WORLD'
            sp.shading.light='STUDIO'
            sp.region_3d.view_perspective='ORTHO'
            sp.region_3d.view_location=(0,0,.93)
            sp.region_3d.view_distance=max(1.9,len(makers)*.73)
            sp.region_3d.view_rotation=(.70710678,.70710678,0,0)


def main(args):
    data=json.loads((OUT/'atlas.js').read_text(encoding='utf8').split('=',1)[1])
    by_key={c['key']:c for c in data}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    makers=[]
    for key in (args.cast or by_key):
        m=Wardrobe(by_key[key])
        m.build()
        from garment_views import fit_character
        fit_character(m)
        from sewing import sew
        sew(m)
        finish(m)
        controls(m)
        from gesture import install
        install(m)
        import dressing
        dressing.install(m)
        points=landmarks(m)
        if args.export or args.save:
            print('Active allowances',key,verify_keys(m))
        if args.export:
            print('Pack',key,pack(m,OUT/'models'/(key+'.js'),points))
        transfer_light(m)
        makers.append(m)
        print(key,len(m.parts),'parts')
        for part in m.parts:
            if part.data.validate(verbose=False):
                raise ValueError('Mesh required repair: '+part.name)
    from finishing import bake,apply
    if args.export:
        bake(makers)
    if args.save or args.render:
        for m in makers:
            apply(m)
    studio(makers,args)
    layers(makers)
    scene=bpy.context.scene
    scene.timeline_markers.new("A pose",frame=1)
    scene.timeline_markers.new("Registered actions",frame=25)
    scene.timeline_markers.new("Return",frame=49)
    if args.save:
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'models'/(args.tag+'.blend')),compress=True)
    for i in args.render:
        vl=scene.view_layers[STATES[i-1]]
        for other in scene.view_layers:
            other.use=other==vl
        scene.render.filepath=str(WORK/(args.tag+str(i)+'.png'))
        bpy.ops.render.render(write_still=True,layer=vl.name)


if __name__=='__main__':
    main(params())
