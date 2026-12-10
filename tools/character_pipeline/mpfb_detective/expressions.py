"""Facial expression shape keys for the cast's FaceExpression layer, built from MPFB's own expression units.

MPFB ships 34 FACS-like expression units per race (`data/targets/expression/units/<race>/`), but its
face poses are bone-driven (the default rig) and nothing in MPFB turns them into named blend shapes.
This module loads the units as targets on the unbaked basemesh, mixes them by the human's race
weights and stores the FaceExpression shapes (gameplay/crossing/FaceExpression.gd) as shape keys at
value 0, so they survive baking (`bake_shape_keys(keep=...)`) and export as glTF morph targets:

  blink_l/r, squint_l/r, eye_look_down_lid_l/r, brow_up, brow_down, brow_lower, brow_inner_up,
  brow_raise_l/r, smile, duchenne_smile, smirk_l/r, lip_press, mouth_open, jaw_open.

`_l` is the character's left (+X in MPFB, like `joint-l-eye`); the unit names are checked against
that by the side of their displacement. After the eyes are rebuilt (wider anime opening), the blink
is calibrated so the lids meet (`calibrate_blink`), and every key is carried over to the lashes /
crease and brows (`transfer_keys`), which FaceExpression drives by the same names.
"""
from __future__ import annotations

import numpy as np

UNIT_DIR = "expression/units"
# shape -> {unit: weight}; "<side>" units are resolved per side, `split` keeps one side of a
# bilateral unit (character left = +X).
SHAPES = {
    "blink_l": {"eye-left-closure": 1.0},
    "blink_r": {"eye-right-closure": 1.0},
    "squint_l": {"eye-left-slit": 0.85},
    "squint_r": {"eye-right-slit": 0.85},
    "eye_look_down_lid_l": {"eye-left-closure": 0.35},
    "eye_look_down_lid_r": {"eye-right-closure": 0.35},
    "brow_up": {"eyebrows-left-up": 1.0, "eyebrows-right-up": 1.0},
    "brow_down": {"eyebrows-left-down": 1.0, "eyebrows-right-down": 1.0},
    "brow_lower": {"eyebrows-left-down": 0.8, "eyebrows-right-down": 0.8, "nose-compression": 0.25},
    "brow_inner_up": {"eyebrows-left-inner-up": 1.0, "eyebrows-right-inner-up": 1.0},
    "brow_raise_l": {"eyebrows-left-extern-up": 1.0},
    "brow_raise_r": {"eyebrows-right-extern-up": 1.0},
    "smile": {"mouth-corner-puller": 1.0},
    "duchenne_smile": {"mouth-corner-puller": 1.0, "mouth-upward-retraction": 0.3},
    "smirk_l": {"mouth-corner-puller": (1.0, "left"), "mouth-upward-retraction": (0.25, "left")},
    "smirk_r": {"mouth-corner-puller": (1.0, "right"), "mouth-upward-retraction": (0.25, "right")},
    "lip_press": {"mouth-compression": 1.0},
    "mouth_open": {"mouth-open": 0.6},
    "jaw_open": {"mouth-open": 1.0},
}
BLINK_KEYS = {"L": ("blink_l", "eye_look_down_lid_l"), "R": ("blink_r", "eye_look_down_lid_r")}
LOOK_DOWN_SHARE = 0.35  # eye_look_down_lid = this share of the calibrated blink


def _units(shapes):
    out = set()
    for mix in shapes.values():
        out.update(mix)
    return sorted(out)


def _key_delta(obj, name):
    keys = obj.data.shape_keys
    n = len(obj.data.vertices)
    ref, kb = np.empty(n * 3), np.empty(n * 3)
    keys.reference_key.data.foreach_get("co", ref)
    keys.key_blocks[name].data.foreach_get("co", kb)
    return (kb - ref).reshape(-1, 3)


def unit_deltas(human, TargetService, targets_dir, race_weights, units):
    """Local-space displacement (n,3) of each expression unit, mixed by race."""
    from pathlib import Path
    out = {}
    tmp = "detective_expression_unit"
    for unit in units:
        acc = np.zeros((len(human.data.vertices), 3))
        for race, w in race_weights.items():
            if w < 0.01:
                continue
            path = Path(targets_dir) / UNIT_DIR / race / f"{unit}.target.gz"
            if not path.exists():
                raise RuntimeError(f"MPFB expression unit missing: {path}")
            TargetService.load_target(human, str(path), weight=1.0, name=tmp)
            acc += w * _key_delta(human, tmp)
            human.shape_key_remove(human.data.shape_keys.key_blocks[tmp])
        out[unit] = acc / max(sum(w for w in race_weights.values() if w >= 0.01), 1e-9)
    return out


