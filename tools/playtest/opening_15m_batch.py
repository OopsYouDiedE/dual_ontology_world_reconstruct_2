#!/usr/bin/env python3
"""30-seed parallel headless batch runner for Opening15mLevel with disk-space & .runtime cleanup guards."""

import argparse
import concurrent.futures
import json
import os
import shutil
import statistics
import subprocess
import sys
import time
from collections import Counter
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
RUNTIME_DIR = REPO_ROOT / ".runtime" / "opening_15m"
DEFAULT_GODOT = Path.home() / ".local/opt/godot/Godot_v4.7.2-stable_mono_linux_x86_64/Godot_v4.7.2-stable_mono_linux.x86_64"


def dir_size_bytes(path: Path) -> int:
    if not path.exists():
        return 0
    total = 0
    for p in path.rglob("*"):
        if p.is_file():
            try:
                total += p.stat().st_size
            except OSError:
                pass
    return total


def check_storage_and_cleanup() -> None:
    runtime_root = REPO_ROOT / ".runtime"
    # Clean old logs inside .runtime/opening_15m, keeping at most the 2 most recent summary JSONs
    if RUNTIME_DIR.exists():
        summaries = sorted(RUNTIME_DIR.glob("summary_*.json"), key=lambda p: p.stat().st_mtime, reverse=True)
        keep = set(summaries[:1])  # keep 1 prior so after writing new one we have <= 2
        for item in RUNTIME_DIR.iterdir():
            if item not in keep:
                if item.is_dir():
                    shutil.rmtree(item, ignore_errors=True)
                else:
                    item.unlink(missing_ok=True)
    RUNTIME_DIR.mkdir(parents=True, exist_ok=True)

    rt_bytes = dir_size_bytes(runtime_root)
    usage = shutil.disk_usage(REPO_ROOT)
    free_gb = usage.free / (1024 ** 3)
    rt_gb = rt_bytes / (1024 ** 3)

    if rt_gb > 1.0 or free_gb < 9.5:
        # Attempt cleanup of .runtime/opening_15m before failing
        for item in RUNTIME_DIR.iterdir():
            if item.is_dir():
                shutil.rmtree(item, ignore_errors=True)
            else:
                item.unlink(missing_ok=True)
        rt_bytes = dir_size_bytes(runtime_root)
        usage = shutil.disk_usage(REPO_ROOT)
        free_gb = usage.free / (1024 ** 3)
        rt_gb = rt_bytes / (1024 ** 3)

    if rt_gb > 1.0:
        raise RuntimeError(f"STORAGE GUARD: .runtime/ exceeds 1 GB ({rt_gb:.3f} GB)")
    if free_gb < 9.5:
        raise RuntimeError(f"STORAGE GUARD: free disk space critically low ({free_gb:.2f} GB)")


def run_one(seed: int, godot_bin: str, speed: float) -> dict:
    cmd = [
        godot_bin,
        "--headless",
        "--path",
        str(REPO_ROOT),
        "-s",
        "res://tools/playtest/opening_15m_run.gd",
        "--",
        f"--seed={seed}",
        f"--speed={speed}",
    ]
    env = os.environ.copy()
    env["PATH"] = str(REPO_ROOT.parent / "software" / "dotnet") + ":" + env.get("PATH", "")
    proc = subprocess.run(cmd, capture_output=True, text=True, timeout=150, env=env)
    for line in proc.stdout.splitlines():
        if line.startswith("RUN_JSON "):
            return json.loads(line[len("RUN_JSON "):])
    return {
        "seed": seed,
        "won": False,
        "fail_reason": f"runner_error_rc_{proc.returncode}",
        "sim_time_sec": 0.0,
        "has_loss": False,
        "loss_reasons": [],
        "stderr_tail": proc.stderr[-300:],
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--count", type=int, default=30)
    ap.add_argument("--seed-start", type=int, default=1001)
    ap.add_argument("--workers", type=int, default=6)
    ap.add_argument("--speed", type=float, default=20.0)
    ap.add_argument("--godot", type=str, default=str(DEFAULT_GODOT))
    args = ap.parse_args()

    check_storage_and_cleanup()
    seeds = [args.seed_start + i for i in range(args.count)]
    t0 = time.time()

    results = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futs = [pool.submit(run_one, s, args.godot, args.speed) for s in seeds]
        for fut in concurrent.futures.as_completed(futs):
            results.append(fut.result())

    results.sort(key=lambda r: r["seed"])
    wins = [r for r in results if r.get("won")]
    fails = [r for r in results if not r.get("won")]
    lossless_wins = [r for r in wins if not r.get("has_loss")]
    lossy_wins = [r for r in wins if r.get("has_loss")]
    win_times = [float(r["sim_time_sec"]) for r in wins]
    fail_counts = Counter(r.get("fail_reason", "unknown") for r in fails)

    n = len(results)
    win_rate = len(wins) / n if n else 0.0
    fail_rate = len(fails) / n if n else 0.0
    lossy_ratio = (len(lossy_wins) / len(wins)) if wins else 0.0
    fastest_min = (min(win_times) / 60.0) if win_times else 0.0
    median_min = (statistics.median(win_times) / 60.0) if win_times else 0.0
    timeout_cnt = fail_counts.get("timeout_30m", 0)

    gates = {
        "clear_rate_ge_50pct": win_rate >= 0.50,
        "fail_rate_ge_20pct": fail_rate >= 0.20,
        "lossy_wins_10pct_to_99pct": (lossy_ratio >= 0.10 and len(lossless_wins) >= 1 and len(lossy_wins) >= 1),
        "fastest_ge_12m": fastest_min >= 12.0,
        "median_le_20m": (len(wins) > 0 and median_min <= 20.0),
    }

    summary = {
        "samples": n,
        "wins": len(wins),
        "fails": len(fails),
        "clear_rate": round(win_rate, 4),
        "fail_rate": round(fail_rate, 4),
        "lossless_wins": len(lossless_wins),
        "lossy_wins": len(lossy_wins),
        "lossy_win_ratio": round(lossy_ratio, 4),
        "fastest_min": round(fastest_min, 2),
        "median_min": round(median_min, 2),
        "timeouts": timeout_cnt,
        "fail_breakdown": dict(fail_counts),
        "all_gates_passed": all(gates.values()),
        "gates": gates,
        "wall_sec": round(time.time() - t0, 1),
    }

    out_path = RUNTIME_DIR / f"summary_{int(time.time())}.json"
    out_path.write_text(json.dumps({"summary": summary, "runs": results}, indent=2), encoding="utf-8")
    print(json.dumps(summary, ensure_ascii=False))
    return 0 if summary["all_gates_passed"] else 2


if __name__ == "__main__":
    sys.exit(main())
