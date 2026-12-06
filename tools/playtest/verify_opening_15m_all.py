#!/usr/bin/env python3
"""Comprehensive automated verification audit for Opening15mLevel.

1. Runs tests/architecture/validate_level_pipeline.gd and
   tests/architecture/architecture_unity_test.gd via Godot headless.
2. Runs a temporary inline Godot headless scene-inspection script in /tmp
   (deleted after execution) against Opening15mLevel to verify:
     - audit_report.ok == true
     - Every room in Opening15mRooms.ROOM_SPECS has rules.size() <= 3
     - Layer-1 solid colliders (walls + ceilings + furniture colliders) >= 60
     - OmniLight3D / SpotLight3D interior lights >= 12
     - wayfinding_sign Layer-2 markers >= 8
     - MeshInstance3D nodes >= 100
3. Prints a concise single-line JSON verification summary and exits 0 iff all checks pass.
"""

import argparse
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_GODOT = (
    Path.home()
    / ".local/opt/godot/Godot_v4.7.2-stable_mono_linux_x86_64"
    / "Godot_v4.7.2-stable_mono_linux.x86_64"
)

INSPECT_GDSCRIPT = r"""extends SceneTree

const LevelScript := preload("res://levels/opening_15m/Opening15mLevel.gd")
const RoomsScript := preload("res://levels/opening_15m/Opening15mRooms.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var lvl := LevelScript.new()
	lvl.run_seed = 1
	root.add_child(lvl)
	await physics_frame
	await physics_frame
	await process_frame

	var audit_ok := bool(lvl.audit_report.get("ok", false))
	var audit_errors: Array = lvl.audit_report.get("errors", [])

	var room_count := RoomsScript.ROOM_SPECS.size()
	var max_rules := 0
	var rule_violations: Array[String] = []
	for rid in RoomsScript.ROOM_SPECS:
		var spec: Dictionary = RoomsScript.ROOM_SPECS[rid]
		var rules: Array = spec.get("rules", [])
		if rules.size() > max_rules:
			max_rules = rules.size()
		if rules.size() > 3:
			rule_violations.append("%s:%d" % [str(rid), rules.size()])

	var counts := {
		"layer1_solid_colliders": 0,
		"interior_lights": 0,
		"wayfinding_signs": 0,
		"mesh_instances": 0,
	}
	_walk(lvl, counts)

	var result := {
		"audit_ok": audit_ok,
		"audit_error_count": audit_errors.size(),
		"room_count": room_count,
		"max_rules_per_room": max_rules,
		"rule_violations": rule_violations,
		"room_rules_le_3": room_count > 0 and rule_violations.is_empty(),
		"layer1_solid_colliders": counts["layer1_solid_colliders"],
		"interior_lights": counts["interior_lights"],
		"wayfinding_signs": counts["wayfinding_signs"],
		"mesh_instances": counts["mesh_instances"],
	}
	print("INSPECT_JSON " + JSON.stringify(result))
	lvl.queue_free()
	await process_frame
	quit(0)

func _walk(node: Node, counts: Dictionary) -> void:
	if (node is StaticBody3D or node is AnimatableBody3D or node is RigidBody3D) and ((node.collision_layer & 1) != 0):
		counts["layer1_solid_colliders"] += 1
	elif node is CSGShape3D and node.use_collision and ((node.collision_layer & 1) != 0):
		counts["layer1_solid_colliders"] += 1

	if node is OmniLight3D or node is SpotLight3D:
		counts["interior_lights"] += 1

	if node is CollisionObject3D and ((node.collision_layer & 2) != 0):
		if str(node.get_meta("vision_tag", "")) == "wayfinding_sign":
			counts["wayfinding_signs"] += 1

	if node is MeshInstance3D:
		counts["mesh_instances"] += 1

	for child in node.get_children():
		_walk(child, counts)
"""


