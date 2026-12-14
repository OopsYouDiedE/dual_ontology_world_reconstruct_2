"""Build offline press proofs and optional Godot reading pages from the dated archive."""
import argparse
import csv
import json
import os
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PLAN = ROOT / "docs/newspaper/代表期"
OUTPUT = ROOT / "artifacts/press"


def parse(row):
    source = (PLAN / row["题纲"]).read_text("utf-8")
    article, boundary, _ = source.partition("\n---\n")
    if not boundary:
        raise ValueError(f"{row['档号']} 缺少编选分隔线")
    lines = [line.strip() for line in article.split("\n## ", 1)[1].splitlines() if line.strip()]
    title, deck = lines[:2]
    slots = [int(n) for n in row["主副题及分题面次"].split("/")]
    sections = [{"title": title, "folio": slots[0], "blocks": []}]
    for line in lines[2:]:
        line = line.replace("**", "").replace("`", "")
        blocks = sections[-1]["blocks"]
        if line.startswith("### "):
            sections.append({"title": line[4:], "folio": slots[len(sections)], "blocks": []})
        elif line.startswith("|"):
            cells = [c.strip() for c in line.strip("|").split("|")]
            if all(re.fullmatch(":?-+:?", c) for c in cells):
                continue
            if not blocks or not isinstance(blocks[-1], list):
                blocks.append([])
            blocks[-1].append(cells)
        else:
            if line != ">":
                blocks.append(line.removeprefix("> "))
    if len(slots) != len(sections) or not deck.startswith(">") or not all(s["blocks"] for s in sections):
        raise ValueError(f"{row['档号']} 题文或面次不完整")
    return deck.lstrip("> "), sections


def weight(block):
    return len(block) if isinstance(block, str) else sum(len(c) for r in block for c in r)


def reading_pages(sections, limit):
    # Preserve tables, paragraphs and original folios. Long paragraphs prefer sentence breaks.
    for section in sections:
        page = []
        used = 0
        for block in section["blocks"]:
            pieces = []
            while isinstance(block, str) and len(block) > limit:
                end = max(block.rfind(c, 0, limit) for c in "。！？；")
                if end < limit // 2:
                    end = max(block.rfind(c, 0, limit) for c in "，、： ")
                if end < limit // 2:
                    break
                pieces.append(block[:end + 1])
                block = block[end + 1:]
            for piece in [*pieces, block]:
                if page and used + weight(piece) > limit:
                    yield {**section, "blocks": page}
                    page, used = [], 0
                page.append(piece)
                used += weight(piece)
        if page:
            yield {**section, "blocks": page}


def build(row, profile):
    deck, sections = parse(row)
    suggested = int(row["游戏建议面数"])
    pages = list(reading_pages(sections, profile["limit"]))
    number = re.search(r"第(\d+)[期号]", row["刊载或拟排期号"])
    return {
        "issue_id": row["档号"], "press_code": row["刊号"], "title": row["刊名"],
        "publish_date": row["刊日"], "edition_code": "选读",
        "issue_number": int(number[1]) if number else 1,
        "front_page": {"headline": sections[0]["title"], "subhead": deck,
                       "lead": next((b for b in sections[0]["blocks"] if isinstance(b, str)), deck),
                       "selection": pages[0]},
        "body_sections": [{"section_title": p["title"], "column_count": 1,
                           "selection": p} for p in pages[1:]],
        "suggested_pages": suggested,
    }, sections


def generate(out, selected=None):
    profiles = {p["code"]: p for p in json.loads((PLAN / "版式参数.json").read_text("utf-8"))}
    out.mkdir(parents=True, exist_ok=True)
    (out / ".gdignore").touch()
    proofs = []
    with (PLAN / "逐期总表.csv").open(encoding="utf-8-sig", newline="") as stream:
        for row in csv.DictReader(stream):
            if row["稿别"] not in ("新拟", "校样") or selected and row["档号"] != selected:
                continue
            issue, sections = build(row, profiles[row["刊号"]])
            key = row["档号"]
            (out / f"{key}.json").write_text(json.dumps(issue, ensure_ascii=False), "utf-8")
            proofs.append(dict(id=key, code=row["刊号"], date=row["刊日"],
                               deck=issue["front_page"]["subhead"], sections=sections))
    if not proofs:
        raise ValueError(f"无全文稿件 {selected}")
    template = Path(__file__).with_name("proof.html").read_text("utf-8")
    fonts = Path(os.path.relpath(PLAN.parent / "fonts/1922_fonts.css", out)).as_posix()
    data = json.dumps([profiles, proofs], ensure_ascii=False).replace("<", r"\u003c")
    (out / "index.html").write_text(template.replace("../../docs/newspaper/fonts/1922_fonts.css", fonts).replace("__ARCHIVE__", data), "utf-8")
    print(f"{len(proofs)} issues -> {out / 'index.html'}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--issue", help="只排一份，例如 NP-20@1922-04-19")
    parser.add_argument("--out", type=Path, default=OUTPUT)
    args = parser.parse_args()
    generate(args.out, args.issue)
