# Space Atrapos - developer notes

# gi | Space Atrapos - how the game could be improved

Written 2026-12-07, at patch 0054 (version 0.33 open). A read of the code, the guide (data/docs/game.md,
data/docs/tutorial.md), the 54 patch entries, the old 2D game in external/2d_game/ and the Claude memory notes.
Nothing was measured or played for this report: performance notes are risks seen in the code, not numbers.

**Possibly out of date:** while this was written, other work was going into the tree at the same time - textures and
shaders, town buildings (cosmos_town.gd, cosmos_npc.gd), the Drakaina creature, weapons and armour (gear.gd,
CosmosModels), spells, and a Recipes tab (skills.gd, ship_menu.gd). Items below that touch those areas (crafting,
skills on foot, gear progression, town content) may already be partly done.

Effort: **S** = an afternoon to two days, **M** = about a week, **L** = several weeks.


## gi-top-10 | Top 10

- **1** - What: Give death and failure a cost (ship loss, downed on foot); Effort: S; Why: Right now nothing is at stake: combat, gas-giant dives and the Labyrinth carry no risk.
- **2** - What: A goal past "buy a ship": a 3D main quest or a career ladder; Effort: L; Why: The 2D main quest (Kilon Alios, Ariadne, the Minotaur) is only carried in the save; the player has no long-term aim.
- **3** - What: Shorten the first-ship grind (~30 courier runs); Effort: S; Why: The first hour decides whether a player stays; 13,800 dr from ~300 dr jobs is too long.
- **4** - What: The four missing signal kinds in 3D (distress, combat, debris, anomaly / hazard); Effort: M; Why: The data and rules exist (scripts/sim/signal_sites.gd); space between stations is thin without them.
- **5** - What: A content-first stretch: pause editor work for a version; Why: ~40% of the code and ~45% of the tests are the editor (Talos, Morpheas, ECurves); the game loop lags it.
- **6** - What: Stop shipping 58 MB of patch notes in every build; Effort: S; Why: data/patches/*.json is half the non-art payload of each download.
- **7** - What: A new trailer and itch page shots; Effort: M; Why: The trailer (Nov 20) predates the 3D game; it sells a game that no longer exists.
- **8** - What: Missions in 3D beyond repair / defend; Effort: M; Why: scripts/sim/missions.gd has a full generator; 3D offers two kinds at stations plus couriering in towns.
- **9** - What: Save-game versioning and a save round-trip test; Effort: S; Why: save_game.gd VERSION is 2 with no migration path; live-reload metas and new systems keep adding save fields.
- **10** - What: A central "ticker" for NPCs, creatures and ships; Effort: M; Why: Each runs its own `_process`; per-node GDScript cost grows with every town, herd and megaship escort.


## gi-the-gameplay-loop | The gameplay loop


**What the player does now**
- **Minute to minute:** walk, jet, scan (Z), mine deposits, dig, build; in a ship fly, Hyperion-cruise, dock by hand,
  fight raiders, dive gas giants. All of this is rich and works.
- **First hours:** the tutorial (scripts/world/game/cosmos_tutor.gd, 19 steps) walks you from foot to a first ship.
  Its rewards add up to about 3,400 dr; the cheapest ship costs about 13,800 dr. The rest comes from ore sales and
  courier jobs paying 280-460 dr (`jobs_from` in scripts/world/game/cosmos_sandbox.gd says "~30 of them").
- **Over hours:** trade between stations, bounties, reputation with six empires, outfitting and gear, building a base,
  the Labyrinth and the Minotaur, Arachne, megaships. There is no stated goal; the guide says "There's no story to
  follow".


**1.1 Failure has no cost - S**
- `ship_lost()` in scripts/world/space/cosmos/cw_traffic.gd: hull and shields set to full, you're placed at the first
  station, the pirates are removed. No cargo lost, no repair bill, no money lost.
- `walker_downed()` in scripts/world/space/cosmos/cw_life.gd: since patch 0053 you wake a few seconds back where you
  stood. Nothing dropped.
- Why it matters: every danger the game now has (the Minotaur at 26,000 health, Arachne's acid, crush depth, solar
  storms, twisters) is cosmetic if losing costs nothing. Spectacle without stakes wears off fast.
- Suggestion: a sliding cost, not a harsh one. Ship lost: cargo lost, a repair / recovery fee (a share of the hull's
  value) at the station; an option for "insured" hulls bought at the shipyard. Downed on foot: drop the pack's
  raw ore and loot in a recoverable marker where you fell (CosmosLoot already places loot). Make it a Settings > Game
  choice ("Forgiving / Standard") so the current behaviour stays for those who want it. All of it fits the
  live-reload rule (state in metas / the save's "cosmos3d" extras).


**1.2 No long-term goal - L**
- scripts/world/game/cosmos_quest.gd carries `stage`, `finished` and `lore` only, and its header says the quest's
  scenes "are the 2D game's for now". The station menu still has a MAIN QUESTS tab (scripts/ui/station_menu.gd,
  `_page_main_quests`) for a quest that can't be played in 3D. The sandbox rewrite (patch 0019) removed Kilon Alios.
- The 2D quest data is complete: external/2d_game/data/main_quest.json (giver, chapters, stages: dock / reach / kill /
  pickup / deliver / end, lore) and data/main_quest.json is still in the game folder. The Labyrinth and the Minotaur -
  the 2D quest's end - now exist in 3D (patches 0049-0053) with no story leading to them.
- Options, cheapest first:
      -  **A career ladder (M):** visible ranks per path - trader, miner, bounty hunter, explorer, builder - each with
    three or four milestones and a reward (a hull, a gear piece, a title shown to NPCs). Most of the counters exist
    (credits, bounties, nav reports, reputation). Shows in the Automaton.
      -  **The main quest in 3D (L):** re-stage the 2D stages on the 3D systems the game already has - a giver in a town
    (cosmos_npc.gd roles), "reach" beacons on the maps, "kill" through cosmos_law / missions hooks, the Labyrinth as the
    finale. Remove the empty MAIN QUESTS tab until then (S) - an empty promise in the UI is worse than none.
      -  **Empire arcs (M each):** patch 0012 "the empires' stories" had per-empire quest lines in 2D
    (tools/empire_quests.py); one arc per empire tied to reputation tiers gives a reason to pick a side.


**1.3 The first hour - S**
- Cut the gap to the first ship: either a cheaper starter hull (a used shuttle at ~6,000 dr), or the tutorial's last
  step paying a loan / lease the player pays back. Target: first ship in 20-30 minutes for a player who follows the
  tutorial.
- Make the courier job more than a walk: a timer bonus, a fragile package, an occasional thief on the road (the
  town's NPCs and CosmosCaravans exist).
- Check that the courier's destinations aren't mostly stations a rider can't reach cheaply (`ride_offers` fees vs
  rewards) - the numbers in cosmos_sandbox.gd (`JUMP_FEE` 150, `JUMP_BASE` 60) vs a 280 dr job can make a run
  pay almost nothing.


**1.4 Money sinks and the economy - M**
- scripts/sim/galaxy.gd simulates markets, traders, piracy and war across 120 systems - but once you own a decent
  ship and some gear, what is money for? Sinks to add: ship upkeep / docking fees, building materials bought in towns,
  bigger hulls (megaship-scale is a station - a player-owned freighter or a fleet could be the late game), fines
  (CosmosLaw has them), a home station or town plot.
- Let the player see the simulation: the war and the economy run, but there is little feedback beyond prices. A
  "news" feed in the Automaton (wars declared, systems captured, shortages) would make the galaxy feel alive and
  point the player at opportunities. Galaxy already emits diplomacy changes.


## gi-content-what-s-thin | Content - what's thin


**2.1 Space between stations - M**
- Signals in 3D are only monster lairs (cosmos_lair.gd). "stranded", "under_attack", "wreck", "anomaly" and
  "deathtrap" are defined in scripts/sim/signal_sites.gd and appear nowhere in scripts/world. They're cheap content:
      -  Distress call: a hull from EmpireHulls drifting, fuel delivered for reward / reputation.
      -  Combat signal: a trader and two raiders - the existing pirate AI.
      -  Debris field: CosmosLoot crates and wreck pieces from the ship kit's parts (ShipKit can already split a design).
      -  Anomaly / hazard: a shader volume that drains shields, scanned for data sold like nav reports.
- Each adds a reason to stop between stations. Start with debris and combat (most reuse).


**2.2 Missions - M**
- scripts/sim/missions.gd generates missions with types, difficulty, pay multipliers, war fills - the 3D game shows
  only `crisis_offers` (repair, defend) at a station (cw_talk.gd line ~165). The station menu's MISSIONS tab and the
  general generator (`offers_for`, `_generate`) could feed 3D with kill / deliver / escort / scan missions using
  what the 3D world already has (pirates, traders on pads, megaships, lairs).
- Escort a hauler to a gate is a good one: the hauler AI and gates exist.


**2.3 Towns and planets - M (partly in progress)**
- Towns now have squares, parks, canals, lamps, citizens; building interiors are still on the pending list (CLAUDE.md
  "The 3D game"). An agent is working on town buildings now - check its result first.
- Things to do in a town beyond the three field roles (ore buyer, courier, pilot): a tavern with rumours pointing at
  signals and caves, a shop for on-foot gear, a bounty board, a shrine with a buff. Each is a CosmosNpc role plus a
  dialogue.
- Variety across worlds: 120 systems, six empires - but how different does the tenth Minoan town feel from the first?
  A handful of hand-placed "landmarks" per empire (a ruined palace, a great statue, an oracle) seeded into
  PlanetShape.flats would give exploration something to find.


**2.4 Creatures and bosses - S per creature**
- Good spread (fauna, sea life, sky whales, space monsters, Arachne, the Minotaur; the Drakaina being added now). What
  they lack is purpose: drops that feed crafting / gear (the Recipes tab being added now may cover this), and a
  bestiary page with what each drops (the 2D game had one in its Field Computer).


## gi-2d-systems-still-missing-in | 2D systems still missing in 3D

From external/2d_game/data/docs/game.md vs the 3D code (grep of scripts/world and scripts/ui for each sim class):

- **Main quest (Kilon, Ariadne, the Minotaur)** - State in 3D: saved only; Labyrinth/Minotaur exist without story; Effort: L; Note: see 1.2
- **Signal kinds: distress, combat, debris, anomaly, hazard** - State in 3D: none; Effort: M; Note: see 2.1
- **Missions board (general)** - State in 3D: repair/defend only; Effort: M; Note: see 2.2
- **Skills: martial arts, the leap, the arcana** - State in 3D: Skill Book page reads Skills, walker doesn't use them; Effort: M; Note: spells being added now - check first
- **Afflictions, wounds, Repair Bay, surgery** - State in 3D: no 3D caller (Affliction, Surgery, RepairBay); Effort: M; Note: a lighter version: damaged parts that slow you until repaired at a workshop
- **Probe scanner** - State in 3D: not used in 3D; Effort: S; Note: could become the ship's long-range version of the walker's Z scan
- **Tech tree** - State in 3D: no 3D caller; Effort: M; Note: could be the progression backbone for 1.2
- **Comms / hails** - State in 3D: comms.gd exists, little 3D use; Effort: S; Note: hail traders, pirates demand cargo, patrols scan you
- **Scenarios (data/scenarios.json, 148 KB)** - State in 3D: not used by 3D; Note: decide: port as challenges, or drop from the build
- **Ship scanner, traced ships** - State in 3D: no 3D caller; Effort: S; Note: target info panel when you lock a ship

Also: 16 scripts are flagged in Cyclops notes as carrying code left over from the 2D game with no caller (e.g.
scripts/ui/hud.gd's boss bar loops over a 2D "enemies" group each frame; comms.gd, map_icons.gd, nav_report_panel.gd,
upgrades.gd, inventory.gd parts). A pruning pass (S) would cut what Cyclops, the tests and you have to read - at a
publish, since removing members mid-session breaks hot reload.


## gi-performance-risks-seen-in-co | Performance risks seen in code (not measured)

The "optimise" rule governs measuring; these are places to look first when it's called.

- **Per-entity `_process` (M):** CosmosNpc, CosmosCreature, CosmosNpcShip and others each run their own `_process`
  (78 scripts in world/ui have one). With towns full of citizens, herds, sky whales, megaship escorts and caravans,
  the per-node call overhead of GDScript adds up. A central ticker per kind, ticking far ones at 2-10 Hz by distance
  (and skipping off-screen animation), is the usual fix. It also gives one place to pause everything for menus.
- **Group scans per frame (S):** `cw_frame.gd` (~line 516) walks the whole `cam_solid` group for camera collision
  every frame, with a distance check per node; `scripts/ui/hud.gd` walks `enemies`; `pin_tips.gd` walks `pin_tip`.
  Cache the near set and refresh it a few times a second.
- **Metas as state (S, ongoing):** 707 `set_meta` calls across scripts - the price of the live-reload rule. Metas are
  slower than members (string-keyed lookup) and invisible to the type checker. Keep them off hot paths: read once
  into a local at the top of a per-frame function, and at a publish fold long-lived metas back into typed members
  (the rule allows changes then).
- **Big generators on the main thread at first use:** cosmos_town.gd (2,442 lines), cosmos_station.gd (2,295),
  cosmos_planet.gd (1,970), cosmos_monster.gd (1,802). Each new kind of content (towns' new buildings, Drakaina) is a
  new first-use hitch unless it goes into CosmosWarm and a worker - worth a check at the next optimise.
- **cosmos_planet.gd can't hot-reload** (memory: hot-reload-worker-crash) - it's the file most likely to need changes
  and the one that breaks the live rule; moving its work into child helpers (as the memory suggests) pays twice.


## gi-polish-and-ux | Polish and UX

- **Stakes feedback (S):** with 1.1, a clear "what you lost" screen and a marker for recoverable loot.
- **Remove dead UI (S):** MAIN QUESTS tab (until 1.2), any 2D-era pages with no 3D content (check the Automaton tabs
  and station tabs for empties).
- **Difficulty / accessibility settings (S):** none exist (no difficulty in scripts/core/settings.gd). Damage taken,
  economy speed, raid frequency as sliders also make tuning easier for you.
- **Gamepad (M):** joypad input is touched in cosmos_walker.gd, cosmos_ship.gd and cosmos.gd only; menus are mouse
  driven. Not urgent for a PC download, but worth a note on the itch page if absent.
- **Localisation (L, later):** no `tr()` use in the menus. Not now - but keep new UI text in one place so it can be
  done later.
- **Onboarding beyond the tutorial (S):** after the tutorial ends, nothing suggests what to try next. A short
  "Things to try" list in the Automaton (Labyrinth on Amnissos, a gas giant dive, a megaship, Arachne) built from
  what the player hasn't seen yet would do it without helper text in the world.
- **The tutorial's reward line (S):** show the running total toward the first ship ("3,400 of 13,800 dr") - the goal
  the tutorial sets is the one thing a new player has.


## gi-tooling-and-workflow-for-a-s | Tooling and workflow for a solo developer


**6.1 Balance of effort - a decision, not a task**
- Code: ~213,500 lines in 412 scripts; scripts/editor is ~83,000 lines (39%), scripts/world ~91,000. Tests: 673,
  ~302 of them for the editor (curve / mesh / morpheas / topology / cyclops).
- Patches 0024-0028, 0032-0044 and 0048 (about 18 of 54) were mostly editor work; one (0035) was fully reverted by
  0036.
- The editor is impressive and makes modding possible - but the player sees the game. Suggestion: make version 0.34
  (the next 24 patches) a game version - loop, stakes, quest, signals, missions - with editor work limited to what
  that content needs.


**6.2 Tests - S/M**
- Missing: a save round-trip test across the whole game state (snapshot -> save -> load -> snapshot equal),
  including the "cosmos3d" extras, package, bounties, Labyrinth state, builds. Saves are the thing players lose
  their temper over.
- Missing: missions in 3D (only test_fines / test_war / test_cosmos touch them), the economy over time (a headless
  run of Galaxy for N simulated hours: no negative stock, no runaway prices, traders alive).
- Save versioning: scripts/core/save_game.gd `VERSION := 2` with no migration step. Add a `migrate(d, from)` chain
  now, while it's small, and a test that loads a stored old save (tests/data/).


**6.3 Big files - S each, at a publish**
- The largest: edit_mesh.gd 2,984, galaxy.gd 2,706, ct_input.gd 2,449, cosmos_town.gd 2,442, ct_pick.gd 2,358,
  cosmos_station.gd 2,295, field_remesh.gd 2,170. The themed-chain split (cw_*.gd, me_*.gd) has worked; galaxy.gd
  (economy / traders / war / reputation in one autoload) and cosmos_town.gd are the next candidates - both are game
  files you'll touch often for content.
- Splitting must wait for a publish (live-reload rule: no removed members mid-session).


**6.4 The patch pipeline - S**
- Each patch entry carries diffs; data/patches is 58 MB (0016 alone 6.7 MB). Good for review, heavy for the repo and
  the builds (see 7.1). Consider storing only the review notes and hunk ranges and reading the diffs from git at view
  time (the Patcher could fall back to "not available" in exported builds).
- The tracking (snapshot + pending.md + notes template) works but is many steps per publish; it's already wrapped in
  skills (publish-change etc.). Keep the patch count high but make each smaller - one patch per feature makes the
  version pages easier to write.


**6.5 Cyclops notes - watch the cost**
- 5.2 MB of notes for 352 scripts, matched to hashes; every change to a noted file needs its notes rewritten
  (`test_notes_current` fails until then). For a solo dev this is a tax on every edit. If it starts slowing changes
  down, consider making stale notes a warning, not a failure, outside publishes.


## gi-release-and-marketing | Release and marketing


**7.1 Build size - S**
- Linux zip 115 MB, Windows 121 MB (p0054). export_presets.cfg includes `.json,.md,*.txt` - so all 58 MB of
  data/patches, 6.2 MB of data/cyclops and data/scenarios.json ship in every download. Exclude data/patches/*.json
  (or ship a stripped copy with summaries and steps only - the Patch Notes screen still works), and decide whether
  Cyclops' notes belong in the player build. Likely saves 40-60 MB per download.
- The Web preset is still in export_presets.cfg (the no-web rule keeps it unless asked) - harmless, but remove it at
  some point to avoid an accidental web export.


**7.2 The itch page and the trailer - M**
- ~/space-atrapos-builds/trailer/SpaceAtrapos_trailer.mp4 is from 2026-11-20 - a day before the game turned 3D only.
  A new 60-90 s trailer showing the 3D game's best moments (landing from orbit, a town, the megaship over a town,
  a gas-giant dive with whales, Arachne, the Labyrinth) is the single best marketing asset. The pipeline (Movie Maker
  via a tour script, Blender VSE) exists.
- Refresh the page's shots and cover with the current look (patch 0045's characters, 0046's worlds, 0051's
  megaships); the memory notes the hangar picture was already stale at patch 0018.
- The itch description should lead with what a player does in the first ten minutes, then the spectacle, then the
  editor and mods - in that order.


**7.3 Release cadence - S**
- Releases go out almost daily (p0052, p0053, p0054 within ~12 hours). Each GitHub release is two ~120 MB zips and
  itch uploads replace the old ones. For players, a weekly or per-feature release with a short changelog post on itch
  ("devlog") reads better and builds an audience; keep daily patches internal.
- Add an itch devlog post per version (0.33 "Arachne and the Labyrinth" is a good story to tell).


**7.4 Feedback from players - S**
- No crash or feedback route in the game. A "Report a problem" item in the Esc menu that opens the itch comments
  or writes a zip of the log and the save to the user folder would bring bug reports in.


## gi-a-suggested-order | A suggested order

1. **This week (all S):** failure costs (1.1) with a setting; first-ship gap (1.3); hide the MAIN QUESTS tab; exclude
   data/patches from builds (7.1); save migration stub + round-trip test (6.2).
2. **Next weeks (M):** debris and combat signals (2.1); 3D missions from the existing generator (2.2); the career
   ladder (1.2); a central ticker for NPCs / creatures (4).
3. **Version 0.34 (L):** the main quest in 3D ending in the Labyrinth; empire arcs; a new trailer and itch page at its
   release.

Check the work landed in parallel (town buildings, Drakaina, gear, spells, Recipes) before starting items that
overlap it: crafting from creature drops and skills on foot may already be on their way.

# ms | The state of Morpheas (and ECurves), 2026-12-07

This report is for you. It covers how Morpheas stands today, likely bugs, interface problems, the main missing
features and what to improve, in priority order. Each item gives where in the code and a rough effort: **S** is under
an hour, **M** a few hours, **L** a day or more.

The detail behind the numbered findings (exact lines, confidence) is in **external/reports/morpheas_review_raw.md**,
54 findings from a code read and a bot-window session. Items marked **(new)** come from my own work on the tutorial
and the character pipeline today.

Other agents were changing the tree at the same time. They were adding weapons and armour (gear.gd, CosmosModels,
possibly new entries in morpheas_adapters*.gd), textures and shaders, town buildings, the Drakaina creature, spells
and a Recipes tab. morpheas_adapters_world.gd currently has stale Cyclops notes from that work, so test_cyclops fails
on it (and on gear.gd, skills.gd, ...) until those agents stamp their notes.


## ms-overall | Overall

Morpheas is a powerful, unusual tool. It lets you:
- edit the game's generators live, with a worker-compiled copy, a debugger that stops inside a build, an inspector
  that rewrites constants, Cyclops explanations and reference sheets;
- model with ECurves (ECurve objects, a modifier stack, booleans, mirrors, recipes and generator layers);
- edit Blender characters through variants;
- do all of it in one window, with hot reload into the running game.

Its tests are broad and green (below). Its weak points are not missing features. They are:

1. **Saving and data safety:** close-without-asking, failed saves reported as done, non-atomic multi-file saves, a
   registry that can be wiped.
2. **Keyboard conflicts and stage confusion:** the same key means different things in the code and model stages; F8
   and Ctrl+B are swallowed.
3. **Worker threads vs hot reload:** several background jobs aren't covered by `live_settle`, which is the crash
   pattern already recorded in memory.
4. **Density of the interface:** icon-only rows, tooltip-only meaning, a 160-slider Properties tab.


**Tests (each run with a filter, all green)**

- **`morpheas` (test_morpheas + the new test_morpheas_tutorial)** - Result: 47 + 1 passed
- **`curve`** - Result: 121 passed
- **`mesh`** - Result: 98 passed
- **`editor` (anim, live, mesh editor)** - Result: 38 passed
- **test_modifiers / test_recipes / test_asset_parts** - Result: 13 / 12 / 10 passed
- **`cyclops`** - Result: 8 passed, 1 failed: test_notes_current, because of other agents' files (gear.gd, skills.gd, cosmos_npc.gd, morpheas_adapters_world.gd...), none of mine

None of these tests reach the bugs below. They are interaction, threading and file-system paths.

## ms-fixed-today | Fixed today

- **(new) The model's header actions were never shown in Morpheas.** Since patch 0034, `Morpheas._build` made a
  `ModelActions` row with `visible = false`, and nothing ever showed it. That row holds ECurves' header buttons:
  New model, Import, Save, Save as, Revert to original, the variants list, Add / Duplicate / Erase variant, Undo,
  Redo. Two consequences:
      -  Variants, Save as and Revert could only be reached through their shortcuts or the VARIANTS box (which can open
    a variant but not add one).
      -  The visible "Save" was the generator code's, even with a character open. Clicking it wrote the generator's
    source file and hot-reloaded it.

  Now `MorpheasModel.shown_tools` (scripts/editor/morpheas/morpheas_model.gd) shows ModelActions whenever modelling
  is in focus or a model of yours is open, and CodeActions otherwise.


## ms-bugs-and-risks-by-priority | Bugs and risks, by priority


**High**

1. **Closing the window loses unsaved work.** No `NOTIFICATION_WM_CLOSE_REQUEST` handling anywhere, and no autosave
   or recovery for models or code. Fix in the Talos host: ask every tool with `dirty`; write a periodic recovery copy
   under user://. **M.** (raw #1, #48)
2. **"Save and exit" leaves even when saving failed.** `UI.unsaved` (scripts/ui/ui.gd:~399) ignores the save
   callback's result; `Morpheas.save_all` and `MorpheasCode.close_file` ignore `code.save()`'s result. **S.** (raw #2)
3. **F8 can't leave Talos while Morpheas is open.** `Morpheas._input` (morpheas.gd:~1426) takes F8 for the debugger's
   Pause and marks it handled. editor.md contradicts itself (F8 returns to the game / F8 pauses). Take Pause only
   while a debugged build runs, or move it. **S.** (raw #3)
4. **data/assets.json can be wiped.** `MorpheasNew.register` (morpheas_new.gd:~287) rewrites the file with only the
   new entry when the JSON doesn't parse. Refuse instead. **S.** (raw #5)
5. **(new) Save on "Original" overwrites the Blender export.** `me_files._write_target` writes the model's own file
   (`art/<id>_3d/<id>.glb`) when variant 0 is open. The next `build.py export` silently replaces your work. Fix: for
   `MeshIO.is_character` paths, make Save on the Original create a variant (or ask first). **S.**
6. **Hot reload vs running workers.** `live_settle` / `live_busy` cover the build, index, find and recipe tasks and
   MeshMods, but not:
      -  auto join, remesh, drag / look / settle jobs, the pick job (curve/ct_*.gd)
      -  MorpheasParts jobs, the material swap, shader compile, texture scan
      -  ECurves open / scan / T-pose tasks

   Reloading one of those scripts mid-job is the recorded crash. Add one `live_busy()` per helper that ORs its
   running jobs. **M.** (raw #15-17)


**Medium**

7. **Data race on the recipe step cache.** `MorpheasRecipe._cache` is passed by reference to the worker and cleared
   on the main thread (morpheas_recipe.gd:~155/412/652). Pass a copy or swap in a new dict. **S.** (raw #18)
8. **Stale buffers overwrite newer files.** Proteas and Morpheas each have their own MorpheasCode; there's no mtime
   check on open or save, so a file open in both (or changed by a tool or agent) is overwritten. Writes go in place,
   not to a temporary file then renamed. **M.** (raw #6)
9. **Model saves are several files, not atomic, and run on the main thread.** The .glb, .curves.json, .mods.scn,
   .recipe.json and model.json are written one after another. A failure part-way leaves a mismatched set;
   `Recipes.write`'s error is ignored. A big GLTF export freezes a frame. **M.** (raw #8)
10. **Switching generator with a dirty model, then Stay, leaves Morpheas half switched.** The new code, knobs and
    seed are shown with the old scene (`Morpheas.select` -> `model.open_generator`, morpheas.gd:~604). Guard first,
    then switch. **M.** (raw #12)
11. **(new) Opening a model from Static leaves the stage on "code".** The header still names the generator's file
    (`empire_hulls.gd · saving into the game` above the automaton, t_2_variant.png). F5 / F10 / F11 and Ctrl+N keep
    their code-stage meanings. Fix: in `Morpheas.model_opened`, `focus("model")` when a file was opened. **S.**
12. **The debugger keys are global.** F5 / F10 / F11 start an instrumented build in the model stage with the dock
    closed, so a stray F5 slows every rebuild after it. **S.** (raw #29)
13. **Esc in ECurves' Edit mode can leave Morpheas** when there's nothing to cancel (me_input.gd:~1735 ->
    `Morpheas._unhandled_input`). **S.** (raw #30)
14. **Ctrl+B Fillet is unreachable.** Morpheas takes Ctrl+B for the assets panel first (morpheas.gd:~1420). **S.**
    (raw #4)
15. **Editing a string constant containing `#` breaks the line.** `MorpheasInspect.rewrite_const`
    (morpheas_inspect.gd:~621) takes `"#ff8800"` as a comment. **S.** (raw #27)
16. **No undo for the generator side.** Knobs, seed, empire, Properties and recipe steps have no undo, and ECurves'
    undo always marks dirty (no save point). **M.** (raw #34, #50)
17. **(new) A saved character variant doesn't reach characters already in the game.**
      -  The walker re-dresses only when `res://art/player_3d/model.json`'s mtime changes (cosmos_walker.gd
      `_model_watch`), not when a variant's glb or model.json changes.
      -  Spawned NPCs keep their old look.
      -  A separate playtest window never hears about model saves (LiveLink doesn't watch art/).

    This breaks the live-coding rule for character edits. Fix:
      -  watch `ModelOverride.read(path, "model.json")` and the active variant's file in `_model_watch`;
      -  a LiveLink hook that, for changed files under art/ or art/overrides/, runs `ModelOverride.forget`,
      `Stage3D._scenes.erase` and `CosmosModels.forget`, then re-dresses the live CosmosNpc nodes of that model
      id (a `redress()` that frees and re-makes their model child).

    cosmos_walker.gd and cosmos_npc.gd were being edited by other agents today, so I left this alone. **M.**
18. **(new) A variant freezes the character's Body.** Later Blender exports don't show while a variant is active
    (only Detail, rifle / holster and clips are grafted back). spartan and skeleton have variant 1 right now, so
    their newer exports aren't drawn. Show a warning in the Static list and the header ("the original was exported
    after this variant") by comparing mtimes. **S.**
19. **(new) Variants are bloated.** spartan.glb.variants/1 is 33 MB against the original's 2.9 MB; skeleton's is
    23 MB against 1.4 MB. Probably ECurve conversion data, dense vertex attributes or duplicated grafted parts. They
    ship in every build and repo clone. Check what's inside, strip what the game re-grafts (Detail, rifle) at save,
    and keep .curves.json out of exports. **M.**
20. **(new) A mod's `model.json.merge` is bypassed by a variant's model.json** (`ModelOverride.read` returns the
    variant's file). Merge the variant's table over the original's at read time, or document it. **S.**


**Low**

- Save as / `save_to_path` sets `path` before the write succeeds (raw #11).
- The guard's "Save" does nothing when only the material library is dirty (raw #10).
- `_open` ignored while a load runs, so Discard can mark unsaved edits clean (raw #13).
- New asset ids don't check `_kit.gd` (raw #14).
- Undo entries dropped on rebuild aren't freed (raw #21).
- A hot reload with unsaved work keeps undo lambdas from the old script, a crash risk on Ctrl+Z (raw #22).
- MeshMods results kept for deleted parts (raw #23).
- Name dialogs leak (raw #24).
- `_cyclops_room` awaits on a possibly freed node (raw #25).
- The image list is cached for the whole run (raw #26).
- Small float constants rounded to 0 by the inspector (raw #28).
- The Wireframe shortcut is really Ctrl+Shift+W, not Shift+W (raw #31).
- `_lost()` drops the end-of-build signal (raw #32).
- A search typed during a running search is dropped (raw #33).
- Compile errors from parallel compiles can mix (raw #19).
- Compiled copies kept forever, so memory grows over a long session (raw #20).
- Reference pictures ignore EditTarget, so in the Mod Editor they're written to the game's file (raw #9).


## ms-interface-issues | Interface issues

1. **Stage confusion.** Ctrl+N, Ctrl+S, K and F5 mean different things in the code and model stages, and only the
   header note says which stage you're in (and it's wrong after a Static open: item 11). Show the stage clearly
   (a two-state switch "Code | Model" in the header), and give "new generator" its own chord. **M.**
2. **Icon-only rows.**
      -  The header has about 12 to 23 icons: code or model actions, six panel switches, docs, tutorial, the eye.
      -  The viewport toolbar has more than 15 icons, plus unlabelled "Smooth" and "0.5" fields, and wraps when the code
     panel is open.
      -  The six Tools tabs are icon-only, and References hides behind scroll arrows.

   Label the important ones (Save, Add variant, the stage), group the panel switches into one menu, and use short
   text tabs (Model / Inspect / Mods / Mats / Props / Refs). **M.**
3. **The browser opens on Static while a generator is shown** (open_first), so the open asset isn't in the list.
   **S.**
4. **Generated parts are counted as "ECurve objects"** in the overlay ("42 ECurve objects" for plain meshes), and
   the two triangle counters are formatted differently. **S.**
5. **The Properties tab:** 160 sliders, no search, values clipped. Add a filter field, a "changed only" toggle and
   wider value fields. **M.**
6. **The inspector:** names cut off; the "Generator" heading is orange on orange. **S.**
7. **The Modifiers header is cramped,** and the VARIANTS box keeps about 80 px even for generators. Collapse it
   when there are no variants. **S.**
8. **(new) Character work is spread out.**
      -  Materials is the fourth Tools tab.
      -  Variants are split between the header and the VARIANTS box.
      -  The Characters (Blender) preview, the game's own look with clips, has no entry in the browser (excluded on
     purpose: tests/test_morpheas.gd), so only the tutorial's Show me opens it.

   Add a "Game look" toggle on a character in the model stage (it opens the Characters preview on that id), and a
   "Clip" picker in the model stage (the model has an AnimationPlayer). **S-M.**
9. **(new) The Materials tab for characters** lists materials by surface index ("1: AUT_Joint"). It doesn't say
   which are recolour slots until you pick one. Put the slot ("main / accent / glow") in the list itself. **S.**
10. **(new) Primitives are added at a size meant for buildings,** about 1-2 m on a 1.9 m character (t_6b_game_open.png
    shows the tutorial's box towering over the automaton). Scale new primitives to the model's height (for example
    10% of `stand_m`) when a character is open. **S.**
11. **Spawn in game is only shown for your own assets;** the game's generators can't be spawned from Morpheas (raw
    #44). **S.**
12. **Big builds appear one piece per frame:** towns and stations take tens of seconds (morpheas_view.gd
    `_process`). Use a 4 ms budget per frame instead. **S.**
13. Fonts: nothing under 14 px found. Good.


## ms-main-missing-features | Main missing features

- **Crash recovery and autosave (models, code)** - Why: Item 1; long modelling sessions; Effort: M
- **Undo for knobs, seed, properties, recipe steps; a history list** - Why: Item 16; Effort: M
- **"File changed on disk" detection and reload** - Why: Item 8; two editors and agents write the same files; Effort: S-M
- **Delete / rename your own assets** - Why: Files and registry entries pile up (`MorpheasNew.unregister` exists but isn't used from the UI); Effort: M
- **Remembered panel layout** - Why: MorpheasPanels resets on every open (ECurves keeps user://editor_layout.cfg); Effort: S
- **Editable Talos / Morpheas shortcuts** - Why: Would let you fix the conflicts yourself; Effort: L
- **Export a generated build (.glb / turntable PNG) without converting** - Why: Sharing, references, store page art; Effort: M
- **Recipes as layers on characters** - Why: Character edits that survive Blender exports (fixes items 18-19); `Recipes.apply("character:<id>")` in CosmosModels.merged; Effort: M
- **Characters: live re-dress in the running game** - Why: Item 17; the live-coding rule; Effort: M
- **Per-NPC variety from the editor (colour sets, optional parts by prefix)** - Why: Crowds all look alike per model; today it's code (CosmosTown.LOOKS, attire); Effort: M
- **Blend-shapes / proportional sliders on characters (height, limb length)** - Why: Variety without new models; Effort: L


## ms-recommended-order | Recommended order

1. Quick safety and keys: items 2, 3, 4, 5, 11, 12, 13, 14, 15 (all S). About half a day together; it removes most
   day-to-day surprises.
2. Close-request guard and recovery (item 1), the live_busy coverage (item 6), the recipe cache race (item 7).
3. Character pipeline: live re-dress (17), the variant-older-than-export warning (18), slimming variants (19).
   Then recipes as character layers, which removes the main reason variants freeze the body.
4. Interface: the stage switch, labelled key buttons, a Properties filter, text Tools tabs.
5. Undo for the generator side, mtime checks, asset management, remembered layout.

# cc | The characters in the game's own code

2026-12-07. Every character - the automaton you walk as, the pirate, Kilon Alios, the Minoan android and each empire's,
the skeleton, the demon, the Minotaur - and their gear (the rifle, the labrys) is now made by the game's GDScript. No
Blender, no .glb, no overrides: the earlier report on changing the characters describes the old pipeline, kept for the
record.

## cc-where-they-re-made | Where they're made

- **android/poly.gd** - What it does: a polygon mesh and its operations: bevel, solidify, shrinkwrap, triangulation, normals
- **android/kit.gd** - What it does: the part makers (box, loft, tube, ball, plate, decal...), the materials, merging the parts into Body and Detail
- **android/bones.gd** - What it does: the skeleton: every bone's rest, its parent and its order
- **android/rig.gd** - What it does: the pose solver: arms and legs reaching their targets, the folding rifle, the pauldrons' fit, cloth chains
- **android/moves.gd** - What it does: every clip as key poses (30 fps)
- **android/build.gd** - What it does: one character put together: skin, parts, skeleton, clips, facts
- **android/skins/*.gd** - What it does: one skin a character: its materials() and build()
- **android/characters.gd** - What it does: the cache: made once, kept on disk by a hash of the code

All under scripts/world/models/. About 11,500 lines, ported line by line and checked against the last exports: geometry
equal to within 0.06 cm on every character, the automaton's motion within 1 mm and 0.1 degree on every clip and frame.

## cc-how-the-game-gets-them | How the game gets them

- Characters.ensure(id) gives a character: from memory, else from the bake (art/characters/<hash>/), else made on a
  worker and kept. The hash covers every script that makes them, so changing any of them makes them all anew.
- tools/bake_characters.gd makes them all in about 35 seconds. tools/test.py runs it before the tests, and the export
  runs it before building, so a player never waits.
- In a running game, saving a skin is noticed (Stage3D.refresh): the characters are made again in the background and the
  people wear them a few seconds later - live, no restart.

## cc-changing-one | Changing one

Morpheas > Generated > Characters: an entry each. It opens the skin's code; the viewport makes the character as you
type, on its skeleton, with its clips. Save and the game takes it. Morpheas's tutorial (the character icon) walks through
it: recolour the armour, add a part on a bone, watch it move, save, put it back.

## cc-build-times-headless-one-thr | Build times (headless, one thread)

- **automaton** - Time: 2.2 s
- **pirate** - Time: 8.8 s (the coat's drape)
- **Kilon** - Time: 10.7 s (the coat's drape)
- **Minotaur** - Time: 5.5 s
- **the others** - Time: 0.3 to 0.9 s each

## cc-left-to-do | Left to do

- The demon's tail is one bone, so it follows the pelvis rigidly instead of swinging as cloth.
- The bake is 6.7 MB for all thirteen (the old .glb files were about 45 MB).

# mc | Changing the NPCs and the automaton through Morpheas

2026-12-07. This report is for you, the game's developer. It covers what you can change on the Blender-made characters
from inside Morpheas, what you can't change there and where to do it instead, and how every override mechanism works,
with pros and cons. Paths are relative to the project folder.

Other agents were changing the tree while I wrote this. They were adding weapons and armour (gear.gd, CosmosModels,
maybe new Morpheas entries), town buildings and civic NPC dress (cosmos_town.gd, town_civic.gd, cosmos_npc.gd),
spells (new clips cast_bolt / cast_sky in model.json, spell_caster.gd) and a Drakaina creature. Some details below
(the NPC `attire` meta, gear) may already have moved on.


## mc-the-characters-and-how-they | The characters and how they reach the game

- **`player`** - Who it is in the game: the automaton you walk as; Who dresses it: CosmosWalker (`CosmosModels.apply(_model, "player")`)
- **`pirate`** - Who it is in the game: Sea Peoples raiders; Who dresses it: CosmosNpc (`setup`)
- **`kilon`** - Who it is in the game: Kilon Alios; Who dresses it: CosmosNpc / quest
- **`minoan`, `guard`** - Who it is in the game: Minoan android, palace guard. `minoan` also stands in, recoloured, for empires without their own android; Who dresses it: CosmosNpc.dress
- **`athenian`, `spartan`, `mycenaean`, `ionian`, `cycladic`** - Who it is in the game: each empire's android; Who dresses it: CosmosNpc.PEOPLE / dress
- **`skeleton`, `demon`, `minotaur`, `minotaur_labrys`** - Who it is in the game: the dead and the Labyrinth; Who dresses it: CosmosNpc (dungeon)
- **`rifle`** - Who it is in the game: gear, not a character: merged onto `player` at run time (model.json `"kind": "gear"`, `"for": ["player"]`); Who dresses it: CosmosModels.gear_parts

The pipeline:

    `external/blender/automaton/<skin>.py + kit.py + moves.py          (generated, rebuilt by build.py)`
    `  + external/blender_overrides/<skin>/<skin>_overrides.blend     (your Blender parts and clips, merged at export)`
    `        |  blender ... build.py -- <skin> export ; godot --headless --import`
    `        v`
    `art/<id>_3d/<id>.glb  +  art/<id>_3d/model.json                  (THE ORIGINAL: rewritten by every export)`
    `        |  if any exist, the latest variant replaces it (ModelOverride.read / scene)`
    `art/overrides/art/<id>_3d/<id>.glb.variants/<n>/<id>.glb (+ model.json, .curves.json, .recipe.json)`
    `        |  Stage3D._scene(id) / Stage3D.info(id)`
    `        |  + clip files art/<id>_3d/clips/<clip>.tres (Animation editor) - Stage3D.use_clips`
    `        v`
    `CosmosModels.apply(root, id, recolor, hide)                       (merged into one PBR surface, gear added)`
    `        v`
    `the walker, town people, pirates, hangar crews, travellers, Morpheas's previews, the Animation editor`

Facts about the last step that set what Morpheas can and can't do (scripts/world/models/cosmos_models.gd):

- **All parts are merged into one surface.** Each material's **colour** goes into the vertex colours. Its **metal,
  roughness and glow** go into CUSTOM0, and its **recolour slot** into CUSTOM0.w (1 = `AUT_Armor*`, 2 = `AUT_Red*`,
  3 = `AUT_Glow*`). The shader is shaders/pbr_vc.gdshader. **Textures and normal maps are never used**: only the four
  numbers per material reach the game.
- **Metal and roughness** come from model.json, or else from the material's name (Stage3D.surface_look's LOOKS:
  "gold" -> polished metal, "cloth" -> matte, "visor/glass" -> dark glass, and so on). A material whose name matches no
  rule becomes plain enamel.
- **Recolouring** (`recolor` = [main, accent, glow]) mixes towards the given colour by its alpha but keeps each part's
  brightness (`lum / ref`). The base colour you set still shows through as light and dark.
- **Hiding** removes parts whose material name starts with a prefix (`MIN_Rifle`, `MIN_Bow`, `MIN_Axe` - the Minoan
  android's weapons; CosmosNpc.WEAPON_HIDE).
- **Parts bound to the skeleton** that you add in Morpheas (meta `bound_part` / skinned meshes beside the Body) are
  merged into the Body (`_bound_parts` / `_with_parts`). They animate and cost no extra draw call.


## mc-what-you-can-change-in-morph | What you CAN change in Morpheas

Open **Talos > Morpheas**. In **Assets**, the **Static** tab (the first icon) lists the characters first. Double-click
one to open it in Morpheas's modelling (ECurves). It loads as two mesh objects: **Body** (one surface per material,
skinned) and **Detail** (the second layer of plates, bolts, gaiters and jets). The skeleton is drawn over them (K
toggles the bones).

The interactive tutorial (section 5) walks through 2.1 to 2.5 on the automaton.


**2.1 Work in a variant (always first)**

Click **Add variant** (the + beside the variants list in the header). This creates
`art/overrides/art/<id>_3d/<id>.glb.variants/<n>/`. The latest variant is the active one, and the game draws it in
place of the original. **Duplicate variant** copies the open one, unsaved edits included. **Erase variant** deletes
the open one. **Revert to original** deletes all of them. The **VARIANTS** box under the assets lists them:
double-click one to open it.

Why first: **Save on "Original" writes over `art/<id>_3d/<id>.glb`**, the Blender export
(`me_files._write_target`: with variant 0 it writes the model's own file). The next `build.py ... export` writes over
it again, and your work is gone.

> Until today the header's model actions (Save, Save as, Revert, the variants list, Add / Duplicate / Erase variant,
> Undo, Redo) were built into a hidden row (`ModelActions`) and never shown in Morpheas. Only Ctrl+S, Ctrl+Shift+S and
> Ctrl+Z reached them, and the visible "Save" button saved the generator's code. That is fixed now
> (`MorpheasModel.shown_tools`: the model's actions show whenever a model is open or modelling is in focus).


**2.2 Colours, metal, roughness, glow**

Open **Tools > Materials** (the fourth tab), pick a material in the list, then change **Colour**, **Metallic**,
**Roughness** or **Glow**. The info line says whether the material is a **recolour slot** (`AUT_Armor` main,
`AUT_Red` accent, `AUT_Glow` glow) or a **fixed colour**.

- **Saved to:** the variant's own `model.json` (`_write_material_table`: only rows you edited are written, each as
  `color / metal / rough / emit`).
- **Reaches the game:** `CosmosModels.forget(id)` runs on save, so characters dressed after that wear the new values.
- **Limits:**
      -  Textures you assign here are not saved for characters and not drawn by the merge.
      -  A slot material's colour is replaced by the recolour on NPCs that are recoloured: Minoan stand-ins for other
    empires, and civic dress (`attire`, town_civic.gd).
      -  The player's automaton is never recoloured, so its colours are exactly what you set.


**2.3 Add parts that move with the body**

- **Assets > Primitives:** double-click a box, cylinder or sphere, or drag one into the view. On a character it
  **binds itself to the skeleton** (the parts list shows "(bound)").
- **Bind to bone** pins a part to one bone (a helmet on `head`). **Auto-bind to the skeleton** weights each vertex to
  its nearest bones (a sleeve). **Unbind** lets go.
- **Parts from bones** gives you a rounded loft per bone as a starting point for armour or a new body.
- **ECurve objects** (extrude, loft, revolve, booleans, mirrors) work the same way, and you can import a .glb or .obj
  (Ctrl+O) and bind it.
- **Saved to:** the variant's .glb (skinned), plus `.curves.json` for the edges, `.mods.scn` for modifier stacks and
  `.recipe.json`.
- **In the game:** merged into the Body, so it animates and adds no draw call.
- **Budget:** keep additions in the hundreds to low thousands of triangles. Every NPC wearing that model pays for
  them.


**2.4 Reshape or remove existing geometry**

Tab enters **Edit mode** on Body (a mesh object). Vertices, edges and faces (1 / 2 / 3) can be moved, scaled and
turned, with proportional editing and symmetry. **L** (Material island) selects a whole piece by its material up to
where another starts, and **Delete** removes it. That is how you leave out a part in a variant, for example a
shoulder plate.

- Moved vertices keep their bone weights, so small reshapes animate well. Large moves near joints will stretch.
- **Edits to `Detail` and to the rifle / holster bones are thrown away:** ModelOverride grafts `Detail` (LAYERS) and
  the `gun` / `gun.` / `holster.` parts from the game's model onto every variant (`_graft_layers`, `_graft`). Change
  those in Blender instead.


**2.5 See it as the game draws it**

- **The tutorial's "Show me" on step 6** (or `Morpheas.select("character", {"character": "player"})`) opens the
  **Characters (Blender)** preview. That is `CosmosModels.apply` itself: merged, recolour slots, gear, the clips.
  Pick a **Clip** in the bar under the viewport. This preview has no entry in the Generated browser (by design,
  tests/test_morpheas.gd: "the Blender characters in Static"), so the tutorial is the only button that opens it today.
- **Preview in game** (the play icon in the viewport's toolbar) sets the open model down in the game under Talos. If
  Talos was opened from the title, it loads your latest save first.


**2.6 Gear (the rifle)**

`art/rifle_3d/rifle.glb` is a model of its own in Static. You can edit it and give it variants like a character. Each
character wearing it (model.json `"gear"`) merges the new one when it is next dressed (`CosmosModels.forget` follows
gear to its wearers). Gear and armour were being reworked while I wrote this.


**2.7 Into a mod instead of the game**

In the Mod Editor (or with EditTarget on a mod), Save writes the mod's copy of the model and its model.json. Variants
are switched off there (`_variant_state`).


**2.8 Not Morpheas, but next door in Talos: the Animation editor (F7)**

Clips are edited in **Talos > Animation**: pose bones, key them, dope sheet, new or duplicated clips, loop and length.
Save writes `art/<id>_3d/clips/<clip>.tres`, and Stage3D.use_clips puts them in place of the model's clip of that name
for every character of that model, whichever variant is active.


## mc-what-you-cannot-change-in-mo | What you CANNOT change in Morpheas, and where to do it instead

- **Bones**: add, rename, move a joint - Why Morpheas can't: A character's skeleton is read-only in Morpheas; bone names are a contract (clips, gear, the user's overrides); Do it here: Blender: kit.py / `<skin>.py` (generated), or rig your parts in external/blender_overrides. Keep names stable.
- **Clips** (the motion) - Why Morpheas can't: Morpheas only plays them; Do it here: Animation editor (F7) -> `clips/*.tres`; or Blender moves.py; or an action in your overrides .blend
- **The generated body as Blender improves it** - Why Morpheas can't: A variant is a frozen copy of the Body as you saved it: later Blender exports don't reach a model that has a variant (only Detail, rifle/holster and clips are grafted on); Do it here: Put lasting shape changes in Blender (overrides .blend) and keep variants for quick or experimental looks; after an export, re-check every character with a variant (spartan and skeleton have one now - section 4.1)
- **Detail layer, rifle/holster parts** - Why Morpheas can't: Always taken from the game's model (ModelOverride GRAFT / LAYERS); Do it here: Blender (automaton.py `detail()`, GUN_FOLD, POD)
- **Textures, normal maps, per-part shaders** - Why Morpheas can't: The merge keeps four numbers per material; Do it here: Model the detail as geometry (the project's own rule: "detail from geometry and materials only"), or change CosmosModels/pbr_vc (code)
- **How a new material looks** (metal, roughness) without editing it - Why Morpheas can't: Looked up by words in its name; Do it here: Name it with a keyword (gold, bronze, cloth, leather, glass, rubber/joint, grey...) or set Metallic / Roughness in the Materials tab (saved to model.json). Prefix `AUT_Armor` / `AUT_Red` / `AUT_Glow` to make it recolourable
- **Which model each NPC wears** - Why Morpheas can't: Code; Do it here: `CosmosNpc.PEOPLE`, `people_id()` (the 35% guard chance), `weapons_of()` in scripts/world/life/cosmos_npc.gd
- **An empire's NPC colours** - Why Morpheas can't: Code; Do it here: `CosmosTown.LOOKS` (WALL -> main, RED -> accent) and `CosmosNpc.dress`; civic dress `MAYOR_DRESS`, `PRISONER_DRESS`, `own_dress()` in town_civic.gd (new, being built)
- **Weapons shown or hidden per NPC** - Why Morpheas can't: Code; Do it here: `CosmosNpc.WEAPONS`, `WEAPON_HIDE`, the `hide` list in `CosmosModels.apply`
- **Each NPC looking a bit different** - Why Morpheas can't: A variant is per model, for everyone wearing it; Do it here: Code: pass per-NPC `recolor` (as `attire` does); extra hide-prefixes for optional parts (name optional parts with a prefix, e.g. `OPT_Cape`, and hide by seed)
- **"A layer of its generator"** (Recipes) on characters - Why Morpheas can't: Recipes.apply isn't called by CosmosModels (only ships, rocks, loot, custom assets); Do it here: Use a variant; or add a Recipes.apply call to CosmosModels.merged (code, M effort)
- **The player choosing a paint job in game** - Why Morpheas can't: There is no in-game customisation; the walker calls `apply(_model, "player")` without colours; Do it here: Code: a paint choice in PlayerData passed as `recolor` (S-M effort)
- **Live in an already-running game** - Why Morpheas can't: The walker re-dresses only when `art/player_3d/model.json`'s mtime changes, not a variant's. NPCs already spawned keep their look. A separate playtest window (another process) doesn't hear about model saves at all (LiveLink doesn't watch art/); Do it here: Leave and re-enter the area or reload the save. Fix proposal in morpheas_state.md (watch `ModelOverride.read(..., "model.json")` and the variant glb; a LiveLink hook for art/overrides/)


## mc-the-override-features-in-ful | The override features in full

There are six ways to lay your work over a generated character. They stack in this order, later wins:

    `Blender generated .blend`
    `  < your Blender overrides (.blend, merged at export)        -> art/<id>_3d/<id>.glb + model.json`
    `  < Morpheas variants (art/overrides/..., latest wins)       -> replaces the glb + model.json (Detail, rifle, clips grafted back)`
    `  < Animation clip files (art/<id>_3d/clips/*.tres)          -> replace clips by name, on any variant`
    `  < a mod's files / .merge patches                           -> replace or patch any res:// file at start`
    `  (+ code: who wears what, recolours, hidden parts - decided at run time)`


**4.1 Morpheas variants (ModelOverride, art/overrides/)**

**How:** each variant is a folder holding the full .glb, plus the files it changed (model.json, .curves.json,
.recipe.json, .mods.scn). Files a variant lacks are read from the original. The game reads a variant as glTF at run
time (no import needed), then grafts the original's clips, rifle / holster parts and Detail layer onto it.

**Pros**
- Immediate: no Blender, no import, no restart for new spawns.
- Reversible: Original, Erase, Revert; the original is never touched if you start with Add variant.
- Several versions side by side; Duplicate an older one to make it active again.
- The full modelling toolset, skin binding included.
- Shipped with the game (art/overrides/ is exported).

**Cons**
- **It freezes the Body.** A variant hides every later Blender change to the body. The memory note "Model variants
  hide exports" exists because this already bit once.
- **Big files.** The variant .glb is a whole model, often bloated: `spartan.glb.variants/1` is 33 MB against the
  original's 2.9 MB, and `skeleton.glb.variants/1` is 23 MB against 1.4 MB. Both are in the repo and in every build.
- "Latest is active" is implicit: there is no "make this active" without duplicating.
- Variant model.json **bypasses a mod's `model.json.merge`**: ModelOverride.read returns the variant's file, so the
  merged original is never read.
- Not in mods (switched off in the Mod Editor).
- Live reload is partial (section 3, last row).
- Saving on "Original" overwrites the Blender export (section 2.1).

**Use it for:** colour and material tuning, small additions (a crest, a pauldron, a badge), trying ideas, removing a
piece, and quick per-character looks you don't mind redoing after a big Blender change.

**Existing now:** `spartan` (variant 1, 2026-12-01) and `skeleton` (variant 1, 2026-11-26). The game draws these, not
the newer exports (spartan.glb 2026-11-22; check whether a later export was meant to show).


**4.2 Blender overrides (external/blender_overrides/, overrides.py)**

**How:** one `<skin>_overrides.blend` per character. Its **Reference** collection is the generated rig, `gen:` parts
and `gen:` clips; its **Overrides** collection holds your parts. A part named like a generated one replaces it; any
other name adds one. Actions without `gen:` replace or add clips (custom properties `loop` and `gun`). Modifiers are
applied at export (put Mirror above Armature). A left part with an X Mirror makes the right one too. The README's
material list gives you the game's looks and recolour slots. Running `export_to_game` merges this file into the
generated export, writes art/<id>_3d/ and records the result in model.json `"overrides"`. tests/test_overrides.gd
fails on reported problems.

**Pros**
- Survives regeneration: the generated base keeps improving under your parts.
- Full Blender: sculpt, retopo, modifiers, weight painting, and clips in the same file.
- Changes reach the original export, so every system sees them: the Detail graft, gear, the Animation editor,
  Morpheas variants made later.
- Names are checked: problems fail a test instead of going unnoticed.

**Cons**
- Slower loop: run the export, Godot import, then restart (or re-dress) to see it.
- You need Blender and the rules: parent to `Rig`, vertex groups named after bones, joins at the generated heights
  (neck about 1.57 m), triangle budget.
- Only the automaton has an overrides file today; others need `overrides.py <skin> init`.
- A refresh replaces the Reference, so don't edit there. Bone and part names are a contract both ways.
- Hidden by a Morpheas variant if one exists for that character.

**Use it for:** lasting shape changes (a new head, armour that is part of the character), new or changed clips you
want with the body, anything you want to survive the next generated rebuild.


**4.3 Animation clip files (Animation editor -> art/<id>_3d/clips/*.tres)**

**Pros**
- Quick, visual, inside the game's editor.
- One clip at a time; works whichever variant is active.
- Can go into a mod.

**Cons**
- A clip edited here is a fork: changes to the clip in moves.py no longer show while the file exists (Delete clip
  goes back).
- A new clip plays only where code asks for it by name.
- No IK or retargeting: bone-by-bone keys.


**4.4 Mods (scripts/core/mods.gd; the Mod Editor)**

**How:** `user://mods/<id>/files/` is laid out like res:// and replaces files. `<file>.merge` deep-merges JSON. For
example, `files/art/player_3d/model.json.merge` containing
`{"materials": {"AUT_Armor": {"color": [0.2, 0.4, 0.8]}}}` recolours the automaton with a tiny patch. The Mod Editor
saves Morpheas / ECurves models and Animation clips into the mod.

**Pros**
- Shareable and separate from the game.
- Load order, safe mode.
- `.merge` is tiny and survives Blender exports (it patches whatever the export wrote).

**Cons**
- Applied at start: a restart, not live.
- A `.merge` on the original model.json is ignored while a Morpheas variant with its own model.json is active (4.1).
- A replaced .glb is a frozen copy, the same problem as variants.


**4.5 ECurves layers and recipes ("A layer of its generator")**

These are for generated assets. Your ECurves layer and code modifiers become steps applied wherever the game builds
that generator: ships, rocks, loot, your own assets. **They don't apply to characters** (CosmosModels never calls
Recipes.apply). On a character, ECurve objects you add are saved inside the variant instead (2.3).

- **Pros:** procedural, applies to every instance and seed, keeps up with generator changes.
- **Cons for characters:** not wired up.
- **Option:** a `Recipes.apply("character:<id>", ...)` call in `CosmosModels.merged` would give characters the same
  layering without freezing the Body. This is the most attractive improvement here (M effort). It answers the main
  weakness of 4.1.


**4.6 The Live Editor (F10) Model and Materials tabs (art/live/)**

This replaces a picked object's mesh or material by kind while you play, and saves to `art/live/`. It is built for
world objects. Characters are re-merged by CosmosModels, so I did not rely on it for them and did not test it on them.
Use variants for characters.


**4.7 Which to use when**

- **Try a colour or material look in five minutes** - Use: Morpheas variant (2.2)
- **Permanent colour change that survives regeneration** - Use: Blender: the material in kit.py / skin, or a mod `.merge` on model.json (if the character has no variant)
- **A small add-on part (crest, badge, pouch)** - Use: Morpheas variant + bound part (2.3); move it to the overrides .blend once it's final
- **A new head, a new silhouette** - Use: Blender overrides (4.2)
- **Fix or polish a motion** - Use: Animation editor (4.3) for small fixes; moves.py or the overrides .blend for whole clips
- **Different people in a crowd** - Use: Code: `recolor` / `attire` per NPC, optional parts hidden by prefix
- **Who wears which model, an empire's colours** - Use: Code (CosmosNpc.PEOPLE, CosmosTown.LOOKS)
- **Ship it to players as optional** - Use: Mod (4.4)


## mc-the-interactive-tutorial-in | The interactive tutorial (in Morpheas)

**To open it,** click the character icon in Morpheas's header, beside Cyclops's eye. Click it again, or Close, to hide
it; it reopens where you were. A small panel sits over the viewport's corner (**Move** cycles corners). It has seven
steps, and each outlines the control to use with a pulsing frame. A step finishes when you have actually done it
(checked four times a second) and the next comes up. **Show me** opens the tab or panel involved; **Back** and
**Skip** move by hand.

1. Open the automaton (Static, double-click player).
2. Add variant.
3. Recolour the armour (Tools > Materials).
4. Add a part that binds to the skeleton (Primitives).
5. Save into the variant.
6. See it as the game draws it (Show me opens the Characters preview; pick a clip).
7. Compare with the original in VARIANTS, then keep the variant or Erase it.

**Code:** scripts/editor/morpheas/morpheas_tutorial.gd (no class name, loaded by path); Morpheas.toggle_tutorial /
`_add_tutorial_button`; docs in data/docs/editor.md ("Tutorial: change a character").

If you follow it on the real game, it leaves a variant on the automaton until step 7's Erase. That is deliberate: you
see the result in the game.

# mr | Morpheas / ECurves review - raw findings (2026-12-07)

Research only: no repo files edited. Paths are repo-relative; line numbers as of this read (the tree is being
edited by other agents in parallel, so a few lines may shift).
Severity: high / med / low. Confidence: sure / likely / maybe. Effort: S (< 1 h), M (a few hours), L (a day or more).

## mr-tests-run-each-with-a-filter | Tests run (each with a filter; all green)

- **`python3 tools/test.py morpheas` (test_morpheas)** - Result: 46 passed, 0 failed; Time: 57 s
- **`python3 tools/test.py curve` (test_curve_*, test_mesh_curve)** - Result: 121 passed, 0 failed; Time: 76 s
- **`python3 tools/test.py mesh` (test_mesh_*)** - Result: 98 passed, 0 failed; Time: 48 s
- **`python3 tools/test.py editor` (test_anim_editor, test_live_editor, test_mesh_editor)** - Result: 38 passed, 0 failed; Time: 17 s
- **extra: `test_modifiers` / `test_recipes` / `test_asset_parts`** - Result: 13 / 12 / 10 passed, 0 failed; Time: 12 / 30 / 21 s

No failures, so nothing to pin on the other agents' in-progress work (gear.gd, CosmosModels, morpheas_adapters*.gd,
textures, towns, skills) at the time of the run. Note: the `editor` filter does not match test_patcher or test_cyclops.
Nothing tests any of the bugs below; most of them are interaction or threading paths that the tests don't reach.

## mr-bugs-and-risks-data-loss-sav | Bugs and risks: data loss, saving

1. **Closing the window loses all unsaved work: no close-request handling anywhere.** `grep -rn WM_CLOSE_REQUEST scripts/` finds nothing, and `auto_accept_quit` is never turned off. Unsaved Morpheas code (MorpheasCode docs), an ECurves model with `dirty`, and recipe steps all vanish on the window's X or Alt+F4 with no question asked. Talos's own guard (`Morpheas.guard`, morpheas.gd:1061) only runs on Talos navigation. There is also no autosave or crash recovery for models or code (`grep autosave|recover` in scripts/editor finds only proteas.gd). **high / sure / M** (handle `NOTIFICATION_WM_CLOSE_REQUEST` in the Talos host and ask every tool with `dirty`; add a periodic recovery copy under user://).

2. **"Save and exit" exits even when the save failed.** `UI.unsaved` (scripts/ui/ui.gd:399) calls `save.call()` and then `leave.call()` without checking the result. `Morpheas.save_all` (morpheas.gd:1048) ignores the return of `code.save(p)`, and `MorpheasCode.close_file` (morpheas_code.gd:313) does the same for a single tab. `code.save` returns false when `EditTarget.writable()` is false (an exported game, no mod) or the file can't be opened, so the edits are dropped silently. **high / sure / S** (have save callbacks return bool and stay open on failure, with a message).

3. **F8 can't close Talos while Morpheas is open.** `Morpheas._input` (morpheas.gd:1426) maps F8 to `debug_pause` and always calls `set_input_as_handled()`. SaveGame's `_unhandled_input` (save_game.gd:~491, Keybinds "talos" = F8) never sees it, so F8 doesn't return to the game from Morpheas. The docs contradict each other: editor.md:7/36 say "F8 again returns to the game", editor.md:38/99 say "F8 pause". F5 (quicksave in game) is reused the same way, which is harmless inside Talos. **high / sure / S** (pause on another key such as F6/Ctrl+F8, or only take F8 while a debugged build is running).

4. **Ctrl+B Fillet is unreachable inside Morpheas.** Morpheas `_input` (morpheas.gd:1420) takes Ctrl+B for `toggle_assets` before ECurves' `_unhandled_key_input` runs. `mesh_ops.key()` (mesh/mesh_ops.gd:796) implements Fillet on Ctrl+B in Edit mode, and its toolbar tooltip (mesh_ops.gd:534) advertises it. **med / sure / S** (drop Ctrl+B for the assets panel; Ctrl+[ already does it), or let it through when `model.ed.mode == "edit"`.

5. **The data/assets.json registry is wiped if it fails to parse.** `MorpheasNew.register` (morpheas/morpheas_new.gd:287): when `JSON.parse_string` returns null (a stray comma from a hand edit, a half-written file), `d = {"assets": []}` and the file is rewritten holding only the new entry, so every custom asset is unregistered. `unregister` at least returns false in that case. **high / sure / S** (refuse to write when the file exists but doesn't parse, and say so).

6. **Code saves aren't atomic and don't notice changes on disk.** `MorpheasCode.save` (morpheas_code.gd:361) truncates and writes in place. No file is ever re-read when it changes outside (no mtime check anywhere in morpheas_code.gd). Proteas has its own `MorpheasCode` instance (proteas/proteas.gd:100), so the same script open in both, or edited by an external tool or agent, gets the stale buffer written over the newer file with no warning. **med-high / sure / M** (store the mtime on open and save; on focus or save, warn or offer a reload when it changed; write to `<file>.tmp` then rename).

7. **Ctrl+S in the code stage writes an unchanged file and hot-reloads it, and doesn't save the model.** `Morpheas.save` calls `code.save()`, which never checks `is_dirty` before writing, so every Ctrl+S emits `saved`, then `LiveLink.reload([path])` (morpheas.gd `_on_saved`), recompiling the game class and possibly rebuilding Talos tools. Meanwhile, in the "code" stage, edits to the scene's layer (ECurves `dirty`) are not saved by Ctrl+S: modelling-stage Ctrl+S goes to ECurves (morpheas.gd ~1414). **med / sure / S.**

8. **Model saves are multi-file, non-atomic, and run on the main thread.** `write_to` (mesh_editor/me_files.gd:~390-480) writes the .glb (`MeshIO.write`, mesh/mesh_io.gd:190, GLTF straight to the target), then `<file>.curves.json`, `<file>.mods.scn` (mesh_mods.gd:803), `<file>.recipe.json` (Recipes.write, world/assets/recipes.gd:65) and the model.json material table, each opened with WRITE. A crash or error part way leaves a glb that doesn't match its sidecars. The GLTF export of a big model runs in the frame, which breaks the "nothing heavy in one frame" rule. `Recipes.write`'s error is ignored by `MorpheasRecipe.saved` (morpheas_recipe.gd:639), so "Saved ..." is reported even if the recipe wasn't written. **med / sure / M.**

9. **Reference pictures ignore EditTarget.** `morpheas/morpheas_refs.gd:12/397`: `FILE := "res://data/asset_refs.json"` is written directly, never through `EditTarget.write_path`. In the Mod Editor it changes the base game's file instead of the mod's; in an exported build it fails. The write is also non-atomic and doesn't `close()` explicitly. **med / sure / S.**

10. **ECurves guard: "Save" can never continue when only the material library is dirty.** `save()` (me_files.gd:366): if the library is dirty and the model has no parts, it saves the library and `return`s without calling `then`. The guard's "Save" choice (me_files.gd:579) then does nothing visible: the navigation or the asset switch never happens. Also, when there's no path, `save` hands off to `save_as`; if the file browser is cancelled, `then` is dropped (fine), but see #12 for what that does to the caller. **low-med / sure / S.**

11. **`save_to_path` sets `path` before the write succeeds** (me_files.gd:538-552). After a failed write (permissions, bad folder), `path` points at a file that was never written, the next Ctrl+S quietly targets it, and `variant` has been reset to 0. **low / sure / S.**

12. **Switching generators with a dirty model, then Cancel, leaves Morpheas half-switched.** `Morpheas.select` (morpheas.gd:604) sets `adapter`, `params`, empire, opens the code, fills knobs and `request_build(0.0)` before `model.open_generator()` (morpheas_model.gd:649) asks `ed.guard(...)`. Choosing Stay (or cancelling Save-as) keeps the old model in the viewport while the code panel, knobs, seed, empire picker and browser highlight show the new generator. The finished build is parked in `_held` (morpheas.gd:872) and pops in later on an unrelated `show_held`. **med / likely / M** (guard first, then switch; or roll back on cancel).

13. **ECurves `_open` silently ignores an open while another load is running** (me_model.gd:26-29: `if _task >= 0: return`). Combined with the guard's "Discard" (`dirty = false` and nothing else), the user's edits are now marked clean while the model was never replaced, so the next navigation drops them without asking. **low-med / likely / S.**

14. **New asset ids only check the main script.** `MorpheasNew.free_id` (morpheas_new.gd:172) tests `<id>.gd` but not `<id>_kit.gd`, so a leftover kit from a deleted asset is silently overwritten by `duplicate_adapter`. **low / sure / S.**

## mr-threads-hot-reload-leaks | Threads, hot reload, leaks

15. **LiveLink's worker-settling covers only part of Morpheas's and ECurves' workers.** `Morpheas.live_settle` (morpheas.gd:167) waits for the build, index, find, recipe tasks and `convert_running`. `MeshMods.live_busy` covers the modifiers. Not covered: auto join (`join_job`, curve/ct_mesh_ops.gd:63), remesh (`remesh_job`, :1267), drag / look / bw jobs (`edge_bases`, ct_bake.gd:607-882), settle jobs (ct_bake.gd:1229), pick job (ct_pick.gd:1372), MorpheasParts jobs (morpheas_parts.gd:74), material swap (morpheas_materials.gd:237), shader compile (morpheas_shader.gd:138), texture scan (morpheas_textures.gd:481), ref image loads, Cyclops lessons, ECurves open/scan/T-pose/store tasks. Saving a ct_*.gd or morpheas_parts.gd during an auto join or remesh (seconds long) reloads the script under a running lambda, the crash the memory note "Hot reload vs workers" describes. **med-high / likely / M** (one `live_busy()` on CurveTools and MorpheasParts that reports any running job; LiveLink already defers the reload while busy).

16. **CurveTools `_exit_tree` doesn't wait for every job** (mesh/curve_tools.gd:184-210): the auto-join `join_job`, `look_job` and the pick job aren't waited for. ECurves leaving the tree mid-auto-join leaves an unjoined task working on the node's data. **med / likely / S.**

17. **MorpheasParts tasks are never joined on exit and can crash on a missing adapter.** `_jobs` (morpheas_parts.gd:67-82) is only polled; nothing waits for it in `_exit_tree` or `live_settle`. `_start` reads `a["build"]` after `MorpheasAdapters.find(...)`, which returns `{}` for an adapter gone after a reload or for a custom asset removed from the registry, so it errors out. The worker also writes `ref["emp"]`/`ref["params"]` into a dictionary the main thread may read. **med / likely / S.**

18. **Data race on the recipe step cache.** `MorpheasRecipe._start` passes `_cache` by reference to the worker (morpheas_recipe.gd:412/420). `_changed()` (:155) and `opened()` (:652) call `_cache.clear()` on the main thread with no check that `_task` is running. Godot dictionaries aren't thread-safe, so this can corrupt memory or crash. **med / likely / S** (pass a copy, or clear only once `_task < 0` / swap in a new dict).

19. **Compile errors from parallel compiles can mix.** `MorpheasCompile._errs` (morpheas_compile.gd:21) is one static list that `_one()` resets and reads around `reload()`. The Morpheas build and the material/texture swap build (morpheas_materials.gd:237, also `MorpheasBuild.work`) can compile at the same time, so one file's error can be pinned on the other's line. The logger is also global, so engine errors from the game under Talos land in it too. **low-med / maybe / M** (a per-thread error list, keyed by `OS.get_thread_caller_id()`).

20. **Every compiled copy is kept until the program exits.** `MorpheasCompile._kept` (morpheas_compile.gd:20, `keep()` from morpheas_build.gd:33 and morpheas_recipe.gd:306/457) grows by one or more GDScripts per build, and each pause in typing (`DEBOUNCE` 0.3 s) triggers a build. For a large generator (empire_hulls.gd) over a long session that's a steady memory climb. It's a documented crash workaround, but it has no cap. **low-med / sure / M** (keep only scripts whose lambdas may still be referenced, e.g. the last N plus the ones parts or nodes in the scene came from).

21. **Undo entries dropped on a rebuild don't free their nodes, and the history becomes inconsistent.** `base_parts_gone` (me_model.gd:1235/1258-1259) filters `_undo`/`_redo` without `_drop_entries`, so the nodes those entries kept for undo are never freed (`_drop_entries` is the only place that frees them). Removing entries from the middle of the stack also leaves later entries that assumed the removed ones' state. **low-med / sure / S** (call `_drop_entries` on what's filtered out; consider dropping everything after the first removed entry).

22. **A hot reload with unsaved work keeps the old ECurves instance and its undo lambdas.** LiveLink `_rebuild_talos_tools` (core/live_link.gd:~843) leaves a dirty tool as it is. Its `_undo`/`_redo` hold lambdas made by me_*.gd/ct_*.gd whose scripts were just reloaded; morpheas.gd itself notes (the `inspect.model_of` comment) that a kept lambda from a reloaded script corrupts memory. Ctrl+Z after such a reload is a crash risk. **med / maybe / M.**

23. **MeshMods `_results` keeps meshes of deleted parts** (mesh/mesh_mods.gd:636/722): entries are erased only for parts still in `ed.parts()` that lost their stack, or on `clear()`. Removed parts, still alive for undo, keep their boolean result meshes until the model closes. **low / sure / S.**

24. **Name dialogs leak.** `_name_dialog` (morpheas.gd:1327): Esc or a click outside hides the PopupPanel (popup_hide), but only Create and Cancel `queue_free` it, so every dismissed New asset / Duplicate dialog stays as a hidden child. An empty name does nothing, silently. **low / sure / S.**

25. **`_cyclops_room` awaits frames on a node that may be gone** (morpheas.gd:1765): `await get_tree().process_frame` twice with no validity check; closing Morpheas within two frames of turning Cyclops on resumes on a freed instance. **low / maybe / S.**

26. **The project image list is cached for the whole run.** `MorpheasTextures.image_files` (morpheas_textures.gd:476) is static and never invalidated, so images added during a session don't appear in the texture picker until a restart. **low / sure / S.**

## mr-logic-bugs | Logic bugs

27. **Editing a string constant with "#" in it breaks the line.** `MorpheasInspect.rewrite_const` (morpheas_inspect.gd:621) uses `(.+?)(\s*(?:#.*)?)$`. For `const TINT := "#ff8800"` the lazy value group stops at `"` and `#ff8800"` is taken as a comment, so the line is rewritten to `const TINT := "new"#ff8800"`: a syntax error. Hex colour strings are common in generators. **med / sure / S** (skip `#` inside quotes, or parse the literal properly).

28. **Small float constants round to zero.** `MorpheasInspect.literal` (morpheas_inspect.gd:601) applies `snappedf(v, 0.00001)`, so a constant such as `EPS := 1e-6` becomes `0.0` when edited in the inspector. **low / sure / S.**

29. **The debugger keys are global, even in the model stage with the dock closed.** F5, F10 and F11 (morpheas.gd:1424-1430) start an instrumented build (`debug_continue` / `debug_step` set `debug_on = true`) whatever the stage, and the dock is closed by default. A stray F5 turns the debugger on invisibly and slows every rebuild after it. **med / sure / S** (only when the code or dock panel is open, or the stage is "code").

30. **Esc in ECurves can leave Morpheas.** In the plain branch of ECurves' key handler (me_input.gd:1735), Esc with no box drag returns `handled = false` when embedded, and Morpheas `_unhandled_input` then does `TalosNav.go(menu, guard)`. In Edit mode with nothing to cancel, Esc (a common reflex to deselect or cancel) takes you out of Morpheas, through the unsaved-changes question if dirty. **med / likely / S** (in Edit mode Esc goes back to Object mode or deselects; leave only from Object mode, or not at all).

31. **Wireframe shortcut doesn't match its tooltip or the docs.** Tooltip (me_screen.gd:446) and editor.md:38 say Shift+W; the code (me_input.gd:1608) handles it only under `ctrl_pressed`, so it's really Ctrl+Shift+W. Plain Ctrl+W toggles the weapons, which is an unexpected meaning for that key. **low / sure / S.**

32. **Stale-build edge case: `_lost()` clears the piece queue without ending the build.** MorpheasView `_lost()` (morpheas_view.gd:199) clears `_queue` without emitting `ready_shown`, so `_on_shown` / `model.after_rebuild()` / `recipe.request_after` never run for that build, and the stats and the "steps after your layer" stay stale until the next rebuild. **low / maybe / S.**

33. **Searches are dropped while one is running.** `find_in_files` (morpheas.gd:1370) returns while `_find_task >= 0`, so a second query typed during a slow regex search does nothing and shows nothing. **low / sure / S** (queue the latest query).

34. **Property edits on game generators aren't undoable.** Knob, seed, empire and Properties-tab edits on built-in generators (`_on_param_edited`, morpheas.gd ~1240) change `params` and rebuild, with no undo step: Ctrl+Z in the model undoes ECurves steps only. Recipe step edits (`MorpheasRecipe._changed`, morpheas_recipe.gd:150) mark ECurves dirty but push no undo entry either. ECurves `undo()`/`redo()` (me_files.gd:15-55) also always set `dirty = true`, even when back at the saved state (there's no save-point marker). **med / sure / M.**

## mr-interface-from-the-code-and | Interface (from the code and the screenshots)

35. **Stage-dependent meanings of the same keys:** Ctrl+N is New asset (a generator) in the code stage and New model in the model stage, and Ctrl+S works the same way (see #7). K toggles Bones (tooltip "K") on a generator scene in Object mode but is Knife in Edit mode or on a mesh object. Nothing on screen says which stage is active apart from the header note. **med / sure / M** (show the stage in the toolbar; give "new generator" its own chord).

36. **The browser opens on the wrong tab.** In mr_morpheas_start.png the viewport shows "Minoan ships - Fighter" (empire_hulls.gd, opened by `open_first`), while the Assets panel shows the Static tab (characters, "Find a static asset..."). The open asset can't be seen in the list. editor.md:60 calls the search "Find an asset...". **low-med / sure / S** (show the Generated tab when a generator is selected).

37. **The header note is wrong after F6.** After `focus("model")` the header reads "A new model - ECurves." while the scene is the generator's build (mr_morpheas_model.png): `set_stage` uses `ed.path == ""`. The two stages also word the target differently: "saving into the game" vs "saving to the game". **low / sure / S.**

38. **Generated parts are called "ECurve objects".** The viewport overlay says "Minoan ships - Fighter  42 ECurve objects" for plain generated meshes. The overlay and the bottom bar both show counts, formatted differently ("Vertices 25224 Triangles 8408" vs "8,408 tris · 25,224 verts"). This goes against the project's naming (ECurve objects vs mesh objects). **low / sure / S.**

39. **Tools tabs are icon-only and the sixth is hidden behind scroll arrows.** Six icon-only tabs (Modelling, Inspector, Modifiers, Materials, Properties, References) don't fit the 240-330 px column: References sits behind "< >" arrows (mr_morpheas_start.png). Each one's name lives only in its tooltip, so the tabs are tooltip-dependent. The left column also widens when Properties or References is shown (tooltab_4/5 vs 0-3), which reflows the viewport. **low-med / sure / S.**

40. **The header is a row of unlabelled icons.** About 12 icon buttons sit in one row (New asset, Duplicate, Spawn, Revert, Save, then six panel switches, Docs, the Cyclops eye); only Save has a label, and the panel switches all look alike. The viewport toolbar has more than 15 icon-only toggles plus unlabelled "Smooth" and "0.5" fields (shading mode, a factor) whose meaning isn't visible. With the Code panel open the toolbar wraps, and the "0.5" spinner drops to a second row (mr_morpheas_code_dock.png). **med / sure / M** (group them, label the important ones, add a compact menu).

41. **The inspector is hard to read at the default width.** Names are cut off ("VARIAN...", "Plating_(0R) · MeshInstan...", "Script's constants (edits rew..."), and the "Generator" section header is orange text on an orange bar, nearly unreadable (tooltab_1). **low / sure / S.**

42. **The Properties tab has 160 sliders and no search.** "Empire ships: 160 properties" is one long scroll of tiny sliders (a track of about 40 px), and values are clipped ("Paint Scheme ... the empi|", tooltab_4). It needs a filter field, a "changed only" toggle, and wider value fields. **med / sure / M.**

43. **The Modifiers header is cramped.** The current object reads "(no ECurv" (truncated) next to "Add Modifier", which overlaps the panel's corner pattern (tooltab_2). The empty VARIANTS box keeps about 80 px of the assets column even for generators, which have no variants. **low / sure / S.**

44. **The Spawn button is hidden for built-in generators.** Spawn in game (`spawn_in_game`, morpheas.gd:1358) is visible only for custom assets. The game's own generators have no way to be spawned from Morpheas: ECurves' Preview in game exists, but it's a different button on a different toolbar. **low / sure / S.**

45. **Big builds come in one piece a frame.** MorpheasView `_process` (morpheas_view.gd:321-330) adds one mesh piece per frame: a town or station with thousands of pieces takes tens of seconds at 60 FPS to appear fully, while a small piece costs well under a frame. A time budget (e.g. 4 ms of pieces per frame) would cut that a lot. **low-med / sure / S.**

46. **Fonts: no text under 14 px found in Morpheas/ECurves/Cyclops.** Every size checked is literal ≥ 14 or clamped with `Settings.MIN_FONT`; for example mesh_view.gd:857 `maxi(MIN_FONT, 13)` gives 14. No action needed. (sure)

## mr-missing-features-in-generic | Missing features (in generic terms)

47. **Asset management:** no Delete or Rename for your own assets in the UI. `MorpheasNew.unregister` exists but is used only for "layer of its generator" (morpheas_steps.gd:349), so files and registry entries pile up. **med / sure / M.**
48. **Crash recovery and autosave** for ECurves models and unsaved code (see #1). **med / sure / M.**
49. **Panel layout isn't remembered.** MorpheasPanels has no persistence: split offsets and open/closed panels reset on every open (`DEFAULT_CLOSED`), unlike ECurves' own `user://editor_layout.cfg`. **low / sure / S.**
50. **No undo for the generator side** (knobs, seed, empire, properties, recipe steps; see #34), and no undo history list (a modeller's "history" panel) to jump back several steps. **med / sure / M.**
51. **No external-change detection or reload prompt** for open code, plus no "file changed on disk" indicator (see #6). **med / sure / S-M.**
52. **No search or filter in the Properties tab** (see #42), and no way to copy or paste or reset a whole category's properties between assets apart from the shared-group mechanism. **med / sure / M.**
53. **No user-editable keymap for Talos/Morpheas** (Keybinds covers only the game). The conflicts in #3, #4 and #35 would at least be fixable by the user. **low-med / sure / L.**
54. **No render or export of a generated asset to a file** from the generator stage (a .glb of the build or a turntable image) without first converting it into an ECurve model. Turntables exist only as browser thumbnails. **low / likely / M.**


## mr-top-picks-most-value-for-the | Top picks (most value for the effort)
1. #3 F8 (and #4 Ctrl+B) key conflicts: S effort, user-visible, docs contradict.
2. #1 window-close loss and #2 "Save and exit" after a failed save: data loss.
3. #5 registry wipe on bad JSON: data loss in a one-line guard.
4. #15/#16/#17/#18 worker-thread coverage (live_busy for CurveTools/MorpheasParts, the recipe cache race): crash class already seen in playtests.
5. #6 stale buffers between Proteas and Morpheas, and non-atomic saves.
6. #27 rewrite_const "#" corruption.
7. #12 half-switched state after Cancel.
