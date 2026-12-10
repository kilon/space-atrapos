## 2026-12-10 - S1: every ship is a spline cage, by default (track S1 of "every asset as generator cages")
Asked: the Minoan fighter's approved method (ship_cage.gd) for every ship; the switches and the old mesh path gone.
Done:
- ShipKit builds as cages always: USE_EC / `use_ec()` / Engine metas "ship_ec" and "ship_ec_rec" deleted; Design._init and
  Design.part make ship_cage.gd's Rec; `ShipKit.ec_rec()` = the cage Rec (sea and hover ship looks use it with no switch).
  EmpireHulls.set_ec -> remake(); design cache keys carry "|cage" (a running game's old entries are passed over).
  The one plain-triangle use left: a big design's cargo-hatch fitting tries (props "fit_try", was "ec_off") - thrown away.
- ship_cage.gd: Smooth (AUTO) edges made in the game's own build (`_finalize` -> MCage.smooth_auto, moved from MorpheasCage,
  which now calls it); `loft` (hover ship hull) drops sections that fit their neighbours' blend and paint; ragged `slab`
  (a tattered sail) merges triangle pairs into convex quads; flat faces (boxes, plates, panels, flat bands) go to a
  per-part "flat" object at level 0 (curved ones stay level 2); a clipped hatch band face that is a quad stays one quad.
- ship_ec.gd Rec.arrays: each object's mesh from the ECurve cache (ec_cache.gd, memory, key = ec_mesher.key) - the same
  leg/engine/design built twice is meshed once; `prime` meshes the recorders one after another (objects across workers).
- ship_ec.gd stays (the base of ship_cage and what stations, towns, props still record through until S2/S3/S6).
- Interiors (ShipInteriorLook, TraderInteriorLook) record through station_ec.gd's mesher (track D2, switch still off): left
  to S2 stations.
- Tests: tests/test_ec_ships.gd rewritten (plain build via fit_try as the reference; all quads, points < vertices / 3,
  cached second build, curves AUTO); test_morpheas_ecm lost its meta toggles.
Files: scripts/world/models/{ship_kit,ship_cage,ship_ec,empire_hulls}.gd, scripts/world/looks/{sea,hover}_ship_look.gd,
scripts/editor/morpheas/morpheas_cage.gd, tests/test_ec_ships.gd, tests/test_morpheas_ecm.gd.
Numbers (small / big, athens): cage points 5123 / 10856 against 30246 / 57168 old mesh vertices; faces 4147 / 8386; level-2 mesh
~250k / 420k vertices (the old mesh was 30k / 57k: meshes are ~8x heavier). Cold design builds on this machine 0.3-0.9 s
small, 1.0-1.6 s big (worker; EmpireHulls caches the result).
Later in the same track:
- The game's ship meshes are drawn at level 1 for the cages' level-2 objects (ship_cage.GAME_LEVEL; ShipKit.finish / ec_rec set
  meta "mesh_level" on the recorders; Morpheas's split builds and the cages' own level 2 are untouched): at level 2 the
  designs were 250-420k vertices and LodKit's chains for them ran for minutes (test_ships hung).
- ship_ec.prime now meshes every object of every recorder in ONE worker group (a group per recorder, waited on inside the
  pool, deadlocked once a design had 25 recorders); versions for the cache key read on the calling thread.
- Morpheas's ship adapter asks for the plain triangle build (props "fit_try") as its reference, so Tab still adopts an exact
  source (test_morpheas_ecm.test_engine_cage_from_its_generator still reads 24 mm against its 20 mm - morpheas_gen_cage.gd's
  own state, untouched here).
- Tests run: test_ec_ships 11/11, test_ships 16/16, test_ec_props 13/13, test_ec_stations 6/6, test_morpheas_ecm 14/15.
  test_sea_ships: test_passage_fare_boarding_and_arrival fails / hangs the same with the old plain mesher (not this change).
