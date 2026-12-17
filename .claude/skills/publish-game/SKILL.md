---
name: publish-game
description: "publish game" - export the game and publish it online - itch.io (Linux, Windows - never a web version) and a GitHub release (Windows, Linux), versioned names. Use when the user says "publish game".
---

Follow CLAUDE.md's "Commands" section (the timing rule: `python3 tools/publish_timer.py start "publish game"`, a `phase`
for every step below, `end` and its table in the report; "Fast publishes") and the release-builds-itch /
publish-game-github-releases memories:
0a. Before anything heavy:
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
0. Optimise first (CLAUDE.md "Commands": "publish game" and "publish" run it - "publish change" doesn't): the whole test
   suite (`python3 tools/test.py --if-changed`, test_patcher included; failures fixed, then only
   `--failed` + the touched files' tests), `python3 tools/load_test.py --if-changed` (loading times + memory, log kept whole:
   > ~/space-atrapos-builds/perf/p<id>.log - CLAUDE.md "Performance") and `python3 tools/fps_test.py --if-changed`
   (log kept whole: > ~/space-atrapos-builds/fps/p<id>.log) on a quiet machine (cleared as in 0a - nothing else on the GPU; only a game the user is playing is left, then say so), every scenario against the bar,
   the slow ones fixed. Fixes made: publish them as a change first (the publish-change skill) so the build has them.
1. The version: the open version file's id (data/patches/version_*.json, "open": true) and the newest patch id.
   Warn if `python3 tools/patch.py status` shows unpublished changes (they won't be in this build).
2. Export Linux / Windows Desktop from a clean `git worktree` of the pushed commit (.godot copied in,
   `godot --headless --import` first, then `godot --headless --path . -s tools/bake_characters.gd` - the characters made by
   code, baked into art/characters/<signature>/ (git-ignored: without it the players' game makes them at the title), and beside it
   `godot --headless --path . -s tools/bake_ecurves.gd` - the ECurve models of the catalogue (looks with `EC_BAKE`) meshed into
   art/ecurves/<key>.res (git-ignored; else the players' game meshes them on workers the first time); Linux windowed with `-- --bot --mute` for the shader baker); zip as
   SpaceAtrapos-<version>-p<patch>-{linux,windows}.zip in ~/space-atrapos-builds. NO Web export (the rule since 2026-12-07).
3. (No web probe - there is no web version.)
4. itch.io via the driver (the user logs in themselves): upload the two, delete the old uploads, set p_linux / p_windows
   and display names, Save, verify after reload (the project's kind stays "Downloadable").
5. `gh release create v<version>-p<patch> <windows zip> <linux zip> --target main --title "Space Atrapos <version> (patch <patch>) - <title>" --notes-file ...` run inside the repo.
Report each step's outcome.
