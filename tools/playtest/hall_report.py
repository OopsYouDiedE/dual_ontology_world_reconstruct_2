"""One self-contained HTML report for a hall_batch.py batch (called by `hall_batch.py report`).

Sections: overview, trigger-rule audit, scripted checks, story timing (per-run swimlanes, when
each line first plays), story order (pairwise order matrix, flow of consecutive lines), pacing
(gaps between captions), character cognition (what each character knows / holds / feels and how
it changed, what caused it, Hale's trust over time, the order knowledge is gained), routes, aim
failures, unplayed lines, replay commands. Plain SVG + a few lines of JS (hover tooltips,
persona filter, seconds / clock toggle); no external files.
"""
from __future__ import annotations

import html
import json
import statistics
from collections import Counter, defaultdict
from pathlib import Path

PERSONAS = ["reader", "rusher", "explorer", "chaotic", "idler", "wanderer", "human"]
AI = PERSONAS[:-1]
ZH = {"reader": "细读型", "rusher": "速通型", "explorer": "探索型", "chaotic": "莽撞型", "idler": "发呆型", "wanderer": "漫游型", "human": "真人"}
# Categorical slots 1-7 of the reference palette, in fixed order (identity always also by label);
# slot 7 (violet) is the real players.
PCOL = {"reader": "#2a78d6", "rusher": "#eb6834", "explorer": "#1baf7a", "chaotic": "#eda100", "idler": "#e87ba4", "wanderer": "#008300",
        "human": "#6250d6"}
KINDS = ["gaze", "interact", "enter", "tick", "choice", "after", "event", "force"]
KZH = {"gaze": "凝视", "interact": "交互", "enter": "进入区域", "tick": "时间", "choice": "对话选项", "after": "接话", "event": "事件", "force": "强制"}
KCOL = {"gaze": "#2a78d6", "interact": "#eb6834", "enter": "#1baf7a", "tick": "#eda100", "choice": "#e87ba4", "after": "#008300", "event": "#6250d6", "force": "#e34948"}
RULE_ZH = {"gaze_hold": "凝视未盯满就触发", "quiet": "被动台词没等安静", "key": "交互台词前没有按键", "zone": "进入区域台词不在区域内",
           "once": "一次性台词重复播放", "shown": "放出但没上屏", "cut_in": "交互台词没有立刻顶上", "dropped": "（只统计）等待中的台词被下一次交互清掉"}
MILESTONES = ["player.amnesia", "player.not_kidnapped", "rules.read", "watch.held", "lamp.held", "player.left_wing", "hale.met",
              "player.woozy", "player.knows_gravity", "pendulum.timed", "log.read", "north_gate.seen"]
INK, INK2, MUTED, GRID, AXIS, SURF = "#0b0b0b", "#52514e", "#898781", "#e1e0d9", "#c3c2b7", "#fcfcfb"
E = html.escape


def kind_of(trigger: str) -> str:
    k = str(trigger).split(" ")[0]
    return k if k in KZH else "force"


def med(xs):
    return statistics.median(xs) if xs else None


def q(xs, p):
    if not xs:
        return None
    s = sorted(xs)
    i = (len(s) - 1) * p
    lo, hi = int(i), min(int(i) + 1, len(s) - 1)
    return s[lo] + (s[hi] - s[lo]) * (i - lo)


def hhmm(minutes: float) -> str:
    m = int(round(minutes * 60)) // 60
    return f"{m // 60:02d}:{m % 60:02d}"


def mmss(sec: float) -> str:
    return f"{int(sec) // 60:02d}:{sec % 60:04.1f}"


def pct(n, d) -> str:
    return f"{100.0 * n / d:.0f}%" if d else "—"


def shape(kind: str, x: float, y: float, r: float, fill: str, hollow: bool, tip: str, cls: str) -> str:
    st = f'fill="{SURF if hollow else fill}" stroke="{fill}" stroke-width="{1.4 if hollow else 0.8}"'
    t = f' data-tip="{E(tip)}" class="{cls}"'
    if kind in ("interact", "event", "force"):
        return f'<rect x="{x - r:.1f}" y="{y - r:.1f}" width="{2 * r:.1f}" height="{2 * r:.1f}" rx="1" {st}{t}/>'
    if kind == "enter":
        return f'<path d="M{x:.1f},{y - r - 0.6:.1f}L{x + r + 0.6:.1f},{y + r:.1f}L{x - r - 0.6:.1f},{y + r:.1f}Z" {st}{t}/>'
    if kind == "tick":
        return f'<path d="M{x:.1f},{y - r - 0.8:.1f}L{x + r + 0.8:.1f},{y:.1f}L{x:.1f},{y + r + 0.8:.1f}L{x - r - 0.8:.1f},{y:.1f}Z" {st}{t}/>'
    if kind in ("choice", "after"):
        return f'<path d="M{x - r:.1f},{y - r:.1f}L{x + r:.1f},{y + r:.1f}M{x + r:.1f},{y - r:.1f}L{x - r:.1f},{y + r:.1f}" stroke="{fill}" stroke-width="2"{t}/>' if kind == "after" else \
            f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{SURF}" stroke="{fill}" stroke-width="2.2"{t}/>'
    return f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" {st}{t}/>'


def legend_kinds() -> str:
    items = []
    for k in KINDS[:7]:
        items.append(f'<span><svg width="14" height="14">{shape(k, 7, 7, 4, KCOL[k], False, "", "")}</svg>{KZH[k]} <code>{k}</code></span>')
    items.append(f'<span><svg width="14" height="14"><circle cx="7" cy="7" r="4" fill="{SURF}" stroke="{INK2}" stroke-width="1.4"/></svg>空心 = 放出但没上屏</span>')
    return '<div class="legend">' + "".join(items) + "</div>"


def legend_personas(personas) -> str:
    return '<div class="legend">' + "".join(
        f'<span><i class="sw" style="background:{PCOL[p]}"></i>{ZH[p]}</span>' for p in personas) + "</div>"


def axis_x(x0, x1, y, lo, hi, step, fmt, h_grid=0) -> str:
    out = [f'<line x1="{x0}" y1="{y}" x2="{x1}" y2="{y}" stroke="{AXIS}"/>']
    v = lo - lo % step + (step if lo % step else 0)
    while v <= hi + 1e-9:
        x = x0 + (v - lo) / (hi - lo) * (x1 - x0)
        if h_grid:
            out.append(f'<line x1="{x:.1f}" y1="{y - h_grid}" x2="{x:.1f}" y2="{y}" stroke="{GRID}"/>')
        out.append(f'<text x="{x:.1f}" y="{y + 13}" text-anchor="middle" class="tick">{E(fmt(v))}</text>')
        v += step
    return "".join(out)


# ── data shaping ──────────────────────────────────────────────────────────────

class Batch:
    def __init__(self, cases: list[dict]):
        self.cases = [c for c in cases if c.get("data")]
        self.all_cases = cases
        self.personas = [p for p in PERSONAS if any(c["persona"] == p for c in self.cases)]
        self.by_p = defaultdict(list)
        for c in self.cases:
            self.by_p[c["persona"]].append(c)
        first = self.cases[0]["data"] if self.cases else {}
        script = first.get("script", {})
        self.cue_order = [c["id"] for c in script.get("cues", []) if c.get("scene") in ("", "public_hall")]
        self.cue_info = {c["id"]: c for c in script.get("cues", [])}
        self.var_notes = script.get("vars", {})
        self.texts = {}
        for c in self.cases:
            for r in c["data"].get("posts", []):
                self.texts.setdefault(r["id"], r.get("text", ""))
        # first fire time / clock per (case, id)
        self.first = {}
        for c in self.cases:
            f = {}
            for r in c["data"].get("posts", []):
                f.setdefault(r["id"], (float(r["t"]), float(r.get("clock", 0.0))))
            for e in c["data"].get("entries", []):
                if e.get("kind") == "silent":
                    f.setdefault(str(e.get("id", "")), (float(e["t"]), None))
            c["first"] = f

    def cid(self, c) -> str:
        return f'{c["persona"]}-{c["seed"]}'


# ── sections ──────────────────────────────────────────────────────────────────

