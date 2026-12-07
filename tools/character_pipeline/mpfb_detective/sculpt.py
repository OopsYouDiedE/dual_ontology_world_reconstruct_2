"""Facet sculpt for MPFB humans: planar facets that meet in crisp edges on the jaw, chin, cheeks and nose.

MPFB's face targets are smooth deltas over a smooth base mesh, so any target mix still shades like an
egg: there are no planes, hence no edges (user review 2026-12-08: "下颌和鼻子等部位能够突出棱角").
Facet sculpt adds the planes as one more shape key, the way MPFB adds a target:

* landmarks come from MPFB's joint helpers and vertex groups (eyes, ears, lips) plus the midline
  profile (menton, pogonion, nose tip, subnasale, sellion), so the regions follow the target mix;
* each region carries a few design directions (jaw side, under-jaw, chin front, cheek front, nose
  bridge, nose side walls, ...), refined toward the region's own normals by a bounded k-means;
* a normal-driven as-rigid-as-possible solve (after Liu & Jacobson, "Cubic Stylization", 2019) pulls
  every region vertex's normal to its nearest direction while the rest of the head keeps its shape.
  Facets become planes and meet in ridges: the jawline, the gonial angle, the chin corners, the
  cheek-to-jaw break and the nose bridge.

Pure numpy (Blender's Python has no scipy): cotangent weights, batched SVD rotations and a
Jacobi-preconditioned conjugate-gradient global step. Coordinates are MPFB world space: Z up, the
face looks along -Y, the character's left is +X (`joint-l-eye` has x > 0).
"""
from __future__ import annotations

import numpy as np

KEY_NAME = "detective-facets"
GROUP_NAME = "detective-facets"  # region weights, read by the toon normals (keep the facet shading)

# Design directions in a head frame: x = side (+1 = outward on that side), f = forward, z = up.
# `side` seeds are mirrored to both sides.
DEFAULT_SPEC = {
    "strength": 1.0,      # shape-key value (the facet field is linear: 0 = MPFB shape, 1 = full facets)
    "iterations": 40,
    "influence": 0.035,   # m: free (ARAP) band around the regions; farther vertices stay fixed
    "eye_guard": 0.024,   # m around each eyeball centre: fixed (eyelid opening for anime_eyes)
    "regions": {
        "jaw": {
            "rho": 24.0, "spread": 18.0,
            "seeds": {
                "ramus": ((0.98, -0.08, -0.16), True),      # masseter / jaw side, below the ear
                "jaw_body": ((0.74, 0.52, -0.42), True),    # mandible body, gonion to chin
                "cheek_front": ((0.34, 0.93, -0.12), True),  # beside the mouth (cheek-to-jaw break)
                "under_jaw": ((0.36, 0.06, -0.93), True),
                "chin_front": ((0.0, 0.96, -0.28), False),
                "under_chin": ((0.0, 0.30, -0.95), False),
            },
        },
        "cheek": {
            "rho": 10.0, "spread": 15.0,
            "seeds": {
                "cheek_plane": ((0.42, 0.90, -0.05), True),  # front of the cheekbone
                "zygoma_side": ((0.93, 0.30, 0.05), True),   # side of the cheekbone (temple plane)
                "hollow": ((0.62, 0.55, -0.56), True),       # under the cheekbone, toward the jaw
            },
        },
        "nose": {
            "rho": 16.0, "spread": 15.0,
            "seeds": {
                "dorsum": ((0.0, 0.89, 0.45), False),        # bridge, sellion to tip
                "side_wall": ((0.86, 0.48, 0.16), True),
                "tip": ((0.0, 0.93, -0.36), False),
                "columella": ((0.0, 0.28, -0.96), False),
            },
        },
    },
}


