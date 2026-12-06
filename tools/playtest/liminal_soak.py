"""Long-run soak playtest of the 1900 liminal world structure scenes (levels/liminal_64/batch_*/f*/*.tscn).

Every case is its own headless Godot process (tools/playtest/liminal_soak.gd) that drives one scene with one
persona for N game seconds and writes <case>/soak.json. This script schedules the scene x persona x seed matrix
in parallel (each slot has an isolated APPDATA / LOCALAPPDATA), resumes finished cases, survives Ctrl-C, and
turns the results into summary.md / runs.csv / events.csv / scenes.csv / report.html.

  python tools/playtest/liminal_soak.py list
  python tools/playtest/liminal_soak.py run --scenes f01,f05 --seeds 1-2 --duration 300 --jobs 4
  python tools/playtest/liminal_soak.py run --duration 3600 --wall-minutes 480 --endless --name overnight
  python tools/playtest/liminal_soak.py report .runtime/liminal_soak/overnight
  python tools/playtest/liminal_soak.py rerun .runtime/liminal_soak/overnight f01_var_a_canonical-chaos-0003 [--windowed]
  python tools/playtest/liminal_soak.py run --fake --scenes f01,f02 --seeds 1-2 --jobs 4 --duration 30 --name selftest   # self-test only

Personas: wanderer (random nav-point roaming), tourist (visit every anchor in order, tests reachability),
chaos (no navigation, random keys + jumps + wall hugging, stresses collision).

Output .runtime/liminal_soak/<name>/: cases/<scene_id>-<persona>-<seed>/{case.json, run.log, soak.json},
batch.json, summary.md, runs.csv, events.csv, scenes.csv, report.html. `run` resumes: cases whose case.json has
status "ok" are skipped (--redo to run everything again, --retry-failed to rerun the non-ok ones).
"""
from __future__ import annotations

import argparse
import concurrent.futures as cf
import datetime as dt
import html
import json
import math
import os
import random
import subprocess
import base64
import hashlib
import struct
import zlib
import sys
import threading
import time
from collections import Counter, defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from hall_batch import godot, parse_seeds, git_head, git_dirty, write_csv, pct, med  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT_BASE = ROOT / ".runtime/liminal_soak"
PERSONAS = ["wanderer", "tourist", "chaos"]
PERSONA_ZH = {"wanderer": "漫游型", "tourist": "游客型", "chaos": "乱按型"}
SCRIPT_RES = "res://tools/playtest/liminal_soak.gd"
STRICT_ERR = ("SCRIPT ERROR", "Parse Error")
SOFT_ERR = ("ERROR:",)
# Worst-first ordering of effective verdicts (case status overrides the in-game verdict when not "ok").
WORST = ["load_fail", "error", "script_error", "nan", "fell", "stuck", "timeout", "no_report", "ok"]
VCOLOR = {"ok": "#2a9d62", "stuck": "#e08a00", "fell": "#d8452c", "nan": "#8b3fc2", "load_fail": "#7a1010", "error": "#a01c1c",
          "script_error": "#5a1a1a", "timeout": "#777777", "no_report": "#999999", "-": "#e6e6e6"}
SEV_RANK = {"bad": 2, "warn": 1, "info": 0}
MARK_KINDS = {"stuck", "fell", "nan", "tunnel"}

STOP = threading.Event()
_PROCS: dict[int, subprocess.Popen] = {}
_PLOCK = threading.Lock()


# ── scene discovery ──────────────────────────────────────────────────────────

def discover_scenes() -> list[dict]:
    out = []
    for p in sorted(ROOT.glob("levels/liminal_64/batch_*/f*/*.tscn")):
        sid = p.stem
        structure = p.parent.name
        variant = sid.split("_var_", 1)[1] if "_var_" in sid else sid[len(structure):].lstrip("_")
        out.append({"id": sid, "structure": structure, "variant": variant, "res": "res://" + p.relative_to(ROOT).as_posix()})
    return out


def filter_scenes(scenes: list[dict], spec: str) -> list[dict]:
    keys = [k.strip() for k in spec.split(",") if k.strip()]
    if not keys:
        return scenes
    return [s for s in scenes if any(k in s["id"] or k == s["structure"] for k in keys)]


def cmd_list(a) -> int:
    scenes = discover_scenes()
    print(f"{len(scenes)} scenes")
    for s in scenes:
        print(f"{s['id']:<34} 结构 {s['structure']}  变体 {s['variant']:<22} {s['res']}")
    return 0


# ── running one case ─────────────────────────────────────────────────────────

def case_name(scene_id: str, persona: str, seed: int) -> str:
    return f"{scene_id}-{persona}-{seed:04d}"


def case_dir(out: Path, scene_id: str, persona: str, seed: int) -> Path:
    return out / "cases" / case_name(scene_id, persona, seed)


def build_cmd(scene: dict, persona: str, seed: int, d: Path, duration: float) -> list[str]:
    return [godot(), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT), "--fixed-fps", "60", "-s", SCRIPT_RES, "--",
            f"--scene={scene['res']}", f"--persona={persona}", f"--seed={seed}", f"--out={d}", f"--max-seconds={duration:g}"]


def wall_timeout(duration: float, scale: float) -> float:
    return max(duration / 3.0, 60.0) * scale + 180.0


def slot_env(home: Path) -> dict:
    env = os.environ.copy()
    (home / "Roaming").mkdir(parents=True, exist_ok=True)
    (home / "Local").mkdir(parents=True, exist_ok=True)
    env["APPDATA"] = str(home / "Roaming")
    env["LOCALAPPDATA"] = str(home / "Local")
    return env


def tail_text(path: Path, n: int = 20000) -> str:
    try:
        size = path.stat().st_size
        with path.open("rb") as f:
            f.seek(max(0, size - n * 4))
            raw = f.read()
        text = raw.decode("utf-8", "replace")
    except OSError:
        return ""
    return "\n".join(l for l in text.splitlines() if l.strip())[-n:]


def run_process(cmd: list[str], env: dict, raw_log: Path, timeout: float) -> tuple[str, int]:
    """Run one process with output going to raw_log. Returns (status, exit): status is ok / timeout / interrupted."""
    with raw_log.open("wb") as lf:
        proc = subprocess.Popen(cmd, cwd=ROOT, stdout=lf, stderr=subprocess.STDOUT, env=env)
        with _PLOCK:
            _PROCS[proc.pid] = proc
        t0 = time.time()
        status = "ok"
        try:
            while True:
                try:
                    proc.wait(timeout=1.0)
                    break
                except subprocess.TimeoutExpired:
                    if STOP.is_set():
                        status = "interrupted"
                    elif time.time() - t0 > timeout:
                        status = "timeout"
                    if status != "ok":
                        proc.kill()
                        proc.wait()
                        break
        finally:
            with _PLOCK:
                _PROCS.pop(proc.pid, None)
    return status, proc.returncode if proc.returncode is not None else -1


def kill_all() -> None:
    with _PLOCK:
        procs = list(_PROCS.values())
    for p in procs:
        try:
            p.kill()
        except OSError:
            pass


def finish_case(d: Path, scene: dict, persona: str, seed: int, duration: float, status: str, code: int, text: str,
                wall: float, cmd: list[str], fake: bool) -> dict:
    lines = [l for l in text.splitlines() if l.strip()]
    errors = [l for l in lines if any(k in l for k in STRICT_ERR + SOFT_ERR)]
    strict = [l for l in errors if any(k in l for k in STRICT_ERR)]
    soak_p = d / "soak.json"
    verdict = ""
    if status == "ok":
        if not soak_p.exists():
            status = "no_report"
        else:
            try:
                verdict = str(json.loads(soak_p.read_text(encoding="utf-8")).get("verdict", ""))
            except (OSError, ValueError):
                status = "no_report"
        # Non-zero exit = the Godot script crashed; plain "ERROR:" lines alone (engine noise) do not fail a clean run.
        if status == "ok" and (strict or code != 0):
            status = "script_error"
    elif status == "timeout" and soak_p.exists():
        try:
            verdict = str(json.loads(soak_p.read_text(encoding="utf-8")).get("verdict", ""))
        except (OSError, ValueError):
            pass
    (d / "run.log").write_text("\n".join(lines)[-20000:], encoding="utf-8")
    info = {"scene": scene["res"], "scene_id": scene["id"], "persona": persona, "seed": seed, "duration": duration,
            "status": status, "exit": code, "verdict": verdict, "wall_s": round(wall, 1), "errors": errors[:5],
            "error_lines": len(errors), "fake": fake, "cmd": cmd}
    (d / "case.json").write_text(json.dumps(info, ensure_ascii=False, indent=1), encoding="utf-8")
    return info


