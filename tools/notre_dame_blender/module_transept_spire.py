# -*- coding: utf-8 -*-
"""
Notre-Dame de Paris — Module 3: Transept, Crossing, 13.1 m North/South Rose Windows,
Steep Lead Roof & Viollet-le-Duc 96 m Crossing Spire (Flèche).
Blender 5.3 compatible (bpy + bmesh).
"""
import math
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

ALLOWED_MATERIALS = (
    "Mat_Limestone_Main",
    "Mat_Limestone_Trim",
    "Mat_Limestone_Dark",
    "Mat_Lead_Roof",
    "Mat_Bronze_Patina",
    "Mat_Bronze_Altar",
    "Mat_Gold_Gilt",
    "Mat_Oak_Dark",
    "Mat_Marble_White",
    "Mat_Marble_Black",
    "Mat_StainedGlass_Rose",
    "Mat_StainedGlass_Clerestory",
)


class MatMeshBuilder:
    def __init__(self):
        self._bms = {}

    def bm(self, mat_name: str):
        if mat_name not in self._bms:
            self._bms[mat_name] = bmesh.new()
        return self._bms[mat_name]

    def finalize(self, get_mat, collection, prefix="ND_TranseptSpire"):
        created = []
        for mat_name, bm in self._bms.items():
            if len(bm.verts) == 0:
                bm.free()
                continue
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            mesh = bpy.data.meshes.new(f"{prefix}_{mat_name}")
            bm.to_mesh(mesh)
            bm.free()
            mesh.update()
            mat = get_mat(mat_name)
            if mat is not None:
                mesh.materials.append(mat)
            obj = bpy.data.objects.new(f"{prefix}_{mat_name}", mesh)
            collection.objects.link(obj)
            created.append(obj)
        self._bms.clear()
        return created


def add_box(bm, center, size, rot_euler=None, smooth=False):
    sx, sy, sz = size
    mat = Matrix.Diagonal((sx, sy, sz, 1.0))
    if rot_euler is not None:
        mat = Euler(rot_euler, 'XYZ').to_matrix().to_4x4() @ mat
    mat = Matrix.Translation(Vector(center)) @ mat
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    if smooth:
        for v in res["verts"]:
            for f in v.link_faces:
                f.smooth = True


def add_cylinder(bm, p0, p1, r0, r1=None, segs=12, cap=True, smooth=True):
    if r1 is None: r1 = r0
    v0, v1 = Vector(p0), Vector(p1)
    diff = v1 - v0
    length = diff.length
    if length < 1e-6: return
    z_axis = diff.normalized()
    up = Vector((0.0, 0.0, 1.0))
    if abs(z_axis.dot(up)) > 0.999:
        rot = Matrix.Identity(4) if z_axis.z > 0 else Matrix.Rotation(math.pi, 4, 'X')
    else:
        rot = up.rotation_difference(z_axis).to_matrix().to_4x4()
    mat = Matrix.Translation((v0 + v1) * 0.5) @ rot
    res = bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=segs,
                                radius1=r0, radius2=r1, depth=length, matrix=mat)
    if smooth:
        for v in res["verts"]:
            for f in v.link_faces:
                f.smooth = True


def add_prism(bm, center_bottom, height, radius, segs=8, rot_z=0.0, r_top=None, smooth=False):
    if r_top is None: r_top = radius
    cx, cy, cz = center_bottom
    mat = Matrix.Translation((cx, cy, cz + height * 0.5)) @ Matrix.Rotation(rot_z, 4, 'Z')
    res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs,
                                radius1=radius, radius2=r_top, depth=height, matrix=mat)
    if smooth:
        for v in res["verts"]:
            for f in v.link_faces:
                f.smooth = True


def add_uv_sphere(bm, center, radius, u_segs=10, v_segs=6, smooth=True):
    res = bmesh.ops.create_uvsphere(bm, u_segments=u_segs, v_segments=v_segs,
                                    radius=radius, matrix=Matrix.Translation(Vector(center)))
    if smooth:
        for v in res["verts"]:
            for f in v.link_faces:
                f.smooth = True


