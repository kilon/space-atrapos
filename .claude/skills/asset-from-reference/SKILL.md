---
name: asset-from-reference
description: Build or refine a game asset (an ECurve look) from reference pictures, accuracy to the pictures first - forms traced from them, never simplistic shapes - in measured passes, a builder agent and an evaluator agent taking turns, the user's corrections (words, grid cells, part names, Morpheas annotation strokes) worked first. Use when the user gives reference images to model, asks to improve an asset against its reference, or gives corrections for one.
---

# An asset from its reference

The goal is **the picture, in 3D** - its silhouette from every view given, its proportions, its forms and its colours.
Not "a creature like it", not a stack of primitives that roughly fills its box. Every step is measured
(`tools/ref_compare.py`) and judged by a second pair of eyes that didn't build it.

Linux only (the tracing needs the art venv - ~/.local/share/space-atrapos-art/venv; ref_compare.py switches to it):
assets are built here once, the game uses them on every platform.

**First, every time (the GOLDEN RULE):** `nvidia-smi --query-gpu=utilization.gpu,memory.used --format=csv,noheader`,
`free -g`, `pgrep -af -i "rivals|steam_app|wine|proton|gamescope"`. Renders go through my one bot window
(`python3 tools/bot_window.py` opens it; LIVE_PORT 6072) - never a window of its own. Agents strictly **one at a
time** (the builder, then the evaluator - never both); while the user games, the light way only. Every brief repeats this.

## 1. The workspace and the reading (me, before any code)

1. Look at every reference picture yourself (Read). Find each view's crop on the sheet:
   `python3 tools/ref_compare.py measure IMAGE@x,y,w,h` - the silhouette must not touch the crop's edge.
   The renders' views are fixed (front = its face, -Z; left = its left side, front to the picture's left; right: front
   to the right; top: front up) - a reference drawn otherwise gets `:rot180` / `:flipx`... (`--help`).
