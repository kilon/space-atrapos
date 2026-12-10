## 2026-12-10 - Ships as ECurve quad cages (track D1, the pilot port) - beside the old, switched off

Asked: port the ships (ShipKit, every empire's designs in EmpireHulls, your Minoan ship, ShipRig's parts, the sea and
hover ships, wrecks) to quad-only ECurve cages - few big objects, layers body / part:<id> / glass, neutral, no booleans,
the stern doorway and the cargo hatch built into the cage, every contract the game reads kept - built beside the old
ones and switchable, with before/after sheets, timings and tests.

Done:
- scripts/world/models/ship_ec.gd (new, no class_name): `Rec`, a drop-in EmpireKit.Mesher that records quads into
  ECurve objects (points welded per piece, faces wound outward, a triangle split into 3 quads, fans replaced by grid
  caps, a roundel one face with 4 arc edges) and meshes them with ec_mesher (a worker per object) into the same arrays
  the old kit gave. The old shading is kept by a crease rule (an edge is sharp where its faces' normals were recorded
  unlike). The fuselage's skin is one quad cage whose rings are snapped onto the cargo hatch's sill and lintel and the
  windows' frames, so the openings are holes in the cage (no faces cut away). The transom is a ring of quads that
  reaches the doorway's four corners, so the door fits with no gap. `model(d)` gives the design's ECM: layers "body",
  "part:<id>" (each moving part - legs#k, door, ramp, rams#k, radar - with its pivot and rest frame), "glass".
- ShipKit: `USE_EC := false` + the Engine meta "ship_ec" over it (`ShipKit.use_ec()`); a Design records into cages
  when it's on; finish() adds "ecm" and "ec_stats" to its output (everything else as before).
- EmpireHulls: cache keys carry "|ec"; `EmpireHulls.set_ec(on)` switches (yours rebuilt on next ask); a big design's
  hatch is fitted with the old meshers first, then the cage built once with the fit found.
- SeaShipLook / HoverShipLook (and wrecks, through SeaShipLook) take a recorder when it's on.
- ec_mesher: a fast path for plain (record-less) edges; an object may say `split_material: false` (smooth across
  its paint) - logged in external/reports/ecurve_quads/contracts_changes.md.
- tools/ship_sheet.gd: `--ec`, `--pair` (old | cage side by side), `--wire` (the cage's quads drawn over it).
- tests/test_ec_ships.gd (8 tests): valid quad cages, neutral, declared layers; contracts as before; the Hull's
  shell identical; doorway open and fitting; the hatch opening in the cage; parts pose; sea and hover ships.

Numbers (headless, this machine): old designs 59-78 ms small / 167-328 ms big / yours 144 ms; cages 170-230 ms small /
530-775 ms big (of which ~250-300 ms the old-mesher hatch fitting) / yours ~300 ms - all on a worker; the main
thread's part (ArrayMeshes made from the arrays) 3-13 ms a design, as before (old 3.4-10.5 ms); cached 0.01-0.04 ms.
Cages: 51-106 objects, 5.1k-10.6k quads a design; triangles drawn within +-3% of the old (pirates small +9%).
Sheets: 33 designs x 4 views, flying and landed (external/reports/ecurve_quads/ships/, gear/): median 0.2% of the
ship's pixels differ.

Files: scripts/world/models/ship_ec.gd (new), ship_kit.gd, empire_hulls.gd, looks/sea_ship_look.gd,
looks/hover_ship_look.gd, scripts/world/ecurve/ec_mesher.gd, tools/ship_sheet.gd, tests/test_ec_ships.gd (new).
