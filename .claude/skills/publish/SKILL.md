---
name: publish
description: "publish" - everything - optimise (the whole test suite + frame rate), "publish change" (patch entry, commit, push), then "publish game" (builds, itch.io + GitHub release). Use when the user says "publish".
---

1. Optimise (CLAUDE.md "Commands"): the whole test suite (`python3 tools/test.py` - test_patcher and the Cyclops notes
   included; failures fixed) and the frame rate (`python3 tools/fps_test.py`, quiet GPU) - its fixes go into this patch.
2. The publish-change skill's steps (patch entry, baseline, commit, push).
3. The publish-game skill's steps (its step 0 already done): builds, itch.io, the GitHub release.
Report each part's outcome at the end (and anything that failed, e.g. itch needing a login).
