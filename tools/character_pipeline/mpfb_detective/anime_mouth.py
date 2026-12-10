"""Anime mouth & perioral sculpting on the baked MPFB `hm08` body (Track 6 — B3 Ultra-Flat).

Replaces realistic thick protruding lips, deep philtrum groove, sunken modiolus corner pits,
vermilion border step, corner hooks, and deep mentolabial sulcus with a clean, ultra-flat,
taut anime mouth plane matching the reference clay wireframe (`image_d1a21f.jpg`):
  * Fits a single C1-smooth perioral target surface Y_flat(x, z) directly to the immediate
    perioral cheek collar (zero side bulge, zero upper-lip step, zero lower-lip pocket).
  * Smoothly flattens realistic lip pillows & fills philtrum/sulcus/corner pits.
  * Eliminates mouth-corner droop hooks via uniform, kink-free Z alignment & multi-pass
    perioral Laplacian smoothing.
  * Post-smoothing hard guard pushes ALL non-forward-facing slit/inner-oral vertices behind
    Y_flat(x, z) so nothing can ever poke through, while preserving all 19 FACS shape keys.
"""
from __future__ import annotations

import bpy
import numpy as np

DEFAULT_SPEC = {
    "width_scale": 0.92,       # refined anime mouth width
    "corner_lift_z": 0.0006,   # gentle corner alignment (zero droop hooks)
    "lip_press": 0.92,         # B3: smooth flat anime lip plane without hard upper-border shelf
    "lip_z_thin": 0.16,        # smooth vertical vermilion thinning without corner pinch
    "philtrum_fill": 0.90,     # fill recessed philtrum groove cleanly
    "sulcus_fill": 0.88,       # smooth deep mentolabial crease under lower lip
    "corner_fill": 1.0,        # fill sunken modiolus pits outside mouth corners
    "lower_lip_tuck": 0.0006,  # subtle 0.6 mm anime lower-lip tuck (smooth ramp, zero step)
}


def _smoothstep(a: float, b: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - a) / (b - a))) if abs(b - a) > 1e-9 else (1.0 if x >= b else 0.0)
    return t * t * (3.0 - 2.0 * t)


