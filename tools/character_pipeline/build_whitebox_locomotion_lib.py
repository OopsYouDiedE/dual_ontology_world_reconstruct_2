#!/usr/bin/env python3
"""
build_whitebox_locomotion_lib.py

Retargets open-source CC0 3D character controller animations from Quaternius
Universal Animation Library (UAL1 Standard + UAL2 Standard) onto the project's
unified 52-bone Mixamo skeleton (`assets/characters/heroes/detective.glb`), attaches
a lightweight untextured whitebox mannequin mesh, and exports:

    assets/characters/animations/whitebox_controller_anims.glb

Looping clips are exported with Godot's `-loop` suffix convention so Godot's
glTF importer strips `-loop` automatically and sets `loop_mode = LOOP_LINEAR`
while preserving exact clip names (including `jump_loop` and `slide_loop`).

Usage (from repository root):
    /home/spark/tools/blender --background --python-exit-code 1 \
        --python tools/character_pipeline/build_whitebox_locomotion_lib.py -- \
        --ual1 "/tmp/anim_src/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb" \
        --ual2 "/tmp/anim_src/Universal Animation Library 2[Standard]/Unreal-Godot/UAL2_Standard.glb" \
        --ref-rig "assets/characters/heroes/detective.glb" \
        --out "assets/characters/animations/whitebox_controller_anims.glb"
"""

from __future__ import annotations

import argparse
import math
import os
import sys
from typing import Dict, List, Tuple

import bpy
import bmesh
from mathutils import Euler, Matrix, Quaternion, Vector


# ---------------------------------------------------------------------------
# 52-bone UAL (UE5 mannequin naming) -> Project Mixamo 52-bone mapping
# ---------------------------------------------------------------------------
UAL_TO_MIXAMO: Dict[str, str] = {
    "pelvis": "mixamorig:Hips",
    "spine_01": "mixamorig:Spine",
    "spine_02": "mixamorig:Spine1",
    "spine_03": "mixamorig:Spine2",
    "neck_01": "mixamorig:Neck",
    "Head": "mixamorig:Head",
    # Left arm & hand
    "clavicle_l": "mixamorig:LeftShoulder",
    "upperarm_l": "mixamorig:LeftArm",
    "lowerarm_l": "mixamorig:LeftForeArm",
    "hand_l": "mixamorig:LeftHand",
    "index_01_l": "mixamorig:LeftHandIndex1",
    "index_02_l": "mixamorig:LeftHandIndex2",
    "index_03_l": "mixamorig:LeftHandIndex3",
    "middle_01_l": "mixamorig:LeftHandMiddle1",
    "middle_02_l": "mixamorig:LeftHandMiddle2",
    "middle_03_l": "mixamorig:LeftHandMiddle3",
    "ring_01_l": "mixamorig:LeftHandRing1",
    "ring_02_l": "mixamorig:LeftHandRing2",
    "ring_03_l": "mixamorig:LeftHandRing3",
    "pinky_01_l": "mixamorig:LeftHandPinky1",
    "pinky_02_l": "mixamorig:LeftHandPinky2",
    "pinky_03_l": "mixamorig:LeftHandPinky3",
    "thumb_01_l": "mixamorig:LeftHandThumb1",
    "thumb_02_l": "mixamorig:LeftHandThumb2",
    "thumb_03_l": "mixamorig:LeftHandThumb3",
    # Right arm & hand
    "clavicle_r": "mixamorig:RightShoulder",
    "upperarm_r": "mixamorig:RightArm",
    "lowerarm_r": "mixamorig:RightForeArm",
    "hand_r": "mixamorig:RightHand",
    "index_01_r": "mixamorig:RightHandIndex1",
    "index_02_r": "mixamorig:RightHandIndex2",
    "index_03_r": "mixamorig:RightHandIndex3",
    "middle_01_r": "mixamorig:RightHandMiddle1",
    "middle_02_r": "mixamorig:RightHandMiddle2",
    "middle_03_r": "mixamorig:RightHandMiddle3",
    "ring_01_r": "mixamorig:RightHandRing1",
    "ring_02_r": "mixamorig:RightHandRing2",
    "ring_03_r": "mixamorig:RightHandRing3",
    "pinky_01_r": "mixamorig:RightHandPinky1",
    "pinky_02_r": "mixamorig:RightHandPinky2",
    "pinky_03_r": "mixamorig:RightHandPinky3",
    "thumb_01_r": "mixamorig:RightHandThumb1",
    "thumb_02_r": "mixamorig:RightHandThumb2",
    "thumb_03_r": "mixamorig:RightHandThumb3",
    # Left leg
    "thigh_l": "mixamorig:LeftUpLeg",
    "calf_l": "mixamorig:LeftLeg",
    "foot_l": "mixamorig:LeftFoot",
    "ball_l": "mixamorig:LeftToeBase",
    # Right leg
    "thigh_r": "mixamorig:RightUpLeg",
    "calf_r": "mixamorig:RightLeg",
    "foot_r": "mixamorig:RightFoot",
    "ball_r": "mixamorig:RightToeBase",
}

