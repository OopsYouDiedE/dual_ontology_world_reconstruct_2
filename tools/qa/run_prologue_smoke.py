"""Run pre-imported Godot regressions on a dedicated disposable checkout."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import time

p = argparse.ArgumentParser(description=__doc__)
p.add_argument("checkout", type=Path)
p.add_argument("output", type=Path)
p.add_argument("--godot", default="godot")
args = p.parse_args()
root, out = args.checkout.resolve(), args.output.resolve()
if not (root / "project.godot").is_file():
    p.error("checkout must be an imported Godot project")
out.mkdir(parents=True, exist_ok=False)
env = {**os.environ, "GODOT_SILENCE_ROOT_WARNING": "1"}
for key in ("XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_DATA_HOME"):
    directory = out / key
    directory.mkdir()
    env[key] = str(directory)
# Existing Godot inventory test writes a test file under res://.runtime.
(root / ".runtime").mkdir(exist_ok=True)
version = subprocess.check_output([args.godot, "--version"], env=env, text=True).strip()
if not re.match(r"4\.8\.", version):
    raise SystemExit("Expected Godot 4.8, got " + version)
def git(*argv):
    return subprocess.check_output(["git", "-C", str(root), *argv], text=True).strip()
report = {"commit": git("rev-parse", "HEAD"), "working_tree_status": git("status", "--short"),
          "godot": version, "renderer": "headless/dummy", "cases": [],
          "not_covered": ["formal story and production entrance", "shop persistence",
                          "rendered appearance", "user startup popup", "GPU performance"]}
entries = [
    ("default_startup", ["--quit-after", "120"], None),
    ("stage_startup", ["--quit-after", "120", "res://levels/prologue_imperial_tower/PrologueImperialTower.tscn"], r"(?:Chongqing V2\.1 assembly complete: loaded=\d+, skipped=0\b|Assembly complete:.*pending_skipped=0\b)"),
    ("cast_preview", ["-s", "res://tests/gameplay/prologue_preview_test.gd"], r"player preview: \d+ checks, 0 failures"),
    ("cast_resources", ["-s", "res://tests/gameplay/prologue_cast_visual_test.gd"], r"cast visual state: \d+ checks, 0 failures"),
    ("floor_and_beats", ["-s", "res://tests/gameplay/prologue_imperial_tower_test.gd"], r"ALL CHECKS PASSED"),
    ("fade_motion", ["-s", "res://tests/gameplay/prologue_fade_motion_test.gd"], r"FADE MOTION outward off/on="),
    ("inventory", ["-s", "res://tests/framework/test_inventory_system.gd"], r"INVENTORY_TEST_SUMMARY passed=\d+ failed=0"),
    ("commerce_preview", ["--fixed-fps", "60", "-s", "res://tests/gameplay/prologue_commerce_preview_test.gd"], r"Commerce preview: \d+ checks; failures=0"),
    ("cloud_review_startup", ["--fixed-fps", "60", "-s", "res://tests/gameplay/cloud_prologue_review_test.gd"], r"CLOUD REVIEW PASS:", ["--prologue-cloud-review"]),
    ("press_appearance", ["--fixed-fps", "60", "-s", "res://tests/gameplay/press_appearance_integration_test.gd"], r"PRESS_INTEGRATION 48 checks, 0 failed"),
    ("press_modal_order", ["--fixed-fps", "60", "-s", "res://tests/gameplay/press_modal_order_test.gd"], r"ORDER SUMMARY 22 checks 0 failures"),
    ("commerce_walk_and_read", ["--fixed-fps", "60", "-s", "res://tests/gameplay/prologue_commerce_walk_and_read_test.gd"], r"Continuous walk/read: 20 checks; failures=0"),
]
for name, extra, expected, *user_args in entries:
    cmd = [args.godot, "--headless", "--path", str(root), "--log-file", str(out / (name+"-engine.log")), *extra, "--", "--no-mouse-capture", "--no-rule-save", *(user_args[0] if user_args else [])]
    start = time.monotonic()
    raw = out / (name+".log")
    with raw.open("wb") as file:
        try:
            rc = subprocess.run(cmd, env=env, stdout=file, stderr=subprocess.STDOUT, timeout=240 if name == "commerce_walk_and_read" else 180).returncode
        except subprocess.TimeoutExpired:
            rc = 124
    log = raw.read_text(errors="replace")
    marker = re.search(expected, log, re.I) if expected is not None else None
    diagnostics = re.findall(r"(?m)^(?:ERROR:|SCRIPT ERROR:|WARNING:|Fontconfig (?:error|warning):).*$", log)
    ok = rc == 0 and (expected is None or bool(marker)) and not diagnostics
    print(f"{name} {'PASS' if ok else 'FAIL'} exit={rc}: " + (marker.group() if marker else ("exit and log checked" if expected is None else "marker missing")), flush=True)
    report["cases"].append({"case":name, "args":extra, "exit":rc, "result":ok, "log":raw.name,
                              "marker":marker.group() if marker else None, "diagnostics":diagnostics,
                              "elapsed_s":round(time.monotonic()-start, 3)})
    (out / "result.json").write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf8")
report["summary"] = {
    "passed": sum(row["result"] for row in report["cases"]),
    "failed": sum(not row["result"] for row in report["cases"]),
    "total": len(report["cases"]),
}
(out / "result.json").write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf8")
print("FULL PROLOGUE CHECK: {passed}/{total} passed, {failed} failed".format(**report["summary"]))
raise SystemExit(0 if report["summary"]["failed"] == 0 else 1)
