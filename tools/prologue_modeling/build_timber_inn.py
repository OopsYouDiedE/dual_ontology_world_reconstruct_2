#!/usr/bin/env python3
"""
Round 16: TimberInn.glb — Clipping Fix (max_x <= +4.85m) & Refined East Asian Multi-Eave Timber Inn
Target: /home/spark/dual_ontology_world_reconstruct_2/assets/architecture/prologue/TimberInn.glb
Blender 5.3.0 -> Godot 4.8 (export_yup=True)

Coordinate contract (Blender local):
  - Front facade faces +X (toward stepped alley; placed at world X = -7.4m -> max_x <= +4.85m clears X = -2.55m)
  - Length along alley (Y): core 12.0m (-6.0 .. +6.0), eaves ~ -6.8 .. +6.8
  - Depth (X): -4.0 .. +4.85m (hard clamped <= +4.85m)
  - Ground base sits cleanly on Z = 0.0, peak ridge height = 14.0m
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUT_PATH = os.path.join(REPO_ROOT, "assets", "architecture", "prologue", "TimberInn.glb")
MAX_X_LIMIT = 4.85
MAX_FILE_BYTES = int(1.90 * 1024 * 1024)


# ---------------------------------------------------------------------------
# Color & Material Helpers
# ---------------------------------------------------------------------------
def hex_to_linear_rgba(hex_str: str, alpha: float = 1.0):
    hex_str = hex_str.lstrip("#")
    r = int(hex_str[0:2], 16) / 255.0
    g = int(hex_str[2:4], 16) / 255.0
    b = int(hex_str[4:6], 16) / 255.0

    def srgb_to_lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b), alpha)


def make_pbr_mat(
    name: str,
    hex_color: str,
    roughness: float = 0.75,
    metallic: float = 0.0,
    emission_hex: str | None = None,
    emission_strength: float = 0.0,
):
    mat = bpy.data.materials.new(name=name)
    if mat.node_tree is None:
        mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_to_linear_rgba(hex_color)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = hex_to_linear_rgba(emission_hex)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def create_materials():
    return {
        "stone": make_pbr_mat("Mat_AshlarStone", "#B8AFA2", roughness=0.86),
        "dark_stone": make_pbr_mat("Mat_DarkStone", "#7A7268", roughness=0.88),
        "plaster": make_pbr_mat("Mat_Plaster", "#EFE8DA", roughness=0.85),
        "timber": make_pbr_mat("Mat_DarkTimber", "#3F2517", roughness=0.80),
        "timber_weathered": make_pbr_mat("Mat_TimberWeathered", "#311C11", roughness=0.86),
        "timber_light": make_pbr_mat("Mat_LightTimber", "#70482C", roughness=0.70),
        "lacquer": make_pbr_mat("Mat_LacquerWood", "#24140E", roughness=0.28, metallic=0.06),
        "tile": make_pbr_mat("Mat_RoofTile", "#2F3E4B", roughness=0.62, metallic=0.06),
        "tile_weathered": make_pbr_mat("Mat_TileWeathered", "#26333E", roughness=0.68, metallic=0.04),
        "tile_ridge": make_pbr_mat("Mat_RoofRidge", "#24313C", roughness=0.42, metallic=0.08),
        "brass": make_pbr_mat("Mat_BrassTrim", "#CBA45C", roughness=0.25, metallic=0.88),
        "bronze": make_pbr_mat("Mat_AgedBronze", "#6E5A44", roughness=0.42, metallic=0.78),
        "iron": make_pbr_mat("Mat_WroughtIron", "#2B2E33", roughness=0.45, metallic=0.75),
        "vermilion": make_pbr_mat(
            "Mat_VermilionTassel", "#C44A38", roughness=0.66,
            emission_hex="#5A2214", emission_strength=0.26,
        ),
        "copper": make_pbr_mat("Mat_OxidizedCopper", "#4A7870", roughness=0.48, metallic=0.58),
        "terracotta": make_pbr_mat("Mat_Terracotta", "#A65840", roughness=0.84),
        "foliage": make_pbr_mat("Mat_FoliageGreen", "#566B4E", roughness=0.76),
        "noren_indigo": make_pbr_mat(
            "Mat_IndigoNoren", "#28405C", roughness=0.84,
            emission_hex="#36281E", emission_strength=0.22,
        ),
        "ceramic_glaze": make_pbr_mat("Mat_GlazedCeramic", "#3B4F4A", roughness=0.22, metallic=0.05),
        "window_glow": make_pbr_mat(
            "Mat_WindowGlow", "#FFC262", roughness=0.26,
            emission_hex="#FFAA3C", emission_strength=2.9,
        ),
        "lantern_amber": make_pbr_mat(
            "Mat_LanternAmber", "#FFCC6E", roughness=0.34,
            emission_hex="#FFB03B", emission_strength=4.4,
        ),
        "lantern_red": make_pbr_mat(
            "Mat_LanternRed", "#D84532", roughness=0.36,
            emission_hex="#EA522E", emission_strength=3.9,
        ),
    }


# ---------------------------------------------------------------------------
# BMesh Geometry Collector (Box UVs + Outward Normals)
# ---------------------------------------------------------------------------
class MeshCollector:
    def __init__(self, name: str, material):
        self.name = name
        self.material = material
        self.bm = bmesh.new()

    def add_box(self, center, size, rot_euler=(0.0, 0.0, 0.0)):
        sx, sy, sz = size
        mat = (
            Matrix.Translation(Vector(center))
            @ Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
            @ Matrix.Diagonal((sx, sy, sz, 1.0))
        )
        bmesh.ops.create_cube(self.bm, size=1.0, matrix=mat)

    def add_box_minmax(self, x0, x1, y0, y1, z0, z1):
        cx = 0.5 * (x0 + x1)
        cy = 0.5 * (y0 + y1)
        cz = 0.5 * (z0 + z1)
        self.add_box((cx, cy, cz), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)))

    def add_beam_between(self, p0, p1, width, height):
        v0 = Vector(p0)
        v1 = Vector(p1)
        delta = v1 - v0
        length = delta.length
        if length < 1e-5:
            return
        mid = 0.5 * (v0 + v1)
        direction = delta.normalized()
        up = Vector((0.0, 0.0, 1.0))
        if abs(direction.dot(up)) > 0.99:
            up = Vector((1.0, 0.0, 0.0))
        right = direction.cross(up).normalized()
        true_up = right.cross(direction).normalized()
        rot = Matrix((
            (direction.x, right.x, true_up.x, 0.0),
            (direction.y, right.y, true_up.y, 0.0),
            (direction.z, right.z, true_up.z, 0.0),
            (0.0, 0.0, 0.0, 1.0),
        ))
        mat = Matrix.Translation(mid) @ rot @ Matrix.Diagonal((length, width, height, 1.0))
        bmesh.ops.create_cube(self.bm, size=1.0, matrix=mat)

    def add_prism_grid_shell(self, grid_top, grid_bot):
        nu = len(grid_top)
        nv = len(grid_top[0])
        vtop = [[self.bm.verts.new(grid_top[i][j]) for j in range(nv)] for i in range(nu)]
        vbot = [[self.bm.verts.new(grid_bot[i][j]) for j in range(nv)] for i in range(nu)]

        for i in range(nu - 1):
            for j in range(nv - 1):
                self.bm.faces.new((vtop[i][j], vtop[i + 1][j], vtop[i + 1][j + 1], vtop[i][j + 1]))
                self.bm.faces.new((vbot[i][j], vbot[i][j + 1], vbot[i + 1][j + 1], vbot[i + 1][j]))

        for i in range(nu - 1):
            self.bm.faces.new((vbot[i][0], vbot[i + 1][0], vtop[i + 1][0], vtop[i][0]))
            self.bm.faces.new((vbot[i + 1][nv - 1], vbot[i][nv - 1], vtop[i][nv - 1], vtop[i + 1][nv - 1]))
        for j in range(nv - 1):
            self.bm.faces.new((vbot[0][j + 1], vbot[0][j], vtop[0][j], vtop[0][j + 1]))
            self.bm.faces.new((vbot[nu - 1][j], vbot[nu - 1][j + 1], vtop[nu - 1][j + 1], vtop[nu - 1][j]))

    def add_uv_sphere(self, center, radii, segments=8, ring_count=5, smooth=True):
        rx, ry, rz = radii
        mat = Matrix.Translation(Vector(center)) @ Matrix.Diagonal((rx, ry, rz, 1.0))
        res = bmesh.ops.create_uvsphere(
            self.bm, u_segments=segments, v_segments=ring_count, radius=1.0, matrix=mat
        )
        if smooth:
            vset = set(res["verts"])
            for f in self.bm.faces:
                if all(v in vset for v in f.verts):
                    f.smooth = True

    def add_revolved_solid(self, center, profile_rz, segments=10, smooth=True):
        """
        Build a closed watertight revolved solid from profile_rz = [(r, z_offset), ...]
        ordered from bottom to top (r > 0). Caps bottom and top cleanly.
        """
        cx, cy, cz = center
        rings = []
        for r, dz in profile_rz:
            ring = []
            for s in range(segments):
                ang = 2.0 * math.pi * (s / segments)
                v = self.bm.verts.new((cx + r * math.cos(ang), cy + r * math.sin(ang), cz + dz))
                ring.append(v)
            rings.append(ring)

        created_faces = []
        for ri in range(len(rings) - 1):
            r0, r1 = rings[ri], rings[ri + 1]
            for s in range(segments):
                sn = (s + 1) % segments
                f = self.bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.smooth = smooth
                created_faces.append(f)

        # Bottom & top caps
        f_bot = self.bm.faces.new(list(reversed(rings[0])))
        f_top = self.bm.faces.new(rings[-1])
        f_bot.smooth = False
        f_top.smooth = False

    def add_torus_ring(self, center, major_r, minor_r, maj_seg=10, min_seg=5, rot_euler=(0.0, 0.0, 0.0), smooth=True):
        """Build a closed slim torus ring (for lantern bamboo hoops & continuous copper chain links)."""
        mat = (
            Matrix.Translation(Vector(center))
            @ Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
        )
        rings = []
        for i in range(maj_seg):
            theta = 2.0 * math.pi * (i / maj_seg)
            ct, st = math.cos(theta), math.sin(theta)
            ring = []
            for j in range(min_seg):
                phi = 2.0 * math.pi * (j / min_seg)
                cp, sp = math.cos(phi), math.sin(phi)
                rr = major_r + minor_r * cp
                local_p = Vector((rr * ct, rr * st, minor_r * sp))
                ring.append(self.bm.verts.new(mat @ local_p))
            rings.append(ring)
        for i in range(maj_seg):
            inext = (i + 1) % maj_seg
            for j in range(min_seg):
                jnext = (j + 1) % min_seg
                f = self.bm.faces.new((rings[i][j], rings[inext][j], rings[inext][jnext], rings[i][jnext]))
                f.smooth = smooth

    def add_tapered_cup(self, center, r_bot, r_top, depth, segments=6):
        mat = Matrix.Translation(Vector(center))
        bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segments,
            radius1=r_bot,
            radius2=r_top,
            depth=depth,
            matrix=mat,
        )

    def add_cylinder(self, center, radius, depth, segments=7, rot_euler=(0.0, 0.0, 0.0)):
        mat = (
            Matrix.Translation(Vector(center))
            @ Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
        )
        bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segments,
            radius1=radius,
            radius2=radius,
            depth=depth,
            matrix=mat,
        )

    def finalize(self, collection):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-4)
        # Clean loose edges and isolated vertices
        loose_edges = [e for e in self.bm.edges if len(e.link_faces) == 0]
        if loose_edges:
            bmesh.ops.delete(self.bm, geom=loose_edges, context="EDGES_FACES")
        loose_verts = [v for v in self.bm.verts if len(v.link_faces) == 0]
        if loose_verts:
            bmesh.ops.delete(self.bm, geom=loose_verts, context="VERTS")
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        vol = self.bm.calc_volume()
        assert vol > 0.0, f"{self.name}: inverted normals detected (signed volume={vol:.6f})"

        uv_layer = self.bm.loops.layers.uv.verify()
        for face in self.bm.faces:
            n = face.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for loop in face.loops:
                co = loop.vert.co
                if az >= ax and az >= ay:
                    u, v = co.x * 0.25, co.y * 0.25
                elif ax >= ay and ax >= az:
                    u, v = co.y * 0.25, co.z * 0.25
                else:
                    u, v = co.x * 0.25, co.z * 0.25
                loop[uv_layer].uv = (u, v)

        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        mesh.materials.append(self.material)

        obj = bpy.data.objects.new(self.name, mesh)
        collection.objects.link(obj)
        return obj


# ---------------------------------------------------------------------------
# Architectural Modules (Tightened +X Envelope: Core Front = +3.10m, Max Eave <= +4.82m)
# ---------------------------------------------------------------------------
FRONT_X_12 = 3.10   # 1F & 2F main front wall X
FRONT_X_3 = 2.86    # 3F inset front wall X
BACK_X_12 = -4.00
BACK_X_3 = -3.76


def build_stone_plinth(stone: MeshCollector, dark_stone: MeshCollector):
    """
    Ashlar stone foundation extending down to Blender Z = -0.60m (Godot Y = -0.60m)
    so the inn never floats on the sloped stepped alley, with >=0.01m offset between trims.
    """
    # Deep stone foundation skirt extending down to Z = -1.80m (Godot Y = -1.80m) for cam7 slope/mist-sea grounding
    dark_stone.add_box_minmax(BACK_X_12 - 0.08, FRONT_X_12 + 0.26, -6.04, 6.04, -1.80, -1.48)
    stone.add_box_minmax(BACK_X_12, FRONT_X_12 + 0.18, -5.95, 5.95, -1.48, 1.34)
    # Deep masonry string-course band at Z = -0.85m + ground-line trim & upper plinth cap
    dark_stone.add_box_minmax(BACK_X_12 - 0.05, FRONT_X_12 + 0.23, -6.00, 6.00, -0.92, -0.78)
    dark_stone.add_box_minmax(BACK_X_12 - 0.05, FRONT_X_12 + 0.24, -6.00, 6.00, 0.00, 0.22)
    dark_stone.add_box_minmax(BACK_X_12 - 0.05, FRONT_X_12 + 0.26, -6.00, 6.00, 1.34, 1.50)

    # Ashlar relief stone bands along front plinth (0.04m proud of front plinth face)
    for z_band in (0.58, 0.96):
        dark_stone.add_box_minmax(FRONT_X_12 + 0.18, FRONT_X_12 + 0.23, -5.94, 4.70, z_band, z_band + 0.05)

    # Corner stone pier on +Y/+X end (north-east buttress extended down to -1.80m)
    dark_stone.add_box_minmax(2.20, 3.48, 4.68, 6.04, -1.80, -1.48)
    stone.add_box_minmax(2.25, 3.42, 4.72, 5.95, -1.48, 4.12)
    dark_stone.add_box_minmax(2.20, 3.48, 4.68, 6.00, 4.12, 4.34)
    for z in (-0.8, 1.0, 2.0, 3.0):
        dark_stone.add_box_minmax(2.22, 3.46, 4.70, 5.98, z, z + 0.08)

    # Low stone entrance apron / curb along +X (extended to -1.80m, 0.02m clear of plinth face)
    dark_stone.add_box_minmax(FRONT_X_12 + 0.20, 3.66, -5.82, 4.68, -1.80, -1.48)
    stone.add_box_minmax(FRONT_X_12 + 0.20, 3.62, -5.80, 4.68, -1.48, 0.34)
    dark_stone.add_box_minmax(FRONT_X_12 + 0.20, 3.66, -5.80, 4.68, 0.34, 0.42)


def build_core_walls_and_timber_frame(
    plaster: MeshCollector,
    timber: MeshCollector,
    timber_weathered: MeshCollector,
    timber_light: MeshCollector,
):
    """3-story plaster core + exposed cedar post-and-beam skeleton."""
    # Core plaster mass (warm-ivory shikkui wall between deep walnut frame)
    plaster.add_box_minmax(BACK_X_12 + 0.08, FRONT_X_12 - 0.12, -5.75, 5.75, 1.48, 7.15)
    plaster.add_box_minmax(BACK_X_3 + 0.08, FRONT_X_3 - 0.12, -5.40, 5.40, 7.15, 10.45)
    # Crisp raised warm-ivory upper/lower spandrel plaster panels on 2F & 3F front bays (clear of windows)
    plaster.add_box_minmax(FRONT_X_12 - 0.12, FRONT_X_12 - 0.01, -5.60, 5.60, 6.64, 6.96)
    plaster.add_box_minmax(FRONT_X_12 - 0.12, FRONT_X_12 - 0.01, -5.60, 5.60, 3.74, 3.98)
    plaster.add_box_minmax(FRONT_X_3 - 0.12, FRONT_X_3 - 0.01, -5.26, 5.26, 9.90, 10.26)
    plaster.add_box_minmax(FRONT_X_3 - 0.12, FRONT_X_3 - 0.01, -5.26, 5.26, 7.20, 7.44)

    # Gable attic triangular infill under 3F roof
    for y_sign in (-1.0, 1.0):
        yc = y_sign * 5.25
        plaster.add_box_minmax(-2.95, 2.05, yc - 0.13, yc + 0.13, 10.45, 11.45)
        plaster.add_box_minmax(-2.00, 1.10, yc - 0.13, yc + 0.13, 11.45, 12.25)
        plaster.add_box_minmax(-1.10, 0.20, yc - 0.13, yc + 0.13, 12.25, 12.78)
        # Gable timber king-post & collar beam
        timber.add_box_minmax(-0.52, -0.38, yc - 0.18, yc + 0.18, 10.45, 12.85)
        timber.add_box_minmax(-2.20, 1.30, yc - 0.18, yc + 0.18, 11.38, 11.54)

    # Vertical posts — 1F & 2F (subtle weathered tonal variation on alternating & lower posts)
    y_posts_12 = [-5.75, -3.45, -1.15, 1.15, 3.45, 5.75]
    for idx, yp in enumerate(y_posts_12):
        post_col = timber_weathered if (idx % 2 == 0) else timber
        post_col.add_box_minmax(FRONT_X_12 - 0.16, FRONT_X_12 + 0.14, yp - 0.14, yp + 0.14, 1.42, 7.20)
        timber_weathered.add_box_minmax(BACK_X_12 - 0.06, BACK_X_12 + 0.22, yp - 0.14, yp + 0.14, 1.42, 7.20)
    for xp in (-1.75, 0.65):
        for ys in (-5.75, 5.75):
            timber.add_box_minmax(xp - 0.13, xp + 0.13, ys - 0.14, ys + 0.14, 1.42, 7.20)

    # Vertical posts — 3F
    y_posts_3 = [-5.40, -3.24, -1.08, 1.08, 3.24, 5.40]
    for yp in y_posts_3:
        timber.add_box_minmax(FRONT_X_3 - 0.15, FRONT_X_3 + 0.13, yp - 0.13, yp + 0.13, 7.10, 10.50)
        timber.add_box_minmax(BACK_X_3 - 0.06, BACK_X_3 + 0.20, yp - 0.13, yp + 0.13, 7.10, 10.50)
    for xp in (-1.60, 0.60):
        for ys in (-5.40, 5.40):
            timber.add_box_minmax(xp - 0.12, xp + 0.12, ys - 0.13, ys + 0.13, 7.10, 10.50)

    # Horizontal ring beams — 1F & 2F (lower damp-zone sill & 2F tie beam use weathered tone)
    for b_idx, z_beam in enumerate((1.50, 3.64, 5.42, 7.08)):
        beam_col = timber_weathered if (b_idx in (0, 2)) else timber
        beam_col.add_box_minmax(FRONT_X_12 - 0.14, FRONT_X_12 + 0.18, -5.88, 5.88, z_beam - 0.13, z_beam + 0.13)
        timber.add_box_minmax(BACK_X_12 - 0.08, BACK_X_12 + 0.22, -5.88, 5.88, z_beam - 0.13, z_beam + 0.13)
        timber.add_box_minmax(BACK_X_12 - 0.06, FRONT_X_12 + 0.16, -5.88, -5.62, z_beam - 0.13, z_beam + 0.13)
        timber.add_box_minmax(BACK_X_12 - 0.06, FRONT_X_12 + 0.16, 5.62, 5.88, z_beam - 0.13, z_beam + 0.13)

    # Horizontal ring beams — 3F
    for z_beam in (8.82, 10.38):
        timber.add_box_minmax(FRONT_X_3 - 0.13, FRONT_X_3 + 0.16, -5.52, 5.52, z_beam - 0.12, z_beam + 0.12)
        timber.add_box_minmax(BACK_X_3 - 0.08, BACK_X_3 + 0.20, -5.52, 5.52, z_beam - 0.12, z_beam + 0.12)
        timber.add_box_minmax(BACK_X_3 - 0.06, FRONT_X_3 + 0.14, -5.52, -5.28, z_beam - 0.12, z_beam + 0.12)
        timber.add_box_minmax(BACK_X_3 - 0.06, FRONT_X_3 + 0.14, 5.28, 5.52, z_beam - 0.12, z_beam + 0.12)

    # Exposed lighter cedar beam ends along +X
    for yp in y_posts_12:
        timber_light.add_box_minmax(FRONT_X_12 + 0.12, FRONT_X_12 + 0.34, yp - 0.10, yp + 0.10, 3.54, 3.74)
        timber_light.add_box_minmax(FRONT_X_12 + 0.12, FRONT_X_12 + 0.34, yp - 0.10, yp + 0.10, 6.98, 7.18)


def add_recessed_lattice_window(
    timber: MeshCollector,
    timber_light: MeshCollector,
    window_glow: MeshCollector,
    face_coord: float,
    center_along: float,
    z_bot: float,
    width: float,
    height: float,
    cols: int = 4,
    rows: int = 4,
    facing: str = "+X",
):
    """
    Deeply recessed glowing lattice window:
      - Outer deep timber casing projects 0.14m forward and 0.10m back (total 0.24m reveal depth)
      - Glowing #FFDA93 shoji pane sits recessed inside the casing (no surface pasting / z-fighting)
      - Projecting sill & lintel drip cap + fine lattice mullions in front of the glowing pane
    """
    recess_in = 0.09
    proj_out = 0.14
    outer_t = 0.09
    mullion_t = 0.04

    if facing == "+X":
        x_glow = face_coord - recess_in
        x_out = face_coord + proj_out
        # Recessed glowing pane (>=0.02m proud of plaster core at face_coord-0.12, inset behind mullions)
        window_glow.add_box_minmax(
            x_glow - 0.01, x_glow + 0.025,
            center_along - width * 0.5 + outer_t * 0.6,
            center_along + width * 0.5 - outer_t * 0.6,
            z_bot + outer_t * 0.6, z_bot + height - outer_t * 0.6,
        )
        # Deep casing surround (jambs, sill, lintel)
        timber.add_box_minmax(x_glow, x_out + 0.04, center_along - width * 0.5 - 0.04, center_along + width * 0.5 + 0.04, z_bot - 0.02, z_bot + outer_t)
        timber.add_box_minmax(x_glow, x_out + 0.05, center_along - width * 0.5 - 0.05, center_along + width * 0.5 + 0.05, z_bot + height - outer_t, z_bot + height + 0.03)
        timber.add_box_minmax(x_glow, x_out, center_along - width * 0.5, center_along - width * 0.5 + outer_t, z_bot, z_bot + height)
        timber.add_box_minmax(x_glow, x_out, center_along + width * 0.5 - outer_t, center_along + width * 0.5, z_bot, z_bot + height)
        # Inner sliding sash divider & mullions (proud of glowing pane by 0.09m)
        x_mul0, x_mul1 = face_coord + 0.01, x_out - 0.03
        for c in range(1, cols):
            yc = (center_along - width * 0.5) + width * (c / cols)
            t = mullion_t * (1.45 if c == cols // 2 else 1.0)
            timber_light.add_box_minmax(x_mul0, x_mul1, yc - t * 0.5, yc + t * 0.5, z_bot + outer_t * 0.5, z_bot + height - outer_t * 0.5)
        for r in range(1, rows):
            zr = z_bot + height * (r / rows)
            timber_light.add_box_minmax(x_mul0, x_mul1, center_along - width * 0.5 + outer_t * 0.5, center_along + width * 0.5 - outer_t * 0.5, zr - mullion_t * 0.5, zr + mullion_t * 0.5)

    elif facing == "-Y":
        # Plaster wall ends at face_coord; place glowing pane 0.018m proud of plaster and project deep casing outward
        y_glow_back = face_coord - 0.018
        y_glow_front = face_coord - 0.045
        y_out = face_coord - 0.21
        window_glow.add_box_minmax(
            center_along - width * 0.5 + outer_t * 0.6,
            center_along + width * 0.5 - outer_t * 0.6,
            y_glow_front, y_glow_back,
            z_bot + outer_t * 0.6, z_bot + height - outer_t * 0.6,
        )
        timber.add_box_minmax(center_along - width * 0.5 - 0.04, center_along + width * 0.5 + 0.04, y_out - 0.04, face_coord - 0.01, z_bot - 0.02, z_bot + outer_t)
        timber.add_box_minmax(center_along - width * 0.5 - 0.05, center_along + width * 0.5 + 0.05, y_out - 0.05, face_coord - 0.01, z_bot + height - outer_t, z_bot + height + 0.03)
        timber.add_box_minmax(center_along - width * 0.5, center_along - width * 0.5 + outer_t, y_out, face_coord - 0.01, z_bot, z_bot + height)
        timber.add_box_minmax(center_along + width * 0.5 - outer_t, center_along + width * 0.5, y_out, face_coord - 0.01, z_bot, z_bot + height)
        y_mul0, y_mul1 = y_out + 0.03, y_glow_front - 0.035
        for c in range(1, cols):
            xc = (center_along - width * 0.5) + width * (c / cols)
            timber_light.add_box_minmax(xc - mullion_t * 0.5, xc + mullion_t * 0.5, y_mul0, y_mul1, z_bot + outer_t * 0.5, z_bot + height - outer_t * 0.5)
        for r in range(1, rows):
            zr = z_bot + height * (r / rows)
            timber_light.add_box_minmax(center_along - width * 0.5 + outer_t * 0.5, center_along + width * 0.5 - outer_t * 0.5, y_mul0, y_mul1, zr - mullion_t * 0.5, zr + mullion_t * 0.5)


def build_all_windows(timber: MeshCollector, timber_light: MeshCollector, window_glow: MeshCollector):
    # 1F Front (+X) deeply recessed tea-house windows
    for yc in (-4.6, -2.3, 0.0, 2.3):
        add_recessed_lattice_window(timber, timber_light, window_glow, FRONT_X_12, yc, 1.68, 1.88, 1.72, cols=4, rows=3, facing="+X")

    # 2F Front (+X) tall glowing lattice gallery windows (5 bays)
    for yc in (-4.6, -2.3, 0.0, 2.3, 4.6):
        add_recessed_lattice_window(timber, timber_light, window_glow, FRONT_X_12, yc, 4.02, 1.94, 2.60, cols=4, rows=5, facing="+X")

    # 3F Front (+X) upper gallery glowing windows (5 bays)
    for yc in (-4.32, -2.16, 0.0, 2.16, 4.32):
        add_recessed_lattice_window(timber, timber_light, window_glow, FRONT_X_3, yc, 7.48, 1.82, 2.38, cols=4, rows=4, facing="+X")

    # Side (-Y) gable glowing windows
    add_recessed_lattice_window(timber, timber_light, window_glow, -5.75, -0.45, 4.35, 2.05, 1.78, cols=4, rows=4, facing="-Y")
    add_recessed_lattice_window(timber, timber_light, window_glow, -5.40, -0.45, 7.75, 1.88, 1.70, cols=4, rows=4, facing="-Y")


def add_ornate_railing_span(
    timber: MeshCollector,
    timber_light: MeshCollector,
    x_rail: float,
    y0: float,
    y1: float,
    z_deck: float,
    rail_h: float = 1.04,
):
    """
    East Asian balcony railing combining vertical slats (竖棂格) with recessed geometric
    fretwork / wanzi-inspired horizontal cross-bars (回纹/万字纹隔断).
    """
    # Top handrail, upper frieze rail, bottom kick rail
    timber.add_box_minmax(x_rail - 0.10, x_rail + 0.02, y0, y1, z_deck + rail_h - 0.07, z_deck + rail_h)
    timber.add_box_minmax(x_rail - 0.08, x_rail, y0, y1, z_deck + rail_h - 0.28, z_deck + rail_h - 0.22)
    timber.add_box_minmax(x_rail - 0.08, x_rail, y0, y1, z_deck + 0.14, z_deck + 0.21)

    # Vertical slats in lower zone (z + 0.20 .. z + rail_h - 0.26)
    y_cur = y0 + 0.16
    idx = 0
    while y_cur < y1 - 0.10:
        timber_light.add_box_minmax(
            x_rail - 0.065, x_rail - 0.015,
            y_cur - 0.022, y_cur + 0.022,
            z_deck + 0.20, z_deck + rail_h - 0.25,
        )
        # Alternating geometric fretwork cross-blocks in upper frieze band (wanzi-style rhythm)
        if idx % 2 == 0 and y_cur + 0.22 < y1 - 0.08:
            timber_light.add_box_minmax(
                x_rail - 0.065, x_rail - 0.015,
                y_cur - 0.02, y_cur + 0.22,
                z_deck + rail_h - 0.19, z_deck + rail_h - 0.14,
            )
            timber_light.add_box_minmax(
                x_rail - 0.065, x_rail - 0.015,
                y_cur - 0.02, y_cur + 0.025,
                z_deck + rail_h - 0.24, z_deck + rail_h - 0.07,
            )
        y_cur += 0.21
        idx += 1


def build_balconies_and_exterior_stairs(
    timber: MeshCollector,
    timber_light: MeshCollector,
    brass: MeshCollector,
):
    """
    2F Balcony (X: 3.10 -> 4.30m) & 3F Balcony (X: 2.86 -> 4.04m)
    Exterior wooden staircase tucked strictly within X in [3.44, 4.30m] (zero alley clipping!).
    """
    # --- 2F Balcony (Z = 3.68, X up to 4.30m) ---
    bal2_y0, bal2_y1 = -5.80, 4.68
    bal2_x0, bal2_x1 = FRONT_X_12, 4.30
    z2 = 3.68
    timber_light.add_box_minmax(bal2_x0, bal2_x1, bal2_y0, bal2_y1, z2 - 0.14, z2)
    timber.add_box_minmax(bal2_x1 - 0.12, bal2_x1 + 0.04, bal2_y0 - 0.06, bal2_y1 + 0.06, z2 - 0.22, z2 + 0.03)

    brace_ys_2 = [-5.55, -3.45, -1.15, 1.15, 3.45, 4.55]
    for yb in brace_ys_2:
        timber.add_box_minmax(FRONT_X_12 - 0.08, bal2_x1 + 0.06, yb - 0.09, yb + 0.09, z2 - 0.24, z2 - 0.10)
        # Diagonal knee brace (斜撑牛腿)
        timber.add_beam_between((FRONT_X_12 + 0.04, yb, 2.38), (bal2_x1 - 0.10, yb, z2 - 0.18), width=0.13, height=0.15)
        timber_light.add_beam_between((FRONT_X_12 + 0.04, yb, 2.96), (FRONT_X_12 + 0.62, yb, z2 - 0.18), width=0.09, height=0.11)

    # 2F Ornate Railing (opening at Y in [-5.55, -4.45] for stair top landing)
    add_ornate_railing_span(timber, timber_light, bal2_x1, -4.45, bal2_y1, z2, rail_h=1.04)
    for yp in (-4.45, -3.45, -1.15, 1.15, 3.45, 4.62):
        timber.add_box_minmax(bal2_x1 - 0.11, bal2_x1 + 0.03, yp - 0.07, yp + 0.07, z2, z2 + 1.12)
        brass.add_box_minmax(bal2_x1 - 0.10, bal2_x1 + 0.02, yp - 0.06, yp + 0.06, z2 + 1.12, z2 + 1.18)
        # Veranda support columns up to 2F pent-roof
        if yp >= -3.5:
            timber.add_box_minmax(bal2_x1 - 0.10, bal2_x1 + 0.02, yp - 0.06, yp + 0.06, z2 + 1.10, 6.72)

    # 2F End return railings
    for y_end in (bal2_y0 + 0.06, bal2_y1 - 0.06):
        timber.add_box_minmax(bal2_x0, bal2_x1, y_end - 0.05, y_end + 0.05, z2 + 0.96, z2 + 1.04)
        timber.add_box_minmax(bal2_x0, bal2_x1, y_end - 0.04, y_end + 0.04, z2 + 0.15, z2 + 0.22)
        for xb in (3.35, 3.60, 3.85, 4.10):
            timber_light.add_box_minmax(xb - 0.022, xb + 0.022, y_end - 0.03, y_end + 0.03, z2 + 0.20, z2 + 0.98)

    # --- 3F Balcony (Z = 7.14, X up to 4.04m) ---
    bal3_y0, bal3_y1 = -5.40, 5.40
    bal3_x0, bal3_x1 = FRONT_X_3, 4.04
    z3 = 7.14
    timber_light.add_box_minmax(bal3_x0, bal3_x1, bal3_y0, bal3_y1, z3 - 0.14, z3)
    timber.add_box_minmax(bal3_x1 - 0.12, bal3_x1 + 0.04, bal3_y0 - 0.06, bal3_y1 + 0.06, z3 - 0.22, z3 + 0.03)

    brace_ys_3 = [-5.25, -3.24, -1.08, 1.08, 3.24, 5.25]
    for yb in brace_ys_3:
        timber.add_box_minmax(FRONT_X_3 - 0.06, bal3_x1 + 0.05, yb - 0.08, yb + 0.08, z3 - 0.22, z3 - 0.10)
        timber.add_beam_between((FRONT_X_12 - 0.04, yb, 5.95), (bal3_x1 - 0.08, yb, z3 - 0.18), width=0.12, height=0.14)
        timber.add_box_minmax(bal3_x1 - 0.10, bal3_x1 + 0.02, yb - 0.06, yb + 0.06, z3, 10.22)

    add_ornate_railing_span(timber, timber_light, bal3_x1, bal3_y0, bal3_y1, z3, rail_h=1.02)
    for y_end in (bal3_y0 + 0.06, bal3_y1 - 0.06):
        timber.add_box_minmax(bal3_x0, bal3_x1, y_end - 0.05, y_end + 0.05, z3 + 0.94, z3 + 1.02)
        timber.add_box_minmax(bal3_x0, bal3_x1, y_end - 0.04, y_end + 0.04, z3 + 0.15, z3 + 0.22)
        for xb in (3.12, 3.38, 3.64, 3.88):
            timber_light.add_box_minmax(xb - 0.022, xb + 0.022, y_end - 0.03, y_end + 0.03, z3 + 0.20, z3 + 0.96)

    # --- Exterior Wooden Staircase (tucked tightly in X: 3.44 .. 4.30m, zero clipping!) ---
    st_x0, st_x1 = 3.44, 4.30
    st_y_bot, st_y_top = -0.85, -4.45
    st_z_bot, st_z_top = 0.34, z2
    n_steps = 15
    for i in range(n_steps):
        t0 = i / n_steps
        t1 = (i + 1) / n_steps
        ya = st_y_bot + (st_y_top - st_y_bot) * t0
        yb = st_y_bot + (st_y_top - st_y_bot) * t1
        zb = st_z_bot + (st_z_top - st_z_bot) * t1
        timber_light.add_box_minmax(st_x0, st_x1, min(ya, yb), max(ya, yb), zb - 0.07, zb)

    for xs in (st_x0 + 0.05, st_x1 - 0.05):
        timber.add_beam_between((xs, st_y_bot, st_z_bot - 0.10), (xs, st_y_top, st_z_top - 0.12), width=0.09, height=0.20)
    timber.add_beam_between((st_x1 - 0.04, st_y_bot, st_z_bot + 0.92), (st_x1 - 0.04, st_y_top, st_z_top + 0.96), width=0.08, height=0.08)
    for k in range(6):
        tk = k / 5.0
        yk = st_y_bot + (st_y_top - st_y_bot) * tk
        zk = st_z_bot + (st_z_top - st_z_bot) * tk
        timber.add_box_minmax(st_x1 - 0.08, st_x1, yk - 0.04, yk + 0.04, zk, zk + 0.96)
    for tk in (0.35, 0.72):
        yk = st_y_bot + (st_y_top - st_y_bot) * tk
        zk = st_z_bot + (st_z_top - st_z_bot) * tk
        timber.add_box_minmax(st_x1 - 0.12, st_x1 - 0.01, yk - 0.06, yk + 0.06, -1.80, zk - 0.06)

    # (Vertical shop signboards moved to dedicated build_vertical_signboards)


def add_dougong_bracket_row(
    timber: MeshCollector,
    timber_light: MeshCollector,
    x_wall: float,
    z_base: float,
    y_positions,
    proj: float = 0.48,
):
    """Add East Asian stacked dougong bracket sets (斗拱) under an eave."""
    for y in y_positions:
        # Base dou block (坐斗)
        timber.add_box_minmax(x_wall, x_wall + 0.22, y - 0.13, y + 0.13, z_base - 0.14, z_base)
        # First stepped gong arm (一跳华拱)
        timber_light.add_box_minmax(x_wall + 0.06, x_wall + proj * 0.68, y - 0.08, y + 0.08, z_base, z_base + 0.11)
        # Lateral cross-arm (泥道拱)
        timber.add_box_minmax(x_wall + 0.10, x_wall + 0.24, y - 0.28, y + 0.28, z_base + 0.02, z_base + 0.12)
        # Upper stepped ang/gong arm supporting eave purlin (二跳出挑)
        timber_light.add_box_minmax(x_wall + 0.14, x_wall + proj, y - 0.07, y + 0.07, z_base + 0.11, z_base + 0.22)


def build_curved_multi_eave_roofs(
    tile: MeshCollector,
    tile_weathered: MeshCollector,
    tile_ridge: MeshCollector,
    timber: MeshCollector,
    timber_light: MeshCollector,
    brass: MeshCollector,
    bronze: MeshCollector,
):
    """
    Three-tier East Asian slate blue-grey (#33414D) upturned roofs:
      1) 3F Main hip-and-gable roof (Z = 10.22 .. 14.0m, front eave X <= +4.80m)
      2) 2F Veranda pent-roof / eave skirt (腰檐, front eave X <= +4.78m)
      3) 1F Lower tea-house eave canopy (X <= +4.42m)
    Each features pronounced flying-eave corner curvature, standing tubular tile ribs (筒瓦楞线),
    eave drip caps (瓦当), and under-eave dougong brackets + dense rafter sequences.
    """
    # ---- 1) 3F Main Upturned Roof ----
    nu, nv = 8, 13
    ridge_x = -0.45
    ridge_z = 13.52
    half_y = 6.38
    thick = 0.15

    for side in (1.0, -1.0):
        # Front eave strictly <= 4.78m!
        eave_x = 4.76 if side > 0 else -5.15
        eave_z = 10.22
        grid_top = []
        grid_bot = []
        for i in range(nu):
            u = i / (nu - 1)
            row_t, row_b = [], []
            for j in range(nv):
                v = -1.0 + 2.0 * (j / (nv - 1))
                x = ridge_x + (eave_x - ridge_x) * u
                # Pronounced East Asian crescent flying-eave swoop & dramatic corner upturn (duo_key / overhead_01)
                base_z = ridge_z + (eave_z - ridge_z) * (u ** 0.75)
                eave_flare = 0.44 * (u ** 3.0)
                corner_kick = 1.18 * (u ** 2.0) * (abs(v) ** 2.15)
                z = base_z + eave_flare + corner_kick
                y = v * (half_y + 0.48 * (u ** 2.1))
                row_t.append(Vector((x, y, z)))
                row_b.append(Vector((x, y, z - thick)))
            grid_top.append(row_t)
            grid_bot.append(row_b)
        tile.add_prism_grid_shell(grid_top, grid_bot)

        # Tubular ceramic tile ribs (筒瓦楞线) along every column + drip-edge end tiles (瓦当)
        for j in range(nv):
            if j == 0 or j == nv - 1:
                for i in range(nu - 1):
                    p0 = grid_top[i][j] + Vector((0, 0, 0.105))
                    p1 = grid_top[i + 1][j] + Vector((0, 0, 0.105))
                    tile_ridge.add_beam_between(p0, p1, width=0.18, height=0.16)
            elif side > 0:
                for i in range(nu - 1):
                    p0 = grid_top[i][j] + Vector((0, 0, 0.045))
                    p1 = grid_top[i + 1][j] + Vector((0, 0, 0.045))
                    rib_col = tile_weathered if (j % 3 == 0) else tile
                    rib_col.add_beam_between(p0, p1, width=0.075, height=0.065)
            elif j % 2 == 0:
                # Lean 2-segment smooth rib on back (-X) slope
                rib_col = tile_weathered if (j % 3 == 0) else tile
                for ia, ib in ((0, nu // 2), (nu // 2, nu - 1)):
                    rib_col.add_beam_between(
                        grid_top[ia][j] + Vector((0, 0, 0.045)),
                        grid_top[ib][j] + Vector((0, 0, 0.045)),
                        width=0.075, height=0.065,
                    )
            # Decorative eave tile cap (瓦当) at the front drip edge
            if side > 0:
                pe = grid_top[-1][j]
                tile_ridge.add_box((pe.x - 0.02, pe.y, pe.z - 0.03), (0.06, 0.14, 0.12))

        # Exposed timber rafter sequence (椽子序列) & eave purlin under overhang
        rafter_step = 1 if side > 0 else 2
        for j in range(0, nv, rafter_step):
            p_in = grid_bot[3][j] - Vector((0, 0, 0.04))
            p_out = grid_bot[-1][j] - Vector((side * 0.18, 0, 0.05))
            timber.add_beam_between(p_in, p_out, width=0.085, height=0.105)

        if side > 0:
            # Horizontal eave purlin (挑檐桁) running along Y under the rafters
            for j in range(nv - 1):
                p0 = grid_bot[-2][j] - Vector((0, 0, 0.14))
                p1 = grid_bot[-2][j + 1] - Vector((0, 0, 0.14))
                timber_light.add_beam_between(p0, p1, width=0.12, height=0.12)

    # Dougong bracket row under 3F front eave
    add_dougong_bracket_row(
        timber, timber_light,
        x_wall=FRONT_X_3 + 0.10, z_base=10.18,
        y_positions=[-5.20, -3.24, -1.08, 1.08, 3.24, 5.20],
        proj=0.68,
    )

    # Main ridge beam (正脊) + sculpted East Asian Chiwen ridge beasts (正脊吻兽) & central pearl
    tile_ridge.add_box_minmax(ridge_x - 0.22, ridge_x + 0.22, -half_y + 0.28, half_y - 0.28, ridge_z - 0.06, ridge_z + 0.26)
    # Central ridge ornament (火焰宝珠 silhouette)
    tile_ridge.add_box((ridge_x, 0.0, ridge_z + 0.34), (0.26, 0.36, 0.20))
    brass.add_uv_sphere((ridge_x, 0.0, ridge_z + 0.50), (0.10, 0.10, 0.13), segments=7, ring_count=4)

    for ys in (-1.0, 1.0):
        yf = ys * (half_y - 0.32)
        # Chiwen base jaw gripping main ridge
        tile_ridge.add_box((ridge_x, yf, ridge_z + 0.22), (0.34, 0.44, 0.30))
        # Sweeping upright dragon-fish tail curving inward toward ridge center
        tile_ridge.add_box((ridge_x, yf - ys * 0.10, ridge_z + 0.48), (0.28, 0.34, 0.32))
        tile_ridge.add_box((ridge_x, yf - ys * 0.22, ridge_z + 0.70), (0.22, 0.26, 0.24))
        # Outer serrated dorsal fin & horn curling outward/upward
        tile_ridge.add_box((ridge_x, yf + ys * 0.16, ridge_z + 0.44), (0.20, 0.22, 0.26))
        tile_ridge.add_box((ridge_x, yf + ys * 0.22, ridge_z + 0.62), (0.14, 0.16, 0.16))
        # Brass sword-hilt pin (吻兽剑把) on top of chiwen
        brass.add_box((ridge_x, yf - ys * 0.14, ridge_z + 0.84), (0.08, 0.09, 0.14))

    # Swept upturned flying-eave corner crest ornaments (翘角卷尾脊饰 + 暗铜风铎铃铛 + 垂脊仙人小兽)
    bell_profile = [
        (0.048, -0.105),  # flared bronze bell mouth
        (0.038, -0.055),  # tapered waist
        (0.026, -0.012),  # shoulder
        (0.016,  0.005),  # crown cap
    ]
    def add_corner_ridge_beasts(x_eave, y_eave, z_eave, dir_x_in, dir_y_in, scale=1.0, with_bell=False):
        p_tip = Vector((x_eave, y_eave, z_eave))
        d_in = Vector((dir_x_in, dir_y_in, -0.36)).normalized()
        # Stepped sweeping upward horn crest (翘角卷尾脊饰)
        tile_ridge.add_box(p_tip + Vector((0, 0, 0.12 * scale)), (0.16 * scale, 0.16 * scale, 0.22 * scale))
        tile_ridge.add_box(
            p_tip + Vector((-dir_x_in * 0.06 * scale, -dir_y_in * 0.09 * scale, 0.28 * scale)),
            (0.11 * scale, 0.13 * scale, 0.20 * scale),
        )
        # Sculpted dark-bronze finial end-cap & curling spire tip (暗铜脊饰端头)
        bronze.add_box(
            p_tip + Vector((-dir_x_in * 0.07 * scale, -dir_y_in * 0.10 * scale, 0.38 * scale)),
            (0.095 * scale, 0.105 * scale, 0.09 * scale),
        )
        brass.add_box(
            p_tip + Vector((-dir_x_in * 0.08 * scale, -dir_y_in * 0.11 * scale, 0.47 * scale)),
            (0.055 * scale, 0.055 * scale, 0.12 * scale),
        )
        # Hanging dark-bronze eave wind-bell (檐角暗铜风铎铃铛 + 风舌)
        if with_bell:
            bx = x_eave - dir_x_in * 0.02 * scale
            by = y_eave - dir_y_in * 0.02 * scale
            bz_hook = z_eave - 0.10 * scale
            # Slim hanging wire
            bronze.add_cylinder((bx, by, bz_hook - 0.045 * scale), radius=0.007 * scale, depth=0.09 * scale, segments=5)
            # Flared dark-bronze wind-bell body
            scaled_bell = [(r * scale, z * scale) for r, z in bell_profile]
            bronze.add_revolved_solid((bx, by, bz_hook - 0.09 * scale), scaled_bell, segments=6, smooth=True)
            # Suspended wind-catcher clapper plaque (风铎铜舌)
            bronze.add_box((bx, by, bz_hook - 0.255 * scale), (0.010 * scale, 0.044 * scale, 0.11 * scale))
            brass.add_box((bx, by, bz_hook - 0.195 * scale), (0.018 * scale, 0.018 * scale, 0.025 * scale))

        # 3 ascending small roof beasts (走兽) stepping inward along the upturned hip ridge
        for k in range(1, 4):
            pk = p_tip + d_in * (0.28 * k * scale) + Vector((0, 0, 0.15 * scale + 0.03 * k * scale))
            sz = (0.12 - 0.012 * k) * scale
            tile_ridge.add_box(pk, (sz, sz * 1.15, sz * 1.45))

    # 3F upturned corners with dark-bronze wind-bells & finial caps (X <= 4.81m)
    for ys in (-1.0, 1.0):
        add_corner_ridge_beasts(4.66, ys * 6.76, 11.80, -0.82, -ys * 0.45, scale=1.0, with_bell=True)
        add_corner_ridge_beasts(-5.05, ys * 6.76, 11.80, 0.82, -ys * 0.45, scale=0.95, with_bell=True)
    # 2F front (+X) upturned veranda eave corners with smaller wind-bells
    for ys in (-1.0, 1.0):
        add_corner_ridge_beasts(4.66, ys * 6.26, 7.52, -0.85, -ys * 0.35, scale=0.86, with_bell=True)
    # 1F Karahafu upturned wing tips
    for ys in (-1.0, 1.0):
        add_corner_ridge_beasts(4.40, 1.95 + ys * 1.40, 3.24, -0.85, -ys * 0.35, scale=0.58, with_bell=False)

    # ---- 2) 2F Veranda Pent-Roof / Eave Skirt (腰檐, front eave X <= +4.78m) ----
    p_nu, p_nv = 6, 13
    grid_top, grid_bot = [], []
    for i in range(p_nu):
        u = i / (p_nu - 1)
        rt, rb = [], []
        for j in range(p_nv):
            v = -1.0 + 2.0 * (j / (p_nv - 1))
            x = (FRONT_X_3 + 0.04) + (4.76 - (FRONT_X_3 + 0.04)) * u
            base_z = 7.26 - 0.72 * (u ** 0.82) + 0.30 * (u ** 2.6)
            corner_kick = 0.72 * (u ** 1.95) * (abs(v) ** 2.15)
            z = base_z + corner_kick
            y = v * (6.10 + 0.24 * (u ** 2.0))
            rt.append(Vector((x, y, z)))
            rb.append(Vector((x, y, z - 0.12)))
        grid_top.append(rt)
        grid_bot.append(rb)
    tile.add_prism_grid_shell(grid_top, grid_bot)

    # 2F tubular tile ribs, hip ridges, and dense rafters (lean 2-span curved ribs)
    for j in range(p_nv):
        if j == 0 or j == p_nv - 1:
            for i in range(p_nu - 1):
                p0 = grid_top[i][j] + Vector((0, 0, 0.08))
                p1 = grid_top[i + 1][j] + Vector((0, 0, 0.08))
                tile_ridge.add_beam_between(p0, p1, width=0.14, height=0.12)
        else:
            rib_col = tile_weathered if (j % 3 == 1) else tile
            for ia, ib in ((0, p_nu // 2), (p_nu // 2, p_nu - 1)):
                rib_col.add_beam_between(
                    grid_top[ia][j] + Vector((0, 0, 0.04)),
                    grid_top[ib][j] + Vector((0, 0, 0.04)),
                    width=0.07, height=0.06,
                )
        # Under-eave rafter
        timber.add_beam_between(grid_bot[0][j] - Vector((0, 0, 0.03)), grid_bot[-1][j] - Vector((0.14, 0, 0.04)), width=0.08, height=0.095)

    # Dougong brackets under 2F veranda eave
    add_dougong_bracket_row(
        timber, timber_light,
        x_wall=FRONT_X_12 + 0.10, z_base=6.88,
        y_positions=[-5.50, -3.45, -1.15, 1.15, 3.45, 5.50],
        proj=0.62,
    )

    # ---- 3) 1F Curved Karahafu (唐破風 bowed entrance canopy, Kodakara-yu / Kagiya style, X <= +4.48m) ----
    # Central bowed ogee arch over doorway (Y in [0.55, 3.35], center Y = 1.95)
    k_nu, k_nv = 4, 11
    k_top, k_bot = [], []
    for i in range(k_nu):
        u = i / (k_nu - 1)  # 0 at wall, 1 at front eave
        rt, rb = [], []
        for j in range(k_nv):
            v = -1.0 + 2.0 * (j / (k_nv - 1))  # -1 .. +1 across doorway
            av = abs(v)
            # Classic Karahafu undulating bow: tall rounded central crown curving smoothly into upturned wings
            bow_h = 0.62 * (math.cos(av * math.pi * 0.5) ** 1.45) + 0.14 * (av ** 2.6)
            x = (FRONT_X_12 + 0.02) + (4.44 - (FRONT_X_12 + 0.02)) * u
            z = 3.24 + bow_h - 0.16 * u
            y = 1.95 + v * 1.42
            rt.append(Vector((x, y, z)))
            rb.append(Vector((x, y, z - 0.10)))
        k_top.append(rt)
        k_bot.append(rb)
    tile.add_prism_grid_shell(k_top, k_bot)

    # Dark tile ribs along the Karahafu slope + bowed walnut bargeboard (破風板) along front arch
    for j in range(k_nv):
        if j % 2 == 0:
            for i in range(k_nu - 1):
                tile_ridge.add_beam_between(k_top[i][j] + Vector((0, 0, 0.035)), k_top[i + 1][j] + Vector((0, 0, 0.035)), width=0.065, height=0.05)
        if j < k_nv - 1:
            # Front bowed gable bargeboard (唐破風破風板) + warm gilded trim edge for cam1 readability
            timber.add_beam_between(k_bot[-1][j] - Vector((0.02, 0, 0.04)), k_bot[-1][j + 1] - Vector((0.02, 0, 0.04)), width=0.09, height=0.11)
            brass.add_beam_between(k_bot[-1][j] + Vector((0.025, 0, -0.085)), k_bot[-1][j + 1] + Vector((0.025, 0, -0.085)), width=0.032, height=0.032)
            # Dark tile front verge cap
            tile_ridge.add_beam_between(k_top[-1][j] + Vector((0.01, 0, 0.04)), k_top[-1][j + 1] + Vector((0.01, 0, 0.04)), width=0.08, height=0.07)

    # Karahafu central ridge beam (棟) + gilded crest ornament (鬼板/金箔脊饰) & carved walnut gegyo pendant (懸魚)
    apex_wall = k_top[0][k_nv // 2]
    apex_front = k_top[-1][k_nv // 2]
    tile_ridge.add_beam_between(apex_wall + Vector((0, 0, 0.06)), apex_front + Vector((0.02, 0, 0.06)), width=0.14, height=0.14)
    # Gilded ridge crest medallion (金箔鬼板脊饰)
    brass.add_box((apex_front.x + 0.02, 1.95, apex_front.z + 0.16), (0.07, 0.24, 0.22))
    brass.add_box((apex_front.x + 0.03, 1.95, apex_front.z + 0.30), (0.05, 0.12, 0.12))
    # Carved walnut gegyo pendant (懸魚) tucked beneath front Karahafu apex
    timber.add_box((apex_front.x - 0.06, 1.95, apex_front.z - 0.24), (0.06, 0.18, 0.26))
    brass.add_box((apex_front.x - 0.04, 1.95, apex_front.z - 0.24), (0.03, 0.08, 0.10))
    # Two walnut knee-braces supporting the Karahafu wings
    for yk in (0.72, 3.18):
        timber.add_beam_between((FRONT_X_12 + 0.06, yk, 2.55), (4.24, yk, 3.14), width=0.09, height=0.10)


def build_hanging_lanterns(
    lantern_amber: MeshCollector,
    lantern_red: MeshCollector,
    lacquer: MeshCollector,
    iron: MeshCollector,
    brass: MeshCollector,
    vermilion: MeshCollector,
):
    """
    Round 11: Handcrafted Taisho/East Asian paper lanterns under 3F, 2F, and 1F eaves.
    Each lantern features:
      - Stepped deep-lacquered wood top & bottom caps (深漆木上下盖帽)
      - 3 delicate horizontal bamboo rib hoops (横向竹骨箍环) breaking up flat glow
      - Smooth glowing oval paper body + brass knot bead & flared vermilion silk tassel
    """
    def add_lantern(x, y, z_hook, is_red=False, drop=0.36, rx=0.18, rz=0.24):
        # Hanging cord + top brass bail loop
        iron.add_cylinder((x, y, z_hook - drop * 0.5), radius=0.011, depth=drop, segments=6)
        cz = z_hook - drop - rz
        brass.add_torus_ring((x, y, cz + rz * 1.06), major_r=0.028, minor_r=0.007, maj_seg=6, min_seg=3, rot_euler=(math.pi * 0.5, 0.0, 0.0))

        # Stepped deep-lacquered wood top & bottom caps (深漆木上下盖帽)
        lacquer.add_cylinder((x, y, cz + rz * 0.90), radius=rx * 0.64, depth=0.048, segments=8)
        lacquer.add_cylinder((x, y, cz + rz * 1.00), radius=rx * 0.42, depth=0.032, segments=8)
        lacquer.add_cylinder((x, y, cz - rz * 0.90), radius=rx * 0.58, depth=0.048, segments=8)
        lacquer.add_cylinder((x, y, cz - rz * 1.00), radius=rx * 0.36, depth=0.028, segments=8)

        # 3 delicate horizontal bamboo rib hoops wrapping the paper belly (横向竹骨箍环)
        for z_frac in (-0.48, 0.0, 0.48):
            r_hoop = rx * math.sqrt(max(0.1, 1.0 - z_frac * z_frac)) + 0.006
            lacquer.add_torus_ring((x, y, cz + rz * z_frac), major_r=r_hoop, minor_r=0.0075, maj_seg=8, min_seg=3, smooth=True)

        # Brass collar, decorative gold knot bead & flared vermilion silk tassel (底部流苏)
        brass.add_cylinder((x, y, cz - rz * 1.09), radius=0.036, depth=0.045, segments=6)
        brass.add_uv_sphere((x, y, cz - rz * 1.24), (0.028, 0.028, 0.028), segments=6, ring_count=3)
        vermilion.add_revolved_solid(
            (x, y, cz - rz * 1.28),
            [(0.040, -0.26), (0.028, -0.11), (0.015, 0.0)],
            segments=6, smooth=True,
        )

        # Smooth glowing oval paper lantern body
        target = lantern_red if is_red else lantern_amber
        target.add_uv_sphere((x, y, cz), (rx, rx, rz), segments=8, ring_count=5, smooth=True)

    # 3F Upper eave lantern row (slender elongated golden ovals matching duo_key.png, X = 4.46m)
    y_row_3 = [-5.2, -3.5, -1.8, 0.0, 1.8, 3.5, 5.2]
    for idx, yl in enumerate(y_row_3):
        lift = 0.78 * ((abs(yl) / 6.38) ** 2.15)
        add_lantern(4.46, yl, 10.40 + lift, is_red=(idx in (0, 6)), drop=0.36, rx=0.165, rz=0.285)

    # 2F Mid veranda eave lantern row (slender elongated ovals, X = 4.52m)
    y_row_2 = [-5.0, -3.4, -1.7, 0.0, 1.7, 3.4, 5.0]
    for idx, yl in enumerate(y_row_2):
        lift = 0.48 * ((abs(yl) / 6.10) ** 2.15)
        add_lantern(4.52, yl, 6.72 + lift, is_red=(idx in (1, 5)), drop=0.34, rx=0.160, rz=0.275)

    # 1F Entrance canopy lanterns (X = 4.18m)
    for idx, yl in enumerate((0.2, 1.95, 3.7)):
        lift = 0.14 if idx in (0, 2) else 0.0
        add_lantern(4.18, yl, 3.30 + lift, is_red=(idx == 1), drop=0.26, rx=0.145, rz=0.245)



def build_vertical_signboards(
    timber: MeshCollector,
    brass: MeshCollector,
    iron: MeshCollector,
):
    """
    3 hanging traditional walnut & gold-trimmed vertical shop signboards (竖式商铺木招牌)
    on the +X alley-facing facade (all strictly inside X <= +4.55m):
      - 2F North-East grand tea-house plaque (4 gold glyph blocks)
      - 2F South-East inn plaque above stairs (3 gold glyph blocks)
      - 1F Entrance canopy street plaque (3 gold glyph blocks)
    """
    def add_signboard(x_center, y_center, z_bot, z_top, width_y, n_glyphs, bracket_x_wall):
        board_t = 0.09
        frame_w = 0.045
        # Deep walnut main plank
        timber.add_box_minmax(
            x_center - board_t * 0.5, x_center + board_t * 0.5,
            y_center - width_y * 0.5, y_center + width_y * 0.5,
            z_bot, z_top,
        )
        # Carved top & bottom walnut header/footer caps
        timber.add_box_minmax(
            x_center - board_t * 0.7, x_center + board_t * 0.7,
            y_center - width_y * 0.58, y_center + width_y * 0.58,
            z_top - 0.07, z_top + 0.05,
        )
        timber.add_box_minmax(
            x_center - board_t * 0.7, x_center + board_t * 0.7,
            y_center - width_y * 0.58, y_center + width_y * 0.58,
            z_bot - 0.05, z_bot + 0.07,
        )
        # Gold/brass inset border rails on both +X and -X faces
        for sx in (-1.0, 1.0):
            xf = x_center + sx * (board_t * 0.5 + 0.014)
            brass.add_box_minmax(xf - 0.01, xf + 0.01, y_center - width_y * 0.46, y_center + width_y * 0.46, z_top - 0.11, z_top - 0.07)
            brass.add_box_minmax(xf - 0.01, xf + 0.01, y_center - width_y * 0.46, y_center + width_y * 0.46, z_bot + 0.07, z_bot + 0.11)
            brass.add_box_minmax(xf - 0.01, xf + 0.01, y_center - width_y * 0.46, y_center - width_y * 0.46 + frame_w * 0.6, z_bot + 0.08, z_top - 0.08)
            brass.add_box_minmax(xf - 0.01, xf + 0.01, y_center + width_y * 0.46 - frame_w * 0.6, y_center + width_y * 0.46, z_bot + 0.08, z_top - 0.08)

            # Raised gold-lacquer calligraphy glyph reliefs (金漆字块凸起)
            inner_h = (z_top - z_bot) - 0.34
            step_z = inner_h / max(1, n_glyphs)
            for g in range(n_glyphs):
                zg = (z_top - 0.17) - (g + 0.5) * step_z
                gw = width_y * 0.50
                gh = min(step_z * 0.62, width_y * 0.58)
                # Stylized multi-stroke East Asian character silhouette (top bar, vertical stem, lower cross)
                brass.add_box((xf, y_center, zg + gh * 0.30), (0.022, gw, 0.032))
                brass.add_box((xf, y_center, zg), (0.022, 0.035, gh * 0.88))
                brass.add_box((xf, y_center, zg - gh * 0.06), (0.022, gw * 0.78, 0.028))
                brass.add_box((xf, y_center, zg - gh * 0.34), (0.022, gw * 0.92, 0.030))

        # Wrought-iron hanging bracket arm & twin suspension hooks
        iron.add_box_minmax(bracket_x_wall, x_center + 0.12, y_center - 0.03, y_center + 0.03, z_top + 0.18, z_top + 0.24)
        iron.add_beam_between((bracket_x_wall, y_center, z_top - 0.16), (x_center + 0.04, y_center, z_top + 0.20), width=0.04, height=0.045)
        for dy in (-width_y * 0.32, width_y * 0.32):
            iron.add_cylinder((x_center, y_center + dy, z_top + 0.11), radius=0.014, depth=0.16, segments=6)

    # 1) 2F North-East tall tea-house plaque
    add_signboard(x_center=4.42, y_center=4.15, z_bot=4.45, z_top=6.25, width_y=0.46, n_glyphs=4, bracket_x_wall=4.00)
    # 2) 2F South-East inn plaque near stairs
    add_signboard(x_center=4.42, y_center=-3.85, z_bot=4.68, z_top=6.18, width_y=0.42, n_glyphs=3, bracket_x_wall=4.00)
    # 3) 1F Ground street-level canopy plaque
    add_signboard(x_center=4.02, y_center=0.95, z_bot=1.82, z_top=2.92, width_y=0.38, n_glyphs=3, bracket_x_wall=3.20)


def build_copper_downspouts_and_rain_chains(
    copper: MeshCollector,
    bronze: MeshCollector,
    iron: MeshCollector,
    stone: MeshCollector,
    dark_stone: MeshCollector,
):
    """
    Oxidized verdigris copper downspouts (落水管) on building corners +
    wabi-sabi copper rain chains (雨链 / kusari-doi) hanging from front +X flying-eave corners.
    """
    # 1) Corner vertical oxidized copper downspouts (front-south & rear-north/south corners)
    downspout_specs = [
        (FRONT_X_12 + 0.16, -5.82, 0.25, 6.85),   # Front-South corner (below 2F eave)
        (BACK_X_12 - 0.08, -5.82, 0.25, 10.20),   # Rear-South full-height downspout
        (BACK_X_12 - 0.08, 5.82, 0.25, 10.20),    # Rear-North full-height downspout
    ]
    for dx, dy, z0, z1 in downspout_specs:
        # Main vertical copper pipe
        copper.add_cylinder((dx, dy, 0.5 * (z0 + z1)), radius=0.062, depth=(z1 - z0), segments=8)
        # Top collector hopper box (集水斗)
        copper.add_tapered_cup((dx, dy, z1 + 0.10), r_bot=0.08, r_top=0.17, depth=0.26, segments=6)
        # Bottom angled splash elbow
        copper.add_box((dx + (0.08 if dx > 0 else -0.08), dy, z0 + 0.04), (0.20, 0.12, 0.11))
        # Wrought-iron mounting straps along pipe
        z_strap = z0 + 1.2
        while z_strap < z1 - 0.5:
            iron.add_cylinder((dx, dy, z_strap), radius=0.075, depth=0.055, segments=8)
            z_strap += 2.1

    # 2) Front +X refined lotus/tulip hammered oxidized copper rain chains (莲花/郁金香型铜雨链)
    # Continuous linked slender bronze/copper rings + carved stone catch basin grounded to Z = -0.60m
    tulip_profile = [
        (0.016, -0.058),  # slim bottom drain spout
        (0.036, -0.032),  # rounded lower tulip belly
        (0.048,  0.004),  # full mid-belly curve
        (0.046,  0.036),  # subtle waist constriction
        (0.056,  0.056),  # flared lotus/tulip rolled rim
    ]
    basin_profile = [
        (0.145, 0.00),
        (0.205, 0.08),
        (0.225, 0.19),
        (0.210, 0.28),
        (0.222, 0.31),  # carved stone bowl lip
    ]
    for ys in (-1.0, 1.0):
        rx = 4.54
        ry = ys * 5.92
        z_top = 6.82
        z_bot = 0.42
        # Top eave bronze mounting hook
        bronze.add_cylinder((rx, ry, z_top - 0.04), radius=0.018, depth=0.12, segments=7)

        n_cups = 16
        step_z = (z_top - z_bot - 0.24) / (n_cups - 1)
        for k in range(n_cups):
            zk = z_bot + 0.12 + step_z * k
            # Smooth revolved tulip/lotus hammered oxidized copper cup
            copper.add_revolved_solid((rx, ry, zk), tulip_profile, segments=8, smooth=True)
            # Subtle bronze rolled rim accent wire
            bronze.add_torus_ring((rx, ry, zk + 0.052), major_r=0.054, minor_r=0.005, maj_seg=8, min_seg=3, smooth=True)

            # Continuous interlinked slender copper/bronze chain rings connecting cup k to cup k+1
            if k < n_cups - 1:
                z_span_start = zk + 0.050
                z_span_end = zk + step_z - 0.050
                # 2 continuous overlapping tall rings bridging the full gap cleanly
                for r_idx in range(2):
                    t = (r_idx + 0.5) / 2.0
                    z_r = z_span_start + (z_span_end - z_span_start) * t
                    yaw = 0.0 if ((k + r_idx) % 2 == 0) else (math.pi * 0.5)
                    bronze.add_torus_ring(
                        (rx, ry, z_r), major_r=0.044, minor_r=0.0065,
                        maj_seg=7, min_seg=3, rot_euler=(math.pi * 0.5, 0.0, yaw), smooth=True,
                    )

        # Bottom chain anchor links dipping directly into the stone basin
        for r_idx in range(2):
            z_r = z_bot - 0.02 - r_idx * 0.072
            yaw = 0.0 if (r_idx % 2 == 0) else (math.pi * 0.5)
            bronze.add_torus_ring(
                (rx, ry, z_r), major_r=0.036, minor_r=0.0065,
                maj_seg=7, min_seg=3, rot_euler=(math.pi * 0.5, 0.0, yaw), smooth=True,
            )

        # Carved ashlar stone catch basin (接水石钵) with grounded pedestal down to Z = -0.60m
        stone.add_revolved_solid((rx, ry, 0.0), basin_profile, segments=12, smooth=True)
        # Dark wet stone interior recessed basin disc
        dark_stone.add_cylinder((rx, ry, 0.25), radius=0.165, depth=0.05, segments=12)
        # Grounded stone pedestal base extending down to Z = -0.60m (no floating on sloped alley!)
        dark_stone.add_cylinder((rx, ry, -0.90), radius=0.155, depth=1.80, segments=10)



def build_porch_lived_in_props(
    timber: MeshCollector,
    timber_light: MeshCollector,
    plaster: MeshCollector,
    brass: MeshCollector,
    iron: MeshCollector,
    vermilion: MeshCollector,
    terracotta: MeshCollector,
    foliage: MeshCollector,
):
    """
    Round 5: HK/Chongqing old-street lived-in porch props (strictly within X <= +4.40m)
    & 2F balcony corner terracotta potted plants.
    """
    # --- 1) Small Walnut Square Stool (胡桃木方凳) at (X=3.96, Y=0.38, Z=0.0) ---
    sx, sy = 3.96, 0.38
    stool_h = 0.46
    # Seat top
    timber_light.add_box_minmax(sx - 0.19, sx + 0.19, sy - 0.19, sy + 0.19, stool_h - 0.045, stool_h)
    # 4 legs + stretchers
    for dx in (-0.14, 0.14):
        for dy in (-0.14, 0.14):
            timber.add_box_minmax(sx + dx - 0.024, sx + dx + 0.024, sy + dy - 0.024, sy + dy + 0.024, 0.0, stool_h - 0.04)
    timber.add_box_minmax(sx - 0.14, sx + 0.14, sy - 0.15, sy - 0.12, 0.14, 0.18)
    timber.add_box_minmax(sx - 0.14, sx + 0.14, sy + 0.12, sy + 0.15, 0.14, 0.18)
    timber.add_box_minmax(sx - 0.15, sx - 0.12, sy - 0.14, sy + 0.14, 0.14, 0.18)
    timber.add_box_minmax(sx + 0.12, sx + 0.15, sy - 0.14, sy + 0.14, 0.14, 0.18)

    # --- 2) Bamboo / Dark-Wood Umbrella Barrel (雨伞桶 + 折叠油纸伞) at (X=3.90, Y=1.18, Z=0.0) ---
    ux, uy = 3.90, 1.18
    timber_light.add_tapered_cup((ux, uy, 0.28), r_bot=0.14, r_top=0.165, depth=0.56, segments=8)
    # Iron/brass barrel hoops
    iron.add_cylinder((ux, uy, 0.14), radius=0.152, depth=0.035, segments=8)
    brass.add_cylinder((ux, uy, 0.44), radius=0.168, depth=0.035, segments=8)
    # 2 folded umbrellas leaning inside barrel
    timber.add_beam_between((ux - 0.03, uy - 0.03, 0.20), (ux + 0.06, uy + 0.08, 0.84), width=0.028, height=0.028)
    vermilion.add_beam_between((ux - 0.02, uy - 0.02, 0.34), (ux + 0.04, uy + 0.05, 0.72), width=0.065, height=0.065)
    timber.add_beam_between((ux + 0.04, uy + 0.02, 0.20), (ux - 0.06, uy - 0.07, 0.80), width=0.026, height=0.026)
    plaster.add_beam_between((ux + 0.03, uy + 0.01, 0.34), (ux - 0.04, uy - 0.05, 0.68), width=0.060, height=0.060)

    # --- 3) Two Stacked Vintage Wooden Cargo Crates (叠放旧木货箱) at (X=3.98, Y=3.65, Z=0.0) ---
    def add_crate(cx, cy, z_bot, sx_c, sy_c, sz_c, yaw=0.0):
        # Inner slatted box
        timber_light.add_box((cx, cy, z_bot + sz_c * 0.5), (sx_c - 0.04, sy_c - 0.04, sz_c - 0.04), rot_euler=(0.0, 0.0, yaw))
        # Outer dark frame rails (top/bottom bands + corner battens)
        timber.add_box((cx, cy, z_bot + 0.04), (sx_c, sy_c, 0.08), rot_euler=(0.0, 0.0, yaw))
        timber.add_box((cx, cy, z_bot + sz_c - 0.04), (sx_c, sy_c, 0.08), rot_euler=(0.0, 0.0, yaw))
        # Diagonal reinforcement slat on +X face (approximate for slight yaw)
        cos_y, sin_y = math.cos(yaw), math.sin(yaw)
        face_dx = (sx_c * 0.5 - 0.01)
        p_a = (cx + face_dx * cos_y - (-sy_c * 0.38) * sin_y, cy + face_dx * sin_y + (-sy_c * 0.38) * cos_y, z_bot + 0.08)
        p_b = (cx + face_dx * cos_y - (sy_c * 0.38) * sin_y, cy + face_dx * sin_y + (sy_c * 0.38) * cos_y, z_bot + sz_c - 0.08)
        timber.add_beam_between(p_a, p_b, width=0.045, height=0.055)
        # Iron corner clasp accents
        iron.add_box((cx, cy, z_bot + sz_c - 0.04), (sx_c + 0.015, sy_c + 0.015, 0.03), rot_euler=(0.0, 0.0, yaw))

    add_crate(3.98, 3.68, 0.0, 0.62, 0.72, 0.48, yaw=0.03)
    add_crate(3.94, 3.64, 0.48, 0.48, 0.54, 0.40, yaw=-0.24)

    # --- 4) Leaning Wood-Framed Menu Board (倚墙木框水牌菜单) at (X=3.54, Y=2.30, Z=0.42..1.52) ---
    mx, my, mz = 3.54, 2.30, 0.96
    tilt_y = -0.14  # leans gently back toward the wall (-X)
    mw, mh = 0.58, 1.06
    # Outer walnut frame
    timber.add_box((mx, my, mz), (0.06, mw + 0.08, mh + 0.08), rot_euler=(0.0, tilt_y, 0.0))
    # Warm ivory menu face cleanly proud on +X side (>=0.012m clearance from walnut frame)
    plaster.add_box((mx + 0.036, my, mz), (0.020, mw - 0.04, mh - 0.06), rot_euler=(0.0, tilt_y, 0.0))
    # Vermilion header title bar + dark ink text-row relief blocks (>=0.014m proud of ivory face)
    vermilion.add_box((mx + 0.054, my, mz + 0.34), (0.016, mw - 0.14, 0.10), rot_euler=(0.0, tilt_y, 0.0))
    for row_idx in range(5):
        rz_off = 0.16 - row_idx * 0.145
        row_w = (mw - 0.18) * (0.92 if row_idx % 2 == 0 else 0.76)
        # Offset slightly in X along the tilt slope so it sits cleanly on the ivory face
        rx_off = 0.056 - rz_off * math.sin(tilt_y)
        timber.add_box((mx + rx_off, my, mz + rz_off), (0.014, row_w, 0.042), rot_euler=(0.0, tilt_y, 0.0))
    # Short rear support foot
    timber.add_box((mx + 0.14, my - 0.24, 0.46), (0.18, 0.04, 0.08))
    timber.add_box((mx + 0.14, my + 0.24, 0.46), (0.18, 0.04, 0.08))

    # --- 5) Two 2F Balcony Corner Terracotta Potted Plants (二楼木栏杆角位红陶绿植) ---
    def add_potted_plant(px, py, z_deck, tall_style=True):
        pot_h = 0.32 if tall_style else 0.26
        r_bot = 0.13 if tall_style else 0.16
        r_top = 0.19 if tall_style else 0.21
        # Terracotta body & flared lip
        terracotta.add_tapered_cup((px, py, z_deck + pot_h * 0.5), r_bot=r_bot, r_top=r_top, depth=pot_h, segments=8)
        terracotta.add_cylinder((px, py, z_deck + pot_h - 0.025), radius=r_top + 0.02, depth=0.055, segments=8)
        # Soil disc
        timber.add_cylinder((px, py, z_deck + pot_h - 0.03), radius=r_top - 0.02, depth=0.04, segments=8)
        # Woody stems + stylized clustered wabi-sabi foliage crowns
        if tall_style:
            timber.add_beam_between((px, py, z_deck + pot_h - 0.02), (px - 0.04, py + 0.03, z_deck + pot_h + 0.36), width=0.04, height=0.04)
            timber.add_beam_between((px, py, z_deck + pot_h + 0.10), (px + 0.10, py - 0.06, z_deck + pot_h + 0.32), width=0.03, height=0.03)
            foliage.add_uv_sphere((px - 0.04, py + 0.03, z_deck + pot_h + 0.44), (0.20, 0.20, 0.16), segments=7, ring_count=4)
            foliage.add_uv_sphere((px + 0.11, py - 0.07, z_deck + pot_h + 0.34), (0.15, 0.15, 0.12), segments=7, ring_count=4)
            foliage.add_uv_sphere((px - 0.10, py - 0.08, z_deck + pot_h + 0.26), (0.14, 0.14, 0.11), segments=7, ring_count=4)
        else:
            timber.add_beam_between((px, py, z_deck + pot_h - 0.02), (px + 0.06, py + 0.04, z_deck + pot_h + 0.26), width=0.045, height=0.045)
            foliage.add_uv_sphere((px + 0.08, py + 0.05, z_deck + pot_h + 0.32), (0.22, 0.19, 0.13), segments=7, ring_count=4)
            foliage.add_uv_sphere((px - 0.09, py - 0.04, z_deck + pot_h + 0.24), (0.16, 0.16, 0.11), segments=7, ring_count=4)

    # Placed neatly inside 2F balcony corners (X=3.86, well inside bal2_x1=4.30m)
    add_potted_plant(3.86, 4.26, 3.68, tall_style=True)
    add_potted_plant(3.86, -4.08, 3.68, tall_style=False)



def build_eave_queti_brackets(
    timber: MeshCollector,
    timber_light: MeshCollector,
):
    """
    Round 9: Delicate deep-walnut Queti (雀替木托) diagonal & stepped corner brackets
    at +X veranda and wall beam-column junctions (strictly inside X <= +4.35m).
    """
    def add_queti_pair(x_col, y_col, z_beam, span_y=0.34, drop_z=0.30, thick_x=0.075, dirs=(-1.0, 1.0)):
        for dy_sign in dirs:
            # Diagonal walnut brace (斜撑雀替)
            p0 = (x_col, y_col + dy_sign * 0.05, z_beam - drop_z)
            p1 = (x_col, y_col + dy_sign * span_y, z_beam - 0.04)
            timber.add_beam_between(p0, p1, width=thick_x, height=0.075)
            # Upper stepped carved shoulder block (雀替托木)
            timber.add_box_minmax(
                x_col - thick_x * 0.55, x_col + thick_x * 0.55,
                min(y_col + dy_sign * 0.05, y_col + dy_sign * (span_y * 0.72)),
                max(y_col + dy_sign * 0.05, y_col + dy_sign * (span_y * 0.72)),
                z_beam - 0.13, z_beam - 0.02,
            )
            # Subtle lighter cedar inner scroll accent
            timber_light.add_box_minmax(
                x_col - thick_x * 0.38, x_col + thick_x * 0.38,
                min(y_col + dy_sign * 0.06, y_col + dy_sign * (span_y * 0.42)),
                max(y_col + dy_sign * 0.06, y_col + dy_sign * (span_y * 0.42)),
                z_beam - drop_z * 0.68, z_beam - 0.12,
            )

    # 3F +X veranda columns meeting 3F eave purlin (X = 3.98m, Z = 10.18m)
    y_cols_3 = [-5.25, -3.24, -1.08, 1.08, 3.24, 5.25]
    for i, yc in enumerate(y_cols_3):
        dirs = (1.0,) if i == 0 else ((-1.0,) if i == len(y_cols_3) - 1 else (-1.0, 1.0))
        add_queti_pair(3.98, yc, 10.18, span_y=0.34, drop_z=0.30, thick_x=0.072, dirs=dirs)

    # 2F +X veranda columns meeting 2F pent-roof beam (X = 4.24m, Z = 6.68m)
    y_cols_2 = [-3.45, -1.15, 1.15, 3.45, 4.62]
    for i, yc in enumerate(y_cols_2):
        dirs = (1.0,) if i == 0 else ((-1.0,) if i == len(y_cols_2) - 1 else (-1.0, 1.0))
        add_queti_pair(4.24, yc, 6.68, span_y=0.34, drop_z=0.30, thick_x=0.075, dirs=dirs)

    # 1F +X main wall posts meeting 2F ring beam (X = 3.16m, Z = 3.52m)
    y_cols_1 = [-3.45, -1.15, 1.15, 3.45]
    for yc in y_cols_1:
        add_queti_pair(3.16, yc, 3.52, span_y=0.30, drop_z=0.26, thick_x=0.080, dirs=(-1.0, 1.0))



def build_round15_shopfront_masterwork(
    timber: MeshCollector,
    timber_light: MeshCollector,
    plaster: MeshCollector,
    brass: MeshCollector,
    iron: MeshCollector,
    vermilion: MeshCollector,
    noren_indigo: MeshCollector,
    ceramic_glaze: MeshCollector,
):
    """
    Round 15 (Edo-Tokyo Museum Kodakara-yu / Kagiya & Jiufen/Chongqing references):
      1) 5-panel split deep-indigo & vermilion fabric noren (暖簾) under the 1F Karahafu doorway
      2) Projecting gilt-framed shop signboard (招幌) on scrolled wrought-iron bracket
      3) Humanizing plinth props: wooden sake/tea casks (酒樽/茶桶) + glazed ceramic water jars (釉面陶水缸)
      4) Arkane-style cast-iron corner rainwater downspout pipe (铸铁落水管) running full height on front-north corner
    All strictly clamped inside X <= +4.55m (zero alley clipping).
    """
    # --- 1) Split Fabric Shop Curtains (暖簾 noren) hanging under Karahafu (X = 4.14m, Y in [0.95, 2.95]) ---
    nx = 4.14
    z_rod = 3.04
    # Horizontal bamboo/cedar hanging rod + wrought-iron wall mounts
    timber_light.add_cylinder((nx, 1.95, z_rod), radius=0.022, depth=2.14, segments=7, rot_euler=(math.pi * 0.5, 0.0, 0.0))
    for y_m in (0.90, 3.00):
        iron.add_beam_between((FRONT_X_12 + 0.08, y_m, z_rod), (nx + 0.02, y_m, z_rod), width=0.028, height=0.028)

    # 5 split noren panels with subtle alternating breeze sway & vermilion/ivory mon crests
    n_panels = 5
    span_y = 1.96
    gap_y = 0.04
    pw = (span_y - gap_y * (n_panels - 1)) / n_panels
    ph = 0.78
    for p in range(n_panels):
        py = (1.95 - span_y * 0.5) + pw * 0.5 + p * (pw + gap_y)
        sway_y = 0.045 if (p % 2 == 0) else -0.03
        # Alternate deep indigo with a subtle vermilion accent on the central panel
        cloth_col = vermilion if (p == 2) else noren_indigo
        cloth_col.add_box((nx, py, z_rod - ph * 0.5 - 0.02), (0.022, pw, ph), rot_euler=(0.0, sway_y, 0.0))
        # Top rod-sleeve loop
        cloth_col.add_box((nx, py, z_rod), (0.052, pw * 0.65, 0.055))
        # Crisp warm-ivory shop crest medallion on outer (+X) face (offset >= 0.014m)
        plaster.add_box((nx + 0.016, py, z_rod - ph * 0.44), (0.008, pw * 0.46, 0.14), rot_euler=(0.0, sway_y, 0.0))

    # --- 2) Projecting Gilt-Framed Vertical Shop Signboard (招幌) on Wrought-Iron Bracket (Y = 0.56, X = 4.02..4.48) ---
    sy_sign = 0.56
    iron.add_box_minmax(FRONT_X_12 + 0.08, 4.52, sy_sign - 0.025, sy_sign + 0.025, 3.10, 3.16)
    iron.add_beam_between((FRONT_X_12 + 0.08, sy_sign, 2.68), (4.32, sy_sign, 3.12), width=0.032, height=0.032)
    # Hanging walnut plaque oriented perpendicular to alley (broad face toward +/-Y approaching pedestrians!)
    timber.add_box_minmax(4.06, 4.46, sy_sign - 0.035, sy_sign + 0.035, 2.22, 3.04)
    # Gilt brass perimeter frame on both +/-Y faces
    for s_y in (-1.0, 1.0):
        yf = sy_sign + s_y * 0.044
        brass.add_box_minmax(4.08, 4.44, yf - 0.008, yf + 0.008, 2.97, 3.02)
        brass.add_box_minmax(4.08, 4.44, yf - 0.008, yf + 0.008, 2.24, 2.29)
        brass.add_box_minmax(4.08, 4.13, yf - 0.008, yf + 0.008, 2.26, 3.00)
        brass.add_box_minmax(4.39, 4.44, yf - 0.008, yf + 0.008, 2.26, 3.00)
        # 3 gilded raised calligraphy strokes
        for g in range(3):
            zg = 2.82 - g * 0.20
            brass.add_box((4.26, yf, zg), (0.16, 0.016, 0.045))
    for dx_h in (4.14, 4.38):
        iron.add_cylinder((dx_h, sy_sign, 3.07), radius=0.012, depth=0.08, segments=5)

    # --- 3) Wooden Sake / Tea Casks (酒樽/茶桶) tucked beside crates at Y = 2.98 & 2.58 ---
    def add_cask(cx, cy, r, h):
        timber_light.add_cylinder((cx, cy, h * 0.5), radius=r, depth=h, segments=8)
        timber.add_cylinder((cx, cy, h - 0.02), radius=r * 0.92, depth=0.045, segments=8)
        # Twin tension hoops + painted vermilion tea/sake band
        iron.add_cylinder((cx, cy, h * 0.22), radius=r + 0.010, depth=0.035, segments=8)
        iron.add_cylinder((cx, cy, h * 0.78), radius=r + 0.010, depth=0.035, segments=8)
        vermilion.add_cylinder((cx, cy, h * 0.50), radius=r + 0.006, depth=h * 0.24, segments=8)

    add_cask(3.88, 3.02, r=0.19, h=0.52)
    add_cask(3.86, 2.60, r=0.155, h=0.42)

    # --- 4) Glazed Ceramic Water Jars (釉面陶水缸) tucked neatly at Y = -0.16 & -0.54 ---
    jar_profile = [
        (0.11, 0.00),
        (0.19, 0.16),
        (0.21, 0.32),
        (0.16, 0.44),
        (0.18, 0.49),  # rolled glazed ceramic rim
    ]
    ceramic_glaze.add_revolved_solid((3.86, -0.16, 0.0), jar_profile, segments=8, smooth=True)
    timber.add_cylinder((3.86, -0.16, 0.44), radius=0.14, depth=0.03, segments=8)  # dark water surface / lid
    small_jar = [(r * 0.78, z * 0.76) for r, z in jar_profile]
    ceramic_glaze.add_revolved_solid((3.92, -0.56, 0.0), small_jar, segments=8, smooth=True)

    # --- 5) Full-Height Cast-Iron Corner Rainwater Downspout Pipe (铸铁落水管, Arkane functional detail) ---
    # Runs down the prominent front-north corner post beside the stone buttress (X = 3.36, Y = 4.62, Z = -1.80..10.22)
    px, py = 3.36, 4.62
    iron.add_cylinder((px, py, 4.21), radius=0.056, depth=12.02, segments=7)
    # Top 3F eave collector hopper + 2F Y-branch junction collar
    iron.add_tapered_cup((px, py, 10.26), r_bot=0.075, r_top=0.155, depth=0.24, segments=6)
    iron.add_cylinder((px, py, 6.72), radius=0.082, depth=0.18, segments=7)
    # Periodic cast-iron mounting collars
    for z_c in (0.6, 2.4, 4.2, 6.0, 8.0, 9.6):
        iron.add_cylinder((px, py, z_c), radius=0.072, depth=0.055, segments=7)
    # Angled drainage shoe at plinth level
    iron.add_box((px + 0.08, py, 0.24), (0.18, 0.11, 0.11))



def build_back_facade_360_upgrade(
    tile: MeshCollector,
    tile_ridge: MeshCollector,
    timber: MeshCollector,
    timber_light: MeshCollector,
    window_glow: MeshCollector,
):
    """
    Round 16 (360-degree aerial polish for cam7):
      - Traditional pitched wooden lean-to roof eave (后腰檐) along -X outer wall
      - Layered timber fascia cornice bands breaking up flat plaster
      - Warm-lit upper lattice shutter band across 3F & 2F -X outer facade + +Y gable window
    """
    # --- 1) Pitched Lean-To Roof Eave along -X outer facade (Z = 7.12 -> 6.42, X = -3.76 -> -4.96) ---
    b_nu, b_nv = 3, 7
    b_top, b_bot = [], []
    for i in range(b_nu):
        u = i / (b_nu - 1)
        rt, rb = [], []
        for j in range(b_nv):
            v = -1.0 + 2.0 * (j / (b_nv - 1))
            x = (BACK_X_3 - 0.02) + (-4.96 - (BACK_X_3 - 0.02)) * u
            z = 7.18 - 0.68 * u + 0.14 * (u ** 2.2) + 0.24 * (u ** 2.0) * (abs(v) ** 2.2)
            y = v * (5.92 + 0.14 * u)
            rt.append(Vector((x, y, z)))
            rb.append(Vector((x, y, z - 0.11)))
        b_top.append(rt)
        b_bot.append(rb)
    tile.add_prism_grid_shell(b_top, b_bot)

    # Lean-to standing tile ribs & exposed under-eave timber knee-braces
    for j in range(b_nv):
        rib_target = tile_ridge if (j == 0 or j == b_nv - 1) else tile
        rib_target.add_beam_between(b_top[0][j] + Vector((0, 0, 0.04)), b_top[-1][j] + Vector((0, 0, 0.04)), width=0.09, height=0.07)
        if j % 2 == 0:
            p_b = b_bot[-1][j]
            timber.add_beam_between((BACK_X_12 - 0.02, p_b.y, 5.75), (p_b.x + 0.14, p_b.y, p_b.z - 0.04), width=0.11, height=0.13)

    # --- 2) Layered Timber Fascia Cornice Bands along -X outer facade ---
    # 3F under-eave fascia cornice + decorative cedar frieze rail
    timber.add_box_minmax(BACK_X_3 - 0.22, BACK_X_3 + 0.04, -5.56, 5.56, 10.02, 10.28)
    timber_light.add_box_minmax(BACK_X_3 - 0.28, BACK_X_3 - 0.14, -5.58, 5.58, 10.20, 10.34)
    # 2F mid-spandrel fascia belt & 1F wooden wainscot skirting rail along -X
    timber.add_box_minmax(BACK_X_12 - 0.18, BACK_X_12 + 0.04, -5.88, 5.88, 6.84, 7.06)
    timber_light.add_box_minmax(BACK_X_12 - 0.16, BACK_X_12 + 0.04, -5.86, 5.86, 3.50, 3.72)

    # --- 3) Warm-Lit Upper Lattice Shutter Band on -X Outer Facade (3F & 2F) ---
    def add_back_shutter_window(x_wall, yc, z0, w, h, cols=3, rows=3):
        # Glowing pane proud of plaster core (BACK_X_3+0.08 / BACK_X_12+0.08) by >=0.06m
        x_g0, x_g1 = x_wall - 0.06, x_wall - 0.02
        x_out = x_wall - 0.18
        window_glow.add_box_minmax(x_g0, x_g1, yc - w * 0.46, yc + w * 0.46, z0 + 0.06, z0 + h - 0.06)
        # Outer dark walnut frame (top/bottom projecting cornice sill & lintel + side jambs)
        timber.add_box_minmax(x_out - 0.04, x_wall + 0.02, yc - w * 0.54, yc + w * 0.54, z0 + h - 0.08, z0 + h + 0.04)
        timber.add_box_minmax(x_out - 0.03, x_wall + 0.02, yc - w * 0.53, yc + w * 0.53, z0 - 0.03, z0 + 0.08)
        timber.add_box_minmax(x_out, x_wall + 0.02, yc - w * 0.50, yc - w * 0.50 + 0.08, z0, z0 + h)
        timber.add_box_minmax(x_out, x_wall + 0.02, yc + w * 0.50 - 0.08, yc + w * 0.50, z0, z0 + h)
        # Cedar lattice mullions
        for c in range(1, cols):
            yy = (yc - w * 0.50) + w * (c / cols)
            timber_light.add_box_minmax(x_out + 0.03, x_g0 - 0.02, yy - 0.022, yy + 0.022, z0 + 0.06, z0 + h - 0.06)
        for r in range(1, rows):
            zz = z0 + h * (r / rows)
            timber_light.add_box_minmax(x_out + 0.03, x_g0 - 0.02, yc - w * 0.46, yc + w * 0.46, zz - 0.022, zz + 0.022)
        # Flanking open slatted wooden shutters (木百叶窗扇) framing the band
        for side_y in (-1.0, 1.0):
            ys = yc + side_y * (w * 0.50 + 0.16)
            timber.add_box_minmax(x_out + 0.02, x_wall - 0.02, ys - 0.14, ys + 0.14, z0 + 0.04, z0 + h - 0.04)

    # 3F continuous warm-lit lattice shutter band (3 generous bays along -X)
    for yc in (-3.24, 0.0, 3.24):
        add_back_shutter_window(BACK_X_3, yc, 7.68, 2.05, 1.92, cols=3, rows=3)
    # 2F warm-lit lattice windows along -X (3 bays)
    for yc in (-3.45, 0.0, 3.45):
        add_back_shutter_window(BACK_X_12, yc, 4.30, 1.90, 1.65, cols=3, rows=2)

    # +Y upper 3F gable warm glowing window so north side also reads richly from cam7
    y_g = 5.40
    window_glow.add_box_minmax(-1.35, 0.45, y_g + 0.018, y_g + 0.045, 7.82, 9.42)
    timber.add_box_minmax(-1.44, 0.54, y_g + 0.01, y_g + 0.20, 9.36, 9.50)
    timber.add_box_minmax(-1.43, 0.53, y_g + 0.01, y_g + 0.19, 7.74, 7.86)
    timber.add_box_minmax(-1.42, -1.32, y_g + 0.01, y_g + 0.18, 7.78, 9.46)
    timber.add_box_minmax(0.42, 0.52, y_g + 0.01, y_g + 0.18, 7.78, 9.46)
    for xc in (-0.85, -0.45, -0.05):
        timber_light.add_box_minmax(xc - 0.022, xc + 0.022, y_g + 0.08, y_g + 0.15, 7.84, 9.38)
    for zc in (8.35, 8.88):
        timber_light.add_box_minmax(-1.34, 0.44, y_g + 0.08, y_g + 0.15, zc - 0.022, zc + 0.022)


# ---------------------------------------------------------------------------
# Main Entry
# ---------------------------------------------------------------------------
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root_col = bpy.context.scene.collection

    mats = create_materials()

    collectors = {
        "StonePlinth": MeshCollector("TimberInn_StonePlinth", mats["stone"]),
        "StoneTrim": MeshCollector("TimberInn_StoneTrim", mats["dark_stone"]),
        "PlasterWalls": MeshCollector("TimberInn_PlasterWalls", mats["plaster"]),
        "TimberFrame": MeshCollector("TimberInn_TimberFrame", mats["timber"]),
        "TimberWeathered": MeshCollector("TimberInn_TimberWeathered", mats["timber_weathered"]),
        "TimberLight": MeshCollector("TimberInn_TimberLight", mats["timber_light"]),
        "LacquerWood": MeshCollector("TimberInn_LacquerWood", mats["lacquer"]),
        "RoofTiles": MeshCollector("TimberInn_RoofTiles", mats["tile"]),
        "TileWeathered": MeshCollector("TimberInn_TileWeathered", mats["tile_weathered"]),
        "RoofRidges": MeshCollector("TimberInn_RoofRidges", mats["tile_ridge"]),
        "BrassTrim": MeshCollector("TimberInn_BrassTrim", mats["brass"]),
        "AgedBronze": MeshCollector("TimberInn_AgedBronze", mats["bronze"]),
        "IronHardware": MeshCollector("TimberInn_IronHardware", mats["iron"]),
        "VermilionTassels": MeshCollector("TimberInn_VermilionTassels", mats["vermilion"]),
        "OxidizedCopper": MeshCollector("TimberInn_OxidizedCopper", mats["copper"]),
        "TerracottaPots": MeshCollector("TimberInn_TerracottaPots", mats["terracotta"]),
        "BalconyFoliage": MeshCollector("TimberInn_BalconyFoliage", mats["foliage"]),
        "NorenIndigo": MeshCollector("TimberInn_NorenIndigo", mats["noren_indigo"]),
        "GlazedCeramic": MeshCollector("TimberInn_GlazedCeramic", mats["ceramic_glaze"]),
        "WindowGlow": MeshCollector("TimberInn_WindowGlow", mats["window_glow"]),
        "LanternAmber": MeshCollector("TimberInn_LanternAmber", mats["lantern_amber"]),
        "LanternRed": MeshCollector("TimberInn_LanternRed", mats["lantern_red"]),
    }

    build_stone_plinth(collectors["StonePlinth"], collectors["StoneTrim"])
    build_core_walls_and_timber_frame(
        collectors["PlasterWalls"],
        collectors["TimberFrame"],
        collectors["TimberWeathered"],
        collectors["TimberLight"],
    )
    build_all_windows(
        collectors["TimberFrame"], collectors["TimberLight"], collectors["WindowGlow"]
    )
    build_balconies_and_exterior_stairs(
        collectors["TimberFrame"], collectors["TimberLight"], collectors["BrassTrim"]
    )
    build_curved_multi_eave_roofs(
        collectors["RoofTiles"],
        collectors["TileWeathered"],
        collectors["RoofRidges"],
        collectors["TimberFrame"],
        collectors["TimberLight"],
        collectors["BrassTrim"],
        collectors["AgedBronze"],
    )
    build_hanging_lanterns(
        collectors["LanternAmber"],
        collectors["LanternRed"],
        collectors["LacquerWood"],
        collectors["IronHardware"],
        collectors["BrassTrim"],
        collectors["VermilionTassels"],
    )
    build_vertical_signboards(
        collectors["TimberFrame"],
        collectors["BrassTrim"],
        collectors["IronHardware"],
    )
    build_copper_downspouts_and_rain_chains(
        collectors["OxidizedCopper"],
        collectors["AgedBronze"],
        collectors["IronHardware"],
        collectors["StonePlinth"],
        collectors["StoneTrim"],
    )
    build_porch_lived_in_props(
        collectors["TimberFrame"],
        collectors["TimberLight"],
        collectors["PlasterWalls"],
        collectors["BrassTrim"],
        collectors["IronHardware"],
        collectors["VermilionTassels"],
        collectors["TerracottaPots"],
        collectors["BalconyFoliage"],
    )
    build_eave_queti_brackets(
        collectors["TimberFrame"],
        collectors["TimberLight"],
    )
    build_round15_shopfront_masterwork(
        collectors["TimberFrame"],
        collectors["TimberLight"],
        collectors["PlasterWalls"],
        collectors["BrassTrim"],
        collectors["IronHardware"],
        collectors["VermilionTassels"],
        collectors["NorenIndigo"],
        collectors["GlazedCeramic"],
    )
    build_back_facade_360_upgrade(
        collectors["RoofTiles"],
        collectors["RoofRidges"],
        collectors["TimberFrame"],
        collectors["TimberLight"],
        collectors["WindowGlow"],
    )

    objs = [c.finalize(root_col) for c in collectors.values()]

    bpy.context.view_layer.update()
    total_verts = 0
    total_faces = 0
    total_tris = 0
    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))

    for obj in objs:
        obj.location = (0.0, 0.0, 0.0)
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        me = obj.data
        total_verts += len(me.vertices)
        total_faces += len(me.polygons)
        for p in me.polygons:
            total_tris += max(1, len(p.vertices) - 2)
        for v in me.vertices:
            co = v.co
            min_co.x = min(min_co.x, co.x)
            min_co.y = min(min_co.y, co.y)
            min_co.z = min(min_co.z, co.z)
            max_co.x = max(max_co.x, co.x)
            max_co.y = max(max_co.y, co.y)
            max_co.z = max(max_co.z, co.z)
        assert len(me.uv_layers) == 1, f"{obj.name}: expected 1 UV layer, got {len(me.uv_layers)}"
        assert len(me.materials) == 1 and me.materials[0] is not None, f"{obj.name}: invalid material slots"

    # Hard verification gates (Blender Z == Godot Y after export_yup=True)
    assert max_co.x <= MAX_X_LIMIT, f"CLIPPING VIOLATION: max_x={max_co.x:.4f} > {MAX_X_LIMIT}"
    assert min_co.z <= -1.75, f"SKIRT VIOLATION: min_z(Godot min_y)={min_co.z:.4f} > -1.75"

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    size_bytes = os.path.getsize(OUT_PATH)
    assert size_bytes < MAX_FILE_BYTES, f"SIZE VIOLATION: {size_bytes} bytes >= {MAX_FILE_BYTES}"

    print("=== TimberInn.glb Round 16 Export Summary ===")
    print(f"Output:         {OUT_PATH}")
    print(f"Nodes/Meshes:   {len(objs)} | Materials: {len(bpy.data.materials)} | UV+Clean: PASS")
    print(f"Vertices:       {total_verts}")
    print(f"Faces:          {total_faces} (Tris: {total_tris})")
    print(f"Blender BBox:   X[{min_co.x:.3f}, {max_co.x:.3f}] Y[{min_co.y:.3f}, {max_co.y:.3f}] Z[{min_co.z:.3f}, {max_co.z:.3f}]")
    print(f"Godot Y-Up BBox: X[{min_co.x:.3f}, {max_co.x:.3f}] Y[{min_co.z:.3f}, {max_co.z:.3f}] Z[{-max_co.y:.3f}, {-min_co.y:.3f}]")
    print(f"Gates:          max_x={max_co.x:.3f}m <= +{MAX_X_LIMIT:.2f}m [PASS] | min_y={min_co.z:.3f}m <= -1.75m [PASS]")
    print(f"Size:           {size_bytes} bytes ({size_bytes / 1024.0:.1f} KB / {size_bytes / (1024.0 * 1024.0):.2f} MB) [Gate < 1.90 MB: PASS]")


if __name__ == "__main__":
    main()
