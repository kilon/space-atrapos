---
name: publish
description: "publish" - everything - optimise (the whole test suite + frame rate), "publish change" (patch entry, commit, push), then "publish game" (builds, itch.io + GitHub release), timed phase by phase. Use when the user says "publish".
---

Target: about 20 minutes. Timed throughout (CLAUDE.md "Commands": the timing rule and "Fast publishes").
0. `python3 tools/publish_timer.py start "publish"`.
1. `phase "tests: whole suite"` - `python3 tools/test.py --if-changed` (run in the background; a hung process is killed
   after 5 min). Failures: fix (its own `phase "fix: ..."`; tell the user it holds things up), then `python3 tools/test.py
   --failed` and the touched files' tests only - never the whole suite again.
2. `phase "frame rate"` - check nvidia-smi (quiet GPU), `python3 tools/fps_test.py > ~/space-atrapos-builds/fps/p<id>.log`
   (whole log kept). Misses: re-run that scenario alone once; compare with the previous ~/space-atrapos-builds/fps/p*.log -
   in the last release too: report, don't fix here.
3. `phase "publish change"` - the publish-change skill's steps (patch.py draft / polish summary / patch.py publish).
4. The publish-game skill's steps 1-5 (its step 0 done), a `phase` each: builds, itch.io, GitHub release.
5. `python3 tools/publish_timer.py end` - give the user its table: each phase's time and share, the gaps explained, what
   to cut next time; and each part's outcome (and anything that failed, e.g. itch needing a login).