def sculpt_anime_mouth(body, chin_z: float, subnasale_z: float | None = None, spec: dict | None = None) -> dict:
    """Safely reshape the realistic MPFB mouth into an ultra-flat anime mouth while preserving all 19 FACS keys."""
    cfg = {**DEFAULT_SPEC, **(spec or {})}
    me = body.data
    mw = body.matrix_world
    mwi = mw.inverted()
    n = len(me.vertices)

    lips_vg = body.vertex_groups.get("lips")
    if lips_vg is None:
        return {"skipped": "no_lips_group"}

    lips_w = np.zeros(n, dtype=np.float64)
    for v in me.vertices:
        for g in v.groups:
            if g.group == lips_vg.index:
                lips_w[v.index] = g.weight
                break

    basis_kb = me.shape_keys.reference_key if me.shape_keys is not None else None
    local_co = np.empty(n * 3, dtype=np.float64)
    (basis_kb.data if basis_kb is not None else me.vertices).foreach_get("co", local_co)
    local_co = local_co.reshape(n, 3)

    mw_np = np.array(mw, dtype=np.float64)
    mwi_np = np.array(mwi, dtype=np.float64)
    co = local_co @ mw_np[:3, :3].T + mw_np[:3, 3]
    orig_co = co.copy()

    vn = np.empty(n * 3, dtype=np.float64)
    me.vertex_normals.foreach_get("vector", vn)
    vn_w = vn.reshape(n, 3) @ mw_np[:3, :3].T

    # Outer visible lip vertices (forward-facing only)
    lip_mask = (lips_w > 0.35) & (vn_w[:, 1] < -0.35)
    lip_pts = co[lip_mask]
    if len(lip_pts) < 12:
        return {"skipped": "too_few_lip_verts"}

    mouth_half = float(np.abs(lip_pts[:, 0]).max())
    lip_front_y = float(lip_pts[:, 1].min())
    outer_pts = lip_pts[np.abs(lip_pts[:, 0]) > 0.75 * mouth_half]
    z_slit = float(outer_pts[:, 2].mean()) if len(outer_pts) else float(lip_pts[:, 2].mean())
    z_lip_top = float(lip_pts[:, 2].max())
    z_lip_bot = float(lip_pts[:, 2].min())
    if subnasale_z is None:
        subnasale_z = z_lip_top + 0.011

    slit_band = lip_pts[np.abs(lip_pts[:, 2] - z_slit) < 0.002]
    y_slit_mid = float(np.median(slit_band[:, 1])) if len(slit_band) else (lip_front_y + 0.0015)

    # Fit smooth curved cheek-collar surface Y_collar(x, z) = c0 + c_x2 * x^2 + c_z * (z - z_slit)
    # Strictly on immediate perioral skin so side cheeks NEVER bulge out.
    collar = (
        (lips_w < 0.05)
        & (vn_w[:, 1] < -0.35)
        & (co[:, 1] < lip_front_y + 0.018)
        & (co[:, 2] > z_lip_bot - 0.009)
        & (co[:, 2] < z_lip_top + 0.009)
        & (np.abs(co[:, 0]) > mouth_half + 0.002)
        & (np.abs(co[:, 0]) < mouth_half + 0.016)
    )
    if collar.sum() >= 6:
        pts_c = co[collar]
        A = np.c_[np.ones(len(pts_c)), pts_c[:, 0] ** 2, pts_c[:, 2] - z_slit]
        coef, *_ = np.linalg.lstsq(A, pts_c[:, 1], rcond=None)
        y_collar_mid = float(coef[0])
        c_x2 = float(max(0.0, min(coef[1], 18.0)))
        c_z = float(max(-0.22, min(coef[2], 0.22)))
    else:
        y_collar_mid = y_slit_mid + 0.0020
        c_x2 = 8.0
        c_z = 0.05

    # Unified, C1-smooth perioral target surface Y_flat(x, z):
    # Anchored gently ahead of the collar plane (without pushing behind the slit seam)
    # so the entire mouth region merges seamlessly into the cheek/chin plane.
    y_slit_flat = max(y_slit_mid + 0.0005, min(y_collar_mid - 0.0008, y_slit_mid + 0.0026))

    def y_flat(ax: float, z: float) -> float:
        wrap_x = c_x2 * (ax ** 2)
        y_collar_plane = y_slit_flat + c_z * (z - z_slit) + wrap_x
        if z < z_slit:
            # Very subtle 0.6 mm anime lower-lip tuck that blends smoothly into the collar/chin plane
            t_tuck = _smoothstep(z_slit, z_slit - 0.005, z) * (1.0 - _smoothstep(z_slit - 0.007, chin_z + 0.010, z))
            return y_collar_plane + cfg["lower_lip_tuck"] * t_tuck
        return y_collar_plane

    outer_y_max = lip_front_y + 0.016
    moved = 0

    for i in range(n):
        x, y, z = co[i]
        ax = abs(x)
        if ax > mouth_half + 0.022 or z < chin_z + 0.005 or z > subnasale_z:
            continue
        if y > outer_y_max + 0.010:
            continue

        lw = float(lips_w[i])
        is_outer = (vn_w[i, 1] < -0.28) and (y < lip_front_y + 0.015)

        if is_outer:
            y_tgt = y_flat(ax, z)

            # Smooth spatial blend weight across the entire perioral zone (no hard lw boundary!)
            w_x = 1.0 - _smoothstep(mouth_half * 0.72, mouth_half + 0.016, ax)
            w_z = _smoothstep(chin_z + 0.008, chin_z + 0.018, z) * (1.0 - _smoothstep(subnasale_z - 0.004, subnasale_z, z))
            w_zone_y = max(lw * cfg["lip_press"], w_x * w_z * 0.90)

            if y < y_tgt:
                dy = (y_tgt - y) * max(w_zone_y, lw * cfg["lip_press"])
            else:
                w_fill = w_x * w_z * max(cfg["philtrum_fill"], cfg["sulcus_fill"], cfg["corner_fill"])
                dy = (y_tgt - y) * min(1.0, w_fill)

            dy = float(np.clip(dy, -0.0025, 0.0045))
            y += dy

            # Smooth, kink-free vertical vermilion thinning toward z_slit
            if lw > 0.05:
                dz_slit = z - z_slit
                if abs(dz_slit) > 0.0005:
                    w_thin = lw * (1.0 - _smoothstep(mouth_half * 0.50, mouth_half + 0.005, ax))
                    z -= dz_slit * cfg.get("lip_z_thin", 0.16) * w_thin

        # Uniform width narrowing & gentle corner lift (applies to both outer & inner slit)
        if lw > 0.04 or (ax < mouth_half + 0.008 and z_lip_bot - 0.004 < z < z_lip_top + 0.004):
            w_w = max(
                lw,
                (1.0 - _smoothstep(mouth_half * 0.80, mouth_half + 0.008, ax))
                * (1.0 - _smoothstep(0.004, 0.009, abs(z - z_slit))),
            )
            x = x * (1.0 - (1.0 - cfg["width_scale"]) * w_w)
            w_corner = _smoothstep(0.004, mouth_half * 0.95, ax) * (1.0 - _smoothstep(mouth_half * 0.95, mouth_half + 0.012, ax))
            z = z + cfg["corner_lift_z"] * w_corner * (1.0 - _smoothstep(0.004, 0.011, abs(z - z_slit)))

        if abs(x - co[i, 0]) > 1e-6 or abs(y - co[i, 1]) > 1e-6 or abs(z - co[i, 2]) > 1e-6:
            co[i] = (x, y, z)
            moved += 1

    # Multi-pass Y-only Laplacian smoothing across the ENTIRE perioral zone (including vermilion border!)
    adj_list = [[] for _ in range(n)]
    for e in me.edges:
        a, b = e.vertices[0], e.vertices[1]
        adj_list[a].append(b)
        adj_list[b].append(a)

    smooth_y_ids = [
        i for i in range(n)
        if abs(co[i, 0]) < mouth_half + 0.016
        and chin_z + 0.008 < co[i, 2] < subnasale_z - 0.001
        and vn_w[i, 1] < -0.32
        and co[i, 1] < lip_front_y + 0.016
    ]
    for _ in range(10):
        upd = {}
        for i in smooth_y_ids:
            nbs = [nb for nb in adj_list[i] if vn_w[nb, 1] < -0.28]
            if nbs:
                avg_y = float(np.mean([co[nb, 1] for nb in nbs]))
                upd[i] = co[i, 1] * 0.45 + avg_y * 0.55
        for i, ny in upd.items():
            co[i, 1] = ny

    # Gentle 4-pass Z-only smoothing on perioral skin outside the immediate slit centerline
    smooth_z_ids = [
        i for i in smooth_y_ids
        if abs(co[i, 2] - z_slit) > 0.0008 or abs(co[i, 0]) > mouth_half * 0.85
    ]
    for _ in range(4):
        upd_z = {}
        for i in smooth_z_ids:
            nbs = [nb for nb in adj_list[i] if vn_w[nb, 1] < -0.28]
            if nbs:
                avg_z = float(np.mean([co[nb, 2] for nb in nbs]))
                upd_z[i] = co[i, 2] * 0.65 + avg_z * 0.35
        for i, nz in upd_z.items():
            co[i, 2] = nz

    # Post-smoothing hard anti-poke-through guard:
    # Push ALL non-forward-facing slit/inner-oral vertices (regardless of original Y!)
    # at least 1.6 mm behind y_flat(ax, z) so nothing can ever poke through the flattened outer skin.
    for i in range(n):
        x, y, z = co[i]
        ax = abs(x)
        if ax < mouth_half + 0.012 and z_lip_bot - 0.006 < z < z_lip_top + 0.006:
            if vn_w[i, 1] >= -0.28:
                y_safe = y_flat(ax, z) + 0.0016
                if co[i, 1] < y_safe:
                    co[i, 1] = y_safe

    new_local = co @ mwi_np[:3, :3].T + mwi_np[:3, 3]
    delta_local = new_local - local_co

    if me.shape_keys is not None:
        tmp = np.empty(n * 3, dtype=np.float64)
        for kb in me.shape_keys.key_blocks:
            kb.data.foreach_get("co", tmp)
            kb.data.foreach_set("co", tmp + delta_local.ravel())
    me.vertices.foreach_set("co", new_local.ravel())
    me.update()

    max_disp_mm = float(np.linalg.norm(co - orig_co, axis=1).max() * 1000.0)
    return {
        "moved_verts": moved,
        "max_disp_mm": round(max_disp_mm, 2),
        "new_mouth_width_mm": round(float(np.abs(co[lip_mask, 0]).max() * 2000.0), 2),
    }
