"""Build the reference-sheet detective from MPFB2 (body, face, eyes, glasses, tailored wardrobe).

Run from the repository root (Blender 4.2+ with the MPFB 2.0.18 extension; asset pack from
`makehuman_system_assets_cc0.zip` unpacked under `.runtime/mpfb_system_assets/pack`):

    blender -b --factory-startup --python-exit-code 1 \
        --python tools/character_pipeline/build_detective_mpfb.py -- --stage full

Stages: `body` (naked MPFB body + measurements + review renders) or `full` (everything + GLB).
All geometry comes from MPFB2: the base mesh with macro/detail targets, the built-in `mixamo`
rig (52 bones, the production skeleton), and CC0 system-asset proxies fitted by MPFB. Garments
are re-cut from the built-in suit/shirt/boots by clipping their meshes along curves drawn in UV
space (see `uv_clip`). The spectacles are modelled here on the fitted head. The head stays bald:
hair is not modelled in this pipeline (user decision 2026-12-08).
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

ROOT = Path(__file__).resolve().parents[2]
PACK = ROOT / ".runtime/mpfb_system_assets/pack"
RUNTIME = ROOT / ".runtime/detective_mpfb"
ASSET_DIR = ROOT / "assets/characters/heroes"
HERO_ID = "detective_mpfb"

# ---------------------------------------------------------------------------------------------
# Reference sheet → MPFB2 parameters
# ---------------------------------------------------------------------------------------------
# Sheet 4 states ~175 cm, lean (60-66 kg), 43-45 cm shoulders, long legs. The user fixed the
# head:body ratio at 7.5 measured from the bare skull top to the chin (2026-12-08); the solver
# below enforces it together with leg length and shoulder breadth (docs/production/detective-redesign.md).
TARGET_HEIGHT_M = 1.75
TARGET_HEADS = 7.5
# Sheet 4 front view: crotch at 0.54 of the height (illustration stretch); a realistic lean male is
# 0.47-0.49. 0.51 keeps the long-legged read without cartoon legs.
TARGET_CROTCH_RATIO = 0.51
# Sheet 4 front view measures ~41 cm across the deltoids at 175 cm (the 43-45 cm in its text is the
# garment shoulder width over the back). Measured for arms hanging down: shoulder-joint spacing plus
# the deltoid cap thickness perpendicular to the A-pose upper arm.
# 45.5 cm sits between the illustration's 41 cm and a lean, toned realistic breadth; it needs the shoulder
# target past MPFB's 0..1 range (mpfb_patches.extend_target_range).
TARGET_BIDELTOID_M = 0.440
LEG_TARGETS = (("upperlegs-height", 0.55), ("lowerlegs-height", 0.45),
               ("measure-upperleg-height", 0.40), ("measure-lowerleg-height", 0.35))
SHOULDER_TARGETS = (("measure-shoulder-dist", 1.0),)
BOOT_SOLE_M = 0.024  # shoes03 sole below the bare MPFB sole (checked after fitting)

# Macro sliders are 0..1. age 0.5 = 25 y, 0.1875 = 11 y (MakeHuman convention): 0.44 ≈ 22 y.
MACRO = {
    "gender": 1.0, "age": 0.43, "muscle": 0.72, "weight": 0.20,
    "proportions": 0.85, "height": 0.56, "cupsize": 0.5, "firmness": 0.5,
    "race": {"asian": 0.40, "caucasian": 0.57, "african": 0.03},
}

# Detail targets (name → weight). Industry-standard "handsome lean male" head: oval face with a
# narrow V jaw, high cheekbones, straight high nose bridge, thin lips, long slender neck; body:
# V torso, narrow waist/hips, longer legs. Eye shape is pushed slightly toward anime (larger,
# more open almond) while keeping the realistic skull so the face keeps its depth.
DETAILS = {
    # head & jaw
    # User review 2026-12-08: sharper, more pointed chin; a less rounded, more angular face.
    "head-oval": 0.30, "head-invertedtriangular": 0.10, "head-fat-decr": 0.0,
    "chin-triangle": 0.15, "chin-width-decr": 0.20,
    "chin-prominent-incr": 0.0, "chin-height-incr": 0.0, "chin-bones-incr": 0.0,
    "head-angle-in": 0.10, "forehead-scale-vert-incr": 0.0,
    # cheeks
    "l-cheek-bones-incr": 0.0, "r-cheek-bones-incr": 0.0,
    "l-cheek-volume-decr": 0.0, "r-cheek-volume-decr": 0.0,
    "l-cheek-inner-decr": 0.0, "r-cheek-inner-decr": 0.0,
    # nose: clean straight base before anime_nose.rebuild_anime_nose removes cavities & sculpts downward tip
    "nose-greek-incr": 0.45, "nose-scale-horiz-decr": 0.50, "nose-point-width-decr": 0.60,
    "nose-nostrils-width-decr": 0.85, "nose-volume-decr": 0.40, "nose-scale-vert-decr": 0.10,
    "nose-scale-depth-decr": 0.10, "nose-flaring-decr": 0.85,
    # eyes (Track 8 C2): cool half-lidded weary intellectual gaze + low brow ridge
    "l-eye-scale-incr": 0.54, "r-eye-scale-incr": 0.54,
    "l-eye-height1-incr": 0.22, "r-eye-height1-incr": 0.22,
    "l-eye-height2-incr": 0.15, "r-eye-height2-incr": 0.15,
    "l-eye-height3-incr": 0.14, "r-eye-height3-incr": 0.14,
    "l-eye-eyefold-up": 0.22, "r-eye-eyefold-up": 0.22,
    "l-eye-epicanthus-out": 0.32, "r-eye-epicanthus-out": 0.32,
    "l-eye-corner1-up": 0.22, "r-eye-corner1-up": 0.22,
    "l-eye-bag-decr": 0.35, "r-eye-bag-decr": 0.35,
    "eyebrows-trans-down": 0.35, "eyebrows-angle-down": 0.20,
    # mouth: smaller, thinner lips
    "mouth-scale-horiz-decr": 0.25, "mouth-upperlip-volume-decr": 0.95,
    "mouth-lowerlip-volume-decr": 0.90, "mouth-upperlip-height-decr": 0.85,
    "mouth-lowerlip-height-decr": 0.85, "mouth-cupidsbow-incr": 0.0,
    # ears, neck
    "l-ear-scale-decr": 0.36, "r-ear-scale-decr": 0.36,
    "l-ear-flap-decr": 0.65, "r-ear-flap-decr": 0.65,
    "measure-neck-height-incr": 0.45, "neck-scale-horiz-decr": 0.65, "neck-scale-depth-decr": 0.45,
    # torso & limbs
    "torso-vshape-incr": 0.22, "measure-waist-circ-decr": 0.22,
    "hip-scale-horiz-decr": 0.24, "measure-upperarm-circ-decr": 0.16,
    # muscle definition (user review 2026-12-08: raise every muscle parameter): lean but toned
    "torso-muscle-pectoral-incr": 0.35, "torso-muscle-dorsi-incr": 0.45,
    "stomach-tone-incr": 0.95, "pelvis-tone-incr": 0.48,
    "l-upperarm-shoulder-muscle-incr": 0.28, "r-upperarm-shoulder-muscle-incr": 0.28,
    "l-upperarm-muscle-incr": 0.44, "r-upperarm-muscle-incr": 0.44,
    "l-lowerarm-muscle-incr": 0.38, "r-lowerarm-muscle-incr": 0.38,
    "l-upperleg-muscle-incr": 0.42, "r-upperleg-muscle-incr": 0.42,
    "l-lowerleg-muscle-incr": 0.42, "r-lowerleg-muscle-incr": 0.42,
    "measure-thigh-circ-decr": 0.22,
}
HEAD_SCALE_TARGETS = (("head-scale-vert", 1.0), ("head-scale-horiz", 1.0), ("head-scale-depth", 1.0))
# Anime face fit (mpfb_detective/anime_face.py, user spec 2026-12-08): flat cheeks, a high-gonion
# straight V jaw with one taut side-view jaw line, a small sharp nose, a minimal mouth, narrower male
# eyes with shallow sockets, wider upper temples and a lower crown, on top of the target mix above
# (the user picked this MPFB mix as the base). Its jawline band keeps toon edges and gets the ink.
ANIME_FACE = {"strength": 1.0}
# Facet sculpt (mpfb_detective/sculpt.py) on the nose only (bridge, side walls, tip and base planes):
# the jaw and cheeks are the anime face fit's (cheek / jaw facets carved the cheeks into a pyramid).
# The keys are part of the shape the proportion solver measures.
FACETS = {"strength": 0.55, "regions": ("nose",)}


def facet_spec():
    """FACETS with the named regions taken from sculpt.DEFAULT_SPEC."""
    return {"strength": FACETS["strength"], "regions": {k: F.DEFAULT_SPEC["regions"][k] for k in FACETS["regions"]}}


FACE_REPORT = {}  # anime face fit report of the last build_human (landmarks, jaw, cheek, local)


# ---------------------------------------------------------------------------------------------
# MPFB access
# ---------------------------------------------------------------------------------------------
def mpfb():
    """MPFB services from whichever extension repository MPFB is installed in."""
    return (L.service("humanservice", "HumanService"),
            P.apply_all(L.service("targetservice", "TargetService")),
            L.entity("objectproperties", "HumanObjectProperties"))


def shape_key_coords(obj) -> np.ndarray:
    """World-space vertex positions with the current shape-key mix (no modifiers)."""
    me = obj.data
    n = len(me.vertices)
    keys = me.shape_keys
    base = np.empty(n * 3, np.float64)
    if keys is None:
        me.vertices.foreach_get("co", base)
        out = base.reshape(-1, 3)
    else:
        ref = keys.reference_key
        ref.data.foreach_get("co", base)
        out = base.copy()
        tmp = np.empty(n * 3, np.float64)
        for kb in keys.key_blocks:
            if kb == ref or kb.mute or abs(kb.value) < 1e-6:
                continue
            kb.data.foreach_get("co", tmp)
            out += kb.value * (tmp - base)
        out = out.reshape(-1, 3)
    m = np.array(obj.matrix_world)
    return out @ m[:3, :3].T + m[:3, 3]


def group_mask(obj, name, threshold=0.5) -> np.ndarray:
    gi = obj.vertex_groups[name].index
    mask = np.zeros(len(obj.data.vertices), bool)
    for v in obj.data.vertices:
        for g in v.groups:
            if g.group == gi and g.weight >= threshold:
                mask[v.index] = True
                break
    return mask


# ---------------------------------------------------------------------------------------------
# Measurements (MPFB faces -Y, Z up)
# ---------------------------------------------------------------------------------------------
def joint_centers(human, names=("joint-l-shoulder", "joint-r-shoulder", "joint-l-elbow", "joint-r-elbow")) -> dict:
    """Vertex masks of MPFB joint helper cubes (their centre is the joint)."""
    return {n: group_mask(human, n, 0.5) for n in names if n in human.vertex_groups}


def measure(human, body_mask, joints=None) -> dict:
    full = shape_key_coords(human)
    co = full[body_mask]
    top, sole = co[:, 2].max(), co[:, 2].min()
    mid = co[np.abs(co[:, 0]) < 0.004]
    neck_band = mid[(mid[:, 2] > top - 0.31) & (mid[:, 2] < top - 0.27)]
    neck_front = neck_band[:, 1].min()
    jaw = mid[(mid[:, 2] > top - 0.32) & (mid[:, 2] < top - 0.12) & (mid[:, 1] < neck_front - 0.025)]
    chin = jaw[:, 2].min()
    crotch_band = co[(np.abs(co[:, 0]) < 0.01) & (co[:, 2] < top * 0.6) & (co[:, 2] > top * 0.35)]
    crotch = crotch_band[:, 2].min()
    shoulders = co[(co[:, 2] > top - 0.36) & (co[:, 2] < top - 0.26)]
    out = {
        "height": float(top - sole), "top": float(top), "sole": float(sole), "chin": float(chin),
        "head": float(top - chin), "heads": float((top - sole) / (top - chin)),
        "crotch_ratio": float((crotch - sole) / (top - sole)),
        "shoulder_band_width": float(shoulders[:, 0].max() - shoulders[:, 0].min()),
    }
    if joints:
        # Deltoid breadth with the arms hanging: joint x plus the cap thickness measured from the
        # shoulder joint perpendicular to the upper arm (in the frontal plane, pointing up/out).
        half = []
        for side in ("l", "r"):
            j = full[joints[f"joint-{side}-shoulder"]].mean(axis=0)
            e = full[joints[f"joint-{side}-elbow"]].mean(axis=0)
            a = np.array([e[0] - j[0], 0.0, e[2] - j[2]])
            a /= np.linalg.norm(a)
            n = np.array([-a[2], 0.0, a[0]]) if j[0] > 0 else np.array([a[2], 0.0, -a[0]])
            if n[2] < 0:
                n = -n
            d = co - j
            along = d @ a
            near = (along > -0.02) & (along < 0.06) & (np.abs(d[:, 1]) < 0.07)
            half.append(abs(j[0]) + float((d[near] @ n).max()))
        out["bideltoid"] = float(sum(half))
        out["shoulder_joints"] = float(sum(abs(full[joints[f"joint-{s}-shoulder"]].mean(axis=0)[0]) for s in "lr"))
    return out


def set_signed(human, TargetService, stems, s):
    """One signed control driving `<stem>-incr` / `<stem>-decr` target pairs (each with a gain)."""
    for stem, gain in stems:
        up, down = f"{stem}-incr", f"{stem}-decr"
        for name, w in ((up, max(gain * s, 0.0)), (down, max(-gain * s, 0.0))):
            if TargetService.has_target(human, name):
                TargetService.set_target_value(human, name, w)
            elif w > 0:
                TargetService.load_target(human, TargetService.target_full_path(name), weight=w, name=name)


def set_height_macro(human, TargetService, HumanObjectProperties, value):
    HumanObjectProperties.set_value("height", value, entity_reference=human)
    TargetService.reapply_macro_details(human, remove_zero_weight_targets=True)


def solve(f, x0, x1, target, tol, lo, hi, iters=8):
    """Secant solve f(x) = target."""
    y0, y1 = f(x0), f(x1)
    for _ in range(iters):
        if abs(y1 - target) < tol or abs(y1 - y0) < 1e-9:
            break
        x0, x1 = x1, min(hi, max(lo, x1 + (target - y1) * (x1 - x0) / (y1 - y0)))
        y0, y1 = y1, f(x1)
    return x1, y1


def build_human():
    HumanService, TargetService, HumanObjectProperties = mpfb()
    human = HumanService.create_human(mask_helpers=True, detailed_helpers=True, extra_vertex_groups=True,
                                      feet_on_ground=True, scale=0.1, macro_detail_dict=json.loads(json.dumps(MACRO)))
    for name, weight in DETAILS.items():
        path = TargetService.target_full_path(name)
        if not path:
            raise RuntimeError(f"MPFB target not found: {name}")
        TargetService.load_target(human, path, weight=weight, name=name)
    _, report = AF.add_anime_face_key(human, ANIME_FACE)
    FACE_REPORT.clear()
    FACE_REPORT.update(report)
    print("ANIME_FACE", json.dumps(report))
    F.add_facet_key(human, facet_spec())
    body_mask = group_mask(human, "body")
    joints = joint_centers(human)
    if len(joints) != 4:
        raise RuntimeError(f"MPFB shoulder joint helpers missing: {sorted(joints)}")

    # Signed controls solved in turn (Gauss-Seidel over secant solves): head scale -> heads, leg
    # height -> crotch ratio, shoulder distance -> deltoid breadth, macro height -> body height.
    state = {"height": MACRO["height"], "head": 0.0, "legs": 0.45, "shoulders": -0.4}
    controls = (
        ("head", lambda s: set_signed(human, TargetService, HEAD_SCALE_TARGETS, s), "heads", TARGET_HEADS, 0.005),
        ("legs", lambda s: set_signed(human, TargetService, LEG_TARGETS, s), "crotch_ratio", TARGET_CROTCH_RATIO, 0.001),
        ("shoulders", lambda s: set_signed(human, TargetService, SHOULDER_TARGETS, s), "bideltoid",
         TARGET_BIDELTOID_M, 0.001),
    )
    for name, setter, _, _, _ in controls:
        setter(state[name])
    limits = {"head": 1.0, "legs": 1.6, "shoulders": 1.6}  # past 1.0 via mpfb_patches.extend_target_range
    for _ in range(6):
        for name, setter, key, target, tol in controls:
            def f(s, setter=setter, key=key):
                setter(s)
                return measure(human, body_mask, joints)[key]
            state[name], _ = solve(f, state[name], state[name] + 0.05, target, tol, -limits[name], limits[name])

        def body_height(h):
            set_height_macro(human, TargetService, HumanObjectProperties, h)
            return measure(human, body_mask)["height"]
        state["height"], _ = solve(body_height, state["height"], state["height"] + 0.02, TARGET_HEIGHT_M, 0.0015, 0.0, 1.0)
        m = measure(human, body_mask, joints)
        print("SOLVE", json.dumps({**{k: round(v, 4) for k, v in m.items()},
                                   "controls": {k: round(v, 4) for k, v in state.items()}}))
        if (abs(m["heads"] - TARGET_HEADS) < 0.01 and abs(m["height"] - TARGET_HEIGHT_M) < 0.002
                and abs(m["crotch_ratio"] - TARGET_CROTCH_RATIO) < 0.002
                and abs(m["bideltoid"] - TARGET_BIDELTOID_M) < 0.003):
            break
    m = measure(human, body_mask, joints)
    for key, value in ((F.KEY_NAME, FACETS["strength"]), (AF.KEY_NAME, ANIME_FACE["strength"])):
        kb = human.data.shape_keys.key_blocks.get(key)
        if kb is None or abs(kb.value - value) > 1e-6:
            raise RuntimeError(f"the shape key {key} did not survive the MPFB macro solve")
    # Re-ground: bare soles sit on the boot insole so the boot soles touch z = 0.
    human.location.z += BOOT_SOLE_M - m["sole"]
    bpy.context.view_layer.update()
    m = measure(human, body_mask, joints)
    m.update({"macro_height": state["height"], "head_scale": state["head"], "leg_scale": state["legs"],
              "shoulder_scale": state["shoulders"]})
    return human, body_mask, m


# ---------------------------------------------------------------------------------------------
# Review rendering
# ---------------------------------------------------------------------------------------------
def material(name, color, roughness=0.7, metallic=0.0, image=None):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if image is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = image
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    mat.diffuse_color = (*color, 1.0)
    return mat


def review_renders(prefix, views=("front", "side", "back", "face", "face34"), target_z=None):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in {e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items} else "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 900, 1500
    scene.render.film_transparent = False
    if scene.world is None:
        scene.world = bpy.data.worlds.new("ReviewWorld")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.32, 0.32, 0.34, 1)
    bg.inputs["Strength"].default_value = 0.35
    scene.view_settings.view_transform = "AgX"
    for name, loc, power in (("ReviewKey", (-2.2, -3.2, 3.6), 260), ("ReviewFill", (2.6, -2.4, 2.2), 90),
                             ("ReviewRim", (0.4, 3.2, 3.0), 220)):
        if name in bpy.data.objects:
            continue
        data = bpy.data.lights.new(name, "AREA")
        data.energy, data.size = power, 3.0
        obj = bpy.data.objects.new(name, data)
        scene.collection.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = (Vector((0, 0, 1.0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam_data = bpy.data.cameras.get("ReviewCam") or bpy.data.cameras.new("ReviewCam")
    cam = bpy.data.objects.get("ReviewCam") or bpy.data.objects.new("ReviewCam", cam_data)
    if cam.name not in scene.collection.objects:
        scene.collection.objects.link(cam)
    scene.camera = cam
    head_z = target_z or 1.6
    shots = {
        "front": ((0, -6, 0.9), (0, 0, 0.9), 2.0, (900, 1500)),
        "side": ((6, 0, 0.9), (0, 0, 0.9), 2.0, (900, 1500)),
        "back": ((0, 6, 0.9), (0, 0, 0.9), 2.0, (900, 1500)),
        "face": ((0, -3, head_z), (0, 0, head_z), 0.36, (900, 900)),
        "face34": ((1.9, -2.4, head_z + 0.03), (0, 0, head_z), 0.40, (900, 900)),
        "faceside": ((3, 0, head_z), (0, 0, head_z), 0.36, (900, 900)),
    }
    for view in views:
        loc, tgt, ortho, res = shots[view]
        cam.location = loc
        cam.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        cam_data.type, cam_data.ortho_scale = "ORTHO", ortho
        scene.render.resolution_x, scene.render.resolution_y = res
        scene.render.filepath = str(RUNTIME / f"{prefix}_{view}.png")
        bpy.ops.render.render(write_still=True)

def face_y(obj, chin_z):
    """Depth centre of the head (world y), for centring the side camera on the face."""
    co = shape_key_coords(obj) if obj.data.shape_keys else np.array([tuple(obj.matrix_world @ v.co) for v in obj.data.vertices])
    head = co[co[:, 2] > chin_z]
    return float(0.5 * (head[:, 1].min() + head[:, 1].max())) - 0.012


def _toon_material():
    mat = bpy.data.materials.get("ReviewToon")
    if mat is not None:
        return mat
    mat = bpy.data.materials.new("ReviewToon")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    diff = nt.nodes.new("ShaderNodeBsdfDiffuse")
    diff.inputs["Color"].default_value = (1, 1, 1, 1)
    to_rgb = nt.nodes.new("ShaderNodeShaderToRGB")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (*srgb_to_linear((176, 150, 146)), 1)
    ramp.color_ramp.elements[1].position = 0.32
    ramp.color_ramp.elements[1].color = (*srgb_to_linear((246, 228, 218)), 1)
    emit = nt.nodes.new("ShaderNodeEmission")
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(diff.outputs["BSDF"], to_rgb.inputs["Shader"])
    nt.links.new(to_rgb.outputs["Color"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def face_review(prefix, objects, chin_z, top_z, face_y, modes=("grey", "wire", "toon"), views=("front", "q34", "side")):
    """Acceptance renders of the head: front / three-quarter / full side (the side camera is centred
    on the face so forehead, nose tip, lips and chin are all in frame), each as plain grey, grey with
    the wireframe overlaid, and hard two-step cel lighting. Returns the written paths."""
    review_renders(f"{prefix}_warmup", views=(), target_z=top_z)  # world, lights, camera
    scene = bpy.context.scene
    cam = bpy.data.objects["ReviewCam"]
    zc = 0.5 * (chin_z + top_z) - 0.004
    span = (top_z - chin_z) * 1.42
    shots = {"front": ((0, face_y - 3.0, zc), (0, face_y, zc)),
             "q34": ((1.9, face_y - 2.4, zc + 0.03), (0, face_y, zc)),
             "side": ((3.0, face_y, zc), (0, face_y, zc)),
             "back": ((0, face_y + 3.0, zc + 0.02), (0, face_y, zc)),
             "q34b": ((-1.9, face_y + 2.4, zc + 0.05), (0, face_y, zc))}
    shots = {k: v for k, v in shots.items() if k in views}
    grey = material("ReviewGrey", srgb_to_linear((206, 200, 196)), 0.6)
    wire_mat = material("ReviewWire", (0.02, 0.02, 0.025), 0.9)
    saved = {o.name: [s.material for s in o.material_slots] for o in objects}
    area = [o for o in bpy.data.objects if o.name in ("ReviewKey", "ReviewFill", "ReviewRim")]
    sun = bpy.data.objects.get("ReviewSun")
    if sun is None:
        sun = bpy.data.objects.new("ReviewSun", bpy.data.lights.new("ReviewSun", "SUN"))
        scene.collection.objects.link(sun)
        sun.data.energy = 3.0
        sun.data.angle = 0.0
        sun.rotation_euler = Vector((1.0, 1.3, -1.25)).to_track_quat("-Z", "Y").to_euler()
    paths = []
    for mode in modes:
        mat = _toon_material() if mode == "toon" else grey
        for o in objects:
            if mode == "look":
                continue
            o.data.materials.clear()
            o.data.materials.append(mat)
            if mode == "wire":
                o.data.materials.append(wire_mat)
                mod = o.modifiers.new("ReviewWire", "WIREFRAME")
                mod.thickness, mod.use_replace, mod.use_even_offset, mod.material_offset = 0.00028, False, False, 1
        for a in area:
            a.hide_render = mode == "toon"
        sun.hide_render = mode != "toon"
        for view, (loc, tgt) in shots.items():
            cam.location = loc
            cam.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
            cam.data.type, cam.data.ortho_scale = "ORTHO", span
            scene.render.resolution_x = scene.render.resolution_y = 900
            path = RUNTIME / f"{prefix}_{mode}_{view}.png"
            scene.render.filepath = str(path)
            bpy.ops.render.render(write_still=True)
            paths.append(path)
        for o in objects:
            mod = o.modifiers.get("ReviewWire")
            if mod is not None:
                o.modifiers.remove(mod)
    for a in area:
        a.hide_render = False
    sun.hide_render = True
    for o in objects:
        o.data.materials.clear()
        for m in saved[o.name]:
            o.data.materials.append(m)
    return paths


def review_sheet(prefix, out_name, modes=("grey", "wire", "toon"), views=("front", "q34", "side"), cell=600):
    """Tile the face_review renders (rows = modes, columns = views) into one PNG via Pillow-free
    Blender image pixels (Blender's Python has no PIL)."""
    imgs = []
    for mode in modes:
        for view in views:
            imgs.append(bpy.data.images.load(str(RUNTIME / f"{prefix}_{mode}_{view}.png"), check_existing=False))
    w0, h0 = imgs[0].size
    cols, rows = len(views), len(modes)
    sheet = np.zeros((rows * h0, cols * w0, 4), np.float32)
    for k, im in enumerate(imgs):
        px = np.empty(w0 * h0 * 4, np.float32)
        im.pixels.foreach_get(px)
        r, c = divmod(k, cols)
        sheet[(rows - 1 - r) * h0:(rows - r) * h0, c * w0:(c + 1) * w0] = px.reshape(h0, w0, 4)
        bpy.data.images.remove(im)
    out = bpy.data.images.new(out_name, cols * w0, rows * h0, alpha=True)
    out.pixels.foreach_set(sheet.ravel())
    out.filepath_raw = str(RUNTIME / f"{out_name}.png")
    out.file_format = "PNG"
    out.save()
    return RUNTIME / f"{out_name}.png"


# ---------------------------------------------------------------------------------------------
# Full build: MPFB rig + fitted system assets → tailored wardrobe, head parts, textures, GLB
# ---------------------------------------------------------------------------------------------
sys.path.insert(0, str(Path(__file__).resolve().parent))
from mpfb_detective import anime_eyes as E  # noqa: E402
from mpfb_detective import anime_face as AF  # noqa: E402
from mpfb_detective import anime_mouth as AM  # noqa: E402
from mpfb_detective import anime_nose as AN  # noqa: E402
from mpfb_detective import headgear as H  # noqa: E402
from mpfb_detective import expressions as X  # noqa: E402
from mpfb_detective import ink as I  # noqa: E402
from mpfb_detective import meshops as M  # noqa: E402
from mpfb_detective import mpfb_link as L  # noqa: E402
from mpfb_detective import mpfb_patches as P  # noqa: E402
from mpfb_detective import rigging as R  # noqa: E402
from mpfb_detective import sculpt as F  # noqa: E402
from mpfb_detective import tailoring as T  # noqa: E402
from mpfb_detective import wardrobe as W  # noqa: E402

HEM_TOP_ABOVE_CROTCH = 0.03  # m: hem chains start just below the hip line
HEM_BLEND = 0.10             # m: coat blends from torso / leg weights onto the hem chains
RIG_PRESET = "mixamo"  # MPFB built-in rig: 52 Mixamo-named bones (same names as the production heroes)
ASSETS = {
    "suit": ("clothes/male_elegantsuit01/male_elegantsuit01.mhclo", "Clothes"),
    "casual": ("clothes/male_casualsuit03/male_casualsuit03.mhclo", "Clothes"),
    "shoes": ("clothes/shoes03/shoes03.mhclo", "Clothes"),
    "brows": ("eyebrows/eyebrow010/eyebrow010.mhclo", "Eyebrows"),
}
SKIN_SOURCE = "skins/young_caucasian_male/young_lightskinned_male_diffuse.png"

SPEC = {
    # coat (from the suit jacket)
    "lapel_tip_x": 0.012, "open_z": 0.90, "open_x": 0.115, "open_drift": 0.06, "sleeve_short": 0.018,
    "hem_band": 0.06, "hem_z": 0.38, "hem_rings": 12, "flare_deg": 7.0, "center_y": 0.0, "leg_follow": 0.6,
    "coat_thickness": 0.0035, "shoulder_fit_x": 0.10, "shoulder_fit_z": 1.26, "shoulder_gap": 0.018,
    "shoulder_smooth_radius": 0.11,
    # tailoring details modelled as geometry (tailoring.py)
    "lapel_break_z": 1.15, "lapel_gorge_z": 1.47, "lapel_break_x": 0.012, "lapel_gorge_x": 0.072,
    "lapel_width": 0.085, "lapel_gorge_width": 0.03, "lapel_roll_lift": 0.004, "lapel_lift": 0.003,
    "detail_thickness": 0.003,
    "collar_stand": 0.036, "collar_stand_front": 0.026, "collar_fall": 0.046, "collar_fall_front": 0.05,
    "collar_spread": 0.014,
    "cuff_height": 0.075, "cuff_lift": 0.003, "cuff_flare": 0.002,
    "flap_top_z": 0.925, "flap_height": 0.055, "flap_half_angle": 15.0, "flap_angle": 58.0, "flap_lift": 0.003,
    "coat_buttons": [(-0.03, 1.115), (-0.10, 0.995)], "coat_button_radius": 0.011,
    # waistcoat / shirt (from casualsuit03's shirt)
    "vest_v_z": 1.21, "vest_v_slope": 2.9, "vest_point_z": 0.875, "vest_point_x": 0.03, "vest_hem_rise": 0.06,
    "vest_back_z": 0.93, "armhole_in": 0.02, "armhole_drop": 0.07, "armhole_rx": 0.065, "armhole_rz": 0.11,
    "vest_offset": 0.007, "shirt_tuck": 0.025,
    "button_top_z": 1.17, "button_bottom_z": 0.93, "button_count": 5, "button_x": 0.0, "button_radius": 0.0065,
    # trousers / boots
    "trouser_cut_z": 0.17, "shaft_from_z": 0.07, "shaft_top_z": 0.25,
    "lace_radius": 0.0013, "lace_from_z": 0.095, "lace_step": 0.024, "lace_half_gap": 0.017,
}
GLASSES = {
    "wire": 0.00105,
    "rim_radius": 0.0260,   # Track 7 C1: classic Japanese Boston/Wellington narrowed half-width
    "aspect": 1.22,         # balanced 1.22:1 Boston/Wellington optical ratio
    "vertex_distance": 0.0125,
    "rim_out": 0.0006,
    "rim_up": -0.0020,      # centered cleanly over iris with brows resting above upper rim
    "clearance": 0.0032,
    "ear_lift": 0.0035,
    "temple_clearance": 0.0038,
}
INK = dict(I.DEFAULT_SPEC)  # zoned ink edge weights on the skin (mpfb_detective/ink.py)
NOSE = dict(AN.DEFAULT_SPEC)  # anime nose surgery + cavity removal (anime_nose.py)
MOUTH = dict(AM.DEFAULT_SPEC)  # anime mouth & perioral sculpting (anime_mouth.py)
EYES = {  # Track 8 C2: half-lidded cool weary gaze, sleek elongated outer corner
    **E.DEFAULT_SPEC,
    "iris_raise": 0.16,
    "iris_h_ratio": 0.72,
    "iris_w_ratio": 0.35,
    "lash_width": 0.0031,
    "wing_angle": 10.0,
    "wing_length": 0.0058,
    "crease_offset": 0.0030,
}
# Layered toon normals for the face. A lower ellipsoid share keeps the jaw and cheek planes
# (user review 2026-12-08: the face read too round with face_mix 0.85).
TOON = {**E.TOON_DEFAULT, "face_mix": 0.98, "face_detail": 0.04, "facet_keep": 0.22}
COLORS = {  # sRGB 0-255, sampled from the reference sheets
    "coat": (44, 46, 52), "coat_cuff": (36, 38, 43), "coat_button": (24, 24, 26),
    "vest_front": (92, 78, 66), "vest_back": (70, 60, 52), "vest_button": (40, 30, 24),
    "shirt": (228, 223, 210), "trousers": (26, 26, 30),
    "boot_leather": (78, 52, 38), "boot_lace": (30, 24, 20),
    "skin": (246, 226, 218), "brow": (22, 22, 26), "lash": (14, 14, 18), "glasses": (58, 56, 54),
    "hair": (36, 34, 38),
    "iris_top": (50, 46, 46), "iris_mid": (88, 80, 76), "iris_bot": (128, 118, 110),
    "sclera": (246, 244, 240), "sclera_shadow": (196, 198, 214), "highlight": (255, 255, 255),
    "crease": (140, 96, 90),
}
# Relaxed standing pose stored as the static `idle` clip (MPFB rest is an A-pose).
IDLE_ARM_DROP_DEG = 76.0     # upper arm below horizontal
IDLE_ELBOW_BEND_DEG = 12.0


def srgb_to_linear(rgb):
    out = []
    for c in rgb:
        c = c / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return tuple(out)


def clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.materials, bpy.data.cameras, bpy.data.lights):
        for block in list(coll):
            if block.users == 0:
                coll.remove(block)


