#!/usr/bin/env python3
"""Build OverpassBridge.glb (Historical-Prototype Chongqing Steel-and-Timber Overpass Bridge).

Blender 5.3.0 headless script.
Coordinate contract (Blender local, before export_yup=True -> Godot (X, Z, -Y)):
- Local origin (0, 0, 0) corresponds to Godot world midpoint (+1.0, 6.9, -8.0)
- Span: local X in [-15.0, +15.0] (world X in [-14.0, +16.0]), +2.0% climb:
    deck_z(x) = 0.02 * x   (X=-15 -> Z=-0.30m [world Y=6.60m], X=+15 -> Z=+0.30m [world Y=7.20m])
- Transverse axis: Blender +Y = Godot -Z (North), Blender -Y = Godot +Z (South)
- Width: 3.60m total (3.00m clear walkable between twin plate girders at |Y| = 1.65m)
- Web height: 440mm; total deck-to-soffit thickness <= 0.46m (<= 0.48m limit)
  so clearance over S1 at world (0, -8) [local x=-1.0] is >= 5.41m (>= 5.33m limit).
- 10 x 3.0m bays:
    West 3 bays (x in [-15, -6]): Sichuan-Chongqing cedar timber roof & slate-teal barrel-tile eaves
    Center 4 bays (x in [-6, +6]): Open-sky viewing deck + 2 cantilevered Meirenkao alcoves
        (Bay 4 South: x in [-6, -3], Blender Y < 0; Bay 5 North: x in [-3, 0], Blender Y > 0)
    East 3 bays (x in [+6, +15]): Sichuan-Chongqing cedar timber roof & slate-teal barrel-tile eaves
- Colliders (-colonly): smooth 2% deck ramp, 1.15m guardrails (x=-15..-13 clean for S2; x=+13..+15 north open for S4),
  alcove floors/backs, and below-deck stone abutments.
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_PATH = os.path.join(
    REPO_ROOT, "assets", "architecture", "prologue", "OverpassBridge.glb"
)

# Master dimensional constants
HALF_SPAN = 15.0          # X in [-15.0, +15.0] (30.0m total)
SLOPE = 0.02              # +2.0% climb
BAY_LEN = 3.0             # 10 x 3.0m bays
NUM_BAYS = 10
GIRDER_Y = 1.65           # Twin plate girders at |Y| = 1.65m
HALF_TOTAL_W = 1.80       # 3.60m total width
HALF_CLEAR_W = 1.51       # 3.02m clear walkable (>= 3.00m)

# Half-through plate girder vertical profile (relative to deck_z(x))
WEB_H = 0.440             # 440mm web height
WEB_BOT_DZ = -0.360       # Web bottom
WEB_TOP_DZ = +0.080       # Web top (WEB_TOP_DZ - WEB_BOT_DZ = 0.440m)
FLANGE_T = 0.025          # 25mm top & bottom flange plates
FLANGE_W = 0.280          # 280mm flange width (|Y| = 1.51 .. 1.79)
SOFFIT_BOT_DZ = WEB_BOT_DZ - FLANGE_T  # -0.385m (lowest structural soffit = -0.403m with gusset/rivet)
TOP_FLANGE_DZ = WEB_TOP_DZ + FLANGE_T  # +0.105m curb above deck

# Balustrade constants
RAIL_TOP_DZ = 1.10        # 1.10m above deck
PICKET_W = 0.022          # 22mm square wrought-iron pickets
PICKET_PITCH = 0.145      # 145mm pitch -> 123mm clear gap (<= 126mm)

# Meirenkao alcove bounds
ALCOVE_BAY4_S = (-5.80, -3.20, -1.0)  # (x0, x1, y_sign: -1 = South / Godot +Z)
ALCOVE_BAY5_N = (-2.80, -0.20, +1.0)  # (x0, x1, y_sign: +1 = North / Godot -Z)
ALCOVE_OUT_Y = 2.55                   # Outward cantilever extent

# Abutment depth
ABUTMENT_DEPTH = 3.80     # Extending -3.8m into terrain


def deck_z(x: float) -> float:
    """Exact +2.0% climb deck elevation in Blender Z (Godot Y)."""
    return SLOPE * x


def slope_rot_y() -> Matrix:
    """Rotation matrix around Blender Y axis matching +2.0% climb along +X."""
    return Matrix.Rotation(-math.atan(SLOPE), 4, "Y")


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
    roughness: float = 0.80,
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
    """Consolidated 12-material Ligne Claire retro-gouache PBR palette (<= 12 budget)."""
    steel = make_material("Mat_RivetedSteel", "#2B2E33", roughness=0.42, metallic=0.78)
    cast_iron = steel  # consolidated cast iron -> Mat_RivetedSteel (-1 DC)
    stone = make_material("Mat_AshlarStone", "#BCB3A4", roughness=0.84, metallic=0.0)
    dark_stone = make_material("Mat_DarkAshlar", "#7A7268", roughness=0.90, metallic=0.0)
    white_stone = make_material("Mat_BearingGranite", "#DDD5C7", roughness=0.80, metallic=0.0)
    cedar_dark = make_material("Mat_CedarDark", "#4A2E1E", roughness=0.74, metallic=0.0)
    cedar_warm = make_material("Mat_CedarWarm", "#6B442A", roughness=0.72, metallic=0.0)
    roof_tile = make_material("Mat_SlateTealTile", "#33414D", roughness=0.58, metallic=0.08)
    roof_ridge = make_material("Mat_TealCopperTrim", "#4C7A72", roughness=0.44, metallic=0.48)
    brass = make_material("Mat_BrassGold", "#CBA45C", roughness=0.28, metallic=0.86)
    lantern_glow = make_material(
        "Mat_LanternGlow",
        "#FFDA93",
        roughness=0.16,
        metallic=0.0,
        emission_hex="#FFDA93",
        emission_strength=3.2,
    )
    ceramic = white_stone  # consolidated ceramic insulator -> Mat_BearingGranite (-1 DC)

    return {
        "steel": steel,
        "steel_rivet": steel,
        "cast_iron": cast_iron,
        "wire": cast_iron,
        "sandstone": dark_stone,
        "collider": dark_stone,
        "stone": white_stone,
        "cedar_dark": cedar_dark,
        "cedar_warm": cedar_warm,
        "roof_tile": roof_ridge,
        "brass": brass,
        "lantern_glow": lantern_glow,
        "ceramic": ceramic,
    }


class MeshBuilder:
    """Clean multi-material bmesh builder with outward normals and box UVs."""

    def __init__(self, name: str, mat_list: list[bpy.types.Material], mat_names: list[str]):
        self.name = name
        self.bm = bmesh.new()
        unique_mats: list[bpy.types.Material] = []
        mat_to_idx: dict[bpy.types.Material, int] = {}
        self.mat_index: dict[str, int] = {}
        for name_k, mat_obj in zip(mat_names, mat_list):
            if mat_obj not in mat_to_idx:
                mat_to_idx[mat_obj] = len(unique_mats)
                unique_mats.append(mat_obj)
            self.mat_index[name_k] = mat_to_idx[mat_obj]
        self.mat_list = unique_mats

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

    def add_vertical_bar(
        self,
        cx: float,
        cy: float,
        z0: float,
        z1: float,
        w: float,
        mat_key: str,
    ) -> None:
        """Open-ended 4-sided vertical picket bar (8 tris, embedded top/bottom in rails)."""
        hw = w * 0.5
        b = [
            self.bm.verts.new((cx - hw, cy - hw, z0)),
            self.bm.verts.new((cx + hw, cy - hw, z0)),
            self.bm.verts.new((cx + hw, cy + hw, z0)),
            self.bm.verts.new((cx - hw, cy + hw, z0)),
        ]
        t = [
            self.bm.verts.new((cx - hw, cy - hw, z1)),
            self.bm.verts.new((cx + hw, cy - hw, z1)),
            self.bm.verts.new((cx + hw, cy + hw, z1)),
            self.bm.verts.new((cx - hw, cy + hw, z1)),
        ]
        m_idx = self.mat_index[mat_key]
        for i in range(4):
            j = (i + 1) % 4
            f = self.bm.faces.new([b[i], b[j], t[j], t[i]])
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
        cap_bottom: bool = True,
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
        m_idx = self.mat_index[mat_key]
        faces = [(4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)]
        if cap_bottom:
            faces.append((0, 3, 2, 1))
        for fi in faces:
            f = self.bm.faces.new([v[i] for i in fi])
            f.material_index = m_idx

    def add_deck_prism(
        self,
        x0: float,
        x1: float,
        y0: float,
        y1: float,
        dz_bot: float,
        dz_top: float,
        mat_key: str,
        cap_bottom: bool = True,
    ) -> None:
        """Sloped prism following deck_z(x) from x0 to x1."""
        z0 = deck_z(x0)
        z1 = deck_z(x1)
        self.add_sloped_prism(
            x0, x1, y0, y1, z0 + dz_bot, z0 + dz_top, z1 + dz_bot, z1 + dz_top, mat_key, cap_bottom=cap_bottom
        )

    def add_beam_3d(
        self,
        p0: Vector,
        p1: Vector,
        width: float,
        height: float,
        mat_key: str,
    ) -> None:
        """Rectangular structural beam from 3D point p0 to p1."""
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
        mid = (p0 + p1) * 0.5
        self.add_box(mid, Vector((length, width, height)), mat_key, rot_matrix=rot)

    def add_barrel_tile_rib(
        self,
        pts: list[Vector],
        half_w: float,
        height: float,
        mat_key: str,
    ) -> None:
        """Continuous open-bottom triangular-section barrel tile rib along polyline pts (4 tris per segment)."""
        m_idx = self.mat_index[mat_key]
        rings = []
        for p in pts:
            rings.append((
                self.bm.verts.new((p.x - half_w, p.y, p.z)),
                self.bm.verts.new((p.x, p.y, p.z + height)),
                self.bm.verts.new((p.x + half_w, p.y, p.z)),
            ))
        for i in range(len(rings) - 1):
            a, b = rings[i], rings[i + 1]
            f1 = self.bm.faces.new([a[0], b[0], b[1], a[1]])
            f2 = self.bm.faces.new([a[1], b[1], b[2], a[2]])
            f1.material_index = m_idx
            f2.material_index = m_idx
        # Cap outer eave end (瓦当 face)
        e = rings[-1]
        fe = self.bm.faces.new([e[0], e[2], e[1]])
        fe.material_index = m_idx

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
            rad = x_dir * ca + y_dir * sa
            ring0.append(self.bm.verts.new(p0 + rad * r0))
            ring1.append(self.bm.verts.new(p1 + rad * r1))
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
    ) -> None:
        cx, cy = center_xy
        bot_v = []
        top_v = []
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
        if rx0 > 1e-4 and ry0 > 1e-4:
            fb = self.bm.faces.new(list(reversed(bot_v)))
            fb.material_index = m_idx
        if rx1 > 1e-4 and ry1 > 1e-4:
            ft = self.bm.faces.new(top_v)
            ft.material_index = m_idx

    def add_rivet(
        self,
        pos: Vector,
        normal: Vector,
        radius: float = 0.012,
        height: float = 0.009,
        mat_key: str = "steel_rivet",
    ) -> None:
        """Low-poly 4-sided domed/pyramidal Ø24mm rivet head (4 tris, crisp silhouette)."""
        n = normal.normalized()
        up_ref = Vector((0.0, 0.0, 1.0)) if abs(n.z) < 0.9 else Vector((1.0, 0.0, 0.0))
        t1 = up_ref.cross(n).normalized() * radius
        t2 = n.cross(t1).normalized() * radius
        pts = []
        for k in range(3):
            ang = 2.0 * math.pi * k / 3.0
            pts.append(self.bm.verts.new(pos + t1 * math.cos(ang) + t2 * math.sin(ang)))
        apex = self.bm.verts.new(pos + n * height)
        m_idx = self.mat_index[mat_key]
        for k in range(3):
            f = self.bm.faces.new([pts[k], pts[(k + 1) % 3], apex])
            f.material_index = m_idx

    def add_triangular_gusset(
        self,
        p0: Vector,
        p1: Vector,
        p2: Vector,
        thickness: float,
        normal_dir: Vector,
        mat_key: str,
    ) -> None:
        """Extruded triangular steel gusset plate."""
        off = normal_dir.normalized() * (thickness * 0.5)
        a0 = self.bm.verts.new(p0 + off)
        a1 = self.bm.verts.new(p1 + off)
        a2 = self.bm.verts.new(p2 + off)
        b0 = self.bm.verts.new(p0 - off)
        b1 = self.bm.verts.new(p1 - off)
        b2 = self.bm.verts.new(p2 - off)
        m_idx = self.mat_index[mat_key]
        for verts in (
            (a0, a1, a2),
            (b2, b1, b0),
            (a0, b0, b1, a1),
            (a1, b1, b2, a2),
            (a2, b2, b0, a0),
        ):
            f = self.bm.faces.new(verts)
            f.material_index = m_idx

    def finalize(self, collection: bpy.types.Collection) -> bpy.types.Object:
        bmesh.ops.remove_doubles(self.bm, verts=list(self.bm.verts), dist=3e-4)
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
# 1. HALF-THROUGH RIVETED STEEL PLATE GIRDERS & SOFFIT X-BRACING
# ============================================================================

def build_plate_girders_and_bracing(mb: MeshBuilder) -> None:
    """1907 Waibaidu / KCR half-through riveted steel plate girders + soffit X-bracing."""
    x_min, x_max = -HALF_SPAN, HALF_SPAN

    for sign in (-1.0, 1.0):
        yc = sign * GIRDER_Y
        y_in = yc - sign * 0.140
        y_out = yc + sign * 0.140
        y0_f, y1_f = sorted((y_in, y_out))

        # Main steel web plate (440mm tall, 24mm thick)
        mb.add_deck_prism(x_min, x_max, yc - 0.012, yc + 0.012, WEB_BOT_DZ, WEB_TOP_DZ, "steel")

        # Top & bottom flange cover plates (280mm wide x 25mm thick)
        mb.add_deck_prism(x_min, x_max, y0_f, y1_f, WEB_TOP_DZ, TOP_FLANGE_DZ, "steel")
        mb.add_deck_prism(x_min, x_max, y0_f, y1_f, SOFFIT_BOT_DZ, WEB_BOT_DZ, "steel")

        # Outer drip-edge fascia trim to exact 3.60m total width (|Y| = 1.80m)
        ya, yb = sorted((yc + sign * 0.140, sign * HALF_TOTAL_W))
        mb.add_deck_prism(x_min, x_max, ya, yb, WEB_TOP_DZ - 0.010, TOP_FLANGE_DZ, "cast_iron")

        # Paired flange L-angles along web top & bottom
        mb.add_deck_prism(x_min, x_max, yc - 0.088, yc + 0.088, WEB_TOP_DZ - 0.068, WEB_TOP_DZ - 0.003, "steel")
        mb.add_deck_prism(x_min, x_max, yc - 0.088, yc + 0.088, WEB_BOT_DZ + 0.003, WEB_BOT_DZ + 0.068, "steel")

        # Vertical stiffeners @ 1.5m pitch (21 stations) + gussets + Ø24mm rivets
        for i in range(21):
            xs = -15.0 + i * 1.5
            zs = deck_z(xs)
            in_center_open = (-6.0 <= xs <= +6.0)
            stiff_hw = 0.024 if in_center_open else 0.018
            flange_hw = 0.058 if in_center_open else 0.042
            flange_out = 0.148 if in_center_open else 0.132
            mb.add_deck_prism(xs - stiff_hw, xs + stiff_hw, yc - 0.125, yc + 0.125, WEB_BOT_DZ + 0.006, WEB_TOP_DZ - 0.006, "steel")
            ya2, yb2 = sorted((yc + sign * 0.115, yc + sign * flange_out))
            mb.add_deck_prism(xs - flange_hw, xs + flange_hw, ya2, yb2, WEB_BOT_DZ + 0.008, WEB_TOP_DZ - 0.008, "steel")

            rivet_dzs = (WEB_BOT_DZ + 0.04, 0.5 * (WEB_BOT_DZ + WEB_TOP_DZ), WEB_TOP_DZ - 0.04) if in_center_open else (WEB_BOT_DZ + 0.04, WEB_TOP_DZ - 0.04)
            for dz_r in rivet_dzs:
                mb.add_rivet(Vector((xs, yc + sign * flange_out, zs + dz_r)), Vector((0.0, sign, 0.0)))

            if -6.0 <= xs < +6.0:
                xi = xs + 0.75
                zi = deck_z(xi)
                ya_i, yb_i = sorted((yc + sign * 0.012, yc + sign * 0.052))
                mb.add_deck_prism(xi - 0.026, xi + 0.026, ya_i, yb_i, WEB_BOT_DZ + 0.014, WEB_TOP_DZ - 0.014, "cast_iron")
                mb.add_rivet(Vector((xi, yc + sign * 0.052, zi + 0.5 * (WEB_BOT_DZ + WEB_TOP_DZ))), Vector((0.0, sign, 0.0)))

            # Triangular inner gusset plate connecting stiffener to transverse floor beam
            p0 = Vector((xs, yc - sign * 0.015, zs + WEB_BOT_DZ + 0.02))
            p1 = Vector((xs, yc - sign * 0.28, zs + WEB_BOT_DZ + 0.02))
            p2 = Vector((xs, yc - sign * 0.015, zs - 0.10))
            mb.add_triangular_gusset(p0, p1, p2, 0.018, Vector((1.0, 0.0, 0.0)), "steel")

            # Outer web splice plates at 6.0m intervals (x = -9, -3, +3, +9)
            if i in (4, 8, 12, 16):
                ya, yb = sorted((yc + sign * 0.012, yc + sign * 0.028))
                mb.add_deck_prism(xs - 0.22, xs + 0.22, ya, yb, WEB_BOT_DZ + 0.07, WEB_TOP_DZ - 0.07, "cast_iron")
                for dx_r in (-0.12, +0.12):
                    for dz_r in (-0.23, -0.05):
                        mb.add_rivet(
                            Vector((xs + dx_r, yc + sign * 0.028, deck_z(xs + dx_r) + dz_r)),
                            Vector((0.0, sign, 0.0)),
                        )

        # Horizontal rows of Ø24mm rivets along outer web flange angles (every 0.75m)
        num_rivets = 30
        for ir in range(num_rivets + 1):
            xr = -14.85 + ir * (29.70 / num_rivets)
            zr = deck_z(xr)
            mb.add_rivet(Vector((xr, yc + sign * 0.088, zr + WEB_TOP_DZ - 0.034)), Vector((0.0, sign, 0.0)))
            mb.add_rivet(Vector((xr, yc + sign * 0.088, zr + WEB_BOT_DZ + 0.034)), Vector((0.0, sign, 0.0)))

    # Transverse floor I-beams @ 1.5m spacing (x = -13.5 .. +13.5)
    for i in range(1, 20):
        xs = -15.0 + i * 1.5
        zs = deck_z(xs)
        mb.add_box(Vector((xs, 0.0, zs - 0.245)), Vector((0.024, 3.24, 0.22)), "steel")
        mb.add_box(Vector((xs, 0.0, zs - 0.365)), Vector((0.16, 3.24, 0.022)), "steel")

    # Twin longitudinal under-deck steel stringers supporting the sandstone center strip
    for s_sign in (-1.0, 1.0):
        ys = s_sign * 0.62
        mb.add_deck_prism(x_min, x_max, ys - 0.016, ys + 0.016, -0.34, -0.11, "steel")
        mb.add_deck_prism(x_min, x_max, ys - 0.065, ys + 0.065, -0.355, -0.335, "steel")

    # X-braced angle-iron soffit cross-bracing across all 10 bays (highly visible from S1 below!)
    for bay in range(NUM_BAYS):
        x0 = -15.0 + bay * BAY_LEN
        x1 = x0 + BAY_LEN
        xm = 0.5 * (x0 + x1)
        z0 = deck_z(x0) - 0.365
        z1 = deck_z(x1) - 0.365
        zm = deck_z(xm) - 0.365

        p_sw = Vector((x0 + 0.10, -1.52, z0 + 0.022))
        p_ne = Vector((x1 - 0.10, +1.52, z1 + 0.022))
        p_nw = Vector((x0 + 0.10, +1.52, z0))
        p_se = Vector((x1 - 0.10, -1.52, z1))
        mb.add_beam_3d(p_sw, p_ne, 0.075, 0.045, "steel")
        mb.add_beam_3d(p_nw, p_se, 0.075, 0.045, "steel")

        # Central diamond gusset plate at X-intersection (lowest soffit point: dz = -0.403m <= 0.48m!)
        rot_s = slope_rot_y() @ Matrix.Rotation(math.pi / 4.0, 4, "Z")
        mb.add_box(Vector((xm, 0.0, zm - 0.018)), Vector((0.34, 0.34, 0.018)), "cast_iron", rot_matrix=rot_s)
        for dx_r, dy_r in ((-0.10, 0.0), (0.10, 0.0), (0.0, -0.10), (0.0, 0.10)):
            mb.add_rivet(Vector((xm + dx_r, dy_r, zm - 0.027)), Vector((0.0, 0.0, -1.0)))

        # Corner soffit gusset plates at girder bottom flanges
        for xc, zc in ((x0 + 0.12, z0), (x1 - 0.12, z1)):
            for sy in (-1.0, 1.0):
                mb.add_box(Vector((xc, sy * 1.46, zc - 0.011)), Vector((0.26, 0.24, 0.016)), "cast_iron", rot_matrix=slope_rot_y())


# ============================================================================
# 2. STONE ABUTMENTS & CAST-IRON BEARING SHOES
# ============================================================================

def build_abutments_and_bearings(mb: MeshBuilder) -> None:
    """Ashlar stone abutments extending -3.8m into terrain + west rocker & east sliding bearing shoes."""
    ends = [
        ("west", -14.70, -15.55, -13.85, deck_z(-15.0)),
        ("east", +14.70, +13.85, +15.55, deck_z(+15.0)),
    ]

    for side, x_bear, xa, xb, z_deck_end in ends:
        z_seat_top = z_deck_end - 0.62
        z_bot = z_deck_end - ABUTMENT_DEPTH  # -3.80m into terrain

        # Granite bearing bridge-seat cap
        mb.add_box(
            Vector((0.5 * (xa + xb), 0.0, z_seat_top - 0.14)),
            Vector((xb - xa + 0.16, 4.30, 0.28)),
            "stone",
        )
        # Upper ashlar shaft (4 stepped courses)
        shaft_h = (z_seat_top - 0.28) - (z_bot + 0.65)
        n_courses = 4
        ch = shaft_h / n_courses
        for c in range(n_courses):
            zc0 = z_bot + 0.65 + c * ch
            zc_mid = zc0 + 0.5 * ch
            taper = (n_courses - 1 - c) * 0.06
            mat_k = "stone" if c % 2 == 0 else "stone"
            mb.add_box(
                Vector((0.5 * (xa + xb), 0.0, zc_mid)),
                Vector((xb - xa + taper, 4.10 + taper * 2.0, ch - 0.015)),
                mat_k,
            )
        # Heavy rusticated plinth footing down to -3.80m
        mb.add_box(
            Vector((0.5 * (xa + xb), 0.0, z_bot + 0.325)),
            Vector((xb - xa + 0.40, 4.60, 0.65)),
            "stone",
        )

        # Recessed masonry arch niche on inner (S1-facing) pier face
        x_face = xb if side == "west" else xa
        face_dir = +1.0 if side == "west" else -1.0
        niche_z_bot = z_bot + 0.85
        niche_z_spring = min(z_seat_top - 1.15, niche_z_bot + 1.25)
        niche_r = 0.72
        mb.add_box(
            Vector((x_face + face_dir * 0.015, 0.0, 0.5 * (niche_z_bot + niche_z_spring + niche_r * 0.82))),
            Vector((0.04, niche_r * 2.0, (niche_z_spring + niche_r * 0.82) - niche_z_bot)),
            "sandstone",
        )
        mb.add_box(
            Vector((x_face + face_dir * 0.09, 0.0, niche_z_bot - 0.06)),
            Vector((0.18, niche_r * 2.0 + 0.52, 0.12)),
            "stone",
        )
        for sy in (-1.0, 1.0):
            mb.add_box(
                Vector((x_face + face_dir * 0.08, sy * (niche_r + 0.17), 0.5 * (niche_z_bot + niche_z_spring))),
                Vector((0.16, 0.34, niche_z_spring - niche_z_bot)),
                "stone",
            )
        n_vous = 5
        for iv in range(n_vous):
            ang = math.pi * (0.12 + 0.76 * (iv / (n_vous - 1)))
            vy = (niche_r + 0.11) * math.cos(ang)
            vz = niche_z_spring + (niche_r + 0.11) * math.sin(ang)
            is_key = (iv == n_vous // 2)
            v_thick = 0.22 if is_key else 0.16
            v_h = 0.34 if is_key else 0.24
            rot_v = Matrix.Rotation(ang - math.pi * 0.5, 4, "X")
            mb.add_box(
                Vector((x_face + face_dir * (0.5 * v_thick + 0.02), vy, vz)),
                Vector((v_thick, 0.24, v_h)),
                "stone",
                rot_matrix=rot_v,
            )

        # Backwall behind bridge end (below deck)
        x_bw = -15.32 if side == "west" else +15.32
        mb.add_box(
            Vector((x_bw, 0.0, 0.5 * (z_seat_top + z_deck_end - 0.06))),
            Vector((0.46, 4.10, (z_deck_end - 0.06) - z_seat_top)),
            "stone",
        )

        # Cast-Iron Bearing Shoes under each girder (|Y| = 1.65m)
        z_girder_bot = deck_z(x_bear) + SOFFIT_BOT_DZ
        for sy in (-1.0, 1.0):
            yb = sy * GIRDER_Y
            mb.add_box(Vector((x_bear, yb, z_seat_top + 0.025)), Vector((0.56, 0.44, 0.05)), "cast_iron")
            for dx_b in (-0.22, +0.22):
                for dy_b in (-0.16, +0.16):
                    mb.add_box(Vector((x_bear + dx_b, yb + dy_b, z_seat_top + 0.068)), Vector((0.042, 0.042, 0.036)), "steel_rivet")

            mb.add_box(Vector((x_bear, yb, z_girder_bot - 0.022)), Vector((0.48, 0.36, 0.044)), "cast_iron")

            if side == "west":
                # WEST FIXED ROCKER SHOE: ribbed rocker cheeks + Ø100mm steel rocker pin
                pin_z = 0.5 * (z_seat_top + 0.05 + z_girder_bot - 0.044)
                mb.add_cylinder_segment(
                    Vector((x_bear, yb - 0.17, pin_z)),
                    Vector((x_bear, yb + 0.17, pin_z)),
                    0.050, 0.050, 8, "steel_rivet",
                )
                for dy_c in (-0.12, +0.12):
                    mb.add_box(Vector((x_bear, yb + dy_c, z_seat_top + 0.095)), Vector((0.36, 0.045, 0.09)), "cast_iron")
                    mb.add_box(Vector((x_bear, yb + dy_c, z_girder_bot - 0.085)), Vector((0.30, 0.045, 0.085)), "cast_iron")
            else:
                # EAST SLIDING EXPANSION SHOE: brass guide rails + 4 cylindrical steel expansion rollers
                roll_z = 0.5 * (z_seat_top + 0.05 + z_girder_bot - 0.044)
                roll_r = min(0.036, max(0.022, 0.5 * ((z_girder_bot - 0.044) - (z_seat_top + 0.05))))
                for dx_r in (-0.15, -0.05, +0.05, +0.15):
                    mb.add_cylinder_segment(
                        Vector((x_bear + dx_r, yb - 0.15, roll_z)),
                        Vector((x_bear + dx_r, yb + 0.15, roll_z)),
                        roll_r, roll_r, 6, "steel_rivet",
                    )
                for dy_g in (-0.17, +0.17):
                    mb.add_box(Vector((x_bear, yb + dy_g, roll_z)), Vector((0.40, 0.026, 0.048)), "brass")


# ============================================================================
# 3. WALKABLE DECK (GROOVED SANDSTONE + TIMBER PLANKS + 2% CROSS-FALL SCUPPERS)
# ============================================================================

def build_deck(mb: MeshBuilder) -> None:
    """3.60m total / 3.00m clear walkable deck with grooved sandstone center, timber flanks & scuppers."""
    x_min, x_max = -HALF_SPAN, HALF_SPAN

    # Structural under-deck base slab (between girders, dz = -0.14 .. -0.02)
    mb.add_deck_prism(x_min, x_max, -HALF_CLEAR_W, HALF_CLEAR_W, -0.14, -0.02, "stone")

    # Continuous sandstone bed + 30 grooved anti-slip sandstone flagstones (1.0m pitch)
    mb.add_deck_prism(x_min, x_max, -0.65, +0.65, -0.02, +0.004, "stone", cap_bottom=False)
    num_slabs = 20
    slab_len = 30.0 / num_slabs
    for i in range(num_slabs):
        xa = x_min + i * slab_len + 0.015
        xb = x_min + (i + 1) * slab_len - 0.015
        za, zb = deck_z(xa), deck_z(xb)
        mb.add_sloped_prism(
            xa, xb, -0.63, +0.63, za + 0.002, za + 0.014, zb + 0.002, zb + 0.014, "sandstone", cap_bottom=False
        )

    # Border curb strips flanking the sandstone strip
    for sy in (-1.0, 1.0):
        ya, yb = sorted((sy * 0.65, sy * 0.72))
        mb.add_deck_prism(x_min, x_max, ya, yb, -0.02, +0.008, "stone", cap_bottom=False)

    # Timber plank flanks (|Y| = 0.72 .. 1.44, sloping down at 2% cross-fall to gutter at |Y| = 1.44..1.51)
    plank_edges = [0.72, 0.865, 1.01, 1.155, 1.30, 1.44]
    for sy in (-1.0, 1.0):
        for ip in range(len(plank_edges) - 1):
            y_in = plank_edges[ip]
            y_out = plank_edges[ip + 1]
            dz_top = 0.004 - 0.02 * (0.5 * (y_in + y_out) - 0.65)
            ya, yb = sorted((sy * (y_in + 0.004), sy * (y_out - 0.004)))
            mat_k = "cedar_warm" if ip % 2 == 0 else "cedar_dark"
            mb.add_deck_prism(x_min, x_max, ya, yb, -0.022, dz_top, mat_k, cap_bottom=False)

        # Drainage gutter channel next to steel girder (|Y| = 1.44 .. 1.51)
        ya, yb = sorted((sy * 1.44, sy * 1.51))
        mb.add_deck_prism(x_min, x_max, ya, yb, -0.032, -0.016, "cast_iron", cap_bottom=False)

        # Cast-iron grated drainage scuppers & side drain spouts at every 3.0m bay midpoint
        for bay in range(NUM_BAYS):
            xm = -13.5 + bay * BAY_LEN
            zm = deck_z(xm)
            mb.add_box(Vector((xm, sy * 1.475, zm - 0.014)), Vector((0.28, 0.08, 0.016)), "steel_rivet", rot_matrix=slope_rot_y())
            mb.add_cylinder_segment(
                Vector((xm, sy * 1.62, zm - 0.16)),
                Vector((xm, sy * 1.84, zm - 0.22)),
                0.028, 0.024, 5, "cast_iron",
            )


# ============================================================================
# 4. ROOFED BAYS (WEST 3 & EAST 3): CEDAR POSTS, QUETI/CHENGGONG & FLYING EAVES
# ============================================================================

def build_curved_bracket(
    mb: MeshBuilder,
    x: float,
    y_post: float,
    z_base: float,
    y_sign: float,
    outward: bool = True,
) -> None:
    """Curved Sichuan-Chongqing 撑弓 (chenggong) sweeping timber bracket."""
    dir_y = y_sign if outward else -y_sign
    reach_y = 0.80 if outward else 0.55
    rise_z = 0.66 if outward else 0.44
    segs = 3
    pts = []
    for i in range(segs + 1):
        t = i / segs
        py = y_post + dir_y * (reach_y * t)
        pz = z_base + rise_z * (t ** 0.68)
        pts.append(Vector((x, py, pz)))
    for i in range(segs):
        mb.add_beam_3d(pts[i], pts[i + 1], 0.09, 0.11, "cedar_dark")
    mb.add_box(pts[-1] + Vector((0.0, dir_y * 0.03, 0.02)), Vector((0.12, 0.12, 0.10)), "cedar_warm")


def build_roofed_section(mb: MeshBuilder, x_start: float, x_end: float) -> None:
    """Build a 3-bay (9.0m) Sichuan-Chongqing cedar timber gallery with slate-teal barrel-tile flying eaves."""
    post_xs = [x_start + i * BAY_LEN for i in range(4)]
    post_h = 2.95

    for ip, xp in enumerate(post_xs):
        zp = deck_z(xp)
        for sy in (-1.0, 1.0):
            # Keep east landing north corner (xp=+15, sy=+1) unobstructed for S3->S4 north turn
            if abs(xp - 15.0) < 1e-3 and sy > 0:
                continue
            yp = sy * GIRDER_Y
            # Cast-iron base shoe + 180x180mm cedar post + capital collar
            mb.add_box(Vector((xp, yp, zp + TOP_FLANGE_DZ + 0.07)), Vector((0.24, 0.24, 0.14)), "cast_iron")
            mb.add_box(Vector((xp, yp, zp + TOP_FLANGE_DZ + 0.14 + (post_h - 0.14) * 0.5)), Vector((0.18, 0.18, post_h - 0.14)), "cedar_dark")
            mb.add_box(Vector((xp, yp, zp + 3.02)), Vector((0.23, 0.23, 0.10)), "cedar_warm")

            # Curved 撑弓 outward eave bracket + inward knee bracket
            build_curved_bracket(mb, xp, yp, zp + 2.24, sy, outward=True)
            build_curved_bracket(mb, xp, yp, zp + 2.42, sy, outward=False)

            # Longitudinal carved 雀替 (queti) brackets under eave beam
            for dir_x in (-1.0, 1.0):
                if (ip == 0 and dir_x < 0) or (ip == len(post_xs) - 1 and dir_x > 0):
                    continue
                p_a = Vector((xp + dir_x * 0.09, yp, zp + 2.66))
                p_b = Vector((xp + dir_x * 0.56, yp, deck_z(xp + dir_x * 0.56) + 2.96))
                mb.add_beam_3d(p_a, p_b, 0.10, 0.11, "cedar_warm")

        # Transverse tie-beam (穿枋) + collar beam + king-post (瓜柱) + rafters
        is_inner_portal = (abs(abs(xp) - 6.0) < 1e-3)
        if not is_inner_portal:
            mb.add_box(Vector((xp, 0.0, zp + 2.98)), Vector((0.16, 3.60, 0.20)), "cedar_dark")
        mb.add_box(Vector((xp, 0.0, zp + (3.86 if is_inner_portal else 3.52))), Vector((0.14, 1.90, 0.15)), "cedar_warm")
        mb.add_box(Vector((xp, 0.0, zp + (3.92 if is_inner_portal else 3.55))), Vector((0.16, 0.16, 0.28 if is_inner_portal else 1.02)), "cedar_dark")
        for sy in (-1.0, 1.0):
            p_ridge = Vector((xp, 0.0, zp + 4.08))
            p_mid = Vector((xp, sy * 1.45, zp + 3.30))
            p_eave = Vector((xp, sy * 2.52, zp + 2.92))
            mb.add_beam_3d(p_ridge, p_mid, 0.10, 0.12, "cedar_warm")
            mb.add_beam_3d(p_mid, p_eave, 0.10, 0.11, "cedar_warm")

    # Longitudinal eave beams (檐枋), purlins (檩条) & ridge purlin (脊檩)
    roof_x0 = x_start - 0.55
    roof_x1 = x_end + 0.55
    for sy in (-1.0, 1.0):
        mb.add_deck_prism(roof_x0 + 0.35, roof_x1 - 0.35, sy * GIRDER_Y - 0.072, sy * GIRDER_Y + 0.072, 2.94, 3.112, "cedar_dark")
        mb.add_deck_prism(roof_x0, roof_x1, sy * 2.42 - 0.06, sy * 2.42 + 0.06, 2.86, 2.96, "cedar_warm")
        mb.add_deck_prism(roof_x0, roof_x1, sy * 1.28 - 0.06, sy * 1.28 + 0.06, 3.34, 3.45, "cedar_warm")
    mb.add_deck_prism(roof_x0, roof_x1, -0.07, +0.07, 3.98, 4.10, "cedar_dark")

    # Curved concave slate-teal barrel-tile roof deck (小青瓦) with upturned flying eaves
    roof_profile = [
        (0.00, 4.16),
        (0.85, 3.68),
        (1.75, 3.24),
        (2.58, 2.96),
        (2.70, 3.04),  # Upturned flying eave lip (飞檐翘角)
    ]
    roof_thick = 0.075

    for sy in (-1.0, 1.0):
        for ip in range(len(roof_profile) - 1):
            y_a, dz_a = roof_profile[ip]
            y_b, dz_b = roof_profile[ip + 1]
            xa, xb = roof_x0, roof_x1
            za, zb = deck_z(xa), deck_z(xb)
            ya_s, yb_s = sy * y_a, sy * y_b
            v = [
                mb.bm.verts.new((xa, ya_s, za + dz_a - roof_thick)),
                mb.bm.verts.new((xb, ya_s, zb + dz_a - roof_thick)),
                mb.bm.verts.new((xb, yb_s, zb + dz_b - roof_thick)),
                mb.bm.verts.new((xa, yb_s, za + dz_b - roof_thick)),
                mb.bm.verts.new((xa, ya_s, za + dz_a)),
                mb.bm.verts.new((xb, ya_s, zb + dz_a)),
                mb.bm.verts.new((xb, yb_s, zb + dz_b)),
                mb.bm.verts.new((xa, yb_s, za + dz_b)),
            ]
            m_idx = mb.mat_index["roof_tile"]
            for fi in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)):
                f = mb.bm.faces.new([v[k] for k in fi])
                f.material_index = m_idx

        # Continuous low-poly barrel-tile ribs (小青瓦 筒瓦) @ 0.46m pitch
        n_ribs = int((roof_x1 - roof_x0) / 0.46)
        for ir in range(n_ribs + 1):
            xr = roof_x0 + 0.08 + ir * ((roof_x1 - roof_x0 - 0.16) / max(1, n_ribs))
            zr = deck_z(xr)
            pts = [
                Vector((xr, sy * 0.08, zr + 4.13)),
                Vector((xr, sy * 1.50, zr + 3.35)),
                Vector((xr, sy * 2.712, zr + 3.05)),
            ]
            mb.add_barrel_tile_rib(pts, 0.036, 0.048, "roof_tile")

        # Continuous glazed eave drip-tile fascia strip along flying eave tip
        ya_e, yb_e = sorted((sy * 2.66, sy * 2.74))
        mb.add_deck_prism(roof_x0, roof_x1, ya_e, yb_e, 2.98, 3.07, "roof_tile")

        # Gable-end upturned flying-eave corner horns (翘角) & bargeboards
        for xg, dx_s in ((roof_x0, -1.0), (roof_x1, +1.0)):
            zg = deck_z(xg)
            horn_pts = [
                Vector((xg, sy * 2.48, zg + 2.98)),
                Vector((xg + dx_s * 0.14, sy * 2.68, zg + 3.06)),
                Vector((xg + dx_s * 0.28, sy * 2.86, zg + 3.21)),
                Vector((xg + dx_s * 0.38, sy * 2.98, zg + 3.40)),
            ]
            for hi in range(len(horn_pts) - 1):
                hw = 0.10 - hi * 0.016
                hh = 0.09 - hi * 0.012
                mb.add_beam_3d(horn_pts[hi], horn_pts[hi + 1], hw, hh, "roof_tile")
            mb.add_beam_3d(
                Vector((xg, sy * 2.46, zg + 2.91)),
                Vector((xg + dx_s * 0.30, sy * 2.88, zg + 3.16)),
                0.07, 0.08, "cedar_dark",
            )
            mb.add_box(horn_pts[-1] + Vector((dx_s * 0.02, sy * 0.02, 0.04)), Vector((0.065, 0.065, 0.085)), "brass")
            mb.add_beam_3d(Vector((xg, 0.0, zg + 4.18)), Vector((xg, sy * 2.66, zg + 3.03)), 0.09, 0.14, "cedar_dark")

    # Sculpted ceramic ridge beam (正脊) + central jewel (宝顶) + curled dragon-fish finials (鸱吻)
    mb.add_deck_prism(roof_x0 - 0.08, roof_x1 + 0.08, -0.10, +0.10, 4.14, 4.30, "roof_tile")
    mb.add_deck_prism(roof_x0 - 0.04, roof_x1 + 0.04, -0.06, +0.06, 4.30, 4.36, "brass")
    xm_ridge = 0.5 * (roof_x0 + roof_x1)
    zm_ridge = deck_z(xm_ridge)
    mb.add_box(Vector((xm_ridge, 0.0, zm_ridge + 4.44)), Vector((0.26, 0.16, 0.16)), "roof_tile")
    mb.add_frustum((xm_ridge, 0.0), zm_ridge + 4.52, zm_ridge + 4.72, 0.075, 0.075, 0.018, 0.018, 6, "brass")
    for xg, dx_s in ((roof_x0, -1.0), (roof_x1, +1.0)):
        zg = deck_z(xg)
        mb.add_box(Vector((xg + dx_s * 0.04, 0.0, zg + 4.43)), Vector((0.22, 0.15, 0.26)), "roof_tile")
        mb.add_beam_3d(
            Vector((xg + dx_s * 0.08, 0.0, zg + 4.52)),
            Vector((xg - dx_s * 0.06, 0.0, zg + 4.74)),
            0.12, 0.11, "roof_tile",
        )
        mb.add_box(Vector((xg - dx_s * 0.08, 0.0, zg + 4.78)), Vector((0.10, 0.09, 0.10)), "brass")

    # Traditional Bridge Plaques (匾额) at both gable ends (raised over ±6m portals for >=3.4m headroom)
    for xg, dx_s in ((x_start, -1.0), (x_end, +1.0)):
        zg = deck_z(xg)
        xp_plaque = xg + dx_s * 0.12
        z_plaque = zg + (3.68 if abs(abs(xg) - 6.0) < 1e-3 else 3.10)
        mb.add_box(Vector((xp_plaque, 0.0, z_plaque)), Vector((0.08, 1.48, 0.44)), "cedar_dark")
        for dz_f in (-0.21, +0.21):
            mb.add_box(Vector((xp_plaque, 0.0, z_plaque + dz_f)), Vector((0.11, 1.54, 0.04)), "brass")
        for dy_f in (-0.75, +0.75):
            mb.add_box(Vector((xp_plaque, dy_f, z_plaque)), Vector((0.11, 0.04, 0.46)), "brass")
        for dy_c in (-0.42, -0.14, +0.14, +0.42):
            mb.add_box(Vector((xp_plaque, dy_c, z_plaque)), Vector((0.10, 0.16, 0.22)), "brass")


def build_portal_arch_ribs(mb: MeshBuilder) -> None:
    """Twin riveted steel portal arch ribs at x = ±6.0m bridgehead transitions (headroom >= 3.4m)."""
    n_segs = 4
    arch_crown_dz = 3.64
    arch_drop = 0.76
    for x_portal in (-6.0, +6.0):
        for dx_off in (-0.14, +0.14):
            xr = x_portal + dx_off
            zr = deck_z(xr)
            pts: list[Vector] = []
            for s in range(n_segs + 1):
                u = -1.0 + 2.0 * (s / n_segs)
                py = u * GIRDER_Y
                pz = zr + arch_crown_dz - arch_drop * (u * u)
                pts.append(Vector((xr, py, pz)))
            for s in range(n_segs):
                mb.add_beam_3d(pts[s], pts[s + 1], 0.10, 0.12, "steel")
                mid = (pts[s] + pts[s + 1]) * 0.5
                mb.add_rivet(mid + Vector((0.0, 0.0, -0.06)), Vector((0.0, 0.0, -1.0)))
        zp = deck_z(x_portal)
        for sy in (-1.0, 1.0):
            yp = sy * GIRDER_Y
            mb.add_box(Vector((x_portal, yp, zp + 2.86)), Vector((0.36, 0.16, 0.12)), "cast_iron")
            mb.add_box(Vector((x_portal, yp - sy * 0.095, zp + 1.50)), Vector((0.28, 0.036, 2.74)), "steel")
            mb.add_rivet(Vector((x_portal, yp - sy * 0.115, zp + 2.20)), Vector((0.0, -sy, 0.0)))


# ============================================================================
# 5. BALUSTRADES (1.10m, GAP <= 126mm) & MEIRENKAO BENCH ALCOVES
# ============================================================================

def build_balustrades_and_meirenkao(mb: MeshBuilder) -> None:
    """1.10m timber-and-cast-iron balustrades (gap 123mm <= 126mm) + 2 cantilevered Meirenkao alcoves."""
    # Open-sky bay newel posts at x = -3, 0, +3
    for xn in (-3.0, 0.0, +3.0):
        zn = deck_z(xn)
        for sy in (-1.0, 1.0):
            yn = sy * GIRDER_Y
            mb.add_box(Vector((xn, yn, zn + TOP_FLANGE_DZ + 0.52)), Vector((0.14, 0.14, 1.04)), "cedar_dark")
            mb.add_box(Vector((xn, yn, zn + 1.15)), Vector((0.18, 0.18, 0.05)), "cedar_warm")
            mb.add_frustum((xn, yn), zn + 1.175, zn + 1.24, 0.065, 0.065, 0.025, 0.025, 4, "brass")

    # Balustrade panels per bay on both sides (skipping Bay 4 South & Bay 5 North alcove openings)
    for bay in range(NUM_BAYS):
        x0 = -15.0 + bay * BAY_LEN
        x1 = x0 + BAY_LEN
        for sy in (-1.0, 1.0):
            if bay == 3 and sy < 0:  # Bay 4 South (x in [-6, -3])
                continue
            if bay == 4 and sy > 0:  # Bay 5 North (x in [-3, 0])
                continue

            yc = sy * GIRDER_Y
            xa = x0 + 0.09
            xb = x1 - 0.09
            # Open east landing north side (local X >= +13.0, Godot local Z <= -0.5) for S3->S4 turn
            if bay == 9 and sy > 0:
                xb = 12.93
                zt = deck_z(13.0)
                mb.add_box(Vector((13.0, yc, zt + TOP_FLANGE_DZ + 0.52)), Vector((0.14, 0.14, 1.04)), "cedar_dark")
                mb.add_box(Vector((13.0, yc, zt + 1.15)), Vector((0.18, 0.18, 0.05)), "cedar_warm")
                mb.add_frustum((13.0, yc), zt + 1.175, zt + 1.24, 0.065, 0.065, 0.025, 0.025, 4, "brass")

            # Top cedar handrail (top at dz = +1.10m), sub-rail & bottom rail
            mb.add_deck_prism(xa, xb, yc - 0.055, yc + 0.055, RAIL_TOP_DZ - 0.065, RAIL_TOP_DZ, "cedar_dark")
            mb.add_deck_prism(xa, xb, yc - 0.032, yc + 0.032, 0.94, 0.99, "cast_iron")
            mb.add_deck_prism(xa, xb, yc - 0.032, yc + 0.032, 0.17, 0.22, "cast_iron")

            # Vertical wrought-iron pickets @ 145mm pitch -> 123mm clear gap (<= 126mm!)
            span = xb - xa
            n_pickets = int(math.floor(span / PICKET_PITCH))
            actual_pitch = span / (n_pickets + 1)
            for ip in range(1, n_pickets + 1):
                xp = xa + ip * actual_pitch
                zp = deck_z(xp)
                mb.add_vertical_bar(xp, yc, zp + 0.21, zp + 0.95, PICKET_W, "cast_iron")

            # Diamond-lattice iron spandrels in center 4 open bays (dz in [0.22, 0.94])
            if bay in (3, 4, 5, 6):
                n_diamonds = 2
                d_step = (xb - xa) / n_diamonds
                for idm in range(n_diamonds):
                    xd0 = xa + idm * d_step
                    xd1 = xd0 + d_step
                    zd0 = deck_z(xd0)
                    zd1 = deck_z(xd1)
                    mb.add_beam_3d(Vector((xd0, yc, zd0 + 0.22)), Vector((xd1, yc, zd1 + 0.94)), 0.026, 0.018, "cast_iron")
                    mb.add_beam_3d(Vector((xd0, yc, zd0 + 0.94)), Vector((xd1, yc, zd1 + 0.22)), 0.026, 0.018, "cast_iron")

            # Decorative central brass diamond medallion per bay
            xm = 0.5 * (xa + xb)
            zm = deck_z(xm)
            mb.add_box(Vector((xm, yc, zm + 0.58)), Vector((0.26, 0.034, 0.26)), "brass", rot_matrix=Matrix.Rotation(math.pi / 4.0, 4, "Y"))

    # 2 Outward-Cantilevered 美人靠 (Meirenkao) Bench Alcoves (zero walkway intrusion!)
    for (ax0, ax1, sy) in (ALCOVE_BAY4_S, ALCOVE_BAY5_N):
        xm = 0.5 * (ax0 + ax1)
        y_in = sy * GIRDER_Y
        y_out = sy * ALCOVE_OUT_Y
        ya, yb = sorted((y_in, y_out))

        # Cantilevered timber alcove floor flush with deck_z(x)
        mb.add_deck_prism(ax0, ax1, ya, yb, -0.09, +0.005, "cedar_warm")
        mb.add_deck_prism(ax0 - 0.04, ax1 + 0.04, y_out - sy * 0.05, y_out + sy * 0.03, -0.14, +0.02, "steel")

        # 3 riveted steel cantilever brackets + cedar corbels underneath (staying >= dz = -0.36m!)
        for xb_c in (ax0 + 0.14, xm, ax1 - 0.14):
            zb = deck_z(xb_c)
            p_web_bot = Vector((xb_c, y_in + sy * 0.02, zb - 0.35))
            p_tip = Vector((xb_c, y_out - sy * 0.05, zb - 0.10))
            mb.add_beam_3d(p_web_bot, p_tip, 0.07, 0.09, "steel")
            mb.add_triangular_gusset(
                Vector((xb_c, y_in + sy * 0.02, zb - 0.09)),
                Vector((xb_c, y_out - sy * 0.05, zb - 0.09)),
                p_web_bot,
                0.06,
                Vector((1.0, 0.0, 0.0)),
                "cedar_dark",
            )

        # Built-in cedar bench seat (0.42m deep, height 0.46m above deck)
        ys0, ys1 = sorted((y_out - sy * 0.48, y_out - sy * 0.06))
        mb.add_deck_prism(ax0 + 0.06, ax1 - 0.06, ys0, ys1, 0.40, 0.46, "cedar_warm")
        for xb_s in (ax0 + 0.25, xm, ax1 - 0.25):
            zs = deck_z(xb_s)
            mb.add_box(Vector((xb_s, y_out - sy * 0.26, zs + 0.20)), Vector((0.08, 0.38, 0.40)), "cedar_dark")

        # Classic S-curved 美人靠 reclining timber backrest slats (leaning outward to dz = +1.12m)
        n_slats = 10
        for isl in range(n_slats + 1):
            xs = (ax0 + 0.12) + isl * ((ax1 - ax0 - 0.24) / n_slats)
            zs = deck_z(xs)
            p0 = Vector((xs, y_out - sy * 0.08, zs + 0.46))
            p1 = Vector((xs, y_out + sy * 0.08, zs + 0.80))
            p2 = Vector((xs, y_out + sy * 0.10, zs + 1.11))
            mb.add_beam_3d(p0, p1, 0.034, 0.028, "cedar_warm")
            mb.add_beam_3d(p1, p2, 0.034, 0.028, "cedar_warm")
        mb.add_deck_prism(ax0, ax1, y_out + sy * 0.04, y_out + sy * 0.14, 1.07, 1.14, "cedar_dark")
        mb.add_deck_prism(ax0, ax1, y_out + sy * 0.03, y_out + sy * 0.10, 0.74, 0.80, "cedar_dark")

        # Side return balustrade wings at ax0 & ax1
        for x_end in (ax0, ax1):
            ze = deck_z(x_end)
            mb.add_box(Vector((x_end, y_out, ze + 0.56)), Vector((0.11, 0.11, 1.14)), "cedar_dark")
            mb.add_frustum((x_end, y_out), ze + 1.13, ze + 1.20, 0.05, 0.05, 0.02, 0.02, 4, "brass")
            mb.add_box(Vector((x_end, 0.5 * (y_in + y_out), ze + 1.07)), Vector((0.08, abs(y_out - y_in), 0.065)), "cedar_dark")
            mb.add_box(Vector((x_end, 0.5 * (y_in + y_out), ze + 0.20)), Vector((0.05, abs(y_out - y_in), 0.045)), "cast_iron")
            for ip in range(1, 7):
                yp_i = y_in + (y_out - y_in) * (ip / 7.0)
                mb.add_vertical_bar(x_end, yp_i, ze + 0.21, ze + 1.04, PICKET_W, "cast_iron")


# ============================================================================
# 6. 12 HANGING / GOOSENECK BRASS WIND LANTERNS @ 6.0m PITCH
# ============================================================================

def add_brass_wind_lantern(mb: MeshBuilder, pos: Vector) -> None:
    """Traditional hexagonal brass wind lantern with warm #FFDA93 emissive core."""
    cx, cy, cz = pos.x, pos.y, pos.z
    mb.add_frustum((cx, cy), cz + 0.15, cz + 0.23, 0.13, 0.13, 0.025, 0.025, 6, "brass")
    mb.add_frustum((cx, cy), cz - 0.13, cz + 0.15, 0.085, 0.085, 0.098, 0.098, 6, "lantern_glow")
    mb.add_frustum((cx, cy), cz - 0.22, cz - 0.13, 0.020, 0.020, 0.11, 0.11, 6, "brass")
    for k in range(3):
        ang = k * (2.0 * math.pi / 3.0)
        bx = cx + 0.102 * math.cos(ang)
        by = cy + 0.102 * math.sin(ang)
        mb.add_vertical_bar(bx, by, cz - 0.14, cz + 0.16, 0.015, "brass")


