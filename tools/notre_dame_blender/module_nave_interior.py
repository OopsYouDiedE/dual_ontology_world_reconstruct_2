# -*- coding: utf-8 -*-
"""
Notre-Dame de Paris — Module 2: Nave, Double Aisles, 3-Tier Interior Elevation,
Sexpartite Ribbed Vaults, Steep Lead Roof & Interior Nave Furnishings.
Blender 5.3 compatible (bpy + bmesh).
"""
import math
import bpy
import bmesh
from mathutils import Vector

ALLOWED_MATERIALS = (
    "Mat_Limestone_Main",
    "Mat_Limestone_Trim",
    "Mat_Limestone_Dark",
    "Mat_Lead_Roof",
    "Mat_Oak_Dark",
    "Mat_Marble_White",
    "Mat_Marble_Black",
    "Mat_StainedGlass_Clerestory",
)

PIER_XS = [-55.0, -49.0, -43.0, -37.0, -31.0, -25.0, -19.0, -13.0, -7.0]
BAY_LEN = 6.0
Y_NAVE = 6.5
Y_INNER = 12.4
Y_OUTER = 18.3
Y_CHAPEL = 22.0

Z_ARCADE_SPRING = 8.5
Z_ARCADE_APEX = 10.5
Z_OUTER_VAULT_APEX = 10.1
Z_TRIBUNE_FLOOR = 11.2
Z_TRIBUNE_TOP = 19.2
Z_CLERESTORY_BASE = 20.0
Z_CLERESTORY_TOP = 32.0
Z_VAULT_SPRING = 21.0
Z_VAULT_APEX = 33.0
Z_ROOF_EAVE = 34.5
Z_ROOF_RIDGE = 43.5


def _safe_face(bm, verts):
    uv = []
    for v in verts:
        if not uv or v != uv[-1]:
            uv.append(v)
    if len(uv) >= 2 and uv[0] == uv[-1]:
        uv.pop()
    if len(uv) < 3:
        return None
    try:
        return bm.faces.new(uv)
    except ValueError:
        return None


def add_box(bm, center, size):
    cx, cy, cz = center
    hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
    if hx <= 1e-6 or hy <= 1e-6 or hz <= 1e-6:
        return
    coords = [
        (cx - hx, cy - hy, cz - hz), (cx + hx, cy - hy, cz - hz),
        (cx + hx, cy + hy, cz - hz), (cx - hx, cy + hy, cz - hz),
        (cx - hx, cy - hy, cz + hz), (cx + hx, cy - hy, cz + hz),
        (cx + hx, cy + hy, cz + hz), (cx - hx, cy + hy, cz + hz),
    ]
    v = [bm.verts.new(c) for c in coords]
    for f in ((v[0], v[3], v[2], v[1]), (v[4], v[5], v[6], v[7]),
              (v[0], v[1], v[5], v[4]), (v[2], v[3], v[7], v[6]),
              (v[0], v[4], v[7], v[3]), (v[1], v[2], v[6], v[5])):
        _safe_face(bm, f)


def add_cylinder(bm, center_bottom, r_bot, r_top, height, segments=16, rot_offset=0.0, cap_bot=True, cap_top=True):
    if height <= 1e-6 or segments < 3:
        return
    cx, cy, cz = center_bottom
    bot_ring, top_ring = [], []
    for i in range(segments):
        ang = rot_offset + (2.0 * math.pi * i) / segments
        ca, sa = math.cos(ang), math.sin(ang)
        bot_ring.append(bm.verts.new((cx + r_bot * ca, cy + r_bot * sa, cz)))
        top_ring.append(bm.verts.new((cx + r_top * ca, cy + r_top * sa, cz + height)))
    for i in range(segments):
        ni = (i + 1) % segments
        f = _safe_face(bm, (bot_ring[i], bot_ring[ni], top_ring[ni], top_ring[i]))
        if f: f.smooth = True
    if cap_bot: _safe_face(bm, list(reversed(bot_ring)))
    if cap_top: _safe_face(bm, top_ring)


