"""Run with Blender on the original Overhead.blend. Only render the extra two seconds."""
import bpy
from math import cos, pi, radians
from pathlib import Path

scene = bpy.context.scene
prefs = bpy.context.preferences.addons['cycles'].preferences
prefs.compute_device_type = 'OPTIX'
prefs.refresh_devices()
for device in prefs.devices:
    device.use = device.type == 'OPTIX'
scene.cycles.device = 'GPU' if any(d.use for d in prefs.devices) else 'CPU'
scene.render.use_persistent_data = True
scene.frame_end = 240
scene.frame_set(192)
cam = scene.camera
cam.animation_data_clear()
cam.data.animation_data_clear()
out = Path(bpy.data.filepath).parent
for frame in range(193, 241):
    scene.frame_set(frame)
    u = (1 - cos(pi * (frame - 192) / 48)) / 2
    cam.location = (0, 8 + 0.65*u, 7.3 - 0.12*u)
    cam.rotation_euler = (radians(133 - 17*u), 0, radians(-3 + 2*u))
    cam.data.lens = 16 + 0.6*u
    scene.render.filepath = str(out / f'tail{frame:04d}.png')
    bpy.ops.render.render(write_still=True)
