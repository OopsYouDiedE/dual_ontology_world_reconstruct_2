"""Standalone Godot test MCP. All test output is scoped to an owned run."""
import argparse
from contextlib import asynccontextmanager
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import subprocess
import sys
import time
from typing import Literal

from mcp.server.fastmcp import FastMCP, Image
import environment

ROOT = environment.ROOT
SCENE = "res://levels/whitebox/1-1/1-1.tscn"
SCENES = {
    "1-1": SCENE,
    "1-2": "res://levels/whitebox/1-2/1-2.tscn",
    "1-3": "res://levels/whitebox/1-3/1-3.tscn",
    "level1": SCENE,
    "level2": "res://levels/whitebox/1-2/1-2.tscn",
    "level3": "res://levels/whitebox/1-3/1-3.tscn",
    "controller_showcase": "res://levels/sandbox/test_controller_showcase/test_controller_showcase.tscn",
    "observation_testbed": "res://levels/sandbox/test_observation/test_observation.tscn",
    "quantum_rule_testbed": "res://levels/sandbox/test_quantum_rule/test_quantum_rule.tscn",
    "spin_rule_testbed": "res://levels/sandbox/test_spin_rule/test_spin_rule.tscn",
}
AUTOLOAD = 'GameMcp="*res://mcp/game/GameControl.gd"'
RENDERERS = ("forward_plus", "gl_compatibility")
DEFAULT_RENDERER = "forward_plus"  # 项目基准；无 GPU 的环境用 DV_MCP_RENDERER=gl_compatibility 显式降级


def pick_renderer(value=None):
    renderer = value or os.environ.get("DV_MCP_RENDERER", DEFAULT_RENDERER)
    if renderer not in RENDERERS:
        raise ValueError(f"renderer must be one of {RENDERERS}, got {renderer!r}")
    return renderer


def readiness(scene_key="1-1"):
    scene = SCENES[scene_key]
    project = (ROOT / "project.godot").read_text(encoding="utf-8-sig")
    match = re.search(r"(?ms)^\[autoload\][^\S\n]*\n(.*?)(?=^\[|\Z)", project)
    entries = [line.strip() for line in match[1].splitlines()
               if line.strip() and not line.lstrip().startswith(";")] if match else []
    reasons = []
    if not (ROOT / scene.removeprefix("res://")).is_file():
        reasons.append(f"Missing {scene}")
    if AUTOLOAD not in entries:
        reasons.append(f"Missing [autoload] entry: {AUTOLOAD}")
    renderer = pick_renderer()
    return {"ready": not reasons, "scene": scene, "renderer": renderer, "reasons": reasons}


