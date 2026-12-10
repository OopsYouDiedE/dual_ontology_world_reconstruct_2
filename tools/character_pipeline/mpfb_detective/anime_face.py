"""Anime face fit for MPFB humans: flat cheeks, a high-gonion straight V jaw, a small sharp nose, a
minimal mouth, narrower male eyes with shallow sockets, wider upper temples and a lower crown.

User spec 2026-12-08 (detective face review against the reference head topology):

* Flat Anime Cheek: the hollow under the cheekbone, the nasolabial fold and the mouth-corner bulges
  are pulled to a smooth fitted cheek surface: one clean, slightly convex plane from under the eye to
  the jaw; no pits, no puffy cheek.
* High Gonion & Crisp V-Jaw: the jaw angle rises to about the mouth corners and comes in a little;
  from it a clean straight line runs to the chin, whose bottom keeps a small rounded width (no
  needle). The jaw bottom line (under the ear to the chin) is one taut rising straight line in side
  view: nothing below it, no double chin.
* Sharp Anime Nose: alar wings narrowed toward X = 0 and flattened; the bridge straight, a little
  narrower and forward: straight bridge -> pointed tip -> crisp base angle.
* Minimal Anime Mouth: lip eversion pressed flat into a tight slit (upper lip a little ahead of the
  lower one, a slight hollow under the lower lip).
* Male eyes: the opening a little wider and lower, the upper lid almost level; the deep realistic
  socket made shallower so hard cel shading leaves no dirty shadow around the eye.
* Head: the sides above the temples a little wider, the crown a little lower (no "egg" in front view).

The fit is one shape key (`KEY_NAME`) on top of the MPFB target mix, computed from MPFB's landmarks
(sculpt.landmarks plus the mouth corners and the neck) so it follows the sliders; run it before the
facet sculpt and the bake. The jawline band (border + underside) is stored as the vertex group
`GROUP_NAME`: the toon normals keep their edge there and the zoned ink draws the jawline.

Deformation (MPFB world space: Z up, the face looks along -Y, the character's left is +X):
1. Jaw: two soft-constrained biharmonic solves on the displacement. First the jaw underside is pinned
   to the plane z = P(y) through the menton and the target gonion (the side-view line); the jaw-side
   band that hangs below the plane folds onto it. Then every jaw slice is scaled in X so its
   front-view half-width follows the V from the gonion to the rounded chin. Lips, nose, eyes, ears,
   the neck below and the back of the head are fixed; the cheeks and the throat in between follow.
2. Cheek: a low-order surface r = R(theta, z) (cylindrical about the head axis) is fitted to the cheek;
   hollows are filled and bumps pulled toward it (bounded), plus a small convex bias.
3. Local: alar wings, bridge line, lip membrane, eye opening, socket fill, temples and crown.

Pure numpy (Blender's Python has no scipy); the Blender layer is `add_anime_face_key`.
"""
from __future__ import annotations

import numpy as np

from . import sculpt as S

KEY_NAME = "detective-anime-face"
GROUP_NAME = "detective-jawline"

DEFAULT_SPEC = {
    "strength": 1.0,
    # User review 2026-12-08 (round 2): the chin read long and pointed with a slight forward jut, and
    # the eye -> mouth span long. A shorter lower third comes first, the jaw is fitted onto it.
    "proportion": {
        # The build re-solves 7.5 heads afterwards by scaling the whole head up (vert/horiz/depth), so
        # these are sized for ratios to the head height, not millimetres: the final eye -> mouth
        # corner span ends below the base's share and the chin ~10 % shorter without cramping.
        "nose_lift": 0.0035,    # m: lower nose (subnasale & tip) up slightly
        "chin_lift": 0.0085,    # m: the chin tip (menton) up cleanly
        "mouth_raise": 0.0055,  # m: the lips up gently
        "chin_back": 0.0020,    # m: the chin front back subtly
    },
    "jaw": {
        "gonion_z": 0.010,      # m above the mouth-corner height: sleek anime gonion
        "line_z": 0.002,        # m above the mouth-corner height: back end of the side-view jaw line
        "gonion_y": 0.004,      # m behind the ear's front edge
        "gonion_narrow": 0.90,  # gonion half-width / the current face half-width at that height
        "chin_half": 0.0225,    # m: clean anime chin V-width (never narrower than mouth!)
        "chin_round": 0.0105,   # m: smooth rounded chin bottom (xC - rc = 12 mm, zero witch-needle)
        "neck_reach": 0.07,     # m: the neck top stretches up with the lifted underside over this height
        "fold": 0.14,           # gentle jaw-side fold without carving a pinch
        "corner": 0.0140,       # m: smooth transition at gonion
        # Round 2: the jaw angle no longer drags the neck top in (a crumpled shadow under it).
        "relax": 0.85,           # share of the V narrowing dropped at the inner jaw angle below the ear
        "neck_hold": 0.6,       # weight holding the neck top's X while the jaw narrows above it
        "angle_blend": 0.022,   # m: the straight line hands over to the natural jaw angle over this
        "neck_near": (1.08, 1.45),  # neck-ellipse radii (top view): full relax inside, none outside
        "band": 0.012,          # m: depth of the lifted jaw-border band behind the neck's front
    },
    "cheek": {"fill": 0.0085, "pull": 0.0035, "bias": 0.0020},
    "nose": {"wing_narrow": 0.18, "wing_back": 0.0008, "bridge_forward": 0.0008, "tip_forward": 0.0006},
    "mouth": {"flatten": 0.0, "upper_ahead": 0.0010, "under_lip": 0.0002},
    "eyes": {"widen": 1.20, "squash": 0.86, "lid_flat": 0.0030, "socket_fill": 0.88,
             "socket_max": 0.0065, "brow_soften": 0.0025,
             "outer_extend": 0.0026, "outer_lift": 0.0004},
    # crown_down shortens the head too, which the 7.5-head solve answers by enlarging the face: kept small.
    "skull": {"temple_out": 0.0075, "crown_down": 0.0055, "forehead_round": 0.0030},
}