def add_tube_along_points(bm, pts, radius, segs=8, closed=False, cap=True, smooth=True):
    n = len(pts)
    if n < 2: return
    vecs = [Vector(p) for p in pts]
    rings = []
    for i, p in enumerate(vecs):
        if i == 0: t = (vecs[1] - vecs[0]).normalized()
        elif i == n - 1: t = (vecs[-1] - vecs[-2]).normalized()
        else:
            t = (vecs[i + 1] - vecs[i - 1])
            t = (vecs[i] - vecs[i - 1]).normalized() if t.length < 1e-6 else t.normalized()
        ref = Vector((0.0, 0.0, 1.0)) if abs(t.z) < 0.9 else Vector((1.0, 0.0, 0.0))
        binorm = t.cross(ref).normalized()
        norm = binorm.cross(t).normalized()
        rings.append([bm.verts.new(p + (math.cos(2 * math.pi * s / segs) * norm + math.sin(2 * math.pi * s / segs) * binorm) * radius)
                      for s in range(segs)])
    for i in range(n if closed else n - 1):
        ra, rb = rings[i], rings[(i + 1) % n]
        for s in range(segs):
            sn = (s + 1) % segs
            try:
                f = bm.faces.new((ra[s], ra[sn], rb[sn], rb[s]))
                f.smooth = smooth
            except ValueError:
                pass
    if cap and not closed:
        try: bm.faces.new(list(reversed(rings[0])))
        except ValueError: pass
        try: bm.faces.new(rings[-1])
        except ValueError: pass


def add_quad_extrude(bm, pts_a, pts_b, smooth=False):
    n = len(pts_a)
    if n < 3 or len(pts_b) != n: return
    va = [bm.verts.new(Vector(p)) for p in pts_a]
    vb = [bm.verts.new(Vector(p)) for p in pts_b]
    try: bm.faces.new(list(reversed(va)))
    except ValueError: pass
    try: bm.faces.new(vb)
    except ValueError: pass
    for i in range(n):
        inext = (i + 1) % n
        try:
            f = bm.faces.new((va[i], va[inext], vb[inext], vb[i]))
            f.smooth = smooth
        except ValueError:
            pass


def pointed_arch_z(u_norm, spring_z, rise):
    t = 1.0 - max(0.0, min(1.0, abs(u_norm)))
    return spring_z + rise * (math.sin(t * math.pi * 0.5) ** 0.65)


def add_pointed_arch_rib(bm, p_left, p_right, apex_z, radius=0.22, segs_arc=12, segs_tube=8):
    vl, vr = Vector(p_left), Vector(p_right)
    spring_z = 0.5 * (vl.z + vr.z)
    dxy = Vector((vr.x - vl.x, vr.y - vl.y, 0.0))
    half_span = dxy.length * 0.5
    if half_span < 1e-5: return
    dxy.normalize()
    rise = max(apex_z - spring_z, 0.2)
    l_pts, r_pts = [], []
    for i in range(segs_arc + 1):
        ang = (i / segs_arc) * math.pi * 0.5
        u = 0.0 if i == 0 else (1.0 if i == segs_arc else math.sin(ang) ** 0.85)
        w = 0.0 if i == 0 else (1.0 if i == segs_arc else math.sin(ang) ** 0.65)
        l_pts.append(Vector((vl.x + dxy.x * half_span * u, vl.y + dxy.y * half_span * u, spring_z + rise * w)))
        r_pts.append(Vector((vr.x - dxy.x * half_span * u, vr.y - dxy.y * half_span * u, spring_z + rise * w)))
    add_tube_along_points(bm, l_pts + list(reversed(r_pts[:-1])), radius=radius, segs=segs_tube)


def add_pointed_arch_band(bm, center_base, span, rise, depth, thickness, axis='Y', segs=10):
    cx, cy, cz = center_base
    hs, hd = span * 0.5, depth * 0.5
    steps = segs * 2
    in_p = [(u * hs, pointed_arch_z(abs(u), 0.0, rise)) for u in (-1.0 + 2.0 * i / steps for i in range(steps + 1))]
    ou_p = [(u * (hs + thickness), pointed_arch_z(abs(u), 0.0, rise + thickness)) for u in (-1.0 + 2.0 * i / steps for i in range(steps + 1))]
    for i in range(steps):
        xi0, zi0 = in_p[i]; xi1, zi1 = in_p[i + 1]
        xo0, zo0 = ou_p[i]; xo1, zo1 = ou_p[i + 1]
        if axis == 'Y':
            la = [(cx + xi0, cy - hd, cz + zi0), (cx + xo0, cy - hd, cz + zo0), (cx + xo1, cy - hd, cz + zo1), (cx + xi1, cy - hd, cz + zi1)]
            lb = [(cx + xi0, cy + hd, cz + zi0), (cx + xo0, cy + hd, cz + zo0), (cx + xo1, cy + hd, cz + zo1), (cx + xi1, cy + hd, cz + zi1)]
        else:
            la = [(cx - hd, cy + xi0, cz + zi0), (cx - hd, cy + xo0, cz + zo0), (cx - hd, cy + xo1, cz + zo1), (cx - hd, cy + xi1, cz + zi1)]
            lb = [(cx + hd, cy + xi0, cz + zi0), (cx + hd, cy + xo0, cz + zo0), (cx + hd, cy + xo1, cz + zo1), (cx + hd, cy + xi1, cz + zi1)]
        add_quad_extrude(bm, la, lb)


