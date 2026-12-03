"""Blender integration smoke test (without network or production assets)."""
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools" / "character_pipeline"))
from wardrobe_bake import MASK, bake, mesh_object, planes, stitch, surface


def mesh(name, points, faces):
    data = bpy.data.meshes.new(name)
    data.from_pydata(points, [], faces)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    return obj


def cube(name, size):
    bpy.ops.mesh.primitive_cube_add(size=size)
    bpy.context.object.name = name
    return bpy.context.object


def fails(call, message):
    try:
        call()
    except ValueError as exc:
        assert message in str(exc), str(exc)
    else:
        raise AssertionError(f"Expected error: {message}")


def run():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    left = [(-1, 0, 0), (0, 0, 0), (0, 1, 0), (-1, 1, 0)]
    right = [(0.002, 0, 0), (1, 0, 0), (1, 1, 0), (0.002, 1, 0)]
    coat = mesh("Coat", left + right, [(0, 1, 2, 3), (4, 5, 6, 7)])
    coat.data.uv_layers.new(name="PanelUV")
    for i, loop_uv in enumerate(coat.data.uv_layers.active.data):
        loop_uv.uv = (i / 8, 0.5)
    for name in ("Bodice", "Sleeve"):
        coat.data.materials.append(bpy.data.materials.new(name))
    coat.data.polygons[1].material_index = 1
    armature = bpy.data.armatures.new("Rig")
    rig = bpy.data.objects.new("Rig", armature)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name in ("Torso", "Arm"):
        bone = armature.edit_bones.new(name)
        bone.tail.z = 1
    bpy.ops.object.mode_set(mode="OBJECT")
    coat.modifiers.new("Rig", "ARMATURE").object = rig
    coat.vertex_groups.new(name="Torso").add([0, 1, 2, 3], 1, "REPLACE")
    coat.vertex_groups.new(name="Arm").add([4, 5, 6, 7], 1, "REPLACE")
    seams = [{"edges": [[1, 2], [4, 7]]}]
    bpy.context.view_layer.update()
    fails(lambda: stitch(coat, seams, 0.001), "gap")
    assert len(coat.data.vertices) == 8
    assert stitch(coat, seams, 0.004) == 2
    assert len(coat.data.vertices) == 6 and len(coat.data.polygons) == 2
    assert sorted(p.material_index for p in coat.data.polygons) == [0, 1]
    assert sorted(loop.uv.x for loop in coat.data.uv_layers.active.data) == [i / 8 for i in range(8)]
    for v in coat.data.vertices:
        weights = sorted(group.weight for group in v.groups)
        assert weights == ([0.5, 0.5] if abs(v.co.x) < 0.01 else [1.0]), weights

    inner = cube("Lining", 1)
    shell = cube("SafeCell", 2)
    guard = inner.data.attributes.new("wardrobe_protected", "BOOLEAN", "FACE")
    guard.data[0].value = True
    candidate = inner.data.attributes.new("wardrobe_candidate", "BOOLEAN", "FACE")
    for item in candidate.data:
        item.value = True
    part = {"cells": [shell.name], "frames": [1, 5.5], "clearance_m": 0.05, "motion_allowance_m": 0.05}
    recipe = {"coverage": {inner.name: part}}
    scene = bpy.context.scene
    scene.frame_set(8, subframe=0.25)
    assert bake(recipe)["hidden_faces"] == {"Lining": 1}
    assert len(inner.data.polygons) == 6 and sum(a.value for a in inner.data.attributes[MASK].data) == 1
    assert (scene.frame_current, scene.frame_subframe) == (8, 0.25)
    fails(lambda: bake(recipe, apply=True), "audit outer coverage")
    part["reviewed_envelope"] = True
    part["motion_allowance_m"] = 0.49
    assert bake(recipe)["hidden_faces"] == {"Lining": 0}
    part["motion_allowance_m"] = 0.05

    # Each pose can be covered by a different cell; that is not a stable coverage certificate.
    alternate = cube("Alternate", 2)
    alternate.location.x = 2
    part["cells"].append(alternate.name)
    inner.keyframe_insert(data_path="location", frame=1)
    inner.location.x = 2
    inner.keyframe_insert(data_path="location", frame=5)
    assert bake(recipe)["hidden_faces"] == {"Lining": 0}
    inner.animation_data_clear()
    inner.location.x = 0
    part["cells"] = [shell.name]
    assert bake(recipe, apply=True)["hidden_faces"] == {"Lining": 1}
    assert len(mesh_object("Lining").data.polygons) == 5

    bpy.context.view_layer.update()
    points, faces = surface(shell, bpy.context.evaluated_depsgraph_get())
    fails(lambda: planes(points, faces[:-1]), "closed")
    assert len(shell.data.polygons) == 6
    print("Wardrobe bake: seam, pose envelope, opening, clearance and preview/apply checks passed")


run()