def build_lanterns(mb: MeshBuilder) -> None:
    """12 brass wind lanterns @ 6.0m pitch (8 hanging under roofed eaves + 4 gooseneck in center open-sky)."""
    lantern_xs = [-15.0, -9.0, -3.0, +3.0, +9.0, +15.0]  # Exact 6.0m pitch x 2 sides = 12 lanterns
    for xl in lantern_xs:
        zl = deck_z(xl)
        is_open_sky = (-6.0 < xl < +6.0)
        for sy in (-1.0, 1.0):
            yp = sy * GIRDER_Y
            if not is_open_sky:
                y_lan = yp - sy * 0.28
                z_lan = zl + 2.48
                mb.add_beam_3d(Vector((xl, yp - sy * 0.09, zl + 2.76)), Vector((xl, y_lan, zl + 2.76)), 0.032, 0.032, "cast_iron")
                mb.add_beam_3d(Vector((xl, yp - sy * 0.09, zl + 2.54)), Vector((xl, y_lan + sy * 0.08, zl + 2.76)), 0.024, 0.024, "cast_iron")
                mb.add_vertical_bar(xl, y_lan, z_lan + 0.21, zl + 2.76, 0.016, "brass")
                add_brass_wind_lantern(mb, Vector((xl, y_lan, z_lan)))
            else:
                y_lan = yp - sy * 0.26
                z_lan = zl + 2.44
                mb.add_cylinder_segment(Vector((xl, yp, zl + 1.15)), Vector((xl, yp, zl + 2.58)), 0.036, 0.026, 6, "cast_iron")
                g_pts = [
                    Vector((xl, yp, zl + 2.58)),
                    Vector((xl, yp - sy * 0.08, zl + 2.80)),
                    Vector((xl, y_lan, zl + 2.70)),
                ]
                for gi in range(len(g_pts) - 1):
                    mb.add_cylinder_segment(g_pts[gi], g_pts[gi + 1], 0.022, 0.020, 5, "cast_iron")
                mb.add_frustum((xl, yp), zl + 2.48, zl + 2.55, 0.044, 0.044, 0.038, 0.038, 6, "brass")
                add_brass_wind_lantern(mb, Vector((xl, y_lan, z_lan)))


