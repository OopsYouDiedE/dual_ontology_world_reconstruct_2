"""Retention report (and optional pruning) for the git-ignored ``artifacts/`` tree.

Default is a **dry run**: the tree is scanned, nothing is touched, and a report is
written to ``<root>/.runtime/artifacts_retention/report.{md,json}``.

What becomes a deletion candidate
---------------------------------
* **Old copies in a series.**  Every top-level folder of ``artifacts/`` is a
  *category* (``acceptance``, ``evaluation`` ...); its children are *units*.
  ``evaluation/runs`` is a nested category.  A top-level entry whose own name is
  versioned (``review-bundle-20261114-terra``) is a unit of the ``(root)``
  category.  A unit's *series* is its name with version markers removed:
  ``-vN``, git-like hashes (``-1fadfd1``), dates / timestamps
  (``-20261116``, ``-20261117-124938``, ``-20261116t153849``).  Per
  ``category + series`` the newest ``--keep`` units (default 2) are kept, the rest
  are candidates.  Unversioned names are never grouped and never pruned.
  Evaluation runs (``launch.json`` with a ``profile``) form one series per
  profile / scenario.  For ``-<hash>`` series whose hashes resolve in the repo's
  git history, the newest ``--keep`` by commit time are kept as well.
* **Residue** anywhere in the tree: recursively empty folders, folders holding
  nothing but residue, ``*.corrupt`` /
  ``*.previous`` / ``*.tmp`` files, ``previous/`` ``corrupt/`` ``tmp/`` folders and
  ``xdg/`` sandboxes (per-run Godot user data and caches).

Deleting requires ``--apply --confirm <plan hash>``; the hash is printed in the
report and is recomputed from a fresh scan, so any change to the tree since the
report (or a different ``--keep``) refuses the deletion.

Run with ``python -I tools/repo/artifacts_retention.py [--root PATH] [--keep N]``.
"""
from __future__ import annotations

import argparse
import datetime as _dt
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from dataclasses import asdict, dataclass, field
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_KEEP = 2
NESTED_CONTAINERS = ("evaluation/runs",)
SCRATCH_DIRS = {"previous", "corrupt", "tmp"}
SANDBOX_DIRS = {"xdg"}
RESIDUE_FILE = re.compile(r"\.(corrupt|previous|tmp)([.-]\d+)?$", re.IGNORECASE)

_VERSION = re.compile(r"^v(\d+)$", re.IGNORECASE)
_DATE = re.compile(r"^(20\d{6})(?:t(\d{4,6}))?$", re.IGNORECASE)
_TIME = re.compile(r"^\d{4,6}$")
_HASH = re.compile(r"^[0-9a-f]{7,40}$", re.IGNORECASE)


# --------------------------------------------------------------------------- naming

@dataclass
class SeriesName:
    series: str
    versioned: bool
    date: str = ""
    version: int = -1
    commit: str = ""


def parse_name(name: str, is_dir: bool) -> SeriesName:
    """Split ``name`` into a series key and its version markers."""
    stem, ext = name, ""
    if not is_dir:
        # Keep multi-part archive extensions with the series: ``x.tar.gz``.
        match = re.match(r"^(.*?)((?:\.[A-Za-z][A-Za-z0-9]{0,7})+)$", name)
        if match and match.group(1):
            stem, ext = match.group(1), match.group(2).lower()
    tokens = stem.split("-")
    kept: list[str] = []
    date, version, commit, versioned, prev_date = "", -1, "", False, False
    for token in tokens:
        low = token.lower()
        if _VERSION.match(low):
            version = int(_VERSION.match(low).group(1))
            versioned, prev_date = True, False
            continue
        dm = _DATE.match(low)
        if dm:
            # Sortable stamp YYYYMMDDhhmmss; a time token right after the date refines it.
            date = date or dm.group(1) + (dm.group(2) or "").ljust(6, "0")
            versioned, prev_date = True, not dm.group(2)
            continue
        if prev_date and _TIME.match(low):
            if date.endswith("000000"):
                date = date[:8] + low.ljust(6, "0")
            prev_date = False
            continue
        if _HASH.match(low) and any(ch.isdigit() for ch in low):
            commit = commit or low
            versioned, prev_date = True, False
            continue
        prev_date = False
        kept.append(token)
    series = "-".join(t for t in kept if t) or "(dated)"
    return SeriesName(series + ext, versioned, date, version, commit)


