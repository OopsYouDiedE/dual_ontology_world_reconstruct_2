"""Record Public Hall autoplay runs and encode them to small MP4s for review (e.g. by Gemini).

Each persona (tools/playtest/HallPersonas.gd) plays the 03:38 opening through real mouse / key
input while Godot's movie writer records 1280x720 @ 30 fps; ffmpeg then encodes H.264 (CRF 28)
+ AAC 64k with faststart. Next to each video: <persona>.timeline.md / .json (every intent, input,
story trigger, caption and check) and, once per batch, GEMINI_REVIEW.md (what to judge, how to
read the overlay) and index.md.

  python tools/playtest/record_hall.py                     # all five personas
  python tools/playtest/record_hall.py reader chaotic      # some
  python tools/playtest/record_hall.py --seed 7 --no-overlay --crf 30 --keep-avi

Output: .runtime/playtest/<yyyymmdd-hhmm>/
The movie writer runs the game in a window and captures the mouse while it plays.
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PERSONAS = ["reader", "rusher", "explorer", "chaotic", "idler"]
ZH = {"reader": "细读型", "rusher": "速通型", "explorer": "探索型", "chaotic": "莽撞型", "idler": "发呆型", "wanderer": "漫游型"}
CAP = {"reader": 420, "rusher": 150, "explorer": 480, "chaotic": 420, "idler": 480, "wanderer": 420}
## Extra user args for hall_autoplay.gd (hall_batch.py replay sets ["--vary"] for a varied case).
EXTRA_ARGS: list[str] = []


def godot() -> str:
    env = os.environ.get("GODOT")
    if env:
        return env
    exe = ROOT / ".runtime/godot/4.7.2/Godot_v4.7.2-stable_mono_win64_console.exe"
    if exe.exists():
        return str(exe)
    return shutil.which("godot") or "godot"


def ffmpeg() -> str:
    env = os.environ.get("FFMPEG")
    if env:
        return env
    found = shutil.which("ffmpeg")
    if found:
        return found
    guess = Path.home() / "Documents/ffmpeg/bin/ffmpeg.exe"
    return str(guess) if guess.exists() else "ffmpeg"


def record(persona: str, out: Path, seed: int, overlay: bool, size: str, fps: int, extra: list[str] | None = None,
           renderer: str = "gl_compatibility") -> tuple[Path, str]:
    extra = EXTRA_ARGS if extra is None else extra  # per-call args keep parallel recordings apart
    avi = out / f"{persona}-{seed}.avi" if extra else out / f"{persona}.avi"
    res_out = "res://" + out.relative_to(ROOT).as_posix() if out.is_relative_to(ROOT) else str(out)
    cmd = [godot(), "--path", str(ROOT), "--rendering-method", renderer, "--resolution", size, "--fixed-fps", str(fps),
           "--write-movie", str(avi), "-s", "res://tools/playtest/hall_autoplay.gd", "--",
           f"--persona={persona}", f"--seed={seed}", f"--out={res_out}", f"--max-seconds={CAP[persona]}"]
    if renderer == "gl_compatibility":
        cmd.append("--render-lite")
    if not overlay:
        cmd.append("--no-overlay")
    cmd += extra
    proc = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace",
                          timeout=CAP[persona] * 3 + 300)
    summary = next((l for l in proc.stdout.splitlines() if l.startswith("PLAYTEST_DONE")), "")
    errors = [l for l in (proc.stdout + proc.stderr).splitlines() if "SCRIPT ERROR" in l]
    if errors:
        summary += "  脚本错误：" + " / ".join(errors[:3])
    return avi, summary or f"exit {proc.returncode}"


def encode(avi: Path, mp4: Path, crf: int, preset: str = "veryfast") -> None:
    subprocess.run([ffmpeg(), "-v", "error", "-y", "-i", str(avi), "-c:v", "libx264", "-preset", preset, "-crf", str(crf),
                    "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "64k", "-movflags", "+faststart", str(mp4)], check=True)


REVIEW = """# 公共大厅开场 · 自动试玩录像评审说明（给 Gemini）

每段录像是一个"人格"用真实鼠标和键盘玩 03:38 开场：鼠标移动视角、WASD 走路、E / 数字键 / 滚轮交互、
Q 叫霍铎、T 看表、Tab 翻手册、V 切换交互样式。游戏状态没有被直接改动，所有台词都由同一份剧情脚本
按触发方式决定。请结合画面和同名的 `*.timeline.md` 判断触发方式是否正确。

## 右上角叠加面板怎么读

| 行 | 含义 |
|---|---|
| 自动试玩 · 人格 / 种子 / 游戏内时间 / 录像时间 | 谁在玩；游戏内时钟每 10 秒走 1 分钟 |
| 意图 | 这个人此刻想做什么（按真人习惯写的） |
| W A S D ⇧跑 / 按键 / 鼠标 | 此刻按住的移动键、刚按下的键（红底）、鼠标转动速度 |
| 凝视蓄力 | 正在蓄力的凝视目标和进度（满 0.90 s 才算"看到"） |
| 字幕 / 安静 | 字幕栏是否在播；上一句消失后安静了多久（被动台词需要 ≥2.5 s） |
| 剧情触发 | 最近的台词 id ← 触发方式（gaze 凝视 / interact 交互 / enter 进入区域 / tick 时间 / choice 对话选项 / after 接话 / event 事件），"被动"表示来自凝视、区域或时间；"(未上屏)"表示引擎放出了但没显示 |
| 检查 | ✓ 按预期触发；△ 软期望未触发（规则允许压下，例如别的台词正在播）；✗ 该触发而没触发，或不该触发而触发了 |

