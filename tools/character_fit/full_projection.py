"""Reproject the exported sculpt GLBs without changing the source meshes.
Run from repo root with Blender -b --factory-startup -P tools/character_fit/full_projection.py.
"""
from pathlib import Path
from math import pi
import json
import bpy
import numpy as np
from mathutils import Matrix

out = Path.cwd()/'docs/design/character_fit/models'
results = []
for actor in ['detective','quer']:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(out/(actor+'_sculpt.glb')))
    bpy.context.view_layer.update()
    scene = bpy.context.scene
    objects = list(scene.objects)
    body = next(o for o in objects if o.name.endswith('.SOMA-X'))
    def world(obj):
        return np.array([obj.matrix_world@v.co for v in obj.data.vertices], dtype=float)*1000
    p = world(body)
    eyes = np.array([world(o).mean(0) for o in objects if '.Pupil' in o.name])
    assert len(eyes)==2
    foot = p[:,2].min()
    mid = p[abs(p[:,0])<.01]
    groin = mid[mid[:,2].argmin()]
    finger = p[abs(p[:,0])>250,2].min()
    # Minimum of the anterior jaw, ahead of the neck and below the mouth.
    eye = eyes[:,2].mean()
    jaw = mid[(mid[:,1]<-55)&(mid[:,2]>eye-128)&(mid[:,2]<eye-52)]
    chin = jaw[:,2].min()
    result = dict(eye=eye, foot=foot, chin=chin, groin=groin[2], finger=finger,
                  pupilSpan=np.ptp(eyes[:,0]), pupilDepth=eyes[:,1].mean())
    results.append({k:round(float(v),3) for k,v in result.items()})
    print('anchors',actor,results[-1])
    scene.world=bpy.data.worlds.new('Studio')
    scene.world.color=(.46,.49,.53)
    bpy.ops.object.camera_add(location=(0,-5,.89),rotation=(pi/2,0,0))
    scene.camera=bpy.context.object
    scene.camera.data.type='ORTHO'
    scene.camera.data.ortho_scale=1.91
    bpy.ops.object.light_add(type='AREA',location=(-2,-3,3.5),rotation=(.82,0,-.52))
    bpy.context.object.data.energy=340
    bpy.context.object.data.shape='DISK'
    bpy.context.object.data.size=3
    scene.render.engine='CYCLES'
    scene.cycles.samples=4
    scene.cycles.use_denoising=True
    scene.render.resolution_x=540
    scene.render.resolution_y=1080
    scene.render.resolution_percentage=100
    scene.render.film_transparent=True
    scene.render.image_settings.color_mode='RGBA'
    original = {o:o.matrix_world.copy() for o in objects if not o.parent}
    for side,angle in enumerate([0,-pi/2,pi]):
        for obj,matrix in original.items():
            obj.matrix_world=Matrix.Rotation(angle,4,'Z')@matrix
        scene.render.filepath=str(out/f'{actor}_ortho{side}.png')
        bpy.ops.render.render(write_still=True)
(out/'full_projection.js').write_text('const projection = '+json.dumps(results,indent=2)+'\n',encoding='utf8')
