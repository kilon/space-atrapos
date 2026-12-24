# Space Atrapos - notes for Claude

Godot 4.7 game (GDScript): a procedural 3D space game - star systems flown from a third-person camera,
planets of procedural ground landed on and walked, life on them, stations, ships, combat, trade. Since
2026-11-21 the game is 3D only: the old 2D game is a backup and a reference in external/2d_game/ (not
imported; its art, data and code are where to look for the original designs to port).
Tests: **the whole suite (`python3 tools/test.py` with no filter) only on "optimise"** (or "publish" / "publish game",
which run it - never "publish change": since 2026-12-08 it runs no tests at all; since 2026-12-05, the user: "run the test
suite only when optimise is called"); otherwise only the test files a change touches,
with a filter. `python3 tools/test.py [<file filter> [<test name filter>]]` (parallel, each process with its own
throwaway user data). One process: `godot --headless --path . -s tests/run_tests.gd [-- <filter>]` (set
XDG_DATA_HOME to a scratch folder). Talos is the game's editor (title screen > Talos); the docs are
data/docs/*.md (F1).

## GOLDEN RULE (unbreakable, always): the user's games come first - never starve the machine

Since 2026-12-11 (the user: "do not consume all cpu and gpu resources to the point that i cannot play my games" - "this is
a golden unbreakable rule that has to always apply"; my work froze the PC three times, 2026-12-10 and 2026-12-11, while
they played): **before every heavy step** - a game window (mine or a tool's), loading a world or a save, tests, a
bake / build / export, fps_test, an agent - check what's free: `nvidia-smi --query-gpu=utilization.gpu,memory.used,
memory.total --format=csv,noheader`, `free -g`, `uptime`, `pgrep -af -i "rivals|steam|wine|proton|gamescope"`.
- The watchdog does it by itself: `tools/load_guard.py` (started by a SessionStart hook; `status` shows it) checks every
  10 s whether the user is gaming and then SLOWS my work - never freezes it (the user: "dont freeze your work, just slow
  it down enough for me to play my game, usually marvel rivals, with at least 60 FPS"): every Godot of mine (tests,
  bakes, exports, my --bot window, an agent's) runs only part of each half second, the share steered by the game's FPS
  (MangoHud's log in ~/.cache/mangohud-logs, when it writes one) or else by the GPU / CPU left spare. Keep it running.
- **Graphics memory** (since 2026-12-22 - Morpheas left open in my window filled the 8 GB card and the driver crashed in
  their game; the user: "Yes, add that"): while they game the guard CLOSES my one window once the card's memory is over 85 %
  used, and `bot_window.py` won't open it over 60 %, nor again till the game's closed. Never work around it (no other
  window instead): wait, or check another way. Close the window myself after each check while they game.
- While they game, still choose the light way: tests `-j 2` at most under `nice -n 19 ionice -c3`, ONE agent at a time
  (every brief repeats this rule), no second game world loaded when a check can be made another way.
- **Measurements pause by themselves; everything else slows** (since 2026-12-17, the user: "every time I open Marvel
  Rivals, or I play any game on Steam, or I do anything that really takes a lot of GPU power ... this autopause should
  happen automatically, and it should also resume automatically when I close the window"): the guard PAUSES my
  measurements whole - fps_test's tour, load_test's game (MEASURE_PAT) - the moment a game or another program working the
  GPU hard (40 %+) appears, and lets them go 30 s after it's gone (books the gap on the running publish_timer, writes
  holds.log); a run that was held says VOID and is re-run (only the scenario it was in). fps_test / load_test don't
  even start while the user games: they wait and start on their own once it's been closed 30 s. Light work (tests,
  code, bakes) goes on slowed, as above. The user's own "pause" (`load_guard.py pause` - the "optimise" command) holds
  ALL of it.
- This outranks every other instruction here (publish targets, optimise, speed): a slower task, never a frozen PC.

## Godot's features first (a rule - always)

Since 2026-12-16 (the user: "use godot features as much as possible as long as is performance friendly, otherwise implement
own solutions"): before writing a system of our own, use what Godot has (physics / Jolt queries and shapes, navigation,
animation, particles, LOD, occlusion, UI controls, resource loading...) when it's performance-friendly here - spherical
planets, the floating origin, procedural content built on workers, live reload, the frame-rate bar. Write our own only
where Godot's would be slower, heavier to build or load, or can't fit (e.g. the procedural ground's collision) - and say
why in a comment. Moving an existing custom system onto a Godot feature: ask before a big rewrite.

## Claude's memory and settings: in the game folder (synced to every machine)

Since 2026-12-06 (the user: "make sure windows has full access to all the rules and configurations i made with
claude"): Claude's memory for this project - its rules and notes from past sessions - lives in
`external/claude/memory/` (MEMORY.md is the index; one fact a file), and the user's global Claude settings in
`external/claude/user_settings.json`. MEGA syncs the game folder between the Linux and Windows machines; git ignores
external/ (never pushed: some notes are private). On Linux ~/.claude/projects/<this project>/memory and
~/.claude/settings.json are links to them. **On a machine where your own memory folder doesn't show these (Windows),
read `external/claude/memory/MEMORY.md` at the start and the memories it points to, follow them as your memory, and
write new memories there** (external/claude/README.md: linking it so it loads by itself).

## Code layout

- `scripts/core/` - engine-level services, mostly autoloads: Settings, SaveGame, Keybinds, Sfx/Music/Voice,
  ProcArt (art loading), LiveLink, LoadVeil.
  The loading screen (start, new game, saves): load_steps.gd (the steps; whoever does the work calls `STEPS.note(id, done,
  total, what)`) drawn by scripts/ui/load_screen.gd; the start is scenes/ui/boot.tscn; its splash is made by tools/boot_splash.gd
  (again when the screen's look changes). A world script only ever load()ed by path goes in scripts/world/late_more.gd.
- `scripts/sim/` - the game's rules and data, no visuals: Galaxy (the simulation: systems, stations,
  economy, traders, empires, HOME_ORBITS), PlayerData, Items/Gear/Hardpoints/Shipyard/ShipDesigns/Tech/
  Upgrades/Industry/Mining, Missions, QuestData, PlanetGen/StarGen (looks), Skills, Stamina.
- `scripts/world/` - the 3D world (the "Cosmos" classes): `space/` (Cosmos - the scene's root, floating
  origin; one class split over a chain of themed files, space/cosmos/cw_*.gd < cosmos.gd, like the editor's below; PlanetShape + CosmosPlanet - procedural ground on a cube-sphere quadtree; star, stations, gates,
  rocks, NPC ships, hulls, bolts), `life/` (flora, fauna, creatures, NPCs), `player/` (CosmosShip + its
  walkable CosmosShipInterior, CosmosWalker, CosmosCam, CosmosHud), `station/` (CosmosHangar), `models/`
  (CosmosModels - characters merged and PBR; Stage3D - model loading; android/ - the characters made by code (below); CosmosWarm - first-use warm-up;
  EmpireKit - each empire's look for ships, stations and their insides: colours, emblem, frieze, one shader
  (empire.gdshader), a Mesher; ShipKit - the ships' construction kit: a Design gathered from functions (fuselage - a smooth
  skin through sections, plates, wings as blades, nacelles, legs, the stern door and ramp) as one body + moving parts +
  a layout, in metres at the ship's true size; ShipRig - poses a placed ship's parts (legs, ramp, folded wings: one mesh
  in flight, body + parts landed); EmpireHulls - the empires' ship designs on it; MinoanShip - your ship's hull),
  `game/` (CosmosGame - your save in and out, CosmosQuest, proxies the 2D-made menus read).
- Editing assets in Morpheas (Talos > Morpheas: a viewport, the top toolbar, tool panels; no code panel or debugger since
  2026-12-10 - look scripts are edited outside the game, which hot-reloads them): every look made by code
  has a file of its own that is an entry's `source` - `scripts/world/looks/<name>_look.gd`, class `<Name>Look`: tunables as
  consts at the top, one static entry point (`build(seed, params)`, the game calls the same functions), helpers below; no
  AI, placement, saving or per-frame work (the game class keeps those and calls the look). Entries: morpheas_adapters.gd,
  morpheas_adapters_world.gd (stand-ins for what a look needs of the game: a flat or hilly PlanetShape, a ship).
  **Since 2026-12-17 no ECurve object exists without a reason: the GAME builds plain meshes straight from the code (keeps
  no ECurve model on its nodes); Morpheas opens an asset as its code makes it too (plain parts in "Made by code") and makes
  ECurve objects only for the part you Tab into Edit mode - that part alone, from its code's own cages
  (morpheas_ecm.gd adopt_code; readopt after a rebuild); the game uses them only for assets with saved edits or In-game
  variants (none now: the old ones archived in ~/space-atrapos-archive/ecurve-edits-2026-12-17)** (the user: "the
  conversion happens only when a specific object of that asset enters edit mode ... only that object, not the entire
  asset"; a first city's cages had cost 14 s of its 19 s build). Looks whose code is written as cages (rocks, fx,
  characters, ec_kit looks) are meshed straight from it - no ECurve objects made.
  **Since 2026-12-10 (the golden rule) every asset but terrain is being rebuilt as ECurve objects of quad faces** - the plan:
  external/reports/ecurve_quads/design.md; the core in scripts/world/ecurve/ (ec_object / ec_curve / ec_model / ec_io - the
  data; ec_mesher - each quad a Coons patch at the object's one subdivision level; ec_bool - layer booleans; ec_cache;
  ec_build - the game's entry; ec_kit - the construction kit the looks use; ec_materials - per-face materials, stacks of
  generator layers in shaders/world/ecurve/). Quads first: what's converted / made by code is all quads, but since 2026-12-18 editing never forces quads (the user: "N-gons is fine, is allowed it for all edit modes") - every Edit-mode tool takes its quad way when it can, else makes triangles / n-gons (ng fields) rather than refusing; layers are
  collections, objects neutral / positive / negative (memory: ecurve-quad-golden-rule).
- `native/` - the game's C++ (since 2026-12-23, the user: "start porting things to C and C++"): a GDExtension on Godot's plain
  C interface, built by `python3 native/build.py` (clang + lld; Linux and Windows from Linux; the built files in native/bin
  go into git), loaded by scripts/core/native.gd. Ported: the ground (AtrGround, AtrWater: planet_shape.gd, planet_water.gd,
  cosmos_planet.gd's patches), the mesh simplifier (AtrSimplify: lod_morph.gd), the
  markets' warm-up (AtrEconomy: galaxy.gd), where plants stand (AtrPlants: flora_lods.gd, cosmos_planet.gd's near field), the ECurve
  mesher (AtrMesher: ec_mesher.gd), Talos's heavy work on cages (AtrCage: morpheas_exact.gd's economise, the curved edges' samples;
  AtrShape: ct_pick.gd / ct_view.gd - picking and the cage's lines; AtrTopo: ec_object.gd's adj, edit_mesh.gd's derive),
  the models' construction kits (AtrFaces, AtrSkin: empire_kit.gd's Mesher, ship_kit.gd, ship_armour.gd; AtrBlend: skin_blend.gd; AtrTown:
  cosmos_town.gd's Builder; AtrPictures: flora_lods.gd), ways and waters (AtrWays: cosmos_roads.gd, planet_water.gd's flood,
  cosmos_hull_grid.gd, waters_look.gd's lakes, river_traffic.gd's sea ways, lod_kit.gd's welding; AtrSea: sea_routes.gd); AtrMemory gives freed memory back (memory_back.gd). The scripts stay as the fallback and the
  reference: **a formula changed in one is changed in both** (tests/test_native_*.gd compare them to the last bit);
  `ATRAPOS_NATIVE=0` runs without it. A rebuilt library needs the game restarted.
- `scripts/ui/` - HUD (hud.gd, the gauge, radar, toolbar, event log), the menus (main_menu = title + Esc
  menu, ship_menu = the Automaton (Tab), station_menu), pages, theme (NeonTheme), Archive/Encyclopedia.
  The title's corners: TitleWork (lower left - a bar for each background load; new background work at the title
  reports there) and TitleProgress (right - the open version's patches of 24).
- `scripts/editor/` - Talos: only Morpheas, Animation and Effects since 2026-12-10 (Proteas, the data editors, the Mod
  Editor, the Level editor and Cyclops were deleted - no code notes to keep). Morpheas (scripts/editor/morpheas/: one viewport, the top toolbar (morpheas_bar.gd), recipes - Recipes in
  scripts/world/assets/) hosts the ECurves editor (no rail entry of its own; F6 = Morpheas's modelling) - mesh_editor.gd + mesh/curve_tools.gd (each of these and mesh/edge_net.gd one class
  split over a chain of themed files extending one another - mesh_editor/me_*.gd, mesh/curve/ct_*.gd, mesh/edge_net/net_*.gd;
  the order and each file's theme in their headers, methods called below where they're defined declared @abstract in the
  chain's base; the tests: tests/test_curve_*.gd over tests/curve_case.gd; being rebuilt for quads-only - the design's track E): every model made of ECurve
  objects (faces, edges and vertices; never called "solids" - in the UI and docs; code identifiers like curve_solid kept for saved files) - a Blender-like workflow: Object mode (ECurve objects whole) / Edit mode (Tab:
  vertex / edge / face select 1-2-3, CurveTools.ec_edit), no editing of loose triangles; no modifiers (the Modifiers tool was removed 2026-12-10; booleans are layer states) - and the animation editor; EditTarget - where they save: the game or a mod),
  the Patcher (the title screen's Patch Notes).
- Mods: `scripts/core/mods.gd` (the first autoload): user://mods/<id>/ (mod.json, files/ laid out like res://,
  `<file>.json.merge` patches) mounted as a zip over res:// plus a front ResourceFormatLoader for what's load()ed;
  the title screen's Mods (scripts/ui/mods_screen.gd); a start that never reaches the title runs without them next time.
- Scenes: `scenes/ui/`, `scenes/world/cosmos.tscn` (the game), `scenes/editor/`. Shaders: `shaders/world/`
  (the 3D world's), `shaders/` (UI, characters' PBR).
- Standing directions: photoreal, cinematic (no cel shading/outlines); everything a 3D model, modular -
  pieces swapped, colours/textures as shader parameters; the empires' looks kept; one theme everywhere
  (the game's HUD and menus - NeonTheme) and one typeface (Atrapos Sans, made by tools/make_font.py) - code alone (the code editors) in Hack, a typeface made
  for code (NeonTheme.code_font; assets/fonts/Hack-LICENSE.txt); text
  never under 14 px (Settings.MIN_FONT - the helpers clamp; tests/test_fonts.gd); no helper text (the tutorial's icon); walk in and out of ships
  through doors, no teleporting; NPCs too - every one boards and leaves a ship up / down its ramp, never appearing or vanishing out of thin air (the user, 2026-12-17); the camera never clips.

## Windows: mine upper-left, the user's playtests lower-left (a rule - always)

Since 2026-12-04 (the user: "make a rule and always follow it, your playtests up left, my playtests low left"), and the
game enforces it (Settings.window_at): **every window I open passes the user arg `--bot`** - it goes to the upper-left
(0,30) by itself, takes no focus and no mouse - plus `--mute`; **a playtest opened for the user passes `--playtest`** - it
goes to the lower-left by itself (their resolution setting, kept on screen) - plus `--mute --live`, never `--bot`, no
`--resolution`, their user data backed up first and never restored. Forms:
`godot --path . --position 0,30 --resolution 1600x900 [-s <script>] -- --bot --mute <args>` (mine) and
`godot --path . -- --playtest --mute --live` (theirs). No window of mine without `--bot`: check the command before every
windowed run, and spell the form out in every brief to an agent that may open one.

**One window of mine, kept open** (since 2026-12-08, the user: "i would prefer if you kept it at one window and reload
things because usually every time you open a window it take away my mouse focus"): `python3 tools/bot_window.py` opens
it once (upper-left, muted, LiveLink port 6072, its own user data ~/.cache/space-atrapos-bot) - then every check goes
through it: `LIVE_PORT=6072 python3 tools/live.py reload|eval|run|shot|state`. No window opened and closed per check;
`bot_window.py restart` only for what can't hot-reload. Tests run headless (no window). Windowed tools that must be
their own process (fps_test - only on optimise / publish; the Linux export's shader baker; ship_sheet) run with
XDG_DATA_HOME from `bot_window.py env` (fps_test does it itself): its bot_override.cfg - read through project.godot's
config/project_settings_override before the window exists - makes the window minimized, and Settings._bot_window shows it
again a few frames on, behind the user's windows: a regular framed window, in the taskbar to click, that never takes the
focus (XFCE focuses a window that appears normally; NOT WINDOW_FLAG_NO_FOCUS - on X11 that's a frameless utility window
out of the taskbar - the user: "dont make a borderless window, keep it a regular window behind my vs code window unless i
click on it, also i want it available in my windows bar").

## Live coding: every feature reloads into the running game - never a restart (a rule - always)

Since 2026-12-06 (the user: "make a rule for living coding that everything should be able to reloading during execution
and there will be no need to restart the game, follow this rule from now on when you implement a new feature always"):
every change, every new feature, reaches the user's running game through LiveLink's hot reload (`python3 tools/live.py
reload <paths>`, then `live.py log` - "restart needed" there means the rule was broken: fix the code, not the game).
- No new member variables on scripts whose objects are alive (nodes, the Cosmos chain, NPCs, the walker...): new state in
  `set_meta`/`get_meta` or a child node of its own (found by name, made when missing). Never remove member variables
  mid-session either (leave an unused one till a publish).
- No new `class_name` for new scripts: a script of its own with no class name, loaded by path (`load("res://...")`).
- Construction-time work self-heals: what's built once (in `_ready`, a build, a world's generation) notices it's stale
  and rebuilds itself - a plan signature in a meta (CosmosDungeon "plan"), a file's mtime watched (the walker's
  model.json), "made if missing" (LabyrinthWalk's rope pieces); for a world's ground / caves change, rebuild it in place
  live (e.g. sleep the dungeon, rebuild the patches near) rather than asking for a new game.
- Then verify it in the user's game (port 6070): a screenshot (`live.py shot`) or a state read - and say what was
  reloaded.

## Task by task, each shown at once in the playtest (a rule - always)

Since 2026-12-22 (the user: "when you finish the task, I want you to immediately update my playtest so I can see the results,
and then you can move to the next task"): one task at a time - a new request that belongs to the one in hand joins it, any
other waits its turn; big tasks broken into small pieces so results show as fast as possible; the moment a piece is finished
it's reloaded into the user's running playtest (port 6070) and they're told what to look at - then the next piece.

## Performance: fast, snappy and light - frame rate, loading, memory (the optimise pass)

Since 2026-12-17 (the user: "It's not just frames per second that I want optimization. I want the entire experience to
feel snappy and fast and pretty light as well" - loading times "when the game starts and also when the game loads a new
game", "the use of memory", "anything to do with performance"): **every "optimise" (and so every "publish" / "publish
game") measures and improves all of it**, not only the frame rate:
- **Loading times** - `python3 tools/load_test.py` (a real window, its own user data, a quiet machine): the start to the
  title ready (the menu answering), New game to in control on foot, Continue (a save) to in control, a jump / landing to
  settled, Talos and Morpheas opened, an asset opened in Morpheas. Each against its bar and its baseline
  (tests/perf_baseline.json); the slowest steps profiled (what runs on the main thread, what waits on what) and cut -
  work moved to workers, done once and cached, done lazily (only when first needed) or dropped.
- **Memory** - the same run reads the process's RAM (RSS) and the GPU's memory (VRAM, nvidia-smi) at the title, in game,
  in Morpheas, and back at the title after a game (a leak: memory not given back); against the bars and the baseline;
  the biggest users found (textures, meshes, caches never emptied, resources kept by nothing) and cut.
- **Snappiness** - nothing that answers your input waits on a load: menus, tabs, panels and buttons respond in the same
  frame; a slow action shows its progress at once.
- **The frame rate** - the bar below.
The bars (this machine - RTX 2070 Super, 1920x1080; set 2026-12-17, only ever tightened): the title ready within 5 s of
the start (shaders kept from before), New game in control within 15 s, Continue within 10 s, Morpheas open within 2 s;
RAM under 3 GB in game, VRAM under 3 GB in game, back at the title within 15 % of the first title's. A step 25 % worse
than its baseline is a regression to fix (or explain) in the same pass. Report each number beside its bar and the last
run's (`load_test.py` writes ~/space-atrapos-builds/perf/p<patch>.log); store a new baseline after a real gain
(`--save-baseline`).

### Frame rate: fast enough, nothing loads in the foreground

**Only on "optimise" - or "publish" / "publish game", which run it first (never "publish change")** (since 2026-12-05, the user: "do not run FPS optimisations unless i request it with command
\"optimise\""): no frame-rate tests (fps_test.py), profiling or optimisation passes unless the user says "optimise" -
then measure and fix against the bar below. Otherwise write code with the habits below, but don't measure or tune.

**THE ABSOLUTE MINIMUM: 120 FPS, everywhere** (since 2026-12-23, the user: "bring back the rule that had 120 frames per second
being the absolute minimum ... if it doesn't run, you have to make it run. No matter what"): no scenario outside a loading
screen may average under 120 - a miss is FIXED in that optimise, never reported and left, also when an earlier release had
it. This outranks the "a miss already in the last release is reported, not fixed" and "~20 minutes" lines of the publish rules:
nothing is published with a scenario under 120. Fix the cost first (cheaper code, shaders, draw distances, fewer draws),
then the amount; keep the looks as they are as far as can be, and say what was traded.
Since 2026-11-30 the bar is "fast enough", not 600 FPS (the user: "i dont care about the FPS limit, instead
make sure that the game runs fast enough"). On this machine (RTX 2070 Super, 1920x1080) every scenario of
`python3 tools/fps_test.py` (a real window; `3d`, `loading`, `talos`, `title` to filter) must average 120 FPS or
more (2026-12-06, the user: "lower minimum limit for FPS for optimise to 120 FPS" - after 240, then 180, were tried), with 95% of frames within 16.7 ms (60 fps), no frame over 50 ms. **Not under a loading screen** (since
2026-12-17, the user: "when there's a loading screen, I don't really care so much about how many frames per second I'm
getting"): a loading step's frame rate isn't judged - only its time (the loading bars above) and no freeze (a frame over
250 ms, the veil's animation stopping); everything played outside a loading screen keeps the full bar. Being under 3/4
of the baseline (tests/fps_baseline.json) is a warning to look at, not a failure. Don't chase percentages above the
bar. Load everything in the background and never freeze. On "optimise", run the test after anything that adds per-frame work,
nodes, drawing or loading. Measure on a quiet machine: the user's playtest window open roughly halves the numbers,
so measure when it's closed or say so. Habits: meshes and scatter built on workers (MultiMesh buffers made there
too), shared meshes, few surfaces a model (CosmosModels merges), draw ranges on small things, shadows only near,
periodic work paced by time not frames, LOD visits rare when slow, nothing heavy in one frame, worker tasks always
waited for. The 3D scene builds itself a piece a frame under the loading veil (Cosmos: `await _stage()`,
`build_settled()`). New kinds of 3D visuals go into CosmosWarm (drawn at the title).

## No screenshots in the docs

Since 2026-12-02 (the user's call) the guide, the tutorial and the encyclopedia have no screenshots: text only. Don't add
pictures of the game to data/docs/*.md, the README or anything documentation (the doc-shot system - DocPictures,
shots.json, tools/doc_shots.py - was removed).

## Characters: made by the game's own code (no Blender, since 2026-12-07)

The user's call (2026-12-07: "delete all overrides port everything to godot, dont depend or use blender anymore"): every
character - the automaton (art id "player"), the pirate, Kilon Alios, the Minoan android and each empire's (guard,
athenian, spartan, mycenaean, ionian, cycladic), the skeleton, the demon, the Minotaur - and its gear (rifle,
minotaur_labrys) is made by GDScript in `scripts/world/models/android/` (no class_name anywhere: load by path):
poly.gd (PolyMesh: bevel, solidify, shrinkwrap, triangulation), kit.gd (the part makers box / loft / tube / ball / plate /
decal..., the materials table, merge into Body + Detail), bones.gd (the skeleton), rig.gd (the pose solver, cloth chains,
pauldron fit; bake -> Animation), moves.gd (every clip as key poses, 30 fps), build.gd (`build(id, skin_script = null)` ->
{scene, info, gear}), skins/<skin>.gd (materials() + build(); guard/athenian/... extend minoan.gd and override make()),
characters.gd (Characters: ensure / scene / info / stale - memory, then the bake res://art/characters/<signature>/ (an md5
of the makers' scripts; git-ignored), else user://cache/characters/<sig>/, else built on a worker). Ported in Blender's
space (Z up, faces -Y) with one conversion to Godot's in build.gd; Python keyword args became one trailing Dictionary.
- **Names are a contract**: bones (upper.L, hand.R...), materials (AUT_Armor / AUT_Red / AUT_Glow recolour slots; parts
  hidden by prefix - MIN_Rifle* / MIN_Bow* / MIN_Axe*), clips, nodes (`<id> > Rig > Skeleton3D > Body (+Detail)`,
  AnimationPlayer tracks "Rig/Skeleton3D:<bone>"). KIT_Ink is never emitted. Photoreal, clean surfaces (no dirt or wear).
- **The bake**: `godot --headless --path . -s tools/bake_characters.gd [-- --fixtures]` (~35 s for all; nothing to do when
  current). tools/test.py runs it (with --fixtures: the tests' rigged character files, tests/fixtures/art/<id>_3d/ - the
  generated automaton, pirate and Minoan exported as glTF, git- and import-ignored); **an export runs it first** in the
  export's worktree (else the players' game makes them at the title). Stage3D.warm makes missing ones on workers at the
  title (TitleWork's "Making the characters").
- **Live**: saving a skin (or any android/*.gd) is noticed - Stage3D.refresh: the characters dropped, made again on a
  worker, put back on the people (the walker's "remake" meta). Never block the main thread on a build: it needs frames.
- **Edit**: Morpheas > Generated > Characters - an entry each ("char_<id>", its skin's code; morpheas_adapters.gd
  `_character`), built from the code as typed; its tutorial teaches it. Gear is separate (replaceable): a skin's GEAR
  ({id: bone prefixes}) is made with it and merged on at run time (CosmosModels.gear_parts / wear); never build weapons or
  carried things into a body. tests/test_characters.gd checks them all.
- external/ holds only what's the game's (2026-12-07 clean-up): the old Blender work, the raw doc shots, the old reference sprites and
  realtime_plan.md were moved out to ~/space-atrapos-archive/external-2026-12-07/ (not synced; nothing ran them).
  ECurves' character features (variants, bind to bone) remain for a mod's own rigged files (MeshIO.is_character:
  <...>/art/<id>_3d/<file>).
In scripts run with `-s` (fps_tour.gd, tools/ship_sheet.gd) load class_name scripts at run time
(`load("res://scripts/sim/skills.gd")`): naming them makes the script fail to compile - and the run hangs.

## The 3D game

Entry: title (scenes/ui/main_menu.tscn) > New game / Continue / Load > scenes/world/cosmos.tscn under the
LoadVeil (CosmosGame.begin / begin_state). Saves: the old format (SaveGame slots; Cosmos.get_save_data =
CosmosGame.snapshot: player, galaxy, missions, quest, ship position in map units, "cosmos3d" extras).
Scale: 10 m a map unit (PlanetShape.PX_TO_M). New 3D materials: add one to CosmosWarm (no compile hitches);
share meshes; characters through CosmosModels (made by Characters - above). Tests: tests/test_cosmos.gd; frame rate: `fps_test.py 3d`
and `loading`; my own windows always pass the user arg `--bot` (the upper-left, no focus, no mouse capture - "Windows" above).
Done since: big stations (CosmosStation: pads, lifts, solid parts - push_out / cam_hit), manual docking (F a pad,
thrusters Space/Ctrl/Q/E, touchdown, the lift), traders on pads (haulers); towns (CosmosTown: palace, houses,
shrine, storehouse, landing field - one mesh, building.gdshader slots; PlanetShape.flats level their ground;
citizens = CosmosNpc.citizen_of, recoloured via CosmosModels slots); space monsters (CosmosMonster: a kit of
lofted parts, one mesh, monster.gdshader sway; lairs = monster signals); the 2D animals (CosmosFauna.SPECIES); each empire its own
stations (CosmosStation._athens / _sparta / ...), ships (EmpireHulls), hangars and crews (CosmosHangar,
CosmosNpc.people_id / dress), town architecture (CosmosTown.Builder by `emp`) - from the reference sheets in
external/images/<empire>_ships_1.png / _spacestations_1.png and data/sprites/tile_<empire>_*;
the guide/tutorial for 3D; controls as Keybinds actions; every ship boardable (2026-12-02: a stern doorway whose door lets
down as the ramp - a boarding stair on small ones - legs out of bays, wings folding, rooms fitted in every hull with a
boarding bay at the door: TraderInteriorLook / CosmosNpcInterior; yours: ShipInteriorLook; look them over with
`godot --path . -s tools/ship_sheet.gd -- --bot --mute --out=DIR [empires|yours] [--gear]`; tests/test_ships.gd). Pending: more of the 2D game's systems in 3D
(mining, the other signal kinds, the main quest's characters, skills on foot), interiors of the buildings.

## Commands: publish change, publish game, publish, new version

The user's words for releasing work (since 2026-12-03); each one does all of its parts and reports each part's outcome.
**"publish change" is fast: no tests, no optimise** (since 2026-12-08, the user: "i want to make publish change a lot
faster, avoid any tests both for correctness and optimisations, instead all relevant tests are move to commands publish
and publish game, publish change does the things as fast as possible only publishing the new patch with minimum extra
steps and git commit and git push, git releases are also moved to the publish game and publish commands"). **"publish"
and "publish game" start with "optimise"** (the whole suite + the frame-rate pass; test_patcher included), its fixes going into what's published - "publish game" alone publishes them as a change first (else
they'd be missing from the build).
**Every publish is timed and reported** (since 2026-12-08, the user: "any time you do any publish to time it and give a
detailed report how much time it took and what took what amount of time"): `python3 tools/publish_timer.py start
"<command>"` first, `phase "<name>"` at each step (tests, frame rate, patch, exports, itch, GitHub - and any fix or
investigation as its own phase), `note` for what slowed it, `end` last - then the report: the table it prints (each
phase's time and share, unaccounted gaps explained) and what to cut next time. Runs kept in
external/patcher/publish_times.jsonl (`report 5`: the last five).
**Fast publishes** (the user, 2026-12-08: the 0058 publish took 1 h 46 min - "insanely long"): the target is "publish"
in about 20 minutes (suite ~12, frame rate ~5, patch < 1, builds + itch + GitHub ~4). So:
- the whole suite once: `python3 tools/test.py --if-changed` (skipped when it already passed on this very tree); after a
  fix only `python3 tools/test.py --failed` plus the touched files' tests - never a second whole run; a hung process is
  killed after 5 minutes and named (never a 15-minute wait);
- load_test once (loading + memory, ~/space-atrapos-builds/perf/p<patch>.log) and fps_test once, its full log kept in ~/space-atrapos-builds/fps/p<patch>.log (never piped through head/tail); a miss is
  re-run once alone (`fps_test.py <filter>`); whether it was there before is read from the last publish's log - no
  worktree of the old release; a scenario under 120 FPS is fixed before the publish goes on, whoever's it is (the absolute minimum, 2026-12-23); other misses already in the last release are reported;
- a real bug found: fix it, but tell the user at once that it holds the publish up;
- no agents for patch writing (patch.py draft / publish); the itch driver checked first (its browser often gone: restart it).
- **"publish change"** - only the patch, **a few minutes at most** (the user, 2026-12-08: "publish change should not take
  more than a few minutes ... make sure it remains fast in the future"): `python3 tools/patch.py draft <id> <name> "<title>"`
  (the entry drafted from pending.md in well under a second - read it, rewrite its summary into one good paragraph, fix any
  step that reads badly), then `python3 tools/patch.py publish data/patches/<file>.json` (checks, the review - hand-written
  notes only if already there, else `--auto` from pending.md - baseline, commit, push: seconds). No test runs, no
  fps_test, no screenshots, no agents, no per-hunk notes written by hand, no release, no builds. Keep it that way: anything
  slow that seems needed goes to "publish" / "publish game" or into patch.py's automation, never into "publish change".
- **"publish game"** - the game online: export Linux / Windows from a clean `git worktree` of the pushed commit,
  zip with versioned names (`SpaceAtrapos-<version>-p<patch>-<platform>.zip`), upload both to itch.io (and remove the old
  uploads), and a GitHub release (`gh release create v<version>-p<patch>` with the Windows and
  Linux zips, run inside the repo). The itch route is in memory (release-builds-itch); the user logs in to itch themselves.
  Unpublished pending changes aren't in it - say so if there are any.
  **No web version, ever** (a rule since 2026-12-07, the user: "make a new rule to no longer provide a web version at
  all"): no Web export, no web zip, no web probe, nothing for the browser on itch (the project is "Downloadable") or in
  the GitHub release. The game's web code paths (Settings.on_web, the Web preset) stay unless the user asks.
- **Clearing the machine** (since 2026-12-17, the user: "the permission to close my playtest or any window i have open that is
  interfering with the publish process"): "publish" and "publish game" close the user's playtest (saved first) and any of
  their windows taking the GPU / CPU before the suite and the first fps_test - no asking; a game they're playing stays (the
  golden rule). The steps: the publish skills' step 0. One-off items for the next publish: external/patcher/next_publish.md.
- **"publish"** - everything: "optimise" (tests + frame rate, failures fixed), "publish change", then "publish game"
  (builds, itch.io, the GitHub release).
- **"optimise"** - the whole test suite (`python3 tools/test.py`, failures fixed), then performance as a whole ("Performance"
  below - since 2026-12-17 not just the frame rate): the loading times and memory (`python3 tools/load_test.py`) and the
  frame rate (`python3 tools/fps_test.py`), on a quiet machine - nothing else on the GPU; every number against its bar
  and baseline, the slow and heavy ones profiled and fixed; report each. Never without it - or
  "publish" / "publish game", which run it first.
  **Every optimise is timed and kept** (since 2026-12-17, the user: "keep track of every time optimization takes place
  ... how much time it really takes" - it ran ~2 h against a 20-minute aim): `publish_timer.py start "optimise"` first (a
  "publish" times it as its phases), a `phase` each step (suite, each fix, load_test, fps_test, each perf fix), `end`
  last; the report gives its table AND the history - `python3 tools/publish_timer.py report 20 optimise` (and `publish`):
  this run beside the ones before, what grew, what to cut. The aim stays ~20 minutes of working time.
  **The user can pause or stop it at any moment** (the user: "make sure that I can stop or pause the optimization at any
  point if I want to ... play a game or just play with my playtest"): "pause" / "wait" / "I need the PC" -> at once
  `python3 tools/load_guard.py pause` (every Godot of mine stopped and held, new ones too; the timer books a "paused"
  phase; test.py's hang clock stops) and nothing heavy started till "resume" / "continue" -> `load_guard.py resume`.
  "stop" -> pause first, then end it: TaskStop my background tasks, kill my Godots (by pid), `publish_timer.py note
  "stopped by the user"` + `end`, and report what was done and what's left. A fps_test / load_test scenario that ran
  across a pause is void - run it again after resuming.
  **Never redo what's done** (since 2026-12-17, the user: "make sure that in the next optimization you don't redo this if
  it's not really necessary ... do things that will allow the optimization process to take less time without
  compromising on the frame per second limitation" - 120 FPS for the entire game stays): `fps_test.py --if-changed`,
  `load_test.py --if-changed` and `test.py --if-changed` skip a run whose inputs (tools/perf_sig.py: the game's code,
  shaders, scenes, data, assets) are the very ones it last passed on; a miss re-run only alone (its scenario's filter);
  `external/reports/optimise_log.md` read first and written last - each pass's numbers, what was fixed, what was looked at
  and found not worth it (never investigated again unless what it depends on changed). Re-measure in full anyway when
  the engine, the drivers, the renderer settings or the machine changed, or a check looks wrong.
- **"new version"** - since 2026-12-03 a version holds exactly 24 patches (the user's rule): the 25th starts the next
  version by itself (`patch.py baseline` - VERSION_SIZE; id + 0.01, named after its first patch, `"open": true`, the old
  one closed). So "new version" (the user's words, maybe a name) gives the open version - the one being filled - its
  title and name (rename its file `version_<id>_<name>.json`, title, summary's opening); it never closes a version
  early. Commit with the next "publish change" (test_patcher runs with the next "publish" / "publish game").

## Patches: track every change, publish when asked

The user reviews changes in the game's **Patch Notes** screen (the title screen's Patch Notes; scripts/editor/patcher.gd - "the Patcher" below): each patch
entry (data/patches/<id>_<name>.json) has a one-paragraph summary, a step-by-step
vector infographic, and a code review with diffs and explanations
(format: header comment of scripts/editor/patcher.gd). Changes are tracked between patches:

- The tracking lives in `external/patcher/` (not imported by Godot - it has a
  `.gdignore`; not in builds - all of `external/` is excluded on export).
- Tracking is automatic: `external/patcher/snapshot/` + `manifest.json` hold the game as of
  the last published patch; `python3 tools/patch.py status` lists everything changed
  since. Never edit `external/patcher/snapshot/` or `manifest.json` by hand.
- **After every change you make, add a section to `external/patcher/pending.md`**: the date,
  what was asked, what was done (and why), numbers worth an infographic (sizes,
  timings, counts), the files changed and new assets. Keep it current - it's what
  the patch entry will be written from, possibly in a later session.
- Publish only when the user asks ("publish change" / "publish", or "make a patch entry"). The fast route (always for
  "publish change"): `patch.py draft`, polish the summary, `patch.py publish` (above). The long form, when a patch
  deserves hand-made pages (only if the user asks for it):
  1. `python3 tools/patch.py status` and read `external/patcher/pending.md`.
  2. Write `data/patches/<next id>_<name>.json`: id, title, date, a one-paragraph
     summary, and steps (title, caption, diagram on the 1000 x 560 canvas; text size 16 or more, labels inside their boxes, no texts over each other - test_editor.test_patch_diagrams_readable checks, at the next "publish" / "publish game") - look at
     data/patches/0001_streamed_planets.json for the style (no screenshots on "publish change": lay the boxes out by their numbers).
  3. `python3 tools/patch.py notes-template <scratch>/notes.json`, fill in an
     explanation per file and a [title, note] per hunk - for code hunks
     [title, note, [[at, text]...]]: explanation bubbles, each pointing at the
     line containing `at` and saying how that part works (the key parts of the
     code), then
     `python3 tools/patch.py review <scratch>/notes.json data/patches/<file>.json`.
  4. `python3 tools/patch.py baseline <id>` - the next patch starts from here. Then commit and push. (The editor tests -
     test_patcher checks every patch - run with "publish" / "publish game", not here.)

Versions group patches (the Patcher shows a tree: versions with their patches under
them). When asked to make a version (or add patches to one), write / update
`data/patches/version_<id>_<name>.json`: kind "version", id, title, date, a
one-paragraph summary, `patches` (the patch ids), and `steps` - one page per patch,
each with `patch` (its id), title, text and a diagram (like a patch step: what that
patch brought, at a glance; see version_0.31_worlds_empires_and_3d.json). Screenshot the
pages, run test_patcher. Patches not in any version show at the top level. **New patches join the open version automatically**: `patch.py baseline <id>` (step 5) appends the patch, a page for it and a line in the summary to the version file marked `"open": true` (else the newest; now 0.32) - then polish that page (its text, a real diagram). **24 patches a version, no fewer, no more** (since 2026-12-03): when the open version is full, the next patch starts a new one automatically (patch.py new_version) - polish its title and summary then. 0.31 "Worlds, empires and 3D" is patches 0001-0024, 0.32 "Make it yours" 0025-0048.
