# To do at the next "publish" / "publish game" (the user, 2026-12-17: "add those two for the next publish")

Do these first (each its own publish_timer phase), then strike them off here.

1. [x] (done 2026-12-19: no playtest open; others' programs - a browser tab, another session's LOVE game - left, noted) Clear the machine BEFORE the first test / fps_test run - the user's playtest and any window of theirs taking the GPU
   or CPU (standing permission; the skills' step 0). At 0114 the first fps run was made with their playtest open
   (title 37 fps, on foot 64 fps - noise) and had to be redone: 21 min instead of ~7. (A standing step now - this item is
   ticked when the next publish has done it.)
2. [x] (2026-12-23: what was left - the planet's own tasks - looked at: a planet is only freed with the whole scene, behind the
   loading screen, and its tasks end on `_leaving`; no restructure needed) (2026-12-19: done for underwater, deposits, waters, rocks, ring_fields, mega_city, megaship, hangar (its nav now
   static: nav_of), fishing, custom_assets, and the planet's caves + water. LEFT: cosmos_planet's tasks bound to the planet
   itself - _build (patches), _design_flora, _stand_build, _nf_build - they read/write the planet: letting them go needs
   them rewritten to write only into holders; a restructure of the ground system, not done inside a publish) Convert the old blocking exit waits so the test_pirates teardown hang can't come back (0114: 1 h 22 min of the
   publish went on it). Pattern (as FreshLife / CosmosVeins at 0114): the work a Jobs job (`Jobs.add`), polled with
   `Jobs.done` + `Jobs.wait`, writing only into what it captured (a holder Dictionary / Array, never `self`); on
   `_exit_tree` / `_drop`: `Jobs.drop(id)`, never `WorkerThreadPool.wait_for_task_completion`. Long scans on the
   high-priority lane. Still blocking:
   - scripts/world/life/cosmos_underwater.gd `_drop` (design / area / water tasks, patches) - seen hanging
   - scripts/world/space/cosmos_planet.gd `_exit_tree` - seen hanging (can't hot-reload: memory hot-reload-worker-crash -
     do it with the user's game closed)
   - cosmos_deposits.gd, cosmos_waters.gd (ford task), cosmos_rocks.gd (carved), cosmos_ring_fields.gd, mega_city.gd,
     megaship.gd (skin_task), cosmos_hangar.gd, cosmos_fishing.gd (rod task), world/assets/custom_assets.gd
   Check: `python3 tools/test.py test_pirates` twice with no hang, and two parallel copies of the group
   (camp_ship_landed, ship_visits_land, abandoned_ships, fighting_pirates_clips) - `timeout -s SEGV` prints where a hang sits.

- [x] (done 2026-12-24 at 0133: both builds started from their zips' files, the library loaded in each, Windows under wine)
  (2026-12-23) The game has a native library now (native/, C++). Before an export: `python3 native/build.py` (current?). An
  export puts it BESIDE the executable (atrapos.linux.x86_64.so / atrapos.windows.x86_64.dll): zip the whole output folder, not
  just the executable, and check it's in both zips. (2026-12-23: tried with a small project - the Windows export run
  under wine loads it and works; the game's own Windows build still to be started once.)