def sec_overview(b: Batch, man: dict) -> str:
    runs = b.all_cases
    ok = b.cases
    exits = sum(c["data"].get("end_phase") == "first_expedition" for c in ok)
    game_min = sum(float(c["data"].get("seconds", 0)) for c in ok) / 60
    bad_rules = sum(1 for c in ok for r in c["data"].get("rules", []) if not r["ok"])
    checks = [x for c in ok for x in c["data"].get("checks", [])]
    hard = sum((not x["ok"]) and not x["soft"] for x in checks)
    played = {i for c in ok for i in c["first"]}
    scene_cues = [i for i in b.cue_order]
    tiles = [("局数", f"{len(runs)}", f"{len(runs) - len(ok)} 局异常" if len(runs) != len(ok) else "全部正常结束"),
             ("游戏时间合计", f"{game_min:.0f} 分钟", f"墙钟 {sum(c.get('wall_s', 0) for c in runs) / 60:.0f} 分钟（并行前）"),
             ("出门率", pct(exits, len(ok)), "推开北翼门进入出征"),
             ("触发规则违例", f"{bad_rules}", f"核对 {sum(len(c['data'].get('rules', [])) for c in ok)} 次"),
             ("期望检查 ✗", f"{hard}", f"共 {len(checks)} 项"),
             ("台词覆盖", f"{len([i for i in scene_cues if i in played])} / {len(scene_cues)}", "开场场景里至少播过一次的 cue")]
    t = '<div class="tiles">' + "".join(
        f'<div class="tile"><div class="tl">{a}</div><div class="tv">{v}</div><div class="ts">{s}</div></div>' for a, v, s in tiles) + "</div>"
    rows = []
    for p in b.personas:
        cs = [c for c in runs if c["persona"] == p]
        ds = [c["data"] for c in cs if c.get("data")]
        ch = [x for d in ds for x in d.get("checks", [])]
        stuck = Counter()
        for d in ds:
            for e in d.get("entries", []):
                tx = str(e.get("text", ""))
                if e.get("kind") == "state":
                    for k, zh in (("被挡住", "挡"), ("走路超时", "超时"), ("找不到", "无路"), ("瞄不中", "瞄不中")):
                        if tx.startswith(k):
                            stuck[zh] += 1
        secs = [float(d.get("seconds", 0)) for d in ds]
        rows.append(f'<tr><td><i class="sw" style="background:{PCOL[p]}"></i>{ZH[p]} <code>{p}</code></td><td class="n">{len(cs)}</td>'
                    f'<td class="n">{pct(sum(d.get("end_phase") == "first_expedition" for d in ds), len(ds))}</td>'
                    f'<td class="n">{len(cs) - len(ds)}</td><td class="n">{(med(secs) or 0):.0f}</td>'
                    f'<td class="n">{sum(x["ok"] for x in ch)} / {sum((not x["ok"]) and x["soft"] for x in ch)} / {sum((not x["ok"]) and not x["soft"] for x in ch)}</td>'
                    f'<td class="n">{sum(1 for d in ds for r in d.get("rules", []) if not r["ok"])}</td>'
                    f'<td class="n">{stuck["挡"]}</td><td class="n">{stuck["超时"] + stuck["无路"]}</td><td class="n">{stuck["瞄不中"]}</td></tr>')
    tbl = ('<table><tr><th>人格</th><th>局数</th><th>出门率</th><th>异常</th><th>游戏时长中位 s</th><th>检查 ✓ / △ / ✗</th><th>规则违例</th>'
           '<th>被挡住</th><th>走路失败</th><th>瞄不中</th></tr>' + "".join(rows) + "</table>")
    note = ('<p class="note">发呆型的剧本停在门前的提醒，不推第二次门，出门率 0% 是预期。'
            '“被挡住”是驾驶员侧移重找路的次数（人碰到家具或霍铎），不是游戏错误。</p>')
    return t + tbl + note


def sec_rules(b: Batch, out_rel: str) -> str:
    total = Counter()
    bad = []
    dropped = Counter()
    for c in b.cases:
        for r in c["data"].get("rules", []):
            total[r["rule"]] += 1
            if r["rule"] == "dropped":
                dropped[r["id"]] += 1
            elif not r["ok"]:
                bad.append((c, r))
    badc = Counter(r["rule"] for _, r in bad)
    rows = "".join(f'<tr><td><code>{k}</code></td><td>{zh}</td><td class="n">{total.get(k, 0)}</td>'
                   f'<td class="n {"bad" if badc.get(k) else ""}">{"—" if k == "dropped" else badc.get(k, 0)}</td></tr>' for k, zh in RULE_ZH.items())
    h = ('<p>驾驶员不读引擎内部的计时器，而是用自己每帧记下的视线、按键、位置和字幕栏状态，独立核对每一句台词的触发方式。</p>'
         '<table><tr><th>规则</th><th>核对内容</th><th>核对次数</th><th>违例</th></tr>' + rows + "</table>")
    if dropped:
        h += '<p class="note">被下一次交互清掉的台词（规则允许，但玩家可能错过回话）：' + "、".join(f"<code>{E(i)}</code>×{n}" for i, n in dropped.most_common()) + "</p>"
    if bad:
        h += ('<h3>违例明细</h3><table><tr><th>人格</th><th>种子</th><th>时间</th><th>规则</th><th>台词 ← 触发</th><th>细节</th><th>复现</th></tr>'
              + "".join(f'<tr class="p-{c["persona"]}"><td>{ZH[c["persona"]]}</td><td class="n">{c["seed"]}</td><td class="n">{mmss(float(r["t"]))}</td>'
                        f'<td>{RULE_ZH.get(r["rule"], r["rule"])}</td><td><code>{E(r["id"])}</code> ← {E(r["trigger"])}</td><td>{E(r["detail"])}</td>'
                        + (f'<td>真人记录 <code>{E(str(c["seed"]))}</code></td></tr>' if c["persona"] == "human" else
                           f'<td><code>python tools/playtest/hall_batch.py replay {E(out_rel)} {c["persona"]} {c["seed"]}</code></td></tr>') for c, r in bad[:80])
              + "</table>")
    else:
        h += '<p class="ok">✓ 本批没有触发规则违例。</p>'
    return h


def sec_checks(b: Batch) -> str:
    agg = defaultdict(lambda: [0, 0, 0])
    for c in b.cases:
        for x in c["data"].get("checks", []):
            k = (c["persona"], x.get("label") or "/".join(x["ids"]), "/".join(x["ids"]))
            agg[k][0 if x["ok"] else (1 if x["soft"] else 2)] += 1
    rows = [(k, v) for k, v in agg.items() if v[1] or v[2]]
    rows.sort(key=lambda kv: (-kv[1][2], -kv[1][1]))
    if not rows:
        return '<p class="ok">✓ 所有期望检查都通过。</p>'
    return ('<p>各人格流程里写定的期望（“这一步应该出这句”）。只列出现过 ✗ 或 △ 的；△ 是规则允许压下的软期望。</p>'
            '<table><tr><th>人格</th><th>检查</th><th>台词</th><th>✓</th><th>△</th><th>✗</th><th>通过率</th></tr>'
            + "".join(f'<tr class="p-{k[0]}"><td>{ZH[k[0]]}</td><td>{E(k[1])}</td><td><code>{E(k[2])}</code></td><td class="n">{v[0]}</td>'
                      f'<td class="n">{v[1]}</td><td class="n {"bad" if v[2] else ""}">{v[2]}</td><td class="n">{pct(v[0], sum(v))}</td></tr>' for k, v in rows)
            + "</table>")


def sec_swimlanes(b: Batch) -> str:
    rows = [c for p in b.personas for c in sorted(b.by_p[p], key=lambda c: c["seed"])]
    tmax = max(float(c["data"].get("seconds", 0)) for c in rows)
    tmax = max(60.0, min(tmax, 600.0))
    clocks = [float(r.get("clock", 0)) for c in rows for r in c["data"].get("posts", []) if r.get("clock")]
    cmin, cmax = (min(clocks), max(clocks)) if clocks else (218.0, 245.0)
    cmin, cmax = int(cmin), int(cmax) + 1
    rh = 9 if len(rows) > 60 else 13
    L, R, T = 120, 20, 24
    W = 1180
    H = T + rh * len(rows) + 40

    def build(mode: str) -> str:
        lo, hi = (0.0, tmax) if mode == "t" else (float(cmin), float(cmax))

        def X(v):
            return L + (v - lo) / (hi - lo) * (W - L - R)
        hide = ' style="display:none"' if mode == "c" else ""
        parts = [f'<svg width="{W}" height="{H}" class="chart sw-{mode}"{hide}>']
        y = T
        last_p = None
        for c in rows:
            d = c["data"]
            if c["persona"] != last_p:
                parts.append(f'<line x1="{L - 115}" y1="{y - 1}" x2="{W - R}" y2="{y - 1}" stroke="{AXIS}"/>')
                last_p = c["persona"]
            cy = y + rh / 2
            g = [f'<g class="p-{c["persona"]}">',
                 f'<text x="{L - 6}" y="{cy + 3.5:.1f}" text-anchor="end" class="lbl">{ZH[c["persona"]]} {c["seed"]}</text>']
            posts = d.get("posts", [])
            shown = sorted(float(r.get("shown_t", r["t"])) for r in posts if r.get("shown"))
            end = float(d.get("seconds", 0))
            # silences of 30 s or more between captions (and from the last one to the end)
            marks = [0.0] + shown + [end]
            for a, z in zip(marks, marks[1:]):
                if z - a >= 30:
                    va, vz = (a, z) if mode == "t" else (None, None)
                    if mode == "t":
                        g.append(f'<rect x="{X(va):.1f}" y="{y + 1}" width="{X(vz) - X(va):.1f}" height="{rh - 2}" fill="#efeee9" data-tip="{E(f"冷场 {z - a:.0f} s（{mmss(a)}–{mmss(z)}）")}"/>')
            if mode == "t":
                g.append(f'<line x1="{X(min(end, hi)):.1f}" y1="{y + 1}" x2="{X(min(end, hi)):.1f}" y2="{y + rh - 1}" stroke="{INK2}" stroke-width="1.5"/>')
            for r in posts:
                v = float(r["t"]) if mode == "t" else float(r.get("clock", 0))
                if not (lo <= v <= hi):
                    continue
                k = kind_of(r.get("trigger", ""))
                tip = f'{ZH[c["persona"]]} {c["seed"]} · {mmss(float(r["t"]))} · {hhmm(float(r.get("clock", 0)))}\n{r["id"]} ← {r.get("trigger", "")}\n{r.get("text", "")[:60]}'
                g.append(shape(k, X(v), cy, rh * 0.32, KCOL[k], not r.get("shown"), tip, ""))
            g.append("</g>")
            parts.append("".join(g))
            y += rh
        if mode == "t":
            parts.append(axis_x(L, W - R, y + 4, lo, hi, 30 if hi <= 300 else 60, lambda v: f"{int(v) // 60}:{int(v) % 60:02d}", y - T + 4))
        else:
            parts.append(axis_x(L, W - R, y + 4, lo, hi, 2, hhmm, y - T + 4))
        parts.append(f'<text x="{W - R}" y="{y + 32}" text-anchor="end" class="tick">{"录像时间（分:秒）" if mode == "t" else "游戏内钟点"}</text>')
        parts.append("</svg>")
        return "".join(parts)
    return ('<p>每行一局，按人格分组。点是一句台词，形状和颜色代表触发方式；灰底是超过 30 秒没有新字幕的冷场；竖线是这一局结束（出门或到达上限）。</p>'
            + legend_kinds()
            + '<div class="toggle"><button data-sw="t" class="on">按录像时间</button><button data-sw="c">按游戏内钟点</button></div>'
            + '<div class="scroll">' + build("t") + build("c") + "</div>")


