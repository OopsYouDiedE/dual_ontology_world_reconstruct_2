"""Redraw Lucian's opulent 1900 Parisian fallen-aristocrat Redingote, gold-trimmed Pelerine,
silver heraldic buttons, clasp & pearl-grey buttoned guetres spats in 100% pure quads.

python tools/character_pipeline/bake_lucian_outfit.py .runtime/wardrobe_stage/baseline/lucian.glb .runtime/wardrobe_lucian/lucian-armhole-fix.glb
"""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import copy
from hashlib import sha256
import json
import math
from pathlib import Path
import struct
import zlib

import numpy as np

from repair_opening_clothes import Glb, Outfit
from commercial_cloth_maps import build_commercial_maps_from_albedo

ROOT = Path(__file__).resolve().parents[2]
CANDIDATE = ROOT / '.runtime' / 'wardrobe_lucian'
APPROVED = {
    'b7d0936b18efb6058dfbd2ef56f9c452c71423e9d20443802fc3a2a754eb4b52',
    '9fd475691fd7588a2651a2c2c954e1a7a2bcc6ca12e572f6798b6d1b0dd00327',
}
COAT = (2658, 6018)
MANTLE = (16131, 18121)


def mix(a, b, t):
    return a * (1 - t) + b * t


def smooth(a, b, t):
    t = np.clip((t - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    return v / np.linalg.norm(v)


class Pattern:
    def __init__(self, outfit):
        self.outfit = outfit
        self.pos = []
        self.bind = []
        self.faces = []
        self.eye = np.eye(len(outfit.joint))
        self.piv = outfit.pivots

    def bone(self, name):
        return self.eye[self.outfit.joint[name]]

    def vertex(self, pos, bind):
        i = len(self.pos)
        self.pos.append(np.array(pos, dtype=float))
        self.bind.append(bind)
        return i

    def quad(self, ids, tile, uv, material):
        assert len(ids) == 4, "100% pure quads enforced"
        self.faces.append((tuple(ids), tile, tuple(uv), material))

    def trunk(self, x, y, skirt=True):
        left = self.bone('LeftUpLeg')
        right = self.bone('RightUpLeg')
        l = smooth(-0.062, 0.062, x)
        leg = mix(right, left, l)
        knee = mix(self.bone('RightLeg'), self.bone('LeftLeg'), l)
        leg = mix(leg, knee, 0.38 * (1 - smooth(0.49, 0.72, y)))
        pelvis = self.bone('Hips')
        first = mix(leg, pelvis, smooth(0.72, 1.02, y)) if skirt else pelvis
        fit = [(1.02, first), (1.11, self.bone('Spine')), (1.235, self.bone('Spine1')),
               (1.435, self.bone('Spine2')), (1.626, self.bone('Neck'))]
        if y <= fit[0][0]:
            return first
        for (lo, a), (hi, b) in zip(fit, fit[1:]):
            if y <= hi:
                return mix(a, b, (y - lo) / (hi - lo))
        return fit[-1][1]

    def coat(self):
        # 1900 Parisian aristocratic Redingote: crisp narrow shoulders, sculpted waist, sweeping tails
        rows = [(.505, .248, .138, .172, .042, 42), (.605, .242, .152, .164, .047, 36),
                (.705, .224, .164, .154, .050, 31), (.800, .210, .165, .145, .055, 27),
                (.900, .184, .152, .132, .051, 25), (.983, .159, .154, .123, .052, 26),
                (1.065, .152, .155, .115, .052, 28), (1.145, .162, .155, .115, .049, 28),
                (1.240, .177, .163, .123, .046, 30), (1.315, .189, .158, .129, .041, 32),
                (1.406, .197, .146, .125, .035, 34), (1.487, .195, .120, .106, .028, 36),
                (1.536, .164, .103, .088, .034, 38), (1.569, .107, .077, .071, .042, 40),
                (1.607, .093, .072, .065, .044, 42), (1.637, .098, .065, .065, .044, 43)]
        sections = (0, 9, 20, 31, 40)
        holes = [(6, 13, 'Left'), (27, 34, 'Right')]
        low, high = 8, 11
        shell, vent = {}, {}
        for r, (y, width, front, back, zc, start) in enumerate(rows):
            for c in range(41):
                a, b = math.radians(start), c / 40
                t = mix(a, math.tau - a, b)
                sx, sz = math.sin(t), math.cos(t)
                x, z = width * sx, zc + (front if sz >= 0 else back) * sz
                yy = y
                if r < 5:
                    yy += 0.16 * max(sz, 0.0) ** 2 * (1 - smooth(0, 4.5, r))
                    yy -= 0.046 * max(-sz, 0.0) * (1 - smooth(0, 4, r))
                    z += .007 * math.sin(t * 5.0) * (1 - r / 5)
                if r >= 12:
                    yy -= 0.035 * max(sz, 0) * smooth(11, 15, r)
                bind = self.trunk(x, yy)
                if low <= r <= high and any(lo <= c <= hi for lo, hi, _ in holes):
                    side = 'Left' if c < 20 else 'Right'
                    bind = mix(bind, self.bone(side + 'Arm'), (.20 + .44 * smooth(1.24, 1.48, yy)) * smooth(.127, .200, abs(x)))
                if c == 20 and r < 4:
                    gap = mix(.011, 0, r / 4)
                    shell[r, c] = self.vertex((gap, yy, z), self.trunk(.080, yy))
                    vent[r] = self.vertex((-gap, yy, z + .002), self.trunk(-.080, yy))
                else:
                    shell[r, c] = self.vertex((x, yy, z), bind)
        for r in range(len(rows) - 1):
            for c in range(40):
                if low <= r < high and any(a <= c < b for a, b, _ in holes):
                    continue
                tile = next(k for k in range(4) if sections[k] <= c < sections[k + 1])
                def slot(rr, cc):
                    return vent[rr] if cc == 20 and c >= 20 and rr in vent else shell[rr, cc]
                corners = ((r, c), (r + 1, c), (r + 1, c + 1), (r, c + 1))
                self.quad([slot(*q) for q in corners], tile,
                          [((cc - sections[tile]) / (sections[tile + 1] - sections[tile]),
                            1 - (rr / (len(rows) - 1))) for rr, cc in corners], 0)
        for a, b, side in holes:
            perimeter = ([shell[low, c] for c in range(a, b)] + [shell[r, b] for r in range(low, high)]
                         + [shell[high, c] for c in range(b, a, -1)] + [shell[r, a] for r in range(high, low, -1)])
            self.sleeve(perimeter, [b - a, high - low, b - a, high - low], side)
        # Ornate gold-embroidered silk-velvet peak lapels welded cleanly to front edges
        self.facing([shell[r, 0] for r in range(3, len(rows))], 1, 10)
        self.facing([shell[r, 40] for r in range(3, len(rows))][::-1], -1, 10)
        # Engraved antique silver heraldic buttons (3 pairs on coat front + 2 waist buttons on back)
        for side_s in (-1, 1):
            for r_idx in (5, 6, 7):
                k = shell[r_idx, 1 if side_s == 1 else 39]
                bx, by, bz = self.pos[k]
                self.quad_disc((bx + side_s * 0.012, by, bz + 0.008), 0.0085, (0, 0, 1), self.bind[k], 12, 3)
        for side_s in (-1, 1):
            k = shell[6, 18 if side_s == 1 else 22]
            bx, by, bz = self.pos[k]
            self.quad_disc((bx, by, bz - 0.006), 0.0085, (0, 0, -1), self.bind[k], 12, 3)

    def quad_disc(self, center, r, normal_dir, bind, tile, mat):
        """100% pure 3x3 circularized quad disc for heraldic buttons & ornate cape clasp."""
        cx0, cy0, cz0 = center
        nz = np.sign(normal_dir[2]) if abs(normal_dir[2]) > 0.5 else 1.0
        g, uvs = {}, {}
        for gy in range(4):
            for gx in range(4):
                sx, sy = (gx - 1.5) / 1.5, (gy - 1.5) / 1.5
                ux = sx * math.sqrt(max(0.0, 1.0 - 0.5 * sy * sy))
                uy = sy * math.sqrt(max(0.0, 1.0 - 0.5 * sx * sx))
                dz = nz * 0.0028 * (1.0 - 0.85 * (ux * ux + uy * uy))
                g[gy, gx] = self.vertex((cx0 + r * ux, cy0 + r * uy, cz0 + dz), bind)
                uvs[gy, gx] = (0.5 + 0.42 * ux, 0.5 + 0.42 * uy)
        for gy in range(3):
            for gx in range(3):
                ids = [g[gy, gx], g[gy, gx + 1], g[gy + 1, gx + 1], g[gy + 1, gx]]
                uv = [uvs[gy, gx], uvs[gy, gx + 1], uvs[gy + 1, gx + 1], uvs[gy + 1, gx]]
                if nz < 0:
                    ids = ids[::-1]; uv = uv[::-1]
                self.quad(ids, tile, uv, mat)

    def facing(self, edge, sign, tile):
        # Wide 1900 aristocratic gold-embroidered silk-velvet peak lapels
        hem = []
        for i in edge:
            x, y, z = self.pos[i]
            w_lapel = float(np.interp(y, [0.75, 1.02, 1.24, 1.38, 1.50, 1.63], [0.016, 0.024, 0.052, 0.068, 0.044, 0.020]))
            z_roll = float(np.interp(y, [0.75, 1.15, 1.38, 1.63], [0.003, 0.011, 0.016, 0.006]))
            hem.append(self.vertex((x + sign * w_lapel, y + 0.005, z + z_roll), self.bind[i]))
        for row, (a, b) in enumerate(zip(edge, edge[1:])):
            v = row / (len(edge) - 1)
            vv = (row + 1) / (len(edge) - 1)
            self.quad([a, b, hem[row + 1], hem[row]], tile, [(0, v), (0, vv), (1, vv), (1, v)], 1)

    def sleeve(self, edge, counts, side):
        arm, elbow, wrist = [self.piv[self.outfit.joint[side + n]] for n in ('Arm', 'ForeArm', 'Hand')]
        sg = 1 if side == 'Left' else -1
        cuff_center = np.array([sg * .284, 1.010, .048])
        elbow_center = elbow + np.array([-sg * .016, 0, .046])
        upper = unit(elbow_center - arm)
        fore = unit(cuff_center - elbow_center)
        mid = unit(upper + fore)
        first_angle = 135 if sg == 1 else -45
        angles = np.deg2rad(np.concatenate([first_angle + 90 * (k + np.arange(n) / n) for k, n in enumerate(counts)]))
        # Last 2 stations form the ornate gold-embroidered aristocratic turn-back cuff (mat=1, tile=11)
        sections = [(mix(arm, elbow_center, .37), upper, .059, .071, 0.0, 0),
                    (mix(arm, elbow_center, .51), upper, .055, .065, .03, 0),
                    (mix(arm, elbow_center, .67), upper, .052, .060, .10, 0),
                    (mix(arm, elbow_center, .88), mid, .049, .055, .30, 0),
                    (elbow_center, mid, .047, .054, .59, 0),
                    (mix(elbow_center, cuff_center, .24), fore, .045, .052, .87, 0),
                    (mix(elbow_center, cuff_center, .55), fore, .044, .051, .99, 0),
                    (mix(elbow_center, cuff_center, .74), fore, .045, .052, 1.0, 0),
                    (mix(elbow_center, cuff_center, .77), fore, .054, .061, 1.0, 1),
                    (cuff_center, fore, .055, .062, 1.0, 1),
                    (cuff_center + .018 * fore, fore, .052, .059, 1.0, 1)]
        last = edge
        count = len(edge)
        first = 3 if sg == 1 else 13
        split = [(first, first + 10), (first + 10, first + count)]
        for row, (center, axis, rx, rz, flex, mat_id) in enumerate(sections):
            cross_x = unit(np.cross([0, 0, 1], axis))
            cross_z = unit(np.cross(axis, cross_x))
            strip = []
            for i, t in enumerate(angles):
                w = mix(self.bone(side + 'Arm'), self.bone(side + 'ForeArm'), flex)
                crease = .0028 * math.cos(t * 3 + row * .9) * (1 - smooth(6, 8, row))
                p = center + (rx + crease) * math.cos(t) * cross_x + rz * math.sin(t) * cross_z
                if row == 0:
                    sleeve_cap = np.array(self.pos[edge[i]]) + .026 * upper
                    p = mix(sleeve_cap, p, .76)
                    w = mix(self.bind[edge[i]], w, .73)
                strip.append(self.vertex(p, w))
            for tile_local, (begin, end) in enumerate(split):
                tile = 11 if mat_id == 1 else ((4 if sg == 1 else 6) + tile_local)
                for k in range(begin, end):
                    i, j = k % count, (k + 1) % count
                    u, v = (k - begin) / (end - begin), (k + 1 - begin) / (end - begin)
                    yy, zz = 1 - row / len(sections), 1 - (row + 1) / len(sections)
                    self.quad([last[i], last[j], strip[j], strip[i]], tile, [(u, yy), (v, yy), (v, zz), (u, zz)], mat_id)
            last = strip

    def mantle(self):
        # Sumptuous gold-braided oxblood opera Pelerine with ornate garnet-brass clasp
        rows = np.array([
            [[.060, 1.490, .160], [.122, 1.552, .115], [.202, 1.553, .072], [.168, 1.539, -.044], [.075, 1.531, -.066]],
            [[.104, 1.444, .180], [.184, 1.485, .155], [.262, 1.470, .053], [.222, 1.462, -.066], [.056, 1.453, -.092]],
            [[.158, 1.379, .186], [.230, 1.414, .152], [.298, 1.387, .036], [.246, 1.367, -.096], [.048, 1.358, -.110]],
            [[.200, 1.283, .167], [.268, 1.324, .131], [.324, 1.294, .022], [.264, 1.275, -.100], [.042, 1.249, -.116]],
            [[.250, 1.172, .136], [.306, 1.210, .107], [.356, 1.180, .014], [.284, 1.154, -.114], [.038, 1.130, -.132]],
            [[.298, 1.058, .110], [.346, 1.080, .083], [.378, 1.057, .003], [.296, 1.031, -.132], [.032, 1.001, -.150]],
            [[.318, .945, .102], [.372, .956, .061], [.390, .929, -.016], [.304, .905, -.146], [.029, .876, -.166]],
            [[.310, .864, .110], [.364, .862, .042], [.378, .832, -.042], [.302, .792, -.152], [.026, .742, -.180]],
            [[.292, .795, .102], [.338, .784, .022], [.348, .748, -.068], [.264, .668, -.154], [.020, .545, -.166]],
        ])
        div = 7
        old = None
        split_row = 3
        for row, points in enumerate(rows):
            panels = []
            for panel in range(2):
                strip = []
                for i in range(2 * div + 1):
                    p = i / div + panel * 2
                    j = min(3, int(p))
                    t = p - j
                    p0, p1, p2, p3 = points[max(0, j - 1)], points[j], points[j + 1], points[min(4, j + 2)]
                    q = .5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t)
                    x, y, z = q
                    fold = (.0085 * math.sin(5.6 * p + .48 * row) + .0035 * math.cos(9.4 * p - .35 * row)) * smooth(0, 6, row) * math.sin(math.pi * i / (2 * div))
                    z += fold
                    w = self.trunk(x, y, skirt=False)
                    upper, fore, shoulder = self.bone('LeftArm'), self.bone('LeftForeArm'), self.bone('LeftShoulder')
                    if panel == 0:
                        arm_mass = .60 * smooth(.18, 1.45, p) * smooth(0, 5, row)
                        fore_mass = .14 * smooth(3, 7, row)
                        w = mix(mix(w, shoulder, .34 * smooth(.09, .21, x)), mix(upper, fore, fore_mass), arm_mass)
                    else:
                        w = mix(w, shoulder, .42 * (1 - smooth(1, 5, row)) * smooth(.06, .19, x))
                        w = mix(w, upper, .13 * (1 - smooth(2, 3.5, p)) * smooth(1, 4, row))
                        if row >= 6:
                            w = mix(w, self.bone('LeftUpLeg'), .24 * smooth(6, 8, row) * smooth(.13, .25, x))
                    if panel == 1 and i == 0 and row <= split_row:
                        strip.append(panels[0][-1])
                        continue
                    if row > split_row:
                        ease = smooth(split_row, split_row + 2, row)
                        if panel == 0:
                            z += .010 * ease * smooth(1.52, 2.0, p)
                            x += .019 * ease * smooth(1.65, 2.0, p)
                        else:
                            z -= .015 * ease * (1 - smooth(2, 2.35, p))
                            y -= .023 * ease * (1 - smooth(2, 2.35, p))
                    strip.append(self.vertex((x, y, z), w))
                panels.append(strip)
            if old is not None:
                for panel, strip in enumerate(panels):
                    for i in range(len(strip) - 1):
                        u0, u1 = i / (len(strip) - 1), (i + 1) / (len(strip) - 1)
                        v0, v1 = (row - 1) / (len(rows) - 1), row / (len(rows) - 1)
                        self.quad([old[panel][i], strip[i], strip[i + 1], old[panel][i + 1]], 8 + panel,
                                  [(u0, v0), (u0, v1), (u1, v1), (u1, v0)], 2)
            old = panels
        # Ornate antique brass-and-garnet shoulder cloak clasp (agrafe)
        self.quad_disc((.076, 1.472, .172), 0.018, (0, 0, 1), self.trunk(.076, 1.472, skirt=False), 13, 3)

    def guetres_spats(self):
        """1900 Parisian pearl-grey buttoned wool spats (guetres) over lower boots/ankles."""
        n = 20
        specs = (
            (.095, .164, .037, .061, .084, .12),
            (.135, .158, .032, .061, .073, .35),
            (.180, .160, .035, .059, .071, .68),
            (.225, .156, .027, .062, .072, .92),
            (.278, .150, .020, .067, .076, 1.00),
        )
        for side, sg in (('Left', 1), ('Right', -1)):
            leg_b, foot_b = self.bone(side + 'Leg'), self.bone(side + 'Foot')
            rings = []
            for y, cx, cz, rx, rz, leg_w in specs:
                ring = []
                w = mix(foot_b, leg_b, leg_w)
                for j in range(n):
                    t = j * math.tau / n
                    x = sg * (cx + rx * math.sin(t))
                    z = cz + rz * math.cos(t)
                    ring.append(self.vertex((x, y, z), w))
                rings.append(ring)
            for r in range(len(rings) - 1):
                v0, v1 = r / (len(rings) - 1), (r + 1) / (len(rings) - 1)
                for j in range(n):
                    jn = (j + 1) % n
                    u0, u1 = j / n, (j + 1) / n
                    ids = [rings[r][j], rings[r][jn], rings[r + 1][jn], rings[r + 1][j]]
                    if sg < 0:
                        ids = ids[::-1]
                    self.quad(ids, 14, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], 4)

    def payload(self):
        verts = np.array(self.pos, dtype=np.float64)
        weights = np.array(self.bind)
        if np.any(weights < -1e-8) or not np.allclose(weights.sum(axis=1), 1):
            raise ValueError('Invalid sewn weight interpolation')
        quads = [list(q) for q, *_ in self.faces]
        links = defaultdict(list)
        for fi, q in enumerate(quads):
            for a, b in zip(q, q[1:] + q[:1]):
                links[tuple(sorted((a, b)))].append((fi, a < b))
        if max(map(len, links.values())) > 2:
            raise ValueError('Three pieces at a seam')
        adj = defaultdict(list)
        for chain in links.values():
            if len(chain) == 2:
                (i, b), (j, c) = chain
                adj[i].append((j, b == c))
                adj[j].append((i, b == c))
        flip = {}
        components = []
        for seed in range(len(quads)):
            if seed in flip:
                continue
            comp = []
            flip[seed] = False
            active = [seed]
            while active:
                i = active.pop()
                comp.append(i)
                for j, d in adj[i]:
                    f = flip[i] ^ d
                    if j in flip:
                        if flip[j] != f:
                            raise ValueError('Inconsistent seam winding')
                        continue
                    flip[j] = f
                    active.append(j)
            # Orient each shell outward
            kind_seed = self.faces[seed][3]
            score = 0.0
            for fi in comp:
                q = quads[fi]
                a, b, c = verts[q[:3]]
                nrm = np.cross(b - a, c - a) * (-1 if flip[fi] else 1)
                mid = verts[q].mean(axis=0)
                if kind_seed == 4:  # spats radial outward around leg center
                    cx = 0.156 if mid[0] > 0 else -0.156
                    out = np.array([mid[0] - cx, 0.0, mid[2] - 0.028])
                elif kind_seed == 2:  # mantle faces +Z/+X outward
                    out = np.array([mid[0], 0.0, mid[2] - 0.02])
                elif kind_seed == 3:  # buttons & clasp face Z outward from body center
                    out = np.array([0.0, 0.0, 1.0 if mid[2] > 0.02 else -1.0])
                else:  # coat radial outward
                    out = np.array([mid[0], 0.0, mid[2] - 0.04])
                score += float(np.dot(nrm, out))
            if score < 0:
                for fi in comp:
                    flip[fi] = not flip[fi]
            components.append(comp)
        export_lut = {}
        export_ids, export_uv, topology, exports, materials = [], [], [], [], []
        for fi, (poly, tile, uv, kind) in enumerate(self.faces):
            face = []
            for i, (s, t) in zip(poly, uv):
                key = (i, tile, round(s, 7), round(t, 7))
                if key not in export_lut:
                    export_lut[key] = len(export_ids)
                    export_ids.append(i)
                    export_uv.append(((tile % 4 + .052 + .896 * s) / 4, (tile // 4 + .052 + .896 * t) / 4))
                face.append(export_lut[key])
            a, b, c, d = (0, 3, 2, 1) if flip[fi] else (0, 1, 2, 3)
            for order in [(a, b, c), (a, c, d)]:
                topology.append([poly[i] for i in order])
                exports.append([face[i] for i in order])
                materials.append(kind)
        tris = np.array(topology)
        normals = np.zeros_like(verts)
        a, b, c = verts[tris].transpose(1, 0, 2)
        n = np.cross(b - a, c - a)
        if np.min(np.linalg.norm(n, axis=1)) < 1e-8:
            raise ValueError('Degenerate sewn triangle')
        for i in range(3):
            np.add.at(normals, tris[:, i], n)
        used = np.array(export_ids)
        normals = normals[used]
        normals /= np.maximum(np.linalg.norm(normals, axis=1)[:, None], 1e-9)
        unwrapped = np.array(export_uv)
        t = np.array(exports, dtype=np.uint32)
        joints = np.argsort(-weights[used], axis=1, kind='stable')[:, :4].astype(np.uint16)
        wts = np.take_along_axis(weights[used], joints, 1)
        wts /= wts.sum(axis=1)[:, None]
        return (dict(POSITION=verts[used].astype('<f4'), NORMAL=normals.astype('<f4'),
                     TEXCOORD_0=unwrapped.astype('<f4'), JOINTS_0=joints.astype('<u2'),
                     WEIGHTS_0=wts.astype('<f4')), t, np.array(materials),
                dict(sewn_vertices=int(np.unique(tris).size), uv_vertices=len(used),
                     authored_quads=len(self.faces), authored_tris=0,
                     triangles=len(tris), max_edges_per_seam=max(map(len, links.values())),
                     uv_charts=15, components=len(components)))


def cloth_atlas():
    """Opulent 1900 Parisian aristocratic atlas: royal plum wool, antique-gold Art Nouveau
    embroidery on lapels & cuffs, gold-braided oxblood Pelerine, silver buttons & pearl-grey guetres."""
    size = 1024
    tile = size // 4
    y, x = np.indices((size, size))
    chart = y // tile * 4 + x // tile
    u, v = (x % tile) / tile, (y % tile) / tile

    plum = np.array([76, 44, 62], dtype=float)
    velvet = np.array([58, 32, 50], dtype=float)
    oxblood = np.array([116, 34, 38], dtype=float)
    gold = np.array([196, 160, 82], dtype=float)
    silver = np.array([186, 184, 180], dtype=float)
    spats = np.array([170, 168, 162], dtype=float)

    color = np.broadcast_to(plum, (size, size, 3)).copy()
    color[chart == 8] = oxblood
    color[chart == 9] = oxblood
    color[chart == 10] = velvet
    color[chart == 11] = velvet
    color[chart == 12] = silver
    color[chart == 13] = gold
    color[chart == 14] = spats

    # Fine worsted twill & subtle dye variation
    dye = 1.0 * np.sin(u * 5.0 + v * 2.7) + .65 * np.cos(u * 18.0 - v * 5)
    weave = 1.0 * np.cos((x + 2 * y) * 1.31) + .55 * np.sin((2 * x - y) * 1.1)
    edge = np.minimum(abs(u - .064), abs(u - .936))
    binding = -8.0 * np.exp(-((edge / .013) ** 2)) * (chart < 8)
    color += (dye + weave + binding)[:, :, None]

    # Ornate antique-gold Art Nouveau filigree embroidery on lapels (chart 10) & cuffs (chart 11)
    scroll = np.sin(u * 18.0 + np.sin(v * 22.0) * 1.6) * np.cos(v * 20.0 - np.cos(u * 14.0))
    lapel_border = (chart == 10) & ((np.abs(u - 0.82) < 0.05) | ((u > 0.25) & (u < 0.78) & (v > 0.35) & (scroll > 0.58)))
    cuff_border = (chart == 11) & ((np.abs(v - 0.18) < 0.045) | (np.abs(v - 0.82) < 0.045) | ((v > 0.25) & (v < 0.75) & (scroll > 0.52)))
    color[lapel_border | cuff_border] = gold

    # Gold metallic braid trim along oxblood Pelerine outer & bottom hem (charts 8 & 9)
    cape_gold = ((chart == 8) & ((u < 0.11) | (v > 0.87))) | ((chart == 9) & ((u > 0.89) | (v > 0.87)))
    color[cape_gold] = gold

    # Garnet jewel center on antique gold shoulder clasp (chart 13)
    clasp_r = np.sqrt((u - 0.5) ** 2 + (v - 0.5) ** 2)
    color[(chart == 13) & (clasp_r < 0.18)] = np.array([138, 28, 36])

    # Subtle dark button column on pearl-grey guetres spats (chart 14)
    spat_btn = (chart == 14) & (np.abs(u - 0.25) < 0.035) & (np.abs(((v * 6.0) % 1.0) - 0.5) < 0.22)
    color[spat_btn] = np.array([64, 62, 60])

    albedo = np.clip(color, 0, 255)
    # High-relief Normal heightfield: fine worsted twill + embossed Art Nouveau gold scrollwork + gold cape braid + spat buttons
    is_gold = lapel_border | cuff_border | cape_gold | ((chart == 13) & (clasp_r >= 0.18))
    is_silver = (chart == 12)
    height = 0.25 * weave - 0.15 * (-binding) + 1.85 * is_gold.astype(float) + 1.25 * spat_btn.astype(float) + 0.9 * is_silver.astype(float)
    # Baked Contact AO: panel seam shadows + subtle noble hem patina + velvet fold depth
    ao = np.clip(1.0 - 0.03 * (-binding) - 0.12 * (chart < 4) * np.clip(1.0 - v / 0.18, 0.0, 1.0), 0.58, 1.0)
    # Material differentiation: matte wool (0.91), rich velvet lapels/cuffs (0.76), true metallic gold embroidery & silver hardware (r=0.28, m=0.90)
    rough = np.full((size, size), 0.91, dtype=np.float32)
    rough[(chart == 10) | (chart == 11)] = 0.76
    rough[chart == 14] = 0.88
    rough[is_gold | is_silver] = 0.28
    rough[(chart == 13) & (clasp_r < 0.18)] = 0.18  # Polished garnet jewel
    metal = np.zeros((size, size), dtype=np.float32)
    metal[is_gold] = 0.90
    metal[is_silver] = 0.92
    return build_commercial_maps_from_albedo(albedo, height, ao, rough, metal, normal_strength=2.6)


def bake(source, dest):
    if not dest.resolve().is_relative_to(CANDIDATE.resolve()) or dest.resolve() == source.resolve():
        raise ValueError('Candidate must be inside .runtime/wardrobe_lucian/')
    digest = sha256(source.read_bytes()).hexdigest()
    if digest not in APPROVED:
        raise ValueError('Source asset fingerprint changed')
    glb = Glb(source)
    outfit = Outfit(glb, COAT)
    pattern = Pattern(outfit)
    pattern.coat()
    pattern.mantle()
    pattern.guetres_spats()
    attrs, tris, kinds, report = pattern.payload()
    doc = copy.deepcopy(glb.j)
    data = bytearray(glb.bin)

    def buffer(payload, target=None):
        data.extend(b'\0' * (-len(data) % 4))
        off = len(data)
        data.extend(payload)
        view = dict(buffer=0, byteOffset=off, byteLength=len(payload))
        if target is not None: view['target'] = target
        doc['bufferViews'].append(view)
        return len(doc['bufferViews']) - 1

    def accessor(a, is_index=False):
        length = len(a)
        n = 1 if a.ndim == 1 else a.shape[1]
        c = {('f', 4): 5126, ('u', 4): 5125, ('u', 2): 5123}[(a.dtype.kind, a.dtype.itemsize)]
        view = buffer(a.tobytes(), 34963 if is_index else 34962)
        at = dict(bufferView=view, count=length, componentType=c, type='SCALAR' if n == 1 else f'VEC{n}')
        if n == 3 or is_index:
            at.update(min=np.atleast_1d(a.min(axis=0)).tolist(), max=np.atleast_1d(a.max(axis=0)).tolist())
        doc['accessors'].append(at)
        return len(doc['accessors']) - 1

    primitives = doc['meshes'][0]['primitives']
    keep = np.ones(len(outfit.triangles), dtype=bool)
    for a, b in (COAT, MANTLE):
        keep[a:b] = False
    # Industry-standard conservative under-garment occlusion culling:
    # Cull lower-shin boot-shaft triangles strictly enclosed inside the pearl-grey guetres spats (0.13 < y < 0.25),
    # preserving 3cm guard rings at top & bottom openings so ankles & trousers stay seamless.
    tri_y = outfit.rest[outfit.triangles][:, :, 1]
    occluded_shin = (tri_y.min(axis=1) > 0.130) & (tri_y.max(axis=1) < 0.250)
    keep &= ~occluded_shin

    primitives[0]['indices'] = accessor(outfit.triangles[keep].astype('<u4').ravel(), True)
    attr = {k: accessor(v) for k, v in attrs.items()}
    albedo_png, normal_png, orm_png = cloth_atlas()
    tex_ids = []
    for nm, blob_p in (('Lucian_wool_and_mantle_atlas', albedo_png), ('Lucian_wool_and_mantle_normal', normal_png), ('Lucian_wool_and_mantle_orm', orm_png)):
        doc['images'].append(dict(name=nm, bufferView=buffer(blob_p), mimeType='image/png'))
        doc['textures'].append(dict(source=len(doc['images']) - 1))
        tex_ids.append(len(doc['textures']) - 1)
    mat_specs = [
        ('Wardrobe_Lucian_Plum_Wool', 1.0),
        ('Wardrobe_Lucian_Plum_Facing', 1.0),
        ('Wardrobe_Lucian_Oxblood_Mantle', 1.0),
        ('Wardrobe_Lucian_Silver_Hardware', 1.0),
        ('Wardrobe_Lucian_Pearl_Guetres', 1.0),
    ]
    for kind, (name, rough) in enumerate(mat_specs):
        doc['materials'].append(dict(
            name=name, doubleSided=True,
            pbrMetallicRoughness=dict(baseColorTexture=dict(index=tex_ids[0]), metallicRoughnessTexture=dict(index=tex_ids[2]), metallicFactor=1.0, roughnessFactor=rough),
            normalTexture=dict(index=tex_ids[1], scale=0.82),
            occlusionTexture=dict(index=tex_ids[2], strength=0.85),
        ))
        primitives.append(dict(attributes=attr, indices=accessor(tris[kinds == kind].ravel(), True), material=len(doc['materials']) - 1))
    data.extend(b'\0' * (-len(data) % 4))
    doc['buffers'][0]['byteLength'] = len(data)
    payload = json.dumps(doc, separators=(',', ':')).encode()
    payload += b' ' * (-len(payload) % 4)
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(struct.pack('<4sIIII', b'glTF', 2, len(payload) + len(data) + 28, len(payload), 0x4E4F534A)
                     + payload + struct.pack('<II', len(data), 0x004E4942) + data)
    check = Glb(dest)
    for unchanged in ('nodes', 'skins', 'animations'):
        if check.j[unchanged] != glb.j[unchanged]:
            raise ValueError(f'Lost original {unchanged}')
    if check.bin[:len(glb.bin)] != glb.bin:
        raise ValueError('Lost original binary payload')
    report.update(source_sha256=digest, source_faces_replaced=int((~keep).sum()),
                  occluded_shin_faces_culled=int(occluded_shin.sum()),
                  preserved_source_faces=int(keep.sum()), animations=len(doc['animations']),
                  skeleton_joints=len(doc['skins'][0]['joints']),
                  candidate_sha256=sha256(dest.read_bytes()).hexdigest())
    dest.with_suffix('.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    bake(args.source, args.output)
