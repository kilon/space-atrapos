---
name: new-version
description: "new version" - start a new version of the game that future patches join. Use when the user says "new version" (optionally with a name).
---

Follow CLAUDE.md's "Commands" and the Patches section's versions paragraph:
1. Find the open version (data/patches/version_*.json with "open": true; e.g. 0.32). The new id is the next one (0.33).
2. Write data/patches/version_<id>_<snake_name>.json: kind "version", id, title (the user's words, else a fitting one),
   date (today), a short summary saying what the version is about (it grows as patches join), "patches": [], "steps": [],
   "open": true. Remove "open" from the old version file.
3. Run `python3 tools/test.py editor` (test_patcher).
4. Log it in external/patcher/pending.md; it is committed with the next "publish change".