smoothstep = S.smoothstep


def _merge(spec):
    out = {k: (dict(v) if isinstance(v, dict) else v) for k, v in DEFAULT_SPEC.items()}
    for k, v in (spec or {}).items():
        if isinstance(v, dict) and isinstance(out.get(k), dict):
            out[k].update(v)
        else:
            out[k] = v
    return out


def _smin(a, b, k):
    return np.minimum(a, b) - k * np.log1p(np.exp(-np.abs(a - b) / max(k, 1e-12)))


# ---------------------------------------------------------------------------------------------
# Biharmonic soft-constraint solver
# ---------------------------------------------------------------------------------------------
class Laplacian:
    """Cotangent Laplacian L (positive semidefinite) and the bi-Laplacian K = L A^-1 L on a mesh."""

    def __init__(self, P, T):
        n = len(P)
        self.n = n
        self.edges, self.w = S.cotan_edges(P, T)
        _, farea = S.vertex_normals(P, T)
        self.area = np.maximum(S.vertex_areas(n, T, farea), 1e-12)
        self.i, self.j = self.edges[:, 0], self.edges[:, 1]
        i, j, w = self.i, self.j, self.w
        self.deg = np.bincount(i, weights=w, minlength=n) + np.bincount(j, weights=w, minlength=n)
        self.kdiag = (self.deg ** 2 / self.area + np.bincount(i, weights=w ** 2 / self.area[j], minlength=n)
                      + np.bincount(j, weights=w ** 2 / self.area[i], minlength=n))

    def L(self, x):
        wd = self.w * (x[self.i] - x[self.j])
        return np.bincount(self.i, weights=wd, minlength=self.n) - np.bincount(self.j, weights=wd, minlength=self.n)

    def K(self, x):
        return self.L(self.L(x) / self.area)


def _pcg(A, b, x, diag, iters, tol):
    r = b - A(x)
    z = r / diag
    p = z.copy()
    rz = float(r @ z)
    nb = max(float(np.linalg.norm(b)), 1e-30)
    k = 0
    for k in range(iters):
        if np.linalg.norm(r) < tol * nb:
            break
        ap = A(p)
        a = rz / max(float(p @ ap), 1e-300)
        x = x + a * p
        r = r - a * ap
        z = r / diag
        rz_new = float(r @ z)
        p = z + (rz_new / rz) * p
        rz = rz_new
    return x, k


def solve_soft(op, free, weight, target, alpha=25.0, iters=5000, tol=1e-6):
    """argmin_d  d^T K d + sum_i W_i (d_i - target_i)^2 over the free vertices, d = 0 elsewhere.
    One coordinate; weight (n,) 0 = unconstrained. Returns (d (n,), iterations)."""
    F = np.flatnonzero(free)
    out = np.zeros(op.n)
    if len(F) == 0 or not np.any(weight[F] > 0):
        return out, 0
    W = alpha * float(np.median(op.kdiag[F])) * weight

    def A(v):
        y = np.zeros(op.n)
        y[F] = v
        return op.K(y)[F] + W[F] * v

    v, k = _pcg(A, (W * target)[F], np.zeros(len(F)), op.kdiag[F] + W[F], iters, tol)
    out[F] = v
    return out, k


def solve_one_way(op, free, weight, target, allowed, rounds=4, tol=2e-4, **kw):
    """solve_soft whose result may only move along `allowed` (n,) = +1 / -1 (0 = either way): the
    biharmonic plate overshoots past clamped features (a lifted jaw would push the chin down); every
    vertex that moves the wrong way by more than `tol` is pinned in place and the solve repeated."""
    w, tg = weight.copy(), target.copy()
    pinned = np.zeros(op.n, bool)
    d, k = solve_soft(op, free, w, tg, **kw)
    for _ in range(rounds):
        bad = free & (allowed != 0) & (d * allowed < -tol) & ~pinned
        if not bad.any():
            break
        pinned |= bad
        w[pinned] = np.maximum(w[pinned], 1.0)
        tg[pinned] = 0.0
        d, k = solve_soft(op, free, w, tg, **kw)
    return d, int(pinned.sum())


