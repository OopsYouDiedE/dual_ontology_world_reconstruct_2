#!/usr/bin/env python3
"""
Round 2: Street-Side Press Pavilion / Open Taisho Iron-and-Glass Arcade (PressPavilion.glb)
East of Babel / 《东方梦华录》 Prologue Architecture Asset

Coordinate Contract (Blender -> Godot via export_yup=True: (X,Y,Z) -> (X, Z, -Y)):
  Blender X:  0.0 .. 18.0 m  -> Godot X: 0.0 .. 18.0 m (placed at world X=59..77m)
  Blender Y: -6.0 .. +6.0 m  -> Godot Z: -6.0 .. +6.0 m (centered on world Z=-44m)
  Blender Z:  0.0 ..  7.5 m  -> Godot Y: 0.0 .. 7.5 m  (placed at world Y=+6.0m)

Key Round 2 Guarantees:
  1. Unobstructed East-West Central Sightline:
     Y in [-3.6, +3.6], Z in [0.07, 4.20] is 100% open at X=0, X=18, and throughout the hall.
  2. Taisho Cast-Iron & Translucent Warm Glass Vaulted Dome:
     Oxidized teal copper (#4C7A72) & dark wrought-iron (#2B2E33) arched truss ribs,
     corner & bay cast-iron columns with plinth bases & volute capitals, dentil cornice.
  3. North/South Press Furnishings (strictly Y in ±[3.8, 5.4]):
     Walnut reading counters, tiered brass-rail newspaper racks, bundled "Da Dong Daily"
     newspaper stacks, brass green-shade banker's lamps (#FFDA93), hanging gilded notice boards.
"""

import math
import os
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "architecture", "prologue_r16")
OUT_GLB = os.path.join(OUT_DIR, "PressPavilion.glb")


# ---------------------------------------------------------------------------
# Color & Material Helpers (Master Palette from SCENE_SPEC.md)
# ---------------------------------------------------------------------------

