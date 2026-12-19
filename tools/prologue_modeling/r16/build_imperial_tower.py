"""
Build script for ImperialTower.glb (Round 4: Monumental Bronze Doors, Tier Balustrades, Braziers & Apex Weathervane)
Project: East of Babel / 《东方梦华录》
Blender 5.3.0 headless script -> Godot 4.8 GLB

Coordinate Contract (Blender Z-up, before glTF export_yup=True):
- Placed in Godot at world (175.0, 8.0, -44.0):
  - Local X = -48.48m -> World X = +126.52m (seamless overlap with CeremonialBridge east end at +127.0m)
  - Local Z = 0.0m    -> World Y = +8.0m
  - Tower Center: Local X = +16.0m, Y = 0.0m
  - Total Height: Local Z = 0.0m to 100.00m
- Round 4 Upgrades:
  1. Monumental double bronze doors under the -X arched portico with deep-relief geometric coffers &
     giant brass door rings, approached by a broad 5-step white-stone welcoming staircase flanked by
     carved stone ceremonial brazier pillars glowing warm amber (#FFAA38).
  2. Stepped Tier 2 & Tier 3 setback openwork ashlar/oxidized-teal balustrades + corner turret pinnacles
     with gilded finials, elevating the upward architectural cadence.
  3. Refined gilded weathervane (cardinal arms + sweeping arrow-crescent blade) and 5-ring gilded
     lightning rod spire crowning the oxidized teal dome and amber aviation beacon at exact Z = 100.00m.
"""

import math
import os
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
OUTPUT_GLB = os.path.join(REPO_ROOT, "assets", "architecture", "prologue_r16", "ImperialTower.glb")


# ---------------------------------------------------------------------------
# Color & Material Helpers
# ---------------------------------------------------------------------------
def hex_to_linear_rgba(hex_str: str, alpha: float = 1.0):
    hex_str = hex_str.lstrip("#")
    r = int(hex_str[0:2], 16) / 255.0
    g = int(hex_str[2:4], 16) / 255.0
    b = int(hex_str[4:6], 16) / 255.0

    def to_lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (to_lin(r), to_lin(g), to_lin(b), alpha)


def make_pbr_material(
    name: str,
    base_hex: str,
    roughness: float = 0.75,
    metallic: float = 0.0,
    emission_hex: str = None,
    emission_strength: float = 0.0,
):
    mat = bpy.data.materials.new(name=name)
    if hasattr(mat, "use_nodes") and not mat.use_nodes:
        mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_to_linear_rgba(base_hex)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = hex_to_linear_rgba(emission_hex)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def create_palette_materials():
    # Consolidated 16-material PBR palette (eliminates redundant draw calls while preserving full contrast)
    teal = make_pbr_material("Mat_OxidizedTealCopper", "#45736B", roughness=0.38, metallic=0.44)
    dark_brz = make_pbr_material("Mat_DarkBronzeIron", "#362920", roughness=0.30, metallic=0.85)
    amber_fire = make_pbr_material(
        "Mat_AmberBeaconFlame", "#FFA02E", roughness=0.16, metallic=0.0,
        emission_hex="#FFA02E", emission_strength=7.25
    )
    return {
        "ashlar": make_pbr_material("Mat_AshlarStone", "#B8AFA2", roughness=0.84, metallic=0.0),
        "dark_stone": make_pbr_material("Mat_DarkStone", "#7A7268", roughness=0.88, metallic=0.0),
        "white_stone": make_pbr_material("Mat_WhiteStoneBand", "#D8CFC0", roughness=0.78, metallic=0.0),
        "red_brick": make_pbr_material("Mat_TatsunoRedBrick", "#944232", roughness=0.82, metallic=0.0),
        "dark_timber": make_pbr_material("Mat_DarkTimber", "#4A2E1E", roughness=0.78, metallic=0.0),
        "roof_tile": make_pbr_material("Mat_SlateRoofTile", "#33414D", roughness=0.56, metallic=0.06),
        "teal_copper": teal,
        "teal_trim": teal,
        "brass": make_pbr_material("Mat_ImperialBrass", "#D4AE60", roughness=0.20, metallic=0.92),
        "ancient_bronze": make_pbr_material("Mat_AncientBronzeRelief", "#9B743E", roughness=0.30, metallic=0.85),
        "dark_bronze": dark_brz,
        "iron": dark_brz,
        "duralumin": make_pbr_material("Mat_DuraluminMast", "#A6B0B8", roughness=0.30, metallic=0.86),
        "warm_glow": make_pbr_material(
            "Mat_WarmAmberGlass", "#F5CA7A", roughness=0.22, metallic=0.0,
            emission_hex="#F5CA7A", emission_strength=1.8
        ),
        "brazier_glow": amber_fire,
        "clock_glow": make_pbr_material(
            "Mat_ClockFaceIvory", "#F4E8CE", roughness=0.26, metallic=0.0,
            emission_hex="#F4E8CE", emission_strength=1.5
        ),
        "beacon_glow": amber_fire,
        "banner_navy": make_pbr_material("Mat_BannerImperialNavy", "#1E2E42", roughness=0.86, metallic=0.0),
        "banner_vermilion": make_pbr_material("Mat_BannerVermilion", "#A63A2E", roughness=0.86, metallic=0.0),
    }


# ---------------------------------------------------------------------------
# Pure-BMesh Geometry Builder with Automatic Box UV & Outward Normals
# ---------------------------------------------------------------------------
class MeshPartBuilder:
    def __init__(self, name: str, material):
        self.name = name
        self.material = material
        self.bm = bmesh.new()

    def add_box(self, center, size, rot_euler=(0.0, 0.0, 0.0)):
        sx, sy, sz = size
        mat_rot = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        mat_scale = Matrix.Diagonal((sx, sy, sz, 1.0))
        mat_trans = Matrix.Translation(Vector(center))
        bmesh.ops.create_cube(self.bm, size=1.0, matrix=mat_trans @ mat_rot @ mat_scale)

    def add_box_bounds(self, x0, x1, y0, y1, z0, z1):
        self.add_box(
            ((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5),
            (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)),
        )

    def add_prism(self, center_bottom, r_bottom, r_top, height, segments=8, rot_z=0.0):
        cx, cy, z0 = center_bottom
        xform = Matrix.Translation(Vector((cx, cy, z0 + height * 0.5))) @ Matrix.Rotation(rot_z, 4, "Z")
        bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segments,
            radius1=r_bottom,
            radius2=r_top,
            depth=height,
            matrix=xform,
        )

    def add_cylinder_between(self, p0, p1, r0, r1=None, segments=6):
        if r1 is None:
            r1 = r0
        v0 = Vector(p0)
        v1 = Vector(p1)
        diff = v1 - v0
        length = diff.length
        if length < 1e-5:
            return
        mid = (v0 + v1) * 0.5
        quat = Vector((0.0, 0.0, 1.0)).rotation_difference(diff.normalized())
        xform = Matrix.Translation(mid) @ quat.to_matrix().to_4x4()
        bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segments,
            radius1=r0,
            radius2=r1,
            depth=length,
            matrix=xform,
        )

    def add_ring_axis(self, center, r_outer, r_inner, thickness, axis="X", segments=18):
        cx, cy, cz = center
        h = thickness * 0.5
        o0, o1, i0, i1 = [], [], [], []
        for idx in range(segments):
            ang = 2.0 * math.pi * idx / segments
            ca, sa = math.cos(ang), math.sin(ang)
            if axis == "X":
                o0.append(self.bm.verts.new((cx - h, cy + r_outer * ca, cz + r_outer * sa)))
                o1.append(self.bm.verts.new((cx + h, cy + r_outer * ca, cz + r_outer * sa)))
                i0.append(self.bm.verts.new((cx - h, cy + r_inner * ca, cz + r_inner * sa)))
                i1.append(self.bm.verts.new((cx + h, cy + r_inner * ca, cz + r_inner * sa)))
            elif axis == "Y":
                o0.append(self.bm.verts.new((cx + r_outer * ca, cy - h, cz + r_outer * sa)))
                o1.append(self.bm.verts.new((cx + r_outer * ca, cy + h, cz + r_outer * sa)))
                i0.append(self.bm.verts.new((cx + r_inner * ca, cy - h, cz + r_inner * sa)))
                i1.append(self.bm.verts.new((cx + r_inner * ca, cy + h, cz + r_inner * sa)))
            else:
                o0.append(self.bm.verts.new((cx + r_outer * ca, cy + r_outer * sa, cz - h)))
                o1.append(self.bm.verts.new((cx + r_outer * ca, cy + r_outer * sa, cz + h)))
                i0.append(self.bm.verts.new((cx + r_inner * ca, cy + r_inner * sa, cz - h)))
                i1.append(self.bm.verts.new((cx + r_inner * ca, cy + r_inner * sa, cz + h)))
        for idx in range(segments):
            j = (idx + 1) % segments
            self.bm.faces.new((o0[idx], o0[j], i0[j], i0[idx]))
            self.bm.faces.new((i1[idx], i1[j], o1[j], o1[idx]))
            self.bm.faces.new((o0[j], o0[idx], o1[idx], o1[j]))
            self.bm.faces.new((i0[idx], i0[j], i1[j], i1[idx]))

    def add_disc_axis(self, center, radius, thickness, axis="X", segments=18):
        cx, cy, cz = center
        if axis == "X":
            rot = Matrix.Rotation(math.pi * 0.5, 4, "Y")
        elif axis == "Y":
            rot = Matrix.Rotation(math.pi * 0.5, 4, "X")
        else:
            rot = Matrix.Identity(4)
        xform = Matrix.Translation(Vector((cx, cy, cz))) @ rot
        bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segments,
            radius1=radius,
            radius2=radius,
            depth=thickness,
            matrix=xform,
        )

    def add_pagoda_eave(self, cx, cy, z_base, half_inner, half_outer, height, upturn=0.85, thickness=0.38):
        half_mid = half_inner + (half_outer - half_inner) * 0.62
        z_top = z_base + height
        z_mid = z_base + height * 0.28

        def ring_pts(h, z_side, z_cor):
            return [
                (cx - h, cy - h, z_cor),
                (cx,     cy - h, z_side),
                (cx + h, cy - h, z_cor),
                (cx + h, cy,     z_side),
                (cx + h, cy + h, z_cor),
                (cx,     cy + h, z_side),
                (cx - h, cy + h, z_cor),
                (cx - h, cy,     z_side),
            ]

        r_in_t = [self.bm.verts.new(p) for p in ring_pts(half_inner, z_top, z_top)]
        r_md_t = [self.bm.verts.new(p) for p in ring_pts(half_mid, z_mid, z_mid + upturn * 0.28)]
        r_ot_t = [self.bm.verts.new(p) for p in ring_pts(half_outer, z_base, z_base + upturn)]

        r_in_b = [self.bm.verts.new((p[0], p[1], p[2] - thickness)) for p in ring_pts(half_inner, z_top, z_top)]
        r_md_b = [self.bm.verts.new((p[0], p[1], p[2] - thickness)) for p in ring_pts(half_mid, z_mid, z_mid + upturn * 0.28)]
        r_ot_b = [self.bm.verts.new((p[0], p[1], p[2] - thickness)) for p in ring_pts(half_outer, z_base, z_base + upturn)]

        for i in range(8):
            j = (i + 1) % 8
            self.bm.faces.new((r_in_t[i], r_in_t[j], r_md_t[j], r_md_t[i]))
            self.bm.faces.new((r_md_t[i], r_md_t[j], r_ot_t[j], r_ot_t[i]))
            self.bm.faces.new((r_md_b[i], r_md_b[j], r_in_b[j], r_in_b[i]))
            self.bm.faces.new((r_ot_b[i], r_ot_b[j], r_md_b[j], r_md_b[i]))
            self.bm.faces.new((r_ot_t[i], r_ot_t[j], r_ot_b[j], r_ot_b[i]))
            self.bm.faces.new((r_in_b[i], r_in_b[j], r_in_t[j], r_in_t[i]))

    def add_octagonal_eave(self, cx, cy, z_base, r_inner, r_outer, height, upturn=0.65, thickness=0.32):
        r_mid = r_inner + (r_outer - r_inner) * 0.62
        z_top = z_base + height
        z_mid = z_base + height * 0.28

        def oct_pts(rad, z_side, z_cor):
            pts = []
            for k in range(8):
                a0 = math.pi / 8.0 + k * (math.pi / 4.0)
                a1 = a0 + math.pi / 4.0
                p0 = (cx + rad * math.cos(a0), cy + rad * math.sin(a0), z_cor)
                p1 = (cx + rad * math.cos(a1), cy + rad * math.sin(a1), z_cor)
                pm = ((p0[0] + p1[0]) * 0.5, (p0[1] + p1[1]) * 0.5, z_side)
                pts.append(p0)
                pts.append(pm)
            return pts

        t_in = [self.bm.verts.new(p) for p in oct_pts(r_inner, z_top, z_top)]
        t_md = [self.bm.verts.new(p) for p in oct_pts(r_mid, z_mid, z_mid + upturn * 0.25)]
        t_ot = [self.bm.verts.new(p) for p in oct_pts(r_outer, z_base, z_base + upturn)]

        b_in = [self.bm.verts.new((p[0], p[1], p[2] - thickness)) for p in oct_pts(r_inner, z_top, z_top)]
        b_md = [self.bm.verts.new((p[0], p[1], p[2] - thickness)) for p in oct_pts(r_mid, z_mid, z_mid + upturn * 0.25)]
        b_ot = [self.bm.verts.new((p[0], p[1], p[2] - thickness)) for p in oct_pts(r_outer, z_base, z_base + upturn)]

        for i in range(16):
            j = (i + 1) % 16
            self.bm.faces.new((t_in[i], t_in[j], t_md[j], t_md[i]))
            self.bm.faces.new((t_md[i], t_md[j], t_ot[j], t_ot[i]))
            self.bm.faces.new((b_md[i], b_md[j], b_in[j], b_in[i]))
            self.bm.faces.new((b_ot[i], b_ot[j], b_md[j], b_md[i]))
            self.bm.faces.new((t_ot[i], t_ot[j], b_ot[j], b_ot[i]))
            self.bm.faces.new((b_in[i], b_in[j], t_in[j], t_in[i]))

    def add_lathe_profile(self, cx, cy, profile_rz, segments=16, rot_z=0.0):
        rings = []
        for rad, z in profile_rz:
            if rad < 1e-4:
                rings.append([self.bm.verts.new((cx, cy, z))])
            else:
                ring = []
                for i in range(segments):
                    ang = rot_z + 2.0 * math.pi * i / segments
                    ring.append(self.bm.verts.new((cx + rad * math.cos(ang), cy + rad * math.sin(ang), z)))
                rings.append(ring)

        for r_idx in range(len(rings) - 1):
            r0, r1 = rings[r_idx], rings[r_idx + 1]
            if len(r0) == 1 and len(r1) > 1:
                for i in range(segments):
                    j = (i + 1) % segments
                    self.bm.faces.new((r0[0], r1[j], r1[i]))
            elif len(r0) > 1 and len(r1) == 1:
                for i in range(segments):
                    j = (i + 1) % segments
                    self.bm.faces.new((r0[i], r0[j], r1[0]))
            elif len(r0) > 1 and len(r1) > 1:
                for i in range(segments):
                    j = (i + 1) % segments
                    self.bm.faces.new((r0[i], r0[j], r1[j], r1[i]))

        if len(rings[0]) > 1:
            self.bm.faces.new(list(reversed(rings[0])))
        if len(rings[-1]) > 1:
            self.bm.faces.new(rings[-1])

    def add_swallowtail_banner(self, x_top, y_top, z_top, width=1.45, length=5.6, notch=1.15, billow_x=0.35, thickness=0.05):
        """Create a gently wind-billowed vertical swallowtail banner hanging along -Z with subtle +X/Y flutter."""
        rows = 5
        cols = 2  # 3 verts across width so center vertex forms crisp swallowtail notch
        front_grid = []
        back_grid = []
        for r in range(rows + 1):
            t = r / rows  # 0 at top crossbar, 1 at bottom tips
            # Gentle sinusoidal wind wave along X
            dx = math.sin(t * math.pi * 1.45) * billow_x * (0.25 + 0.75 * t)
            f_row, b_row = [], []
            for c in range(cols + 1):
                u = (c / cols) - 0.5  # -0.5..+0.5 across width
                # Center vertex retracts upward by `notch` near bottom to form swallowtail V-cut
                notch_pull = (1.0 - abs(u) * 2.0) * notch * (t ** 2.2)
                z = z_top - t * length + notch_pull
                y = y_top + u * width
                x = x_top + dx
                f_row.append(self.bm.verts.new((x - thickness * 0.5, y, z)))
                b_row.append(self.bm.verts.new((x + thickness * 0.5, y, z)))
            front_grid.append(f_row)
            back_grid.append(b_row)

        for r in range(rows):
            for c in range(cols):
                # Front (-X) and Back (+X) faces
                self.bm.faces.new((front_grid[r][c], front_grid[r + 1][c], front_grid[r + 1][c + 1], front_grid[r][c + 1]))
                self.bm.faces.new((back_grid[r][c + 1], back_grid[r + 1][c + 1], back_grid[r + 1][c], back_grid[r][c]))
        # Stitch outer perimeter edges so banner is watertight
        for c in range(cols):
            self.bm.faces.new((front_grid[0][c], front_grid[0][c + 1], back_grid[0][c + 1], back_grid[0][c]))
            self.bm.faces.new((back_grid[rows][c], back_grid[rows][c + 1], front_grid[rows][c + 1], front_grid[rows][c]))
        for r in range(rows):
            self.bm.faces.new((back_grid[r][0], back_grid[r + 1][0], front_grid[r + 1][0], front_grid[r][0]))
            self.bm.faces.new((front_grid[r][cols], front_grid[r + 1][cols], back_grid[r + 1][cols], back_grid[r][cols]))

    def finalize_object(self, collection, uv_scale: float = 0.25):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        uv_layer = self.bm.loops.layers.uv.new("UVMap")
        for face in self.bm.faces:
            n = face.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for loop in face.loops:
                co = loop.vert.co
                if az >= ax and az >= ay:
                    u, v = co.x * uv_scale, co.y * uv_scale
                elif ax >= ay and ax >= az:
                    u, v = co.y * uv_scale, co.z * uv_scale
                else:
                    u, v = co.x * uv_scale, co.z * uv_scale
                loop[uv_layer].uv = (u, v)

        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()

        obj = bpy.data.objects.new(self.name, mesh)
        obj.data.materials.append(self.material)
        collection.objects.link(obj)
        return obj


