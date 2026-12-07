#!/usr/bin/env python3
"""
Build the stylized Room 302 opening protagonist variant:
    assets/characters/heroes/detective_opening.glb

Derived reproducibly from assets/characters/heroes/detective.glb (untouched):
- Preserves all 52 Mixamo bones, skin weights, and all 13 animations.
- Proportions: ~1.78m height, lean ~7.1-head silhouette (0.89x-0.92x torso/waist/shoulder
  horizontal slimming, 0.94x head scale, elongated neck).
- Face: Sculpted lean inverted-triangle/diamond face on Detective_MPFB_Head
  (accentuated cheekbones, subtle hollow cheeks, tapered jawline & pointed chin,
  slim straight nose bridge) + baked Smoothed Spherical Proxy Normals for clean
  2-step cel-shading arcs without nose-wing shadow noise.
- Removes fedora hat, old hair/hidden head cap, satchel bag, crossbody strap & clasps
  without leaving holes.
- Adds stylized sculpted messy black hair clumps (Detective_Opening_Hair) and thin
  dark metal round-frame glasses (Detective_Opening_Glasses) weighted to mixamorig:Head.
- Raises coat collar into a crisp standing collar silhouette and darkens coat/pants
  materials to deep charcoal blue-black (#1b2028 / #12151b) using packed in-memory
  copies (no external textures overwritten).
- Writes standard vertex color attribute "Color" (COLOR_0) on all meshes:
    R = Permanent AO (0.55 collarbone/inner collar/armpits/under-chin, 1.0 elsewhere)
    G = Outline width weight (1.0 outer clothes/hair, 0.38 face contour, 0.0 eyes/lips/glasses)
    B = 1.0, A = 1.0

Usage:
    /home/spark/tools/blender --background --python-exit-code 1 \
        --python tools/character_pipeline/build_detective_opening.py -- \
        --input assets/characters/heroes/detective.glb \
        --output assets/characters/heroes/detective_opening.glb \
        --preview /tmp/detective_opening_preview.png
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
        default="/tmp/detective_opening_preview.png",
        help="Optional front+side preview PNG path",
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


# ---------------------------------------------------------------------------
# 1. Load source GLB cleanly
# ---------------------------------------------------------------------------
def load_source_glb(src_path: str) -> dict[str, bpy.types.Object]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src_path)

    # Remove stray bone-custom-shape Icosphere created by glTF importer
    for obj in list(bpy.data.objects):
        if obj.type == "MESH" and obj.parent is None and obj.name.startswith("Icosphere"):
            bpy.data.objects.remove(obj, do_unlink=True)

    arm = bpy.data.objects["detective_rig"]
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()

    # Keep all imported actions protected from garbage collection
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
# 2. Spatial island detection & removal of hat, old hair, satchel & strap
# ---------------------------------------------------------------------------
def build_spatial_islands(mesh: bpy.types.Mesh, quant: float = 0.0005) -> list[set[int]]:
    """Group vertices into connected components welding vertices within `quant` meters
    without modifying the mesh (preserving UVs, normals, and weights)."""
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
        key = (
            round(v.co.x / quant),
            round(v.co.y / quant),
            round(v.co.z / quant),
        )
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


def remove_hat_satchel_and_old_hair(body_obj: bpy.types.Object) -> set[int]:
    """Remove fedora hat, old hair, satchel bag, diagonal crossbody strap, strap buckle,
    and satchel metal clasps from detective_body without leaving holes.
    Returns surviving eyebrow/eyelash vertex indices."""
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
        cx = sum(xs) / len(xs)
        mats = set()
        for i in comp:
            mats.update(vert_mats[i])

        # Never delete coat or buttons
        if "Wardrobe_Wool" in mats or "Wardrobe_Facing" in mats or "Horn buttons" in mats:
            continue

        reason = None

        # 1. Fedora hat
        if max_z > 1.75 and (max_x - min_x) > 0.22:
            reason = "fedora_hat"

        # 2. Old hair main mass
        elif len(comp) > 1200 and min_z > 1.50 and max_z < 1.72:
            reason = "old_hair_main"

        # 3. Old hidden head/neck shell: keep neck/chest base below Z=1.525, delete upper scalp
        elif min_z < 1.35 and max_z > 1.68 and len(comp) > 300:
            upper = {i for i in comp if mesh.vertices[i].co.z > 1.525}
            verts_to_delete.update(upper)
            removed_summary.append((idx, "old_head_upper_cap", len(upper)))
            continue

        # 4. Stray hat/hair fragments above Z=1.635
        elif min_z > 1.635 and max_y > -0.14:
            reason = "stray_hat_or_hair"
        elif min_z > 1.645:
            reason = "stray_crown_fragment"

        # 5. Satchel bag on right hip (-X side)
        elif len(comp) > 400 and max_x < -0.12 and min_z > 0.75 and max_z < 1.06:
            reason = "satchel_bag"

        # 6. Crossbody satchel strap
        elif len(comp) > 350 and min_x < -0.15 and max_x > 0.10 and min_z > 0.98 and max_z < 1.49:
            reason = "satchel_strap"

        # 7. Satchel chest strap buckle
        elif (
            80 <= len(comp) <= 260
            and abs(cx) < 0.04
            and max_y < -0.155
            and min_z > 1.20
            and max_z < 1.28
        ):
            reason = "satchel_chest_buckle"

        # 8. Satchel attachment clasps / D-rings / rivets
        elif (
            len(comp) < 120
            and max_x < -0.135
            and min_x > -0.245
            and min_z > 0.935
            and max_z < 1.06
        ):
            reason = "satchel_clasp"

        if reason is not None:
            verts_to_delete.update(comp)
            removed_summary.append((idx, reason, len(comp)))

    print("Removed accessory/hair islands:")
    for item in removed_summary:
        print(f"  island[{item[0]:02d}] {item[1]}: {item[2]} verts")

    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    to_del = [bm.verts[i] for i in verts_to_delete if i < len(bm.verts)]
    bmesh.ops.delete(bm, geom=to_del, context="VERTS")
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

    eyebrow_verts = {
        v.index
        for v in mesh.vertices
        if v.co.z > 1.575 and v.co.y < -0.11
    }
    print(f"Post-removal detective_body verts: {len(mesh.vertices)}, eyebrow/lash verts: {len(eyebrow_verts)}")
    return eyebrow_verts


# ---------------------------------------------------------------------------
# 3. Stylized 7.1-head lean proportions
# ---------------------------------------------------------------------------
HEAD_PIVOT = Vector((-0.004, -0.065, 1.580))
HEAD_SCALE = 0.94
HEAD_Z_LIFT = 0.015


def transform_head_point(p: Vector) -> Vector:
    out = HEAD_PIVOT + (p - HEAD_PIVOT) * HEAD_SCALE
    out.z += HEAD_Z_LIFT
    return out


def apply_stylized_proportions(
    body_obj: bpy.types.Object,
    head_obj: bpy.types.Object,
    eye_l: bpy.types.Object,
    eye_r: bpy.types.Object,
    eyebrow_verts: set[int],
) -> None:
    """Apply lean 7.1-head proportions while preserving ~1.78m overall height and
    keeping all 52 Mixamo bone rest transforms intact so all 13 animations work cleanly."""
    body_cx = 0.0
    body_cy = -0.025

    for v in body_obj.data.vertices:
        if v.index in eyebrow_verts:
            v.co = transform_head_point(v.co)
            continue

        x, y, z = v.co.x, v.co.y, v.co.z

        if z < 0.20:
            sx, sy = 0.96, 0.96
        elif z < 0.96:
            t = smoothstep(0.20, 0.35, z)
            sx = 0.96 * (1.0 - t) + 0.915 * t
            sy = 0.96 * (1.0 - t) + 0.920 * t
        elif z < 1.56:
            t = smoothstep(0.96, 1.10, z)
            sx = 0.915 * (1.0 - t) + 0.890 * t
            sy = 0.920 * (1.0 - t) + 0.900 * t
        else:
            sx, sy = 0.92, 0.92

        dx = x - body_cx
        dy = y - body_cy

        if 0.68 < z < 1.46 and abs(dx) > 0.165:
            arm_blend = smoothstep(0.165, 0.225, abs(dx))
            scaled_x = body_cx + dx * sx
            shift_in = 0.017 * (1.0 if dx > 0 else -1.0)
            shifted_x = x - shift_in
            new_x = scaled_x * (1.0 - arm_blend) + shifted_x * arm_blend
            new_y = body_cy + dy * (sy * (1.0 - arm_blend) + 0.96 * arm_blend)
        else:
            new_x = body_cx + dx * sx
            new_y = body_cy + dy * sy

        new_z = z
        if z > 1.43 and abs(dx) < 0.085:
            neck_t = smoothstep(1.43, 1.525, z) * (1.0 - smoothstep(0.055, 0.085, abs(dx)))
            new_z += 0.012 * neck_t

        v.co = Vector((new_x, new_y, new_z))

    body_obj.data.update()

    for v in head_obj.data.vertices:
        p = v.co.copy()
        if p.z >= 1.505:
            v.co = transform_head_point(p)
        else:
            t = smoothstep(1.432, 1.505, p.z)
            p_head = transform_head_point(p)
            p_base = Vector((body_cx + (p.x - body_cx) * 0.89, body_cy + (p.y - body_cy) * 0.90, p.z))
            v.co = p_base.lerp(p_head, t)
    head_obj.data.update()

    for eye_obj in (eye_l, eye_r):
        for v in eye_obj.data.vertices:
            v.co = transform_head_point(v.co)
        eye_obj.data.update()


# ---------------------------------------------------------------------------
# 4. Sculpt angular inverted-triangle/diamond face + Smoothed Proxy Normals
# ---------------------------------------------------------------------------
def sculpt_angular_face_and_proxy_normals(head_obj: bpy.types.Object) -> None:
    """Sculpt Detective_MPFB_Head into a lean, angular inverted-triangle/diamond face
    and bake Smoothed Spherical Proxy Normals for crisp 2-step cel-shading."""
    mesh = head_obj.data
    xs = [v.co.x for v in mesh.vertices]
    hcx = 0.5 * (min(xs) + max(xs))

    for v in mesh.vertices:
        x, y, z = v.co.x, v.co.y, v.co.z
        dx = x - hcx
        adx = abs(dx)
        sign_x = 1.0 if dx >= 0.0 else -1.0

        # 1. Accentuate cheekbones
        cheekbone_w = (
            gaussian(z - 1.588, 0.015)
            * gaussian(adx - 0.048, 0.015)
            * smoothstep(-0.08, -0.135, y)
        )
        x += sign_x * 0.0040 * cheekbone_w
        y -= 0.0032 * cheekbone_w

        # 2. Subtle hollow cheeks below cheekbones
        hollow_w = (
            gaussian(z - 1.556, 0.017)
            * gaussian(adx - 0.042, 0.016)
            * smoothstep(-0.085, -0.135, y)
        )
        x -= sign_x * 0.0048 * hollow_w
        y += 0.0044 * hollow_w

        # 3. Taper jawline & narrow lower face into inverted triangle
        jaw_z_w = smoothstep(1.572, 1.525, z) * smoothstep(1.488, 1.512, z)
        jaw_front_w = smoothstep(-0.055, -0.110, y)
        jaw_taper = jaw_z_w * jaw_front_w
        x = hcx + (x - hcx) * (1.0 - 0.14 * jaw_taper)

        # 4. Sharpen & slightly elongate chin tip
        chin_w = (
            gaussian(z - 1.518, 0.014)
            * gaussian(adx, 0.018)
            * smoothstep(-0.125, -0.155, y)
        )
        z -= 0.0038 * chin_w
        y -= 0.0040 * chin_w

        # 5. Slim, straight, slightly taller nose bridge
        nose_w = (
            smoothstep(1.565, 1.578, z)
            * smoothstep(1.622, 1.608, z)
            * gaussian(adx, 0.010)
            * smoothstep(-0.155, -0.175, y)
        )
        x = hcx + (x - hcx) * (1.0 - 0.15 * nose_w)
        y -= 0.0035 * nose_w

        v.co = Vector((x, y, z))

    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()

    # Bake Smoothed Spherical Proxy Normals across the front face
    proxy_center = Vector((hcx, -0.072, 1.592))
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

        face_y = smoothstep(-0.065, -0.125, v.co.y)
        face_z = smoothstep(1.500, 1.530, v.co.z) * smoothstep(1.690, 1.645, v.co.z)
        face_x = 1.0 - smoothstep(0.058, 0.080, abs(v.co.x - hcx))
        blend = 0.76 * face_y * face_z * face_x

        blended = orig_n.lerp(proxy_n, blend)
        blended = blended.normalized() if blended.length > 1e-6 else orig_n
        custom_normals.append((blended.x, blended.y, blended.z))

    mesh.normals_split_custom_set_from_vertices(custom_normals)
    mesh.update()
    print(f"Sculpted Detective_MPFB_Head and baked {len(custom_normals)} smoothed spherical proxy normals.")


# ---------------------------------------------------------------------------
# 5. Standing coat collar + deep charcoal blue-black coat & pants materials
# ---------------------------------------------------------------------------
def build_standing_collar_geometry(body_obj: bpy.types.Object) -> None:
    """Pull up the existing coat collar/lapel neck ring AND add a tailored standing
    collar cuff seamlessly weighted to mixamorig:Spine2 / mixamorig:Neck."""
    mesh = body_obj.data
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

    # 5a. Lift existing coat collar vertices smoothly upward
    for vi in coat_verts:
        v = mesh.vertices[vi]
        x, y, z = v.co.x, v.co.y, v.co.z
        if z > 1.430 and abs(x) < 0.135:
            radial_w = 1.0 - smoothstep(0.068, 0.132, abs(x))
            height_w = smoothstep(1.430, 1.505, z)
            back_side_w = smoothstep(-0.115, -0.045, y)
            lift = (0.022 + 0.032 * back_side_w) * height_w * radial_w
            v.co.z += lift
            if z > 1.475:
                inward_w = smoothstep(1.475, 1.535, z) * radial_w
                v.co.x *= 1.0 - 0.10 * inward_w

    mesh.update()

    # 5b. Tailored double-sided standing collar cuff hugging the neck & coat shoulder seam
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.active
    deform_layer = bm.verts.layers.deform.active

    spine2_vg = body_obj.vertex_groups.find("mixamorig:Spine2")
    neck_vg = body_obj.vertex_groups.find("mixamorig:Neck")

    n_seg = 24
    n_rings = 5
    ang_max = math.radians(122.0)
    cx, cy = -0.003, -0.030

    shells = []
    for thickness in (0.0, 0.006):
        ring_verts = []
        for r in range(n_rings):
            t_h = r / (n_rings - 1)
            ring = []
            for s in range(n_seg):
                u = s / (n_seg - 1)
                ang = -ang_max + 2.0 * ang_max * u
                front_edge_t = abs(u - 0.5) * 2.0
                top_z = 1.552 - 0.034 * (front_edge_t ** 2.0)
                bot_z = 1.435 - 0.015 * (front_edge_t ** 2.0)
                z = bot_z + (top_z - bot_z) * t_h

                flare = 0.007 * (t_h ** 1.5) + 0.005 * (front_edge_t ** 2.0) * t_h
                rx = 0.062 + flare + thickness
                ry_back = 0.068 + flare + thickness
                ry_front = 0.078 + flare + thickness

                sx = math.sin(ang)
                cy_dir = math.cos(ang)
                ry = ry_back if cy_dir >= 0 else ry_front

                vx = cx + rx * sx
                vy = cy + ry * cy_dir
                v = bm.verts.new((vx, vy, z))

                if deform_layer is not None:
                    w_neck = 0.30 + 0.50 * t_h
                    w_spine2 = 1.0 - w_neck
                    if neck_vg >= 0:
                        v[deform_layer][neck_vg] = w_neck
                    if spine2_vg >= 0:
                        v[deform_layer][spine2_vg] = w_spine2
                ring.append(v)
            ring_verts.append(ring)
        shells.append(ring_verts)

    new_faces = []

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

    bmesh.ops.recalc_face_normals(bm, faces=new_faces)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    print("Raised coat collar and built tailored standing collar cuff.")


def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_linear_rgb(hex_str: str) -> tuple[float, float, float]:
    h = hex_str.lstrip("#")
    r = int(h[0:2], 16) / 255.0
    g = int(h[2:4], 16) / 255.0
    b = int(h[4:6], 16) / 255.0
    return (srgb_to_linear(r), srgb_to_linear(g), srgb_to_linear(b))


def make_charcoal_wool_image(src_img: bpy.types.Image, name: str, target_hex: str) -> bpy.types.Image:
    w, h = src_img.size
    new_img = bpy.data.images.new(name=name, width=w, height=h, alpha=True)
    new_img.colorspace_settings.name = "sRGB"

    hh = target_hex.lstrip("#")
    tr, tg, tb = int(hh[0:2], 16) / 255.0, int(hh[2:4], 16) / 255.0, int(hh[4:6], 16) / 255.0

    src_px = list(src_img.pixels)
    n_pix = w * h
    out_px = [0.0] * len(src_px)
    lum_sum = 0.0
    for i in range(0, len(src_px), 4):
        lum_sum += 0.2126 * src_px[i] + 0.7152 * src_px[i + 1] + 0.0722 * src_px[i + 2]
    avg_lum = max(0.05, lum_sum / max(1, n_pix))

    for i in range(0, len(src_px), 4):
        lum = 0.2126 * src_px[i] + 0.7152 * src_px[i + 1] + 0.0722 * src_px[i + 2]
        weave = max(0.68, min(1.32, 1.0 + 0.70 * ((lum / avg_lum) - 1.0)))
        out_px[i] = min(1.0, tr * weave)
        out_px[i + 1] = min(1.0, tg * weave)
        out_px[i + 2] = min(1.0, tb * weave)
        out_px[i + 3] = src_px[i + 3]

    new_img.pixels.foreach_set(out_px)
    new_img.pack()
    return new_img


def darken_coat_and_pants_materials(body_obj: bpy.types.Object) -> None:
    """Remap coat wool/facing textures to deep charcoal blue-black (#1b2028 / #12151b)
    and darken pants UV pixels in a packed copy of detective-albedo to #12151b."""
    src_atlas = bpy.data.images.get("Wardrobe_Slate_Wool_Atlas")
    if src_atlas is not None:
        wool_img = make_charcoal_wool_image(src_atlas, "Wardrobe_Charcoal_Wool_Atlas", "#1b2028")
        facing_img = make_charcoal_wool_image(src_atlas, "Wardrobe_Charcoal_Facing_Atlas", "#12151b")

        for mat_name, replacement_img, fallback_hex in (
            ("Wardrobe_Wool", wool_img, "#1b2028"),
            ("Wardrobe_Facing", facing_img, "#12151b"),
        ):
            mat = bpy.data.materials.get(mat_name)
            if mat and mat.node_tree:
                for node in mat.node_tree.nodes:
                    if node.type == "TEX_IMAGE" and node.image == src_atlas:
                        node.image = replacement_img
                    elif node.type == "BSDF_PRINCIPLED":
                        rough = node.inputs.get("Roughness")
                        if rough and not rough.is_linked:
                            rough.default_value = 0.86
            elif mat:
                r, g, b = hex_to_linear_rgb(fallback_hex)
                mat.diffuse_color = (r, g, b, 1.0)

    det_mat = bpy.data.materials.get("detective_toon")
    src_albedo = bpy.data.images.get("detective-albedo")
    if det_mat and src_albedo:
        w, h = src_albedo.size
        new_albedo = bpy.data.images.new(name="detective_opening_albedo", width=w, height=h, alpha=True)
        new_albedo.colorspace_settings.name = "sRGB"
        px = list(src_albedo.pixels)

        mesh = body_obj.data
        uv_layer = mesh.uv_layers.active
        mat_names = [m.name if m else "" for m in mesh.materials]
        det_mat_idx = mat_names.index("detective_toon") if "detective_toon" in mat_names else 0

        pants_mask = bytearray(w * h)
        if uv_layer is not None:
            for poly in mesh.polygons:
                if poly.material_index != det_mat_idx:
                    continue
                zs = [mesh.vertices[vi].co.z for vi in poly.vertices]
                xs = [abs(mesh.vertices[vi].co.x) for vi in poly.vertices]
                if min(zs) >= 0.175 and max(zs) <= 1.005 and max(xs) < 0.195:
                    uvs = [uv_layer.data[li].uv for li in poly.loop_indices]
                    u_min = max(0, int(min(u.x for u in uvs) * w) - 3)
                    u_max = min(w - 1, int(max(u.x for u in uvs) * w) + 3)
                    v_min = max(0, int(min(u.y for u in uvs) * h) - 3)
                    v_max = min(h - 1, int(max(u.y for u in uvs) * h) + 3)
                    for py in range(v_min, v_max + 1):
                        row = py * w
                        for px_x in range(u_min, u_max + 1):
                            pants_mask[row + px_x] = 1

        tr, tg, tb = 0x12 / 255.0, 0x15 / 255.0, 0x1B / 255.0
        for idx_p in range(w * h):
            if pants_mask[idx_p]:
                i = idx_p * 4
                lum = 0.2126 * px[i] + 0.7152 * px[i + 1] + 0.0722 * px[i + 2]
                weave = max(0.7, min(1.3, 0.8 + lum * 1.4))
                px[i] = min(1.0, tr * weave)
                px[i + 1] = min(1.0, tg * weave)
                px[i + 2] = min(1.0, tb * weave)

        new_albedo.pixels.foreach_set(px)
        new_albedo.pack()

        if det_mat.node_tree:
            for node in det_mat.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image == src_albedo:
                    node.image = new_albedo

    print("Darkened coat and pants materials to deep charcoal blue-black (#1b2028 / #12151b).")


# ---------------------------------------------------------------------------
# 6. Stylized Sculpted Messy Black Hair Clumps (weighted to mixamorig:Head)
# ---------------------------------------------------------------------------
def add_hair_clump_to_bmesh(
    bm: bmesh.types.BMesh,
    spine_pts: list[Vector],
    widths: list[float],
    thicknesses: list[float],
    head_center: Vector,
) -> None:
    """Build a sculpted polygonal hair lock with a crisp central ridge and tapered tip."""
    n = len(spine_pts)
    if n < 2:
        return

    rings = []
    prev_side = None
    for i in range(n):
        p = spine_pts[i]
        if i == 0:
            tangent = (spine_pts[1] - spine_pts[0]).normalized()
        elif i == n - 1:
            tangent = (spine_pts[-1] - spine_pts[-2]).normalized()
        else:
            tangent = (spine_pts[i + 1] - spine_pts[i - 1]).normalized()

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

        w = widths[i]
        th = thicknesses[i]

        if i == n - 1 and w <= 0.002:
            rings.append([bm.verts.new(p)])
        else:
            v0 = bm.verts.new(p - side * w)
            v1 = bm.verts.new(p - side * (w * 0.45) + out_n * (th * 0.85))
            v2 = bm.verts.new(p + out_n * (th * 1.15))
            v3 = bm.verts.new(p + side * (w * 0.45) + out_n * (th * 0.85))
            v4 = bm.verts.new(p + side * w)
            v5 = bm.verts.new(p - out_n * (th * 0.50))
            rings.append([v0, v1, v2, v3, v4, v5])

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        if len(r0) == 6 and len(r1) == 6:
            for k in range(6):
                kn = (k + 1) % 6
                try:
                    f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
                    f.smooth = True
                except ValueError:
                    pass
        elif len(r0) == 6 and len(r1) == 1:
            tip = r1[0]
            for k in range(6):
                kn = (k + 1) % 6
                try:
                    f = bm.faces.new((r0[k], r0[kn], tip))
                    f.smooth = True
                except ValueError:
                    pass

    if len(rings[0]) == 6:
        try:
            f = bm.faces.new(list(reversed(rings[0])))
            f.smooth = False
        except ValueError:
            pass


def build_stylized_messy_hair(
    arm_obj: bpy.types.Object, head_obj: bpy.types.Object
) -> bpy.types.Object:
    """Create cohesive stylized sculpted messy black hair clumps (European 2D indie
    animation silhouette: full tousled crown, sweeping layered bangs, framed temples,
    shaggy nape) bound 100% to mixamorig:Head."""
    hvs = [v.co for v in head_obj.data.vertices]
    hcx = 0.5 * (min(v.x for v in hvs) + max(v.x for v in hvs))
    hcz_top = max(v.z for v in hvs)
    head_center = Vector((hcx, -0.062, 1.622))

    bm = bmesh.new()

    # 6a. Sculpted full-coverage tousled base hair volume hugging cranium, temples & back
    cap_center = Vector((hcx, -0.060, 1.648))
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    cap_verts_to_del = []
    for v in bm.verts:
        p = v.co.copy()
        px = cap_center.x + p.x * 0.095
        py = cap_center.y + p.y * 0.112
        pz = cap_center.z + p.z * 0.098
        # Open only the front face window (eyes/nose/mouth/chin) while keeping temples & hairline full
        if py < -0.105 and pz < 1.662 and abs(px - hcx) < 0.068:
            cap_verts_to_del.append(v)
        elif py < -0.065 and pz < 1.575:
            cap_verts_to_del.append(v)
        elif pz < 1.545:
            cap_verts_to_del.append(v)
        else:
            # Subtle sculpted ridges & volume lift at crown
            ridge = 0.005 * math.sin(p.x * 8.0 + p.y * 5.0) + 0.004 * max(0.0, p.z)
            v.co = Vector((px, py, pz)) + p.normalized() * ridge
    bmesh.ops.delete(bm, geom=cap_verts_to_del, context="VERTS")
    for f in bm.faces:
        f.smooth = True

    # 6b. Helper for coordinates relative to head center
    def H(dx: float, dy: float, dz: float) -> Vector:
        return Vector((hcx + dx, -0.062 + dy, 1.635 + dz))

    # Cohesive, overlapping sculpted hair locks flowing naturally with sharp 2D-animation tips
    clump_specs = [
        # --- Sweeping layered tousled bangs (asymmetric side-part from right to left, clearing glasses) ---
        # Main sweeping central bang
        ([H(-0.025, -0.020, 0.095), H(-0.010, -0.075, 0.088), H(0.006, -0.108, 0.056), H(0.016, -0.114, 0.022)],
         [0.036, 0.030, 0.018, 0.001], [0.022, 0.018, 0.010, 0.001]),
        # Secondary central-right bang dipping slightly near brow
        ([H(-0.032, -0.018, 0.092), H(-0.032, -0.074, 0.082), H(-0.026, -0.108, 0.048), H(-0.018, -0.114, 0.018)],
         [0.034, 0.028, 0.016, 0.001], [0.020, 0.016, 0.009, 0.001]),
        # Left-sweeping forehead lock
        ([H(0.010, -0.022, 0.092), H(0.034, -0.070, 0.080), H(0.052, -0.098, 0.044), H(0.056, -0.100, 0.008)],
         [0.036, 0.028, 0.016, 0.001], [0.020, 0.016, 0.009, 0.001]),
        # Far-left temple curtain framing eye/glasses
        ([H(0.044, -0.012, 0.080), H(0.068, -0.052, 0.060), H(0.082, -0.076, 0.018), H(0.080, -0.072, -0.024)],
         [0.032, 0.026, 0.015, 0.001], [0.019, 0.015, 0.008, 0.001]),
        # Far-right temple curtain framing eye/glasses
        ([H(-0.044, -0.014, 0.082), H(-0.068, -0.056, 0.062), H(-0.082, -0.078, 0.020), H(-0.080, -0.074, -0.022)],
         [0.032, 0.026, 0.015, 0.001], [0.019, 0.015, 0.008, 0.001]),
        # Expressive tousled forelock kicking slightly up-left above the bangs
        ([H(-0.015, -0.025, 0.100), H(0.008, -0.072, 0.114), H(0.032, -0.102, 0.106), H(0.050, -0.116, 0.090)],
         [0.028, 0.022, 0.013, 0.001], [0.016, 0.013, 0.008, 0.001]),

        # --- Full tousled crown volume (sweeping back & slightly outward, total height ~1.78m) ---
        # Top-center swept crest
        ([H(-0.010, -0.010, 0.096), H(0.004, 0.012, 0.128), H(0.024, 0.038, 0.140), H(0.042, 0.064, 0.130)],
         [0.042, 0.035, 0.022, 0.001], [0.024, 0.020, 0.012, 0.001]),
        # Top-left windswept plume
        ([H(0.016, -0.005, 0.094), H(0.046, 0.008, 0.122), H(0.076, 0.020, 0.130), H(0.098, 0.030, 0.112)],
         [0.038, 0.030, 0.018, 0.001], [0.022, 0.017, 0.010, 0.001]),
        # Top-right windswept plume
        ([H(-0.024, -0.002, 0.094), H(-0.056, 0.006, 0.120), H(-0.086, 0.016, 0.126), H(-0.106, 0.024, 0.106)],
         [0.038, 0.030, 0.018, 0.001], [0.022, 0.017, 0.010, 0.001]),
        # Upper-back cowlick / spiky silhouette accent
        ([H(0.000, 0.030, 0.092), H(-0.008, 0.066, 0.122), H(-0.012, 0.098, 0.134), H(-0.014, 0.122, 0.118)],
         [0.042, 0.034, 0.020, 0.001], [0.024, 0.019, 0.011, 0.001]),
        ([H(0.034, 0.028, 0.086), H(0.062, 0.062, 0.106), H(0.084, 0.092, 0.104), H(0.098, 0.110, 0.084)],
         [0.036, 0.028, 0.016, 0.001], [0.021, 0.016, 0.009, 0.001]),
        ([H(-0.034, 0.028, 0.086), H(-0.062, 0.062, 0.106), H(-0.084, 0.092, 0.104), H(-0.098, 0.110, 0.084)],
         [0.036, 0.028, 0.016, 0.001], [0.021, 0.016, 0.009, 0.001]),

        # --- Layered side tufts & ear-framing locks (sweeping downward with crisp flicked tips) ---
        # Left upper side flare
        ([H(0.058, 0.000, 0.068), H(0.092, 0.006, 0.066), H(0.114, 0.010, 0.046), H(0.122, 0.010, 0.020)],
         [0.034, 0.027, 0.016, 0.001], [0.020, 0.016, 0.009, 0.001]),
        # Left mid ear-hugging lock
        ([H(0.068, 0.012, 0.038), H(0.094, 0.016, 0.016), H(0.106, 0.012, -0.020), H(0.102, 0.002, -0.054)],
         [0.034, 0.026, 0.015, 0.001], [0.019, 0.015, 0.008, 0.001]),
        # Left lower sideburn/jaw lock
        ([H(0.066, 0.002, 0.004), H(0.082, -0.006, -0.026), H(0.086, -0.018, -0.058), H(0.078, -0.030, -0.082)],
         [0.028, 0.021, 0.012, 0.001], [0.016, 0.012, 0.007, 0.001]),

        # Right upper side flare
        ([H(-0.058, 0.000, 0.068), H(-0.094, 0.006, 0.068), H(-0.118, 0.010, 0.050), H(-0.126, 0.010, 0.024)],
         [0.034, 0.027, 0.016, 0.001], [0.020, 0.016, 0.009, 0.001]),
        # Right mid ear-hugging lock
        ([H(-0.068, 0.012, 0.038), H(-0.094, 0.016, 0.016), H(-0.106, 0.012, -0.020), H(-0.102, 0.002, -0.054)],
         [0.034, 0.026, 0.015, 0.001], [0.019, 0.015, 0.008, 0.001]),
        # Right lower sideburn/jaw lock
        ([H(-0.066, 0.002, 0.004), H(-0.082, -0.006, -0.026), H(-0.086, -0.018, -0.058), H(-0.078, -0.030, -0.082)],
         [0.028, 0.021, 0.012, 0.001], [0.016, 0.012, 0.007, 0.001]),

        # --- Full shaggy back & nape locks cascading into the standing collar ---
        ([H(0.000, 0.062, 0.056), H(0.000, 0.106, 0.044), H(0.004, 0.128, 0.006), H(0.008, 0.126, -0.034)],
         [0.046, 0.038, 0.022, 0.001], [0.026, 0.020, 0.012, 0.001]),
        ([H(0.042, 0.054, 0.048), H(0.070, 0.092, 0.030), H(0.088, 0.110, -0.008), H(0.090, 0.106, -0.048)],
         [0.040, 0.032, 0.018, 0.001], [0.022, 0.017, 0.010, 0.001]),
        ([H(-0.042, 0.054, 0.048), H(-0.070, 0.092, 0.030), H(-0.088, 0.110, -0.008), H(-0.090, 0.106, -0.048)],
         [0.040, 0.032, 0.018, 0.001], [0.022, 0.017, 0.010, 0.001]),
        ([H(0.000, 0.070, 0.008), H(0.002, 0.102, -0.028), H(0.004, 0.112, -0.072), H(0.006, 0.102, -0.108)],
         [0.042, 0.034, 0.020, 0.001], [0.022, 0.017, 0.010, 0.001]),
        ([H(0.038, 0.058, 0.006), H(0.060, 0.084, -0.030), H(0.072, 0.092, -0.068), H(0.070, 0.082, -0.102)],
         [0.036, 0.028, 0.016, 0.001], [0.019, 0.015, 0.008, 0.001]),
        ([H(-0.038, 0.058, 0.006), H(-0.060, 0.084, -0.030), H(-0.072, 0.092, -0.068), H(-0.070, 0.082, -0.102)],
         [0.036, 0.028, 0.016, 0.001], [0.019, 0.015, 0.008, 0.001]),
    ]

    for pts, ws, ths in clump_specs:
        add_hair_clump_to_bmesh(bm, pts, ws, ths, head_center)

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

    mat = bpy.data.materials.new(name="Detective_Opening_Hair_Mat")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        r, g, b = hex_to_linear_rgb("#111318")
        bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.78
        spec = bsdf.inputs.get("Specular IOR Level")
        if spec:
            spec.default_value = 0.16
    hair_mesh.materials.append(mat)

    zs = [v.co.z for v in hair_mesh.vertices]
    print(f"Built Detective_Opening_Hair: {len(hair_mesh.vertices)} verts, Z[{min(zs):.3f}, {max(zs):.3f}] (head top {hcz_top:.3f})")
    return hair_obj


# ---------------------------------------------------------------------------
# 7. Thin Dark Metal Round-Frame Glasses (weighted to mixamorig:Head)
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
    """Build ultra-thin dark metal round-frame glasses aligned cleanly in front of
    the brow/eyelids & nose bridge (zero clipping), bound 100% to mixamorig:Head."""
    def center_of(obj: bpy.types.Object) -> Vector:
        vs = [v.co for v in obj.data.vertices]
        return sum(vs, Vector((0.0, 0.0, 0.0))) / len(vs)

    el_c = center_of(eye_l)
    er_c = center_of(eye_r)
    mid = (el_c + er_c) * 0.5
    half_ipd = abs(el_c.x - er_c.x) * 0.5

    # Measure forward-most brow/nose-bridge Y around eye height so rims clear skin cleanly
    brow_ys = [
        v.co.y
        for v in head_obj.data.vertices
        if abs(v.co.x - mid.x) < 0.055 and abs(v.co.z - mid.z) < 0.022
    ]
    skin_front_y = min(brow_ys) if brow_ys else (min(el_c.y, er_c.y) - 0.025)

    front_y = skin_front_y - 0.0115  # ~11.5mm clear of brow/eyelids, resting right on nose bridge
    rim_z = mid.z - 0.002
    rim_r = min(0.0195, half_ipd - 0.0065)
    tube_r = 0.00175

    bm = bmesh.new()

    for sign in (+1.0, -1.0):
        cx = mid.x + sign * half_ipd
        rim_pts = []
        n_ring = 32
        for k in range(n_ring):
            ang = 2.0 * math.pi * k / n_ring
            px = cx + rim_r * math.cos(ang)
            pz = rim_z + rim_r * math.sin(ang)
            # Subtle wrap curving slightly backward at outer temples
            py = front_y + 0.0040 * ((px - mid.x) / 0.052) ** 2
            rim_pts.append(Vector((px, py, pz)))
        add_tube_along_points(bm, rim_pts, radius=tube_r, sides=8, closed=True)

        # Temple arm extending back over the ear
        outer_x = cx + sign * (rim_r + 0.001)
        outer_y = front_y + 0.0040 * ((outer_x - mid.x) / 0.052) ** 2
        ear_x = mid.x + sign * 0.075
        temple_pts = [
            Vector((outer_x, outer_y, rim_z + 0.002)),
            Vector((outer_x + sign * 0.010, outer_y + 0.007, rim_z + 0.002)),
            Vector((ear_x, outer_y + 0.062, rim_z + 0.003)),
            Vector((ear_x + sign * 0.002, outer_y + 0.112, rim_z + 0.001)),
            Vector((ear_x - sign * 0.002, outer_y + 0.130, rim_z - 0.014)),
            Vector((ear_x - sign * 0.004, outer_y + 0.135, rim_z - 0.028)),
        ]
        add_tube_along_points(bm, temple_pts, radius=tube_r * 0.82, sides=6, closed=False)

    # Arched nose bridge
    inner_x = half_ipd - rim_r
    bridge_pts = []
    for k in range(9):
        u = k / 8.0
        bx = (mid.x - inner_x) + 2.0 * inner_x * u
        arch = math.sin(math.pi * u)
        bz = rim_z + 0.002 + 0.0048 * arch
        by = front_y - 0.0020 * arch
        bridge_pts.append(Vector((bx, by, bz)))
    add_tube_along_points(bm, bridge_pts, radius=tube_r * 0.9, sides=6, closed=False)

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

    mat = bpy.data.materials.new(name="Detective_Opening_Glasses_Mat")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        r, g, b = hex_to_linear_rgb("#181b20")
        bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Metallic"].default_value = 0.85
        bsdf.inputs["Roughness"].default_value = 0.25
    glasses_mesh.materials.append(mat)

    print(
        f"Built Detective_Opening_Glasses: {len(glasses_mesh.vertices)} verts, "
        f"IPD={2*half_ipd:.4f}m, skin_front_y={skin_front_y:.4f}, front_y={front_y:.4f}"
    )
    return glasses_obj


# ---------------------------------------------------------------------------
# 8. Vertex Color channel ("Color" -> COLOR_0) for Toon Outline + Permanent AO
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
    """Write standard vertex color 'Color' (CORNER BYTE_COLOR) to ALL meshes:
      R = Permanent AO (0.55 collarbone / inner collar / armpits / under-chin, 1.0 elsewhere)
      G = Outline width weight (1.0 outer clothes/hair, 0.38 face contour, 0.0 eyes/lips/glasses)
      B = 1.0, A = 1.0
    """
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
        armpit_ao = gaussian(z - 1.32, 0.065) * gaussian(abs(x) - 0.145, 0.045)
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

        is_lips = adx < 0.028 and y < -0.135 and 1.528 <= z <= 1.562
        is_eye_region = 0.012 <= adx <= 0.048 and y < -0.130 and 1.592 <= z <= 1.628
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
# 9. Export GLB preserving 52 bones, 13 animations, custom normals & COLOR_0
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


# ---------------------------------------------------------------------------
# 10. Verify exported GLB & render Front + Side + 3/4 Close-up preview
# ---------------------------------------------------------------------------
def disconnect_vcolor_for_preview() -> None:
    """Blender's glTF importer auto-multiplies COLOR_0 into Base Color for previewing.
    Since our COLOR_0 carries Toon data channels (R=AO, G=outline weight, B=1.0),
    bypass the auto-inserted Mix(MULTIPLY) node ONLY during the preview render."""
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
            # Reconnect whichever input is NOT a Vertex Color / Attribute node
            reconnected = False
            for inp in src_node.inputs:
                if inp.type == "RGBA" and inp.is_linked and inp.links[0].from_node.type not in ("VERTEX_COLOR", "ATTRIBUTE"):
                    nt.links.new(inp.links[0].from_socket, base_in)
                    reconnected = True
                    break
            if not reconnected:
                # Solid-color material: preserve the unlinked RGBA color factor from Mix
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
    scene.render.resolution_x = 540
    scene.render.resolution_y = 780
    scene.render.image_settings.file_format = "PNG"

    scene.world = bpy.data.worlds.new("PreviewWorld")
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.18, 0.20, 0.24, 1.0)
        bg.inputs[1].default_value = 0.85

    key_data = bpy.data.lights.new("KeyLight", type="SUN")
    key_data.energy = 3.2
    key_light = bpy.data.objects.new("KeyLight", key_data)
    scene.collection.objects.link(key_light)
    key_light.rotation_euler = (math.radians(42), math.radians(15), math.radians(-35))

    rim_data = bpy.data.lights.new("RimLight", type="AREA")
    rim_data.energy = 140.0
    rim_data.size = 1.6
    rim_light = bpy.data.objects.new("RimLight", rim_data)
    scene.collection.objects.link(rim_light)
    rim_light.location = (-1.6, 1.8, 1.8)
    rim_light.rotation_euler = (math.radians(65), 0.0, math.radians(-140))

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 58.0
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam

    def aim_camera(loc: tuple[float, float, float], target: tuple[float, float, float]) -> None:
        cam.location = Vector(loc)
        direction = Vector(target) - cam.location
        cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    tmp_front = "/tmp/_detective_opening_front.png"
    tmp_side = "/tmp/_detective_opening_side.png"
    tmp_close = "/tmp/_detective_opening_closeup.png"

    # Full-body Front (entire 1.79m figure from boots to crown)
    aim_camera((0.0, -3.55, 0.94), (0.0, 0.0, 0.90))
    scene.render.filepath = tmp_front
    bpy.ops.render.render(write_still=True)

    # Full-body Side (profile)
    aim_camera((3.55, -0.10, 0.94), (0.0, -0.02, 0.90))
    scene.render.filepath = tmp_side
    bpy.ops.render.render(write_still=True)

    # Head/Glasses/Collar 3/4 Close-up
    cam_data.lens = 75.0
    aim_camera((0.46, -0.92, 1.63), (0.0, -0.05, 1.59))
    scene.render.filepath = tmp_close
    bpy.ops.render.render(write_still=True)

    im_f = bpy.data.images.load(tmp_front)
    im_s = bpy.data.images.load(tmp_side)
    im_c = bpy.data.images.load(tmp_close)
    w, h = im_f.size
    out_w = w * 3
    comp = bpy.data.images.new("PreviewComposite", width=out_w, height=h, alpha=True)
    pf = list(im_f.pixels)
    ps = list(im_s.pixels)
    pc = list(im_c.pixels)
    out = [0.0] * (out_w * h * 4)
    row_stride = w * 4
    out_stride = out_w * 4
    for y in range(h):
        src_off = y * row_stride
        dst_off = y * out_stride
        out[dst_off : dst_off + row_stride] = pf[src_off : src_off + row_stride]
        out[dst_off + row_stride : dst_off + 2 * row_stride] = ps[src_off : src_off + row_stride]
        out[dst_off + 2 * row_stride : dst_off + 3 * row_stride] = pc[src_off : src_off + row_stride]
    comp.pixels.foreach_set(out)
    comp.filepath_raw = preview_path
    comp.file_format = "PNG"
    comp.save()
    print(f"Saved Front+Side+Closeup preview to {preview_path} ({out_w}x{h})")


def main() -> None:
    args = parse_args()
    objs = load_source_glb(args.input)
    eyebrow_verts = remove_hat_satchel_and_old_hair(objs["body"])
    apply_stylized_proportions(
        objs["body"], objs["head"], objs["eye_l"], objs["eye_r"], eyebrow_verts
    )
    sculpt_angular_face_and_proxy_normals(objs["head"])
    build_standing_collar_geometry(objs["body"])
    darken_coat_and_pants_materials(objs["body"])
    hair_obj = build_stylized_messy_hair(objs["arm"], objs["head"])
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