def bake_shape_keys(obj, keep=()):
    """Bake the current mix into the mesh; keys named in `keep` (value 0) stay as relative keys on
    the baked basis (the expression shapes)."""
    me = obj.data
    if me.shape_keys is None:
        return
    n = len(me.vertices)
    ref = me.shape_keys.reference_key
    base = np.empty(n * 3, np.float64)
    ref.data.foreach_get("co", base)
    out, tmp = base.copy(), np.empty(n * 3, np.float64)
    kept = {}
    for kb in me.shape_keys.key_blocks:
        if kb == ref:
            continue
        kb.data.foreach_get("co", tmp)
        if kb.name in keep:
            kept[kb.name] = tmp - base
            continue
        if kb.mute or abs(kb.value) < 1e-6:
            continue
        out += kb.value * (tmp - base)
    obj.shape_key_clear()
    me.vertices.foreach_set("co", out)
    me.update()
    if kept:
        obj.shape_key_add(name="Basis", from_mix=False)
        for name in keep:
            if name in kept:
                kb = obj.shape_key_add(name=name, from_mix=False)
                kb.data.foreach_set("co", out + kept[name])
                kb.value = 0.0


def face_joints(human):
    """World positions of MPFB's eye / mouth / jaw joint helpers (before the helpers are deleted)."""
    co = shape_key_coords(human)

    def c(group):
        return co[group_mask(human, group, 0.5)].mean(axis=0)

    return {"eye_l": c("joint-l-eye"), "eye_l_target": c("joint-l-eye-target"), "eye_r": c("joint-r-eye"),
            "eye_r_target": c("joint-r-eye-target"), "mouth": c("joint-mouth"), "chin": c("joint-jaw")}