## 触发规则（判断依据）

| 规则 | 说明 |
|---|---|
| 被动触发不排队 | 凝视、进入区域、到点（tick / time）只在字幕栏空且安静 ≥2.5 s 时说话；忙时直接跳过，不进队列，之后条件仍满足可以再触发 |
| 进入区域会补播 | 走进中殿时若字幕忙，只要人还在中殿，安静后补播一次招呼 |
| 交互立即响应 | 按 E / 选霍铎的话 / 掐表 / 推门：清掉等待中的台词，第一句立刻顶掉屏幕上的字幕；同一动作的连续对话按顺序播，间隔 0.6 s |
| 凝视 | 视线中心 ±16° 内保持 0.9 s；字幕忙时不蓄力；同一时刻只有最靠近视线中心的目标蓄力；扫一眼不触发 |
| 字幕停留 | 按字数 2.2–5.5 s |
| 一句只播一次 | 标"可重复"的除外（看表、掐表、推门等） |

## 请逐段回答

1. 触发方式：每句台词（面板"剧情触发"）是否由画面上玩家实际做的事引起，触发方式标注是否对得上（例如标 gaze 时玩家确实在盯着那样东西、标 interact 时刚按了键）。列出对不上的，写录像时间。
2. 漏触发 / 误触发：玩家做了该有反应的事却没有台词，或没做却出了台词（尤其是扫一眼就触发、字幕播放中又冒出被动台词、交互后旧字幕没被顶掉）。
3. 节奏：台词是否堆积、互相遮挡、读不完就消失，或太长时间没反应让人以为没触发。
4. 人格是否像真人：视角运动、走路、停顿、阅读时长是否合理；有没有明显"机器人"的动作影响判断。
5. 检查项中的 ✗ / △ 是规则正确地压下了，还是剧情脚本 / 触发器的问题。

请用表格输出：录像时间 | 现象 | 判断（正确 / 有问题）| 理由 | 建议。最后给每个人格一句总评。
"""


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("personas", nargs="*", default=PERSONAS)
    ap.add_argument("--seed", type=int, default=3)
    ap.add_argument("--crf", type=int, default=28)
    ap.add_argument("--size", default="1280x720")
    ap.add_argument("--fps", type=int, default=30)
    ap.add_argument("--renderer", default="gl_compatibility", choices=["gl_compatibility", "forward_plus"])
    ap.add_argument("--preset", default="veryfast")
    ap.add_argument("--no-overlay", action="store_true")
    ap.add_argument("--keep-avi", action="store_true")
    ap.add_argument("--out", default="")
    ap.add_argument("--vary", action="store_true", help="seeded habit variant (as in hall_batch.py)")
    a = ap.parse_args()
    if a.vary:
        EXTRA_ARGS.append("--vary")
    bad = [p for p in a.personas if p not in ZH]
    if bad:
        print("unknown persona:", bad, "have", PERSONAS)
        return 2
    out = Path(a.out) if a.out else ROOT / ".runtime/playtest" / dt.datetime.now().strftime("%Y%m%d-%H%M")
    out.mkdir(parents=True, exist_ok=True)
    rows = []
    for persona in a.personas:
        print(f"[{persona}] recording…", flush=True)
        avi, summary = record(persona, out, a.seed, not a.no_overlay, a.size, a.fps, renderer=a.renderer)
        print(f"[{persona}] {summary}", flush=True)
        mp4 = avi.with_suffix(".mp4")
        if avi.exists():
            encode(avi, mp4, a.crf, preset=a.preset)
            if not a.keep_avi:
                avi.unlink()
        size_mb = mp4.stat().st_size / 1e6 if mp4.exists() else 0.0
        data = {}
        tl = out / f"{persona}.timeline.json"
        if tl.exists():
            data = json.loads(tl.read_text(encoding="utf-8"))
        checks = data.get("checks", [])
        rows.append((persona, size_mb, data.get("seconds", 0), sum(c["ok"] for c in checks),
                     sum((not c["ok"]) and c["soft"] for c in checks), sum((not c["ok"]) and not c["soft"] for c in checks),
                     data.get("end_phase", "?")))
        print(f"[{persona}] {mp4.name} {size_mb:.1f} MB", flush=True)
    (out / "GEMINI_REVIEW.md").write_text(REVIEW, encoding="utf-8")
    lines = ["# 自动试玩录像", "", f"种子 {a.seed} · {a.size} @ {a.fps} fps · H.264 CRF {a.crf} + AAC 64k", "",
             "| 人格 | 视频 | 时长 | 大小 | 检查 ✓ / △ / ✗ | 结束阶段 | 时间线 |", "|---|---|---|---|---|---|---|"]
    for p, mb, sec, ok, soft, badn, phase in rows:
        lines.append(f"| {ZH[p]} | [{p}.mp4]({p}.mp4) | {sec:.0f} s | {mb:.1f} MB | {ok} / {soft} / {badn} | {phase} | [{p}.timeline.md]({p}.timeline.md) |")
    lines += ["", "评审说明见 [GEMINI_REVIEW.md](GEMINI_REVIEW.md)。"]
    (out / "index.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("OUT", out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