LEFT_ARM_SUBTREE = {
    "mixamorig:LeftArm",
    "mixamorig:LeftForeArm",
    "mixamorig:LeftHand",
    "mixamorig:LeftHandIndex1", "mixamorig:LeftHandIndex2", "mixamorig:LeftHandIndex3",
    "mixamorig:LeftHandMiddle1", "mixamorig:LeftHandMiddle2", "mixamorig:LeftHandMiddle3",
    "mixamorig:LeftHandRing1", "mixamorig:LeftHandRing2", "mixamorig:LeftHandRing3",
    "mixamorig:LeftHandPinky1", "mixamorig:LeftHandPinky2", "mixamorig:LeftHandPinky3",
    "mixamorig:LeftHandThumb1", "mixamorig:LeftHandThumb2", "mixamorig:LeftHandThumb3",
}

RIGHT_ARM_SUBTREE = {
    "mixamorig:RightArm",
    "mixamorig:RightForeArm",
    "mixamorig:RightHand",
    "mixamorig:RightHandIndex1", "mixamorig:RightHandIndex2", "mixamorig:RightHandIndex3",
    "mixamorig:RightHandMiddle1", "mixamorig:RightHandMiddle2", "mixamorig:RightHandMiddle3",
    "mixamorig:RightHandRing1", "mixamorig:RightHandRing2", "mixamorig:RightHandRing3",
    "mixamorig:RightHandPinky1", "mixamorig:RightHandPinky2", "mixamorig:RightHandPinky3",
    "mixamorig:RightHandThumb1", "mixamorig:RightHandThumb2", "mixamorig:RightHandThumb3",
}

# Curated 3D Character Controller animation clips from UAL1 & UAL2 (CC0)
# Format: (source_pack, source_action_name, target_clip_name, is_loop)
CURATED_CLIPS: List[Tuple[str, str, str, bool]] = [
    # Core locomotion
    ("ual1", "Idle_Loop", "idle", True),
    ("ual1", "Walk_Loop", "walk", True),
    ("ual1", "Walk_Formal_Loop", "walk_formal", True),
    ("ual2", "Walk_Carry_Loop", "walk_carry", True),
    ("ual1", "Jog_Fwd_Loop", "run", True),
    ("ual1", "Sprint_Loop", "sprint", True),
    # Crouch & stealth
    ("ual1", "Crouch_Idle_Loop", "crouch_idle", True),
    ("ual1", "Crouch_Fwd_Loop", "crouch_walk", True),
    # Airborne & traversal
    ("ual1", "Jump_Start", "jump_start", False),
    ("ual1", "Jump_Loop", "jump_loop", True),
    ("ual1", "Jump_Land", "land", False),
    ("ual1", "Roll", "roll", False),
    ("ual2", "Slide_Start", "slide_start", False),
    ("ual2", "Slide_Loop", "slide_loop", True),
    ("ual2", "Slide_Exit", "slide_exit", False),
    ("ual2", "ClimbUp_1m", "climb_up", False),
    # World interaction & props
    ("ual1", "Interact", "interact", False),
    ("ual1", "PickUp_Table", "pickup", False),
    ("ual1", "Push_Loop", "push", True),
    ("ual1", "Fixing_Kneeling", "repair", False),
    ("ual2", "Chest_Open", "chest_open", False),
    ("ual2", "Idle_Lantern_Loop", "idle_lantern", True),
    # Seating & recovery
    ("ual1", "Sitting_Enter", "sit_enter", False),
    ("ual1", "Sitting_Idle_Loop", "sit", True),
    ("ual1", "Sitting_Exit", "sit_exit", False),
    ("ual2", "LayToIdle", "stand_up", False),
    # Dialogue & reactions
    ("ual1", "Idle_Talking_Loop", "talk", True),
    ("ual1", "Hit_Chest", "hit_react", False),
    ("ual1", "Death01", "death", False),
]


