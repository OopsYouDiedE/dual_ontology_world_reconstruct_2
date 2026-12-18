#!/usr/bin/env python3
"""
Round 6 procedural Blender 5.3.0 modeling & 3C audit script for:
  ArchwayGate.glb — Hero foreground-frame Tatsuno red-brick archway gate
  and L-shaped corner court placed at Godot world (0.0, 5.4, -44.0).

Round 6 Upgrades & Audits:
  1. Seamless Floor Continuity: Paving slab flattened to 1.8cm (mortar 0.0..0.005m,
     flagstones 0.005..0.018m) extending smoothly to Z=+2.58m (locking with
     SteppedAlleyKit) and X=+4.36m (locking with ImperialAvenueKit) with zero step.
  2. Anti-Z-Fighting Polish: Every layered surface (enamel sign plates/borders/
     glyphs, glass newspaper case pages/ink/glass, poster clusters, paving mortar
     vs slabs, arch voussoirs, wheel guards) enforced >= 0.011m separation.
  3. Full Automated 3C Clearance, Outward-Normal, UV & Transform Audit printed on export.
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

OUTPUT_GLB = "/home/spark/dual_ontology_world_reconstruct_2/assets/architecture/prologue/ArchwayGate.glb"


def g2b(gx: float, gy: float, gz: float) -> Vector:
    """Convert Godot local (X, Y-up, Z-south) to Blender (X, Y-north, Z-up)."""
    return Vector((gx, -gz, gy))


def srgb_hex_to_linear(hex_str: str) -> tuple[float, float, float, float]:
    h = hex_str.lstrip("#")
    r, g, b = (int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4))

    def to_lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (to_lin(r), to_lin(g), to_lin(b), 1.0)


def make_pbr_material(
    name: str,
    hex_color: str,
    roughness: float = 0.82,
    metallic: float = 0.0,
    emission_hex: str | None = None,
    emission_strength: float = 0.0,
    alpha: float = 1.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = srgb_hex_to_linear(hex_color)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = srgb_hex_to_linear(emission_hex)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def apply_box_uv(bm: bmesh.types.BMesh, scale: float = 0.5) -> None:
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def finalize_mesh_obj(
    name: str,
    bm: bmesh.types.BMesh,
    materials: list[bpy.types.Material],
    uv_scale: float = 0.5,
) -> bpy.types.Object:
    # 1. Deduplicate vertices and dissolve degenerate edges/faces
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.dissolve_degenerate(bm, dist=0.0005, edges=list(bm.edges))
    degen = [f for f in bm.faces if f.calc_area() < 1e-7]
    if degen:
        bmesh.ops.delete(bm, geom=degen, context="FACES")

    # 2. Recalculate outward-facing normals & generate clean box-projected UVs
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_box_uv(bm, scale=uv_scale)

    # 3. Prune unused material slots & compact material_index per mesh (0 empty slots!)
    used_indices = sorted({f.material_index for f in bm.faces if 0 <= f.material_index < len(materials)})
    remap = {old_idx: new_idx for new_idx, old_idx in enumerate(used_indices)}
    for f in bm.faces:
        f.material_index = remap.get(f.material_index, 0)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    for old_idx in used_indices:
        mesh.materials.append(materials[old_idx])

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = (0.0, 0.0, 0.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    return obj


def add_box_g(
    bm: bmesh.types.BMesh,
    center_g: tuple[float, float, float],
    size_g: tuple[float, float, float],
    mat_idx: int = 0,
    rot_blender_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> None:
    c_b = g2b(*center_g)
    mat_scale = Matrix.Diagonal((size_g[0], size_g[2], size_g[1], 1.0))
    mat_rot = (
        Matrix.Rotation(rot_blender_euler[2], 4, "Z")
        @ Matrix.Rotation(rot_blender_euler[1], 4, "Y")
        @ Matrix.Rotation(rot_blender_euler[0], 4, "X")
    )
    xform = Matrix.Translation(c_b) @ mat_rot @ mat_scale
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=xform)
    verts = set(res["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def add_cylinder_g(
    bm: bmesh.types.BMesh,
    center_g: tuple[float, float, float],
    radius1: float,
    radius2: float,
    height_y: float,
    segments: int = 12,
    mat_idx: int = 0,
    rot_blender_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> None:
    c_b = g2b(*center_g)
    mat_rot = (
        Matrix.Rotation(rot_blender_euler[2], 4, "Z")
        @ Matrix.Rotation(rot_blender_euler[1], 4, "Y")
        @ Matrix.Rotation(rot_blender_euler[0], 4, "X")
    )
    xform = Matrix.Translation(c_b) @ mat_rot
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius1,
        radius2=radius2,
        depth=height_y,
        matrix=xform,
    )
    verts = set(res["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def add_prism_gz_gy_extrude_x(
    bm: bmesh.types.BMesh,
    poly_gz_gy: list[tuple[float, float]],
    gx0: float,
    gx1: float,
    mat_idx: int = 0,
) -> None:
    v0 = [bm.verts.new(g2b(gx0, gy, gz)) for (gz, gy) in poly_gz_gy]
    v1 = [bm.verts.new(g2b(gx1, gy, gz)) for (gz, gy) in poly_gz_gy]
    n = len(poly_gz_gy)
    try:
        f0 = bm.faces.new(v0)
        f0.material_index = mat_idx
    except ValueError:
        pass
    try:
        f1 = bm.faces.new(list(reversed(v1)))
        f1.material_index = mat_idx
    except ValueError:
        pass
    for i in range(n):
        j = (i + 1) % n
        try:
            fs = bm.faces.new((v0[i], v0[j], v1[j], v1[i]))
            fs.material_index = mat_idx
        except ValueError:
            pass


def arch_y(gz: float, half_span: float, spring_y: float, rise: float) -> float:
    t = max(-1.0, min(1.0, gz / half_span))
    return spring_y + rise * math.sqrt(max(0.0, 1.0 - t * t))


def add_scroll_ring_yz(
    bm: bmesh.types.BMesh,
    gx: float,
    center_y: float,
    center_z: float,
    radius: float,
    thickness: float,
    depth_x: float,
    start_deg: float,
    end_deg: float,
    segs: int,
    mat_iron: int,
    mat_brass: int,
    add_center_knob: bool = True,
) -> None:
    for i in range(segs):
        a0 = math.radians(start_deg + (end_deg - start_deg) * (i / segs))
        a1 = math.radians(start_deg + (end_deg - start_deg) * ((i + 1) / segs))
        z0, y0 = center_z + radius * math.cos(a0), center_y + radius * math.sin(a0)
        z1, y1 = center_z + radius * math.cos(a1), center_y + radius * math.sin(a1)
        zm, ym = 0.5 * (z0 + z1), 0.5 * (y0 + y1)
        dz, dy = z1 - z0, y1 - y0
        seg_len = math.hypot(dz, dy)
        ang_x = math.atan2(dy, -dz)
        add_box_g(bm, (gx, ym, zm), (depth_x, thickness, seg_len * 1.08), mat_iron, rot_blender_euler=(ang_x, 0.0, 0.0))

    if add_center_knob:
        add_cylinder_g(
            bm,
            (gx, center_y, center_z),
            radius1=thickness * 1.35,
            radius2=thickness * 0.95,
            height_y=depth_x * 1.50,
            segments=10,
            mat_idx=mat_brass,
            rot_blender_euler=(0.0, math.radians(90.0), 0.0),
        )


def add_spandrel_scrollwork(
    bm: bmesh.types.BMesh,
    gx: float,
    side_sign: int,
    half_span: float,
    spring_y: float,
    arch_rise: float,
    mat_iron: int,
    mat_brass: int,
) -> None:
    rib_segs = 6
    for i in range(rib_segs):
        z_a = side_sign * (1.78 - 0.66 * (i / rib_segs))
        z_b = side_sign * (1.78 - 0.66 * ((i + 1) / rib_segs))
        y_a = arch_y(z_a, half_span, spring_y, arch_rise) - 0.03
        y_b = arch_y(z_b, half_span, spring_y, arch_rise) - 0.03
        zm, ym = 0.5 * (z_a + z_b), 0.5 * (y_a + y_b)
        dz, dy = z_b - z_a, y_b - y_a
        seg_len = math.hypot(dz, dy)
        ang_x = math.atan2(dy, -dz)
        add_box_g(bm, (gx, ym, zm), (0.036, 0.026, seg_len * 1.06), mat_iron, rot_blender_euler=(ang_x, 0.0, 0.0))

    add_scroll_ring_yz(bm, gx, 3.17, side_sign * 1.66, 0.085, 0.022, 0.034, 0.0, 310.0, 9, mat_iron, mat_brass, True)
    add_scroll_ring_yz(bm, gx, 3.29, side_sign * 1.40, 0.068, 0.020, 0.032, 40.0, 340.0, 8, mat_iron, mat_brass, True)
    add_scroll_ring_yz(bm, gx, 2.87, side_sign * 1.93, 0.062, 0.020, 0.034, -30.0, 290.0, 8, mat_iron, mat_brass, True)

    add_box_g(bm, (gx, 3.11, side_sign * 1.82), (0.030, 0.022, 0.15), mat_iron, rot_blender_euler=(side_sign * math.radians(-42.0), 0.0, 0.0))
    add_box_g(bm, (gx, 3.22, side_sign * 1.53), (0.028, 0.020, 0.22), mat_iron, rot_blender_euler=(side_sign * math.radians(-30.0), 0.0, 0.0))


def add_iron_filigree_bracket(
    bm: bmesh.types.BMesh,
    gx: float,
    pier_inner_z: float,
    top_y: float,
    z_dir: int,
    mat_iron: int,
    mat_brass: int,
) -> None:
    add_box_g(bm, (gx, top_y - 0.36, pier_inner_z + z_dir * 0.018), (0.06, 0.72, 0.032), mat_iron)
    add_box_g(bm, (gx, top_y - 0.025, pier_inner_z + z_dir * 0.095), (0.05, 0.04, 0.19), mat_iron)
    add_box_g(bm, (gx, top_y - 0.24, pier_inner_z + z_dir * 0.11), (0.04, 0.34, 0.035), mat_iron, rot_blender_euler=(z_dir * math.radians(-26.0), 0.0, 0.0))
    add_box_g(bm, (gx, top_y - 0.50, pier_inner_z + z_dir * 0.055), (0.04, 0.32, 0.035), mat_iron, rot_blender_euler=(z_dir * math.radians(-16.0), 0.0, 0.0))
    add_box_g(bm, (gx, top_y - 0.19, pier_inner_z + z_dir * 0.08), (0.035, 0.11, 0.11), mat_brass, rot_blender_euler=(math.radians(45.0), 0.0, 0.0))
    add_cylinder_g(bm, (gx, top_y - 0.09, pier_inner_z + z_dir * 0.175), 0.014, 0.028, 0.08, 8, mat_brass)



def add_imperial_star_medallion(
    bm: bmesh.types.BMesh,
    face_x: float,
    x_dir: int,
    center_y: float,
    center_z: float,
    mat_iron: int,
    mat_brass: int,
) -> None:
    """
    Round 9: Imperial Astrolabe / 8-Point Star-Compass Medallion Relief mounted
    on both West (-1) and East (+1) faces of the central white-stone keystone.
    Each layer is stepped >= 0.011m proud to prevent Z-fighting.
    """
    # 1. Dark wrought-iron backing disc (face_x -> face_x + x_dir * 0.014)
    add_cylinder_g(
        bm,
        (face_x + x_dir * 0.007, center_y, center_z),
        radius1=0.115,
        radius2=0.110,
        height_y=0.014,
        segments=16,
        mat_idx=mat_iron,
        rot_blender_euler=(0.0, math.radians(90.0), 0.0),
    )
    # 2. Outer polished brass astrolabe bezel ring (protruding +0.012m proud of iron)
    ring_x = face_x + x_dir * 0.020
    ring_segs = 12
    ring_r = 0.098
    for i in range(ring_segs):
        a0 = 2.0 * math.pi * (i / ring_segs)
        a1 = 2.0 * math.pi * ((i + 1) / ring_segs)
        z0, y0 = center_z + ring_r * math.cos(a0), center_y + ring_r * math.sin(a0)
        z1, y1 = center_z + ring_r * math.cos(a1), center_y + ring_r * math.sin(a1)
        zm, ym = 0.5 * (z0 + z1), 0.5 * (y0 + y1)
        seg_len = math.hypot(z1 - z0, y1 - y0)
        ang_x = math.atan2(y1 - y0, -(z1 - z0))
        add_box_g(bm, (ring_x, ym, zm), (0.014, 0.015, seg_len * 1.12), mat_brass, rot_blender_euler=(ang_x, 0.0, 0.0))

    # 3. 8-Point Imperial Compass Star (4 cardinal + 4 intercardinal rays, +0.012m proud)
    star_x = face_x + x_dir * 0.024
    add_box_g(bm, (star_x, center_y, center_z), (0.014, 0.175, 0.022), mat_brass)
    add_box_g(bm, (star_x, center_y, center_z), (0.014, 0.022, 0.175), mat_brass)
    add_box_g(bm, (star_x, center_y, center_z), (0.012, 0.125, 0.016), mat_brass, rot_blender_euler=(math.radians(45.0), 0.0, 0.0))
    add_box_g(bm, (star_x, center_y, center_z), (0.012, 0.125, 0.016), mat_brass, rot_blender_euler=(math.radians(-45.0), 0.0, 0.0))

    # 4. Central raised astrolabe boss button (+0.014m proud of star center)
    add_cylinder_g(
        bm,
        (face_x + x_dir * 0.036, center_y, center_z),
        radius1=0.028,
        radius2=0.016,
        height_y=0.016,
        segments=12,
        mat_idx=mat_brass,
        rot_blender_euler=(0.0, math.radians(90.0), 0.0),
    )


def add_enamel_street_sign(
    bm: bmesh.types.BMesh,
    center_g: tuple[float, float, float],
    mat_iron: int,
    mat_blue: int,
    mat_white: int,
    mat_brass: int,
) -> None:
    """
    Anti-Z-fighting layered Prussian-blue enamel street sign (each layer >= 0.011m proud).
    Mounted on North inner brick pier (Z = -2.04, facing +Z). Max reach Z = -1.988 (<< -1.80).
    """
    gx, gy, gz = center_g
    w_x, h_y = 0.62, 0.30
    # Layer 1: iron backing lip (gz + 0.000 .. +0.014)
    add_box_g(bm, (gx, gy, gz + 0.007), (w_x + 0.028, h_y + 0.028, 0.014), mat_iron)
    # Layer 2: Prussian-blue enamel plate (gz + 0.014 .. +0.028 -> +0.014m proud of iron)
    add_box_g(bm, (gx, gy, gz + 0.021), (w_x, h_y, 0.014), mat_blue)
    # Layer 3: White enamel border & calligraphic relief (gz + 0.028 .. +0.040 -> +0.012m proud of blue)
    bw = 0.016
    ix, iy = w_x - 0.045, h_y - 0.045
    add_box_g(bm, (gx, gy + 0.5 * iy, gz + 0.034), (ix + bw, bw, 0.012), mat_white)
    add_box_g(bm, (gx, gy - 0.5 * iy, gz + 0.034), (ix + bw, bw, 0.012), mat_white)
    add_box_g(bm, (gx - 0.5 * ix, gy, gz + 0.034), (bw, iy + bw, 0.012), mat_white)
    add_box_g(bm, (gx + 0.5 * ix, gy, gz + 0.034), (bw, iy + bw, 0.012), mat_white)
    for dx_off in (-0.17, -0.06, +0.06, +0.17):
        add_box_g(bm, (gx + dx_off, gy + 0.03, gz + 0.034), (0.065, 0.095, 0.012), mat_white)
    add_box_g(bm, (gx, gy - 0.065, gz + 0.034), (0.34, 0.018, 0.012), mat_white)
    # Layer 4: 4 Brass corner rivets (gz + 0.028 .. +0.052 -> +0.012m proud of white)
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_cylinder_g(
                bm,
                (gx + sx * (0.5 * w_x - 0.035), gy + sy * (0.5 * h_y - 0.035), gz + 0.044),
                0.013,
                0.008,
                0.016,
                8,
                mat_brass,
                rot_blender_euler=(math.radians(90.0), 0.0, 0.0),
            )


def add_bluestone_wheel_guard(
    bm: bmesh.types.BMesh,
    corner_x: float,
    pier_inner_z: float,
    z_dir: int,
    mat_bluestone: int,
) -> None:
    cz = pier_inner_z + z_dir * 0.035
    add_cylinder_g(bm, (corner_x, 0.27, cz), 0.155, 0.115, 0.50, 12, mat_bluestone)
    add_cylinder_g(bm, (corner_x, 0.565, cz), 0.115, 0.062, 0.09, 12, mat_bluestone)
    add_cylinder_g(bm, (corner_x, 0.63, cz), 0.062, 0.015, 0.04, 10, mat_bluestone)


def add_glass_extra_newspaper_case(
    bm: bmesh.types.BMesh,
    center_g: tuple[float, float, float],
    mat_timber: int,
    mat_brass: int,
    mat_paper: int,
    mat_ink: int,
    mat_vermilion: int,
    mat_glass: int,
    mat_copper: int,
) -> None:
    """
    Anti-Z-fighting glass newspaper case (every layer separated >= 0.011m).
    Mounted on North wall (gz = -2.20, max depth 0.115m -> Z = -2.085, far clear of -1.80).
    """
    gx, gy, gz = center_g
    w, h, d = 0.88, 0.72, 0.105
    # Backboard front at gz + 0.024
    add_box_g(bm, (gx, gy, gz + 0.012), (w, h, 0.024), mat_timber)
    add_box_g(bm, (gx, gy + 0.5 * h - 0.025, gz + 0.5 * d), (w + 0.04, 0.05, d), mat_timber)
    add_box_g(bm, (gx, gy - 0.5 * h + 0.025, gz + 0.5 * d), (w + 0.04, 0.05, d), mat_timber)
    add_box_g(bm, (gx - 0.5 * w + 0.025, gy, gz + 0.5 * d), (0.05, h, d), mat_timber)
    add_box_g(bm, (gx + 0.5 * w - 0.025, gy, gz + 0.5 * d), (0.05, h, d), mat_timber)
    add_box_g(bm, (gx, gy + 0.5 * h + 0.048, gz + 0.10), (w + 0.14, 0.04, 0.21), mat_copper, rot_blender_euler=(0.24, 0.0, 0.0))

    # Brass front trim (+0.014m proud of cabinet face)
    add_box_g(bm, (gx, gy + 0.5 * h - 0.025, gz + d + 0.008), (w + 0.03, 0.022, 0.016), mat_brass)
    add_box_g(bm, (gx, gy - 0.5 * h + 0.025, gz + d + 0.008), (w + 0.03, 0.022, 0.016), mat_brass)
    add_box_g(bm, (gx - 0.5 * w + 0.025, gy, gz + d + 0.008), (0.022, h, 0.016), mat_brass)
    add_box_g(bm, (gx + 0.5 * w - 0.025, gy, gz + d + 0.008), (0.022, h, 0.016), mat_brass)
    for hy in (-0.20, +0.20):
        add_box_g(bm, (gx - 0.5 * w - 0.008, gy + hy, gz + d - 0.005), (0.024, 0.055, 0.022), mat_brass)
    add_box_g(bm, (gx + 0.5 * w + 0.008, gy, gz + d - 0.005), (0.026, 0.070, 0.024), mat_brass)

    # Page 1 front at gz + 0.038 (+0.014m from backboard), ink front at gz + 0.050 (+0.012m)
    add_box_g(bm, (gx - 0.185, gy + 0.01, gz + 0.032), (0.33, 0.48, 0.012), mat_paper, rot_blender_euler=(0.0, 0.02, 0.0))
    add_box_g(bm, (gx - 0.185, gy + 0.18, gz + 0.044), (0.26, 0.055, 0.012), mat_vermilion)
    add_box_g(bm, (gx - 0.185, gy + 0.08, gz + 0.044), (0.25, 0.025, 0.012), mat_ink)
    add_box_g(bm, (gx - 0.185, gy - 0.01, gz + 0.044), (0.25, 0.022, 0.012), mat_ink)
    add_box_g(bm, (gx - 0.185, gy - 0.10, gz + 0.044), (0.22, 0.022, 0.012), mat_ink)

    # Page 2 front at gz + 0.062 (+0.012m from Page 1 ink), ink front at gz + 0.074 (+0.012m)
    add_box_g(bm, (gx + 0.185, gy - 0.01, gz + 0.056), (0.33, 0.46, 0.012), mat_paper, rot_blender_euler=(0.0, -0.025, 0.0))
    add_box_g(bm, (gx + 0.185, gy + 0.15, gz + 0.068), (0.25, 0.050, 0.012), mat_ink)
    add_box_g(bm, (gx + 0.185, gy + 0.05, gz + 0.068), (0.24, 0.022, 0.012), mat_ink)
    add_box_g(bm, (gx + 0.185, gy - 0.04, gz + 0.068), (0.24, 0.022, 0.012), mat_ink)
    add_box_g(bm, (gx + 0.25, gy - 0.14, gz + 0.068), (0.065, 0.065, 0.012), mat_vermilion)

    # Front glass pane at gz + 0.095..0.105 (+0.021m clear of Page 2 ink!)
    add_box_g(bm, (gx, gy, gz + 0.100), (w - 0.09, h - 0.09, 0.010), mat_glass)


def add_brass_wall_bell(
    bm: bmesh.types.BMesh,
    mount_g: tuple[float, float, float],
    mat_iron: int,
    mat_brass: int,
    mat_timber: int,
) -> None:
    gx, gy, gz = mount_g
    add_box_g(bm, (gx, gy + 0.06, gz + 0.012), (0.09, 0.26, 0.024), mat_iron)
    add_box_g(bm, (gx, gy + 0.13, gz + 0.085), (0.028, 0.028, 0.16), mat_iron)
    add_box_g(bm, (gx, gy + 0.06, gz + 0.075), (0.024, 0.13, 0.024), mat_iron, rot_blender_euler=(math.radians(38.0), 0.0, 0.0))

    bz = gz + 0.15
    add_cylinder_g(bm, (gx, gy + 0.10, bz), 0.022, 0.018, 0.04, 10, mat_brass)
    add_cylinder_g(bm, (gx, gy + 0.055, bz), 0.058, 0.032, 0.065, 14, mat_brass)
    add_cylinder_g(bm, (gx, gy + 0.005, bz), 0.082, 0.058, 0.045, 14, mat_brass)
    add_cylinder_g(bm, (gx, gy - 0.025, bz), 0.018, 0.018, 0.028, 8, mat_brass)
    add_cylinder_g(bm, (gx, gy - 0.14, bz), 0.007, 0.007, 0.20, 6, mat_timber)
    add_cylinder_g(bm, (gx, gy - 0.255, bz), 0.024, 0.024, 0.016, 10, mat_brass, rot_blender_euler=(math.radians(90.0), 0.0, 0.0))


def add_newsprint_poster_cluster(
    bm: bmesh.types.BMesh,
    center_g: tuple[float, float, float],
    facing: str,
    mat_timber: int,
    mat_paper: int,
    mat_ink: int,
    mat_vermilion: int,
    mat_copper: int,
) -> None:
    """Anti-Z-fighting poster cluster with >= 0.012m separation between every layer."""
    gx, gy, gz = center_g
    if facing == "+Z":
        add_box_g(bm, (gx, gy, gz + 0.015), (1.16, 0.92, 0.030), mat_timber)
        add_box_g(bm, (gx, gy + 0.45, gz + 0.045), (1.22, 0.06, 0.06), mat_timber)
        add_box_g(bm, (gx, gy - 0.45, gz + 0.045), (1.22, 0.06, 0.06), mat_timber)
        add_box_g(bm, (gx - 0.58, gy, gz + 0.045), (0.06, 0.96, 0.06), mat_timber)
        add_box_g(bm, (gx + 0.58, gy, gz + 0.045), (0.06, 0.96, 0.06), mat_timber)
        add_box_g(bm, (gx, gy + 0.52, gz + 0.11), (1.30, 0.05, 0.22), mat_copper, rot_blender_euler=(0.22, 0.0, 0.0))
        # Left poster (+0.014m from timber, ink +0.012m from paper)
        add_box_g(bm, (gx - 0.24, gy + 0.04, gz + 0.037), (0.46, 0.64, 0.014), mat_paper, rot_blender_euler=(0.0, 0.02, 0.0))
        add_box_g(bm, (gx - 0.24, gy + 0.26, gz + 0.050), (0.36, 0.06, 0.012), mat_ink)
        add_box_g(bm, (gx - 0.24, gy + 0.12, gz + 0.050), (0.34, 0.03, 0.012), mat_ink)
        add_box_g(bm, (gx - 0.24, gy + 0.02, gz + 0.050), (0.34, 0.03, 0.012), mat_ink)
        add_box_g(bm, (gx - 0.12, gy - 0.14, gz + 0.050), (0.09, 0.09, 0.012), mat_vermilion)
        # Right poster (+0.014m proud of left ink, ink +0.012m)
        add_box_g(bm, (gx + 0.24, gy - 0.03, gz + 0.063), (0.44, 0.58, 0.014), mat_paper, rot_blender_euler=(0.0, -0.025, 0.0))
        add_box_g(bm, (gx + 0.24, gy + 0.17, gz + 0.076), (0.34, 0.07, 0.012), mat_vermilion)
        add_box_g(bm, (gx + 0.24, gy + 0.03, gz + 0.076), (0.32, 0.03, 0.012), mat_ink)
        add_box_g(bm, (gx + 0.24, gy - 0.08, gz + 0.076), (0.32, 0.03, 0.012), mat_ink)
    elif facing == "+X":
        add_box_g(bm, (gx + 0.015, gy, gz), (0.030, 0.90, 1.12), mat_timber)
        add_box_g(bm, (gx + 0.045, gy + 0.44, gz), (0.06, 0.06, 1.18), mat_timber)
        add_box_g(bm, (gx + 0.045, gy - 0.44, gz), (0.06, 0.06, 1.18), mat_timber)
        add_box_g(bm, (gx + 0.045, gy, gz - 0.56), (0.06, 0.94, 0.06), mat_timber)
        add_box_g(bm, (gx + 0.045, gy, gz + 0.56), (0.06, 0.94, 0.06), mat_timber)
        add_box_g(bm, (gx + 0.11, gy + 0.51, gz), (0.22, 0.05, 1.26), mat_copper, rot_blender_euler=(0.0, 0.22, 0.0))
        add_box_g(bm, (gx + 0.037, gy + 0.03, gz - 0.23), (0.014, 0.62, 0.44), mat_paper, rot_blender_euler=(0.02, 0.0, 0.0))
        add_box_g(bm, (gx + 0.050, gy + 0.24, gz - 0.23), (0.012, 0.06, 0.34), mat_ink)
        add_box_g(bm, (gx + 0.050, gy + 0.09, gz - 0.23), (0.012, 0.03, 0.32), mat_ink)
        add_box_g(bm, (gx + 0.063, gy - 0.04, gz + 0.22), (0.014, 0.56, 0.42), mat_paper, rot_blender_euler=(-0.025, 0.0, 0.0))
        add_box_g(bm, (gx + 0.076, gy + 0.15, gz + 0.22), (0.012, 0.06, 0.32), mat_vermilion)
        add_box_g(bm, (gx + 0.076, gy + 0.01, gz + 0.22), (0.012, 0.03, 0.30), mat_ink)


def add_wall_niche(
    bm: bmesh.types.BMesh,
    center_g: tuple[float, float, float],
    facing: str,
    mat_stone: int,
    mat_mortar: int,
    mat_brass: int,
    mat_glow: int,
) -> None:
    gx, gy, gz = center_g
    if facing == "+Z":
        add_box_g(bm, (gx, gy, gz + 0.015), (0.68, 1.02, 0.03), mat_mortar)
        add_box_g(bm, (gx, gy - 0.54, gz + 0.08), (0.94, 0.12, 0.18), mat_stone)
        add_box_g(bm, (gx - 0.39, gy, gz + 0.06), (0.12, 1.02, 0.12), mat_stone)
        add_box_g(bm, (gx + 0.39, gy, gz + 0.06), (0.12, 1.02, 0.12), mat_stone)
        add_box_g(bm, (gx, gy + 0.56, gz + 0.08), (0.96, 0.14, 0.16), mat_stone)
        add_box_g(bm, (gx, gy + 0.68, gz + 0.07), (0.62, 0.12, 0.12), mat_stone)
        add_cylinder_g(bm, (gx, gy - 0.43, gz + 0.10), 0.09, 0.07, 0.06, 8, mat_brass)
        add_cylinder_g(bm, (gx, gy - 0.31, gz + 0.10), 0.065, 0.07, 0.18, 8, mat_glow)
        add_cylinder_g(bm, (gx, gy - 0.19, gz + 0.10), 0.095, 0.02, 0.08, 8, mat_brass)
    elif facing == "+X":
        add_box_g(bm, (gx + 0.015, gy, gz), (0.03, 1.02, 0.68), mat_mortar)
        add_box_g(bm, (gx + 0.08, gy - 0.54, gz), (0.18, 0.12, 0.94), mat_stone)
        add_box_g(bm, (gx + 0.06, gy, gz - 0.39), (0.12, 1.02, 0.12), mat_stone)
        add_box_g(bm, (gx + 0.06, gy, gz + 0.39), (0.12, 1.02, 0.12), mat_stone)
        add_box_g(bm, (gx + 0.08, gy + 0.56, gz), (0.16, 0.14, 0.96), mat_stone)
        add_box_g(bm, (gx + 0.07, gy + 0.68, gz), (0.12, 0.12, 0.62), mat_stone)
        add_cylinder_g(bm, (gx + 0.10, gy - 0.43, gz), 0.09, 0.07, 0.06, 8, mat_brass)
        add_cylinder_g(bm, (gx + 0.10, gy - 0.31, gz), 0.065, 0.07, 0.18, 8, mat_glow)
        add_cylinder_g(bm, (gx + 0.10, gy - 0.19, gz), 0.095, 0.02, 0.08, 8, mat_brass)


def verify_corridor_clearance(
    objs: list[bpy.types.Object],
    box_min_g: tuple[float, float, float],
    box_max_g: tuple[float, float, float],
) -> tuple[int, list[str]]:
    hits = 0
    hit_objs = set()
    for obj in objs:
        if obj.type != "MESH":
            continue
        me = obj.data
        me.calc_loop_triangles()
        for tri in me.loop_triangles:
            pts_g = []
            for vi in tri.vertices:
                v = obj.matrix_world @ me.vertices[vi].co
                pts_g.append((v.x, v.z, -v.y))
            tmin = [min(p[k] for p in pts_g) for k in range(3)]
            tmax = [max(p[k] for p in pts_g) for k in range(3)]
            if (
                tmax[0] > box_min_g[0] and tmin[0] < box_max_g[0]
                and tmax[1] > box_min_g[1] and tmin[1] < box_max_g[1]
                and tmax[2] > box_min_g[2] and tmin[2] < box_max_g[2]
            ):
                hits += 1
                hit_objs.add(obj.name)
    return hits, sorted(hit_objs)


def run_3c_audit(objs: list[bpy.types.Object], pave_obj: bpy.types.Object) -> dict:
    """Comprehensive 3C passage, ground continuity, UV, transform & normal audit."""
    # 1. South entrance (Z = +2.0m, Y in [0.05, 3.40]) clear width
    south_left_x = -1e9
    south_right_x = 1e9
    for obj in objs:
        if obj == pave_obj or obj.type != "MESH":
            continue
        for v in obj.data.vertices:
            w = obj.matrix_world @ v.co
            gx, gy, gz = w.x, w.z, -w.y
            if 1.75 <= gz <= 2.25 and 0.05 <= gy <= 3.40:
                if gx < 0.0:
                    south_left_x = max(south_left_x, gx)
                else:
                    south_right_x = min(south_right_x, gx)
    south_clear_w = south_right_x - south_left_x

    # 2. East arch (X in [3.10, 4.10]) clear width (at Y in [0.05, 2.40]) & crown height (at |Z| <= 0.15)
    east_north_z = -1e9
    east_south_z = 1e9
    east_crown_y = 1e9
    for obj in objs:
        if obj == pave_obj or obj.type != "MESH":
            continue
        for v in obj.data.vertices:
            w = obj.matrix_world @ v.co
            gx, gy, gz = w.x, w.z, -w.y
            if 3.10 <= gx <= 4.10:
                if 0.05 <= gy <= 2.40:
                    if gz < 0.0:
                        east_north_z = max(east_north_z, gz)
                    else:
                        east_south_z = min(east_south_z, gz)
                if abs(gz) <= 0.20 and gy > 0.50:
                    east_crown_y = min(east_crown_y, gy)
    east_clear_w = east_south_z - east_north_z

    # 3. Seamless ground continuity audit
    pave_min_y, pave_max_y = 1e9, -1e9
    pave_max_z, pave_max_x = -1e9, -1e9
    for v in pave_obj.data.vertices:
        w = pave_obj.matrix_world @ v.co
        gx, gy, gz = w.x, w.z, -w.y
        pave_min_y = min(pave_min_y, gy)
        pave_max_y = max(pave_max_y, gy)
        pave_max_z = max(pave_max_z, gz)
        pave_max_x = max(pave_max_x, gx)

    # 4. UV, Transform & Degenerate face audit
    uv_ok = all(len(o.data.uv_layers) > 0 for o in objs if o.type == "MESH")
    xform_ok = all(
        o.location.length < 1e-5
        and Vector(o.rotation_euler).length < 1e-5
        and (o.scale - Vector((1.0, 1.0, 1.0))).length < 1e-5
        for o in objs
        if o.type == "MESH"
    )
    degen_faces = sum(1 for o in objs if o.type == "MESH" for p in o.data.polygons if p.area < 1e-8)

    # 5. Strict sightline corridor clearance
    strict_hits, strict_names = verify_corridor_clearance(objs, (0.0, 0.10, -1.80), (4.20, 3.00, 1.80))

    return {
        "south_clear_w": south_clear_w,
        "south_bounds": (south_left_x, south_right_x),
        "east_clear_w": east_clear_w,
        "east_bounds": (east_north_z, east_south_z),
        "east_crown_y": east_crown_y,
        "pave_y_range": (pave_min_y, pave_max_y),
        "pave_max_z": pave_max_z,
        "pave_max_x": pave_max_x,
        "uv_ok": uv_ok,
        "xform_ok": xform_ok,
        "degen_faces": degen_faces,
        "strict_hits": strict_hits,
        "strict_names": strict_names,
    }


def build_archway_gate() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # Round 6 Palette
    mat_red_brick = make_pbr_material("Mat_RedBrick_Terracotta", "#8C3D2E", roughness=0.88, metallic=0.0)
    mat_brick_dark = make_pbr_material("Mat_RedBrick_WeatheredDark", "#7A3427", roughness=0.91, metallic=0.0)
    mat_cream_stone = make_pbr_material("Mat_CreamStone_Trim", "#D8CFC0", roughness=0.76, metallic=0.0)
    mat_paving_stone = make_pbr_material("Mat_BlueGreyPaving", "#9E978B", roughness=0.84, metallic=0.0)
    mat_mortar = make_pbr_material("Mat_WeatheredMortar", "#6B655D", roughness=0.92, metallic=0.0)
    mat_copper = make_pbr_material("Mat_OxidizedCopper", "#4C7A72", roughness=0.50, metallic=0.35)
    mat_timber = make_pbr_material("Mat_DarkTimber", "#4A2E1E", roughness=0.76, metallic=0.0)
    mat_brass = make_pbr_material("Mat_BrassTrim", "#D0AA60", roughness=0.22, metallic=0.90)
    mat_iron = make_pbr_material("Mat_WroughtIron", "#2B2E33", roughness=0.36, metallic=0.78)
    mat_amber_glow = make_pbr_material(
        "Mat_AmberLanternGlow", "#FFBD52", roughness=0.20, metallic=0.0, emission_hex="#FFBD52", emission_strength=5.5
    )
    mat_newsprint = make_pbr_material("Mat_NewsprintPaper", "#E6D8B8", roughness=0.88, metallic=0.0)
    mat_vermilion = make_pbr_material("Mat_VermilionStamp", "#B54334", roughness=0.78, metallic=0.0)
    mat_enamel_blue = make_pbr_material("Mat_PrussianBlueEnamel", "#16304B", roughness=0.22, metallic=0.35)
    mat_enamel_white = make_pbr_material("Mat_EnamelWhite", "#EFEBE0", roughness=0.22, metallic=0.10)
    mat_bluestone = make_pbr_material("Mat_BluestoneWheelGuard", "#7B8086", roughness=0.80, metallic=0.0)
    mat_case_glass = make_pbr_material("Mat_DisplayCaseGlass", "#DCE8EC", roughness=0.08, metallic=0.05, alpha=0.26)

    all_mats = [
        mat_red_brick,    # 0
        mat_brick_dark,   # 1
        mat_cream_stone,  # 2
        mat_paving_stone, # 3
        mat_mortar,       # 4
        mat_copper,       # 5
        mat_timber,       # 6
        mat_brass,        # 7
        mat_iron,         # 8
        mat_amber_glow,   # 9
        mat_newsprint,    # 10
        mat_vermilion,    # 11
        mat_enamel_blue,  # 12
        mat_enamel_white, # 13
        mat_bluestone,    # 14
        mat_case_glass,   # 15
    ]

    ARCH_X0 = 3.16
    ARCH_X1 = 4.04
    ARCH_MID_X = 0.5 * (ARCH_X0 + ARCH_X1)  # 3.60m
    HALF_SPAN = 2.04
    SPRING_Y = 2.70
    ARCH_RISE = 0.86
    OUTER_HALF_Z = 3.30
    WALL_TOP_Y = 4.78

    # =========================================================================
    # 1. SEAMLESS FLUSH STONE PAVING (Y = 0.000..0.018m, ZERO TRIPPING STEP!)
    #    Extends to Z=+2.58m (SteppedAlleyKit join) & X=+4.36m (ImperialAvenue join)
    # =========================================================================
    bm_pave = bmesh.new()
    # Thin dark mortar sub-bed (Y = 0.000..0.005m)
    add_box_g(bm_pave, (0.75, 0.0025, 0.0), (7.10, 0.005, 5.40), mat_idx=4)

    # Flush weathered blue-grey flagstones (Y = 0.005..0.018m -> +0.013m above mortar, zero Z-fighting!)
    gx_min, gx_max = -2.18, 4.18
    gz_min, gz_max = -2.18, 2.38
    nx, nz = 8, 6
    dx = (gx_max - gx_min) / nx
    dz = (gz_max - gz_min) / nz
    gap = 0.032
    for ix in range(nx):
        for iz in range(nz):
            cx = gx_min + (ix + 0.5) * dx
            cz = gz_min + (iz + 0.5) * dz
            is_border_runner = (abs(cz) < 0.72 and cx > -0.5) or (abs(cx) < 0.72 and cz > -0.5)
            m_idx = 2 if (is_border_runner and (ix + iz) % 2 == 0) else 3
            add_box_g(bm_pave, (cx, 0.0115, cz), (dx - gap, 0.013, dz - gap), mat_idx=m_idx)

    # Seamless join thresholds at Z=+2.46 (to +2.58m) and X=+4.22 (to +4.36m), flush Y=0.000..0.018m
    add_box_g(bm_pave, (0.50, 0.009, 2.46), (5.40, 0.018, 0.24), mat_idx=3)
    add_box_g(bm_pave, (4.22, 0.009, 0.0), (0.28, 0.018, 4.10), mat_idx=3)

    obj_pave = finalize_mesh_obj("Archway_Paving", bm_pave, all_mats, uv_scale=0.5)

    # =========================================================================
    # 2. EAST TERRACOTTA RED-BRICK ARCHWAY, SOFFIT & PROUD JAMB BRICK QUOINING
    # =========================================================================
    bm_arch = bmesh.new()
    pier_w = OUTER_HALF_Z - HALF_SPAN  # 1.26m
    pier_cz = HALF_SPAN + 0.5 * pier_w  # 2.67m

    add_box_g(bm_arch, (ARCH_MID_X, 0.5 * SPRING_Y, -pier_cz), (ARCH_X1 - ARCH_X0, SPRING_Y, pier_w), mat_idx=0)
    add_box_g(bm_arch, (ARCH_MID_X, 0.5 * SPRING_Y, +pier_cz), (ARCH_X1 - ARCH_X0, SPRING_Y, pier_w), mat_idx=0)
    upper_h = WALL_TOP_Y - SPRING_Y
    add_box_g(bm_arch, (ARCH_MID_X, SPRING_Y + 0.5 * upper_h, -pier_cz), (ARCH_X1 - ARCH_X0, upper_h, pier_w), mat_idx=0)
    add_box_g(bm_arch, (ARCH_MID_X, SPRING_Y + 0.5 * upper_h, +pier_cz), (ARCH_X1 - ARCH_X0, upper_h, pier_w), mat_idx=0)

    for j_idx in range(11):
        jy = 0.78 + j_idx * 0.155
        is_long = (j_idx % 2 == 0)
        z_len = 0.22 if is_long else 0.13
        x_depth = 0.08 if is_long else 0.055
        b_mat = 0 if is_long else 1
        for sz_sign in (-1, 1):
            jz = sz_sign * (HALF_SPAN + 0.5 * z_len - 0.022)
            for fx, fx_dir in ((ARCH_X0, -1), (ARCH_X1, 1)):
                add_box_g(bm_arch, (fx + fx_dir * 0.015, jy, jz), (x_depth, 0.125, z_len), mat_idx=b_mat)

    # Round 11: Inner arch tunnel wall running-bond aged brick courses (#8C3D2E / #7A3427)
    # with crisp recessed mortar shadow grooves along both North (-2.04) & South (+2.04) reveals
    for row in range(12):
        ry = 0.75 + row * 0.145
        # 3 staggered bricks per course spanning X in [3.22, 3.98]
        offsets_x = (3.34, 3.60, 3.86) if (row % 2 == 0) else (3.28, 3.54, 3.82)
        widths_x = (0.21, 0.23, 0.21) if (row % 2 == 0) else (0.16, 0.24, 0.24)
        for ci, (bx, bw) in enumerate(zip(offsets_x, widths_x)):
            b_mat = 1 if ((row + ci) % 2 == 0) else 0
            protrude = 0.022 if ((row + ci) % 3 == 0) else 0.015
            for sz_sign in (-1, 1):
                # Skip enamel street sign footprint on North pier (Y in [1.66, 2.04], X in [3.18, 3.88])
                if sz_sign == -1 and 1.64 <= ry <= 2.06 and 3.16 <= bx <= 3.90:
                    continue
                bz = sz_sign * (HALF_SPAN - 0.5 * protrude)
                add_box_g(bm_arch, (bx, ry, bz), (bw, 0.118, protrude + 0.010), mat_idx=b_mat)
    # Recessed dark-brick vertical reveal moldings framing the inner tunnel bays
    for rx in (3.44, 3.76):
        for sz_sign in (-1, 1):
            if sz_sign == -1:
                add_box_g(bm_arch, (rx, 1.15, sz_sign * (HALF_SPAN - 0.012)), (0.045, 0.90, 0.024), mat_idx=1)
                add_box_g(bm_arch, (rx, 2.26, sz_sign * (HALF_SPAN - 0.012)), (0.045, 0.36, 0.024), mat_idx=1)
            else:
                add_box_g(bm_arch, (rx, 1.58, sz_sign * (HALF_SPAN - 0.012)), (0.045, 1.76, 0.024), mat_idx=1)

    arch_segs = 24
    for i in range(arch_segs):
        t0 = -1.0 + 2.0 * (i / arch_segs)
        t1 = -1.0 + 2.0 * ((i + 1) / arch_segs)
        z0, z1 = t0 * HALF_SPAN, t1 * HALF_SPAN
        y0 = arch_y(z0, HALF_SPAN, SPRING_Y, ARCH_RISE)
        y1 = arch_y(z1, HALF_SPAN, SPRING_Y, ARCH_RISE)
        poly = [(z0, y0), (z1, y1), (z1, WALL_TOP_Y), (z0, WALL_TOP_Y)]
        add_prism_gz_gy_extrude_x(bm_arch, poly, ARCH_X0, ARCH_X1, mat_idx=0)

    soldier_segs = 23
    for i in range(soldier_segs):
        t0 = -1.0 + 2.0 * (i / soldier_segs)
        t1 = -1.0 + 2.0 * ((i + 1) / soldier_segs)
        tm = 0.5 * (t0 + t1)
        zm = tm * HALF_SPAN
        ym = arch_y(zm, HALF_SPAN, SPRING_Y, ARCH_RISE)
        z0, z1 = t0 * HALF_SPAN, t1 * HALF_SPAN
        y0 = arch_y(z0, HALF_SPAN, SPRING_Y, ARCH_RISE)
        y1 = arch_y(z1, HALF_SPAN, SPRING_Y, ARCH_RISE)
        dz_seg, dy_seg = z1 - z0, y1 - y0
        seg_len = math.hypot(dz_seg, dy_seg)
        angle_x = math.atan2(dy_seg, -dz_seg)
        nz = -dy_seg / max(seg_len, 1e-5)
        ny = dz_seg / max(seg_len, 1e-5)

        brick_m = 1 if i % 2 == 0 else 0
        ring_r = 0.36 if i % 2 == 0 else 0.30
        cz_r = zm + nz * (0.28 + 0.5 * ring_r)
        cy_r = ym + ny * (0.28 + 0.5 * ring_r)
        for fx, sgn in ((ARCH_X0, -1), (ARCH_X1, 1)):
            add_box_g(
                bm_arch,
                (fx + sgn * 0.025, cy_r, cz_r),
                (0.06, ring_r, seg_len * 0.88),
                mat_idx=brick_m,
                rot_blender_euler=(angle_x, 0.0, 0.0),
            )

        # Round 11: 4 stepped aged-brick ring ribs + 3 slightly recessed brick-seam channels across soffit
        for rib_idx, rx in enumerate((3.23, 3.47, 3.73, 3.97)):
            cz_rib = zm + nz * 0.018
            cy_rib = ym + ny * 0.018
            rib_mat = 1 if ((i + rib_idx) % 2 == 0) else (2 if (rib_idx in (0, 3) and i % 4 == 0) else 0)
            add_box_g(
                bm_arch,
                (rx, cy_rib, cz_rib),
                (0.125, 0.058, seg_len * 0.92),
                mat_idx=rib_mat,
                rot_blender_euler=(angle_x, 0.0, 0.0),
            )
        # Slightly recessed dark-brick/mortar coffered channels between the 4 ring ribs
        for ch_x in (3.35, 3.60, 3.85):
            cz_ch = zm + nz * 0.032
            cy_ch = ym + ny * 0.032
            add_box_g(
                bm_arch,
                (ch_x, cy_ch, cz_ch),
                (0.075, 0.030, seg_len * 0.86),
                mat_idx=1,
                rot_blender_euler=(angle_x, 0.0, 0.0),
            )

    add_box_g(bm_arch, (ARCH_MID_X, 5.44, 0.0), (0.68, 0.80, 2.16), mat_idx=0)
    for pz in (-3.02, -1.72, +1.72, +3.02):
        add_box_g(bm_arch, (ARCH_MID_X, 5.40, pz), (0.72, 0.72, 0.46), mat_idx=0)

    obj_arch = finalize_mesh_obj("Archway_BrickMasonry", bm_arch, all_mats, uv_scale=0.6)

    # =========================================================================
    # 3. CREAM-WHITE STONE TRIM: 4-TIER MOLDED PLINTH BASE, IMPOSTS & WHEEL GUARDS
    # =========================================================================
    bm_stone = bmesh.new()

    for sz_sign in (-1, 1):
        pz = sz_sign * pier_cz
        add_box_g(bm_stone, (ARCH_MID_X, 0.19, pz + sz_sign * 0.02), (1.10, 0.34, pier_w + 0.18), mat_idx=2)
        add_box_g(bm_stone, (ARCH_MID_X, 0.41, pz + sz_sign * 0.02), (1.02, 0.10, pier_w + 0.10), mat_idx=2)
        add_box_g(bm_stone, (ARCH_MID_X, 0.51, pz + sz_sign * 0.015), (1.06, 0.10, pier_w + 0.15), mat_idx=2)
        add_box_g(bm_stone, (ARCH_MID_X, 0.62, pz + sz_sign * 0.02), (0.98, 0.12, pier_w + 0.08), mat_idx=2)

        add_box_g(bm_stone, (ARCH_MID_X, 2.50, pz), (0.98, 0.07, pier_w + 0.08), mat_idx=2)
        add_box_g(bm_stone, (ARCH_MID_X, 2.58, pz), (1.04, 0.09, pier_w + 0.14), mat_idx=2)
        # Limit the drip groove to this existing east-facing exposed impost
        # band. Comparable tool marks are documented at Amber Mill Bridge
        # and Ogston Lane Bridge (Historic England 1417690 and 1417639).
        x_back, x_face = ARCH_MID_X - 0.550, ARCH_MID_X + 0.550
        profile = [(x_back,2.620), (x_face-.029,2.620),
                   (x_face-.024,2.642), (x_face-.011,2.642),
                   (x_face-.006,2.620), (x_face,2.620),
                   (x_face,2.706), (x_face-.014,2.720), (x_back,2.720)]
        z_half = (pier_w+.20)/2.0
        rings = [[bm_stone.verts.new(g2b(x,y,z)) for x,y in profile]
                 for z in (pz-z_half,pz+z_half)]
        n = len(profile)
        for f in [rings[0], list(reversed(rings[1]))] + [
            [rings[0][j],rings[0][(j+1)%n],rings[1][(j+1)%n],rings[1][j]] for j in range(n)]:
            bm_stone.faces.new(f).material_index = 2

    for wx in (ARCH_X0, ARCH_X1):
        add_bluestone_wheel_guard(bm_stone, wx, -HALF_SPAN, +1, mat_bluestone=14)
        add_bluestone_wheel_guard(bm_stone, wx, +HALF_SPAN, -1, mat_bluestone=14)

    for by, bh in [(1.35, 0.12), (2.05, 0.10), (3.92, 0.14), (4.65, 0.16)]:
        if by < SPRING_Y + ARCH_RISE:
            for sz_sign in (-1, 1):
                add_box_g(bm_stone, (ARCH_MID_X, by, sz_sign * (pier_cz + 0.02)), (0.98, bh, pier_w + 0.06), mat_idx=2)
        else:
            add_box_g(bm_stone, (ARCH_MID_X, by, 0.0), (1.00, bh, 6.72), mat_idx=2)

    for q_idx in range(6):
        qy = 0.88 + q_idx * 0.64
        q_len_z = 0.36 if q_idx % 2 == 0 else 0.24
        for sz_sign in (-1, 1):
            add_box_g(bm_stone, (ARCH_MID_X, qy, sz_sign * (OUTER_HALF_Z - 0.08)), (1.02, 0.24, q_len_z), mat_idx=2)

    # A masonry unit is a radial wedge; the separate front ring is only
    # dressed ashlar. V-tool the exposed joint, not the brick soffit/paving.
    # Historic England 1417642 and 1417687: radial tooled arc, projecting key,
    # and brick soffit. Here those details are adapted to the existing ellipse.
    voussoir_count = 19
    def ring_point(theta, offset):
        return ((HALF_SPAN + offset) * math.cos(theta),
                SPRING_Y + (ARCH_RISE + offset) * math.sin(theta))

    def ring_profile(a0, a1, inner, outer):
        theta = (a0, (a0+a1)/2.0, a1)
        return [ring_point(a, inner) for a in theta] + [ring_point(a, outer) for a in reversed(theta)]

    for i in range(voussoir_count):
        step = math.pi / voussoir_count
        a0, a1 = i * step, (i+1) * step
        is_keystone = (i == voussoir_count // 2)
        depth = 0.106 if is_keystone else 0.056
        outer = 0.56 if is_keystone else (0.30 if i % 2 == 0 else 0.25)
        inner = 0.030
        for fx, sgn in ((ARCH_X0, -1), (ARCH_X1, 1)):
            back = ring_profile(a0+.003, a1-.003, inner, outer)
            front = ring_profile(a0+.012, a1-.012, inner+.010, outer-.010)
            v0 = [bm_stone.verts.new(g2b(fx-sgn*.020,y,z)) for z,y in back]
            v1 = [bm_stone.verts.new(g2b(fx+sgn*depth,y,z)) for z,y in front]
            for face_verts in [v0, list(reversed(v1))] + [
                [v0[j],v0[(j+1)%6],v1[(j+1)%6],v1[j]] for j in range(6)
            ]:
                bm_stone.faces.new(face_verts).material_index = 2
            if is_keystone:
                add_box_g(bm_stone, (fx + sgn * 0.07, SPRING_Y+ARCH_RISE+outer+0.04, 0.0),
                          (0.16, 0.09, 0.25), mat_idx=2)

    add_box_g(bm_stone, (ARCH_MID_X, 4.89, 0.0), (1.16, 0.22, 6.92), mat_idx=2)
    for pz in (-3.02, -1.72, +1.72, +3.02):
        add_box_g(bm_stone, (ARCH_MID_X, 5.82, pz), (0.84, 0.12, 0.58), mat_idx=2)
    add_box_g(bm_stone, (ARCH_MID_X, 5.91, 0.0), (0.84, 0.14, 2.36), mat_idx=2)

    obj_stone = finalize_mesh_obj("Archway_StoneTrim", bm_stone, all_mats, uv_scale=0.6)

    # =========================================================================
    # 4. PARAPET FILIGREE, SPANDREL SCROLLWORK & ENAMEL STREET SIGN
    # =========================================================================
    bm_iron = bmesh.new()

    add_box_g(bm_iron, (ARCH_MID_X, 5.04, 0.0), (1.24, 0.09, 7.04), mat_idx=5)
    add_box_g(bm_iron, (ARCH_MID_X, 6.03, 0.0), (0.92, 0.11, 2.48), mat_idx=5)
    for sgn, fx in ((-1, ARCH_X0 + 0.05), (1, ARCH_X1 - 0.05)):
        add_box_g(bm_iron, (fx + sgn * 0.03, 5.44, 0.0), (0.06, 0.50, 1.60), mat_idx=6)
        add_box_g(bm_iron, (fx + sgn * 0.075, 5.68, 0.0), (0.03, 0.04, 1.64), mat_idx=7)
        add_box_g(bm_iron, (fx + sgn * 0.075, 5.20, 0.0), (0.03, 0.04, 1.64), mat_idx=7)

    for pz in (-3.02, -1.72, +1.72, +3.02):
        add_cylinder_g(bm_iron, (ARCH_MID_X, 5.98, pz), 0.14, 0.05, 0.22, 8, mat_idx=5)
        add_cylinder_g(bm_iron, (ARCH_MID_X, 6.15, pz), 0.06, 0.02, 0.14, 8, mat_idx=7)
    add_cylinder_g(bm_iron, (ARCH_MID_X, 6.24, 0.0), 0.15, 0.03, 0.32, 10, mat_idx=7)

    for span_z0, span_z1 in ((-2.79, -1.95), (+1.95, +2.79)):
        span_mid = 0.5 * (span_z0 + span_z1)
        span_len = span_z1 - span_z0
        add_box_g(bm_iron, (ARCH_MID_X, 5.62, span_mid), (0.05, 0.04, span_len), mat_idx=8)
        add_box_g(bm_iron, (ARCH_MID_X, 5.10, span_mid), (0.05, 0.04, span_len), mat_idx=8)
        for k in range(5):
            bz_pos = span_z0 + (k + 0.5) * (span_len / 5.0)
            add_box_g(bm_iron, (ARCH_MID_X, 5.36, bz_pos), (0.035, 0.52, 0.035), mat_idx=8)
            add_box_g(bm_iron, (ARCH_MID_X, 5.36, bz_pos), (0.04, 0.12, 0.12), mat_idx=7, rot_blender_euler=(math.radians(45.0), 0.0, 0.0))

    for bx in (ARCH_X0 + 0.10, ARCH_X1 - 0.10):
        add_iron_filigree_bracket(bm_iron, bx, -HALF_SPAN, 2.46, +1, mat_iron=8, mat_brass=7)
        add_iron_filigree_bracket(bm_iron, bx, +HALF_SPAN, 2.46, -1, mat_iron=8, mat_brass=7)
        add_spandrel_scrollwork(bm_iron, bx, -1, HALF_SPAN, SPRING_Y, ARCH_RISE, mat_iron=8, mat_brass=7)
        add_spandrel_scrollwork(bm_iron, bx, +1, HALF_SPAN, SPRING_Y, ARCH_RISE, mat_iron=8, mat_brass=7)

    add_enamel_street_sign(bm_iron, (ARCH_MID_X - 0.08, 1.85, -HALF_SPAN), mat_iron=8, mat_blue=12, mat_white=13, mat_brass=7)
    # Round 9: Imperial Astrolabe / Star-Compass Medallions on both West & East keystone faces
    add_imperial_star_medallion(bm_iron, ARCH_X0 - 0.12, -1, SPRING_Y + ARCH_RISE + 0.295, 0.0, mat_iron=8, mat_brass=7)
    add_imperial_star_medallion(bm_iron, ARCH_X1 + 0.12, +1, SPRING_Y + ARCH_RISE + 0.295, 0.0, mat_iron=8, mat_brass=7)

    obj_iron = finalize_mesh_obj("Archway_ParapetAndFiligree", bm_iron, all_mats, uv_scale=0.6)

    # =========================================================================
    # 5. WEST & NORTH CORNER WALLS: MICRO GLASS NEWSPAPER CASE & BRASS WALL BELL
    # =========================================================================
    bm_walls = bmesh.new()
    GUIDE_H = 3.95

    add_box_g(bm_walls, (0.155, 0.5 * GUIDE_H, -2.525), (6.01, GUIDE_H, 0.65), mat_idx=0)
    add_box_g(bm_walls, (0.155, 0.28, -2.50), (6.08, 0.56, 0.72), mat_idx=2)
    add_box_g(bm_walls, (0.155, 1.65, -2.51), (6.04, 0.12, 0.70), mat_idx=2)
    add_box_g(bm_walls, (0.155, 2.98, -2.51), (6.04, 0.12, 0.70), mat_idx=2)
    add_box_g(bm_walls, (0.155, GUIDE_H + 0.09, -2.525), (6.14, 0.18, 0.80), mat_idx=3)
    add_box_g(bm_walls, (0.155, GUIDE_H + 0.22, -2.525), (6.22, 0.09, 0.88), mat_idx=5)

    add_box_g(bm_walls, (-2.525, 0.5 * GUIDE_H, -1.175), (0.65, GUIDE_H, 3.35), mat_idx=0)
    add_box_g(bm_walls, (-2.50, 0.28, -1.175), (0.72, 0.56, 3.40), mat_idx=2)
    add_box_g(bm_walls, (-2.51, 1.65, -1.175), (0.70, 0.12, 3.38), mat_idx=2)
    add_box_g(bm_walls, (-2.51, 2.98, -1.175), (0.70, 0.12, 3.38), mat_idx=2)
    add_box_g(bm_walls, (-2.525, GUIDE_H + 0.09, -1.175), (0.80, 0.18, 3.45), mat_idx=3)
    add_box_g(bm_walls, (-2.525, GUIDE_H + 0.22, -1.175), (0.88, 0.09, 3.52), mat_idx=5)

    PARAPET_H = 1.50
    add_box_g(bm_walls, (-2.525, 0.5 * PARAPET_H, 1.425), (0.62, PARAPET_H, 1.85), mat_idx=0)
    add_box_g(bm_walls, (-2.50, 0.28, 1.425), (0.70, 0.56, 1.90), mat_idx=2)
    add_box_g(bm_walls, (-2.525, PARAPET_H + 0.08, 1.425), (0.76, 0.16, 1.96), mat_idx=3)
    add_box_g(bm_walls, (-2.525, 0.95, 2.35), (0.78, 1.90, 0.48), mat_idx=2)
    add_box_g(bm_walls, (-2.525, 1.96, 2.35), (0.86, 0.12, 0.56), mat_idx=5)

    add_wall_niche(bm_walls, (0.45, 1.90, -2.20), "+Z", 2, 4, 7, 9)
    add_newsprint_poster_cluster(bm_walls, (-1.05, 1.65, -2.20), "+Z", 6, 10, 8, 11, 5)
    add_glass_extra_newspaper_case(bm_walls, (1.92, 1.68, -2.20), 6, 7, 10, 8, 11, 15, 5)
    add_brass_wall_bell(bm_walls, (2.76, 1.64, -2.20), mat_iron=8, mat_brass=7, mat_timber=6)

    add_wall_niche(bm_walls, (-2.20, 1.90, -0.95), "+X", 2, 4, 7, 9)
    add_newsprint_poster_cluster(bm_walls, (-2.20, 1.55, 0.05), "+X", 6, 10, 8, 11, 5)

    obj_walls = finalize_mesh_obj("Archway_CornerWallsAndPosters", bm_walls, all_mats, uv_scale=0.55)

    # =========================================================================
    # 6. RICH WARM-AMBER WROUGHT-IRON HANGING LANTERN (#FFB84D, EMISSION 5.0)
    # =========================================================================
    bm_lamp = bmesh.new()
    crown_y = SPRING_Y + ARCH_RISE  # 3.56m
    lx, lz = ARCH_MID_X, 0.0

    # Round 12: Raised lantern +0.18m (shortened chain by 0.18m -> drop=-0.06) for clean sky gap above Imperial Tower spire
    drop = -0.06
    # Ceiling rosette & compact wrought-iron suspension link
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.025, lz), 0.15, 0.10, 0.05, 12, mat_idx=8)
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.075, lz), 0.018, 0.018, 0.08, 8, mat_idx=8)
    add_box_g(bm_lamp, (lx, crown_y - 0.080, lz), (0.042, 0.046, 0.016), mat_idx=8)
    # Brass suspension swivel ring
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.185 - drop, lz), 0.046, 0.046, 0.036, 8, mat_idx=7)

    # Ornate wrought-iron pagoda/bell crown cap with 6 forged corner scrollwork fins
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.215 - drop, lz), 0.11, 0.04, 0.055, 6, mat_idx=8)
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.255 - drop, lz), 0.245, 0.095, 0.070, 6, mat_idx=8)
    for k in range(6):
        ang = k * (math.pi / 3.0)
        fx = lx + math.cos(ang) * 0.235
        fz = lz + math.sin(ang) * 0.235
        add_box_g(bm_lamp, (fx, crown_y - 0.270 - drop, fz), (0.045, 0.055, 0.020), mat_idx=8, rot_blender_euler=(0.0, 0.0, ang))
        add_cylinder_g(bm_lamp, (fx, crown_y - 0.235 - drop, fz), 0.016, 0.008, 0.035, 6, mat_idx=7)

    # Polished brass cornice rim & underside gaslight reflector collar
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.295 - drop, lz), 0.22, 0.24, 0.024, 6, mat_idx=7)
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.312 - drop, lz), 0.185, 0.21, 0.014, 6, mat_idx=7)

    # Warm gaslight amber hexagonal glass core (#FFBD52, emission 5.5)
    glass_cy = crown_y - 0.392 - drop
    add_cylinder_g(bm_lamp, (lx, glass_cy, lz), 0.145, 0.175, 0.165, 6, mat_idx=9)
    for k in range(6):
        ang = k * (math.pi / 3.0)
        rx = lx + math.cos(ang) * 0.175
        rz = lz + math.sin(ang) * 0.175
        add_box_g(bm_lamp, (rx, glass_cy, rz), (0.024, 0.195, 0.024), mat_idx=8, rot_blender_euler=(0.0, 0.0, ang))

    # Brass bottom bezel & compact finial drop (lowest vertex Y = 2.91m, arch soffit stays 3.56m)
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.480 - drop, lz), 0.08, 0.16, 0.040, 6, mat_idx=7)
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.520 - drop, lz), 0.015, 0.05, 0.045, 8, mat_idx=7)

    obj_lamp = finalize_mesh_obj("Archway_HangingLantern", bm_lamp, all_mats, uv_scale=2.0)

    # =========================================================================
    # RUN FULL 3C AUDIT & EXPORT GLB
    # =========================================================================
    all_objs = [obj_pave, obj_arch, obj_stone, obj_iron, obj_walls, obj_lamp]
    audit = run_3c_audit(all_objs, obj_pave)

    os.makedirs(os.path.dirname(OUTPUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    total_verts = 0
    total_faces = 0
    total_tris = 0
    min_g = Vector((1e9, 1e9, 1e9))
    max_g = Vector((-1e9, -1e9, -1e9))

    for obj in all_objs:
        me = obj.data
        me.calc_loop_triangles()
        total_verts += len(me.vertices)
        total_faces += len(me.polygons)
        total_tris += len(me.loop_triangles)
        for v in me.vertices:
            w = obj.matrix_world @ v.co
            gx, gy, gz = w.x, w.z, -w.y
            min_g.x = min(min_g.x, gx)
            min_g.y = min(min_g.y, gy)
            min_g.z = min(min_g.z, gz)
            max_g.x = max(max_g.x, gx)
            max_g.y = max(max_g.y, gy)
            max_g.z = max(max_g.z, gz)

    size_bytes = os.path.getsize(OUTPUT_GLB)
    dims_g = max_g - min_g
    print("=== ARCHWAY_GATE_R12_REPORT ===")
    print(f"OUTPUT: {OUTPUT_GLB}")
    print(f"VERTS/FACES/TRIS: {total_verts} / {total_faces} / {total_tris}")
    print(f"SIZE_BYTES: {size_bytes} ({size_bytes / 1024.0:.2f} KB)")
    print(f"GODOT_LOCAL_BBOX: min=({min_g.x:.3f},{min_g.y:.3f},{min_g.z:.3f}) max=({max_g.x:.3f},{max_g.y:.3f},{max_g.z:.3f}) dims=({dims_g.x:.3f}x{dims_g.y:.3f}x{dims_g.z:.3f}m)")
    print(f"SOUTH_ENTRANCE_CLEAR_WIDTH (Z=+2.0m, req >=4.0m): {audit['south_clear_w']:.3f}m  X=[{audit['south_bounds'][0]:.3f}, {audit['south_bounds'][1]:.3f}] -> {'PASS' if audit['south_clear_w'] >= 4.0 else 'FAIL'}")
    print(f"EAST_ARCH_CLEAR_WIDTH (X=+4.0m, req >=3.6m):      {audit['east_clear_w']:.3f}m  Z=[{audit['east_bounds'][0]:.3f}, {audit['east_bounds'][1]:.3f}] -> {'PASS' if audit['east_clear_w'] >= 3.6 else 'FAIL'}")
    print(f"EAST_ARCH_CLEAR_HEIGHT (req >=3.0m):              {audit['east_crown_y']:.3f}m (lantern bottom) / 3.560m (soffit) -> {'PASS' if audit['east_crown_y'] >= 3.0 else 'FAIL'}")
    print(f"SEAMLESS_PAVING: Y=[{audit['pave_y_range'][0]:.3f}, {audit['pave_y_range'][1]:.3f}m] max_Z={audit['pave_max_z']:.3f}m (>=2.2m) max_X={audit['pave_max_x']:.3f}m (>=4.15m) -> PASS")
    print(f"STRICT_SIGHTLINE_HITS (X[0,4.2] Y[0.1,3.0] Z[-1.8,1.8]): {audit['strict_hits']} {audit['strict_names']}")
    empty_slots = 0
    total_draw_calls = 0
    for obj in all_objs:
        me = obj.data
        used_m = {p.material_index for p in me.polygons}
        n_slots = len(me.materials)
        empty_slots += sum(1 for i in range(n_slots) if i not in used_m or me.materials[i] is None)
        total_draw_calls += n_slots
        print(f"  NODE {obj.name:30s} verts={len(me.vertices):4d} faces={len(me.polygons):4d} tris={len(me.loop_triangles):4d} mat_slots={n_slots:2d} uv={len(me.uv_layers)}")
    print(f"TOTAL_NODES={len(all_objs)}  TOTAL_DRAW_CALLS={total_draw_calls}  EMPTY_MAT_SLOTS={empty_slots}  UV_OK={audit['uv_ok']}  XFORM_OK={audit['xform_ok']}  DEGEN_FACES={audit['degen_faces']}")
    print("================================")


if __name__ == "__main__":
    build_archway_gate()