def side_of(delta, co_x):
    """+1 if a unit moves the character's left (+X), -1 for the right, 0 if bilateral."""
    mag = np.linalg.norm(delta, axis=1)
    if mag.sum() < 1e-12:
        return 0
    c = float((mag * co_x).sum() / mag.sum())
    span = float(np.abs(co_x[mag > mag.max() * 0.2]).max()) if (mag > mag.max() * 0.2).any() else 1.0
    return 0 if abs(c) < 0.25 * span else (1 if c > 0 else -1)


def add_expression_keys(human, TargetService, targets_dir, race_weights, shapes=None, world_x=None):
    """Shape keys (value 0) for every FaceExpression shape. Returns {shape: max displacement (m)}."""
    shapes = shapes or SHAPES
    deltas = unit_deltas(human, TargetService, targets_dir, race_weights, _units(shapes))
    x = world_x if world_x is not None else np.array([v.co.x for v in human.data.vertices])
    for unit, d in deltas.items():  # MPFB "left" must be the character's left (+X)
        want = 1 if "-left-" in unit else (-1 if "-right-" in unit else 0)
        got = side_of(d, x)
        if want and got and want != got:
            raise RuntimeError(f"MPFB unit {unit} moves the {'left' if got > 0 else 'right'} side")
    left = np.clip(0.5 + x / 0.012, 0.0, 1.0)  # soft midline split (12 mm blend at the lip centre)
    left = left * left * (3 - 2 * left)
    if human.data.shape_keys is None:
        human.shape_key_add(name="Basis", from_mix=False)
    ref = np.empty(len(x) * 3)
    human.data.shape_keys.reference_key.data.foreach_get("co", ref)
    report = {}
    for shape, mix in shapes.items():
        total = np.zeros((len(x), 3))
        for unit, spec in mix.items():
            w, side = spec if isinstance(spec, tuple) else (spec, None)
            mask = 1.0 if side is None else (left if side == "left" else 1.0 - left)
            total += w * deltas[unit] * (mask[:, None] if side is not None else 1.0)
        if shape in human.data.shape_keys.key_blocks:
            human.shape_key_remove(human.data.shape_keys.key_blocks[shape])
        kb = human.shape_key_add(name=shape, from_mix=False)
        kb.data.foreach_set("co", (ref.reshape(-1, 3) + total).ravel())
        kb.value = 0.0
        report[shape] = float(np.linalg.norm(total, axis=1).max())
    return report


def scale_key(obj, name, factor):
    d = _key_delta(obj, name)
    ref = np.empty(d.size)
    obj.data.shape_keys.reference_key.data.foreach_get("co", ref)
    obj.data.shape_keys.key_blocks[name].data.foreach_set("co", (ref + factor * d.ravel()))


