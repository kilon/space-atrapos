---
name: publish-game
description: "publish game" - export the game and publish it online - itch.io (Linux, Windows, Web) and a GitHub release (Windows, Linux), versioned names. Use when the user says "publish game".
---

Follow CLAUDE.md's "Commands" section and the release-builds-itch / publish-game-github-releases memories:
0. Optimise first (CLAUDE.md "Commands": every publish command runs it): `python3 tools/fps_test.py` on a quiet machine
   (nothing else on the GPU - check nvidia-smi; if busy, say so and ask), every scenario against the bar, the slow ones
   fixed. Fixes made: publish them as a change first (the publish-change skill) so the build has them.
1. The version: the open version file's id (data/patches/version_*.json, "open": true) and the newest patch id.
   Warn if `python3 tools/patch.py status` shows unpublished changes (they won't be in this build).
2. Export Linux / Windows Desktop / Web from a clean `git worktree` of the pushed commit (.godot copied in,
   `godot --headless --import` first); zip as SpaceAtrapos-<version>-p<patch>-{linux,windows,web}.zip in ~/space-atrapos-builds.
3. Probe the web build locally (COOP/COEP server + /usr/bin/chromium): the title at 60 FPS, no console errors.
4. itch.io via the driver (the user logs in themselves): upload the three, delete the old uploads, set p_linux / p_windows /
   embed and display names, Save, verify after reload.
5. `gh release create v<version>-p<patch> <windows zip> <linux zip> --target main --title "Space Atrapos <version> (patch <patch>) - <title>" --notes-file ...` run inside the repo.
Report each step's outcome.