# ---------------------------------------------------------------------------
# Reusable Architectural Motifs
# ---------------------------------------------------------------------------
def add_mullioned_window(parts, center, width, height, normal_axis, sign, n_vert=1, n_horiz=4, frame_mat="dark_bronze"):
    cx, cy, cz = center
    depth_glass = 0.18
    depth_frame = 0.28
    bar_t = 0.11

    if normal_axis == "X":
        parts["warm_glow"].add_box((cx, cy, cz), (depth_glass, width, height))
        fx = cx + sign * 0.08
        for sy in (-1.0, 1.0):
            parts[frame_mat].add_box((fx, cy + sy * (width * 0.5), cz), (depth_frame, 0.16, height + 0.16))
        for sz in (-1.0, 1.0):
            parts[frame_mat].add_box((fx, cy, cz + sz * (height * 0.5)), (depth_frame, width + 0.16, 0.18))
        parts["white_stone"].add_box((cx + sign * 0.14, cy, cz - height * 0.5 - 0.16), (0.38, width + 0.44, 0.22))
        parts["white_stone"].add_box((cx + sign * 0.14, cy, cz + height * 0.5 + 0.18), (0.38, width + 0.44, 0.28))
        for iv in range(1, n_vert + 1):
            uy = -width * 0.5 + width * iv / (n_vert + 1)
            parts[frame_mat].add_box((fx + sign * 0.02, cy + uy, cz), (0.16, bar_t, height))
        for ih in range(1, n_horiz + 1):
            uz = -height * 0.5 + height * ih / (n_horiz + 1)
            parts[frame_mat].add_box((fx + sign * 0.02, cy, cz + uz), (0.16, width, bar_t))
    else:
        parts["warm_glow"].add_box((cx, cy, cz), (width, depth_glass, height))
        fy = cy + sign * 0.08
        for sx in (-1.0, 1.0):
            parts[frame_mat].add_box((cx + sx * (width * 0.5), fy, cz), (0.16, depth_frame, height + 0.16))
        for sz in (-1.0, 1.0):
            parts[frame_mat].add_box((cx, fy, cz + sz * (height * 0.5)), (width + 0.16, depth_frame, 0.18))
        parts["white_stone"].add_box((cx, cy + sign * 0.14, cz - height * 0.5 - 0.16), (width + 0.44, 0.38, 0.22))
        parts["white_stone"].add_box((cx, cy + sign * 0.14, cz + height * 0.5 + 0.18), (width + 0.44, 0.38, 0.28))
        for iv in range(1, n_vert + 1):
            ux = -width * 0.5 + width * iv / (n_vert + 1)
            parts[frame_mat].add_box((cx + ux, fy + sign * 0.02, cz), (bar_t, 0.16, height))
        for ih in range(1, n_horiz + 1):
            uz = -height * 0.5 + height * ih / (n_horiz + 1)
            parts[frame_mat].add_box((cx, fy + sign * 0.02, cz + uz), (width, 0.16, bar_t))


def add_angled_mullioned_slit(parts, cx, cy, cz, ang, width, height, n_horiz=3):
    ca, sa = math.cos(ang), math.sin(ang)
    parts["warm_glow"].add_box((cx, cy, cz), (0.28, width, height), rot_euler=(0.0, 0.0, ang))
    parts["dark_bronze"].add_box((cx + 0.12 * ca, cy + 0.12 * sa, cz), (0.16, 0.11, height + 0.14), rot_euler=(0.0, 0.0, ang))
    for ih in range(1, n_horiz + 1):
        uz = -height * 0.5 + height * ih / (n_horiz + 1)
        parts["dark_bronze"].add_box((cx + 0.12 * ca, cy + 0.12 * sa, cz + uz), (0.16, width + 0.08, 0.11), rot_euler=(0.0, 0.0, ang))


def add_stone_lion_pedestal(parts, cx, cy, z_base, facing_x=-1.0):
    parts["dark_stone"].add_box((cx, cy, z_base + 0.425), (2.4, 2.0, 0.95))
    parts["ashlar"].add_box((cx, cy, z_base + 1.35), (1.9, 1.55, 0.90))
    parts["white_stone"].add_box((cx, cy, z_base + 1.92), (2.1, 1.72, 0.24))
    lz = z_base + 2.04
    parts["ashlar"].add_box((cx - 0.15 * facing_x, cy, lz + 0.42), (1.25, 0.82, 0.84))
    parts["ashlar"].add_box((cx + 0.35 * facing_x, cy, lz + 0.72), (0.68, 0.92, 0.95))
    parts["ashlar"].add_box((cx + 0.52 * facing_x, cy, lz + 1.30), (0.62, 0.66, 0.56))
    parts["dark_stone"].add_box((cx + 0.38 * facing_x, cy, lz + 1.15), (0.72, 0.96, 0.42))
    for sy in (-0.28, 0.28):
        parts["ashlar"].add_box((cx + 0.45 * facing_x, cy + sy, lz + 0.35), (0.28, 0.24, 0.70))
    parts["brass"].add_prism((cx + 0.62 * facing_x, cy, lz + 0.05), 0.22, 0.22, 0.34, segments=8)


