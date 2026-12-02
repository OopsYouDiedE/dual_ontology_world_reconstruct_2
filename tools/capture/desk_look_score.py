"""Desk calibration look score: the four storyboard shots against the reference paint-overs.

    python -I tools/capture/desk_look_score.py            # score .runtime/desk_look/shot_*.png
    python -I tools/capture/desk_look_score.py --accept   # also record it as the new best

Each shot is reduced to the measures the spec v2 review talks about (value, contrast, saturation,
warm and cold share, crushed blacks, ink lines, colour distribution, layout) and compared with
docs/production/media/desk_calibration/reference/ref_N_*.jpg. The distance is the sum of the
measure gaps divided by their tolerance. A change to the look counts only if the total distance
falls and no shot gets worse by more than REGRESS_TOL against the recorded best
(docs/production/media/desk_calibration/reference/scorecard.json). Exit code 1 = regression.
See docs/design/desk-calibration-level.md §7.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REF = os.path.join(ROOT, "docs", "production", "media", "desk_calibration", "reference")
SHOTS = os.path.join(ROOT, ".runtime", "desk_look")
CARD = os.path.join(REF, "scorecard.json")
NAMES = ["explore_ots", "table_focus", "item_examine", "explore_carry"]
LABELS = ["1 Explore_OTS", "2 Table_Focus", "3 Item_Examine", "4 Explore_Carry"]
# Measure -> tolerance (a gap of one tolerance costs 1 point).
TOL = {"value": 0.04, "contrast": 0.03, "saturation": 0.06, "warm": 0.08, "cold": 0.08,
       "black": 0.04, "ink": 0.015, "palette": 0.25, "layout": 0.25}
REGRESS_TOL = 0.03  # a shot may not get worse than its best by more than 3 %
W, H = 688, 384


def load(path):
    return Image.open(path).convert("RGB").resize((W, H), Image.LANCZOS)


def measures(im):
    a = np.asarray(im).astype(np.float64) / 255.0
    lum = 0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]
    mx, mn = a.max(-1), a.min(-1)
    sat = np.where(mx > 1e-4, (mx - mn) / np.maximum(mx, 1e-4), 0.0)
    warmth = a[..., 0] - a[..., 2]
    edges = np.asarray(im.convert("L").filter(ImageFilter.FIND_EDGES)).astype(np.float64) / 255.0
    ink = ((edges > 0.25) & (lum < 0.35)).mean()
    # Palette: 6 x 6 x 6 colour histogram; layout: 16 x 9 blurred value grid.
    q = np.clip((a * 6).astype(int), 0, 5)
    hist = np.bincount((q[..., 0] * 36 + q[..., 1] * 6 + q[..., 2]).ravel(), minlength=216).astype(np.float64)
    hist /= hist.sum()
    grid = np.asarray(im.convert("L").resize((16, 9), Image.BOX)).astype(np.float64).ravel() / 255.0
    return {"value": lum.mean(), "contrast": lum.std(), "saturation": sat.mean(),
            "warm": (warmth > 0.12).mean(), "cold": (warmth < -0.05).mean(),
            "black": (lum < 0.08).mean(), "ink": ink, "_hist": hist, "_grid": grid}


def distance(ours, ref):
    gaps = {}
    for k in ("value", "contrast", "saturation", "warm", "cold", "black", "ink"):
        gaps[k] = abs(ours[k] - ref[k]) / TOL[k]
    # Hellinger distance between colour histograms (0 = same palette, 1 = disjoint).
    gaps["palette"] = np.sqrt(max(0.0, 1.0 - np.sum(np.sqrt(ours["_hist"] * ref["_hist"])))) / TOL["palette"]
    g1, g2 = ours["_grid"] - ours["_grid"].mean(), ref["_grid"] - ref["_grid"].mean()
    corr = float(np.dot(g1, g2) / max(np.linalg.norm(g1) * np.linalg.norm(g2), 1e-9))
    gaps["layout"] = (1.0 - corr) / 2.0 / TOL["layout"]
    return gaps


def sheet(pairs, out):
    tw, th = 640, 357
    canvas = Image.new("RGB", (tw * 2 + 8, (th + 8) * len(pairs)), (255, 255, 255))
    for i, (r, o) in enumerate(pairs):
        canvas.paste(r.resize((tw, th)), (0, i * (th + 8)))
        canvas.paste(o.resize((tw, th)), (tw + 8, i * (th + 8)))
    canvas.save(out, quality=88)


def main():
    accept = "--accept" in sys.argv
    refs = {n: f for f in os.listdir(REF) for n in NAMES if f.endswith(n + ".jpg")}
    rows, totals, pairs = [], {}, []
    for i, n in enumerate(NAMES):
        shot = os.path.join(SHOTS, "shot_%d.png" % (i + 1))
        if not os.path.exists(shot) or n not in refs:
            print("missing", shot if not os.path.exists(shot) else n)
            return 2
        r_img, o_img = load(os.path.join(REF, refs[n])), load(shot)
        pairs.append((r_img, o_img))
        r, o = measures(r_img), measures(o_img)
        gaps = distance(o, r)
        totals[n] = sum(gaps.values())
        rows.append((LABELS[i], r, o, gaps))
    keys = ["value", "contrast", "saturation", "warm", "cold", "black", "ink"]
    print("| shot | " + " | ".join(keys) + " | palette | layout | distance |")
    print("|---" * (len(keys) + 4) + "|")
    for label, r, o, gaps in rows:
        cells = ["%.3f/%.3f" % (o[k], r[k]) for k in keys]
        print("| %s | %s | %.2f | %.2f | **%.2f** |" % (label, " | ".join(cells), gaps["palette"], gaps["layout"], totals[NAMES[LABELS.index(label)]]))
    total = sum(totals.values())
    print("total distance %.2f  (ours/reference per cell)" % total)
    sheet(pairs, os.path.join(SHOTS, "compare_sheet.jpg"))
    best = json.load(open(CARD, encoding="utf-8")) if os.path.exists(CARD) else None
    verdict = "BASELINE"
    if best:
        worse = [n for n in NAMES if totals[n] > best["shots"][n] * (1 + REGRESS_TOL)]
        if worse:
            verdict = "REGRESS (%s)" % ", ".join(worse)
        elif total < best["total"] - 1e-6:
            verdict = "BETTER (%.2f -> %.2f)" % (best["total"], total)
        else:
            verdict = "NOT BETTER (best %.2f)" % best["total"]
    print("DESK_LOOK", verdict)
    if accept and (best is None or verdict.startswith("BETTER")):
        json.dump({"total": round(total, 3), "shots": {n: round(v, 3) for n, v in totals.items()},
                   "measures": {NAMES[i]: {k: round(float(rows[i][2][k]), 4) for k in keys} for i in range(4)}},
                  open(CARD, "w", encoding="utf-8"), indent=1)
        print("scorecard updated")
    return 1 if verdict.startswith("REGRESS") else 0


if __name__ == "__main__":
    sys.exit(main())
