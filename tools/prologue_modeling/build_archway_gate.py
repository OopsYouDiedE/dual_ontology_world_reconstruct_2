#!/usr/bin/env python3
"""
Round 2 (R2-5) procedural Blender 5.3.0 modeling & verification script for:
  ArchwayGate.glb — 1900s Treaty-Port Ceremonial Stone-and-Brick Archway Gate
  (民国重庆石牌坊×新古典凯旋拱门, 1895–1915).

Placement & Clearance Contract:
  - Placed at World (+82.0, 18.0, -44.0) on the flat S7 terrace leading into S8 ImperialAvenue.
  - Local origin at ground center (0, 0, 0), passage along Z (-Z <-> +Z), spanning across X.
  - Clear central carriageway opening: >= 4.6m wide (5.00m masonry / 4.68m between lanterns)
    x >= 5.8m high (6.15m clear crown height).
  - Flanking 1.6m pedestrian side-arches (1.64m wide x 3.62m high).
  - Rusticated stone plinth skirts extending down to Y = -1.20m (zero edge gap).
  - Clean -colonly pier colliders leaving central carriageway & side arches completely open.
  - <= 12 PBR materials, file size strictly < 1.6 MB, valid outward normals.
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
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = srgb_hex_to_linear(hex_color)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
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
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.dissolve_degenerate(bm, dist=0.0005, edges=list(bm.edges))
    degen = [f for f in bm.faces if f.calc_area() < 1e-7]
    if degen:
        bmesh.ops.delete(bm, geom=degen, context="FACES")

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_box_uv(bm, scale=uv_scale)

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
    segments: int = 10,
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


def add_prism_xy_extrude_z(
    bm: bmesh.types.BMesh,
    poly_gx_gy: list[tuple[float, float]],
    gz0: float,
    gz1: float,
    mat_idx: int = 0,
) -> None:
    """Create a horizontal prism in Godot space from a 2D (gx, gy) polygon extruded from gz0 to gz1."""
    v0 = [bm.verts.new(g2b(gx, gy, gz0)) for (gx, gy) in poly_gx_gy]
    v1 = [bm.verts.new(g2b(gx, gy, gz1)) for (gx, gy) in poly_gx_gy]
    n = len(poly_gx_gy)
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


def add_prism_yz_extrude_x(
    bm: bmesh.types.BMesh,
    poly_gz_gy: list[tuple[float, float]],
    gx0: float,
    gx1: float,
    mat_idx: int = 0,
) -> None:
    """Create a solid prism in Godot space from a 2D (gz, gy) gable profile extruded from gx0 to gx1."""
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


def add_segment_g(
    bm: bmesh.types.BMesh,
    p0_g: tuple[float, float, float],
    p1_g: tuple[float, float, float],
    radius: float,
    segments: int = 6,
    mat_idx: int = 0,
) -> None:
    a = g2b(*p0_g)
    b = g2b(*p1_g)
    diff = b - a
    length = diff.length
    if length < 1e-6:
        return
    mid = 0.5 * (a + b)
    quat = Vector((0.0, 0.0, 1.0)).rotation_difference(diff.normalized())
    xform = Matrix.Translation(mid) @ quat.to_matrix().to_4x4()
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=length * 1.02,
        matrix=xform,
    )
    verts = set(res["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def add_arch_voussoirs_and_spandrel(
    bm_stone: bmesh.types.BMesh,
    bm_brick: bmesh.types.BMesh,
    cx: float,
    spring_y: float,
    half_span: float,
    arch_rise: float,
    spandrel_top_y: float,
    half_depth_z: float,
    num_voussoirs: int,
    v_rad_base: float,
    keystone_extra: float,
    mat_sandstone: int,
    mat_cream: int,
    mat_brick: int,
    mat_brass: int,
    add_keystone_boss: bool = False,
) -> None:
    """
    Build radial stone voussoirs (拱券楔石), recessed barrel soffit, projecting carved
    keystone (拱心石), and Tatsuno red-brick spandrel infill above an elliptical/circular arch.
    """
    mid_idx = num_voussoirs // 2
    for i in range(num_voussoirs):
        a0 = math.pi * (i / num_voussoirs)
        a1 = math.pi * ((i + 1) / num_voussoirs)
        # Inner arch intrados points (from right +half_span to left -half_span)
        ix0 = cx + half_span * math.cos(a0)
        iy0 = spring_y + arch_rise * math.sin(a0)
        ix1 = cx + half_span * math.cos(a1)
        iy1 = spring_y + arch_rise * math.sin(a1)

        is_key = (i == mid_idx)
        rad_thick = (v_rad_base + keystone_extra) if is_key else (v_rad_base + (0.06 if i % 2 == 0 else 0.0))
        # Outward radial normals at a0, a1
        ox0 = cx + (half_span + rad_thick) * math.cos(a0)
        oy0 = spring_y + (arch_rise + rad_thick) * math.sin(a0)
        ox1 = cx + (half_span + rad_thick) * math.cos(a1)
        oy1 = spring_y + (arch_rise + rad_thick) * math.sin(a1)

        # Barrel-vault voussoir prism running through full depth + proud relief on front/back
        proud_z = 0.115 if is_key else (0.042 if i % 2 == 0 else 0.024)
        v_mat = mat_cream if is_key else (mat_sandstone if i % 2 == 0 else mat_cream)
        poly_v = [(ix0, iy0), (ox0, oy0), (ox1, oy1), (ix1, iy1)]
        add_prism_xy_extrude_z(bm_stone, poly_v, -(half_depth_z + proud_z), +(half_depth_z + proud_z), mat_idx=v_mat)

        # Red-brick spandrel infill wedge directly above each voussoir up to spandrel_top_y
        # Clamp extrados Y to <= spandrel_top_y - 0.02 so brick never pokes above cornice
        sy0 = min(oy0, spandrel_top_y - 0.02)
        sy1 = min(oy1, spandrel_top_y - 0.02)
        if sy0 < spandrel_top_y - 0.03 or sy1 < spandrel_top_y - 0.03:
            poly_sp = [(ox0, sy0), (ox0, spandrel_top_y), (ox1, spandrel_top_y), (ox1, sy1)]
            sp_z = half_depth_z - 0.02 - (0.002 if i % 2 == 1 else 0.0)
            add_prism_xy_extrude_z(bm_brick, poly_sp, -sp_z, +sp_z, mat_idx=mat_brick)

        # Optional carved keystone cap & Imperial brass medallion relief on front/back
        if is_key and add_keystone_boss:
            ky_top = spring_y + arch_rise + rad_thick
            add_box_g(bm_stone, (cx, ky_top + 0.045, 0.0), (0.58, 0.11, 2.0 * (half_depth_z + 0.15)), mat_idx=mat_cream)
            for sz in (-1, 1):
                kz_face = sz * (half_depth_z + proud_z + 0.014)
                add_cylinder_g(
                    bm_stone,
                    (cx, spring_y + arch_rise + 0.48 * rad_thick, kz_face),
                    0.16,
                    0.14,
                    0.028,
                    10,
                    mat_idx=mat_brass,
                    rot_blender_euler=(math.radians(90.0), 0.0, 0.0),
                )
                add_cylinder_g(
                    bm_stone,
                    (cx, spring_y + arch_rise + 0.48 * rad_thick, kz_face + sz * 0.018),
                    0.08,
                    0.04,
                    0.024,
                    8,
                    mat_idx=mat_cream,
                    rot_blender_euler=(math.radians(90.0), 0.0, 0.0),
                )


def add_spandrel_medallion(
    bm: bmesh.types.BMesh,
    cx: float,
    cy: float,
    face_z: float,
    z_dir: int,
    mat_cream: int,
    mat_slate: int,
    mat_brass: int,
) -> None:
    """Recessed circular stone medallion mounted on the red-brick spandrel."""
    # Outer molded stone ring
    add_cylinder_g(
        bm,
        (cx, cy, face_z + z_dir * 0.018),
        0.40,
        0.38,
        0.036,
        14,
        mat_idx=mat_cream,
        rot_blender_euler=(math.radians(90.0), 0.0, 0.0),
    )
    # Recessed dark slate medallion field
    add_cylinder_g(
        bm,
        (cx, cy, face_z + z_dir * 0.032),
        0.30,
        0.30,
        0.020,
        14,
        mat_idx=mat_slate,
        rot_blender_euler=(math.radians(90.0), 0.0, 0.0),
    )
    # Central carved brass rosette boss
    add_cylinder_g(
        bm,
        (cx, cy, face_z + z_dir * 0.048),
        0.13,
        0.08,
        0.026,
        10,
        mat_idx=mat_brass,
        rot_blender_euler=(math.radians(90.0), 0.0, 0.0),
    )


def add_stone_baoding_finial(
    bm: bmesh.types.BMesh,
    cx: float,
    base_y: float,
    cz: float,
    scale: float,
    mat_sandstone: int,
    mat_cream: int,
    mat_copper: int,
) -> None:
    """Traditional-meets-treaty-port carved stone finial (宝顶) for roof ridges."""
    s = scale
    add_box_g(bm, (cx, base_y + 0.09 * s, cz), (0.44 * s, 0.18 * s, 0.44 * s), mat_idx=mat_sandstone)
    add_cylinder_g(bm, (cx, base_y + 0.27 * s, cz), 0.22 * s, 0.14 * s, 0.174 * s, 8, mat_idx=mat_cream)
    add_cylinder_g(bm, (cx, base_y + 0.46 * s, cz), 0.12 * s, 0.19 * s, 0.20 * s, 8, mat_idx=mat_sandstone)
    add_cylinder_g(bm, (cx, base_y + 0.68 * s, cz), 0.19 * s, 0.09 * s, 0.24 * s, 8, mat_idx=mat_cream)
    add_cylinder_g(bm, (cx, base_y + 0.88 * s, cz), 0.09 * s, 0.015 * s, 0.20 * s, 8, mat_idx=mat_copper)


def add_jamb_hanging_lantern(
    bm: bmesh.types.BMesh,
    wall_x: float,
    inward_dir: int,
    mount_y: float,
    mount_z: float,
    mat_iron: int,
    mat_brass: int,
    mat_glow: int,
) -> None:
    """Wrought-iron hanging bracket lantern (#FFDA93 emissive) mounted on inner archway jamb."""
    lx = wall_x + inward_dir * 0.145  # projects only 145mm from X=±2.50m -> lantern center at ±2.355m
    # Wall backplate & forged scroll bracket arm
    add_box_g(bm, (wall_x + inward_dir * 0.012, mount_y + 0.06, mount_z), (0.024, 0.42, 0.12), mat_idx=mat_iron)
    add_box_g(bm, (wall_x + inward_dir * 0.085, mount_y + 0.19, mount_z), (0.17, 0.028, 0.028), mat_idx=mat_iron)
    add_segment_g(
        bm,
        (wall_x + inward_dir * 0.02, mount_y - 0.11, mount_z),
        (lx - inward_dir * 0.02, mount_y + 0.19, mount_z),
        radius=0.012,
        segments=6,
        mat_idx=mat_iron,
    )
    # Hanging chain drop & hexagonal pagoda hood
    add_cylinder_g(bm, (lx, mount_y + 0.13, mount_z), 0.015, 0.015, 0.09, 6, mat_idx=mat_iron)
    add_cylinder_g(bm, (lx, mount_y + 0.065, mount_z), 0.115, 0.022, 0.085, 6, mat_idx=mat_iron)
    add_cylinder_g(bm, (lx, mount_y + 0.018, mount_z), 0.138, 0.108, 0.022, 6, mat_idx=mat_brass)
    # Glowing amber-warm hexagonal glass core (#FFDA93)
    add_cylinder_g(bm, (lx, mount_y - 0.088, mount_z), 0.084, 0.106, 0.185, 6, mat_idx=mat_glow)
    for k in range(6):
        ang = k * (math.pi / 3.0)
        rx = lx + math.cos(ang) * 0.100
        rz = mount_z + math.sin(ang) * 0.100
        add_box_g(bm, (rx, mount_y - 0.088, rz), (0.018, 0.205, 0.018), mat_idx=mat_iron, rot_blender_euler=(0.0, 0.0, ang))
    # Brass bottom bezel & drop finial
    add_cylinder_g(bm, (lx, mount_y - 0.195, mount_z), 0.045, 0.088, 0.038, 6, mat_idx=mat_brass)
    add_cylinder_g(bm, (lx, mount_y - 0.238, mount_z), 0.008, 0.030, 0.050, 6, mat_idx=mat_iron)


def add_cast_iron_bollard(
    bm: bmesh.types.BMesh,
    gx: float,
    gz: float,
    mat_granite: int,
    mat_iron: int,
    mat_brass: int,
) -> None:
    """1900s Treaty-Port cast-iron cannon bollard protecting archway pier bases."""
    # Octagonal stone base pad
    add_cylinder_g(bm, (gx, 0.045, gz), 0.18, 0.16, 0.09, 8, mat_idx=mat_granite)
    # Flared iron base collar
    add_cylinder_g(bm, (gx, 0.15, gz), 0.135, 0.105, 0.12, 10, mat_idx=mat_iron)
    # Tapered cannon shaft
    add_cylinder_g(bm, (gx, 0.48, gz), 0.102, 0.078, 0.56, 10, mat_idx=mat_iron)
    # Decorative brass & iron neck rings
    add_cylinder_g(bm, (gx, 0.77, gz), 0.092, 0.092, 0.036, 10, mat_idx=mat_brass)
    # Rounded dome cap
    add_cylinder_g(bm, (gx, 0.84, gz), 0.082, 0.052, 0.10, 10, mat_idx=mat_iron)
    add_cylinder_g(bm, (gx, 0.905, gz), 0.052, 0.012, 0.045, 8, mat_idx=mat_iron)


def add_r17_treaty_port_ironwork(bm: bmesh.types.BMesh, mat_iron: int, mat_brass: int) -> None:
    """R17a: 1900s Treaty-Port Chongqing forged-iron arch details (central clear >= 4.65m x 6.15m)."""
    # 1. Cast-iron cross tie-rod anchor plates (铁拉杆锚板) on front (-Z) and rear (+Z) pier faces
    for px in (-6.32, -3.35, 3.35, 6.32):
        for py in (2.85, 5.45, 7.65):
            for sz in (-1.27, 1.27):
                add_box_g(bm, (px, py, sz), (0.34, 0.055, 0.04), mat_idx=mat_iron)
                add_box_g(bm, (px, py, sz), (0.055, 0.34, 0.04), mat_idx=mat_iron)
                add_box_g(bm, (px, py, sz + (0.025 if sz > 0 else -0.025)), (0.09, 0.09, 0.03), mat_idx=mat_brass)

    # 2. Wrought-iron corner wheel-guards (铁护角) at inner central pier plinth corners
    for sx in (-1, 1):
        for sz in (-1, 1):
            add_cylinder_g(bm, (sx * 2.52, 0.36, sz * 1.18), 0.11, 0.05, 0.72, 8, mat_idx=mat_iron)

    # 3. Brass civic warning bell on wrought-iron bracket (inner east pier face at Y=4.35m, outside clear path)
    bx = 2.48
    add_box_g(bm, (bx - 0.12, 4.46, -0.78), (0.28, 0.04, 0.04), mat_idx=mat_iron)
    add_cylinder_g(bm, (bx - 0.22, 4.32, -0.78), 0.11, 0.05, 0.20, 8, mat_idx=mat_brass)

    # 4. Sunburst iron transom spokes high inside central arch intrados (Y >= 6.45m, well above 6.15m clear)
    for k in range(-3, 4):
        ang = math.radians(k * 20.0)
        r0, r1 = 1.85, 2.38
        xm = 0.5 * (r0 + r1) * math.sin(ang)
        ym = 4.65 + 0.5 * (r0 + r1) * math.cos(ang)
        if ym >= 6.35:
            add_box_g(bm, (xm, ym, 0.0), (0.045, 0.52, 0.045), mat_idx=mat_iron)


def build_archway_gate() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # =========================================================================
    # 12 CLEAN PBR MATERIALS (LIGNE CLAIRE RETRO-GOUACHE PALETTE)
    # =========================================================================
    mat_sandstone = make_pbr_material("Mat_SandstoneTrim", "#C2B6A3", roughness=0.80, metallic=0.0)
    mat_granite = make_pbr_material("Mat_GranitePlinth", "#8E8980", roughness=0.86, metallic=0.0)
    mat_cream = make_pbr_material("Mat_CreamStone", "#DDD5C7", roughness=0.74, metallic=0.0)
    mat_brick = make_pbr_material("Mat_RedBrick", "#944333", roughness=0.88, metallic=0.0)
    mat_mortar = mat_granite  # consolidated weathered mortar -> Mat_GranitePlinth (-1 DC)
    mat_iron = make_pbr_material("Mat_WroughtIron", "#2B2E33", roughness=0.40, metallic=0.78)
    mat_slate = mat_iron  # consolidated 304-tri DarkSlate -> Mat_WroughtIron (-1 DC)
    mat_tile = mat_iron   # consolidated 72-tri roof tile -> Mat_WroughtIron
    mat_copper = make_pbr_material("Mat_OxidizedCopper", "#4C7A72", roughness=0.48, metallic=0.38)
    mat_timber = make_pbr_material("Mat_DarkTimber", "#4A2E1E", roughness=0.78, metallic=0.0)
    mat_brass = make_pbr_material("Mat_AgedBrass", "#CBA45C", roughness=0.28, metallic=0.88)
    mat_glow = make_pbr_material(
        "Mat_LanternGlow", "#FFDA93", roughness=0.18, metallic=0.0, emission_hex="#FFDA93", emission_strength=3.2
    )

    all_mats = [
        mat_cream,      # 0 (consolidated Mat_SandstoneTrim -> Mat_CreamStone, -1 DC)
        mat_granite,    # 1
        mat_cream,      # 2
        mat_brick,      # 3
        mat_mortar,     # 4
        mat_slate,      # 5
        mat_tile,       # 6
        mat_copper,     # 7
        mat_iron,       # 8 (consolidated Mat_DarkTimber -> Mat_WroughtIron, -1 DC)
        mat_iron,       # 9
        mat_brass,      # 10
        mat_glow,       # 11
    ]

    # Key architectural dimensions (Godot local space)
    MAIN_HALF_SPAN = 2.600     # Clear central carriageway width = 5.00m (>= 4.6m req)
    MAIN_SPRING_Y = 3.850
    MAIN_ARCH_RISE = 2.300     # Clear central crown height = 6.15m (>= 5.8m req)
    MAIN_PIER_W = 1.500        # Inner piers: |X| in [2.50, 4.00m]
    SIDE_CLEAR_W = 1.640       # Side pedestrian arches: |X| in [4.00, 5.64m] (>= 1.6m req)
    SIDE_HALF_SPAN = 0.5 * SIDE_CLEAR_W
    SIDE_SPRING_Y = 2.800
    SIDE_ARCH_RISE = 0.820     # Side arch crown height = 3.62m
    OUTER_PIER_W = 1.160       # Outer piers: |X| in [5.64, 6.80m]

    MAIN_HALF_D = 1.200        # Main pier & central arch depth: Z in [-1.20, +1.20m]
    OUTER_HALF_D = 1.100       # Outer pier & side arch depth: Z in [-1.10, +1.10m]

    # =========================================================================
    # 1. RUSTICATED STONE PIERS, PLINTH SKIRTS (TO Y=-1.2m), IMPOSTS & VOUSSOIRS
    # =========================================================================
    bm_stone = bmesh.new()
    bm_brick = bmesh.new()

    # 4 Piers: two inner main piers (|X| = 3.25m) and two outer end piers (|X| = 6.22m)
    pier_specs = [
        # (cx_abs, w_x, half_d_z, shaft_top_y, is_main)
        (MAIN_HALF_SPAN + 0.5 * MAIN_PIER_W, MAIN_PIER_W, MAIN_HALF_D, 7.15, True),
        (MAIN_HALF_SPAN + MAIN_PIER_W + SIDE_CLEAR_W + 0.5 * OUTER_PIER_W, OUTER_PIER_W, OUTER_HALF_D, 5.75, False),
    ]

    for cx_abs, pw, hd, top_y, is_main in pier_specs:
        for side in (-1, 1):
            px = side * cx_abs
            # Rusticated granite plinth skirt down to Y = -1.20m (zero edge gap!)
            # Sub-grade foundation skirt (Y = -1.20 .. 0.00m)
            add_box_g(bm_stone, (px, -0.60, 0.0), (pw + 0.24, 1.20, 2.0 * hd + 0.24), mat_idx=1)
            # Ground-datum stepped base molding (Y = 0.00 .. 0.24m)
            add_box_g(bm_stone, (px, 0.12, 0.0), (pw + 0.20, 0.24, 2.0 * hd + 0.20), mat_idx=1)
            # Continuous recessed mortar core (Y = 0.24 .. 1.38m -> eliminates 2 internal coplanar seams)
            add_box_g(bm_stone, (px, 0.81, 0.0), (pw + 0.06, 1.14, 2.0 * hd + 0.06), mat_idx=1)
            # Proud rusticated block relief courses (3 courses @ 380mm)
            for ci in range(3):
                cy = 0.24 + (ci + 0.5) * 0.38
                add_box_g(bm_stone, (px, cy, 0.0), (pw + 0.11, 0.33, 2.0 * hd + 0.12), mat_idx=1 if ci == 0 else 0)
            # Plinth water-table cap molding (Y = 1.38 .. 1.50m)
            add_box_g(bm_stone, (px, 1.44, 0.0), (pw + 0.16, 0.12, 2.0 * hd + 0.16), mat_idx=2)

            # Main Tatsuno red-brick pier shaft (Y = 1.50 .. top_y - 0.008)
            shaft_h = (top_y - 0.008) - 1.50
            add_box_g(bm_brick, (px, 1.50 + 0.5 * shaft_h, 0.0), (pw, shaft_h, 2.0 * hd), mat_idx=3)

            # Tatsuno horizontal cream-stone band courses & corner quoins along pier shaft
            band_ys = (2.15, 3.15, 4.70, 5.75, 6.55) if is_main else (2.15, 3.85, 4.85)
            for by in band_ys:
                if by < top_y - 0.20:
                    add_box_g(bm_stone, (px, by, 0.0), (pw + 0.04, 0.14, 2.0 * hd + 0.04), mat_idx=2)

            # Classical front & rear engaged sandstone pilasters framing the pier shafts
            pil_top = MAIN_SPRING_Y if is_main else SIDE_SPRING_Y
            pil_h = pil_top - 1.50
            for sz in (-1, 1):
                for sx_p in (-1, 1):
                    add_box_g(
                        bm_stone,
                        (px + sx_p * (0.5 * pw - 0.14), 1.50 + 0.5 * pil_h, sz * (hd + 0.045)),
                        (0.24, pil_h, 0.09),
                        mat_idx=0,
                    )

            # Classical Molded Imposts (拱座线脚) at arch springing heights
            if is_main:
                # Central arch impost capital at Y = 3.70..4.02m (3 stepped classical tiers)
                add_box_g(bm_stone, (px, 3.74, 0.0), (pw + 0.12, 0.09, 2.0 * hd + 0.14), mat_idx=0)
                add_box_g(bm_stone, (px, 3.84, 0.0), (pw + 0.20, 0.11, 2.0 * hd + 0.22), mat_idx=2)
                add_box_g(bm_stone, (px, 3.96, 0.0), (pw + 0.14, 0.12, 2.0 * hd + 0.16), mat_idx=0)
                # Side-arch lower impost molding on outer face of inner pier (Y = 2.68..2.92m)
                add_box_g(bm_stone, (px + side * (0.5 * pw - 0.06), 2.74, 0.0), (0.28, 0.10, 2.0 * OUTER_HALF_D + 0.16), mat_idx=0)
                add_box_g(bm_stone, (px + side * (0.5 * pw - 0.04), 2.85, 0.0), (0.34, 0.12, 2.0 * OUTER_HALF_D + 0.22), mat_idx=2)
            else:
                # Outer pier impost capital at side-arch springing (Y = 2.68..2.92m)
                add_box_g(bm_stone, (px, 2.74, 0.0), (pw + 0.12, 0.09, 2.0 * hd + 0.14), mat_idx=0)
                add_box_g(bm_stone, (px, 2.85, 0.0), (pw + 0.20, 0.12, 2.0 * hd + 0.22), mat_idx=2)

    # Central Carriageway Arch Voussoirs (19 radial wedges + projecting carved keystone) & Red-Brick Spandrel
    add_arch_voussoirs_and_spandrel(
        bm_stone=bm_stone,
        bm_brick=bm_brick,
        cx=0.0,
        spring_y=MAIN_SPRING_Y,
        half_span=MAIN_HALF_SPAN,
        arch_rise=MAIN_ARCH_RISE,
        spandrel_top_y=7.15,
        half_depth_z=MAIN_HALF_D,
        num_voussoirs=19,
        v_rad_base=0.44,
        keystone_extra=0.22,
        mat_sandstone=0,
        mat_cream=2,
        mat_brick=3,
        mat_brass=10,
        add_keystone_boss=True,
    )

    # Flanking Pedestrian Side-Arches (11 radial voussoirs + keystone each) & Red-Brick Spandrels
    for side in (-1, 1):
        side_cx = side * (MAIN_HALF_SPAN + MAIN_PIER_W + SIDE_HALF_SPAN)  # ±4.82m
        add_arch_voussoirs_and_spandrel(
            bm_stone=bm_stone,
            bm_brick=bm_brick,
            cx=side_cx,
            spring_y=SIDE_SPRING_Y,
            half_span=SIDE_HALF_SPAN,
            arch_rise=SIDE_ARCH_RISE,
            spandrel_top_y=5.75,
            half_depth_z=OUTER_HALF_D,
            num_voussoirs=11,
            v_rad_base=0.30,
            keystone_extra=0.14,
            mat_sandstone=0,
            mat_cream=2,
            mat_brick=3,
            mat_brass=10,
            add_keystone_boss=False,
        )

    # 4 Recessed Stone Medallions in Central Red-Brick Spandrels (front & rear, left & right)
    for sz in (-1, 1):
        for sx in (-1, 1):
            add_spandrel_medallion(
                bm_stone,
                cx=sx * 2.38,
                cy=6.22,
                face_z=sz * (MAIN_HALF_D - 0.02),
                z_dir=sz,
                mat_cream=2,
                mat_slate=5,
                mat_brass=10,
            )

    # =========================================================================
    # 2. HEAVY STEPPED DENTIL CORNICE (齿饰挑檐) & CARVED STONE PLAQUE FRIEZE (石额匾)
    # =========================================================================
    # Central Triumphal Cornice (Y = 7.15..7.82m, X in [-4.32, +4.32m])
    add_box_g(bm_stone, (0.0, 7.244, 0.0), (8.44, 0.172, 2.0 * MAIN_HALF_D + 0.16), mat_idx=0)  # architrave
    add_box_g(bm_stone, (0.0, 7.42, 0.0), (8.62, 0.18, 2.0 * MAIN_HALF_D + 0.28), mat_idx=2)  # dentil bed
    # Repeating carved stone dentil blocks (26 along -Z and 26 along +Z)
    for sz in (-1, 1):
        for di in range(26):
            dx = -4.00 + di * (8.00 / 25.0)
            add_box_g(bm_stone, (dx, 7.46, sz * (MAIN_HALF_D + 0.22)), (0.14, 0.16, 0.16), mat_idx=2)
    # Wide projecting corona cornice slab
    add_box_g(bm_stone, (0.0, 7.68, 0.0), (8.96, 0.24, 2.0 * MAIN_HALF_D + 0.68), mat_idx=2)

    # Side-Wing Stepped Dentil Cornices (Y = 5.75..6.26m, flanking outer bays)
    for side in (-1, 1):
        wing_cx = side * 5.52
        wing_w = 2.96
        add_box_g(bm_stone, (wing_cx, 5.834, 0.0), (wing_w, 0.152, 2.0 * OUTER_HALF_D + 0.14), mat_idx=0)
        for sz in (-1, 1):
            for di in range(9):
                dx = side * (4.25 + di * 0.32)
                add_box_g(bm_stone, (dx, 5.98, sz * (OUTER_HALF_D + 0.16)), (0.13, 0.14, 0.14), mat_idx=2)
        add_box_g(bm_stone, (wing_cx, 6.16, 0.0), (wing_w + 0.36, 0.20, 2.0 * OUTER_HALF_D + 0.56), mat_idx=2)

    # Central Attic & Carved Horizontal Stone Plaque Frieze (石额匾, Y = 7.80..8.95m below cornice)
    # Recessed 40mm inside outer corner pilasters (X=±4.08 vs ±4.12) & stops cleanly at Y=8.95 -> zero Z-fighting
    add_box_g(bm_brick, (0.0, 8.375, 0.0), (8.16, 1.15, 2.0 * MAIN_HALF_D - 0.12), mat_idx=3)
    # Inner plaque-flanking pilasters (embedded 6mm into cornice/frieze to eliminate coplanar top/bottom)
    for sx in (-2.66, +2.66):
        add_box_g(bm_stone, (sx, 8.375, 0.0), (0.36, 1.138, 2.0 * MAIN_HALF_D + 0.04), mat_idx=0)
    # Outer corner pilasters (embedded 6mm vertically to eliminate coplanar top/bottom)
    for sx in (-3.94, +3.94):
        for sz in (-1, 1):
            add_box_g(bm_stone, (sx, 8.375, sz * 1.05), (0.36, 1.138, 0.34), mat_idx=0)
        # Cream-stone horizontal Tatsuno belt course across each recessed attic side-wall spandrel
        add_box_g(bm_stone, (sx + (0.15 if sx > 0 else -0.15), 8.38, 0.0), (0.04, 0.14, 1.76), mat_idx=2)
    add_box_g(bm_stone, (0.0, 9.04, 0.0), (8.66, 0.18, 2.0 * MAIN_HALF_D + 0.32), mat_idx=2)

    # Carved Horizontal Stone Plaque Frieze on BOTH -Z and +Z faces
    for sz in (-1, 1):
        fz = sz * (MAIN_HALF_D - 0.05)
        # Molded sandstone outer plaque frame (4.50 x 1.02m)
        add_box_g(bm_stone, (0.0, 8.44, fz + sz * 0.05), (4.50, 1.02, 0.10), mat_idx=2)
        # Recessed dark slate inscription tablet (+18mm proud of outer frame center, inset in X/Y)
        add_box_g(bm_stone, (0.0, 8.44, fz + sz * 0.095), (4.10, 0.74, 0.03), mat_idx=5)
        # Brass inner fillet border & 5 carved traditional calligraphic glyph relief blocks
        add_box_g(bm_stone, (0.0, 8.76, fz + sz * 0.116), (3.94, 0.036, 0.018), mat_idx=10)
        add_box_g(bm_stone, (0.0, 8.12, fz + sz * 0.116), (3.94, 0.036, 0.018), mat_idx=10)
        for gx_ch in (-1.40, -0.70, 0.0, +0.70, +1.40):
            add_box_g(bm_stone, (gx_ch, 8.44, fz + sz * 0.120), (0.38, 0.42, 0.024), mat_idx=10)
        # Flanking carved console scrolls on attic piers
        for sx in (-3.30, +3.30):
            add_box_g(bm_stone, (sx, 8.44, fz + sz * 0.04), (0.72, 0.64, 0.08), mat_idx=0)
            add_cylinder_g(
                bm_stone,
                (sx, 8.44, fz + sz * 0.09),
                0.20,
                0.18,
                0.03,
                10,
                mat_idx=10,
                rot_blender_euler=(math.radians(90.0), 0.0, 0.0),
            )

    obj_stone = finalize_mesh_obj("Archway_DressedStonework", bm_stone, all_mats, uv_scale=0.5)
    obj_brick = finalize_mesh_obj("Archway_RedBrickMasonry", bm_brick, all_mats, uv_scale=0.5)

    # =========================================================================
    # 3. PITCHED GREY-TILE / PATINATED-COPPER CAP ROOFS & STONE FINIALS (宝顶)
    # =========================================================================
    bm_roof = bmesh.new()

    # Central Ceremonial Pitched Roof (Y = 9.13..11.20m, X in [-4.72, +4.72m], Z in [-1.92, +1.92m])
    # Dark cedar eave rafters under both front & rear overhanging eaves
    for sz in (-1, 1):
        for ri in range(15):
            rx = -4.20 + ri * 0.60
            add_box_g(bm_roof, (rx, 9.20, sz * 1.48), (0.10, 0.12, 0.78), mat_idx=8)
    # Pitched grey-tile roof slopes (-Z and +Z pitches)
    for sz in (-1, 1):
        add_box_g(
            bm_roof,
            (0.0, 10.12, sz * 0.96),
            (9.64, 0.18, 2.38),
            mat_idx=6,
            rot_blender_euler=(sz * 0.68, 0.0, 0.0),
        )
        # Upturned patinated-copper eave drip fascia
        add_box_g(bm_roof, (0.0, 9.32, sz * 1.92), (9.72, 0.14, 0.16), mat_idx=7)
        # Standing-seam oxidized copper ribs across roof slope (9 ribs)
        for si in range(9):
            sx_r = -4.20 + si * 1.05
            r_off = 0.005 + 0.002 * (si % 3)
            add_box_g(
                bm_roof,
                (sx_r, 10.22 + r_off, sz * 0.96),
                (0.07, 0.08 + 0.002 * (si % 2), 2.42),
                mat_idx=7,
                rot_blender_euler=(sz * 0.68, 0.0, 0.0),
            )
    # Tucked pitched gable pediment prism (strictly >= 115mm below roof slope underside; zero corner poke-through)
    gable_poly_yz = [(-1.30, 9.13), (+1.30, 9.13), (+1.30, 9.54), (0.0, 10.66), (-1.30, 9.54)]
    add_prism_yz_extrude_x(bm_roof, gable_poly_yz, -4.18, +4.18, mat_idx=0)
    # Recessed cream-stone gable pediment trim caps on both ends (still 600mm inside X=±4.82 roof eaves)
    gable_cap_yz = [(-1.26, 9.13), (+1.26, 9.13), (+1.26, 9.50), (0.0, 10.58), (-1.26, 9.50)]
    add_prism_yz_extrude_x(bm_roof, gable_cap_yz, -4.22, -4.184, mat_idx=2)
    add_prism_yz_extrude_x(bm_roof, gable_cap_yz, +4.184, +4.22, mat_idx=2)
    # Patinated copper main ridge beam
    add_box_g(bm_roof, (0.0, 11.02, 0.0), (9.88, 0.28, 0.34), mat_idx=7)
    add_box_g(bm_roof, (0.0, 11.20, 0.0), (9.98, 0.10, 0.20), mat_idx=10)

    # Central Grand Stone Baoding Finial (宝顶) + Twin Ridge End Finials
    add_stone_baoding_finial(bm_roof, 0.0, 11.24, 0.0, scale=1.05, mat_sandstone=0, mat_cream=2, mat_copper=7)
    for sx in (-4.38, +4.38):
        add_stone_baoding_finial(bm_roof, sx, 11.24, 0.0, scale=0.68, mat_sandstone=0, mat_cream=2, mat_copper=7)

    # Flanking Side-Arch Cap Roofs (Y = 6.26..7.48m, stepping down like a 3-bay paifang)
    for side in (-1, 1):
        rcx = side * 5.75
        rw = 3.55
        for sz in (-1, 1):
            add_box_g(
                bm_roof,
                (rcx, 6.84, sz * 0.84),
                (rw, 0.15, 2.02),
                mat_idx=6,
                rot_blender_euler=(sz * 0.56, 0.0, 0.0),
            )
            add_box_g(bm_roof, (rcx, 6.32, sz * 1.66), (rw + 0.08, 0.11, 0.14), mat_idx=7)
            for si in range(4):
                sx_r = rcx - 1.35 + si * 0.90
                add_box_g(
                    bm_roof,
                    (sx_r + 0.004 * sz, 6.92, sz * 0.84),
                    (0.06, 0.07, 2.05),
                    mat_idx=7,
                    rot_blender_euler=(sz * 0.56, 0.0, 0.0),
                )
        # Tucked triangular sandstone gable infill closing side-arch roof underside cleanly
        side_gable_yz = [(-1.08, 6.26), (+1.08, 6.26), (+1.08, 6.46), (0.0, 7.16), (-1.08, 6.46)]
        if side < 0:
            add_prism_yz_extrude_x(bm_roof, side_gable_yz, -7.08, -4.16, mat_idx=0)
        else:
            add_prism_yz_extrude_x(bm_roof, side_gable_yz, +4.16, +7.08, mat_idx=0)
        add_box_g(bm_roof, (rcx, 7.40, 0.0), (rw + 0.16, 0.22, 0.28), mat_idx=7)
        # Side roof stone Baoding finial
        add_stone_baoding_finial(bm_roof, side * 6.32, 7.50, 0.0, scale=0.72, mat_sandstone=0, mat_cream=2, mat_copper=7)

    obj_roof = finalize_mesh_obj("Archway_CapRoofAndFinials", bm_roof, all_mats, uv_scale=0.5)

    # =========================================================================
    # 4. TWIN JAMB HANGING LANTERNS (#FFDA93) & 8 CAST-IRON PIER BOLLARDS
    # =========================================================================
    bm_iron = bmesh.new()

    # Twin wrought-iron hanging bracket lanterns mounted on inner central jambs (X = ±2.50m, Y = 3.55m)
    add_jamb_hanging_lantern(bm_iron, -MAIN_HALF_SPAN, +1, 3.55, 0.0, mat_iron=9, mat_brass=10, mat_glow=11)
    add_jamb_hanging_lantern(bm_iron, +MAIN_HALF_SPAN, -1, 3.55, 0.0, mat_iron=9, mat_brass=10, mat_glow=11)

    # 8 Cast-Iron Bollards protecting the front (-Z) and rear (+Z) faces of all 4 pier bases
    bollard_xs = (-6.32, -3.35, +3.35, +6.32)
    for bx in bollard_xs:
        for bz in (-1.52, +1.52):
            add_cast_iron_bollard(bm_iron, bx, bz, mat_granite=1, mat_iron=9, mat_brass=10)

    add_r17_treaty_port_ironwork(bm_iron, mat_iron=9, mat_brass=10)

    obj_iron = finalize_mesh_obj("Archway_LanternsAndBollards", bm_iron, all_mats, uv_scale=1.5)

    # =========================================================================
    # 5. CLEAN -COLONLY PIER COLLIDERS (CENTRAL & SIDE ARCHES 100% OPEN!)
    # =========================================================================
    bm_col = bmesh.new()
    # 2 Inner Main Pier colliders (|X| in [2.50, 4.00], Y in [-1.20, +7.20], Z in [-1.24, +1.24])
    for side in (-1, 1):
        add_box_g(bm_col, (side * 3.35, 3.00, 0.0), (1.50, 8.40, 2.48), mat_idx=1)
        # 2 Outer End Pier colliders (|X| in [5.64, 6.80], Y in [-1.20, +6.00], Z in [-1.14, +1.14])
        add_box_g(bm_col, (side * 6.32, 2.40, 0.0), (1.16, 7.20, 2.28), mat_idx=1)
    # Upper header lintel collider strictly above central arch crown (Y in [6.18, +11.20])
    add_box_g(bm_col, (0.0, 8.69, 0.0), (8.60, 5.02, 2.48), mat_idx=1)

    obj_col = finalize_mesh_obj("ArchwayGate_Piers-colonly", bm_col, all_mats, uv_scale=1.0)

    # =========================================================================
    # EXPORT GLB & MANDATORY VERIFICATION AUDIT
    # =========================================================================
    # Batch all static visual meshes into a single ArchwayGate_Visual object (<= 12 draw calls)
    raw_visuals = [obj_stone, obj_brick, obj_roof, obj_iron]
    bpy.ops.object.select_all(action="DESELECT")
    for vo in raw_visuals:
        vo.select_set(True)
    bpy.context.view_layer.objects.active = raw_visuals[0]
    bpy.ops.object.join()
    obj_visual = bpy.context.view_layer.objects.active
    obj_visual.name = "ArchwayGate_Visual"
    obj_visual.data.name = "ArchwayGate_Visual_Mesh"
    obj_visual.location = (0.0, 0.0, 0.0)
    obj_visual.rotation_euler = (0.0, 0.0, 0.0)
    obj_visual.scale = (1.0, 1.0, 1.0)
    used_vis_slots = {p.material_index for p in obj_visual.data.polygons}
    for slot_idx in reversed(range(len(obj_visual.data.materials))):
        if slot_idx not in used_vis_slots:
            obj_visual.data.materials.pop(index=slot_idx)

    all_objs = [obj_visual, obj_col]
    visual_objs = [obj_visual]

    os.makedirs(os.path.dirname(OUTPUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    # Measure exact clear central carriageway opening (width at Y in [0.05, 3.80], height at |X| <= 0.25)
    left_x, right_x = -1e9, 1e9
    crown_y = 1e9
    for obj in visual_objs:
        for v in obj.data.vertices:
            w = obj.matrix_world @ v.co
            gx, gy, gz = w.x, w.z, -w.y
            if abs(gz) <= 1.35:
                if 0.05 <= gy <= 3.80:
                    if gx < 0.0:
                        left_x = max(left_x, gx)
                    else:
                        right_x = min(right_x, gx)
                if abs(gx) <= 0.25 and gy > 0.50:
                    crown_y = min(crown_y, gy)
    clear_center_w = right_x - left_x

    # Measure geometry, outward normals, UVs, transforms, PBR materials, and bounds
    total_verts = 0
    total_faces = 0
    total_tris = 0
    degen_faces = 0
    empty_slots = 0
    uv_ok = True
    xform_ok = True
    pbr_ok = True
    neg_vol_meshes = 0
    min_g = Vector((1e9, 1e9, 1e9))
    max_g = Vector((-1e9, -1e9, -1e9))
    used_mats_global = set()

    for obj in all_objs:
        me = obj.data
        me.calc_loop_triangles()
        total_verts += len(me.vertices)
        total_faces += len(me.polygons)
        total_tris += len(me.loop_triangles)
        if len(me.uv_layers) == 0:
            uv_ok = False
        if (
            obj.location.length > 1e-5
            or Vector(obj.rotation_euler).length > 1e-5
            or (obj.scale - Vector((1.0, 1.0, 1.0))).length > 1e-5
        ):
            xform_ok = False
        used_m = {p.material_index for p in me.polygons}
        for i, m in enumerate(me.materials):
            if i not in used_m or m is None:
                empty_slots += 1
            else:
                used_mats_global.add(m.name)
                if m.node_tree is None or m.node_tree.nodes.get("Principled BSDF") is None:
                    pbr_ok = False

        signed_vol = 0.0
        for tri in me.loop_triangles:
            v0 = me.vertices[tri.vertices[0]].co
            v1 = me.vertices[tri.vertices[1]].co
            v2 = me.vertices[tri.vertices[2]].co
            signed_vol += v0.dot(v1.cross(v2)) / 6.0
        if signed_vol <= 0.0:
            neg_vol_meshes += 1

        for p in me.polygons:
            if p.area < 1e-8:
                degen_faces += 1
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

    print("=== ARCHWAY_GATE_R2_REPORT ===")
    print(f"OUTPUT: {OUTPUT_GLB}")
    print(f"MESH_COUNT: {len(all_objs)}  UNIQUE_PBR_MATS: {len(used_mats_global)} (req <= 12)")
    print(f"VERTS/FACES/TRIS: {total_verts} / {total_faces} / {total_tris}")
    print(f"SIZE_BYTES: {size_bytes} ({size_bytes / 1024.0:.2f} KB / {size_bytes / (1024.0 * 1024.0):.4f} MB)")
    print(f"SIZE_UNDER_1_6MB: {'PASS' if size_bytes < int(1.6 * 1024 * 1024) else 'FAIL'}")
    print(
        f"CENTRAL_ARCH_CLEAR_WIDTH (req >= 4.60m): {clear_center_w:.3f}m "
        f"X=[{left_x:.3f}, {right_x:.3f}] -> {'PASS' if clear_center_w >= 4.60 else 'FAIL'}"
    )
    print(
        f"CENTRAL_ARCH_CLEAR_HEIGHT (req >= 5.80m): {crown_y:.3f}m -> "
        f"{'PASS' if crown_y >= 5.80 else 'FAIL'}"
    )
    print(
        f"GODOT_LOCAL_BBOX: min=({min_g.x:.3f}, {min_g.y:.3f}, {min_g.z:.3f}) "
        f"max=({max_g.x:.3f}, {max_g.y:.3f}, {max_g.z:.3f}) "
        f"dims=({dims_g.x:.3f} x {dims_g.y:.3f} x {dims_g.z:.3f} m)"
    )
    print(
        f"CHECKS: OUTWARD_NORMALS={'PASS' if neg_vol_meshes == 0 else 'FAIL'} "
        f"PBR_OK={pbr_ok} UV_OK={uv_ok} XFORM_OK={xform_ok} "
        f"EMPTY_MAT_SLOTS={empty_slots} DEGEN_FACES={degen_faces}"
    )
    for obj in all_objs:
        me = obj.data
        print(
            f"  NODE {obj.name:28s} verts={len(me.vertices):5d} faces={len(me.polygons):5d} "
            f"tris={len(me.loop_triangles):5d} mat_slots={len(me.materials):2d} uv={len(me.uv_layers)}"
        )
    print("==============================")


if __name__ == "__main__":
    build_archway_gate()