def calibrate_blink(body, eye_centres, side_sign, target_gap=-0.0002, limits=(0.6, 2.6),
                    upper_share=0.78, falloff_rings=6, smooth_iters=20):
    """Rebuild blink_l/r (and eye_look_down_lid_l/r) via bilateral geometric lid closure on the
    opened anime eyelid rims so both upper and lower lids meet cleanly across the full width
    (including inner/outer corners) with zero Y-overhang and smooth 4-ring harmonic falloff."""
    import bmesh
    from collections import deque

    mw = np.array(body.matrix_world, dtype=np.float64)
    m3 = mw[:3, :3]
    m3_inv = np.linalg.inv(m3)

    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.verts.ensure_lookup_table()
    n = len(bm.verts)
    boundary = np.array([v.is_boundary for v in bm.verts], dtype=bool)
    adj = [[e.other_vert(v).index for e in v.link_edges] for v in bm.verts]

    # Collect connected boundary loops
    b_adj = {}
    for e in bm.edges:
        if e.is_boundary:
            a, b = e.verts[0].index, e.verts[1].index
            b_adj.setdefault(a, []).append(b)
            b_adj.setdefault(b, []).append(a)
    bm.free()

    seen, loops = set(), []
    for start in b_adj:
        if start in seen:
            continue
        loop, prev, cur = [start], None, start
        seen.add(start)
        while True:
            nxt = [x for x in b_adj[cur] if x != prev and x not in seen]
            if not nxt:
                break
            prev, cur = cur, nxt[0]
            loop.append(cur)
            seen.add(cur)
        if len(loop) >= 12:
            loops.append(loop)

    ref_local = np.empty(n * 3, dtype=np.float64)
    body.data.shape_keys.reference_key.data.foreach_get("co", ref_local)
    ref_local = ref_local.reshape(n, 3)
    co = ref_local @ m3.T + mw[:3, 3]

    out = {}
    for side, (blink, look) in BLINK_KEYS.items():
        c = np.asarray(eye_centres[side], dtype=np.float64)
        best = min(loops, key=lambda l: np.linalg.norm(co[l].mean(axis=0) - c))
        if np.linalg.norm(co[best].mean(axis=0) - c) > 0.03:
            raise RuntimeError(f"no lid margin found around the {side} eye")

        rim = np.array(best, dtype=np.int64)
        # Split rim into upper & lower arcs by extreme X (inner / outer corners)
        i_min = int(np.argmin(co[rim, 0]))
        i_max = int(np.argmax(co[rim, 0]))
        m_rim = len(rim)
        arc_a = [int(rim[(i_min + k) % m_rim]) for k in range(((i_max - i_min) % m_rim) + 1)]
        arc_b = [int(rim[(i_min - k) % m_rim]) for k in range(((i_min - i_max) % m_rim) + 1)]
        if co[arc_a, 2].mean() >= co[arc_b, 2].mean():
            up_arc, lo_arc = arc_a, arc_b
        else:
            up_arc, lo_arc = arc_b, arc_a

        # Sort both arcs monotonically by X for clean 1D correspondence
        up_s = sorted(up_arc, key=lambda idx: co[idx, 0])
        lo_s = sorted(lo_arc, key=lambda idx: co[idx, 0])
        up_x, up_y, up_z = co[up_s, 0], co[up_s, 1], co[up_s, 2]
        lo_x, lo_y, lo_z = co[lo_s, 0], co[lo_s, 1], co[lo_s, 2]

        # Measure central opening gap before closure
        mid_x = 0.5 * (up_x[0] + up_x[-1])
        half_w = 0.5 * (up_x[-1] - up_x[0])
        up_mid = [i for i in up_s if abs(co[i, 0] - mid_x) < 0.25 * half_w] or up_s
        lo_mid = [i for i in lo_s if abs(co[i, 0] - mid_x) < 0.25 * half_w] or lo_s
        gap0 = float(co[up_mid, 2].mean() - co[lo_mid, 2].mean())

        # Compute exact bilateral closure targets on every rim vertex
        # Upper lid travels `upper_share` (~78%) down; lower lid rises `1 - upper_share` (~22%) up.
        # Both meet at the exact same Y depth (zero overhang) with slight forward clearance (-0.4 mm).
        fixed_delta = {}
        look_fixed = {}
        up_set, lo_set = set(up_arc), set(lo_arc)
        corner_set = {up_arc[0], up_arc[-1]}
        for i in rim:
            xi, yi, zi = co[i]
            zu = float(np.interp(xi, up_x, up_z))
            zl = float(np.interp(xi, lo_x, lo_z))
            yu = float(np.interp(xi, up_x, up_y))
            yl = float(np.interp(xi, lo_x, lo_y))
            z_close = zl + (1.0 - upper_share) * (zu - zl)
            y_close = 0.55 * yu + 0.45 * yl - 0.0004
            if i in corner_set:
                # Corners stay anchored smoothly
                dz = 0.15 * (z_close - zi)
                dy = 0.15 * (y_close - yi)
            elif i in up_set:
                dz = (z_close + target_gap) - zi
                dy = y_close - yi
            else:
                dz = z_close - zi
                dy = y_close - yi
            fixed_delta[int(i)] = np.array([0.0, dy, dz], dtype=np.float64)
            # eye_look_down_lid: upper lid follows gaze downward (~38%), lower lid barely moves
            look_fixed[int(i)] = (fixed_delta[int(i)] * 0.38) if (i in up_set and i not in corner_set) else np.zeros(3)

        # BFS topological rings around the rim (0..falloff_rings)
        ring_dist = {int(i): 0 for i in rim}
        q = deque(int(i) for i in rim)
        while q:
            u = q.popleft()
            d_u = ring_dist[u]
            if d_u >= falloff_rings:
                continue
            for nb in adj[u]:
                if nb not in ring_dist:
                    ring_dist[nb] = d_u + 1
                    q.append(nb)

        interior = [v for v, d in ring_dist.items() if 0 < d < falloff_rings]

        # Ring-1 (92%) and Ring-2 (72%) follow the eyelid rim coherently so the lash band
        # translates cleanly as a crisp thin line without stretching vertically during blink.
        ring1 = [v for v, d in ring_dist.items() if d == 1]
        ring2 = [v for v, d in ring_dist.items() if d == 2]

        def _solve_harmonic(boundary_vals):
            disp = np.zeros((n, 3), dtype=np.float64)
            for idx, val in boundary_vals.items():
                disp[idx] = val
            ring_target = {}
            for v in ring1:
                rim_nbs = [nb for nb in adj[v] if nb in boundary_vals]
                if rim_nbs:
                    ring_target[v] = (0.94 * np.mean([boundary_vals[nb] for nb in rim_nbs], axis=0), 0.70)
                    disp[v] = ring_target[v][0]
            for v in ring2:
                r1_nbs = [nb for nb in adj[v] if nb in ring_target]
                if r1_nbs:
                    ring_target[v] = (0.76 * np.mean([ring_target[nb][0] for nb in r1_nbs], axis=0), 0.40)
                    disp[v] = ring_target[v][0]
            for _ in range(smooth_iters):
                new_vals = {}
                for v in interior:
                    nbs = adj[v]
                    if not nbs:
                        continue
                    avg = disp[nbs].mean(axis=0)
                    if v in ring_target:
                        tgt, alpha = ring_target[v]
                        new_vals[v] = (1.0 - alpha) * avg + alpha * tgt
                    else:
                        new_vals[v] = avg
                for v, val in new_vals.items():
                    disp[v] = val
            return disp

        blink_world = _solve_harmonic(fixed_delta)
        look_world = _solve_harmonic(look_fixed)

        blink_local = blink_world @ m3_inv.T
        look_local = look_world @ m3_inv.T
        body.data.shape_keys.key_blocks[blink].data.foreach_set("co", (ref_local + blink_local).ravel())
        body.data.shape_keys.key_blocks[look].data.foreach_set("co", (ref_local + look_local).ravel())

        out[side] = {
            "gap_mm": round(gap0 * 1000.0, 2),
            "closing_mm": round(gap0 * 1000.0, 2),
            "upper_share": upper_share,
            "rim_verts": int(m_rim),
        }
    return out

