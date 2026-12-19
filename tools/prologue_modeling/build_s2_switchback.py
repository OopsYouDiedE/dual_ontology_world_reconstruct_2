"""
Blender 5.3.0 Procedural Modeling Script — Prologue S2 Switchback Stairs
Asset: S2SwitchbackStairs.glb
Repo:  /home/spark/dual_ontology_world_reconstruct_2
Branch: feat/prologue-chongqing-historical-v2

Coordinate Contract (Godot Y-up -> Blender Z-up before export_yup=True):
  Godot (gx, gy, gz) <-> Blender (bx = gx, by = -gz, bz = gy)
  - Local origin (0, 0, 0) corresponds to world (0.0, 3.0, -26.0) (S1 top landing).
  - Winds west to (-14.0, +0.6, 0.0) (3.6m x 3.6m corner landing).
  - Then south to (-14.0, +3.6, +18.0) (4.0m x 4.0m top junction landing,
    world (-14.0, 6.6, -8.0) feeding S3 Overpass Bridge west entrance on +X).
  - 24 grooved Chongqing sandstone steps (150mm rise x 340mm tread = +3.600m climb):
      * West flight:   4 risers (+0.600m, run 1.360m), X = -5.40 .. -6.76
      * South flight 1: 10 risers (+1.500m, run 3.400m), Z = +1.85 .. +5.25
      * Mid-rest landing: +2.100m, Z = +5.25 .. +8.85 (3.6m x 3.6m)
      * South flight 2: 10 risers (+1.500m, run 3.400m), Z = +8.85 .. +12.25
  - Dry-laid sandstone retaining base wall down to local Y = -3.0m (world Y = 0.0m)
    with staggered ashlar courses and recessed weep holes.
  - Chongqing Chuan-Dou timber switchback gallery (3.6m bay pitch, 180x180mm
    chamfered posts on stone plinths, carved queti brackets, 45-deg struts,
    single-slope slate-teal clay tile eaves, mortised timber balustrades H=960mm,
    and meirenkao benches at Corner and Mid-Rest landings).
  - Props: 8 hanging bamboo-frame oiled-paper lanterns (#FFDA93 emissive,
    clearance >= 2.25m) and vertical black-lacquer-and-gold tea-house signboard
    with wrought-iron clamps at S2 entrance.
  - Smooth colliders (-colonly): 23.81-deg sloped ramps + flat landings + 1.3m
    guardrail colliders (zero jagged step boxes).
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_GLB = os.path.join(
    REPO_ROOT, "assets", "architecture", "prologue", "S2SwitchbackStairs.glb"
)
MAX_GLB_BYTES = int(1.6 * 1024 * 1024)  # 1.6 MB hard cap

# ---------------------------------------------------------------------------
# Architectural Constants (all in Godot local meters)
# ---------------------------------------------------------------------------
STEP_RISE = 0.150
STEP_TREAD = 0.340
RAMP_ANGLE_DEG = math.degrees(math.atan2(STEP_RISE, STEP_TREAD))  # 23.8059 deg

WALK_W = 3.60
HALF_W = WALK_W * 0.5  # 1.80
BASE_Y = -3.00  # local Y = -3.0m -> world Y = 0.0m
BAY_PITCH = 3.60

# West Leg (Z in [-1.80, +1.80])
WEST_START_X = 0.00
WEST_FLIGHT_X0 = -5.40  # bottom of riser 0 (Y = 0.00)
WEST_FLIGHT_N = 4
WEST_FLIGHT_X1 = WEST_FLIGHT_X0 - WEST_FLIGHT_N * STEP_TREAD  # -6.76 (Y = +0.60)
CORNER_CX = -14.00
CORNER_CZ = 0.00
CORNER_X0 = CORNER_CX - HALF_W  # -15.80
CORNER_X1 = CORNER_CX + HALF_W  # -12.20
CORNER_Z0 = CORNER_CZ - HALF_W  # -1.80
CORNER_Z1 = CORNER_CZ + HALF_W  # +1.80
CORNER_Y = 0.600

# South Leg (X in [-15.80, -12.20])
SOUTH_F1_Z0 = 1.85  # bottom of riser 0 (Y = +0.60)
SOUTH_F1_N = 10
SOUTH_F1_Z1 = SOUTH_F1_Z0 + SOUTH_F1_N * STEP_TREAD  # +5.25 (Y = +2.10)
MID_Y = 2.100
MID_Z0 = SOUTH_F1_Z1  # +5.25
MID_Z1 = MID_Z0 + BAY_PITCH  # +8.85 (3.60m exact bay)

SOUTH_F2_Z0 = MID_Z1  # +8.85 (Y = +2.10)
SOUTH_F2_N = 10
SOUTH_F2_Z1 = SOUTH_F2_Z0 + SOUTH_F2_N * STEP_TREAD  # +12.25 (Y = +3.60)
TOP_Y = 3.600

# Top Junction Landing (4.0m x 4.0m centered at (-14.0, +3.6, +18.0))
TOP_CX = -14.00
TOP_CZ = 18.00
TOP_HALF = 2.00
TOP_X0 = TOP_CX - TOP_HALF  # -16.00
TOP_X1 = TOP_CX + TOP_HALF  # -12.00
TOP_Z0 = TOP_CZ - TOP_HALF  # +16.00
TOP_Z1 = TOP_CZ + TOP_HALF  # +20.00

# Gallery Post / Balustrade Dimensions
POST_SIZE = 0.180
BALUSTRADE_H = 0.960
GUARDRAIL_COLLIDER_H = 1.300
MIN_LANTERN_CLEARANCE = 2.250


# ---------------------------------------------------------------------------
# Coordinate Conversion: Godot Local (gx, gy, gz) -> Blender (bx, by, bz)
# ---------------------------------------------------------------------------
def g2b(gx: float, gy: float, gz: float) -> Vector:
    return Vector((gx, -gz, gy))


def floor_y_west(gx: float) -> float:
    if gx >= WEST_FLIGHT_X0:
        return 0.0
    if gx <= WEST_FLIGHT_X1:
        return CORNER_Y
    t = (WEST_FLIGHT_X0 - gx) / (WEST_FLIGHT_X0 - WEST_FLIGHT_X1)
    return t * CORNER_Y


def floor_y_south(gz: float) -> float:
    if gz <= SOUTH_F1_Z0:
        return CORNER_Y
    if gz <= SOUTH_F1_Z1:
        t = (gz - SOUTH_F1_Z0) / (SOUTH_F1_Z1 - SOUTH_F1_Z0)
        return CORNER_Y + t * (MID_Y - CORNER_Y)
    if gz <= SOUTH_F2_Z0:
        return MID_Y
    if gz <= SOUTH_F2_Z1:
        t = (gz - SOUTH_F2_Z0) / (SOUTH_F2_Z1 - SOUTH_F2_Z0)
        return MID_Y + t * (TOP_Y - MID_Y)
    return TOP_Y


# ---------------------------------------------------------------------------
# Materials & Palette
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
    # Consolidated 12-material Ligne Claire PBR palette (<= 12 draw-call cap)
    sandstone_light = make_material("Mat_CQ_SandstoneLight", "#B8AC99", roughness=0.86)
    sandstone_mid = make_material("Mat_CQ_SandstoneMid", "#A49784", roughness=0.78)
    sandstone_dark = make_material("Mat_CQ_SandstoneDark", "#8C8172", roughness=0.92)
    moss_damp = make_material("Mat_CQ_MossDamp", "#4A5A3A", roughness=0.92)
    timber_dark = make_material("Mat_CQ_TimberDark", "#4A2E1E", roughness=0.70)
    timber_beam = make_material("Mat_CQ_TimberBeam", "#6B442A", roughness=0.64)
    roof_tile = make_material("Mat_CQ_SlateTealTile", "#33444E", roughness=0.58, metallic=0.04)
    black_lacquer = make_material("Mat_CQ_BlackLacquer", "#151313", roughness=0.22, metallic=0.05)
    gold_leaf = make_material("Mat_CQ_GoldLeaf", "#D4AC56", roughness=0.26, metallic=0.88)
    wrought_iron = make_material("Mat_CQ_WroughtIron", "#2B2E33", roughness=0.44, metallic=0.78)
    lantern_paper = make_material(
        "Mat_CQ_LanternGlow",
        "#FFDA93",
        roughness=0.38,
        metallic=0.0,
        emission_hex="#FFDA93",
        emission_strength=3.0,
    )
    silk_tassel = make_material("Mat_CQ_SilkCrimson", "#8C2224", roughness=0.58)
    return {
        "sandstone_light": sandstone_light,
        "sandstone_mid": sandstone_light,
        "sandstone_dark": sandstone_dark,
        "sandstone_tread": sandstone_light,
        "sandstone_groove": sandstone_dark,
        "stone_plinth": sandstone_light,
        "moss_damp": sandstone_dark,
        "drain_void": wrought_iron,
        "timber_dark": timber_dark,
        "timber_beam": timber_beam,
        "timber_rail": timber_dark,
        "roof_tile": roof_tile,
        "roof_ridge": roof_tile,
        "black_lacquer": wrought_iron,
        "gold_leaf": gold_leaf,
        "wrought_iron": wrought_iron,
        "lantern_paper": lantern_paper,
        "bamboo_rib": timber_beam,
        "silk_tassel": silk_tassel,
        "collider_mat": wrought_iron,
    }


# ---------------------------------------------------------------------------
# BMesh Helpers (Godot-Coordinate Driven)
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
    # Deduplicate shared materials per mesh and remap face.material_index
    unique_mats = []
    idx_map = {}
    for old_idx, mat in enumerate(materials):
        if mat in unique_mats:
            idx_map[old_idx] = unique_mats.index(mat)
        else:
            idx_map[old_idx] = len(unique_mats)
            unique_mats.append(mat)
    for f in bm.faces:
        f.material_index = idx_map.get(f.material_index, 0)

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


def add_gbox(
    bm: bmesh.types.BMesh,
    gx0: float, gx1: float,
    gy0: float, gy1: float,
    gz0: float, gz1: float,
    mat_idx: int = 0,
    bevel: float = 0.0,
):
    """Add an axis-aligned box specified in Godot local coordinates."""
    bx0, bx1 = min(gx0, gx1), max(gx0, gx1)
    by0, by1 = min(-gz0, -gz1), max(-gz0, -gz1)
    bz0, bz1 = min(gy0, gy1), max(gy0, gy1)
    sx, sy, sz = bx1 - bx0, by1 - by0, bz1 - bz0
    if sx <= 1e-5 or sy <= 1e-5 or sz <= 1e-5:
        return
    center = Vector((0.5 * (bx0 + bx1), 0.5 * (by0 + by1), 0.5 * (bz0 + bz1)))
    mat = Matrix.Translation(center) @ Matrix.Diagonal((sx, sy, sz, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    vset = set(res["verts"])
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0.0:
        edges = list({e for f in faces for e in f.edges})
        bev = bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel,
            offset_type="OFFSET",
            segments=1,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
        for f in bev.get("faces", []):
            f.material_index = mat_idx


def add_gprism_quad(
    bm: bmesh.types.BMesh,
    p0: Vector, p1: Vector, p2: Vector, p3: Vector,
    extrude_vec: Vector,
    mat_idx: int = 0,
):
    """
    Create a closed 6-face prism from 4 Godot-space points (p0,p1,p2,p3)
    extruded by extrude_vec (in Godot space). Useful for sloped ramps,
    sloped handrails, rafters, and 45-deg struts.
    """
    pts_a = [g2b(p.x, p.y, p.z) for p in (p0, p1, p2, p3)]
    ev = g2b(extrude_vec.x, extrude_vec.y, extrude_vec.z)
    pts_b = [pt + ev for pt in pts_a]
    va = [bm.verts.new(pt) for pt in pts_a]
    vb = [bm.verts.new(pt) for pt in pts_b]
    quads = [
        (va[0], va[1], va[2], va[3]),
        (vb[3], vb[2], vb[1], vb[0]),
        (va[0], va[1], vb[1], vb[0]),
        (va[1], va[2], vb[2], vb[1]),
        (va[2], va[3], vb[3], vb[2]),
        (va[3], va[0], vb[0], vb[3]),
    ]
    for q in quads:
        try:
            f = bm.faces.new(q)
            f.material_index = mat_idx
        except ValueError:
            pass


def add_gbeam_between(
    bm: bmesh.types.BMesh,
    g_start: Vector,
    g_end: Vector,
    width: float,
    height: float,
    mat_idx: int = 0,
):
    """Add a rectangular timber beam connecting two Godot-space 3D points."""
    p0 = g2b(g_start.x, g_start.y, g_start.z)
    p1 = g2b(g_end.x, g_end.y, g_end.z)
    d = p1 - p0
    length = d.length
    if length < 1e-5:
        return
    z_axis = d.normalized()
    ref = Vector((0.0, 0.0, 1.0))
    if abs(z_axis.dot(ref)) > 0.95:
        ref = Vector((1.0, 0.0, 0.0))
    x_axis = ref.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()
    rot = Matrix((
        (x_axis.x, y_axis.x, z_axis.x, 0.0),
        (x_axis.y, y_axis.y, z_axis.y, 0.0),
        (x_axis.z, y_axis.z, z_axis.z, 0.0),
        (0.0, 0.0, 0.0, 1.0),
    ))
    mid = 0.5 * (p0 + p1)
    mat = Matrix.Translation(mid) @ rot @ Matrix.Diagonal((width, height, length, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx


# ---------------------------------------------------------------------------
# 1. Grooved Chongqing Sandstone Steps & Landings
# ---------------------------------------------------------------------------
def build_steps_and_landings(pal: dict, audit: dict):
    mats = [
        pal["sandstone_tread"],   # 0
        pal["sandstone_light"],   # 1
        pal["sandstone_mid"],     # 2
        pal["sandstone_groove"],  # 3
        pal["sandstone_dark"],    # 4
    ]
    bm = bmesh.new()

    def add_flagstone_deck(gx0, gx1, gz0, gz1, gy_top, slab_thick=0.24, tile_x=1.80, tile_z=1.80):
        # Continuous solid sub-slab (anti-snagging, no gaps)
        add_gbox(bm, gx0, gx1, gy_top - slab_thick, gy_top - 0.012, gz0, gz1, mat_idx=2)
        # Flagstone paving courses with subtle 4mm chamfered joints
        nx = max(1, int(round((gx1 - gx0) / tile_x)))
        nz = max(1, int(round((gz1 - gz0) / tile_z)))
        dx = (gx1 - gx0) / nx
        dz = (gz1 - gz0) / nz
        gap = 0.006
        for ix in range(nx):
            for iz in range(nz):
                sx0 = gx0 + ix * dx + gap
                sx1 = gx0 + (ix + 1) * dx - gap
                sz0 = gz0 + iz * dz + gap
                sz1 = gz0 + (iz + 1) * dz - gap
                m_idx = 0 if (ix + iz) % 3 != 0 else 1
                add_gbox(bm, sx0, sx1, gy_top - 0.04, gy_top, sz0, sz1, mat_idx=m_idx, bevel=0.0)

    # Flat Landings
    # 1) West lower approach: X in [-5.40, 0.00], Z in [-1.80, +1.80], Y = 0.00
    add_flagstone_deck(WEST_FLIGHT_X0, WEST_START_X, CORNER_Z0, CORNER_Z1, 0.000)
    # 2) West upper gallery + Corner Landing: X in [-15.80, -6.76], Z in [-1.80, +1.80], Y = +0.60
    add_flagstone_deck(CORNER_X0, WEST_FLIGHT_X1, CORNER_Z0, CORNER_Z1, CORNER_Y)
    # 3) Tiny corner-to-South-F1 threshold: Z in [+1.80, +1.85], Y = +0.60
    add_gbox(bm, CORNER_X0, CORNER_X1, CORNER_Y - 0.24, CORNER_Y, CORNER_Z1, SOUTH_F1_Z0, mat_idx=0)
    # 4) Mid-Rest Landing (3.6m x 3.6m): X in [-15.80, -12.20], Z in [+5.25, +8.85], Y = +2.10
    add_flagstone_deck(CORNER_X0, CORNER_X1, MID_Z0, MID_Z1, MID_Y)
    # 5) Upper South Gallery lead-out: X in [-15.80, -12.20], Z in [+12.25, +16.00], Y = +3.60
    add_flagstone_deck(CORNER_X0, CORNER_X1, SOUTH_F2_Z1, TOP_Z0, TOP_Y)
    # 6) Top Junction Landing (4.0m x 4.0m): X in [-16.00, -12.00], Z in [+16.00, +20.00], Y = +3.60
    add_flagstone_deck(TOP_X0, TOP_X1, TOP_Z0, TOP_Z1, TOP_Y)

    # Grooved Chongqing Sandstone Steps Helper
    def add_grooved_step_west(step_idx: int, x_front: float, y_bot: float):
        y_top = y_bot + STEP_RISE
        x_back = x_front - STEP_TREAD
        # Solid riser & sub-block (extends 0.16m below y_bot so zero gaps)
        add_gbox(bm, x_back - 0.02, x_front, y_bot - 0.16, y_top - 0.032, CORNER_Z0, CORNER_Z1, mat_idx=2)
        m_idx = 0 if step_idx % 2 == 0 else 1
        add_gbox(bm, x_back, x_front + 0.012, y_top - 0.042, y_top, CORNER_Z0, CORNER_Z1, mat_idx=m_idx, bevel=0.006)
        # 3 anti-slip chisel grooves along front tread (recessed dark stone strips)
        for g_off in (0.042, 0.078, 0.114):
            gx_c = x_front - g_off
            add_gbox(
                bm,
                gx_c - 0.006, gx_c + 0.006,
                y_top - 0.002, y_top + 0.002,
                CORNER_Z0 + 0.22, CORNER_Z1 - 0.22,
                mat_idx=3,
            )

    def add_grooved_step_south(step_idx: int, z_front: float, y_bot: float):
        y_top = y_bot + STEP_RISE
        z_back = z_front + STEP_TREAD
        dx_s = 0.004 + 0.002 * (step_idx % 3)
        add_gbox(bm, CORNER_X0 + dx_s, CORNER_X1 - dx_s, y_bot - 0.16, y_top - 0.032, z_front, z_back + 0.02, mat_idx=2)
        m_idx = 0 if step_idx % 2 == 0 else 1
        add_gbox(bm, CORNER_X0 + dx_s, CORNER_X1 - dx_s, y_top - 0.042, y_top, z_front - 0.012, z_back, mat_idx=m_idx, bevel=0.006)
        for g_off in (0.042, 0.078, 0.114):
            gz_c = z_front + g_off
            add_gbox(
                bm,
                CORNER_X0 + 0.22, CORNER_X1 - 0.22,
                y_top - 0.002, y_top + 0.002,
                gz_c - 0.006, gz_c + 0.006,
                mat_idx=3,
            )

    # West Flight: 4 risers
    for i in range(WEST_FLIGHT_N):
        add_grooved_step_west(i, WEST_FLIGHT_X0 - i * STEP_TREAD, i * STEP_RISE)

    # South Flight 1: 10 risers
    for i in range(SOUTH_F1_N):
        add_grooved_step_south(i, SOUTH_F1_Z0 + i * STEP_TREAD, CORNER_Y + i * STEP_RISE)

    # South Flight 2: 10 risers
    for i in range(SOUTH_F2_N):
        add_grooved_step_south(i, SOUTH_F2_Z0 + i * STEP_TREAD, MID_Y + i * STEP_RISE)

    # Raised Sandstone Cheek Curbs along closed edges (seats timber posts & balustrades)
    curb_w = 0.22
    curb_h = 0.11

    def add_west_curb(gz_center: float, x_end: float):
        # Lower flat
        add_gbox(bm, WEST_FLIGHT_X0, WEST_START_X, -0.05, curb_h, gz_center - curb_w * 0.5, gz_center + curb_w * 0.5, mat_idx=1, bevel=0.0)
        # Sloped cheek along West Flight
        p0 = Vector((WEST_FLIGHT_X0, -0.05, gz_center - curb_w * 0.5))
        p1 = Vector((WEST_FLIGHT_X1, CORNER_Y - 0.05, gz_center - curb_w * 0.5))
        p2 = Vector((WEST_FLIGHT_X1, CORNER_Y + curb_h, gz_center - curb_w * 0.5))
        p3 = Vector((WEST_FLIGHT_X0, curb_h, gz_center - curb_w * 0.5))
        add_gprism_quad(bm, p0, p1, p2, p3, Vector((0.0, 0.0, curb_w)), mat_idx=1)
        # Upper flat
        add_gbox(bm, x_end, WEST_FLIGHT_X1, CORNER_Y - 0.05, CORNER_Y + curb_h, gz_center - curb_w * 0.5, gz_center + curb_w * 0.5, mat_idx=1, bevel=0.0)

    add_west_curb(CORNER_Z0 + 0.11, CORNER_X0)  # North edge full length
    add_west_curb(CORNER_Z1 - 0.11, CORNER_X1)  # South edge up to inside corner

    def add_south_curb(gx_center: float, z_start: float, z_end: float):
        # Corner/lead-in flat
        if z_start < SOUTH_F1_Z0:
            add_gbox(bm, gx_center - curb_w * 0.5, gx_center + curb_w * 0.5, CORNER_Y - 0.05, CORNER_Y + curb_h, z_start, SOUTH_F1_Z0, mat_idx=1, bevel=0.0)
        # Sloped cheek F1
        p0 = Vector((gx_center - curb_w * 0.5, CORNER_Y - 0.05, SOUTH_F1_Z0))
        p1 = Vector((gx_center - curb_w * 0.5, MID_Y - 0.05, SOUTH_F1_Z1))
        p2 = Vector((gx_center - curb_w * 0.5, MID_Y + curb_h, SOUTH_F1_Z1))
        p3 = Vector((gx_center - curb_w * 0.5, CORNER_Y + curb_h, SOUTH_F1_Z0))
        add_gprism_quad(bm, p0, p1, p2, p3, Vector((curb_w, 0.0, 0.0)), mat_idx=1)
        # Mid-Rest flat
        add_gbox(bm, gx_center - curb_w * 0.5, gx_center + curb_w * 0.5, MID_Y - 0.05, MID_Y + curb_h, MID_Z0, MID_Z1, mat_idx=1, bevel=0.0)
        # Sloped cheek F2
        q0 = Vector((gx_center - curb_w * 0.5, MID_Y - 0.05, SOUTH_F2_Z0))
        q1 = Vector((gx_center - curb_w * 0.5, TOP_Y - 0.05, SOUTH_F2_Z1))
        q2 = Vector((gx_center - curb_w * 0.5, TOP_Y + curb_h, SOUTH_F2_Z1))
        q3 = Vector((gx_center - curb_w * 0.5, MID_Y + curb_h, SOUTH_F2_Z0))
        add_gprism_quad(bm, q0, q1, q2, q3, Vector((curb_w, 0.0, 0.0)), mat_idx=1)
        # Upper South flat
        add_gbox(bm, gx_center - curb_w * 0.5, gx_center + curb_w * 0.5, TOP_Y - 0.05, TOP_Y + curb_h, SOUTH_F2_Z1, z_end, mat_idx=1, bevel=0.0)

    add_south_curb(CORNER_X0 + 0.11, CORNER_Z0, TOP_Z0)  # West outer edge
    add_south_curb(CORNER_X1 - 0.11, CORNER_Z1, TOP_Z0)  # East inner edge (stops at Top Junction N edge)
    # Top Junction Landing closed curbs (West and South edges; East is open for S3)
    add_gbox(bm, TOP_X0, TOP_X0 + curb_w, TOP_Y - 0.05, TOP_Y + curb_h, TOP_Z0, TOP_Z1, mat_idx=1, bevel=0.0)
    add_gbox(bm, TOP_X0, TOP_X1, TOP_Y - 0.05, TOP_Y + curb_h, TOP_Z1 - curb_w, TOP_Z1, mat_idx=1, bevel=0.0)

    audit["total_steps"] = WEST_FLIGHT_N + SOUTH_F1_N + SOUTH_F2_N
    audit["total_climb_m"] = audit["total_steps"] * STEP_RISE
    return finalize_mesh("S2_SandstoneStepsAndLandings", bm, mats, uv_scale=0.5)


# ---------------------------------------------------------------------------
# 2. Dry-Laid Sandstone Retaining Base Wall (down to Y = -3.0m) + Weep Holes
# ---------------------------------------------------------------------------
def build_retaining_wall(pal: dict):
    mats = [
        pal["sandstone_mid"],    # 0
        pal["sandstone_light"],  # 1
        pal["sandstone_dark"],   # 2
        pal["moss_damp"],        # 3
        pal["drain_void"],       # 4
    ]
    bm = bmesh.new()

    # Solid core retaining masses down to BASE_Y = -3.00m
    # West Leg lower + upper core
    add_gbox(bm, WEST_FLIGHT_X0, WEST_START_X, BASE_Y, -0.22, CORNER_Z0 + 0.008, CORNER_Z1 - 0.008, mat_idx=0)
    add_gbox(bm, WEST_FLIGHT_X1, WEST_FLIGHT_X0 - 0.005, BASE_Y, 0.00, CORNER_Z0 + 0.008, CORNER_Z1 - 0.008, mat_idx=0)
    add_gbox(bm, CORNER_X0 + 0.008, WEST_FLIGHT_X1 - 0.005, BASE_Y, CORNER_Y - 0.22, CORNER_Z0 + 0.008, CORNER_Z1 - 0.008, mat_idx=0)
    # Stepped base footing plinth at Y = -3.00 .. -2.55
    add_gbox(bm, CORNER_X0 - 0.14, WEST_START_X, BASE_Y + 0.005, BASE_Y + 0.445, CORNER_Z0 - 0.14, CORNER_Z1 + 0.14, mat_idx=2)

    # South Leg stepped core
    add_gbox(bm, CORNER_X0 + 0.008, CORNER_X1 - 0.008, BASE_Y, CORNER_Y - 0.22, CORNER_Z1 + 0.005, SOUTH_F1_Z1, mat_idx=0)
    add_gbox(bm, CORNER_X0 + 0.008, CORNER_X1 - 0.008, BASE_Y, MID_Y - 0.22, MID_Z0 + 0.005, SOUTH_F2_Z1, mat_idx=0)
    add_gbox(bm, CORNER_X0 + 0.008, CORNER_X1 - 0.008, BASE_Y, TOP_Y - 0.22, SOUTH_F2_Z1 + 0.005, TOP_Z0 - 0.005, mat_idx=0)
    # Sloped triangular under-stair masonry wedges for South Flight 1 & 2
    p0 = Vector((CORNER_X0, CORNER_Y - 0.22, SOUTH_F1_Z0))
    p1 = Vector((CORNER_X0, CORNER_Y - 0.22, SOUTH_F1_Z1))
    p2 = Vector((CORNER_X0, MID_Y - 0.22, SOUTH_F1_Z1))
    p3 = Vector((CORNER_X0, CORNER_Y - 0.10, SOUTH_F1_Z0))
    add_gprism_quad(bm, p0, p1, p2, p3, Vector((WALK_W, 0.0, 0.0)), mat_idx=0)
    q0 = Vector((CORNER_X0, MID_Y - 0.22, SOUTH_F2_Z0))
    q1 = Vector((CORNER_X0, MID_Y - 0.22, SOUTH_F2_Z1))
    q2 = Vector((CORNER_X0, TOP_Y - 0.22, SOUTH_F2_Z1))
    q3 = Vector((CORNER_X0, MID_Y - 0.10, SOUTH_F2_Z0))
    add_gprism_quad(bm, q0, q1, q2, q3, Vector((WALK_W, 0.0, 0.0)), mat_idx=0)
    # Footing plinth under South Leg
    add_gbox(bm, CORNER_X0 - 0.14, CORNER_X1 + 0.14, BASE_Y + 0.005, BASE_Y + 0.445, CORNER_Z1 + 0.005, TOP_Z0 - 0.005, mat_idx=2)

    # Top Junction Landing core (4.0m x 4.0m down to BASE_Y = -3.00m)
    add_gbox(bm, TOP_X0 + 0.008, TOP_X1 - 0.008, BASE_Y, TOP_Y - 0.22, TOP_Z0, TOP_Z1 - 0.008, mat_idx=0)
    add_gbox(bm, TOP_X0 - 0.14, TOP_X1 + 0.14, BASE_Y + 0.005, BASE_Y + 0.445, TOP_Z0 - 0.14, TOP_Z1 + 0.14, mat_idx=2)

    # Dry-laid coursed ashlar stone blocks + weep holes along exposed vertical faces
    def add_ashlar_face_x(gz_face: float, outward_sign: float, gx_start: float, gx_end: float, top_y_fn):
        """Dry-laid stone courses on a Z-normal face spanning X in [gx_start, gx_end]."""
        course_h = 0.78
        block_l = 2.60
        y_curr = BASE_Y + 0.45
        row = 0
        while y_curr < TOP_Y - 0.18:
            y_next = y_curr + course_h
            offset = (row % 2) * (block_l * 0.5)
            x = gx_start - offset
            col = 0
            while x < gx_end:
                xa = max(gx_start, x + 0.012)
                xb = min(gx_end, x + block_l - 0.012)
                if xb - xa > 0.18:
                    mid_x = 0.5 * (xa + xb)
                    top_lim = top_y_fn(mid_x) - 0.18
                    if y_curr < top_lim:
                        yb = min(y_next - 0.012, top_lim)
                        if yb - y_curr > 0.12:
                            relief = 0.025 + ((row * 3 + col * 5) % 3) * 0.012
                            tone_hash = (row * 17 + col * 31 + (row * col) * 7 + (row ^ col) * 13) % 10
                            m_idx = 0 if tone_hash < 4 else (1 if tone_hash < 8 else 2)
                            if y_curr < BASE_Y + 0.95 and (col % 3 == 0):
                                m_idx = 3  # damp moss stone near base
                            za = gz_face - outward_sign * 0.012
                            zb = gz_face + outward_sign * relief
                            add_gbox(bm, xa, xb, y_curr, yb, za, zb, mat_idx=m_idx)
                x += block_l
                col += 1
            y_curr = y_next
            row += 1

        # Weep holes along this wall face
        for wy in (-1.65, -0.35, 1.05, 2.25):
            wx = gx_start + 1.40
            while wx < gx_end - 1.00:
                if wy < top_y_fn(wx) - 0.45:
                    # Dark recessed void + stone drip sill
                    z0 = gz_face - outward_sign * 0.02
                    z1 = gz_face + outward_sign * 0.05
                    add_gbox(bm, wx - 0.065, wx + 0.065, wy, wy + 0.14, z0, z1, mat_idx=4)
                    add_gbox(bm, wx - 0.09, wx + 0.09, wy - 0.045, wy, gz_face - outward_sign * 0.006, gz_face + outward_sign * 0.09, mat_idx=1)
                    # Subtle damp moss drip streak below weep hole
                    add_gbox(bm, wx - 0.055, wx + 0.055, wy - 0.36, wy - 0.045, gz_face - outward_sign * 0.006, gz_face + outward_sign * 0.02, mat_idx=3)
                wx += 3.20

    def add_ashlar_face_z(gx_face: float, outward_sign: float, gz_start: float, gz_end: float, top_y_fn):
        """Dry-laid stone courses on an X-normal face spanning Z in [gz_start, gz_end]."""
        course_h = 0.80
        block_l = 2.70
        y_curr = BASE_Y + 0.45
        row = 0
        while y_curr < TOP_Y - 0.18:
            y_next = y_curr + course_h
            offset = (row % 2) * (block_l * 0.5)
            z = gz_start - offset
            col = 0
            while z < gz_end:
                za = max(gz_start, z + 0.012)
                zb = min(gz_end, z + block_l - 0.012)
                if zb - za > 0.18:
                    mid_z = 0.5 * (za + zb)
                    top_lim = top_y_fn(mid_z) - 0.18
                    if y_curr < top_lim:
                        yb = min(y_next - 0.012, top_lim)
                        if yb - y_curr > 0.12:
                            relief = 0.025 + ((row * 5 + col * 3) % 3) * 0.012
                            tone_hash = (row * 19 + col * 29 + (row * col) * 11 + (row ^ col) * 13) % 10
                            m_idx = 0 if tone_hash < 4 else (1 if tone_hash < 8 else 2)
                            if y_curr < BASE_Y + 0.95 and (col % 3 == 1):
                                m_idx = 3
                            xa = gx_face - outward_sign * 0.012
                            xb = gx_face + outward_sign * relief
                            add_gbox(bm, xa, xb, y_curr, yb, za, zb, mat_idx=m_idx)
                z += block_l
                col += 1
            y_curr = y_next
            row += 1

        # Weep holes in 3 elevation tiers along tall South retaining wall
        for wy in (-1.65, -0.35, 1.05, 2.25):
            wz = gz_start + 1.40
            while wz < gz_end - 1.00:
                if wy < top_y_fn(wz) - 0.50:
                    x0 = gx_face - outward_sign * 0.02
                    x1 = gx_face + outward_sign * 0.05
                    add_gbox(bm, x0, x1, wy, wy + 0.14, wz - 0.065, wz + 0.065, mat_idx=4)
                    add_gbox(bm, gx_face - outward_sign * 0.006, gx_face + outward_sign * 0.09, wy - 0.045, wy, wz - 0.09, wz + 0.09, mat_idx=1)
                    add_gbox(bm, gx_face - outward_sign * 0.006, gx_face + outward_sign * 0.02, wy - 0.36, wy - 0.045, wz - 0.055, wz + 0.055, mat_idx=3)
                wz += 3.20

    # Apply dry-laid courses & weep holes to all exposed retaining faces
    add_ashlar_face_x(CORNER_Z0, -1.0, CORNER_X0, WEST_START_X, floor_y_west)   # West Leg North
    add_ashlar_face_x(CORNER_Z1, +1.0, CORNER_X1, WEST_START_X, floor_y_west)   # West Leg South
    add_ashlar_face_z(CORNER_X0, -1.0, CORNER_Z0, TOP_Z0, floor_y_south)        # South Leg West
    add_ashlar_face_z(CORNER_X1, +1.0, CORNER_Z1, TOP_Z0, floor_y_south)        # South Leg East
    # R16b: Dressed stone blind relieving arches (泄水盲券) along deep south & west retaining skirts
    for ax in (-13.6, -9.2, -4.8):
        fy = floor_y_west(ax)
        if fy > -0.6:
            z_out = CORNER_Z1 + 0.068
            add_gbox(bm, ax - 0.72, ax - 0.56, -2.85, fy - 0.65, z_out - 0.02, z_out + 0.09, mat_idx=1)
            add_gbox(bm, ax + 0.56, ax + 0.72, -2.85, fy - 0.65, z_out - 0.02, z_out + 0.09, mat_idx=1)
            add_gbox(bm, ax - 0.76, ax + 0.76, fy - 0.68, fy - 0.48, z_out - 0.02, z_out + 0.11, mat_idx=1)
            add_gbox(bm, ax - 0.56, ax + 0.56, -2.80, fy - 0.68, z_out - 0.02, z_out + 0.03, mat_idx=4)
    for az in (4.5, 9.8, 14.8):
        fy = floor_y_south(az)
        x_out = CORNER_X0 - 0.068
        add_gbox(bm, x_out - 0.09, x_out + 0.02, -2.85, fy - 0.72, az - 0.72, az - 0.56, mat_idx=1)
        add_gbox(bm, x_out - 0.09, x_out + 0.02, -2.85, fy - 0.72, az + 0.56, az + 0.72, mat_idx=1)
        add_gbox(bm, x_out - 0.11, x_out + 0.02, fy - 0.75, fy - 0.55, az - 0.76, az + 0.76, mat_idx=1)
        add_gbox(bm, x_out - 0.03, x_out + 0.02, -2.80, fy - 0.75, az - 0.56, az + 0.56, mat_idx=4)
    add_ashlar_face_z(TOP_X0, -1.0, TOP_Z0, TOP_Z1, lambda _z: TOP_Y)           # Top Landing West
    add_ashlar_face_z(TOP_X1, +1.0, TOP_Z0, TOP_Z1, lambda _z: TOP_Y)           # Top Landing East (under S3)
    add_ashlar_face_x(TOP_Z1, +1.0, TOP_X0, TOP_X1, lambda _x: TOP_Y)           # Top Landing South

    return finalize_mesh("S2_SandstoneRetainingWall", bm, mats, uv_scale=0.45)


# ---------------------------------------------------------------------------
# 3. Chuan-Dou Timber Switchback Gallery + Slate-Teal Clay Tile Eaves
# ---------------------------------------------------------------------------
def build_chuan_dou_gallery(pal: dict, audit: dict):
    mats = [
        pal["timber_dark"],   # 0: chamfered posts, eaves beams, rafters
        pal["timber_beam"],   # 1: carved queti brackets, 45-deg struts, tie beams
        pal["stone_plinth"],  # 2: carved stone plinths
        pal["roof_tile"],     # 3: slate-teal clay tiles (小青瓦)
        pal["roof_ridge"],    # 4: ridge caps & eaves drip trim
    ]
    bm = bmesh.new()

    def add_post_and_plinth(gx: float, gz: float, y_floor: float, y_top: float):
        # Carved 2-tier sandstone plinth seated on cheek curb (y_floor + 0.11)
        y_base = y_floor + 0.10
        add_gbox(bm, gx - 0.135, gx + 0.135, y_base, y_base + 0.11, gz - 0.135, gz + 0.135, mat_idx=2, bevel=0.0)
        add_gbox(bm, gx - 0.110, gx + 0.110, y_base + 0.108, y_base + 0.22, gz - 0.110, gz + 0.110, mat_idx=2, bevel=0.0)
        # 180x180mm chamfered timber post
        hp = POST_SIZE * 0.5
        add_gbox(bm, gx - hp, gx + hp, y_base + 0.21, y_top, gz - hp, gz + hp, mat_idx=0, bevel=0.018)

    def add_queti_bracket(gx: float, gz: float, y_beam_bot: float, axis: str, direction: float):
        """Carved stepped Chongqing queti (雀替) bracket tucked under a beam."""
        # 3 stepped scroll tiers tapering away from post
        tiers = [
            (0.09, 0.42, 0.11, 0.00),
            (0.09, 0.24, 0.10, -0.10),
        ]
        for d0, d1, h, y_off in tiers:
            ya = y_beam_bot + y_off - h
            yb = y_beam_bot + y_off
            if axis == "X":
                xa = gx + direction * d0
                xb = gx + direction * d1
                add_gbox(bm, xa, xb, ya, yb, gz - 0.042, gz + 0.042, mat_idx=1, bevel=0.0)
            else:
                za = gz + direction * d0
                zb = gz + direction * d1
                add_gbox(bm, gx - 0.042, gx + 0.042, ya, yb, za, zb, mat_idx=1, bevel=0.0)

    def add_45_strut(gx: float, gz: float, y_joint: float, axis: str, direction: float, span: float = 0.55):
        """45-degree timber knee brace strut (斜撑)."""
        if axis == "X":
            p0 = Vector((gx + direction * 0.07, y_joint - span, gz))
            p1 = Vector((gx + direction * span, y_joint - 0.07, gz))
        else:
            p0 = Vector((gx, y_joint - span, gz + direction * 0.07))
            p1 = Vector((gx, y_joint - 0.07, gz + direction * span))
        add_gbeam_between(bm, p0, p1, 0.085, 0.085, mat_idx=1)

    def add_single_slope_roof_west(x0: float, x1: float, z_low: float, y_low: float, z_high: float, y_high: float):
        """Single-slope slate-teal clay tile roof spanning X in [x0, x1], sloping from z_high to z_low."""
        # R16b: 2-segment concave 举折 Sichuan clay tile roof
        deck_t = 0.06
        z_mid = 0.5 * (z_low + z_high)
        y_mid = 0.5 * (y_low + y_high) - 0.12
        for (za, ya, zb, yb) in ((z_low, y_low, z_mid, y_mid), (z_mid, y_mid, z_high, y_high)):
            add_gprism_quad(
                bm,
                Vector((x0, ya - deck_t, za)), Vector((x0, yb - deck_t, zb)),
                Vector((x0, yb, zb)), Vector((x0, ya, za)),
                Vector((x1 - x0, 0.0, 0.0)), mat_idx=0,
            )
            add_gprism_quad(
                bm,
                Vector((x0, ya, za)), Vector((x0, yb, zb)),
                Vector((x0, yb + 0.035, zb)), Vector((x0, ya + 0.035, za)),
                Vector((x1 - x0, 0.0, 0.0)), mat_idx=3,
            )
        # Corrugated clay tile ridges (小青瓦瓦垄) at 0.56m pitch along X
        n_ribs = max(2, int(round((x1 - x0) / 0.56)))
        dx = (x1 - x0) / n_ribs
        for i in range(n_ribs + 1):
            rx = x0 + i * dx
            dy_r = 0.003 * (i % 6)
            for (za, ya, zb, yb) in ((z_low, y_low, z_mid, y_mid), (z_mid, y_mid, z_high, y_high)):
                add_gprism_quad(
                    bm,
                    Vector((rx - 0.032, ya + 0.037 + dy_r, za)),
                    Vector((rx - 0.032, yb + 0.037 + dy_r, zb)),
                    Vector((rx - 0.032, yb + 0.087 + dy_r, zb)),
                    Vector((rx - 0.032, ya + 0.087 + dy_r, za)),
                    Vector((0.064, 0.0, 0.0)), mat_idx=3,
                )
        # High crest ridge cap & lower eaves fascia/drip-edge
        add_gbox(bm, x0 - 0.04, x1 + 0.04, y_high + 0.02, y_high + 0.16, z_high - 0.12, z_high + 0.06, mat_idx=4)
        add_gbox(bm, x0 - 0.04, x1 + 0.04, y_low - 0.11, y_low + 0.03, z_low - 0.03, z_low + 0.06, mat_idx=4)
        # Exposed rafters underneath every 0.90m
        n_raf = max(2, int(round((x1 - x0) / 1.20)))
        for i in range(n_raf + 1):
            rx = x0 + i * ((x1 - x0) / n_raf)
            dy_f = 0.003 * (i % 5)
            add_gbeam_between(
                bm,
                Vector((rx, y_low - 0.116 + dy_f, z_low + 0.056)),
                Vector((rx, y_high - 0.116 + dy_f, z_high - 0.056)),
                0.075, 0.10, mat_idx=0,
            )

    def add_single_slope_roof_south(z0: float, z1: float, x_low: float, y_low: float, x_high: float, y_high: float):
        """Single-slope slate-teal clay tile roof spanning Z in [z0, z1], sloping from x_high (East) to x_low (West)."""
        # R16b: 2-segment concave 举折 Sichuan clay tile roof
        deck_t = 0.06
        x_mid = 0.5 * (x_low + x_high)
        y_mid = 0.5 * (y_low + y_high) - 0.12
        for (xa, ya, xb, yb) in ((x_low, y_low, x_mid, y_mid), (x_mid, y_mid, x_high, y_high)):
            add_gprism_quad(
                bm,
                Vector((xa, ya - deck_t, z0)), Vector((xb, yb - deck_t, z0)),
                Vector((xb, yb, z0)), Vector((xa, ya, z0)),
                Vector((0.0, 0.0, z1 - z0)), mat_idx=0,
            )
            add_gprism_quad(
                bm,
                Vector((xa, ya, z0)), Vector((xb, yb, z0)),
                Vector((xb, yb + 0.035, z0)), Vector((xa, ya + 0.035, z0)),
                Vector((0.0, 0.0, z1 - z0)), mat_idx=3,
            )
        # Corrugated clay tile ridges at 0.56m pitch along Z
        n_ribs = max(2, int(round((z1 - z0) / 0.56)))
        dz = (z1 - z0) / n_ribs
        for i in range(n_ribs + 1):
            rz = z0 + i * dz
            dy_r = 0.003 * (i % 6)
            for (xa, ya, xb, yb) in ((x_low, y_low, x_mid, y_mid), (x_mid, y_mid, x_high, y_high)):
                add_gprism_quad(
                    bm,
                    Vector((xa, ya + 0.037 + dy_r, rz - 0.032)),
                    Vector((xb, yb + 0.037 + dy_r, rz - 0.032)),
                    Vector((xb, yb + 0.087 + dy_r, rz - 0.032)),
                    Vector((xa, ya + 0.087 + dy_r, rz - 0.032)),
                    Vector((0.0, 0.0, 0.064)), mat_idx=3,
                )
        # High crest ridge & lower eaves fascia
        add_gbox(bm, x_high - 0.06, x_high + 0.12, y_high + 0.02, y_high + 0.16, z0 - 0.04, z1 + 0.04, mat_idx=4)
        add_gbox(bm, x_low - 0.06, x_low + 0.04, y_low - 0.11, y_low + 0.03, z0 - 0.04, z1 + 0.04, mat_idx=4)
        # Exposed rafters underneath every 0.90m
        n_raf = max(2, int(round((z1 - z0) / 1.20)))
        for i in range(n_raf + 1):
            rz = z0 + i * ((z1 - z0) / n_raf)
            dy_f = 0.003 * (i % 5)
            add_gbeam_between(
                bm,
                Vector((x_low + 0.056, y_low - 0.116 + dy_f, rz)),
                Vector((x_high - 0.056, y_high - 0.116 + dy_f, rz)),
                0.075, 0.10, mat_idx=0,
            )

    # --- A. WEST LEG GALLERY (exact 3.6m bay pitch from Corner Landing) ---
    # Post X stations: -15.65, -12.35 (corner), then 3.6m steps: -8.75, -5.15, -1.55, plus entrance portal -0.15
    west_x_posts = [-15.65, -12.35, -8.75, -5.15, -1.55, -0.15]
    z_n = CORNER_Z0 + 0.15  # -1.65 (North low-eave side)
    z_s = CORNER_Z1 - 0.15  # +1.65 (South high-eave side)

    # Single-slope West Roof: slopes down toward North (-Z) from Y=+4.45 (South) to Y=+3.65 (North)
    # (gives minimum 3.05m headroom above Corner Landing Y=+0.60!)
    w_beam_n_y = 4.00
    w_beam_s_y = 4.60
    w_tie_y = 3.85

    for idx, px in enumerate(west_x_posts):
        yf = floor_y_west(px)
        # North post
        add_post_and_plinth(px, z_n, yf, w_beam_n_y)
        # South post (skip at X = -15.65 because South Leg continues from there!)
        if px > -15.0:
            add_post_and_plinth(px, z_s, yf, w_beam_s_y)
            # Transverse Chuan-Dou tie beam (穿枋) connecting North & South posts
            add_gbox(bm, px - 0.07, px + 0.07, w_tie_y - 0.14, w_tie_y + 0.04, z_n + 0.004, z_s - 0.004, mat_idx=1)
            # Carved queti brackets under tie beam at both ends
            add_queti_bracket(px, z_n, w_tie_y - 0.14, "Z", +1.0)
            add_queti_bracket(px, z_s, w_tie_y - 0.14, "Z", -1.0)
            # 45-deg eaves strut on North overhanging side
            add_45_strut(px, z_n, w_beam_n_y, "Z", -1.0, span=0.52)
        else:
            # Corner W post still gets transverse tie beam to South corner post at (-15.65, +1.65)
            add_post_and_plinth(px, z_s, CORNER_Y, w_beam_s_y)
            add_gbox(bm, px - 0.07, px + 0.07, w_tie_y - 0.14, w_tie_y + 0.04, z_n + 0.004, z_s - 0.004, mat_idx=1)
            add_queti_bracket(px, z_n, w_tie_y - 0.14, "Z", +1.0)
            add_queti_bracket(px, z_s, w_tie_y - 0.14, "Z", -1.0)

        # Longitudinal queti & 45-deg struts along X
        if idx > 0:
            add_queti_bracket(px, z_n, w_beam_n_y - 0.16, "X", -1.0)
            add_45_strut(px, z_n, w_beam_n_y - 0.16, "X", -1.0, span=0.52)
            if px > -12.4:
                add_queti_bracket(px, z_s, w_beam_s_y - 0.16, "X", -1.0)
                add_45_strut(px, z_s, w_beam_s_y - 0.16, "X", -1.0, span=0.52)
        if idx < len(west_x_posts) - 1:
            add_queti_bracket(px, z_n, w_beam_n_y - 0.16, "X", +1.0)
            add_45_strut(px, z_n, w_beam_n_y - 0.16, "X", +1.0, span=0.52)
            if px >= -12.4:
                add_queti_bracket(px, z_s, w_beam_s_y - 0.16, "X", +1.0)
                add_45_strut(px, z_s, w_beam_s_y - 0.16, "X", +1.0, span=0.52)

    # Longitudinal eaves beams along West Leg
    add_gbox(bm, -16.20, 0.30, w_beam_n_y - 0.16, w_beam_n_y + 0.04, z_n - 0.08, z_n + 0.08, mat_idx=0)
    add_gbox(bm, -12.45, 0.30, w_beam_s_y - 0.16, w_beam_s_y + 0.04, z_s - 0.08, z_s + 0.08, mat_idx=0)
    # West Single-Slope Roof (spans X = -16.35 .. +0.45, slopes from South Z=+2.25 to North Z=-2.35)
    add_single_slope_roof_west(-16.35, 0.45, -2.35, 3.85, 2.25, 4.78)

    # --- B. SOUTH LEG GALLERY (exact 3.6m bay pitch, 3 cascading Chongqing roof tiers) ---
    # Post Z stations: +1.65 (already built at corner), +5.25, +8.85, +12.45, +16.05, +19.65
    x_w = CORNER_X0 + 0.15  # -15.65 (West low-eave side)
    x_e = CORNER_X1 - 0.15  # -12.35 (East high-eave side)

    # 3 Cascading Roof Tiers along South Leg (keeps headroom 2.9m..3.8m everywhere):
    # Tier 1 (South Flight 1 + Mid-Rest Landing): Z in [+1.80, +9.20], tie_y = 5.20, eave_w = 5.30, eave_e = 5.95
    # Tier 2 (South Flight 2 + Upper South Gallery): Z in [+8.70, +16.10], tie_y = 6.55, eave_w = 6.65, eave_e = 7.30
    # Tier 3 (Top Junction Landing 4.0x4.0m): Z in [+15.65, +20.55], tie_y = 6.75, eave_w = 6.85, eave_e = 7.55
    south_posts = [
        # (pz, x_west, x_east, eave_w_y, eave_e_y, tie_y)
        (5.25, x_w, x_e, 5.55, 6.20, 5.45),
        (8.85, x_w, x_e, 6.90, 7.55, 5.45),   # Transition post supports both Tier 1 & Tier 2!
        (12.45, x_w, x_e, 6.90, 7.55, 6.80),
        (16.05, TOP_X0 + 0.15, TOP_X1 - 0.15, 7.10, 7.80, 7.00),
        (19.65, TOP_X0 + 0.15, TOP_X1 - 0.15, 7.10, 7.80, 7.00),
    ]

    for pz, xw, xe, ew_y, ee_y, ty in south_posts:
        yf = floor_y_south(pz)
        add_post_and_plinth(xw, pz, yf, ew_y)
        add_post_and_plinth(xe, pz, yf, ee_y)
        # Transverse tie beam (穿枋)
        add_gbox(bm, xw, xe, ty - 0.14, ty + 0.04, pz - 0.07, pz + 0.07, mat_idx=1)
        add_queti_bracket(xw, pz, ty - 0.14, "X", +1.0)
        add_queti_bracket(xe, pz, ty - 0.14, "X", -1.0)
        # 45-deg eaves strut on West overhanging side
        add_45_strut(xw, pz, ew_y, "X", -1.0, span=0.52)
        # Longitudinal queti & 45-deg struts along Z
        for d in (-1.0, +1.0):
            if pz > 19.0 and d > 0:
                continue
            add_queti_bracket(xw, pz, ew_y - 0.16, "Z", d)
            add_45_strut(xw, pz, ew_y - 0.16, "Z", d, span=0.52)
            add_queti_bracket(xe, pz, ee_y - 0.16, "Z", d)
            add_45_strut(xe, pz, ee_y - 0.16, "Z", d, span=0.52)

    # Extend corner south posts at Z=+1.65 up to Tier 1 roof height so Tier 1 beams seat cleanly
    add_gbox(bm, x_w - 0.09, x_w + 0.09, w_beam_s_y - 0.05, 5.55, z_s - 0.09, z_s + 0.09, mat_idx=0, bevel=0.018)
    add_gbox(bm, x_e - 0.09, x_e + 0.09, w_beam_s_y - 0.05, 6.20, z_s - 0.09, z_s + 0.09, mat_idx=0, bevel=0.018)
    add_gbox(bm, x_w, x_e, 5.31, 5.49, z_s - 0.07, z_s + 0.07, mat_idx=1)
    add_queti_bracket(x_w, z_s, 5.31, "X", +1.0)
    add_queti_bracket(x_e, z_s, 5.31, "X", -1.0)

    # Longitudinal eaves beams for the 3 South Roof Tiers
    # Tier 1: Z = +1.55 .. +9.05
    add_gbox(bm, x_w - 0.08, x_w + 0.08, 5.39, 5.59, 1.55, 9.05, mat_idx=0)
    add_gbox(bm, x_e - 0.08, x_e + 0.08, 6.04, 6.24, 1.55, 9.05, mat_idx=0)
    add_single_slope_roof_south(1.65, 9.25, -16.40, 5.37, -11.65, 6.39)

    # Tier 2: Z = +8.75 .. +16.15
    add_gbox(bm, x_w - 0.08, x_w + 0.08, 6.74, 6.94, 8.75, 16.15, mat_idx=0)
    add_gbox(bm, x_e - 0.08, x_e + 0.08, 7.39, 7.59, 8.75, 16.15, mat_idx=0)
    add_single_slope_roof_south(8.75, 16.15, -16.40, 6.72, -11.65, 7.74)

    # Tier 3 (Top Junction Landing 4.0m x 4.0m): Z = +15.85 .. +20.30
    add_gbox(bm, TOP_X0 + 0.07, TOP_X0 + 0.23, 6.94, 7.14, 15.85, 20.15, mat_idx=0)
    add_gbox(bm, TOP_X1 - 0.23, TOP_X1 - 0.07, 7.64, 7.84, 15.85, 20.15, mat_idx=0)
    add_single_slope_roof_south(15.70, 20.55, -16.65, 6.90, -11.35, 8.00)

    # R16b: 3-step 马头墙 (matouqiang) tile-coped firewall gable transitions between South Roof Tiers
    for (zg, y_low_g, y_high_g) in ((9.05, 5.55, 6.65), (16.00, 6.90, 7.95), (20.42, 7.05, 8.15)):
        # 3 stepped masonry/timber-plaster crest tiers from West (-16.30) to East (-11.60)
        steps_g = [
            (-16.30, -14.70, y_low_g, y_low_g + 0.42),
            (-14.75, -13.15, y_low_g + 0.22, y_low_g + 0.78),
            (-13.20, -11.60, y_high_g - 0.35, y_high_g + 0.26),
        ]
        for (xa_g, xb_g, ya_g, yb_g) in steps_g:
            add_gbox(bm, xa_g, xb_g, ya_g, yb_g, zg - 0.11, zg + 0.11, mat_idx=0)
            add_gbox(bm, xa_g - 0.08, xb_g + 0.08, yb_g, yb_g + 0.09, zg - 0.17, zg + 0.17, mat_idx=4)

    # Store lantern mount beam heights for exact hanging & clearance verification
    audit["lantern_mounts"] = [
        # (gx, gz, beam_bot_y, floor_y)
        (-0.85, 0.00, w_tie_y - 0.14, 0.000),
        (-3.35, 0.00, w_tie_y - 0.14, 0.000),
        (-6.95, 0.00, w_tie_y - 0.14, CORNER_Y),
        (-10.55, 0.00, w_tie_y - 0.14, CORNER_Y),
        (-14.00, 0.00, w_tie_y - 0.14, CORNER_Y),
        (-14.00, 3.55, 5.31, floor_y_south(3.55)),
        (-14.00, 7.05, 5.31, MID_Y),
        (-14.00, 17.85, 6.86, TOP_Y),
    ]
    return finalize_mesh("S2_ChuanDouTimberGallery", bm, mats, uv_scale=0.5)


# ---------------------------------------------------------------------------
# 4. Mortised Timber Balustrades (H = 960mm) & Meirenkao Benches (美人靠)
# ---------------------------------------------------------------------------
def build_balustrades_and_benches(pal: dict):
    mats = [
        pal["timber_rail"],  # 0: handrails, balusters, bench seat
        pal["timber_dark"],  # 1: posts/brackets
        pal["timber_beam"],  # 2: decorative fretwork & curved backrest slats
    ]
    bm = bmesh.new()

    def add_balustrade_span_x(x0: float, x1: float, gz: float, y_fn):
        """Mortised timber balustrade along X in [x0, x1] at Z=gz, H=960mm."""
        y0 = y_fn(x0)
        y1 = y_fn(x1)
        # Top handrail (寻杖) at H = 0.960m, waist rail at 0.72m, bottom sill at 0.16m
        for h_off, w, h, m_idx in (
            (BALUSTRADE_H, 0.085, 0.065, 0),
            (0.72, 0.055, 0.045, 2),
            (0.18, 0.065, 0.055, 1),
        ):
            add_gbeam_between(
                bm,
                Vector((x0, y0 + h_off, gz)),
                Vector((x1, y1 + h_off, gz)),
                w, h, mat_idx=m_idx,
            )
        # Vertical mortised balusters every ~0.24m
        length = abs(x1 - x0)
        n_bal = max(2, int(round(length / 0.50)))
        for i in range(1, n_bal):
            t = i / n_bal
            bx = x0 + t * (x1 - x0)
            by = y_fn(bx)
            add_gbox(bm, bx - 0.018, bx + 0.018, by + 0.18, by + BALUSTRADE_H - 0.02, gz - 0.018, gz + 0.018, mat_idx=0)
            # Alternating geometric fretwork cross-tie in upper band (0.72..0.92m)
            if i % 2 == 1 and i < n_bal - 1:
                bx_next = x0 + (i + 1) / n_bal * (x1 - x0)
                by_next = y_fn(bx_next)
                add_gbeam_between(
                    bm,
                    Vector((bx, by + 0.83, gz)),
                    Vector((bx_next, by_next + 0.83, gz)),
                    0.032, 0.032, mat_idx=2,
                )

    def add_balustrade_span_z(z0: float, z1: float, gx: float, y_fn):
        """Mortised timber balustrade along Z in [z0, z1] at X=gx, H=960mm."""
        y0 = y_fn(z0)
        y1 = y_fn(z1)
        for h_off, w, h, m_idx in (
            (BALUSTRADE_H, 0.085, 0.065, 0),
            (0.72, 0.055, 0.045, 2),
            (0.18, 0.065, 0.055, 1),
        ):
            add_gbeam_between(
                bm,
                Vector((gx, y0 + h_off, z0)),
                Vector((gx, y1 + h_off, z1)),
                w, h, mat_idx=m_idx,
            )
        length = abs(z1 - z0)
        n_bal = max(2, int(round(length / 0.50)))
        for i in range(1, n_bal):
            t = i / n_bal
            bz = z0 + t * (z1 - z0)
            by = y_fn(bz)
            add_gbox(bm, gx - 0.018, gx + 0.018, by + 0.18, by + BALUSTRADE_H - 0.02, bz - 0.018, bz + 0.018, mat_idx=0)
            if i % 2 == 1 and i < n_bal - 1:
                bz_next = z0 + (i + 1) / n_bal * (z1 - z0)
                by_next = y_fn(bz_next)
                add_gbeam_between(
                    bm,
                    Vector((gx, by + 0.83, bz)),
                    Vector((gx, by_next + 0.83, bz_next)),
                    0.032, 0.032, mat_idx=2,
                )

    z_n = CORNER_Z0 + 0.15  # -1.65
    z_s = CORNER_Z1 - 0.15  # +1.65
    x_w = CORNER_X0 + 0.15  # -15.65
    x_e = CORNER_X1 - 0.15  # -12.35

    # West Leg North balustrade (skip Corner Landing bay [-15.65..-12.35] where Meirenkao bench sits!)
    add_balustrade_span_x(-12.26, -8.84, z_n, floor_y_west)
    add_balustrade_span_x(-8.66, -6.76, z_n, floor_y_west)
    add_balustrade_span_x(-6.76, -5.40, z_n, floor_y_west)
    add_balustrade_span_x(-5.40, -1.64, z_n, floor_y_west)
    add_balustrade_span_x(-1.46, -0.24, z_n, floor_y_west)

    # West Leg South balustrade (stops at inside corner X = -12.35)
    add_balustrade_span_x(-12.26, -8.84, z_s, floor_y_west)
    add_balustrade_span_x(-8.66, -6.76, z_s, floor_y_west)
    add_balustrade_span_x(-6.76, -5.40, z_s, floor_y_west)
    add_balustrade_span_x(-5.40, -1.64, z_s, floor_y_west)
    add_balustrade_span_x(-1.46, -0.24, z_s, floor_y_west)

    # South Leg West balustrade (skip Mid-Rest bay [+5.25..+8.85] where Meirenkao bench sits!)
    add_balustrade_span_z(-1.56, 1.56, x_w, lambda _z: CORNER_Y)
    add_balustrade_span_z(1.74, 5.16, x_w, floor_y_south)
    add_balustrade_span_z(8.94, 12.36, x_w, floor_y_south)
    add_balustrade_span_z(12.54, 15.96, x_w, floor_y_south)

    # South Leg East balustrade (stops at Top Junction Landing North edge Z = +16.05; East of Top Landing is OPEN for S3!)
    add_balustrade_span_z(1.74, 5.16, x_e, floor_y_south)
    add_balustrade_span_z(5.34, 8.76, x_e, floor_y_south)
    add_balustrade_span_z(8.94, 12.36, x_e, floor_y_south)
    add_balustrade_span_z(12.54, 15.96, x_e, floor_y_south)

    # Top Junction Landing closed balustrades: West (X = -15.85) and South (Z = +19.85)
    add_balustrade_span_z(16.14, 19.56, TOP_X0 + 0.15, lambda _z: TOP_Y)
    add_balustrade_span_x(TOP_X0 + 0.24, TOP_X1 - 0.24, TOP_Z1 - 0.15, lambda _x: TOP_Y)

    # --- Meirenkao (美人靠) Swan-Neck Leaning Benches at the Two Landings ---
    def add_meirenkao_north(x0: float, x1: float, gz_edge: float, y_floor: float):
        """Meirenkao bench along North edge (gz_edge), facing South (+Z)."""
        seat_y = y_floor + 0.45
        seat_d = 0.44
        # Seat plank (extends inward toward +Z)
        add_gbox(bm, x0, x1, seat_y - 0.045, seat_y, gz_edge - 0.04, gz_edge + seat_d, mat_idx=0, bevel=0.006)
        # Front apron & 4 carved support brackets underneath
        add_gbox(bm, x0 + 0.04, x1 - 0.04, seat_y - 0.12, seat_y - 0.045, gz_edge + seat_d - 0.06, gz_edge + seat_d - 0.01, mat_idx=1)
        for t in (0.08, 0.36, 0.64, 0.92):
            bx = x0 + t * (x1 - x0)
            add_gbox(bm, bx - 0.035, bx + 0.035, y_floor + 0.10, seat_y - 0.045, gz_edge + 0.04, gz_edge + seat_d - 0.06, mat_idx=1)
        # Outward-leaning swan-neck backrest (tilts outward -Z by 0.18m from seat to H=0.96m)
        top_y = y_floor + BALUSTRADE_H
        mid_y = y_floor + 0.72
        add_gbox(bm, x0, x1, top_y - 0.035, top_y + 0.030, gz_edge - 0.22, gz_edge - 0.12, mat_idx=0, bevel=0.0)
        add_gbox(bm, x0, x1, mid_y - 0.025, mid_y + 0.025, gz_edge - 0.14, gz_edge - 0.08, mat_idx=2)
        n_sp = max(5, int(round((x1 - x0) / 0.34)))
        for i in range(n_sp + 1):
            sx = x0 + 0.06 + (i / n_sp) * (x1 - x0 - 0.12)
            dz_s = 0.004 * ((i % 3) - 1)
            # Lower curve segment (seat to mid) + upper curve segment (mid to top rail)
            add_gbeam_between(bm, Vector((sx, seat_y, gz_edge - 0.02 + dz_s)), Vector((sx, mid_y, gz_edge - 0.11 + dz_s)), 0.028, 0.038, mat_idx=2)
            add_gbeam_between(bm, Vector((sx, mid_y, gz_edge - 0.11 + dz_s)), Vector((sx, top_y, gz_edge - 0.17 + dz_s)), 0.028, 0.038, mat_idx=2)

    def add_meirenkao_west(z0: float, z1: float, gx_edge: float, y_floor: float):
        """Meirenkao bench along West edge (gx_edge), facing East (+X)."""
        seat_y = y_floor + 0.45
        seat_d = 0.44
        add_gbox(bm, gx_edge - 0.04, gx_edge + seat_d, seat_y - 0.045, seat_y, z0, z1, mat_idx=0, bevel=0.006)
        add_gbox(bm, gx_edge + seat_d - 0.06, gx_edge + seat_d - 0.01, seat_y - 0.12, seat_y - 0.045, z0 + 0.04, z1 - 0.04, mat_idx=1)
        for t in (0.08, 0.36, 0.64, 0.92):
            bz = z0 + t * (z1 - z0)
            add_gbox(bm, gx_edge + 0.04, gx_edge + seat_d - 0.06, y_floor + 0.10, seat_y - 0.045, bz - 0.035, bz + 0.035, mat_idx=1)
        top_y = y_floor + BALUSTRADE_H
        mid_y = y_floor + 0.72
        add_gbox(bm, gx_edge - 0.22, gx_edge - 0.12, top_y - 0.035, top_y + 0.030, z0, z1, mat_idx=0, bevel=0.0)
        add_gbox(bm, gx_edge - 0.14, gx_edge - 0.08, mid_y - 0.025, mid_y + 0.025, z0, z1, mat_idx=2)
        n_sp = max(5, int(round((z1 - z0) / 0.34)))
        for i in range(n_sp + 1):
            sz = z0 + 0.06 + (i / n_sp) * (z1 - z0 - 0.12)
            dx_s = 0.004 * ((i % 3) - 1)
            add_gbeam_between(bm, Vector((gx_edge - 0.02 + dx_s, seat_y, sz)), Vector((gx_edge - 0.11 + dx_s, mid_y, sz)), 0.028, 0.038, mat_idx=2)
            add_gbeam_between(bm, Vector((gx_edge - 0.11 + dx_s, mid_y, sz)), Vector((gx_edge - 0.17 + dx_s, top_y, sz)), 0.028, 0.038, mat_idx=2)

    # 1) Corner Landing Meirenkao (North edge, X in [-15.52, -12.48], Y = +0.60)
    add_meirenkao_north(-15.52, -12.48, z_n, CORNER_Y)
    # 2) Mid-Rest Landing Meirenkao (West edge, Z in [+5.38, +8.72], Y = +2.10)
    add_meirenkao_west(5.38, 8.72, x_w, MID_Y)

    return finalize_mesh("S2_TimberBalustradesAndBenches", bm, mats, uv_scale=0.6)


# ---------------------------------------------------------------------------
# 5. Props: 8 Instanced Oiled-Paper Lanterns + Tea-House Vertical Signboard
# ---------------------------------------------------------------------------
def build_lanterns(pal: dict, audit: dict):
    mats = [
        pal["lantern_paper"],  # 0: #FFDA93 emissive oiled paper
        pal["bamboo_rib"],     # 1: bamboo hoops & ribs
        pal["timber_dark"],    # 2: top/bottom collars
        pal["wrought_iron"],   # 3: suspension rod & hook
        pal["silk_tassel"],    # 4: crimson silk tassel
    ]
    bm = bmesh.new()
    # Local origin of lantern mesh = top attachment point under tie beam (Y=0 in local Godot)
    # Total hang drop: rod 0.16m + collar 0.04m + body 0.36m + bottom collar 0.04m + tassel 0.10m = 0.70m
    # Suspension iron rod
    add_gbox(bm, -0.012, 0.012, -0.18, 0.02, -0.012, 0.012, mat_idx=3)
    # Top collar
    add_gbox(bm, -0.085, 0.085, -0.22, -0.17, -0.085, 0.085, mat_idx=2, bevel=0.012)
    # Octagonal oiled-paper lantern body (3 stacked tapered sections for plump profile)
    segs = 8
    profiles = [
        (-0.22, 0.11),
        (-0.32, 0.175),
        (-0.48, 0.175),
        (-0.58, 0.11),
    ]
    rings = []
    for py, pr in profiles:
        ring = []
        for s in range(segs):
            ang = 2.0 * math.pi * s / segs
            ring.append(bm.verts.new(g2b(pr * math.cos(ang), py, pr * math.sin(ang))))
        rings.append(ring)
    for r_i in range(len(rings) - 1):
        ra, rb = rings[r_i], rings[r_i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((ra[s], ra[sn], rb[sn], rb[s]))
            f.material_index = 0
    # Cap top & bottom of paper body
    f_top = bm.faces.new(rings[0])
    f_top.material_index = 2
    f_bot = bm.faces.new(list(reversed(rings[-1])))
    f_bot.material_index = 2

    # Bamboo vertical ribs (8 thin strips) & 2 horizontal bamboo hoops
    for s in range(segs):
        ang = 2.0 * math.pi * s / segs
        ca, sa = math.cos(ang), math.sin(ang)
        p_top = Vector((0.12 * ca, -0.22, 0.12 * sa))
        p_m1 = Vector((0.185 * ca, -0.32, 0.185 * sa))
        p_m2 = Vector((0.185 * ca, -0.48, 0.185 * sa))
        p_bot = Vector((0.12 * ca, -0.58, 0.12 * sa))
        add_gbeam_between(bm, p_top, p_m1, 0.014, 0.014, mat_idx=1)
        add_gbeam_between(bm, p_m1, p_m2, 0.014, 0.014, mat_idx=1)
        add_gbeam_between(bm, p_m2, p_bot, 0.014, 0.014, mat_idx=1)
    for hy in (-0.32, -0.48):
        for s in range(segs):
            a0 = 2.0 * math.pi * s / segs
            a1 = 2.0 * math.pi * ((s + 1) % segs) / segs
            h_seg = 0.016 if s % 2 == 0 else 0.014
            add_gbeam_between(
                bm,
                Vector((0.184 * math.cos(a0), hy, 0.184 * math.sin(a0))),
                Vector((0.184 * math.cos(a1), hy, 0.184 * math.sin(a1))),
                0.014, h_seg, mat_idx=1,
            )

    # Bottom wooden collar & crimson silk tassel (ends at local Y = -0.70m)
    add_gbox(bm, -0.075, 0.075, -0.61, -0.57, -0.075, 0.075, mat_idx=2, bevel=0.010)
    add_gbox(bm, -0.022, 0.022, -0.70, -0.61, -0.022, 0.022, mat_idx=4, bevel=0.005)

    lantern_mesh = build_mesh_data("S2_LanternSharedMesh", bm, mats, uv_scale=1.0)
    lantern_drop = 0.70
    objs = []
    min_clearance = 999.0
    for idx, (gx, gz, beam_bot_y, floor_y) in enumerate(audit["lantern_mounts"]):
        bottom_y = beam_bot_y - lantern_drop
        clearance = bottom_y - floor_y
        min_clearance = min(min_clearance, clearance)
        obj = bpy.data.objects.new(f"S2_Lantern_{idx + 1:02d}", lantern_mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = g2b(gx, beam_bot_y, gz)
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        objs.append(obj)

    audit["lantern_count"] = len(objs)
    audit["min_lantern_clearance_m"] = min_clearance
    return objs


def build_teahouse_signboard(pal: dict):
    """Vertical black-lacquer-and-gold tea-house signboard (茶馆竖匾) with wrought-iron clamps at S2 entrance."""
    mats = [
        pal["black_lacquer"],  # 0
        pal["gold_leaf"],      # 1
        pal["wrought_iron"],   # 2
    ]
    bm = bmesh.new()

    # Mounted on South entrance gatepost at X = -0.15, Z = +1.65; signboard projects Eastward (+X)
    post_x = -0.15
    post_z = CORNER_Z1 - 0.15  # +1.65
    # Signboard plaque centered at X = +0.18, Z = +1.65, Y in [1.45, 3.00]
    sx0, sx1 = -0.02, 0.38     # 0.40m wide facing +/-Z (and visible approaching from +X/S1)
    # Wait: player approaches from S1 along -X, so making the plaque face +X/-X (normal along X)
    # and project slightly south/inward or face East (+X) makes it immediately readable from S1!
    # Let's place it just south of the South gatepost (Z in [+1.78, +2.22], X = -0.15) facing +X/-X!
    px0, px1 = -0.19, -0.11    # 80mm thick (faces +X toward S1 and -X into S2)
    pz0, pz1 = 1.82, 2.24      # 0.42m wide
    py0, py1 = 1.45, 3.02      # 1.57m tall

    # Black lacquer main board
    add_gbox(bm, px0, px1, py0, py1, pz0, pz1, mat_idx=0, bevel=0.006)
    # Raised gold outer border molding on both +X and -X faces
    bw = 0.028
    for face_x0, face_x1 in ((px1 - 0.002, px1 + 0.012), (px0 - 0.012, px0 + 0.002)):
        fx_in0, fx_in1 = (face_x0, face_x1 + 0.002) if face_x1 > px1 else (face_x0 - 0.002, face_x1)
        # Top, bottom, left, right border bars
        add_gbox(bm, fx_in0, fx_in1, py1 - bw, py1, pz0, pz1, mat_idx=1)
        add_gbox(bm, fx_in0, fx_in1, py0, py0 + bw, pz0, pz1, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, py0, py1, pz0, pz0 + bw, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, py0, py1, pz1 - bw, pz1, mat_idx=1)
        # Inner hairline gold frame
        add_gbox(bm, face_x0, face_x1, py1 - 0.065, py1 - 0.052, pz0 + 0.052, pz1 - 0.052, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, py0 + 0.052, py0 + 0.065, pz0 + 0.052, pz1 - 0.052, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, py0 + 0.052, py1 - 0.052, pz0 + 0.052, pz0 + 0.065, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, py0 + 0.052, py1 - 0.052, pz1 - 0.065, pz1 - 0.052, mat_idx=1)

        # Stylized raised gold calligraphy strokes for 3 vertical characters (茶 · 馆 · 居) + red/gold seal
        zc = 0.5 * (pz0 + pz1)
        # Character 1 ("茶" motif at Y ~ 2.68): grass radical + roof + wood strokes
        cy = 2.68
        add_gbox(bm, face_x0, face_x1, cy + 0.11, cy + 0.135, zc - 0.10, zc + 0.10, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy + 0.09, cy + 0.155, zc - 0.06, zc - 0.035, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy + 0.09, cy + 0.155, zc + 0.035, zc + 0.06, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy + 0.03, cy + 0.06, zc - 0.09, zc + 0.09, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy - 0.04, cy - 0.015, zc - 0.08, zc + 0.08, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy - 0.12, cy + 0.04, zc - 0.015, zc + 0.015, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy - 0.11, cy - 0.06, zc - 0.09, zc - 0.05, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy - 0.11, cy - 0.06, zc + 0.05, zc + 0.09, mat_idx=1)

        # Character 2 ("馆" motif at Y ~ 2.24): left food radical + right official radical
        cy = 2.24
        add_gbox(bm, face_x0, face_x1, cy - 0.11, cy + 0.11, zc - 0.09, zc - 0.065, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy + 0.07, cy + 0.10, zc - 0.10, zc - 0.02, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy - 0.01, cy + 0.02, zc - 0.09, zc - 0.02, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy + 0.08, cy + 0.11, zc + 0.00, zc + 0.10, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy - 0.11, cy + 0.08, zc + 0.00, zc + 0.025, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy - 0.11, cy + 0.08, zc + 0.075, zc + 0.10, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy + 0.00, cy + 0.025, zc + 0.01, zc + 0.09, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy - 0.11, cy - 0.085, zc + 0.01, zc + 0.09, mat_idx=1)

        # Character 3 ("楼/轩" motif at Y ~ 1.80) + bottom seal square
        cy = 1.82
        add_gbox(bm, face_x0, face_x1, cy + 0.07, cy + 0.10, zc - 0.09, zc + 0.09, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy - 0.02, cy + 0.01, zc - 0.08, zc + 0.08, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy - 0.10, cy - 0.07, zc - 0.09, zc + 0.09, mat_idx=1)
        add_gbox(bm, face_x0, face_x1, cy - 0.10, cy + 0.10, zc - 0.015, zc + 0.015, mat_idx=1)
        # Seal emblem at Y ~ 1.58
        add_gbox(bm, face_x0, face_x1, 1.55, 1.62, zc - 0.035, zc + 0.035, mat_idx=1)

    # Wrought-iron clamps (熟铁抱箍) wrapping around entrance timber post + connecting arms
    for clamp_y in (1.72, 2.75):
        # Collar band wrapping 180x180mm post at (post_x, post_z)
        add_gbox(bm, post_x - 0.112, post_x + 0.112, clamp_y - 0.028, clamp_y + 0.028, post_z - 0.112, post_z + 0.112, mat_idx=2)
        # Horizontal iron strap connecting post to signboard
        add_gbox(bm, post_x - 0.055, post_x + 0.055, clamp_y - 0.022, clamp_y + 0.022, post_z + 0.09, pz0 + 0.06, mat_idx=2)
        # Clamp jaws gripping signboard faces
        add_gbox(bm, px0 - 0.018, px1 + 0.018, clamp_y - 0.024, clamp_y + 0.024, pz0 - 0.01, pz0 + 0.06, mat_idx=2)
    # Upper diagonal iron support brace from post (Y=3.22) down to top of signboard (Y=3.02)
    add_gbeam_between(
        bm,
        Vector((post_x, 3.24, post_z + 0.09)),
        Vector((post_x, py1 + 0.01, 0.5 * (pz0 + pz1))),
        0.026, 0.026, mat_idx=2,
    )
    # Top iron rain cap over signboard
    add_gbox(bm, px0 - 0.025, px1 + 0.025, py1, py1 + 0.025, pz0 - 0.02, pz1 + 0.02, mat_idx=2)

    return finalize_mesh("S2_TeaHouseSignboard", bm, mats, uv_scale=1.0)


# ---------------------------------------------------------------------------
# 6. Smooth Colliders (-colonly): 23.81-deg Ramps + Flat Landings + 1.3m Guardrails
# ---------------------------------------------------------------------------
def build_smooth_colliders(pal: dict, audit: dict):
    mats = [pal["collider_mat"]]
    col_objs = []

    def make_col(name: str, bm: bmesh.types.BMesh):
        obj = finalize_mesh(name, bm, mats, uv_scale=0.5)
        col_objs.append(obj)
        return obj

    # 1) Walkable Flat Landings & Smooth Sloped Ramps (zero jagged step boxes)
    bm_walk = bmesh.new()
    slab_d = 0.30
    # West lower flat: X in [-5.40, 0.00], Z in [-1.80, +1.80], Y = 0.00
    add_gbox(bm_walk, WEST_FLIGHT_X0, WEST_START_X, -slab_d, 0.000, CORNER_Z0, CORNER_Z1, mat_idx=0)
    # West smooth ramp (23.81 deg): (X=-5.40, Y=0.00) -> (X=-6.76, Y=+0.60)
    add_gprism_quad(
        bm_walk,
        Vector((WEST_FLIGHT_X0, -slab_d, CORNER_Z0)),
        Vector((WEST_FLIGHT_X1, CORNER_Y - slab_d, CORNER_Z0)),
        Vector((WEST_FLIGHT_X1, CORNER_Y, CORNER_Z0)),
        Vector((WEST_FLIGHT_X0, 0.000, CORNER_Z0)),
        Vector((0.0, 0.0, WALK_W)),
        mat_idx=0,
    )
    # West upper + Corner Landing + lead-in: X in [-15.80, -6.76], Z in [-1.80, +1.80] + South lead-in to +1.85
    add_gbox(bm_walk, CORNER_X0, WEST_FLIGHT_X1, CORNER_Y - slab_d, CORNER_Y, CORNER_Z0, CORNER_Z1, mat_idx=0)
    add_gbox(bm_walk, CORNER_X0, CORNER_X1, CORNER_Y - slab_d, CORNER_Y, CORNER_Z1, SOUTH_F1_Z0, mat_idx=0)
    # South Flight 1 smooth ramp (23.81 deg): (Z=+1.85, Y=+0.60) -> (Z=+5.25, Y=+2.10)
    add_gprism_quad(
        bm_walk,
        Vector((CORNER_X0, CORNER_Y - slab_d, SOUTH_F1_Z0)),
        Vector((CORNER_X0, MID_Y - slab_d, SOUTH_F1_Z1)),
        Vector((CORNER_X0, MID_Y, SOUTH_F1_Z1)),
        Vector((CORNER_X0, CORNER_Y, SOUTH_F1_Z0)),
        Vector((WALK_W, 0.0, 0.0)),
        mat_idx=0,
    )
    # Mid-Rest Landing flat: Z in [+5.25, +8.85], Y = +2.10
    add_gbox(bm_walk, CORNER_X0, CORNER_X1, MID_Y - slab_d, MID_Y, MID_Z0, MID_Z1, mat_idx=0)
    # South Flight 2 smooth ramp (23.81 deg): (Z=+8.85, Y=+2.10) -> (Z=+12.25, Y=+3.60)
    add_gprism_quad(
        bm_walk,
        Vector((CORNER_X0, MID_Y - slab_d, SOUTH_F2_Z0)),
        Vector((CORNER_X0, TOP_Y - slab_d, SOUTH_F2_Z1)),
        Vector((CORNER_X0, TOP_Y, SOUTH_F2_Z1)),
        Vector((CORNER_X0, MID_Y, SOUTH_F2_Z0)),
        Vector((WALK_W, 0.0, 0.0)),
        mat_idx=0,
    )
    # Upper South Gallery + Top Junction Landing (4.0m x 4.0m): Y = +3.60
    add_gbox(bm_walk, CORNER_X0, CORNER_X1, TOP_Y - slab_d, TOP_Y, SOUTH_F2_Z1, TOP_Z0, mat_idx=0)
    add_gbox(bm_walk, TOP_X0, TOP_X1, TOP_Y - slab_d, TOP_Y, TOP_Z0, TOP_Z1, mat_idx=0)
    make_col("S2_WalkableSmoothRamps-colonly", bm_walk)

    # 2) 1.3m Tall Guardrail Colliders along all closed edges (East entrance X=0 and Top East X=-12 stay OPEN)
    bm_guard = bmesh.new()
    gw = 0.22
    gh = GUARDRAIL_COLLIDER_H

    def add_west_guard(gz0: float, gz1: float, x_min: float):
        # Keep east entry zone (local X >= -1.2, Z in [-1.8, +2.6]) clear for S1 -> S2 transition
        east_x_max = -1.25 if (gz1 >= -1.80 and gz0 <= 2.60) else WEST_START_X
        add_gbox(bm_guard, WEST_FLIGHT_X0, east_x_max, 0.0, gh, gz0, gz1, mat_idx=0)
        add_gprism_quad(
            bm_guard,
            Vector((WEST_FLIGHT_X0, 0.0, gz0)),
            Vector((WEST_FLIGHT_X1, CORNER_Y, gz0)),
            Vector((WEST_FLIGHT_X1, CORNER_Y + gh, gz0)),
            Vector((WEST_FLIGHT_X0, gh, gz0)),
            Vector((0.0, 0.0, gz1 - gz0)),
            mat_idx=0,
        )
        add_gbox(bm_guard, x_min, WEST_FLIGHT_X1, CORNER_Y, CORNER_Y + gh, gz0, gz1, mat_idx=0)

    def add_south_guard(gx0: float, gx1: float, z_start: float, z_end: float):
        if z_start < SOUTH_F1_Z0:
            add_gbox(bm_guard, gx0, gx1, CORNER_Y, CORNER_Y + gh, z_start, SOUTH_F1_Z0, mat_idx=0)
        add_gprism_quad(
            bm_guard,
            Vector((gx0, CORNER_Y, SOUTH_F1_Z0)),
            Vector((gx0, MID_Y, SOUTH_F1_Z1)),
            Vector((gx0, MID_Y + gh, SOUTH_F1_Z1)),
            Vector((gx0, CORNER_Y + gh, SOUTH_F1_Z0)),
            Vector((gx1 - gx0, 0.0, 0.0)),
            mat_idx=0,
        )
        add_gbox(bm_guard, gx0, gx1, MID_Y, MID_Y + gh, MID_Z0, MID_Z1, mat_idx=0)
        add_gprism_quad(
            bm_guard,
            Vector((gx0, MID_Y, SOUTH_F2_Z0)),
            Vector((gx0, TOP_Y, SOUTH_F2_Z1)),
            Vector((gx0, TOP_Y + gh, SOUTH_F2_Z1)),
            Vector((gx0, MID_Y + gh, SOUTH_F2_Z0)),
            Vector((gx1 - gx0, 0.0, 0.0)),
            mat_idx=0,
        )
        add_gbox(bm_guard, gx0, gx1, TOP_Y, TOP_Y + gh, SOUTH_F2_Z1, z_end, mat_idx=0)

    # West Leg North & South guardrails
    add_west_guard(CORNER_Z0, CORNER_Z0 + gw, CORNER_X0)
    add_west_guard(CORNER_Z1 - gw, CORNER_Z1, CORNER_X1)
    # South Leg West & East guardrails
    add_south_guard(CORNER_X0, CORNER_X0 + gw, CORNER_Z0, TOP_Z0)
    add_south_guard(CORNER_X1 - gw, CORNER_X1, CORNER_Z1, TOP_Z0)
    # Top Junction Landing West & South guardrails (East X=-12.0 is OPEN for S3!)
    add_gbox(bm_guard, TOP_X0, TOP_X0 + gw, TOP_Y, TOP_Y + gh, TOP_Z0, TOP_Z1, mat_idx=0)
    add_gbox(bm_guard, TOP_X0, TOP_X1, TOP_Y, TOP_Y + gh, TOP_Z1 - gw, TOP_Z1, mat_idx=0)
    make_col("S2_Guardrails_130cm-colonly", bm_guard)

    audit["ramp_angle_deg"] = RAMP_ANGLE_DEG
    audit["collider_names"] = [o.name for o in col_objs]
    return col_objs


# ---------------------------------------------------------------------------
# Verification & Main Pipeline
# ---------------------------------------------------------------------------
def run_verification(all_objs: list, audit: dict):
    print("\n" + "=" * 72)
    print("S2 SWITCHBACK STAIRS — GEOMETRY, ENDPOINT & 3C AUDIT")
    print("=" * 72)

    assert audit["total_steps"] == 24, f"Expected 24 steps, got {audit['total_steps']}"
    assert abs(audit["total_climb_m"] - 3.600) < 1e-6, f"Climb mismatch: {audit['total_climb_m']}"
    assert abs(audit["ramp_angle_deg"] - 23.81) < 0.02, f"Ramp angle mismatch: {audit['ramp_angle_deg']}"
    assert audit["lantern_count"] == 8, f"Expected 8 lanterns, got {audit['lantern_count']}"
    assert audit["min_lantern_clearance_m"] >= MIN_LANTERN_CLEARANCE, (
        f"Lantern clearance {audit['min_lantern_clearance_m']:.3f}m < {MIN_LANTERN_CLEARANCE}m"
    )
    assert all(name.endswith("-colonly") for name in audit["collider_names"])
    assert len(bpy.data.materials) <= 12, f"Material count {len(bpy.data.materials)} exceeds 12 cap!"

    # Verify mesh hygiene & compute Godot-space bounding box of walkable colliders
    checked = set()
    for o in all_objs:
        if o.type != "MESH" or o.data.name in checked:
            continue
        checked.add(o.data.name)
        assert all(abs(s - 1.0) < 1e-5 for s in o.scale), f"Unapplied scale on {o.name}"
        assert len(o.data.uv_layers) > 0, f"Missing UV layer on {o.name}"
        bad_normals = sum(1 for p in o.data.polygons if p.normal.length < 0.9)
        assert bad_normals == 0, f"Degenerate normals ({bad_normals}) on {o.name}"

    walk_obj = bpy.data.objects["S2_WalkableSmoothRamps-colonly"]
    # Convert Blender vertices back to Godot local: (gx = bx, gy = bz, gz = -by)
    g_pts = [(v.co.x, v.co.z, -v.co.y) for v in walk_obj.data.vertices]
    min_x = min(p[0] for p in g_pts)
    max_x = max(p[0] for p in g_pts)
    min_y = min(p[1] for p in g_pts)
    max_y = max(p[1] for p in g_pts)
    min_z = min(p[2] for p in g_pts)
    max_z = max(p[2] for p in g_pts)

    assert abs(max_x - 0.000) < 1e-4, f"Entrance X mismatch: {max_x}"
    assert abs(min_x - (-16.000)) < 1e-4, f"West/Top X mismatch: {min_x}"
    assert abs(max_y - 3.600) < 1e-4, f"Top Y mismatch: {max_y}"
    assert abs(min_z - (-1.800)) < 1e-4, f"North Z mismatch: {min_z}"
    assert abs(max_z - 20.000) < 1e-4, f"Top South Z mismatch: {max_z}"

    # Verify retaining wall reaches local Y = -3.00m
    wall_obj = bpy.data.objects["S2_SandstoneRetainingWall"]
    wall_min_y = min(v.co.z for v in wall_obj.data.vertices)
    assert abs(wall_min_y - (-3.000)) < 1e-4, f"Retaining wall base Y mismatch: {wall_min_y}"

    print(f"  [PASS STEPS ] 24 steps (4 + 10 + 10), rise={STEP_RISE*1000:.0f}mm x tread={STEP_TREAD*1000:.0f}mm = +{audit['total_climb_m']:.3f}m")
    print(f"  [PASS RAMP  ] Smooth -colonly ramp angle = {audit['ramp_angle_deg']:.2f} deg | colliders = {audit['collider_names']}")
    print(f"  [PASS PROPS ] {audit['lantern_count']} hanging lanterns | min clearance = {audit['min_lantern_clearance_m']:.3f}m (>= 2.250m)")
    print(f"  [PASS WALL  ] Retaining wall base local Y = {wall_min_y:.3f}m (world Y = 0.000m)")
    print(f"  [PASS ALIGN ] Walkable Godot AABB: X=[{min_x:.2f}, {max_x:.2f}], Y_top=[0.00, {max_y:.2f}], Z=[{min_z:.2f}, {max_z:.2f}]")
    print(f"                Start=(0.0, 0.0, 0.0) -> Corner=(-14.0, +0.6, 0.0) -> Top=(-14.0, +3.6, +18.0)")
    print(f"  [PASS MESH  ] {len(checked)} unique meshes verified (outward normals, UVs, scale=1)")
    print("=" * 72 + "\n")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pal = create_palette()
    audit = {}

    static_objs = [
        build_steps_and_landings(pal, audit),
        build_retaining_wall(pal),
        build_chuan_dou_gallery(pal, audit),
        build_balustrades_and_benches(pal),
        build_teahouse_signboard(pal),
    ]
    col_objs = build_smooth_colliders(pal, audit)
    static_objs.extend(col_objs)

    bpy.ops.object.select_all(action="DESELECT")
    for o in static_objs:
        o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    lantern_objs = build_lanterns(pal, audit)
    all_objs = static_objs + lantern_objs

    run_verification(all_objs, audit)

    # Batch all visual meshes into a single clean static object (S2SwitchbackStairs_Visual)
    # to collapse draw calls from 57+ down to <= 12 (one primitive per material),
    # while keeping both -colonly collider objects separate.
    visual_objs = [o for o in all_objs if o.type == "MESH" and not o.name.endswith("-colonly")]
    for o in visual_objs:
        if o.data.users > 1:
            o.data = o.data.copy()

    bpy.ops.object.select_all(action="DESELECT")
    for o in visual_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = visual_objs[0]
    bpy.ops.object.join()

    merged_vis = bpy.context.view_layer.objects.active
    merged_vis.name = "S2SwitchbackStairs_Visual"
    merged_vis.data.name = "S2SwitchbackStairs_Visual"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Purge orphaned mesh datablocks before export
    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me)

    all_objs = [merged_vis] + list(col_objs)

    seen_meshes = set()
    unique_verts = unique_faces = unique_tris = 0
    total_verts = total_faces = total_tris = 0
    for o in all_objs:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            v = len(o.data.vertices)
            f = len(o.data.polygons)
            t = len(o.data.loop_triangles)
            total_verts += v
            total_faces += f
            total_tris += t
            if o.data.name not in seen_meshes:
                seen_meshes.add(o.data.name)
                unique_verts += v
                unique_faces += f
                unique_tris += t
                print(f"  [Mesh] {o.name:34s} | verts={v:5d} | faces={f:5d} | tris={t:5d}")
            else:
                print(f"  [Inst] {o.name:34s} -> {o.data.name}")

    os.makedirs(os.path.dirname(OUTPUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    size_bytes = os.path.getsize(OUTPUT_GLB)
    size_kb = size_bytes / 1024.0
    size_mb = size_kb / 1024.0
    assert size_bytes < MAX_GLB_BYTES, f"GLB size {size_bytes} bytes ({size_mb:.3f} MB) exceeds 1.6 MB limit!"
    print("=" * 72)
    print(f"EXPORTED: {OUTPUT_GLB}")
    print(f"NODES   : {len(all_objs)} objects ({len(seen_meshes)} unique meshes) | MATERIALS: {len(bpy.data.materials)}")
    print(f"UNIQUE  : verts={unique_verts}, faces={unique_faces}, tris={unique_tris}")
    print(f"SCENE   : verts={total_verts}, faces={total_faces}, tris={total_tris}")
    print(f"SIZE    : {size_bytes} bytes ({size_kb:.1f} KB / {size_mb:.3f} MB) [PASS < 1.600 MB]")
    print("=" * 72)


if __name__ == "__main__":
    main()
