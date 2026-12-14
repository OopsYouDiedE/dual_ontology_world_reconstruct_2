"""Audit the editorial selection without importing Godot or touching old proofs."""

import csv
import datetime as dt
import json
import re
from collections import Counter
from pathlib import Path

PRESS = Path(__file__).resolve().parents[2] / "docs" / "newspaper"
BASE = PRESS / "代表期"
CUT = "1922-04-19"


def read(path):
    return path.read_text(encoding="utf-8-sig")


def check_links(path, text):
    for target in re.findall(r"\]\(([^)\n]+)\)", text):
        if not target.startswith(("https://", "http://", "#")):
            assert (path.parent / target.split("#")[0]).is_file(), (path, target)


def check_cadence(code, day, first):
    """Return the expected serial of a debate title from its first issue."""
    months = 12 * (day.year - first.year) + day.month - first.month
    span = (day - first).days
    if code in ("NP-43", "NP-49", "NP-52"):
        step = 14 if code == "NP-49" else 7
        assert span % step == 0, (code, day)
        return 1 + span // step
    if code == "NP-44":
        return 1 + 3 * months + (5, 15, 25).index(day.day)
    if code == "NP-46":
        return 1 + 2 * months + (1, 15).index(day.day)
    assert day.day == first.day, (code, day)
    if code in ("NP-40", "NP-51"):
        assert months % 3 == 0, (code, day)
        return 1 + months // 3
    return 1 + months


def test_press_plan():
    rows = list(csv.DictReader(read(BASE / "逐期总表.csv").splitlines()))
    designs = json.loads(read(BASE / "版式参数.json"))
    codes = {f"NP-{i:02}" for i in range(1, 53)} | {"SP-01"}
    assert len(designs) == 53 and {a["code"] for a in designs} == codes
    assert len(rows) == 850 and {r["刊号"] for r in rows} == codes
    for field in ("档号", "题纲", "主标题"):
        assert len({r[field] for r in rows}) == len(rows), field
    assert Counter(r["稿别"] for r in rows) == {"存本": 85, "剧情": 4, "校样": 1, "新拟": 760}
    assert len({r["分区"] for r in rows}) == 21
    assert sum(4 < len(r["刊日"]) and r["刊日"] <= CUT for r in rows) == 641
    originals = csv.DictReader(read(PRESS / "审计/完整期次清单.csv").splitlines())
    assert {(r["刊号"], r["刊日"]) for r in rows if r["稿别"] == "存本"} == {
        (s["press_id"], s["date_iso"]) for s in originals
    }
    master = read(BASE / "README.md")
    regional = read(BASE / "地域索引.md")
    for path in (BASE / "README.md", BASE / "地域索引.md", BASE / "排印规范.md", PRESS / "思想与社会论战.md"):
        check_links(path, read(path))

    debate_count = 0
    for design in designs:
        code = design["code"]
        name = design["name"]
        debate = code.startswith("NP-") and code >= "NP-39"
        selected = [r for r in rows if r["刊号"] == code]
        if debate:
            debate_count += len(selected)
        folder = PRESS / name if debate else BASE / f"{code}_{name}"
        issues = folder / "题纲" if debate else folder
        catalog = read(folder / "README.md")
        check_links(folder / "README.md", catalog)
        assert {p.stem for p in issues.glob("[0-9]*.md")} == {r["刊日"] for r in selected}, code
        assert f"]({(folder / 'README.md').relative_to(BASE if not debate else PRESS).as_posix()})" in master or (
            debate and f"](../{name}/README.md)" in master
        ), code
        assert f"| {len(selected)} |" in next(line for line in master.splitlines() if line.startswith(f"| {code} |"))
        assert design["part"] in catalog and design["ads"] in catalog
        assert design["w"] > 2 * design["margin"] + (design["cols"] - 1) * design["gap"]
        assert 0 < design["read"] <= design["pages"] and 1 <= min(design["slots"]) <= max(design["slots"]) <= design["pages"]
        assert design["mast"] > design["lead"] > design["deck"] >= design["section"] > design["body"] >= design["note"] > 0
        assert (design["ad"] == 0) == (design["advert"] == 0)
        seen = set()
        for row in selected:
            date = row["刊日"]
            key = row["档号"]
            assert key == code + "@" + date and row["刊名"] == name, key
            path = BASE / row["题纲"]
            assert path.resolve() == (issues / f"{date}.md").resolve(), key
            text = read(path)
            check_links(path, text)
            assert f"({row['题纲']})" in regional and f"{date}.md)" in catalog, key
            assert key in text and text.count("## 排印签") == 1, key
            assert row["主标题"] in catalog and "\n## " + row["主标题"] + "\n" in text, key
            assert row["副题或提要"] and "\n> " + row["副题或提要"] + "\n" in text, key
            subs = [row["分题" + i] for i in "一二三四" if row["分题" + i]]
            assert len(subs) >= 2 and re.findall("^### (.+)$", text, re.M) == subs, key
            slots = list(map(int, row["主副题及分题面次"].split("/")))
            pages = int(row["原刊拟排面数"])
            assert len(slots) == 1 + len(subs) and all(1 <= s <= pages for s in slots), key
            assert 1 <= int(row["游戏建议面数"]) <= pages, key
            for label, field in zip(("刊额", "主标", "副题", "分题", "正文"), ("mast", "lead", "deck", "section", "body")):
                assert f"{label} {design[field]} pt" in text, key
            if len(date) == 4:
                assert key == "NP-14@1922" and row["阶段"] == "月日待考"
                continue
            day = dt.date.fromisoformat(date)
            assert "星期" + "一二三四五六日"[day.weekday()] in text, key
            serial = row["刊载或拟排期号"]
            if serial:
                assert serial not in seen, key
                seen.add(serial)
            if debate:
                number = check_cadence(code, day, dt.date.fromisoformat(selected[0]["刊日"]))
                assert serial == f"总第{number}期" and f"| {date} | {number} |" in catalog, key
    assert debate_count == 190


if __name__ == "__main__":
    test_press_plan()
    print("Press selection OK: 53 titles, 850 outlines, 85 originals, 190 debate issues.")