2. `python3 tools/ref_compare.py init <asset> --look <name> --ref front=IMG@crop --ref left=IMG@crop:flipx ...
   --height <metres> --palette <palette>` -> external/refs/<asset>/ (asset.json, refs/, brief.md, corrections.md, log.md).
   The height is a decision (the game's scale: 10 m a map unit, a person 1.8 m) - say why in the brief.
3. Write **brief.md** (its headings are the checklist): what makes it itself (the 3-5 features it's recognised by -
   these come out exactly right first), proportions measured as ratios (`profile`, `outline`, `measure` on each view),
   the parts in build order with **the form each one is made by** (below), the colours (`palette`), and what the pictures
   don't show, decided with a reason.
4. **ChatGPT prompts, every time (a rule, 2026-12-16 - the user pastes them by hand; never automate the browser, never
   the API):** `python3 tools/gpt_prompts.py <asset> --subject "a <what it is>" [--kind creature|character|ship...]`
   writes external/refs/<asset>/gpt/prompts.md (the chatgpt-image skill - "chatgpt image" - starts a new asset from its first prompt, the sheet) - give the user that file's path and the prompts in order (lines first:
   it's imported by `ref_compare.py inks`; then parts, depth, albedo, ortho). When they say an image is saved, import /
   read it (gpt/<job>.png) before the next pass. Templates: tools/gpt_prompts.json.
5. Show the user the crops and the brief's "what makes it itself" in a few lines; go on unless they object.

## 2. Tracing: every shape followed exactly (the builder's rules)

The model follows the reference's traces, not an impression of it: **the outline 100%** (the bars below), and every
feature that isn't the outline traced on its own and built on its trace. All of it with `python3 tools/ref_compare.py`
(`--help`: the frame, the kinds, regions as grid cells "C4:D5" or pixels "x,y,w,h"; ref_trace.py does the work).

1. **The silhouette, every view** - `trace <asset> <view> outline --kind outline` (every boundary pixel). The masses
   are BUILT from the outlines, so they match by construction: `hull <asset> NAME --axis z --stations 40 --left R
   --top R` gives, at each station along a part, its exact span in each view - loft sections (superellipse / egg)
   through those four extremes fill the side and top outlines exactly at every station (the body and tail on the
   length, a leg or a neck on its own axis with --axis y and the regions holding just it). Regions must hold the
   whole part and nothing else (a grid line through the belly gives a flat belly). More stations where the outline
   turns. Flat pieces (a frill, a fin, an ear): `trace ... --kind part` / `outline` -> `K.plate` on the traced points.
2. **Parts with their own outline, traced apart** - each foot (`--kind part --region` round just that foot, in every
   view it shows in), the horns, the frill's rim, the tail's tip, a hand, an ear. Each built on its trace: the foot a
   loft through hull sections of its own region (`hull FOOT_FL --axis y --left R --front R`), its sole the part trace.
3. **Nails, claws, hooves - a trace each**: `--kind shape --light` (or --dark) in a tight pixel region round each one
   (zoom the reference to find it); its points are its outline - the nail made on it (a plate / loft on that outline),
   placed where the trace says.
4. **Eyes and mouth from their shadows** - an eye: `--kind shape --ring --region <tight, centred on it>` (rays from its
   centre to the first crease: the lid opening; `--nth 2`: the socket round it); a nostril likewise; the mouth's line:
   `--kind line` in a region along it (the dark crease, thinned and traced). Built exactly there: the eye's opening cut /
   lidded on that outline, the mouth a crease (a groove of quads) along that line.
5. **Wrinkles, skin folds, ridges, scales - the details inside the outline**: `features <asset> <view>` finds the
   creases (L#, dark ridges at fold scale) and blobs (B#) over the whole silhouette and numbers them in
   detect_<view>.png; look at it next to the reference, keep the real ones by name: `trace <asset> <view> fold_neck1
   --from L7` (or trace them yourself with `--kind line --region`). Each becomes geometry on its line: a raised fold /
   a groove / a ridge of quads following the traced polyline over the surface.
6. **Into 3D**: a trace's points come in the model's frame (`traces <asset> --gd`: consts; the view's depth axis free).
   The depth: the same feature traced in another view (the same name in two views gives its 3D centre), else the
   surface under it (the hull section at that station). Every trace is scored each pass: the render's own outline /
   shape / crease found in the same place, distances both ways in % of the height (traces_<view>.png shows the trace
   on the reference and on the render, red when it misses).

**The bars** (`pass` prints them; MATCH when held): silhouettes iou >= 0.97, aspect 0.99-1.01, widths within 2%, the
outline's distance mean <= 0.3% and max <= 1% of the height (the worst grid cells listed - fix those first); each part
trace 0.5 / 1.5%, each shape and line 1 / 2.5% (mean / max). A trace "NOT FOUND in the render" is a feature missing.

- **No part detached unless the reference shows it so** (the user's rule, 2026-12-16): every horn, knob, nail, fold,
  eye, tooth, spine grows out of the surface it sits on - sunk into it or lofted from it, never floating beside it or
  merely touching at a point. Only what the pictures show apart (a loose strap, a separate weapon) may be. Every pass
  checks: "DETACHED: ..." (objects whose bounds touch nothing of the body) and a view whose silhouette has more
  separate pieces than the reference's - both fail the bars.
- **Forbidden as final forms:** a plain box / cylinder / sphere / cone standing for a part that isn't one in the picture;
  one radius along a part that tapers or bulges; a straight axis where the picture's curves; parts merely touching where
  the picture shows them flowing into each other (blend them: a shared loft, a fillet section, one skin); symmetry where
  the picture shows none; "detail" as noise. If the kit can't make the form, extend the kit (ec_kit) - don't simplify
  the form.
- **The secondary forms that make it itself** (the brief's list) are geometry when they show in the silhouette or the
  shading at the game's distance: ridges, folds, lips, bevels, knuckles, horn rings, the frill's scalloped edge.
- **Colour by materials, never per-face colours**: the ECurve shader ignores a face's `fa` colour, and faces painted
  different materials read as a checkerboard. Give the asset its own materials in ec_materials.gd (its prefix, e.g.
  `creature.trike_*`: solid + noise-masked layers + _mottle - the pattern IS the material) and assign them per face
  only at real boundaries (horn / skin / hoof). A running game needs ec_materials.gd reloaded and its `_rebuild()`
  called (new ids get their table rows only then).
- Every measured number is a const at the look's top with where it came from (`# side view: 0.42 of the height`).
- The project's rules hold: quads only, edges following the form's flow, curved edges on curved surfaces (no sharp
  unless the picture shows a hard edge), the fewest faces that HOLD THE SHAPE - accuracy first, then economy; looks as
  `scripts/world/looks/<name>_look.gd` (`build(seed, params) -> {"model": ECM, "size"}`, no class_name, consts on top,
  no per-frame work); moving parts (legs, jaw, tail) as layers of their own with pivots where the joints are.

## 3. The passes (builder agent -> pass -> evaluator agent -> me), one at a time

Each pass:
1. **Builder** - a `game-worker` agent. Its brief: the workspace path; the look's path; this file's section 2; "work the
   open items of corrections.md from the top - the user's (U#, S#) first - as many as one coherent change holds; then
   `python3 tools/ref_compare.py pass <asset> --note "<what changed>"`; tick each item done as
   `[x] ... -> pass NNN: <what changed, with numbers>`; never mark an item done the numbers or the sheet don't show";
   the golden rule; no git stash / checkout / reset / restore; no class_name; **every live.py call with LIVE_PORT=6072
   (my bot window) - plain `live.py reload` goes to the USER's game**; report in under 10 lines.
   The first pass traces (section 2: outlines, parts, feet, nails, eyes, mouth, folds - each named in traces.json),
   builds the masses from the hulls, runs a pass (the outlines to their bar first), then the traced parts and details.
2. **Evaluator** - a fresh `asset-evaluator` agent each pass (.claude/agents/asset-evaluator.md). Its brief: the workspace
   path and the pass number - **never the builder's report or my opinion** (it judges the pictures, not the claims).
   It writes passes/NNN/eval.md and appends its findings (E#) to corrections.md under the user's items.
3. **Me**: read eval.md and `ref_compare.py show <asset>` (the change against the pass before); look at the sheet myself.
   Stop when the evaluator says READY and every bar holds (section 2: the outlines and every trace) - or after 8 passes, or two passes with no gain (then say what's blocking: a kit limit, a reference
   that contradicts itself). Otherwise the next pass.
   At milestones (silhouettes done; forms done; final) show the user the sheet (passes/NNN/sheet.png) and the scores.

## 4. The user's corrections - precise, and first

The user can point at anything, and their items outrank everything else:
- **In words**: a view and grid cells from the sheets (lettered A-H across, 1-8 down: "front C4: the horn is too
  short"), a part's name (the sheets' pink labels), a const, a number. I add each to corrections.md as `U#` - their words
  kept, my reading of it with a number ("U4 (left D2-E3, horns/brow_L) 15% longer, curve up more - BROW_HORN_LEN 1.1 ->
  1.27").
- **In Morpheas** (in their playtest): the asset open in Morpheas, Annotate (Ctrl+Alt+D), draw over what's wrong, tell
  me. `python3 tools/ref_compare.py notes <asset>` pulls the strokes as S1, S2... (the parts each touches) into
  corrections.md and onto every later sheet. If they didn't say what's wrong at a stroke, ask - briefly, all at once.
- **Shown to them in Morpheas**: `ref_compare.py mark <asset> E3=neck E5=horn_L` draws boxes round the parts the
  evaluator's items are about (orange; theirs cyan) - an undo step; `unmark` takes them away.
- Answer each of their items after the pass that worked it: done (and how), or why not.

## 5. Done

- Registered as a Morpheas entry (morpheas_adapters*.gd, the `_ec_look` builder, its category), a test
  (tests/test_<name>_look.gd: builds, valid quads - `ECO.validate`, its size; run with a filter), hot reloaded into the
  user's game (`python3 tools/live.py reload <paths>`, then `live.py log`) - and if asked, opened in Morpheas there.
- The workspace stays (external/refs/<asset>/: the history of passes, the queue) for later corrections.
- external/patcher/pending.md: what was made, from which pictures, the passes and final scores.
- The report: the final sheet's path, the scores table per view, the passes it took, open items left.
