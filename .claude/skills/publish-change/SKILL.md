---
name: publish-change
description: "publish change" - fast (a few minutes at most): the pending changes as a patch inside the game (Patcher entry, drafted from pending.md), committed and pushed. No tests, no optimise, no builds or releases. Use when the user says "publish change".
---

A few minutes at most (the user's rule, 2026-12-08 - CLAUDE.md "Commands"). NO test runs, NO fps_test / optimise, NO
screenshots, NO agents, NO hand-written per-hunk review notes, NO builds, NO GitHub release.
0. `python3 tools/publish_timer.py start "publish change"` (skip when inside "publish": just a `phase`).
1. The next id: the newest data/patches/<id>_*.json + 1. Name it from pending.md's main change.
2. `python3 tools/patch.py draft <id> <name> "<Title>"` - drafted from external/patcher/pending.md (a step a logged change,
   diagrams that pass the Patcher's lint, 3+ steps).
3. Read the draft; rewrite its "summary" into one good paragraph (100+ characters, what the player gets); fix a step's
   title or text only where it reads badly. Keep diagram labels to 34 characters or fewer.
4. `python3 tools/patch.py publish data/patches/<file>.json` - checks, the review (--auto), baseline, git add -A, commit,
   push, in seconds. If it stops on a check, fix the entry and run it again.
5. `python3 tools/publish_timer.py end` - its table in the report.
Report: the patch id and title, the commit hash, pushed, and the timing table.