def add_torus_ring(bm, center, major_r, minor_r, seg_major=14, seg_minor=6):
    cx, cy, cz = center
    rings = []
    for i in range(seg_major):
        phi = (2.0 * math.pi * i) / seg_major
        cp, sp = math.cos(phi), math.sin(phi)
        ring = []
        for j in range(seg_minor):
            theta = (2.0 * math.pi * j) / seg_minor
            r = major_r + minor_r * math.cos(theta)
            ring.append(bm.verts.new((cx + r * cp, cy + r * sp, cz + minor_r * math.sin(theta))))
        rings.append(ring)
    for i in range(seg_major):
        ni = (i + 1) % seg_major
        for j in range(seg_minor):
            nj = (j + 1) % seg_minor
            f = _safe_face(bm, (rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]))
            if f: f.smooth = True


def pointed_arch_half_point(u, half_span, rise):
    a = max(half_span, 1e-4)
    h = max(rise, 1e-4)
    cx = (h * h - a * a) / (2.0 * a)
    r = cx + a
    theta = math.pi + u * (math.atan2(h, -cx) - math.pi)
    return cx + r * math.cos(theta), r * math.sin(theta)


def sample_pointed_arch_2d(span, rise, half_steps=8):
    a = span * 0.5
    pts = [pointed_arch_half_point(i / half_steps, a, rise) for i in range(half_steps + 1)]
    for i in range(half_steps - 1, -1, -1):
        x, z = pointed_arch_half_point(i / half_steps, a, rise)
        pts.append((-x, z))
    return pts


def sample_half_arch_3d(p_spring, p_apex, steps=8):
    ps, pa = Vector(p_spring), Vector(p_apex)
    horiz = Vector((pa.x - ps.x, pa.y - ps.y, 0.0))
    half_span = horiz.length
    rise = pa.z - ps.z
    if half_span < 1e-5:
        return [ps.lerp(pa, i / steps) for i in range(steps + 1)]
    h_dir = horiz / half_span
    pts = []
    for i in range(steps + 1):
        xl, zl = pointed_arch_half_point(i / steps, half_span, rise)
        dist = half_span + xl
        pts.append(Vector((ps.x + h_dir.x * dist, ps.y + h_dir.y * dist, ps.z + zl)))
    return pts


def gothic_rib_profile(width, depth):
    hw, hd = width * 0.5, depth * 0.5
    return [(-hw * 0.55, -hd), (hw * 0.55, -hd), (hw, -hd * 0.35), (hw, hd * 0.65),
            (hw * 0.65, hd), (-hw * 0.65, hd), (-hw, hd * 0.65), (-hw, -hd * 0.35)]


def sweep_profile_along_points(bm, points, profile_2d, cap_ends=True):
    n = len(points)
    if n < 2: return
    pts = [Vector(p) for p in points]
    m = len(profile_2d)
    rings = []
    prev_up = None
    for i, p in enumerate(pts):
        t = (pts[1] - pts[0]) if i == 0 else ((pts[-1] - pts[-2]) if i == n - 1 else (pts[i + 1] - pts[i - 1]))
        t = Vector((0.0, 0.0, 1.0)) if t.length < 1e-6 else t.normalized()
        ref = Vector((0.0, 0.0, 1.0)) if prev_up is None else prev_up
        if abs(t.dot(ref)) > 0.96:
            ref = Vector((1.0, 0.0, 0.0)) if abs(t.x) < 0.8 else Vector((0.0, 1.0, 0.0))
        right = t.cross(ref).normalized()
        up = right.cross(t).normalized()
        prev_up = up
        rings.append([bm.verts.new(p + right * ox + up * oy) for ox, oy in profile_2d])
    for i in range(n - 1):
        r0, r1 = rings[i], rings[i + 1]
        for j in range(m):
            nj = (j + 1) % m
            _safe_face(bm, (r0[j], r0[nj], r1[nj], r1[j]))
    if cap_ends:
        _safe_face(bm, list(reversed(rings[0])))
        _safe_face(bm, rings[-1])


