#!/usr/bin/env python3
"""Build TimberInn.glb — Chongqing Historical Prototype (巴渝穿斗式吊脚楼木构茶栈/客栈, 1890-1920).

Blender 5.3.0 headless script -> Godot 4.8 (export_yup=True).
Repo:   /home/spark/dual_ontology_world_reconstruct_2
Output: assets/architecture/prologue/TimberInn.glb

Coordinate contract (Godot Y-up, local origin at ground base (0, 0, 0)):
  - Front facade faces +X (compatible with PrologueImperialTower.gd placements)
  - Body width (Z):  7.60m (-3.80 .. +3.80), flying eaves ~ -4.45 .. +4.45
  - Body depth (X):  6.40m (-3.20 .. +3.20), cantilevered galleries & eaves to +4.05 (<= +4.85)
  - Height above 0: ~10.82m across 3 stories + steep pitched double-eave roof
  - Downward stilt foundation extension: Y = -3.60 .. 0.00m (cedar columns + mortised tie-beams)
  - Exterior bounding collider: TimberInn_Exterior-colonly
  - Budget: <= 12 PBR materials, GLB strictly < 1.6 MB, zero inverted normals.
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_PATH = os.path.join(REPO_ROOT, "assets", "architecture", "prologue", "TimberInn.glb")
MAX_FILE_BYTES = int(1.6 * 1024 * 1024)


# ---------------------------------------------------------------------------
# Coordinate & Color Helpers: Godot (X right, Y up, Z back) -> Blender (X, -Z, Y)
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
    roughness: float = 0.80,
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
    """11 curated Ligne Claire gouache PBR materials (strictly <= 12)."""
    m_clay = make_material("Mat_ClayRidge", "#2B3844", roughness=0.54, metallic=0.06)
    m_stone = make_material("Mat_CarvedStone", "#9E9689", roughness=0.86, metallic=0.0)
    return {
        "cedar": make_material("Mat_DarkCedar", "#3F2517", roughness=0.78, metallic=0.0),
        "timber_warm": make_material("Mat_WarmTimber", "#6B442A", roughness=0.70, metallic=0.0),
        "plaster": m_stone,
        "stone": m_stone,
        "stone_dark": m_stone,
        "clay_tile": m_clay,
        "clay_ridge": m_clay,
        "lacquer": make_material("Mat_LacquerPlaque", "#1F130E", roughness=0.30, metallic=0.05),
        "brass": make_material("Mat_BrassGold", "#CBA45C", roughness=0.28, metallic=0.86),
        "vermilion": make_material("Mat_VermilionSilk", "#B54334", roughness=0.62, metallic=0.0),
        "warm_glow": make_material(
            "Mat_WarmPaperGlow",
            "#FFDA93",
            roughness=0.25,
            metallic=0.0,
            emission_hex="#FFDA93",
            emission_strength=3.0,
        ),
    }


# ---------------------------------------------------------------------------
# Godot-Space BMesh Builder
# ---------------------------------------------------------------------------


class GodotMeshBuilder:
    def __init__(self, name: str, mats: dict[str, bpy.types.Material]):
        self.name = name
        self.bm = bmesh.new()
        self.mats = mats
        self.mat_keys: list[str] = []
        self.mat_index: dict[str, int] = {}

    def _m_idx(self, mat_key: str) -> int:
        if mat_key not in self.mat_index:
            self.mat_index[mat_key] = len(self.mat_keys)
            self.mat_keys.append(mat_key)
        return self.mat_index[mat_key]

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

    def add_sphere(
        self,
        center_g: tuple[float, float, float],
        radii: tuple[float, float, float],
        mat_key: str,
        u_segs: int = 10,
        v_segs: int = 6,
    ) -> None:
        # radii in Godot (rx, ry, rz) -> Blender (rx, rz, ry)
        xform = Matrix.Translation(g2b(*center_g)) @ Matrix.Diagonal((radii[0], radii[2], radii[1], 1.0))
        res = bmesh.ops.create_uvsphere(
            self.bm, u_segments=u_segs, v_segments=v_segs, radius=1.0, matrix=xform
        )
        m_idx = self._m_idx(mat_key)
        verts = set(res["verts"])
        for f in self.bm.faces:
            if all(v in verts for v in f.verts):
                f.material_index = m_idx

    def add_curved_shell(
        self,
        grid_top_g: list[list[tuple[float, float, float]]],
        thickness: float,
        mat_key: str,
    ) -> None:
        """Watertight curved roof shell from a 2D grid of Godot top points, extruded downward by thickness."""
        m_idx = self._m_idx(mat_key)
        nu = len(grid_top_g)
        nv = len(grid_top_g[0])
        vt = [[self.bm.verts.new(g2b(*grid_top_g[i][j])) for j in range(nv)] for i in range(nu)]
        vb = [
            [self.bm.verts.new(g2b(grid_top_g[i][j][0], grid_top_g[i][j][1] - thickness, grid_top_g[i][j][2]))
             for j in range(nv)]
            for i in range(nu)
        ]
        for i in range(nu - 1):
            for j in range(nv - 1):
                f1 = self.bm.faces.new((vt[i][j], vt[i + 1][j], vt[i + 1][j + 1], vt[i][j + 1]))
                f2 = self.bm.faces.new((vb[i][j], vb[i][j + 1], vb[i + 1][j + 1], vb[i + 1][j]))
                f1.material_index = m_idx
                f2.material_index = m_idx
        for i in range(nu - 1):
            f1 = self.bm.faces.new((vb[i][0], vb[i + 1][0], vt[i + 1][0], vt[i][0]))
            f2 = self.bm.faces.new((vb[i + 1][nv - 1], vb[i][nv - 1], vt[i][nv - 1], vt[i + 1][nv - 1]))
            f1.material_index = m_idx
            f2.material_index = m_idx
        for j in range(nv - 1):
            f1 = self.bm.faces.new((vb[0][j + 1], vb[0][j], vt[0][j], vt[0][j + 1]))
            f2 = self.bm.faces.new((vb[nu - 1][j], vb[nu - 1][j + 1], vt[nu - 1][j + 1], vt[nu - 1][j]))
            f1.material_index = m_idx
            f2.material_index = m_idx

    def add_polygon_prism_z(
        self,
        xy_pts: list[tuple[float, float]],
        z0: float,
        z1: float,
        mat_key: str,
    ) -> None:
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
# Architectural Dimensions (Chongqing 巴渝穿斗式吊脚楼木构茶栈, 1890-1920)
# ---------------------------------------------------------------------------

# Core body: width 7.60m along Z (-3.80 .. +3.80), depth 6.40m along X (-3.20 .. +3.20)
X_BACK = -3.20
X_MID_W = -1.00
X_SHOP_WALL = +2.05   # Ground floor deep arcade shopfront recessed wall (1.15m arcade porch)
X_FRONT = +3.20       # Ground floor arcade column line
X_GAL2 = +3.72        # 2nd floor cantilevered gallery outer edge (+0.52m cantilever)
X_GAL3 = +3.88        # 3rd floor cantilevered gallery outer edge (+0.68m cantilever)

Z_COLS = [-3.80, -1.90, 0.00, +1.90, +3.80]  # 4 structural bays x 1.90m = 7.60m width
X_COLS = [X_BACK, X_MID_W, +1.10, X_FRONT]   # 3 structural spans = 6.40m depth

Y_STILT_BOT = -3.60   # Modular stilt foundation down to Y = -3.60m
Y_GROUND = 0.00
Y_F2 = 3.20           # 2nd floor slab elevation
Y_F3 = 6.00           # 3rd floor slab elevation
Y_EAVE = 8.45         # Main roof eave spring height
Y_RIDGE = 10.68       # Main roof ridge center (end finials ~10.82m)

COL_R = 0.100         # Ø200mm exposed dark cedar columns


# ---------------------------------------------------------------------------
# 1. Downward Modular Stilt Foundation (吊脚楼架空木柱与穿枋, Y = -3.60..0.00m)
# ---------------------------------------------------------------------------


def build_stilt_foundation(mb: GodotMeshBuilder) -> None:
    # Stepped granite ground-level foundation beam / base plinth slab (Y = -0.35..0.00m)
    mb.add_box(X_BACK - 0.12, X_FRONT + 0.12, -0.345, -0.005, Z_COLS[0] - 0.12, Z_COLS[-1] + 0.12, "stone")
    mb.add_box(X_BACK - 0.16, X_FRONT + 0.16, -0.445, -0.355, Z_COLS[0] - 0.16, Z_COLS[-1] + 0.16, "stone")

    # Rear retaining rubble-stone apron under back half so hillside embed feels solid
    mb.add_box(X_BACK - 0.08, X_MID_W, Y_STILT_BOT, -0.455, Z_COLS[0] - 0.08, Z_COLS[-1] + 0.08, "stone")

    # Exposed circular cedar stilt columns (Ø220mm) across the column grid down to Y = -3.60m
    for xi, xc in enumerate(X_COLS):
        for zi, zc in enumerate(Z_COLS):
            # Skip interior buried columns inside rear stone core
            if xi == 0 and 0 < zi < len(Z_COLS) - 1:
                continue
            mb.add_cylinder((xc, Y_STILT_BOT + 0.18, zc), (xc, -0.35, zc), radius=0.11, segments=8, mat_key="cedar")
            # Bottom carved stone footing pad (磉墩) at Y = -3.60..-3.42m
            mb.add_box(xc - 0.20, xc + 0.20, Y_STILT_BOT, Y_STILT_BOT + 0.18, zc - 0.20, zc + 0.20, "stone")

    # Mortised horizontal tie-beams (穿枋) at Y = -1.25m and Y = -2.45m
    for ty in (-1.25, -2.45):
        # Along Z (front & mid column lines)
        for xc in (X_MID_W, +1.10, X_FRONT):
            mb.add_box(xc - 0.065, xc + 0.065, ty - 0.09, ty + 0.09, Z_COLS[0] - 0.18, Z_COLS[-1] + 0.18, "cedar")
        # Along X (all 5 truss bents)
        for zc in Z_COLS:
            mb.add_box(X_MID_W, X_FRONT + 0.18, ty - 0.086, ty + 0.086, zc - 0.065, zc + 0.065, "cedar")

    # Diagonal timber scissor braces (剪刀撑) on outer bays for earthquake/hillside bracing
    for z0, z1 in [(Z_COLS[0], Z_COLS[1]), (Z_COLS[-2], Z_COLS[-1])]:
        mb.add_bar((X_FRONT, -2.45, z0), (X_FRONT, -1.25, z1), width=0.075, thick=0.09, mat_key="cedar")
        mb.add_bar((X_FRONT, -1.25, z0), (X_FRONT, -2.45, z1), width=0.075, thick=0.09, mat_key="cedar")
    for zc in (Z_COLS[0], Z_COLS[-1]):
        mb.add_bar((+1.10, -2.45, zc), (X_FRONT, -1.25, zc), width=0.075, thick=0.09, mat_key="cedar")
        mb.add_bar((+1.10, -1.25, zc), (X_FRONT, -2.45, zc), width=0.075, thick=0.09, mat_key="cedar")


# ---------------------------------------------------------------------------
# 2. Chuan-Dou Timber Frame (穿斗式木构架), Plinths (磉墩), Plaster & Shopfront
# ---------------------------------------------------------------------------


def build_chuandou_frame_and_walls(mb: GodotMeshBuilder) -> None:
    # A. Ground-floor carved stone plinth bases (磉墩) + exposed Ø200mm cedar columns
    for xc in X_COLS:
        for zc in Z_COLS:
            # Only outer perimeter columns need full exterior plinths & shafts (saves tris)
            is_perim = (xc in (X_BACK, X_FRONT)) or (zc in (Z_COLS[0], Z_COLS[-1]))
            if not is_perim:
                continue
            # Carved stepped stone plinth (磉墩): square base + octagonal drum
            mb.add_box(xc - 0.18, xc + 0.18, Y_GROUND, Y_GROUND + 0.12, zc - 0.18, zc + 0.18, "stone")
            mb.add_cylinder((xc, Y_GROUND + 0.12, zc), (xc, Y_GROUND + 0.30, zc), radius=0.145, radius2=0.12, segments=8, mat_key="stone")
            # Continuous Ø200mm dark cedar column rising through all 3 stories to eave plate
            mb.add_cylinder((xc, Y_GROUND + 0.28, zc), (xc, Y_EAVE - 0.01, zc), radius=COL_R, segments=8, mat_key="cedar")

    # B. Recessed whitewashed lime-plaster infill walls (白灰夹壁墙) + horizontal timber lacing (穿枋)
    # Ground floor recessed shopfront core (X = -3.12 .. +2.05, Z = -3.72 .. +3.72)
    mb.add_box(X_BACK + 0.06, X_SHOP_WALL, Y_GROUND + 0.555, Y_F2 - 0.06, Z_COLS[0] + 0.06, Z_COLS[-1] - 0.06, "plaster")
    # Ground floor stone wainscot dado (勒脚) around back & side walls
    mb.add_box(X_BACK + 0.02, X_SHOP_WALL + 0.04, Y_GROUND + 0.005, Y_GROUND + 0.55, Z_COLS[0] + 0.02, Z_COLS[-1] - 0.02, "stone")

    # 2nd & 3rd floor main wall enclosures (recessed slightly inside exterior columns so columns & 穿枋 stand proud!)
    mb.add_box(X_BACK + 0.07, X_FRONT - 0.08, Y_F2 + 0.08, Y_F3 - 0.06, Z_COLS[0] + 0.07, Z_COLS[-1] - 0.07, "plaster")
    mb.add_box(X_BACK + 0.07, X_FRONT - 0.08, Y_F3 + 0.08, Y_EAVE - 0.06, Z_COLS[0] + 0.07, Z_COLS[-1] - 0.07, "plaster")

    # Exposed horizontal timber lacing (穿枋) & floor ring beams around all 4 facades
    lacing_ys = [0.58, 2.25, Y_F2, 4.15, 5.15, Y_F3, 6.95, 7.80, Y_EAVE - 0.08]
    for ly in lacing_ys:
        beam_h = 0.16 if ly in (Y_F2, Y_F3, Y_EAVE - 0.08) else 0.10
        # Back (-X) wall lacing
        mb.add_box(X_BACK - 0.05, X_BACK + 0.09, ly - beam_h * 0.5, ly + beam_h * 0.5, Z_COLS[0] - 0.06, Z_COLS[-1] + 0.06, "cedar")
        # Side (-Z and +Z) gable wall lacing
        for zc in (Z_COLS[0], Z_COLS[-1]):
            x_end = X_FRONT + 0.06 if ly >= Y_F2 else X_SHOP_WALL + 0.06
            mb.add_box(X_BACK - 0.06, x_end, ly - beam_h * 0.5 + 0.004, ly + beam_h * 0.5 - 0.004, zc - 0.07, zc + 0.07, "cedar")
        # Front (+X) wall lacing (above ground arcade)
        if ly >= Y_F2:
            mb.add_box(X_FRONT - 0.09, X_FRONT + 0.05, ly - beam_h * 0.5, ly + beam_h * 0.5, Z_COLS[0] - 0.06, Z_COLS[-1] + 0.06, "cedar")

    # C. Deep Ground-Floor Arcade Shopfront (X = +2.05 .. +3.20) with Removable Plank Shutters (排门板)
    # Stone arcade threshold step & interior timber floor
    mb.add_box(X_SHOP_WALL, X_FRONT + 0.18, Y_GROUND, Y_GROUND + 0.14, Z_COLS[0] - 0.10, Z_COLS[-1] + 0.10, "stone")
    # Overhead arcade lintel beam (额枋) & timber ceiling joists
    mb.add_box(X_FRONT - 0.12, X_FRONT + 0.12, Y_F2 - 0.32, Y_F2 - 0.06, Z_COLS[0] - 0.12, Z_COLS[-1] + 0.12, "cedar")
    mb.add_box(X_SHOP_WALL, X_FRONT, Y_F2 - 0.16, Y_F2, Z_COLS[0], Z_COLS[-1], "timber_warm")

    # Removable wooden plank shutters (排门板) along the recessed shopfront wall (X = +2.05)
    # Outer bays (bays 0 & 3) closed with slotted plank shutters; central 2 bays open welcoming tea-house entrance!
    for bay_i in range(4):
        zb0, zb1 = Z_COLS[bay_i] + 0.12, Z_COLS[bay_i + 1] - 0.12
        # Top & bottom wooden shutter tracks (门槽)
        mb.add_box(X_SHOP_WALL - 0.02, X_SHOP_WALL + 0.12, Y_GROUND + 0.14, Y_GROUND + 0.22, zb0, zb1, "cedar")
        mb.add_box(X_SHOP_WALL - 0.02, X_SHOP_WALL + 0.12, Y_F2 - 0.58, Y_F2 - 0.46, zb0, zb1, "cedar")
        # Transom lattice light above every bay (warm #FFDA93 glow)
        mb.add_box(X_SHOP_WALL - 0.02, X_SHOP_WALL + 0.03, Y_F2 - 0.46, Y_F2 - 0.16, zb0 + 0.04, zb1 - 0.04, "warm_glow")
        for k in range(5):
            mz = zb0 + 0.06 + k * ((zb1 - zb0 - 0.12) / 4.0)
            mb.add_box(X_SHOP_WALL + 0.024, X_SHOP_WALL + 0.072, Y_F2 - 0.456, Y_F2 - 0.164, mz - 0.018, mz + 0.018, "timber_warm")

        if bay_i in (0, 3):
            # 6 removable vertical plank shutters (排门板) slotted in track with horizontal battens
            n_planks = 6
            pw = (zb1 - zb0) / n_planks
            for p in range(n_planks):
                pz0 = zb0 + p * pw + 0.008
                pz1 = zb0 + (p + 1) * pw - 0.008
                mb.add_box(X_SHOP_WALL + 0.01, X_SHOP_WALL + 0.065, Y_GROUND + 0.22, Y_F2 - 0.58, pz0, pz1, "timber_warm")
            for by in (0.65, 1.45, 2.25):
                mb.add_box(X_SHOP_WALL + 0.055, X_SHOP_WALL + 0.095, by - 0.04, by + 0.04, zb0 + 0.04, zb1 - 0.04, "cedar")
        else:
            # Open central tea-house bays: warm glowing interior screen + stacked removed shutter planks leaning aside + low tea counter
            mb.add_box(X_SHOP_WALL - 0.12, X_SHOP_WALL - 0.04, Y_GROUND + 0.14, Y_F2 - 0.58, zb0, zb1, "warm_glow")
            # Interior latticed shoji/paper screen mullions
            for k in range(4):
                mz = zb0 + 0.15 + k * ((zb1 - zb0 - 0.30) / 3.0)
                mb.add_box(X_SHOP_WALL - 0.054, X_SHOP_WALL + 0.006, Y_GROUND + 0.144, Y_F2 - 0.584, mz - 0.02, mz + 0.02, "cedar")
            for by in (0.95, 1.75):
                mb.add_box(X_SHOP_WALL - 0.046, X_SHOP_WALL + 0.014, by - 0.02, by + 0.02, zb0 + 0.004, zb1 - 0.004, "cedar")
            # Tea-house wooden counter bar in bay 1
            if bay_i == 1:
                mb.add_box(X_SHOP_WALL + 0.02, X_SHOP_WALL + 0.52, Y_GROUND + 0.14, Y_GROUND + 1.02, zb0 + 0.08, zb1 - 0.08, "cedar")
                mb.add_box(X_SHOP_WALL, X_SHOP_WALL + 0.58, Y_GROUND + 1.02, Y_GROUND + 1.09, zb0 + 0.04, zb1 - 0.04, "timber_warm")

    # D. Stepped Cantilevered Floor Beams (挑枋) & 2nd/3rd Floor Balustrade Corridors (美人靠)
    for floor_y, gal_x, story_h in [(Y_F2, X_GAL2, 2.80), (Y_F3, X_GAL3, 2.45)]:
        # Stepped cantilevered beams (挑枋) projecting out from each of the 5 truss bents
        for zc in Z_COLS:
            # Upper cantilevered floor beam
            mb.add_box(X_FRONT - 0.30, gal_x + 0.12, floor_y - 0.18, floor_y, zc - 0.08, zc + 0.08, "cedar")
            # Lower stepped bolster beam (托枋)
            mb.add_box(X_FRONT - 0.15, gal_x - 0.18, floor_y - 0.34, floor_y - 0.18, zc - 0.075, zc + 0.075, "timber_warm")
            # Outer gallery corner/bay wood posts rising to next eave
            mb.add_cylinder((gal_x - 0.08, floor_y, zc), (gal_x - 0.08, floor_y + story_h, zc), radius=0.075, segments=8, mat_key="cedar")

        # Gallery timber floor deck + fascia board
        mb.add_box(X_FRONT - 0.08, gal_x, floor_y - 0.06, floor_y + 0.04, Z_COLS[0] - 0.08, Z_COLS[-1] + 0.08, "timber_warm")
        mb.add_box(gal_x - 0.04, gal_x + 0.04, floor_y - 0.16, floor_y + 0.06, Z_COLS[0] - 0.10, Z_COLS[-1] + 0.10, "cedar")

        # 美人靠 (Curved-back wooden bench balustrade) & carved balusters along +X gallery
        y_seat = floor_y + 0.44
        y_rail = floor_y + 1.06
        for bay_i in range(4):
            zb0, zb1 = Z_COLS[bay_i] + 0.08, Z_COLS[bay_i + 1] - 0.08
            # Horizontal bench seat plank
            mb.add_box(gal_x - 0.38, gal_x - 0.04, y_seat - 0.04, y_seat, zb0, zb1, "timber_warm")
            # Slanted outward-leaning backrest rails (美人靠 signature silhouette!)
            mb.add_bar((gal_x - 0.06, y_seat, zb0), (gal_x + 0.14, y_rail, zb0), width=0.055, thick=0.055, mat_key="cedar")
            mb.add_bar((gal_x - 0.06, y_seat, zb1), (gal_x + 0.14, y_rail, zb1), width=0.055, thick=0.055, mat_key="cedar")
            # Top curved handrail bar & mid backrest rail
            mb.add_box(gal_x + 0.10, gal_x + 0.19, y_rail - 0.05, y_rail + 0.02, zb0 - 0.04, zb1 + 0.04, "cedar")
            mb.add_box(gal_x + 0.01, gal_x + 0.08, y_seat + 0.28, y_seat + 0.34, zb0, zb1, "timber_warm")
            # Carved vertical balusters (6 per bay)
            for k in range(6):
                bz = zb0 + 0.14 + k * ((zb1 - zb0 - 0.28) / 5.0)
                idx_b = bay_i * 6 + k
                ox = 0.002 * (idx_b % 9)
                dw = 0.002 * (idx_b % 5)
                mb.add_bar((gal_x - 0.05 - ox, floor_y + 0.044, bz), (gal_x - 0.05 - ox, y_seat - 0.004, bz), width=0.032 + dw, thick=0.032 + dw, mat_key="timber_warm")
                mb.add_bar((gal_x - 0.04 - ox - 0.004 * (k % 3), y_seat + 0.004, bz), (gal_x + 0.12 - ox + 0.004 * (k % 3), y_rail - 0.04, bz), width=0.028 + 0.003 * (k % 3) + dw, thick=0.028 + 0.003 * (k % 3) + dw, mat_key="timber_warm")

        # Return end railings on -Z and +Z gallery ends
        for z_end in (Z_COLS[0], Z_COLS[-1]):
            mb.add_box(X_FRONT, gal_x, y_rail - 0.05, y_rail, z_end - 0.04, z_end + 0.04, "cedar")
            mb.add_box(X_FRONT, gal_x, floor_y + 0.12, floor_y + 0.18, z_end - 0.035, z_end + 0.035, "cedar")
            for k in range(3):
                bx = X_FRONT + 0.14 + k * ((gal_x - X_FRONT - 0.28) / 2.0)
                mb.add_box(bx - 0.018, bx + 0.018, floor_y + 0.18, y_rail - 0.05, z_end - 0.018, z_end + 0.018, "timber_warm")

    # E. Exposed Chuan-Dou Gable Trusses (穿斗山墙: king-post 中柱, side posts 瓜柱, 穿枋, & 悬鱼)
    x_ridge = 0.15
    for z_gable, out_s in [(Z_COLS[0], -1.0), (Z_COLS[-1], +1.0)]:
        # Whitewashed gable triangle infill
        pts_gable = [
            (X_BACK + 0.07, Y_EAVE - 0.08),
            (X_FRONT - 0.07, Y_EAVE - 0.08),
            (x_ridge, Y_RIDGE - 0.12),
        ]
        mb.add_polygon_prism_z(pts_gable, z_gable - 0.08 if out_s > 0 else z_gable + 0.04,
                               z_gable - 0.04 if out_s > 0 else z_gable + 0.08, "plaster")
        # Exposed Chuan-Dou vertical king-post (中柱) & stepped side posts (瓜柱)
        for px in (X_MID_W, x_ridge, +1.50):
            t_roof = 1.0 - abs(px - x_ridge) / max(abs(X_FRONT - x_ridge), abs(X_BACK - x_ridge))
            y_top = Y_EAVE + t_roof * (Y_RIDGE - Y_EAVE) - 0.10
            mb.add_box(px - 0.065, px + 0.065, Y_EAVE - 0.10, y_top, z_gable - 0.07, z_gable + 0.07, "cedar")
        # Horizontal gable 穿枋 tie-beam halfway up triangle
        mb.add_box(X_MID_W - 0.65, +1.85, Y_EAVE + 0.90, Y_EAVE + 1.04, z_gable - 0.075, z_gable + 0.075, "cedar")
        # Hanging carved gable pendant (悬鱼) under the gable apex!
        z_fish = z_gable + out_s * 0.56
        mb.add_box(x_ridge - 0.14, x_ridge + 0.14, Y_RIDGE - 0.95, Y_RIDGE - 0.25, z_fish - 0.035, z_fish + 0.035, "timber_warm")
        mb.add_box(x_ridge - 0.22, x_ridge + 0.22, Y_RIDGE - 0.68, Y_RIDGE - 0.45, z_fish - 0.04, z_fish + 0.04, "brass")


# ---------------------------------------------------------------------------
# 3. Steep Pitched Double-Eave Roof (翘角飞檐 + 小青瓦 + 滴水)
# ---------------------------------------------------------------------------


def _build_curved_tile_slope(
    mb: GodotMeshBuilder,
    x_top: float,
    y_top: float,
    x_eave: float,
    y_eave: float,
    z0: float,
    z1: float,
    sag: float = 0.22,
    corner_lift: float = 0.44,
    tile_pitch: float = 0.28,
    nu: int = 8,
    nv: int = 12,
) -> None:
    """Build one concave curved Bayu roof slope with upturned flying corners, 小青瓦 ribs & 滴水 drip tiles."""
    z_mid = 0.5 * (z0 + z1)
    half_z = 0.5 * (z1 - z0)

    def surf_pt(u: float, v: float) -> tuple[float, float, float]:
        # u in [0, 1] from ridge (0) to eave (1); v in [0, 1] along Z from z0 to z1
        z = z0 + v * (z1 - z0)
        z_edge = abs(z - z_mid) / max(half_z, 1e-4)  # 0 at center, 1 at gable ends
        # Flying corner sweep: lifts up sharply near eave (u->1) AND gable ends (z_edge->1)
        flare_x = 0.22 * (u ** 2) * (max(0.0, z_edge - 0.65) / 0.35) ** 2
        x = x_top + u * (x_eave - x_top) + (flare_x if x_eave > x_top else -flare_x)
        # Concave 举折 roof sag + upturned flying eave corner lift
        y_lin = y_top + u * (y_eave - y_top)
        y_sag = -sag * math.sin(math.pi * u)
        y_corner = corner_lift * (u ** 2.2) * (max(0.0, z_edge - 0.60) / 0.40) ** 2.0
        # Slight upward curve at ridge ends too
        y_ridge_lift = 0.14 * (1.0 - u) * (max(0.0, z_edge - 0.70) / 0.30) ** 2.0
        return (x, y_lin + y_sag + y_corner + y_ridge_lift, z)

    grid = [[surf_pt(i / nu, j / nv) for j in range(nv + 1)] for i in range(nu + 1)]
    mb.add_curved_shell(grid, thickness=0.11, mat_key="clay_tile")

    # Layered cylindrical grey clay tile ridges (小青瓦 筒瓦 ribs) + 滴水 drip tiles at eave
    n_ribs = max(4, int((z1 - z0) / tile_pitch))
    for k in range(n_ribs + 1):
        v = k / n_ribs
        k_dy = 0.002 * (k % 11)
        k_th = 0.002 * (k % 5)
        # Follow slope in 4 crisp segments per rib
        for seg in range(4):
            p0 = surf_pt(seg / 4.0, v)
            p1 = surf_pt((seg + 1) / 4.0, v)
            dy = 0.025 + 0.007 * seg + k_dy
            w_seg = 0.055 + (0.004 if seg % 2 == 1 else 0.0) + k_th
            mb.add_bar(
                (p0[0], p0[1] + dy, p0[2]),
                (p1[0], p1[1] + dy, p1[2]),
                width=w_seg, thick=0.048 + k_th, mat_key="clay_ridge",
            )
        # 滴水 (drip tile tooth) & round eave end-cap (瓦当) at eave edge (u=1.0)
        pe = surf_pt(1.0, v)
        sign_x = 1.0 if x_eave > x_top else -1.0
        d_x = 0.002 * (k % 7)
        d_y = 0.002 * (k % 5)
        mb.add_box(
            pe[0] - 0.03 - sign_x * d_x, pe[0] + sign_x * (0.06 + d_x),
            pe[1] - 0.09 - d_y, pe[1] + 0.03 + d_y,
            pe[2] - 0.045, pe[2] + 0.045,
            "clay_ridge",
        )


def build_double_eave_roofs(mb: GodotMeshBuilder) -> None:
    x_ridge = 0.15
    z_eave0, z_eave1 = -4.48, +4.48

    # 1. Main Steep Pitched Roof (Front +X slope & Rear -X slope) with upturned flying eaves (翘角飞檐)
    _build_curved_tile_slope(
        mb, x_top=x_ridge, y_top=Y_RIDGE, x_eave=+4.02, y_eave=Y_EAVE - 0.15,
        z0=z_eave0, z1=z_eave1, sag=0.22, corner_lift=0.46, tile_pitch=0.30,
    )
    _build_curved_tile_slope(
        mb, x_top=x_ridge, y_top=Y_RIDGE, x_eave=-3.82, y_eave=Y_EAVE - 0.15,
        z0=z_eave0, z1=z_eave1, sag=0.22, corner_lift=0.46, tile_pitch=0.30,
    )

    # Main raised tiled ridge (正脊) + upturned gable ridge finials (翘吻)
    n_r = 10
    for s in range(n_r):
        v0 = s / n_r
        v1 = (s + 1) / n_r
        z_a = z_eave0 + v0 * (z_eave1 - z_eave0)
        z_b = z_eave0 + v1 * (z_eave1 - z_eave0)
        ea = max(0.0, abs(z_a) / 4.48 - 0.70) / 0.30
        eb = max(0.0, abs(z_b) / 4.48 - 0.70) / 0.30
        ya = Y_RIDGE + 0.14 * (ea ** 2) + 0.08
        yb = Y_RIDGE + 0.14 * (eb ** 2) + 0.08
        rw = 0.22 + 0.004 * (s % 5)
        rt = 0.22 + 0.004 * (s % 3)
        mb.add_bar((x_ridge, ya, z_a), (x_ridge, yb, z_b), width=rw, thick=rt, mat_key="clay_ridge")
    # Upturned dragon/scroll ridge end finials (max Y = ~10.82m!)
    for z_end in (z_eave0 + 0.10, z_eave1 - 0.10):
        mb.add_box(x_ridge - 0.12, x_ridge + 0.12, Y_RIDGE + 0.05, Y_RIDGE + 0.34, z_end - 0.14, z_end + 0.14, "clay_ridge")

    # 2. Double-Eave Lower Skirts (下檐 above Ground Arcade & 腰檐 above 2nd Floor Gallery)
    # Ground floor arcade eave skirt (Y = 3.72 -> 3.22, projecting to X = +4.00)
    _build_curved_tile_slope(
        mb, x_top=X_FRONT - 0.05, y_top=Y_F2 + 0.52, x_eave=+4.02, y_eave=Y_F2 - 0.02,
        z0=-4.22, z1=+4.22, sag=0.08, corner_lift=0.22, tile_pitch=0.32, nu=4, nv=10,
    )
    # 2nd floor gallery eave skirt (Y = 6.45 -> 6.02, projecting to X = +4.04)
    _build_curved_tile_slope(
        mb, x_top=X_GAL2 - 0.15, y_top=Y_F3 + 0.44, x_eave=+4.05, y_eave=Y_F3 - 0.02,
        z0=-4.22, z1=+4.22, sag=0.06, corner_lift=0.20, tile_pitch=0.32, nu=4, nv=10,
    )

    # R18c: Carved 斗拱/撑拱 (dougong / angled eave brackets) under main front & rear eaves
    for z_br in (-3.60, -1.80, 0.00, +1.80, +3.60):
        mb.add_bar((+2.85, Y_EAVE - 0.72, z_br), (+3.72, Y_EAVE - 0.18, z_br), width=0.09, thick=0.11, mat_key="timber_warm")
        mb.add_box(+3.30, +3.74, Y_EAVE - 0.28, Y_EAVE - 0.16, z_br - 0.07, z_br + 0.07, "cedar")
        mb.add_bar((-2.70, Y_EAVE - 0.72, z_br), (-3.52, Y_EAVE - 0.18, z_br), width=0.09, thick=0.11, mat_key="timber_warm")

    # R18c: Twin vertical lacquered 1900s merchant shop signboards (竖匾) on front arcade posts
    for z_sb in (-3.45, +3.45):
        mb.add_box(+3.62, +3.88, 1.55, 3.05, z_sb - 0.04, z_sb + 0.04, "lacquer")
        mb.add_box(+3.60, +3.90, 1.52, 1.58, z_sb - 0.055, z_sb + 0.055, "brass")
        mb.add_box(+3.60, +3.90, 3.02, 3.08, z_sb - 0.055, z_sb + 0.055, "brass")
        mb.add_box(+3.42, +3.76, 3.08, 3.14, z_sb - 0.025, z_sb + 0.025, "cedar")


# ---------------------------------------------------------------------------
# 4. Instanced Details: 冰裂纹 & 万字纹 Lattice Windows, 雀替 Brackets, Plaque & Lanterns
# ---------------------------------------------------------------------------


def build_instanced_details(
    mb_static: GodotMeshBuilder,
    mats: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []

    # A. Instanced 冰裂纹 (Ice-Crackle) Lattice Window (local 1.32m wide Z x 1.38m tall Y)
    mb_ice = GodotMeshBuilder("TimberInn_WindowIceCrackle_Mesh", mats)
    w_hz, w_hy = 0.66, 0.69
    # Outer frame + glowing #FFDA93 paper backing
    mb_ice.add_box(-0.04, 0.04, -w_hy, -w_hy + 0.065, -w_hz, w_hz, "cedar")
    mb_ice.add_box(-0.04, 0.04, w_hy - 0.065, w_hy, -w_hz, w_hz, "cedar")
    mb_ice.add_box(-0.04, 0.04, -w_hy + 0.065, w_hy - 0.065, -w_hz, -w_hz + 0.065, "cedar")
    mb_ice.add_box(-0.04, 0.04, -w_hy + 0.065, w_hy - 0.065, w_hz - 0.065, w_hz, "cedar")
    mb_ice.add_box(-0.03, 0.00, -w_hy + 0.05, w_hy - 0.05, -w_hz + 0.05, w_hz - 0.05, "warm_glow")
    # Authentic asymmetric 冰裂纹 polygonal ice-crackle mullion segments
    ice_edges = [
        ((-0.60, -0.15), (-0.18, +0.12)),
        ((-0.18, +0.12), (+0.26, +0.28)),
        ((+0.26, +0.28), (+0.60, +0.08)),
        ((-0.18, +0.12), (-0.34, +0.62)),
        ((-0.18, +0.12), (+0.05, -0.30)),
        ((+0.05, -0.30), (-0.42, -0.62)),
        ((+0.05, -0.30), (+0.48, -0.48)),
        ((+0.48, -0.48), (+0.60, -0.62)),
        ((+0.26, +0.28), (+0.14, +0.62)),
        ((+0.26, +0.28), (+0.48, -0.48)),
        ((-0.60, +0.34), (-0.28, +0.36)),
        ((+0.05, -0.30), (-0.12, -0.62)),
    ]
    for seg_i, ((z0, y0), (z1, y1)) in enumerate(ice_edges):
        xc = 0.018 + 0.004 * (seg_i % 4)
        w_seg = 0.022 + 0.003 * (seg_i % 3)
        mb_ice.add_bar((xc, y0, z0), (xc, y1, z1), width=w_seg, thick=0.022, mat_key="timber_warm", up_hint=(1.0, 0.0, 0.0))
    mesh_ice = mb_ice.to_mesh_data()

    # B. Instanced 万字纹 (Wanzi / Key-Fret) Lattice Window (local 1.32m wide Z x 1.38m tall Y)
    mb_wz = GodotMeshBuilder("TimberInn_WindowWanzi_Mesh", mats)
    mb_wz.add_box(-0.04, 0.04, -w_hy, -w_hy + 0.065, -w_hz, w_hz, "cedar")
    mb_wz.add_box(-0.04, 0.04, w_hy - 0.065, w_hy, -w_hz, w_hz, "cedar")
    mb_wz.add_box(-0.04, 0.04, -w_hy + 0.065, w_hy - 0.065, -w_hz, -w_hz + 0.065, "cedar")
    mb_wz.add_box(-0.04, 0.04, -w_hy + 0.065, w_hy - 0.065, w_hz - 0.065, w_hz, "cedar")
    mb_wz.add_box(-0.03, 0.00, -w_hy + 0.05, w_hy - 0.05, -w_hz + 0.05, w_hz - 0.05, "warm_glow")
    # Center cross + 4 corner interlocking key-fret (万字纹) arms
    mb_wz.add_box(0.010, 0.034, -w_hy + 0.06, w_hy - 0.06, -0.016, 0.016, "timber_warm")
    mb_wz.add_box(0.014, 0.038, -0.016, 0.016, -w_hz + 0.06, w_hz - 0.06, "timber_warm")
    for sz in (-1.0, +1.0):
        for sy in (-1.0, +1.0):
            cz, cy = sz * 0.31, sy * 0.32
            # Inner geometric key-fret box & hook bars (staggered X to avoid coplanar overlaps)
            mb_wz.add_box(0.012, 0.036, cy - 0.14, cy + 0.14, cz - 0.14, cz - 0.115, "timber_warm")
            mb_wz.add_box(0.012, 0.036, cy - 0.14, cy + 0.14, cz + 0.115, cz + 0.14, "timber_warm")
            mb_wz.add_box(0.016, 0.040, cy - 0.14, cy - 0.115, cz - 0.14, cz + 0.14, "timber_warm")
            mb_wz.add_box(0.016, 0.040, cy + 0.115, cy + 0.14, cz - 0.14, cz + 0.14, "timber_warm")
            # Connecting arm to outer frame
            mb_wz.add_box(0.008, 0.032, cy - 0.015, cy + 0.015, cz + sz * 0.14, sz * (w_hz - 0.06), "timber_warm")
            mb_wz.add_box(0.008, 0.032, cy + sy * 0.14, sy * (w_hy - 0.06), cz - 0.015, cz + 0.015, "timber_warm")
    mesh_wz = mb_wz.to_mesh_data()

    # Place alternating 冰裂纹 & 万字纹 windows across 2nd & 3rd floor front (+X) & rear (-X) bays
    bay_centers_z = [-2.85, -0.95, +0.95, +2.85]
    win_idx = 0
    for fi, fy in enumerate([Y_F2 + 1.48, Y_F3 + 1.28]):
        for bi, bz in enumerate(bay_centers_z):
            use_ice = ((fi + bi) % 2 == 0)
            w_mesh = mesh_ice if use_ice else mesh_wz
            # Front facade (+X)
            win_idx += 1
            o_wf = bpy.data.objects.new(f"TimberInn_LatticeWin_{win_idx:02d}", w_mesh)
            o_wf.location = g2b(X_FRONT - 0.06, fy, bz)
            col.objects.link(o_wf)
            objs.append(o_wf)
            # Rear facade (-X) on outer bays
            if bi in (0, 3):
                win_idx += 1
                o_wb = bpy.data.objects.new(f"TimberInn_LatticeWin_{win_idx:02d}", w_mesh)
                o_wb.location = g2b(X_BACK + 0.06, fy, bz)
                o_wb.rotation_euler = (0.0, 0.0, math.pi)
                col.objects.link(o_wb)
                objs.append(o_wb)

    # C. Instanced Carved Wood Brackets (雀替) under arcade & gallery lintels
    mb_qt = GodotMeshBuilder("TimberInn_QuetiBracket_Mesh", mats)
    # Stepped carved cloud-scroll knee bracket (local origin at column-lintel corner, extending along +Z)
    mb_qt.add_box(-0.045, 0.045, -0.10, 0.00, 0.00, 0.46, "timber_warm")
    mb_qt.add_box(-0.040, 0.040, -0.22, -0.10, 0.00, 0.32, "timber_warm")
    mb_qt.add_box(-0.035, 0.035, -0.34, -0.22, 0.00, 0.18, "timber_warm")
    mb_qt.add_bar((0.0, -0.34, 0.04), (0.0, -0.04, 0.44), width=0.055, thick=0.055, mat_key="cedar", up_hint=(1.0, 0.0, 0.0))
    mesh_qt = mb_qt.to_mesh_data()

    qt_idx = 0
    for qx, qy in [(X_FRONT, Y_F2 - 0.30), (X_GAL2 - 0.08, Y_F3 - 0.08), (X_GAL3 - 0.08, Y_EAVE - 0.14)]:
        for ci, zc in enumerate(Z_COLS):
            if ci < len(Z_COLS) - 1:
                qt_idx += 1
                o_q = bpy.data.objects.new(f"TimberInn_Queti_{qt_idx:02d}", mesh_qt)
                o_q.location = g2b(qx, qy, zc + 0.08)
                col.objects.link(o_q)
                objs.append(o_q)
            if ci > 0:
                qt_idx += 1
                o_q = bpy.data.objects.new(f"TimberInn_Queti_{qt_idx:02d}", mesh_qt)
                o_q.location = g2b(qx, qy, zc - 0.08)
                o_q.rotation_euler = (0.0, 0.0, math.pi)
                col.objects.link(o_q)
                objs.append(o_q)

    # D. Hanging Carved Wooden Plaques (茶栈横匾 & 竖匾)
    # Horizontal main shopfront plaque centered above ground arcade (X=+3.32, Y=2.82, Z=0.0)
    mb_static.add_box(X_FRONT + 0.08, X_FRONT + 0.18, Y_F2 - 0.68, Y_F2 - 0.14, -1.15, +1.15, "cedar")
    # Carved brass/gold outer frame molding
    mb_static.add_box(X_FRONT + 0.16, X_FRONT + 0.21, Y_F2 - 0.70, Y_F2 - 0.64, -1.18, +1.18, "brass")
    mb_static.add_box(X_FRONT + 0.16, X_FRONT + 0.21, Y_F2 - 0.18, Y_F2 - 0.12, -1.18, +1.18, "brass")
    mb_static.add_box(X_FRONT + 0.16, X_FRONT + 0.21, Y_F2 - 0.70, Y_F2 - 0.12, -1.18, -1.12, "brass")
    mb_static.add_box(X_FRONT + 0.16, X_FRONT + 0.21, Y_F2 - 0.70, Y_F2 - 0.12, +1.12, +1.18, "brass")
    # Stylized carved gold relief calligraphy glyph blocks (4 characters)
    for cz in (-0.72, -0.24, +0.24, +0.72):
        mb_static.add_box(X_FRONT + 0.18, X_FRONT + 0.205, Y_F2 - 0.54, Y_F2 - 0.28, cz - 0.11, cz + 0.11, "brass")
    # Vertical hanging signboard suspended from 2nd floor corner bracket (Z = +3.92)
    mb_static.add_box(X_GAL2 - 0.06, X_GAL2 + 0.34, Y_F3 - 0.28, Y_F3 - 0.20, Z_COLS[-1] + 0.02, Z_COLS[-1] + 0.10, "cedar")
    mb_static.add_box(X_GAL2 + 0.10, X_GAL2 + 0.22, Y_F2 + 0.75, Y_F3 - 0.28, Z_COLS[-1] + 0.02, Z_COLS[-1] + 0.10, "cedar")
    mb_static.add_box(X_GAL2 + 0.09, X_GAL2 + 0.23, Y_F2 + 0.72, Y_F2 + 0.78, Z_COLS[-1] + 0.01, Z_COLS[-1] + 0.11, "brass")
    mb_static.add_box(X_GAL2 + 0.09, X_GAL2 + 0.23, Y_F3 - 0.31, Y_F3 - 0.25, Z_COLS[-1] + 0.01, Z_COLS[-1] + 0.11, "brass")

    # E. Instanced Silk/Paper Lanterns (#FFDA93 Emissive Glow)
    mb_lan = GodotMeshBuilder("TimberInn_Lantern_Mesh", mats)
    # Local origin at suspension hook (top)
    mb_lan.add_cylinder((0.0, 0.0, 0.0), (0.0, -0.22, 0.0), radius=0.010, segments=6, mat_key="cedar")
    mb_lan.add_cylinder((0.0, -0.20, 0.0), (0.0, -0.26, 0.0), radius=0.09, segments=10, mat_key="brass")
    mb_lan.add_sphere((0.0, -0.46, 0.0), radii=(0.18, 0.22, 0.18), mat_key="warm_glow", u_segs=10, v_segs=6)
    # Equatorial vermilion silk band & bottom brass cap + tassel
    mb_lan.add_cylinder((0.0, -0.48, 0.0), (0.0, -0.44, 0.0), radius=0.186, segments=10, mat_key="vermilion")
    mb_lan.add_cylinder((0.0, -0.66, 0.0), (0.0, -0.71, 0.0), radius=0.085, segments=10, mat_key="brass")
    mb_lan.add_cylinder((0.0, -0.71, 0.0), (0.0, -0.94, 0.0), radius=0.025, radius2=0.008, segments=6, mat_key="vermilion")
    mesh_lan = mb_lan.to_mesh_data()

    lantern_positions = [
        (X_FRONT + 0.42, Y_F2 - 0.02, -1.90),
        (X_FRONT + 0.42, Y_F2 - 0.02, +1.90),
        (X_GAL2 + 0.22, Y_F3 - 0.02, -3.70),
        (X_GAL2 + 0.22, Y_F3 - 0.02, +3.70),
        (X_GAL3 + 0.12, Y_EAVE - 0.12, -1.90),
        (X_GAL3 + 0.12, Y_EAVE - 0.12, +1.90),
    ]
    for idx, pos in enumerate(lantern_positions):
        o_l = bpy.data.objects.new(f"TimberInn_Lantern_{idx+1:02d}", mesh_lan)
        o_l.location = g2b(*pos)
        col.objects.link(o_l)
        objs.append(o_l)

    return objs


# ---------------------------------------------------------------------------
# 5. Clean Exterior Bounding Collider (-colonly)
# ---------------------------------------------------------------------------


def build_exterior_collider(
    mats: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
) -> bpy.types.Object:
    mb_col = GodotMeshBuilder("TimberInn_Exterior-colonly", mats)
    # Main 3-story building envelope (ground arcade recessed cleanly so player walks right beside columns)
    mb_col.add_box(X_BACK - 0.12, X_FRONT + 0.12, Y_STILT_BOT, Y_F2, Z_COLS[0] - 0.12, Z_COLS[-1] + 0.12, "stone_dark")
    mb_col.add_box(X_BACK - 0.12, X_GAL3 + 0.15, Y_F2, Y_EAVE, Z_COLS[0] - 0.12, Z_COLS[-1] + 0.12, "stone_dark")
    # Pitched roof prism envelope
    pts_roof = [
        (X_BACK - 0.45, Y_EAVE),
        (X_GAL3 + 0.18, Y_EAVE),
        (0.15, Y_RIDGE + 0.16),
    ]
    mb_col.add_polygon_prism_z(pts_roof, -4.35, +4.35, "stone_dark")
    return mb_col.finalize_object(col)


# ---------------------------------------------------------------------------
# Main Build, Export & Verification
# ---------------------------------------------------------------------------


def main() -> None:
    clear_scene()
    mats = create_materials()
    col = bpy.context.scene.collection

    mb_arch = GodotMeshBuilder("TimberInn_ChuanDouArchitecture", mats)
    build_stilt_foundation(mb_arch)
    build_chuandou_frame_and_walls(mb_arch)
    build_double_eave_roofs(mb_arch)

    inst_objs = build_instanced_details(mb_arch, mats, col)
    obj_arch = mb_arch.finalize_object(col)
    obj_col = build_exterior_collider(mats, col)

    # Round 4 Draw-Call Consolidation: merge all visual meshes into one static object
    # (TimberInn_Visual) so glTF emits <= 12 primitive batches (1 per material) while
    # keeping TimberInn_Exterior-colonly as a separate collider object.
    bpy.context.view_layer.update()
    for o in inst_objs:
        if o.data.users > 1:
            o.data = o.data.copy()

    bpy.ops.object.select_all(action="DESELECT")
    obj_arch.select_set(True)
    for o in inst_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obj_arch
    bpy.ops.object.join()

    obj_arch.name = "TimberInn_Visual"
    obj_arch.data.name = "TimberInn_Visual"
    bpy.ops.object.select_all(action="DESELECT")
    obj_arch.select_set(True)
    bpy.context.view_layer.objects.active = obj_arch
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Clean up orphaned mesh datablocks from pre-join instanced meshes
    for m in list(bpy.data.meshes):
        if m.users == 0:
            bpy.data.meshes.remove(m)

    all_objs = [obj_arch, obj_col]

    # Purge unused materials
    used_mats = {m for o in all_objs for m in o.data.materials if m is not None}
    for m in list(bpy.data.materials):
        if m not in used_mats:
            bpy.data.materials.remove(m)

    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    # Mandatory Verification
    total_tris = 0
    unique_tris = 0
    min_g = [1e9, 1e9, 1e9]
    max_g = [-1e9, -1e9, -1e9]
    seen_meshes = set()
    for o in all_objs:
        mesh = o.data
        mesh.calc_loop_triangles()
        t = len(mesh.loop_triangles)
        total_tris += t
        if mesh not in seen_meshes:
            unique_tris += t
            seen_meshes.add(mesh)
        mw = o.matrix_world
        for v in mesh.vertices:
            w = mw @ v.co
            gx, gy, gz = w.x, w.z, -w.y
            min_g[0], max_g[0] = min(min_g[0], gx), max(max_g[0], gx)
            min_g[1], max_g[1] = min(min_g[1], gy), max(max_g[1], gy)
            min_g[2], max_g[2] = min(min_g[2], gz), max(max_g[2], gz)

    file_size = os.path.getsize(OUTPUT_PATH)
    print("=== TimberInn.glb Chongqing Historical Upgrade Verification ===")
    print(f"Output:           {OUTPUT_PATH}")
    print(f"File Size:        {file_size:,} bytes ({file_size / 1024.0:.2f} KB | {file_size / (1024.0 * 1024.0):.3f} MB)")
    print(f"Triangles:        {total_tris:,} instanced ({unique_tris:,} unique across {len(seen_meshes)} meshes)")
    print(f"Materials:        {len(used_mats)} (limit <= 12)")
    print(f"Godot BBox X:     [{min_g[0]:.3f}, {max_g[0]:.3f}] (depth {max_g[0] - min_g[0]:.2f}m)")
    print(f"Godot BBox Y:     [{min_g[1]:.3f}, {max_g[1]:.3f}] (stilt {min_g[1]:.2f}m .. ridge {max_g[1]:.2f}m)")
    print(f"Godot BBox Z:     [{min_g[2]:.3f}, {max_g[2]:.3f}] (width {max_g[2] - min_g[2]:.2f}m)")

    assert os.path.exists(OUTPUT_PATH), "TimberInn.glb missing!"
    assert file_size < MAX_FILE_BYTES, f"TimberInn.glb exceeds 1.6 MB: {file_size}"
    assert len(used_mats) <= 12, f"Too many materials: {len(used_mats)} > 12"
    assert min_g[1] <= -3.59, f"Stilt foundation did not reach Y=-3.6m: {min_g[1]}"
    assert max_g[0] <= 4.85, f"Front overhang exceeds +4.85m alley clearance: {max_g[0]}"
    print("ALL VERIFICATION ASSERTIONS PASSED.")


if __name__ == "__main__":
    main()