def run_case(out: Path, scene: dict, persona: str, seed: int, duration: float, slot: int, scale: float, fake: bool) -> dict | None:
    d = case_dir(out, scene["id"], persona, seed)
    d.mkdir(parents=True, exist_ok=True)
    for stale in ("soak.json", "case.json"):
        (d / stale).unlink(missing_ok=True)
    cmd = build_cmd(scene, persona, seed, d, duration)
    t0 = time.time()
    if fake:
        status, code, text = fake_run(scene, persona, seed, duration, d)
    else:
        env = slot_env(out / "slots" / f"slot{slot}")
        raw = d / "run.raw.log"
        status, code = run_process(cmd, env, raw, wall_timeout(duration, scale))
        text = tail_text(raw)
        raw.unlink(missing_ok=True)
        if status == "interrupted":
            return None
    return finish_case(d, scene, persona, seed, duration, status, code, text, time.time() - t0, cmd, fake)


# ── fake soak.json generator (self-test only) ────────────────────────────────

def fake_run(scene: dict, persona: str, seed: int, duration: float, d: Path) -> tuple[str, int, str]:
    rng = random.Random(f"{scene['id']}|{persona}|{seed}")
    lay = random.Random(scene["id"])                       # scene layout is the same for every case
    time.sleep(rng.uniform(0.1, 0.5))
    roll = rng.random()
    if roll < 0.03:
        return "ok", 0, "fake: exited without a report"
    if roll < 0.05:
        return "ok", 1, "SCRIPT ERROR: Parse Error: fake crash\n   at: liminal_soak.gd:1"
    width, depth = lay.uniform(18, 44), lay.uniform(18, 44)
    levels_total = [0.0, 4.0, 8.0][:lay.randint(1, 3)]
    anchors = ["spawn_entry"] + [f"anchor_{i:02d}" for i in range(lay.randint(4, 8))] + ["exit_gate"]
    bad_anchors = set(lay.sample(anchors[1:], lay.randint(0, 1)))
    cells_total = int(width * depth / 4)
    reach = {a: a not in bad_anchors for a in anchors} if persona == "tourist" else {}
    p_stuck = {"wanderer": 0.15, "tourist": 0.25, "chaos": 0.45}[persona]
    p_fell = {"wanderer": 0.04, "tourist": 0.03, "chaos": 0.18}[persona]
    events: list[dict] = []
    verdict = "ok"
    n_pts = int(max(2, min(duration, 2000)))
    dt_s = duration / n_pts
    x, z, lv = width / 2, depth / 2, 0
    track = []
    distance = 0.0
    visited_cells: set[tuple[int, int]] = set()
    visited_levels = {levels_total[0]}
    anchors_seen = ["spawn_entry"]
    jumps = 0
    stuck_at = rng.uniform(0.1, 0.9) * duration if rng.random() < p_stuck else None
    fell_at = rng.uniform(0.1, 0.9) * duration if rng.random() < p_fell else None
    if rng.random() < 0.01:
        verdict = "load_fail"
        n_pts = 0
    for i in range(n_pts):
        t = i * dt_s
        step = rng.uniform(0.5, 3.0) if persona != "chaos" else rng.uniform(0.0, 2.0)
        ang = rng.uniform(0, math.tau)
        nx = min(width, max(0.0, x + math.cos(ang) * step))
        nz = min(depth, max(0.0, z + math.sin(ang) * step))
        distance += math.hypot(nx - x, nz - z)
        x, z = nx, nz
        if rng.random() < 0.02:
            lv = rng.randrange(len(levels_total))
            visited_levels.add(levels_total[lv])
        y = levels_total[lv] + rng.uniform(0.0, 0.1)
        visited_cells.add((int(x // 2), int(z // 2)))
        jumps += 1 if persona == "chaos" and rng.random() < 0.3 else 0
        if stuck_at is not None and t >= stuck_at:
            events.append({"t": round(t, 1), "kind": "stuck", "severity": "bad", "pos": [round(x, 2), round(y, 2), round(z, 2)],
                           "detail": "no progress for 20 s"})
            stuck_at = None
            if verdict == "ok":
                verdict = "stuck"
        if fell_at is not None and t >= fell_at:
            events.append({"t": round(t, 1), "kind": "fell", "severity": "bad", "pos": [round(x, 2), -6.0, round(z, 2)], "detail": "y < -5"})
            events.append({"t": round(t + 0.1, 1), "kind": "respawn", "severity": "info", "pos": [round(x, 2), round(y, 2), round(z, 2)],
                           "detail": "respawned at last safe point"})
            fell_at = None
            if verdict in ("ok", "stuck"):
                verdict = "fell"
        if rng.random() < 0.004:
            events.append({"t": round(t, 1), "kind": rng.choice(["nav_fail", "jump_fail", "goal_timeout"]), "severity": "warn",
                           "pos": [round(x, 2), round(y, 2), round(z, 2)], "detail": "fake warning"})
        if rng.random() < 0.002 and persona == "chaos":
            events.append({"t": round(t, 1), "kind": "nan", "severity": "bad", "pos": [round(x, 2), round(y, 2), round(z, 2)],
                           "detail": "NaN velocity"})
            verdict = "nan"
        if persona == "tourist" and i % max(1, n_pts // len(anchors)) == 0 and len(anchors_seen) < len(anchors):
            nxt = anchors[len(anchors_seen)]
            if reach.get(nxt, True):
                anchors_seen.append(nxt)
        track.append([round(t, 1), round(x, 2), round(y, 2), round(z, 2)])
    goals = len(anchors_seen) if persona != "chaos" else 0
    soak = {
        "scene": scene["res"], "scene_id": scene["id"], "structure": scene["structure"], "variant": scene["variant"],
        "seed": seed, "persona": persona, "game_seconds": 0.0 if verdict == "load_fail" else float(duration),
        "frames": 0 if verdict == "load_fail" else int(duration * 60), "verdict": verdict, "events": events[:200],
        "counters": {"goals_reached": goals, "goals_failed": rng.randint(0, 2), "stuck": sum(e["kind"] == "stuck" for e in events),
                     "fell": sum(e["kind"] == "fell" for e in events), "respawns": sum(e["kind"] == "respawn" for e in events),
                     "jumps": jumps, "distance_m": round(distance, 1), "level_changes": max(0, len(visited_levels) - 1)},
        "coverage": {"cells_visited": len(visited_cells), "cells_total": cells_total, "levels_visited": sorted(visited_levels),
                     "levels_total": levels_total, "anchors_visited": anchors_seen, "anchors_total": anchors},
        "reach": reach,
        "perf": {"step_ms_avg": round(rng.uniform(1, 3), 2), "step_ms_p99": round(rng.uniform(4, 12), 2),
                 "step_ms_max": round(rng.uniform(12, 40), 2), "wall_s": round(rng.uniform(0.1, 0.5), 2), "load_s": round(rng.uniform(0.5, 3), 2)},
        "track": track[:2000],
    }
    (d / "soak.json").write_text(json.dumps(soak, ensure_ascii=False), encoding="utf-8")
    return "ok", 0, (f"SOAK_DONE scene={scene['id']} seed={seed} persona={persona} verdict={verdict} seconds={duration:g}")


# ── run ──────────────────────────────────────────────────────────────────────

def read_status(d: Path) -> str | None:
    p = d / "case.json"
    if not p.exists():
        return None
    try:
        return json.loads(p.read_text(encoding="utf-8")).get("status")
    except (OSError, ValueError):
        return None


def task_stream(out: Path, scenes: list[dict], personas: list[str], seeds: list[int], endless: bool, redo: bool, retry: bool):
    """Yield (scene, persona, seed); seed-major so a wall-clock cutoff still leaves an even matrix. Endless keeps adding new seeds."""
    seed_iter = list(seeds)
    nxt = max(seeds) + 1 if seeds else 1
    idx = 0
    while True:
        if idx < len(seed_iter):
            seed = seed_iter[idx]
        elif endless:
            seed = nxt + (idx - len(seed_iter))
        else:
            return
        idx += 1
        for s in scenes:
            for p in personas:
                st = read_status(case_dir(out, s["id"], p, seed))
                if st is not None and not redo and (st == "ok" or not retry):
                    continue
                yield s, p, seed


def count_remaining(out, scenes, personas, seeds, redo, retry) -> int:
    return sum(1 for _ in task_stream(out, scenes, personas, seeds, False, redo, retry))


def cmd_run(a) -> int:
    personas = [p.strip() for p in a.personas.split(",") if p.strip()]
    bad = [p for p in personas if p not in PERSONAS]
    if bad:
        print(f"未知人格: {bad}，可选 {PERSONAS}")
        return 2
    if not a.fake and not Path(godot()).exists():
        print(f"找不到 Godot 引擎: {godot()}\n请设置环境变量 GODOT 指向 4.7.2 mono 的 exe，或把引擎放到 .runtime/godot/4.7.2/。")
        return 2
    if a.endless and not a.wall_minutes:
        print("--endless 必须配合 --wall-minutes 使用（否则永不停止）。")
        return 2
    scenes = filter_scenes(discover_scenes(), a.scenes)
    if not scenes:
        print(f"没有匹配的场景: {a.scenes!r}（用 list 查看）")
        return 2
    seeds = parse_seeds(a.seeds)
    out = Path(a.out) if a.out else OUT_BASE / (a.name or dt.datetime.now().strftime("%Y%m%d-%H%M"))
    out.mkdir(parents=True, exist_ok=True)
    total = count_remaining(out, scenes, personas, seeds, a.redo, a.retry_failed)
    manifest = {"scenes": [s["id"] for s in scenes], "personas": personas, "seeds": seeds, "duration": a.duration, "jobs": a.jobs,
                "endless": a.endless, "wall_minutes": a.wall_minutes, "fake": a.fake, "godot": godot(),
                "started": dt.datetime.now().isoformat(timespec="seconds"), "git": git_head(), "dirty": git_dirty(),
                "finished_cases": 0, "ended": ""}
    save = lambda: (out / "batch.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")  # noqa: E731
    save()
    print(f"{total} 局待跑（{len(scenes)} 场景 x {len(personas)} 人格 x {len(seeds)} 种子，每局 {a.duration:g} 游戏秒，{a.jobs} 并行"
          + (f"，墙钟预算 {a.wall_minutes:g} 分钟" if a.wall_minutes else "") + (" ，无限循环" if a.endless else "") + f"） -> {out}", flush=True)
    STOP.clear()
    t0 = time.time()
    deadline = t0 + a.wall_minutes * 60 if a.wall_minutes else None
    gen = task_stream(out, scenes, personas, seeds, a.endless, a.redo, a.retry_failed)
    free = list(range(a.jobs))
    futs: dict = {}
    n = 0
    exhausted = False
    interrupted = False
    ex = cf.ThreadPoolExecutor(max_workers=a.jobs)
    try:
        while True:
            while free and not exhausted and not (deadline and time.time() >= deadline):
                nxt = next(gen, None)
                if nxt is None:
                    exhausted = True
                    break
                s, p, sd = nxt
                slot = free.pop(0)
                futs[ex.submit(run_case, out, s, p, sd, a.duration, slot, a.timeout_scale, a.fake)] = slot
            if not futs:
                break
            done, _ = cf.wait(futs, timeout=1.0, return_when=cf.FIRST_COMPLETED)
            for f in done:
                free.append(futs.pop(f))
                try:
                    info = f.result()
                except Exception as e:  # keep the batch alive on scheduler-side errors
                    print(f"调度错误: {e!r}", flush=True)
                    continue
                if info is None:
                    continue
                n += 1
                manifest["finished_cases"] = n
                save()
                print(f"[{n}/{'?' if a.endless else total}] {info['scene_id']}-{info['persona']}-{info['seed']}: "
                      f"{info['status']} {info.get('verdict') or '-'} {info['wall_s']}s"
                      + (f"  {info['errors'][0][:120]}" if info["errors"] else ""), flush=True)
    except KeyboardInterrupt:
        interrupted = True
        STOP.set()
        print("\n收到 Ctrl-C：停止派发并终止在跑的进程（被打断的局不记录，续跑时会重跑）…", flush=True)
        kill_all()
    finally:
        ex.shutdown(wait=True, cancel_futures=True)
    manifest["ended"] = dt.datetime.now().isoformat(timespec="seconds") + (" (interrupted)" if interrupted else
                                                                          " (wall budget)" if deadline and time.time() >= deadline else "")
    manifest["wall_s"] = round(time.time() - t0)
    save()
    print(f"batch 墙钟 {time.time() - t0:.0f} s，完成 {n} 局", flush=True)
    return cmd_report(argparse.Namespace(dir=str(out)))


# ── rerun ────────────────────────────────────────────────────────────────────

def cmd_rerun(a) -> int:
    out = Path(a.dir)
    d = out / "cases" / a.case
    if not (d / "case.json").exists():
        cands = [p for p in (out / "cases").glob(f"{a.case}*") if (p / "case.json").exists()]
        if len(cands) != 1:
            print(f"找不到局 {a.case!r}（匹配 {len(cands)} 个）")
            return 2
        d = cands[0]
    info = json.loads((d / "case.json").read_text(encoding="utf-8"))
    rd = d / "rerun"
    rd.mkdir(exist_ok=True)
    (rd / "soak.json").unlink(missing_ok=True)
    cmd = [str(c) for c in info["cmd"]]
    cmd = [f"--out={rd}" if c.startswith("--out=") else c for c in cmd]
    if a.windowed:
        cleaned, skip = [], False
        for c in cmd:
            if skip:
                skip = False
                continue
            if c == "--headless":
                continue
            if c == "--fixed-fps":
                skip = True
                continue
            cleaned.append(c)
        cmd = cleaned
    scene = {"res": info["scene"], "id": info["scene_id"], "structure": info["scene_id"].split("_")[0],
             "variant": info["scene_id"].split("_var_", 1)[-1]}
    if info.get("fake"):
        status, code, text = fake_run(scene, info["persona"], int(info["seed"]), float(info.get("duration", 30)), rd)
        print(text)
    else:
        if not Path(cmd[0]).exists():
            print(f"找不到 Godot 引擎: {cmd[0]}")
            return 2
        env = os.environ.copy() if a.windowed else slot_env(rd / "home")
        print("运行:", " ".join(cmd), flush=True)
        status, code = run_process(cmd, env, rd / "run.log", wall_timeout(float(info.get("duration", 300)), 2.0) if not a.windowed else 1e9)
        text = tail_text(rd / "run.log")
        done = [l for l in text.splitlines() if l.startswith("SOAK_DONE")]
        print(done[-1] if done else f"exit {code} ({status})，无 SOAK_DONE 行")
    sp = rd / "soak.json"
    if sp.exists():
        s = json.loads(sp.read_text(encoding="utf-8"))
        print(f"verdict={s.get('verdict')} 事件 {len(s.get('events', []))} 条 -> {sp}")
    else:
        print("未生成 soak.json")
    return 0


# ── report ───────────────────────────────────────────────────────────────────

def load_cases(out: Path) -> list[dict]:
    cases = []
    for d in sorted((out / "cases").glob("*-*")):
        p = d / "case.json"
        if not p.exists():
            continue
        try:
            info = json.loads(p.read_text(encoding="utf-8"))
        except ValueError:
            continue
        soak = None
        sp = d / "soak.json"
        if sp.exists():
            try:
                soak = json.loads(sp.read_text(encoding="utf-8"))
            except ValueError:
                soak = None
        info["soak"] = soak
        info["name"] = d.name
        info["dir"] = d
        info["eff"] = eff_verdict(info)
        cases.append(info)
    return cases


def eff_verdict(c: dict) -> str:
    if c.get("status") != "ok":
        return c.get("status") or "no_report"
    return str((c.get("soak") or {}).get("verdict") or "no_report")


def worst(vs) -> str:
    vs = list(vs)
    for w in WORST:
        if w in vs:
            return w
    return vs[0] if vs else "-"


def g(d, *keys, default=None):
    for k in keys:
        if not isinstance(d, dict):
            return default
        d = d.get(k)
    return default if d is None else d


def ratio(n, d):
    return n / d if d else None


def mean(xs):
    xs = [x for x in xs if x is not None]
    return sum(xs) / len(xs) if xs else None


def pc(x) -> str:
    return "—" if x is None else f"{100 * x:.0f}%"


def case_cov(c: dict) -> tuple:
    cov = g(c, "soak", "coverage", default={}) or {}
    return (ratio(cov.get("cells_visited", 0), cov.get("cells_total", 0)),
            ratio(len(cov.get("levels_visited") or []), len(cov.get("levels_total") or [])),
            ratio(len(cov.get("anchors_visited") or []), len(cov.get("anchors_total") or [])))


def num(v, default=0.0) -> float:
    try:
        return float(v)
    except (TypeError, ValueError):
        return default


def hms(sec: float) -> str:
    return f"{sec / 3600:.2f} 小时"


def percentile(xs: list, q: float):
    """Linear-interpolated percentile (q in 0..100) of a list of numbers; None when empty."""
    xs = sorted(xs)
    if not xs:
        return None
    k = (len(xs) - 1) * q / 100.0
    lo = int(k)
    hi = min(lo + 1, len(xs) - 1)
    return xs[lo] + (xs[hi] - xs[lo]) * (k - lo)


def clear_laps(cs: list[dict]) -> list[dict]:
    """Clean clears (a lap that touched every anchor from spawn_entry with no respawn) of these cases."""
    out = []
    for c in cs:
        for lap in g(c, "soak", "clears", default=[]) or []:
            if lap.get("clean", True):
                out.append(lap)
    return out


def clear_stats(laps: list[dict]) -> dict:
    """Game-time clear statistics. Durations are game seconds (physics ticks / 60), not wall clock."""
    ds = [num(l.get("duration")) for l in laps]
    if not ds:
        return {"n": 0}
    m = sum(ds) / len(ds)
    p5, p95 = percentile(ds, 5), percentile(ds, 95)
    dist = [num(l.get("distance_m")) for l in laps]
    return {"n": len(ds), "mean": m, "p5": p5, "p50": percentile(ds, 50), "p95": p95, "min": min(ds), "max": max(ds),
            "p5_ratio": p5 / m if m else None, "p95_ratio": p95 / m if m else None, "dist": sum(dist) / len(dist)}


def clear_row(label: str, st: dict, cases: int, cleared_cases: int) -> str:
    if not st["n"]:
        return f"| {label} | {cases} | 0 | 0 | — | — | — | — | — | — |"
    flag = "" if st["n"] >= 20 else " ⚠样本少"
    return (f"| {label} | {cases} | {cleared_cases} | {st['n']}{flag} | {mmss(st['mean'])} | {mmss(st['p5'])} | {mmss(st['p95'])} | "
            f"{pc(st['p5_ratio'])} | {pc(st['p95_ratio'])} | {st['dist']:.0f} |")


def mmss(sec: float) -> str:
    return f"{int(sec) // 60}:{sec % 60:04.1f}（{sec:.1f}s）"


def md_cell(s) -> str:
    return str(s).replace("|", "/").replace("\n", " ")


def aggregate_scene(cs: list[dict]) -> dict:
    n = len(cs)
    cov = [case_cov(c) for c in cs]
    reach_total, reach_false = Counter(), Counter()
    for c in cs:
        for aid, ok in (g(c, "soak", "reach", default={}) or {}).items():
            reach_total[aid] += 1
            if not ok:
                reach_false[aid] += 1
    unreachable = sorted(a for a in reach_false if reach_false[a] * 2 >= reach_total[a])
    p99 = [num(g(c, "soak", "perf", "step_ms_p99")) for c in cs if c.get("soak")]
    return {"runs": n, "ok_rate": ratio(sum(c["eff"] == "ok" for c in cs), n),
            "stuck": sum(c["eff"] == "stuck" for c in cs), "fell": sum(c["eff"] == "fell" for c in cs),
            "nan": sum(c["eff"] == "nan" for c in cs), "failed_status": sum(c["status"] != "ok" for c in cs),
            "cells": mean([x[0] for x in cov]), "levels": mean([x[1] for x in cov]), "anchors": mean([x[2] for x in cov]),
            "unreachable": unreachable, "reach_false": reach_false, "reach_total": reach_total,
            "p99_max": max(p99) if p99 else None, "worst": worst(c["eff"] for c in cs)}


def repro(out: Path, name: str) -> str:
    rel = out.relative_to(ROOT).as_posix() if out.is_relative_to(ROOT) else str(out)
    return f"python tools/playtest/liminal_soak.py rerun {rel} {name}"


def cmd_report(a) -> int:
    out = Path(a.dir)
    cases = load_cases(out)
    if not cases:
        print("没有局记录:", out)
        return 1
    man = json.loads((out / "batch.json").read_text(encoding="utf-8")) if (out / "batch.json").exists() else {}
    by_scene, by_persona = defaultdict(list), defaultdict(list)
    for c in cases:
        by_scene[c["scene_id"]].append(c)
        by_persona[c["persona"]].append(c)
    scene_ids = sorted(by_scene)
    personas = [p for p in PERSONAS if p in by_persona] + sorted(p for p in by_persona if p not in PERSONAS)

    # runs.csv / events.csv
    runs, events = [], []
    for c in cases:
        s = c.get("soak") or {}
        cn, cl, ca = case_cov(c)
        cnt = s.get("counters") or {}
        runs.append({"case": c["name"], "scene_id": c["scene_id"], "persona": c["persona"], "seed": c["seed"], "status": c["status"],
                     "verdict": s.get("verdict", ""), "effective": c["eff"], "exit": c.get("exit"), "wall_s": c.get("wall_s"),
                     "game_s": s.get("game_seconds", 0), "clears": len([l for l in (s.get("clears") or []) if l.get("clean", True)]), "frames": s.get("frames", 0), "events": len(s.get("events") or []),
                     "goals_reached": cnt.get("goals_reached", 0), "goals_failed": cnt.get("goals_failed", 0), "stuck": cnt.get("stuck", 0),
                     "fell": cnt.get("fell", 0), "respawns": cnt.get("respawns", 0), "jumps": cnt.get("jumps", 0),
                     "distance_m": cnt.get("distance_m", 0), "level_changes": cnt.get("level_changes", 0),
                     "cell_cov": "" if cn is None else round(cn, 3), "level_cov": "" if cl is None else round(cl, 3),
                     "anchor_cov": "" if ca is None else round(ca, 3),
                     "step_ms_p99": g(s, "perf", "step_ms_p99", default=""), "step_ms_max": g(s, "perf", "step_ms_max", default=""),
                     "load_s": g(s, "perf", "load_s", default="")})
        for e in s.get("events") or []:
            pos = e.get("pos") or [None, None, None]
            pos = (list(pos) + [None] * 3)[:3]
            events.append({"case": c["name"], "scene_id": c["scene_id"], "persona": c["persona"], "seed": c["seed"], "t": e.get("t"),
                           "kind": e.get("kind"), "severity": e.get("severity"), "x": pos[0], "y": pos[1], "z": pos[2],
                           "detail": e.get("detail", "")})
    lap_rows = []
    for c in cases:
        for i, lap in enumerate(g(c, "soak", "clears", default=[]) or []):
            lap_rows.append({"case": c["name"], "scene_id": c["scene_id"], "persona": c["persona"], "seed": c["seed"], "lap": i + 1,
                             "end_game_s": lap.get("t"), "duration_game_s": lap.get("duration"), "distance_m": lap.get("distance_m"),
                             "respawns": lap.get("respawns"), "clean": lap.get("clean", True)})
    write_csv(out / "clears.csv", lap_rows)
    stat_rows = []
    for label, cs in [("ALL", cases)] + [(f"persona:{p}", by_persona[p]) for p in personas] + [(f"scene:{sid}", by_scene[sid]) for sid in scene_ids]:
        st = clear_stats(clear_laps(cs))
        stat_rows.append({"scope": label, "cases": len(cs), "laps": st["n"], **({} if not st["n"] else {
            "mean_s": round(st["mean"], 2), "p5_s": round(st["p5"], 2), "p50_s": round(st["p50"], 2), "p95_s": round(st["p95"], 2),
            "min_s": round(st["min"], 2), "max_s": round(st["max"], 2), "p5_over_mean": round(st["p5_ratio"], 3),
            "p95_over_mean": round(st["p95_ratio"], 3), "mean_distance_m": round(st["dist"], 1)})})
    keys = ["scope", "cases", "laps", "mean_s", "p5_s", "p50_s", "p95_s", "min_s", "max_s", "p5_over_mean", "p95_over_mean", "mean_distance_m"]
    write_csv(out / "clear_stats.csv", [{k: r.get(k, "") for k in keys} for r in stat_rows])
    write_csv(out / "runs.csv", runs)
    write_csv(out / "events.csv", events)

    # scenes.csv
    scene_agg = {sid: aggregate_scene(by_scene[sid]) for sid in scene_ids}
    scene_rows = []
    for sid in scene_ids:
        ag = scene_agg[sid]
        scene_rows.append({"scene_id": sid, "runs": ag["runs"], "ok_rate": "" if ag["ok_rate"] is None else round(ag["ok_rate"], 3),
                           "stuck_runs": ag["stuck"], "fell_runs": ag["fell"], "nan_runs": ag["nan"], "failed_status_runs": ag["failed_status"],
                           "cell_cov": "" if ag["cells"] is None else round(ag["cells"], 3),
                           "level_cov": "" if ag["levels"] is None else round(ag["levels"], 3),
                           "anchor_cov": "" if ag["anchors"] is None else round(ag["anchors"], 3),
                           "unreachable_anchors": " ".join(ag["unreachable"]), "step_ms_p99_max": "" if ag["p99_max"] is None else ag["p99_max"],
                           "worst": ag["worst"]})
    write_csv(out / "scenes.csv", scene_rows)

    write_summary(out, man, cases, scene_ids, scene_agg, personas, by_persona, events)
    build_html(out, man, cases, scene_ids, scene_agg, personas, by_scene, events)
    print("REPORT", out / "report.html")
    return 0


def write_summary(out, man, cases, scene_ids, scene_agg, personas, by_persona, events) -> None:
    total_game = sum(num(g(c, "soak", "game_seconds")) for c in cases)
    total_wall = sum(num(c.get("wall_s")) for c in cases)
    eff = Counter(c["eff"] for c in cases)
    st = Counter(c["status"] for c in cases)
    L = ["# 阈限世界耐久试玩（soak）统计", "",
         f"提交 {man.get('git', '?')} · {len(scene_ids)} 个场景 · 人格 {len(personas)} 种 · 无头 `--fixed-fps 60` 物理试玩"
         + (" · **假数据自测（--fake）**" if man.get("fake") else ""), "",
         "## 1. 总览", "", "| 项目 | 数值 |", "|---|---|",
         f"| 局数 | {len(cases)} |", f"| 总游戏时长 | {hms(total_game)}（{total_game:.0f} s） |",
         f"| 总墙钟（各局相加） | {hms(total_wall)}；批次实际墙钟 {num(man.get('wall_s')) / 60:.1f} 分钟 |",
         f"| 结论（verdict，非 ok 状态以状态计） | " + "、".join(f"{k} {eff[k]}" for k in WORST if eff.get(k)) + " |",
         f"| 运行状态（status） | " + "、".join(f"{k} {v}" for k, v in sorted(st.items())) + " |",
         f"| 批次结束 | {man.get('ended') or '—'} |", ""]

    L += ["## 2. 按场景汇总", "",
          "| 场景 | 局数 | ok 率 | stuck 局 | fell 局 | nan 局 | 平均格覆盖率 | 楼层覆盖 | anchor 覆盖 | 不可达 anchor | step_ms p99 最大 |",
          "|---|---|---|---|---|---|---|---|---|---|---|"]
    for sid in scene_ids:
        ag = scene_agg[sid]
        p99_txt = "—" if ag["p99_max"] is None else format(ag["p99_max"], ".1f")
        L.append(f"| {sid} | {ag['runs']} | {pc(ag['ok_rate'])} | {ag['stuck']} | {ag['fell']} | {ag['nan']} | {pc(ag['cells'])} | "
                 f"{pc(ag['levels'])} | {pc(ag['anchors'])} | {md_cell(' '.join(ag['unreachable'])) or '—'} | "
                 f"{p99_txt} |")
    L.append("")

    L += ["## 3. 按人格汇总", "",
          "| 人格 | 局数 | ok 率 | stuck 局 | fell 局 | nan 局 | 异常状态局 | 平均行走距离 (m) | 平均到达目标 | 平均格覆盖率 | 平均 anchor 覆盖 | 每局墙钟中位 (s) |",
          "|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for p in personas:
        cs = by_persona[p]
        ag = aggregate_scene(cs)
        dist = mean([num(g(c, "soak", "counters", "distance_m")) for c in cs if c.get("soak")])
        goals = mean([num(g(c, "soak", "counters", "goals_reached")) for c in cs if c.get("soak")])
        L.append(f"| {PERSONA_ZH.get(p, p)} `{p}` | {len(cs)} | {pc(ag['ok_rate'])} | {ag['stuck']} | {ag['fell']} | {ag['nan']} | {ag['failed_status']} | "
                 f"{'—' if dist is None else format(dist, '.0f')} | {'—' if goals is None else format(goals, '.1f')} | {pc(ag['cells'])} | {pc(ag['anchors'])} | "
                 f"{med([num(c.get('wall_s')) for c in cs])} |")
    L.append("")

    L += ["## 4. 通关时长（游戏内时间，未加速）", "",
          "“通关”= 玩家从 `spawn_entry` 出发，**走遍该结构全部 anchor**（每个 anchor 1.5 m 内）为一圈；一圈结束后放回入口重新开始，一局可累计多圈。"
          "只统计**中途没被放回**（没掉落 / 没被困）的干净圈。时长按游戏内时间计（物理步数 ÷ 60，玩家速度 2.4 m/s 走、3.9 m/s 冲刺），"
          "**与测试加速无关**——无头 `--fixed-fps 60` 跑得比真实时间快几十倍，墙钟不参与计算。"
          "“P5 / P95 占均值”= 该分位时长除以平均时长。AI 路线含随机停顿与冲刺，真人通常更慢；有 anchor 不可达的场景无法通关，不出现在表里。", "",
          "| 范围 | 局数 | 有通关的局 | 通关圈数 | 平均时长 | P5 时长 | P95 时长 | P5 占均值 | P95 占均值 | 平均路程 (m) |",
          "|---|---|---|---|---|---|---|---|---|---|"]
    allc = [c for p in personas for c in by_persona[p]]
    L.append(clear_row("**全部**", clear_stats(clear_laps(allc)), len(allc), sum(1 for c in allc if clear_laps([c]))))
    for p in personas:
        cs = by_persona[p]
        L.append(clear_row(f"人格 {PERSONA_ZH.get(p, p)} `{p}`", clear_stats(clear_laps(cs)), len(cs), sum(1 for c in cs if clear_laps([c]))))
    L += ["", "| 场景 | 局数 | 有通关的局 | 通关圈数 | 平均时长 | P5 时长 | P95 时长 | P5 占均值 | P95 占均值 | 平均路程 (m) |",
          "|---|---|---|---|---|---|---|---|---|---|"]
    by_scene_cases: dict = defaultdict(list)
    for c in allc:
        by_scene_cases[c["scene_id"]].append(c)
    md_no_clear: list[str] = []
    for sid in scene_ids:
        cs = by_scene_cases[sid]
        if clear_stats(clear_laps(cs))["n"]:
            L.append(clear_row(sid, clear_stats(clear_laps(cs)), len(cs), sum(1 for c in cs if clear_laps([c]))))
        else:
            md_no_clear.append(sid)
    if md_no_clear:
        L += ["", f"无通关数据的场景（{len(md_no_clear)} 个）：" + "、".join(f"`{x}`" for x in md_no_clear)]
    L.append("")

    groups: dict = {}
    for e in events:
        if e["severity"] not in ("warn", "bad"):
            continue
        k = (e["kind"], e["scene_id"])
        gr = groups.setdefault(k, {"n": 0, "sev": "warn", "rep": None, "bad_n": 0})
        gr["n"] += 1
        if e["severity"] == "bad":
            gr["sev"] = "bad"
            gr["bad_n"] += 1
            if gr["rep"] is None or gr["rep"]["severity"] != "bad":
                gr["rep"] = e
        elif gr["rep"] is None:
            gr["rep"] = e
    L += ["## 5. 严重事件 Top 30", "", "按 严重度（bad 先）、次数 排序；位置为代表局的事件坐标 (x, y, z)。", "",
          "| 事件 | 场景 | 严重度 | 次数 | 代表局 | 时间 (s) | 位置 |", "|---|---|---|---|---|---|---|"]
    top = sorted(groups.items(), key=lambda kv: (-SEV_RANK[kv[1]["sev"]], -kv[1]["n"], kv[0]))[:30]
    for (kind, sid), gr in top:
        r = gr["rep"]
        pos = ", ".join("?" if v is None else f"{num(v):.1f}" for v in (r["x"], r["y"], r["z"]))
        L.append(f"| {kind} | {sid} | {gr['sev']} | {gr['n']} | {r['case']} | {r['t']} | ({pos}) |")
    if not top:
        L.append("| — | — | — | 0 | — | — | — |")
    L.append("")

    L += ["## 6. 不可达 anchor（导航可达性，从 spawn_entry 出发）", "",
          "| 场景 | anchor | 不可达局数 / 统计局数 | 判定 |", "|---|---|---|---|"]
    n5 = 0
    for sid in scene_ids:
        ag = scene_agg[sid]
        for aid in sorted(ag["reach_false"]):
            f, t = ag["reach_false"][aid], ag["reach_total"][aid]
            L.append(f"| {sid} | {aid} | {f} / {t} | {'不可达' if f * 2 >= t else '偶发'} |")
            n5 += 1
    if not n5:
        L.append("| — | — | — | 无 |")
    L.append("")

    bad_cases = [c for c in cases if c["status"] != "ok" or c["eff"] != "ok"]
    L += [f"## 7. 失败局清单（{len(bad_cases)}）", "",
          "| 局 | status | verdict | 退出码 | 墙钟 (s) | 复现 |", "|---|---|---|---|---|---|"]
    for c in bad_cases[:300]:
        L.append(f"| {c['name']} | {c['status']} | {c.get('verdict') or '—'} | {c.get('exit')} | {c.get('wall_s')} | `{repro(out, c['name'])}` |")
    if len(bad_cases) > 300:
        L.append(f"| …另有 {len(bad_cases) - 300} 局，见 runs.csv | | | | | |")
    if not bad_cases:
        L.append("| — | — | — | — | — | 全部通过 |")
    L += ["", "完整的可视化（verdict 热力表、各场景俯视热图）见 [report.html](report.html)。", ""]
    (out / "summary.md").write_text("\n".join(L), encoding="utf-8")


# ── html ─────────────────────────────────────────────────────────────────────

LV_PALETTE = ["#2f6fdb", "#d8452c", "#2a9d62", "#c2408f", "#8a6d1f", "#6b5bd6"]
CSS = """
body{font:14px/1.5 -apple-system,"Microsoft YaHei",Segoe UI,sans-serif;margin:0;padding:24px;background:#f6f7f9;color:#222}
h1{margin:0 0 4px}h2{margin:28px 0 10px;border-bottom:2px solid #ddd;padding-bottom:4px}
.cards{display:flex;flex-wrap:wrap;gap:12px}.card{background:#fff;border-radius:8px;padding:10px 16px;box-shadow:0 1px 3px #0002;min-width:120px}
.card b{display:block;font-size:22px}.card span{color:#666;font-size:12px}
table{border-collapse:collapse;background:#fff;font-size:12px}th,td{border:1px solid #ddd;padding:3px 8px;text-align:left}
th{background:#eef0f3}td.num{text-align:right}
.hm td{text-align:center;color:#fff;min-width:78px;font-weight:600}.hm td.l{color:#222;background:#fff;text-align:left;font-weight:400}
.legend span{display:inline-block;margin:0 10px 4px 0}.legend i{display:inline-block;width:12px;height:12px;border-radius:2px;margin-right:4px;vertical-align:-2px}
.scene{background:#fff;border-radius:8px;padding:10px 14px;margin:12px 0;box-shadow:0 1px 3px #0002}
.scene h3{margin:0 0 6px}.scene .row{display:flex;gap:16px;flex-wrap:wrap;align-items:flex-start}
svg{background:#fafafa;border:1px solid #ddd}details{margin-top:6px}summary{cursor:pointer;color:#2f6fdb}
.muted{color:#888}
.v3btn{margin-left:10px;font-size:12px;padding:1px 10px;cursor:pointer;border:1px solid #2f6fdb;color:#2f6fdb;background:#fff;border-radius:4px}
.v3slot{flex-basis:100%}.v3box{margin-top:8px;border:1px solid #ccd;border-radius:6px;overflow:hidden;background:#fff}
.v3bar{display:flex;flex-wrap:wrap;gap:6px 14px;align-items:center;padding:6px 10px;background:#eef0f3;font-size:12px}
.v3bar label{white-space:nowrap}.v3bar input[type=range]{width:96px;vertical-align:middle}
.v3bar button{font-size:12px;padding:1px 8px;cursor:pointer}.v3bar i{display:inline-block;width:11px;height:11px;border-radius:2px;margin:0 3px 0 6px;vertical-align:-1px}
.v3jump{flex-basis:100%;display:flex;flex-wrap:wrap;gap:4px}.v3jump button.st2{border-color:#c00;color:#c00}.v3jump button.st0{border-color:#1a9850;color:#1a9850}
.v3cv{display:block;width:100%;height:560px;cursor:grab;background:#eef0f4}.v3msg{padding:2px 10px;font-size:12px;color:#666}.v3help{padding:0 10px 6px;font-size:12px}
"""


# ── 3D 视图数据（几何 = 静态碰撞体三角面；轨迹点 / anchor / 事件叠加其上）────────────────────────────

MESH_CACHE = ROOT / ".runtime" / "liminal_soak" / "_mesh_cache"
PT_GRID = 0.15      # 轨迹点去重网格（m）
PT_CAP = 9000       # 每场景最多保留的轨迹点


def mesh_cache_path(scene_res: str, sid: str) -> Path:
    src = ROOT / scene_res.replace("res://", "")
    key = hashlib.sha1(src.read_bytes()).hexdigest()[:10] if src.exists() else "missing"
    return MESH_CACHE / f"{sid}-{key}.bin"


def ensure_meshes(scenes: dict, jobs: int = 4) -> dict:
    """scenes: scene_id -> res:// 路径。缓存按 .tscn 内容哈希；缺的并行导出。返回 id -> bin 路径（导出失败的不在其中）。"""
    MESH_CACHE.mkdir(parents=True, exist_ok=True)
    out: dict = {}
    todo: list = []
    for sid, res in scenes.items():
        bp = mesh_cache_path(res, sid)
        if bp.exists() and bp.stat().st_size > 8:
            out[sid] = bp
        else:
            todo.append((sid, res, bp))
    if not todo:
        return out
    if not Path(godot()).exists():
        print(f"  3D 几何: 找不到 Godot，跳过 {len(todo)} 个场景")
        return out

    def run(item):
        sid, res, bp = item
        for old in MESH_CACHE.glob(f"{sid}-*.bin"):
            old.unlink(missing_ok=True)
        cmd = [str(godot()), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT), "-s", "res://tools/playtest/liminal_mesh.gd",
               "--", f"--scene={res}", f"--out={bp}"]
        try:
            r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, timeout=180)
        except subprocess.TimeoutExpired:
            return sid, None
        return sid, bp if (r.returncode == 0 and bp.exists()) else None

    print(f"  3D 几何: 导出 {len(todo)} 个场景（缓存命中 {len(out)}）…")
    with cf.ThreadPoolExecutor(max_workers=max(1, jobs)) as ex:
        for sid, bp in ex.map(run, todo):
            if bp is not None:
                out[sid] = bp
            else:
                print(f"  3D 几何导出失败: {sid}")
    return out


def pack_scene_data(sid: str, bin_path: Path, cs: list, evs: list, personas: list) -> str:
    """返回 base64(zlib(二进制))。布局: u32 json_len | json | pad4 | verts u16x3nv | pad4 | idx u16/u32 x3nt | pad4 | pts u16x3np | pad4 | persona u8 x np"""
    import numpy as np
    raw = bin_path.read_bytes()
    nvf = struct.unpack_from("<i", raw, 0)[0]
    v = np.frombuffer(raw, dtype="<f4", count=nvf, offset=4).reshape(-1, 3).astype(np.float64)
    ni = struct.unpack_from("<i", raw, 4 + nvf * 4)[0]
    idx = np.frombuffer(raw, dtype="<i4", count=ni, offset=8 + nvf * 4).reshape(-1, 3)
    # 焊接 1 cm 内的重复顶点、去退化 / 重复三角形
    q = np.round(v * 100).astype(np.int64)
    uq, inv = np.unique(q, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    tris = inv[idx]
    keep = (tris[:, 0] != tris[:, 1]) & (tris[:, 1] != tris[:, 2]) & (tris[:, 0] != tris[:, 2])
    tris = np.unique(np.sort(tris[keep], axis=1), axis=0) if keep.any() else tris[:0]
    used = np.unique(tris)
    remap = -np.ones(len(uq), dtype=np.int64)
    remap[used] = np.arange(len(used))
    verts = uq[used] / 100.0
    tris = remap[tris]
    # 轨迹点
    pts, per = [], []
    pidx = {p: i for i, p in enumerate(personas)}
    seen = set()
    for c in cs:
        sk = c.get("soak") or {}
        pi = pidx.get(c.get("persona"), 0)
        for row in sk.get("track") or []:
            try:
                x, y, z = float(row[1]), float(row[2]), float(row[3])
            except (TypeError, ValueError, IndexError):
                continue
            key = (round(x / PT_GRID), round(y / PT_GRID), round(z / PT_GRID), pi)
            if key in seen:
                continue
            seen.add(key)
            pts.append((x, y, z))
            per.append(pi)
    if len(pts) > PT_CAP:
        step = math.ceil(len(pts) / PT_CAP)
        pts, per = pts[::step], per[::step]
    # anchor（取各局里最好的状态）与事件
    anchors: dict = {}
    for c in cs:
        sk = c.get("soak") or {}
        vis = set(g(sk, "coverage", "anchors_visited", default=[]) or [])
        for aid, pos in (sk.get("anchor_pos") or {}).items():
            st = 0 if aid in vis else (1 if (sk.get("reach") or {}).get(aid, True) else 2)
            old = anchors.get(aid)
            if old is None or st < old[4]:
                anchors[aid] = [aid, pos[0], pos[1], pos[2], st]
    marks = [[e["kind"], num(e["x"]), num(e["y"]), num(e["z"]), e["severity"]] for e in evs
             if e["kind"] in MARK_KINDS and e["x"] is not None and e["z"] is not None][:400]
    P = np.array(pts, dtype=np.float64).reshape(-1, 3)
    allp = [verts]
    if len(P):
        allp.append(P)
    for a in anchors.values():
        allp.append(np.array([[a[1], a[2], a[3]]]))
    for m in marks:
        allp.append(np.array([[m[1], m[2], m[3]]]))
    cat = np.concatenate(allp)
    lo = cat.min(axis=0) - 0.05
    hi = cat.max(axis=0) + 0.05
    span = np.maximum(hi - lo, 1e-3)

    def qz(a):
        return np.clip(np.round((a - lo) / span * 65535), 0, 65535).astype("<u2").tobytes()

    idx32 = len(verts) > 65535
    hdr = {"id": sid, "lo": [round(float(x), 4) for x in lo], "hi": [round(float(x), 4) for x in hi], "nv": int(len(verts)), "nt": int(len(tris)),
           "idx32": idx32, "np": int(len(P)), "personas": personas, "anchors": list(anchors.values()), "marks": marks}
    hj = json.dumps(hdr, ensure_ascii=False, separators=(",", ":")).encode("utf-8")

    def pad(b):
        return b + b"\x00" * (-len(b) % 4)

    blob = pad(struct.pack("<I", len(hj)) + hj) + pad(qz(verts))
    blob += pad(tris.astype("<u4" if idx32 else "<u2").tobytes())
    blob += pad(qz(P) if len(P) else b"")
    blob += np.array(per, dtype="u1").tobytes()
    return base64.b64encode(zlib.compress(blob, 9)).decode("ascii")


def viewer_js() -> str:
    return (Path(__file__).with_name("liminal_viewer.js")).read_text(encoding="utf-8")


def level_of(y: float, levels: list[float]) -> float:
    if not levels:
        return math.floor((y + 0.75) / 4.0) * 4.0
    cand = [l for l in levels if l <= y + 0.75]
    return max(cand) if cand else min(levels)


def scene_svg(cs: list[dict], evs: list[dict]) -> str:
    pts = []
    levels: list[float] = []
    anchors: dict = {}  # id -> [x, y, z, 状态]  状态: 0 到访 / 1 可达未到访 / 2 不可达
    for c in cs:
        s = c.get("soak") or {}
        for aid, pos in (s.get("anchor_pos") or {}).items():
            visited = aid in (g(s, "coverage", "anchors_visited", default=[]) or [])
            reach_ok = (s.get("reach") or {}).get(aid, True)
            st = 0 if visited else (1 if reach_ok else 2)
            old = anchors.get(aid)
            if old is None or st < old[3]:
                anchors[aid] = [pos[0], pos[1], pos[2], st]
        levels = levels or [num(v) for v in (g(s, "coverage", "levels_total", default=[]) or [])]
        for row in s.get("track") or []:
            try:
                pts.append((float(row[1]), float(row[2]), float(row[3])))
            except (TypeError, ValueError, IndexError):
                continue
    marks = []
    for e in evs:
        if e["kind"] in MARK_KINDS and e["x"] is not None and e["z"] is not None:
            marks.append((num(e["x"]), num(e["z"]), e["kind"]))
    if len(pts) > 3000:
        step = math.ceil(len(pts) / 3000)
        pts = pts[::step]
    marks = marks[:400]
    if not pts and not marks and not anchors:
        return '<p class="muted">无轨迹数据</p>'
    xs = [p[0] for p in pts] + [m[0] for m in marks] + [a[0] for a in anchors.values()]
    zs = [p[2] for p in pts] + [m[1] for m in marks] + [a[2] for a in anchors.values()]
    minx, maxx, minz, maxz = min(xs), max(xs), min(zs), max(zs)
    spanx, spanz = max(maxx - minx, 1.0), max(maxz - minz, 1.0)
    pad = 12
    sc = min(520 / spanx, 440 / spanz)
    w, h = spanx * sc + 2 * pad + (110 if anchors else 0), spanz * sc + 2 * pad  # 右侧留白放 anchor 名字
    lv_keys = sorted({level_of(p[1], levels) for p in pts})
    col = {k: LV_PALETTE[i % len(LV_PALETTE)] for i, k in enumerate(lv_keys)}
    parts = [f'<svg width="{w:.0f}" height="{h:.0f}" viewBox="0 0 {w:.0f} {h:.0f}" xmlns="http://www.w3.org/2000/svg">',
             f'<rect x="{pad}" y="{pad}" width="{spanx * sc:.1f}" height="{spanz * sc:.1f}" fill="none" stroke="#ccc" stroke-dasharray="3 3"/>']
    for k in lv_keys:
        # 每层一条 path（零长线段 + 圆头 = 圆点），像素去重后体积约为逐点 <circle> 的 1/6，浏览器不再卡
        seen = {(round((pad + (p[0] - minx) * sc) * 1.5), round((pad + (p[2] - minz) * sc) * 1.5))
                for p in pts if level_of(p[1], levels) == k}
        d = "".join(f"M{a / 1.5:.1f} {b / 1.5:.1f}h0" for a, b in sorted(seen))
        parts.append(f'<path d="{d}" stroke="{col[k]}" stroke-opacity="0.35" stroke-width="3.2" stroke-linecap="round" fill="none"/>')
    for x, z, kind in marks:
        cx, cy = pad + (x - minx) * sc, pad + (z - minz) * sc
        stroke = "#d00000" if kind != "stuck" else "#ff7a00"
        parts.append(f'<path d="M{cx - 3:.1f} {cy - 3:.1f}L{cx + 3:.1f} {cy + 3:.1f}M{cx - 3:.1f} {cy + 3:.1f}L{cx + 3:.1f} {cy - 3:.1f}" '
                     f'stroke="{stroke}" stroke-width="1.6" fill="none"><title>{html.escape(kind)}</title></path>')
    acol = {0: "#1a9850", 1: "#888", 2: "#d00000"}
    aword = {0: "已到访", 1: "可达未到访", 2: "不可达"}
    for aid, (ax, ay, az, st) in anchors.items():
        cx, cy = pad + (ax - minx) * sc, pad + (az - minz) * sc
        parts.append(f'<path d="M{cx:.1f} {cy - 6:.1f}L{cx + 6:.1f} {cy:.1f}L{cx:.1f} {cy + 6:.1f}L{cx - 6:.1f} {cy:.1f}Z" fill="{acol[st]}" fill-opacity="0.85" '
                     f'stroke="#fff" stroke-width="1"><title>{html.escape(aid)} y={ay:g} · {aword[st]}</title></path>')
        if st:
            parts.append(f'<text x="{cx + 8:.1f}" y="{cy + 3:.1f}" font-size="9" fill="{acol[st]}">{html.escape(aid)} y{ay:g}</text>')
    parts.append(f'<text x="{pad}" y="{h - 2:.0f}" font-size="10" fill="#666">x {minx:.0f}..{maxx:.0f} m · z {minz:.0f}..{maxz:.0f} m</text></svg>')
    leg = "".join(f'<span><i style="background:{col[k]}"></i>y≈{k:g}</span>' for k in lv_keys)
    return f'<div>{"".join(parts)}<div class="legend">{leg}<span style="color:#1a9850">◆ anchor 已到访</span><span style="color:#888">◆ 可达未到访</span><span style="color:#d00000">◆ 不可达</span><span style="color:#ff7a00">× stuck</span><span style="color:#d00000">× fell/nan/tunnel</span></div></div>'


def build_html(out, man, cases, scene_ids, scene_agg, personas, by_scene, events) -> None:
    ev_by_scene = defaultdict(list)
    for e in events:
        ev_by_scene[e["scene_id"]].append(e)
    total_game = sum(num(g(c, "soak", "game_seconds")) for c in cases)
    total_wall = sum(num(c.get("wall_s")) for c in cases)
    n_ok = sum(c["eff"] == "ok" for c in cases)
    n_bad_status = sum(c["status"] != "ok" for c in cases)
    E = html.escape
    H = [f'<!doctype html><html lang="zh"><head><meta charset="utf-8"><title>阈限世界耐久试玩报告</title><style>{CSS}</style></head><body>',
         "<h1>阈限世界耐久试玩报告</h1>",
         f'<div class="muted">{E(str(man.get("started", "")))} · 提交 {E(str(man.get("git", "?")))}'
         f'{" · 假数据自测" if man.get("fake") else ""} · 结束 {E(str(man.get("ended") or "—"))}</div>',
         '<div class="cards">']
    for big, small in [(len(cases), "局数"), (f"{total_game / 3600:.2f} h", "总游戏时长"), (f"{total_wall / 3600:.2f} h", "总墙钟（各局相加）"),
                       (pc(ratio(n_ok, len(cases))), "ok 率"), (len(cases) - n_ok, "非 ok 局"), (n_bad_status, "异常状态局"),
                       (len(events), "事件总数"), (len(scene_ids), "场景数")]:
        H.append(f'<div class="card"><b>{big}</b><span>{small}</span></div>')
    allst = clear_stats(clear_laps(cases))
    if allst["n"]:
        for big, small in [(mmss(allst["mean"]), "平均通关时长（游戏时间）"), (f"{allst['p5']:.1f}s / {allst['p95']:.1f}s", "P5 / P95 通关时长"),
                           (f"{pc(allst['p5_ratio'])} / {pc(allst['p95_ratio'])}", "P5 / P95 占均值"), (allst["n"], "通关圈数")]:
            H.append(f'<div class="card"><b>{big}</b><span>{small}</span></div>')
    H.append("</div>")

    H.append("<h2>通关时长（游戏内时间，未加速）</h2><p class='muted'>一圈 = 从 spawn_entry 出发走遍全部 anchor；只算中途没被放回的干净圈；"
             "时长 = 物理步数 ÷ 60，与无头加速无关。有 anchor 不可达的场景无法通关，不在表里。</p>"
             "<table><tr><th>范围</th><th>局数</th><th>有通关的局</th><th>圈数</th><th>平均</th><th>P5</th><th>P95</th><th>P5 占均值</th><th>P95 占均值</th><th>平均路程 m</th></tr>")
    scopes = [("全部", cases)] + [(f"人格 {PERSONA_ZH.get(p, p)}", [c for c in cases if c["persona"] == p]) for p in personas]         + [(sid, by_scene[sid]) for sid in scene_ids]
    no_clear: list[str] = []
    for label, cs in scopes:
        st = clear_stats(clear_laps(cs))
        hit = sum(1 for c in cs if clear_laps([c]))
        if st["n"]:
            H.append(f"<tr><td>{E(label)}</td><td class='num'>{len(cs)}</td><td class='num'>{hit}</td><td class='num'>{st['n']}{'' if st['n'] >= 20 else ' ⚠'}</td>"
                     f"<td class='num'>{st['mean']:.1f}s</td><td class='num'>{st['p5']:.1f}s</td><td class='num'>{st['p95']:.1f}s</td>"
                     f"<td class='num'>{pc(st['p5_ratio'])}</td><td class='num'>{pc(st['p95_ratio'])}</td><td class='num'>{st['dist']:.0f}</td></tr>")
        elif label == "全部" or label.startswith("人格 "):
            H.append(f"<tr><td>{E(label)}</td><td class='num'>{len(cs)}</td><td class='num'>0</td><td class='num'>0</td><td colspan='6' class='muted'>无通关</td></tr>")
        else:
            no_clear.append(label)
    H.append("</table>")
    if no_clear:
        H.append(f"<details><summary class='muted'>无通关数据的场景（{len(no_clear)} 个，多为有 anchor 不可达 / 本批时长不够走完一圈）</summary>"
                 f"<p class='muted'>{'、'.join(E(x) for x in no_clear)}</p></details>")

    H.append("<h2>场景 × 人格 verdict 热力表</h2><div class='legend'>"
             + "".join(f'<span><i style="background:{VCOLOR[k]}"></i>{k}</span>' for k in WORST) + "</div>")
    H.append("<table class='hm'><tr><th>场景</th>" + "".join(f"<th>{E(PERSONA_ZH.get(p, p))}</th>" for p in personas) + "<th>合计 ok 率</th></tr>")
    for sid in scene_ids:
        row = [f"<td class='l'>{E(sid)}</td>"]
        for p in personas:
            cs = [c for c in by_scene[sid] if c["persona"] == p]
            if not cs:
                row.append(f'<td style="background:{VCOLOR["-"]}">—</td>')
                continue
            w = worst(c["eff"] for c in cs)
            okn = sum(c["eff"] == "ok" for c in cs)
            seeds = ",".join(str(c["seed"]) for c in cs if c["eff"] != "ok")
            row.append(f'<td style="background:{VCOLOR.get(w, "#555")}" title="{E(seeds and "非 ok 种子: " + seeds)}">{E(w)} {okn}/{len(cs)}</td>')
        row.append(f"<td class='l'>{pc(scene_agg[sid]['ok_rate'])}</td>")
        H.append("<tr>" + "".join(row) + "</tr>")
    H.append("</table>")

    scene_data: dict = {}
    try:
        res_of = {sid: (by_scene[sid][0].get("soak") or {}).get("scene") for sid in scene_ids if by_scene[sid]}
        meshes = ensure_meshes({sid: r for sid, r in res_of.items() if r})
        for sid, bp in meshes.items():
            scene_data[sid] = pack_scene_data(sid, bp, by_scene[sid], ev_by_scene.get(sid, []), personas)
    except Exception as exc:  # 3D 只是附加视图，失败不能拖垮整份报告
        print(f"  3D 视图生成失败，报告仍按 2D 输出: {exc!r}")
        scene_data = {}
    H.append("<h2>场景俯视热图 / 3D 视图</h2><p class='muted'>2D：点 = 各局 track（约 1 Hz）按 x,z 叠加，按楼层 y 分色；红/橙叉 = stuck / fell 等事件位置。"
             "3D：点「3D 视图」——碰撞体实面渲染，轨迹点 / anchor / 事件贴在表面上，被楼板和墙遮挡时不显示（不是透视叠加）。每场景最多 3000 点（2D）/ 9000 点（3D，0.15 m 去重）。</p>")
    for sid in scene_ids:
        cs = by_scene[sid]
        ag = scene_agg[sid]
        evs = ev_by_scene.get(sid, [])
        v3 = f'<button class="v3btn" data-v3="{E(sid)}" onclick="openView(\'{E(sid)}\')">3D 视图</button>' if sid in scene_data else ""
        H.append(f'<div class="scene"><h3>{E(sid)} <span class="muted" style="font-size:12px">{ag["runs"]} 局 · ok {pc(ag["ok_rate"])} · '
                 f'格覆盖 {pc(ag["cells"])} · 楼层 {pc(ag["levels"])} · anchor {pc(ag["anchors"])}'
                 f'{" · 不可达: " + E(" ".join(ag["unreachable"])) if ag["unreachable"] else ""}</span>{v3}</h3><div class="row">')
        H.append(scene_svg(cs, evs))
        kinds = Counter((e["kind"], e["severity"]) for e in evs)
        H.append("<div><table><tr><th>事件</th><th>严重度</th><th>数量</th></tr>"
                 + ("".join(f"<tr><td>{E(str(k))}</td><td>{E(str(s))}</td><td class='num'>{n}</td></tr>"
                            for (k, s), n in sorted(kinds.items(), key=lambda kv: (-SEV_RANK.get(str(kv[0][1]), 0), -kv[1])))
                    or "<tr><td colspan=3 class='muted'>无事件</td></tr>") + "</table></div></div>")
        rows = sorted(evs, key=lambda e: (-SEV_RANK.get(str(e["severity"]), 0), num(e["t"])))[:300]
        H.append(f"<details><summary>事件明细（{len(evs)} 条{'，仅显示前 300' if len(evs) > 300 else ''}）</summary><table>"
                 "<tr><th>局</th><th>t (s)</th><th>事件</th><th>严重度</th><th>位置</th><th>说明</th></tr>")
        for e in rows:
            pos = ", ".join("?" if v is None else f"{num(v):.1f}" for v in (e["x"], e["y"], e["z"]))
            H.append(f"<tr><td>{E(e['case'])}</td><td class='num'>{E(str(e['t']))}</td><td>{E(str(e['kind']))}</td><td>{E(str(e['severity']))}</td>"
                     f"<td>({pos})</td><td>{E(str(e['detail']))}</td></tr>")
        H.append("</table></details>")
        H.append(f'<div class="v3slot" id="slot-{E(sid)}"></div></div>')

    bad = [c for c in cases if c["status"] != "ok" or c["eff"] != "ok"]
    H.append(f"<h2>失败局（{len(bad)}）</h2><details><summary>展开</summary><table><tr><th>局</th><th>status</th><th>verdict</th><th>复现命令</th></tr>")
    for c in bad[:300]:
        H.append(f"<tr><td>{E(c['name'])}</td><td>{E(c['status'])}</td><td>{E(str(c.get('verdict') or '—'))}</td><td><code>{E(repro(out, c['name']))}</code></td></tr>")
    H.append("</table></details>")
    if scene_data:
        for sid, b64 in scene_data.items():
            H.append(f'<script type="text/plain" id="d3-{E(sid)}">{b64}</script>')
        H.append(f"<script>{viewer_js()}</script>")
    H.append("</body></html>")
    (out / "report.html").write_text("\n".join(H), encoding="utf-8")


# ── main ─────────────────────────────────────────────────────────────────────

def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("run", help="run the scene x persona x seed matrix in parallel, then build the report")
    r.add_argument("--scenes", default="", help="comma separated substrings of scene id or structure (f01,f05); default all")
    r.add_argument("--personas", default=",".join(PERSONAS))
    r.add_argument("--seeds", default="1-2", help="e.g. 1-8 or 3,7,9-12")
    r.add_argument("--jobs", type=int, default=max(1, min(6, (os.cpu_count() or 2) // 2)))
    r.add_argument("--duration", type=float, default=300, help="game seconds per case (default 300)")
    r.add_argument("--name", default="")
    r.add_argument("--out", default="")
    r.add_argument("--redo", action="store_true")
    r.add_argument("--retry-failed", action="store_true")
    r.add_argument("--timeout-scale", type=float, default=2.0,
                   help="wall timeout = max(duration/3, 60) x this + 180 s (headless 60 fps physics is ~3-5x realtime)")
    r.add_argument("--wall-minutes", type=float, default=0, help="total wall-clock budget; no new cases are started after it")
    r.add_argument("--endless", action="store_true", help="with --wall-minutes: keep cycling the matrix with new seeds (max seed + 1, ...)")
    r.add_argument("--fake", action="store_true", help="(self-test only) do not start Godot; synthesize contract-shaped soak.json")
    rp = sub.add_parser("report", help="rebuild summary.md / csv / report.html from a batch folder")
    rp.add_argument("dir")
    rr = sub.add_parser("rerun", help="rerun one case with its recorded command; output goes to <case>/rerun/")
    rr.add_argument("dir")
    rr.add_argument("case")
    rr.add_argument("--windowed", action="store_true", help="drop --headless and --fixed-fps to watch it in a window")
    sub.add_parser("list", help="list discovered scenes")
    a = ap.parse_args()
    try:
        return {"run": cmd_run, "report": cmd_report, "rerun": cmd_rerun, "list": cmd_list}[a.cmd](a)
    except KeyboardInterrupt:
        return 130


if __name__ == "__main__":
    sys.exit(main())
