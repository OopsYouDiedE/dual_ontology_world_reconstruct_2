"""Citadel V2 player-evaluation batch: personas x seeds on the streamed world.
python tools/playtest/citadel_v2_batch.py [--seeds 1-10] [--jobs 6] [--out .runtime/citadel_v2_eval]
Results: <out>/runs.json and <out>/report.md
"""
import argparse, json, os, statistics, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT") or str(ROOT / ".runtime/godot/4.7.2/Godot_v4.7.2-stable_mono_win64_console.exe")
PERSONAS = ["direct_sprint", "direct_walk", "tour_sprint", "tour_walk", "tour_cautious", "tour_lost", "fold_sprint", "fold_walk"]
LABEL = {"direct_sprint": "A1 302室直奔出口·冲刺", "direct_walk": "A2 302室直奔出口·步行", "tour_sprint": "B1 三区游历·冲刺", "tour_walk": "B2 三区游历·步行", "tour_cautious": "B3 三区游历·谨慎停顿", "tour_lost": "B4 三区游历·走错路", "fold_sprint": "C1 五区全图(含换位舱)·冲刺", "fold_walk": "C2 五区全图(含换位舱)·步行"}

def run_one(persona, seed):
    cmd = [GODOT, "--headless", "--path", str(ROOT), "--fixed-fps", "60", "-s",
           "res://tools/playtest/citadel_v2_run.gd", "--", f"--persona={persona}", f"--seed={seed}"]
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=900)
    for line in p.stdout.splitlines():
        if line.startswith("RESULT "):
            return json.loads(line[7:])
    return {"persona": persona, "seed": seed, "result": "CRASH", "time_s": None, "stderr": p.stdout[-400:]}

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seeds", default="1-10")
    ap.add_argument("--jobs", type=int, default=6)
    ap.add_argument("--out", default=str(ROOT / ".runtime/citadel_v2_eval"))
    a = ap.parse_args()
    lo, hi = (int(x) for x in a.seeds.split("-"))
    jobs = [(p, s) for p in PERSONAS for s in range(lo, hi + 1)]
    out = Path(a.out); out.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(a.jobs) as ex:
        res = list(ex.map(lambda j: run_one(*j), jobs))
    (out / "runs.json").write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
    lines = []
    for title in ("Citadel V2 真实玩家评测",):
        lines += [f"### {title}", "", "| 玩家类型 | 局数 | 通关 | 通关时间 均值 / 中位 / 最短–最长 (s) | 路程 (m) | 卡住次数/局 | 换位舱次数/局 | 瞬移次数 | 最大单帧位移 (m) | 主要失败原因 |", "|---|---|---|---|---|---|---|---|---|---|"]
        for p in PERSONAS:
            rs = [r for r in res if r["persona"] == p]
            ok = [r for r in rs if r["result"] == "CLEAR"]
            fails = {}
            for r in rs:
                if r["result"] != "CLEAR":
                    fails[r["result"]] = fails.get(r["result"], 0) + 1
            ts = [r["time_s"] for r in ok]
            tt = f"{statistics.mean(ts):.1f} / {statistics.median(ts):.1f} / {min(ts):.1f}–{max(ts):.1f}" if ts else "—"
            dist = f"{statistics.mean(r['dist_m'] for r in ok):.0f}" if ok else "—"
            stuck = f"{statistics.mean(r.get('stuck', 0) for r in rs):.1f}"
            swaps = f"{statistics.mean(r.get('swaps', 0) for r in rs):.1f}"
            tele = sum(r.get('teleports', 0) for r in rs)
            mstep = f"{max((r.get('max_step_m', 0) for r in rs), default=0):.3f}"
            lines.append(f"| {LABEL[p]} | {len(rs)} | {len(ok)}/{len(rs)} | {tt} | {dist} | {stuck} | {swaps} | {tele} | {mstep} | {', '.join(f'{k}×{v}' for k, v in fails.items()) or '—'} |")
        lines.append("")
    (out / "report.md").write_text("\n".join(lines), encoding="utf-8")
    print("\n".join(lines))

if __name__ == "__main__":
    main()
