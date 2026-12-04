"""Redraw Quer's 1900 Belle Epoque agile street-pickpocket outfit in 100% pure quads.

Cropped waist-length olive-moss work jacket (veste courte) with elbow patches & rolled cuffs,
cream cotton inner blouse, short tucked oxblood-burgundy knit muffler, lively knee-length
box-pleated charcoal divided skirt (jupe-culotte courte), worn brown leather hip belt & side pouch.

    python tools/character_pipeline/bake_quer_outfit.py
    python tools/character_pipeline/bake_quer_outfit.py --source .runtime/wardrobe_stage/baseline/quer.glb

Requires NumPy. Preserves the audited 52-bone rig, clips, face, cap, braids, stockings & boots.
"""
from __future__ import annotations

import argparse
from collections import Counter
from copy import deepcopy
from hashlib import sha256
import json
from math import cos, pi, sin
from pathlib import Path
import struct
import zlib

import numpy as np

from repair_opening_clothes import Glb, Outfit
from commercial_cloth_maps import build_commercial_maps_from_albedo

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / ".runtime/wardrobe_quer"
SOURCE = ROOT / ".runtime/wardrobe_stage/baseline/quer.glb"
SOURCE_SHA = "b2d7f5047c7df2203a973c70306bb59026aad563263f5b1ddc94ae829185066e"
COAT = (9041, 13715)
REMOVED = ((0, 1009), (1042, 1618), (3144, 3695), (4077, 4484),
           (4704, 4923), (4988, 5369), (6242, 7152),
           (8076, 8168), (8378, 8953), COAT, (13958, 14151), (14591, 14592))

# Cropped waist-length olive-moss jacket (y = 0.885..1.343m), worn open over cream blouse
# y, half width, front depth, rear depth, z center, front opening angle (radians)
JACKET_ROWS = (
    (.885, .154, .134, .132, -.013, .34),
    (.915, .155, .135, .133, -.013, .34),
    (.955, .157, .136, .134, -.014, .34),
    (1.005, .160, .135, .134, -.016, .35),
    (1.055, .163, .132, .133, -.018, .36),
    (1.105, .164, .127, .131, -.020, .38),
    (1.155, .165, .120, .128, -.022, .40),
    (1.198, .167, .112, .125, -.024, .42),
    (1.238, .170, .100, .120, -.027, .45),
    (1.274, .161, .093, .111, -.025, .50),
    (1.304, .134, .086, .097, -.022, .58),
    (1.328, .095, .075, .082, -.018, .62),
    (1.343, .071, .066, .069, -.015, .64),
)


def smooth(t):
    t = float(np.clip(t, 0, 1))
    return t * t * (3 - 2 * t)


def unit(v):
    return v / np.linalg.norm(v)


def blend(a, b, t):
    return {j: a.get(j, 0) * (1 - t) + b.get(j, 0) * t for j in a.keys() | b.keys()}


class Pattern:
    def __init__(self, rig):
        self.rig = rig
        self.v, self.w, self.faces, self.uv = [], [], [], []
        self.armholes = []

    def bone(self, name):
        return {self.rig.joint[name]: 1.0}

    def pivot(self, name):
        return self.rig.pivots[self.rig.joint[name]]

    def weight(self, x, y, skirt=True):
        bone = self.bone
        if y < .82:
            if not skirt:
                return bone("Hips")
            # Bilateral leg skinning for agile box-pleated jupe-culotte divided skirt
            left = smooth(.5 + x / .155)
            limb = blend(bone("RightUpLeg"), bone("LeftUpLeg"), left)
            knee = blend(bone("RightLeg"), bone("LeftLeg"), left)
            limb = blend(limb, knee, .22 * (1 - smooth((y - .43) / .18)))
            return blend(bone("Hips"), limb, 1 - smooth((y - .60) / .22))
        anchors = ((.82, "Hips"), (.90, "Spine"), (1.03, "Spine1"),
                   (1.185, "Spine2"), (1.343, "Spine2"))
        for (lo, a), (hi, b) in zip(anchors, anchors[1:]):
            if y <= hi:
                w = blend(bone(a), bone(b), smooth((y - lo) / (hi - lo)))
                if y > 1.18 and abs(x) > 0.08:
                    side = "Left" if x > 0 else "Right"
                    sh = 0.16 * smooth((y - 1.18) / 0.12) * smooth((abs(x) - 0.08) / 0.08)
                    w = blend(w, bone(side + "Shoulder"), sh)
                return w
        return bone("Spine2")

    def point(self, p, w):
        self.v.append(np.array(p, dtype=float))
        self.w.append(w)
        return len(self.v) - 1

    def quad(self, ids, uv, chart, mat):
        assert len(ids) == 4, "100% pure quad topology enforced"
        self.faces.append((tuple(ids), chart, mat))
        self.uv.append(tuple(uv))

    def strip(self, a, b, v0, v1, chart, mat, *, closed=False, reverse=False):
        n = len(a) if closed else len(a) - 1
        for i in range(n):
            j = (i + 1) % len(a)
            ij = (a[i], a[j], b[j], b[i])
            uv = ((i/n, v0), ((i+1)/n, v0), ((i+1)/n, v1), (i/n, v1))
            self.quad(ij[::-1] if reverse else ij, uv[::-1] if reverse else uv, chart, mat)

    def turn_under(self, edge, offsets, chart, mat, *, closed=False, reverse=False):
        new = [self.point(self.v[k] + d, self.w[k]) for k, d in zip(edge, offsets)]
        self.strip(edge, new, .04, .36, chart, mat, closed=closed, reverse=reverse)
        return new