def drop_modifiers(obj, types=("MASK",)):
    for mod in list(obj.modifiers):
        if mod.type in types:
            obj.modifiers.remove(mod)


def delete_vertices(obj, mask):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[int(i)] for i in np.flatnonzero(mask)], context="VERTS")
    bm.to_mesh(obj.data)
    obj.data.update()
    bm.free()


def hidden_body_mask(body, garments, candidates, reach=0.05, erode=2):
    """Body vertices that sit under a garment (outward ray hits cloth) and were hidden by MPFB too."""
    bvh = M.world_bvh(garments)
    mw = body.matrix_world
    rot = mw.to_3x3()
    me = body.data
    covered = np.zeros(len(me.vertices), bool)
    for v in me.vertices:
        if not candidates[v.index]:
            continue
        p = mw @ v.co
        nrm = (rot @ v.normal).normalized()
        hit = bvh.ray_cast(p + nrm * 0.0005, nrm, reach)[0]
        covered[v.index] = hit is not None
    adj = M.vertex_adjacency(me)
    for _ in range(erode):  # keep a skin margin under every garment edge
        covered = covered & np.array([all(covered[j] for j in nb) for nb in adj])
    return covered


def fill_missing_weights(obj, rig):
    """Vertices without bone weights copy the weights of the nearest weighted vertex."""
    from mathutils.kdtree import KDTree
    names = {b.name for b in rig.data.bones}
    gname = {g.index: g.name for g in obj.vertex_groups}
    me = obj.data
    has = np.array([any(gname.get(g.group) in names and g.weight > 0 for g in v.groups) for v in me.vertices], bool)
    if has.all() or not has.any():
        return
    weighted = [me.vertices[int(i)] for i in np.flatnonzero(has)]
    kd = KDTree(len(weighted))
    for i, v in enumerate(weighted):
        kd.insert(v.co, i)
    kd.balance()
    for idx in np.flatnonzero(~has):
        v = me.vertices[int(idx)]
        _, i, _ = kd.find(v.co)
        for g in weighted[i].groups:
            if gname.get(g.group) in names:
                obj.vertex_groups[g.group].add([v.index], g.weight, "REPLACE")