# ---------------------------------------------------------------------------------------------
# Landmarks
# ---------------------------------------------------------------------------------------------
def face_landmarks(P, N, masks):
    """sculpt.landmarks plus the mouth corners, the skull top, the nose region and the neck ellipse."""
    lm = S.landmarks(P, N, masks)
    body = masks["body"]
    lp = P[masks["lips"] & body]
    corners = []
    for s in (1, -1):
        side = lp[lp[:, 0] * s > 0]
        corners.append(side[np.argmax(np.abs(side[:, 0]))])
    corners = np.array(corners)
    lm["mouth_corner"] = corners
    lm["mouth_corner_z"] = float(corners[:, 2].mean())
    lm["mouth_corner_y"] = float(corners[:, 1].mean())
    lm["top_z"] = float(P[body, 2].max())
    sub, sel = lm["subnasale"], lm["sellion"]
    ax = np.abs(P[:, 0])
    lm["nose_mask"] = (body & (ax < 0.024) & (P[:, 2] > sub[2] - 0.006) & (P[:, 2] < sel[2] + 0.004)
                       & (P[:, 1] < sub[1] + 0.014))
    zn = lm["menton"][2] - 0.025
    sl = P[body & ~masks["ears"] & (np.abs(P[:, 2] - zn) < 0.004)]
    yc = 0.5 * (sl[:, 1].min() + sl[:, 1].max())
    front = sl[sl[:, 1] < yc]
    lm["neck"] = {"z": float(zn), "yc": float(yc), "ay": float(0.5 * (sl[:, 1].max() - sl[:, 1].min())),
                  "ax": float(np.abs(front[:, 0]).max())}
    return lm


def front_halfwidth(P, edges, sel, levels):
    """Front-view half-width (max |x|) of the edges inside `sel`, at each height in `levels`."""
    e = edges[sel[edges].all(1)]
    i, j = e[:, 0], e[:, 1]
    zi, zj = P[i, 2], P[j, 2]
    lo, hi = np.minimum(zi, zj), np.maximum(zi, zj)
    out = np.full(len(levels), np.nan)
    for k, zl in enumerate(levels):
        c = (lo <= zl) & (hi >= zl) & (hi > lo)
        if not c.any():
            continue
        t = (zl - zi[c]) / (zj[c] - zi[c])
        out[k] = float(np.abs(P[i[c], 0] + t * (P[j[c], 0] - P[i[c], 0])).max())
    ok = ~np.isnan(out)
    if ok.sum() >= 2:
        out = np.interp(levels, levels[ok], out[ok])
    return out


def _measure(lm):
    """Face spans (mm) on the midline: sellion -> subnasale, subnasale -> menton, eye -> mouth
    corner and lower lip -> menton."""
    return {"mid": round((lm["sellion"][2] - lm["subnasale"][2]) * 1000, 1),
            "lower": round((lm["subnasale"][2] - lm["menton"][2]) * 1000, 1),
            "eye_mouth": round((lm["eye_z"] - lm["mouth_corner_z"]) * 1000, 1),
            "chin": round((lm["lip_lo"] - lm["menton"][2]) * 1000, 1)}


def _landmarks(P, T, masks):
    N, _ = S.vertex_normals(P, T)
    body = masks["body"]
    lm = face_landmarks(P, N, masks)
    lm["d_lips"] = S.nearest_distance(P, P[masks["lips"] & body][::2])
    lm["d_nose"] = S.nearest_distance(P, P[lm["nose_mask"]][::2])
    lm["d_eye"] = np.minimum(np.linalg.norm(P - lm["eye_l"], axis=1), np.linalg.norm(P - lm["eye_r"], axis=1))
    return N, lm


