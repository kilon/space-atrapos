## 2026-12-10 - S2: stations, ports, fields and interiors are spline cages, always (track S2 of "every asset as generator cages")
Asked: do for stations and interiors what S1 did for ships; the cages on by default, the switch deleted, the old mesh path
gone where nothing needs it, game meshes at a speed-picked level and through LOD, built on workers / cached.
Done:
- station_ec.gd: `on()`, `set_on()`, USE_EC and the Engine meta "station_ec" deleted. `mesher()` always gives the cage recorder
  (StRec now extends ship_cage.gd's Rec: rings of 8 on arcs, sharp creases, 2 x 2 poles, AUTO smooth edges, flat faces in a
  per-part level-0 "flat" object) with meta "mesh_level" = ship_cage.GAME_LEVEL (1: the game draws the level-2 objects at
  level 1; the station mesh then goes through LodKit.later as before). The plain EmpireKit.Mesher only when a caller passes
  `ec` false (a split build: Morpheas's pieces cut by triangle - the contract's reference).
- Every `SEC.on()` branch removed: CosmosStation (windows, bake, guns, _box / _cyl: no BoxMesh / CylinderMesh path, the
  "station_boxes" cache), CosmosHangar (hangar windows are always the one-quad cage), cw_caves (labyrinth gate column),
  minoan_palace_station_look (column, lamp: no plain cached mesh), landing_field_look.lamps.
- Looks of the family (hangar, spaceport, landing field, palace station, trader and your ship's interiors, your_hull_interior's
  terminals) were already recording through SEC.mesher: now cages with no switch. Contracts (pads, lifts, solids, doors,
  boarding bay, rooms' furniture) are the data the looks computed beside the mesh: unchanged.
- tests/test_ec_stations.gd rewritten without the on/off pairs (a split build is the reference where one exists).
Files: scripts/world/models/station_ec.gd, scripts/world/space/cosmos_station.gd, scripts/world/space/cosmos/cw_caves.gd,
scripts/world/station/cosmos_hangar.gd, scripts/world/looks/{landing_field,minoan_palace_station,hangar,spaceport,
trader_interior,ship_interior}_look.gd (comments), tests/test_ec_stations.gd.
Later in the same track:
- Game level: station recorders carry meta "mesh_level" 1 (ship_cage.GAME_LEVEL); a build with more than BUDGET_FACES (6000)
  level-2 faces (the Minoan palace station) is drawn one level lower (StRec._mesh_level) - at level 1 it was 364k vertices
  and its LodKit chain ran for minutes; now 145k, LOD chains for it and Athens done in about 10 s together. Meshes still go
  through LodKit.later (CosmosStation._bake_finish).
- Workers: ship_ec.gd Rec._mesh_objects and prime() mesh the objects one after another when called off the main thread (a Jobs
  task waiting on a worker group inside the pool never finished once the station bake, your ship's rooms and its hull ran
  together - the first Cosmos build of the Atrapos system never ended); the main thread still uses a group. StRec has the same
  guard. (Cold builds on a worker are a few times slower than a group; they're background.)
- Numbers: points vs mesh vertices - Athens 12320 points / 90588 vertices (level 1; 0.3 s bake); Minoan palace 35154 points /
  145146 vertices (0.85 s); Sparta 6728 points / 49056 vertices (0.2 s). Plain-Mesher reference not kept for counts.
- Tests: test_ec_stations 6/6, test_landing_field 10/10, test_holds 7/7, test_loader 5/5, test_palace_station 9/9,
  test_solids_edit 4/4, test_ships 16/16, test_npc_designs 9/9, test_cosmos 68/68, test_ec_ships 11/11, test_cabin_doors 7/7,
  test_cargo_arm 5/5, test_freighter_holds 3/3.
- Not done: Morpheas's station / interior adapters still show their plain pieces (split builds with per-triangle cutaway), not
  cages. test_morpheas.test_interiors_previewed_from_inside (the first build of "Spartan trader inside" takes over the test's 600
  frames: ~1.3 s on the main thread, longer serial on Morpheas's worker) and test_insides_hull_not_selectable (hangs > 200 s)
  still fail; not traced further.
Files (more): scripts/world/models/ship_ec.gd.
