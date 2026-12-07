#!/usr/bin/env python3
"""
Build the stylized Room 302 opening protagonist variant:
    assets/characters/heroes/detective_opening.glb

Derived reproducibly from assets/characters/heroes/detective.glb (untouched):
- Preserves all 52 Mixamo bones, skin weights, and all 13 animations.
- Exact reference palette (docs/production/room302_character_ref/02_turnaround_heads.png):
    Coat: #2b2e33 (facing #22252a), Boots: #3e312b, Vest: #6b5d52,
    Shirt: #dad7d0, Pants: #232529, Hair: #17191d, Skin: #e2d4cc.
- Proportions aligned to 03_base_body.png & 01_apose_outfit.png:
    ~1.78m height, slender ~7.5-head silhouette (narrow lean shoulders,
    slim waist & hips, long lean legs, elongated neck, refined head scale).
- Outfit: Clean non-clipping layered torso (skin throat backing -> off-white
    open-collar dress shirt #dad7d0 -> tailored 4-button taupe vest #6b5d52 ->
    graceful A-line charcoal trench coat #2b2e33 with standing high collar and
    turned-up cuffs), slim charcoal trousers, dark brown lace-up boots.
- Face: Clean smooth cool ivory-warm-grey skin (#e2d4cc, zero cheek grid/blush
    artifacts), open weary/cool intellectual eyes showing dark iris + crisp upper
    eyelid line, slim sharp dark brows (#17191d), baked Smoothed Spherical Proxy Normals.
- Hair: Lush, full-volume 3-layer Catmull-Rom tousled black hair (#17191d) with
    full crown/occiput base, dense overlapping forehead bangs grazing brows/glasses,
    temple & sideburn curtains, and airy messy flicks — zero bald scalp gaps.
- Glasses: Ultra-thin dark metal round frames + arched bridge + temple arms.
- Vertex Color channel "Color" (COLOR_0) on ALL meshes:
    R = Permanent AO, G = Outline width weight, B = 1.0, A = 1.0.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import struct
import sys
from collections import defaultdict

import bmesh
import bpy
from mathutils import Vector

# ---------------------------------------------------------------------------
# Reference Color Palette (from 02_turnaround_heads.png left swatch)
# ---------------------------------------------------------------------------
PALETTE = {
    "coat": "#2b2e33",
    "coat_facing": "#22252a",
    "boots": "#3e312b",
    "vest": "#6b5d52",
    "shirt": "#dad7d0",
    "pants": "#232529",
    "hair": "#17191d",
    "skin": "#e2d4cc",
    "glasses": "#1e2024",
    "button": "#2a2623",
}


def parse_args() -> argparse.Namespace:
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser(description="Build detective_opening.glb")
    parser.add_argument(
        "--input",
        default="assets/characters/heroes/detective.glb",
        help="Source GLB path (never modified)",
    )
    parser.add_argument(
        "--output",
        default="assets/characters/heroes/detective_opening.glb",
        help="Destination GLB path",
    )
    parser.add_argument(
        "--preview",
        default="/tmp/detective_opening_preview_v2.png",
        help="Optional 6-panel turnaround + head close-up PNG path",
    )
    return parser.parse_args(argv)


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    if edge1 == edge0:
        return 0.0
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def gaussian(dist: float, sigma: float) -> float:
    if sigma <= 1e-8:
        return 0.0
    return math.exp(-0.5 * (dist / sigma) ** 2)


def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_srgb(hex_str: str) -> tuple[float, float, float]:
    h = hex_str.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0)


def hex_to_linear_rgb(hex_str: str) -> tuple[float, float, float]:
    r, g, b = hex_to_srgb(hex_str)
    return (srgb_to_linear(r), srgb_to_linear(g), srgb_to_linear(b))


def make_solid_mat(
    name: str,
    hex_color: str,
    roughness: float = 0.82,
    metallic: float = 0.0,
    specular: float = 0.22,
) -> bpy.types.Material:
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        r, g, b = hex_to_linear_rgb(hex_color)
        bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        spec = bsdf.inputs.get("Specular IOR Level")
        if spec:
            spec.default_value = specular
    return mat


# ---------------------------------------------------------------------------
# 1. Load source GLB cleanly
# ---------------------------------------------------------------------------
def load_source_glb(src_path: str) -> dict[str, bpy.types.Object]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src_path)

    for obj in list(bpy.data.objects):
        if obj.type == "MESH" and obj.parent is None and obj.name.startswith("Icosphere"):
            bpy.data.objects.remove(obj, do_unlink=True)

    arm = bpy.data.objects["detective_rig"]
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()

    for act in bpy.data.actions:
        act.use_fake_user = True

    return {
        "arm": arm,
        "body": bpy.data.objects["detective_body"],
        "head": bpy.data.objects["Detective_MPFB_Head"],
        "eye_l": bpy.data.objects["Detective_Eye_L"],
        "eye_r": bpy.data.objects["Detective_Eye_R"],
    }


# ---------------------------------------------------------------------------
# 2. Spatial island detection & thorough cleanup of hat, old hair, satchel,
#    old belt/waistband (back-waist brown artifact!), old vest/buttons/watch chain,
#    and old sleeve cuff clutter
# ---------------------------------------------------------------------------
def build_spatial_islands(mesh: bpy.types.Mesh, quant: float = 0.0005) -> list[set[int]]:
    n = len(mesh.vertices)
    parent = list(range(n))

    def find(i: int) -> int:
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    def union(a: int, b: int) -> None:
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[rb] = ra

    buckets: dict[tuple[int, int, int], int] = {}
    for v in mesh.vertices:
        key = (round(v.co.x / quant), round(v.co.y / quant), round(v.co.z / quant))
        prev = buckets.get(key)
        if prev is None:
            buckets[key] = v.index
        else:
            union(prev, v.index)

    for e in mesh.edges:
        union(e.vertices[0], e.vertices[1])

    groups: dict[int, set[int]] = defaultdict(set)
    for i in range(n):
        groups[find(i)].add(i)
    return sorted(groups.values(), key=lambda s: -len(s))


def remove_legacy_clutter(body_obj: bpy.types.Object) -> set[int]:
    """Remove fedora, old hair, satchel & strap, old belt/waistband (which poked out
    of the back waist!), old front vest/shirt/tie/pocket-watch-chain/buttons (which
    caused chest Z-fighting!), old Horn buttons, and old cuff buttons.
    Keeps: Coat (Wardrobe_Wool/Facing), Trousers (Island 0), Boots/laces (Z < 0.26),
    Hands (Z in 0.70..0.92, >300 verts), and 3D Eyebrows."""
    mesh = body_obj.data
    islands = build_spatial_islands(mesh)

    vert_mats: list[set[str]] = [set() for _ in range(len(mesh.vertices))]
    mat_names = [m.name if m else "" for m in mesh.materials]
    for poly in mesh.polygons:
        mname = mat_names[poly.material_index] if poly.material_index < len(mat_names) else ""
        for vi in poly.vertices:
            vert_mats[vi].add(mname)

    verts_to_delete: set[int] = set()
    removed_summary = []

    for idx, comp in enumerate(islands):
        xs = [mesh.vertices[i].co.x for i in comp]
        ys = [mesh.vertices[i].co.y for i in comp]
        zs = [mesh.vertices[i].co.z for i in comp]
        min_x, max_x = min(xs), max(xs)
        min_y, max_y = min(ys), max(ys)
        min_z, max_z = min(zs), max(zs)
        max_abs_x = max(abs(min_x), abs(max_x))
        mats = set()
        for i in comp:
            mats.update(vert_mats[i])

        # Remove floating Horn buttons from the old coat front
        if "Horn buttons" in mats:
            verts_to_delete.update(comp)
            removed_summary.append((idx, "old_horn_buttons", len(comp)))
            continue

        # Keep main coat wool & facing
        if "Wardrobe_Wool" in mats or "Wardrobe_Facing" in mats:
            continue

        reason = None
        # 1. Hat & old hair & upper head cap
        if max_z > 1.75 and (max_x - min_x) > 0.22:
            reason = "fedora_hat"
        elif len(comp) > 1200 and min_z > 1.50 and max_z < 1.72:
            reason = "old_hair_main"
        elif min_z < 1.35 and max_z > 1.68 and len(comp) > 300:
            # Old head/neck shell inside body: delete entirely (replaced by MPFB head + clean shirt)
            reason = "old_body_head_shell"
        elif min_z > 1.635 and max_y > -0.14:
            reason = "stray_hat_or_hair"
        elif min_z > 1.645:
            reason = "stray_crown_fragment"
        # 2. Satchel bag, strap, chest buckle, clasp
        elif len(comp) > 400 and max_x < -0.12 and min_z > 0.75 and max_z < 1.06:
            reason = "satchel_bag"
        elif len(comp) > 350 and min_x < -0.15 and max_x > 0.10 and min_z > 0.98 and max_z < 1.49:
            reason = "satchel_strap"
        elif len(comp) < 220 and max_x < -0.10 and min_z > 0.90 and max_z < 1.09:
            reason = "satchel_clasp"
        # 3. Old torso/vest/shirt/belt/waistband/buttons/watch-chain/collar (Z in 0.94..1.57, |X| < 0.17)
        #    Keep trousers (min_z < 0.30, max_z <= 1.01) and hands (max_abs_x > 0.20, len > 300)
        elif min_z > 0.92 and max_z < 1.57 and max_abs_x < 0.185:
            reason = "old_torso_vest_belt_clutter"
        # 4. Old sleeve cuff rings & cuff buttons (small fragments around wrists Z 0.84..0.95)
        elif min_z > 0.84 and max_z < 0.96 and len(comp) < 160:
            reason = "old_wrist_cuff_clutter"
        # 5. Old stray eyelashes/ear-bits behind eyes (keep only clean front brows at Z > 1.632, Y < -0.13)
        elif min_z > 1.56 and max_z < 1.635 and max_y > -0.13:
            reason = "old_stray_face_fragment"

        if reason is not None:
            verts_to_delete.update(comp)
            removed_summary.append((idx, reason, len(comp)))

    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    to_del = [bm.verts[i] for i in verts_to_delete if i < len(bm.verts)]
    bmesh.ops.delete(bm, geom=to_del, context="VERTS")
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

    eyebrow_verts = {v.index for v in mesh.vertices if v.co.z > 1.575 and v.co.y < -0.11}
    print(
        f"Cleaned detective_body: deleted {len(verts_to_delete)} verts across {len(removed_summary)} islands; "
        f"remaining verts={len(mesh.vertices)}, eyebrow verts={len(eyebrow_verts)}"
    )
    return eyebrow_verts


# ---------------------------------------------------------------------------
# 3. Slender ~7.5-head Proportions (03_base_body.png) + Graceful A-line Coat
# ---------------------------------------------------------------------------
HEAD_PIVOT = Vector((-0.004, -0.065, 1.582))
HEAD_SCALE = 0.895
HEAD_Z_LIFT = 0.022


def transform_head_point(p: Vector) -> Vector:
    out = HEAD_PIVOT + (p - HEAD_PIVOT) * HEAD_SCALE
    out.z += HEAD_Z_LIFT
    return out


def apply_stylized_proportions_and_aline_coat(
    body_obj: bpy.types.Object,
    head_obj: bpy.types.Object,
    eye_l: bpy.types.Object,
    eye_r: bpy.types.Object,
    eyebrow_verts: set[int],
) -> None:
    """Align silhouette to 03_base_body.png & 01_apose_outfit.png:
    - ~1.78m height, slender ~7.5-head proportions
    - Narrow lean shoulders & waist, slim hips, long lean legs, elongated neck
    - Graceful A-line flared coat skirt with clean front opening & zero trouser poke-through."""
    mesh = body_obj.data
    mat_names = [m.name if m else "" for m in mesh.materials]
    coat_mat_indices = {
        i for i, name in enumerate(mat_names) if name in ("Wardrobe_Wool", "Wardrobe_Facing")
    }
    coat_verts: set[int] = set()
    for poly in mesh.polygons:
        if poly.material_index in coat_mat_indices:
            coat_verts.update(poly.vertices)

    body_cx = 0.0
    body_cy = -0.025

    for v in mesh.vertices:
        if v.index in eyebrow_verts:
            p = transform_head_point(v.co)
            # Align 3D eyebrows cleanly on the brow ridge right above the opened eyes & glasses rim
            p.z -= 0.0085
            p.y -= 0.0045
            v.co = p
            continue

        x, y, z = v.co.x, v.co.y, v.co.z
        dx = x - body_cx
        dy = y - body_cy
        is_coat = v.index in coat_verts

        # Slender 03_base_body.png horizontal scaling profile
        if z < 0.22:
            # Boots: trim & sleek
            sx, sy = 0.90, 0.94
        elif z < 0.96:
            # Legs & hips: long, narrow, lean
            t = smoothstep(0.22, 0.38, z)
            sx = 0.90 * (1.0 - t) + 0.845 * t
            sy = 0.94 * (1.0 - t) + 0.865 * t
        elif z < 1.24:
            # Waist: crisp slim tailored waist
            t = smoothstep(0.96, 1.12, z)
            sx = 0.845 * (1.0 - t) + 0.815 * t
            sy = 0.865 * (1.0 - t) + 0.845 * t
        elif z < 1.54:
            # Chest & narrow lean shoulders
            t = smoothstep(1.24, 1.40, z)
            sx = 0.815 * (1.0 - t) + 0.830 * t
            sy = 0.845 * (1.0 - t) + 0.850 * t
        else:
            sx, sy = 0.85, 0.85

        # Keep arms aligned smoothly with shoulder narrowing
        if 0.66 < z < 1.46 and abs(dx) > 0.160:
            arm_blend = smoothstep(0.160, 0.220, abs(dx))
            scaled_x = body_cx + dx * sx
            shift_in = 0.028 * (1.0 if dx > 0 else -1.0)
            shifted_x = x - shift_in
            new_x = scaled_x * (1.0 - arm_blend) + shifted_x * arm_blend
            new_y = body_cy + dy * (sy * (1.0 - arm_blend) + 0.91 * arm_blend)
        else:
            new_x = body_cx + dx * sx
            new_y = body_cy + dy * sy

        new_z = z
        # Slender elongated neck transition
        if z > 1.42 and abs(dx) < 0.085:
            neck_t = smoothstep(1.42, 1.525, z) * (1.0 - smoothstep(0.050, 0.082, abs(dx)))
            new_z += 0.017 * neck_t

        # Tuck upper trousers waist (non-coat, Z in 0.88..1.02) slightly inward so it NEVER pokes through coat
        if not is_coat and 0.86 < z < 1.02 and abs(dx) < 0.19:
            tuck_t = smoothstep(0.86, 0.95, z)
            new_x = body_cx + (new_x - body_cx) * (1.0 - 0.08 * tuck_t)
            new_y = body_cy + (new_y - body_cy) * (1.0 - 0.10 * tuck_t)

        # Graceful A-line flare on coat skirt below waist (Z < 1.06)
        if is_coat and z < 1.06 and abs(dx) < 0.255:
            is_sleeve = z > 0.76 and abs(dx) > 0.200
            if not is_sleeve:
                flare_t = smoothstep(1.05, 0.49, z)
                flare_curve = flare_t ** 1.30
                flare_x = 1.0 + 0.38 * flare_curve
                flare_y = 1.0 + 0.18 * flare_curve
                new_x = body_cx + (new_x - body_cx) * flare_x
                new_y = body_cy + (new_y - body_cy) * flare_y
                # Part the front coat edges cleanly outward so slim trousers & shirt hem show cleanly
                if new_y < -0.04 and abs(new_x - body_cx) < 0.145:
                    front_w = smoothstep(-0.03, -0.10, new_y)
                    edge_w = 1.0 - smoothstep(0.04, 0.145, abs(new_x - body_cx))
                    part_sign = 1.0 if new_x >= body_cx else -1.0
                    new_x += part_sign * (0.020 + 0.034 * flare_curve) * front_w * edge_w

        # Open chest lapel area cleanly so 4-button vest & open shirt collar frame cleanly
        if is_coat and 1.02 <= z <= 1.45 and new_y < -0.04 and abs(new_x - body_cx) < 0.135:
            front_w = smoothstep(-0.04, -0.10, new_y)
            edge_w = 1.0 - smoothstep(0.045, 0.135, abs(new_x - body_cx))
            part_sign = 1.0 if new_x >= body_cx else -1.0
            new_x += part_sign * 0.022 * front_w * edge_w

        v.co = Vector((new_x, new_y, new_z))

    mesh.update()

    for v in head_obj.data.vertices:
        p = v.co.copy()
        if p.z >= 1.505:
            v.co = transform_head_point(p)
        else:
            t = smoothstep(1.432, 1.505, p.z)
            p_head = transform_head_point(p)
            p_base = Vector((body_cx + (p.x - body_cx) * 0.830, body_cy + (p.y - body_cy) * 0.850, p.z))
            v.co = p_base.lerp(p_head, t)
    head_obj.data.update()

    for eye_obj, target_center in (
        (eye_l, Vector((+0.0295, -0.1518, 1.6094))),
        (eye_r, Vector((-0.0370, -0.1518, 1.6094))),
    ):
        for v in eye_obj.data.vertices:
            v.co = transform_head_point(v.co)
        cur_c = sum((v.co for v in eye_obj.data.vertices), Vector((0.0, 0.0, 0.0))) / len(eye_obj.data.vertices)
        delta = target_center - cur_c
        for v in eye_obj.data.vertices:
            v.co = target_center + (v.co - cur_c) * 1.04
        eye_obj.data.update()


# ---------------------------------------------------------------------------
# 4. Refined Face Sculpt (Open Weary Eyes!) + Smoothed Spherical Proxy Normals
# ---------------------------------------------------------------------------
def sculpt_refined_face_and_proxy_normals(
    head_obj: bpy.types.Object,
    eye_l: bpy.types.Object,
    eye_r: bpy.types.Object,
) -> None:
    """Sculpt Detective_MPFB_Head to match 02_turnaround_heads.png:
    - Open weary intellectual eyes (lifted upper eyelid & lowered lower lid so dark
      iris, white sclera, and crisp upper lash line are clearly visible — NOT closed!)
    - Slender refined jawline, small pointed chin, straight delicate nose bridge
    - Baked Smoothed Spherical Proxy Normals for clean stylized shading."""
    mesh = head_obj.data
    xs = [v.co.x for v in mesh.vertices]
    hcx = 0.5 * (min(xs) + max(xs))

    el_vs = [v.co for v in eye_l.data.vertices]
    er_vs = [v.co for v in eye_r.data.vertices]
    el_c = sum(el_vs, Vector((0.0, 0.0, 0.0))) / len(el_vs)
    er_c = sum(er_vs, Vector((0.0, 0.0, 0.0))) / len(er_vs)

    for v in mesh.vertices:
        x, y, z = v.co.x, v.co.y, v.co.z
        dx = x - hcx
        adx = abs(dx)
        sign_x = 1.0 if dx >= 0.0 else -1.0

        # 0. Open the eyelids cleanly around both eyes (weary/cool almond eye shape)
        for ec in (el_c, er_c):
            ex = x - ec.x
            ez = z - ec.z
            if abs(ex) < 0.017 and y < ec.y - 0.001:
                horiz_w = gaussian(ex, 0.0082)
                front_w = smoothstep(ec.y - 0.001, ec.y - 0.007, y)
                # Upper eyelid lift (opens eye cleanly while keeping cool/weary almond curve)
                if 0.0005 <= ez <= 0.0110:
                    up_w = smoothstep(0.0005, 0.0025, ez) * smoothstep(0.0110, 0.0045, ez)
                    w_u = horiz_w * front_w * up_w
                    z += 0.0028 * w_u
                    y -= 0.0008 * w_u
                # Lower eyelid gentle drop (exposes bottom of dark iris & crisp white sclera)
                if -0.0105 <= ez <= -0.0015:
                    lo_w = smoothstep(-0.0105, -0.0055, ez) * smoothstep(-0.0015, -0.0035, ez)
                    w_l = horiz_w * front_w * lo_w
                    z -= 0.0012 * w_l
                    y -= 0.0003 * w_l

        # 1. Refined slender lower cheeks & smooth V-tapered jawline
        jaw_z_w = smoothstep(1.582, 1.530, z) * smoothstep(1.495, 1.518, z)
        jaw_front_w = smoothstep(-0.045, -0.105, y)
        jaw_taper = jaw_z_w * jaw_front_w
        x = hcx + (x - hcx) * (1.0 - 0.155 * jaw_taper)

        # 2. Gentle high-cheekbone definition
        cheek_w = (
            gaussian(z - 1.592, 0.015)
            * gaussian(adx - 0.044, 0.014)
            * smoothstep(-0.08, -0.130, y)
        )
        x += sign_x * 0.0020 * cheek_w
        y -= 0.0018 * cheek_w

        # 3. Small delicate pointed chin
        chin_w = (
            gaussian(z - 1.522, 0.013)
            * gaussian(adx, 0.016)
            * smoothstep(-0.120, -0.150, y)
        )
        z -= 0.0032 * chin_w
        y -= 0.0035 * chin_w
        x = hcx + (x - hcx) * (1.0 - 0.13 * chin_w)

        # 4. Straight, refined, slender nose bridge & crisp tip
        nose_w = (
            smoothstep(1.568, 1.580, z)
            * smoothstep(1.628, 1.612, z)
            * gaussian(adx, 0.009)
            * smoothstep(-0.148, -0.170, y)
        )
        x = hcx + (x - hcx) * (1.0 - 0.18 * nose_w)
        y -= 0.0036 * nose_w

        # 5. Slender elongated neck
        if z < 1.518:
            neck_w = smoothstep(1.518, 1.465, z)
            x = hcx + (x - hcx) * (1.0 - 0.10 * neck_w)

        v.co = Vector((x, y, z))

    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()

    # Bake Smoothed Spherical Proxy Normals across the face
    proxy_center = Vector((hcx, -0.070, 1.596))
    proxy_axis_scale = Vector((1.0, 1.0, 0.72))

    custom_normals: list[tuple[float, float, float]] = []
    for v in mesh.vertices:
        orig_n = v.normal.normalized()
        diff = v.co - proxy_center
        proxy_vec = Vector((
            diff.x * proxy_axis_scale.x,
            diff.y * proxy_axis_scale.y,
            diff.z * proxy_axis_scale.z,
        ))
        proxy_n = proxy_vec.normalized() if proxy_vec.length > 1e-6 else orig_n

        face_y = smoothstep(-0.065, -0.120, v.co.y)
        face_z = smoothstep(1.505, 1.535, v.co.z) * smoothstep(1.695, 1.650, v.co.z)
        face_x = 1.0 - smoothstep(0.054, 0.076, abs(v.co.x - hcx))
        # Preserve crisp eyelid crease normals right around eye sockets
        eye_keep = 0.0
        for ec in (el_c, er_c):
            if abs(v.co.x - ec.x) < 0.015 and abs(v.co.z - ec.z) < 0.009 and v.co.y < ec.y:
                eye_keep = 1.0
        blend = 0.78 * face_y * face_z * face_x * (1.0 - 0.65 * eye_keep)

        blended = orig_n.lerp(proxy_n, blend)
        blended = blended.normalized() if blended.length > 1e-6 else orig_n
        custom_normals.append((blended.x, blended.y, blended.z))

    mesh.normals_split_custom_set_from_vertices(custom_normals)
    mesh.update()
    print(f"Sculpted Detective_MPFB_Head (opened eyelids) and baked {len(custom_normals)} smoothed proxy normals.")


# ---------------------------------------------------------------------------
# 5. Clean Non-Clipping Layered Torso: Standing Collar, Skin Throat Backing,
#    Open-Collar Shirt (#dad7d0), 4-Button Vest (#6b5d52), Folded Cuffs
# ---------------------------------------------------------------------------
def torso_front_y(x: float, z: float) -> float:
    """Smooth analytic front torso profile (cleanly behind coat lapels, in front of trousers):
      Z=0.92 -> -0.126, Z=1.12 -> -0.134, Z=1.28 -> -0.128, Z=1.45 -> -0.097
    Curves smoothly backward (+Y) with x^2 so side edges tuck cleanly inside the coat."""
    if z <= 1.12:
        t = smoothstep(0.90, 1.12, z)
        y0 = -0.124 * (1.0 - t) + (-0.134) * t
    elif z <= 1.28:
        t = smoothstep(1.12, 1.28, z)
        y0 = -0.134 * (1.0 - t) + (-0.126) * t
    else:
        t = smoothstep(1.28, 1.47, z)
        y0 = -0.126 * (1.0 - t) + (-0.094) * t
    return y0 + 2.9 * (x * x)


def build_standing_collar_and_outfit_details(body_obj: bpy.types.Object) -> None:
    """Build cleanly separated layers with guaranteed zero Z-fighting:
      - Layer 0 (innermost): Upper throat/collarbone skin backing (#e2d4cc)
      - Layer 1 (shirt):     Off-white dress shirt (#dad7d0) upper chest + collar wings + peeking hem
      - Layer 2 (vest):      4-button taupe vest (#6b5d52) offset +7.5mm in front of shirt
      - Layer 3 (coat):      Standing high collar + turned-up sleeve cuffs + peeking shirt cuffs
    """
    mesh = body_obj.data

    vest_mat = make_solid_mat("Detective_Opening_Vest", PALETTE["vest"], roughness=0.84, specular=0.18)
    shirt_mat = make_solid_mat("Detective_Opening_Shirt", PALETTE["shirt"], roughness=0.80, specular=0.18)
    btn_mat = make_solid_mat("Detective_Opening_Buttons", PALETTE["button"], roughness=0.45, metallic=0.15, specular=0.35)
    throat_skin_mat = make_solid_mat("Detective_Opening_Skin_Backing", PALETTE["skin"], roughness=0.68, specular=0.16)

    def ensure_mat_slot(mat: bpy.types.Material) -> int:
        for i, m in enumerate(mesh.materials):
            if m == mat or (m and m.name == mat.name):
                return i
        mesh.materials.append(mat)
        return len(mesh.materials) - 1

    vest_idx = ensure_mat_slot(vest_mat)
    shirt_idx = ensure_mat_slot(shirt_mat)
    btn_idx = ensure_mat_slot(btn_mat)
    skin_idx = ensure_mat_slot(throat_skin_mat)

    mat_names = [m.name if m else "" for m in mesh.materials]
    coat_mat_indices = {
        i for i, name in enumerate(mat_names) if name in ("Wardrobe_Wool", "Wardrobe_Facing")
    }
    wool_idx = mat_names.index("Wardrobe_Wool") if "Wardrobe_Wool" in mat_names else 0
    facing_idx = mat_names.index("Wardrobe_Facing") if "Wardrobe_Facing" in mat_names else wool_idx

    coat_verts: set[int] = set()
    for poly in mesh.polygons:
        if poly.material_index in coat_mat_indices:
            coat_verts.update(poly.vertices)

    # 5a. Lift existing coat collar vertices smoothly & ensure coat front lapels stay outside vest
    for vi in coat_verts:
        v = mesh.vertices[vi]
        x, y, z = v.co.x, v.co.y, v.co.z
        if z > 1.430 and abs(x) < 0.130:
            radial_w = 1.0 - smoothstep(0.065, 0.125, abs(x))
            height_w = smoothstep(1.430, 1.505, z)
            back_side_w = smoothstep(-0.110, -0.040, y)
            lift = (0.022 + 0.032 * back_side_w) * height_w * radial_w
            v.co.z += lift
            if z > 1.475:
                inward_w = smoothstep(1.475, 1.535, z) * radial_w
                v.co.x *= 1.0 - 0.10 * inward_w
        # Guarantee front coat edges sit cleanly outside vest layer (zero coat-vest clipping)
        if 0.94 <= z <= 1.42 and y < -0.06 and 0.055 <= abs(x) <= 0.145:
            min_coat_y = torso_front_y(x, z) - 0.0135
            if v.co.y > min_coat_y:
                blend_c = smoothstep(-0.06, -0.10, y)
                v.co.y = v.co.y * (1.0 - blend_c) + min_coat_y * blend_c
    mesh.update()

    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.active
    deform_layer = bm.verts.layers.deform.active

    vg_spine = body_obj.vertex_groups.find("mixamorig:Spine")
    vg_spine1 = body_obj.vertex_groups.find("mixamorig:Spine1")
    vg_spine2 = body_obj.vertex_groups.find("mixamorig:Spine2")
    vg_neck = body_obj.vertex_groups.find("mixamorig:Neck")
    vg_lfore = body_obj.vertex_groups.find("mixamorig:LeftForeArm")
    vg_rfore = body_obj.vertex_groups.find("mixamorig:RightForeArm")

    new_faces = []

    def assign_torso_weights(v: bmesh.types.BMVert, z: float) -> None:
        if deform_layer is None:
            return
        if z < 1.12:
            t = smoothstep(0.96, 1.12, z)
            if vg_spine >= 0:
                v[deform_layer][vg_spine] = 1.0 - 0.5 * t
            if vg_spine1 >= 0:
                v[deform_layer][vg_spine1] = 0.5 * t
        elif z < 1.28:
            t = smoothstep(1.12, 1.28, z)
            if vg_spine1 >= 0:
                v[deform_layer][vg_spine1] = 1.0 - t
            if vg_spine2 >= 0:
                v[deform_layer][vg_spine2] = t
        elif z < 1.46:
            t = smoothstep(1.38, 1.46, z)
            if vg_spine2 >= 0:
                v[deform_layer][vg_spine2] = 1.0 - 0.35 * t
            if vg_neck >= 0:
                v[deform_layer][vg_neck] = 0.35 * t
        else:
            t = smoothstep(1.46, 1.54, z)
            if vg_spine2 >= 0:
                v[deform_layer][vg_spine2] = 0.65 * (1.0 - t)
            if vg_neck >= 0:
                v[deform_layer][vg_neck] = 0.35 + 0.65 * t

    def make_quad(v0, v1, v2, v3, mat_idx, uv_rect=(0.15, 0.15, 0.35, 0.35)):
        try:
            f = bm.faces.new((v0, v1, v2, v3))
        except ValueError:
            return
        f.material_index = mat_idx
        f.smooth = True
        if uv_layer is not None:
            u0, v0_uv, u1, v1_uv = uv_rect
            for loop, c in zip(f.loops, [(u0, v0_uv), (u1, v0_uv), (u1, v1_uv), (u0, v1_uv)]):
                loop[uv_layer].uv = c
        new_faces.append(f)

    # 5b. Crisp tailored standing high collar (matching 01_apose_outfit & 02_turnaround_heads)
    n_seg = 28
    n_rings = 5
    ang_max = math.radians(118.0)
    cx, cy = -0.002, -0.028

    shells = []
    for thickness in (0.0, 0.0055):
        ring_verts = []
        for r in range(n_rings):
            t_h = r / (n_rings - 1)
            ring = []
            for s in range(n_seg):
                u = s / (n_seg - 1)
                ang = -ang_max + 2.0 * ang_max * u
                front_edge_t = abs(u - 0.5) * 2.0
                top_z = 1.560 - 0.028 * (front_edge_t ** 1.8)
                bot_z = 1.438 - 0.016 * (front_edge_t ** 1.8)
                z = bot_z + (top_z - bot_z) * t_h

                flare = 0.014 * (t_h ** 1.25) + 0.010 * (front_edge_t ** 1.6) * t_h
                rx = 0.056 + flare + thickness
                ry_back = 0.062 + flare * 0.8 + thickness
                ry_front = 0.070 + flare + thickness

                sx_dir = math.sin(ang)
                cy_dir = math.cos(ang)
                ry = ry_back if cy_dir >= 0 else ry_front

                vx = cx + rx * sx_dir
                vy = cy + ry * cy_dir
                v = bm.verts.new((vx, vy, z))
                if deform_layer is not None:
                    w_neck = 0.25 + 0.55 * t_h
                    if vg_neck >= 0:
                        v[deform_layer][vg_neck] = w_neck
                    if vg_spine2 >= 0:
                        v[deform_layer][vg_spine2] = 1.0 - w_neck
                ring.append(v)
            ring_verts.append(ring)
        shells.append(ring_verts)

    inner_r, outer_r = shells[0], shells[1]
    for r in range(n_rings - 1):
        for s in range(n_seg - 1):
            make_quad(outer_r[r][s], outer_r[r][s + 1], outer_r[r + 1][s + 1], outer_r[r + 1][s], wool_idx)
            make_quad(inner_r[r][s + 1], inner_r[r][s], inner_r[r + 1][s], inner_r[r + 1][s + 1], facing_idx)
    for s in range(n_seg - 1):
        make_quad(outer_r[-1][s], outer_r[-1][s + 1], inner_r[-1][s + 1], inner_r[-1][s], facing_idx)
    for r in range(n_rings - 1):
        make_quad(inner_r[r][0], outer_r[r][0], outer_r[r + 1][0], inner_r[r + 1][0], facing_idx)
        make_quad(outer_r[r][-1], inner_r[r][-1], inner_r[r + 1][-1], outer_r[r + 1][-1], facing_idx)

    # 5c-0. Layer 0: Smooth inner collarbone/throat skin backing behind open shirt V-neck (Z: 1.35 -> 1.465)
    sk_cols, sk_rows = 9, 5
    sk_grid = []
    for r in range(sk_rows):
        tv = r / (sk_rows - 1)
        row_v = []
        for c in range(sk_cols):
            tu = (c / (sk_cols - 1)) * 2.0 - 1.0
            vx = tu * 0.062
            vz = 1.355 + 0.110 * tv
            vy = torso_front_y(vx, vz) + 0.0055
            v = bm.verts.new((vx, vy, vz))
            assign_torso_weights(v, vz)
            row_v.append(v)
        sk_grid.append(row_v)
    for r in range(sk_rows - 1):
        for c in range(sk_cols - 1):
            make_quad(sk_grid[r][c], sk_grid[r][c + 1], sk_grid[r + 1][c + 1], sk_grid[r + 1][c], skin_idx)

    # 5c. Layer 1: Off-White Dress Shirt (#dad7d0) — upper chest + collar wings + peeking lower hem
    # Upper shirt chest panel (Z: 1.24 -> 1.458) with crisp open V-throat
    sh_cols, sh_rows = 15, 8
    sh_grid = []
    for r in range(sh_rows):
        tv = r / (sh_rows - 1)
        row_v = []
        for c in range(sh_cols):
            tu = (c / (sh_cols - 1)) * 2.0 - 1.0
            half_w = 0.105 * (1.0 - 0.16 * tv)
            vx = tu * half_w
            open_dip = 0.056 * (1.0 - min(1.0, abs(tu) / 0.42)) ** 1.35
            top_z = 1.458 - open_dip
            bot_z = 1.240
            vz = bot_z + (top_z - bot_z) * tv
            vy = torso_front_y(vx, vz)
            v = bm.verts.new((vx, vy, vz))
            assign_torso_weights(v, vz)
            row_v.append(v)
        sh_grid.append(row_v)
    for r in range(sh_rows - 1):
        for c in range(sh_cols - 1):
            make_quad(sh_grid[r][c], sh_grid[r][c + 1], sh_grid[r + 1][c + 1], sh_grid[r + 1][c], shirt_idx)

    # Shirt collar wings (left and right turned-out collar flaps inside standing coat collar)
    for sign in (-1.0, +1.0):
        p0 = Vector((sign * 0.020, torso_front_y(sign * 0.020, 1.418) - 0.003, 1.416))
        p1 = Vector((sign * 0.050, torso_front_y(sign * 0.050, 1.425) - 0.002, 1.424))
        p2 = Vector((sign * 0.054, torso_front_y(sign * 0.054, 1.484) + 0.004, 1.486))
        p3 = Vector((sign * 0.034, torso_front_y(sign * 0.034, 1.484) - 0.003, 1.484))
        off = Vector((0.0, 0.0032, 0.0))
        fv = [bm.verts.new(p) for p in (p0, p1, p2, p3)]
        bv = [bm.verts.new(p + off) for p in (p0, p1, p2, p3)]
        for vv in fv + bv:
            assign_torso_weights(vv, vv.co.z)
        if sign > 0:
            make_quad(fv[0], fv[1], fv[2], fv[3], shirt_idx)
            make_quad(bv[3], bv[2], bv[1], bv[0], shirt_idx)
        else:
            make_quad(fv[3], fv[2], fv[1], fv[0], shirt_idx)
            make_quad(bv[0], bv[1], bv[2], bv[3], shirt_idx)
        for k in range(4):
            kn = (k + 1) % 4
            make_quad(fv[k], fv[kn], bv[kn], bv[k], shirt_idx)

    # Peeking off-white shirt hem below the vest's pointed bottom notch (Z: 0.912 -> 1.020)
    hem_cols, hem_rows = 15, 5
    hem_grid = []
    for r in range(hem_rows):
        tv = r / (hem_rows - 1)
        row_v = []
        for c in range(hem_cols):
            tu = (c / (hem_cols - 1)) * 2.0 - 1.0
            vx = tu * 0.098
            # Natural central split notch at bottom hem (matching 01_apose_outfit.png)
            center_split = 0.018 * (1.0 - min(1.0, abs(tu) / 0.24)) ** 1.2
            gentle_wave = 0.006 * abs(math.sin(tu * math.pi))
            bot_z = 0.912 + center_split + gentle_wave
            top_z = 1.020
            vz = bot_z + (top_z - bot_z) * tv
            # Sits cleanly at shirt depth (-0.0015), well behind vest (-0.0075)
            vy = torso_front_y(vx, vz) - 0.0015 - 0.0025 * (1.0 - tv)
            v = bm.verts.new((vx, vy, vz))
            assign_torso_weights(v, vz)
            row_v.append(v)
        hem_grid.append(row_v)
    for r in range(hem_rows - 1):
        for c in range(hem_cols - 1):
            make_quad(hem_grid[r][c], hem_grid[r][c + 1], hem_grid[r + 1][c + 1], hem_grid[r + 1][c], shirt_idx)

    # 5d. Layer 2: Tailored 4-Button Taupe-Grey Vest (#6b5d52) — strictly +7.5mm in front of shirt!
    v_cols, v_rows = 17, 14
    v_grid = []
    for r in range(v_rows):
        tv = r / (v_rows - 1)
        row_v = []
        for c in range(v_cols):
            tu = (c / (v_cols - 1)) * 2.0 - 1.0
            half_w = 0.112 * (1.0 - 0.05 * math.sin(tv * math.pi))
            vx = tu * half_w
            # Deep clean V-neck at top center (Z=1.288 at center -> 1.428 at shoulders)
            vneck_drop = 0.140 * (1.0 - min(1.0, abs(tu) / 0.62)) ** 1.12
            top_z = 1.428 - vneck_drop
            # Classic double-pointed waistcoat hem: center notch up to 0.986, points down to 0.948 at |tu|~0.35
            if abs(tu) < 0.35:
                bot_z = 0.986 - 0.038 * (abs(tu) / 0.35)
            else:
                bot_z = 0.948 + 0.024 * ((abs(tu) - 0.35) / 0.65)
            vz = bot_z + (top_z - bot_z) * tv
            # Strict 7.5mm forward clearance over shirt -> 0% Z-fighting guaranteed!
            vy = torso_front_y(vx, vz) - 0.0075
            v = bm.verts.new((vx, vy, vz))
            assign_torso_weights(v, vz)
            row_v.append(v)
        v_grid.append(row_v)
    for r in range(v_rows - 1):
        for c in range(v_cols - 1):
            make_quad(v_grid[r][c], v_grid[r][c + 1], v_grid[r + 1][c + 1], v_grid[r + 1][c], vest_idx)

    # 4 crisp dark waistcoat buttons down the center front placket
    for bz in (1.252, 1.182, 1.112, 1.042):
        by = torso_front_y(0.0, bz) - 0.0110
        ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.0052)
        b_verts = ret["verts"]
        for bv in b_verts:
            bv.co = Vector((bv.co.x, bv.co.y * 0.42 + by, bv.co.z + bz))
            assign_torso_weights(bv, bz)
        for bf in set(f for bv in b_verts for f in bv.link_faces):
            bf.material_index = btn_idx
            bf.smooth = True
            new_faces.append(bf)

    # 5e. Turned-up coat sleeve cuffs + peeking off-white shirt cuffs at both wrists
    for sign, vg_arm in ((+1.0, vg_lfore), (-1.0, vg_rfore)):
        wrist_pts = [
            v.co for v in mesh.vertices
            if 0.885 <= v.co.z <= 0.945 and (v.co.x * sign) > 0.205
        ]
        if not wrist_pts:
            continue
        wcx = sum(p.x for p in wrist_pts) / len(wrist_pts)
        wcy = sum(p.y for p in wrist_pts) / len(wrist_pts)
        wcz = 0.905

        cuff_seg = 16
        cuff_rings = []
        for rz, rad in ((wcz - 0.018, 0.043), (wcz + 0.042, 0.046), (wcz + 0.042, 0.038), (wcz - 0.018, 0.036)):
            ring = []
            for s in range(cuff_seg):
                ang = 2.0 * math.pi * s / cuff_seg
                vx = wcx + rad * math.cos(ang)
                vy = wcy + rad * math.sin(ang)
                vv = bm.verts.new((vx, vy, rz))
                if deform_layer is not None and vg_arm >= 0:
                    vv[deform_layer][vg_arm] = 1.0
                ring.append(vv)
            cuff_rings.append(ring)
        for r_i in range(3):
            for s in range(cuff_seg):
                sn = (s + 1) % cuff_seg
                make_quad(cuff_rings[r_i][s], cuff_rings[r_i][sn], cuff_rings[r_i + 1][sn], cuff_rings[r_i + 1][s], wool_idx)

        sh_cuff_rings = []
        for rz, rad in ((wcz - 0.032, 0.034), (wcz - 0.012, 0.035)):
            ring = []
            for s in range(cuff_seg):
                ang = 2.0 * math.pi * s / cuff_seg
                vv = bm.verts.new((wcx + rad * math.cos(ang), wcy + rad * math.sin(ang), rz))
                if deform_layer is not None and vg_arm >= 0:
                    vv[deform_layer][vg_arm] = 1.0
                ring.append(vv)
            sh_cuff_rings.append(ring)
        for s in range(cuff_seg):
            sn = (s + 1) % cuff_seg
            make_quad(sh_cuff_rings[0][s], sh_cuff_rings[0][sn], sh_cuff_rings[1][sn], sh_cuff_rings[1][s], shirt_idx)

    bmesh.ops.recalc_face_normals(bm, faces=new_faces)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    print("Built clean non-clipping layered torso (skin backing, shirt, 4-button vest, standing collar, cuffs).")


# ---------------------------------------------------------------------------
# 6. Exact Reference Palette Material & Clean Face/Eye Texture Remapping
# ---------------------------------------------------------------------------
def make_recolored_weave_image(src_img: bpy.types.Image, name: str, target_hex: str) -> bpy.types.Image:
    w, h = src_img.size
    new_img = bpy.data.images.new(name=name, width=w, height=h, alpha=True)
    new_img.colorspace_settings.name = "sRGB"
    tr, tg, tb = hex_to_srgb(target_hex)

    src_px = list(src_img.pixels)
    n_pix = w * h
    out_px = [0.0] * len(src_px)
    lum_sum = 0.0
    for i in range(0, len(src_px), 4):
        lum_sum += 0.2126 * src_px[i] + 0.7152 * src_px[i + 1] + 0.0722 * src_px[i + 2]
    avg_lum = max(0.05, lum_sum / max(1, n_pix))

    for i in range(0, len(src_px), 4):
        lum = 0.2126 * src_px[i] + 0.7152 * src_px[i + 1] + 0.0722 * src_px[i + 2]
        weave = max(0.78, min(1.22, 1.0 + 0.50 * ((lum / avg_lum) - 1.0)))
        out_px[i] = min(1.0, tr * weave)
        out_px[i + 1] = min(1.0, tg * weave)
        out_px[i + 2] = min(1.0, tb * weave)
        out_px[i + 3] = src_px[i + 3]

    new_img.pixels.foreach_set(out_px)
    new_img.pack()
    return new_img


def remap_all_reference_materials(
    body_obj: bpy.types.Object,
    head_obj: bpy.types.Object,
    eyebrow_verts: set[int],
) -> None:
    """Align EVERY material & packed texture strictly to the 02_turnaround_heads.png swatch:
      - Coat: #2b2e33 (facing #22252a)
      - Pants: #232529
      - Boots: #3e312b
      - Skin (face + hands/neck): clean smooth #e2d4cc (ZERO cheek grid or red blush!)
      - Brows/lashes: crisp dark #17191d
      - Eyes: deep moody dark charcoal-slate iris + crisp white catchlight & sclera
    """
    # 6a. Coat wool & facing
    src_atlas = bpy.data.images.get("Wardrobe_Slate_Wool_Atlas")
    if src_atlas is not None:
        wool_img = make_recolored_weave_image(src_atlas, "Wardrobe_Charcoal_Wool_Atlas", PALETTE["coat"])
        facing_img = make_recolored_weave_image(src_atlas, "Wardrobe_Charcoal_Facing_Atlas", PALETTE["coat_facing"])

        for mat_name, replacement_img, fallback_hex in (
            ("Wardrobe_Wool", wool_img, PALETTE["coat"]),
            ("Wardrobe_Facing", facing_img, PALETTE["coat_facing"]),
        ):
            mat = bpy.data.materials.get(mat_name)
            if mat and mat.node_tree:
                for node in mat.node_tree.nodes:
                    if node.type == "TEX_IMAGE" and node.image == src_atlas:
                        node.image = replacement_img
                    elif node.type == "BSDF_PRINCIPLED":
                        rough = node.inputs.get("Roughness")
                        if rough and not rough.is_linked:
                            rough.default_value = 0.85
            elif mat:
                r, g, b = hex_to_linear_rgb(fallback_hex)
                mat.diffuse_color = (r, g, b, 1.0)

    # 6a2. Assign crisp dark #17191d material to 3D eyebrow polygons on detective_body
    brow_mat = make_solid_mat("Detective_Opening_Brows", PALETTE["hair"], roughness=0.72, specular=0.15)
    body_mesh = body_obj.data
    brow_slot = len(body_mesh.materials)
    body_mesh.materials.append(brow_mat)
    for poly in body_mesh.polygons:
        if any(vi in eyebrow_verts for vi in poly.vertices):
            poly.material_index = brow_slot

    # 6b. Body atlas (detective-albedo): pants -> #232529, boots -> #3e312b, sleeves -> #2b2e33, hands -> #e2d4cc
    det_mat = bpy.data.materials.get("detective_toon")
    src_albedo = bpy.data.images.get("detective-albedo")
    if det_mat and src_albedo:
        w, h = src_albedo.size
        new_albedo = bpy.data.images.new(name="detective_opening_albedo", width=w, height=h, alpha=True)
        new_albedo.colorspace_settings.name = "sRGB"
        px = list(src_albedo.pixels)

        uv_layer = body_mesh.uv_layers.active
        mat_names = [m.name if m else "" for m in body_mesh.materials]
        det_mat_idx = mat_names.index("detective_toon") if "detective_toon" in mat_names else 0

        region_mask = bytearray(w * h)
        if uv_layer is not None:
            for poly in body_mesh.polygons:
                if poly.material_index != det_mat_idx:
                    continue
                zs = [body_mesh.vertices[vi].co.z for vi in poly.vertices]
                xs = [abs(body_mesh.vertices[vi].co.x) for vi in poly.vertices]
                cz = sum(zs) / len(zs)
                cx = sum(xs) / len(xs)

                tag = 0
                if cz < 0.255:
                    tag = 1  # boots
                elif cz <= 1.02 and cx < 0.195:
                    tag = 2  # pants
                elif cz < 0.895 and cx >= 0.195:
                    tag = 4  # hands skin
                elif 0.895 <= cz <= 1.44 and cx >= 0.170:
                    tag = 3  # coat sleeves

                if tag == 0:
                    continue
                uvs = [uv_layer.data[li].uv for li in poly.loop_indices]
                u_min = max(0, int(min(u.x for u in uvs) * w) - 2)
                u_max = min(w - 1, int(max(u.x for u in uvs) * w) + 2)
                v_min = max(0, int(min(u.y for u in uvs) * h) - 2)
                v_max = min(h - 1, int(max(u.y for u in uvs) * h) + 2)
                for py_i in range(v_min, v_max + 1):
                    row = py_i * w
                    for px_i in range(u_min, u_max + 1):
                        if region_mask[row + px_i] == 0:
                            region_mask[row + px_i] = tag

        pal_srgb = {
            1: hex_to_srgb(PALETTE["boots"]),
            2: hex_to_srgb(PALETTE["pants"]),
            3: hex_to_srgb(PALETTE["coat"]),
            4: hex_to_srgb(PALETTE["skin"]),
        }
        for idx_p in range(w * h):
            tag = region_mask[idx_p]
            if tag == 0:
                continue
            i = idx_p * 4
            r0, g0, b0 = px[i], px[i + 1], px[i + 2]
            lum = 0.2126 * r0 + 0.7152 * g0 + 0.0722 * b0
            tr, tg, tb = pal_srgb[tag]
            if tag == 4:
                shade = max(0.88, min(1.04, 0.90 + 0.16 * lum))
                px[i] = min(1.0, tr * shade)
                px[i + 1] = min(1.0, tg * shade)
                px[i + 2] = min(1.0, tb * shade)
            elif tag == 1:
                shade = max(0.55, min(1.30, 0.58 + lum * 1.45))
                px[i] = min(1.0, tr * shade)
                px[i + 1] = min(1.0, tg * shade)
                px[i + 2] = min(1.0, tb * shade)
            else:
                shade = max(0.72, min(1.25, 0.76 + lum * 0.95))
                px[i] = min(1.0, tr * shade)
                px[i + 1] = min(1.0, tg * shade)
                px[i + 2] = min(1.0, tb * shade)

        new_albedo.pixels.foreach_set(px)
        new_albedo.pack()
        if det_mat.node_tree:
            for node in det_mat.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image == src_albedo:
                    node.image = new_albedo

    # 6c. Face texture (detective_face): CLEAN smooth #e2d4cc cool ivory-warm-grey skin!
    #     ZERO polygon-bbox UV darkening (eliminates cheek grid artifact 100%) and ZERO cheek redness!
    skin_mat = bpy.data.materials.get("Detective_MPFB_Skin")
    src_face = bpy.data.images.get("detective_face")
    if skin_mat and src_face:
        w, h = src_face.size
        new_face = bpy.data.images.new(name="detective_opening_face", width=w, height=h, alpha=True)
        new_face.colorspace_settings.name = "sRGB"
        px = list(src_face.pixels)

        base_r, base_g, base_b = px[0], px[1], px[2]
        base_lum = max(0.1, 0.2126 * base_r + 0.7152 * base_g + 0.0722 * base_b)
        tr, tg, tb = hex_to_srgb(PALETTE["skin"])
        hr, hg, hb = hex_to_srgb(PALETTE["hair"])

        for idx_p in range(w * h):
            i = idx_p * 4
            r0, g0, b0 = px[i], px[i + 1], px[i + 2]
            lum = 0.2126 * r0 + 0.7152 * g0 + 0.0722 * b0

            if lum < base_lum * 0.68:
                # Crisp dark brows & upper eyelash line matching hair #17191d
                t_dark = max(0.0, min(1.0, lum / (base_lum * 0.68)))
                w_hair = (1.0 - t_dark) ** 0.75
                px[i] = hr * w_hair + tr * (1.0 - w_hair)
                px[i + 1] = hg * w_hair + tg * (1.0 - w_hair)
                px[i + 2] = hb * w_hair + tb * (1.0 - w_hair)
            else:
                # Smooth, clean #e2d4cc skin: gently keep only subtle nose/lip luminance contour,
                # stripping all peach cheek blush and keeping zero grid artifacts!
                rel = 1.0 + 0.45 * ((lum / base_lum) - 1.0)
                rel = max(0.84, min(1.04, rel))
                # Very subtle lip tint only where pixel is noticeably darker/warmer than base skin
                lip_strength = max(0.0, min(1.0, (base_lum - lum) / (base_lum * 0.16))) * max(
                    0.0, (r0 - g0) - (base_r - base_g)
                )
                px[i] = max(0.0, min(1.0, tr * rel + lip_strength * 0.18))
                px[i + 1] = max(0.0, min(1.0, tg * rel - lip_strength * 0.12))
                px[i + 2] = max(0.0, min(1.0, tb * rel - lip_strength * 0.10))

        new_face.pixels.foreach_set(px)
        new_face.pack()
        if skin_mat.node_tree:
            for node in skin_mat.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image == src_face:
                    node.image = new_face
                elif node.type == "BSDF_PRINCIPLED":
                    rough = node.inputs.get("Roughness")
                    if rough and not rough.is_linked:
                        rough.default_value = 0.72
                    spec = node.inputs.get("Specular IOR Level")
                    if spec and not spec.is_linked:
                        spec.default_value = 0.15

    # 6d. Eye texture (detective_eye): refine iris to deep moody dark charcoal-slate with bright sclera
    eye_mat = bpy.data.materials.get("Detective_Eye")
    src_eye = bpy.data.images.get("detective_eye")
    if eye_mat and src_eye:
        w, h = src_eye.size
        new_eye = bpy.data.images.new(name="detective_opening_eye", width=w, height=h, alpha=True)
        new_eye.colorspace_settings.name = "sRGB"
        epx = list(src_eye.pixels)
        for idx_p in range(w * h):
            i = idx_p * 4
            r0, g0, b0 = epx[i], epx[i + 1], epx[i + 2]
            lum = 0.2126 * r0 + 0.7152 * g0 + 0.0722 * b0
            if lum > 0.72:
                # Crisp clean sclera / catchlight
                epx[i] = min(1.0, r0 * 1.03)
                epx[i + 1] = min(1.0, g0 * 1.03)
                epx[i + 2] = min(1.0, b0 * 1.03)
            elif lum > 0.06:
                # Deep moody dark charcoal-brown/slate iris matching 02_turnaround_heads.png
                epx[i] = lum * 0.72
                epx[i + 1] = lum * 0.66
                epx[i + 2] = lum * 0.74
        new_eye.pixels.foreach_set(epx)
        new_eye.pack()
        if eye_mat.node_tree:
            for node in eye_mat.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image == src_eye:
                    node.image = new_eye

    print("Aligned all materials & textures cleanly to reference swatch (zero cheek grid, crisp eyes/brows).")


# ---------------------------------------------------------------------------
# 7. Lush Full-Volume 3-Layer Tousled Black Hair (#17191d) — Zero Scalp Gaps!
# ---------------------------------------------------------------------------
def catmull_rom_chain(ctrl_pts: list[Vector], samples_per_seg: int = 5) -> list[Vector]:
    n = len(ctrl_pts)
    if n < 2:
        return list(ctrl_pts)
    ext = [ctrl_pts[0] * 2.0 - ctrl_pts[1]] + list(ctrl_pts) + [ctrl_pts[-1] * 2.0 - ctrl_pts[-2]]
    out: list[Vector] = []
    for i in range(n - 1):
        p0, p1, p2, p3 = ext[i], ext[i + 1], ext[i + 2], ext[i + 3]
        steps = samples_per_seg if i < n - 2 else samples_per_seg + 1
        for s in range(steps):
            t = s / samples_per_seg
            t2 = t * t
            t3 = t2 * t
            pt = 0.5 * (
                (2.0 * p1)
                + (-p0 + p2) * t
                + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
                + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
            )
            out.append(pt)
    return out


def add_smooth_hair_strand(
    bm: bmesh.types.BMesh,
    ctrl_pts: list[Vector],
    base_width: float,
    base_thick: float,
    head_center: Vector,
    samples_per_seg: int = 5,
    roll_deg: float = 0.0,
) -> None:
    """Create a lush, smoothly subdivided lenticular hair lock along a Catmull-Rom
    curve with full body through the mid-length and clean tapered anime tip."""
    pts = catmull_rom_chain(ctrl_pts, samples_per_seg=samples_per_seg)
    n = len(pts)
    if n < 3:
        return

    roll_rad = math.radians(roll_deg)
    rings = []
    prev_side = None

    for i in range(n):
        u = i / (n - 1)
        p = pts[i]
        if i == 0:
            tangent = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            tangent = (pts[-1] - pts[-2]).normalized()
        else:
            tangent = (pts[i + 1] - pts[i - 1]).normalized()

        radial = p - head_center
        if radial.length < 1e-5:
            radial = Vector((0.0, 0.0, 1.0))
        out_n = radial - tangent * radial.dot(tangent)
        if out_n.length < 1e-5:
            out_n = Vector((0.0, 0.0, 1.0)) - tangent * tangent.z
        out_n.normalize()

        side = tangent.cross(out_n)
        if side.length < 1e-5:
            side = Vector((1.0, 0.0, 0.0))
        else:
            side.normalize()
        if prev_side is not None and side.dot(prev_side) < 0:
            side = -side
        prev_side = side

        if abs(roll_rad) > 1e-4:
            ang = roll_rad * u
            ca, sa = math.cos(ang), math.sin(ang)
            new_side = side * ca + out_n * sa
            new_out = -side * sa + out_n * ca
            side, out_n = new_side, new_out

        # Lush full width through root & mid-shaft (0..0.42), then smooth tapered point
        if u < 0.12:
            w_scale = 0.88 + 0.12 * (u / 0.12)
        elif u < 0.42:
            w_scale = 1.0
        else:
            t_tip = (u - 0.42) / 0.58
            w_scale = max(0.0, 1.0 - (t_tip ** 1.55))

        w = base_width * w_scale
        th = base_thick * (w_scale ** 0.82)

        if i == n - 1 or w < 0.0006:
            rings.append([bm.verts.new(p)])
        else:
            profile = [
                (-1.00, 0.00),
                (-0.68, 0.65),
                (-0.26, 0.98),
                (0.26, 0.98),
                (0.68, 0.65),
                (1.00, 0.00),
                (0.45, -0.45),
                (-0.45, -0.45),
            ]
            ring = [bm.verts.new(p + side * (px_o * w) + out_n * (py_o * th)) for px_o, py_o in profile]
            rings.append(ring)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        if len(r0) == 8 and len(r1) == 8:
            for k in range(8):
                kn = (k + 1) % 8
                try:
                    f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
                    f.smooth = True
                except ValueError:
                    pass
        elif len(r0) == 8 and len(r1) == 1:
            tip = r1[0]
            for k in range(8):
                kn = (k + 1) % 8
                try:
                    f = bm.faces.new((r0[k], r0[kn], tip))
                    f.smooth = True
                except ValueError:
                    pass


def build_layered_smooth_hair(
    arm_obj: bpy.types.Object, head_obj: bpy.types.Object
) -> bpy.types.Object:
    """Build lush, full-volume 3-layer tousled black hair matching all 4 head close-ups
    in 02_turnaround_heads.png:
      - Layer 1: Full sculpted crown, temple & occiput volume cap (covers forehead down
                 to Z=1.655 so NO high forehead or bald scalp gap can ever show!)
      - Layer 2: Dense wide overlapping parted bangs draped cleanly OUTSIDE the forehead
                 (Y ~ -0.172..-0.184) right down to the eyebrows & upper glasses rim,
                 plus full temple curtains & sideburns framing cheeks & ears
      - Layer 3: Full crown, side, occiput & nape volume locks + signature messy flicks
    """
    hvs = [v.co for v in head_obj.data.vertices]
    hcx = 0.5 * (min(v.x for v in hvs) + max(v.x for v in hvs))
    hcz_top = max(v.z for v in hvs)
    head_center = Vector((hcx, -0.062, 1.638))

    bm = bmesh.new()

    # Layer 1: Lush sculpted inner hair volume shell covering crown, temples, and full occiput
    # Forehead front of skull is at Y ~ -0.168, Z ~ 1.65..1.70, head top at Z ~ 1.729.
    cap_center = Vector((hcx, -0.056, 1.664))
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
    cap_del = []
    for v in bm.verts:
        p = v.co.copy()
        # Generous crown & rounded occiput volume matching 02_turnaround_heads.png
        rx = 0.097
        ry = 0.120 if p.y > 0 else 0.114
        rz = 0.102 if p.z > 0 else 0.098
        px = cap_center.x + p.x * rx
        py = cap_center.y + p.y * ry
        pz = cap_center.z + p.z * rz
        # Cut ONLY the lower face window (below Z=1.654 in front of face) while keeping
        # full forehead hairline, full temples, and full nape down to Z=1.540!
        if py < -0.105 and pz < 1.654 and abs(px - hcx) < 0.068:
            cap_del.append(v)
        elif py < -0.062 and pz < 1.592 and abs(px - hcx) < 0.078:
            cap_del.append(v)
        elif pz < 1.544:
            cap_del.append(v)
        else:
            # Subtle organic hair-clump waviness on the base volume
            wave = (
                0.0045 * math.sin(p.x * 8.0 + p.y * 6.0)
                + 0.0035 * math.cos(p.z * 7.0 - p.x * 5.0)
                + 0.004 * max(0.0, p.z)
            )
            v.co = Vector((px, py, pz)) + p.normalized() * wave
    bmesh.ops.delete(bm, geom=cap_del, context="VERTS")
    for f in bm.faces:
        f.smooth = True

    # Anchor helper H(dx, dy, dz) relative to (hcx, -0.058, 1.645)
    # Note: Forehead skin front is at dy = -0.110 (Y = -0.168); eyebrows at dz = +0.003 (Z = 1.648);
    #       upper glasses rim at dz = -0.001 (Z = 1.644), Y = -0.178 (dy = -0.120).
    def H(dx: float, dy: float, dz: float) -> Vector:
        return Vector((hcx + dx, -0.058 + dy, 1.645 + dz))

    # Layer 2 & Layer 3 Strands: (ctrl_pts, base_width, base_thick, roll_deg)
    strands: list[tuple[list[Vector], float, float, float]] = [
        # =====================================================================
        # A. DENSE LAYERED FRONT BANGS (draping cleanly OUTSIDE forehead Y=-0.168
        #    down to Z=1.630..1.645, grazing eyebrows & upper glasses rim!)
        # =====================================================================
        # Inner-left parted bang draping right to brow / upper-left glasses rim
        ([H(-0.006, -0.032, 0.108), H(0.004, -0.095, 0.088), H(0.014, -0.122, 0.026), H(0.008, -0.118, -0.020)],
         0.022, 0.010, 8.0),
        # Inner-right parted bang draping right to brow / upper-right glasses rim
        ([H(-0.014, -0.032, 0.108), H(-0.022, -0.095, 0.086), H(-0.020, -0.122, 0.024), H(-0.012, -0.118, -0.022)],
         0.022, 0.010, -8.0),
        # Center-bridge fine wispy lock grazing glasses bridge
        ([H(-0.002, -0.038, 0.110), H(-0.004, -0.102, 0.084), H(-0.002, -0.126, 0.024), H(0.003, -0.122, -0.018)],
         0.013, 0.006, 12.0),
        # Mid-left full bang covering left forehead down to brow/rim
        ([H(0.006, -0.026, 0.106), H(0.026, -0.088, 0.084), H(0.040, -0.116, 0.024), H(0.032, -0.114, -0.018)],
         0.026, 0.011, 12.0),
        # Mid-right full bang covering right forehead down to brow/rim
        ([H(-0.020, -0.026, 0.106), H(-0.038, -0.088, 0.082), H(-0.048, -0.114, 0.022), H(-0.040, -0.112, -0.020)],
         0.026, 0.011, -12.0),
        # Outer-left brow-sweeping bang (closes left forehead corner completely)
        ([H(0.024, -0.018, 0.102), H(0.052, -0.074, 0.076), H(0.068, -0.098, 0.022), H(0.058, -0.098, -0.018)],
         0.028, 0.013, 14.0),
        # Outer-right brow-sweeping bang (closes right forehead corner completely)
        ([H(-0.028, -0.018, 0.102), H(-0.056, -0.074, 0.076), H(-0.070, -0.098, 0.022), H(-0.060, -0.098, -0.018)],
         0.028, 0.013, -14.0),
        # Upper-layer airy front bangs (adds layered depth & messy texture over inner bangs)
        ([H(0.002, -0.030, 0.118), H(0.018, -0.098, 0.098), H(0.030, -0.128, 0.048), H(0.024, -0.128, 0.006)],
         0.017, 0.009, 16.0),
        ([H(-0.016, -0.030, 0.118), H(-0.032, -0.096, 0.096), H(-0.042, -0.126, 0.046), H(-0.034, -0.126, 0.004)],
         0.017, 0.009, -16.0),
        ([H(0.018, -0.022, 0.112), H(0.046, -0.080, 0.086), H(0.066, -0.106, 0.038), H(0.064, -0.106, -0.002)],
         0.018, 0.009, 10.0),
        ([H(-0.024, -0.022, 0.112), H(-0.052, -0.080, 0.086), H(-0.070, -0.106, 0.038), H(-0.068, -0.106, -0.002)],
         0.018, 0.009, -10.0),

        # =====================================================================
        # B. FULL TEMPLES, SIDEBURNS & EAR-FRAMING LOCKS (zero bald gap in 3/4 & side!)
        # =====================================================================
        # Left broad temple curtain (bridges forehead to ear seamlessly)
        ([H(0.042, -0.010, 0.092), H(0.076, -0.052, 0.056), H(0.086, -0.066, 0.006), H(0.076, -0.062, -0.046)],
         0.026, 0.013, 8.0),
        # Right broad temple curtain
        ([H(-0.044, -0.010, 0.092), H(-0.078, -0.052, 0.056), H(-0.088, -0.066, 0.006), H(-0.078, -0.062, -0.046)],
         0.026, 0.013, -8.0),
        # Left upper-ear & cheek sideburn lock
        ([H(0.056, -0.002, 0.064), H(0.084, -0.026, 0.026), H(0.084, -0.038, -0.020), H(0.070, -0.044, -0.062)],
         0.020, 0.010, 6.0),
        # Right upper-ear & cheek sideburn lock
        ([H(-0.058, -0.002, 0.064), H(-0.086, -0.026, 0.026), H(-0.086, -0.038, -0.020), H(-0.072, -0.044, -0.062)],
         0.020, 0.010, -6.0),
        # Left ear-top arch & behind-ear volume locks
        ([H(0.054, 0.014, 0.082), H(0.090, 0.016, 0.050), H(0.102, 0.020, 0.004), H(0.090, 0.016, -0.044)],
         0.026, 0.014, 0.0),
        ([H(0.058, 0.032, 0.058), H(0.092, 0.044, 0.020), H(0.094, 0.040, -0.028), H(0.076, 0.024, -0.076)],
         0.025, 0.013, 0.0),
        # Right ear-top arch & behind-ear volume locks
        ([H(-0.056, 0.014, 0.082), H(-0.092, 0.016, 0.050), H(-0.104, 0.020, 0.004), H(-0.092, 0.016, -0.044)],
         0.026, 0.014, 0.0),
        ([H(-0.060, 0.032, 0.058), H(-0.094, 0.044, 0.020), H(-0.096, 0.040, -0.028), H(-0.078, 0.024, -0.076)],
         0.025, 0.013, 0.0),

        # =====================================================================
        # C. FULL CROWN VOLUME & SIGNATURE TOUSLED OUTER FLICKS (02_turnaround_heads)
        # =====================================================================
        # Central crown lush overlapping arches (sleek rounded top, roots tucked cleanly)
        ([H(-0.010, -0.018, 0.098), H(0.004, 0.006, 0.122), H(0.024, 0.038, 0.124), H(0.042, 0.070, 0.108)],
         0.030, 0.011, 6.0),
        ([H(0.010, -0.018, 0.098), H(-0.008, 0.006, 0.120), H(-0.028, 0.038, 0.122), H(-0.046, 0.070, 0.106)],
         0.030, 0.011, -6.0),
        ([H(0.000, -0.024, 0.112), H(-0.008, -0.056, 0.124), H(-0.026, -0.088, 0.116), H(-0.046, -0.106, 0.092)],
         0.026, 0.013, -10.0),
        ([H(0.004, -0.024, 0.112), H(0.020, -0.056, 0.122), H(0.042, -0.086, 0.112), H(0.060, -0.102, 0.086)],
         0.026, 0.013, 10.0),
        # Upper-left lush layered silhouette locks + natural outward flicks
        ([H(0.018, -0.008, 0.108), H(0.054, -0.006, 0.120), H(0.092, 0.002, 0.108), H(0.116, 0.008, 0.082)],
         0.028, 0.014, 10.0),
        ([H(0.036, -0.004, 0.092), H(0.078, -0.006, 0.092), H(0.112, -0.004, 0.070), H(0.128, -0.006, 0.044)],
         0.022, 0.011, 12.0),
        ([H(0.052, 0.004, 0.068), H(0.092, 0.008, 0.056), H(0.118, 0.006, 0.026), H(0.126, 0.002, -0.004)],
         0.020, 0.010, 8.0),
        ([H(0.056, -0.014, 0.042), H(0.092, -0.018, 0.024), H(0.112, -0.018, -0.006), H(0.118, -0.016, -0.028)],
         0.016, 0.008, 6.0),
        # Upper-right lush layered silhouette locks + natural outward flicks
        ([H(-0.022, -0.008, 0.108), H(-0.058, -0.006, 0.120), H(-0.096, 0.002, 0.106), H(-0.120, 0.008, 0.080)],
         0.028, 0.014, -10.0),
        ([H(-0.038, -0.004, 0.092), H(-0.080, -0.006, 0.092), H(-0.114, -0.004, 0.068), H(-0.130, -0.006, 0.042)],
         0.022, 0.011, -12.0),
        ([H(-0.054, 0.004, 0.068), H(-0.094, 0.008, 0.056), H(-0.120, 0.006, 0.026), H(-0.128, 0.002, -0.004)],
         0.020, 0.010, -8.0),
        ([H(-0.058, -0.014, 0.042), H(-0.094, -0.018, 0.024), H(-0.114, -0.018, -0.006), H(-0.120, -0.016, -0.028)],
         0.016, 0.008, -6.0),
        # Signature messy top crown ahoge/tufts (matching 02_turnaround_heads top contour)
        ([H(0.000, -0.006, 0.116), H(0.014, -0.018, 0.140), H(0.036, -0.022, 0.146), H(0.056, -0.020, 0.134)],
         0.014, 0.007, 14.0),
        ([H(-0.014, 0.004, 0.116), H(-0.032, 0.018, 0.138), H(-0.054, 0.028, 0.140), H(-0.072, 0.032, 0.126)],
         0.014, 0.007, -14.0),

        # =====================================================================
        # D. FULL ROUNDED OCCIPUT (BACK OF HEAD) & FEATHERED NAPE WISPS
        # =====================================================================
        # Upper-back lush overlapping crown locks
        ([H(0.000, 0.024, 0.106), H(0.000, 0.076, 0.118), H(0.004, 0.118, 0.098), H(0.008, 0.138, 0.060)],
         0.034, 0.016, 0.0),
        ([H(0.032, 0.024, 0.100), H(0.062, 0.068, 0.106), H(0.086, 0.104, 0.082), H(0.098, 0.122, 0.044)],
         0.030, 0.015, 6.0),
        ([H(-0.032, 0.024, 0.100), H(-0.062, 0.068, 0.106), H(-0.086, 0.104, 0.082), H(-0.098, 0.122, 0.044)],
         0.030, 0.015, -6.0),
        # Mid-back dense occiput locks (gives full natural rounded profile)
        ([H(0.000, 0.060, 0.068), H(0.002, 0.114, 0.058), H(0.004, 0.136, 0.016), H(0.006, 0.128, -0.034)],
         0.036, 0.016, 0.0),
        ([H(0.038, 0.054, 0.062), H(0.070, 0.098, 0.046), H(0.090, 0.118, 0.004), H(0.086, 0.108, -0.044)],
         0.032, 0.015, 5.0),
        ([H(-0.038, 0.054, 0.062), H(-0.070, 0.098, 0.046), H(-0.090, 0.118, 0.004), H(-0.086, 0.108, -0.044)],
         0.032, 0.015, -5.0),
        ([H(0.066, 0.040, 0.046), H(0.098, 0.072, 0.024), H(0.110, 0.082, -0.018), H(0.100, 0.070, -0.058)],
         0.028, 0.013, 8.0),
        ([H(-0.066, 0.040, 0.046), H(-0.098, 0.072, 0.024), H(-0.110, 0.082, -0.018), H(-0.100, 0.070, -0.058)],
         0.028, 0.013, -8.0),
        # Outer tousled back flicks (visible in side & back close-ups)
        ([H(0.012, 0.048, 0.096), H(0.022, 0.104, 0.106), H(0.030, 0.142, 0.088), H(0.034, 0.158, 0.062)],
         0.018, 0.009, 10.0),
        ([H(-0.018, 0.050, 0.088), H(-0.032, 0.106, 0.090), H(-0.042, 0.142, 0.066), H(-0.046, 0.154, 0.036)],
         0.018, 0.009, -10.0),
        ([H(0.044, 0.048, 0.068), H(0.076, 0.094, 0.062), H(0.100, 0.124, 0.034), H(0.112, 0.134, 0.004)],
         0.016, 0.008, 12.0),
        ([H(-0.044, 0.048, 0.068), H(-0.076, 0.094, 0.062), H(-0.100, 0.124, 0.034), H(-0.112, 0.134, 0.004)],
         0.016, 0.008, -12.0),
        # Lower nape feathered locks meeting the standing collar
        ([H(0.000, 0.078, 0.012), H(0.002, 0.108, -0.024), H(0.004, 0.112, -0.064), H(0.004, 0.098, -0.100)],
         0.028, 0.013, 0.0),
        ([H(0.026, 0.072, 0.010), H(0.042, 0.102, -0.026), H(0.048, 0.104, -0.066), H(0.040, 0.088, -0.100)],
         0.024, 0.012, 4.0),
        ([H(-0.026, 0.072, 0.010), H(-0.042, 0.102, -0.026), H(-0.048, 0.104, -0.066), H(-0.040, 0.088, -0.100)],
         0.024, 0.012, -4.0),
        ([H(0.050, 0.058, 0.004), H(0.070, 0.080, -0.030), H(0.074, 0.076, -0.068), H(0.062, 0.060, -0.096)],
         0.020, 0.010, 6.0),
        ([H(-0.050, 0.058, 0.004), H(-0.070, 0.080, -0.030), H(-0.074, 0.076, -0.068), H(-0.062, 0.060, -0.096)],
         0.020, 0.010, -6.0),
        # Wispy nape flicks kicking lightly out above collar
        ([H(0.016, 0.078, -0.016), H(0.024, 0.100, -0.052), H(0.030, 0.106, -0.084), H(0.034, 0.110, -0.108)],
         0.014, 0.007, 8.0),
        ([H(-0.016, 0.078, -0.016), H(-0.024, 0.100, -0.052), H(-0.030, 0.106, -0.084), H(-0.034, 0.110, -0.108)],
         0.014, 0.007, -8.0),
    ]

    for pts, bw, bt, roll in strands:
        add_smooth_hair_strand(bm, pts, bw, bt, head_center, samples_per_seg=5, roll_deg=roll)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])

    hair_mesh = bpy.data.meshes.new("Detective_Opening_Hair_Mesh")
    bm.to_mesh(hair_mesh)
    bm.free()
    hair_mesh.uv_layers.new(name="UVMap")

    hair_obj = bpy.data.objects.new("Detective_Opening_Hair", hair_mesh)
    bpy.context.scene.collection.objects.link(hair_obj)
    hair_obj.parent = arm_obj

    vg = hair_obj.vertex_groups.new(name="mixamorig:Head")
    vg.add(list(range(len(hair_mesh.vertices))), 1.0, "REPLACE")
    mod = hair_obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm_obj

    mat = make_solid_mat(
        "Detective_Opening_Hair_Mat",
        PALETTE["hair"],
        roughness=0.62,
        metallic=0.0,
        specular=0.26,
    )
    hair_mesh.materials.append(mat)

    zs = [v.co.z for v in hair_mesh.vertices]
    print(
        f"Built Detective_Opening_Hair: {len(hair_mesh.vertices)} verts ({len(strands)} lush strands), "
        f"Z[{min(zs):.3f}, {max(zs):.3f}] (head top {hcz_top:.3f})"
    )
    return hair_obj


# ---------------------------------------------------------------------------
# 8. Ultra-Thin Dark Metal Round Glasses (weighted to mixamorig:Head)
# ---------------------------------------------------------------------------
def add_tube_along_points(
    bm: bmesh.types.BMesh,
    pts: list[Vector],
    radius: float,
    sides: int = 8,
    closed: bool = False,
) -> None:
    n = len(pts)
    if n < 2:
        return
    rings = []
    for i in range(n):
        p = pts[i]
        if closed:
            t = (pts[(i + 1) % n] - pts[(i - 1) % n]).normalized()
        elif i == 0:
            t = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            t = (pts[-1] - pts[-2]).normalized()
        else:
            t = (pts[i + 1] - pts[i - 1]).normalized()

        ref = Vector((0.0, 0.0, 1.0)) if abs(t.z) < 0.9 else Vector((1.0, 0.0, 0.0))
        u = t.cross(ref).normalized()
        v = t.cross(u).normalized()

        ring = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            offset = (u * math.cos(ang) + v * math.sin(ang)) * radius
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    seg_count = n if closed else n - 1
    for i in range(seg_count):
        r0 = rings[i]
        r1 = rings[(i + 1) % n]
        for s in range(sides):
            sn = (s + 1) % sides
            try:
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.smooth = True
            except ValueError:
                pass


def build_round_metal_glasses(
    arm_obj: bpy.types.Object,
    eye_l: bpy.types.Object,
    eye_r: bpy.types.Object,
    head_obj: bpy.types.Object,
) -> bpy.types.Object:
    def center_of(obj: bpy.types.Object) -> Vector:
        vs = [v.co for v in obj.data.vertices]
        return sum(vs, Vector((0.0, 0.0, 0.0))) / len(vs)

    el_c = center_of(eye_l)
    er_c = center_of(eye_r)
    mid = (el_c + er_c) * 0.5
    half_ipd = abs(el_c.x - er_c.x) * 0.5

    brow_ys = [
        v.co.y
        for v in head_obj.data.vertices
        if abs(v.co.x - mid.x) < 0.052 and abs(v.co.z - mid.z) < 0.020
    ]
    skin_front_y = min(brow_ys) if brow_ys else (min(el_c.y, er_c.y) - 0.024)

    front_y = skin_front_y - 0.0105
    rim_z = mid.z - 0.0005
    rim_r = min(0.0192, half_ipd - 0.0055)
    tube_r = 0.00130

    bm = bmesh.new()

    for sign in (+1.0, -1.0):
        cx = mid.x + sign * half_ipd
        rim_pts = []
        n_ring = 36
        for k in range(n_ring):
            ang = 2.0 * math.pi * k / n_ring
            px = cx + rim_r * math.cos(ang)
            pz = rim_z + rim_r * 0.96 * math.sin(ang)
            py = front_y + 0.0038 * ((px - mid.x) / 0.050) ** 2
            rim_pts.append(Vector((px, py, pz)))
        add_tube_along_points(bm, rim_pts, radius=tube_r, sides=8, closed=True)

        outer_x = cx + sign * (rim_r + 0.001)
        outer_y = front_y + 0.0038 * ((outer_x - mid.x) / 0.050) ** 2
        ear_x = mid.x + sign * 0.072
        temple_pts = [
            Vector((outer_x, outer_y, rim_z + 0.0025)),
            Vector((outer_x + sign * 0.008, outer_y + 0.006, rim_z + 0.0025)),
            Vector((ear_x, outer_y + 0.058, rim_z + 0.003)),
            Vector((ear_x + sign * 0.002, outer_y + 0.106, rim_z + 0.001)),
            Vector((ear_x - sign * 0.002, outer_y + 0.122, rim_z - 0.012)),
            Vector((ear_x - sign * 0.004, outer_y + 0.126, rim_z - 0.024)),
        ]
        add_tube_along_points(bm, temple_pts, radius=tube_r * 0.80, sides=6, closed=False)

    inner_x = half_ipd - rim_r
    bridge_pts = []
    for k in range(11):
        u = k / 10.0
        bx = (mid.x - inner_x) + 2.0 * inner_x * u
        arch = math.sin(math.pi * u)
        bz = rim_z + 0.0025 + 0.0042 * arch
        by = front_y - 0.0018 * arch
        bridge_pts.append(Vector((bx, by, bz)))
    add_tube_along_points(bm, bridge_pts, radius=tube_r * 0.88, sides=6, closed=False)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])

    glasses_mesh = bpy.data.meshes.new("Detective_Opening_Glasses_Mesh")
    bm.to_mesh(glasses_mesh)
    bm.free()
    glasses_mesh.uv_layers.new(name="UVMap")

    glasses_obj = bpy.data.objects.new("Detective_Opening_Glasses", glasses_mesh)
    bpy.context.scene.collection.objects.link(glasses_obj)
    glasses_obj.parent = arm_obj

    vg = glasses_obj.vertex_groups.new(name="mixamorig:Head")
    vg.add(list(range(len(glasses_mesh.vertices))), 1.0, "REPLACE")
    mod = glasses_obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm_obj

    mat = make_solid_mat(
        "Detective_Opening_Glasses_Mat",
        PALETTE["glasses"],
        roughness=0.22,
        metallic=0.88,
        specular=0.50,
    )
    glasses_mesh.materials.append(mat)
    print(f"Built Detective_Opening_Glasses: {len(glasses_mesh.vertices)} verts, IPD={2*half_ipd:.4f}m")
    return glasses_obj


# ---------------------------------------------------------------------------
# 9. Vertex Color channel ("Color" -> COLOR_0) for Toon Outline + Permanent AO
# ---------------------------------------------------------------------------
def ensure_color_attr(mesh: bpy.types.Mesh) -> bpy.types.ByteColorAttribute:
    for attr in list(mesh.color_attributes):
        mesh.color_attributes.remove(attr)
    attr = mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
    mesh.color_attributes.active_color = attr
    mesh.color_attributes.render_color_index = 0
    return attr


def write_vertex_colors(
    body_obj: bpy.types.Object,
    head_obj: bpy.types.Object,
    eye_l: bpy.types.Object,
    eye_r: bpy.types.Object,
    hair_obj: bpy.types.Object,
    glasses_obj: bpy.types.Object,
    eyebrow_verts: set[int],
) -> None:
    body_mesh = body_obj.data
    body_attr = ensure_color_attr(body_mesh)
    body_colors = [0.0] * (len(body_mesh.loops) * 4)
    for loop in body_mesh.loops:
        v = body_mesh.vertices[loop.vertex_index]
        x, y, z = v.co.x, v.co.y, v.co.z
        collar_ao = (
            smoothstep(1.37, 1.44, z)
            * smoothstep(1.56, 1.50, z)
            * (1.0 - smoothstep(0.055, 0.115, abs(x)))
        )
        armpit_ao = gaussian(z - 1.32, 0.065) * gaussian(abs(x) - 0.140, 0.045)
        occl = max(collar_ao, armpit_ao)
        r_ao = 1.0 - 0.45 * min(1.0, occl)
        g_outline = 0.0 if loop.vertex_index in eyebrow_verts else 1.0
        base = loop.index * 4
        body_colors[base] = r_ao
        body_colors[base + 1] = g_outline
        body_colors[base + 2] = 1.0
        body_colors[base + 3] = 1.0
    body_attr.data.foreach_set("color", body_colors)

    head_mesh = head_obj.data
    head_attr = ensure_color_attr(head_mesh)
    head_colors = [0.0] * (len(head_mesh.loops) * 4)
    hxs = [v.co.x for v in head_mesh.vertices]
    hcx = 0.5 * (min(hxs) + max(hxs))
    for loop in head_mesh.loops:
        v = head_mesh.vertices[loop.vertex_index]
        x, y, z = v.co.x, v.co.y, v.co.z
        adx = abs(x - hcx)
        neck_ao = smoothstep(1.535, 1.485, z)
        r_ao = 1.0 - 0.45 * neck_ao
        is_lips = adx < 0.028 and y < -0.132 and 1.530 <= z <= 1.565
        is_eye_region = 0.012 <= adx <= 0.048 and y < -0.128 and 1.595 <= z <= 1.640
        g_outline = 0.0 if (is_lips or is_eye_region) else 0.38
        base = loop.index * 4
        head_colors[base] = r_ao
        head_colors[base + 1] = g_outline
        head_colors[base + 2] = 1.0
        head_colors[base + 3] = 1.0
    head_attr.data.foreach_set("color", head_colors)

    for obj in (eye_l, eye_r, glasses_obj):
        m = obj.data
        attr = ensure_color_attr(m)
        cols = [1.0, 0.0, 1.0, 1.0] * len(m.loops)
        attr.data.foreach_set("color", cols)

    hair_mesh = hair_obj.data
    hair_attr = ensure_color_attr(hair_mesh)
    hair_colors = [0.0] * (len(hair_mesh.loops) * 4)
    for loop in hair_mesh.loops:
        v = hair_mesh.vertices[loop.vertex_index]
        nape_ao = smoothstep(1.60, 1.54, v.co.z)
        r_ao = 1.0 - 0.45 * nape_ao
        base = loop.index * 4
        hair_colors[base] = r_ao
        hair_colors[base + 1] = 1.0
        hair_colors[base + 2] = 1.0
        hair_colors[base + 3] = 1.0
    hair_attr.data.foreach_set("color", hair_colors)
    print("Wrote standard vertex color attribute 'Color' (R=AO, G=Outline, B=1.0) to all 6 meshes.")


# ---------------------------------------------------------------------------
# 10. Export GLB & Render 6-Panel Turnaround + Head Close-ups Comparison Sheet
# ---------------------------------------------------------------------------
def export_glb(arm_obj: bpy.types.Object, dst_path: str) -> None:
    arm_obj.data.pose_position = "POSE"
    bpy.context.view_layer.update()

    os.makedirs(os.path.dirname(os.path.abspath(dst_path)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=dst_path,
        export_format="GLB",
        export_normals=True,
        export_skins=True,
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_anim_single_armature=True,
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=True,
        export_image_format="AUTO",
    )
    print(f"Exported GLB to {dst_path} ({os.path.getsize(dst_path)} bytes)")


def disconnect_vcolor_for_preview() -> None:
    for mat in bpy.data.materials:
        if not mat.node_tree:
            continue
        nt = mat.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if not bsdf:
            continue
        base_in = bsdf.inputs.get("Base Color")
        if not base_in or not base_in.is_linked:
            continue
        src_node = base_in.links[0].from_node
        if src_node.type == "MIX" and src_node.blend_type == "MULTIPLY":
            reconnected = False
            for inp in src_node.inputs:
                if inp.type == "RGBA" and inp.is_linked and inp.links[0].from_node.type not in ("VERTEX_COLOR", "ATTRIBUTE"):
                    nt.links.new(inp.links[0].from_socket, base_in)
                    reconnected = True
                    break
            if not reconnected:
                for inp in src_node.inputs:
                    if inp.type == "RGBA" and not inp.is_linked:
                        base_in.default_value = tuple(inp.default_value)
                        break
                for lk in list(base_in.links):
                    nt.links.remove(lk)
        elif src_node.type in ("VERTEX_COLOR", "ATTRIBUTE"):
            for lk in list(base_in.links):
                nt.links.remove(lk)


def verify_and_render_preview(glb_path: str, preview_path: str | None) -> None:
    with open(glb_path, "rb") as f:
        magic, version, length = struct.unpack("<4sII", f.read(12))
        assert magic == b"glTF", f"Not a valid GLB: {magic}"
        chunk_len, chunk_type = struct.unpack("<II", f.read(8))
        gltf = json.loads(f.read(chunk_len).decode("utf-8"))

    skins = gltf.get("skins", [])
    anims = gltf.get("animations", [])
    meshes = gltf.get("meshes", [])
    bone_count = len(skins[0]["joints"]) if skins else 0
    anim_names = sorted(a.get("name", "") for a in anims)

    meshes_missing_color = []
    for m in meshes:
        for prim in m.get("primitives", []):
            if "COLOR_0" not in prim.get("attributes", {}):
                meshes_missing_color.append(m.get("name"))

    print("=== EXPORTED GLB VERIFICATION ===")
    print(f"  Skins: {len(skins)}, Bones: {bone_count}")
    print(f"  Animations ({len(anims)}): {anim_names}")
    print(f"  Meshes: {[m.get('name') for m in meshes]}")
    print(f"  Meshes missing COLOR_0: {meshes_missing_color}")

    assert bone_count == 52, f"Expected 52 bones, got {bone_count}"
    assert len(anims) == 13, f"Expected 13 animations, got {len(anims)}"
    assert not meshes_missing_color, f"Meshes missing COLOR_0: {meshes_missing_color}"

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)
    for obj in list(bpy.data.objects):
        if obj.type == "MESH" and obj.parent is None and obj.name.startswith("Icosphere"):
            bpy.data.objects.remove(obj, do_unlink=True)

    disconnect_vcolor_for_preview()

    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()

    all_zs = []
    for o in bpy.data.objects:
        if o.type == "MESH":
            for v in o.data.vertices:
                all_zs.append((o.matrix_world @ v.co).z)
    height = max(all_zs) - min(all_zs)
    print(f"  Rest-pose Z range: [{min(all_zs):.3f}, {max(all_zs):.3f}] -> height = {height:.3f}m")

    if not preview_path:
        return

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = False
    panel_w, panel_h = 540, 720
    scene.render.resolution_x = panel_w
    scene.render.resolution_y = panel_h
    scene.render.image_settings.file_format = "PNG"

    # Balanced neutral studio lighting (prevents blowing out #e2d4cc skin to pure white)
    scene.world = bpy.data.worlds.new("PreviewWorld")
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.20, 0.21, 0.23, 1.0)
        bg.inputs[1].default_value = 0.65

    key_data = bpy.data.lights.new("KeyLight", type="SUN")
    key_data.energy = 1.9
    key_light = bpy.data.objects.new("KeyLight", key_data)
    scene.collection.objects.link(key_light)
    key_light.rotation_euler = (math.radians(40), math.radians(15), math.radians(-30))

    fill_data = bpy.data.lights.new("FillLight", type="AREA")
    fill_data.energy = 65.0
    fill_data.size = 2.4
    fill_light = bpy.data.objects.new("FillLight", fill_data)
    scene.collection.objects.link(fill_light)
    fill_light.location = (1.8, -2.2, 1.6)
    fill_light.rotation_euler = (math.radians(72), 0.0, math.radians(38))

    rim_data = bpy.data.lights.new("RimLight", type="AREA")
    rim_data.energy = 120.0
    rim_data.size = 1.8
    rim_light = bpy.data.objects.new("RimLight", rim_data)
    scene.collection.objects.link(rim_light)
    rim_light.location = (-1.6, 2.0, 1.9)
    rim_light.rotation_euler = (math.radians(65), 0.0, math.radians(-140))

    cam_data = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam

    def aim_camera(loc: tuple[float, float, float], target: tuple[float, float, float], lens: float) -> None:
        cam_data.lens = lens
        cam.location = Vector(loc)
        direction = Vector(target) - cam.location
        cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # 6 shots: Top Row (Front, Side, Back full-body), Bottom Row (Front, 3/4, Side head close-up)
    shots = [
        ("full_front", (0.0, -3.55, 0.94), (0.0, 0.0, 0.90), 58.0),
        ("full_side",  (3.55, -0.08, 0.94), (0.0, -0.02, 0.90), 58.0),
        ("full_back",  (0.0, 3.55, 0.94), (0.0, 0.0, 0.90), 58.0),
        ("head_front", (0.0, -0.86, 1.64), (0.0, -0.06, 1.625), 80.0),
        ("head_34",    (0.46, -0.74, 1.64), (0.0, -0.06, 1.625), 80.0),
        ("head_side",  (0.88, -0.06, 1.64), (0.0, -0.06, 1.625), 80.0),
    ]

    imgs = []
    for tag, loc, tgt, lens in shots:
        tmp_path = f"/tmp/_detective_panel_{tag}.png"
        aim_camera(loc, tgt, lens)
        scene.render.filepath = tmp_path
        bpy.ops.render.render(write_still=True)
        imgs.append(bpy.data.images.load(tmp_path))

    out_w = panel_w * 3
    out_h = panel_h * 2
    comp = bpy.data.images.new("PreviewComposite6", width=out_w, height=out_h, alpha=True)
    px_list = [list(im.pixels) for im in imgs]
    out = [0.0] * (out_w * out_h * 4)
    row_stride = panel_w * 4
    out_stride = out_w * 4

    for y in range(panel_h):
        src_off = y * row_stride
        dst_bot = y * out_stride
        dst_top = (y + panel_h) * out_stride
        for col in range(3):
            c_off = col * row_stride
            out[dst_bot + c_off : dst_bot + c_off + row_stride] = px_list[3 + col][src_off : src_off + row_stride]
            out[dst_top + c_off : dst_top + c_off + row_stride] = px_list[col][src_off : src_off + row_stride]

    comp.pixels.foreach_set(out)
    os.makedirs(os.path.dirname(os.path.abspath(preview_path)), exist_ok=True)
    comp.filepath_raw = preview_path
    comp.file_format = "PNG"
    comp.save()
    print(f"Saved 6-panel Turnaround + Head Close-ups sheet to {preview_path} ({out_w}x{out_h})")


def main() -> None:
    args = parse_args()
    objs = load_source_glb(args.input)
    eyebrow_verts = remove_legacy_clutter(objs["body"])
    apply_stylized_proportions_and_aline_coat(
        objs["body"], objs["head"], objs["eye_l"], objs["eye_r"], eyebrow_verts
    )
    sculpt_refined_face_and_proxy_normals(objs["head"], objs["eye_l"], objs["eye_r"])
    build_standing_collar_and_outfit_details(objs["body"])
    remap_all_reference_materials(objs["body"], objs["head"], eyebrow_verts)
    hair_obj = build_layered_smooth_hair(objs["arm"], objs["head"])
    glasses_obj = build_round_metal_glasses(
        objs["arm"], objs["eye_l"], objs["eye_r"], objs["head"]
    )
    write_vertex_colors(
        objs["body"],
        objs["head"],
        objs["eye_l"],
        objs["eye_r"],
        hair_obj,
        glasses_obj,
        eyebrow_verts,
    )
    export_glb(objs["arm"], args.output)
    verify_and_render_preview(args.output, args.preview)


if __name__ == "__main__":
    main()