def line_stats(b: Batch):
    ids = [i for i in b.cue_order if any(i in c["first"] for c in b.cases)]
    ids += sorted({i for c in b.cases for i in c["first"]} - set(ids))
    stats = {}
    for i in ids:
        ts = [c["first"][i][0] for c in b.cases if i in c["first"]]
        stats[i] = {"ts": ts, "med": med(ts), "q1": q(ts, 0.25), "q3": q(ts, 0.75),
                    "rate": {p: sum(i in c["first"] for c in b.by_p[p]) / max(1, len(b.by_p[p])) for p in b.personas},
                    "kinds": Counter(kind_of(r.get("trigger", "")) for c in b.cases for r in c["data"].get("posts", []) if r["id"] == i)}
    return stats


def seq_color(v: float) -> str:
    ramp = ["#f0efec", "#cde2fb", "#9ec5f4", "#6da7ec", "#3987e5", "#256abf", "#184f95", "#0d366b"]
    return ramp[min(len(ramp) - 1, int(round(v * (len(ramp) - 1))))]


def sec_line_timing(b: Batch, stats) -> str:
    ids = sorted(stats, key=lambda i: stats[i]["med"])
    tmax = max(max(s["ts"]) for s in stats.values())
    L, R, T, rh = 300, 20 + 26 * len(b.personas) + 8, 30, 15
    W = 1180
    H = T + rh * len(ids) + 34
    x1 = W - R

    def X(v):
        return L + v / tmax * (x1 - L)
    parts = [f'<svg width="{W}" height="{H}" class="chart">']
    for j, p in enumerate(b.personas):
        parts.append(f'<text x="{x1 + 8 + 26 * j + 11}" y="{T - 8}" text-anchor="middle" class="tick">{ZH[p][:2]}</text>')
    for n, i in enumerate(ids):
        s = stats[i]
        y = T + n * rh
        cy = y + rh / 2
        if n % 2 == 0:
            parts.append(f'<rect x="{L - 296}" y="{y}" width="{W - L + 296 - 8}" height="{rh}" fill="#f6f5f1"/>')
        txt = b.texts.get(i, "（静默）")
        parts.append(f'<text x="{L - 6}" y="{cy + 3.5:.1f}" text-anchor="end" class="lbl" data-tip="{E(i + chr(10) + txt)}">{E(i)}  {E(txt[:14])}</text>')
        parts.append(f'<line x1="{X(s["q1"]):.1f}" y1="{cy}" x2="{X(s["q3"]):.1f}" y2="{cy}" stroke="{AXIS}" stroke-width="5" stroke-linecap="round"/>')
        parts.append(f'<line x1="{X(s["med"]):.1f}" y1="{y + 2}" x2="{X(s["med"]):.1f}" y2="{y + rh - 2}" stroke="{INK}" stroke-width="2"/>')
        for c in b.cases:
            if i in c["first"]:
                t = c["first"][i][0]
                pz, sd = ZH[c["persona"]], c["seed"]
                parts.append(f'<circle cx="{X(t):.1f}" cy="{cy}" r="3.2" fill="{PCOL[c["persona"]]}" fill-opacity="0.8" stroke="{SURF}" stroke-width="0.8" '
                             f'class="p-{c["persona"]}" data-tip="{E(f"{i} · {pz} {sd} · 首次 {mmss(t)}")}"/>')
        for j, p in enumerate(b.personas):
            v = s["rate"][p]
            parts.append(f'<rect x="{x1 + 8 + 26 * j}" y="{y + 1.5}" width="22" height="{rh - 3}" rx="2" fill="{seq_color(v)}" '
                         f'data-tip="{E(f"{ZH[p]}：{v * 100:.0f}% 的局播过 {i}")}"/>')
            parts.append(f'<text x="{x1 + 8 + 26 * j + 11}" y="{cy + 3.5:.1f}" text-anchor="middle" class="cell" fill="{"#fff" if v > 0.55 else INK2}">{v * 100:.0f}</text>')
    parts.append(axis_x(L, x1, T + rh * len(ids) + 4, 0, tmax, 30 if tmax <= 300 else 60, lambda v: f"{int(v) // 60}:{int(v) % 60:02d}", rh * len(ids) + 4))
    parts.append("</svg>")
    return ('<p>每行一句台词（含只改状态不出字的静默 cue），按首次触发时间的中位数从早到晚排。点是每局第一次播出的时间，颜色代表人格；'
            '灰条是四分位范围，黑竖线是中位数。右侧是各人格里播过这句的局数比例（%）。</p>' + legend_personas(b.personas)
            + '<div class="scroll">' + "".join(parts) + "</div>")


def div_color(p: float) -> str:
    # blue (row before column) <-> gray <-> red (row after column)
    blue = ["#cde2fb", "#9ec5f4", "#5598e7", "#256abf"]
    red = ["#f9d4d2", "#f2a8a6", "#e66767", "#b8302f"]
    d = abs(p - 0.5) * 2
    if d < 0.2:
        return "#f0efec"
    arm = blue if p > 0.5 else red
    return arm[min(3, int((d - 0.2) / 0.8 * 4))]


def sec_order(b: Batch, stats) -> str:
    n_runs = len(b.cases)
    ids = [i for i in sorted(stats, key=lambda i: stats[i]["med"]) if len(stats[i]["ts"]) >= max(2, 0.05 * n_runs)]
    cell = 11 if len(ids) <= 70 else 8
    L, T = 230, 150
    W = L + cell * len(ids) + 20
    H = T + cell * len(ids) + 20
    parts = [f'<svg width="{W}" height="{H}" class="chart">']
    swings = []
    for a_i, a in enumerate(ids):
        y = T + a_i * cell
        parts.append(f'<text x="{L - 4}" y="{y + cell - 2}" text-anchor="end" class="lbl" data-tip="{E(b.texts.get(a, ""))}">{E(a)}</text>')
        parts.append(f'<text transform="translate({L + a_i * cell + cell - 2},{T - 4}) rotate(-60)" class="lbl">{E(a)}</text>')
        for b_i, bb in enumerate(ids):
            if a == bb:
                continue
            both = [c for c in b.cases if a in c["first"] and bb in c["first"]]
            if not both:
                continue
            before = [c for c in both if c["first"][a][0] < c["first"][bb][0]]
            p = len(before) / len(both)
            x = L + b_i * cell
            ex_after = [b.cid(c) for c in both if c not in before][:6]
            parts.append(f'<rect x="{x}" y="{y}" width="{cell - 1}" height="{cell - 1}" fill="{div_color(p)}" '
                         f'data-tip="{E(f"{a} 在 {bb} 之前：{len(before)}/{len(both)} 局" + (chr(10) + "反过来的局：" + "、".join(ex_after) if ex_after and len(before) else ""))}"/>')
            if a_i < b_i and len(both) >= max(3, 0.1 * n_runs) and 0.15 < p < 0.85:
                swings.append((a, bb, len(before), len(both)))
    parts.append("</svg>")
    leg = ('<div class="legend"><span><i class="sw" style="background:#256abf"></i>行在列之前（几乎每局）</span>'
           '<span><i class="sw" style="background:#9ec5f4"></i>多数局在前</span><span><i class="sw" style="background:#f0efec"></i>先后不定（40–60%）</span>'
           '<span><i class="sw" style="background:#f2a8a6"></i>多数局在后</span><span><i class="sw" style="background:#b8302f"></i>行在列之后（几乎每局）</span>'
           '<span><i class="sw" style="background:#fff;border:1px solid #ddd"></i>空白 = 没有同时播过</span></div>')
    h = ('<p>行和列都是台词，按首次触发的中位时间排序。格子表示“两句都播过的局里，行这句先于列这句”的比例。'
         '对角线右上方本应是蓝色；右上方出现红色或灰色，说明这两句的先后因人而异或常常颠倒。</p>' + leg
         + '<div class="scroll">' + "".join(parts) + "</div>")
    if swings:
        swings.sort(key=lambda s: abs(s[2] / s[3] - 0.5))
        h += ('<h3>先后因人而异的台词对（右上方的灰 / 红格，前 25 对）</h3><table><tr><th>先（中位更早）</th><th>后</th><th>前者先播的局</th></tr>'
              + "".join(f'<tr><td><code>{E(a)}</code> {E(b.texts.get(a, "")[:22])}</td><td><code>{E(z)}</code> {E(b.texts.get(z, "")[:22])}</td>'
                        f'<td class="n">{k}/{n}（{100 * k / n:.0f}%）</td></tr>' for a, z, k, n in swings[:25]) + "</table>")
    return h