def add_spandrel_wall_over_arch(bm, center_base, span, rise, top_z, depth, axis='Y', segs=10):
    cx, cy, cz = center_base
    hs, hd = span * 0.5, depth * 0.5
    steps = segs * 2
    for i in range(steps):
        u0, u1 = -1.0 + 2.0 * i / steps, -1.0 + 2.0 * (i + 1) / steps
        x0, x1 = u0 * hs, u1 * hs
        z0, z1 = pointed_arch_z(abs(u0), 0.0, rise), pointed_arch_z(abs(u1), 0.0, rise)
        if top_z <= max(z0, z1) + 1e-4: continue
        if axis == 'Y':
            la = [(cx + x0, cy - hd, cz + z0), (cx + x1, cy - hd, cz + z1), (cx + x1, cy - hd, cz + top_z), (cx + x0, cy - hd, cz + top_z)]
            lb = [(cx + x0, cy + hd, cz + z0), (cx + x1, cy + hd, cz + z1), (cx + x1, cy + hd, cz + top_z), (cx + x0, cy + hd, cz + top_z)]
        else:
            la = [(cx - hd, cy + x0, cz + z0), (cx - hd, cy + x1, cz + z1), (cx - hd, cy + x1, cz + top_z), (cx - hd, cy + x0, cz + top_z)]
            lb = [(cx + hd, cy + x0, cz + z0), (cx + hd, cy + x1, cz + z1), (cx + hd, cy + x1, cz + top_z), (cx + hd, cy + x0, cz + top_z)]
        add_quad_extrude(bm, la, lb)


def _add_vault_bay_webbing(bm, x0, x1, y0, y1, spring_z, apex_z, thickness=0.30, nu=8, nv=8):
    cx, cy = 0.5 * (x0 + x1), 0.5 * (y0 + y1)
    hx, hy = 0.5 * (x1 - x0), 0.5 * (y1 - y0)
    rise = apex_z - spring_z
    def eval_z(u, v):
        t = max(0.0, min(1.0, 1.0 - (0.65 * math.sqrt(0.5 * (u * u + v * v)) + 0.35 * max(abs(u), abs(v)))))
        return spring_z + rise * (math.sin(t * math.pi * 0.5) ** 0.55)
    bg, tg = [], []
    for i in range(nu + 1):
        u = -1.0 + 2.0 * i / nu
        rb, rt = [], []
        for j in range(nv + 1):
            v = -1.0 + 2.0 * j / nv
            z = eval_z(u, v)
            rb.append(bm.verts.new((cx + u * hx, cy + v * hy, z)))
            rt.append(bm.verts.new((cx + u * hx, cy + v * hy, z + thickness)))
        bg.append(rb); tg.append(rt)
    for i in range(nu):
        for j in range(nv):
            try:
                bm.faces.new((bg[i][j], bg[i][j + 1], bg[i + 1][j + 1], bg[i + 1][j])).smooth = True
                bm.faces.new((tg[i][j], tg[i + 1][j], tg[i + 1][j + 1], tg[i][j + 1])).smooth = True
            except ValueError:
                pass


