"""
Blender 5.3.0 Procedural Modeling Script — Round 2 / Worker 7 (R2-2)
Asset: S1 Chongqing Historical Stepped Alley (SteppedAlleyKit.glb)
Repo:  /home/spark/dual_ontology_world_reconstruct_2
Spec:  SCENE_SPEC_CHONGQING_HISTORICAL.md (十八梯 / 山城巷 1890-1920)

Exact S1 Coordinate Contract (Baked in Godot World Coordinates, origin (0,0,0)):
  - Export uses export_yup=True: Blender (bx, by, bz) -> Godot (bx, bz, -by)
  - Runs (0, 0.0, -2.0) -> (0, 3.0, -26.0): 24.0m along -Z, +3.000m climb.
  - Clear walkable width: 3.60m (X = -1.80 .. +1.80) between stone curbing.
  - Exact key elevations:
      Z = -2.0  -> Y = 0.000m (Start landing; spawn & airship gaze-up spot)
      Z = -8.0  -> Y = 0.750m (S3 OverpassBridge at Y=6.6..7.2m -> >=5.41m headroom)
      Z = -26.0 -> Y = 3.000m (Top crest landing meeting S2 TimberInn turn)
  - 20 hand-chiseled bluestone steps (150mm rise x 340mm run = 3.000m climb,
    split 5 + 7 + 8), side 220mm stone drainage gutters (明沟) with slotted
    cast-iron grates, stepped ashlar plinth walls (石坎), recessed shopfront
    thresholds with timber lintels, Que'er's carved bluestone window sill,
    forged-iron wall lantern brackets (#FFDA93), stone mooring rings, and
    drainage spouts.
  - Overhead sky corridor above Z = -2..-14 strictly open for unobstructed
    sightline from (0, 1.65, -2.5) up to airship P0 (-2.5, 27.5, -24.0).
  - Smooth -colonly colliders: continuous ramp walkway + flanking curb/wall barriers.
  - Budget: < 1.6 MB GLB, <= 12 PBR materials, zero inverted normals.
"""

import json
import math
import os
import struct
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_GLB = os.path.join(REPO_ROOT, "assets", "architecture", "prologue", "SteppedAlleyKit.glb")

# ---------------------------------------------------------------------------
# Master S1 Geometry Constants (Godot World Coords: +X Right, +Y Up, -Z Fwd)
# ---------------------------------------------------------------------------

Z_START = -2.0
Z_END = -26.0
Y_START = 0.0
Y_END = 3.0

CLEAR_HALF_W = 1.80        # 3.60m clear walkable width (X = -1.80 .. +1.80)
GUTTER_W = 0.220           # 220mm side stone drainage gutters (明沟)
GUTTER_OUTER_X = CLEAR_HALF_W + GUTTER_W  # 2.02m
CURB_OUTER_X = 2.20        # Low stepped retaining curb (石坎)
WALL_OUTER_X = 2.75        # Flanking ashlar plinth wall outer back

RISER_H = 0.150            # 150mm rise
TREAD_D = 0.340            # 340mm run -> atan(0.15/0.34) = 23.806 deg
RAMP_ANGLE_DEG = math.degrees(math.atan2(RISER_H, TREAD_D))

# Longitudinal profile along -Z (24.0m total, 20 risers = +3.000m climb):
#   Start Landing   : -2.00  .. -5.60  (3.60m, Y = 0.000)
#   Flight 1 (5)    : -5.60  .. -7.30  (1.70m, Y = 0.000 -> 0.750)
#   Bridge Landing  : -7.30  .. -10.50 (3.20m, Y = 0.750; exact Y=0.75 at Z=-8.0)
#   Flight 2 (7)    : -10.50 .. -12.88 (2.38m, Y = 0.750 -> 1.800)
#   Mid Window Land : -12.88 .. -18.08 (5.20m, Y = 1.800; Que'er's ledge @ Z=-15.48)
#   Flight 3 (8)    : -18.08 .. -20.80 (2.72m, Y = 1.800 -> 3.000)
#   Top Crest Land  : -20.80 .. -26.00 (5.20m, Y = 3.000)
FLIGHTS = [
    ("Flight1", -5.60,  -7.30,  0.00, 0.75, 5),
    ("Flight2", -10.50, -12.88, 0.75, 1.80, 7),
    ("Flight3", -18.08, -20.80, 1.80, 3.00, 8),
]

PROFILE_SEGS = [
    # (z0, z1, y0, y1, is_ramp)
    (-2.00,  -5.60,  0.00, 0.00, False),
    (-5.60,  -7.30,  0.00, 0.75, True),
    (-7.30,  -10.50, 0.75, 0.75, False),
    (-10.50, -12.88, 0.75, 1.80, True),
    (-12.88, -18.08, 1.80, 1.80, False),
    (-18.08, -20.80, 1.80, 3.00, True),
    (-20.80, -26.00, 3.00, 3.00, False),
]

# Smooth monotonic collider profile (max slope 0.30 -> <= 0.15m per 0.5m step,
# exact Y=0.000 @ Z=-2.0, Y=0.750 @ Z=-8.0, Y=1.800 @ Z=-15.48, Y=3.000 @ Z=-26.0)
COLLIDER_WALK_PTS = [
    (-2.00,  0.000),
    (-4.90,  0.000),
    (-7.40,  0.750),   # 0.75 / 2.50 = 0.300 slope
    (-10.20, 0.750),   # flat bridge landing (Z=-8.0 -> exact Y=0.750m)
    (-13.70, 1.800),   # 1.05 / 3.50 = 0.300 slope
    (-17.40, 1.800),   # flat mid window landing (Que'er's ledge @ Z=-15.48)
    (-21.40, 3.000),   # 1.20 / 4.00 = 0.300 slope
    (-26.00, 3.000),   # flat top crest landing & S1->S2 west exit
]

