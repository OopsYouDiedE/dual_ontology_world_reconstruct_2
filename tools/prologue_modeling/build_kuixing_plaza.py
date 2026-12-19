#!/usr/bin/env python3
"""Build KuixingPlaza.glb (Chongqing Kuixinglou Dual-Ground Through-Building Hall & Open Plaza).

Blender 5.3.0 headless script.
Exports baked directly in Godot world coordinates (origin (0, 0, 0)):
  Godot (X East, Y Up, Z South/-Z North) <-> Blender (X, -Z, Y)
  with export_yup=True converting Blender (bx, by, bz) -> glTF/Godot (bx, bz, -by).

Key Spatial Locks (Godot World Coordinates):
- Leg 1 Through-Building Hall: X in [+16.0, +32.0], centered Z = -44.0, FFL Y = 12.0m
  * Clear width: 5.40m (Z in [-46.70, -41.30]), Vaulted ceiling crown: Y = 17.20m
  * 4 x 4.0m Tatsuno red-brick & granite-band arched bays, 8 semicircular cast-iron fanlights
  * I-240 steel beams + 8 shallow brick jack-arches + twin wrought-iron tie-rods with turnbuckles
  * Terrazzo & granite-bordered floor with brass divider strips, 4 brass directional plaques,
    2 wall-mounted post boxes, 3 opal-glass brass pendant lamps (#FFF2D6 emissive)
  * 4 lower stories (Y = 0.0..12.0m) underneath
- Leg 2 Dual-Ground Open Plaza: X in [+32.0, +44.0], Z in [-47.30, -22.00], FFL Y = 12.0m
  * Radial flagstone medallion at (+36.0, 12.0, -44.0) + 45-deg herringbone granite deck
  * 550mm cantilevered slab edge with 44 sculpted granite corbels
  * 1.15m turned stone baluster parapet (Y = 12.0..13.15m), leaving X in [+33.0, +39.0] open at Z = -22.0 for S6
  * 6 cast-iron corner lamp piers strictly Y_max <= 15.70m (actual 15.62m, clearing S6 overhead at 16.02m)
  * 4-story masonry facade dropping Y = 0.0..12.0m below the parapet
  * Nested lower grey-tile pitched roof with ridge at Y = 9.50m immediately outside west parapet
    (X in [+25.10, +31.42], Z in [-40.20, -23.20])
- Plaza Props:
  * Octagonal granite bulletin/drinking-fountain kiosk at (+40.6, 12.0, -39.2), Y_max = 15.65m
  * 3 cast-iron & timber slat benches
  * Recessed stone drainage channels with 28 cast-iron grates
- S6 Clearance Lock:
  * ZERO geometry inside X in [+33.0, +39.0], Y in [12.001, 16.0], Z in [-34.0, -24.0]
- Colliders (-colonly):
  * Col_Floor-colonly, Col_HallWallsCeiling-colonly, Col_Parapets-colonly, Col_Props-colonly
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_PATH = os.path.join(
    REPO_ROOT, "assets", "architecture", "prologue", "KuixingPlaza.glb"
)

# Consolidated 12-Material Ligne Claire PBR Palette (<= 12 budget, zero detail loss)
PALETTE = {
    "RedBrick": ("#944232", 0.84, 0.0, None, 0.0),
    "WhiteGranite": ("#DBD2C2", 0.84, 0.0, None, 0.0),
    "Terrazzo": ("#CFC7B8", 0.44, 0.0, None, 0.0),
    "DarkTimber": ("#4A2E1E", 0.65, 0.0, None, 0.0),
    "TealCopper": ("#45736B", 0.38, 0.55, None, 0.0),
    "WroughtIron": ("#2B2E33", 0.42, 0.78, None, 0.0),
    "BrassTrim": ("#CBA45C", 0.28, 0.86, None, 0.0),
    "OpalLampGlow": ("#FFF2D6", 0.16, 0.0, "#FFF2D6", 3.8),
    "WarmWindowGlow": ("#E8B870", 0.24, 0.0, "#E8B870", 1.5),
}

PALETTE_ALIASES = {
    "RedBrickDark": "RedBrick",
    "PostBoxCrimson": "RedBrick",
    "AgedPlaster": "WhiteGranite",
    "AshlarGranite": "WhiteGranite",
    "DarkGranite": "WhiteGranite",  # consolidated (-1 DC)
    "RoofTileGrey": "WroughtIron",
    "RoofTileDark": "WroughtIron",
    "DarkGlass": "WroughtIron",
}


def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_rgba(hex_str: str) -> tuple[float, float, float, float]:
    h = hex_str.lstrip("#")
    r = srgb_to_linear(int(h[0:2], 16) / 255.0)
    g = srgb_to_linear(int(h[2:4], 16) / 255.0)
    b = srgb_to_linear(int(h[4:6], 16) / 255.0)
    return (r, g, b, 1.0)


def g2b(gx: float, gy: float, gz: float) -> Vector:
    """Convert Godot world coords (X, Y_up, Z) to Blender coords (X, -Z, Y_up)."""
    return Vector((gx, -gz, gy))


def b2g(v: Vector) -> Vector:
    """Convert Blender coords (bx, by, bz) to Godot world coords (bx, bz, -by)."""
    return Vector((v.x, v.z, -v.y))


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def create_materials() -> dict[str, bpy.types.Material]:
    mats = {}
    for name, (hex_col, rough, metal, em_hex, em_str) in PALETTE.items():
        mat = bpy.data.materials.new(name=f"Mat_{name}")
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        if bsdf is None:
            bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_col)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        if em_hex and em_str > 0.0:
            bsdf.inputs["Emission Color"].default_value = hex_to_rgba(em_hex)
            bsdf.inputs["Emission Strength"].default_value = em_str
        mats[name] = mat
    for alias, target in PALETTE_ALIASES.items():
        mats[alias] = mats[target]
    return mats


class GodotMeshBuilder:
    """Multi-material bmesh builder accepting Godot world coordinates (X, Y_up, Z)."""

    def __init__(self, name: str, mats: dict[str, bpy.types.Material] | None = None):
        self.name = name
        self.bm = bmesh.new()
        self.mat_list = []
        self.mat_index = {}
        if mats:
            seen_mats = {}
            for key, mat in mats.items():
                if mat not in seen_mats:
                    seen_mats[mat] = len(self.mat_list)
                    self.mat_list.append(mat)
                self.mat_index[key] = seen_mats[mat]
        self.mat_names = [m.name for m in self.mat_list]

    def _m_idx(self, mat_key: str | None) -> int:
        if mat_key is None or not self.mat_index:
            return 0
        return self.mat_index[mat_key]

    def add_box(
        self,
        x0: float,
        x1: float,
        y0: float,
        y1: float,
        z0: float,
        z1: float,
        mat_key: str | None = None,
    ) -> None:
        """Axis-aligned box in Godot world coords [x0..x1, y0..y1, z0..z1]."""
        if x1 <= x0 + 1e-6 or y1 <= y0 + 1e-6 or z1 <= z0 + 1e-6:
            return
        bx0, bx1 = x0, x1
        by0, by1 = -z1, -z0
        bz0, bz1 = y0, y1
        cx = 0.5 * (bx0 + bx1)
        cy = 0.5 * (by0 + by1)
        cz = 0.5 * (bz0 + bz1)
        mat = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal(
            (bx1 - bx0, by1 - by0, bz1 - bz0, 1.0)
        )
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=mat)
        self._assign_mat(res["verts"], mat_key)

    def add_top_quad(
        self,
        x0: float,
        x1: float,
        y: float,
        z0: float,
        z1: float,
        mat_key: str | None = None,
    ) -> None:
        """Upward-facing axis-aligned quad at height y (2 tris, ideal for flush inlays/grates)."""
        if x1 <= x0 + 1e-6 or z1 <= z0 + 1e-6:
            return
        v0 = self.bm.verts.new(g2b(x0, y, z0))
        v1 = self.bm.verts.new(g2b(x0, y, z1))
        v2 = self.bm.verts.new(g2b(x1, y, z1))
        v3 = self.bm.verts.new(g2b(x1, y, z0))
        try:
            f = self.bm.faces.new((v0, v1, v2, v3))
            f.material_index = self._m_idx(mat_key)
        except ValueError:
            pass

    def add_top_quad_rot_y(
        self,
        cx: float,
        y: float,
        cz: float,
        sx: float,
        sz: float,
        angle_rad: float,
        mat_key: str | None = None,
    ) -> None:
        """Upward-facing rotated quad at height y (2 tris, ideal for flush herringbone flagstones)."""
        hx, hz = 0.5 * sx, 0.5 * sz
        ca, sa = math.cos(angle_rad), math.sin(angle_rad)
        corners = [(-hx, -hz), (-hx, +hz), (+hx, +hz), (+hx, -hz)]
        verts = []
        for lx, lz in corners:
            gx = cx + lx * ca - lz * sa
            gz = cz + lx * sa + lz * ca
            verts.append(self.bm.verts.new(g2b(gx, y, gz)))
        try:
            f = self.bm.faces.new(verts)
            f.material_index = self._m_idx(mat_key)
        except ValueError:
            pass

    def add_rot_y_box(
        self,
        cx: float,
        y0: float,
        y1: float,
        cz: float,
        sx: float,
        sz: float,
        angle_rad: float,
        mat_key: str | None = None,
    ) -> None:
        """Box rotated around Godot Y-up axis (Blender Z-axis)."""
        if sx <= 1e-6 or sz <= 1e-6 or y1 <= y0 + 1e-6:
            return
        cy = 0.5 * (y0 + y1)
        sy = y1 - y0
        center_b = g2b(cx, cy, cz)
        mat = (
            Matrix.Translation(center_b)
            @ Matrix.Rotation(angle_rad, 4, "Z")
            @ Matrix.Diagonal((sx, sz, sy, 1.0))
        )
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=mat)
        self._assign_mat(res["verts"], mat_key)

    def add_cylinder_y(
        self,
        cx: float,
        cz: float,
        y0: float,
        y1: float,
        r_bot: float,
        r_top: float | None = None,
        segs: int = 8,
        rot_y: float = 0.0,
        mat_key: str | None = None,
        smooth: bool = False,
    ) -> None:
        """Vertical cylinder/frustum along Godot Y-up (Blender Z)."""
        if y1 <= y0 + 1e-6:
            return
        if r_top is None:
            r_top = r_bot
        h = y1 - y0
        center_b = g2b(cx, 0.5 * (y0 + y1), cz)
        mat = Matrix.Translation(center_b) @ Matrix.Rotation(rot_y, 4, "Z")
        res = bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segs,
            radius1=r_bot,
            radius2=r_top,
            depth=h,
            matrix=mat,
        )
        self._assign_mat(res["verts"], mat_key, smooth=smooth)

    def add_lathe_y(
        self,
        cx: float,
        cz: float,
        profile_yr: list[tuple[float, float]],
        segs: int = 6,
        mat_key: str | None = None,
        smooth: bool = True,
        rot_y: float = 0.0,
    ) -> None:
        """Single-piece turned/lathed solid along Godot Y-up (no internal caps)."""
        m_idx = self._m_idx(mat_key)
        rings = []
        for y_val, r_val in profile_yr:
            ring = []
            for i in range(segs):
                a = rot_y + 2.0 * math.pi * i / segs
                ring.append(self.bm.verts.new(g2b(cx + r_val * math.cos(a), y_val, cz + r_val * math.sin(a))))
            rings.append(ring)
        for r_i in range(len(rings) - 1):
            r0, r1 = rings[r_i], rings[r_i + 1]
            for i in range(segs):
                j = (i + 1) % segs
                try:
                    f = self.bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
                    f.material_index = m_idx
                    f.smooth = smooth
                except ValueError:
                    pass

    def add_cylinder_z(
        self,
        cx: float,
        cy: float,
        z0: float,
        z1: float,
        radius: float,
        segs: int = 6,
        mat_key: str | None = None,
        smooth: bool = True,
    ) -> None:
        """Horizontal cylinder along Godot Z (Blender Y)."""
        if abs(z1 - z0) <= 1e-6:
            return
        h = abs(z1 - z0)
        center_b = g2b(cx, cy, 0.5 * (z0 + z1))
        mat = Matrix.Translation(center_b) @ Matrix.Rotation(math.pi * 0.5, 4, "X")
        res = bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segs,
            radius1=radius,
            radius2=radius,
            depth=h,
            matrix=mat,
        )
        self._assign_mat(res["verts"], mat_key, smooth=smooth)

    def add_sphere(
        self,
        cx: float,
        cy: float,
        cz: float,
        radius: float,
        u_segs: int = 10,
        v_segs: int = 6,
        mat_key: str | None = None,
        smooth: bool = True,
    ) -> None:
        center_b = g2b(cx, cy, cz)
        res = bmesh.ops.create_uvsphere(
            self.bm,
            u_segments=u_segs,
            v_segments=v_segs,
            radius=radius,
            matrix=Matrix.Translation(center_b),
        )
        self._assign_mat(res["verts"], mat_key, smooth=smooth)

    def add_bar(
        self,
        p0: tuple[float, float, float],
        p1: tuple[float, float, float],
        thickness: float,
        mat_key: str | None = None,
    ) -> None:
        """Slender square-section bar connecting Godot points p0 -> p1."""
        v0 = g2b(*p0)
        v1 = g2b(*p1)
        d = v1 - v0
        length = d.length
        if length < 1e-5:
            return
        mid = 0.5 * (v0 + v1)
        z_axis = d.normalized()
        up = Vector((0.0, 0.0, 1.0)) if abs(z_axis.z) < 0.95 else Vector((1.0, 0.0, 0.0))
        x_axis = up.cross(z_axis).normalized()
        y_axis = z_axis.cross(x_axis).normalized()
        rot = Matrix((x_axis, y_axis, z_axis)).transposed().to_4x4()
        mat = (
            Matrix.Translation(mid)
            @ rot
            @ Matrix.Diagonal((thickness, thickness, length, 1.0))
        )
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=mat)
        self._assign_mat(res["verts"], mat_key)

    def add_prism_extrude_z(
        self,
        xy_pts: list[tuple[float, float]],
        z0: float,
        z1: float,
        mat_key: str | None = None,
    ) -> None:
        """Extrude a 2D polygon in Godot (X, Y) plane along Godot Z in [z0, z1]."""
        if len(xy_pts) < 3 or abs(z1 - z0) <= 1e-6:
            return
        n = len(xy_pts)
        m_idx = self._m_idx(mat_key)
        v_front = [self.bm.verts.new(g2b(x, y, z0)) for (x, y) in xy_pts]
        v_back = [self.bm.verts.new(g2b(x, y, z1)) for (x, y) in xy_pts]
        faces = []
        try:
            faces.append(self.bm.faces.new(v_front))
            faces.append(self.bm.faces.new(list(reversed(v_back))))
            for i in range(n):
                j = (i + 1) % n
                faces.append(self.bm.faces.new((v_front[i], v_front[j], v_back[j], v_back[i])))
        except ValueError:
            pass
        for f in faces:
            f.material_index = m_idx

    def add_ring_annulus_y(
        self,
        cx: float,
        cz: float,
        y: float,
        r_in: float,
        r_out: float,
        segs: int = 20,
        mat_key: str | None = None,
    ) -> None:
        """Upward-facing flat annular ring at height y centered at (cx, cz)."""
        if r_out <= r_in + 1e-5:
            return
        m_idx = self._m_idx(mat_key)
        top_in, top_out = [], []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            ca, sa = math.cos(a), math.sin(a)
            top_in.append(self.bm.verts.new(g2b(cx + r_in * ca, y, cz + r_in * sa)))
            top_out.append(self.bm.verts.new(g2b(cx + r_out * ca, y, cz + r_out * sa)))
        for i in range(segs):
            j = (i + 1) % segs
            try:
                f = self.bm.faces.new((top_in[i], top_out[i], top_out[j], top_in[j]))
                f.material_index = m_idx
            except ValueError:
                pass

    def _assign_mat(self, verts: list, mat_key: str | None, smooth: bool = False) -> None:
        if not self.mat_index or mat_key is None:
            return
        m_idx = self.mat_index[mat_key]
        vset = set(verts)
        for f in self.bm.faces:
            if all(v in vset for v in f.verts):
                f.material_index = m_idx
                if smooth:
                    f.smooth = True

    def finalize(self, collection: bpy.types.Collection, box_uv: bool = True) -> bpy.types.Object:
        bmesh.ops.remove_doubles(self.bm, verts=list(self.bm.verts), dist=1e-4)
        bmesh.ops.dissolve_degenerate(self.bm, dist=1e-4, edges=list(self.bm.edges))
        degen_faces = [f for f in self.bm.faces if f.calc_area() < 1e-6 or len(f.verts) < 3]
        if degen_faces:
            bmesh.ops.delete(self.bm, geom=degen_faces, context="FACES")
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        if box_uv:
            uv_layer = self.bm.loops.layers.uv.verify()
            for f in self.bm.faces:
                n = f.normal
                ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
                for loop in f.loops:
                    co = loop.vert.co
                    if az >= ax and az >= ay:
                        u, v = co.x * 0.5, co.y * 0.5
                    elif ax >= ay and ax >= az:
                        u, v = co.y * 0.5, co.z * 0.5
                    else:
                        u, v = co.x * 0.5, co.z * 0.5
                    loop[uv_layer].uv = (u, v)

        mesh = bpy.data.meshes.new(f"{self.name}_Mesh")
        self.bm.to_mesh(mesh)
        self.bm.free()

        for mat in self.mat_list:
            mesh.materials.append(mat)

        if self.mat_list and len(mesh.polygons) > 0:
            used = {p.material_index for p in mesh.polygons}
            for idx in range(len(mesh.materials) - 1, -1, -1):
                if idx not in used:
                    mesh.materials.pop(index=idx)

        mesh.update()
        obj = bpy.data.objects.new(self.name, mesh)
        collection.objects.link(obj)
        obj.location = (0.0, 0.0, 0.0)
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        return obj


# =============================================================================
# LEG 1: THROUGH-BUILDING HALL (X=+16..+32, Z=-44, FFL Y=12.0m)
# =============================================================================

def build_leg1_floor(mb: GodotMeshBuilder) -> None:
    """Terrazzo & granite-bordered hall floor with inlaid brass divider strips (FFL Y=12.0m)."""
    mb.add_box(16.0, 32.0, 11.45, 11.995, -47.30, -40.70, "DarkGranite")

    # Granite north & south border strips (0.60m wide inside clear width Z=-46.70..-41.30)
    mb.add_top_quad(16.0, 32.0, 12.001, -46.70, -46.10, "AshlarGranite")
    mb.add_top_quad(16.0, 32.0, 12.001, -41.90, -41.30, "AshlarGranite")

    # Central terrazzo field
    mb.add_top_quad(16.0, 32.0, 11.998, -46.10, -41.90, "WhiteGranite")

    # Longitudinal brass divider strips (staggered >= 3mm)
    for z_strip in (-46.10, -45.35, -42.65, -41.90):
        mb.add_top_quad(16.0, 32.0, 12.008, z_strip - 0.015, z_strip + 0.015, "BrassTrim")

    # Transverse brass divider strips every 2.0m
    for i in range(9):
        x_s = 16.0 + 2.0 * i
        mb.add_top_quad(max(16.0, x_s - 0.015), min(32.0, x_s + 0.015), 12.004, -46.10, -41.90, "BrassTrim")

    # Bay center diamond brass medallions
    for bay in range(4):
        bx = 18.0 + 4.0 * bay
        mb.add_top_quad_rot_y(bx, 12.006, -44.0, 0.72, 0.72, math.pi * 0.25, "BrassTrim")
        mb.add_top_quad_rot_y(bx, 12.014, -44.0, 0.62, 0.62, math.pi * 0.25, "DarkGranite")

    # Threshold granite sills at west (X=16) and east (X=32) portals
    mb.add_top_quad(16.00, 16.16, 12.010, -46.70, -41.30, "WhiteGranite")
    mb.add_top_quad(31.84, 32.00, 12.010, -46.70, -41.30, "WhiteGranite")


def build_fanlight(mb: GodotMeshBuilder, cx: float, y_spring: float, z_in: float, z_out: float, r: float = 1.25) -> None:
    """Semicircular cast-iron fanlight with granite arch voussoirs & radial mullions."""
    z_mid = 0.5 * (z_in + z_out)
    z_lo = min(z_in, z_out)
    z_hi = max(z_in, z_out)
    segs = 8

    # Recessed warm glazed backing panel
    pts_glass = [(cx - r, y_spring)]
    for i in range(segs + 1):
        a = math.pi * (1.0 - i / segs)
        pts_glass.append((cx + r * math.cos(a), y_spring + r * math.sin(a)))
    mb.add_prism_extrude_z(pts_glass, z_mid - 0.03, z_mid + 0.03, "WarmWindowGlow")

    # Granite sill & cast-iron transom
    mb.add_box(cx - r - 0.16, cx + r + 0.16, y_spring - 0.14, y_spring + 0.02, z_lo - 0.04, z_hi + 0.04, "WhiteGranite")
    mb.add_box(cx - r, cx + r, y_spring, y_spring + 0.06, z_mid - 0.06, z_mid + 0.06, "WroughtIron")

    # Cast-iron outer arch rim & inner concentric semi-ring
    for ring_r, thick in ((r, 0.05), (r * 0.52, 0.035)):
        for i in range(segs):
            a0 = math.pi * i / segs
            a1 = math.pi * (i + 1) / segs
            z_off = 0.002 if (i % 2 == 0) else -0.002
            p0 = (cx + ring_r * math.cos(a0), y_spring + ring_r * math.sin(a0), z_mid + z_off)
            p1 = (cx + ring_r * math.cos(a1), y_spring + ring_r * math.sin(a1), z_mid + z_off)
            mb.add_bar(p0, p1, thick, "WroughtIron")

    # 7 radial cast-iron spoke mullions
    for i in range(1, 8):
        a = math.pi * i / 8.0
        z_sp = z_mid + (0.004 if (i % 2 == 0) else -0.004)
        p0 = (cx, y_spring + 0.03, z_sp)
        p1 = (cx + r * math.cos(a), y_spring + r * math.sin(a), z_sp)
        mb.add_bar(p0, p1, 0.032, "WroughtIron")

    # Cast-iron hub boss
    mb.add_cylinder_z(cx, y_spring + 0.03, z_mid - 0.055, z_mid + 0.055, 0.14, segs=6, mat_key="WroughtIron")

    # Tatsuno alternating white-granite & red-brick arch voussoirs + keystone
    r_outer = r + 0.24
    for i in range(segs):
        a0 = math.pi * i / segs
        a1 = math.pi * (i + 1) / segs
        mat_k = "WhiteGranite" if (i % 2 == 0) else "RedBrick"
        quad = [
            (cx + r * math.cos(a0), y_spring + r * math.sin(a0)),
            (cx + r_outer * math.cos(a0), y_spring + r_outer * math.sin(a0)),
            (cx + r_outer * math.cos(a1), y_spring + r_outer * math.sin(a1)),
            (cx + r * math.cos(a1), y_spring + r * math.sin(a1)),
        ]
        mb.add_prism_extrude_z(quad, z_lo - 0.03, z_hi + 0.03, mat_k)

    mb.add_box(cx - 0.14, cx + 0.14, y_spring + r - 0.04, y_spring + r_outer + 0.10, z_lo - 0.06, z_hi + 0.06, "WhiteGranite")


def build_leg1_walls_and_bays(mb: GodotMeshBuilder) -> None:
    """4 x 4.0m Tatsuno red-brick & granite-band arched bays + 8 semicircular cast-iron fanlights."""
    walls = [
        (-47.30, -46.70, -1),  # North wall
        (-41.30, -40.70, +1),  # South wall
    ]

    for z_lo, z_hi, side in walls:
        # Leave S4->S5 south entry portal open across X in [14.0, 18.40], Y in [12.0, 15.80]
        x_dado_start = 18.40 if side > 0 else 16.0
        mb.add_box(x_dado_start, 32.0, 12.00, 12.92, z_lo, z_hi, "AshlarGranite")
        mb.add_box(x_dado_start, 32.0, 12.92, 13.06, z_lo - 0.04, z_hi + 0.04, "WhiteGranite")

        # 5 Tatsuno striped pilasters at X = 16, 20, 24, 28, 32
        for p_idx in range(5):
            if side > 0 and p_idx == 0:
                continue  # Open south-west corner for S4->S5 portal entry
            px = 16.0 + 4.0 * p_idx
            px0 = max(16.0, px - 0.38)
            px1 = min(32.0, px + 0.38)
            # Single continuous red-brick pilaster core + 4 projecting white-granite Tatsuno bands
            mb.add_box(px0, px1, 13.06, 16.45, z_lo - 0.06, z_hi + 0.06, "RedBrick")
            for yb0, yb1 in ((13.70, 13.92), (14.56, 14.78), (15.50, 15.72), (16.45, 16.75)):
                mb.add_box(px0, px1, yb0, yb1, z_lo - 0.09, z_hi + 0.09, "WhiteGranite")

        # 4 arched bays between pilasters
        for bay in range(4):
            bx0 = 16.0 + 4.0 * bay + 0.38
            bx1 = 16.0 + 4.0 * (bay + 1) - 0.38
            bcx = 0.5 * (bx0 + bx1)
            if side > 0 and bay == 0:
                # Open S4->S5 South Entry Portal: X in [16.0, 18.40], Y in [12.00, 15.80] (3.80m headroom)
                mb.add_box(18.40, bx1, 13.06, 15.80, z_lo, z_hi, "RedBrick")
                mb.add_box(18.35, 18.75, 12.00, 15.80, z_lo - 0.06, z_hi + 0.06, "WhiteGranite")
                mb.add_box(16.00, bx1, 15.802, 17.35, z_lo, z_hi, "RedBrick")
                mb.add_box(16.00, bx1, 15.72, 15.96, z_lo - 0.06, z_hi + 0.06, "WhiteGranite")
                mb.add_box(16.00, bx1, 16.45, 16.65, z_lo - 0.03, z_hi + 0.03, "WhiteGranite")
                # Portal threshold paving extension toward S4
                mb.add_box(16.00, 18.40, 11.72, 12.00, -41.30, -40.20, "AshlarGranite")
                continue

            mb.add_box(bx0, bx1, 13.06, 14.30, z_lo, z_hi, "RedBrick")
            mb.add_box(bx0, bx1, 13.70, 13.92, z_lo - 0.02, z_hi + 0.02, "WhiteGranite")

            r_fan = 1.25
            mb.add_box(bx0, bcx - r_fan, 14.30, 15.80, z_lo, z_hi, "RedBrick")
            mb.add_box(bcx + r_fan, bx1, 14.30, 15.80, z_lo, z_hi, "RedBrick")

            build_fanlight(mb, bcx, 14.30, z_hi if side < 0 else z_lo, z_lo if side < 0 else z_hi, r=r_fan)

            mb.add_box(bx0, bx1, 15.802, 17.35, z_lo, z_hi, "RedBrick")
            mb.add_box(bx0, bx1, 16.45, 16.65, z_lo - 0.03, z_hi + 0.03, "WhiteGranite")

        # Top exterior frieze & teal-copper cornice strictly X in [15.80, 32.00]
        mb.add_box(15.85, 32.00, 17.35, 17.65, z_lo - 0.14, z_hi + 0.14, "WhiteGranite")
        mb.add_box(15.80, 32.00, 17.654, 18.05, z_lo - 0.18, z_hi + 0.18, "TealCopper")
        mb.add_box(15.90, 32.00, 18.05, 18.28, z_lo - 0.08, z_hi + 0.08, "WhiteGranite")

    # End portal arch headers at West (X=16.0) and East (X=32.0, flush <= 32.00)
    for idx_e, (x0, x1) in enumerate(((15.88, 16.42), (31.54, 32.00))):
        for z_p0, z_p1 in ((-47.42, -46.62), (-41.38, -40.58)):
            if idx_e == 0 and z_p1 > -42.0:
                # Keep south-west jamb above Y=15.80 so S4->S5 entry portal stays 100% open
                mb.add_box(x0, x1, 15.80, 17.65, z_p0, z_p1, "WhiteGranite")
            else:
                mb.add_box(x0, x1, 12.00, 17.65, z_p0, z_p1, "WhiteGranite")
        mb.add_box(x0, x1, 17.20, 17.65, -47.45, -40.55, "WhiteGranite")
        mb.add_box(x0, x1, 17.65, 18.08, -47.50, -40.50, "TealCopper")
        mb.add_box(x0, x1, 18.08, 18.28, -47.40, -40.60, "WhiteGranite")


def build_leg1_vault_beams_and_tierods(mb: GodotMeshBuilder) -> None:
    """I-240 steel beams + 8 shallow brick jack-arches + sloped hipped teal-copper monitor
    with riveted iron ridge vents + stepped matouqiang corner parapet piers + twin tie-rods.
    """
    z_n, z_s = -46.70, -41.30

    # 9 transverse I-240 steel beams every 2.0m (X = 16..32)
    for i in range(9):
        bx = 16.0 + 2.0 * i
        bx0_f, bx1_f = max(16.0, bx - 0.06), min(32.0, bx + 0.06)
        bx0_w, bx1_w = max(16.0, bx - 0.014), min(32.0, bx + 0.014)
        mb.add_box(bx0_f, bx1_f, 16.66, 16.685, z_n, z_s, "WroughtIron")
        mb.add_box(bx0_w, bx1_w, 16.685, 16.875, z_n, z_s, "WroughtIron")
        mb.add_box(bx0_f, bx1_f, 16.875, 16.90, z_n, z_s, "WroughtIron")

    # 8 shallow brick jack-arches (spring Y=16.72, crown Y=17.20m)
    segs = 6
    y_spring = 16.72
    y_crown = 17.20
    arch_thick = 0.16
    for bay in range(8):
        x_a = 16.0 + 2.0 * bay + 0.05
        x_b = 16.0 + 2.0 * (bay + 1) - 0.05
        span = x_b - x_a
        for s in range(segs):
            t0 = s / segs
            t1 = (s + 1) / segs
            px0 = x_a + span * t0
            px1 = x_a + span * t1
            py0 = y_spring + (y_crown - y_spring) * (4.0 * t0 * (1.0 - t0))
            py1 = y_spring + (y_crown - y_spring) * (4.0 * t1 * (1.0 - t1))
            quad = [
                (px0, py0),
                (px1, py1),
                (px1, py1 + arch_thick),
                (px0, py0 + arch_thick),
            ]
            mat_k = "RedBrickDark" if (s % 2 == 0) else "RedBrick"
            mb.add_prism_extrude_z(quad, z_n, z_s, mat_k)

    # Solid roof deck above jack-arches + standing-seam teal copper ribs
    mb.add_box(16.0, 32.0, 17.36, 17.65, -47.30, -40.70, "DarkGranite")
    for rx_i in range(13):
        rx = 16.5 + rx_i * 1.25
        mb.add_box(rx - 0.045, rx + 0.045, 17.65, 17.76, -46.95, -41.05, "TealCopper")

    # Stepped parapet coping blocks along north & south hall roof edges
    for cx_i in range(8):
        cx0 = 16.2 + cx_i * 1.95
        mb.add_box(cx0, cx0 + 1.85, 18.26, 18.36, -47.42, -46.58, "WhiteGranite")
        mb.add_box(cx0, cx0 + 1.85, 18.26, 18.36, -41.42, -40.58, "WhiteGranite")

    # Stepped brick-and-stone matouqiang (马头墙) corner parapet piers (strictly X <= 32.00)
    for cx, x_dir in ((16.0, +1), (32.0, -1)):
        for cz, z_dir in ((-47.30, +1), (-40.70, -1)):
            px0 = cx - 0.14 if x_dir > 0 else cx - 1.46
            px1 = cx + 1.38 if x_dir > 0 else cx - 0.08
            pz0 = cz - 0.14 if z_dir > 0 else cz - 0.90
            pz1 = cz + 0.90 if z_dir > 0 else cz + 0.14
            mb.add_box(px0, px1, 18.28, 18.78, pz0, pz1, "RedBrick")
            mb.add_box(px0 - 0.06, px1 + 0.06, 18.78, 18.88, pz0 - 0.06, pz1 + 0.06, "WhiteGranite")
            tx0 = px0 + (0.0 if x_dir > 0 else 0.42)
            tx1 = px1 - (0.42 if x_dir > 0 else 0.0)
            mb.add_box(tx0, tx1, 18.88, 19.26, pz0 + 0.05, pz1 - 0.05, "RedBrick")
            mb.add_box(tx0 - 0.05, tx1 + 0.05, 19.26, 19.35, pz0 - 0.02, pz1 + 0.02, "WhiteGranite")
            hx0 = tx0 + (0.0 if x_dir > 0 else 0.34)
            hx1 = tx1 - (0.34 if x_dir > 0 else 0.0)
            mb.add_box(hx0, hx1, 19.35, 19.56, pz0 + 0.10, pz1 - 0.10, "RedBrick")
            mb.add_box(hx0 - 0.05, hx1 + 0.05, 19.56, 19.64, pz0 + 0.04, pz1 - 0.04, "TealCopper")

    # Raised clerestory skylight monitor lantern (X in [18.4, 29.6], Z in [-45.5, -42.5])
    mx0, mx1, mz0, mz1 = 18.4, 29.6, -45.5, -42.5
    mzc = 0.5 * (mz0 + mz1)
    mb.add_box(mx0, mx1, 17.65, 17.92, mz0, mz1, "WhiteGranite")
    mb.add_box(mx0 + 0.14, mx1 - 0.14, 17.92, 18.42, mz0 + 0.14, mz1 - 0.14, "WarmWindowGlow")
    for sx_i in range(7):
        sx = mx0 + 0.12 + sx_i * ((mx1 - mx0 - 0.24) / 6.0)
        mb.add_box(sx - 0.06, sx + 0.06, 17.90, 18.46, mz0 + 0.08, mz1 - 0.08, "WroughtIron")

    # True sloped hipped teal-copper monitor roof
    ex0, ex1 = mx0 - 0.22, mx1 + 0.22
    ez0, ez1 = mz0 - 0.24, mz1 + 0.24
    rx0, rx1 = mx0 + 1.45, mx1 - 1.45
    y_eave_b, y_eave_t = 18.40, 18.48
    y_ridge = 19.22
    mb.add_box(ex0, ex1, y_eave_b, y_eave_t, ez0, ez1, "WroughtIron")

    m_cu = mb._m_idx("TealCopper")
    v_nw = mb.bm.verts.new(g2b(ex0, y_eave_t, ez0))
    v_ne = mb.bm.verts.new(g2b(ex1, y_eave_t, ez0))
    v_se = mb.bm.verts.new(g2b(ex1, y_eave_t, ez1))
    v_sw = mb.bm.verts.new(g2b(ex0, y_eave_t, ez1))
    v_rw = mb.bm.verts.new(g2b(rx0, y_ridge, mzc))
    v_re = mb.bm.verts.new(g2b(rx1, y_ridge, mzc))
    for f_verts in [
        (v_nw, v_ne, v_re, v_rw),
        (v_se, v_sw, v_rw, v_re),
        (v_sw, v_nw, v_rw),
        (v_ne, v_se, v_re),
        (v_sw, v_se, v_ne, v_nw),
    ]:
        try:
            f = mb.bm.faces.new(f_verts)
            f.material_index = m_cu
        except ValueError:
            pass

    for s_i in range(9):
        sx = rx0 + s_i * ((rx1 - rx0) / 8.0)
        mb.add_bar((sx, y_eave_t + 0.02, ez0 + 0.04), (sx, y_ridge + 0.02, mzc), 0.036, "WroughtIron")
        mb.add_bar((sx, y_eave_t + 0.02, ez1 - 0.04), (sx, y_ridge + 0.02, mzc), 0.036, "WroughtIron")
    for p_e, p_r in (
        ((ex0, y_eave_t + 0.02, ez0), (rx0, y_ridge + 0.025, mzc)),
        ((ex0, y_eave_t + 0.02, ez1), (rx0, y_ridge + 0.025, mzc)),
        ((ex1, y_eave_t + 0.02, ez0), (rx1, y_ridge + 0.025, mzc)),
        ((ex1, y_eave_t + 0.02, ez1), (rx1, y_ridge + 0.025, mzc)),
    ):
        mb.add_bar(p_e, p_r, 0.048, "BrassTrim")

    mb.add_box(rx0 - 0.06, rx1 + 0.06, y_ridge - 0.01, y_ridge + 0.09, mzc - 0.08, mzc + 0.08, "BrassTrim")

    # 4 riveted wrought-iron ridge louver vents
    for v_i in range(4):
        vx = rx0 + 0.90 + v_i * ((rx1 - rx0 - 1.80) / 3.0)
        mb.add_box(vx - 0.34, vx + 0.34, y_ridge - 0.02, y_ridge + 0.14, mzc - 0.28, mzc + 0.28, "WroughtIron")
        mb.add_box(vx - 0.26, vx + 0.26, y_ridge + 0.14, y_ridge + 0.36, mzc - 0.20, mzc + 0.20, "WroughtIron")
        mb.add_box(vx - 0.36, vx + 0.36, y_ridge + 0.36, y_ridge + 0.43, mzc - 0.28, mzc + 0.28, "TealCopper")
        mb.add_box(vx - 0.28, vx + 0.28, y_ridge + 0.43, y_ridge + 0.49, mzc - 0.18, mzc + 0.18, "WroughtIron")
        for dz_r in (-0.21, 0.21):
            mb.add_box(vx - 0.22, vx + 0.22, y_ridge + 0.22, y_ridge + 0.26, mzc + dz_r - 0.015, mzc + dz_r + 0.015, "BrassTrim")

    # Twin wrought-iron tie-rods with brass turnbuckles at interior bay piers (X = 20, 24, 28)
    y_rod = 16.46
    for rx in (20.0, 24.0, 28.0):
        for dx in (-0.085, +0.085):
            mb.add_cylinder_z(rx + dx, y_rod, -46.72, -41.28, 0.022, segs=6, mat_key="WroughtIron")
            mb.add_cylinder_z(rx + dx, y_rod, -44.22, -43.78, 0.042, segs=6, mat_key="BrassTrim")
            mb.add_cylinder_z(rx + dx, y_rod, -44.28, -44.22, 0.034, segs=6, mat_key="WroughtIron")
            mb.add_cylinder_z(rx + dx, y_rod, -43.78, -43.72, 0.034, segs=6, mat_key="WroughtIron")
        for z_wall in (-46.66, -41.34):
            mb.add_box(rx - 0.18, rx + 0.18, y_rod - 0.12, y_rod + 0.12, z_wall - 0.03, z_wall + 0.03, "WroughtIron")


def build_leg1_interior_fixtures(mb: GodotMeshBuilder) -> None:
    """4 brass directional plaques, 2 wall-mounted post boxes, 3 opal-glass brass pendant lamps (#FFF2D6)."""
    # 4 brass directional plaques on interior pilasters
    plaque_locs = [
        (20.0, -46.60, +1),
        (28.0, -46.60, +1),
        (20.0, -41.40, -1),
        (28.0, -41.40, -1),
    ]
    for px, pz, z_dir in plaque_locs:
        y_c = 13.78
        z0 = pz if z_dir > 0 else pz - 0.035
        z1 = pz + 0.035 if z_dir > 0 else pz
        mb.add_box(px - 0.34, px + 0.34, y_c - 0.18, y_c + 0.18, z0, z1, "WroughtIron")
        z_f0 = z1 if z_dir > 0 else z0 - 0.02
        z_f1 = z1 + 0.02 if z_dir > 0 else z0
        mb.add_box(px - 0.30, px + 0.30, y_c - 0.14, y_c + 0.14, z_f0, z_f1, "BrassTrim")
        z_a0 = z_f1 if z_dir > 0 else z_f0 - 0.015
        z_a1 = z_f1 + 0.015 if z_dir > 0 else z_f0
        mb.add_box(px - 0.18, px + 0.12, y_c - 0.025, y_c + 0.025, z_a0, z_a1, "WroughtIron")
        arrow_pts = [(px + 0.10, y_c - 0.07), (px + 0.22, y_c), (px + 0.10, y_c + 0.07)]
        mb.add_prism_extrude_z(arrow_pts, z_a0, z_a1, "WroughtIron")

    # 2 wall-mounted 1900s post boxes
    for bx, bz, z_dir in ((18.0, -46.66, +1), (30.0, -41.34, -1)):
        depth = 0.26
        z0 = bz if z_dir > 0 else bz - depth
        z1 = bz + depth if z_dir > 0 else bz
        mb.add_box(bx - 0.22, bx + 0.22, 12.92, 13.06, z0, z1, "WroughtIron")
        mb.add_box(bx - 0.20, bx + 0.20, 13.06, 13.78, z0, z1, "PostBoxCrimson")
        mb.add_box(bx - 0.24, bx + 0.24, 13.78, 13.86, z0 - 0.02, z1 + 0.02, "WroughtIron")
        mb.add_box(bx - 0.18, bx + 0.18, 13.86, 13.94, z0 + 0.02, z1 - 0.02, "WroughtIron")
        zf0 = z1 if z_dir > 0 else z0 - 0.03
        zf1 = z1 + 0.03 if z_dir > 0 else z0
        mb.add_box(bx - 0.13, bx + 0.13, 13.62, 13.69, zf0, zf1, "BrassTrim")
        mb.add_box(bx - 0.11, bx + 0.11, 13.30, 13.50, zf0, zf1, "WhiteGranite")

    # 3 opal-glass brass pendant lamps along hall centerline Z = -44.0 (X = 19.0, 24.0, 29.0)
    for lx in (19.0, 24.0, 29.0):
        lz = -44.0
        mb.add_cylinder_y(lx, lz, 17.08, 17.22, 0.14, 0.18, segs=8, mat_key="BrassTrim", smooth=True)
        mb.add_cylinder_y(lx, lz, 15.72, 17.08, 0.022, 0.022, segs=6, mat_key="BrassTrim", smooth=True)
        mb.add_cylinder_y(lx, lz, 15.56, 15.72, 0.28, 0.10, segs=10, mat_key="BrassTrim", smooth=True)
        mb.add_sphere(lx, 15.36, lz, 0.22, u_segs=10, v_segs=7, mat_key="OpalLampGlow", smooth=True)
        mb.add_cylinder_y(lx, lz, 15.08, 15.16, 0.012, 0.05, segs=6, mat_key="BrassTrim", smooth=True)


def build_lower_story_facade_face(
    mb: GodotMeshBuilder,
    axis: str,
    coord: float,
    out_dir: int,
    span_0: float,
    span_1: float,
    y_bot: float = 0.0,
    y_top: float = 11.45,
    n_bays: int = 4,
) -> None:
    """4-story Tatsuno red-brick & granite-band facade with stepped brick pilasters,
    blind brick relief arches (projected >= 0.015m, zero coplanar overlap),
    and a corbelled cornice frieze strictly below Y=11.45m.
    """
    def _box_norm(s0: float, s1: float, y0: float, y1: float, d_in: float, d_out: float, mk: str) -> None:
        if axis == "Z":
            z0 = coord + d_in if out_dir > 0 else coord - d_out
            z1 = coord + d_out if out_dir > 0 else coord - d_in
            mb.add_box(s0, s1, y0, y1, z0, z1, mk)
        else:
            x0 = coord + d_in if out_dir > 0 else coord - d_out
            x1 = coord + d_out if out_dir > 0 else coord - d_in
            mb.add_box(x0, x1, y0, y1, s0, s1, mk)

    def _add_relief_arch(sc: float, y_spring: float, hw: float, rise: float, band_h: float, d_out: float) -> None:
        segs = 3
        d_in = -0.020
        for s_i in range(segs):
            a0 = math.pi * (1.0 - s_i / segs)
            a1 = math.pi * (1.0 - (s_i + 1) / segs)
            s_i0, y_i0 = sc + hw * math.cos(a0), y_spring + rise * math.sin(a0)
            s_i1, y_i1 = sc + hw * math.cos(a1), y_spring + rise * math.sin(a1)
            s_o0, y_o0 = sc + (hw + 0.12) * math.cos(a0), y_spring + (rise + band_h) * math.sin(a0)
            s_o1, y_o1 = sc + (hw + 0.12) * math.cos(a1), y_spring + (rise + band_h) * math.sin(a1)
            mk = "RedBrick" if (s_i % 2 == 0) else "WhiteGranite"
            m_idx = mb._m_idx(mk)
            if axis == "Z":
                z0 = coord + d_in if out_dir > 0 else coord - d_out
                z1 = coord + d_out if out_dir > 0 else coord - d_in
                pts = [(s_i0, y_i0), (s_i1, y_i1), (s_o1, y_o1), (s_o0, y_o0)]
                mb.add_prism_extrude_z(pts, z0, z1, mk)
            else:
                x0 = coord + d_in if out_dir > 0 else coord - d_out
                x1 = coord + d_out if out_dir > 0 else coord - d_in
                v_a = [
                    mb.bm.verts.new(g2b(x0, y_i0, s_i0)),
                    mb.bm.verts.new(g2b(x0, y_i1, s_i1)),
                    mb.bm.verts.new(g2b(x0, y_o1, s_o1)),
                    mb.bm.verts.new(g2b(x0, y_o0, s_o0)),
                ]
                v_b = [
                    mb.bm.verts.new(g2b(x1, y_i0, s_i0)),
                    mb.bm.verts.new(g2b(x1, y_i1, s_i1)),
                    mb.bm.verts.new(g2b(x1, y_o1, s_o1)),
                    mb.bm.verts.new(g2b(x1, y_o0, s_o0)),
                ]
                try:
                    faces = [mb.bm.faces.new(v_a), mb.bm.faces.new(list(reversed(v_b)))]
                    for k in range(4):
                        kn = (k + 1) % 4
                        faces.append(mb.bm.faces.new((v_a[k], v_a[kn], v_b[kn], v_b[k])))
                    for f in faces:
                        f.material_index = m_idx
                except ValueError:
                    pass
        _box_norm(sc - 0.10, sc + 0.10, y_spring + rise - 0.02, y_spring + rise + band_h + 0.05, d_in, d_out + 0.025, "WhiteGranite")

    for y_band in (0.0, 2.88, 5.88, 8.88):
        h = 0.40 if y_band == 0.0 else 0.22
        _box_norm(span_0, span_1, y_band, y_band + h, -0.008, 0.085, "WhiteGranite")

    # Corbelled brick cornice frieze strictly in Y = 11.12..11.445m (< 11.45m)
    _box_norm(span_0, span_1, 11.12, 11.20, -0.010, 0.075, "RedBrick")
    n_dentils = max(3, int((span_1 - span_0) / 1.25))
    d_step = (span_1 - span_0) / n_dentils
    for d_i in range(n_dentils):
        dc = span_0 + (d_i + 0.5) * d_step
        _box_norm(dc - 0.09, dc + 0.09, 11.20, 11.34, -0.010, 0.135, "RedBrick")
    _box_norm(span_0, span_1, 11.34, 11.445, -0.010, 0.180, "WhiteGranite")

    bay_w = (span_1 - span_0) / n_bays
    for i in range(n_bays + 1):
        c = span_0 + i * bay_w
        _box_norm(max(span_0, c - 0.34), min(span_1, c + 0.34), y_bot + 0.396, 1.35, -0.010, 0.105, "RedBrick")
        _box_norm(max(span_0, c - 0.24), min(span_1, c + 0.24), 1.35, 10.95, -0.010, 0.105, "RedBrickDark")
        for yb0, yb1 in ((2.86, 3.12), (5.86, 6.12), (8.86, 9.12), (10.92, 11.12)):
            _box_norm(max(span_0, c - 0.31), min(span_1, c + 0.31), yb0, yb1, -0.012, 0.135, "WhiteGranite")

    win_stories = [(0.95, 2.40), (3.85, 5.35), (6.85, 8.35), (9.55, 10.85)]
    arch_rises = (0.28, 0.32, 0.32, 0.17)
    for story_idx, (wy0, wy1) in enumerate(win_stories):
        for b in range(n_bays):
            bc = span_0 + (b + 0.5) * bay_w
            hw = min(0.68, 0.30 * bay_w)
            win_mat = "WarmWindowGlow" if ((story_idx + b) % 2 == 0) else "DarkGlass"
            wy_mid = wy0 + 0.56 * (wy1 - wy0)

            _box_norm(bc - hw, bc + hw, wy0, wy1, -0.012, 0.030, win_mat)
            _box_norm(bc - 0.038, bc + 0.038, wy0 - 0.004, wy1 + 0.004, -0.016, 0.075, "WroughtIron")
            _box_norm(bc - hw - 0.004, bc + hw + 0.004, wy_mid - 0.038, wy_mid + 0.038, -0.013, 0.072, "WroughtIron")
            _box_norm(bc - hw - 0.12, bc + hw + 0.12, wy0 - 0.13, wy0, -0.020, 0.130, "WhiteGranite")
            _box_norm(bc - hw - 0.12, bc + hw + 0.12, wy1, wy1 + 0.10, -0.020, 0.130, "WhiteGranite")
            if story_idx == 2:
                _add_relief_arch(bc, wy1 + 0.06, hw, arch_rises[story_idx], 0.11, 0.095)


def build_boiler_smokestack(mb: GodotMeshBuilder) -> None:
    """Tapered brick boiler smokestack on north cliff flank (base Ø1.6m -> top Ø0.9m, corbeled crown)."""
    sx, sz = 20.5, -48.95
    mb.add_box(sx - 1.04, sx + 1.04, 0.0, 0.65, sz - 1.04, sz + 1.04, "DarkGranite")
    mb.add_box(sx - 0.96, sx + 0.96, 0.65, 3.05, sz - 0.96, sz + 0.96, "RedBrick")
    mb.add_box(sx - 1.02, sx + 1.02, 3.05, 3.22, sz - 1.02, sz + 1.02, "WhiteGranite")
    mb.add_box(sx - 0.62, sx + 0.62, 0.0, 2.75, sz + 0.80, -47.24, "RedBrick")
    mb.add_cylinder_y(sx, sz, 3.22, 21.20, 0.80, 0.45, segs=10, mat_key="RedBrick", smooth=False)
    for y_band in (7.50, 12.00, 16.50):
        t = (y_band - 3.22) / (21.20 - 3.22)
        r_b = 0.80 + t * (0.45 - 0.80) + 0.025
        mb.add_cylinder_y(sx, sz, y_band, y_band + 0.14, r_b, r_b, segs=10, mat_key="WroughtIron", smooth=False)
    mb.add_cylinder_y(sx, sz, 21.20, 21.52, 0.47, 0.54, segs=10, mat_key="RedBrickDark", smooth=False)
    mb.add_cylinder_y(sx, sz, 21.52, 21.84, 0.54, 0.62, segs=10, mat_key="WhiteGranite", smooth=False)
    mb.add_cylinder_y(sx, sz, 21.84, 22.18, 0.62, 0.66, segs=10, mat_key="RedBrick", smooth=False)
    mb.add_cylinder_y(sx, sz, 22.18, 22.40, 0.68, 0.68, segs=10, mat_key="WroughtIron", smooth=False)


def build_leg1_lower_stories(mb: GodotMeshBuilder) -> None:
    """4 lower stories (Y = 0..12m) supporting Leg 1 Through-Building Hall + north cliff smokestack."""
    mb.add_box(16.0, 32.55, 0.0, 3.0, -47.30, -40.70, "DarkGranite")
    mb.add_box(16.0, 32.55, 3.0, 11.446, -47.30, -40.70, "RedBrick")

    build_lower_story_facade_face(mb, "Z", -47.30, -1, 16.0, 32.0, n_bays=4)
    build_lower_story_facade_face(mb, "Z", -40.70, +1, 16.0, 32.0, n_bays=4)
    build_lower_story_facade_face(mb, "X", 16.0, -1, -47.30, -40.70, n_bays=2)
    build_boiler_smokestack(mb)


# =============================================================================
# LEG 2: DUAL-GROUND OPEN PLAZA (X=+32..+44, Z=-47.3..-22.0, Y=12.0m)
# =============================================================================

def build_leg2_deck_and_paving(mb: GodotMeshBuilder) -> None:
    """Plaza cantilevered slab (550mm edge), radial medallion at (+36,12,-44), 45-deg herringbone granite deck."""
    # Main 550mm cantilevered structural slab (Y = 11.45..11.995)
    mb.add_box(32.0, 44.0, 11.45, 11.995, -47.30, -22.00, "AshlarGranite")

    # Molded cantilevered slab edge fascia band
    mb.add_box(32.00, 44.04, 11.86, 12.000, -47.34, -47.26, "WhiteGranite")
    mb.add_box(43.96, 44.04, 11.86, 12.000, -47.34, -21.96, "WhiteGranite")
    mb.add_box(31.96, 44.04, 11.86, 12.000, -22.04, -21.96, "WhiteGranite")
    mb.add_box(31.96, 32.04, 11.86, 12.000, -40.70, -21.96, "WhiteGranite")

    # Dark mortar paving sub-layer (flush top at 11.994)
    mb.add_top_quad(32.05, 43.95, 11.990, -47.25, -22.05, "DarkGranite")

    # 1. Radial flagstone medallion centered at (+36.0, 12.0, -44.0), top strictly Y = 12.005m
    mcx, mcz = 36.0, -44.0
    mb.add_ring_annulus_y(mcx, mcz, 12.005, 0.01, 0.44, segs=16, mat_key="WhiteGranite")
    mb.add_ring_annulus_y(mcx, mcz, 12.008, 0.01, 0.16, segs=12, mat_key="BrassTrim")
    rings = [
        (0.46, 0.50, "BrassTrim"),
        (0.51, 1.12, "DarkGranite"),
        (1.13, 1.17, "BrassTrim"),
        (1.18, 1.88, "AshlarGranite"),
        (1.89, 1.93, "BrassTrim"),
        (1.94, 2.52, "WhiteGranite"),
        (2.53, 2.58, "BrassTrim"),
    ]
    for r0, r1, mk in rings:
        mb.add_ring_annulus_y(mcx, mcz, 11.999, r0, r1, segs=20, mat_key=mk)

    # 8 radial brass compass-star ribs (top-only quads, 2 tris each)
    for i in range(8):
        ang = i * math.pi * 0.25
        r_mid = 1.50
        rcx = mcx + r_mid * math.cos(ang)
        rcz = mcz + r_mid * math.sin(ang)
        mb.add_top_quad_rot_y(rcx, 12.002, rcz, 2.08, 0.038, ang, "BrassTrim")

    # 2. 45-degree herringbone granite deck across Leg 2 (flush top-only quads, strictly Y = 11.9995m <= 12.000m)
    step = 1.28
    gx = 33.30
    col_i = 0
    while gx <= 42.80:
        gz = -46.00
        row_j = 0
        while gz <= -22.85:
            if math.hypot(gx - mcx, gz - mcz) > 2.90:
                ang = math.pi * 0.25 if ((col_i + row_j) % 2 == 0) else -math.pi * 0.25
                mat_k = "AshlarGranite" if ((col_i + row_j) % 3 != 0) else "WhiteGranite"
                mb.add_top_quad_rot_y(gx, 11.995, gz, 1.18, 0.54, ang, mat_k)
            gz += step
            row_j += 1
        gx += step
        col_i += 1


def build_leg2_corbels_and_lower_facade(mb: GodotMeshBuilder) -> None:
    """4-story masonry facade dropping Y=0..12m inset 550mm under cantilevered slab + 44 granite corbels."""
    mb.add_box(32.55, 43.45, 0.0, 3.0, -46.75, -22.55, "DarkGranite")
    mb.add_box(32.55, 43.45, 3.0, 11.446, -46.75, -22.55, "RedBrick")

    build_lower_story_facade_face(mb, "X", 43.45, +1, -46.75, -22.55, n_bays=6)
    build_lower_story_facade_face(mb, "Z", -46.75, -1, 32.55, 43.45, n_bays=3)
    build_lower_story_facade_face(mb, "Z", -22.55, +1, 32.55, 43.45, n_bays=3)
    build_lower_story_facade_face(mb, "X", 32.55, -1, -40.70, -22.55, n_bays=4)

    # Exactly 44 sculpted stepped granite corbels (17 East + 7 North + 7 South + 13 West = 44)
    def add_corbel_x(x_wall: float, out_dir: int, cz: float) -> None:
        for y0, y1, proj in ((11.18, 11.45, 0.54), (10.72, 11.18, 0.28)):
            x0 = x_wall if out_dir > 0 else x_wall - proj
            x1 = x_wall + proj if out_dir > 0 else x_wall
            mb.add_box(x0, x1, y0, y1, cz - 0.13, cz + 0.13, "WhiteGranite")

    def add_corbel_z(z_wall: float, out_dir: int, cx: float) -> None:
        for y0, y1, proj in ((11.18, 11.45, 0.54), (10.72, 11.18, 0.28)):
            z0 = z_wall if out_dir > 0 else z_wall - proj
            z1 = z_wall + proj if out_dir > 0 else z_wall
            mb.add_box(cx - 0.13, cx + 0.13, y0, y1, z0, z1, "WhiteGranite")

    corbel_count = 0
    for i in range(17):
        add_corbel_x(43.45, +1, -46.40 + i * (23.50 / 16.0))
        corbel_count += 1
    for i in range(7):
        add_corbel_z(-46.75, -1, 33.10 + i * (9.80 / 6.0))
        corbel_count += 1
    for i in range(7):
        add_corbel_z(-22.55, +1, 33.10 + i * (9.80 / 6.0))
        corbel_count += 1
    for i in range(13):
        add_corbel_x(32.55, -1, -40.10 + i * (17.20 / 12.0))
        corbel_count += 1

    assert corbel_count == 44, f"Expected 44 corbels, got {corbel_count}"


def add_baluster_run(
    mb: GodotMeshBuilder,
    p0: tuple[float, float],
    p1: tuple[float, float],
    base_y: float = 12.0,
) -> None:
    """1.15m tall turned stone baluster parapet run from (x0, z0) to (x1, z1)."""
    x0, z0 = p0
    x1, z1 = p1
    dx, dz = x1 - x0, z1 - z0
    length = math.hypot(dx, dz)
    if length < 0.20:
        return
    ang = math.atan2(-dz, dx)
    cx, cz = 0.5 * (x0 + x1), 0.5 * (z0 + z1)

    mb.add_rot_y_box(cx, base_y, base_y + 0.22, cz, length, 0.36, ang, "AshlarGranite")
    mb.add_rot_y_box(cx, base_y + 0.22, base_y + 0.28, cz, length, 0.30, ang, "WhiteGranite")
    mb.add_rot_y_box(cx, base_y + 0.98, base_y + 1.15, cz, length, 0.38, ang, "WhiteGranite")

    # Single-piece smooth-shaded turned vase-profiled stone balusters
    bal_profile = [
        (base_y + 0.28, 0.086),
        (base_y + 0.54, 0.094),
        (base_y + 0.80, 0.056),
        (base_y + 0.98, 0.084),
    ]
    n_bal = max(1, int(round((length - 0.30) / 0.54)))
    for i in range(n_bal):
        t = (i + 0.5) / n_bal
        mb.add_lathe_y(x0 + dx * t, z0 + dz * t, bal_profile, segs=6, mat_key="WhiteGranite", smooth=True, rot_y=(i % 3) * (math.pi / 9.0))


def add_parapet_pier(mb: GodotMeshBuilder, cx: float, cz: float, top_y: float = 13.26) -> None:
    """Square ashlar/granite parapet newel pier."""
    mb.add_box(cx - 0.24, cx + 0.24, 12.00, 12.24, cz - 0.24, cz + 0.24, "DarkGranite")
    mb.add_box(cx - 0.21, cx + 0.21, 12.24, top_y - 0.12, cz - 0.21, cz + 0.21, "AshlarGranite")
    mb.add_box(cx - 0.25, cx + 0.25, top_y - 0.12, top_y, cz - 0.25, cz + 0.25, "WhiteGranite")


def build_leg2_parapet_and_lamps(mb: GodotMeshBuilder) -> None:
    """1.15m turned stone baluster parapet (leaving X=+33..+39 open at Z=-22) + 6 lamp piers (Y_max <= 15.70m)."""
    z_n = -47.08
    z_s = -22.22
    x_e = 43.78
    x_w = 32.22

    # North parapet: X = 32.22..43.78
    n_pts = [32.22, 36.08, 39.93, 43.78]
    for i in range(len(n_pts) - 1):
        add_baluster_run(mb, (n_pts[i] + 0.22, z_n), (n_pts[i + 1] - 0.22, z_n))
    for px in n_pts[1:-1]:
        add_parapet_pier(mb, px, z_n)

    # East parapet: Z = -47.08..-22.22
    e_pts = [-47.08, -42.94, -38.80, -34.65, -30.51, -26.36, -22.22]
    for i in range(len(e_pts) - 1):
        add_baluster_run(mb, (x_e, e_pts[i] + 0.22), (x_e, e_pts[i + 1] - 0.22))
    for pz in e_pts[1:-1]:
        if abs(pz - (-34.65)) > 0.1:
            add_parapet_pier(mb, x_e, pz)

    # West parapet (south of Leg 1 hall): Z = -40.70..-22.22
    w_pts = [-40.70, -36.08, -31.46, -26.84, -22.22]
    for i in range(len(w_pts) - 1):
        add_baluster_run(mb, (x_w, w_pts[i] + 0.22), (x_w, w_pts[i + 1] - 0.22))
    for pz in w_pts[:-1]:
        add_parapet_pier(mb, x_w, pz)

    # South parapet: LEAVE X in [+33.0, +39.0] COMPLETELY OPEN for S6!
    add_parapet_pier(mb, 32.75, z_s)
    add_baluster_run(mb, (39.44, z_s), (43.56, z_s))

    # 6 cast-iron corner/gateway lamp piers strictly Y_max <= 15.70m (actual peak = 15.62m)
    lamp_piers = [
        (32.22, z_n),    # 1. NW corner
        (43.78, z_n),    # 2. NE corner
        (43.78, -34.65), # 3. East mid-plaza
        (43.78, z_s),    # 4. SE corner
        (39.22, z_s),    # 5. S6 east gate pier
        (32.22, z_s),    # 6. S6 west gate pier
    ]
    for lx, lz in lamp_piers:
        add_parapet_pier(mb, lx, lz, top_y=13.30)
        mb.add_cylinder_y(lx, lz, 13.30, 13.62, 0.19, 0.13, segs=8, mat_key="WroughtIron", smooth=True)
        mb.add_cylinder_y(lx, lz, 13.62, 14.84, 0.085, 0.062, segs=8, mat_key="WroughtIron", smooth=True)
        mb.add_cylinder_y(lx, lz, 14.84, 14.96, 0.14, 0.18, segs=8, mat_key="BrassTrim", smooth=True)
        mb.add_sphere(lx, 15.20, lz, 0.21, u_segs=10, v_segs=6, mat_key="OpalLampGlow", smooth=True)
        for k in range(4):
            a = k * math.pi * 0.5 + math.pi * 0.25
            rx = lx + 0.21 * math.cos(a)
            rz = lz + 0.21 * math.sin(a)
            mb.add_bar((rx, 14.96, rz), (rx, 15.42, rz), 0.022, "WroughtIron")
        mb.add_cylinder_y(lx, lz, 15.40, 15.52, 0.25, 0.08, segs=8, mat_key="WroughtIron", smooth=True)
        mb.add_cylinder_y(lx, lz, 15.52, 15.62, 0.05, 0.008, segs=6, mat_key="BrassTrim", smooth=True)


def build_nested_lower_roof(mb: GodotMeshBuilder) -> None:
    """Nested lower house with 2-segment concave xiaoqingwa (小青瓦) roof & upturned corner eaves (翘角).

    Footprint: X in [+25.10, +31.42], Z in [-40.20, -23.20], ridge strictly at Y=9.50m.
    """
    x0, x1 = 25.10, 31.42
    z0, z1 = -40.20, -23.20
    xc = 0.5 * (x0 + x1)
    y_eave = 7.55
    y_mid = 8.20
    y_ridge = 9.36
    x_mid_w = 0.5 * (x0 + xc)
    x_mid_e = 0.5 * (xc + x1)

    bx0, bx1 = x0 + 0.36, x1 - 0.36
    bz0, bz1 = z0 + 0.36, z1 - 0.36
    mb.add_box(bx0 - 0.12, bx1 + 0.12, 0.0, 1.15, bz0 - 0.12, bz1 + 0.12, "DarkGranite")
    mb.add_box(bx0 - 0.06, bx1 + 0.06, 1.15, 2.12, bz0 - 0.06, bz1 + 0.06, "AshlarGranite")
    mb.add_box(bx0 - 0.10, bx1 + 0.10, 2.12, 2.28, bz0 - 0.10, bz1 + 0.10, "WhiteGranite")
    mb.add_box(bx0, bx1, 2.28, y_eave, bz0, bz1, "AgedPlaster")

    for tz in (-39.84, -36.50, -33.20, -29.90, -26.60, -23.56):
        mb.add_box(bx0 - 0.06, bx1 + 0.06, 2.28, y_eave, tz - 0.11, tz + 0.11, "DarkTimber")
    for ty in (2.28, 4.85, 7.35):
        mb.add_box(bx0 - 0.08, bx1 + 0.08, ty - 0.10, ty + 0.10, bz0 - 0.08, bz1 + 0.08, "DarkTimber")

    for wz in (-38.15, -34.85, -31.55, -28.25, -25.05):
        for wy0, wy1 in ((3.10, 4.45), (5.55, 6.90)):
            wym = 0.5 * (wy0 + wy1)
            mb.add_box(bx0 - 0.040, bx0 + 0.004, wy0, wy1, wz - 0.54, wz + 0.54, "WarmWindowGlow")
            mb.add_box(bx0 - 0.098, bx0 + 0.008, wy0 - 0.06, wy0 + 0.04, wz - 0.60, wz + 0.60, "WhiteGranite")
            mb.add_box(bx0 - 0.095, bx0 + 0.012, wy1 - 0.04, wy1 + 0.06, wz - 0.60, wz + 0.60, "DarkTimber")
            mb.add_box(bx0 - 0.088, bx0 + 0.016, wy0, wy1, wz - 0.032, wz + 0.032, "DarkTimber")
            mb.add_box(bx0 - 0.085, bx0 + 0.020, wym - 0.032, wym + 0.032, wz - 0.54, wz + 0.54, "DarkTimber")
            mb.add_box(bx0 - 0.082, bx0 + 0.024, wy0 + 0.02, wy1 - 0.02, wz - 0.88, wz - 0.56, "TealCopper")
            mb.add_box(bx0 - 0.082, bx0 + 0.024, wy0 + 0.02, wy1 - 0.02, wz + 0.56, wz + 0.88, "TealCopper")
            mb.add_box(bx1, bx1 + 0.04, wy0, wy1, wz - 0.54, wz + 0.54, "DarkGlass")
            mb.add_box(bx1, bx1 + 0.08, wy0 - 0.06, wy0 + 0.04, wz - 0.60, wz + 0.60, "WhiteGranite")

    gable_pts = [
        (bx0, y_eave),
        (bx1, y_eave),
        (x_mid_e, y_mid - 0.14),
        (xc, y_ridge - 0.14),
        (x_mid_w, y_mid - 0.14),
    ]
    mb.add_prism_extrude_z(gable_pts, bz0, bz0 + 0.28, "AgedPlaster")
    mb.add_prism_extrude_z(gable_pts, bz1 - 0.28, bz1, "AgedPlaster")

    z_samples = [z0, z0 + 0.70, z0 + 1.80, z1 - 1.80, z1 - 0.70, z1]
    roof_thick = 0.14
    m_tile = mb._m_idx("RoofTileGrey")

    def _eave_upturn(zv: float) -> tuple[float, float]:
        d_end = min(zv - z0, z1 - zv)
        u = max(0.0, (1.80 - d_end) / 1.80)
        return (0.34 * u * u, 0.16 * u * u)

    def _build_slope_loft(side: int) -> None:
        x_eave_base = x0 if side < 0 else x1
        x_mid_base = x_mid_w if side < 0 else x_mid_e
        rings_top = []
        rings_bot = []
        for zv in z_samples:
            dy_up, dx_fl = _eave_upturn(zv)
            xe = x_eave_base + side * dx_fl
            ye = y_eave + dy_up
            xm = x_mid_base + side * (0.35 * dx_fl)
            ym = y_mid + 0.28 * dy_up
            xr = xc
            yr = y_ridge
            rings_top.append([
                mb.bm.verts.new(g2b(xe, ye + 0.06, zv)),
                mb.bm.verts.new(g2b(xm, ym, zv)),
                mb.bm.verts.new(g2b(xr, yr, zv)),
            ])
            rings_bot.append([
                mb.bm.verts.new(g2b(xe, ye - roof_thick + 0.06, zv)),
                mb.bm.verts.new(g2b(xm, ym - roof_thick, zv)),
                mb.bm.verts.new(g2b(xr, yr - roof_thick, zv)),
            ])
        for i in range(len(z_samples) - 1):
            for s in range(2):
                try:
                    ft = mb.bm.faces.new((rings_top[i][s], rings_top[i][s + 1], rings_top[i + 1][s + 1], rings_top[i + 1][s]))
                    fb = mb.bm.faces.new((rings_bot[i][s], rings_bot[i + 1][s], rings_bot[i + 1][s + 1], rings_bot[i][s + 1]))
                    ft.material_index = m_tile
                    fb.material_index = m_tile
                except ValueError:
                    pass
            try:
                fe = mb.bm.faces.new((rings_bot[i][0], rings_top[i][0], rings_top[i + 1][0], rings_bot[i + 1][0]))
                fe.material_index = m_tile
            except ValueError:
                pass
        for idx_end in (0, -1):
            for s in range(2):
                try:
                    fc = mb.bm.faces.new((rings_bot[idx_end][s], rings_bot[idx_end][s + 1], rings_top[idx_end][s + 1], rings_top[idx_end][s]))
                    fc.material_index = m_tile
                except ValueError:
                    pass

    _build_slope_loft(-1)
    _build_slope_loft(+1)

    mb.add_box(x0 - 0.10, x0 + 0.10, y_eave - 0.18, y_eave + 0.04, z0 + 1.60, z1 - 1.60, "DarkTimber")
    mb.add_box(x1 - 0.10, x1 + 0.10, y_eave - 0.18, y_eave + 0.04, z0 + 1.60, z1 - 1.60, "DarkTimber")
    for rf_i in range(11):
        rfz = z0 + 0.25 + rf_i * ((z1 - z0 - 0.50) / 10.0)
        dy_up, dx_fl = _eave_upturn(rfz)
        mb.add_box(x0 - 0.14 - dx_fl, bx0 + 0.05, y_eave - 0.24 + dy_up, y_eave - 0.12 + dy_up, rfz - 0.055, rfz + 0.055, "DarkTimber")
        mb.add_box(bx1 - 0.05, x1 + 0.14 + dx_fl, y_eave - 0.24 + dy_up, y_eave - 0.12 + dy_up, rfz - 0.055, rfz + 0.055, "DarkTimber")

    n_ribs = 8
    for i in range(n_ribs + 1):
        rz = z0 + 0.12 + i * ((z1 - z0 - 0.24) / n_ribs)
        dy_up, dx_fl = _eave_upturn(rz)
        rib_mat = "TealCopper" if (i % 2 == 0) else "RoofTileGrey"
        dy_r = 0.004 * (i % 4)
        th_r = 0.050 if (i % 2 == 0) else 0.044
        mb.add_bar((x0 + 0.02 - dx_fl, y_eave + 0.08 + dy_up + dy_r, rz), (x_mid_w - 0.35 * dx_fl, y_mid + 0.02 + 0.28 * dy_up + dy_r, rz), th_r, rib_mat)
        mb.add_bar((x_mid_w - 0.35 * dx_fl, y_mid + 0.02 + 0.28 * dy_up + dy_r, rz), (xc, y_ridge + 0.01 + dy_r, rz), th_r, rib_mat)
        mb.add_bar((x1 - 0.02 + dx_fl, y_eave + 0.08 + dy_up + dy_r, rz), (x_mid_e + 0.35 * dx_fl, y_mid + 0.02 + 0.28 * dy_up + dy_r, rz), th_r, rib_mat)
        mb.add_bar((x_mid_e + 0.35 * dx_fl, y_mid + 0.02 + 0.28 * dy_up + dy_r, rz), (xc, y_ridge + 0.01 + dy_r, rz), th_r, rib_mat)

    # Carved ceramic ridge beam strictly peaking at Y = 9.50m
    mb.add_box(xc - 0.11, xc + 0.11, y_ridge - 0.02, 9.50, z0 - 0.04, z1 + 0.04, "RoofTileDark")
    mb.add_box(xc - 0.15, xc + 0.15, y_ridge, 9.50, z0 - 0.08, z0 + 0.18, "WhiteGranite")
    mb.add_box(xc - 0.15, xc + 0.15, y_ridge, 9.50, z1 - 0.18, z1 + 0.08, "WhiteGranite")


# =============================================================================
# PLAZA PROPS (Kiosk, 3 Benches, Drainage Channels + 28 Cast-Iron Grates)
# =============================================================================

def build_octagonal_kiosk(mb: GodotMeshBuilder) -> None:
    """Octagonal granite bulletin/drinking-fountain kiosk at (+40.6, 12.0, -39.2), Y_max = 15.65m."""
    kx, kz = 40.6, -39.2
    rot_oct = math.pi / 8.0

    mb.add_cylinder_y(kx, kz, 12.00, 12.14, 1.15, 1.15, segs=8, rot_y=rot_oct, mat_key="DarkGranite")
    mb.add_cylinder_y(kx, kz, 12.14, 12.26, 1.00, 1.00, segs=8, rot_y=rot_oct, mat_key="WhiteGranite")
    mb.add_cylinder_y(kx, kz, 12.26, 14.34, 0.86, 0.86, segs=8, rot_y=rot_oct, mat_key="AshlarGranite")

    apothem = 0.86 * math.cos(math.pi / 8.0)
    # Bulletin notice boards on East, North, South faces
    mb.add_box(kx + apothem - 0.02, kx + apothem + 0.05, 12.95, 14.05, kz - 0.30, kz + 0.30, "BrassTrim")
    mb.add_box(kx + apothem + 0.02, kx + apothem + 0.06, 13.02, 13.98, kz - 0.24, kz + 0.24, "DarkTimber")
    mb.add_box(kx - 0.30, kx + 0.30, 12.95, 14.05, kz - apothem - 0.05, kz - apothem + 0.02, "BrassTrim")
    mb.add_box(kx - 0.24, kx + 0.24, 13.02, 13.98, kz - apothem - 0.06, kz - apothem - 0.02, "DarkTimber")
    mb.add_box(kx - 0.30, kx + 0.30, 12.95, 14.05, kz + apothem - 0.02, kz + apothem + 0.05, "BrassTrim")
    mb.add_box(kx - 0.24, kx + 0.24, 13.02, 13.98, kz + apothem + 0.02, kz + apothem + 0.06, "DarkTimber")

    # Drinking-fountain basin & brass spout on West face (-X)
    fx = kx - apothem
    mb.add_cylinder_y(fx - 0.16, kz, 12.26, 12.82, 0.14, 0.11, segs=6, mat_key="DarkGranite", smooth=True)
    mb.add_cylinder_y(fx - 0.18, kz, 12.82, 13.04, 0.22, 0.30, segs=8, mat_key="WhiteGranite", smooth=True)
    mb.add_cylinder_y(fx - 0.18, kz, 13.03, 13.05, 0.22, 0.22, segs=8, mat_key="DarkGlass")
    mb.add_box(fx - 0.06, fx + 0.02, 13.18, 13.52, kz - 0.16, kz + 0.16, "BrassTrim")
    mb.add_box(fx - 0.18, fx - 0.04, 13.30, 13.36, kz - 0.03, kz + 0.03, "BrassTrim")

    # Cornice, octagonal teal-copper roof, brass ribs, and finial peaking at Y = 15.65m
    mb.add_cylinder_y(kx, kz, 14.34, 14.54, 0.94, 1.06, segs=8, rot_y=rot_oct, mat_key="WhiteGranite")
    mb.add_cylinder_y(kx, kz, 14.54, 14.96, 1.04, 0.62, segs=8, rot_y=rot_oct, mat_key="TealCopper")
    mb.add_cylinder_y(kx, kz, 14.96, 15.32, 0.62, 0.16, segs=8, rot_y=rot_oct, mat_key="TealCopper")

    for i in range(8):
        a = rot_oct + i * math.pi * 0.25
        p_bot = (kx + 1.04 * math.cos(a), 14.55, kz + 1.04 * math.sin(a))
        p_mid = (kx + 0.62 * math.cos(a), 14.96, kz + 0.62 * math.sin(a))
        p_top = (kx + 0.16 * math.cos(a), 15.32, kz + 0.16 * math.sin(a))
        dw_rib = 0.002 * (i % 3)
        mb.add_bar(p_bot, p_mid, 0.030 + dw_rib, "BrassTrim")
        mb.add_bar(p_mid, p_top, 0.026 + dw_rib, "BrassTrim")

    mb.add_cylinder_y(kx, kz, 15.32, 15.46, 0.13, 0.06, segs=8, mat_key="BrassTrim", smooth=True)
    mb.add_cylinder_y(kx, kz, 15.46, 15.65, 0.055, 0.008, segs=8, mat_key="BrassTrim", smooth=True)


def add_bench(mb: GodotMeshBuilder, cx: float, cz: float, face_x_dir: int, length: float = 2.0) -> None:
    """Cast-iron & timber slat bench oriented along Z."""
    for dz in (-0.42 * length, 0.0, +0.42 * length):
        lz = cz + dz
        mb.add_box(cx - 0.25, cx - 0.19, 12.00, 12.46, lz - 0.03, lz + 0.03, "WroughtIron")
        mb.add_box(cx + 0.19, cx + 0.25, 12.00, 12.46, lz - 0.03, lz + 0.03, "WroughtIron")
        mb.add_box(cx - 0.26, cx + 0.26, 12.40, 12.46, lz - 0.03, lz + 0.03, "WroughtIron")
        x_back_bot = cx - face_x_dir * 0.21
        x_back_top = cx - face_x_dir * 0.30
        mb.add_bar((x_back_bot, 12.44, lz), (x_back_top, 12.90, lz), 0.045, "WroughtIron")
        if abs(dz) > 0.1:
            mb.add_box(cx - 0.24, cx + 0.24, 12.60, 12.65, lz - 0.03, lz + 0.03, "WroughtIron")
            x_front = cx + face_x_dir * 0.21
            mb.add_box(x_front - 0.025, x_front + 0.025, 12.44, 12.64, lz - 0.025, lz + 0.025, "WroughtIron")

    for i in range(5):
        sx = cx - 0.20 + i * 0.10
        mb.add_box(sx - 0.038, sx + 0.038, 12.46, 12.50, cz - 0.5 * length, cz + 0.5 * length, "DarkTimber")

    for i in range(4):
        t = (i + 0.5) / 4.0
        sy = 12.54 + t * 0.34
        sx = cx - face_x_dir * (0.21 + t * 0.085)
        mb.add_box(sx - 0.02, sx + 0.02, sy - 0.032, sy + 0.032, cz - 0.5 * length, cz + 0.5 * length, "DarkTimber")


def build_plaza_benches(mb: GodotMeshBuilder) -> None:
    """3 cast-iron & timber slat benches strictly clear of S6 clearance box."""
    add_bench(mb, 42.95, -43.50, face_x_dir=-1, length=2.0)
    add_bench(mb, 42.95, -29.80, face_x_dir=-1, length=2.0)
    add_bench(mb, 32.98, -37.50, face_x_dir=+1, length=2.0)


def build_drainage_channels_and_grates(mb: GodotMeshBuilder) -> None:
    """Recessed stone drainage channels with exactly 28 cast-iron grates (flush Y <= 12.000m)."""
    # Recessed granite channel troughs
    mb.add_top_quad(43.12, 43.48, 11.9985, -46.40, -22.90, "DarkGranite")
    mb.add_top_quad(32.52, 32.88, 11.9985, -40.20, -22.90, "DarkGranite")
    mb.add_top_quad(33.00, 43.00, 11.9985, -46.78, -46.42, "DarkGranite")

    def add_grate_z(cx: float, cz: float) -> None:
        # Dark recessed trough slot + cast-iron frame rails & 4 slotted bars (all top-only quads at Y <= 12.000)
        mb.add_top_quad(cx - 0.14, cx - 0.11, 12.000, cz - 0.34, cz + 0.34, "WroughtIron")
        mb.add_top_quad(cx + 0.11, cx + 0.14, 12.000, cz - 0.34, cz + 0.34, "WroughtIron")
        for k in range(4):
            bz = cz - 0.24 + k * 0.16
            mb.add_top_quad(cx - 0.11, cx + 0.11, 12.000, bz - 0.025, bz + 0.025, "WroughtIron")

    def add_grate_x(cx: float, cz: float) -> None:
        mb.add_top_quad(cx - 0.34, cx + 0.34, 12.000, cz - 0.14, cz - 0.11, "WroughtIron")
        mb.add_top_quad(cx - 0.34, cx + 0.34, 12.000, cz + 0.11, cz + 0.14, "WroughtIron")
        for k in range(4):
            bx = cx - 0.24 + k * 0.16
            mb.add_top_quad(bx - 0.025, bx + 0.025, 12.000, cz - 0.11, cz + 0.11, "WroughtIron")

    grate_count = 0
    for i in range(14):
        add_grate_z(43.30, -45.80 + i * (22.30 / 13.0))
        grate_count += 1
    for i in range(10):
        add_grate_z(32.70, -39.60 + i * (16.10 / 9.0))
        grate_count += 1
    for i in range(4):
        add_grate_x(34.20 + i * (7.60 / 3.0), -46.60)
        grate_count += 1

    assert grate_count == 28, f"Expected 28 cast-iron grates, got {grate_count}"


# =============================================================================
# COLLIDERS (-colonly)
# =============================================================================

def build_colliders(collection: bpy.types.Collection) -> list[bpy.types.Object]:
    """Build Godot -colonly collision meshes (continuous floor, hall walls/ceiling, parapets, props)."""
    col_objs = []

    cb_floor = GodotMeshBuilder("Col_Floor-colonly")
    cb_floor.add_box(16.0, 32.0, 11.60, 12.000, -46.70, -41.30)
    cb_floor.add_box(16.0, 18.4, 11.60, 12.000, -41.30, -39.50)  # S4->S5 portal threshold floor bridge
    cb_floor.add_box(32.0, 44.0, 11.60, 12.000, -47.30, -22.00)
    col_objs.append(cb_floor.finalize(collection, box_uv=False))

    cb_hall = GodotMeshBuilder("Col_HallWallsCeiling-colonly")
    cb_hall.add_box(16.0, 32.0, 12.00, 17.65, -47.30, -46.70)
    # South wall opens cleanly across X in [14.0, 18.25], Y in [12.0, 15.80] (3.80m headroom >= 2.6m)
    cb_hall.add_box(18.25, 32.0, 12.00, 17.65, -41.30, -40.70)
    cb_hall.add_box(16.0, 18.25, 15.80, 17.65, -41.30, -40.70)
    cb_hall.add_box(16.0, 32.0, 17.20, 18.28, -47.30, -40.70)
    col_objs.append(cb_hall.finalize(collection, box_uv=False))

    cb_parapet = GodotMeshBuilder("Col_Parapets-colonly")
    cb_parapet.add_box(32.0, 44.0, 12.00, 13.15, -47.30, -46.86)
    cb_parapet.add_box(43.56, 44.0, 12.00, 13.15, -47.30, -22.00)
    cb_parapet.add_box(32.0, 32.44, 12.00, 13.15, -40.70, -22.00)
    cb_parapet.add_box(32.0, 33.00, 12.00, 13.15, -22.44, -22.00)
    cb_parapet.add_box(39.00, 44.0, 12.00, 13.15, -22.44, -22.00)
    col_objs.append(cb_parapet.finalize(collection, box_uv=False))

    cb_props = GodotMeshBuilder("Col_Props-colonly")
    cb_props.add_box(39.45, 41.75, 12.00, 15.65, -40.35, -38.05)
    cb_props.add_box(42.65, 43.30, 12.00, 12.92, -44.50, -42.50)
    cb_props.add_box(42.65, 43.30, 12.00, 12.92, -30.80, -28.80)
    cb_props.add_box(32.65, 33.30, 12.00, 12.92, -38.50, -36.50)
    col_objs.append(cb_props.finalize(collection, box_uv=False))

    return col_objs


# =============================================================================
# VERIFICATION HELPERS
# =============================================================================

def verify_s6_clearance(objs: list[bpy.types.Object]) -> tuple[int, list[str]]:
    """Verify ZERO geometry (triangle AABB overlap) inside S6 box:
    Godot X in [33.0, 39.0], Y in [12.001, 16.0], Z in [-34.0, -24.0].
    """
    bmin = Vector((33.0, 12.001, -34.0))
    bmax = Vector((39.0, 16.0, -24.0))
    violations = 0
    details = []
    for obj in objs:
        mesh = obj.data
        mesh.calc_loop_triangles()
        verts_g = [b2g(obj.matrix_world @ v.co) for v in mesh.vertices]
        for tri in mesh.loop_triangles:
            p0, p1, p2 = verts_g[tri.vertices[0]], verts_g[tri.vertices[1]], verts_g[tri.vertices[2]]
            tmin = Vector((min(p0.x, p1.x, p2.x), min(p0.y, p1.y, p2.y), min(p0.z, p1.z, p2.z)))
            tmax = Vector((max(p0.x, p1.x, p2.x), max(p0.y, p1.y, p2.y), max(p0.z, p1.z, p2.z)))
            if (
                tmax.x >= bmin.x and tmin.x <= bmax.x
                and tmax.y >= bmin.y and tmin.y <= bmax.y
                and tmax.z >= bmin.z and tmin.z <= bmax.z
            ):
                violations += 1
                if len(details) < 10:
                    details.append(f"{obj.name}: tri AABB [{tmin.x:.3f}..{tmax.x:.3f}, {tmin.y:.3f}..{tmax.y:.3f}, {tmin.z:.3f}..{tmax.z:.3f}]")
    return violations, details


def main() -> None:
    clear_scene()
    mats = create_materials()
    col = bpy.context.scene.collection

    mb = GodotMeshBuilder("KuixingPlaza", mats)

    # Leg 1: Through-Building Hall (X=+16..+32, Z=-44, FFL Y=12.0m)
    build_leg1_floor(mb)
    build_leg1_walls_and_bays(mb)
    build_leg1_vault_beams_and_tierods(mb)
    build_leg1_interior_fixtures(mb)
    build_leg1_lower_stories(mb)

    # Leg 2: Dual-Ground Open Plaza (X=+32..+44, Z=-47.3..-22.0, Y=12.0m)
    build_leg2_deck_and_paving(mb)
    build_leg2_corbels_and_lower_facade(mb)
    build_leg2_parapet_and_lamps(mb)
    build_nested_lower_roof(mb)

    # Plaza Props
    build_octagonal_kiosk(mb)
    build_plaza_benches(mb)
    build_drainage_channels_and_grates(mb)

    visual_obj = mb.finalize(col, box_uv=True)
    col_objs = build_colliders(col)
    all_objs = [visual_obj] + col_objs

    used_mats = {m for m in visual_obj.data.materials if m is not None}
    for m in list(bpy.data.materials):
        if m not in used_mats:
            bpy.data.materials.remove(m)

    total_verts = 0
    total_tris = 0
    visual_tris = 0
    g_min = Vector((1e9, 1e9, 1e9))
    g_max = Vector((-1e9, -1e9, -1e9))
    leg2_max_y = -1e9
    for obj in all_objs:
        mesh = obj.data
        mesh.calc_loop_triangles()
        nt = len(mesh.loop_triangles)
        total_tris += nt
        if obj is visual_obj:
            visual_tris = nt
        total_verts += len(mesh.vertices)
        for v in mesh.vertices:
            gv = b2g(obj.matrix_world @ v.co)
            for i in range(3):
                g_min[i] = min(g_min[i], gv[i])
                g_max[i] = max(g_max[i], gv[i])
            if gv.x >= 32.01:
                leg2_max_y = max(leg2_max_y, gv.y)

    s6_violations, s6_details = verify_s6_clearance(all_objs)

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

    print("=== KuixingPlaza.glb Build & Verification Report ===")
    print(f"Output:         {OUTPUT_PATH}")
    print(f"Nodes:          {len(all_objs)} ({', '.join(o.name for o in all_objs)})")
    print(f"Materials:      {len(visual_obj.data.materials)} | UV Layers: {len(visual_obj.data.uv_layers)}")
    print(f"Vertices:       {total_verts} | Total Triangles: {total_tris} (Visual: {visual_tris}, Colliders: {total_tris - visual_tris})")
    print(f"Godot BBox:     X[{g_min.x:.3f}, {g_max.x:.3f}] Y[{g_min.y:.3f}, {g_max.y:.3f}] Z[{g_min.z:.3f}, {g_max.z:.3f}]")
    print(f"Leg 2 Max Y:    {leg2_max_y:.3f}m (limit <= 15.70m): {'PASS' if leg2_max_y <= 15.70 else 'FAIL'}")
    print(f"S6 Clearance:   {s6_violations} overlaps: {'PASS' if s6_violations == 0 else 'FAIL'}")
    for d in s6_details:
        print(f"  [S6 VIOLATION] {d}")
    print(f"File Size:      {size_bytes} bytes ({size_kb:.1f} KB / {size_mb:.3f} MB) | < 1.7 MB: {'PASS' if size_mb < 1.7 else 'FAIL'}")

    if s6_violations > 0:
        raise RuntimeError(f"S6 clearance lock violated ({s6_violations} triangles)")
    if leg2_max_y > 15.70:
        raise RuntimeError(f"Leg 2 max Y {leg2_max_y:.3f}m exceeds 15.70m limit")
    if size_mb >= 2.0:
        raise RuntimeError(f"GLB size {size_mb:.3f} MB exceeds 2.0 MB limit")


if __name__ == "__main__":
    main()