def build_crossing(builder):
    bm_m, bm_t, bm_d = builder.bm("Mat_Limestone_Main"), builder.bm("Mat_Limestone_Trim"), builder.bm("Mat_Limestone_Dark")
    bm_gold = builder.bm("Mat_Gold_Gilt")
    bm_w, bm_b = builder.bm("Mat_Marble_White"), builder.bm("Mat_Marble_Black")
    bm_alt, bm_oak = builder.bm("Mat_Bronze_Altar"), builder.bm("Mat_Oak_Dark")

    # 4 Compound Crossing Piers at (±7.0, ±6.5)
    for px, py in ((-7.0, -6.5), (7.0, -6.5), (-7.0, 6.5), (7.0, 6.5)):
        add_box(bm_d, (px, py, 0.35), (2.7, 2.7, 0.70))
        add_prism(bm_d, (px, py, 0.70), 0.75, 1.38, segs=8, rot_z=math.pi / 8.0)
        add_prism(bm_t, (px, py, 1.45), 0.65, 1.25, segs=12, r_top=1.10, smooth=True)
        add_cylinder(bm_m, (px, py, 2.1), (px, py, 21.5), 0.88, 0.86, segs=16)
        for k in range(8):
            ang = k * math.pi / 4.0
            dist = 0.88 if (k % 2 == 0) else 0.82
            rad = 0.24 if (k % 2 == 0) else 0.18
            add_cylinder(bm_t, (px + math.cos(ang) * dist, py + math.sin(ang) * dist, 2.1),
                         (px + math.cos(ang) * dist, py + math.sin(ang) * dist, 21.4), rad, rad, segs=8)
        add_box(bm_t, (px, py, 22.0), (2.55, 2.55, 0.45))
        add_box(bm_m, (px, py, 28.4), (1.85, 1.85, 12.2))

    # 4 Great 33.0 m Crossing Arches & Star-Ribbed Vault
    spz, apz = 22.0, 33.0
    for sy in (-6.5, 6.5):
        add_pointed_arch_band(bm_m, (0.0, sy, spz), 12.6, apz - spz, 1.35, 0.75, axis='Y', segs=12)
        add_spandrel_wall_over_arch(bm_m, (0.0, sy, spz), 13.2, apz - spz + 0.3, 12.5, 1.10, axis='Y', segs=12)
    for sx in (-7.0, 7.0):
        add_pointed_arch_band(bm_m, (sx, 0.0, spz), 11.6, apz - spz, 1.35, 0.75, axis='X', segs=12)
        add_spandrel_wall_over_arch(bm_m, (sx, 0.0, spz), 12.2, apz - spz + 0.3, 12.5, 1.10, axis='X', segs=12)

    add_pointed_arch_rib(bm_t, (-6.4, -5.9, spz), (6.4, 5.9, spz), apz, radius=0.24)
    add_pointed_arch_rib(bm_t, (-6.4, 5.9, spz), (6.4, -5.9, spz), apz, radius=0.24)
    add_tube_along_points(bm_t, [(0.0, -6.5, apz), (0.0, 6.5, apz)], radius=0.18)
    add_tube_along_points(bm_t, [(-7.0, 0.0, apz), (7.0, 0.0, apz)], radius=0.18)
    _add_vault_bay_webbing(bm_m, -6.8, 6.8, -6.3, 6.3, spz, apz, thickness=0.35)
    add_cylinder(bm_t, (0.0, 0.0, apz - 0.45), (0.0, 0.0, apz + 0.35), 0.72, 0.65, segs=14)
    add_uv_sphere(bm_gold, (0.0, 0.0, apz - 0.50), 0.25)

    # Checkerboard Marble Floor (X in [-7, +7], Y in [-24, +24])
    add_box(bm_d, (0.0, 0.0, -0.25), (14.4, 48.4, 0.40))
    for ix in range(14):
        for iy in range(48):
            add_box(bm_w if ((ix + iy) % 2 == 0) else bm_b,
                    (-6.5 + ix, -23.5 + iy, -0.025), (0.985, 0.985, 0.05))

    # 3-Step Sanctuary Dais & 2024 Dark Bronze High Altar (1.85 x 1.00 x 1.15 m)
    for sx, sy, sz in ((5.6, 4.8, 0.075), (4.6, 3.8, 0.225), (3.6, 2.8, 0.375)):
        add_box(bm_w, (0.0, 0.0, sz), (sx, sy, 0.15))
    dt = 0.45
    add_box(bm_alt, (0.0, 0.0, dt + 0.08), (1.30, 0.72, 0.16))
    add_prism(bm_alt, (0.0, 0.0, dt + 0.16), 0.99, 0.70, segs=20, r_top=0.95, smooth=True)
    add_box(bm_alt, (0.0, 0.0, dt + 1.08), (1.85, 1.00, 0.14))
    add_box(bm_gold, (0.0, 0.0, dt + 1.02), (1.88, 1.03, 0.03))
    # Altar cross & 6 sanctuary candlesticks
    add_box(bm_gold, (0.0, 0.0, dt + 1.55), (0.05, 0.05, 0.80))
    add_box(bm_gold, (0.0, 0.0, dt + 1.72), (0.45, 0.05, 0.05))
    for cx, cy in ((-1.45, -0.85), (0.0, -1.05), (1.45, -0.85), (-1.45, 0.85), (0.0, 1.05), (1.45, 0.85)):
        add_cylinder(bm_alt, (cx, cy, dt), (cx, cy, dt + 0.15), 0.16, 0.10, segs=10)
        add_cylinder(bm_gold, (cx, cy, dt + 0.15), (cx, cy, dt + 1.15), 0.035, 0.025, segs=8)
        add_cylinder(bm_w, (cx, cy, dt + 1.15), (cx, cy, dt + 1.55), 0.045, 0.042, segs=8)
    add_box(bm_oak, (-2.05, 1.05, dt + 0.60), (0.55, 0.45, 1.20))


