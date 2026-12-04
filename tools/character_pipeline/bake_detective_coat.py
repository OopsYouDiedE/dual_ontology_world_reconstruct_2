"""Parametric cut-and-sew prototype, built over the game's actual detective rig."""

import argparse
from collections import defaultdict
import copy
from hashlib import sha256
import json
import math
from pathlib import Path
import struct
import zlib

import numpy as np

from compare_meshes import Glb
from repair_opening_clothes import Outfit
from commercial_cloth_maps import build_commercial_maps_from_albedo

SOURCE_SHA = "b6de5721b7493d7f3afffbb2e44fe4b1d239972e4219c1ecfb0751496922c52a"
COAT = (5566, 10562)
CHART_NAMES = (
    "front_l",
    "back_l",
    "back_r",
    "front_r",
    "undersleeve_l",
    "upper_sleeve_l",
    "undersleeve_r",
    "upper_sleeve_r",
    "lapel_l",
    "lapel_r",
    "pocket_l",
    "pocket_r",
    "cuff_l",
    "cuff_r",
    "binding",
    "buttons",
)

# Old coat, coat buttons, orphan waist trim (opposite the bag), chest welt.
REMOVED = (COAT, (11870, 12079), (18567, 18669), (19366, 19407))


def bake(src, dest, mesh_report=None, pattern_obj=None):
    outputs = [p.resolve() for p in (dest, mesh_report, pattern_obj) if p is not None]
    if src.resolve() in outputs or len(set(outputs)) != len(outputs):
        raise ValueError("Use separate outputs; the original GLB is read-only.")
    if sha256(src.read_bytes()).hexdigest() != SOURCE_SHA:
        raise ValueError(
            "The audited source GLB changed; review the component ranges before baking."
        )
    g = Glb(src)
    o = Outfit(g, COAT)
    piv = o.pivots
    bn = o.joint
    verts = []
    wp = []
    quads = []
    materials = []
    charts = []
    uv_corners = {}
    armholes = []

    def V(p, w):
        i = len(verts)
        verts.append(np.array(p))
        wp.append(w)
        return i

    def F(ids, m=0, chart=14):
        quads.append(tuple(ids))
        materials.append(m)
        charts.append(chart)

    def blend(a, b, t):
        return {j: a.get(j, 0) * (1 - t) + b.get(j, 0) * t for j in a.keys() | b.keys()}

    def one(n):
        return {bn[n]: 1.0}

    def bodyw(x, y):
        # The front panel follows the nearer thigh instead of bridging both legs.
        # Near the waist, hand back influence to the pelvis over several rows.
        thighs = blend(
            one("RightUpLeg"), one("LeftUpLeg"), float(np.clip(0.5 + x / 0.075, 0, 1))
        )
        knees = blend(
            one("RightLeg"), one("LeftLeg"), float(np.clip(0.5 + x / 0.075, 0, 1))
        )
        skirt = blend(thighs, knees, float(np.interp(y, [0.50, 0.61], [0.09, 0])))
        anchors = [
            (0.53, skirt),
            (0.72, skirt),
            (0.84, blend(skirt, one("Hips"), 0.25)),
            (0.95, blend(skirt, one("Hips"), 0.9)),
            (1.04, one("Hips")),
            (1.14, one("Spine")),
            (1.27, one("Spine1")),
            (1.37, one("Spine2")),
        ]
        for (low, first), (high, second) in zip(anchors, anchors[1:]):
            if y <= high:
                return blend(
                    first, second, float(np.clip((y - low) / (high - low), 0, 1))
                )
        return anchors[-1][1]

    N = 40
    # height, half-width, front depth, rear depth, depth center, opening angle in degrees
    # 1900 Belle Epoque Chesterfield / Pardessus silhouette:
    # structured chest/shoulders, tailored waist suppression (y=1.04-1.12), gentle A-line knee sweep.
    rows = [
        (0.505, 0.224, 0.204, 0.176, 0.014, 13),
        (0.61, 0.214, 0.198, 0.171, 0.014, 12),
        (0.72, 0.199, 0.183, 0.159, 0.012, 11),
        (0.84, 0.178, 0.155, 0.133, 0.024, 10),
        (0.95, 0.165, 0.142, 0.107, 0.033, 14),
        (1.04, 0.148, 0.142, 0.111, 0.036, 16),
        (1.12, 0.154, 0.139, 0.113, 0.031, 18),
        (1.195, 0.166, 0.146, 0.120, 0.025, 21),
        (1.251, 0.176, 0.147, 0.125, 0.019, 24),
        (1.315, 0.188, 0.142, 0.130, 0.015, 27),
        (1.374, 0.194, 0.131, 0.119, 0.015, 30),
        (1.434, 0.185, 0.105, 0.099, 0.010, 35),
        (1.47, 0.126, 0.083, 0.083, 0.006, 33),
        (1.505, 0.085, 0.056, 0.068, 0.004, 32),
    ]
    lo, hi = 8, 11
    holes = [(7, 13, "Left"), (27, 33, "Right")]
    grid = {}
    vent = {}
    for r, (y, a, front, rear, zc, gap) in enumerate(rows):
        for c in range(N + 1):
            t = math.radians(gap) + (2 * math.pi - 2 * math.radians(gap)) * c / N
            z = math.cos(t)
            x = math.sin(t) * a
            y1 = y
            if r in (10, 11, 12):
                y1 += 0.018 * abs(math.cos(t))
            if r <= 3:
                # Slightly dipped rear hem, controlled by the rear skirt panels.
                y1 -= 0.013 * (1 - r / 4) * max(-z, 0)
            # Local seat and back-waist ease over the actual trousers and waistcoat.
            back_ease = np.interp(
                y,
                [0.515, 0.72, 0.84, 0.95, 1.04, 1.12, 1.2],
                [0, 0.002, 0.012, 0.029, 0.024, 0.012, 0],
            )
            front_ease = np.interp(
                y,
                [0.515, 0.72, 0.84, 0.95, 1.04, 1.15],
                [0.005, 0.020, 0.029, 0.019, 0.013, 0],
            )
            p = (
                x,
                y1,
                zc
                + front_ease * max(z, 0) ** 2
                + (front if z > 0 else rear) * z
                - back_ease * max(-z, 0) ** 1.4,
            )
            if c == N // 2 and r < 4:
                split = 0.010 * (1 - r / 4)
                grid[r, c] = V((x + split, y1, p[2]), bodyw(x + split, y1))
                vent[r] = V((x - split, y1, p[2] + 0.006), bodyw(x - split, y1))
            else:
                grid[r, c] = V(p, bodyw(x, y1))

    def torso_uv(chart, c, k):
        first = (0, 10, 20, 30)[chart]
        uv_corners[chart, k] = ((c - first) / 10, (verts[k][1] - 0.49) / 1.05)

    for r in range(len(rows) - 1):
        for c in range(N):
            if any(lo <= r < hi and a <= c < b for a, b, _ in holes):
                continue
            chart = c // 10

            def point(y, col):
                return (
                    vent.get(y, grid[y, col])
                    if c == N // 2 and col == c
                    else grid[y, col]
                )

            cell = ((r, c), (r + 1, c), (r + 1, c + 1), (r, c + 1))
            face = [point(y, col) for y, col in cell]
            for (y, col), k in zip(cell, face):
                torso_uv(chart, col, k)
            F(face, chart=chart)

    def unit(x):
        return x / np.linalg.norm(x)

    for a, b, side in holes:
        # Existing bodice hole bounds are re-used by the sleeve cap. There are no coincident
        # unwelded pieces at the armhole; each seam edge has exactly two adjacent panels.
        boundary = (
            [grid[lo, c] for c in range(a, b)]
            + [grid[r, b] for r in range(lo, hi)]
            + [grid[hi, c] for c in range(b, a, -1)]
            + [grid[r, a] for r in range(hi, lo, -1)]
        )
        # Round the four corners of the drafted armhole before blending into the
        # sleeve cap. The adjacent bodice faces move with those same vertices.
        contour = np.asarray([verts[k] for k in boundary])
        for i in (0, b - a, b - a + hi - lo, 2 * (b - a) + hi - lo):
            k = boundary[i]
            midpoint = 0.5 * (contour[i - 1] + contour[(i + 1) % len(boundary)])
            verts[k] = 0.46 * midpoint + 0.54 * contour[i]
            wp[k] = bodyw(*verts[k][:2])

        arm, elbow, wrist = [piv[bn[side + s]] for s in ("Arm", "ForeArm", "Hand")]
        v0 = unit(elbow - arm)
        v1 = unit(wrist - elbow)
        # Walk the corresponding sewing perimeter through the underarm, rear, top and front.
        pp = np.array([verts[k] for k in boundary])
        sg = 1 if side == "Left" else -1
        a0 = 45 if sg == 1 else -135
        angles = np.deg2rad(
            np.concatenate(
                [
                    a0 - 90 * i - np.arange(n) * 90 / n
                    for i, n in enumerate([b - a, hi - lo, b - a, hi - lo])
                ]
            )
        )
        # Reserve two longitudinal seams for upper and under-sleeve. Each seam
        # uses the same original sewing vertices and rolls slightly into the cloth.
        seam_slots = (2, 8) if sg == 1 else (11, 17)
        chart_base = 4 if sg == 1 else 6

        def add_sleeve_strip(previous, following, low, high):
            size = len(previous)
            first, second = seam_slots
            for chart, begin, end in [
                (chart_base, first, second),
                (chart_base + 1, second, first + size),
            ]:
                for k in range(begin, end + 1):
                    u = (k - begin) / (end - begin)
                    uv_corners[chart, previous[k % size]] = (u, low)
                    uv_corners[chart, following[k % size]] = (u, high)
                for k in range(begin, end):
                    i, j = k % size, (k + 1) % size
                    F(
                        [previous[i], previous[j], following[j], following[i]],
                        chart=chart,
                    )

        for k in boundary:
            x, y, z = verts[k]
            lateral = np.clip((abs(x) - 0.126) / 0.05, 0, 1)
            wp[k] = blend(wp[k], one(side + "Arm"), float(0.26 * lateral))
        armholes.append(boundary)
        last = boundary
        # Vincent (1903) two-piece tailored coat sleeve: sleeker upper tube, forward elbow pitch, crisp turn-back cuff
        specs = [
            (
                arm + (elbow - arm) * 0.42 + np.array([sg * 0.011, 0, 0.002]),
                v0,
                0.054,
                0.070,
                0,
            ),
            (arm + (elbow - arm) * 0.65 + np.array([0, 0, -0.003]), v0, 0.055, 0.064, 0.04),
            (arm + (elbow - arm) * 0.89 + np.array([0, 0, -0.005]), v0, 0.053, 0.059, 0.25),
            (elbow + np.array([0, 0, -0.004]), unit(v0 + v1), 0.052, 0.057, 0.52),
            (elbow + (wrist - elbow) * 0.22, v1, 0.049, 0.053, 0.83),
            (elbow + (wrist - elbow) * 0.48, v1, 0.045, 0.049, 1),
            (elbow + (wrist - elbow) * 0.78, v1, 0.045, 0.048, 1),
            (elbow + (wrist - elbow) * 0.935, v1, 0.048, 0.050, 1),
            (elbow + (wrist - elbow) * 0.987, v1, 0.046, 0.048, 1),
        ]
        stations = (0, 0.18, 0.29, 0.42, 0.52, 0.64, 0.77, 0.90, 0.976, 1.0)
        for row, (center, axis, width, depth, fore) in enumerate(specs):
            nx = unit(np.cross(axis, [0, 0, 1]))
            nz = unit(np.cross(nx, axis))
            rr = []
            for i, t in enumerate(angles):
                new = center + width * math.cos(t) * nx + depth * math.sin(t) * nz
                if i in seam_slots:
                    new = center + (new - center) * 0.995
                if row == 0:
                    # The sleeve cap bridges the shoulder without adding bulk to the outside.
                    new = new * 0.86 + pp[i] * 0.14
                rr.append(V(new, blend(one(side + "Arm"), one(side + "ForeArm"), fore)))
            add_sleeve_strip(last, rr, stations[row], stations[row + 1])
            last = rr
        inner = [
            V(center + (verts[k] - center) * 0.89 + 0.003 * axis, wp[k]) for k in last
        ]
        cuff_chart = 12 if sg == 1 else 13
        for ring, radius in [(last, 0.46), (inner, 0.34)]:
            for k, t in zip(ring, angles):
                uv_corners[cuff_chart, k] = (
                    0.5 + radius * math.cos(t),
                    0.5 + radius * math.sin(t),
                )
        for i in range(len(last)):
            j = (i + 1) % len(last)
            F([last[i], last[j], inner[j], inner[i]], 1, cuff_chart)
    # Narrow returns along the hem, neck, and two edges of the deliberately open front.
    edge_loops = [
        [grid[0, c] for c in range(N // 2 + 1)],
        [vent[0]] + [grid[0, c] for c in range(N // 2 + 1, N + 1)],
        [grid[r, N // 2] for r in range(5)],
        [vent.get(r, grid[r, N // 2]) for r in range(5)],
        *[[grid[r, c] for r in range(0, 7)] for c in (0, N)],
        *[[grid[r, c] for r in range(12, len(rows))] for c in (0, N)],
    ]
    for band_id, loop in enumerate(edge_loops):
        ret = []
        for k in loop:
            x, y, z = verts[k]
            ret.append(V((x * 0.978, y + 0.002, 0.015 + (z - 0.015) * 0.978), wp[k]))
        # Each narrow hem/vent/neck return has a separate strip in the trim tile.
        lengths = np.r_[
            0,
            np.cumsum(
                np.linalg.norm(np.diff([verts[i] for i in loop], axis=0), axis=1)
            ),
        ]
        for i, (outer, inner) in enumerate(zip(loop, ret)):
            # An endpoint shared with another trim may also be a UV seam. Clone
            # it at export via the per-face trim UV key below.
            u = lengths[i] / lengths[-1]
            chart = 16 + band_id
            uv_corners[chart, outer] = (u, (band_id + 0.15) / len(edge_loops))
            uv_corners[chart, inner] = (u, (band_id + 0.75) / len(edge_loops))
        for i in range(len(loop) - 1):
            F([loop[i], loop[i + 1], ret[i + 1], ret[i]], 1, chart)

    def front_trim(y, degrees, side, lift):
        """Project details to the actual triangulated panel and inherit its skin."""
        r = int(np.searchsorted([row[0] for row in rows], y) - 1)
        t = (y - rows[r][0]) / (rows[r + 1][0] - rows[r][0])
        gap = (1 - t) * rows[r][-1] + t * rows[r + 1][-1]
        angular = np.clip((degrees - gap) * N / (360 - 2 * gap), 0.12, 6.85)
        column = angular if side == 1 else N - angular
        c = int(column)
        u = column - c
        lower, upper = grid[r, c], grid[r + 1, c + 1]
        if u <= t:
            edge = grid[r + 1, c]
            b = t - u
            d = u
        else:
            edge = grid[r, c + 1]
            b = u - t
            d = t
        pos = (1 - b - d) * verts[lower] + b * verts[edge] + d * verts[upper]
        weights = blend(wp[lower], wp[edge], b / (1 - d)) if d < 1 else wp[lower]
        return V(pos + [0, 0, lift], blend(weights, wp[upper], d))

    # Folded lapels, two welt flaps, and the restrained seam tops.
    for side in (1, -1):
        detail_chart = 8 if side == 1 else 9

        # Fold from the sewn facing line to a shaped notch; the roll shares the
        # actual front edge and follows the original weights at that edge.
        edge_col = 0 if side == 1 else N
        facing = [grid[r, edge_col] for r in range(6, 13)]
        fold = []
        # 1900 Chesterfield high-gorge notched lapel with crisp silk-velvet collar step
        for r, k, width, rise in zip(
            range(6, 13),
            facing,
            [0.006, 0.025, 0.050, 0.072, 0.038, 0.060, 0.026],
            [0.002, 0.008, 0.015, 0.019, 0.012, 0.013, 0.007],
        ):
            x, y, z = verts[k]
            a, front, zc = rows[r][1], rows[r][2], rows[r][4]
            outer_x = min(abs(x) + width, a * 0.90)
            # Span the chest curvature with a few millimetres of roll clearance.
            outer_z = zc + front * math.sqrt(1 - (outer_x / a) ** 2) + rise
            fold.append(V((side * outer_x, y + 0.004, outer_z), wp[k]))
        for i, (roll, edge) in enumerate(zip(facing, fold)):
            u = [0.07, 0.28, 0.66, 1.0, 0.58, 0.86, 0.31][i]
            t = (verts[roll][1] - verts[facing[0]][1]) / (
                verts[facing[-1]][1] - verts[facing[0]][1]
            )
            uv_corners[detail_chart, roll] = (0, t)
            uv_corners[detail_chart, edge] = (u, t)
        for i in range(len(fold) - 1):
            F([facing[i], facing[i + 1], fold[i + 1], fold[i]], 1, detail_chart)
        # Pick up the pocket facing on the front panel itself, rather than floating a flap.
        pocket = []
        bottom = []
        for theta in [31, 42, 54, 66]:
            tilt = -(theta - 31) * 0.00052
            pocket.append(front_trim(0.997 + tilt, theta, side, 0.003))
            bottom.append(front_trim(0.970 + tilt, theta, side, 0.006))
        pocket_chart = 10 if side == 1 else 11
        for i, (top, low) in enumerate(zip(pocket, bottom)):
            uv_corners[pocket_chart, top] = (i / 3, 0.05)
            uv_corners[pocket_chart, low] = (i / 3, 0.36)
        for j in range(3):
            F([pocket[j], pocket[j + 1], bottom[j + 1], bottom[j]], 1, pocket_chart)
        welt = [
            front_trim(y, theta, side, 0.004)
            for y, theta in [(1.325, 46), (1.337, 64), (1.324, 64), (1.312, 46)]
        ]
        for k, uv in zip(welt, [(0, 0.66), (1, 0.66), (1, 0.85), (0, 0.85)]):
            uv_corners[pocket_chart, k] = uv
        F(welt, 1, pocket_chart)
        # Signature 1900 Chesterfield right-side ticket/change pocket (poche a monnaie) above hip flap
        if side == -1:
            t_top = [front_trim(1.058 - (th - 34) * 0.0004, th, side, 0.003) for th in (34, 46, 58)]
            t_bot = [front_trim(1.038 - (th - 34) * 0.0004, th, side, 0.006) for th in (34, 46, 58)]
            for idx_t, (tk, bk) in enumerate(zip(t_top, t_bot)):
                uv_corners[pocket_chart, tk] = (idx_t / 2, 0.42)
                uv_corners[pocket_chart, bk] = (idx_t / 2, 0.60)
            for j in range(2):
                F([t_top[j], t_top[j + 1], t_bot[j + 1], t_bot[j]], 1, pocket_chart)
    # 1900 Chesterfield structured velvet stand-and-roll back collar (col de velours)
    neck_ring = [grid[len(rows) - 1, c] for c in range(N + 1)]
    collar_stand = []
    collar_roll = []
    for c, k in enumerate(neck_ring):
        x, y, z = verts[k]
        arch = math.sin(math.pi * c / N) ** 0.75
        cw = blend(wp[k], one("Neck"), float(0.45 * arch))
        collar_stand.append(V((x * 0.94, y + 0.044 * arch + 0.006, z * 0.95 - 0.008 * arch), cw))
        collar_roll.append(V((x * 1.07, y + 0.024 * arch + 0.002, z * 1.04 - 0.018 * arch), cw))
    collar_chart = 16 + len(edge_loops)
    for c, (base_k, st_k, rl_k) in enumerate(zip(neck_ring, collar_stand, collar_roll)):
        u = c / N
        uv_corners[collar_chart, base_k] = (u, 0.08)
        uv_corners[collar_chart, st_k] = (u, 0.50)
        uv_corners[collar_chart, rl_k] = (u, 0.92)
    for c in range(N):
        F([neck_ring[c], neck_ring[c + 1], collar_stand[c + 1], collar_stand[c]], 1, collar_chart)
        F([collar_stand[c], collar_stand[c + 1], collar_roll[c + 1], collar_roll[c]], 1, collar_chart)

    # Flat horn buttons with a raised face, built with 100% pure quads (octagonal ring + inner quad grid).
    for button_id, y in enumerate([1.087, 1.005, 0.925]):
        mid = front_trim(y, 23, -1, 0.008)
        x, _, z = verts[mid]
        r = 0.008
        # 8-vertex outer rim + 4-vertex inner square cap -> 4 rim quads + 1 center quad = 5 quads (0 tris)
        # Wait: connect 8-gon to 4-gon via 8-vertex inner ring (bevel) + 4-quad center!
        # Even cleaner: 4-vertex inner square + 8-vertex outer ring? No, 8 outer -> 8 mid -> 4 inner makes 2 triangles unless 2x2 grid.
        # Pure 3x3 circularized quad grid (16 verts -> 9 quads, 100% quad topology, 0 triangles!)
        grid_b = {}
        u_ctr = (button_id + 0.5) / 3
        for gy in range(4):
            for gx in range(4):
                sx = (gx - 1.5) / 1.5  # -1..1
                sy = (gy - 1.5) / 1.5
                # Elliptical disc mapping (square to circle) preserves clean quad angles
                cx = sx * math.sqrt(max(0.0, 1.0 - 0.5 * sy * sy))
                cy = sy * math.sqrt(max(0.0, 1.0 - 0.5 * sx * sx))
                rad2 = cx * cx + cy * cy
                dz = -0.002 * rad2
                k = V((x + r * cx, y + r * cy, z + dz), wp[mid])
                uv_corners[15, k] = (u_ctr + 0.13 * cx, 0.5 + 0.13 * cy)
                grid_b[gy, gx] = k
        for gy in range(3):
            for gx in range(3):
                F([grid_b[gy, gx], grid_b[gy, gx + 1], grid_b[gy + 1, gx + 1], grid_b[gy + 1, gx]], 2, 15)

    v = np.asarray(verts)
    tris = []
    mm = []
    chart_ids = []
    for f, m, chart in zip(quads, materials, charts):
        for i in range(1, len(f) - 1):
            tris.append((f[0], f[i], f[i + 1]))
            mm.append(m)
            chart_ids.append(chart)
    t = np.asarray(tris)
    mm = np.array(mm)
    norm = np.zeros_like(v)
    # Propagate authored face orientation over every sewn edge, then use one
    # outward seed per shell component. This prevents opposing normals at the armhole.
    edges = defaultdict(list)
    for i, tri in enumerate(t):
        for a, b in zip(tri, np.roll(tri, -1)):
            edges[tuple(sorted((a, b)))].append((i, a < b))
    adj = defaultdict(list)
    for key, rs in edges.items():
        if len(rs) > 2:
            raise ValueError(f"Nonmanifold sewing edge {key}")
        if len(rs) == 2:
            (i, d), (j, e) = rs
            adj[i].append((j, d == e))
            adj[j].append((i, d == e))

    def outward(x):
        if abs(x[0]) > 0.198 and x[1] > 0.825:
            side = "Left" if x[0] > 0 else "Right"
            arm, elb, wr = [piv[bn[side + s]] for s in ("Arm", "ForeArm", "Hand")]
            f0, f1 = (arm, elb) if x[1] > elb[1] else (elb, wr)
            axis = unit(f1 - f0)
            p = x - f0
            return p - np.dot(p, axis) * axis
        return x - np.array([0, x[1], 0.015])

    for ring in armholes:
        if not all(
            len(edges[tuple(sorted((a, b)))]) == 2
            for a, b in zip(ring, ring[1:] + ring[:1])
        ):
            raise ValueError("An armhole edge was not sewn to exactly two faces.")
    orient = {}
    for i in range(len(t)):
        if i in orient:
            continue
        orient[i] = False
        stack = [i]
        part = []
        while stack:
            j = stack.pop()
            part.append(j)
            for near, toggle in adj[j]:
                f = orient[j] ^ toggle
                if near not in orient:
                    orient[near] = f
                    stack.append(near)
                elif orient[near] != f:
                    raise ValueError("Non-orientable garment part")
        signal = 0
        for j in part:
            a, b, c = v[t[j]]
            d = np.cross(b - a, c - a)
            signal += np.dot(d, outward((a + b + c) / 3)) * (-1 if orient[j] else 1)
        for j in part:
            if orient[j] ^ (signal < 0):
                t[j, [1, 2]] = t[j, [2, 1]]
            a, b, c = v[t[j]]
            np.add.at(norm, t[j], np.cross(b - a, c - a))
    length = np.linalg.norm(norm, axis=1)
    norm /= np.maximum(length[:, None], 1e-12)
    norm[length < 1e-12] = [0, 0, 1]
    weights = np.zeros((len(v), 4), np.float32)
    joints = np.zeros((len(v), 4), np.uint16)
    for i, w in enumerate(wp):
        sort = sorted(w, key=lambda k: -w[k])[:4]
        total = sum(w[k] for k in sort)
        weights[i, : len(sort)] = [w[k] / total for k in sort]
        joints[i, : len(sort)] = sort
    if not np.isfinite(v).all() or not np.allclose(weights.sum(axis=1), 1):
        raise ValueError("Invalid garment vertices or skin weights.")
    # GLTF needs independent vertices on UV seams. Duplicate attributes only
    # after calculating smooth normals and checking the original sewn topology.
    export_indices = {}
    lookup = []
    uv = []
    export_t = np.empty(t.shape, dtype=np.uint32)
    for i, tri in enumerate(t):
        chart = chart_ids[i]
        for j, k in enumerate(tri):
            key = (chart, k)
            if key not in export_indices:
                export_indices[key] = len(lookup)
                lookup.append(k)
                u0, v0 = uv_corners[key]
                tile = 14 if chart >= 16 else chart
                tile_x, tile_y = tile % 4, tile // 4
                uv.append(
                    (
                        (tile_x + (0.055 + 0.890 * u0)) / 4,
                        (tile_y + (0.055 + 0.890 * v0)) / 4,
                    )
                )
            export_t[i, j] = export_indices[key]
    mod = copy.deepcopy(g.j)
    data = bytearray(g.bin)
    base = mod["meshes"][0]["primitives"][0]

    def add(arr):
        while len(data) % 4:
            data.append(0)
        bv = len(mod["bufferViews"])
        at = len(mod["accessors"])
        b = arr.tobytes()
        a = {
            "componentType": {"float32": 5126, "uint16": 5123, "uint32": 5125}[
                str(arr.dtype)
            ],
            "type": {1: "SCALAR", 2: "VEC2", 3: "VEC3", 4: "VEC4"}[
                arr.shape[1] if arr.ndim == 2 else 1
            ],
        }
        mod["bufferViews"].append(
            dict(buffer=0, byteOffset=len(data), byteLength=len(b))
        )
        a.update(bufferView=bv, count=len(arr))
        mod["accessors"].append(a)
        data.extend(b)
        if a["type"] == "VEC3":
            a.update(min=arr.min(0).tolist(), max=arr.max(0).tolist())
        return at

    # Existing body, vest, strap, eye meshes, rig and animation remain intact.
    removed = np.concatenate([np.arange(a, b) for a, b in REMOVED])
    base["indices"] = add(
        np.delete(o.triangles, removed, axis=0).reshape(-1).astype(np.uint32)
    )
    pr_attrs = {
        k: add(a)
        for k, a in [
            ("POSITION", v[lookup].astype("f")),
            ("NORMAL", norm[lookup].astype("f")),
            ("TEXCOORD_0", np.array(uv, dtype="f")),
            ("WEIGHTS_0", weights[lookup]),
            ("JOINTS_0", joints[lookup]),
        ]
    }
    albedo_png, normal_png, orm_png = wool_atlas()
    tex_ids = []
    for img_name, blob_png in (
        ("Wardrobe_Slate_Wool_Atlas", albedo_png),
        ("Wardrobe_Slate_Wool_Normal", normal_png),
        ("Wardrobe_Slate_Wool_ORM", orm_png),
    ):
        while len(data) % 4:
            data.append(0)
        bv = len(mod["bufferViews"])
        mod["bufferViews"].append(dict(buffer=0, byteOffset=len(data), byteLength=len(blob_png)))
        data.extend(blob_png)
        im_id = len(mod["images"])
        tex_id = len(mod["textures"])
        mod["images"].append(dict(name=img_name, bufferView=bv, mimeType="image/png"))
        mod["textures"].append(dict(source=im_id))
        tex_ids.append(tex_id)
    tex_albedo, tex_normal, tex_orm = tex_ids
    mat_info = [
        ("Wardrobe_Wool", [1, 1, 1, 1], 1.0, 0.0),
        ("Wardrobe_Facing", [0.54, 0.59, 0.68, 1], 1.0, 0.0),
        ("Horn buttons", [0.065, 0.041, 0.029, 1], 0.45, 0.05),
    ]
    for k, (name, color, rough, metal) in enumerate(mat_info):
        mat = len(mod["materials"])
        finish = dict(baseColorFactor=color, metallicFactor=metal, roughnessFactor=rough)
        mat_doc = dict(name=name, doubleSided=True, pbrMetallicRoughness=finish)
        if k != 2:
            finish["baseColorTexture"] = dict(index=tex_albedo)
            finish["metallicRoughnessTexture"] = dict(index=tex_orm)
            mat_doc["normalTexture"] = dict(index=tex_normal, scale=0.75)
            mat_doc["occlusionTexture"] = dict(index=tex_orm, strength=0.85)
        mod["materials"].append(mat_doc)
        mod["meshes"][0]["primitives"].append(
            dict(
                attributes=pr_attrs,
                indices=add(export_t[mm == k].reshape(-1)),
                material=mat,
            )
        )
    while len(data) % 4:
        data.append(0)
    mod["buffers"][0]["byteLength"] = len(data)
    doc = json.dumps(mod, separators=(",", ":"), ensure_ascii=True).encode()
    doc += b" " * (-len(doc) % 4)
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(
        struct.pack(
            "<4sIIII", b"glTF", 2, 28 + len(doc) + len(data), len(doc), 0x4E4F534A
        )
        + doc
        + struct.pack("<II", len(data), 0x004E4942)
        + data
    )
    if mesh_report is not None:
        np.savez(
            mesh_report,
            positions=v,
            indices=t,
            materials=mm,
            charts=chart_ids,
            uv=uv,
            uv_indices=export_t,
        )
    if pattern_obj is not None:
        # Preserve the design quads in the review/edit export; baked GLB uses triangles.
        # OBJ indexes position and UV independently, so all sewing vertices stay welded.
        pattern_obj.parent.mkdir(parents=True, exist_ok=True)
        lines = [
            "# Detective outerwear; metres, Y up; quad pattern without skeleton",
            "o detective_coat",
        ]
        lines.extend(f"v {x:.6f} {y:.6f} {z:.6f}" for x, y, z in v)
        lines.extend(f"vt {u:.6f} {1-w:.6f}" for u, w in uv)
        tri_i = 0
        for f, chart in zip(quads, charts):
            # Winding of the first emitted triangle tells us whether the original
            # polygon loop was reoriented by the sewn-shell normal pass.
            polygon = f if tuple(t[tri_i]) == tuple(f[:3]) else (f[0], *reversed(f[1:]))
            name = CHART_NAMES[chart] if chart < 16 else f"binding_{chart-16:02d}"
            lines.append(f"g {name}")
            lines.append(
                "f " + " ".join(f"{k+1}/{export_indices[chart,k]+1}" for k in polygon)
            )
            tri_i += len(f) - 2
        pattern_obj.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(
        f"{dest}: {len(v)} sewn vertices, {len(t)} triangles, {len(lookup)} UV vertices"
    )


def wool_atlas():
    """Commercial 3-map suite for Detective's 1900 Chesterfield: Albedo+AO, Normal, ORM."""
    size = 1024
    tile = size // 4
    y, x = np.indices((size, size))
    chart = y // tile * 4 + x // tile
    bias = np.array([1, -1, -1, 1, 0, -2, 0, -2, 2, 2, 0, 0, 0, 0, -3, 0])[chart]
    local_x = (x % tile) / tile
    local_y = (y % tile) / tile
    edge = np.minimum(abs(local_x - 0.055), abs(local_x - 0.945))
    seam = np.exp(-((edge / 0.012) ** 2)) * (chart < 8)
    hem = np.exp(-(((local_y - 0.084) / 0.010) ** 2)) * (chart < 4)
    twill = 1.4 * np.cos((x + 2 * y) * np.pi * 0.42) + 0.62 * np.cos((x - y) * np.pi * 0.72)
    dye = 1.2 * np.sin((local_y + 0.3 * local_x) * np.pi) + 0.75 * np.sin(local_x * 8 + local_y * 3.1)
    # Subtle hem wear/patina on lower coat panels
    hem_patina = (chart < 4) * np.clip(1.0 - local_y / 0.22, 0.0, 1.0) * 6.0
    luminance = bias + twill + dye - 10.5 * seam - 5.5 * hem - hem_patina
    albedo = np.clip(np.array([76, 98, 118]) + luminance[:, :, None], 0, 255)
    # Heightfield: twill weave + recessed sewn seams + hem ridge
    height = 0.28 * twill - 1.35 * seam - 0.85 * hem
    # Baked Contact AO: seam cavities + collar/lapel fold + bottom hem grounding
    ao = np.clip(1.0 - 0.28 * seam - 0.16 * hem - 0.10 * ((chart == 8) | (chart == 9)) * (1.0 - local_x), 0.55, 1.0)
    # Roughness: matte wool (0.93), softer silk-velvet collar/lapels (0.80), horn buttons (0.42)
    rough = np.where((chart == 8) | (chart == 9) | (chart == 14), 0.80, 0.93)
    rough = np.where(chart == 15, 0.42, rough)
    metal = np.where(chart == 15, 0.06, 0.0)
    return build_commercial_maps_from_albedo(albedo, height, ao, rough, metal, normal_strength=2.2)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--mesh-report", type=Path)
    parser.add_argument("--pattern-obj", type=Path)
    args = parser.parse_args()
    bake(args.source, args.output, args.mesh_report, args.pattern_obj)
