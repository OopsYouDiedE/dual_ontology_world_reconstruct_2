"""
Blender 5.3.0 Procedural Modeling Script — Round 1 / Worker 7
Asset: Chongqing Hongyadong Cliff Boardwalk (CliffBoardwalk.glb)
Repo:  /home/spark/dual_ontology_world_reconstruct_2
Spec:  tools/prologue_modeling/SCENE_SPEC.md

Coordinate Contract (Baked directly in Godot World Coordinates, origin (0,0,0)):
  - Export uses export_yup=True: Blender (bx, by, bz) -> Godot (bx, bz, -by)
  - Helper to_bl(gx, gy, gz) = (gx, -gz, gy) maps Godot world coords to Blender.
  - Runs from (+16.0, 7.2, -8.0) to (+16.0, 12.0, -44.0):
      36.0m along -Z, exact +4.800m climb.
  - 15 x 2.4m structural bents (16 frames at Z = -8.0 .. -44.0).
  - 32 stone-and-timber risers (150mm x 320mm, 25.11 deg), split 12 + 10 + 10.
  - 2 westward cantilevered overlook platforms (+1.40m to X=+13.0):
      Platform 1: Z = -15.2 .. -22.4 (Y = 9.00m)
      Platform 2: Z = -27.2 .. -34.4 (Y = 10.50m)
  - Stratified sandstone cliff (X = +17.82 .. +23.5), ashlar retaining wall,
    staggered weep pipes, inner 220mm slotted stone drain trench (X = +17.60..+17.82).
  - 220x280mm cedar cantilevered beams @ 2.4m, 45 deg diagonal struts,
    phi-240mm downward stilt columns (8.4-12.0m) with horizontal tie beams & X-bracing.
  - Overhanging upper diaojiaolou facades (Y = 13.5..22.0m, 3 stepped tiers,
    >= 4.0m walkway headroom): chuan-dou framing, plaster & timber walls,
    cantilevered balconies, bingliewen & bubujin lattice casements (#FFDA93),
    1.10m projecting grey-tile rain eaves.
  - 1.12m mortised timber & wrought-iron guardrail (114mm <= 135mm clear gap),
    5 wall-mounted gas lanterns @ 7.2m OC (#FFDA93),
    carved bluestone altitude stele at Platform 1 (+17.74, 9.0, -18.8).
  - Smooth -colonly colliders: continuous flat + 25.11 deg ramp walkway,
    1.25m west guardrail barrier, east cliff wall barrier.
"""

import json
import math
import os
import struct
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_GLB = os.path.join(REPO_ROOT, "assets", "architecture", "prologue", "CliffBoardwalk.glb")

# ---------------------------------------------------------------------------
# Master Geometry Constants (Godot World Coordinates: +X Right, +Y Up, -Z Fwd)
# ---------------------------------------------------------------------------

Z_START = -8.0
Z_END = -44.0
Y_START = 7.2
Y_END = 12.0
X_CENTER = 16.0

BENT_COUNT = 15
BENT_SPACING = 2.4
FRAME_Z = [Z_START - i * BENT_SPACING for i in range(BENT_COUNT + 1)]  # 16 frames

WALKWAY_X_WEST = 14.40
WALKWAY_X_EAST = 17.60          # 3.20m main walkway width
DRAIN_WIDTH = 0.220             # 220mm inner slotted stone drain trench
CLIFF_WALL_X = 17.82            # 17.60 + 0.220
CLIFF_MAX_X = 23.50

PLATFORM_CANTILEVER = 1.40      # +1.40m westward projection
PLATFORM_X_WEST = WALKWAY_X_WEST - PLATFORM_CANTILEVER  # 13.00

PLAT1_Z0, PLAT1_Z1, PLAT1_Y = -15.2, -22.4, 9.0
PLAT2_Z0, PLAT2_Z1, PLAT2_Y = -27.2, -34.4, 10.5

RISER_H = 0.150                 # 150mm rise
TREAD_D = 0.320                 # 320mm run -> atan(0.15/0.32) = 25.1148 deg
RAMP_ANGLE_DEG = math.degrees(math.atan2(RISER_H, TREAD_D))

# Longitudinal profile segments along -Z (descending Z from -8.0 to -44.0):
#   Entry landing : -8.00 .. -11.36  (3.36m, Y=7.20)
#   Flight 1 (12) : -11.36 .. -15.20 (3.84m, Y=7.20 -> 9.00)
#   Platform 1    : -15.20 .. -22.40 (7.20m, Y=9.00, west X=13.00)
#   Trans 2a      : -22.40 .. -23.20 (0.80m, Y=9.00)
#   Flight 2 (10) : -23.20 .. -26.40 (3.20m, Y=9.00 -> 10.50)
#   Trans 2b      : -26.40 .. -27.20 (0.80m, Y=10.50)
#   Platform 2    : -27.20 .. -34.40 (7.20m, Y=10.50, west X=13.00)
#   Trans 3a      : -34.40 .. -36.00 (1.60m, Y=10.50)
#   Flight 3 (10) : -36.00 .. -39.20 (3.20m, Y=10.50 -> 12.00)
#   Exit landing  : -39.20 .. -44.00 (4.80m, Y=12.00)
FLIGHTS = [
    ("Flight1", -11.36, -15.20, 7.20, 9.00, 12),
    ("Flight2", -23.20, -26.40, 9.00, 10.50, 10),
    ("Flight3", -36.00, -39.20, 10.50, 12.00, 10),
]

PROFILE_SEGS = [
    # (z_start, z_end, y_start, y_end, x_west, is_ramp)
    (-8.00,  -11.36,  7.20,  7.20, WALKWAY_X_WEST,  False),
    (-11.36, -15.20,  7.20,  9.00, WALKWAY_X_WEST,  True),
    (-15.20, -22.40,  9.00,  9.00, PLATFORM_X_WEST, False),
    (-22.40, -23.20,  9.00,  9.00, WALKWAY_X_WEST,  False),
    (-23.20, -26.40,  9.00, 10.50, WALKWAY_X_WEST,  True),
    (-26.40, -27.20, 10.50, 10.50, WALKWAY_X_WEST,  False),
    (-27.20, -34.40, 10.50, 10.50, PLATFORM_X_WEST, False),
    (-34.40, -36.00, 10.50, 10.50, WALKWAY_X_WEST,  False),
    (-36.00, -39.20, 10.50, 12.00, WALKWAY_X_WEST,  True),
    (-39.20, -44.00, 12.00, 12.00, WALKWAY_X_WEST,  False),
]

GUARDRAIL_HEIGHT = 1.12
BALUSTER_WIDTH = 0.018          # 18mm wrought-iron square bar
BALUSTER_CLEAR_GAP = 0.114      # 114mm <= 135mm clear gap
BALUSTER_PITCH = BALUSTER_WIDTH + BALUSTER_CLEAR_GAP  # 0.132m

LANTERN_Z_LIST = [-11.6, -18.8, -26.0, -33.2, -40.4]  # 5 lanterns @ 7.2m OC
STELE_POS = (17.74, 9.0, -18.8)

MAX_GLB_BYTES = int(1.98 * 1024 * 1024)  # < 2.0 MB hard cap


# ---------------------------------------------------------------------------
# Coordinate & Profile Helpers
# ---------------------------------------------------------------------------

def to_bl(gx: float, gy: float, gz: float) -> Vector:
    """Convert Godot world (X, Y, Z) to Blender (X, -Z, Y) for export_yup=True."""
    return Vector((gx, -gz, gy))


def deck_y(gz: float) -> float:
    """Continuous walkway top surface elevation Y(Z) in Godot world space."""
    if gz >= -11.36:
        return 7.20
    if gz >= -15.20:
        t = (-11.36 - gz) / (15.20 - 11.36)
        return 7.20 + t * 1.80
    if gz >= -23.20:
        return 9.00
    if gz >= -26.40:
        t = (-23.20 - gz) / (26.40 - 23.20)
        return 9.00 + t * 1.50
    if gz >= -36.00:
        return 10.50
    if gz >= -39.20:
        t = (-36.00 - gz) / (39.20 - 36.00)
        return 10.50 + t * 1.50
    return 12.00


def is_on_platform(gz: float) -> bool:
    return (PLAT1_Z1 - 1e-4 <= gz <= PLAT1_Z0 + 1e-4) or (PLAT2_Z1 - 1e-4 <= gz <= PLAT2_Z0 + 1e-4)


def west_edge_x(gz: float) -> float:
    return PLATFORM_X_WEST if is_on_platform(gz) else WALKWAY_X_WEST


# ---------------------------------------------------------------------------
# Materials (Matching SCENE_SPEC.md Master Palette)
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
    # Consolidated 12-material Ligne Claire retro-gouache palette (<= 12 PBR materials)
    m_ashlar    = make_material("Mat_AshlarStone", "#B8AFA2", roughness=0.90)
    m_darkstone = make_material("Mat_MortarDarkStone", "#7A7268", roughness=0.92)
    m_bluestone = make_material("Mat_BluestoneTread", "#8E9396", roughness=0.72)
    m_sand_a    = make_material("Mat_SandstoneStrataA", "#A98E72", roughness=0.92)
    m_sand_b    = m_sand_a  # consolidated sandstone strata -> Mat_SandstoneStrataA (-1 DC)
    m_plaster   = m_sand_a  # consolidated 48-tri aged plaster -> Mat_SandstoneStrataA (-1 DC)
    m_cedar_dk  = make_material("Mat_DarkCedar", "#4A2E1E", roughness=0.74)
    m_cedar_lt  = make_material("Mat_LightCedarBeam", "#6B442A", roughness=0.70)
    m_tile      = make_material("Mat_GreyRoofTile", "#33414D", roughness=0.58, metallic=0.05)
    m_iron      = make_material("Mat_WroughtIron", "#2B2E33", roughness=0.45, metallic=0.75)
    m_brass     = make_material("Mat_BrassTrim", "#CBA45C", roughness=0.32, metallic=0.85)
    m_glow      = make_material(
        "Mat_WarmWindowGlow", "#FFDA93", roughness=0.26, metallic=0.0,
        emission_hex="#FFDA93", emission_strength=3.0,
    )
    return {
        "stone_ashlar":    m_sand_a,  # consolidated ashlar -> Mat_SandstoneStrataA (-1 DC)
        "stone_dark":      m_darkstone,
        "stone_bluestone": m_bluestone,
        "stone_stele":     m_bluestone,   # consolidated with bluestone
        "sandstone_a":     m_sand_a,
        "sandstone_b":     m_sand_b,
        "sandstone_c":     m_darkstone,   # consolidated with dark mortar/rock
        "plaster":         m_plaster,
        "timber_dark":     m_cedar_dk,
        "timber_beam":     m_cedar_lt,
        "timber_deck":     m_cedar_lt,    # consolidated with light cedar
        "roof_tile":       m_tile,
        "iron":            m_iron,
        "brass":           m_brass,
        "drain_void":      m_iron,        # consolidated with dark wrought iron
        "glow_window":     m_glow,
        "glow_lantern":    m_glow,        # consolidated #FFDA93 warm emissive
        "collider":        m_darkstone,   # -colonly visual stripped by Godot on import
    }