def build_env() -> dict:
    env = os.environ.copy()
    dotnet_dir = REPO_ROOT.parent / "software" / "dotnet"
    if dotnet_dir.is_dir():
        env["PATH"] = str(dotnet_dir) + ":" + env.get("PATH", "")
    return env


def run_godot_script(godot_bin: str, script_arg: str, timeout: int, env: dict) -> subprocess.CompletedProcess:
    cmd = [
        godot_bin,
        "--headless",
        "--path",
        str(REPO_ROOT),
        "-s",
        script_arg,
    ]
    return subprocess.run(
        cmd,
        capture_output=True,
        text=True,
        timeout=timeout,
        env=env,
        cwd=str(REPO_ROOT),
    )


def run_scene_inspection(godot_bin: str, timeout: int, env: dict) -> tuple[bool, dict]:
    tmp_path: Path | None = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="w",
            suffix=".gd",
            prefix="inspect_opening_15m_",
            dir="/tmp",
            encoding="utf-8",
            delete=False,
        ) as tf:
            tf.write(INSPECT_GDSCRIPT)
            tmp_path = Path(tf.name)

        proc = run_godot_script(godot_bin, str(tmp_path), timeout, env)
        for line in proc.stdout.splitlines():
            if line.startswith("INSPECT_JSON "):
                return proc.returncode == 0, json.loads(line[len("INSPECT_JSON ") :])
        return False, {
            "error": f"missing_inspect_json_rc_{proc.returncode}",
            "stderr_tail": proc.stderr[-300:].strip(),
        }
    finally:
        if tmp_path is not None:
            tmp_path.unlink(missing_ok=True)


def main() -> int:
    ap = argparse.ArgumentParser(description="Automated verification audit for Opening15mLevel.")
    ap.add_argument("--godot", type=str, default=str(DEFAULT_GODOT))
    ap.add_argument("--timeout", type=int, default=180)
    args = ap.parse_args()

    t0 = time.time()
    env = build_env()

    p_pipe = run_godot_script(
        args.godot, "res://tests/architecture/validate_level_pipeline.gd", args.timeout, env
    )
    p_unity = run_godot_script(
        args.godot, "res://tests/architecture/architecture_unity_test.gd", args.timeout, env
    )
    inspect_ran, inspect = run_scene_inspection(args.godot, args.timeout, env)

    layer1_colliders = int(inspect.get("layer1_solid_colliders", 0))
    interior_lights = int(inspect.get("interior_lights", 0))
    wayfinding_signs = int(inspect.get("wayfinding_signs", 0))
    mesh_instances = int(inspect.get("mesh_instances", 0))

    checks = {
        "validate_level_pipeline": p_pipe.returncode == 0,
        "architecture_unity_test": p_unity.returncode == 0,
        "scene_inspection_ran": inspect_ran,
        "audit_report_ok": bool(inspect.get("audit_ok", False)),
        "room_rules_le_3": bool(inspect.get("room_rules_le_3", False)),
        "layer1_colliders_ge_60": layer1_colliders >= 60,
        "interior_lights_ge_12": interior_lights >= 12,
        "wayfinding_signs_ge_8": wayfinding_signs >= 8,
        "mesh_instances_ge_100": mesh_instances >= 100,
    }
    all_ok = all(checks.values())

    summary = {
        "ok": all_ok,
        "checks": checks,
        "metrics": {
            "room_count": int(inspect.get("room_count", 0)),
            "max_rules_per_room": int(inspect.get("max_rules_per_room", 0)),
            "layer1_solid_colliders": layer1_colliders,
            "interior_lights": interior_lights,
            "wayfinding_signs": wayfinding_signs,
            "mesh_instances": mesh_instances,
        },
        "rc": {
            "validate_level_pipeline": p_pipe.returncode,
            "architecture_unity_test": p_unity.returncode,
        },
        "wall_sec": round(time.time() - t0, 2),
    }
    if not inspect_ran and "error" in inspect:
        summary["inspect_error"] = inspect["error"]

    print(json.dumps(summary, ensure_ascii=False))
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