def _build_transept_rose_facade(builder, sign_y):
    """Build North (sign_y=+1) or South (sign_y=-1) Rayonnant Transept Facade with 13.1m Rose Window."""
    bm_m = builder.bm("Mat_Limestone_Main")
    bm_t = builder.bm("Mat_Limestone_Trim")
    bm_d = builder.bm("Mat_Limestone_Dark")
    bm_oak = builder.bm("Mat_Oak_Dark")
    bm_gr = builder.bm("Mat_StainedGlass_Rose")
    bm_gc = builder.bm("Mat_StainedGlass_Clerestory")

    yf = sign_y * 23.8
    # Two monumental corner buttress turrets flanking the facade (X = ±7.2, rising to Z = 48.5 m!)
    for sx in (-1.0, 1.0):
        tx = sx * 7.25
        add_box(bm_m, (tx, yf, 17.5), (2.4, 2.6, 35.0))
        add_box(bm_t, (tx, yf, 35.2), (2.7, 2.9, 0.6))
        # Tall octagonal crocketed corner pinnacle (Z = 35.5 -> 49.0 m)
        add_prism(bm_m, (tx, yf, 35.5), 5.5, 1.25, segs=8)
        add_prism(bm_t, (tx, yf, 41.0), 8.2, 1.18, segs=8, r_top=0.05)

    # 1. Ground Portal (Z = 0 -> 14.0 m) + acute gable
    add_box(bm_m, (-4.8, yf, 7.0), (2.6, 1.4, 14.0))
    add_box(bm_m, ( 4.8, yf, 7.0), (2.6, 1.4, 14.0))
    add_spandrel_wall_over_arch(bm_m, (0.0, yf, 6.2), 7.2, 6.8, 8.2, 1.4, axis='Y', segs=10)
    add_pointed_arch_band(bm_t, (0.0, yf + sign_y * 0.25, 6.2), 7.2, 6.8, 1.2, 0.55, axis='Y', segs=10)
    add_box(bm_oak, (0.0, yf - sign_y * 0.15, 3.0), (5.0, 0.35, 6.0))
    add_box(bm_t, (0.0, yf + sign_y * 0.15, 3.0), (0.45, 0.55, 6.0))
    # Portal triangular gable
    pts_g = [(-4.2, yf + sign_y * 0.75, 10.0), (4.2, yf + sign_y * 0.75, 10.0), (0.0, yf + sign_y * 0.75, 16.5)]
    pts_gb = [(-4.2, yf + sign_y * 0.40, 10.0), (4.2, yf + sign_y * 0.40, 10.0), (0.0, yf + sign_y * 0.40, 16.5)]
    add_quad_extrude(bm_t, pts_g, pts_gb)

    # 2. Glazed Triforium Arcade (Z = 14.5 -> 19.5 m) — translucent stained glass!
    add_box(bm_t, (0.0, yf, 14.4), (13.0, 1.6, 0.45))
    add_box(bm_t, (0.0, yf, 19.6), (13.0, 1.6, 0.45))
    add_box(bm_gc, (0.0, yf, 17.0), (12.2, 0.08, 4.8))
    for i in range(9):
        cx = -5.6 + i * 1.4
        add_cylinder(bm_t, (cx, yf, 14.6), (cx, yf, 19.4), 0.12, 0.12, segs=8)
        if i < 8:
            add_pointed_arch_band(bm_t, (cx + 0.7, yf, 18.2), 1.25, 1.1, 0.42, 0.14, axis='Y', segs=5)

    # 3. Monumental 13.1 m Diameter Rayonnant Rose Window (center X=0, Z=26.5, R=6.55 m — OPEN to interior!)
    rz, rr = 26.5, 6.55
    # Spandrel masonry corners framing the circular rose opening within X in [-6.55, +6.55], Z in [19.8, 33.4]
    segs = 48
    for i in range(segs):
        a0, a1 = 2 * math.pi * i / segs, 2 * math.pi * (i + 1) / segs
        x0, z0 = rr * math.cos(a0), rz + rr * math.sin(a0)
        x1, z1 = rr * math.cos(a1), rz + rr * math.sin(a1)
        # Outer square boundary projection
        sx0 = 6.75 if math.cos(a0) >= 0 else -6.75
        sz0 = 33.6 if math.sin(a0) >= 0 else 19.6
        sx1 = 6.75 if math.cos(a1) >= 0 else -6.75
        sz1 = 33.6 if math.sin(a1) >= 0 else 19.6
        if abs(math.cos(a0)) > abs(math.sin(a0)):
            ox0, oz0 = sx0, rz + (sx0 / max(1e-4, abs(math.cos(a0)))) * abs(math.sin(a0)) * (1 if math.sin(a0) >= 0 else -1)
            oz0 = max(19.6, min(33.6, oz0))
        else:
            oz0 = sz0
            ox0 = max(-6.75, min(6.75, (sz0 - rz) / (math.sin(a0) if abs(math.sin(a0)) > 1e-4 else 1e-4) * math.cos(a0)))
        if abs(math.cos(a1)) > abs(math.sin(a1)):
            ox1, oz1 = sx1, rz + (sx1 / max(1e-4, abs(math.cos(a1)))) * abs(math.sin(a1)) * (1 if math.sin(a1) >= 0 else -1)
            oz1 = max(19.6, min(33.6, oz1))
        else:
            oz1 = sz1
            ox1 = max(-6.75, min(6.75, (sz1 - rz) / (math.sin(a1) if abs(math.sin(a1)) > 1e-4 else 1e-4) * math.cos(a1)))
        add_quad_extrude(bm_m,
                         [(x0, yf - 0.55, z0), (ox0, yf - 0.55, oz0), (ox1, yf - 0.55, oz1), (x1, yf - 0.55, z1)],
                         [(x0, yf + 0.55, z0), (ox0, yf + 0.55, oz0), (ox1, yf + 0.55, oz1), (x1, yf + 0.55, z1)])

    # Intricate 12/24/36 Radial Stone Tracery & Concentric Rings
    for r_ring, rad_t in ((0.95, 0.16), (2.75, 0.18), (4.65, 0.18), (rr, 0.30)):
        pts = [(r_ring * math.cos(2 * math.pi * i / 36), yf, rz + r_ring * math.sin(2 * math.pi * i / 36)) for i in range(36)]
        add_tube_along_points(bm_t, pts, radius=rad_t, segs=6, closed=True)
    for i in range(12):
        ang = 2 * math.pi * i / 12.0
        add_cylinder(bm_t, (0.95 * math.cos(ang), yf, rz + 0.95 * math.sin(ang)),
                     (2.75 * math.cos(ang), yf, rz + 2.75 * math.sin(ang)), 0.11, 0.11, segs=6)
    for i in range(24):
        ang = 2 * math.pi * i / 24.0
        add_cylinder(bm_t, (2.75 * math.cos(ang), yf, rz + 2.75 * math.sin(ang)),
                     (4.65 * math.cos(ang), yf, rz + 4.65 * math.sin(ang)), 0.09, 0.09, segs=6)
    for i in range(36):
        ang = 2 * math.pi * i / 36.0
        add_cylinder(bm_t, (4.65 * math.cos(ang), yf, rz + 4.65 * math.sin(ang)),
                     (rr * math.cos(ang), yf, rz + rr * math.sin(ang)), 0.08, 0.08, segs=6)

    # Luminous Stained Glass Disc (thin, visible from both exterior & interior!)
    add_cylinder(bm_gr, (0.0, yf - 0.03, rz), (0.0, yf + 0.03, rz), rr - 0.06, rr - 0.06, segs=36, smooth=False)

    # 4. Monumental Openwork Triangular Gable (Z = 33.8 -> 44.8 m) with upper rose tracery
    add_box(bm_t, (0.0, yf, 33.8), (13.8, 1.5, 0.65))
    add_quad_extrude(bm_m,
                     [(-6.8, yf - 0.45, 34.0), (6.8, yf - 0.45, 34.0), (0.0, yf - 0.45, 44.8)],
                     [(-6.8, yf + 0.45, 34.0), (6.8, yf + 0.45, 34.0), (0.0, yf + 0.45, 44.8)])
    # Gable raking cornice with crockets & upper rose medallion
    for sx in (-1.0, 1.0):
        p0, p1 = Vector((sx * 7.0, yf + sign_y * 0.55, 34.0)), Vector((0.0, yf + sign_y * 0.55, 45.0))
        add_cylinder(bm_t, p0, p1, 0.30, 0.28, segs=8)
        for k in range(1, 9):
            pc = p0.lerp(p1, k / 9.0)
            add_box(bm_t, (pc.x, pc.y, pc.z + 0.35), (0.28, 0.28, 0.48))
    add_prism(bm_t, (0.0, yf + sign_y * 0.2, 44.8), 2.4, 0.32, segs=8, r_top=0.05)
    # Decorative rose medallion on gable
    gr_pts = [(2.1 * math.cos(2 * math.pi * i / 20), yf + sign_y * 0.55, 37.8 + 2.1 * math.sin(2 * math.pi * i / 20)) for i in range(20)]
    add_tube_along_points(bm_t, gr_pts, radius=0.18, segs=6, closed=True)
    for i in range(12):
        ang = 2 * math.pi * i / 12.0
        add_cylinder(bm_t, (0.0, yf + sign_y * 0.55, 37.8),
                     (2.1 * math.cos(ang), yf + sign_y * 0.55, 37.8 + 2.1 * math.sin(ang)), 0.08, 0.08, segs=6)


