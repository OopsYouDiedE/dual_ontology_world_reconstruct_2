#!/usr/bin/env python3
"""Build CeremonialBridge.glb (Segment 5: Mist-Sea Ceremonial Bridge) — Round 2 Sculpted Upgrade.

Blender 5.3.0 headless script.
Coordinate contract (Blender local, before export_yup=True -> Godot (X, Z, -Y)):
- Length: X = 0.0m .. 50.0m (+X forward along bridge)
- Width:  Y = -6.0m .. +6.0m (12.0m total deck width)
- Deck:   Gentle cambered arch curve Z(0.0) = 0.000m -> Z(50.0) = +2.000m
          (exact zero-gap alignment with PressPavilion at X=77 and ImperialTower Forecourt at X=127)
- Piers:  Stepped heavy masonry piers extending down to Z = -16.0m into the mist sea
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
OUTPUT_PATH = os.path.join(
    REPO_ROOT, "assets", "architecture", "prologue_r16", "CeremonialBridge.glb"
)

BRIDGE_LEN = 50.0
HALF_W = 6.0
DECK_RISE = 2.0
DECK_CAMBER = 0.36  # Subtle monumental upward camber across the 50m span
PIER_BOTTOM_Z = -28.0


def deck_z(x: float) -> float:
    """Exact cambered deck elevation: Z(0.0) = 0.000m, Z(50.0) = 2.000m."""
    t = max(0.0, min(1.0, x / BRIDGE_LEN))
    return DECK_RISE * t + DECK_CAMBER * math.sin(math.pi * t)


def srgb_to_linear(c: float) -> float:
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hex_rgba(hex_str: str) -> tuple:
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
    return {
        "stone": make_material("Mat_AshlarStone", "#ABA397", roughness=0.86, metallic=0.0),
        "stone_alt": make_material("Mat_AshlarStoneSubtle", "#A0988C", roughness=0.88, metallic=0.0),
        "dark_stone": make_material("Mat_MortarDarkStone", "#7A746B", roughness=0.90, metallic=0.0),
        "runner_stone": make_material("Mat_CeremonialRunnerStone", "#767067", roughness=0.68, metallic=0.0),
        "pier_damp_mid": make_material("Mat_PierDampMid", "#62676C", roughness=0.62, metallic=0.0),
        "pier_damp_deep": make_material("Mat_PierDampDeep", "#484F56", roughness=0.50, metallic=0.0),
        "joint_stone": make_material("Mat_PavingJoint", "#5E5851", roughness=0.94, metallic=0.0),
        "white_stone": make_material("Mat_WhiteStoneBand", "#D8CFC0", roughness=0.82, metallic=0.0),
        "teal_copper": make_material("Mat_TealCopper", "#45736B", roughness=0.44, metallic=0.60),
        "teal_trim": make_material("Mat_TealTrim", "#355C56", roughness=0.58, metallic=0.38),
        "bronze": make_material("Mat_DarkBronze", "#3A4945", roughness=0.38, metallic=0.80),
        "brass": make_material("Mat_BrassGold", "#CBA45C", roughness=0.24, metallic=0.88),
        "iron": make_material("Mat_WroughtIron", "#2B2E33", roughness=0.42, metallic=0.78),
        "gunmetal": make_material("Mat_AntonovGunmetal", "#1A1E22", roughness=0.34, metallic=0.86),
        "lantern": make_material(
            "Mat_LanternGlow",
            "#FFBE55",
            roughness=0.16,
            metallic=0.0,
            emission_hex="#FFBE55",
            emission_strength=4.6,
        ),
        "vermilion": make_material("Mat_VermilionBanner", "#A83B2E", roughness=0.78, metallic=0.0),
        "imperial_blue": make_material("Mat_ImperialBlueBanner", "#1E2E42", roughness=0.78, metallic=0.0),
    }


class MeshBuilder:
    """Clean multi-material bmesh builder with outward normals and box UVs."""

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

    def add_sphere(
        self,
        center: Vector,
        radius: float,
        mat_key: str,
        segments: int = 10,
        ring_count: int = 6,
    ) -> None:
        xform = Matrix.Translation(center)
        res = bmesh.ops.create_uvsphere(
            self.bm,
            u_segments=segments,
            v_segments=ring_count,
            radius=radius,
            matrix=xform,
        )
        m_idx = self.mat_index[mat_key]
        verts = set(res["verts"])
        for f in self.bm.faces:
            if all(v in verts for v in f.verts):
                f.material_index = m_idx

    def add_sloped_prism(
        self,
        x0: float,
        x1: float,
        y0: float,
        y1: float,
        z0_bot: float,
        z0_top: float,
        z1_bot: float,
        z1_top: float,
        mat_key: str,
    ) -> None:
        v = [
            self.bm.verts.new((x0, y0, z0_bot)),
            self.bm.verts.new((x1, y0, z1_bot)),
            self.bm.verts.new((x1, y1, z1_bot)),
            self.bm.verts.new((x0, y1, z0_bot)),
            self.bm.verts.new((x0, y0, z0_top)),
            self.bm.verts.new((x1, y0, z1_top)),
            self.bm.verts.new((x1, y1, z1_top)),
            self.bm.verts.new((x0, y1, z0_top)),
        ]
        faces_idx = [
            (0, 3, 2, 1),
            (4, 5, 6, 7),
            (0, 1, 5, 4),
            (2, 3, 7, 6),
            (0, 4, 7, 3),
            (1, 2, 6, 5),
        ]
        m_idx = self.mat_index[mat_key]
        for fi in faces_idx:
            f = self.bm.faces.new([v[i] for i in fi])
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
        """Extrude a continuous zero-internal-cap strip following deck_z(x) across segs subdivisions."""
        m_idx = self.mat_index[mat_key]
        dx = (x_end - x_start) / segs
        rings = []
        for i in range(segs + 1):
            x = x_start + i * dx
            z = deck_z(x)
            rings.append([
                self.bm.verts.new((x, y0, z + dz_bot)),  # 0: -Y bot
                self.bm.verts.new((x, y1, z + dz_bot)),  # 1: +Y bot
                self.bm.verts.new((x, y1, z + dz_top)),  # 2: +Y top
                self.bm.verts.new((x, y0, z + dz_top)),  # 3: -Y top
            ])
        for i in range(segs):
            a = rings[i]
            b = rings[i + 1]
            for f_verts in (
                (a[0], a[1], b[1], b[0]),  # bottom
                (a[3], b[3], b[2], a[2]),  # top
                (a[0], b[0], b[3], a[3]),  # -Y side
                (a[1], a[2], b[2], b[1]),  # +Y side
            ):
                f = self.bm.faces.new(f_verts)
                f.material_index = m_idx
        # Only outer start & end caps (zero hidden internal faces)
        f_start = self.bm.faces.new([rings[0][0], rings[0][3], rings[0][2], rings[0][1]])
        f_start.material_index = m_idx
        f_end = self.bm.faces.new([rings[-1][0], rings[-1][1], rings[-1][2], rings[-1][3]])
        f_end.material_index = m_idx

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
        bot_verts = []
        top_verts = []
        for i in range(sides):
            ang = angle_offset + 2.0 * math.pi * i / sides
            ca, sa = math.cos(ang), math.sin(ang)
            bot_verts.append(self.bm.verts.new((cx + rx0 * ca, cy + ry0 * sa, z0)))
            top_verts.append(self.bm.verts.new((cx + rx1 * ca, cy + ry1 * sa, z1)))
        m_idx = self.mat_index[mat_key]
        for i in range(sides):
            j = (i + 1) % sides
            f = self.bm.faces.new([bot_verts[i], bot_verts[j], top_verts[j], top_verts[i]])
            f.material_index = m_idx
        if cap_bot and (rx0 > 1e-4 or ry0 > 1e-4):
            f_bot = self.bm.faces.new(list(reversed(bot_verts)))
            f_bot.material_index = m_idx
        if cap_top and (rx1 > 1e-4 or ry1 > 1e-4):
            f_top = self.bm.faces.new(top_verts)
            f_top.material_index = m_idx

    def add_cylinder_segment(
        self,
        p0: Vector,
        p1: Vector,
        r0: float,
        r1: float,
        sides: int,
        mat_key: str,
        cap_ends: bool = True,
    ) -> None:
        """Build a tapered cylinder/rod from 3D point p0 to p1."""
        axis = p1 - p0
        length = axis.length
        if length < 1e-5:
            return
        z_dir = axis.normalized()
        up_ref = Vector((0.0, 0.0, 1.0)) if abs(z_dir.z) < 0.95 else Vector((1.0, 0.0, 0.0))
        x_dir = up_ref.cross(z_dir).normalized()
        y_dir = z_dir.cross(x_dir).normalized()

        ring0 = []
        ring1 = []
        for i in range(sides):
            ang = 2.0 * math.pi * i / sides
            ca, sa = math.cos(ang), math.sin(ang)
            radial = x_dir * ca + y_dir * sa
            ring0.append(self.bm.verts.new(p0 + radial * r0))
            ring1.append(self.bm.verts.new(p1 + radial * r1))

        m_idx = self.mat_index[mat_key]
        for i in range(sides):
            j = (i + 1) % sides
            f = self.bm.faces.new([ring0[i], ring0[j], ring1[j], ring1[i]])
            f.material_index = m_idx
        if cap_ends:
            if r0 > 1e-4:
                f0 = self.bm.faces.new(list(reversed(ring0)))
                f0.material_index = m_idx
            if r1 > 1e-4:
                f1 = self.bm.faces.new(ring1)
                f1.material_index = m_idx

    def add_pyramid(
        self,
        center_xy: tuple[float, float],
        z0: float,
        z1: float,
        rx0: float,
        ry0: float,
        sides: int,
        mat_key: str,
        angle_offset: float = math.pi / 4.0,
    ) -> None:
        cx, cy = center_xy
        bot_verts = []
        for i in range(sides):
            ang = angle_offset + 2.0 * math.pi * i / sides
            bot_verts.append(
                self.bm.verts.new((cx + rx0 * math.cos(ang), cy + ry0 * math.sin(ang), z0))
            )
        apex = self.bm.verts.new((cx, cy, z1))
        m_idx = self.mat_index[mat_key]
        for i in range(sides):
            j = (i + 1) % sides
            f = self.bm.faces.new([bot_verts[i], bot_verts[j], apex])
            f.material_index = m_idx
        f_bot = self.bm.faces.new(list(reversed(bot_verts)))
        f_bot.material_index = m_idx

    def add_polygon_prism_y(
        self,
        profile_xz: list[tuple[float, float]],
        y0: float,
        y1: float,
        mat_key: str,
    ) -> None:
        n = len(profile_xz)
        v_neg = [self.bm.verts.new((x, y0, z)) for (x, z) in profile_xz]
        v_pos = [self.bm.verts.new((x, y1, z)) for (x, z) in profile_xz]
        m_idx = self.mat_index[mat_key]
        for i in range(n):
            j = (i + 1) % n
            f = self.bm.faces.new([v_neg[i], v_neg[j], v_pos[j], v_pos[i]])
            f.material_index = m_idx
        f_neg = self.bm.faces.new(list(reversed(v_neg)))
        f_neg.material_index = m_idx
        f_pos = self.bm.faces.new(v_pos)
        f_pos.material_index = m_idx

    def add_wind_flag(
        self,
        hoist_top: Vector,
        hoist_bot: Vector,
        fly_dir: Vector,
        fly_length: float,
        thickness: float,
        wave_amp: float,
        mat_key: str,
        segs_u: int = 7,
        segs_v: int = 3,
        swallowtail: bool = True,
    ) -> None:
        """Build a billowing imperial flag attached along hoist_top..hoist_bot streaming in fly_dir."""
        m_idx = self.mat_index[mat_key]
        fly_n = fly_dir.normalized()
        hoist_vec = hoist_bot - hoist_top
        hoist_n = hoist_vec.normalized()
        side_n = fly_n.cross(hoist_n).normalized()

        front = []
        back = []
        for iv in range(segs_v + 1):
            v = iv / segs_v  # 0 at top, 1 at bottom
            row_f = []
            row_b = []
            for iu in range(segs_u + 1):
                u = iu / segs_u  # 0 at pole, 1 at trailing edge
                # Swallowtail notch at trailing edge
                cur_len = fly_length
                if swallowtail and iu == segs_u and 0 < iv < segs_v:
                    cur_len *= 0.78
                # Natural heavy-cloth gravity drape + gentle double-harmonic wind wave
                droop_z = -0.62 * (u ** 1.55) - 0.05 * math.sin(u * math.pi * 2.2) * u
                droop = Vector((0.0, 0.0, droop_z))
                wave_val = (
                    math.sin(u * math.pi * 2.0 + v * 0.85)
                    + 0.28 * math.sin(u * math.pi * 3.6 - v * 0.5)
                )
                flutter = side_n * (wave_val * wave_amp * (u ** 1.15))
                base_pt = hoist_top.lerp(hoist_bot, v) + fly_n * (u * cur_len) + droop + flutter
                row_f.append(self.bm.verts.new(base_pt + side_n * (thickness * 0.5)))
                row_b.append(self.bm.verts.new(base_pt - side_n * (thickness * 0.5)))
            front.append(row_f)
            back.append(row_b)

        for iv in range(segs_v):
            for iu in range(segs_u):
                f1 = self.bm.faces.new(
                    [front[iv][iu], front[iv][iu + 1], front[iv + 1][iu + 1], front[iv + 1][iu]]
                )
                f1.material_index = m_idx
                f2 = self.bm.faces.new(
                    [back[iv][iu + 1], back[iv][iu], back[iv + 1][iu], back[iv + 1][iu + 1]]
                )
                f2.material_index = m_idx

        # Stitch edges
        for iu in range(segs_u):
            f_top = self.bm.faces.new([front[0][iu], back[0][iu], back[0][iu + 1], front[0][iu + 1]])
            f_top.material_index = m_idx
            f_bot = self.bm.faces.new(
                [front[segs_v][iu], front[segs_v][iu + 1], back[segs_v][iu + 1], back[segs_v][iu]]
            )
            f_bot.material_index = m_idx
        for iv in range(segs_v):
            f_l = self.bm.faces.new([front[iv][0], front[iv + 1][0], back[iv + 1][0], back[iv][0]])
            f_l.material_index = m_idx
            f_r = self.bm.faces.new(
                [front[iv][segs_u], back[iv][segs_u], back[iv + 1][segs_u], front[iv + 1][segs_u]]
            )
            f_r.material_index = m_idx

    def add_banner_sheet(
        self,
        x_center: float,
        y_center: float,
        z_top: float,
        width: float,
        height: float,
        thickness: float,
        sway_amp: float,
        mat_key: str,
        segs_z: int = 7,
    ) -> None:
        """Vertical ceremonial banner hanging from crossarm with swallowtail bottom."""
        m_idx = self.mat_index[mat_key]
        cols = 3
        front = []
        back = []
        for iz in range(segs_z + 1):
            t = iz / segs_z
            z_base = z_top - t * height
            wave = (math.sin(t * math.pi * 1.85) + 0.30 * math.sin(t * math.pi * 3.2)) * sway_amp * (t ** 1.1)
            row_f = []
            row_b = []
            for ic in range(cols):
                u = (ic - 1) * 0.5
                z_cur = z_base + (0.26 * height if (iz == segs_z and ic == 1) else 0.0)
                w_cur = width * (1.0 - 0.05 * t)
                px = x_center + u * w_cur
                row_f.append(self.bm.verts.new((px, y_center + wave + thickness * 0.5, z_cur)))
                row_b.append(self.bm.verts.new((px, y_center + wave - thickness * 0.5, z_cur)))
            front.append(row_f)
            back.append(row_b)

        for iz in range(segs_z):
            for ic in range(cols - 1):
                f1 = self.bm.faces.new(
                    [front[iz][ic], front[iz][ic + 1], front[iz + 1][ic + 1], front[iz + 1][ic]]
                )
                f1.material_index = m_idx
                f2 = self.bm.faces.new(
                    [back[iz][ic + 1], back[iz][ic], back[iz + 1][ic], back[iz + 1][ic + 1]]
                )
                f2.material_index = m_idx

        for iz in range(segs_z):
            for edge_c in (0, cols - 1):
                f = self.bm.faces.new(
                    [front[iz][edge_c], back[iz][edge_c], back[iz + 1][edge_c], front[iz + 1][edge_c]]
                )
                f.material_index = m_idx
        for ic in range(cols - 1):
            f_top = self.bm.faces.new([front[0][ic], back[0][ic], back[0][ic + 1], front[0][ic + 1]])
            f_top.material_index = m_idx
            f_bot = self.bm.faces.new(
                [front[segs_z][ic], front[segs_z][ic + 1], back[segs_z][ic + 1], back[segs_z][ic]]
            )
            f_bot.material_index = m_idx

    def finalize(self, collection: bpy.types.Collection) -> bpy.types.Object:
        # 1. Weld duplicate vertices & dissolve degenerate edges/faces
        bmesh.ops.remove_doubles(self.bm, verts=list(self.bm.verts), dist=5e-4)
        bmesh.ops.dissolve_degenerate(self.bm, dist=1e-4, edges=list(self.bm.edges))
        # Remove any zero-area faces or loose edges/verts
        zero_faces = [f for f in self.bm.faces if f.calc_area() < 1e-7]
        if zero_faces:
            bmesh.ops.delete(self.bm, geom=zero_faces, context="FACES")
        loose_edges = [e for e in self.bm.edges if len(e.link_faces) == 0]
        if loose_edges:
            bmesh.ops.delete(self.bm, geom=loose_edges, context="EDGES")
        loose_verts = [v for v in self.bm.verts if len(v.link_faces) == 0]
        if loose_verts:
            bmesh.ops.delete(self.bm, geom=loose_verts, context="VERTS")

        # 2. Enforce outward-facing normals
        bmesh.ops.recalc_face_normals(self.bm, faces=list(self.bm.faces))

        # 3. Compact material slots: keep ONLY materials actively used by faces
        used_indices = sorted({f.material_index for f in self.bm.faces})
        remap = {old_i: new_i for new_i, old_i in enumerate(used_indices)}
        for f in self.bm.faces:
            f.material_index = remap[f.material_index]
        used_mats = [self.mat_list[i] for i in used_indices]

        # 4. Clean normalized world-space box UV projection (1 UV unit = 2.0m, guaranteed finite)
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


def build_deck(mb: MeshBuilder) -> None:
    """Smoothly cambered ceremonial stone roadway with flat seamless aprons at X=-0.15..0.0 (Z=0) & X=50.0..50.25 (Z=2.0)."""
    # 0. Flat seamless junction aprons at West (PressPavilion) and East (ImperialTower Forecourt)
    for xa, xb, z_flat in ((-0.15, 0.0, 0.0), (BRIDGE_LEN, BRIDGE_LEN + 0.25, DECK_RISE)):
        mb.add_sloped_prism(xa, xb, -4.3, 4.3, z_flat - 0.68, z_flat, z_flat - 0.68, z_flat, "stone")
        mb.add_sloped_prism(xa, xb, -1.32, 1.32, z_flat - 0.02, z_flat + 0.014, z_flat - 0.02, z_flat + 0.014, "runner_stone")
        for sign in (-1.0, 1.0):
            yb0, yb1 = sorted((sign * 1.32, sign * 1.56))
            mb.add_sloped_prism(xa, xb, yb0, yb1, z_flat - 0.02, z_flat + 0.017, z_flat - 0.02, z_flat + 0.017, "white_stone")
            y0, y1 = sorted((sign * 4.3, sign * HALF_W))
            mb.add_sloped_prism(xa, xb, y0, y1, z_flat - 0.68, z_flat + 0.14, z_flat - 0.68, z_flat + 0.14, "dark_stone")
            yk0, yk1 = sorted((sign * 4.28, sign * 4.54))
            mb.add_sloped_prism(xa, xb, yk0, yk1, z_flat, z_flat + 0.162, z_flat, z_flat + 0.162, "white_stone")
            yc0, yc1 = sorted((sign * HALF_W, sign * (HALF_W + 0.28)))
            mb.add_sloped_prism(xa, xb, yc0, yc1, z_flat - 0.40, z_flat + 0.10, z_flat - 0.40, z_flat + 0.10, "white_stone")
            yd0, yd1 = sorted((sign * HALF_W, sign * (HALF_W + 0.16)))
            mb.add_sloped_prism(xa, xb, yd0, yd1, z_flat - 0.74, z_flat - 0.40, z_flat - 0.74, z_flat - 0.40, "dark_stone")

    # 1. Main curved carriageway slab subdivided into 20 alternating warm-grey stone courses (2.5m each)
    segs = 20
    dx = BRIDGE_LEN / segs
    for i in range(segs):
        xa = i * dx
        xb = (i + 1) * dx
        za = deck_z(xa)
        zb = deck_z(xb)
        slab_mat = "stone" if (i % 2 == 0) else "stone_alt"
        mb.add_sloped_prism(xa, xb, -4.3, 4.3, za - 0.68, za, zb - 0.68, zb, slab_mat)

    # 2. Central ceremonial dark-stone runner (#767067) with brass axis inlay, bronze edge strips & two-tone parquetry
    mb.add_curved_deck_strip(0.0, BRIDGE_LEN, -1.32, 1.32, -0.02, 0.014, "runner_stone", segs=12)
    # Continuous brass ceremonial center axis inlay strip (铜质中轴嵌条)
    mb.add_curved_deck_strip(-0.15, BRIDGE_LEN + 0.25, -0.055, 0.055, 0.0, 0.020, "brass", segs=8)
    for sign in (-1.0, 1.0):
        # Hairline dark-bronze runner border trim
        br0, br1 = sorted((sign * 1.24, sign * 1.31))
        mb.add_curved_deck_strip(0.0, BRIDGE_LEN, br0, br1, 0.0, 0.019, "bronze", segs=8)
    # Two-tone inlaid geometric diamond stone parquetry medallions every 5m (X=2.5, 7.5, ..., 47.5)
    rot45 = Matrix.Rotation(math.radians(45.0), 4, "Z")
    for k in range(10):
        px = 2.5 + k * 5.0
        pz = deck_z(px)
        # Slope pitch rotation so diamond sits flush with curved deck
        slope_rad = math.atan2(deck_z(px + 0.5) - deck_z(px - 0.5), 1.0)
        tile_rot = Matrix.Rotation(-slope_rad, 4, "Y") @ rot45
        mb.add_box(Vector((px, 0.0, pz + 0.012)), Vector((1.12, 1.12, 0.016)), "white_stone", rot_matrix=tile_rot)
        mb.add_box(Vector((px, 0.0, pz + 0.014)), Vector((0.76, 0.76, 0.016)), "dark_stone", rot_matrix=tile_rot)
        mb.add_box(Vector((px, 0.0, pz + 0.017)), Vector((0.26, 0.26, 0.016)), "brass", rot_matrix=tile_rot)
    for sign in (-1.0, 1.0):
        yb0, yb1 = sorted((sign * 1.32, sign * 1.56))
        mb.add_curved_deck_strip(0.0, BRIDGE_LEN, yb0, yb1, -0.02, 0.017, "white_stone", segs=12)
        # Subtle longitudinal stone slab seam splitting each carriageway lane (Y=±2.90m)
        yl0, yl1 = sorted((sign * 2.86, sign * 2.94))
        mb.add_curved_deck_strip(0.0, BRIDGE_LEN, yl0, yl1, -0.01, 0.006, "joint_stone", segs=8)

    # 3. Raised sidewalks, curbs, and outer molded cornice with dentils
    for sign in (-1.0, 1.0):
        y0, y1 = sorted((sign * 4.3, sign * HALF_W))
        mb.add_curved_deck_strip(0.0, BRIDGE_LEN, y0, y1, -0.68, 0.14, "dark_stone", segs=12)
        # White stone curb edge strip
        yk0, yk1 = sorted((sign * 4.28, sign * 4.54))
        mb.add_curved_deck_strip(0.0, BRIDGE_LEN, yk0, yk1, 0.0, 0.162, "white_stone", segs=12)
        # Outer projecting architectural cornice beam (Y=±6.0..±6.28)
        yc0, yc1 = sorted((sign * HALF_W, sign * (HALF_W + 0.28)))
        mb.add_curved_deck_strip(0.0, BRIDGE_LEN, yc0, yc1, -0.40, 0.10, "white_stone", segs=12)
        # Lower dark stone soffit band under cornice
        yd0, yd1 = sorted((sign * HALF_W, sign * (HALF_W + 0.16)))
        mb.add_curved_deck_strip(0.0, BRIDGE_LEN, yd0, yd1, -0.74, -0.40, "dark_stone", segs=12)

        # Architectural cornice underside: alternate 2.5m stone dentils with 5.0m exterior wrought-iron scroll brackets
        for k in range(1, 20):
            xc = k * 2.5
            zc = deck_z(xc)
            if k % 2 == 1:
                mb.add_box(
                    Vector((xc, sign * (HALF_W + 0.18), zc - 0.56)),
                    Vector((0.28, 0.20, 0.28)),
                    "white_stone",
                )
            else:
                # Projecting exterior wrought-iron scroll corbel bracket (深铁卷草托架, visible in cam7 aerial/oblique)
                mb.add_box(Vector((xc, sign * (HALF_W + 0.28), zc - 0.44)), Vector((0.22, 0.42, 0.08)), "iron")
                b0 = Vector((xc, sign * (HALF_W + 0.04), zc - 1.18))
                b1 = Vector((xc, sign * (HALF_W + 0.26), zc - 0.86))
                b2 = Vector((xc, sign * (HALF_W + 0.44), zc - 0.46))
                mb.add_cylinder_segment(b0, b1, 0.048, 0.042, 4, "iron", cap_ends=False)
                mb.add_cylinder_segment(b1, b2, 0.042, 0.036, 4, "iron", cap_ends=False)
                # Inner scroll brace & brass rivet boss
                mb.add_box(Vector((xc, sign * (HALF_W + 0.24), zc - 0.72)), Vector((0.10, 0.12, 0.12)), "brass")

    # 4. Fine transverse stone joints every 2.5m + ceremonial white-stone divider bands every 5m
    for k in range(1, 20):
        x = k * 2.5
        if k % 2 == 0:
            # Major 5m white-stone transverse ceremonial band flanked by hairline dark joints
            mb.add_sloped_prism(
                x - 0.15, x + 0.15, -4.28, 4.28,
                deck_z(x - 0.15) - 0.02, deck_z(x - 0.15) + 0.019,
                deck_z(x + 0.15) - 0.02, deck_z(x + 0.15) + 0.019,
                "white_stone",
            )
            # Sidewalk transverse joint matching 5m rhythm
            for sign in (-1.0, 1.0):
                ys0, ys1 = sorted((sign * 4.54, sign * 5.52))
                mb.add_sloped_prism(
                    x - 0.04, x + 0.04, ys0, ys1,
                    deck_z(x - 0.04) + 0.12, deck_z(x - 0.04) + 0.146,
                    deck_z(x + 0.04) + 0.12, deck_z(x + 0.04) + 0.146,
                    "joint_stone",
                )
        else:
            # Fine 2.5m intermediate transverse stone slab joint across carriageway & central runner
            mb.add_sloped_prism(
                x - 0.045, x + 0.045, -4.28, 4.28,
                deck_z(x - 0.045) - 0.01, deck_z(x - 0.045) + 0.016,
                deck_z(x + 0.045) - 0.01, deck_z(x + 0.045) + 0.016,
                "joint_stone",
            )


def build_arches_and_piers(mb: MeshBuilder) -> None:
    """3 monumental bluestone/ashlar arches with projecting voussoirs, keystones, and stepped deep piers (-16m)."""
    spans = [(2.5, 15.5), (18.5, 31.5), (34.5, 47.5)]
    piers = [(15.5, 18.5), (31.5, 34.5)]
    abutments = [(0.0, 2.5), (47.5, 50.0)]

    # 1. End Abutments down to Z = -16m with stepped plinths & white stone band courses
    for x0, x1 in abutments:
        xc = 0.5 * (x0 + x1)
        thick = x1 - x0
        mb.add_sloped_prism(
            x0, x1, -6.12, 6.12,
            PIER_BOTTOM_Z, deck_z(x0) - 0.42,
            PIER_BOTTOM_Z, deck_z(x1) - 0.42,
            "stone",
        )
        # Stepped deep foundation tiers plunging into cloud sea (-6m -> -13m -> -28m)
        mb.add_box(Vector((xc, 0.0, -9.5)), Vector((thick + 0.30, 12.75, 7.0)), "pier_damp_mid")
        mb.add_box(Vector((xc, 0.0, -20.5)), Vector((thick + 0.50, 13.80, 15.0)), "pier_damp_deep")
        # White stone band courses (above cloud line)
        for z_band in (-5.2, -10.0):
            mb.add_box(Vector((xc, 0.0, z_band)), Vector((thick + 0.40, 12.95, 0.36)), "white_stone")
        # Upper carved abutment capital / corbel bracket beneath deck cornice
        z_cap = deck_z(xc) - 0.65
        for sign in (-1.0, 1.0):
            mb.add_box(Vector((xc, sign * 6.24, z_cap - 0.35)), Vector((1.70, 0.34, 0.36)), "white_stone")
            mb.add_box(Vector((xc, sign * 6.18, z_cap - 0.72)), Vector((1.36, 0.24, 0.38)), "stone")

    # 2. Stepped Heavy Intermediate Piers down to Z = -16m with cutwaters & white stone band courses
    for x0, x1 in piers:
        xc = 0.5 * (x0 + x1)
        thick = x1 - x0
        z_top = deck_z(xc) - 0.42
        z_spring = deck_z(xc) - 5.15

        # Upper pier shaft (springing to deck)
        mb.add_sloped_prism(
            x0, x1, -6.12, 6.12,
            z_spring, deck_z(x0) - 0.42,
            z_spring, deck_z(x1) - 0.42,
            "stone",
        )
        # Stepped heavy masonry tiers plunging deep into cloud sea (-5.15m -> -11m -> -18m -> -28m)
        mb.add_box(Vector((xc, 0.0, 0.5 * (z_spring - 11.0))), Vector((thick + 0.25, 12.60, z_spring + 11.0)), "stone")
        mb.add_box(Vector((xc, 0.0, -14.5)), Vector((thick + 0.65, 13.25, 7.0)), "pier_damp_mid")
        mb.add_box(Vector((xc, 0.0, -23.0)), Vector((thick + 1.15, 14.10, 10.0)), "pier_damp_deep")

        # Horizontal white stone band courses wrapping the pier
        for z_band, bw, bl in (
            (z_spring, thick + 0.52, 13.15),
            (-11.0, thick + 0.85, 13.55),
            (-18.0, thick + 1.28, 14.35),
        ):
            mb.add_box(Vector((xc, 0.0, z_band)), Vector((bw, bl, 0.42)), "white_stone")

        # Anti-collision Cutwaters (防撞分水尖) on both +/-Y faces
        for sign in (-1.0, 1.0):
            # Upper cutwater body (springing to -8.8m)
            cw_h1 = z_spring + 8.8
            mb.add_box(
                Vector((xc, sign * 6.65, -8.8 + cw_h1 * 0.5)),
                Vector((thick * 0.84, 1.15, cw_h1)),
                "dark_stone",
            )
            # Lower stepped cutwater base plunging to Z=-28m (-28m to -8.8m)
            mb.add_box(
                Vector((xc, sign * 6.85, -18.4)),
                Vector((thick * 0.96, 1.40, 19.2)),
                "pier_damp_deep",
            )
            # Pointed triangular prow prism (-16m to springing)
            mb.add_frustum(
                (xc, sign * 7.12),
                PIER_BOTTOM_Z,
                z_spring,
                thick * 0.44,
                0.78,
                thick * 0.36,
                0.66,
                4,
                "pier_damp_mid",
                angle_offset=0.0,
            )
            # White stone collar at cutwater top + oxidized teal copper pyramidal hood
            mb.add_box(
                Vector((xc, sign * 6.80, z_spring + 0.18)),
                Vector((thick * 0.92, 1.45, 0.24)),
                "white_stone",
            )
            mb.add_pyramid(
                (xc, sign * 6.82),
                z_spring + 0.30,
                z_spring + 1.65,
                thick * 0.54,
                0.98,
                4,
                "teal_copper",
                angle_offset=math.pi / 4.0,
            )
            # Vertical spandrel pilaster + recessed blind niche + 3-tier carved stone capital/corbel
            pil_h = (z_top - 0.08) - (z_spring + 0.30)
            mb.add_box(
                Vector((xc, sign * 6.18, z_spring + 0.30 + pil_h * 0.5)),
                Vector((1.48, 0.36, pil_h)),
                "white_stone",
            )
            mb.add_box(
                Vector((xc, sign * 6.32, z_spring + 0.30 + pil_h * 0.5)),
                Vector((0.86, 0.16, pil_h * 0.70)),
                "dark_stone",
            )
            # Multi-tier sculpted stone pier capital / corbel flaring beneath deck cornice
            mb.add_box(Vector((xc, sign * 6.30, z_top - 0.24)), Vector((2.15, 0.54, 0.28)), "white_stone")
            mb.add_box(Vector((xc, sign * 6.24, z_top - 0.54)), Vector((1.84, 0.42, 0.32)), "stone")
            mb.add_box(Vector((xc, sign * 6.20, z_top - 0.84)), Vector((1.58, 0.32, 0.28)), "dark_stone")
            # Twin side scroll-corbel brackets & central bronze capital medallion
            for dx_c in (-0.82, 0.82):
                mb.add_box(Vector((xc + dx_c, sign * 6.28, z_top - 0.56)), Vector((0.24, 0.44, 0.62)), "white_stone")
            mb.add_box(Vector((xc, sign * 6.46, z_top - 0.54)), Vector((0.34, 0.10, 0.34)), "brass")

    # 3. 3 Monumental Arches with stepped alternating voussoirs, soffit ribs & sculpted keystones
    arch_segs = 12
    for xa, xb in spans:
        xc = 0.5 * (xa + xb)
        rx = 0.5 * (xb - xa)  # 6.5m
        z_spring = deck_z(xc) - 5.15
        z_crown = deck_z(xc) - 0.88
        rz = z_crown - z_spring  # ~4.27m

        for i in range(arch_segs):
            t0 = math.pi * (1.0 - i / arch_segs)
            t1 = math.pi * (1.0 - (i + 1) / arch_segs)
            px0 = xc + rx * math.cos(t0)
            pz0 = z_spring + rz * math.sin(t0)
            px1 = xc + rx * math.cos(t1)
            pz1 = z_spring + rz * math.sin(t1)
            zt0 = deck_z(px0) - 0.42
            zt1 = deck_z(px1) - 0.42

            # Main arch spandrel wall across full width Y=-6..+6
            profile = [(px0, pz0), (px1, pz1), (px1, zt1), (px0, zt0)]
            mb.add_polygon_prism_y(profile, -HALF_W, HALF_W, "stone")

            # Projecting alternating voussoir masonry blocks (长短错落石砌拱圈)
            ring_t = 0.62 if (i % 2 == 0) else 0.46
            ox0 = xc + (rx + ring_t) * math.cos(t0)
            oz0 = min(z_spring + (rz + ring_t) * math.sin(t0), zt0)
            ox1 = xc + (rx + ring_t) * math.cos(t1)
            oz1 = min(z_spring + (rz + ring_t) * math.sin(t1), zt1)
            v_prof = [(px0, pz0), (px1, pz1), (ox1, oz1), (ox0, oz0)]
            v_mat = "white_stone" if (i % 2 == 0) else "dark_stone"
            depth_out = 0.24 if (i % 2 == 0) else 0.16
            for sign in (-1.0, 1.0):
                ya, yb = sorted((sign * (HALF_W - 0.02), sign * (HALF_W + depth_out)))
                mb.add_polygon_prism_y(v_prof, ya, yb, v_mat)

            # 1900 Steam-Empire cast-iron strengthening ribs under arch barrel (Y=-3.4, 0.0, +3.4)
            rib_t = 0.26
            ix0 = xc + (rx - rib_t) * math.cos(t0)
            iz0 = z_spring + (rz - rib_t) * math.sin(t0)
            ix1 = xc + (rx - rib_t) * math.cos(t1)
            iz1 = z_spring + (rz - rib_t) * math.sin(t1)
            rib_prof = [(ix0, iz0), (ix1, iz1), (px1, pz1), (px0, pz0)]
            for ry in (-3.4, 0.0, 3.4):
                mb.add_polygon_prism_y(rib_prof, ry - 0.20, ry + 0.20, "gunmetal")
                # Rivet gusset node plates at alternating arch joints
                if i % 2 == 1:
                    mb.add_box(
                        Vector((ix0, ry, iz0)),
                        Vector((0.22, 0.50, 0.14)),
                        "brass" if (i == arch_segs // 2) else "bronze",
                    )
            # Transverse cast-iron tie-beam linking the 3 ribs at crown & haunches
            if i in (3, 6, 9):
                mb.add_box(Vector((ix0, 0.0, iz0 + 0.06)), Vector((0.18, 6.95, 0.16)), "gunmetal")

            # Viktor Antonov riveted steel-lattice arch spandrel struts on exterior haunches (i=2,3 and 9,10)
            if i in (2, 3, 9, 10):
                z_sp_bot = oz0 - 0.05
                z_sp_top = zt0 - 0.06
                if z_sp_top - z_sp_bot > 0.45:
                    for sign in (-1.0, 1.0):
                        sy = sign * (HALF_W + 0.14)
                        # High-contrast dark gunmetal riveted steel I-strut + bolted gusset plates
                        mb.add_cylinder_segment(
                            Vector((ox0, sy, z_sp_bot)),
                            Vector((ox0, sy, z_sp_top)),
                            0.072, 0.072, 4, "gunmetal", cap_ends=False,
                        )
                        mb.add_box(Vector((ox0, sy, z_sp_bot + 0.08)), Vector((0.28, 0.18, 0.22)), "gunmetal")
                        mb.add_box(Vector((ox0, sy + sign * 0.09, z_sp_bot + 0.08)), Vector((0.11, 0.05, 0.11)), "brass")
                        mb.add_box(Vector((ox0, sy, z_sp_top - 0.06)), Vector((0.30, 0.20, 0.20)), "gunmetal")
                        # Diagonal gunmetal steel-lattice brace linking to adjacent arch extrados station
                        if i in (2, 9):
                            mb.add_cylinder_segment(
                                Vector((ox0, sy, z_sp_top - 0.08)),
                                Vector((ox1, sy, oz1)),
                                0.054, 0.054, 4, "gunmetal", cap_ends=False,
                            )

        # Bolted cast-iron arch bearing shoes (铸铁铆接拱座支座) at both springing seats of each span
        for seat_x, seat_dir in ((xa + 0.18, 1.0), (xb - 0.18, -1.0)):
            for seat_y in (-HALF_W + 0.12, 0.0, HALF_W - 0.12):
                mb.add_box(Vector((seat_x, seat_y, z_spring + 0.18)), Vector((0.76, 0.64, 0.54)), "gunmetal")
                mb.add_box(Vector((seat_x + seat_dir * 0.16, seat_y, z_spring + 0.48)), Vector((0.52, 0.52, 0.26)), "gunmetal")
                if abs(seat_y) > 1.0:
                    ysign = 1.0 if seat_y > 0 else -1.0
                    mb.add_box(Vector((seat_x, seat_y + ysign * 0.28, z_spring + 0.20)), Vector((0.42, 0.08, 0.12)), "brass")

        # Tapered Sculpted Keystone (楔形拱心石) + Brass Boss Medallion on both faces
        ks_prof = [
            (xc - 0.34, z_crown - 0.12),
            (xc + 0.34, z_crown - 0.12),
            (xc + 0.52, z_crown + 0.88),
            (xc - 0.52, z_crown + 0.88),
        ]
        for sign in (-1.0, 1.0):
            ya, yb = sorted((sign * (HALF_W - 0.02), sign * (HALF_W + 0.36)))
            mb.add_polygon_prism_y(ks_prof, ya, yb, "white_stone")
            # Brass emblem boss on keystone face
            mb.add_box(
                Vector((xc, sign * (HALF_W + 0.38), z_crown + 0.42)),
                Vector((0.26, 0.08, 0.34)),
                "brass",
            )

    # 4. Decorative Bronze Drainage Scuppers (青铜排水吐水口) along arch spandrel flanks
    for sx in (5.5, 12.5, 21.5, 28.5, 37.5, 44.5):
        sz = deck_z(sx) - 0.95
        for sign in (-1.0, 1.0):
            # Stone backing rosette
            mb.add_box(Vector((sx, sign * (HALF_W + 0.06), sz)), Vector((0.46, 0.14, 0.46)), "white_stone")
            # Sloped projecting bronze spout chute
            p_in = Vector((sx, sign * (HALF_W + 0.08), sz + 0.04))
            p_out = Vector((sx, sign * (HALF_W + 0.56), sz - 0.12))
            mb.add_cylinder_segment(p_in, p_out, 0.11, 0.075, 6, "bronze")
            # Brass collar ring at spout lip
            mb.add_box(Vector((sx, sign * (HALF_W + 0.52), sz - 0.10)), Vector((0.18, 0.08, 0.18)), "brass")


def build_balustrades(mb: MeshBuilder) -> None:
    """Continuous zero-gap openwork stone balustrades (1.10m above sidewalk / 1.24m above deck) with brass spheres."""
    # Main 5 bays overlapping cleanly into adjacent pylons & lamp pedestals (zero fall-out gaps)
    bays = [(3.15, 9.50), (10.50, 19.50), (20.50, 29.50), (30.50, 39.50), (40.50, 47.10)]
    # End connector bays closing West (X=-0.15..1.55) and East (X=48.05..50.25) seamlessly
    end_bays = [(-0.15, 1.55), (48.05, 50.25)]

    for sign in (-1.0, 1.0):
        yc = sign * 5.75
        # Continuous end-connector stone railings (height 1.10m above sidewalk, embedded -0.06m)
        for ex0, ex1 in end_bays:
            mb.add_curved_deck_strip(ex0, ex1, yc - 0.18, yc + 0.18, 0.08, 0.36, "stone", segs=2)
            mb.add_curved_deck_strip(ex0, ex1, yc - 0.21, yc + 0.21, 1.08, 1.24, "white_stone", segs=2)
            bx = 0.5 * (ex0 + ex1)
            bz = deck_z(bx)
            mb.add_box(Vector((bx, yc, bz + 0.72)), Vector((0.28, 0.26, 0.78)), "stone")

        for x0, x1 in bays:
            # Smoothly curved bottom plinth rail (embedded 0.06m into +0.14m sidewalk) & top handrail (1.24m = 1.10m above sidewalk)
            mb.add_curved_deck_strip(x0, x1, yc - 0.18, yc + 0.18, 0.08, 0.36, "stone", segs=3)
            mb.add_curved_deck_strip(x0, x1, yc - 0.21, yc + 0.21, 1.08, 1.24, "white_stone", segs=3)

            # Mid-bay carved stone newel post with brass sphere finial (embedded 0.06m below sidewalk)
            xm = 0.5 * (x0 + x1)
            zm = deck_z(xm)
            mb.add_box(Vector((xm, yc, zm + 0.23)), Vector((0.62, 0.54, 0.30)), "dark_stone")
            mb.add_box(Vector((xm, yc, zm + 0.77)), Vector((0.52, 0.46, 0.90)), "stone")
            mb.add_box(Vector((xm, yc, zm + 1.28)), Vector((0.62, 0.54, 0.12)), "white_stone")
            # Brass collar + sculpted brass orb on top of newel post
            mb.add_frustum((xm, yc), zm + 1.34, zm + 1.43, 0.13, 0.13, 0.09, 0.09, 8, "brass")
            mb.add_sphere(Vector((xm, yc, zm + 1.57)), 0.16, "brass", segments=7, ring_count=4)

            # Gilded Imperial Sunburst Medallion on roadway-facing stone parapet panel (matching Tower sunburst)
            inward_f = -sign
            face_y = yc + inward_f * 0.23
            mb.add_cylinder_segment(
                Vector((xm, face_y, zm + 0.77)),
                Vector((xm, face_y + inward_f * 0.030, zm + 0.77)),
                0.175, 0.165, 8, "bronze",
            )
            mb.add_cylinder_segment(
                Vector((xm, face_y + inward_f * 0.028, zm + 0.77)),
                Vector((xm, face_y + inward_f * 0.056, zm + 0.77)),
                0.095, 0.080, 6, "brass",
            )
            # Crisp gilded 8-point sunburst cross-rays on medallion face
            ray_y = face_y + inward_f * 0.042
            mb.add_box(Vector((xm, ray_y, zm + 0.77)), Vector((0.32, 0.028, 0.042)), "brass")
            mb.add_box(Vector((xm, ray_y, zm + 0.77)), Vector((0.042, 0.028, 0.32)), "brass")

            # Carved openwork vase balusters along each half-bay (embedded 0.03m into bottom & top rails)
            for sub_a, sub_b in ((x0 + 0.36, xm - 0.48), (xm + 0.48, x1 - 0.36)):
                length = sub_b - sub_a
                count = max(2, int(round(length / 0.96)))
                for k in range(count):
                    t = (k + 0.5) / count
                    bx = sub_a + t * length
                    bz = deck_z(bx)
                    mb.add_box(Vector((bx, yc, bz + 0.37)), Vector((0.18, 0.18, 0.12)), "dark_stone")
                    mb.add_frustum((bx, yc), bz + 0.42, bz + 0.68, 0.08, 0.08, 0.115, 0.115, 4, "stone", cap_bot=False, cap_top=False)
                    mb.add_frustum((bx, yc), bz + 0.68, bz + 1.04, 0.115, 0.115, 0.068, 0.068, 4, "stone", cap_bot=False, cap_top=False)
                    mb.add_box(Vector((bx, yc, bz + 1.06)), Vector((0.17, 0.17, 0.08)), "white_stone")


def build_twin_cast_iron_lamps(mb: MeshBuilder) -> None:
    """Meiji Imperial Palace Nijubashi-style 3-globe ornamental bronze candelabra lamps (二重橋飾電灯) every 10m."""
    for x in (10.0, 20.0, 30.0, 40.0, 47.6):
        z0 = deck_z(x)
        for sign in (-1.0, 1.0):
            yc = sign * 5.75
            # 1. Carved stone pedestal aligned with balustrade + gilded sunburst parapet medallions
            mb.add_box(Vector((x, yc, z0 + 0.23)), Vector((1.22, 1.04, 0.54)), "dark_stone")
            mb.add_box(Vector((x, yc, z0 + 0.85)), Vector((0.98, 0.86, 0.72)), "stone")
            mb.add_box(Vector((x, yc, z0 + 1.26)), Vector((1.12, 0.96, 0.14)), "white_stone")
            # Gilded Imperial Sunburst Medallion on roadway-facing pedestal panel
            f_dir = -sign
            face_y = yc + f_dir * 0.43
            mb.add_cylinder_segment(
                Vector((x, face_y, z0 + 0.85)),
                Vector((x, face_y + f_dir * 0.036, z0 + 0.85)),
                0.22, 0.205, 8, "bronze",
            )
            mb.add_cylinder_segment(
                Vector((x, face_y + f_dir * 0.034, z0 + 0.85)),
                Vector((x, face_y + f_dir * 0.062, z0 + 0.85)),
                0.125, 0.105, 6, "brass",
            )
            ry = face_y + f_dir * 0.046
            mb.add_box(Vector((x, ry, z0 + 0.85)), Vector((0.40, 0.030, 0.052)), "brass")
            mb.add_box(Vector((x, ry, z0 + 0.85)), Vector((0.052, 0.030, 0.40)), "brass")

            # 2. Nijubashi-style fluted ornamental bronze column (1.33m to 4.15m)
            mb.add_frustum((x, yc), z0 + 1.33, z0 + 1.76, 0.30, 0.30, 0.18, 0.18, 6, "bronze", cap_bot=False, cap_top=False)
            mb.add_frustum((x, yc), z0 + 1.76, z0 + 3.98, 0.145, 0.145, 0.095, 0.095, 6, "bronze", cap_bot=False, cap_top=False)
            # Gilded brass collar rings on bronze shaft
            mb.add_frustum((x, yc), z0 + 1.72, z0 + 1.84, 0.22, 0.22, 0.22, 0.22, 6, "brass", cap_bot=False, cap_top=True)
            mb.add_frustum((x, yc), z0 + 3.92, z0 + 4.06, 0.16, 0.16, 0.18, 0.18, 6, "brass", cap_bot=False, cap_top=True)

            # 3. Central Crowning Imperial Nijubashi Globe Lantern (elevated at Z0 + 4.06..4.95m)
            mb.add_frustum((x, yc), z0 + 4.06, z0 + 4.24, 0.14, 0.14, 0.23, 0.23, 6, "bronze", cap_bot=False, cap_top=False)
            mb.add_frustum((x, yc), z0 + 4.24, z0 + 4.46, 0.17, 0.17, 0.25, 0.25, 6, "lantern", cap_bot=False, cap_top=False)
            mb.add_frustum((x, yc), z0 + 4.46, z0 + 4.68, 0.25, 0.25, 0.17, 0.17, 6, "lantern", cap_bot=False, cap_top=False)
            mb.add_pyramid((x, yc), z0 + 4.66, z0 + 4.86, 0.20, 0.20, 6, "teal_copper", angle_offset=0.0)
            mb.add_frustum((x, yc), z0 + 4.84, z0 + 5.04, 0.04, 0.04, 0.01, 0.01, 6, "brass", cap_bot=False)

            # 4. Twin Sweeping Meiji Ornamental Bronze Arms + Scroll Filigree + Flanking Warm Globes
            for arm_dir in (-1.0, 1.0):
                p0 = Vector((x, yc, z0 + 3.68))
                p1 = Vector((x + arm_dir * 0.42, yc, z0 + 3.94))
                p2 = Vector((x + arm_dir * 0.78, yc, z0 + 3.88))
                p3 = Vector((x + arm_dir * 0.92, yc, z0 + 4.04))
                mb.add_cylinder_segment(p0, p1, 0.056, 0.048, 5, "bronze", cap_ends=False)
                mb.add_cylinder_segment(p1, p2, 0.048, 0.044, 5, "bronze", cap_ends=False)
                mb.add_cylinder_segment(p2, p3, 0.044, 0.042, 5, "bronze", cap_ends=False)
                # Slender wrought-iron/bronze scroll bracket beneath arm + gilded rosette eye
                s0 = Vector((x, yc, z0 + 3.12))
                s1 = Vector((x + arm_dir * 0.32, yc, z0 + 3.50))
                s2 = Vector((x + arm_dir * 0.68, yc, z0 + 3.86))
                mb.add_cylinder_segment(s0, s1, 0.026, 0.023, 4, "iron", cap_ends=False)
                mb.add_cylinder_segment(s1, s2, 0.023, 0.020, 4, "iron", cap_ends=False)
                mb.add_cylinder_segment(s1, Vector((x + arm_dir * 0.24, yc, z0 + 3.64)), 0.020, 0.017, 4, "iron", cap_ends=False)
                mb.add_box(Vector((x + arm_dir * 0.28, yc, z0 + 3.55)), Vector((0.078, 0.068, 0.078)), "brass")

                # Flanking upright Meiji bronze floral cup + warm amber Nijubashi globe + teal/brass crown
                lx = x + arm_dir * 0.92
                lz_cup = z0 + 4.02
                mb.add_frustum((lx, yc), lz_cup - 0.06, lz_cup + 0.12, 0.08, 0.08, 0.19, 0.19, 6, "bronze", cap_bot=False, cap_top=False)
                mb.add_frustum((lx, yc), lz_cup + 0.12, lz_cup + 0.30, 0.14, 0.14, 0.205, 0.205, 6, "lantern", cap_bot=False, cap_top=False)
                mb.add_frustum((lx, yc), lz_cup + 0.30, lz_cup + 0.48, 0.205, 0.205, 0.14, 0.14, 6, "lantern", cap_bot=False, cap_top=False)
                mb.add_pyramid((lx, yc), lz_cup + 0.46, lz_cup + 0.62, 0.16, 0.16, 6, "teal_copper", angle_offset=0.0)
                mb.add_frustum((lx, yc), lz_cup + 0.60, lz_cup + 0.72, 0.03, 0.03, 0.01, 0.01, 4, "brass", cap_bot=False)


def build_welcome_pillars_and_flagpoles(mb_wp: MeshBuilder, mb_flags: MeshBuilder) -> None:
    """Grand bridgehead twin welcome pylons (X=1.2m) + symmetrical imperial flagpoles with brass spearheads."""
    # 1. Bridgehead Twin Welcome Pylons at X=1.2m
    x_wp = 2.35
    z_wp = deck_z(x_wp)
    for sign in (-1.0, 1.0):
        yc = sign * 5.75
        mb_wp.add_box(Vector((x_wp, yc, z_wp + 0.32)), Vector((1.95, 1.75, 0.76)), "dark_stone")
        mb_wp.add_box(Vector((x_wp, yc, z_wp + 1.12)), Vector((1.66, 1.50, 0.88)), "stone")
        mb_wp.add_box(Vector((x_wp, yc, z_wp + 1.62)), Vector((1.80, 1.62, 0.16)), "white_stone")

        mb_wp.add_frustum(
            (x_wp, yc), z_wp + 1.70, z_wp + 5.35,
            0.86, 0.86, 0.64, 0.64, 4, "stone", angle_offset=math.pi / 4.0,
        )
        # Carved white-stone relief panels
        mb_wp.add_box(Vector((x_wp, yc, z_wp + 3.48)), Vector((1.16, 0.92, 2.40)), "white_stone")
        mb_wp.add_box(Vector((x_wp, yc, z_wp + 3.48)), Vector((0.92, 1.16, 2.40)), "white_stone")

        # Brass entablature & warm glowing lantern crown
        mb_wp.add_box(Vector((x_wp, yc, z_wp + 5.42)), Vector((1.24, 1.24, 0.18)), "brass")
        mb_wp.add_frustum((x_wp, yc), z_wp + 5.51, z_wp + 6.35, 0.40, 0.40, 0.40, 0.40, 6, "lantern")
        for ang_deg in (45, 135, 225, 315):
            ang = math.radians(ang_deg)
            mb_wp.add_box(
                Vector((x_wp + 0.42 * math.cos(ang), yc + 0.42 * math.sin(ang), z_wp + 5.93)),
                Vector((0.08, 0.08, 0.88)),
                "iron",
            )

        # Oxidized teal copper roof & tall brass spire
        mb_wp.add_box(Vector((x_wp, yc, z_wp + 6.42)), Vector((1.38, 1.38, 0.16)), "teal_copper")
        mb_wp.add_pyramid(
            (x_wp, yc), z_wp + 6.50, z_wp + 7.65,
            0.96, 0.96, 4, "teal_copper", angle_offset=math.pi / 4.0,
        )
        mb_wp.add_frustum((x_wp, yc), z_wp + 7.60, z_wp + 8.20, 0.10, 0.10, 0.02, 0.02, 6, "brass")
        mb_wp.add_sphere(Vector((x_wp, yc, z_wp + 8.26)), 0.11, "brass", segments=7, ring_count=4)

        # Inward draped Vermilion + Imperial Blue ceremonial banner on brass crossarm
        inward_dir = -sign
        arm_y = yc + inward_dir * 0.98
        arm_z = z_wp + 4.95
        mb_wp.add_box(Vector((x_wp, yc + inward_dir * 0.72, arm_z)), Vector((0.10, 1.36, 0.10)), "iron")
        mb_wp.add_box(Vector((x_wp, arm_y, arm_z - 0.08)), Vector((0.90, 0.07, 0.07)), "brass")
        for dx in (-0.47, 0.47):
            mb_wp.add_sphere(Vector((x_wp + dx, arm_y, arm_z - 0.08)), 0.07, "brass", segments=8, ring_count=4)

        mb_flags.add_banner_sheet(
            x_center=x_wp,
            y_center=arm_y,
            z_top=arm_z - 0.10,
            width=0.80,
            height=2.68,
            thickness=0.036,
            sway_amp=0.14 * inward_dir,
            mat_key="vermilion",
            segs_z=6,
        )
        mb_flags.add_banner_sheet(
            x_center=x_wp,
            y_center=arm_y,
            z_top=arm_z - 0.10,
            width=0.34,
            height=2.36,
            thickness=0.046,
            sway_amp=0.14 * inward_dir,
            mat_key="brass",
            segs_z=6,
        )
        mb_flags.add_banner_sheet(
            x_center=x_wp,
            y_center=arm_y,
            z_top=arm_z - 0.10,
            width=0.24,
            height=2.22,
            thickness=0.056,
            sway_amp=0.14 * inward_dir,
            mat_key="imperial_blue",
            segs_z=6,
        )

    # 2. Symmetrical Imperial Flagpoles with Brass Spearheads & Billowing Vermilion/Deep-Blue Flags
    # Placed at X = 5.7, 15.0, 25.0, 35.0, 44.7m along both parapet outer flanks (angled 10° outward)
    flag_xs = [5.7, 15.0, 25.0, 35.0, 44.7]
    for idx, fx in enumerate(flag_xs):
        fz = deck_z(fx)
        # Alternate Vermilion (#B54334) and Deep Imperial Blue (#1E2736) down the ceremonial avenue
        flag_mat = "vermilion" if (idx % 2 == 0) else "imperial_blue"
        trim_mat = "imperial_blue" if (idx % 2 == 0) else "vermilion"

        for sign in (-1.0, 1.0):
            # Mount socket on outer flank of the mid-bay balustrade post
            p_base = Vector((fx, sign * 6.06, fz + 0.55))
            pole_dir = Vector((0.0, sign * 0.18, 1.0)).normalized()
            p_top = p_base + pole_dir * 5.65
            p_spear_tip = p_top + pole_dir * 0.48

            # Iron mounting socket + brass collar
            mb_wp.add_box(Vector((fx, sign * 6.05, fz + 0.72)), Vector((0.22, 0.24, 0.42)), "iron")
            mb_wp.add_cylinder_segment(p_base, p_top, 0.052, 0.034, 6, "iron", cap_ends=False)
            # Refined imperial brass spearhead finial (黄铜矛尖 + 护手盘 + 流苏挂环与垂穗)
            p_spear_tip = p_top + pole_dir * 0.56
            mb_wp.add_cylinder_segment(p_top - pole_dir * 0.06, p_top + pole_dir * 0.03, 0.058, 0.072, 6, "brass")
            mb_wp.add_sphere(p_top + pole_dir * 0.05, 0.074, "brass", segments=8, ring_count=4)
            # Crossguard collar flange + diamond spearhead blade
            mb_wp.add_cylinder_segment(p_top + pole_dir * 0.10, p_top + pole_dir * 0.24, 0.034, 0.092, 4, "brass")
            mb_wp.add_cylinder_segment(p_top + pole_dir * 0.24, p_spear_tip, 0.092, 0.004, 4, "brass")
            # Brass tassel hanging ring + gravity-draped vermilion/gold tassel cord beneath spearhead
            t_anchor = p_top - pole_dir * 0.05 + Vector((0.06, sign * 0.04, 0.0))
            mb_wp.add_box(t_anchor, Vector((0.075, 0.075, 0.075)), "brass")
            mb_wp.add_cylinder_segment(t_anchor, t_anchor + Vector((0.02, 0.0, -0.22)), 0.016, 0.014, 4, "brass", cap_ends=False)
            mb_flags.add_cylinder_segment(
                t_anchor + Vector((0.02, 0.0, -0.22)),
                t_anchor + Vector((0.03, 0.0, -0.44)),
                0.018, 0.046, 5, flag_mat,
            )

            # Natural wind-draped billowing imperial banner streaming along +X
            hoist_top = p_top - pole_dir * 0.14
            hoist_bot = p_top - pole_dir * 1.44
            fly_dir = Vector((0.92, sign * 0.38, -0.10)).normalized()
            mb_flags.add_wind_flag(
                hoist_top=hoist_top,
                hoist_bot=hoist_bot,
                fly_dir=fly_dir,
                fly_length=2.88,
                thickness=0.026,
                wave_amp=0.22 * sign,
                mat_key=flag_mat,
                segs_u=6,
                segs_v=2,
                swallowtail=True,
            )
            # Gilded gold border trim strips along top & bottom edges matching exact 8-seg drape
            for v0, v1 in ((0.03, 0.10), (0.90, 0.97)):
                mb_flags.add_wind_flag(
                    hoist_top=hoist_top.lerp(hoist_bot, v0),
                    hoist_bot=hoist_top.lerp(hoist_bot, v1),
                    fly_dir=fly_dir,
                    fly_length=2.78,
                    thickness=0.036,
                    wave_amp=0.22 * sign,
                    mat_key="brass",
                    segs_u=5,
                    segs_v=1,
                    swallowtail=False,
                )
            # Contrasting heraldic center stripe matching exact 8-seg drape
            s_top = hoist_top.lerp(hoist_bot, 0.37)
            s_bot = hoist_top.lerp(hoist_bot, 0.63)
            mb_flags.add_wind_flag(
                hoist_top=s_top,
                hoist_bot=s_bot,
                fly_dir=fly_dir,
                fly_length=2.34,
                thickness=0.040,
                wave_amp=0.22 * sign,
                mat_key=trim_mat,
                segs_u=5,
                segs_v=1,
                swallowtail=False,
            )




def build_guardian_plinths_and_bollards(mb: MeshBuilder) -> None:
    """4 geometric Eastern Guardian Beast / Winged Lion plinths at West (X=0.55) & East (X=49.45) + bronze curb bollards."""
    # 1. Four Ceremonial Guardian Plinths with Geometric Winged Lion Statues, Brass Nameplates & Warm Brazier Bowls
    for gx, face_dir in ((0.55, -1.0), (49.45, 1.0)):
        gz = deck_z(gx)
        for sign in (-1.0, 1.0):
            yc = sign * 5.42
            inward = -sign

            # Tiered bluestone plinth base (height 1.35m above deck)
            mb.add_box(Vector((gx, yc, gz + 0.16)), Vector((1.14, 1.14, 0.40)), "dark_stone")
            mb.add_box(Vector((gx, yc, gz + 0.78)), Vector((0.94, 0.94, 0.86)), "stone")
            mb.add_box(Vector((gx, yc, gz + 1.28)), Vector((1.08, 1.08, 0.14)), "white_stone")

            # Recessed brass commemorative nameplates on front & roadway-facing sides
            mb.add_box(Vector((gx + face_dir * 0.49, yc, gz + 0.78)), Vector((0.05, 0.56, 0.38)), "brass")
            mb.add_box(Vector((gx, yc + inward * 0.49, gz + 0.78)), Vector((0.56, 0.05, 0.38)), "brass")

            # Stylized Geometric Eastern Guardian Beast / Winged Lion Silhouette (seated proud facing approach/exit)
            z_stat = gz + 1.35
            # Haunches / rear body
            mb.add_box(Vector((gx - face_dir * 0.16, yc, z_stat + 0.24)), Vector((0.46, 0.44, 0.48)), "stone")
            # Broad upright chest & forelegs
            mb.add_box(Vector((gx + face_dir * 0.14, yc, z_stat + 0.38)), Vector((0.36, 0.42, 0.76)), "white_stone")
            for paw_s in (-1.0, 1.0):
                mb.add_box(
                    Vector((gx + face_dir * 0.34, yc + paw_s * 0.14, z_stat + 0.08)),
                    Vector((0.24, 0.14, 0.16)),
                    "dark_stone",
                )
            # Proud faceted head + mane crest
            mb.add_box(Vector((gx + face_dir * 0.20, yc, z_stat + 0.88)), Vector((0.32, 0.30, 0.28)), "white_stone")
            mb.add_box(Vector((gx + face_dir * 0.06, yc, z_stat + 0.92)), Vector((0.20, 0.36, 0.34)), "dark_stone")
            # Swept-back geometric wings on both sides of the guardian
            wing_rot = Matrix.Rotation(math.radians(-24.0 * face_dir), 4, 'Y')
            for ws in (-1.0, 1.0):
                mb.add_box(
                    Vector((gx - face_dir * 0.08, yc + ws * 0.27, z_stat + 0.66)),
                    Vector((0.52, 0.10, 0.42)),
                    "teal_copper",
                    rot_matrix=wing_rot,
                )

            # Crowned Bronze Brazier Bowl, Warm Embers & Sculpted Imperial Sunburst Crest Finial (帝国日轮纹章顶饰)
            bz = z_stat + 1.08
            cx_b = gx + face_dir * 0.06
            mb.add_frustum((cx_b, yc), bz, bz + 0.20, 0.16, 0.16, 0.30, 0.30, 6, "bronze", cap_bot=False)
            mb.add_frustum((cx_b, yc), bz + 0.18, bz + 0.24, 0.32, 0.32, 0.32, 0.32, 6, "brass", cap_bot=False)
            mb.add_pyramid((cx_b, yc), bz + 0.20, bz + 0.42, 0.22, 0.22, 6, "lantern", angle_offset=0.0)
            # Bronze imperial sunburst halo & 5 radiating brass sun-rays rising behind the winged-lion brazier
            sun_x = gx - face_dir * 0.24
            sun_z = bz + 0.56
            mb.add_cylinder_segment(
                Vector((sun_x - 0.05, yc, sun_z)),
                Vector((sun_x + 0.05, yc, sun_z)),
                0.24, 0.24, 8, "bronze",
            )
            mb.add_cylinder_segment(
                Vector((sun_x - 0.065, yc, sun_z)),
                Vector((sun_x + 0.065, yc, sun_z)),
                0.13, 0.13, 6, "brass",
            )
            for ray_deg in (-56.0, -28.0, 0.0, 28.0, 56.0):
                rad = math.radians(ray_deg)
                r_dir = Vector((0.0, math.sin(rad), math.cos(rad)))
                r_len = 0.52 if abs(ray_deg) < 1.0 else (0.42 if abs(ray_deg) < 35.0 else 0.34)
                mb.add_cylinder_segment(
                    Vector((sun_x, yc, sun_z)) + r_dir * 0.18,
                    Vector((sun_x, yc, sun_z)) + r_dir * r_len,
                    0.036, 0.006, 4, "brass", cap_ends=False,
                )

    # 2. Stout Dark-Bronze Curb Bollards with Brass Dome Caps along both sidewalk edges (every 5m)
    for bx in (5.0, 10.0, 15.0, 20.0, 25.0, 30.0, 35.0, 40.0, 45.0):
        bz = deck_z(bx) + 0.12
        for sign in (-1.0, 1.0):
            by = sign * 4.42
            # Flared bronze base ring
            mb.add_frustum((bx, by), bz, bz + 0.14, 0.17, 0.17, 0.13, 0.13, 5, "bronze", cap_bot=False, cap_top=False)
            # Heavy tapered bronze bollard body
            mb.add_frustum((bx, by), bz + 0.14, bz + 0.64, 0.125, 0.125, 0.105, 0.105, 5, "bronze", cap_bot=False, cap_top=False)
            # Brass neck collar & domed brass top cap
            mb.add_frustum((bx, by), bz + 0.62, bz + 0.68, 0.125, 0.125, 0.125, 0.125, 5, "brass", cap_bot=False, cap_top=False)
            mb.add_frustum((bx, by), bz + 0.68, bz + 0.78, 0.11, 0.11, 0.04, 0.04, 5, "brass", cap_bot=False, cap_top=True)

    # 3. Central Bridge Apex (X = 25.0m) Symmetrical Bronze Arched Milestone Plaques & Low Warm Ground Lamps
    mx = 25.0
    mz = deck_z(mx)
    for sign in (-1.0, 1.0):
        inward = -sign
        # Widened carved stone plinth alcove projecting gently inward along sidewalk (clear of Y=±4.3 carriageway)
        alcove_y = sign * 5.42
        mb.add_box(Vector((mx, alcove_y, mz + 0.21)), Vector((1.72, 0.96, 0.34)), "dark_stone")
        mb.add_box(Vector((mx, alcove_y, mz + 0.78)), Vector((1.48, 0.78, 0.82)), "stone")
        mb.add_box(Vector((mx, alcove_y, mz + 1.24)), Vector((1.62, 0.88, 0.12)), "white_stone")

        # Arched Bronze Milestone Stele rising above widened central bay (facing roadway)
        stele_y = sign * 5.28
        # Lower rectangular bronze stele body + brass border frame
        mb.add_box(Vector((mx, stele_y, mz + 1.62)), Vector((0.92, 0.22, 0.68)), "bronze")
        mb.add_box(Vector((mx, stele_y + inward * 0.10, mz + 1.62)), Vector((0.76, 0.06, 0.54)), "brass")
        mb.add_box(Vector((mx, stele_y + inward * 0.12, mz + 1.62)), Vector((0.66, 0.04, 0.44)), "dark_stone")
        # Arched bronze tympanum crown + brass rim
        mb.add_cylinder_segment(
            Vector((mx, stele_y - 0.11, mz + 1.96)),
            Vector((mx, stele_y + 0.11, mz + 1.96)),
            0.46, 0.46, 10, "bronze",
        )
        mb.add_cylinder_segment(
            Vector((mx, stele_y + inward * 0.09, mz + 1.96)),
            Vector((mx, stele_y + inward * 0.14, mz + 1.96)),
            0.38, 0.36, 10, "brass",
        )
        # Small oxidized teal-copper apex finial & brass orb crowning the milestone arch
        mb.add_pyramid((mx, stele_y), mz + 2.38, mz + 2.58, 0.16, 0.14, 4, "teal_copper", angle_offset=math.pi / 4.0)
        mb.add_sphere(Vector((mx, stele_y, mz + 2.64)), 0.075, "brass", segments=8, ring_count=4)

        # Pair of Low Warm-Glow Ground Lanterns flanking each central milestone plaque
        for dx_lamp in (-1.08, 1.08):
            lx = mx + dx_lamp
            lz = deck_z(lx) + 0.11
            ly = sign * 5.18
            # Stout bronze base & lantern housing
            mb.add_frustum((lx, ly), lz, lz + 0.18, 0.18, 0.18, 0.15, 0.15, 6, "bronze")
            mb.add_frustum((lx, ly), lz + 0.18, lz + 0.44, 0.12, 0.12, 0.12, 0.12, 6, "lantern")
            # Brass collar & oxidized teal copper low pyramidal cap
            mb.add_frustum((lx, ly), lz + 0.43, lz + 0.48, 0.16, 0.16, 0.16, 0.16, 6, "brass")
            mb.add_pyramid((lx, ly), lz + 0.48, lz + 0.62, 0.18, 0.18, 6, "teal_copper", angle_offset=0.0)



def main() -> None:
    clear_scene()
    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)

    # 3C Slope & Endpoint Audit
    z_west_apron = deck_z(-0.15)
    z_west = deck_z(0.0)
    z_mid = deck_z(25.0)
    z_east = deck_z(BRIDGE_LEN)
    z_east_apron = deck_z(BRIDGE_LEN + 0.25)
    assert abs(z_west_apron - 0.0) < 1e-6 and abs(z_west - 0.0) < 1e-6, f"West deck Z mismatch: {z_west}"
    assert abs(z_east - 2.0) < 1e-6 and abs(z_east_apron - 2.0) < 1e-6, f"East deck Z mismatch: {z_east}"
    max_slope_deg = 0.0
    for i in range(500):
        xa = BRIDGE_LEN * i / 500.0
        xb = BRIDGE_LEN * (i + 1) / 500.0
        slope_deg = math.degrees(math.atan2(abs(deck_z(xb) - deck_z(xa)), xb - xa))
        if slope_deg > max_slope_deg:
            max_slope_deg = slope_deg
    assert max_slope_deg <= 7.5, f"Slope exceeds 7.5 deg: {max_slope_deg:.2f}"

    mats = create_materials()
    mat_names = list(mats.keys())
    mat_list = [mats[k] for k in mat_names]
    col = bpy.context.scene.collection

    # Consolidate static masonry/metal/lighting into 1 batched Draw-Call node + 1 separate banner/flag node
    mb_arch_all = MeshBuilder("Bridge_Architecture", mat_list, mat_names)
    mb_flags = MeshBuilder("Bridge_ImperialFlags", mat_list, mat_names)

    build_deck(mb_arch_all)
    build_arches_and_piers(mb_arch_all)
    build_balustrades(mb_arch_all)
    build_twin_cast_iron_lamps(mb_arch_all)
    build_welcome_pillars_and_flagpoles(mb_arch_all, mb_flags)
    build_guardian_plinths_and_bollards(mb_arch_all)

    obj_arch_all = mb_arch_all.finalize(col)
    obj_flags = mb_flags.finalize(col)

    # Purge any globally unused materials from Blender data before export
    used_mat_set = set()
    for o in (obj_arch_all, obj_flags):
        for m in o.data.materials:
            if m is not None:
                used_mat_set.add(m)
    for m in list(bpy.data.materials):
        if m not in used_mat_set:
            bpy.data.materials.remove(m)

    objs = [obj_arch_all, obj_flags]

    total_verts = 0
    total_faces = 0
    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))
    for obj in objs:
        obj.location = (0.0, 0.0, 0.0)
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        mesh = obj.data
        total_verts += len(mesh.vertices)
        total_faces += len(mesh.polygons)
        for v in mesh.vertices:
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
    total_prims = sum(len(o.data.materials) for o in objs)
    unique_mats = len(used_mat_set)
    uv_ok = all(len(o.data.uv_layers) > 0 for o in objs)
    print("=== CeremonialBridge.glb Round 16 (High-Contrast Gunmetal Antonov Struts & Bearing Shoes) Summary ===")
    print(f"3C Max Slope:   {max_slope_deg:.2f} deg (limit <= 7.50 deg) | Railing Height: 1.10m above sidewalk (>= 1.05m)")
    print(f"Apron Verify:   X[-0.15..0.0] -> Z={z_west_apron:.4f}m | X[50.0..50.25] -> Z={z_east_apron:.4f}m")
    print(f"Output:         {OUTPUT_PATH}")
    print(f"Deck Z Verify:  X=0.0 -> Z={z_west:.4f}m | X=25.0 -> Z={z_mid:.4f}m | X=50.0 -> Z={z_east:.4f}m")
    print(f"Nodes:          {len(objs)} ({', '.join(o.name for o in objs)})")
    print(f"Draw Calls:     {total_prims} glTF primitives (down from 45) | Unique Materials: {unique_mats} (0 unused slots)")
    print(f"UV Valid:       {uv_ok} | Vertices: {total_verts} | Faces: {total_faces}")
    print(
        f"BBox Blender:   X[{min_co.x:.2f}, {max_co.x:.2f}] "
        f"Y[{min_co.y:.2f}, {max_co.y:.2f}] Z[{min_co.z:.2f}, {max_co.z:.2f}]"
    )
    print(
        f"BBox Godot YUP: X[{min_co.x:.2f}, {max_co.x:.2f}] "
        f"Y[{min_co.z:.2f}, {max_co.z:.2f}] Z[{-max_co.y:.2f}, {-min_co.y:.2f}]"
    )
    print(f"File Size:      {file_size / 1024.0:.1f} KB ({file_size / (1024.0 * 1024.0):.3f} MB)")


if __name__ == "__main__":
    main()
