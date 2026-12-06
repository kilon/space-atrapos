---
name: publish-change
description: "publish change" - turn the pending changes into a patch inside the game (Patcher entry), then commit and push to GitHub. Use when the user says "publish change".
---

Follow CLAUDE.md's "Commands" and "Patches" sections:
0. Optimise first (CLAUDE.md "Commands": every publish command runs it): `python3 tools/fps_test.py` on a quiet machine
   (nothing else on the GPU - check nvidia-smi; if busy, say so and ask), every scenario against the bar ("Frame rate"),
   the slow ones profiled and fixed (each fix logged in pending.md, so it's in this patch).
1. `python3 tools/patch.py status`; read external/patcher/pending.md.
2. Write data/patches/<next id>_<name>.json (summary + infographic steps); screenshot the steps in the Patcher, fix overlaps.
3. `python3 tools/patch.py notes-template <scratch>/notes.json`, fill the review notes, `python3 tools/patch.py review ...`.
4. Run the editor tests (`python3 tools/test.py editor`; test_patcher), and `python3 tools/test.py cyclops` (notes current).
5. `python3 tools/patch.py baseline <id>` (joins the open version) - polish that version page.
6. `git add -A`, commit (the patch's title and summary, the Co-Authored-By line), `git push`.
Report each step's outcome.