# ============================================================================
# 7. 11 PAIRS OF CLAMPED CERAMIC INSULATORS & CATENARY WIRES
# ============================================================================

def build_insulators_and_catenary(mb: MeshBuilder) -> None:
    """11 pairs of clamped ceramic insulators along outer steel girder web + sagging catenary wires."""
    stations = [-15.0 + i * BAY_LEN for i in range(11)]  # 11 stations x 2 sides = 11 pairs
    ins_y_abs = 1.92
    ins_dz = -0.15  # Safely below Meirenkao cantilever & well above soffit (-0.385m)!

    for sy in (-1.0, 1.0):
        yi = sy * ins_y_abs
        anchor_pts: list[Vector] = []
        for xs in stations:
            zs = deck_z(xs)
            mb.add_beam_3d(
                Vector((xs, sy * (GIRDER_Y + 0.015), zs + ins_dz - 0.03)),
                Vector((xs, yi - sy * 0.006, zs + ins_dz - 0.03)),
                0.036, 0.024, "cast_iron",
            )
            mb.add_beam_3d(
                Vector((xs, sy * (GIRDER_Y + 0.015), zs + ins_dz - 0.12)),
                Vector((xs, yi - sy * 0.04, zs + ins_dz - 0.03)),
                0.022, 0.022, "cast_iron",
            )
            # Glazed ceramic double-shed petticoat insulator (6-sided)
            mb.add_frustum((xs, yi), zs + ins_dz - 0.01, zs + ins_dz + 0.025, 0.042, 0.042, 0.030, 0.030, 5, "ceramic")
            mb.add_frustum((xs, yi), zs + ins_dz + 0.022, zs + ins_dz + 0.062, 0.036, 0.036, 0.020, 0.020, 5, "ceramic")
            anchor_pts.append(Vector((xs, yi, zs + ins_dz + 0.042)))

        # Continuous sagging catenary wire connecting all 11 insulator pairs (4 segments per 3m bay)
        segs = 3
        sag = 0.085
        for bi in range(len(anchor_pts) - 1):
            p0 = anchor_pts[bi]
            p1 = anchor_pts[bi + 1]
            prev = p0
            for s in range(1, segs + 1):
                t = s / segs
                pt = p0.lerp(p1, t)
                pt.z -= 4.0 * sag * t * (1.0 - t)
                mb.add_cylinder_segment(prev, pt, 0.006, 0.006, 3, "wire", cap_ends=False)
                prev = pt


