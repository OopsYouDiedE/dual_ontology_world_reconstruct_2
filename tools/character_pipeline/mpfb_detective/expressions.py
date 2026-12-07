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


def calibrate_blink(body, eye_centres, side_sign, target_gap=-0.0004, limits=(0.6, 2.6)):
    """Scale blink_l/r (and the lid-follow keys) so the upper and lower lid margins meet.

    eye_centres: {"L": world centre, "R": ...}. Uses the open boundary (lid margin) of the body near
    each eye: upper / lower margin = boundary vertices above / below the eye centre, central 40 %."""
    import bmesh
    mw = np.array(body.matrix_world)
    bm = bmesh.new()
    bm.from_mesh(body.data)
    boundary = np.array([v.is_boundary for v in bm.verts])
    bm.free()
    co = np.empty(len(body.data.vertices) * 3)
    body.data.shape_keys.reference_key.data.foreach_get("co", co)
    co = co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3]
    out = {}
    for side, (blink, look) in BLINK_KEYS.items():
        c = np.asarray(eye_centres[side], float)
        near = boundary & (np.linalg.norm(co - c, axis=1) < 0.03)
        if near.sum() < 8:
            raise RuntimeError(f"no lid margin found around the {side} eye")
        idx = np.flatnonzero(near)
        width = co[idx, 0].max() - co[idx, 0].min()
        central = idx[np.abs(co[idx, 0] - c[0]) < 0.2 * width]
        up = central[co[central, 2] > c[2]]
        lo = central[co[central, 2] <= c[2]]
        d = _key_delta(body, blink) @ mw[:3, :3].T
        gap0 = co[up, 2].mean() - co[lo, 2].mean()
        closing = d[lo, 2].mean() - d[up, 2].mean()  # how much the key closes the gap at weight 1
        s = float(np.clip((gap0 - target_gap) / max(closing, 1e-6), *limits))
        scale_key(body, blink, s)
        scale_key(body, look, s)
        out[side] = {"gap_mm": round(gap0 * 1000, 2), "closing_mm": round(closing * 1000, 2), "scale": round(s, 3)}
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
