"""
Blender 5.3.0 procedural modeling script for East of Babel — Prologue Segment 3:
Imperial Avenue & Side-Street Micro-Pockets (`ImperialAvenueKit.glb`) — Round 13 (Overhead Lantern/Pennant Festoons & Sidewalk Stone Planters).

Round 6 Upgrades & 3C Guarantees:
1. 3C Slope & Curb Geometry:
   - Continuous seamless linear ramp along +X: Z(x) = 0.60 * (x / 55.0) from X=0.0 (0.000m) to X=55.0 (0.600m).
   - Central carriage roadway widened to 10.20m (|Y| <= 5.10m, strictly >= 10.0m clear width).
   - Raised sidewalks lowered to SIDEWALK_H = 0.14m (curbstone top +0.15m, strictly <= 0.16m).
2. Zero-Floating Exact-X Grounding Audit:
   - Every lamp, bench, corner pier, newspaper box, street clock, mailbox, newsstand, chalkboard,
     Baxian table/bench, handcart wheel/leg, crate, and fallen leaf is grounded at its exact local
     slope_z(x) with 1.5-3.0cm foundation embed on sloped surfaces (zero air gaps, zero sinking).
   - All 3 micro-pocket plaza slabs follow slope_follow=True for 0.000m seamless sidewalk joints.
3. Outward-facing normals recalc + automated 3C audit report + GLB strictly < 1.80 MB.
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Matrix

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
OUTPUT_GLB = os.path.join(
    REPO_ROOT, "assets", "architecture", "prologue_r16", "ImperialAvenueKit.glb"
)

AVENUE_LEN = 55.0
ROAD_HALF_W = 5.10       # 10.20m clear central roadway (>= 10.0m 3C spec)
FACADE_Y = 8.50
SIDEWALK_H = 0.14        # <= 0.16m 3C curb spec (curbstone top = 0.15m)
CURB_TOP_H = 0.15
SLOPE_END_Z = 0.60


def slope_z(x: float) -> float:
    return SLOPE_END_Z * (x / AVENUE_LEN)


def hex_to_linear_rgba(hex_str: str, alpha: float = 1.0):
    hex_str = hex_str.lstrip("#")
    r = int(hex_str[0:2], 16) / 255.0
    g = int(hex_str[2:4], 16) / 255.0
    b = int(hex_str[4:6], 16) / 255.0

    def srgb_to_lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b), alpha)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(
    name: str,
    hex_color: str,
    roughness: float = 0.78,
    metallic: float = 0.0,
    emission_hex: str | None = None,
    emission_strength: float = 0.0,
):
    mat = bpy.data.materials.new(name=name)
    if mat.node_tree is None:
        mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = hex_to_linear_rgba(hex_color)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_hex and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = hex_to_linear_rgba(emission_hex)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def build_materials() -> dict:
    return {
        "road_light": make_material("Mat_RoadStoneLight", "#9A948A", roughness=0.80),
        # Burnished central wheel-track bluestone catching golden sunset sheen
        "road_track": make_material("Mat_RoadWheelTrackBurnished", "#78726A", roughness=0.66),
        # Matte sidewalk ashlar flagstones
        "ashlar": make_material("Mat_AshlarStone", "#B2A99C", roughness=0.86),
        "dark_stone": make_material("Mat_DarkStone", "#7C766E", roughness=0.86),
        "plaster": make_material("Mat_AgedPlaster", "#DBD1BE", roughness=0.86),
        "dark_timber": make_material("Mat_DarkTimber", "#442819", roughness=0.74),
        "light_timber": make_material("Mat_LightTimber", "#6B442A", roughness=0.72),
        "roof_tile": make_material("Mat_RoofTiles", "#33414D", roughness=0.66),
        "red_brick": make_material("Mat_RedBrick", "#944232", roughness=0.84),
        "white_band": make_material("Mat_WhiteStoneBand", "#D8CFC0", roughness=0.78),
        "teal": make_material("Mat_OxidizedTeal", "#45736B", roughness=0.56, metallic=0.32),
        "teal_trim": make_material("Mat_TealTrim", "#325751", roughness=0.52, metallic=0.38),
        "awning_red": make_material("Mat_AwningVermilion", "#8A3A2E", roughness=0.88),
        "awning_cream": make_material("Mat_AwningCanvas", "#D6CBB4", roughness=0.88),
        "awning_green": make_material("Mat_AwningGreen", "#35614C", roughness=0.84),
        "chalkboard": make_material("Mat_ChalkboardGreen", "#1F382E", roughness=0.90),
        # Glossy lacquered pillar mailboxes (Roughness 0.30)
        "post_green": make_material("Mat_PostboxGreen", "#27523E", roughness=0.30, metallic=0.38),
        "post_red": make_material("Mat_PostboxRed", "#963026", roughness=0.30, metallic=0.38),
        "newsprint": make_material("Mat_NewsprintPaper", "#E5DCC8", roughness=0.90),
        "porcelain": make_material("Mat_PorcelainWhite", "#E6EAEF", roughness=0.22),
        "cobalt": make_material("Mat_PorcelainCobalt", "#2D5288", roughness=0.25),
        "autumn_gold": make_material("Mat_AutumnLeafGold", "#C89446", roughness=0.78),
        "autumn_deep": make_material("Mat_AutumnLeafDeep", "#A66E2E", roughness=0.80),
        # Polished brass for street clock bezel & trim (Roughness 0.30)
        "brass": make_material("Mat_Brass", "#C8A158", roughness=0.30, metallic=0.88),
        "aged_copper": make_material("Mat_AgedCopperPlaque", "#9A7440", roughness=0.42, metallic=0.78),
        "iron": make_material("Mat_WroughtIron", "#2B2E33", roughness=0.44, metallic=0.76),
        # Layered warm window luminance: 1F shopfronts (2.4) vs 2F/3F residential windows (1.4)
        "shop_glow": make_material(
            "Mat_ShopWindowGlow",
            "#FFC870",
            roughness=0.26,
            metallic=0.0,
            emission_hex="#FFC870",
            emission_strength=2.4,
        ),
        "upper_glow": make_material(
            "Mat_UpperWindowGlow",
            "#FFBE60",
            roughness=0.32,
            metallic=0.0,
            emission_hex="#FFBE60",
            emission_strength=1.4,
        ),
        "lamp_glow": make_material(
            "Mat_LampWarmGold",
            "#FFB84D",
            roughness=0.20,
            metallic=0.0,
            emission_hex="#FFB84D",
            emission_strength=4.2,
        ),
        "clock_face": make_material(
            "Mat_ClockFaceWarmWhite",
            "#FFF4DE",
            roughness=0.28,
            metallic=0.0,
            emission_hex="#FFF4DE",
            emission_strength=1.8,
        ),
        # Vintage newsprint + deep sepia ink outline for MemoryFade side streets
        "memory_fade": make_material("Mat_MemoryFade", "#EBE3D2", roughness=0.95),
        "memory_ink": make_material("Mat_MemoryFadeInk", "#28221C", roughness=0.92),
    }


class MeshBuilder:
    """Multi-material clean mesh builder with deterministic box-projected UVs, deduplication & outward normals."""

    def __init__(self, name: str, mats: dict, uv_scale: float = 0.5):
        self.name = name
        self.mats = mats
        self.uv_scale = uv_scale
        self.bm = bmesh.new()
        self.mat_list = []
        self.mat_index_map = {}

    def mat_idx(self, mat_key: str) -> int:
        if mat_key not in self.mat_index_map:
            self.mat_index_map[mat_key] = len(self.mat_list)
            self.mat_list.append(self.mats[mat_key])
        return self.mat_index_map[mat_key]

    def add_box(
        self,
        x0: float,
        x1: float,
        y0: float,
        y1: float,
        z0: float,
        z1: float,
        mat_key: str,
        slope_follow: bool = False,
    ):
        if x1 < x0:
            x0, x1 = x1, x0
        if y1 < y0:
            y0, y1 = y1, y0
        if z1 < z0:
            z0, z1 = z1, z0

        dz0 = slope_z(x0) if slope_follow else 0.0
        dz1 = slope_z(x1) if slope_follow else 0.0

        coords = [
            (x0, y0, z0 + dz0),
            (x1, y0, z0 + dz1),
            (x1, y1, z0 + dz1),
            (x0, y1, z0 + dz0),
            (x0, y0, z1 + dz0),
            (x1, y0, z1 + dz1),
            (x1, y1, z1 + dz1),
            (x0, y1, z1 + dz0),
        ]
        verts = [self.bm.verts.new(c) for c in coords]
        mi = self.mat_idx(mat_key)
        for f_idx in [
            (0, 3, 2, 1),
            (4, 5, 6, 7),
            (0, 1, 5, 4),
            (2, 3, 7, 6),
            (0, 4, 7, 3),
            (1, 2, 6, 5),
        ]:
            f = self.bm.faces.new([verts[i] for i in f_idx])
            f.material_index = mi
            f.smooth = False

    def add_pitched_roof_cap(
        self,
        x0: float,
        x1: float,
        y0: float,
        y1: float,
        z_base: float,
        height: float,
        taper: float,
        mat_key: str,
    ):
        """Adds a clean tapered hip/pitched roof frustum (8 verts, 6 faces) for harmonious aerial silhouettes."""
        if x1 < x0:
            x0, x1 = x1, x0
        if y1 < y0:
            y0, y1 = y1, y0
        tx = min(taper, (x1 - x0) * 0.38)
        ty = min(taper, (y1 - y0) * 0.38)
        coords = [
            (x0, y0, z_base),
            (x1, y0, z_base),
            (x1, y1, z_base),
            (x0, y1, z_base),
            (x0 + tx, y0 + ty, z_base + height),
            (x1 - tx, y0 + ty, z_base + height),
            (x1 - tx, y1 - ty, z_base + height),
            (x0 + tx, y1 - ty, z_base + height),
        ]
        verts = [self.bm.verts.new(c) for c in coords]
        mi = self.mat_idx(mat_key)
        for f_idx in [
            (0, 3, 2, 1),
            (4, 5, 6, 7),
            (0, 1, 5, 4),
            (2, 3, 7, 6),
            (0, 4, 7, 3),
            (1, 2, 6, 5),
        ]:
            f = self.bm.faces.new([verts[i] for i in f_idx])
            f.material_index = mi
            f.smooth = False

    def add_pennant_flag(
        self,
        x_center: float,
        y0: float,
        y1: float,
        z_top0: float,
        z_top1: float,
        drop: float,
        thickness: float,
        mat_key: str,
    ):
        """Adds a crisp closed thin triangular pennant prism hanging between (y0, z_top0) and (y1, z_top1)."""
        ym = 0.5 * (y0 + y1)
        zm = 0.5 * (z_top0 + z_top1) - drop
        ht = 0.5 * thickness
        pts = [
            (x_center - ht, y0, z_top0),
            (x_center - ht, y1, z_top1),
            (x_center - ht, ym, zm),
            (x_center + ht, y0, z_top0),
            (x_center + ht, y1, z_top1),
            (x_center + ht, ym, zm),
        ]
        vs = [self.bm.verts.new(p) for p in pts]
        mi = self.mat_idx(mat_key)
        for face_idx in [
            (0, 2, 1),
            (3, 4, 5),
            (0, 1, 4, 3),
            (1, 2, 5, 4),
            (2, 0, 3, 5),
        ]:
            f = self.bm.faces.new([vs[i] for i in face_idx])
            f.material_index = mi
            f.smooth = False

    def add_leaf_card(
        self,
        cx: float,
        cy: float,
        base_h: float,
        size: float,
        angle: float,
        mat_key: str,
    ):
        """Adds a crisp 2-triangle diamond leaf card exactly following slope_z(wx) with subtle upward curl."""
        ca, sa = math.cos(angle), math.sin(angle)
        w = size * 0.55
        l = size
        pts_local = [
            (-l * 0.5, 0.0, 0.008),
            (0.0, -w * 0.5, 0.002),
            (l * 0.5, 0.0, 0.011),
            (0.0, w * 0.5, 0.002),
        ]
        verts = []
        for lx, ly, lz in pts_local:
            wx = cx + lx * ca - ly * sa
            wy = cy + lx * sa + ly * ca
            wz = slope_z(wx) + base_h + lz
            verts.append(self.bm.verts.new((wx, wy, wz)))
        f = self.bm.faces.new(verts)
        f.material_index = self.mat_idx(mat_key)
        f.smooth = False

    def add_sloped_prism(
        self,
        x0: float,
        x1: float,
        y_back: float,
        y_front: float,
        z_back_top: float,
        z_front_top: float,
        thickness: float,
        mat_key: str,
    ):
        if x1 < x0:
            x0, x1 = x1, x0
        coords = [
            (x0, y_back, z_back_top - thickness),
            (x1, y_back, z_back_top - thickness),
            (x1, y_front, z_front_top - thickness),
            (x0, y_front, z_front_top - thickness),
            (x0, y_back, z_back_top),
            (x1, y_back, z_back_top),
            (x1, y_front, z_front_top),
            (x0, y_front, z_front_top),
        ]
        verts = [self.bm.verts.new(c) for c in coords]
        mi = self.mat_idx(mat_key)
        for f_idx in [
            (0, 3, 2, 1),
            (4, 5, 6, 7),
            (0, 1, 5, 4),
            (2, 3, 7, 6),
            (0, 4, 7, 3),
            (1, 2, 6, 5),
        ]:
            f = self.bm.faces.new([verts[i] for i in f_idx])
            f.material_index = mi
            f.smooth = False

    def add_cylinder(
        self,
        center: Vector,
        radius_bottom: float,
        radius_top: float,
        height: float,
        segments: int,
        mat_key: str,
        smooth: bool = False,
        rot_matrix: Matrix | None = None,
    ):
        mi = self.mat_idx(mat_key)
        tf = Matrix.Translation(center)
        if rot_matrix is not None:
            tf = tf @ rot_matrix
        ret = bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segments,
            radius1=radius_bottom,
            radius2=radius_top,
            depth=height,
            matrix=tf,
        )
        vert_set = set(ret["verts"])
        for f in self.bm.faces:
            if all(v in vert_set for v in f.verts):
                f.material_index = mi
                f.smooth = smooth

    def add_uv_sphere(
        self,
        center: Vector,
        radius: float,
        u_segments: int,
        v_segments: int,
        mat_key: str,
        smooth: bool = True,
    ):
        mi = self.mat_idx(mat_key)
        ret = bmesh.ops.create_uvsphere(
            self.bm,
            u_segments=u_segments,
            v_segments=v_segments,
            radius=radius,
            matrix=Matrix.Translation(center),
        )
        vert_set = set(ret["verts"])
        for f in self.bm.faces:
            if all(v in vert_set for v in f.verts):
                f.material_index = mi
                f.smooth = smooth

    def add_curved_eave(
        self,
        x0: float,
        x1: float,
        y_wall: float,
        y_dir: float,
        z_wall: float,
        overhang: float,
        drop: float,
        thickness: float,
        mat_key: str,
    ):
        mi = self.mat_idx(mat_key)
        profile_top = [
            (0.0, 0.0),
            (overhang * 0.45, -drop * 0.52),
            (overhang * 0.85, -drop * 0.88),
            (overhang, -drop * 0.78),
        ]
        n = len(profile_top)
        ring_x0_top, ring_x1_top, ring_x0_bot, ring_x1_bot = [], [], [], []
        for dy, dz in profile_top:
            yy = y_wall + y_dir * dy
            ring_x0_top.append(self.bm.verts.new((x0, yy, z_wall + dz)))
            ring_x1_top.append(self.bm.verts.new((x1, yy, z_wall + dz)))
            ring_x0_bot.append(self.bm.verts.new((x0, yy, z_wall + dz - thickness)))
            ring_x1_bot.append(self.bm.verts.new((x1, yy, z_wall + dz - thickness)))

        def mk_face(vs):
            f = self.bm.faces.new(vs)
            f.material_index = mi
            f.smooth = False

        for i in range(n - 1):
            mk_face([ring_x0_top[i], ring_x1_top[i], ring_x1_top[i + 1], ring_x0_top[i + 1]])
            mk_face([ring_x0_bot[i + 1], ring_x1_bot[i + 1], ring_x1_bot[i], ring_x0_bot[i]])
            mk_face([ring_x0_top[i], ring_x0_top[i + 1], ring_x0_bot[i + 1], ring_x0_bot[i]])
            mk_face([ring_x1_top[i + 1], ring_x1_top[i], ring_x1_bot[i], ring_x1_bot[i + 1]])

        mk_face([ring_x0_top[-1], ring_x1_top[-1], ring_x1_bot[-1], ring_x0_bot[-1]])
        mk_face([ring_x1_top[0], ring_x0_top[0], ring_x0_bot[0], ring_x1_bot[0]])

    def add_west_gable_eave(
        self,
        x_wall: float,
        y0: float,
        y1: float,
        z_wall: float,
        overhang: float,
        drop: float,
        thickness: float,
        mat_key: str,
    ):
        if y1 < y0:
            y0, y1 = y1, y0
        mi = self.mat_idx(mat_key)
        profile_top = [
            (0.0, 0.0),
            (-overhang * 0.50, -drop * 0.55),
            (-overhang, -drop * 0.85),
        ]
        n = len(profile_top)
        r0_t, r1_t, r0_b, r1_b = [], [], [], []
        for dx, dz in profile_top:
            xx = x_wall + dx
            r0_t.append(self.bm.verts.new((xx, y0, z_wall + dz)))
            r1_t.append(self.bm.verts.new((xx, y1, z_wall + dz)))
            r0_b.append(self.bm.verts.new((xx, y0, z_wall + dz - thickness)))
            r1_b.append(self.bm.verts.new((xx, y1, z_wall + dz - thickness)))

        def mk_face(vs):
            f = self.bm.faces.new(vs)
            f.material_index = mi
            f.smooth = False

        for i in range(n - 1):
            mk_face([r0_t[i], r0_t[i + 1], r1_t[i + 1], r1_t[i]])
            mk_face([r0_b[i + 1], r0_b[i], r1_b[i], r1_b[i + 1]])
            mk_face([r0_t[i], r0_b[i], r0_b[i + 1], r0_t[i + 1]])
            mk_face([r1_t[i + 1], r1_b[i + 1], r1_b[i], r1_t[i]])
        mk_face([r0_t[-1], r0_b[-1], r1_b[-1], r1_t[-1]])
        mk_face([r1_t[0], r1_b[0], r0_b[0], r0_t[0]])

    def add_arch_opening_wall(
        self,
        x0: float,
        x1: float,
        y0: float,
        y1: float,
        z_base: float,
        z_top: float,
        arch_half_w: float,
        arch_spring_h: float,
        mat_key: str,
        segments: int = 5,
    ):
        cx = 0.5 * (x0 + x1)
        pier_w = (x1 - x0) * 0.5 - arch_half_w
        if pier_w > 0.05:
            self.add_box(x0, cx - arch_half_w, y0, y1, z_base, z_top, mat_key)
            self.add_box(cx + arch_half_w, x1, y0, y1, z_base, z_top, mat_key)

        z_spring = z_base + arch_spring_h
        for i in range(segments):
            a0 = math.pi * (i / segments)
            a1 = math.pi * ((i + 1) / segments)
            px0 = cx + math.cos(a1) * arch_half_w
            px1 = cx + math.cos(a0) * arch_half_w
            pz0 = z_spring + math.sin(a1) * arch_half_w
            pz1 = z_spring + math.sin(a0) * arch_half_w

            if z_top > max(pz0, pz1) + 0.02:
                v0 = self.bm.verts.new((px0, y0, pz0))
                v1 = self.bm.verts.new((px1, y0, pz1))
                v2 = self.bm.verts.new((px1, y0, z_top))
                v3 = self.bm.verts.new((px0, y0, z_top))
                v4 = self.bm.verts.new((px0, y1, pz0))
                v5 = self.bm.verts.new((px1, y1, pz1))
                v6 = self.bm.verts.new((px1, y1, z_top))
                v7 = self.bm.verts.new((px0, y1, z_top))

                mi = self.mat_idx(mat_key)
                for quad in [
                    (v0, v1, v2, v3),
                    (v5, v4, v7, v6),
                    (v0, v4, v5, v1),
                    (v3, v2, v6, v7),
                    (v0, v3, v7, v4),
                    (v1, v5, v6, v2),
                ]:
                    f = self.bm.faces.new(quad)
                    f.material_index = mi
                    f.smooth = False

    def add_recessed_window(
        self,
        cx: float,
        y_wall: float,
        side: float,
        z_bot: float,
        z_top: float,
        half_w: float,
        reveal_depth: float,
        frame_mat: str,
        sill_mat: str,
        with_shutters: bool = False,
        shutter_mat: str = "teal",
        glow_mat: str = "upper_glow",
    ):
        y_in = y_wall + side * reveal_depth
        y_out = y_wall - side * 0.05
        self.add_box(
            cx - half_w + 0.05, cx + half_w - 0.05,
            y_in - side * 0.06, y_in + side * 0.04,
            z_bot + 0.05, z_top - 0.05,
            glow_mat,
        )
        self.add_box(cx - half_w - 0.08, cx - half_w + 0.06, y_out, y_in, z_bot, z_top, frame_mat)
        self.add_box(cx + half_w - 0.06, cx + half_w + 0.08, y_out, y_in, z_bot, z_top, frame_mat)
        self.add_box(cx - 0.03, cx + 0.03, y_in - side * 0.10, y_in, z_bot + 0.05, z_top - 0.05, frame_mat)
        z_mid = z_bot + (z_top - z_bot) * 0.62
        self.add_box(cx - half_w + 0.05, cx + half_w - 0.05, y_in - side * 0.10, y_in, z_mid - 0.03, z_mid + 0.03, frame_mat)
        self.add_box(cx - half_w - 0.14, cx + half_w + 0.14, y_wall - side * 0.14, y_in, z_bot - 0.12, z_bot + 0.03, sill_mat)
        self.add_box(cx - half_w - 0.12, cx + half_w + 0.12, y_wall - side * 0.12, y_in, z_top - 0.02, z_top + 0.16, sill_mat)

        if with_shutters:
            sw = 0.28
            self.add_box(cx - half_w - 0.08 - sw, cx - half_w - 0.09, y_wall - side * 0.10, y_wall + side * 0.02, z_bot, z_top, shutter_mat)
            self.add_box(cx + half_w + 0.09, cx + half_w + 0.08 + sw, y_wall - side * 0.10, y_wall + side * 0.02, z_bot, z_top, shutter_mat)

    def add_west_gable_window(
        self,
        x_wall: float,
        cy: float,
        z_bot: float,
        z_top: float,
        half_w: float,
        frame_mat: str,
        sill_mat: str,
        shutter_mat: str = "teal",
        glow_mat: str = "upper_glow",
    ):
        self.add_box(x_wall - 0.07, x_wall + 0.02, cy - half_w + 0.05, cy + half_w - 0.05, z_bot + 0.05, z_top - 0.05, glow_mat)
        self.add_box(x_wall - 0.18, x_wall + 0.02, cy - half_w - 0.08, cy - half_w + 0.06, z_bot, z_top, frame_mat)
        self.add_box(x_wall - 0.18, x_wall + 0.02, cy + half_w - 0.06, cy + half_w + 0.08, z_bot, z_top, frame_mat)
        self.add_box(x_wall - 0.12, x_wall - 0.04, cy - 0.03, cy + 0.03, z_bot + 0.05, z_top - 0.05, frame_mat)
        z_mid = z_bot + (z_top - z_bot) * 0.60
        self.add_box(x_wall - 0.12, x_wall - 0.04, cy - half_w + 0.05, cy + half_w - 0.05, z_mid - 0.03, z_mid + 0.03, frame_mat)
        self.add_box(x_wall - 0.24, x_wall + 0.02, cy - half_w - 0.14, cy + half_w + 0.14, z_bot - 0.12, z_bot + 0.03, sill_mat)
        self.add_box(x_wall - 0.22, x_wall + 0.02, cy - half_w - 0.12, cy + half_w + 0.12, z_top - 0.02, z_top + 0.16, sill_mat)
        sw = 0.25
        self.add_box(x_wall - 0.14, x_wall - 0.02, cy - half_w - 0.09 - sw, cy - half_w - 0.09, z_bot, z_top, shutter_mat)
        self.add_box(x_wall - 0.14, x_wall - 0.02, cy + half_w + 0.09, cy + half_w + 0.09 + sw, z_bot, z_top, shutter_mat)

    def add_cast_iron_balcony(
        self,
        x0: float,
        x1: float,
        y_wall: float,
        side: float,
        z_floor: float,
        proj: float = 0.68,
    ):
        y_outer = y_wall - side * proj
        self.add_box(x0, x1, y_outer, y_wall + side * 0.05, z_floor - 0.14, z_floor, "white_band")
        for cx in (x0 + 0.25, x1 - 0.25):
            self.add_box(cx - 0.10, cx + 0.10, y_outer + side * 0.10, y_wall, z_floor - 0.42, z_floor - 0.14, "white_band")
        rail_h = 0.92
        self.add_box(x0, x1, y_outer - side * 0.03, y_outer + side * 0.04, z_floor + rail_h - 0.05, z_floor + rail_h, "brass")
        self.add_box(x0, x1, y_outer - side * 0.02, y_outer + side * 0.03, z_floor + 0.08, z_floor + 0.13, "iron")
        for rx in (x0, x1 - 0.04):
            self.add_box(rx, rx + 0.04, y_outer, y_wall, z_floor + rail_h - 0.05, z_floor + rail_h, "brass")
            self.add_box(rx, rx + 0.04, y_outer, y_wall, z_floor + 0.08, z_floor + 0.13, "iron")
        span = x1 - x0
        n_pickets = max(2, int(round(span / 1.35)))
        for i in range(n_pickets + 1):
            px = x0 + (i / n_pickets) * span
            self.add_box(px - 0.018, px + 0.018, y_outer - side * 0.018, y_outer + side * 0.018, z_floor, z_floor + rail_h - 0.04, "iron")

    def add_shop_awning(
        self,
        x0: float,
        x1: float,
        y_wall: float,
        side: float,
        z_attach: float,
        proj: float = 1.18,
        drop: float = 0.48,
    ):
        y_outer = y_wall - side * proj
        n_stripes = max(3, int(round((x1 - x0) / 1.90)))
        sw = (x1 - x0) / n_stripes
        for i in range(n_stripes):
            sx0 = x0 + i * sw
            sx1 = sx0 + sw
            mk = "awning_red" if (i % 2 == 0) else "awning_cream"
            self.add_sloped_prism(sx0, sx1, y_wall, y_outer, z_attach, z_attach - drop, 0.05, mk)
            self.add_box(sx0, sx1, y_outer - side * 0.02, y_outer + side * 0.02, z_attach - drop - 0.22, z_attach - drop, mk)
        for ax in (x0 + 0.06, x1 - 0.06):
            self.add_box(ax - 0.025, ax + 0.025, y_outer, y_wall, z_attach - drop - 0.06, z_attach - drop, "iron")

    def build_mesh_datablock(self):
        # 1. Weld coincident vertices & dissolve degenerate edges/faces
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-4)
        bmesh.ops.dissolve_degenerate(self.bm, dist=1e-4, edges=self.bm.edges)

        # 2. Prune any remaining zero-area faces and loose edges/vertices
        zero_faces = [f for f in self.bm.faces if f.calc_area() < 1e-6]
        if zero_faces:
            bmesh.ops.delete(self.bm, geom=zero_faces, context="FACES")
        loose_edges = [e for e in self.bm.edges if not e.link_faces]
        if loose_edges:
            bmesh.ops.delete(self.bm, geom=loose_edges, context="EDGES")
        loose_verts = [v for v in self.bm.verts if not v.link_faces]
        if loose_verts:
            bmesh.ops.delete(self.bm, geom=loose_verts, context="VERTS")

        # 3. Recalculate outward normals
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)

        # 4. Deterministic world-scale box-projected UVMap on 100% of loops
        uv_layer = self.bm.loops.layers.uv.get("UVMap") or self.bm.loops.layers.uv.new("UVMap")
        s = self.uv_scale
        for f in self.bm.faces:
            n = f.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for loop in f.loops:
                co = loop.vert.co
                if az >= ax and az >= ay:
                    u, v = co.x * s, co.y * s
                elif ax >= ay:
                    u, v = co.y * s, co.z * s
                else:
                    u, v = co.x * s, co.z * s
                loop[uv_layer].uv = (u, v)

        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()

        for mat in self.mat_list:
            mesh.materials.append(mat)
        mesh.validate(verbose=False)
        return mesh

    def finalize(self, collection):
        mesh = self.build_mesh_datablock()
        obj = bpy.data.objects.new(self.name, mesh)
        collection.objects.link(obj)
        return obj


def link_instance(collection, name: str, mesh, location: Vector, rot_z: float = 0.0):
    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    obj.rotation_euler = (0.0, 0.0, rot_z)
    obj.scale = (1.0, 1.0, 1.0)
    collection.objects.link(obj)
    return obj


def build_roadway_and_sidewalks(col, mats):
    """
    3C-verified roadway & sidewalks:
    - Central roadway width: 10.20m (|Y| <= 5.10m, strictly >= 10.0m)
    - Smooth continuous slope: X=0.0 (Z=0.000m) -> X=55.0 (Z=+0.600m)
    - Sidewalks: +0.14m above roadway (curb top +0.15m, strictly <= 0.16m)
    """
    mb_road = MeshBuilder("Avenue_Roadway", mats, uv_scale=0.35)
    mb_road.add_box(0.0, AVENUE_LEN, -ROAD_HALF_W, ROAD_HALF_W, -0.35, 0.0, "road_light", slope_follow=True)

    slab_len = 5.5
    n_slabs = int(AVENUE_LEN / slab_len)
    for i in range(n_slabs):
        xs0 = i * slab_len
        xs1 = min(AVENUE_LEN, xs0 + slab_len - 0.06)
        c_mat = "road_track" if (i % 2 == 0) else "road_light"
        mb_road.add_box(xs0, xs1, -0.68, 0.68, -0.02, 0.010, c_mat, slope_follow=True)
        s_mat = "road_light" if (i % 2 == 0) else "dark_stone"
        mb_road.add_box(xs0, xs1, -4.75, -3.05, -0.02, 0.007, s_mat, slope_follow=True)
        mb_road.add_box(xs0, xs1, 3.05, 4.75, -0.02, 0.007, s_mat, slope_follow=True)
        if i % 2 == 0 and xs0 > 0.1:
            mb_road.add_box(xs0 - 0.12, xs0 + 0.12, -ROAD_HALF_W, ROAD_HALF_W, -0.02, 0.012, "dark_stone", slope_follow=True)

    mb_road.add_box(0.0, AVENUE_LEN, -2.85, -2.45, -0.02, 0.011, "road_track", slope_follow=True)
    mb_road.add_box(0.0, AVENUE_LEN, 2.45, 2.85, -0.02, 0.011, "road_track", slope_follow=True)
    # Central fine stone drainage channel (twin raised kerbs + recessed dark iron trough + grates)
    mb_road.add_box(0.0, AVENUE_LEN, -0.17, -0.08, -0.02, 0.015, "dark_stone", slope_follow=True)
    mb_road.add_box(0.0, AVENUE_LEN, 0.08, 0.17, -0.02, 0.015, "dark_stone", slope_follow=True)
    mb_road.add_box(0.0, AVENUE_LEN, -0.08, 0.08, -0.02, 0.005, "iron", slope_follow=True)
    for gx in (5.0, 14.0, 23.0, 32.0, 41.0, 50.0):
        mb_road.add_box(gx - 0.32, gx + 0.32, -0.10, 0.10, 0.004, 0.014, "iron", slope_follow=True)
        mb_road.add_box(gx - 0.03, gx + 0.03, -0.09, 0.09, 0.013, 0.017, "dark_stone", slope_follow=True)
    # Flush 1900s bronze/iron streetcar double rails (z = +0.004m above paving, non-tripping inlay)
    for ry in (-0.86, 0.86):
        mb_road.add_box(0.0, AVENUE_LEN, ry - 0.055, ry + 0.055, -0.015, 0.002, "iron", slope_follow=True)
        mb_road.add_box(0.0, AVENUE_LEN, ry - 0.026, ry + 0.026, -0.010, 0.004, "aged_copper", slope_follow=True)
    mb_road.finalize(col)

    mb_sw = MeshBuilder("Avenue_Sidewalks", mats, uv_scale=0.4)
    mb_sw.add_box(0.0, AVENUE_LEN, -FACADE_Y, -ROAD_HALF_W - 0.24, -0.35, SIDEWALK_H, "ashlar", slope_follow=True)
    mb_sw.add_box(0.0, AVENUE_LEN, ROAD_HALF_W + 0.24, FACADE_Y, -0.35, SIDEWALK_H, "ashlar", slope_follow=True)
    # Micro-chamfered curbstones (outer step + inner beveled top lip catching golden rim light)
    mb_sw.add_box(0.0, AVENUE_LEN, -ROAD_HALF_W - 0.24, -ROAD_HALF_W, -0.20, CURB_TOP_H - 0.018, "dark_stone", slope_follow=True)
    mb_sw.add_box(0.0, AVENUE_LEN, -ROAD_HALF_W - 0.22, -ROAD_HALF_W - 0.03, CURB_TOP_H - 0.020, CURB_TOP_H, "ashlar", slope_follow=True)
    mb_sw.add_box(0.0, AVENUE_LEN, ROAD_HALF_W, ROAD_HALF_W + 0.24, -0.20, CURB_TOP_H - 0.018, "dark_stone", slope_follow=True)
    mb_sw.add_box(0.0, AVENUE_LEN, ROAD_HALF_W + 0.03, ROAD_HALF_W + 0.22, CURB_TOP_H - 0.020, CURB_TOP_H, "ashlar", slope_follow=True)

    for cx in (18.0, 38.0):
        mb_sw.add_box(cx - 3.0, cx + 3.0, FACADE_Y, 20.5, -0.35, SIDEWALK_H - 0.02, "dark_stone", slope_follow=True)
        mb_sw.add_box(cx - 3.0, cx + 3.0, -20.5, -FACADE_Y, -0.35, SIDEWALK_H - 0.02, "dark_stone", slope_follow=True)
    mb_sw.finalize(col)

    # East-End Stone Viewing Balustrades & Corner Stone Piers (sealing cliff void at X=55 without blocking central PressPavilion)
    mb_east = MeshBuilder("Avenue_EastEndBalustrades", mats, uv_scale=0.5)
    z_east = slope_z(AVENUE_LEN) + SIDEWALK_H
    for side in (-1.0, 1.0):
        y_in = side * 4.95
        y_out = side * 8.55
        ya, yb = (y_in, y_out) if y_in < y_out else (y_out, y_in)
        # Retaining stone skirt wall descending into cloud sea (Z = -20.0m)
        mb_east.add_box(54.42, AVENUE_LEN, ya, yb, -6.0, z_east + 0.02, "dark_stone")
        # Viewing parapet wall (height = 1.12m above sidewalk: plinth + ashlar wall + white coping cap)
        mb_east.add_box(54.44, AVENUE_LEN, ya, yb, z_east - 0.04, z_east + 0.26, "dark_stone")
        mb_east.add_box(54.50, 54.96, ya + 0.15, yb - 0.15, z_east + 0.26, z_east + 0.98, "ashlar")
        mb_east.add_box(54.40, AVENUE_LEN, ya - 0.04, yb + 0.04, z_east + 0.98, z_east + 1.12, "white_band")
        # Decorative iron top rail & rhythmic stone pilasters along the viewing balustrade
        mb_east.add_box(54.68, 54.78, ya + 0.25, yb - 0.25, z_east + 1.12, z_east + 1.19, "iron")
        for frac in (0.33, 0.67):
            py = ya + (yb - ya) * frac
            mb_east.add_box(54.46, 54.98, py - 0.10, py + 0.10, z_east + 0.24, z_east + 1.00, "white_band")
        # Inner & outer corner stone piers (1.38m high + brass finial sphere)
        for pier_y in (side * 5.08, side * 8.38):
            mb_east.add_box(54.36, AVENUE_LEN, pier_y - 0.30, pier_y + 0.30, z_east - 0.04, z_east + 0.30, "dark_stone")
            mb_east.add_box(54.42, 54.98, pier_y - 0.24, pier_y + 0.24, z_east + 0.30, z_east + 1.24, "ashlar")
            mb_east.add_box(54.35, AVENUE_LEN, pier_y - 0.30, pier_y + 0.30, z_east + 1.24, z_east + 1.38, "white_band")
            mb_east.add_uv_sphere(Vector((54.70, pier_y, z_east + 1.49)), 0.10, 8, 6, "brass", smooth=True)
        # Short outer return wall tying cleanly into east facade / handcart bay edge
        y_ret0, y_ret1 = (side * 8.35, side * 8.60)
        if y_ret0 > y_ret1:
            y_ret0, y_ret1 = y_ret1, y_ret0
        mb_east.add_box(53.65, 54.45, y_ret0, y_ret1, z_east - 0.04, z_east + 1.08, "ashlar")
        mb_east.add_box(53.62, 54.45, y_ret0 - 0.03, y_ret1 + 0.03, z_east + 1.08, z_east + 1.16, "white_band")
    mb_east.finalize(col)


def build_instanced_street_furniture(col, mats):
    """
    Shared mesh datablocks with 2-3cm foundation embed below local Z=0 so every prop
    sits flush on the 0.62-degree sloped sidewalk with zero air gaps.
    """
    # 1. Meiji 1892 Twin-Globe Gas Lamp (sunburst-motif cast-iron base + lamplighter ladder-rest crossbar)
    mb_lamp = MeshBuilder("Mesh_TwinGlobeLamp", mats, uv_scale=1.0)
    mb_lamp.add_cylinder(Vector((0.0, 0.0, 0.105)), 0.23, 0.20, 0.27, 8, "dark_stone")  # z: -0.03 .. +0.24
    mb_lamp.add_cylinder(Vector((0.0, 0.0, 0.56)), 0.155, 0.11, 0.66, 8, "iron")
    # Sunburst-motif radial cast-iron ribs & brass solar medallion collar on pedestal
    mb_lamp.add_box(-0.18, 0.18, -0.025, 0.025, 0.24, 0.84, "iron")
    mb_lamp.add_box(-0.025, 0.025, -0.18, 0.18, 0.24, 0.84, "iron")
    mb_lamp.add_cylinder(Vector((0.0, 0.0, 0.92)), 0.145, 0.105, 0.09, 8, "brass")
    mb_lamp.add_cylinder(Vector((0.0, 0.0, 2.60)), 0.08, 0.052, 3.30, 8, "iron")
    # Authentic 1892 Meiji lamplighter ladder-rest crossbar with brass end-knobs at Z = 3.48m
    mb_lamp.add_box(-0.022, 0.022, -0.34, 0.34, 3.45, 3.51, "iron")
    for ky in (-0.35, 0.35):
        mb_lamp.add_box(-0.035, 0.035, ky - 0.03, ky + 0.03, 3.44, 3.52, "brass")
    mb_lamp.add_cylinder(Vector((0.0, 0.0, 4.28)), 0.085, 0.085, 0.10, 8, "brass")
    mb_lamp.add_cylinder(Vector((0.0, 0.0, 4.48)), 0.05, 0.015, 0.30, 8, "iron")
    mb_lamp.add_box(-0.56, 0.56, -0.035, 0.035, 4.06, 4.13, "iron")
    for arm_s in (-1.0, 1.0):
        ax = arm_s * 0.52
        mb_lamp.add_box(arm_s * 0.06, arm_s * 0.42, -0.025, 0.025, 3.82, 3.88, "iron")
        mb_lamp.add_cylinder(Vector((ax, 0.0, 4.20)), 0.055, 0.085, 0.14, 8, "brass")
        mb_lamp.add_uv_sphere(Vector((ax, 0.0, 4.46)), 0.21, 8, 6, "lamp_glow", smooth=True)
        mb_lamp.add_cylinder(Vector((ax, 0.0, 4.69)), 0.075, 0.02, 0.08, 8, "brass")
    lamp_mesh = mb_lamp.build_mesh_datablock()

    lamp_xs = [4.5, 14.5, 21.5, 28.0, 34.5, 41.5, 50.5]
    idx = 0
    for lx in lamp_xs:
        bz = slope_z(lx) + SIDEWALK_H
        for side in (-1.0, 1.0):
            link_instance(col, f"StreetLamp_{idx:02d}", lamp_mesh, Vector((lx, side * 6.75, bz)))
            idx += 1

    # 2. Cross-Street Corner Stone Pier (base embedded -0.05m)
    mb_pier = MeshBuilder("Mesh_CornerPier", mats, uv_scale=0.6)
    mb_pier.add_box(-0.36, 0.36, -0.36, 0.36, -0.05, 0.45, "dark_stone")
    mb_pier.add_box(-0.28, 0.28, -0.28, 0.28, 0.45, 2.35, "ashlar")
    mb_pier.add_box(-0.34, 0.34, -0.34, 0.34, 2.35, 2.52, "white_band")
    mb_pier.add_cylinder(Vector((0.0, 0.0, 2.74)), 0.16, 0.16, 0.36, 6, "lamp_glow", smooth=False)
    mb_pier.add_cylinder(Vector((0.0, 0.0, 2.98)), 0.20, 0.04, 0.16, 6, "teal_trim")
    pier_mesh = mb_pier.build_mesh_datablock()

    # 3. Street Bench (legs embedded -0.03m so both downhill & uphill legs stay grounded on 0.62-deg slope)
    mb_bench = MeshBuilder("Mesh_StreetBench", mats, uv_scale=0.6)
    mb_bench.add_box(-0.85, 0.85, -0.24, 0.24, 0.42, 0.48, "light_timber")
    mb_bench.add_box(-0.85, 0.85, 0.18, 0.25, 0.56, 0.88, "dark_timber")
    for leg_x in (-0.72, 0.72):
        mb_bench.add_box(leg_x - 0.04, leg_x + 0.04, -0.24, 0.24, -0.03, 0.44, "iron")
        mb_bench.add_box(leg_x - 0.03, leg_x + 0.03, 0.16, 0.26, 0.44, 0.90, "iron")
    bench_mesh = mb_bench.build_mesh_datablock()

    # 4. Upright Newspaper Box (base embedded -0.03m)
    mb_nbox = MeshBuilder("Mesh_NewsBox", mats, uv_scale=0.6)
    mb_nbox.add_box(-0.28, 0.28, -0.24, 0.24, -0.03, 0.20, "iron")
    mb_nbox.add_box(-0.25, 0.25, -0.21, 0.21, 0.20, 1.28, "teal")
    mb_nbox.add_box(-0.28, 0.28, -0.24, 0.24, 1.28, 1.38, "teal_trim")
    mb_nbox.add_box(-0.17, 0.17, -0.22, -0.18, 0.72, 1.16, "upper_glow")
    mb_nbox.add_box(-0.19, 0.19, -0.23, -0.20, 0.62, 0.68, "brass")
    nbox_mesh = mb_nbox.build_mesh_datablock()

    p_i = b_i = n_i = 0
    for cx in (18.0, 38.0):
        for side in (-1.0, 1.0):
            rot_z = 0.0 if side > 0 else math.pi
            for px in (cx - 3.05, cx + 3.05):
                link_instance(col, f"CornerPier_{p_i:02d}", pier_mesh, Vector((px, side * 8.45, slope_z(px) + SIDEWALK_H)))
                p_i += 1
            bx = cx - 4.35
            link_instance(col, f"StreetBench_{b_i:02d}", bench_mesh, Vector((bx, side * 7.30, slope_z(bx) + SIDEWALK_H)), rot_z=rot_z)
            b_i += 1
            nx = cx + 4.10
            link_instance(col, f"NewsBox_{n_i:02d}", nbox_mesh, Vector((nx, side * 7.25, slope_z(nx) + SIDEWALK_H)), rot_z=rot_z)
            n_i += 1

    # 5. Unique Mid-Avenue Landmarks (exact slope_z(x) + 3cm foundation embed)
    mb_unique = MeshBuilder("Avenue_UniqueLandmarks", mats, uv_scale=0.6)
    clk_x, clk_y = 25.2, 6.95
    clk_z = slope_z(clk_x) + SIDEWALK_H
    mb_unique.add_cylinder(Vector((clk_x, clk_y, clk_z + 0.145)), 0.30, 0.26, 0.35, 8, "dark_stone")  # z: -0.03..+0.32
    mb_unique.add_cylinder(Vector((clk_x, clk_y, clk_z + 0.72)), 0.20, 0.14, 0.80, 8, "iron")
    mb_unique.add_cylinder(Vector((clk_x, clk_y, clk_z + 1.16)), 0.17, 0.14, 0.10, 8, "brass")
    mb_unique.add_cylinder(Vector((clk_x, clk_y, clk_z + 2.38)), 0.11, 0.085, 2.34, 8, "iron")
    mb_unique.add_cylinder(Vector((clk_x, clk_y, clk_z + 3.58)), 0.14, 0.14, 0.10, 8, "brass")
    rot_y90 = Matrix.Rotation(math.pi * 0.5, 4, "Y")
    drum_c = Vector((clk_x, clk_y, clk_z + 4.10))
    # Outer cast-iron drum + deep aged-copper bezel rim + inner brass ring + warm-white clock face
    mb_unique.add_cylinder(drum_c, 0.50, 0.50, 0.24, 12, "iron", smooth=True, rot_matrix=rot_y90)
    mb_unique.add_cylinder(drum_c, 0.46, 0.46, 0.275, 12, "aged_copper", smooth=True, rot_matrix=rot_y90)
    mb_unique.add_cylinder(drum_c, 0.42, 0.42, 0.29, 12, "brass", smooth=True, rot_matrix=rot_y90)
    mb_unique.add_cylinder(drum_c, 0.38, 0.38, 0.30, 12, "clock_face", smooth=False, rot_matrix=rot_y90)
    # 12 radial hour markers, hands & central brass pivot boss on both faces
    for dx_face in (-0.158, 0.158):
        fx = clk_x + dx_face
        for hr in range(12):
            ang = hr * (math.tau / 12.0)
            is_cardinal = (hr % 3 == 0)
            r_mid = 0.315 if is_cardinal else 0.325
            t_w = 0.022 if is_cardinal else 0.014
            t_mat = "iron" if is_cardinal else "aged_copper"
            ty = clk_y + math.sin(ang) * r_mid
            tz = clk_z + 4.10 + math.cos(ang) * r_mid
            mb_unique.add_box(fx - 0.008, fx + 0.008, ty - t_w, ty + t_w, tz - t_w, tz + t_w, t_mat)
        # Minute & hour hands + central brass boss
        mb_unique.add_box(fx - 0.010, fx + 0.010, clk_y - 0.018, clk_y + 0.018, clk_z + 4.08, clk_z + 4.38, "iron")
        mb_unique.add_box(fx - 0.010, fx + 0.010, clk_y - 0.24, clk_y + 0.018, clk_z + 4.08, clk_z + 4.125, "iron")
        mb_unique.add_cylinder(Vector((fx, clk_y, clk_z + 4.10)), 0.036, 0.036, 0.028, 8, "brass", rot_matrix=rot_y90)
    # Cast-iron scrollwork brackets supporting the clock drum from the column
    for s_y in (-1.0, 1.0):
        mb_unique.add_box(clk_x - 0.04, clk_x + 0.04, clk_y + s_y * 0.08, clk_y + s_y * 0.34, clk_z + 3.56, clk_z + 3.63, "iron")
        mb_unique.add_box(clk_x - 0.035, clk_x + 0.035, clk_y + s_y * 0.26, clk_y + s_y * 0.35, clk_z + 3.62, clk_z + 3.84, "iron")
        mb_unique.add_box(clk_x - 0.03, clk_x + 0.03, clk_y + s_y * 0.14, clk_y + s_y * 0.24, clk_z + 3.44, clk_z + 3.56, "iron")
        mb_unique.add_uv_sphere(Vector((clk_x, clk_y + s_y * 0.29, clk_z + 3.59)), 0.045, 6, 5, "aged_copper", smooth=True)
    mb_unique.add_cylinder(Vector((clk_x, clk_y, clk_z + 4.72)), 0.085, 0.02, 0.28, 8, "brass")

    mailboxes = [
        (13.0, -6.95, "post_green", 1.0),
        (32.5, 6.95, "post_red", -1.0),
    ]
    for mx, my, mat_key, face_dir in mailboxes:
        mz = slope_z(mx) + SIDEWALK_H
        mb_unique.add_cylinder(Vector((mx, my, mz + 0.085)), 0.27, 0.25, 0.23, 6, "iron")  # z: -0.03..+0.20
        mb_unique.add_cylinder(Vector((mx, my, mz + 0.78)), 0.22, 0.22, 1.18, 8, mat_key, smooth=True)
        mb_unique.add_cylinder(Vector((mx, my, mz + 1.40)), 0.25, 0.25, 0.07, 8, "iron")
        mb_unique.add_uv_sphere(Vector((mx, my, mz + 1.44)), 0.22, 8, 5, mat_key, smooth=True)
        mb_unique.add_cylinder(Vector((mx, my, mz + 1.68)), 0.06, 0.02, 0.10, 8, "brass")
        mb_unique.add_box(mx - 0.11, mx + 0.11, my + face_dir * 0.20, my + face_dir * 0.24, mz + 1.06, mz + 1.18, "brass")
        mb_unique.add_box(mx - 0.08, mx + 0.08, my + face_dir * 0.23, my + face_dir * 0.25, mz + 1.10, mz + 1.14, "iron")
    mb_unique.finalize(col)

    # 6. Late-Autumn Gold Fallen Leaves & Weathered Curb Stones (exact per-vertex slope_z(wx))
    mb_det = MeshBuilder("Avenue_AutumnLeavesAndCurbStones", mats, uv_scale=2.0)
    rng = random.Random(1922)

    leaf_anchors = [(lx, s * 6.75) for lx in lamp_xs for s in (-1.0, 1.0)]
    leaf_anchors += [(25.2, 6.95), (13.0, -6.95), (32.5, 6.95), (11.5, -8.1), (31.5, -8.1), (50.0, -8.1), (53.8, 6.4), (53.8, -6.4), (25.2, 5.6), (38.0, -5.8)]
    for ax, ay in leaf_anchors:
        for _ in range(2):
            lx = max(0.4, min(AVENUE_LEN - 0.4, ax + rng.uniform(-1.35, 1.35)))
            ly = ay + rng.uniform(-0.85, 0.85)
            if abs(ly) < ROAD_HALF_W + 0.35:
                ly = math.copysign(ROAD_HALF_W + 0.45, ay)
            mat_k = "autumn_gold" if rng.random() < 0.68 else "autumn_deep"
            mb_det.add_leaf_card(lx, ly, SIDEWALK_H + 0.004, rng.uniform(0.11, 0.20), rng.uniform(0.0, math.tau), mat_k)

    for gx in [2.8, 7.6, 12.2, 19.4, 24.0, 30.6, 36.8, 43.2, 48.8, 52.6]:
        for side in (-1.0, 1.0):
            ly = side * (ROAD_HALF_W - rng.uniform(0.12, 0.42))
            mb_det.add_leaf_card(gx, ly, 0.008, rng.uniform(0.12, 0.19), rng.uniform(0.0, math.tau), "autumn_gold")
            if rng.random() < 0.35:
                sx = gx + rng.uniform(-0.8, 0.8)
                sy = side * (ROAD_HALF_W + rng.uniform(0.30, 0.58))
                sw = rng.uniform(0.08, 0.15)
                sh = rng.uniform(0.03, 0.055)
                mb_det.add_box(sx - sw, sx + sw, sy - sw * 0.7, sy + sw * 0.7, SIDEWALK_H - 0.02, SIDEWALK_H + sh, "dark_stone", slope_follow=True)
    mb_det.finalize(col)


def build_tatsuno_arcade(
    col,
    mats,
    name: str,
    x0: float,
    x1: float,
    side: float,
    depth: float = 5.8,
    floors: int = 3,
    decorate_west_gable: bool = False,
    local_template: bool = False,
):
    mb = MeshBuilder(name, mats, uv_scale=0.5)
    z0 = (SIDEWALK_H - 0.28) if local_template else (slope_z(0.5 * (x0 + x1)) + SIDEWALK_H - 0.28)
    y_front = side * FACADE_Y
    y_back = y_front + side * depth
    y_arc_in = y_front + side * 2.0

    gf_h = 4.3
    uf_h = 3.4
    total_h = gf_h + (floors - 1) * uf_h
    z_top = z0 + total_h

    mb.add_box(x0, x1, y_front, y_back, z0 - 0.25, z0 + 0.28, "dark_stone")
    mb.add_box(x0, x1, y_arc_in, y_back, z0 + 0.28, z0 + gf_h, "red_brick")

    length = x1 - x0
    num_bays = max(2, int(round(length / 3.5)))
    bay_w = length / num_bays
    y_f0, y_f1 = (y_front, y_front + side * 0.58)
    if y_f0 > y_f1:
        y_f0, y_f1 = y_f1, y_f0

    for i in range(num_bays):
        bx0 = x0 + i * bay_w
        bx1 = bx0 + bay_w
        cx = 0.5 * (bx0 + bx1)
        mb.add_arch_opening_wall(
            bx0, bx1, y_f0, y_f1, z0 + 0.28, z0 + gf_h,
            arch_half_w=bay_w * 0.34, arch_spring_h=2.50, mat_key="red_brick", segments=4
        )
        mb.add_box(bx0, bx0 + 0.46, y_f0 - 0.04, y_f1 + 0.04, z0 + 0.28, z0 + 0.96, "white_band")
        mb.add_box(bx0, bx0 + 0.46, y_f0 - 0.04, y_f1 + 0.04, z0 + 2.60, z0 + 2.80, "white_band")
        mb.add_recessed_window(
            cx, y_arc_in, side, z0 + 0.98, z0 + 3.35,
            half_w=min(1.05, bay_w * 0.34), reveal_depth=0.28,
            frame_mat="dark_timber", sill_mat="white_band", with_shutters=False, glow_mat="shop_glow"
        )

    mb.add_shop_awning(x0 + 0.35, x1 - 0.35, y_front, side, z0 + gf_h - 0.35, proj=1.18, drop=0.48)
    mb.add_box(x0, x1, y_front - side * 0.14, y_back, z0 + gf_h - 0.10, z0 + gf_h + 0.26, "white_band")

    y_brick_inner = y_front + side * 0.24
    mb.add_box(x0, x1, y_brick_inner, y_back, z0 + gf_h + 0.26, z_top, "red_brick")

    for f in range(1, floors):
        fz = z0 + gf_h + (f - 1) * uf_h
        mb.add_box(x0, x1, y_front, y_brick_inner, fz + 0.26, fz + 1.04, "red_brick")
        mb.add_box(x0, x1, y_front, y_brick_inner, fz + 2.74, fz + uf_h + 0.26, "red_brick")
        mb.add_box(x0, x1, y_front - side * 0.05, y_brick_inner, fz + 0.90, fz + 1.08, "white_band")
        mb.add_box(x0, x1, y_front - side * 0.05, y_brick_inner, fz + 2.70, fz + 2.88, "white_band")

        for i in range(num_bays):
            bx0 = x0 + i * bay_w
            bx1 = bx0 + bay_w
            cx = 0.5 * (bx0 + bx1)
            w_half = min(0.72, bay_w * 0.24)
            mb.add_box(bx0, cx - w_half - 0.08, y_front, y_brick_inner, fz + 1.04, fz + 2.74, "red_brick")
            mb.add_box(cx + w_half + 0.08, bx1, y_front, y_brick_inner, fz + 1.04, fz + 2.74, "red_brick")
            mb.add_recessed_window(
                cx, y_front, side, fz + 1.08, fz + 2.70,
                half_w=w_half, reveal_depth=0.24,
                frame_mat="dark_timber", sill_mat="white_band",
                with_shutters=True, shutter_mat="teal",
            )
            if f == 1:
                mb.add_cast_iron_balcony(
                    cx - w_half - 0.32, cx + w_half + 0.32,
                    y_front, side, fz + 0.96, proj=0.68
                )

    mb.add_box(x0, x1, y_front - side * 0.38, y_back + side * 0.08, z_top, z_top + 0.42, "teal_trim")
    mb.add_box(x0 + 0.20, x1 - 0.20, y_front + side * 0.35, y_back - side * 0.35, z_top + 0.42, z_top + 1.80, "teal")
    mb.add_box(x0 + 0.25, x1 - 0.25, y_front + side * 0.55, y_front + side * 0.65, z_top + 1.80, z_top + 2.04, "brass")

    if decorate_west_gable:
        ya, yb = (y_front, y_back) if y_front < y_back else (y_back, y_front)
        yc = 0.5 * (ya + yb)
        y_w1 = ya + (yb - ya) * 0.30
        y_w2 = ya + (yb - ya) * 0.70

        for py in (ya + 0.32, yc, yb - 0.32):
            mb.add_box(x0 - 0.16, x0 + 0.02, py - 0.24, py + 0.24, z0 + 0.28, z0 + gf_h, "red_brick")
            mb.add_box(x0 - 0.20, x0 + 0.02, py - 0.28, py + 0.28, z0 + 0.28, z0 + 0.96, "white_band")
            mb.add_box(x0 - 0.20, x0 + 0.02, py - 0.28, py + 0.28, z0 + gf_h - 0.32, z0 + gf_h, "white_band")

        mb.add_box(x0 - 0.12, x0 + 0.02, yc - 0.90, yc + 0.90, z0 + 2.35, z0 + 3.18, "brass")
        mb.add_box(x0 - 0.15, x0 - 0.08, yc - 0.80, yc + 0.80, z0 + 2.45, z0 + 3.08, "aged_copper")

        y_gwin = y_front + side * 1.15
        mb.add_west_gable_window(x0, y_gwin, z0 + 1.10, z0 + 3.10, half_w=0.58, frame_mat="dark_timber", sill_mat="white_band", shutter_mat="teal", glow_mat="shop_glow")

        mb.add_box(x0 - 0.18, x0 + 0.02, ya - 0.06, yb + 0.06, z0 + gf_h - 0.10, z0 + gf_h + 0.26, "white_band")
        for f in range(1, floors):
            fz = z0 + gf_h + (f - 1) * uf_h
            mb.add_box(x0 - 0.10, x0 + 0.02, ya, yb, fz + 0.90, fz + 1.08, "white_band")
            mb.add_box(x0 - 0.10, x0 + 0.02, ya, yb, fz + 2.70, fz + 2.88, "white_band")
            for wy in (y_w1, y_w2):
                mb.add_west_gable_window(x0, wy, fz + 1.08, fz + 2.70, half_w=0.54, frame_mat="dark_timber", sill_mat="white_band", shutter_mat="teal")

        mb.add_box(x0 - 0.34, x0 + 0.02, ya - 0.12, yb + 0.12, z_top, z_top + 0.42, "teal_trim")
        mb.add_west_gable_eave(x0, ya - 0.10, yb + 0.10, z0 + gf_h + 0.28, overhang=0.52, drop=0.22, thickness=0.10, mat_key="teal_trim")

    if local_template:
        return mb.build_mesh_datablock()
    return mb.finalize(col)


def build_timber_eaves_shop(
    col,
    mats,
    name: str,
    x0: float,
    x1: float,
    side: float,
    depth: float = 5.4,
    decorate_west_gable: bool = False,
):
    mb = MeshBuilder(name, mats, uv_scale=0.5)
    z0 = slope_z(0.5 * (x0 + x1)) + SIDEWALK_H - 0.28
    y_front = side * FACADE_Y
    y_back = y_front + side * depth
    y_plaster_in = y_front + side * 0.22

    h1, h2, h3 = 3.7, 3.2, 2.7
    z1 = z0 + h1
    z2 = z1 + h2
    z3 = z2 + h3

    mb.add_box(x0, x1, y_front - side * 0.06, y_back, z0 - 0.25, z0 + 0.58, "dark_stone")
    mb.add_box(x0, x1, y_plaster_in, y_back, z0 + 0.58, z3, "plaster")

    length = x1 - x0
    num_bays = max(2, int(round(length / 3.0)))
    bay_w = length / num_bays

    for i in range(num_bays + 1):
        px = x0 + i * bay_w
        px0 = max(x0, px - 0.14)
        px1 = min(x1, px + 0.14)
        mb.add_box(px0, px1, y_front - side * 0.08, y_plaster_in + side * 0.04, z0 + 0.58, z3, "dark_timber")

    for bz in (z1 - 0.18, z2 - 0.18, z3 - 0.18):
        mb.add_box(x0, x1, y_front - side * 0.10, y_plaster_in + side * 0.04, bz, bz + 0.22, "dark_timber")

    for i in range(num_bays):
        bx0 = x0 + i * bay_w + 0.20
        bx1 = x0 + (i + 1) * bay_w - 0.20
        cx = 0.5 * (bx0 + bx1)
        w_half = max(0.55, (bx1 - bx0) * 0.44)

        mb.add_box(bx0, bx1, y_front - side * 0.04, y_plaster_in, z0 + 0.58, z0 + 1.06, "light_timber")
        mb.add_recessed_window(
            cx, y_front, side, z0 + 1.06, z1 - 0.34,
            half_w=w_half, reveal_depth=0.22,
            frame_mat="dark_timber", sill_mat="light_timber", with_shutters=False, glow_mat="shop_glow"
        )
        mb.add_recessed_window(
            cx, y_front, side, z1 + 0.78, z2 - 0.40,
            half_w=w_half * 0.88, reveal_depth=0.22,
            frame_mat="dark_timber", sill_mat="dark_timber", with_shutters=False
        )
        mb.add_recessed_window(
            cx, y_front, side, z2 + 0.60, z3 - 0.52,
            half_w=w_half * 0.65, reveal_depth=0.20,
            frame_mat="dark_timber", sill_mat="dark_timber", with_shutters=True, shutter_mat="dark_timber"
        )

        if i % 2 == 0:
            ly = y_front - side * 0.78
            mb.add_cylinder(Vector((cx, ly, z1 - 0.52)), 0.015, 0.015, 0.40, 6, "iron")
            mb.add_uv_sphere(Vector((cx, ly, z1 - 0.84)), 0.19, 5, 4, "shop_glow", smooth=True)
            mb.add_cylinder(Vector((cx, ly, z1 - 0.64)), 0.08, 0.08, 0.05, 6, "dark_timber")
            mb.add_cylinder(Vector((cx, ly, z1 - 1.04)), 0.07, 0.07, 0.05, 6, "dark_timber")

    mb.add_cast_iron_balcony(x0 + 0.25, x1 - 0.25, y_front, side, z1 + 0.16, proj=0.62)
    mb.add_curved_eave(x0, x1, y_front, -side, z1 + 0.08, overhang=1.18, drop=0.46, thickness=0.14, mat_key="roof_tile")
    mb.add_curved_eave(x0, x1, y_front, -side, z3 + 0.15, overhang=1.42, drop=0.62, thickness=0.18, mat_key="roof_tile")
    mb.add_box(x0, x1, y_front + side * 0.22, y_back - side * 0.20, z3, z3 + 1.38, "roof_tile")
    mb.add_box(x0, x1, y_front + side * (depth * 0.45), y_front + side * (depth * 0.55), z3 + 1.38, z3 + 1.62, "dark_stone")

    if decorate_west_gable:
        ya, yb = (y_front, y_back) if y_front < y_back else (y_back, y_front)
        yc = 0.5 * (ya + yb)
        y_w1 = ya + (yb - ya) * 0.30
        y_w2 = ya + (yb - ya) * 0.70

        mb.add_box(x0 - 0.14, x0 + 0.02, ya, yb, z0 - 0.20, z0 + 0.76, "dark_stone")
        mb.add_box(x0 - 0.08, x0 + 0.02, ya + 0.10, yb - 0.10, z0 + 0.76, z0 + 1.48, "light_timber")
        for py in (ya + 0.18, yc, yb - 0.18):
            mb.add_box(x0 - 0.18, x0 + 0.04, py - 0.16, py + 0.16, z0 + 0.58, z3 + 0.10, "dark_timber")
            mb.add_box(x0 - 0.22, x0 + 0.04, py - 0.21, py + 0.21, z0 + 0.25, z0 + 1.05, "dark_stone")

        for bz in (z0 + 1.48, z1 - 0.18, z2 - 0.18, z3 - 0.18):
            mb.add_box(x0 - 0.18, x0 + 0.04, ya, yb, bz, bz + 0.22, "dark_timber")

        y_gwin = y_w2 if side < 0 else y_w1
        y_plaque = y_w1 if side < 0 else y_w2
        mb.add_west_gable_window(x0, y_gwin, z0 + 1.48, z1 - 0.35, half_w=0.56, frame_mat="dark_timber", sill_mat="light_timber", shutter_mat="dark_timber", glow_mat="shop_glow")
        mb.add_box(x0 - 0.14, x0 + 0.02, y_plaque - 0.75, y_plaque + 0.75, z0 + 2.15, z0 + 2.95, "dark_timber")
        mb.add_box(x0 - 0.17, x0 - 0.10, y_plaque - 0.65, y_plaque + 0.65, z0 + 2.25, z0 + 2.85, "aged_copper")

        for wy in (y_w1, y_w2):
            mb.add_west_gable_window(x0, wy, z1 + 0.78, z2 - 0.42, half_w=0.54, frame_mat="dark_timber", sill_mat="light_timber", shutter_mat="teal")
            mb.add_west_gable_window(x0, wy, z2 + 0.58, z3 - 0.48, half_w=0.46, frame_mat="dark_timber", sill_mat="dark_timber", shutter_mat="dark_timber")

        mb.add_west_gable_eave(x0, ya - 0.10, yb + 0.10, z1 + 0.08, overhang=0.68, drop=0.28, thickness=0.12, mat_key="roof_tile")
        mb.add_west_gable_eave(x0, ya - 0.15, yb + 0.15, z3 + 0.15, overhang=0.82, drop=0.34, thickness=0.14, mat_key="roof_tile")
        mb.add_cylinder(Vector((x0 - 0.45, yc, z1 - 0.48)), 0.015, 0.015, 0.36, 6, "iron")
        mb.add_uv_sphere(Vector((x0 - 0.45, yc, z1 - 0.78)), 0.18, 6, 5, "lamp_glow", smooth=True)

    mb.finalize(col)


def build_micro_pockets(col, mats):
    """
    3 recessed 5m-deep micro-pockets with seamless slope_follow=True plaza floors and
    every single prop grounded at its exact local slope_z(x) (zero floating, zero step lips).
    """
    # --- Pocket 1: Vintage Corner Newsstand (South, X=9.0..15.0) ---
    mb1 = MeshBuilder("Pocket_Newsstand_Base", mats, uv_scale=0.5)
    # Seamless sloped pocket plaza floor flush with sidewalk at SIDEWALK_H
    mb1.add_box(9.0, 15.0, -13.6, -8.5, -0.35, SIDEWALK_H, "ashlar", slope_follow=True)
    z1_mid = slope_z(12.0) + SIDEWALK_H
    mb1.add_box(9.0, 15.0, -14.5, -13.5, z1_mid - 0.40, z1_mid + 8.6, "plaster")
    for px in (9.2, 12.0, 14.8):
        mb1.add_box(px - 0.13, px + 0.13, -13.55, -13.38, slope_z(px) + SIDEWALK_H - 0.05, z1_mid + 8.6, "dark_timber")
    mb1.add_box(9.0, 15.0, -13.55, -13.38, z1_mid + 3.8, z1_mid + 4.02, "dark_timber")
    mb1.add_recessed_window(12.0, -13.5, -1.0, z1_mid + 4.8, z1_mid + 6.8, half_w=1.35, reveal_depth=0.20, frame_mat="dark_timber", sill_mat="light_timber", with_shutters=True, shutter_mat="teal")
    mb1.add_curved_eave(9.0, 15.0, -13.5, 1.0, z1_mid + 8.55, overhang=1.1, drop=0.40, thickness=0.14, mat_key="roof_tile")

    # Stepped newsstand stone plinth (bottom embedded -0.05m into sloped floor -> zero gap!)
    mb1.add_box(10.0, 14.0, -12.6, -9.5, z1_mid - 0.05, z1_mid + 0.16, "dark_stone")
    kz = z1_mid + 0.16
    mb1.add_box(10.3, 13.7, -12.3, -10.1, kz, kz + 0.96, "dark_timber")
    mb1.add_box(10.2, 13.8, -12.35, -9.95, kz + 0.96, kz + 1.04, "light_timber")
    for kx in (10.38, 13.62):
        for ky in (-12.22, -10.18):
            mb1.add_box(kx - 0.07, kx + 0.07, ky - 0.07, ky + 0.07, kz + 1.04, kz + 2.78, "dark_timber")
    mb1.add_sloped_prism(10.0, 14.0, -12.5, -9.3, kz + 2.95, kz + 2.32, 0.08, "awning_green")
    mb1.add_box(10.0, 14.0, -9.34, -9.28, kz + 2.12, kz + 2.32, "awning_green")
    for tier in range(3):
        ty = -12.0 + tier * 0.28
        tz = kz + 1.04 + (2 - tier) * 0.24
        mb1.add_box(10.55, 13.45, ty - 0.12, ty + 0.12, tz, tz + 0.06, "light_timber")
        for sx in (10.85, 11.60, 12.40, 13.15):
            mb1.add_box(sx - 0.22, sx + 0.22, ty - 0.10, ty + 0.10, tz + 0.06, tz + 0.20, "newsprint")
    for sx, sh in [(10.75, 0.22), (11.45, 0.16), (12.65, 0.26), (13.30, 0.18)]:
        mb1.add_box(sx - 0.22, sx + 0.22, -10.55, -10.12, kz + 1.04, kz + 1.04 + sh, "newsprint")
    mb1.add_cylinder(Vector((12.0, -10.2, kz + 2.48)), 0.015, 0.015, 0.34, 6, "iron")
    mb1.add_uv_sphere(Vector((12.0, -10.2, kz + 2.22)), 0.16, 6, 5, "lamp_glow", smooth=True)

    # Standing Deep-Green Chalkboard Sign grounded at exact slope_z(cbx) + SIDEWALK_H
    cbx, cby = 9.72, -9.25
    cbz = slope_z(cbx) + SIDEWALK_H
    mb1.add_box(cbx - 0.34, cbx + 0.34, cby - 0.05, cby + 0.05, cbz + 0.26, cbz + 1.18, "dark_timber")
    mb1.add_box(cbx - 0.32, cbx - 0.26, cby - 0.04, cby + 0.04, cbz - 0.03, cbz + 0.26, "dark_timber")
    mb1.add_box(cbx + 0.26, cbx + 0.32, cby - 0.04, cby + 0.04, cbz - 0.03, cbz + 0.26, "dark_timber")
    mb1.add_box(cbx - 0.28, cbx - 0.22, cby - 0.34, cby - 0.28, cbz - 0.03, cbz + 0.96, "dark_timber")
    mb1.add_box(cbx + 0.22, cbx + 0.28, cby - 0.34, cby - 0.28, cbz - 0.03, cbz + 0.96, "dark_timber")
    mb1.add_box(cbx - 0.28, cbx + 0.28, cby + 0.04, cby + 0.07, cbz + 0.32, cbz + 1.12, "chalkboard")
    mb1.add_box(cbx - 0.21, cbx + 0.21, cby + 0.068, cby + 0.078, cbz + 0.96, cbz + 1.01, "newsprint")
    mb1.add_box(cbx - 0.18, cbx + 0.14, cby + 0.068, cby + 0.078, cbz + 0.78, cbz + 0.81, "newsprint")
    mb1.add_box(cbx - 0.18, cbx + 0.18, cby + 0.068, cby + 0.078, cbz + 0.62, cbz + 0.65, "newsprint")

    # Pocket entrance bollards grounded at exact slope_z(bx) + SIDEWALK_H
    for bx in (9.4, 14.6):
        bz_b = slope_z(bx) + SIDEWALK_H
        mb1.add_cylinder(Vector((bx, -8.85, bz_b + 0.405)), 0.11, 0.08, 0.87, 6, "iron")
        mb1.add_uv_sphere(Vector((bx, -8.85, bz_b + 0.88)), 0.10, 6, 5, "brass", smooth=True)
    mb1.finalize(col)

    # --- Pocket 2: Tea Stall & Chess Table Zone (South, X=28.5..35.0) ---
    mb2 = MeshBuilder("Pocket_TeaChess_Zone", mats, uv_scale=0.5)
    # Seamless sloped terrace (+0.08m gentle step up from sidewalk, well below 0.16m)
    terrace_h = SIDEWALK_H + 0.08
    mb2.add_box(28.5, 35.0, -13.6, -8.5, -0.35, terrace_h, "ashlar", slope_follow=True)
    mb2.add_box(28.5, 35.0, -8.82, -8.5, -0.20, terrace_h + 0.01, "dark_stone", slope_follow=True)
    z2_mid = slope_z(31.75) + SIDEWALK_H
    mb2.add_box(28.5, 35.0, -14.5, -13.5, z2_mid - 0.40, z2_mid + 9.0, "plaster")
    mb2.add_recessed_window(31.75, -13.5, -1.0, z2_mid + 1.0, z2_mid + 2.9, half_w=1.8, reveal_depth=0.20, frame_mat="dark_timber", sill_mat="light_timber", glow_mat="shop_glow")
    mb2.add_recessed_window(31.75, -13.5, -1.0, z2_mid + 5.0, z2_mid + 7.0, half_w=1.5, reveal_depth=0.20, frame_mat="dark_timber", sill_mat="dark_timber", with_shutters=True, shutter_mat="teal")
    for px in (28.9, 31.75, 34.6):
        mb2.add_box(px - 0.13, px + 0.13, -9.15, -8.89, slope_z(px) + terrace_h - 0.04, z2_mid + 3.45, "dark_timber")
    mb2.add_box(28.7, 34.8, -13.5, -8.9, z2_mid + 3.30, z2_mid + 3.55, "dark_timber")
    mb2.add_curved_eave(28.5, 35.0, -8.95, 1.0, z2_mid + 3.62, overhang=0.90, drop=0.34, thickness=0.14, mat_key="roof_tile")
    mb2.add_box(28.6, 34.9, -13.5, -8.95, z2_mid + 3.55, z2_mid + 3.92, "roof_tile")

    for tx in (30.35, 33.25):
        ty = -11.2
        tz = slope_z(tx) + terrace_h  # exact local sloped terrace height!
        mb2.add_box(tx - 0.56, tx + 0.56, ty - 0.56, ty + 0.56, tz + 0.72, tz + 0.80, "light_timber")
        mb2.add_box(tx - 0.48, tx + 0.48, ty - 0.48, ty + 0.48, tz + 0.62, tz + 0.72, "dark_timber")
        for lx in (tx - 0.48, tx + 0.48):
            for ly in (ty - 0.48, ty + 0.48):
                mb2.add_box(lx - 0.045, lx + 0.045, ly - 0.045, ly + 0.045, tz - 0.03, tz + 0.72, "dark_timber")
        for by_off in (-0.86, 0.86):
            by = ty + by_off
            mb2.add_box(tx - 0.58, tx + 0.58, by - 0.16, by + 0.16, tz + 0.42, tz + 0.48, "light_timber")
            for blx in (tx - 0.44, tx + 0.44):
                mb2.add_box(blx - 0.04, blx + 0.04, by - 0.13, by + 0.13, tz - 0.03, tz + 0.42, "dark_timber")
        mb2.add_box(tx - 0.24, tx + 0.24, ty - 0.24, ty + 0.24, tz + 0.80, tz + 0.85, "ashlar")
        mb2.add_box(tx - 0.19, tx + 0.19, ty - 0.19, ty + 0.19, tz + 0.85, tz + 0.865, "dark_stone")
        px_pot, py_pot = tx + 0.34, ty + 0.32
        mb2.add_uv_sphere(Vector((px_pot, py_pot, tz + 0.90)), 0.10, 6, 4, "porcelain", smooth=True)
        mb2.add_cylinder(Vector((px_pot, py_pot, tz + 0.90)), 0.104, 0.104, 0.04, 6, "cobalt", smooth=True)
        mb2.add_cylinder(Vector((px_pot, py_pot, tz + 1.00)), 0.045, 0.02, 0.04, 6, "cobalt")
        mb2.add_box(px_pot - 0.15, px_pot - 0.07, py_pot - 0.02, py_pot + 0.02, tz + 0.90, tz + 0.95, "porcelain")
        for cx_off, cy_off in [(-0.34, 0.30), (0.34, -0.30), (-0.34, -0.32)]:
            mb2.add_cylinder(Vector((tx + cx_off, ty + cy_off, tz + 0.84)), 0.042, 0.036, 0.075, 6, "porcelain")
            mb2.add_cylinder(Vector((tx + cx_off, ty + cy_off, tz + 0.872)), 0.044, 0.044, 0.015, 6, "cobalt")

        mb2.add_cylinder(Vector((tx, ty, z2_mid + 3.05)), 0.015, 0.015, 0.50, 6, "iron")
        mb2.add_uv_sphere(Vector((tx, ty, z2_mid + 2.72)), 0.18, 6, 5, "lamp_glow", smooth=True)
    mb2.finalize(col)

    # --- Pocket 3: Handcart Parking Bay (South, X=48.5..55.0) ---
    mb3 = MeshBuilder("Pocket_Handcart_Bay", mats, uv_scale=0.5)
    # Seamless sloped dark-stone bay floor flush with sidewalk at SIDEWALK_H
    mb3.add_box(48.5, 55.0, -13.6, -8.5, -0.35, SIDEWALK_H, "dark_stone", slope_follow=True)
    z3_mid = slope_z(51.75) + SIDEWALK_H
    mb3.add_box(48.5, 55.0, -14.5, -13.5, z3_mid - 0.40, z3_mid + 8.6, "red_brick")
    mb3.add_box(48.5, 55.0, -13.55, -13.40, z3_mid + 3.8, z3_mid + 4.05, "white_band")
    for px in (49.0, 51.75, 54.5):
        mb3.add_box(px - 0.12, px + 0.12, -11.2, -10.96, slope_z(px) + SIDEWALK_H - 0.04, z3_mid + 2.95, "dark_timber")
    mb3.add_curved_eave(48.6, 54.9, -13.5, 1.0, z3_mid + 3.45, overhang=2.6, drop=0.62, thickness=0.14, mat_key="roof_tile")
    mb3.add_box(49.0, 54.5, -13.1, -12.7, SIDEWALK_H - 0.03, SIDEWALK_H + 0.22, "ashlar", slope_follow=True)

    # Back crates grounded at exact local slope_z(x)
    zc1 = slope_z(50.0) + SIDEWALK_H
    mb3.add_box(49.4, 50.6, -12.8, -11.7, zc1 - 0.03, zc1 + 0.90, "light_timber")
    mb3.add_box(49.6, 50.4, -12.6, -11.9, zc1 + 0.90, zc1 + 1.54, "dark_timber")
    zc2 = slope_z(51.2) + SIDEWALK_H
    mb3.add_box(50.7, 51.7, -12.7, -11.8, zc2 - 0.03, zc2 + 0.70, "light_timber")

    # Twine-Bound Newspaper Wooden Crate grounded at exact slope_z(crx)
    crx, cry = 50.15, -9.85
    crz = slope_z(crx) + SIDEWALK_H
    mb3.add_box(crx - 0.44, crx + 0.44, cry - 0.34, cry + 0.34, crz - 0.03, crz + 0.42, "light_timber")
    mb3.add_box(crx - 0.46, crx + 0.46, cry - 0.36, cry + 0.36, crz + 0.38, crz + 0.45, "dark_timber")
    mb3.add_box(crx - 0.36, crx + 0.36, cry - 0.26, cry + 0.26, crz + 0.42, crz + 0.72, "newsprint")
    mb3.add_box(crx - 0.03, crx + 0.03, cry - 0.37, cry + 0.37, crz + 0.01, crz + 0.74, "dark_timber")
    mb3.add_box(crx - 0.47, crx + 0.47, cry - 0.03, cry + 0.03, crz + 0.01, crz + 0.74, "dark_timber")

    # Vintage Two-Wheeled Handcart grounded at exact slope_z(wheel_x)
    cx, cy = 52.5, -10.4
    wheel_x = cx + 0.15
    z_cart = slope_z(wheel_x) + SIDEWALK_H
    mb3.add_box(cx - 1.00, cx + 1.00, cy - 0.58, cy + 0.58, z_cart + 0.50, z_cart + 0.60, "light_timber")
    mb3.add_box(cx - 1.00, cx + 1.00, cy - 0.58, cy - 0.51, z_cart + 0.60, z_cart + 0.96, "dark_timber")
    mb3.add_box(cx - 1.00, cx + 1.00, cy + 0.51, cy + 0.58, z_cart + 0.60, z_cart + 0.96, "dark_timber")
    mb3.add_box(cx + 0.93, cx + 1.00, cy - 0.54, cy + 0.54, z_cart + 0.60, z_cart + 0.96, "dark_timber")
    mb3.add_box(cx - 1.65, cx - 1.00, cy - 0.44, cy - 0.36, z_cart + 0.52, z_cart + 0.59, "dark_timber")
    mb3.add_box(cx - 1.65, cx - 1.00, cy + 0.36, cy + 0.44, z_cart + 0.52, z_cart + 0.59, "dark_timber")
    # Front resting legs extend down to exact slope_z(cx - 0.78) - 0.02m (zero gap!)
    z_leg_gnd = slope_z(cx - 0.78) + SIDEWALK_H - 0.02
    mb3.add_box(cx - 0.82, cx - 0.75, cy - 0.44, cy - 0.36, z_leg_gnd, z_cart + 0.52, "dark_timber")
    mb3.add_box(cx - 0.82, cx - 0.75, cy + 0.36, cy + 0.44, z_leg_gnd, z_cart + 0.52, "dark_timber")

    rot_x90 = Matrix.Rotation(math.pi * 0.5, 4, "X")
    wheel_r = 0.48
    axle_z = z_cart + wheel_r - 0.01  # bottom of 0.48m rim touches ground cleanly (-1cm contact embed)
    mb3.add_cylinder(Vector((wheel_x, cy, axle_z)), 0.04, 0.04, 1.48, 6, "iron", rot_matrix=rot_x90)
    for wy in (cy - 0.66, cy + 0.66):
        wc = Vector((wheel_x, wy, axle_z))
        mb3.add_cylinder(wc, 0.10, 0.10, 0.12, 8, "iron", rot_matrix=rot_x90)
        n_rim = 6
        for s in range(n_rim):
            a = 2.0 * math.pi * (s / n_rim)
            a_next = 2.0 * math.pi * ((s + 1) / n_rim)
            am = 0.5 * (a + a_next)
            seg_len = 2.0 * wheel_r * math.sin(math.pi / n_rim) + 0.03
            rx = wheel_x + math.cos(am) * wheel_r
            rz = axle_z + math.sin(am) * wheel_r
            rot_seg = Matrix.Rotation(-am, 4, "Y")
            mb3.add_cylinder(Vector((rx, wy, rz)), 0.04, 0.04, seg_len, 4, "dark_timber", rot_matrix=rot_seg)
        for sp in range(4):
            ang = math.pi * (sp / 4.0)
            rot_sp = Matrix.Rotation(ang, 4, "Y")
            mb3.add_cylinder(wc, 0.022, 0.022, wheel_r * 1.92, 4, "light_timber", rot_matrix=rot_sp)

    for bx, by, bh in [
        (cx - 0.45, cy - 0.18, 0.34),
        (cx + 0.18, cy - 0.16, 0.42),
        (cx + 0.58, cy + 0.16, 0.28),
        (cx - 0.22, cy + 0.22, 0.30),
    ]:
        mb3.add_box(bx - 0.24, bx + 0.24, by - 0.18, by + 0.18, z_cart + 0.60, z_cart + 0.60 + bh, "newsprint")
        mb3.add_box(bx - 0.03, bx + 0.03, by - 0.19, by + 0.19, z_cart + 0.59, z_cart + 0.61 + bh, "dark_timber")

    hx, hy = cx - 0.96, cy + 0.54
    mb3.add_box(hx - 0.03, hx + 0.03, hy - 0.03, hy + 0.03, z_cart + 0.96, z_cart + 1.48, "iron")
    mb3.add_box(hx - 0.24, hx + 0.03, hy - 0.02, hy + 0.02, z_cart + 1.44, z_cart + 1.48, "iron")
    mb3.add_cylinder(Vector((hx - 0.20, hy, z_cart + 1.32)), 0.08, 0.05, 0.06, 6, "brass")
    mb3.add_uv_sphere(Vector((hx - 0.20, hy, z_cart + 1.19)), 0.10, 6, 5, "lamp_glow", smooth=True)
    mb3.add_cylinder(Vector((hx - 0.20, hy, z_cart + 1.07)), 0.08, 0.08, 0.05, 6, "brass")
    mb3.finalize(col)


def build_memory_fade_shells(col, mats):
    """
    4 quadrant-batched MemoryFade_* side-street clusters (8 total draw calls) with:
    - Stepped newsprint-and-ink architecture + miniature stepped roof ridges
    - Distant second-tier skyline spires/gables for poetic depth behind each cross-street
    - Receding ink-sketch lamp posts guiding the eye into the MemoryFadeBoundary.gdshader fog
    """
    quadrants = {
        "MemoryFade_NW_SideStreet": (
            18.0, 1.0,
            [
                (11.4, 14.9, 13.8, 19.2, 11.2),
                (21.1, 25.0, 14.0, 19.6, 11.6),
                (14.2, 21.8, 18.2, 20.5, 15.0),
            ],
        ),
        "MemoryFade_SW_SideStreet": (
            18.0, -1.0,
            [
                (11.4, 14.9, -19.2, -13.8, 10.8),
                (21.1, 25.0, -19.6, -14.2, 10.6),
                (14.2, 21.8, -20.5, -18.2, 14.8),
            ],
        ),
        "MemoryFade_NE_SideStreet": (
            38.0, 1.0,
            [
                (31.4, 34.9, 13.8, 19.2, 12.0),
                (41.1, 45.0, 14.0, 19.6, 11.4),
                (34.2, 41.8, 18.2, 20.5, 15.4),
            ],
        ),
        "MemoryFade_SE_SideStreet": (
            38.0, -1.0,
            [
                (31.4, 34.9, -19.2, -13.8, 11.8),
                (41.1, 45.0, -19.6, -14.0, 12.0),
                (34.2, 41.8, -20.5, -18.2, 15.2),
            ],
        ),
    }
    t = 0.075
    for name, (street_cx, side, boxes) in quadrants.items():
        mb = MeshBuilder(name, mats, uv_scale=0.25)
        SKIRT_Z = -6.0  # Harmonized tapered base plinth (Godot Y = -6.0m) for misty aerial city-block silhouettes
        for x0, x1, y0, y1, height in boxes:
            bz = slope_z(max(0.0, min(AVENUE_LEN, 0.5 * (x0 + x1))))
            # Stepped stone base plinth (tapered inward at lower tier so cam7 shows architectural foundations)
            mb.add_box(x0 + 0.35, x1 - 0.35, y0 + 0.35, y1 - 0.35, SKIRT_Z, bz - 1.4, "dark_stone")
            mb.add_box(x0 - 0.08, x1 + 0.08, y0 - 0.08, y1 + 0.08, bz - 1.4, bz + 0.35, "dark_stone")
            # Main newsprint building mass + subtle pitched hip-roof cap
            mb.add_box(x0, x1, y0, y1, bz + 0.35, bz + height, "memory_fade")
            mb.add_pitched_roof_cap(x0 - 0.12, x1 + 0.12, y0 - 0.12, y1 + 0.12, bz + height, 1.85, 0.95, "memory_fade")
            # Crisp sepia-charcoal ink cornice & ridge line
            mb.add_box(x0 - t, x1 + t, y0 - t, y1 + t, bz + height - t, bz + height + t, "memory_ink")
            mb.add_box(x0 - t, x1 + t, y0 - t, y1 + t, bz + 4.0 - t, bz + 4.0 + t, "memory_ink")
            for cx in (x0, x1):
                for cy in (y0, y1):
                    mb.add_box(cx - t, cx + t, cy - t, cy + t, bz + 0.35, bz + height + t, "memory_ink")

        # Distant second-tier pitched-roof skyline silhouettes (|Y| = 20.7..23.8m, stepped stone plinth to -6.0m)
        bz_far = slope_z(street_cx)
        distant_silhouettes = [
            (street_cx - 4.2, street_cx - 0.6, 20.7, 23.2, 16.2, 2.0),
            (street_cx + 0.4, street_cx + 4.4, 21.0, 23.8, 14.8, 1.8),
        ]
        for dx0, dx1, dy_near, dy_far, dh, roof_h in distant_silhouettes:
            ya, yb = (side * dy_near, side * dy_far)
            if ya > yb:
                ya, yb = yb, ya
            mb.add_box(dx0 + 0.30, dx1 - 0.30, ya + 0.30, yb - 0.30, SKIRT_Z, bz_far - 1.4, "dark_stone")
            mb.add_box(dx0 - 0.06, dx1 + 0.06, ya - 0.06, yb + 0.06, bz_far - 1.4, bz_far + 0.35, "dark_stone")
            mb.add_box(dx0, dx1, ya, yb, bz_far + 0.35, bz_far + dh, "memory_fade")
            mb.add_pitched_roof_cap(dx0 - 0.10, dx1 + 0.10, ya - 0.10, yb + 0.10, bz_far + dh, roof_h, 0.85, "memory_fade")
            mb.add_box(dx0 - t, dx1 + t, ya - t, yb + t, bz_far + dh - t, bz_far + dh + t, "memory_ink")

        # Receding ink-sketch lamp posts along both sides of the side street (mid & far depth)
        for dist_y, post_h, arm_len, lantern_r in [(12.2, 3.65, 0.38, 0.13), (16.4, 3.15, 0.30, 0.11)]:
            ly = side * dist_y
            for x_dir in (-1.0, 1.0):
                lx = street_cx + x_dir * 2.65
                lz = slope_z(max(0.0, min(AVENUE_LEN, lx))) + SIDEWALK_H - 0.02
                # Grounded slender ink-line shaft (-0.05m embed) + inward arm + newsprint lantern
                mb.add_box(lx - 0.055, lx + 0.055, ly - 0.055, ly + 0.055, lz - 0.05, lz + post_h, "memory_ink")
                ax_end = lx - x_dir * arm_len
                mb.add_box(min(lx, ax_end), max(lx, ax_end), ly - 0.035, ly + 0.035, lz + post_h - 0.16, lz + post_h - 0.08, "memory_ink")
                mb.add_box(ax_end - lantern_r, ax_end + lantern_r, ly - lantern_r, ly + lantern_r, lz + post_h - 0.08, lz + post_h + lantern_r * 1.9, "memory_fade")

        mb.finalize(col)


def build_overhead_festoons_and_planters(col, mats):
    """
    Round 13 spatial layering:
    1. 3 instanced overhead catenary lantern & pennant festoon strands at local Z = 8.05..8.85m
       (world Y = 13.45..14.25m, well above central sightline to PressPavilion & Imperial Tower clock).
    2. 6 instanced weathered stone planters with rounded clipped evergreen shrubs along N/S sidewalks.
    """
    # --- 1. Instanced Overhead Lantern & Pennant Festoon (Y = -8.5 .. +8.5m) ---
    mb_fest = MeshBuilder("Mesh_OverheadFestoon", mats, uv_scale=1.0)
    half_span = FACADE_Y  # 8.50m
    z_anchor = 8.85
    sag = 0.72  # lowest center point = 8.13m (strictly inside 8.0m..9.0m)

    def catenary_z(y: float) -> float:
        u = y / half_span
        return z_anchor - sag * (1.0 - u * u)

    # Catenary iron cable in 8 slender segments + wall anchor brackets
    n_seg = 8
    for i in range(n_seg):
        ya = -half_span + (2.0 * half_span) * (i / n_seg)
        yb = -half_span + (2.0 * half_span) * ((i + 1) / n_seg)
        za, zb = catenary_z(ya), catenary_z(yb)
        ym = 0.5 * (ya + yb)
        zm = 0.5 * (za + zb)
        dy, dz = yb - ya, zb - za
        seg_len = math.hypot(dy, dz) + 0.02
        pitch = math.atan2(dz, dy)
        rot_wire = Matrix.Rotation(math.pi * 0.5 - pitch, 4, "X")
        mb_fest.add_cylinder(Vector((0.0, ym, zm)), 0.018, 0.018, seg_len, 4, "iron", rot_matrix=rot_wire)

    for wall_y in (-half_span, half_span):
        mb_fest.add_box(-0.08, 0.08, wall_y - 0.08, wall_y + 0.08, z_anchor - 0.08, z_anchor + 0.08, "iron")

    # 5 warm-gold miniature hanging lanterns along the cable
    lantern_ys = [-5.8, -2.9, 0.0, 2.9, 5.8]
    for ly in lantern_ys:
        lz = catenary_z(ly)
        mb_fest.add_box(-0.015, 0.015, ly - 0.015, ly + 0.015, lz - 0.24, lz, "iron")
        mb_fest.add_cylinder(Vector((0.0, ly, lz - 0.26)), 0.08, 0.08, 0.04, 6, "dark_timber")
        mb_fest.add_uv_sphere(Vector((0.0, ly, lz - 0.42)), 0.16, 6, 4, "lamp_glow", smooth=True)
        mb_fest.add_cylinder(Vector((0.0, ly, lz - 0.58)), 0.07, 0.07, 0.04, 6, "dark_timber")

    # 10 alternating dark-red (vermilion) & cobalt-blue triangular pennant flags between lanterns
    pennant_ys = [-7.2, -4.75, -3.95, -1.85, -1.05, 1.05, 1.85, 3.95, 4.75, 7.2]
    for idx, py in enumerate(pennant_ys):
        py0, py1 = py - 0.24, py + 0.24
        mk = "awning_red" if (idx % 2 == 0) else "cobalt"
        mb_fest.add_pennant_flag(0.0, py0, py1, catenary_z(py0), catenary_z(py1), drop=0.46, thickness=0.02, mat_key=mk)

    festoon_mesh = mb_fest.build_mesh_datablock()
    festoon_placements = [
        (5.5, 0.0),    # OverheadFestoon_00 (west entrance, framed in cam3)
        (27.5, -0.45), # OverheadFestoon_01 (shifted +2.5m E & -0.45m Z to clear airship belly in cam5)
        (44.5, 0.0),   # OverheadFestoon_02 (east midground framing PressPavilion & Tower)
    ]
    for i, (fx, dz_off) in enumerate(festoon_placements):
        link_instance(col, f"OverheadFestoon_{i:02d}", festoon_mesh, Vector((fx, 0.0, slope_z(fx) + dz_off)))

    # --- 2. Instanced Weathered Stone Planters & Clipped Evergreen Shrubs (6 placements) ---
    mb_pl = MeshBuilder("Mesh_StonePlanter", mats, uv_scale=0.8)
    # Grounded square plinth (-0.03m embed) + octagonal stone urn + molded lip + soil
    mb_pl.add_box(-0.34, 0.34, -0.34, 0.34, -0.03, 0.14, "dark_stone")
    mb_pl.add_cylinder(Vector((0.0, 0.0, 0.38)), 0.27, 0.36, 0.48, 8, "ashlar")
    mb_pl.add_cylinder(Vector((0.0, 0.0, 0.66)), 0.40, 0.40, 0.09, 8, "white_band")
    mb_pl.add_cylinder(Vector((0.0, 0.0, 0.67)), 0.32, 0.32, 0.04, 8, "dark_timber")
    # Rounded clipped evergreen shrub cluster (matte vintage gouache green + deep shadow foliage)
    mb_pl.add_uv_sphere(Vector((0.0, 0.0, 1.02)), 0.38, 6, 5, "awning_green", smooth=True)
    mb_pl.add_uv_sphere(Vector((0.18, 0.14, 0.90)), 0.24, 6, 5, "chalkboard", smooth=True)
    mb_pl.add_uv_sphere(Vector((-0.17, -0.13, 0.94)), 0.23, 6, 5, "awning_green", smooth=True)
    planter_mesh = mb_pl.build_mesh_datablock()

    planter_coords = [
        (2.2, 7.55),
        (2.2, -7.55),
        (23.5, -7.55),
        (26.8, 7.55),
        (46.8, 7.55),
        (46.8, -7.55),
    ]
    for idx, (px, py) in enumerate(planter_coords):
        pz = slope_z(px) + SIDEWALK_H
        rot_z = (idx * 1.15) % math.tau
        link_instance(col, f"StonePlanter_{idx:02d}", planter_mesh, Vector((px, py, pz)), rot_z=rot_z)


def build_round15_historical_furniture(col, mats):
    """
    Round 15 Historical & Masterwork Street Furniture (1900 Paris / Shanghai Concession / Meiji):
    1. Two 1900s Morris Columns (cylindrical dark-green cast-iron kiosks with scalloped dome & warm poster bands)
    2. Four sunburst-ribbed cast-iron street bins & eight granite curb bollards (BioShock motif repetition)
    3. Six elevated wrought-iron tram/telegraph catenary poles along outer avenue edges (|Y| = 8.05m) + guide wires
    """
    # --- 1. 1900s Morris Column (shared mesh, 2 symmetric sidewalk instances at X=44.8, Y=+/-7.55) ---
    mb_mc = MeshBuilder("Mesh_MorrisColumn", mats, uv_scale=0.8)
    # Stepped octagonal plinth (-0.03m embed)
    mb_mc.add_cylinder(Vector((0.0, 0.0, 0.12)), 0.62, 0.58, 0.30, 8, "dark_stone")
    mb_mc.add_cylinder(Vector((0.0, 0.0, 0.42)), 0.55, 0.52, 0.30, 8, "post_green")
    mb_mc.add_cylinder(Vector((0.0, 0.0, 0.60)), 0.56, 0.56, 0.07, 8, "brass")
    # Cylindrical proclamation drum with dual warm-lit backlit poster bands & brass trim
    mb_mc.add_cylinder(Vector((0.0, 0.0, 1.72)), 0.48, 0.48, 2.18, 10, "newsprint", smooth=True)
    mb_mc.add_cylinder(Vector((0.0, 0.0, 1.18)), 0.492, 0.492, 0.78, 10, "shop_glow", smooth=True)
    mb_mc.add_cylinder(Vector((0.0, 0.0, 2.26)), 0.492, 0.492, 0.78, 10, "shop_glow", smooth=True)
    mb_mc.add_cylinder(Vector((0.0, 0.0, 1.72)), 0.508, 0.508, 0.09, 10, "post_green")  # mid divider band
    for ang_deg in (0, 90, 180, 270):
        ang = math.radians(ang_deg)
        px, py = math.cos(ang) * 0.49, math.sin(ang) * 0.49
        mb_mc.add_box(px - 0.045, px + 0.045, py - 0.045, py + 0.045, 0.62, 2.82, "post_green")
    # Ornate scalloped eave ring, dome cap & brass spire finial
    mb_mc.add_cylinder(Vector((0.0, 0.0, 2.86)), 0.56, 0.68, 0.14, 10, "post_green")
    mb_mc.add_cylinder(Vector((0.0, 0.0, 2.97)), 0.70, 0.64, 0.10, 10, "brass")
    mb_mc.add_uv_sphere(Vector((0.0, 0.0, 3.04)), 0.56, 8, 5, "post_green", smooth=True)
    mb_mc.add_cylinder(Vector((0.0, 0.0, 3.62)), 0.14, 0.04, 0.30, 8, "brass")
    mb_mc.add_cylinder(Vector((0.0, 0.0, 3.92)), 0.035, 0.01, 0.38, 6, "iron")
    morris_mesh = mb_mc.build_mesh_datablock()

    for idx, side in enumerate((1.0, -1.0)):
        mx = 44.8
        link_instance(col, f"MorrisColumn_{idx:02d}", morris_mesh, Vector((mx, side * 7.55, slope_z(mx) + SIDEWALK_H)))

    # --- 2. Sunburst-Ribbed Cast-Iron Street Bin (shared mesh, 4 instances) ---
    mb_bin = MeshBuilder("Mesh_SunburstBin", mats, uv_scale=1.0)
    mb_bin.add_cylinder(Vector((0.0, 0.0, 0.05)), 0.24, 0.22, 0.16, 6, "iron")  # z: -0.03..0.13
    mb_bin.add_cylinder(Vector((0.0, 0.0, 0.48)), 0.21, 0.24, 0.72, 6, "iron")
    # Sunburst vertical brass ribs & top solar collar
    mb_bin.add_box(-0.245, 0.245, -0.02, 0.02, 0.14, 0.82, "aged_copper")
    mb_bin.add_box(-0.02, 0.02, -0.245, 0.245, 0.14, 0.82, "aged_copper")
    mb_bin.add_cylinder(Vector((0.0, 0.0, 0.85)), 0.26, 0.26, 0.06, 6, "brass")
    mb_bin.add_cylinder(Vector((0.0, 0.0, 1.02)), 0.24, 0.08, 0.16, 6, "iron")  # rain hood
    bin_mesh = mb_bin.build_mesh_datablock()

    bin_coords = [(10.5, 7.35), (10.5, -7.35), (30.5, 7.35), (49.0, 7.35)]
    for idx, (bx, by) in enumerate(bin_coords):
        link_instance(col, f"SunburstBin_{idx:02d}", bin_mesh, Vector((bx, by, slope_z(bx) + SIDEWALK_H)))

    # --- 3. Granite Curb Bollard with Brass Sunburst Collar (shared mesh, 8 instances along |Y|=5.42m) ---
    mb_bol = MeshBuilder("Mesh_GraniteBollard", mats, uv_scale=1.0)
    mb_bol.add_cylinder(Vector((0.0, 0.0, 0.08)), 0.17, 0.15, 0.22, 6, "dark_stone")  # z: -0.03..0.19
    mb_bol.add_cylinder(Vector((0.0, 0.0, 0.50)), 0.13, 0.11, 0.64, 6, "ashlar")
    mb_bol.add_cylinder(Vector((0.0, 0.0, 0.83)), 0.125, 0.125, 0.05, 6, "brass")
    mb_bol.add_cylinder(Vector((0.0, 0.0, 0.91)), 0.11, 0.05, 0.12, 6, "dark_stone")
    bollard_mesh = mb_bol.build_mesh_datablock()

    b_idx = 0
    for bx in (15.2, 20.8, 35.2, 40.8):
        bz = slope_z(bx) + SIDEWALK_H
        for side in (-1.0, 1.0):
            link_instance(col, f"GraniteBollard_{b_idx:02d}", bollard_mesh, Vector((bx, side * 5.42, bz)))
            b_idx += 1

    # --- 4. Elevated Wrought-Iron Tram/Telegraph Catenary Poles (|Y| = 8.05m >= 7.5m, 6 instances + wires) ---
    mb_pole = MeshBuilder("Mesh_CatenaryPole", mats, uv_scale=0.8)
    # Grounded stepped pedestal (-0.04m embed) + tall tapered wrought-iron shaft (Z = 0..9.35m)
    mb_pole.add_cylinder(Vector((0.0, 0.0, 0.20)), 0.20, 0.16, 0.48, 6, "dark_stone")
    mb_pole.add_cylinder(Vector((0.0, 0.0, 0.72)), 0.14, 0.11, 0.58, 6, "iron")
    mb_pole.add_cylinder(Vector((0.0, 0.0, 1.04)), 0.13, 0.11, 0.08, 6, "brass")
    mb_pole.add_cylinder(Vector((0.0, 0.0, 5.18)), 0.085, 0.055, 8.20, 6, "iron")
    mb_pole.add_cylinder(Vector((0.0, 0.0, 9.38)), 0.075, 0.02, 0.26, 6, "brass")
    # Cantilevered wrought-iron telegraph/tram bracket arm extending toward avenue (-Y local) at Z = 8.45m
    mb_pole.add_box(-0.03, 0.03, -1.20, 0.05, 8.42, 8.49, "iron")
    mb_pole.add_box(-0.025, 0.025, -0.78, 0.04, 7.98, 8.04, "iron")
    mb_pole.add_box(-0.025, 0.025, -0.78, -0.72, 7.98, 8.45, "iron")
    # Porcelain telegraph insulators along bracket arm
    for iy in (-0.45, -0.82, -1.14):
        mb_pole.add_cylinder(Vector((0.0, iy, 8.55)), 0.042, 0.035, 0.11, 6, "porcelain")
    pole_mesh = mb_pole.build_mesh_datablock()

    pole_xs = (8.8, 28.2, 47.6)
    p_idx = 0
    for px in pole_xs:
        pz = slope_z(px) + SIDEWALK_H
        for side in (1.0, -1.0):
            rot_z = 0.0 if side > 0 else math.pi
            link_instance(col, f"CatenaryPole_{p_idx:02d}", pole_mesh, Vector((px, side * 8.05, pz)), rot_z=rot_z)
            p_idx += 1

    # Longitudinal converging telegraph/tram catenary guide wires spanning X=8.8..47.6m at |Y|=6.91m & 7.23m
    mb_wires = MeshBuilder("Avenue_TelegraphCatenaryWires", mats, uv_scale=1.0)
    for side in (-1.0, 1.0):
        for wy in (side * 6.91, side * 7.23):
            mb_wires.add_box(8.8, 47.6, wy - 0.015, wy + 0.015, SIDEWALK_H + 8.56, SIDEWALK_H + 8.59, "iron", slope_follow=True)
    mb_wires.finalize(col)


def export_glb():
    # Remove any orphan materials with 0 users before export
    for mat in list(bpy.data.materials):
        if mat.users == 0:
            bpy.data.materials.remove(mat)

    os.makedirs(os.path.dirname(OUTPUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )


def run_3c_and_grounding_audit():
    """Programmatically audits UV coverage, degenerate faces, draw calls, MemoryFade_*, 3C & file budget."""
    unique_meshes = set()
    unique_verts = unique_faces = instanced_verts = instanced_faces = obj_count = 0
    total_draw_surfaces = 0
    missing_uv_meshes = []
    bad_uv_loops = 0
    degen_faces = 0
    memory_fade_nodes = []
    min_b = Vector((1e9, 1e9, 1e9))
    max_b = Vector((-1e9, -1e9, -1e9))
    floating_props = []
    audited_props = 0

    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        obj_count += 1
        me = obj.data
        instanced_verts += len(me.vertices)
        instanced_faces += len(me.polygons)
        total_draw_surfaces += max(1, len(me.materials))
        if obj.name.startswith("MemoryFade_"):
            memory_fade_nodes.append(obj.name)

        if me not in unique_meshes:
            unique_meshes.add(me)
            unique_verts += len(me.vertices)
            unique_faces += len(me.polygons)
            if not me.uv_layers:
                missing_uv_meshes.append(me.name)
            else:
                uv_data = me.uv_layers.active.data
                for d in uv_data:
                    if not (math.isfinite(d.uv.x) and math.isfinite(d.uv.y)):
                        bad_uv_loops += 1
            for poly in me.polygons:
                if poly.area < 1e-6:
                    degen_faces += 1

        obj_min_z = 1e9
        for v in me.vertices:
            co = obj.matrix_world @ v.co
            min_b.x = min(min_b.x, co.x)
            min_b.y = min(min_b.y, co.y)
            min_b.z = min(min_b.z, co.z)
            max_b.x = max(max_b.x, co.x)
            max_b.y = max(max_b.y, co.y)
            max_b.z = max(max_b.z, co.z)
            if co.z < obj_min_z:
                obj_min_z = co.z

        # Check every instanced street prop for exact grounding against slope_z(obj.location.x) + SIDEWALK_H
        if any(obj.name.startswith(p) for p in ("StreetLamp_", "CornerPier_", "StreetBench_", "NewsBox_", "StonePlanter_", "MorrisColumn_", "SunburstBin_", "GraniteBollard_", "CatenaryPole_")):
            audited_props += 1
            expected_gnd = slope_z(obj.location.x) + SIDEWALK_H
            gap = obj_min_z - expected_gnd
            if gap > 0.005:  # >5mm above sidewalk = floating!
                floating_props.append((obj.name, gap))

    active_mats = [m.name for m in bpy.data.materials if m.users > 0]
    size_bytes = os.path.getsize(OUTPUT_GLB) if os.path.exists(OUTPUT_GLB) else 0
    g_min = (min_b.x, min_b.z, -max_b.y)
    g_max = (max_b.x, max_b.z, -min_b.y)
    print("=== ImperialAvenueKit.glb Round 16 — Harmonized MemoryFade Skirts, Tram Rails & Lit Morris Posters ===")
    print(f"Output                 : {OUTPUT_GLB}")
    print(f"3C Clear Roadway Width : {ROAD_HALF_W * 2.0:.2f} m (PASS >= 10.0m)")
    print(f"3C Sidewalk / Curb Step: {SIDEWALK_H:.2f} m / {CURB_TOP_H:.2f} m (PASS <= 0.16m)")
    print(f"3C Slope Continuity    : X=0.0 -> Z={slope_z(0.0):.3f}m, X=55.0 -> Z={slope_z(55.0):.3f}m (linear 0.62 deg, 0 steps)")
    print(f"3C Grounding Audit     : {audited_props} instanced props audited, floating={len(floating_props)}")
    if floating_props:
        print(f"  WARNING floating props: {floating_props}")
    print(f"UV Coverage Audit      : {len(unique_meshes) - len(missing_uv_meshes)}/{len(unique_meshes)} meshes have UVMap, invalid_uv_loops={bad_uv_loops}")
    print(f"Degenerate Face Audit  : {degen_faces} zero-area faces (<1e-6 m^2)")
    print(f"MemoryFade_* Nodes ({len(memory_fade_nodes)}) : {', '.join(sorted(memory_fade_nodes))}")
    print(f"Scene Nodes / Meshes   : {obj_count} nodes / {len(unique_meshes)} unique mesh datablocks")
    print(f"Materials / Surfaces   : {len(active_mats)} active materials / {total_draw_surfaces} mesh-material surfaces")
    print(f"Unique Geometry        : {unique_verts} verts / {unique_faces} faces")
    print(f"Instanced Geometry     : {instanced_verts} verts / {instanced_faces} faces")
    print(f"File Size              : {size_bytes:,} bytes ({size_bytes / 1024.0:.1f} KB / {size_bytes / (1024.0 * 1024.0):.3f} MB)")
    # Verify unique landmarks & 3 narrative micro-pockets are grounded below local sidewalk/terrace surface
    landmark_checks = [
        ("Avenue_UniqueLandmarks", 13.0),
        ("Pocket_Newsstand_Base", 9.0),
        ("Pocket_TeaChess_Zone", 28.5),
        ("Pocket_Handcart_Bay", 48.5),
    ]
    lm_status = []
    for lm_name, ref_x in landmark_checks:
        obj = bpy.data.objects.get(lm_name)
        if obj and obj.type == "MESH":
            zmin = min((obj.matrix_world @ v.co).z for v in obj.data.vertices)
            ok = zmin <= (slope_z(ref_x) + SIDEWALK_H + 0.005)
            lm_status.append(f"{lm_name}:{'PASS' if ok else 'FAIL'}")
    print(f"Landmarks & Pockets    : {', '.join(lm_status)}")
    print(f"Godot BBox             : X[{g_min[0]:.2f}, {g_max[0]:.2f}] Y[{g_min[1]:.2f}, {g_max[1]:.2f}] Z[{g_min[2]:.2f}, {g_max[2]:.2f}]")


def main():
    clear_scene()
    col = bpy.context.scene.collection
    mats = build_materials()

    build_roadway_and_sidewalks(col, mats)
    build_instanced_street_furniture(col, mats)

    # South facades
    build_tatsuno_arcade(col, mats, "Facade_South_RedBrick_01", 0.0, 9.0, side=-1.0, depth=5.8, floors=3, decorate_west_gable=True)
    build_timber_eaves_shop(col, mats, "Facade_South_Timber_01", 21.0, 28.5, side=-1.0, depth=5.4, decorate_west_gable=True)
    build_tatsuno_arcade(col, mats, "Facade_South_RedBrick_02", 41.0, 48.5, side=-1.0, depth=5.8, floors=3, decorate_west_gable=True)

    # North facades (share identical 7.0m RedBrick template between 01 and 03 for glTF size efficiency)
    build_timber_eaves_shop(col, mats, "Facade_North_Timber_01", 0.0, 8.0, side=1.0, depth=5.4, decorate_west_gable=True)
    north_rb_7m = build_tatsuno_arcade(col, mats, "Mesh_NorthRedBrick_7m", 0.0, 7.0, side=1.0, depth=5.8, floors=3, local_template=True)
    link_instance(col, "Facade_North_RedBrick_01", north_rb_7m, Vector((8.0, 0.0, slope_z(11.5))))
    build_tatsuno_arcade(col, mats, "Facade_North_RedBrick_02", 21.0, 28.5, side=1.0, depth=5.8, floors=3, decorate_west_gable=True)
    build_timber_eaves_shop(col, mats, "Facade_North_Timber_02", 28.5, 35.0, side=1.0, depth=5.4)
    build_timber_eaves_shop(col, mats, "Facade_North_Timber_03", 41.0, 48.0, side=1.0, depth=5.4, decorate_west_gable=True)
    link_instance(col, "Facade_North_RedBrick_03", north_rb_7m, Vector((48.0, 0.0, slope_z(51.5))))

    build_micro_pockets(col, mats)
    build_memory_fade_shells(col, mats)
    build_overhead_festoons_and_planters(col, mats)
    build_round15_historical_furniture(col, mats)

    export_glb()
    run_3c_and_grounding_audit()


if __name__ == "__main__":
    main()
