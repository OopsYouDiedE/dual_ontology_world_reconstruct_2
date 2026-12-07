"""Rig extras on top of MPFB's built-in `mixamo` rig (52 bones): eye bones, a jaw bone and coat-hem
spring chains, plus the CharacterRig sidecar (`<hero>.extra_bones.json`).

* `mixamorig:LeftEye` / `mixamorig:RightEye` (parent Head) sit on MPFB's `joint-l/r-eye` helpers and
  point at `joint-l/r-eye-target`; the iris and highlight follow them, the white stays on the head.
* `jaw` (parent Head) runs from `joint-mouth` (hinge) to `joint-jaw` (chin); it carries no weights
  yet (expressions are shape keys), it is there for later lip-sync / jaw clips.
* `hem_<front|side|back>_<l|r>_01..04` (parent Hips): six chains of four bones from the hip line to
  the coat hem; CharacterRig turns every `hem_` chain into a SpringBoneSimulator3D chain. The coat
  below the hip line is re-weighted onto them (azimuth and height interpolation, blended in over
  `blend` metres), so the hem swings while the upper coat follows the torso.
"""
from __future__ import annotations

import math

import numpy as np

EYE_BONES = {"L": "mixamorig:LeftEye", "R": "mixamorig:RightEye"}
JAW_BONE = "jaw"
HEAD = "mixamorig:Head"
HIPS = "mixamorig:Hips"
# Chain azimuths in degrees from the front (character's left positive); mirrored for `_r`.
HEM_CHAINS = {"front": 32.0, "side": 90.0, "back": 150.0}
HEM_SEGMENTS = 4


def hem_names():
    return [f"hem_{k}_{s}" for k in HEM_CHAINS for s in ("l", "r")]


def _edit(rig):
    import bpy
    bpy.context.view_layer.objects.active = rig
    for o in bpy.context.selected_objects:
        o.select_set(False)
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    return rig.data.edit_bones


def _done():
    import bpy
    bpy.ops.object.mode_set(mode="OBJECT")


def _local(rig, p):
    from mathutils import Vector
    return rig.matrix_world.inverted() @ Vector(p)


def add_face_bones(rig, joints):
    """joints: world positions {"eye_l", "eye_l_target", "eye_r", "eye_r_target", "mouth", "chin"}."""
    eb = _edit(rig)
    head = eb[HEAD]
    for side, name in EYE_BONES.items():
        s = side.lower()
        b = eb.get(name) or eb.new(name)
        b.head = _local(rig, joints[f"eye_{s}"])
        b.tail = _local(rig, joints[f"eye_{s}_target"])
        b.roll = 0.0
        b.parent = head
        b.use_deform = True
    jaw = eb.get(JAW_BONE) or eb.new(JAW_BONE)
    jaw.head = _local(rig, joints["mouth"])
    jaw.tail = _local(rig, joints["chin"])
    jaw.parent = head
    jaw.use_deform = True
    _done()
    return [*EYE_BONES.values(), JAW_BONE]


def add_hem_chains(rig, coat, z_top, z_hem, centre_xy=(0.0, 0.0)):
    """Six 4-bone chains from z_top to z_hem on the coat surface. Returns {chain: [bone names]}."""
    mw = coat.matrix_world
    co = np.array([tuple(mw @ v.co) for v in coat.data.vertices])
    cx, cy = centre_xy
    az = np.degrees(np.arctan2(co[:, 0] - cx, -(co[:, 1] - cy)))  # 0 = front (-Y), +90 = left (+X)
    rad = np.hypot(co[:, 0] - cx, co[:, 1] - cy)
    zs = np.linspace(z_top, z_hem, HEM_SEGMENTS + 1)
    eb = _edit(rig)
    hips = eb[HIPS]
    chains = {}
    for key, a in HEM_CHAINS.items():
        for s, sign in (("l", 1.0), ("r", -1.0)):
            target = sign * a
            pts = []
            for z in zs:
                sel = (np.abs(co[:, 2] - z) < 0.03) & (np.abs((az - target + 180) % 360 - 180) < 12)
                r = float(np.percentile(rad[sel], 60)) if sel.sum() > 3 else float(np.percentile(rad, 50))
                r -= 0.012  # just inside the cloth
                t = math.radians(target)
                pts.append((cx + r * math.sin(t), cy - r * math.cos(t), float(z)))
            names, parent = [], hips
            for i in range(HEM_SEGMENTS):
                name = f"hem_{key}_{s}_{i + 1:02d}"
                b = eb.get(name) or eb.new(name)
                b.head, b.tail = _local(rig, pts[i]), _local(rig, pts[i + 1])
                b.roll = 0.0
                b.parent = parent
                b.use_connect = i > 0
                b.use_deform = True
                parent = b
                names.append(name)
            chains[f"hem_{key}_{s}"] = names
    _done()
    return chains


