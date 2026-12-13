"""Build offline reading copy from the inventory. No downloads or changes to archive issues."""
import csv
import json
import re
from html import unescape
from html.parser import HTMLParser
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
PRESS = HERE.parents[1]
WORLD = PRESS.parent / "worldbuilding_eastern_empire_v2"


def table(name):
    with (HERE.parent / name).open(encoding="utf-8-sig", newline="") as fp:
        return list(csv.DictReader(fp))


def read(path):
    return path.read_text(encoding="utf-8-sig")


class Copy(HTMLParser):
    def __init__(self, source):
        super().__init__()
        self.lines = []
        self.images = []
        self.feed(re.sub(r"<(script|style|svg|rt)\b[^>]*>.*?</\1>", "", source.split("<body", 1)[1], flags=re.S))

    def handle_starttag(self, tag, attrs):
        if tag == "img" and dict(attrs).get("src"):
            self.images.append(dict(attrs)["src"].removeprefix("./"))

    def handle_data(self, data):
        line = " ".join(data.split())
        if line and not line.startswith(">"):
            self.lines.append(line)


def originals():
    refs = {}
    for line in read(next(WORLD.glob("10_*md"))).splitlines():
        if match := re.match(r"^\| .(NP-\d\d). \|", line):
            refs.setdefault(match[1], line.split("|")[4].strip().replace("*", ""))
    for line in read(next(PRESS.glob("*blueprint*.md"))).splitlines():
        if "原型：" in line and (match := re.search(r"(NP|SP)-\d\d", line)):
            code = match[0]
            ref = line.split("原型：")[1].split("。")[0].replace("*", "")
            refs[code] = " · ".join(filter(None, (ref, refs.get(code))))
    return refs


def extract(issue):
    path = ROOT / issue["zh_html_path"]
    raw = read(path)
    copy = Copy(raw)
    lines = [s for s in copy.lines if re.search("[一-龥]", s)]
    articles = list(dict.fromkeys(s for s in lines if len(s) >= 52 and "原型" not in s))
    code = issue["press_id"]
    record = dict(date=issue["date_iso"], issue=issue["issue_designation"], theme=issue["central_theme"],
                  archive="../../" + path.relative_to(PRESS).as_posix(),
                  stock=re.search('data-stock="([^"]+)"', raw)[1])
    if code in {"NP-01","NP-03","NP-04","NP-05","NP-06","NP-07","NP-08","NP-09",
                "NP-10","NP-17","NP-21","NP-23","NP-24","NP-25","NP-26","NP-27",
                "NP-28","NP-29","NP-32","NP-33","NP-35","NP-36"}:
        record["text"] = articles[:{"NP-32": 6, "NP-17": 23, "NP-23": 10, "NP-29": 10}.get(code)]
    if code == "NP-09":
        record["heads"] = [s for s in lines if re.match("[一二三四]、", s)][:4]
    if code in {"NP-10", "NP-24", "NP-25", "NP-26", "NP-27", "NP-28"}:
        rows = []
        for tr in re.findall(r"<tr\b[^>]*>(.*?)</tr>", raw, re.S):
            row = ["".join(unescape(re.sub("<[^>]*>", "", t)).split())
                   for t in re.findall(r"<t[hd]\b[^>]*>(.*?)</t[hd]>", tr, re.S)]
            if len(row) < 4 or max(map(len, row)) > 24:
                if rows:
                    break
                continue
            if rows and len(row) != len(rows[0]):
                break
            rows.append(row)
        record["text"] = articles[:10]
        record["prices"] = rows[:11]
        assert len(rows) >= 3, code
    if copy.images:
        for image in copy.images:
            if not (path.parent / image).is_file():
                raise FileNotFoundError(image)
        record["art"] = [Path(image).parts for image in copy.images]
    return record


def special(code):
    if code == "NP-14":
        return dict(date="1922", issue="會務摘錄", theme="格物靈學與測微紀事", stock="restricted",
                    heads=["測微記錄之校讎", "論感應與記憶", "學會通信", "附錄　觀測者須知"],
                    text=["凡諸地通信所載感應之事，務將日晷、地點、在座人數逐款鈔明。記者與見者各書一紙，封而後合，毋令聞者之語先入。其記時所據鐘表、校正之日，亦請附記。"],
                    basis="據設定集第二章另擬會務校樣，未編期號")
    raw = read(ROOT / "framework/documents/NewspaperCatalog.gd").split('"issue_id": ISSUE_DELAYED_GAZETTE_094,')[1]
    fields = re.findall(r'"(headline|subhead|motto|lead)": "([^"]+)"', raw)
    front = dict(fields[:4])
    return dict(date="1922-07-19", issue="第九十四號", theme="十七秒落差", stock="restricted",
                heads=[front["motto"]], text=[front[k] for k in ("headline","subhead","lead")],
                basis="取自遊戲第九十四號頭版，據線裝本設定試排")


def build():
    editions = {row["press_id"]: row for row in table("完整期次清单.csv")
                if row["nearest_issue_in_title_to_1922_04_19"] == "yes"}
    refs = originals()
    schema = read(ROOT / "framework/documents/EmpireSystemSchema.gd")
    names = dict(re.findall(r'"code": "((?:NP|SP)-\d+)"[^{}]*?"foreign_title": "([^"]+)"', schema))
    records = {}
    for row in table("逐刊版型及商业建议.csv"):
        key = row["code"]
        content = extract(editions[key]) if key in editions else special(key)
        records[key] = dict(name=row["title"], foreign=names[key].split(" / "), references=refs.get(key, "總綱未指定單一原刊"), **content)
    flowers = PRESS / "东方画报" / "assets" / "np22-055-ju-lian-insects-and-flowers-1865.jpg"
    assert flowers.is_file()
    records["NP-22"]["art"].append(flowers.relative_to(flowers.parent.parent).parts)
    assert len(records) == 39 and len(editions) == 37
    data = json.dumps(records, ensure_ascii=False, indent=2)
    (HERE / "copy.js").write_text("// Generated by build.py from local archive texts.\nconst editions = " + data + ";\n",
                                  encoding="utf-8", newline="\n")


if __name__ == "__main__":
    build()