# ---------------------------------------------------------------------------------------------
# 0. Lower-third proportion
# ---------------------------------------------------------------------------------------------
def proportion_field(P, masks, lm, spec, op):
    """Shorter lower third: the chin tip up by `chin_lift`, the lips up by `mouth_raise` (the chin
    between them compresses linearly), the chin front back by `chin_back`. The cheeks, the jaw sides
    and the neck below follow through a biharmonic fill; the nose and everything above stay."""
    ps = spec["proportion"]
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    skin = masks["body"] & ~masks["ears"]
    M, sub, sel, pg, lo = lm["menton"], lm["subnasale"], lm["sellion"], lm["pogonion"], lm["lip_lo"]
    L, m, nl = ps["chin_lift"], ps["mouth_raise"], ps.get("nose_lift", 0.0)
    eye_joints = masks.get("joint-l-eye", False) | masks.get("joint-r-eye", False)
    free = skin & ~eye_joints & (z < sel[2] - 0.003) & (z > M[2] - 0.09) & (y < lm["ear_front_y"] + 0.02)
    lips = free & masks["lips"]
    nose_low = free & lm["nose_mask"] & (z < sub[2] + 0.024) & ~lips
    t_n = smoothstep(sel[2] - 0.004, sub[2] + 0.004, z)
    t = np.clip((lo - z) / max(lo - M[2], 1e-6), 0.0, 1.0)
    chin = free & ~lips & (ax < 0.036) & (z > M[2] - 0.004) & (z < lo) & (y < M[1] + 0.018)
    tz = np.where(lips, m, np.where(chin, m + (L - m) * t, np.where(nose_low, nl * t_n, 0.0)))
    dz, _ = solve_soft(op, free, np.where(chin & ~lips, smoothstep(0.036, 0.014, ax), (lips | chin | nose_low).astype(float)), tz)
    jut = free & ~lips & (ax < 0.02) & (z > M[2]) & (z < lo - 0.004) & (y < pg[1] + 0.010)
    wy = np.maximum(jut * smoothstep(0.02, 0.008, ax), lips.astype(float))
    dy, _ = solve_soft(op, free, wy, np.where(jut, ps["chin_back"], 0.0))
    off = np.zeros_like(P)
    off[:, 1], off[:, 2] = dy, dz
    return off, {"nose_up_mm": round(float(dz[nose_low].max()) * 1000, 2) if nose_low.any() else 0.0,
                 "menton_up_mm": round(float(dz[chin].max()) * 1000, 2) if chin.any() else 0.0,
                 "lips_up_mm": round(float(dz[lips].mean()) * 1000, 2) if lips.any() else 0.0,
                 "chin_back_mm": round(float(dy[jut].max()) * 1000, 2) if jut.any() else 0.0,
                 "max_mm": round(float(np.linalg.norm(off, axis=1).max()) * 1000, 2)}


