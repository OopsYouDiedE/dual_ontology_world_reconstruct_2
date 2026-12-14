"""Fast SSOT lint gate for Eastern Empire worldbuilding, newspaper, knowledge base, and schema files.

Run: python tests/repo/ssot_lint.py
Exit code 0 on pass, 1 on any violation.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

SCAN_DIRS = [
    ROOT / "docs" / "worldbuilding_eastern_empire_v2",
    ROOT / "docs" / "newspaper",
    ROOT / "docs" / "knowledge_base",
    ROOT / "framework" / "documents",
]

KNOWLEDGE_BASE_DIR = ROOT / "docs" / "knowledge_base"

TEXT_EXTENSIONS = {
    ".md",
    ".txt",
    ".gd",
    ".json",
    ".yaml",
    ".yml",
    ".toml",
    ".csv",
    ".py",
}

CANONICAL_PRESS_IDS = {f"NP-{i:02d}" for i in range(1, 53)} | {"SP-01"}
PRESS_ID_RE = re.compile(r"\b(?:NP|SP)-\d+\b")

ABOLISHED_ERA_PATTERNS = (
    ("太一纪元", re.compile(r"太一纪元")),
    ("大历", re.compile(r"大历(?!史)")),
)

KB_FICTIONAL_LEAK_PATTERNS = (
    ("承宪", re.compile(r"承宪")),
    ("NP-", re.compile(r"\bNP-")),
    ("SP-", re.compile(r"\bSP-")),
    ("永明城", re.compile(r"永明城")),
    ("岭南安泰", re.compile(r"岭南安泰")),
    ("蜀滇天府", re.compile(r"蜀滇天府")),
    ("坤舆西域汇业银行", re.compile(r"坤舆西域汇业银行")),
    ("大盛元", re.compile(r"大盛元")),
    ("v3.4", re.compile(r"\bv3\.4\b")),
)


def iter_target_files(base_dir: Path):
    if not base_dir.exists():
        return
    for path in sorted(base_dir.rglob("*")):
        if path.is_file() and path.suffix.lower() in TEXT_EXTENSIONS:
            yield path


def lint_repo() -> list[str]:
    violations: list[str] = []

    schema = (ROOT / "framework/documents/EmpireSystemSchema.gd").read_text(encoding="utf-8")
    atlas = (ROOT / "docs/worldbuilding_eastern_empire_v2/26_imperial_cities_ports_specialties_and_qinghai_tibet_press_atlas.md").read_text(encoding="utf-8")
    entries = re.findall(r'"((?:NP|SP)-\d+)":\s*\{[^{}]*?"title":\s*"([^"]+)"', schema)
    registered = re.findall(r"^\|\s*`((?:NP|SP)-\d+)`\s*\|\s*\*\*《([^》]+)》", atlas, re.M)
    if len(entries) != len(CANONICAL_PRESS_IDS) or set(dict(entries)) != CANONICAL_PRESS_IDS:
        violations.append("EmpireSystemSchema: missing, duplicate or unexpected press IDs")
    if sorted(entries) != sorted(registered):
        violations.append("Press codes and names in atlas §4.1 must match EmpireSystemSchema")

    for scan_dir in SCAN_DIRS:
        for path in iter_target_files(scan_dir):
            rel = path.relative_to(ROOT).as_posix()
            try:
                text = path.read_text(encoding="utf-8")
            except UnicodeDecodeError:
                text = path.read_text(encoding="utf-8", errors="replace")

            is_zero_prefix_note = path.name.startswith("00_")
            in_knowledge_base = KNOWLEDGE_BASE_DIR in path.parents

            for lineno, line in enumerate(text.splitlines(), start=1):
                # 1. Press ID check: every NP-\d+ or SP-\d+ must be one of the canonical IDs.
                for match in PRESS_ID_RE.finditer(line):
                    code = match.group(0)
                    if code not in CANONICAL_PRESS_IDS:
                        violations.append(
                            f"{rel}:{lineno}: non-canonical press ID '{code}' "
                            "(allowed: NP-01..NP-52, SP-01)"
                        )

                # 2. Abolished era terms forbidden outside explicit abolition notes in 00_* files.
                if not is_zero_prefix_note:
                    for label, pattern in ABOLISHED_ERA_PATTERNS:
                        if pattern.search(line):
                            violations.append(
                                f"{rel}:{lineno}: abolished era term '{label}' outside 00_ abolition note"
                            )

                # 3. Fictional terms must not leak into docs/knowledge_base/.
                if in_knowledge_base:
                    for label, pattern in KB_FICTIONAL_LEAK_PATTERNS:
                        if pattern.search(line):
                            violations.append(
                                f"{rel}:{lineno}: fictional term '{label}' leaked into docs/knowledge_base/"
                            )

    return violations


def main() -> int:
    violations = lint_repo()
    if violations:
        print(f"[ssot_lint] FAILED with {len(violations)} violation(s):", file=sys.stderr)
        for v in violations:
            print(f"  - {v}", file=sys.stderr)
        return 1
    print(f"[ssot_lint] PASSED (0 violations across {len(CANONICAL_PRESS_IDS)} canonical press IDs, era canon, and KB boundary)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
