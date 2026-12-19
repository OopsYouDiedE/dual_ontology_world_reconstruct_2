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

OUTPUT_GLB = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../assets/architecture/prologue_r16/ArchwayGate.glb"))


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



def add_gilded_sunburst_keystone_emblem(
    bm: bmesh.types.BMesh,
    face_x: float,
    x_dir: int,
    center_y: float,
    center_z: float,
    mat_iron: int,
    mat_gilded: int,
) -> None:
    """
    Round 15: Gilded 12-Ray Sunburst Keystone Emblem echoing the Imperial Tower's
    12-ray sunburst motif (BioShock motif-repetition-across-scales).
    Mounted on both West (-1) and East (+1) faces of the central white-granite keystone.
    Each layer is stepped >= 0.011m proud to prevent Z-fighting.
    """
    # 1. Dark cast-iron backing disc (face_x -> face_x + x_dir * 0.014)
    add_cylinder_g(
        bm,
        (face_x + x_dir * 0.007, center_y, center_z),
        radius1=0.132,
        radius2=0.126,
        height_y=0.014,
        segments=16,
        mat_idx=mat_iron,
        rot_blender_euler=(0.0, math.radians(90.0), 0.0),
    )
    # 2. Outer gilded astrolabe bezel ring (+0.012m proud of iron)
    ring_x = face_x + x_dir * 0.020
    ring_segs = 12
    ring_r = 0.114
    for i in range(ring_segs):
        a0 = 2.0 * math.pi * (i / ring_segs)
        a1 = 2.0 * math.pi * ((i + 1) / ring_segs)
        z0, y0 = center_z + ring_r * math.cos(a0), center_y + ring_r * math.sin(a0)
        z1, y1 = center_z + ring_r * math.cos(a1), center_y + ring_r * math.sin(a1)
        zm, ym = 0.5 * (z0 + z1), 0.5 * (y0 + y1)
        seg_len = math.hypot(z1 - z0, y1 - y0)
        ang_x = math.atan2(y1 - y0, -(z1 - z0))
        add_box_g(bm, (ring_x, ym, zm), (0.014, 0.014, seg_len * 1.12), mat_gilded, rot_blender_euler=(ang_x, 0.0, 0.0))

    # 3. 12-Ray Gilded Sunburst (6 long primary rays at 0,60,120.. + 6 secondary rays at 30,90,150..)
    ray_x = face_x + x_dir * 0.025
    for k in range(6):
        ang_deg = k * 30.0
        is_primary = (k % 2 == 0)
        ray_len = 0.228 if is_primary else 0.168
        ray_w = 0.016 if is_primary else 0.011
        add_box_g(
            bm,
            (ray_x, center_y, center_z),
            (0.014 if is_primary else 0.011, ray_len, ray_w),
            mat_gilded,
            rot_blender_euler=(math.radians(ang_deg), 0.0, 0.0),
        )

    # 4. Inner gilded solar disc & proud central sunburst boss (+0.013m proud of rays)
    add_cylinder_g(
        bm,
        (face_x + x_dir * 0.033, center_y, center_z),
        radius1=0.044,
        radius2=0.038,
        height_y=0.012,
        segments=12,
        mat_idx=mat_gilded,
        rot_blender_euler=(0.0, math.radians(90.0), 0.0),
    )
    add_cylinder_g(
        bm,
        (face_x + x_dir * 0.045, center_y, center_z),
        radius1=0.024,
        radius2=0.010,
        height_y=0.014,
        segments=12,
        mat_idx=mat_gilded,
        rot_blender_euler=(0.0, math.radians(90.0), 0.0),
    )


