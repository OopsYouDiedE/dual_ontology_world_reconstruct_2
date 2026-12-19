#!/usr/bin/env python3
"""Unified cross-platform verification gate for East of Babel (Godot 4.8).

Usage:
  python3 tools/repo/run_all_checks.py             # Full gate (static + repo + publish + all Godot tests)
  python3 tools/repo/run_all_checks.py --fast      # Fast gate (path_guard + architecture_audit + Python repo + Node publish)
  python3 tools/repo/run_all_checks.py --import    # Run headless Godot --import before checks
  python3 tools/repo/run_all_checks.py --suite static,repo,publish
  python3 tools/repo/run_all_checks.py --strict --json .runtime/ci/last_check.json
"""

from __future__ import annotations

import argparse
from dataclasses import asdict, dataclass
import json
import os
from pathlib import Path
import re
import shutil
from concurrent.futures import ThreadPoolExecutor, as_completed
import fnmatch
import subprocess
import sys
import time
from typing import Callable

# Tests that share screenshot output directories run sequentially; isolated tests run in parallel.
SEQUENTIAL_TESTS = frozenset({
    "project_look_test.gd",
    "street_cast_test.gd",
    "interactable_library_test.gd",
    "traversal_props_test.gd",
})

ROOT = Path(__file__).resolve().parents[2]
LINUX_DEFAULT_GODOT = Path(
    "/home/spark/godot_48/Godot_v4.8-stable_mono_linux_x86_64/Godot_v4.8-stable_mono_linux.x86_64"
)
WIN_GODOT_EXE = "Godot_v4.8-stable_mono_win64_console.exe"

NOISE_PATTERNS = (
    "ObjectDB instances were leaked",
    "object.cpp",
)
GODOT_ERROR_RE = re.compile(
    r"^(?:SCRIPT |SHADER )?ERROR:|Failed to instantiate an autoload",
    re.MULTILINE,
)
IMPORT_ERROR_RE = re.compile(
    r"Parse Error:|Failed loading resource:",
    re.MULTILINE,
)
INTERACTABLES_OK_RE = re.compile(r"INTERACTABLES\s+.*\bscenes,\s+0\s+failures\b")
PATH_GUARD_MISSING_RE = re.compile(r"missing=(\d+)")


@dataclass
class CheckResult:
    stage: str
    name: str
    status: str  # PASS, FAIL, TIMEOUT, SKIP
    duration_s: float
    note: str = ""
    output_tail: str = ""


class Ansi:
    def __init__(self, enabled: bool) -> None:
        self.enabled = enabled

    def _wrap(self, code: str, text: str) -> str:
        if not self.enabled:
            return text
        return f"\033[{code}m{text}\033[0m"

    def green(self, text: str) -> str:
        return self._wrap("32", text)

    def red(self, text: str) -> str:
        return self._wrap("31;1", text)

    def yellow(self, text: str) -> str:
        return self._wrap("33", text)

    def cyan(self, text: str) -> str:
        return self._wrap("36", text)

    def bold(self, text: str) -> str:
        return self._wrap("1", text)


def build_godot_env() -> dict[str, str]:
    """Return process environment with DOTNET_ROOT and PATH injected when available."""
    env = os.environ.copy()
    env.setdefault("PYTHONDONTWRITEBYTECODE", "1")
    dotnet_dir: Path | None = None

    existing_root = env.get("DOTNET_ROOT")
    if existing_root and Path(existing_root).is_dir():
        dotnet_dir = Path(existing_root)
    else:
        for candidate in (Path.home() / ".dotnet", ROOT / ".runtime" / "dotnet"):
            if candidate.is_dir():
                dotnet_dir = candidate
                break

    if dotnet_dir is not None:
        dotnet_str = str(dotnet_dir)
        env["DOTNET_ROOT"] = dotnet_str
        current_path = env.get("PATH", "")
        path_parts = current_path.split(os.pathsep) if current_path else []
        if dotnet_str not in path_parts:
            env["PATH"] = dotnet_str + (os.pathsep + current_path if current_path else "")

    return env


