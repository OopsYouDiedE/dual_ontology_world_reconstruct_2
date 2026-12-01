"""Fit MPFB2 (MakeHuman) face-shape parameters to each hero's face. Read-only on project assets.

1. Export (inside Blender 4.2 with the MPFB 2.0.18 extension enabled):
     blender -b --python tools/character_pipeline/mpfb_face_fit.py -- export --gender 1.0 --out .runtime/mpfb/base_male.npz
   Builds a default MPFB2 human with the given gender and dumps the base mesh plus every face-shape
   target (nose, mouth, eyes, eyebrows, chin, cheek, forehead, head) as per-vertex deltas, converted to
   glTF axes (+Y up, +Z forward, +X = the character's left), metres.

2. Fit (plain Python):
     python -I tools/character_pipeline/mpfb_face_fit.py fit [--hero hale ...]
   Anchors both faces on the mouth (the hero's lip opening), finds nose / inner eye corners / chin with
   the same detector, then alternates: match MPFB face vertices to the hero's skin, solve the target
   weights (bounded linear least squares, point-to-plane, landmark terms, ridge) and the similarity
   transform. Writes .runtime/mpfb_fit/<hero>/recipe.json (MPFB target weights) and comparison images.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GROUPS = ("nose", "mouth", "eyes", "eyebrows", "chin", "cheek", "forehead", "head")
HEROES = {"detective": 1.0, "hale": 1.0, "quer": 0.0, "lucian": 1.0}  # MPFB gender macro per hero
FIT_KEYS = ("nose", "eye_l", "eye_r", "mouth", "mouth_l", "mouth_r", "chin")


# ============================================================== Blender side
def blender_export(argv: list[str]) -> None:
    import bpy
    import numpy as np
    from bl_ext.user_default.mpfb.services.humanservice import HumanService
    from bl_ext.user_default.mpfb.services.targetservice import TargetService

    ap = argparse.ArgumentParser()
    ap.add_argument("--gender", type=float, default=1.0)
    ap.add_argument("--out", type=Path, required=True)
    args = ap.parse_args(argv)

    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    macro = TargetService.get_default_macro_info_dict()
    macro["gender"] = args.gender
    human = HumanService.create_human(mask_helpers=False, detailed_helpers=False, extra_vertex_groups=True,
                                      feet_on_ground=True, scale=0.1, macro_detail_dict=macro)
    mesh = human.data
    n = len(mesh.vertices)

    def to_gltf(a):
        return np.c_[a[:, 0], a[:, 2], -a[:, 1]]

    def coords(block):
        buf = np.empty(n * 3, dtype=np.float64)
        block.data.foreach_get("co", buf)
        return buf.reshape(n, 3)

    keys = mesh.shape_keys.key_blocks
    basis = coords(keys[0])
    mixed = basis.copy()
    for kb in keys[1:]:
        if kb.value:
            mixed += kb.value * (coords(kb) - basis)

    catalogue = json.loads((Path(TargetService.target_full_path("nose-base-up")).parents[1] / "target.json").read_text(encoding="utf-8"))
    variables, deltas = [], []
    for group in GROUPS:
        for cat in catalogue[group]["categories"]:
            opp = cat.get("opposites")
            if not opp:
                continue
            for sign in ("positive", "negative"):
                names = [opp.get(f"{sign}-{side}", "") for side in ("left", "right", "unsided")]
                names = [x for x in names if x]
                if not names:
                    continue
                total = np.zeros((n, 3))
                for name in names:
                    path = TargetService.target_full_path(name)
                    if not path:
                        continue
                    kb = TargetService.load_target(human, path, weight=0.0, name=name)
                    total += coords(kb) - basis
                    human.shape_key_remove(kb)
                if np.abs(total).max() > 0:
                    variables.append({"group": group, "category": cat["name"], "sign": sign, "targets": names})
                    deltas.append(to_gltf(total))

    body = human.vertex_groups["body"].index
    in_body = np.array([any(g.group == body for g in v.groups) for v in mesh.vertices])
    tris = []
    for poly in mesh.polygons:
        vs = list(poly.vertices)
        if all(in_body[v] for v in vs):
            tris += [(vs[0], vs[k], vs[k + 1]) for k in range(1, len(vs) - 1)]
    args.out.parent.mkdir(parents=True, exist_ok=True)
    np.savez_compressed(args.out, V=to_gltf(mixed), T=np.array(tris, dtype=np.int32), body=in_body,
                        deltas=np.array(deltas, dtype=np.float32), variables=json.dumps(variables), gender=args.gender,
                        quads=np.array([len(p.vertices) == 4 for p in mesh.polygons]).mean())
    print(f"MPFB export: {n} vertices, {len(tris)} body triangles, {len(variables)} face variables -> {args.out}")


# ============================================================== fitting side
def fit(argv: list[str]) -> None:
    import numpy as np
    from scipy.optimize import lsq_linear
    from scipy.spatial import cKDTree
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import meshkit as mk

    ap = argparse.ArgumentParser()
    ap.add_argument("--hero", nargs="*", default=list(HEROES))
    ap.add_argument("--bases", type=Path, default=ROOT / ".runtime" / "mpfb")
    ap.add_argument("--out", type=Path, default=ROOT / ".runtime" / "mpfb_fit")
    ap.add_argument("--rounds", type=int, default=24)
    ap.add_argument("--ridge", type=float, default=1.0, help="weight cost: 1.0 of a slider costs like this many mm on every point")
    args = ap.parse_args(argv)
    summary = {}

    def lip_loop(V, T, weld, ok):
        """The frontmost opening on the face's midline (eye openings sit off-centre)."""
        best = None
        for L in mk.boundary_loops(V, T, weld):
            p = V[L]
            if len(L) >= 8 and ok[L].all() and abs(p[:, 0].mean()) < 0.012 and 0.02 < np.ptp(p[:, 0]) < 0.09 and np.ptp(p[:, 1]) < 0.025:
                if best is None or p[:, 2].mean() > V[best][:, 2].mean():
                    best = L
        return best

    def features(V, T, weld, ok, tri_ok, corners=None):
        """Mouth from the lip opening (heroes) or from given corner points (MPFB, whose lips are closed)."""
        if corners is None:
            L = lip_loop(V, T, weld, ok)
            if L is None:
                raise RuntimeError("no lip opening found")
            p = V[L]
            mouth, ml, mr = p.mean(0), p[np.argmax(p[:, 0])], p[np.argmin(p[:, 0])]
        else:
            ml, mr = corners
            mouth = (ml + mr) / 2
        hf = mk.heightfield(V, T[tri_ok], xr=(mouth[0] - 0.085, mouth[0] + 0.085), yr=(mouth[1] - 0.08, mouth[1] + 0.13))
        if corners is not None:  # put the MPFB mouth point on the lip surface between the corners
            Zs, _, xs, ys = hf
            mouth = np.array([mouth[0], mouth[1], Zs[np.argmin(np.abs(ys - mouth[1])), np.argmin(np.abs(xs - mouth[0]))]])
        lm = mk.detect_landmarks(*hf, mouth)
        lm["mouth"], lm["mouth_l"], lm["mouth_r"] = mouth, ml, mr
        lm["_lip_halfwidth"] = float(abs(ml[0] - mr[0]) / 2)
        return lm

    for hero in args.hero:
        gender = HEROES[hero]
        base = np.load(args.bases / ("base_female.npz" if gender < 0.5 else "base_male.npz"), allow_pickle=False)
        B, BT, body = base["V"], base["T"], base["body"]
        D = base["deltas"].astype(np.float64)  # (m, n, 3)
        variables = json.loads(str(base["variables"]))
        m = len(variables)
        _, bweld = np.unique(np.round(B, 6), axis=0, return_inverse=True)
        bweld = bweld.reshape(-1)
        widen = next(i for i, v in enumerate(variables) if v["category"].startswith("mouth-scale-horiz") and v["sign"] == "positive")
        mag = np.linalg.norm(D[widen], axis=1) * body
        corners = (B[np.argmax(np.where(B[:, 0] > 0, mag, 0))], B[np.argmax(np.where(B[:, 0] < 0, mag, 0))])
        b_lm = features(B, BT, bweld, body, np.ones(len(BT), bool), corners)

        h = mk.load(ROOT / f"assets/characters/heroes/{hero}.glb")
        head = np.isin(h["dominant"], list(mk.descendants(h, "Head")))
        h_tri_head = head[h["T"]].all(1)
        h_lm = features(h["V"], h["T"], h["weld"], head, h_tri_head)

        keys = [k for k in FIT_KEYS if b_lm.get(k) is not None and h_lm.get(k) is not None]
        s, R, t = mk.umeyama(np.array([b_lm[k] for k in keys]), np.array([h_lm[k] for k in keys]))

        # MPFB face region (its own space): between chin and brows, front half, around the nose
        brow_y = max(b_lm["eye_l"][1], b_lm["eye_r"][1]) + 0.035
        face = body & (B[:, 1] > b_lm["chin"][1] - 0.025) & (B[:, 1] < brow_y) & \
            (np.abs(B[:, 0] - b_lm["nose"][0]) < 0.07) & (B[:, 2] > b_lm["nose"][2] - 0.075)
        fidx = np.flatnonzero(face)
        lm_vert = {k: int(cKDTree(B).query(b_lm[k])[1]) for k in keys}

        # hero skin samples (head triangles only), with normals
        rng = np.random.default_rng(3)
        HT = h["T"][h_tri_head]
        a = 0.5 * np.linalg.norm(np.cross(h["V"][HT[:, 1]] - h["V"][HT[:, 0]], h["V"][HT[:, 2]] - h["V"][HT[:, 0]]), axis=1)
        pick = rng.choice(len(HT), size=200_000, p=a / a.sum())
        r1, r2 = np.sqrt(rng.random(len(pick))), rng.random(len(pick))
        P = (1 - r1)[:, None] * h["V"][HT[pick, 0]] + (r1 * (1 - r2))[:, None] * h["V"][HT[pick, 1]] + (r1 * r2)[:, None] * h["V"][HT[pick, 2]]
        PN = mk.tri_normals(h["V"], HT)[pick]
        # leave out the inside of the lip opening, or the closed MPFB lips get sucked into the cavity
        mo = h_lm["mouth"]
        cavity = (np.abs(P[:, 0] - mo[0]) < h_lm["_lip_halfwidth"] + 0.004) & (np.abs(P[:, 1] - mo[1]) < 0.01) & (P[:, 2] < mo[2] - 0.0015)
        P, PN = P[~cavity], PN[~cavity]
        tree = cKDTree(P)

        w = np.zeros(m)
        Df = D[:, fidx, :]  # (m, f, 3)
        history = []
        for it in range(args.rounds):
            shaped = B + np.tensordot(w, D, axes=1)
            X = s * shaped @ R.T + t
            Xf = X[fidx]
            nrm = mk.vertex_normals(X, BT, bweld)[fidx]
            d, j = tree.query(Xf)
            limit = max(0.025 * (1 - it / args.rounds), 0.006)
            ok = (d < limit) & (np.einsum("ni,ni->n", nrm, PN[j]) > 0.4)
            ok &= d <= np.quantile(d[ok], 0.9) if ok.any() else ok
            q, qn = P[j[ok]], PN[j[ok]]
            # point-to-plane rows for the weights (s, R, t fixed)
            SRD = s * np.einsum("ij,mfj->mfi", R, Df[:, ok, :])  # (m, k, 3)
            A_pp = np.einsum("mki,ki->km", SRD, qn)
            b_pp = np.einsum("ki,ki->k", q - (s * B[fidx][ok] @ R.T + t), qn)
            # landmark rows, strongly weighted
            lw = 6.0
            A_lm = np.concatenate([lw * s * np.einsum("ij,mj->im", R, D[:, lm_vert[k], :]) for k in keys])
            b_lm_ = np.concatenate([lw * (h_lm[k] - (s * R @ B[lm_vert[k]] + t)) for k in keys])
            A = np.r_[A_pp, A_lm, args.ridge * 1e-3 * np.sqrt(len(A_pp)) * np.eye(m)]
            b = np.r_[b_pp, b_lm_, np.zeros(m)]
            w = lsq_linear(A, b, bounds=(0.0, 1.0), lsmr_tol="auto", max_iter=400).x
            # opposite targets of one slider should not both be on: keep the net value
            for i, v in enumerate(variables):
                if v["sign"] == "positive":
                    k = next((k for k, u in enumerate(variables) if u["category"] == v["category"] and u["sign"] == "negative"), None)
                    if k is not None:
                        net = w[i] - w[k]
                        w[i], w[k] = max(net, 0), max(-net, 0)
            # similarity update on matched points + landmarks
            shaped = B + np.tensordot(w, D, axes=1)
            src_pts = np.r_[shaped[fidx][ok], np.array([shaped[lm_vert[k]] for k in keys]).repeat(20, 0)]
            dst_pts = np.r_[q, np.array([h_lm[k] for k in keys]).repeat(20, 0)]
            s, R, t = mk.umeyama(src_pts, dst_pts)
            history.append(round(float(np.median(d[ok]) * 1000), 2))

        shaped = B + np.tensordot(w, D, axes=1)
        X = s * shaped @ R.T + t
        X0 = s * B @ R.T + t  # default MPFB face under the same placement, for comparison
        d_fit, _ = tree.query(X[fidx])
        d_def, _ = tree.query(X0[fidx])
        lm_err = {k: round(float(np.linalg.norm(X[lm_vert[k]] - h_lm[k]) * 1000), 1) for k in keys}
        out = args.out / hero
        out.mkdir(parents=True, exist_ok=True)
        recipe = {"hero": hero, "gender": gender, "similarity": {"scale": round(float(s), 4)},
                  "targets": {name: round(float(w[i]), 3) for i, v in enumerate(variables) for name in v["targets"] if w[i] > 0.01},
                  "sliders": {f'{v["category"]}:{v["sign"]}': round(float(w[i]), 3) for i, v in enumerate(variables) if w[i] > 0.01}}
        (out / "recipe.json").write_text(json.dumps(recipe, ensure_ascii=False, indent=1), encoding="utf-8")
        stats = {"face_vertices": int(len(fidx)), "median_mm_default": round(float(np.median(d_def) * 1000), 2),
                 "median_mm_fit": round(float(np.median(d_fit) * 1000), 2), "p90_mm_default": round(float(np.percentile(d_def, 90) * 1000), 2),
                 "p90_mm_fit": round(float(np.percentile(d_fit, 90) * 1000), 2), "landmark_mm": lm_err, "rounds_median_mm": history,
                 "active_sliders": len(recipe["sliders"])}
        (out / "stats.json").write_text(json.dumps(stats, ensure_ascii=False, indent=1), encoding="utf-8")
        summary[hero] = stats
        images(mk, np, hero, h, h_tri_head, h_lm, X, X0, BT, body, fidx, tree, out)
        print(hero, json.dumps(stats, ensure_ascii=False))
    (args.out / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=1), encoding="utf-8")


