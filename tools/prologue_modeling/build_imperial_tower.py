"""
Blender 5.3.0 Procedural Modeling Script — Round 2 / Worker 7 (R2-9)
Asset: S10 100m Monumental Imperial Tower (ImperialTower.glb)
Repo:  /home/spark/dual_ontology_world_reconstruct_2
Spec:  SCENE_SPEC_CHONGQING_HISTORICAL.md (1900s East Asian Treaty-Port Brick Clock Tower
       x Neoclassical Patinated Copper Dome Astronomical Wireless Lighthouse, 100m height)

Coordinate Contract (Local Origin (0,0,0) at Forecourt Deck Level, export_yup=True):
  - Placed in Godot at world (+232.0, 21.2, -36.0) -> Spire apex at Y_world = +121.2m.
  - Local Y = -14.0m .. 0.0m  : Monumental stepped rusticated granite abyss podium skirt.
  - Local Y =   0.0m .. 16.0m : Tier 1 — Base Podium & Grand Arched Portico (facing -X).
  - Local Y =  16.0m .. 46.0m : Tier 2 — Tatsuno Crimson Brick & Sandstone Banded Shaft.
  - Local Y =  46.0m .. 66.0m : Tier 3 — Belfry, 4x Ø6.2m Clock Stage (16:30) & Corner Turrets.
  - Local Y =  66.0m .. 84.0m : Tier 4 — Colonnaded Observation Lantern & Patinated Copper Dome.
  - Local Y =  84.0m ..100.0m : Tier 5 — Riveted Steel-Lattice Wireless Spire, Y=92m Mooring Ring
                                & 100.0m Apex Amber Beacon (#FFDA93).
  - Smooth -colonly colliders: TowerPodium-colonly + TowerShaft-colonly.
  - Budget: < 1.9 MB GLB, <= 12 PBR materials, zero inverted normals.
"""

import json
import math
import os
import struct
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_GLB = os.path.join(REPO_ROOT, "assets", "architecture", "prologue", "ImperialTower.glb")

MAX_GLB_BYTES = int(1.9 * 1024 * 1024)  # Strictly < 1.9 MB
MAX_MATERIALS = 12


# ---------------------------------------------------------------------------
# Coordinate & Material Helpers
# ---------------------------------------------------------------------------

def to_bl(gx: float, gy: float, gz: float) -> Vector:
    """Convert Godot local (X, Y, Z) to Blender (X, -Z, Y) for export_yup=True."""
    return Vector((gx, -gz, gy))


def srgb_to_linear(hex_str: str):
    h = hex_str.lstrip("#")
    r = int(h[0:2], 16) / 255.0
    g = int(h[2:4], 16) / 255.0
    b = int(h[4:6], 16) / 255.0
    def conv(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (conv(r), conv(g), conv(b), 1.0)


def make_material(
    name: str,
    hex_color: str,
    roughness: float = 0.82,
    metallic: float = 0.0,
    emission_hex: str = None,
    emission_strength: float = 0.0,
):
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = srgb_to_linear(hex_color)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = srgb_to_linear(emission_hex)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def create_palette():
    pal = {
        "granite":     make_material("Mat_GranitePlinth", "#857E74", roughness=0.88),
        "ashlar":      make_material("Mat_AshlarStone", "#B8AFA2", roughness=0.84),
        "sandstone":   make_material("Mat_SandstoneBand", "#DDD5C7", roughness=0.78),
        # consolidated 36-tri CrimsonBrick -> ashlar (-1 DC)
        "copper":      make_material("Mat_VerdigrisCopper", "#2E6E65", roughness=0.40, metallic=0.42),
        "brass":       make_material("Mat_ImperialBrass", "#CBA45C", roughness=0.24, metallic=0.90),
        "iron":        make_material("Mat_WroughtIron", "#2B2E33", roughness=0.42, metallic=0.78),
        "bronze":      make_material("Mat_DarkBronze", "#4A3525", roughness=0.34, metallic=0.82),
        "window_glow": make_material(
            "Mat_WarmWindowGlow", "#FFDA93", roughness=0.26, metallic=0.0,
            emission_hex="#FFDA93", emission_strength=2.4,
        ),
        "clock_glow":  make_material(
            "Mat_ClockDialGlow", "#FFDA93", roughness=0.24, metallic=0.0,
            emission_hex="#FFDA93", emission_strength=1.8,
        ),
        "beacon_glow": make_material(
            "Mat_BeaconAmberGlow", "#FFDA93", roughness=0.18, metallic=0.0,
            emission_hex="#FFDA93", emission_strength=4.2,
        ),
    }
    pal["brick"] = pal["ashlar"]
    assert len(pal) <= MAX_MATERIALS
    return pal


# ---------------------------------------------------------------------------
# BMesh Primitives (All take Godot Local Coords: +X Right, +Y Up, -Z Fwd)
# ---------------------------------------------------------------------------

def apply_box_uvs(bm: bmesh.types.BMesh, scale: float = 0.25):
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


def build_mesh_data(name: str, bm: bmesh.types.BMesh, materials: list, uv_scale: float = 0.25, smooth: bool = False):
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    degen = [f for f in bm.faces if f.calc_area() < 1e-8]
    if degen:
        bmesh.ops.delete(bm, geom=degen, context="FACES")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    apply_box_uvs(bm, scale=uv_scale)
    if smooth:
        for f in bm.faces:
            f.smooth = True
    unique_mats = []
    remap = {}
    for idx, mat in enumerate(materials):
        if mat not in unique_mats:
            unique_mats.append(mat)
        remap[idx] = unique_mats.index(mat)
    for f in bm.faces:
        f.material_index = remap.get(f.material_index, 0)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for mat in unique_mats:
        mesh.materials.append(mat)
    return mesh


def finalize_mesh(name: str, bm: bmesh.types.BMesh, materials: list, uv_scale: float = 0.25, smooth: bool = False):
    mesh = build_mesh_data(name, bm, materials, uv_scale=uv_scale, smooth=smooth)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = (0.0, 0.0, 0.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    return obj


def add_box_g(bm: bmesh.types.BMesh, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat_idx: int = 0):
    xa, xb = min(x0, x1), max(x0, x1)
    ya, yb = min(y0, y1), max(y0, y1)
    za, zb = min(z0, z1), max(z0, z1)
    sx, sy, sz = xb - xa, zb - za, yb - ya
    if sx <= 1e-5 or sy <= 1e-5 or sz <= 1e-5:
        return
    center_bl = to_bl(0.5 * (xa + xb), 0.5 * (ya + yb), 0.5 * (za + zb))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(center_bl) @ Matrix.Diagonal((sx, sy, sz, 1.0)))
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx


def add_beam_between_g(bm: bmesh.types.BMesh, p0_g: tuple, p1_g: tuple, w: float, h: float, mat_idx: int = 0):
    a = to_bl(*p0_g)
    b = to_bl(*p1_g)
    vec = b - a
    length = vec.length
    if length <= 1e-5:
        return
    z_axis = vec.normalized()
    up_ref = Vector((0.0, 0.0, 1.0)) if abs(z_axis.z) < 0.95 else Vector((1.0, 0.0, 0.0))
    x_axis = up_ref.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()
    rot = Matrix((
        (x_axis.x, y_axis.x, z_axis.x, 0.0),
        (x_axis.y, y_axis.y, z_axis.y, 0.0),
        (x_axis.z, y_axis.z, z_axis.z, 0.0),
        (0.0,      0.0,      0.0,      1.0),
    ))
    mid = 0.5 * (a + b)
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(mid) @ rot @ Matrix.Diagonal((w, h, length, 1.0)))
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx


def add_cylinder_y(
    bm: bmesh.types.BMesh,
    gx: float, gz: float,
    y0: float, y1: float,
    r0: float, r1: float = None,
    segments: int = 12,
    mat_idx: int = 0,
    smooth: bool = True,
):
    if r1 is None:
        r1 = r0
    h = abs(y1 - y0)
    if h <= 1e-5:
        return
    ymid = 0.5 * (y0 + y1)
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=r0,
        radius2=r1,
        depth=h,
        matrix=Matrix.Translation(to_bl(gx, ymid, gz)),
    )
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx
            if smooth:
                f.smooth = True


def add_cylinder_between_g(
    bm: bmesh.types.BMesh,
    p0_g: tuple, p1_g: tuple,
    r0: float, r1: float = None,
    segments: int = 12,
    mat_idx: int = 0,
    smooth: bool = True,
):
    if r1 is None:
        r1 = r0
    a = to_bl(*p0_g)
    b = to_bl(*p1_g)
    vec = b - a
    length = vec.length
    if length <= 1e-5:
        return
    z_axis = vec.normalized()
    up_ref = Vector((0.0, 0.0, 1.0)) if abs(z_axis.z) < 0.95 else Vector((1.0, 0.0, 0.0))
    x_axis = up_ref.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()
    rot = Matrix((
        (x_axis.x, y_axis.x, z_axis.x, 0.0),
        (x_axis.y, y_axis.y, z_axis.y, 0.0),
        (x_axis.z, y_axis.z, z_axis.z, 0.0),
        (0.0,      0.0,      0.0,      1.0),
    ))
    mid = 0.5 * (a + b)
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=r0,
        radius2=r1,
        depth=length,
        matrix=Matrix.Translation(mid) @ rot,
    )
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx
            if smooth:
                f.smooth = True