# ---------------------------------------------------------------------------------------------
# 1. Jaw
# ---------------------------------------------------------------------------------------------
def jaw_field(P, N, masks, lm, spec, op, edges, debug):
    js = spec["jaw"]
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    skin = masks["body"] & ~masks["ears"]
    M = lm["menton"]
    ef = lm["ear_front_y"]
    zG = lm["mouth_corner_z"] + js["gonion_z"]
    yG = ef + js["gonion_y"]
    tan = (lm["mouth_corner_z"] + js["line_z"] - M[2]) / (yG - M[1])

    def plane(yy):
        return M[2] + tan * (yy - M[1])

    free = (skin & (z > M[2] - 0.08) & (z < lm["eye_z"] - 0.012) & (y < ef + 0.03)
            & (lm["d_lips"] > 0.0015) & (lm["d_nose"] > 0.002) & (lm["d_eye"] > 0.02))
    nk = lm["neck"]
    in_neck = (x / (nk["ax"] * 1.06)) ** 2 + ((y - nk["yc"]) / (nk["ay"] * 1.06)) ** 2 < 1.0
    Pi = plane(y)
    back = smoothstep(yG + 0.006, yG + 0.006 - js["angle_blend"], y)
    # Jaw underside (and the jaw-side band hanging below the line) up onto the plane; nothing is
    # pulled down (no -Z anywhere below the chin).
    # Behind the neck's front the side view shows neck below the line, not jaw: only a thin band under
    # the line is lifted there (the jaw border); the deeper submandibular skin follows as neck. Lifting
    # it all flattened 2-3 cm of skin onto the plane and pinched a pocket under the jaw angle.
    nf = nk["yc"] - nk["ay"]
    reach_u = js["band"] + (0.045 - js["band"]) * smoothstep(nf + 0.012, nf - 0.004, y)
    U = (free & (z < Pi - 0.0005) & (z > Pi - reach_u) & ~in_neck
         & (y < yG + 0.010) & (y > M[1] - 0.004))
    wU = U * back
    depth = np.clip(Pi - z, 0.0, None)
    # The fold fades out toward the jaw angle: the jaw border flows into the side of the neck there.
    fold = js["fold"] * depth * np.hypot(N[:, 0], N[:, 1]) * smoothstep(yG - 0.004, yG - 0.024, y)
    xt = np.sign(x) * np.maximum(ax - fold, 0.3 * ax)
    # The neck top follows: each neck vertex below the underside stretches up with its nearest
    # underside vertex, fading out `neck_reach` below it (no ledge under the jaw angle).
    reach = js["neck_reach"]
    neck = free & ~U & (z < Pi) & (z > Pi - reach - 0.02) & (y > M[1] + 0.004)
    zt = np.where(U, Pi - z, 0.0)
    wz = wU.astype(float)
    if neck.any() and U.any():
        # Gaussian-weighted lift (and height) of the underside above each neck vertex: a nearest-
        # vertex lookup stepped from one underside vertex to the next and crumpled the neck front.
        ui = np.flatnonzero(U)
        ni = np.flatnonzero(neck)
        d2 = ((P[ni][:, None, :2] - P[ui][None, :, :2]) ** 2).sum(-1)
        k = np.exp(-d2 / (2.0 * 0.008 ** 2))
        ks = np.maximum(k.sum(1), 1e-12)
        lift = (k @ (Pi - z)[ui]) / ks
        zu = (k @ z[ui]) / ks
        tt = np.clip((z[ni] - (zu - reach)) / reach, 0.0, 1.0)
        zt[ni] = lift * tt * tt * (3 - 2 * tt)
        wz[ni] = 0.5 * (1.0 - np.exp(-k.sum(1))) * back[ni]
    dz, pin_z = solve_one_way(op, free, wz, zt, np.ones(len(P)))
    # The neck top keeps its X while the jaw above it folds and narrows.
    hold = (free & in_neck & (z < Pi - 0.006)).astype(float) * js["neck_hold"]
    dx1, pin_x1 = solve_one_way(op, free, np.maximum(wU, hold), np.where(U, xt - x, 0.0), -np.sign(x))
    P1 = P.copy()
    P1[:, 0] += dx1
    P1[:, 2] += dz

    # Front-view V: scale every jaw slice in X.
    y1, z1 = P1[:, 1], P1[:, 2]
    Pi1 = plane(y1)
    zone = free & ~in_neck & (y1 < ef + 0.006) & (z1 > Pi1 - 0.002)
    levels = np.arange(M[2] - 0.001, zG + 0.05, 0.001)
    sil = zone & (y1 < ef) & (z1 < zG + 0.07)
    Xc = front_halfwidth(P1, edges, sil, levels)
    Xc = np.convolve(np.pad(Xc, 2, mode="edge"), np.ones(5) / 5, mode="valid")
    xG = js["gonion_narrow"] * float(np.interp(zG, levels, Xc))
    rc = js["chin_round"]
    zC, xC = M[2] + rc, js["chin_half"]
    V = xC + (levels - zC) * (xG - xC) / (zG - zC)
    low = levels < zC
    V[low] = xC - rc + np.sqrt(np.clip(rc ** 2 - (zC - levels[low]) ** 2, 0.0, None))
    Xt = _smin(V, Xc, js["corner"])
    s = np.clip(Xt / np.maximum(Xc, 1e-6), 0.72, 1.0)
    s_v = np.interp(z1, levels, s, left=s[0], right=1.0)
    wX = zone * smoothstep(ef + 0.012, ef - 0.002, y1) * smoothstep(zG + 0.07, zG + 0.05, z1)
    # Below the ear, inside the jaw angle: where the jaw border runs close above the neck (top view),
    # most of the narrowing is dropped, so the border flows into the side of the neck instead of being
    # pulled inside it (a pinched pocket under the jaw angle).
    ell = np.sqrt((P1[:, 0] / nk["ax"]) ** 2 + ((y1 - nk["yc"]) / nk["ay"]) ** 2)
    inner = smoothstep(js["neck_near"][1], js["neck_near"][0], ell) * smoothstep(zG + 0.004, zG - 0.010, z1)
    tX = np.where(zone, (s_v - 1.0) * P1[:, 0] * (1.0 - js["relax"] * inner), 0.0)
    hold1 = (free & in_neck & (z1 < Pi1 - 0.006)).astype(float) * js["neck_hold"]
    dx2, pin_x2 = solve_one_way(op, free, np.maximum(wX, hold1), tX, -np.sign(P1[:, 0]))
    P2 = P1.copy()
    P2[:, 0] += dx2

    jaw_w = (zone * smoothstep(0.008, 0.003, np.abs(P2[:, 2] - plane(P2[:, 1])))
             * smoothstep(yG + 0.012, yG + 0.002, P2[:, 1]))
    info = {"gonion": [round(xG, 4), round(yG, 4), round(zG, 4)], "menton": np.round(M, 4).tolist(),
            "jaw_angle_deg": round(float(np.degrees(np.arctan(tan))), 1), "chin": [xC, round(zC, 4)],
            "neck": {k: round(v, 4) for k, v in nk.items()}, "underside_verts": int(U.sum()),
            "free_verts": int(free.sum()), "neck_verts": int(neck.sum()), "pinned": [pin_z, pin_x1, pin_x2],
            "halfwidth_mm": {f"{lv - M[2]:+.3f}": [round(a * 1000, 1), round(b * 1000, 1)]
                             for lv, a, b in zip(levels[::5], Xc[::5], Xt[::5])}}
    if debug is not None:
        debug["jaw"] = {**info, "U": U, "zone": zone, "free": free, "plane": plane, "neck": neck,
                        "dz": dz, "dx1": dx1, "dx2": dx2}
    dj = P2 - P
    for c in range(3):
        dj[:, c] = S.smooth_field(dj[:, c], edges, 2)
    return dj, jaw_w, plane, info


