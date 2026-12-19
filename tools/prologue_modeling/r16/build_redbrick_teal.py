#!/usr/bin/env python3
"""
Round 16 Modeling Script: RedBrickTealBuilding.glb
Refined Tatsuno-style (Taisho / Republican era) Red Brick & Oxidized Teal Copper Cornice Building
for East of Babel (Prologue — Stepped Alley Right Flank).

Coordinate Contract (Blender, before export_yup=True -> Godot (X, Z, -Y)):
- Core Footprint: 12.0m along alley (Y in [-6.0, +6.0]) x 8.0m depth (X in [-4.0, +4.0])
- Alley Clearance Constraint: ALL -X projections (cornices, sconces, trim) strictly >= X = -4.45m
- Height: 15.0m (Z in [0.0, 15.0], base flush at Z = 0.0)
- Front facade faces -X (toward the Stepped Alley)
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix


REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
OUTPUT_PATH = os.path.join(
    REPO_ROOT, "assets", "architecture", "prologue_r16", "RedBrickTealBuilding.glb"
)

# Master Palette (from SCENE_SPEC.md)
PALETTE = {
    "RedBrick": ("#944232", 0.85, 0.0, None, 0.0),
    "RedBrickDark": ("#6E2F23", 0.88, 0.0, None, 0.0),
    "WhiteStone": ("#CFC6B4", 0.85, 0.0, None, 0.0),
    "WhiteStoneAged": ("#C4BAA7", 0.87, 0.0, None, 0.0),
    "AshlarStone": ("#7D7870", 0.86, 0.0, None, 0.0),
    "DarkStone": ("#59554F", 0.89, 0.0, None, 0.0),
    "AgedPlaster": ("#C7BEB0", 0.86, 0.0, None, 0.0),
    "TealCopper": ("#45736B", 0.36, 0.48, None, 0.0),
    "TealCopperDeep": ("#365F58", 0.40, 0.44, None, 0.0),
    "TealCopperDark": ("#2D4F4A", 0.38, 0.50, None, 0.0),
    "WroughtIron": ("#2B2E33", 0.40, 0.72, None, 0.0),
    "BrassTrim": ("#C8A055", 0.30, 0.82, None, 0.0),
    "ShopWindowGlow": ("#FFB850", 0.22, 0.0, "#FFB850", 2.4),
    "WarmWindowGlow": ("#E8A858", 0.26, 0.0, "#E8A858", 1.6),
    "LampGlobeGlow": ("#FFCA68", 0.15, 0.0, "#FFCA68", 4.5),
    "ShopSignGreen": ("#1B3B34", 0.42, 0.08, None, 0.0),
    "DisplayWood": ("#4A2E1E", 0.62, 0.0, None, 0.0),
    "CurtainCream": ("#E2D4B8", 0.82, 0.0, "#D9B472", 0.38),
    "InteriorWarmWall": ("#C49B68", 0.78, 0.0, "#D69848", 0.65),
    "CeramicWhite": ("#E6E2D8", 0.22, 0.0, None, 0.0),
    "AgedBronze": ("#6E5434", 0.42, 0.78, None, 0.0),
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

    def __init__(self, name: str, material: bpy.types.Material):
        self.name = name
        self.material = material
        self.bm = bmesh.new()

    def add_box(self, x0, x1, y0, y1, z0, z1):
        if x1 <= x0 or y1 <= y0 or z1 <= z0:
            return
        cx = 0.5 * (x0 + x1)
        cy = 0.5 * (y0 + y1)
        cz = 0.5 * (z0 + z1)
        sx = x1 - x0
        sy = y1 - y0
        sz = z1 - z0
        mat = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((sx, sy, sz, 1.0))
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
        """Tapered classical wedge keystone extruded along X (wider at top, narrower at bottom)."""
        p0 = (y_center - 0.5 * w_bot, z0)
        p1 = (y_center + 0.5 * w_bot, z0)
        p2 = (y_center + 0.5 * w_top, z1)
        p3 = (y_center - 0.5 * w_top, z1)
        self._add_extruded_quad_x(x0, x1, p0, p1, p2, p3)

    def add_wedge_keystone_y(self, y0, y1, x_center, w_bot, w_top, z0, z1):
        """Tapered classical wedge keystone extruded along Y."""
        p0 = (x_center - 0.5 * w_bot, z0)
        p1 = (x_center + 0.5 * w_bot, z0)
        p2 = (x_center + 0.5 * w_top, z1)
        p3 = (x_center - 0.5 * w_top, z1)
        self._add_extruded_quad_y(y0, y1, p0, p1, p2, p3)

    def add_cylinder_z(self, cx, cy, z0, z1, r, segs=8):
        if z1 <= z0:
            return
        h = z1 - z0
        mat = Matrix.Translation((cx, cy, 0.5 * (z0 + z1)))
        bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segs,
            radius1=r,
            radius2=r,
            depth=h,
            matrix=mat,
        )

    def add_seg_bar(self, p0, p1, half_w, half_h):
        """Add a slender rectangular bar connecting 3D points p0 -> p1 (horizontal or sloped)."""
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
        """Compact 8-segment lantern globe (low poly, crisp silhouette)."""
        mat = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((r_xy, r_xy, r_z, 1.0))
        bmesh.ops.create_icosphere(self.bm, subdivisions=1, radius=1.0, matrix=mat)

    def add_arch_spandrel_x(
        self, x0, x1, y_center, half_w, z_spring, z_top, radius, segs=10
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

    def add_arch_ring_x(self, x0, x1, y_center, z_spring, r_in, r_out, segs=10):
        for i in range(segs):
            a0 = math.pi * (i / segs)
            a1 = math.pi * ((i + 1) / segs)
            p0 = (y_center + r_in * math.cos(a0), z_spring + r_in * math.sin(a0))
            p1 = (y_center + r_out * math.cos(a0), z_spring + r_out * math.sin(a0))
            p2 = (y_center + r_out * math.cos(a1), z_spring + r_out * math.sin(a1))
            p3 = (y_center + r_in * math.cos(a1), z_spring + r_in * math.sin(a1))
            self._add_extruded_quad_x(x0, x1, p0, p1, p2, p3)

    def add_arch_voussoirs_x(
        self, x0, x1, y_center, z_spring, r_in, r_out, segs=10, parity=0
    ):
        """Alternating stone/brick voussoir blocks around a semicircular arch."""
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
        self, y0, y1, x_center, half_w, z_spring, z_top, radius, segs=10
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

    def add_arch_ring_y(self, y0, y1, x_center, z_spring, r_in, r_out, segs=10):
        for i in range(segs):
            a0 = math.pi * (i / segs)
            a1 = math.pi * ((i + 1) / segs)
            p0 = (x_center + r_in * math.cos(a0), z_spring + r_in * math.sin(a0))
            p1 = (x_center + r_out * math.cos(a0), z_spring + r_out * math.sin(a0))
            p2 = (x_center + r_out * math.cos(a1), z_spring + r_out * math.sin(a1))
            p3 = (x_center + r_in * math.cos(a1), z_spring + r_in * math.sin(a1))
            self._add_extruded_quad_y(y0, y1, p0, p1, p2, p3)

    def add_fanlight_spokes_x(self, x0, x1, y_center, z_spring, radius, count=5):
        """Radial wrought-iron spokes inside a semicircular arch fanlight."""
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

        mesh.materials.append(self.material)
        obj = bpy.data.objects.new(self.name, mesh)
        collection.objects.link(obj)
        return obj


def build_redbrick_teal_building():
    clear_scene()
    mats = create_materials()
    col = bpy.context.scene.collection

    brick = MeshBuilder("M_RedBrick", mats["RedBrick"])
    brick_dark = MeshBuilder("M_RedBrickDark", mats["RedBrickDark"])
    stone = MeshBuilder("M_WhiteStone", mats["WhiteStone"])
    ashlar = MeshBuilder("M_AshlarStone", mats["AshlarStone"])
    dark_stone = MeshBuilder("M_DarkStone", mats["DarkStone"])
    plaster = MeshBuilder("M_AgedPlaster", mats["AgedPlaster"])
    teal = MeshBuilder("M_TealCopper", mats["TealCopper"])
    teal_dark = MeshBuilder("M_TealCopperDark", mats["TealCopperDark"])
    iron = MeshBuilder("M_WroughtIron", mats["WroughtIron"])
    brass = MeshBuilder("M_BrassTrim", mats["BrassTrim"])
    shop_glow = MeshBuilder("M_ShopWindowGlow", mats["ShopWindowGlow"])
    glow = MeshBuilder("M_WarmWindowGlow", mats["WarmWindowGlow"])
    lamp_glow = MeshBuilder("M_LampGlobeGlow", mats["LampGlobeGlow"])
    sign_green = MeshBuilder("M_ShopSignGreen", mats["ShopSignGreen"])
    display_wood = MeshBuilder("M_DisplayWood", mats["DisplayWood"])
    stone_aged = MeshBuilder("M_WhiteStoneAged", mats["WhiteStoneAged"])
    teal_deep = MeshBuilder("M_TealCopperDeep", mats["TealCopperDeep"])
    curtain = MeshBuilder("M_CurtainCream", mats["CurtainCream"])
    interior_wall = MeshBuilder("M_InteriorWarmWall", mats["InteriorWarmWall"])
    ceramic = MeshBuilder("M_CeramicWhite", mats["CeramicWhite"])
    aged_bronze = MeshBuilder("M_AgedBronze", mats["AgedBronze"])

    # Footprint bounds:
    # Core wall on -X set at X0 = -3.96 so all projecting cornices/pilasters/sconces
    # stay STRICTLY >= -4.45m (max projection -4.42m)!
    X0, X1 = -3.96, 4.00
    Y0, Y1 = -6.00, 6.00

    # =========================================================================
    # 1. SOLID INTERIOR BACKING CORE (zero light leak, deep 0.72m window cavities)
    # =========================================================================
    dark_stone.add_box(X0 + 1.12, X1 - 0.55, Y0 + 0.58, Y1 - 0.58, -1.80, 13.55)

    # =========================================================================
    # 2. RUSTICATED BLUE-GREY GRANITE PLINTH & DEEP SLOPE SKIRT (Z = -1.80 -> 0.92m)
    #    Extends 1.80m below local ground (Godot Y = -1.80m) for solid cam7 grounding.
    # =========================================================================
    dark_stone.add_box(X0 - 0.20, X1 + 0.10, Y0 - 0.20, Y1 + 0.20, -1.80, -0.92)
    ashlar.add_box(X0 - 0.16, X1 + 0.06, Y0 - 0.16, Y1 + 0.16, -0.92, 0.00)
    dark_stone.add_box(X0 - 0.14, X1 + 0.04, Y0 - 0.14, Y1 + 0.14, 0.00, 0.26)
    ashlar.add_box(X0 - 0.09, X1 + 0.02, Y0 - 0.09, Y1 + 0.09, 0.26, 0.78)
    stone.add_box(X0 - 0.13, X1 + 0.04, Y0 - 0.13, Y1 + 0.13, 0.78, 0.92)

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
        # Deep 0.74m arcade piers
        brick.add_box(X0, X0 + 0.74, py0, py1, z_g0, z_g1)
        # Rusticated stone base block on each pier
        ashlar.add_box(X0 - 0.06, X0 + 0.74, py0 - 0.03, py1 + 0.03, z_g0, z_g0 + 0.42)
        # Bold Tatsuno white-stone horizontal band courses wrapping piers (high relief)
        for si, sz in enumerate((1.58, 2.24, 2.90)):
            (stone if si % 2 == 0 else stone_aged).add_box(X0 - 0.07, X0 + 0.76, py0 - 0.03, py1 + 0.03, sz, sz + 0.24)
        # Stepped impost capital at arch springline
        stone.add_box(X0 - 0.10, X0 + 0.76, py0 - 0.04, py1 + 0.04, z_g_spring - 0.20, z_g_spring - 0.06)
        stone.add_box(X0 - 0.14, X0 + 0.76, py0 - 0.06, py1 + 0.06, z_g_spring - 0.06, z_g_spring + 0.06)

    # Corner stone quoins alternating #CFC6B4 / #C4BAA7 weathered limestone
    for qi, qz in enumerate((1.24, 1.90, 2.56, 3.22, 4.10, 6.10, 6.80, 7.50, 8.20, 8.90)):
        qb = stone if qi % 2 == 0 else stone_aged
        for yq0, yq1 in ((Y0 - 0.06, Y0 + 0.34), (Y1 - 0.34, Y1 + 0.06)):
            qb.add_box(X0 - 0.08, X0 + 0.28, yq0, yq1, qz, qz + 0.26)

    for idx, by in enumerate(front_bays_y):
        # Solid red brick spandrel above semicircular arch
        brick.add_arch_spandrel_x(
            X0, X0 + 0.74, by, g_open_r, z_g_spring, z_g1, g_open_r, segs=10
        )
        # Recessed dark brick soffit lining inside arch reveals for shadow depth
        brick_dark.add_arch_ring_x(
            X0 + 0.06, X0 + 0.72, by, z_g_spring, g_open_r - 0.035, g_open_r - 0.015, segs=10
        )
        # Horizontal white stone band across upper spandrel
        stone.add_box(X0 - 0.06, X0 + 0.04, by - g_bay_half, by + g_bay_half, 4.78, 5.00)
        # Alternating Tatsuno brick & white-stone banded voussoirs
        stone.add_arch_voussoirs_x(
            X0 - 0.09, X0 - 0.01, by, z_g_spring, g_open_r - 0.02, g_open_r + 0.24, segs=10, parity=0
        )
        brick_dark.add_arch_voussoirs_x(
            X0 - 0.06, X0 - 0.01, by, z_g_spring, g_open_r - 0.02, g_open_r + 0.22, segs=10, parity=1
        )
        # Tapered protruding white-stone WEDGE KEYSTONE at arch crown
        stone.add_wedge_keystone_x(
            X0 - 0.16,
            X0 + 0.08,
            by,
            0.22,
            0.36,
            z_g_spring + g_open_r - 0.06,
            z_g_spring + g_open_r + 0.36,
        )

        # ---- Brass-Framed Arched Shopfronts (Center = Double Door, Flanks = Display Windows) ----
        is_door_bay = (idx == 1)
        x_sf_front = X0 + 0.44
        x_sf_back = X0 + 0.68

        if is_door_bay:
            # Recessed granite entrance steps
            dark_stone.add_box(X0 - 0.04, X0 + 0.50, by - g_open_r, by + g_open_r, 0.0, 0.18)
            ashlar.add_box(X0 + 0.12, X0 + 0.56, by - g_open_r, by + g_open_r, 0.18, 0.36)
            z_sf_bot = 0.36
            # Warm shop interior glow behind glazed double doors + fanlight
            shop_glow.add_box(
                x_sf_back, X0 + 0.74, by - g_open_r + 0.04, by + g_open_r - 0.04, z_sf_bot + 0.72, z_g_spring + g_open_r - 0.04
            )
            # Dark iron/wood lower door kickpanels with brass trim
            iron.add_box(x_sf_front + 0.04, x_sf_back, by - g_open_r + 0.06, by + g_open_r - 0.06, z_sf_bot, z_sf_bot + 0.72)
            # Full-width heavy brass kickplates (护脚铜板) along bottom of both door leaves
            brass.add_box(x_sf_front - 0.015, x_sf_front + 0.05, by - g_open_r + 0.08, by - 0.04, z_sf_bot + 0.02, z_sf_bot + 0.28)
            brass.add_box(x_sf_front - 0.015, x_sf_front + 0.05, by + 0.04, by + g_open_r - 0.08, z_sf_bot + 0.02, z_sf_bot + 0.28)
            # Framed brass lower door panel molding & mid push-bar
            brass.add_box(x_sf_front, x_sf_front + 0.05, by - g_open_r + 0.14, by - 0.10, z_sf_bot + 0.36, z_sf_bot + 0.66)
            brass.add_box(x_sf_front, x_sf_front + 0.05, by + 0.10, by + g_open_r - 0.14, z_sf_bot + 0.36, z_sf_bot + 0.66)
            brass.add_box(x_sf_front - 0.02, x_sf_front + 0.04, by - g_open_r + 0.12, by - 0.06, 1.12, 1.17)
            brass.add_box(x_sf_front - 0.02, x_sf_front + 0.04, by + 0.06, by + g_open_r - 0.12, 1.12, 1.17)
            # Ornate twin brass D-pull door handles (黄铜拉手: backplate + standoffs + grip)
            for dy in (-0.12, 0.12):
                brass.add_box(x_sf_front - 0.015, x_sf_front + 0.05, by + dy - 0.045, by + dy + 0.045, 1.24, 1.92)
                brass.add_box(x_sf_front - 0.095, x_sf_front - 0.01, by + dy - 0.022, by + dy + 0.022, 1.32, 1.37)
                brass.add_box(x_sf_front - 0.095, x_sf_front - 0.01, by + dy - 0.022, by + dy + 0.022, 1.79, 1.84)
                brass.add_cylinder_z(x_sf_front - 0.085, by + dy, 1.30, 1.86, 0.022, segs=6)
        else:
            # Display shopfront: low stone stallriser + brass window sill + warm display glow
            ashlar.add_box(X0 + 0.08, X0 + 0.74, by - g_open_r, by + g_open_r, z_g0, z_g0 + 0.62)
            stone.add_box(X0 - 0.06, X0 + 0.74, by - g_open_r - 0.04, by + g_open_r + 0.04, z_g0 + 0.62, z_g0 + 0.76)
            z_sf_bot = z_g0 + 0.76
            # Deepened showcase backing (0.56m behind glazing) with dark timber side cheeks
            shop_glow.add_box(
                X0 + 1.04, X0 + 1.12, by - g_open_r + 0.04, by + g_open_r - 0.04, z_sf_bot, z_g_spring + g_open_r - 0.04
            )
            display_wood.add_box(x_sf_back, X0 + 1.06, by - g_open_r, by - g_open_r + 0.06, z_sf_bot, z_g_spring + g_open_r)
            display_wood.add_box(x_sf_back, X0 + 1.06, by + g_open_r - 0.06, by + g_open_r, z_sf_bot, z_g_spring + g_open_r)
            display_wood.add_box(x_sf_back, X0 + 1.06, by - g_open_r, by + g_open_r, z_sf_bot - 0.04, z_sf_bot + 0.04)
            # Brass signboard plaque strip under transom
            brass.add_box(x_sf_front - 0.04, x_sf_front + 0.04, by - g_open_r + 0.10, by + g_open_r - 0.10, z_g_spring - 0.28, z_g_spring - 0.08)

        # Ornate outer BRASS arched frame & transom bar
        brass.add_box(x_sf_front, x_sf_back, by - g_open_r, by - g_open_r + 0.08, z_sf_bot, z_g_spring)
        brass.add_box(x_sf_front, x_sf_back, by + g_open_r - 0.08, by + g_open_r, z_sf_bot, z_g_spring)
        brass.add_box(x_sf_front - 0.03, x_sf_back, by - g_open_r, by + g_open_r, z_g_spring - 0.06, z_g_spring + 0.06)
        brass.add_arch_ring_x(x_sf_front, x_sf_back, by, z_g_spring, g_open_r - 0.08, g_open_r, segs=10)
        # Inner dark wrought-iron mullions + radial fanlight spokes
        for my in (-0.38, 0.0 if is_door_bay else 0.38, 0.38):
            iron.add_box(x_sf_front + 0.06, x_sf_back, by + my - 0.03, by + my + 0.03, z_sf_bot, z_g_spring)
        iron.add_box(x_sf_front + 0.06, x_sf_back, by - g_open_r + 0.08, by + g_open_r - 0.08, 2.55, 2.61)
        iron.add_fanlight_spokes_x(x_sf_front + 0.06, x_sf_back, by, z_g_spring, g_open_r - 0.08, count=6)

    # ---- Wall-Mounted Brass & Iron Sconce Lamps on Front Piers (4 lamps, X >= -4.40m) ----
    sconce_ys = [-5.44, -1.90, 1.90, 5.44]
    z_lamp = 2.86
    for ly in sconce_ys:
        # Backplate on pier face (X0 = -3.96)
        brass.add_box(X0 - 0.10, X0 - 0.02, ly - 0.09, ly + 0.09, z_lamp - 0.22, z_lamp + 0.22)
        # Wrought-iron projecting arm (reaches X0 - 0.36 = -4.32m)
        iron.add_box(X0 - 0.34, X0 - 0.08, ly - 0.03, ly + 0.03, z_lamp - 0.03, z_lamp + 0.03)
        iron.add_box(X0 - 0.26, X0 - 0.08, ly - 0.025, ly + 0.025, z_lamp - 0.20, z_lamp - 0.03)
        # Brass lamp hood & finial (reaches X0 - 0.42 = -4.38m, strictly >= -4.45m!)
        brass.add_box(X0 - 0.41, X0 - 0.21, ly - 0.11, ly + 0.11, z_lamp + 0.16, z_lamp + 0.23)
        brass.add_box(X0 - 0.36, X0 - 0.26, ly - 0.05, ly + 0.05, z_lamp + 0.23, z_lamp + 0.30)
        brass.add_box(X0 - 0.38, X0 - 0.24, ly - 0.08, ly + 0.08, z_lamp - 0.14, z_lamp - 0.09)
        # Warm glowing lantern globe
        lamp_glow.add_octa_globe(X0 - 0.31, ly, z_lamp + 0.04, 0.095, 0.12)

    # Side walls (Y = -6.0, +6.0) Ground Floor — 2 arched bays each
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
                stone.add_box(px0 - 0.02, px1 + 0.02, y_pro0, y_pro1, sz, sz + 0.24)
            stone.add_box(px0 - 0.02, px1 + 0.02, y_pro0 - 0.03, y_pro1 + 0.03, z_g_spring - 0.16, z_g_spring + 0.05)
        for bx in side_bays_x:
            brick.add_arch_spandrel_y(ya, yb, bx, sg_open_r, z_g_spring, z_g1, sg_open_r, segs=10)
            stone.add_box(bx - 1.5, bx + 1.5, y_pro0, y_pro1, 4.78, 5.00)
            stone.add_arch_ring_y(y_face - 0.08 if side_sign < 0 else y_face + 0.01, y_face - 0.01 if side_sign < 0 else y_face + 0.08, bx, z_g_spring, sg_open_r - 0.02, sg_open_r + 0.20, segs=10)
            stone.add_wedge_keystone_y(
                y_pro0 - 0.06, y_pro1 + 0.06, bx, 0.20, 0.32, z_g_spring + sg_open_r - 0.04, z_g_spring + sg_open_r + 0.30
            )
            stone.add_box(bx - sg_open_r, bx + sg_open_r, ya, yb, z_g0, z_g0 + 0.74)
            yg0 = y_in - 0.06 if side_sign < 0 else y_in
            yg1 = y_in if side_sign < 0 else y_in + 0.06
            glow.add_box(bx - sg_open_r + 0.02, bx + sg_open_r - 0.02, yg0, yg1, z_g0 + 0.74, z_g_spring + sg_open_r - 0.02)
            ym0 = y_in - 0.14 if side_sign < 0 else y_in + 0.06
            ym1 = y_in - 0.06 if side_sign < 0 else y_in + 0.14
            iron.add_box(bx - 0.03, bx + 0.03, ym0, ym1, z_g0 + 0.74, z_g_spring + sg_open_r - 0.02)
            iron.add_box(bx - sg_open_r, bx + sg_open_r, ym0, ym1, z_g_spring - 0.04, z_g_spring + 0.04)

    # Rear wall (+X) solid red brick with white stone bands
    brick.add_box(X1 - 0.55, X1, Y0, Y1, z_g0, 10.10)
    for sz in (1.58, 2.24, 2.90, 4.78, 6.42, 7.26, 8.10, 9.65):
        stone.add_box(X1 - 0.02, X1 + 0.05, Y0 - 0.02, Y1 + 0.02, sz, sz + 0.22)

    # =========================================================================
    # 4. MID-LEVEL WHITE STONE BELT COURSE & CORBELS (Z = 5.20 -> 5.76m)
    # =========================================================================
    # Deep recessed shadow groove under mid-level belt course
    dark_stone.add_box(X0 - 0.10, X1 + 0.04, Y0 - 0.10, Y1 + 0.10, 5.14, 5.20)
    stone_aged.add_box(X0 - 0.16, X1 + 0.08, Y0 - 0.16, Y1 + 0.16, 5.20, 5.40)
    stone.add_box(X0 - 0.24, X1 + 0.10, Y0 - 0.24, Y1 + 0.24, 5.40, 5.64)
    ashlar.add_box(X0 - 0.10, X1 + 0.04, Y0 - 0.10, Y1 + 0.10, 5.64, 5.76)

    # =========================================================================
    # 5. SECOND FLOOR — TATSUNO RED BRICK ARCHED GALLERY (Z = 5.76 -> 10.10m)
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
        # Pronounced Tatsuno white-stone horizontal bands
        for si, sz in enumerate((6.42, 7.26, 8.10)):
            (stone if si % 2 == 0 else stone_aged).add_box(X0 - 0.12, X0 + 0.76, py0 - 0.02, py1 + 0.02, sz, sz + 0.23)
        stone.add_box(X0 - 0.14, X0 + 0.76, py0 - 0.04, py1 + 0.04, z_f2_spring - 0.14, z_f2_spring + 0.06)

    for by in front_bays_y:
        # Brick apron & bold projecting stone sill with twin brackets
        brick.add_box(X0, X0 + 0.74, by - f2_open_r, by + f2_open_r, z_f2_0, z_f2_sill)
        stone.add_box(
            X0 - 0.18, X0 + 0.74, by - f2_open_r - 0.14, by + f2_open_r + 0.14, z_f2_sill - 0.10, z_f2_sill + 0.08
        )
        for br_y in (by - f2_open_r + 0.14, by + f2_open_r - 0.14):
            stone.add_box(X0 - 0.16, X0 + 0.02, br_y - 0.10, br_y + 0.10, z_f2_sill - 0.38, z_f2_sill - 0.10)
        # Deep arched cavity & spandrel
        brick.add_arch_spandrel_x(
            X0, X0 + 0.74, by, f2_open_r, z_f2_spring, z_f2_1, f2_open_r, segs=10
        )
        brick_dark.add_arch_ring_x(
            X0 + 0.06, X0 + 0.72, by, z_f2_spring, f2_open_r - 0.035, f2_open_r - 0.015, segs=10
        )
        stone.add_box(X0 - 0.06, X0 + 0.04, by - g_bay_half, by + g_bay_half, 9.65, 9.88)
        # Alternating stone/brick voussoirs + prominent tapered wedge keystone
        stone.add_arch_voussoirs_x(
            X0 - 0.10, X0 - 0.01, by, z_f2_spring, f2_open_r - 0.02, f2_open_r + 0.22, segs=10, parity=0
        )
        brick_dark.add_arch_voussoirs_x(
            X0 - 0.07, X0 - 0.01, by, z_f2_spring, f2_open_r - 0.02, f2_open_r + 0.20, segs=10, parity=1
        )
        stone.add_wedge_keystone_x(
            X0 - 0.16,
            X0 + 0.08,
            by,
            0.20,
            0.34,
            z_f2_spring + f2_open_r - 0.05,
            z_f2_spring + f2_open_r + 0.34,
        )
        # Warm glowing deep-recessed window pane
        glow.add_box(
            X0 + 0.66, X0 + 0.74, by - f2_open_r + 0.03, by + f2_open_r - 0.03, z_f2_sill + 0.08, z_f2_spring + f2_open_r - 0.03
        )
        # Crisp dark wrought-iron mullions + fanlight spokes
        iron.add_box(X0 + 0.56, X0 + 0.66, by - f2_open_r, by - f2_open_r + 0.06, z_f2_sill + 0.08, z_f2_spring)
        iron.add_box(X0 + 0.56, X0 + 0.66, by + f2_open_r - 0.06, by + f2_open_r, z_f2_sill + 0.08, z_f2_spring)
        iron.add_box(X0 + 0.56, X0 + 0.66, by - 0.035, by + 0.035, z_f2_sill + 0.08, z_f2_spring + f2_open_r - 0.03)
        for mz in (7.50, z_f2_spring):
            iron.add_box(X0 + 0.56, X0 + 0.66, by - f2_open_r, by + f2_open_r, mz - 0.035, mz + 0.035)
        iron.add_arch_ring_x(X0 + 0.56, X0 + 0.66, by, z_f2_spring, f2_open_r - 0.06, f2_open_r, segs=10)
        iron.add_fanlight_spokes_x(X0 + 0.56, X0 + 0.66, by, z_f2_spring, f2_open_r - 0.06, count=4)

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
                stone.add_box(px0 - 0.02, px1 + 0.02, y_pro0, y_pro1, sz, sz + 0.23)
        for bx in side_bays_x:
            brick.add_box(bx - sf2_open_r, bx + sf2_open_r, ya, yb, z_f2_0, z_f2_sill)
            stone.add_box(
                bx - sf2_open_r - 0.10, bx + sf2_open_r + 0.10, y_pro0 - 0.06, y_pro1 + 0.06, z_f2_sill - 0.08, z_f2_sill + 0.06
            )
            brick.add_arch_spandrel_y(ya, yb, bx, sf2_open_r, z_f2_spring, z_f2_1, sf2_open_r, segs=10)
            stone.add_box(bx - 1.5, bx + 1.5, y_pro0, y_pro1, 9.65, 9.88)
            stone.add_arch_ring_y(y_face - 0.09 if side_sign < 0 else y_face + 0.01, y_face - 0.01 if side_sign < 0 else y_face + 0.09, bx, z_f2_spring, sf2_open_r - 0.02, sf2_open_r + 0.19, segs=10)
            stone.add_wedge_keystone_y(
                y_pro0 - 0.06, y_pro1 + 0.06, bx, 0.18, 0.30, z_f2_spring + sf2_open_r - 0.04, z_f2_spring + sf2_open_r + 0.28
            )
            yg0 = y_in - 0.06 if side_sign < 0 else y_in
            yg1 = y_in if side_sign < 0 else y_in + 0.06
            glow.add_box(bx - sf2_open_r + 0.02, bx + sf2_open_r - 0.02, yg0, yg1, z_f2_sill + 0.06, z_f2_spring + sf2_open_r - 0.02)
            ym0 = y_in - 0.14 if side_sign < 0 else y_in + 0.06
            ym1 = y_in - 0.06 if side_sign < 0 else y_in + 0.14
            iron.add_box(bx - 0.03, bx + 0.03, ym0, ym1, z_f2_sill + 0.06, z_f2_spring + sf2_open_r - 0.02)
            iron.add_box(bx - sf2_open_r, bx + sf2_open_r, ym0, ym1, z_f2_spring - 0.035, z_f2_spring + 0.035)

    # =========================================================================
    # 6. MAIN WHITE STONE DENTIL CORNICE & PLASTER TRANSITION (Z = 10.10 -> 11.12m)
    #    (Projections strictly >= -4.32m)
    # =========================================================================
    # Deep shadow groove under main stone cornice & architrave
    dark_stone.add_box(X0 - 0.08, X1 + 0.04, Y0 - 0.08, Y1 + 0.08, 10.04, 10.10)
    stone_aged.add_box(X0 - 0.14, X1 + 0.08, Y0 - 0.14, Y1 + 0.14, 10.10, 10.28)
    dark_stone.add_box(X0 - 0.22, X1 + 0.09, Y0 - 0.22, Y1 + 0.22, 10.45, 10.50)
    dentil_w = 0.15
    dentil_step = 0.30
    y_cur = Y0 - 0.10
    while y_cur < Y1 + 0.06:
        stone.add_box(X0 - 0.26, X0 - 0.10, y_cur, y_cur + dentil_w, 10.28, 10.50)
        y_cur += dentil_step
    x_cur = X0 - 0.10
    while x_cur < X1 + 0.04:
        stone.add_box(x_cur, x_cur + dentil_w, Y0 - 0.26, Y0 - 0.10, 10.28, 10.50)
        stone.add_box(x_cur, x_cur + dentil_w, Y1 + 0.10, Y1 + 0.26, 10.28, 10.50)
        x_cur += dentil_step
    stone.add_box(X0 - 0.34, X1 + 0.14, Y0 - 0.34, Y1 + 0.34, 10.50, 10.74)
    plaster.add_box(X0 - 0.06, X1 + 0.02, Y0 - 0.06, Y1 + 0.06, 10.74, 11.12)

    # =========================================================================
    # 7. ICONIC OXIDIZED TEAL COPPER ATTIC, PAIRED ARCHED DORMERS & CORNER GABLE PILASTERS
    #    (Z = 11.12 -> 13.74m, strictly bounded at X >= -4.43m!)
    # =========================================================================
    z_a0 = 11.12
    z_a_sill = 11.42
    z_a_spring = 12.18
    z_a_top = 12.82
    z_a_frieze_top = 13.16

    # Stepped teal copper plinth molding
    teal_dark.add_box(X0 - 0.22, X1 + 0.12, Y0 - 0.22, Y1 + 0.22, z_a0, z_a0 + 0.15)
    teal.add_box(X0 - 0.16, X1 + 0.10, Y0 - 0.16, Y1 + 0.16, z_a0 + 0.15, z_a_sill)

    # Inner teal backing shell & rear wall
    teal_dark.add_box(X0 + 0.36, X1 - 0.02, Y0 + 0.34, Y1 - 0.34, z_a_sill, z_a_frieze_top)
    teal.add_box(X1 - 0.12, X1 + 0.08, Y0 - 0.12, Y1 + 0.12, z_a_sill, z_a_frieze_top)

    attic_r = 0.44
    pair_dx = 0.62

    # Sculpted Corner & Bay Gable Pilasters (fluted shaft + pedestal base + stepped capital)
    for p_idx, py_pil in enumerate((-5.86, -2.04, 2.04, 5.86)):
        is_corner = (p_idx == 0 or p_idx == 3)
        px_out = X0 - (0.30 if is_corner else 0.24)
        pw_half = 0.26 if is_corner else 0.22
        teal_dark.add_box(px_out, X0 + 0.38, py_pil - pw_half, py_pil + pw_half, z_a0 + 0.08, z_a_frieze_top)
        # Fluted vertical ribs on pilaster face
        for ry_off in (-0.11, 0.0, 0.11):
            teal.add_box(px_out - 0.04, px_out + 0.02, py_pil + ry_off - 0.035, py_pil + ry_off + 0.035, z_a_sill + 0.06, z_a_top - 0.06)
        # Capital & base molding
        teal_dark.add_box(px_out - 0.06, px_out + 0.08, py_pil - pw_half - 0.05, py_pil + pw_half + 0.05, z_a_top - 0.12, z_a_top + 0.04)
        brass.add_box(px_out - 0.07, px_out - 0.02, py_pil - pw_half, py_pil + pw_half, z_a_top - 0.15, z_a_top - 0.11)
        # Corner gable turret/pediment rise above cornice on the two alley-facing corners!
        if is_corner:
            teal_dark.add_box(px_out - 0.04, X0 + 0.20, py_pil - 0.34, py_pil + 0.34, 13.74, 14.12)
            teal.add_box(px_out - 0.08, X0 + 0.24, py_pil - 0.38, py_pil + 0.38, 14.12, 14.24)
            # Slender brass orb finial crowning each teal corner gable (X >= -4.24m)
            fx_c = px_out + 0.12
            brass.add_cylinder_z(fx_c, py_pil, 14.24, 14.34, 0.075, segs=6)
            brass.add_cylinder_z(fx_c, py_pil, 14.34, 14.76, 0.024, segs=6)
            brass.add_octa_globe(fx_c, py_pil, 14.56, 0.068, 0.072)

    for idx, by in enumerate(front_bays_y):
        # Corner pavilions step proud (-0.08m) like overhead_08.png
        step_x = -0.08 if idx != 1 else 0.0
        xf = X0 - 0.10 + step_x
        # Center mullion pilaster between paired arched dormers
        teal_dark.add_box(xf - 0.09, X0 + 0.38, by - 0.17, by + 0.17, z_a_sill, z_a_top)
        teal.add_box(xf - 0.13, xf - 0.04, by - 0.08, by + 0.08, z_a_sill, z_a_top)
        # Flanking cheek walls
        teal.add_box(xf, X0 + 0.38, by - 1.65, by - pair_dx - attic_r, z_a_sill, z_a_top)
        teal.add_box(xf, X0 + 0.38, by + pair_dx + attic_r, by + 1.65, z_a_sill, z_a_top)

        for wy in (by - pair_dx, by + pair_dx):
            teal.add_arch_spandrel_x(
                xf, X0 + 0.38, wy, attic_r, z_a_spring, z_a_top, attic_r, segs=8
            )
            # Molded dark-teal archivolt hood
            teal_dark.add_arch_ring_x(
                xf - 0.09, xf - 0.015, wy, z_a_spring, attic_r - 0.02, attic_r + 0.12, segs=8
            )
            # Brass keystone
            brass.add_box(
                xf - 0.12, xf - 0.02, wy - 0.06, wy + 0.06, z_a_spring + attic_r - 0.02, z_a_spring + attic_r + 0.14
            )
            # Recessed warm attic glow & crisp wrought-iron mullions
            glow.add_box(
                X0 + 0.28, X0 + 0.36, wy - attic_r + 0.03, wy + attic_r - 0.03, z_a_sill + 0.02, z_a_spring + attic_r - 0.03
            )
            iron.add_box(X0 + 0.20, X0 + 0.28, wy - 0.025, wy + 0.025, z_a_sill + 0.02, z_a_spring + attic_r - 0.03)
            iron.add_box(X0 + 0.20, X0 + 0.28, wy - attic_r, wy + attic_r, z_a_spring - 0.025, z_a_spring + 0.025)
            iron.add_box(X0 + 0.20, X0 + 0.28, wy - attic_r, wy + attic_r, z_a_sill + 0.36, z_a_sill + 0.41)
            iron.add_arch_ring_x(X0 + 0.20, X0 + 0.28, wy, z_a_spring, attic_r - 0.05, attic_r, segs=8)

        # Coffered classical frieze with geometric boss reliefs above each dormer pair
        teal.add_box(xf - 0.06, X0 + 0.38, by - 1.78, by + 1.78, z_a_top, z_a_frieze_top)
        for fy in (by - pair_dx, by + pair_dx):
            teal_dark.add_box(xf - 0.12, xf - 0.04, fy - 0.44, fy + 0.44, z_a_top + 0.05, z_a_frieze_top - 0.05)
            teal.add_box(xf - 0.15, xf - 0.10, fy - 0.24, fy + 0.24, z_a_top + 0.11, z_a_frieze_top - 0.11)

    # Side (+/-Y) Teal Attic Facades: 2 pairs of arched dormers per side
    for side_sign, y_face in ((-1, Y0), (1, Y1)):
        yf = y_face - 0.14 if side_sign < 0 else y_face + 0.14
        ya, yb = (yf, y_face + 0.36) if side_sign < 0 else (y_face - 0.36, yf)
        y_out0 = yf - 0.08 if side_sign < 0 else yf - 0.02
        y_out1 = yf + 0.02 if side_sign < 0 else yf + 0.08

        for px_pil in (-3.62, 0.0, 3.84):
            teal_dark.add_box(px_pil - 0.20, px_pil + 0.20, ya - 0.04, yb + 0.04, z_a0 + 0.10, z_a_frieze_top)

        for bx in side_bays_x:
            teal_dark.add_box(bx - 0.14, bx + 0.14, ya - 0.04, yb + 0.04, z_a_sill, z_a_top)
            teal.add_box(bx - 1.55, bx - pair_dx - attic_r, ya, yb, z_a_sill, z_a_top)
            teal.add_box(bx + pair_dx + attic_r, bx + 1.55, ya, yb, z_a_sill, z_a_top)
            for wx in (bx - pair_dx, bx + pair_dx):
                teal.add_arch_spandrel_y(ya, yb, wx, attic_r, z_a_spring, z_a_top, attic_r, segs=8)
                teal_dark.add_arch_ring_y(yf - 0.08 if side_sign < 0 else yf + 0.015, yf - 0.015 if side_sign < 0 else yf + 0.08, wx, z_a_spring, attic_r - 0.02, attic_r + 0.11, segs=8)
                yg0 = y_face + 0.26 if side_sign < 0 else y_face - 0.34
                yg1 = y_face + 0.34 if side_sign < 0 else y_face - 0.26
                glow.add_box(wx - attic_r + 0.03, wx + attic_r - 0.03, yg0, yg1, z_a_sill + 0.02, z_a_spring + attic_r - 0.03)
                ym0 = yg0 - 0.08 if side_sign < 0 else yg1
                ym1 = yg0 if side_sign < 0 else yg1 + 0.08
                iron.add_box(wx - 0.025, wx + 0.025, ym0, ym1, z_a_sill + 0.02, z_a_spring + attic_r - 0.03)
                iron.add_box(wx - attic_r, wx + attic_r, ym0, ym1, z_a_spring - 0.025, z_a_spring + 0.025)
            teal.add_box(bx - 1.55, bx + 1.55, ya - 0.04, yb + 0.04, z_a_top, z_a_frieze_top)

    # =========================================================================
    # 8. BOLD OXIDIZED TEAL CLASSICAL CORNICE, DENTILS & MODILLION BRACKETS
    #    (Z = 13.16 -> 13.74m | STRICTLY BOUNDED AT min_x = -4.42m >= -4.45m!)
    # =========================================================================
    # Deep shadow-reveal slot under top oxidized teal cornice
    iron.add_box(X0 - 0.22, X1 + 0.14, Y0 - 0.22, Y1 + 0.22, 13.10, 13.16)
    teal_dark.add_box(X0 - 0.30, X1 + 0.18, Y0 - 0.30, Y1 + 0.30, 13.16, 13.28)
    # Crisp dentil teeth + rhythmic modillion brackets along -X and +/-Y
    y_cur = Y0 - 0.26
    d_idx = 0
    while y_cur < Y1 + 0.20:
        if d_idx % 3 == 0:
            # Deeper modillion bracket
            teal_dark.add_box(X0 - 0.42, X0 - 0.24, y_cur, y_cur + 0.14, 13.24, 13.46)
        else:
            teal.add_box(X0 - 0.38, X0 - 0.24, y_cur, y_cur + 0.12, 13.28, 13.46)
        y_cur += 0.26
        d_idx += 1

    x_cur = X0 - 0.26
    while x_cur < X1 + 0.12:
        teal.add_box(x_cur, x_cur + 0.13, Y0 - 0.42, Y0 - 0.26, 13.28, 13.46)
        teal.add_box(x_cur, x_cur + 0.13, Y1 + 0.26, Y1 + 0.42, 13.28, 13.46)
        x_cur += 0.28

    # Top overhanging crown cornice (X0 - 0.46 = -4.42m, strictly >= -4.45m!)
    teal.add_box(X0 - 0.46, X1 + 0.24, Y0 - 0.48, Y1 + 0.48, 13.46, 13.64)
    teal_dark.add_box(X0 - 0.40, X1 + 0.20, Y0 - 0.42, Y1 + 0.42, 13.64, 13.74)

    # =========================================================================
    # 9. OXIDIZED COPPER MANSARD / HIPPED ROOF & STANDING SEAMS (Z = 13.74 -> 15.00m)
    # =========================================================================
    teal.add_frustum(
        X0 - 0.16, X1 + 0.06, Y0 - 0.18, Y1 + 0.18, 13.74,
        X0 + 1.15, X1 - 1.15, Y0 + 1.25, Y1 - 1.25, 14.84,
    )
    teal_dark.add_box(X0 + 1.10, X1 - 1.10, Y0 + 1.20, Y1 - 1.20, 14.84, 14.94)
    brass.add_box(X0 + 1.12, X1 - 1.12, Y0 + 1.22, Y1 - 1.22, 14.94, 15.00)

    # Standing-seam roof ribs along front slope (-X)
    for i in range(11):
        t = i / 10.0
        ry = (Y0 + 0.20) + t * ((Y1 - 0.20) - (Y0 + 0.20))
        for s in range(3):
            u0 = s / 3.0
            u1 = (s + 1) / 3.0
            xm0 = (X0 - 0.16) + u0 * 1.31
            xm1 = (X0 - 0.16) + u1 * 1.31
            zm0 = 13.74 + u0 * 1.10
            zm1 = 13.74 + u1 * 1.10
            teal_dark.add_box(xm0 - 0.03, xm1 + 0.02, ry - 0.03, ry + 0.03, zm0, zm1 + 0.05)

    # Rear corner brass finials (+X corners)
    for cy in (Y0 - 0.36, Y1 + 0.36):
        brass.add_box(X1 + 0.05, X1 + 0.21, cy - 0.08, cy + 0.08, 13.74, 14.06)
        brass.add_box(X1 + 0.09, X1 + 0.17, cy - 0.04, cy + 0.04, 14.06, 14.22)


    # =========================================================================
    # 10. ROUND 4 EURASIAN-ECLECTIC DETAILS
    #     (A) 2F Curved Cast-Iron Juliet Balconies + Stone Corbels (X >= -4.40m)
    #     (B) Twin Victorian/Taisho Red-Brick Roof Chimneys + Oxidized Copper Caps
    #     (C) Corner Oxidized Copper Downspouts + Brass Mounting Clamps
    #     (D) Ground-Floor Deep-Green Gold-Framed Shopfront Signboards
    # =========================================================================

    # 10A. Second-Floor Curved Cast-Iron Juliet Balconies (-X front 3 bays)
    for by in front_bays_y:
        bw = 1.12  # half-width along Y (total 2.24m spanning the 2F arched window)
        z_deck_top = z_f2_sill + 0.08  # 6.64m
        z_deck_bot = z_f2_sill - 0.10  # 6.46m
        z_rail_bot = z_deck_top + 0.06
        z_rail_mid = z_deck_top + 0.44
        z_rail_top = z_deck_top + 0.80  # 7.44m

        # Stepped classical stone corbel brackets (3 per balcony: left, center, right)
        for cy_off in (-bw + 0.22, 0.0, bw - 0.22):
            proj_c = 0.34 if cy_off == 0.0 else 0.26
            stone.add_box(X0 - proj_c, X0 + 0.02, by + cy_off - 0.11, by + cy_off + 0.11, z_deck_bot - 0.18, z_deck_bot)
            stone.add_box(X0 - proj_c * 0.72, X0 + 0.02, by + cy_off - 0.09, by + cy_off + 0.09, z_deck_bot - 0.38, z_deck_bot - 0.18)
            ashlar.add_box(X0 - proj_c * 0.45, X0 + 0.02, by + cy_off - 0.07, by + cy_off + 0.07, z_deck_bot - 0.52, z_deck_bot - 0.38)

        # Curved 6-segment bowed balcony profile (strictly X >= -4.39m >= -4.45m)
        segs_b = 6
        bow_pts = []
        for k in range(segs_b + 1):
            u = -1.0 + 2.0 * (k / segs_b)  # -1 .. +1
            py = by + u * bw
            # Smooth elliptical bow: 0.18m at ends -> 0.41m at center (X = -4.37m)
            proj = 0.18 + 0.23 * math.cos(0.5 * math.pi * u)
            px = X0 - proj
            bow_pts.append((px, py))

        # Bowed stone deck slab (faceted prisms from wall X0 to bow_pts)
        for k in range(segs_b):
            x_a, y_a = bow_pts[k]
            x_b, y_b = bow_pts[k + 1]
            # Extrude polygon in X-Y from z_deck_bot to z_deck_top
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

        # Cast-iron curved top handrail, mid rail, bottom rail & filigree X-scrollwork
        for k in range(segs_b):
            x_a, y_a = bow_pts[k]
            x_b, y_b = bow_pts[k + 1]
            # Slightly inset from slab outer lip -> max X = -4.35m
            xa_r, xb_r = x_a + 0.02, x_b + 0.02
            iron.add_seg_bar((xa_r, y_a, z_rail_top), (xb_r, y_b, z_rail_top), 0.026, 0.026)
            iron.add_seg_bar((xa_r, y_a, z_rail_mid), (xb_r, y_b, z_rail_mid), 0.016, 0.016)
            iron.add_seg_bar((xa_r, y_a, z_rail_bot), (xb_r, y_b, z_rail_bot), 0.020, 0.020)
            # Decorative diamond / X-scroll filigree in upper & lower panels
            iron.add_seg_bar((xa_r, y_a, z_rail_bot), (xb_r, y_b, z_rail_mid), 0.012, 0.012)
            iron.add_seg_bar((xa_r, y_a, z_rail_mid), (xb_r, y_b, z_rail_bot), 0.012, 0.012)
            iron.add_seg_bar((xa_r, y_a, z_rail_mid), (xb_r, y_b, z_rail_top), 0.012, 0.012)
            iron.add_seg_bar((xa_r, y_a, z_rail_top), (xb_r, y_b, z_rail_mid), 0.012, 0.012)

        # Vertical wrought-iron balusters + return rails anchored into brick wall
        for k, (px, py) in enumerate(bow_pts):
            px_r = px + 0.02
            r_post = 0.024 if (k == 0 or k == segs_b) else 0.016
            iron.add_box(px_r - r_post, px_r + r_post, py - r_post, py + r_post, z_deck_top, z_rail_top + 0.04)
            if k == 0 or k == segs_b:
                # Wall return rails
                iron.add_seg_bar((px_r, py, z_rail_top), (X0 + 0.02, py, z_rail_top), 0.022, 0.022)
                iron.add_seg_bar((px_r, py, z_rail_bot), (X0 + 0.02, py, z_rail_bot), 0.018, 0.018)
                # Small brass finial knob on end posts
                brass.add_box(px_r - 0.035, px_r + 0.035, py - 0.035, py + 0.035, z_rail_top + 0.03, z_rail_top + 0.11)

    # 10B. Twin Victorian/Taisho Red-Brick Roof Chimneys with White Stone Bands & Oxidized Copper Caps
    for chy in (-3.35, 3.35):
        chx = 2.05  # rear roof slope (+X side) for rich upward skyline layering
        hw_x, hw_y = 0.54, 0.72
        z_ch0 = 14.00
        z_ch_crown = 16.02
        # Main red brick shaft
        brick.add_box(chx - hw_x, chx + hw_x, chy - hw_y, chy + hw_y, z_ch0, z_ch_crown)
        # Recessed dark brick vertical decorative panels on -X and +/-Y faces
        brick_dark.add_box(chx - hw_x - 0.03, chx - hw_x + 0.02, chy - 0.34, chy + 0.34, 14.65, 15.62)
        brick_dark.add_box(chx - 0.24, chx + 0.24, chy - hw_y - 0.03, chy - hw_y + 0.02, 14.65, 15.62)
        brick_dark.add_box(chx - 0.24, chx + 0.24, chy + hw_y - 0.02, chy + hw_y + 0.03, 14.65, 15.62)
        # White stone belt courses & corbeled crown
        stone.add_box(chx - hw_x - 0.07, chx + hw_x + 0.07, chy - hw_y - 0.07, chy + hw_y + 0.07, 15.10, 15.25)
        stone.add_box(chx - hw_x - 0.09, chx + hw_x + 0.09, chy - hw_y - 0.09, chy + hw_y + 0.09, 15.72, 15.86)
        brick.add_box(chx - hw_x - 0.06, chx + hw_x + 0.06, chy - hw_y - 0.06, chy + hw_y + 0.06, 15.86, z_ch_crown)
        stone.add_box(chx - hw_x - 0.13, chx + hw_x + 0.13, chy - hw_y - 0.13, chy + hw_y + 0.13, z_ch_crown, z_ch_crown + 0.12)
        # Twin flue pots
        for fy_off in (-0.30, 0.30):
            dark_stone.add_cylinder_z(chx, chy + fy_off, z_ch_crown + 0.12, z_ch_crown + 0.34, 0.14, segs=8)
        # 4 wrought-iron canopy support posts
        for sx in (-hw_x + 0.08, hw_x - 0.08):
            for sy in (-hw_y + 0.10, hw_y - 0.10):
                iron.add_box(chx + sx - 0.03, chx + sx + 0.03, chy + sy - 0.03, chy + sy + 0.03, z_ch_crown + 0.12, z_ch_crown + 0.46)
        # Pitched oxidized copper rain cap + brass ridge trim
        teal_dark.add_box(chx - hw_x - 0.14, chx + hw_x + 0.14, chy - hw_y - 0.14, chy + hw_y + 0.14, z_ch_crown + 0.44, z_ch_crown + 0.50)
        teal.add_frustum(
            chx - hw_x - 0.14, chx + hw_x + 0.14, chy - hw_y - 0.14, chy + hw_y + 0.14, z_ch_crown + 0.50,
            chx - 0.16, chx + 0.16, chy - 0.32, chy + 0.32, z_ch_crown + 0.74,
        )
        brass.add_box(chx - 0.05, chx + 0.05, chy - 0.34, chy + 0.34, z_ch_crown + 0.74, z_ch_crown + 0.80)

    # 10C. Corner Oxidized Copper Downspouts with Brass Clamps (2 front corners, X >= -4.26m)
    for dy_sign, py_pipe in ((-1, Y0 + 0.14), (1, Y1 - 0.14)):
        px_pipe = X0 - 0.15  # -4.11m
        # Ornate stepped copper hopper head right beneath the teal cornice
        teal_dark.add_frustum(
            px_pipe - 0.10, px_pipe + 0.10, py_pipe - 0.12, py_pipe + 0.12, 12.96,
            px_pipe - 0.15, px_pipe + 0.14, py_pipe - 0.18, py_pipe + 0.18, 13.34,
        )
        brass.add_box(px_pipe - 0.16, px_pipe + 0.14, py_pipe - 0.19, py_pipe + 0.19, 13.30, 13.36)
        # Main vertical 8-sided oxidized copper downspout pipe
        teal.add_cylinder_z(px_pipe, py_pipe, 0.46, 12.96, 0.055, segs=8)
        # Bottom angled discharge shoe above stone plinth
        teal_dark.add_seg_bar((px_pipe, py_pipe, 0.48), (px_pipe - 0.12, py_pipe, 0.28), 0.052, 0.052)
        # Brass mounting clamps (抱箍) every ~1.8m
        for cz_clamp in (1.30, 3.10, 4.90, 6.70, 8.50, 10.30, 12.10):
            brass.add_cylinder_z(px_pipe, py_pipe, cz_clamp - 0.035, cz_clamp + 0.035, 0.072, segs=8)
            brass.add_box(px_pipe, X0 + 0.02, py_pipe - 0.025, py_pipe + 0.025, cz_clamp - 0.025, cz_clamp + 0.025)

    # 10D. Ground-Floor Deep-Green Gold-Framed Shopfront Horizontal Signboards (-X 3 bays)
    for by in front_bays_y:
        sb_hw = 1.18  # 2.36m wide horizontal plaque
        z_sb0, z_sb1 = 4.94, 5.34
        x_sb_back = X0 - 0.06
        x_sb_face = X0 - 0.18  # -4.14m
        x_sb_trim = X0 - 0.23  # -4.19m (strictly >= -4.45m)
        # Deep lacquer-green signboard core
        sign_green.add_box(x_sb_face, x_sb_back, by - sb_hw, by + sb_hw, z_sb0, z_sb1)
        # Beveled gold/brass outer border frame (top, bottom, left, right)
        brass.add_box(x_sb_trim, x_sb_back, by - sb_hw - 0.05, by + sb_hw + 0.05, z_sb1 - 0.04, z_sb1 + 0.04)
        brass.add_box(x_sb_trim, x_sb_back, by - sb_hw - 0.05, by + sb_hw + 0.05, z_sb0 - 0.04, z_sb0 + 0.04)
        brass.add_box(x_sb_trim, x_sb_back, by - sb_hw - 0.05, by - sb_hw + 0.04, z_sb0, z_sb1)
        brass.add_box(x_sb_trim, x_sb_back, by + sb_hw - 0.04, by + sb_hw + 0.05, z_sb0, z_sb1)
        # Subtle embossed gold geometric emblem & flanking rule lines (no illegible text)
        z_mid = 0.5 * (z_sb0 + z_sb1)
        brass.add_box(x_sb_trim + 0.01, x_sb_face + 0.01, by - 0.86, by - 0.24, z_mid - 0.022, z_mid + 0.022)
        brass.add_box(x_sb_trim + 0.01, x_sb_face + 0.01, by + 0.24, by + 0.86, z_mid - 0.022, z_mid + 0.022)
        brass.add_box(x_sb_trim, x_sb_face + 0.01, by - 0.14, by + 0.14, z_mid - 0.09, z_mid + 0.09)
        # 4 corner brass rosettes
        for sy_c in (-sb_hw + 0.10, sb_hw - 0.10):
            for sz_c in (z_sb0 + 0.08, z_sb1 - 0.08):
                brass.add_box(x_sb_trim - 0.01, x_sb_face + 0.01, by + sy_c - 0.03, by + sy_c + 0.03, sz_c - 0.03, sz_c + 0.03)


    # =========================================================================
    # 11. ROUND 5 CLOSE-UP NARRATIVE DETAILS
    #     (A) Ground-Floor Shopfront Interior Display Silhouettes (Wood Stands,
    #         Vintage Brass Desk Lamps, Stacked Hardcover Books, Gentleman's Hat Stands)
    #     (B) Granite Plinth Recessed Cast-Iron Basement Ventilation Grates
    # =========================================================================

    # 11A. Ground-Floor Display Showcase Props (flanking bays Y = -3.80, +3.80)
    for d_idx, by in enumerate((-3.80, 3.80)):
        z_floor = z_g0 + 0.78  # 1.70m (right on display sill floor)
        x_p_front = X0 + 0.70  # -3.26m (0.02m clear behind iron mullions at -3.28m)
        x_p_back = X0 + 1.02   # -2.94m (0.02m clear in front of warm amber backdrop at -2.92m)
        x_p_mid = 0.5 * (x_p_front + x_p_back)

        # Two-tier dark walnut display pedestal
        display_wood.add_box(x_p_front, x_p_back, by - 0.96, by + 0.96, z_floor, z_floor + 0.14)
        display_wood.add_box(x_p_front + 0.04, x_p_back - 0.02, by - 0.42, by + 0.42, z_floor + 0.14, z_floor + 0.30)
        brass.add_box(x_p_front - 0.01, x_p_front + 0.02, by - 0.96, by + 0.96, z_floor + 0.11, z_floor + 0.14)

        # Mirror layout slightly between left & right shopfronts for organic narrative variety
        s = 1.0 if d_idx == 0 else -1.0

        # 1) Vintage Brass Banker / Desk Lamp Silhouette (on raised center-side riser)
        ly = by - 0.16 * s
        lx = x_p_mid
        z_lb = z_floor + 0.30
        brass.add_cylinder_z(lx, ly, z_lb, z_lb + 0.04, 0.09, segs=8)
        brass.add_cylinder_z(lx, ly, z_lb + 0.04, z_lb + 0.36, 0.02, segs=6)
        brass.add_box(lx - 0.05, lx + 0.05, ly - 0.11, ly + 0.11, z_lb + 0.34, z_lb + 0.39)
        sign_green.add_frustum(
            lx - 0.10, lx + 0.10, ly - 0.14, ly + 0.14, z_lb + 0.35,
            lx - 0.06, lx + 0.06, ly - 0.09, ly + 0.09, z_lb + 0.46,
        )
        lamp_glow.add_octa_globe(lx, ly, z_lb + 0.33, 0.045, 0.045)

        # 2) Stacked Hardcover Books (4 staggered volumes on side pedestal)
        by_bk = by + 0.62 * s
        z_bk = z_floor + 0.14
        book_specs = [
            (0.24, 0.32, 0.055, brick_dark, 0.00),
            (0.22, 0.29, 0.050, sign_green, 0.02),
            (0.20, 0.27, 0.048, brick_dark, -0.02),
            (0.18, 0.24, 0.045, iron, 0.01),
        ]
        for bx_sz, by_sz, bz_h, cover_b, y_jit in book_specs:
            # Cover + slightly inset white paper pages
            cover_b.add_box(
                x_p_mid - 0.5 * bx_sz, x_p_mid + 0.5 * bx_sz,
                by_bk + y_jit - 0.5 * by_sz, by_bk + y_jit + 0.5 * by_sz,
                z_bk, z_bk + bz_h,
            )
            stone.add_box(
                x_p_mid - 0.5 * bx_sz - 0.005, x_p_mid + 0.5 * bx_sz - 0.015,
                by_bk + y_jit - 0.5 * by_sz + 0.015, by_bk + y_jit + 0.5 * by_sz - 0.015,
                z_bk + 0.008, z_bk + bz_h - 0.008,
            )
            z_bk += bz_h
        # One upright leaning volume beside the stack
        sign_green.add_box(x_p_mid - 0.10, x_p_mid + 0.10, by_bk - 0.24 * s - 0.03, by_bk - 0.24 * s + 0.03, z_floor + 0.14, z_floor + 0.42)

        # 3) Gentleman's Hat Stand + Top Hat / Bowler Silhouette (opposite side of display)
        hy = by - 0.64 * s
        hx = x_p_mid
        z_hb = z_floor + 0.14
        brass.add_cylinder_z(hx, hy, z_hb, z_hb + 0.04, 0.085, segs=8)
        brass.add_cylinder_z(hx, hy, z_hb + 0.04, z_hb + 0.48, 0.018, segs=6)
        brass.add_cylinder_z(hx, hy, z_hb + 0.46, z_hb + 0.50, 0.06, segs=8)
        if d_idx == 0:
            # Classic 1900s Top Hat silhouette
            iron.add_cylinder_z(hx, hy, z_hb + 0.49, z_hb + 0.52, 0.18, segs=8)
            iron.add_cylinder_z(hx, hy, z_hb + 0.52, z_hb + 0.72, 0.115, segs=8)
            brass.add_cylinder_z(hx, hy, z_hb + 0.52, z_hb + 0.555, 0.122, segs=8)
        else:
            # Classic 1900s Bowler / Derby Hat silhouette
            iron.add_cylinder_z(hx, hy, z_hb + 0.49, z_hb + 0.52, 0.17, segs=8)
            iron.add_octa_globe(hx, hy, z_hb + 0.56, 0.12, 0.11)
            brass.add_cylinder_z(hx, hy, z_hb + 0.52, z_hb + 0.55, 0.126, segs=8)

    # 11B. Granite Plinth Cast-Iron Basement Ventilation Grates (-X front & +/-Y sides)
    # Recessed dark backing + stone frame + cast-iron bars, strictly X >= -4.15m
    def add_vent_grate_x(y_c, half_w, z0, z1, arched=False):
        x_back = X0 - 0.105
        x_bar = X0 - 0.135
        x_frame = X0 - 0.155  # -4.115m (strictly >= -4.45m, >=0.015m offset from plinth)
        # Stone frame surround
        stone.add_box(x_frame, X0 - 0.06, y_c - half_w - 0.06, y_c + half_w + 0.06, z0 - 0.05, z0)
        stone.add_box(x_frame, X0 - 0.06, y_c - half_w - 0.06, y_c + half_w + 0.06, z1, z1 + 0.05)
        stone.add_box(x_frame, X0 - 0.06, y_c - half_w - 0.06, y_c - half_w, z0, z1)
        stone.add_box(x_frame, X0 - 0.06, y_c + half_w, y_c + half_w + 0.06, z0, z1)
        # Dark shadow cavity backing
        dark_stone.add_box(x_back, X0 - 0.06, y_c - half_w, y_c + half_w, z0, z1)
        # Cast-iron outer bezel
        iron.add_box(x_frame + 0.005, x_back, y_c - half_w, y_c + half_w, z0, z0 + 0.03)
        iron.add_box(x_frame + 0.005, x_back, y_c - half_w, y_c + half_w, z1 - 0.03, z1)
        iron.add_box(x_frame + 0.005, x_back, y_c - half_w, y_c - half_w + 0.03, z0, z1)
        iron.add_box(x_frame + 0.005, x_back, y_c + half_w - 0.03, y_c + half_w, z0, z1)
        # Horizontal mid bar + evenly spaced vertical cast-iron grate bars
        zm = 0.5 * (z0 + z1)
        iron.add_box(x_bar, x_back, y_c - half_w + 0.02, y_c + half_w - 0.02, zm - 0.015, zm + 0.015)
        n_bars = max(3, int(round((2.0 * half_w) / 0.11)))
        for k in range(1, n_bars):
            by_bar = (y_c - half_w) + (2.0 * half_w) * (k / n_bars)
            iron.add_box(x_bar, x_back, by_bar - 0.014, by_bar + 0.014, z0 + 0.02, z1 - 0.02)
        if arched:
            # Semicircular ornamental iron arch rib inside wide grate
            iron.add_arch_ring_x(x_bar - 0.005, x_back, y_c, z0 + 0.03, half_w * 0.55, half_w * 0.62, segs=8)

    # Wide symmetrical basement vents under flanking shopfronts
    add_vent_grate_x(-3.80, 0.54, 0.30, 0.70, arched=True)
    add_vent_grate_x(3.80, 0.54, 0.30, 0.70, arched=True)
    # Compact pier-base vents on outer piers
    add_vent_grate_x(-5.42, 0.26, 0.32, 0.68, arched=False)
    add_vent_grate_x(5.42, 0.26, 0.32, 0.68, arched=False)

    # Side (+/-Y) granite plinth basement vents (2 symmetrical per side)
    for side_sign, y_face in ((-1, Y0), (1, Y1)):
        y_bk = y_face - 0.10 if side_sign < 0 else y_face + 0.06
        y_br = y_face - 0.13 if side_sign < 0 else y_face + 0.10
        y_fr = y_face - 0.15 if side_sign < 0 else y_face + 0.13
        ya_bk, yb_bk = min(y_bk, y_face - 0.06 if side_sign < 0 else y_face + 0.10), max(y_bk, y_face - 0.06 if side_sign < 0 else y_face + 0.10)
        ya_fr, yb_fr = (y_fr, y_face - 0.06) if side_sign < 0 else (y_face + 0.06, y_fr + 0.02)
        ya_br, yb_br = (y_br, y_bk) if side_sign < 0 else (y_bk, y_br + 0.03)
        for bx_v in (-1.62, 1.65):
            hw = 0.42
            z0, z1 = 0.30, 0.68
            stone.add_box(bx_v - hw - 0.05, bx_v + hw + 0.05, ya_fr, yb_fr, z0 - 0.03, z0)
            stone.add_box(bx_v - hw - 0.05, bx_v + hw + 0.05, ya_fr, yb_fr, z1, z1 + 0.04)
            dark_stone.add_box(bx_v - hw, bx_v + hw, ya_bk, yb_bk, z0, z1)
            iron.add_box(bx_v - hw, bx_v + hw, ya_br, yb_br, 0.475, 0.505)
            for k in range(1, 7):
                xv = (bx_v - hw) + (2.0 * hw) * (k / 7.0)
                iron.add_box(xv - 0.014, xv + 0.014, ya_br, yb_br, z0, z1)


    # 11C. Round 9 Final Polish — Slender Brass Orb Finials on Dormer Ridges & Mansard Roof Crest
    def add_brass_orb_finial(fx, fy, z_base, height=0.52):
        brass.add_cylinder_z(fx, fy, z_base, z_base + 0.08, 0.065, segs=6)
        brass.add_cylinder_z(fx, fy, z_base + 0.08, z_base + height, 0.020, segs=6)
        brass.add_octa_globe(fx, fy, z_base + height * 0.62, 0.060, 0.064)

    # 3 slender brass orb finials centered above the 3 front paired-dormer bays (X = -4.26m >= -4.45m)
    for by in front_bays_y:
        add_brass_orb_finial(X0 - 0.30, by, 13.74, height=0.54)

    # 2 slender brass orb finials crowning the mansard copper roof ridge ends
    for ry_f in (Y0 + 1.38, Y1 - 1.38):
        add_brass_orb_finial(0.0, ry_f, 15.00, height=0.56)


    # =========================================================================
    # 12. ROUND 11 VISUAL REFINEMENT
    #     (A) Ground-Floor Arched Window Interior Depth: Soft Cream Curtain /
    #         Pleated Blind Edges + Warm Recessed Interior Partitions
    #     (B) Oxidized Copper Mansard Roof Patina Color Bands & Fine Ridge/Hip Battens
    # =========================================================================

    # 12A. Ground-Floor Arched Window Curtains, Blind Slats & Warm Interior Depth Partitions
    for by in (-3.80, 3.80):
        z_floor = z_g0 + 0.78  # 1.70m
        x_curt0, x_curt1 = X0 + 0.70, X0 + 0.76  # cleanly behind mullions (-3.28m)
        # Soft cream pleated Venetian blind slats along upper rectangular transom
        for sl_i in range(4):
            z_sl = z_g_spring - 0.08 - sl_i * 0.065
            curtain.add_box(x_curt0, x_curt1, by - g_open_r + 0.08, by + g_open_r - 0.08, z_sl - 0.022, z_sl + 0.022)
        # Gently draped cream side curtain edges framing left & right inner jambs
        for side_s in (-1.0, 1.0):
            yc_edge = by + side_s * (g_open_r - 0.08)
            yc_in_top = by + side_s * (g_open_r - 0.34)
            yc_in_mid = by + side_s * (g_open_r - 0.22)
            yc_in_bot = by + side_s * (g_open_r - 0.28)
            curtain.add_box(x_curt0, x_curt1 + 0.02, min(yc_edge, yc_in_top), max(yc_edge, yc_in_top), 2.75, z_g_spring - 0.06)
            curtain.add_box(x_curt0, x_curt1 + 0.02, min(yc_edge, yc_in_mid), max(yc_edge, yc_in_mid), 2.20, 2.75)
            curtain.add_box(x_curt0, x_curt1 + 0.02, min(yc_edge, yc_in_bot), max(yc_edge, yc_in_bot), z_floor + 0.14, 2.20)
            # Subtle brass curtain tieback ring at waist height
            brass.add_box(x_curt0 - 0.01, x_curt1 + 0.03, min(yc_edge, yc_in_mid), max(yc_edge, yc_in_mid), 2.38, 2.42)
        # Warm interior depth partitions (recessed midground bay dividers + warm shelf back panel)
        interior_wall.add_box(X0 + 0.90, X0 + 1.02, by - g_open_r + 0.06, by - g_open_r + 0.26, z_floor, z_g_spring + 0.45)
        interior_wall.add_box(X0 + 0.90, X0 + 1.02, by + g_open_r - 0.26, by + g_open_r - 0.06, z_floor, z_g_spring + 0.45)
        interior_wall.add_box(X0 + 0.94, X0 + 1.02, by - 0.96, by + 0.96, z_g_spring - 0.14, z_g_spring - 0.04)
        # Recessed wooden interior shelf ledge behind props for layered silhouette depth
        display_wood.add_box(X0 + 0.92, X0 + 1.03, by - 0.88, by + 0.88, 2.66, 2.72)

    # Center arched door fanlight soft cream curtain valance
    curtain.add_box(X0 + 0.69, X0 + 0.73, -g_open_r + 0.14, g_open_r - 0.14, z_g_spring - 0.22, z_g_spring - 0.08)

    # 12B. Oxidized Teal Copper Mansard Roof Patina Panels & Fine Ridge / Hip Battens
    # Subtle deeper blue-green oxidized patina plates alternating along front (-X) mansard slope
    for p_i in range(5):
        if p_i % 2 != 0:
            continue
        y_pa = (Y0 + 0.45) + p_i * 2.22
        y_pb = min(Y1 - 0.45, y_pa + 1.85)
        # Slightly proud (0.018m) stepped patina sheets matching roof slope
        for s in range(2):
            u0 = 0.08 + s * 0.44
            u1 = u0 + 0.40
            xm0 = (X0 - 0.16) + u0 * 1.31
            xm1 = (X0 - 0.16) + u1 * 1.31
            zm0 = 13.74 + u0 * 1.10
            zm1 = 13.74 + u1 * 1.10
            teal_deep.add_seg_bar((xm0 - 0.02, 0.5 * (y_pa + y_pb), zm0 + 0.02),
                                  (xm1 - 0.02, 0.5 * (y_pa + y_pb), zm1 + 0.02),
                                  0.5 * (y_pb - y_pa), 0.018)

    # Fine diagonal hip battens on all 4 mansard roof corners
    hip_corners = [
        ((X0 - 0.16, Y0 - 0.18, 13.74), (X0 + 1.15, Y0 + 1.25, 14.85)),
        ((X0 - 0.16, Y1 + 0.18, 13.74), (X0 + 1.15, Y1 - 1.25, 14.85)),
        ((X1 + 0.06, Y0 - 0.18, 13.74), (X1 - 1.15, Y0 + 1.25, 14.85)),
        ((X1 + 0.06, Y1 + 0.18, 13.74), (X1 - 1.15, Y1 - 1.25, 14.85)),
    ]
    for p_bot, p_top in hip_corners:
        teal_dark.add_seg_bar(p_bot, p_top, 0.055, 0.045)
        teal_deep.add_seg_bar((p_bot[0], p_bot[1], p_bot[2] + 0.04), (p_top[0], p_top[1], p_top[2] + 0.04), 0.032, 0.024)

    # Fine stepped copper & brass ridge coping battens crowning upper mansard perimeter
    teal_deep.add_box(X0 + 1.06, X1 - 1.06, Y0 + 1.16, Y1 - 1.16, 14.80, 14.86)
    for ry_b in (Y0 + 1.22, Y1 - 1.22):
        brass.add_box(X0 + 1.08, X1 - 1.08, ry_b - 0.035, ry_b + 0.035, 14.94, 15.02)
    for rx_b in (X0 + 1.12, X1 - 1.12):
        brass.add_box(rx_b - 0.035, rx_b + 0.035, Y0 + 1.22, Y1 - 1.22, 14.94, 15.02)
    # Center longitudinal copper ridge roll bar
    teal_dark.add_box(-0.07, 0.07, Y0 + 1.28, Y1 - 1.28, 14.94, 15.04)


    # =========================================================================
    # 13. ROUND 13 CONCEPT-ART REFINEMENT (airship_clue.png & overhead_01.png)
    #     (A) Top Teal Copper Twin-Arch Pilasters, Recessed Deep-Teal Frieze Panels
    #         & Oxidized Copper Scroll/Console Cornice Ornaments (X >= -4.42m)
    #     (B) Sculpted Multi-Tiered Ground-Floor Stone Keystones & Dark-Green /
    #         Gold-Trimmed Shopfront Mini-Awning Moldings
    # =========================================================================

    # 13A. Top Teal Attic Twin-Arch Pilasters, Recessed Deep-Teal Panels & Scroll Cornice Ornaments
    for idx, by in enumerate(front_bays_y):
        step_x = -0.08 if idx != 1 else 0.0
        xf = X0 - 0.10 + step_x  # outer bay face (-4.06 or -4.14)

        # Twin-arch coupled pilasters (left, center, right of each paired-dormer bay)
        for py_off in (-pair_dx - attic_r - 0.08, 0.0, pair_dx + attic_r + 0.08):
            py_p = by + py_off
            # Stepped plinth base + slender coupled twin-rib shaft + classical impost & scroll capital
            teal_dark.add_box(xf - 0.15, xf - 0.02, py_p - 0.11, py_p + 0.11, z_a_sill, z_a_sill + 0.12)
            for rib_dy in (-0.045, 0.045):
                teal.add_box(xf - 0.16, xf - 0.06, py_p + rib_dy - 0.024, py_p + rib_dy + 0.024, z_a_sill + 0.12, z_a_spring + 0.04)
            # Impost capital band at arch springline + upper console block
            teal_deep.add_box(xf - 0.18, xf - 0.02, py_p - 0.13, py_p + 0.13, z_a_spring - 0.05, z_a_spring + 0.06)
            brass.add_box(xf - 0.19, xf - 0.13, py_p - 0.10, py_p + 0.10, z_a_spring - 0.07, z_a_spring - 0.04)

        # Deeply recessed dark-teal frieze panels with molded copper frame & twin scroll bosses
        for fy in (by - pair_dx, by + pair_dx):
            # Recessed deep-teal inner panel + crisp proud outer copper molding lip
            teal_deep.add_box(xf - 0.14, xf - 0.08, fy - 0.36, fy + 0.36, z_a_top + 0.08, z_a_frieze_top - 0.08)
            teal.add_box(xf - 0.17, xf - 0.12, fy - 0.38, fy + 0.38, z_a_top + 0.05, z_a_top + 0.09)
            teal.add_box(xf - 0.17, xf - 0.12, fy - 0.38, fy + 0.38, z_a_frieze_top - 0.09, z_a_frieze_top - 0.05)
            # Oxidized copper scroll rosette medallions inside each frieze panel
            for r_off in (-0.18, 0.0, 0.18):
                teal.add_box(xf - 0.17, xf - 0.12, fy + r_off - 0.045, fy + r_off + 0.045, z_a_top + 0.13, z_a_frieze_top - 0.13)

        # Oxidized copper scroll/console cornice ornaments (卷草托架檐饰) under crown cornice (X >= -4.42m)
        for cy_s in (by - 1.24, by, by + 1.24):
            # Stepped S-scroll bracket silhouette under teal crown cornice (13.16..13.46)
            teal_deep.add_box(X0 - 0.43, X0 - 0.24, cy_s - 0.075, cy_s + 0.075, 13.34, 13.46)
            teal.add_box(X0 - 0.39, X0 - 0.24, cy_s - 0.060, cy_s + 0.060, 13.24, 13.35)
            teal_dark.add_box(X0 - 0.33, X0 - 0.22, cy_s - 0.048, cy_s + 0.048, 13.14, 13.25)
            # Subtle brass scroll curl boss on console face
            brass.add_box(X0 - 0.44, X0 - 0.39, cy_s - 0.032, cy_s + 0.032, 13.37, 13.43)

    # Side (+/-Y) attic twin-arch center pilasters & scroll cornice brackets for corner harmony
    for side_sign, y_face in ((-1, Y0), (1, Y1)):
        yf = y_face - 0.14 if side_sign < 0 else y_face + 0.14
        yo0 = yf - 0.15 if side_sign < 0 else yf + 0.02
        yo1 = yf - 0.02 if side_sign < 0 else yf + 0.15
        for bx in side_bays_x:
            teal_deep.add_box(bx - 0.11, bx + 0.11, yo0, yo1, z_a_spring - 0.05, z_a_spring + 0.06)
            # Scroll cornice console centered above each side bay
            yc0 = y_face - 0.44 if side_sign < 0 else y_face + 0.24
            yc1 = y_face - 0.24 if side_sign < 0 else y_face + 0.44
            teal_deep.add_box(bx - 0.07, bx + 0.07, yc0, yc1, 13.30, 13.46)

    # 13B + 14. Sculpted Ground-Floor Stone Keystones (with Warm-Grey Surround Frame)
    #           & Dark-Green / Gold-Trimmed Shopfront Mini-Awnings with Fine Brass Fringe
    for by in front_bays_y:
        z_kc = z_g_spring + g_open_r  # 4.66m arch crown
        # Deepened subtle warm-grey limestone surround frame hugging the sculpted keystone (offset >= 0.015m)
        ashlar.add_box(X0 - 0.145, X0 - 0.015, by - 0.25, by - 0.175, z_kc - 0.04, z_kc + 0.34)
        ashlar.add_box(X0 - 0.145, X0 - 0.015, by + 0.175, by + 0.25, z_kc - 0.04, z_kc + 0.34)
        ashlar.add_box(X0 - 0.195, X0 - 0.015, by - 0.255, by + 0.255, z_kc + 0.41, z_kc + 0.46)
        # Sculpted stepped keystone crown cap + central vertical fluted relief + dark undercut shadow
        stone_aged.add_box(X0 - 0.21, X0 - 0.06, by - 0.21, by + 0.21, z_kc + 0.32, z_kc + 0.41)
        stone.add_box(X0 - 0.19, X0 - 0.12, by - 0.08, by + 0.08, z_kc - 0.02, z_kc + 0.32)
        dark_stone.add_box(X0 - 0.17, X0 - 0.08, by - 0.15, by + 0.15, z_kc - 0.09, z_kc - 0.05)

        # Dark-green lacquered shopfront mini-awning / rainhood canopy with gold/brass valance & fringe
        # (1) Sloped mini-awning over shopfront transom (Z = 3.53 -> 3.70m, projecting to X = -4.16m)
        aw_hw = g_open_r - 0.06  # 1.08m half-width neatly inside stone arch jambs
        sign_green.add_frustum(
            X0 - 0.14, X0 + 0.44, by - aw_hw, by + aw_hw, 3.53,
            X0 + 0.04, X0 + 0.44, by - aw_hw, by + aw_hw, 3.70,
        )
        # Gold/brass front valance bar + fine lower beaded trim rail + delicate brass fringe tassels
        brass.add_box(X0 - 0.16, X0 - 0.11, by - aw_hw - 0.02, by + aw_hw + 0.02, 3.49, 3.56)
        brass.add_box(X0 - 0.17, X0 - 0.135, by - aw_hw - 0.01, by + aw_hw + 0.01, 3.462, 3.492)
        for t_i in range(13):
            ty = (by - aw_hw + 0.08) + t_i * ((2.0 * aw_hw - 0.16) / 12.0)
            drop_h = 0.062 if (t_i % 2 == 0) else 0.044
            brass.add_box(X0 - 0.168, X0 - 0.136, ty - 0.018, ty + 0.018, 3.465 - drop_h, 3.468)

        # (2) Dark-green / gold-edged mini-canopy cornice lip crowning each shopfront signboard (Z = 5.34..5.44m)
        sb_hw = 1.22
        sign_green.add_frustum(
            X0 - 0.29, X0 - 0.06, by - sb_hw, by + sb_hw, 5.34,
            X0 - 0.18, X0 - 0.06, by - sb_hw + 0.06, by + sb_hw - 0.06, 5.44,
        )
        brass.add_box(X0 - 0.31, X0 - 0.26, by - sb_hw - 0.02, by + sb_hw + 0.02, 5.32, 5.37)
        # Fine lower brass valance trim strip + subtle micro-tassel drops along signboard canopy edge
        brass.add_box(X0 - 0.318, X0 - 0.285, by - sb_hw - 0.01, by + sb_hw + 0.01, 5.292, 5.322)
        for t_i in range(11):
            ty = (by - sb_hw + 0.10) + t_i * ((2.0 * sb_hw - 0.20) / 10.0)
            brass.add_box(X0 - 0.316, X0 - 0.288, ty - 0.018, ty + 0.018, 5.255, 5.295)


    # =========================================================================
    # 15. ROUND 15 HISTORICAL & MASTERWORK UPGRADE (Tatsuno Kingo + Viktor Antonov)
    #     (A) Crisp Tatsuno White-Granite Belt Courses & Sculpted 2F Keystones
    #     (B) Ornate Wrought-Iron Tatsuno Lightning Rod + Copper Mansard Cresting
    #     (C) Antonov-Style Riveted Cast-Iron Brackets, Brass Telegraph/Conduit
    #         Pipes & Glazed White Ceramic Insulator Spools on Side Brick Pilaster
    # =========================================================================

    # 15A. Crisp Tatsuno White-Granite Continuous Belt Courses & Sculpted 2F Keystones
    # Sharp projecting granite stringcourses wrapping -X and +/-Y (offset >= 0.02m, X >= -4.22m)
    stone.add_box(X0 - 0.19, X1 + 0.09, Y0 - 0.19, Y1 + 0.19, 5.64, 5.75)
    stone_aged.add_box(X0 - 0.15, X1 + 0.07, Y0 - 0.15, Y1 + 0.15, 8.40, 8.50)
    stone.add_box(X0 - 0.18, X1 + 0.08, Y0 - 0.18, Y1 + 0.18, 9.93, 10.04)

    # Sharpen 2F front arched window keystones with stepped granite crown caps & flanking shoulders
    for by in front_bays_y:
        z_k2 = z_f2_spring + f2_open_r  # 9.44m
        stone_aged.add_box(X0 - 0.21, X0 - 0.06, by - 0.20, by + 0.20, z_k2 + 0.30, z_k2 + 0.38)
        stone.add_box(X0 - 0.19, X0 - 0.12, by - 0.07, by + 0.07, z_k2 - 0.02, z_k2 + 0.30)
        ashlar.add_box(X0 - 0.145, X0 - 0.015, by - 0.24, by - 0.17, z_k2 - 0.03, z_k2 + 0.31)
        ashlar.add_box(X0 - 0.145, X0 - 0.015, by + 0.17, by + 0.24, z_k2 - 0.03, z_k2 + 0.31)

    # 15B. Ornate Wrought-Iron Tatsuno Lightning Rod & Openwork Copper Roof Cresting
    # Central roof ridge pedestal (X = 0.0, Y = 0.0, Z = 15.00 -> 17.68m)
    teal_dark.add_cylinder_z(0.0, 0.0, 14.96, 15.16, 0.24, segs=8)
    teal.add_cylinder_z(0.0, 0.0, 15.16, 15.32, 0.16, segs=8)
    brass.add_cylinder_z(0.0, 0.0, 15.30, 15.36, 0.18, segs=8)
    # Tapered wrought-iron lightning mast
    iron.add_cylinder_z(0.0, 0.0, 15.32, 16.50, 0.042, segs=6)
    iron.add_cylinder_z(0.0, 0.0, 16.50, 17.36, 0.024, segs=6)
    # Brass orb collar & gilded 3-prong lightning arrester needle tip (peaks at Z = 17.68m)
    brass.add_octa_globe(0.0, 0.0, 16.54, 0.11, 0.115)
    brass.add_cylinder_z(0.0, 0.0, 17.34, 17.68, 0.014, segs=6)
    for ang_deg in (0, 120, 240):
        ang = math.radians(ang_deg)
        brass.add_seg_bar(
            (0.0, 0.0, 17.34),
            (0.11 * math.cos(ang), 0.11 * math.sin(ang), 17.56),
            0.010,
            0.010,
        )
    # 4-way decorative wrought-iron scrollwork fins & diagonal braces around lightning mast
    for dx, dy in ((1.0, 0.0), (-1.0, 0.0), (0.0, 1.0), (0.0, -1.0)):
        # Lower sweeping scroll brace
        iron.add_seg_bar((dx * 0.16, dy * 0.16, 15.32), (dx * 0.42, dy * 0.42, 15.72), 0.016, 0.016)
        iron.add_seg_bar((dx * 0.42, dy * 0.42, 15.72), (dx * 0.04, dy * 0.04, 16.22), 0.015, 0.015)
        # Upper reverse scroll curl
        iron.add_seg_bar((dx * 0.04, dy * 0.04, 16.05), (dx * 0.24, dy * 0.24, 16.36), 0.013, 0.013)
        iron.add_seg_bar((dx * 0.24, dy * 0.24, 16.36), (dx * 0.04, dy * 0.04, 16.64), 0.012, 0.012)
        brass.add_box(
            dx * 0.42 - 0.025, dx * 0.42 + 0.025,
            dy * 0.42 - 0.025, dy * 0.42 + 0.025,
            15.695, 15.745,
        )

    # Openwork oxidized-copper & iron mansard roof ridge cresting (Y in [-4.35, +4.35])
    teal_dark.add_box(-0.025, 0.025, -4.35, 4.35, 15.34, 15.38)
    teal.add_box(-0.022, 0.022, -4.35, 4.35, 15.16, 15.19)
    for ci in range(17):
        cy_cr = -4.20 + ci * 0.525
        if abs(cy_cr) < 0.28:
            continue  # leave clearance around central lightning rod pedestal
        iron.add_box(-0.018, 0.018, cy_cr - 0.018, cy_cr + 0.018, 15.04, 15.46)
        # Alternate brass/copper spear-head cresting tips
        if ci % 2 == 0:
            brass.add_box(-0.026, 0.026, cy_cr - 0.028, cy_cr + 0.028, 15.44, 15.52)
        else:
            teal.add_box(-0.024, 0.024, cy_cr - 0.024, cy_cr + 0.024, 15.38, 15.45)

    # 15C. Antonov-Style Riveted Cast-Iron Wall Brackets, Brass Telegraph/Conduit Pipe
    #      & White Ceramic Insulator Spools along South Side Brick Pilaster (Y = Y0 = -6.00m)
    y_pil_face = Y0  # -6.00m (south side brick pilaster, X around -3.45m, well clear of -X alley!)
    x_pipe_a = -3.48  # primary brass telegraph conduit pipe
    x_pipe_b = -3.34  # secondary slender brass signal pipe
    y_pipe = y_pil_face - 0.14  # -6.14m

    # Twin vertical aged-patinated-bronze conduit/telegraph pipes (Z = 1.05 -> 9.95m)
    aged_bronze.add_cylinder_z(x_pipe_a, y_pipe, 1.05, 9.95, 0.028, segs=6)
    aged_bronze.add_cylinder_z(x_pipe_b, y_pipe, 1.05, 9.95, 0.019, segs=6)
    # Cast-iron riveted junction boxes with aged bronze faceplates at mid-belt (Z = 5.45m) and upper eaves (Z = 9.82m)
    for z_jb in (5.45, 9.82):
        iron.add_box(x_pipe_a - 0.08, x_pipe_b + 0.08, y_pipe - 0.06, y_pil_face + 0.01, z_jb - 0.13, z_jb + 0.13)
        aged_bronze.add_box(x_pipe_a - 0.06, x_pipe_b + 0.06, y_pipe - 0.075, y_pipe - 0.05, z_jb - 0.09, z_jb + 0.09)

    # 5 Antonov-style riveted cast-iron wall brackets + glazed white ceramic insulator spools
    for z_br in (1.75, 3.45, 5.05, 7.15, 8.95):
        # Heavy riveted iron wall plate bolted onto brick pilaster
        iron.add_box(x_pipe_a - 0.12, x_pipe_b + 0.24, y_pil_face - 0.045, y_pil_face + 0.01, z_br - 0.09, z_br + 0.09)
        # Projecting cast-iron crossbar bracket gripping both brass pipes + insulator arm
        iron.add_box(x_pipe_a - 0.07, x_pipe_b + 0.22, y_pipe - 0.04, y_pil_face - 0.02, z_br - 0.032, z_br + 0.032)
        # Diagonal industrial gusset strut underneath bracket
        iron.add_seg_bar(
            (x_pipe_b + 0.16, y_pil_face - 0.03, z_br - 0.18),
            (x_pipe_b + 0.16, y_pipe - 0.02, z_br - 0.02),
            0.016,
            0.016,
        )
        # Visible rivet heads on bracket plate
        for rx_r in (x_pipe_a - 0.09, x_pipe_b + 0.21):
            for rz_r in (z_br - 0.06, z_br + 0.06):
                iron.add_box(rx_r - 0.014, rx_r + 0.014, y_pil_face - 0.062, y_pil_face - 0.04, rz_r - 0.014, rz_r + 0.014)
        # Glazed white ceramic telegraph insulator spool mounted on outer bracket pin
        x_ins = x_pipe_b + 0.16
        iron.add_cylinder_z(x_ins, y_pipe, z_br + 0.02, z_br + 0.14, 0.012, segs=6)
        ceramic.add_cylinder_z(x_ins, y_pipe, z_br + 0.035, z_br + 0.065, 0.042, segs=8)
        ceramic.add_cylinder_z(x_ins, y_pipe, z_br + 0.065, z_br + 0.095, 0.028, segs=8)
        ceramic.add_cylinder_z(x_ins, y_pipe, z_br + 0.095, z_br + 0.125, 0.040, segs=8)

    # Taut vertical telegraph wire tying the ceramic insulator spool stack into the upper junction box
    iron.add_cylinder_z(x_pipe_b + 0.16, y_pipe - 0.030, 1.82, 9.75, 0.008, segs=4)

    builders = [
        brick,
        brick_dark,
        stone,
        stone_aged,
        ashlar,
        dark_stone,
        plaster,
        teal,
        teal_deep,
        teal_dark,
        iron,
        brass,
        shop_glow,
        glow,
        lamp_glow,
        sign_green,
        display_wood,
        curtain,
        interior_wall,
        ceramic,
        aged_bronze,
    ]
    objects = [b.finalize(col) for b in builders if len(b.bm.verts) > 0]

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    # Audit vertices, faces, and bounding box
    total_verts = 0
    total_faces = 0
    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))
    for obj in objects:
        me = obj.data
        total_verts += len(me.vertices)
        total_faces += len(me.polygons)
        for v in me.vertices:
            co = obj.matrix_world @ v.co
            min_co.x = min(min_co.x, co.x)
            min_co.y = min(min_co.y, co.y)
            min_co.z = min(min_co.z, co.z)
            max_co.x = max(max_co.x, co.x)
            max_co.y = max(max_co.y, co.y)
            max_co.z = max(max_co.z, co.z)

    # Outward-normal & true overlapping coplanar-face (Z-fighting < 0.01m) audit
    inverted_normals = 0
    obj_map = {o.name: o for o in objects}
    for obj in objects:
        for poly in obj.data.polygons:
            if poly.normal.length < 1e-6:
                inverted_normals += 1

    def count_exterior_zfight(name_a, name_b, min_gap=0.009):
        oa, ob = obj_map.get(name_a), obj_map.get(name_b)
        if not oa or not ob:
            return 0
        def pbox(o, p):
            pts = [o.matrix_world @ o.data.vertices[vi].co for vi in p.vertices]
            return (min(v.x for v in pts), max(v.x for v in pts),
                    min(v.y for v in pts), max(v.y for v in pts),
                    min(v.z for v in pts), max(v.z for v in pts))
        pa_l = [(p, pbox(oa, p)) for p in oa.data.polygons]
        pb_l = [(p, pbox(ob, p)) for p in ob.data.polygons]
        hits = 0
        for pa, ba in pa_l:
            na = (oa.matrix_world.to_3x3() @ pa.normal).normalized()
            ca = oa.matrix_world @ pa.center
            if abs(na.x - 1.0) < 0.05 and ca.x < 0.0:
                continue
            if na.z < -0.9 and ca.z < -0.5:
                continue
            for pb, bb in pb_l:
                nb = (ob.matrix_world.to_3x3() @ pb.normal).normalized()
                if na.dot(nb) < 0.98:
                    continue
                if (ba[1] + min_gap < bb[0] or bb[1] + min_gap < ba[0] or
                    ba[3] + min_gap < bb[2] or bb[3] + min_gap < ba[2] or
                    ba[5] + min_gap < bb[4] or bb[5] + min_gap < ba[4]):
                    continue
                cb = ob.matrix_world @ pb.center
                if abs((cb - ca).dot(na)) < min_gap:
                    ox = min(ba[1], bb[1]) - max(ba[0], bb[0])
                    oy = min(ba[3], bb[3]) - max(ba[2], bb[2])
                    oz = min(ba[5], bb[5]) - max(ba[4], bb[4])
                    if sum(1 for o in (ox, oy, oz) if o > 0.005) >= 2:
                        hits += 1
        return hits

    zf_brick_stone = count_exterior_zfight("M_RedBrick", "M_WhiteStone")
    zf_brick_teal = count_exterior_zfight("M_RedBrick", "M_TealCopper")
    zf_total = zf_brick_stone + zf_brick_teal

    # Merge all material sub-meshes into ONE clean multi-material mesh node for Godot 4.8
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    merged = bpy.context.view_layer.objects.active
    merged.name = "RedBrickTealBuilding"
    merged.data.name = "RedBrickTealBuildingMesh"

    # Purge any empty / unused material slots
    used_mat_indices = {p.material_index for p in merged.data.polygons}
    for idx in range(len(merged.data.materials) - 1, -1, -1):
        if idx not in used_mat_indices or merged.data.materials[idx] is None:
            merged.data.materials.pop(index=idx)

    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    final_nodes = len(bpy.context.scene.objects)
    final_mats = len(merged.data.materials)
    final_verts = len(merged.data.vertices)
    final_faces = len(merged.data.polygons)
    uv_layers = len(merged.data.uv_layers)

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

    clearance_ok = godot_min.x >= -4.45
    skirt_ok = godot_min.y <= -1.75
    size_ok = size_mb < 1.90
    gap_ok = (zf_total == 0)

    print("=== RedBrickTealBuilding.glb Round 16 Visual Audit Polish & Export Report ===")
    print(f"Output: {OUTPUT_PATH}")
    print(f"Nodes: {final_nodes} | Materials: {final_mats} (0 empty) | UV Layers: {uv_layers}")
    print(f"Vertices: {final_verts} | Faces: {final_faces}")
    print(
        f"Godot BBox Min: ({godot_min.x:.3f}, {godot_min.y:.3f}, {godot_min.z:.3f}) | "
        f"Max: ({godot_max.x:.3f}, {godot_max.y:.3f}, {godot_max.z:.3f})"
    )
    print(f"Dimensions (X x Y_up x Z): {dims.x:.2f}m x {dims.z:.2f}m x {dims.y:.2f}m")
    print(f"File Size: {size_kb:.1f} KB ({size_mb:.3f} MB)")
    print(f"Degenerate/Zero Normals: {inverted_normals} | Exterior Z-Fight Overlaps: {zf_brick_stone} / {zf_brick_teal}")
    print(f"Check min_x >= -4.45m: {'PASS' if clearance_ok else 'FAIL'} ({godot_min.x:.3f}m)")
    print(f"Check min_y <= -1.75m (target -1.80m): {'PASS' if skirt_ok else 'FAIL'} ({godot_min.y:.3f}m)")
    print(f"Check Z-fight (0 overlaps): {'PASS' if gap_ok else 'FAIL'} ({zf_total} overlaps)")
    print(f"Check size < 1.90 MB:   {'PASS' if size_ok else 'FAIL'} ({size_mb:.3f} MB)")


if __name__ == "__main__":
    build_redbrick_teal_building()
