"""Anime nose surgery and redundant realistic anatomy removal on the baked MPFB `hm08` body.

Anime 3D characters do NOT model nasal cavities, nostril tubes, or bulbous alar wings. Instead, the
nose is a minimal sculpted wedge rising cleanly from a smooth cheek surface (roughly 1-2 transition
collar loops) with:
  1. Straight, narrow dorsal bridge from a shallow nasion.
  2. A crisp **downward-protruding tip** (下凸鼻尖) extending below the forward apex.
  3. A clean, flat underside shadow triangle meeting the philtrum with zero nostril holes.

This module runs AFTER `bake_shape_keys(human, keep=tuple(X.SHAPES))` and helper-geometry removal,
and BEFORE `layered_toon_normals` / `ink.write`, preserving all 19 FACS shape keys (interpolating
shape-key deltas on any newly created cap vertices and shifting all keys by Basis displacements).
"""
from __future__ import annotations

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

FACET_GROUP = "detective-facets"
UNDER_ATTR = "anime_nose_under"

DEFAULT_SPEC = {
    # Nose wedge profile (metres, world space: front = -Y, up = +Z)
    "bridge_half_w": 0.0024,      # narrow dorsal ridge half-width (2.4 mm)
    "collar_half_w": 0.0100,      # outer edge of the ~2-ring smooth cheek transition (10.0 mm)
    "tip_protrude": 0.0012,       # forward push of the bridge apex (-Y)
    "tip_drop_z": 0.0046,         # downward protrusion below the apex (下凸高度, 4.6 mm)
    "tip_drop_y": 0.0012,         # slight inward tuck from apex to downward tip (1.2 mm)
    "nasion_lift_y": -0.0006,     # shallow nasion (avoid deep realistic glabellar shadow)
    "wing_flatten": 0.88,         # flatten bulbous realistic alar wings into smooth cheek plane
    "under_flat": 0.90,           # flatten underside triangle plane for crisp cel-shadow
    "under_normal": (0.0, -0.35, -0.94),  # uniform custom normal on the underside shadow triangle
    # Deep interior geometry pruning
    "prune_deep_mouth": True,
    "mouth_vestibule_depth": 0.015,  # keep 15 mm oral vestibule behind mouth corners for jaw_open
}


def _smoothstep(a: float, b: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - a) / (b - a))) if abs(b - a) > 1e-9 else (1.0 if x >= b else 0.0)
    return t * t * (3.0 - 2.0 * t)


def nose_landmarks(body, eye_z: float, chin_z: float) -> dict:
    """Locate midsagittal nose landmarks (sellion, tip, subnasale, mouth_corner_y) in world space."""
    mw = body.matrix_world
    co = np.array([tuple(mw @ v.co) for v in body.data.vertices])
    h = max(eye_z - chin_z, 0.08)

    mid = (np.abs(co[:, 0]) < 0.0045) & (co[:, 2] > chin_z + 0.30 * h) & (co[:, 2] < eye_z + 0.012) & (co[:, 1] < -0.10)
    mid_pts = co[mid]
    tip = mid_pts[np.argmin(mid_pts[:, 1])]

    sel_mask = mid & (co[:, 2] > tip[2] + 0.016) & (co[:, 2] < eye_z + 0.008)
    sel_pts = co[sel_mask]
    sellion = sel_pts[np.argmax(sel_pts[:, 1])] if len(sel_pts) else np.array([0.0, tip[1] + 0.018, eye_z])

    sub_mask = mid & (co[:, 2] < tip[2] - 0.006) & (co[:, 2] > tip[2] - 0.024)
    sub_pts = co[sub_mask]
    subnasale = sub_pts[np.argmax(sub_pts[:, 1])] if len(sub_pts) else np.array([0.0, tip[1] + 0.015, tip[2] - 0.013])

    mouth_z = subnasale[2] - 0.017
    mc_mask = (np.abs(co[:, 0]) > 0.018) & (np.abs(co[:, 0]) < 0.032) & (np.abs(co[:, 2] - mouth_z) < 0.008) & (co[:, 1] < -0.10)
    mouth_corner_y = float(np.percentile(co[mc_mask, 1], 30)) if mc_mask.any() else float(subnasale[1] + 0.018)

    return {
        "tip": Vector(tip),
        "sellion": Vector(sellion),
        "subnasale": Vector(subnasale),
        "eye_z": float(eye_z),
        "chin_z": float(chin_z),
        "mouth_corner_y": mouth_corner_y,
    }