class Run:
    def __init__(self, seed, *, scene_key="1-1", eval_review=False, eval_rehearse_warning=None, scene_args=(), renderer=None):
        self.scene = SCENES[scene_key]
        self.renderer = pick_renderer(renderer)
        godot = Path(environment.resolve_godot()).resolve()
        if os.name == "nt" and godot.name.lower().endswith("_console.exe"):
            godot = godot.with_name(godot.name[:-len("_console.exe")] + ".exe")
            if not godot.is_file():
                raise RuntimeError(f"Godot host executable missing: {godot}")
        self.id = secrets.token_hex(16)
        self.directory = ROOT / ".runtime" / "rogue-mcp" / self.id
        self.directory.mkdir(parents=True, exist_ok=False)
        self.sequence = 0
        self.project_sha = hashlib.sha256((ROOT / "project.godot").read_bytes()).hexdigest()
        env = os.environ.copy()
        profiles = ("APPDATA", "LOCALAPPDATA") if os.name == "nt" else ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")
        for key in profiles:
            folder = self.directory / "profile" / key.lower()
            folder.mkdir(parents=True)
            env[key] = str(folder)
        dotnet = environment.resolve_dotnet(required=False)
        if dotnet:
            env["DOTNET_ROOT"] = str(Path(dotnet).parent)
            env["PATH"] = str(Path(dotnet).parent) + os.pathsep + env.get("PATH", "")
        self.log = self.directory / "godot.log"
        command = [str(godot), "--path", str(ROOT), "--rendering-method", self.renderer,
                   "--language", "en", "--max-fps", "60", "--windowed", "--position", "-32000,-32000",
                   "--log-file", str(self.log), self.scene, "--", f"--rogue-mcp-dir={self.directory}", f"--run-seed={seed}"]
        if scene_key == "expedition" and eval_review:
            command.append("--expedition-b4-review")
        command.extend(scene_args)
        with (self.directory / "process.log").open("wb") as log:
            self.process = subprocess.Popen(command, cwd=ROOT, env=env, stdin=subprocess.DEVNULL,
                                            stdout=log, stderr=subprocess.STDOUT,
                                            creationflags=subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0)

    def request(self, operation, *, screenshot=False, timeout=15, **args):
        self.sequence += 1
        name = f"{self.sequence:06d}"
        with (self.directory / "timeline.jsonl").open("a", encoding="utf-8") as line:
            line.write(json.dumps(dict(args, id=name, operation=operation, at=round(time.time(), 3)), ensure_ascii=False) + "\n")
        request = self.directory / "request.json"
        temp = request.with_suffix(".tmp")
        temp.write_text(json.dumps(dict(args, id=name, operation=operation, screenshot=screenshot)), encoding="utf-8")
        for attempt in range(5):
            try:
                temp.replace(request)
                break
            except PermissionError:
                if attempt == 4:
                    raise
                time.sleep(0.05)
        reply = self.directory / f"{name}.json"
        deadline = time.monotonic() + timeout
        while True:
            try:
                # Windows can observe the atomic rename before its file handle is released.
                result = json.loads(reply.read_text(encoding="utf-8"))
                break
            except (FileNotFoundError, PermissionError, json.JSONDecodeError):
                pass
            code = self.process.poll()
            if code is not None or time.monotonic() >= deadline:
                tail = "\n".join(self.log.read_text(encoding="utf-8", errors="replace").splitlines()[-8:]) if self.log.is_file() else ""
                raise RuntimeError(f"Godot {'exited (' + str(code) + ')' if code is not None else 'timed out'}; log: {self.log}\n{tail}")
            time.sleep(.025)
        if (result.get("pid") != self.process.pid or result.get("project_sha256") != self.project_sha
                or Path(result.get("project_root", "")).resolve() != ROOT.resolve()
                or result.get("scene") != self.scene or result.get("renderer") != self.renderer
                or str(result.get("window_backend", "")).lower() in ("", "headless")):
            raise RuntimeError(f"Wrong scene, project, host or renderer: {result}; log: {self.log}")
        if result.get("error"):
            raise ValueError(result["error"])
        result.update(session_id=self.id, log=str(self.log))
        if screenshot:
            image = self.directory / f"{name}.png"
            if not image.is_file():
                raise RuntimeError(f"Godot did not produce screenshot; log: {self.log}")
            result["screenshot"] = str(image)
            return [json.dumps(result, ensure_ascii=False), Image(path=str(image))]
        return result

    def close(self):
        # Only the Popen child created for this connection is stopped.
        if self.process.poll() is None:
            self.process.terminate()
            try:
                self.process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                self.process.kill()
                self.process.wait(timeout=5)


