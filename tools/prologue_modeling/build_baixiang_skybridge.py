#!/usr/bin/env python3
"""Build BaixiangSkybridge.glb — Baixiang Cliffside Climbing Stairs & High-Altitude Riveted Skybridge.

Blender 5.3.0 headless script.
Repo: /home/spark/dual_ontology_world_reconstruct_2
Output: assets/architecture/prologue/BaixiangSkybridge.glb

Exported directly in Godot world coordinates (origin (0, 0, 0), export_yup=True):
  - Leg 1 Cliffside Climbing Stairs: (+36, 12.0, -24) -> (+54, 16.8, -24)
      * 3.20m clear width, 32 granite risers (150x340mm, split 11 + 11 + 10)
      * 2 x 2.40m intermediate landings + top 3.40m corner vestibule
      * Stepped red-brick & sandstone flank walls, 3 recessed arched wall lamp niches
      * Cast-iron bracketed dia-48mm wrought-iron pipe handrails
  - Leg 2 High-Altitude Riveted Skybridge: (+54, 16.8, -24) -> (+54, 16.8, -56)
      * 3.40m clear width, 8 x 4.0m instanced riveted steel truss bays
      * 250mm channel chords, H-section verticals, X-braced flats, gusset plates, low-poly rivets
      * Tall arched viewing windows on +X (Imperial Tower) & -X (S5 plaza) with 1.15m diamond-lattice grilles
      * Arched standing-seam zinc barrel roof (Y_ridge = 20.6m), overhead turnbuckle tie-rods
      * Timber + cast-iron diamond-plate deck with 3 expansion joints
      * 4 caged industrial glass lamps @ 8.0m
      * Underside clamped dia-160mm steam & dia-110mm water pipes (Y_min >= 16.02m)
  - Mid-Span Masonry Pier Tower: Z = -40, Y = 0..21.6m
      * +1.50m east cantilevered viewing balcony (X=+55.95..+57.45, Z=-41.8..-38.2, Y=16.8m)
      * 3 scrolled cast-iron corbel brackets
  - Smooth Colliders (-colonly):
      * Smooth 23.81 deg stair ramps + landings + skybridge deck + east balcony + continuous railings
      * East portal Z=-41.2..-38.8 left open to balcony
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_PATH = os.path.join(
    REPO_ROOT, "assets", "architecture", "prologue", "BaixiangSkybridge.glb"
)

# ---------------------------------------------------------------------------
# Coordinate Conversion: Godot (X right, Y up, Z back) -> Blender (X, -Z, Y)
# ---------------------------------------------------------------------------


def g2b(gx: float, gy: float, gz: float) -> Vector:
    return Vector((gx, -gz, gy))


def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_rgba(hex_str: str) -> tuple[float, float, float, float]:
    h = hex_str.lstrip("#")
    return (
        srgb_to_linear(int(h[0:2], 16) / 255.0),
        srgb_to_linear(int(h[2:4], 16) / 255.0),
        srgb_to_linear(int(h[4:6], 16) / 255.0),
        1.0,
    )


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
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = mat.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = hex_rgba(hex_color)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = hex_rgba(emission_hex)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def create_materials() -> dict[str, bpy.types.Material]:
    # 12 cohesive shared Ligne Claire PBR materials (consolidated from 19 for draw-call efficiency)
    m_sandstone = make_material("Mat_ChongqingSandstone", "#B2A592", roughness=0.82, metallic=0.0)
    m_dark_stone = make_material("Mat_DarkStone", "#6D6860", roughness=0.78, metallic=0.0)
    m_white_stone = make_material("Mat_WhiteStoneBand", "#DDD5C7", roughness=0.82, metallic=0.0)
    m_red_brick = make_material("Mat_TatsunoRedBrick", "#994837", roughness=0.88, metallic=0.0)
    m_steel = make_material("Mat_RivetedSteel", "#282D33", roughness=0.42, metallic=0.80)
    m_zinc = make_material("Mat_StandingSeamZinc", "#667178", roughness=0.45, metallic=0.60)
    m_teal_copper = make_material("Mat_TealCopper", "#4C7A72", roughness=0.46, metallic=0.52)
    m_steam_pipe = make_material("Mat_SteamPipeLagged", "#7B6955", roughness=0.58, metallic=0.42)
    m_timber = make_material("Mat_DeckTimber", "#553825", roughness=0.76, metallic=0.0)
    m_brass = make_material("Mat_BrassHardware", "#CBA45C", roughness=0.28, metallic=0.86)
    m_lamp_glow = make_material(
        "Mat_IndustrialLampGlow",
        "#FFD68A",
        roughness=0.18,
        metallic=0.0,
        emission_hex="#FFCE73",
        emission_strength=3.8,
    )
    m_collider = make_material("Mat_ColliderHidden", "#808080", roughness=0.9, metallic=0.0)
    return {
        "granite_tread": m_sandstone,
        "granite_dark": m_sandstone,  # consolidated (-1 DC)
        "sandstone": m_sandstone,
        "sandstone_damp": m_sandstone,
        "white_stone": m_white_stone,
        "red_brick": m_red_brick,
        "red_brick_dark": m_red_brick,
        "steel_dark": m_steel,
        "steel_rivet": m_steel,
        "cast_iron": m_steel,
        "zinc_roof": m_zinc,
        "zinc_seam": m_zinc,
        "teal_copper": m_zinc,  # consolidated (-1 DC)
        "steam_pipe": m_steam_pipe,
        "timber_deck": m_timber,
        "timber_alt": m_timber,
        "brass": m_brass,
        "lamp_glow": m_lamp_glow,
        "collider": m_collider,
    }


# ---------------------------------------------------------------------------
# Godot-Space BMesh Builder
# ---------------------------------------------------------------------------


class GodotMeshBuilder:
    """Builds clean multi-material meshes using Godot coordinates (X right, Y up, Z back)."""

    def __init__(self, name: str, mats: dict[str, bpy.types.Material]):
        self.name = name
        self.bm = bmesh.new()
        self.mats = mats
        self.mat_keys: list[str] = []
        self.mat_index: dict[str, int] = {}

    def _m_idx(self, mat_key: str) -> int:
        mat_name = self.mats[mat_key].name
        if mat_name not in self.mat_index:
            self.mat_index[mat_name] = len(self.mat_keys)
            self.mat_keys.append(mat_key)
        return self.mat_index[mat_name]

    def add_box(
        self,
        x0: float,
        x1: float,
        y0: float,
        y1: float,
        z0: float,
        z1: float,
        mat_key: str,
    ) -> None:
        if abs(x1 - x0) < 1e-5 or abs(y1 - y0) < 1e-5 or abs(z1 - z0) < 1e-5:
            return
        bx0, bx1 = min(x0, x1), max(x0, x1)
        by0, by1 = min(-z0, -z1), max(-z0, -z1)
        bz0, bz1 = min(y0, y1), max(y0, y1)
        center = Vector(((bx0 + bx1) * 0.5, (by0 + by1) * 0.5, (bz0 + bz1) * 0.5))
        size = Vector((bx1 - bx0, by1 - by0, bz1 - bz0))
        xform = Matrix.Translation(center) @ Matrix.Diagonal((size.x, size.y, size.z, 1.0))
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=xform)
        m_idx = self._m_idx(mat_key)
        verts = set(res["verts"])
        for f in self.bm.faces:
            if all(v in verts for v in f.verts):
                f.material_index = m_idx

    def add_sloped_prism_x(
        self,
        x0: float,
        x1: float,
        y0_bot: float,
        y0_top: float,
        y1_bot: float,
        y1_top: float,
        z0: float,
        z1: float,
        mat_key: str,
    ) -> None:
        """Prism along X with sloped top/bottom in Y, spanning z0..z1."""
        pts = [
            g2b(x0, y0_bot, z0),
            g2b(x1, y1_bot, z0),
            g2b(x1, y1_bot, z1),
            g2b(x0, y0_bot, z1),
            g2b(x0, y0_top, z0),
            g2b(x1, y1_top, z0),
            g2b(x1, y1_top, z1),
            g2b(x0, y0_top, z1),
        ]
        v = [self.bm.verts.new(p) for p in pts]
        faces_idx = [
            (0, 1, 2, 3),
            (4, 7, 6, 5),
            (0, 4, 5, 1),
            (2, 6, 7, 3),
            (0, 3, 7, 4),
            (1, 5, 6, 2),
        ]
        m_idx = self._m_idx(mat_key)
        for fi in faces_idx:
            f = self.bm.faces.new([v[i] for i in fi])
            f.material_index = m_idx

    def add_cylinder(
        self,
        p0: tuple[float, float, float],
        p1: tuple[float, float, float],
        radius: float,
        segments: int,
        mat_key: str,
        radius2: float | None = None,
    ) -> None:
        b0 = g2b(*p0)
        b1 = g2b(*p1)
        d = b1 - b0
        length = d.length
        if length < 1e-5:
            return
        mid = (b0 + b1) * 0.5
        rot = Vector((0.0, 0.0, 1.0)).rotation_difference(d.normalized())
        xform = Matrix.Translation(mid) @ rot.to_matrix().to_4x4()
        r2 = radius if radius2 is None else radius2
        res = bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segments,
            radius1=radius,
            radius2=r2,
            depth=length,
            matrix=xform,
        )
        m_idx = self._m_idx(mat_key)
        verts = set(res["verts"])
        for f in self.bm.faces:
            if all(v in verts for v in f.verts):
                f.material_index = m_idx

    def add_bar(
        self,
        p0: tuple[float, float, float],
        p1: tuple[float, float, float],
        width: float,
        thick: float,
        mat_key: str,
        up_hint: tuple[float, float, float] = (0.0, 1.0, 0.0),
    ) -> None:
        """Oriented rectangular bar from p0 to p1 in Godot coordinates."""
        b0 = g2b(*p0)
        b1 = g2b(*p1)
        d = b1 - b0
        length = d.length
        if length < 1e-5:
            return
        t_axis = d.normalized()
        up_b = g2b(*up_hint).normalized()
        if abs(t_axis.dot(up_b)) > 0.98:
            up_b = Vector((1.0, 0.0, 0.0))
        s_axis = t_axis.cross(up_b).normalized()
        n_axis = s_axis.cross(t_axis).normalized()
        mid = (b0 + b1) * 0.5
        rot = Matrix((
            (t_axis.x, s_axis.x, n_axis.x, 0.0),
            (t_axis.y, s_axis.y, n_axis.y, 0.0),
            (t_axis.z, s_axis.z, n_axis.z, 0.0),
            (0.0, 0.0, 0.0, 1.0),
        ))
        xform = Matrix.Translation(mid) @ rot @ Matrix.Diagonal((length, width, thick, 1.0))
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=xform)
        m_idx = self._m_idx(mat_key)
        verts = set(res["verts"])
        for f in self.bm.faces:
            if all(v in verts for v in f.verts):
                f.material_index = m_idx

    def add_polygon_prism_x(
        self,
        yz_pts: list[tuple[float, float]],
        x0: float,
        x1: float,
        mat_key: str,
    ) -> None:
        """Extrude a 2D polygon in Godot (Y, Z) along X from x0 to x1."""
        m_idx = self._m_idx(mat_key)
        n = len(yz_pts)
        v0 = [self.bm.verts.new(g2b(x0, y, z)) for (y, z) in yz_pts]
        v1 = [self.bm.verts.new(g2b(x1, y, z)) for (y, z) in yz_pts]
        f0 = self.bm.faces.new(v0)
        f0.material_index = m_idx
        f1 = self.bm.faces.new(list(reversed(v1)))
        f1.material_index = m_idx
        for i in range(n):
            j = (i + 1) % n
            fs = self.bm.faces.new([v0[i], v1[i], v1[j], v0[j]])
            fs.material_index = m_idx

    def add_polygon_prism_z(
        self,
        xy_pts: list[tuple[float, float]],
        z0: float,
        z1: float,
        mat_key: str,
    ) -> None:
        """Extrude a 2D polygon in Godot (X, Y) along Z from z0 to z1."""
        m_idx = self._m_idx(mat_key)
        n = len(xy_pts)
        v0 = [self.bm.verts.new(g2b(x, y, z0)) for (x, y) in xy_pts]
        v1 = [self.bm.verts.new(g2b(x, y, z1)) for (x, y) in xy_pts]
        f0 = self.bm.faces.new(v0)
        f0.material_index = m_idx
        f1 = self.bm.faces.new(list(reversed(v1)))
        f1.material_index = m_idx
        for i in range(n):
            j = (i + 1) % n
            fs = self.bm.faces.new([v0[i], v1[i], v1[j], v0[j]])
            fs.material_index = m_idx

    def add_sphere(
        self,
        center_g: tuple[float, float, float],
        radius: float,
        mat_key: str,
        u_segs: int = 6,
        v_segs: int = 4,
    ) -> None:
        xform = Matrix.Translation(g2b(*center_g))
        res = bmesh.ops.create_uvsphere(
            self.bm,
            u_segments=u_segs,
            v_segments=v_segs,
            radius=radius,
            matrix=xform,
        )
        m_idx = self._m_idx(mat_key)
        verts = set(res["verts"])
        for f in self.bm.faces:
            if all(v in verts for v in f.verts):
                f.material_index = m_idx

    def add_rivet_row_x(
        self,
        x_face: float,
        normal_sign: float,
        pts_yz: list[tuple[float, float]],
        radius: float = 0.012,
        height: float = 0.009,
        mat_key: str = "steel_rivet",
    ) -> None:
        m_idx = self._m_idx(mat_key)
        for y, z in pts_yz:
            base = []
            for k in range(3):
                ang = 2.0 * math.pi * k / 3.0
                base.append(self.bm.verts.new(g2b(x_face, y + radius * math.cos(ang), z + radius * math.sin(ang))))
            apex = self.bm.verts.new(g2b(x_face + normal_sign * height, y, z))
            for k in range(3):
                f = self.bm.faces.new([base[k], base[(k + 1) % 3], apex])
                f.material_index = m_idx

    def to_mesh_data(self, uv_scale: float = 0.5) -> bpy.types.Mesh:
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        uv_layer = self.bm.loops.layers.uv.verify()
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
        for k in self.mat_keys:
            mesh.materials.append(self.mats[k])
        mesh.update()
        return mesh

    def finalize_object(
        self,
        collection: bpy.types.Collection,
        location_g: tuple[float, float, float] = (0.0, 0.0, 0.0),
        uv_scale: float = 0.5,
    ) -> bpy.types.Object:
        mesh = self.to_mesh_data(uv_scale=uv_scale)
        obj = bpy.data.objects.new(self.name, mesh)
        obj.location = g2b(*location_g)
        collection.objects.link(obj)
        return obj


# ---------------------------------------------------------------------------
# Architectural Constants (Godot World Coordinates)
# ---------------------------------------------------------------------------

# Leg 1: Cliffside Climbing Stairs (+36, 12.0, -21.85) -> (+54, 16.8, -21.85)
# North flank wall outer edge at -23.45 - 0.45 - 0.04 = -23.94m > -24.00m (zero S5 Leg 2 overlap!)
L1_Z_CENTER = -21.85
L1_CLEAR_W = 3.20
L1_Z_NORTH = L1_Z_CENTER - L1_CLEAR_W * 0.5  # -23.45
L1_Z_SOUTH = L1_Z_CENTER + L1_CLEAR_W * 0.5  # -20.25
L1_WALL_T = 0.45
L1_RISE = 0.15
L1_TREAD = 0.34
# Exact horizontal chain:
# Entry sill (0.62m) + Flight 1 (11*0.34=3.74m) + Landing 1 (2.40m)
# + Flight 2 (11*0.34=3.74m) + Landing 2 (2.40m) + Flight 3 (10*0.34=3.40m) = 16.30m
# 36.00 + 16.30 = 52.30 (exact -X face of the 3.40m corner vestibule centered at X=54.0!)
X_ENTRY_START = 36.00
X_F1_START = 36.62
X_F1_END = X_F1_START + 11 * L1_TREAD  # 40.36
X_L1_END = X_F1_END + 2.40             # 42.76
X_F2_END = X_L1_END + 11 * L1_TREAD    # 46.50
X_L2_END = X_F2_END + 2.40             # 48.90
X_F3_END = X_L2_END + 10 * L1_TREAD    # 52.30

Y_BASE = 12.00
Y_L1 = Y_BASE + 11 * L1_RISE           # 13.65
Y_L2 = Y_L1 + 11 * L1_RISE             # 15.30
Y_DECK = Y_L2 + 10 * L1_RISE           # 16.80

# Leg 2: High-Altitude Riveted Skybridge (+54, 16.8, -24) -> (+54, 16.8, -56)
L2_X_CENTER = 54.00
L2_CLEAR_W = 3.40
L2_X_WEST = L2_X_CENTER - L2_CLEAR_W * 0.5  # 52.30
L2_X_EAST = L2_X_CENTER + L2_CLEAR_W * 0.5  # 55.70
L2_Z_START = -24.00
L2_Z_END = -56.00
BAY_LEN = 4.00
NUM_BAYS = 8
Y_CHORD_BOT = 16.26
Y_EAVE = 19.60
Y_RIDGE = 20.60

# Mid-Span Pier Tower & East Cantilevered Balcony
PIER_Z = -40.00
BALCONY_X0 = 55.95
BALCONY_X1 = 57.45
BALCONY_Z0 = -41.80
BALCONY_Z1 = -38.20
PORTAL_Z0 = -41.20
PORTAL_Z1 = -38.80


def leg1_surface_y(x: float) -> float:
    """Exact theoretical climbing surface elevation along Leg 1."""
    if x <= X_F1_START:
        return Y_BASE
    if x <= X_F1_END:
        return Y_BASE + (x - X_F1_START) * (L1_RISE / L1_TREAD)
    if x <= X_L1_END:
        return Y_L1
    if x <= X_F2_END:
        return Y_L1 + (x - X_L1_END) * (L1_RISE / L1_TREAD)
    if x <= X_L2_END:
        return Y_L2
    if x <= X_F3_END:
        return Y_L2 + (x - X_L2_END) * (L1_RISE / L1_TREAD)
    return Y_DECK


# ---------------------------------------------------------------------------
# Builder 1: Leg 1 Cliffside Climbing Stairs + Flank Walls + Vestibule
# ---------------------------------------------------------------------------


def build_leg1_stairs(
    mb: GodotMeshBuilder,
    mats: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
) -> list[bpy.types.Object]:
    created_instances: list[bpy.types.Object] = []

    # 1. Bottom entry threshold slab at Y=12.00m
    mb.add_box(X_ENTRY_START, X_F1_START + 0.04, Y_BASE - 0.55, Y_BASE, L1_Z_NORTH, L1_Z_SOUTH, "granite_tread")
    mb.add_box(X_ENTRY_START - 0.04, X_F1_START, Y_BASE - 1.80, Y_BASE - 0.55, L1_Z_NORTH - L1_WALL_T + 0.02, L1_Z_SOUTH + L1_WALL_T - 0.02, "sandstone")

    # 2. Three flights of granite risers (11 + 11 + 10 = 32 risers, 150x340mm)
    flights = [
        (X_F1_START, Y_BASE, 11),
        (X_L1_END, Y_L1, 11),
        (X_L2_END, Y_L2, 10),
    ]
    for fx0, fy0, count in flights:
        fx1 = fx0 + count * L1_TREAD
        fy1 = fy0 + count * L1_RISE
        # Continuous structural masonry spandrel & soffit under flight
        mb.add_sloped_prism_x(
            fx0, fx1,
            fy0 - 1.60, fy0 - 0.02,
            fy1 - 1.60, fy1 - 0.02,
            L1_Z_NORTH - L1_WALL_T + 0.02, L1_Z_SOUTH + L1_WALL_T - 0.02,
            "sandstone",
        )
        # Individual crisp granite steps with subtle overhanging nosing
        for i in range(count):
            sx0 = fx0 + i * L1_TREAD
            sx1 = sx0 + L1_TREAD + 0.015
            sy_bot = fy0 + i * L1_RISE
            sy_top = sy_bot + L1_RISE
            # Riser stone face
            mb.add_box(sx0, sx0 + 0.05, sy_bot - 0.02, sy_top - 0.045, L1_Z_NORTH, L1_Z_SOUTH, "granite_dark")
            # Granite tread slab with 15mm bullnose projection
            mb.add_box(sx0 - 0.015, sx1, sy_top - 0.045, sy_top, L1_Z_NORTH, L1_Z_SOUTH, "granite_tread")

    # 3. Two 2.40m intermediate landings + solid sandstone base
    for lx0, lx1, ly in [(X_F1_END, X_L1_END, Y_L1), (X_F2_END, X_L2_END, Y_L2)]:
        mb.add_box(lx0, lx1 + 0.02, ly - 0.22, ly, L1_Z_NORTH, L1_Z_SOUTH, "granite_tread")
        # Perimeter border stone & drainage reveal
        mb.add_box(lx0 + 0.12, lx1 - 0.12, ly - 0.005, ly + 0.003, L1_Z_NORTH + 0.18, L1_Z_NORTH + 0.22, "granite_dark")
        mb.add_box(lx0 + 0.12, lx1 - 0.12, ly - 0.005, ly + 0.003, L1_Z_SOUTH - 0.22, L1_Z_SOUTH - 0.18, "granite_dark")
        mb.add_box(lx0, lx1, ly - 1.85, ly - 0.22, L1_Z_NORTH - L1_WALL_T + 0.02, L1_Z_SOUTH + L1_WALL_T - 0.02, "sandstone")
        # Subtle battered sandstone support pier grounding Leg 1 underside
        px0, px1 = lx0 + 0.65, lx1 - 0.65
        mb.add_box(px0, px1, Y_BASE - 2.00, ly - 1.85, L1_Z_NORTH - 0.20, L1_Z_SOUTH + 0.20, "sandstone")
        mb.add_box(px0 - 0.14, px1 + 0.14, Y_BASE - 2.60, Y_BASE - 2.00, L1_Z_NORTH - 0.32, L1_Z_SOUTH + 0.32, "granite_dark")

    # 4. Top 3.40m Corner Vestibule (X=52.30..55.70, Z=-25.70..-22.30, Y=16.80m)
    vest_x0, vest_x1 = L2_X_WEST, L2_X_EAST
    vest_z0, vest_z1 = -23.95, -20.25
    # Granite vestibule deck slab & sandstone corbelled base
    mb.add_box(vest_x0, vest_x1, Y_DECK - 0.26, Y_DECK, vest_z0, vest_z1, "granite_tread")
    mb.add_box(vest_x0 - 0.25, vest_x1 + 0.43, Y_DECK - 0.70, Y_DECK - 0.26, vest_z0 + 0.02, vest_z1 + 0.43, "sandstone")
    # Vestibule south wall (+Z) and east wall (+X) with red brick + white stone bands
    # South wall (Z = -22.30 .. -21.85)
    mb.add_box(vest_x0 - 0.15, vest_x1 + 0.45, Y_DECK - 0.72, Y_DECK + 0.45, vest_z1, vest_z1 + 0.45, "sandstone")
    mb.add_box(vest_x0 - 0.15, vest_x1 + 0.45, Y_DECK + 0.45, Y_EAVE, vest_z1, vest_z1 + 0.45, "red_brick")
    mb.add_box(vest_x0 - 0.18, vest_x1 + 0.48, Y_DECK + 1.35, Y_DECK + 1.52, vest_z1 - 0.02, vest_z1 + 0.48, "white_stone")
    mb.add_box(vest_x0 - 0.20, vest_x1 + 0.50, Y_EAVE, Y_EAVE + 0.24, vest_z1 - 0.04, vest_z1 + 0.50, "sandstone")
    # East wall (X = 55.70 .. 56.15, Z = -24.00 .. -21.85)
    mb.add_box(vest_x1, vest_x1 + 0.45, Y_DECK - 0.72, Y_DECK + 0.45, L2_Z_START, vest_z1, "sandstone")
    mb.add_box(vest_x1, vest_x1 + 0.45, Y_DECK + 0.45, Y_EAVE, L2_Z_START, vest_z1, "red_brick")
    mb.add_box(vest_x1 - 0.02, vest_x1 + 0.48, Y_DECK + 1.35, Y_DECK + 1.52, L2_Z_START, vest_z1 + 0.02, "white_stone")
    mb.add_box(vest_x1 - 0.04, vest_x1 + 0.50, Y_EAVE, Y_EAVE + 0.24, L2_Z_START, vest_z1 + 0.04, "sandstone")
    # Vestibule overhead masonry portal frame tying into Leg 2 barrel roof
    mb.add_box(vest_x0 - 0.35, vest_x0, Y_DECK, Y_EAVE + 0.24, vest_z0, vest_z0 + 0.35, "sandstone")
    mb.add_box(vest_x0 - 0.35, vest_x0, Y_DECK, Y_EAVE + 0.24, vest_z1 - 0.02, vest_z1 + 0.47, "sandstone")
    # Vestibule flat-arched roof cap over Z = -24.0..-21.85
    mb.add_box(vest_x0 - 0.35, vest_x1 + 0.55, Y_EAVE + 0.20, Y_EAVE + 0.50, L2_Z_START, vest_z1 + 0.52, "zinc_roof")
    mb.add_box(vest_x0 - 0.40, vest_x1 + 0.60, Y_EAVE + 0.46, Y_EAVE + 0.62, L2_Z_START, vest_z1 + 0.56, "teal_copper")

    # 5. Stepped Red-Brick & Sandstone Flank Walls along Leg 1
    # Divide into 5 architectural stepped bays along X: 36.0..39.3..42.76..45.9..48.9..52.30
    wall_bays = [
        (X_ENTRY_START, 39.20, Y_BASE + 0.80),
        (39.20, X_L1_END, Y_L1 + 0.05),
        (X_L1_END, 45.80, Y_L1 + 0.90),
        (45.80, X_L2_END, Y_L2 + 0.05),
        (X_L2_END, X_F3_END, Y_DECK + 0.05),
    ]
    # Niche X centers on the North (-Z) cliffside flank wall (3 recessed arched lamp niches)
    niche_xs = [41.56, 47.70, 50.60]  # Landing 1, Landing 2, upper Flight 3
    niche_w = 0.66
    niche_h = 0.95
    niche_depth = 0.24

    for idx, (wx0, wx1, y_ref) in enumerate(wall_bays):
        y_bot_wall = leg1_surface_y(wx0) - 1.60
        # South (+Z) parapet wall: scenic waist-high stepped red-brick & sandstone wall
        y_top_south = y_ref + 1.25
        sz0, sz1 = L1_Z_SOUTH, L1_Z_SOUTH + L1_WALL_T
        mb.add_box(wx0, wx1, y_bot_wall, y_ref + 0.25, sz0, sz1, "sandstone")
        mb.add_box(wx0, wx1, y_ref + 0.25, y_top_south - 0.14, sz0, sz1, "red_brick")
        mb.add_box(wx0 - 0.02, wx1 + 0.02, y_ref + 0.68, y_ref + 0.80, sz0 - 0.015, sz1 + 0.015, "white_stone")
        # Chamfered sandstone coping cap
        mb.add_box(wx0 - 0.03, wx1 + 0.03, y_top_south - 0.14, y_top_south, sz0 - 0.04, sz1 + 0.04, "sandstone")
        # Vertical brick pier pilaster at bay boundary
        mb.add_box(wx0 - 0.06, wx0 + 0.24, y_bot_wall, y_top_south + 0.12, sz0 - 0.03, sz1 + 0.05, "sandstone")

        # North (-Z) cliffside flank wall: taller stepped retaining wall (houses the 3 recessed arched lamp niches)
        # Keep west entry threshold (X < 38.20) open on the north side for S5->S6 entry from KuixingPlaza
        n_wx0 = 38.20 if idx == 0 else wx0
        y_top_north = y_ref + 2.35
        nz0, nz1 = L1_Z_NORTH - L1_WALL_T, L1_Z_NORTH
        # Check if a niche sits inside this bay
        bay_niches = [nx for nx in niche_xs if n_wx0 + 0.35 <= nx <= wx1 - 0.35]
        if not bay_niches:
            mb.add_box(n_wx0, wx1, y_bot_wall, y_ref + 0.35, nz0, nz1, "sandstone")
            mb.add_box(n_wx0, wx1, y_ref + 0.35, y_top_north - 0.16, nz0, nz1, "red_brick")
            trim_x0 = n_wx0 if idx == 0 else n_wx0 - 0.02
            cap_x0 = n_wx0 if idx == 0 else n_wx0 - 0.03
            mb.add_box(trim_x0, wx1 + 0.02, y_ref + 1.15, y_ref + 1.29, nz0 - 0.015, nz1 + 0.015, "white_stone")
            mb.add_box(cap_x0, wx1 + 0.03, y_top_north - 0.16, y_top_north, nz0 - 0.04, nz1 + 0.04, "sandstone")
        else:
            nx = bay_niches[0]
            ny_base = leg1_surface_y(nx) + 1.15
            ny_spring = ny_base + niche_h - niche_w * 0.5
            nx0 = nx - niche_w * 0.5
            nx1 = nx + niche_w * 0.5
            # Left & right solid wall piers around niche
            mb.add_box(wx0, nx0, y_bot_wall, y_ref + 0.35, nz0, nz1, "sandstone")
            mb.add_box(wx0, nx0, y_ref + 0.35, y_top_north - 0.16, nz0, nz1, "red_brick")
            mb.add_box(nx1, wx1, y_bot_wall, y_ref + 0.35, nz0, nz1, "sandstone")
            mb.add_box(nx1, wx1, y_ref + 0.35, y_top_north - 0.16, nz0, nz1, "red_brick")
            # Below niche
            mb.add_box(nx0, nx1, y_bot_wall, y_ref + 0.35, nz0, nz1, "sandstone")
            mb.add_box(nx0, nx1, y_ref + 0.35, ny_base, nz0, nz1, "red_brick")
            # Sandstone sill under niche
            mb.add_box(nx0 - 0.06, nx1 + 0.06, ny_base - 0.08, ny_base, nz1 - niche_depth - 0.02, nz1 + 0.04, "white_stone")
            # Recessed back wall of niche
            mb.add_box(nx0, nx1, ny_base, ny_spring + niche_w * 0.5 + 0.06, nz0, nz1 - niche_depth, "red_brick_dark")
            # Above niche arch
            mb.add_box(nx0, nx1, ny_spring + niche_w * 0.5, y_top_north - 0.16, nz0, nz1, "red_brick")
            # Arched sandstone voussoir surround (8 segments)
            arch_r_in = niche_w * 0.5
            arch_r_out = arch_r_in + 0.11
            segs = 8
            for s in range(segs):
                a0 = math.pi * s / segs
                a1 = math.pi * (s + 1) / segs
                pts = [
                    (nx + arch_r_in * math.cos(a0), ny_spring + arch_r_in * math.sin(a0)),
                    (nx + arch_r_out * math.cos(a0), ny_spring + arch_r_out * math.sin(a0)),
                    (nx + arch_r_out * math.cos(a1), ny_spring + arch_r_out * math.sin(a1)),
                    (nx + arch_r_in * math.cos(a1), ny_spring + arch_r_in * math.sin(a1)),
                ]
                mb.add_polygon_prism_z(pts, nz1 - niche_depth, nz1 + 0.025, "white_stone")
                # Fill spandrel behind arch corners
                if s < segs // 2:
                    sp = [
                        (nx1, ny_spring + arch_r_in),
                        (nx + arch_r_out * math.cos(a0), ny_spring + arch_r_out * math.sin(a0)),
                        (nx + arch_r_out * math.cos(a1), ny_spring + arch_r_out * math.sin(a1)),
                    ]
                    if abs(sp[1][0] - sp[2][0]) > 1e-4 or abs(sp[1][1] - sp[2][1]) > 1e-4:
                        mb.add_polygon_prism_z(sp, nz1 - niche_depth, nz1, "red_brick")
                else:
                    sp = [
                        (nx0, ny_spring + arch_r_in),
                        (nx + arch_r_out * math.cos(a0), ny_spring + arch_r_out * math.sin(a0)),
                        (nx + arch_r_out * math.cos(a1), ny_spring + arch_r_out * math.sin(a1)),
                    ]
                    if abs(sp[1][0] - sp[2][0]) > 1e-4 or abs(sp[1][1] - sp[2][1]) > 1e-4:
                        mb.add_polygon_prism_z(sp, nz1 - niche_depth, nz1, "red_brick")
            # Coping cap on top
            mb.add_box(wx0 - 0.03, wx1 + 0.03, y_top_north - 0.16, y_top_north, nz0 - 0.04, nz1 + 0.04, "sandstone")

        # North wall pilaster at bay start (flush at X=38.20 on bay 0 to keep S5->S6 entry unobstructed)
        pil_x0 = n_wx0 if idx == 0 else n_wx0 - 0.06
        pil_x1 = n_wx0 + 0.30 if idx == 0 else n_wx0 + 0.24
        mb.add_box(pil_x0, pil_x1, y_bot_wall, y_top_north + 0.12, nz0 - 0.05, nz1 + 0.03, "sandstone")

    # 6. Instanced Wall Lamp Sconces inside the 3 recessed arched niches
    sconce_mb = GodotMeshBuilder("Baixiang_NicheLampSconce_Mesh", mats)
    # Local origin at back wall mount center
    sconce_mb.add_cylinder((0.0, 0.0, -0.02), (0.0, 0.0, 0.02), radius=0.055, segments=6, mat_key="cast_iron")
    sconce_mb.add_cylinder((0.0, 0.0, 0.01), (0.0, 0.04, 0.14), radius=0.014, segments=6, mat_key="cast_iron")
    sconce_mb.add_cylinder((0.0, 0.04, 0.14), (0.0, 0.12, 0.14), radius=0.014, segments=6, mat_key="cast_iron")
    # Brass collar + glowing glass globe + iron cap
    sconce_mb.add_cylinder((0.0, 0.11, 0.14), (0.0, 0.15, 0.14), radius=0.042, segments=6, mat_key="brass")
    sconce_mb.add_sphere((0.0, 0.23, 0.14), radius=0.085, mat_key="lamp_glow", u_segs=10, v_segs=6)
    sconce_mb.add_cylinder((0.0, 0.30, 0.14), (0.0, 0.35, 0.14), radius=0.095, radius2=0.03, segments=8, mat_key="cast_iron")
    sconce_mesh = sconce_mb.to_mesh_data()
    for i, nx in enumerate(niche_xs):
        ny = leg1_surface_y(nx) + 1.32
        nz = L1_Z_NORTH - niche_depth + 0.01
        obj = bpy.data.objects.new(f"Baixiang_NicheLamp_{i+1:02d}", sconce_mesh)
        obj.location = g2b(nx, ny, nz)
        col.objects.link(obj)
        created_instances.append(obj)

    # 7. Cast-iron bracketed dia-48mm (r=0.024m) wrought-iron pipe handrails on both walls
    rail_r = 0.024
    rail_h = 0.92
    for wall_z, inset_sign in [(L1_Z_NORTH, +1.0), (L1_Z_SOUTH, -1.0)]:
        if inset_sign > 0:
            # North handrail starts past the open S5->S6 entry threshold (X >= 38.28)
            rail_nodes_x = [38.28, X_F1_END, X_L1_END, X_F2_END, X_L2_END, X_F3_END]
        else:
            rail_nodes_x = [X_ENTRY_START + 0.08, X_F1_START, X_F1_END, X_L1_END, X_F2_END, X_L2_END, X_F3_END]
        rz = wall_z + inset_sign * 0.085
        for i in range(len(rail_nodes_x) - 1):
            x_a, x_b = rail_nodes_x[i], rail_nodes_x[i + 1]
            y_a = leg1_surface_y(x_a) + rail_h
            y_b = leg1_surface_y(x_b) + rail_h
            mb.add_cylinder((x_a, y_a, rz), (x_b, y_b, rz), radius=rail_r, segments=8, mat_key="cast_iron")
            # Smooth elbow joint sphere at bends
            mb.add_sphere((x_a, y_a, rz), radius=rail_r * 1.08, mat_key="cast_iron", u_segs=6, v_segs=4)
        # End cap return into wall
        x_last = rail_nodes_x[-1]
        y_last = leg1_surface_y(x_last) + rail_h
        mb.add_cylinder((x_last, y_last, rz), (x_last, y_last, wall_z + inset_sign * 0.012), radius=rail_r, segments=6, mat_key="cast_iron")
        mb.add_cylinder((rail_nodes_x[0], leg1_surface_y(rail_nodes_x[0]) + rail_h, rz),
                        (rail_nodes_x[0], leg1_surface_y(rail_nodes_x[0]) + rail_h, wall_z + inset_sign * 0.012),
                        radius=rail_r, segments=6, mat_key="cast_iron")
        # Cast-iron wall rose-plate + curved bracket arms every ~1.3m
        bx = 38.60 if inset_sign > 0 else (X_ENTRY_START + 0.45)
        while bx <= X_F3_END - 0.30:
            by = leg1_surface_y(bx) + rail_h
            # Wall rose plate
            mb.add_cylinder((bx, by - 0.08, wall_z), (bx, by - 0.08, wall_z + inset_sign * 0.018), radius=0.045, segments=8, mat_key="cast_iron")
            # Bracket arm from rose plate up to pipe saddle
            mb.add_cylinder((bx, by - 0.08, wall_z + inset_sign * 0.012), (bx, by - 0.06, rz), radius=0.012, segments=6, mat_key="cast_iron")
            mb.add_cylinder((bx, by - 0.06, rz), (bx, by - rail_r, rz), radius=0.013, segments=6, mat_key="cast_iron")
            bx += 1.35

    return created_instances


# ---------------------------------------------------------------------------
# Builder 2: Leg 2 Instanced 8 x 4.0m Riveted Steel Truss Bays
# ---------------------------------------------------------------------------


def _add_h_column(
    mb: GodotMeshBuilder,
    x_center: float,
    z_center: float,
    y0: float,
    y1: float,
    flange_w: float = 0.22,
    depth_z: float = 0.20,
    t: float = 0.024,
    mat_key: str = "steel_dark",
) -> None:
    """True H-section vertical column (two Z-flanges + central web)."""
    # Front/back flanges along Z
    mb.add_box(x_center - flange_w * 0.5, x_center + flange_w * 0.5, y0, y1, z_center - depth_z * 0.5, z_center - depth_z * 0.5 + t, mat_key)
    mb.add_box(x_center - flange_w * 0.5, x_center + flange_w * 0.5, y0, y1, z_center + depth_z * 0.5 - t, z_center + depth_z * 0.5, mat_key)
    # Central web
    mb.add_box(x_center - t * 0.5, x_center + t * 0.5, y0, y1, z_center - depth_z * 0.5 + t, z_center + depth_z * 0.5 - t, mat_key)


def _add_channel_chord(
    mb: GodotMeshBuilder,
    x_center: float,
    outward_sign: float,
    y0: float,
    y1: float,
    z0: float,
    z1: float,
    depth_x: float = 0.14,
    t: float = 0.024,
    mat_key: str = "steel_dark",
) -> None:
    """250mm steel C-channel chord running along Z."""
    x_web0 = x_center + outward_sign * (depth_x * 0.5 - t) if outward_sign > 0 else x_center - depth_x * 0.5
    x_web1 = x_web0 + t
    # Vertical web
    mb.add_box(x_web0, x_web1, y0, y1, z0, z1, mat_key)
    # Bottom & top horizontal flanges (stop against inner face of web to avoid coplanar overlap)
    fx0 = x_center - depth_x * 0.5 if outward_sign > 0 else x_web1
    fx1 = x_web0 if outward_sign > 0 else x_center + depth_x * 0.5
    mb.add_box(fx0, fx1, y0, y0 + t, z0, z1, mat_key)
    mb.add_box(fx0, fx1, y1 - t, y1, z0, z1, mat_key)


def _add_truss_wall_side(
    mb: GodotMeshBuilder,
    x_wall: float,
    outward_sign: float,
    z0: float,
    z1: float,
    open_z_range: tuple[float, float] | None = None,
    include_end_cols: tuple[bool, bool] = (True, True),
) -> None:
    """Build one 4.0m side truss panel (local Y relative to deck=0, local Z in [-2, +2])."""
    y_cb0 = Y_CHORD_BOT - Y_DECK       # -0.54
    y_cb1 = y_cb0 + 0.25               # -0.29 (250mm bottom channel chord)
    y_ct0 = Y_EAVE - Y_DECK - 0.25     # +2.55
    y_ct1 = Y_EAVE - Y_DECK            # +2.80 (250mm top channel chord)
    y_rail = 1.15                      # 1.15m diamond-lattice safety grille height

    # Top & bottom 250mm channel chords run continuously
    _add_channel_chord(mb, x_wall, outward_sign, y_cb0, y_cb1, z0, z1, mat_key="steel_dark")
    _add_channel_chord(mb, x_wall, outward_sign, y_ct0, y_ct1, z0, z1, mat_key="steel_dark")

    # End H-section vertical columns at z0 and z1
    if include_end_cols[0]:
        _add_h_column(mb, x_wall, z0 + 0.10, y_cb0 + 0.006, y_ct1 - 0.006, mat_key="steel_dark")
    if include_end_cols[1]:
        _add_h_column(mb, x_wall, z1 - 0.10, y_cb0 + 0.006, y_ct1 - 0.006, mat_key="steel_dark")

    # Determine walkable/solid grille sub-segments (respecting any portal opening)
    if open_z_range is None:
        grille_segs = [(z0 + 0.20, z1 - 0.20)]
    else:
        oz0, oz1 = open_z_range
        grille_segs = []
        if oz0 > z0 + 0.25:
            grille_segs.append((z0 + 0.20, min(oz0, z1 - 0.20)))
        if oz1 < z1 - 0.25:
            grille_segs.append((max(oz1, z0 + 0.20), z1 - 0.20))

    # Tall arched viewing window rib + spandrel gussets at top
    zc = (z0 + z1) * 0.5
    arch_rx = (z1 - z0) * 0.5 - 0.22   # ~1.78m half-span
    arch_ry = 0.82
    y_spring = y_ct0 - arch_ry         # +1.73m above deck
    segs = 6
    for s in range(segs):
        a0 = math.pi * s / segs
        a1 = math.pi * (s + 1) / segs
        pz0 = zc - arch_rx * math.cos(a0)
        py0 = y_spring + arch_ry * math.sin(a0)
        pz1 = zc - arch_rx * math.cos(a1)
        py1 = y_spring + arch_ry * math.sin(a1)
        mb.add_bar((x_wall, py0, pz0), (x_wall, py1, pz1), width=0.075, thick=0.055, mat_key="steel_dark", up_hint=(1.0, 0.0, 0.0))

    # Corner riveted gusset plates (top corners + bottom corners)
    g_x0 = x_wall + outward_sign * 0.035 if outward_sign > 0 else x_wall - 0.055
    g_x1 = g_x0 + 0.020
    for z_end, sgn_z in [(z0 + 0.12, +1.0), (z1 - 0.12, -1.0)]:
        # Top gusset
        mb.add_polygon_prism_x(
            [(y_ct0, z_end), (y_ct0, z_end + sgn_z * 0.52), (y_ct0 - 0.48, z_end)],
            g_x0, g_x1, "steel_dark",
        )
        # Low-poly rivets on top gusset
        r_face = g_x1 if outward_sign > 0 else g_x0
        mb.add_rivet_row_x(
            r_face, outward_sign,
            [
                (y_ct0 - 0.070, z_end + sgn_z * 0.08),
                (y_ct0 - 0.076, z_end + sgn_z * 0.22),
                (y_ct0 - 0.082, z_end + sgn_z * 0.36),
                (y_ct0 - 0.20, z_end + sgn_z * 0.08),
                (y_ct0 - 0.34, z_end + sgn_z * 0.08),
            ],
        )
        # Bottom gusset (skip if inside portal opening)
        in_portal = open_z_range is not None and (open_z_range[0] <= z_end <= open_z_range[1])
        if not in_portal:
            mb.add_polygon_prism_x(
                [(y_cb1, z_end), (y_cb1, z_end + sgn_z * 0.48), (y_cb1 + 0.44, z_end)],
                g_x0, g_x1, "steel_dark",
            )
            mb.add_rivet_row_x(
                r_face, outward_sign,
                [
                    (y_cb1 + 0.070, z_end + sgn_z * 0.08),
                    (y_cb1 + 0.076, z_end + sgn_z * 0.22),
                    (y_cb1 + 0.082, z_end + sgn_z * 0.36),
                    (y_cb1 + 0.20, z_end + sgn_z * 0.08),
                    (y_cb1 + 0.32, z_end + sgn_z * 0.08),
                ],
            )

    # Lower X-braced flats + 1.15m diamond-lattice iron safety grilles
    for gz0, gz1 in grille_segs:
        seg_len = gz1 - gz0
        if seg_len < 0.25:
            continue
        # Horizontal sill rail (Y=+0.08) & top handrail bar (Y=+1.15m)
        mb.add_box(x_wall - 0.04, x_wall + 0.04, 0.06, 0.11, gz0, gz1, "cast_iron")
        mb.add_box(x_wall - 0.05, x_wall + 0.05, y_rail - 0.045, y_rail, gz0, gz1, "cast_iron")
        # Heavy structural X-braced steel flats across the panel
        w_a = 0.055 if outward_sign > 0 else 0.049
        w_b = 0.049 if outward_sign > 0 else 0.055
        mb.add_bar((x_wall + outward_sign * 0.014, 0.084, gz0), (x_wall + outward_sign * 0.014, y_rail - 0.044, gz1),
                   width=w_a, thick=0.012, mat_key="steel_dark", up_hint=(1.0, 0.0, 0.0))
        mb.add_bar((x_wall + outward_sign * 0.044, y_rail - 0.036, gz0), (x_wall + outward_sign * 0.044, 0.076, gz1),
                   width=w_b, thick=0.014, mat_key="steel_dark", up_hint=(1.0, 0.0, 0.0))
        # Central riveted X-brace gusset diamond
        z_mid = (gz0 + gz1) * 0.5
        y_mid = (0.08 + y_rail - 0.04) * 0.5
        mb.add_box(x_wall + outward_sign * 0.062 - 0.01, x_wall + outward_sign * 0.062 + 0.01,
                   y_mid - 0.09, y_mid + 0.09, z_mid - 0.09, z_mid + 0.09, "steel_rivet")

        # Fine 1.15m diamond-lattice iron safety grille (inward plane)
        y_g0, y_g1 = 0.11, y_rail - 0.045
        h_g = y_g1 - y_g0  # ~0.995m
        step_z = 0.78
        # Diagonal bars leaning +Z and -Z
        z_cur = gz0 - h_g
        lat_i = 0
        while z_cur < gz1 + h_g:
            lat_off = (lat_i % 3) * 0.004
            # +slope bar: (z_cur, y_g0) -> (z_cur + h_g, y_g1)
            za, ya = z_cur, y_g0
            zb, yb = z_cur + h_g, y_g1
            if zb > gz0 and za < gz1:
                t0 = max(0.0, (gz0 - za) / (zb - za))
                t1 = min(1.0, (gz1 - za) / (zb - za))
                if t1 - t0 > 0.05:
                    p_a = (x_wall - outward_sign * (0.018 + lat_off), ya + t0 * (yb - ya), za + t0 * (zb - za))
                    p_b = (x_wall - outward_sign * (0.018 + lat_off), ya + t1 * (yb - ya), za + t1 * (zb - za))
                    mb.add_bar(p_a, p_b, width=0.016 if (lat_i % 2 == 0) else 0.013, thick=0.010, mat_key="cast_iron", up_hint=(1.0, 0.0, 0.0))
            # -slope bar: (z_cur, y_g1) -> (z_cur + h_g, y_g0)
            za, ya = z_cur, y_g1
            zb, yb = z_cur + h_g, y_g0
            if zb > gz0 and za < gz1:
                t0 = max(0.0, (gz0 - za) / (zb - za))
                t1 = min(1.0, (gz1 - za) / (zb - za))
                if t1 - t0 > 0.05:
                    p_a = (x_wall - outward_sign * (0.034 + lat_off), ya + t0 * (yb - ya), za + t0 * (zb - za))
                    p_b = (x_wall - outward_sign * (0.034 + lat_off), ya + t1 * (yb - ya), za + t1 * (zb - za))
                    mb.add_bar(p_a, p_b, width=0.013 if (lat_i % 2 == 0) else 0.016, thick=0.010, mat_key="cast_iron", up_hint=(1.0, 0.0, 0.0))
            z_cur += step_z
            lat_i += 1


def build_skybridge_bay_core_mesh(mats: dict[str, bpy.types.Material]) -> bpy.types.Mesh:
    """Core 4.0m bay instanced 8x: barrel zinc roof, tie-rods, cross-beams, deck, underside pipes."""
    mb = GodotMeshBuilder("Baixiang_SkybridgeBayCore_Mesh", mats)
    # Local coords relative to (L2_X_CENTER=54.0, Y_DECK=16.80, bay_center_z)
    z0, z1 = -BAY_LEN * 0.5, BAY_LEN * 0.5  # -2.0 .. +2.0
    x_w = -L2_CLEAR_W * 0.5                 # -1.70
    x_e = +L2_CLEAR_W * 0.5                 # +1.70
    y_cb0 = Y_CHORD_BOT - Y_DECK            # -0.54 (world Y = 16.26)
    y_eave = Y_EAVE - Y_DECK                # +2.80 (world Y = 19.60)
    y_ridge = Y_RIDGE - Y_DECK              # +3.80 (world Y = 20.60)

    # 1. Transverse steel I-beams supporting deck (bottom at y = -0.54 -> world Y = 16.26m)
    for bz in (-1.90, 0.0):
        mb.add_box(x_w - 0.16, x_e + 0.16, y_cb0 + 0.004, y_cb0 + 0.03, bz - 0.09, bz + 0.09, "steel_dark")
        mb.add_box(x_w - 0.16, x_e + 0.16, y_cb0 + 0.03, -0.112, bz - 0.025, bz + 0.025, "steel_dark")

    # 2. Timber + cast-iron diamond-plate deck (top flush at local Y = 0.0 -> world Y = 16.80m)
    # Structural sub-deck
    mb.add_box(x_w + 0.004, x_e - 0.004, -0.11, -0.047, z0 + 0.002, z1 - 0.002, "steel_dark")
    # Central weathered timber planks (X = -1.15 .. +1.15)
    num_planks = 4
    plank_dz = BAY_LEN / num_planks
    for i in range(num_planks):
        pz0 = z0 + i * plank_dz + 0.004
        pz1 = z0 + (i + 1) * plank_dz - 0.004
        m_key = "timber_deck" if (i % 2 == 0) else "timber_alt"
        mb.add_box(-1.136, 1.136, -0.045, 0.0, pz0, pz1, m_key)
    # Flanking cast-iron diamond-plate strips (X = -1.70..-1.14 and +1.14..+1.70)
    for px0, px1 in [(x_w, -1.14), (1.14, x_e)]:
        mb.add_box(px0, px1, -0.044, -0.002, z0 + 0.002, z1 - 0.002, "cast_iron")
        # Subtle raised cast-iron tread ribs along the diamond-plate edges
        for rz in (-1.5, -0.5, 0.5, 1.5):
            mb.add_box(px0 + 0.04, px1 - 0.04, 0.0, 0.006, rz - 0.02, rz + 0.02, "steel_rivet")

    # 3. Arched standing-seam zinc barrel roof (Y_eave = 19.60m -> Y_ridge = 20.60m)
    roof_segs = 6
    roof_half_w = 2.15  # slight overhang past truss chords (+/-1.85)
    roof_rise = y_ridge - y_eave  # 1.00m
    roof_thick = 0.045

    def roof_pt(t: float) -> tuple[float, float]:
        # Circular/elliptical arch from t=0 (-X eave) to t=1 (+X eave)
        ang = math.pi * (1.0 - t)
        rx = roof_half_w * math.cos(ang)
        ry = y_eave + roof_rise * math.sin(ang)
        return (rx, ry)

    # Barrel shell segments
    for s in range(roof_segs):
        x_a, y_a = roof_pt(s / roof_segs)
        x_b, y_b = roof_pt((s + 1) / roof_segs)
        pts = [
            (x_a, y_a - roof_thick),
            (x_b, y_b - roof_thick),
            (x_b, y_b),
            (x_a, y_a),
        ]
        mb.add_polygon_prism_z(pts, z0 + 0.002, z1 - 0.002, "zinc_roof")
    # Standing-seam ribs every 0.50m along Z (8 seams per 4.0m bay)
    for k in range(3):
        sz = z0 + 0.67 + k * 1.33
        for s in range(roof_segs):
            x_a, y_a = roof_pt(s / roof_segs)
            x_b, y_b = roof_pt((s + 1) / roof_segs)
            seam_t = 0.034 + 0.006 * (s % 2) + 0.004 * k
            mb.add_bar((x_a, y_a + 0.026 + 0.005 * k, sz), (x_b, y_b + 0.026 + 0.005 * k, sz), width=0.028, thick=seam_t, mat_key="zinc_seam")
    # Internal structural steel arch purlin ribs at bay ends & mid-bay
    for rz in (-1.92, 0.0):
        for s in range(roof_segs):
            x_a, y_a = roof_pt(s / roof_segs)
            x_b, y_b = roof_pt((s + 1) / roof_segs)
            purlin_t = 0.088 if (s % 2 == 0) else 0.082
            mb.add_bar((x_a, y_a - 0.085, rz), (x_b, y_b - 0.085, rz), width=0.072, thick=purlin_t, mat_key="steel_dark")
        riv_m_idx = mb._m_idx("steel_rivet")
        for s in (1, 2, 4, 5):
            xr, yr = roof_pt(s / roof_segs)
            yr -= 0.085
            zr = rz + 0.040
            rr, rh = 0.016, 0.014
            base = [
                mb.bm.verts.new(g2b(xr + rr * math.cos(2.0 * math.pi * k / 3.0),
                                    yr + rr * math.sin(2.0 * math.pi * k / 3.0), zr))
                for k in range(3)
            ]
            apex = mb.bm.verts.new(g2b(xr, yr, zr + rh))
            for k in range(3):
                f = mb.bm.faces.new([base[k], base[(k + 1) % 3], apex])
                f.material_index = riv_m_idx
        for sgn in (-1.0, 1.0):
            mb.add_bar(
                (sgn * 1.78, y_eave - 0.48, rz),
                (sgn * 1.32, y_eave + 0.68, rz),
                width=0.068,
                thick=0.048,
                mat_key="steel_dark",
                up_hint=(0.0, 0.0, 1.0),
            )

    # Eave zinc gutters
    for gx in (-roof_half_w - 0.04, roof_half_w + 0.04):
        mb.add_box(gx - 0.06, gx + 0.06, y_eave - 0.12, y_eave - 0.02, z0 + 0.006, z1 - 0.006, "zinc_seam")

    # 3b. Narrow continuous clerestory louver ridge along skybridge crown (local y = 3.80..4.26m)
    mb.add_box(-0.28, 0.28, y_ridge - 0.08, y_ridge + 0.28, z0 + 0.002, z1 - 0.002, "steel_dark")
    mb.add_box(-0.31, 0.31, y_ridge + 0.10, y_ridge + 0.145, z0 + 0.004, z1 - 0.004, "zinc_seam")
    mb.add_box(-0.31, 0.31, y_ridge + 0.20, y_ridge + 0.245, z0 + 0.004, z1 - 0.004, "zinc_seam")
    for rz in (-1.92, 0.0):
        for sgn in (-1.0, 1.0):
            mb.add_box(sgn * 0.28 - 0.025, sgn * 0.28 + 0.025, y_ridge - 0.02, y_ridge + 0.29, rz - 0.03, rz + 0.03, "cast_iron")
    mb.add_polygon_prism_z(
        [(-0.46, y_ridge + 0.27), (0.46, y_ridge + 0.27), (0.0, y_ridge + 0.46)],
        z0 + 0.002,
        z1 - 0.002,
        "teal_copper",
    )

    # 4. Overhead turnbuckle tie-rods (at bay end z=-1.92 and diagonal wind ties)
    y_tie = y_eave - 0.12  # world Y = 19.48m
    mb.add_cylinder((-1.82, y_tie, -1.92), (-0.18, y_tie, -1.92), radius=0.016, segments=4, mat_key="steel_dark")
    mb.add_cylinder((0.18, y_tie, -1.92), (1.82, y_tie, -1.92), radius=0.016, segments=4, mat_key="steel_dark")
    # Central hexagonal turnbuckle sleeve + brass locknuts
    mb.add_cylinder((-0.18, y_tie, -1.92), (0.18, y_tie, -1.92), radius=0.032, segments=4, mat_key="steel_rivet")
    mb.add_cylinder((-0.22, y_tie, -1.92), (-0.18, y_tie, -1.92), radius=0.026, segments=6, mat_key="brass")
    mb.add_cylinder((0.18, y_tie, -1.92), (0.22, y_tie, -1.92), radius=0.026, segments=6, mat_key="brass")
    # Overhead diagonal wind-bracing tie-rods
    mb.add_cylinder((-1.80, y_tie + 0.010, -1.90), (1.80, y_tie + 0.010, 1.90), radius=0.011, segments=4, mat_key="steel_dark")
    mb.add_cylinder((1.80, y_tie + 0.032, -1.90), (-1.80, y_tie + 0.032, 1.90), radius=0.011, segments=4, mat_key="steel_dark")

    # 5. Underside clamped dia-160mm steam & dia-110mm water pipes (Y_min >= 16.02m!)
    # Local Y = -0.665 -> world Y = 16.80 - 0.665 = 16.135m
    # Steam pipe r=0.080m -> bottom local Y = -0.745 -> world Y = 16.055m (>= 16.02m!)
    # Water pipe r=0.055m -> bottom local Y = -0.720 -> world Y = 16.080m (>= 16.02m!)
    y_pipe = -0.665
    x_steam = -0.68
    x_water = +0.68
    mb.add_cylinder((x_steam, y_pipe, z0), (x_steam, y_pipe, z1), radius=0.080, segments=6, mat_key="zinc_roof")
    mb.add_cylinder((x_water, y_pipe, z0), (x_water, y_pipe, z1), radius=0.055, segments=6, mat_key="teal_copper")
    # Pipe flanges at z = 0.0 (max radius 0.105 -> bottom local Y = -0.770 -> world Y = 16.030m >= 16.02m!)
    mb.add_cylinder((x_steam, y_pipe, -0.04), (x_steam, y_pipe, 0.04), radius=0.105, segments=8, mat_key="brass")
    mb.add_cylinder((x_water, y_pipe, -0.035), (x_water, y_pipe, 0.035), radius=0.080, segments=8, mat_key="cast_iron")
    # Clamped steel U-hanger brackets every 2.0m (bottom local Y = -0.768 -> world Y = 16.032m >= 16.02m!)
    for cz in (-1.90, 0.65):
        for px, pr in [(x_steam, 0.080), (x_water, 0.055)]:
            # Vertical hanger rods from cross-beam bottom (y=-0.54) to pipe clamp
            mb.add_box(px - pr - 0.025, px - pr - 0.005, y_pipe - pr - 0.015, y_cb0, cz - 0.022, cz + 0.022, "cast_iron")
            mb.add_box(px + pr + 0.005, px + pr + 0.025, y_pipe - pr - 0.015, y_cb0, cz - 0.022, cz + 0.022, "cast_iron")
            # Bottom clamp saddle bar (steam: -0.665 - 0.080 - 0.022 = -0.767 -> world Y = 16.033m >= 16.02m!)
            mb.add_box(px - pr - 0.028, px + pr + 0.028, y_pipe - pr - 0.022, y_pipe - pr + 0.004, cz - 0.026, cz + 0.026, "cast_iron")

    return mb.to_mesh_data()


def build_skybridge_instanced_bays(
    mats: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
) -> list[bpy.types.Object]:
    """Create 8 x 4.0m instanced riveted steel truss bays + 3 expansion joints + 4 caged industrial lamps."""
    objs: list[bpy.types.Object] = []

    # Shared core bay mesh (instanced 8x!)
    core_mesh = build_skybridge_bay_core_mesh(mats)

    # Shared standard truss side meshes (West -X instanced 7x; East +X instanced 6x)
    mb_west_std = GodotMeshBuilder("Baixiang_TrussSideWest_Mesh", mats)
    _add_truss_wall_side(mb_west_std, x_wall=-1.85, outward_sign=-1.0, z0=-2.0, z1=2.0)
    mesh_west_std = mb_west_std.to_mesh_data()

    mb_east_std = GodotMeshBuilder("Baixiang_TrussSideEast_Mesh", mats)
    _add_truss_wall_side(mb_east_std, x_wall=+1.85, outward_sign=+1.0, z0=-2.0, z1=2.0)
    mesh_east_std = mb_east_std.to_mesh_data()

    # Bay 0 West side: open at Z_world = -25.70..-24.00 (local z = +0.30..+2.00) for Leg 1 vestibule entry
    mb_west_b0 = GodotMeshBuilder("Baixiang_TrussSideWest_Bay0_Mesh", mats)
    _add_truss_wall_side(
        mb_west_b0, x_wall=-1.85, outward_sign=-1.0, z0=-2.0, z1=2.0,
        open_z_range=(0.30, 2.00), include_end_cols=(True, False),
    )
    mesh_west_b0 = mb_west_b0.to_mesh_data()

    # Bay 3 East side (Z_world = -40..-36, center -38): open at Z_world = -40.0..-38.8 (local z = -2.0..-0.80) for East Balcony portal
    mb_east_b3 = GodotMeshBuilder("Baixiang_TrussSideEast_PortalSouth_Mesh", mats)
    _add_truss_wall_side(
        mb_east_b3, x_wall=+1.85, outward_sign=+1.0, z0=-2.0, z1=2.0,
        open_z_range=(-2.00, -0.80), include_end_cols=(False, True),
    )
    mesh_east_b3 = mb_east_b3.to_mesh_data()

    # Bay 4 East side (Z_world = -44..-40, center -42): open at Z_world = -41.2..-40.0 (local z = +0.80..+2.00) for East Balcony portal
    mb_east_b4 = GodotMeshBuilder("Baixiang_TrussSideEast_PortalNorth_Mesh", mats)
    _add_truss_wall_side(
        mb_east_b4, x_wall=+1.85, outward_sign=+1.0, z0=-2.0, z1=2.0,
        open_z_range=(0.80, 2.00), include_end_cols=(True, False),
    )
    mesh_east_b4 = mb_east_b4.to_mesh_data()

    # Bay 7 East side (Z_world = -56..-52, center -54): open at Z_world = -56.0..-54.0 (local z = -2.00..0.00) for S6->S7 East exit
    mb_east_b7 = GodotMeshBuilder("Baixiang_TrussSideEast_NorthExit_Mesh", mats)
    _add_truss_wall_side(
        mb_east_b7, x_wall=+1.85, outward_sign=+1.0, z0=-2.0, z1=2.0,
        open_z_range=(-2.00, 0.00), include_end_cols=(False, True),
    )
    mesh_east_b7 = mb_east_b7.to_mesh_data()

    for i in range(NUM_BAYS):
        bay_zc = L2_Z_START - (i + 0.5) * BAY_LEN  # -26, -30, -34, -38, -42, -46, -50, -54
        loc_b = g2b(L2_X_CENTER, Y_DECK, bay_zc)

        o_core = bpy.data.objects.new(f"Baixiang_BayCore_{i+1:02d}", core_mesh)
        o_core.location = loc_b
        col.objects.link(o_core)
        objs.append(o_core)

        o_west = bpy.data.objects.new(
            f"Baixiang_TrussWest_{i+1:02d}",
            mesh_west_b0 if i == 0 else mesh_west_std,
        )
        o_west.location = loc_b
        col.objects.link(o_west)
        objs.append(o_west)

        if i == 3:
            e_mesh = mesh_east_b3
        elif i == 4:
            e_mesh = mesh_east_b4
        elif i == NUM_BAYS - 1:
            e_mesh = mesh_east_b7
        else:
            e_mesh = mesh_east_std
        o_east = bpy.data.objects.new(f"Baixiang_TrussEast_{i+1:02d}", e_mesh)
        o_east.location = loc_b
        col.objects.link(o_east)
        objs.append(o_east)

    # 3 Deck Expansion Joints at Z = -32.0, -40.0, -48.0
    mb_exp = GodotMeshBuilder("Baixiang_ExpansionJoints", mats)
    for ez in (-32.0, -40.0, -48.0):
        mb_exp.add_box(L2_X_WEST, L2_X_EAST, Y_DECK - 0.008, Y_DECK + 0.009, ez - 0.09, ez - 0.015, "steel_rivet")
        mb_exp.add_box(L2_X_WEST, L2_X_EAST, Y_DECK - 0.008, Y_DECK + 0.009, ez + 0.015, ez + 0.09, "steel_rivet")
        mb_exp.add_box(L2_X_WEST, L2_X_EAST, Y_DECK - 0.020, Y_DECK - 0.002, ez - 0.015, ez + 0.015, "cast_iron")
    objs.append(mb_exp.finalize_object(col))

    # 4 Instanced Caged Industrial Glass Lamps @ 8.0m spacing (Z = -28, -36, -44, -52)
    mb_lamp = GodotMeshBuilder("Baixiang_IndustrialLamp_Mesh", mats)
    # Local origin at ceiling attachment (X=54.0, Y=20.48, Z=lamp_z)
    mb_lamp.add_cylinder((0.0, 0.0, 0.0), (0.0, -0.58, 0.0), radius=0.016, segments=6, mat_key="cast_iron")
    mb_lamp.add_cylinder((0.0, -0.54, 0.0), (0.0, -0.62, 0.0), radius=0.055, segments=8, mat_key="brass")
    # Enamel industrial cone shade
    mb_lamp.add_cylinder((0.0, -0.60, 0.0), (0.0, -0.74, 0.0), radius=0.06, radius2=0.26, segments=12, mat_key="teal_copper")
    # Glowing glass jar bulb
    mb_lamp.add_cylinder((0.0, -0.72, 0.0), (0.0, -0.96, 0.0), radius=0.085, segments=10, mat_key="lamp_glow")
    mb_lamp.add_sphere((0.0, -0.96, 0.0), radius=0.085, mat_key="lamp_glow", u_segs=10, v_segs=6)
    # Protective wire cage (4 vertical ribs + bottom ring)
    for k in range(4):
        ang = k * math.pi * 0.5 + math.pi * 0.25
        cx, cz = 0.11 * math.cos(ang), 0.11 * math.sin(ang)
        mb_lamp.add_cylinder((cx, -0.72, cz), (cx, -1.03, cz), radius=0.008, segments=5, mat_key="cast_iron")
        mb_lamp.add_cylinder((cx, -1.03, cz), (0.0, -1.08, 0.0), radius=0.008, segments=5, mat_key="cast_iron")
    for k in range(8):
        a0 = 2.0 * math.pi * k / 8
        a1 = 2.0 * math.pi * (k + 1) / 8
        mb_lamp.add_cylinder(
            (0.11 * math.cos(a0), -0.92, 0.11 * math.sin(a0)),
            (0.11 * math.cos(a1), -0.92, 0.11 * math.sin(a1)),
            radius=0.007, segments=5, mat_key="cast_iron",
        )
    lamp_mesh = mb_lamp.to_mesh_data()
    for idx, lz in enumerate((-28.0, -36.0, -44.0, -52.0)):
        o_lamp = bpy.data.objects.new(f"Baixiang_IndustrialLamp_{idx+1:02d}", lamp_mesh)
        o_lamp.location = g2b(L2_X_CENTER, Y_RIDGE - 0.10, lz)
        col.objects.link(o_lamp)
        objs.append(o_lamp)

    return objs


# ---------------------------------------------------------------------------
# Builder 3: Mid-Span Masonry Pier Tower (Z=-40, Y=0..21.6m) + East Balcony
# ---------------------------------------------------------------------------


def build_midspan_pier_and_balcony(
    mb: GodotMeshBuilder,
    mats: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
) -> list[bpy.types.Object]:
    created: list[bpy.types.Object] = []

    # 1. Ground Plinth & Damp Base (Y = 0.0 .. 2.4m)
    mb.add_box(51.20, 56.80, 0.00, 1.10, PIER_Z - 2.60, PIER_Z + 2.60, "sandstone_damp")
    mb.add_box(51.45, 56.55, 1.10, 2.40, PIER_Z - 2.35, PIER_Z + 2.35, "sandstone")

    # 2. Monumental Tatsuno Red-Brick & Sandstone Banded Shaft (Y = 2.4 .. 15.6m)
    px0, px1 = 51.75, 56.25
    pz0, pz1 = PIER_Z - 2.10, PIER_Z + 2.10
    mb.add_box(px0, px1, 2.40, 15.60, pz0, pz1, "red_brick")
    # Horizontal white stone Tatsuno band courses every 2.4m
    for by in (4.80, 7.20, 9.60, 12.00, 14.40):
        mb.add_box(px0 - 0.06, px1 + 0.06, by, by + 0.24, pz0 - 0.06, pz1 + 0.06, "white_stone")
    # Corner sandstone quoins (alternating courses)
    for qy in range(3, 15):
        y_q0 = float(qy)
        y_q1 = y_q0 + 0.45
        for cx in (px0 - 0.05, px1 - 0.35):
            for cz in (pz0 - 0.05, pz1 - 0.35):
                mb.add_box(cx, cx + 0.40, y_q0, y_q1, cz, cz + 0.40, "sandstone")
    # 2b. Vertical blind brick arches (segs=5) & cast-iron cross tie-rod anchors on all 4 shaft faces
    def _add_blind_arch_and_anchors(is_x_face: bool, face_coord: float, n_sign: float) -> None:
        d0 = face_coord + n_sign * 0.018
        d1 = face_coord + n_sign * 0.115
        vd0 = face_coord + n_sign * 0.020
        vd1 = face_coord + n_sign * 0.130
        ad0 = face_coord + n_sign * 0.085
        ad1 = face_coord + n_sign * 0.125
        y_pil0, y_spring, arch_ry = 2.44, 12.85, 0.90
        if is_x_face:
            centers = (PIER_Z - 0.78, PIER_Z + 0.78)
            pil_pos = (PIER_Z - 1.46, PIER_Z, PIER_Z + 1.46)
            arch_rx = 0.56
            for pp in pil_pos:
                mb.add_box(min(d0, d1), max(d0, d1), y_pil0, y_spring, pp - 0.12, pp + 0.12, "red_brick")
            mb.add_box(min(vd0, vd1), max(vd0, vd1), y_spring - 0.09, y_spring + 0.07, PIER_Z - 1.62, PIER_Z + 1.62, "sandstone")
            for cz in centers:
                for s in range(5):
                    a0, a1 = math.pi * s / 5.0, math.pi * (s + 1) / 5.0
                    p0 = ((vd0 + vd1) * 0.5, y_spring + arch_ry * math.sin(a0), cz - arch_rx * math.cos(a0))
                    p1 = ((vd0 + vd1) * 0.5, y_spring + arch_ry * math.sin(a1), cz - arch_rx * math.cos(a1))
                    mb.add_bar(p0, p1, width=0.14, thick=abs(vd1 - vd0), mat_key="white_stone", up_hint=(1.0, 0.0, 0.0))
                for ay in (7.32, 12.12):
                    ax = (ad0 + ad1) * 0.5
                    mb.add_bar((ax, ay - 0.22, cz - 0.18), (ax, ay + 0.22, cz + 0.18), width=0.055, thick=0.036, mat_key="cast_iron", up_hint=(1.0, 0.0, 0.0))
                    mb.add_bar((ax, ay + 0.22, cz - 0.18), (ax, ay - 0.22, cz + 0.18), width=0.055, thick=0.036, mat_key="cast_iron", up_hint=(1.0, 0.0, 0.0))
        else:
            centers = (L2_X_CENTER - 0.85, L2_X_CENTER + 0.85)
            pil_pos = (L2_X_CENTER - 1.59, L2_X_CENTER, L2_X_CENTER + 1.59)
            arch_rx = 0.62
            for pp in pil_pos:
                mb.add_box(pp - 0.12, pp + 0.12, y_pil0, y_spring, min(d0, d1), max(d0, d1), "red_brick")
            mb.add_box(L2_X_CENTER - 1.75, L2_X_CENTER + 1.75, y_spring - 0.09, y_spring + 0.07, min(vd0, vd1), max(vd0, vd1), "sandstone")
            for cx in centers:
                for s in range(5):
                    a0, a1 = math.pi * s / 5.0, math.pi * (s + 1) / 5.0
                    p0 = (cx - arch_rx * math.cos(a0), y_spring + arch_ry * math.sin(a0), (vd0 + vd1) * 0.5)
                    p1 = (cx - arch_rx * math.cos(a1), y_spring + arch_ry * math.sin(a1), (vd0 + vd1) * 0.5)
                    mb.add_bar(p0, p1, width=0.14, thick=abs(vd1 - vd0), mat_key="white_stone", up_hint=(0.0, 0.0, 1.0))
                for ay in (7.32, 12.12):
                    az = (ad0 + ad1) * 0.5
                    mb.add_bar((cx - 0.18, ay - 0.22, az), (cx + 0.18, ay + 0.22, az), width=0.055, thick=0.036, mat_key="cast_iron", up_hint=(0.0, 0.0, 1.0))
                    mb.add_bar((cx - 0.18, ay + 0.22, az), (cx + 0.18, ay - 0.22, az), width=0.055, thick=0.036, mat_key="cast_iron", up_hint=(0.0, 0.0, 1.0))

    _add_blind_arch_and_anchors(True, px0, -1.0)
    _add_blind_arch_and_anchors(True, px1, +1.0)
    _add_blind_arch_and_anchors(False, pz0, -1.0)
    _add_blind_arch_and_anchors(False, pz1, +1.0)
    # Corbeled Sandstone Capital supporting Skybridge (Y = 15.6 .. 16.5m)
    mb.add_box(51.55, 56.45, 15.60, 16.00, PIER_Z - 2.25, PIER_Z + 2.25, "sandstone")
    mb.add_box(51.35, 56.65, 16.00, 16.50, PIER_Z - 2.40, PIER_Z + 2.40, "white_stone")

    # 3. Bridge-Level Portal Pilasters (Y = 16.5 .. 20.6m)
    # Framing the skybridge at Z = -42.1..-41.2 and Z = -38.8..-37.9
    # Leaving Z = -41.2..-38.8 east portal COMPLETELY OPEN!
    for pil_z0, pil_z1 in [(PIER_Z - 2.10, PORTAL_Z0), (PORTAL_Z1, PIER_Z + 2.10)]:
        # West (-X) pilaster
        mb.add_box(51.60, 52.28, 16.50, 20.60, pil_z0, pil_z1, "red_brick")
        mb.add_box(51.56, 52.30, 18.40, 18.60, pil_z0 - 0.03, pil_z1 + 0.03, "white_stone")
        # East (+X) pilaster
        mb.add_box(55.72, 56.35, 16.50, 20.60, pil_z0, pil_z1, "red_brick")
        mb.add_box(55.70, 56.38, 18.40, 18.60, pil_z0 - 0.03, pil_z1 + 0.03, "white_stone")
    # East portal stone lintel & arch header above Z = -41.2..-38.8 (Y = 19.65 .. 20.60)
    mb.add_box(55.72, 56.38, 19.65, 20.60, PORTAL_Z0, PORTAL_Z1, "white_stone")
    mb.add_box(51.60, 52.28, 19.65, 20.60, PORTAL_Z0, PORTAL_Z1, "white_stone")

    # 4. Crowning Attic & Parapet Cap + Hipped Xiaoqingwa/Copper Lantern Roof & Finial
    mb.add_box(51.45, 56.55, 20.60, 21.15, PIER_Z - 2.25, PIER_Z + 2.25, "sandstone")
    mb.add_box(51.65, 56.35, 21.15, 21.48, PIER_Z - 2.05, PIER_Z + 2.05, "red_brick")
    mb.add_box(51.50, 56.50, 21.48, 21.60, PIER_Z - 2.18, PIER_Z + 2.18, "teal_copper")

    def _add_hip_frustum(x0b, x1b, z0b, z1b, yb, x0t, x1t, z0t, z1t, yt, mat_key: str) -> None:
        m_idx = mb._m_idx(mat_key)
        vb = [mb.bm.verts.new(g2b(x0b, yb, z0b)), mb.bm.verts.new(g2b(x1b, yb, z0b)),
              mb.bm.verts.new(g2b(x1b, yb, z1b)), mb.bm.verts.new(g2b(x0b, yb, z1b))]
        vt = [mb.bm.verts.new(g2b(x0t, yt, z0t)), mb.bm.verts.new(g2b(x1t, yt, z0t)),
              mb.bm.verts.new(g2b(x1t, yt, z1t)), mb.bm.verts.new(g2b(x0t, yt, z1t))]
        all_v = vb + vt
        for fi in ((0, 3, 2, 1), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
            f = mb.bm.faces.new([all_v[i] for i in fi])
            f.material_index = m_idx

    def _add_pyramid(x0b, x1b, z0b, z1b, yb, cx, cy, cz, mat_key: str) -> None:
        m_idx = mb._m_idx(mat_key)
        vb = [mb.bm.verts.new(g2b(x0b, yb, z0b)), mb.bm.verts.new(g2b(x1b, yb, z0b)),
              mb.bm.verts.new(g2b(x1b, yb, z1b)), mb.bm.verts.new(g2b(x0b, yb, z1b))]
        va = mb.bm.verts.new(g2b(cx, cy, cz))
        f_bot = mb.bm.faces.new([vb[0], vb[3], vb[2], vb[1]])
        f_bot.material_index = m_idx
        for i in range(4):
            f = mb.bm.faces.new([vb[i], vb[(i + 1) % 4], va])
            f.material_index = m_idx

    lx0b, lx1b, lz0b, lz1b, lyb = 51.25, 56.75, PIER_Z - 2.42, PIER_Z + 2.42, 21.56
    lx0t, lx1t, lz0t, lz1t, lyt = 52.95, 55.05, PIER_Z - 0.95, PIER_Z + 0.95, 22.85
    _add_hip_frustum(lx0b, lx1b, lz0b, lz1b, lyb, lx0t, lx1t, lz0t, lz1t, lyt, "teal_copper")
    for xb, xt, zb, zt in (
        (lx0b, lx0t, lz0b, lz0t), (lx1b, lx1t, lz0b, lz0t),
        (lx1b, lx1t, lz1b, lz1t), (lx0b, lx0t, lz1b, lz1t),
    ):
        mb.add_bar((xb, lyb + 0.02, zb), (xt, lyt + 0.02, zt), width=0.08, thick=0.07, mat_key="cast_iron")
    for frac in (0.25, 0.50, 0.75):
        mx_b = lx0b + frac * (lx1b - lx0b)
        mx_t = lx0t + frac * (lx1t - lx0t)
        mz_b = lz0b + frac * (lz1b - lz0b)
        mz_t = lz0t + frac * (lz1t - lz0t)
        mb.add_bar((mx_b, lyb + 0.025, lz0b), (mx_t, lyt + 0.025, lz0t), width=0.036, thick=0.04, mat_key="zinc_seam")
        mb.add_bar((mx_b, lyb + 0.025, lz1b), (mx_t, lyt + 0.025, lz1t), width=0.036, thick=0.04, mat_key="zinc_seam")
        mb.add_bar((lx0b, lyb + 0.025, mz_b), (lx0t, lyt + 0.025, mz_t), width=0.036, thick=0.04, mat_key="zinc_seam")
        mb.add_bar((lx1b, lyb + 0.025, mz_b), (lx1t, lyt + 0.025, mz_t), width=0.036, thick=0.04, mat_key="zinc_seam")

    mb.add_box(53.15, 54.85, 22.85, 23.48, PIER_Z - 0.75, PIER_Z + 0.75, "steel_dark")
    for cx in (53.08, 54.92):
        for cz in (PIER_Z - 0.82, PIER_Z + 0.82):
            mb.add_box(cx - 0.06, cx + 0.06, 22.85, 23.55, cz - 0.06, cz + 0.06, "cast_iron")
    mb.add_box(53.10, 54.90, 23.06, 23.12, PIER_Z - 0.80, PIER_Z + 0.80, "zinc_seam")
    mb.add_box(53.10, 54.90, 23.26, 23.32, PIER_Z - 0.80, PIER_Z + 0.80, "zinc_seam")
    mb.add_box(52.85, 55.15, 23.48, 23.58, PIER_Z - 1.05, PIER_Z + 1.05, "teal_copper")

    ux0, ux1, uz0, uz1 = 52.78, 55.22, PIER_Z - 1.12, PIER_Z + 1.12
    _add_pyramid(ux0, ux1, uz0, uz1, 23.58, L2_X_CENTER, 24.48, PIER_Z, "teal_copper")
    for xb, zb in ((ux0, uz0), (ux1, uz0), (ux1, uz1), (ux0, uz1)):
        mb.add_bar((xb, 23.60, zb), (L2_X_CENTER, 24.50, PIER_Z), width=0.06, thick=0.055, mat_key="cast_iron")

    mb.add_box(L2_X_CENTER - 0.14, L2_X_CENTER + 0.14, 24.42, 24.58, PIER_Z - 0.14, PIER_Z + 0.14, "steel_dark")
    mb.add_cylinder((L2_X_CENTER, 24.58, PIER_Z), (L2_X_CENTER, 25.78, PIER_Z), radius=0.055, radius2=0.022, segments=4, mat_key="steel_dark")
    mb.add_sphere((L2_X_CENTER, 24.88, PIER_Z), radius=0.095, mat_key="brass", u_segs=5, v_segs=3)
    mb.add_box(L2_X_CENTER - 0.065, L2_X_CENTER + 0.065, 25.39, 25.51, PIER_Z - 0.065, PIER_Z + 0.065, "steel_rivet")
    mb.add_bar((L2_X_CENTER - 0.28, 25.55, PIER_Z), (L2_X_CENTER + 0.28, 25.55, PIER_Z), width=0.028, thick=0.028, mat_key="cast_iron")
    mb.add_bar((L2_X_CENTER, 25.55, PIER_Z - 0.28), (L2_X_CENTER, 25.55, PIER_Z + 0.28), width=0.028, thick=0.028, mat_key="cast_iron")
    mb.add_cylinder((L2_X_CENTER, 25.78, PIER_Z), (L2_X_CENTER, 25.98, PIER_Z), radius=0.032, radius2=0.0, segments=4, mat_key="cast_iron")

    # 5. +1.50m East Cantilevered Viewing Balcony (X=+55.95..+57.45, Z=-41.8..-38.2, Y=16.80m)
    # Flush threshold bridge from skybridge deck X=55.70 to balcony X=55.95
    mb.add_box(L2_X_EAST, BALCONY_X0, Y_DECK - 0.16, Y_DECK, PORTAL_Z0, PORTAL_Z1, "cast_iron")
    # Balcony perimeter cast-iron frame & steel sub-slab
    mb.add_box(BALCONY_X0, BALCONY_X1, Y_DECK - 0.16, Y_DECK - 0.045, BALCONY_Z0, BALCONY_Z1, "cast_iron")
    # Balcony timber planks (top flush at Y = 16.80m)
    n_bplanks = 12
    bdz = (BALCONY_Z1 - BALCONY_Z0 - 0.16) / n_bplanks
    for i in range(n_bplanks):
        bz0 = BALCONY_Z0 + 0.08 + i * bdz + 0.004
        bz1 = BALCONY_Z0 + 0.08 + (i + 1) * bdz - 0.004
        mb.add_box(BALCONY_X0 + 0.06, BALCONY_X1 - 0.08, Y_DECK - 0.045, Y_DECK, bz0, bz1,
                   "timber_deck" if i % 2 == 0 else "timber_alt")
    # Cast-iron balcony fascia curb
    mb.add_box(BALCONY_X1 - 0.08, BALCONY_X1, Y_DECK - 0.18, Y_DECK + 0.04, BALCONY_Z0, BALCONY_Z1, "cast_iron")
    mb.add_box(BALCONY_X0, BALCONY_X1, Y_DECK - 0.18, Y_DECK + 0.04, BALCONY_Z0, BALCONY_Z0 + 0.08, "cast_iron")
    mb.add_box(BALCONY_X0, BALCONY_X1, Y_DECK - 0.18, Y_DECK + 0.04, BALCONY_Z1 - 0.08, BALCONY_Z1, "cast_iron")

    # Balcony 1.15m wrought-iron balustrade (East, North, South edges)
    y_br = Y_DECK + 1.15
    # Corner & mid posts
    balcony_posts = [
        (BALCONY_X1 - 0.04, BALCONY_Z0 + 0.04),
        (BALCONY_X1 - 0.04, PIER_Z),
        (BALCONY_X1 - 0.04, BALCONY_Z1 - 0.04),
        (BALCONY_X0 + 0.04, BALCONY_Z0 + 0.04),
        (BALCONY_X0 + 0.04, BALCONY_Z1 - 0.04),
    ]
    for bx, bz in balcony_posts:
        mb.add_box(bx - 0.035, bx + 0.035, Y_DECK, y_br + 0.04, bz - 0.035, bz + 0.035, "cast_iron")
        mb.add_sphere((bx, y_br + 0.075, bz), radius=0.042, mat_key="brass", u_segs=6, v_segs=4)
    # Top & bottom rails
    mb.add_box(BALCONY_X1 - 0.07, BALCONY_X1 - 0.01, y_br - 0.045, y_br, BALCONY_Z0, BALCONY_Z1, "cast_iron")
    mb.add_box(BALCONY_X1 - 0.07, BALCONY_X1 - 0.01, Y_DECK + 0.06, Y_DECK + 0.10, BALCONY_Z0, BALCONY_Z1, "cast_iron")
    for bz in (BALCONY_Z0 + 0.04, BALCONY_Z1 - 0.04):
        mb.add_box(BALCONY_X0, BALCONY_X1, y_br - 0.045, y_br, bz - 0.03, bz + 0.03, "cast_iron")
        mb.add_box(BALCONY_X0, BALCONY_X1, Y_DECK + 0.06, Y_DECK + 0.10, bz - 0.03, bz + 0.03, "cast_iron")
    # Vertical + diamond pickets on east balcony rail
    for k in range(18):
        pz = BALCONY_Z0 + 0.12 + k * ((BALCONY_Z1 - BALCONY_Z0 - 0.24) / 17.0)
        mb.add_box(BALCONY_X1 - 0.05, BALCONY_X1 - 0.03, Y_DECK + 0.10, y_br - 0.045, pz - 0.01, pz + 0.01, "cast_iron")
    for bz in (BALCONY_Z0 + 0.04, BALCONY_Z1 - 0.04):
        for k in range(7):
            px = BALCONY_X0 + 0.12 + k * ((BALCONY_X1 - BALCONY_X0 - 0.24) / 6.0)
            mb.add_box(px - 0.01, px + 0.01, Y_DECK + 0.10, y_br - 0.045, bz - 0.01, bz + 0.01, "cast_iron")

    # 6. 3 Instanced Scrolled Cast-Iron Corbel Brackets (Z = -41.4, -40.0, -38.6)
    mb_corbel = GodotMeshBuilder("Baixiang_CorbelBracket_Mesh", mats)
    # Local origin at (X=55.95, Y=16.64, Z=bracket_z), projecting +X by 1.42m and down -Y by 1.75m
    # Wall mounting plate
    mb_corbel.add_box(-0.04, 0.04, -1.78, 0.0, -0.09, 0.09, "cast_iron")
    # Top horizontal flange under balcony
    mb_corbel.add_box(0.0, 1.42, -0.07, 0.0, -0.06, 0.06, "cast_iron")
    # Curved main diagonal rib (concave arc from (0.04, -1.70) to (1.38, -0.06))
    c_segs = 6
    for s in range(c_segs):
        t0 = s / c_segs
        t1 = (s + 1) / c_segs
        # Smooth quadratic curve
        p0 = (0.04 + 1.34 * t0, -1.70 * ((1.0 - t0) ** 1.45) - 0.06, 0.0)
        p1 = (0.04 + 1.34 * t1, -1.70 * ((1.0 - t1) ** 1.45) - 0.06, 0.0)
        mb_corbel.add_bar(p0, p1, width=0.07, thick=0.09, mat_key="cast_iron", up_hint=(0.0, 0.0, 1.0))
    # Ornamental C-scroll volute rings inside spandrel
    for cx, cy, r_ring in [(0.42, -0.46, 0.28), (0.88, -0.24, 0.14), (0.20, -1.02, 0.14)]:
        r_segs = 6
        for s in range(r_segs):
            a0 = 2.0 * math.pi * s / r_segs
            a1 = 2.0 * math.pi * (s + 1) / r_segs
            mb_corbel.add_bar(
                (cx + r_ring * math.cos(a0), cy + r_ring * math.sin(a0), 0.0),
                (cx + r_ring * math.cos(a1), cy + r_ring * math.sin(a1), 0.0),
                width=0.032, thick=0.045, mat_key="cast_iron", up_hint=(0.0, 0.0, 1.0),
            )
        mb_corbel.add_cylinder((cx, cy, -0.03), (cx, cy, 0.03), radius=0.035, segments=6, mat_key="brass")

    corbel_mesh = mb_corbel.to_mesh_data()
    for idx, cz in enumerate((-41.40, -40.00, -38.60)):
        o_c = bpy.data.objects.new(f"Baixiang_CorbelBracket_{idx+1:02d}", corbel_mesh)
        o_c.location = g2b(BALCONY_X0, Y_DECK - 0.16, cz)
        col.objects.link(o_c)
        created.append(o_c)

    return created


# ---------------------------------------------------------------------------
# Builder 4: Smooth Colliders (-colonly)
# ---------------------------------------------------------------------------


def build_colliders(
    mats: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []

    # 1. Leg 1 Smooth 23.81 deg Stair Ramps + Landings + Vestibule (-colonly)
    mb_l1 = GodotMeshBuilder("Baixiang_Leg1_StairRamps-colonly", mats)
    # Entry threshold
    mb_l1.add_box(X_ENTRY_START, X_F1_START, Y_BASE - 0.25, Y_BASE, L1_Z_NORTH, L1_Z_SOUTH, "collider")
    # Flight 1 smooth 23.81 deg ramp
    mb_l1.add_sloped_prism_x(X_F1_START, X_F1_END, Y_BASE - 0.25, Y_BASE, Y_L1 - 0.25, Y_L1, L1_Z_NORTH, L1_Z_SOUTH, "collider")
    # Landing 1
    mb_l1.add_box(X_F1_END, X_L1_END, Y_L1 - 0.25, Y_L1, L1_Z_NORTH, L1_Z_SOUTH, "collider")
    # Flight 2 smooth 23.81 deg ramp
    mb_l1.add_sloped_prism_x(X_L1_END, X_F2_END, Y_L1 - 0.25, Y_L1, Y_L2 - 0.25, Y_L2, L1_Z_NORTH, L1_Z_SOUTH, "collider")
    # Landing 2
    mb_l1.add_box(X_F2_END, X_L2_END, Y_L2 - 0.25, Y_L2, L1_Z_NORTH, L1_Z_SOUTH, "collider")
    # Flight 3 smooth 23.81 deg ramp
    mb_l1.add_sloped_prism_x(X_L2_END, X_F3_END, Y_L2 - 0.25, Y_L2, Y_DECK - 0.25, Y_DECK, L1_Z_NORTH, L1_Z_SOUTH, "collider")
    # Top corner vestibule floor
    mb_l1.add_box(L2_X_WEST, L2_X_EAST, Y_DECK - 0.25, Y_DECK, -23.95, -20.25, "collider")
    objs.append(mb_l1.finalize_object(col))

    # 2. Leg 2 Skybridge Deck + East Cantilevered Balcony (-colonly)
    mb_l2 = GodotMeshBuilder("Baixiang_Leg2_DeckBalcony-colonly", mats)
    mb_l2.add_box(L2_X_WEST, L2_X_EAST, Y_DECK - 0.22, Y_DECK, L2_Z_END, L2_Z_START, "collider")
    mb_l2.add_box(L2_X_EAST, BALCONY_X1, Y_DECK - 0.22, Y_DECK, BALCONY_Z0, BALCONY_Z1, "collider")
    objs.append(mb_l2.finalize_object(col))

    # 3. Continuous Railings & Flank Wall Colliders (-colonly)
    # Leaves East Portal Z=-41.2..-38.8 OPEN to balcony, and Leg 1 -> Vestibule opening OPEN!
    mb_rail = GodotMeshBuilder("Baixiang_ContinuousRailings-colonly", mats)
    # Leg 1 North (-Z) & South (+Z) sloped flank guards
    # North flank opens cleanly for X < 38.20 so S5->S6 entry at (36, 12, -24 -> -22) has zero snags
    for is_north, z0, z1 in [(True, L1_Z_NORTH - L1_WALL_T, L1_Z_NORTH), (False, L1_Z_SOUTH, L1_Z_SOUTH + L1_WALL_T)]:
        if is_north:
            x_n_open = 38.20
            y_n_open = leg1_surface_y(x_n_open)
            mb_rail.add_sloped_prism_x(x_n_open, X_F1_END, y_n_open, y_n_open + 1.50, Y_L1, Y_L1 + 1.50, z0, z1, "collider")
        else:
            mb_rail.add_box(X_ENTRY_START, X_F1_START, Y_BASE, Y_BASE + 1.50, z0, z1, "collider")
            mb_rail.add_sloped_prism_x(X_F1_START, X_F1_END, Y_BASE, Y_BASE + 1.50, Y_L1, Y_L1 + 1.50, z0, z1, "collider")
        mb_rail.add_box(X_F1_END, X_L1_END, Y_L1, Y_L1 + 1.50, z0, z1, "collider")
        mb_rail.add_sloped_prism_x(X_L1_END, X_F2_END, Y_L1, Y_L1 + 1.50, Y_L2, Y_L2 + 1.50, z0, z1, "collider")
        mb_rail.add_box(X_F2_END, X_L2_END, Y_L2, Y_L2 + 1.50, z0, z1, "collider")
        mb_rail.add_sloped_prism_x(X_L2_END, X_F3_END, Y_L2, Y_L2 + 1.50, Y_DECK, Y_DECK + 1.50, z0, z1, "collider")
    # Vestibule south wall collider (+Z)
    mb_rail.add_box(L2_X_WEST, L2_X_EAST + 0.45, Y_DECK, Y_DECK + 2.20, -20.25, -19.80, "collider")
    # Leg 2 West (-X) continuous railing (starts at Z=-25.70 to keep Leg 1 entry open)
    mb_rail.add_box(L2_X_WEST - 0.25, L2_X_WEST, Y_DECK, Y_DECK + 1.50, L2_Z_END, -24.00, "collider")
    # Leg 2 East (+X) continuous railing SPLIT around East Portal Z=-41.2..-38.8 and OPEN at North S6->S7 exit Z in [-57.8, -54.0]
    mb_rail.add_box(L2_X_EAST, L2_X_EAST + 0.25, Y_DECK, Y_DECK + 1.50, PORTAL_Z1, -20.25, "collider")
    mb_rail.add_box(L2_X_EAST, L2_X_EAST + 0.25, Y_DECK, Y_DECK + 1.50, -54.00, PORTAL_Z0, "collider")
    # East Balcony perimeter railings (East, North, South)
    mb_rail.add_box(BALCONY_X1 - 0.08, BALCONY_X1 + 0.10, Y_DECK, Y_DECK + 1.50, BALCONY_Z0, BALCONY_Z1, "collider")
    mb_rail.add_box(L2_X_EAST, BALCONY_X1 + 0.10, Y_DECK, Y_DECK + 1.50, BALCONY_Z0 - 0.12, BALCONY_Z0 + 0.06, "collider")
    mb_rail.add_box(L2_X_EAST, BALCONY_X1 + 0.10, Y_DECK, Y_DECK + 1.50, BALCONY_Z1 - 0.06, BALCONY_Z1 + 0.12, "collider")
    objs.append(mb_rail.finalize_object(col))

    return objs


# ---------------------------------------------------------------------------
# Main Build, Export & Mandatory Verification
# ---------------------------------------------------------------------------


def main() -> None:
    clear_scene()
    mats = create_materials()
    col = bpy.context.scene.collection

    all_objs: list[bpy.types.Object] = []

    # Leg 1 static stairs, walls, vestibule + 3 instanced niche sconces
    mb_leg1 = GodotMeshBuilder("Baixiang_Leg1_CliffStairs", mats)
    sconce_objs = build_leg1_stairs(mb_leg1, mats, col)
    all_objs.append(mb_leg1.finalize_object(col))
    all_objs.extend(sconce_objs)

    # Leg 2 instanced 8 x 4.0m truss bays + expansion joints + 4 caged lamps
    all_objs.extend(build_skybridge_instanced_bays(mats, col))

    # Mid-span Masonry Pier Tower + East Cantilevered Balcony + 3 instanced corbels
    mb_pier = GodotMeshBuilder("Baixiang_MidSpanPierAndBalcony", mats)
    corbel_objs = build_midspan_pier_and_balcony(mb_pier, mats, col)
    all_objs.append(mb_pier.finalize_object(col))
    all_objs.extend(corbel_objs)

    bpy.context.view_layer.update()
    # Measure Leg 2 skybridge underside clearance BEFORE merging visual objects
    span_underside_y_min = 1e9
    bay_ridge_y_max = -1e9
    for obj in all_objs:
        if any(tag in obj.name for tag in ("BayCore", "Truss", "Expansion", "IndustrialLamp")):
            mw = obj.matrix_world
            for v in obj.data.vertices:
                w = mw @ v.co
                gy = w.z  # Blender Z -> Godot Y
                span_underside_y_min = min(span_underside_y_min, gy)
                bay_ridge_y_max = max(bay_ridge_y_max, gy)

    # Merge all visual objects into a single batched static object (BaixiangSkybridge_Visual)
    visual_objs = list(all_objs)
    for o in visual_objs:
        if o.data.users > 1:
            o.data = o.data.copy()
    bpy.ops.object.select_all(action="DESELECT")
    for o in visual_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = visual_objs[0]
    bpy.ops.object.join()
    vis_obj = bpy.context.view_layer.objects.active
    vis_obj.name = "BaixiangSkybridge_Visual"
    vis_obj.data.name = "BaixiangSkybridge_Visual"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Clean degenerate faces & ensure outward normals on merged visual mesh
    bm_clean = bmesh.new()
    bm_clean.from_mesh(vis_obj.data)
    bmesh.ops.dissolve_degenerate(bm_clean, dist=1e-4, edges=list(bm_clean.edges))
    zero_faces = [f for f in bm_clean.faces if f.calc_area() < 1e-7]
    if zero_faces:
        bmesh.ops.delete(bm_clean, geom=zero_faces, context="FACES")
    bmesh.ops.recalc_face_normals(bm_clean, faces=list(bm_clean.faces))
    bm_clean.to_mesh(vis_obj.data)
    bm_clean.free()
    vis_obj.data.update()

    # Smooth colliders (-colonly) kept as 3 separate nodes
    col_objs = build_colliders(mats, col)
    for o in col_objs:
        if "Leg2_DeckBalcony" in o.name:
            mw = o.matrix_world
            for v in o.data.vertices:
                w = mw @ v.co
                span_underside_y_min = min(span_underside_y_min, w.z)

    all_objs = [vis_obj] + col_objs

    # Purge unused meshes & materials
    used_meshes = {o.data for o in all_objs}
    for m in list(bpy.data.meshes):
        if m not in used_meshes:
            bpy.data.meshes.remove(m)
    used_mats = {m for o in all_objs for m in o.data.materials if m is not None}
    for m in list(bpy.data.materials):
        if m not in used_mats:
            bpy.data.materials.remove(m)

    # Export GLB (world coordinates, Y-up for Godot)
    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    # Mandatory Verification & Metrics
    total_tris = 0
    total_verts = 0
    for obj in all_objs:
        mesh = obj.data
        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)
        total_verts += len(mesh.vertices)

    file_size = os.path.getsize(OUTPUT_PATH)
    ramp_angle_deg = math.degrees(math.atan2(L1_RISE, L1_TREAD))

    print("=== BaixiangSkybridge.glb Build & Verification Summary ===")
    print(f"Output:                {OUTPUT_PATH}")
    print(f"File Size:             {file_size:,} bytes ({file_size / 1024.0:.2f} KB | {file_size / (1024.0 * 1024.0):.3f} MB)")
    print(f"Total Triangles:       {total_tris:,} (instanced scene total) | Vertices: {total_verts:,}")
    print(f"Objects / Nodes:       {len(all_objs)} | Unique Meshes: {len(bpy.data.meshes)} | Materials: {len(used_mats)}")
    print(f"Leg 1 Ramp Angle:      {ramp_angle_deg:.2f} deg (32 risers: 11+11+10 @ 150x340mm, Y=12.00->16.80m)")
    print(f"Leg 2 Underside Y_min: {span_underside_y_min:.4f}m (limit >= 16.02m, S5 clearance >= {span_underside_y_min - 12.0:.4f}m)")
    print(f"Leg 2 Ridge Y_max:     {bay_ridge_y_max:.4f}m (target 20.60m)")

    assert os.path.exists(OUTPUT_PATH), "GLB output file missing!"
    assert file_size < int(2.0 * 1024 * 1024), f"GLB exceeds 2.0 MB limit: {file_size} bytes"
    assert span_underside_y_min >= 16.02, f"Underside clearance violation: Y_min={span_underside_y_min:.4f}m < 16.02m"
    print("ALL VERIFICATION ASSERTIONS PASSED.")


if __name__ == "__main__":
    main()