def parse_args() -> argparse.Namespace:
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser(description="Build 52-bone whitebox controller animation library GLB.")
    parser.add_argument(
        "--ual1",
        default="/tmp/anim_src/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb",
        help="Path to Quaternius UAL1_Standard.glb",
    )
    parser.add_argument(
        "--ual2",
        default="/tmp/anim_src/Universal Animation Library 2[Standard]/Unreal-Godot/UAL2_Standard.glb",
        help="Path to Quaternius UAL2_Standard.glb",
    )
    parser.add_argument(
        "--ref-rig",
        default="assets/characters/heroes/detective.glb",
        help="Reference 52-bone Mixamo hero GLB",
    )
    parser.add_argument(
        "--out",
        default="assets/characters/animations/whitebox_controller_anims.glb",
        help="Output whitebox animation library GLB path",
    )
    parser.add_argument("--fps", type=int, default=24, help="Export frame rate (default: 24)")
    return parser.parse_args(argv)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def remove_non_armature_objects(keep_armature: bpy.types.Object) -> None:
    for obj in list(bpy.data.objects):
        if obj != keep_armature:
            bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat)
    for img in list(bpy.data.images):
        bpy.data.images.remove(img)
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)


def build_whitebox_mannequin(arm_obj: bpy.types.Object) -> bpy.types.Object:
    """Create a lightweight, untextured geometric mannequin skinned rigidly to the 52 bones."""
    mesh = bpy.data.meshes.new("WhiteboxMannequinMesh")
    obj = bpy.data.objects.new("WhiteboxMannequin", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = arm_obj

    mat = bpy.data.materials.new("WhiteboxMatte")
    if mat.node_tree:
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (0.78, 0.78, 0.76, 1.0)
            bsdf.inputs["Roughness"].default_value = 0.85
    mesh.materials.append(mat)

    for bone in arm_obj.data.bones:
        obj.vertex_groups.new(name=bone.name)

    bm = bmesh.new()
    deform_layer = bm.verts.layers.deform.verify()

    def add_bone_box(bone_name: str, rx: float, ry: float, pad_start: float = 0.0, pad_end: float = 0.0, extra_len: float = 0.0) -> None:
        bone = arm_obj.data.bones.get(bone_name)
        if not bone:
            return
        vg_idx = obj.vertex_groups[bone_name].index
        head = bone.head_local.copy()
        tail = bone.tail_local.copy()
        vec = tail - head
        length = vec.length + extra_len
        if length < 0.01:
            return
        direction = vec.normalized()
        start = head + direction * pad_start
        end = head + direction * (length - pad_end)
        mid = (start + end) * 0.5
        seg_len = max((end - start).length, 0.015)

        rot = bone.matrix_local.to_3x3().normalized()
        scale_mat = Matrix.Diagonal((rx * 2.0, seg_len, ry * 2.0, 1.0))
        xform = Matrix.Translation(mid) @ rot.to_4x4() @ scale_mat

        res = bmesh.ops.create_cube(bm, size=1.0, matrix=xform)
        for v in res["verts"]:
            v[deform_layer][vg_idx] = 1.0

    # Torso & head
    add_bone_box("mixamorig:Hips", 0.14, 0.095, pad_start=-0.03, pad_end=0.0)
    add_bone_box("mixamorig:Spine", 0.13, 0.09)
    add_bone_box("mixamorig:Spine1", 0.145, 0.10)
    add_bone_box("mixamorig:Spine2", 0.16, 0.105)
    add_bone_box("mixamorig:Neck", 0.052, 0.052)
    add_bone_box("mixamorig:Head", 0.085, 0.095, pad_start=-0.01, extra_len=0.14)

    # Shoulders, arms, hands
    for side in ("Left", "Right"):
        add_bone_box(f"mixamorig:{side}Shoulder", 0.045, 0.045)
        add_bone_box(f"mixamorig:{side}Arm", 0.046, 0.046)
        add_bone_box(f"mixamorig:{side}ForeArm", 0.038, 0.038)
        add_bone_box(f"mixamorig:{side}Hand", 0.035, 0.022, extra_len=0.05)

    # Legs & feet
    for side in ("Left", "Right"):
        add_bone_box(f"mixamorig:{side}UpLeg", 0.068, 0.068)
        add_bone_box(f"mixamorig:{side}Leg", 0.052, 0.052)
        add_bone_box(f"mixamorig:{side}Foot", 0.045, 0.035)
        add_bone_box(f"mixamorig:{side}ToeBase", 0.042, 0.022, pad_end=0.05)

    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

    mod = obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm_obj
    return obj


def get_topological_bones(arm_obj: bpy.types.Object) -> List[str]:
    """Return bone names in parent-before-child order."""
    ordered: List[str] = []
    visited = set()

    def visit(bone: bpy.types.Bone) -> None:
        if bone.name in visited:
            return
        if bone.parent is not None:
            visit(bone.parent)
        visited.add(bone.name)
        ordered.append(bone.name)

    for b in arm_obj.data.bones:
        visit(b)
    return ordered


def compute_tpose_rest_matrices(
    src_arm: bpy.types.Object,
    dst_arm: bpy.types.Object,
) -> Dict[str, Matrix]:
    """
    Compute world-space (armature-space) 3x3 T-pose rotation matrices for each target bone.
    UAL is already in T-pose; detective.glb is in a relaxed arms-down A-pose, so we rotate
    the left/right arm-hand-finger subtrees into horizontal T-pose matching UAL's arm axes.
    """
    y_ual_l = src_arm.data.bones["upperarm_l"].matrix_local.to_3x3().col[1].normalized()
    y_dst_l = dst_arm.data.bones["mixamorig:LeftArm"].matrix_local.to_3x3().col[1].normalized()
    q_l_to_tpose = y_dst_l.rotation_difference(y_ual_l).to_matrix()

    y_ual_r = src_arm.data.bones["upperarm_r"].matrix_local.to_3x3().col[1].normalized()
    y_dst_r = dst_arm.data.bones["mixamorig:RightArm"].matrix_local.to_3x3().col[1].normalized()
    q_r_to_tpose = y_dst_r.rotation_difference(y_ual_r).to_matrix()

    tpose_mats: Dict[str, Matrix] = {}
    for b in dst_arm.data.bones:
        r_rest = b.matrix_local.to_3x3().normalized()
        if b.name in LEFT_ARM_SUBTREE:
            tpose_mats[b.name] = q_l_to_tpose @ r_rest
        elif b.name in RIGHT_ARM_SUBTREE:
            tpose_mats[b.name] = q_r_to_tpose @ r_rest
        else:
            tpose_mats[b.name] = r_rest.copy()
    return tpose_mats


def retarget_action(
    src_arm: bpy.types.Object,
    dst_arm: bpy.types.Object,
    src_action: bpy.types.Action,
    export_name: str,
    dst_topo: List[str],
    dst_tpose: Dict[str, Matrix],
) -> Tuple[bpy.types.Action, int, int]:
    """Retarget a single UAL action onto the 52-bone Mixamo armature."""
    mixamo_to_ual = {v: k for k, v in UAL_TO_MIXAMO.items()}

    src_rest_rot: Dict[str, Matrix] = {
        b.name: b.matrix_local.to_3x3().normalized() for b in src_arm.data.bones
    }
    dst_rest_rot: Dict[str, Matrix] = {
        b.name: b.matrix_local.to_3x3().normalized() for b in dst_arm.data.bones
    }

    src_hips_rest_head = src_arm.data.bones["pelvis"].head_local.copy()
    dst_hips_rest_head = dst_arm.data.bones["mixamorig:Hips"].head_local.copy()
    hips_scale = dst_hips_rest_head.z / max(src_hips_rest_head.z, 1e-4)

    if not src_arm.animation_data:
        src_arm.animation_data_create()
    src_arm.animation_data.action = src_action

    f_start = int(round(src_action.frame_range[0]))
    f_end = max(f_start + 1, int(round(src_action.frame_range[1])))

    dst_action = bpy.data.actions.new(name=export_name)
    dst_action.use_fake_user = True
    if not dst_arm.animation_data:
        dst_arm.animation_data_create()
    dst_arm.animation_data.action = dst_action

    for pb in dst_arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)

    prev_quats: Dict[str, Quaternion] = {}

    for frame in range(f_start, f_end + 1):
        bpy.context.scene.frame_set(frame)
        bpy.context.view_layer.update()

        dst_world_rot: Dict[str, Matrix] = {}

        for dst_bname in dst_topo:
            src_bname = mixamo_to_ual[dst_bname]
            src_pb = src_arm.pose.bones[src_bname]
            dst_pb = dst_arm.pose.bones[dst_bname]

            m_src_world = src_pb.matrix.to_3x3().normalized()
            delta_world = m_src_world @ src_rest_rot[src_bname].inverted()
            m_dst_world = delta_world @ dst_tpose[dst_bname]
            dst_world_rot[dst_bname] = m_dst_world

            parent_bone = dst_pb.bone.parent
            if parent_bone is None:
                r_pose = dst_rest_rot[dst_bname].inverted() @ m_dst_world
            else:
                p_name = parent_bone.name
                r_pose = (
                    dst_rest_rot[dst_bname].inverted()
                    @ dst_rest_rot[p_name]
                    @ dst_world_rot[p_name].inverted()
                    @ m_dst_world
                )

            q = r_pose.to_quaternion().normalized()
            if dst_bname in prev_quats and q.dot(prev_quats[dst_bname]) < 0.0:
                q = -q
            prev_quats[dst_bname] = q.copy()

            dst_pb.rotation_quaternion = q
            dst_pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)

            if dst_bname == "mixamorig:Hips":
                src_hips_world = src_pb.matrix.to_translation()
                delta_pos_world = (src_hips_world - src_hips_rest_head) * hips_scale
                loc_local = dst_rest_rot[dst_bname].inverted() @ delta_pos_world
                dst_pb.location = loc_local
                dst_pb.keyframe_insert(data_path="location", frame=frame)

    return dst_action, f_start, f_end