def run_profile(unit: Path) -> str:
    """Evaluation runs share one name pattern; their ``launch.json`` says what they ran."""
    try:
        data = json.loads((unit / "launch.json").read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return ""
    if not isinstance(data, dict) or not data.get("profile"):
        return ""
    profile = str(data["profile"])
    scenario = data.get("scenario_path")
    if scenario:
        profile += ":" + re.split(r"[\\/]", str(scenario))[-1].rsplit(".", 1)[0]
    return profile


def commit_times(repo: Path | None, commits: set[str]) -> dict[str, int]:
    """Commit time of each abbreviated hash that resolves in ``repo`` (others omitted)."""
    out: dict[str, int] = {}
    if repo is None or not commits:
        return out
    for commit in sorted(commits):
        try:
            res = subprocess.run(["git", "-C", str(repo), "show", "-s", "--format=%ct", commit + "^{commit}"],
                                 capture_output=True, text=True, timeout=20)
        except (OSError, subprocess.SubprocessError):
            return {}
        if res.returncode == 0 and res.stdout.strip().isdigit():
            out[commit] = int(res.stdout.strip())
    return out


# --------------------------------------------------------------------------- scanning

def _fs(path: Path) -> str:
    """OS path; on Windows use the extended prefix so >260-char paths work."""
    text = str(path.resolve())
    if os.name == "nt" and not text.startswith("\\\\?\\"):
        text = "\\\\?\\" + text
    return text


@dataclass
class Stat:
    files: int = 0
    bytes: int = 0
    mtime: float = 0.0
    junk: int = 0      # files that are residue themselves (or sit in a sandbox / scratch folder)


class Tree:
    """Recursive file counts / sizes / newest mtime for every folder under ``base``."""

    def __init__(self, base: Path):
        self.base = base
        self.dirs: dict[str, Stat] = {}
        self.children: dict[str, list[tuple[str, bool]]] = {}
        self.file_stats: dict[str, Stat] = {}
        self._walk("", False)

    def _walk(self, rel: str, in_junk: bool) -> Stat:
        total = Stat()
        entries: list[tuple[str, bool]] = []
        full = self.base / rel if rel else self.base
        with os.scandir(_fs(full)) as it:
            for entry in sorted(it, key=lambda e: e.name):
                child = f"{rel}/{entry.name}" if rel else entry.name
                if entry.is_dir(follow_symlinks=False):
                    entries.append((entry.name, True))
                    low = entry.name.lower()
                    sub = self._walk(child, in_junk or low in SANDBOX_DIRS or low in SCRATCH_DIRS)
                else:
                    entries.append((entry.name, False))
                    st = entry.stat(follow_symlinks=False)
                    junk = in_junk or bool(RESIDUE_FILE.search(entry.name))
                    sub = Stat(1, st.st_size, st.st_mtime, int(junk))
                    self.file_stats[child] = sub
                total.files += sub.files
                total.bytes += sub.bytes
                total.junk += sub.junk
                total.mtime = max(total.mtime, sub.mtime)
        if total.files == 0:  # empty folder: fall back to its own time
            try:
                total.mtime = os.stat(_fs(full)).st_mtime
            except OSError:
                pass
        self.dirs[rel] = total
        self.children[rel] = entries
        return total

    def stat(self, rel: str) -> Stat:
        return self.dirs.get(rel) or self.file_stats[rel]


# --------------------------------------------------------------------------- planning

@dataclass
class Item:
    kind: str          # series | empty-dir | residue-only-dir | residue-file | scratch-dir | xdg-sandbox
    path: str          # relative to the artifacts folder, "/" separated
    is_dir: bool
    category: str
    files: int
    bytes: int
    reason: str
    series: str = ""


@dataclass
class SeriesInfo:
    category: str
    series: str
    members: list[str]
    kept: list[str]
    candidates: list[str]


@dataclass
class Plan:
    artifacts: str
    keep: int
    items: list[Item] = field(default_factory=list)
    series: list[SeriesInfo] = field(default_factory=list)
    scanned_files: int = 0
    scanned_bytes: int = 0
    plan_hash: str = ""


def _category_of(rel: str) -> str:
    for nested in NESTED_CONTAINERS:
        if rel.startswith(nested + "/"):
            return nested
    return rel.split("/", 1)[0] if "/" in rel else "(root)"


def _units(tree: Tree, containers: tuple[str, ...]) -> dict[str, list[tuple[str, bool]]]:
    """category -> [(relpath, is_dir)] for every grouping unit."""
    out: dict[str, list[tuple[str, bool]]] = {}
    for name, is_dir in tree.children[""]:
        if is_dir and not parse_name(name, True).versioned:
            continue  # a plain category folder: its children are the units
        out.setdefault("(root)", []).append((name, is_dir))
    for name, is_dir in tree.children[""]:
        if not is_dir or parse_name(name, True).versioned:
            continue
        for child, child_dir in tree.children[name]:
            rel = f"{name}/{child}"
            if child_dir and rel in containers:
                continue
            out.setdefault(name, []).append((rel, child_dir))
    for container in containers:
        if container not in tree.children:
            continue
        for child, child_dir in tree.children[container]:
            out.setdefault(container, []).append((f"{container}/{child}", child_dir))
    return out


def _fmt_size(n: float) -> str:
    for unit in ("B", "KB", "MB", "GB"):
        if n < 1024 or unit == "GB":
            return f"{n:.0f} {unit}" if unit == "B" else f"{n:.1f} {unit}"
        n /= 1024
    return f"{n:.1f} GB"


def build_plan(artifacts: Path, keep: int = DEFAULT_KEEP,
               containers: tuple[str, ...] = NESTED_CONTAINERS, repo: Path | None = None) -> Plan:
    """Scan ``artifacts`` and list what may go.  ``repo`` (a git checkout) lets
    ``-<hash>`` series be ordered by commit time as well as by artifact time."""
    if keep < 1:
        raise ValueError("--keep must be at least 1")
    artifacts = artifacts.resolve()
    tree = Tree(artifacts)
    plan = Plan(str(artifacts), keep, scanned_files=tree.dirs[""].files,
                scanned_bytes=tree.dirs[""].bytes)

    # 1. series pruning --------------------------------------------------------
    groups: dict[tuple[str, str], list[tuple[str, bool, SeriesName]]] = {}
    for category, units in sorted(_units(tree, containers).items()):
        for rel, is_dir in units:
            parsed = parse_name(rel.rsplit("/", 1)[-1], is_dir)
            if not parsed.versioned:
                continue
            series = parsed.series
            profile = run_profile(artifacts / rel) if is_dir else ""
            if profile:
                series += f"[{profile}]"
            groups.setdefault((category, series + ("/" if is_dir else "")), []).append((rel, is_dir, parsed))
    times = commit_times(repo, {m[2].commit for ms in groups.values() for m in ms
                                if m[2].commit and not m[2].date})

    for (category, key), members in sorted(groups.items()):
        series = key.rstrip("/")
        all_dated = all(m[2].date for m in members)
        all_numbered = all(m[2].version >= 0 for m in members)

        def by_name_then_mtime(member, all_dated=all_dated, all_numbered=all_numbered):
            rel, _, parsed = member
            return (parsed.date if all_dated else "",
                    parsed.version if all_numbered else -1,
                    tree.stat(rel).mtime, rel)

        ordered = sorted(members, key=by_name_then_mtime, reverse=True)
        kept = ordered[:keep]
        basis = "name date / version, then newest file time" if (all_dated or all_numbered) else "newest file time"
        if len(members) > keep and all(m[2].commit in times for m in members):
            # Hash-named runs: also keep the newest commits, even if their files are older.
            by_commit = sorted(members, key=lambda m: (times[m[2].commit], m[0]), reverse=True)[:keep]
            kept = [m for m in ordered if m in kept or m in by_commit]
            basis = "newest file time and newest commit time"
        dropped = [m for m in ordered if m not in kept]
        plan.series.append(SeriesInfo(category, series, [m[0] for m in ordered],
                                      [m[0] for m in kept], [m[0] for m in dropped]))
        for rel, is_dir, _ in dropped:
            st = tree.stat(rel)
            plan.items.append(Item(
                "series", rel, is_dir, category, st.files, st.bytes,
                f"series '{series}' in {category} has {len(members)} copies; keeping newest "
                f"{keep} by {basis}: {', '.join(m[0].rsplit('/', 1)[-1] for m in kept)}",
                series))

    covered = sorted(i.path for i in plan.items)

    def inside_candidate(rel: str) -> bool:
        return any(rel == c or rel.startswith(c + "/") for c in covered)

    # 2. residue ---------------------------------------------------------------
    def visit(rel: str) -> None:
        for name, is_dir in tree.children[rel]:
            child = f"{rel}/{name}" if rel else name
            if inside_candidate(child):
                continue
            category = _category_of(child)
            if is_dir:
                st = tree.dirs[child]
                low = name.lower()
                if st.files == 0:
                    plan.items.append(Item("empty-dir", child, True, category, 0, 0,
                                           "folder holds no files (only empty sub-folders)"))
                elif low in SANDBOX_DIRS:
                    plan.items.append(Item("xdg-sandbox", child, True, category, st.files, st.bytes,
                                           "per-run XDG sandbox (Godot user data / caches of a finished run)"))
                elif low in SCRATCH_DIRS:
                    plan.items.append(Item("scratch-dir", child, True, category, st.files, st.bytes,
                                           f"'{low}/' scratch folder"))
                elif st.junk == st.files:
                    plan.items.append(Item("residue-only-dir", child, True, category, st.files, st.bytes,
                                           f"folder holds only residue ({st.files} files); "
                                           "it would be empty once that is cleaned"))
                else:
                    visit(child)
            elif RESIDUE_FILE.search(name):
                st = tree.file_stats[child]
                plan.items.append(Item("residue-file", child, False, category, 1, st.bytes,
                                       f"leftover '{RESIDUE_FILE.search(name).group(0)}' file"))

    visit("")
    plan.items.sort(key=lambda i: (i.kind, i.path))
    plan.plan_hash = plan_hash(plan)
    return plan


def plan_hash(plan: Plan) -> str:
    payload = {
        "artifacts": os.path.normcase(plan.artifacts),
        "keep": plan.keep,
        "items": [[i.kind, i.path, i.files, i.bytes] for i in sorted(plan.items, key=lambda i: i.path)],
    }
    raw = json.dumps(payload, sort_keys=True, ensure_ascii=False).encode("utf-8")
    return hashlib.sha256(raw).hexdigest()[:16]


# --------------------------------------------------------------------------- reports

def summarize(plan: Plan) -> dict:
    by_cat: dict[str, dict] = {}
    by_kind: dict[str, dict] = {}
    for item in plan.items:
        for table, key in ((by_cat, item.category), (by_kind, item.kind)):
            row = table.setdefault(key, {"items": 0, "files": 0, "bytes": 0})
            row["items"] += 1
            row["files"] += item.files
            row["bytes"] += item.bytes
    return {
        "items": len(plan.items),
        "files": sum(i.files for i in plan.items),
        "bytes": sum(i.bytes for i in plan.items),
        "scanned_files": plan.scanned_files,
        "scanned_bytes": plan.scanned_bytes,
        "by_category": dict(sorted(by_cat.items())),
        "by_kind": dict(sorted(by_kind.items())),
    }


def render_markdown(plan: Plan, top: int = 15) -> str:
    s = summarize(plan)
    stamp = _dt.datetime.now().strftime("%Y-%m-%d %H:%M")
    lines = [
        "# artifacts 保留策略报告（dry-run）", "",
        f"- 生成时间：{stamp}",
        f"- 扫描目录：`{plan.artifacts}`",
        f"- 每个系列保留最新：{plan.keep} 份",
        f"- 扫描总量：{s['scanned_files']} 个文件，{_fmt_size(s['scanned_bytes'])}",
        f"- 候选合计：{s['items']} 项，{s['files']} 个文件，{_fmt_size(s['bytes'])}",
        f"- 计划哈希：`{plan.plan_hash}`", "",
        "执行删除（不可恢复）：", "",
        "```",
        f"python -I tools/repo/artifacts_retention.py --root <repo> --keep {plan.keep} "
        f"--apply --confirm {plan.plan_hash}",
        "```", "",
        "## 按类别", "",
        "| 类别 | 候选项 | 文件数 | 体积 |", "|---|---:|---:|---:|",
    ]
    for cat, row in s["by_category"].items():
        lines.append(f"| {cat} | {row['items']} | {row['files']} | {_fmt_size(row['bytes'])} |")
    lines += ["", "## 按理由", "", "| 类型 | 候选项 | 文件数 | 体积 |", "|---|---:|---:|---:|"]
    for kind, row in s["by_kind"].items():
        lines.append(f"| {kind} | {row['items']} | {row['files']} | {_fmt_size(row['bytes'])} |")
    lines += ["", f"## 最大的 {top} 个候选", "", "| 路径 | 类型 | 文件数 | 体积 |", "|---|---|---:|---:|"]
    for item in sorted(plan.items, key=lambda i: i.bytes, reverse=True)[:top]:
        lines.append(f"| `{item.path}` | {item.kind} | {item.files} | {_fmt_size(item.bytes)} |")
    lines += ["", "## 系列（多于 1 份的版本链）", "",
              "| 类别 | 系列 | 份数 | 保留 | 候选 |", "|---|---|---:|---|---:|"]
    for info in plan.series:
        if len(info.members) < 2:
            continue
        kept = ", ".join(k.rsplit("/", 1)[-1] for k in info.kept)
        lines.append(f"| {info.category} | {info.series} | {len(info.members)} | {kept} | {len(info.candidates)} |")
    lines += ["", "## 全部候选", "", "| 路径 | 类型 | 文件数 | 体积 | 理由 |", "|---|---|---:|---:|---|"]
    for item in plan.items:
        lines.append(f"| `{item.path}` | {item.kind} | {item.files} | {_fmt_size(item.bytes)} | {item.reason} |")
    return "\n".join(lines) + "\n"


def write_reports(plan: Plan, out_dir: Path, top: int = 15) -> tuple[Path, Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    md_path, json_path = out_dir / "report.md", out_dir / "report.json"
    md_path.write_text(render_markdown(plan, top), encoding="utf-8")
    data = {
        "generated": _dt.datetime.now().isoformat(timespec="seconds"),
        "artifacts": plan.artifacts,
        "keep": plan.keep,
        "plan_hash": plan.plan_hash,
        "summary": summarize(plan),
        "series": [asdict(s) for s in plan.series],
        "items": [asdict(i) for i in plan.items],
    }
    json_path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
    return md_path, json_path


# --------------------------------------------------------------------------- apply

def apply_plan(plan: Plan, confirm: str) -> list[str]:
    if not confirm or confirm != plan.plan_hash:
        raise SystemExit(f"refusing to delete: --confirm {confirm!r} does not match the current "
                         f"plan hash {plan.plan_hash!r} (rerun the dry run and review the report)")
    base = Path(plan.artifacts).resolve()
    removed: list[str] = []
    # Deepest first so nothing is removed from under another entry.
    for item in sorted(plan.items, key=lambda i: i.path.count("/"), reverse=True):
        raw_target = base / item.path
        norm_target = Path(os.path.normpath(str(raw_target)))
        if norm_target == base or base not in norm_target.parents:
            raise SystemExit(f"refusing to delete outside {base}: {norm_target}")
        raw_str = str(norm_target)
        raw_fs = ("\\\\?\\" + raw_str) if (os.name == "nt" and not raw_str.startswith("\\\\?\\")) else raw_str
        if not os.path.lexists(raw_fs):
            continue
        if os.path.islink(raw_fs):
            os.unlink(raw_fs)
            removed.append(item.path)
            continue
        target = norm_target.resolve()
        if target == base or base not in target.parents:
            raise SystemExit(f"refusing to delete outside {base}: {target}")
        if item.is_dir:
            shutil.rmtree(_fs(target))
        else:
            os.remove(_fs(target))
        removed.append(item.path)
    return removed


# --------------------------------------------------------------------------- cli

def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--root", type=Path, default=REPO_ROOT, help="repository root (default: this repo)")
    parser.add_argument("--artifacts", type=Path, help="artifacts folder (default: <root>/artifacts)")
    parser.add_argument("--keep", type=int, default=DEFAULT_KEEP, help="newest copies kept per series")
    parser.add_argument("--out", type=Path, help="report folder (default: <root>/.runtime/artifacts_retention)")
    parser.add_argument("--container", action="append", default=[],
                        help="extra nested category such as 'review/focused' (repeatable)")
    parser.add_argument("--top", type=int, default=15, help="largest candidates listed in the summary")
    parser.add_argument("--apply", action="store_true", help="really delete (needs --confirm)")
    parser.add_argument("--confirm", default="", help="plan hash from the dry-run report")
    args = parser.parse_args(argv)

    root = args.root.resolve()
    artifacts = (args.artifacts or root / "artifacts").resolve()
    if not artifacts.is_dir():
        parser.error(f"no artifacts folder at {artifacts}")
    containers = tuple(dict.fromkeys(NESTED_CONTAINERS + tuple(c.strip("/") for c in args.container)))
    plan = build_plan(artifacts, args.keep, containers, repo=root)
    out_dir = (args.out or root / ".runtime" / "artifacts_retention").resolve()
    md_path, json_path = write_reports(plan, out_dir, args.top)
    s = summarize(plan)
    print(f"plan {plan.plan_hash}: {s['items']} candidates, {s['files']} files, "
          f"{_fmt_size(s['bytes'])} of {s['scanned_files']} files / {_fmt_size(s['scanned_bytes'])}")
    print(f"report: {md_path}")
    print(f"        {json_path}")
    if not args.apply:
        print("dry run: nothing deleted")
        return 0
    removed = apply_plan(plan, args.confirm)
    log = out_dir / f"apply-{_dt.datetime.now():%Y%m%d-%H%M%S}.json"
    log.write_text(json.dumps({"plan_hash": plan.plan_hash, "removed": removed},
                              ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"deleted {len(removed)} entries; log: {log}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