def solidify(obj, thickness):
    mod = obj.modifiers.new("Thickness", "SOLIDIFY")
    mod.thickness, mod.offset, mod.use_rim = thickness, -1.0, True
    mod.use_even_offset = False  # even offset spikes at near-degenerate cut vertices
    with bpy.context.temp_override(object=obj, active_object=obj):
        bpy.ops.object.modifier_move_to_index(modifier=mod.name, index=0)
        bpy.ops.object.modifier_apply(modifier=mod.name)


def export_layout(obj, path):
    me = obj.data
    uv = me.uv_layers.active.data
    attr = me.attributes.get(W.PART)
    uvs, offsets, parts = [], [0], []
    for poly in me.polygons:
        uvs.extend(tuple(uv[li].uv) for li in poly.loop_indices)
        offsets.append(len(uvs))
        parts.append(attr.data[poly.index].value if attr is not None else 0)
    bm = bmesh.new()
    bm.from_mesh(me)
    uvl = bm.loops.layers.uv.active
    seams = []
    for e in bm.edges:
        if not (e.is_boundary or M.is_uv_seam(e, uvl)):
            continue
        for f in e.link_faces:
            a, b = M._loop_uv(f, e.verts[0], uvl), M._loop_uv(f, e.verts[1], uvl)
            seams.append((a.x, a.y, b.x, b.y))
    bm.free()
    np.savez(path, uv=np.array(uvs, np.float32), offsets=np.array(offsets, np.int64),
             parts=np.array(parts, np.int32), seams=np.array(seams, np.float32).reshape(-1, 4))