def game_server():
    import threading
    lock = threading.Lock()
    run = None

    @asynccontextmanager
    async def lifespan(_server):
        nonlocal run
        try:
            yield {}
        finally:
            with lock:
                if run is not None:
                    run.close()
                    run = None

    server = FastMCP("dual-ontology-rogue", lifespan=lifespan)

    def owned(session_id):
        if run is None or run.id != session_id:
            raise ValueError("Use the session_id returned by on on this connection")
        return run

    @server.tool()
    def status() -> dict:
        """Check whether the default whitebox scene (1-1) and sole GameMcp autoload exist."""
        return readiness()

    @server.tool(structured_output=False)
    def on(seed: int = 1, screenshot: bool = True,
           scene: Literal["1-1", "1-2", "1-3", "level1", "level2", "level3",
                          "controller_showcase", "observation_testbed",
                          "quantum_rule_testbed", "spin_rule_testbed"] = "1-1",
           eval_review: bool = False, renderer: Literal["forward_plus", "gl_compatibility"] = "forward_plus"):
        """Open the selected test scene in a real window (Forward+ by default) with an isolated user profile."""
        nonlocal run
        with lock:
            if run is not None:
                raise ValueError("Close the current session before starting another")
            state = readiness(scene)
            if not state["ready"]:
                raise ValueError("; ".join(state["reasons"]))
            candidate = Run(seed, scene_key=scene, eval_review=eval_review, renderer=renderer)
            try:
                result = candidate.request("observe", screenshot=screenshot, timeout=40)
            except BaseException:
                candidate.close()
                raise
            run = candidate
            return result

    @server.tool(structured_output=False)
    def observe(session_id: str, screenshot: bool = True):
        """Read current scene state and optionally capture the real viewport."""
        with lock:
            return owned(session_id).request("observe", screenshot=screenshot)

    @server.tool(structured_output=False)
    def step(session_id: str, operation: Literal["action", "click", "wait", "look", "key"], action: str = "",
             x: float = 0, y: float = 0, frames: int = 1, screenshot: bool = True,
             dx: float = 0, dy: float = 0, keycode: int = 0, timeout: float = 15):
        """Press an InputMap action, click at viewport coordinates, move the mouse by dx/dy over the frames
        (look), tap a physical Godot keycode (key), or wait 1–120 process frames."""
        if not 1 <= frames <= 120:
            raise ValueError("frames must be 1–120")
        with lock:
            return owned(session_id).request(operation, screenshot=screenshot, timeout=timeout, action=action, x=x, y=y,
                                             frames=frames, dx=dx, dy=dy, keycode=keycode)

    @server.tool(structured_output=False)
    def steps(session_id: str, operations: list[dict], screenshot: bool = True):
        """Run several step operations in order and return only the last frame. Each item takes the same
        fields as step (operation, action, x, y, frames, dx, dy, keycode); at most 60 items."""
        if not 1 <= len(operations) <= 60:
            raise ValueError("operations must hold 1–60 items")
        allowed = {"operation", "action", "x", "y", "frames", "dx", "dy", "keycode"}
        for item in operations:
            if item.get("operation") not in ("action", "click", "wait", "look", "key"):
                raise ValueError(f"Bad operation: {item}")
            if set(item) - allowed or not 1 <= int(item.get("frames", 1)) <= 120:
                raise ValueError(f"Bad step item: {item}")
        with lock:
            host = owned(session_id)
            for index, item in enumerate(operations):
                last = index == len(operations) - 1
                kwargs = dict(action="", x=0, y=0, frames=1, dx=0, dy=0, keycode=0)
                kwargs.update({k: v for k, v in item.items() if k != "operation"})
                result = host.request(item["operation"], screenshot=screenshot and last, **kwargs)
            return result

    @server.tool()
    def close(session_id: str) -> dict:
        """Stop the owned Godot process; keep its screenshots and log."""
        nonlocal run
        with lock:
            host = owned(session_id)
            host.close()
            run = None
            return {"closed": True, "directory": str(host.directory)}

    return server


def environment_server():
    server = FastMCP("dual-ontology-environment")

    @server.tool()
    def prepare(local_copy: bool = False, with_blender: bool = False) -> dict:
        """Prepare the project-local Godot 4.8 .NET and .NET 10 runtime, optionally Blender."""
        return environment.prepare(local_copy=local_copy, with_blender=with_blender)

    return server


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--service", choices=["input", "environment"], default="input")
    parser.add_argument("--expected-project-root", type=Path)
    options = parser.parse_args()
    if options.expected_project_root and options.expected_project_root.resolve() != ROOT:
        parser.error(f"Expected project root does not match {ROOT}")
    (environment_server() if options.service == "environment" else game_server()).run()