def build_turn_in_place_action(
    dst_arm: bpy.types.Object,
    idle_action: bpy.types.Action,
    dst_name: str,
    direction_sign: float,
    num_frames: int = 24,
) -> Tuple[bpy.types.Action, int, int]:
    """
    Synthesize a clean in-place 90-degree turn step (direction_sign = +1.0 for left, -1.0 for right)
    layered cleanly on top of the retargeted idle base pose.
    """
    if not dst_arm.animation_data:
        dst_arm.animation_data_create()
    dst_arm.animation_data.action = idle_action
    bpy.context.scene.frame_set(0)
    bpy.context.view_layer.update()

    base_rot: Dict[str, Quaternion] = {
        pb.name: pb.rotation_quaternion.copy() for pb in dst_arm.pose.bones
    }
    base_loc = dst_arm.pose.bones["mixamorig:Hips"].location.copy()
    rest_rot: Dict[str, Matrix] = {
        b.name: b.matrix_local.to_3x3().normalized() for b in dst_arm.data.bones
    }

    action = bpy.data.actions.new(name=dst_name)
    action.use_fake_user = True
    dst_arm.animation_data.action = action

    prev_quats: Dict[str, Quaternion] = {}

    def apply_world_delta(bname: str, world_euler: Euler) -> Quaternion:
        r_rest = rest_rot[bname]
        w_delta = world_euler.to_matrix()
        local_delta = (r_rest.inverted() @ w_delta @ r_rest).to_quaternion()
        return (local_delta @ base_rot[bname]).normalized()

    for frame in range(0, num_frames + 1):
        t = frame / float(num_frames)
        s = t * t * (3.0 - 2.0 * t)
        bell = math.sin(math.pi * t)
        step1 = math.sin(math.pi * min(max(t / 0.55, 0.0), 1.0)) if t <= 0.55 else 0.0
        step2 = math.sin(math.pi * min(max((t - 0.45) / 0.55, 0.0), 1.0)) if t >= 0.45 else 0.0

        hips_yaw = direction_sign * math.radians(90.0) * s
        spine_lead = direction_sign * math.radians(14.0) * math.sin(math.pi * t) * (1.0 - 0.5 * s)
        head_lead = direction_sign * math.radians(18.0) * math.sin(math.pi * t)

        lead_leg = "Left" if direction_sign > 0 else "Right"
        trail_leg = "Right" if direction_sign > 0 else "Left"

        for pb in dst_arm.pose.bones:
            bname = pb.name
            q = base_rot[bname].copy()

            if bname == "mixamorig:Hips":
                q = apply_world_delta(bname, Euler((0.0, 0.0, hips_yaw), "XYZ"))
                dip_world = Vector((0.0, 0.0, -0.025 * bell))
                pb.location = base_loc + (rest_rot[bname].inverted() @ dip_world)
                pb.keyframe_insert(data_path="location", frame=frame)
            elif bname == "mixamorig:Spine1":
                q = apply_world_delta(bname, Euler((0.0, 0.0, spine_lead), "XYZ"))
            elif bname == "mixamorig:Head":
                q = apply_world_delta(bname, Euler((0.0, 0.0, head_lead), "XYZ"))
            elif bname == f"mixamorig:{lead_leg}UpLeg":
                q = apply_world_delta(bname, Euler((math.radians(-22.0) * step1, 0.0, 0.0), "XYZ"))
            elif bname == f"mixamorig:{lead_leg}Leg":
                q = apply_world_delta(bname, Euler((math.radians(38.0) * step1, 0.0, 0.0), "XYZ"))
            elif bname == f"mixamorig:{trail_leg}UpLeg":
                q = apply_world_delta(bname, Euler((math.radians(-18.0) * step2, 0.0, 0.0), "XYZ"))
            elif bname == f"mixamorig:{trail_leg}Leg":
                q = apply_world_delta(bname, Euler((math.radians(32.0) * step2, 0.0, 0.0), "XYZ"))
            elif bname == "mixamorig:LeftArm":
                q = apply_world_delta(bname, Euler((math.radians(8.0) * direction_sign * bell, 0.0, 0.0), "XYZ"))
            elif bname == "mixamorig:RightArm":
                q = apply_world_delta(bname, Euler((math.radians(-8.0) * direction_sign * bell, 0.0, 0.0), "XYZ"))

            if bname in prev_quats and q.dot(prev_quats[bname]) < 0.0:
                q = -q
            prev_quats[bname] = q.copy()

            pb.rotation_quaternion = q
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)

    return action, 0, num_frames