WEST_EXIT_Z_START = -23.00  # Wide unobstructed west opening for Z in [-26.2, -23.0]

MAX_GLB_BYTES = int(1.6 * 1024 * 1024)  # Strictly < 1.6 MB
MAX_MATERIALS = 12


# ---------------------------------------------------------------------------
# Coordinate & Profile Helpers
# ---------------------------------------------------------------------------

def to_bl(gx: float, gy: float, gz: float) -> Vector:
    """Convert Godot world (X, Y, Z) to Blender (X, -Z, Y) for export_yup=True."""
    return Vector((gx, -gz, gy))


def alley_y(gz: float) -> float:
    """Continuous walkway top surface elevation Y(Z) in Godot world space."""
    if gz >= -5.60:
        return 0.00
    if gz >= -7.30:
        return 0.00 + ((-5.60 - gz) / 1.70) * 0.75
    if gz >= -10.50:
        return 0.75
    if gz >= -12.88:
        return 0.75 + ((-10.50 - gz) / 2.38) * 1.05
    if gz >= -18.08:
        return 1.80
    if gz >= -20.80:
        return 1.80 + ((-18.08 - gz) / 2.72) * 1.20
    return 3.00


# ---------------------------------------------------------------------------
# Materials (11 Clean PBR Materials <= 12)
# ---------------------------------------------------------------------------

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
    roughness: float = 0.85,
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
        "bluestone":   make_material("Mat_BluestoneTread", "#8B9194", roughness=0.72),
        "ashlar":      make_material("Mat_AshlarStone", "#B4ABA0", roughness=0.90),
        "stone_dark":  make_material("Mat_DarkStoneCurb", "#777067", roughness=0.90),
        # consolidated plaster -> ashlar (-1 DC)
        "timber_dark": make_material("Mat_DarkCedar", "#4A2E1E", roughness=0.74),
        "timber_beam": make_material("Mat_LightTimber", "#6B442A", roughness=0.68),
        # consolidated teal_wood -> timber_dark (-1 DC)
        "iron":        make_material("Mat_WroughtIron", "#2B2E33", roughness=0.45, metallic=0.75),
        "brass":       make_material("Mat_BrassTrim", "#CBA45C", roughness=0.32, metallic=0.85),
        "drain_void":  make_material("Mat_DrainVoid", "#181A1C", roughness=0.95),
        "warm_glow":   make_material(
            "Mat_WarmEmissive", "#FFDA93", roughness=0.26, metallic=0.0,
            emission_hex="#FFDA93", emission_strength=3.0,
        ),
    }
    pal["plaster"] = pal["ashlar"]
    pal["teal_wood"] = pal["timber_dark"]
    assert len(pal) <= MAX_MATERIALS
    return pal


# ---------------------------------------------------------------------------
# BMesh Helpers (Godot World Coords -> Blender Coords)
# ---------------------------------------------------------------------------

def apply_box_uvs(bm: bmesh.types.BMesh, scale: float = 0.5):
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


def build_mesh_data(name: str, bm: bmesh.types.BMesh, materials: list, uv_scale: float = 0.5, smooth: bool = False):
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