def _git_main_checkout() -> Path | None:
    try:
        res = subprocess.run(
            ["git", "rev-parse", "--git-common-dir"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            timeout=5,
            check=False,
        )
        if res.returncode == 0 and res.stdout.strip():
            common = Path(res.stdout.strip())
            if not common.is_absolute():
                common = (ROOT / common).resolve()
            return common.parent
    except (OSError, subprocess.TimeoutExpired):
        pass
    return None


def _iter_godot_candidates(explicit: str | None) -> list[Path]:
    candidates: list[Path] = []
    seen: set[str] = set()

    def add(p: str | Path | None) -> None:
        if not p:
            return
        path = Path(p)
        key = str(path)
        if key not in seen:
            seen.add(key)
            candidates.append(path)

    add(explicit)
    for var in ("GODOT_BIN", "GODOT", "DV_GODOT"):
        add(os.environ.get(var))

    roots = [ROOT]
    main_checkout = _git_main_checkout()
    if main_checkout and main_checkout != ROOT:
        roots.append(main_checkout)

    is_windows = os.name == "nt"
    for base_root in roots:
        for sub in (base_root / ".runtime" / "godot" / "4.8", base_root / ".runtime" / "godot"):
            if not sub.is_dir():
                continue
            if is_windows:
                add(sub / WIN_GODOT_EXE)
                for found in sorted(sub.rglob("*_console.exe")):
                    add(found)
            else:
                for found in sorted(sub.rglob("Godot*_linux.x86_64")):
                    add(found)

    if not is_windows:
        add(LINUX_DEFAULT_GODOT)
        spark_dir = Path("/home/spark/godot_48")
        if spark_dir.is_dir():
            for found in sorted(spark_dir.rglob("Godot*_linux.x86_64")):
                add(found)

    for cmd in ("godot", "godot4", WIN_GODOT_EXE if is_windows else None):
        if cmd:
            add(shutil.which(cmd))

    return candidates


def find_godot(explicit: str | None, env: dict[str, str]) -> tuple[str | None, str]:
    """Auto-detect a working Godot 4.8 binary and return (path, version_string)."""
    for candidate in _iter_godot_candidates(explicit):
        if not candidate.is_file():
            continue
        try:
            res = subprocess.run(
                [str(candidate), "--version"],
                cwd=ROOT,
                env=env,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=15,
                check=False,
            )
            if res.returncode == 0 and res.stdout.strip():
                version = res.stdout.strip().splitlines()[0]
                return str(candidate.resolve()), version
        except (OSError, subprocess.TimeoutExpired):
            continue
    return None, ""


def filter_noise(output: str) -> list[str]:
    return [
        line
        for line in output.splitlines()
        if not any(noise in line for noise in NOISE_PATTERNS)
    ]


def tail_output(output: str, max_lines: int = 12) -> str:
    lines = [line for line in filter_noise(output) if line.strip()]
    if len(lines) <= max_lines:
        return "\n".join(lines)
    return "\n".join(lines[-max_lines:])


def run_check(
    stage: str,
    name: str,
    cmd: list[str],
    *,
    cwd: Path,
    env: dict[str, str],
    timeout: int,
    validator: Callable[[int, str], tuple[bool, str]] | None = None,
) -> CheckResult:
    start = time.monotonic()
    try:
        proc = subprocess.run(
            cmd,
            cwd=cwd,
            env=env,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
            check=False,
        )
    except subprocess.TimeoutExpired as exc:
        duration = time.monotonic() - start
        raw = ""
        if exc.stdout:
            raw += exc.stdout if isinstance(exc.stdout, str) else exc.stdout.decode("utf-8", "replace")
        if exc.stderr:
            raw += "\n" + (exc.stderr if isinstance(exc.stderr, str) else exc.stderr.decode("utf-8", "replace"))
        return CheckResult(
            stage=stage,
            name=name,
            status="TIMEOUT",
            duration_s=duration,
            note=f"exceeded {timeout}s",
            output_tail=tail_output(raw),
        )
    except OSError as exc:
        duration = time.monotonic() - start
        return CheckResult(
            stage=stage,
            name=name,
            status="FAIL",
            duration_s=duration,
            note=str(exc),
            output_tail=str(exc),
        )

    duration = time.monotonic() - start
    combined = (proc.stdout or "") + ("\n" + proc.stderr if proc.stderr else "")
    if validator is not None:
        ok, note = validator(proc.returncode, combined)
    else:
        ok = proc.returncode == 0
        note = "" if ok else f"exit={proc.returncode}"

    return CheckResult(
        stage=stage,
        name=name,
        status="PASS" if ok else "FAIL",
        duration_s=duration,
        note=note,
        output_tail="" if ok else tail_output(combined),
    )


def validate_import(code: int, output: str) -> tuple[bool, str]:
    if code != 0:
        return False, f"exit={code}"
    cleaned = "\n".join(filter_noise(output))
    if IMPORT_ERROR_RE.search(cleaned):
        return False, "import parse/load error"
    return True, ""


def validate_path_guard(code: int, output: str) -> tuple[bool, str]:
    match = PATH_GUARD_MISSING_RE.search(output)
    missing_note = f"missing={match.group(1)}" if match else ""
    if code != 0:
        return False, missing_note or f"exit={code}"
    return True, missing_note


def validate_godot_script(script_rel: str) -> Callable[[int, str], tuple[bool, str]]:
    is_interactable_lib = script_rel.endswith("interactable_library_test.gd")

    def _validate(code: int, output: str) -> tuple[bool, str]:
        cleaned = "\n".join(filter_noise(output))
        if code != 0:
            return False, f"exit={code}"
        if GODOT_ERROR_RE.search(cleaned):
            return False, "godot runtime/script error"
        if is_interactable_lib and not INTERACTABLES_OK_RE.search(cleaned):
            return False, "missing 0-failures marker"
        return True, ""

    return _validate


def discover_godot_tests() -> list[Path]:
    tests_dir = ROOT / "tests"
    if not tests_dir.is_dir():
        return []
    found: list[Path] = []
    for path in sorted(tests_dir.rglob("*.gd")):
        if path.name.endswith("_fixture.gd") or path.name == "gallery_fixture.gd":
            continue
        found.append(path)
    return found


def discover_repo_python_tests() -> list[Path]:
    repo_dir = ROOT / "tests" / "repo"
    if not repo_dir.is_dir():
        return []
    return sorted(p for p in repo_dir.glob("*.py") if p.is_file() and not p.name.startswith("_"))


def print_summary(
    results: list[CheckResult],
    ansi: Ansi,
    *,
    godot_path: str | None,
    godot_version: str,
    mode_label: str,
    total_s: float,
    json_path: Path | None,
) -> None:
    print(ansi.bold("=" * 77))
    print(ansi.bold("EAST OF BABEL VERIFICATION GATE"))
    print(f"Godot : {godot_version or 'NOT FOUND'} ({godot_path or 'n/a'})")
    print(f"Mode  : {mode_label}")
    print("-" * 77)
    print(f"{'STAGE':<11} {'CHECK':<46} {'STATUS':<8} {'TIME':>6}  NOTE")

    for r in results:
        if r.status == "PASS":
            badge = ansi.green(f"{r.status:<8}")
        elif r.status == "SKIP":
            badge = ansi.yellow(f"{r.status:<8}")
        else:
            badge = ansi.red(f"{r.status:<8}")
        name_col = r.name if len(r.name) <= 46 else "..." + r.name[-43:]
        note_col = f"({r.note})" if r.note else ""
        print(f"{r.stage:<11} {name_col:<46} {badge} {r.duration_s:>5.1f}s  {note_col}")

    passed = sum(1 for r in results if r.status == "PASS")
    failed = sum(1 for r in results if r.status == "FAIL")
    timed_out = sum(1 for r in results if r.status == "TIMEOUT")
    skipped = sum(1 for r in results if r.status == "SKIP")

    print("-" * 77)
    summary_line = (
        f"SUMMARY: {passed} passed, {failed} failed, {timed_out} timed_out, "
        f"{skipped} skipped  (total {total_s:.1f}s)"
    )
    print(ansi.green(summary_line) if (failed == 0 and timed_out == 0) else ansi.red(summary_line))
    if json_path is not None:
        print(f"Report : {json_path}")
    print(ansi.bold("=" * 77))

    bad = [r for r in results if r.status in ("FAIL", "TIMEOUT")]
    if bad:
        print("\nFailure details:")
        for r in bad:
            print(ansi.red(f"\n[{r.stage}] {r.name} — {r.status} ({r.note})"))
            if r.output_tail:
                print(r.output_tail)


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Unified cross-platform verification gate for East of Babel (Godot 4.8)."
    )
    parser.add_argument(
        "--fast",
        action="store_true",
        help="Run static checks (path_guard, architecture_audit), Python tests/repo/*.py, and Node tools/publish tests.",
    )
    parser.add_argument(
        "--import",
        dest="run_import",
        action="store_true",
        help="Run headless `godot --headless --path . --import` before other checks.",
    )
    parser.add_argument(
        "--suite",
        type=str,
        default="",
        help="Comma-separated suites to run: import,static,repo,publish,godot",
    )
    parser.add_argument(
        "--godot",
        type=str,
        default=None,
        help="Explicit path to Godot 4.8 binary.",
    )
    parser.add_argument(
        "--timeout",
        type=int,
        default=60,
        help="Default per-check timeout in seconds (default: 60).",
    )
    parser.add_argument(
        "--strict",
        action="store_true",
        help="Fail on path_guard known-missing entries and skipped optional suites (e.g. publish without node_modules).",
    )
    parser.add_argument(
        "--json",
        dest="json_out",
        type=str,
        default=None,
        help="Write machine-readable JSON report to this path.",
    )
    parser.add_argument(
        "--jobs",
        "-j",
        type=int,
        default=1,
        help="Parallel worker count for independent Godot tests (default: 1).",
    )
    parser.add_argument(
        "--filter",
        type=str,
        default="",
        help="Optional substring or glob pattern to filter Godot test paths (e.g. 'prologue' or '*audio*').",
    )
    parser.add_argument(
        "--no-color",
        action="store_true",
        help="Disable ANSI colors in output.",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    use_color = (
        not args.no_color
        and not os.environ.get("NO_COLOR")
        and sys.stdout.isatty()
    )
    ansi = Ansi(use_color)

    if args.suite:
        suites = [s.strip().lower() for s in args.suite.split(",") if s.strip()]
        valid_suites = {"import", "static", "repo", "publish", "godot"}
        unknown = [s for s in suites if s not in valid_suites]
        if unknown:
            print(f"Unknown suite(s): {', '.join(unknown)}. Valid: {', '.join(sorted(valid_suites))}", file=sys.stderr)
            return 2
        mode_label = f"suite({','.join(suites)})"
    elif args.fast:
        suites = ["static", "repo", "publish"]
        mode_label = "fast"
    else:
        suites = ["static", "repo", "publish", "godot"]
        mode_label = "full"

    if args.run_import and "import" not in suites:
        suites.insert(0, "import")
        mode_label = "import+" + mode_label

    env = build_godot_env()
    needs_godot = any(s in suites for s in ("import", "static", "godot"))
    godot_path, godot_version = find_godot(args.godot, env) if needs_godot else (None, "")

    results: list[CheckResult] = []
    t0 = time.monotonic()

    if needs_godot and not godot_path:
        results.append(
            CheckResult(
                stage="env",
                name="godot-4.8-detection",
                status="FAIL",
                duration_s=0.0,
                note="Godot 4.8 binary not found (set GODOT_BIN/GODOT or pass --godot)",
            )
        )
        total_s = time.monotonic() - t0
        print_summary(results, ansi, godot_path=None, godot_version="", mode_label=mode_label, total_s=total_s, json_path=None)
        return 1

    import_failed = False

    if "import" in suites and godot_path:
        res = run_check(
            "import",
            "godot --headless --import",
            [godot_path, "--headless", "--path", str(ROOT), "--audio-driver", "Dummy", "--import"],
            cwd=ROOT,
            env=env,
            timeout=max(args.timeout, 120),
            validator=validate_import,
        )
        results.append(res)
        if res.status != "PASS":
            import_failed = True

    static_deferred: list[Callable[[], CheckResult]] = []
    if "static" in suites and godot_path and not import_failed:
        pg_cmd = [
            godot_path,
            "--headless",
            "--path",
            str(ROOT),
            "--audio-driver",
            "Dummy",
            "--script",
            "res://addons/path_guard/check.gd",
        ]
        if args.strict:
            pg_cmd.extend(["--", "--no-known"])
        def _run_path_guard() -> CheckResult:
            return run_check(
                "static",
                "addons/path_guard/check.gd",
                pg_cmd,
                cwd=ROOT,
                env=env,
                timeout=max(args.timeout, 90),
                validator=validate_path_guard,
            )
        def _run_arch_audit() -> CheckResult:
            return run_check(
                "static",
                "tools/repo/architecture_audit.gd",
                [
                    godot_path,
                    "--headless",
                    "--path",
                    str(ROOT),
                    "--audio-driver",
                    "Dummy",
                    "--script",
                    "res://tools/repo/architecture_audit.gd",
                ],
                cwd=ROOT,
                env=env,
                timeout=args.timeout,
                validator=validate_godot_script("tools/repo/architecture_audit.gd"),
            )
        if max(1, int(args.jobs)) == 1 or "godot" not in suites:
            results.append(_run_path_guard())
            results.append(_run_arch_audit())
        else:
            static_deferred = [_run_path_guard, _run_arch_audit]

    if "repo" in suites:
        for script in discover_repo_python_tests():
            rel = script.relative_to(ROOT).as_posix()
            results.append(
                run_check(
                    "repo",
                    rel,
                    [sys.executable, "-X", "utf8", str(script)],
                    cwd=ROOT,
                    env=env,
                    timeout=args.timeout,
                )
            )

    if "publish" in suites:
        node_bin = shutil.which("node")
        publish_dir = ROOT / "tools" / "publish"
        has_deps = (publish_dir / "node_modules").is_dir()
        if not node_bin:
            results.append(
                CheckResult(
                    stage="publish",
                    name="tools/publish (node)",
                    status="FAIL" if args.strict else "SKIP",
                    duration_s=0.0,
                    note="node not found",
                )
            )
        elif not has_deps:
            results.append(
                CheckResult(
                    stage="publish",
                    name="tools/publish (node)",
                    status="FAIL" if args.strict else "SKIP",
                    duration_s=0.0,
                    note="tools/publish/node_modules not installed",
                )
            )
        else:
            publish_checks = [
                ("tools/publish/run.mjs --check", [node_bin, "run.mjs", "--check"]),
                ("tools/publish/test.mjs", [node_bin, "--test", "test.mjs"]),
                ("tools/publish/overseas.test.mjs", [node_bin, "--test", "overseas.test.mjs"]),
            ]
            for label, cmd in publish_checks:
                results.append(
                    run_check(
                        "publish",
                        label,
                        cmd,
                        cwd=publish_dir,
                        env=env,
                        timeout=args.timeout,
                    )
                )

    if "godot" in suites and godot_path and not import_failed:
        godot_scripts = discover_godot_tests()
        if args.filter:
            pat = args.filter.strip()
            godot_scripts = [
                s for s in godot_scripts
                if pat in s.relative_to(ROOT).as_posix()
                or fnmatch.fnmatch(s.relative_to(ROOT).as_posix(), pat)
                or fnmatch.fnmatch(s.name, pat)
            ]
        # Regenerate press fixtures only when press_selection_test.gd is included.
        press_script = ROOT / "tests/framework/press_selection_test.gd"
        if press_script.is_file() and press_script in godot_scripts:
            results.append(
                run_check(
                    "godot",
                    "tools/press/typeset.py (prepare press selection fixtures)",
                    [sys.executable, "-X", "utf8", str(ROOT / "tools/press/typeset.py")],
                    cwd=ROOT,
                    env=env,
                    timeout=args.timeout,
                )
            )

        def _run_one_godot(script: Path) -> CheckResult:
            rel = script.relative_to(ROOT).as_posix()
            per_timeout = max(args.timeout, 180) if (
                script.name == "interactable_library_test.gd" or "stress" in script.name
            ) else args.timeout
            return run_check(
                "godot",
                rel,
                [
                    godot_path,
                    "--headless",
                    "--path",
                    str(ROOT),
                    "--audio-driver",
                    "Dummy",
                    "--fixed-fps",
                    "60",
                    "--script",
                    f"res://{rel}",
                    "--",
                    "--no-mouse-capture",
                    "--no-rule-save",
                ],
                cwd=ROOT,
                env=env,
                timeout=per_timeout,
                validator=validate_godot_script(rel),
            )

        jobs = max(1, int(args.jobs))
        if jobs == 1:
            for script in godot_scripts:
                results.append(_run_one_godot(script))
        else:
            seq_scripts = [
                s for s in godot_scripts
                if s.name in SEQUENTIAL_TESTS
            ]
            par_scripts = [s for s in godot_scripts if s not in seq_scripts]
            heavy_first = {
                "test_city_space.gd": 0,
                "interaction_gallery_contact_test.gd": 1,
                "interaction_gallery_motion_test.gd": 2,
                "interaction_gallery_stress_test.gd": 3,
                "interaction_gallery_test.gd": 4,
                "prologue_commerce_walk_and_read_test.gd": 5,
            }
            par_scripts_ordered = sorted(par_scripts, key=lambda s: (heavy_first.get(s.name, 99), s.name))
            def _run_seq() -> list[CheckResult]:
                return [_run_one_godot(s) for s in seq_scripts]
            par_results: dict[Path, CheckResult] = {}
            with ThreadPoolExecutor(max_workers=jobs) as pool:
                static_futs = [pool.submit(fn) for fn in static_deferred]
                seq_fut = pool.submit(_run_seq) if seq_scripts else None
                fut_map = {pool.submit(_run_one_godot, s): s for s in par_scripts_ordered}
                for fut in as_completed(fut_map):
                    par_results[fut_map[fut]] = fut.result()
                static_results = [fut.result() for fut in static_futs]
                seq_results = seq_fut.result() if seq_fut else []
            results.extend(static_results)
            for s in par_scripts:
                results.append(par_results[s])
            results.extend(seq_results)

    total_s = time.monotonic() - t0
    json_path: Path | None = None
    if args.json_out:
        json_path = Path(args.json_out)
        if not json_path.is_absolute():
            json_path = ROOT / json_path
        json_path.parent.mkdir(parents=True, exist_ok=True)
        payload = {
            "mode": mode_label,
            "godot_path": godot_path,
            "godot_version": godot_version,
            "total_duration_s": round(total_s, 3),
            "passed": sum(1 for r in results if r.status == "PASS"),
            "failed": sum(1 for r in results if r.status == "FAIL"),
            "timed_out": sum(1 for r in results if r.status == "TIMEOUT"),
            "skipped": sum(1 for r in results if r.status == "SKIP"),
            "results": [asdict(r) for r in results],
        }
        json_path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")

    print_summary(
        results,
        ansi,
        godot_path=godot_path,
        godot_version=godot_version,
        mode_label=mode_label,
        total_s=total_s,
        json_path=json_path,
    )

    has_failure = any(r.status in ("FAIL", "TIMEOUT") for r in results)
    return 1 if has_failure else 0


if __name__ == "__main__":
    raise SystemExit(main())