# ---------------------------------------------------------------------------------------------
# 2. Cheek
# ---------------------------------------------------------------------------------------------
def cheek_field(P, masks, lm, spec, plane, edges, debug):
    cs = spec["cheek"]
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    skin = masks["body"] & ~masks["ears"]
    ef = lm["ear_front_y"]
    yax = lm["centre_y"]
    r = np.hypot(x, y - yax)
    theta = np.arctan2(ax, -(y - yax))
    w = (lm["outer"] * skin * smoothstep(plane(y) + 0.006, plane(y) + 0.014, z)
         * smoothstep(lm["eye_z"] - 0.008, lm["eye_z"] - 0.019, z)
         * smoothstep(0.004, 0.010, lm["d_lips"]) * smoothstep(0.004, 0.009, lm["d_nose"])
         * smoothstep(0.017, 0.024, lm["d_eye"]) * smoothstep(ef + 0.006, ef - 0.008, y)
         * smoothstep(0.018, 0.028, ax))
    fit = w > 0.35
    zn = (z - lm["eye_z"]) / 0.05
    tn = theta - 0.9
    basis = np.stack([tn ** a * zn ** b for a in range(3) for b in range(2)], 1)
    sw = np.sqrt(w[fit])
    coef, *_ = np.linalg.lstsq(basis[fit] * sw[:, None], r[fit] * sw, rcond=None)
    R = basis @ coef
    dr = (np.clip(R - r, -cs["pull"], cs["fill"]) + cs["bias"]) * w
    radial = np.stack([x, y - yax, np.zeros(len(P))], 1) / np.maximum(r, 1e-9)[:, None]
    off = dr[:, None] * radial
    for c in range(2):
        off[:, c] = S.smooth_field(off[:, c], edges, 4)
    resid = (R - r)[fit]
    info = {"verts": int(fit.sum()), "fill_mm": round(float(resid.max()) * 1000, 2),
            "pull_mm": round(float(-resid.min()) * 1000, 2), "rms_mm": round(float(np.sqrt((resid ** 2).mean())) * 1000, 2)}
    if debug is not None:
        debug["cheek"] = {**info, "w": w}
    return off, info


# ---------------------------------------------------------------------------------------------
# 3. Local features
# ---------------------------------------------------------------------------------------------
def _quad_fit(u, v, val, wts):
    basis = lambda a, b: np.stack([np.ones_like(a), a, b, a * a, a * b, b * b], 1)
    sw = np.sqrt(wts)
    coef, *_ = np.linalg.lstsq(basis(u, v) * sw[:, None], val * sw, rcond=None)
    return lambda a, b: basis(a, b) @ coef