def finalize_mesh(name: str, bm: bmesh.types.BMesh, materials: list, uv_scale: float = 0.5, smooth: bool = False):
    mesh = build_mesh_data(name, bm, materials, uv_scale=uv_scale, smooth=smooth)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = (0.0, 0.0, 0.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    return obj


def add_box_g(
    bm: bmesh.types.BMesh,
    x0: float, x1: float,
    y0: float, y1: float,
    z0: float, z1: float,
    mat_idx: int = 0,
    bevel: float = 0.0,
):
    xa, xb = min(x0, x1), max(x0, x1)
    ya, yb = min(y0, y1), max(y0, y1)
    za, zb = min(z0, z1), max(z0, z1)
    sx, sy, sz = xb - xa, zb - za, yb - ya
    if sx <= 1e-5 or sy <= 1e-5 or sz <= 1e-5:
        return
    center_bl = to_bl(0.5 * (xa + xb), 0.5 * (ya + yb), 0.5 * (za + zb))
    mat = Matrix.Translation(center_bl) @ Matrix.Diagonal((sx, sy, sz, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    vset = set(res["verts"])
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0.0:
        edges = list({e for f in faces for e in f.edges})
        b_res = bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel,
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )
        for f in b_res.get("faces", []):
            f.material_index = mat_idx


def add_quad_prism_g(bm: bmesh.types.BMesh, corners_g: list, mat_idx: int = 0):
    verts = [bm.verts.new(to_bl(*p)) for p in corners_g]
    for idxs in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]:
        try:
            f = bm.faces.new([verts[i] for i in idxs])
            f.material_index = mat_idx
        except ValueError:
            pass


def add_sloped_slab_g(
    bm: bmesh.types.BMesh,
    x0: float, x1: float,
    z0: float, z1: float,
    y0_top: float, y1_top: float,
    thickness: float,
    mat_idx: int = 0,
):
    corners = [
        (x0, y0_top - thickness, z0),
        (x1, y0_top - thickness, z0),
        (x1, y1_top - thickness, z1),
        (x0, y1_top - thickness, z1),
        (x0, y0_top, z0),
        (x1, y0_top, z0),
        (x1, y1_top, z1),
        (x0, y1_top, z1),
    ]
    add_quad_prism_g(bm, corners, mat_idx=mat_idx)


def add_continuous_strip_g(
    bm: bmesh.types.BMesh,
    x0: float,
    x1: float,
    profile_pts: list,
    thickness: float,
    y_offset: float = 0.0,
    mat_idx: int = 0,
):
    """Build a single watertight 2-manifold ribbon along [(z, y), ...] with zero internal caps."""
    xa, xb = min(x0, x1), max(x0, x1)
    n = len(profile_pts)
    assert n >= 2
    rings = []
    for (gz, gy) in profile_pts:
        yt = gy + y_offset
        yb = yt - thickness
        # 4 verts per cross-section: [0]=bot_left, [1]=bot_right, [2]=top_right, [3]=top_left
        rings.append([
            bm.verts.new(to_bl(xa, yb, gz)),
            bm.verts.new(to_bl(xb, yb, gz)),
            bm.verts.new(to_bl(xb, yt, gz)),
            bm.verts.new(to_bl(xa, yt, gz)),
        ])
    # Longitudinal quad strips (no internal faces!)
    for i in range(n - 1):
        r0, r1 = rings[i], rings[i + 1]
        for (a, b, c, d) in [
            (r0[3], r0[2], r1[2], r1[3]),  # top
            (r0[0], r1[0], r1[1], r0[1]),  # bottom
            (r0[0], r0[3], r1[3], r1[0]),  # west (-X)
            (r0[1], r1[1], r1[2], r0[2]),  # east (+X)
        ]:
            f = bm.faces.new([a, b, c, d])
            f.material_index = mat_idx
    # End caps only at start and end
    f_start = bm.faces.new([rings[0][0], rings[0][1], rings[0][2], rings[0][3]])
    f_start.material_index = mat_idx
    f_end = bm.faces.new([rings[-1][3], rings[-1][2], rings[-1][1], rings[-1][0]])
    f_end.material_index = mat_idx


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


def add_cylinder_between_g(
    bm: bmesh.types.BMesh,
    p0_g: tuple,
    p1_g: tuple,
    r0: float,
    r1: float = None,
    segments: int = 8,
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


# ---------------------------------------------------------------------------
# 1. Bluestone Steps (青石条石梯坎), Landings & Side Drainage Gutters (明沟)
# ---------------------------------------------------------------------------

def build_bluestone_steps_and_gutters(pal: dict):
    mats = [
        pal["bluestone"],   # 0: hand-chiseled bluestone treads & flagstones
        pal["ashlar"],      # 1: alternating sandstone/ashlar flagstones
        pal["stone_dark"],  # 2: foundation / gutter cheeks / stepped curbs
        pal["iron"],        # 3: recessed gutter trough (merged with iron, -1 DC)
        pal["iron"],        # 4: slotted cast-iron drain grates
    ]
    bm = bmesh.new()

    # Solid closed foundation base down to Y = -0.55m across entire 24.0m run
    for (z0, z1, y0, y1, is_ramp) in PROFILE_SEGS:
        # Solid structural base under walkway & gutters
        corners = [
            (-CURB_OUTER_X, -0.58, z0),
            ( CURB_OUTER_X, -0.58, z0),
            ( CURB_OUTER_X, -0.58, z1),
            (-CURB_OUTER_X, -0.58, z1),
            (-CURB_OUTER_X, y0 - 0.05, z0),
            ( CURB_OUTER_X, y0 - 0.05, z0),
            ( CURB_OUTER_X, y1 - 0.05, z1),
            (-CURB_OUTER_X, y1 - 0.05, z1),
        ]
        add_quad_prism_g(bm, corners, mat_idx=2)

        if not is_ramp:
            # Coursed bluestone flagstones across 3.60m clear width (X = -1.80..+1.80)
            seg_len = abs(z1 - z0)
            n_rows = max(2, int(round(seg_len / 0.60)))
            dz = (z1 - z0) / n_rows
            for r in range(n_rows):
                rz0 = z0 + r * dz
                rz1 = z0 + (r + 1) * dz
                # Staggered 3-slab or 4-slab running bond across X = -1.80..+1.80
                splits = [-1.80, -0.68, 0.58, 1.80] if (r % 2 == 0) else [-1.80, -0.92, 0.05, 0.96, 1.80]
                for c in range(len(splits) - 1):
                    xa = splits[c] + 0.004
                    xb = splits[c + 1] - 0.004
                    # Subtle organic hand-chiseled variation (±2.5mm)
                    wear = 0.0025 * math.sin(r * 2.1 + c * 1.7)
                    m_idx = 0 if ((r + c) % 3 != 0) else 1
                    add_box_g(bm, xa, xb, y0 - 0.055, y0 + wear, rz0 + 0.002, rz1 - 0.002, mat_idx=m_idx, bevel=0.006)

    # 20 exact hand-chiseled beveled bluestone steps (150mm x 340mm, split 5 + 7 + 8)
    total_steps = 0
    for (fname, fz0, fz1, fy0, fy1, count) in FLIGHTS:
        assert abs((fy1 - fy0) - count * RISER_H) < 1e-6, f"{fname} rise mismatch"
        assert abs((fz0 - fz1) - count * TREAD_D) < 1e-6, f"{fname} run mismatch"
        for s in range(count):
            sz0 = fz0 - s * TREAD_D
            sz1 = sz0 - TREAD_D
            sy_bot = fy0 + s * RISER_H
            sy_top = sy_bot + RISER_H
            # 3 staggered chiseled bluestone bars per tread (错缝条石) with 10mm beveled front bullnose
            splits = [-1.80, -0.62, 0.64, 1.80] if (s % 2 == 0) else [-1.80, -0.96, 0.24, 1.80]
            for c in range(len(splits) - 1):
                xa = splits[c] + 0.003
                xb = splits[c + 1] - 0.003
                # Subtle worn center dip (-3mm near alley center X=0)
                xc = 0.5 * (xa + xb)
                wear = -0.003 * max(0.0, 1.0 - abs(xc) / 1.4) + 0.0015 * math.sin(s * 1.9 + c * 2.3)
                m_idx = 0 if ((s + c) % 4 != 0) else 1
                add_box_g(bm, xa, xb, sy_bot - 0.015, sy_top + wear, sz0 + 0.010, sz1, mat_idx=m_idx, bevel=0.009)
            total_steps += 1
    assert total_steps == 20, f"Expected 20 steps, got {total_steps}"

    # Side 220mm stone drainage gutters (明沟) & low stepped retaining curbs (石坎)
    for side in (-1.0, 1.0):
        gx_in = side * CLEAR_HALF_W       # ±1.80
        gx_out = side * GUTTER_OUTER_X    # ±2.02
        cx_out = side * CURB_OUTER_X      # ±2.20
        for (z0, z1, y0, y1, _is_ramp) in PROFILE_SEGS:
            # Recessed dark gutter trough
            add_sloped_slab_g(bm, min(gx_in, gx_out) + 0.004, max(gx_in, gx_out) - 0.004, z0, z1, y0 - 0.045, y1 - 0.045, 0.14, mat_idx=3)
            # Inner & outer stone gutter cheek lips
            lip_a = gx_in + side * 0.028
            lip_b = gx_out - side * 0.028
            add_sloped_slab_g(bm, min(gx_in, lip_a), max(gx_in, lip_a), z0, z1, y0 + 0.004, y1 + 0.004, 0.156, mat_idx=2)
            add_sloped_slab_g(bm, min(lip_b, gx_out - side * 0.004), max(lip_b, gx_out - side * 0.004), z0, z1, y0 + 0.004, y1 + 0.004, 0.156, mat_idx=2)

            # Low stepped retaining curb (石坎) outside gutter (height +0.24m);
            # open cleanly on West side for Z < WEST_EXIT_Z_START (S1->S2 west exit)
            if side < 0.0 and z1 < WEST_EXIT_Z_START:
                if z0 > WEST_EXIT_Z_START:
                    t_cut = (WEST_EXIT_Z_START - z0) / (z1 - z0)
                    y_cut = y0 + t_cut * (y1 - y0)
                    add_sloped_slab_g(bm, min(gx_out, cx_out + side * 0.005), max(gx_out, cx_out + side * 0.005), z0, WEST_EXIT_Z_START, y0 + 0.24, y_cut + 0.24, 0.34, mat_idx=2)
            else:
                add_sloped_slab_g(bm, min(gx_out, cx_out + side * 0.005), max(gx_out, cx_out + side * 0.005), z0, z1, y0 + 0.24, y1 + 0.24, 0.34, mat_idx=2)

            # Slotted cast-iron drainage grates every 0.32m along gutter
            seg_len = abs(z1 - z0)
            n_grates = max(2, int(round(seg_len / 0.32)))
            for k in range(n_grates):
                t = (k + 0.5) / n_grates
                gz = z0 + t * (z1 - z0)
                gy = y0 + t * (y1 - y0)
                add_box_g(
                    bm,
                    min(gx_in, gx_out) + 0.022,
                    max(gx_in, gx_out) - 0.022,
                    gy - 0.040, gy - 0.008,
                    gz + 0.055, gz - 0.055,
                    mat_idx=4,
                )

    # Flush bluestone threshold apron for S1->S2 west exit (Z in [-26.0, -23.0], Y = 3.00m)
    add_box_g(bm, -WALL_OUTER_X + 0.004, -GUTTER_OUTER_X - 0.004, -0.555, 2.94, WEST_EXIT_Z_START, Z_END + 0.004, mat_idx=2)
    for r in range(5):
        rz0 = WEST_EXIT_Z_START - r * 0.60
        rz1 = rz0 - 0.60
        m_idx = 0 if (r % 2 == 0) else 1
        add_box_g(bm, -WALL_OUTER_X, -CLEAR_HALF_W, 2.94, 3.00, rz0 - 0.004, rz1 + 0.004, mat_idx=m_idx, bevel=0.006)

    return finalize_mesh("Alley_BluestoneStepsAndGutters", bm, mats, uv_scale=0.5)


# ---------------------------------------------------------------------------
# 2. Stepped Ashlar Plinth Walls, Recessed Shopfront Thresholds & Que'er's Ledge
# ---------------------------------------------------------------------------

def build_flanking_walls_and_thresholds(pal: dict):
    """
    Historically grounded 1900s Chongqing stepped ashlar stone plinth walls &
    recessed shopfront thresholds with timber lintels, strictly outside |X| >= 2.20m
    so overhead sky corridor above Z=-2..-14 stays 100% open to the sky!
    """
    mats = [
        pal["ashlar"],       # 0: coursed ashlar stone plinth wall
        pal["stone_dark"],   # 1: stone coping, plinth base & drainage spouts
        pal["bluestone"],    # 2: threshold steps & Que'er's carved sill
        pal["plaster"],      # 3: upper aged shikkui plaster band
        pal["timber_dark"],  # 4: heavy timber lintels, jambs & lattice bars
        pal["timber_dark"],  # 5: recessed shopfront plank doors (merged with timber_dark)
        pal["teal_wood"],    # 6: oxidized teal louvered shutters (Que'er's window)
        pal["warm_glow"],    # 7: #FFDA93 warm emissive transom / window glow
    ]
    bm = bmesh.new()

    # Flanking stepped ashlar plinth walls along West (-X) and East (+X)
    # 8 modular 3.0m bays from Z = -2.0 to -26.0
    n_bays = 8
    bay_len = 3.0
    # Bays where we carve recessed shopfront thresholds (side, bay_idx):
    #   West bay 0 (Z=-2..-5): shopfront threshold
    #   East bay 2 (Z=-8..-11): shopfront threshold
    #   West bay 4 (Z=-14..-17): Que'er's carved window ledge (Y=1.80 -> sill at Y=2.95)
    #   East bay 6 (Z=-20..-23): shopfront threshold
    #   West bay 7 (Z=-23..-26): WIDE OPEN S1->S2 west exit (unobstructed for Y >= 2.8m)
    shop_bays = {(-1, 0), (1, 2), (1, 6)}
    queer_bay = (-1, 4)

    for side in (-1, 1):
        x_face = side * CURB_OUTER_X   # ±2.20
        x_back = side * WALL_OUTER_X   # ±2.75
        xa, xb = min(x_face, x_back), max(x_face, x_back)

        for b in range(n_bays):
            bz0 = Z_START - b * bay_len
            bz1 = bz0 - bay_len
            bz_mid = 0.5 * (bz0 + bz1)
            by_base = alley_y(bz_mid)

            # Keep wall height modest (2.85m above alley_y) -> max Y <= 5.85m, ZERO overhead obstruction!
            wall_top = by_base + 2.85
            plinth_top = by_base + 1.15

            # West bay 7 (Z=-23.0..-26.0): leave wide open for S1->S2 west exit;
            # place clean south-jamb framing pilaster strictly at Z >= -23.00
            if side == -1 and b == 7:
                add_box_g(bm, x_face - side * 0.06, x_face + side * 0.14, -0.55, wall_top + 0.16, bz0 + 0.28, bz0, mat_idx=1)
                continue

            if (side, b) in shop_bays:
                # Recessed shopfront threshold (1.50m clear opening centered in 3.0m bay)
                z_open0 = bz_mid + 0.78
                z_open1 = bz_mid - 0.78
                # Left & right ashlar pier cheeks
                add_box_g(bm, xa, xb, -0.55, wall_top, bz0, z_open0, mat_idx=0)
                add_box_g(bm, xa, xb, -0.55, wall_top, z_open1, bz1, mat_idx=0)
                # Recessed stone threshold step
                add_box_g(bm, xa, xb, by_base - 0.05, by_base + 0.16, z_open0, z_open1, mat_idx=2, bevel=0.008)
                # Heavy timber lintel (木过梁) & vertical jamb posts
                lintel_y0 = by_base + 2.22
                lintel_y1 = by_base + 2.44
                add_box_g(bm, xa - side * 0.03 if side < 0 else xa, xb + side * 0.03 if side > 0 else xb, lintel_y0, lintel_y1, z_open0 + 0.18, z_open1 - 0.18, mat_idx=4)
                add_box_g(bm, x_face, x_face + side * 0.14, by_base + 0.14, lintel_y0, z_open0, z_open0 - 0.12, mat_idx=4)
                add_box_g(bm, x_face, x_face + side * 0.14, by_base + 0.14, lintel_y0, z_open1 + 0.12, z_open1, mat_idx=4)
                # Upper plaster fascia above lintel + stone coping
                add_box_g(bm, xa, xb, lintel_y1, wall_top, z_open0, z_open1, mat_idx=3)
                # Recessed plank timber shopfront door (set back 0.28m into wall)
                x_door = x_face + side * 0.28
                add_box_g(bm, x_door, x_door + side * 0.08, by_base + 0.16, by_base + 1.82, z_open0 - 0.10, z_open1 + 0.10, mat_idx=5)
                # Center door stile & warm glowing transom above door
                add_box_g(bm, x_door - side * 0.02, x_door + side * 0.06, by_base + 0.16, by_base + 1.82, bz_mid + 0.03, bz_mid - 0.03, mat_idx=4)
                add_box_g(bm, x_door, x_door + side * 0.06, by_base + 1.82, lintel_y0, z_open0 - 0.10, z_open1 + 0.10, mat_idx=7)
                # Transom vertical muntins
                for mz in (-0.42, 0.0, 0.42):
                    add_box_g(bm, x_door - side * 0.02, x_door + side * 0.03, by_base + 1.824, lintel_y0 - 0.004, bz_mid + mz + 0.018, bz_mid + mz - 0.018, mat_idx=4)

            elif (side, b) == queer_bay:
                # Mid Window Landing — Que'er's Carved Bluestone Sill & Teal Shuttered Lattice Window
                z_win0 = bz_mid + 0.85
                z_win1 = bz_mid - 0.85
                sill_y = by_base + 1.12  # 1.80 + 1.12 = 2.92m
                win_top = sill_y + 1.32
                # Solid ashlar lower plinth below sill + flanking cheeks
                add_box_g(bm, xa, xb, -0.55, sill_y, bz0, bz1, mat_idx=0)
                add_box_g(bm, xa, xb, sill_y, wall_top, bz0, z_win0, mat_idx=3)
                add_box_g(bm, xa, xb, sill_y, wall_top, z_win1, bz1, mat_idx=3)
                add_box_g(bm, xa, xb, win_top, wall_top, z_win0, z_win1, mat_idx=3)
                # Carved protruding bluestone window sill + twin stone corbels
                add_box_g(bm, x_face + 0.18, x_back, sill_y - 0.08, sill_y + 0.06, z_win0 + 0.14, z_win1 - 0.14, mat_idx=2, bevel=0.010)
                for cz in (z_win0 - 0.12, z_win1 + 0.12):
                    add_box_g(bm, x_face + 0.14, x_face - 0.04, sill_y - 0.24, sill_y - 0.06, cz + 0.08, cz - 0.08, mat_idx=1)
                # Warm glowing recessed window pane + dark timber frame + ice-crackle bars
                x_pane = x_face - 0.20
                add_box_g(bm, x_pane, x_pane - 0.05, sill_y + 0.06, win_top - 0.06, z_win0 - 0.06, z_win1 + 0.06, mat_idx=7)
                # Outer timber frame & diagonal 冰裂纹 lattice bars
                add_box_g(bm, x_face - 0.04, x_pane - 0.02, win_top - 0.09, win_top + 0.06, z_win0 + 0.12, z_win1 - 0.12, mat_idx=4)
                add_beam_between_g(bm, (x_pane + 0.03, sill_y + 0.10, bz_mid), (x_pane + 0.03, win_top - 0.10, bz_mid), 0.03, 0.03, mat_idx=4)
                add_beam_between_g(bm, (x_pane + 0.03, sill_y + 0.55, z_win0 - 0.08), (x_pane + 0.03, sill_y + 0.90, bz_mid), 0.024, 0.024, mat_idx=4)
                add_beam_between_g(bm, (x_pane + 0.03, sill_y + 0.90, bz_mid), (x_pane + 0.03, sill_y + 0.48, z_win1 + 0.08), 0.024, 0.024, mat_idx=4)
                add_beam_between_g(bm, (x_pane + 0.03, sill_y + 0.12, bz_mid + 0.40), (x_pane + 0.03, sill_y + 1.20, bz_mid - 0.35), 0.024, 0.024, mat_idx=4)
                # Open oxidized teal shutters flanking the window
                add_box_g(bm, x_face + 0.04, x_face - 0.04, sill_y + 0.06, win_top - 0.04, z_win0 + 0.42, z_win0 + 0.02, mat_idx=6)
                add_box_g(bm, x_face + 0.04, x_face - 0.04, sill_y + 0.06, win_top - 0.04, z_win1 - 0.02, z_win1 - 0.42, mat_idx=6)
                # R18a: Carved stone window sill corbels + timber lintel cornice + sill ceramic vessel
                for z_cor in (z_win0 - 0.18, z_win1 + 0.18):
                    add_box_g(bm, x_face - 0.14, x_face + 0.04, sill_y - 0.18, sill_y, z_cor - 0.06, z_cor + 0.06, mat_idx=1)
                add_box_g(bm, x_face - 0.12, x_face + 0.05, sill_y, sill_y + 0.07, z_win0 + 0.10, z_win1 - 0.10, mat_idx=1)
                add_box_g(bm, x_face - 0.14, x_face - 0.02, sill_y + 0.07, sill_y + 0.24, bz_mid - 0.07, bz_mid + 0.07, mat_idx=4)

            else:
                # Standard stepped ashlar plinth wall (lower stone plinth + upper aged plaster + coping)
                add_box_g(bm, xa, xb, -0.55, plinth_top, bz0, bz1, mat_idx=0)
                add_box_g(bm, xa, xb, plinth_top, wall_top, bz0, bz1, mat_idx=3)
                # Recessed ashlar course molding at plinth top
                add_box_g(bm, x_face - side * 0.03, x_face + side * 0.06, plinth_top - 0.05, plinth_top + 0.05, bz0, bz1, mat_idx=1)

            # Dressed stone coping cap along wall top
            add_box_g(bm, xa - 0.04, xb + 0.04, wall_top, wall_top + 0.12, bz0, bz1, mat_idx=1, bevel=0.008)

            # Vertical stone pilaster pier at bay boundary
            add_box_g(bm, x_face - side * 0.06, x_face + side * 0.14, -0.565, wall_top + 0.16, bz0 + 0.14, bz0 - 0.14, mat_idx=1)

            # Carved stone drainage spout (石水嘴) emptying into gutter every other bay
            if b % 2 == 1:
                sp_y = by_base + 0.42
                sp_z = bz_mid + 0.85
                add_box_g(bm, x_face - side * 0.16, x_face + side * 0.08, sp_y - 0.045, sp_y + 0.045, sp_z + 0.055, sp_z - 0.055, mat_idx=1)

    return finalize_mesh("Alley_FlankingWallsAndThresholds", bm, mats, uv_scale=0.45)


# ---------------------------------------------------------------------------
# 3. Props: Forged-Iron Wall Lantern Brackets (#FFDA93) & Stone Mooring Rings
# ---------------------------------------------------------------------------

def build_wall_lanterns(pal: dict):
    """6 instanced forged-iron wall lantern brackets with #FFDA93 warm globes."""
    mats = [
        pal["iron"],       # 0: forged-iron backplate, scroll bracket & cap
        pal["brass"],      # 1: brass collar ring & finial
        pal["warm_glow"],  # 2: #FFDA93 warm emissive globe
    ]
    bm = bmesh.new()

    # Local origin at wall mount point, projecting toward +X (scaled/rotated for West vs East wall)
    add_box_g(bm, -0.02, 0.04, -0.20, 0.20, -0.065, 0.065, mat_idx=0)
    add_beam_between_g(bm, (0.02, 0.13, 0.0), (0.38, 0.13, 0.0), 0.030, 0.030, mat_idx=0)
    add_beam_between_g(bm, (0.02, -0.14, 0.0), (0.28, 0.13, 0.0), 0.024, 0.024, mat_idx=0)
    add_cylinder_between_g(bm, (0.36, 0.13, 0.0), (0.36, 0.03, 0.0), 0.014, 0.014, segments=6, mat_idx=1)

    # Hexagonal lantern hood + glowing globe + bottom finial
    lx = 0.36
    add_cylinder_between_g(bm, (lx, -0.05, 0.0), (lx, 0.03, 0.0), 0.150, 0.055, segments=6, mat_idx=0, smooth=False)
    add_cylinder_between_g(bm, (lx, -0.30, 0.0), (lx, -0.05, 0.0), 0.090, 0.122, segments=6, mat_idx=2, smooth=False)
    add_cylinder_between_g(bm, (lx, -0.33, 0.0), (lx, -0.29, 0.0), 0.105, 0.105, segments=6, mat_idx=1, smooth=False)
    add_cylinder_between_g(bm, (lx, -0.39, 0.0), (lx, -0.33, 0.0), 0.018, 0.065, segments=6, mat_idx=0, smooth=False)

    lantern_mesh = build_mesh_data("AlleyWallLantern_Shared", bm, mats, uv_scale=1.5)
    placements = [
        (-1, -4.0), (1, -6.2), (-1, -11.4), (1, -14.2), (-1, -20.0), (1, -23.6),
    ]
    objs = []
    for idx, (side, lz) in enumerate(placements):
        # R18a: Clamp lamp mount height <= 3.68m so lantern finial stays strictly < 4.20m (S1 26.6 deg sky LOS)
        ly = min(alley_y(lz) + 1.85, 3.68)
        obj = bpy.data.objects.new(f"AlleyWallLantern_{idx+1:02d}", lantern_mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = to_bl(side * CURB_OUTER_X, ly, lz)
        # Local lantern projects +X; on East wall (side=+1) rotate 180 deg around Blender Z (Godot Y)
        obj.rotation_euler = (0.0, 0.0, 0.0 if side < 0 else math.pi)
        obj.scale = (1.0, 1.0, 1.0)
        objs.append(obj)
    return objs


def build_mooring_rings(pal: dict):
    """Instanced carved stone tie-blocks with wrought-iron mooring rings (拴马环)."""
    mats = [
        pal["stone_dark"],  # 0: carved stone boss block
        pal["iron"],        # 1: wrought-iron staple & ring
    ]
    bm = bmesh.new()
    # Boss block at local origin, projecting toward +X
    add_box_g(bm, -0.04, 0.06, -0.09, 0.09, -0.09, 0.09, mat_idx=0)
    add_box_g(bm, 0.04, 0.11, -0.02, 0.02, -0.02, 0.02, mat_idx=1)
    # 8-segment octagonal wrought-iron ring hanging down from staple
    r_ring = 0.065
    cx, cy = 0.10, -0.055
    for k in range(8):
        a0 = k * (math.tau / 8.0)
        a1 = (k + 1) * (math.tau / 8.0)
        cx_k = cx + (0.004 if k % 2 == 0 else -0.004)
        p0 = (cx_k, cy + math.cos(a0) * r_ring, math.sin(a0) * r_ring)
        p1 = (cx_k, cy + math.cos(a1) * r_ring, math.sin(a1) * r_ring)
        add_beam_between_g(bm, p0, p1, 0.014, 0.014, mat_idx=1)

    ring_mesh = build_mesh_data("StoneMooringRing_Shared", bm, mats, uv_scale=2.0)
    placements = [(-1, -3.2), (1, -9.2), (-1, -13.6), (1, -19.2), (-1, -21.8)]
    objs = []
    for idx, (side, rz) in enumerate(placements):
        ry = alley_y(rz) + 0.72
        obj = bpy.data.objects.new(f"StoneMooringRing_{idx+1:02d}", ring_mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = to_bl(side * CURB_OUTER_X, ry, rz)
        obj.rotation_euler = (0.0, 0.0, 0.0 if side < 0 else math.pi)
        obj.scale = (1.0, 1.0, 1.0)
        objs.append(obj)
    return objs


def build_alley_ironwork(pal: dict):
    """R18a: Forged-iron wall-mounted stair handrails at |X| = 2.08m (zero walkway encroachment)."""
    mats = [pal["iron"], pal["brass"]]
    bm = bmesh.new()
    for side in (-1, 1):
        xr = side * 2.08
        xw = side * CURB_OUTER_X
        for z0, z1 in ((-4.2, -11.0), (-12.4, -19.2), (-20.4, -24.8)):
            y0 = alley_y(z0) + 0.96
            y1 = alley_y(z1) + 0.96
            add_beam_between_g(bm, (xr, y0, z0), (xr, y1, z1), 0.032, 0.032, mat_idx=0)
            for zb in (z0 - 0.4, 0.5 * (z0 + z1), z1 + 0.4):
                yb = alley_y(zb) + 0.96
                add_beam_between_g(bm, (xw - side * 0.02, yb - 0.06, zb), (xr, yb, zb), 0.024, 0.024, mat_idx=0)
                add_box_g(bm, xw - side * 0.035, xw - side * 0.005, yb - 0.11, yb - 0.01, zb - 0.04, zb + 0.04, mat_idx=1)
    return finalize_mesh("Alley_ForgedIronHandrails", bm, mats, uv_scale=1.5)


# ---------------------------------------------------------------------------
# 4. Smooth Colliders (-colonly)
# ---------------------------------------------------------------------------

def build_smooth_colliders(pal: dict):
    """
    Godot -colonly collision-only meshes:
      1. AlleyWalkwayRamp-colonly : continuous flat + 23.81 deg smooth ramp walkway
      2. AlleyWestWall-colonly    : smooth west curb & wall barrier
      3. AlleyEastWall-colonly    : smooth east curb & wall barrier
    """
    mat_col = [pal["stone_dark"]]  # reuse existing material to stay <= 12 PBR materials
    col_objs = []

    # 1. Continuous smooth watertight walkway + ramp slab (X = -2.02 .. +2.02,
    #    monotonic <= 0.15m delta per 0.5m, exact Y=0 @ Z=-2, Y=0.75 @ Z=-8, Y=3.0 @ Z=-26)
    bm_walk = bmesh.new()
    add_continuous_strip_g(bm_walk, -GUTTER_OUTER_X, GUTTER_OUTER_X, COLLIDER_WALK_PTS, thickness=0.30, y_offset=0.0, mat_idx=0)
    # Flush west-exit threshold apron (Z in [-26.0, -23.0], X in [-2.75, -2.025], Y=2.70..3.00)
    add_box_g(bm_walk, -WALL_OUTER_X, -GUTTER_OUTER_X - 0.005, 2.70, 3.00, WEST_EXIT_Z_START, Z_END, mat_idx=0)
    col_objs.append(finalize_mesh("AlleyWalkwayRamp-colonly", bm_walk, mat_col, uv_scale=0.5))

    # 2. West curb/wall barrier: stops cleanly at Z = -23.00 so S1->S2 west exit
    #    Z in [-26.2, -23.0] is wide open and unobstructed for Y >= 2.8m
    west_wall_pts = [pt for pt in COLLIDER_WALK_PTS if pt[0] >= WEST_EXIT_Z_START]
    if west_wall_pts[-1][0] > WEST_EXIT_Z_START:
        west_wall_pts.append((WEST_EXIT_Z_START, 3.000))
    bm_west = bmesh.new()
    add_continuous_strip_g(bm_west, -WALL_OUTER_X, -GUTTER_OUTER_X, west_wall_pts, thickness=3.50, y_offset=3.20, mat_idx=0)
    col_objs.append(finalize_mesh("AlleyWestWall-colonly", bm_west, mat_col, uv_scale=0.5))

    # 3. East curb/wall barrier (full length Z = -2.0 .. -26.0, watertight strip)
    bm_east = bmesh.new()
    add_continuous_strip_g(bm_east, GUTTER_OUTER_X, WALL_OUTER_X, COLLIDER_WALK_PTS, thickness=3.50, y_offset=3.20, mat_idx=0)
    col_objs.append(finalize_mesh("AlleyEastWall-colonly", bm_east, mat_col, uv_scale=0.5))

    return col_objs


# ---------------------------------------------------------------------------
# 5. Verification & GLB Binary Inspection
# ---------------------------------------------------------------------------

def verify_exported_glb(glb_path: str):
    assert os.path.exists(glb_path), f"GLB not found: {glb_path}"
    size_bytes = os.path.getsize(glb_path)
    assert size_bytes < MAX_GLB_BYTES, f"GLB size {size_bytes} exceeds 1.6 MB!"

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
    assert len(mats) <= MAX_MATERIALS, f"Material count {len(mats)} exceeds {MAX_MATERIALS}!"

    collider_bounds = {}
    for node in nodes:
        name = node.get("name", "")
        if name.endswith("-colonly"):
            prim = meshes[node["mesh"]]["primitives"][0]
            pos = accessors[prim["attributes"]["POSITION"]]
            collider_bounds[name] = (pos["min"], pos["max"])

    assert "AlleyWalkwayRamp-colonly" in collider_bounds
    wmin, wmax = collider_bounds["AlleyWalkwayRamp-colonly"]
    assert abs(wmax[2] - (-2.0)) < 1e-4, f"Start Z mismatch: {wmax[2]}"
    assert abs(wmin[2] - (-26.0)) < 1e-4, f"End Z mismatch: {wmin[2]}"
    assert abs(wmax[1] - 3.0) < 1e-4, f"End Y mismatch: {wmax[1]}"
    assert abs(wmin[1] - (-0.30)) < 1e-4, f"Start slab bottom Y mismatch: {wmin[1]}"
    return size_bytes, len(mats), collider_bounds


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def main():
    clear_scene()
    pal = create_palette()

    # Verify exact S1 coordinate contract before building
    assert abs(alley_y(-2.0) - 0.00) < 1e-6
    assert abs(alley_y(-8.0) - 0.75) < 1e-6
    assert abs(alley_y(-26.0) - 3.00) < 1e-6

    visual_objs = []
    visual_objs.append(build_bluestone_steps_and_gutters(pal))
    visual_objs.append(build_flanking_walls_and_thresholds(pal))
    visual_objs.extend(build_wall_lanterns(pal))
    visual_objs.extend(build_mooring_rings(pal))
    visual_objs.append(build_alley_ironwork(pal))
    col_objs = build_smooth_colliders(pal)

    # Round 5 Draw-Call Batching: merge all visual meshes into a single static
    # SteppedAlleyKit_Visual object (<= 12 draw calls, 1 per material) while
    # keeping all 3 -colonly collider objects separate.
    bpy.context.view_layer.update()
    for o in visual_objs:
        if o.data.users > 1:
            o.data = o.data.copy()

    bpy.ops.object.select_all(action="DESELECT")
    for o in visual_objs:
        o.select_set(True)
    main_vis = visual_objs[0]
    bpy.context.view_layer.objects.active = main_vis
    bpy.ops.object.join()

    main_vis.name = "SteppedAlleyKit_Visual"
    main_vis.data.name = "SteppedAlleyKit_Visual"
    bpy.ops.object.select_all(action="DESELECT")
    main_vis.select_set(True)
    bpy.context.view_layer.objects.active = main_vis
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    for m in list(bpy.data.meshes):
        if m.users == 0:
            bpy.data.meshes.remove(m)

    all_objs = [main_vis] + col_objs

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
            print(f"  [Mesh] {o.name:32s} | verts={v:5d} | tris={t:5d}")

    os.makedirs(os.path.dirname(OUTPUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    size_bytes, mat_count, collider_bounds = verify_exported_glb(OUTPUT_GLB)
    size_kb = size_bytes / 1024.0
    size_mb = size_kb / 1024.0

    print("=" * 72)
    print(f"EXPORTED   : {OUTPUT_GLB}")
    print(f"SIZE       : {size_bytes} bytes ({size_kb:.1f} KB / {size_mb:.3f} MB) [PASS < 1.6 MB]")
    print(f"TRIANGLES  : scene_total={total_tris} | unique_mesh={unique_tris} | total_verts={total_verts}")
    print(f"MATERIALS  : {mat_count} (<= 12 PASS) | OBJECTS: {len(all_objs)} ({len(seen_meshes)} unique meshes)")
    print(f"KEY ELEV   : Z=-2.0 -> Y={alley_y(-2.0):.3f}m | Z=-8.0 -> Y={alley_y(-8.0):.3f}m | Z=-26.0 -> Y={alley_y(-26.0):.3f}m")
    print(f"RAMP ANGLE : {RAMP_ANGLE_DEG:.2f} deg (20 risers @ 150mm x 340mm = +3.000m climb)")
    for cname, (bmin, bmax) in sorted(collider_bounds.items()):
        print(f"COLLIDER   : {cname:26s} | min={bmin} max={bmax}")
    print("=" * 72)


if __name__ == "__main__":
    main()
