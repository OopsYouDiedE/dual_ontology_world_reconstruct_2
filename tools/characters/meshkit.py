"""Shared mesh helpers for the character tools: GLB loading with rest-pose skinning, rigid fits,
topology, a front height-field face-feature detector and a small software renderer (read-only)."""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
from compare_meshes import Glb, world_matrices  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
FONT = next((p for p in ("C:/Windows/Fonts/msyh.ttc", "C:/Windows/Fonts/simhei.ttf") if Path(p).exists()), None)
LANDMARK_ZH = {"nose": "鼻尖", "eye_l": "左内眼角", "eye_r": "右内眼角", "brow_l": "左眉弓", "brow_r": "右眉弓",
               "mouth": "口裂中点", "mouth_l": "左嘴角", "mouth_r": "右嘴角", "chin": "下巴前点"}

def short(name: str) -> str:
    return name.split(":")[-1]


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


def vertex_normals(V: np.ndarray, T: np.ndarray, weld: np.ndarray) -> np.ndarray:
    """Area-weighted normals accumulated on welded positions, so UV seams do not split them."""
    n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    acc = np.zeros((weld.max() + 1, 3))
    for k in range(3):
        np.add.at(acc, weld[T[:, k]], n)
    acc /= np.maximum(np.linalg.norm(acc, axis=1, keepdims=True), 1e-12)
    return acc[weld]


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


def detect_landmarks(Zs, valid, xs, ys, mouth: np.ndarray) -> dict:
    """Same rules on every face, anchored on a known mouth centre (x, y): nose = most forward point
    15–60 mm above the mouth, inner eye corners = deepest local pits beside the nose bridge,
    brows/chin = local bulges above the eyes / below the mouth."""
    C = Zs - ndimage.gaussian_filter(Zs, 10)
    X, Y = np.meshgrid(xs, ys)
    mx, my = float(mouth[0]), float(mouth[1])

    def pick(mask, field, best):
        mask = mask & valid
        if not mask.any():
            return None
        vals = np.where(mask, field, np.nan)
        r, c = np.unravel_index(np.nanargmax(vals) if best == "max" else np.nanargmin(vals), vals.shape)
        return np.array([xs[c], ys[r], Zs[r, c]])

    out = {"nose": pick((np.abs(X - mx) < 0.012) & (Y > my + 0.015) & (Y < my + 0.06), Zs, "max")}
    nx_, ny_ = out["nose"][0], out["nose"][1]
    for side, sgn in (("l", 1), ("r", -1)):
        eye = pick((sgn * (X - nx_) > 0.012) & (sgn * (X - nx_) < 0.05) & (Y > ny_ + 0.012) & (Y < ny_ + 0.065), C, "min")
        out[f"eye_{side}"] = eye
        out[f"brow_{side}"] = None if eye is None else pick((np.abs(X - eye[0]) < 0.008) & (Y > eye[1] + 0.006) & (Y < eye[1] + 0.035), Zs, "max")
    out["chin"] = pick((np.abs(X - mx) < 0.01) & (Y > my - 0.06) & (Y < my - 0.025), Zs, "max")
    return out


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