def jacket_outline(row, t):
    y, width, front, rear, center, _ = row
    s, c = sin(t), cos(t)
    return np.array((width * s, y, center + (front if c >= 0 else rear) * c))


def front_depth(x, y):
    rows = np.asarray(JACKET_ROWS)
    w, front, center = (np.interp(y, rows[:, 0], rows[:, i]) for i in (1, 2, 4))
    return center + front * np.sqrt(max(.02, 1 - (x / w) ** 2))


def redraw_cropped_jacket(m):
    """Cropped waist-length olive-moss agile jacket with closed armholes & rolled sleeves."""
    n, lo, hi = 40, 5, 9
    left_right = (("Left", 7, 13), ("Right", 27, 33))
    grid = {}
    for r, row in enumerate(JACKET_ROWS):
        opening = row[-1]
        for c in range(n + 1):
            if any(lo < r < hi and a < c < b for _, a, b in left_right):
                continue
            p = jacket_outline(row, opening + (2 * pi - 2 * opening) * c / n)
            grid[r, c] = m.point(p, m.weight(*p[:2], skirt=False))
    for r in range(len(JACKET_ROWS) - 1):
        for c in range(n):
            if any(lo <= r < hi and a <= c < b for _, a, b in left_right):
                continue
            chart = c // 10
            ij = [(r, c), (r, c + 1), (r + 1, c + 1), (r + 1, c)]
            ids = [grid[rr, col] for rr, col in ij]
            uv = [((col - 10 * chart) / 10, (JACKET_ROWS[rr][0] - .885) / .458) for rr, col in ij]
            m.quad(ids, uv, chart, 0)

    for i, (side, a, b) in enumerate(left_right):
        perimeter = ([grid[lo, c] for c in range(a, b)] + [grid[r, b] for r in range(lo, hi)]
                     + [grid[hi, c] for c in range(b, a, -1)] + [grid[r, a] for r in range(hi, lo, -1)])
        m.armholes.append(perimeter)
        redraw_sleeve(m, i, side, perimeter, (b - a, hi - lo, b - a, hi - lo))

    def under(edge, chart, scale, dy=0):
        return m.turn_under(edge, [np.array((-m.v[k][0] * scale, dy, -(m.v[k][2] + .01) * scale))
                                   for k in edge], chart, 1, reverse=True)

    # Clean 4mm hem, neckline & front placket returns
    for i, col in enumerate((0, n)):
        under([grid[r, col] for r in range(5)], 8 + i, .026)
        under([grid[r, col] for r in range(10, len(JACKET_ROWS))], 8 + i, .026)
    under([grid[0, c] for c in range(n + 1)], 10, .026, .005)
    under([grid[len(JACKET_ROWS) - 1, c] for c in range(n + 1)], 11, .032, -.004)

    # Crisp short flat collar / rolled lapel on upper jacket front
    for s, col in ((1, 0), (-1, n)):
        rows = range(4, 11)
        lip, outer = [], []
        for r, width in zip(rows, [.008, .022, .034, .040, .032, .038, .018]):
            k = grid[r, col]
            p = m.v[k]
            lip.append(k)
            q = p + np.array([s * width, .005, .008])
            outer.append(m.point(q, m.weight(q[0], q[1], skirt=False)))
        m.strip(lip, outer, 0, 1, 8 if s > 0 else 9, 1, reverse=s > 0)

    # Angled welt/hip pockets on cropped jacket front
    for s in (-1, 1):
        p_top, p_bot = [], []
        for j in range(5):
            f = j / 4
            x = s * (.090 + .046 * f)
            yt = .948 - .014 * f
            yb = .926 - .014 * f
            zt = front_depth(x, yt) + .005
            zb = front_depth(x, yb) + .007
            p_top.append(m.point((x, yt, zt), m.weight(x, yt, skirt=False)))
            p_bot.append(m.point((x, yb, zb), m.weight(x, yb, skirt=False)))
        m.strip(p_top, p_bot, 0, 1, 14 if s > 0 else 15, 1, reverse=s < 0)

    # 3 practical brass buttons along wearer's right front placket
    for y in (.918, .982, 1.046):
        x = -.064
        z = front_depth(x, y) + .006
        button(m, x, y, z, .0072)


