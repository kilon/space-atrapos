---
name: publish
description: "publish" - everything - optimise (the whole test suite + loading times, memory and frame rate), "publish change" (patch entry, commit, push), then "publish game" (builds, itch.io + GitHub release), timed phase by phase. Use when the user says "publish".
---

Target: about 20 minutes. Timed throughout (CLAUDE.md "Commands": the timing rule and "Fast publishes"); the report shows
`publish_timer.py report 20 publish` (history). The user may say pause / stop at any moment: `python3 tools/load_guard.py
pause` at once (resume: `resume`; stop: pause, TaskStop, kill my Godots, timer note + end) - CLAUDE.md "optimise".
0. `python3 tools/publish_timer.py start "publish"`.
   **The next-publish list**: read `external/patcher/next_publish.md` and do its items first (each its own `phase`),
   then strike them off there.
   **Clear the machine first** (the user's standing permission, 2026-12-17: "the permission to close my playtest or any
   window i have open that is interfering with the publish process" - no asking): before the suite and before the FIRST
   fps_test run, look at what's on the GPU / CPU (`nvidia-smi --query-compute-apps=pid,process_name,used_memory
   --format=csv`, `ps -eo pid,pcpu,args --sort=-pcpu | head`). Their playtest (`--playtest`): save it first through
   LiveLink (`CosmosGame.save(cosmos)`), back up their user data, write the resume file (memory close-playtest-for-tests),
   then quit it with `Jobs.quit_when_quiet(tree)` over LiveLink (port 6070). Any other window of theirs eating the GPU / CPU
   (another Godot, an editor's preview, a video): close it gracefully (its own quit, else SIGTERM by pid - never pkill -f on
   a pattern). My bot window too (port 6072). The one exception is the golden rule: a game they are PLAYING right now
   (pgrep rivals / steam games / proton / gamescope) is never closed - the publish slows down instead. Say in the report
   what was closed. Afterwards (unless the user asked to shut down) reopen their playtest with the playtest form so it
   comes back where they were.
1. `phase "tests: whole suite"` - `python3 tools/test.py --if-changed` (run in the background; a hung process is killed
   after 5 min). Failures: fix (its own `phase "fix: ..."`; tell the user it holds things up), then `python3 tools/test.py
   --failed` and the touched files' tests only - never the whole suite again.
2. `phase "loading + memory"` - the machine cleared (step 0), `python3 tools/load_test.py --if-changed` (it appends its report to ~/space-atrapos-builds/perf/p<id>.log itself; external/reports/optimise_log.md read first)
   (start, New game, Continue, Morpheas - times and RAM / VRAM against CLAUDE.md "Performance"'s bars and the baseline).
   Then `phase "frame rate"` - nvidia-smi quiet, `python3 tools/fps_test.py --if-changed > ~/space-atrapos-builds/fps/p<id>.log`
   (whole log kept). Misses: re-run that scenario alone once; compare with the previous ~/space-atrapos-builds/fps/p*.log -
   in the last release too: report, don't fix here.
3. `phase "publish change"` - the publish-change skill's steps (patch.py draft / polish summary / patch.py publish).
4. The publish-game skill's steps 1-5 (its step 0 done), a `phase` each: builds, itch.io, GitHub release.
5. `python3 tools/publish_timer.py end` - give the user its table: each phase's time and share, the gaps explained, what
   to cut next time; and each part's outcome (and anything that failed, e.g. itch needing a login).
