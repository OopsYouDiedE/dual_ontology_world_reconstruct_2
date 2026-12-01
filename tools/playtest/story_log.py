"""Plain story log of one playtest run: what the player did and every line, in order, in Chinese.

No timestamps and no cue ids — read it like a script. Lines that were queued but never made it to
the screen (cut off by the next action) are kept and marked. Written next to the timeline as
`<persona>.story.md`; `hall_batch.py play`, `videos` and `report` call it.

    python tools/playtest/story_log.py <timeline.json> [...]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ACT = {
    "event": {"wake": "醒来", "door_try": "推北门", "timing_fail": "测摆没按准", "timing_success": "测满三拍"},
    "interact": {"hale": "和那人说话", "lamp": "拿起提灯", "log": "翻值班书案", "neighbor_bed": "伸手摸隔壁的床",
                 "north_gate": "查看北门", "pendulum": "到傅科摆前", "rules": "翻开守则", "watch": "拿起怀表",
                 "watch_check": "看怀表"},
    "gaze": {"beds": "看那排床", "desk": "看值班书案", "high_window": "望向高窗", "lamp": "看提灯",
             "neighbor_bed": "看隔壁的床", "north_gate": "看北门", "pendulum": "看傅科摆", "pendulum_far": "远远看见傅科摆",
             "refectory": "看餐厅长桌", "rules": "看守则", "stool": "看床头柜", "vault": "抬头看拱顶",
             "vault_pivot": "抬头看摆锤悬点"},
    "enter": {"left_wing": "走出侧廊", "nave": "走进中殿"},
}
SPEAKER = {"thought": "心声", "player": "我", "hale": "霍铎"}
STATES = ("北门", "关闭窗口", "离开大厅")


def action(trigger: str, passive: bool) -> str:
    kind, _, what = (trigger or "").partition(" ")
    # Gaze and entering an area count as the player's doing even when the cue is passive.
    if kind not in ACT or (passive and kind not in ("gaze", "enter")):
        return ""
    return ACT[kind].get(what, "")


def _match_post(posts: list[dict], used: set[int], cue_id: str, t_val: float) -> dict | None:
    best_idx, best_dt = -1, 0.03
    for i, p in enumerate(posts):
        if i in used or p.get("id") != cue_id:
            continue
        dt = abs(float(p.get("t", -999.0)) - t_val)
        if dt < best_dt:
            best_dt = dt
            best_idx = i
    if best_idx >= 0:
        used.add(best_idx)
        return posts[best_idx]
    return None


def story(data: dict) -> str:
    posts = data.get("posts", [])
    used_posts: set[int] = set()
    labels: dict[str, str] = {}
    for e in data.get("entries", []):
        if e.get("kind") == "shown" and "：" in e.get("text", "") and e.get("id"):
            labels.setdefault(e["id"], e["text"].split("：", 1)[0])
    who = data.get("persona_zh") or data.get("persona", "")
    if data.get("player"):
        who = f"{who}（{data['player']}）" if who else str(data["player"])
    out = [f"# 剧情记录 · {who}", "",
           "结果：" + ("推开北门，离开大厅" if data.get("end_phase") == "first_expedition" else "没有离开大厅"), ""]
    last_act, last_hale, n = "", "那人", 0
    for e in data.get("entries", []):
        k = e.get("kind")
        if k == "state" and any(s in e.get("text", "") for s in STATES):
            out.append(f"〔{e['text']}〕")
            last_act = ""
        if k != "post":
            continue
        a = action(e.get("trigger", ""), bool(e.get("passive")))
        if a == "和那人说话" and last_hale != "那人":
            a = f"和{last_hale}说话"
        if a and a != last_act and not e.get("trigger", "").startswith(("choice", "after")):
            out.append(f"〔{a}〕")
        last_act = a or last_act
        matched = _match_post(posts, used_posts, e.get("id", ""), float(e.get("t", -999.0)))
        by = matched.get("by", "") if matched else ""
        name = labels.get(e["id"]) or (last_hale if by == "hale" else SPEAKER.get(by, ""))
        if by == "hale" and e["id"] in labels:
            last_hale = labels[e["id"]]
        if matched is not None and "status" in matched:
            seen = matched["status"] == "shown"
        elif matched is not None:
            seen = bool(matched.get("shown"))
        else:
            seen = e["id"] in labels
        n += 1
        out.append(f"{n}. {name}：{e.get('line', '')}" + ("" if seen else "　*（没来得及显示）*"))
    return "\n".join(out) + "\n"


def write(timeline: Path) -> Path:
    data = json.loads(Path(timeline).read_text(encoding="utf-8"))
    path = Path(timeline).with_name(Path(timeline).name.replace(".timeline.json", ".story.md"))
    path.write_text(story(data), encoding="utf-8-sig")  # BOM: browsers open the linked .md as UTF-8
    return path


if __name__ == "__main__":
    for arg in sys.argv[1:]:
        print(write(Path(arg)))
