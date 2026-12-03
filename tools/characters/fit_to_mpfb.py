"""Register a hero GLB onto the MPFB2 R-05 reference and report what differs beyond structure (read-only).

Usage:
    python -I tools/characters/fit_to_mpfb.py [--source assets/characters/heroes/hale.glb]
        [--target assets/characters/mpfb/r05_formal.glb] [--out .runtime/mesh_fit/<source>]

Steps
  1. Pose: rotate each source bone onto the reference bone direction (twist ignored), so A/T-pose
     differences drop out ("pose-only" space keeps the source's own size).
  2. Fit: additionally land every mapped joint on the reference joint and scale each bone by the
     length ratio ("fitted" space), so proportions drop out too.
  3. Face: trimmed similarity ICP of the source face onto the R-05 face.
  4. Transfer the R-05 expression regions (from its ARKit/viseme morph targets) and landmarks.
  5. Report pose, proportions, girth, surface offset, facial resolution and wiring per region,
     with images, a JSON report and an NPZ correspondence for later blend-shape transfer.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage
from scipy.interpolate import RBFInterpolator
from scipy.spatial import cKDTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from compare_meshes import Glb, world_matrices  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SIDES = (("Left", "l"), ("Right", "r"))
FINGERS = (("Thumb", "thumb"), ("Index", "index"), ("Middle", "middle"), ("Ring", "ring"), ("Pinky", "pinky"))

# Mixamo -> UE/MPFB2 joints that sit at comparable anatomical spots. Spine/Spine1/Spine2 are left
# unmapped on purpose: the two rigs split the spine differently, so the chain runs Hips -> Neck.
BONE_MAP = {"Hips": "pelvis", "Neck": "neck_01", "Head": "head"}
CHILD = {"Hips": "Neck", "Neck": "Head"}
for side, s in SIDES:
    BONE_MAP |= {f"{side}Shoulder": f"clavicle_{s}", f"{side}Arm": f"upperarm_{s}", f"{side}ForeArm": f"lowerarm_{s}",
                 f"{side}Hand": f"hand_{s}", f"{side}UpLeg": f"thigh_{s}", f"{side}Leg": f"calf_{s}",
                 f"{side}Foot": f"foot_{s}", f"{side}ToeBase": f"ball_{s}"}
    CHILD |= {f"{side}Shoulder": f"{side}Arm", f"{side}Arm": f"{side}ForeArm", f"{side}ForeArm": f"{side}Hand",
              f"{side}Hand": f"{side}HandMiddle1", f"{side}UpLeg": f"{side}Leg", f"{side}Leg": f"{side}Foot",
              f"{side}Foot": f"{side}ToeBase"}
    for mix, ue in FINGERS:
        for k in (1, 2, 3):
            BONE_MAP[f"{side}Hand{mix}{k}"] = f"{ue}_0{k}_{s}"
        CHILD |= {f"{side}Hand{mix}1": f"{side}Hand{mix}2", f"{side}Hand{mix}2": f"{side}Hand{mix}3"}

GROUPS = {  # expression region -> R-05 morph-name prefixes
    "eyelid": ("eyeBlink", "eyeWide", "eyeSquint"),
    "brow": ("brow",),
    "mouth": ("mouth", "viseme_"),
    "jaw": ("jaw",),
    "cheek": ("cheek",),
    "nose": ("nose",),
}
GROUP_ZH = {"eyelid": "眼睑", "brow": "眉", "mouth": "嘴唇", "jaw": "下颌", "cheek": "脸颊", "nose": "鼻"}
GROUP_RGB = {"eyelid": (225, 60, 60), "brow": (240, 160, 40), "mouth": (60, 110, 230), "jaw": (60, 200, 215),
             "cheek": (90, 185, 90), "nose": (225, 205, 60), None: (205, 205, 205)}
REGION_ZH = {"head_neck": "头颈", "face": "其中：面部", "torso": "躯干", "arm": "手臂", "hand": "手", "leg": "腿", "foot": "脚"}
INNER_PARTS = ("Eyes", "Teeth", "Tongue")
FONT = next((p for p in ("C:/Windows/Fonts/msyh.ttc", "C:/Windows/Fonts/simhei.ttf") if Path(p).exists()), None)


def short(name: str) -> str:
    return name.split(":")[-1]


# ---------------------------------------------------------------- loading
def load(path: Path) -> dict:
    g = Glb(path)
    j = g.j
    worlds, parents = world_matrices(j)
    skin = j["skins"][0]
    joint_nodes = skin["joints"]
    inv = g.accessor(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    mats = np.stack([worlds[n] @ inv[k] for k, n in enumerate(joint_nodes)])
    names = [short(j["nodes"][n].get("name", str(n))) for n in joint_nodes]
    node_to_joint = {n: k for k, n in enumerate(joint_nodes)}
    jparent = []
    for n in joint_nodes:
        p = parents.get(n)
        while p is not None and p not in node_to_joint:
            p = parents.get(p)
        jparent.append(node_to_joint.get(p, -1))
    jpos = np.array([worlds[n][:3, 3] for n in joint_nodes])

    V, T, J, W, part_of, parts, morphs = [], [], [], [], [], [], {}
    offset = 0
    for node in j["nodes"]:
        if "mesh" not in node:
            continue
        mesh = j["meshes"][node["mesh"]]
        target_names = mesh.get("extras", {}).get("targetNames", [])
        for prim in mesh["primitives"]:
            a = prim["attributes"]
            pos = g.accessor(a["POSITION"]).astype(np.float64)
            tris = g.accessor(prim["indices"]).reshape(-1, 3).astype(np.int64)
            jj = g.accessor(a["JOINTS_0"]).astype(np.int64)
            ww = g.accessor(a["WEIGHTS_0"]).astype(np.float64)
            ww /= np.maximum(ww.sum(1, keepdims=True), 1e-9)
            lin = np.einsum("nk,nkij->nij", ww, mats[jj][:, :, :3, :3])
            posed = np.einsum("nk,nki->ni", ww, np.einsum("nkij,nj->nki", mats[jj][:, :, :3, :], np.c_[pos, np.ones(len(pos))]))
            for k, t in enumerate(prim.get("targets", [])):
                if "POSITION" in t and k < len(target_names):
                    morphs[(mesh.get("name", "mesh"), target_names[k])] = (offset, np.einsum("nij,nj->ni", lin, g.accessor(t["POSITION"]).astype(np.float64)))
            pname = mesh.get("name", "mesh")
            parts.append(pname)
            V.append(posed); T.append(tris + offset); J.append(jj); W.append(ww)
            part_of.append(np.full(len(pos), len(parts) - 1))
            offset += len(pos)
    V = np.concatenate(V)
    _, weld = np.unique(np.round(V, 5), axis=0, return_inverse=True)
    W_ = np.concatenate(W)
    J_ = np.concatenate(J)
    return {"path": path, "V": V, "T": np.concatenate(T), "J": J_, "W": W_, "part": np.concatenate(part_of),
            "parts": parts, "names": names, "jparent": np.array(jparent), "jpos": jpos, "morphs": morphs,
            "weld": weld.reshape(-1), "dominant": J_[np.arange(len(J_)), np.argmax(W_, 1)]}


def descendants(m: dict, root: str) -> set[int]:
    if root not in m["names"]:
        return set()
    out, stack = set(), [m["names"].index(root)]
    while stack:
        cur = stack.pop()
        out.add(cur)
        stack.extend(np.flatnonzero(m["jparent"] == cur).tolist())
    return out


def category(name: str) -> str:
    n = name.lower()
    if any(k in n for k in ("thumb", "index", "middle", "ring", "pinky")) or n.endswith("hand") or n.startswith("hand_"):
        return "hand"
    if any(k in n for k in ("clavicle", "shoulder", "upperarm", "lowerarm", "forearm")) or n.endswith("arm"):
        return "arm"
    if any(k in n for k in ("thigh", "calf", "upleg")) or n.endswith("leg"):
        return "leg"
    if any(k in n for k in ("foot", "ball", "toe")):
        return "foot"
    if "head" in n or "neck" in n or n in ("jaw", "eye_l", "eye_r"):
        return "head_neck"
    return "torso"


# ---------------------------------------------------------------- geometry helpers
def rot_align(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), float(np.dot(a, b))
    if c < -0.999999:
        axis = np.cross(a, [1, 0, 0]) if abs(a[0]) < 0.9 else np.cross(a, [0, 1, 0])
        axis /= np.linalg.norm(axis)
        return 2 * np.outer(axis, axis) - np.eye(3)
    vx = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + vx + vx @ vx / (1 + c)


def umeyama(A: np.ndarray, B: np.ndarray) -> tuple[float, np.ndarray, np.ndarray]:
    ma, mb = A.mean(0), B.mean(0)
    A0, B0 = A - ma, B - mb
    U, S, Vt = np.linalg.svd(B0.T @ A0 / len(A))
    D = np.eye(3)
    if np.linalg.det(U @ Vt) < 0:
        D[2, 2] = -1
    R = U @ D @ Vt
    s = float((S * np.diag(D)).sum() / ((A0 ** 2).sum() / len(A)))
    return s, R, mb - s * R @ ma


def tri_normals(V: np.ndarray, T: np.ndarray) -> np.ndarray:
    n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def sample_surface(V, T, count, rng):
    a = 0.5 * np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1)
    tri = rng.choice(len(T), size=count, p=a / a.sum())
    r1, r2 = np.sqrt(rng.random(count)), rng.random(count)
    p = (1 - r1)[:, None] * V[T[tri, 0]] + (r1 * (1 - r2))[:, None] * V[T[tri, 1]] + (r1 * r2)[:, None] * V[T[tri, 2]]
    return p, tri


# ---------------------------------------------------------------- registration
def pose_and_fit(src: dict, dst: dict) -> dict:
    sidx = {n: k for k, n in enumerate(src["names"])}
    didx = {n: k for k, n in enumerate(dst["names"])}
    P, Q = src["jpos"], dst["jpos"]
    n = len(P)
    G = np.tile(np.eye(3), (n, 1, 1))
    S = np.ones(n)
    order, seen = [], set()

    def visit(k):
        if k in seen:
            return
        if src["jparent"][k] >= 0:
            visit(src["jparent"][k])
        seen.add(k)
        order.append(k)

    for k in range(n):
        visit(k)
    s_global = float(np.ptp(dst["V"][:, 1]) / np.ptp(src["V"][:, 1]))
    angles = {}
    for k in order:
        name, p = src["names"][k], src["jparent"][k]
        child = CHILD.get(name)
        if child in sidx and name in BONE_MAP and child in BONE_MAP and BONE_MAP[name] in didx and BONE_MAP[child] in didx:
            h = P[sidx[child]] - P[k]
            r = Q[didx[BONE_MAP[child]]] - Q[didx[BONE_MAP[name]]]
            G[k] = rot_align(h, r)
            ratio = np.linalg.norm(r) / np.linalg.norm(h)
            S[k] = ratio if 0.6 < ratio < 1.6 else s_global
            angles[name] = float(np.degrees(np.arccos(np.clip(np.dot(h, r) / np.linalg.norm(h) / np.linalg.norm(r), -1, 1))))
        elif p >= 0:
            G[k], S[k] = G[p], S[p]
    N_pose, N_fit = np.zeros_like(P), np.zeros_like(P)
    for k in order:
        p, name = src["jparent"][k], src["names"][k]
        N_pose[k] = P[k] if p < 0 else N_pose[p] + G[p] @ (P[k] - P[p])
        if name in BONE_MAP and BONE_MAP[name] in didx:
            N_fit[k] = Q[didx[BONE_MAP[name]]]
        else:
            N_fit[k] = P[k] if p < 0 else N_fit[p] + S[p] * G[p] @ (P[k] - P[p])

    def skin(N, scale):
        V, J, W = src["V"], src["J"], src["W"]
        out = np.zeros_like(V)
        for k in range(J.shape[1]):
            b = J[:, k]
            sc = scale[b][:, None] if scale is not None else 1.0
            out += W[:, k:k + 1] * (N[b] + sc * np.einsum("nij,nj->ni", G[b], V - P[b]))
        return out

    posed = skin(N_pose, None)
    posed[:, 1] -= posed[:, 1].min() - dst["V"][:, 1].min()
    return {"posed": posed, "fitted": skin(N_fit, S), "N_pose": N_pose, "N_fit": N_fit, "G": G, "S": S,
            "angles": angles, "s_global": s_global}


def face_box(dst: dict) -> dict:
    eyes = dst["V"][dst["part"] == dst["parts"].index("Eyes")]
    eye_y = float(eyes[:, 1].mean())
    head_z = float(dst["jpos"][dst["names"].index("head")][2])
    return {"y0": eye_y - 0.135, "y1": eye_y + 0.07, "x": 0.085, "z": head_z, "eye_y": eye_y}


def in_box(V: np.ndarray, box: dict) -> np.ndarray:
    return (V[:, 1] > box["y0"]) & (V[:, 1] < box["y1"]) & (np.abs(V[:, 0]) < box["x"]) & (V[:, 2] > box["z"])


def face_icp(src_pts: np.ndarray, dst_pts: np.ndarray, iters=40, keep=0.8):
    tree = cKDTree(dst_pts)
    s, R, t = 1.0, np.eye(3), np.zeros(3)
    for _ in range(iters):
        cur = s * src_pts @ R.T + t
        d, i = tree.query(cur)
        sel = d <= np.quantile(d, keep)
        ds, dR, dt = umeyama(cur[sel], dst_pts[i[sel]])
        ds = float(np.clip(ds, 0.97, 1.03))
        s, R, t = ds * s, dR @ R, ds * dR @ t + dt
    d, _ = tree.query(s * src_pts @ R.T + t)
    return s, R, t, d


# ---------------------------------------------------------------- analysis
def expression_mags(dst: dict) -> tuple[np.ndarray, list[str]]:
    groups = list(GROUPS)
    mags = np.zeros((len(dst["V"]), len(groups)))
    for (part, name), (off, delta) in dst["morphs"].items():
        if part != "Academy_HeadBody":
            continue
        g = next((gi for gi, gname in enumerate(groups) if name.startswith(GROUPS[gname])), None)
        if g is None:
            continue
        m = np.linalg.norm(delta, axis=1)
        mags[off:off + len(m), g] = np.maximum(mags[off:off + len(m), g], m)
    return mags, groups


def label(mags: np.ndarray, groups: list[str], floor=0.0015) -> list:
    best = np.argmax(mags, 1)
    return [groups[b] if mags[i, b] > floor else None for i, b in enumerate(best)]


def quad_pairable(V, T, weld) -> np.ndarray:
    """Greedy pairing of triangles into well-shaped quads; returns a per-triangle bool."""
    t = weld[T]
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    tri_id = np.tile(np.arange(len(T)), 3)
    key = np.sort(e, 1)
    order = np.lexsort((key[:, 1], key[:, 0]))
    ks, ts = key[order], tri_id[order]
    same = np.all(ks[1:] == ks[:-1], axis=1)
    # only edges shared by exactly two triangles
    starts = np.flatnonzero(same & np.r_[True, ~same[:-1]] & np.r_[~same[1:], True])
    a_t, b_t, edge = ts[starts], ts[starts + 1], ks[starts]
    Vw = np.zeros((weld.max() + 1, 3))
    Vw[weld] = V
    tw = weld[T]

    def opposite(tr, ed):
        rows = tw[tr]
        mask = (rows != ed[:, :1]) & (rows != ed[:, 1:])
        return rows[np.arange(len(rows)), np.argmax(mask, 1)]

    c, d = opposite(a_t, edge), opposite(b_t, edge)
    quad = np.stack([Vw[c], Vw[edge[:, 0]], Vw[d], Vw[edge[:, 1]]], 1)
    sides = np.roll(quad, -1, 1) - quad
    prev = quad - np.roll(quad, 1, 1)
    cosang = np.einsum("nki,nki->nk", -prev, sides) / np.maximum(np.linalg.norm(prev, axis=2) * np.linalg.norm(sides, axis=2), 1e-12)
    ang_ok = np.all(np.abs(cosang) < np.cos(np.radians(45)), axis=1)
    na, nb = tri_normals(V, T)[a_t], tri_normals(V, T)[b_t]
    planar = np.einsum("ni,ni->n", na, nb) > np.cos(np.radians(30))
    diag = np.linalg.norm(Vw[edge[:, 0]] - Vw[edge[:, 1]], axis=1)
    diag_ok = diag >= 0.9 * np.linalg.norm(sides, axis=2).max(1)
    good = ang_ok & planar & diag_ok
    score = np.abs(cosang).max(1)
    paired = np.zeros(len(T), bool)
    for k in np.flatnonzero(good)[np.argsort(score[good])]:
        if not paired[a_t[k]] and not paired[b_t[k]]:
            paired[a_t[k]] = paired[b_t[k]] = True
    return paired


def wiring(V, T, weld, tri_mask) -> dict:
    T = T[tri_mask]
    if len(T) == 0:
        return {}
    a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    area = 0.5 * np.linalg.norm(np.cross(b - a, c - a), axis=1).sum()
    e = np.sort(np.concatenate([weld[T][:, [0, 1]], weld[T][:, [1, 2]], weld[T][:, [2, 0]]]), 1)
    e, first = np.unique(e, axis=0, return_index=True)
    allv = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])[first]
    L = np.linalg.norm(V[allv[:, 0]] - V[allv[:, 1]], axis=1)
    return {"tris": int(len(T)), "area_cm2": round(area * 1e4, 1), "tris_per_100cm2": round(len(T) / max(area * 1e4, 1e-9) * 100, 1),
            "edge_mm": round(float(L.mean() * 1000), 2), "edge_cv": round(float(L.std() / L.mean()), 2)}


def girth(Vs, axis0, axis1, sel, bins=16) -> float | None:
    """Mean of the outermost radius per angular bin over the middle 40% of a bone."""
    d = axis1 - axis0
    length = np.linalg.norm(d)
    if length < 1e-6 or sel.sum() < 20:
        return None
    d /= length
    rel = Vs[sel] - axis0
    u = rel @ d / length
    mid = (u > 0.3) & (u < 0.7)
    if mid.sum() < 12:
        return None
    radial = rel[mid] - np.outer(rel[mid] @ d, d)
    ref = np.cross(d, [0, 1, 0] if abs(d[1]) < 0.9 else [1, 0, 0])
    ref /= np.linalg.norm(ref)
    ang = np.arctan2(radial @ np.cross(d, ref), radial @ ref)
    r = np.linalg.norm(radial, axis=1)
    b = ((ang + np.pi) / (2 * np.pi) * bins).astype(int) % bins
    outer = [r[b == k].max() for k in range(bins) if np.any(b == k)]
    return float(np.mean(outer)) if len(outer) >= bins * 0.6 else None


def boundary_loops(V, T, weld) -> list[np.ndarray]:
    t = weld[T]
    e = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1)
    u, cnt = np.unique(e, axis=0, return_counts=True)
    open_e = u[cnt == 1]
    if len(open_e) == 0:
        return []
    Vw = np.zeros((weld.max() + 1, 3))
    Vw[weld] = V
    parent = {}

    def find(a):
        parent.setdefault(a, a)
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for a, b in open_e:
        parent[find(a)] = find(b)
    loops = {}
    for a in np.unique(open_e):
        loops.setdefault(find(a), []).append(a)
    first = np.zeros(weld.max() + 1, dtype=np.int64)
    first[weld[::-1]] = np.arange(len(weld))[::-1]
    return [first[np.array(v)] for v in loops.values()]


# ---------------------------------------------------------------- landmark detection on a front height field
LANDMARK_ZH = {"nose": "鼻尖", "eye_l": "左内眼角", "eye_r": "右内眼角", "brow_l": "左眉弓", "brow_r": "右眉弓",
               "mouth": "口裂中点", "mouth_l": "左嘴角", "mouth_r": "右嘴角", "chin": "下巴前点"}


def heightfield(V, T, xr=(-0.085, 0.085), yr=(1.45, 1.75), res=0.001):
    """Front-facing max-z height field (1 mm grid), smoothed, with a validity mask."""
    nx, ny = int((xr[1] - xr[0]) / res), int((yr[1] - yr[0]) / res)
    Z = np.full((ny, nx), -np.inf)
    P = np.c_[(V[:, 0] - xr[0]) / res, (yr[1] - V[:, 1]) / res, V[:, 2]]
    for tri in T:
        a, b, c = P[tri]
        x0, x1 = int(max(min(a[0], b[0], c[0]), 0)), int(min(max(a[0], b[0], c[0]) + 1, nx))
        y0, y1 = int(max(min(a[1], b[1], c[1]), 0)), int(min(max(a[1], b[1], c[1]) + 1, ny))
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if x1 <= x0 or y1 <= y0 or abs(den) < 1e-12:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        w0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den
        w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
        w2 = 1 - w0 - w1
        inside = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
        sub = Z[y0:y1, x0:x1]
        np.maximum(sub, np.where(inside, w0 * a[2] + w1 * b[2] + w2 * c[2], -np.inf), out=sub)
    valid = np.isfinite(Z)
    idx = ndimage.distance_transform_edt(~valid, return_distances=False, return_indices=True)
    xs = xr[0] + (np.arange(nx) + 0.5) * res
    ys = yr[1] - (np.arange(ny) + 0.5) * res
    return ndimage.gaussian_filter(Z[tuple(idx)], 1.5), valid, xs, ys


def detect_landmarks(Zs, valid, xs, ys) -> dict:
    """Same rules for both faces: nose = most forward, eyes/mouth = deepest local pits, brow/chin = local bulges."""
    C = Zs - ndimage.gaussian_filter(Zs, 10)
    X, Y = np.meshgrid(xs, ys)

    def pick(mask, field, best):
        mask = mask & valid
        if not mask.any():
            return None
        vals = np.where(mask, field, np.nan)
        r, c = np.unravel_index(np.nanargmax(vals) if best == "max" else np.nanargmin(vals), vals.shape)
        return np.array([xs[c], ys[r], Zs[r, c]])

    out = {"nose": pick((np.abs(X) < 0.012) & (Y > ys.min() + 0.06) & (Y < ys.max() - 0.06), Zs, "max")}
    ny_ = out["nose"][1]
    for side, sgn in (("l", 1), ("r", -1)):
        eye = pick((sgn * X > 0.015) & (sgn * X < 0.055) & (Y > ny_ + 0.012) & (Y < ny_ + 0.07), C, "min")
        out[f"eye_{side}"] = eye
        out[f"brow_{side}"] = pick((np.abs(X - eye[0]) < 0.008) & (Y > eye[1] + 0.006) & (Y < eye[1] + 0.035), Zs, "max")
    out["mouth"] = pick((np.abs(X) < 0.005) & (Y > ny_ - 0.055) & (Y < ny_ - 0.012), C, "min")
    my = out["mouth"][1]
    # mouth corners: walk outward along the lip crease until it fades to a third of its depth at the centre
    band = valid & (np.abs(Y - my) < 0.004)
    crease = np.where(band, C, np.inf).min(0)
    rows = np.where(band, C, np.inf).argmin(0)
    centre_col = int(np.argmin(np.abs(xs - out["mouth"][0])))
    for side, step in (("l", 1), ("r", -1)):
        col = centre_col
        while 0 <= col + step < len(xs) and abs(xs[col + step]) < 0.045 and crease[col + step] < crease[centre_col] / 3:
            col += step
        out[f"mouth_{side}"] = np.array([xs[col], ys[rows[col]], Zs[rows[col], col]])
    out["chin"] = pick((np.abs(X) < 0.01) & (Y > my - 0.06) & (Y < my - 0.025), Zs, "max")
    return out


def tps_warp(points, src_lm, dst_lm, anchors, centre, radius=0.09, fade=0.04):
    """Thin-plate-spline displacement pulling detected source features onto the reference ones."""
    keys = [k for k in src_lm if src_lm[k] is not None and dst_lm.get(k) is not None and not k.startswith("brow")]
    S = np.r_[np.array([src_lm[k] for k in keys]), anchors]
    D = np.r_[np.array([dst_lm[k] - src_lm[k] for k in keys]), np.zeros_like(anchors)]
    disp = RBFInterpolator(S, D, kernel="thin_plate_spline", smoothing=1e-7)(points)
    w = np.clip((radius + fade - np.linalg.norm(points - centre, axis=1)) / fade, 0, 1)
    return points + disp * w[:, None], keys


# ---------------------------------------------------------------- rendering
def render(V, T, rgb, view, box, height_px, wire=None):
    if view == "front":
        X, Y, D = V[:, 0], V[:, 1], V[:, 2]
    elif view == "side":
        X, Y, D = V[:, 2], V[:, 1], V[:, 0]
    else:  # back
        X, Y, D = -V[:, 0], V[:, 1], -V[:, 2]
    x0, x1, y0, y1 = box
    scale = height_px / (y1 - y0)
    w = int((x1 - x0) * scale)
    img = Image.new("RGB", (w, height_px), (250, 249, 246))
    draw = ImageDraw.Draw(img)
    view_dir = {"front": [0, 0, 1], "side": [1, 0, 0], "back": [0, 0, -1]}[view]
    n = tri_normals(V, T)
    facing = n @ np.array(view_dir)
    light = n @ (np.array(view_dir) * 0.8 + np.array([0.3, 0.5, 0.0]))
    shade = 0.45 + 0.55 * np.clip(light / np.linalg.norm(np.array(view_dir) * 0.8 + [0.3, 0.5, 0]), 0, 1)
    px = np.stack([(X - x0) * scale, (y1 - Y) * scale], 1)
    depth = D[T].mean(1)
    keep = (facing > -0.05)
    for k in np.flatnonzero(keep)[np.argsort(depth[keep])]:
        col = tuple(int(c * shade[k]) for c in rgb[k])
        pts = [tuple(px[i]) for i in T[k]]
        draw.polygon(pts, fill=col, outline=wire if wire else None)
    return img


def panel(images, titles, path):
    font = ImageFont.truetype(FONT, 22) if FONT else ImageFont.load_default()
    pad, head = 12, 40
    w = sum(i.width for i in images) + pad * (len(images) + 1)
    h = max(i.height for i in images) + head + pad
    out = Image.new("RGB", (w, h), (255, 255, 255))
    d = ImageDraw.Draw(out)
    x = pad
    for img, t in zip(images, titles):
        out.paste(img, (x, head))
        d.text((x, 8), t, fill=(30, 30, 30), font=font)
        x += img.width + pad
    out.save(path)


def tri_rgb_from_vertex(T, vrgb):
    return np.asarray(vrgb, dtype=float)[T].mean(1)


def diverging(d_cm, lo=-3.0, hi=6.0):
    d = np.asarray(d_cm, float)
    out = np.zeros((len(d), 3))
    neg = d < 0
    tn = np.clip(d[neg] / lo, 0, 1)
    out[neg] = np.c_[255 - 190 * tn, 255 - 120 * tn, 255 - 10 * tn]
    tp = np.clip(d[~neg] / hi, 0, 1)
    out[~neg] = np.c_[255 - 10 * tp, 255 - 190 * tp, 255 - 200 * tp]
    return out


# ---------------------------------------------------------------- main
def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--source", type=Path, default=ROOT / "assets/characters/heroes/hale.glb")
    ap.add_argument("--target", type=Path, default=ROOT / "assets/characters/mpfb/r05_formal.glb")
    ap.add_argument("--out", type=Path)
    args = ap.parse_args()
    out = args.out or ROOT / ".runtime" / "mesh_fit" / args.source.stem
    out.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(7)

    src, dst = load(args.source.resolve()), load(args.target.resolve())
    sname, dname = args.source.stem, args.target.stem
    reg = pose_and_fit(src, dst)
    box = face_box(dst)
    inner = np.isin(dst["part"], [dst["parts"].index(p) for p in INNER_PARTS if p in dst["parts"]])
    outer_tris = ~inner[dst["T"]].any(1)
    body_part = dst["parts"].index("Academy_HeadBody")
    src_head = descendants(src, "Head")
    dst_head = descendants(dst, "head")
    s_cat = np.array([category(src["names"][b]) for b in src["dominant"]])
    d_cat = np.array([category(dst["names"][b]) for b in dst["dominant"]])

    # --- surface offset (fitted source -> R-05 outer surface)
    pts, tri = sample_surface(dst["V"], dst["T"][outer_tris], 400_000, rng)
    tn = tri_normals(dst["V"], dst["T"][outer_tris])[tri]
    dist, nn = cKDTree(pts).query(reg["fitted"])
    signed = np.einsum("ni,ni->n", reg["fitted"] - pts[nn], tn[nn])
    signed = np.sign(signed) * dist

    # --- face ICP on R-05 skin
    d_face = (dst["part"] == body_part) & in_box(dst["V"], box)
    s_face_sel = in_box(reg["fitted"], box) & np.isin(src["dominant"], list(src_head))
    s_, R_, t_, icp_d = face_icp(reg["fitted"][s_face_sel], dst["V"][d_face])
    face_icp_only = s_ * reg["fitted"] @ R_.T + t_

    # --- landmark-driven non-rigid refinement (same detector on both faces)
    d_hf_tris = ((dst["part"][dst["T"][:, 0]] == body_part) | (dst["part"][dst["T"][:, 0]] == dst["parts"].index("Eyes")))
    d_hf_tris &= np.isin(dst["dominant"][dst["T"][:, 0]], list(dst_head))
    s_hf_tris = np.isin(src["dominant"][src["T"][:, 0]], list(src_head))
    yr = (box["y0"] - 0.03, box["y1"] + 0.02)
    d_lm = detect_landmarks(*heightfield(dst["V"], dst["T"][d_hf_tris], yr=yr))
    s_lm = detect_landmarks(*heightfield(face_icp_only, src["T"][s_hf_tris], yr=yr))

    def mouth_from_opening(V, T, weld, lms):
        """If the mesh has a lip opening (boundary loop) at the crease, its ends are the mouth corners."""
        for L in boundary_loops(V, T, weld):
            pts = V[L]
            if len(L) >= 8 and np.linalg.norm(pts.mean(0)[:2] - lms["mouth"][:2]) < 0.02 and np.ptp(pts[:, 0]) > 0.02:
                lms["mouth_l"], lms["mouth_r"] = pts[np.argmax(pts[:, 0])], pts[np.argmin(pts[:, 0])]
                lms["mouth"] = pts.mean(0)
                return True
        return False

    d_body_tris = dst["T"][dst["part"][dst["T"][:, 0]] == body_part]
    mouth_open = {"r05": mouth_from_opening(dst["V"], d_body_tris, dst["weld"], d_lm),
                  sname: mouth_from_opening(face_icp_only, src["T"], src["weld"], s_lm)}
    if not mouth_open["r05"]:  # the reference carries ground truth: the vertices mouthSmile moves most
        for side, morph in (("l", "mouthSmileLeft"), ("r", "mouthSmileRight")):
            off, delta = dst["morphs"][("Academy_HeadBody", morph)]
            d_lm[f"mouth_{side}"] = dst["V"][off + int(np.argmax(np.linalg.norm(delta, axis=1)))]
        mouth_open["r05"] = "表情键真值"
    # similarity from the detected features first (the two rigs put the head joint at different heights,
    # so the body fit leaves the face several cm off), then a thin-plate spline for what is left
    # brow bulges are found on both faces but are not the same anatomical spot (bare forehead vs brow ridge),
    # so they are reported and left out of the alignment
    common = [k for k in s_lm if s_lm[k] is not None and d_lm.get(k) is not None and not k.startswith("brow")]
    ls, lR, lt = umeyama(np.array([s_lm[k] for k in common]), np.array([d_lm[k] for k in common]))
    face_icp_only = ls * face_icp_only @ lR.T + lt
    s_lm = {k: (None if v is None else ls * lR @ v + lt) for k, v in s_lm.items()}
    lm_resid = {k: round(float(np.linalg.norm(s_lm[k] - d_lm[k]) * 1000), 1) for k in common}
    head_v = np.isin(src["dominant"], list(src_head))
    far = head_v & ~in_box(face_icp_only, {**box, "y0": box["y0"] - 0.03, "y1": box["y1"] + 0.03, "x": 0.1})
    anchors = face_icp_only[rng.choice(np.flatnonzero(far), size=min(60, int(far.sum())), replace=False)]
    centre = np.array([0.0, box["eye_y"] - 0.04, box["z"] + 0.06])
    face_src = face_icp_only.copy()
    face_src[head_v], used_keys = tps_warp(face_icp_only[head_v], s_lm, d_lm, anchors, centre)

    # --- expression regions transferred onto the source
    mags, groups = expression_mags(dst)
    d_label = label(mags, groups)
    body_idx = np.flatnonzero(dst["part"] == body_part)
    tree_body = cKDTree(dst["V"][body_idx])
    fd, fi = tree_body.query(face_src)
    near = (fd < 0.015) & np.isin(src["dominant"], list(src_head))
    s_mags = np.where(near[:, None], mags[body_idx[fi]], 0.0)
    s_label = label(s_mags, groups)

    def region_count(m, labels, weld, mask):
        res = {}
        for gname in groups:
            sel = mask & np.array([l == gname for l in labels])
            res[gname] = int(len(np.unique(weld[sel])))
        return res

    d_counts = region_count(dst, d_label, dst["weld"], dst["part"] == body_part)
    s_counts = region_count(src, s_label, src["weld"], np.ones(len(src["V"]), bool))

    # --- landmarks (R-05) and their nearest source vertex
    def argmax_morph(name):
        off, delta = dst["morphs"][("Academy_HeadBody", name)]
        return off + int(np.argmax(np.linalg.norm(delta, axis=1)))

    eyes = dst["V"][dst["part"] == dst["parts"].index("Eyes")]
    lm = {
        "左眼瞳孔前缘": eyes[eyes[:, 0] > 0][np.argmax(eyes[eyes[:, 0] > 0][:, 2])],
        "右眼瞳孔前缘": eyes[eyes[:, 0] < 0][np.argmax(eyes[eyes[:, 0] < 0][:, 2])],
        "左上眼睑中点": dst["V"][argmax_morph("eyeBlinkLeft")],
        "右上眼睑中点": dst["V"][argmax_morph("eyeBlinkRight")],
        "眉心（内眉）": dst["V"][argmax_morph("browInnerUp")],
        "鼻尖": dst["V"][d_face][np.argmax(dst["V"][d_face][:, 2])],
        "左嘴角": dst["V"][argmax_morph("mouthSmileLeft")],
        "右嘴角": dst["V"][argmax_morph("mouthSmileRight")],
        "下巴（张口位移最大）": dst["V"][argmax_morph("jawOpen")],
    }
    tree_face_src = cKDTree(face_src)
    tree_icp = cKDTree(face_icp_only)
    detection = []
    morph_ref = {"nose": "鼻尖"}
    for k, zh in LANDMARK_ZH.items():
        sp, dp = s_lm.get(k), d_lm.get(k)
        row = {"特征点": zh, f"{sname} 顶点": None, f"{sname} 静止坐标 m": None, "相似对齐后偏差 xyz mm": None, "R-05 检测 vs 表情键 mm": None}
        if sp is not None:
            _, vi = tree_icp.query(sp)
            row[f"{sname} 顶点"], row[f"{sname} 静止坐标 m"] = int(vi), np.round(src["V"][vi], 4).tolist()
        if sp is not None and dp is not None:
            row["相似对齐后偏差 xyz mm"] = np.round((sp - dp) * 1000, 1).tolist()
        if k in morph_ref and dp is not None:
            row["R-05 检测 vs 表情键 mm"] = round(float(np.linalg.norm(dp[:2] - lm[morph_ref[k]][:2]) * 1000), 1)
        detection.append(row)
    landmarks = {}
    for k, p in lm.items():
        dd, ii = tree_face_src.query(p)
        landmarks[k] = {"r05_m": np.round(p, 4).tolist(), "source_vertex": int(ii), "gap_mm": round(float(dd * 1000), 1),
                        "source_rest_m": np.round(src["V"][ii], 4).tolist()}

    # --- openings on the source near the face
    loops = boundary_loops(src["V"], src["T"], src["weld"])
    loop_info = []
    for L in loops:
        c = face_src[L].mean(0)
        nearest = min(lm, key=lambda k: np.linalg.norm(c - lm[k]))
        loop_info.append({"edges": int(len(L)), "centre_rest_m": np.round(src["V"][L].mean(0), 3).tolist(),
                          "near_landmark": nearest, "landmark_gap_mm": round(float(np.linalg.norm(c - lm[nearest]) * 1000), 1)})

    # --- proportions and pose
    sidx = {n: k for k, n in enumerate(src["names"])}
    didx = {n: k for k, n in enumerate(dst["names"])}
    s_h, d_h = float(np.ptp(src["V"][:, 1])), float(np.ptp(dst["V"][:, 1]))

    def seg(m, idx, a, b):
        return float(np.linalg.norm(m["jpos"][idx[a]] - m["jpos"][idx[b]]))

    prop_rows = [
        ("骨盆→颈", ("Hips", "Neck"), ("pelvis", "neck_01")),
        ("颈→头", ("Neck", "Head"), ("neck_01", "head")),
        ("肩宽（两上臂根）", ("LeftArm", "RightArm"), ("upperarm_l", "upperarm_r")),
        ("上臂", ("LeftArm", "LeftForeArm"), ("upperarm_l", "lowerarm_l")),
        ("前臂", ("LeftForeArm", "LeftHand"), ("lowerarm_l", "hand_l")),
        ("髋宽（两大腿根）", ("LeftUpLeg", "RightUpLeg"), ("thigh_l", "thigh_r")),
        ("大腿", ("LeftUpLeg", "LeftLeg"), ("thigh_l", "calf_l")),
        ("小腿", ("LeftLeg", "LeftFoot"), ("calf_l", "foot_l")),
        ("头骨关节离地", None, None),
    ]
    proportions = []
    for zh, sa, da in prop_rows:
        if sa is None:
            sv, dv = float(src["jpos"][sidx["Head"]][1] - src["V"][:, 1].min()), float(dst["jpos"][didx["head"]][1] - dst["V"][:, 1].min())
        else:
            sv, dv = seg(src, sidx, *sa), seg(dst, didx, *da)
        proportions.append({"段": zh, sname + "_cm": round(sv * 100, 1), dname + "_cm": round(dv * 100, 1),
                            sname + "_占身高": round(sv / s_h, 3), dname + "_占身高": round(dv / d_h, 3)})

    # --- girth in pose-only space (outer shell, real size)
    girth_rows = []
    d_outer_vertex = np.zeros(len(dst["V"]), bool)
    d_outer_vertex[dst["T"][outer_tris].ravel()] = True
    hidden_skin = (dst["part"] == body_part) & np.isin(d_cat, ["torso", "arm", "leg", "foot"])
    d_shell = d_outer_vertex & ~hidden_skin
    for zh, sj, sc, dj, dc in [("胸（脊柱上段）", "Spine1", "Neck", "spine_02", "neck_01"), ("腰腹", "Hips", "Spine1", "pelvis", "spine_02"),
                               ("上臂", "LeftArm", "LeftForeArm", "upperarm_l", "lowerarm_l"), ("前臂", "LeftForeArm", "LeftHand", "lowerarm_l", "hand_l"),
                               ("大腿", "LeftUpLeg", "LeftLeg", "thigh_l", "calf_l"), ("小腿", "LeftLeg", "LeftFoot", "calf_l", "foot_l"),
                               ("颈", "Neck", "Head", "neck_01", "head")]:
        s_sel = np.isin(src["dominant"], [sidx[sj]] + ([sidx["Spine2"]] if sj == "Spine1" else []) + ([sidx["Spine"]] if sj == "Hips" else []))
        d_sel = d_shell & np.isin(dst["dominant"], [didx[dj]] + ([didx["spine_03"]] if dj == "spine_02" else []) + ([didx["spine_01"]] if dj == "pelvis" else []))
        gs = girth(reg["posed"], reg["N_pose"][sidx[sj]], reg["N_pose"][sidx[sc]], s_sel)
        gd = girth(dst["V"], dst["jpos"][didx[dj]], dst["jpos"][didx[dc]], d_sel)
        girth_rows.append({"部位": zh, sname + "_半径cm": None if gs is None else round(gs * 100, 1),
                           dname + "_半径cm": None if gd is None else round(gd * 100, 1),
                           "差cm": None if gs is None or gd is None else round((gs - gd) * 100, 1)})

    # --- surface offset per region
    offset_rows = []
    for cat in ("head_neck", "torso", "arm", "hand", "leg", "foot"):
        sel = s_cat == cat
        if sel.any():
            v = signed[sel] * 100
            offset_rows.append({"区域": REGION_ZH[cat], "均值cm": round(float(np.mean(v)), 2), "中位cm": round(float(np.median(v)), 2),
                                "P10cm": round(float(np.percentile(v, 10)), 2), "P90cm": round(float(np.percentile(v, 90)), 2)})

    # --- wiring per region (R-05 uses the visible layer only)
    def tri_cat(m, cats):
        tc = cats[m["T"]]
        return np.array([max(set(r), key=list(r).count) for r in tc])

    s_tc, d_tc = tri_cat(src, s_cat), tri_cat(dst, d_cat)
    d_visible = outer_tris & ~((dst["part"][dst["T"][:, 0]] == body_part) & np.isin(d_tc, ["torso", "arm", "leg", "foot"]))
    s_quad = quad_pairable(src["V"], src["T"], src["weld"])
    d_quad = quad_pairable(dst["V"], dst["T"], dst["weld"])
    s_face_tri = in_box(face_src, box)[src["T"]].all(1)
    d_face_tri = (in_box(dst["V"], box)[dst["T"]].all(1)) & (dst["part"][dst["T"][:, 0]] == body_part)
    wiring_rows = []
    for cat in ("head_neck", "face", "torso", "arm", "hand", "leg", "foot"):
        sm = s_face_tri if cat == "face" else s_tc == cat
        dm = d_face_tri if cat == "face" else (d_tc == cat) & d_visible
        ws, wd = wiring(src["V"], src["T"], src["weld"], sm), wiring(dst["V"], dst["T"], dst["weld"], dm)
        wiring_rows.append({"区域": REGION_ZH[cat],
                            "三角面": f'{ws.get("tris", 0)} / {wd.get("tris", 0)}',
                            "每100cm²面数": f'{ws.get("tris_per_100cm2")} / {wd.get("tris_per_100cm2")}',
                            "平均边长mm": f'{ws.get("edge_mm")} / {wd.get("edge_mm")}',
                            "边长离散CV": f'{ws.get("edge_cv")} / {wd.get("edge_cv")}',
                            "可配成规整四边形%": f'{round(100 * s_quad[sm].mean()) if sm.any() else "—"} / {round(100 * d_quad[dm].mean()) if dm.any() else "—"}'})

    # --- images
    s_rgb = np.full((len(src["T"]), 3), 196.0)
    d_rgb = np.array([(170, 170, 178) if dst["parts"][p] not in INNER_PARTS else (120, 120, 120) for p in dst["part"][dst["T"][:, 0]]], float)
    full = (-0.65, 0.65, -0.02, 1.95)
    side = (-0.4, 0.4, -0.02, 1.95)
    panel([render(dst["V"], dst["T"][outer_tris], d_rgb[outer_tris], "front", full, 760),
           render(src["V"], src["T"], s_rgb, "front", full, 760),
           render(reg["posed"], src["T"], s_rgb, "front", full, 760),
           render(reg["fitted"], src["T"], diverging(signed * 100)[src["T"]].mean(1), "front", full, 760),
           render(reg["fitted"], src["T"], diverging(signed * 100)[src["T"]].mean(1), "back", full, 760)],
          [dname, f"{sname} 原始", f"{sname} 姿势归一", "贴合后偏差（正面）", "贴合后偏差（背面）"], out / "body.png")
    panel([render(dst["V"], dst["T"][outer_tris], d_rgb[outer_tris], "side", side, 760),
           render(reg["posed"], src["T"], s_rgb, "side", side, 760),
           render(reg["fitted"], src["T"], diverging(signed * 100)[src["T"]].mean(1), "side", side, 760)],
          [f"{dname} 侧面", f"{sname} 姿势归一 侧面", "贴合后偏差 侧面"], out / "body_side.png")

    fx = (-0.11, 0.11, box["y0"] - 0.03, box["y1"] + 0.06)
    d_head_tris = (dst["part"][dst["T"][:, 0]] == body_part) | (dst["part"][dst["T"][:, 0]] == dst["parts"].index("Eyes"))
    d_head_tris &= np.isin(dst["dominant"][dst["T"][:, 0]], list(dst_head))
    s_head_tris = np.isin(src["dominant"][src["T"][:, 0]], list(src_head))
    d_reg_rgb = tri_rgb_from_vertex(dst["T"], [GROUP_RGB[l] for l in d_label])
    s_reg_rgb = tri_rgb_from_vertex(src["T"], [GROUP_RGB[l] for l in s_label])
    panel([render(dst["V"], dst["T"][d_head_tris], d_reg_rgb[d_head_tris], "front", fx, 620),
           render(face_src, src["T"][s_head_tris], s_reg_rgb[s_head_tris], "front", fx, 620),
           render(dst["V"], dst["T"][d_head_tris], d_reg_rgb[d_head_tris], "side", (-0.05, 0.17, fx[2], fx[3]), 620),
           render(face_src, src["T"][s_head_tris], s_reg_rgb[s_head_tris], "side", (-0.05, 0.17, fx[2], fx[3]), 620)],
          [f"{dname} 表情区域", f"{sname} 映射到的区域", f"{dname} 侧面", f"{sname} 侧面"], out / "face_regions.png")
    panel([render(dst["V"], dst["T"][d_head_tris], np.full((d_head_tris.sum(), 3), 235.0), "front", fx, 620, wire=(60, 60, 70)),
           render(face_src, src["T"][s_head_tris], np.full((s_head_tris.sum(), 3), 235.0), "front", fx, 620, wire=(60, 60, 70))],
          [f"{dname} 面部布线", f"{sname} 面部布线"], out / "face_wire.png")

    def mark(img, lms, view_box, h_px, colour):
        d = ImageDraw.Draw(img)
        sc = h_px / (view_box[3] - view_box[2])
        for p in lms.values():
            if p is not None:
                x, y = (p[0] - view_box[0]) * sc, (view_box[3] - p[1]) * sc
                d.ellipse([x - 6, y - 6, x + 6, y + 6], outline=colour, width=3)
        return img

    grey = lambda n: np.full((n, 3), 225.0)  # noqa: E731
    panel([mark(render(dst["V"], dst["T"][d_head_tris], grey(d_head_tris.sum()), "front", fx, 620), d_lm, fx, 620, (220, 40, 40)),
           mark(render(face_icp_only, src["T"][s_head_tris], grey(s_head_tris.sum()), "front", fx, 620), s_lm, fx, 620, (220, 40, 40)),
           mark(render(face_src, src["T"][s_head_tris], grey(s_head_tris.sum()), "front", fx, 620), d_lm, fx, 620, (40, 90, 220))],
          [f"{dname} 检测到的特征点", f"{sname} 检测到的特征点", f"{sname} 形变后（蓝圈 = R-05 位置）"], out / "face_landmarks.png")

    np.savez_compressed(out / "correspondence.npz", fitted=reg["fitted"], face=face_src, r05_body_vertex=body_idx[fi], face_gap=fd,
                        region_mags=s_mags, groups=np.array(groups), signed_offset=signed, face_similarity=np.r_[s_, t_, R_.ravel()])
    report = {"source": str(args.source), "target": str(args.target), "pose_angle_deg": {k: round(v, 1) for k, v in reg["angles"].items()},
              "proportions": proportions, "girth": girth_rows, "surface_offset": offset_rows, "wiring": wiring_rows,
              "face_icp": {"scale": round(s_, 4), "residual_mm_median": round(float(np.median(icp_d) * 1000), 2),
                           "residual_mm_p90": round(float(np.percentile(icp_d, 90) * 1000), 2), "points": int(s_face_sel.sum())},
              "expression_vertices": {"r05": d_counts, sname: s_counts}, "landmarks": landmarks, "detected": detection, "tps_keys": used_keys, "mouth_from_opening": mouth_open, "landmark_similarity": {"scale": round(ls, 4), "translation_mm": np.round(lt * 1000, 1).tolist(), "residual_mm": lm_resid}, "openings": loop_info}
    (out / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")
    (out / "report.md").write_text(markdown(report, sname, dname), encoding="utf-8")
    print(markdown(report, sname, dname))


def table(rows: list[dict]) -> list[str]:
    if not rows:
        return ["（无）"]
    keys = list(rows[0])
    return ["| " + " | ".join(keys) + " |", "|" + "---|" * len(keys)] + ["| " + " | ".join("—" if r[k] is None else str(r[k]) for k in keys) + " |" for r in rows]


def markdown(r: dict, s: str, d: str) -> str:
    key = ["upperarm", "Arm", "ForeArm", "UpLeg", "Leg", "Hips", "Neck", "Shoulder"]
    angles = [{"骨": k, "与 R-05 方向夹角°": v} for k, v in r["pose_angle_deg"].items() if k.startswith("Left") or k in ("Hips", "Neck")]
    angles = [a for a in angles if "Hand" not in a["骨"] or a["骨"] == "LeftHand"]
    lines = [f"# {s} → {d} 贴合报告", "", "图：body.png、body_side.png、face_landmarks.png、face_regions.png、face_wire.png", "",
             "## 1. 姿势差（已在比较前归一）", ""] + table(angles) + [
             "", "## 2. 比例（骨骼关节间距）", ""] + table(r["proportions"]) + [
             "", "## 3. 形体粗细（姿势归一、真实尺寸，外壳半径）", ""] + table(r["girth"]) + [
             "", "## 4. 贴合后表面偏差（正 = 比 R-05 外层更鼓）", ""] + table(r["surface_offset"]) + [
             "", f"## 5. 面部对齐与表情区域", "",
             f"- 面部 ICP：缩放 {r['face_icp']['scale']}，残差中位 {r['face_icp']['residual_mm_median']} mm，P90 {r['face_icp']['residual_mm_p90']} mm（{r['face_icp']['points']} 点）", ""]
    rows = [{"区域": GROUP_ZH[g], f"{d} 顶点": r["expression_vertices"]["r05"][g], f"{s} 顶点": r["expression_vertices"][s][g]} for g in GROUPS]
    lines += table(rows) + ["", "### 几何检测的特征点（两张脸同一检测器；偏差 = 按特征点相似对齐后、薄板样条前，源相对 R-05 的 x/y/z 偏移）", ""]
    lines += table(r["detected"])
    sim = r["landmark_similarity"]
    lines += ["", f"- 嘴角取自唇缝开口两端：{r['mouth_from_opening']}"]
    lines += [f"- 按特征点做相似对齐：缩放 {sim['scale']}，之后各点残差 mm：{sim['residual_mm']}（再由薄板样条消除）"]
    lines += ["", "### R-05 表情键特征点 → 形变后最近的源顶点", ""]
    lines += table([{"特征点": k, "源顶点": v["source_vertex"], "间距mm": v["gap_mm"], f"{s} 静止坐标 m": v["source_rest_m"]} for k, v in r["landmarks"].items()])
    lines += ["", "### 开口（边界环）", ""] + table([{"边数": o["edges"], "中心 m": o["centre_rest_m"], "最近特征点": o["near_landmark"], "距离mm": o["landmark_gap_mm"]} for o in r["openings"]])
    lines += ["", f"## 6. 布线（{s} / {d}；R-05 只计可见层：衣服、鞋、头手皮肤、头发）", ""] + table(r["wiring"])
    lines += ["", "说明：可配成规整四边形% = 相邻两三角能拼成内角 45°–135°、近平面、以共享边为对角线的四边形的比例；整洁的四边形拓扑三角化后接近 100%。"]
    return "\n".join(lines) + "\n"


if __name__ == "__main__":
    main()
