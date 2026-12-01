"""Point this clone's git hooks at tools/repo/hooks (pre-commit: path_guard check + architecture audit).

Usage (once per clone, from anywhere inside the repo):
    python tools/repo/install_hooks.py            # install
    python tools/repo/install_hooks.py --uninstall
"""
import subprocess
import sys
from pathlib import Path

HOOKS_PATH = "tools/repo/hooks"


def git(*args: str) -> str:
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout.strip()


def main() -> int:
    root = Path(git("rev-parse", "--show-toplevel"))
    if "--uninstall" in sys.argv[1:]:
        subprocess.run(["git", "-C", str(root), "config", "--unset", "core.hooksPath"], check=False)
        print("core.hooksPath unset; git uses .git/hooks again.")
        return 0
    hook = root / HOOKS_PATH / "pre-commit"
    if not hook.is_file():
        print(f"missing {hook}", file=sys.stderr)
        return 1
    git("-C", str(root), "config", "core.hooksPath", HOOKS_PATH)
    hook.chmod(hook.stat().st_mode | 0o111)
    print(f"core.hooksPath = {HOOKS_PATH}  (pre-commit runs path_guard check.gd + architecture audit)")
    print("Godot: $GODOT, else .runtime/godot/4.7.2/ of this or the main checkout, else PATH; missing Godot only prints a notice.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