def local_field(P, N, masks, lm, spec):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    sx = np.sign(x)
    skin = (masks["body"] & ~masks["ears"]).astype(float)
    off = np.zeros_like(P)
    info = {}
    sub, tip, sel = lm["subnasale"], lm["tip"], lm["sellion"]

    # Nose: alar wings toward X = 0 and back; bridge on the straight line sellion -> tip, forward.
    ns = spec["nose"]
    w_ala = (smoothstep(sub[2] - 0.005, sub[2] - 0.001, z) * smoothstep(sub[2] + 0.018, sub[2] + 0.010, z)
             * smoothstep(0.004, 0.008, ax) * smoothstep(0.026, 0.018, ax)
             * smoothstep(sub[1] + 0.016, sub[1] + 0.008, y) * skin)
    off[:, 0] -= ns["wing_narrow"] * np.clip(ax - 0.004, 0, None) * sx * w_ala
    off[:, 1] += ns["wing_back"] * w_ala
    mid = (masks["body"] & (ax < 0.0025) & (z > tip[2]) & (z < sel[2]) & (y < sub[1] + 0.01))
    if mid.sum() > 3:
        order = np.argsort(z[mid])
        zp, yp = z[mid][order], y[mid][order]
        t = (sel[2] - z) / max(sel[2] - tip[2], 1e-6)
        y_line = sel[1] + t * ((tip[1] - ns["bridge_forward"]) - sel[1])
        dy_mid = y_line - np.interp(z, zp, yp)
        w_br = (smoothstep(0.012, 0.003, ax) * smoothstep(tip[2] - 0.002, tip[2] + 0.006, z)
                * smoothstep(sel[2] + 0.004, sel[2] - 0.004, z) * smoothstep(sub[1] + 0.012, sub[1], y) * skin)
        off[:, 1] += np.clip(dy_mid, -0.003, 0.003) * w_br
        info["bridge_mm"] = round(float(np.abs(dy_mid[w_br > 0.5]).max()) * 1000, 2) if (w_br > 0.5).any() else 0.0
    d_tip = np.linalg.norm(P - tip, axis=1)
    off[:, 1] -= ns["tip_forward"] * smoothstep(0.007, 0.002, d_tip) * skin
    # Fill nose-side / nasolabial trenches so cel shading leaves a crisp, clean 2-tone split beside the bridge
    w_ntrench = (smoothstep(sub[2] - 0.004, sub[2] + 0.006, z) * smoothstep(sel[2] + 0.002, sel[2] - 0.008, z)
                 * smoothstep(0.006, 0.012, ax) * smoothstep(0.025, 0.016, ax)
                 * smoothstep(sub[1] + 0.022, sub[1] + 0.006, y) * skin * (N[:, 1] < -0.2))
    off[:, 1] -= 0.0024 * w_ntrench

    # Mouth: lips pressed onto a membrane fitted to the skin around them.
    ms = spec["mouth"]
    lips = masks["lips"] & masks["body"]
    ring = (skin > 0) & ~lips & (lm["d_lips"] > 0.003) & (lm["d_lips"] < 0.008) & (z < sub[2] - 0.002) \
        & (ax < lm["mouth_half"] + 0.012) & (y < lm["lip_front"] + 0.025) & (N[:, 1] < -0.3)
    if ring.sum() > 12:
        q = _quad_fit(x[ring] ** 2, z[ring], y[ring], np.ones(int(ring.sum())))
        y_mem = q(x ** 2, z)
        slit = lm["mouth_corner_z"]
        y_tgt = y_mem - ms["upper_ahead"] * smoothstep(slit - 0.001, slit + 0.002, z)
        dy = np.clip(y_tgt - y, 0.0, None) * ms["flatten"] * lips
        off[:, 1] += dy
        info["lip_press_mm"] = round(float(dy.max()) * 1000, 2)
    w_sul = (smoothstep(lm["lip_lo"] - 0.010, lm["lip_lo"] - 0.006, z) * smoothstep(lm["lip_lo"] - 0.0005, lm["lip_lo"] - 0.003, z)
             * smoothstep(lm["mouth_half"] * 0.9, lm["mouth_half"] * 0.5, ax) * skin * (N[:, 1] < -0.3))
    off[:, 1] += ms["under_lip"] * w_sul

    # Eyes: wider and lower opening, level upper lid, shallower socket.
    es = spec["eyes"]
    for side in ("l", "r"):
        c = lm[f"eye_{side}"]
        dxe, dze = x - c[0], z - c[2]
        front = smoothstep(c[1] + 0.006, c[1] - 0.002, y) * skin
        rho = np.sqrt((dxe / 0.022) ** 2 + (dze / 0.015) ** 2)
        w = smoothstep(1.0, 0.6, rho) * front
        off[:, 0] += (es["widen"] - 1.0) * dxe * w
        off[:, 2] += (es["squash"] - 1.0) * dze * w
        w_up = w * smoothstep(c[2] - 0.002, c[2] + 0.004, z) * np.clip(1.0 - (dxe / 0.016) ** 2, 0.0, 1.0)
        off[:, 2] -= es["lid_flat"] * w_up
        # Subtle outer-canthus sharpening for sleek almond/phoenix male anime eye
        sgn_e = 1.0 if side == "l" else -1.0
        w_out_c = w * smoothstep(0.005, 0.014, sgn_e * dxe) * smoothstep(0.008, 0.002, np.abs(dze))
        off[:, 0] += es.get("outer_extend", 0.0026) * sgn_e * w_out_c
        off[:, 2] += es.get("outer_lift", 0.0004) * w_out_c
        rho2 = np.sqrt((dxe / 0.030) ** 2 + (dze / 0.024) ** 2)
        w_ring = (smoothstep(0.45, 0.65, rho2) * smoothstep(1.2, 0.95, rho2) * front
                  * smoothstep(0.008, 0.013, ax) * (N[:, 1] < -0.15))
        w_infra = (smoothstep(0.28, 0.48, rho2) * smoothstep(1.1, 0.85, rho2) * front
                   * smoothstep(-0.002, -0.006, dze) * smoothstep(0.008, 0.013, ax) * (N[:, 1] < -0.20))
        w_sock = np.maximum(w_ring, 0.75 * w_infra)
        fit = w_ring > 0.5
        if fit.sum() > 12:
            q = _quad_fit(dxe[fit], dze[fit], y[fit], w_ring[fit])
            dy = np.clip(q(dxe, dze) - y, -es["socket_max"], 0.0) * es["socket_fill"] * w_sock
            off[:, 1] += dy
            info[f"socket_{side}_mm"] = round(float(-dy.min()) * 1000, 2)
        w_brow = (smoothstep(c[2] + 0.008, c[2] + 0.015, z) * smoothstep(c[2] + 0.028, c[2] + 0.020, z)
                  * smoothstep(0.028, 0.018, np.abs(dxe)) * front * (N[:, 1] < -0.25))
        off[:, 1] += es.get("brow_soften", 0.0) * w_brow

    # Head: sides above the temples out, crown down, forehead rounded forward.
    ks = spec["skull"]
    ez, top, cy = lm["eye_z"], lm["top_z"], lm["centre_y"]
    w_t = (smoothstep(ez + 0.010, ez + 0.045, z) * smoothstep(top - 0.005, ez + 0.070, z)
           * smoothstep(0.03, 0.055, ax) * smoothstep(cy + 0.08, cy - 0.01, y) * skin)
    off[:, 0] += ks["temple_out"] * sx * w_t
    h = smoothstep(ez + 0.05, top + 0.002, z)
    off[:, 2] -= ks["crown_down"] * h * h * skin
    w_fh = (smoothstep(ez + 0.022, ez + 0.045, z) * smoothstep(top - 0.012, top - 0.035, z)
            * smoothstep(cy - 0.02, cy - 0.05, y) * (N[:, 1] < -0.2) * skin)
    off[:, 1] -= ks.get("forehead_round", 0.0) * w_fh

    # Clean slender Japanese bishonen neck taper (~20% narrower X, ~12% slimmer Y depth; zero pinched chin!)
    mz = lm["menton"][2]
    w_neck = (smoothstep(mz + 0.008, mz - 0.018, z)
              * smoothstep(mz - 0.145, mz - 0.095, z)
              * skin)
    off[:, 0] -= 0.20 * x * w_neck
    off[:, 1] -= 0.12 * (y - (cy + 0.015)) * w_neck
    return off, info