def weight_eyes(eye, rig, side, iris_slots=(1, 2)):
    """Iris + highlight faces of a rebuilt eye follow the eye bone; the white stays on the head."""
    bone = EYE_BONES[side]
    verts = {v for p in eye.data.polygons if p.material_index in iris_slots for v in p.vertices}
    if not verts:
        return 0
    head = eye.vertex_groups.get(HEAD) or eye.vertex_groups.new(name=HEAD)
    g = eye.vertex_groups.get(bone) or eye.vertex_groups.new(name=bone)
    for vg in list(eye.vertex_groups):
        if vg.name not in (HEAD, bone):
            vg.remove(list(verts))
    head.remove(list(verts))
    g.add(list(verts), 1.0, "REPLACE")
    return len(verts)


def weight_hem(coat, rig, chains, z_top, z_hem, blend=0.10, centre_xy=(0.0, 0.0)):
    """Blend the coat below `z_top` onto the hem chains: share = smoothstep(z_top, z_top - blend, z),
    split between the two nearest chains by azimuth and the two nearest bones by height."""
    mw = coat.matrix_world
    me = coat.data
    n = len(me.vertices)
    co = np.array([tuple(mw @ v.co) for v in me.vertices])
    cx, cy = centre_xy
    az = np.degrees(np.arctan2(co[:, 0] - cx, -(co[:, 1] - cy)))
    t = np.clip((z_top - co[:, 2]) / blend, 0.0, 1.0)
    share = t * t * (3 - 2 * t)
    order = sorted(((sign * a, f"hem_{k}_{s}") for k, a in HEM_CHAINS.items()
                    for s, sign in (("l", 1.0), ("r", -1.0))))
    angles = np.array([o[0] for o in order])
    # segment coordinate along the chain (0 .. HEM_SEGMENTS), bone i spans [i, i+1]
    u = np.clip((z_top - co[:, 2]) / max(z_top - z_hem, 1e-6) * HEM_SEGMENTS, 0.0, HEM_SEGMENTS - 1e-6)
    groups = {g.name: g for g in coat.vertex_groups}
    bones = {b.name for b in rig.data.bones}
    old = {}
    for v in me.vertices:
        if share[v.index] <= 1e-4:
            continue
        old[v.index] = [(coat.vertex_groups[g.group].name, g.weight) for g in v.groups
                        if coat.vertex_groups[g.group].name in bones]
    count = 0
    for idx, ws in old.items():
        s = share[idx]
        a = az[idx]
        # two neighbouring chains around the circle
        k = int(np.searchsorted(angles, a)) % len(angles)
        j = (k - 1) % len(angles)
        span = (angles[k] - angles[j]) % 360 or 360
        f = ((a - angles[j]) % 360) / span
        pair = ((order[j][1], 1.0 - f), (order[k][1], f))
        if {order[j][1], order[k][1]} == {"hem_front_l", "hem_front_r"}:
            pair = (("hem_front_l" if a >= 0 else "hem_front_r", 1.0),)  # the coat is open in front
        seg = int(u[idx])
        names = {}
        for chain, cw in pair:
            b = f"{chain}_{seg + 1:02d}"
            names[b] = names.get(b, 0.0) + cw * s
        for name, w in ws:
            names[name] = names.get(name, 0.0) + w * (1.0 - s)
        for name, w in ws:
            groups[name].remove([idx])
        for name, w in names.items():
            g = groups.get(name) or coat.vertex_groups.new(name=name)
            groups[name] = g
            g.add([idx], float(w), "REPLACE")
        count += 1
    return count


def sidecar(chains, colliders=None):
    """CharacterRig `extra_bones` data: explicit hem chains (Hips-centred) and leg / hip capsules."""
    out = {"version": 1, "center_bone": HIPS, "chains": [], "colliders": colliders or [
        {"bone": "mixamorig:LeftUpLeg", "tail": "mixamorig:LeftLeg", "radius": 0.085},
        {"bone": "mixamorig:RightUpLeg", "tail": "mixamorig:RightLeg", "radius": 0.085},
        {"bone": "mixamorig:LeftLeg", "tail": "mixamorig:LeftFoot", "radius": 0.06},
        {"bone": "mixamorig:RightLeg", "tail": "mixamorig:RightFoot", "radius": 0.06},
    ]}
    for chain, names in chains.items():
        back = "back" in chain
        out["chains"].append({"root": names[0], "end": names[-1], "extend_end": True, "end_length": 0.06,
                              "stiffness": 1.6 if back else 1.4, "drag": 0.5, "gravity": 0.6,
                              "radius": 0.03, "collide": True})
    return out