def add_arch_spandrel_wall(bm, cx, cy, span, z_spring, rise, z_top, thickness, axis="X", half_steps=8):
    arch_2d = sample_pointed_arch_2d(span, rise, half_steps=half_steps)
    ht = thickness * 0.5
    n = len(arch_2d)
    def make_pt(u, z, off):
        return Vector((cx + u, cy + off, z)) if axis == "X" else Vector((cx + off, cy + u, z))
    fb = [bm.verts.new(make_pt(u, z_spring + z, -ht)) for u, z in arch_2d]
    ft = [bm.verts.new(make_pt(u, z_top, -ht)) for u, _ in arch_2d]
    bb = [bm.verts.new(make_pt(u, z_spring + z, ht)) for u, z in arch_2d]
    bt = [bm.verts.new(make_pt(u, z_top, ht)) for u, _ in arch_2d]
    for i in range(n - 1):
        _safe_face(bm, (fb[i], fb[i + 1], ft[i + 1], ft[i]))
        _safe_face(bm, (bb[i + 1], bb[i], bt[i], bt[i + 1]))
        _safe_face(bm, (fb[i + 1], fb[i], bb[i], bb[i + 1]))
        _safe_face(bm, (ft[i], ft[i + 1], bt[i + 1], bt[i]))
    _safe_face(bm, (fb[0], ft[0], bt[0], bb[0]))
    _safe_face(bm, (fb[-1], bb[-1], bt[-1], ft[-1]))


def add_pointed_glass_pane(bm, cx, cy, span, z_bot, z_spring, rise, thickness=0.04, axis="X", half_steps=7):
    arch_2d = sample_pointed_arch_2d(span, rise, half_steps=half_steps)
    ht = thickness * 0.5
    n = len(arch_2d)
    def make_pt(u, z, off):
        return Vector((cx + u, cy + off, z)) if axis == "X" else Vector((cx + off, cy + u, z))
    fb = [bm.verts.new(make_pt(u, z_bot, -ht)) for u, _ in arch_2d]
    ft = [bm.verts.new(make_pt(u, z_spring + z, -ht)) for u, z in arch_2d]
    bb = [bm.verts.new(make_pt(u, z_bot, ht)) for u, _ in arch_2d]
    bt = [bm.verts.new(make_pt(u, z_spring + z, ht)) for u, z in arch_2d]
    for i in range(n - 1):
        _safe_face(bm, (fb[i], fb[i + 1], ft[i + 1], ft[i]))
        _safe_face(bm, (bb[i + 1], bb[i], bt[i], bt[i + 1]))


def add_circular_frame(bm, center, r_inner, r_outer, thickness, axis="Y", segments=16):
    cx, cy, cz = center
    ht = thickness * 0.5
    in0, in1, out0, out1 = [], [], [], []
    for i in range(segments):
        ang = (2.0 * math.pi * i) / segments
        ca, sa = math.cos(ang), math.sin(ang)
        if axis == "Y":
            in0.append(bm.verts.new((cx + r_inner * ca, cy - ht, cz + r_inner * sa)))
            in1.append(bm.verts.new((cx + r_inner * ca, cy + ht, cz + r_inner * sa)))
            out0.append(bm.verts.new((cx + r_outer * ca, cy - ht, cz + r_outer * sa)))
            out1.append(bm.verts.new((cx + r_outer * ca, cy + ht, cz + r_outer * sa)))
        else:
            in0.append(bm.verts.new((cx - ht, cy + r_inner * ca, cz + r_inner * sa)))
            in1.append(bm.verts.new((cx + ht, cy + r_inner * ca, cz + r_inner * sa)))
            out0.append(bm.verts.new((cx - ht, cy + r_outer * ca, cz + r_outer * sa)))
            out1.append(bm.verts.new((cx + ht, cy + r_outer * ca, cz + r_outer * sa)))
    for i in range(segments):
        ni = (i + 1) % segments
        _safe_face(bm, (in0[i], out0[i], out0[ni], in0[ni]))
        _safe_face(bm, (in1[ni], out1[ni], out1[i], in1[i]))
        _safe_face(bm, (out0[i], out1[i], out1[ni], out0[ni]))
        _safe_face(bm, (in1[i], in0[i], in0[ni], in1[ni]))


def add_circular_disc(bm, center, radius, thickness, axis="Y", segments=16):
    cx, cy, cz = center
    ht = thickness * 0.5
    r0, r1 = [], []
    for i in range(segments):
        ang = (2.0 * math.pi * i) / segments
        ca, sa = math.cos(ang), math.sin(ang)
        if axis == "Y":
            r0.append(bm.verts.new((cx + radius * ca, cy - ht, cz + radius * sa)))
            r1.append(bm.verts.new((cx + radius * ca, cy + ht, cz + radius * sa)))
        else:
            r0.append(bm.verts.new((cx - ht, cy + radius * ca, cz + radius * sa)))
            r1.append(bm.verts.new((cx + ht, cy + radius * ca, cz + radius * sa)))
    _safe_face(bm, list(reversed(r0)))
    _safe_face(bm, r1)