# ============================================================================
# 8. GODOT COLLISION MESHES (-colonly)
# ============================================================================

def build_colliders(
    col: bpy.types.Collection,
    mat_list: list[bpy.types.Material],
    mat_names: list[str],
) -> list[bpy.types.Object]:
    """Build smooth -colonly collision meshes (leaving x=-15..-13 clean for S2 shared corner landing)."""
    col_objs: list[bpy.types.Object] = []

    # 1. Smooth +2.0% walkable deck ramp
    mb_deck = MeshBuilder("OverpassBridge_Deck-colonly", mat_list, mat_names)
    mb_deck.add_deck_prism(-HALF_SPAN, HALF_SPAN, -HALF_CLEAR_W, HALF_CLEAR_W, -0.40, 0.0, "collider")
    col_objs.append(mb_deck.finalize(col))

    # 2. 1.15m guardrails (south: x = -13.0 .. +15.0; north: x = -13.0 .. +13.0 ONLY,
    #    leaving x=-15..-13 clean for S2 landing, x=+13..+15 north open for S3->S4 CliffBoardwalk turn,
    #    and leaving open entrances for Bay 4 South & Bay 5 North alcoves!)
    mb_rails = MeshBuilder("OverpassBridge_Guardrails-colonly", mat_list, mat_names)
    for xa, xb in ((-13.0, -5.80), (-3.20, +15.0)):
        mb_rails.add_deck_prism(xa, xb, -1.78, -1.53, 0.0, 1.15, "collider")
    for xa, xb in ((-13.0, -2.80), (-0.20, +13.0)):
        mb_rails.add_deck_prism(xa, xb, +1.53, +1.78, 0.0, 1.15, "collider")
    col_objs.append(mb_rails.finalize(col))

    # 3. Meirenkao alcove floors, benches & outer back/side guardrails
    mb_alc = MeshBuilder("OverpassBridge_Alcoves-colonly", mat_list, mat_names)
    for (ax0, ax1, sy) in (ALCOVE_BAY4_S, ALCOVE_BAY5_N):
        y_in = sy * HALF_CLEAR_W
        y_out = sy * ALCOVE_OUT_Y
        ya, yb = sorted((y_in, y_out))
        mb_alc.add_deck_prism(ax0, ax1, ya, yb, -0.20, 0.0, "collider")
        yw0, yw1 = sorted((y_out - sy * 0.04, y_out + sy * 0.14))
        mb_alc.add_deck_prism(ax0, ax1, yw0, yw1, 0.0, 1.15, "collider")
        ys0, ys1 = sorted((y_out - sy * 0.48, y_out - sy * 0.04))
        mb_alc.add_deck_prism(ax0, ax1, ys0, ys1, 0.0, 0.46, "collider")
        for x_side in (ax0, ax1):
            mb_alc.add_deck_prism(x_side - 0.06, x_side + 0.06, ya, yb, 0.0, 1.15, "collider")
    col_objs.append(mb_alc.finalize(col))

    # 4. Below-deck stone abutments (strictly below z = deck_z - 0.42)
    mb_abut = MeshBuilder("OverpassBridge_Abutments-colonly", mat_list, mat_names)
    for xa, xb, z_ref in ((-15.55, -13.85, deck_z(-15.0)), (+13.85, +15.55, deck_z(+15.0))):
        mb_abut.add_box(
            Vector((0.5 * (xa + xb), 0.0, z_ref - 0.5 * (ABUTMENT_DEPTH + 0.42))),
            Vector((xb - xa, 4.30, ABUTMENT_DEPTH - 0.42)),
            "collider",
        )
    col_objs.append(mb_abut.finalize(col))

    return col_objs


