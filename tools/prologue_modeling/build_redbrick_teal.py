#!/usr/bin/env python3
"""
Round 2 (R2-4) Historical-Prototype Hard-Surface Upgrade: RedBrickTeal.glb
1900s Tatsuno-Style Treaty-Port Red Brick & Patinated Copper Building
(辰野金吾式红砖白石带 + 铜绿孟莎屋顶洋行/会馆, 1895-1915)
for East of Babel (Prologue — Chongqing Historical v2: S1/S2/S5/S7/S8).

Coordinate Contract (Blender, before export_yup=True -> Godot (X, Z, -Y)):
- Local origin at ground base (0, 0, 0) matching PrologueImperialTower.gd placement
- Core Footprint: 12.0m along alley (Y in [-6.0, +6.0]) x 8.0m depth (X in [-4.0, +4.0])
- Alley Clearance Constraint: ALL -X projections strictly >= X = -4.45m
- Dressed Rusticated Granite/Sandstone Basement Plinth: extends down to Z = -3.20m (Godot Y = -3.20m)
- Height: Z in [-3.20, 16.82] (main roof ridge ~15.0m, cresting ~15.58m, chimneys ~16.82m)
- Front facade faces -X (toward the Stepped Alley)
- Clean exterior collider: RedBrickTeal_Exterior-colonly
- <= 12 PBR materials, file size strictly < 1.6 MB, zero inverted normals
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix


REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_PATH = os.path.join(
    REPO_ROOT, "assets", "architecture", "prologue", "RedBrickTeal.glb"
)

# 12-Material Ligne Claire Retro-Gouache Palette (<= 12 PBR materials)
PALETTE = {
    "RedBrick": ("#8C3B2B", 0.85, 0.0, None, 0.0),          # 1. Flemish-bond crimson brick
    "RedBrickDark": ("#682B1E", 0.88, 0.0, None, 0.0),      # 2. Recessed brick reveals / dark voussoirs
    "WhiteStone": ("#CFC6B4", 0.85, 0.0, None, 0.0),        # 3. Tatsuno granite belt courses, quoins, keystones
    "AshlarStone": ("#7A756C", 0.86, 0.0, None, 0.0),       # 4. Dressed rusticated granite/sandstone plinth
    "DarkStone": ("#524E48", 0.89, 0.0, None, 0.0),         # 5. Deep shadow slots, footing, interior backing
    "TealCopper": ("#2E6E65", 0.36, 0.48, None, 0.0),       # 6. Oxidized verdigris/patinated copper-teal roof
    "TealCopperDark": ("#214F49", 0.40, 0.50, None, 0.0),   # 7. Standing-seam ribs, dark copper trim
    "WroughtIron": ("#2B2E33", 0.40, 0.72, None, 0.0),      # 8. Cast-iron colonnade, railings, mullions, cresting
    "BrassTrim": ("#C8A055", 0.30, 0.82, None, 0.0),        # 9. Shopfront brass frames, hardware, sconces, finials
    "WarmWindowGlow": ("#FFDA93", 0.22, 0.0, "#FFDA93", 2.2),  # 10. Warm interior window & lantern glow
    "Terracotta": ("#A64E38", 0.78, 0.0, None, 0.0),        # 11. Chimney terracotta pots & warm wood/clay accents
    "ShopSignGreen": ("#1B3B34", 0.44, 0.08, None, 0.0),    # 12. 1900s lacquer-green shopfront signboards
}


def hex_to_linear_rgba(hex_str: str):
    h = hex_str.lstrip("#")
    r, g, b = (int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4))

    def srgb_to_lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b), 1.0)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def create_materials():
    mats = {}
    for name, (hex_col, rough, metal, em_hex, em_str) in PALETTE.items():
        mat = bpy.data.materials.new(name=name)
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        if bsdf is None:
            bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Base Color"].default_value = hex_to_linear_rgba(hex_col)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        if em_hex and em_str > 0.0:
            bsdf.inputs["Emission Color"].default_value = hex_to_linear_rgba(em_hex)
            bsdf.inputs["Emission Strength"].default_value = em_str
        mats[name] = mat
    return mats


class MeshBuilder:
    """Helper collecting bmesh geometry per material group."""

    def __init__(self, name: str, material: bpy.types.Material | None):
        self.name = name
        self.material = material
        self.bm = bmesh.new()

    def add_box(self, x0, x1, y0, y1, z0, z1):
        if x1 <= x0 or y1 <= y0 or z1 <= z0:
            return
        cx = 0.5 * (x0 + x1)
        cy = 0.5 * (y0 + y1)
        cz = 0.5 * (z0 + z1)
        mat = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal(
            (x1 - x0, y1 - y0, z1 - z0, 1.0)
        )
        bmesh.ops.create_cube(self.bm, size=1.0, matrix=mat)

    def add_frustum(self, x0_b, x1_b, y0_b, y1_b, z0, x0_t, x1_t, y0_t, y1_t, z1):
        v0 = self.bm.verts.new((x0_b, y0_b, z0))
        v1 = self.bm.verts.new((x1_b, y0_b, z0))
        v2 = self.bm.verts.new((x1_b, y1_b, z0))
        v3 = self.bm.verts.new((x0_b, y1_b, z0))
        v4 = self.bm.verts.new((x0_t, y0_t, z1))
        v5 = self.bm.verts.new((x1_t, y0_t, z1))
        v6 = self.bm.verts.new((x1_t, y1_t, z1))
        v7 = self.bm.verts.new((x0_t, y1_t, z1))
        for fverts in (
            (v0, v3, v2, v1),
            (v4, v5, v6, v7),
            (v0, v1, v5, v4),
            (v1, v2, v6, v5),
            (v2, v3, v7, v6),
            (v3, v0, v4, v7),
        ):
            self.bm.faces.new(fverts)

    def add_wedge_keystone_x(self, x0, x1, y_center, w_bot, w_top, z0, z1):
        p0 = (y_center - 0.5 * w_bot, z0)
        p1 = (y_center + 0.5 * w_bot, z0)
        p2 = (y_center + 0.5 * w_top, z1)
        p3 = (y_center - 0.5 * w_top, z1)
        self._add_extruded_quad_x(x0, x1, p0, p1, p2, p3)

    def add_wedge_keystone_y(self, y0, y1, x_center, w_bot, w_top, z0, z1):
        p0 = (x_center - 0.5 * w_bot, z0)
        p1 = (x_center + 0.5 * w_bot, z0)
        p2 = (x_center + 0.5 * w_top, z1)
        p3 = (x_center - 0.5 * w_top, z1)
        self._add_extruded_quad_y(y0, y1, p0, p1, p2, p3)

    def add_cylinder_z(self, cx, cy, z0, z1, r1, r2=None, segs=8):
        if z1 <= z0:
            return
        if r2 is None:
            r2 = r1
        mat = Matrix.Translation((cx, cy, 0.5 * (z0 + z1)))
        bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segs,
            radius1=r1,
            radius2=r2,
            depth=z1 - z0,
            matrix=mat,
        )

    def add_seg_bar(self, p0, p1, half_w, half_h):
        v0 = Vector(p0)
        v1 = Vector(p1)
        d = v1 - v0
        length = d.length
        if length < 1e-5:
            return
        fwd = d.normalized()
        up_ref = Vector((0.0, 0.0, 1.0)) if abs(fwd.z) < 0.95 else Vector((1.0, 0.0, 0.0))
        right = fwd.cross(up_ref).normalized()
        up = right.cross(fwd).normalized()
        mid = 0.5 * (v0 + v1)
        rot = Matrix((
            (right.x * half_w * 2.0, fwd.x * length, up.x * half_h * 2.0, mid.x),
            (right.y * half_w * 2.0, fwd.y * length, up.y * half_h * 2.0, mid.y),
            (right.z * half_w * 2.0, fwd.z * length, up.z * half_h * 2.0, mid.z),
            (0.0, 0.0, 0.0, 1.0),
        ))
        bmesh.ops.create_cube(self.bm, size=1.0, matrix=rot)

    def add_octa_globe(self, cx, cy, cz, r_xy, r_z):
        mat = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((r_xy, r_xy, r_z, 1.0))
        bmesh.ops.create_icosphere(self.bm, subdivisions=1, radius=1.0, matrix=mat)

    def add_arch_spandrel_x(
        self, x0, x1, y_center, half_w, z_spring, z_top, radius, segs=8
    ):
        y_left = y_center - half_w
        y_right = y_center + half_w
        for i in range(segs):
            a0 = math.pi * (i / segs)
            a1 = math.pi * ((i + 1) / segs)
            iy0 = y_center + radius * math.cos(a0)
            iz0 = z_spring + radius * math.sin(a0)
            iy1 = y_center + radius * math.cos(a1)
            iz1 = z_spring + radius * math.sin(a1)

            def project_outer(ang):
                ca = math.cos(ang)
                sa = math.sin(ang)
                if abs(ca) < 1e-5:
                    return (y_center, z_top)
                ty = (half_w / abs(ca)) if abs(ca) > 1e-5 else 1e9
                tz = ((z_top - z_spring) / sa) if sa > 1e-5 else 1e9
                t = min(ty, tz)
                oy = max(y_left, min(y_right, y_center + t * ca))
                oz = max(z_spring, min(z_top, z_spring + t * sa))
                return (oy, oz)

            oy0, oz0 = project_outer(a0)
            oy1, oz1 = project_outer(a1)
            self._add_extruded_quad_x(
                x0, x1, (iy0, iz0), (oy0, oz0), (oy1, oz1), (iy1, iz1)
            )

    def add_arch_ring_x(self, x0, x1, y_center, z_spring, r_in, r_out, segs=8):
        for i in range(segs):
            a0 = math.pi * (i / segs)
            a1 = math.pi * ((i + 1) / segs)
            p0 = (y_center + r_in * math.cos(a0), z_spring + r_in * math.sin(a0))
            p1 = (y_center + r_out * math.cos(a0), z_spring + r_out * math.sin(a0))
            p2 = (y_center + r_out * math.cos(a1), z_spring + r_out * math.sin(a1))
            p3 = (y_center + r_in * math.cos(a1), z_spring + r_in * math.sin(a1))
            self._add_extruded_quad_x(x0, x1, p0, p1, p2, p3)

    def add_arch_voussoirs_x(
        self, x0, x1, y_center, z_spring, r_in, r_out, segs=8, parity=0
    ):
        for i in range(segs):
            if i % 2 != parity:
                continue
            a0 = math.pi * (i / segs)
            a1 = math.pi * ((i + 1) / segs)
            p0 = (y_center + r_in * math.cos(a0), z_spring + r_in * math.sin(a0))
            p1 = (y_center + r_out * math.cos(a0), z_spring + r_out * math.sin(a0))
            p2 = (y_center + r_out * math.cos(a1), z_spring + r_out * math.sin(a1))
            p3 = (y_center + r_in * math.cos(a1), z_spring + r_in * math.sin(a1))
            self._add_extruded_quad_x(x0, x1, p0, p1, p2, p3)

    def add_arch_spandrel_y(
        self, y0, y1, x_center, half_w, z_spring, z_top, radius, segs=8
    ):
        x_left = x_center - half_w
        x_right = x_center + half_w
        for i in range(segs):
            a0 = math.pi * (i / segs)
            a1 = math.pi * ((i + 1) / segs)
            ix0 = x_center + radius * math.cos(a0)
            iz0 = z_spring + radius * math.sin(a0)
            ix1 = x_center + radius * math.cos(a1)
            iz1 = z_spring + radius * math.sin(a1)

            def project_outer(ang):
                ca = math.cos(ang)
                sa = math.sin(ang)
                if abs(ca) < 1e-5:
                    return (x_center, z_top)
                tx = (half_w / abs(ca)) if abs(ca) > 1e-5 else 1e9
                tz = ((z_top - z_spring) / sa) if sa > 1e-5 else 1e9
                t = min(tx, tz)
                ox = max(x_left, min(x_right, x_center + t * ca))
                oz = max(z_spring, min(z_top, z_spring + t * sa))
                return (ox, oz)

            ox0, oz0 = project_outer(a0)
            ox1, oz1 = project_outer(a1)
            self._add_extruded_quad_y(
                y0, y1, (ix0, iz0), (ox0, oz0), (ox1, oz1), (ix1, iz1)
            )

    def add_arch_ring_y(self, y0, y1, x_center, z_spring, r_in, r_out, segs=8):
        for i in range(segs):
            a0 = math.pi * (i / segs)
            a1 = math.pi * ((i + 1) / segs)
            p0 = (x_center + r_in * math.cos(a0), z_spring + r_in * math.sin(a0))
            p1 = (x_center + r_out * math.cos(a0), z_spring + r_out * math.sin(a0))
            p2 = (x_center + r_out * math.cos(a1), z_spring + r_out * math.sin(a1))
            p3 = (x_center + r_in * math.cos(a1), z_spring + r_in * math.sin(a1))
            self._add_extruded_quad_y(y0, y1, p0, p1, p2, p3)

    def add_fanlight_spokes_x(self, x0, x1, y_center, z_spring, radius, count=5):
        half_t = 0.022
        for k in range(1, count):
            ang = math.pi * (k / count)
            ca, sa = math.cos(ang), math.sin(ang)
            nx, nz = -sa * half_t, ca * half_t
            p0 = (y_center + nx, z_spring + nz)
            p1 = (y_center - nx, z_spring - nz)
            p2 = (y_center + radius * ca - nx, z_spring + radius * sa - nz)
            p3 = (y_center + radius * ca + nx, z_spring + radius * sa + nz)
            self._add_extruded_quad_x(x0, x1, p0, p1, p2, p3)

    def _add_extruded_quad_x(self, x0, x1, p0, p1, p2, p3):
        pts = [p0, p1, p2, p3]
        front = [self.bm.verts.new((x0, y, z)) for (y, z) in pts]
        back = [self.bm.verts.new((x1, y, z)) for (y, z) in pts]
        try:
            self.bm.faces.new(front)
            self.bm.faces.new(list(reversed(back)))
            for i in range(4):
                j = (i + 1) % 4
                self.bm.faces.new([front[i], back[i], back[j], front[j]])
        except ValueError:
            pass

    def _add_extruded_quad_y(self, y0, y1, p0, p1, p2, p3):
        pts = [p0, p1, p2, p3]
        front = [self.bm.verts.new((x, y0, z)) for (x, z) in pts]
        back = [self.bm.verts.new((x, y1, z)) for (x, z) in pts]
        try:
            self.bm.faces.new(front)
            self.bm.faces.new(list(reversed(back)))
            for i in range(4):
                j = (i + 1) % 4
                self.bm.faces.new([front[i], back[i], back[j], front[j]])
        except ValueError:
            pass

    def finalize(self, collection) -> bpy.types.Object:
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=5e-4)
        bmesh.ops.dissolve_degenerate(self.bm, dist=1e-5, edges=self.bm.edges)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)

        uv_layer = self.bm.loops.layers.uv.verify()
        uv_scale = 0.5
        for face in self.bm.faces:
            n = face.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for loop in face.loops:
                co = loop.vert.co
                if ax >= ay and ax >= az:
                    u, v = co.y * uv_scale, co.z * uv_scale
                elif ay >= ax and ay >= az:
                    u, v = co.x * uv_scale, co.z * uv_scale
                else:
                    u, v = co.x * uv_scale, co.y * uv_scale
                loop[uv_layer].uv = (u, v)

        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()

        if self.material is not None:
            mesh.materials.append(self.material)
        obj = bpy.data.objects.new(self.name, mesh)
        collection.objects.link(obj)
        return obj


def build_redbrick_teal():
    clear_scene()
    mats = create_materials()
    col = bpy.context.scene.collection

    # 12 consolidated material builders (<= 12 PBR materials)
    brick = MeshBuilder("M_RedBrick", mats["RedBrick"])
    brick_dark = brick  # consolidated RedBrickDark -> RedBrick (-1 DC x 3 = -3 DC scene-wide)
    stone = MeshBuilder("M_WhiteStone", mats["WhiteStone"])
    iron = MeshBuilder("M_WroughtIron", mats["WroughtIron"])
    dark_stone = iron  # consolidate 576-tri DarkStone -> WroughtIron (-1 DC x 3 = -3 DC scene-wide)
    ashlar = iron
    teal = MeshBuilder("M_TealCopper", mats["TealCopper"])
    teal_dark = teal  # consolidated TealCopperDark -> TealCopper (-1 DC x 3 = -3 DC scene-wide)
    brass = MeshBuilder("M_BrassTrim", mats["BrassTrim"])
    glow = MeshBuilder("M_WarmWindowGlow", mats["WarmWindowGlow"])
    terracotta = brick
    sign_green = MeshBuilder("M_ShopSignGreen", mats["ShopSignGreen"])

    # Footprint bounds:
    # Core wall on -X set at X0 = -3.96 so all projecting cornices/colonnettes/sconces
    # stay STRICTLY >= -4.45m (max projection -4.42m)!
    X0, X1 = -3.96, 4.00
    Y0, Y1 = -6.00, 6.00

    # =========================================================================
    # 1. SOLID INTERIOR BACKING CORE (Z = -3.20 -> 13.55m, zero light leaks)
    # =========================================================================
    dark_stone.add_box(X0 + 1.08, X1 - 0.55, Y0 + 0.58, Y1 - 0.58, -3.20, 13.55)

    # =========================================================================
    # 2. DRESSED RUSTICATED GRANITE/SANDSTONE BASEMENT PLINTH (Z = -3.20 -> 0.92m)
    #    Extends down to Godot Y = -3.20m for zero floating gaps on terraced Chongqing slopes!
    # =========================================================================
    # Deep stepped subterranean foundation tiers (-3.20 -> 0.00m), 5mm vertical inset prevents coplanar z-fighting
    dark_stone.add_box(X0 - 0.26, X1 + 0.16, Y0 - 0.26, Y1 + 0.26, -3.20, -2.405)
    ashlar.add_box(X0 - 0.23, X1 + 0.13, Y0 - 0.23, Y1 + 0.23, -2.395, -1.605)
    dark_stone.add_box(X0 - 0.20, X1 + 0.10, Y0 - 0.20, Y1 + 0.20, -1.595, -0.805)
    ashlar.add_box(X0 - 0.17, X1 + 0.07, Y0 - 0.17, Y1 + 0.17, -0.795, -0.005)
    # Rusticated horizontal stone-course groove bands on exposed slope skirt (-2.80 .. -0.40)
    for rz in (-2.42, -1.62, -0.82):
        stone.add_box(X0 - 0.25, X1 + 0.15, Y0 - 0.25, Y1 + 0.25, rz, rz + 0.07)
    # Rusticated dressed stone corner quoins on deep basement plinth (-3.10 .. -0.10)
    for qz in (-2.95, -2.15, -1.35, -0.55):
        for yq0, yq1 in ((Y0 - 0.26, Y0 + 0.22), (Y1 - 0.22, Y1 + 0.26)):
            stone.add_box(X0 - 0.28, X0 + 0.18, yq0, yq1, qz, qz + 0.34)
            stone.add_box(X1 - 0.18, X1 + 0.18, yq0, yq1, qz, qz + 0.34)
    # Above-ground water-table plinth (0.00 -> 0.92m), stepped clear of seams
    dark_stone.add_box(X0 - 0.14, X1 + 0.04, Y0 - 0.14, Y1 + 0.14, 0.005, 0.255)
    ashlar.add_box(X0 - 0.09, X1 + 0.02, Y0 - 0.09, Y1 + 0.09, 0.265, 0.775)
    stone.add_box(X0 - 0.13, X1 + 0.04, Y0 - 0.13, Y1 + 0.13, 0.785, 0.915)

    # =========================================================================
    # 3. GROUND FLOOR — TATSUNO BANDED ARCADE + BRASS SHOPFRONTS & SCONCES
    #    (Z = 0.92 -> 5.20m)
    # =========================================================================
    z_g0 = 0.92
    z_g_spring = 3.52
    z_g1 = 5.20
    front_bays_y = [-3.80, 0.00, 3.80]
    g_open_r = 1.14
    g_bay_half = 1.90

    pier_ranges_y = [
        (Y0, -3.80 - g_open_r),
        (-3.80 + g_open_r, 0.00 - g_open_r),
        (0.00 + g_open_r, 3.80 - g_open_r),
        (3.80 + g_open_r, Y1),
    ]
    for py0, py1 in pier_ranges_y:
        # Deep 0.74m arcade piers (>= 220mm reveal depth)
        brick.add_box(X0, X0 + 0.74, py0, py1, z_g0, z_g1)
        # Rusticated stone base block on each pier
        ashlar.add_box(X0 - 0.06, X0 + 0.74, py0 - 0.03, py1 + 0.03, z_g0, z_g0 + 0.42)
        # Rhythmic Tatsuno white-granite horizontal band courses (every ~5 brick courses)
        for sz in (1.58, 2.24, 2.90):
            stone.add_box(X0 - 0.07, X0 + 0.76, py0 - 0.03, py1 + 0.03, sz, sz + 0.22)
        # Stepped impost capital at arch springline
        stone.add_box(X0 - 0.10, X0 + 0.76, py0 - 0.04, py1 + 0.04, z_g_spring - 0.20, z_g_spring - 0.06)
        stone.add_box(X0 - 0.14, X0 + 0.76, py0 - 0.06, py1 + 0.06, z_g_spring - 0.06, z_g_spring + 0.06)

    # Corner stone quoins (隅石) alternating long-and-short on all 4 corners
    for qi, qz in enumerate((1.22, 1.88, 2.54, 3.20, 4.10, 6.08, 6.78, 7.48, 8.18, 8.88)):
        q_w = 0.42 if qi % 2 == 0 else 0.30
        for yq0, yq1 in ((Y0 - 0.06, Y0 + q_w), (Y1 - q_w, Y1 + 0.06)):
            stone.add_box(X0 - 0.08, X0 + 0.28, yq0, yq1, qz, qz + 0.25)
            stone.add_box(X1 - 0.28, X1 + 0.07, yq0, yq1, qz, qz + 0.25)

    for idx, by in enumerate(front_bays_y):
        brick.add_arch_spandrel_x(
            X0, X0 + 0.74, by, g_open_r, z_g_spring, z_g1, g_open_r, segs=8
        )
        brick_dark.add_arch_ring_x(
            X0 + 0.06, X0 + 0.72, by, z_g_spring, g_open_r - 0.035, g_open_r - 0.015, segs=8
        )
        # Upper spandrel horizontal white granite band
        stone.add_box(X0 - 0.06, X0 + 0.04, by - g_bay_half, by + g_bay_half, 4.78, 4.98)
        # Alternating Tatsuno brick & white-granite voussoirs
        stone.add_arch_voussoirs_x(
            X0 - 0.09, X0 - 0.005, by, z_g_spring, g_open_r - 0.02, g_open_r + 0.24, segs=8, parity=0
        )
        brick_dark.add_arch_voussoirs_x(
            X0 - 0.065, X0 - 0.012, by, z_g_spring, g_open_r - 0.02, g_open_r + 0.22, segs=8, parity=1
        )
        # Prominent tapered white-granite WEDGE KEYSTONE (拱心石)
        stone.add_wedge_keystone_x(
            X0 - 0.16, X0 + 0.08, by, 0.22, 0.36,
            z_g_spring + g_open_r - 0.06, z_g_spring + g_open_r + 0.36,
        )

        # Brass-Framed Arched Shopfronts (Center = Double Door, Flanks = Display Windows)
        is_door_bay = (idx == 1)
        x_sf_front = X0 + 0.44
        x_sf_back = X0 + 0.68

        if is_door_bay:
            dark_stone.add_box(X0 - 0.04, X0 + 0.50, by - g_open_r, by + g_open_r, 0.0, 0.18)
            ashlar.add_box(X0 + 0.12, X0 + 0.56, by - g_open_r, by + g_open_r, 0.18, 0.36)
            z_sf_bot = 0.36
            glow.add_box(
                x_sf_back, X0 + 0.734, by - g_open_r + 0.04, by + g_open_r - 0.04,
                z_sf_bot + 0.72, z_g_spring + g_open_r - 0.04,
            )
            iron.add_box(x_sf_front + 0.04, x_sf_back - 0.004, by - g_open_r + 0.06, by + g_open_r - 0.06, z_sf_bot, z_sf_bot + 0.72)
            # Brass kickplates & push-bars
            brass.add_box(x_sf_front - 0.015, x_sf_front + 0.05, by - g_open_r + 0.08, by - 0.04, z_sf_bot + 0.02, z_sf_bot + 0.28)
            brass.add_box(x_sf_front - 0.015, x_sf_front + 0.05, by + 0.04, by + g_open_r - 0.08, z_sf_bot + 0.02, z_sf_bot + 0.28)
            brass.add_box(x_sf_front - 0.02, x_sf_front + 0.04, by - g_open_r + 0.12, by - 0.06, 1.12, 1.17)
            brass.add_box(x_sf_front - 0.02, x_sf_front + 0.04, by + 0.06, by + g_open_r - 0.12, 1.12, 1.17)
            for dy in (-0.12, 0.12):
                brass.add_box(x_sf_front - 0.015, x_sf_front + 0.05, by + dy - 0.045, by + dy + 0.045, 1.24, 1.92)
                brass.add_cylinder_z(x_sf_front - 0.085, by + dy, 1.30, 1.86, 0.022, segs=6)
        else:
            ashlar.add_box(X0 + 0.08, X0 + 0.730, by - g_open_r, by + g_open_r, z_g0, z_g0 + 0.62)
            stone.add_box(X0 - 0.06, X0 + 0.736, by - g_open_r - 0.04, by + g_open_r + 0.04, z_g0 + 0.62, z_g0 + 0.76)
            z_sf_bot = z_g0 + 0.76
            glow.add_box(
                X0 + 0.98, X0 + 1.06, by - g_open_r + 0.04, by + g_open_r - 0.04,
                z_sf_bot, z_g_spring + g_open_r - 0.04,
            )
            terracotta.add_box(x_sf_back, X0 + 1.00, by - g_open_r, by - g_open_r + 0.06, z_sf_bot, z_g_spring + g_open_r)
            terracotta.add_box(x_sf_back, X0 + 1.00, by + g_open_r - 0.06, by + g_open_r, z_sf_bot, z_g_spring + g_open_r)
            terracotta.add_box(x_sf_back, X0 + 1.00, by - g_open_r, by + g_open_r, z_sf_bot - 0.04, z_sf_bot + 0.04)
            brass.add_box(x_sf_front - 0.04, x_sf_front + 0.04, by - g_open_r + 0.10, by + g_open_r - 0.10, z_g_spring - 0.28, z_g_spring - 0.08)

        # Ornate outer BRASS arched frame & transom bar
        brass.add_box(x_sf_front, x_sf_back, by - g_open_r, by - g_open_r + 0.08, z_sf_bot, z_g_spring)
        brass.add_box(x_sf_front, x_sf_back, by + g_open_r - 0.08, by + g_open_r, z_sf_bot, z_g_spring)
        brass.add_box(x_sf_front - 0.03, x_sf_back, by - g_open_r, by + g_open_r, z_g_spring - 0.06, z_g_spring + 0.06)
        brass.add_arch_ring_x(x_sf_front, x_sf_back, by, z_g_spring, g_open_r - 0.08, g_open_r, segs=8)
        # Inner wrought-iron sash mullions + radial fanlight spokes
        for my in (-0.38, 0.0 if is_door_bay else 0.38, 0.38):
            iron.add_box(x_sf_front + 0.06, x_sf_back - 0.008, by + my - 0.03, by + my + 0.03, z_sf_bot, z_g_spring)
        iron.add_box(x_sf_front + 0.06, x_sf_back - 0.011, by - g_open_r + 0.08, by + g_open_r - 0.08, 2.55, 2.61)
        iron.add_fanlight_spokes_x(x_sf_front + 0.06, x_sf_back - 0.014, by, z_g_spring, g_open_r - 0.08, count=6)

    # Wall-Mounted Brass & Iron Sconce Lamps on Front Piers (4 lamps, X >= -4.38m)
    z_lamp = 2.86
    for ly in (-5.44, -1.90, 1.90, 5.44):
        brass.add_box(X0 - 0.10, X0 - 0.02, ly - 0.09, ly + 0.09, z_lamp - 0.22, z_lamp + 0.22)
        iron.add_box(X0 - 0.34, X0 - 0.08, ly - 0.03, ly + 0.03, z_lamp - 0.03, z_lamp + 0.03)
        iron.add_box(X0 - 0.26, X0 - 0.08, ly - 0.025, ly + 0.025, z_lamp - 0.20, z_lamp - 0.03)
        brass.add_box(X0 - 0.41, X0 - 0.21, ly - 0.11, ly + 0.11, z_lamp + 0.16, z_lamp + 0.23)
        brass.add_box(X0 - 0.36, X0 - 0.26, ly - 0.05, ly + 0.05, z_lamp + 0.23, z_lamp + 0.30)
        brass.add_box(X0 - 0.38, X0 - 0.24, ly - 0.08, ly + 0.08, z_lamp - 0.14, z_lamp - 0.09)
        glow.add_octa_globe(X0 - 0.31, ly, z_lamp + 0.04, 0.095, 0.12)

    # Side walls (Y = -6.0, +6.0) Ground Floor — 2 arched bays each (deep 0.58m reveals)
    side_bays_x = [-1.62, 1.65]
    sg_open_r = 0.94
    for side_sign, y_face in ((-1, Y0), (1, Y1)):
        y_in = y_face + 0.58 if side_sign < 0 else y_face - 0.58
        ya, yb = min(y_face, y_in), max(y_face, y_in)
        y_pro0 = y_face - 0.06 if side_sign < 0 else y_face - 0.02
        y_pro1 = y_face + 0.02 if side_sign < 0 else y_face + 0.06
        side_piers_x = [
            (X0 + 0.74, -1.62 - sg_open_r),
            (-1.62 + sg_open_r, 1.65 - sg_open_r),
            (1.65 + sg_open_r, X1),
        ]
        for px0, px1 in side_piers_x:
            brick.add_box(px0, px1, ya, yb, z_g0, z_g1)
            for sz in (1.58, 2.24, 2.90):
                stone.add_box(px0 - 0.02, px1 + 0.02, y_pro0, y_pro1, sz, sz + 0.22)
            stone.add_box(px0 - 0.02, px1 + 0.02, y_pro0 - 0.03, y_pro1 + 0.03, z_g_spring - 0.16, z_g_spring + 0.05)
        for bx in side_bays_x:
            brick.add_arch_spandrel_y(ya, yb, bx, sg_open_r, z_g_spring, z_g1, sg_open_r, segs=8)
            stone.add_box(bx - 1.5, bx + 1.5, y_pro0, y_pro1, 4.78, 4.98)
            stone.add_arch_ring_y(
                y_face - 0.08 if side_sign < 0 else y_face + 0.01,
                y_face - 0.01 if side_sign < 0 else y_face + 0.08,
                bx, z_g_spring, sg_open_r - 0.02, sg_open_r + 0.20, segs=8,
            )
            stone.add_wedge_keystone_y(
                y_pro0 - 0.06, y_pro1 + 0.06, bx, 0.20, 0.32,
                z_g_spring + sg_open_r - 0.04, z_g_spring + sg_open_r + 0.30,
            )
            stone.add_box(bx - sg_open_r, bx + sg_open_r, ya, yb, z_g0, z_g0 + 0.74)
            yg0 = y_in - 0.066 if side_sign < 0 else y_in + 0.006
            yg1 = y_in - 0.006 if side_sign < 0 else y_in + 0.066
            glow.add_box(bx - sg_open_r + 0.02, bx + sg_open_r - 0.02, yg0, yg1, z_g0 + 0.74, z_g_spring + sg_open_r - 0.02)
            ym0 = y_in - 0.14 if side_sign < 0 else y_in + 0.06
            ym1 = y_in - 0.06 if side_sign < 0 else y_in + 0.14
            iron.add_box(bx - 0.03, bx + 0.03, ym0, ym1, z_g0 + 0.74, z_g_spring + sg_open_r - 0.02)
            iron.add_box(bx - sg_open_r, bx + sg_open_r, ym0, ym1, z_g_spring - 0.04, z_g_spring + 0.04)

    # Rear wall (+X) solid crimson red brick with rhythmic Tatsuno white-granite bands
    brick.add_box(X1 - 0.55, X1, Y0, Y1, z_g0, 10.10)
    for sz in (1.58, 2.24, 2.90, 4.78, 6.42, 7.26, 8.10, 9.65):
        stone.add_box(X1 - 0.02, X1 + 0.05, Y0 - 0.02, Y1 + 0.02, sz, sz + 0.22)

    # =========================================================================
    # 4. MID-LEVEL WHITE GRANITE BELT COURSE (Z = 5.20 -> 5.76m)
    # =========================================================================
    dark_stone.add_box(X0 - 0.10, X1 + 0.04, Y0 - 0.10, Y1 + 0.10, 5.14, 5.20)
    ashlar.add_box(X0 - 0.16, X1 + 0.08, Y0 - 0.16, Y1 + 0.16, 5.20, 5.40)
    stone.add_box(X0 - 0.24, X1 + 0.10, Y0 - 0.24, Y1 + 0.24, 5.40, 5.64)
    ashlar.add_box(X0 - 0.10, X1 + 0.04, Y0 - 0.10, Y1 + 0.10, 5.64, 5.76)

    # =========================================================================
    # 5. SECOND FLOOR — TATSUNO RED BRICK ARCHED GALLERY + CAST-IRON CORINTHIAN COLONNADE
    #    (Z = 5.76 -> 10.10m)
    # =========================================================================
    z_f2_0 = 5.76
    z_f2_sill = 6.56
    z_f2_spring = 8.46
    z_f2_1 = 10.10
    f2_open_r = 0.98

    f2_piers_y = [
        (Y0, -3.80 - f2_open_r),
        (-3.80 + f2_open_r, 0.00 - f2_open_r),
        (0.00 + f2_open_r, 3.80 - f2_open_r),
        (3.80 + f2_open_r, Y1),
    ]
    for py0, py1 in f2_piers_y:
        brick.add_box(X0, X0 + 0.74, py0, py1, z_f2_0, z_f2_1)
        pw = py1 - py0
        if pw > 0.6:
            cy = 0.5 * (py0 + py1)
            brick.add_box(X0 - 0.09, X0 + 0.02, cy - 0.36, cy + 0.36, z_f2_0, z_f2_1)
        for sz in (6.42, 7.26, 8.10):
            stone.add_box(X0 - 0.12, X0 + 0.76, py0 - 0.02, py1 + 0.02, sz, sz + 0.214)
        stone.add_box(X0 - 0.14, X0 + 0.76, py0 - 0.04, py1 + 0.04, z_f2_spring - 0.14, z_f2_spring + 0.06)

    for by in front_bays_y:
        brick.add_box(X0, X0 + 0.74, by - f2_open_r, by + f2_open_r, z_f2_0, z_f2_sill)
        stone.add_box(
            X0 - 0.18, X0 + 0.734, by - f2_open_r - 0.14, by + f2_open_r + 0.14,
            z_f2_sill - 0.10, z_f2_sill + 0.08,
        )
        for br_y in (by - f2_open_r + 0.14, by + f2_open_r - 0.14):
            stone.add_box(X0 - 0.16, X0 + 0.02, br_y - 0.10, br_y + 0.10, z_f2_sill - 0.38, z_f2_sill - 0.10)
        brick.add_arch_spandrel_x(
            X0, X0 + 0.74, by, f2_open_r, z_f2_spring, z_f2_1, f2_open_r, segs=8
        )
        brick_dark.add_arch_ring_x(
            X0 + 0.06, X0 + 0.72, by, z_f2_spring, f2_open_r - 0.035, f2_open_r - 0.015, segs=8
        )
        stone.add_box(X0 - 0.06, X0 + 0.04, by - g_bay_half, by + g_bay_half, 9.65, 9.88)
        stone.add_arch_voussoirs_x(
            X0 - 0.10, X0 - 0.005, by, z_f2_spring, f2_open_r - 0.02, f2_open_r + 0.22, segs=8, parity=0
        )
        brick_dark.add_arch_voussoirs_x(
            X0 - 0.075, X0 - 0.012, by, z_f2_spring, f2_open_r - 0.02, f2_open_r + 0.20, segs=8, parity=1
        )
        stone.add_wedge_keystone_x(
            X0 - 0.16, X0 + 0.08, by, 0.20, 0.34,
            z_f2_spring + f2_open_r - 0.05, z_f2_spring + f2_open_r + 0.34,
        )
        # Deep 0.66m window reveal with warm interior glow (#FFDA93) & crisp sash mullions
        glow.add_box(
            X0 + 0.66, X0 + 0.732, by - f2_open_r + 0.03, by + f2_open_r - 0.03,
            z_f2_sill + 0.08, z_f2_spring + f2_open_r - 0.03,
        )
        iron.add_box(X0 + 0.562, X0 + 0.658, by - f2_open_r, by - f2_open_r + 0.06, z_f2_sill + 0.08, z_f2_spring)
        iron.add_box(X0 + 0.562, X0 + 0.658, by + f2_open_r - 0.06, by + f2_open_r, z_f2_sill + 0.08, z_f2_spring)
        iron.add_box(X0 + 0.566, X0 + 0.654, by - 0.035, by + 0.035, z_f2_sill + 0.08, z_f2_spring + f2_open_r - 0.03)
        for mz in (7.50, z_f2_spring):
            iron.add_box(X0 + 0.570, X0 + 0.650, by - f2_open_r, by + f2_open_r, mz - 0.035, mz + 0.035)
        iron.add_arch_ring_x(X0 + 0.556, X0 + 0.664, by, z_f2_spring, f2_open_r - 0.06, f2_open_r, segs=8)
        iron.add_fanlight_spokes_x(X0 + 0.574, X0 + 0.646, by, z_f2_spring, f2_open_r - 0.06, count=4)

    # 5B. Cast-Iron Corinthian-Inspired Veranda Colonnade on 2F Front (-X, strictly >= -4.38m)
    # 6 slender fluted cast-iron colonnettes flanking the 3 arched bays with Corinthian capitals
    col_ys = [-5.08, -2.52, -1.28, 1.28, 2.52, 5.08]
    col_x = X0 - 0.28  # -4.24m (strictly >= -4.45m)
    z_col_bot = 5.64
    z_col_top = 9.96
    # Continuous cast-iron veranda header beam & pierced frieze under main cornice
    iron.add_box(col_x - 0.07, X0 + 0.02, Y0 + 0.50, Y1 - 0.50, z_col_top - 0.14, z_col_top + 0.06)
    brass.add_box(col_x - 0.085, col_x - 0.04, Y0 + 0.55, Y1 - 0.55, z_col_top - 0.08, z_col_top - 0.02)
    for cy in col_ys:
        # Molded square plinth + Attic torus base
        iron.add_box(col_x - 0.11, col_x + 0.11, cy - 0.11, cy + 0.11, z_col_bot, z_col_bot + 0.24)
        iron.add_cylinder_z(col_x, cy, z_col_bot + 0.24, z_col_bot + 0.36, 0.105, 0.082, segs=8)
        # Entasis cast-iron shaft
        iron.add_cylinder_z(col_x, cy, z_col_bot + 0.36, z_col_top - 0.52, 0.078, 0.068, segs=8)
        # Brass astragal necking ring
        brass.add_cylinder_z(col_x, cy, z_col_top - 0.54, z_col_top - 0.48, 0.082, 0.082, segs=8)
        # Flared Corinthian-inspired acanthus bell capital + stepped abacus + brass volute band
        iron.add_cylinder_z(col_x, cy, z_col_top - 0.48, z_col_top - 0.24, 0.072, 0.125, segs=8)
        brass.add_cylinder_z(col_x, cy, z_col_top - 0.34, z_col_top - 0.28, 0.112, 0.118, segs=8)
        iron.add_box(col_x - 0.14, col_x + 0.14, cy - 0.14, cy + 0.14, z_col_top - 0.24, z_col_top - 0.14)
        # Cast-iron wall tie bracket anchoring capital back to masonry pier
        iron.add_box(col_x, X0 + 0.02, cy - 0.05, cy + 0.05, z_col_top - 0.22, z_col_top - 0.12)

    # Decorative cast-iron openwork spandrel brackets spanning each 2F bay beneath veranda beam
    for by in front_bays_y:
        for side_s in (-1.0, 1.0):
            cy_col = by + side_s * 1.28
            # Angled scroll strut from colonnette capital up to bay header
            iron.add_seg_bar(
                (col_x, cy_col - side_s * 0.10, z_col_top - 0.50),
                (col_x, cy_col - side_s * 0.56, z_col_top - 0.14),
                0.024, 0.024,
            )

    # Side walls (Y = -6.0, +6.0) Second Floor
    sf2_open_r = 0.85
    for side_sign, y_face in ((-1, Y0), (1, Y1)):
        y_in = y_face + 0.58 if side_sign < 0 else y_face - 0.58
        ya, yb = min(y_face, y_in), max(y_face, y_in)
        y_pro0 = y_face - 0.07 if side_sign < 0 else y_face - 0.02
        y_pro1 = y_face + 0.02 if side_sign < 0 else y_face + 0.07
        side_piers_x = [
            (X0 + 0.74, -1.62 - sf2_open_r),
            (-1.62 + sf2_open_r, 1.65 - sf2_open_r),
            (1.65 + sf2_open_r, X1),
        ]
        for px0, px1 in side_piers_x:
            brick.add_box(px0, px1, ya, yb, z_f2_0, z_f2_1)
            for sz in (6.42, 7.26, 8.10):
                stone.add_box(px0 - 0.02, px1 + 0.02, y_pro0, y_pro1, sz, sz + 0.22)
        for bx in side_bays_x:
            brick.add_box(bx - sf2_open_r, bx + sf2_open_r, ya, yb, z_f2_0, z_f2_sill)
            stone.add_box(
                bx - sf2_open_r - 0.10, bx + sf2_open_r + 0.10,
                y_pro0 - 0.06, y_pro1 + 0.06, z_f2_sill - 0.08, z_f2_sill + 0.06,
            )
            brick.add_arch_spandrel_y(ya, yb, bx, sf2_open_r, z_f2_spring, z_f2_1, sf2_open_r, segs=8)
            stone.add_box(bx - 1.5, bx + 1.5, y_pro0, y_pro1, 9.65, 9.88)
            stone.add_arch_ring_y(
                y_face - 0.09 if side_sign < 0 else y_face + 0.01,
                y_face - 0.01 if side_sign < 0 else y_face + 0.09,
                bx, z_f2_spring, sf2_open_r - 0.02, sf2_open_r + 0.19, segs=8,
            )
            stone.add_wedge_keystone_y(
                y_pro0 - 0.06, y_pro1 + 0.06, bx, 0.18, 0.30,
                z_f2_spring + sf2_open_r - 0.04, z_f2_spring + sf2_open_r + 0.28,
            )
            yg0 = y_in - 0.066 if side_sign < 0 else y_in + 0.006
            yg1 = y_in - 0.006 if side_sign < 0 else y_in + 0.066
            glow.add_box(bx - sf2_open_r + 0.02, bx + sf2_open_r - 0.02, yg0, yg1, z_f2_sill + 0.06, z_f2_spring + sf2_open_r - 0.02)
            ym0 = y_in - 0.14 if side_sign < 0 else y_in + 0.06
            ym1 = y_in - 0.06 if side_sign < 0 else y_in + 0.14
            iron.add_box(bx - 0.03, bx + 0.03, ym0, ym1, z_f2_sill + 0.06, z_f2_spring + sf2_open_r - 0.02)
            iron.add_box(bx - sf2_open_r, bx + sf2_open_r, ym0, ym1, z_f2_spring - 0.035, z_f2_spring + 0.035)

    # =========================================================================
    # 6. HEAVY WHITE-GRANITE DENTIL CORNICE (齿饰檐口, Z = 10.10 -> 11.12m)
    # =========================================================================
    dark_stone.add_box(X0 - 0.08, X1 + 0.04, Y0 - 0.08, Y1 + 0.08, 10.04, 10.096)
    ashlar.add_box(X0 - 0.14, X1 + 0.08, Y0 - 0.14, Y1 + 0.14, 10.104, 10.28)
    dark_stone.add_box(X0 - 0.22, X1 + 0.09, Y0 - 0.22, Y1 + 0.22, 10.45, 10.490)
    dentil_w = 0.15
    dentil_step = 0.32
    y_cur = Y0 - 0.10
    while y_cur < Y1 + 0.06:
        stone.add_box(X0 - 0.28, X0 - 0.10, y_cur, y_cur + dentil_w, 10.28, 10.496)
        y_cur += dentil_step
    x_cur = X0 - 0.10
    while x_cur < X1 + 0.04:
        stone.add_box(x_cur, x_cur + dentil_w, Y0 - 0.28, Y0 - 0.10, 10.28, 10.496)
        stone.add_box(x_cur, x_cur + dentil_w, Y1 + 0.10, Y1 + 0.28, 10.28, 10.496)
        x_cur += dentil_step
    stone.add_box(X0 - 0.36, X1 + 0.14, Y0 - 0.36, Y1 + 0.36, 10.504, 10.76)
    stone.add_box(X0 - 0.06, X1 + 0.02, Y0 - 0.06, Y1 + 0.06, 10.76, 11.12)

    # =========================================================================
    # 7. OXIDIZED VERDIGRIS COPPER-TEAL ATTIC & ARCHED DORMER WINDOWS (老虎窗)
    #    (Z = 11.12 -> 13.74m, strictly bounded at X >= -4.42m!)
    # =========================================================================
    z_a0 = 11.12
    z_a_sill = 11.42
    z_a_spring = 12.18
    z_a_top = 12.82
    z_a_frieze_top = 13.16

    teal_dark.add_box(X0 - 0.22, X1 + 0.12, Y0 - 0.22, Y1 + 0.22, z_a0, z_a0 + 0.15)
    teal.add_box(X0 - 0.16, X1 + 0.10, Y0 - 0.16, Y1 + 0.16, z_a0 + 0.15, z_a_sill - 0.004)
    teal_dark.add_box(X0 + 0.36, X1 - 0.02, Y0 + 0.34, Y1 - 0.34, z_a_sill + 0.004, z_a_frieze_top - 0.006)
    teal.add_box(X1 - 0.12, X1 + 0.08, Y0 - 0.12, Y1 + 0.12, z_a_sill + 0.006, z_a_frieze_top - 0.008)

    attic_r = 0.44
    pair_dx = 0.62

    # Sculpted Corner & Bay Gable Pilasters
    for p_idx, py_pil in enumerate((-5.86, -2.04, 2.04, 5.86)):
        is_corner = (p_idx == 0 or p_idx == 3)
        px_out = X0 - (0.30 if is_corner else 0.24)
        pw_half = 0.26 if is_corner else 0.22
        teal_dark.add_box(px_out, X0 + 0.38, py_pil - pw_half, py_pil + pw_half, z_a0 + 0.08, z_a_frieze_top)
        for ry_off in (-0.11, 0.0, 0.11):
            teal.add_box(px_out - 0.04, px_out + 0.02, py_pil + ry_off - 0.035, py_pil + ry_off + 0.035, z_a_sill + 0.06, z_a_top - 0.06)
        teal_dark.add_box(px_out - 0.06, px_out + 0.08, py_pil - pw_half - 0.05, py_pil + pw_half + 0.05, z_a_top - 0.12, z_a_top + 0.04)
        brass.add_box(px_out - 0.07, px_out - 0.02, py_pil - pw_half, py_pil + pw_half, z_a_top - 0.15, z_a_top - 0.11)
        if is_corner:
            teal_dark.add_box(px_out - 0.04, X0 + 0.20, py_pil - 0.34, py_pil + 0.34, 13.74, 14.12)
            teal.add_box(px_out - 0.08, X0 + 0.24, py_pil - 0.38, py_pil + 0.38, 14.12, 14.24)
            fx_c = px_out + 0.12
            brass.add_cylinder_z(fx_c, py_pil, 14.24, 14.34, 0.075, segs=6)
            brass.add_cylinder_z(fx_c, py_pil, 14.34, 14.76, 0.024, segs=6)
            brass.add_octa_globe(fx_c, py_pil, 14.56, 0.068, 0.072)

    for idx, by in enumerate(front_bays_y):
        step_x = -0.08 if idx != 1 else 0.0
        xf = X0 - 0.10 + step_x
        teal_dark.add_box(xf - 0.09, X0 + 0.38, by - 0.17, by + 0.17, z_a_sill, z_a_top)
        teal.add_box(xf - 0.13, xf - 0.04, by - 0.08, by + 0.08, z_a_sill, z_a_top)
        teal.add_box(xf, X0 + 0.38, by - 1.65, by - pair_dx - attic_r, z_a_sill, z_a_top)
        teal.add_box(xf, X0 + 0.38, by + pair_dx + attic_r, by + 1.65, z_a_sill, z_a_top)

        for wy in (by - pair_dx, by + pair_dx):
            teal.add_arch_spandrel_x(xf, X0 + 0.38, wy, attic_r, z_a_spring, z_a_top, attic_r, segs=8)
            teal_dark.add_arch_ring_x(xf - 0.09, xf - 0.015, wy, z_a_spring, attic_r - 0.02, attic_r + 0.12, segs=8)
            brass.add_box(xf - 0.12, xf - 0.02, wy - 0.06, wy + 0.06, z_a_spring + attic_r - 0.02, z_a_spring + attic_r + 0.14)
            glow.add_box(X0 + 0.28, X0 + 0.36, wy - attic_r + 0.03, wy + attic_r - 0.03, z_a_sill + 0.02, z_a_spring + attic_r - 0.03)
            iron.add_box(X0 + 0.20, X0 + 0.28, wy - 0.025, wy + 0.025, z_a_sill + 0.02, z_a_spring + attic_r - 0.03)
            iron.add_box(X0 + 0.20, X0 + 0.28, wy - attic_r, wy + attic_r, z_a_spring - 0.025, z_a_spring + 0.025)
            iron.add_arch_ring_x(X0 + 0.20, X0 + 0.28, wy, z_a_spring, attic_r - 0.05, attic_r, segs=8)

        teal.add_box(xf - 0.06, X0 + 0.38, by - 1.78, by + 1.78, z_a_top, z_a_frieze_top)
        for fy in (by - pair_dx, by + pair_dx):
            teal_dark.add_box(xf - 0.12, xf - 0.04, fy - 0.44, fy + 0.44, z_a_top + 0.05, z_a_frieze_top - 0.05)

    # Side (+/-Y) Teal Attic Facades
    for side_sign, y_face in ((-1, Y0), (1, Y1)):
        yf = y_face - 0.14 if side_sign < 0 else y_face + 0.14
        ya, yb = (yf, y_face + 0.36) if side_sign < 0 else (y_face - 0.36, yf)
        for px_pil in (-3.62, 0.0, 3.84):
            teal_dark.add_box(px_pil - 0.20, px_pil + 0.20, ya - 0.04, yb + 0.04, z_a0 + 0.10, z_a_frieze_top)
        for bx in side_bays_x:
            teal_dark.add_box(bx - 0.14, bx + 0.14, ya - 0.04, yb + 0.04, z_a_sill, z_a_top)
            teal.add_box(bx - 1.55, bx - pair_dx - attic_r, ya, yb, z_a_sill, z_a_top)
            teal.add_box(bx + pair_dx + attic_r, bx + 1.55, ya, yb, z_a_sill, z_a_top)
            for wx in (bx - pair_dx, bx + pair_dx):
                teal.add_arch_spandrel_y(ya, yb, wx, attic_r, z_a_spring, z_a_top, attic_r, segs=8)
                teal_dark.add_arch_ring_y(
                    yf - 0.08 if side_sign < 0 else yf + 0.015,
                    yf - 0.015 if side_sign < 0 else yf + 0.08,
                    wx, z_a_spring, attic_r - 0.02, attic_r + 0.11, segs=8,
                )
                yg0 = y_face + 0.26 if side_sign < 0 else y_face - 0.34
                yg1 = y_face + 0.34 if side_sign < 0 else y_face - 0.26
                glow.add_box(wx - attic_r + 0.03, wx + attic_r - 0.03, yg0, yg1, z_a_sill + 0.02, z_a_spring + attic_r - 0.03)
                ym0 = yg0 - 0.08 if side_sign < 0 else yg1
                ym1 = yg0 if side_sign < 0 else yg1 + 0.08
                iron.add_box(wx - 0.025, wx + 0.025, ym0, ym1, z_a_sill + 0.02, z_a_spring + attic_r - 0.03)
                iron.add_box(wx - attic_r, wx + attic_r, ym0, ym1, z_a_spring - 0.025, z_a_spring + 0.025)
            teal.add_box(bx - 1.55, bx + 1.55, ya - 0.04, yb + 0.04, z_a_top, z_a_frieze_top)

    # =========================================================================
    # 8. TOP OXIDIZED TEAL DENTIL & MODILLION CORNICE (Z = 13.16 -> 13.74m)
    #    Strictly bounded at min_x = -4.42m >= -4.45m!
    # =========================================================================
    iron.add_box(X0 - 0.22, X1 + 0.14, Y0 - 0.22, Y1 + 0.22, 13.10, 13.156)
    teal_dark.add_box(X0 - 0.30, X1 + 0.18, Y0 - 0.30, Y1 + 0.30, 13.164, 13.28)
    y_cur = Y0 - 0.26
    d_idx = 0
    while y_cur < Y1 + 0.20:
        if d_idx % 3 == 0:
            teal_dark.add_box(X0 - 0.42, X0 - 0.24, y_cur, y_cur + 0.14, 13.24, 13.46)
        else:
            teal.add_box(X0 - 0.38, X0 - 0.24, y_cur, y_cur + 0.12, 13.284, 13.46)
        y_cur += 0.28
        d_idx += 1

    x_cur = X0 - 0.26
    while x_cur < X1 + 0.12:
        teal.add_box(x_cur, x_cur + 0.13, Y0 - 0.42, Y0 - 0.26, 13.28, 13.46)
        teal.add_box(x_cur, x_cur + 0.13, Y1 + 0.26, Y1 + 0.42, 13.28, 13.46)
        x_cur += 0.30

    teal.add_box(X0 - 0.46, X1 + 0.24, Y0 - 0.48, Y1 + 0.48, 13.46, 13.64)
    teal_dark.add_box(X0 - 0.40, X1 + 0.20, Y0 - 0.42, Y1 + 0.42, 13.64, 13.74)

    # =========================================================================
    # 9. OXIDIZED VERDIGRIS COPPER MANSARD/HIP ROOF, STANDING SEAMS &
    #    WROUGHT-IRON ROOF CRESTING (Z = 13.74 -> 15.58m)
    # =========================================================================
    teal.add_frustum(
        X0 - 0.16, X1 + 0.06, Y0 - 0.18, Y1 + 0.18, 13.74,
        X0 + 1.15, X1 - 1.15, Y0 + 1.25, Y1 - 1.25, 14.84,
    )
    teal_dark.add_box(X0 + 1.10, X1 - 1.10, Y0 + 1.20, Y1 - 1.20, 14.84, 14.94)
    brass.add_box(X0 + 1.12, X1 - 1.12, Y0 + 1.22, Y1 - 1.22, 14.94, 15.00)

    # Standing-seam roof ribs along front (-X) & rear (+X) slopes
    for i in range(11):
        t = i / 10.0
        ry = (Y0 + 0.25) + t * ((Y1 - 0.25) - (Y0 + 0.25))
        off = 0.003 * (i % 2)
        w_rib = 0.028 + 0.002 * (i % 2)
        teal_dark.add_seg_bar((X0 - 0.17 - off, ry, 13.75), (X0 + 1.14 - off, ry, 14.85), w_rib, 0.032 + off)
        teal_dark.add_seg_bar((X1 + 0.07 + off, ry, 13.75), (X1 - 1.14 + off, ry, 14.85), w_rib, 0.032 + off)

    # Diagonal hip battens on all 4 mansard corners
    hip_corners = [
        ((X0 - 0.16, Y0 - 0.18, 13.74), (X0 + 1.15, Y0 + 1.25, 14.85)),
        ((X0 - 0.16, Y1 + 0.18, 13.74), (X0 + 1.15, Y1 - 1.25, 14.85)),
        ((X1 + 0.06, Y0 - 0.18, 13.74), (X1 - 1.15, Y0 + 1.25, 14.85)),
        ((X1 + 0.06, Y1 + 0.18, 13.74), (X1 - 1.15, Y1 - 1.25, 14.85)),
    ]
    for p_bot, p_top in hip_corners:
        teal_dark.add_seg_bar(p_bot, p_top, 0.055, 0.045)

    # Wrought-Iron Roof Cresting (屋脊铁艺花冠) along the mansard perimeter ridge (Z = 15.00..15.56m)
    z_cr0, z_cr_mid, z_cr1 = 15.00, 15.26, 15.46
    x_cr_f, x_cr_b = X0 + 1.15, X1 - 1.15
    y_cr0, y_cr1 = Y0 + 1.25, Y1 - 1.25
    # Horizontal top & mid cresting rails along front (-X) and rear (+X) ridge edges
    for rx in (x_cr_f, x_cr_b):
        iron.add_box(rx - 0.02, rx + 0.02, y_cr0, y_cr1, z_cr_mid - 0.015, z_cr_mid + 0.015)
        iron.add_box(rx - 0.022, rx + 0.022, y_cr0, y_cr1, z_cr1 - 0.018, z_cr1 + 0.018)
        n_pickets = 24
        for k in range(n_pickets + 1):
            py = y_cr0 + (y_cr1 - y_cr0) * (k / n_pickets)
            is_major = (k % 4 == 0)
            top_z = z_cr1 + (0.16 if is_major else 0.08)
            iron.add_box(rx - 0.014, rx + 0.014, py - 0.014, py + 0.014, z_cr0, top_z)
            if is_major:
                brass.add_octa_globe(rx, py, top_z + 0.03, 0.032, 0.036)
            if k < n_pickets:
                py_next = y_cr0 + (y_cr1 - y_cr0) * ((k + 1) / n_pickets)
                # Decorative X-scroll lattice between pickets
                iron.add_seg_bar((rx - 0.003, py, z_cr0 + 0.04), (rx - 0.003, py_next, z_cr_mid), 0.009, 0.009)
                iron.add_seg_bar((rx + 0.003, py, z_cr_mid), (rx + 0.003, py_next, z_cr0 + 0.04), 0.008, 0.008)

    # End cresting rails along +/-Y ridge caps
    for ry in (y_cr0, y_cr1):
        iron.add_box(x_cr_f, x_cr_b, ry - 0.02, ry + 0.02, z_cr_mid - 0.015, z_cr_mid + 0.015)
        iron.add_box(x_cr_f, x_cr_b, ry - 0.022, ry + 0.022, z_cr1 - 0.018, z_cr1 + 0.018)
        for k in range(1, 10):
            px = x_cr_f + (x_cr_b - x_cr_f) * (k / 10.0)
            iron.add_box(px - 0.014, px + 0.014, ry - 0.014, ry + 0.014, z_cr0, z_cr1 + 0.08)

    # Slender brass orb finials crowning front dormer bays & mansard ridge ends
    def add_brass_orb_finial(fx, fy, z_base, height=0.52):
        brass.add_cylinder_z(fx, fy, z_base, z_base + 0.08, 0.065, segs=6)
        brass.add_cylinder_z(fx, fy, z_base + 0.08, z_base + height, 0.020, segs=6)
        brass.add_octa_globe(fx, fy, z_base + height * 0.62, 0.060, 0.064)

    for by in front_bays_y:
        add_brass_orb_finial(X0 - 0.30, by, 13.74, height=0.54)
    for ry_f in (Y0 + 1.38, Y1 - 1.38):
        add_brass_orb_finial(0.0, ry_f, 15.00, height=0.58)
    for cy in (Y0 - 0.36, Y1 + 0.36):
        brass.add_box(X1 + 0.05, X1 + 0.21, cy - 0.08, cy + 0.08, 13.74, 14.06)
        brass.add_box(X1 + 0.09, X1 + 0.17, cy - 0.04, cy + 0.04, 14.06, 14.22)

    # R18b: Stepped 马头墙 (matouqiang) red-brick side-gable firewall returns at Y = +/-6.00m
    # Strictly keeps X >= -4.20m (>= -4.45m clearance contract) and 0 new materials.
    for sy_g in (-1.0, 1.0):
        yg0 = sy_g * 5.96 if sy_g > 0 else sy_g * 6.18
        yg1 = sy_g * 6.18 if sy_g > 0 else sy_g * 5.96
        for (xa_m, xb_m, z_top_m) in (
            (-4.12, -2.50, 13.78),
            (-2.54, -0.85, 14.42),
            (-0.89, +0.96, 15.04),
            (+0.92, +2.56, 14.42),
            (+2.52, +3.94, 13.78),
        ):
            brick.add_box(xa_m, xb_m, yg0, yg1, 12.86, z_top_m)
            stone.add_box(xa_m - 0.06, xb_m + 0.06, yg0 - 0.06, yg1 + 0.06, z_top_m, z_top_m + 0.12)
    # Cast-iron tie-rod rosette anchor plates along front red-brick spandrel bands (X0 = -3.96m)
    for z_tie in (5.32, 9.25):
        for y_tie in (-4.4, -2.2, 0.0, 2.2, 4.4):
            iron.add_box(X0 - 0.09, X0 - 0.01, y_tie - 0.16, y_tie + 0.16, z_tie - 0.03, z_tie + 0.03)
            iron.add_box(X0 - 0.09, X0 - 0.01, y_tie - 0.03, y_tie + 0.03, z_tie - 0.16, z_tie + 0.16)
            brass.add_box(X0 - 0.11, X0 - 0.08, y_tie - 0.04, y_tie + 0.04, z_tie - 0.04, z_tie + 0.04)

    # =========================================================================
    # 10. EURASIAN-ECLECTIC ARCHITECTURAL DETAILS
    #     (A) 2F Curved Cast-Iron Balcony Railings + Stone Corbels
    #     (B) Twin Red-Brick Chimney Stacks with Terracotta Flue Pots
    #     (C) Corner Oxidized Copper Downspouts + Brass Mounting Clamps
    #     (D) Ground-Floor Deep-Green Gold-Framed Shopfront Signboards
    #     (E) Granite Plinth Recessed Cast-Iron Basement Ventilation Grates
    # =========================================================================

    # 10A. Second-Floor Curved Cast-Iron Balcony Railings (-X front 3 bays, strictly >= -4.37m)
    for by in front_bays_y:
        bw = 1.12
        z_deck_top = z_f2_sill + 0.086
        z_deck_bot = z_f2_sill - 0.10
        z_rail_bot = z_deck_top + 0.06
        z_rail_mid = z_deck_top + 0.44
        z_rail_top = z_deck_top + 0.80

        for cy_off in (-bw + 0.22, 0.0, bw - 0.22):
            proj_c = 0.34 if cy_off == 0.0 else 0.26
            stone.add_box(X0 - proj_c, X0 + 0.02, by + cy_off - 0.11, by + cy_off + 0.11, z_deck_bot - 0.18, z_deck_bot)
            stone.add_box(X0 - proj_c * 0.72, X0 + 0.02, by + cy_off - 0.09, by + cy_off + 0.09, z_deck_bot - 0.38, z_deck_bot - 0.18)
            ashlar.add_box(X0 - proj_c * 0.45, X0 + 0.02, by + cy_off - 0.07, by + cy_off + 0.07, z_deck_bot - 0.52, z_deck_bot - 0.38)

        segs_b = 6
        bow_pts = []
        for k in range(segs_b + 1):
            u = -1.0 + 2.0 * (k / segs_b)
            py = by + u * bw
            proj = 0.18 + 0.23 * math.cos(0.5 * math.pi * u)
            bow_pts.append((X0 - proj, py))

        for k in range(segs_b):
            x_a, y_a = bow_pts[k]
            x_b, y_b = bow_pts[k + 1]
            v_bot = [
                stone.bm.verts.new((X0 + 0.02, y_a, z_deck_bot)),
                stone.bm.verts.new((x_a, y_a, z_deck_bot)),
                stone.bm.verts.new((x_b, y_b, z_deck_bot)),
                stone.bm.verts.new((X0 + 0.02, y_b, z_deck_bot)),
            ]
            v_top = [
                stone.bm.verts.new((X0 + 0.02, y_a, z_deck_top)),
                stone.bm.verts.new((x_a, y_a, z_deck_top)),
                stone.bm.verts.new((x_b, y_b, z_deck_top)),
                stone.bm.verts.new((X0 + 0.02, y_b, z_deck_top)),
            ]
            try:
                stone.bm.faces.new(list(reversed(v_bot)))
                stone.bm.faces.new(v_top)
                for e in range(4):
                    en = (e + 1) % 4
                    stone.bm.faces.new([v_bot[e], v_bot[en], v_top[en], v_top[e]])
            except ValueError:
                pass

            xa_r, xb_r = x_a + 0.02, x_b + 0.02
            iron.add_seg_bar((xa_r, y_a, z_rail_top), (xb_r, y_b, z_rail_top), 0.026, 0.026)
            iron.add_seg_bar((xa_r, y_a, z_rail_mid), (xb_r, y_b, z_rail_mid), 0.016, 0.016)
            iron.add_seg_bar((xa_r, y_a, z_rail_bot), (xb_r, y_b, z_rail_bot), 0.020, 0.020)
            iron.add_seg_bar((xa_r, y_a, z_rail_bot), (xb_r, y_b, z_rail_mid), 0.012, 0.012)
            iron.add_seg_bar((xa_r + 0.006, y_a, z_rail_mid), (xb_r + 0.006, y_b, z_rail_bot), 0.009, 0.009)
            iron.add_seg_bar((xa_r, y_a, z_rail_mid), (xb_r, y_b, z_rail_top), 0.012, 0.012)
            iron.add_seg_bar((xa_r + 0.006, y_a, z_rail_top), (xb_r + 0.006, y_b, z_rail_mid), 0.009, 0.009)

        for k, (px, py) in enumerate(bow_pts):
            px_r = px + 0.02
            r_post = 0.024 if (k == 0 or k == segs_b) else 0.016
            iron.add_box(px_r - r_post, px_r + r_post, py - r_post, py + r_post, z_deck_top, z_rail_top + 0.04)
            if k == 0 or k == segs_b:
                iron.add_seg_bar((px_r, py, z_rail_top), (X0 + 0.02, py, z_rail_top), 0.022, 0.022)
                iron.add_seg_bar((px_r, py, z_rail_bot), (X0 + 0.02, py, z_rail_bot), 0.018, 0.018)
                brass.add_box(px_r - 0.035, px_r + 0.035, py - 0.035, py + 0.035, z_rail_top + 0.03, z_rail_top + 0.11)

    # 10B. Twin Red-Brick Chimney Stacks with Terracotta Flue Pots
    for chy in (-3.35, 3.35):
        chx = 2.05
        hw_x, hw_y = 0.54, 0.72
        z_ch0 = 14.00
        z_ch_crown = 16.02
        brick.add_box(chx - hw_x, chx + hw_x, chy - hw_y, chy + hw_y, z_ch0, z_ch_crown)
        brick_dark.add_box(chx - hw_x - 0.03, chx - hw_x + 0.02, chy - 0.34, chy + 0.34, 14.65, 15.62)
        stone.add_box(chx - hw_x - 0.07, chx + hw_x + 0.07, chy - hw_y - 0.07, chy + hw_y + 0.07, 15.10, 15.25)
        stone.add_box(chx - hw_x - 0.09, chx + hw_x + 0.09, chy - hw_y - 0.09, chy + hw_y + 0.09, 15.72, 15.86)
        brick.add_box(chx - hw_x - 0.06, chx + hw_x + 0.06, chy - hw_y - 0.06, chy + hw_y + 0.06, 15.86, z_ch_crown)
        stone.add_box(chx - hw_x - 0.13, chx + hw_x + 0.13, chy - hw_y - 0.13, chy + hw_y + 0.13, z_ch_crown, z_ch_crown + 0.12)
        # Triple Victorian/Meiji tapered terracotta chimney pots with flared crown collars
        for fy_off in (-0.42, 0.0, 0.42):
            terracotta.add_cylinder_z(chx, chy + fy_off, z_ch_crown + 0.12, z_ch_crown + 0.58, 0.145, 0.115, segs=8)
            terracotta.add_cylinder_z(chx, chy + fy_off, z_ch_crown + 0.58, z_ch_crown + 0.70, 0.142, 0.132, segs=8)
            dark_stone.add_cylinder_z(chx, chy + fy_off, z_ch_crown + 0.68, z_ch_crown + 0.71, 0.095, 0.095, segs=8)

    # 10C. Corner Oxidized Copper Downspouts with Brass Clamps (X >= -4.26m)
    for py_pipe in (Y0 + 0.14, Y1 - 0.14):
        px_pipe = X0 - 0.15
        teal_dark.add_frustum(
            px_pipe - 0.10, px_pipe + 0.10, py_pipe - 0.12, py_pipe + 0.12, 12.96,
            px_pipe - 0.15, px_pipe + 0.14, py_pipe - 0.18, py_pipe + 0.18, 13.34,
        )
        brass.add_box(px_pipe - 0.16, px_pipe + 0.14, py_pipe - 0.19, py_pipe + 0.19, 13.30, 13.36)
        teal.add_cylinder_z(px_pipe, py_pipe, 0.46, 12.96, 0.055, segs=8)
        teal_dark.add_seg_bar((px_pipe, py_pipe, 0.48), (px_pipe - 0.12, py_pipe, 0.28), 0.052, 0.052)
        for cz_clamp in (1.30, 3.10, 4.90, 6.70, 8.50, 10.30, 12.10):
            brass.add_cylinder_z(px_pipe, py_pipe, cz_clamp - 0.035, cz_clamp + 0.035, 0.072, segs=8)
            brass.add_box(px_pipe, X0 + 0.02, py_pipe - 0.025, py_pipe + 0.025, cz_clamp - 0.025, cz_clamp + 0.025)

    # 10D. Ground-Floor Deep-Green Gold-Framed Shopfront Signboards
    for by in front_bays_y:
        sb_hw = 1.18
        z_sb0, z_sb1 = 4.94, 5.34
        x_sb_back = X0 - 0.06
        x_sb_face = X0 - 0.18
        x_sb_trim = X0 - 0.23
        teal_dark.add_box(x_sb_face, x_sb_back, by - sb_hw, by + sb_hw, z_sb0, z_sb1)
        brass.add_box(x_sb_trim, x_sb_back, by - sb_hw - 0.05, by + sb_hw + 0.05, z_sb1 - 0.04, z_sb1 + 0.04)
        brass.add_box(x_sb_trim, x_sb_back, by - sb_hw - 0.05, by + sb_hw + 0.05, z_sb0 - 0.04, z_sb0 + 0.04)
        brass.add_box(x_sb_trim, x_sb_back, by - sb_hw - 0.05, by - sb_hw + 0.04, z_sb0, z_sb1)
        brass.add_box(x_sb_trim, x_sb_back, by + sb_hw - 0.04, by + sb_hw + 0.05, z_sb0, z_sb1)
        z_mid = 0.5 * (z_sb0 + z_sb1)
        brass.add_box(x_sb_trim + 0.01, x_sb_face + 0.01, by - 0.86, by - 0.24, z_mid - 0.022, z_mid + 0.022)
        brass.add_box(x_sb_trim + 0.01, x_sb_face + 0.01, by + 0.24, by + 0.86, z_mid - 0.022, z_mid + 0.022)
        brass.add_box(x_sb_trim, x_sb_face + 0.01, by - 0.14, by + 0.14, z_mid - 0.09, z_mid + 0.09)

    # 10E. Granite Plinth Cast-Iron Basement Ventilation Grates (-X front)
    def add_vent_grate_x(y_c, half_w, z0, z1, arched=False):
        x_back = X0 - 0.105
        x_bar = X0 - 0.135
        x_frame = X0 - 0.155
        stone.add_box(x_frame, X0 - 0.06, y_c - half_w - 0.06, y_c + half_w + 0.06, z0 - 0.05, z0)
        stone.add_box(x_frame, X0 - 0.06, y_c - half_w - 0.06, y_c + half_w + 0.06, z1, z1 + 0.05)
        stone.add_box(x_frame, X0 - 0.06, y_c - half_w - 0.06, y_c - half_w, z0, z1)
        stone.add_box(x_frame, X0 - 0.06, y_c + half_w, y_c + half_w + 0.06, z0, z1)
        dark_stone.add_box(x_back, X0 - 0.06, y_c - half_w, y_c + half_w, z0, z1)
        zm = 0.5 * (z0 + z1)
        iron.add_box(x_bar, x_back, y_c - half_w + 0.02, y_c + half_w - 0.02, zm - 0.015, zm + 0.015)
        n_bars = max(3, int(round((2.0 * half_w) / 0.12)))
        for k in range(1, n_bars):
            by_bar = (y_c - half_w) + (2.0 * half_w) * (k / n_bars)
            iron.add_box(x_bar, x_back, by_bar - 0.014, by_bar + 0.014, z0 + 0.02, z1 - 0.02)
        if arched:
            iron.add_arch_ring_x(x_bar - 0.005, x_back, y_c, z0 + 0.03, half_w * 0.55, half_w * 0.62, segs=8)

    add_vent_grate_x(-3.80, 0.54, 0.30, 0.70, arched=True)
    add_vent_grate_x(3.80, 0.54, 0.30, 0.70, arched=True)
    add_vent_grate_x(-5.42, 0.26, 0.32, 0.68, arched=False)
    add_vent_grate_x(5.42, 0.26, 0.32, 0.68, arched=False)

    # Finalize visual builders & merge into one clean multi-material mesh node
    builders = [
        brick,
        brick_dark,
        stone,
        dark_stone,
        teal,
        teal_dark,
        iron,
        brass,
        glow,
        sign_green,
    ]
    objects = [b.finalize(col) for b in dict.fromkeys(builders) if len(b.bm.verts) > 0]

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    # Audit vertices, faces, normals, and bounding box on visual geometry
    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))
    zero_normals = 0
    for obj in objects:
        me = obj.data
        for poly in me.polygons:
            if poly.normal.length < 1e-6:
                zero_normals += 1
        for v in me.vertices:
            co = obj.matrix_world @ v.co
            min_co.x = min(min_co.x, co.x)
            min_co.y = min(min_co.y, co.y)
            min_co.z = min(min_co.z, co.z)
            max_co.x = max(max_co.x, co.x)
            max_co.y = max(max_co.y, co.y)
            max_co.z = max(max_co.z, co.z)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    merged = bpy.context.view_layer.objects.active
    merged.name = "RedBrickTeal"
    merged.data.name = "RedBrickTealMesh"

    # Purge any unused material slots
    used_mat_indices = {p.material_index for p in merged.data.polygons}
    for idx in range(len(merged.data.materials) - 1, -1, -1):
        if idx not in used_mat_indices or merged.data.materials[idx] is None:
            merged.data.materials.pop(index=idx)

    # =========================================================================
    # 11. CLEAN EXTERIOR COLLIDER (-colonly) FOR GODOT 4.8
    # =========================================================================
    col_builder = MeshBuilder("RedBrickTeal_Exterior-colonly", None)
    # Main building envelope + basement plinth (matches exterior masonry hull)
    col_builder.add_box(X0 - 0.16, X1 + 0.08, Y0 - 0.16, Y1 + 0.16, -3.20, 13.74)
    # Mansard roof prism collider
    col_builder.add_frustum(
        X0 - 0.16, X1 + 0.08, Y0 - 0.16, Y1 + 0.16, 13.74,
        X0 + 1.15, X1 - 1.15, Y0 + 1.25, Y1 - 1.25, 15.00,
    )
    col_obj = col_builder.finalize(col)

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    # Triangle count across visual mesh (triangulated polygon count)
    visual_tris = sum(max(len(p.vertices) - 2, 1) for p in merged.data.polygons)
    col_tris = sum(max(len(p.vertices) - 2, 1) for p in col_obj.data.polygons)
    final_mats = len(merged.data.materials)
    final_verts = len(merged.data.vertices)
    final_faces = len(merged.data.polygons)

    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    size_bytes = os.path.getsize(OUTPUT_PATH)
    size_kb = size_bytes / 1024.0
    size_mb = size_bytes / (1024.0 * 1024.0)
    dims = max_co - min_co
    godot_min = Vector((min_co.x, min_co.z, -max_co.y))
    godot_max = Vector((max_co.x, max_co.z, -min_co.y))

    assert final_mats <= 12, f"Material count {final_mats} > 12"
    assert size_mb < 1.6, f"GLB size {size_mb:.3f} MB >= 1.6 MB"
    assert godot_min.y <= -3.19, f"Basement plinth min_y {godot_min.y:.3f}m > -3.19m"
    assert godot_min.x >= -4.45, f"Alley clearance violation min_x={godot_min.x:.3f}m < -4.45m"
    assert zero_normals == 0, f"Found {zero_normals} degenerate/zero normals"

    print("=== RedBrickTeal.glb Round 2 (R2-4) Export & Verification Report ===")
    print(f"Output      : {OUTPUT_PATH}")
    print(f"Nodes       : {[o.name for o in bpy.context.scene.objects]}")
    print(f"Materials   : {final_mats} / 12 max")
    print(f"Visual Mesh : {final_verts} verts | {final_faces} polys | {visual_tris} tris")
    print(f"Collider    : {col_obj.name} ({col_tris} tris)")
    print(
        f"Godot BBox  : Min({godot_min.x:.3f}, {godot_min.y:.3f}, {godot_min.z:.3f}) -> "
        f"Max({godot_max.x:.3f}, {godot_max.y:.3f}, {godot_max.z:.3f})"
    )
    print(f"Dimensions  : {dims.x:.2f}m (X) x {dims.z:.2f}m (Y_up) x {dims.y:.2f}m (Z)")
    print(f"File Size   : {size_bytes:,} bytes ({size_kb:.1f} KB / {size_mb:.3f} MB) [PASS < 1.6 MB]")
    print(f"Zero Normals: {zero_normals} [PASS]")
    print(f"Plinth Base : Y = {godot_min.y:.3f}m [PASS <= -3.20m]")
    print(f"Alley Clear : min_x = {godot_min.x:.3f}m [PASS >= -4.45m]")


if __name__ == "__main__":
    build_redbrick_teal()
