"""Headless batch playtest of the Public Hall opening: many seeded persona variants, physics only.

Each case runs tools/playtest/hall_autoplay.gd with --headless --fixed-fps 60 (nothing drawn,
physics and story unthrottled) and --play-intro (wake on the cot as a player does). The pilot
plays through real input events; --vary gives every seed its own reading speed, look speed,
hesitation and habits, and the wanderer persona picks every step at random. Each case writes a
JSON timeline (posts with triggers, checks, rule audit, feet / view track, nav grid); `report`
aggregates them into statistics and route maps.

  python tools/playtest/hall_batch.py run                              # 6 personas x seeds 1-8
  python tools/playtest/hall_batch.py run --seeds 1-40 --jobs 6 --name big
  python tools/playtest/hall_batch.py run wanderer --seeds 1-100
  python tools/playtest/hall_batch.py report .runtime/hall_batch/big
  python tools/playtest/hall_batch.py replay .runtime/hall_batch/big reader 17   # record that case to MP4
  python tools/playtest/hall_batch.py videos .runtime/hall_batch/big   # one representative MP4 per persona
  python tools/playtest/hall_batch.py play --name alice                # a real player plays; recorded for the report

`run` ends by recording one representative case per persona to videos/<persona>.mp4 (windowed,
real time; --no-videos skips it). `play` opens the game in a window for a real player; the pilot
only watches (keys, route, every story trigger, the rule audit, cognition) and saves the run to
.runtime/hall_players/<name>-<stamp>/. Every report includes those real-player runs as the
persona "真人" (human) next to the AI personas (--players DIR for another folder).

Output .runtime/hall_batch/<name>/: cases/<persona>-<seed>/ (timeline JSON, case.json, log),
report.html (the batch report: overview, trigger audit, story timing / order / flow,
pacing, character cognition, routes), summary.md, runs.csv, lines.csv, rules.csv, checks.csv, cognition.csv. `run` resumes: finished
cases are skipped (--redo to run them again).
"""
from __future__ import annotations

import argparse
import concurrent.futures as cf
import csv
import datetime as dt
import html
import json
import os
import statistics
import subprocess
import sys
import time
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PERSONAS = ["reader", "rusher", "explorer", "chaotic", "idler", "wanderer"]
ZH = {"reader": "细读型", "rusher": "速通型", "explorer": "探索型", "chaotic": "莽撞型", "idler": "发呆型", "wanderer": "漫游型", "human": "真人"}
PLAYERS = ROOT / ".runtime/hall_players"
CAP = {"reader": 420, "rusher": 150, "explorer": 480, "chaotic": 420, "idler": 480, "wanderer": 420}
COLOR = {"reader": "#2f6fdb", "rusher": "#d8452c", "explorer": "#2a9d62", "chaotic": "#c2408f", "idler": "#8a6d1f", "wanderer": "#6b5bd6"}
KIND_COLOR = {"gaze": "#2f6fdb", "interact": "#d8452c", "enter": "#2a9d62", "tick": "#8a6d1f", "choice": "#c2408f",
              "after": "#888888", "event": "#e08a00", "force": "#000000"}
RULE_ZH = {"gaze_hold": "凝视未盯满就触发", "quiet": "被动台词没等安静", "key": "交互台词前没有按键", "zone": "进入区域台词不在区域内",
           "once": "一次性台词重复播放", "shown": "放出但没上屏", "cut_in": "交互台词没有立刻顶上",
           "dropped": "（只统计）等待中的台词被下一次交互清掉"}
STUCK = {"被挡住": "被挡住", "走路超时": "走路超时", "找不到": "找不到路", "瞄不中": "瞄不中"}


def godot() -> str:
    env = os.environ.get("GODOT")
    exe = Path(env) if env else ROOT / ".runtime/godot/4.7.2/Godot_v4.7.2-stable_mono_win64_console.exe"
    # The _console.exe launcher spawns the engine as a child; run the engine itself so a timeout kills it.
    if exe.name.endswith("_console.exe"):
        engine = exe.with_name(exe.name.replace("_console.exe", ".exe"))
        if engine.exists():
            return str(engine)
    return str(exe)


def parse_seeds(spec: str) -> list[int]:
    out: list[int] = []
    for part in spec.split(","):
        part = part.strip()
        if "-" in part:
            a, b = part.split("-")
            out += list(range(int(a), int(b) + 1))
        elif part:
            out.append(int(part))
    return out


