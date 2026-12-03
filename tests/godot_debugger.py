#!/usr/bin/env python3
"""Run tdebugger against a temporary real Godot project; requires localhost TCP.

Usage: python3 tests/godot_debugger.py
The temporary project and editor log are retained for inspection.
"""
import os
from pathlib import Path
import shutil
import signal
import socket
import subprocess
import tempfile
import time


def main():
    godot = shutil.which("godot") or "/opt/homebrew/bin/godot"
    # Do not accidentally attach to a user's already running editor.
    with socket.socket() as probe:
        probe.bind(("127.0.0.1", 6006))
    root = Path(tempfile.mkdtemp(prefix="darger-godot-"))
    (root / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="DAP verification"\n'
        'run/main_scene="res://main.tscn"\n[rendering]\n'
        'renderer/rendering_method="gl_compatibility"\n')
    (root / "main.tscn").write_text(
        '[gd_scene load_steps=2 format=3]\n'
        '[ext_resource type="Script" path="res://main.gd" id="1"]\n'
        '[node name="Main" type="Node"]\nscript = ExtResource("1")\n')
    (root / "main.gd").write_text(
        'extends Node\n\nfunc _ready():\n    var speed = 200\n'
        '    speed += 1\n    print(speed)\n    for i in range(3):\n'
        '        speed += i\n    get_tree().quit()\n')
    print("Godot project:", root, flush=True)
    with (root / "editor.log").open("w") as log:
        editor = subprocess.Popen(
            [godot, "--headless", "--editor", "--path", str(root)],
            stdout=log, stderr=log, start_new_session=True)
        try:
            deadline = time.monotonic() + 20
            while True:
                if editor.poll() is not None:
                    raise RuntimeError("Godot exited; see " + str(root / "editor.log"))
                try:
                    with socket.create_connection(("127.0.0.1", 6006), timeout=0.2):
                        break
                except OSError:
                    if time.monotonic() >= deadline:
                        raise RuntimeError("Godot DAP did not listen on port 6006")
                    time.sleep(0.1)
            time.sleep(1)  # let the editor finish its initial filesystem scan
            env = dict(os.environ, DARGER_TEST_GODOT_PROJECT=str(root))
            return subprocess.run(
                ["nim", "r", "tests/tdebugger.nim"], env=env, timeout=90,
                cwd=Path(__file__).resolve().parent.parent).returncode
        finally:
            try:
                os.killpg(editor.pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
            try:
                editor.wait(timeout=5)
            except subprocess.TimeoutExpired:
                os.killpg(editor.pid, signal.SIGKILL)
                editor.wait()
            print("Godot stopped:", editor.returncode, flush=True)


if __name__ == "__main__":
    raise SystemExit(main())
