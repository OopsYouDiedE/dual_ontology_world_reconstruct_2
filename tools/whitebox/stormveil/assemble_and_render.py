"""
Master Assembler & Architectural Summary Exporter for Stormveil Castle (m10_00_00_00).
Imports all 10 modular zones (zone_01.glb .. zone_10.glb) from assets/architecture/stormveil/
and writes merged .blend/.glb + stormveil_boxes.json into .runtime/whitebox/stormveil/.
"""
import json
import os
import bpy
from mathutils import Vector

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
ZONES_DIR = os.path.join(REPO_ROOT, "assets", "architecture", "stormveil")
OUT_DIR = os.path.join(REPO_ROOT, ".runtime", "whitebox", "stormveil")
os.makedirs(OUT_DIR, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)

zone_stats = {}
all_boxes = []

for i in range(1, 11):
    zid = f"zone_{i:02d}"
    glb_path = os.path.join(ZONES_DIR, f"{zid}.glb")
    if not os.path.exists(glb_path):
        print(f"[WARN] Missing {glb_path}")
        continue
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=glb_path)
    added = [o for o in bpy.data.objects if o not in before]

    col = bpy.data.collections.new(zid)
    bpy.context.scene.collection.children.link(col)

    meshes = 0
    tris = 0
    for o in added:
        for c in list(o.users_collection):
            c.objects.unlink(o)
        col.objects.link(o)
        if o.type == 'MESH':
            meshes += 1
            tris += sum(max(0, len(p.vertices) - 2) for p in o.data.polygons)
            corners = [o.matrix_world @ Vector(c) for c in o.bound_box]
            xs = [c.x for c in corners]
            ys = [c.z for c in corners]
            zs = [c.y for c in corners]
            mat_name = o.data.materials[0].name if o.data.materials else "WB_wall"
            all_boxes.append({
                "zone": zid,
                "name": o.name,
                "mat": mat_name,
                "x": [round(min(xs), 2), round(max(xs), 2)],
                "y": [round(min(ys), 2), round(max(ys), 2)],
                "z": [round(min(zs), 2), round(max(zs), 2)],
            })
    zone_stats[zid] = {"meshes": meshes, "tris": tris}
    print(f"[MERGED] {zid}: {meshes} meshes, {tris} tris")

full_blend = os.path.join(OUT_DIR, "stormveil_castle_whitebox_full.blend")
full_glb = os.path.join(OUT_DIR, "stormveil_castle_whitebox_full.glb")
bpy.ops.wm.save_as_mainfile(filepath=full_blend)
bpy.ops.export_scene.gltf(
    filepath=full_glb,
    export_format='GLB',
    use_selection=False,
    export_apply=True,
    export_yup=True,
    export_materials='EXPORT',
)

summary = {
    "zones": zone_stats,
    "total_meshes": sum(v["meshes"] for v in zone_stats.values()),
    "total_tris": sum(v["tris"] for v in zone_stats.values()),
    "boxes": all_boxes,
}
with open(os.path.join(OUT_DIR, "stormveil_boxes.json"), "w", encoding="utf-8") as f:
    json.dump(summary, f)
print(f"[MASTER EXPORT OK] Total meshes={summary['total_meshes']}, tris={summary['total_tris']}")