def build_transept_arms_and_roof(builder):
    bm_m = builder.bm("Mat_Limestone_Main")
    bm_t = builder.bm("Mat_Limestone_Trim")
    bm_lead = builder.bm("Mat_Lead_Roof")
    bm_gc = builder.bm("Mat_StainedGlass_Clerestory")

    spz, apz = 22.0, 33.0
    for sign_y in (1, -1):
        y_edges = [sign_y * 6.5, sign_y * 12.2, sign_y * 18.0, sign_y * 23.4]
        for bi in range(3):
            y0, y1 = min(y_edges[bi], y_edges[bi + 1]), max(y_edges[bi], y_edges[bi + 1])
            ym = 0.5 * (y0 + y1)
            # Ribbed vault over each transept arm bay
            add_pointed_arch_rib(bm_t, (-6.6, y0, spz), (6.6, y1, spz), apz, radius=0.20)
            add_pointed_arch_rib(bm_t, (-6.6, y1, spz), (6.6, y0, spz), apz, radius=0.20)
            add_pointed_arch_rib(bm_t, (-6.6, y1, spz), (6.6, y1, spz), apz - 0.1, radius=0.24)
            _add_vault_bay_webbing(bm_m, -6.8, 6.8, y0, y1, spz, apz, thickness=0.28, nu=6, nv=6)
            # Side clerestory walls (X = ±6.8, Z = 19.8 -> 34.5) with stained glass windows
            for sx in (-6.8, 6.8):
                add_box(bm_m, (sx, y0 + 0.5, 27.0), (0.95, 1.0, 14.5))
                add_box(bm_m, (sx, y1 - 0.5, 27.0), (0.95, 1.0, 14.5))
                add_spandrel_wall_over_arch(bm_m, (sx, ym, 28.0), 4.4, 4.0, 6.5, 0.95, axis='X', segs=8)
                add_box(bm_gc, (sx, ym, 24.5), (0.06, 4.2, 8.8))
                # Lower wall closing transept flanks beyond aisles (|Y| > 18.3)
                if abs(ym) > 18.0:
                    add_box(bm_m, (sx, ym, 10.0), (1.1, abs(y1 - y0), 20.0))

        # Build North & South Rayonnant Rose Facades
        _build_transept_rose_facade(builder, sign_y)

    # Steep 55-deg N-S Lead Pitched Roof over Transept (Y in [-23.6, +23.6], X in [-7.2, +7.2], Z = 34.5 -> 43.5)
    for sx in (-1.0, 1.0):
        add_quad_extrude(bm_lead,
                         [(sx * 7.2, -23.6, 34.5), (sx * 7.2, 23.6, 34.5), (0.0, 23.6, 43.5), (0.0, -23.6, 43.5)],
                         [(sx * 6.85, -23.6, 34.5), (sx * 6.85, 23.6, 34.5), (0.0, 23.6, 43.15), (0.0, -23.6, 43.15)])
    add_box(bm_lead, (0.0, 0.0, 43.7), (0.28, 47.2, 0.42))