def main() -> None:
    args = parse_args()
    out_path = os.path.abspath(args.out)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)

    clear_scene()
    bpy.context.scene.render.fps = args.fps
    bpy.context.scene.render.fps_base = 1.0

    bpy.ops.import_scene.gltf(filepath=os.path.abspath(args.ref_rig))
    dst_arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    if dst_arm is None:
        raise RuntimeError(f"No armature found in reference rig: {args.ref_rig}")

    bone_count = len(dst_arm.data.bones)
    if bone_count != 52:
        raise RuntimeError(f"Expected 52 bones in reference rig, got {bone_count}")

    dst_arm.name = "whitebox_rig"
    dst_arm.data.name = "whitebox_rig"
    remove_non_armature_objects(dst_arm)

    mannequin_obj = build_whitebox_mannequin(dst_arm)
    dst_topo = get_topological_bones(dst_arm)

    exported_actions: List[Tuple[bpy.types.Action, int, int]] = []
    retargeted_by_name: Dict[str, bpy.types.Action] = {}

    pack_paths = {"ual1": args.ual1, "ual2": args.ual2}
    for pack_key in ("ual1", "ual2"):
        clips_for_pack = [
            (src_act, dst_name, is_loop)
            for pk, src_act, dst_name, is_loop in CURATED_CLIPS
            if pk == pack_key
        ]
        if not clips_for_pack:
            continue
        pack_path = os.path.abspath(pack_paths[pack_key])
        if not os.path.exists(pack_path):
            raise FileNotFoundError(f"Missing source pack ({pack_key}): {pack_path}")

        before_objs = set(bpy.data.objects)
        before_acts = set(bpy.data.actions)
        bpy.ops.import_scene.gltf(filepath=pack_path)
        new_objs = [o for o in bpy.data.objects if o not in before_objs]
        new_acts = [a for a in bpy.data.actions if a not in before_acts]

        src_arm = next((o for o in new_objs if o.type == "ARMATURE"), None)
        if src_arm is None:
            raise RuntimeError(f"No armature found in {pack_path}")

        dst_tpose = compute_tpose_rest_matrices(src_arm, dst_arm)
        act_map = {a.name: a for a in new_acts}

        for src_act_name, dst_clip_name, is_loop in clips_for_pack:
            src_act = act_map.get(src_act_name)
            if src_act is None:
                raise KeyError(f"Action '{src_act_name}' not found in {pack_path}")
            # Append Godot's `-loop` hint so Godot imports exact `dst_clip_name` with LOOP_LINEAR
            export_name = f"{dst_clip_name}-loop" if is_loop else dst_clip_name
            act, f0, f1 = retarget_action(src_arm, dst_arm, src_act, export_name, dst_topo, dst_tpose)
            exported_actions.append((act, f0, f1))
            retargeted_by_name[dst_clip_name] = act
            dur = (f1 - f0) / float(args.fps)
            print(f"[RETARGET] {pack_key}:{src_act_name:24s} -> {dst_clip_name:14s} (loop={str(is_loop):5s}, {f0}..{f1}, {dur:.2f}s)")

        for o in new_objs:
            bpy.data.objects.remove(o, do_unlink=True)
        for a in new_acts:
            if a.name in bpy.data.actions:
                bpy.data.actions.remove(a)
        for m in list(bpy.data.meshes):
            if m != mannequin_obj.data and m.users == 0:
                bpy.data.meshes.remove(m)
        for arm_data in list(bpy.data.armatures):
            if arm_data != dst_arm.data and arm_data.users == 0:
                bpy.data.armatures.remove(arm_data)

    idle_act = retargeted_by_name["idle"]
    for turn_name, sign in (("turn_left", 1.0), ("turn_right", -1.0)):
        act, f0, f1 = build_turn_in_place_action(dst_arm, idle_act, turn_name, sign, num_frames=24)
        exported_actions.append((act, f0, f1))
        dur = (f1 - f0) / float(args.fps)
        print(f"[DERIVED ] idle_base -> {turn_name:14s} (loop=False, {f0}..{f1}, {dur:.2f}s)")

    dst_arm.animation_data.action = None
    for track in list(dst_arm.animation_data.nla_tracks):
        dst_arm.animation_data.nla_tracks.remove(track)

    for act, f0, f1 in exported_actions:
        track = dst_arm.animation_data.nla_tracks.new()
        track.name = act.name
        strip = track.strips.new(act.name, f0, act)
        strip.action_frame_start = f0
        strip.action_frame_end = f1
        track.mute = True

    for pb in dst_arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()

    bpy.ops.object.select_all(action="DESELECT")
    dst_arm.select_set(True)
    mannequin_obj.select_set(True)
    bpy.context.view_layer.objects.active = dst_arm

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_nla_strips_merged_animation_name="",
        export_bake_animation=True,
        export_optimize_animation_size=True,
        export_def_bones=False,
        export_skins=True,
        export_materials="EXPORT",
        export_image_format="NONE",
    )

    size_kb = os.path.getsize(out_path) / 1024.0
    print(f"\n[DONE] Exported {len(exported_actions)} animations on {len(dst_arm.data.bones)} bones -> {out_path} ({size_kb:.1f} KB)")


if __name__ == "__main__":
    main()
