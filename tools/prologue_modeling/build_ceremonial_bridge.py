#!/usr/bin/env python3
"""Build CeremonialBridge.glb (S9: 1900s Grand Masonry & Riveted Steel Arch Ceremonial Bridge).

Blender 5.3.0 headless script.
Coordinate contract (Blender local, before export_yup=True -> Godot (X, Z, -Y)):
- Local origin (0, 0, 0) corresponds to Godot world West bridgehead (+120.0, 18.0, -36.0)
- Span: X in [0.0, 52.0m] -> Godot world (+120, 18.0, -36) to (+172, 20.0, -36)
- Elevation: smooth +2.0m ceremonial climb with gentle camber (Z(0) = 0.000m, Z(52) = +2.000m)
- Width: 10.40m total (Y in [-5.20, +5.20]):
    6.50m clear carriageway (Y in [-3.25, +3.25], >= 6.4m) + 1.20m sidewalks each side
    (9.30m clear walkable between inner faces of stone balustrades at |Y| = 4.65m)
- Substructure: 5.30m gravity abutments with 28-deg wing walls + 2 monumental battered ashlar
  piers with cutwater prows (分水尖) extending to local Z = -34.0m (world Y = -16.0m <= -14.0m),
  braced by lower tie-arches at Z = -24.0m (world Y = -6.0m), supporting 3 x 12.0m segmental
  stone-and-riveted-steel spandrel arches (三孔石券+铆接钢肋拱).
- Colliders (-colonly): smooth continuous sloped deck + 1.20m continuous stone balustrade colliders.
- Budget: strictly < 1.8 MB, <= 12 PBR materials, zero inverted normals.
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_PATH = os.path.join(
    REPO_ROOT, "assets", "architecture", "prologue", "CeremonialBridge.glb"
)

# Master S9 dimensional constants
BRIDGE_LEN = 52.0          # World X = +120.0 -> +172.0
DECK_RISE = 2.0            # World Y = 18.0 -> 20.0 (+2.0m climb)
DECK_CAMBER = 0.22         # Gentle monumental camber (0 at both ends)
WORLD_ORIGIN_Y = 18.0      # Local Z = 0.0 -> World Y = +18.0m
PIER_BOTTOM_Z = -34.0      # World Y = -16.0m (strictly <= -14.0m into gorge mist)

HALF_W = 5.20              # 10.40m total bridge width
CARRIAGE_HALF_W = 3.25     # 6.50m clear carriageway (>= 6.4m)
WALK_HALF_W = 4.65         # 9.30m clear walkable between stone balustrades
BALUSTRADE_Y = 4.88        # Balustrade centerline
SIDEWALK_DZ = 0.12         # Raised sidewalk step

# 3-arch layout: 4.50 + 12.00 + 3.50 + 12.00 + 3.50 + 12.00 + 4.50 = 52.00m
ARCH_SPANS = [
    (4.50, 16.50),
    (20.00, 32.00),
    (35.50, 47.50),
]
PIER_CENTERS = [18.25, 33.75]
PIER_TOP_W = 3.50
PIER_BOT_W = 5.60
ABUTMENT_W = 5.30          # 5.30m gravity abutments


def deck_z(x: float) -> float:
    """Exact ceremonial deck elevation: Z(0.0) = 0.000m, Z(52.0) = 2.000m."""
    t = max(0.0, min(1.0, x / BRIDGE_LEN))
    return DECK_RISE * t + DECK_CAMBER * math.sin(math.pi * t)


def srgb_to_linear(c: float) -> float:
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hex_rgba(hex_str: str) -> tuple[float, float, float, float]:
    h = hex_str.lstrip("#")
    r = srgb_to_linear(int(h[0:2], 16) / 255.0)
    g = srgb_to_linear(int(h[2:4], 16) / 255.0)
    b = srgb_to_linear(int(h[4:6], 16) / 255.0)
    return (r, g, b, 1.0)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(
    name: str,
    hex_color: str,
    roughness: float = 0.85,
    metallic: float = 0.0,
    emission_hex: str | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = hex_rgba(hex_color)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = hex_rgba(emission_hex)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def create_materials() -> dict[str, bpy.types.Material]:
    """10 disciplined PBR materials (<= 12 budget), matching Master Palette (iron aliased to steel for -1 DC)."""
    m_steel = make_material("Mat_RivetedSteel", "#2B2E33", roughness=0.42, metallic=0.78)
    return {
        "stone": make_material("Mat_AshlarStone", "#B8AFA2", roughness=0.86, metallic=0.0),
        "dark_stone": make_material("Mat_DarkAshlar", "#7A7268", roughness=0.90, metallic=0.0),
        "white_stone": make_material("Mat_WhiteGranite", "#DDD5C7", roughness=0.80, metallic=0.0),
        "runner_stone": make_material("Mat_RunnerStone", "#857D73", roughness=0.72, metallic=0.0),
        "pier_damp": make_material("Mat_PierDamp", "#525960", roughness=0.56, metallic=0.0),
        "steel": m_steel,
        "iron": m_steel,
        "teal_copper": make_material("Mat_TealCopper", "#4C7A72", roughness=0.42, metallic=0.55),
        "brass": make_material("Mat_BrassGold", "#CBA45C", roughness=0.28, metallic=0.86),
        "lantern": make_material(
            "Mat_LanternGlow",
            "#FFDA93",
            roughness=0.16,
            metallic=0.0,
            emission_hex="#FFDA93",
            emission_strength=3.4,
        ),
        "collider": make_material("Mat_ColliderHidden", "#808080", roughness=1.0, metallic=0.0),
    }


class MeshBuilder:
    """Clean multi-material bmesh builder with verified outward normals and box UVs."""

    def __init__(self, name: str, mat_list: list[bpy.types.Material], mat_names: list[str]):
        self.name = name
        self.bm = bmesh.new()
        self.mat_list = mat_list
        self.mat_index = {n: i for i, n in enumerate(mat_names)}

    def add_box(
        self,
        center: Vector,
        size: Vector,
        mat_key: str,
        rot_matrix: Matrix | None = None,
    ) -> None:
        xform = Matrix.Translation(center)
        if rot_matrix is not None:
            xform = xform @ rot_matrix
        xform = xform @ Matrix.Diagonal((size.x, size.y, size.z, 1.0))
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=xform)
        m_idx = self.mat_index[mat_key]
        verts = set(res["verts"])
        for f in self.bm.faces:
            if all(v in verts for v in f.verts):
                f.material_index = m_idx

    def add_curved_deck_strip(
        self,
        x_start: float,
        x_end: float,
        y0: float,
        y1: float,
        dz_bot: float,
        dz_top: float,
        mat_key: str,
        segs: int = 20,
    ) -> None:
        m_idx = self.mat_index[mat_key]
        dx = (x_end - x_start) / segs
        rings = []
        for i in range(segs + 1):
            x = x_start + i * dx
            z = deck_z(x)
            rings.append([
                self.bm.verts.new((x, y0, z + dz_bot)),
                self.bm.verts.new((x, y1, z + dz_bot)),
                self.bm.verts.new((x, y1, z + dz_top)),
                self.bm.verts.new((x, y0, z + dz_top)),
            ])
        for i in range(segs):
            a, b = rings[i], rings[i + 1]
            for f_verts in (
                (a[0], a[1], b[1], b[0]),
                (a[3], b[3], b[2], a[2]),
                (a[0], b[0], b[3], a[3]),
                (a[1], a[2], b[2], b[1]),
            ):
                f = self.bm.faces.new(f_verts)
                f.material_index = m_idx
        f0 = self.bm.faces.new([rings[0][0], rings[0][3], rings[0][2], rings[0][1]])
        f0.material_index = m_idx
        f1 = self.bm.faces.new([rings[-1][0], rings[-1][1], rings[-1][2], rings[-1][3]])
        f1.material_index = m_idx

    def add_beam_3d(
        self,
        p0: Vector,
        p1: Vector,
        width: float,
        height: float,
        mat_key: str,
    ) -> None:
        axis = p1 - p0
        length = axis.length
        if length < 1e-5:
            return
        x_dir = axis.normalized()
        up_ref = Vector((0.0, 0.0, 1.0)) if abs(x_dir.z) < 0.95 else Vector((0.0, 1.0, 0.0))
        y_dir = up_ref.cross(x_dir).normalized()
        z_dir = x_dir.cross(y_dir).normalized()
        rot = Matrix((
            (x_dir.x, y_dir.x, z_dir.x, 0.0),
            (x_dir.y, y_dir.y, z_dir.y, 0.0),
            (x_dir.z, y_dir.z, z_dir.z, 0.0),
            (0.0, 0.0, 0.0, 1.0),
        ))
        self.add_box((p0 + p1) * 0.5, Vector((length, width, height)), mat_key, rot_matrix=rot)

    def add_frustum(
        self,
        center_xy: tuple[float, float],
        z0: float,
        z1: float,
        rx0: float,
        ry0: float,
        rx1: float,
        ry1: float,
        sides: int,
        mat_key: str,
        angle_offset: float = 0.0,
        cap_bot: bool = True,
        cap_top: bool = True,
    ) -> None:
        cx, cy = center_xy
        bot_v, top_v = [], []
        for i in range(sides):
            ang = angle_offset + 2.0 * math.pi * i / sides
            ca, sa = math.cos(ang), math.sin(ang)
            bot_v.append(self.bm.verts.new((cx + rx0 * ca, cy + ry0 * sa, z0)))
            top_v.append(self.bm.verts.new((cx + rx1 * ca, cy + ry1 * sa, z1)))
        m_idx = self.mat_index[mat_key]
        for i in range(sides):
            j = (i + 1) % sides
            f = self.bm.faces.new([bot_v[i], bot_v[j], top_v[j], top_v[i]])
            f.material_index = m_idx
        if cap_bot and rx0 > 1e-4 and ry0 > 1e-4:
            fb = self.bm.faces.new(list(reversed(bot_v)))
            fb.material_index = m_idx
        if cap_top and rx1 > 1e-4 and ry1 > 1e-4:
            ft = self.bm.faces.new(top_v)
            ft.material_index = m_idx

    def add_sphere(
        self,
        center: Vector,
        radius: float,
        mat_key: str,
        u_segs: int = 8,
        v_segs: int = 5,
    ) -> None:
        res = bmesh.ops.create_uvsphere(
            self.bm,
            u_segments=u_segs,
            v_segments=v_segs,
            radius=radius,
            matrix=Matrix.Translation(center),
        )
        m_idx = self.mat_index[mat_key]
        verts = set(res["verts"])
        for f in self.bm.faces:
            if all(v in verts for v in f.verts):
                f.material_index = m_idx

    def add_polygon_prism_z(
        self,
        pts_xy: list[tuple[float, float]],
        z0: float,
        z1: float,
        mat_key: str,
    ) -> None:
        """Extrude a convex/simple 2D XY polygon vertically from z0 to z1."""
        n = len(pts_xy)
        bot_v = [self.bm.verts.new((x, y, z0)) for (x, y) in pts_xy]
        top_v = [self.bm.verts.new((x, y, z1)) for (x, y) in pts_xy]
        m_idx = self.mat_index[mat_key]
        for i in range(n):
            j = (i + 1) % n
            f = self.bm.faces.new([bot_v[i], bot_v[j], top_v[j], top_v[i]])
            f.material_index = m_idx
        fb = self.bm.faces.new(list(reversed(bot_v)))
        fb.material_index = m_idx
        ft = self.bm.faces.new(top_v)
        ft.material_index = m_idx

    def add_cutwater_cap(
        self,
        cx: float,
        y_base: float,
        y_tip: float,
        half_x: float,
        z0: float,
        z1: float,
        mat_key: str,
    ) -> None:
        """Pyramidal stone starling hood (分水帽) capping a triangular cutwater prow."""
        v_l = self.bm.verts.new((cx - half_x, y_base, z0))
        v_r = self.bm.verts.new((cx + half_x, y_base, z0))
        v_t = self.bm.verts.new((cx, y_tip, z0))
        v_apex = self.bm.verts.new((cx, y_base, z1))
        m_idx = self.mat_index[mat_key]
        # Winding will be normalized by recalc_face_normals
        for tri in ((v_l, v_r, v_t), (v_l, v_t, v_apex), (v_t, v_r, v_apex), (v_r, v_l, v_apex)):
            f = self.bm.faces.new(tri)
            f.material_index = m_idx

    def add_arch_ring_and_spandrel(
        self,
        x0: float,
        x1: float,
        y_half: float,
        z_spring: float,
        z_crown_intrados: float,
        ring_thick: float,
        segs: int,
        mat_ring: str,
        mat_spandrel: str,
        build_spandrel: bool = True,
    ) -> None:
        """Build a segmental stone arch vault + spandrel walls with relief cutouts."""
        xc = 0.5 * (x0 + x1)
        half_span = 0.5 * (x1 - x0)
        rise = z_crown_intrados - z_spring

        def arch_z(u: float) -> float:
            # Segmental circular-like arch curve: u in [-1, +1]
            return z_spring + rise * math.sqrt(max(0.0, 1.0 - (u * 0.96) ** 2)) / math.sqrt(1.0)

        # Normalize so u=+-1 -> z_spring and u=0 -> z_crown_intrados
        edge_val = math.sqrt(1.0 - 0.96 ** 2)

        def intrados_z(u: float) -> float:
            raw = math.sqrt(max(0.0, 1.0 - (u * 0.96) ** 2))
            norm = (raw - edge_val) / (1.0 - edge_val)
            return z_spring + rise * norm

        for i in range(segs):
            u0 = -1.0 + 2.0 * i / segs
            u1 = -1.0 + 2.0 * (i + 1) / segs
            xa = xc + u0 * half_span
            xb = xc + u1 * half_span
            za_in = intrados_z(u0)
            zb_in = intrados_z(u1)
            za_ex = za_in + ring_thick
            zb_ex = zb_in + ring_thick

            # Stone arch vault segment
            v = [
                self.bm.verts.new((xa, -y_half, za_in)),
                self.bm.verts.new((xb, -y_half, zb_in)),
                self.bm.verts.new((xb, +y_half, zb_in)),
                self.bm.verts.new((xa, +y_half, za_in)),
                self.bm.verts.new((xa, -y_half, za_ex)),
                self.bm.verts.new((xb, -y_half, zb_ex)),
                self.bm.verts.new((xb, +y_half, zb_ex)),
                self.bm.verts.new((xa, +y_half, za_ex)),
            ]
            m_ring = self.mat_index[mat_ring]
            for fi in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)):
                f = self.bm.faces.new([v[k] for k in fi])
                f.material_index = m_ring

            # Outer projecting stone voussoir trim (alternating light/dark)
            if i == segs // 2 or i == segs // 2 - 1:
                v_mat = "white_stone"
                protr = 0.16
            else:
                v_mat = "white_stone" if i % 2 == 0 else "stone"
                protr = 0.08
            for sy in (-1.0, 1.0):
                ya, yb = sorted((sy * (y_half - 0.004), sy * (y_half + protr)))
                vv = [
                    self.bm.verts.new((xa, ya, za_in - 0.04)),
                    self.bm.verts.new((xb, ya, zb_in - 0.04)),
                    self.bm.verts.new((xb, yb, zb_in - 0.04)),
                    self.bm.verts.new((xa, yb, za_in - 0.04)),
                    self.bm.verts.new((xa, ya, za_ex + 0.06)),
                    self.bm.verts.new((xb, ya, zb_ex + 0.06)),
                    self.bm.verts.new((xb, yb, zb_ex + 0.06)),
                    self.bm.verts.new((xa, yb, za_ex + 0.06)),
                ]
                mv = self.mat_index[v_mat]
                for fi in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)):
                    f = self.bm.faces.new([vv[k] for k in fi])
                    f.material_index = mv

            # Spandrel masonry wall between arch extrados and deck soffit
            if build_spandrel:
                za_top = deck_z(xa) - 0.55
                zb_top = deck_z(xb) - 0.55
                # Leave spandrel relief arch openings (拱腹减重小券) in haunch segments i=2 and i=segs-3
                is_relief_hole = (i in (2, segs - 3))
                if za_top > za_ex + 0.05 or zb_top > zb_ex + 0.05:
                    z_a0 = min(za_ex, za_top - 0.02)
                    z_b0 = min(zb_ex, zb_top - 0.02)
                    if is_relief_hole:
                        # Recessed dark spandrel niche + top lintel arch band (creates crisp relief arch!)
                        for sy in (-1.0, 1.0):
                            ya, yb = sorted((sy * (y_half - 0.90), sy * (y_half - 0.32)))
                            self._add_quad_prism(xa, xb, ya, yb, z_a0, za_top, z_b0, zb_top, "dark_stone")
                        # Top spandrel header band + R17b molded white-stone relief archivolt trim
                        self._add_quad_prism(xa, xb, -(y_half - 0.008), +(y_half - 0.008), za_top - 0.45, za_top, zb_top - 0.45, zb_top, mat_spandrel)
                        for sy in (-1.0, 1.0):
                            self.add_box(
                                Vector((0.5 * (xa + xb), sy * (y_half + 0.05), 0.5 * (za_top + zb_top) - 0.48)),
                                Vector((abs(xb - xa) + 0.16, 0.14, 0.16)),
                                "white_stone",
                            )
                    else:
                        self._add_quad_prism(xa, xb, -(y_half - 0.008), +(y_half - 0.008), z_a0, za_top, z_b0, zb_top, mat_spandrel)

        # Riveted Steel Arch Ribs (铆接钢肋拱) + Radial Steel Spandrel Struts (upper spandrel arches ONLY)
        for sy in (-1.0, 1.0):
            if build_spandrel:
                y_rib = sy * (y_half + 0.14)
                prev_pt = None
                for i in range(segs + 1):
                    u = -1.0 + 2.0 * i / segs
                    xp = xc + u * half_span
                    zp = intrados_z(u) + 0.16
                    pt = Vector((xp, y_rib, zp))
                    if prev_pt is not None:
                        rib_w = 0.140 if (i % 2 == 0) else 0.132
                        self.add_beam_3d(prev_pt, pt, rib_w, 0.24, "steel")
                        # R17b: Secondary riveted lower chord rib projecting 0.14m below primary intrados
                        self.add_beam_3d(prev_pt - Vector((0, 0, 0.22)), pt - Vector((0, 0, 0.22)), 0.10, 0.10, "iron")
                    prev_pt = pt
                    # Vertical riveted steel spandrel strut from steel arch rib up to deck cornice
                    if i in (1, 2, 3, segs - 3, segs - 2, segs - 1):
                        z_top = deck_z(xp) - 0.50
                        if z_top - zp > 0.35:
                            self.add_box(Vector((xp, y_rib, 0.5 * (zp + z_top))), Vector((0.14, 0.10, z_top - zp)), "steel")
                            # Gusset collar at rib junction
                            self.add_box(Vector((xp, y_rib, zp + 0.14)), Vector((0.24, 0.16, 0.18)), "iron")

            # Central keystone projecting cap
            z_key = intrados_z(0.0) + ring_thick * 0.5
            self.add_box(Vector((xc, sy * (y_half + 0.18), z_key + 0.08)), Vector((0.68, 0.28, ring_thick + 0.28)), "white_stone")

    def _add_quad_prism(
        self,
        xa: float,
        xb: float,
        y0: float,
        y1: float,
        za0: float,
        za1: float,
        zb0: float,
        zb1: float,
        mat_key: str,
    ) -> None:
        v = [
            self.bm.verts.new((xa, y0, za0)),
            self.bm.verts.new((xb, y0, zb0)),
            self.bm.verts.new((xb, y1, zb0)),
            self.bm.verts.new((xa, y1, za0)),
            self.bm.verts.new((xa, y0, za1)),
            self.bm.verts.new((xb, y0, zb1)),
            self.bm.verts.new((xb, y1, zb1)),
            self.bm.verts.new((xa, y1, za1)),
        ]
        m_idx = self.mat_index[mat_key]
        for fi in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)):
            f = self.bm.faces.new([v[k] for k in fi])
            f.material_index = m_idx

    def finalize(self, collection: bpy.types.Collection) -> bpy.types.Object:
        bmesh.ops.remove_doubles(self.bm, verts=list(self.bm.verts), dist=4e-4)
        bmesh.ops.dissolve_degenerate(self.bm, dist=1e-4, edges=list(self.bm.edges))
        zero_faces = [f for f in self.bm.faces if f.calc_area() < 1e-7]
        if zero_faces:
            bmesh.ops.delete(self.bm, geom=zero_faces, context="FACES")
        loose_edges = [e for e in self.bm.edges if len(e.link_faces) == 0]
        if loose_edges:
            bmesh.ops.delete(self.bm, geom=loose_edges, context="EDGES")
        loose_verts = [v for v in self.bm.verts if len(v.link_faces) == 0]
        if loose_verts:
            bmesh.ops.delete(self.bm, geom=loose_verts, context="VERTS")

        bmesh.ops.recalc_face_normals(self.bm, faces=list(self.bm.faces))

        used_indices = sorted({f.material_index for f in self.bm.faces})
        remap = {old_i: new_i for new_i, old_i in enumerate(used_indices)}
        for f in self.bm.faces:
            f.material_index = remap[f.material_index]
        used_mats = [self.mat_list[i] for i in used_indices]

        uv_layer = self.bm.loops.layers.uv.verify()
        uv_scale = 0.5
        for f in self.bm.faces:
            n = f.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for loop in f.loops:
                co = loop.vert.co
                if az >= ax and az >= ay:
                    u, v = co.x * uv_scale, co.y * uv_scale
                elif ax >= ay:
                    u, v = co.y * uv_scale, co.z * uv_scale
                else:
                    u, v = co.x * uv_scale, co.z * uv_scale
                loop[uv_layer].uv = (u, v)

        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()

        for mat in used_mats:
            mesh.materials.append(mat)
        mesh.validate(verbose=False)

        obj = bpy.data.objects.new(self.name, mesh)
        collection.objects.link(obj)
        return obj


# ============================================================================
# 1. CEREMONIAL DECK, SIDEWALKS, CORNICE & IRON RAINWATER SCUPPERS
# ============================================================================

def build_deck(mb: MeshBuilder) -> None:
    """Dressed granite carriageway (>= 6.4m), central ceremonial runner, sidewalks & iron scuppers."""
    x0, x1 = -0.25, BRIDGE_LEN + 0.25

    # Main structural stone deck slab
    mb.add_curved_deck_strip(x0, x1, -HALF_W, HALF_W, -0.62, 0.0, "stone", segs=22)

    # Central ceremonial granite runner strip (2.30m wide, subtle 2% crown)
    mb.add_curved_deck_strip(x0 + 0.004, x1 - 0.004, -1.15, +1.15, -0.016, +0.020, "dark_stone", segs=22)
    for sy in (-1.0, 1.0):
        ya, yb = sorted((sy * 1.15, sy * 1.38))
        mb.add_curved_deck_strip(x0 + 0.006, x1 - 0.006, ya, yb, -0.012, +0.022, "white_stone", segs=22)

        # Raised granite sidewalk (|Y| = 3.25 .. 5.20, +0.12m above carriageway)
        ys0, ys1 = sorted((sy * (CARRIAGE_HALF_W + 0.242), sy * (HALF_W - 0.004)))
        mb.add_curved_deck_strip(x0 + 0.008, x1 - 0.008, ys0, ys1, -0.036, SIDEWALK_DZ + 0.004, "dark_stone", segs=22)
        # White granite curb stone
        yk0, yk1 = sorted((sy * CARRIAGE_HALF_W, sy * (CARRIAGE_HALF_W + 0.24)))
        mb.add_curved_deck_strip(x0 + 0.010, x1 - 0.010, yk0, yk1, -0.008, SIDEWALK_DZ + 0.015, "white_stone", segs=22)

        # Projecting classical stone cornice fascia + riveted steel drip trim along outer deck edge
        yc0, yc1 = sorted((sy * HALF_W, sy * (HALF_W + 0.34)))
        mb.add_curved_deck_strip(x0 + 0.005, x1 - 0.005, yc0, yc1, -0.44, -0.14, "white_stone", segs=22)
        ys_c0, ys_c1 = sorted((sy * (HALF_W + 0.004), sy * (HALF_W + 0.336)))
        mb.add_curved_deck_strip(x0 + 0.009, x1 - 0.009, ys_c0, ys_c1, -0.58, -0.444, "dark_stone", segs=22)

        # Transverse granite paving score bands every 4.0m (emit once, not per side)
        if sy < 0.0:
            for ix in range(1, 13):
                xp = ix * 4.0
                zp = deck_z(xp)
                mb.add_box(Vector((xp, 0.0, zp + 0.008)), Vector((0.14, 6.45, 0.014)), "dark_stone")

        # Cast-iron rainwater scuppers & outer gargoyle spouts every 4.0m
        for ix in range(1, 13):
            xp = ix * 4.0
            zp = deck_z(xp)
            mb.add_box(Vector((xp, sy * (CARRIAGE_HALF_W - 0.10), zp + 0.005)), Vector((0.32, 0.16, 0.018)), "iron")
            mb.add_beam_3d(
                Vector((xp, sy * (HALF_W + 0.15), zp - 0.34)),
                Vector((xp, sy * (HALF_W + 0.62), zp - 0.44)),
                0.08, 0.07, "steel",
            )


# ============================================================================
# 2. DEEP-GORGE SUBSTRUCTURE (PIERS TO Z=-34m / WORLD Y=-16m) & 3 ARCHES
# ============================================================================

def build_arches_piers_and_abutments(mb: MeshBuilder) -> None:
    """3 segmental stone-and-riveted-iron arches, battered piers with cutwaters to Z=-34m & abutments."""
    arch_y_half = HALF_W - 0.18

    # 1. Three majestic segmental stone-and-riveted-iron spandrel arches (12.0m clear each)
    for (ax0, ax1) in ARCH_SPANS:
        xm = 0.5 * (ax0 + ax1)
        z_crown_in = deck_z(xm) - 0.62 - 0.85  # Main arch crown thickness = 0.85m
        z_spring = z_crown_in - 4.10
        mb.add_arch_ring_and_spandrel(
            ax0, ax1, arch_y_half, z_spring, z_crown_in,
            ring_thick=0.85, segs=12, mat_ring="stone", mat_spandrel="stone", build_spandrel=True,
        )

    # 2. Monumental Battered Ashlar Piers (extending down to Z = -34.0m -> world Y = -16.0m!)
    for pcx in PIER_CENTERS:
        z_top = deck_z(pcx) - 0.55
        z_spring = deck_z(pcx) - 5.55
        z_bot = PIER_BOTTOM_Z  # -34.0m

        # Upper pier cap & banded rusticated shaft down to Z = -34.0m in 6 stepped courses
        course_zs = [z_top, z_spring, -10.0, -16.5, -23.0, -29.0, z_bot]
        for ci in range(len(course_zs) - 1):
            za = course_zs[ci + 1]
            zb = course_zs[ci]
            t_depth = (z_top - 0.5 * (za + zb)) / (z_top - z_bot)
            w_x = PIER_TOP_W + (PIER_BOT_W - PIER_TOP_W) * t_depth
            w_y = (arch_y_half * 2.0) + 1.80 * t_depth
            if za < -20.0:
                mat_k = "dark_stone"
            else:
                mat_k = "stone" if ci % 2 == 0 else "dark_stone"

            # Main rectangular pier shaft + pointed triangular cutwater prows (分水尖) on +/-Y
            hx = 0.5 * w_x
            hy = 0.5 * w_y
            prow_ext = 1.65 + 0.45 * t_depth
            hex_pts = [
                (pcx - hx, -hy),
                (pcx, -(hy + prow_ext)),
                (pcx + hx, -hy),
                (pcx + hx, +hy),
                (pcx, +(hy + prow_ext)),
                (pcx - hx, +hy),
            ]
            mb.add_polygon_prism_z(hex_pts, za, zb, mat_k)

            # Projecting hexagonal stone stringcourse belt ledge wrapping shaft & cutwaters at tier transitions
            if ci in (1, 2, 3, 4):
                belt_pad = 0.24
                hx_b = hx + belt_pad
                hy_b = hy + belt_pad
                prow_b = prow_ext + belt_pad * 1.15
                belt_hex = [
                    (pcx - hx_b, -hy_b),
                    (pcx, -(hy_b + prow_b)),
                    (pcx + hx_b, -hy_b),
                    (pcx + hx_b, +hy_b),
                    (pcx, +(hy_b + prow_b)),
                    (pcx - hx_b, +hy_b),
                ]
                mb.add_polygon_prism_z(belt_hex, zb - 0.18, zb + 0.22, "white_stone")
                # Subtle lower shadow bed moulding under stringcourse ledge
                hx_u = hx + belt_pad * 0.55
                hy_u = hy + belt_pad * 0.55
                prow_u = prow_ext + belt_pad * 0.65
                under_hex = [
                    (pcx - hx_u, -hy_u),
                    (pcx, -(hy_u + prow_u)),
                    (pcx + hx_u, -hy_u),
                    (pcx + hx_u, +hy_u),
                    (pcx, +(hy_u + prow_u)),
                    (pcx - hx_u, +hy_u),
                ]
                mb.add_polygon_prism_z(under_hex, zb - 0.34, zb - 0.18, "dark_stone")

        # Pyramidal stone starling hoods (分水帽) capping the cutwaters below arch springing
        hx_s = 0.5 * (PIER_TOP_W + 0.35)
        hy_s = arch_y_half + 0.25
        for sy in (-1.0, 1.0):
            mb.add_cutwater_cap(pcx, sy * hy_s, sy * (hy_s + 1.80), hx_s, z_spring - 0.15, z_spring + 1.35, "white_stone")

        # Classical pilaster buttress rising from cutwater hood to deck cornice
        for sy in (-1.0, 1.0):
            mb.add_box(
                Vector((pcx, sy * (HALF_W + 0.08), 0.5 * (z_spring + 1.20 + z_top))),
                Vector((1.40, 0.48, z_top - (z_spring + 1.20))),
                "white_stone",
            )

    # 3. Lower Masonry Tie-Arch (下层连系拱) bracing Pier 1 & Pier 2 at Z = -24.0m (world Y = -6.0m)
    mb.add_arch_ring_and_spandrel(
        PIER_CENTERS[0] + 2.10,
        PIER_CENTERS[1] - 2.10,
        y_half=arch_y_half * 0.65,
        z_spring=-26.5,
        z_crown_intrados=-24.0,
        ring_thick=0.95,
        segs=8,
        mat_ring="dark_stone",
        mat_spandrel="dark_stone",
        build_spandrel=False,
    )

    # 4. 5.30m Gravity Abutments + 28-deg Flared Wing Walls (八字翼墙) extending to Z = -34.0m
    abutments = [
        ("west", -0.80, 4.50, deck_z(0.0), -1.0),
        ("east", 47.50, 52.80, deck_z(BRIDGE_LEN), +1.0),
    ]
    for side, xa, xb, z_ref, x_dir in abutments:
        xc = 0.5 * (xa + xb)
        w_x = xb - xa  # Exact 5.30m
        z_top = z_ref - 0.55
        # Upper ashlar abutment block
        mb.add_box(Vector((xc, 0.0, 0.5 * (z_top - 18.0))), Vector((w_x, HALF_W * 2.0 + 0.5, z_top + 18.0)), "stone")
        # Lower mist-dampened widened footing down to Z = -34.0m
        mb.add_box(Vector((xc, 0.0, 0.5 * (-18.0 + PIER_BOTTOM_Z))), Vector((w_x + 1.2, HALF_W * 2.0 + 1.8, 18.0 - abs(PIER_BOTTOM_Z) * -1.0 if False else abs(PIER_BOTTOM_Z) - 18.0)), "dark_stone")
        # Projecting stone stringcourse belt courses at upper springline & lower granite-to-limestone transition
        mb.add_box(Vector((xc, 0.0, z_top - 4.80)), Vector((w_x + 0.42, HALF_W * 2.0 + 0.96, 0.42)), "white_stone")
        mb.add_box(Vector((xc, 0.0, -18.0)), Vector((w_x + 1.48, HALF_W * 2.0 + 2.08, 0.44)), "white_stone")
        mb.add_box(Vector((xc, 0.0, -18.30)), Vector((w_x + 1.32, HALF_W * 2.0 + 1.92, 0.18)), "dark_stone")

        # 28-deg flared stone wing walls (八字翼墙) grounded solidly into stepped masonry footings down to Z = -34.0m
        wing_ang = math.radians(28.0)
        wing_h_upper = z_top - (-18.0)
        wing_h_lower = -18.0 - PIER_BOTTOM_Z
        for sy in (-1.0, 1.0):
            wing_xy = Vector((xc + x_dir * 3.4, sy * (HALF_W + 1.30), 0.0))
            rot_w = Matrix.Rotation(sy * x_dir * wing_ang, 4, "Z")
            # Upper ashlar wing wall shaft (z_top -> -18.0m)
            mb.add_box(
                Vector((wing_xy.x, wing_xy.y, 0.5 * (z_top + (-18.0)))),
                Vector((4.8, 1.05, wing_h_upper)),
                "dark_stone",
                rot_matrix=rot_w,
            )
            # Top stone coping cap & mid-height stringcourse belt
            mb.add_box(
                Vector((wing_xy.x, wing_xy.y, z_top + 0.10)),
                Vector((5.0, 1.24, 0.24)),
                "white_stone",
                rot_matrix=rot_w,
            )
            mb.add_box(
                Vector((wing_xy.x, wing_xy.y, z_top - 4.80)),
                Vector((5.0, 1.28, 0.40)),
                "white_stone",
                rot_matrix=rot_w,
            )
            # Projecting stringcourse ledge at -18.0m transition
            mb.add_box(
                Vector((wing_xy.x, wing_xy.y, -18.0)),
                Vector((5.25, 1.56, 0.42)),
                "white_stone",
                rot_matrix=rot_w,
            )
            # Lower mist-dampened widened gravity masonry footing (-18.0m -> -34.0m)
            mb.add_box(
                Vector((wing_xy.x, wing_xy.y, 0.5 * (-18.0 + PIER_BOTTOM_Z))),
                Vector((5.20, 1.48, wing_h_lower)),
                "dark_stone",
                rot_matrix=rot_w,
            )


# ============================================================================
# 3. CLASSICAL STONE BALUSTRADES, COPPER ENTRANCE PYLONS & TWIN-GLOBE LAMP PIERS
# ============================================================================

def add_twin_globe_lamp(mb: MeshBuilder, x: float, y: float, z_base: float) -> None:
    """1900s 华表式铸铁双球宫灯 (obelisk/urn stone pier + cast-iron twin-globe #FFDA93 lamp)."""
    # Carved stone obelisk pedestal pier
    mb.add_box(Vector((x, y, z_base + 0.58)), Vector((0.76, 0.76, 1.16)), "stone")
    mb.add_box(Vector((x, y, z_base + 1.20)), Vector((0.88, 0.88, 0.12)), "white_stone")
    # Cast-iron urn base & fluted column
    mb.add_frustum((x, y), z_base + 1.256, z_base + 1.624, 0.24, 0.24, 0.14, 0.14, 6, "iron")
    mb.add_frustum((x, y), z_base + 1.620, z_base + 3.45, 0.11, 0.11, 0.075, 0.075, 6, "iron")
    # R17b: 3-globe Meiji candelabra central elevated globe + brass crown spire
    mb.add_frustum((x, y), z_base + 3.38, z_base + 3.52, 0.11, 0.11, 0.12, 0.12, 6, "brass")
    mb.add_sphere(Vector((x, y, z_base + 3.74)), 0.22, "lantern", u_segs=8, v_segs=5)
    mb.add_frustum((x, y), z_base + 3.94, z_base + 4.18, 0.09, 0.09, 0.012, 0.012, 6, "brass")
    # Crossarm parallel to bridge X holding twin glowing globes (#FFDA93)
    mb.add_box(Vector((x, y, z_base + 3.28)), Vector((1.06, 0.065, 0.065)), "iron")
    for dx in (-0.48, +0.48):
        # Brass cup & emissive glass globe
        mb.add_frustum((x + dx, y), z_base + 3.31, z_base + 3.39, 0.075, 0.075, 0.11, 0.11, 6, "brass")
        mb.add_sphere(Vector((x + dx, y, z_base + 3.58)), 0.20, "lantern", u_segs=8, v_segs=5)
        mb.add_frustum((x + dx, y), z_base + 3.76, z_base + 3.84, 0.08, 0.08, 0.015, 0.015, 6, "brass")


def build_balustrades_and_pylons(mb: MeshBuilder) -> None:
    """Classical stone balustrades (gap <= 0.16m), copper-capped entrance pylons & lamp piers."""
    # Rhythmically spaced lamp pier stations along the 52m span (at arch crowns & main piers)
    lamp_xs = [10.50, 18.25, 26.00, 33.75, 41.50]
    pylon_xs = [0.60, BRIDGE_LEN - 0.60]

    # 1. Copper-capped monumental entrance pylons at both bridgeheads (4 total)
    for xp in pylon_xs:
        zp = deck_z(xp) + SIDEWALK_DZ
        for sy in (-1.0, 1.0):
            yp = sy * BALUSTRADE_Y
            # Plinth, shaft & cornice
            mb.add_box(Vector((xp, yp, zp + 0.35)), Vector((1.38, 1.38, 0.70)), "dark_stone")
            mb.add_box(Vector((xp, yp, zp + 1.85)), Vector((1.12, 1.12, 2.30)), "stone")
            mb.add_box(Vector((xp, yp, zp + 3.12)), Vector((1.32, 1.32, 0.24)), "white_stone")
            # Brass decorative relief plaque on inner face
            mb.add_box(Vector((xp, yp - sy * 0.57, zp + 1.95)), Vector((0.56, 0.05, 0.86)), "brass")
            # Oxidized teal-copper pyramidal roof cap + glowing lantern cupola + brass finial
            mb.add_frustum((xp, yp), zp + 3.24, zp + 3.68, 0.38, 0.38, 0.38, 0.38, 4, "lantern", angle_offset=math.pi / 4.0)
            mb.add_frustum((xp, yp), zp + 3.676, zp + 4.484, 0.88, 0.88, 0.12, 0.12, 4, "iron", angle_offset=math.pi / 4.0)
            mb.add_frustum((xp, yp), zp + 4.480, zp + 4.92, 0.09, 0.09, 0.015, 0.015, 4, "brass", angle_offset=math.pi / 4.0)

    # 2. 5 pairs of 3-globe Meiji cast-iron candelabra lamp piers (10 total)
    for xl in lamp_xs:
        zl = deck_z(xl) + SIDEWALK_DZ
        for sy in (-1.0, 1.0):
            add_twin_globe_lamp(mb, xl, sy * BALUSTRADE_Y, zl)

    # R17b: Cast-iron roadway curb bollards along bridgehead approaches at |y| = 3.55m
    for xb_bol in (2.2, 6.4, 45.6, 49.8):
        zb_bol = deck_z(xb_bol) + SIDEWALK_DZ
        for sy in (-1.0, 1.0):
            yb_bol = sy * 3.55
            mb.add_frustum((xb_bol, yb_bol), zb_bol, zb_bol + 0.16, 0.13, 0.13, 0.11, 0.11, 6, "iron")
            mb.add_frustum((xb_bol, yb_bol), zb_bol + 0.16, zb_bol + 0.72, 0.095, 0.095, 0.070, 0.070, 6, "iron")
            mb.add_frustum((xb_bol, yb_bol), zb_bol + 0.72, zb_bol + 0.80, 0.085, 0.085, 0.030, 0.030, 6, "brass")

    # 3. Continuous classical stone balustrades between stations (spacing 0.34m, clear gap <= 0.16m)
    stations = [pylon_xs[0] + 0.68] + lamp_xs + [pylon_xs[1] - 0.68]
    for sy in (-1.0, 1.0):
        yb = sy * BALUSTRADE_Y
        for i in range(len(stations) - 1):
            xa = stations[i] + (0.40 if i > 0 else 0.0)
            xb = stations[i + 1] - (0.40 if i + 1 < len(stations) - 1 else 0.0)
            if xb - xa < 0.5:
                continue
            # Continuous plinth & moulded coping rail (top at +1.12m above sidewalk)
            mb.add_curved_deck_strip(xa, xb, yb - 0.22, yb + 0.22, SIDEWALK_DZ, SIDEWALK_DZ + 0.24, "dark_stone", segs=4)
            mb.add_curved_deck_strip(xa, xb, yb - 0.25, yb + 0.25, SIDEWALK_DZ + 0.96, SIDEWALK_DZ + 1.12, "white_stone", segs=4)

            # Turned stone balusters @ 0.34m pitch (width 0.18m -> clear gap 0.16m <= 0.16m!)
            span = xb - xa
            n_bal = max(2, int(round(span / 0.34)))
            pitch = span / (n_bal + 1)
            for ib in range(1, n_bal + 1):
                xbal = xa + ib * pitch
                zbal = deck_z(xbal) + SIDEWALK_DZ
                ang_b = math.pi / 4.0 + (ib % 3) * 0.14
                # Classical vase-profile baluster (2-part tapered frustum, 4-sided rotated 45 deg)
                mb.add_frustum((xbal, yb), zbal + 0.24, zbal + 0.58, 0.075, 0.075, 0.115, 0.115, 4, "stone", angle_offset=ang_b, cap_bot=False, cap_top=False)
                mb.add_frustum((xbal, yb), zbal + 0.58, zbal + 0.96, 0.115, 0.115, 0.072, 0.072, 4, "stone", angle_offset=ang_b, cap_bot=False, cap_top=False)


# ============================================================================
# 4. GODOT COLLISION MESHES (-colonly)
# ============================================================================

def build_colliders(
    col: bpy.types.Collection,
    mat_list: list[bpy.types.Material],
    mat_names: list[str],
) -> list[bpy.types.Object]:
    """Smooth continuous sloped deck (+2.0m over 52.0m) + continuous 1.20m balustrade colliders."""
    col_objs: list[bpy.types.Object] = []

    # 1. Smooth continuous walkable deck ramp
    mb_deck = MeshBuilder("CeremonialBridge_Deck-colonly", mat_list, mat_names)
    mb_deck.add_curved_deck_strip(-0.25, BRIDGE_LEN + 0.25, -WALK_HALF_W, WALK_HALF_W, -0.60, 0.0, "collider", segs=24)
    col_objs.append(mb_deck.finalize(col))

    # 2. Continuous 1.20m stone balustrade guardrails on both sides
    mb_rails = MeshBuilder("CeremonialBridge_Balustrades-colonly", mat_list, mat_names)
    for sy in (-1.0, 1.0):
        ya, yb = sorted((sy * WALK_HALF_W, sy * (HALF_W + 0.10)))
        mb_rails.add_curved_deck_strip(0.0, BRIDGE_LEN, ya, yb, 0.0, SIDEWALK_DZ + 1.20, "collider", segs=16)
    col_objs.append(mb_rails.finalize(col))

    return col_objs


# ============================================================================
# MAIN & VERIFICATION AUDIT
# ============================================================================

def count_tris(mesh: bpy.types.Mesh) -> int:
    return sum(max(0, len(p.vertices) - 2) for p in mesh.polygons)


def main() -> None:
    clear_scene()
    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)

    # Verify endpoint elevation & slope
    z_w = deck_z(0.0)
    z_e = deck_z(BRIDGE_LEN)
    assert abs(z_w - 0.0) < 1e-6, f"West Z mismatch: {z_w}"
    assert abs(z_e - 2.0) < 1e-6, f"East Z mismatch: {z_e}"

    mats = create_materials()
    mat_names = list(mats.keys())
    mat_list = [mats[k] for k in mat_names]
    col = bpy.context.scene.collection

    mb_arch = MeshBuilder("CeremonialBridge_Architecture", mat_list, mat_names)
    build_deck(mb_arch)
    build_arches_piers_and_abutments(mb_arch)
    build_balustrades_and_pylons(mb_arch)

    obj_arch = mb_arch.finalize(col)
    col_objs = build_colliders(col, mat_list, mat_names)
    all_objs = [obj_arch] + col_objs

    used_mats = {m for o in all_objs for m in o.data.materials if m is not None}
    for m in list(bpy.data.materials):
        if m not in used_mats:
            bpy.data.materials.remove(m)

    vis_verts = len(obj_arch.data.vertices)
    vis_tris = count_tris(obj_arch.data)
    col_tris = sum(count_tris(o.data) for o in col_objs)

    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))
    for obj in all_objs:
        obj.location = (0.0, 0.0, 0.0)
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
    for v in obj_arch.data.vertices:
        for i in range(3):
            min_co[i] = min(min_co[i], v.co[i])
            max_co[i] = max(max_co[i], v.co[i])

    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    file_size = os.path.getsize(OUTPUT_PATH)
    size_mb = file_size / (1024.0 * 1024.0)
    world_pier_min_y = WORLD_ORIGIN_Y + min_co.z

    print("=== CeremonialBridge.glb (S9 Historical Upgrade) Summary ===")
    print(f"Output:                {OUTPUT_PATH}")
    print(f"File Size:             {file_size} bytes ({file_size / 1024.0:.1f} KB / {size_mb:.3f} MB) [limit < 1.800 MB]")
    print(f"Visual Triangles:      {vis_tris} | Collider Triangles: {col_tris} | Total Triangles: {vis_tris + col_tris}")
    print(f"Visual Vertices:       {vis_verts} | Unique Materials: {len(used_mats)} [limit <= 12]")
    print(f"Deck Z Verify:         X=0.0 -> Z={z_w:.4f}m (World Y=18.0) | X=52.0 -> Z={z_e:.4f}m (World Y=20.0)")
    print(f"Clear Carriageway:     {CARRIAGE_HALF_W * 2.0:.2f}m (>= 6.40m) | Clear Walkable: {WALK_HALF_W * 2.0:.2f}m")
    print(f"Pier Bottom Local Z:   {min_co.z:.2f}m -> World Y: {world_pier_min_y:.2f}m [limit <= -14.00m]")
    print(f"Nodes ({len(all_objs)}):           {', '.join(o.name for o in all_objs)}")
    print(
        f"BBox Blender:          X[{min_co.x:.2f}, {max_co.x:.2f}] "
        f"Y[{min_co.y:.2f}, {max_co.y:.2f}] Z[{min_co.z:.2f}, {max_co.z:.2f}]"
    )
    print(
        f"BBox Godot YUP:        X[{min_co.x:.2f}, {max_co.x:.2f}] "
        f"Y[{min_co.z:.2f}, {max_co.z:.2f}] Z[{-max_co.y:.2f}, {-min_co.y:.2f}]"
    )

    assert size_mb < 1.8, f"GLB exceeds 1.8 MB: {size_mb:.3f} MB"
    assert len(used_mats) <= 12, f"Materials {len(used_mats)} > 12"
    assert world_pier_min_y <= -14.0, f"Pier bottom world Y {world_pier_min_y:.2f}m > -14.0m"
    print("ALL VERIFICATION ASSERTIONS PASSED.")


if __name__ == "__main__":
    main()