def run_painter(jobs):
    import shutil
    import subprocess
    job_file = RUNTIME / "paint_jobs.json"
    job_file.write_text(json.dumps(jobs, indent=1), encoding="utf-8")
    python = shutil.which("python") or shutil.which("py")
    painter = Path(__file__).resolve().parent / "mpfb_detective" / "paint.py"
    subprocess.run([python, "-I", str(painter), str(job_file)], check=True)


def set_materials(obj, mats):
    """Replace the material slots, keeping each face's slot index (clear() would zero them)."""
    keep = [p.material_index for p in obj.data.polygons]
    obj.data.materials.clear()
    for mat in mats:
        obj.data.materials.append(mat)
    for poly, i in zip(obj.data.polygons, keep):
        poly.material_index = min(i, len(mats) - 1)


def textured(name, png, roughness, double_sided):
    img = bpy.data.images.load(str(png), check_existing=False)
    img.name = Path(png).stem
    mat = material(name, (1.0, 1.0, 1.0), roughness=roughness, image=img)
    mat.use_backface_culling = not double_sided
    return mat


def flat(name, rgb, roughness, double_sided=False, metallic=0.0):
    mat = material(name, srgb_to_linear(rgb), roughness=roughness, metallic=metallic)
    mat.use_backface_culling = not double_sided
    return mat