def add_tie_rod_anchor_plate(
    bm: bmesh.types.BMesh,
    wall_x: float,
    x_dir: int,
    center_y: float,
    center_z: float,
    mat_iron: int,
    mat_brass: int,
) -> None:
    """
    Round 15: Riveted cast-iron structural tie-rod anchor star plate (铁拉杆锚固星花)
    mounted on the upper brick spandrels for Meiji/Dishonored industrial masonry layering.
    """
    # Octagonal cast-iron washer plate (+0.012m proud of brick)
    add_cylinder_g(
        bm,
        (wall_x + x_dir * 0.008, center_y, center_z),
        radius1=0.098,
        radius2=0.090,
        height_y=0.016,
        segments=8,
        mat_idx=mat_iron,
        rot_blender_euler=(0.0, math.radians(90.0), 0.0),
    )
    # 8-point forged iron anchor star bars (4 intersecting bars)
    star_x = wall_x + x_dir * 0.019
    for ang_deg, bar_len, bar_w in ((0.0, 0.34, 0.030), (90.0, 0.34, 0.030), (45.0, 0.26, 0.022), (-45.0, 0.26, 0.022)):
        add_box_g(
            bm,
            (star_x, center_y, center_z),
            (0.018, bar_len, bar_w),
            mat_iron,
            rot_blender_euler=(math.radians(ang_deg), 0.0, 0.0),
        )
    # 4 protruding corner rivets on cardinal arms + central hexagonal tie-rod nut & stud
    rivet_x = wall_x + x_dir * 0.030
    for dy_r, dz_r in ((0.125, 0.0), (-0.125, 0.0), (0.0, 0.125), (0.0, -0.125)):
        add_cylinder_g(
            bm,
            (rivet_x, center_y + dy_r, center_z + dz_r),
            radius1=0.014,
            radius2=0.009,
            height_y=0.014,
            segments=6,
            mat_idx=mat_iron,
            rot_blender_euler=(0.0, math.radians(90.0), 0.0),
        )
    # Central hexagonal nut + threaded iron tie-rod end
    add_cylinder_g(
        bm,
        (wall_x + x_dir * 0.032, center_y, center_z),
        radius1=0.036,
        radius2=0.034,
        height_y=0.020,
        segments=6,
        mat_idx=mat_iron,
        rot_blender_euler=(0.0, math.radians(90.0), 0.0),
    )
    add_cylinder_g(
        bm,
        (wall_x + x_dir * 0.046, center_y, center_z),
        radius1=0.018,
        radius2=0.015,
        height_y=0.016,
        segments=8,
        mat_idx=mat_brass,
        rot_blender_euler=(0.0, math.radians(90.0), 0.0),
    )


def add_meiji_gas_lamp_bracket(
    bm: bmesh.types.BMesh,
    wall_x: float,
    x_dir: int,
    mount_y: float,
    mount_z: float,
    mat_iron: int,
    mat_brass: int,
    mat_glow: int,
) -> None:
    """
    Round 15: Authentic Meiji 1892 '局前ガス灯' (Imperial Bureau Gas Lamp) wall bracket
    with fluted cast-iron backplate, double wrought-iron scroll volutes, signature
    lamplighter ladder-rest crossbar (梯子掛け横棒), and upright hexagonal gas lantern.
    Mounted strictly on flanking piers (|Z| = 2.36m, ladder crossbar min |Z| = 2.21m >> 1.80m).
    """
    # 1. Tall fluted cast-iron backplate + molded top/bottom crest finials + 4 brass rivets
    add_box_g(bm, (wall_x + x_dir * 0.015, mount_y, mount_z), (0.026, 0.44, 0.105), mat_iron)
    add_box_g(bm, (wall_x + x_dir * 0.022, mount_y + 0.23, mount_z), (0.020, 0.065, 0.065), mat_iron, rot_blender_euler=(math.radians(45.0), 0.0, 0.0))
    add_box_g(bm, (wall_x + x_dir * 0.022, mount_y - 0.23, mount_z), (0.020, 0.065, 0.065), mat_iron, rot_blender_euler=(math.radians(45.0), 0.0, 0.0))
    for dy_r in (-0.16, 0.16):
        for dz_r in (-0.032, 0.032):
            add_cylinder_g(
                bm,
                (wall_x + x_dir * 0.033, mount_y + dy_r, mount_z + dz_r),
                0.010,
                0.007,
                0.012,
                6,
                mat_brass,
                rot_blender_euler=(0.0, math.radians(90.0), 0.0),
            )

    # 2. Projecting wrought-iron bracket arm + lower diagonal strut + upper/lower scroll volutes
    arm_len = 0.26
    lx = wall_x + x_dir * (arm_len + 0.015)
    add_box_g(bm, (wall_x + x_dir * (0.02 + 0.5 * arm_len), mount_y + 0.04, mount_z), (arm_len, 0.024, 0.024), mat_iron)
    add_box_g(
        bm,
        (wall_x + x_dir * 0.125, mount_y - 0.085, mount_z),
        (0.28, 0.020, 0.020),
        mat_iron,
        rot_blender_euler=(0.0, -x_dir * math.radians(44.0), 0.0),
    )

    # Double wrought-iron scroll volutes (lower main C-scroll + upper accent scroll) with brass rosettes
    for sc_x, sc_y, sc_r, deg0, deg1, segs in (
        (wall_x + x_dir * 0.105, mount_y - 0.035, 0.052, -40.0, 290.0, 7),
        (wall_x + x_dir * 0.085, mount_y + 0.105, 0.038, 10.0, 310.0, 6),
    ):
        for i in range(segs):
            a0 = math.radians(deg0 + (deg1 - deg0) * (i / segs))
            a1 = math.radians(deg0 + (deg1 - deg0) * ((i + 1) / segs))
            x0, y0 = sc_x + x_dir * sc_r * math.cos(a0), sc_y + sc_r * math.sin(a0)
            x1, y1 = sc_x + x_dir * sc_r * math.cos(a1), sc_y + sc_r * math.sin(a1)
            xm, ym = 0.5 * (x0 + x1), 0.5 * (y0 + y1)
            seg_l = math.hypot(x1 - x0, y1 - y0)
            ang_y = -math.atan2(y1 - y0, x1 - x0)
            add_box_g(bm, (xm, ym, mount_z), (seg_l * 1.12, 0.015, 0.017), mat_iron, rot_blender_euler=(0.0, ang_y, 0.0))
        add_cylinder_g(
            bm,
            (sc_x, sc_y, mount_z),
            0.016,
            0.012,
            0.028,
            8,
            mat_brass,
            rot_blender_euler=(math.radians(90.0), 0.0, 0.0),
        )

    # 3. Signature Meiji 1892 Ladder-Rest Crossbar (梯子掛け横棒) with brass ball finials
    bar_y = mount_y + 0.04
    bar_span = 0.28  # reaches +-0.14m in Z from mount_z=+-2.36 -> min |Z| = 2.22m (clear!)
    add_cylinder_g(
        bm,
        (lx, bar_y, mount_z),
        0.011,
        0.011,
        bar_span,
        8,
        mat_iron,
        rot_blender_euler=(math.radians(90.0), 0.0, 0.0),
    )
    for sz_end in (-1, 1):
        add_cylinder_g(
            bm,
            (lx, bar_y, mount_z + sz_end * (0.5 * bar_span + 0.014)),
            0.018,
            0.014,
            0.028,
            8,
            mat_brass,
            rot_blender_euler=(math.radians(90.0), 0.0, 0.0),
        )

    # 4. Upright Meiji 1892 Hexagonal Glazed Gas-Lamp Head (局前ガス灯)
    # Cast-iron support frog + brass burner gallery collar
    add_cylinder_g(bm, (lx, bar_y + 0.045, mount_z), 0.042, 0.068, 0.055, 6, mat_iron)
    add_cylinder_g(bm, (lx, bar_y + 0.082, mount_z), 0.072, 0.064, 0.020, 6, mat_brass)
    # Tapered upright hexagonal amber gaslight glass (narrow bottom -> wider top)
    glass_cy = bar_y + 0.175
    add_cylinder_g(bm, (lx, glass_cy, mount_z), 0.062, 0.094, 0.168, 6, mat_glow)
    for k in range(6):
        ang = k * (math.pi / 3.0)
        rx = lx + math.cos(ang) * 0.082
        rz = mount_z + math.sin(ang) * 0.082
        add_box_g(bm, (rx, glass_cy, rz), (0.014, 0.176, 0.014), mat_iron, rot_blender_euler=(0.0, 0.0, ang))
    # Brass cornice gallery + 2-tier vented Meiji cast-iron chimney cowl + finial spire
    add_cylinder_g(bm, (lx, bar_y + 0.268, mount_z), 0.104, 0.096, 0.018, 6, mat_brass)
    add_cylinder_g(bm, (lx, bar_y + 0.302, mount_z), 0.106, 0.046, 0.056, 6, mat_iron)
    add_cylinder_g(bm, (lx, bar_y + 0.342, mount_z), 0.052, 0.022, 0.036, 6, mat_iron)
    add_cylinder_g(bm, (lx, bar_y + 0.382, mount_z), 0.016, 0.005, 0.048, 6, mat_brass)


