"""Orthographic drawing guides from the shipped static sculpts. Run in Blender."""
from pathlib import Path
from math import pi
import bpy
from mathutils import Matrix

out = Path.cwd() / 'docs/design/character_fit/models'
for actor in ['detective', 'quer']:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(out / (actor + '_sculpt.glb')))
    bpy.context.view_layer.update()
    scene = bpy.context.scene
    objects = list(scene.objects)
    for i, angle in enumerate([0, -pi / 2, pi]):
        transform = Matrix.Translation(((i-1)*.84, 0, 0)) @ Matrix.Rotation(angle, 4, 'Z')
        for o in objects:
            if o.type != 'MESH':
                continue
            dup = bpy.data.objects.new(o.name + '_view', o.data)
            scene.collection.objects.link(dup)
            dup.matrix_world = transform @ o.matrix_world
    for o in objects:
        o.hide_render = True
    scene.world = bpy.data.worlds.new('Studio')
    scene.world.color = (.68, .64, .61)
    bpy.ops.object.camera_add(location=(0,-5,.89),rotation=(pi/2,0,0))
    scene.camera = bpy.context.object
    scene.camera.data.type = 'ORTHO'
    scene.camera.data.ortho_scale = 2.52
    for x, y, z, power in [(-2,-4,4,460),(2,2,3,380)]:
        bpy.ops.object.light_add(type='AREA', location=(x,y,z))
        light = bpy.context.object
        light.rotation_euler = (Matrix.Translation((0,0,1)).translation-light.location).to_track_quat('-Z','Y').to_euler()
        light.data.energy = power
        light.data.size = 3
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 5
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 2520
    scene.render.resolution_y = 1910
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.use_freestyle = True
    lines = bpy.context.view_layer.freestyle_settings.linesets.new('Ink')
    lines.select_crease = False
    lines.linestyle.color = (.105,.054,.04)
    lines.linestyle.thickness = 1.35
    scene.render.filepath = str(out / (actor + '_plate.png'))
    bpy.ops.render.render(write_still=True)