def head_landmarks(body, m, joints, eye_frames=None):
    co = np.array([tuple(body.matrix_world @ v.co) for v in body.data.vertices])
    head = co[co[:, 2] > m["chin"]]
    lm = {"chin": m["chin"], "top": m["top"],
          "head_center": (0.0, float(0.5 * (head[:, 1].min() + head[:, 1].max())), m["chin"] + 0.55 * (m["top"] - m["chin"]))}
    for side in ("L", "R"):
        jc = tuple(float(v) for v in joints[f"eye_{side.lower()}"])
        pole = tuple(float(v) for v in eye_frames[side]["c"]) if (eye_frames and side in eye_frames) else (jc[0], jc[1] - 0.011, jc[2])
        lm[f"eye_{side}"] = {"pole": pole, "eyeball_center": jc}
    eye_z = 0.5 * (lm["eye_L"]["pole"][2] + lm["eye_R"]["pole"][2])
    pole_y = 0.5 * (lm["eye_L"]["pole"][1] + lm["eye_R"]["pole"][1])
    for side, sgn in (("L", 1), ("R", -1)):
        band = head[(head[:, 2] > eye_z - 0.045) & (head[:, 2] < eye_z + 0.03)
                    & (head[:, 1] > pole_y + 0.06) & (head[:, 0] * sgn > 0.05)]
        out = band[band[:, 0] * sgn >= np.percentile(band[:, 0] * sgn, 85)]
        top = out[out[:, 2].argmax()]
        lm[f"ear_top_{side}"] = (float(top[0] - sgn * 0.004), float(top[1]), float(top[2]))
    return lm


def _aim(rig, name, target):
    """Rotate a pose bone (minimal swing) so its Y axis points along `target` (armature space)."""
    pb = rig.pose.bones[name]
    mat = pb.matrix.copy()
    cur = (mat.to_3x3() @ Vector((0, 1, 0))).normalized()
    rot = cur.rotation_difference(target.normalized()).to_matrix() @ mat.to_3x3()
    new = rot.to_4x4()
    new.translation = mat.translation
    pb.matrix = new
    bpy.context.view_layer.update()


def pose_idle(rig):
    """Static idle: arms hang relaxed from the MPFB A-pose with a slight forward elbow bend.
    Stored as two identical keys (frames 1/30) so ProductionCast has its `idle` clip."""
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
    bpy.context.view_layer.update()
    to_arm = rig.matrix_world.to_3x3().inverted()
    forward = Vector((0, -1, 0))
    drop, bend = math.radians(IDLE_ARM_DROP_DEG), math.radians(IDLE_ELBOW_BEND_DEG)
    for side, sgn in (("Left", 1), ("Right", -1)):
        upper = Vector((sgn * math.cos(drop), 0.0, -math.sin(drop)))
        lower = Vector((sgn * math.cos(drop) * 0.6, 0.0, -1.0)).normalized()
        lower = (lower * math.cos(bend) + forward * math.sin(bend)).normalized()
        _aim(rig, f"mixamorig:{side}Arm", to_arm @ upper)
        _aim(rig, f"mixamorig:{side}ForeArm", to_arm @ lower)
        _aim(rig, f"mixamorig:{side}Hand", to_arm @ lower)
    rig.animation_data_create()
    act = bpy.data.actions.new("idle")
    act.use_fake_user = True
    rig.animation_data.action = act
    for frame in (1, 30):
        for pb in rig.pose.bones:
            pb.keyframe_insert("rotation_quaternion", frame=frame, group=pb.name)
        rig.pose.bones["mixamorig:Hips"].keyframe_insert("location", frame=frame, group="mixamorig:Hips")
    bpy.context.scene.frame_set(1)
    return act


def export_glb(rig, objects, path):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in [rig, *objects]:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_apply=False,
                              export_yup=True, export_skins=True, export_morph=True, export_morph_normal=True,
                              export_reset_pose_bones=True, export_animations=True,
                              export_animation_mode="ACTIONS", export_image_format="AUTO",
                              export_vertex_color="NAME", export_vertex_color_name=I.ATTR)


