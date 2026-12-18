#!/usr/bin/env python3
"""Run one isolated prologue acceptance tier; stdout is a versioned JSON receipt."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def contained(project, uri):
    if not isinstance(uri, str) or not uri.startswith("res://"):
        raise ValueError("expected res:// repository path")
    p = (project / uri[6:]).resolve()
    if not p.is_relative_to(project) or not p.is_file():
        raise ValueError(uri + " missing or outside project")
    return p

def manifest(project, result, contract, expected_hash):
    if contract is None:
        result.update(status="not_configured", reason="No approved formal objective / launcher / destination contract supplied.")
        return None
    try:
        data = json.loads(contract.read_text())
        requirements = {"entry": ".tscn", "exit_destination": ".tscn", "source_document": None, "verifier": ".gd"}
        files = {key: contained(project, data[key]) for key in requirements}
        for key, ext in requirements.items():
            if ext and files[key].suffix != ext:
                raise ValueError(key + " has wrong extension")
        if files["entry"] == files["exit_destination"] or any(
            "/sandbox/" in data[k] or "Preview" in files[k].stem for k in ("entry", "exit_destination")
        ):
            raise ValueError("formal entry/exit cannot use the sandbox, preview or same scene")
        if not expected_hash or sha(files["source_document"]) != expected_hash:
            raise ValueError("pass --approved-source-sha256 with the objective-source SHA from independent approval")
        targets = data["objectives"]
        if not isinstance(targets, list) or not targets or any(not isinstance(t, dict) for t in targets):
            raise ValueError("expect nonempty sourced objectives")
        source = files["source_document"].read_text()
        ids = set()
        for t in targets:
            if not isinstance(t.get("id"), str) or not t["id"] or t["id"] in ids:
                raise ValueError("objective IDs must be unique nonempty strings")
            if not isinstance(t.get("quote"), str) or not t["quote"].strip() or t["quote"] not in source:
                raise ValueError("each objective needs a verbatim source quote")
            ids.add(t["id"])
        result["formal_contract"] = {"entry": data["entry"], "exit_destination": data["exit_destination"],
                                     "source_sha256": expected_hash, "verifier_sha256": sha(files["verifier"]),
                                     "objective_ids": sorted(ids)}
        return files["verifier"], data
    except (OSError, ValueError, KeyError, TypeError) as e:
        result.update(status="not_configured", reason=str(e))
        return None

def run(args):
    project = args.project.resolve()
    result = {"version": 1, "tier": args.tier, "status": "not_executed"}
    verifier = Path(__file__).with_name("prologue-boundary-guard.gd")
    formal = None
    if args.tier == "formal":
        approved = manifest(project, result, args.contract, args.approved_source_sha256)
        if approved is None:
            return result
        verifier, formal = approved
    else:
        result["scope"] = "Preview boundary only: sandbox launcher, once-only last location signal, no completion or tower interior transition."
    if not args.execute:
        result["reason"] = "Execution not requested."
        return result
    if not verifier.is_file() or not (project / "project.godot").is_file():
        result["reason"] = "Missing test script or project.godot."
        return result
    with tempfile.TemporaryDirectory(prefix="prologue-accept-") as tmp:
        kwargs = {"XDG_CONFIG_HOME": tmp, "XDG_DATA_HOME": tmp, "XDG_CACHE_HOME": tmp}
        command = [args.godot, "--headless", "--max-fps", "60", "--path", str(project), "--script", str(verifier),
                   "--", "--no-mouse-capture", "--no-rule-save"]
        if formal:
            command.extend(["--formal-contract=" + str(args.contract.resolve())])
        try:
            p = subprocess.run(command, capture_output=True, text=True, env={**os.environ, **kwargs}, timeout=30)
        except (OSError, subprocess.TimeoutExpired) as e:
            result["reason"] = str(e)
            return result
    result.update(returncode=p.returncode, output=p.stdout + p.stderr)
    if not formal:
        # A process eating the timeout or quit-after is never a pass.
        m = re.search(r"^BOUNDARY SUMMARY (\d+) checks (\d+) failing", p.stdout, re.M)
        ok = bool(p.returncode == 0 and m and m.group(1,2) == ("8","0"))
    else:
        prefix = "FORMAL_EVIDENCE="
        receipts = [line[len(prefix):] for line in p.stdout.splitlines() if line.startswith(prefix)]
        try:
            record = json.loads(receipts[0]) if len(receipts) == 1 else {}
            ok = bool(p.returncode == 0 and record.get("entry_observed") == formal["entry"] and
                      record.get("exit_observed") == formal["exit_destination"] and
                      isinstance(record.get("observed_objective_transitions"), dict) and
                      record["observed_objective_transitions"] == {x["id"]: True for x in formal["objectives"]} and
                      record.get("all_observations_from_runtime") is True)
        except (ValueError, AttributeError, TypeError):
            ok = False
    result["status"] = "pass" if ok else "fail"
    return result

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("tier", choices=["preview","formal"])
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--godot", default="godot")
    p.add_argument("--execute", action="store_true")
    p.add_argument("--contract", type=Path)
    p.add_argument("--approved-source-sha256")
    a=p.parse_args()
    report=run(a)
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return {"pass":0, "fail":1, "not_configured":2, "not_executed":3}[report["status"]]
if __name__=="__main__":
    raise SystemExit(main())