def add_ring_y(bm: bmesh.types.BMesh, y: float, r_in: float, r_out: float, h: float, segments: int = 24, mat_idx: int = 0):
    """Add a horizontal annular ring centered at (0, y, 0)."""
    for k in range(segments):
        a0 = k * (math.tau / segments)
        a1 = (k + 1) * (math.tau / segments)
        amid = 0.5 * (a0 + a1)
        rmid = 0.5 * (r_in + r_out)
        seg_len = 2.0 * rmid * math.sin(math.pi / segments) + 0.02
        p0 = (math.cos(a0) * rmid, y, math.sin(a0) * rmid)
        p1 = (math.cos(a1) * rmid, y, math.sin(a1) * rmid)
        h_seg = h - (0.008 if k % 2 == 1 else 0.0)
        add_beam_between_g(bm, p0, p1, r_out - r_in, h_seg, mat_idx=mat_idx)


def add_arch_voussoirs_x(
    bm: bmesh.types.BMesh,
    x_front: float, depth: float,
    y_spring: float, z_center: float,
    radius: float,
    n_stones: int = 9,
    mat_idx: int = 1,
    keystone_idx: int = 2,
):
    """Build semicircular radial stone voussoir arch facing -X (depth extends into +X)."""
    for k in range(n_stones):
        a0 = math.pi * (k / float(n_stones))
        a1 = math.pi * ((k + 1) / float(n_stones))
        amid = 0.5 * (a0 + a1)
        is_key = (k == n_stones // 2)
        thick = 0.72 if is_key else 0.52
        ext = 0.16 if is_key else 0.0
        r_mid = radius + thick * 0.5
        p0 = (x_front - ext, y_spring + math.sin(a0) * r_mid, z_center + math.cos(a0) * r_mid)
        p1 = (x_front - ext, y_spring + math.sin(a1) * r_mid, z_center + math.cos(a1) * r_mid)
        # Shift center slightly inward into wall by depth/2
        c0 = (p0[0] + depth * 0.5, p0[1], p0[2])
        c1 = (p1[0] + depth * 0.5, p1[1], p1[2])
        add_beam_between_g(bm, c0, c1, depth + ext, thick, mat_idx=keystone_idx if is_key else mat_idx)


def add_box_rot_g(bm, center_g, size_g, rot_euler_bl=(0.0, 0.0, 0.0), mat_idx=0):
    from mathutils import Euler
    sx, sy, sz = size_g
    if sx <= 1e-5 or sy <= 1e-5 or sz <= 1e-5:
        return
    c_bl = to_bl(*center_g)
    mat_rot = Euler(rot_euler_bl, "XYZ").to_matrix().to_4x4()
    mat_scale = Matrix.Diagonal((sx, sz, sy, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(c_bl) @ mat_rot @ mat_scale)
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx


def add_ring_axis_g(bm, center_g, r_outer, r_inner, thickness, axis="X", segments=18, mat_idx=0):
    cx, cy, cz = center_g
    h = thickness * 0.5
    o0, o1, i0, i1 = [], [], [], []
    for idx in range(segments):
        ang = math.tau * idx / segments
        ca, sa = math.cos(ang), math.sin(ang)
        if axis == "X":
            p_o0, p_o1 = (cx - h, cy + r_outer * ca, cz + r_outer * sa), (cx + h, cy + r_outer * ca, cz + r_outer * sa)
            p_i0, p_i1 = (cx - h, cy + r_inner * ca, cz + r_inner * sa), (cx + h, cy + r_inner * ca, cz + r_inner * sa)
        elif axis == "Y":
            p_o0, p_o1 = (cx + r_outer * ca, cy - h, cz + r_outer * sa), (cx + r_outer * ca, cy + h, cz + r_outer * sa)
            p_i0, p_i1 = (cx + r_inner * ca, cy - h, cz + r_inner * sa), (cx + r_inner * ca, cy + h, cz + r_inner * sa)
        else:
            p_o0, p_o1 = (cx + r_outer * ca, cy + r_outer * sa, cz - h), (cx + r_outer * ca, cy + r_outer * sa, cz + h)
            p_i0, p_i1 = (cx + r_inner * ca, cy + r_inner * sa, cz - h), (cx + r_inner * ca, cy + r_inner * sa, cz + h)
        o0.append(bm.verts.new(to_bl(*p_o0)))
        o1.append(bm.verts.new(to_bl(*p_o1)))
        i0.append(bm.verts.new(to_bl(*p_i0)))
        i1.append(bm.verts.new(to_bl(*p_i1)))
    for idx in range(segments):
        j = (idx + 1) % segments
        for quad in ((o0[idx], o0[j], i0[j], i0[idx]), (i1[idx], i1[j], o1[j], o1[idx]),
                     (o0[j], o0[idx], o1[idx], o1[j]), (i0[idx], i0[j], i1[j], i1[idx])):
            f = bm.faces.new(quad)
            f.material_index = mat_idx


def add_swallowtail_banner_g(bm, x_top, y_top, z_top, width=1.52, length=5.8, notch=1.20, billow_x=0.38, thickness=0.05, mat_idx=0):
    rows, cols = 5, 2
    front_grid, back_grid = [], []
    for r in range(rows + 1):
        t = r / rows
        dx = math.sin(t * math.pi * 1.45) * billow_x * (0.25 + 0.75 * t)
        f_row, b_row = [], []
        for c in range(cols + 1):
            u = (c / cols) - 0.5
            notch_pull = (1.0 - abs(u) * 2.0) * notch * (t ** 2.2)
            gy = y_top - t * length + notch_pull
            gz = z_top + u * width
            gx = x_top + dx
            f_row.append(bm.verts.new(to_bl(gx - thickness * 0.5, gy, gz)))
            b_row.append(bm.verts.new(to_bl(gx + thickness * 0.5, gy, gz)))
        front_grid.append(f_row)
        back_grid.append(b_row)
    created = []
    for r in range(rows):
        for c in range(cols):
            created.append(bm.faces.new((front_grid[r][c], front_grid[r + 1][c], front_grid[r + 1][c + 1], front_grid[r][c + 1])))
            created.append(bm.faces.new((back_grid[r][c + 1], back_grid[r + 1][c + 1], back_grid[r + 1][c], back_grid[r][c])))
    for c in range(cols):
        created.append(bm.faces.new((front_grid[0][c], front_grid[0][c + 1], back_grid[0][c + 1], back_grid[0][c])))
        created.append(bm.faces.new((back_grid[rows][c], back_grid[rows][c + 1], front_grid[rows][c + 1], front_grid[rows][c])))
    for r in range(rows):
        created.append(bm.faces.new((back_grid[r][0], back_grid[r + 1][0], front_grid[r + 1][0], front_grid[r][0])))
        created.append(bm.faces.new((front_grid[r][cols], front_grid[r + 1][cols], back_grid[r + 1][cols], back_grid[r][cols])))
    for f in created:
        f.material_index = mat_idx


def add_flying_eave_corners_g(bm, cx, cz, y_base, half_outer, upturn, scale, mat_copper, mat_iron, mat_brass):
    y_corner = y_base + upturn
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            x0, z0 = cx + sx * (half_outer - 0.55 * scale), cz + sz * (half_outer - 0.55 * scale)
            x1, z1 = cx + sx * (half_outer + 1.25 * scale), cz + sz * (half_outer + 1.25 * scale)
            y0, y1 = y_corner - 0.28 * scale, y_corner + 0.92 * scale
            add_cylinder_between_g(bm, (x0, y0, z0), (x1, y1, z1), 0.34 * scale, 0.14 * scale, segments=4, mat_idx=mat_copper, smooth=False)
            xm, ym, zm = (x0 + x1) * 0.52, (y0 + y1) * 0.52 + 0.24 * scale, (z0 + z1) * 0.52
            ang_bl = math.atan2(-sz, sx)
            add_box_rot_g(bm, (xm, ym, zm), (0.82 * scale, 0.58 * scale, 0.36 * scale), (0.0, 0.0, ang_bl), mat_idx=mat_iron)
            add_cylinder_y(bm, x1, z1, y1 - 0.05 * scale, y1 + 1.30 * scale, 0.26 * scale, 0.04 * scale, segments=5, mat_idx=mat_brass, smooth=False)
            add_box_rot_g(bm, (x1, y1 + 0.22 * scale, z1), (0.38 * scale, 0.26 * scale, 0.38 * scale), (0.0, 0.0, math.pi * 0.25), mat_idx=mat_brass)


def add_openwork_tier_balustrade_g(bm, cx, cz, y_base, half_span, baluster_step, corner_pinnacles, mat_ashlar, mat_sandstone, mat_copper, mat_brass):
    h = 1.45
    y_top = y_base + h
    for sign in (-1.0, 1.0):
        add_box_g(bm, cx - half_span, cx + half_span, y_base, y_base + 0.32, cz + sign * half_span - 0.18, cz + sign * half_span + 0.18, mat_idx=mat_sandstone)
        add_box_g(bm, cx - half_span, cx + half_span, y_top - 0.20, y_top, cz + sign * half_span - 0.21, cz + sign * half_span + 0.21, mat_idx=mat_copper)
        add_box_g(bm, cx + sign * half_span - 0.18, cx + sign * half_span + 0.18, y_base, y_base + 0.32, cz - half_span, cz + half_span, mat_idx=mat_sandstone)
        add_box_g(bm, cx + sign * half_span - 0.21, cx + sign * half_span + 0.21, y_top - 0.20, y_top, cz - half_span, cz + half_span, mat_idx=mat_copper)
    n_posts = max(3, int((half_span * 2.0) / baluster_step))
    for i in range(1, n_posts):
        t = -half_span + (2.0 * half_span) * i / n_posts
        m_bal = mat_ashlar if (i % 2 == 0) else mat_copper
        for sign in (-1.0, 1.0):
            add_box_g(bm, cx + t - 0.11, cx + t + 0.11, y_base + 0.30, y_top - 0.18, cz + sign * half_span - 0.11, cz + sign * half_span + 0.11, mat_idx=m_bal)
            add_box_g(bm, cx + sign * half_span - 0.11, cx + sign * half_span + 0.11, y_base + 0.30, y_top - 0.18, cz + t - 0.11, cz + t + 0.11, mat_idx=m_bal)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            px, pz = cx + sx * half_span, cz + sz * half_span
            add_box_g(bm, px - 0.425, px + 0.425, y_base, y_top + 0.30, pz - 0.425, pz + 0.425, mat_idx=mat_ashlar)
            add_box_g(bm, px - 0.49, px + 0.49, y_top + 0.27, y_top + 0.45, pz - 0.49, pz + 0.49, mat_idx=mat_sandstone)


def add_openwork_circular_balustrade_y(bm, y_base, radius, height, n_balusters, mat_ashlar, mat_sandstone, mat_copper):
    add_ring_y(bm, y_base + 0.14, radius - 0.18, radius + 0.18, 0.28, segments=n_balusters, mat_idx=mat_sandstone)
    add_ring_y(bm, y_base + height - 0.08, radius - 0.20, radius + 0.20, 0.16, segments=n_balusters, mat_idx=mat_copper)
    for k in range(n_balusters):
        ang = k * (math.tau / n_balusters)
        bx, bz = math.cos(ang) * radius, math.sin(ang) * radius
        m_bal = mat_ashlar if (k % 2 == 0) else mat_copper
        add_box_g(bm, bx - 0.10, bx + 0.10, y_base + 0.26, y_base + height - 0.16, bz - 0.10, bz + 0.10, mat_idx=m_bal)


def add_stone_lion_pedestal_g(bm, cx, y_base, cz, facing_x, mat_ashlar, mat_sandstone, mat_brass):
    add_box_g(bm, cx - 1.2, cx + 1.2, y_base, y_base + 0.95, cz - 1.0, cz + 1.0, mat_idx=mat_ashlar)
    add_box_g(bm, cx - 0.95, cx + 0.95, y_base + 0.95, y_base + 1.85, cz - 0.775, cz + 0.775, mat_idx=mat_ashlar)
    add_box_g(bm, cx - 1.05, cx + 1.05, y_base + 1.80, y_base + 2.04, cz - 0.86, cz + 0.86, mat_idx=mat_sandstone)
    ly = y_base + 2.04
    add_box_g(bm, cx - 0.15 * facing_x - 0.625, cx - 0.15 * facing_x + 0.625, ly, ly + 0.84, cz - 0.41, cz + 0.41, mat_idx=mat_ashlar)
    add_box_g(bm, cx + 0.35 * facing_x - 0.34, cx + 0.35 * facing_x + 0.34, ly + 0.245, ly + 1.195, cz - 0.46, cz + 0.46, mat_idx=mat_ashlar)
    add_box_g(bm, cx + 0.52 * facing_x - 0.31, cx + 0.52 * facing_x + 0.31, ly + 1.02, ly + 1.58, cz - 0.33, cz + 0.33, mat_idx=mat_ashlar)
    add_box_g(bm, cx + 0.38 * facing_x - 0.36, cx + 0.38 * facing_x + 0.36, ly + 0.94, ly + 1.36, cz - 0.48, cz + 0.48, mat_idx=mat_ashlar)
    for sz in (-0.28, 0.28):
        add_box_g(bm, cx + 0.45 * facing_x - 0.14, cx + 0.45 * facing_x + 0.14, ly, ly + 0.70, cz + sz - 0.12, cz + sz + 0.12, mat_idx=mat_ashlar)
    add_cylinder_y(bm, cx + 0.62 * facing_x, cz, ly + 0.05, ly + 0.39, 0.22, 0.22, segments=8, mat_idx=mat_brass)


def add_ceremonial_brazier_pillar_g(bm, cx, y_base, cz, height, mat_ashlar, mat_sandstone, mat_iron, mat_brass, mat_glow):
    add_box_g(bm, cx - 0.925, cx + 0.925, y_base, y_base + 0.69, cz - 0.925, cz + 0.925, mat_idx=mat_ashlar)
    add_box_g(bm, cx - 0.71, cx + 0.71, y_base + 0.63, y_base + 1.13, cz - 0.71, cz + 0.71, mat_idx=mat_ashlar)
    shaft_h = max(0.8, height - 1.95)
    add_cylinder_y(bm, cx, cz, y_base + 1.13, y_base + 1.13 + shaft_h, 0.58, 0.50, segments=8, mat_idx=mat_ashlar, smooth=False)
    y_cap = y_base + 1.13 + shaft_h
    add_cylinder_y(bm, cx, cz, y_cap, y_cap + 0.34, 0.68, 0.82, segments=8, mat_idx=mat_sandstone, smooth=False)
    add_cylinder_y(bm, cx, cz, y_cap + 0.34, y_cap + 0.86, 0.62, 1.05, segments=8, mat_idx=mat_iron, smooth=False)
    add_ring_axis_g(bm, (cx, y_cap + 0.86, cz), 1.10, 0.94, 0.12, axis="Y", segments=8, mat_idx=mat_brass)
    add_cylinder_y(bm, cx, cz, y_cap + 0.78, y_cap + 1.20, 0.82, 0.46, segments=6, mat_idx=mat_glow, smooth=False)
    add_cylinder_y(bm, cx, cz, y_cap + 1.18, y_cap + 1.76, 0.46, 0.06, segments=6, mat_idx=mat_glow, smooth=False)


def add_imperial_lintel_emblem_g(bm, x_face, cy, cz, scale, mat_iron, mat_brass):
    add_cylinder_between_g(bm, (x_face + 0.08 * scale, cy, cz), (x_face - 0.04 * scale, cy, cz), 1.25 * scale, 1.25 * scale, segments=14, mat_idx=mat_iron)
    for k in range(12):
        ang = math.radians(k * 30.0)
        r_end = (1.18 if (k % 2 == 0) else 0.92) * scale
        add_cylinder_between_g(
            bm,
            (x_face - 0.09 * scale, cy + 0.40 * scale * math.sin(ang), cz + 0.40 * scale * math.cos(ang)),
            (x_face - 0.09 * scale, cy + r_end * math.sin(ang), cz + r_end * math.cos(ang)),
            0.055 * scale, 0.020 * scale, segments=4, mat_idx=mat_brass, smooth=False,
        )
    add_ring_axis_g(bm, (x_face - 0.17 * scale, cy, cz), 1.02 * scale, 0.88 * scale, 0.06 * scale, axis="X", segments=14, mat_idx=mat_brass)
    add_ring_axis_g(bm, (x_face - 0.27 * scale, cy + 0.14 * scale, cz + 0.18 * scale), 0.72 * scale, 0.62 * scale, 0.06 * scale, axis="X", segments=12, mat_idx=mat_brass)
    add_cylinder_between_g(bm, (x_face - 0.16 * scale, cy, cz), (x_face - 0.34 * scale, cy, cz), 0.44 * scale, 0.44 * scale, segments=12, mat_idx=mat_brass)
    for sz in (-1.0, 1.0):
        add_box_g(bm, x_face - 0.11 * scale, x_face + 0.01 * scale, cy + 0.09 * scale, cy + 0.27 * scale, cz + (sz * 2.05 - 0.925) * scale, cz + (sz * 2.05 + 0.925) * scale, mat_idx=mat_brass)
        add_box_g(bm, x_face - 0.11 * scale, x_face + 0.01 * scale, cy - 0.235 * scale, cy - 0.085 * scale, cz + (sz * 1.85 - 0.725) * scale, cz + (sz * 1.85 + 0.725) * scale, mat_idx=mat_brass)
        add_box_rot_g(bm, (x_face - 0.13 * scale, cy + 0.18 * scale, cz + sz * 3.05 * scale), (0.14 * scale, 0.34 * scale, 0.34 * scale), (math.pi * 0.25, 0.0, 0.0), mat_idx=mat_brass)


def add_ceremonial_flagpole_g(bm, cx, y_base, cz, height, mat_ashlar, mat_sandstone, mat_brass, mat_banner):
    add_box_g(bm, cx - 0.875, cx + 0.875, y_base, y_base + 0.75, cz - 0.875, cz + 0.875, mat_idx=mat_ashlar)
    add_box_g(bm, cx - 0.675, cx + 0.675, y_base + 0.69, y_base + 1.41, cz - 0.675, cz + 0.675, mat_idx=mat_ashlar)
    add_box_g(bm, cx - 0.75, cx + 0.75, y_base + 1.40, y_base + 1.60, cz - 0.75, cz + 0.75, mat_idx=mat_sandstone)
    add_cylinder_y(bm, cx, cz, y_base + 1.60, y_base + 2.15, 0.36, 0.22, segments=8, mat_idx=mat_brass)
    shaft_y0 = y_base + 2.15
    y_tip = y_base + height
    add_cylinder_y(bm, cx, cz, shaft_y0, y_tip, 0.13, 0.06, segments=6, mat_idx=mat_brass)
    add_cylinder_y(bm, cx, cz, y_tip - 0.10, y_tip + 0.16, 0.26, 0.26, segments=8, mat_idx=mat_brass)
    add_cylinder_y(bm, cx, cz, y_tip + 0.16, y_tip + 0.94, 0.14, 0.02, segments=6, mat_idx=mat_brass)
    y_bar = y_tip - 1.05
    add_cylinder_between_g(bm, (cx - 0.18, y_bar, cz - 0.92), (cx - 0.18, y_bar, cz + 0.92), 0.055, 0.055, segments=6, mat_idx=mat_brass)
    for sz in (-0.96, 0.96):
        add_cylinder_y(bm, cx - 0.18, cz + sz, y_bar - 0.08, y_bar + 0.08, 0.11, 0.11, segments=6, mat_idx=mat_brass)
    add_swallowtail_banner_g(bm, x_top=cx - 0.18, y_top=y_bar - 0.04, z_top=cz, width=1.52, length=5.8, notch=1.20, billow_x=0.38, thickness=0.05, mat_idx=mat_banner)
    add_box_g(bm, cx - 0.225, cx - 0.135, y_bar - 0.22, y_bar - 0.06, cz - 0.78, cz + 0.78, mat_idx=mat_brass)
    add_box_rot_g(bm, (cx - 0.05, y_bar - 2.25, cz), (0.10, 0.58, 0.58), (math.pi * 0.25, 0.0, 0.0), mat_idx=mat_brass)


# ---------------------------------------------------------------------------
# Tier 1: Abyss Granite Skirt (Y = -14..0m) + Base Podium & Grand Portico (Y = 0..16m)
# ---------------------------------------------------------------------------

def build_tier1_podium_and_portico(pal: dict):
    mats = [
        pal["ashlar"],       # 0: consolidated plinth & abyss skirt (merged with ashlar)
        pal["ashlar"],       # 1: ashlar stonework, columns, voussoirs
        pal["sandstone"],    # 2: pale sandstone cornice, keystone, pediment trim
        pal["bronze"],       # 3: monumental double bronze portal doors
        pal["brass"],        # 4: brass door rings, window grilles, column collars
        pal["iron"],         # 5: wrought-iron arch grilles
        pal["window_glow"],  # 6: #FFDA93 warm backlit recessed windows
        pal["copper"],       # 7: patinated verdigris copper (eaves, balustrade, banners)
    ]
    bm = bmesh.new()

    # 1A. Stepped Rusticated Granite Podium Skirt extending down to Y = -14.0m (anchoring into abyss)
    skirt_tiers = [
        (-14.0, -9.5, 17.8),
        ( -9.5, -5.0, 16.4),
        ( -5.0, -1.2, 15.0),
        ( -1.2,  0.0, 14.0),
    ]
    for (y0, y1, hw) in skirt_tiers:
        add_box_g(bm, -hw, hw, y0, y1, -hw, hw, mat_idx=0)
        # Heavy battered granite corner buttresses
        for sx in (-1, 1):
            for sz in (-1, 1):
                add_box_g(bm, sx * (hw - 2.4), sx * (hw + 0.55), y0, y1, sz * (hw - 2.4), sz * (hw + 0.55), mat_idx=0)
        # Molded granite ledge at top of each stepped skirt tier
        add_box_g(bm, -(hw + 0.35), hw + 0.35, y1 - 0.35, y1, -(hw + 0.35), hw + 0.35, mat_idx=1)

    # 1B. Main Base Podium Core (Y = 0.0 .. 16.0m, ±12.8m)
    pw = 12.8
    add_box_g(bm, -pw, pw, 0.0, 14.8, -pw, pw, mat_idx=0)
    # Rusticated horizontal granite ashlar bands (every 2.0m)
    for ry in (1.8, 3.8, 5.8, 7.8, 9.8, 11.8, 13.6):
        add_box_g(bm, -(pw + 0.16), pw + 0.16, ry, ry + 0.48, -(pw + 0.16), pw + 0.16, mat_idx=1)
    # Corner pavilion pilasters projecting cleanly at all 4 corners
    for sx in (-1, 1):
        for sz in (-1, 1):
            add_box_g(bm, sx * 9.8, sx * (pw + 0.55), 0.0, 15.2, sz * 9.8, sz * (pw + 0.55), mat_idx=1)
            add_box_g(bm, sx * 9.6, sx * (pw + 0.78), 14.6, 15.6, sz * 9.6, sz * (pw + 0.78), mat_idx=2)

    # Heavy projecting entablature cornice & balustrade crowning Tier 1 (Y = 14.8 .. 16.0m)
    add_box_g(bm, -(pw + 0.95), pw + 0.95, 14.8, 15.55, -(pw + 0.95), pw + 0.95, mat_idx=2)
    add_box_g(bm, -(pw + 1.25), pw + 1.25, 15.55, 16.0, -(pw + 1.25), pw + 1.25, mat_idx=1)
    add_openwork_tier_balustrade_g(bm, 0.0, 0.0, 16.0, 13.55, 2.6, False, 1, 2, 7, 4)
    add_flying_eave_corners_g(bm, 0.0, 0.0, 15.75, 14.05, 0.45, 0.88, 7, 5, 4)

    # 1C. Monumental Arched Ceremonial Entrance Portal & Pedimented Portico facing -X (towards S10 forecourt)
    # Broad 5-step granite entrance stair projecting to X = -17.4m
    for s in range(5):
        sy0 = s * 0.24
        sy1 = sy0 + 0.24
        sx_out = -17.4 + s * 0.42
        sw = 6.8 - s * 0.20
        add_box_g(bm, sx_out, -pw, sy0, sy1, -sw, sw, mat_idx=1 if s % 2 == 0 else 2)

    # Portico side cheek walls & 4 fluted classical columns (X = -15.2, Z = ±5.4, ±2.8)
    for cz in (-5.2, -2.9, 2.9, 5.2):
        # Square pedestal plinth + classical column shaft + capital
        add_box_g(bm, -15.85, -14.55, 1.20, 2.80, cz - 0.65, cz + 0.65, mat_idx=1)
        add_cylinder_y(bm, -15.20, cz, 2.82, 12.20, 0.48, 0.42, segments=12, mat_idx=2)
        add_cylinder_y(bm, -15.20, cz, 2.81, 3.15, 0.56, 0.52, segments=12, mat_idx=4)  # brass base collar
        add_box_g(bm, -15.85, -14.55, 12.20, 12.85, cz - 0.68, cz + 0.68, mat_idx=2)

    # Portico architrave & triangular classical pediment (Y = 12.85 .. 16.0m, X = -15.9 .. -pw)
    add_box_g(bm, -16.0, -pw, 12.85, 13.85, -6.4, 6.4, mat_idx=2)
    # Stepped triangular pediment tympanum & raking cornice
    for k in range(6):
        t = k / 6.0
        pz = 6.2 * (1.0 - t)
        py0 = 13.85 + t * 2.05
        py1 = py0 + 0.36
        add_box_g(bm, -15.85, -pw, py0, py1, -pz, pz, mat_idx=1)
    # Raking cornice beams
    add_beam_between_g(bm, (-16.05, 13.95, -6.5), (-16.05, 16.05, 0.0), 0.55, 0.42, mat_idx=2)
    add_beam_between_g(bm, (-16.05, 13.95,  6.5), (-16.05, 16.05, 0.0), 0.55, 0.42, mat_idx=2)
    add_imperial_lintel_emblem_g(bm, -16.02, 13.35, 0.0, 0.68, 5, 4)
    for sz in (-1.0, 1.0):
        add_stone_lion_pedestal_g(bm, -18.2, 0.0, sz * 5.8, -1.0, 1, 2, 4)
        add_ceremonial_brazier_pillar_g(bm, -16.8, 0.0, sz * 8.2, 3.6, 1, 2, 5, 4, 6)
        add_ceremonial_flagpole_g(bm, -19.8, 0.0, sz * 9.6, 13.0, 1, 2, 4, 7)

    # Deep recessed ceremonial archway + radial voussoirs + monumental double bronze doors (Y = 1.2 .. 11.4m)
    add_box_g(bm, -(pw + 0.25), -pw + 0.30, 1.20, 9.0, -2.55, -2.05, mat_idx=1)
    add_box_g(bm, -(pw + 0.25), -pw + 0.30, 1.20, 9.0,  2.05,  2.55, mat_idx=1)
    add_arch_voussoirs_x(bm, -(pw + 0.22), 0.55, 9.0, 0.0, 2.25, n_stones=9, mat_idx=1, keystone_idx=2)
    # Monumental double bronze doors (slightly recessed into portal)
    add_box_g(bm, -(pw + 0.06), -pw + 0.22, 1.20, 9.0, -2.05, 2.05, mat_idx=4)
    # Center bronze astragal & coffered relief ribs + giant brass door rings
    add_box_g(bm, -(pw + 0.14), -(pw + 0.04), 1.20, 9.0, -0.10, 0.10, mat_idx=4)
    for dy in (3.0, 5.2, 7.4):
        add_box_g(bm, -(pw + 0.12), -(pw + 0.04), dy, dy + 0.18, -1.95, 1.95, mat_idx=4)
    for dz in (-0.90, 0.90):
        add_cylinder_between_g(bm, (-(pw + 0.22), 3.9, dz), (-(pw + 0.10), 3.9, dz), 0.30, 0.30, segments=8, mat_idx=4)
    # Glowing semicircular fanlight transom inside the arch
    add_cylinder_between_g(bm, (-(pw + 0.08), 9.0, 0.0), (-pw + 0.18, 9.0, 0.0), 2.00, 2.00, segments=12, mat_idx=6)

    # 1D. Brass-grilled recessed arched windows on all 4 podium facades
    def add_podium_window(face_axis: str, sign: int, offset_along: float):
        wy0, wy1 = 4.2, 10.6
        hw_win = 1.05
        if face_axis == "X":
            xf = sign * (pw + 0.08)
            add_box_g(bm, xf, xf - sign * 0.24, wy0, wy1, offset_along - hw_win, offset_along + hw_win, mat_idx=6)
            # Stone surround & sill
            add_box_g(bm, xf + sign * 0.18, xf - sign * 0.10, wy0 - 0.32, wy0, offset_along - hw_win - 0.25, offset_along + hw_win + 0.25, mat_idx=2)
            add_box_g(bm, xf + sign * 0.14, xf - sign * 0.10, wy1, wy1 + 0.38, offset_along - hw_win - 0.22, offset_along + hw_win + 0.22, mat_idx=2)
            # Brass grille bars
            for gz in (-0.52, 0.0, 0.52):
                add_box_g(bm, xf + sign * 0.052, xf - sign * 0.028, wy0 + 0.01, wy1 - 0.01, offset_along + gz - 0.04, offset_along + gz + 0.04, mat_idx=4)
            for gy in (5.8, 7.4, 9.0):
                add_box_g(bm, xf + sign * 0.06, xf - sign * 0.02, gy - 0.04, gy + 0.04, offset_along - hw_win + 0.01, offset_along + hw_win - 0.01, mat_idx=4)
        else:
            zf = sign * (pw + 0.08)
            add_box_g(bm, offset_along - hw_win, offset_along + hw_win, wy0, wy1, zf, zf - sign * 0.24, mat_idx=6)
            add_box_g(bm, offset_along - hw_win - 0.25, offset_along + hw_win + 0.25, wy0 - 0.32, wy0, zf + sign * 0.18, zf - sign * 0.10, mat_idx=2)
            add_box_g(bm, offset_along - hw_win - 0.22, offset_along + hw_win + 0.22, wy1, wy1 + 0.38, zf + sign * 0.14, zf - sign * 0.10, mat_idx=2)
            for gx in (-0.52, 0.0, 0.52):
                add_box_g(bm, offset_along + gx - 0.04, offset_along + gx + 0.04, wy0 + 0.01, wy1 - 0.01, zf + sign * 0.052, zf - sign * 0.028, mat_idx=4)
            for gy in (5.8, 7.4, 9.0):
                add_box_g(bm, offset_along - hw_win + 0.01, offset_along + hw_win - 0.01, gy - 0.04, gy + 0.04, zf + sign * 0.06, zf - sign * 0.02, mat_idx=4)

    for off in (-7.6, 7.6):
        add_podium_window("X", -1, off)
    for off in (-6.6, 0.0, 6.6):
        add_podium_window("X", 1, off)
        add_podium_window("Z", -1, off)
        add_podium_window("Z", 1, off)

    return finalize_mesh("Tower_Tier1_PodiumAndPortico", bm, mats, uv_scale=0.22)


# ---------------------------------------------------------------------------
# Tier 2: Tatsuno Crimson Brick & Pale Sandstone Banded Shaft (Y = 16..46m)
# ---------------------------------------------------------------------------

def build_tier2_masonry_shaft(pal: dict):
    mats = [
        pal["brick"],        # 0: Tatsuno crimson brick shaft
        pal["sandstone"],    # 1: pale sandstone horizontal bands & stringcourses
        pal["ashlar"],       # 2: chamfered corner buttresses & arched sills
        pal["iron"],         # 3: tall recessed window mullions
        pal["window_glow"],  # 4: #FFDA93 warm interior glow
    ]
    bm = bmesh.new()

    # Slight classical setback at Y = 31.0m: lower half ±9.6m (Y=16..31), upper half ±9.1m (Y=31..46)
    shaft_zones = [(16.0, 31.0, 9.6), (31.0, 46.0, 9.1)]
    for (y0, y1, hw) in shaft_zones:
        add_box_g(bm, -hw, hw, y0, y1, -hw, hw, mat_idx=0)
        # Tatsuno pale sandstone horizontal stripe bands every 2.5m
        by = y0 + 1.2
        band_i = 0
        while by < y1 - 0.6:
            b_pad = 0.14 + 0.004 * (band_i % 2)
            add_box_g(bm, -(hw + b_pad), hw + b_pad, by, by + 0.36, -(hw + b_pad), hw + b_pad, mat_idx=1)
            by += 2.5
            band_i += 1
        # Stepped/chamfered corner masonry buttresses (2-step quoined piers at all 4 corners)
        for sx in (-1, 1):
            for sz in (-1, 1):
                add_box_g(bm, sx * (hw - 1.9), sx * (hw + 0.55), y0 + 0.01, y1 - 0.01, sz * (hw - 1.9), sz * (hw + 0.55), mat_idx=2)
                add_box_g(bm, sx * (hw - 1.1), sx * (hw + 0.85), y0 + 0.026, y1 - 0.026, sz * (hw - 1.1), sz * (hw + 0.85), mat_idx=1)
        # Major stone stringcourse cornice at top of each zone
        add_box_g(bm, -(hw + 0.65), hw + 0.65, y1 - 0.55, y1 + 0.05, -(hw + 0.65), hw + 0.65, mat_idx=1)

        # Tall recessed arched fenestration bays on all 4 faces (3 bays per face)
        wy0 = y0 + 2.0
        wy1 = y1 - 2.2
        for off in (-4.4, 0.0, 4.4):
            # +X and -X faces
            for sx in (-1, 1):
                xf = sx * (hw + 0.06)
                add_box_g(bm, xf, xf - sx * 0.22, wy0, wy1, off - 0.82, off + 0.82, mat_idx=4)
                # Stone window surround piers, sill & arched crown header
                add_box_g(bm, xf + sx * 0.18, xf - sx * 0.08, wy0 - 0.30, wy0, off - 1.05, off + 1.05, mat_idx=1)
                add_box_g(bm, xf + sx * 0.16, xf - sx * 0.08, wy1, wy1 + 0.55, off - 1.00, off + 1.00, mat_idx=1)
                add_box_g(bm, xf + sx * 0.18, xf - sx * 0.08, wy1 + 0.55, wy1 + 0.90, off - 0.65, off + 0.65, mat_idx=2)
                # Wrought-iron vertical & horizontal muntins
                add_box_g(bm, xf + sx * 0.044, xf - sx * 0.026, wy0 + 0.02, wy1 - 0.02, off - 0.04, off + 0.04, mat_idx=3)
                for ty in (wy0 + 3.2, wy0 + 6.4, wy0 + 9.2):
                    if ty < wy1 - 0.5:
                        add_box_g(bm, xf + sx * 0.05, xf - sx * 0.02, ty - 0.04, ty + 0.04, off - 0.80, off + 0.80, mat_idx=3)
            # +Z and -Z faces
            for sz in (-1, 1):
                zf = sz * (hw + 0.06)
                add_box_g(bm, off - 0.82, off + 0.82, wy0, wy1, zf, zf - sz * 0.22, mat_idx=4)
                add_box_g(bm, off - 1.05, off + 1.05, wy0 - 0.30, wy0, zf + sz * 0.18, zf - sz * 0.08, mat_idx=1)
                add_box_g(bm, off - 1.00, off + 1.00, wy1, wy1 + 0.55, zf + sz * 0.16, zf - sz * 0.08, mat_idx=1)
                add_box_g(bm, off - 0.65, off + 0.65, wy1 + 0.55, wy1 + 0.90, zf + sz * 0.18, zf - sz * 0.08, mat_idx=2)
                add_box_g(bm, off - 0.04, off + 0.04, wy0 + 0.02, wy1 - 0.02, zf + sz * 0.044, zf - sz * 0.026, mat_idx=3)
                for ty in (wy0 + 3.2, wy0 + 6.4, wy0 + 9.2):
                    if ty < wy1 - 0.5:
                        add_box_g(bm, off - 0.80, off + 0.80, ty - 0.04, ty + 0.04, zf + sz * 0.05, zf - sz * 0.02, mat_idx=3)

    return finalize_mesh("Tower_Tier2_MasonryShaft", bm, mats, uv_scale=0.22)


# ---------------------------------------------------------------------------
# Tier 3: Belfry, 4-Face Illuminated Clock Stage (Ø6.2m, 16:30) & Corner Turrets (Y = 46..66m)
# ---------------------------------------------------------------------------

def build_clock_face_mesh(pal: dict):
    """
    Shared instanced Ø6.2m circular brass-rimmed clock face (local center (0,0,0),
    facing -X; instanced 4 times around Y=57.0m on -X, +X, -Z, +Z).
    Hands frozen at iconic 16:30!
    """
    mats = [
        pal["brass"],       # 0: Ø6.2m molded brass rim & center boss
        pal["window_glow"],  # 1: #FFDA93 backlit ivory/amber dial
        pal["iron"],        # 2: 12 Roman numeral tick markers & 16:30 hands
    ]
    bm = bmesh.new()
    r_outer = 3.10   # Ø6.20m exact!
    r_dial = 2.86

    # Backlit circular clock dial (#FFDA93)
    add_cylinder_between_g(bm, (-0.12, 0.0, 0.0), (0.14, 0.0, 0.0), r_dial, r_dial, segments=24, mat_idx=1, smooth=True)

    # Double-stepped brass bezel ring & dark-iron chapter ring
    add_ring_axis_g(bm, (-0.18, 0.0, 0.0), r_outer + 0.34, r_dial - 0.08, 0.24, axis="X", segments=24, mat_idx=0)
    add_ring_axis_g(bm, (-0.30, 0.0, 0.0), r_outer + 0.14, r_dial - 0.12, 0.10, axis="X", segments=24, mat_idx=0)
    add_ring_axis_g(bm, (-0.16, 0.0, 0.0), r_dial * 0.96, r_dial * 0.90, 0.06, axis="X", segments=24, mat_idx=2)

    # Concentric brass astrolabe rings & eccentric ecliptic ring
    add_ring_axis_g(bm, (-0.22, 0.0, 0.0), r_dial * 0.74, r_dial * 0.68, 0.06, axis="X", segments=20, mat_idx=0)
    add_ring_axis_g(bm, (-0.22, 0.0, 0.0), r_dial * 0.45, r_dial * 0.37, 0.08, axis="X", segments=20, mat_idx=0)
    add_ring_axis_g(bm, (-0.28, r_dial * 0.12, r_dial * 0.11), r_dial * 0.55, r_dial * 0.50, 0.06, axis="X", segments=20, mat_idx=0)

    for h in range(12):
        ang = h * (math.tau / 12.0)
        is_card = (h % 3 == 0)
        ca, sa = math.cos(ang), math.sin(ang)
        add_cylinder_between_g(bm, (-0.22, r_dial * 0.43 * ca, r_dial * 0.43 * sa), (-0.22, r_dial * 0.52 * ca, r_dial * 0.52 * sa), 0.09, 0.06, segments=4, mat_idx=0, smooth=False)
        r_in = 2.18 if is_card else 2.34
        r_out = 2.74
        add_beam_between_g(bm, (-0.17, ca * r_in, sa * r_in), (-0.17, ca * r_out, sa * r_out), 0.10, 0.14 if is_card else 0.09, mat_idx=2)
        add_cylinder_between_g(bm, (-0.24, r_dial * 0.84 * ca, r_dial * 0.84 * sa), (-0.30, r_dial * 0.84 * ca, r_dial * 0.84 * sa), 0.16 if is_card else 0.11, 0.16 if is_card else 0.11, segments=6, mat_idx=0)
        r_ray_in = r_outer + 0.18
        r_ray_out = r_outer + (1.15 if is_card else 0.78)
        add_cylinder_between_g(bm, (-0.26, r_ray_in * ca, r_ray_in * sa), (-0.26, r_ray_out * ca, r_ray_out * sa), 0.18 if is_card else 0.12, 0.02, segments=4, mat_idx=0, smooth=False)

    add_cylinder_between_g(bm, (-0.34, 0.0, 0.0), (-0.14, 0.0, 0.0), 0.34, 0.34, segments=12, mat_idx=2)
    add_cylinder_between_g(bm, (-0.42, 0.0, 0.0), (-0.28, 0.0, 0.0), 0.24, 0.24, segments=12, mat_idx=0)

    # Iconic 16:30 Clock Hands
    ang_hr = math.radians(135.0)
    add_beam_between_g(bm, (-0.31, 0.0, 0.0), (-0.31, math.cos(ang_hr) * 1.75, math.sin(ang_hr) * 1.75), 0.08, 0.18, mat_idx=2)
    add_beam_between_g(bm, (-0.35, 0.0, 0.0), (-0.35, -2.42, 0.0), 0.07, 0.13, mat_idx=2)

    return build_mesh_data("Tower_ClockFace_Shared", bm, mats, uv_scale=0.5)


def build_corner_turret_mesh(pal: dict):
    """Shared instanced corner octagonal turret with ribbed copper cupola & brass finial."""
    mats = [
        pal["ashlar"],       # 0: octagonal stone shaft & cornice
        pal["sandstone"],    # 1: decorative belt courses
        pal["copper"],       # 2: patinated verdigris copper cupola
        pal["brass"],        # 3: gilded cupola ribs & finial
        pal["window_glow"],  # 4: glowing belfry slit core
    ]
    bm = bmesh.new()
    # Local Y = 0..19.5m (placed at Y = 46.5m -> top at Y = 66.0m + 2.8m cupola spire)
    add_cylinder_y(bm, 0.0, 0.0, 0.01, 12.0, 1.85, 1.75, segments=8, mat_idx=0, smooth=False)
    for by in (0.4, 5.8, 11.6):
        add_cylinder_y(bm, 0.0, 0.0, by, by + 0.55, 2.028, 2.028, segments=8, mat_idx=1, smooth=False)
    # Openwork upper turret lantern (Y = 12.0..16.2)
    add_cylinder_y(bm, 0.0, 0.0, 12.02, 15.98, 1.15, 1.15, segments=8, mat_idx=4, smooth=False)
    for k in range(8):
        ang = k * (math.tau / 8.0)
        add_cylinder_y(bm, math.cos(ang) * 1.62, math.sin(ang) * 1.62, 12.01, 16.19, 0.18, 0.16, segments=6, mat_idx=1)
    add_cylinder_y(bm, 0.0, 0.0, 16.0, 16.7, 2.10, 2.15, segments=8, mat_idx=1, smooth=False)
    # Ribbed verdigris copper ogee cupola (Y = 16.7..21.2)
    cupola_pts = [(16.7, 1.95), (17.9, 1.72), (19.2, 1.15), (20.4, 0.45), (21.2, 0.12)]
    for i in range(len(cupola_pts) - 1):
        add_cylinder_y(bm, 0.0, 0.0, cupola_pts[i][0], cupola_pts[i + 1][0], cupola_pts[i][1], cupola_pts[i + 1][1], segments=8, mat_idx=2, smooth=False)
    # Gilded brass finial
    add_cylinder_y(bm, 0.0, 0.0, 21.2, 22.8, 0.14, 0.03, segments=6, mat_idx=3)
    return build_mesh_data("Tower_CornerTurret_Shared", bm, mats, uv_scale=0.35)


def build_tier3_belfry_and_clocks(pal: dict):
    mats = [
        pal["ashlar"],      # 0: belfry masonry & corbels
        pal["sandstone"],   # 1: gallery deck, frieze & upper crown cornice
        pal["brick"],       # 2: clock-stage brick infill panels
        pal["iron"],        # 3: gallery wrought-iron balustrade
        pal["copper"],      # 4: patinated verdigris copper
        pal["brass"],       # 5: gilded brass finials
    ]
    bm = bmesh.new()

    # Projecting stone corbel gallery at Y = 46.0 .. 48.5m (corbeled out to ±10.6m)
    add_box_g(bm, -10.5, 10.5, 47.2, 48.4, -10.5, 10.5, mat_idx=1)
    # Corbel brackets beneath gallery deck on all 4 sides
    for i, off in enumerate((-7.2, -4.8, -2.4, 0.0, 2.4, 4.8, 7.2)):
        cw = 0.48 + 0.004 * (i % 7)
        ct = 0.65 + 0.004 * (i % 5)
        dy_c = 0.003 * (i % 4)
        for s in (-1, 1):
            add_beam_between_g(bm, (s * 9.1, 45.8 + dy_c, off), (s * 10.4, 47.3 + dy_c, off), cw, ct, mat_idx=0)
            add_beam_between_g(bm, (off, 45.8 + dy_c, s * 9.1), (off, 47.3 + dy_c, s * 10.4), cw, ct, mat_idx=0)
    add_openwork_tier_balustrade_g(bm, 0.0, 0.0, 48.4, 10.35, 2.3, False, 0, 1, 4, 5)

    # Main Clock Stage Masonry Core (Y = 48.4 .. 66.0m, ±8.3m)
    cw = 8.3
    add_box_g(bm, -cw, cw, 48.4, 64.6, -cw, cw, mat_idx=2)
    # Dressed ashlar clock-face framing surrounds & stone quoins
    add_box_g(bm, -(cw + 0.25), cw + 0.25, 48.4, 52.0, -(cw + 0.25), cw + 0.25, mat_idx=0)
    add_box_g(bm, -(cw + 0.25), cw + 0.25, 61.8, 64.8, -(cw + 0.25), cw + 0.25, mat_idx=0)
    # Crown entablature cornice at Y = 64.8 .. 66.0m
    add_box_g(bm, -(cw + 0.95), cw + 0.95, 64.8, 66.0, -(cw + 0.95), cw + 0.95, mat_idx=1)
    add_flying_eave_corners_g(bm, 0.0, 0.0, 65.2, 9.55, 0.40, 0.68, 4, 3, 5)

    body_obj = finalize_mesh("Tower_Tier3_BelfryStage", bm, mats, uv_scale=0.25)
    objs = [body_obj]

    # Instance 4 monumental Ø6.2m clock faces at Y = 57.0m on -X, +X, -Z, +Z
    clock_mesh = build_clock_face_mesh(pal)
    clock_configs = [
        ("ClockFace_West",  (-cw - 0.12, 57.0, 0.0), 0.0),
        ("ClockFace_East",  ( cw + 0.12, 57.0, 0.0), math.pi),
        ("ClockFace_North", (0.0, 57.0, -cw - 0.12), -math.pi * 0.5),
        ("ClockFace_South", (0.0, 57.0,  cw + 0.12),  math.pi * 0.5),
    ]
    for cname, pos_g, rot_z in clock_configs:
        cobj = bpy.data.objects.new(cname, clock_mesh)
        bpy.context.collection.objects.link(cobj)
        cobj.location = to_bl(*pos_g)
        cobj.rotation_euler = (0.0, 0.0, rot_z)
        cobj.scale = (1.0, 1.0, 1.0)
        objs.append(cobj)

    # Instance 4 corner octagonal turrets at (±8.6, 46.5, ±8.6)
    turret_mesh = build_corner_turret_mesh(pal)
    for idx, (sx, sz) in enumerate([(-1, -1), (1, -1), (1, 1), (-1, 1)]):
        tobj = bpy.data.objects.new(f"Tower_CornerTurret_{idx+1}", turret_mesh)
        bpy.context.collection.objects.link(tobj)
        tobj.location = to_bl(sx * 8.6, 46.5, sz * 8.6)
        tobj.rotation_euler = (0.0, 0.0, 0.0)
        tobj.scale = (1.0, 1.0, 1.0)
        objs.append(tobj)

    return objs


# ---------------------------------------------------------------------------
# Tier 4: Observation Lantern & Ribbed Patinated Copper Dome (Y = 66..84m)
# ---------------------------------------------------------------------------

def build_tier4_rotunda_and_dome(pal: dict):
    mats = [
        pal["ashlar"],       # 0: rotunda drum & classical columns
        pal["sandstone"],    # 1: cornice rings & capitals
        pal["copper"],       # 2: patinated verdigris copper dome (#2E6E65)
        pal["brass"],        # 3: standing-seam dome ribs & dormer oculus rims
        pal["iron"],         # 4: observation rotunda iron balustrade
        pal["window_glow"],  # 5: #FFDA93 warm rotunda lantern & oculus glow
    ]
    bm = bmesh.new()

    # 4A. Open Colonnaded Observation Rotunda (Y = 66.0 .. 73.2m)
    add_cylinder_y(bm, 0.0, 0.0, 66.0, 67.2, 7.2, 7.0, segments=24, mat_idx=0)
    # Inner warm glowing glazed rotunda lantern core
    add_cylinder_y(bm, 0.0, 0.0, 67.2, 72.4, 4.6, 4.6, segments=16, mat_idx=5)
    # 12 perimeter classical stone columns + wrought-iron observation railing
    n_cols = 12
    for k in range(n_cols):
        ang = k * (math.tau / n_cols)
        cx, cz = math.cos(ang) * 6.35, math.sin(ang) * 6.35
        add_cylinder_y(bm, cx, cz, 67.2, 72.2, 0.36, 0.32, segments=8, mat_idx=0)
        add_cylinder_y(bm, cx, cz, 72.1, 72.5, 0.48, 0.48, segments=8, mat_idx=1)
    add_openwork_circular_balustrade_y(bm, 67.2, 6.60, 1.25, 24, 0, 1, 2)
    # Rotunda upper entablature drum (Y = 72.4 .. 73.6m)
    add_cylinder_y(bm, 0.0, 0.0, 72.4, 73.6, 6.85, 6.65, segments=24, mat_idx=1)

    # 4B. Ribbed Patinated Verdigris Copper Dome (Y = 73.6 .. 84.0m)
    dome_profile = [
        (73.6, 6.45),
        (75.2, 6.25),
        (77.0, 5.75),
        (78.8, 4.95),
        (80.6, 3.85),
        (82.4, 2.55),
        (83.6, 1.85),
        (84.0, 2.05),  # crown collar lip
    ]
    for i in range(len(dome_profile) - 1):
        y0, r0 = dome_profile[i]
        y1, r1 = dome_profile[i + 1]
        add_cylinder_y(bm, 0.0, 0.0, y0, y1, r0, r1, segments=24, mat_idx=2, smooth=True)

    # 12 raised standing-seam brass/copper dome ribs following the curvature
    for k in range(12):
        ang = k * (math.tau / 12.0)
        ca, sa = math.cos(ang), math.sin(ang)
        for i in range(len(dome_profile) - 2):
            y0, r0 = dome_profile[i]
            y1, r1 = dome_profile[i + 1]
            p0 = (ca * (r0 + 0.06), y0, sa * (r0 + 0.06))
            p1 = (ca * (r1 + 0.06), y1, sa * (r1 + 0.06))
            add_beam_between_g(bm, p0, p1, 0.14 + 0.004 * (i % 2), 0.18, mat_idx=3)

    # 4 projecting dormer oculus windows (+X, -X, +Z, -Z) at Y = 76.6m
    for ang_deg in (0, 90, 180, 270):
        ang = math.radians(ang_deg)
        ca, sa = math.cos(ang), math.sin(ang)
        p_in = (ca * 5.2, 76.6, sa * 5.2)
        p_out = (ca * 6.35, 76.6, sa * 6.35)
        add_cylinder_between_g(bm, p_in, p_out, 1.05, 1.05, segments=12, mat_idx=3)
        add_cylinder_between_g(bm, (ca * 6.15, 76.6, sa * 6.15), (ca * 6.42, 76.6, sa * 6.42), 0.78, 0.78, segments=12, mat_idx=5)

    return finalize_mesh("Tower_Tier4_RotundaAndCopperDome", bm, mats, uv_scale=0.30)


# ---------------------------------------------------------------------------
# Tier 5: Gilded Steel-Lattice Wireless Spire, Y=92m Mooring Ring & 100m Beacon
# ---------------------------------------------------------------------------

def build_tier5_wireless_spire(pal: dict):
    mats = [
        pal["iron"],         # 0: riveted tapered steel-lattice legs & X-bracing
        pal["brass"],        # 1: gilded collar rings, Y=92m airship mooring gallery, finial
        pal["window_glow"],  # 2: #FFDA93 100.0m apex amber beacon lantern (shared glow mat)
    ]
    bm = bmesh.new()

    # Tapered 4-leg riveted steel-lattice wireless mast (Y = 84.0 .. 98.4m)
    spire_levels = [
        (84.0, 1.95),
        (86.4, 1.62),
        (89.0, 1.28),
        (92.0, 0.96),
        (95.0, 0.64),
        (98.2, 0.34),
    ]
    n_legs = 4
    for i in range(len(spire_levels) - 1):
        y0, r0 = spire_levels[i]
        y1, r1 = spire_levels[i + 1]
        for k in range(n_legs):
            a0 = k * (math.tau / n_legs) + math.pi * 0.25
            a1 = (k + 1) * (math.tau / n_legs) + math.pi * 0.25
            p00 = (math.cos(a0) * r0, y0, math.sin(a0) * r0)
            p10 = (math.cos(a0) * r1, y1, math.sin(a0) * r1)
            p01 = (math.cos(a1) * r0, y0, math.sin(a1) * r0)
            p11 = (math.cos(a1) * r1, y1, math.sin(a1) * r1)
            # Corner steel angle leg
            add_beam_between_g(bm, p00, p10, 0.16, 0.16, mat_idx=0)
            # Horizontal ring girt at top of bay
            add_beam_between_g(bm, p10, p11, 0.11, 0.11, mat_idx=1)
            # Riveted X-bracing diagonals
            add_beam_between_g(bm, p00, p11, 0.08, 0.08, mat_idx=0)
            add_beam_between_g(bm, p01, p10, 0.068, 0.068, mat_idx=0)
            if k < 2:
                a_opp = a0 + math.pi
                p0_opp = (math.cos(a_opp) * r0, y0, math.sin(a_opp) * r0)
                p1_opp = (math.cos(a_opp) * r1, y1, math.sin(a_opp) * r1)
                add_beam_between_g(bm, p00, p1_opp, 0.045, 0.045, mat_idx=0)
                add_beam_between_g(bm, p0_opp, p10, 0.045, 0.045, mat_idx=0)
            add_box_g(bm, p10[0] - 0.12, p10[0] + 0.12, p10[1] - 0.08, p10[1] + 0.08, p10[2] - 0.12, p10[2] + 0.12, mat_idx=1)

    # Central wireless mast core tube
    add_cylinder_y(bm, 0.0, 0.0, 84.0, 98.4, 0.42, 0.16, segments=8, mat_idx=0)

    # Circular Brass Airship Mooring Gallery Ring at exact Y = 92.0m (R = 3.2m)
    add_ring_y(bm, 92.0, 1.15, 3.25, 0.24, segments=24, mat_idx=1)
    add_ring_y(bm, 93.15, 3.12, 3.25, 0.10, segments=24, mat_idx=1)  # safety handrail
    for k in range(8):
        ang = k * (math.tau / 8.0)
        ca, sa = math.cos(ang), math.sin(ang)
        # Diagonal gusset bracket supporting mooring ring
        add_beam_between_g(bm, (ca * 1.12, 90.2, sa * 1.12), (ca * 3.15, 91.92, sa * 3.15), 0.12, 0.14, mat_idx=0)
        # Vertical railing stanchion
        add_beam_between_g(bm, (ca * 3.18, 92.1, sa * 3.18), (ca * 3.18, 93.15, sa * 3.18), 0.07, 0.07, mat_idx=0)
        # 4 cardinal brass mooring bollards
        if k % 2 == 0:
            add_cylinder_y(bm, ca * 2.80, sa * 2.80, 92.12, 92.65, 0.16, 0.14, segments=8, mat_idx=1)

    # Warm Amber Beacon Lantern (#FFDA93) & Apex Tip at exact Y = 100.00m
    add_cylinder_y(bm, 0.0, 0.0, 98.2, 98.55, 0.62, 0.56, segments=12, mat_idx=1)  # beacon gallery base
    add_cylinder_y(bm, 0.0, 0.0, 98.55, 99.45, 0.46, 0.46, segments=12, mat_idx=2)  # glowing amber lantern
    add_cylinder_y(bm, 0.0, 0.0, 99.45, 100.00, 0.48, 0.03, segments=12, mat_idx=1)  # exact 100.00m apex cap!

    return finalize_mesh("Tower_Tier5_WirelessSpireAndBeacon", bm, mats, uv_scale=0.5)


# ---------------------------------------------------------------------------
# Smooth Colliders (-colonly)
# ---------------------------------------------------------------------------

def build_colliders(pal: dict):
    mat_col = [pal["granite"]]  # reuse material so total <= 12
    col_objs = []

    # 1. Podium & abyss skirt collider (Y = -14.0 .. 16.0m)
    bm_pod = bmesh.new()
    add_box_g(bm_pod, -17.8, 17.8, -14.0, 0.0, -17.8, 17.8, mat_idx=0)
    add_box_g(bm_pod, -13.2, 13.2, 0.0, 16.0, -13.2, 13.2, mat_idx=0)
    add_box_g(bm_pod, -16.0, -13.0, 0.0, 16.0, -6.4, 6.4, mat_idx=0)  # portico bounding block
    col_objs.append(finalize_mesh("TowerPodium-colonly", bm_pod, mat_col, uv_scale=0.2))

    # 2. Main tower shaft collider (Y = 16.0 .. 66.0m)
    bm_shaft = bmesh.new()
    add_box_g(bm_shaft, -10.2, 10.2, 16.0, 66.0, -10.2, 10.2, mat_idx=0)
    col_objs.append(finalize_mesh("TowerShaft-colonly", bm_shaft, mat_col, uv_scale=0.2))

    return col_objs


# ---------------------------------------------------------------------------
# Verification & GLB Binary Inspection
# ---------------------------------------------------------------------------

def verify_exported_glb(glb_path: str):
    assert os.path.exists(glb_path), f"GLB not found: {glb_path}"
    size_bytes = os.path.getsize(glb_path)
    assert size_bytes < MAX_GLB_BYTES, f"GLB size {size_bytes} exceeds 1.9 MB!"

    with open(glb_path, "rb") as f:
        magic, version, _length = struct.unpack("<4sII", f.read(12))
        assert magic == b"glTF" and version == 2
        chunk_len, chunk_type = struct.unpack("<I4s", f.read(8))
        assert chunk_type == b"JSON"
        gltf = json.loads(f.read(chunk_len).decode("utf-8"))

    meshes = gltf.get("meshes", [])
    accessors = gltf.get("accessors", [])
    nodes = gltf.get("nodes", [])
    mats = gltf.get("materials", [])
    assert len(mats) <= MAX_MATERIALS, f"Material count {len(mats)} > {MAX_MATERIALS}"

    gmin = [1e9, 1e9, 1e9]
    gmax = [-1e9, -1e9, -1e9]
    colonly = []
    for node in nodes:
        name = node.get("name", "")
        if name.endswith("-colonly"):
            colonly.append(name)
        if "mesh" not in node:
            continue
        t = node.get("translation", [0.0, 0.0, 0.0])
        for prim in meshes[node["mesh"]]["primitives"]:
            pos = accessors[prim["attributes"]["POSITION"]]
            for axis in range(3):
                gmin[axis] = min(gmin[axis], pos["min"][axis] + t[axis])
                gmax[axis] = max(gmax[axis], pos["max"][axis] + t[axis])

    assert abs(gmin[1] - (-14.0)) < 1e-3, f"Min Y mismatch: {gmin[1]} != -14.0"
    assert abs(gmax[1] - 100.0) < 1e-3, f"Max Y mismatch: {gmax[1]} != 100.0"
    assert len(colonly) >= 2, "Expected -colonly colliders!"
    return size_bytes, len(mats), gmin, gmax, colonly


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def main():
    clear_scene()
    pal = create_palette()

    visual_objs = []
    visual_objs.append(build_tier1_podium_and_portico(pal))
    visual_objs.append(build_tier2_masonry_shaft(pal))
    visual_objs.extend(build_tier3_belfry_and_clocks(pal))
    visual_objs.append(build_tier4_rotunda_and_dome(pal))
    visual_objs.append(build_tier5_wireless_spire(pal))
    col_objs = build_colliders(pal)

    # Batch all visual meshes into a single static object (ImperialTower_Visual)
    # to collapse draw calls from 55 -> <= 12 while keeping -colonly colliders separate.
    for o in visual_objs:
        if o.type == "MESH" and o.data.users > 1:
            o.data = o.data.copy()
    bpy.ops.object.select_all(action="DESELECT")
    for o in visual_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = visual_objs[0]
    bpy.ops.object.join()
    merged_visual = bpy.context.view_layer.objects.active
    merged_visual.name = "ImperialTower_Visual"
    merged_visual.data.name = "ImperialTower_Visual"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    all_objs = [merged_visual] + col_objs

    seen_meshes = set()
    unique_tris = total_tris = total_verts = 0
    for o in all_objs:
        if o.type != "MESH":
            continue
        assert all(abs(s - 1.0) < 1e-5 for s in o.scale), f"Unapplied scale on {o.name}"
        assert len(o.data.uv_layers) > 0, f"Missing UV layer on {o.name}"
        bad_normals = sum(1 for p in o.data.polygons if p.normal.length < 0.9)
        assert bad_normals == 0, f"Degenerate normals on {o.name}"
        o.data.calc_loop_triangles()
        t = len(o.data.loop_triangles)
        v = len(o.data.vertices)
        total_tris += t
        total_verts += v
        if o.data.name not in seen_meshes:
            seen_meshes.add(o.data.name)
            unique_tris += t
            print(f"  [Mesh] {o.name:36s} | verts={v:5d} | tris={t:5d}")

    os.makedirs(os.path.dirname(OUTPUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    size_bytes, mat_count, gmin, gmax, colonly = verify_exported_glb(OUTPUT_GLB)
    size_kb = size_bytes / 1024.0
    size_mb = size_kb / 1024.0

    print("=" * 72)
    print(f"EXPORTED   : {OUTPUT_GLB}")
    print(f"SIZE       : {size_bytes} bytes ({size_kb:.1f} KB / {size_mb:.3f} MB) [PASS < 1.9 MB]")
    print(f"TRIANGLES  : scene_total={total_tris} | unique_mesh={unique_tris} | total_verts={total_verts}")
    print(f"MATERIALS  : {mat_count} (<= 12 PASS) | OBJECTS: {len(all_objs)} ({len(seen_meshes)} unique meshes)")
    print(f"BOUNDS     : min={[round(x, 3) for x in gmin]} max={[round(x, 3) for x in gmax]}")
    print(f"HEIGHT     : local Y = {gmin[1]:.2f}m .. +{gmax[1]:.2f}m (deck-to-apex = {gmax[1]:.2f}m)")
    print(f"COLLIDERS  : {sorted(colonly)}")
    print("=" * 72)


if __name__ == "__main__":
    main()
