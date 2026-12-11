#!/usr/bin/env python3
"""Claude Code hooks for the golden rule (tools/load_guard.py - the user's games come first).

SessionStart: the load guard started if it isn't running. PreToolUse (Bash): before a heavy command - a Godot (other
than the user's playtest), the test suite, fps_test, the bot window, a bake, an export - the guard made sure of (started
if it died), so what the command starts is slowed while the user games (never refused, never frozen - the user's call,
2026-12-11). Never blocks, even on its own errors.
"""
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
STATE = os.path.expanduser("~/.cache/space-atrapos-guard/state.json")
HEAVY = re.compile(r"(^|[\s;&|(/])godot[^\s]*\s|tools/test\.py|fps_test|bot_window\.py|bake_characters|ship_sheet|--export-release|--export-debug", re.I)


def main() -> None:
    try:
        ev = json.load(sys.stdin)
    except Exception:
        ev = {}
    name = ev.get("hook_event_name", "")
    if name == "SessionStart" or len(sys.argv) > 1 and sys.argv[1] == "start":
        subprocess.run([sys.executable, os.path.join(HERE, "load_guard.py"), "ensure"], capture_output=True, timeout=10)
        return
    if name != "PreToolUse":
        return
    cmd = str((ev.get("tool_input") or {}).get("command", ""))
    if not HEAVY.search(cmd) or "--playtest" in cmd or "load_guard" in cmd:
        return
    subprocess.Popen([sys.executable, os.path.join(HERE, "load_guard.py"), "ensure"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

if __name__ == "__main__":
    try:
        main()
    except Exception:
        pass
