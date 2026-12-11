
## 2026-12-11 - Optimise: loading frames, the title's script loads, station windows

Asked: the 2026-12-11 frame-rate pass after every asset family went to ECurve cages (misses: loading 1149 / 1944 ms frames,
the title's 357 ms and 20 hitches, towns, a few worst frames).

- **Ship interior (the loading steps' 1.0-1.9 s frame)**: `CosmosShipInterior._lift_build` meshes the lift's platform and gate cages
  on the main thread through `ship_ec.Rec.prime` - a group task on the worker pool that the main thread waits on. From the title
  the pool is full of LodKit chains (low priority), so the wait was 1.8 s; after a jump (idle pool) the same step was 8 ms. The
  cage groups meshed from the main thread (ship_ec x2, props_ec, town_ec x2, veins_look) now go in as high-priority group tasks.
  Loading "3D space from the title": worst frame 1058 ms -> ~110-160 ms; the ship step 1800 ms -> ~90 ms.
- **Stations (finish step 260 / 1000 / 170 ms)**: a station's port windows were meshed in `finish()` on the main thread (a cage
  of every pane: 962 / 402 / 128 ms on the big ones); now meshed on the bake's worker (`_bake`'s task builds the recorder,
  `_bake_poll` puts the "Windows" mesh in; Morpheas's split build keeps the old sync path). The guns' meshes (`gun_meshes`, 282 ms
  on the first station) are made by CosmosWarm's `_ecurve` step at the title (kept for the run).
- **Title (356 ms, 20 hitches)**: `_ecurve` (248 ms on the main thread) moved to a worker (ON_WORKER); the 68 GAME_SCRIPTS were
  `load()`ed on the main thread, 4 ms budget a frame, but single scripts compile in 50-150 ms (river_barge, town_farms,
  farm_site, sea_wrecks, fishing...: ~1.1 s of 50-150 ms frames at 2.8-4.1 s) - now one at a time on a worker task (the warm
  node waits for the last before ending: `warm_gs_in`). Tried the threaded ResourceLoader first: starved behind the pool. REVEAL_PER_FRAME 2 -> 1.
  Also in GAME_SCRIPTS now: town_homes, town_spaceport, town_palace, house_rooms, port_traffic, fx_ec (first `terminal_here()` on foot
  loaded them in the first HUD frame: 105 ms).
  Title: worst 357 ms / 20 hitches -> 79 ms / 5 (the rest: the first draw of the ECurve shaders' pipelines, 75 ms each, driver-side).
- Not fixed: town weight (4.7M triangles; a lod_bias of 0.6 on the town blocks changed nothing in the count - reverted),
  the first-town-arrival main-thread frames, the worst frames on foot / pirate camp / twister (no main-thread cause found yet).

Final whole run (~/space-atrapos-builds/fps/p0074b.log): under the bar - title (393 fps, worst 78 ms: two ECurve-shader first-draw
compiles of ~75 ms), on foot among plants (worst 76 ms), under the sea (51 ms), running into a town (117 fps, worst 258 ms),
walking through a town (117 fps), talos morpheas (worst 90 ms), loading from the title (worst 42 ms, was 1149), the jump
(3346 ms at frame 3, in the full run only: the scene's teardown after the long 3d runs - waiting on worker tasks; not traced).
Tests run: test_cosmos, test_ec_stations (flaky "1 didn't run" twice in parallel, passes serial and on the third run),
test_ec_towns, test_ec_ships, test_ec_props, test_palace_station, test_ships - all pass.