def _build_bvh(faces, mw):
    v_map = {}
    bvh_verts, bvh_polys = [], []
    for f in faces:
        poly = []
        for v in f.verts:
            idx = v_map.get(v.index)
            if idx is None:
                idx = len(bvh_verts)
                v_map[v.index] = idx
                bvh_verts.append(mw @ v.co)
            poly.append(idx)
        bvh_polys.append(poly)
    return BVHTree.FromPolygons(bvh_verts, bvh_polys)


def _cap_boundary_loop(bm, loop_verts, sk_layers, deform_layer, uv_layer, head_gid: int,
                       target_co: Vector | None = None) -> tuple[int, object | None]:
    """Close a simple boundary loop with a single flat fan cap, interpolating all shape keys,
    deform weights, and UVs from the loop vertices so FACS expressions never tear."""
    if len(loop_verts) < 3:
        return 0, None
    center_co = target_co.copy() if target_co is not None else sum((v.co for v in loop_verts), Vector()) / len(loop_verts)
    v_cap = bm.verts.new(center_co)

    for sk in sk_layers:
        if sk.name == "Basis":
            v_cap[sk] = center_co
        else:
            avg_delta = sum((v[sk] - v.co for v in loop_verts), Vector()) / len(loop_verts)
            v_cap[sk] = center_co + avg_delta

    if deform_layer is not None:
        w_acc: dict[int, float] = {}
        for v in loop_verts:
            for gid, w in v[deform_layer].items():
                w_acc[gid] = w_acc.get(gid, 0.0) + w
        if w_acc:
            inv = 1.0 / len(loop_verts)
            for gid, w in w_acc.items():
                v_cap[deform_layer][gid] = w * inv
        elif head_gid >= 0:
            v_cap[deform_layer][head_gid] = 1.0

    uv_acc = Vector((0.0, 0.0))
    uv_n = 0
    vert_uv = {}
    if uv_layer is not None:
        for v in loop_verts:
            for l in v.link_loops:
                vert_uv[v] = l[uv_layer].uv.copy()
                uv_acc += l[uv_layer].uv
                uv_n += 1
                break
    cap_uv = uv_acc / max(uv_n, 1)

    loop_set = set(loop_verts)
    bedges = [e for e in bm.edges if e.is_boundary and e.verts[0] in loop_set and e.verts[1] in loop_set]
    created = 0
    for e in bedges:
        if not e.link_loops:
            continue
        adj_loop = e.link_loops[0]
        v1, v2 = adj_loop.vert, adj_loop.link_loop_next.vert
        try:
            f = bm.faces.new((v2, v1, v_cap))
        except ValueError:
            continue
        f.smooth = True
        if uv_layer is not None:
            for l in f.loops:
                if l.vert is v_cap:
                    l[uv_layer].uv = cap_uv
                elif l.vert in vert_uv:
                    l[uv_layer].uv = vert_uv[l.vert]
        created += 1
    return created, v_cap


def _boundary_components(bm, candidate_verts):
    """Group boundary edges touching `candidate_verts` into connected vertex loops."""
    cset = set(candidate_verts)
    bedges = [e for e in bm.edges if e.is_boundary and (e.verts[0] in cset or e.verts[1] in cset)]
    adj: dict = {}
    for e in bedges:
        a, b = e.verts[0], e.verts[1]
        adj.setdefault(a, []).append(b)
        adj.setdefault(b, []).append(a)
    seen, comps = set(), []
    for v in adj:
        if v in seen:
            continue
        stack, comp = [v], []
        seen.add(v)
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for nb in adj.get(cur, ()):
                if nb not in seen:
                    seen.add(nb)
                    stack.append(nb)
        comps.append(comp)
    return comps