def add_ceremonial_brazier_pillar(parts, cx, cy, z_base, height=3.4):
    """Carved stone ceremonial brazier pillar with flared bronze basin and warm amber flame (#FFAA38)."""
    # Stepped plinth
    parts["dark_stone"].add_box((cx, cy, z_base + 0.295), (1.85, 1.85, 0.69))
    parts["ashlar"].add_box((cx, cy, z_base + 0.88), (1.42, 1.42, 0.50))
    # Octagonal stone column shaft
    shaft_h = height - 1.95
    parts["ashlar"].add_prism((cx, cy, z_base + 1.13), 0.58, 0.50, shaft_h, segments=8)
    z_cap = z_base + 1.13 + shaft_h
    parts["white_stone"].add_prism((cx, cy, z_cap), 0.68, 0.82, 0.34, segments=8)
    # Flared dark-bronze fire bowl + brass rim ring
    parts["dark_bronze"].add_prism((cx, cy, z_cap + 0.34), 0.62, 1.05, 0.52, segments=8)
    parts["brass"].add_ring_axis((cx, cy, z_cap + 0.86), 1.10, 0.94, 0.12, axis="Z", segments=8)
    # Warm glowing amber ember & flame crown (#FFAA38)
    parts["brazier_glow"].add_prism((cx, cy, z_cap + 0.78), 0.82, 0.46, 0.42, segments=6)
    parts["brazier_glow"].add_prism((cx, cy, z_cap + 1.18), 0.46, 0.06, 0.58, segments=6)


def add_openwork_tier_balustrade(parts, cx, cy, z_base, half_span, baluster_step=2.2, corner_pinnacles=True):
    """
    Build a crisp stone & oxidized-teal openwork parapet railing around a square tower setback terrace,
    optionally crowned by 4 corner turret pinnacles with gilded brass finials.
    """
    h = 1.45
    z_top = z_base + h
    # 4 sides of bottom curb, top handrail, and rhythmic balusters
    for sign in (-1.0, 1.0):
        # X-aligned rails (Y = ±half_span)
        parts["white_stone"].add_box((cx, cy + sign * half_span, z_base + 0.16), (half_span * 2.0, 0.36, 0.32))
        parts["teal_trim"].add_box((cx, cy + sign * half_span, z_top - 0.10), (half_span * 2.0, 0.42, 0.20))
        # Y-aligned rails (X = cx ± half_span)
        parts["white_stone"].add_box((cx + sign * half_span, cy, z_base + 0.16), (0.36, half_span * 2.0, 0.32))
        parts["teal_trim"].add_box((cx + sign * half_span, cy, z_top - 0.10), (0.42, half_span * 2.0, 0.20))

    n_posts = max(3, int((half_span * 2.0) / baluster_step))
    for i in range(1, n_posts):
        t = -half_span + (2.0 * half_span) * i / n_posts
        # Alternate stone & oxidized-teal balusters for crisp filigree readability
        mat_key = "ashlar" if (i % 2 == 0) else "teal_copper"
        for sign in (-1.0, 1.0):
            parts[mat_key].add_box((cx + t, cy + sign * half_span, z_base + h * 0.5), (0.22, 0.22, h - 0.38))
            parts[mat_key].add_box((cx + sign * half_span, cy + t, z_base + h * 0.5), (0.22, 0.22, h - 0.38))

    # Corner newel posts & optional oxidized-teal turret pinnacles
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            px, py = cx + sx * half_span, cy + sy * half_span
            parts["ashlar"].add_box((px, py, z_base + h * 0.5 + 0.15), (0.85, 0.85, h + 0.30))
            parts["white_stone"].add_box((px, py, z_top + 0.36), (0.98, 0.98, 0.18))
            if corner_pinnacles:
                parts["teal_copper"].add_prism((px, py, z_top + 0.45), 0.72, 0.08, 2.20, segments=4, rot_z=math.pi / 4.0)
                parts["brass"].add_prism((px, py, z_top + 2.62), 0.10, 0.02, 0.95, segments=6)


def add_astronomical_clock(parts, center, normal_axis, sign, radius):
    """
    Z-fighting-free astronomical clock face with strict >= 0.04m normal separation per layer:
    - Dial front:        +0.12m (back -0.12m, clear of tower wall at -0.25m)
    - Chapter ring/bars: +0.16..+0.24m (>= 0.04m proud of dial)
    - Astrolabe rings:   +0.28..+0.36m & eccentric +0.40..+0.48m (>= 0.04m separation)
    - 12 Hour pips:      +0.28..+0.40m (cardinal brass dots +0.44..+0.52m)
    - Hour hand (22:57): +0.56m blade / +0.63m brass spine
    - Min hand  (22:57): +0.74m blade / +0.80m brass spine (>= 0.08m clear of hour hand)
    - Central sun hub:   +0.86..+0.98m
    """
    cx, cy, cz = center

    def pos(depth_out, u, v):
        if normal_axis == "X":
            return (cx + sign * depth_out, cy + sign * u, cz + v)
        else:
            return (cx - sign * u, cy + sign * depth_out, cz + v)

    # Outer dark-stone surround, deep shadow recess moat & double-stepped gilded brass bezel (12-fold hour symmetry)
    parts["dark_stone"].add_ring_axis(pos(-0.08, 0, 0), radius + 0.96, radius + 0.14, 0.62, axis=normal_axis, segments=12)
    parts["dark_bronze"].add_ring_axis(pos(0.18, 0, 0), radius + 0.18, radius - 0.22, 0.32, axis=normal_axis, segments=12)
    parts["brass"].add_ring_axis(pos(0.36, 0, 0), radius + 0.56, radius - 0.10, 0.26, axis=normal_axis, segments=12)
    parts["brass"].add_ring_axis(pos(0.52, 0, 0), radius + 0.28, radius - 0.20, 0.14, axis=normal_axis, segments=12)

    # Warm ivory glowing dial plate (front face strictly at +0.12m, recessed deeply inside bezel shadow moat)
    parts["clock_glow"].add_disc_axis(pos(0.00, 0, 0), radius - 0.12, 0.24, axis=normal_axis, segments=12)

    # Dark-bronze outer chapter ring (+0.16..+0.24m)
    parts["dark_bronze"].add_ring_axis(pos(0.20, 0, 0), radius * 0.96, radius * 0.90, 0.08, axis=normal_axis, segments=12)

    # Concentric brass astrolabe rings (+0.28..+0.36m) & eccentric ecliptic ring (+0.40..+0.48m)
    parts["brass"].add_ring_axis(pos(0.32, 0, 0), radius * 0.74, radius * 0.68, 0.08, axis=normal_axis, segments=10)
    parts["brass"].add_ring_axis(pos(0.32, 0, 0), radius * 0.45, radius * 0.37, 0.10, axis=normal_axis, segments=10)
    parts["brass"].add_ring_axis(pos(0.44, radius * 0.14, radius * 0.15), radius * 0.55, radius * 0.50, 0.08, axis=normal_axis, segments=10)

    for h in range(12):
        ang = math.radians(90.0 - h * 30.0)
        cu, cv = math.cos(ang), math.sin(ang)
        is_card = (h % 3 == 0)
        # Inner raised gear-tooth / celestial cog spokes on the r=0.45*R brass astrolabe wheel
        r_g0, r_g1 = radius * 0.43, radius * 0.52
        parts["brass"].add_cylinder_between(pos(0.33, r_g0 * cu, r_g0 * cv), pos(0.33, r_g1 * cu, r_g1 * cv), 0.14, 0.10, segments=4)
        # 12 bold dark-bronze hour ticks + gilded brass hour index markers catching sunlight
        r0 = radius * (0.74 if is_card else 0.77)
        r1 = radius * 0.92
        bar_r = 0.17 if is_card else 0.11
        parts["dark_bronze"].add_cylinder_between(pos(0.22, r0 * cu, r0 * cv), pos(0.22, r1 * cu, r1 * cv), bar_r, bar_r, segments=4)
        r_pip = radius * 0.84
        pip_rad = 0.45 if is_card else 0.30
        parts["dark_bronze"].add_disc_axis(pos(0.32, r_pip * cu, r_pip * cv), pip_rad, 0.12, axis=normal_axis, segments=4)
        # Prominent gilded brass hour index stud on ALL 12 hours (+0.42..+0.50m)
        parts["brass"].add_disc_axis(pos(0.44, r_pip * cu, r_pip * cv), pip_rad * (0.62 if is_card else 0.54), 0.10, axis=normal_axis, segments=4)
        # 12 Radiating Gilded Brass Sun-Ray Reliefs around outer clock bezel (stronger sunburst on cardinal hours)
        r_ray_in = radius + 0.36
        r_ray_out = radius + (1.95 if is_card else 1.42)
        ray_base_r = 0.36 if is_card else 0.24
        parts["brass"].add_cylinder_between(
            pos(0.46, r_ray_in * cu, r_ray_in * cv),
            pos(0.46, r_ray_out * cu, r_ray_out * cv),
            ray_base_r, 0.03, segments=4,
        )
        if is_card:
            p_fin = pos(0.52, (radius + 0.62) * cu, (radius + 0.62) * cv)
            parts["brass"].add_box(
                p_fin, (0.72, 0.72, 0.72),
                rot_euler=(0.0, math.pi / 4.0, 0.0) if normal_axis == "Y" else (math.pi / 4.0, 0.0, 0.0),
            )

    # Distinctly layered 3D Clock Hands frozen at 22:57 (hour hand at +0.56m, minute hand at +0.74m)
    hand_specs = [
        (328.5, radius * 0.56, 0.14, 0.56, 0.64),  # Hour hand
        (342.0, radius * 0.82, 0.11, 0.74, 0.81),  # Minute hand
    ]
    for th_deg, h_len, h_r, z_blade, z_spine in hand_specs:
        th = math.radians(th_deg)
        hu, hv = math.sin(th), math.cos(th)
        parts["dark_bronze"].add_cylinder_between(
            pos(z_blade, -0.85 * hu, -0.85 * hv),
            pos(z_blade, h_len * hu, h_len * hv),
            h_r, h_r * 0.38, segments=4,
        )
        parts["brass"].add_cylinder_between(
            pos(z_spine, -0.55 * hu, -0.55 * hv),
            pos(z_spine, h_len * 0.96 * hu, h_len * 0.96 * hv),
            h_r * 0.55, h_r * 0.22, segments=4,
        )
        parts["brass"].add_disc_axis(pos(z_spine, h_len * 0.72 * hu, h_len * 0.72 * hv), h_r * 1.9, 0.08, axis=normal_axis, segments=6)

    # Central stepped gilded sun-gear boss (+0.62..+0.98m)
    parts["dark_bronze"].add_disc_axis(pos(0.72, 0, 0), radius * 0.14, 0.20, axis=normal_axis, segments=8)
    parts["brass"].add_disc_axis(pos(0.92, 0, 0), radius * 0.10, 0.12, axis=normal_axis, segments=8)


def add_ceremonial_flagpole(parts, cx, cy, z_base, height=13.2, banner_mat="banner_navy"):
    """Tall stone-pedestal brass ceremonial flagpole with hanging swallowtail imperial banner."""
    # Stepped carved stone pedestal
    parts["dark_stone"].add_box((cx, cy, z_base + 0.325), (1.75, 1.75, 0.75))
    parts["ashlar"].add_box((cx, cy, z_base + 1.05), (1.35, 1.35, 0.72))
    parts["white_stone"].add_box((cx, cy, z_base + 1.50), (1.50, 1.50, 0.20))
    parts["brass"].add_prism((cx, cy, z_base + 1.60), 0.36, 0.22, 0.55, segments=8)

    # Tapered gilded-brass flagpole shaft + spear finial
    shaft_z0 = z_base + 2.15
    shaft_h = height - 2.15
    parts["brass"].add_prism((cx, cy, shaft_z0), 0.13, 0.06, shaft_h, segments=6)
    z_tip = z_base + height
    parts["brass"].add_prism((cx, cy, z_tip - 0.10), 0.26, 0.26, 0.26, segments=8)
    parts["brass"].add_prism((cx, cy, z_tip + 0.16), 0.14, 0.02, 0.78, segments=6)

    # Horizontal banner crossbar at z_tip - 1.05m (oriented along Y so banner faces -X clearly!)
    z_bar = z_tip - 1.05
    parts["brass"].add_cylinder_between((cx - 0.18, cy - 0.92, z_bar), (cx - 0.18, cy + 0.92, z_bar), 0.055, 0.055, segments=6)
    for sy in (-0.96, 0.96):
        parts["brass"].add_prism((cx - 0.18, cy + sy, z_bar - 0.08), 0.11, 0.11, 0.16, segments=6)

    # Hanging gently wind-billowed swallowtail banner + gilded central stripe trim
    parts[banner_mat].add_swallowtail_banner(
        x_top=cx - 0.18, y_top=cy, z_top=z_bar - 0.04,
        width=1.52, length=5.8, notch=1.20, billow_x=0.38, thickness=0.05,
    )
    parts["brass"].add_box((cx - 0.18, cy, z_bar - 0.14), (0.09, 1.56, 0.16))
    parts["brass"].add_box((cx - 0.05, cy, z_bar - 2.25), (0.10, 0.58, 0.58), rot_euler=(math.pi / 4.0, 0.0, 0.0))


