#!/usr/bin/env python3
"""
Procedural Blender 5.3.0 modeling script for:
  assets/architecture/prologue/S7CornerTeaPlaza.glb

Segment S7 — Sloped Granite Ramp (S7-A), 1900s Corner Tea Plaza (S7-B),
and ArchwayGate Level Apron (S7-C).

Coordinate Contract (Godot local -> Blender via g2b(gx, gy, gz) = (gx, -gz, gy)):
  - Local origin (0, 0, 0) = World (+54.0, 16.8, -56.0) [S6 skybridge north exit]
  - S7-A Sloped Granite Ramp: gx = 0.0..28.0m, gz = 0.0, gy = 0.000 -> +0.600m (2.14%, 1.23 deg)
  - S7-B 1900s Corner Tea Plaza: 12m x 10m around (+28.0, +0.600, 0.0) [World (+82, 17.4, -56)]
  - S7-C Ceremonial Steps & Apron:
      * gz = +5.0..+7.0 (World Z = -51.0..-49.0): 4 steps (4 x 150 x 500mm) + 900mm rickshaw ramps
      * gz = +7.0..+20.0 (World Z = -49.0..-36.0): 100% flat at gy = +1.200m (World Y = 18.000m)
        Zero float under ArchwayGate at local (+28.0, +1.200, +12.0) [World (+82, 18.0, -44)].
  - Smooth Colliders (-colonly): ramp, plaza floor, 16.7 deg step ramp, level apron,
      1.3m cliff guardrail, and simplified stove/table/post boxes.
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_GLB = os.path.join(
    REPO_ROOT, "assets", "architecture", "prologue", "S7CornerTeaPlaza.glb"
)
MAX_GLB_BYTES = 1_400_000  # Strict < 1.4 MB (Round 8 budget)

# Primary spatial constants (Godot local meters)
RAMP_LEN = 28.0
RAMP_RISE = 0.600
RAMP_SLOPE = RAMP_RISE / RAMP_LEN  # 0.02142857 (2.14%, 1.2275 deg)

PLAZA_Y = 0.600
PLAZA_X0 = 24.0
PLAZA_X1 = 36.0  # 12.0m east-west
PLAZA_Z0 = -5.0
PLAZA_Z1 = 5.0   # 10.0m north-south

STEP_Z0 = 5.0
STEP_Z1 = 7.0    # 2.0m run (4 x 0.500m)
APRON_Y = 1.200  # World Y = 18.000m
APRON_Z1 = 20.0  # World Z = -36.0m (S8 start)
CENTER_X = 28.0  # World X = +82.0m


# ---------------------------------------------------------------------------
# Coordinate & Material Helpers
# ---------------------------------------------------------------------------

def g2b(gx: float, gy: float, gz: float) -> Vector:
    """Convert Godot local (X-east, Y-up, Z-south) to Blender (X-east, Y-north, Z-up)."""
    return Vector((gx, -gz, gy))


def ramp_y(gx: float) -> float:
    """Exact sloped granite ramp elevation at gx in [0, 28]."""
    t = max(0.0, min(1.0, gx / RAMP_LEN))
    return t * RAMP_RISE


def srgb_hex_to_linear(hex_str: str) -> tuple[float, float, float, float]:
    h = hex_str.lstrip("#")
    r, g, b = (int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4))

    def to_lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (to_lin(r), to_lin(g), to_lin(b), 1.0)


def make_pbr_material(
    name: str,
    hex_color: str,
    roughness: float = 0.84,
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


def create_palette() -> tuple[list[bpy.types.Material], dict[str, int]]:
    """Consolidated 12-material Ligne Claire retro-gouache PBR palette (<= 12 budget)."""
    base_specs = [
        # Stone & Masonry (2 shared granite/ashlar tiers)
        ("granite_warm",  "Mat_GraniteWarm",      "#B8AFA2", 0.84, 0.00, None, 0.0),
        ("granite_cool",  "Mat_GraniteBluestone", "#888176", 0.84, 0.00, None, 0.0),
        # Metals (3 shared metal tiers)
        ("wrought_iron",  "Mat_WroughtIronDark",  "#2B2E33", 0.45, 0.76, None, 0.0),
        ("copper",        "Mat_HammeredCopper",   "#BD7648", 0.28, 0.89, None, 0.0),
        # Brick & Firebox (2 tiers)
        ("stove_brick",   "Mat_TigerStoveBrick",  "#9E4A38", 0.88, 0.00, None, 0.0),
        ("ember_glow",    "Mat_FireboxEmber",     "#FF6E24", 0.35, 0.00, "#FF6E24", 3.4),
        # Bamboo, Oilcloth & Timber (3 tiers)
        ("bamboo_pole",   "Mat_BambooNatural",    "#AE945A", 0.60, 0.00, None, 0.0),
        ("oilcloth_a",    "Mat_OilclothCanvas",   "#C6AC7E", 0.76, 0.00, None, 0.0),
        ("timber_dark",   "Mat_TimberDarkCedar",  "#523522", 0.70, 0.00, None, 0.0),
        # Porcelain (2 tiers: white & cobalt blue 盖碗)
        ("porcelain_wht", "Mat_PorcelainGaiwan",  "#EFECE4", 0.20, 0.00, None, 0.0),
    ]
    assert len(base_specs) <= 12
    mats = []
    idx = {}
    for i, (key, mname, hex_c, rough, met, em_hex, em_str) in enumerate(base_specs):
        mats.append(make_pbr_material(mname, hex_c, rough, met, em_hex, em_str))
        idx[key] = i

    # Alias semantic keys cleanly onto the 12 shared materials (zero geometry removed)
    aliases = {
        "porcelain_blu": "porcelain_wht",
        "granite_main": "granite_warm",
        "granite_kerb": "granite_warm",
        "granite_rib":  "granite_cool",
        "stone_dark":   "granite_cool",
        "cast_iron":    "wrought_iron",
        "drain_void":   "wrought_iron",
        "coal_black":   "wrought_iron",
        "galv_tin":     "wrought_iron",
        "galv_soot":    "wrought_iron",
        "brass":        "copper",
        "bamboo_slat":  "bamboo_pole",
        "bamboo_node":  "timber_dark",
        "rope_hemp":    "oilcloth_a",
        "oilcloth_b":   "oilcloth_a",
        "timber_mid":   "timber_dark",
        "collider":     "granite_cool",
    }
    for alias, target in aliases.items():
        idx[alias] = idx[target]
    return mats, idx


# ---------------------------------------------------------------------------
# BMesh Geometry Primitives (Godot-coordinate-first)
# ---------------------------------------------------------------------------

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
    merge_dist: float = 0.0004,
) -> bpy.types.Object:
    if merge_dist > 0.0:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=merge_dist)
        bmesh.ops.dissolve_degenerate(bm, dist=merge_dist, edges=list(bm.edges))
    degen = [f for f in bm.faces if f.calc_area() < 1e-7]
    if degen:
        bmesh.ops.delete(bm, geom=degen, context="FACES")

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_box_uv(bm, scale=uv_scale)

    used_indices = sorted(
        {f.material_index for f in bm.faces if 0 <= f.material_index < len(materials)}
    )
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
    segments: int = 8,
    mat_idx: int = 0,
    rot_blender_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    cap_ends: bool = True,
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
        cap_ends=cap_ends,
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


def add_pipe_between_g(
    bm: bmesh.types.BMesh,
    p0_g: tuple[float, float, float],
    p1_g: tuple[float, float, float],
    radius: float,
    segments: int = 6,
    mat_idx: int = 0,
    radius2: float | None = None,
) -> None:
    v0 = g2b(*p0_g)
    v1 = g2b(*p1_g)
    delta = v1 - v0
    length = delta.length
    if length < 1e-5:
        return
    mid = (v0 + v1) * 0.5
    quat = Vector((0.0, 0.0, 1.0)).rotation_difference(delta.normalized())
    xform = Matrix.Translation(mid) @ quat.to_matrix().to_4x4()
    r2 = radius if radius2 is None else radius2
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=r2,
        depth=length,
        matrix=xform,
    )
    verts = set(res["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def add_hex_prism_g(
    bm: bmesh.types.BMesh,
    pts_top_g: list[tuple[float, float, float]],
    pts_bot_g: list[tuple[float, float, float]],
    mat_idx: int = 0,
) -> None:
    """Create a closed 6-face hexahedron from 4 top corners (CCW) and 4 bottom corners."""
    vt = [bm.verts.new(g2b(*p)) for p in pts_top_g]
    vb = [bm.verts.new(g2b(*p)) for p in pts_bot_g]
    quads = [
        (vt[0], vt[1], vt[2], vt[3]),  # top
        (vb[3], vb[2], vb[1], vb[0]),  # bottom
        (vb[0], vb[1], vt[1], vt[0]),
        (vb[1], vb[2], vt[2], vt[1]),
        (vb[2], vb[3], vt[3], vt[2]),
        (vb[3], vb[0], vt[0], vt[3]),
    ]
    for q in quads:
        try:
            f = bm.faces.new(q)
            f.material_index = mat_idx
        except ValueError:
            pass


def add_sloped_slab_x(
    bm: bmesh.types.BMesh,
    x0: float,
    x1: float,
    z0: float,
    z1: float,
    y_top0: float,
    y_top1: float,
    thickness: float,
    mat_idx: int = 0,
) -> None:
    top = [
        (x0, y_top0, z0),
        (x1, y_top1, z0),
        (x1, y_top1, z1),
        (x0, y_top0, z1),
    ]
    bot = [
        (x0, y_top0 - thickness, z0),
        (x1, y_top1 - thickness, z0),
        (x1, y_top1 - thickness, z1),
        (x0, y_top0 - thickness, z1),
    ]
    add_hex_prism_g(bm, top, bot, mat_idx=mat_idx)


def add_sloped_slab_z(
    bm: bmesh.types.BMesh,
    x0: float,
    x1: float,
    z0: float,
    z1: float,
    y_top0: float,
    y_top1: float,
    thickness: float,
    mat_idx: int = 0,
) -> None:
    top = [
        (x0, y_top0, z0),
        (x1, y_top0, z0),
        (x1, y_top1, z1),
        (x0, y_top1, z1),
    ]
    bot = [
        (x0, y_top0 - thickness, z0),
        (x1, y_top0 - thickness, z0),
        (x1, y_top1 - thickness, z1),
        (x0, y_top1 - thickness, z1),
    ]
    add_hex_prism_g(bm, top, bot, mat_idx=mat_idx)


# ---------------------------------------------------------------------------
# Section 1: S7-A Sloped Granite Ramp (gx = 0..28m, gz = -2.6..+2.6m)
# ---------------------------------------------------------------------------

def build_s7a_ramp(bm: bmesh.types.BMesh, m: dict[str, int]) -> None:
    # 1. Sub-slab roadbed recessed 12mm below finished granite paving (zero z-fighting!)
    add_sloped_slab_x(bm, 0.0, 24.0, -2.20, 1.98, ramp_y(0.0) - 0.012, ramp_y(24.0) - 0.012, 0.455, m["stone_dark"])
    add_sloped_slab_x(bm, 24.0, 28.0, -2.25, 2.25, ramp_y(24.0) - 0.012, ramp_y(28.0) - 0.012, 0.455, m["stone_dark"])

    # Recessed south gutter bed (gx = 0..24, gz = +1.98 .. +2.20, -0.028m below roadway)
    add_sloped_slab_x(bm, 0.0, 24.0, 1.98, 2.20, ramp_y(0.0) - 0.028, ramp_y(24.0) - 0.028, 0.45, m["granite_cool"])

    # Longitudinal dressed-granite curb border strips + staggered running-bond ashlar flagstones
    add_sloped_slab_x(bm, 0.0, 24.0, -2.19, -1.78, ramp_y(0.0) + 0.002, ramp_y(24.0) + 0.002, 0.020, m["granite_kerb"])
    add_sloped_slab_x(bm, 0.0, 24.0, 1.58, 1.97, ramp_y(0.0) + 0.002, ramp_y(24.0) + 0.002, 0.024, m["granite_kerb"])
    lane_zs = [(-1.76, -0.60), (-0.58, 0.52), (0.54, 1.56)]
    for lane_idx, (zl, zh) in enumerate(lane_zs):
        offset_x = 0.70 if (lane_idx % 2 == 1) else 0.0
        x_cur = -offset_x
        tile_idx = 0
        while x_cur < 28.0:
            xa = max(0.0, x_cur) + 0.010
            xb = min(28.0, x_cur + 1.40) - 0.010
            if xb - xa > 0.12:
                # Warm granite dominant with subtle staggered bluestone flagstones (no crosswalk stripes)
                is_cool = ((tile_idx + lane_idx * 2) % 4 == 0)
                mat_stone = m["granite_cool"] if is_cool else m["granite_warm"]
                dy_t = -0.0015 if is_cool else 0.0005
                add_sloped_slab_x(bm, xa, xb, zl, zh, ramp_y(xa) + dy_t, ramp_y(xb) + dy_t, 0.014 + 0.004 * (lane_idx + (tile_idx % 3)), mat_stone)
            x_cur += 1.40
            tile_idx += 1
    # Transition edge strips for gx=24..28
    add_sloped_slab_x(bm, 24.0, 28.0, -2.24, -1.76, ramp_y(24.0) + 0.002, ramp_y(28.0) + 0.002, 0.028, m["granite_warm"])
    add_sloped_slab_x(bm, 24.0, 28.0, 1.58, 2.24, ramp_y(24.0) + 0.002, ramp_y(28.0) + 0.002, 0.032, m["granite_warm"])

    # 2. Transverse anti-slip stone ribs (防滑石楞, 18mm high @ 1.2m pitch, visual only)
    x_rib = 0.60
    while x_rib <= 27.40:
        rx0, rx1 = x_rib - 0.045, x_rib + 0.045
        z_end = 1.92 if x_rib < 24.0 else 2.15
        add_sloped_slab_x(
            bm, rx0, rx1, -2.10, z_end,
            ramp_y(rx0) + 0.018, ramp_y(rx1) + 0.018,
            0.022, m["granite_rib"]
        )
        x_rib += 1.20

    # 3. Granite kerbs along north (gz = -2.60..-2.20) & south (gz = +2.20..+2.60) for gx = 0..24m
    n_kerbs = 16
    k_len = 24.0 / n_kerbs  # 1.50m per ashlar kerb block
    for i in range(n_kerbs):
        ka = i * k_len + 0.008
        kb = (i + 1) * k_len - 0.008
        add_sloped_slab_x(bm, ka, kb, -2.60, -2.20, ramp_y(ka) + 0.11, ramp_y(kb) + 0.11, 0.59, m["granite_kerb"])
        add_sloped_slab_x(bm, ka, kb, 2.20, 2.60, ramp_y(ka) + 0.11, ramp_y(kb) + 0.11, 0.59, m["granite_kerb"])

    # 4. Recessed cast-iron drainage gullies along south kerb (every 3.6m)
    for gx_gully in (2.4, 6.0, 9.6, 13.2, 16.8, 20.4):
        # Dark recessed sump void
        add_sloped_slab_x(
            bm, gx_gully - 0.28, gx_gully + 0.28, 1.99, 2.19,
            ramp_y(gx_gully - 0.28) - 0.022, ramp_y(gx_gully + 0.28) - 0.022,
            0.02, m["drain_void"]
        )
        # Cast-iron perimeter frame
        add_sloped_slab_x(
            bm, gx_gully - 0.30, gx_gully + 0.30, 1.98, 2.01,
            ramp_y(gx_gully - 0.30) - 0.008, ramp_y(gx_gully + 0.30) - 0.008,
            0.022, m["cast_iron"]
        )
        add_sloped_slab_x(
            bm, gx_gully - 0.30, gx_gully + 0.30, 2.17, 2.20,
            ramp_y(gx_gully - 0.30) - 0.008, ramp_y(gx_gully + 0.30) - 0.008,
            0.022, m["cast_iron"]
        )
        # 7 transverse iron grate bars
        for b_i in range(7):
            bx = gx_gully - 0.24 + b_i * 0.08
            dz_b = 0.002 * (b_i % 2)
            add_sloped_slab_x(
                bm, bx - 0.015, bx + 0.015, 1.99 + dz_b, 2.19 - dz_b,
                ramp_y(bx) - 0.007, ramp_y(bx) - 0.007,
                0.018, m["cast_iron"]
            )

    # 5. Lower Chongqing Baokan (堡坎) cliff retaining masonry + ashlar coursing + battered buttresses + weep holes
    add_sloped_slab_x(bm, 0.0, 24.0, -1.65, 2.60, ramp_y(0.0) - 0.48, ramp_y(24.0) - 0.48, 2.40, m["stone_dark"])

    # Horizontal dressed-stone ashlar coursing bands & base plinth molding along S7-A south & north walls
    for dy_band, bh, proj, bmat in (
        (-0.56, 0.18, 0.09, m["granite_warm"]),   # Under-slab cornice belt course
        (-1.26, 0.14, 0.06, m["granite_warm"]),   # Upper ashlar stringcourse
        (-1.98, 0.14, 0.07, m["granite_warm"]),   # Lower ashlar stringcourse
        (-2.68, 0.36, 0.14, m["granite_kerb"]),   # Heavy battered base plinth
    ):
        add_sloped_slab_x(bm, 0.0, 24.0, 2.594, 2.60 + proj, ramp_y(0.0) + dy_band, ramp_y(24.0) + dy_band, bh, bmat)
        add_sloped_slab_x(bm, 0.0, 24.0, -1.65 - proj, -1.644, ramp_y(0.0) + dy_band, ramp_y(24.0) + dy_band, bh, bmat)

    # Battered sandstone buttress pilasters & recessed drainage weep holes (泄水孔) along S7-A south retaining wall
    for gx_but in (1.5, 5.5, 9.5, 13.5, 17.5, 21.5):
        by_top = ramp_y(gx_but) - 0.50
        # 2-tier battered buttress (wider at bottom)
        add_box_g(bm, (gx_but, by_top - 0.65, 2.70), (0.54, 1.30, 0.22), m["granite_warm"])
        add_box_g(bm, (gx_but, by_top - 1.82, 2.76), (0.64, 1.12, 0.34), m["granite_warm"])
        add_box_g(bm, (gx_but, by_top - 0.04, 2.71), (0.60, 0.12, 0.26), m["granite_kerb"])
    for gx_weep in (3.5, 7.5, 11.5, 15.5, 19.5):
        wy = ramp_y(gx_weep) - 1.56
        add_box_g(bm, (gx_weep, wy, 2.62), (0.18, 0.22, 0.08), m["drain_void"])
        add_box_g(bm, (gx_weep, wy + 0.13, 2.66), (0.28, 0.06, 0.12), m["granite_kerb"])
        add_box_g(bm, (gx_weep, wy - 0.12, 2.69), (0.26, 0.05, 0.18), m["granite_warm"])

    gx_corb = 1.4
    while gx_corb <= 23.8:
        cy = ramp_y(gx_corb) - 0.48
        add_box_g(bm, (gx_corb, cy - 0.16, -2.10), (0.38, 0.32, 0.98), m["granite_warm"])
        add_box_g(bm, (gx_corb, cy - 0.46, -1.96), (0.36, 0.30, 0.70), m["granite_main"])
        add_box_g(bm, (gx_corb, cy - 0.78, -1.82), (0.34, 0.34, 0.42), m["stone_dark"])
        gx_corb += 2.8

    # 6. Wrought-iron 3-rail guardrail with stout sandstone & timber anchor piers along north cliff drop
    rail_segments = [
        ((0.15, ramp_y(0.15) + 0.11, -2.42), (24.00, ramp_y(24.00) + 0.11, -2.42), 12),
        ((24.12, ramp_y(24.00) + 0.11, -2.42), (24.12, PLAZA_Y + 0.08, -4.84), 2),
        ((24.12, PLAZA_Y + 0.08, -4.84), (35.84, PLAZA_Y + 0.08, -4.84), 6),
        ((35.84, PLAZA_Y + 0.08, -4.84), (35.84, PLAZA_Y + 0.08, 4.84), 5),
        ((35.84, PLAZA_Y + 0.08, 4.84), (32.00, PLAZA_Y + 0.08, 4.84), 2),
    ]
    for seg_i, (p0, p1, n_spans) in enumerate(rail_segments):
        for h_rail, rad in ((0.32, 0.020), (0.68, 0.020), (1.05, 0.028)):
            add_pipe_between_g(
                bm,
                (p0[0], p0[1] + h_rail, p0[2]),
                (p1[0], p1[1] + h_rail, p1[2]),
                radius=rad,
                segments=6,
                mat_idx=m["wrought_iron"],
            )
        for k in range(n_spans + 1):
            t = k / n_spans
            px = p0[0] + (p1[0] - p0[0]) * t
            py = p0[1] + (p1[1] - p0[1]) * t
            pz = p0[2] + (p1[2] - p0[2]) * t
            is_anchor = (k == 0 or k == n_spans or (seg_i == 0 and k % 3 == 0) or (seg_i in (2, 3) and k % 2 == 0))
            if is_anchor:
                # Stout dressed-sandstone & dark-timber anchor pier
                add_box_g(bm, (px, py + 0.138, pz), (0.24, 0.284, 0.24), m["granite_warm"])
                add_box_g(bm, (px, py + 0.66, pz), (0.16, 0.78, 0.16), m["timber_dark"])
                add_box_g(bm, (px, py + 1.09, pz), (0.22, 0.09, 0.22), m["granite_kerb"])
            else:
                add_box_g(bm, (px, py + 0.013, pz), (0.12, 0.034, 0.12), m["cast_iron"])
                add_cylinder_g(bm, (px, py + 0.53, pz), 0.024, 0.024, 1.06, 6, m["wrought_iron"])
                add_cylinder_g(bm, (px, py + 1.08, pz), 0.032, 0.020, 0.045, 6, m["wrought_iron"])


# ---------------------------------------------------------------------------
# Section 2: S7-B 1900s Corner Tea Plaza (12m x 10m around gx=28, gy=0.60, gz=0)
# ---------------------------------------------------------------------------

def build_s7b_plaza_base(bm: bmesh.types.BMesh, m: dict[str, int]) -> None:
    # 1. Sub-slab recessed 12mm below finished plaza paving (zero z-fighting)
    add_sloped_slab_x(bm, 28.0, PLAZA_X1, PLAZA_Z0, PLAZA_Z1, PLAZA_Y - 0.012, PLAZA_Y - 0.012, 0.51, m["stone_dark"])

    # 2. Seamless transition wings at gx = 24.0..28.0 connecting ramp edges (gz=±2.25) to plaza edges (gz=±5.0)
    y24 = ramp_y(24.0)
    top_s = [(24.0, y24, 2.25), (28.0, PLAZA_Y, 2.25), (28.0, PLAZA_Y, 5.00), (24.0, PLAZA_Y, 5.00)]
    add_hex_prism_g(bm, top_s, [(x, y - 0.52, z) for (x, y, z) in top_s], m["granite_main"])

    top_n = [(24.0, PLAZA_Y, -5.00), (28.0, PLAZA_Y, -5.00), (28.0, PLAZA_Y, -2.25), (24.0, y24, -2.25)]
    add_hex_prism_g(bm, top_n, [(x, y - 0.52, z) for (x, y, z) in top_n], m["granite_main"])

    # Finished ashlar flagstone grid across flat plaza (top at EXACT PLAZA_Y = 0.600m)
    for ix in range(4):
        for iz in range(5):
            fx0 = 28.02 + ix * 1.98
            fx1 = fx0 + 1.94
            fz0 = -4.96 + iz * 1.98
            fz1 = fz0 + 1.94
            is_warm = ((ix + iz) % 2 == 0)
            mat_p = m["granite_warm"] if is_warm else m["granite_cool"]
            dy_p = 0.0005 if is_warm else -0.0015
            add_box_g(bm, ((fx0 + fx1) * 0.5, PLAZA_Y - 0.007 + dy_p, (fz0 + fz1) * 0.5),
                      (fx1 - fx0, 0.014, fz1 - fz0), mat_p)

    # Perimeter granite coping stones along north & east cliff edges (+0.08m proud)
    add_box_g(bm, (30.0, PLAZA_Y + 0.04, -4.84), (12.0, 0.08, 0.32), m["granite_kerb"])
    add_box_g(bm, (35.84, PLAZA_Y + 0.04, 0.0), (0.32, 0.08, 10.0), m["granite_kerb"])
    add_box_g(bm, (33.92, PLAZA_Y + 0.04, 4.84), (4.16, 0.08, 0.32), m["granite_kerb"])
    add_box_g(bm, (24.16, PLAZA_Y + 0.04, -3.70), (0.32, 0.08, 2.60), m["granite_kerb"])

    # Solid cliff retaining masonry substructure underneath S7-B down to gy = -2.8m
    add_box_g(bm, (29.8, -1.36, 0.2), (10.4, 2.88, 8.8), m["stone_dark"])
    # R16a: Battered sandstone buttress pilasters & recessed weep holes on S7-B valley skirt
    for gx_sb in (26.2, 29.8, 33.4):
        add_box_g(bm, (gx_sb, -0.78, -4.26), (0.58, 1.32, 0.26), m["granite_warm"])
        add_box_g(bm, (gx_sb, -2.06, -4.32), (0.70, 1.30, 0.36), m["granite_warm"])
        add_box_g(bm, (gx_sb, -0.06, -4.28), (0.66, 0.12, 0.30), m["granite_kerb"])
    for gx_sw in (28.0, 31.6):
        add_box_g(bm, (gx_sw, -1.42, -4.22), (0.18, 0.20, 0.08), m["drain_void"])
        add_box_g(bm, (gx_sw, -1.29, -4.26), (0.28, 0.06, 0.12), m["granite_kerb"])
        add_box_g(bm, (gx_sw, -1.55, -4.28), (0.24, 0.05, 0.16), m["granite_warm"])

    # Cantilevered stone corbels along S7-B north & east cliff edges
    for gx_c in (25.6, 28.4, 31.2, 34.0):
        cy = PLAZA_Y - 0.52
        add_box_g(bm, (gx_c, cy - 0.16, -4.52), (0.40, 0.32, 0.92), m["granite_warm"])
        add_box_g(bm, (gx_c, cy - 0.46, -4.36), (0.38, 0.30, 0.60), m["granite_main"])
    for gz_c in (-3.2, -0.4, 2.4):
        cy = PLAZA_Y - 0.52
        add_box_g(bm, (35.50, cy - 0.16, gz_c), (0.92, 0.32, 0.40), m["granite_warm"])
        add_box_g(bm, (35.34, cy - 0.46, gz_c), (0.60, 0.30, 0.38), m["granite_main"])


def build_tiger_stove(bm: bmesh.types.BMesh, m: dict[str, int]) -> None:
    """
    1900s Tiger Stove (老虎灶):
      - 1850 x 1100 x 820mm brick & riveted galvanized tin stove
      - Arched firebox door with glowing ember core
      - 2 x Ø480mm copper hot-water boilers with brass spigots
      - 4.1m stovepipe chimney with rain cap
      - Slatted wooden coal box filled with coal lumps + shovel
    """
    sx, sy, sz = 34.25, PLAZA_Y, -3.75
    sw, sd, sh = 1.850, 1.100, 0.820

    # 1. Brick plinth & lower masonry base
    add_box_g(bm, (sx, sy + 0.04, sz), (sw + 0.06, 0.08, sd + 0.06), m["granite_cool"])
    add_box_g(bm, (sx, sy + 0.27, sz), (sw, 0.38, sd), m["granite_cool"])

    # 2. Upper riveted galvanized tin jacket
    add_box_g(bm, (sx, sy + 0.64, sz), (sw + 0.016, 0.36, sd + 0.016), m["galv_tin"])
    add_box_g(bm, (sx, sy + 0.825, sz), (sw + 0.04, 0.025, sd + 0.04), m["wrought_iron"])
    add_box_g(bm, (sx, sy + 0.465, sz), (sw + 0.032, 0.022, sd + 0.032), m["wrought_iron"])
    for dx_r in (-sw * 0.5, 0.0, sw * 0.5):
        for dz_r in (-sd * 0.5, sd * 0.5):
            add_box_g(bm, (sx + dx_r, sy + 0.64, sz + dz_r), (0.03, 0.36, 0.03), m["cast_iron"])
    for i_riv in range(7):
        rx = sx - 0.75 + i_riv * 0.25
        add_box_g(bm, (rx, sy + 0.78, sz + sd * 0.5 + 0.014), (0.018, 0.018, 0.012), m["cast_iron"])
        add_box_g(bm, (rx, sy + 0.50, sz + sd * 0.5 + 0.014), (0.018, 0.018, 0.012), m["cast_iron"])

    # 3. Arched firebox door on front (+Z) face
    fz = sz + sd * 0.5
    add_box_g(bm, (sx, sy + 0.27, fz - 0.01), (0.34, 0.28, 0.06), m["copper"])
    add_box_g(bm, (sx - 0.21, sy + 0.23, fz + 0.02), (0.06, 0.26, 0.05), m["cast_iron"])
    add_box_g(bm, (sx + 0.21, sy + 0.23, fz + 0.02), (0.06, 0.26, 0.05), m["cast_iron"])
    add_box_g(bm, (sx, sy + 0.11, fz + 0.03), (0.48, 0.04, 0.08), m["cast_iron"])
    for k in range(5):
        ang = math.pi * (0.12 + 0.76 * (k / 4.0))
        ax = sx + math.cos(ang) * 0.20
        ay = sy + 0.35 + math.sin(ang) * 0.15
        add_box_g(
            bm, (ax, ay, fz + 0.022), (0.11, 0.055, 0.055), m["cast_iron"],
            rot_blender_euler=(0.0, -(ang - math.pi * 0.5), 0.0),
        )
    add_box_g(
        bm, (sx - 0.06, sy + 0.27, fz + 0.09), (0.32, 0.28, 0.025), m["wrought_iron"],
        rot_blender_euler=(0.0, 0.0, -0.52),
    )
    add_box_g(bm, (sx, sy + 0.05, fz + 0.018), (0.28, 0.06, 0.03), m["drain_void"])

    # 4. Two Ø480mm Copper Hot-Water Boilers with Brass Spigots
    for bx_off in (-0.46, 0.42):
        bx = sx + bx_off
        bz = sz + 0.04
        add_cylinder_g(bm, (bx, sy + sh + 0.20, bz), 0.240, 0.240, 0.40, 14, m["copper"])
        add_cylinder_g(bm, (bx, sy + sh + 0.22, bz), 0.246, 0.246, 0.032, 14, m["brass"])
        add_cylinder_g(bm, (bx, sy + sh + 0.43, bz), 0.248, 0.140, 0.065, 14, m["copper"])
        add_cylinder_g(bm, (bx, sy + sh + 0.485, bz), 0.026, 0.032, 0.055, 8, m["brass"])

        sp_y = sy + sh + 0.12
        add_pipe_between_g(bm, (bx, sp_y, bz + 0.22), (bx, sp_y, bz + 0.40), 0.020, 6, m["brass"])
        add_pipe_between_g(bm, (bx, sp_y, bz + 0.39), (bx, sp_y - 0.065, bz + 0.41), 0.015, 6, m["brass"])
        add_cylinder_g(bm, (bx, sp_y + 0.038, bz + 0.34), 0.010, 0.010, 0.055, 6, m["brass"])
        add_box_g(bm, (bx, sp_y + 0.065, bz + 0.34), (0.085, 0.014, 0.016), m["brass"])

    add_box_g(bm, (sx - 0.02, sy + 0.72, fz + 0.10), (1.32, 0.04, 0.18), m["galv_tin"])

    # 5. 4.1m Stovepipe Chimney with Tapered Masonry Flue Base & Flanking 披水檐 Rain Eave
    ch_x, ch_z = sx + 0.74, sz - 0.36
    ch_base_y = sy + sh
    ch_h = 4.10
    # Tapered 1900s sandstone-and-iron masonry flue plinth around chimney base
    add_box_g(bm, (ch_x, ch_base_y + 0.26, ch_z), (0.44, 0.52, 0.44), m["granite_warm"])
    add_box_g(bm, (ch_x, ch_base_y + 0.55, ch_z), (0.48, 0.07, 0.48), m["granite_kerb"])
    # Compact timber-and-tin 披水檐 rain-eave shelter cantilevered over the tiger stove boilers
    eave_y = sy + 2.38
    for ex_post in (sx - 0.88, sx + 0.88):
        add_box_g(bm, (ex_post, sy + 1.18, sz - 0.50), (0.09, 2.36, 0.09), m["timber_dark"])
        add_pipe_between_g(bm, (ex_post, eave_y - 0.34, sz - 0.46), (ex_post, eave_y - 0.04, sz + 0.18), 0.028, 6, m["timber_dark"])
    add_box_g(bm, (sx, eave_y, sz - 0.10), (2.10, 0.07, 1.18), m["timber_dark"])
    add_box_g(bm, (sx, eave_y + 0.055, sz - 0.10), (2.18, 0.04, 1.24), m["granite_cool"])
    for k_rib in range(-4, 5):
        add_box_g(bm, (sx + k_rib * 0.24, eave_y + 0.09, sz - 0.10), (0.045, 0.04, 1.24), m["wrought_iron"])
    add_cylinder_g(bm, (ch_x, ch_base_y + 0.70, ch_z), 0.125, 0.095, 0.28, 10, m["galv_soot"])
    add_cylinder_g(bm, (ch_x, ch_base_y + ch_h * 0.5, ch_z), 0.090, 0.090, ch_h, 10, m["galv_soot"])
    for h_col in (1.15, 2.30, 3.45):
        add_cylinder_g(bm, (ch_x, ch_base_y + h_col, ch_z), 0.102, 0.102, 0.045, 10, m["wrought_iron"])
    cap_y = ch_base_y + ch_h + 0.11
    add_cylinder_g(bm, (ch_x, cap_y + 0.045, ch_z), 0.21, 0.015, 0.09, 10, m["galv_tin"])
    for k in range(3):
        ang = k * (2.0 * math.pi / 3.0)
        rx = ch_x + math.cos(ang) * 0.085
        rz = ch_z + math.sin(ang) * 0.085
        add_pipe_between_g(bm, (rx, ch_base_y + ch_h - 0.02, rz), (rx, cap_y + 0.02, rz), 0.009, 5, m["wrought_iron"])

    # 6. Coal Box (煤箱) + coal lumps + iron shovel
    cx, cz = 32.65, -3.80
    cw, cd, ch_b = 0.78, 0.56, 0.50
    for dx_c in (-cw * 0.46, cw * 0.46):
        for dz_c in (-cd * 0.46, cd * 0.46):
            add_box_g(bm, (cx + dx_c, sy + ch_b * 0.5, cz + dz_c), (0.055, ch_b, 0.055), m["timber_dark"])
    add_box_g(bm, (cx, sy + ch_b * 0.48, cz - cd * 0.46), (cw, ch_b * 0.92, 0.032), m["timber_mid"])
    add_box_g(bm, (cx, sy + ch_b * 0.48, cz + cd * 0.46), (cw, ch_b * 0.92, 0.032), m["timber_mid"])
    add_box_g(bm, (cx - cw * 0.46, sy + ch_b * 0.48, cz), (0.032, ch_b * 0.92, cd), m["timber_mid"])
    add_box_g(bm, (cx + cw * 0.46, sy + ch_b * 0.48, cz), (0.032, ch_b * 0.92, cd), m["timber_mid"])
    add_box_g(bm, (cx, sy + 0.24, cz), (cw - 0.08, 0.42, cd - 0.08), m["coal_black"])
    for lx, ly, lz, ls in (
        (-0.18, 0.47, -0.08, 0.16), (0.02, 0.50, 0.04, 0.19), (0.20, 0.46, -0.05, 0.15),
        (-0.08, 0.48, 0.12, 0.14), (0.14, 0.49, 0.10, 0.13),
    ):
        add_box_g(
            bm, (cx + lx, sy + ly, cz + lz), (ls, ls * 0.72, ls * 0.85), m["coal_black"],
            rot_blender_euler=(lx * 2.0, lz * 2.5, lx * 3.1),
        )
    add_pipe_between_g(bm, (cx - 0.28, sy + 0.12, cz + 0.40), (cx - 0.18, sy + 0.88, cz + 0.26), 0.015, 5, m["timber_dark"])
    add_box_g(bm, (cx - 0.29, sy + 0.08, cz + 0.42), (0.16, 0.15, 0.025), m["wrought_iron"], rot_blender_euler=(0.3, 0.0, 0.15))


def build_bamboo_sunshade(bm: bmesh.types.BMesh, m: dict[str, int]) -> None:
    """
    Bamboo & Oilcloth Sunshade (竹木油布凉棚):
      - 8.4m x 6.4m bamboo pole frame on stone plinths, rope lashings
      - Sagging oilcloth/canvas roof panels (H = 2.65–3.25m)
    """
    x_w, x_e = 29.85, 35.65
    z_posts = (-4.15, -0.15, 3.85)
    h_w = 2.55
    h_e = 3.38

    def roof_y(gx: float) -> float:
        t = (gx - x_w) / (x_e - x_w)
        return PLAZA_Y + h_w + t * (h_e - h_w)

    # 1. Stone plinths + vertical bamboo posts with node rings
    for px, h_post in ((x_w, h_w), (x_e, h_e)):
        for pz in z_posts:
            add_box_g(bm, (px, PLAZA_Y + 0.11, pz), (0.30, 0.22, 0.30), m["granite_kerb"])
            add_box_g(bm, (px, PLAZA_Y + 0.23, pz), (0.24, 0.04, 0.24), m["granite_warm"])
            add_cylinder_g(bm, (px, PLAZA_Y + 0.22 + (h_post - 0.22) * 0.5, pz),
                           0.052, 0.044, h_post - 0.12, 8, m["bamboo_pole"])
            nh = 0.65
            while nh < h_post - 0.15:
                add_cylinder_g(bm, (px, PLAZA_Y + nh, pz), 0.060, 0.060, 0.018, 8, m["bamboo_node"])
                nh += 0.65
            add_cylinder_g(bm, (px, PLAZA_Y + h_post - 0.03, pz), 0.068, 0.068, 0.11, 8, m["rope_hemp"])

    # 2. Longitudinal bamboo purlins & transverse rafters + rope lashings
    purlin_xs = [29.65, 31.65, 33.65, 35.85]
    for px in purlin_xs:
        py = roof_y(px)
        add_pipe_between_g(bm, (px, py, -4.40), (px, py, 4.00), 0.040, 6, m["bamboo_pole"])

    rafter_zs = [-4.15, -2.15, -0.15, 1.85, 3.85]
    for rz in rafter_zs:
        add_pipe_between_g(
            bm,
            (29.55, roof_y(29.55) + 0.04, rz),
            (35.95, roof_y(35.95) + 0.04, rz),
            0.036, 6, m["bamboo_pole"],
        )
        for px in purlin_xs:
            add_cylinder_g(bm, (px, roof_y(px) + 0.02, rz), 0.052, 0.052, 0.075, 6, m["rope_hemp"])

    # 3. Diagonal bamboo knee braces
    for px, h_post in ((x_w, h_w), (x_e, h_e)):
        for pz in z_posts:
            if pz < 3.0:
                add_pipe_between_g(bm, (px, PLAZA_Y + h_post - 0.65, pz),
                                   (px, PLAZA_Y + h_post - 0.04, pz + 0.62), 0.026, 5, m["bamboo_pole"])
            if pz > -3.0:
                add_pipe_between_g(bm, (px, PLAZA_Y + h_post - 0.65, pz),
                                   (px, PLAZA_Y + h_post - 0.04, pz - 0.62), 0.026, 5, m["bamboo_pole"])
            dx_in = 0.58 if px == x_w else -0.58
            add_pipe_between_g(bm, (px, PLAZA_Y + h_post - 0.60, pz),
                               (px + dx_in, roof_y(px + dx_in) - 0.02, pz), 0.026, 5, m["bamboo_pole"])

    # 4. Sagging Oilcloth / Canvas Roof Panels (3x3 subdivided catenary droop per bay)
    n_sub_x = 3
    n_sub_z = 3
    panel_thick = 0.016
    for iz in range(len(rafter_zs) - 1):
        za, zb = rafter_zs[iz], rafter_zs[iz + 1]
        for ix in range(len(purlin_xs) - 1):
            xa, xb = purlin_xs[ix], purlin_xs[ix + 1]
            za_eff = za + 0.62 if (iz == 0 and ix == 2) else za
            mat_cloth = m["oilcloth_a"] if (ix + iz) % 2 == 0 else m["oilcloth_b"]

            grid_top = []
            grid_bot = []
            for j in range(n_sub_z + 1):
                vz = j / n_sub_z
                gz_p = za_eff + (zb - za_eff) * vz
                row_t = []
                row_b = []
                for i in range(n_sub_x + 1):
                    vx = i / n_sub_x
                    gx_p = xa + (xb - xa) * vx
                    sag = 0.11 * math.sin(math.pi * vx) * math.sin(math.pi * vz)
                    gy_p = roof_y(gx_p) + 0.075 - sag
                    row_t.append(bm.verts.new(g2b(gx_p, gy_p, gz_p)))
                    row_b.append(bm.verts.new(g2b(gx_p, gy_p - panel_thick, gz_p)))
                grid_top.append(row_t)
                grid_bot.append(row_b)

            for j in range(n_sub_z):
                for i in range(n_sub_x):
                    ft = bm.faces.new((
                        grid_top[j][i], grid_top[j][i + 1],
                        grid_top[j + 1][i + 1], grid_top[j + 1][i],
                    ))
                    ft.material_index = mat_cloth
                    fb = bm.faces.new((
                        grid_bot[j][i], grid_bot[j + 1][i],
                        grid_bot[j + 1][i + 1], grid_bot[j][i + 1],
                    ))
                    fb.material_index = mat_cloth

    # Exposed underside bamboo eaves rafters & ridge purlin tails extending 0.35m beyond frame
    for r_i, rz_tail in enumerate((-4.15, -3.15, -2.15, -1.15, -0.15, 0.85, 1.85, 2.85, 3.85)):
        dy_r = 0.003 * (r_i % 3)
        add_pipe_between_g(
            bm,
            (29.25, roof_y(29.25) + 0.02 + dy_r, rz_tail),
            (36.20, roof_y(36.20) + 0.02 + dy_r, rz_tail),
            0.024 + 0.002 * (r_i % 2), 5, m["timber_dark"],
        )

    # Eave fascia beams & scalloped valance tabs along West, North, and South overhangs
    add_pipe_between_g(bm, (29.32, roof_y(29.32) + 0.05, -4.48), (29.32, roof_y(29.32) + 0.05, 4.18), 0.032, 6, m["timber_dark"])
    add_pipe_between_g(bm, (36.12, roof_y(36.12) + 0.05, -4.48), (36.12, roof_y(36.12) + 0.05, 4.18), 0.032, 6, m["timber_dark"])

    # Scalloped oilcloth valance tabs along West eaves (alternating drop heights for scalloped silhouette)
    for iz in range(14):
        vz0 = -4.35 + iz * 0.60
        vz1 = vz0 + 0.56
        tab_h = 0.28 if (iz % 2 == 0) else 0.18
        mat_v = m["oilcloth_a"] if (iz % 2 == 0) else m["bamboo_pole"]
        dx_v = 0.003 * (iz % 2)
        add_box_g(bm, (29.34 - dx_v, roof_y(29.34) - tab_h * 0.5, (vz0 + vz1) * 0.5), (0.022 + 0.002 * (iz % 2), tab_h, vz1 - vz0), mat_v)

    # Scalloped valance tabs along North (z=-4.42) & South (z=+4.12) gable eaves
    for ix in range(9):
        vx0 = 29.45 + ix * 0.72
        vx1 = vx0 + 0.68
        vcx = 0.5 * (vx0 + vx1)
        tab_h = 0.26 if (ix % 2 == 0) else 0.17
        mat_v = m["oilcloth_a"] if (ix % 2 == 0) else m["bamboo_pole"]
        dz_v = 0.003 * (ix % 2)
        add_box_g(bm, (vcx, roof_y(vcx) - tab_h * 0.5, -4.42 - dz_v), (vx1 - vx0, tab_h, 0.022), mat_v)
        add_box_g(bm, (vcx, roof_y(vcx) - tab_h * 0.5,  4.12 + dz_v), (vx1 - vx0, tab_h, 0.022), mat_v)


def add_baxian_table(
    bm: bmesh.types.BMesh,
    cx: float,
    cz: float,
    m: dict[str, int],
    yaw: float = 0.0,
) -> None:
    """Traditional wooden 八仙桌 (880 x 880 x 780mm)."""
    tw, th = 0.880, 0.780
    by = PLAZA_Y

    def rot_pt(lx: float, lz: float) -> tuple[float, float]:
        c, s = math.cos(yaw), math.sin(yaw)
        return (cx + lx * c - lz * s, cz + lx * s + lz * c)

    add_box_g(bm, (cx, by + th - 0.021, cz), (tw, 0.042, tw), m["timber_dark"], (0.0, 0.0, yaw))
    add_box_g(bm, (cx, by + th - 0.085, cz), (tw - 0.11, 0.095, tw - 0.11), m["timber_mid"], (0.0, 0.0, yaw))
    leg_off = tw * 0.5 - 0.055
    for lx in (-leg_off, leg_off):
        for lz in (-leg_off, leg_off):
            px, pz = rot_pt(lx, lz)
            add_box_g(bm, (px, by + (th - 0.04) * 0.5, pz), (0.054, th - 0.04, 0.054), m["timber_dark"], (0.0, 0.0, yaw))
    for side in (-1.0, 1.0):
        px, pz = rot_pt(0.0, side * leg_off)
        add_box_g(bm, (px, by + 0.22, pz), (tw - 0.12, 0.032, 0.032), m["timber_dark"], (0.0, 0.0, yaw))
        px2, pz2 = rot_pt(side * leg_off, 0.0)
        add_box_g(bm, (px2, by + 0.224, pz2), (0.032, 0.032, tw - 0.12), m["timber_dark"], (0.0, 0.0, yaw))


def add_bamboo_chair(
    bm: bmesh.types.BMesh,
    cx: float,
    cz: float,
    yaw: float,
    m: dict[str, int],
) -> None:
    """Slatted bamboo tea-house chair (竹靠背椅, seat H=0.44m, back H=0.88m)."""
    by = PLAZA_Y
    sw, sh, bh = 0.41, 0.44, 0.88

    def pt(lx: float, ly: float, lz: float) -> tuple[float, float, float]:
        c, s = math.cos(yaw), math.sin(yaw)
        return (cx + lx * c - lz * s, by + ly, cz + lx * s + lz * c)

    # 4 splayed bamboo legs + reclining backrest stiles
    add_pipe_between_g(bm, pt(-0.19, 0.0, 0.18), pt(-0.17, sh, 0.16), 0.015, 5, m["bamboo_pole"])
    add_pipe_between_g(bm, pt(0.19, 0.0, 0.18), pt(0.17, sh, 0.16), 0.015, 5, m["bamboo_pole"])
    add_pipe_between_g(bm, pt(-0.19, 0.0, -0.19), pt(-0.17, sh, -0.17), 0.015, 5, m["bamboo_pole"])
    add_pipe_between_g(bm, pt(0.19, 0.0, -0.19), pt(0.17, sh, -0.17), 0.015, 5, m["bamboo_pole"])
    add_pipe_between_g(bm, pt(-0.17, sh, -0.17), pt(-0.17, bh, -0.24), 0.014, 5, m["bamboo_pole"])
    add_pipe_between_g(bm, pt(0.17, sh, -0.17), pt(0.17, bh, -0.24), 0.014, 5, m["bamboo_pole"])

    # Perimeter lower rungs
    add_pipe_between_g(bm, pt(-0.18, 0.16, 0.17), pt(0.18, 0.16, 0.17), 0.011, 4, m["bamboo_pole"])
    add_pipe_between_g(bm, pt(-0.18, 0.16, -0.18), pt(0.18, 0.16, -0.18), 0.011, 4, m["bamboo_pole"])
    add_pipe_between_g(bm, pt(-0.18, 0.19, 0.17), pt(-0.18, 0.19, -0.18), 0.011, 4, m["bamboo_pole"])
    add_pipe_between_g(bm, pt(0.18, 0.19, 0.17), pt(0.18, 0.19, -0.18), 0.011, 4, m["bamboo_pole"])

    # 5-slat bamboo seat
    for i_s in range(5):
        sz_l = -0.14 + i_s * 0.07
        dy_s = ((i_s % 2) - 0.5) * 0.003
        add_box_g(bm, pt(0.0, sh + 0.012 + dy_s, sz_l), (sw - 0.04, 0.018, 0.052), m["bamboo_slat"], (0.0, 0.0, -yaw))

    # Backrest rails & 3 vertical bamboo slats
    add_pipe_between_g(bm, pt(-0.18, bh - 0.02, -0.24), pt(0.18, bh - 0.02, -0.24), 0.016, 5, m["bamboo_pole"])
    add_pipe_between_g(bm, pt(-0.17, sh + 0.14, -0.19), pt(0.17, sh + 0.14, -0.19), 0.012, 4, m["bamboo_pole"])
    for lx_b in (-0.09, 0.0, 0.09):
        add_pipe_between_g(bm, pt(lx_b, sh + 0.14, -0.19), pt(lx_b, bh - 0.02, -0.24), 0.010, 4, m["bamboo_slat"])


def add_gaiwan_teacup(bm: bmesh.types.BMesh, gx: float, gy: float, gz: float, m: dict[str, int]) -> None:
    """Porcelain lidded 盖碗 teacup (saucer + flared bowl + cobalt band + lid with knob)."""
    add_cylinder_g(bm, (gx, gy + 0.006, gz), 0.036, 0.052, 0.012, 8, m["porcelain_wht"])
    add_cylinder_g(bm, (gx, gy + 0.036, gz), 0.026, 0.046, 0.052, 8, m["porcelain_wht"])
    add_cylinder_g(bm, (gx, gy + 0.054, gz), 0.045, 0.047, 0.009, 8, m["porcelain_blu"])
    add_cylinder_g(bm, (gx, gy + 0.066, gz), 0.043, 0.018, 0.014, 8, m["porcelain_wht"])
    add_cylinder_g(bm, (gx, gy + 0.077, gz), 0.012, 0.014, 0.010, 6, m["porcelain_wht"])


def add_long_spout_copper_kettle(bm: bmesh.types.BMesh, gx: float, gy: float, gz: float, yaw: float, m: dict[str, int]) -> None:
    """Hero Sichuan/Chongqing long-spout copper kettle (长嘴铜壶)."""
    def pt(lx: float, ly: float, lz: float) -> tuple[float, float, float]:
        c, s = math.cos(yaw), math.sin(yaw)
        return (gx + lx * c - lz * s, gy + ly, gz + lx * s + lz * c)

    add_cylinder_g(bm, (gx, gy + 0.075, gz), 0.088, 0.095, 0.15, 12, m["copper"])
    add_cylinder_g(bm, (gx, gy + 0.168, gz), 0.094, 0.055, 0.040, 12, m["copper"])
    add_cylinder_g(bm, (gx, gy + 0.195, gz), 0.054, 0.054, 0.018, 10, m["brass"])
    add_cylinder_g(bm, (gx, gy + 0.212, gz), 0.050, 0.020, 0.020, 10, m["copper"])
    add_cylinder_g(bm, (gx, gy + 0.228, gz), 0.012, 0.015, 0.016, 6, m["brass"])
    add_pipe_between_g(bm, pt(0.0, 0.18, -0.06), pt(0.0, 0.27, -0.10), 0.009, 5, m["brass"])
    add_pipe_between_g(bm, pt(0.0, 0.27, -0.10), pt(0.0, 0.28, 0.02), 0.010, 5, m["brass"])
    add_pipe_between_g(bm, pt(0.0, 0.28, 0.02), pt(0.0, 0.19, 0.05), 0.009, 5, m["brass"])
    add_pipe_between_g(bm, pt(0.0, 0.08, 0.08), pt(0.0, 0.22, 0.42), 0.022, 6, m["copper"], radius2=0.012)
    add_pipe_between_g(bm, pt(0.0, 0.22, 0.42), pt(0.0, 0.30, 0.68), 0.012, 6, m["copper"], radius2=0.007)
    add_pipe_between_g(bm, pt(0.0, 0.18, 0.06), pt(0.0, 0.21, 0.34), 0.006, 5, m["brass"])


def build_tea_furniture(bm: bmesh.types.BMesh, m: dict[str, int]) -> None:
    """4 wooden 八仙桌, 14 slatted bamboo chairs, porcelain 盖碗 teacups & 1 long-spout copper kettle."""
    tables = [
        (31.35, -1.95,  0.03),
        (34.05, -1.35, -0.02),
        (31.35,  0.85, -0.03),
        (34.05,  1.55,  0.04),
    ]
    for tx, tz, tyaw in tables:
        add_baxian_table(bm, tx, tz, m, yaw=tyaw)

    chairs = [
        # Table 1 (3 chairs)
        (31.35, -2.62,  0.08),
        (31.32, -1.27,  math.pi - 0.10),
        (32.04, -1.92, -math.pi * 0.5 + 0.12),
        # Table 2 (4 chairs)
        (34.02, -2.02, -0.06),
        (34.08, -0.66,  math.pi + 0.09),
        (33.36, -1.38,  math.pi * 0.5 - 0.08),
        (34.74, -1.32, -math.pi * 0.5 + 0.14),
        # Table 3 (4 chairs)
        (31.38,  0.18,  0.11),
        (31.30,  1.53,  math.pi - 0.07),
        (30.66,  0.88,  math.pi * 0.5 + 0.10),
        (32.03,  0.82, -math.pi * 0.5 - 0.09),
        # Table 4 (3 chairs)
        (34.05,  0.88, -0.12),
        (34.02,  2.23,  math.pi + 0.05),
        (34.74,  1.56, -math.pi * 0.5 - 0.08),
    ]
    assert len(chairs) == 14
    for chx, chz, chyaw in chairs:
        add_bamboo_chair(bm, chx, chz, chyaw, m)

    top_y = PLAZA_Y + 0.780
    gaiwans = [
        (31.22, -2.18), (31.50, -1.78), (31.18, -1.75),
        (33.86, -1.55), (34.25, -1.48), (34.12, -1.12),
        (31.15,  0.65), (31.56,  0.72), (31.42,  1.08),
        (33.88,  1.38), (34.24,  1.72),
    ]
    for gx_c, gz_c in gaiwans:
        add_gaiwan_teacup(bm, gx_c, top_y, gz_c, m)

    add_long_spout_copper_kettle(bm, 31.52, top_y, -2.06, yaw=-math.pi * 0.65, m=m)


# ---------------------------------------------------------------------------
# Section 3: S7-C Ceremonial Granite Steps, Rickshaw Ramps & Level Apron
# ---------------------------------------------------------------------------

def build_s7c_steps_and_apron(bm: bmesh.types.BMesh, m: dict[str, int]) -> None:
    """
    Between gz = +5.0 .. +7.0 (World Z = -51.0 .. -49.0):
      - 4 wide ceremonial granite steps (4 x 150mm rise x 500mm run), width 5.4m
      - Flanking 900mm rickshaw wheel ramps on west & east
      - Outer granite cheek curbs
    Between gz = +7.0 .. +20.0 (World Z = -49.0 .. -36.0):
      - 100% flat granite level apron at gy = +1.200m (World Y = 18.000m)
      - Zero float under ArchwayGate at (+28.0, +1.200, +12.0) [World (+82, 18.0, -44)]
    """
    step_x0, step_x1 = 25.30, 30.70  # 5.40m wide
    for i in range(4):
        z0 = STEP_Z0 + i * 0.500
        z1 = z0 + 0.500
        y_top = PLAZA_Y + (i + 1) * 0.150  # 0.75, 0.90, 1.05, 1.20m
        add_box_g(
            bm,
            ((step_x0 + step_x1) * 0.5, (y_top + 0.10) * 0.5, (z0 + z1) * 0.5),
            (step_x1 - step_x0, y_top - 0.10, z1 - z0),
            m["granite_warm"] if i % 2 == 0 else m["granite_main"],
        )
        add_box_g(
            bm,
            ((step_x0 + step_x1) * 0.5, y_top - 0.022, z0 - 0.011),
            (step_x1 - step_x0, 0.044, 0.022),
            m["granite_kerb"],
        )

    # Flanking 900mm Rickshaw Wheel Ramps (16.7 deg smooth incline)
    for rx0, rx1 in ((24.40, 25.30), (30.70, 31.60)):
        add_sloped_slab_z(bm, rx0, rx1, STEP_Z0, STEP_Z1, PLAZA_Y, APRON_Y, 0.60, m["granite_cool"])
        for k in range(5):
            t = (k + 0.5) / 5.0
            gz_g = STEP_Z0 + t * (STEP_Z1 - STEP_Z0)
            gy_g = PLAZA_Y + t * (APRON_Y - PLAZA_Y)
            add_sloped_slab_z(
                bm, rx0 + 0.06, rx1 - 0.06, gz_g - 0.025, gz_g + 0.025,
                gy_g + 0.005, gy_g + 0.011, 0.015, m["granite_rib"],
            )

    # Outer granite cheek curbs flanking the wheel ramps
    for cx0, cx1 in ((24.00, 24.40), (31.60, 32.00)):
        add_sloped_slab_z(bm, cx0, cx1, STEP_Z0, STEP_Z1, PLAZA_Y + 0.14, APRON_Y + 0.14, 0.74, m["granite_kerb"])

    # 100% Flat Level Apron (gz = +7.000 .. +20.000, gx = 23.60 .. 32.40, top EXACTLY gy = 1.200m)
    # Recessed sub-slab top at APRON_Y - 0.012m (zero z-fighting with finished paving bands!)
    apron_x0, apron_x1 = 23.60, 32.40  # 8.80m wide
    add_box_g(
        bm,
        ((apron_x0 + apron_x1) * 0.5, APRON_Y - 0.012 - 0.274, (STEP_Z1 + APRON_Z1) * 0.5),
        (apron_x1 - apron_x0, 0.548, APRON_Z1 - STEP_Z1),
        m["stone_dark"],
    )
    # Longitudinal dressed-granite border runners + staggered running-bond ashlar flagstones (top DEAD-FLAT gy = 1.2000m)
    add_box_g(bm, (24.08, APRON_Y - 0.007, (STEP_Z1 + APRON_Z1) * 0.5), (0.96, 0.014, APRON_Z1 - STEP_Z1), m["granite_kerb"])
    add_box_g(bm, (31.92, APRON_Y - 0.007, (STEP_Z1 + APRON_Z1) * 0.5), (0.96, 0.014, APRON_Z1 - STEP_Z1), m["granite_kerb"])
    col_xs = [(24.58, 26.28), (26.30, 27.99), (28.01, 29.70), (29.72, 31.42)]
    row_len = 1.625  # 8 rows across 13.0m
    for col_i, (xa, xb) in enumerate(col_xs):
        z_off = 0.8125 if (col_i % 2 == 1) else 0.0
        z_cur = STEP_Z1 - z_off
        r_idx = 0
        while z_cur < APRON_Z1:
            za = max(STEP_Z1, z_cur) + (0.0 if z_cur <= STEP_Z1 else 0.008)
            zb = min(APRON_Z1, z_cur + row_len) - (0.0 if z_cur + row_len >= APRON_Z1 else 0.008)
            if zb - za > 0.10:
                mat_a = m["granite_cool"] if ((r_idx + col_i * 2) % 4 == 0) else m["granite_warm"]
                add_box_g(bm, ((xa + xb) * 0.5, APRON_Y - 0.007, (za + zb) * 0.5), (xb - xa, 0.014, zb - za), mat_a)
            z_cur += row_len
            r_idx += 1

    # Dressed-granite coping curbs & corner bollards before/after ArchwayGate footprint (gz = +9.0..+15.0 strictly clear)
    for za_k, zb_k in ((7.00, 8.95), (15.05, 20.00)):
        add_box_g(bm, (23.82, APRON_Y + 0.08, (za_k + zb_k) * 0.5), (0.44, 0.16, zb_k - za_k), m["granite_warm"])
        add_box_g(bm, (23.82, APRON_Y + 0.18, (za_k + zb_k) * 0.5), (0.50, 0.05, zb_k - za_k), m["granite_kerb"])
        add_box_g(bm, (32.18, APRON_Y + 0.08, (za_k + zb_k) * 0.5), (0.44, 0.16, zb_k - za_k), m["granite_warm"])
        add_box_g(bm, (32.18, APRON_Y + 0.18, (za_k + zb_k) * 0.5), (0.50, 0.05, zb_k - za_k), m["granite_kerb"])
    for bz_bol in (7.22, 8.78, 15.22, 19.78):
        for bx_bol in (23.82, 32.18):
            add_box_g(bm, (bx_bol, APRON_Y + 0.32, bz_bol), (0.28, 0.34, 0.28), m["granite_warm"])
            add_box_g(bm, (bx_bol, APRON_Y + 0.52, bz_bol), (0.34, 0.07, 0.34), m["granite_kerb"])

    # Solid Chongqing Baokan (堡坎) retaining substructure beneath S7-C steps & level apron down to gy = -2.2m
    add_box_g(
        bm,
        (CENTER_X, -0.78, (STEP_Z0 + APRON_Z1) * 0.5),
        (8.40, 2.84, APRON_Z1 - STEP_Z0),
        m["stone_dark"],
    )
    # Horizontal ashlar coursing bands, cornice belt & base plinth on West (x=23.8), East (x=32.2), and South (z=20.0)
    for cy_b, bh, proj, bmat in (
        (0.54, 0.18, 0.10, m["granite_warm"]),   # Under-slab cornice belt course
        (-0.24, 0.14, 0.07, m["granite_warm"]),  # Upper ashlar band
        (-1.08, 0.14, 0.07, m["granite_warm"]),  # Mid ashlar band
        (-1.98, 0.42, 0.16, m["granite_kerb"]),  # Heavy stepped base plinth
    ):
        add_box_g(bm, (23.806 - (proj + 0.006) * 0.5, cy_b, (STEP_Z0 + APRON_Z1) * 0.5), (proj + 0.006, bh, APRON_Z1 - STEP_Z0), bmat)
        add_box_g(bm, (32.194 + (proj + 0.006) * 0.5, cy_b, (STEP_Z0 + APRON_Z1) * 0.5), (proj + 0.006, bh, APRON_Z1 - STEP_Z0), bmat)
        add_box_g(bm, (CENTER_X, cy_b, APRON_Z1 + proj * 0.5), (8.40 + 2.0 * proj, bh, proj), bmat)

    # Battered sandstone buttress pilasters & recessed drainage weep holes along S7-C west & east retaining walls
    for gz_but in (6.5, 10.5, 14.5, 18.5):
        for bx_face, sgn in ((23.80, -1.0), (32.20, 1.0)):
            add_box_g(bm, (bx_face + sgn * 0.11, -0.15, gz_but), (0.22, 1.38, 0.56), m["granite_warm"])
            add_box_g(bm, (bx_face + sgn * 0.17, -1.48, gz_but), (0.34, 1.32, 0.66), m["granite_warm"])
            add_box_g(bm, (bx_face + sgn * 0.13, 0.58, gz_but), (0.26, 0.12, 0.62), m["granite_kerb"])
    for gz_weep in (8.5, 12.5, 16.5):
        for bx_face, sgn in ((23.80, -1.0), (32.20, 1.0)):
            add_box_g(bm, (bx_face + sgn * 0.04, -0.66, gz_weep), (0.08, 0.16, 0.16), m["drain_void"])
            add_box_g(bm, (bx_face + sgn * 0.09, -0.76, gz_weep), (0.16, 0.05, 0.24), m["granite_warm"])


# ---------------------------------------------------------------------------
# Section 4: Smooth Colliders (-colonly)
# ---------------------------------------------------------------------------

def build_colliders(all_mats: list[bpy.types.Material], m: dict[str, int]) -> list[bpy.types.Object]:
    col_objs = []
    cm = m["collider"]

    # 1. Smooth 1.23 deg S7-A ramp collider (NO anti-slip ribs)
    bm = bmesh.new()
    add_sloped_slab_x(bm, 0.0, 28.0, -2.25, 2.25, ramp_y(0.0), ramp_y(28.0), 0.30, cm)
    add_sloped_slab_x(bm, 0.0, 24.0, -2.60, -2.25, ramp_y(0.0) + 0.11, ramp_y(24.0) + 0.11, 0.30, cm)
    add_sloped_slab_x(bm, 0.0, 24.0, 2.25, 2.60, ramp_y(0.0) + 0.11, ramp_y(24.0) + 0.11, 0.30, cm)
    col_objs.append(finalize_mesh_obj("Col_S7A_Ramp-colonly", bm, all_mats))

    # 2. Smooth S7-B tea plaza floor collider (+ seamless transition wings)
    bm = bmesh.new()
    add_sloped_slab_x(bm, 28.0, PLAZA_X1, PLAZA_Z0, PLAZA_Z1, PLAZA_Y, PLAZA_Y, 0.30, cm)
    y24 = ramp_y(24.0)
    top_s = [(24.0, y24, 2.25), (28.0, PLAZA_Y, 2.25), (28.0, PLAZA_Y, 5.00), (24.0, PLAZA_Y, 5.00)]
    add_hex_prism_g(bm, top_s, [(x, y - 0.30, z) for (x, y, z) in top_s], cm)
    top_n = [(24.0, PLAZA_Y, -5.00), (28.0, PLAZA_Y, -5.00), (28.0, PLAZA_Y, -2.25), (24.0, y24, -2.25)]
    add_hex_prism_g(bm, top_n, [(x, y - 0.30, z) for (x, y, z) in top_n], cm)
    col_objs.append(finalize_mesh_obj("Col_S7B_PlazaFloor-colonly", bm, all_mats))

    # 3. Smooth 16.7 deg S7-C step ramp collider
    bm = bmesh.new()
    add_sloped_slab_z(bm, 24.00, 32.00, STEP_Z0, STEP_Z1, PLAZA_Y, APRON_Y, 0.30, cm)
    col_objs.append(finalize_mesh_obj("Col_S7C_StepRamp-colonly", bm, all_mats))

    # 4. Smooth 100% flat S7-C level apron collider (top at EXACT gy = 1.200m)
    bm = bmesh.new()
    add_box_g(bm, (CENTER_X, APRON_Y - 0.15, (STEP_Z1 + APRON_Z1) * 0.5),
              (8.80, 0.30, APRON_Z1 - STEP_Z1), cm)
    col_objs.append(finalize_mesh_obj("Col_S7C_LevelApron-colonly", bm, all_mats))

    # 5. 1.3m tall cliff guardrail collider along north & east cliff drop
    bm = bmesh.new()
    h_guard = 1.30
    add_sloped_slab_x(bm, 0.0, 24.12, -2.52, -2.32,
                      ramp_y(0.0) + 0.11 + h_guard, ramp_y(24.0) + 0.11 + h_guard, h_guard, cm)
    add_box_g(bm, (24.12, PLAZA_Y + 0.08 + h_guard * 0.5, -3.63), (0.20, h_guard, 2.52), cm)
    add_box_g(bm, (29.98, PLAZA_Y + 0.08 + h_guard * 0.5, -4.84), (11.82, h_guard, 0.20), cm)
    add_box_g(bm, (35.84, PLAZA_Y + 0.08 + h_guard * 0.5, 0.0), (0.20, h_guard, 9.78), cm)
    add_box_g(bm, (33.92, PLAZA_Y + 0.08 + h_guard * 0.5, 4.84), (3.94, h_guard, 0.20), cm)
    col_objs.append(finalize_mesh_obj("Col_CliffGuardrail-colonly", bm, all_mats))

    # 6. Simplified Tiger Stove, coal box, 4 tea-table boxes & 6 bamboo post boxes
    bm = bmesh.new()
    add_box_g(bm, (34.25, PLAZA_Y + 0.65, -3.75), (1.92, 1.30, 1.18), cm)
    add_box_g(bm, (32.65, PLAZA_Y + 0.28, -3.80), (0.82, 0.56, 0.62), cm)
    for tx, tz in ((31.35, -1.95), (34.05, -1.35), (31.35, 0.85), (34.05, 1.55)):
        add_box_g(bm, (tx, PLAZA_Y + 0.42, tz), (1.30, 0.84, 1.30), cm)
    for px in (29.85, 35.65):
        for pz in (-4.15, -0.15, 3.85):
            add_box_g(bm, (px, PLAZA_Y + 1.30, pz), (0.30, 2.60, 0.30), cm)
    col_objs.append(finalize_mesh_obj("Col_TeaProps-colonly", bm, all_mats))

    return col_objs


# ---------------------------------------------------------------------------
# Main Build & Export
# ---------------------------------------------------------------------------

def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def build_s7_tea_plaza() -> None:
    clear_scene()
    all_mats, m = create_palette()

    bm_s7a = bmesh.new()
    build_s7a_ramp(bm_s7a, m)
    obj_s7a = finalize_mesh_obj("S7A_SlopedGraniteRamp", bm_s7a, all_mats, uv_scale=0.5)

    bm_s7b_base = bmesh.new()
    build_s7b_plaza_base(bm_s7b_base, m)
    obj_s7b_base = finalize_mesh_obj("S7B_TeaPlazaBase", bm_s7b_base, all_mats, uv_scale=0.5)

    bm_stove = bmesh.new()
    build_tiger_stove(bm_stove, m)
    obj_stove = finalize_mesh_obj("S7B_TigerStove", bm_stove, all_mats, uv_scale=1.2)

    bm_shade = bmesh.new()
    build_bamboo_sunshade(bm_shade, m)
    obj_shade = finalize_mesh_obj("S7B_BambooSunshade", bm_shade, all_mats, uv_scale=0.8)

    bm_furn = bmesh.new()
    build_tea_furniture(bm_furn, m)
    obj_furn = finalize_mesh_obj("S7B_TeaFurniture", bm_furn, all_mats, uv_scale=1.5)

    bm_s7c = bmesh.new()
    build_s7c_steps_and_apron(bm_s7c, m)
    obj_s7c = finalize_mesh_obj("S7C_ArchwayApron", bm_s7c, all_mats, uv_scale=0.5)

    # Batch all 6 visual meshes into a single static visual object (<= 12 draw calls)
    vis_objs = [obj_s7a, obj_s7b_base, obj_stove, obj_shade, obj_furn, obj_s7c]
    bpy.ops.object.select_all(action="DESELECT")
    for vo in vis_objs:
        vo.select_set(True)
    bpy.context.view_layer.objects.active = vis_objs[0]
    bpy.ops.object.join()
    obj_visual = bpy.context.view_layer.objects.active
    obj_visual.name = "S7CornerTeaPlaza_Visual"
    obj_visual.data.name = "S7CornerTeaPlaza_Visual"
    assert len(obj_visual.data.materials) <= 12, (
        f"Visual mesh exceeds 12 materials: {len(obj_visual.data.materials)}"
    )

    col_objs = build_colliders(all_mats, m)
    all_objs = [obj_visual] + col_objs

    os.makedirs(os.path.dirname(OUTPUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    # Verification & Audit
    total_verts = 0
    total_faces = 0
    total_tris = 0
    visual_tris = 0
    col_tris = 0
    min_g = Vector((1e9, 1e9, 1e9))
    max_g = Vector((-1e9, -1e9, -1e9))

    for obj in all_objs:
        me = obj.data
        me.calc_loop_triangles()
        n_tris = len(me.loop_triangles)
        total_verts += len(me.vertices)
        total_faces += len(me.polygons)
        total_tris += n_tris
        if obj.name.endswith("-colonly"):
            col_tris += n_tris
        else:
            visual_tris += n_tris
        for v in me.vertices:
            w = obj.matrix_world @ v.co
            gx, gy, gz = w.x, w.z, -w.y
            min_g.x = min(min_g.x, gx)
            min_g.y = min(min_g.y, gy)
            min_g.z = min(min_g.z, gz)
            max_g.x = max(max_g.x, gx)
            max_g.y = max(max_g.y, gy)
            max_g.z = max(max_g.z, gz)

    # Verify flat ArchwayGate apron top surface at gz in [7.0, 20.0], gx in [24.2, 31.8]
    apron_top_ys = []
    for f in obj_visual.data.polygons:
        c = f.center
        gx, gy, gz = c.x, c.z, -c.y
        # Upward-facing top faces (Blender normal.z > 0.9) on the apron roadway
        if f.normal.z > 0.9 and 7.05 <= gz <= 19.95 and 24.2 <= gx <= 31.8 and gy > 1.19:
            apron_top_ys.append(gy)
    assert apron_top_ys, "No apron top faces found!"
    apron_min_y = min(apron_top_ys)
    apron_max_y = max(apron_top_ys)
    assert abs(apron_min_y - 1.200) < 1e-4 and abs(apron_max_y - 1.200) < 1e-4, (
        f"Apron top Y not 100% flat at 1.200m: [{apron_min_y}, {apron_max_y}]"
    )

    size_bytes = os.path.getsize(OUTPUT_GLB)
    assert size_bytes < MAX_GLB_BYTES, f"GLB exceeds 1.2 MB: {size_bytes} bytes"

    dims_g = max_g - min_g
    print("=== S7_CORNER_TEA_PLAZA_REPORT ===")
    print(f"OUTPUT: {OUTPUT_GLB}")
    print(f"SIZE_BYTES: {size_bytes} ({size_bytes / 1024.0:.2f} KB, {size_bytes / (1024.0 * 1024.0):.4f} MB)")
    print(f"TOTAL_VERTS/FACES/TRIS: {total_verts} / {total_faces} / {total_tris} (visual={visual_tris}, colonly={col_tris})")
    print(f"GODOT_LOCAL_BBOX: min=({min_g.x:.3f},{min_g.y:.3f},{min_g.z:.3f}) max=({max_g.x:.3f},{max_g.y:.3f},{max_g.z:.3f}) dims=({dims_g.x:.3f}x{dims_g.y:.3f}x{dims_g.z:.3f}m)")
    print(f"APRON_FLAT_CHECK (gz=7..20, gx=24.2..31.8): top_y=[{apron_min_y:.4f}, {apron_max_y:.4f}] -> PASS (World Y=18.000m)")
    for obj in all_objs:
        me = obj.data
        print(f"  NODE {obj.name:30s} verts={len(me.vertices):5d} faces={len(me.polygons):5d} tris={len(me.loop_triangles):5d} mats={len(me.materials):2d}")
    print("==================================")


if __name__ == "__main__":
    build_s7_tea_plaza()
