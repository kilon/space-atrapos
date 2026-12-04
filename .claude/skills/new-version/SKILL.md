---
name: new-version
description: "new version" - name the version being filled (versions hold exactly 24 patches; the 25th starts the next one by itself). Use when the user says "new version" (optionally with a name).
---

Follow CLAUDE.md's "Commands" and the Patches section's versions paragraph. Since 2026-12-03 every version holds
exactly 24 patches: `tools/patch.py baseline` starts the next version itself when the open one is full (VERSION_SIZE).
So "new version" never closes a version early:
1. Find the open version (data/patches/version_*.json with "open": true).
2. Give it the user's title (else a fitting one): rename the file to version_<id>_<snake_name>.json, set "title", and
   reword the summary's opening to fit.
3. Run test_patcher (`godot --headless --path . -s tests/run_tests.gd -- test_patcher`, scratch XDG_DATA_HOME).
4. Log it in external/patcher/pending.md; it is committed with the next "publish change".