def add_vault_severy(bm, p_a, p_b, p_apex, edge_ab_rise, thickness=0.22, u_steps=7, v_steps=6):
    pa, pb, px = Vector(p_a), Vector(p_b), Vector(p_apex)
    z_spring = 0.5 * (pa.z + pb.z)
    z_apex = px.z
    dz_total = max(z_apex - z_spring, 1e-4)
    curve_a = sample_half_arch_3d(pa, px, steps=u_steps)
    curve_b = sample_half_arch_3d(pb, px, steps=u_steps)
    ab_span = Vector((pb.x - pa.x, pb.y - pa.y, 0.0)).length
    ab_2d = sample_pointed_arch_2d(ab_span, edge_ab_rise, half_steps=v_steps // 2)
    actual_v = len(ab_2d) - 1

    bot_grid, top_grid = [], []
    for iu in range(u_steps):
        u = iu / u_steps
        fa = (curve_a[iu].z - z_spring) / dz_total
        fb = (curve_b[iu].z - z_spring) / dz_total
        rb, rt = [], []
        for iv in range(actual_v + 1):
            v = iv / actual_v
            p_xy = pa.lerp(pb, v).lerp(px, u)
            z_edge = z_spring + ab_2d[iv][1]
            fu = (1.0 - v) * fa + v * fb
            z_val = (1.0 - fu) * z_edge + fu * z_apex
            rb.append(bm.verts.new((p_xy.x, p_xy.y, z_val)))
            rt.append(bm.verts.new((p_xy.x, p_xy.y, z_val + thickness)))
        bot_grid.append(rb)
        top_grid.append(rt)

    vab = bm.verts.new((px.x, px.y, z_apex))
    vat = bm.verts.new((px.x, px.y, z_apex + thickness))
    for iu in range(u_steps - 1):
        for iv in range(actual_v):
            f1 = _safe_face(bm, (bot_grid[iu][iv], bot_grid[iu][iv + 1], bot_grid[iu + 1][iv + 1], bot_grid[iu + 1][iv]))
            f2 = _safe_face(bm, (top_grid[iu][iv + 1], top_grid[iu][iv], top_grid[iu + 1][iv], top_grid[iu + 1][iv + 1]))
            if f1: f1.smooth = True
            if f2: f2.smooth = True
    lu = u_steps - 1
    for iv in range(actual_v):
        f1 = _safe_face(bm, (bot_grid[lu][iv], bot_grid[lu][iv + 1], vab))
        f2 = _safe_face(bm, (top_grid[lu][iv + 1], top_grid[lu][iv], vat))
        if f1: f1.smooth = True
        if f2: f2.smooth = True


def add_keystone_boss(bm, center, radius=0.52, depth=0.42):
    cx, cy, cz = center
    add_cylinder(bm, (cx, cy, cz - depth * 0.55), radius * 0.85, radius, depth * 0.6, segments=12)
    add_cylinder(bm, (cx, cy, cz - depth * 0.72), radius * 0.42, radius * 0.65, depth * 0.22, segments=10)


def _build_floor(bms):
    bm_w, bm_b, bm_d = bms["Mat_Marble_White"], bms["Mat_Marble_Black"], bms["Mat_Limestone_Dark"]
    add_box(bm_d, (-31.0, 0.0, -0.14), (48.0, 44.4, 0.20))
    tile = 1.0
    for ix in range(-55, -7):
        for iy in range(-22, 22):
            bm_t = bm_w if ((ix + iy) % 2 == 0) else bm_b
            add_box(bm_t, (ix + 0.5, iy + 0.5, -0.02), (0.985, 0.985, 0.04))


def _build_main_pier(bms, x, side, is_major):
    bm_m, bm_t = bms["Mat_Limestone_Main"], bms["Mat_Limestone_Trim"]
    y = side * Y_NAVE
    inward = -side
    add_box(bm_t, (x, y, 0.28), (1.72, 1.72, 0.56))
    add_cylinder(bm_t, (x, y, 0.56), 0.84, 0.72, 0.24, segments=8, rot_offset=math.pi / 8.0)
    add_torus_ring(bm_t, (x, y, 0.86), 0.66, 0.075, seg_major=16, seg_minor=6)
    add_cylinder(bm_m, (x, y, 0.94), 0.625, 0.625, 6.46, segments=18)
    # Foliate Corinthian capital
    add_torus_ring(bm_t, (x, y, 7.42), 0.64, 0.055, seg_major=16, seg_minor=6)
    add_cylinder(bm_t, (x, y, 7.45), 0.63, 0.80, 0.88, segments=14)
    for k in range(8):
        ang = (2.0 * math.pi * k) / 8.0
        add_cylinder(bm_t, (x + math.cos(ang) * 0.76, y + math.sin(ang) * 0.76, 7.62), 0.13, 0.07, 0.55, segments=6)
    add_box(bm_t, (x, y, 8.46), (1.68, 1.68, 0.26))
    # 3 clustered colonnette shafts rising to vault springing (Z = 21.0 m)
    rc = 0.15 if is_major else 0.125
    rf = 0.105 if is_major else 0.088
    sy_c, sy_f = y + inward * 0.56, y + inward * 0.48
    fdx = 0.28 if is_major else 0.24
    for sx, sy, sr in ((x, sy_c, rc), (x - fdx, sy_f, rf), (x + fdx, sy_f, rf)):
        add_cylinder(bm_t, (sx, sy, 8.62), sr, sr, 12.05, segments=8)
        add_torus_ring(bm_t, (sx, sy, 11.15), sr * 1.18, sr * 0.28, seg_major=8, seg_minor=5)
        add_torus_ring(bm_t, (sx, sy, 19.60), sr * 1.18, sr * 0.28, seg_major=8, seg_minor=5)
        add_cylinder(bm_t, (sx, sy, 20.65), sr, sr * 1.55, 0.36, segments=8)
    add_box(bm_t, (x, y + inward * 0.46, 21.06), (0.98 if is_major else 0.84, 0.62, 0.16))


def _build_secondary_pier(bms, x, side):
    bm_m, bm_t = bms["Mat_Limestone_Main"], bms["Mat_Limestone_Trim"]
    y = side * Y_INNER
    add_box(bm_t, (x, y, 0.24), (1.42, 1.42, 0.48))
    add_cylinder(bm_m, (x, y, 0.48), 0.50, 0.50, 6.95, segments=14)
    add_cylinder(bm_t, (x, y, 7.43), 0.51, 0.66, 0.72, segments=12)
    add_box(bm_t, (x, y, 8.28), (1.36, 1.36, 0.24))


def _build_quadripartite_vault(bms, x0, x1, y_a, y_b, z_spring, z_apex, rib_w=0.24, rib_d=0.28):
    bm_m, bm_t = bms["Mat_Limestone_Main"], bms["Mat_Limestone_Trim"]
    y_min, y_max = (y_a, y_b) if y_a < y_b else (y_b, y_a)
    xc, yc = 0.5 * (x0 + x1), 0.5 * (y_min + y_max)
    p_apex = Vector((xc, yc, z_apex))
    corners = [Vector((x0, y_min, z_spring)), Vector((x1, y_min, z_spring)),
               Vector((x1, y_max, z_spring)), Vector((x0, y_max, z_spring))]
    prof = gothic_rib_profile(rib_w, rib_d)
    for cs, ce in ((corners[0], corners[2]), (corners[1], corners[3])):
        pts = sample_half_arch_3d(cs, p_apex, steps=6) + list(reversed(sample_half_arch_3d(ce, p_apex, steps=6)))[1:]
        sweep_profile_along_points(bm_t, pts, prof)
    for i in range(4):
        add_vault_severy(bm_m, corners[i], corners[(i + 1) % 4], p_apex,
                         edge_ab_rise=(z_apex - z_spring) * 0.9, thickness=0.16, u_steps=5, v_steps=4)
    add_keystone_boss(bm_t, (xc, yc, z_apex), radius=0.32, depth=0.28)


def _build_sexpartite_vault(bms, x0, x1):
    """Build one 12m x 13m six-part sexpartite ribbed vault over 2 nave bays."""
    bm_m, bm_t = bms["Mat_Limestone_Main"], bms["Mat_Limestone_Trim"]
    xm = 0.5 * (x0 + x1)
    zs, za = Z_VAULT_SPRING, Z_VAULT_APEX
    p_apex = Vector((xm, 0.0, za))

    p_sw, p_nw = Vector((x0, -Y_NAVE, zs)), Vector((x0, Y_NAVE, zs))
    p_sm, p_nm = Vector((xm, -Y_NAVE, zs)), Vector((xm, Y_NAVE, zs))
    p_se, p_ne = Vector((x1, -Y_NAVE, zs)), Vector((x1, Y_NAVE, zs))

    # Main transverse arches (width 0.45 m x 0.40 m) at x0 and x1
    prof_trans = gothic_rib_profile(0.45, 0.40)
    for px in (x0, x1):
        pts = (sample_half_arch_3d((px, -Y_NAVE, zs), (px, 0.0, za - 0.15), steps=9)
               + list(reversed(sample_half_arch_3d((px, Y_NAVE, zs), (px, 0.0, za - 0.15), steps=9)))[1:])
        sweep_profile_along_points(bm_t, pts, prof_trans)

    # Intermediate transverse rib & 2 diagonal crossing ribs (width 0.30 m x 0.40 m)
    prof_diag = gothic_rib_profile(0.30, 0.40)
    for pa, pb in ((p_sm, p_nm), (p_sw, p_ne), (p_nw, p_se)):
        pts = sample_half_arch_3d(pa, p_apex, steps=10) + list(reversed(sample_half_arch_3d(pb, p_apex, steps=10)))[1:]
        sweep_profile_along_points(bm_t, pts, prof_diag)

    # 6 vault severies (2 large end cells + 4 steep lateral cells)
    edge_rise = (za - zs) * 0.92
    add_vault_severy(bm_m, p_sw, p_nw, p_apex, edge_rise, thickness=0.22, u_steps=7, v_steps=6)
    add_vault_severy(bm_m, p_ne, p_se, p_apex, edge_rise, thickness=0.22, u_steps=7, v_steps=6)
    add_vault_severy(bm_m, p_sw, p_sm, p_apex, edge_rise * 0.85, thickness=0.22, u_steps=6, v_steps=4)
    add_vault_severy(bm_m, p_sm, p_se, p_apex, edge_rise * 0.85, thickness=0.22, u_steps=6, v_steps=4)
    add_vault_severy(bm_m, p_nw, p_nm, p_apex, edge_rise * 0.85, thickness=0.22, u_steps=6, v_steps=4)
    add_vault_severy(bm_m, p_nm, p_ne, p_apex, edge_rise * 0.85, thickness=0.22, u_steps=6, v_steps=4)

    # Central sculpted keystone boss
    add_keystone_boss(bm_t, (xm, 0.0, za), radius=0.58, depth=0.45)


def _build_nave_elevation_and_aisles(bms):
    bm_m = bms["Mat_Limestone_Main"]
    bm_t = bms["Mat_Limestone_Trim"]
    bm_d = bms["Mat_Limestone_Dark"]
    bm_g = bms["Mat_StainedGlass_Clerestory"]

    for i, x in enumerate(PIER_XS):
        is_major = (i % 2 == 0)
        for side in (-1.0, 1.0):
            if x > -55.0 and x < -7.0:
                _build_main_pier(bms, x, side, is_major)
            _build_secondary_pier(bms, x, side)
            # Chapel dividing buttress wall between outer aisle and chapel exterior
            add_box(bm_m, (x, side * 20.15, 5.1), (0.85, 3.7, 10.2))

    # Build 8 single bays
    for bi in range(8):
        x0, x1 = PIER_XS[bi], PIER_XS[bi + 1]
        xc = 0.5 * (x0 + x1)
        for side in (-1.0, 1.0):
            yn = side * Y_NAVE
            yi = side * Y_INNER
            yo = side * Y_OUTER
            yc = side * Y_CHAPEL

            # 1. Ground Arcade pointed arch & spandrel wall (Z = 8.5 -> 11.2 m)
            add_arch_spandrel_wall(bm_m, xc, yn, 4.75, Z_ARCADE_SPRING, 2.0, Z_TRIBUNE_FLOOR, 0.95, axis="X")
            pts_arc = [Vector((xc + u, yn, Z_ARCADE_SPRING + z)) for u, z in sample_pointed_arch_2d(4.75, 2.0, 7)]
            sweep_profile_along_points(bm_t, pts_arc, gothic_rib_profile(0.32, 0.28))

            # Double aisles quadripartite vaults
            _build_quadripartite_vault(bms, x0, x1, yn, yi, 8.3, Z_ARCADE_APEX)
            _build_quadripartite_vault(bms, x0, x1, yi, yo, 8.1, Z_OUTER_VAULT_APEX)

            # Outer aisle & chapel exterior wall with pointed stained-glass window (Y = ±22.0)
            add_box(bm_m, (xc, yc, 1.3), (5.2, 0.85, 2.6))
            add_arch_spandrel_wall(bm_m, xc, yc, 3.8, 7.6, 2.2, 10.8, 0.85, axis="X")
            add_box(bm_m, (x0 + 0.55, yc, 5.1), (1.1, 0.85, 5.0))
            add_box(bm_m, (x1 - 0.55, yc, 5.1), (1.1, 0.85, 5.0))
            add_pointed_glass_pane(bm_g, xc, yc, 3.7, 2.6, 7.6, 2.15, thickness=0.05, axis="X")
            add_box(bm_t, (xc, yc, 5.6), (0.14, 0.24, 6.0))
            # Outer aisle flat stone roof slab (Z = 10.3 -> 10.8)
            add_box(bm_d, (xc, side * 17.2, 10.55), (6.0, 9.8, 0.45))

            # 2. Tribune Gallery (Z = 11.2 -> 19.2 m)
            add_box(bm_t, (xc, yn, Z_TRIBUNE_FLOOR + 0.15), (6.0, 1.15, 0.30))
            add_box(bm_m, (xc, side * 9.45, Z_TRIBUNE_FLOOR - 0.15), (6.0, 5.9, 0.35))
            # Outer tribune back wall with window at Y = ±12.4
            add_box(bm_m, (xc, yi, 12.2), (5.2, 0.8, 2.0))
            add_arch_spandrel_wall(bm_m, xc, yi, 3.4, 16.5, 2.0, 19.5, 0.8, axis="X")
            add_box(bm_m, (x0 + 0.65, yi, 15.0), (1.3, 0.8, 5.6))
            add_box(bm_m, (x1 - 0.65, yi, 15.0), (1.3, 0.8, 5.6))
            add_pointed_glass_pane(bm_g, xc, yi, 3.3, 13.2, 16.5, 1.95, thickness=0.04, axis="X")
            # Tribune inner arcade facing nave: grand arch + triple colonnettes
            add_arch_spandrel_wall(bm_m, xc, yn, 4.7, 16.2, 2.5, Z_CLERESTORY_BASE, 0.90, axis="X")
            add_box(bm_t, (xc, yn, 11.75), (4.8, 0.32, 0.95))
            for k in range(2):
                tx = xc - 0.78 + k * 1.56
                add_cylinder(bm_t, (tx, yn, 12.2), 0.11, 0.11, 3.6, segments=8)
                add_cylinder(bm_t, (tx, yn, 15.8), 0.12, 0.22, 0.28, segments=8)
            for k in range(3):
                sub_x = xc - 1.56 + k * 1.56
                sub_pts = [Vector((sub_x + u, yn, 16.0 + z)) for u, z in sample_pointed_arch_2d(1.48, 1.15, 5)]
                sweep_profile_along_points(bm_t, sub_pts, gothic_rib_profile(0.22, 0.22))
            # Tribune flat terrace roof (Z = 19.3 -> 19.9)
            add_box(bm_d, (xc, side * 9.5, 19.6), (6.0, 6.2, 0.55))

            # 3. Clerestory Windows (Z = 20.0 -> 32.0 m): twin lancets + upper rose oculus (OPEN & LUMINOUS!)
            add_box(bm_t, (xc, yn, Z_CLERESTORY_BASE + 0.15), (6.0, 1.15, 0.30))
            add_box(bm_m, (x0 + 0.55, yn, 26.8), (1.1, 0.95, 13.6))
            add_box(bm_m, (x1 - 0.55, yn, 26.8), (1.1, 0.95, 13.6))
            add_arch_spandrel_wall(bm_m, xc, yn, 4.8, 28.0, 4.2, Z_ROOF_EAVE, 0.95, axis="X")
            # Central mullion & twin lancet tracery + stained glass
            add_box(bm_t, (xc, yn, 24.4), (0.20, 0.36, 8.2))
            for s in (-1.0, 1.0):
                lx = xc + s * 1.18
                l_pts = [Vector((lx + u, yn, 26.8 + z)) for u, z in sample_pointed_arch_2d(2.15, 1.85, 5)]
                sweep_profile_along_points(bm_t, l_pts, gothic_rib_profile(0.18, 0.24))
                add_pointed_glass_pane(bm_g, lx, yn, 2.15, 20.3, 26.8, 1.85, thickness=0.04, axis="X")
            # Upper oculus ring & stained glass disc
            add_circular_frame(bm_t, (xc, yn, 30.0), 1.02, 1.24, 0.36, axis="Y", segments=16)
            add_circular_disc(bm_g, (xc, yn, 30.0), 1.02, 0.04, axis="Y", segments=16)
            # Wall top cornice & openwork eaves parapet (Z = 34.0 -> 35.4)
            add_box(bm_t, (xc, yn, 34.4), (6.0, 1.35, 0.35))
            add_box(bm_t, (xc, yn + side * 0.45, 35.1), (6.0, 0.25, 1.15))

    # 4. Four Sexpartite Ribbed Vaults (each 12 m x 13 m)
    for vi in range(4):
        _build_sexpartite_vault(bms, PIER_XS[vi * 2], PIER_XS[vi * 2 + 2])


def _build_nave_roof_and_pews(bms):
    bm_lead = bms["Mat_Lead_Roof"]
    bm_oak = bms["Mat_Oak_Dark"]
    bm_trim = bms["Mat_Limestone_Trim"]

    # Steep 55-deg pitched lead roof over Nave (X in [-55.0, -7.0], Y in [-7.2, +7.2], Z = 34.5 -> 43.5)
    x0, x1 = -55.0, -7.0
    for s in (-1.0, 1.0):
        v0 = bm_lead.verts.new((x0, s * 7.2, Z_ROOF_EAVE))
        v1 = bm_lead.verts.new((x1, s * 7.2, Z_ROOF_EAVE))
        v2 = bm_lead.verts.new((x1, 0.0, Z_ROOF_RIDGE))
        v3 = bm_lead.verts.new((x0, 0.0, Z_ROOF_RIDGE))
        v4 = bm_lead.verts.new((x0, s * 6.85, Z_ROOF_EAVE))
        v5 = bm_lead.verts.new((x1, s * 6.85, Z_ROOF_EAVE))
        v6 = bm_lead.verts.new((x1, 0.0, Z_ROOF_RIDGE - 0.35))
        v7 = bm_lead.verts.new((x0, 0.0, Z_ROOF_RIDGE - 0.35))
        _safe_face(bm_lead, (v0, v1, v2, v3))
        _safe_face(bm_lead, (v4, v7, v6, v5))
        _safe_face(bm_lead, (v0, v4, v5, v1))
    # Decorative lead ridge cresting along Z = 43.5 -> 44.3
    add_box(bm_lead, (-31.0, 0.0, Z_ROOF_RIDGE + 0.18), (48.0, 0.28, 0.42))
    for k in range(32):
        rx = -54.25 + k * 1.5
        add_box(bm_trim, (rx, 0.0, Z_ROOF_RIDGE + 0.55), (0.14, 0.14, 0.52))

    # Nave Oak Pews / Chair Rows (leaving 3.2 m central processional aisle)
    for row in range(28):
        px = -51.5 + row * 1.50
        for s in (-1.0, 1.0):
            py = s * 3.85
            add_box(bm_oak, (px, py, 0.45), (0.48, 4.1, 0.06))
            add_box(bm_oak, (px - 0.20, py, 0.72), (0.06, 4.1, 0.52))
            for ly in (-1.9, 0.0, 1.9):
                add_box(bm_oak, (px, py + ly, 0.22), (0.44, 0.08, 0.44))


def build_nave_and_interior(get_mat, collection):
    bms = {m: bmesh.new() for m in ALLOWED_MATERIALS}
    _build_floor(bms)
    _build_nave_elevation_and_aisles(bms)
    _build_nave_roof_and_pews(bms)

    objs = []
    for mat_name, bm in bms.items():
        if len(bm.verts) == 0:
            bm.free()
            continue
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        mesh = bpy.data.meshes.new(f"ND_Nave_{mat_name}")
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        mat = get_mat(mat_name)
        if mat is not None:
            mesh.materials.append(mat)
        obj = bpy.data.objects.new(f"ND_Nave_{mat_name}", mesh)
        collection.objects.link(obj)
        objs.append(obj)
    return objs
