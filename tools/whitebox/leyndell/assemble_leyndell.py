import bpy
import glob
import os

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
ZONES_DIR = os.path.join(REPO_ROOT, "assets", "architecture", "leyndell")
OUT_DIR = os.path.join(REPO_ROOT, ".runtime", "whitebox", "leyndell")
os.makedirs(OUT_DIR, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)

for p in sorted(glob.glob(os.path.join(ZONES_DIR, "zone_*.glb"))):
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(p))

meshes = [o for o in bpy.data.objects if o.type == "MESH"]
tri_count = 0
for o in meshes:
    o.data.calc_loop_triangles()
    tri_count += len(o.data.loop_triangles)

blend_out = os.path.join(OUT_DIR, "leyndell_shunning_grounds_full.blend")
glb_out = os.path.join(OUT_DIR, "leyndell_shunning_grounds_full.glb")
bpy.ops.wm.save_as_mainfile(filepath=blend_out)
bpy.ops.export_scene.gltf(filepath=glb_out, export_format='GLB')
print(f"[LEYNDELL MASTER EXPORT OK] Total meshes={len(meshes)}, tris={tri_count}")