def sec_flow(b: Batch, stats) -> str:
    views = [("all", "全部人格", b.cases)] + [(p, ZH[p], b.by_p[p]) for p in b.personas]
    btns = "".join(f'<button data-flow="{k}" class="{"on" if k == "all" else ""}">{t}</button>' for k, t, _ in views)
    svgs = []
    table = ""
    for k, t, cs in views:
        svg, tbl = flow_view(b, stats, cs)
        hide = "" if k == "all" else ' style="display:none"'
        svgs.append(f'<div class="flow flow-{k}"{hide}>{svg}</div>')
        if k == "all":
            table = tbl
    return ('<p>上屏字幕的“下一句”关系。节点按首次触发的中位时间从左到右排，线宽代表走这条连线的局数；只画占 6% 以上局数的连线。'
            '红线表示下一句的平均时间反而更早，也就是玩家走了一条和多数人顺序相反的路。可以切换只看某一种人格。</p>'
            + f'<div class="toggle">{btns}</div>' + '<div class="scroll">' + "".join(svgs) + "</div>" + table)


def flow_view(b: Batch, stats, cases):
    edges = Counter()
    node_n = Counter()
    for c in cases:
        seq = []
        for r in c["data"].get("posts", []):
            if r.get("shown") and (not seq or seq[-1] != r["id"]):
                seq.append(r["id"])
        seq = ["开始"] + seq + (["出门"] if c["data"].get("end_phase") == "first_expedition" else ["结束"])
        for a, z in zip(seq, seq[1:]):
            edges[(a, z)] += 1
        for s in set(seq):
            node_n[s] += 1
    n_runs = len(cases)
    keep = {e: n for e, n in edges.items() if n >= max(2 if n_runs > 4 else 1, 0.06 * n_runs)}
    nodes = {x for e in keep for x in e}
    pos_t = {i: stats[i]["med"] for i in nodes if i in stats}
    tmax = max(pos_t.values()) if pos_t else 1
    pos_t["开始"] = -tmax * 0.04
    pos_t["出门"] = tmax * 1.04
    pos_t["结束"] = tmax * 1.04
    L, R, T = 60, 90, 20
    W = 1180
    order = sorted(nodes, key=lambda i: pos_t.get(i, 0))
    lanes: list[float] = []
    lane_of = {}
    for i in order:
        x = L + (pos_t.get(i, 0) + tmax * 0.04) / (tmax * 1.08) * (W - L - R)
        for k, lastx in enumerate(lanes):
            if x - lastx > 125:
                lanes[k] = x
                lane_of[i] = (x, k)
                break
        else:
            lanes.append(x)
            lane_of[i] = (x, len(lanes) - 1)
    lh = 22
    H = T + lh * max(1, len(lanes)) + 20
    parts = [f'<svg width="{W}" height="{H}" class="chart">']
    for (a, z), n in sorted(keep.items(), key=lambda kv: kv[1]):
        xa, la = lane_of[a]
        xz, lz = lane_of[z]
        ya, yz = T + la * lh + lh / 2, T + lz * lh + lh / 2
        w = 0.8 + 6.0 * n / n_runs
        back = xz < xa
        mx = (xa + xz) / 2
        d = f"M{xa:.1f},{ya:.1f} C{mx:.1f},{ya:.1f} {mx:.1f},{yz:.1f} {xz:.1f},{yz:.1f}"
        parts.append(f'<path d="{d}" fill="none" stroke="{"#e34948" if back else "#3987e5"}" stroke-opacity="0.45" stroke-width="{w:.1f}" '
                     f'data-tip="{E(f"{a} → {z}：{n} 局（{100 * n / n_runs:.0f}%）" + ("，逆着平均时间往回走" if back else ""))}"/>')
    for i in order:
        x, k = lane_of[i]
        y = T + k * lh + lh / 2
        lab = i if len(i) <= 16 else i[:15] + "…"
        wbox = 7.2 * len(lab) + 10
        parts.append(f'<rect x="{x - wbox / 2:.1f}" y="{y - 8}" width="{wbox:.1f}" height="16" rx="8" fill="{SURF}" stroke="{AXIS}" '
                     f'data-tip="{E(f"{i}：{node_n[i]} 局" + chr(10) + b.texts.get(i, ""))}"/>')
        parts.append(f'<text x="{x:.1f}" y="{y + 4}" text-anchor="middle" class="node">{E(lab)}</text>')
    parts.append("</svg>")
    nexts = defaultdict(Counter)
    for (a, z), n in edges.items():
        nexts[a][z] += n
    tbl = ('<details><summary>每句台词之后最常见的下一句（全部连线）</summary><table><tr><th>台词</th><th>之后（局数）</th></tr>'
           + "".join(f'<tr><td><code>{E(a)}</code></td><td>' + "、".join(f"{E(z)}×{n}" for z, n in nexts[a].most_common(5)) + "</td></tr>"
                     for a in sorted(nexts, key=lambda a: pos_t.get(a, stats.get(a, {}).get("med", 1e9) if a in stats else 1e9)))
           + "</table></details>")
    return "".join(parts), tbl


