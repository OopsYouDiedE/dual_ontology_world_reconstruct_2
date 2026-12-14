"""Reconcile all source copy with both outputs, independently of page boundaries."""
import csv
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/press"))
from typeset import PLAN, build


def plain(blocks):
    return "".join(b if isinstance(b, str) else "".join("".join(r) for r in b) for b in blocks)


def main():
    profiles = {p["code"]: p for p in json.loads((PLAN / "版式参数.json").read_text("utf-8"))}
    issues, pages, tables = set(), 0, 0
    with (PLAN / "逐期总表.csv").open(encoding="utf-8-sig", newline="") as stream:
        for row in csv.DictReader(stream):
            if row["稿别"] not in ("新拟", "校样"):
                continue
            key = row["档号"]
            assert key not in issues
            issues.add(key)
            issue, sections = build(row, profiles[row["刊号"]])
            raw = (PLAN / row["题纲"]).read_text("utf-8").split("\n---\n")[0].split("\n## ", 1)[1]
            raw = re.sub(r"(?m)^\|[ |:\-]+\|\s*$", "", raw)
            raw = re.sub(r"(?m)^(?:### |>)|\s|\||\*\*|`", "", raw)
            proof = sections[0]["title"] + issue["front_page"]["subhead"] + plain(sections[0]["blocks"])
            proof += "".join(s["title"] + plain(s["blocks"]) for s in sections[1:])
            assert raw == re.sub(r"\s", "", proof), key
            reading = [entry["selection"] for entry in [issue["front_page"], *issue["body_sections"]]]
            assert plain([b for p in reading for b in p["blocks"]]) == plain(
                [b for s in sections for b in s["blocks"]]), key
            for page in reading:
                assert page["blocks"] and page["folio"] > 0
                for b in page["blocks"]:
                    if isinstance(b, list):
                        assert all(len(r) == len(b[0]) for r in b)
                        tables += 1
            pages += len(reading)
    assert len(issues) == 761 and tables == 421
    print(f"Press copy OK: {len(issues)} issues, {pages} reading pages, {tables} tables")


if __name__ == "__main__":
    main()