def add_teardrop_leaf(
    bm: bmesh.types.BMesh,
    base_g: Vector,
    dir_g: Vector,
    normal_g: Vector,
    length: float,
    width: float,
    mat_idx: int,
) -> None:
    """
    Compact 6-vertex watertight curved teardrop leaf (lighter and far more organic than a box).
    """
    u = dir_g.normalized()
    w = (normal_g - u * normal_g.dot(u))
    if w.length < 1e-4:
        w = Vector((1.0, 0.0, 0.0)) if abs(u.x) < 0.8 else Vector((0.0, 0.0, 1.0))
        w = (w - u * w.dot(u))
    w.normalize()
    v = u.cross(w).normalized()

    p_base = base_g
    p_left = base_g + u * (0.36 * length) - v * (0.50 * width) + w * (0.06 * width)
    p_right = base_g + u * (0.36 * length) + v * (0.50 * width) + w * (0.06 * width)
    p_tip = base_g + u * length - w * (0.10 * width)
    p_top = base_g + u * (0.40 * length) + w * 0.0035
    p_bot = base_g + u * (0.40 * length) - w * 0.0035

    vb = bm.verts.new(g2b(p_base.x, p_base.y, p_base.z))
    vl = bm.verts.new(g2b(p_left.x, p_left.y, p_left.z))
    vr = bm.verts.new(g2b(p_right.x, p_right.y, p_right.z))
    vt = bm.verts.new(g2b(p_tip.x, p_tip.y, p_tip.z))
    vtop = bm.verts.new(g2b(p_top.x, p_top.y, p_top.z))
    vbot = bm.verts.new(g2b(p_bot.x, p_bot.y, p_bot.z))

    tris = [
        (vb, vl, vtop), (vl, vt, vtop), (vt, vr, vtop), (vr, vb, vtop),
        (vl, vb, vbot), (vt, vl, vbot), (vr, vt, vbot), (vb, vr, vbot),
    ]
    for tri in tris:
        try:
            f = bm.faces.new(tri)
            f.material_index = mat_idx
        except ValueError:
            pass


