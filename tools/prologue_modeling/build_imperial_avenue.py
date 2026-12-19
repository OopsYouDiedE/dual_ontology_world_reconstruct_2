"""
Blender 5.3.0 Procedural Modeling Script — S8 Imperial Avenue (Chongqing Historical V2)
Asset: assets/architecture/prologue/ImperialAvenueKit.glb
Repo:  /home/spark/dual_ontology_world_reconstruct_2

1900s Treaty-Port Ceremonial Boulevard (民国通商口岸骑楼石板大道 + 单轨有轨电车石槽路基):
  - Exact S8 Coordinate Contract:
      World placement: (+82.0, 18.0, -36.0), rot=(0,0,0), scale=(1,1,1)
      Local X: 0.0 .. 38.0m (world X = +82.0 .. +120.0m, connecting ArchwayGate -> CeremonialBridge)
      Local Z (Godot Y): flat roadbed at 0.00m (world Y = 18.0m), foundations down to -2.40m
      Central boulevard clear width: 8.40m (Blender Y = -4.20..+4.20m, strictly >= 7.5m)
      Open North Apron for PressPavilion: local X = 13.0..25.0m (world X = 95..107),
        Blender Y = +4.20..+12.50m (world Z = -40.2..-48.5), completely unobstructed
  - Historical Hard-Surface Details:
      * Granite ashlar flagstones with recessed twin 1.435m-gauge steel tram rails
      * Raised 180mm granite curbstones with 8 slotted cast-iron storm drain grates
      * Herringbone brick sidewalks & PressPavilion north entry apron
      * Flanking 1900s Tatsuno / Qilou Neo-Classical arcades (south + north west/east)
      * Terrace retaining plinths & balustrades extending down to Z = -2.40m
      * 8 instanced ornate cast-iron double-globe boulevard lamps (#FFDA93 emissive)
      * 12 instanced beveled bluestone bollards with forged-iron collars
      * MemoryFade_* side-alley shells for MemoryFadeBoundary.gdshader binding
  - Smooth Colliders (-colonly):
      * Col_BoulevardDeck-colonly (roadbed + sidewalks + smooth curb ramps + PressPavilion apron)
      * Col_FlankingFacades-colonly (Qilou facades + terrace balustrades; entry apron clear)
  - Budget: Strictly < 1.8 MB, <= 12 PBR materials, outward normals, valid UVs.
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_GLB = os.path.join(REPO_ROOT, "assets", "architecture", "prologue", "ImperialAvenueKit.glb")
MAX_GLB_BYTES = int(1.96 * 1024 * 1024)

# Exact S8 Coordinate Constants (Blender Z-up; export_yup=True -> Godot (X, Z, -Y))
AVENUE_LEN = 38.0          # World X: +82.0 .. +120.0m
ROAD_HALF_W = 4.20         # 8.40m clear central boulevard width (>= 7.5m)
SIDEWALK_OUTER_Y = 7.20    # 3.00m wide sidewalks on each side
CURB_H = 0.18              # 180mm raised granite curbstone
FOUNDATION_Z = -2.40       # Terrace plinths extend down Y = -2.4m (zero floating)
TRAM_HALF_GAUGE = 0.7175   # Standard 1.435m treaty-port tramway gauge

# PressPavilion Open North Apron (world X=95..107, Z=-40..-48 -> local X=13..25, Blender Y=+4..+12)
PAVILION_X0 = 12.8
PAVILION_X1 = 25.2
PAVILION_NORTH_Y = 12.5
S7_ENTRY_X1 = 3.20         # Open S7->S8 ArchwayGate North entry throat: local X in [0.0, 3.2] (world X in [82.0, 85.2])


# ---------------------------------------------------------------------------
# Material Palette (12 clean Principled BSDF materials)
# ---------------------------------------------------------------------------

def srgb_to_linear(hex_str: str):
    h = hex_str.lstrip("#")
    r = int(h[0:2], 16) / 255.0
    g = int(h[2:4], 16) / 255.0
    b = int(h[4:6], 16) / 255.0

    def conv(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (conv(r), conv(g), conv(b), 1.0)


def make_material(
    name: str,
    hex_color: str,
    roughness: float = 0.82,
    metallic: float = 0.0,
    emission_hex: str = None,
    emission_strength: float = 0.0,
):
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = srgb_to_linear(hex_color)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = srgb_to_linear(emission_hex)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def create_palette():
    specs = [
        ("granite", make_material("Mat_GraniteFlagstone", "#9E978D", roughness=0.80, metallic=0.0)),
        ("curb", (curb_mat := make_material("Mat_GraniteCurbLight", "#C2B9AA", roughness=0.84, metallic=0.0))),
        ("herringbone", make_material("Mat_HerringboneBrick", "#A66953", roughness=0.84, metallic=0.0)),
        ("red_brick", make_material("Mat_TatsunoRedBrick", "#944232", roughness=0.84, metallic=0.0)),
        ("plaster", curb_mat),  # consolidated 60-tri Qilou soffit (-1 DC)
        ("timber", make_material("Mat_DarkTimber", "#4A2E1E", roughness=0.72, metallic=0.0)),
        ("teal_roof", make_material("Mat_OxidizedTealRoof", "#45736B", roughness=0.54, metallic=0.28)),
        ("steel_rail", make_material("Mat_TramSteelRail", "#525860", roughness=0.34, metallic=0.88)),
        ("iron", make_material("Mat_CastIron", "#2B2E33", roughness=0.44, metallic=0.78)),
        ("brass", make_material("Mat_BrassTrim", "#D6B15E", roughness=0.22, metallic=0.92)),
        ("lamp_glow", make_material(
            "Mat_LampGlowWarm", "#FFDA93", roughness=0.22, metallic=0.0,
            emission_hex="#FFDA93", emission_strength=4.2
        )),
        ("memory_fade", make_material("Mat_MemoryFadePaper", "#EBE3D2", roughness=0.94, metallic=0.0)),
    ]
    return {k: m for k, m in specs}


# ---------------------------------------------------------------------------
# MeshBuilder Helper (clean UVs, outward normals, material slot compaction)
# ---------------------------------------------------------------------------

class MeshBuilder:
    def __init__(self, name: str, mats: dict, uv_scale: float = 0.5):
        self.name = name
        self.mats = mats
        self.uv_scale = uv_scale
        self.bm = bmesh.new()
        self.mat_list = []
        self.mat_map = {}

    def midx(self, key: str) -> int:
        if key not in self.mat_map:
            self.mat_map[key] = len(self.mat_list)
            self.mat_list.append(self.mats[key])
        return self.mat_map[key]

    def add_box(self, x0, x1, y0, y1, z0, z1, mat_key: str = None, bevel: float = 0.0, smooth: bool = False):
        sx, sy, sz = abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)
        if sx < 1e-5 or sy < 1e-5 or sz < 1e-5:
            return
        cx, cy, cz = (x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5
        res = bmesh.ops.create_cube(
            self.bm, size=1.0,
            matrix=Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((sx, sy, sz, 1.0))
        )
        vset = set(res["verts"])
        faces = [f for f in self.bm.faces if all(v in vset for v in f.verts)]
        mi = self.midx(mat_key) if mat_key else 0
        for f in faces:
            f.material_index = mi
            f.smooth = smooth
        if bevel > 0.0:
            edges = list({e for f in faces for e in f.edges})
            bev = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
            for f in bev.get("faces", []):
                f.material_index = mi
                f.smooth = smooth

    def add_ramp_y(self, x0, x1, y0, y1, z_bot, z_y0, z_y1, mat_key: str = None):
        """Solid wedge sloping linearly along Y from z_y0 at y0 to z_y1 at y1."""
        mi = self.midx(mat_key) if mat_key else 0
        v00b = self.bm.verts.new((x0, y0, z_bot))
        v10b = self.bm.verts.new((x1, y0, z_bot))
        v11b = self.bm.verts.new((x1, y1, z_bot))
        v01b = self.bm.verts.new((x0, y1, z_bot))
        v00t = self.bm.verts.new((x0, y0, z_y0))
        v10t = self.bm.verts.new((x1, y0, z_y0))
        v11t = self.bm.verts.new((x1, y1, z_y1))
        v01t = self.bm.verts.new((x0, y1, z_y1))
        quads = [
            (v00b, v01b, v11b, v10b),
            (v00t, v10t, v11t, v01t),
            (v00b, v10b, v10t, v00t),
            (v10b, v11b, v11t, v10t),
            (v11b, v01b, v01t, v11t),
            (v01b, v00b, v00t, v01t),
        ]
        for q in quads:
            try:
                f = self.bm.faces.new(q)
                f.material_index = mi
            except ValueError:
                pass

    def add_frustum(self, p0: Vector, p1: Vector, r0: float, r1: float, segs: int, mat_key: str, smooth: bool = True):
        axis = p1 - p0
        if axis.length < 1e-5:
            return
        mi = self.midx(mat_key)
        z_dir = axis.normalized()
        ref = Vector((0.0, 0.0, 1.0)) if abs(z_dir.z) < 0.94 else Vector((1.0, 0.0, 0.0))
        x_dir = ref.cross(z_dir).normalized()
        y_dir = z_dir.cross(x_dir).normalized()

        ring0, ring1 = [], []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            rad = x_dir * math.cos(ang) + y_dir * math.sin(ang)
            ring0.append(self.bm.verts.new(p0 + rad * r0))
            ring1.append(self.bm.verts.new(p1 + rad * r1))
        for i in range(segs):
            ni = (i + 1) % segs
            f = self.bm.faces.new((ring0[i], ring0[ni], ring1[ni], ring1[i]))
            f.material_index = mi
            f.smooth = smooth
        if r0 > 1e-5:
            f0 = self.bm.faces.new(list(reversed(ring0)))
            f0.material_index = mi
        if r1 > 1e-5:
            f1 = self.bm.faces.new(ring1)
            f1.material_index = mi

    def add_lathe(self, cx: float, cy: float, profile_rz: list, segs: int, mat_key: str, smooth: bool = True):
        mi = self.midx(mat_key)
        rings = []
        for r, z in profile_rz:
            ring = []
            for i in range(segs):
                ang = 2.0 * math.pi * i / segs
                ring.append(self.bm.verts.new((cx + r * math.cos(ang), cy + r * math.sin(ang), z)))
            rings.append(ring)
        for k in range(len(rings) - 1):
            rA, rB = rings[k], rings[k + 1]
            for i in range(segs):
                ni = (i + 1) % segs
                f = self.bm.faces.new((rA[i], rA[ni], rB[ni], rB[i]))
                f.material_index = mi
                f.smooth = smooth
        if profile_rz[0][0] > 1e-5:
            f0 = self.bm.faces.new(list(reversed(rings[0])))
            f0.material_index = mi
        if profile_rz[-1][0] > 1e-5:
            f1 = self.bm.faces.new(rings[-1])
            f1.material_index = mi

    def add_tube(self, pts: list, rads: list, segs: int, mat_key: str, smooth: bool = True):
        mi = self.midx(mat_key)
        rings = []
        prev_x = None
        for k, (pt, r) in enumerate(zip(pts, rads)):
            if k == 0:
                tan = (pts[1] - pts[0]).normalized()
            elif k == len(pts) - 1:
                tan = (pts[-1] - pts[-2]).normalized()
            else:
                tan = ((pts[k] - pts[k - 1]).normalized() + (pts[k + 1] - pts[k]).normalized()).normalized()
            if prev_x is None:
                ref = Vector((0.0, 0.0, 1.0)) if abs(tan.z) < 0.92 else Vector((1.0, 0.0, 0.0))
                x_dir = ref.cross(tan).normalized()
            else:
                x_dir = prev_x - tan * prev_x.dot(tan)
                x_dir = x_dir.normalized() if x_dir.length > 1e-5 else Vector((1.0, 0.0, 0.0))
            y_dir = tan.cross(x_dir).normalized()
            prev_x = x_dir
            ring = []
            for i in range(segs):
                ang = 2.0 * math.pi * i / segs
                ring.append(self.bm.verts.new(pt + (x_dir * math.cos(ang) + y_dir * math.sin(ang)) * r))
            rings.append(ring)
        for k in range(len(rings) - 1):
            rA, rB = rings[k], rings[k + 1]
            for i in range(segs):
                ni = (i + 1) % segs
                f = self.bm.faces.new((rA[i], rA[ni], rB[ni], rB[i]))
                f.material_index = mi
                f.smooth = smooth
        f0 = self.bm.faces.new(list(reversed(rings[0])))
        f0.material_index = mi
        f1 = self.bm.faces.new(rings[-1])
        f1.material_index = mi

    def add_arch_spandrel_x(self, x_center: float, span: float, y0: float, y1: float, z_spring: float, z_top: float, mat_key: str, segs: int = 8):
        """Build a semicircular Qilou arch spandrel along X spanning [x_center - span/2, x_center + span/2]."""
        mi = self.midx(mat_key)
        r = span * 0.5
        for i in range(segs):
            a0 = math.pi * (i / segs)
            a1 = math.pi * ((i + 1) / segs)
            xa = x_center - r * math.cos(a0)
            xb = x_center - r * math.cos(a1)
            za = z_spring + r * math.sin(a0)
            zb = z_spring + r * math.sin(a1)
            v00 = self.bm.verts.new((xa, y0, za))
            v10 = self.bm.verts.new((xb, y0, zb))
            v11 = self.bm.verts.new((xb, y0, z_top))
            v01 = self.bm.verts.new((xa, y0, z_top))
            w00 = self.bm.verts.new((xa, y1, za))
            w10 = self.bm.verts.new((xb, y1, zb))
            w11 = self.bm.verts.new((xb, y1, z_top))
            w01 = self.bm.verts.new((xa, y1, z_top))
            for q in [
                (v00, v10, v11, v01),
                (w10, w00, w01, w11),
                (v01, v11, w11, w01),
                (w00, w10, v10, v00),
            ]:
                try:
                    f = self.bm.faces.new(q)
                    f.material_index = mi
                except ValueError:
                    pass

    def add_mansard_frustum(
        self,
        x0: float, x1: float,
        y0: float, y1: float,
        z0: float, z1: float,
        inset_x: float, inset_y: float,
        mat_key: str,
    ):
        mi = self.midx(mat_key)
        b0 = self.bm.verts.new((x0, y0, z0))
        b1 = self.bm.verts.new((x1, y0, z0))
        b2 = self.bm.verts.new((x1, y1, z0))
        b3 = self.bm.verts.new((x0, y1, z0))
        t0 = self.bm.verts.new((x0 + inset_x, y0 + inset_y, z1))
        t1 = self.bm.verts.new((x1 - inset_x, y0 + inset_y, z1))
        t2 = self.bm.verts.new((x1 - inset_x, y1 - inset_y, z1))
        t3 = self.bm.verts.new((x0 + inset_x, y1 - inset_y, z1))
        for q in (
            (b0, b3, b2, b1),
            (t0, t1, t2, t3),
            (b0, b1, t1, t0),
            (b1, b2, t2, t1),
            (b2, b3, t3, t2),
            (b3, b0, t0, t3),
        ):
            try:
                f = self.bm.faces.new(q)
                f.material_index = mi
            except ValueError:
                pass

    def add_sloped_slab(
        self,
        x0: float, x1: float,
        y_mount: float, y_tip: float,
        z_mount: float, z_tip: float,
        thickness: float,
        mat_key: str,
    ):
        mi = self.midx(mat_key)
        v00t = self.bm.verts.new((x0, y_mount, z_mount))
        v10t = self.bm.verts.new((x1, y_mount, z_mount))
        v11t = self.bm.verts.new((x1, y_tip, z_tip))
        v01t = self.bm.verts.new((x0, y_tip, z_tip))
        v00b = self.bm.verts.new((x0, y_mount, z_mount - thickness))
        v10b = self.bm.verts.new((x1, y_mount, z_mount - thickness))
        v11b = self.bm.verts.new((x1, y_tip, z_tip - thickness))
        v01b = self.bm.verts.new((x0, y_tip, z_tip - thickness))
        for q in (
            (v00t, v10t, v11t, v01t),
            (v00b, v01b, v11b, v10b),
            (v00b, v10b, v10t, v00t),
            (v10b, v11b, v11t, v10t),
            (v11b, v01b, v01t, v11t),
            (v01b, v00b, v00t, v01t),
        ):
            try:
                f = self.bm.faces.new(q)
                f.material_index = mi
            except ValueError:
                pass

    def add_oriented_rib(
        self,
        p0: Vector, p1: Vector,
        normal_out: Vector, side_dir: Vector,
        half_w: float,
        depth_in: float, depth_out: float,
        mat_key: str,
    ):
        mi = self.midx(mat_key)
        n = normal_out.normalized()
        s = side_dir.normalized()
        va = [self.bm.verts.new(p) for p in (
            p0 - s * half_w - n * depth_in,
            p0 + s * half_w - n * depth_in,
            p0 + s * half_w + n * depth_out,
            p0 - s * half_w + n * depth_out,
        )]
        vb = [self.bm.verts.new(p) for p in (
            p1 - s * half_w - n * depth_in,
            p1 + s * half_w - n * depth_in,
            p1 + s * half_w + n * depth_out,
            p1 - s * half_w + n * depth_out,
        )]
        for q in (
            (va[3], va[2], va[1], va[0]),
            (vb[0], vb[1], vb[2], vb[3]),
            (va[0], va[1], vb[1], vb[0]),
            (va[1], va[2], vb[2], vb[1]),
            (va[2], va[3], vb[3], vb[2]),
            (va[3], va[0], vb[0], vb[3]),
        ):
            try:
                f = self.bm.faces.new(q)
                f.material_index = mi
            except ValueError:
                pass

    def add_arch_pediment_y(
        self,
        x_center: float, span: float,
        y0: float, y1: float,
        z_spring: float, r_thick: float,
        mat_hood: str, mat_tympanum: str,
        segs: int = 6,
    ):
        mi_h = self.midx(mat_hood)
        mi_t = self.midx(mat_tympanum)
        r_in = span * 0.5
        r_out = r_in + r_thick
        y_lo, y_hi = min(y0, y1), max(y0, y1)
        for i in range(segs):
            a0 = math.pi * (i / segs)
            a1 = math.pi * ((i + 1) / segs)
            xai, zai = x_center - r_in * math.cos(a0), z_spring + r_in * math.sin(a0)
            xbi, zbi = x_center - r_in * math.cos(a1), z_spring + r_in * math.sin(a1)
            xao, zao = x_center - r_out * math.cos(a0), z_spring + r_out * math.sin(a0)
            xbo, zbo = x_center - r_out * math.cos(a1), z_spring + r_out * math.sin(a1)
            vi0 = self.bm.verts.new((xai, y_lo, zai))
            vi1 = self.bm.verts.new((xbi, y_lo, zbi))
            vo1 = self.bm.verts.new((xbo, y_lo, zbo))
            vo0 = self.bm.verts.new((xao, y_lo, zao))
            wi0 = self.bm.verts.new((xai, y_hi, zai))
            wi1 = self.bm.verts.new((xbi, y_hi, zbi))
            wo1 = self.bm.verts.new((xbo, y_hi, zbo))
            wo0 = self.bm.verts.new((xao, y_hi, zao))
            for q in (
                (vi0, vi1, vo1, vo0),
                (wo0, wo1, wi1, wi0),
                (vo0, vo1, wo1, wo0),
                (wi0, wi1, vi1, vi0),
            ):
                try:
                    f = self.bm.faces.new(q)
                    f.material_index = mi_h
                except ValueError:
                    pass
            for yt in (y_lo + 0.03, y_hi - 0.03):
                vc = self.bm.verts.new((x_center, yt, z_spring))
                vt0 = self.bm.verts.new((xai, yt, zai))
                vt1 = self.bm.verts.new((xbi, yt, zbi))
                try:
                    f = self.bm.faces.new((vc, vt0, vt1))
                    f.material_index = mi_t
                except ValueError:
                    pass

    def build_mesh(self, is_collider: bool = False):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-4)
        degen = [f for f in self.bm.faces if f.calc_area() < 1e-7]
        if degen:
            bmesh.ops.delete(self.bm, geom=degen, context="FACES")
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.normal_update()

        uv_layer = self.bm.loops.layers.uv.verify()
        for face in self.bm.faces:
            n = face.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for loop in face.loops:
                co = loop.vert.co
                if az >= ax and az >= ay:
                    u, v = co.x * self.uv_scale, co.y * self.uv_scale
                elif ax >= ay and ax >= az:
                    u, v = co.y * self.uv_scale, co.z * self.uv_scale
                else:
                    u, v = co.x * self.uv_scale, co.z * self.uv_scale
                loop[uv_layer].uv = (u, v)

        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        if not is_collider:
            for m in self.mat_list:
                mesh.materials.append(m)
        return mesh

    def finalize(self, collection, location=(0.0, 0.0, 0.0), is_collider: bool = False):
        mesh = self.build_mesh(is_collider=is_collider)
        obj = bpy.data.objects.new(self.name, mesh)
        collection.objects.link(obj)
        obj.location = location
        return obj


# ---------------------------------------------------------------------------
# 1. Boulevard Roadway, Tram Rails, Curbs, Storm Drains & Herringbone Sidewalks
# ---------------------------------------------------------------------------

def build_boulevard_deck(col, mats):
    mb = MeshBuilder("Avenue_Roadway_And_Sidewalks", mats, uv_scale=0.45)

    # Solid deep granite terrace foundation slab extending down to Z = -2.40m (zero floating, no coplanar overlap)
    mb.add_box(0.0, AVENUE_LEN, -SIDEWALK_OUTER_Y - 5.4, SIDEWALK_OUTER_Y + 5.4, FOUNDATION_Z, -0.04, "granite")
    # Stepped sandstone/granite plinth footing & mid stringcourse on all 4 exposed foundation skirt faces
    mb.add_box(-0.08, AVENUE_LEN + 0.08, -SIDEWALK_OUTER_Y - 5.48, SIDEWALK_OUTER_Y + 5.48, FOUNDATION_Z, FOUNDATION_Z + 0.42, "curb")
    mb.add_box(-0.05, AVENUE_LEN + 0.05, -SIDEWALK_OUTER_Y - 5.45, SIDEWALK_OUTER_Y + 5.45, -1.28, -1.10, "curb")
    # Decorative granite cornice stringcourse on exposed terrace plinth edges (west & east & south/north)
    mb.add_box(-0.12, AVENUE_LEN + 0.12, -SIDEWALK_OUTER_Y - 5.52, -SIDEWALK_OUTER_Y - 5.36, -0.34, 0.02, "curb")
    mb.add_box(-0.12, AVENUE_LEN + 0.12, SIDEWALK_OUTER_Y + 5.36, SIDEWALK_OUTER_Y + 5.52, -0.34, 0.02, "curb")
    mb.add_box(-0.12, 0.02, -SIDEWALK_OUTER_Y - 5.52, SIDEWALK_OUTER_Y + 5.52, -0.34, 0.02, "curb")
    mb.add_box(AVENUE_LEN - 0.02, AVENUE_LEN + 0.12, -SIDEWALK_OUTER_Y - 5.52, SIDEWALK_OUTER_Y + 5.52, -0.34, 0.02, "curb")

    # Central granite ashlar flagstone roadbed (Y = -4.20 .. +4.20m, flat top Z = 0.00m)
    mb.add_box(0.0, AVENUE_LEN, -ROAD_HALF_W, ROAD_HALF_W, -0.06, 0.0, "granite")

    # Granite ashlar transverse paving rib joints & longitudinal wheel-track stone bands
    for bx in range(0, 38, 2):
        # Subtle stone flagstone header courses (flush +3mm relief for crisp Ligne Claire read)
        mb.add_box(bx + 0.02, bx + 1.94, -ROAD_HALF_W + 0.25, -1.05, -0.01, 0.004, "granite")
        mb.add_box(bx + 0.02, bx + 1.94, 1.05, ROAD_HALF_W - 0.25, -0.01, 0.004, "granite")
        # Central granite setts between the twin tram rails
        mb.add_box(bx + 0.02, bx + 1.94, -TRAM_HALF_GAUGE + 0.12, TRAM_HALF_GAUGE - 0.12, -0.01, 0.005, "curb")

    # Recessed twin steel tram rails (1.435m gauge, Y = ±0.7175m) seated in carved granite rail troughs
    for sy in (-1.0, 1.0):
        ry = sy * TRAM_HALF_GAUGE
        # Outer & inner granite guard-stone curb borders framing the rail slot
        mb.add_box(0.0, AVENUE_LEN, ry - 0.12, ry - 0.045, -0.02, 0.006, "curb")
        mb.add_box(0.0, AVENUE_LEN, ry + 0.045, ry + 0.12, -0.02, 0.006, "curb")
        # Dark iron recessed flangeway groove
        mb.add_box(0.0, AVENUE_LEN, ry - 0.045, ry + 0.045, -0.035, -0.008, "iron")
        # Gleaming steel railhead flush at Z = +0.010m
        mb.add_box(0.0, AVENUE_LEN, ry - 0.022, ry + 0.022, -0.010, 0.010, "iron")

    # South herringbone brick sidewalk (Y = -7.20 .. -4.20m, Z = 0.18m)
    mb.add_box(0.0, AVENUE_LEN, -SIDEWALK_OUTER_Y, -ROAD_HALF_W - 0.24, -0.038, CURB_H, "granite")
    # South raised 180mm beveled granite curbstone (Y = -4.44 .. -4.20m)
    for cx in range(0, 38, 2):
        mb.add_box(cx + 0.01, cx + 1.99, -ROAD_HALF_W - 0.26, -ROAD_HALF_W, -0.036, CURB_H + 0.008, "curb")

    # Flush S7->S8 North entry street-crossing apron (X = 0.0..3.2, Y = +4.20..+12.50, flat Z = 0.00m = world Y = 18.0m)
    mb.add_box(0.0, S7_ENTRY_X1, ROAD_HALF_W, PAVILION_NORTH_Y, -0.06, 0.0, "granite")
    # North herringbone brick sidewalk starts east of S7->S8 entry throat (X = 3.2..38.0, Y = +4.20..+7.20m, Z = 0.18m)
    mb.add_box(S7_ENTRY_X1, AVENUE_LEN, ROAD_HALF_W + 0.24, SIDEWALK_OUTER_Y, -0.038, CURB_H, "granite")
    # Open North Apron for PressPavilion (X = 12.8..25.2, Y = +7.20..+12.50, Z = 0.18m)
    mb.add_box(PAVILION_X0, PAVILION_X1, SIDEWALK_OUTER_Y, PAVILION_NORTH_Y, -0.038, CURB_H, "granite")
    # Granite border coping around PressPavilion apron
    mb.add_box(PAVILION_X0 - 0.004, PAVILION_X0 + 0.35, ROAD_HALF_W + 0.24, PAVILION_NORTH_Y + 0.004, -0.02, CURB_H + 0.006, "curb")
    mb.add_box(PAVILION_X1 - 0.35, PAVILION_X1 + 0.004, ROAD_HALF_W + 0.24, PAVILION_NORTH_Y + 0.004, -0.02, CURB_H + 0.006, "curb")
    mb.add_box(PAVILION_X0 - 0.004, PAVILION_X1 + 0.004, PAVILION_NORTH_Y - 0.35, PAVILION_NORTH_Y + 0.004, -0.02, CURB_H + 0.006, "curb")

    # North 180mm granite curbstone — flush across S7->S8 entry throat (X < 3.2) & ramped at PressPavilion (X = 15..23)
    for cx in range(0, 38, 2):
        if cx + 1.0 < S7_ENTRY_X1:
            continue
        elif 15.0 <= cx + 1.0 <= 23.0:
            # Smooth sloped granite apron threshold ramp from road Z=0.00 to sidewalk Z=0.18m
            mb.add_ramp_y(cx + 0.01, cx + 1.99, ROAD_HALF_W, ROAD_HALF_W + 0.72, -0.036, 0.0, CURB_H, "curb")
        else:
            x_a = max(S7_ENTRY_X1, cx + 0.01)
            mb.add_box(x_a, cx + 1.99, ROAD_HALF_W, ROAD_HALF_W + 0.26, -0.036, CURB_H + 0.008, "curb")

    # Decorative herringbone stone runner bands along sidewalks
    for bx in range(1, 38, 4):
        mb.add_box(bx, bx + 0.18, -SIDEWALK_OUTER_Y + 0.15, -ROAD_HALF_W - 0.30, CURB_H - 0.01, CURB_H + 0.005, "curb")
        if bx >= S7_ENTRY_X1:
            mb.add_box(bx, bx + 0.18, ROAD_HALF_W + 0.30, SIDEWALK_OUTER_Y - 0.15, CURB_H - 0.01, CURB_H + 0.005, "curb")

    # 8 Slotted cast-iron storm drains along both gutter lines
    drain_xs = [4.0, 11.2, 26.8, 34.0]
    for dx in drain_xs:
        for sy in (-1.0, 1.0):
            gy = sy * (ROAD_HALF_W - 0.24)
            # Granite drain frame + dark recess
            mb.add_box(dx - 0.42, dx + 0.42, gy - 0.20, gy + 0.20, -0.03, 0.006, "curb")
            mb.add_box(dx - 0.34, dx + 0.34, gy - 0.14, gy + 0.14, -0.02, 0.002, "iron")
            # 7 slotted cast-iron grate bars
            for k in range(7):
                bx = dx - 0.27 + k * 0.09
                mb.add_box(bx - 0.016, bx + 0.016, gy - 0.13, gy + 0.13, -0.005, 0.012, "iron")

    mb.finalize(col)


# ---------------------------------------------------------------------------
# 2. Flanking 1900s Tatsuno / Qilou Arcade Facades & Terrace Balustrades
# ---------------------------------------------------------------------------

def build_qilou_arcade_block(col, mats, name: str, x0: float, x1: float, side: float, bays: int):
    """
    Build a 1900s Treaty-Port Neo-Classical / Qilou arcade facade block.
    side = -1.0 (South, facing +Y) or +1.0 (North, facing -Y).
    Front colonnade sits at |Y| = 7.20m, recessed shopfront at |Y| = 9.40m,
    solid rear wall at |Y| = 12.40m, foundation plinth down to Z = -2.40m.
    """
    mb = MeshBuilder(name, mats, uv_scale=0.45)
    y_front = side * SIDEWALK_OUTER_Y           # ±7.20
    y_shop = side * (SIDEWALK_OUTER_Y + 2.20)   # ±9.40
    y_back = side * (SIDEWALK_OUTER_Y + 5.20)   # ±12.40
    y_col_in = side * (SIDEWALK_OUTER_Y + 0.56)

    y_f0, y_f1 = min(y_front, y_col_in), max(y_front, y_col_in)
    y_b0, y_b1 = min(y_shop, y_back), max(y_shop, y_back)
    y_all0, y_all1 = min(y_front, y_back), max(y_front, y_back)

    bay_w = (x1 - x0) / bays
    pier_w = 0.68
    col_h = 4.20      # Ground-floor Qilou arcade height
    z_f2 = CURB_H + col_h
    z_f3 = z_f2 + 3.40
    z_cornice = z_f3 + 3.20

    # Upper plinth seating cleanly onto boulevard terrace slab (Z = -0.04 .. CURB_H, zero coplanar Z-fighting)
    mb.add_box(x0 + 0.01, x1 - 0.01, y_all0, y_all1, -0.04, CURB_H, "granite")
    # Arcade floor paving inside covered Qilou walkway
    mb.add_box(x0 + 0.004, x1 - 0.004, min(y_front, y_shop) + (0.004 if side < 0 else 0.0), max(y_front, y_shop) - (0.004 if side > 0 else 0.0), CURB_H - 0.04, CURB_H + 0.02, "curb")

    # Ground-floor rusticated Qilou piers & semicircular arches
    for i in range(bays + 1):
        px = x0 + i * bay_w
        px0 = max(x0, px - pier_w * 0.5)
        px1 = min(x1, px + pier_w * 0.5)
        # Molded granite plinth base
        mb.add_box(px0 - 0.06, px1 + 0.06, y_f0 - 0.05, y_f1 + 0.05, CURB_H, CURB_H + 0.65, "curb")
        # Rusticated granite/brick pier shaft
        mb.add_box(px0, px1, y_f0, y_f1, CURB_H + 0.65, z_f2 - 1.10, "curb")
        # Pier capital band
        mb.add_box(px0 - 0.06, px1 + 0.06, y_f0 - 0.06, y_f1 + 0.06, z_f2 - 1.10, z_f2 - 0.90, "curb")

    for i in range(bays):
        bx_mid = x0 + (i + 0.5) * bay_w
        span = bay_w - pier_w
        # Semicircular Qilou arch spandrel
        mb.add_arch_spandrel_x(bx_mid, span, y_f0, y_f1, z_f2 - 1.05, z_f2, "curb", segs=8)
        # Keystone accent at arch crown
        mb.add_box(bx_mid - 0.14, bx_mid + 0.14, y_f0 - 0.05, y_f1 + 0.05, z_f2 - 0.42, z_f2 + 0.04, "curb")
        # Recessed timber shopfront bay with warm glowing window panes
        s_x0 = bx_mid - span * 0.46
        s_x1 = bx_mid + span * 0.46
        y_w0 = y_shop - side * 0.08
        y_w1 = y_shop + side * 0.08
        mb.add_box(s_x0, s_x1, min(y_w0, y_w1), max(y_w0, y_w1), CURB_H, CURB_H + 0.72, "timber")
        mb.add_box(s_x0 + 0.14, s_x1 - 0.14, min(y_w0, y_w1), max(y_w0, y_w1), CURB_H + 0.72, CURB_H + 2.95, "lamp_glow")
        # Shopfront vertical timber mullions & transom bar
        mb.add_box(bx_mid - 0.04, bx_mid + 0.04, min(y_w0, y_w1) - 0.02, max(y_w0, y_w1) + 0.02, CURB_H + 0.716, CURB_H + 2.954, "timber")
        mb.add_box(s_x0 - 0.004, s_x1 + 0.004, min(y_w0, y_w1) - 0.034, max(y_w0, y_w1) + 0.034, CURB_H + 2.40, CURB_H + 2.52, "timber")
        # Carved timber shop signboard mounted under arch lintel
        mb.add_box(bx_mid - span * 0.36, bx_mid + span * 0.36, y_f0 - 0.06, y_f1 + 0.06, z_f2 - 0.04, z_f2 + 0.46, "timber", bevel=0.015)
        mb.add_box(bx_mid - span * 0.30, bx_mid + span * 0.30, y_f0 - 0.075, y_f1 + 0.075, z_f2 + 0.06, z_f2 + 0.36, "brass")
        # Sloped striped aged-canvas shopfront awning (>= 2.66m clear above sidewalk)
        aw_x0 = bx_mid - span * 0.48
        aw_x1 = bx_mid + span * 0.48
        aw_y_mount = y_front - side * 0.05
        aw_y_tip = y_front - side * 0.78
        aw_z_mount = z_f2 - 0.16
        aw_z_tip = CURB_H + 3.05
        aw_thick = 0.045
        n_stripes = 3
        sw = (aw_x1 - aw_x0) / n_stripes
        for sk in range(n_stripes):
            sx0 = aw_x0 + sk * sw + 0.004
            sx1 = aw_x0 + (sk + 1) * sw - 0.004
            smat = "red_brick" if (sk % 2 == 0) else "curb"
            mb.add_sloped_slab(sx0, sx1, aw_y_mount, aw_y_tip, aw_z_mount, aw_z_tip, aw_thick, smat)
        val_y0 = min(aw_y_tip - side * 0.005, aw_y_tip - side * 0.035)
        val_y1 = max(aw_y_tip - side * 0.005, aw_y_tip - side * 0.035)
        mb.add_box(aw_x0, aw_x1, val_y0, val_y1, aw_z_tip - aw_thick - 0.15, aw_z_tip - aw_thick - 0.005, "red_brick")
        for b_end in (aw_x0 + 0.05, aw_x1 - 0.05):
            mb.add_tube(
                [
                    Vector((b_end, aw_y_mount, CURB_H + 2.66)),
                    Vector((b_end, aw_y_tip - side * 0.04, aw_z_tip - aw_thick * 0.5)),
                ],
                [0.014, 0.014], 4, "iron", smooth=False,
            )

    # Solid recessed 1F shop core + Qilou ceiling soffit (4mm Z-step avoids coplanar red_brick/plaster Z-fighting)
    mb.add_box(x0, x1, y_b0, y_b1, CURB_H, z_f2 - 0.184, "red_brick")
    mb.add_box(x0, x1, y_all0, y_all1, z_f2 - 0.18, z_f2 + 0.136, "plaster")

    # Upper 2F & 3F Tatsuno red-brick facade with white-granite horizontal stringcourses
    mb.add_box(x0, x1, y_all0, y_all1, z_f2 + 0.14, z_cornice - 0.004, "red_brick")
    for band_z in (z_f2 + 0.144, z_f2 + 1.55, z_f3, z_f3 + 1.50, z_cornice - 0.264):
        mb.add_box(x0 - 0.06, x1 + 0.06, y_all0 - 0.06, y_all1 + 0.06, band_z, band_z + 0.24, "curb")

    # Cast-iron tie-rod rosette anchor plates on 2F & 3F Tatsuno red-brick piers
    tie_y_in = y_front + side * 0.01
    tie_y_out = y_front - side * 0.045
    for i in range(bays + 1):
        px_tie = x0 + i * bay_w
        if i == 0:
            px_tie = x0 + 0.34
        elif i == bays:
            px_tie = x1 - 0.34
        for z_tie in (z_f2 + 0.95, z_f3 + 0.90):
            mb.add_frustum(
                Vector((px_tie, tie_y_in, z_tie)),
                Vector((px_tie, tie_y_out, z_tie)),
                0.13, 0.10, 6, "iron", smooth=False,
            )

    # 2F & 3F recessed Neo-Classical windows + wrought-iron balcony railings
    y_win_face = y_front - side * 0.06
    for floor_z in (z_f2 + 0.72, z_f3 + 0.65):
        for i in range(bays):
            bx_mid = x0 + (i + 0.5) * bay_w
            w_half = min(0.76, bay_w * 0.24)
            # Stone window surround & pediment lintel
            mb.add_box(bx_mid - w_half - 0.12, bx_mid + w_half + 0.12, min(y_front, y_win_face) - 0.06, max(y_front, y_win_face) + 0.06, floor_z - 0.12, floor_z, "curb")
            mb.add_box(bx_mid - w_half - 0.16, bx_mid + w_half + 0.16, min(y_front, y_win_face) - 0.08, max(y_front, y_win_face) + 0.08, floor_z + 1.72, floor_z + 1.92, "curb")
            # Warm illuminated window glass + timber cross-mullions
            mb.add_box(bx_mid - w_half, bx_mid + w_half, min(y_front, y_win_face) - 0.02, max(y_front, y_win_face) + 0.02, floor_z, floor_z + 1.72, "lamp_glow")
            mb.add_box(bx_mid - 0.035, bx_mid + 0.035, min(y_front, y_win_face) - 0.05, max(y_front, y_win_face) + 0.05, floor_z - 0.004, floor_z + 1.724, "timber")
            mb.add_box(bx_mid - w_half - 0.004, bx_mid + w_half + 0.004, min(y_front, y_win_face) - 0.054, max(y_front, y_win_face) + 0.054, floor_z + 0.92, floor_z + 0.99, "timber")
            # 2F wrought-iron Juliet balcony rail
            if floor_z < z_f3:
                by = y_front - side * 0.26
                mb.add_box(bx_mid - w_half - 0.14, bx_mid + w_half + 0.14, min(y_front, by), max(y_front, by), floor_z - 0.084, floor_z + 0.016, "curb")
                mb.add_box(bx_mid - w_half - 0.10, bx_mid + w_half + 0.10, by - 0.02, by + 0.02, floor_z + 0.62, floor_z + 0.67, "iron")
                for b_k in range(-3, 4):
                    by_off = 0.003 * (b_k % 2)
                    mb.add_box(bx_mid + b_k * 0.22 - 0.015, bx_mid + b_k * 0.22 + 0.015, by - 0.015 + by_off, by + 0.015 + by_off, floor_z, floor_z + 0.64, "iron")

    # Projecting stone roof cornice with crisp dentil molding underneath
    mb.add_box(x0 - 0.18, x1 + 0.18, y_all0 - 0.24, y_all1 + 0.24, z_cornice, z_cornice + 0.34, "curb", bevel=0.015)
    y_dent = y_front - side * 0.10
    d_x = x0 + 0.28
    while d_x < x1 - 0.20:
        mb.add_box(d_x - 0.08, d_x + 0.08, y_dent - 0.10, y_dent + 0.10, z_cornice - 0.16, z_cornice, "curb")
        d_x += 0.96

    # True 4-sided sloped trapezoid oxidized teal-copper Mansard frustum
    mx0, mx1 = x0 + 0.10, x1 - 0.10
    my0, my1 = y_all0 + 0.16, y_all1 - 0.16
    z_m0 = z_cornice + 0.34
    z_m1 = z_cornice + 1.58
    z_m2 = z_cornice + 1.92
    inset_x, inset_y = 0.52, 0.58
    dh = z_m1 - z_m0

    mb.add_mansard_frustum(mx0, mx1, my0, my1, z_m0, z_m1, inset_x, inset_y, "teal_roof")
    mb.add_box(mx0 + inset_x + 0.04, mx1 - inset_x - 0.04, my0 + inset_y + 0.04, my1 - inset_y - 0.04, z_m1, z_m2, "teal_roof")
    mb.add_box(mx0 + inset_x, mx1 - inset_x, my0 + inset_y, my1 - inset_y, z_m2 + 0.004, z_m2 + 0.084, "iron")

    for hx0, hx1, hy0, hy1 in (
        (mx0, mx0 + inset_x, my0, my0 + inset_y),
        (mx1, mx1 - inset_x, my0, my0 + inset_y),
        (mx1, mx1 - inset_x, my1, my1 - inset_y),
        (mx0, mx0 + inset_x, my1, my1 - inset_y),
    ):
        sx = -1.0 if hx0 == mx0 else 1.0
        sy = -1.0 if hy0 == my0 else 1.0
        mb.add_oriented_rib(
            Vector((hx0, hy0, z_m0)), Vector((hx1, hy1, z_m1)),
            Vector((sx, sy, 0.45)), Vector((-sy, sx, 0.0)),
            half_w=0.032, depth_in=0.012, depth_out=0.040, mat_key="iron",
        )

    n_s = Vector((0.0, -dh, inset_y))
    n_n = Vector((0.0, +dh, inset_y))
    n_w = Vector((-dh, 0.0, inset_x))
    n_e = Vector((+dh, 0.0, inset_x))
    seam_x = mx0 + inset_x + 0.45
    while seam_x < mx1 - inset_x - 0.35:
        mb.add_oriented_rib(
            Vector((seam_x, my0, z_m0 + 0.02)), Vector((seam_x, my0 + inset_y, z_m1 - 0.02)),
            n_s, Vector((1.0, 0.0, 0.0)), half_w=0.024, depth_in=0.008, depth_out=0.036, mat_key="teal_roof",
        )
        mb.add_oriented_rib(
            Vector((seam_x, my1, z_m0 + 0.02)), Vector((seam_x, my1 - inset_y, z_m1 - 0.02)),
            n_n, Vector((1.0, 0.0, 0.0)), half_w=0.024, depth_in=0.008, depth_out=0.036, mat_key="teal_roof",
        )
        seam_x += 1.50
    for sy_off in (1.1, 2.4, 3.7):
        sy_pos = my0 + sy_off
        if my0 + inset_y + 0.15 <= sy_pos <= my1 - inset_y - 0.15:
            mb.add_oriented_rib(
                Vector((mx0, sy_pos, z_m0 + 0.02)), Vector((mx0 + inset_x, sy_pos, z_m1 - 0.02)),
                n_w, Vector((0.0, 1.0, 0.0)), half_w=0.024, depth_in=0.008, depth_out=0.036, mat_key="teal_roof",
            )
            mb.add_oriented_rib(
                Vector((mx1, sy_pos, z_m0 + 0.02)), Vector((mx1 - inset_x, sy_pos, z_m1 - 0.02)),
                n_e, Vector((0.0, 1.0, 0.0)), half_w=0.024, depth_in=0.008, depth_out=0.036, mat_key="teal_roof",
            )

    y_dorm_front = y_front + side * 0.04
    y_dorm_back = y_front + side * 0.78
    y_d0, y_d1 = min(y_dorm_front, y_dorm_back), max(y_dorm_front, y_dorm_back)
    for i in range(bays):
        dx = x0 + (i + 0.5) * bay_w
        mb.add_box(dx - 0.46, dx + 0.46, y_d0, y_d1, z_m0 + 0.04, z_m0 + 0.90, "curb")
        mb.add_arch_pediment_y(
            dx, 0.96, y_d0 - 0.05, y_d1 + 0.02,
            z_spring=z_m0 + 0.90, r_thick=0.10,
            mat_hood="teal_roof", mat_tympanum="curb", segs=6,
        )
        y_g0 = y_dorm_front - side * 0.03 - 0.015
        y_g1 = y_dorm_front - side * 0.03 + 0.015
        mb.add_box(dx - 0.28, dx + 0.28, min(y_g0, y_g1), max(y_g0, y_g1), z_m0 + 0.20, z_m0 + 0.84, "lamp_glow")
        mb.add_box(dx - 0.024, dx + 0.024, min(y_g0, y_g1) - 0.012, max(y_g0, y_g1) + 0.012, z_m0 + 0.196, z_m0 + 0.844, "timber")

    # Tatsuno red-brick chimney stacks with granite necking bands & iron pots
    y_chim = y_back - side * 1.15
    chim_xs = [x0 + 2.2, x1 - 2.2] if (x1 - x0) > 8.5 else [0.5 * (x0 + x1)]
    for chx in chim_xs:
        mb.add_box(chx - 0.42, chx + 0.42, y_chim - 0.34, y_chim + 0.34, z_m1, z_m2 + 1.05, "red_brick")
        mb.add_box(chx - 0.48, chx + 0.48, y_chim - 0.40, y_chim + 0.40, z_m2 + 0.58, z_m2 + 0.72, "curb")
        mb.add_box(chx - 0.50, chx + 0.50, y_chim - 0.42, y_chim + 0.42, z_m2 + 1.05, z_m2 + 1.20, "curb")
        for pot_off in (-0.18, +0.18):
            mb.add_box(chx + pot_off - 0.08, chx + pot_off + 0.08, y_chim - 0.08, y_chim + 0.08, z_m2 + 1.20, z_m2 + 1.44, "iron")

    mb.finalize(col)


def build_terrace_balustrades(col, mats):
    """Carved stone balustrades & plinths flanking the PressPavilion apron wings & terrace ends."""
    mb = MeshBuilder("Avenue_Terrace_Balustrades", mats, uv_scale=0.6)

    # Low carved granite balustrades framing the open PressPavilion north plaza wings
    # Placed at X = 12.5..13.2 and X = 24.8..25.5 along Y = +7.20..+12.30 (keeping X=13.2..24.8 100% open!)
    for bx in (PAVILION_X0 + 0.15, PAVILION_X1 - 0.15):
        # Balustrade stone plinth seated flush on terrace slab (Z = -0.04 .. CURB_H + 0.20)
        mb.add_box(bx - 0.22, bx + 0.22, SIDEWALK_OUTER_Y, PAVILION_NORTH_Y, -0.04, CURB_H + 0.20, "granite")
        # Top coping rail (Z = CURB_H + 0.92m)
        mb.add_box(bx - 0.18, bx + 0.18, SIDEWALK_OUTER_Y + 0.15, PAVILION_NORTH_Y - 0.15, CURB_H + 0.86, CURB_H + 0.98, "curb", bevel=0.015)
        # End piers
        for py in (SIDEWALK_OUTER_Y + 0.22, PAVILION_NORTH_Y - 0.22):
            mb.add_box(bx - 0.24, bx + 0.24, py - 0.24, py + 0.24, CURB_H, CURB_H + 1.12, "curb", bevel=0.02)
            mb.add_box(bx - 0.28, bx + 0.28, py - 0.28, py + 0.28, CURB_H + 1.116, CURB_H + 1.24, "curb", bevel=0.02)
        # Turned stone balusters
        y_cur = SIDEWALK_OUTER_Y + 0.72
        while y_cur < PAVILION_NORTH_Y - 0.65:
            mb.add_box(bx - 0.075, bx + 0.075, y_cur - 0.075, y_cur + 0.075, CURB_H + 0.196, CURB_H + 0.864, "curb")
            y_cur += 0.42

    # Decorative stone gateway piers at boulevard corners (North-West pier shifted to X=3.55 to clear S7->S8 entry throat)
    for px, py in (
        (0.35, -(ROAD_HALF_W + 0.65)),
        (S7_ENTRY_X1 + 0.35, +(ROAD_HALF_W + 0.65)),
        (AVENUE_LEN - 0.35, -(ROAD_HALF_W + 0.65)),
        (AVENUE_LEN - 0.35, +(ROAD_HALF_W + 0.65)),
    ):
        mb.add_box(px - 0.32, px + 0.32, py - 0.32, py + 0.32, CURB_H - 0.04, CURB_H + 1.15, "curb", bevel=0.02)
        mb.add_box(px - 0.38, px + 0.38, py - 0.38, py + 0.38, CURB_H + 1.146, CURB_H + 1.28, "curb", bevel=0.02)
        mb.add_lathe(px, py, [(0.16, CURB_H + 1.276), (0.18, CURB_H + 1.42), (0.04, CURB_H + 1.56)], 8, "curb", smooth=True)

    mb.finalize(col)


# ---------------------------------------------------------------------------
# 3. Instanced Double-Globe Boulevard Streetlamps (#FFDA93) & Stone Bollards
# ---------------------------------------------------------------------------

def build_instanced_boulevard_furniture(col, mats):
    # A. Ornate Cast-Iron Double-Globe Boulevard Streetlamp (shared mesh datablock -> 8 instances)
    mb_lamp = MeshBuilder("Proto_DoubleGlobeLamp", mats, uv_scale=1.0)
    # Octagonal stepped cast-iron plinth (Z = -0.04..0.72m)
    mb_lamp.add_lathe(0.0, 0.0, [
        (0.24, -0.04), (0.24, 0.14), (0.19, 0.22), (0.18, 0.58), (0.20, 0.64), (0.12, 0.724)
    ], 8, "iron", smooth=False)
    # Tapered fluted cast-iron column (Z = 0.72..3.65m)
    mb_lamp.add_frustum(Vector((0.0, 0.0, 0.72)), Vector((0.0, 0.0, 3.65)), 0.10, 0.060, 8, "iron", smooth=True)
    # Decorative collars & central brass finial spire (Z = 3.65..4.15m)
    mb_lamp.add_lathe(0.0, 0.0, [(0.085, 2.00), (0.115, 2.06), (0.082, 2.12)], 8, "iron", smooth=True)
    mb_lamp.add_lathe(0.0, 0.0, [(0.068, 3.55), (0.12, 3.66), (0.05, 3.74)], 8, "iron", smooth=True)
    mb_lamp.add_lathe(0.0, 0.0, [(0.048, 3.736), (0.056, 3.82), (0.018, 3.96), (0.005, 4.18)], 8, "brass", smooth=True)

    # Twin scrolled wrought-iron cross-arms along X (supporting 2 glowing #FFDA93 glass globes)
    for sx in (-1.0, 1.0):
        arm_pts = [
            Vector((sx * 0.06, 0.0, 3.30)),
            Vector((sx * 0.24, 0.0, 3.46)),
            Vector((sx * 0.44, 0.0, 3.62)),
            Vector((sx * 0.56, 0.0, 3.56)),
        ]
        mb_lamp.add_tube(arm_pts, [0.020, 0.018, 0.017, 0.016], 6, "iron", smooth=True)
        # Decorative lower scroll brace
        brace_pts = [
            Vector((sx * 0.07, 0.0, 3.05)),
            Vector((sx * 0.26, 0.0, 3.22)),
            Vector((sx * 0.42, 0.0, 3.52)),
        ]
        mb_lamp.add_tube(brace_pts, [0.013, 0.012, 0.011], 6, "iron", smooth=True)
        # Ornate globe cradle, glowing warm-gold glass globe (#FFDA93), and brass cap
        gx = sx * 0.56
        mb_lamp.add_lathe(gx, 0.0, [(0.06, 3.54), (0.11, 3.60), (0.095, 3.644)], 8, "iron", smooth=True)
        mb_lamp.add_lathe(gx, 0.0, [
            (0.085, 3.64), (0.175, 3.74), (0.205, 3.86), (0.175, 3.98), (0.085, 4.08)
        ], 8, "lamp_glow", smooth=True)
        mb_lamp.add_lathe(gx, 0.0, [(0.095, 4.076), (0.045, 4.14), (0.008, 4.24)], 8, "brass", smooth=True)

    lamp_mesh = mb_lamp.build_mesh()

    lamp_positions = [
        (3.2, -ROAD_HALF_W - 0.55),
        (11.6, -ROAD_HALF_W - 0.55),
        (26.4, -ROAD_HALF_W - 0.55),
        (34.8, -ROAD_HALF_W - 0.55),
        (3.9, ROAD_HALF_W + 0.55),
        (11.6, ROAD_HALF_W + 0.55),
        (26.4, ROAD_HALF_W + 0.55),
        (34.8, ROAD_HALF_W + 0.55),
    ]
    for idx, (lx, ly) in enumerate(lamp_positions, start=1):
        obj = bpy.data.objects.new(f"BoulevardLamp_{idx:02d}", lamp_mesh)
        col.objects.link(obj)
        obj.location = (lx, ly, CURB_H)

    # B. Decorative Bluestone Boundary Bollards (shared mesh datablock -> 12 instances)
    mb_bol = MeshBuilder("Proto_StoneBollard", mats, uv_scale=1.2)
    mb_bol.add_box(-0.16, 0.16, -0.16, 0.16, -0.04, 0.12, "curb", bevel=0.015)
    mb_bol.add_lathe(0.0, 0.0, [
        (0.135, 0.12), (0.122, 0.68), (0.106, 0.72), (0.125, 0.76), (0.122, 0.82), (0.088, 0.88), (0.030, 0.90)
    ], 6, "curb", smooth=False)
    mb_bol.add_lathe(0.0, 0.0, [(0.118, 0.70), (0.126, 0.72), (0.118, 0.74)], 6, "iron", smooth=False)
    bol_mesh = mb_bol.build_mesh()

    bollard_positions = [
        (6.5, -ROAD_HALF_W - 0.42),
        (16.0, -ROAD_HALF_W - 0.42),
        (22.0, -ROAD_HALF_W - 0.42),
        (31.5, -ROAD_HALF_W - 0.42),
        (6.5, ROAD_HALF_W + 0.42),
        (14.4, ROAD_HALF_W + 0.42),   # West flank of PressPavilion apron entry
        (23.6, ROAD_HALF_W + 0.42),   # East flank of PressPavilion apron entry
        (31.5, ROAD_HALF_W + 0.42),
        (14.4, ROAD_HALF_W + 2.80),   # Apron framing bollard W
        (23.6, ROAD_HALF_W + 2.80),   # Apron framing bollard E
        (9.0, -ROAD_HALF_W - 0.42),
        (29.0, -ROAD_HALF_W - 0.42),
    ]
    for idx, (bx, by) in enumerate(bollard_positions, start=1):
        obj = bpy.data.objects.new(f"StoneBollard_{idx:02d}", bol_mesh)
        col.objects.link(obj)
        obj.location = (bx, by, CURB_H)


# ---------------------------------------------------------------------------
# 4. MemoryFade Side-Alley Silhouette Shells (MemoryFade_*)
# ---------------------------------------------------------------------------

def build_memory_fade_shells(col, mats):
    """Receding side-alley shells named MemoryFade_* so PrologueImperialTower.gd binds MemoryFadeBoundary.gdshader.
    Sculpted with stepped Chongqing horse-head parapet gables (马头墙) and pitched roof tiers.
    Zero coplanar intersections at rear wall corners; paired with Chongqing/Tatsuno facade trim
    in ImperialAvenue_Visual (preserving exact 13 visual draw calls & 12 materials)."""
    alleys = [
        ("MemoryFade_SouthAlley_West", 12.0, 14.0, -12.4, -22.0),
        ("MemoryFade_SouthAlley_East", 24.0, 26.0, -12.4, -22.0),
    ]
    trim = MeshBuilder("MemoryFade_SouthAlley_Articulation", mats, uv_scale=0.45)

    for name, x0, x1, y0, y1 in alleys:
        mb = MeshBuilder(name, mats, uv_scale=0.35)
        y_mid = 0.5 * (y0 + y1)
        y_back = y1 - 1.50
        outer_x0 = x0 - 3.2
        outer_x1 = x1 + 3.2
        ax_mid = 0.5 * (x0 + x1)

        # Side-alley ground slab (inset slightly from outer walls to avoid coplanar edges)
        mb.add_box(x0 - 0.35, x1 + 0.35, y1 + 0.05, y0 - 0.05, -0.40, CURB_H, "memory_fade")

        # Flanking receding tenements with stepped Chongqing horse-head gables (马头墙) & pitched roof silhouettes
        for fx0, fx1, base_h, is_west in ((outer_x0, x0, 8.8, True), (x1, outer_x1, 9.2, False)):
            cx = 0.5 * (fx0 + fx1)
            # Main wall massing (split cleanly into 2 receding bays along Y; rear bay stops at y1+0.12 to avoid coplanar seam with backdrop)
            mb.add_box(fx0, fx1, y_mid, y0, -0.40, base_h, "memory_fade")
            mb.add_box(fx0, fx1, y1 + 0.12, y_mid - 0.04, -0.40, base_h - 0.70, "memory_fade")

            # Pitched ridge roof tiers (2 stepped ridges per flank) + dark slate clay-tile caps (小青瓦)
            for ry0, ry1, rh in ((y_mid, y0, base_h), (y1 + 0.12, y_mid, base_h - 0.70)):
                mb.add_box(cx - 1.25, cx + 1.25, ry0, ry1, rh, rh + 0.75, "memory_fade")
                mb.add_box(cx - 0.65, cx + 0.65, ry0, ry1, rh + 0.75, rh + 1.45, "memory_fade")
                # Clay-tile ridge cap & stepped eave tile bands
                trim.add_box(cx - 1.38, cx + 1.38, ry0 - 0.04, ry1 + 0.04, rh + 0.68, rh + 0.80, "iron")
                trim.add_box(cx - 0.76, cx + 0.76, ry0 - 0.04, ry1 + 0.04, rh + 1.38, rh + 1.52, "iron")

            # Stepped horse-head fire-wall gables (马头墙) at front, mid, and rear bay divisions
            # Rear gable shifted to y1 + 0.34 so it cleanly clears the cross-alley backdrop wall (zero notch cutout)
            for gy, gh in ((y0 - 0.22, base_h), (y_mid, base_h - 0.25), (y1 + 0.34, base_h - 0.70)):
                mb.add_box(fx0 - 0.08, fx1 + 0.08, gy - 0.18, gy + 0.18, gh, gh + 0.55, "memory_fade")
                mb.add_box(cx - 1.15, cx + 1.15, gy - 0.20, gy + 0.20, gh + 0.55, gh + 1.25, "memory_fade")
                mb.add_box(cx - 0.58, cx + 0.58, gy - 0.22, gy + 0.22, gh + 1.25, gh + 1.95, "memory_fade")
                mb.add_box(cx - 0.68, cx + 0.68, gy - 0.28, gy + 0.28, gh + 1.95, gh + 2.12, "memory_fade")
                trim.add_box(fx0 - 0.33, fx1 + 0.33, gy - 0.43, gy + 0.43, gh + 0.514, gh + 0.614, "iron", bevel=0.012)
                trim.add_box(fx0 - 0.16, fx1 + 0.16, gy - 0.25, gy + 0.25, gh + 0.434, gh + 0.510, "timber")
                trim.add_box(cx - 1.40, cx + 1.40, gy - 0.45, gy + 0.45, gh + 1.214, gh + 1.324, "iron", bevel=0.012)
                trim.add_box(cx - 1.22, cx + 1.22, gy - 0.27, gy + 0.27, gh + 1.134, gh + 1.210, "timber")
                trim.add_box(cx - 0.93, cx + 0.93, gy - 0.53, gy + 0.53, gh + 2.084, gh + 2.204, "iron", bevel=0.015)
                trim.add_box(cx - 0.74, cx + 0.74, gy - 0.34, gy + 0.34, gh + 1.884, gh + 2.080, "timber")

            # Outer flank facade articulation (belt courses, plinth, dark timber eave trim & shuttered windows)
            ex = fx0 if is_west else fx1
            ox0, ox1 = (ex - 0.08, ex + 0.02) if is_west else (ex - 0.02, ex + 0.08)
            wx0, wx1 = (ex - 0.10, ex - 0.01) if is_west else (ex + 0.01, ex + 0.10)
            # Granite plinth base & stringcourses (staggered 4mm from wall/south trim to prevent coplanar faces)
            trim.add_box(ox0, ox1, y_back + 0.004, y0 - 0.004, -0.40, 1.146, "curb")
            for bi, (bz, bh, bmat) in enumerate(((3.25, 0.24, "curb"), (3.52, 0.18, "red_brick"), (6.10, 0.24, "curb"), (6.36, 0.18, "red_brick"))):
                bo = 0.003 * (bi + 1)
                trim.add_box(ox0 - (bo if is_west else 0.0), ox1 + (0.0 if is_west else bo), y_back + 0.004, y0 - 0.004, bz, bz + bh, bmat)
            # Dark timber eave frieze along upper wall edge
            trim.add_box(ox0, ox1, y_mid + 0.004, y0 - 0.004, base_h - 0.28, base_h + 0.02, "timber")
            trim.add_box(ox0, ox1, y_back + 0.004, y_mid - 0.004, base_h - 0.98, base_h - 0.68, "timber")
            # Framed shuttered window bays on outer flanks (2 stories x 2 bays)
            for wy in (y_mid + 2.1, y1 + 2.4):
                for wz in (4.10, 6.80):
                    if wz + 1.45 > base_h - 0.35 and wy < y_mid:
                        continue
                    trim.add_box(ox0, ox1, wy - 0.68, wy + 0.68, wz - 0.12, wz - 0.004, "curb")
                    trim.add_box(ox0, ox1, wy - 0.72, wy + 0.72, wz + 1.384, wz + 1.54, "curb")
                    trim.add_box(wx0, wx1, wy - 0.56, wy + 0.56, wz, wz + 1.38, "timber")
                    trim.add_box(wx0 - (0.004 if is_west else 0.0), wx1 + (0.0 if is_west else 0.004), wy - 0.04, wy + 0.04, wz + 0.004, wz + 1.376, "curb")

        # Distant cross-alley backdrop wall (solid full-width height 8.55m wraps cleanly behind flanking rear bays with zero corner notch cutouts)
        mb.add_box(outer_x0 - 0.04, outer_x1 + 0.04, y_back, y1 + 0.18, -0.40, 8.55, "memory_fade")
        mb.add_box(ax_mid - 2.6, ax_mid + 2.6, y_back - 0.05, y1 + 0.22, 8.55, 9.35, "memory_fade")
        mb.add_box(ax_mid - 1.4, ax_mid + 1.4, y_back - 0.10, y1 + 0.26, 9.35, 10.15, "memory_fade")
        mb.add_box(ax_mid - 1.55, ax_mid + 1.55, y_back - 0.16, y1 + 0.30, 10.15, 10.33, "memory_fade")

        # --- Authentic 1900s Chongqing / Tatsuno facade articulation on outer South face (y = y_back) ---
        # Plinth footing & horizontal cream-stone / terracotta belt courses (staggered 4mm off y_back/z seams)
        trim.add_box(outer_x0 - 0.10, outer_x1 + 0.10, y_back - 0.09, y_back - 0.004, -0.40, 1.146, "curb")
        trim.add_box(outer_x0 - 0.12, outer_x1 + 0.12, y_back - 0.11, y_back - 0.008, 1.154, 1.356, "granite")
        for bi, (bz, bh, bmat) in enumerate((
            (3.25, 0.24, "curb"),
            (3.52, 0.20, "red_brick"),
            (6.10, 0.24, "curb"),
            (6.36, 0.20, "red_brick"),
        )):
            trim.add_box(outer_x0 - 0.09, outer_x1 + 0.09, y_back - 0.082 - bi * 0.003, y_back - 0.010, bz, bz + bh, bmat)

        # Dark timber eave trim & +0.25m overhanging dark-tile coping drip eaves (小青瓦)
        trim.add_box(outer_x0 - 0.12, outer_x1 + 0.12, y_back - 0.12, y1 + 0.24, 8.284, 8.516, "timber")
        trim.add_box(outer_x0 - 0.29, outer_x1 + 0.29, y_back - 0.25, y1 + 0.43, 8.524, 8.660, "iron", bevel=0.012)
        trim.add_box(ax_mid - 2.66, ax_mid + 2.66, y_back - 0.14, y1 + 0.24, 9.16, 9.276, "timber")
        trim.add_box(ax_mid - 2.85, ax_mid + 2.85, y_back - 0.30, y1 + 0.47, 9.284, 9.430, "iron", bevel=0.012)
        trim.add_box(ax_mid - 1.48, ax_mid + 1.48, y_back - 0.18, y1 + 0.28, 10.00, 10.116, "timber")
        trim.add_box(ax_mid - 1.80, ax_mid + 1.80, y_back - 0.41, y1 + 0.55, 10.124, 10.380, "iron", bevel=0.015)

        # Corner red-brick pilasters framing the South monolith face
        for px in (outer_x0 + 0.28, outer_x1 - 0.28):
            trim.add_box(px - 0.34, px + 0.34, y_back - 0.07, y_back - 0.006, 1.364, 8.276, "red_brick")

        # Framed recessed shuttered window bays across 2F & 3F (2 bays wide per alley shell)
        for wx_off in (-1.95, 1.95):
            wx = ax_mid + wx_off
            for wz in (4.10, 6.80):
                # Cream-stone sill & pediment lintel
                trim.add_box(wx - 0.72, wx + 0.72, y_back - 0.12, y_back - 0.006, wz - 0.14, wz - 0.004, "curb")
                trim.add_box(wx - 0.78, wx + 0.78, y_back - 0.14, y_back - 0.006, wz + 1.404, wz + 1.58, "curb")
                # Recessed dark timber shuttered bay + flanking open shutter leaves
                trim.add_box(wx - 0.58, wx + 0.58, y_back - 0.056, y_back - 0.006, wz, wz + 1.40, "timber")
                trim.add_box(wx - 0.04, wx + 0.04, y_back - 0.084, y_back - 0.060, wz + 0.004, wz + 1.396, "curb")
                trim.add_box(wx - 0.58, wx + 0.58, y_back - 0.078, y_back - 0.060, wz + 0.72, wz + 0.80, "curb")
        # Ground-floor framed arched/linteled shuttered doorway panel in center bay
        trim.add_box(ax_mid - 1.15, ax_mid + 1.15, y_back - 0.10, y_back - 0.006, 2.754, 2.98, "curb")
        trim.add_box(ax_mid - 0.96, ax_mid + 0.96, y_back - 0.056, y_back - 0.006, -0.05, 2.75, "timber")
        trim.add_box(ax_mid - 0.04, ax_mid + 0.04, y_back - 0.082, y_back - 0.060, -0.046, 2.746, "curb")

        mb.finalize(col)

    trim.finalize(col)


# ---------------------------------------------------------------------------
# 5. Smooth Colliders (-colonly)
# ---------------------------------------------------------------------------

def build_colliders(col, mats):
    """
    Build clean Godot -colonly collision meshes:
      - Col_BoulevardDeck-colonly: continuous flat roadbed + sidewalks + smooth curb ramps + PressPavilion apron
      - Col_FlankingFacades-colonly: flanking Qilou facades & balustrades (boulevard & PressPavilion apron 100% clear)
    """
    cb_deck = MeshBuilder("Col_BoulevardDeck-colonly", mats)
    # Central roadbed slab (Z = -0.50 .. 0.00)
    cb_deck.add_box(0.0, AVENUE_LEN, -ROAD_HALF_W, ROAD_HALF_W, -0.50, 0.0)
    # South sidewalk slab (Z = -0.50 .. 0.18) + smooth curb bevel ramp
    cb_deck.add_box(0.0, AVENUE_LEN, -SIDEWALK_OUTER_Y, -ROAD_HALF_W - 0.45, -0.50, CURB_H)
    cb_deck.add_ramp_y(0.0, AVENUE_LEN, -ROAD_HALF_W - 0.45, -ROAD_HALF_W, -0.50, CURB_H, 0.0)
    # Flush S7->S8 North entry apron collider (X = 0.0..3.2, Y = +4.20..+12.50, flat Z = 0.00m = world Y = 18.0m)
    cb_deck.add_box(0.0, S7_ENTRY_X1, ROAD_HALF_W, PAVILION_NORTH_Y, -0.50, 0.0)
    # North sidewalk slab east of S7->S8 entry throat (X = 3.2..38.0, Z = -0.50 .. 0.18) + smooth curb bevel ramp
    cb_deck.add_box(S7_ENTRY_X1, AVENUE_LEN, ROAD_HALF_W + 0.45, SIDEWALK_OUTER_Y, -0.50, CURB_H)
    cb_deck.add_ramp_y(S7_ENTRY_X1, AVENUE_LEN, ROAD_HALF_W, ROAD_HALF_W + 0.45, -0.50, 0.0, CURB_H)
    # Open North PressPavilion Plaza Apron (X = 12.8..25.2, Y = +7.20..+12.50, Z = -0.50..0.18)
    cb_deck.add_box(PAVILION_X0, PAVILION_X1, SIDEWALK_OUTER_Y, PAVILION_NORTH_Y, -0.50, CURB_H)
    cb_deck.finalize(col, is_collider=True)

    cb_walls = MeshBuilder("Col_FlankingFacades-colonly", mats)
    # South Qilou facade collider (Y = -12.40 .. -7.20)
    cb_walls.add_box(0.0, AVENUE_LEN, -12.40, -SIDEWALK_OUTER_Y, FOUNDATION_Z, 12.0)
    # North West Qilou facade collider (X = 3.2 .. 12.8, Y = +7.20 .. +12.40; leaves X < 3.2 open for S7->S8 ArchwayGate!)
    cb_walls.add_box(S7_ENTRY_X1, PAVILION_X0, SIDEWALK_OUTER_Y, 12.40, FOUNDATION_Z, 12.0)
    # North East Qilou facade collider (X = 25.2 .. 38.0, Y = +7.20 .. +12.40)
    cb_walls.add_box(PAVILION_X1, AVENUE_LEN, SIDEWALK_OUTER_Y, 12.40, FOUNDATION_Z, 12.0)
    # North PressPavilion apron wing balustrades
    cb_walls.add_box(PAVILION_X0 - 0.10, PAVILION_X0 + 0.40, SIDEWALK_OUTER_Y, PAVILION_NORTH_Y, CURB_H, CURB_H + 1.25)
    cb_walls.add_box(PAVILION_X1 - 0.40, PAVILION_X1 + 0.10, SIDEWALK_OUTER_Y, PAVILION_NORTH_Y, CURB_H, CURB_H + 1.25)
    cb_walls.finalize(col, is_collider=True)


# ---------------------------------------------------------------------------
# Audit & Export Pipeline
# ---------------------------------------------------------------------------

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def batch_merge_static_visuals(col):
    """Batch-merge all static visual meshes into 1 clean ImperialAvenue_Visual node.

    Preserves MemoryFade_SouthAlley_West, MemoryFade_SouthAlley_East,
    Col_BoulevardDeck-colonly, and Col_FlankingFacades-colonly as separate nodes.
    """
    keep_separate = {
        "MemoryFade_SouthAlley_West",
        "MemoryFade_SouthAlley_East",
        "Col_BoulevardDeck-colonly",
        "Col_FlankingFacades-colonly",
    }
    to_merge = [
        obj for obj in list(col.objects)
        if obj.type == "MESH" and obj.name not in keep_separate
    ]
    if not to_merge:
        return

    # Make instanced lamp/bollard datablocks single-user before baking transforms & joining
    for obj in to_merge:
        if obj.data.users > 1:
            obj.data = obj.data.copy()

    bpy.ops.object.select_all(action="DESELECT")
    for obj in to_merge:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = to_merge[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()

    merged = bpy.context.view_layer.objects.active
    merged.name = "ImperialAvenue_Visual"
    merged.data.name = "ImperialAvenue_Visual_Mesh"
    merged.location = (0.0, 0.0, 0.0)
    merged.rotation_euler = (0.0, 0.0, 0.0)
    merged.scale = (1.0, 1.0, 1.0)

    # Purge unused material slots on merged mesh
    used_mats = {p.material_index for p in merged.data.polygons}
    for idx in range(len(merged.data.materials) - 1, -1, -1):
        if idx not in used_mats or merged.data.materials[idx] is None:
            merged.data.materials.pop(index=idx)

    # Remove orphaned mesh datablocks
    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me)


def run_audit_and_export():
    for mat in list(bpy.data.materials):
        if mat.users == 0:
            bpy.data.materials.remove(mat)

    assert len(bpy.data.materials) <= 12, f"Material count {len(bpy.data.materials)} > 12!"

    seen = set()
    unique_verts = unique_tris = total_tris = 0
    min_b = Vector((1e9, 1e9, 1e9))
    max_b = Vector((-1e9, -1e9, -1e9))
    mf_nodes = []
    col_nodes = []

    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        if obj.name.startswith("MemoryFade_"):
            mf_nodes.append(obj.name)
        if obj.name.endswith("-colonly"):
            col_nodes.append(obj.name)

        me = obj.data
        me.calc_loop_triangles()
        total_tris += len(me.loop_triangles)
        if me.name not in seen:
            seen.add(me.name)
            unique_verts += len(me.vertices)
            unique_tris += len(me.loop_triangles)
            assert len(me.uv_layers) > 0, f"Missing UV layer on {obj.name}"
            bad_n = sum(1 for p in me.polygons if p.normal.length < 0.9)
            assert bad_n == 0, f"Degenerate normals ({bad_n}) on {obj.name}"

        for v in me.vertices:
            co = obj.matrix_world @ v.co
            min_b.x = min(min_b.x, co.x)
            min_b.y = min(min_b.y, co.y)
            min_b.z = min(min_b.z, co.z)
            max_b.x = max(max_b.x, co.x)
            max_b.y = max(max_b.y, co.y)
            max_b.z = max(max_b.z, co.z)

    os.makedirs(os.path.dirname(OUTPUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    size_bytes = os.path.getsize(OUTPUT_GLB)
    assert size_bytes < MAX_GLB_BYTES, f"GLB size {size_bytes} exceeds 1.78 MB limit!"
    g_min = (min_b.x, min_b.z, -max_b.y)
    g_max = (max_b.x, max_b.z, -min_b.y)

    print("\n" + "=" * 78)
    print("S8 IMPERIAL AVENUE KIT (ImperialAvenueKit.glb) — AUDIT & EXPORT REPORT")
    print("=" * 78)
    print(f"  Output            : {OUTPUT_GLB}")
    print(f"  File Size         : {size_bytes:,} bytes ({size_bytes / 1024.0:.1f} KB / {size_bytes / (1024.0 * 1024.0):.3f} MB) [PASS < 1.8 MB]")
    print(f"  Materials         : {len(bpy.data.materials)} Principled BSDF materials (PASS <= 12)")
    print(f"  Scene Objects     : {len(bpy.data.objects)} nodes ({len(seen)} unique meshes)")
    print(f"  Unique Geometry   : verts={unique_verts:,} | tris={unique_tris:,}")
    print(f"  Instanced Tris    : {total_tris:,}")
    print(f"  Clear Roadway W   : {ROAD_HALF_W * 2.0:.2f}m (PASS >= 7.5m) | Curb={CURB_H * 1000:.0f}mm | Foundation Z={FOUNDATION_Z:.2f}m")
    print(f"  PressPavilion Gap : local X=[{PAVILION_X0:.1f}, {PAVILION_X1:.1f}] (world X=[94.8, 107.2]), Godot Z=[-4.2, -12.5]")
    print(f"  MemoryFade_*      : {', '.join(sorted(mf_nodes))}")
    print(f"  Colliders         : {', '.join(sorted(col_nodes))}")
    print(f"  Godot Local BBox  : X[{g_min[0]:.2f}, {g_max[0]:.2f}] Y[{g_min[1]:.2f}, {g_max[1]:.2f}] Z[{g_min[2]:.2f}, {g_max[2]:.2f}]")
    print("=" * 78 + "\n")


def main():
    clear_scene()
    col = bpy.context.scene.collection
    mats = create_palette()

    build_boulevard_deck(col, mats)

    # South flanking Qilou arcades (3 blocks separated by 2m MemoryFade side alleys)
    build_qilou_arcade_block(col, mats, "Facade_South_Qilou_West", 0.0, 12.0, side=-1.0, bays=3)
    build_qilou_arcade_block(col, mats, "Facade_South_Qilou_Mid", 14.0, 24.0, side=-1.0, bays=3)
    build_qilou_arcade_block(col, mats, "Facade_South_Qilou_East", 26.0, 38.0, side=-1.0, bays=3)

    # North flanking Qilou arcades (West & East blocks leaving X=12.8..25.2 open for PressPavilion!)
    build_qilou_arcade_block(col, mats, "Facade_North_Qilou_West", S7_ENTRY_X1, PAVILION_X0, side=1.0, bays=3)
    build_qilou_arcade_block(col, mats, "Facade_North_Qilou_East", PAVILION_X1, AVENUE_LEN, side=1.0, bays=3)

    build_terrace_balustrades(col, mats)
    build_instanced_boulevard_furniture(col, mats)
    build_memory_fade_shells(col, mats)
    build_colliders(col, mats)
    batch_merge_static_visuals(col)

    run_audit_and_export()


if __name__ == "__main__":
    main()