def transfer_keys(src, dst, names, max_dist=0.02):
    """Copy shape keys from `src` to `dst` by the nearest point on src's surface (inverse-distance
    mix of that face's vertices). dst gets a Basis plus one key per name (value 0)."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    smw, dmw = src.matrix_world, dst.matrix_world
    verts = [smw @ v.co for v in src.data.vertices]
    polys = [list(p.vertices) for p in src.data.polygons]
    bvh = BVHTree.FromPolygons(verts, polys)
    deltas = {n: _key_delta(src, n) @ np.array(smw)[:3, :3].T for n in names}
    inv = np.linalg.inv(np.array(dmw)[:3, :3])
    nd = len(dst.data.vertices)
    acc = {n: np.zeros((nd, 3)) for n in names}
    for v in dst.data.vertices:
        p = dmw @ v.co
        loc, _, face, dist = bvh.find_nearest(p, max_dist)
        if face is None:
            continue
        ids = polys[face]
        w = np.array([1.0 / max((verts[i] - loc).length, 1e-6) for i in ids])
        w /= w.sum()
        for n in names:
            acc[n][v.index] = (deltas[n][ids] * w[:, None]).sum(0)
    if dst.data.shape_keys is None:
        dst.shape_key_add(name="Basis", from_mix=False)
    ref = np.empty(nd * 3)
    dst.data.shape_keys.reference_key.data.foreach_get("co", ref)
    for n in names:
        kb = dst.shape_key_add(name=n, from_mix=False)
        kb.data.foreach_set("co", (ref.reshape(-1, 3) + acc[n] @ inv.T).ravel())
        kb.value = 0.0
    return len(names)