def build_full(export=True, renders=True, save_blend=True):
    """Everything from a cleared scene. The MPFB panel button runs it with export/renders/save off."""
    HumanService, TargetService, _ = mpfb()
    human, body_mask, m = build_human()
    print("BODY", json.dumps({k: round(v, 4) for k, v in m.items()}))
    joints = face_joints(human)
    # FaceExpression shapes from MPFB's expression units (kept through the bake, value 0).
    targets_dir = L.service("locationservice", "LocationService").get_mpfb_data("targets")
    expressions = X.add_expression_keys(human, TargetService, targets_dir, MACRO["race"],
                                        world_x=shape_key_coords(human)[:, 0])
    print("EXPRESSIONS_MM", json.dumps({k: round(v * 1000, 1) for k, v in expressions.items()}))
    rig = HumanService.add_builtin_rig(human, RIG_PRESET, import_weights=True)
    rig.name = rig.data.name = f"{HERO_ID}_rig"
    print("FACE_BONES", R.add_face_bones(rig, joints))
    assets = {}
    for key, (rel, kind) in ASSETS.items():
        assets[key] = HumanService.add_mhclo_asset(str(PACK / rel), human, asset_type=kind, subdiv_levels=0,
                                                   material_type="MAKESKIN")
    deletes = [g.name for g in human.vertex_groups if g.name.lower().startswith("delete")]
    print("DELETE_GROUPS", deletes)
    delete_mask = np.zeros(len(human.data.vertices), bool)
    for name in deletes:
        delete_mask |= group_mask(human, name, 0.5)
    feet_mask = group_mask(human, "Delete.shoes03", 0.5)  # closed boots: feet go entirely

    # Body: bake the target mix, drop helper geometry, keep MPFB's bone weights.
    bake_shape_keys(human, keep=tuple(X.SHAPES))
    drop_modifiers(human)
    keep = body_mask
    delete_vertices(human, ~keep)
    delete_mask = delete_mask[keep]
    feet_mask = feet_mask[keep]
    human.name = human.data.name = "Detective_Body"
    body = human

    # Wardrobe re-cut from the fitted MPFB proxies.
    suit, casual, shoes = assets["suit"], assets["casual"], assets["shoes"]
    for obj in (suit, casual, shoes):
        drop_modifiers(obj)
    coat = W.build_coat(suit, rig, SPEC, front_cut=lambda c: T.cut_lapel_v(c, SPEC, W._is_suit_front_panel))
    trousers = W.build_trousers(suit, SPEC)
    shirt = W.build_shirt(casual, SPEC)
    vest = W.build_vest(casual, rig, SPEC)
    boots, _ = W.build_boots(shoes, SPEC)
    for obj in (suit, casual, shoes):
        bpy.data.objects.remove(obj, do_unlink=True)
    boots_min = min((boots.matrix_world @ v.co).z for v in boots.data.vertices)
    print("BOOT_SOLE_Z", round(boots_min, 4))

    # Layer clearance, inside out.
    M.fit_gap(trousers, [body], lambda z: None if z > 0.80 else M.lerp(0.035, 0.012, M.smoothstep(0.80, 0.30, z)))
    M.push_outside(trousers, [body], 0.004)
    M.push_outside(shirt, [body], 0.004)
    M.offset_along_normals(vest, SPEC["vest_offset"])
    M.push_outside(vest, [shirt, trousers, body], 0.004)
    # Suit shoulder pads are far too wide for the lean 43-45 cm shoulders: sit the coat on the body there.
    M.fit_gap(coat, [body], lambda p: None if abs(p.x) < SPEC["shoulder_fit_x"] or p.z < SPEC["shoulder_fit_z"]
              else M.lerp(0.06, SPEC["shoulder_gap"], M.smoothstep(SPEC["shoulder_fit_z"], SPEC["shoulder_fit_z"] + 0.1, p.z)),
              by_point=True)
    M.push_outside(coat, [vest, shirt, trousers, body], 0.011)
    M.push_out_of_shells(coat, [vest, shirt, trousers], 0.008)  # shirt sleeve + turned cuff are two shells
    M.pull_inside(trousers, [boots], 0.004, z_top=SPEC["shaft_top_z"] - 0.006)  # tucked into the boots
    W.add_vest_buttons(vest, rig, SPEC)
    laces = W.add_boot_laces(boots, rig, SPEC)
    # Tailoring as real geometry on the open coat surface (before it is thickened).
    trims = [*T.build_lapels(coat, rig, SPEC), T.build_collar(coat, rig, SPEC), *T.build_cuffs(coat, rig, SPEC),
             *T.build_flaps(coat, rig, SPEC)]
    coat_buttons = T.build_buttons(coat, rig, SPEC["coat_buttons"], SPEC["coat_button_radius"], "CoatButtons",
                                   material_index=2)
    trims = [t for t in (*trims, coat_buttons) if t is not None]
    print("TRIMS", [t.name for t in trims])
    solidify(coat, SPEC["coat_thickness"])
    # Inner layers fully under an outer layer are cut away (with a 2-ring margin): no poke-through.
    delete_vertices(shirt, M.covered_mask(shirt, [coat, vest, *trims]))
    delete_vertices(vest, M.covered_mask(vest, [coat, *trims]))

    # Skin hidden under the clothes is removed (no poke-through when animated).
    hidden = hidden_body_mask(body, [coat, *trims, vest, shirt, trousers, boots], delete_mask) | feet_mask
    delete_vertices(body, hidden)
    print("BODY_VERTS_HIDDEN", int(hidden.sum()))

    # Anime nose surgery + redundant cavity pruning (nostril tubes & deep throat bag removed,
    # downward-protruding anime tip sculpted while preserving all 19 FACS shape keys).
    eye_z_joint = 0.5 * (float(joints["eye_l"][2]) + float(joints["eye_r"][2]))
    nose_report = AN.rebuild_anime_nose(body, eye_z=eye_z_joint, chin_z=m["chin"], spec=NOSE)
    print("ANIME_NOSE", json.dumps(nose_report))
    mouth_report = AM.sculpt_anime_mouth(body, chin_z=m["chin"], subnasale_z=nose_report["nose"]["subnasale_z"], spec=MOUTH)
    print("ANIME_MOUTH", json.dumps(mouth_report))

    # Head parts: fast local-BVH socket opening & concentric spherical anime eyes directly from
    # MPFB's built-in joint-l/r-eye centres (zero dependency on external high-poly.mhclo eyeballs).
    bone_centers = {"L": tuple(float(v) for v in joints["eye_l"]), "R": tuple(float(v) for v in joints["eye_r"])}
    print("SOCKET_FACES_REMOVED", E.open_sockets(body, bone_centers))
    eyes, lashes, eye_frames = E.build(body, rig, bone_centers, m["chin"], EYES, bone_centers=bone_centers)
    lm = head_landmarks(body, m, joints, eye_frames=eye_frames)
    print("LANDMARKS", json.dumps({k: v if not isinstance(v, dict) else v["pole"] for k, v in lm.items()}))
    print("EYE_OPENING", json.dumps({s: {"width": round(f["width"], 4), "height": round(f["height"], 4)}
                                     for s, f in eye_frames.items()}))
    if (PACK / "eyebrows/eyebrow010/eyebrow010.png").exists() and "brows" in assets:
        brows = assets["brows"]
        drop_modifiers(brows)
        H.solidify_card(brows, PACK / "eyebrows/eyebrow010/eyebrow010.png", blur_px=4, threshold=0.2)
        M.push_outside(brows, [body], 0.0006, max_push=0.004, smooth=1)
        brows.name = brows.data.name = "Detective_Brows"
    else:
        brows = H.build_procedural_brows(body, rig, eye_frames, m["chin"])
    # Blink calibrated on the rebuilt (wider) lid opening; every expression key follows on the
    # lashes / crease and the brows.
    blink = X.calibrate_blink(body, {s: lm[f"eye_{s}"]["pole"] for s in ("L", "R")}, None)
    print("BLINK", json.dumps(blink))
    X.transfer_keys(body, lashes, list(X.SHAPES))
    X.transfer_keys(body, brows, list(X.SHAPES))
    for side, eye in eyes.items():
        print("EYE_BONE_VERTS", side, R.weight_eyes(eye, rig, side))
    glasses = H.build_glasses(body, rig, lm, GLASSES)
    hair = H.build_hair_blockout(body, rig, lm)

    # Facet and lip weights are read before the non-bone groups go (toon normals and ink zones use them).
    # Toon-normal keep and ink boost: nose facets plus the anime face fit's jawline band.
    facet_w = np.maximum(*(E.group_weights(body, g) if g in body.vertex_groups else np.zeros(len(body.data.vertices))
                           for g in (E.FACET_GROUP, AF.GROUP_NAME)))
    lips_w = E.group_weights(body, "lips")

    # Weights: bone groups only.
    garments = [coat, vest, shirt, trousers, boots]
    deformed = [body, *garments, *trims, *eyes.values(), brows, lashes]
    for obj in deformed:
        M.strip_non_bone_groups(obj, rig)
    M.transfer_weights(boots, laces, rig)

    # Textures.
    tex = RUNTIME / "textures"
    tex.mkdir(parents=True, exist_ok=True)
    layouts = {}
    for obj, key in ((coat, "coat"), (vest, "waistcoat"), (shirt, "shirt"), (trousers, "trousers"), (boots, "boots")):
        layouts[key] = tex / f"{key}_layout.npz"
        export_layout(obj, layouts[key])
    C = COLORS
    jobs = [
        {"kind": "garment", "out": str(tex / "coat.png"), "npz": str(layouts["coat"]), "size": 2048,
         "palette": {0: C["coat"], 1: C["coat"], 2: C["coat"], 3: C["coat"], 4: C["coat"]},
         "weave": "twill", "weave_amp": 0.04, "grain_amp": 0.03, "seam_darken": 0.14, "seam_width": 2, "seed": 3},
        {"kind": "garment", "out": str(tex / "waistcoat.png"), "npz": str(layouts["waistcoat"]), "size": 1024,
         "palette": {0: C["vest_front"], 1: C["vest_back"], 9: C["vest_button"]},
         "weave": "twill", "weave_amp": 0.05, "grain_amp": 0.03, "seam_darken": 0.3, "seam_width": 3, "seed": 4},
        {"kind": "garment", "out": str(tex / "shirt.png"), "npz": str(layouts["shirt"]), "size": 1024,
         "palette": {0: C["shirt"]}, "weave": "oxford", "weave_amp": 0.03, "grain_amp": 0.02,
         "seam_darken": 0.12, "seam_width": 2, "seed": 5},
        {"kind": "garment", "out": str(tex / "trousers.png"), "npz": str(layouts["trousers"]), "size": 1024,
         "palette": {0: C["trousers"]}, "weave": "twill", "weave_amp": 0.05, "grain_amp": 0.03,
         "seam_darken": 0.3, "seam_width": 3, "seed": 6},
        {"kind": "boots", "out": str(tex / "boots.png"), "src": str(PACK / "clothes/shoes03/shoes03_diffuse.png"),
         "npz": str(layouts["boots"]), "size": 1024, "leather": C["boot_leather"],
         "palette": {W.BOOT_SHAFT: C["boot_leather"], W.BOOT_LACE: C["boot_lace"]}},
        {"kind": "skin", "out": str(tex / "skin.png"), "src": str(PACK / SKIN_SOURCE), "tone": C["skin"],
         "keep_chroma": 0.55, "soften": 1.6, "size": 2048},
        {"kind": "iris", "out": str(tex / "iris.png"), "size": 512,
         "palette": {"iris_top": C["iris_top"], "iris_mid": C["iris_mid"], "iris_bot": C["iris_bot"]}},
        {"kind": "sclera", "out": str(tex / "sclera.png"), "size": 256, "white": C["sclera"],
         "shadow": C["sclera_shadow"], "shadow_from": 0.55, "shadow_span": 0.25},
    ]
    run_painter(jobs)

    # Materials (glTF → StandardMaterial3D; Wardrobe_* → WardrobeCloth, *_Eye → wet eye, rest → CastDielectric).
    # Names with `_Ink` get the zoned ink edge in Godot (mpfb_detective/ink.py): skin (weighted by the
    # `ink` color attribute), coat, trousers, boots; shirt, waistcoat and head parts stay clean.
    set_materials(body, [textured(I.inked("Detective_Skin"), tex / "skin.png", 0.55, False)])
    eye_mats = [textured("Detective_Sclera_Eye", tex / "sclera.png", 0.3, False),
                textured("Detective_Iris_Eye", tex / "iris.png", 0.15, False),
                flat("Detective_Highlight_Eye", C["highlight"], 0.1)]
    for eye in eyes.values():
        set_materials(eye, eye_mats)
    set_materials(brows, [flat("Detective_Brow", C["brow"], 0.8, True)])
    set_materials(lashes, [flat("Detective_Lash", C["lash"], 0.8, True), flat("Detective_Crease", C["crease"], 0.8)])
    set_materials(glasses, [flat("Detective_Glasses", C["glasses"], 0.3, False, metallic=0.8)])
    set_materials(hair, [flat("Detective_Hair", C["hair"], 0.65, True)])
    coat_mats = [textured(I.inked("Wardrobe_Coat"), tex / "coat.png", 0.8, True),
                 flat(I.inked("Wardrobe_CoatTrim"), C["coat"], 0.8),
                 flat("Detective_CoatButtons", C["coat_button"], 0.35)]
    for obj in (coat, *trims):
        set_materials(obj, coat_mats)
    coat = M.join([coat, *trims], "Detective_Coat")
    coat.data.name = "Detective_Coat"
    # Coat-hem spring chains (CharacterRig `hem_` chains): hip line to the hem.
    crotch_z = m["sole"] + m["crotch_ratio"] * m["height"]
    hem_top = crotch_z + HEM_TOP_ABOVE_CROTCH
    hem_low = min((coat.matrix_world @ v.co).z for v in coat.data.vertices) + 0.02
    hem_chains = R.add_hem_chains(rig, coat, hem_top, hem_low)
    print("HEM_WEIGHTED", R.weight_hem(coat, rig, hem_chains, hem_top, hem_low, blend=HEM_BLEND))
    set_materials(vest, [textured("Wardrobe_Waistcoat", tex / "waistcoat.png", 0.75, True),
                         flat("Detective_Buttons", C["vest_button"], 0.35)])
    set_materials(shirt, [textured("Wardrobe_Shirt", tex / "shirt.png", 0.8, True)])
    set_materials(trousers, [textured(I.inked("Wardrobe_Trousers"), tex / "trousers.png", 0.8, True)])
    set_materials(boots, [textured(I.inked("Wardrobe_Boots"), tex / "boots.png", 0.5, True)])
    set_materials(laces, [flat("Detective_Laces", C["boot_lace"], 0.7)])
    boots = M.join([boots, laces], "Detective_Boots")
    boots.data.name = "Detective_Boots"

    # Toon normals: a head ellipsoid sets a clean cel terminator; the face's own relief (nose side,
    # lips, brow ridge) is layered back on top.
    E.apply_head_toon_normals(body, [hair], lm["chin"], lm["top"], TOON, facets=facet_w)
    # Zoned ink weights on the skin: jawline / chin / nose full, head / neck top / hands base, none at
    # the eyes, lips and covered skin.
    hand_w = np.zeros(len(body.data.vertices))
    for g in body.vertex_groups:
        if "Hand" in g.name:
            for v in body.data.vertices:
                for e in v.groups:
                    if e.group == g.index:
                        hand_w[v.index] += e.weight
    body_co = np.array([tuple(body.matrix_world @ v.co) for v in body.data.vertices])
    clear = [tuple(o.matrix_world @ v.co) for o in (*eyes.values(), lashes) for v in o.data.vertices]
    ink_w = I.skin_weights(body_co, lm["chin"], facets=facet_w, lips=lips_w, hands=hand_w, clear_points=clear,
                           spec=INK)
    I.write(body, ink_w)
    print("INK", json.dumps({"verts": len(ink_w), "full": int((ink_w > 0.9).sum()), "zero": int((ink_w < 0.01).sum())}))
    for obj in [body, coat, vest, shirt, trousers, boots, *eyes.values(), brows, lashes, glasses, hair]:
        fill_missing_weights(obj, rig)
        M.normalize_weights(obj, rig, 4)
        M.ensure_armature(obj, rig)
        if obj.parent is not rig:
            mw = obj.matrix_world.copy()
            obj.parent = rig
            obj.matrix_world = mw

    # Soften the shoulder weights of the coat (no hard pad corner when the arms come down).
    shoulders = [rig.matrix_world @ rig.data.bones[f"mixamorig:{s}Arm"].head_local for s in ("Left", "Right")]
    print("SHOULDER_SMOOTHED", M.smooth_weights(coat, rig, shoulders, SPEC["shoulder_smooth_radius"]))

    # Static idle (production clips are not migrated yet) + review renders + export.
    pose_idle(rig)
    parts = [body, *eyes.values(), brows, lashes, glasses, hair, coat, vest, shirt, trousers, boots]
    for obj in parts:
        for p in obj.data.polygons:
            p.use_smooth = True
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    zs = []
    for obj in parts:
        ev = obj.evaluated_get(deps)
        me = ev.to_mesh()
        zs.extend((ev.matrix_world @ v.co).z for v in me.vertices)
        ev.to_mesh_clear()
    final = {"height_with_boots": round(max(zs) - min(zs), 4), "min_z": round(min(zs), 4),
             "head_center_z": lm["head_center"][2]}
    print("FINAL", json.dumps(final))
    if renders:
        review_renders("full", views=("front", "side", "back", "face", "face34", "faceside"),
                       target_z=lm["head_center"][2] - 0.01)
        head_parts = [o for o in parts if o == body or any(k in o.name for k in ("Eye", "Brows", "Lashes", "Glasses", "Hair"))]
        face_review("full_face", head_parts, lm["chin"], lm["top"], face_y(body, lm["chin"]), modes=("look", "wire", "toon"))
        review_sheet("full_face", "full_face_sheet", modes=("look", "wire", "toon"))
    if not export:
        return
    ASSET_DIR.mkdir(parents=True, exist_ok=True)
    export_glb(rig, parts, ASSET_DIR / f"{HERO_ID}.glb")
    extra_bones = R.sidecar(hem_chains)
    (ASSET_DIR / f"{HERO_ID}.extra_bones.json").write_text(json.dumps(extra_bones, indent=1), encoding="utf-8")
    recipe = {"hero": HERO_ID, "generator": "tools/character_pipeline/build_detective_mpfb.py", "mpfb": "2.0.18",
              "rig": RIG_PRESET, "target_height_m": TARGET_HEIGHT_M, "target_heads": TARGET_HEADS,
              "macro": MACRO, "details": DETAILS, "facets": {**F.DEFAULT_SPEC, **facet_spec()},
              "anime_face": {"spec": AF._merge(ANIME_FACE), "report": FACE_REPORT}, "ink": INK,
              "expressions_mm": {k: round(v * 1000, 2) for k, v in expressions.items()}, "blink": blink,
              "extra_bones": [*R.EYE_BONES.values(), R.JAW_BONE, *(b for c in hem_chains.values() for b in c)],
              "measurements": m, "final": final, "spec": SPEC,
              "nose": {"spec": NOSE, "report": nose_report}, "mouth": {"spec": MOUTH, "report": mouth_report}, "glasses": GLASSES, "eyes": EYES, "toon": TOON, "colors": COLORS,
              "assets": {k: v[0] for k, v in ASSETS.items()}, "skin_source": SKIN_SOURCE,
              "clips": ["idle"], "note": "Static idle only; production clips are not retargeted yet."}
    (ASSET_DIR / f"{HERO_ID}.recipe.json").write_text(json.dumps(recipe, indent=1, default=float), encoding="utf-8")
    if save_blend:
        bpy.ops.wm.save_as_mainfile(filepath=str(RUNTIME / f"{HERO_ID}.blend"))


# ---------------------------------------------------------------------------------------------
def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--stage", choices=("body", "full"), default="full")
    return ap.parse_args(argv)


def main():
    args = parse_args()
    RUNTIME.mkdir(parents=True, exist_ok=True)
    clear_scene()
    if args.stage == "body":
        human, _, m = build_human()
        human.data.materials.clear()
        human.data.materials.append(material("ReviewSkin", srgb_to_linear(COLORS["skin"]), 0.55))
        print("BODY", json.dumps({k: round(v, 4) for k, v in m.items()}))
        review_renders("body", views=("front", "side", "back", "face", "face34", "faceside"), target_z=m["top"] - 0.15)
        face_review("body_face", [human], m["chin"], m["top"], face_y(human, m["chin"]))
        review_sheet("body_face", "body_face_sheet")
        return
    build_full()
    print("BUILD_OK")


if __name__ == "__main__":
    main()
