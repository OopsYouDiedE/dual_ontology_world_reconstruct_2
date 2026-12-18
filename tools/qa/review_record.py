"""Validate a human/AI review record without automatically judging art."""
import argparse
import json
from pathlib import Path

FIELDS = ("baseline", "candidate", "reviewer", "samples")
OBS = {"保持", "退化", "改进", "无法判断"}
def check(record):
    errors = []
    if not isinstance(record, dict):
        return ["record must be an object"]
    for key in FIELDS:
        if not record.get(key):
            errors.append(f"missing {key}")
    if record.get("reviewer") not in {"human", "ai"}:
        errors.append("reviewer must be human or ai")
    rows = record.get("samples")
    if not isinstance(rows, list):
        return errors + ["samples must be an array"]
    seen = set()
    for idx, row in enumerate(rows):
        if not isinstance(row, dict):
            errors.append(f"samples[{idx}] must be an object")
            continue
        name = row.get("sample_id")
        if not isinstance(name, str) or not name.strip() or name in seen:
            errors.append(f"samples[{idx}]: missing or repeated sample_id")
        else:
            seen.add(name)
        for key in ("image", "region", "reason"):
            if not isinstance(row.get(key), str) or not row[key].strip():
                errors.append(f"samples[{idx}]: missing {key}")
        if row.get("finding") not in list(OBS):
            errors.append(f"samples[{idx}]: invalid finding")
        if row.get("confidence") not in ("high", "medium", "low"):
            errors.append(f"samples[{idx}]: invalid confidence")
    return errors

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("record", type=Path)
    path = ap.parse_args().record
    try:
        errors = check(json.loads(path.read_text(encoding="utf-8")))
    except (OSError, ValueError) as exc:
        errors = [str(exc)]
    print(json.dumps({"format_ok": not errors, "errors": errors}, ensure_ascii=False))
    raise SystemExit(bool(errors))