# ---------------------------------------------------------------------------------------------
# Small helpers
# ---------------------------------------------------------------------------------------------
def _unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def smoothstep(e0, e1, x):
    t = np.clip((np.asarray(x, float) - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def to_world_dir(xfz, side):
    """Head-frame direction (side-out, forward, up) to MPFB world (x, y, z) for side +1 (+X) / -1."""
    x, f, z = xfz
    return np.array([side * x, -f, z], float)


def fan_triangles(loop_start, loop_total, loop_vertex):
    """Triangles of a polygon mesh (fan from each polygon's first corner)."""
    tris = []
    for k in range(1, int(loop_total.max()) - 1):
        sel = loop_total > k + 1
        s = loop_start[sel]
        tris.append(np.stack([loop_vertex[s], loop_vertex[s + k], loop_vertex[s + k + 1]], axis=1))
    return np.concatenate(tris).astype(np.int64)


def vertex_normals(P, T):
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    vn = np.zeros_like(P)
    for c in range(3):
        np.add.at(vn, T[:, c], fn)
    return _unit(vn), 0.5 * np.linalg.norm(fn, axis=1)


def vertex_areas(n, T, face_area):
    a = np.zeros(n)
    for c in range(3):
        np.add.at(a, T[:, c], face_area / 3.0)
    return a


def cotan_edges(P, T):
    """Unique edges (i, j) with clamped cotangent weights."""
    n = len(P)
    a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]

    def cot(u, v):
        return (u * v).sum(1) / np.maximum(np.linalg.norm(np.cross(u, v), axis=1), 1e-12)

    c0, c1, c2 = cot(b - a, c - a), cot(c - b, a - b), cot(a - c, b - c)
    i = np.concatenate([T[:, 1], T[:, 2], T[:, 0]])
    j = np.concatenate([T[:, 2], T[:, 0], T[:, 1]])
    w = 0.5 * np.concatenate([c0, c1, c2])
    lo, hi = np.minimum(i, j), np.maximum(i, j)
    keys, inv = np.unique(lo * n + hi, return_inverse=True)
    w = np.bincount(inv, weights=w)
    return np.stack([keys // n, keys % n], axis=1), np.clip(w, 1e-2, None)


def smooth_field(w, edges, iterations):
    deg = np.bincount(edges.ravel(), minlength=len(w)).astype(float)
    out = w.astype(float).copy()
    for _ in range(iterations):
        acc = np.bincount(edges[:, 0], weights=out[edges[:, 1]], minlength=len(w))
        acc += np.bincount(edges[:, 1], weights=out[edges[:, 0]], minlength=len(w))
        out = 0.5 * out + 0.5 * acc / np.maximum(deg, 1.0)
    return out


def nearest_distance(points, targets, chunk=2048):
    """Distance from each point to the nearest target point (brute force, chunked)."""
    if len(targets) == 0:
        return np.full(len(points), np.inf)
    out = np.empty(len(points))
    for s in range(0, len(points), chunk):
        d = points[s:s + chunk, None, :] - targets[None, :, :]
        out[s:s + chunk] = np.sqrt((d * d).sum(-1).min(1))
    return out


# ---------------------------------------------------------------------------------------------
# Landmarks and regions
# ---------------------------------------------------------------------------------------------
def landmarks(P, N, masks):
    """Face landmarks (world) from MPFB groups and the midline profile.

    masks: bool arrays for "body", "ears", "lips", "joint-l-eye", "joint-r-eye"."""
    body = masks["body"]
    eye_l, eye_r = P[masks["joint-l-eye"]].mean(0), P[masks["joint-r-eye"]].mean(0)
    eye_z = 0.5 * (eye_l[2] + eye_r[2])
    lips = P[masks["lips"] & body]
    ears = P[masks["ears"] & body]
    head = P[body & (P[:, 2] > eye_z - 0.16)]
    centre_y = 0.5 * (head[:, 1].min() + head[:, 1].max())
    radial = _unit(np.stack([P[:, 0], P[:, 1] - centre_y, np.zeros(len(P))], 1))
    outer = body & ((N * radial).sum(1) > 0.15)
    lip_lo, lip_hi, lip_front = lips[:, 2].min(), lips[:, 2].max(), lips[:, 1].min()
    # Midline of the face only (not the neck, the mouth bag or the back of the head).
    mid = (outer & (np.abs(P[:, 0]) < 0.0025) & (P[:, 1] < centre_y - 0.04)
           & (P[:, 2] > eye_z - 0.16) & (P[:, 2] < eye_z + 0.06))
    # Front profile: the most forward midline point per 2 mm height bin (the silhouette in side view).
    mi = np.flatnonzero(mid)
    bins = np.floor(P[mi, 2] / 0.002).astype(np.int64)
    profile = []
    for b in np.unique(bins):
        k = mi[bins == b]
        profile.append(k[np.argmin(P[k, 1])])
    prof = P[np.array(profile)]

    def pick(lo, hi, key):
        sel = prof[(prof[:, 2] > lo) & (prof[:, 2] < hi)]
        return sel[np.argmin(key(sel))]

    menton = pick(eye_z - 0.16, lip_lo, lambda q: q[:, 2] + 10.0 * (q[:, 1] > lip_front + 0.045))
    pogonion = pick(menton[2], lip_lo, lambda q: q[:, 1])
    tip = pick(lip_hi, eye_z, lambda q: q[:, 1])
    subnasale = pick(lip_hi, tip[2], lambda q: -q[:, 1])
    sellion = pick(tip[2] + 0.015, eye_z + 0.02, lambda q: -q[:, 1])
    lm = {"eye_l": eye_l, "eye_r": eye_r, "eye_z": eye_z, "centre_y": centre_y, "menton": menton,
          "pogonion": pogonion, "tip": tip, "subnasale": subnasale, "sellion": sellion,
          "lip_lo": lip_lo, "lip_hi": lip_hi, "lip_front": lip_front,
          "mouth_half": float(np.abs(lips[:, 0]).max())}
    for side, name in ((1, "l"), (-1, "r")):
        e = ears[ears[:, 0] * side > 0]
        lm[f"ear_{name}"] = {"front_y": float(e[:, 1].min()), "lobe_z": float(e[:, 2].min()),
                             "x": float(np.abs(e[:, 0]).mean())}
    # Gonion: below and just in front of the ear lobe, at the head's outline.
    ear_front = 0.5 * (lm["ear_l"]["front_y"] + lm["ear_r"]["front_y"])
    lobe = 0.5 * (lm["ear_l"]["lobe_z"] + lm["ear_r"]["lobe_z"])
    gz, gy = lobe - 0.03, ear_front + 0.006
    band = P[body & (np.abs(P[:, 2] - gz) < 0.006) & (np.abs(P[:, 1] - gy) < 0.012)]
    lm["gonion"] = np.array([float(np.abs(band[:, 0]).max()) if len(band) else float("nan"), gy, gz])
    lm["ear_front_y"], lm["outer"] = ear_front, outer
    return lm


def region_weights(P, N, masks, lm, edges):
    """Per-region vertex weights (0..1) on the outer skin of the face."""
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.abs(x)
    outer = lm["outer"].astype(float)
    lips = P[masks["lips"] & masks["body"]]
    near_lips = smoothstep(0.003, 0.011, nearest_distance(P, lips[::2]))
    guard = np.minimum(np.linalg.norm(P - lm["eye_l"], axis=1), np.linalg.norm(P - lm["eye_r"], axis=1))
    eye_free = smoothstep(0.026, 0.034, guard)
    me, go = lm["menton"], lm["gonion"]
    sub, tip, sel = lm["subnasale"], lm["tip"], lm["sellion"]
    ear_front = lm["ear_front_y"]

    # Jaw: below the nose base, in front of the ear, down to just under the mandible border.
    t = np.clip((y - me[1]) / (go[1] - me[1]), 0.0, 1.0)
    z_line = me[2] + t * (go[2] - me[2])           # mandible lower border (menton -> gonion)
    under = z < z_line - 0.004
    jaw_top = sub[2] + 0.022 * smoothstep(0.035, 0.050, ax)  # higher on the sides: the ramus
    w_jaw = (smoothstep(jaw_top + 0.010, jaw_top - 0.004, z)
             * smoothstep(ear_front + 0.022, ear_front + 0.006, y)
             * smoothstep(z_line - 0.030, z_line - 0.012, z)
             * np.where(under, smoothstep(-0.20, -0.45, N[:, 2]), 1.0)
             * near_lips * outer)
    # Cheek: between the nose base and the lower lid, lateral to the nose, in front of the ear.
    w_cheek = (smoothstep(sub[2] - 0.006, sub[2] + 0.006, z) * smoothstep(lm["eye_z"] - 0.012, lm["eye_z"] - 0.026, z)
               * smoothstep(0.020, 0.030, ax) * smoothstep(ear_front + 0.012, ear_front - 0.004, y)
               * eye_free * outer)
    # Nose: in front of the face between subnasale and sellion, narrow; alar wings at half weight.
    w_nose = (smoothstep(sub[2] - 0.004, sub[2] + 0.002, z) * smoothstep(sel[2] + 0.008, sel[2] - 0.002, z)
              * smoothstep(0.020, 0.013, ax) * smoothstep(sel[1] + 0.012, sel[1] + 0.002, y)
              * (1.0 - 0.5 * smoothstep(0.007, 0.012, ax) * smoothstep(sub[2] + 0.014, sub[2] + 0.006, z))
              * smoothstep(0.022, 0.030, guard) * outer)
    w_cheek *= 1.0 - np.clip(w_nose * 3.0, 0, 1)
    w_jaw *= 1.0 - np.clip(w_cheek * 0.5, 0, 1)
    out = {}
    for name, w in (("jaw", w_jaw), ("cheek", w_cheek), ("nose", w_nose)):
        out[name] = np.clip(smooth_field(w, edges, 3), 0.0, 1.0) * outer
    return out


def region_seeds(spec_region):
    seeds, names = [], []
    for name, (d, mirrored) in spec_region["seeds"].items():
        for side in ((1, -1) if mirrored else (1,)):
            seeds.append(_unit(to_world_dir(d, side)))
            names.append(f"{name}{'_l' if side > 0 else '_r'}" if mirrored else name)
    return np.array(seeds), names


def refine_seeds(seeds, normals, weights, spread_deg, iterations=8):
    """Bounded spherical k-means: each design direction moves toward the mean normal of the vertices
    it claims, but never farther than `spread_deg` from where it started."""
    design = seeds.copy()
    cos_lim = np.cos(np.radians(spread_deg))
    s = seeds.copy()
    for _ in range(iterations):
        lab = np.argmax(normals @ s.T, axis=1)
        for k in range(len(s)):
            sel = lab == k
            if weights[sel].sum() < 1e-6:
                continue
            m = _unit((normals[sel] * weights[sel, None]).sum(0))
            c = float(m @ design[k])
            if c < cos_lim:  # clamp onto the cone around the design direction
                perp = _unit(m - c * design[k])
                m = design[k] * cos_lim + perp * np.sqrt(1 - cos_lim ** 2)
            s[k] = m
    return s


# ---------------------------------------------------------------------------------------------
# Normal-driven ARAP
# ---------------------------------------------------------------------------------------------
def _cg(apply, rhs, x0, diag, iters=400, tol=1e-9):
    x = x0.copy()
    r = rhs - apply(x)
    z = r / diag[:, None]
    p = z.copy()
    rz = (r * z).sum()
    nb = max(np.sqrt((rhs * rhs).sum()), 1e-12)
    for _ in range(iters):
        if np.sqrt((r * r).sum()) < tol * nb:
            break
        ap = apply(p)
        alpha = rz / max((p * ap).sum(), 1e-30)
        x += alpha * p
        r -= alpha * ap
        z = r / diag[:, None]
        rz_new = (r * z).sum()
        p = z + (rz_new / rz) * p
        rz = rz_new
    return x


def stylize(P, T, region_w, region_dirs, rho, fixed, iterations=40):
    """Normal-driven ARAP on the sub-mesh spanned by `T`.

    P (n,3) rest positions; region_w (r,n) weights; region_dirs list of (k_r,3) target directions;
    rho (r,) strengths; fixed (n,) bool. Returns deformed positions (n,3)."""
    n = len(P)
    used = np.zeros(n, bool)
    used[T.ravel()] = True
    edges, w = cotan_edges(P, T)
    normals, farea = vertex_normals(P, T)
    centre = P[used].mean(0)
    scale = float(np.linalg.norm(P[edges[:, 1]] - P[edges[:, 0]], axis=1).mean())
    Q = (P - centre) / scale  # unit mean edge length: rho is comparable with the edge term
    areas = vertex_areas(n, T, farea) / scale ** 2
    i, j = edges[:, 0], edges[:, 1]
    E = Q[j] - Q[i]
    free = used & ~fixed
    fidx = np.flatnonzero(free)
    diag = np.bincount(i, weights=w, minlength=n) + np.bincount(j, weights=w, minlength=n)

    lam = np.zeros(n)
    owner = np.argmax(region_w, axis=0)
    lam_all = (np.asarray(rho)[:, None] * region_w)
    lam[:] = lam_all[owner, np.arange(n)] * areas
    active = lam > 1e-6

    def lap(X):
        d = X[j] - X[i]
        out = np.zeros_like(X)
        for c in range(3):
            out[:, c] = (np.bincount(i, weights=-w * d[:, c], minlength=n)
                         + np.bincount(j, weights=w * d[:, c], minlength=n))
        return out

    X = Q.copy()
    R = np.tile(np.eye(3), (n, 1, 1))
    for _ in range(iterations):
        # local: rotations from the edge covariance plus the normal-to-target term
        D = X[j] - X[i]
        outer = w[:, None, None] * E[:, :, None] * D[:, None, :]
        S = np.zeros((n, 3, 3))
        for a in range(3):
            for b in range(3):
                S[:, a, b] = (np.bincount(i, weights=outer[:, a, b], minlength=n)
                              + np.bincount(j, weights=outer[:, a, b], minlength=n))
        rn = np.einsum("nab,nb->na", R, normals)
        tgt = np.zeros((n, 3))
        for r, dirs in enumerate(region_dirs):
            sel = active & (owner == r)
            if sel.any():
                tgt[sel] = dirs[np.argmax(rn[sel] @ dirs.T, axis=1)]
        S += lam[:, None, None] * normals[:, :, None] * tgt[:, None, :]
        U, _, Vt = np.linalg.svd(S)
        Rn = np.einsum("nba,ncb->nac", Vt, U)  # V @ U^T
        flip = np.linalg.det(Rn) < 0
        if flip.any():
            U[flip, :, 2] *= -1
            Rn[flip] = np.einsum("nba,ncb->nac", Vt[flip], U[flip])
        Rn[~used] = np.eye(3)
        R = Rn
        # global: Laplacian solve with the fixed vertices as Dirichlet boundary
        Rij = 0.5 * (R[i] + R[j])
        r_e = w[:, None] * np.einsum("eab,eb->ea", Rij, E)
        b = np.zeros((n, 3))
        for c in range(3):
            b[:, c] = np.bincount(i, weights=-r_e[:, c], minlength=n) + np.bincount(j, weights=r_e[:, c], minlength=n)
        Xc = X.copy()
        Xc[free] = 0.0
        rhs = (b - lap(Xc))[fidx]

        def apply(v):
            Y = np.zeros((n, 3))
            Y[fidx] = v
            return lap(Y)[fidx]

        X[fidx] = _cg(apply, rhs, X[fidx], diag[fidx])
    return X * scale + centre


# ---------------------------------------------------------------------------------------------
# Whole pipeline on world-space data (Blender-free) and the Blender layer
# ---------------------------------------------------------------------------------------------
def facet_field(P, T_all, masks, spec=None, debug=None):
    """World-space offsets (n,3) of the facet sculpt, and the per-vertex region weight (n,)."""
    spec = {**DEFAULT_SPEC, **(spec or {})}
    body = masks["body"]
    keep_tri = body[T_all].all(1)
    T = T_all[keep_tri]
    N, _ = vertex_normals(P, T)
    lm = landmarks(P, N, masks)
    used = np.zeros(len(P), bool)
    used[T.ravel()] = True
    edges, _ = cotan_edges(P, T)
    names = list(spec["regions"])
    weights = region_weights(P, N, masks, lm, edges)
    W = np.stack([weights[k] for k in names])
    dirs, labels = [], {}
    for r, name in enumerate(names):
        seeds, seed_names = region_seeds(spec["regions"][name])
        sel = W[r] > 0.3
        dirs.append(refine_seeds(seeds, N[sel], W[r][sel], spec["regions"][name]["spread"]))
        labels[name] = seed_names
    act = W.max(0) > 0.02
    dist = nearest_distance(P, P[act])
    guard = np.minimum(np.linalg.norm(P - lm["eye_l"], axis=1), np.linalg.norm(P - lm["eye_r"], axis=1))
    domain = used & (dist < spec["influence"])
    fixed = (dist > 0.6 * spec["influence"]) | (guard < spec["eye_guard"]) | masks["ears"]
    Td = T[domain[T].all(1)]
    rho = [spec["regions"][k]["rho"] for k in names]
    X = stylize(P, Td, W, dirs, rho, fixed | ~domain, spec["iterations"])
    off = np.where(domain[:, None], X - P, 0.0)
    if debug is not None:
        debug.update({"landmarks": lm, "weights": weights, "dirs": dict(zip(names, dirs)), "labels": labels,
                      "fixed": fixed, "domain": domain})
    return off, W.max(0)


def _masks(obj, names):
    out = {}
    for name in names:
        m = np.zeros(len(obj.data.vertices), bool)
        g = obj.vertex_groups.get(name)
        if g is not None:
            gi = g.index
            for v in obj.data.vertices:
                for e in v.groups:
                    if e.group == gi and e.weight >= 0.5:
                        m[v.index] = True
                        break
        out[name] = m
    return out


def mesh_world(obj):
    """World positions with the current shape-key mix, and the fan triangles."""
    me = obj.data
    n = len(me.vertices)
    base = np.empty(n * 3)
    keys = me.shape_keys
    if keys is None:
        me.vertices.foreach_get("co", base)
        co = base.reshape(-1, 3)
    else:
        keys.reference_key.data.foreach_get("co", base)
        co, tmp = base.copy(), np.empty(n * 3)
        for kb in keys.key_blocks:
            if kb == keys.reference_key or kb.mute or abs(kb.value) < 1e-6:
                continue
            kb.data.foreach_get("co", tmp)
            co += kb.value * (tmp - base)
        co = co.reshape(-1, 3)
    m = np.array(obj.matrix_world)
    ls = np.empty(len(me.polygons), np.int64)
    lt = np.empty(len(me.polygons), np.int64)
    lv = np.empty(len(me.loops), np.int64)
    me.polygons.foreach_get("loop_start", ls)
    me.polygons.foreach_get("loop_total", lt)
    me.loops.foreach_get("vertex_index", lv)
    return co @ m[:3, :3].T + m[:3, 3], fan_triangles(ls, lt, lv)


def add_facet_key(obj, spec=None, body_group="body", debug=None):
    """Compute the facet sculpt on an MPFB basemesh and store it as shape key `KEY_NAME` (value =
    spec["strength"]) plus the vertex group `GROUP_NAME` (region weights). Re-running replaces both."""
    spec = {**DEFAULT_SPEC, **(spec or {})}
    keys = obj.data.shape_keys
    if keys is not None and KEY_NAME in keys.key_blocks:
        obj.shape_key_remove(keys.key_blocks[KEY_NAME])
    P, T = mesh_world(obj)
    masks = _masks(obj, (body_group, "ears", "lips", "joint-l-eye", "joint-r-eye"))
    masks["body"] = masks.pop(body_group) if body_group != "body" else masks["body"]
    if not masks["body"].any():  # baked body: every vertex is skin
        masks["body"] = np.ones(len(P), bool)
    off, weight = facet_field(P, T, masks, spec, debug)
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
    idx = np.flatnonzero(weight > 1e-3)
    g.remove(list(range(len(P))))
    for v, wv in zip(idx.tolist(), weight[idx].tolist()):
        g.add([v], float(wv), "REPLACE")
    return kb