def images(mk, np, hero, h, h_tri_head, h_lm, X, X0, BT, body, fidx, tree, out):
    from PIL import ImageDraw
    c = h_lm["nose"]
    fx = (c[0] - 0.1, c[0] + 0.1, c[1] - 0.12, c[1] + 0.1)
    sx = (c[2] - 0.2, c[2] + 0.03, fx[2], fx[3])
    head_tris = BT[np.isin(BT, fidx).any(1) | ((X[BT].mean(1)[:, 1] > fx[2]) & (X[BT].mean(1)[:, 2] > c[2] - 0.22))]
    grey_h = np.full((h_tri_head.sum(), 3), 215.0)
    grey_m = np.full((len(head_tris), 3), 215.0)
    d, _ = tree.query(X)
    heat = np.clip(d * 1000 / 10.0, 0, 1)  # 0 -> 10 mm
    vrgb = np.c_[235 - 20 * heat, 235 - 190 * heat, 235 - 200 * heat]
    heat_rgb = vrgb[head_tris].mean(1)
    side = (c[2] - 0.2, c[2] + 0.03)

    def side_view(V):
        return np.c_[np.zeros(len(V)), V[:, 1], V[:, 2]]

    shots = [
        (mk.render(h["V"], h["T"][h_tri_head], grey_h, "front", fx, 560), f"{hero} 原脸"),
        (mk.render(X0, head_tris, grey_m, "front", fx, 560), "MPFB 默认脸"),
        (mk.render(X, head_tris, grey_m, "front", fx, 560), "MPFB 拟合后"),
        (mk.render(X, head_tris, heat_rgb, "front", fx, 560), "拟合后离原脸距离（白0→红≥10mm）"),
        (mk.render(h["V"], h["T"][h_tri_head], grey_h, "side", (side[0], side[1], fx[2], fx[3]), 560), f"{hero} 侧面"),
        (mk.render(X, head_tris, grey_m, "side", (side[0], side[1], fx[2], fx[3]), 560), "MPFB 拟合后 侧面"),
    ]
    mk.panel([s[0] for s in shots], [s[1] for s in shots], out / "fit.png")
    mk.panel([mk.render(X, head_tris, np.full((len(head_tris), 3), 238.0), "front", fx, 560, wire=(60, 60, 70)),
              mk.render(h["V"], h["T"][h_tri_head], np.full((h_tri_head.sum(), 3), 238.0), "front", fx, 560, wire=(60, 60, 70))],
             ["MPFB 拟合后布线", f"{hero} 原布线"], out / "wire.png")


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    mode, rest = argv[0], argv[1:]
    {"export": blender_export, "fit": fit}[mode](rest)