def add_imperial_lintel_emblem(parts, x_face, cy, cz):
    """Sculpted 3D gilded brass sun & star-orbit imperial crest with >= 0.04m layer separation."""
    # Backing shield anchored into brick (+0.08..-0.04 relative to x_face)
    parts["dark_bronze"].add_disc_axis((x_face + 0.02, cy, cz), 1.25, 0.12, axis="X", segments=14)
    # 12 Radiating tapered sun rays (-0.09m)
    for k in range(12):
        ang = math.radians(k * 30.0)
        r_end = 1.18 if (k % 2 == 0) else 0.92
        parts["ancient_bronze"].add_cylinder_between(
            (x_face - 0.09, cy + 0.40 * math.cos(ang), cz + 0.40 * math.sin(ang)),
            (x_face - 0.09, cy + r_end * math.cos(ang), cz + r_end * math.sin(ang)),
            0.055, 0.020, segments=4,
        )
    # Concentric star-orbit ring (-0.14..-0.20m) & eccentric orbit ring (-0.24..-0.30m)
    parts["ancient_bronze"].add_ring_axis((x_face - 0.17, cy, cz), 1.02, 0.88, 0.06, axis="X", segments=14)
    parts["ancient_bronze"].add_ring_axis((x_face - 0.27, cy + 0.18, cz + 0.14), 0.72, 0.62, 0.06, axis="X", segments=12)
    # Central gilded brass sun disc (-0.16..-0.34m)
    parts["ancient_bronze"].add_disc_axis((x_face - 0.25, cy, cz), 0.44, 0.18, axis="X", segments=12)
    # Flanking symmetrical imperial wing/laurel moldings proud of lintel
    for sy in (-1.0, 1.0):
        parts["ancient_bronze"].add_box((x_face - 0.05, cy + sy * 2.05, cz + 0.18), (0.12, 1.85, 0.18))
        parts["ancient_bronze"].add_box((x_face - 0.05, cy + sy * 1.85, cz - 0.16), (0.12, 1.45, 0.15))
        parts["ancient_bronze"].add_box((x_face - 0.13, cy + sy * 3.05, cz + 0.18), (0.14, 0.34, 0.34), rot_euler=(math.pi / 4.0, 0.0, 0.0))


def add_flying_eave_corners(parts, cx, cy, z_base, half_outer, upturn, scale=1.0):
    """
    Add dramatic upturned oxidized-teal flying-eave corner beaks, stylized East Asian corner ridge beasts
    (角兽), and gilded lotus-spire finials (宝顶) at all 4 corners of a major pagoda eave tier.
    """
    z_corner = z_base + upturn
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            # Diagonal unit vector pointing outward from corner
            inv_s2 = 0.70710678
            dx, dy = sx * inv_s2, sy * inv_s2
            x0, y0 = cx + sx * (half_outer - 0.55 * scale), cy + sy * (half_outer - 0.55 * scale)
            x1, y1 = cx + sx * (half_outer + 1.25 * scale), cy + sy * (half_outer + 1.25 * scale)
            z0 = z_corner - 0.28 * scale
            z1 = z_corner + 0.92 * scale
            # Sweeping upturned oxidized-teal hip-ridge flying beak
            parts["teal_copper"].add_cylinder_between((x0, y0, z0), (x1, y1, z1), 0.34 * scale, 0.14 * scale, segments=4)
            # Dark-bronze gilded ridge beast (角兽) crouched on the upturned corner ridge
            xm, ym, zm = (x0 + x1) * 0.52, (y0 + y1) * 0.52, (z0 + z1) * 0.52 + 0.24 * scale
            ang_c = math.atan2(sy, sx)
            parts["dark_bronze"].add_box((xm, ym, zm), (0.82 * scale, 0.36 * scale, 0.58 * scale), rot_euler=(0.0, 0.0, ang_c))
            # Gilded brass corner treasure finial (宝顶) soaring off the upturned tip
            parts["brass"].add_prism((x1, y1, z1 - 0.05 * scale), 0.26 * scale, 0.04 * scale, 1.35 * scale, segments=5)
            parts["brass"].add_box((x1, y1, z1 + 0.22 * scale), (0.38 * scale, 0.38 * scale, 0.26 * scale), rot_euler=(0.0, 0.0, math.pi / 4.0))