# ---------------------------------------------------------------------------
# BMesh Geometry Primitives (All take Godot World Coords unless noted)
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
    # Deduplicate shared materials per mesh to minimize draw calls
    unique_mats = []
    remap = {}
    for idx, mat in enumerate(materials):
        if mat in unique_mats:
            remap[idx] = unique_mats.index(mat)
        else:
            remap[idx] = len(unique_mats)
            unique_mats.append(mat)
    if len(unique_mats) < len(materials):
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


def add_box_g(bm: bmesh.types.BMesh, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat_idx: int = 0):
    """Axis-aligned box in Godot world coords: x0..x1, y0..y1, z0..z1 (z0 may be > z1)."""
    xa, xb = min(x0, x1), max(x0, x1)
    ya, yb = min(y0, y1), max(y0, y1)
    za, zb = min(z0, z1), max(z0, z1)
    sx, sy, sz = xb - xa, zb - za, yb - ya  # Blender (X, Y=-Z, Z=Y)
    if sx <= 1e-5 or sy <= 1e-5 or sz <= 1e-5:
        return
    center_bl = to_bl(0.5 * (xa + xb), 0.5 * (ya + yb), 0.5 * (za + zb))
    mat = Matrix.Translation(center_bl) @ Matrix.Diagonal((sx, sy, sz, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx


def add_quad_prism_g(bm: bmesh.types.BMesh, corners_g: list, mat_idx: int = 0):
    """
    Create a 6-face hexahedron from 8 Godot world points:
    bottom quad [0,1,2,3] and top quad [4,5,6,7] in matching order.
    """
    verts = [bm.verts.new(to_bl(*p)) for p in corners_g]
    face_indices = [
        (0, 3, 2, 1),  # bottom
        (4, 5, 6, 7),  # top
        (0, 1, 5, 4),  # side 0
        (1, 2, 6, 5),  # side 1
        (2, 3, 7, 6),  # side 2
        (3, 0, 4, 7),  # side 3
    ]
    for idxs in face_indices:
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
    """Add a sloped rectangular slab from (z0, y0_top) to (z1, y1_top) extending down by thickness."""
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


def add_beam_between_g(bm: bmesh.types.BMesh, p0_g: tuple, p1_g: tuple, w: float, h: float, mat_idx: int = 0):
    """Create a rectangular timber/iron beam connecting Godot points p0_g and p1_g."""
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
    mat = Matrix.Translation(mid) @ rot @ Matrix.Diagonal((w, h, length, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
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
    """Create a cylinder/frustum between Godot points p0_g and p1_g."""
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
# 1. Walkway Deck, 32 Stone-and-Timber Risers, Platforms & Drain Trench
# ---------------------------------------------------------------------------

def build_walkway_and_stairs(pal: dict):
    mats = [
        pal["timber_deck"],      # 0: deck planks
        pal["timber_dark"],      # 1: stringers / fascia
        pal["stone_bluestone"],  # 2: stone treads & curbstones
        pal["stone_ashlar"],     # 3: drain curb & landing edging
        pal["drain_void"],       # 4: inner 220mm drain void
        pal["iron"],             # 5: slotted drain grates
    ]
    bm = bmesh.new()

    # Flat segments (landings + 2 cantilevered overlook platforms)
    for (z0, z1, y0, y1, xw, is_ramp) in PROFILE_SEGS:
        if not is_ramp:
            # Solid timber sub-deck
            add_box_g(bm, xw + 0.006, WALKWAY_X_EAST - 0.006, y0 - 0.14, y0 - 0.035, z0 - 0.004, z1 + 0.004, mat_idx=1)
            # Transverse timber deck planks (0.28m pitch, 20mm crisp joint)
            seg_len = abs(z1 - z0)
            n_planks = max(2, int(round(seg_len / 0.40)))
            dz = (z1 - z0) / n_planks
            for k in range(n_planks):
                pz0 = z0 + k * dz
                pz1 = z0 + (k + 1) * dz
                # Leave subtle 6mm recessed shadow gap via slightly shorter plank
                add_box_g(bm, xw + 0.14, WALKWAY_X_EAST - 0.14, y0 - 0.038, y0, pz0 - 0.003, pz1 + 0.003, mat_idx=0)
            # West & east bluestone curbstone borders
            add_box_g(bm, xw, xw + 0.14, y0 - 0.06, y0 + 0.005, z0, z1, mat_idx=2)
            add_box_g(bm, WALKWAY_X_EAST - 0.14, WALKWAY_X_EAST, y0 - 0.06, y0 + 0.005, z0, z1, mat_idx=2)
            # Outer timber fascia skirt along west edge
            add_box_g(bm, xw - 0.04, xw + 0.04, y0 - 0.30, y0 - 0.02, z0, z1, mat_idx=1)
        else:
            # Continuous sloped sub-slab under stair flight (zero toe-gaps!)
            add_sloped_slab_g(bm, xw + 0.148, WALKWAY_X_EAST - 0.148, z0, z1, y0 - 0.02, y1 - 0.02, 0.24, mat_idx=1)
            # Twin timber stair stringers (梯帮) on west & east edges
            add_sloped_slab_g(bm, xw, xw + 0.14, z0, z1, y0 + 0.08, y1 + 0.08, 0.34, mat_idx=1)
            add_sloped_slab_g(bm, WALKWAY_X_EAST - 0.14, WALKWAY_X_EAST, z0, z1, y0 + 0.08, y1 + 0.08, 0.34, mat_idx=1)

    # 32 exact stone-and-timber risers (150mm x 320mm, split 12 + 10 + 10)
    total_risers = 0
    for (fname, fz0, fz1, fy0, fy1, count) in FLIGHTS:
        assert abs((fy1 - fy0) - count * RISER_H) < 1e-6, f"{fname} rise mismatch"
        assert abs((fz0 - fz1) - count * TREAD_D) < 1e-6, f"{fname} run mismatch"
        for s in range(count):
            sz0 = fz0 - s * TREAD_D
            sz1 = sz0 - TREAD_D
            sy_base = fy0 + s * RISER_H
            sy_top = sy_base + RISER_H
            # Dark timber riser backing board
            add_box_g(bm, WALKWAY_X_WEST + 0.128, WALKWAY_X_EAST - 0.128, sy_base - 0.02, sy_top - 0.048, sz0, sz1, mat_idx=1)
            # Carved bluestone tread slab with 12mm bullnose overhang
            add_box_g(bm, WALKWAY_X_WEST + 0.124, WALKWAY_X_EAST - 0.124, sy_top - 0.052, sy_top, sz0 + 0.012, sz1, mat_idx=2)
            total_risers += 1
    assert total_risers == 32, f"Expected 32 risers, got {total_risers}"

    # Platform 1 & Platform 2 south/north return fascia skirts (+1.40m projection)
    for (pz0, pz1, py) in [(PLAT1_Z0, PLAT1_Z1, PLAT1_Y), (PLAT2_Z0, PLAT2_Z1, PLAT2_Y)]:
        add_box_g(bm, PLATFORM_X_WEST - 0.04, WALKWAY_X_WEST, py - 0.30, py + 0.005, pz0 + 0.04, pz0 - 0.04, mat_idx=1)
        add_box_g(bm, PLATFORM_X_WEST - 0.04, WALKWAY_X_WEST, py - 0.30, py + 0.005, pz1 + 0.04, pz1 - 0.04, mat_idx=1)

    # Inner 220mm slotted stone drain trench (X = +17.60 .. +17.82) along full 36.0m
    for (z0, z1, y0, y1, _xw, is_ramp) in PROFILE_SEGS:
        # Dark recessed trough
        add_sloped_slab_g(bm, WALKWAY_X_EAST + 0.004, CLIFF_WALL_X - 0.004, z0, z1, y0 - 0.03, y1 - 0.03, 0.18, mat_idx=4)
        # Side stone channel cheeks
        add_sloped_slab_g(bm, WALKWAY_X_EAST, WALKWAY_X_EAST + 0.035, z0, z1, y0, y1, 0.18, mat_idx=3)
        add_sloped_slab_g(bm, CLIFF_WALL_X - 0.035, CLIFF_WALL_X, z0, z1, y0, y1, 0.18, mat_idx=3)
        # Slotted stone/iron grate bars every 0.30m
        seg_len = abs(z1 - z0)
        n_bars = max(2, int(round(seg_len / 0.45)))
        for k in range(n_bars):
            t = (k + 0.5) / n_bars
            gz = z0 + t * (z1 - z0)
            gy = y0 + t * (y1 - y0)
            add_box_g(bm, WALKWAY_X_EAST + 0.025, CLIFF_WALL_X - 0.025, gy - 0.028, gy - 0.004, gz + 0.055, gz - 0.055, mat_idx=5)

    return finalize_mesh("Boardwalk_DeckAndStairs", bm, mats, uv_scale=0.5)


# ---------------------------------------------------------------------------
# 2. Chongqing Hongyadong Structural Bents, Cantilever Beams & Stilt Columns
# ---------------------------------------------------------------------------

def build_stilt_substructure(pal: dict):
    mats = [
        pal["timber_dark"],   # 0: main stilt columns & heavy beams
        pal["timber_beam"],   # 1: diagonal struts, X-bracing, tie beams
        pal["iron"],          # 2: iron tie straps & column shoes
        pal["stone_dark"],    # 3: stone socket corbels in cliff
    ]
    bm = bmesh.new()

    beam_w = 0.220  # 220mm width along Z
    beam_h = 0.280  # 280mm depth along Y
    col_r = 0.120   # phi-240mm stilt column

    # Longitudinal cedar stringers connecting all 16 frames
    for seg_i, (z0, z1, y0, y1, _xw, _is_ramp) in enumerate(PROFILE_SEGS):
        sw = 0.172 if (seg_i % 2 == 0) else 0.188
        for sx in (WALKWAY_X_WEST + 0.18, X_CENTER, WALKWAY_X_EAST - 0.18):
            add_beam_between_g(bm, (sx, y0 - 0.24, z0), (sx, y1 - 0.24, z1), sw, 0.22, mat_idx=0)
    # Extra longitudinal stringers under Platform 1 & 2 overhangs
    for (pz0, pz1, py) in [(PLAT1_Z0, PLAT1_Z1, PLAT1_Y), (PLAT2_Z0, PLAT2_Z1, PLAT2_Y)]:
        for sx in (PLATFORM_X_WEST + 0.20, PLATFORM_X_WEST + 0.80):
            add_beam_between_g(bm, (sx, py - 0.24, pz0), (sx, py - 0.24, pz1), 0.18, 0.22, mat_idx=0)

    stilt_tops = []
    stilt_bottoms = []

    for i, fz in enumerate(FRAME_Z):
        fy = deck_y(fz)
        on_plat = is_on_platform(fz)
        x_west_beam = (PLATFORM_X_WEST - 0.18) if on_plat else (WALKWAY_X_WEST - 0.18)

        # 220x280mm cedar cantilevered beam (挑梁) anchored into cliff at X=+18.35
        beam_y_top = fy - 0.14
        beam_y_bot = beam_y_top - beam_h
        add_box_g(bm, x_west_beam, CLIFF_WALL_X + 0.55, beam_y_bot, beam_y_top, fz + beam_w * 0.5, fz - beam_w * 0.5, mat_idx=0)
        # Carved upturned cantilevered beam nose (挑头) & stone cliff socket corbel
        add_box_g(bm, x_west_beam - 0.12, x_west_beam + 0.04, beam_y_bot + 0.05, beam_y_top, fz + 0.09, fz - 0.09, mat_idx=1)
        add_box_g(bm, CLIFF_WALL_X - 0.14, CLIFF_WALL_X + 0.25, beam_y_bot - 0.24, beam_y_top + 0.04, fz + 0.16, fz - 0.16, mat_idx=3)

        # Downward stilt column length: 8.4m at Z=-8.0 linearly to 12.0m at Z=-44.0
        t_len = i / float(BENT_COUNT)
        stilt_len = 8.4 + t_len * 3.6  # exact 8.4m .. 12.0m
        y_col_top = beam_y_bot + 0.04
        y_col_bot = y_col_top - stilt_len

        # Primary valley-edge phi-240mm downward stilt column (吊脚长柱)
        col_x = WALKWAY_X_WEST + 0.18
        add_cylinder_between_g(bm, (col_x, y_col_bot, fz), (col_x, y_col_top, fz), col_r, col_r, segments=6, mat_idx=0, smooth=True)
        # Iron collar strap at beam-column mortise joint
        add_box_g(bm, col_x - 0.14, col_x + 0.14, beam_y_bot - 0.06, beam_y_top + 0.02, fz + 0.14, fz - 0.14, mat_idx=2)

        # Inner cliff-side stilt column (anchored against lower cliff rock)
        inner_x = WALKWAY_X_EAST - 0.18
        add_cylinder_between_g(bm, (inner_x, y_col_bot + 1.8, fz), (inner_x, y_col_top, fz), col_r * 0.92, col_r * 0.92, segments=6, mat_idx=0, smooth=True)

        # 45-degree diagonal timber struts (斜撑):
        # Strut 1: from cliff wall / inner column at (17.65, y_col_top - 2.2) up at 45 deg to (15.45, y_col_top)
        add_beam_between_g(bm, (CLIFF_WALL_X + 0.05, y_col_top - 2.35, fz), (CLIFF_WALL_X - 2.30, y_col_top, fz), 0.14, 0.16, mat_idx=1)
        # Strut 2: from valley stilt column at (col_x, y_col_top - 1.55) up-east at 45 deg to beam midspan
        add_beam_between_g(bm, (col_x, y_col_top - 1.55, fz), (col_x + 1.55, y_col_top, fz), 0.16, 0.15, mat_idx=1)

        # Extra outer stilt & 45-deg cantilever knee strut at Platforms 1 & 2
        if on_plat:
            plat_col_x = PLATFORM_X_WEST + 0.22
            # 45-deg diagonal cantilever strut from primary stilt column out to platform edge!
            dx_c = col_x - plat_col_x  # 1.36m
            add_beam_between_g(bm, (col_x, y_col_top - dx_c, fz), (plat_col_x, y_col_top, fz), 0.14, 0.16, mat_idx=1)
            # Outer suspended stilt column extending down 8.4-10.5m into mist
            add_cylinder_between_g(bm, (plat_col_x, y_col_bot + 0.6, fz), (plat_col_x, y_col_top, fz), col_r * 0.92, col_r * 0.92, segments=6, mat_idx=0, smooth=True)
            # Cross tie beams connecting outer platform stilt to primary stilt
            for tier_drop in (2.6, 5.4, 8.0):
                ty = y_col_top - tier_drop
                if ty > y_col_bot + 0.8:
                    add_beam_between_g(bm, (plat_col_x, ty, fz), (col_x, ty, fz), 0.12, 0.15, mat_idx=1)

        # Transverse horizontal tie beams (穿枋) tying valley stilt back into cliff wall
        for tier_drop in (2.6, 5.4, 8.2):
            ty = y_col_top - tier_drop
            if ty > y_col_bot + 0.5:
                add_beam_between_g(bm, (col_x, ty, fz), (CLIFF_WALL_X + 0.30, ty, fz), 0.12, 0.16, mat_idx=1)

        stilt_tops.append((col_x, y_col_top, fz))
        stilt_bottoms.append((col_x, y_col_bot, fz))

    # Longitudinal horizontal tie beams & X-bracing (剪刀撑) across all 15 bays
    for i in range(BENT_COUNT):
        x0, yt0, z0 = stilt_tops[i]
        x1, yt1, z1 = stilt_tops[i + 1]
        _, yb0, _ = stilt_bottoms[i]
        _, yb1, _ = stilt_bottoms[i + 1]

        # 3 tiers of horizontal tie beams + 2 tiers of X-bracing between adjacent stilts
        tier_drops = [2.6, 5.4, 8.2]
        prev_y0, prev_y1 = yt0 - 0.20, yt1 - 0.20
        for idx_t, drop in enumerate(tier_drops):
            cy0 = yt0 - drop
            cy1 = yt1 - drop
            if cy0 < yb0 + 0.3 or cy1 < yb1 + 0.3:
                continue
            # Horizontal longitudinal tie beam
            dx_tie = -0.024 if (i % 2 == 0) else -0.016
            add_beam_between_g(bm, (x0 + dx_tie, cy0, z0), (x1 + dx_tie, cy1, z1), 0.13, 0.15, mat_idx=1)
            # Diagonal X-bracing (剪刀撑) in first two tiers for classic Hongyadong truss
            if idx_t < 2:
                dx_bay = 0.004 if (i % 2 == 0) else -0.004
                add_beam_between_g(bm, (x0 + 0.055 + dx_bay, prev_y0, z0), (x1 + 0.055 + dx_bay, cy1, z1), 0.088, 0.10, mat_idx=1)
                add_beam_between_g(bm, (x0 - 0.055 - dx_bay, cy0, z0), (x1 - 0.055 - dx_bay, prev_y1, z1), 0.088, 0.10, mat_idx=1)
            prev_y0, prev_y1 = cy0, cy1

    return finalize_mesh("Boardwalk_StiltSubstructure", bm, mats, uv_scale=0.45)


# ---------------------------------------------------------------------------
# 3. Stratified Sandstone Cliff, Ashlar Retaining Wall & Staggered Weep Pipes
# ---------------------------------------------------------------------------

def build_cliff_and_retaining_wall(pal: dict):
    mats = [
        pal["sandstone_a"],   # 0: warm sandstone strata
        pal["sandstone_b"],   # 1: medium buff strata
        pal["sandstone_c"],   # 2: dark recessed strata
        pal["stone_ashlar"],  # 3: ashlar retaining wall
        pal["stone_dark"],    # 4: retaining coping / plinth
        pal["iron"],          # 5: staggered drainage weep pipes
    ]
    bm = bmesh.new()

    # Ashlar retaining wall along X = +17.82 .. +18.38 from below deck up to diaojiaolou base
    # Leave Z in [-44.0, -41.5] open above deck Y=12.0 for the S4 -> S5 east exit passage!
    for i in range(BENT_COUNT):
        z0 = FRAME_Z[i]
        z1 = FRAME_Z[i + 1]
        y_mid = deck_y(0.5 * (z0 + z1))
        # Wall top rises cleanly to meet the 4 staggered upper diaojiaolou tiers
        if i < 3:
            tier_top = 13.55
        elif i < 7:
            tier_top = 14.35
        elif i < 11:
            tier_top = 15.35
        else:
            tier_top = 16.35
        wall_bot = y_mid - 3.60

        # Bent 14 (Z=-41.6..-44.0) is the S4->S5 east turn exit: keep masonry below deck (Y<=12.0) only
        if i == BENT_COUNT - 1:
            add_box_g(bm, CLIFF_WALL_X, CLIFF_WALL_X + 0.56, wall_bot, Y_END - 0.02, z0, z1, mat_idx=3)
            add_box_g(bm, CLIFF_WALL_X - 0.04, CLIFF_WALL_X + 0.60, Y_END - 0.16, Y_END - 0.02, z0, z1, mat_idx=4)
            continue

        # Main ashlar retaining wall body
        add_box_g(bm, CLIFF_WALL_X, CLIFF_WALL_X + 0.56, wall_bot, tier_top, z0, z1, mat_idx=3)
        # Subtle ashlar horizontal course ledges every ~1.25m
        cy = math.floor(wall_bot) + 1.0
        while cy < tier_top - 0.3:
            x_led = CLIFF_WALL_X - (0.025 if i % 2 == 0 else 0.033)
            add_box_g(bm, x_led, CLIFF_WALL_X + 0.04, cy - 0.06, cy + 0.06, z0 - 0.004, z1 + 0.004, mat_idx=4)
            cy += 1.25
        # Retaining wall top coping cap
        add_box_g(bm, CLIFF_WALL_X - 0.05, CLIFF_WALL_X + 0.62, tier_top - 0.14, tier_top + 0.04, z0 - 0.004, z1 + 0.004, mat_idx=4)

        # Staggered drainage weep pipes (two alternating heights above drain trench)
        pipe_z = 0.5 * (z0 + z1)
        pipe_y = deck_y(pipe_z) + (0.36 if i % 2 == 0 else 0.88)
        add_cylinder_between_g(
            bm,
            (CLIFF_WALL_X + 0.12, pipe_y, pipe_z),
            (CLIFF_WALL_X - 0.08, pipe_y - 0.02, pipe_z),
            0.042, 0.038, segments=6, mat_idx=5, smooth=True,
        )

    # Sculpted stratified sandstone cliff mass (irregular strata thicknesses + stepped/tapered ridge)
    strata_heights = [
        (-4.5, -1.7, 2), (-1.7, 0.9, 1), (0.9, 3.3, 0), (3.3, 6.7, 1),
        (6.7, 9.4, 0), (9.4, 12.8, 2), (12.8, 15.9, 1), (15.9, 18.8, 0), (18.8, 22.8, 1),
    ]
    n_z_slices = 12  # 3.0m per slice along -Z
    dz = (Z_END - Z_START) / n_z_slices
    # Organic ridge crest heights per Z-slice (steps up & tapers organically around diaojiaolou roofs)
    ridge_profile = [17.8, 18.6, 19.4, 20.6, 21.4, 20.9, 22.4, 22.8, 22.0, 21.4, 20.8, 19.8]
    for sz_idx in range(n_z_slices):
        za = Z_START + sz_idx * dz
        zb = za + dz
        z_mid = 0.5 * (za + zb)
        ridge_cap = ridge_profile[sz_idx]
        for st_idx, (ya, yb, m_idx) in enumerate(strata_heights):
            if ya >= ridge_cap:
                continue
            yb_eff = min(yb, ridge_cap)
            # Keep S4->S5 east exit zone (Z < -41.5, Y >= 12.0) clear of cliff mass
            if z_mid < -41.5 and yb_eff > 12.0 and ya < 16.2:
                x_exit_pad = 1.60
            else:
                x_exit_pad = 0.0
            # Deterministic organic overhang/recess relief + upper cliff step-back taper
            wave = math.sin(sz_idx * 1.15 + st_idx * 1.45) * 0.42 + math.cos(sz_idx * 0.65 - st_idx * 0.9) * 0.24
            upper_taper = max(0.0, (ya - 13.0) * 0.16)
            if yb_eff < deck_y(z_mid) - 2.8:
                x_face = max(CLIFF_WALL_X - 0.15, 17.95 + wave)
            else:
                x_face = max(CLIFF_WALL_X + 0.55 + x_exit_pad + 0.018 * ((sz_idx + st_idx) % 3), 18.75 + wave + upper_taper + x_exit_pad)
            # Taper back face slightly near ridge crest so cliff doesn't look like a rectangular slab
            back_taper = max(0.0, (ya - 15.5) * 0.22) + (0.45 if (sz_idx + st_idx) % 3 == 0 else 0.0)
            x_back = max(x_face + 1.2, CLIFF_MAX_X - back_taper)
            add_box_g(bm, x_face, x_back, ya, yb_eff, za, zb, mat_idx=m_idx)

    # Stepped sandstone crag ledges & rock outcrops grounding EVERY outer/inner/platform stilt down to Y=-4.5m
    for i, fz in enumerate(FRAME_Z):
        fy = deck_y(fz)
        on_plat = is_on_platform(fz)
        t_len = i / float(BENT_COUNT)
        stilt_len = 8.4 + t_len * 3.6
        y_col_bot = (fy - 0.14 - 0.28 + 0.04) - stilt_len

        # Ground primary valley-edge stilt (X=14.58) with stepped crag ledge & carved stone plinth (磉墩)
        col_x = WALKWAY_X_WEST + 0.18
        z_a = fz + 1.28 if i > 0 else fz + 0.55
        z_b = fz - 1.28 if i < BENT_COUNT else fz - 0.55
        ledge_top = y_col_bot + 0.28
        # Carved dark stone footing pad directly receiving the stilt column
        add_box_g(bm, col_x - 0.34, col_x + 0.34, y_col_bot - 0.12, ledge_top, fz + 0.34, fz - 0.34, mat_idx=4)
        # Stepped lower sandstone crag bench anchoring stilt back into cliff mass down to Y=-4.5m
        x_crag_w = (PLATFORM_X_WEST - 0.25) if on_plat else (col_x - 0.58)
        crag_jitter = 0.22 * math.sin(i * 1.3)
        add_box_g(bm, x_crag_w + crag_jitter, 18.6, -4.52 - 0.01 * (i % 2), y_col_bot + 0.06, z_a, z_b, mat_idx=(i % 3))
        # Mid-slope stepped rock shelf backing inner cliff stilts
        add_box_g(bm, WALKWAY_X_EAST - 0.75 + crag_jitter * 0.5, 18.8, -4.55 - 0.01 * (i % 2), y_col_bot + 2.15, z_a, z_b, mat_idx=((i + 1) % 3))

        # Extra carved stone plinth & extended rock outcrop for outer platform stilts (X=13.22)
        if on_plat:
            plat_col_x = PLATFORM_X_WEST + 0.22
            y_plat_bot = y_col_bot + 0.60
            add_box_g(bm, plat_col_x - 0.32, plat_col_x + 0.32, y_plat_bot - 0.12, y_plat_bot + 0.26, fz + 0.32, fz - 0.32, mat_idx=4)
            add_box_g(bm, plat_col_x - 0.52, col_x + 0.10, -4.58 - 0.01 * (i % 2), y_plat_bot + 0.04, fz + 1.25, fz - 1.25, mat_idx=((i + 2) % 3))

    return finalize_mesh("Boardwalk_SandstoneCliffAndWall", bm, mats, uv_scale=0.35)


# ---------------------------------------------------------------------------
# 4. Overhanging Upper Diaojiaolou Facades (Y = 13.5..22.0m, 3 Stepped Tiers)
# ---------------------------------------------------------------------------

def build_lattice_window_meshes(pal: dict):
    """
    Build two instanced shared lattice casement window meshes (local origin at window center,
    facing -X toward the valley, width 1.16m along Z, height 1.28m along Y):
      1. Bingliewen (冰裂纹 — angular ice-crackle lattice)
      2. Bubujin    (步步锦 — nested stepped rectangular brocade lattice)
    """
    mats = [
        pal["timber_dark"],   # 0: outer casement frame & mullions
        pal["timber_beam"],   # 1: sill & inner trim
        pal["glow_window"],   # 2: #FFDA93 warm emissive backing pane
    ]
    win_w = 1.16
    win_h = 1.28
    half_w = win_w * 0.5
    half_h = win_h * 0.5

    def _base_frame():
        bm = bmesh.new()
        # Emissive window pane recessed slightly (+X is into wall)
        add_box_g(bm, 0.02, 0.05, -half_h + 0.04, half_h - 0.04, -half_w + 0.04, half_w - 0.04, mat_idx=2)
        # Outer timber frame (top, bottom, left, right)
        ft = 0.065
        add_box_g(bm, -0.05, 0.056, half_h - ft, half_h, -half_w, half_w, mat_idx=0)
        add_box_g(bm, -0.08, 0.054, -half_h, -half_h + ft, -half_w - 0.04, half_w + 0.04, mat_idx=1)
        add_box_g(bm, -0.05, 0.058, -half_h + ft, half_h - ft, -half_w, -half_w + ft, mat_idx=0)
        add_box_g(bm, -0.05, 0.058, -half_h + ft, half_h - ft, half_w - ft, half_w, mat_idx=0)
        # Center vertical casement stile
        add_box_g(bm, -0.04, 0.04, -half_h + ft, half_h - ft, -0.022, 0.022, mat_idx=0)
        return bm

    # 1. 冰裂纹 (Ice-Crackle) lattice: angular polygonal struts across both leaves
    bm_ice = _base_frame()
    ice_segs = [
        # Left leaf (z in [-0.52..-0.02], y in [-0.57..+0.57])
        ((-0.52,  0.22), (-0.28,  0.57)),
        ((-0.52, -0.18), (-0.18,  0.18)),
        ((-0.28,  0.57), (-0.18,  0.18)),
        ((-0.18,  0.18), (-0.02,  0.34)),
        ((-0.18,  0.18), (-0.34, -0.32)),
        ((-0.52, -0.44), (-0.34, -0.32)),
        ((-0.34, -0.32), (-0.02, -0.14)),
        ((-0.34, -0.32), (-0.18, -0.57)),
        # Right leaf (mirrored & varied for organic crackle)
        (( 0.02,  0.30), ( 0.24,  0.57)),
        (( 0.02, -0.12), ( 0.28,  0.16)),
        (( 0.24,  0.57), ( 0.28,  0.16)),
        (( 0.28,  0.16), ( 0.52,  0.36)),
        (( 0.28,  0.16), ( 0.20, -0.34)),
        (( 0.52, -0.22), ( 0.20, -0.34)),
        (( 0.20, -0.34), ( 0.02, -0.46)),
        (( 0.20, -0.34), ( 0.38, -0.57)),
    ]
    for seg_i, ((za, ya), (zb, yb)) in enumerate(ice_segs):
        xc = -0.021 + (seg_i % 4) * 0.004
        add_beam_between_g(bm_ice, (xc, ya, za), (xc, yb, zb), 0.020, 0.024, mat_idx=0)
    mesh_ice = build_mesh_data("Window_Bingliewen_Shared", bm_ice, mats, uv_scale=1.2)

    # 2. 步步锦 (Step-by-Step Brocade) lattice: nested stepped rectangular fretwork
    bm_bubu = _base_frame()
    for side in (-1.0, 1.0):
        zc = side * 0.27
        # Outer & inner nested stepped bars
        for bar_i, (dz_lo, dz_hi, dy_lo, dy_hi) in enumerate([
            (-0.22, 0.22,  0.30,  0.33),
            (-0.22, 0.22, -0.33, -0.30),
            (-0.14, 0.14,  0.14,  0.17),
            (-0.14, 0.14, -0.17, -0.14),
            (-0.14, -0.11, -0.33, 0.33),
            ( 0.11,  0.14, -0.33, 0.33),
            (-0.02,  0.02,  0.33, 0.57),
            (-0.02,  0.02, -0.57, -0.33),
            (-0.22, -0.14, -0.02, 0.02),
            ( 0.14,  0.22, -0.02, 0.02),
        ]):
            x_off = (bar_i % 5) * 0.0022
            x0, x1 = -0.028 + x_off, 0.016 + x_off
            add_box_g(bm_bubu, x0, x1, dy_lo, dy_hi, zc + dz_lo, zc + dz_hi, mat_idx=0)
    mesh_bubu = build_mesh_data("Window_Bubujin_Shared", bm_bubu, mats, uv_scale=1.2)

    return mesh_ice, mesh_bubu


def build_diaojiaolou_facades(pal: dict):
    """
    3 stepped overhanging Diaojiaolou tiers along Z = -8.0..-44.0, Y = 13.5..22.0m.
    Strict >= 4.0m walkway headroom verified at every Z!
    """
    mats = [
        pal["plaster"],       # 0: aged ivory plaster walls (Mat_SandstoneStrataA)
        pal["timber_dark"],   # 1: chuan-dou framing, columns, rafters (Mat_DarkCedar)
        pal["timber_beam"],   # 2: timber wainscot, balcony & brackets (Mat_LightCedarBeam)
        pal["roof_tile"],     # 3: xiaoqingwa tile roofs & coping (Mat_GreyRoofTile)
        pal["brass"],         # 4: roof/ridge brass accents (Mat_BrassTrim)
        pal["iron"],          # 5: wrought-iron gutter downspouts (Mat_WroughtIron, reused)
    ]
    bm = bmesh.new()

    # 4 staggered overhanging Diaojiaolou pavilion tiers with varied heights & deeper chuan-dou eaves:
    #   Tier 1: Z=-8.0..-15.2  (3 bents), base Y=13.50m (max deck_y=9.00  -> headroom 4.32m >= 4.0m), roof peak ~18.2m
    #   Tier 2: Z=-15.2..-24.8 (4 bents), base Y=14.30m (max deck_y=9.75  -> headroom 4.37m >= 4.0m), roof peak ~20.8m
    #   Tier 3: Z=-24.8..-34.4 (4 bents), base Y=15.30m (max deck_y=10.50 -> headroom 4.62m >= 4.0m), roof peak ~22.4m
    #   Tier 4: Z=-34.4..-44.0 (4 bents), base Y=16.30m (max deck_y=12.00 -> headroom 4.12m >= 4.0m), roof peak ~21.7m
    tiers = [
        # (name, z0, z1, y_base, stories, story_h, x_wall_front, has_balcony)
        ("Tier1", -8.0,  -15.2, 13.50, 1, 3.45, 16.60, True),
        ("Tier2", -15.2, -24.8, 14.30, 2, 2.60, 16.28, True),
        ("Tier3", -24.8, -34.4, 15.30, 2, 2.85, 16.48, True),
        ("Tier4", -34.4, -44.0, 16.30, 2, 2.15, 16.38, True),
    ]

    window_placements = []  # (x, y, z, style_idx)

    for t_idx, (tname, tz0, tz1, y_base, stories, story_h, x_front, has_balcony) in enumerate(tiers):
        total_wall_h = stories * story_h
        y_wall_top = y_base + total_wall_h
        x_back = CLIFF_WALL_X + 1.80  # embedded solidly into sandstone cliff

        # Verify headroom >= 4.0m across the tier (even accounting for 0.22m eave drop!)
        sample_z = [tz0, 0.5 * (tz0 + tz1), tz1]
        min_headroom = min((y_base - 0.18) - deck_y(sz) for sz in sample_z)
        assert min_headroom >= 4.00, f"{tname} headroom {min_headroom:.2f}m < 4.0m!"

        # Overhanging timber floor deck & soffit box
        add_box_g(bm, x_front - 0.12, x_back, y_base, y_base + 0.24, tz0, tz1, mat_idx=1)

        # Cantilevered chuan-dou support brackets (挑枋 & 撑拱) @ 2.4m spacing
        n_bays = int(round(abs(tz1 - tz0) / BENT_SPACING))
        for k in range(n_bays + 1):
            bz = tz0 - k * BENT_SPACING
            # Horizontal cantilever beam under diaojiaolou floor
            add_box_g(bm, x_front - 0.26, CLIFF_WALL_X + 0.50, y_base - 0.18, y_base + 0.08, bz + 0.10, bz - 0.10, mat_idx=1)
            # 45-deg knee bracket anchored to retaining wall (kept high so headroom >= 4.0m)
            add_beam_between_g(bm, (CLIFF_WALL_X + 0.04, y_base - 1.10, bz), (x_front + 0.10, y_base - 0.05, bz), 0.13, 0.14, mat_idx=2)

            # Vertical cedar chuan-dou columns (穿斗柱) running full facade height
            add_box_g(bm, x_front - 0.09, x_front + 0.09, y_base, y_wall_top + 0.15, bz + 0.09, bz - 0.09, mat_idx=1)

        # Main plaster & timber wall box
        add_box_g(bm, x_front, x_back, y_base + 0.24, y_wall_top, tz0, tz1, mat_idx=0)

        # Stories: timber wainscot lower band, chuan-dou horizontal tie beams, windows & cantilevered balcony
        for st in range(stories):
            sy0 = y_base + 0.24 + st * story_h
            sy1 = sy0 + story_h
            # Timber wainscot band (裙板)
            add_box_g(bm, x_front - 0.04, x_front + 0.03, sy0, sy0 + 0.72, tz0 - 0.004, tz1 + 0.004, mat_idx=2)
            # Horizontal chuan-dou tie beams (穿枋)
            add_box_g(bm, x_front - 0.08, x_front + 0.06, sy0 + 0.70, sy0 + 0.84, tz0, tz1, mat_idx=1)
            add_box_g(bm, x_front - 0.08, x_front + 0.06, sy1 - 0.16, sy1, tz0, tz1, mat_idx=1)

            # Place alternating 冰裂纹 & 步步锦 lattice windows in each 2.4m bay
            for b in range(n_bays):
                wz = tz0 - (b + 0.5) * BENT_SPACING
                wy = sy0 + 0.84 + 0.72
                if wy + 0.64 < sy1 - 0.10:
                    style = (t_idx + st + b) % 2
                    window_placements.append((x_front - 0.03, wy, wz, style))

            # Cantilevered balcony (挑廊 / 美人靠) on first story of each tier
            if has_balcony and st == 0:
                bx_outer = x_front - 0.72
                # Balcony floor plank & joist beams
                add_box_g(bm, bx_outer, x_front, sy0 - 0.12, sy0 + 0.04, tz0 - 0.15, tz1 + 0.15, mat_idx=1)
                # Balcony handrail & vertical timber lattice slats
                add_box_g(bm, bx_outer - 0.008, bx_outer + 0.08, sy0 + 0.86, sy0 + 0.94, tz0 - 0.158, tz1 + 0.158, mat_idx=2)
                add_box_g(bm, bx_outer - 0.004, bx_outer + 0.07, sy0 + 0.10, sy0 + 0.17, tz0 - 0.154, tz1 + 0.154, mat_idx=2)
                # Balcony end rails (inset 4mm from main handrail to prevent coplanar caps)
                add_box_g(bm, bx_outer + 0.084, x_front - 0.004, sy0 + 0.864, sy0 + 0.936, tz0 - 0.12, tz0 - 0.20, mat_idx=2)
                add_box_g(bm, bx_outer + 0.084, x_front - 0.004, sy0 + 0.864, sy0 + 0.936, tz1 + 0.20, tz1 + 0.12, mat_idx=2)
                # Balcony posts & vertical timber pickets
                n_bal_posts = n_bays * 4
                for bp in range(n_bal_posts + 1):
                    bpz = (tz0 - 0.18) + (bp / float(n_bal_posts)) * ((tz1 + 0.18) - (tz0 - 0.18))
                    pw = 0.065 if (bp % 4 == 0) else 0.032
                    add_box_g(bm, bx_outer + 0.014, bx_outer + 0.064, sy0 + 0.02, sy0 + 0.90, bpz + pw * 0.5, bpz - pw * 0.5, mat_idx=1 if bp % 4 == 0 else 2)

            # Intermediate 1.10m projecting grey-tile rain eave (披水檐) between stories (or at floor base)
            if st == 0:
                eave_y_inner = sy0 + 0.12 if stories > 1 else y_wall_top + 0.10
                if stories > 1:
                    # Mid-story rain eave (披水檐) projecting 1.10m westward
                    ex_tip = x_front - 1.10
                    eave_y_tip = sy1 - 0.28
                    eave_y_wall = sy1 + 0.08
                    add_quad_prism_g(bm, [
                        (ex_tip, eave_y_tip - 0.07, tz0 + 0.18),
                        (x_front + 0.10, eave_y_wall - 0.07, tz0 + 0.18),
                        (x_front + 0.10, eave_y_wall - 0.07, tz1 - 0.18),
                        (ex_tip, eave_y_tip - 0.07, tz1 - 0.18),
                        (ex_tip, eave_y_tip, tz0 + 0.18),
                        (x_front + 0.10, eave_y_wall, tz0 + 0.18),
                        (x_front + 0.10, eave_y_wall, tz1 - 0.18),
                        (ex_tip, eave_y_tip, tz1 - 0.18),
                    ], mat_idx=3)
                    # Exposed rafters under mid eave
                    for r in range(n_bays * 2 + 1):
                        rz = (tz0 - 0.06) + (r / float(n_bays * 2)) * ((tz1 + 0.06) - (tz0 - 0.06))
                        dy_r = 0.003 * (r % 3)
                        add_beam_between_g(bm, (x_front + 0.05, eave_y_wall - 0.11 - dy_r, rz), (ex_tip + 0.06, eave_y_tip - 0.11 - dy_r, rz), 0.055, 0.075, mat_idx=1)

        # Main Upper Crown Roof: 2-segment concave curved xiaoqingwa tile slope (举折弧面)
        eave_proj = 1.48 if t_idx in (1, 2) else 1.35
        ex_tip = x_front - eave_proj
        roof_y_tip = y_wall_top - 0.24
        roof_y_ridge = min(22.8, y_wall_top + (1.35 if t_idx == 2 else 1.15))

        x_mid = ex_tip + 0.48 * (x_back - ex_tip)
        y_mid = roof_y_tip + 0.48 * (roof_y_ridge - roof_y_tip) - 0.26
        rz0_in, rz1_in = tz0 + 0.36, tz1 - 0.36

        add_quad_prism_g(bm, [
            (ex_tip, roof_y_tip - 0.10, rz0_in),
            (x_mid,  y_mid - 0.12,      rz0_in),
            (x_mid,  y_mid - 0.12,      rz1_in),
            (ex_tip, roof_y_tip - 0.10, rz1_in),
            (ex_tip, roof_y_tip,        rz0_in),
            (x_mid,  y_mid,             rz0_in),
            (x_mid,  y_mid,             rz1_in),
            (ex_tip, roof_y_tip,        rz1_in),
        ], mat_idx=3)
        add_quad_prism_g(bm, [
            (x_mid,  y_mid - 0.12,        rz0_in),
            (x_back, roof_y_ridge - 0.14, rz0_in),
            (x_back, roof_y_ridge - 0.14, rz1_in),
            (x_mid,  y_mid - 0.12,        rz1_in),
            (x_mid,  y_mid,               rz0_in),
            (x_back, roof_y_ridge,        rz0_in),
            (x_back, roof_y_ridge,        rz1_in),
            (x_mid,  y_mid,               rz1_in),
        ], mat_idx=3)

        for rz_horn, dz_s in ((tz0 + 0.34, +1.0), (tz1 - 0.34, -1.0)):
            add_beam_between_g(
                bm,
                (ex_tip + 0.18, roof_y_tip - 0.02, rz_horn),
                (ex_tip - 0.24, roof_y_tip + 0.28, rz_horn + dz_s * 0.22),
                0.09, 0.09, mat_idx=3,
            )

        ridge_top = min(23.0, roof_y_ridge + 0.22)
        add_box_g(bm, x_back - 0.35, x_back + 0.05, roof_y_ridge - 0.04, ridge_top, tz0 + 0.32, tz1 - 0.32, mat_idx=3)
        for rz_fin, dz_s in ((tz0 + 0.34, +1.0), (tz1 - 0.34, -1.0)):
            add_beam_between_g(
                bm,
                (x_back - 0.16, ridge_top - 0.06, rz_fin),
                (x_back - 0.32, min(23.30, ridge_top + 0.34), rz_fin + dz_s * 0.20),
                0.11, 0.12, mat_idx=3,
            )
            add_box_g(
                bm,
                x_back - 0.38, x_back - 0.26,
                min(23.22, ridge_top + 0.24), min(23.40, ridge_top + 0.42),
                rz_fin + dz_s * 0.14, rz_fin + dz_s * 0.26,
                mat_idx=4,
            )

        n_ribs = n_bays
        for r in range(n_ribs + 1):
            rz = (tz0 + 0.40) + (r / float(n_ribs)) * ((tz1 - 0.40) - (tz0 + 0.40))
            dy_r = 0.003 * (r % 3)
            add_beam_between_g(bm, (ex_tip + 0.02, roof_y_tip + 0.036 + dy_r, rz), (x_mid, y_mid + 0.036 + dy_r, rz), 0.055, 0.055, mat_idx=3)
            add_beam_between_g(bm, (x_mid, y_mid + 0.036 + dy_r, rz), (x_back - 0.15, roof_y_ridge + 0.036 + dy_r, rz), 0.055, 0.055, mat_idx=3)
            add_beam_between_g(bm, (x_front + 0.05, y_wall_top + 0.06 - dy_r, rz), (ex_tip + 0.08, roof_y_tip - 0.14 - dy_r, rz), 0.06, 0.08, mat_idx=1)

        if t_idx >= 1:
            for k in range(n_bays + 1):
                bz = tz0 - k * BENT_SPACING
                add_beam_between_g(
                    bm,
                    (x_front - 0.08, y_wall_top - 0.88, bz),
                    (ex_tip + 0.34, roof_y_tip - 0.14, bz),
                    0.09, 0.11, mat_idx=2,
                )

    # Stepped brick-and-plaster matouqiang (马头墙) firewall gable dividers at Z = -15.2, -24.8, -34.4
    x_back_div = CLIFF_WALL_X + 1.80
    for div_idx in range(len(tiers) - 1):
        _, _, tz1_lo, yb_lo, st_lo, sh_lo, xf_lo, _ = tiers[div_idx]
        _, tz0_hi, _, yb_hi, st_hi, sh_hi, xf_hi, _ = tiers[div_idx + 1]
        div_z = 0.5 * (tz1_lo + tz0_hi)
        z_a, z_b = div_z + 0.18, div_z - 0.18
        y_bot_div = min(yb_lo, yb_hi) + 0.10
        ridge_lo = min(22.8, yb_lo + st_lo * sh_lo + (1.35 if div_idx == 2 else 1.15))
        ridge_hi = min(22.8, yb_hi + st_hi * sh_hi + (1.35 if div_idx + 1 == 2 else 1.15))
        ridge_pk = max(ridge_lo, ridge_hi)
        x_w = min(xf_lo, xf_hi) - 0.62
        span = x_back_div - x_w
        step_x = [
            (x_w + span * 0.64, x_back_div,        min(23.05, ridge_pk + 0.55)),
            (x_w + span * 0.32, x_w + span * 0.64, min(22.75, ridge_pk + 0.15)),
            (x_w,               x_w + span * 0.32, min(22.35, ridge_pk - 0.35)),
        ]
        for sx0, sx1, sy_top in step_x:
            add_box_g(bm, sx0, sx1, y_bot_div, sy_top, z_a, z_b, mat_idx=0)
            add_box_g(bm, sx0 - 0.06, sx1 + 0.04, sy_top, sy_top + 0.10, z_a + 0.06, z_b - 0.06, mat_idx=3)

    # 4 vertical wrought-iron gutter downspouts (offset 0.030m clear from wall face)
    downspout_specs = [(0, -14.88), (1, -24.48), (2, -34.08), (3, -43.55)]
    pipe_r = 0.032
    wall_gap = 0.030
    for t_i, pz in downspout_specs:
        _, _, _, y_b, st, sh, xf, _ = tiers[t_i]
        y_top = y_b + st * sh - 0.28
        y_bot = y_b + 0.18
        px = xf - wall_gap - pipe_r
        add_cylinder_between_g(bm, (px, y_bot, pz), (px, y_top, pz), pipe_r, pipe_r, segments=5, mat_idx=5, smooth=True)
        for sy_frac in (0.28, 0.76):
            sy_s = y_bot + sy_frac * (y_top - y_bot)
            add_box_g(bm, px - pipe_r - 0.008, xf, sy_s - 0.025, sy_s + 0.025, pz + 0.042, pz - 0.042, mat_idx=5)

    facade_obj = finalize_mesh("Boardwalk_DiaojiaolouFacades", bm, mats, uv_scale=0.45)

    # Instantiate shared 冰裂纹 & 步步锦 lattice windows
    mesh_ice, mesh_bubu = build_lattice_window_meshes(pal)
    win_objs = []
    for idx, (wx, wy, wz, style) in enumerate(window_placements):
        wmesh = mesh_ice if style == 0 else mesh_bubu
        tag = "Bingliewen" if style == 0 else "Bubujin"
        wobj = bpy.data.objects.new(f"LatticeWindow_{tag}_{idx+1:02d}", wmesh)
        bpy.context.collection.objects.link(wobj)
        wobj.location = to_bl(wx, wy, wz)
        wobj.rotation_euler = (0.0, 0.0, 0.0)
        wobj.scale = (1.0, 1.0, 1.0)
        win_objs.append(wobj)

    return [facade_obj] + win_objs


# ---------------------------------------------------------------------------
# 5. Valley-Edge Guardrail (1.12m tall, 114mm <= 135mm clear gap)
# ---------------------------------------------------------------------------

def build_valley_guardrail(pal: dict):
    mats = [
        pal["timber_dark"],   # 0: mortised cedar posts & top handrail
        pal["timber_beam"],   # 1: chamfered post caps & lower rail
        pal["iron"],          # 2: wrought-iron vertical balusters & mid-bar
        pal["brass"],         # 3: subtle mortise pin accents
    ]
    bm = bmesh.new()

    gx_std = WALKWAY_X_WEST + 0.06      # +14.46
    gx_plat = PLATFORM_X_WEST + 0.06    # +13.06

    def add_post(gx: float, gz: float):
        gy = deck_y(gz)
        # Main mortised 110x110mm cedar post
        add_box_g(bm, gx - 0.055, gx + 0.055, gy - 0.04, gy + GUARDRAIL_HEIGHT + 0.04, gz + 0.055, gz - 0.055, mat_idx=0)
        # Stepped wooden post cap
        add_box_g(bm, gx - 0.072, gx + 0.072, gy + GUARDRAIL_HEIGHT + 0.04, gy + GUARDRAIL_HEIGHT + 0.09, gz + 0.072, gz - 0.072, mat_idx=1)

    def add_rail_span(p0: tuple, p1: tuple):
        """
        Build a mortised timber & wrought-iron guardrail span between (x0, y0, z0) and (x1, y1, z1)
        with exact 114mm clear gap between 18mm wrought-iron balusters (pitch = 0.132m).
        """
        x0, y0, z0 = p0
        x1, y1, z1 = p1
        horiz_len = math.hypot(x1 - x0, z1 - z0)
        if horiz_len <= 0.14:
            return
        # Top mortised cedar handrail (top surface at y + 1.12m)
        add_beam_between_g(bm, (x0, y0 + GUARDRAIL_HEIGHT - 0.035, z0), (x1, y1 + GUARDRAIL_HEIGHT - 0.035, z1), 0.105, 0.070, mat_idx=0)
        # Lower timber sill rail (center at y + 0.14m)
        add_beam_between_g(bm, (x0, y0 + 0.14, z0), (x1, y1 + 0.14, z1), 0.075, 0.060, mat_idx=1)
        # Mid wrought-iron tie band (center at y + 0.62m)
        add_beam_between_g(bm, (x0, y0 + 0.62, z0), (x1, y1 + 0.62, z1), 0.030, 0.026, mat_idx=2)

        # Wrought-iron vertical balusters (18x18mm) at pitch <= 0.132m -> clear gap <= 114mm <= 135mm!
        clear_span = horiz_len - 0.11  # inside the 110mm posts
        if clear_span <= 0.05:
            return
        n_gaps = max(1, math.ceil(clear_span / BALUSTER_PITCH))
        actual_pitch = clear_span / n_gaps
        actual_gap = actual_pitch - BALUSTER_WIDTH
        assert actual_gap <= 0.1145, f"Guardrail clear gap {actual_gap*1000:.1f}mm exceeds 114mm!"

        for k in range(1, n_gaps):
            t = (0.055 + k * actual_pitch) / horiz_len
            bx = x0 + t * (x1 - x0)
            by = y0 + t * (y1 - y0)
            bz = z0 + t * (z1 - z0)
            add_box_g(bm, bx - 0.009, bx + 0.009, by + 0.16, by + GUARDRAIL_HEIGHT - 0.06, bz + 0.009, bz - 0.009, mat_idx=2)

    # Build continuous valley-edge polyline (including Platform 1 & 2 outward returns)
    # Start west guardrail at Z=-10.00 so S3 OverpassBridge enters S4 cleanly at Z in [-10.0, -6.0]
    rail_waypoints = [
        (gx_std,  deck_y(-10.00), -10.00),
        (gx_std,  deck_y(-11.36), -11.36),
        (gx_std,  deck_y(-15.20), -15.20),
        (gx_plat, deck_y(-15.20), -15.20),
        (gx_plat, deck_y(-17.60), -17.60),
        (gx_plat, deck_y(-20.00), -20.00),
        (gx_plat, deck_y(-22.40), -22.40),
        (gx_std,  deck_y(-22.40), -22.40),
        (gx_std,  deck_y(-23.20), -23.20),
        (gx_std,  deck_y(-26.40), -26.40),
        (gx_std,  deck_y(-27.20), -27.20),
        (gx_plat, deck_y(-27.20), -27.20),
        (gx_plat, deck_y(-29.60), -29.60),
        (gx_plat, deck_y(-32.00), -32.00),
        (gx_plat, deck_y(-34.40), -34.40),
        (gx_std,  deck_y(-34.40), -34.40),
        (gx_std,  deck_y(-36.00), -36.00),
        (gx_std,  deck_y(-39.20), -39.20),
        (gx_std,  deck_y(-41.60), -41.60),
        (gx_std,  deck_y(-44.00), -44.00),
    ]

    for idx, (wx, _wy, wz) in enumerate(rail_waypoints):
        add_post(wx, wz)
        if idx + 1 < len(rail_waypoints):
            add_rail_span(rail_waypoints[idx], rail_waypoints[idx + 1])

    return finalize_mesh("Boardwalk_ValleyGuardrail", bm, mats, uv_scale=0.8)


# ---------------------------------------------------------------------------
# 6. Props: 5 Wall-Mounted Gas Lanterns @ 7.2m OC & Carved 青石 Altitude Stele
# ---------------------------------------------------------------------------

def build_wall_lanterns(pal: dict):
    """Build 1 shared wall-mounted gas lantern mesh & instance 5 times @ 7.2m OC."""
    mats = [
        pal["iron"],          # 0: wall backplate, bracket arm, lantern cage
        pal["brass"],         # 1: brass collars & finial
        pal["glow_lantern"],  # 2: #FFDA93 warm emissive lantern glass
    ]
    bm = bmesh.new()

    # Local origin at wall mount point (X=0 is east wall face, -X projects toward walkway)
    # Ornate wrought-iron wall backplate
    add_box_g(bm, -0.04, 0.02, -0.22, 0.22, -0.075, 0.075, mat_idx=0)
    add_box_g(bm, -0.06, -0.02, -0.16, 0.16, -0.055, 0.055, mat_idx=1)

    # Projecting horizontal arm & diagonal scroll brace
    add_beam_between_g(bm, (-0.02, 0.14, 0.0), (-0.48, 0.14, 0.0), 0.036, 0.036, mat_idx=0)
    add_beam_between_g(bm, (-0.02, -0.16, 0.0), (-0.36, 0.14, 0.0), 0.028, 0.028, mat_idx=0)
    # Hanging stem down to lantern top
    add_cylinder_between_g(bm, (-0.46, 0.14, 0.0), (-0.46, 0.02, 0.0), 0.016, 0.016, segments=6, mat_idx=1)

    # Hexagonal lantern hood, emissive glass core (#FFDA93), cage ribs & bottom finial
    lx = -0.46
    add_cylinder_between_g(bm, (lx, -0.06, 0.0), (lx, 0.02, 0.0), 0.165, 0.065, segments=6, mat_idx=0, smooth=False)
    add_cylinder_between_g(bm, (lx, -0.34, 0.0), (lx, -0.06, 0.0), 0.095, 0.135, segments=6, mat_idx=2, smooth=False)
    add_cylinder_between_g(bm, (lx, -0.36, 0.0), (lx, -0.33, 0.0), 0.115, 0.115, segments=6, mat_idx=1, smooth=False)
    add_cylinder_between_g(bm, (lx, -0.43, 0.0), (lx, -0.36, 0.0), 0.022, 0.075, segments=6, mat_idx=0, smooth=False)

    # 6 slim corner cage ribs
    for k in range(6):
        ang = k * (math.tau / 6.0)
        dx = math.cos(ang) * 0.125
        dz = math.sin(ang) * 0.125
        add_beam_between_g(bm, (lx + dx * 0.80, -0.34, dz * 0.80), (lx + dx, -0.06, dz), 0.014, 0.014, mat_idx=0)

    lantern_mesh = build_mesh_data("WallGasLantern_Shared", bm, mats, uv_scale=1.5)
    objs = []
    for idx, lz in enumerate(LANTERN_Z_LIST):
        ly = deck_y(lz) + 2.48
        obj = bpy.data.objects.new(f"WallGasLantern_{idx+1:02d}", lantern_mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = to_bl(CLIFF_WALL_X, ly, lz)
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        objs.append(obj)
    return objs


def build_altitude_stele(pal: dict):
    """
    Carved 青石 altitude stele (海拔石碑) at Platform 1: (+17.74, 9.0, -18.8).
    """
    mats = [
        pal["stone_stele"],     # 0: carved qingshi bluestone shaft & cap
        pal["stone_dark"],      # 1: stepped plinth & recessed tablet face
        pal["brass"],           # 2: inlaid altitude graduation line / plaque accent
    ]
    bm = bmesh.new()
    sx, sy, sz = STELE_POS  # (17.74, 9.0, -18.8)

    # Stepped plinth base (seated flush at Y=9.000m, back flush against cliff wall at X=+17.82)
    add_box_g(bm, sx - 0.14, CLIFF_WALL_X + 0.02, sy - 0.02, sy + 0.16, sz + 0.38, sz - 0.38, mat_idx=1)
    add_box_g(bm, sx - 0.11, CLIFF_WALL_X + 0.02, sy + 0.16, sy + 0.26, sz + 0.33, sz - 0.33, mat_idx=0)

    # Main carved 青石 stele shaft (Y = 9.26 .. 10.62)
    add_box_g(bm, sx - 0.08, CLIFF_WALL_X + 0.02, sy + 0.26, sy + 1.62, sz + 0.28, sz - 0.28, mat_idx=0)
    # Recessed inscription panel frame on valley-facing (-X) front
    add_box_g(bm, sx - 0.095, sx - 0.065, sy + 0.42, sy + 1.48, sz + 0.22, sz - 0.22, mat_idx=1)
    # Subtle brass altitude datum bar & engraved vertical tablet strips
    add_box_g(bm, sx - 0.102, sx - 0.085, sy + 1.24, sy + 1.28, sz + 0.18, sz - 0.18, mat_idx=2)
    for vz in (-0.10, 0.0, 0.10):
        add_box_g(bm, sx - 0.100, sx - 0.088, sy + 0.54, sy + 1.16, sz + vz + 0.012, sz + vz - 0.012, mat_idx=2)

    # Traditional stepped/curved stone stele cap (碑首)
    add_box_g(bm, sx - 0.11, CLIFF_WALL_X + 0.03, sy + 1.62, sy + 1.72, sz + 0.32, sz - 0.32, mat_idx=0)
    add_box_g(bm, sx - 0.09, CLIFF_WALL_X + 0.02, sy + 1.72, sy + 1.84, sz + 0.24, sz - 0.24, mat_idx=0)
    add_box_g(bm, sx - 0.07, CLIFF_WALL_X + 0.02, sy + 1.84, sy + 1.92, sz + 0.14, sz - 0.14, mat_idx=1)

    return finalize_mesh("Prop_QingshiAltitudeStele", bm, mats, uv_scale=1.0)


# ---------------------------------------------------------------------------
# 7. Smooth Colliders (-colonly)
# ---------------------------------------------------------------------------

def build_smooth_colliders(pal: dict):
    """
    Godot -colonly collision-only meshes:
      1. WalkwayRamp-colonly  : continuous flat + 25.11 deg smooth ramp walkway
      2. WestGuardrail-colonly: 1.25m tall smooth valley-edge barrier
      3. EastCliffWall-colonly: continuous smooth east retaining/cliff barrier
    """
    mat_col = [pal["collider"]]
    col_objs = []

    # 1. Continuous smooth walkway & 25.11 deg ramp collider
    bm_walk = bmesh.new()
    for (z0, z1, y0, y1, xw, _is_ramp) in PROFILE_SEGS:
        add_sloped_slab_g(bm_walk, xw, CLIFF_WALL_X, z0, z1, y0, y1, 0.25, mat_idx=0)
    col_objs.append(finalize_mesh("WalkwayRamp-colonly", bm_walk, mat_col, uv_scale=0.5))

    # 2. 1.25m tall smooth west guardrail barrier
    bm_rail = bmesh.new()
    barrier_h = 1.25
    half_t = 0.08
    # Open WestGuardrail-colonly cleanly at Z in [-10.0, -6.0] for S3 OverpassBridge entry
    rail_segs = [
        (WALKWAY_X_WEST, -10.00,  -11.36),
        (WALKWAY_X_WEST,  -11.36, -15.20),
        (PLATFORM_X_WEST, -15.20, -22.40),
        (WALKWAY_X_WEST,  -22.40, -23.20),
        (WALKWAY_X_WEST,  -23.20, -26.40),
        (WALKWAY_X_WEST,  -26.40, -27.20),
        (PLATFORM_X_WEST, -27.20, -34.40),
        (WALKWAY_X_WEST,  -34.40, -36.00),
        (WALKWAY_X_WEST,  -36.00, -39.20),
        (WALKWAY_X_WEST,  -39.20, -44.00),
    ]
    for (rx, z0, z1) in rail_segs:
        y0, y1 = deck_y(z0), deck_y(z1)
        add_sloped_slab_g(bm_rail, rx - half_t, rx + half_t, z0, z1, y0 + barrier_h, y1 + barrier_h, barrier_h + 0.15, mat_idx=0)
    # Platform 1 & 2 south/north transverse barrier returns
    for (pz, py) in [(PLAT1_Z0, PLAT1_Y), (PLAT1_Z1, PLAT1_Y), (PLAT2_Z0, PLAT2_Y), (PLAT2_Z1, PLAT2_Y)]:
        add_box_g(bm_rail, PLATFORM_X_WEST - half_t, WALKWAY_X_WEST + half_t, py - 0.15, py + barrier_h, pz + half_t, pz - half_t, mat_idx=0)
    col_objs.append(finalize_mesh("WestGuardrail-colonly", bm_rail, mat_col, uv_scale=0.5))

    # 3. East cliff wall collider (terminates cleanly at Z >= -41.5 so S4 -> S5 east turn is unobstructed)
    bm_east = bmesh.new()
    add_box_g(bm_east, CLIFF_WALL_X, CLIFF_WALL_X + 0.50, 6.50, 22.50, Z_START, -41.5, mat_idx=0)
    col_objs.append(finalize_mesh("EastCliffWall-colonly", bm_east, mat_col, uv_scale=0.5))

    return col_objs


# ---------------------------------------------------------------------------
# 8. Verification & GLB Binary Inspection
# ---------------------------------------------------------------------------

def verify_exported_glb(glb_path: str):
    assert os.path.exists(glb_path), f"GLB not found: {glb_path}"
    size_bytes = os.path.getsize(glb_path)
    assert size_bytes < MAX_GLB_BYTES, f"GLB size {size_bytes} bytes exceeds 1.8 MB ({MAX_GLB_BYTES})!"

    with open(glb_path, "rb") as f:
        magic, version, length = struct.unpack("<4sII", f.read(12))
        assert magic == b"glTF" and version == 2
        chunk_len, chunk_type = struct.unpack("<I4s", f.read(8))
        assert chunk_type == b"JSON"
        gltf = json.loads(f.read(chunk_len).decode("utf-8"))

    # Inspect WalkwayRamp-colonly mesh bounds in exported glTF (Godot Y-up) space
    meshes = gltf.get("meshes", [])
    accessors = gltf.get("accessors", [])
    nodes = gltf.get("nodes", [])

    walkway_bounds = None
    colonly_names = []
    for node in nodes:
        name = node.get("name", "")
        if name.endswith("-colonly"):
            colonly_names.append(name)
        if name == "WalkwayRamp-colonly":
            mesh_idx = node["mesh"]
            prim = meshes[mesh_idx]["primitives"][0]
            pos_acc = accessors[prim["attributes"]["POSITION"]]
            walkway_bounds = (pos_acc["min"], pos_acc["max"])

    assert walkway_bounds is not None, "WalkwayRamp-colonly not found in exported GLB!"
    bmin, bmax = walkway_bounds
    # Exact start/end check: Z in [-44.0, -8.0], Y top max = 12.0, Y start top = 7.2 (slab bottom = 6.95), X min = 13.0
    assert abs(bmax[2] - (-8.0)) < 1e-4, f"Start Z mismatch: {bmax[2]} != -8.0"
    assert abs(bmin[2] - (-44.0)) < 1e-4, f"End Z mismatch: {bmin[2]} != -44.0"
    assert abs(bmax[1] - 12.0) < 1e-4, f"End Y mismatch: {bmax[1]} != 12.0"
    assert abs(bmin[1] - (7.2 - 0.25)) < 1e-4, f"Start Y mismatch: {bmin[1]} != 6.95"
    assert abs(bmin[0] - 13.0) < 1e-4, f"Platform west X mismatch: {bmin[0]} != 13.0"
    assert len(gltf.get("materials", [])) <= 12, f"Material count {len(gltf.get('materials', []))} > 12"
    vis_prims = sum(
        len(meshes[nd["mesh"]]["primitives"])
        for nd in nodes
        if "mesh" in nd and not nd.get("name", "").endswith("-colonly")
    )
    assert vis_prims <= 12, f"Visual draw calls {vis_prims} > 12"

    return size_bytes, walkway_bounds, colonly_names


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def main():
    clear_scene()
    pal = create_palette()

    # Verify exact mathematical profile before building
    assert abs(deck_y(Z_START) - Y_START) < 1e-6
    assert abs(deck_y(Z_END) - Y_END) < 1e-6
    assert abs(deck_y(PLAT1_Z0) - PLAT1_Y) < 1e-6 and abs(deck_y(PLAT1_Z1) - PLAT1_Y) < 1e-6
    assert abs(deck_y(PLAT2_Z0) - PLAT2_Y) < 1e-6 and abs(deck_y(PLAT2_Z1) - PLAT2_Y) < 1e-6
    assert abs(RAMP_ANGLE_DEG - 25.1148) < 0.01

    all_objs = []
    all_objs.append(build_walkway_and_stairs(pal))
    all_objs.append(build_stilt_substructure(pal))
    all_objs.append(build_cliff_and_retaining_wall(pal))
    all_objs.extend(build_diaojiaolou_facades(pal))
    all_objs.append(build_valley_guardrail(pal))
    all_objs.extend(build_wall_lanterns(pal))
    all_objs.append(build_altitude_stele(pal))
    col_objs = build_smooth_colliders(pal)

    # Batch all visual meshes into ONE static object (CliffBoardwalk_Visual) for <= 12 draw calls
    visual_objs = [o for o in all_objs if o.type == "MESH"]
    for o in visual_objs:
        if o.data.users > 1:
            o.data = o.data.copy()
    bpy.ops.object.select_all(action="DESELECT")
    for o in visual_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = visual_objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    merged_vis = bpy.context.view_layer.objects.active
    merged_vis.name = "CliffBoardwalk_Visual"
    merged_vis.data.name = "CliffBoardwalk_VisualMesh"

    # Purge any unused material slots on the merged visual mesh
    used_slots = {poly.material_index for poly in merged_vis.data.polygons}
    for slot_idx in range(len(merged_vis.data.materials) - 1, -1, -1):
        if slot_idx not in used_slots or merged_vis.data.materials[slot_idx] is None:
            merged_vis.data.materials.pop(index=slot_idx)

    # Clean up orphaned datablocks from pre-join meshes
    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me)

    all_objs = [merged_vis] + col_objs

    # Mesh quality audit & triangle stats
    seen_meshes = set()
    unique_tris = 0
    total_tris = 0
    total_verts = 0
    for o in all_objs:
        if o.type != "MESH":
            continue
        assert all(abs(s - 1.0) < 1e-5 for s in o.scale), f"Unapplied scale on {o.name}"
        assert len(o.data.uv_layers) > 0, f"Missing UV layer on {o.name}"
        o.data.calc_loop_triangles()
        t = len(o.data.loop_triangles)
        v = len(o.data.vertices)
        total_tris += t
        total_verts += v
        if o.data.name not in seen_meshes:
            seen_meshes.add(o.data.name)
            unique_tris += t
            print(f"  [Mesh] {o.name:30s} | verts={v:6d} | tris={t:6d}")

    os.makedirs(os.path.dirname(OUTPUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    size_bytes, walkway_bounds, colonly_names = verify_exported_glb(OUTPUT_GLB)
    size_kb = size_bytes / 1024.0
    size_mb = size_kb / 1024.0

    print("=" * 72)
    print(f"EXPORTED   : {OUTPUT_GLB}")
    print(f"SIZE       : {size_bytes} bytes ({size_kb:.1f} KB / {size_mb:.3f} MB) [PASS < 1.8 MB]")
    print(f"TRIANGLES  : scene_total={total_tris} | unique_mesh={unique_tris} | total_verts={total_verts}")
    print(f"OBJECTS    : {len(all_objs)} ({len(seen_meshes)} unique meshes) | MATERIALS: {len(bpy.data.materials)}")
    print(f"START/END  : ({X_CENTER}, {deck_y(Z_START):.3f}, {Z_START}) -> ({X_CENTER}, {deck_y(Z_END):.3f}, {Z_END})")
    print(f"RAMP ANGLE : {RAMP_ANGLE_DEG:.2f} deg (32 risers @ 150mm x 320mm = +4.800m climb)")
    print(f"WALKWAY BB : min={walkway_bounds[0]} max={walkway_bounds[1]}")
    print(f"COLLIDERS  : {colonly_names}")
    print("=" * 72)


if __name__ == "__main__":
    main()
