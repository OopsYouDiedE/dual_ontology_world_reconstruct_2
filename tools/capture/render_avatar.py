"""One Kumotori look for the aircraft, street opening, Hill1915 and multi-gravity atrium."""
import os
import sys
from math import cos, pi, radians
from pathlib import Path
import bpy
from mathutils import Vector, Quaternion

root = Path(os.environ.get('LEARN_REBUILT', Path.home()/'Documents/learn_rebuilt'))
ship = Path('docs/trailer/Kumotori_IV.blend').resolve()
sources = {
    'portrait': ship,
    'street': Path('.runtime/pv2257/open_sky/Overhead.blend').resolve(),
    'hill': root/'hill1915_kumotori_video/Hill1915_Kumotori_Styled.blend',
    'atrium': root/'multigravity_kowloon/MultiGravity_Kowloon_Master_V3_Cinematography.blend',
}
out = Path('.runtime/airship').resolve()
args = sys.argv[sys.argv.index('--')+1:]
preview = '--preview' in args
movie = '--movie' in args

# Apply actual material datablocks to matching surfaces; retain architectural
# materials that do not occur on the aircraft, e.g. ashlar, plaster and signage.
aliases = {
    'Brass': ('brass', 'gold_leaf'),
    'Cast iron': ('castiron', 'cast_iron', 'iron_wrought', 'steel_riveted'),
    'Cypress': ('cypress', 'cedar_timber', 'wood_cedar'),
    'Ebony': ('ebony', 'lacquerblack', 'cable_tarblack'),
    'Vermilion': ('valve_vermilion', 'wood_vermilion', 'paint_crimson'),
    'Verdigris': ('verdigris_pipe', 'verdigris_copper', 'green_enamel'),
    'Amber glass': ('amber_window', 'glow_warm_shop'),
    'Lamp': ('lantern_glow', 'lantern_amber', 'glow_amberbox'),
}


def match_materials():
    existing = list(bpy.data.materials)
    with bpy.data.libraries.load(str(ship)) as (src, dst):
        names = list(src.materials)
        dst.materials = names[:]
    palette = dict(zip(names, dst.materials))
    for m in existing:
        target = m.name if m.name in palette else next(
            (key for key, parts in aliases.items() if any(p in m.name.lower() for p in parts)), None)
        if target:
            m.user_remap(palette[target])


def lighting(scene, kind):
    scene.render.engine = 'CYCLES'
    scene.render.use_compositing = False
    scene.render.use_motion_blur = False
    scene.render.use_persistent_data = True
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - Medium High Contrast'
    scene.view_settings.exposure = -.05
    scene.view_settings.gamma = 1
    scene.world.node_tree.nodes['Background'].inputs[1].default_value = .95
    mix = next((n for n in scene.world.node_tree.nodes if n.type == 'MIX_RGB'), None)
    ambient = (.38,.5,.7,1)
    if mix:
        mix.inputs[1].default_value = ambient
    else:
        scene.world.node_tree.nodes['Background'].inputs[0].default_value = ambient
    for o in scene.objects:
        if o.type != 'LIGHT':
            continue
        if o.data.type == 'SUN':
            o.rotation_euler = Vector((.6,.65,.48)).to_track_quat('Z','Y').to_euler()
            o.data.color = (1,.66,.38)
            o.data.energy = 5
            o.data.angle = .14
        elif kind == 'atrium':
            o.data.energy *= .09
            o.data.color = ambient[:3] if 'Skylight' in o.name else (1,.55,.24)
    if kind == 'atrium':
        # Bring the exterior sky fill into the enclosed central well.
        for y in (8,23,36):
            light = bpy.data.lights.new('Skylight bounce','POINT')
            light.color = ambient[:3]
            light.energy = 7600
            light.shadow_soft_size = 4
            obj = bpy.data.objects.new('Skylight bounce',light)
            obj.location = (0,y,13)
            scene.collection.objects.link(obj)


def render(kind):
    bpy.ops.wm.open_mainfile(filepath=str(sources[kind]), use_scripts=False)
    scene = bpy.context.scene
    scene.timeline_markers.clear()
    scene.frame_set(1)
    if kind != 'portrait':
        match_materials()
    if kind in ('hill','atrium'):
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        from social_signs import replace_signs
        replace_signs(scene,kind)
    lighting(scene,kind)
    prefs = bpy.context.preferences.addons['cycles'].preferences
    prefs.compute_device_type = 'OPTIX'
    prefs.get_devices()
    if any(d.type=='OPTIX' for d in prefs.devices):
        for d in prefs.devices:
            d.use = d.type=='OPTIX'
        scene.cycles.device = 'GPU'
    scene.cycles.use_denoising = True
    scene.cycles.samples = 3 if preview else 5 if movie else 24
    scene.render.film_transparent = kind=='portrait'
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA' if kind=='portrait' else 'RGB'
    scene.render.image_settings.compression = 15
    scene.render.resolution_percentage = 100
    cam = scene.camera
    aspect = {'hill':16/9,'atrium':4/3}.get(kind,1)
    if kind=='street':
        bpy.data.collections['Kumotori_TypeIV_96m'].hide_render = True
        for o in scene.objects:
            if o.name.startswith('Keel'):
                o.hide_render = True
        cam.animation_data_clear()
        cam.data.animation_data_clear()
        cam.rotation_euler = (radians(145),0,0)
        cam.data.lens = 20
        ramp = scene.world.node_tree.nodes['Color Ramp'].color_ramp
        ramp.elements[0].color = (.12,.32,.65,1)
        ramp.elements[1].color = (1.55,.92,.62,1)
        ramp.elements.new(.53).color = (.68,.63,.68,1)
    elif kind=='portrait':
        cam.data.lens = 49
        cam.location = (104,91,-44)
        cam.rotation_euler = ((Vector((0,0,-1))-cam.location).to_track_quat('-Z','Y')
                              @ Quaternion((0,0,1),-.06)).to_euler()
    elif kind=='atrium':
        bpy.data.collections['MOD_10_Steam_Volumetrics'].hide_render = True
        cam = bpy.data.objects.new('Profile',bpy.data.cameras.new('Profile'))
        scene.collection.objects.link(cam)
        scene.camera = cam
        cam.data.lens = 21
    width = 1152 if preview else (1152 if kind=='hill' else 960) if movie else 2048
    scene.render.resolution_x = width
    scene.render.resolution_y = round(width/aspect)
    for i in (range(49) if movie else [24]):
        u = .5-.5*cos(pi*i/48)
        if kind=='atrium':
            cam.location = (1,15+2*u,13+u)
            cam.rotation_euler = (Vector((-10,19+2*u,16))-cam.location).to_track_quat('-Z','Y').to_euler()
        elif kind=='hill':
            frame = 16+48*u
            scene.frame_set(int(frame),subframe=frame%1)
        name = f'{kind}/take{i:02d}' if movie else kind
        path = out/(name+('-proof' if preview else '')+'.png')
        path.parent.mkdir(parents=True,exist_ok=True)
        scene.render.filepath = str(path)
        bpy.ops.render.render(write_still=True)


for kind in sources:
    if kind in args or (not any(k in args for k in sources) and (not movie or kind in ('hill','atrium'))):
        render(kind)