# ---------------------------------------------------------------------------
# Main Assembly
# ---------------------------------------------------------------------------
def build_imperial_tower():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.context.scene.collection

    mats = create_palette_materials()
    unique_builders = {}
    parts = {}
    for k, mat in mats.items():
        if mat.name not in unique_builders:
            unique_builders[mat.name] = MeshPartBuilder(mat.name, mat)
        parts[k] = unique_builders[mat.name]

    TX, TY = 16.0, 0.0

    # =======================================================================
    # 0. MONUMENTAL CLOUD-SEA SUBSTRUCTURE (Z = 0.0m -> -30.0m)
    #    Eliminates floating slab in aerial views; fuses Tower & Forecourt into cliff-city viaduct!
    # =======================================================================
    # A. Imperial Tower Deep Retaining Fortress Base (X = 0..32m, Y = -16..+16m -> flares to 36x36m at Z=-30m)
    parts["dark_stone"].add_box_bounds(-0.4, 32.4, -16.4, 16.4, -8.5, 0.0)
    parts["white_stone"].add_box_bounds(-0.8, 32.8, -16.8, 16.8, -8.9, -8.1)
    parts["dark_stone"].add_box_bounds(-1.2, 33.2, -17.2, 17.2, -19.5, -8.9)
    parts["white_stone"].add_box_bounds(-1.6, 33.6, -17.6, 17.6, -19.9, -19.1)
    parts["dark_stone"].add_box_bounds(-2.2, 34.2, -18.2, 18.2, -30.0, -19.9)

    # Massive battered substructure buttresses gripping N/S/E faces of tower foundation down to Z=-30m
    for bx in (5.0, 16.0, 27.0):
        for sy in (-1.0, 1.0):
            parts["ashlar"].add_box((bx, sy * 17.6, -15.0), (3.4, 2.8, 30.0))
            parts["dark_stone"].add_box((bx, sy * 18.8, -22.5), (4.0, 2.2, 15.0))
    for by in (-9.5, 0.0, 9.5):
        parts["ashlar"].add_box((33.8, by, -15.0), (2.8, 3.4, 30.0))
        parts["dark_stone"].add_box((35.0, by, -22.5), (2.2, 4.0, 15.0))

    # Recessed dark arched vault bays carved along North & South tower foundation walls
    for vx in (10.5, 21.5):
        for sy in (-1.0, 1.0):
            parts["dark_bronze"].add_box((vx, sy * 16.45, -13.8), (4.4, 0.35, 8.2))
            parts["ashlar"].add_box((vx, sy * 16.75, -9.4), (5.2, 0.85, 0.95))

    # B. Deep Stone Viaduct Under-Deck & Giant Cloud-Sea Piers supporting West Forecourt (X = -48.4..0.0m)
    parts["dark_stone"].add_box_bounds(-48.4, 0.0, -16.2, 16.2, -2.8, 0.0)
    parts["white_stone"].add_box_bounds(-48.6, 0.2, -16.5, 16.5, -3.2, -2.5)

    # 3 Giant Stepped Viaduct Piers plunging from Z = -3.0m to Z = -30.0m (harmonizing with CeremonialBridge!)
    for px in (-45.8, -26.5, -8.5):
        parts["dark_stone"].add_box((px, 0.0, -11.0), (4.8, 33.2, 16.4))
        parts["dark_stone"].add_box((px, 0.0, -24.5), (6.0, 35.4, 11.0))
        parts["white_stone"].add_box((px, 0.0, -19.0), (5.6, 34.8, 0.85))
        for sy in (-1.0, 1.0):
            parts["ashlar"].add_box((px, sy * 17.2, -16.5), (3.4, 2.4, 27.0))
            parts["dark_stone"].add_box((px, sy * 18.2, -23.5), (4.2, 2.0, 13.0))

    # Vaulted Viaduct Arch Spandrels & Recessed Dark Arches connecting the piers along Y = ±15.6m
    for ax0, ax1 in ((-43.4, -28.9), (-24.1, -10.9), (-6.1, -0.4)):
        acx = (ax0 + ax1) * 0.5
        span = ax1 - ax0
        parts["dark_stone"].add_box((acx, 0.0, -9.2), (span, 26.8, 12.6))
        for sy in (-1.0, 1.0):
            parts["ashlar"].add_box((acx, sy * 15.2, -4.4), (span, 2.4, 2.8))
            parts["ashlar"].add_box((ax0 + 1.4, sy * 15.2, -7.8), (2.8, 2.4, 4.4))
            parts["ashlar"].add_box((ax1 - 1.4, sy * 15.2, -7.8), (2.8, 2.4, 4.4))
            parts["dark_bronze"].add_box((acx, sy * 13.55, -10.2), (span - 3.6, 0.35, 9.5))

    # =======================================================================
    # 1. WESTWARD-EXTENDED CEREMONIAL FORECOURT (X = -48.4..0.0m, Y = -16..+16m)
    # =======================================================================
    # Lower arrival plaza (X = -48.4..-34.5m, Z = 0.00..0.12m, flush with CeremonialBridge)
    parts["ashlar"].add_box_bounds(-48.4, -34.5, -16.0, 16.0, 0.0, 0.12)
    # Non-overlapping 3-step mid-forecourt threshold (rise = 0.12m <= 0.25m, tread = 0.70m >= 0.42m)
    for s in range(3):
        sx0 = -34.5 + s * 0.70
        sx1 = sx0 + 0.70
        sz1 = 0.12 + (s + 1) * 0.12
        parts["ashlar"].add_box_bounds(sx0, sx1, -16.0, 16.0, 0.0, sz1)
        parts["brass"].add_box_bounds(sx0 - 0.015, sx0 + 0.065, -5.0, 5.0, sz1, sz1 + 0.032)

    # Main upper plaza (X = -32.4..-10.2m, Z = 0.00..0.48m; ends cleanly at lower approach stair start)
    parts["ashlar"].add_box_bounds(-32.4, -10.2, -16.0, 16.0, 0.0, 0.48)
    # Flanking upper plaza aprons outside the grand staircase (X = -10.2..0.0m, Y = ±10.2..±16.0m)
    for sy in (-1.0, 1.0):
        y0, y1 = (10.2, 16.0) if sy > 0 else (-16.0, -10.2)
        parts["ashlar"].add_box_bounds(-10.2, 0.0, y0, y1, 0.0, 0.48)

    # Central dark-stone runner & white borders (strictly proud +0.04m / +0.06m above slab)
    parts["dark_stone"].add_box_bounds(-48.4, -34.5, -4.6, 4.6, 0.12, 0.16)
    parts["white_stone"].add_box_bounds(-48.4, -34.5, -5.1, -4.6, 0.12, 0.18)
    parts["white_stone"].add_box_bounds(-48.4, -34.5, 4.6, 5.1, 0.12, 0.18)

    parts["dark_stone"].add_box_bounds(-32.4, -10.2, -4.6, 4.6, 0.48, 0.52)
    parts["white_stone"].add_box_bounds(-32.4, -10.2, -5.1, -4.6, 0.48, 0.54)
    parts["white_stone"].add_box_bounds(-32.4, -10.2, 4.6, 5.1, 0.48, 0.54)

    # Central Forecourt Astrolabe Compass Medallion (proud +0.04m above runner, brass rings +0.04m above disc)
    parts["dark_stone"].add_disc_axis((-21.0, 0.0, 0.54), 6.2, 0.04, axis="Z", segments=16)
    parts["brass"].add_ring_axis((-21.0, 0.0, 0.58), 6.2, 5.85, 0.04, axis="Z", segments=16)
    parts["brass"].add_ring_axis((-21.0, 0.0, 0.58), 3.6, 3.35, 0.04, axis="Z", segments=16)

    # Split transverse paving bands outside the central runner (zero coplanar overlap!)
    for bx in (-42.0, -30.0, -12.0):
        z_base = 0.12 if bx < -34.5 else 0.48
        for sy in (-1.0, 1.0):
            y0, y1 = (5.15, 15.15) if sy > 0 else (-15.15, -5.15)
            parts["dark_stone"].add_box_bounds(bx - 0.55, bx + 0.55, y0, y1, z_base, z_base + 0.04)

    # Symmetrical Perimeter Stone Balustrades
    for sy in (-1.0, 1.0):
        yw = sy * 15.6
        parts["ashlar"].add_box_bounds(-48.4, -32.4, yw - 0.42, yw + 0.42, 0.12, 1.15)
        parts["white_stone"].add_box_bounds(-48.4, -32.4, yw - 0.50, yw + 0.50, 1.15, 1.32)
        parts["ashlar"].add_box_bounds(-32.4, 0.0, yw - 0.42, yw + 0.42, 0.48, 1.50)
        parts["white_stone"].add_box_bounds(-32.4, 0.0, yw - 0.50, yw + 0.50, 1.50, 1.68)
        for px in (-47.8, -40.0, -32.4, -24.0, -16.0, -8.0, -0.5):
            pz = 0.12 if px < -32.5 else 0.48
            parts["ashlar"].add_box_bounds(px - 0.58, px + 0.58, yw - 0.58, yw + 0.58, pz, pz + 1.55)
            parts["brass"].add_box_bounds(px - 0.36, px + 0.36, yw - 0.36, yw + 0.36, pz + 1.55, pz + 1.76)

    for sy in (-1.0, 1.0):
        y0, y1 = (6.8, 15.6) if sy > 0 else (-15.6, -6.8)
        parts["ashlar"].add_box_bounds(-48.4, -47.5, y0, y1, 0.12, 1.15)
        parts["white_stone"].add_box_bounds(-48.48, -47.42, y0, y1, 1.15, 1.32)
        py = sy * 7.3
        parts["ashlar"].add_box_bounds(-48.3, -46.3, py - 1.0, py + 1.0, 0.0, 4.2)
        parts["white_stone"].add_box_bounds(-48.45, -46.15, py - 1.15, py + 1.15, 4.2, 4.55)
        parts["warm_glow"].add_box((-47.3, py, 3.2), (2.10, 0.75, 1.05))
        parts["dark_bronze"].add_box((-47.3, py, 3.2), (2.16, 0.10, 1.08))
        parts["teal_copper"].add_prism((-47.3, py, 4.55), 1.05, 0.12, 1.35, segments=4, rot_z=math.pi / 4.0)
        parts["brass"].add_prism((-47.3, py, 5.85), 0.12, 0.03, 0.65, segments=6)
        add_stone_lion_pedestal(parts, -44.2, py, z_base=0.12, facing_x=-1.0)

    # Non-overlapping Lower Ceremonial Approach Stairs: 7 steps (X = -10.2..-4.6m, rise=0.20m, tread=0.80m)
    n_low = 7
    low_dx = 0.80
    for i in range(n_low):
        x0 = -10.2 + i * low_dx
        z1 = 0.48 + (i + 1) * 0.20
        parts["ashlar"].add_box_bounds(x0, x0 + low_dx, -10.2, 10.2, 0.0, z1)
        parts["brass"].add_box_bounds(x0 - 0.015, x0 + 0.065, -4.6, 4.6, z1, z1 + 0.032)

    # Mid Landing Terrace (X = -4.6..-2.8m, Z = 0.0..1.88m) + flanking terrace wings outside white steps
    parts["ashlar"].add_box_bounds(-4.6, -2.8, -10.2, 10.2, 0.0, 1.88)
    for sy in (-1.0, 1.0):
        y0, y1 = (8.2, 10.2) if sy > 0 else (-10.2, -8.2)
        parts["ashlar"].add_box_bounds(-2.8, 0.0, y0, y1, 0.0, 1.88)

    # Non-overlapping 5-Step White-Stone Welcoming Portico Stairs (X = -2.8..0.0m, rise=0.20m, tread=0.56m)
    for i in range(5):
        x0 = -2.8 + i * 0.56
        z1 = 1.88 + (i + 1) * 0.20
        parts["white_stone"].add_box_bounds(x0, x0 + 0.56, -8.2, 8.2, 0.0, z1)
        parts["brass"].add_box_bounds(x0 - 0.015, x0 + 0.065, -4.8, 4.8, z1, z1 + 0.032)

    # Flanking Stair Cheek Walls, Guardian Stone Lions & 2 Pairs of Ceremonial Brazier Pillars (#FFAA38)
    for sy in (-1.0, 1.0):
        yc = sy * 10.8
        parts["dark_stone"].add_box_bounds(-10.4, 0.0, yc - 0.60, yc + 0.60, 0.48, 2.75)
        parts["white_stone"].add_box_bounds(-10.5, 0.0, yc - 0.72, yc + 0.72, 2.75, 3.00)
        add_stone_lion_pedestal(parts, -12.0, yc, z_base=0.48, facing_x=-1.0)
        # Hero Brazier Pillars solidly rooted on landing terrace (-3.5m, Y=±8.9m, Z=1.88m) & upper plaza (-14.8m)
        add_ceremonial_brazier_pillar(parts, -3.5, sy * 8.9, z_base=1.88, height=3.6)
        add_ceremonial_brazier_pillar(parts, -14.8, sy * 7.8, z_base=0.48, height=3.4)

    # 2 Symmetrical Pairs of Ceremonial Flagpoles (West Forecourt X = -37.2m navy, X = -25.2m vermilion)
    for sy in (-1.0, 1.0):
        add_ceremonial_flagpole(parts, -37.2, sy * 8.6, z_base=0.12, height=13.0, banner_mat="banner_navy")
        add_ceremonial_flagpole(parts, -25.2, sy * 8.6, z_base=0.48, height=13.6, banner_mat="banner_vermilion")

    # 4 Pairs of Welcoming Obelisks
    for ox, oz, oh in ((-40.5, 0.12, 9.2), (-30.0, 0.48, 10.0), (-20.0, 0.48, 10.8), (-10.5, 0.48, 11.6)):
        for sy in (-1.0, 1.0):
            oy = sy * 12.6
            parts["dark_stone"].add_box((ox, oy, oz + 0.425), (2.7, 2.7, 0.95))
            parts["ashlar"].add_box((ox, oy, oz + 1.45), (2.1, 2.1, 1.10))
            parts["white_stone"].add_box((ox, oy, oz + 2.15), (2.3, 2.3, 0.30))
            shaft_h = oh - 3.9
            parts["ashlar"].add_prism((ox, oy, oz + 2.30), 1.02, 0.54, shaft_h, segments=4, rot_z=math.pi / 4.0)
            z_col = oz + 2.30 + shaft_h
            parts["brass"].add_box((ox, oy, z_col + 0.15), (0.90, 0.90, 0.30))
            parts["warm_glow"].add_box((ox, oy, z_col + 0.62), (0.66, 0.66, 0.65))
            parts["dark_bronze"].add_box((ox, oy, z_col + 0.62), (0.74, 0.12, 0.72))
            parts["dark_bronze"].add_box((ox, oy, z_col + 0.62), (0.12, 0.74, 0.72))
            parts["teal_copper"].add_prism((ox, oy, z_col + 0.95), 0.62, 0.03, 1.35, segments=4, rot_z=math.pi / 4.0)
            parts["brass"].add_prism((ox, oy, z_col + 2.25), 0.08, 0.02, 0.65, segments=6)

    # =======================================================================
    # 2. TIER 1 — HEAVY BASE + MONUMENTAL DOUBLE BRONZE DOORS & ARCHED PORTICO
    #    (Z = 0.0 -> 24.5m)
    # =======================================================================
    parts["dark_stone"].add_box_bounds(0.0, 32.0, -16.0, 16.0, 0.0, 2.58)
    parts["white_stone"].add_box_bounds(-0.2, 32.2, -16.2, 16.2, 2.58, 2.88)

    t1_h = 13.0
    parts["dark_stone"].add_box_bounds(TX - t1_h - 0.3, TX + t1_h + 0.3, -t1_h - 0.3, t1_h + 0.3, 2.88, 8.2)
    parts["red_brick"].add_box_bounds(TX - t1_h, TX + t1_h, -t1_h, t1_h, 8.2, 23.2)

    # Crisp Tatsuno-style alternating thick/thin white-granite belt courses (Tokyo Station / Taiwan Governor-General)
    for zb, bh, proj in (
        (5.2, 0.55, 0.36),
        (8.1, 0.62, 0.36),
        (10.5, 0.42, 0.28),
        (12.9, 0.54, 0.32),
        (15.3, 0.42, 0.28),
        (17.7, 0.54, 0.32),
        (20.1, 0.42, 0.28),
        (22.3, 0.58, 0.34),
    ):
        parts["white_stone"].add_box_bounds(
            TX - t1_h - proj, TX + t1_h + proj,
            -t1_h - proj, t1_h + proj,
            zb, zb + bh,
        )

    # --- Monumental Arched Entrance Portico facing -X (Z = 2.88..13.2m) ---
    px0, px1 = 0.2, 3.2
    for sy in (-1.0, 1.0):
        parts["dark_stone"].add_box_bounds(px0, px1, sy * 4.5, sy * 7.6, 2.88, 8.2)
        parts["ashlar"].add_box_bounds(px0, px1, sy * 4.5, sy * 7.4, 8.2, 15.0)
        parts["white_stone"].add_box_bounds(px0 - 0.18, px1 + 0.1, sy * 4.35, sy * 7.55, 14.4, 15.1)
        for cy_off in (4.8, 6.4):
            parts["ashlar"].add_prism((px0 - 0.35, sy * cy_off, 2.88), 0.52, 0.44, 11.2, segments=8)
            parts["brass"].add_prism((px0 - 0.35, sy * cy_off, 14.08), 0.62, 0.52, 0.45, segments=8)

    parts["red_brick"].add_box_bounds(px0, px1, -7.4, 7.4, 13.0, 15.4)
    parts["white_stone"].add_box_bounds(px0 - 0.2, px1 + 0.1, -7.6, 7.6, 15.1, 15.7)
    add_imperial_lintel_emblem(parts, x_face=px0 - 0.06, cy=0.0, cz=14.15)

    # --- MONUMENTAL DOUBLE BRONZE DOORS WITH DEEP-RELIEF GEOMETRY & BRASS DOOR RINGS (Z = 2.88..8.2m) ---
    # Upper warm-amber glowing arched transom window sits above Z = 8.2m -> 12.95m
    parts["warm_glow"].add_box_bounds(2.55, 2.95, -4.45, 4.45, 8.15, 12.95)
    # Massive dark-bronze double door leaves (Z = 2.88..8.20m, Y = -4.35..+4.35m)
    parts["dark_bronze"].add_box_bounds(2.18, 2.68, -4.35, -0.07, 2.88, 8.20)
    parts["dark_bronze"].add_box_bounds(2.18, 2.68, 0.07, 4.35, 2.88, 8.20)
    # Gilded brass center meeting astragal & horizontal transom lintel bar
    parts["brass"].add_box_bounds(2.06, 2.65, -0.08, 0.08, 2.88, 8.25)
    parts["brass"].add_box_bounds(2.05, 2.68, -4.45, 4.45, 8.08, 8.38)
    # Deep-relief geometric coffered panels & diamond reliefs on each door leaf
    for sy in (-1.0, 1.0):
        leaf_cy = sy * 2.20
        # Outer gilded border frame on leaf
        parts["ancient_bronze"].add_box((2.12, leaf_cy, 5.54), (0.14, 3.65, 4.65))
        parts["dark_bronze"].add_box((2.08, leaf_cy, 5.54), (0.14, 3.25, 4.25))
        # 3 vertical relief coffer tiers per leaf
        for cz_p in (3.95, 5.54, 7.12):
            parts["ancient_bronze"].add_box((2.03, leaf_cy, cz_p), (0.14, 2.80, 1.15))
            parts["dark_bronze"].add_box((1.99, leaf_cy, cz_p), (0.14, 2.45, 0.85))
            # Geometric diamond relief medallion inside each coffer
            parts["ancient_bronze"].add_box((1.95, leaf_cy, cz_p), (0.14, 0.56, 0.56), rot_euler=(math.pi / 4.0, 0.0, 0.0))
        # Oversized Brass Door Ring / Knocker cleanly proud of all relief panels (>= 0.05m clearance)
        ring_y = sy * 0.95
        parts["brass"].add_disc_axis((1.81, ring_y, 5.05), 0.34, 0.14, axis="X", segments=12)
        parts["brass"].add_ring_axis((1.68, ring_y, 4.72), 0.44, 0.30, 0.10, axis="X", segments=12)

    # Upper Arched Fanlight Lattice & Radial Spokes (Z = 8.2..13.0m)
    for my in (-3.6, -2.4, -1.2, 0.0, 1.2, 2.4, 3.6):
        parts["dark_bronze"].add_box_bounds(2.38, 2.62, my - 0.07, my + 0.07, 8.20, 13.0)
    for mz in (9.6, 11.2):
        parts["dark_bronze"].add_box_bounds(2.36, 2.62, -4.5, 4.5, mz - 0.08, mz + 0.08)
    parts["dark_bronze"].add_ring_axis((2.32, 0.0, 9.4), 4.45, 4.18, 0.26, axis="X", segments=16)
    parts["dark_bronze"].add_ring_axis((2.32, 0.0, 9.4), 2.45, 2.25, 0.22, axis="X", segments=14)
    for k in range(7):
        ang = math.radians(15.0 + k * 25.0)
        parts["dark_bronze"].add_cylinder_between(
            (2.34, 2.35 * math.cos(ang), 9.4 + 2.35 * math.sin(ang)),
            (2.34, 4.30 * math.cos(ang), 9.4 + 4.30 * math.sin(ang)),
            0.07, 0.07, segments=5,
        )
    parts["brass"].add_ring_axis((1.55, 0.0, 9.4), 4.68, 4.22, 0.56, axis="X", segments=16)

    # Upturned Eastern Canopy over Entrance Portico
    parts["dark_timber"].add_box_bounds(-1.0, 3.2, -8.0, 8.0, 15.4, 15.95)
    parts["roof_tile"].add_box_bounds(-1.6, 3.2, -8.8, 8.8, 15.95, 16.45)
    parts["roof_tile"].add_box((1.0, 0.0, 17.15), (3.6, 16.0, 1.5), rot_euler=(0.0, -0.35, 0.0))
    parts["teal_trim"].add_box((-1.55, 0.0, 16.48), (0.28, 17.7, 0.26))

    # Tier 1 Side Mullioned Windows
    for sy in (-1.0, 1.0):
        wy = sy * (t1_h + 0.06)
        for wx in (TX - 6.8, TX, TX + 6.8):
            add_mullioned_window(parts, (wx, wy, 13.5), width=2.4, height=6.8, normal_axis="Y", sign=sy, n_vert=1, n_horiz=3)

    # 4 Stepped Corner Buttresses seamlessly anchored from Tier 1 (Z=+22.2m) down into -30.0m Cloud-Sea Foundation
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            px_out = TX + sx * 14.8
            py_out = sy * 14.8
            # Above-ground stepped buttress piers with crisp Tatsuno white-granite horizontal tie bands
            parts["dark_stone"].add_box((TX + sx * 15.1, sy * 15.1, 6.3), (3.6, 3.6, 12.6))
            parts["ashlar"].add_box((px_out, py_out, 17.4), (2.9, 2.9, 9.6))
            for z_band, w_band in ((2.75, 3.85), (8.2, 3.80), (12.6, 3.75), (15.4, 3.18), (19.0, 3.18), (21.9, 3.25)):
                parts["white_stone"].add_box((px_out, py_out, z_band), (w_band, w_band, 0.52))
            parts["teal_copper"].add_prism((px_out, py_out, 22.2), 1.85, 0.14, 4.0, segments=4, rot_z=math.pi / 4.0)
            parts["brass"].add_prism((px_out, py_out, 26.1), 0.16, 0.03, 1.8, segments=6)
            # Deep stepped foundation corner buttresses plunging continuously to Z = -30.0m
            parts["ashlar"].add_box((TX + sx * 15.8, sy * 15.8, -4.25), (4.4, 4.4, 8.5))
            parts["white_stone"].add_box((TX + sx * 16.0, sy * 16.0, -8.5), (4.8, 4.8, 0.72))
            parts["dark_stone"].add_box((TX + sx * 16.6, sy * 16.6, -14.0), (5.2, 5.2, 11.0))
            parts["white_stone"].add_box((TX + sx * 16.9, sy * 16.9, -19.5), (5.6, 5.6, 0.76))
            parts["dark_stone"].add_box((TX + sx * 17.4, sy * 17.4, -24.75), (6.0, 6.0, 10.5))

            parts["ashlar"].add_cylinder_between((TX + sx * 14.2, sy * 14.2, 18.5), (TX + sx * 10.5, sy * 10.5, 29.0), 0.85, 0.65, segments=6)
            parts["ashlar"].add_cylinder_between((TX + sx * 14.2, sy * 14.2, 22.0), (TX + sx * 10.5, sy * 10.5, 34.0), 0.72, 0.55, segments=6)
            parts["ashlar"].add_cylinder_between((TX + sx * 11.2, sy * 11.2, 38.0), (TX + sx * 8.6, sy * 8.6, 48.0), 0.62, 0.45, segments=6)

    # Tier 1 Sweeping Oxidized-Teal Flying Pagoda Eave + Corner Ridge Beasts & Gilded Finials
    parts["dark_timber"].add_box_bounds(TX - 13.8, TX + 13.8, -13.8, 13.8, 22.6, 23.3)
    parts["teal_copper"].add_pagoda_eave(TX, TY, z_base=23.1, half_inner=11.0, half_outer=17.4, height=3.5, upturn=2.05, thickness=0.45)
    add_flying_eave_corners(parts, TX, TY, z_base=23.1, half_outer=17.4, upturn=2.05, scale=1.15)

    # =======================================================================
    # 3. TIER 2 — SETBACK BALUSTRADE + PERISTYLE COLONNADE & MULLIONED WINDOWS
    #    (Z = 25.6 -> 43.2m)
    # =======================================================================
    # Openwork Stone & Oxidized-Teal Balustrade + Corner Turret Pinnacles on Tier 2 Setback Terrace
    add_openwork_tier_balustrade(parts, TX, TY, z_base=26.3, half_span=12.6, baluster_step=3.8, corner_pinnacles=True)

    t2_core = 9.4
    t2_col = 11.0
    t2_z0, t2_z1 = 25.6, 41.8

    parts["red_brick"].add_box_bounds(TX - t2_core, TX + t2_core, -t2_core, t2_core, t2_z0, t2_z1)
    # Tatsuno alternating white-granite belt courses across Tier 2 red-brick shaft
    for zb, bh in ((28.0, 0.48), (30.6, 0.40), (33.2, 0.50), (35.8, 0.40), (38.4, 0.50), (40.2, 0.42)):
        parts["white_stone"].add_box_bounds(
            TX - t2_core - 0.26, TX + t2_core + 0.26,
            -t2_core - 0.26, t2_core + 0.26,
            zb, zb + bh,
        )

    parts["white_stone"].add_box_bounds(TX - t2_col - 0.4, TX + t2_col + 0.4, -t2_col - 0.4, t2_col + 0.4, t2_z0, t2_z0 + 0.9)
    parts["white_stone"].add_box_bounds(TX - t2_col - 0.4, TX + t2_col + 0.4, -t2_col - 0.4, t2_col + 0.4, t2_z1 - 1.1, t2_z1)
    parts["red_brick"].add_box_bounds(TX - t2_col - 0.2, TX + t2_col + 0.2, -t2_col - 0.2, t2_col + 0.2, t2_z1 - 2.3, t2_z1 - 1.1)

    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            parts["ashlar"].add_box((TX + sx * t2_col, sy * t2_col, (t2_z0 + t2_z1) * 0.5), (2.4, 2.4, t2_z1 - t2_z0))
            for z_pb in (29.2, 33.4, 37.6):
                parts["white_stone"].add_box((TX + sx * t2_col, sy * t2_col, z_pb), (2.68, 2.68, 0.46))
            parts["brass"].add_box((TX + sx * t2_col, sy * t2_col, t2_z1 + 0.2), (2.6, 2.6, 0.45))

    col_offsets = (-6.4, -3.2, 0.0, 3.2, 6.4)
    win_offsets = (-4.8, -1.6, 1.6, 4.8)
    for sx in (-1.0, 1.0):
        for cy_c in col_offsets:
            parts["white_stone"].add_prism((TX + sx * t2_col, cy_c, t2_z0 + 0.9), 0.52, 0.45, t2_z1 - t2_z0 - 3.2, segments=6)
        for cy_w in win_offsets:
            add_mullioned_window(
                parts, (TX + sx * (t2_core + 0.06), cy_w, 33.4),
                width=1.65, height=9.6, normal_axis="X", sign=sx, n_vert=1, n_horiz=2, frame_mat="dark_bronze",
            )
    for sy in (-1.0, 1.0):
        for cx_c in col_offsets:
            parts["white_stone"].add_prism((TX + cx_c, sy * t2_col, t2_z0 + 0.9), 0.52, 0.45, t2_z1 - t2_z0 - 3.2, segments=6)
        for cx_w in win_offsets:
            add_mullioned_window(
                parts, (TX + cx_w, sy * (t2_core + 0.06), 33.4),
                width=1.65, height=9.6, normal_axis="Y", sign=sy, n_vert=1, n_horiz=2, frame_mat="dark_bronze",
            )

    # Tier 2 Sweeping Oxidized-Teal Flying Pagoda Eave + Corner Ridge Beasts & Gilded Finials
    parts["dark_timber"].add_box_bounds(TX - 11.6, TX + 11.6, -11.6, 11.6, 41.3, 41.9)
    parts["teal_copper"].add_pagoda_eave(TX, TY, z_base=41.7, half_inner=9.0, half_outer=14.8, height=3.1, upturn=1.80, thickness=0.42)
    add_flying_eave_corners(parts, TX, TY, z_base=41.7, half_outer=14.8, upturn=1.80, scale=1.00)

    # =======================================================================
    # 4. TIER 3 — SETBACK BALUSTRADE + DOUBLE-EAVED PAVILION & 4-FACE CLOCKS
    #    (Z = 44.0 -> 62.5m)
    # =======================================================================
    # Openwork Stone & Oxidized-Teal Balustrade + Corner Turret Pinnacles on Tier 3 Setback Terrace
    add_openwork_tier_balustrade(parts, TX, TY, z_base=44.5, half_span=10.6, baluster_step=3.6, corner_pinnacles=True)

    t3_h = 8.8
    t3_z0, t3_z1 = 44.0, 60.4
    parts["red_brick"].add_box_bounds(TX - t3_h, TX + t3_h, -t3_h, t3_h, t3_z0, t3_z1)
    # Tatsuno white-granite belt courses framing the 4-face astronomical clock pavilion (clear behind clock dials)
    for zb, bh in ((45.2, 0.56), (47.5, 0.42), (49.8, 0.42), (54.4, 0.42), (56.6, 0.42), (58.6, 0.58)):
        parts["white_stone"].add_box_bounds(
            TX - t3_h - 0.22, TX + t3_h + 0.22,
            -t3_h - 0.22, t3_h + 0.22,
            zb, zb + bh,
        )

    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            parts["ashlar"].add_box((TX + sx * (t3_h + 0.1), sy * (t3_h + 0.1), 52.2), (2.2, 2.2, 16.4))
            for z_tb in (47.7, 52.2, 56.8):
                parts["white_stone"].add_box((TX + sx * (t3_h + 0.1), sy * (t3_h + 0.1), z_tb), (2.48, 2.48, 0.46))
            parts["teal_copper"].add_box((TX + sx * (t3_h + 0.35), sy * (t3_h + 0.35), 52.2), (0.65, 0.65, 16.6))

    clk_z = 52.2
    add_astronomical_clock(parts, (TX - t3_h - 0.25, 0.0, clk_z), "X", -1.0, radius=6.2)
    add_astronomical_clock(parts, (TX + t3_h + 0.25, 0.0, clk_z), "X", +1.0, radius=5.6)
    add_astronomical_clock(parts, (TX, -t3_h - 0.25, clk_z),      "Y", -1.0, radius=5.6)
    add_astronomical_clock(parts, (TX, +t3_h + 0.25, clk_z),      "Y", +1.0, radius=5.6)

    parts["dark_timber"].add_box_bounds(TX - 9.4, TX + 9.4, -9.4, 9.4, 59.8, 60.4)
    parts["teal_copper"].add_pagoda_eave(TX, TY, z_base=60.2, half_inner=7.4, half_outer=12.6, height=2.6, upturn=1.60, thickness=0.38)
    add_flying_eave_corners(parts, TX, TY, z_base=60.2, half_outer=12.6, upturn=1.60, scale=0.88)
    parts["teal_trim"].add_pagoda_eave(TX, TY, z_base=62.4, half_inner=6.4, half_outer=10.2, height=2.0, upturn=1.15, thickness=0.32)

    # =======================================================================
    # 5. TIER 4 — OCTAGONAL OBSERVATORY & DUAL-TIER AIRSHIP MOORING RINGS / MASTS
    #    (Z = 63.8 -> 82.0m)
    # =======================================================================
    t4_z0, t4_z1 = 63.8, 75.2
    parts["red_brick"].add_prism((TX, TY, t4_z0), 7.2, 6.8, t4_z1 - t4_z0, segments=8, rot_z=math.pi / 8.0)
    parts["white_stone"].add_prism((TX, TY, t4_z0), 7.45, 7.45, 0.65, segments=8, rot_z=math.pi / 8.0)
    parts["white_stone"].add_prism((TX, TY, 67.2), 7.30, 7.26, 0.46, segments=8, rot_z=math.pi / 8.0)
    parts["white_stone"].add_prism((TX, TY, 71.2), 7.16, 7.12, 0.46, segments=8, rot_z=math.pi / 8.0)
    parts["white_stone"].add_prism((TX, TY, t4_z1 - 0.65), 7.15, 7.15, 0.65, segments=8, rot_z=math.pi / 8.0)

    for k in range(8):
        ang = k * (math.pi / 4.0)
        ca, sa = math.cos(ang), math.sin(ang)
        add_angled_mullioned_slit(parts, TX + 6.55 * ca, TY + 6.55 * sa, 69.5, ang, width=1.85, height=8.2, n_horiz=3)
        ang_c = ang + math.pi / 8.0
        parts["iron"].add_cylinder_between(
            (TX + 7.25 * math.cos(ang_c), TY + 7.25 * math.sin(ang_c), t4_z0),
            (TX + 6.90 * math.cos(ang_c), TY + 6.90 * math.sin(ang_c), t4_z1),
            0.38, 0.32, segments=6,
        )

    parts["teal_copper"].add_octagonal_eave(TX, TY, z_base=75.0, r_inner=5.5, r_outer=9.4, height=2.2, upturn=0.75, thickness=0.34)

    # Tier 5 Upper Lantern Drum
    parts["ashlar"].add_prism((TX, TY, 76.6), 5.35, 5.10, 6.6, segments=8, rot_z=math.pi / 8.0)
    parts["teal_trim"].add_prism((TX, TY, 82.6), 5.65, 5.65, 0.72, segments=8, rot_z=math.pi / 8.0)
    for k in range(8):
        ang = k * (math.pi / 4.0)
        add_angled_mullioned_slit(parts, TX + 4.95 * math.cos(ang), TY + 4.95 * math.sin(ang), 79.8, ang, width=1.35, height=4.4, n_horiz=2)

    # Dual-Tier Duralumin Mooring Rings & 6 Truss Masts
    parts["duralumin"].add_ring_axis((TX, TY, 68.8), 9.2, 8.55, 0.55, axis="Z", segments=12)
    parts["duralumin"].add_ring_axis((TX, TY, 79.2), 6.9, 6.35, 0.48, axis="Z", segments=12)
    # Slender safety railings & perimeter amber warning lights around both airship mooring decks
    parts["duralumin"].add_ring_axis((TX, TY, 69.92), 9.22, 9.10, 0.09, axis="Z", segments=12)
    parts["duralumin"].add_ring_axis((TX, TY, 69.42), 9.20, 9.12, 0.07, axis="Z", segments=12)
    parts["duralumin"].add_ring_axis((TX, TY, 80.22), 6.92, 6.80, 0.09, axis="Z", segments=12)

    for k in range(8):
        ang = k * (math.pi / 4.0)
        ca, sa = math.cos(ang), math.sin(ang)
        parts["duralumin"].add_cylinder_between((TX + 6.8 * ca, TY + 6.8 * sa, 68.8), (TX + 8.8 * ca, TY + 8.8 * sa, 68.8), 0.20, 0.20, segments=6)
        parts["duralumin"].add_cylinder_between((TX + 5.1 * ca, TY + 5.1 * sa, 79.2), (TX + 6.6 * ca, TY + 6.6 * sa, 79.2), 0.18, 0.18, segments=6)
        # Safety railing stanchions & perimeter warning marker lights (offset +pi/8 on lower deck to clear mast roots)
        ang_p = ang + math.pi / 8.0
        cp, sp = math.cos(ang_p), math.sin(ang_p)
        # Lower deck stanchion + warning light (R = 9.15m, Z = 69.0..70.18m)
        parts["dark_bronze"].add_box((TX + 9.15 * cp, TY + 9.15 * sp, 69.52), (0.11, 0.11, 1.05))
        parts["beacon_glow"].add_box((TX + 9.15 * cp, TY + 9.15 * sp, 70.14), (0.24, 0.24, 0.24))
        # Upper deck stanchion + warning light (R = 6.85m, Z = 79.4..80.45m)
        parts["dark_bronze"].add_box((TX + 6.85 * ca, TY + 6.85 * sa, 79.82), (0.10, 0.10, 0.96))
        parts["beacon_glow"].add_box((TX + 6.85 * ca, TY + 6.85 * sa, 80.40), (0.22, 0.22, 0.22))

    # 6 Shortened (~40% trimmed) 1900s Tatsuno / Wrought-Iron Scrollwork Architectural Finial Brackets
    mast_configs = [
        (90.0,   68.8, 10.2, 3.0, 8.8),
        (-90.0,  68.8, 10.2, 3.0, 8.8),
        (45.0,   79.2,  7.6, 2.5, 6.6),
        (-45.0,  79.2,  7.6, 2.5, 6.6),
        (135.0,  79.2,  6.8, 2.2, 6.6),
        (-135.0, 79.2,  6.8, 2.2, 6.6),
    ]
    for ang_deg, z_root, reach, z_rise, r_start in mast_configs:
        rad = math.radians(ang_deg)
        dx, dy = math.cos(rad), math.sin(rad)
        p_root = (TX + r_start * dx, TY + r_start * dy, z_root)
        p_bot = (TX + (r_start - 1.15) * dx, TY + (r_start - 1.15) * dy, z_root - 3.2)
        p_top_stay = (TX + (r_start - 0.95) * dx, TY + (r_start - 0.95) * dy, z_root + 2.8)
        p_mid = (TX + (r_start + reach * 0.52) * dx, TY + (r_start + reach * 0.52) * dy, z_root + z_rise * 0.48)
        p_tip = (TX + (r_start + reach) * dx, TY + (r_start + reach) * dy, z_root + z_rise)

        # Heavy wrought-iron base corbel shoe & thickened cantilever architectural bracket
        parts["dark_bronze"].add_box(
            (TX + (r_start - 0.35) * dx, TY + (r_start - 0.35) * dy, z_root - 0.75),
            (1.65, 1.35, 2.65),
            rot_euler=(0.0, 0.0, rad),
        )
        parts["brass"].add_box(
            (TX + (r_start + 0.15) * dx, TY + (r_start + 0.15) * dy, z_root + 0.35),
            (1.25, 1.48, 0.42),
            rot_euler=(0.0, 0.0, rad),
        )
        # Main tapered wrought-iron cantilever spar + heavy lower corbel arch & upper tension scroll brace
        parts["iron"].add_cylinder_between(p_root, p_tip, 0.56, 0.28, segments=4)
        parts["iron"].add_cylinder_between(p_bot, p_mid, 0.42, 0.28, segments=4)
        parts["iron"].add_cylinder_between(p_top_stay, p_mid, 0.26, 0.18, segments=4)
        # Classic 1900s Tatsuno scrollwork brass volutes/medallions nested inside the under-bracket triangle
        for s_frac, s_zoff, s_rad in ((0.18, -1.10, 0.72), (0.36, -0.35, 0.48)):
            sc_x = TX + (r_start + reach * s_frac) * dx
            sc_y = TY + (r_start + reach * s_frac) * dy
            sc_z = z_root + z_rise * s_frac + s_zoff
            parts["brass"].add_box((sc_x, sc_y, sc_z), (s_rad * 1.45, 0.36, s_rad * 1.45), rot_euler=(0.0, math.pi / 4.0, rad))

        # 2 Bold riveted wrought-iron & brass decorative collars along the shortened finial arm
        for frac in (0.36, 0.74):
            cx_f = p_root[0] + (p_tip[0] - p_root[0]) * frac
            cy_f = p_root[1] + (p_tip[1] - p_root[1]) * frac
            cz_f = p_root[2] + (p_tip[2] - p_root[2]) * frac
            collar_s = 1.25 * (1.0 - 0.38 * frac)
            parts["brass"].add_box((cx_f, cy_f, cz_f), (collar_s * 0.55, collar_s, collar_s * 0.92), rot_euler=(0.0, 0.0, rad))

        # Sculpted 1900s brass lantern finial cup + glowing amber beacon orb + vertical finial spike
        parts["brass"].add_prism((p_tip[0], p_tip[1], p_tip[2] - 0.58), 0.52, 0.92, 0.95, segments=6)
        parts["beacon_glow"].add_lathe_profile(
            p_tip[0], p_tip[1],
            [(0.0, p_tip[2] + 0.36), (0.56, p_tip[2] + 0.68), (0.64, p_tip[2] + 1.02), (0.48, p_tip[2] + 1.34), (0.0, p_tip[2] + 1.56)],
            segments=6,
        )
        parts["brass"].add_prism((p_tip[0], p_tip[1], p_tip[2] + 1.52), 0.14, 0.02, 0.78, segments=4)

    # =======================================================================
    # 6. OXIDIZED TEAL DOME + WROUGHT-IRON AIRSHIP MOORING MAST & LIGHTNING SPIRE (Z = 83.2 -> 110.5m)
    # =======================================================================
    dome_profile = [
        (5.25, 83.2),
        (5.60, 84.8),
        (5.15, 86.8),
        (4.15, 88.8),
        (2.75, 90.6),
        (1.65, 92.2),
    ]
    parts["teal_copper"].add_lathe_profile(TX, TY, dome_profile, segments=16, rot_z=math.pi / 16.0)

    rib_profile = [dome_profile[0], dome_profile[2], dome_profile[4], dome_profile[5]]
    for k in range(8):
        ang = k * (math.pi / 4.0)
        ca, sa = math.cos(ang), math.sin(ang)
        for i in range(len(rib_profile) - 1):
            r0, z0 = rib_profile[i]
            r1, z1 = rib_profile[i + 1]
            parts["brass"].add_cylinder_between(
                (TX + (r0 + 0.18) * ca, TY + (r0 + 0.18) * sa, z0),
                (TX + (r1 + 0.18) * ca, TY + (r1 + 0.18) * sa, z1),
                0.19, 0.15, segments=4,
            )
    parts["brass"].add_ring_axis((TX, TY, 86.8), 5.30, 5.10, 0.18, axis="Z", segments=12)
    parts["brass"].add_ring_axis((TX, TY, 89.7), 3.60, 3.40, 0.16, axis="Z", segments=12)

    # Lower Circular Brass Observation Catwalk Ring encircling Dome Crown (Z = 92.1m, R = 2.95m)
    parts["brass"].add_ring_axis((TX, TY, 92.10), 2.95, 1.92, 0.20, axis="Z", segments=12)
    parts["brass"].add_ring_axis((TX, TY, 93.12), 2.96, 2.84, 0.10, axis="Z", segments=12)
    for k in range(8):
        ang = k * (math.pi / 4.0)
        ca, sa = math.cos(ang), math.sin(ang)
        # Wrought-iron diagonal brackets from dome shoulder to brass catwalk + railing stanchions
        parts["iron"].add_cylinder_between(
            (TX + 2.55 * ca, TY + 2.55 * sa, 90.35),
            (TX + 2.86 * ca, TY + 2.86 * sa, 92.05),
            0.09, 0.08, segments=4,
        )
        parts["iron"].add_cylinder_between(
            (TX + 2.90 * ca, TY + 2.90 * sa, 92.15),
            (TX + 2.90 * ca, TY + 2.90 * sa, 93.15),
            0.06, 0.06, segments=4,
        )

    # Amber-Gold Aviation Beacon Lighthouse Lantern (Z = 92.2 -> 94.8m)
    parts["beacon_glow"].add_prism((TX, TY, 92.2), 1.45, 1.35, 2.5, segments=10)
    for k in range(8):
        ang = k * (math.pi / 4.0)
        parts["brass"].add_cylinder_between(
            (TX + 1.52 * math.cos(ang), TY + 1.52 * math.sin(ang), 92.1),
            (TX + 1.42 * math.cos(ang), TY + 1.42 * math.sin(ang), 94.8),
            0.10, 0.09, segments=4,
        )
    parts["brass"].add_prism((TX, TY, 94.7), 1.85, 1.42, 0.55, segments=8)

    # Monumental Circular Brass Observation Gallery Ring crowning the Lantern / Mooring Mast Spire Base (Z = 94.95m, R = 3.45m)
    parts["dark_bronze"].add_ring_axis((TX, TY, 94.68), 3.28, 1.65, 0.24, axis="Z", segments=14)
    parts["brass"].add_ring_axis((TX, TY, 94.96), 3.45, 1.58, 0.30, axis="Z", segments=14)
    parts["brass"].add_ring_axis((TX, TY, 96.12), 3.44, 3.26, 0.14, axis="Z", segments=14)
    for k in range(8):
        ang = k * (math.pi / 4.0)
        ca, sa = math.cos(ang), math.sin(ang)
        # Wrought-iron corbel brackets supporting the brass observation gallery ring
        parts["iron"].add_cylinder_between(
            (TX + 1.50 * ca, TY + 1.50 * sa, 92.65),
            (TX + 3.22 * ca, TY + 3.22 * sa, 94.78),
            0.12, 0.09, segments=4,
        )
        # Gallery balustrade stanchions + warm perimeter beacon lamps on cardinal/intercardinal piers
        parts["iron"].add_cylinder_between(
            (TX + 3.35 * ca, TY + 3.35 * sa, 95.08),
            (TX + 3.35 * ca, TY + 3.35 * sa, 96.22),
            0.075, 0.075, segments=4,
        )
        parts["beacon_glow"].add_box((TX + 3.35 * ca, TY + 3.35 * sa, 96.36), (0.24, 0.24, 0.24))

    # Tall Intricate Wrought-Iron Open-Lattice Airship Mooring Mast (Z = 95.1 -> 105.5m, 3 bold X-braced bays)
    mast_levels = [
        (95.1, 1.32),
        (98.55, 1.05),
        (102.0, 0.78),
        (105.5, 0.52),
    ]
    # 4 corner wrought-iron lattice legs + horizontal girths + X-bracing diagonals
    for li in range(len(mast_levels) - 1):
        z0, r0 = mast_levels[li]
        z1, r1 = mast_levels[li + 1]
        pts0 = [(TX + r0 * math.cos(math.pi / 4.0 + k * math.pi / 2.0), TY + r0 * math.sin(math.pi / 4.0 + k * math.pi / 2.0), z0) for k in range(4)]
        pts1 = [(TX + r1 * math.cos(math.pi / 4.0 + k * math.pi / 2.0), TY + r1 * math.sin(math.pi / 4.0 + k * math.pi / 2.0), z1) for k in range(4)]
        for k in range(4):
            kn = (k + 1) % 4
            # Main corner leg
            parts["iron"].add_cylinder_between(pts0[k], pts1[k], 0.11, 0.095, segments=4)
            # Upper horizontal girth beam
            parts["iron"].add_cylinder_between(pts1[k], pts1[kn], 0.075, 0.075, segments=4)
            # Crisp X-bracing diagonals on each bay face
            parts["iron"].add_cylinder_between(pts0[k], pts1[kn], 0.055, 0.055, segments=4)
            parts["iron"].add_cylinder_between(pts0[kn], pts1[k], 0.055, 0.055, segments=4)

    # Central duralumin airship winch column & nose-cone mooring collar
    parts["duralumin"].add_prism((TX, TY, 95.1), 0.34, 0.24, 10.6, segments=6)
    parts["brass"].add_prism((TX, TY, 105.3), 0.88, 0.42, 0.95, segments=8)
    parts["brass"].add_ring_axis((TX, TY, 105.55), 1.08, 0.72, 0.22, axis="Z", segments=12)

    # Upper Circular Brass Observation & Airship Docking Catwalk Ring (Z = 100.4m, R = 2.18m)
    parts["brass"].add_ring_axis((TX, TY, 100.40), 2.18, 1.18, 0.18, axis="Z", segments=12)
    parts["brass"].add_ring_axis((TX, TY, 101.35), 2.20, 2.08, 0.09, axis="Z", segments=12)
    for k in range(8):
        ang = k * (math.pi / 4.0)
        ca, sa = math.cos(ang), math.sin(ang)
        parts["iron"].add_cylinder_between(
            (TX + 1.08 * ca, TY + 1.08 * sa, 98.5),
            (TX + 2.08 * ca, TY + 2.08 * sa, 100.35),
            0.07, 0.06, segments=4,
        )
        parts["iron"].add_cylinder_between(
            (TX + 2.14 * ca, TY + 2.14 * sa, 100.45),
            (TX + 2.14 * ca, TY + 2.14 * sa, 101.38),
            0.05, 0.05, segments=4,
        )
        if k % 2 == 0:
            parts["beacon_glow"].add_box((TX + 2.14 * ca, TY + 2.14 * sa, 101.52), (0.24, 0.24, 0.24))

    # Gilded Weathervane Cross-Arms & Lightning-Rod Spire (Z = 106.2 -> 110.5m)
    wv_z = 106.5
    parts["brass"].add_cylinder_between((TX - 1.9, TY, wv_z), (TX + 1.9, TY, wv_z), 0.065, 0.065, segments=4)
    parts["brass"].add_cylinder_between((TX, TY - 1.9, wv_z), (TX, TY + 1.9, wv_z), 0.065, 0.065, segments=4)
    for dx, dy in ((-1.95, 0), (1.95, 0), (0, -1.95), (0, 1.95)):
        parts["brass"].add_box((TX + dx, TY + dy, wv_z), (0.26, 0.26, 0.26), rot_euler=(0.0, 0.0, math.pi / 4.0))
    # Lightning-rod mast shaft with 3 gilded collector rings
    parts["brass"].add_prism((TX, TY, 106.2), 0.22, 0.04, 3.0, segments=6)
    for zr, rr in ((107.1, 0.78), (107.75, 0.58), (108.35, 0.40)):
        parts["brass"].add_ring_axis((TX, TY, zr), rr, rr - 0.11, 0.11, axis="Z", segments=8)

    # Prominent Glowing Top Aviation Beacon Sphere & Lightning Tip (Z = 108.6 -> 110.5m)
    parts["beacon_glow"].add_lathe_profile(
        TX, TY,
        [(0.0, 108.55), (0.52, 108.82), (0.72, 109.25), (0.52, 109.68), (0.0, 109.95)],
        segments=10,
    )
    parts["brass"].add_prism((TX, TY, 109.90), 0.08, 0.015, 0.60, segments=4)

    # =======================================================================
    # Finalize Single Unified Multi-Material Mesh (UV Cleanup, Weld, Draw-Call Reduction)
    # =======================================================================
    combined_bm = bmesh.new()
    used_materials = []
    uv_scale = 0.25

    for mat_name, builder in unique_builders.items():
        bm_part = builder.bm
        if len(bm_part.verts) == 0 or len(bm_part.faces) == 0:
            bm_part.free()
            continue
        # Clean redundant vertices & degenerate geometry per material bucket before merging
        bmesh.ops.remove_doubles(bm_part, verts=bm_part.verts[:], dist=1e-4)
        bmesh.ops.dissolve_degenerate(bm_part, edges=bm_part.edges[:], dist=1e-4)
        bmesh.ops.recalc_face_normals(bm_part, faces=bm_part.faces[:])

        mat_idx = len(used_materials)
        used_materials.append(builder.material)

        # Copy cleaned geometry into combined_bm with assigned material_index
        vert_map = [combined_bm.verts.new(v.co) for v in bm_part.verts]
        bm_part.verts.index_update()
        for f in bm_part.faces:
            try:
                nf = combined_bm.faces.new([vert_map[v.index] for v in f.verts])
                nf.material_index = mat_idx
            except ValueError:
                pass
        bm_part.free()

    combined_bm.normal_update()
    # Generate clean, continuous triplanar box-projected UVMap on unified mesh
    uv_layer = combined_bm.loops.layers.uv.new("UVMap")
    for face in combined_bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * uv_scale, co.y * uv_scale
            elif ax >= ay and ax >= az:
                u, v = co.y * uv_scale, co.z * uv_scale
            else:
                u, v = co.x * uv_scale, co.z * uv_scale
            loop[uv_layer].uv = (u, v)

    mesh = bpy.data.meshes.new("ImperialTower_Mesh")
    combined_bm.to_mesh(mesh)
    combined_bm.free()

    for mat in used_materials:
        mesh.materials.append(mat)

    tower_obj = bpy.data.objects.new("ImperialTower", mesh)
    col.objects.link(tower_obj)
    objs = [tower_obj]

    total_verts = len(mesh.vertices)
    total_faces = len(mesh.polygons)

    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))
    for v in mesh.vertices:
        co = v.co
        min_co.x = min(min_co.x, co.x)
        min_co.y = min(min_co.y, co.y)
        min_co.z = min(min_co.z, co.z)
        max_co.x = max(max_co.x, co.x)
        max_co.y = max(max_co.y, co.y)
        max_co.z = max(max_co.z, co.z)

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
    degen_faces = sum(1 for poly in mesh.polygons if poly.area < 1e-6)
    empty_slots = sum(1 for m in mesh.materials if m is None)
    missing_uv = 0 if len(mesh.uv_layers) > 0 else 1

    print("=== ImperialTower.glb ROUND 16 VISUAL AUDIT POLISH SUMMARY ===")
    print(f"Nodes:     {len(objs)} (unified multi-material MeshInstance3D)")
    print(f"Materials: {len(mesh.materials)} (empty_slots={empty_slots})")
    print(f"Health:    degen_faces={degen_faces}, missing_uv={missing_uv}, scale_ok={tower_obj.scale == Vector((1,1,1))}")
    print(f"Bridge3C:  min_x={min_co.x:.2f}m (world {175.0 + min_co.x:.2f}m <= 126.80m)")
    print(f"Vertices:  {total_verts}")
    print(f"Faces:     {total_faces}")
    print(f"BBox Min:  ({min_co.x:.2f}, {min_co.y:.2f}, {min_co.z:.2f})")
    print(f"BBox Max:  ({max_co.x:.2f}, {max_co.y:.2f}, {max_co.z:.2f})")
    print(f"File Size: {size_bytes} bytes ({size_bytes / 1024.0:.1f} KB / {size_bytes / (1024.0 * 1024.0):.3f} MB)")
    print(f"Output:    {OUTPUT_GLB}")


if __name__ == "__main__":
    build_imperial_tower()