def remove_nasal_cavities(body, lm: dict) -> dict:
    """Physically delete the realistic nostril/nasal cavity tubes and cap them flat.
    Returns counts of deleted faces, deleted verts, and cap faces created."""
    mw = body.matrix_world
    mwi = mw.inverted()
    rot = mw.to_3x3()
    tip, sub = lm["tip"], lm["subnasale"]

    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    bm.normal_update()

    # Local BVH covering the nose region (~350 faces, <1 ms)
    roi_faces = []
    for f in bm.faces:
        fc = mw @ f.calc_center_median()
        if abs(fc.x) < 0.025 and sub.z - 0.012 < fc.z < tip.z + 0.025 and fc.y < sub.y + 0.015:
            roi_faces.append(f)
    bvh = _build_bvh(roi_faces, mw)

    # Identify all interior nasal cavity tube faces: inside the nostril box AND their outward
    # normal hits an opposing wall of the nostril pocket within 14 mm (outer skin faces open air).
    cavity_faces = set()
    for f in roi_faces:
        fc = mw @ f.calc_center_median()
        if not (0.0008 < abs(fc.x) < 0.0115 and sub.z - 0.002 < fc.z < tip.z + 0.005 and tip.y + 0.005 < fc.y < sub.y + 0.008):
            continue
        fn = (rot @ f.normal).normalized()
        hit, _, _, dist = bvh.ray_cast(fc + fn * 0.00025, fn, 0.014)
        if hit is not None and dist < 0.0135:
            cavity_faces.add(f)

    # Close any ceiling/pocket faces surrounded by cavity faces inside the tube
    changed = True
    while changed:
        changed = False
        for f in roi_faces:
            if f in cavity_faces:
                continue
            fc = mw @ f.calc_center_median()
            if not (abs(fc.x) < 0.011 and sub.z - 0.001 < fc.z < tip.z + 0.005 and tip.y + 0.005 < fc.y < sub.y + 0.007):
                continue
            nbs = [g for e in f.edges for g in e.link_faces if g is not f]
            if nbs and sum(1 for g in nbs if g in cavity_faces) >= max(2, len(nbs) - 1):
                cavity_faces.add(f)
                changed = True

    if not cavity_faces:
        bm.free()
        return {"deleted_faces": 0, "deleted_verts": 0, "cap_faces": 0}

    rim_verts = {v for f in cavity_faces for v in f.verts if any(g not in cavity_faces for g in v.link_faces)}
    n_del_faces = len(cavity_faces)
    n_verts_before = len(bm.verts)
    bmesh.ops.delete(bm, geom=list(cavity_faces), context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    n_del_verts = n_verts_before - len(bm.verts)

    sk_layers = list(bm.verts.layers.shape.values())
    deform_layer = bm.verts.layers.deform.active
    uv_layer = bm.loops.layers.uv.active
    head_vg = body.vertex_groups.get("mixamorig:Head")
    head_gid = head_vg.index if head_vg is not None else -1

    valid_rim = [v for v in rim_verts if v.is_valid]
    comps = _boundary_components(bm, valid_rim)
    cap_faces = 0
    cap_verts = []
    for comp in comps:
        world_pts = [mw @ v.co for v in comp]
        cx = sum(p.x for p in world_pts) / len(world_pts)
        cy = sum(p.y for p in world_pts) / len(world_pts)
        cz = min(p.z for p in world_pts) + 0.15 * (max(p.z for p in world_pts) - min(p.z for p in world_pts))
        cap_co = mwi @ Vector((cx, cy, cz))
        nf, v_cap = _cap_boundary_loop(bm, comp, sk_layers, deform_layer, uv_layer, head_gid, cap_co)
        cap_faces += nf
        if v_cap is not None:
            cap_verts.append(v_cap)

    # Gently relax the rim + cap vertices (3 passes) so the sealed underside is completely flat
    # and seamless with zero nostril dimple or shading crease (shifting shape keys in sync).
    smooth_set = [v for v in valid_rim if v.is_valid] + cap_verts
    for _ in range(3):
        updates = {}
        for v in smooth_set:
            nbs = [e.other_vert(v) for e in v.link_edges]
            if nbs:
                avg = sum((nb.co for nb in nbs), Vector()) / len(nbs)
                updates[v] = v.co.lerp(avg, 0.55) - v.co
        for v, delta in updates.items():
            v.co += delta
            for sk in sk_layers:
                v[sk] += delta

    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(body.data)
    body.data.update()
    bm.free()
    return {"deleted_faces": n_del_faces, "deleted_verts": n_del_verts, "cap_faces": cap_faces}


def prune_deep_mouth_bag(body, lm: dict, vestibule_depth: float = 0.015) -> dict:
    """Cut ONLY the interior deep realistic throat/mouth cavity behind `mouth_corner_y + vestibule_depth`,
    using an outward-normal self-hit raycast guard so outer jaw/neck skin is NEVER touched."""
    mw = body.matrix_world
    mwi = mw.inverted()
    rot = mw.to_3x3()
    cut_y = lm["mouth_corner_y"] + vestibule_depth
    chin_z, eye_z = lm["chin_z"], lm["eye_z"]

    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    bm.normal_update()

    # Build a head-only BVH to verify strict interior-ness of every candidate face
    head_faces = [f for f in bm.faces if (mw @ f.calc_center_median()).z > chin_z - 0.04]
    bvh = _build_bvh(head_faces, mw)

    def is_interior_cavity(f) -> bool:
        fc = mw @ f.calc_center_median()
        if not (abs(fc.x) < 0.043 and cut_y < fc.y < -0.042 and chin_z + 0.012 < fc.z < eye_z - 0.012):
            return False
        fn = (rot @ f.normal).normalized()
        # An interior mouth/throat wall's outward normal points INTO the cavity and hits the
        # opposing cavity wall within 75 mm; outer jaw/neck skin normals point into open air!
        hit, _, _, dist = bvh.ray_cast(fc + fn * 0.0005, fn, 0.075)
        return hit is not None and dist < 0.070

    # Seed strictly from deep interior throat faces (|x| < 0.025, y > cut_y + 0.015)
    seeds = [f for f in head_faces
             if is_interior_cavity(f) and abs((mw @ f.calc_center_median()).x) < 0.025
             and (mw @ f.calc_center_median()).y > cut_y + 0.015]
    if not seeds:
        bm.free()
        return {"deleted_faces": 0, "deleted_verts": 0, "cap_faces": 0}

    deep_faces = set(seeds)
    stack = list(seeds)
    while stack:
        f = stack.pop()
        for e in f.edges:
            for g in e.link_faces:
                if g not in deep_faces and is_interior_cavity(g):
                    deep_faces.add(g)
                    stack.append(g)

    rim_verts = {v for f in deep_faces for v in f.verts if any(g not in deep_faces for g in v.link_faces)}
    n_del_faces = len(deep_faces)
    n_verts_before = len(bm.verts)
    bmesh.ops.delete(bm, geom=list(deep_faces), context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    n_del_verts = n_verts_before - len(bm.verts)

    sk_layers = list(bm.verts.layers.shape.values())
    deform_layer = bm.verts.layers.deform.active
    uv_layer = bm.loops.layers.uv.active
    head_vg = body.vertex_groups.get("mixamorig:Head")
    head_gid = head_vg.index if head_vg is not None else -1

    valid_rim = [v for v in rim_verts if v.is_valid]
    comps = _boundary_components(bm, valid_rim)
    cap_faces = 0
    for comp in comps:
        world_pts = [mw @ v.co for v in comp]
        cx = sum(p.x for p in world_pts) / len(world_pts)
        cy = max(p.y for p in world_pts) + 0.002
        cz = sum(p.z for p in world_pts) / len(world_pts)
        nf, _ = _cap_boundary_loop(bm, comp, sk_layers, deform_layer, uv_layer, head_gid,
                                   mwi @ Vector((cx, cy, cz)))
        cap_faces += nf

    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(body.data)
    body.data.update()
    bm.free()
    return {"deleted_faces": n_del_faces, "deleted_verts": n_del_verts, "cap_faces": cap_faces}


def sculpt_anime_nose(body, lm: dict, spec: dict | None = None) -> dict:
    """Reshape ONLY the outer nose skin into a clean, minimal anime nose with a
    **downward-protruding tip (下凸结构)**, flattened alar wings (~2-ring cheek transition),
    crisp flat underside shadow triangle, and clean `detective-facets` weights + `anime_nose_under`
    face tag. Preserves all 19 FACS shape-key relative deltas."""
    cfg = {**DEFAULT_SPEC, **(spec or {})}
    me = body.data
    mw = body.matrix_world
    mwi = mw.inverted()
    n = len(me.vertices)

    basis_kb = me.shape_keys.reference_key if me.shape_keys is not None else None
    local_co = np.empty(n * 3, np.float64)
    (basis_kb.data if basis_kb is not None else me.vertices).foreach_get("co", local_co)
    local_co = local_co.reshape(n, 3)

    mw_np = np.array(mw, dtype=np.float64)
    mwi_np = np.array(mwi, dtype=np.float64)
    co = local_co @ mw_np[:3, :3].T + mw_np[:3, 3]
    orig_co = co.copy()

    # Build vertex normals in world space to guarantee we NEVER touch interior mouth-bag vertices
    vn = np.empty(n * 3, np.float64)
    me.vertex_normals.foreach_get("vector", vn)
    vn_w = vn.reshape(n, 3) @ mw_np[:3, :3].T

    sellion = lm["sellion"]
    tip = lm["tip"]
    sub = lm["subnasale"]

    # Strict front-skin Y cutoff: anything behind sub.y + 12 mm is interior mouth/skull, never outer nose!
    outer_y_max = float(sub.y + 0.012)

    # 1. Fit smooth reference cheek surface y_cheek(abs_x, z) from outer cheek & philtrum collar
    ref_mask = ((np.abs(co[:, 0]) > 0.020) & (np.abs(co[:, 0]) < 0.036)
                & (co[:, 2] > sub.z - 0.010) & (co[:, 2] < sellion.z + 0.004)
                & (co[:, 1] < outer_y_max + 0.006) & (vn_w[:, 1] < -0.15))
    phil_mask = ((np.abs(co[:, 0]) < 0.008) & (co[:, 2] < sub.z - 0.001)
                 & (co[:, 2] > sub.z - 0.010) & (co[:, 1] < outer_y_max) & (vn_w[:, 1] < -0.15))
    fit_pts = co[ref_mask | phil_mask]
    z0 = float(sub.z)
    A = np.c_[np.ones(len(fit_pts)), fit_pts[:, 0] ** 2, fit_pts[:, 2] - z0, (fit_pts[:, 2] - z0) ** 2]
    cheek_coef, *_ = np.linalg.lstsq(A, fit_pts[:, 1], rcond=None)

    def y_cheek_fn(ax, z):
        dz = z - z0
        return cheek_coef[0] + cheek_coef[1] * (ax ** 2) + cheek_coef[2] * dz + cheek_coef[3] * (dz ** 2)

    # 2. Continuous 4-segment midsagittal anime nose profile (x = 0):
    #    P0 (Nasion) -> P1 (Forward Apex) -> P2 (Downward-Protruding Tip / 下凸尖端) -> P3 (Subnasale)
    p0_z = float(sellion.z)
    p0_y = float(sellion.y + cfg["nasion_lift_y"])

    p1_z = float(tip.z + 0.0010)
    p1_y = float(tip.y - cfg["tip_protrude"])

    # Downward-protruding tip (下凸): crisp angular drop below P1
    p2_z = float(p1_z - cfg["tip_drop_z"])
    p2_y = float(p1_y + cfg["tip_drop_y"])

    p3_z = float(sub.z)
    p3_y = float(min(sub.y, y_cheek_fn(0.0, p3_z) - 0.0005))
    if p2_z < p3_z + 0.0045:
        p2_z = p3_z + 0.0045

    ridge_w = cfg["bridge_half_w"]
    collar_w = cfg["collar_half_w"]
    wing_flatten = cfg["wing_flatten"]
    under_flat = cfg["under_flat"]

    moved_count = 0
    for i in range(n):
        x, y, z = co[i]
        # Strictly outer facial skin only (never touch interior mouth/throat!)
        if y > outer_y_max or vn_w[i, 1] > 0.35:
            continue
        ax = abs(x)
        if ax > 0.026 or z < p3_z - 0.007 or z > p0_z + 0.007:
            continue

        yc = float(y_cheek_fn(ax, z))

        # --- Step A: Flatten realistic alar wings & nostril flares into the smooth cheek plane ---
        wz_wing = _smoothstep(p3_z - 0.005, p3_z + 0.001, z) * (1.0 - _smoothstep(p1_z + 0.002, p1_z + 0.011, z))
        wx_wing = _smoothstep(0.0050, 0.0095, ax) * (1.0 - _smoothstep(0.017, 0.025, ax))
        w_wing = wz_wing * wx_wing * wing_flatten
        if w_wing > 1e-4:
            if y < yc:
                y = y * (1.0 - w_wing) + yc * w_wing
            x = x * (1.0 - 0.12 * w_wing)

        # --- Step B: Continuous minimal anime nose wedge with downward-protruding tip (下凸) ---
        if p3_z - 0.003 <= z <= p0_z + 0.006 and ax < collar_w + 0.006:
            # Continuous profile y_mid(z), ridge width w_top(z), collar width w_col(z)
            if z >= p1_z:
                # Straight dorsal bridge P0 -> P1
                t = max(0.0, min(1.0, (z - p1_z) / max(p0_z - p1_z, 1e-5)))
                y_mid = p1_y + t * (p0_y - p1_y)
                w_top = ridge_w * (0.90 + 0.20 * t)
                w_col = collar_w * (0.95 + 0.12 * t)
                seg_blend = 0.88
            elif z >= p2_z:
                # Downward-protruding tip segment P1 -> P2 (下凸鼻尖)
                t = max(0.0, min(1.0, (p1_z - z) / max(p1_z - p2_z, 1e-5)))
                y_mid = p1_y + t * (p2_y - p1_y)
                w_top = ridge_w * (0.90 - 0.35 * t)
                w_col = collar_w * (0.95 - 0.18 * t)
                seg_blend = 0.90
            else:
                # Clean flat underside shadow triangle P2 -> P3 (smoothly tapers to philtrum at P3)
                t = max(0.0, min(1.0, (p2_z - z) / max(p2_z - p3_z, 1e-5)))
                y_mid = p2_y + t * (p3_y - p2_y)
                w_top = ridge_w * (0.55 * (1.0 - 0.70 * t))
                w_col = collar_w * (0.77 * (1.0 - 0.55 * t))
                seg_blend = under_flat * (1.0 - _smoothstep(p3_z, p3_z - 0.003, z))

            # Cross-section: crisp narrow dorsal ridge + ~2-ring wedge slope into smooth cheek
            if ax <= w_top:
                ridge_f = 1.0 - 0.08 * (ax / max(w_top, 1e-5))
            elif ax < w_col:
                s = (ax - w_top) / max(w_col - w_top, 1e-5)
                ridge_f = 0.92 * ((1.0 - s) ** 1.35)
            else:
                ridge_f = 0.0

            top_fade = 1.0 - _smoothstep(p0_z - 0.002, p0_z + 0.006, z)
            bot_fade = _smoothstep(p3_z - 0.003, p3_z + 0.0005, z)
            y_target = yc + (y_mid - yc) * ridge_f * top_fade * bot_fade
            blend = (1.0 - _smoothstep(w_col * 0.85, w_col + 0.005, ax)) * top_fade * bot_fade * seg_blend
            if blend > 1e-4:
                y = y * (1.0 - blend) + y_target * blend

        # Gently lower the apex-to-tip midline to accentuate the crisp downward-protruding tip (下凸)
        if ax < 0.0055 and p2_z - 0.0005 <= z <= p1_z + 0.0025 and y < p1_y + 0.006:
            wt_x = 1.0 - _smoothstep(0.0015, 0.0055, ax)
            wt_z = 1.0 - abs(z - (p1_z - 0.0015)) / 0.0040
            if wt_z > 0.0:
                z -= 0.0032 * wt_x * wt_z

        if abs(x - co[i, 0]) > 1e-6 or abs(y - co[i, 1]) > 1e-6 or abs(z - co[i, 2]) > 1e-6:
            co[i] = (x, y, z)
            moved_count += 1

    # 2 passes of gentle tangential smoothing strictly on the underside seam (z in [p3_z, p2_z])
    # to eliminate any quad-staircase bump along the sealed nostril rim while keeping the sharp tip
    adj_list = [[] for _ in range(n)]
    for e in me.edges:
        a, b = e.vertices[0], e.vertices[1]
        adj_list[a].append(b)
        adj_list[b].append(a)
    under_smooth_ids = [i for i in range(n)
                        if abs(co[i, 0]) < collar_w * 0.95
                        and p3_z - 0.001 <= co[i, 2] <= p2_z + 0.0005
                        and co[i, 1] < outer_y_max and vn_w[i, 1] <= 0.35]
    for _ in range(2):
        upd = {}
        for i in under_smooth_ids:
            nbs = adj_list[i]
            if nbs:
                avg = co[nbs].mean(axis=0)
                # Keep midline X symmetric and preserve the sharp tip peak
                w_s = 0.45 * _smoothstep(0.0012, 0.0045, abs(co[i, 0]))
                if w_s > 0.05:
                    upd[i] = co[i] * (1.0 - w_s) + avg * w_s
        for i, val in upd.items():
            co[i] = val

    # Write Basis + shift all FACS shape keys by the exact same Basis delta
    new_local = co @ mwi_np[:3, :3].T + mwi_np[:3, 3]
    delta_local = new_local - local_co

    if me.shape_keys is not None:
        tmp = np.empty(n * 3, np.float64)
        for kb in me.shape_keys.key_blocks:
            kb.data.foreach_get("co", tmp)
            kb.data.foreach_set("co", tmp + delta_local.ravel())
    me.vertices.foreach_set("co", new_local.ravel())
    me.update()

    # 3. Rebuild clean `detective-facets` weights strictly on the new anime nose ridge & underside
    fg = body.vertex_groups.get(FACET_GROUP) or body.vertex_groups.new(name=FACET_GROUP)
    nose_box_ids = [i for i in range(n)
                    if abs(co[i, 0]) < 0.028 and p3_z - 0.010 < co[i, 2] < p0_z + 0.010 and co[i, 1] < outer_y_max]
    if nose_box_ids:
        fg.remove(nose_box_ids)

    facet_verts = 0
    for i in nose_box_ids:
        x, y, z = co[i]
        ax = abs(x)
        if z < p3_z - 0.0005 or z > p0_z + 0.001:
            continue
        w_x = 1.0 - _smoothstep(ridge_w * 0.9, collar_w * 0.72, ax)
        w_z = _smoothstep(p3_z - 0.0005, p3_z + 0.0015, z) * (1.0 - _smoothstep(p0_z - 0.006, p0_z + 0.001, z))
        w = w_x * w_z
        if w > 0.05:
            fg.add([i], float(w), "REPLACE")
            facet_verts += 1

    # 4. Tag the clean underside shadow triangle faces for uniform crisp toon-normal assignment
    attr = me.attributes.get(UNDER_ATTR)
    if attr is None:
        attr = me.attributes.new(UNDER_ATTR, "INT", "FACE")
    rot = mw.to_3x3()
    under_faces = 0
    for p in me.polygons:
        fc = mw @ p.center
        fn = (rot @ p.normal).normalized()
        is_u = (abs(fc.x) < collar_w * 0.80
                and p3_z - 0.0005 <= fc.z <= p2_z + 0.0010
                and fc.y < p3_y + 0.003
                and fn.z < -0.45)
        attr.data[p.index].value = 1 if is_u else 0
        if is_u:
            under_faces += 1
    me.update()

    max_disp_mm = float(np.linalg.norm(co - orig_co, axis=1).max() * 1000.0)
    return {
        "moved_verts": moved_count,
        "max_disp_mm": round(max_disp_mm, 2),
        "facet_verts": facet_verts,
        "under_faces": under_faces,
        "apex_z": round(p1_z, 4),
        "tip_drop_z": round(p2_z, 4),
        "subnasale_z": round(p3_z, 4),
    }


def rebuild_anime_nose(body, eye_z: float, chin_z: float, spec: dict | None = None) -> dict:
    """Full nose surgery & redundant cavity pruning pipeline:
      1. Cut realistic nasal cavities / nostril tubes and cap flat (interpolating FACS keys).
      2. Optionally prune the deep 105 mm realistic throat/mouth bag (keeping oral vestibule).
      3. Sculpt the minimal anime nose with downward-protruding tip (下凸结构) & flat alar wings.
    """
    cfg = {**DEFAULT_SPEC, **(spec or {})}
    lm = nose_landmarks(body, eye_z, chin_z)
    nostril_rep = remove_nasal_cavities(body, lm)
    mouth_rep = prune_deep_mouth_bag(body, lm, cfg["mouth_vestibule_depth"]) if cfg["prune_deep_mouth"] else {
        "deleted_faces": 0, "deleted_verts": 0, "cap_faces": 0
    }
    lm2 = nose_landmarks(body, eye_z, chin_z)
    sculpt_rep = sculpt_anime_nose(body, lm2, cfg)
    return {"nostrils": nostril_rep, "deep_mouth": mouth_rep, "nose": sculpt_rep}