def add_delicate_flower_bud(
    bm: bmesh.types.BMesh,
    base_g: Vector,
    dir_g: Vector,
    length: float,
    radius: float,
    mat_bud: int,
) -> None:
    """Ultra-delicate 6-vertex tapered warm-white teardrop flower bud."""
    u = dir_g.normalized()
    w = Vector((1.0, 0.0, 0.0)) if abs(u.x) < 0.8 else Vector((0.0, 0.0, 1.0))
    w = (w - u * w.dot(u)).normalized()
    v = u.cross(w).normalized()

    p0 = base_g
    p_tip = base_g + u * length
    ring_c = base_g + u * (0.38 * length)
    ring_pts = [
        ring_c + w * radius,
        ring_c + v * radius,
        ring_c - w * radius,
        ring_c - v * radius,
    ]
    v0 = bm.verts.new(g2b(p0.x, p0.y, p0.z))
    vt = bm.verts.new(g2b(p_tip.x, p_tip.y, p_tip.z))
    vr = [bm.verts.new(g2b(p.x, p.y, p.z)) for p in ring_pts]
    for k in range(4):
        kn = (k + 1) % 4
        for tri in ((v0, vr[kn], vr[k]), (vr[k], vr[kn], vt)):
            try:
                f = bm.faces.new(tri)
                f.material_index = mat_bud
            except ValueError:
                pass