def build_viollet_le_duc_spire(builder):
    """Build Viollet-le-Duc's 96.0 m Crossing Spire (Flèche) at (0, 0, Z = 42.0 -> 96.0 m)."""
    bm_lead = builder.bm("Mat_Lead_Roof")
    bm_pat = builder.bm("Mat_Bronze_Patina")
    bm_gold = builder.bm("Mat_Gold_Gilt")

    # 1. Square-to-Octagonal Lead Base Pedestal (Z = 42.0 -> 48.0 m)
    add_box(bm_lead, (0.0, 0.0, 44.5), (7.6, 7.6, 5.0))
    add_prism(bm_lead, (0.0, 0.0, 46.5), 2.0, 4.4, segs=8, rot_z=math.pi / 8.0, r_top=3.9)

    # 2. Four Diagonal Stepped Ridges with 16 Green-Patinated Bronze Statues (12 Apostles + 4 Evangelists)
    for k in range(4):
        ang = math.pi * 0.25 + k * math.pi * 0.5
        dx, dy = math.cos(ang), math.sin(ang)
        # Diagonal buttress spine
        add_cylinder(bm_lead, (dx * 5.8, dy * 5.8, 42.2), (dx * 3.2, dy * 3.2, 49.0), 0.55, 0.42, segs=6)
        # 4 stepped bronze statues per diagonal (16 total, ~3.0 m tall each)
        for s in range(4):
            dist = 5.4 - s * 0.72
            zb = 42.8 + s * 1.45
            sx, sy = dx * dist, dy * dist
            add_box(bm_lead, (sx, sy, zb - 0.3), (0.65, 0.65, 0.6))
            add_cylinder(bm_pat, (sx, sy, zb), (sx, sy, zb + 2.2), 0.34, 0.24, segs=8)
            add_uv_sphere(bm_pat, (sx, sy, zb + 2.55), 0.24, u_segs=8, v_segs=6)

    # 3. Two Octagonal Openwork Gothic Stages (Z = 48.0 -> 64.0 m)
    stage_specs = [
        (48.0, 56.5, 3.65, 0.26, 1.45),
        (56.5, 64.0, 2.75, 0.22, 1.20),
    ]
    for zb, zt, r_st, r_col, pin_h in stage_specs:
        add_prism(bm_lead, (0.0, 0.0, zb), 0.7, r_st * 1.08, segs=8, rot_z=math.pi / 8.0)
        add_prism(bm_lead, (0.0, 0.0, zt - 0.6), 0.7, r_st * 1.05, segs=8, rot_z=math.pi / 8.0)
        # Inner core pier
        add_prism(bm_lead, (0.0, 0.0, zb), zt - zb, r_st * 0.42, segs=8, rot_z=math.pi / 8.0)
        # 8 corner shafts + flying gablets + corner pinnacles
        for i in range(8):
            ang = math.pi / 8.0 + 2.0 * math.pi * i / 8.0
            cx, cy = r_st * math.cos(ang), r_st * math.sin(ang)
            add_cylinder(bm_lead, (cx, cy, zb), (cx, cy, zt), r_col, r_col * 0.88, segs=8)
            add_prism(bm_lead, (cx * 1.06, cy * 1.06, zt - 0.2), pin_h * 2.4, r_col * 1.35, segs=6, r_top=0.04)
            # Pointed gablet on each of the 8 faces
            ang_m = ang + math.pi / 8.0
            gx, gy = r_st * 0.94 * math.cos(ang_m), r_st * 0.94 * math.sin(ang_m)
            add_prism(bm_lead, (gx, gy, zt - 1.2), 3.4, r_st * 0.36, segs=4, rot_z=ang_m, r_top=0.04)

    # 4. Slender Octagonal Lead-Clad Needle Spire (Z = 64.0 -> 91.0 m) with Crockets along all 8 ribs
    add_prism(bm_lead, (0.0, 0.0, 64.0), 27.0, 2.35, segs=8, rot_z=math.pi / 8.0, r_top=0.14)
    n_crock = 18
    for c in range(1, n_crock):
        frac = c / n_crock
        zc = 64.0 + frac * 26.5
        rc = 2.35 * (1.0 - frac) + 0.16
        for i in range(8):
            ang = math.pi / 8.0 + 2.0 * math.pi * i / 8.0
            add_box(bm_lead, (rc * math.cos(ang), rc * math.sin(ang), zc),
                    (0.28 * (1.0 - 0.5 * frac), 0.28 * (1.0 - 0.5 * frac), 0.34), rot_euler=(0.0, 0.0, ang))

    # 5. Gilded Summit Crown, Cross & Rooster Weathervane (Z = 91.0 -> 96.0 m)
    add_prism(bm_gold, (0.0, 0.0, 90.8), 1.0, 0.48, segs=12, r_top=0.35)
    add_cylinder(bm_gold, (0.0, 0.0, 91.5), (0.0, 0.0, 95.4), 0.09, 0.07, segs=10)
    add_cylinder(bm_gold, (-1.15, 0.0, 93.8), (1.15, 0.0, 93.8), 0.08, 0.08, segs=10)
    add_uv_sphere(bm_gold, (0.0, 0.0, 93.8), 0.24)
    # Rooster weathervane silhouette at Z = 95.4 -> 96.0 m
    add_uv_sphere(bm_gold, (0.0, 0.0, 95.65), 0.28)
    add_box(bm_gold, (0.28, 0.0, 95.82), (0.35, 0.14, 0.32), rot_euler=(0.0, -0.35, 0.0))
    add_box(bm_gold, (-0.30, 0.0, 95.80), (0.42, 0.10, 0.38), rot_euler=(0.0, 0.45, 0.0))


def build_transept_and_spire(get_mat, collection):
    builder = MatMeshBuilder()
    build_crossing(builder)
    build_transept_arms_and_roof(builder)
    build_viollet_le_duc_spire(builder)
    return builder.finalize(get_mat, collection, prefix="ND_TranseptSpire")
