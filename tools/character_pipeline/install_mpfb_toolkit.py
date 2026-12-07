"""Install the project's MPFB toolkit (`mpfb_detective/`) as a local Blender extension.

Run once inside Blender 4.2+ (MPFB 2 already installed):

    blender --python tools/character_pipeline/install_mpfb_toolkit.py -- --save

It adds a local extension repository (default `<user extensions>/project_toolkit`), links
`mpfb_detective` into it (directory junction on Windows, symlink elsewhere) so edits in this
repository apply after a Blender restart, and enables the extension. `--save` writes the
preferences; `--repo-dir DIR` puts the repository elsewhere. The panel appears in the MPFB
sidebar tab as "角色工具包（项目）".
"""
from __future__ import annotations

import argparse
import os
import sys
from pathlib import Path

import addon_utils
import bpy

SOURCE = Path(__file__).resolve().parent / "mpfb_detective"
REPO_MODULE = "project_toolkit"
PACKAGE = f"bl_ext.{REPO_MODULE}.mpfb_detective"


def link_dir(source: Path, link: Path):
    if os.path.lexists(link):
        if Path(os.path.realpath(link)) == source.resolve():
            return
        raise SystemExit(f"{link} exists and does not point at {source}")
    link.parent.mkdir(parents=True, exist_ok=True)
    if os.name == "nt":
        import _winapi
        _winapi.CreateJunction(str(source), str(link))
    else:
        os.symlink(source, link, target_is_directory=True)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo-dir", default="")
    ap.add_argument("--save", action="store_true")
    args, _ = ap.parse_known_args(argv)

    repos = bpy.context.preferences.extensions.repos
    repo = next((r for r in repos if r.module == REPO_MODULE), None)
    if repo is None:
        repo = repos.new(name="Project toolkit", module=REPO_MODULE, custom_directory=args.repo_dir, source="USER")
    if args.repo_dir:
        repo.use_custom_directory = True
        repo.custom_directory = args.repo_dir
    repo.enabled = True
    link_dir(SOURCE, Path(repo.directory) / "mpfb_detective")
    addon_utils.modules_refresh()
    if addon_utils.enable(PACKAGE, default_set=True, handle_error=None) is None:
        raise SystemExit(f"could not enable {PACKAGE}")
    if args.save:
        bpy.ops.wm.save_userpref()
    print("TOOLKIT_INSTALLED", repo.directory, PACKAGE)


main()
