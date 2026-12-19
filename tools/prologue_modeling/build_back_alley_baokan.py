#!/usr/bin/env python3
"""
Procedural Blender 5.3.0 modeling & verification script for:
  BackAlleyBaokan.glb — Historical 1900s Chongqing Shibati ashlar sandstone
  retaining wall (条石堡坎), locked cast-iron spearhead gate, overhanging
  cross-alley arcade soffit & shuttered facade, blind curved stepped alley,
  and period micro-details enclosing S1 rear boundary.

Coordinate contract (Godot +X Right, +Y Up, +Z South):
  - Local ground base Z_blender = 0 (Godot Y = 0)
  - Spans X in [-8.0, +8.0m], Y in [-4.0, +14.0m], Z_godot in [+0.5, +14.0m]
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

OUTPUT_GLB = "/home/spark/dual_ontology_world_reconstruct_2/assets/architecture/prologue/BackAlleyBaokan.glb"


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
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.dissolve_degenerate(bm, dist=0.0005, edges=list(bm.edges))
    degen = [f for f in bm.faces if f.calc_area() < 1e-7]
    if degen:
        bmesh.ops.delete(bm, geom=degen, context="FACES")

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_box_uv(bm, scale=uv_scale)

    unique_mats: list[bpy.types.Material] = []
    mat_to_slot: dict[bpy.types.Material, int] = {}
    for f in bm.faces:
        old_idx = f.material_index
        mat = materials[old_idx] if 0 <= old_idx < len(materials) else materials[0]
        slot = mat_to_slot.get(mat)
        if slot is None:
            slot = len(unique_mats)
            mat_to_slot[mat] = slot
            unique_mats.append(mat)
        f.material_index = slot

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    for mat in unique_mats:
        mesh.materials.append(mat)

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
    segments: int = 8,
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


def add_prism_xz_extrude_y(
    bm: bmesh.types.BMesh,
    poly_gx_gz: list[tuple[float, float]],
    gy0: float,
    gy1: float,
    mat_idx: int = 0,
) -> None:
    """Create a vertical prism in Godot space from a 2D (gx, gz) polygon extruded from gy0 to gy1."""
    v0 = [bm.verts.new(g2b(gx, gy0, gz)) for (gx, gz) in poly_gx_gz]
    v1 = [bm.verts.new(g2b(gx, gy1, gz)) for (gx, gz) in poly_gx_gz]
    n = len(poly_gx_gz)
    try:
        f0 = bm.faces.new(list(reversed(v0)))
        f0.material_index = mat_idx
    except ValueError:
        pass
    try:
        f1 = bm.faces.new(v1)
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
    """Add a cylinder segment connecting two Godot-space points."""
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


def add_chain_link_g(
    bm: bmesh.types.BMesh,
    center_g: tuple[float, float, float],
    length_a: float,
    width_b: float,
    wire_r: float,
    rot_blender_euler: tuple[float, float, float],
    mat_idx: int,
) -> None:
    """Build a crisp forged iron chain link (4 bar sides)."""
    c_b = g2b(*center_g)
    mat_rot = (
        Matrix.Rotation(rot_blender_euler[2], 4, "Z")
        @ Matrix.Rotation(rot_blender_euler[1], 4, "Y")
        @ Matrix.Rotation(rot_blender_euler[0], 4, "X")
    )
    half_a = 0.5 * length_a
    half_b = 0.5 * width_b
    d = 2.0 * wire_r
    bars = [
        ((0.0, 0.0, +half_a), (width_b + d, d, d)),
        ((0.0, 0.0, -half_a), (width_b + d, d, d)),
        ((+half_b, 0.0, 0.0), (d * 0.90, d * 0.90, length_a - d * 0.20)),
        ((-half_b, 0.0, 0.0), (d * 0.90, d * 0.90, length_a - d * 0.20)),
    ]
    for lpos, lsize in bars:
        xform = (
            Matrix.Translation(c_b)
            @ mat_rot
            @ Matrix.Translation(Vector(lpos))
            @ Matrix.Diagonal((lsize[0], lsize[1], lsize[2], 1.0))
        )
        res = bmesh.ops.create_cube(bm, size=1.0, matrix=xform)
        verts = set(res["verts"])
        for f in bm.faces:
            if all(v in verts for v in f.verts):
                f.material_index = mat_idx


def add_scroll_arc_xy(
    bm: bmesh.types.BMesh,
    gz: float,
    cx: float,
    cy: float,
    radius: float,
    bar_w: float,
    bar_d: float,
    start_deg: float,
    end_deg: float,
    segs: int,
    mat_idx: int,
) -> None:
    """Add a wrought-iron C/S scroll arc in the Godot X-Y plane at constant Z."""
    for i in range(segs):
        a0 = math.radians(start_deg + (end_deg - start_deg) * (i / segs))
        a1 = math.radians(start_deg + (end_deg - start_deg) * ((i + 1) / segs))
        x0, y0 = cx + radius * math.cos(a0), cy + radius * math.sin(a0)
        x1, y1 = cx + radius * math.cos(a1), cy + radius * math.sin(a1)
        xm, ym = 0.5 * (x0 + x1), 0.5 * (y0 + y1)
        dx, dy = x1 - x0, y1 - y0
        seg_len = math.hypot(dx, dy)
        ang_y = -math.atan2(dy, dx)
        gz_seg = gz + (0.004 if i % 2 == 0 else -0.004)
        add_box_g(bm, (xm, ym, gz_seg), (seg_len * 1.10, bar_w, bar_d), mat_idx, rot_blender_euler=(0.0, ang_y, 0.0))


def add_weep_pipe(
    bm: bmesh.types.BMesh,
    gx: float,
    gy: float,
    gz: float,
    facing: str,
    mat_stone: int,
    mat_iron: int,
    mat_dark: int,
    mat_moss: int,
) -> None:
    """Add a Chongqing retaining wall weep pipe (泄水孔) with stone collar, iron sleeve & wet moss drip."""
    if facing == "-Z":
        add_cylinder_g(bm, (gx, gy, gz - 0.020), 0.088, 0.082, 0.050, 8, mat_stone, (math.radians(90.0), 0.0, 0.0))
        add_cylinder_g(bm, (gx, gy, gz - 0.065), 0.050, 0.050, 0.130, 8, mat_iron, (math.radians(90.0), 0.0, 0.0))
        add_cylinder_g(bm, (gx, gy, gz - 0.128), 0.036, 0.036, 0.014, 8, mat_dark, (math.radians(90.0), 0.0, 0.0))
        drip_h = min(0.75, max(0.30, gy - 0.12))
        add_box_g(bm, (gx, gy - 0.08 - 0.5 * drip_h, gz - 0.018), (0.14, drip_h, 0.016), mat_moss)
    elif facing == "+X":
        add_cylinder_g(bm, (gx + 0.020, gy, gz), 0.088, 0.082, 0.050, 8, mat_stone, (0.0, math.radians(90.0), 0.0))
        add_cylinder_g(bm, (gx + 0.065, gy, gz), 0.050, 0.050, 0.130, 8, mat_iron, (0.0, math.radians(90.0), 0.0))
        add_cylinder_g(bm, (gx + 0.128, gy, gz), 0.036, 0.036, 0.014, 8, mat_dark, (0.0, math.radians(90.0), 0.0))
        drip_h = min(0.75, max(0.30, gy - 0.12))
        add_box_g(bm, (gx + 0.018, gy - 0.08 - 0.5 * drip_h, gz), (0.016, drip_h, 0.14), mat_moss)
    elif facing == "-X":
        add_cylinder_g(bm, (gx - 0.020, gy, gz), 0.088, 0.082, 0.050, 8, mat_stone, (0.0, math.radians(90.0), 0.0))
        add_cylinder_g(bm, (gx - 0.065, gy, gz), 0.050, 0.050, 0.130, 8, mat_iron, (0.0, math.radians(90.0), 0.0))
        add_cylinder_g(bm, (gx - 0.128, gy, gz), 0.036, 0.036, 0.014, 8, mat_dark, (0.0, math.radians(90.0), 0.0))
        drip_h = min(0.75, max(0.30, gy - 0.12))
        add_box_g(bm, (gx - 0.018, gy - 0.08 - 0.5 * drip_h, gz), (0.016, drip_h, 0.14), mat_moss)


def add_weep_arch_lintel(bm, gx, gy, gz, facing, mat_stone=0, mat_mortar=2):
    """R19: Compact 5-voussoir weathered Sichuan sandstone weep-arch lintel."""
    angles = (-0.52, -0.26, 0.0, 0.26, 0.52)
    r = 0.22
    for i, ang in enumerate(angles):
        is_key = (i == 2)
        h_v = 0.14 if is_key else 0.11
        w_v = 0.085
        d_v = 0.09 if is_key else 0.075
        ox = math.sin(ang) * r
        oy = math.cos(ang) * r - 0.04
        m = mat_stone if (i % 2 == 0) else mat_mortar
        if facing == "-Z":
            add_box_g(bm, (gx + ox, gy + oy, gz - d_v * 0.45),
                      (w_v, h_v, d_v), mat_idx=m, rot_blender_euler=(0.0, ang, 0.0))
        else:
            sgn = 1.0 if facing == "+X" else -1.0
            add_box_g(bm, (gx + sgn * d_v * 0.45, gy + oy, gz + ox),
                      (d_v, h_v, w_v), mat_idx=m, rot_blender_euler=(ang, 0.0, 0.0))


def add_stone_drainage_spout(bm, gx, gy, gz_wall, mat_stone=0, mat_dark=2, mat_shadow=22):
    """R19: Carved Sichuan stone drainage spout (石水嘴) projecting -Z; stays behind Z=+0.50."""
    add_box_g(bm, (gx, gy, gz_wall - 0.04), (0.28, 0.20, 0.10), mat_idx=mat_dark)
    add_box_g(bm, (gx, gy - 0.02, gz_wall - 0.20), (0.18, 0.13, 0.30), mat_idx=mat_stone)
    add_box_g(bm, (gx, gy - 0.045, gz_wall - 0.35), (0.20, 0.08, 0.09), mat_idx=mat_stone,
              rot_blender_euler=(0.14, 0.0, 0.0))
    add_box_g(bm, (gx, gy + 0.025, gz_wall - 0.24), (0.09, 0.04, 0.26), mat_idx=mat_shadow)


def add_tie_rod_washer(bm, gx, gy, gz, mat_iron=8):
    """R19: 1900s cast-iron cruciform tie-rod anchor washer facing -Z."""
    add_cylinder_g(bm, (gx, gy, gz - 0.012), 0.115, 0.110, 0.024, segments=8,
                   mat_idx=mat_iron, rot_blender_euler=(1.5707963, 0.0, 0.0))
    add_box_g(bm, (gx, gy, gz - 0.026), (0.28, 0.055, 0.022), mat_idx=mat_iron)
    add_box_g(bm, (gx, gy, gz - 0.026), (0.055, 0.28, 0.022), mat_idx=mat_iron)
    add_box_g(bm, (gx, gy, gz - 0.042), (0.055, 0.055, 0.030), mat_idx=mat_iron)


def add_slotted_grate(
    bm: bmesh.types.BMesh,
    center_g: tuple[float, float, float],
    length: float,
    width: float,
    along_x: bool,
    mat_iron: int,
) -> None:
    """Add a flush slotted cast-iron drainage grate with outer frame and 5 slot bars."""
    gx, gy, gz = center_g
    h = 0.024
    frame_w = 0.028
    if along_x:
        add_box_g(bm, (gx, gy, gz - 0.5 * width + 0.5 * frame_w), (length, h, frame_w), mat_iron)
        add_box_g(bm, (gx, gy, gz + 0.5 * width - 0.5 * frame_w), (length, h, frame_w), mat_iron)
        add_box_g(bm, (gx - 0.5 * length + 0.5 * frame_w, gy, gz), (frame_w, h, width - 2.0 * frame_w), mat_iron)
        add_box_g(bm, (gx + 0.5 * length - 0.5 * frame_w, gy, gz), (frame_w, h, width - 2.0 * frame_w), mat_iron)
        inner_w = width - 2.0 * frame_w
        for k in range(5):
            frac = (k + 1) / 6.0 - 0.5
            add_box_g(bm, (gx, gy, gz + frac * inner_w), (length - 2.0 * frame_w, h * 0.85, 0.016), mat_iron)
    else:
        add_box_g(bm, (gx - 0.5 * width + 0.5 * frame_w, gy, gz), (frame_w, h, length), mat_iron)
        add_box_g(bm, (gx + 0.5 * width - 0.5 * frame_w, gy, gz), (frame_w, h, length), mat_iron)
        add_box_g(bm, (gx, gy, gz - 0.5 * length + 0.5 * frame_w), (width - 2.0 * frame_w, h, frame_w), mat_iron)
        add_box_g(bm, (gx, gy, gz + 0.5 * length - 0.5 * frame_w), (width - 2.0 * frame_w, h, frame_w), mat_iron)
        inner_w = width - 2.0 * frame_w
        for k in range(5):
            frac = (k + 1) / 6.0 - 0.5
            add_box_g(bm, (gx + frac * inner_w, gy, gz), (0.016, h * 0.85, length - 2.0 * frame_w), mat_iron)


def add_shuttered_window_bay(
    bm: bmesh.types.BMesh,
    cx: float,
    cy: float,
    face_z: float,
    width: float,
    height: float,
    is_lit: bool,
    mat_timber: int,
    mat_teal: int,
    mat_teal_dark: int,
    mat_stone: int,
    mat_dark: int,
    mat_glow: int,
) -> None:
    """Add a 1900s Chongqing/Taisho recessed window with stone sill & oxidized teal shutters."""
    inner_mat = mat_glow if is_lit else mat_dark
    add_box_g(bm, (cx, cy, face_z + 0.04), (width - 0.10, height - 0.10, 0.03), inner_mat)
    add_box_g(bm, (cx, cy - 0.5 * height - 0.05, face_z - 0.06), (width + 0.24, 0.11, 0.20), mat_stone)
    add_box_g(bm, (cx, cy + 0.5 * height + 0.06, face_z - 0.05), (width + 0.22, 0.13, 0.18), mat_stone)
    add_box_g(bm, (cx - 0.5 * width + 0.04, cy, face_z - 0.01), (0.08, height, 0.12), mat_timber)
    add_box_g(bm, (cx + 0.5 * width - 0.04, cy, face_z - 0.01), (0.08, height, 0.12), mat_timber)
    add_box_g(bm, (cx, cy, face_z + 0.01), (0.05, height - 0.10, 0.06), mat_timber)
    add_box_g(bm, (cx, cy + 0.08, face_z + 0.01), (width - 0.10, 0.05, 0.06), mat_timber)
    sh_w = 0.44 * width
    sh_h = height - 0.08
    for sx in (-1, 1):
        sx_pos = cx + sx * (0.5 * width + 0.5 * sh_w - 0.06)
        add_box_g(bm, (sx_pos, cy, face_z - 0.045), (sh_w, sh_h, 0.042), mat_teal)
        for li in range(3):
            ly = cy - 0.26 * sh_h + li * (0.26 * sh_h)
            dz_l = 0.004 * li + (0.002 if sx > 0 else 0.0)
            add_box_g(bm, (sx_pos, ly, face_z - 0.068 + dz_l), (sh_w - 0.06, 0.052, 0.018), mat_teal_dark, (0.35 + 0.03 * (li - 1), 0.0, 0.0))


def build_back_alley_baokan() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # =========================================================================
    # MASTER PALETTE PBR MATERIALS (Consolidated to 12 shared Ligne Claire mats)
    # =========================================================================
    mat_sandstone_a = make_pbr_material("Mat_ShibatiSandstone", "#A69986", roughness=0.88, metallic=0.0)
    mat_sandstone_b = mat_sandstone_a
    mat_paving = mat_sandstone_a

    mat_sandstone_c = make_pbr_material("Mat_SandstoneDarkMortar", "#787063", roughness=0.91, metallic=0.0)
    mat_mortar = mat_sandstone_c

    mat_red_brick = mat_sandstone_c  # consolidated minor red-brick pier/upper wall -> Mat_SandstoneDarkMortar (-1 DC)

    mat_plaster = make_pbr_material("Mat_AgedShikkuiPlaster", "#DFD5C3", roughness=0.84, metallic=0.0)
    mat_cream_quoin = mat_plaster

    mat_iron = make_pbr_material("Mat_CastWroughtIron", "#2B2E33", roughness=0.42, metallic=0.78)
    mat_galv = mat_iron
    mat_shadow_dark = mat_iron

    mat_brass = make_pbr_material("Mat_AgedBrass", "#CBA45C", roughness=0.30, metallic=0.86)

    mat_timber_dark = make_pbr_material("Mat_DarkCedarTimber", "#523522", roughness=0.77, metallic=0.0)
    mat_timber_mid = mat_timber_dark

    mat_teal = make_pbr_material("Mat_OxidizedTealShutter", "#45726A", roughness=0.58, metallic=0.18)
    mat_teal_dark = mat_teal
    mat_moss = mat_teal

    mat_roof_tile = mat_sandstone_c  # consolidated 84-tri slate tile (-1 DC)
    mat_enamel_blue = mat_teal  # consolidated 12-tri enamel blue sign (-1 DC)

    mat_porcelain = mat_plaster  # consolidated 336-tri porcelain plaque/insulators -> aged plaster (-1 DC)
    mat_enamel_white = mat_porcelain

    mat_lantern_glow = make_pbr_material(
        "Mat_WarmLanternGlow", "#FFDA93", roughness=0.20, metallic=0.0, emission_hex="#FFDA93", emission_strength=2.6
    )
    mat_window_glow = mat_lantern_glow

    all_mats = [
        mat_sandstone_a,   # 0
        mat_sandstone_b,   # 1
        mat_sandstone_c,   # 2
        mat_mortar,        # 3
        mat_moss,          # 4
        mat_paving,        # 5
        mat_red_brick,     # 6
        mat_cream_quoin,   # 7
        mat_iron,          # 8
        mat_brass,         # 9
        mat_timber_dark,   # 10
        mat_timber_mid,    # 11
        mat_plaster,       # 12
        mat_teal,          # 13
        mat_teal_dark,     # 14
        mat_roof_tile,     # 15
        mat_galv,          # 16
        mat_enamel_blue,   # 17
        mat_enamel_white,  # 18
        mat_porcelain,     # 19
        mat_lantern_glow,  # 20
        mat_window_glow,   # 21
        mat_shadow_dark,   # 22
    ]

    # =========================================================================
    # 1. CHONGQING SHIBATI ASHLAR SANDSTONE RETAINING WALL (条石堡坎)
    #    - 380mm courses, 1:8 batter slope (dZ = dY / 8.0)
    #    - 3 pairs of stepped buttresses
    #    - 10 staggered cast-iron/stone weep pipes (泄水孔)
    #    - Foundation extending down to Y = -4.0m, rear enclosure to Z = +14.0m
    # =========================================================================
    bm_wall = bmesh.new()

    COURSE_H = 0.380  # 380mm ashlar courses
    BATTER = 1.0 / 8.0  # 1:8 batter slope
    Y_TOP_WALL = 3.980
    Z_FRONT_AT_Y0 = 1.050

    def front_wall_z(y_val: float) -> float:
        return Z_FRONT_AT_Y0 + y_val * BATTER

    # Deep subsurface battered foundation plinth (Y = -4.00 .. -0.20m) in 3 stepped Shibati cyclopean tiers
    # Steps inward slightly on sides & rear as it rises -> authentic hillside batter + zero coplanar overlap!
    sub_tiers = [
        (-4.00, -2.66, 16.00, 14.00),
        (-2.66, -1.42, 15.84, 13.92),
        (-1.42, -0.20, 15.68, 13.84),
    ]
    for ti, (ty0, ty1, w_x, zb_t) in enumerate(sub_tiers):
        ty_mid = 0.5 * (ty0 + ty1)
        zf = front_wall_z(ty_mid)
        add_box_g(bm_wall, (0.0, ty_mid, 0.5 * (zf + zb_t)), (w_x, (ty1 - ty0) - 0.010, zb_t - zf), mat_idx=0 if ti % 2 == 0 else 2)
        # Stepped stone batter coping ledge along flanks & rear of each tier
        add_box_g(bm_wall, (0.0, ty1 - 0.044, 0.5 * (zf + zb_t)), (w_x + 0.06 if w_x < 15.94 else 16.00, 0.072, zb_t - zf), mat_idx=0)

    # Above-grade & datum 380mm ashlar sandstone courses (Y = -0.20 .. +3.98m, 11 courses @ 380mm)
    # Wing cores stop cleanly at zb = 11.78m (zero coplanar overlap with rear bastion starting at Z = 11.82m!)
    for ci in range(11):
        cy0 = -0.20 + ci * COURSE_H
        cy_mid = cy0 + 0.5 * COURSE_H
        if cy_mid > Y_TOP_WALL:
            break
        zf = front_wall_z(cy_mid)
        zb = 11.780
        # Slight 1:16 side batter as retaining wall rises above ground
        side_inset = 0.16 + max(0.0, cy_mid) * 0.05
        for side in (-1, 1):
            x_in = 2.08
            x_out = 8.00 - side_inset
            cx_core = side * 0.5 * (x_in + x_out)
            add_box_g(bm_wall, (cx_core, cy_mid, 0.5 * (zf + 0.03 + zb)), (x_out - x_in, COURSE_H - 0.008, zb - (zf + 0.03)), mat_idx=0 if ci % 2 == 0 else 2)

            # Staggered running-bond 380mm ashlar sandstone blocks (~1.19m wide, 5 blocks per wing)
            x_start = 2.02
            wing_len = 8.00 - x_start
            n_blocks = 5
            bw = wing_len / n_blocks
            stagger = (0.38 * bw) if (ci % 2 == 1) else 0.0
            x_cursor = x_start
            bi = 0
            while x_cursor < 7.99:
                this_w = (bw - stagger) if (bi == 0 and stagger > 0.0) else bw
                if x_cursor + this_w > 8.00:
                    this_w = 8.00 - x_cursor
                bx = side * (x_cursor + 0.5 * this_w)
                proud = 0.014 if ((ci + bi) % 2 == 0) else 0.0
                m_i = (ci + bi * 2) % 3
                add_box_g(
                    bm_wall,
                    (bx, cy_mid, zf + 0.08 - proud),
                    (this_w - 0.024, COURSE_H - 0.026, 0.20 + proud),
                    mat_idx=m_i,
                )
                x_cursor += this_w
                bi += 1

    # Inner alley battered 380mm ashlar sidewalls (Z in [+1.25, +11.60m], Y in [0.0, +3.98m])
    for ci in range(10):
        cy0 = ci * COURSE_H
        cy_mid = cy0 + 0.5 * COURSE_H
        x_face = 2.02 + cy_mid * BATTER
        for side in (-1, 1):
            add_box_g(bm_wall, (side * (x_face + 0.16), cy_mid, 6.45), (0.30, COURSE_H, 10.40), mat_idx=3)
            n_z = 6
            z0, z1 = 1.25, 11.60
            dz = (z1 - z0) / n_z
            for zi in range(n_z):
                shift = (0.30 * dz) if (ci % 2 == 1 and 0 < zi < n_z - 1) else 0.0
                bz = z0 + (zi + 0.5) * dz + shift * 0.15
                proud = 0.012 if ((ci + zi) % 2 == 0) else 0.0
                m_i = (ci + zi) % 3
                add_box_g(
                    bm_wall,
                    (side * (x_face + 0.09 - proud), cy_mid, bz),
                    (0.20 + proud, COURSE_H - 0.026, dz - 0.026),
                    mat_idx=m_i,
                )

    # Rear closing bastion retaining base (Y = -0.20 .. +3.98m ONLY, Z = 11.82 .. 13.76m -> zero coplanar overlap!)
    add_box_g(bm_wall, (0.0, 1.89, 12.79), (15.56, 4.18, 1.94), mat_idx=0)
    # Stepped Chongqing Shibati sandstone batter ledges & coping caps wrapping flanks & rear (Y=0.0, 1.95, 3.98m)
    for ly, lw, ld in ((0.00, 15.80, 12.50), (1.95, 15.64, 12.40), (3.98, 15.92, 12.70)):
        add_box_g(bm_wall, (0.0, ly, 7.50), (lw, 0.16, ld), mat_idx=7) if ly == 3.98 else None
    # Side & rear sandstone batter stringcourses at Y = +1.95m
    for side in (-1, 1):
        add_box_g(bm_wall, (side * 7.72, 1.95, 7.65), (0.28, 0.18, 12.20), mat_idx=7)
        add_box_g(bm_wall, (side * 7.68, 3.97, 7.65), (0.36, 0.18, 12.40), mat_idx=7)
        # Front stone coping ledge capping retaining wall at Y = +3.97m
        add_box_g(bm_wall, (side * 5.00, 3.97, front_wall_z(3.97) + 0.25), (5.80, 0.14, 0.72), mat_idx=0)
    # Rear sandstone batter ledge & coping cap at Z = +13.76..13.92m
    add_box_g(bm_wall, (0.0, 1.95, 13.78), (15.64, 0.18, 0.24), mat_idx=7)
    add_box_g(bm_wall, (0.0, 3.97, 13.80), (15.72, 0.20, 0.28), mat_idx=7)

    # 3 PAIRS OF STEPPED BUTTRESSES (扶壁)
    buttress_tiers_front = [
        (-4.00, 0.76, 0.54, 0.94),
        (0.76, 2.28, 0.38, 0.84),
        (2.28, 3.90, 0.24, 0.74),
    ]
    for bx_abs in (6.60, 3.85):
        for side in (-1, 1):
            bx = side * bx_abs
            for ti, (ty0, ty1, proj, bw) in enumerate(buttress_tiers_front):
                ty_mid = 0.5 * (ty0 + ty1)
                z_wall = front_wall_z(ty_mid)
                z_front = max(0.505, z_wall - proj)
                z_back = z_wall + 0.35
                add_box_g(bm_wall, (bx, ty_mid, 0.5 * (z_front + z_back)), (bw, ty1 - ty0, z_back - z_front), mat_idx=ti % 2)
                cap_z_front = max(0.50, z_front - 0.03)
                add_box_g(bm_wall, (bx, ty1 + 0.045, 0.5 * (cap_z_front + z_back)), (bw + 0.08, 0.09, z_back - cap_z_front), mat_idx=7)

    buttress_tiers_alley = [
        (0.00, 1.35, 0.34, 0.68),
        (1.35, 2.65, 0.24, 0.60),
        (2.65, 3.90, 0.16, 0.52),
    ]
    for side in (-1, 1):
        for ti, (ty0, ty1, proj, bz_w) in enumerate(buttress_tiers_alley):
            ty_mid = 0.5 * (ty0 + ty1)
            x_w = 2.02 + ty_mid * BATTER
            x_in = x_w - proj
            x_out = x_w + 0.22
            add_box_g(bm_wall, (side * 0.5 * (x_in + x_out), ty_mid, 5.25), (x_out - x_in, ty1 - ty0, bz_w), mat_idx=ti % 2)
            add_box_g(bm_wall, (side * 0.5 * (x_in - 0.03 + x_out), ty1 + 0.04, 5.25), (x_out - x_in + 0.06, 0.08, bz_w + 0.08), mat_idx=7)

    # 10 STAGGERED CAST-IRON / STONE WEEP PIPES (泄水孔)
    front_weeps = [
        (-5.55, 0.95),
        (-2.85, 0.95),
        (+2.85, 0.95),
        (+5.55, 0.95),
        (-4.85, 2.47),
        (+4.85, 2.47),
    ]
    for wx, wy in front_weeps:
        wz = front_wall_z(wy) - 0.02
        add_weep_pipe(bm_wall, wx, wy, wz, "-Z", mat_stone=7, mat_iron=8, mat_dark=22, mat_moss=4)
        add_weep_arch_lintel(bm_wall, wx, wy, wz, "-Z", mat_stone=0, mat_mortar=2)

    alley_weeps = [
        (-1, 1.14, 3.35),
        (+1, 1.14, 3.35),
        (-1, 2.66, 6.40),
        (+1, 2.66, 6.40),
    ]
    for side, wy, wz in alley_weeps:
        wx = side * (2.02 + wy * BATTER - 0.02)
        facing = "+X" if side == -1 else "-X"
        add_weep_pipe(bm_wall, wx, wy, wz, facing, mat_stone=7, mat_iron=8, mat_dark=22, mat_moss=4)
        add_weep_arch_lintel(bm_wall, wx, wy, wz, facing, mat_stone=0, mat_mortar=2)

    # R19: 4 carved stone drainage spouts (石水嘴) & 4 lower retaining-wall cast-iron tie-rod washers
    z_coping_front = front_wall_z(3.97) + 0.25 - 0.36
    for sx in (-5.90, -3.20, 3.20, 5.90):
        add_stone_drainage_spout(bm_wall, sx, 3.92, z_coping_front, mat_stone=0, mat_dark=2, mat_shadow=22)
    z_washer_low = front_wall_z(3.15)
    for wx_t in (-5.20, -2.70, 2.70, 5.20):
        add_tie_rod_washer(bm_wall, wx_t, 3.15, z_washer_low, mat_iron=8)

    # Wet moss skirt strips along base of front retaining wings (Y = 0.0..0.24m)
    for side in (-1, 1):
        add_box_g(bm_wall, (side * 5.02, 0.12, front_wall_z(0.12) - 0.022), (5.92, 0.24, 0.024), mat_idx=4)

    obj_wall = finalize_mesh_obj("Baokan_RetainingWall", bm_wall, all_mats, uv_scale=0.5)

    # =========================================================================
    # 2. DRAINAGE CHANNEL, 8 SLOTTED IRON GRATES & BLIND CURVED STEPPED ALLEY
    #    - Base wet moss/drainage channel with 8 slotted cast-iron grates
    #    - 8 sandstone steps (175x350mm), steps 5-8 curving 48 deg into shadow
    # =========================================================================
    bm_ground = bmesh.new()

    add_box_g(bm_ground, (0.0, -0.14, 1.35), (4.20, 0.12, 1.70), mat_idx=3)
    for ix in range(4):
        fx = -1.50 + ix * 1.00
        add_box_g(bm_ground, (fx, -0.04, 0.63), (0.97, 0.08, 0.26), mat_idx=5)
    for ix in range(4):
        for iz in range(2):
            fx = -1.35 + ix * 0.90
            fz = 1.30 + iz * 0.60
            add_box_g(bm_ground, (fx, -0.04, fz), (0.87, 0.08, 0.57), mat_idx=5)

    # Wet moss / drainage channel trough across threshold & along sidewalls
    add_box_g(bm_ground, (0.0, -0.085, 0.88), (4.06, 0.024, 0.24), mat_idx=4)
    for side in (-1, 1):
        add_box_g(bm_ground, (side * 1.92, -0.085, 1.60), (0.24, 0.024, 1.24), mat_idx=4)
        add_box_g(bm_ground, (side * 1.78, -0.025, 1.60), (0.05, 0.05, 1.20), mat_idx=1)

    # 8 Slotted Cast-Iron Grates (4 across threshold + 2 left + 2 right)
    for gx_g in (-1.38, -0.46, +0.46, +1.38):
        add_slotted_grate(bm_ground, (gx_g, -0.012, 0.88), length=0.84, width=0.22, along_x=True, mat_iron=8)
    for side in (-1, 1):
        for gz_g in (1.32, 1.92):
            add_slotted_grate(bm_ground, (side * 1.92, -0.012, gz_g), length=0.54, width=0.22, along_x=False, mat_iron=8)

    # BLIND CURVED STEPPED ALLEY (Z = +2.20 .. +11.50m)
    STEP_RISE = 0.175
    STEP_TREAD = 0.350
    for k in range(4):
        sy_top = (k + 1) * STEP_RISE
        sz0 = 2.20 + k * STEP_TREAD
        sz1 = sz0 + STEP_TREAD
        add_box_g(bm_ground, (0.0, 0.5 * (sy_top - 0.10), 0.5 * (sz0 + sz1)), (3.88, sy_top + 0.10, STEP_TREAD), mat_idx=k % 2)
        add_box_g(bm_ground, (0.0, sy_top - 0.019, sz0 - 0.012), (3.84, 0.038, 0.048), mat_idx=0)
        for side in (-1, 1):
            add_box_g(bm_ground, (side * 1.94, sy_top + 0.04, 0.5 * (sz0 + sz1)), (0.16, 0.12, STEP_TREAD), mat_idx=4)

    # Mid-alley landing (Z = +3.60 .. +5.40m, Y = +0.70m)
    add_box_g(bm_ground, (0.0, 0.30, 4.50), (4.04, 0.80, 1.80), mat_idx=5)
    for ix in range(3):
        for iz in range(2):
            add_box_g(bm_ground, (-1.20 + ix * 1.20, 0.708, 4.05 + iz * 0.90), (1.14, 0.016, 0.84), mat_idx=(ix + iz) % 2)

    # Steps 5-8: Curving 48 degrees toward +X into deep shadow
    CURVE_TOTAL_DEG = 48.0
    PIVOT_X = 1.40 / math.radians(CURVE_TOTAL_DEG)  # 1.67113m -> 350mm centerline arc per step
    PIVOT_Z = 5.400
    R_IN = PIVOT_X - 1.20
    R_OUT = PIVOT_X + 1.20

    def curve_pt(radius: float, deg: float) -> tuple[float, float]:
        rad = math.radians(deg)
        return (PIVOT_X - radius * math.cos(rad), PIVOT_Z + radius * math.sin(rad))

    for k in range(4):
        step_idx = 4 + k
        a0 = k * (CURVE_TOTAL_DEG / 4.0)
        a1 = (k + 1) * (CURVE_TOTAL_DEG / 4.0)
        sy_top = (step_idx + 1) * STEP_RISE
        poly = [curve_pt(R_IN, a0), curve_pt(R_OUT, a0), curve_pt(R_OUT, a1), curve_pt(R_IN, a1)]
        add_prism_xz_extrude_y(bm_ground, poly, gy0=0.0, gy1=sy_top, mat_idx=k % 2)
        a_nose = a0 - 1.2
        poly_nose = [
            curve_pt(R_IN + 0.02, a_nose),
            curve_pt(R_OUT - 0.02, a_nose),
            curve_pt(R_OUT - 0.02, a0 + 1.5),
            curve_pt(R_IN + 0.02, a0 + 1.5),
        ]
        add_prism_xz_extrude_y(bm_ground, poly_nose, gy0=sy_top - 0.036, gy1=sy_top, mat_idx=0)

    # Upper curved blind alley floor & deep-shadow closing walls
    rad48 = math.radians(CURVE_TOTAL_DEG)
    tx, tz = math.sin(rad48), math.cos(rad48)
    p_in0 = curve_pt(R_IN, CURVE_TOTAL_DEG)
    p_out0 = curve_pt(R_OUT, CURVE_TOTAL_DEG)
    ext_len = 5.40
    p_in1 = (p_in0[0] + tx * ext_len, p_in0[1] + tz * ext_len)
    p_out1 = (p_out0[0] + tx * ext_len, p_out0[1] + tz * ext_len)
    add_prism_xz_extrude_y(bm_ground, [p_in0, p_out0, p_out1, p_in1], gy0=0.0, gy1=1.40, mat_idx=2)

    inner_wall_poly = [
        (PIVOT_X - R_IN, PIVOT_Z),
        curve_pt(R_IN, 24.0),
        p_in0,
        p_in1,
        (p_in1[0] + 1.40, p_in1[1] - 0.80),
        (PIVOT_X + 1.20, PIVOT_Z),
    ]
    add_prism_xz_extrude_y(bm_ground, inner_wall_poly, gy0=0.0, gy1=12.10, mat_idx=2)

    outer_wall_poly = [
        (p_out0[0] - 0.65 * tz, p_out0[1] + 0.65 * tx),
        p_out0,
        p_out1,
        (p_out1[0] - 0.65 * tz, p_out1[1] + 0.65 * tx),
    ]
    add_prism_xz_extrude_y(bm_ground, outer_wall_poly, gy0=0.0, gy1=12.10, mat_idx=2)

    end_mid_x = 0.5 * (p_in1[0] + p_out1[0])
    end_mid_z = 0.5 * (p_in1[1] + p_out1[1])
    add_box_g(bm_ground, (end_mid_x, 6.05, end_mid_z), (3.40, 12.10, 0.50), mat_idx=22, rot_blender_euler=(0.0, 0.0, -rad48))
    add_box_g(bm_ground, (0.0, 12.10, 10.20), (14.40, 0.30, 5.20), mat_idx=10)

    obj_ground = finalize_mesh_obj("Baokan_DrainageAndSteps", bm_ground, all_mats, uv_scale=0.5)

    # =========================================================================
    # 3. LOCKED 1900s CAST-IRON SPEARHEAD GATE (Z_godot = +1.40m)
    #    - 520x520mm brick-and-quoin piers with pyramid caps
    #    - Double iron leaves (20x20mm square bars @ 120mm OC, 20 spearheads)
    #    - Scrollwork transom with central medallion
    #    - Riveted lockbox + 18-link hanging iron chain + brass padlock
    # =========================================================================
    bm_gate = bmesh.new()

    GATE_Z = 1.400
    PIER_X = 1.760
    PIER_W = 0.520  # 520 x 520mm

    for side in (-1, 1):
        px = side * PIER_X
        add_box_g(bm_gate, (px, 0.105, GATE_Z), (0.62, 0.51, 0.62), mat_idx=0)
        add_box_g(bm_gate, (px, 0.39, GATE_Z), (0.57, 0.06, 0.57), mat_idx=7)
        add_box_g(bm_gate, (px, 1.83, GATE_Z), (PIER_W, 2.82, PIER_W), mat_idx=6)
        # 10 alternating limestone quoin courses (crisp 260mm rhythm)
        for qi in range(10):
            qy = 0.55 + qi * 0.275
            is_long = (qi % 2 == 0)
            qx_len = 0.23 if is_long else 0.14
            qz_len = 0.14 if is_long else 0.23
            for sx in (-1, 1):
                for sz in (-1, 1):
                    add_box_g(
                        bm_gate,
                        (px + sx * (0.26 - 0.5 * qx_len + 0.014), qy, GATE_Z + sz * (0.26 - 0.5 * qz_len + 0.014)),
                        (qx_len + 0.014, 0.215, qz_len + 0.014),
                        mat_idx=7,
                    )
        add_box_g(bm_gate, (px, 3.30, GATE_Z), (0.62, 0.12, 0.62), mat_idx=7)
        add_cylinder_g(
            bm_gate,
            (px, 3.52, GATE_Z),
            radius1=0.41,
            radius2=0.03,
            height_y=0.32,
            segments=4,
            mat_idx=0,
            rot_blender_euler=(0.0, 0.0, math.radians(45.0)),
        )
        add_cylinder_g(bm_gate, (px, 3.71, GATE_Z), 0.042, 0.042, 0.075, 6, mat_idx=8)

    # Double Cast-Iron Gate Leaves
    for side in (-1, 1):
        leaf_cx = side * 0.7475
        leaf_w = 1.465
        add_box_g(bm_gate, (side * 1.4575, 1.29, GATE_Z), (0.045, 2.46, 0.045), mat_idx=8)
        add_box_g(bm_gate, (side * 0.0375, 1.29, GATE_Z), (0.045, 2.46, 0.045), mat_idx=8)
        for hy in (0.38, 1.32, 2.28):
            add_box_g(bm_gate, (side * 1.49, hy, GATE_Z), (0.08, 0.055, 0.06), mat_idx=8)
        for ry, rh in ((0.085, 0.050), (0.44, 0.044), (1.22, 0.055), (2.22, 0.044), (2.49, 0.055)):
            add_box_g(bm_gate, (leaf_cx, ry, GATE_Z), (leaf_w - 0.090, rh, 0.042), mat_idx=8)
        add_box_g(bm_gate, (leaf_cx, 0.265, GATE_Z), (leaf_w - 0.090, 0.31, 0.014), mat_idx=8)
        add_box_g(bm_gate, (leaf_cx, 0.83, GATE_Z + 0.004 * side), (leaf_w - 0.10, 0.024, 0.022), mat_idx=8, rot_blender_euler=(0.0, side * 0.42, 0.0))

        # 10 Square Vertical Bars (20x20mm) @ 120mm OC per leaf -> 20 bars & 20 spearhead finials
        for k in range(10):
            bx = side * (0.140 + k * 0.120)
            add_box_g(bm_gate, (bx, 1.48, GATE_Z), (0.020, 2.08, 0.020), mat_idx=8)
            add_box_g(bm_gate, (bx, 2.545, GATE_Z), (0.036, 0.022, 0.036), mat_idx=8)
            add_cylinder_g(bm_gate, (bx, 2.585, GATE_Z + 0.003 * (k % 2)), 0.016, 0.030, 0.055, 4, mat_idx=8, rot_blender_euler=(0.0, 0.0, math.radians(45.0)))
            add_cylinder_g(bm_gate, (bx, 2.660, GATE_Z + 0.003 * (k % 2)), 0.030, 0.003, 0.095, 4, mat_idx=8, rot_blender_euler=(0.0, 0.0, math.radians(45.0)))
            # Forged diamond rings between upper rails on alternating bays
            if k < 9 and k % 2 == 0:
                rx = bx + side * 0.060
                add_scroll_arc_xy(bm_gate, GATE_Z, rx, 2.355, 0.050, 0.014, 0.018, 0.0, 360.0, 4, mat_idx=8)

    # Scrollwork Transom with Central Medallion
    add_box_g(bm_gate, (0.0, 2.76, GATE_Z), (3.02, 0.048, 0.048), mat_idx=8)
    add_box_g(bm_gate, (0.0, 3.48, GATE_Z), (3.02, 0.048, 0.048), mat_idx=8)
    for tx_m in (-1.47, -0.52, +0.52, +1.47):
        add_box_g(bm_gate, (tx_m, 3.12, GATE_Z), (0.034, 0.672, 0.034), mat_idx=8)
    for side in (-1, 1):
        add_scroll_arc_xy(bm_gate, GATE_Z, side * 1.20, 3.12, 0.21, 0.020, 0.024, 15.0, 315.0, 6, mat_idx=8)
        add_scroll_arc_xy(bm_gate, GATE_Z, side * 0.78, 3.12, 0.21, 0.020, 0.024, 195.0, 495.0, 6, mat_idx=8)
        add_scroll_arc_xy(bm_gate, GATE_Z, side * 0.99, 3.30, 0.11, 0.016, 0.022, 0.0, 270.0, 5, mat_idx=8)
        add_scroll_arc_xy(bm_gate, GATE_Z, side * 0.99, 2.94, 0.11, 0.016, 0.022, 90.0, 360.0, 5, mat_idx=8)

    add_scroll_arc_xy(bm_gate, GATE_Z, 0.0, 3.12, 0.31, 0.028, 0.032, 0.0, 360.0, 12, mat_idx=8)
    add_scroll_arc_xy(bm_gate, GATE_Z, 0.0, 3.12, 0.23, 0.020, 0.028, 0.0, 360.0, 10, mat_idx=9)
    for k in range(4):
        ang_y = k * (math.pi / 4.0)
        add_box_g(bm_gate, (0.0, 3.12, GATE_Z), (0.44, 0.022, 0.022), mat_idx=9, rot_blender_euler=(0.0, ang_y, 0.0))
    add_cylinder_g(bm_gate, (0.0, 3.12, GATE_Z), 0.075, 0.055, 0.052, 8, mat_idx=9, rot_blender_euler=(math.radians(90.0), 0.0, 0.0))
    add_cylinder_g(bm_gate, (0.0, 3.58, GATE_Z), 0.032, 0.004, 0.16, 4, mat_idx=8, rot_blender_euler=(0.0, 0.0, math.radians(45.0)))

    # Riveted Lockbox + 18-Link Hanging Iron Chain + Brass Padlock
    add_box_g(bm_gate, (0.0, 1.22, GATE_Z), (0.28, 0.24, 0.068), mat_idx=8)
    for rx_r in (-0.11, +0.11):
        for ry_r in (1.13, 1.31):
            for sz_r in (-1, 1):
                add_cylinder_g(
                    bm_gate,
                    (rx_r, ry_r, GATE_Z + sz_r * 0.040),
                    0.011,
                    0.008,
                    0.016,
                    6,
                    mat_idx=8,
                    rot_blender_euler=(math.radians(90.0), 0.0, 0.0),
                )
    add_box_g(bm_gate, (0.075, 1.22, GATE_Z - 0.042), (0.032, 0.072, 0.014), mat_idx=9)
    add_box_g(bm_gate, (0.0, 1.17, GATE_Z - 0.048), (0.14, 0.034, 0.022), mat_idx=8)

    # 18-Link Hanging Iron Chain draped in catenary across meeting stiles
    n_links = 18
    for li in range(n_links):
        t = li / (n_links - 1)
        cx_l = -0.155 + 0.310 * t
        sag = 4.0 * t * (1.0 - t)
        cy_l = 1.24 - 0.26 * sag
        cz_l = GATE_Z - 0.052 - 0.028 * sag
        slope_ang = math.atan2(-0.26 * (4.0 - 8.0 * t), 0.310)
        twist = math.radians(90.0) if (li % 2 == 1) else 0.0
        add_chain_link_g(
            bm_gate,
            (cx_l, cy_l, cz_l),
            length_a=0.036,
            width_b=0.022,
            wire_r=0.0055,
            rot_blender_euler=(twist, -slope_ang, 0.0),
            mat_idx=8,
        )

    # Heavy Brass Padlock
    pad_y = 1.025
    pad_z = GATE_Z - 0.088
    add_box_g(bm_gate, (0.0, pad_y, pad_z), (0.072, 0.084, 0.034), mat_idx=9)
    add_box_g(bm_gate, (0.0, pad_y + 0.044, pad_z), (0.060, 0.014, 0.030), mat_idx=9)
    add_box_g(bm_gate, (0.0, pad_y - 0.005, pad_z - 0.020), (0.018, 0.034, 0.010), mat_idx=8)
    add_scroll_arc_xy(bm_gate, pad_z, 0.0, pad_y + 0.068, 0.024, 0.011, 0.011, 0.0, 180.0, 5, mat_idx=8)
    add_box_g(bm_gate, (-0.024, pad_y + 0.056, pad_z), (0.011, 0.026, 0.011), mat_idx=8)
    add_box_g(bm_gate, (+0.024, pad_y + 0.056, pad_z), (0.011, 0.026, 0.011), mat_idx=8)

    obj_gate = finalize_mesh_obj("Baokan_GatePiersAndIron", bm_gate, all_mats, uv_scale=1.0)

    # =========================================================================
    # 4. OVERHANGING CROSS-ALLEY ARCADE SOFFIT & UPPER SHUTTERED FACADE
    #    - 8 stepped stone corbels (Y = +3.90..+4.46m)
    #    - 4 heavy timber joists + 7 purlins
    #    - 18 recessed plaster coffers (3 x 6 grid)
    #    - Upper shuttered facade (Y = 4.46..14.0m)
    #    - Half-round galvanized rain gutter + hopper head + Ø100mm downspout + 6 clamps
    # =========================================================================
    bm_arcade = bmesh.new()

    # 8 STEPPED STONE CORBELS (4 front + 4 inner alley)
    corbel_tiers = [
        (3.98, 0.16, 0.24, 0.34),
        (4.15, 0.18, 0.38, 0.38),
        (4.35, 0.22, 0.54, 0.42),
    ]
    for cx_c in (-5.40, -1.76, +1.76, +5.40):
        for y_c, h_c, d_c, w_c in corbel_tiers:
            add_box_g(bm_arcade, (cx_c, y_c, 1.56 - 0.5 * d_c), (w_c, h_c, d_c), mat_idx=0)
    for side in (-1, 1):
        for cz_c in (3.40, 5.25):
            for y_c, h_c, d_c, w_c in corbel_tiers:
                add_box_g(bm_arcade, (side * (2.56 - 0.5 * d_c), y_c, cz_c), (d_c, h_c, w_c), mat_idx=0)

    # 4 HEAVY TIMBER JOISTS + 7 PURLINS
    joist_zs = (1.55, 3.40, 5.25, 7.10)
    for jz in joist_zs:
        add_box_g(bm_arcade, (0.0, 4.32, jz), (5.40, 0.28, 0.24), mat_idx=10)

    purlin_xs = (-2.10, -1.40, -0.70, 0.00, +0.70, +1.40, +2.10)
    for px_p in purlin_xs:
        add_box_g(bm_arcade, (px_p, 4.42, 4.325), (0.14, 0.16, 6.15), mat_idx=11)

    # 18 RECESSED PLASTER COFFERS (3 x 6 grid)
    add_box_g(bm_arcade, (0.0, 4.61, 4.325), (5.40, 0.10, 6.15), mat_idx=10)
    for bi in range(3):
        cz0, cz1 = joist_zs[bi], joist_zs[bi + 1]
        cz_m = 0.5 * (cz0 + cz1)
        bay_z = (cz1 - cz0) - 0.30
        for bj in range(6):
            cx0, cx1 = purlin_xs[bj], purlin_xs[bj + 1]
            cx_m = 0.5 * (cx0 + cx1)
            bay_x = (cx1 - cx0) - 0.20
            # Stepped timber coffer trim collar + recessed ivory plaster panel
            add_box_g(bm_arcade, (cx_m, 4.515, cz_m), (bay_x, 0.050, bay_z), mat_idx=10)
            add_box_g(bm_arcade, (cx_m, 4.502, cz_m), (bay_x - 0.12, 0.032, bay_z - 0.14), mat_idx=12)

    # UPPER SHUTTERED FACADE (Y = +4.46 .. +14.00m)
    FACADE_Z = 1.150
    add_box_g(bm_arcade, (0.0, 4.62, 1.32), (16.0, 0.32, 0.42), mat_idx=10)
    add_box_g(bm_arcade, (0.0, 6.615, 4.475), (15.52, 3.67, 6.65), mat_idx=12)
    for px_t in (-7.85, -4.60, -2.30, 0.00, +2.30, +4.60, +7.85):
        add_box_g(bm_arcade, (px_t, 6.615, FACADE_Z - 0.03), (0.22, 3.67, 0.10), mat_idx=10)
    add_box_g(bm_arcade, (0.0, 5.42, FACADE_Z - 0.047), (16.0, 0.14, 0.10), mat_idx=10)
    add_box_g(bm_arcade, (0.0, 7.82, FACADE_Z - 0.047), (16.0, 0.16, 0.10), mat_idx=10)

    win_xs = (-6.20, -3.45, 0.00, +3.45, +6.20)
    for wi, wx in enumerate(win_xs):
        add_shuttered_window_bay(
            bm_arcade,
            cx=wx,
            cy=6.62,
            face_z=FACADE_Z,
            width=1.18,
            height=1.78,
            is_lit=(wi in (1, 2)),
            mat_timber=10,
            mat_teal=13,
            mat_teal_dark=14,
            mat_stone=7,
            mat_dark=22,
            mat_glow=21,
        )

    # Intermediate tiled eave canopy
    add_box_g(bm_arcade, (0.0, 8.46, FACADE_Z - 0.18), (16.0, 0.16, 0.56), mat_idx=10)
    add_box_g(bm_arcade, (0.0, 8.64, FACADE_Z - 0.26), (16.0, 0.10, 0.72), mat_idx=15, rot_blender_euler=(-0.26, 0.0, 0.0))
    for rx_e in range(-5, 6):
        add_box_g(bm_arcade, (rx_e * 1.45, 8.36, FACADE_Z - 0.24), (0.09, 0.10, 0.44), mat_idx=11)

    # Story 3 Tatsuno red-brick & white stone bands
    add_box_g(bm_arcade, (0.0, 10.75, 4.475), (15.52, 4.00, 6.65), mat_idx=6)
    for by_s in (9.15, 10.70, 12.35):
        add_box_g(bm_arcade, (0.0, by_s, FACADE_Z - 0.025), (16.0, 0.22, 0.09), mat_idx=7)
    for px_t in (-4.60, -2.30, 2.30, 4.60):
        add_tie_rod_washer(bm_arcade, px_t, 9.15, FACADE_Z - 0.075, mat_iron=8)
    for wi, wx in enumerate(win_xs):
        add_shuttered_window_bay(
            bm_arcade,
            cx=wx,
            cy=10.70,
            face_z=FACADE_Z,
            width=1.06,
            height=1.60,
            is_lit=(wi == 3),
            mat_timber=10,
            mat_teal=13,
            mat_teal_dark=14,
            mat_stone=7,
            mat_dark=22,
            mat_glow=21,
        )

    # Rear Story 2 aged Shikkui plaster + Story 3 Tatsuno red-brick enclosure (Z = 7.82 .. 13.68m, zero coplanar overlap!)
    # Story 2 plaster rear & flank continuation (Y = 4.08 .. 8.45m)
    add_box_g(bm_arcade, (0.0, 6.265, 12.75), (15.52, 4.37, 1.86), mat_idx=12)
    for side in (-1, 1):
        add_box_g(bm_arcade, (side * 5.38, 6.265, 9.81), (4.76, 4.37, 3.98), mat_idx=12)
        # Side & rear timber pilasters + horizontal timber fascia on Story 2 flanks
        for pz_s in (2.60, 5.40, 8.20, 11.00, 13.55):
            add_box_g(bm_arcade, (side * 7.82, 6.45, pz_s), (0.14, 3.90, 0.22), mat_idx=10)
        add_box_g(bm_arcade, (side * 7.832, 5.42, 7.45), (0.14, 0.14, 12.40), mat_idx=10)
        add_box_g(bm_arcade, (side * 7.832, 7.82, 7.45), (0.14, 0.16, 12.40), mat_idx=10)
        # Side intermediate slate-tile eave overhang + cedar rafter tails (Y = 8.46..8.66m)
        add_box_g(bm_arcade, (side * 7.86, 8.46, 7.45), (0.28, 0.16, 12.70), mat_idx=10)
        add_box_g(bm_arcade, (side * 7.90, 8.62, 7.45), (0.20, 0.10, 12.80), mat_idx=15)
    # Rear timber pilasters & intermediate slate eave at Z = 13.68..13.94m
    for px_r in (-6.40, -3.20, 0.00, +3.20, +6.40):
        add_box_g(bm_arcade, (px_r, 6.45, 13.72), (0.22, 3.90, 0.14), mat_idx=10)
    add_box_g(bm_arcade, (0.0, 8.46, 13.78), (15.84, 0.16, 0.36), mat_idx=10)
    add_box_g(bm_arcade, (0.0, 8.62, 13.80), (15.92, 0.10, 0.30), mat_idx=15, rot_blender_euler=(0.24, 0.0, 0.0))

    # Story 3 Tatsuno red-brick rear & flank continuation (Y = 8.75 .. 12.68m) + wraparound cream stone bands
    add_box_g(bm_arcade, (0.0, 10.715, 12.75), (15.52, 3.93, 1.86), mat_idx=6)
    for side in (-1, 1):
        add_box_g(bm_arcade, (side * 5.38, 10.715, 9.81), (4.76, 3.93, 3.98), mat_idx=6)
        for by_s in (9.15, 10.70, 12.35):
            add_box_g(bm_arcade, (side * 7.84, by_s, 7.45), (0.14, 0.22, 12.50), mat_idx=7)
    for by_s in (9.15, 10.70, 12.35):
        add_box_g(bm_arcade, (0.0, by_s, 13.72), (15.72, 0.22, 0.14), mat_idx=7)

    # Full-depth pitched double-slope Chongqing slate-tile roof (Z = 1.00 .. 13.96m, Y = 12.68 .. 13.98m)
    # Perimeter dark cedar timber eave fascia + rafter tails on front, sides, and rear
    add_box_g(bm_arcade, (0.0, 12.76, FACADE_Z - 0.16), (15.96, 0.20, 0.56), mat_idx=10)
    add_box_g(bm_arcade, (0.0, 12.76, 13.76), (15.96, 0.20, 0.44), mat_idx=10)
    for side in (-1, 1):
        add_box_g(bm_arcade, (side * 7.82, 12.76, 7.48), (0.36, 0.20, 12.90), mat_idx=10)
        for rz_s in range(6):
            add_box_g(bm_arcade, (side * 7.88, 12.64, 2.20 + rz_s * 2.10), (0.24, 0.10, 0.10), mat_idx=11)
    # Front (-Z) and rear (+Z) pitched slate-tile roof slopes meeting at central ridge Z = 7.48m, Y = 13.86m
    add_box_g(bm_arcade, (0.0, 13.30, 4.25), (15.96, 0.18, 6.72), mat_idx=15, rot_blender_euler=(-0.155, 0.0, 0.0))
    add_box_g(bm_arcade, (0.0, 13.30, 10.65), (15.96, 0.18, 6.56), mat_idx=15, rot_blender_euler=(+0.155, 0.0, 0.0))
    # Gable pediment infill slabs tucked strictly under the pitched roof (zero poke-through!)
    for side in (-1, 1):
        add_box_g(bm_arcade, (side * 7.56, 12.84, 7.48), (0.40, 0.34, 8.40), mat_idx=12)
        add_box_g(bm_arcade, (side * 7.56, 13.14, 7.48), (0.40, 0.34, 5.00), mat_idx=12)
        add_box_g(bm_arcade, (side * 7.56, 13.44, 7.48), (0.38, 0.30, 2.00), mat_idx=12)
    # Carved stone/tile roof ridge cap beam along Z = 7.48m (top strictly Y = 13.98m <= 14.0m)
    add_box_g(bm_arcade, (0.0, 13.86, 7.48), (15.98, 0.24, 0.46), mat_idx=15)
    add_box_g(bm_arcade, (0.0, 13.95, 7.48), (15.98, 0.06, 0.22), mat_idx=7)

    # HALF-ROUND GALVANIZED RAIN GUTTER + HOPPER HEAD + Ø100mm DOWNSPOUT + 6 CLAMPS
    GUTTER_Y = 4.50
    GUTTER_Z = 0.96
    gutter_r = 0.072
    for gi in range(5):
        a0 = math.radians(-180.0 + gi * 36.0)
        a1 = math.radians(-180.0 + (gi + 1) * 36.0)
        am = 0.5 * (a0 + a1)
        gy_s = GUTTER_Y + gutter_r * math.sin(am)
        gz_s = GUTTER_Z + gutter_r * math.cos(am)
        seg_w = 2.0 * gutter_r * math.sin(math.radians(18.0)) * 1.12
        add_box_g(bm_arcade, (0.0, gy_s + 0.003 * (gi % 2), gz_s), (15.60, 0.012, seg_w), mat_idx=16, rot_blender_euler=(-am + math.radians(90.0), 0.0, 0.0))
    for sx in (-7.80, +7.80):
        add_cylinder_g(bm_arcade, (sx, GUTTER_Y - 0.02, GUTTER_Z), 0.074, 0.074, 0.016, 8, mat_idx=16, rot_blender_euler=(0.0, math.radians(90.0), 0.0))
    for hi in range(10):
        hx = -7.00 + hi * 1.55
        add_box_g(bm_arcade, (hx, GUTTER_Y - 0.06, GUTTER_Z + 0.08), (0.024, 0.022, 0.24), mat_idx=8)

    # Rainwater Hopper Head + Ø100mm Downspout + 6 Pipe Clamps
    PIPE_X = 2.24
    add_cylinder_g(bm_arcade, (PIPE_X, 4.32, 1.00), 0.085, 0.165, 0.26, 4, mat_idx=16, rot_blender_euler=(0.0, 0.0, math.radians(45.0)))
    add_box_g(bm_arcade, (PIPE_X, 4.45, 1.00), (0.26, 0.032, 0.26), mat_idx=8)
    add_segment_g(bm_arcade, (PIPE_X, 4.19, 1.00), (PIPE_X, 3.88, 1.24), radius=0.050, segments=8, mat_idx=8)
    add_segment_g(bm_arcade, (PIPE_X, 3.88, 1.24), (PIPE_X, 0.24, 0.96), radius=0.050, segments=8, mat_idx=8)
    add_segment_g(bm_arcade, (PIPE_X, 0.24, 0.96), (PIPE_X - 0.10, 0.14, 0.88), radius=0.052, segments=8, mat_idx=8)
    for ci_p in range(6):
        t_p = (ci_p + 0.5) / 6.0
        py_c = 0.24 + t_p * (3.88 - 0.24)
        pz_c = 0.96 + t_p * (1.24 - 0.96)
        add_cylinder_g(bm_arcade, (PIPE_X, py_c, pz_c), 0.062, 0.062, 0.036, 8, mat_idx=8)
        add_box_g(bm_arcade, (PIPE_X, py_c, pz_c + 0.055), (0.16, 0.032, 0.045), mat_idx=8)

    obj_arcade = finalize_mesh_obj("Baokan_ArcadeSoffitFacade", bm_arcade, all_mats, uv_scale=0.5)

    # =========================================================================
    # 5. PERIOD MICRO-DETAILS
    #    - Blue-and-white enamel street plaque
    #    - 3 white porcelain telegraph insulators on wall iron bracket + catenary wires
    #    - Wrought-iron hexagonal wall lantern (#FFDA93 emissive)
    # =========================================================================
    bm_micro = bmesh.new()

    # 5A. Blue-and-White Enamel Street Plaque
    px_s, py_s, pz_s = -PIER_X, 2.38, GATE_Z - 0.268
    pw, ph = 0.44, 0.24
    add_box_g(bm_micro, (px_s, py_s, pz_s - 0.006), (pw + 0.024, ph + 0.024, 0.012), mat_idx=8)
    add_box_g(bm_micro, (px_s, py_s, pz_s - 0.018), (pw, ph, 0.012), mat_idx=17)
    bw_e = 0.014
    ix_e, iy_e = pw - 0.040, ph - 0.040
    add_box_g(bm_micro, (px_s, py_s + 0.5 * iy_e, pz_s - 0.030), (ix_e + bw_e, bw_e, 0.012), mat_idx=18)
    add_box_g(bm_micro, (px_s, py_s - 0.5 * iy_e, pz_s - 0.030), (ix_e + bw_e, bw_e, 0.012), mat_idx=18)
    add_box_g(bm_micro, (px_s - 0.5 * ix_e, py_s, pz_s - 0.030), (bw_e, iy_e + bw_e, 0.012), mat_idx=18)
    add_box_g(bm_micro, (px_s + 0.5 * ix_e, py_s, pz_s - 0.030), (bw_e, iy_e + bw_e, 0.012), mat_idx=18)
    for gx_off in (-0.12, -0.04, +0.04, +0.12):
        add_box_g(bm_micro, (px_s + gx_off, py_s + 0.024, pz_s - 0.030), (0.046, 0.072, 0.012), mat_idx=18)
    add_box_g(bm_micro, (px_s, py_s - 0.048, pz_s - 0.030), (0.24, 0.015, 0.012), mat_idx=18)
    for sx_r in (-1, 1):
        for sy_r in (-1, 1):
            add_cylinder_g(
                bm_micro,
                (px_s + sx_r * (0.5 * pw - 0.028), py_s + sy_r * (0.5 * ph - 0.028), pz_s - 0.040),
                0.010,
                0.007,
                0.014,
                6,
                mat_idx=9,
                rot_blender_euler=(math.radians(90.0), 0.0, 0.0),
            )

    # 5B. 3 White Porcelain Telegraph Insulators on Wall Iron Bracket + Catenary Wires
    BRK_Y = 4.08
    BRK_Z = 1.04
    add_box_g(bm_micro, (3.00, BRK_Y, BRK_Z + 0.16), (0.14, 0.34, 0.024), mat_idx=8)
    add_box_g(bm_micro, (3.00, BRK_Y, BRK_Z + 0.02), (0.72, 0.036, 0.036), mat_idx=8)
    add_segment_g(bm_micro, (3.00, BRK_Y - 0.14, BRK_Z + 0.16), (3.00, BRK_Y, BRK_Z + 0.02), radius=0.012, segments=6, mat_idx=8)
    add_box_g(bm_micro, (-3.00, BRK_Y + 0.14, BRK_Z + 0.16), (0.14, 0.30, 0.024), mat_idx=8)
    add_box_g(bm_micro, (-3.00, BRK_Y + 0.14, BRK_Z + 0.02), (0.72, 0.032, 0.032), mat_idx=8)

    insulator_offsets = (-0.24, 0.00, +0.24)
    for idx_i, dx_i in enumerate(insulator_offsets):
        ix_r = 3.00 + dx_i
        add_cylinder_g(bm_micro, (ix_r, BRK_Y + 0.06, BRK_Z + 0.02), 0.010, 0.009, 0.12, 6, mat_idx=8)
        add_cylinder_g(bm_micro, (ix_r, BRK_Y + 0.095, BRK_Z + 0.02), 0.042, 0.030, 0.042, 8, mat_idx=19)
        add_cylinder_g(bm_micro, (ix_r, BRK_Y + 0.132, BRK_Z + 0.02), 0.034, 0.020, 0.036, 8, mat_idx=19)
        add_cylinder_g(bm_micro, (ix_r, BRK_Y + 0.156, BRK_Z + 0.02), 0.020, 0.008, 0.014, 6, mat_idx=19)

        p_start = (ix_r, BRK_Y + 0.132, BRK_Z + 0.02)
        p_end = (-3.00 + dx_i, BRK_Y + 0.16, BRK_Z + 0.02)
        sag_amt = 0.28 + 0.04 * idx_i
        wire_segs = 8
        prev_p = p_start
        for ws in range(1, wire_segs + 1):
            t = ws / wire_segs
            wx_p = p_start[0] + (p_end[0] - p_start[0]) * t
            wy_p = p_start[1] + (p_end[1] - p_start[1]) * t - sag_amt * 4.0 * t * (1.0 - t)
            wz_p = p_start[2] + (p_end[2] - p_start[2]) * t - 0.06 * 4.0 * t * (1.0 - t)
            curr_p = (wx_p, wy_p, wz_p)
            add_segment_g(bm_micro, prev_p, curr_p, radius=0.0055, segments=5, mat_idx=8)
            prev_p = curr_p

    # 5C. Wrought-Iron Hexagonal Wall Lantern (#FFDA93 Emissive)
    LX = PIER_X
    LY = 2.66
    LZ_WALL = GATE_Z - 0.268
    LZ_CORE = LZ_WALL - 0.34
    add_box_g(bm_micro, (LX, LY + 0.04, LZ_WALL - 0.012), (0.11, 0.38, 0.024), mat_idx=8)
    add_box_g(bm_micro, (LX, LY + 0.16, 0.5 * (LZ_WALL + LZ_CORE)), (0.028, 0.028, 0.36), mat_idx=8)
    add_segment_g(bm_micro, (LX, LY - 0.10, LZ_WALL - 0.02), (LX, LY + 0.16, LZ_CORE + 0.06), radius=0.011, segments=6, mat_idx=8)
    add_cylinder_g(bm_micro, (LX, LY + 0.11, LZ_CORE), 0.016, 0.016, 0.06, 6, mat_idx=8)
    add_cylinder_g(bm_micro, (LX, LY + 0.06, LZ_CORE), 0.115, 0.022, 0.085, 6, mat_idx=8)
    add_cylinder_g(bm_micro, (LX, LY + 0.015, LZ_CORE), 0.145, 0.112, 0.022, 6, mat_idx=9)
    add_cylinder_g(bm_micro, (LX, LY - 0.085, LZ_CORE), 0.088, 0.112, 0.175, 6, mat_idx=20)
    for k in range(6):
        ang = k * (math.pi / 3.0)
        rx_l = LX + math.cos(ang) * 0.106
        rz_l = LZ_CORE + math.sin(ang) * 0.106
        add_box_g(bm_micro, (rx_l, LY - 0.085, rz_l), (0.018, 0.195, 0.018), mat_idx=8, rot_blender_euler=(0.0, 0.0, ang))
    add_cylinder_g(bm_micro, (LX, LY - 0.185, LZ_CORE), 0.048, 0.092, 0.036, 6, mat_idx=9)
    add_cylinder_g(bm_micro, (LX, LY - 0.225, LZ_CORE), 0.008, 0.032, 0.048, 6, mat_idx=8)

    obj_micro = finalize_mesh_obj("Baokan_MicroDetails", bm_micro, all_mats, uv_scale=2.0)

    # =========================================================================
    # 6. COLLISION-ONLY BLOCKING HULL FOR LOCKED GATE (GateBlockingHull-colonly)
    # =========================================================================
    bm_col = bmesh.new()
    add_box_g(bm_col, (0.0, 1.80, GATE_Z), (3.20, 3.60, 0.30), mat_idx=8)
    obj_col = finalize_mesh_obj("GateBlockingHull-colonly", bm_col, all_mats, uv_scale=1.0)

    # =========================================================================
    # EXPORT GLB & MANDATORY VERIFICATION AUDIT
    # =========================================================================
    # Batch all static visual meshes into one unified BackAlleyBaokan_Visual object (<= 12 draw calls)
    visual_objs = [obj_wall, obj_ground, obj_gate, obj_arcade, obj_micro]
    bpy.ops.object.select_all(action="DESELECT")
    for vo in visual_objs:
        vo.select_set(True)
    bpy.context.view_layer.objects.active = visual_objs[0]
    bpy.ops.object.join()
    obj_visual = bpy.context.view_layer.objects.active
    obj_visual.name = "BackAlleyBaokan_Visual"
    obj_visual.data.name = "BackAlleyBaokan_Visual_Mesh"
    obj_visual.location = (0.0, 0.0, 0.0)
    obj_visual.rotation_euler = (0.0, 0.0, 0.0)
    obj_visual.scale = (1.0, 1.0, 1.0)
    used_vis_slots = {p.material_index for p in obj_visual.data.polygons}
    for slot_idx in reversed(range(len(obj_visual.data.materials))):
        if slot_idx not in used_vis_slots:
            obj_visual.data.materials.pop(index=slot_idx)

    all_objs = [obj_visual, obj_col]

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
    degen_faces = 0
    empty_slots = 0
    uv_ok = True
    xform_ok = True
    pbr_ok = True
    neg_vol_meshes = 0
    min_g = Vector((1e9, 1e9, 1e9))
    max_g = Vector((-1e9, -1e9, -1e9))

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
            elif m.node_tree is None or m.node_tree.nodes.get("Principled BSDF") is None:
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

    print("=== BACK_ALLEY_BAOKAN_REPORT ===")
    print(f"OUTPUT: {OUTPUT_GLB}")
    print(f"MESH_COUNT: {len(all_objs)}")
    print(f"VERTS/FACES/TRIS: {total_verts} / {total_faces} / {total_tris}")
    print(f"SIZE_BYTES: {size_bytes} ({size_bytes / 1024.0:.2f} KB / {size_bytes / (1024.0 * 1024.0):.4f} MB)")
    print(f"SIZE_UNDER_1_2MB: {'PASS' if size_bytes < int(1.2 * 1024 * 1024) else 'FAIL'}")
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
    print("================================")


if __name__ == "__main__":
    build_back_alley_baokan()