def case_dir(out: Path, persona: str, seed: int) -> Path:
    return out / "cases" / f"{persona}-{seed:04d}"


def run_case(out: Path, persona: str, seed: int, vary: bool, slot: int, scale: float) -> dict:
    d = case_dir(out, persona, seed)
    d.mkdir(parents=True, exist_ok=True)
    cap = CAP[persona]
    cmd = [godot(), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT), "--fixed-fps", "60", "-s", "res://tools/playtest/hall_autoplay.gd", "--",
           f"--persona={persona}", f"--seed={seed}", f"--out={d}", f"--max-seconds={cap}", "--no-md", "--play-intro", "--no-overlay", "--logic-lite"]
    if vary:
        cmd.append("--vary")
    env = os.environ.copy()
    home = out / "slots" / f"slot{slot}"
    (home / "Roaming").mkdir(parents=True, exist_ok=True)
    (home / "Local").mkdir(parents=True, exist_ok=True)
    env["APPDATA"] = str(home / "Roaming")
    env["LOCALAPPDATA"] = str(home / "Local")
    t0 = time.time()
    status, code, text = "ok", 0, ""
    try:
        proc = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace",
                              env=env, timeout=cap * scale + 120)
        code, text = proc.returncode, proc.stdout + proc.stderr
    except subprocess.TimeoutExpired as e:
        status, code = "timeout", -1
        text = (e.stdout or b"").decode("utf-8", "replace") if isinstance(e.stdout, bytes) else (e.stdout or "")
    errors = [l for l in text.splitlines() if "SCRIPT ERROR" in l or "Parse Error" in l]
    tl = d / f"{persona}.timeline.json"
    if status == "ok" and not tl.exists():
        status = "no_report"
    if errors and status == "ok":
        status = "script_error"
    (d / "run.log").write_text("\n".join(l for l in text.splitlines() if l.strip())[-20000:], encoding="utf-8")
    info = {"persona": persona, "seed": seed, "vary": vary, "status": status, "exit": code, "wall_s": round(time.time() - t0, 1),
            "errors": errors[:5], "cmd": cmd}
    (d / "case.json").write_text(json.dumps(info, ensure_ascii=False, indent=1), encoding="utf-8")
    return info