def redraw_sleeve(m, index, side, perimeter, edges):
    """Rolled-up olive jacket sleeve to mid-forearm + slim cream inner blouse sleeve to wrist."""
    sg = 1 if side == "Left" else -1
    arm, elbow, wrist = [m.pivot(side + s) for s in ("Arm", "ForeArm", "Hand")]
    upper, lower = unit(elbow - arm), unit(wrist - elbow)
    A, B = m.bone(side + "Arm"), m.bone(side + "ForeArm")
    for k in perimeter:
        x = abs(m.v[k][0])
        m.w[k] = blend(m.w[k], A, .52 * smooth((x - .120) / .065))
    angles = np.deg2rad(np.concatenate([(45 if sg == 1 else -135) - 90 * i - np.arange(k) * 90 / k
                                       for i, k in enumerate(edges)]))
    # Olive jacket sleeve rolls up at t=1.52..1.66 (mid-forearm), then slim cream blouse sleeve continues to wrist!
    specs = (
        (.30, -.040, .052, .064, .00, 0), (.52, -.039, .049, .059, .00, 0),
        (.74, -.035, .048, .056, .10, 0), (.92, -.032, .047, .054, .29, 0),
        (1.00, -.030, .047, .054, .52, 0), (1.12, -.026, .048, .052, .77, 0),
        (1.32, -.022, .046, .048, .96, 0), (1.46, -.016, .045, .046, 1.0, 0),
        # Thick double-rolled olive cuff
        (1.48, -.015, .053, .054, 1.0, 1), (1.56, -.012, .054, .054, 1.0, 1),
        (1.64, -.009, .051, .051, 1.0, 1), (1.66, -.008, .041, .042, 1.0, 1),
        # Slim cream cotton blouse forearm continuing cleanly to wrist (zero gap!)
        (1.74, -.005, .039, .040, 1.0, 6), (1.92, .001, .038, .039, 1.0, 6),
        (2.08, .005, .037, .038, 1.0, 6),
    )
    previous = perimeter
    for i, (t, dz, width, depth, fore, mat_id) in enumerate(specs):
        center = arm + (elbow - arm) * t if t <= 1 else elbow + (wrist - elbow) * (t - 1)
        center = center + [0, 0, dz]
        axis = upper if t < 1 else unit(upper + lower) if t == 1 else lower
        cross = unit(np.cross(axis, [0, 0, 1]))
        back = unit(np.cross(cross, axis))
        row = []
        for k, a in enumerate(angles):
            notch = .997 if k in (edges[0] // 2, sum(edges) // 2 + edges[2] // 2) else 1.
            p = center + notch * (width * cos(a) * cross + depth * sin(a) * back)
            if i == 0:
                p = p * .88 + m.v[perimeter[k]] * .12
            row.append(m.point(p, blend(A, B, fore)))
        seam = edges[0] // 2
        last = len(row)
        chart_base = 25 if mat_id == 6 else (4 + index * 2)
        for panel, (a, b) in enumerate(((seam, seam + last // 2), (seam + last // 2, seam + last))):
            idx = [k % last for k in range(a, b + 1)]
            ch = chart_base if mat_id == 6 else (chart_base + panel)
            m.strip([previous[k] for k in idx], [row[k] for k in idx], i / len(specs),
                    (i + 1) / len(specs), ch, mat_id, reverse=False)
        previous = row
    m.turn_under(row, [.11 * (center - m.v[k]) - .003 * axis for k in row], 25, 6, closed=True)


def redraw_blouse(m):
    """Breathable cream cotton inner blouse visible through open cropped jacket."""
    rows = ((.860, .134, .118, .112), (.940, .138, .122, .116),
            (1.030, .142, .123, .118), (1.120, .144, .118, .118),
            (1.200, .144, .106, .114), (1.270, .128, .092, .102),
            (1.325, .078, .072, .072))
    n = 28
    prev = None
    for i, (y, w, f, b) in enumerate(rows):
        ring = []
        for j in range(n):
            t = 2 * pi * j / n
            x = w * sin(t)
            z = -.016 + (f if cos(t) >= 0 else b) * cos(t)
            ring.append(m.point((x, y, z), m.weight(x, y, skirt=False)))
        if prev:
            m.strip(prev, ring, (i - 1) / (len(rows) - 1), i / (len(rows) - 1), 25, 6, closed=True, reverse=True)
        prev = ring


def redraw_culotte_skirt(m):
    """Lively 1900 knee-length box-pleated dark charcoal divided skirt (jupe-culotte courte)."""
    # Flared agile A-line from nipped waist (y=0.880) to nimble knee hem (y=0.455) with front & back split vents
    patterns = (
        (.455, .248, .186, .182),
        (.470, .246, .184, .180),
        (.535, .230, .172, .169),
        (.610, .208, .157, .155),
        (.690, .185, .142, .141),
        (.770, .162, .130, .129),
        (.835, .146, .124, .122),
        (.880, .140, .122, .120),
    )
    n = 40
    grid = {}
    front_split, back_split = {}, {}
    for r, (y, w, f, b) in enumerate(patterns):
        flare = 1.0 - smooth((y - .46) / .38)
        for c in range(n):
            t = 2 * pi * c / n
            # Crisp 1900 box pleats deepening smoothly toward the knee hem
            pleat = .013 * flare * cos(10 * t) + .004 * flare * cos(20 * t)
            x = (w + pleat) * sin(t)
            z = -.011 + ((f if cos(t) >= 0 else b) + pleat) * cos(t)
            yy = y - .007 * flare * max(-cos(t), 0)
            wt = m.weight(x, yy, skirt=True)
            if c == 0 and r < 5:
                gap = .008 * (1 - r / 5)
                grid[r, c] = m.point((x + gap, yy, z), m.weight(.04, yy, skirt=True))
                front_split[r] = m.point((x - gap, yy, z - .004), m.weight(-.04, yy, skirt=True))
            elif c == n // 2 and r < 5:
                gap = .009 * (1 - r / 5)
                grid[r, c] = m.point((x + gap, yy, z), m.weight(.04, yy, skirt=True))
                back_split[r] = m.point((x - gap, yy, z + .004), m.weight(-.04, yy, skirt=True))
            else:
                grid[r, c] = m.point((x, yy, z), wt)

    for r in range(len(patterns) - 1):
        for c in range(n):
            cn = (c + 1) % n
            def pt(rr, cc, col_idx):
                if cc == 0 and col_idx == n - 1 and rr in front_split:
                    return front_split[rr]
                if cc == n // 2 and col_idx >= n // 2 and rr in back_split:
                    return back_split[rr]
                return grid[rr, cc]
            ids = (pt(r, c, c), pt(r, cn, c), pt(r + 1, cn, c), pt(r + 1, c, c))
            chart = 17 if c < n // 2 else 18
            u0 = (c % (n // 2)) / (n // 2)
            u1 = u0 + 1 / (n // 2)
            v0, v1 = r / (len(patterns) - 1), (r + 1) / (len(patterns) - 1)
            m.quad(ids, ((u0, v0), (u1, v0), (u1, v1), (u0, v1)), chart, 3)

    # Clean hem turn-under (two halves for front/back split)
    for cols in (list(range(0, n // 2 + 1)), list(range(n // 2, n)) + [0]):
        edge = []
        for idx_k, c in enumerate(cols):
            if idx_k == 0 and c == n // 2:
                edge.append(back_split[0])
            elif idx_k == len(cols) - 1 and c == 0:
                edge.append(front_split[0])
            else:
                edge.append(grid[0, c])
        m.turn_under(edge, [-.024 * m.v[k] + np.array([0, .014, 0]) for k in edge], 19, 3, closed=False, reverse=True)


def redraw_belt_and_pouch(m):
    """Slim worn brown leather hip belt + brass buckle + compact left-hip pickpocket pouch."""
    n = 32
    belt_rows = []
    for y, w, f, b in ((.842, .148, .129, .127), (.850, .151, .132, .130),
                       (.872, .149, .131, .129), (.880, .145, .128, .126)):
        ring = []
        for j in range(n):
            t = 2 * pi * j / n
            x = w * sin(t)
            z = -.012 + (f if cos(t) >= 0 else b) * cos(t)
            ring.append(m.point((x, y, z), m.weight(x, y, skirt=False)))
        belt_rows.append(ring)
    for r in range(len(belt_rows) - 1):
        m.strip(belt_rows[r], belt_rows[r + 1], r / 3, (r + 1) / 3, 26, 7, closed=True, reverse=True)

    # Compact brass buckle at front center
    bk_out = [(-.024, .843), (.024, .843), (.024, .879), (-.024, .879)]
    bk_in = [(-.017, .849), (.017, .849), (.017, .873), (-.017, .873)]
    ro = [m.point((x, y, .125), m.weight(x, y, skirt=False)) for x, y in bk_out]
    ri = [m.point((x, y, .127), m.weight(x, y, skirt=False)) for x, y in bk_in]
    m.strip(ro, ri, 0, 1, 16, 2, closed=True, reverse=False)

    # Compact left-hip pickpocket pouch clipped at x = +0.155, y = 0.74..0.85
    p_rows = []
    for y, hw, zc, bulge in ((.742, .036, .030, .010), (.765, .044, .032, .018),
                             (.815, .044, .034, .016), (.846, .040, .032, .010)):
        row = []
        for j in range(6):
            f = j / 5
            z = zc + (f - .5) * 2 * hw
            x = .154 + bulge * sin(pi * f) + .006
            row.append(m.point((x, y, z), m.weight(x, y, skirt=False)))
        p_rows.append(row)
    for r in range(len(p_rows) - 1):
        m.strip(p_rows[r], p_rows[r + 1], r / 3, (r + 1) / 3, 27, 7, reverse=False)


def button(m, x, y, z, r):
    # 100% pure quad 3x3 circularized brass button
    w_b = m.weight(x, y, skirt=False)
    gb, uvb = {}, {}
    for gy in range(4):
        for gx in range(4):
            u_s, v_s = (gx - 1.5) / 1.5, (gy - 1.5) / 1.5
            cx = u_s * float(np.sqrt(max(0.0, 1.0 - 0.5 * v_s * v_s)))
            cy = v_s * float(np.sqrt(max(0.0, 1.0 - 0.5 * u_s * u_s)))
            dz = 0.0024 * (1.0 - 0.85 * (cx * cx + cy * cy))
            gb[gy, gx] = m.point((x + r * cx, y + r * cy, z + dz), w_b)
            uvb[gy, gx] = (0.5 + 0.42 * cx, 0.5 + 0.42 * cy)
    for gy in range(3):
        for gx in range(3):
            m.quad((gb[gy, gx], gb[gy, gx + 1], gb[gy + 1, gx + 1], gb[gy + 1, gx]),
                   (uvb[gy, gx], uvb[gy, gx + 1], uvb[gy + 1, gx + 1], uvb[gy + 1, gx]), 16, 2)


def redraw_scarf(m):
    """Short, nimble tucked oxblood-burgundy coarse-knit muffler (cache-nez)."""
    n = 44
    prev = None
    for i, (y, w, f, b, tilt) in enumerate(((1.253, .106, .110, .095, .031),
                                            (1.261, .117, .125, .106, .038),
                                            (1.275, .113, .116, .113, .032),
                                            (1.282, .106, .108, .106, .027),
                                            (1.296, .114, .122, .118, .023),
                                            (1.315, .106, .113, .112, .018),
                                            (1.326, .091, .098, .096, .015),
                                            (1.336, .083, .087, .086, .010))):
        ring = []
        for j in range(n):
            t = 2 * pi * j / n
            fold = .0034 * sin(t * 2 - i * .45) + .0018 * sin(t * 5 + i * .62)
            x = (w + fold) * sin(t) + .005 * sin(i * .6)
            z = -.004 + ((f if cos(t) > 0 else b) + fold) * cos(t)
            yy = y - tilt * cos(t) + .009 * sin(t + i * .22)
            wgt = blend(m.bone("Spine2"), m.bone("Neck"), (.12 + .57 * i / 7) * (.9 - .1 * cos(t)))
            ring.append(m.point((x, yy, z), wgt))
        if prev:
            m.strip(prev, ring, (i - 1) / 7, i / 7, 20, 4, closed=True, reverse=True)
        else:
            m.turn_under(ring, [np.array([-.045 * m.v[k][0], .005, -.045 * m.v[k][2]]) for k in ring], 21, 4, closed=True)
        prev = ring
    m.turn_under(ring, [np.array([-.06 * m.v[k][0], -.003, -.06 * m.v[k][2]]) for k in ring], 21, 4, closed=True, reverse=True)
    # Brisk, tucked short scarf tail (ends cleanly above waist belt at y=1.05m so it never snags!)
    scarf_tail(m, [(1.249, -.018, .112, .062), (1.215, -.020, .128, .064),
                   (1.168, -.019, .136, .062), (1.115, -.016, .138, .060),
                   (1.062, -.014, .136, .058)], 22, True)


def scarf_tail(m, specs, chart, long):
    prev = None
    for i, (y, c, z, w) in enumerate(specs):
        row = []
        for j in range(9):
            u = j / 8
            x = c + w * (u - .5)
            zz = z + .004 * cos(3 * pi * u + i * .13) + .002 * cos(7 * pi * u - i * .52)
            yy = y + .006 * (u - .5)
            wgt = m.weight(x, yy, skirt=False)
            if i < 2:
                wgt = blend(wgt, m.bone("Neck"), .37 if i == 0 else .17)
            row.append(m.point((x, yy, zz), wgt))
        if prev:
            m.strip(prev, row, (i - 1) / (len(specs) - 1), i / (len(specs) - 1), chart, 4, reverse=True)
        prev = row
    for j, k in enumerate(row):
        p = m.v[k]
        length = .028 * (.88 + .15 * sin(j * 2.1))
        a = [m.point(p + [d, 0, -.0004], m.w[k]) for d in (-.00175, .00175)]
        middle = [m.point(p + [d, -length * .56, .0016 + .0013 * cos(j)], m.w[k]) for d in (-.0015, .0015)]
        b = [m.point(p + [d, -length, .001 + .0015 * sin(j)], m.w[k]) for d in (-.00085, .00085)]
        m.strip(a, middle, 0, .61, 24, 5, reverse=True)
        m.strip(middle, b, .61, 1, 24, 5, reverse=True)


# 8 materials aligned with finalized Banana concept sheet
MATERIALS = (
    ("Wardrobe_Quer_OliveGabardine", .92),
    ("Wardrobe_Quer_OliveFacings", .94),
    ("Wardrobe_Quer_BurnishedHorn", .52),   # Brass buttons & belt buckle
    ("Wardrobe_Quer_CharcoalSlip", .88),    # Agile dark charcoal box-pleated jupe-culotte
    ("Wardrobe_Quer_OxbloodWool", .96),     # Oxblood knit muffler
    ("Wardrobe_Quer_WovenFringe", .98),     # Muffler fringe
    ("Wardrobe_Quer_CreamBlouse", .90),     # Cream cotton blouse & inner forearm sleeves
    ("Wardrobe_Quer_LeatherBelt", .72),     # Worn brown leather hip belt & pickpocket pouch
)
# 6x6 atlas = 36 tiles
CHART_MATERIAL = (
    0, 0, 0, 0, 0, 0,
    0, 0, 1, 1, 1, 1,
    1, 1, 1, 1, 2, 3,
    3, 3, 4, 4, 4, 4,
    5, 6, 7, 7, 0, 0,
    0, 0, 0, 0, 0, 0,
)
COLORS = np.array([
    [110, 112, 76],   # 0: Olive-moss coarse wool jacket
    [94, 96, 65],     # 1: Olive-moss facings / rolled cuffs / pockets
    [164, 134, 72],   # 2: Aged brass buttons & buckle
    [58, 60, 58],     # 3: Dark charcoal box-pleated jupe-culotte
    [116, 46, 48],    # 4: Oxblood-burgundy coarse-knit muffler
    [128, 72, 64],    # 5: Fringe
    [222, 214, 194],  # 6: Cream cotton blouse
    [104, 74, 54],    # 7: Worn brown leather belt & pouch
])


def atlas():
    size = 1080
    y, x = np.indices((size, size))
    tile = size // 6
    chart = ((y // tile) * 6 + (x // tile))
    u = (x % tile) / tile
    v = (y % tile) / tile
    tint_id = np.asarray(CHART_MATERIAL)[chart]
    amplitude = np.take([1.2, 1.2, .35, .85, 1.6, 1.2, .65, .9], tint_id)
    grain = (np.cos((x + 2 * y) * 1.43) + .52 * np.cos((x - y) * 2.13)) * amplitude
    wash = 1.15 * np.sin(7 * u + 3 * v) + .54 * np.cos(17 * v - u) + .35 * (chart % 4 - 1.5)
    sel = np.isin(chart, [0, 1, 2, 3, 4, 5, 6, 7, 17, 18, 22])
    edge = np.minimum(abs(u - .085), abs(u - .915))
    seam = 7.5 * np.exp(-((edge / .012) ** 2)) * sel
    # Subtle darker elbow patch painted onto upper sleeve charts (4, 5, 6, 7) around v=0.35..0.52
    elbow_patch = np.isin(chart, [4, 5, 6, 7]) & (v > 0.36) & (v < 0.50) & (u > 0.25) & (u < 0.75)
    patch_dark = elbow_patch.astype(float) * 14.0
    wrapped = (chart == 20) * (7.0 * np.exp(-((v - .449) / .029) ** 2) + 5.0 * np.exp(-((v - .676) / .027) ** 2))
    albedo = np.clip(COLORS[tint_id] + (grain + wash - seam - wrapped - patch_dark)[:, :, None], 0, 255)
    # Heightfield: coarse wool weave + ribbed knit scarf + box-pleat valleys on jupe-culotte + elbow patch seam
    pleat_wave = np.isin(chart, [17, 18]) * np.cos(u * 20.0 * pi)
    knit_rib = np.isin(chart, [20, 21, 22, 23]) * np.sin(u * 38.0 * pi)
    height = 0.28 * grain - 0.14 * seam + 0.95 * pleat_wave + 0.70 * knit_rib + 0.45 * elbow_patch.astype(float)
    # Baked Contact AO: deep pleat valleys + scarf folds + seam recess + waist hem grounding
    ao = np.clip(1.0 - 0.03 * seam - 0.025 * wrapped - 0.18 * np.maximum(0.0, -pleat_wave) - 0.10 * np.isin(chart, [17, 18]) * (1.0 - v), 0.58, 1.0)
    # Roughness & Metallic: wool/cotton matte (0.92), leather belt/pouch (0.58), aged brass buttons/buckle (r=0.34, m=0.86)
    rough = np.take([0.93, 0.94, 0.34, 0.89, 0.96, 0.98, 0.90, 0.58], tint_id)
    metal = np.take([0.0, 0.0, 0.86, 0.0, 0.0, 0.0, 0.0, 0.0], tint_id)
    return build_commercial_maps_from_albedo(albedo, height, ao, rough, metal, normal_strength=2.3)


def scarf_wrap(o):
    tris = o.triangles
    _, inverse = np.unique(o.rest.round(5), axis=0, return_inverse=True)
    incident = {}
    possible = np.arange(22500, 24637)
    for i in possible:
        for k in inverse[tris[i]]:
            incident.setdefault(k, []).append(i)
    todo = [22500]
    seen = set(todo)
    while todo:
        for k in inverse[tris[todo.pop()]]:
            for i in incident[k]:
                if i not in seen:
                    todo.append(i)
                    seen.add(i)
    if len(seen) != 1256:
        raise ValueError(f"Unexpected scarf component: {len(seen)} triangles")
    return sorted(seen)


def arrays(m):
    points = np.asarray(m.v)
    triangles, tri_uv, chart_ids, mats = [], [], [], []
    for (face, chart, mat), uv in zip(m.faces, m.uv):
        if not all(0 <= p <= 1 for pair in uv for p in pair):
            raise ValueError("UV chart bounds violated")
        for ia in ((0, 1, 2), (0, 2, 3)):
            triangles.append([face[j] for j in ia])
            tri_uv.append([uv[j] for j in ia])
            chart_ids.append(chart)
            mats.append(mat)
    t = np.asarray(triangles)
    tri_uv = np.asarray(tri_uv)
    d1, d2 = tri_uv[:, 1] - tri_uv[:, 0], tri_uv[:, 2] - tri_uv[:, 0]
    uv_area = np.abs(d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]) * .5
    if uv_area.min() < 1e-8:
        raise ValueError("Collapsed UV triangle")
    edges = {}
    def edge(a, b): return tuple(sorted((a, b)))
    for i, tri in enumerate(t):
        for a, b in zip(tri, np.roll(tri, -1)):
            edges.setdefault(edge(a, b), []).append((i, a < b))
    for ring in m.armholes:
        if any(len(edges[edge(a, b)]) != 2 for a, b in zip(ring, ring[1:] + ring[:1])):
            raise ValueError("Armhole must be welded all the way around")
    if any(len(i) > 2 for i in edges.values()):
        raise ValueError("Non-manifold seam")

    adj = {}
    for i in edges.values():
        if len(i) == 2:
            (a, x), (b, y) = i
            adj.setdefault(a, []).append((b, x == y))
            adj.setdefault(b, []).append((a, x == y))
    winding = {}
    for i in range(len(t)):
        if i in winding: continue
        winding[i] = False
        stack = [i]
        component = []
        while stack:
            j = stack.pop()
            component.append(j)
            for k, flip in adj.get(j, []):
                bit = winding[j] ^ flip
                if k not in winding:
                    winding[k] = bit
                    stack.append(k)
                elif bit != winding[k]:
                    raise ValueError("Mismatched pattern winding")
        sl = np.asarray(component)
        p = points[t[sl]]
        n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        mids = p.mean(axis=1)
        if chart_ids[i] in (0, 17, 18, 20, 25, 26):
            n[:, 1] = 0; mids[:, 1] = 0; mids[:, 2] += .012
            score = (n * mids).sum(axis=1)
        elif chart_ids[i] == 27:
            score = n[:, 0]  # left-hip pouch faces +X
        else:
            score = n[:, 2]
        if (score * np.array([-1 if winding[j] else 1 for j in component])).sum() < 0:
            for j in component: winding[j] = not winding[j]
    flipped = np.array([i for i in range(len(t)) if winding[i]], dtype=int)
    t[flipped] = t[flipped][:, [0, 2, 1]]
    tri_uv[flipped] = tri_uv[flipped][:, [0, 2, 1]]
    p = points[t]
    cross = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    area = np.linalg.norm(cross, axis=1)
    if np.min(area) < 1e-11:
        raise ValueError(f"Collapsed pattern triangle: {area.argmin()}")
    normals = np.zeros_like(points)
    for j in range(3): np.add.at(normals, t[:, j], cross)
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-10)
    joints, weights = [], []
    for w in m.w:
        ordered = sorted(((v, k) for k, v in w.items() if v > 1e-7), reverse=True)[:4]
        den = sum(v for v, _ in ordered)
        joints.append([k for _, k in ordered] + [0] * (4 - len(ordered)))
        weights.append([v / den for v, _ in ordered] + [0.] * (4 - len(ordered)))
    weight = np.asarray(weights, np.float32)
    mapped, sources, tex = {}, [], []
    idx = np.zeros_like(t, np.uint32)
    for i, tri in enumerate(t):
        chart = chart_ids[i]
        for j, k in enumerate(tri):
            u, v = tri_uv[i, j]
            key = (k, chart, round(u, 7), round(v, 7))
            if key not in mapped:
                mapped[key] = len(sources)
                sources.append(k)
                tex.append(((chart % 6 + .065 + .87 * u) / 6, (chart // 6 + .065 + .87 * (1 - v)) / 6))
            idx[i, j] = mapped[key]
    mats = np.asarray(mats, np.uint8)
    support = np.asarray(joints, np.uint16)
    report = dict(sewn_vertices=len(points), quads=len(m.faces), authored_tris=0,
                  triangles=len(t), uv_vertices=len(sources), finite=bool(np.isfinite(points).all()),
                  welded_armhole_edges=sum(map(len, m.armholes)), non_manifold_edges=0,
                  positive_weights=int((weight > 0).sum(1).max()),
                  triangles_per_material={MATERIALS[k][0]: v for k, v in Counter(map(int, mats)).items()})
    attributes = {"POSITION": points[sources].astype("f"), "NORMAL": normals[sources].astype("f"),
                  "TEXCOORD_0": np.asarray(tex, np.float32), "JOINTS_0": support[sources], "WEIGHTS_0": weight[sources]}
    return attributes, idx, mats, report, dict(positions=points, triangles=t, material=mats, chart=chart_ids,
                                               uv=tex, uv_triangles=idx, joints=support, weights=weight)


def pack(g, kept, attributes, faces, materials):
    doc = deepcopy(g.j)
    blob = bytearray(g.bin)
    def payload(data, target=None):
        blob.extend(b"\0" * (-len(blob) % 4))
        view = dict(buffer=0, byteOffset=len(blob), byteLength=len(data))
        if target: view["target"] = target
        i = len(doc["bufferViews"]); doc["bufferViews"].append(view)
        blob.extend(data)
        return i
    def accessor(a, target):
        width = a.shape[1] if a.ndim == 2 else 1
        entry = dict(bufferView=payload(a.tobytes(), target),
                     componentType={"float32": 5126, "uint16": 5123, "uint32": 5125}[a.dtype.name],
                     count=len(a), type=[None, "SCALAR", "VEC2", "VEC3", "VEC4"][width])
        if a is attributes["POSITION"]: entry.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        n = len(doc["accessors"]); doc["accessors"].append(entry)
        return n
    primitive = doc["meshes"][0]["primitives"]
    primitive[0]["indices"] = accessor(kept.astype("<u4").ravel(), 34963)
    attrs = {k: accessor(a, 34962) for k, a in attributes.items()}
    albedo_png, normal_png, orm_png = atlas()
    tex_ids = []
    for nm, blob_p in (("Wardrobe_Quer_Atlas", albedo_png), ("Wardrobe_Quer_Normal", normal_png), ("Wardrobe_Quer_ORM", orm_png)):
        im_i = len(doc["images"]); tx_i = len(doc["textures"])
        doc["images"].append(dict(name=nm, bufferView=payload(blob_p), mimeType="image/png"))
        doc["textures"].append(dict(source=im_i))
        tex_ids.append(tx_i)
    for k, (name, rough) in enumerate(MATERIALS):
        mat = len(doc["materials"])
        doc["materials"].append(dict(
            name=name, doubleSided=True,
            pbrMetallicRoughness=dict(baseColorTexture=dict(index=tex_ids[0]), metallicRoughnessTexture=dict(index=tex_ids[2]), metallicFactor=1.0, roughnessFactor=1.0),
            normalTexture=dict(index=tex_ids[1], scale=0.75),
            occlusionTexture=dict(index=tex_ids[2], strength=0.85),
        ))
        primitive.append(dict(attributes=attrs, indices=accessor(faces[materials == k].ravel(), 34963), material=mat))
    blob.extend(b"\0" * (-len(blob) % 4)); doc["buffers"][0]["byteLength"] = len(blob)
    j = json.dumps(doc, separators=(",", ":"), ensure_ascii=True).encode(); j += b" " * (-len(j) % 4)
    return (struct.pack("<4sIIII", b"glTF", 2, 28 + len(j) + len(blob), len(j), 0x4e4f534a) + j
            + struct.pack("<II", len(blob), 0x004e4942) + blob)


def bake(output, source=SOURCE):
    output = output.resolve()
    source = source.resolve()
    if output == source:
        raise ValueError("Candidate path must differ from read-only baseline")
    if output.parent != OUT.resolve() or output.suffix.lower() != ".glb":
        raise ValueError("Write candidate .glb directly in .runtime/wardrobe_quer/")
    if sha256(source.read_bytes()).hexdigest() != SOURCE_SHA:
        raise ValueError(f"Quer baseline mismatch: {source}")
    g = Glb(source)
    o = Outfit(g, COAT)
    pattern = Pattern(o)
    redraw_cropped_jacket(pattern)
    redraw_blouse(pattern)
    redraw_culotte_skirt(pattern)
    redraw_belt_and_pouch(pattern)
    redraw_scarf(pattern)
    attr, faces, mats, report, npz = arrays(pattern)
    removed = np.unique([i for lo, hi in REMOVED for i in range(lo, hi)] + scarf_wrap(o))
    keep = np.delete(o.triangles, removed, axis=0)
    report.update(source_sha=SOURCE_SHA, original_faces_removed=len(removed), original_faces_kept=len(keep),
                  original_animations=[a["name"] for a in g.j["animations"]], original_joint_count=len(o.joint))
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(pack(g, keep, attr, faces, mats))
    npz.update(quads=np.asarray([x[0] for x in pattern.faces]), removed=removed)
    np.savez(output.with_suffix('.npz'), **npz)
    output.with_suffix('.json').write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    candidate = Glb(output)
    for k in ("nodes", "skins", "animations", "scenes"):
        if candidate.j[k] != g.j[k]: raise ValueError(f"Original {k} changed")
    if candidate.bin[:len(g.bin)] != g.bin: raise ValueError("Original channel data changed")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=SOURCE)
    parser.add_argument("--output", type=Path, default=OUT / "quer_wardrobe.glb")
    args = parser.parse_args()
    bake(args.output, args.source)