def sec_pacing(b: Batch) -> str:
    bins = list(range(0, 62, 2))
    W, H, L, B = 360, 150, 34, 26
    charts = []
    rows = []
    for p in b.personas:
        gaps, longest, clusters = [], [], 0
        for c in b.by_p[p]:
            st = sorted(float(r.get("shown_t", r["t"])) for r in c["data"].get("posts", []) if r.get("shown"))
            g = [z - a for a, z in zip(st, st[1:])]
            gaps += g
            end = float(c["data"].get("seconds", 0))
            longest.append(max(g + [end - (st[-1] if st else 0), st[0] if st else end]))
            clusters += sum(1 for k in range(len(st) - 2) if st[k + 2] - st[k] < 3.0)
        cnt = Counter(min(int(x // 2), 30) for x in gaps)
        top = max(cnt.values()) if cnt else 1
        bw = (W - L - 8) / 31
        s = [f'<svg width="{W}" height="{H}" class="chart"><text x="{L}" y="12" class="lbl"><tspan font-weight="600">{ZH[p]}</tspan> · {len(gaps)} 个间隔</text>']
        for k in range(31):
            n = cnt.get(k, 0)
            if not n:
                continue
            h = n / top * (H - B - 22)
            x = L + k * bw
            s.append(f'<rect x="{x + 1:.1f}" y="{H - B - h:.1f}" width="{bw - 2:.1f}" height="{h:.1f}" rx="2" fill="{PCOL[p]}" class="p-{p}" '
                     f'data-tip="{E(f"{ZH[p]}：间隔 {k * 2}–{k * 2 + 2} s" + (" 以上" if k == 30 else "") + f" 有 {n} 次")}"/>')
        for v, lab in ((2.5, "2.5 s"), (30, "30 s")):
            x = L + v / 2 * bw
            s.append(f'<line x1="{x:.1f}" y1="18" x2="{x:.1f}" y2="{H - B}" stroke="{INK2}" stroke-dasharray="3 3"/><text x="{x + 3:.1f}" y="26" class="tick">{lab}</text>')
        s.append(f'<line x1="{L}" y1="{H - B}" x2="{W - 8}" y2="{H - B}" stroke="{AXIS}"/>')
        for v in (0, 10, 20, 30, 40, 50, 60):
            s.append(f'<text x="{L + v / 2 * bw:.1f}" y="{H - B + 13}" text-anchor="middle" class="tick">{v}{"+" if v == 60 else ""}</text>')
        s.append("</svg>")
        charts.append("".join(s))
        rows.append(f'<tr><td><i class="sw" style="background:{PCOL[p]}"></i>{ZH[p]}</td><td class="n">{(med(gaps) or 0):.1f}</td>'
                    f'<td class="n">{sum(1 for g in gaps if g < 2.5)}</td><td class="n">{(med(longest) or 0):.0f}</td><td class="n">{max(longest or [0]):.0f}</td><td class="n">{clusters}</td></tr>')
    return ('<p>相邻两句字幕上屏的间隔（秒）。虚线标出 2.5 秒（被动台词需要的安静时间）和 30 秒（冷场）；最后一格包含 60 秒以上。</p>'
            + '<div class="grid3">' + "".join(charts) + "</div>"
            + '<table><tr><th>人格</th><th>间隔中位 s</th><th>&lt;2.5 s 的连播（多为交互接话）</th><th>每局最长冷场中位 s</th><th>最长冷场 s</th><th>扎堆（3 s 内 3 句）</th></tr>'
            + "".join(rows) + "</table>")


def sec_cognition(b: Batch) -> str:
    # first time each variable changed away from its default, per run; final values; causes
    first = {}
    causes = defaultdict(Counter)
    finals = defaultdict(Counter)
    keys = []
    for c in b.cases:
        f = {}
        for r in c["data"].get("cognition", []):
            k = r["key"]
            if k not in keys:
                keys.append(k)
            f.setdefault(k, float(r["t"]))
            causes[k][r.get("cause") or "（宿主直接写入）"] += 1
        first[b.cid(c)] = f
        for k, v in c["data"].get("vars", {}).items():
            finals[k][json.dumps(v)] += 1
    if not keys:
        return "<p>本批没有记录到认知变化（旧数据没有 cognition 字段，重跑一次即可）。</p>"
    keys = [k for k in keys if k != "hale.trust"]
    med_t = {k: med([f[k] for f in first.values() if k in f]) or 0 for k in keys}
    keys.sort(key=lambda k: med_t[k])
    tmax = max(t for f in first.values() for t in f.values())
    L, R, T, rh = 330, 20 + 26 * len(b.personas) + 8, 30, 17
    W = 1180
    x1 = W - R
    H = T + rh * len(keys) + 34

    def X(v):
        return L + v / tmax * (x1 - L)
    parts = [f'<svg width="{W}" height="{H}" class="chart">']
    for j, p in enumerate(b.personas):
        parts.append(f'<text x="{x1 + 8 + 26 * j + 11}" y="{T - 8}" text-anchor="middle" class="tick">{ZH[p][:2]}</text>')
    for n, k in enumerate(keys):
        y = T + n * rh
        cy = y + rh / 2
        if n % 2 == 0:
            parts.append(f'<rect x="{L - 326}" y="{y}" width="{W - L + 326 - 8}" height="{rh}" fill="#f6f5f1"/>')
        note = b.var_notes.get(k, "")
        parts.append(f'<text x="{L - 6}" y="{cy + 3.5:.1f}" text-anchor="end" class="lbl" data-tip="{E(k + chr(10) + note)}">{E(note[:16])}  <tspan fill="{MUTED}">{E(k)}</tspan></text>')
        ts = [first[b.cid(c)][k] for c in b.cases if k in first[b.cid(c)]]
        if ts:
            parts.append(f'<line x1="{X(q(ts, .25)):.1f}" y1="{cy}" x2="{X(q(ts, .75)):.1f}" y2="{cy}" stroke="{AXIS}" stroke-width="5" stroke-linecap="round"/>')
            parts.append(f'<line x1="{X(med(ts)):.1f}" y1="{y + 2}" x2="{X(med(ts)):.1f}" y2="{y + rh - 2}" stroke="{INK}" stroke-width="2"/>')
        for c in b.cases:
            f = first[b.cid(c)]
            pz, sd = ZH[c["persona"]], c["seed"]
            if k in f:
                cause = next((r.get("cause", "") for r in c["data"]["cognition"] if r["key"] == k), "")
                parts.append(f'<circle cx="{X(f[k]):.1f}" cy="{cy}" r="3.2" fill="{PCOL[c["persona"]]}" fill-opacity="0.8" stroke="{SURF}" stroke-width="0.8" '
                             f'class="p-{c["persona"]}" data-tip="{E(f"{note}（{k}）" + chr(10) + f"{pz} {sd} · {mmss(f[k])} · 由 {cause or chr(8212)}")}"/>')
        for j, p in enumerate(b.personas):
            v = sum(k in first[b.cid(c)] for c in b.by_p[p]) / max(1, len(b.by_p[p]))
            parts.append(f'<rect x="{x1 + 8 + 26 * j}" y="{y + 1.5}" width="22" height="{rh - 3}" rx="2" fill="{seq_color(v)}" data-tip="{E(f"{ZH[p]}：{v * 100:.0f}% 的局达到")}"/>')
            parts.append(f'<text x="{x1 + 8 + 26 * j + 11}" y="{cy + 3.5:.1f}" text-anchor="middle" class="cell" fill="{"#fff" if v > 0.55 else INK2}">{v * 100:.0f}</text>')
    parts.append(axis_x(L, x1, T + rh * len(keys) + 4, 0, tmax, 30 if tmax <= 300 else 60, lambda v: f"{int(v) // 60}:{int(v) % 60:02d}", rh * len(keys) + 4))
    parts.append("</svg>")
    strip = "".join(parts)

    # Hale's trust: step lines per persona (small multiples)
    tw, th, tl, tb = 360, 130, 30, 20
    trust_charts = []
    for p in b.personas:
        s = [f'<svg width="{tw}" height="{th}" class="chart"><text x="{tl}" y="12" class="lbl"><tspan font-weight="600">{ZH[p]}</tspan> · 霍铎信任</text>']
        for v, lab in ((1, "+1 信任"), (0, "0 务实"), (-1, "−1 戒备")):
            yy = 22 + (1 - v) / 2 * (th - tb - 30)
            s.append(f'<line x1="{tl}" y1="{yy:.1f}" x2="{tw - 6}" y2="{yy:.1f}" stroke="{GRID}"/><text x="{tl - 3}" y="{yy + 3:.1f}" text-anchor="end" class="tick">{v:+d}</text>')
        for c in b.by_p[p]:
            sd = c["seed"]
            pts = [(0.0, 0.0)] + [(float(r["t"]), float(r["to"])) for r in c["data"].get("cognition", []) if r["key"] == "hale.trust"]
            end = float(c["data"].get("seconds", 0))
            path = []
            for (ta, va), (tz, _) in zip(pts, pts[1:] + [(end, None)]):
                xa = tl + ta / tmax * (tw - tl - 6)
                xz = tl + min(tz, tmax) / tmax * (tw - tl - 6)
                yy = 22 + (1 - va) / 2 * (th - tb - 30) + (hash(b.cid(c)) % 5 - 2) * 0.8
                path.append(f"{'M' if not path else 'L'}{xa:.1f},{yy:.1f} L{xz:.1f},{yy:.1f}")
            last = pts[-1][1]
            s.append(f'<path d="{" ".join(path)}" fill="none" stroke="{PCOL[p]}" stroke-opacity="0.55" stroke-width="2" class="p-{p}" '
                     f'data-tip="{E(f"{ZH[p]} {sd}：结束时信任 {last:+.0f}" + chr(10) + " → ".join(f"{mmss(t)} {v:+.0f}" for t, v in pts[1:]))}"/>')
        s.append(f'<line x1="{tl}" y1="{th - tb}" x2="{tw - 6}" y2="{th - tb}" stroke="{AXIS}"/>')
        s.append("</svg>")
        trust_charts.append("".join(s))
    trust_final = []
    for p in b.personas:
        cnt = Counter(float(c["data"].get("vars", {}).get("hale.trust", 0)) for c in b.by_p[p])
        n = len(b.by_p[p])
        trust_final.append(f'<tr><td><i class="sw" style="background:{PCOL[p]}"></i>{ZH[p]}</td>' + "".join(
            f'<td class="n">{pct(cnt.get(v, 0), n)}</td>' for v in (-1.0, 0.0, 1.0)) + "</tr>")

    # how knowledge was gained: causes
    cause_rows = "".join(
        f'<tr><td>{E(b.var_notes.get(k, ""))}<br><code>{E(k)}</code></td><td>' + "、".join(f"<code>{E(cz)}</code>×{n}" for cz, n in causes[k].most_common(6)) + "</td></tr>"
        for k in keys + ["hale.trust"] if causes.get(k))

    # order of milestones
    paths = Counter()
    per_p_paths = defaultdict(Counter)
    for c in b.cases:
        f = first[b.cid(c)]
        seq = [k for k in sorted(f, key=f.get) if k in MILESTONES]
        short = " → ".join(b.var_notes.get(k, k)[:8] for k in seq)
        paths[short] += 1
        per_p_paths[c["persona"]][short] += 1
    def chips(s):
        return "".join('<i class="sw" style="background:%s" title="%s"></i>' % (PCOL[p], ZH[p]) for p in b.personas if per_p_paths[p][s])
    path_rows = "".join(f'<tr><td class="n">{n}</td><td>{chips(s)}</td><td class="path">{E(s)}</td></tr>' for s, n in paths.most_common(12))
    return ('<p>“认知”指剧本自己写入的变量：角色知道什么、手里拿着什么、身体有什么感觉、对彼此是什么态度。'
            '计时之类由游戏代码维护的变量不算。每次变化都记下了是哪一句台词（cue）引起的。</p>'
            '<h3>认知什么时候形成</h3><p>每行一项认知，按首次变化的中位时间排序。点是每局第一次变化的时间；右侧是各人格里达到这项认知的局数比例（%）。</p>'
            + legend_personas(b.personas) + '<div class="scroll">' + strip + "</div>"
            + '<h3>霍铎的信任</h3><p>每条阶梯线是一局（同一人格的线略微错开，避免完全重叠）。鼠标停在线上可以看到每次变化的时间。</p>'
            + '<div class="grid3">' + "".join(trust_charts) + "</div>"
            + '<table><tr><th>人格</th><th>结束时 −1 戒备</th><th>0 务实</th><th>+1 信任</th></tr>' + "".join(trust_final) + "</table>"
            + '<h3>认知是怎么来的（引起变化的台词）</h3><table><tr><th>认知</th><th>引起变化的 cue（次数）</th></tr>' + cause_rows + "</table>"
            + '<h3>关键认知的获得顺序（最常见的 12 种）</h3><table><tr><th>局数</th><th>人格</th><th>顺序</th></tr>' + path_rows + "</table>")


def sec_routes(b: Batch) -> str:
    nav = next((c["data"]["nav"] for c in b.cases if c["data"].get("nav")), None)
    points = next((c["data"].get("points", {}) for c in b.cases), {})
    if not nav:
        return "<p>没有寻路网格数据。</p>"
    ox, oz = nav["origin"]
    w, h = nav["w"], nav["h"]
    sc = 22.0 / (1 / nav["cell"]) * 4 / 4  # 22 px per metre
    sc = 22.0 * nav["cell"]
    W, H = w * sc, h * sc

    def sx(x):
        return (x - ox) / nav["cell"] * sc

    def sz(z):
        return (z - oz) / nav["cell"] * sc
    grid = []
    for zi, row in enumerate(nav["rows"]):
        x0 = None
        for xi, ch in enumerate(row + "#"):
            if ch == "." and x0 is None:
                x0 = xi
            elif ch != "." and x0 is not None:
                grid.append(f'<rect x="{x0 * sc:.1f}" y="{zi * sc:.1f}" width="{(xi - x0) * sc:.1f}" height="{sc + 0.3:.1f}"/>')
                x0 = None
    base = '<g fill="#f3f1ea">' + "".join(grid) + "</g>"
    marks = []
    for k, v in points.items():
        pts = v if v and isinstance(v[0], list) else [v]
        for n, qq in enumerate(pts):
            marks.append(f'<circle cx="{sx(qq[0]):.1f}" cy="{sz(qq[1]):.1f}" r="4" fill="none" stroke="{INK2}" stroke-width="1.2"/>'
                         + (f'<text x="{sx(qq[0]) + 6:.1f}" y="{sz(qq[1]) - 5:.1f}" class="tick" fill="{INK2}">{E(k)}</text>' if n == 0 else ""))
    out = []
    for p in b.personas:
        cs = b.by_p[p]
        alpha = max(0.10, min(0.6, 5.0 / max(1, len(cs))))
        lines, dots = [], []
        for c in cs:
            sd = c["seed"]
            tr = c["data"].get("track", [])
            if len(tr) > 1:
                lines.append(f'<polyline points="{" ".join(f"{sx(s[1]):.1f},{sz(s[2]):.1f}" for s in tr)}" fill="none" stroke="{PCOL[p]}" '
                             f'stroke-opacity="{alpha:.2f}" stroke-width="2" data-tip="{E(f"{ZH[p]} {sd}")}"/>')
            for r in c["data"].get("posts", []):
                k = kind_of(r.get("trigger", ""))
                dots.append(shape(k, sx(r.get("x", 0)), sz(r.get("z", 0)), 3, KCOL[k], not r.get("shown"),
                                  f'{r["id"]} ← {r.get("trigger", "")} · {ZH[p]} {c["seed"]} · {mmss(float(r["t"]))}', ""))
        out.append(f'<div class="route p-{p}"><h3>{ZH[p]} · {len(cs)} 局</h3><svg width="{W:.0f}" height="{H:.0f}" class="chart map">'
                   f'<rect width="{W:.0f}" height="{H:.0f}" fill="#d9d5ca"/>{base}{"".join(lines)}{"".join(dots)}{"".join(marks)}</svg></div>')
    return ('<p>俯视图：浅色是可走的地面（驾驶员的寻路网格，0.25 m 一格），深色是墙和家具。线是每局的脚下轨迹，'
            '标记是台词触发时人站的位置。空心圈是剧情点：床、表、灯、守则、书案、门、摆锤。</p>' + legend_kinds() + '<div class="routes">' + "".join(out) + "</div>")


def sec_aim_unplayed(b: Batch) -> str:
    aim = defaultdict(lambda: [0, Counter()])
    for c in b.cases:
        for e in c["data"].get("entries", []):
            if "aim_fail" in e:
                aim[e["aim_fail"]][0] += 1
                for t in e.get("thieves", []):
                    aim[e["aim_fail"]][1][t] += 1
    h = ""
    if aim:
        h += ('<h3>瞄准失败（绕位重试 3 次后仍没选中）</h3><table><tr><th>目标</th><th>次数</th><th>当时占着焦点的</th></tr>'
              + "".join(f'<tr><td><code>{E(k)}</code></td><td class="n">{v[0]}</td><td>{"、".join(f"{E(t)}×{n}" for t, n in v[1].most_common()) or "—"}</td></tr>'
                        for k, v in sorted(aim.items(), key=lambda kv: -kv[1][0])) + "</table>")
    else:
        h += '<p class="ok">✓ 没有瞄不中的交互。</p>'
    played = {i for c in b.cases for i in c["first"]}
    blockers = defaultdict(Counter)
    on = {}
    for c in b.cases:
        for u in c["data"].get("unplayed", []):
            if u["id"] not in played:
                on[u["id"]] = u["on"]
                blockers[u["id"]][" · ".join(u["blockers"]) or "（条件满足但触发动作没发生）"] += 1
    never = [i for i in b.cue_order if i not in played]
    if never:
        h += ('<h3>整批一次都没播的台词</h3><table><tr><th>cue</th><th>触发</th><th>结束时最常见的挡下条件</th></tr>'
              + "".join(f'<tr><td><code>{E(i)}</code></td><td>{E(on.get(i, b.cue_info.get(i, {}).get("on", "")))}</td>'
                        f'<td>{E(blockers[i].most_common(1)[0][0]) if blockers[i] else "—"}</td></tr>' for i in never) + "</table>")
    return h


def sec_auto(b: Batch, stats) -> str:
    """Findings computed from the data, so every batch opens with what stands out."""
    items = []
    bad = Counter((r["rule"], r["id"]) for c in b.cases for r in c["data"].get("rules", []) if not r["ok"])
    if bad:
        items.append("触发规则违例：" + "；".join(f"{RULE_ZH.get(k, k)} <code>{E(i)}</code> ×{n}" for (k, i), n in bad.most_common(5)))
    else:
        items.append(f"触发规则核对 {sum(len(c['data'].get('rules', [])) for c in b.cases)} 次，没有违例。")
    for p in b.personas:
        cs = b.by_p[p]
        ex = sum(c["data"].get("end_phase") == "first_expedition" for c in cs)
        if p not in ("idler", "human") and ex < len(cs):
            items.append(f"{ZH[p]}有 {len(cs) - ex}/{len(cs)} 局没走出大厅。")
    early = [i for i in stats if stats[i]["med"] is not None and stats[i]["med"] < 20 and i not in ("wake_where", "wake_memory")
             and stats[i]["kinds"] and stats[i]["kinds"].most_common(1)[0][0] == "gaze"]
    if early:
        items.append("开场 20 秒内就被凝视触发的台词（可能比设计预期早）：" + "、".join(f"<code>{E(i)}</code>（中位 {stats[i]['med']:.0f} s）" for i in early))
    spread = sorted((i for i in stats if len(stats[i]["ts"]) >= 5), key=lambda i: -((stats[i]["q3"] or 0) - (stats[i]["q1"] or 0)))[:4]
    if spread:
        items.append("触发时间最不固定的台词（四分位跨度）：" + "、".join(f"<code>{E(i)}</code> {stats[i]['q3'] - stats[i]['q1']:.0f} s" for i in spread))
    dropped = Counter(r["id"] for c in b.cases for r in c["data"].get("rules", []) if r["rule"] == "dropped")
    if dropped:
        items.append("被下一次交互清掉、玩家没看到的回话：" + "、".join(f"<code>{E(i)}</code>×{n}" for i, n in dropped.most_common(5)))
    lim = []
    for p in b.personas:
        longs = []
        for c in b.by_p[p]:
            st = sorted(float(r.get("shown_t", r["t"])) for r in c["data"].get("posts", []) if r.get("shown"))
            g = [z - a for a, z in zip(st, st[1:])]
            if g:
                longs.append(max(g))
        if longs and (med(longs) or 0) >= 30:
            lim.append(f"{ZH[p]}（中位 {med(longs):.0f} s）")
    if lim:
        items.append("每局最长冷场超过 30 秒的人格：" + "、".join(lim))
    trust = {p: Counter(float(c["data"].get("vars", {}).get("hale.trust", 0)) for c in b.by_p[p]) for p in b.personas}
    wary = [f"{ZH[p]} {100 * t.get(-1.0, 0) / max(1, len(b.by_p[p])):.0f}%" for p, t in trust.items() if t.get(-1.0)]
    if wary:
        items.append("结束时霍铎仍戒备（信任 −1）的局：" + "、".join(wary))
    grav = Counter(r.get("cause") or "?" for c in b.cases for r in c["data"].get("cognition", []) if r["key"] == "player.knows_gravity")
    if grav:
        items.append("“认定重力异常”的来源：" + "、".join(f"<code>{E(k)}</code>×{n}" for k, n in grav.most_common(4)))
    never = [i for i in b.cue_order if not any(i in c["first"] for c in b.cases)]
    if never:
        items.append(f"整批一次都没播的台词 {len(never)} 句（见“瞄准与未播台词”）。")
    return "<ul class=\"auto\">" + "".join(f"<li>{x}</li>" for x in items) + "</ul>"


def sec_videos(out: Path) -> str:
    """One representative MP4 per persona (hall_batch.py videos), played in the page."""
    meta_p = out / "videos" / "videos.json"
    meta = json.loads(meta_p.read_text(encoding="utf-8")) if meta_p.exists() else {}
    if not meta:
        return ('<p class="note">还没有录像。<code>run</code> 跑完会自动为每种人格挑一局代表局录成 MP4；'
                '也可以单独运行 <code>python tools/playtest/hall_batch.py videos &lt;批次目录&gt;</code>。</p>')
    cards = []
    for p in [p for p in AI if p in meta]:
        m = meta[p]
        same = ("✓ 录像里播出的台词和无头那局完全一致" if m.get("same_lines") else
                "△ 录像是开窗实时重跑，播出的台词和无头那局有出入（逐帧时序不同），以录像旁的时间线为准")
        cards.append(f'<div class="vid p-{p}"><h3><i class="sw" style="background:{PCOL[p]}"></i>{ZH[p]} · 种子 {m["seed"]}</h3>'
                     f'<video controls preload="metadata" src="videos/{E(m["mp4"])}"></video>'
                     f'<p class="note">{E(m.get("why", ""))}。录像 {float(m.get("seconds") or 0):.0f} s · {m.get("mb", 0)} MB · '
                     f'<a href="videos/{p}.story.md">剧情</a> · <a href="videos/{p}.timeline.md">逐条时间线</a><br>{same}</p></div>')
    return ('<p>每种人格挑一局最典型的（见每段下的挑选理由），用同样的种子和习惯参数开窗口重跑并录像；'
            '右上角面板显示意图、按键、凝视蓄力、字幕状态和剧情触发。</p><div class="vids">' + "".join(cards) + "</div>")


def sec_players(b: Batch, out: Path) -> str:
    """Real-player runs (hall_batch.py play) next to the AI personas."""
    hs = sorted(b.by_p.get("human", []), key=lambda c: str(c.get("started", c["seed"])))
    how = ('<p class="note">录一局真人试玩：<code>python tools/playtest/hall_batch.py play --name 名字</code>。'
           '游戏开窗正常游玩并同时录像，推开北门 4 秒后自动结束（中途关窗也会保存），录像和记录随即并入最新一份批量报告；驾驶员不操作，只记录按键、路线、每句台词的触发、'
           '规则核对和人物认知，下次生成报告时自动并入这里和上面的每张图（人格“真人”）。</p>')
    if not hs:
        return '<p>还没有真人试玩记录。</p>' + how
    ai_sets = {p: [set(c["first"]) for c in b.by_p[p]] for p in AI if b.by_p.get(p)}
    ai_any = set().union(*[x for v in ai_sets.values() for x in v]) if ai_sets else set()
    ai_common = {i for i in b.cue_order if sum(i in x for v in ai_sets.values() for x in v) >= 0.5 * max(1, sum(len(v) for v in ai_sets.values()))}

    def jac(a, z):
        return len(a & z) / max(1, len(a | z))

    rows, details, videos = [], [], []
    for c in hs:
        d = c["data"]
        mine = set(c["first"])
        sim = sorted(((sum(jac(mine, x) for x in v) / len(v), p) for p, v in ai_sets.items()), reverse=True)
        like = "、".join(f"{ZH[p]} {v:.0%}" for v, p in sim[:2]) if sim else "—"
        bad = sum(1 for r in d.get("rules", []) if not r["ok"])
        trust = d.get("vars", {}).get("hale.trust", 0)
        try:
            rel = Path(__import__("os").path.relpath(c["dir"] / "human.timeline.md", out)).as_posix()
        except (ValueError, KeyError):
            rel = ""
        link = ('<a href="%s">剧情</a> · <a href="%s">时间线</a>' % (E(rel.replace(".timeline.md", ".story.md")), E(rel))) if rel else ""
        mp4 = c["dir"] / "human.mp4" if "dir" in c else None
        if mp4 is not None and mp4.exists():
            vrel = Path(__import__("os").path.relpath(mp4, out)).as_posix()
            link += ' · <a href="%s">录像</a>' % E(vrel)
            videos.append(f'<div class="vid"><b>{E(str(d.get("player") or c["seed"]))}</b> · {E(str(c.get("started", ""))[:16].replace("T", " "))}<br>'
                          f'<video controls preload="metadata" src="{E(vrel)}"></video></div>')
        rows.append(f'<tr class="p-human"><td>{E(str(d.get("player") or c.get("player") or c["seed"]))}</td><td>{E(str(c.get("started", ""))[:16].replace("T", " "))}</td>'
                    f'<td><code>{E(str(c.get("git", "?")))}</code>{" *" if c.get("dirty") else ""}</td><td class="n">{mmss(float(d.get("seconds", 0)))}</td>'
                    f'<td>{"✓ 出门" if d.get("end_phase") == "first_expedition" else "没出门"}</td><td class="n">{len(mine)}</td>'
                    f'<td class="n {"bad" if bad else ""}">{bad}</td><td class="n">{float(trust):+.0f}</td><td>{like}</td>'
                    f'<td>{link}</td></tr>')
        only = sorted(mine - ai_any)
        missed = [i for i in b.cue_order if i in ai_common and i not in mine]
        bits = []
        if only:
            bits.append("<b>AI 从没触发过、真人触发了：</b>" + "、".join(f"<code>{E(i)}</code>" for i in only) + "（驾驶员没覆盖到的玩法）")
        if missed:
            bits.append("<b>AI 过半局都触发、真人没触发：</b>" + "、".join(f"<code>{E(i)}</code>" for i in missed[:12]))
        cog = [r for r in d.get("cognition", []) if r["key"] in MILESTONES and r["to"] not in (False, 0, None)]
        if cog:
            bits.append("<b>认知形成顺序：</b>" + " → ".join(f"<code>{E(r['key'])}</code> {E(b.var_notes.get(r['key'], '').replace('宿主：', '')[:14])}（{mmss(float(r['t']))}）" for r in cog))
        if bits:
            details.append(f'<li><b>{E(str(c["seed"]))}</b><br>' + "<br>".join(bits) + "</li>")
    tbl = ('<table><tr><th>玩家</th><th>时间</th><th>提交</th><th>时长</th><th>结果</th><th>播过台词</th><th>规则违例</th><th>霍铎信任</th>'
           '<th>最像的人格（台词重合度）</th><th>记录</th></tr>' + "".join(rows) + "</table>")
    note = '<p class="note">提交后带 * 表示录制时工作区有未提交改动。台词重合度 = 两局播过的台词集合的交并比，对该人格所有局取平均。</p>'
    return tbl + note + "".join(videos) + (f'<ul class="auto">{"".join(details)}</ul>' if details else "") + how


def md_to_html(md: str) -> str:
    """Just enough Markdown for findings.md: headings, lists, tables, paragraphs, `code`, **bold**."""
    import re

    def inline(t):
        t = E(t)
        t = re.sub(r"`([^`]+)`", lambda m: f"<code>{m.group(1)}</code>", t)
        return re.sub(r"\*\*([^*]+)\*\*", lambda m: f"<b>{m.group(1)}</b>", t)
    out, lines, i = [], md.splitlines(), 0
    while i < len(lines):
        ln = lines[i]
        if ln.startswith("|"):
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                cells = [x.strip() for x in lines[i].strip().strip("|").split("|")]
                if not all(set(x) <= set("-: ") for x in cells):
                    rows.append(cells)
                i += 1
            out.append("<table>" + "".join("<tr>" + "".join(f"<{'th' if k == 0 else 'td'}>{inline(x)}</{'th' if k == 0 else 'td'}>" for x in r) + "</tr>"
                                            for k, r in enumerate(rows)) + "</table>")
            continue
        if ln.startswith("#"):
            lvl = min(4, len(ln) - len(ln.lstrip("#")) + 1)
            out.append(f"<h{lvl}>{inline(ln.lstrip('#').strip())}</h{lvl}>")
        elif ln.lstrip().startswith(("- ", "* ")):
            items = []
            while i < len(lines) and lines[i].lstrip().startswith(("- ", "* ")):
                items.append(f"<li>{inline(lines[i].lstrip()[2:])}</li>")
                i += 1
            out.append("<ul>" + "".join(items) + "</ul>")
            continue
        elif ln.strip():
            out.append(f"<p>{inline(ln)}</p>")
        i += 1
    return "".join(out)


CSS = """
body{margin:0;background:#f9f9f7;color:#0b0b0b;font:14px/1.55 system-ui,-apple-system,"Segoe UI","Microsoft YaHei",sans-serif}
main{max-width:1240px;margin:0 auto;padding:24px 28px 80px}
h1{font-size:24px;margin:0 0 4px}h2{font-size:19px;margin:38px 0 8px;padding-top:12px;border-top:1px solid #e1e0d9}h3{font-size:15px;margin:22px 0 6px}
.meta{color:#52514e;margin-bottom:16px}.note{color:#52514e;font-size:13px}.ok{color:#006300}
nav.toc{position:sticky;top:0;z-index:5;background:#f9f9f7ee;padding:8px 0;border-bottom:1px solid #e1e0d9;display:flex;flex-wrap:wrap;gap:6px 14px;align-items:center}
nav.toc a{color:#52514e;text-decoration:none;font-size:13px}nav.toc a:hover{color:#0b0b0b}
.filters{margin-left:auto;display:flex;gap:6px;flex-wrap:wrap}.filters label{font-size:12px;border:1px solid #e1e0d9;border-radius:12px;padding:1px 8px;cursor:pointer;background:#fcfcfb}
.tiles{display:grid;grid-template-columns:repeat(6,1fr);gap:10px;margin:14px 0}
.tile{background:#fcfcfb;border:1px solid rgba(11,11,11,.08);border-radius:10px;padding:10px 12px}
.tl{color:#52514e;font-size:12px}.tv{font-size:24px;font-weight:600;margin:2px 0}.ts{color:#898781;font-size:12px}
table{border-collapse:collapse;margin:8px 0 14px;background:#fcfcfb;font-size:13px}
th,td{border-bottom:1px solid #e1e0d9;padding:4px 9px;text-align:left;vertical-align:top}th{color:#52514e;font-weight:600;background:#f3f2ee}
td.n{text-align:right;font-variant-numeric:tabular-nums}td.bad{color:#d03b3b;font-weight:600}td.path{font-size:12px}
code{font:12px ui-monospace,Consolas,monospace;background:#f0efec;padding:0 3px;border-radius:3px}
.sw{display:inline-block;width:10px;height:10px;border-radius:2px;margin-right:5px;vertical-align:-1px}
.legend{display:flex;flex-wrap:wrap;gap:4px 16px;font-size:12px;color:#52514e;margin:6px 0}.legend span{display:inline-flex;align-items:center;gap:4px}
.chart{background:#fcfcfb;border:1px solid rgba(11,11,11,.08);border-radius:8px;display:block}
.chart .tick{font-size:10.5px;fill:#898781}.chart .lbl{font-size:11px;fill:#52514e}.chart .cell{font-size:9.5px}.chart .node{font-size:11px;fill:#0b0b0b}
.scroll{overflow-x:auto;margin:6px 0}
.grid3{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;margin:8px 0}
.routes{display:grid;grid-template-columns:repeat(2,1fr);gap:12px}.routes h3{margin:4px 0}.map{max-width:100%;height:auto}
.toggle button{font:inherit;font-size:12px;border:1px solid #c3c2b7;background:#fcfcfb;border-radius:12px;padding:1px 10px;margin-right:4px;cursor:pointer}
.toggle button.on{background:#0b0b0b;color:#fff;border-color:#0b0b0b}
#tip{position:fixed;pointer-events:none;background:#0b0b0b;color:#f0efec;font-size:12px;padding:6px 8px;border-radius:6px;white-space:pre-line;max-width:420px;display:none;z-index:9}
[data-tip]{cursor:default}[data-tip]:hover{stroke:#0b0b0b;stroke-width:1.5}
details summary{cursor:pointer;color:#52514e;margin:6px 0}
.vids{display:grid;grid-template-columns:repeat(2,1fr);gap:14px}.vid h3{margin:4px 0}.vid video{width:100%;border-radius:8px;background:#0b0b0b}
ul.auto li{margin:3px 0}.findings{background:#fcfcfb;border:1px solid rgba(11,11,11,.08);border-radius:10px;padding:4px 18px 10px}
"""

JS = """
const tip=document.getElementById('tip');
document.addEventListener('mousemove',e=>{const t=e.target.closest('[data-tip]');
 if(!t||!t.dataset.tip){tip.style.display='none';return}
 tip.textContent=t.dataset.tip;tip.style.display='block';
 const x=Math.min(e.clientX+14,innerWidth-tip.offsetWidth-8),y=Math.min(e.clientY+14,innerHeight-tip.offsetHeight-8);
 tip.style.left=x+'px';tip.style.top=y+'px'});
document.querySelectorAll('.filters input').forEach(cb=>cb.addEventListener('change',()=>{
 const css=[...document.querySelectorAll('.filters input')].filter(c=>!c.checked).map(c=>'.p-'+c.value+'{display:none}').join('');
 document.getElementById('pf').textContent=css}));
document.querySelectorAll('[data-flow]').forEach(btn=>btn.addEventListener('click',()=>{
 document.querySelectorAll('[data-flow]').forEach(b=>b.classList.toggle('on',b===btn));
 document.querySelectorAll('.flow').forEach(d=>d.style.display=d.classList.contains('flow-'+btn.dataset.flow)?'':'none')}));
document.querySelectorAll('[data-sw]').forEach(btn=>btn.addEventListener('click',()=>{
 document.querySelectorAll('[data-sw]').forEach(b=>b.classList.toggle('on',b===btn));
 document.querySelector('.sw-t').style.display=btn.dataset.sw==='t'?'':'none';
 document.querySelector('.sw-c').style.display=btn.dataset.sw==='c'?'':'none'}));
"""


def build(out: Path, cases: list[dict], out_rel: str) -> Path:
    b = Batch(cases)
    man = json.loads((out / "batch.json").read_text(encoding="utf-8")) if (out / "batch.json").exists() else {}
    stats = line_stats(b)
    findings = out / "findings.md"
    sections = [("overview", "总览", sec_overview(b, man)), ("auto", "自动结论", sec_auto(b, stats))]
    if findings.exists():
        sections.append(("findings", "分析结论", '<div class="findings">' + md_to_html(findings.read_text(encoding="utf-8")) + "</div>"))
    sections += [
        ("videos", "代表局录像", sec_videos(out)),
        ("players", "真人试玩记录", sec_players(b, out)),
        ("rules", "触发规则核对", sec_rules(b, out_rel)),
        ("checks", "期望检查", sec_checks(b)),
        ("timeline", "台词时间线", sec_swimlanes(b)),
        ("timing", "每句台词的触发时间", sec_line_timing(b, stats)),
        ("order", "台词先后顺序", sec_order(b, stats)),
        ("flow", "剧情流向", sec_flow(b, stats)),
        ("pacing", "字幕节奏", sec_pacing(b)),
        ("cognition", "人物认知变化", sec_cognition(b)),
        ("routes", "路线", sec_routes(b)),
        ("misc", "瞄准与未播台词", sec_aim_unplayed(b)),
    ]
    toc = "".join(f'<a href="#{k}">{t}</a>' for k, t, _ in sections)
    filt = '<span class="filters">' + "".join(
        f'<label><input type="checkbox" value="{p}" checked><i class="sw" style="background:{PCOL[p]}"></i>{ZH[p]}</label>' for p in b.personas) + "</span>"
    body = "".join(f'<section id="{k}"><h2>{t}</h2>{h}</section>' for k, t, h in sections)
    replay = (f'<section id="replay"><h2>复现某一局</h2><p>同一人格、种子和变种参数，开窗口录成 MP4（与评审录像同一套管线）：</p>'
              f'<pre><code>python tools/playtest/hall_batch.py replay {E(out_rel)} &lt;人格&gt; &lt;种子&gt;</code></pre>'
              f'<p>原始数据：<code>cases/&lt;人格&gt;-&lt;种子&gt;/&lt;人格&gt;.timeline.json</code>；表格：runs.csv · lines.csv · checks.csv · rules.csv · cognition.csv。</p></section>')
    doc = (f'<!doctype html><html lang="zh"><meta charset="utf-8"><meta name="viewport" content="width=device-width">'
           f'<title>公共大厅开场 · 批量试玩报告</title><style>{CSS}</style><style id="pf"></style><body><main>'
           f'<h1>公共大厅开场 · 无头批量试玩报告</h1>'
           f'<div class="meta">{len(cases)} 局 · {len(b.personas)} 种人格 · 种子 {E(_seed_span(man))} · '
           f'{"每个种子一个习惯变种" if man.get("vary", True) else "人格参数不变"} · 提交 {E(man.get("git", "?"))} · {E(man.get("started", ""))} · '
           f'只算物理不渲染（--headless --fixed-fps 60），用真实键鼠输入'
           + '</div>' + (f'<details><summary>开跑时工作区有 {len(man["dirty"])} 个文件未提交（结果也依赖它们）</summary><p class="note">{E("、".join(man["dirty"]))}</p></details>' if man.get("dirty") else "")
           + f'<nav class="toc">{toc}{filt}</nav>{body}{replay}</main><div id="tip"></div><script>{JS}</script></body></html>')
    path = out / "report.html"
    path.write_text(doc, encoding="utf-8")
    # cognition table for spreadsheets
    import csv
    with (out / "cognition.csv").open("w", newline="", encoding="utf-8-sig") as f:
        w = csv.writer(f)
        w.writerow(["persona", "seed", "t", "clock", "key", "note", "from", "to", "cause"])
        for c in b.cases:
            for r in c["data"].get("cognition", []):
                w.writerow([c["persona"], c["seed"], r["t"], hhmm(float(r["clock"])), r["key"], b.var_notes.get(r["key"], ""), r["from"], r["to"], r.get("cause", "")])
    return path


def _seed_span(man: dict) -> str:
    s = man.get("seeds", [])
    if not s:
        return "?"
    return f"{min(s)}–{max(s)}（{len(s)} 个）" if len(s) > 1 else str(s[0])