def cmd_run(a) -> int:
    personas = a.personas or PERSONAS
    bad = [p for p in personas if p not in PERSONAS]
    if bad:
        print("unknown persona:", bad, "have", PERSONAS)
        return 2
    out = Path(a.out) if a.out else ROOT / ".runtime/hall_batch" / (a.name or dt.datetime.now().strftime("%Y%m%d-%H%M"))
    out.mkdir(parents=True, exist_ok=True)
    seeds = parse_seeds(a.seeds)
    todo = []
    for seed in seeds:
        for p in personas:
            done = case_dir(out, p, seed) / "case.json"
            if done.exists() and not a.redo:
                st = json.loads(done.read_text(encoding="utf-8")).get("status")
                if st == "ok" or not a.retry_failed:
                    continue
            todo.append((p, seed))
    manifest = {"personas": personas, "seeds": seeds, "vary": not a.no_vary, "jobs": a.jobs, "godot": godot(),
                "started": dt.datetime.now().isoformat(timespec="seconds"), "git": git_head(), "dirty": git_dirty()}
    (out / "batch.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"{len(todo)} cases to run ({len(seeds)} seeds x {len(personas)} personas, {a.jobs} jobs) -> {out}", flush=True)
    t0 = time.time()
    free = list(range(a.jobs))
    n = 0
    with cf.ThreadPoolExecutor(max_workers=a.jobs) as ex:
        futs = {}
        pending = list(todo)
        while pending or futs:
            while pending and free:
                p, s = pending.pop(0)
                slot = free.pop(0)
                futs[ex.submit(run_case, out, p, s, not a.no_vary, slot, a.timeout_scale)] = slot
            done, _ = cf.wait(futs, return_when=cf.FIRST_COMPLETED)
            for f in done:
                free.append(futs.pop(f))
                info = f.result()
                n += 1
                print(f"[{n}/{len(todo)}] {info['persona']}-{info['seed']}: {info['status']} {info['wall_s']} s"
                      + (f"  {info['errors'][0]}" if info["errors"] else ""), flush=True)
    print(f"batch wall {time.time() - t0:.0f} s", flush=True)
    cmd_report(argparse.Namespace(dir=str(out)))
    if not getattr(a, "with_videos", False) or getattr(a, "no_videos", False):
        return 0
    return cmd_videos(argparse.Namespace(dir=str(out), personas=personas, redo=False, jobs=2, renderer=getattr(a, "renderer", "gl_compatibility")))


def git_dirty() -> list[str]:
    """Tracked files with uncommitted edits when the batch started (results depend on them too)."""
    try:
        out = subprocess.run(["git", "status", "--short", "--untracked-files=no"], cwd=ROOT, capture_output=True, text=True).stdout
        return [l[3:] for l in out.splitlines() if l.strip()]
    except OSError:
        return []


def git_head() -> str:
    try:
        return subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    except OSError:
        return ""


# ── report ───────────────────────────────────────────────────────────────────

def load_cases(out: Path) -> list[dict]:
    cases = []
    for d in sorted((out / "cases").glob("*-*")):
        info_p = d / "case.json"
        if not info_p.exists():
            continue
        info = json.loads(info_p.read_text(encoding="utf-8"))
        tl = d / f"{info['persona']}.timeline.json"
        info["data"] = json.loads(tl.read_text(encoding="utf-8")) if tl.exists() else None
        info["dir"] = d
        cases.append(info)
    return cases


def load_players(folder: Path) -> list[dict]:
    """Real-player runs saved by `play` (persona "human", seed = the run's folder name)."""
    cases = []
    for d in sorted(folder.glob("*")) if folder.exists() else []:
        tl = d / "human.timeline.json"
        if not tl.exists():
            continue
        info = json.loads((d / "case.json").read_text(encoding="utf-8")) if (d / "case.json").exists() else {}
        data = json.loads(tl.read_text(encoding="utf-8"))
        info.update({"persona": "human", "seed": d.name, "status": info.get("status", "ok"), "wall_s": data.get("seconds", 0),
                     "data": data, "dir": d})
        cases.append(info)
    return cases


def pct(n: int, d: int) -> str:
    return f"{100.0 * n / d:.0f}%" if d else "—"


def med(xs: list[float]) -> str:
    return f"{statistics.median(xs):.1f}" if xs else "—"


def mmss(sec: float) -> str:
    return f"{int(sec) // 60:02d}:{sec % 60:04.1f}"


def cmd_report(a) -> int:
    out = Path(a.dir)
    cases = load_cases(out)
    if not cases:
        print("no cases in", out)
        return 1
    players = None if getattr(a, "no_players", False) else Path(getattr(a, "players", "") or PLAYERS)
    if players:
        cases += load_players(players)
    import story_log  # plain Chinese story order next to every timeline
    for tl in [c["dir"] / f"{c['persona']}.timeline.json" for c in cases if c.get("data")] + list((out / "videos").glob("*.timeline.json")):
        if tl.exists():
            story_log.write(tl)
    personas = [p for p in PERSONAS + ["human"] if any(c["persona"] == p for c in cases)]
    by_p = defaultdict(list)
    for c in cases:
        by_p[c["persona"]].append(c)

    # ── per-run rows
    runs = []
    for c in cases:
        d = c["data"] or {}
        checks = d.get("checks", [])
        rules = [r for r in d.get("rules", []) if not r["ok"]]
        entries = d.get("entries", [])
        stuck = Counter()
        for e in entries:
            if e.get("kind") == "state":
                for k, zh in STUCK.items():
                    if str(e.get("text", "")).startswith(k):
                        stuck[zh] += 1
        runs.append({"persona": c["persona"], "seed": c["seed"], "status": c["status"], "wall_s": c["wall_s"],
                     "game_s": d.get("seconds", 0), "end_phase": d.get("end_phase", ""), "left_hall": d.get("end_phase") == "first_expedition",
                     "finished": d.get("finished", False), "ok": sum(x["ok"] for x in checks),
                     "soft": sum((not x["ok"]) and x["soft"] for x in checks), "bad": sum((not x["ok"]) and not x["soft"] for x in checks),
                     "rules_bad": len(rules), "lines": len(d.get("fired", [])), **{k: stuck[k] for k in STUCK.values()},
                     "params": json.dumps({k: v for k, v in d.get("params", {}).items() if k != "zh"}, ensure_ascii=False)})
    write_csv(out / "runs.csv", runs)

    # ── lines
    line_rows = []
    fired_by = defaultdict(lambda: defaultdict(int))     # id -> persona -> runs fired
    first_t = defaultdict(list)
    kinds = defaultdict(Counter)
    unshown = Counter()
    texts = {}
    script_ids = set()
    for c in cases:
        d = c["data"]
        if not d:
            continue
        seen_here = set()
        for row in d.get("posts", []):
            i = row["id"]
            texts[i] = row.get("text", "")
            kinds[i][str(row.get("trigger", "")).split(" ")[0]] += 1
            if not row.get("shown"):
                unshown[i] += 1
            if i not in seen_here:
                seen_here.add(i)
                fired_by[i][c["persona"]] += 1
                first_t[i].append(float(row["t"]))
        for i in d.get("fired", []):
            script_ids.add(i)
            if i not in seen_here:   # silent cues (no line)
                seen_here.add(i)
                fired_by[i][c["persona"]] += 1
        for u in d.get("unplayed", []):
            script_ids.add(u["id"])
    ok_runs = {p: sum(1 for c in by_p[p] if c["data"]) for p in personas}
    for i in sorted(script_ids | set(fired_by), key=lambda k: -sum(fired_by[k].values())):
        r = {"id": i, "text": texts.get(i, "（静默 / 未播）")[:60], "total_runs": sum(fired_by[i].values()),
             "trigger_kinds": " ".join(f"{k}×{n}" for k, n in kinds[i].most_common()), "median_first_s": med(first_t[i]),
             "unshown": unshown[i]}
        for p in personas:
            r[ZH[p]] = pct(fired_by[i][p], ok_runs[p])
        line_rows.append(r)
    write_csv(out / "lines.csv", line_rows)

    # ── rules
    rule_rows = []
    for c in cases:
        for r in (c["data"] or {}).get("rules", []):
            if not r["ok"]:
                rule_rows.append({"persona": c["persona"], "seed": c["seed"], "t": r["t"], "rule": r["rule"], "rule_zh": RULE_ZH.get(r["rule"], r["rule"]),
                                  "id": r["id"], "trigger": r["trigger"], "detail": r["detail"]})
    write_csv(out / "rules.csv", rule_rows)
    rule_total = Counter()
    for c in cases:
        for r in (c["data"] or {}).get("rules", []):
            rule_total[r["rule"]] += 1

    # ── checks
    check_rows = defaultdict(lambda: {"ok": 0, "soft": 0, "bad": 0})
    for c in cases:
        for x in (c["data"] or {}).get("checks", []):
            key = (c["persona"], x.get("label") or "/".join(x["ids"]), "/".join(x["ids"]))
            check_rows[key]["ok" if x["ok"] else ("soft" if x["soft"] else "bad")] += 1
    checks_csv = [{"persona": k[0], "label": k[1], "ids": k[2], **v, "pass_rate": pct(v["ok"], sum(v.values()))} for k, v in check_rows.items()]
    write_csv(out / "checks.csv", checks_csv)

    # ── aiming: which target would not come into focus, and what held the focus instead
    aim = defaultdict(lambda: {"retry": 0, "fail": 0, "thieves": Counter()})
    for c in cases:
        last_target = ""
        for e in (c["data"] or {}).get("entries", []):
            if e.get("kind") == "intent":
                last_target = ""
            if "aim_retry" in e:
                key = str(e.get("text", ""))
                aim_key = last_target or "?"
                aim[aim_key]["retry"] += 1
            if "aim_fail" in e:
                aim[e["aim_fail"]]["fail"] += 1
                for th in e.get("thieves", []):
                    aim[e["aim_fail"]]["thieves"][th] += 1
    aim = {k: v for k, v in aim.items() if k != "?"}
    dropped = Counter(r["id"] for c in cases for r in (c["data"] or {}).get("rules", []) if r["rule"] == "dropped")

    write_summary(out, cases, personas, runs, line_rows, rule_rows, rule_total, checks_csv, ok_runs, aim, dropped)
    sys.path.insert(0, str(Path(__file__).parent))
    import hall_report
    rel = out.relative_to(ROOT).as_posix() if out.is_relative_to(ROOT) else str(out)
    html_path = hall_report.build(out, cases, rel)
    print("REPORT", html_path)
    return 0


def write_csv(path: Path, rows: list[dict]) -> None:
    if not rows:
        path.write_text("", encoding="utf-8")
        return
    keys = list(rows[0].keys())
    with path.open("w", newline="", encoding="utf-8-sig") as f:
        w = csv.DictWriter(f, fieldnames=keys)
        w.writeheader()
        w.writerows(rows)


def write_summary(out, cases, personas, runs, line_rows, rule_rows, rule_total, checks_csv, ok_runs, aim, dropped) -> None:
    man = json.loads((out / "batch.json").read_text(encoding="utf-8")) if (out / "batch.json").exists() else {}
    L = [f"# 公共大厅开场 · 无头批量试玩统计", "",
         f"{len(cases)} 局 · 人格 {len(personas)} 种 · 种子 {len(man.get('seeds', []))} 个 · "
         f"{'每个种子一个习惯变种' if man.get('vary', True) else '人格参数不变'} · 提交 {man.get('git', '?')} · 只算物理不渲染（--headless --fixed-fps 60）", "",
         "## 1. 总览", "",
         "| 人格 | 局数 | 出门率 | 异常 | 游戏时长中位 (s) | 每局墙钟中位 (s) | 检查 ✓ / △ / ✗ | 规则违例 | 被挡住 | 走路超时 | 找不到路 | 瞄不中 |",
         "|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for p in personas:
        rs = [r for r in runs if r["persona"] == p]
        bad_status = sum(r["status"] != "ok" for r in rs)
        L.append(f"| {ZH[p]} `{p}` | {len(rs)} | {pct(sum(r['left_hall'] for r in rs), len(rs))} | {bad_status} | "
                 f"{med([r['game_s'] for r in rs if r['game_s']])} | {med([r['wall_s'] for r in rs])} | "
                 f"{sum(r['ok'] for r in rs)} / {sum(r['soft'] for r in rs)} / {sum(r['bad'] for r in rs)} | {sum(r['rules_bad'] for r in rs)} | "
                 f"{sum(r['被挡住'] for r in rs)} | {sum(r['走路超时'] for r in rs)} | {sum(r['找不到路'] for r in rs)} | {sum(r['瞄不中'] for r in rs)} |")
    total_game = sum(r["game_s"] or 0 for r in runs)
    L += ["", f"合计游戏时间 {total_game / 60:.1f} 分钟。异常 = 超时 / 脚本错误 / 没写出报告（见 `cases/*/run.log`）。", ""]

    L += ["## 2. 触发规则核对（驾驶员独立核对每一句台词）", "",
          "| 规则 | 说明 | 核对次数 | 违例 |", "|---|---|---|---|"]
    bad_by_rule = Counter(r["rule"] for r in rule_rows)
    for k, zh in RULE_ZH.items():
        L.append(f"| `{k}` | {zh} | {rule_total.get(k, 0)} | {'—' if k == 'dropped' else bad_by_rule.get(k, 0)} |")
    if dropped:
        L += ["", "被下一次交互清掉的台词（规则允许，但可能让玩家错过回话）：" + "、".join(f"{i}×{n}" for i, n in dropped.most_common())]
    if rule_rows:
        L += ["", "### 违例明细（前 40 条；全部见 rules.csv）", "", "| 人格 | 种子 | 时间 | 规则 | 台词 ← 触发 | 细节 |", "|---|---|---|---|---|---|"]
        for r in rule_rows[:40]:
            L.append(f"| {ZH[r['persona']]} | {r['seed']} | {mmss(float(r['t']))} | {r['rule_zh']} | {r['id']} ← {r['trigger']} | {r['detail']} |")
        groups = Counter((r["rule_zh"], r["id"]) for r in rule_rows)
        L += ["", "### 违例按台词归并", "", "| 规则 | 台词 | 次数 |", "|---|---|---|"]
        for (rz, i), n in groups.most_common(25):
            L.append(f"| {rz} | {i} | {n} |")
    L.append("")

    L += ["## 3. 期望检查（各人格流程里写死的期望）", "", "只列出现过 ✗ 或 △ 的项；全部见 checks.csv。", "",
          "| 人格 | 检查 | ✓ | △ | ✗ | 通过率 |", "|---|---|---|---|---|---|"]
    for r in sorted(checks_csv, key=lambda r: (-r["bad"], -r["soft"])):
        if r["bad"] or r["soft"]:
            L.append(f"| {ZH[r['persona']]} | {r['label']} | {r['ok']} | {r['soft']} | {r['bad']} | {r['pass_rate']} |")
    L.append("")

    if aim:
        L += ["### 瞄准失败（驾驶员绕位重试 3 次后仍没选中）", "", "| 目标 | 失败次数 | 当时占着焦点的 |", "|---|---|---|"]
        for k, v in sorted(aim.items(), key=lambda kv: -kv[1]["fail"]):
            if v["fail"]:
                L.append(f"| {k} | {v['fail']} | {'、'.join(f'{t}×{n}' for t, n in v['thieves'].most_common()) or '—'} |")
        L.append("")

    L += ["## 4. 台词覆盖", "", "每格 = 该人格的局里至少播过一次的比例。触发方式统计全部人格。", "",
          "| 台词 | 内容 | " + " | ".join(ZH[p] for p in personas) + " | 触发方式 | 首次中位 (s) | 未上屏 |",
          "|---|---|" + "---|" * len(personas) + "---|---|---|"]
    for r in line_rows:
        L.append(f"| {r['id']} | {r['text'].replace('|', '/')} | " + " | ".join(r[ZH[p]] for p in personas)
                 + f" | {r['trigger_kinds']} | {r['median_first_s']} | {r['unshown']} |")
    never = [r["id"] for r in line_rows if r["total_runs"] == 0]
    L += ["", f"**整批一次都没播的台词（{len(never)}）**：" + ("、".join(never) if never else "无"), ""]

    L += ["## 5. 图表", "", "完整的可视化报告（时间线、顺序、流向、节奏、人物认知、路线）见 [report.html](report.html)。", "",
          "## 6. 复现某一局", "", "```powershell", f"python tools/playtest/hall_batch.py replay {out.relative_to(ROOT).as_posix() if out.is_relative_to(ROOT) else out} <人格> <种子>",
          "```", "", "会用同一人格、种子和变种参数开窗口录成 MP4（与 record_hall.py 同一套录像管线）。", ""]
    (out / "summary.md").write_text("\n".join(L), encoding="utf-8")


def cmd_replay(a) -> int:
    out = Path(a.dir)
    info = json.loads((case_dir(out, a.persona, a.seed) / "case.json").read_text(encoding="utf-8"))
    mp4dir = out / "replays"
    mp4dir.mkdir(exist_ok=True)
    sys.path.insert(0, str(Path(__file__).parent))
    import record_hall  # same recording + encoding path as the review videos
    record_hall.CAP.setdefault(a.persona, CAP[a.persona])
    record_hall.EXTRA_ARGS = ["--vary"] if info.get("vary") else []
    avi, summary = record_hall.record(a.persona, mp4dir, a.seed, True, "1280x720", 30)
    print(summary)
    mp4 = avi.with_suffix(".mp4")
    if avi.exists():
        record_hall.encode(avi, mp4, 28)
        avi.unlink()
        print("MP4", mp4)
    return 0


# ── videos: one representative case per persona ──────────────────────────────

def pick_representative(cs: list[dict]) -> tuple[dict, str] | None:
    """The case closest to its persona's typical run: finished normally, left the hall if most
    runs did, fewest failed checks, then game length nearest the persona's median."""
    ok = [c for c in cs if c.get("data") and c["status"] == "ok"]
    if not ok:
        return None
    exits = [c for c in ok if c["data"].get("end_phase") == "first_expedition"]
    stay = [c for c in ok if c not in exits]
    pool = exits if len(exits) * 2 >= len(ok) else stay

    def bad(c):
        return sum((not x["ok"]) and not x["soft"] for x in c["data"].get("checks", []))

    fewest = min(bad(c) for c in pool)
    pool = [c for c in pool if bad(c) == fewest]
    m = statistics.median(float(c["data"]["seconds"]) for c in pool)
    best = min(pool, key=lambda c: (abs(float(c["data"]["seconds"]) - m), c["seed"]))
    why = (f"{len(ok)} 局里{'出了门' if best in exits else '没出门'}、检查 ✗ 最少（{fewest}）的 {len(pool)} 局中，"
           f"游戏时长 {float(best['data']['seconds']):.0f} s 最接近中位 {m:.0f} s")
    return best, why


def cmd_videos(a) -> int:
    out = Path(a.dir)
    cases = load_cases(out)
    by_p = defaultdict(list)
    for c in cases:
        by_p[c["persona"]].append(c)
    vdir = out / "videos"
    vdir.mkdir(exist_ok=True)
    meta_p = vdir / "videos.json"
    meta = json.loads(meta_p.read_text(encoding="utf-8")) if meta_p.exists() else {}
    sys.path.insert(0, str(Path(__file__).parent))
    import record_hall
    import threading
    lock = threading.Lock()

    def one(p: str) -> None:
        pick = pick_representative(by_p[p])
        if not pick:
            return
        c, why = pick
        mp4 = vdir / f"{p}.mp4"
        if mp4.exists() and not a.redo and meta.get(p, {}).get("seed") == c["seed"]:
            print(f"[{p}] {mp4.name} already recorded (seed {c['seed']})", flush=True)
            return
        print(f"[{p}] recording seed {c['seed']}: {why}", flush=True)
        tmp = vdir / f"_{p}"
        tmp.mkdir(exist_ok=True)
        with lock:
            record_hall.CAP.setdefault(p, CAP[p])
        t0 = time.time()
        avi, summary = record_hall.record(p, tmp, c["seed"], True, "1280x720", 30, ["--vary"] if c.get("vary") else [],
                                          renderer=getattr(a, "renderer", "gl_compatibility"))
        if not avi.exists():
            print(f"[{p}] failed: {summary}", flush=True)
            return
        record_hall.encode(avi, mp4, 28)
        avi.unlink()
        for f in tmp.glob(f"{p}.timeline.*"):
            f.replace(vdir / f.name)
        try:
            tmp.rmdir()
        except OSError:
            pass
        tl = vdir / f"{p}.timeline.json"
        rec = json.loads(tl.read_text(encoding="utf-8")) if tl.exists() else {}
        batch_d = c["data"]
        with lock:
            meta[p] = {"seed": c["seed"], "why": why, "mp4": mp4.name, "mb": round(mp4.stat().st_size / 1e6, 1),
                       "wall_s": round(time.time() - t0), "summary": summary,
                       "seconds": rec.get("seconds"), "batch_seconds": batch_d.get("seconds"),
                       "same_lines": sorted(set(rec.get("fired", []))) == sorted(set(batch_d.get("fired", [])))}
            meta_p.write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
        print(f"[{p}] {mp4.name} {meta[p]['mb']} MB · {summary}", flush=True)

    todo = [p for p in (a.personas or PERSONAS) if by_p.get(p)]
    # Each recording is its own windowed Godot (it never takes the desktop mouse or focus), so
    # they run side by side: wall time is the longest persona, not the sum.
    default_jobs = min(2, len(todo) or 1)
    with cf.ThreadPoolExecutor(max_workers=max(1, int(getattr(a, "jobs", 0) or default_jobs))) as pool:
        list(pool.map(one, todo))
    cmd_report(argparse.Namespace(dir=str(out)))
    return 0


# ── play: a real player ──────────────────────────────────────────────────────

def cmd_play(a) -> int:
    name = (a.name or os.environ.get("USERNAME") or "player").strip().replace(" ", "_")
    folder = Path(a.players) if a.players else PLAYERS
    d = folder / f"{name}-{dt.datetime.now().strftime('%Y%m%d-%H%M')}"
    d.mkdir(parents=True, exist_ok=True)
    exe = godot() if a.console else godot().replace("_console.exe", ".exe")
    cmd = [exe, "--path", str(ROOT), "-s", "res://tools/playtest/hall_autoplay.gd", "--", "--human", f"--player={name}",
           f"--out={d}", f"--max-seconds={a.max_seconds}"]
    if a.skip_intro:
        cmd.append("--skip-intro")
    avi = d / "human.avi"
    if a.video:
        # Same capture as the review videos: Movie Maker at 30 fps (the game steps one frame per
        # captured frame, so it stays playable as long as it renders >= 30 fps), then H.264.
        cmd[1:1] = ["--resolution", "1280x720", "--fixed-fps", "30", "--write-movie", str(avi)]
    print(f"试玩记录 -> {d}", flush=True)
    print("游戏窗口打开后正常游玩；推开北门 4 秒后自动结束，中途关窗也会保存。", flush=True)
    t0 = time.time()
    proc = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
    text = proc.stdout + proc.stderr
    (d / "run.log").write_text("\n".join(l for l in text.splitlines() if l.strip())[-20000:], encoding="utf-8")
    tl = d / "human.timeline.json"
    info = {"persona": "human", "player": name, "status": "ok" if tl.exists() else "no_report", "exit": proc.returncode,
            "wall_s": round(time.time() - t0, 1), "git": git_head(), "dirty": git_dirty(),
            "started": dt.datetime.fromtimestamp(t0).isoformat(timespec="seconds"), "cmd": cmd}
    (d / "case.json").write_text(json.dumps(info, ensure_ascii=False, indent=1), encoding="utf-8")
    print(next((l for l in text.splitlines() if l.startswith("PLAYTEST_DONE")), f"exit {proc.returncode}"))
    if tl.exists():
        import story_log
        print("剧情：", story_log.write(tl))
    print("记录：", d / "human.timeline.md")
    if a.video and avi.exists():
        import record_hall  # same encoder as the review videos
        mp4 = d / "human.mp4"
        record_hall.encode(avi, mp4, 28)
        avi.unlink()
        print("录像：", mp4)
    report = a.report
    if report == "latest":
        done = sorted((p for p in (ROOT / ".runtime/hall_batch").glob("*/report.html")), key=lambda p: p.stat().st_mtime)
        report = str(done[-1].parent) if done else ""
    if report and report != "none":
        rc = cmd_report(argparse.Namespace(dir=report, players=str(folder)))
        print("报告：", Path(report) / "report.html")
        return rc
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("run")
    r.add_argument("personas", nargs="*")
    r.add_argument("--seeds", default="1-8", help="e.g. 1-40 or 3,7,9-12")
    r.add_argument("--jobs", type=int, default=max(1, min(6, (os.cpu_count() or 2) // 2)))
    r.add_argument("--name", default="")
    r.add_argument("--out", default="")
    r.add_argument("--no-vary", action="store_true", help="keep the persona parameters fixed")
    r.add_argument("--redo", action="store_true")
    r.add_argument("--retry-failed", action="store_true")
    r.add_argument("--timeout-scale", type=float, default=1.5, help="wall timeout per case = game cap x this + 120 s")
    r.add_argument("--with-videos", action="store_true", help="also record representative MP4s (compatibility mode)")
    r.add_argument("--no-videos", action="store_true", help="(default) skip representative MP4s")
    r.add_argument("--renderer", default="gl_compatibility", choices=["gl_compatibility", "forward_plus"])
    rp = sub.add_parser("report")
    rp.add_argument("dir")
    rp.add_argument("--players", default="", help="real-player runs folder (default .runtime/hall_players)")
    rp.add_argument("--no-players", action="store_true")
    rv = sub.add_parser("videos")
    rv.add_argument("dir")
    rv.add_argument("personas", nargs="*")
    rv.add_argument("--redo", action="store_true")
    rv.add_argument("--jobs", type=int, default=2, help="recordings at once (default: 2)")
    rv.add_argument("--renderer", default="gl_compatibility", choices=["gl_compatibility", "forward_plus"])
    pl = sub.add_parser("play")
    pl.add_argument("--name", default="", help="player name (folder prefix)")
    pl.add_argument("--players", default="")
    pl.add_argument("--max-seconds", type=int, default=1800)
    pl.add_argument("--skip-intro", action="store_true")
    pl.add_argument("--console", action="store_true", help="use the console Godot build")
    pl.add_argument("--no-video", dest="video", action="store_false", help="skip recording human.mp4 (Movie Maker, 30 fps)")
    pl.add_argument("--report", default="latest", help="batch folder whose report gets rebuilt with the new run (default: the newest report; 'none' skips)")
    rr = sub.add_parser("replay")
    rr.add_argument("dir")
    rr.add_argument("persona")
    rr.add_argument("seed", type=int)
    ex = sub.add_parser("explore", help="Track A zero-render combinatorial narrative exploration")
    ex.add_argument("--scene", default="public_hall")
    ex.add_argument("--max-states", type=int, default=2500)
    ex.add_argument("--out", default="")
    a = ap.parse_args()
    if a.cmd == "explore":
        cmd = [godot(), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT),
               "-s", "res://tools/playtest/story_explorer.gd", "--",
               f"--scene={a.scene}", f"--max-states={a.max_states}"]
        if a.out:
            cmd.append(f"--out={a.out}")
        return subprocess.run(cmd, cwd=ROOT).returncode
    return {"run": cmd_run, "report": cmd_report, "replay": cmd_replay, "videos": cmd_videos, "play": cmd_play}[a.cmd](a)


if __name__ == "__main__":
    sys.exit(main())