def hex_to_rgba(hex_str: str, alpha: float = 1.0):
    s = hex_str.lstrip("#")
    r = int(s[0:2], 16) / 255.0
    g = int(s[2:4], 16) / 255.0
    b = int(s[4:6], 16) / 255.0

    def srgb_to_linear(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (srgb_to_linear(r), srgb_to_linear(g), srgb_to_linear(b), alpha)


def make_pbr_mat(
    name: str,
    hex_color: str,
    roughness: float = 0.72,
    metallic: float = 0.0,
    emission_hex: str = None,
    emission_strength: float = 0.0,
    alpha: float = 1.0,
    ior: float = 1.45,
    double_sided: bool = False,
):
    mat = bpy.data.materials.new(name=name)
    if mat.node_tree is None:
        mat.use_nodes = True
    mat.use_backface_culling = not double_sided
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "IOR" in bsdf.inputs:
        bsdf.inputs["IOR"].default_value = ior
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = hex_to_rgba(emission_hex, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def build_materials():
    return {
        "red_brick": make_pbr_mat("Mat_TatsunoRedBrick", "#9E4A38", roughness=0.82, metallic=0.0),
        "stone_band": make_pbr_mat("Mat_WhiteStoneBand", "#DDD5C7", roughness=0.76, metallic=0.0),
        "ashlar_stone": make_pbr_mat("Mat_AshlarStone", "#B8AFA2", roughness=0.80, metallic=0.0),
        "dark_stone": make_pbr_mat("Mat_DarkStone", "#7A7268", roughness=0.84, metallic=0.0),
        "teal_copper": make_pbr_mat("Mat_OxidizedTealCopper", "#45736B", roughness=0.35, metallic=0.65),
        "teal_trim": make_pbr_mat("Mat_TealCopperTrim", "#2E524C", roughness=0.35, metallic=0.65),
        "wrought_iron": make_pbr_mat("Mat_WroughtIron", "#22252A", roughness=0.35, metallic=0.65),
        "brass": make_pbr_mat("Mat_BrassTrim", "#CBA45C", roughness=0.22, metallic=0.90),
        "walnut_dark": make_pbr_mat("Mat_WalnutDark", "#4A2E1E", roughness=0.50, metallic=0.0),
        "walnut_warm": make_pbr_mat("Mat_WalnutWarm", "#6B442A", roughness=0.44, metallic=0.0),
        "dome_glass": make_pbr_mat(
            "Mat_ClearSkylightGlass", "#EEF4F2", roughness=0.05, metallic=0.02,
            alpha=0.22, ior=1.48, double_sided=True,
        ),
        "banker_bulb": make_pbr_mat(
            "Mat_BankerAmberBulb", "#FFB338", roughness=0.12, metallic=0.0,
            emission_hex="#FFA830", emission_strength=9.5,
        ),
        "gilded_crest": make_pbr_mat(
            "Mat_ImperialGildedCrest", "#F4CC68", roughness=0.18, metallic=0.92,
            emission_hex="#EBB848", emission_strength=0.45,
        ),
        "crest_lacquer": make_pbr_mat("Mat_CrestDeepLacquer", "#132421", roughness=0.38, metallic=0.35),
        "chandelier_glow": make_pbr_mat(
            "Mat_ChandelierWarmGlow", "#FFE2A8", roughness=0.14, metallic=0.0,
            emission_hex="#FFCC75", emission_strength=2.6,
            alpha=0.72, ior=1.46, double_sided=True,
        ),
        "filament_core": make_pbr_mat(
            "Mat_LampFilamentCore", "#FFF0B8", roughness=0.10, metallic=0.0,
            emission_hex="#FFDC7A", emission_strength=8.5,
        ),
        "aged_paper": make_pbr_mat("Mat_AgedSepiaPaper", "#CEBD9E", roughness=0.90, metallic=0.0),
        "stained_amber": make_pbr_mat(
            "Mat_StainedGlassAmber", "#E8A83E", roughness=0.08, metallic=0.04,
            emission_hex="#FFCC66", emission_strength=0.68,
            alpha=0.56, ior=1.50, double_sided=True,
        ),
        "stained_teal": make_pbr_mat(
            "Mat_StainedGlassTeal", "#3D8B7E", roughness=0.08, metallic=0.04,
            emission_hex="#55B8A6", emission_strength=0.45,
            alpha=0.56, ior=1.50, double_sided=True,
        ),
        "frontpage_glow": make_pbr_mat(
            "Mat_FrontPageSoftGlow", "#EFE2C2", roughness=0.80, metallic=0.0,
            emission_hex="#FFE4AA", emission_strength=0.38,
        ),
        "banker_green": make_pbr_mat(
            "Mat_BankerGreenShade", "#1B7850", roughness=0.13, metallic=0.04,
            emission_hex="#4FD68E", emission_strength=1.05,
            alpha=0.82, ior=1.50, double_sided=True,
        ),
        "tile_light": make_pbr_mat("Mat_FloorTileLight", "#CFC5B4", roughness=0.56, metallic=0.0),
        "tile_dark": make_pbr_mat("Mat_FloorTileDark", "#6E5B4B", roughness=0.54, metallic=0.0),
        "newsprint": make_pbr_mat("Mat_NewsprintPaper", "#DFD4BE", roughness=0.88, metallic=0.0),
        "twine_red": make_pbr_mat("Mat_PressTwineVermilion", "#B54334", roughness=0.76, metallic=0.0),
        "press_blue": make_pbr_mat("Mat_PressHeadlineBlue", "#254261", roughness=0.72, metallic=0.0),
        "ink_dark": make_pbr_mat("Mat_PressInkText", "#3B3732", roughness=0.85, metallic=0.0),
        "board_felt": make_pbr_mat("Mat_NoticeBoardFelt", "#263B36", roughness=0.86, metallic=0.0),
        "bluestone": make_pbr_mat("Mat_OctagonalBluestone", "#6E767A", roughness=0.78, metallic=0.0),
        "hemp_twine": make_pbr_mat("Mat_HempTwine", "#B99A6A", roughness=0.86, metallic=0.0),
        "ink_glass": make_pbr_mat("Mat_InkBottleGlass", "#1C354D", roughness=0.14, metallic=0.10),
    }


# ---------------------------------------------------------------------------
# BMesh Geometry Primitives & Box-UV Projection
# ---------------------------------------------------------------------------

def assign_box_uv(bm: bmesh.types.BMesh, scale: float = 0.5):
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def add_box(bm: bmesh.types.BMesh, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat_idx: int = 0):
    if x1 <= x0 + 1e-5 or y1 <= y0 + 1e-5 or z1 <= z0 + 1e-5:
        return
    cx, cy, cz = 0.5 * (x0 + x1), 0.5 * (y0 + y1), 0.5 * (z0 + z1)
    sx, sy, sz = x1 - x0, y1 - y0, z1 - z0
    mat = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((sx, sy, sz, 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = set(ret["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def add_rotated_box(
    bm: bmesh.types.BMesh,
    center: Vector,
    size: Vector,
    rot_euler=(0.0, 0.0, 0.0),
    mat_idx: int = 0,
):
    rot = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    mat = Matrix.Translation(center) @ rot @ Matrix.Diagonal((size.x, size.y, size.z, 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = set(ret["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def add_cylinder(
    bm: bmesh.types.BMesh,
    center: Vector,
    radius1: float,
    radius2: float,
    depth: float,
    segments: int = 12,
    rot_euler=(0.0, 0.0, 0.0),
    mat_idx: int = 0,
    cap_ends: bool = True,
):
    rot = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    mat = Matrix.Translation(center) @ rot
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
        matrix=mat,
    )
    verts = set(ret["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def add_uv_sphere(
    bm: bmesh.types.BMesh,
    center: Vector,
    radius: float,
    segs: int = 10,
    rings: int = 6,
    scale_vec=(1.0, 1.0, 1.0),
    mat_idx: int = 0,
):
    mat = Matrix.Translation(center) @ Matrix.Diagonal((scale_vec[0], scale_vec[1], scale_vec[2], 1.0))
    ret = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius, matrix=mat)
    verts = set(ret["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def add_beam_between(bm: bmesh.types.BMesh, p0: Vector, p1: Vector, width_x: float, thick: float, mat_idx: int = 0):
    """Creates a clean rectangular strut between p0 and p1 in the YZ plane (extruded along X)."""
    vec = p1 - p0
    length = vec.length
    if length < 1e-4:
        return
    mid = 0.5 * (p0 + p1)
    # Angle in YZ plane relative to +Y
    angle_x = math.atan2(vec.z, vec.y)
    add_rotated_box(
        bm,
        center=mid,
        size=Vector((width_x, length, thick)),
        rot_euler=(angle_x, 0.0, 0.0),
        mat_idx=mat_idx,
    )


def finalize_object(name: str, bm: bmesh.types.BMesh, mat_list: list, collection):
    # Weld duplicate verts & dissolve any degenerate edges/faces before UV & normal pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=list(bm.edges))
    # Delete any loose vertices/edges not belonging to a face
    loose_verts = [v for v in bm.verts if not v.link_faces]
    if loose_verts:
        bmesh.ops.delete(bm, geom=loose_verts, context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    # Cull strictly invisible buried bottom faces resting below/on the foundation plane (z <= -0.004)
    buried_bottom = [
        f for f in bm.faces
        if f.normal.z < -0.95 and all(v.co.z <= -0.004 for v in f.verts)
    ]
    if buried_bottom:
        bmesh.ops.delete(bm, geom=buried_bottom, context="FACES")
    loose_after = [v for v in bm.verts if not v.link_faces]
    if loose_after:
        bmesh.ops.delete(bm, geom=loose_after, context="VERTS")

    # Compact material slots: remove any unused material slots so draw-calls & glTF primitives are minimal
    used_indices = sorted({f.material_index for f in bm.faces if 0 <= f.material_index < len(mat_list)})
    remap = {old_i: new_i for new_i, old_i in enumerate(used_indices)}
    for f in bm.faces:
        f.material_index = remap.get(f.material_index, 0)
    compact_mats = [mat_list[i] for i in used_indices]

    assign_box_uv(bm, scale=0.5)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    if mesh.uv_layers:
        mesh.uv_layers[0].name = "UVMap"
    for m in compact_mats:
        mesh.materials.append(m)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    return obj


# ---------------------------------------------------------------------------
# Module 1: Floor & Open Sightline Promenade Pavement
# ---------------------------------------------------------------------------

def build_floor_and_promenade(mats, col):
    """
    Base stone slab Z=0.0..0.06 with an axial limestone/terracotta promenade
    leading the eye straight from Avenue (X=0) to Ceremonial Bridge (X=18).
    """
    mat_list = [mats["ashlar_stone"], mats["dark_stone"], mats["tile_light"], mats["tile_dark"], mats["brass"]]
    bm = bmesh.new()

    # Main structural foundation slab spanning X=[-0.15, 18.15] so West/East ends bite seamlessly into Avenue & Bridge
    # Top walking surface is strictly flush at Z = 0.000m (Godot Y = 0.000m) with zero coplanar Z-fighting!
    add_box(bm, -0.15, 18.15, -6.0, 6.0, -0.18, -0.006, mat_idx=0)

    # Central unobstructed axial promenade runner (Y = -2.40..+2.40, flush Z = -0.006..0.000)
    add_box(bm, -0.15, 18.15, -2.38, 2.38, -0.006, 0.000, mat_idx=2)
    # Non-overlapping border bands & side reading-bay stone floors (all flush at Z=0.000)
    for s in (-1, 1):
        add_box(bm, -0.15, 18.15, min(s * 2.42, s * 2.73), max(s * 2.42, s * 2.73), -0.006, 0.000, mat_idx=3)
        add_box(bm, -0.15, 18.15, min(s * 2.77, s * 3.55), max(s * 2.77, s * 3.55), -0.006, 0.000, mat_idx=2)
        # Side reading-bay darker stone floor (Y = ±3.59..±5.55)
        add_box(bm, 0.0, 18.0, min(s * 3.59, s * 5.55), max(s * 3.59, s * 5.55), -0.006, 0.000, mat_idx=3)
        # Fine brass inlay strips seated cleanly in the 4cm seams (Z = -0.006..+0.002, zero coplanar overlap)
        add_box(bm, -0.12, 18.12, s * 2.40 - 0.020, s * 2.40 + 0.020, -0.006, 0.002, mat_idx=4)
        add_box(bm, -0.12, 18.12, s * 2.75 - 0.020, s * 2.75 + 0.020, -0.006, 0.002, mat_idx=4)
        add_box(bm, 0.0, 18.0, s * 3.57 - 0.020, s * 3.57 + 0.020, -0.006, 0.002, mat_idx=4)

    # Transverse stone paving accents & fine brass divider inlays every 3m along promenade (clean +0.002..+0.004mm relief)
    for tx in (0.15, 3.0, 6.0, 9.0, 12.0, 15.0, 17.85):
        add_box(bm, tx - 0.14, tx + 0.14, -2.38, 2.38, 0.000, 0.002, mat_idx=1)
        if 1.0 < tx < 17.0:
            add_box(bm, tx - 0.016, tx + 0.016, -2.73, 2.73, 0.002, 0.004, mat_idx=4)

    return finalize_object("PressPavilion_Floor", bm, mat_list, col)


# ---------------------------------------------------------------------------
# Module 2: Tatsuno Perimeter Dwarf Walls & Open Arcade Piers
# ---------------------------------------------------------------------------

def build_side_arcade_walls(mats, col):
    """
    Low Tatsuno red-brick & white-stone parapet walls along the outer North/South
    edges (Y = ±5.45..±6.0) with open colonnade piers so the pavilion feels airy,
    plus flanking end-pier buttresses strictly outside Y = [-3.6, +3.6].
    ZERO geometry inside Y in [-3.6, +3.6], Z in [0.07, 4.20]!
    """
    mat_list = [mats["red_brick"], mats["stone_band"], mats["ashlar_stone"], mats["dark_stone"]]
    bm = bmesh.new()

    wt = 0.50  # outer side wall thickness (Y = ±5.50..±6.00)
    z_plinth = 0.72
    z_parapet = 1.38  # low dwarf wall behind reading counters & racks
    z_eave = 4.32

    for side in (-1, 1):
        y0 = -6.0 if side < 0 else 6.0 - wt
        y1 = -6.0 + wt if side < 0 else 6.0

        # Continuous ashlar base plinth along outer long edge
        add_box(bm, 0.0, 18.0, y0, y1, -0.005, z_plinth, mat_idx=2)
        # Continuous Tatsuno red-brick low parapet wall (Z=0.72..1.32)
        add_box(bm, 0.0, 18.0, y0, y1, z_plinth, z_parapet - 0.08, mat_idx=0)
        # White limestone coping cap along parapet top
        add_box(bm, 0.0, 18.0, y0, y1, z_parapet - 0.08, z_parapet + 0.04, mat_idx=1)

        # 5 Rhythmic Tatsuno brick & white-stone masonry piers along the outer side wall
        # (leaving 4 large open/glazed side bays at X=0.9..4.3, 5.1..8.6, 9.4..12.9, 13.7..17.1)
        for px in (0.45, 4.725, 9.0, 13.275, 17.55):
            pw = 0.45 if px in (0.45, 17.55) else 0.36
            x0, x1 = max(0.0, px - pw), min(18.0, px + pw)
            add_box(bm, x0, x1, y0, y1, z_parapet, z_eave, mat_idx=0)
            # White stone Tatsuno horizontal band courses on piers
            for bz in (2.05, 2.85, 3.65):
                add_box(bm, x0 - 0.01 if x0 > 0.01 else x0, x1 + 0.01 if x1 < 17.99 else x1, y0, y1, bz, bz + 0.14, mat_idx=1)
            # Stone pier capital block
            add_box(bm, x0, x1, y0, y1, z_eave - 0.18, z_eave, mat_idx=1)

        # Upper stone frieze beam linking side piers (Z=4.05..4.35)
        add_box(bm, 0.0, 18.0, y0, y1, 4.08, z_eave, mat_idx=1)

        # End-wall flanking return buttresses (strictly Y = ±3.85..±5.50, leaving Y = [-3.6, +3.6] 100% open!)
        ya = -5.50 if side < 0 else 3.88
        yb = -3.88 if side < 0 else 5.50
        for ex0, ex1 in [(0.0, 0.55), (17.45, 18.0)]:
            add_box(bm, ex0, ex1, ya, yb, -0.005, z_plinth, mat_idx=2)
            add_box(bm, ex0, ex1, ya, yb, z_plinth, z_parapet - 0.08, mat_idx=0)
            add_box(bm, ex0, ex1, ya, yb, z_parapet - 0.08, z_parapet + 0.04, mat_idx=1)

    return finalize_object("PressPavilion_MasonryArcade", bm, mat_list, col)


# ---------------------------------------------------------------------------
# Module 3: Taisho Cast-Iron Columns, Volute Capitals & Arched Truss Ribs
# ---------------------------------------------------------------------------

def build_cast_iron_structure(mats, col):
    """
    - Four corner cast-iron columns + 6 inner colonnade columns framing the 7.2m wide
      open central nave (all placed at |Y| >= 3.75m, never intruding into Y in [-3.6, +3.6]).
    - Each column has stepped stone/iron plinth, ringed shaft, and paired volute scroll capitals.
    - 5 curved double-chord cast-iron arched truss ribs spanning Y=-5.6..+5.6 from Z=4.22 up to Z=7.05m.
    - Ornate oxidized-copper & iron cornice with dentil brackets and decorative frieze cresting.
    """
    mat_list = [mats["wrought_iron"], mats["teal_copper"], mats["teal_trim"], mats["brass"], mats["bluestone"], mats["gilded_crest"], mats["crest_lacquer"]]
    bm = bmesh.new()

    def add_cast_iron_column(cx: float, cy: float, z_base: float, z_cap: float, radius: float):
        # Carved stepped octagonal bluestone pedestal plinth (strictly keeps inner |Y| >= 3.63m)
        oct_r = min(radius * 1.92, 0.295)
        add_cylinder(bm, Vector((cx, cy, z_base + 0.14)), oct_r, oct_r * 0.96, 0.28, segments=8, rot_euler=(0, 0, math.pi / 8.0), mat_idx=4)
        add_cylinder(bm, Vector((cx, cy, z_base + 0.33)), oct_r * 0.92, oct_r * 0.78, 0.10, segments=8, rot_euler=(0, 0, math.pi / 8.0), mat_idx=4)
        add_cylinder(bm, Vector((cx, cy, z_base + 0.48)), oct_r * 0.76, oct_r * 0.72, 0.20, segments=8, rot_euler=(0, 0, math.pi / 8.0), mat_idx=0)
        # Molded torus base rings
        add_cylinder(bm, Vector((cx, cy, z_base + 0.62)), radius * 1.45, radius * 1.20, 0.12, segments=8, mat_idx=0)
        add_cylinder(bm, Vector((cx, cy, z_base + 0.72)), radius * 1.18, radius * 1.05, 0.08, segments=8, mat_idx=3)
        # Main cylindrical cast-iron shaft (slight classical entasis taper)
        shaft_z0 = z_base + 0.76
        shaft_z1 = z_cap - 0.38
        add_cylinder(
            bm,
            Vector((cx, cy, 0.5 * (shaft_z0 + shaft_z1))),
            radius, radius * 0.90, shaft_z1 - shaft_z0,
            segments=8, mat_idx=0, cap_ends=False,
        )
        # Mid-shaft decorative brass astragal collar
        add_cylinder(bm, Vector((cx, cy, z_base + 1.55)), radius * 1.12, radius * 1.12, 0.06, segments=8, mat_idx=3, cap_ends=False)
        # Upper necking & flared bell capital
        add_cylinder(bm, Vector((cx, cy, shaft_z1 + 0.05)), radius * 1.12, radius * 1.08, 0.07, segments=8, mat_idx=3)
        add_cylinder(bm, Vector((cx, cy, shaft_z1 + 0.19)), radius * 0.95, radius * 1.42, 0.22, segments=8, mat_idx=1, cap_ends=False)
        # Square abacus plate
        ab = radius * 1.70
        add_box(bm, cx - ab, cx + ab, cy - ab, cy + ab, z_cap - 0.10, z_cap, mat_idx=0)
        # 4 Ionic-inspired Volute Scrolls (涡卷柱头) on ±X and ±Y faces of capital
        vz = z_cap - 0.16
        for dx, dy, rot_e in [
            (0.0, radius * 1.40, (0.0, math.pi * 0.5, 0.0)),
            (0.0, -radius * 1.40, (0.0, math.pi * 0.5, 0.0)),
            (radius * 1.40, 0.0, (math.pi * 0.5, 0.0, 0.0)),
            (-radius * 1.40, 0.0, (math.pi * 0.5, 0.0, 0.0)),
        ]:
            add_cylinder(bm, Vector((cx + dx, cy + dy, vz)), 0.085, 0.085, radius * 1.35, segments=6, rot_euler=rot_e, mat_idx=2)
            # Brass scroll eye boss
            add_cylinder(bm, Vector((cx + dx, cy + dy, vz)), 0.036, 0.036, radius * 1.44, segments=6, rot_euler=rot_e, mat_idx=3, cap_ends=False)

    # 1. Four Hero Corner Cast-Iron Columns (X=0.45, 17.55; Y=±5.35) + Inner Nave Arcade Columns (Y=±3.82)
    z_col_top = 4.26
    for cx in (0.45, 17.55):
        for cy in (-5.35, 5.35):
            add_cast_iron_column(cx, cy, -0.005, z_col_top, radius=0.17)
        for cy in (-3.94, 3.94):
            add_cast_iron_column(cx, cy, -0.005, z_col_top, radius=0.15)

    # Intermediate inner arcade columns along the open nave (X=4.725, 9.0, 13.275; Y=±3.82)
    for cx in (4.725, 9.0, 13.275):
        for cy in (-3.94, 3.94):
            add_cast_iron_column(cx, cy, -0.005, z_col_top, radius=0.13)

    # Longitudinal iron header beams & spandrel filigree brackets along Y=±3.82 (Z=4.22..4.46, strictly >= 4.20m!)
    for side in (-1, 1):
        yc = side * 3.94
        add_box(bm, 0.25, 17.75, yc - 0.11, yc + 0.11, 4.24, 4.44, mat_idx=0)
        add_box(bm, 0.25, 17.75, yc - 0.13, yc + 0.13, 4.22, 4.26, mat_idx=1)
        # Decorative circular iron rings in the upper arcade transom (Z=4.44..4.75)
        for rx in [1.8, 3.3, 6.2, 7.6, 10.4, 11.8, 14.7, 16.2]:
            add_cylinder(bm, Vector((rx, yc, 4.58)), 0.13, 0.13, 0.06, segments=8, rot_euler=(math.pi * 0.5, 0.0, 0.0), mat_idx=1, cap_ends=False)

    # 2. Five Curved Double-Chord Cast-Iron Arched Truss Ribs spanning Y = -5.65 .. +5.65
    # Arch profile: elliptical vault starting at (Y=±5.65, Z=4.35), peaking at (Y=0, Z=7.02)
    # Inner chord stays strictly >= 4.22m at Y=±3.6m (at Y=3.6, t=0.637 -> sin(acos(0.637))=0.77 -> Z_in = 4.35 + 2.30*0.77 = 6.12m!)
    rib_xs = [0.35, 4.725, 9.0, 13.275, 17.65]
    segs = 14
    ry_out, rz_out = 5.65, 2.65
    ry_in, rz_in = 5.32, 2.34
    z_spring = 4.36

    for rx in rib_xs:
        is_end = rx in (0.35, 17.65)
        rib_w = 0.22 if is_end else 0.16
        pts_out = []
        pts_in = []
        for i in range(segs + 1):
            theta = math.pi * (i / segs)  # 0 (+Y) -> pi (-Y)
            c, s = math.cos(theta), math.sin(theta)
            pts_out.append(Vector((rx, ry_out * c, z_spring + rz_out * s)))
            pts_in.append(Vector((rx, ry_in * c, z_spring + rz_in * s)))

        for i in range(segs):
            # Outer arch chord (oxidized teal copper)
            add_beam_between(bm, pts_out[i], pts_out[i + 1], rib_w, 0.11, mat_idx=1)
            # Inner arch chord (dark wrought iron)
            add_beam_between(bm, pts_in[i], pts_in[i + 1], rib_w * 0.85, 0.09, mat_idx=0)
            # Radial web strut & diagonal truss bracing
            add_beam_between(bm, pts_in[i], pts_out[i], rib_w * 0.55, 0.055, mat_idx=0)
            if i % 2 == 0 and i < segs:
                add_beam_between(bm, pts_in[i], pts_out[i + 1], rib_w * 0.45, 0.045, mat_idx=2)
            # Brass decorative boss at inner chord joints
            if i % 2 == 1:
                add_box(bm, rx - 0.045, rx + 0.045, pts_in[i].y - 0.045, pts_in[i].y + 0.045, pts_in[i].z - 0.045, pts_in[i].z + 0.045, mat_idx=3)

        # Horizontal tie-beam & Triangular Riveted Gusset Plates (三角铆接角板) at Arch-Column/Pier junctions
        for s in (-1, 1):
            ya, yb = min(s * 3.94, s * 5.65), max(s * 3.94, s * 5.65)
            add_box(bm, rx - 0.10, rx + 0.10, ya, yb, 4.26, 4.44, mat_idx=0)
            # Stepped triangular gusset plate at inner column junction (Y=±3.94..±4.52, Z=4.26..4.78)
            gy_in = s * 3.96
            for gi, (dw, dh) in enumerate([(0.48, 0.16), (0.24, 0.16)]):
                g_ya = min(gy_in, gy_in + s * dw)
                g_yb = max(gy_in, gy_in + s * dw)
                gz0 = 4.42 + gi * 0.12
                add_box(bm, rx - 0.065, rx + 0.065, g_ya, g_yb, gz0, gz0 + dh, mat_idx=2)
                # Raised brass rivet stud on gusset step
                add_box(bm, rx - 0.082, rx + 0.082, gy_in + s * (dw * 0.65) - 0.022, gy_in + s * (dw * 0.65) + 0.022, gz0 + 0.04, gz0 + 0.085, mat_idx=3)
            # Outer eave haunch gusset plate (Y=±5.12..±5.56, Z=4.26..4.68)
            g_out_a, g_out_b = min(s * 5.14, s * 5.56), max(s * 5.14, s * 5.56)
            add_box(bm, rx - 0.065, rx + 0.065, g_out_a, g_out_b, 4.42, 4.66, mat_idx=2)
            add_box(bm, rx - 0.082, rx + 0.082, s * 5.36 - 0.024, s * 5.36 + 0.024, 4.50, 4.55, mat_idx=3)
            # Decorative Paris-1900 / Tokyo-Station Pierced Cast-Iron Spandrel Rings beneath arch haunch (Z >= 4.78m)
            for sp_y, sp_z, sp_r in [(4.78, 4.78, 0.24), (4.24, 5.18, 0.19)]:
                add_cylinder(
                    bm, Vector((rx, s * sp_y, sp_z)), sp_r, sp_r, 0.075,
                    segments=8, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_idx=0, cap_ends=False,
                )
                # Central brass rivet hub inside spandrel ring
                add_box(bm, rx - 0.055, rx + 0.055, s * sp_y - 0.04, s * sp_y + 0.04, sp_z - 0.04, sp_z + 0.04, mat_idx=3)

    # Longitudinal iron purlins linking all 5 arched ribs
    for theta_deg in (20, 42, 65, 90, 115, 138, 160):
        th = math.radians(theta_deg)
        py = ry_out * math.cos(th)
        pz = z_spring + rz_out * math.sin(th)
        add_box(bm, 0.25, 17.75, py - 0.055, py + 0.055, pz - 0.06, pz + 0.06, mat_idx=0)

    # 3. Oxidized Teal Copper Cornice & Dentil Molding along Eaves (Z=4.32..4.62)
    for side in (-1, 1):
        yc = -5.90 if side < 0 else 5.90
        y_out = -6.0 if side < 0 else 5.72
        y_in = -5.72 if side < 0 else 6.0
        # Stepped copper gutter cornice
        add_box(bm, 0.0, 18.0, y_out, y_in, 4.32, 4.46, mat_idx=2)
        add_box(bm, 0.0, 18.0, y_out, y_in, 4.46, 4.58, mat_idx=1)
        # Brass bead-trim line
        by0 = -6.0 if side < 0 else 5.94
        by1 = -5.94 if side < 0 else 6.0
        add_box(bm, 0.0, 18.0, by0, by1, 4.43, 4.48, mat_idx=3)
        # Rhythmic dentil brackets every 0.65m along the eave
        for k in range(13):
            dx = 0.85 + k * 1.36
            add_box(bm, dx - 0.06, dx + 0.06, by0 - 0.0 if side < 0 else by0 - 0.10, by1 + 0.10 if side < 0 else by1, 4.22, 4.35, mat_idx=2)

    # 4. Central Clerestory Ridge Lantern & Finials reaching Z=7.50m
    add_box(bm, 2.2, 15.8, -0.85, 0.85, 7.08, 7.20, mat_idx=2)
    add_box(bm, 2.5, 15.5, -0.52, 0.52, 7.20, 7.30, mat_idx=1)
    # Brass ridge cresting finials (strictly <= 7.50m)
    for fx in (0.35, 4.725, 9.0, 13.275, 17.65):
        base_z = 7.10 if fx in (0.35, 17.65) else 7.30
        top_z = 7.50 if fx == 9.0 else 7.42
        add_cylinder(bm, Vector((fx, 0.0, 0.5 * (base_z + top_z))), 0.06, 0.015, top_z - base_z, segments=8, mat_idx=3)
        add_uv_sphere(bm, Vector((fx, 0.0, base_z + 0.08)), 0.085, segs=6, rings=4, mat_idx=3)

    # 5. East (X=17.65) & West (X=0.35) Wrought-Iron Scrollwork Arch Transoms & Gilded Bronze-Teal Signboards (Z >= 4.44m!)
    for px in (0.35, 17.65):
        # Horizontal lower & upper transom iron rails spanning between inner nave columns (Y=-3.88..+3.88)
        add_box(bm, px - 0.08, px + 0.08, -3.88, 3.88, 4.44, 4.52, mat_idx=0)
        add_box(bm, px - 0.06, px + 0.06, -3.45, 3.45, 5.24, 5.31, mat_idx=0)
        # Pierced wrought-iron scrollwork rings & diagonal filigree flanking the central signboard (Y=±2.30..±3.72)
        for s in (-1, 1):
            for ry, rad in [(2.62, 0.26), (3.14, 0.22), (3.56, 0.16)]:
                add_cylinder(bm, Vector((px, s * ry, 4.86)), rad, rad, 0.055, segments=8, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_idx=0)
                add_cylinder(bm, Vector((px, s * ry, 4.86)), rad * 0.36, rad * 0.36, 0.075, segments=6, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_idx=3)
            # Scroll tie bars
            add_box(bm, px - 0.04, px + 0.04, min(s * 2.30, s * 3.82), max(s * 2.30, s * 3.82), 4.83, 4.89, mat_idx=0)
        # Upper arch crown filigree rings above signboard (Z=5.55..5.95)
        for ry in (-1.35, 0.0, 1.35):
            r_top = 0.24 if ry == 0.0 else 0.18
            add_cylinder(bm, Vector((px, ry, 5.62)), r_top, r_top, 0.055, segments=8, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_idx=0)
            add_cylinder(bm, Vector((px, ry, 5.62)), r_top * 0.35, r_top * 0.35, 0.075, segments=6, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_idx=3)

        # Central Deep Bronze-Teal Horizontal Signboard Plaque with Gilded Brass Frame (Y=-2.22..+2.22, Z=4.54..5.24)
        add_box(bm, px - 0.10, px + 0.10, -2.24, 2.24, 4.54, 5.24, mat_idx=3)  # outer gilded brass frame
        add_box(bm, px - 0.125, px + 0.125, -2.14, 2.14, 4.61, 5.17, mat_idx=6)  # deep lacquer-teal tablet face for high crest contrast
        # Inner fine brass molding rails
        add_box(bm, px - 0.136, px + 0.136, -2.08, 2.08, 4.64, 4.665, mat_idx=3)
        add_box(bm, px - 0.136, px + 0.136, -2.08, 2.08, 5.115, 5.14, mat_idx=3)

        # Central Embossed Imperial Solar Medallion (中央浮雕日轮/帝国圆徽) at Y=0, Z=4.89 — high-contrast gilded relief
        med_z = 4.89
        add_cylinder(bm, Vector((px, 0.0, med_z)), 0.235, 0.235, 0.315, segments=12, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_idx=5)
        add_cylinder(bm, Vector((px, 0.0, med_z)), 0.175, 0.175, 0.326, segments=12, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_idx=6)
        add_cylinder(bm, Vector((px, 0.0, med_z)), 0.100, 0.100, 0.348, segments=10, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_idx=5)
        # 8 radiating gilded solar rays around the central medallion
        for k_ray in range(8):
            ang_r = k_ray * (math.pi * 0.25)
            ray_len = 0.32 if (k_ray % 2 == 0) else 0.26
            add_rotated_box(
                bm,
                Vector((px, math.cos(ang_r) * (ray_len * 0.55), med_z + math.sin(ang_r) * (ray_len * 0.55))),
                Vector((0.322, ray_len * 0.55, 0.024)),
                rot_euler=(ang_r, 0.0, 0.0),
                mat_idx=5,
            )

        # Flanking Fine Horizontal Gilded Filigree Strips & End Clasps (两侧精细横向金线饰条)
        for s in (-1, 1):
            ya_s, yb_s = min(s * 0.42, s * 1.94), max(s * 0.42, s * 1.94)
            # Triple slim horizontal gilded pinstripes
            add_box(bm, px - 0.142, px + 0.142, ya_s + 0.08, yb_s - 0.08, 4.765, 4.785, mat_idx=3)
            add_box(bm, px - 0.146, px + 0.146, ya_s, yb_s, 4.876, 4.904, mat_idx=3)
            add_box(bm, px - 0.142, px + 0.142, ya_s + 0.08, yb_s - 0.08, 4.995, 5.015, mat_idx=3)
            # Diamond/vertical clasp bosses anchoring the filigree lines
            for cy_clasp in (s * 0.44, s * 1.18, s * 1.92):
                add_rotated_box(
                    bm, Vector((px, cy_clasp, med_z)),
                    Vector((0.305, 0.065, 0.065)), rot_euler=(math.pi * 0.25, 0.0, 0.0), mat_idx=3,
                )
            # Openwork Lace-Scroll Support Brackets cradling signboard (镂空花边支架, Z >= 4.45m)
            for by_br in (s * 1.65, s * 2.18):
                add_box(bm, px - 0.06, px + 0.06, by_br - 0.03, by_br + 0.03, 4.45, 4.55, mat_idx=3)
                add_cylinder(bm, Vector((px, by_br, 5.31)), 0.085, 0.085, 0.07, segments=8, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_idx=3)
            # Corner gilded square rivets
            for sz in (4.59, 5.19):
                add_box(bm, px - 0.142, px + 0.142, s * 2.18 - 0.035, s * 2.18 + 0.035, sz - 0.035, sz + 0.035, mat_idx=3)

    # 6. Cast-Iron Imperial Edition Crest Plaques (铸铁帝国版徽铭牌) mounted on inner arcade header above counters
    for side in (-1, 1):
        yc_p = side * 3.94
        for cx_p in (6.90, 11.10):
            # Cast-iron escutcheon shield backing strictly at |Y|>=3.88, Z=3.86..4.22 (outside central 7.2m corridor!)
            add_box(bm, cx_p - 0.34, cx_p + 0.34, yc_p - 0.055, yc_p + 0.055, 3.88, 4.22, mat_idx=0)
            # Gilded brass molded crest border & top crown bar
            add_box(bm, cx_p - 0.37, cx_p + 0.37, yc_p - 0.062, yc_p + 0.062, 4.18, 4.24, mat_idx=5)
            add_box(bm, cx_p - 0.30, cx_p + 0.30, yc_p - 0.064, yc_p + 0.064, 3.92, 4.16, mat_idx=6)
            # Raised central Imperial golden disc emblem on both faces
            add_cylinder(
                bm, Vector((cx_p, yc_p, 4.04)), 0.098, 0.098, 0.152,
                segments=8, rot_euler=(math.pi * 0.5, 0.0, 0.0), mat_idx=5,
            )

    return finalize_object("PressPavilion_IronVaultStructure", bm, mat_list, col)


# ---------------------------------------------------------------------------
# Module 4: Translucent Warm Skylight Glass Dome & Side Clerestory Glazing
# ---------------------------------------------------------------------------

def build_glass_dome(mats, col):
    """Curved translucent warm skylight glass panels nestled between the cast-iron ribs."""
    mat_list = [mats["dome_glass"], mats["teal_copper"], mats["stained_amber"], mats["stained_teal"], mats["wrought_iron"]]
    bm = bmesh.new()

    # Matched 16-segment arch profile offset cleanly outside outer truss chord (ry_out=5.65, half-thick=0.055 -> max 5.705)
    # and purlins (max 5.710), guaranteeing >= 0.025m (> 0.015m) radial clearance with zero Z-fighting!
    ry = 5.740
    rz = 2.740
    z_spring = 4.36
    segs = 14
    thick = 0.03

    # Build continuous curved skylight shell from X=0.35 to X=17.65
    # Lower 2 segments on each side are solid oxidized copper eaves; upper 10 segments are glowing warm skylight glass!
    x0, x1 = 0.35, 17.65
    for i in range(segs):
        a0 = math.pi * (i / segs)
        a1 = math.pi * ((i + 1) / segs)
        p0_out = Vector((0.0, ry * math.cos(a0), z_spring + rz * math.sin(a0)))
        p1_out = Vector((0.0, ry * math.cos(a1), z_spring + rz * math.sin(a1)))
        p0_in = Vector((0.0, (ry - thick) * math.cos(a0), z_spring + (rz - thick) * math.sin(a0)))
        p1_in = Vector((0.0, (ry - thick) * math.cos(a1), z_spring + (rz - thick) * math.sin(a1)))

        is_copper_eave = (i < 2 or i >= segs - 2)
        if is_copper_eave:
            v = [
                bm.verts.new((x0, p0_out.y, p0_out.z)),
                bm.verts.new((x1, p0_out.y, p0_out.z)),
                bm.verts.new((x1, p1_out.y, p1_out.z)),
                bm.verts.new((x0, p1_out.y, p1_out.z)),
                bm.verts.new((x0, p0_in.y, p0_in.z)),
                bm.verts.new((x1, p0_in.y, p0_in.z)),
                bm.verts.new((x1, p1_in.y, p1_in.z)),
                bm.verts.new((x0, p1_in.y, p1_in.z)),
            ]
            for fi in [(0, 1, 2, 3), (4, 7, 6, 5), (0, 3, 7, 4), (1, 5, 6, 2)]:
                try:
                    f = bm.faces.new([v[k] for k in fi])
                    f.material_index = 1
                except ValueError:
                    pass
        else:
            # Single-layer double-sided clear glass pane to avoid double-wall alpha stacking
            v = [
                bm.verts.new((x0, p0_out.y, p0_out.z)),
                bm.verts.new((x1, p0_out.y, p0_out.z)),
                bm.verts.new((x1, p1_out.y, p1_out.z)),
                bm.verts.new((x0, p1_out.y, p1_out.z)),
            ]
            try:
                f = bm.faces.new(v)
                f.material_index = 0
            except ValueError:
                pass

    # Stained-Glass Semicircular Fanlights (琥珀金与青铜绿镶嵌彩绘玻璃半圆气窗) at West (X=0.35) & East (X=17.65)
    # Nestled strictly above the signboard (Z >= 5.30m) and inside the inner arch chord (ry=5.28, rz=2.30)
    fan_ry, fan_rz = 5.26, 2.28
    fan_z0 = 5.30
    fan_segs = 10
    ang_start = math.radians(26.0)
    ang_end = math.radians(154.0)
    for fx in (0.35, 17.65):
        # Inner lunette base bar at Z=5.30
        y_span = fan_ry * math.cos(ang_start)
        add_box(bm, fx - 0.032, fx + 0.032, -y_span, y_span, fan_z0 - 0.025, fan_z0 + 0.025, mat_idx=4)
        for i in range(fan_segs):
            a0 = ang_start + (ang_end - ang_start) * (i / fan_segs)
            a1 = ang_start + (ang_end - ang_start) * ((i + 1) / fan_segs)
            # Outer arc points along the iron arch rib
            y0_o, z0_o = fan_ry * math.cos(a0), z_spring + fan_rz * math.sin(a0)
            y1_o, z1_o = fan_ry * math.cos(a1), z_spring + fan_rz * math.sin(a1)
            # Inner arc points (concentric inner fanlight ring above signboard)
            y0_i, z0_i = 0.54 * y0_o, fan_z0 + 0.28 * (z0_o - fan_z0)
            y1_i, z1_i = 0.54 * y1_o, fan_z0 + 0.28 * (z1_o - fan_z0)
            # Outer alternating Amber-Gold & Bronze-Teal stained-glass wedge
            m_out = 2 if (i % 2 == 0) else 3
            m_in = 3 if (i % 2 == 0) else 2
            try:
                f_out = bm.faces.new([
                    bm.verts.new((fx, y0_i, z0_i)),
                    bm.verts.new((fx, y0_o, z0_o)),
                    bm.verts.new((fx, y1_o, z1_o)),
                    bm.verts.new((fx, y1_i, z1_i)),
                ])
                f_out.material_index = m_out
                f_in = bm.faces.new([
                    bm.verts.new((fx, 0.0, fan_z0)),
                    bm.verts.new((fx, y0_i, z0_i)),
                    bm.verts.new((fx, y1_i, z1_i)),
                ])
                f_in.material_index = m_in
            except ValueError:
                pass
            # Radial wrought-iron leading mullion between panes
            if i > 0:
                add_beam_between(
                    bm,
                    Vector((fx, y0_i * 0.4, fan_z0)),
                    Vector((fx, y0_o, z0_o)),
                    0.042, 0.032, mat_idx=4,
                )

    return finalize_object("PressPavilion_SkylightDome", bm, mat_list, col)


# ---------------------------------------------------------------------------
# Module 5: North & South Press Furnishings (Walnut Counters, Brass Racks,
#           Bundled Newspapers, Banker's Lamps, Hanging Gilded Notice Boards)
# ---------------------------------------------------------------------------

def build_press_furnishings(mats, col):
    """
    All narrative press furniture placed strictly in North/South side bays:
      Blender Y in [-5.40, -3.80] and [+3.80, +5.40] (Godot Z = ±3.8..±5.4m).
      Central corridor Y in [-3.6, +3.6] remains 100% open!
    """
    mat_list = [
        mats["walnut_dark"],    # 0
        mats["walnut_warm"],    # 1
        mats["brass"],          # 2
        mats["newsprint"],      # 3
        mats["twine_red"],      # 4
        mats["banker_green"],   # 5
        mats["banker_bulb"],    # 6
        mats["board_felt"],     # 7
        mats["press_blue"],     # 8
        mats["ink_dark"],       # 9
        mats["hemp_twine"],     # 10
        mats["ink_glass"],      # 11
        mats["aged_paper"],     # 12
        mats["frontpage_glow"], # 13
    ]
    bm = bmesh.new()

    # 3 furniture bays along X on both North & South sides
    bay_spans = [(1.15, 4.25), (5.25, 8.55), (9.45, 12.75), (13.75, 16.85)]

    for side in (-1, 1):
        # Direction pointing inward toward central promenade (Y=0)
        inward = -side

        for bx0, bx1 in bay_spans:
            bcx = 0.5 * (bx0 + bx1)
            bw = bx1 - bx0

            # 1. Walnut Reading Counter (Y = ±4.12 .. ±4.88, Z = 0.07 .. 0.90m)
            cy_near = side * 4.12
            cy_far = side * 4.88
            cy0, cy1 = min(cy_near, cy_far), max(cy_near, cy_far)

            # Recessed toe-kick base
            add_box(bm, bx0 + 0.06, bx1 - 0.06, cy0 + 0.05, cy1 - 0.05, -0.005, 0.18, mat_idx=0)
            # Main walnut cabinet body
            add_box(bm, bx0, bx1, cy0, cy1, 0.18, 0.85, mat_idx=0)
            # Decorative warm walnut raised front panels facing the promenade
            fp_y0 = cy_near + min(0.0, inward * 0.03)
            fp_y1 = cy_near + max(0.0, inward * 0.03)
            n_panels = 3
            pw = (bw - 0.24) / n_panels
            for ip in range(n_panels):
                px0 = bx0 + 0.12 + ip * pw + 0.04
                px1 = bx0 + 0.12 + (ip + 1) * pw - 0.04
                add_box(bm, px0, px1, fp_y0, fp_y1, 0.26, 0.76, mat_idx=1)
            # Overhanging beveled walnut countertop (Z=0.85..0.90)
            add_box(bm, bx0 - 0.04, bx1 + 0.04, cy0 - 0.04, cy1 + 0.04, 0.85, 0.90, mat_idx=1)
            # Brass footrail along promenade side (Y = ±3.96, Z = 0.18)
            fr_y = side * 3.96
            add_cylinder(bm, Vector((bcx, fr_y, 0.19)), 0.022, 0.022, bw - 0.16, segments=6, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_idx=2, cap_ends=False)
            for fx in (bx0 + 0.18, bcx, bx1 - 0.18):
                add_box(bm, fx - 0.02, fx + 0.02, min(fr_y, cy_near), max(fr_y, cy_near), 0.17, 0.21, mat_idx=2)

            # 2. Tiered Brass-Rail Newspaper Rack behind counter (Y = ±4.92 .. ±5.40, Z = 0.07 .. 2.22m)
            ry_near = side * 4.92
            ry_far = side * 5.40
            ry0, ry1 = min(ry_near, ry_far), max(ry_near, ry_far)
            # Back walnut upright frame & side stiles
            add_box(bm, bx0, bx1, min(ry_far, ry_far + inward * 0.05), max(ry_far, ry_far + inward * 0.05), -0.005, 2.22, mat_idx=0)
            add_box(bm, bx0, bx0 + 0.07, ry0, ry1, -0.005, 2.22, mat_idx=0)
            add_box(bm, bx1 - 0.07, bx1, ry0, ry1, -0.005, 2.22, mat_idx=0)
            # Top walnut & brass crown rail
            add_box(bm, bx0 - 0.03, bx1 + 0.03, ry0 - 0.02, ry1 + 0.02, 2.18, 2.26, mat_idx=1)

            # 3 stepped newspaper display ledges with gleaming brass retaining rails
            for ti, tz in enumerate((1.04, 1.44, 1.84)):
                step_in = 0.36 - ti * 0.09
                sy_front = ry_far + inward * step_in
                sy0, sy1 = min(ry_far, sy_front), max(ry_far, sy_front)
                add_box(bm, bx0 + 0.06, bx1 - 0.06, sy0, sy1, tz, tz + 0.04, mat_idx=1)
                # Brass retaining rod in front of displayed papers
                rail_y = sy_front - inward * 0.03
                add_cylinder(
                    bm, Vector((bcx, rail_y, tz + 0.14)), 0.015, 0.015, bw - 0.16,
                    segments=6, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_idx=2, cap_ends=False,
                )
                # Varied-height yellowed/sepia broadsheets & rolled newspaper tubes (卷筒报卷) on each tier
                for k in range(3):
                    nx = bx0 + 0.24 + k * ((bw - 0.48) / 2.7)
                    if ti == 0 and k == 2:
                        # Pair of rolled broadsheet tubes resting horizontally on bottom tier
                        for r_off, r_z in [(0.02, tz + 0.080)]:
                            add_cylinder(
                                bm, Vector((nx + 0.22, rail_y - inward * (0.04 + r_off), r_z)),
                                0.036, 0.036, 0.42, segments=5, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_idx=12,
                            )
                            add_cylinder(
                                bm, Vector((nx + 0.22, rail_y - inward * (0.04 + r_off), r_z)),
                                0.039, 0.039, 0.035, segments=5, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_idx=4,
                            )
                    else:
                        h_var = 0.26 + ((ti + k) % 3) * 0.045
                        w_var = 0.36 + ((k + 1) % 2) * 0.08
                        p_mat = 3 if (ti + k) % 2 == 0 else 12
                        hdr_m = 4 if (ti + k) % 3 != 1 else 8
                        add_box(bm, nx, nx + w_var, min(rail_y, rail_y - inward * 0.045), max(rail_y, rail_y - inward * 0.045), tz + 0.04, tz + 0.04 + h_var, mat_idx=p_mat)
                        add_box(bm, nx + 0.03, nx + w_var - 0.03, min(rail_y, rail_y - inward * 0.050), max(rail_y, rail_y - inward * 0.050), tz + h_var - 0.03, tz + h_var + 0.015, mat_idx=hdr_m)

            # 3. Staggered Yellowed/Sepia "Da Dong Daily" Newspaper Stacks + Rolled Broadsheet Scrolls + Brass Paperweight
            stack_y = side * 4.46
            for idx_s, (sx, rot_z, h_stack) in enumerate([
                (bx0 + 0.52, 0.08 * side, 0.22),
                (bx1 - 0.50, -0.09 * side, 0.18),
            ]):
                # Lower thick yellowed newsprint layer
                h_bot = h_stack * 0.58
                add_rotated_box(
                    bm, Vector((sx, stack_y, 0.90 + 0.5 * h_bot)),
                    Vector((0.38, 0.27, h_bot)), rot_euler=(0.0, 0.0, rot_z), mat_idx=12 if idx_s == 1 else 3,
                )
                # Upper slightly skewed aged-paper sub-stack for lived-in organic silhouette
                h_top = h_stack - h_bot
                add_rotated_box(
                    bm, Vector((sx + 0.012 * side, stack_y - 0.008 * side, 0.90 + h_bot + 0.5 * h_top)),
                    Vector((0.36, 0.25, h_top)), rot_euler=(0.0, 0.0, rot_z + 0.09 * side), mat_idx=3 if idx_s == 1 else 12,
                )
                # Crossed hemp-twine cords (#B99A6A) + vermilion wax seal
                add_rotated_box(
                    bm, Vector((sx, stack_y, 0.90 + 0.5 * h_stack)),
                    Vector((0.39, 0.016, h_stack + 0.012)), rot_euler=(0.0, 0.0, rot_z), mat_idx=10,
                )
                add_rotated_box(
                    bm, Vector((sx, stack_y, 0.90 + 0.5 * h_stack)),
                    Vector((0.016, 0.28, h_stack + 0.012)), rot_euler=(0.0, 0.0, rot_z), mat_idx=10,
                )
                add_rotated_box(
                    bm, Vector((sx, stack_y, 0.90 + h_stack + 0.008)),
                    Vector((0.10, 0.052, 0.012)), rot_euler=(0.0, 0.0, rot_z), mat_idx=4,
                )

            # Rolled newspaper scroll (卷筒报卷) + solid brass cube paperweight (黄铜镇纸) resting on counter
            rlx, rly = bx1 - 0.92, side * 4.30
            add_cylinder(
                bm, Vector((rlx, rly, 0.934)), 0.034, 0.034, 0.36, segments=5,
                rot_euler=(0.0, math.pi * 0.5, 0.22 * side), mat_idx=12,
            )
            add_cylinder(
                bm, Vector((rlx, rly, 0.934)), 0.037, 0.037, 0.030, segments=5,
                rot_euler=(0.0, math.pi * 0.5, 0.22 * side), mat_idx=4,
            )
            # Heavy polished brass paperweight cube holding corner of loose clippings
            add_box(bm, rlx - 0.16, rlx - 0.09, rly - 0.035, rly + 0.035, 0.90, 0.945, mat_idx=2)

            # 3b. Miniature Press Desk Props: Brass Telegraph Key, Acoustic Speaking Tube, Inkwell & Brass Letter Opener
            # Brass Telegraph Ticker Dome & Key Pedestal (黄铜电报打字机/收报机与传声底座) on inner two bays
            if bx0 in (5.25, 9.45):
                tkx, tky = bcx + 0.56, side * 4.44
                # Stepped walnut & brass ticker pedestal
                add_box(bm, tkx - 0.13, tkx + 0.13, tky - 0.09, tky + 0.09, 0.90, 0.94, mat_idx=0)
                # Brass ticker body & cylindrical bell housing
                add_cylinder(bm, Vector((tkx - 0.04, tky, 1.02)), 0.072, 0.065, 0.15, segments=6, mat_idx=2)
                # Ivory telegraph paper tape ribbon cascading from ticker onto counter
                add_rotated_box(
                    bm, Vector((tkx + 0.06, tky + inward * 0.06, 0.955)),
                    Vector((0.14, 0.026, 0.008)), rot_euler=(0.0, 0.35, -0.25 * side), mat_idx=3,
                )
                # Brass telegraph key beside ticker
                add_box(bm, tkx + 0.06, tkx + 0.16, tky - 0.014, tky + 0.014, 0.945, 0.960, mat_idx=2)
            # Vintage brass acoustic speaking-tube stand on outer two bays (bx0 == 1.15 or 13.75)
            if bx0 in (1.15, 13.75):
                stx = bx0 + 0.22 if bx0 < 5.0 else bx1 - 0.22
                sty = side * 4.72
                add_cylinder(bm, Vector((stx, sty, 0.92)), 0.065, 0.045, 0.04, segments=6, mat_idx=2)
                add_cylinder(bm, Vector((stx, sty, 1.21)), 0.022, 0.022, 0.56, segments=6, mat_idx=2, cap_ends=False)
                # Curved brass acoustic mouthpiece funnel pointing inward
                add_cylinder(
                    bm, Vector((stx, sty + inward * 0.06, 1.50)), 0.022, 0.068, 0.11,
                    segments=6, rot_euler=(inward * math.pi * 0.42, 0.0, 0.0), mat_idx=2,
                )
            # Open broadsheet reading page + Brass Paperweight Ruler Bar (压纸镇尺条) in front of banker's lamp
            shx, shy = bcx, side * 4.26
            add_box(bm, shx - 0.24, shx + 0.24, shy - 0.13, shy + 0.13, 0.90, 0.907, mat_idx=3)
            # Heavy chamfered brass paperweight bar + center grip knob
            add_box(bm, shx - 0.17, shx + 0.17, shy + side * 0.07 - 0.016, shy + side * 0.07 + 0.016, 0.907, 0.922, mat_idx=2)
            add_box(bm, shx - 0.018, shx + 0.018, shy + side * 0.07 - 0.016, shy + side * 0.07 + 0.016, 0.922, 0.936, mat_idx=2)

            # Faceted glass inkwell + brass collar + angled quill pen (羽毛笔) + slender brass letter opener
            ikx, iky = bcx - 0.36, side * 4.34
            add_box(bm, ikx - 0.038, ikx + 0.038, iky - 0.038, iky + 0.038, 0.90, 0.962, mat_idx=11)
            add_cylinder(bm, Vector((ikx, iky, 0.974)), 0.024, 0.020, 0.024, segments=6, mat_idx=2)
            # Angled ivory quill feather dipped in inkwell
            add_rotated_box(
                bm, Vector((ikx - 0.045, iky, 1.055)),
                Vector((0.012, 0.028, 0.19)), rot_euler=(0.0, -0.38, 0.15 * side), mat_idx=3,
            )
            # Brass letter opener resting obliquely on counter
            add_rotated_box(
                bm, Vector((ikx + 0.12, iky + inward * 0.04, 0.906)),
                Vector((0.20, 0.018, 0.008)), rot_euler=(0.0, 0.0, 0.32 * side), mat_idx=2,
            )

            # Retro Walnut & Brass Pencil Cup Stand (铅笔架) with 2 angled editorial pencils
            pcx, pcy = bcx + 0.36, side * 4.58
            add_cylinder(bm, Vector((pcx, pcy, 0.955)), 0.036, 0.040, 0.11, segments=6, mat_idx=0, cap_ends=False)
            add_cylinder(bm, Vector((pcx, pcy, 1.008)), 0.042, 0.042, 0.012, segments=6, mat_idx=2, cap_ends=False)
            add_rotated_box(bm, Vector((pcx - 0.014, pcy, 1.055)), Vector((0.010, 0.010, 0.16)), rot_euler=(0.14, -0.18, 0.0), mat_idx=4)
            add_rotated_box(bm, Vector((pcx + 0.014, pcy, 1.050)), Vector((0.010, 0.010, 0.15)), rot_euler=(-0.12, 0.20, 0.0), mat_idx=8)

            # 4. Brass Green-Shade Banker's Reading Lamp on Countertop (center of each bay)
            lx, ly, lz = bcx, side * 4.52, 0.90
            # Stepped brass base
            add_cylinder(bm, Vector((lx, ly, lz + 0.02)), 0.11, 0.085, 0.04, segments=6, mat_idx=2)
            # Brass stem
            add_cylinder(bm, Vector((lx, ly, lz + 0.19)), 0.016, 0.014, 0.32, segments=6, mat_idx=2, cap_ends=False)
            # Horizontal brass yoke holding emerald-green glass shade
            shade_z = lz + 0.37
            add_cylinder(bm, Vector((lx, ly, shade_z)), 0.012, 0.012, 0.32, segments=6, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_idx=2, cap_ends=False)
            # Curved banker's emerald-green glass shade (tilted slightly inward toward reader)
            add_rotated_box(
                bm,
                Vector((lx, ly + inward * 0.03, shade_z + 0.02)),
                Vector((0.28, 0.16, 0.09)),
                rot_euler=(inward * 0.28, 0.0, 0.0),
                mat_idx=5,
            )
            # Warm-amber underside diffuser liner + fuller glowing bulb tucked under green shade
            add_rotated_box(
                bm,
                Vector((lx, ly + inward * 0.03, shade_z - 0.022)),
                Vector((0.24, 0.13, 0.014)),
                rot_euler=(inward * 0.28, 0.0, 0.0),
                mat_idx=6,
            )
            add_uv_sphere(bm, Vector((lx, ly + inward * 0.025, shade_z - 0.036)), 0.056, segs=6, rings=4, mat_idx=6)

            # 5. Hanging Gilded Brass-Frame Notice Board (suspended from side arcade beam at Y=±3.92, Z=2.75..3.52)
            if bcx in (6.9, 11.1):
                by = side * 3.96
                bz0, bz1 = 2.78, 3.56
                # Suspension brass chains up to header beam Z=4.24
                for chx in (bcx - 0.72, bcx + 0.72):
                    add_cylinder(bm, Vector((chx, by, 3.90)), 0.012, 0.012, 0.68, segments=6, mat_idx=2, cap_ends=False)
                # Gilded brass outer frame
                add_box(bm, bcx - 0.98, bcx + 0.98, by - 0.038, by + 0.038, bz0, bz1, mat_idx=2)
                # Raised L-shaped brass corner brackets (微凸黄铜包角) on all 4 corners
                for sx_c in (-1, 1):
                    for sz_c in (-1, 1):
                        cx0 = (bcx + sx_c * 0.98) if sx_c < 0 else (bcx + 0.84)
                        cx1 = (bcx - 0.84) if sx_c < 0 else (bcx + 0.98)
                        cz0 = bz0 if sz_c < 0 else (bz1 - 0.045)
                        cz1 = (bz0 + 0.045) if sz_c < 0 else bz1
                        add_box(bm, cx0 - 0.012, cx1 + 0.012, by - 0.050, by + 0.050, cz0 - 0.010, cz1 + 0.010, mat_idx=2)
                        vx0 = (bcx - 0.992) if sx_c < 0 else (bcx + 0.945)
                        vx1 = (bcx - 0.945) if sx_c < 0 else (bcx + 0.992)
                        vz0 = bz0 if sz_c < 0 else (bz1 - 0.14)
                        vz1 = (bz0 + 0.14) if sz_c < 0 else bz1
                        add_box(bm, vx0, vx1, by - 0.050, by + 0.050, vz0, vz1, mat_idx=2)
                # Brass chain-eyelet loops atop frame
                for chx in (bcx - 0.72, bcx + 0.72):
                    add_box(bm, chx - 0.035, chx + 0.035, by - 0.035, by + 0.035, bz1, bz1 + 0.045, mat_idx=2)
                # Recessed dark green felt backing
                add_box(bm, bcx - 0.90, bcx + 0.90, by - 0.044, by + 0.044, bz0 + 0.07, bz1 - 0.07, mat_idx=7)
                # 3 pinned broadsheet notices on both faces with deep-blue/vermilion front-page headers & column lines
                for ni, p_off in enumerate((-0.54, 0.0, 0.54)):
                    px = bcx + p_off
                    add_box(bm, px - 0.20, px + 0.20, by - 0.052, by + 0.052, bz0 + 0.13, bz1 - 0.13, mat_idx=3)
                    # Alternating vermilion & deep-blue masthead blocks
                    hdr_mat = 4 if ni != 1 else 8
                    sub_mat = 8 if ni != 1 else 4
                    add_box(bm, px - 0.17, px + 0.17, by - 0.056, by + 0.056, bz1 - 0.23, bz1 - 0.16, mat_idx=hdr_mat)
                    # Secondary sub-headline color accent block
                    add_box(bm, px - 0.16, px + 0.06, by - 0.055, by + 0.055, bz1 - 0.30, bz1 - 0.26, mat_idx=sub_mat)
                    # Crisp dark-ink front-page column lines
                    for lz_line in (bz0 + 0.20, bz0 + 0.28, bz0 + 0.36):
                        add_box(bm, px - 0.16, px + 0.16, by - 0.055, by + 0.055, lz_line, lz_line + 0.022, mat_idx=9)

    # 6. Imperial Airship & Railway Timetable Framed Boards on inner faces of North/South brick piers (X=4.725, 9.0, 13.275)
    for side in (-1, 1):
        inward = -side
        wy = side * 5.505
        for px in (4.725, 9.0, 13.275):
            tz0, tz1 = 1.62, 2.66
            tw = 0.34  # 0.68m wide
            # Deep walnut outer frame
            fy0, fy1 = min(wy, wy + inward * 0.045), max(wy, wy + inward * 0.045)
            add_box(bm, px - tw, px + tw, fy0, fy1, tz0, tz1, mat_idx=0)
            # Brass inner bezel frame
            by0, by1 = min(wy + inward * 0.040, wy + inward * 0.056), max(wy + inward * 0.040, wy + inward * 0.056)
            add_box(bm, px - tw + 0.035, px + tw - 0.035, by0, by1, tz0 + 0.035, tz1 - 0.035, mat_idx=2)
            # Light cream timetable board face
            py0, py1 = min(wy + inward * 0.052, wy + inward * 0.064), max(wy + inward * 0.052, wy + inward * 0.064)
            add_box(bm, px - tw + 0.055, px + tw - 0.055, py0, py1, tz0 + 0.055, tz1 - 0.055, mat_idx=3)
            # Top header bar (deep blue for Airship / vermilion for Railway alternating)
            ly0, ly1 = min(wy + inward * 0.062, wy + inward * 0.070), max(wy + inward * 0.062, wy + inward * 0.070)
            hdr_m = 8 if px != 9.0 else 4
            add_box(bm, px - tw + 0.075, px + tw - 0.075, ly0, ly1, tz1 - 0.16, tz1 - 0.08, mat_idx=hdr_m)
            # Horizontal schedule grid lines (5 rows) + vertical time-column divider
            for row_i in range(5):
                rz = tz0 + 0.14 + row_i * 0.145
                add_box(bm, px - tw + 0.075, px + tw - 0.075, ly0, ly1, rz, rz + 0.016, mat_idx=9)
            add_box(bm, px - 0.010, px + 0.010, ly0, ly1, tz0 + 0.10, tz1 - 0.18, mat_idx=9)
            # Small gilded brass crest medallion at top center of frame
            add_box(bm, px - 0.11, px + 0.11, fy0, fy1, tz1, tz1 + 0.06, mat_idx=2)

    # 6b. Floor-Stacked Twine-Tied Newsprint Delivery Bundles (地面捆扎报堆) beside mid-aisle counter ends (X=4.55 & 13.45, Y=±4.46)
    for side in (-1, 1):
        for fx_b in (4.54, 13.46):
            fy_b = side * 4.46
            # 2-tier heavy rotated delivery bundle stack resting flush on Z=-0.005m floor
            for tier_i, (tz0, th, rz_b) in enumerate([(-0.005, 0.30, 0.08 * side), (0.295, 0.27, -0.09 * side)]):
                add_rotated_box(
                    bm, Vector((fx_b, fy_b, tz0 + 0.5 * th)),
                    Vector((0.42, 0.30, th)), rot_euler=(0.0, 0.0, rz_b),
                    mat_idx=3 if tier_i % 2 == 0 else 12,
                )
                # Hemp twine cross-straps
                add_rotated_box(
                    bm, Vector((fx_b, fy_b, tz0 + 0.5 * th)),
                    Vector((0.43, 0.020, th + 0.01)), rot_euler=(0.0, 0.0, rz_b), mat_idx=10,
                )
                add_rotated_box(
                    bm, Vector((fx_b, fy_b, tz0 + 0.5 * th)),
                    Vector((0.020, 0.31, th + 0.01)), rot_euler=(0.0, 0.0, rz_b), mat_idx=10,
                )
            # Vermilion top shipping seal
            add_rotated_box(
                bm, Vector((fx_b, fy_b, 0.572)),
                Vector((0.12, 0.06, 0.012)), rot_euler=(0.0, 0.0, -0.09 * side), mat_idx=4,
            )

    # 7. Four Floor-Standing "Today's Front Page" Slanted Newspaper Easels (入口头版报架画架)
    # Placed cleanly in the 4 entrance corner alcoves (X=0.88 & 17.12, Y=±4.58), angled inward toward pedestrians
    for ex, yaw_dir in [(0.88, 1.0), (17.12, -1.0)]:
        for side in (-1, 1):
            ey = side * 4.58
            yaw = yaw_dir * side * 0.42  # angled gently toward incoming corridor traffic
            c_y, s_y = math.cos(yaw), math.sin(yaw)

            def easel_pt(lx: float, ly: float, lz: float) -> Vector:
                return Vector((ex + lx * c_y - ly * s_y, ey + lx * s_y + ly * c_y, lz))

            # Front 2 walnut A-frame legs (grounded at Z=-0.005..1.48, slightly tilted back)
            for leg_x in (-0.23, 0.23):
                add_rotated_box(
                    bm, easel_pt(leg_x, 0.02, 0.74), Vector((0.042, 0.042, 1.50)),
                    rot_euler=(0.14 * (-side), 0.0, yaw), mat_idx=0,
                )
            # Rear angled walnut kick-stand leg
            add_rotated_box(
                bm, easel_pt(0.0, 0.26 * side, 0.68), Vector((0.040, 0.040, 1.42)),
                rot_euler=(-0.34 * (-side), 0.0, yaw), mat_idx=0,
            )
            # Lower brass display tray ledge & crossbar (Z=0.72)
            add_rotated_box(
                bm, easel_pt(0.0, -0.02 * side, 0.72), Vector((0.60, 0.08, 0.036)),
                rot_euler=(0.14 * (-side), 0.0, yaw), mat_idx=2,
            )
            # Deep walnut & gilded brass display frame (0.56m wide x 0.74m tall, centered at Z=1.10)
            tilt = 0.16 * (-side)
            add_rotated_box(
                bm, easel_pt(0.0, 0.04 * side, 1.10), Vector((0.58, 0.045, 0.76)),
                rot_euler=(tilt, 0.0, yaw), mat_idx=0,
            )
            add_rotated_box(
                bm, easel_pt(0.0, 0.022 * side, 1.10), Vector((0.54, 0.028, 0.72)),
                rot_euler=(tilt, 0.0, yaw), mat_idx=2,
            )
            # Softly glowing yellowed "Today's Front Page" broadsheet face (微发光泛黄大报版面)
            add_rotated_box(
                bm, easel_pt(0.0, 0.006 * side, 1.10), Vector((0.48, 0.018, 0.66)),
                rot_euler=(tilt, 0.0, yaw), mat_idx=13,
            )
            # Vermilion masthead + dark-ink rule + deep-blue lead block + bold ink headline & column divider texture
            add_rotated_box(
                bm, easel_pt(0.0, -0.004 * side, 1.35), Vector((0.42, 0.014, 0.068)),
                rot_euler=(tilt, 0.0, yaw), mat_idx=4,
            )
            # Crisp dark-ink horizontal rule beneath masthead
            add_rotated_box(
                bm, easel_pt(0.0, -0.005 * side, 1.295), Vector((0.42, 0.012, 0.014)),
                rot_euler=(tilt, 0.0, yaw), mat_idx=9,
            )
            # Left deep-blue feature block + right bold dark-ink horizontal headline bar
            add_rotated_box(
                bm, easel_pt(-0.11, -0.004 * side, 1.215), Vector((0.19, 0.014, 0.095)),
                rot_euler=(tilt, 0.0, yaw), mat_idx=8,
            )
            add_rotated_box(
                bm, easel_pt(0.105, -0.005 * side, 1.238), Vector((0.20, 0.013, 0.034)),
                rot_euler=(tilt, 0.0, yaw), mat_idx=9,
            )
            add_rotated_box(
                bm, easel_pt(0.105, -0.005 * side, 1.182), Vector((0.18, 0.012, 0.018)),
                rot_euler=(tilt, 0.0, yaw), mat_idx=9,
            )
            # Vertical central column rule + crisp horizontal news-copy lines
            add_rotated_box(
                bm, easel_pt(0.0, -0.005 * side, 0.995), Vector((0.012, 0.012, 0.30)),
                rot_euler=(tilt, 0.0, yaw), mat_idx=9,
            )
            for row_z, thick_r in [(1.115, 0.024), (1.035, 0.018), (0.955, 0.018), (0.875, 0.018)]:
                add_rotated_box(
                    bm, easel_pt(0.0, -0.005 * side, row_z), Vector((0.41, 0.012, thick_r)),
                    rot_euler=(tilt, 0.0, yaw), mat_idx=9,
                )

    return finalize_object("PressPavilion_PressFurnishings", bm, mat_list, col)


# ---------------------------------------------------------------------------
# Module 6: Overhead Vault Brass Chandeliers (Strictly Z >= 4.45m)
# ---------------------------------------------------------------------------

def build_vault_chandeliers(mats, col):
    """
    3 grand Taisho brass & warm-glow chandeliers suspended along the vault crown
    at X = 4.725, 9.0, 13.275, Y = 0.0, with lowest finial at Z = 4.55m (> 4.20m clear zone!).
    """
    mat_list = [mats["brass"], mats["wrought_iron"], mats["chandelier_glow"], mats["filament_core"]]
    bm = bmesh.new()

    for lx in (4.725, 9.0, 13.275):
        z_top = 6.72
        z_ring = 4.92
        # Ceiling brass canopy medallion at vault rib
        add_cylinder(bm, Vector((lx, 0.0, z_top - 0.05)), 0.14, 0.06, 0.10, segments=6, mat_idx=0)
        # Vertical brass suspension rod from vault rib
        add_cylinder(bm, Vector((lx, 0.0, 0.5 * (z_top + z_ring))), 0.025, 0.025, z_top - z_ring, segments=6, mat_idx=0, cap_ends=False)
        # 3 decorative brass collar rings along suspension rod
        for rz_ring in (5.42, 5.88, 6.34):
            add_cylinder(bm, Vector((lx, 0.0, rz_ring)), 0.068, 0.068, 0.042, segments=6, mat_idx=0, cap_ends=False)
            add_cylinder(bm, Vector((lx, 0.0, rz_ring)), 0.076, 0.076, 0.014, segments=6, mat_idx=1, cap_ends=False)
        # Central brass hub, decorative crown ring & glowing main globe
        add_cylinder(bm, Vector((lx, 0.0, z_ring + 0.16)), 0.13, 0.06, 0.09, segments=6, mat_idx=1)
        add_cylinder(bm, Vector((lx, 0.0, z_ring + 0.08)), 0.20, 0.10, 0.12, segments=6, mat_idx=0)
        add_uv_sphere(bm, Vector((lx, 0.0, z_ring - 0.14)), 0.20, segs=10, rings=6, mat_idx=2)
        # Warm incandescent filament core & brass socket inside main frosted globe
        add_cylinder(bm, Vector((lx, 0.0, z_ring - 0.04)), 0.025, 0.025, 0.08, segments=6, mat_idx=0)
        add_box(bm, lx - 0.055, lx + 0.055, -0.055, 0.055, z_ring - 0.19, z_ring - 0.07, mat_idx=3)
        # Multi-tiered brass bottom finial pendant drop (lowest tip at Z = 4.44m > 4.20m!)
        add_cylinder(bm, Vector((lx, 0.0, z_ring - 0.35)), 0.068, 0.036, 0.05, segments=6, mat_idx=0)
        add_cylinder(bm, Vector((lx, 0.0, z_ring - 0.41)), 0.045, 0.045, 0.045, segments=6, mat_idx=0)
        add_cylinder(bm, Vector((lx, 0.0, z_ring - 0.46)), 0.034, 0.008, 0.075, segments=6, mat_idx=0)
        # 4 radial wrought-iron & brass arms with secondary globes
        for k in range(3):
            ang = k * (math.pi * 0.5) + math.pi * 0.25
            ax, ay = 0.58 * math.cos(ang), 0.58 * math.sin(ang)
            add_rotated_box(
                bm,
                Vector((lx + 0.5 * ax, 0.5 * ay, z_ring + 0.04)),
                Vector((0.58, 0.03, 0.03)),
                rot_euler=(0.0, 0.0, ang),
                mat_idx=1,
            )
            add_cylinder(bm, Vector((lx + ax, ay, z_ring + 0.04)), 0.10, 0.04, 0.07, segments=6, mat_idx=0)
            add_uv_sphere(bm, Vector((lx + ax, ay, z_ring - 0.08)), 0.10, segs=6, rings=4, mat_idx=2)
            add_box(bm, lx + ax - 0.032, lx + ax + 0.032, ay - 0.032, ay + 0.032, z_ring - 0.112, z_ring - 0.048, mat_idx=3)

    return finalize_object("PressPavilion_VaultChandeliers", bm, mat_list, col)


# ---------------------------------------------------------------------------
# Scene Assembly & Export
# ---------------------------------------------------------------------------

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def main():
    clear_scene()
    os.makedirs(OUT_DIR, exist_ok=True)

    col = bpy.data.collections.new("PressPavilion")
    bpy.context.scene.collection.children.link(col)

    mats = build_materials()

    objs = [
        build_floor_and_promenade(mats, col),
        build_side_arcade_walls(mats, col),
        build_cast_iron_structure(mats, col),
        build_glass_dome(mats, col),
        build_press_furnishings(mats, col),
        build_vault_chandeliers(mats, col),
    ]

    bpy.ops.object.select_all(action="DESELECT")
    total_verts = 0
    total_faces = 0
    total_tris = 0
    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))

    # Round 6 3C, Grounding & Clearance Audit
    corridor_violations = 0
    min_corridor_half_w = 99.0
    min_portal_clear_z = 99.0
    degenerate_faces = 0

    for obj in objs:
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        me = obj.data
        total_verts += len(me.vertices)
        total_faces += len(me.polygons)
        for p in me.polygons:
            total_tris += max(1, len(p.vertices) - 2)
            if p.area < 1e-8:
                degenerate_faces += 1
        for v in me.vertices:
            w = obj.matrix_world @ v.co
            min_co.x = min(min_co.x, w.x)
            min_co.y = min(min_co.y, w.y)
            min_co.z = min(min_co.z, w.z)
            max_co.x = max(max_co.x, w.x)
            max_co.y = max(max_co.y, w.y)
            max_co.z = max(max_co.z, w.z)
            if 0.01 < w.z < 4.20:
                min_corridor_half_w = min(min_corridor_half_w, abs(w.y))
                if abs(w.y) < 3.60:
                    corridor_violations += 1
            if abs(w.y) < 3.60 and w.z > 0.5 and (w.x < 1.0 or w.x > 17.0):
                min_portal_clear_z = min(min_portal_clear_z, w.z)

    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    size_bytes = os.path.getsize(OUT_GLB)
    total_mat_slots = 0
    empty_mat_slots = 0
    uv_ok_count = 0
    unique_mats = set()
    for obj in objs:
        me = obj.data
        total_mat_slots += len(me.materials)
        used = {p.material_index for p in me.polygons}
        for idx, m in enumerate(me.materials):
            if m is None or idx not in used:
                empty_mat_slots += 1
            else:
                unique_mats.add(m.name)
        if len(me.uv_layers) >= 1 and len(me.uv_layers[0].data) == len(me.loops):
            uv_ok_count += 1

    print("=== PressPavilion.glb Round 16 Visual Audit Polish Summary ===")
    print(f"Output: {OUT_GLB}")
    print(f"Nodes (Sub-meshes): {len(objs)} | Valid UV Layers: {uv_ok_count}/{len(objs)}")
    print(f"Material Slots (Draw-Call Primitives): {total_mat_slots} | Unique Materials: {len(unique_mats)} | Empty/Unused Slots: {empty_mat_slots}")
    print(f"Vertices: {total_verts} | Faces: {total_faces} | Triangles: {total_tris} | Degenerate Faces: {degenerate_faces}")
    print(f"Godot   Bounds X: [{min_co.x:.3f}, {max_co.x:.3f}], Y: [{min_co.z:.3f}, {max_co.z:.3f}], Z: [{-max_co.y:.3f}, {-min_co.y:.3f}]")
    print(f"Central Promenade Clear Width: {min_corridor_half_w * 2.0:.3f}m | Portal Clear Height: {min_portal_clear_z:.3f}m | Violations: {corridor_violations}")
    print(f"File Size: {size_bytes} bytes ({size_bytes / 1024.0:.1f} KB / {size_bytes / (1024.0 * 1024.0):.3f} MB)")


if __name__ == "__main__":
    main()