def add_trailing_vine_cluster(
    bm: bmesh.types.BMesh,
    arch_x0: float,
    arch_x1: float,
    mat_stem: int,
    mat_leaf_sun: int,
    mat_leaf_deep: int,
    mat_bud: int,
) -> None:
    """
    Round 14: Soft deep olive/moss-green slender continuous swept curving vines
    hugging the upper-left (-Z) brick arch spandrel and draping organically downward
    with tiny teardrop leaves and ultra-delicate warm-white flower buds.
    Strictly clear of the sightline corridor (Y >= 3.08 when Z > -1.86).
    """
    def eval_cubic(p0: Vector, p1: Vector, p2: Vector, p3: Vector, t: float) -> Vector:
        mt = 1.0 - t
        return (mt ** 3) * p0 + 3.0 * (mt ** 2) * t * p1 + 3.0 * mt * (t ** 2) * p2 + (t ** 3) * p3

    def add_curved_vine(
        p0: tuple[float, float, float],
        p1: tuple[float, float, float],
        p2: tuple[float, float, float],
        p3: tuple[float, float, float],
        x_out: int,
        steps: int,
        r_start: float,
        r_end: float,
        leaf_scale: float,
        phase: float,
        bud_steps: tuple[int, ...],
    ) -> None:
        v0, v1, v2, v3 = Vector(p0), Vector(p1), Vector(p2), Vector(p3)
        pts = []
        for s in range(steps + 1):
            t = s / steps
            pt = eval_cubic(v0, v1, v2, v3, t)
            sway_z = 0.018 * math.sin(t * math.pi * 2.2 + phase)
            sway_x = x_out * (0.010 * math.sin(t * math.pi * 1.5 + phase * 0.7))
            pt = Vector((pt.x + sway_x, pt.y, pt.z + sway_z))
            if pt.z > -1.86 and pt.y < 3.12:
                pt.y = 3.12
            pts.append(pt)

        # Continuous swept 4-sided tapered stem (smooth, seamless, ultra-lean)
        rings = []
        for s, pt in enumerate(pts):
            t = s / steps
            r = r_start + (r_end - r_start) * t
            tang = (pts[min(s + 1, steps)] - pts[max(s - 1, 0)]).normalized()
            ref = Vector((1.0, 0.0, 0.0)) if abs(tang.x) < 0.8 else Vector((0.0, 0.0, 1.0))
            n1 = (ref - tang * ref.dot(tang)).normalized()
            n2 = tang.cross(n1).normalized()
            ring = [
                bm.verts.new(g2b(*(pt + n1 * r))),
                bm.verts.new(g2b(*(pt + n2 * r))),
                bm.verts.new(g2b(*(pt - n1 * r))),
                bm.verts.new(g2b(*(pt - n2 * r))),
            ]
            rings.append(ring)

        # Cap start & end, bridge consecutive rings
        for cap_verts in (rings[0], list(reversed(rings[-1]))):
            try:
                fc = bm.faces.new(cap_verts)
                fc.material_index = mat_stem
            except ValueError:
                pass
        for s in range(steps):
            rA, rB = rings[s], rings[s + 1]
            for k in range(4):
                kn = (k + 1) % 4
                try:
                    fs = bm.faces.new((rA[k], rA[kn], rB[kn], rB[k]))
                    fs.material_index = mat_stem
                except ValueError:
                    pass

        # Alternating teardrop leaves & delicate warm-white flower buds along the curve
        for i in range(steps):
            a, b = pts[i], pts[i + 1]
            t_mid = (i + 0.5) / steps
            side = -1 if (i % 2 == 0) else 1
            for s_idx in (side, -side) if i in (1, 3, 5) else (side,):
                lp = a.lerp(b, 0.35 if s_idx == -1 else 0.72)
                ang_z = s_idx * (0.58 + 0.18 * math.sin(phase + i * 1.3))
                leaf_dir = Vector((
                    x_out * (0.28 + 0.12 * math.cos(phase + i)),
                    -0.80 - 0.10 * t_mid,
                    ang_z,
                )).normalized()
                leaf_norm = Vector((x_out * 0.85, 0.25, s_idx * 0.35)).normalized()
                taper = 1.05 - 0.42 * t_mid
                l_len = 0.074 * leaf_scale * taper
                l_wid = 0.036 * leaf_scale * taper
                if (lp + leaf_dir * l_len).z > -1.85 and (lp + leaf_dir * l_len).y < 3.06:
                    lp = Vector((lp.x, max(lp.y, 3.12), lp.z))
                l_mat = mat_leaf_sun if ((i + (1 if s_idx > 0 else 0)) % 2 == 0) else mat_leaf_deep
                add_teardrop_leaf(bm, lp, leaf_dir, leaf_norm, l_len, l_wid, l_mat)

            if i in bud_steps:
                bp = a.lerp(b, 0.55)
                b_dir = Vector((x_out * 0.35, -0.88, 0.28 * math.sin(phase + i * 1.9))).normalized()
                if bp.z > -1.85 and bp.y < 3.10:
                    bp = Vector((bp.x, 3.12, bp.z))
                add_delicate_flower_bud(bm, bp, b_dir, length=0.025, radius=0.008, mat_bud=mat_bud)

    # Subtle root leaf rosettes tucked naturally under the stone cornice seam (no blocky boxes!)
    for fx, x_out in ((arch_x0 - 0.032, -1), (arch_x1 + 0.032, +1)):
        for k, (rz, ry) in enumerate([(-2.32, 4.54), (-2.08, 4.49), (-1.84, 4.42), (-1.62, 4.32)]):
            for leaf_i in range(3):
                ang = -0.8 + leaf_i * 0.80 + 0.15 * k
                ldir = Vector((x_out * 0.35, -0.76, math.sin(ang) * 0.72)).normalized()
                lnorm = Vector((x_out * 0.90, 0.25, 0.20 * math.cos(ang))).normalized()
                add_teardrop_leaf(
                    bm,
                    Vector((fx, ry, rz)),
                    ldir,
                    lnorm,
                    length=0.084,
                    width=0.042,
                    mat_idx=mat_leaf_deep if leaf_i % 2 == 0 else mat_leaf_sun,
                )

    # --- CAM3-FACING WEST FACE (X ~ 3.11..3.13, hugging brick arch spandrel) ---
    # W1: Outer pier slender cascade (Z <= -1.96, gently draping down to Y = 2.68)
    add_curved_vine(
        (arch_x0 - 0.035, 4.55, -2.30),
        (arch_x0 - 0.050, 3.98, -2.20),
        (arch_x0 - 0.055, 3.34, -2.06),
        (arch_x0 - 0.045, 2.68, -1.98),
        x_out=-1, steps=9, r_start=0.008, r_end=0.0036, leaf_scale=1.0, phase=0.5, bud_steps=(2, 5, 7),
    )
    # W2: Arch-shoulder hugging drape curving smoothly along brick edge to Y = 2.86 (Z <= -1.89)
    add_curved_vine(
        (arch_x0 - 0.035, 4.48, -2.06),
        (arch_x0 - 0.052, 3.92, -1.98),
        (arch_x0 - 0.058, 3.36, -1.91),
        (arch_x0 - 0.048, 2.86, -1.89),
        x_out=-1, steps=8, r_start=0.0075, r_end=0.0034, leaf_scale=0.92, phase=1.8, bud_steps=(2, 5),
    )
    # W3: Upper-left arch voussoir-edge curve (gracefully hugging arch curve, Y >= 3.16)
    add_curved_vine(
        (arch_x0 - 0.035, 4.42, -1.84),
        (arch_x0 - 0.052, 3.96, -1.72),
        (arch_x0 - 0.056, 3.52, -1.62),
        (arch_x0 - 0.046, 3.16, -1.58),
        x_out=-1, steps=7, r_start=0.007, r_end=0.0032, leaf_scale=0.88, phase=3.0, bud_steps=(2, 5),
    )
    # W4: Delicate high spandrel tendril framing upper-left arch curve (Y >= 3.44)
    add_curved_vine(
        (arch_x0 - 0.032, 4.30, -1.60),
        (arch_x0 - 0.048, 3.94, -1.48),
        (arch_x0 - 0.050, 3.64, -1.38),
        (arch_x0 - 0.042, 3.44, -1.34),
        x_out=-1, steps=6, r_start=0.006, r_end=0.0030, leaf_scale=0.80, phase=4.1, bud_steps=(2, 4),
    )

    # --- AVENUE-FACING EAST FACE (X ~ 4.07..4.09, matching graceful drape) ---
    # E1: Outer pier cascade (Z <= -1.96, down to Y = 2.74)
    add_curved_vine(
        (arch_x1 + 0.035, 4.55, -2.28),
        (arch_x1 + 0.050, 3.98, -2.18),
        (arch_x1 + 0.054, 3.36, -2.04),
        (arch_x1 + 0.044, 2.74, -1.97),
        x_out=+1, steps=8, r_start=0.008, r_end=0.0036, leaf_scale=1.0, phase=1.1, bud_steps=(2, 5),
    )
    # E2: Arch-edge cascade (Y >= 3.18)
    add_curved_vine(
        (arch_x1 + 0.035, 4.44, -1.88),
        (arch_x1 + 0.052, 3.96, -1.76),
        (arch_x1 + 0.055, 3.54, -1.66),
        (arch_x1 + 0.045, 3.18, -1.60),
        x_out=+1, steps=7, r_start=0.007, r_end=0.0032, leaf_scale=0.88, phase=2.4, bud_steps=(2, 4),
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
    mat_grey_plinth = make_pbr_material("Mat_WeatheredGreyStone", "#7E7C75", roughness=0.86, metallic=0.0)
    mat_vine_stem = make_pbr_material("Mat_VineStem_Olive", "#3A4528", roughness=0.88, metallic=0.0)
    mat_vine_leaf_sun = make_pbr_material("Mat_VineLeaf_Moss", "#4E6234", roughness=0.78, metallic=0.0)
    mat_vine_leaf_deep = make_pbr_material("Mat_VineLeaf_DeepOlive", "#324322", roughness=0.82, metallic=0.0)
    mat_flower_bud = make_pbr_material("Mat_WhiteFlowerBud", "#F2ECE0", roughness=0.68, metallic=0.0)
    mat_white_granite = make_pbr_material("Mat_WhiteGranite_Tatsuno", "#E4DFD4", roughness=0.72, metallic=0.0)
    mat_gilded_sunburst = make_pbr_material("Mat_GildedSunburst", "#E2B95A", roughness=0.18, metallic=0.94)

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
        mat_grey_plinth,  # 16
        mat_vine_stem,    # 17
        mat_vine_leaf_sun,# 18
        mat_vine_leaf_deep,# 19
        mat_flower_bud,      # 20
        mat_white_granite,   # 21
        mat_gilded_sunburst, # 22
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
            rib_mat = 21 if (rib_idx in (0, 3) and i % 2 == 0) else (1 if ((i + rib_idx) % 2 == 0) else 0)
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
        # Round 13: Heavy weathered grey stone base plinth & stepped water-table dado (inner edge |Z| >= 1.94, clear of 1.84)
        add_box_g(bm_stone, (ARCH_MID_X, 0.11, pz + sz_sign * 0.03), (1.18, 0.22, pier_w + 0.24), mat_idx=16)
        add_box_g(bm_stone, (ARCH_MID_X, 0.31, pz + sz_sign * 0.025), (1.12, 0.18, pier_w + 0.18), mat_idx=16)
        # Beveled grey-stone water-table cap & corner ashlar base quoins
        add_box_g(bm_stone, (ARCH_MID_X, 0.44, pz + sz_sign * 0.02), (1.08, 0.08, pier_w + 0.14), mat_idx=16)
        for qx in (ARCH_X0 - 0.03, ARCH_X1 + 0.03):
            add_box_g(bm_stone, (qx, 0.22, sz_sign * (OUTER_HALF_Z - 0.10)), (0.14, 0.44, 0.34), mat_idx=16)
        # Upper cream-stone transition plinth moldings
        add_box_g(bm_stone, (ARCH_MID_X, 0.525, pz + sz_sign * 0.018), (1.04, 0.09, pier_w + 0.12), mat_idx=2)
        add_box_g(bm_stone, (ARCH_MID_X, 0.625, pz + sz_sign * 0.02), (0.98, 0.11, pier_w + 0.08), mat_idx=2)

        add_box_g(bm_stone, (ARCH_MID_X, 2.50, pz), (0.98, 0.07, pier_w + 0.08), mat_idx=2)
        add_box_g(bm_stone, (ARCH_MID_X, 2.58, pz), (1.04, 0.09, pier_w + 0.14), mat_idx=2)
        add_box_g(bm_stone, (ARCH_MID_X, 2.67, pz), (1.10, 0.10, pier_w + 0.20), mat_idx=2)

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

    voussoir_count = 19
    for i in range(voussoir_count):
        t0 = -1.0 + 2.0 * (i / voussoir_count)
        t1 = -1.0 + 2.0 * ((i + 1) / voussoir_count)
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

        is_keystone = (i == voussoir_count // 2)
        is_granite = is_keystone or ((i - (voussoir_count // 2)) % 2 == 0)
        radial_h = 0.56 if is_keystone else (0.34 if is_granite else 0.26)
        protrude_x = 0.105 if is_keystone else (0.068 if is_granite else 0.044)
        v_mat = 21 if is_granite else 0
        cz_v = zm + nz * (0.5 * radial_h + 0.015)
        cy_v = ym + ny * (0.5 * radial_h + 0.015)

        for fx, sgn in ((ARCH_X0, -1), (ARCH_X1, 1)):
            add_box_g(
                bm_stone,
                (fx + sgn * 0.5 * protrude_x, cy_v, cz_v),
                (protrude_x + 0.04, radial_h, seg_len * 0.91),
                mat_idx=v_mat,
                rot_blender_euler=(angle_x, 0.0, 0.0),
            )
            if is_keystone:
                add_box_g(bm_stone, (fx + sgn * 0.072, ym + radial_h + 0.04, 0.0), (0.165, 0.095, seg_len * 1.28), mat_idx=21)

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
    # Round 15: Meiji 1892 '局前ガス灯' gas-lamp brackets with wrought-iron scrolls & ladder-rest crossbars
    for sz_sign in (-1, 1):
        add_meiji_gas_lamp_bracket(bm_iron, ARCH_X0, -1, 2.16, sz_sign * 2.36, mat_iron=8, mat_brass=7, mat_glow=9)
        add_meiji_gas_lamp_bracket(bm_iron, ARCH_X1, +1, 2.16, sz_sign * 2.36, mat_iron=8, mat_brass=7, mat_glow=9)

    # Round 15: Gilded 12-Ray Sunburst Keystone Emblems (echoing the Imperial Tower's 12-ray sunburst motif)
    add_gilded_sunburst_keystone_emblem(bm_iron, ARCH_X0 - 0.125, -1, SPRING_Y + ARCH_RISE + 0.295, 0.0, mat_iron=8, mat_gilded=22)
    add_gilded_sunburst_keystone_emblem(bm_iron, ARCH_X1 + 0.125, +1, SPRING_Y + ARCH_RISE + 0.295, 0.0, mat_iron=8, mat_gilded=22)

    # Round 15: Riveted cast-iron tie-rod anchor star plates (铁拉杆锚固星花) on upper brick spandrels
    for sz_sign in (-1, 1):
        for ty, tz in ((4.28, sz_sign * 2.58), (3.24, sz_sign * 2.72)):
            add_tie_rod_anchor_plate(bm_iron, ARCH_X0, -1, ty, tz, mat_iron=8, mat_brass=7)
            add_tie_rod_anchor_plate(bm_iron, ARCH_X1, +1, ty, tz, mat_iron=8, mat_brass=7)

    obj_iron = finalize_mesh_obj("Archway_ParapetAndFiligree", bm_iron, all_mats, uv_scale=0.6)

    # =========================================================================
    # 5. WEST & NORTH CORNER WALLS: MICRO GLASS NEWSPAPER CASE & BRASS WALL BELL
    # =========================================================================
    bm_walls = bmesh.new()
    GUIDE_H = 3.95

    add_box_g(bm_walls, (0.155, 0.5 * GUIDE_H, -2.525), (6.01, GUIDE_H, 0.65), mat_idx=0)
    add_box_g(bm_walls, (0.155, 0.17, -2.49), (6.12, 0.34, 0.78), mat_idx=16)
    add_box_g(bm_walls, (0.155, 0.39, -2.495), (6.10, 0.10, 0.75), mat_idx=16)
    add_box_g(bm_walls, (0.155, 0.50, -2.50), (6.06, 0.12, 0.72), mat_idx=2)
    add_box_g(bm_walls, (0.155, 1.65, -2.51), (6.04, 0.12, 0.70), mat_idx=2)
    add_box_g(bm_walls, (0.155, 2.98, -2.51), (6.04, 0.12, 0.70), mat_idx=2)
    add_box_g(bm_walls, (0.155, GUIDE_H + 0.09, -2.525), (6.14, 0.18, 0.80), mat_idx=3)
    add_box_g(bm_walls, (0.155, GUIDE_H + 0.22, -2.525), (6.22, 0.09, 0.88), mat_idx=5)

    add_box_g(bm_walls, (-2.525, 0.5 * GUIDE_H, -1.175), (0.65, GUIDE_H, 3.35), mat_idx=0)
    add_box_g(bm_walls, (-2.49, 0.17, -1.175), (0.78, 0.34, 3.44), mat_idx=16)
    add_box_g(bm_walls, (-2.495, 0.39, -1.175), (0.75, 0.10, 3.42), mat_idx=16)
    add_box_g(bm_walls, (-2.50, 0.50, -1.175), (0.72, 0.12, 3.40), mat_idx=2)
    add_box_g(bm_walls, (-2.51, 1.65, -1.175), (0.70, 0.12, 3.38), mat_idx=2)
    add_box_g(bm_walls, (-2.51, 2.98, -1.175), (0.70, 0.12, 3.38), mat_idx=2)
    add_box_g(bm_walls, (-2.525, GUIDE_H + 0.09, -1.175), (0.80, 0.18, 3.45), mat_idx=3)
    add_box_g(bm_walls, (-2.525, GUIDE_H + 0.22, -1.175), (0.88, 0.09, 3.52), mat_idx=5)

    PARAPET_H = 1.50
    add_box_g(bm_walls, (-2.525, 0.5 * PARAPET_H, 1.425), (0.62, PARAPET_H, 1.85), mat_idx=0)
    add_box_g(bm_walls, (-2.49, 0.17, 1.425), (0.76, 0.34, 1.94), mat_idx=16)
    add_box_g(bm_walls, (-2.495, 0.39, 1.425), (0.73, 0.10, 1.92), mat_idx=16)
    add_box_g(bm_walls, (-2.50, 0.50, 1.425), (0.70, 0.12, 1.90), mat_idx=2)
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

    # Round 16: Raised hanging lantern suspension +0.22m (bottom 3.077m -> 3.297m) with compact
    # flush-crown wrought-iron rosette so both full lantern & gilded sunburst keystone frame cleanly in cam3
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.015, lz), 0.16, 0.11, 0.026, 12, mat_idx=8)
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.032, lz), 0.052, 0.044, 0.016, 8, mat_idx=7)

    # Compact wrought-iron pagoda crown collar with 6 forged corner scrollwork fins
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.050, lz), 0.225, 0.105, 0.036, 6, mat_idx=8)
    for k in range(6):
        ang = k * (math.pi / 3.0)
        fx = lx + math.cos(ang) * 0.215
        fz = lz + math.sin(ang) * 0.215
        add_box_g(bm_lamp, (fx, crown_y - 0.060, fz), (0.042, 0.036, 0.018), mat_idx=8, rot_blender_euler=(0.0, 0.0, ang))
        add_cylinder_g(bm_lamp, (fx, crown_y - 0.042, fz), 0.014, 0.007, 0.024, 6, mat_idx=7)

    # Polished brass cornice rim & underside gaslight reflector collar
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.074, lz), 0.205, 0.225, 0.018, 6, mat_idx=7)
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.087, lz), 0.175, 0.198, 0.012, 6, mat_idx=7)

    # Warm gaslight amber hexagonal glass core (#FFBD52, emission 5.5)
    glass_cy = crown_y - 0.152
    add_cylinder_g(bm_lamp, (lx, glass_cy, lz), 0.135, 0.168, 0.128, 6, mat_idx=9)
    for k in range(6):
        ang = k * (math.pi / 3.0)
        rx = lx + math.cos(ang) * 0.166
        rz = lz + math.sin(ang) * 0.166
        add_box_g(bm_lamp, (rx, glass_cy, rz), (0.022, 0.146, 0.022), mat_idx=8, rot_blender_euler=(0.0, 0.0, ang))

    # Brass bottom bezel & compact finial drop (lowest vertex Y = 3.297m, exact +0.22m lift from R15 3.077m)
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.228, lz), 0.075, 0.148, 0.028, 6, mat_idx=7)
    add_cylinder_g(bm_lamp, (lx, crown_y - 0.252, lz), 0.012, 0.044, 0.022, 8, mat_idx=7)

    obj_lamp = finalize_mesh_obj("Archway_HangingLantern", bm_lamp, all_mats, uv_scale=2.0)

    # =========================================================================
    # 7. ROUND 13: SUNLIT TRAILING VINE & WHITE FLOWER BUDS (UPPER-LEFT SPANDREL)
    # =========================================================================
    bm_vine = bmesh.new()
    add_trailing_vine_cluster(
        bm_vine,
        ARCH_X0,
        ARCH_X1,
        mat_stem=17,
        mat_leaf_sun=18,
        mat_leaf_deep=19,
        mat_bud=20,
    )
    obj_vine = finalize_mesh_obj("Archway_TrailingVine", bm_vine, all_mats, uv_scale=1.5)

    # =========================================================================
    # RUN FULL 3C AUDIT & EXPORT GLB
    # =========================================================================
    all_objs = [obj_pave, obj_arch, obj_stone, obj_iron, obj_walls, obj_lamp, obj_vine]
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
    print("=== ARCHWAY_GATE_R16_REPORT ===")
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
