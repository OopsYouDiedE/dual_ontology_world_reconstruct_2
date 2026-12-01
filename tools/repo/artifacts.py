"""Shared helpers for writing build/test artifacts under ``artifacts/``.

New tools should create their output directory with :func:`artifact_dir` so every
run lands in ``artifacts/<category>/<YYYYMMDD>-<tag>/``.  That uniform shape is what
``tools/repo/artifacts_retention.py`` groups into series when pruning old runs.

Usage from another tool (scripts run with ``python -I`` do not get their own
directory on ``sys.path``, so add ``tools/repo`` explicitly)::

    sys.path.insert(0, str(ROOT / "tools" / "repo"))
    from artifacts import artifact_dir
    out = artifact_dir("acceptance", "wake-window-yard")
"""
from __future__ import annotations

import datetime as _dt
import re
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
_SLUG = re.compile(r"[^a-z0-9._-]+")


def slug(text: str) -> str:
    """Lower-case, filesystem-safe slug (``a-z 0-9 . _ -``); never empty."""
    value = _SLUG.sub("-", str(text).strip().lower()).strip("-.")
    if not value:
        raise ValueError(f"cannot build an artifact slug from {text!r}")
    return value


def artifact_dir(category: str, tag: str, *, root: Path | str | None = None,
                 date: _dt.date | None = None, create: bool = True) -> Path:
    """Return ``<root>/artifacts/<category>/<YYYYMMDD>-<tag>/``.

    ``category`` may contain ``/`` for nested categories (``evaluation/runs``).
    ``root`` defaults to the repository root; ``date`` defaults to today.
    If the directory already exists a numeric ``-2``, ``-3`` ... suffix is *not*
    added: re-running the same tag on the same day reuses the folder.
    """
    parts = [slug(p) for p in str(category).replace("\\", "/").split("/") if p.strip()]
    if not parts:
        raise ValueError("artifact category must not be empty")
    stamp = (date or _dt.date.today()).strftime("%Y%m%d")
    base = Path(root) if root is not None else REPO_ROOT
    path = base.joinpath("artifacts", *parts, f"{stamp}-{slug(tag)}")
    if create:
        path.mkdir(parents=True, exist_ok=True)
    return path