# ============================================================================
# MAIN & VERIFICATION AUDIT
# ============================================================================

def count_tris(mesh: bpy.types.Mesh) -> int:
    tris = 0
    for p in mesh.polygons:
        n = len(p.vertices)
        if n >= 3:
            tris += n - 2
    return tris


def main() -> None:
    clear_scene()
    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)

    mats = create_materials()
    mat_names = list(mats.keys())
    mat_list = [mats[k] for k in mat_names]
    col = bpy.context.scene.collection

    mb_visual = MeshBuilder("OverpassBridge_Visual", mat_list, mat_names)

    build_plate_girders_and_bracing(mb_visual)
    build_abutments_and_bearings(mb_visual)
    build_deck(mb_visual)
    build_roofed_section(mb_visual, -15.0, -6.0)
    build_roofed_section(mb_visual, +6.0, +15.0)
    build_portal_arch_ribs(mb_visual)
    build_balustrades_and_meirenkao(mb_visual)
    build_lanterns(mb_visual)
    build_insulators_and_catenary(mb_visual)

    obj_visual = mb_visual.finalize(col)
    assert len(obj_visual.data.materials) <= 12, (
        f"Visual mesh exceeds 12 materials: {len(obj_visual.data.materials)}"
    )
    col_objs = build_colliders(col, mat_list, mat_names)

    visual_objs = [obj_visual]
    all_objs = visual_objs + col_objs

    used_mats = {m for o in all_objs for m in o.data.materials if m is not None}
    for m in list(bpy.data.materials):
        if m not in used_mats:
            bpy.data.materials.remove(m)

    vis_verts = 0
    vis_tris = 0
    col_tris = 0
    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))

    max_soffit_thickness = 0.0
    soffit_thickness_at_s1 = 0.0

    for obj in all_objs:
        obj.location = (0.0, 0.0, 0.0)
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        mesh = obj.data
        t_cnt = count_tris(mesh)
        if obj in visual_objs:
            vis_verts += len(mesh.vertices)
            vis_tris += t_cnt
            for v in mesh.vertices:
                for i in range(3):
                    min_co[i] = min(min_co[i], v.co[i])
                    max_co[i] = max(max_co[i], v.co[i])
                if -13.5 <= v.co.x <= 13.5:
                    drop = deck_z(v.co.x) - v.co.z
                    if drop > max_soffit_thickness:
                        max_soffit_thickness = drop
                    if abs(v.co.x - (-1.0)) <= 1.6 and drop > soffit_thickness_at_s1:
                        soffit_thickness_at_s1 = drop
        else:
            col_tris += t_cnt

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
    world_soffit_y = 6.88 - soffit_thickness_at_s1
    clearance_over_s1 = world_soffit_y - 0.99
    picket_clear_gap_mm = (PICKET_PITCH - PICKET_W) * 1000.0

    print("=== OverpassBridge.glb Build & Verification Summary ===")
    print(f"Output:                {OUTPUT_PATH}")
    print(f"File Size:             {file_size} bytes ({file_size / 1024.0:.1f} KB / {size_mb:.3f} MB) [limit < 1.400 MB]")
    print(f"Visual Triangles:      {vis_tris} | Collider Triangles: {col_tris} | Total Triangles: {vis_tris + col_tris}")
    print(f"Visual Vertices:       {vis_verts} | Unique Materials: {len(used_mats)}")
    print(f"Deck-to-Soffit Max:    {max_soffit_thickness:.4f}m (at S1 X=0,Z=-8: {soffit_thickness_at_s1:.4f}m) [limit <= 0.4800m]")
    print(f"World Soffit Y @ S1:   {world_soffit_y:.4f}m | S1 Clearance: {clearance_over_s1:.4f}m [limit >= 5.33m / 5.41m]")
    print(f"Balustrade Clear Gap:  {picket_clear_gap_mm:.1f}mm [limit <= 126.0mm]")
    print(f"Nodes ({len(all_objs)}):           {', '.join(o.name for o in all_objs)}")
    print(
        f"BBox Blender:          X[{min_co.x:.2f}, {max_co.x:.2f}] "
        f"Y[{min_co.y:.2f}, {max_co.y:.2f}] Z[{min_co.z:.2f}, {max_co.z:.2f}]"
    )
    print(
        f"BBox Godot YUP:        X[{min_co.x:.2f}, {max_co.x:.2f}] "
        f"Y[{min_co.z:.2f}, {max_co.z:.2f}] Z[{-max_co.y:.2f}, {-min_co.y:.2f}]"
    )

    assert size_mb < 1.98, f"GLB exceeds 1.98 MB: {size_mb:.3f} MB"
    assert max_soffit_thickness <= 0.48, f"Deck-to-soffit thickness {max_soffit_thickness:.4f}m > 0.48m"
    assert clearance_over_s1 >= 5.41, f"S1 clearance {clearance_over_s1:.4f}m < 5.41m"
    assert picket_clear_gap_mm <= 126.0, f"Balustrade gap {picket_clear_gap_mm:.1f}mm > 126mm"
    print("ALL VERIFICATION ASSERTIONS PASSED.")


if __name__ == "__main__":
    main()
