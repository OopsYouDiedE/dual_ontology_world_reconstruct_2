"""
Blender 5.3.0 Procedural Modeling Script — Chongqing Historical Urban & Botanical Micro-Props
Asset: assets/architecture/prologue/UrbanBotanicalPropsKit.glb
Repo:  /home/spark/dual_ontology_world_reconstruct_2

Contains 12 clean named root objects at local origin (0, 0, 0) for MultiMeshInstance3D pooling:
  Botanical (1890-1920 Chongqing Huangge Banyan / Cliff Ficus, ZERO lollipop spheres):
    1. HuanggeTree_CliffRoot
    2. HuanggeTree_PlazaCanopy
    3. HuanggeTree_WallSapling
  Treaty-Port Street & Utility Micro-Props:
    4. CastIronGasLamp_1900        (strict height = 3.60m, clears S6 underside from S5 Y=12.0m)
    5. WoodenTelegraphPole_1900    (height = 5.80m, twin crossarms, ceramic petticoat insulators)
    6. StoneBollard_Chain
    7. BambooTeaStool_Table
    8. EnamelStreetSign_Post
    9. CoalBrazier_Stove
   10. StoneDrainGrate_Curb
   11. HangingClothSign_Banner
   12. WoodenHandcart_RickshawWheel

Engineering constraints:
  - <= 10 clean Principled BSDF materials (Ligne Claire retro-gouache palette)
  - export_yup=True, local ground contact at Blender Z=0 (Godot Y=0)
  - Clean outward normals, box-projected UVs, sharp/smooth shading
  - Exported GLB strictly < 2.0 MB (target 0.4-1.4 MB)
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_GLB = os.path.join(REPO_ROOT, "assets", "architecture", "prologue", "UrbanBotanicalPropsKit.glb")
MAX_GLB_BYTES = int(1.95 * 1024 * 1024)


# ---------------------------------------------------------------------------
# Material Palette (10 clean Principled BSDF materials)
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
    roughness: float = 0.85,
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
    mats = [
        ("bark", make_material("Mat_HuanggeBark", "#5C4C3E", roughness=0.90, metallic=0.0)),
        ("leaf_sun", make_material("Mat_FoliageSunlit", "#4E6B47", roughness=0.66, metallic=0.0)),
        ("leaf_shade", make_material("Mat_FoliageShade", "#2F4532", roughness=0.74, metallic=0.0)),
        ("iron", make_material("Mat_CastIron", "#2B2E33", roughness=0.44, metallic=0.78)),
        ("stone", make_material("Mat_Bluestone", "#9A9287", roughness=0.86, metallic=0.0)),
        ("timber", make_material("Mat_AgedTimber", "#5A3924", roughness=0.72, metallic=0.0)),
        ("brass", make_material("Mat_BrassTrim", "#D6B15E", roughness=0.22, metallic=0.92)),
        ("glow", make_material(
            "Mat_WarmGlow", "#FFBA52", roughness=0.24, metallic=0.0,
            emission_hex="#FFBA52", emission_strength=4.5
        )),
        ("porcelain", make_material("Mat_PorcelainEnamel", "#ECE9E1", roughness=0.22, metallic=0.0)),
        ("cobalt", make_material("Mat_EnamelCobaltCloth", "#284B7A", roughness=0.40, metallic=0.05)),
    ]
    mat_list = [m for _, m in mats]
    mat_idx = {k: i for i, (k, _) in enumerate(mats)}
    return mat_list, mat_idx


# ---------------------------------------------------------------------------
# BMesh Geometry & UV Helpers
# ---------------------------------------------------------------------------

def apply_box_uvs(bm: bmesh.types.BMesh, scale: float = 0.8):
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def finalize_mesh(name: str, bm: bmesh.types.BMesh, materials: list, uv_scale: float = 0.8):
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    degen = [f for f in bm.faces if f.calc_area() < 1e-8]
    if degen:
        bmesh.ops.delete(bm, geom=degen, context="FACES")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    apply_box_uvs(bm, scale=uv_scale)

    # Keep only actually referenced material slots per object for lean GLB
    used_indices = sorted({f.material_index for f in bm.faces})
    remap = {old_i: new_i for new_i, old_i in enumerate(used_indices)}
    for f in bm.faces:
        f.material_index = remap[f.material_index]

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for old_i in used_indices:
        mesh.materials.append(materials[old_i])

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = (0.0, 0.0, 0.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    return obj


def _set_faces(faces, mat_idx: int, smooth: bool):
    for f in faces:
        f.material_index = mat_idx
        f.smooth = smooth


def add_box(bm, center, size, mat_idx: int, rot_euler=None, bevel: float = 0.0, smooth: bool = False):
    sx, sy, sz = size
    if sx <= 1e-5 or sy <= 1e-5 or sz <= 1e-5:
        return
    mat = Matrix.Translation(Vector(center))
    if rot_euler is not None:
        rx, ry, rz = rot_euler
        mat = mat @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X")
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat @ Matrix.Diagonal((sx, sy, sz, 1.0)))
    vset = set(res["verts"])
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
    _set_faces(faces, mat_idx, smooth)
    if bevel > 0.0:
        edges = list({e for f in faces for e in f.edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        for f in bev.get("faces", []):
            f.material_index = mat_idx
            f.smooth = smooth


def add_frustum(
    bm,
    p0: Vector,
    p1: Vector,
    r0: float,
    r1: float,
    segments: int,
    mat_idx: int,
    smooth: bool = True,
    cap_ends: bool = True,
):
    axis = p1 - p0
    length = axis.length
    if length < 1e-5:
        return
    z_dir = axis.normalized()
    up = Vector((0.0, 0.0, 1.0)) if abs(z_dir.z) < 0.95 else Vector((1.0, 0.0, 0.0))
    x_dir = up.cross(z_dir).normalized()
    y_dir = z_dir.cross(x_dir).normalized()

    ring0 = []
    ring1 = []
    for i in range(segments):
        ang = 2.0 * math.pi * i / segments
        ca, sa = math.cos(ang), math.sin(ang)
        radial = x_dir * ca + y_dir * sa
        ring0.append(bm.verts.new(p0 + radial * r0))
        ring1.append(bm.verts.new(p1 + radial * r1))

    new_faces = []
    for i in range(segments):
        ni = (i + 1) % segments
        try:
            f = bm.faces.new((ring0[i], ring0[ni], ring1[ni], ring1[i]))
            new_faces.append(f)
        except ValueError:
            pass
    _set_faces(new_faces, mat_idx, smooth)

    if cap_ends:
        if r0 > 1e-5:
            try:
                f0 = bm.faces.new(list(reversed(ring0)))
                f0.material_index = mat_idx
                f0.smooth = False
            except ValueError:
                pass
        if r1 > 1e-5:
            try:
                f1 = bm.faces.new(ring1)
                f1.material_index = mat_idx
                f1.smooth = False
            except ValueError:
                pass


def add_tube_path(
    bm,
    points: list,
    radii: list,
    segments: int,
    mat_idx: int,
    smooth: bool = True,
    cap_start: bool = True,
    cap_end: bool = True,
    rib_amp: float = 0.0,
    rib_freq: int = 5,
    twist_rate: float = 0.0,
):
    """Sweep a multi-section organic or bent tube along a 3D polyline."""
    assert len(points) >= 2 and len(points) == len(radii)
    rings = []
    prev_x = None

    for k, (pt, rad) in enumerate(zip(points, radii)):
        if k == 0:
            tan = (points[1] - points[0]).normalized()
        elif k == len(points) - 1:
            tan = (points[-1] - points[-2]).normalized()
        else:
            t_in = (points[k] - points[k - 1]).normalized()
            t_out = (points[k + 1] - points[k]).normalized()
            tan = (t_in + t_out)
            tan = tan.normalized() if tan.length > 1e-5 else t_out

        if prev_x is None:
            ref = Vector((0.0, 0.0, 1.0)) if abs(tan.z) < 0.92 else Vector((1.0, 0.0, 0.0))
            x_dir = ref.cross(tan).normalized()
        else:
            x_dir = prev_x - tan * prev_x.dot(tan)
            if x_dir.length < 1e-5:
                ref = Vector((1.0, 0.0, 0.0)) if abs(tan.x) < 0.9 else Vector((0.0, 1.0, 0.0))
                x_dir = ref.cross(tan).normalized()
            else:
                x_dir.normalize()
        y_dir = tan.cross(x_dir).normalized()
        prev_x = x_dir

        twist = twist_rate * k
        ring = []
        for i in range(segments):
            ang = 2.0 * math.pi * i / segments + twist
            r_eff = rad * (1.0 + rib_amp * math.sin(rib_freq * ang))
            radial = x_dir * math.cos(ang) + y_dir * math.sin(ang)
            ring.append(bm.verts.new(pt + radial * r_eff))
        rings.append(ring)

    side_faces = []
    for k in range(len(rings) - 1):
        rA, rB = rings[k], rings[k + 1]
        for i in range(segments):
            ni = (i + 1) % segments
            try:
                side_faces.append(bm.faces.new((rA[i], rA[ni], rB[ni], rB[i])))
            except ValueError:
                pass
    _set_faces(side_faces, mat_idx, smooth)

    if cap_start and radii[0] > 1e-5:
        try:
            f0 = bm.faces.new(list(reversed(rings[0])))
            f0.material_index = mat_idx
            f0.smooth = False
        except ValueError:
            pass
    if cap_end and radii[-1] > 1e-5:
        try:
            f1 = bm.faces.new(rings[-1])
            f1.material_index = mat_idx
            f1.smooth = False
        except ValueError:
            pass


def add_lathe_profile(
    bm,
    center_xy: tuple,
    profile_rz: list,
    segments: int,
    mat_idx: int,
    smooth: bool = True,
    cap_bottom: bool = True,
    cap_top: bool = True,
):
    """Build a solid surface of revolution from (radius, z) pairs."""
    cx, cy = center_xy
    rings = []
    for r, z in profile_rz:
        ring = []
        for i in range(segments):
            ang = 2.0 * math.pi * i / segments
            ring.append(bm.verts.new(Vector((cx + r * math.cos(ang), cy + r * math.sin(ang), z))))
        rings.append(ring)

    faces = []
    for k in range(len(rings) - 1):
        rA, rB = rings[k], rings[k + 1]
        for i in range(segments):
            ni = (i + 1) % segments
            try:
                faces.append(bm.faces.new((rA[i], rA[ni], rB[ni], rB[i])))
            except ValueError:
                pass
    _set_faces(faces, mat_idx, smooth)

    if cap_bottom and profile_rz[0][0] > 1e-5:
        try:
            f0 = bm.faces.new(list(reversed(rings[0])))
            f0.material_index = mat_idx
            f0.smooth = False
        except ValueError:
            pass
    if cap_top and profile_rz[-1][0] > 1e-5:
        try:
            f1 = bm.faces.new(rings[-1])
            f1.material_index = mat_idx
            f1.smooth = False
        except ValueError:
            pass


def add_torus_ring(
    bm,
    center: Vector,
    normal_axis: Vector,
    major_r: float,
    minor_r: float,
    major_segs: int,
    minor_segs: int,
    mat_idx: int,
    smooth: bool = True,
):
    z_dir = normal_axis.normalized()
    ref = Vector((0.0, 0.0, 1.0)) if abs(z_dir.z) < 0.92 else Vector((1.0, 0.0, 0.0))
    x_dir = ref.cross(z_dir).normalized()
    y_dir = z_dir.cross(x_dir).normalized()

    rings = []
    for i in range(major_segs):
        theta = 2.0 * math.pi * i / major_segs
        radial_dir = x_dir * math.cos(theta) + y_dir * math.sin(theta)
        ring_center = center + radial_dir * major_r
        ring = []
        for j in range(minor_segs):
            phi = 2.0 * math.pi * j / minor_segs
            offset = radial_dir * (minor_r * math.cos(phi)) + z_dir * (minor_r * math.sin(phi))
            ring.append(bm.verts.new(ring_center + offset))
        rings.append(ring)

    faces = []
    for i in range(major_segs):
        ni = (i + 1) % major_segs
        for j in range(minor_segs):
            nj = (j + 1) % minor_segs
            try:
                faces.append(bm.faces.new((rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj])))
            except ValueError:
                pass
    _set_faces(faces, mat_idx, smooth)


def add_foliage_cluster_plate(
    bm,
    center: Vector,
    width: float,
    length: float,
    thickness: float,
    rot_euler: tuple,
    mat_idx: int,
    arch: float = 0.42,
    rng: random.Random = None,
):
    """
    Create a volumetric, multi-tiered Ligne Claire gouache foliage dome/mound puff
    (asymmetrical faceted sculptural crown volume — never a flat pancake disc or smooth sphere).
    Uses 3 organic undulating rings (tucked underside, scalloped equatorial skirt, rotated upper
    shoulder) plus an off-center crown apex for lush silhouettes from side, 3/4, and top views.
    """
    rx, ry, rz = rot_euler
    rot_m = Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X")
    xf = Matrix.Translation(center) @ rot_m

    # 8-point asymmetric scalloped organic lobe perimeter
    perimeter = [
        (0.02, -0.52),
        (0.38, -0.36),
        (0.54, -0.02),
        (0.40, 0.35),
        (0.04, 0.54),
        (-0.34, 0.38),
        (-0.52, 0.04),
        (-0.36, -0.34),
    ]
    n_pts = len(perimeter)
    dome_h = max(thickness, arch, max(width, length) * (rng.uniform(0.44, 0.62) if rng else 0.52))
    belly_drop = dome_h * (rng.uniform(0.24, 0.34) if rng else 0.28)

    apex_ox = width * (rng.uniform(-0.10, 0.10) if rng else 0.0)
    apex_oy = length * (rng.uniform(-0.10, 0.10) if rng else 0.0)

    top_apex = bm.verts.new(xf @ Vector((apex_ox, apex_oy, dome_h)))
    bot_center = bm.verts.new(xf @ Vector((0.0, 0.0, -belly_drop * 0.62)))

    bot_ring = []
    mid_ring = []
    shd_ring = []
    shd_rot = 0.24  # Twist upper shoulder facets slightly for sculptural gouache planes
    c_sr, s_sr = math.cos(shd_rot), math.sin(shd_rot)

    for (px, py) in perimeter:
        j_mid = rng.uniform(0.84, 1.18) if rng else 1.0
        j_shd = rng.uniform(0.86, 1.14) if rng else 1.0
        z_und = dome_h * (rng.uniform(-0.09, 0.11) if rng else 0.0)
        z_shd_j = dome_h * (rng.uniform(-0.06, 0.08) if rng else 0.0)

        # Equatorial wide scalloped skirt
        mx = px * width * j_mid
        my = py * length * j_mid
        mid_ring.append(bm.verts.new(xf @ Vector((mx, my, z_und))))

        # Tucked lower underside ring (gives full belly volume from side/low camera angles)
        bx = mx * 0.68
        by = my * 0.68
        bot_ring.append(bm.verts.new(xf @ Vector((bx, by, -belly_drop + z_und * 0.45))))

        # Upper crown shoulder ring (puffed dome transition)
        spx = (px * c_sr - py * s_sr) * 0.62 * j_shd
        spy = (px * s_sr + py * c_sr) * 0.62 * j_shd
        sx = spx * width + apex_ox * 0.45
        sy = spy * length + apex_oy * 0.45
        shd_ring.append(bm.verts.new(xf @ Vector((sx, sy, dome_h * 0.68 + z_shd_j))))

    faces = []
    for i in range(n_pts):
        ni = (i + 1) % n_pts
        try:
            faces.append(bm.faces.new((bot_center, bot_ring[ni], bot_ring[i])))
            faces.append(bm.faces.new((bot_ring[i], bot_ring[ni], mid_ring[ni], mid_ring[i])))
            faces.append(bm.faces.new((mid_ring[i], mid_ring[ni], shd_ring[ni], shd_ring[i])))
            faces.append(bm.faces.new((top_apex, shd_ring[i], shd_ring[ni])))
        except ValueError:
            pass
    # Crisp flat-shaded facets for Ligne Claire gouache cel-shading
    _set_faces(faces, mat_idx, smooth=False)


def add_canopy_bough_pads(bm, tip: Vector, bough_dir: Vector, scale: float, m_sun: int, m_shade: int, rng: random.Random, pad_count: int = 5):
    """Place an organic layered cluster of overlapping gouache foliage domes around a bough tip."""
    # Central upper crown puff anchoring the bough tip so the canopy reads as a full mound
    crown_pos = tip + Vector((rng.uniform(-0.10, 0.10) * scale, rng.uniform(-0.10, 0.10) * scale, scale * rng.uniform(0.24, 0.42))) + bough_dir * (scale * 0.12)
    add_foliage_cluster_plate(
        bm,
        crown_pos,
        scale * rng.uniform(0.86, 1.12),
        scale * rng.uniform(0.90, 1.18),
        scale * rng.uniform(0.46, 0.60),
        (rng.uniform(-0.24, 0.24), rng.uniform(-0.24, 0.24), rng.uniform(0.0, math.tau)),
        m_sun,
        arch=scale * rng.uniform(0.46, 0.62),
        rng=rng,
    )

    # Surrounding asymmetric tiered puffs (mix of lower shaded belly mounds and upper sunlit lobes)
    for i in range(pad_count):
        ang = (2.0 * math.pi * i / pad_count) + rng.uniform(-0.42, 0.42)
        rad = scale * rng.uniform(0.30, 0.72)
        is_upper = (i % 2 == 0)
        z_off = scale * (rng.uniform(0.10, 0.44) if is_upper else rng.uniform(-0.22, 0.08))
        pos = tip + Vector((math.cos(ang) * rad, math.sin(ang) * rad, z_off)) + bough_dir * (scale * 0.18)
        w = scale * rng.uniform(0.70, 1.08)
        l = scale * rng.uniform(0.78, 1.18)
        dome_h = scale * rng.uniform(0.38, 0.58)
        # Outward-draping tilt so outer lobes spill naturally off the bough
        drape = rng.uniform(0.16, 0.42)
        tilt_x = math.sin(ang) * drape + rng.uniform(-0.18, 0.18)
        tilt_y = -math.cos(ang) * drape + rng.uniform(-0.18, 0.18)
        rot_z = ang + rng.uniform(-0.55, 0.55)
        mat_idx = m_sun if is_upper else m_shade
        add_foliage_cluster_plate(
            bm, pos, w, l, dome_h, (tilt_x, tilt_y, rot_z), mat_idx,
            arch=dome_h, rng=rng
        )


def add_aerial_root_curtain(bm, start: Vector, length: float, mat_idx: int, rng: random.Random, r_top: float = 0.032):
    """Hanging Chongqing banyan aerial root (气生根) with gentle organic sway."""
    segs = 4
    pts = [start]
    rads = [r_top]
    sway_x = rng.uniform(-0.14, 0.14)
    sway_y = rng.uniform(-0.14, 0.14)
    for s in range(1, segs + 1):
        t = s / segs
        wiggle_x = sway_x * math.sin(t * math.pi * 1.4) + rng.uniform(-0.04, 0.04) * t
        wiggle_y = sway_y * math.cos(t * math.pi * 1.2) + rng.uniform(-0.04, 0.04) * t
        pts.append(Vector((start.x + wiggle_x, start.y + wiggle_y, start.z - length * t)))
        rads.append(max(0.010, r_top * (1.0 - 0.65 * t)))
    add_tube_path(bm, pts, rads, segments=5, mat_idx=mat_idx, smooth=True)


# ---------------------------------------------------------------------------
# 1-3. Chongqing Huangge Banyan / Cliff Ficus (黄葛树 / 小叶榕)
# ---------------------------------------------------------------------------

def build_huangge_cliff_root(materials, m_idx):
    """Variant 1: Cliff-clinging Huangge Banyan with cascading aerial roots over masonry."""
    rng = random.Random(1901)
    bm = bmesh.new()
    m_bark = m_idx["bark"]
    m_sun = m_idx["leaf_sun"]
    m_shade = m_idx["leaf_sun"]  # consolidated to 2 DC per tree (bark + foliage)

    # Gnarled trunk emerging horizontally from cliff (-Y) and curving upward (+Z, +Y)
    trunk_pts = [
        Vector((0.0, -0.35, 0.05)),
        Vector((0.08, 0.25, 0.45)),
        Vector((-0.06, 0.88, 1.05)),
        Vector((0.12, 1.35, 1.85)),
        Vector((0.05, 1.65, 2.55)),
    ]
    trunk_rads = [0.34, 0.29, 0.25, 0.20, 0.14]
    add_tube_path(bm, trunk_pts, trunk_rads, segments=8, mat_idx=m_bark, smooth=True, rib_amp=0.14, rib_freq=5, twist_rate=0.22)

    # 7 asymmetric, curved, rock-hugging banyan roots wrapping organically down the cliff face
    # (segmented S-curves & crooked masonry-gripping bends — never straight icicle spikes)
    cliff_root_specs = [
        # (control points list, radii list)
        (
            [
                Vector((-0.24, -0.24, 0.24)),
                Vector((-0.56, -0.18, -0.05)),
                Vector((-0.94, -0.26, -0.46)),
                Vector((-0.82, -0.32, -0.96)),
                Vector((-1.16, -0.25, -1.48)),
                Vector((-1.28, -0.30, -1.92)),
            ],
            [0.145, 0.115, 0.088, 0.064, 0.038, 0.018],
        ),
        (
            [
                Vector((-0.14, -0.16, 0.18)),
                Vector((-0.36, -0.10, -0.24)),
                Vector((-0.62, -0.22, -0.68)),
                Vector((-0.50, -0.29, -1.24)),
                Vector((-0.74, -0.24, -1.78)),
            ],
            [0.125, 0.095, 0.070, 0.045, 0.020],
        ),
        (
            [
                Vector((-0.05, -0.26, 0.20)),
                Vector((-0.18, -0.20, -0.32)),
                Vector((0.04, -0.28, -0.82)),
                Vector((-0.14, -0.33, -1.36)),
                Vector((-0.22, -0.27, -2.02)),
            ],
            [0.140, 0.108, 0.080, 0.052, 0.022],
        ),
        (
            [
                Vector((0.08, -0.14, 0.16)),
                Vector((0.26, -0.12, -0.28)),
                Vector((0.18, -0.24, -0.76)),
                Vector((0.36, -0.28, -1.22)),
                Vector((0.28, -0.24, -1.62)),
            ],
            [0.115, 0.086, 0.062, 0.038, 0.018],
        ),
        (
            [
                Vector((0.18, -0.22, 0.22)),
                Vector((0.48, -0.16, -0.14)),
                Vector((0.76, -0.25, -0.62)),
                Vector((0.64, -0.31, -1.16)),
                Vector((0.92, -0.26, -1.68)),
                Vector((1.04, -0.30, -1.98)),
            ],
            [0.138, 0.105, 0.082, 0.058, 0.034, 0.016],
        ),
        (
            [
                Vector((0.25, -0.28, 0.18)),
                Vector((0.62, -0.24, -0.02)),
                Vector((0.98, -0.20, -0.38)),
                Vector((1.18, -0.28, -0.84)),
                Vector((1.06, -0.32, -1.24)),
            ],
            [0.110, 0.082, 0.058, 0.036, 0.016],
        ),
        (
            [
                Vector((-0.20, -0.30, 0.14)),
                Vector((-0.52, -0.32, -0.12)),
                Vector((-0.78, -0.28, -0.36)),
                Vector((-1.12, -0.24, -0.66)),
                Vector((-1.24, -0.30, -0.96)),
            ],
            [0.098, 0.074, 0.052, 0.032, 0.015],
        ),
    ]
    for root_pts, root_rads in cliff_root_specs:
        add_tube_path(bm, root_pts, root_rads, segments=6, mat_idx=m_bark, smooth=True, rib_amp=0.10, rib_freq=4)

    # 4 secondary forked rootlets wrapping laterally across cliff stone ledges
    fork_specs = [
        (
            [Vector((-0.94, -0.26, -0.46)), Vector((-1.18, -0.22, -0.64)), Vector((-1.36, -0.27, -0.98)), Vector((-1.26, -0.30, -1.28))],
            [0.056, 0.042, 0.028, 0.014],
        ),
        (
            [Vector((-0.18, -0.20, -0.32)), Vector((-0.44, -0.18, -0.56)), Vector((-0.34, -0.24, -0.92)), Vector((-0.52, -0.28, -1.22))],
            [0.060, 0.044, 0.028, 0.014],
        ),
        (
            [Vector((0.48, -0.16, -0.14)), Vector((0.42, -0.20, -0.52)), Vector((0.58, -0.26, -0.92)), Vector((0.46, -0.30, -1.32))],
            [0.058, 0.042, 0.026, 0.014],
        ),
        (
            [Vector((0.76, -0.25, -0.62)), Vector((1.02, -0.22, -0.82)), Vector((1.22, -0.27, -1.16)), Vector((1.14, -0.30, -1.48))],
            [0.054, 0.038, 0.024, 0.012],
        ),
    ]
    for f_pts, f_rads in fork_specs:
        add_tube_path(bm, f_pts, f_rads, segments=5, mat_idx=m_bark, smooth=True)

    # 4 asymmetric gnarled boughs spreading outward over the alley
    boughs = [
        [Vector((0.12, 1.35, 1.85)), Vector((-0.65, 1.78, 2.42)), Vector((-1.45, 2.10, 2.72))],
        [Vector((0.12, 1.35, 1.85)), Vector((0.88, 1.85, 2.38)), Vector((1.62, 2.15, 2.65))],
        [Vector((0.05, 1.65, 2.55)), Vector((0.15, 2.35, 3.05)), Vector((0.25, 2.95, 3.22))],
        [Vector((0.05, 1.65, 2.55)), Vector((-0.38, 1.42, 3.28)), Vector((-0.72, 1.18, 3.68))],
    ]
    for b_idx, b_pts in enumerate(boughs):
        add_tube_path(bm, b_pts, [0.15, 0.10, 0.055], segments=7, mat_idx=m_bark, smooth=True, rib_amp=0.08, rib_freq=4)
        # Hanging aerial root curtains from underside of boughs
        for r_i in range(3):
            anchor = b_pts[1].lerp(b_pts[2], 0.25 + 0.30 * r_i) - Vector((0.0, 0.0, 0.04))
            add_aerial_root_curtain(bm, anchor, rng.uniform(1.35, 2.35), m_bark, rng, r_top=0.026)
        b_dir = (b_pts[2] - b_pts[1]).normalized()
        add_canopy_bough_pads(bm, b_pts[2], b_dir, scale=1.16, m_sun=m_sun, m_shade=m_shade, rng=rng, pad_count=5)
        # Secondary mid-bough cluster for lush layered silhouette
        add_canopy_bough_pads(bm, b_pts[1] + Vector((0.0, 0.0, 0.24)), b_dir, scale=0.86, m_sun=m_sun, m_shade=m_shade, rng=rng, pad_count=3)

    return finalize_mesh("HuanggeTree_CliffRoot", bm, materials, uv_scale=0.6)


def build_huangge_plaza_canopy(materials, m_idx):
    """Variant 2: Grand plaza/avenue Huangge Banyan in 1.80x1.80m granite pit + cast-iron radial grate."""
    rng = random.Random(1902)
    bm = bmesh.new()
    m_bark = m_idx["bark"]
    m_sun = m_idx["leaf_sun"]
    m_shade = m_idx["leaf_sun"]  # consolidated to 2 DC per tree (bark + foliage)
    m_stone = m_idx["bark"]  # consolidated to 2 DC (bark + foliage)
    m_iron = m_idx["bark"]

    # 1.80m x 1.80m granite-coped tree pit (0.16m high bench curb)
    curb_w = 1.80
    curb_t = 0.22
    curb_h = 0.16
    half = curb_w * 0.5
    inner_half = half - curb_t
    # 4 granite coping rails
    add_box(bm, (0.0, half - curb_t * 0.5, curb_h * 0.5), (curb_w, curb_t, curb_h), m_stone, bevel=0.015)
    add_box(bm, (0.0, -half + curb_t * 0.5, curb_h * 0.5), (curb_w, curb_t, curb_h), m_stone, bevel=0.015)
    add_box(bm, (half - curb_t * 0.5, 0.0, curb_h * 0.5), (curb_t, curb_w - 2 * curb_t, curb_h), m_stone, bevel=0.015)
    add_box(bm, (-half + curb_t * 0.5, 0.0, curb_h * 0.5), (curb_t, curb_w - 2 * curb_t, curb_h), m_stone, bevel=0.015)
    # Recessed dark soil bed inside pit
    add_box(bm, (0.0, 0.0, 0.04), (inner_half * 2.0, inner_half * 2.0, 0.08), m_bark)

    # Victorian cast-iron radial tree grate (Z = 0.135m, central Ø0.75m aperture)
    grate_z = 0.135
    add_torus_ring(bm, Vector((0.0, 0.0, grate_z)), Vector((0.0, 0.0, 1.0)), 0.38, 0.022, 16, 6, m_iron, smooth=False)
    add_torus_ring(bm, Vector((0.0, 0.0, grate_z)), Vector((0.0, 0.0, 1.0)), 0.56, 0.018, 16, 6, m_iron, smooth=False)
    # 12 radial cast-iron grate ribs connecting inner collar to granite curb
    for i in range(12):
        ang = 2.0 * math.pi * i / 12
        c, s = math.cos(ang), math.sin(ang)
        r_end = min(inner_half / max(abs(c), 1e-4), inner_half / max(abs(s), 1e-4))
        p0 = Vector((c * 0.38, s * 0.38, grate_z))
        p1 = Vector((c * r_end, s * r_end, grate_z))
        add_frustum(bm, p0, p1, 0.016, 0.016, 4, m_iron, smooth=False)

    # Gnarled twisting main trunk (Z = 0.08..2.65m)
    trunk_pts = [
        Vector((0.0, 0.0, 0.08)),
        Vector((0.06, -0.04, 0.78)),
        Vector((-0.08, 0.08, 1.52)),
        Vector((0.04, 0.12, 2.25)),
        Vector((0.02, 0.08, 2.75)),
    ]
    trunk_rads = [0.34, 0.28, 0.25, 0.22, 0.18]
    add_tube_path(bm, trunk_pts, trunk_rads, segments=8, mat_idx=m_bark, smooth=True, rib_amp=0.16, rib_freq=6, twist_rate=0.26)

    # 6 flared buttress roots gripping the iron grate and tree-pit rim
    for i in range(6):
        ang = 2.0 * math.pi * i / 6 + rng.uniform(-0.18, 0.18)
        c, s = math.cos(ang), math.sin(ang)
        r_pts = [
            Vector((c * 0.18, s * 0.18, 0.72)),
            Vector((c * 0.34, s * 0.34, 0.34)),
            Vector((c * 0.56, s * 0.56, 0.16)),
            Vector((c * 0.72, s * 0.72, 0.10)),
        ]
        add_tube_path(bm, r_pts, [0.13, 0.10, 0.065, 0.030], segments=6, mat_idx=m_bark, smooth=True)

    # 4 primary umbrella boughs radiating into wide canopy (height ~4.8m, crown Ø~5.4m)
    bough_specs = [
        (0.25, 2.25, 3.85),
        (1.85, 2.35, 4.10),
        (3.45, 2.15, 3.75),
        (4.95, 2.40, 4.00),
    ]
    for ang, reach, top_z in bough_specs:
        c, s = math.cos(ang), math.sin(ang)
        p_mid = Vector((c * reach * 0.52, s * reach * 0.52, 3.35 + rng.uniform(-0.15, 0.18)))
        p_tip = Vector((c * reach, s * reach, top_z))
        add_tube_path(bm, [trunk_pts[-1], p_mid, p_tip], [0.16, 0.11, 0.055], segments=7, mat_idx=m_bark, smooth=True, rib_amp=0.08, rib_freq=4)
        # Hanging aerial root curtains under primary boughs
        for r_i in range(2):
            anchor = trunk_pts[-1].lerp(p_tip, 0.38 + 0.28 * r_i) - Vector((0.0, 0.0, 0.05))
            add_aerial_root_curtain(bm, anchor, rng.uniform(1.45, 2.15), m_bark, rng, r_top=0.025)
        b_dir = (p_tip - p_mid).normalized()
        add_canopy_bough_pads(bm, p_tip, b_dir, scale=1.24, m_sun=m_sun, m_shade=m_shade, rng=rng, pad_count=5)
        add_canopy_bough_pads(bm, p_mid + Vector((0.0, 0.0, 0.34)), b_dir, scale=1.02, m_sun=m_sun, m_shade=m_shade, rng=rng, pad_count=3)

    # Crown apex volumetric sunlit canopy mounds
    add_canopy_bough_pads(bm, Vector((0.0, 0.05, 4.35)), Vector((0.0, 0.0, 1.0)), scale=1.18, m_sun=m_sun, m_shade=m_shade, rng=rng, pad_count=4)

    return finalize_mesh("HuanggeTree_PlazaCanopy", bm, materials, uv_scale=0.6)


def build_huangge_wall_sapling(materials, m_idx):
    """Variant 3: Compact cliff/wall-crevice Ficus sapling with clinging wall roots."""
    rng = random.Random(1903)
    bm = bmesh.new()
    m_bark = m_idx["bark"]
    m_sun = m_idx["leaf_sun"]
    m_shade = m_idx["leaf_sun"]  # consolidated to 2 DC per tree (bark + foliage)

    # Twisted sapling stem emerging from stone wall crevice
    stem_pts = [
        Vector((0.0, -0.10, 0.02)),
        Vector((0.06, 0.24, 0.28)),
        Vector((-0.05, 0.50, 0.72)),
        Vector((0.04, 0.68, 1.18)),
    ]
    add_tube_path(bm, stem_pts, [0.11, 0.085, 0.065, 0.042], segments=6, mat_idx=m_bark, smooth=True, rib_amp=0.10, rib_freq=4)

    # 5 curved, segmented clinging roots wrapping asymmetrically down the masonry wall
    wall_root_specs = [
        ([Vector((-0.06, -0.06, 0.04)), Vector((-0.24, -0.09, -0.12)), Vector((-0.44, -0.11, -0.34)), Vector((-0.38, -0.13, -0.62)), Vector((-0.54, -0.12, -0.84))], [0.046, 0.036, 0.026, 0.018, 0.010]),
        ([Vector((-0.03, -0.05, 0.02)), Vector((-0.14, -0.08, -0.22)), Vector((-0.06, -0.11, -0.48)), Vector((-0.18, -0.13, -0.76))], [0.042, 0.032, 0.020, 0.011]),
        ([Vector((0.02, -0.06, 0.03)), Vector((0.12, -0.08, -0.18)), Vector((0.05, -0.11, -0.44)), Vector((0.16, -0.13, -0.72)), Vector((0.10, -0.12, -0.92))], [0.045, 0.034, 0.024, 0.016, 0.010]),
        ([Vector((0.06, -0.06, 0.02)), Vector((0.26, -0.09, -0.14)), Vector((0.42, -0.11, -0.38)), Vector((0.36, -0.13, -0.66))], [0.040, 0.029, 0.019, 0.010]),
        ([Vector((0.08, -0.08, 0.05)), Vector((0.28, -0.10, -0.04)), Vector((0.48, -0.11, -0.22)), Vector((0.58, -0.13, -0.46))], [0.034, 0.024, 0.016, 0.009]),
    ]
    for r_pts, r_rads in wall_root_specs:
        add_tube_path(bm, r_pts, r_rads, segments=5, mat_idx=m_bark, smooth=True)

    # 3 forked twigs + layered gouache foliage plates
    twigs = [
        [stem_pts[2], Vector((-0.42, 0.76, 1.08)), Vector((-0.78, 0.92, 1.24))],
        [stem_pts[2], Vector((0.46, 0.80, 1.12)), Vector((0.82, 0.95, 1.32))],
        [stem_pts[3], Vector((0.06, 0.92, 1.54)), Vector((0.02, 1.08, 1.76))],
    ]
    for t_pts in twigs:
        add_tube_path(bm, t_pts, [0.048, 0.032, 0.018], segments=5, mat_idx=m_bark, smooth=True)
        add_aerial_root_curtain(bm, t_pts[1] - Vector((0.0, 0.0, 0.03)), rng.uniform(0.55, 0.95), m_bark, rng, r_top=0.014)
        add_canopy_bough_pads(bm, t_pts[2], (t_pts[2] - t_pts[1]).normalized(), scale=0.60, m_sun=m_sun, m_shade=m_shade, rng=rng, pad_count=4)

    return finalize_mesh("HuanggeTree_WallSapling", bm, materials, uv_scale=0.8)


# ---------------------------------------------------------------------------
# 4. CastIronGasLamp_1900 (STRICT HEIGHT = 3.60m)
# ---------------------------------------------------------------------------

def build_cast_iron_gas_lamp(materials, m_idx):
    """
    1900s Treaty-Port Cast-Iron Gas Street Lamp.
    Fluted octagonal plinth, scrolled cast-iron brackets, hexagonal glazed lantern
    housing with warm gas mantle and brass finial. Total height strictly 3.60m.
    """
    bm = bmesh.new()
    m_iron = m_idx["iron"]
    m_brass = m_idx["iron"]  # consolidated to 2 DC (iron + glow)
    m_glow = m_idx["glow"]

    # Octagonal stepped cast-iron plinth (Z = 0.00..0.68m)
    plinth_profile = [
        (0.22, 0.00),
        (0.22, 0.12),
        (0.18, 0.18),
        (0.17, 0.52),
        (0.19, 0.57),
        (0.13, 0.64),
        (0.105, 0.68),
    ]
    add_lathe_profile(bm, (0.0, 0.0), plinth_profile, segments=8, mat_idx=m_iron, smooth=False)

    # R19: Cast-iron fluted base torus collars & 4 plinth anchor ribs (within r<=0.22m bbox)
    add_torus_ring(bm, Vector((0.0, 0.0, 0.145)), Vector((0.0, 0.0, 1.0)), 0.190, 0.018, 12, 5, m_iron, smooth=True)
    add_torus_ring(bm, Vector((0.0, 0.0, 0.565)), Vector((0.0, 0.0, 1.0)), 0.178, 0.014, 12, 5, m_iron, smooth=True)
    for k in range(4):
        ang = k * (math.pi * 0.5) + math.pi * 0.25
        c, s = math.cos(ang), math.sin(ang)
        add_box(bm, (c * 0.172, s * 0.172, 0.35), (0.030, 0.022, 0.32), m_iron, rot_euler=(0.0, 0.0, ang))
    # Tapered fluted cast-iron column (Z = 0.68..2.72m)
    col_pts = [
        Vector((0.0, 0.0, 0.68)),
        Vector((0.0, 0.0, 1.40)),
        Vector((0.0, 0.0, 2.20)),
        Vector((0.0, 0.0, 2.72)),
    ]
    col_rads = [0.092, 0.078, 0.064, 0.056]
    add_tube_path(bm, col_pts, col_rads, segments=12, mat_idx=m_iron, smooth=True, rib_amp=0.06, rib_freq=6)

    # Decorative mid-collar & necking rings
    add_lathe_profile(bm, (0.0, 0.0), [(0.082, 1.38), (0.098, 1.42), (0.080, 1.46)], segments=12, mat_idx=m_iron, smooth=True)
    add_lathe_profile(bm, (0.0, 0.0), [(0.058, 2.66), (0.096, 2.72), (0.110, 2.76), (0.088, 2.82)], segments=12, mat_idx=m_iron, smooth=True)

    # Lamplighter ladder-rest crossbar (Z = 2.58m) with brass ball endcaps
    add_frustum(bm, Vector((-0.26, 0.0, 2.58)), Vector((0.26, 0.0, 2.58)), 0.015, 0.015, 8, m_iron, smooth=True)
    add_lathe_profile(bm, (-0.27, 0.0), [(0.008, 2.555), (0.024, 2.58), (0.008, 2.605)], segments=8, mat_idx=m_brass, smooth=True)
    add_lathe_profile(bm, (0.27, 0.0), [(0.008, 2.555), (0.024, 2.58), (0.008, 2.605)], segments=8, mat_idx=m_brass, smooth=True)

    # 3 Scrolled S-curve cast-iron support brackets under the lantern cradle (Z = 2.38..2.84m)
    for i in range(3):
        ang = 2.0 * math.pi * i / 3 + math.pi / 6
        c, s = math.cos(ang), math.sin(ang)
        scroll_pts = [
            Vector((c * 0.062, s * 0.062, 2.38)),
            Vector((c * 0.145, s * 0.145, 2.48)),
            Vector((c * 0.185, s * 0.185, 2.66)),
            Vector((c * 0.140, s * 0.140, 2.78)),
            Vector((c * 0.165, s * 0.165, 2.85)),
        ]
        add_tube_path(bm, scroll_pts, [0.014, 0.013, 0.013, 0.012, 0.012], segments=6, mat_idx=m_iron, smooth=True)

    # Hexagonal glazed lantern housing (Z = 2.84..3.36m)
    # Lower hexagonal gallery ring & upper cornice ring
    add_lathe_profile(bm, (0.0, 0.0), [(0.11, 2.82), (0.175, 2.86), (0.165, 2.89)], segments=6, mat_idx=m_iron, smooth=False)
    add_lathe_profile(bm, (0.0, 0.0), [(0.235, 3.24), (0.260, 3.28), (0.215, 3.31)], segments=6, mat_idx=m_iron, smooth=False)

    # 6 slender corner mullions flaring outward from bottom ring to upper cornice
    for i in range(6):
        ang = 2.0 * math.pi * i / 6
        c, s = math.cos(ang), math.sin(ang)
        p0 = Vector((c * 0.162, s * 0.162, 2.87))
        p1 = Vector((c * 0.236, s * 0.236, 3.26))
        add_frustum(bm, p0, p1, 0.011, 0.011, 4, m_iron, smooth=False)

    # Warm-gold luminous hexagonal lantern glass & inner gas mantle (Z = 2.89..3.25m)
    add_lathe_profile(
        bm, (0.0, 0.0),
        [(0.140, 2.89), (0.205, 3.24)],
        segments=6, mat_idx=m_glow, smooth=False
    )

    # Stepped hexagonal ventilator hood (Z = 3.28..3.47m)
    hood_profile = [
        (0.245, 3.28),
        (0.145, 3.38),
        (0.125, 3.40),
        (0.080, 3.45),
        (0.036, 3.47),
    ]
    add_lathe_profile(bm, (0.0, 0.0), hood_profile, segments=6, mat_idx=m_iron, smooth=False)

    # Turned brass finial spire peaking strictly at Z = 3.600m
    finial_profile = [
        (0.034, 3.47),
        (0.042, 3.495),
        (0.018, 3.525),
        (0.024, 3.545),
        (0.004, 3.600),
    ]
    add_lathe_profile(bm, (0.0, 0.0), finial_profile, segments=8, mat_idx=m_brass, smooth=True)

    return finalize_mesh("CastIronGasLamp_1900", bm, materials, uv_scale=1.0)


# ---------------------------------------------------------------------------
# 5. WoodenTelegraphPole_1900 (HEIGHT = 5.80m)
# ---------------------------------------------------------------------------

def build_wooden_telegraph_pole(materials, m_idx):
    """
    1900s Treaty-Port Creosote Timber Telegraph Pole (height = 5.80m).
    Tapered timber shaft, cast-iron base collar, twin crossarms with diagonal iron
    braces, 8 ceramic petticoat insulators, and staggered iron climbing pegs.
    """
    bm = bmesh.new()
    m_timber = m_idx["timber"]
    m_iron = m_idx["iron"]  # consolidated to 1 DC (timber)
    m_porc = m_idx["porcelain"]

    # Cast-iron base guard collar (Z = 0.00..0.42m)
    add_lathe_profile(bm, (0.0, 0.0), [(0.148, 0.003), (0.142, 0.38), (0.126, 0.42)], segments=10, mat_idx=m_iron, smooth=True)

    # Tapered creosote timber pole (Z = 0.00..5.72m)
    add_frustum(bm, Vector((0.0, 0.0, 0.0)), Vector((0.0, 0.0, 5.72)), 0.122, 0.072, 10, m_timber, smooth=True)

    # Conical iron/zinc weather cap peaking at Z = 5.80m
    add_lathe_profile(bm, (0.0, 0.0), [(0.082, 5.71), (0.076, 5.74), (0.006, 5.80)], segments=10, mat_idx=m_iron, smooth=False)

    # Twin timber crossarms with steel V-braces and 4 ceramic petticoat insulators each
    crossarms = [
        (4.92, 1.64, [-0.68, -0.34, 0.34, 0.68]),
        (5.42, 1.36, [-0.54, -0.26, 0.26, 0.54]),
    ]
    for arm_z, arm_w, ins_xs in crossarms:
        # Crossarm timber beam bolted to -Y face of pole
        arm_y = -0.095
        add_box(bm, (0.0, arm_y, arm_z), (arm_w, 0.09, 0.105), m_timber, bevel=0.008)
        # Mounting U-bolt collar plate
        add_box(bm, (0.0, 0.0, arm_z), (0.17, 0.22, 0.08), m_iron, bevel=0.005)
        # Diagonal flat-iron V-braces
        # R19: End-cap iron clamp bands (zero width/height growth, stays strictly <= 5.80m)
        for sx in (-1.0, 1.0):
            add_box(bm, (sx * (arm_w * 0.5 - 0.035), arm_y, arm_z), (0.024, 0.098, 0.112), m_iron)
        for sx in (-1.0, 1.0):
            p_pole = Vector((0.0, arm_y - 0.02, arm_z - 0.38))
            p_arm = Vector((sx * arm_w * 0.28, arm_y - 0.02, arm_z - 0.03))
            add_frustum(bm, p_pole, p_arm, 0.013, 0.013, 4, m_iron, smooth=False)

        # Ceramic petticoat insulators on vertical iron pins
        for ix in ins_xs:
            add_frustum(bm, Vector((ix, arm_y, arm_z + 0.04)), Vector((ix, arm_y, arm_z + 0.14)), 0.011, 0.010, 6, m_iron, smooth=True)
            ins_prof = [
                (0.036, arm_z + 0.125),
                (0.044, arm_z + 0.145),
                (0.028, arm_z + 0.165),
                (0.040, arm_z + 0.182),
                (0.024, arm_z + 0.202),
                (0.032, arm_z + 0.218),
                (0.016, arm_z + 0.236),
            ]
            add_lathe_profile(bm, (ix, arm_y), ins_prof, segments=8, mat_idx=m_porc, smooth=True)

    # Alternating forged-iron climbing pegs (Z = 1.80..4.50m)
    for k in range(8):
        pz = 1.80 + k * 0.38
        sx = 1.0 if k % 2 == 0 else -1.0
        add_frustum(bm, Vector((sx * 0.06, 0.0, pz)), Vector((sx * 0.21, 0.0, pz)), 0.010, 0.010, 6, m_iron, smooth=True)
        add_frustum(bm, Vector((sx * 0.20, 0.0, pz)), Vector((sx * 0.20, 0.0, pz + 0.045)), 0.010, 0.009, 6, m_iron, smooth=True)

    return finalize_mesh("WoodenTelegraphPole_1900", bm, materials, uv_scale=0.8)


# ---------------------------------------------------------------------------
# 6. StoneBollard_Chain
# ---------------------------------------------------------------------------

def build_stone_bollard_chain(materials, m_idx):
    """Beveled Chongqing bluestone street bollard with forged iron collar, rings, and short chain links."""
    bm = bmesh.new()
    m_stone = m_idx["stone"]
    m_iron = m_idx["iron"]  # consolidated to 1 DC (stone)

    # Chamfered square plinth (Z = 0.00..0.14m)
    add_box(bm, (0.0, 0.0, 0.07), (0.34, 0.34, 0.14), m_stone, bevel=0.018)

    # Beveled octagonal bluestone post with necking groove and domed cap (Z = 0.14..0.94m)
    post_prof = [
        (0.145, 0.14),
        (0.132, 0.72),
        (0.116, 0.76),
        (0.136, 0.80),
        (0.134, 0.86),
        (0.100, 0.915),
        (0.040, 0.940),
    ]
    add_lathe_profile(bm, (0.0, 0.0), post_prof, segments=8, mat_idx=m_stone, smooth=False)

    # Forged iron collar band around necking groove (Z = 0.76m)
    add_torus_ring(bm, Vector((0.0, 0.0, 0.76)), Vector((0.0, 0.0, 1.0)), 0.125, 0.016, 12, 6, m_iron, smooth=False)

    # Twin forged iron anchor rings + hanging chain links on +X and -X
    for sx in (-1.0, 1.0):
        # Eye lug
        add_box(bm, (sx * 0.145, 0.0, 0.76), (0.045, 0.028, 0.032), m_iron, bevel=0.004)
        # Main mooring ring
        add_torus_ring(bm, Vector((sx * 0.185, 0.0, 0.71)), Vector((0.0, 1.0, 0.0)), 0.046, 0.011, 12, 6, m_iron, smooth=True)
        # 2 short draped chain links hanging outward
        add_torus_ring(bm, Vector((sx * 0.235, 0.0, 0.65)), Vector((1.0, 0.0, 0.35)), 0.032, 0.009, 10, 5, m_iron, smooth=True)
        add_torus_ring(bm, Vector((sx * 0.275, 0.0, 0.59)), Vector((0.0, 1.0, 0.0)), 0.030, 0.009, 10, 5, m_iron, smooth=True)

    return finalize_mesh("StoneBollard_Chain", bm, materials, uv_scale=1.2)


# ---------------------------------------------------------------------------
# 7. BambooTeaStool_Table
# ---------------------------------------------------------------------------

def build_bamboo_tea_stool_table(materials, m_idx):
    """Chongqing square timber eight-immortal tea table + 2 bamboo stools + covered Gaiwan tea set."""
    bm = bmesh.new()
    m_timber = m_idx["timber"]
    m_porc = m_idx["porcelain"]
    m_cobalt = m_idx["cobalt"]  # consolidated to 2 DC (timber + porcelain)
    m_brass = m_idx["timber"]

    # Eight-Immortal square tea table (0.84 x 0.84m, H = 0.76m)
    tw, th = 0.84, 0.76
    top_t = 0.042
    # Tabletop with mitered rim bevel
    add_box(bm, (0.0, 0.0, th - top_t * 0.5), (tw, tw, top_t), m_timber, bevel=0.008)
    # Recessed apron skirts
    apron_z = th - top_t - 0.055
    add_box(bm, (0.0, 0.34, apron_z), (0.70, 0.032, 0.087), m_timber, bevel=0.004)
    add_box(bm, (0.0, -0.34, apron_z), (0.70, 0.032, 0.087), m_timber, bevel=0.004)
    add_box(bm, (0.34, 0.0, apron_z), (0.032, 0.70, 0.087), m_timber, bevel=0.004)
    add_box(bm, (-0.34, 0.0, apron_z), (0.032, 0.70, 0.087), m_timber, bevel=0.004)
    # 4 square legs + lower stretchers
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            add_box(bm, (sx * 0.34, sy * 0.34, (th - top_t) * 0.5), (0.052, 0.052, th - top_t), m_timber, bevel=0.005)
    add_box(bm, (0.0, 0.34, 0.16), (0.64, 0.028, 0.034), m_timber)
    add_box(bm, (0.0, -0.34, 0.16), (0.64, 0.028, 0.034), m_timber)
    add_box(bm, (0.34, 0.0, 0.16), (0.028, 0.64, 0.034), m_timber)
    add_box(bm, (-0.34, 0.0, 0.16), (0.028, 0.64, 0.034), m_timber)

    # 2 Chongqing bamboo stools tucked neatly beside the table
    stool_centers = [(0.05, -0.62, 0.12), (0.62, 0.04, -0.18)]
    for cx, cy, rot_z in stool_centers:
        sh = 0.46
        c, s = math.cos(rot_z), math.sin(rot_z)
        # Slatted bamboo seat (3 parallel slats + 2 end rails)
        for dy in (-0.10, 0.0, 0.10):
            wx = cx - s * dy
            wy = cy + c * dy
            add_box(bm, (wx, wy, sh - 0.015), (0.34, 0.075, 0.028), m_timber, rot_euler=(0.0, 0.0, rot_z), bevel=0.004)
        # 4 slightly splayed cylindrical bamboo legs + cross rungs
        for lx in (-0.12, 0.12):
            for ly in (-0.11, 0.11):
                p_top = Vector((cx + c * lx - s * ly, cy + s * lx + c * ly, sh - 0.02))
                p_bot = Vector((cx + c * (lx * 1.24) - s * (ly * 1.24), cy + s * (lx * 1.24) + c * (ly * 1.24), 0.0))
                add_frustum(bm, p_bot, p_top, 0.016, 0.018, 6, m_timber, smooth=True)
        # Cross rungs at Z = 0.15m
        for ly in (-0.125, 0.125):
            p0 = Vector((cx + c * (-0.135) - s * ly, cy + s * (-0.135) + c * ly, 0.15))
            p1 = Vector((cx + c * (0.135) - s * ly, cy + s * (0.135) + c * ly, 0.15))
            add_frustum(bm, p0, p1, 0.011, 0.011, 6, m_timber, smooth=True)
        for lx in (-0.135, 0.135):
            p0 = Vector((cx + c * lx - s * (-0.125), cy + s * lx + c * (-0.125), 0.19))
            p1 = Vector((cx + c * lx - s * (0.125), cy + s * lx + c * (0.125), 0.19))
            add_frustum(bm, p0, p1, 0.011, 0.011, 6, m_timber, smooth=True)

    # Covered Gaiwan tea bowls (saucer + flared bowl + dome lid + cobalt trim) seated flush at Z = th
    for gx, gy in [(-0.16, -0.14), (0.18, 0.10)]:
        # Brass/porcelain saucer
        add_lathe_profile(bm, (gx, gy), [(0.036, th), (0.062, th + 0.012), (0.058, th + 0.016)], segments=12, mat_idx=m_brass, smooth=True)
        # Flared porcelain Gaiwan cup
        add_lathe_profile(bm, (gx, gy), [(0.026, th + 0.012), (0.044, th + 0.045), (0.054, th + 0.072)], segments=12, mat_idx=m_porc, smooth=True)
        # Cobalt blue rim band + lid
        add_lathe_profile(bm, (gx, gy), [(0.048, th + 0.072), (0.034, th + 0.088), (0.012, th + 0.094), (0.015, th + 0.106)], segments=12, mat_idx=m_cobalt, smooth=True)

    # Small long-spout brass/porcelain Chongqing teahouse kettle at center-back
    kx, ky = -0.08, 0.16
    add_lathe_profile(
        bm, (kx, ky),
        [(0.055, th), (0.082, th + 0.055), (0.074, th + 0.125), (0.042, th + 0.150), (0.015, th + 0.168)],
        segments=12, mat_idx=m_brass, smooth=True
    )
    add_frustum(bm, Vector((kx + 0.065, ky, th + 0.07)), Vector((kx + 0.155, ky, th + 0.145)), 0.014, 0.008, 6, m_brass, smooth=True)

    return finalize_mesh("BambooTeaStool_Table", bm, materials, uv_scale=1.2)


# ---------------------------------------------------------------------------
# 8. EnamelStreetSign_Post
# ---------------------------------------------------------------------------

def build_enamel_street_sign_post(materials, m_idx):
    """1900s Treaty-Port cobalt-blue & white enamel street plaque on cast-iron post and scrolled bracket."""
    bm = bmesh.new()
    m_iron = m_idx["iron"]
    m_brass = m_idx["iron"]  # consolidated to 2 DC (iron + cobalt)
    m_cobalt = m_idx["cobalt"]
    m_porc = m_idx["porcelain"]

    # Stepped octagonal base & fluted cast-iron post (Z = 0.00..2.28m)
    add_lathe_profile(bm, (0.0, 0.0), [(0.14, 0.00), (0.14, 0.08), (0.10, 0.14), (0.085, 0.45), (0.055, 0.52)], segments=8, mat_idx=m_iron, smooth=False)
    add_frustum(bm, Vector((0.0, 0.0, 0.50)), Vector((0.0, 0.0, 2.26)), 0.048, 0.036, 10, m_iron, smooth=True)
    # Turned brass acorn finial (Z = 2.26..2.40m)
    add_lathe_profile(bm, (0.0, 0.0), [(0.044, 2.26), (0.048, 2.29), (0.034, 2.34), (0.006, 2.40)], segments=10, mat_idx=m_brass, smooth=True)

    # Horizontal bracket arm & scrolled lower stay extending along +X
    arm_z = 2.08
    add_frustum(bm, Vector((0.0, 0.0, arm_z)), Vector((0.64, 0.0, arm_z)), 0.016, 0.014, 8, m_iron, smooth=True)
    scroll_pts = [
        Vector((0.04, 0.0, 1.66)),
        Vector((0.16, 0.0, 1.78)),
        Vector((0.30, 0.0, 1.94)),
        Vector((0.46, 0.0, 2.06)),
    ]
    add_tube_path(bm, scroll_pts, [0.012, 0.011, 0.011, 0.010], segments=6, mat_idx=m_iron, smooth=True)
    # Hanging rings
    for rx in (0.16, 0.52):
        add_torus_ring(bm, Vector((rx, 0.0, arm_z - 0.025)), Vector((0.0, 1.0, 0.0)), 0.020, 0.006, 8, 5, m_iron, smooth=True)

    # Beveled cobalt-blue enamel street plaque (0.54 x 0.28 x 0.028m)
    px, pz = 0.34, 1.88
    # White enamel raised border rim
    add_box(bm, (px, 0.0, pz), (0.54, 0.024, 0.28), m_porc, bevel=0.006)
    # Cobalt-blue recessed face plates on both sides
    add_box(bm, (px, 0.0, pz), (0.49, 0.030, 0.23), m_cobalt, bevel=0.003)
    # Stylized white enamel street-name lettering bars (double-sided)
    add_box(bm, (px, 0.0, pz + 0.045), (0.36, 0.036, 0.032), m_porc)
    add_box(bm, (px - 0.04, 0.0, pz - 0.035), (0.26, 0.036, 0.024), m_porc)

    return finalize_mesh("EnamelStreetSign_Post", bm, materials, uv_scale=1.2)


# ---------------------------------------------------------------------------
# 9. CoalBrazier_Stove (重庆蜂窝煤炉 / 铁皮炭炉)
# ---------------------------------------------------------------------------

def build_coal_brazier_stove(materials, m_idx):
    """Chongqing sheet-iron honeycomb coal brazier with tripod feet, ash vent, pot prongs, and bail handle."""
    bm = bmesh.new()
    m_iron = m_idx["iron"]
    m_stone = m_idx["iron"]  # consolidated to 2 DC (iron + glow)
    m_brass = m_idx["iron"]
    m_glow = m_idx["glow"]

    # 3 forged-iron tripod feet (Z = 0.00..0.09m)
    for i in range(3):
        ang = 2.0 * math.pi * i / 3
        c, s = math.cos(ang), math.sin(ang)
        add_frustum(bm, Vector((c * 0.165, s * 0.165, 0.0)), Vector((c * 0.145, s * 0.145, 0.095)), 0.018, 0.016, 6, m_iron, smooth=False)

    # Riveted cylindrical sheet-iron drum (Z = 0.07..0.52m, Ø0.34m)
    drum_prof = [
        (0.165, 0.07),
        (0.172, 0.09),
        (0.170, 0.28),
        (0.178, 0.30),
        (0.170, 0.32),
        (0.168, 0.50),
        (0.180, 0.52),
        (0.145, 0.52),
        (0.125, 0.44),
    ]
    add_lathe_profile(bm, (0.0, 0.0), drum_prof, segments=16, mat_idx=m_iron, smooth=True, cap_top=False)

    # Refractory clay inner liner ring & recessed glowing honeycomb coal bed
    add_lathe_profile(bm, (0.0, 0.0), [(0.142, 0.43), (0.142, 0.515), (0.105, 0.515), (0.105, 0.44)], segments=14, mat_idx=m_stone, smooth=True)
    add_lathe_profile(bm, (0.0, 0.0), [(0.102, 0.44), (0.095, 0.465)], segments=12, mat_idx=m_glow, smooth=False)

    # Lower sliding ash-draft vent door + brass latch knob (+Y face)
    add_box(bm, (0.0, 0.174, 0.155), (0.11, 0.022, 0.085), m_iron, bevel=0.004)
    add_box(bm, (0.032, 0.190, 0.155), (0.022, 0.018, 0.024), m_brass, bevel=0.003)

    # 3 cast-iron pot-rest prongs projecting slightly above rim (Z = 0.52..0.555m)
    for i in range(3):
        ang = 2.0 * math.pi * i / 3 + math.pi / 3
        c, s = math.cos(ang), math.sin(ang)
        add_box(bm, (c * 0.135, s * 0.135, 0.535), (0.065, 0.024, 0.034), m_iron, rot_euler=(0.0, 0.0, ang), bevel=0.003)

    # Arched iron bail carry handle tilted slightly to one side
    handle_pts = []
    for k in range(9):
        t = k / 8.0
        ang = math.pi * t
        hx = math.cos(ang) * 0.188
        hy = math.sin(ang) * 0.06
        hz = 0.46 + math.sin(ang) * 0.20
        handle_pts.append(Vector((hx, hy, hz)))
    add_tube_path(bm, handle_pts, [0.009] * len(handle_pts), segments=6, mat_idx=m_iron, smooth=True)

    return finalize_mesh("CoalBrazier_Stove", bm, materials, uv_scale=1.5)


# ---------------------------------------------------------------------------
# 10. StoneDrainGrate_Curb
# ---------------------------------------------------------------------------

def build_stone_drain_grate_curb(materials, m_idx):
    """Carved bluestone street drainage trough with heavy cast-iron slotted grate."""
    bm = bmesh.new()
    m_stone = m_idx["stone"]
    m_iron = m_idx["iron"]  # consolidated to 1 DC (stone)

    # Outer carved bluestone trough frame (0.90 x 0.48 x 0.16m, recessed gutter trough)
    L, W, H = 0.90, 0.48, 0.16
    # Bottom floor slab (Z = 0.00..0.06m)
    add_box(bm, (0.0, 0.0, 0.03), (L, W, 0.06), m_stone)
    # 4 perimeter curb walls leaving a 0.72 x 0.30m recessed rebate for the grate
    add_box(bm, (0.0, 0.195, 0.11), (L, 0.09, 0.10), m_stone, bevel=0.010)
    add_box(bm, (0.0, -0.195, 0.11), (L, 0.09, 0.10), m_stone, bevel=0.010)
    add_box(bm, (0.405, 0.0, 0.11), (0.09, 0.30, 0.10), m_stone, bevel=0.010)
    add_box(bm, (-0.405, 0.0, 0.11), (0.09, 0.30, 0.10), m_stone, bevel=0.010)

    # Heavy cast-iron grate frame seated flush at Z = 0.155m
    gz = 0.145
    add_box(bm, (0.0, 0.142, gz), (0.71, 0.024, 0.024), m_iron)
    add_box(bm, (0.0, -0.142, gz), (0.71, 0.024, 0.024), m_iron)
    add_box(bm, (0.343, 0.0, gz), (0.024, 0.30, 0.024), m_iron)
    add_box(bm, (-0.343, 0.0, gz), (0.024, 0.30, 0.024), m_iron)
    # Central longitudinal stiffening rib
    add_box(bm, (0.0, 0.0, gz - 0.002), (0.68, 0.022, 0.016), m_iron)
    # 9 transverse slotted load bars
    for k in range(9):
        bx = -0.28 + k * 0.07
        add_box(bm, (bx, 0.0, gz - (0.002 if k % 2 == 0 else 0.0)), (0.022, 0.275, 0.020), m_iron, bevel=0.003)

    return finalize_mesh("StoneDrainGrate_Curb", bm, materials, uv_scale=1.2)


# ---------------------------------------------------------------------------
# 11. HangingClothSign_Banner
# ---------------------------------------------------------------------------

def build_hanging_cloth_sign_banner(materials, m_idx):
    """Timber shopfront pole with iron hanging rings and gently draped vertical cloth shop banner."""
    bm = bmesh.new()
    m_timber = m_idx["timber"]
    m_stone = m_idx["timber"]  # consolidated to 2 DC (timber + cobalt)
    m_iron = m_idx["timber"]
    m_brass = m_idx["timber"]
    m_cobalt = m_idx["cobalt"]
    m_porc = m_idx["porcelain"]

    # Carved bluestone post socket plinth (Z = 0.00..0.34m)
    add_box(bm, (0.0, 0.0, 0.17), (0.28, 0.28, 0.34), m_stone, bevel=0.018)

    # Vertical timber post (Z = 0.28..3.12m)
    add_frustum(bm, Vector((0.0, 0.0, 0.28)), Vector((0.0, 0.0, 3.12)), 0.068, 0.056, 8, m_timber, smooth=True)
    # Brass pole cap
    add_lathe_profile(bm, (0.0, 0.0), [(0.062, 3.11), (0.066, 3.14), (0.010, 3.20)], segments=8, mat_idx=m_brass, smooth=True)

    # Projecting horizontal banner pole (+X, Z = 2.92m) + diagonal timber knee brace
    bar_z = 2.92
    add_frustum(bm, Vector((-0.08, 0.0, bar_z)), Vector((1.06, 0.0, bar_z)), 0.026, 0.022, 8, m_timber, smooth=True)
    add_lathe_profile(bm, (1.07, 0.0), [(0.012, bar_z - 0.024), (0.032, bar_z), (0.012, bar_z + 0.024)], segments=8, mat_idx=m_brass, smooth=True)
    add_frustum(bm, Vector((0.04, 0.0, 2.38)), Vector((0.52, 0.0, bar_z - 0.01)), 0.022, 0.022, 6, m_timber, smooth=False)

    # 4 forged-iron hanging rings along the crossbar
    banner_x0, banner_x1 = 0.22, 0.88
    for k in range(4):
        rx = banner_x0 + 0.05 + k * ((banner_x1 - banner_x0 - 0.10) / 3.0)
        add_torus_ring(bm, Vector((rx, 0.0, bar_z - 0.032)), Vector((1.0, 0.0, 0.0)), 0.034, 0.007, 10, 5, m_iron, smooth=True)

    # Gently draped vertical cloth banner (0.66m wide x 1.54m tall, double-sided solid sheet with wind billow)
    z_top = bar_z - 0.065
    z_bot = z_top - 1.54
    nx, nz = 6, 10
    thick = 0.014

    front_grid = []
    back_grid = []
    for j in range(nz + 1):
        v = j / nz  # 0 at top, 1 at bottom
        z = z_top - v * (z_top - z_bot)
        # Gentle sinusoidal breeze wave increasing toward bottom weighted hem
        wave_y = 0.055 * (v ** 1.25) * math.sin(v * math.pi * 1.35)
        row_f, row_b = [], []
        for i in range(nx + 1):
            u = i / nx
            x = banner_x0 + u * (banner_x1 - banner_x0)
            flutter = 0.016 * v * math.cos(u * math.pi * 2.0)
            y_mid = wave_y + flutter
            row_f.append(bm.verts.new(Vector((x, y_mid + thick * 0.5, z))))
            row_b.append(bm.verts.new(Vector((x, y_mid - thick * 0.5, z))))
        front_grid.append(row_f)
        back_grid.append(row_b)

    for j in range(nz):
        for i in range(nx):
            is_border = (i == 0 or i == nx - 1 or j == 0 or j == nz - 1)
            m_use = m_porc if is_border else m_cobalt
            f1 = bm.faces.new((front_grid[j][i], front_grid[j][i + 1], front_grid[j + 1][i + 1], front_grid[j + 1][i]))
            f2 = bm.faces.new((back_grid[j][i + 1], back_grid[j][i], back_grid[j + 1][i], back_grid[j + 1][i + 1]))
            f1.material_index = m_use
            f2.material_index = m_use
            f1.smooth = True
            f2.smooth = True

    # Stitch outer cloth edges cleanly
    for i in range(nx):
        for (a, b, c, d) in [
            (front_grid[0][i], back_grid[0][i], back_grid[0][i + 1], front_grid[0][i + 1]),
            (front_grid[nz][i + 1], back_grid[nz][i + 1], back_grid[nz][i], front_grid[nz][i]),
        ]:
            f = bm.faces.new((a, b, c, d))
            f.material_index = m_porc
    for j in range(nz):
        for (a, b, c, d) in [
            (front_grid[j + 1][0], back_grid[j + 1][0], back_grid[j][0], front_grid[j][0]),
            (front_grid[j][nx], back_grid[j][nx], back_grid[j + 1][nx], front_grid[j + 1][nx]),
        ]:
            f = bm.faces.new((a, b, c, d))
            f.material_index = m_porc

    # Weighted bottom timber dowel
    y_hem = 0.055 * math.sin(math.pi * 1.35)
    add_frustum(bm, Vector((banner_x0 - 0.04, y_hem, z_bot)), Vector((banner_x1 + 0.04, y_hem, z_bot)), 0.018, 0.018, 8, m_timber, smooth=True)

    return finalize_mesh("HangingClothSign_Banner", bm, materials, uv_scale=1.0)


# ---------------------------------------------------------------------------
# 12. WoodenHandcart_RickshawWheel
# ---------------------------------------------------------------------------

def build_wooden_handcart_rickshaw_wheel(materials, m_idx):
    """1900s Chongqing wooden cargo handcart with spoked iron-rimmed wheels and pulling shafts."""
    bm = bmesh.new()
    m_timber = m_idx["timber"]
    m_iron = m_idx["iron"]  # consolidated to 1 DC (timber)
    m_porc = m_idx["porcelain"]

    wheel_r = 0.41
    axle_z = wheel_r
    half_track = 0.48

    # Forged-iron axle shaft & hub caps
    add_frustum(bm, Vector((-half_track - 0.06, 0.0, axle_z)), Vector((half_track + 0.06, 0.0, axle_z)), 0.022, 0.022, 8, m_iron, smooth=True)

    # Twin spoked wooden wheels with iron tire bands (bottom tangent to Z = 0.00m)
    for sx in (-1.0, 1.0):
        wx = sx * half_track
        w_center = Vector((wx, 0.0, axle_z))
        # Wooden hub
        add_frustum(bm, Vector((wx - 0.055, 0.0, axle_z)), Vector((wx + 0.055, 0.0, axle_z)), 0.058, 0.058, 10, m_timber, smooth=True)
        # Wooden felloe rim
        add_torus_ring(bm, w_center, Vector((1.0, 0.0, 0.0)), wheel_r - 0.032, 0.024, 18, 6, m_timber, smooth=True)
        # Outer forged-iron tire band
        add_torus_ring(bm, w_center, Vector((1.0, 0.0, 0.0)), wheel_r - 0.010, 0.011, 18, 6, m_iron, smooth=True)
        # 12 turned wooden radial spokes
        for sp in range(12):
            ang = 2.0 * math.pi * sp / 12
            p0 = Vector((wx, math.cos(ang) * 0.05, axle_z + math.sin(ang) * 0.05))
            p1 = Vector((wx, math.cos(ang) * (wheel_r - 0.035), axle_z + math.sin(ang) * (wheel_r - 0.035)))
            add_frustum(bm, p0, p1, 0.013, 0.010, 6, m_timber, smooth=True)

    # Cargo bed chassis sitting above axle (Z = 0.48m), level with resting props down to Z = 0.00m
    bed_z = 0.49
    bed_w = 0.78
    bed_l = 1.24
    # Twin longitudinal chassis rails extending forward (+Y) into pulling shafts
    for sx in (-1.0, 1.0):
        add_box(bm, (sx * 0.35, 0.34, bed_z - 0.035), (0.055, 2.08, 0.062), m_timber, bevel=0.006)
        # Iron axle mounting stirrup
        add_box(bm, (sx * 0.35, 0.0, (bed_z + axle_z) * 0.5 - 0.02), (0.072, 0.08, 0.11), m_iron)
    # Forward pulling handle crossbar (Y = +1.34m)
    add_frustum(bm, Vector((-0.38, 1.34, bed_z - 0.035)), Vector((0.38, 1.34, bed_z - 0.035)), 0.020, 0.020, 8, m_timber, smooth=True)

    # Planked cargo deck (6 transverse floorboards)
    for k in range(6):
        py = -0.52 + k * 0.208
        add_box(bm, (0.0, py, bed_z + 0.012), (bed_w, 0.192, 0.028), m_timber, bevel=0.004)

    # Slatted wooden cargo side rails & front/back headboard (height +0.34m above bed)
    for sx in (-1.0, 1.0):
        for py in (-0.58, 0.0, 0.58):
            add_box(bm, (sx * 0.37, py, bed_z + 0.18), (0.042, 0.042, 0.34), m_timber, bevel=0.004)
        for rz in (bed_z + 0.14, bed_z + 0.29):
            add_box(bm, (sx * 0.37, 0.0, rz), (0.026, bed_l, 0.068), m_timber, bevel=0.003)
    # Back slatted gate (-Y)
    for rz in (bed_z + 0.14, bed_z + 0.29):
        add_box(bm, (0.0, -0.59, rz), (bed_w, 0.026, 0.060), m_timber, bevel=0.003)

    # Twin folding timber parking legs grounded flush at Z = 0.00m (Y = +0.54m)
    for sx in (-1.0, 1.0):
        add_frustum(bm, Vector((sx * 0.34, 0.56, 0.0)), Vector((sx * 0.34, 0.50, bed_z - 0.04)), 0.024, 0.026, 6, m_timber, smooth=False)
    add_box(bm, (0.0, 0.54, 0.16), (0.68, 0.028, 0.032), m_timber)

    # Tied linen-wrapped cargo sack resting flush on cargo bed for storytelling silhouette
    add_box(bm, (-0.12, -0.18, bed_z + 0.14), (0.42, 0.58, 0.22), m_porc, rot_euler=(0.0, 0.0, 0.08), bevel=0.06, smooth=True)
    add_box(bm, (0.14, 0.16, bed_z + 0.13), (0.34, 0.44, 0.20), m_porc, rot_euler=(0.0, 0.0, -0.14), bevel=0.05, smooth=True)

    return finalize_mesh("WoodenHandcart_RickshawWheel", bm, materials, uv_scale=1.0)


# ---------------------------------------------------------------------------
# Verification & Main Export Pipeline
# ---------------------------------------------------------------------------

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def run_audit(all_objs):
    print("\n" + "=" * 78)
    print("URBAN BOTANICAL & MICRO-PROPS KIT — ENGINEERING & DIMENSION AUDIT")
    print("=" * 78)

    assert len(bpy.data.materials) <= 10, f"Material count {len(bpy.data.materials)} exceeds 10!"
    print(f"  [PASS MATS ] {len(bpy.data.materials)} Principled BSDF materials (<= 10)")

    total_verts = total_faces = total_tris = 0
    for obj in all_objs:
        assert obj.type == "MESH"
        assert all(abs(v) < 1e-5 for v in obj.location), f"Non-zero origin on {obj.name}"
        assert all(abs(v) < 1e-5 for v in obj.rotation_euler), f"Non-zero rotation on {obj.name}"
        assert all(abs(s - 1.0) < 1e-5 for s in obj.scale), f"Unapplied scale on {obj.name}"
        assert len(obj.data.uv_layers) > 0, f"Missing UV layer on {obj.name}"

        bad_normals = sum(1 for p in obj.data.polygons if p.normal.length < 0.9)
        assert bad_normals == 0, f"Degenerate normals ({bad_normals}) on {obj.name}"

        obj.data.calc_loop_triangles()
        v = len(obj.data.vertices)
        f = len(obj.data.polygons)
        t = len(obj.data.loop_triangles)
        total_verts += v
        total_faces += f
        total_tris += t

        xs = [vert.co.x for vert in obj.data.vertices]
        ys = [vert.co.y for vert in obj.data.vertices]
        zs = [vert.co.z for vert in obj.data.vertices]
        dx, dy, dz = max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)

        if obj.name == "CastIronGasLamp_1900":
            assert abs(min(zs)) < 0.005 and abs(max(zs) - 3.60) < 0.01, (
                f"CastIronGasLamp_1900 Z range [{min(zs):.3f}, {max(zs):.3f}] != [0.00, 3.60]"
            )
        if obj.name == "WoodenTelegraphPole_1900":
            assert abs(min(zs)) < 0.005 and abs(max(zs) - 5.80) < 0.02, (
                f"WoodenTelegraphPole_1900 Z range [{min(zs):.3f}, {max(zs):.3f}] != [0.00, 5.80]"
            )

        print(
            f"  [PASS OBJ  ] {obj.name:28s} | verts={v:4d} tris={t:4d} | "
            f"size=({dx:4.2f} x {dy:4.2f} x {dz:4.2f}m) | Z=[{min(zs):+5.2f}, {max(zs):+5.2f}]"
        )

    print(f"  [TOTAL     ] {len(all_objs)} objects | verts={total_verts} | faces={total_faces} | tris={total_tris}")
    print("=" * 78 + "\n")


def main():
    clear_scene()
    materials, m_idx = create_palette()

    builders = [
        build_huangge_cliff_root,
        build_huangge_plaza_canopy,
        build_huangge_wall_sapling,
        build_cast_iron_gas_lamp,
        build_wooden_telegraph_pole,
        build_stone_bollard_chain,
        build_bamboo_tea_stool_table,
        build_enamel_street_sign_post,
        build_coal_brazier_stove,
        build_stone_drain_grate_curb,
        build_hanging_cloth_sign_banner,
        build_wooden_handcart_rickshaw_wheel,
    ]

    all_objs = [fn(materials, m_idx) for fn in builders]
    run_audit(all_objs)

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
    assert size_bytes < MAX_GLB_BYTES, f"GLB size {size_bytes} exceeds limit {MAX_GLB_BYTES}!"
    size_kb = size_bytes / 1024.0
    print("=" * 78)
    print(f"EXPORTED: {OUTPUT_GLB}")
    print(f"SIZE    : {size_bytes} bytes ({size_kb:.1f} KB / {size_kb / 1024.0:.3f} MB) [PASS < 2.0 MB]")
    print("=" * 78)


if __name__ == "__main__":
    main()
