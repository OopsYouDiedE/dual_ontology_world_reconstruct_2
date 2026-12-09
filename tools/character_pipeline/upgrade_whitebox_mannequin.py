#!/usr/bin/env python3
"""
upgrade_whitebox_mannequin.py

Upgrades the blocky WhiteboxMannequin mesh inside
`assets/characters/animations/whitebox_controller_anims.glb` to a smooth,
sculpted UE5-Manny-style articulated whitebox humanoid (two-tone alabaster shell
+ dark-slate mechanical joints) while preserving the exact 52-bone Mixamo
`whitebox_rig` skeleton and all 31 retargeted UAL1/UAL2 animations verbatim.

Usage:
    /home/spark/tools/blender --background --python-exit-code 1 \
        --python tools/character_pipeline/upgrade_whitebox_mannequin.py -- \
        --glb assets/characters/animations/whitebox_controller_anims.glb
"""

from __future__ import annotations

import argparse
import math
import sys
from typing import Dict, List, Tuple

import bmesh
import bpy
from mathutils import Matrix, Vector


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _find_armature() -> bpy.types.Object:
    for obj in bpy.data.objects:
        if obj.type == "ARMATURE":
            return obj
    raise RuntimeError("No armature found in GLB")


def _make_material(name: str, rgba: Tuple[float, float, float, float], roughness: float, metallic: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return mat


def _basis_for_segment(p0: Vector, p1: Vector) -> Tuple[Matrix, float]:
    diff = p1 - p0
    length = diff.length
    if length < 1e-4:
        return Matrix.Translation(p0), 0.0
    z_axis = diff.normalized()
    ref = Vector((0.0, 0.0, 1.0)) if abs(z_axis.z) < 0.92 else Vector((1.0, 0.0, 0.0))
    x_axis = ref.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()
    rot = Matrix((
        (x_axis.x, y_axis.x, z_axis.x, 0.0),
        (x_axis.y, y_axis.y, z_axis.y, 0.0),
        (x_axis.z, y_axis.z, z_axis.z, 0.0),
        (0.0, 0.0, 0.0, 1.0),
    ))
    return Matrix.Translation(p0) @ rot, length


def _add_tapered_capsule(
    bm: bmesh.types.BMesh,
    p0: Vector,
    p1: Vector,
    rx0: float,
    ry0: float,
    rx1: float,
    ry1: float,
    mat_index: int,
    vg_layer,
    bone_idx: int,
    rings: int = 8,
    segs: int = 16,
    cap_scale: float = 0.72,
) -> None:
    xf, length = _basis_for_segment(p0, p1)
    if length < 1e-4:
        return

    # Profile along z from -cap_r0 to length + cap_r1 with smooth rounded caps
    cap0 = min(rx0, ry0) * cap_scale
    cap1 = min(rx1, ry1) * cap_scale

    z_steps: List[Tuple[float, float, float]] = []
    # Bottom cap rings
    for i in range(1, 3):
        ang = (math.pi * 0.5) * (i / 3.0)
        z = -cap0 * math.cos(ang)
        s = math.sin(ang)
        z_steps.append((z, rx0 * s, ry0 * s))
    # Shaft rings
    for i in range(rings + 1):
        t = i / float(rings)
        # Slight anatomical muscle swell near upper-mid shaft
        swell = 1.0 + 0.08 * math.sin(t * math.pi)
        rx = (rx0 * (1.0 - t) + rx1 * t) * swell
        ry = (ry0 * (1.0 - t) + ry1 * t) * swell
        z_steps.append((t * length, rx, ry))
    # Top cap rings
    for i in range(1, 3):
        ang = (math.pi * 0.5) * (i / 3.0)
        z = length + cap1 * math.sin(ang)
        s = math.cos(ang)
        z_steps.append((z, rx1 * s, ry1 * s))

    ring_verts: List[List[bmesh.types.BMVert]] = []
    for z, rx, ry in z_steps:
        row: List[bmesh.types.BMVert] = []
        for s in range(segs):
            a = (2.0 * math.pi * s) / segs
            local = Vector((math.cos(a) * rx, math.sin(a) * ry, z))
            v = bm.verts.new(xf @ local)
            v[vg_layer][bone_idx] = 1.0
            row.append(v)
        ring_verts.append(row)

    v_bot = bm.verts.new(xf @ Vector((0.0, 0.0, -cap0)))
    v_bot[vg_layer][bone_idx] = 1.0
    v_top = bm.verts.new(xf @ Vector((0.0, 0.0, length + cap1)))
    v_top[vg_layer][bone_idx] = 1.0

    # Bottom fan
    first = ring_verts[0]
    for s in range(segs):
        f = bm.faces.new((v_bot, first[(s + 1) % segs], first[s]))
        f.material_index = mat_index
        f.smooth = True
    # Quads between rings
    for r in range(len(ring_verts) - 1):
        r0 = ring_verts[r]
        r1 = ring_verts[r + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_index
            f.smooth = True
    # Top fan
    last = ring_verts[-1]
    for s in range(segs):
        f = bm.faces.new((v_top, last[s], last[(s + 1) % segs]))
        f.material_index = mat_index
        f.smooth = True


def _add_ellipsoid(
    bm: bmesh.types.BMesh,
    center: Vector,
    radii: Vector,
    mat_index: int,
    vg_layer,
    bone_idx: int,
    subdivisions: int = 2,
) -> None:
    ret = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=1.0)
    verts = ret["verts"]
    for v in verts:
        v.co = Vector((
            center.x + v.co.x * radii.x,
            center.y + v.co.y * radii.y,
            center.z + v.co.z * radii.z,
        ))
        v[vg_layer][bone_idx] = 1.0
    vert_set = set(verts)
    for f in bm.faces:
        if f.verts[0] in vert_set:
            f.material_index = mat_index
            f.smooth = True


def build_sculpted_mannequin(armature: bpy.types.Object) -> bpy.types.Object:
    # Remove old mannequin mesh(es)
    for obj in list(bpy.data.objects):
        if obj.type == "MESH":
            bpy.data.objects.remove(obj, do_unlink=True)

    mesh = bpy.data.meshes.new("WhiteboxMannequinMesh")
    obj = bpy.data.objects.new("WhiteboxMannequin", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = armature

    # Two-tone UE5-Manny style materials
    mat_shell = _make_material("Mannequin_Shell", (0.84, 0.86, 0.89, 1.0), roughness=0.55, metallic=0.04)
    mat_joint = _make_material("Mannequin_Joint", (0.24, 0.27, 0.33, 1.0), roughness=0.42, metallic=0.18)
    mesh.materials.append(mat_shell)  # index 0
    mesh.materials.append(mat_joint)  # index 1

    # Create vertex groups matching armature bones
    bone_index: Dict[str, int] = {}
    for idx, b in enumerate(armature.data.bones):
        obj.vertex_groups.new(name=b.name)
        bone_index[b.name] = idx

    bm = bmesh.new()
    vg_layer = bm.verts.layers.deform.verify()

    bones = armature.data.bones

    def bpos(name: str) -> Tuple[Vector, Vector]:
        b = bones[name]
        return b.head_local.copy(), b.tail_local.copy()

    def find_bone(suffix: str) -> str:
        for candidate in (f"mixamorig:{suffix}", f"mixamorig_{suffix}", suffix):
            if candidate in bones:
                return candidate
        raise KeyError(f"Bone not found: {suffix}")

    def seg(suffix: str, rx0: float, ry0: float, rx1: float, ry1: float, mat_idx: int = 0, inset0: float = 0.0, inset1: float = 0.0, segs: int = 16) -> None:
        bn = find_bone(suffix)
        h, t = bpos(bn)
        d = t - h
        if d.length > 1e-4:
            dn = d.normalized()
            h = h + dn * inset0
            t = t - dn * inset1
        _add_tapered_capsule(bm, h, t, rx0, ry0, rx1, ry1, mat_idx, vg_layer, bone_index[bn], rings=6, segs=segs)

    def joint(suffix: str, radius: float, at_tail: bool = False, offset: Vector = Vector((0, 0, 0))) -> None:
        bn = find_bone(suffix)
        h, t = bpos(bn)
        c = (t if at_tail else h) + offset
        _add_ellipsoid(bm, c, Vector((radius, radius, radius)), 1, vg_layer, bone_index[bn], subdivisions=2)

    # Torso: pelvis, lower waist, upper ribcage, collar/shoulders
    seg("Hips", 0.135, 0.105, 0.125, 0.095, mat_idx=0, segs=18)
    seg("Spine", 0.118, 0.092, 0.132, 0.102, mat_idx=0, segs=18)
    seg("Spine1", 0.132, 0.102, 0.155, 0.115, mat_idx=0, segs=18)
    seg("Spine2", 0.158, 0.116, 0.140, 0.102, mat_idx=0, segs=18)
    joint("Spine", 0.088)
    joint("Spine2", 0.092)

    # Neck & sculpted anatomical head + visor brow line
    seg("Neck", 0.048, 0.048, 0.044, 0.044, mat_idx=1, segs=14)
    head_bn = find_bone("Head")
    hh, ht = bpos(head_bn)
    head_dir = (ht - hh).normalized() if (ht - hh).length > 1e-4 else Vector((0, 0, 1))
    head_center = hh + head_dir * 0.105
    _add_ellipsoid(bm, head_center, Vector((0.084, 0.098, 0.112)), 0, vg_layer, bone_index[head_bn], subdivisions=3)
    # Subtle dark visor band on front of head so facing direction reads immediately
    visor_center = head_center + Vector((0.0, -0.072, 0.012))
    _add_ellipsoid(bm, visor_center, Vector((0.056, 0.024, 0.020)), 1, vg_layer, bone_index[head_bn], subdivisions=2)

    # Arms & legs (Left and Right)
    for side in ("Left", "Right"):
        # Shoulder / clavicle plate + mechanical ball joint
        seg(f"{side}Shoulder", 0.058, 0.055, 0.062, 0.058, mat_idx=0, segs=14)
        joint(f"{side}Arm", 0.056)
        # Upper arm
        seg(f"{side}Arm", 0.048, 0.048, 0.040, 0.040, mat_idx=0, inset0=0.028, inset1=0.024, segs=14)
        # Elbow joint
        joint(f"{side}ForeArm", 0.040)
        # Forearm
        seg(f"{side}ForeArm", 0.040, 0.038, 0.029, 0.026, mat_idx=0, inset0=0.022, inset1=0.018, segs=14)
        # Wrist joint + sculpted palm
        joint(f"{side}Hand", 0.028)
        seg(f"{side}Hand", 0.034, 0.018, 0.036, 0.014, mat_idx=0, inset0=0.008, segs=12)

        # Hip joint + sculpted thigh
        joint(f"{side}UpLeg", 0.068)
        seg(f"{side}UpLeg", 0.074, 0.076, 0.054, 0.056, mat_idx=0, inset0=0.032, inset1=0.030, segs=16)
        # Knee joint + sculpted calf
        joint(f"{side}Leg", 0.052)
        seg(f"{side}Leg", 0.054, 0.056, 0.038, 0.040, mat_idx=0, inset0=0.028, inset1=0.024, segs=16)
        # Ankle joint + sculpted boot/foot
        joint(f"{side}Foot", 0.038)
        seg(f"{side}Foot", 0.042, 0.036, 0.040, 0.024, mat_idx=0, segs=12)
        try:
            seg(f"{side}ToeBase", 0.038, 0.022, 0.032, 0.016, mat_idx=0, segs=10)
        except KeyError:
            pass

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    # Bind Armature modifier
    mod = obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = armature
    return obj


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--glb", required=True)
    args = parser.parse_args(argv)

    _clear_scene()
    bpy.ops.import_scene.gltf(filepath=args.glb)
    arm = _find_armature()
    anim_count = len(bpy.data.actions)
    mannequin = build_sculpted_mannequin(arm)
    print(f"Built sculpted mannequin: verts={len(mannequin.data.vertices)}, faces={len(mannequin.data.polygons)}, actions={anim_count}")

    bpy.ops.export_scene.gltf(
        filepath=args.glb,
        export_format="GLB",
        export_animations=True,
        export_nla_strips=True,
        export_anim_single_armature=True,
        export_skins=True,
        export_materials="EXPORT",
    )
    print(f"Exported upgraded GLB to {args.glb}")


if __name__ == "__main__":
    main()