# ---------------------------------------------------------------------------------------------
# Whole fit (Blender-free) and the Blender layer
# ---------------------------------------------------------------------------------------------
def anime_face_field(P, T_all, masks, spec=None, debug=None):
    """World offsets (n,3) of the anime face fit, the jawline weights (n,) and a report."""
    spec = _merge(spec)
    body = masks["body"]
    T = T_all[body[T_all].all(1)]
    N, lm = _landmarks(P, T, masks)
    before = _measure(lm)
    head = body & (P[:, 2] > lm["menton"][2] - 0.13)
    Th = T[head[T].all(1)]
    op = Laplacian(P, Th)
    edges = op.edges
    d_prop, prop_info = proportion_field(P, masks, lm, spec, op)
    P0 = P + d_prop
    N, lm = _landmarks(P0, T, masks)
    prop_info["spans_mm"] = {"before": before, "after": _measure(lm)}
    d_jaw, jaw_w, plane, jaw_info = jaw_field(P0, N, masks, lm, spec, op, edges, debug)
    P1 = P0 + d_jaw
    d_cheek, cheek_info = cheek_field(P1, masks, lm, spec, plane, edges, debug)
    P2 = P1 + d_cheek
    N2, _ = S.vertex_normals(P2, T)
    d_local, local_info = local_field(P2, N2, masks, lm, spec)
    off = d_prop + d_jaw + d_cheek + d_local
    off[~body] = 0.0
    report = {"proportion": prop_info, "jaw": jaw_info, "cheek": cheek_info, "local": local_info,
              "max_mm": round(float(np.linalg.norm(off, axis=1).max()) * 1000, 1)}
    if debug is not None:
        debug["landmarks"] = lm
        debug["fields"] = {"prop": d_prop, "jaw": d_jaw, "cheek": d_cheek, "local": d_local}
    return off, jaw_w, report


def add_anime_face_key(obj, spec=None, body_group="body", debug=None):
    """Compute the anime face fit on an MPFB basemesh and store it as shape key `KEY_NAME` (value =
    spec["strength"]) plus the vertex group `GROUP_NAME` (jawline band). Re-running replaces both.
    Returns (shape key, report)."""
    spec = _merge(spec)
    keys = obj.data.shape_keys
    if keys is not None and KEY_NAME in keys.key_blocks:
        obj.shape_key_remove(keys.key_blocks[KEY_NAME])
    P, T = S.mesh_world(obj)
    masks = S._masks(obj, (body_group, "ears", "lips", "joint-l-eye", "joint-r-eye"))
    masks["body"] = masks.pop(body_group) if body_group != "body" else masks["body"]
    off, jaw_w, report = anime_face_field(P, T, masks, spec, debug)
    inv = np.linalg.inv(np.array(obj.matrix_world)[:3, :3])
    local = off @ inv.T
    if obj.data.shape_keys is None:
        obj.shape_key_add(name="Basis", from_mix=False)
    kb = obj.shape_key_add(name=KEY_NAME, from_mix=False)
    base = np.empty(len(P) * 3)
    kb.data.foreach_get("co", base)
    kb.data.foreach_set("co", (base.reshape(-1, 3) + local).ravel())
    kb.slider_min, kb.slider_max = 0.0, 2.0
    kb.value = float(spec["strength"])
    g = obj.vertex_groups.get(GROUP_NAME) or obj.vertex_groups.new(name=GROUP_NAME)
    g.remove(list(range(len(P))))
    idx = np.flatnonzero(jaw_w > 1e-3)
    for v, wv in zip(idx.tolist(), jaw_w[idx].tolist()):
        g.add([v], float(wv), "REPLACE")
    return kb, report
