## 2026-12-11 - S6: vehicles and props are spline cages, always (track S6 of "every asset as generator cages")
Asked: make the hover barge, farm vehicles, loader, cargo arm, containers / crates, the waystone, the equipment (helmets, arm
guards, shields, weapons), the loot pouch and the glow / plume / halo fx parts spline cages by ship_cage.gd's method (boxes 8
corners, cylinders rings of 8 on arcs, poles 2 x 2, smooth AUTO edges, flat faces in a level-0 object), switched on by default,
the switch and the superseded point-per-vertex recording deleted, game meshes through LOD, nothing heavy on the main thread.
Done (scripts/world/models/props_ec.gd):
- The switch is gone: USE_EC, the Engine meta "props_ec" and `set_ec` deleted; `use_ec()` is true except inside `old(fn)` - the
  stand-in drawn (plain mesher, never kept, same contract) while a cage is made on a worker (`soon`) so the main thread never
  builds one. Cache keys still carry `tag()` ("|ec") so a stand-in is never kept as the real thing.
- EmpireKit.Mesher looks (barge, farm vehicles, loader, cargo arm, container, crates, waystone): `mesher()` is now station_ec's
  cage Rec (ship_cage.Rec: box / panel / slab faces in the part's level-0 "flat" object, cylinders and cones rings of 8 on arcs,
  domes and lathes with 2 x 2 poles, AUTO smooth edges), instead of ship_ec's point-per-vertex Rec; object chunking kept for
  meshing on workers side by side. Game level: ship_cage.GAME_LEVEL (1).
- EquipmentLook.Mesher (`EqRec`, gear + weapons): rewritten. A grid surface (lathes, tubes, balls, shells, visor bands) is one cage of
  the rows and columns it needs: `Quads.grid_cage` - a ring of 8 where it wraps, rows / columns dropped within 2.5 mm of their
  neighbours' line (Douglas-Peucker), poles (a row of one point) a 2 x 2 grid of quads, every edge a Catmull-Rom AUTO curve where
  its neighbouring spans are alike (a short span beside a long one stays straight - the curve overshot the spear tips by 13 cm),
  a row where the profile turns more than 40 degrees a crease, faces wound to face out (flip / both as before). Boxes are 8-point flat
  objects (level 0, own normals); a blade is its polygon's triangles paired into convex quads (a leftover triangle 3 quads) on both
  faces plus a quad a side of its outline. Material ids, COLOR (linear albedo) and CUSTOM0 (metal / roughness / glow / slot) as before.
- The loot pouch (loot_look._ec): the sack one grid cage (ring of 8, the rows its profile needs - forced at the cord band's
  colour / material changes, poles 2 x 2), the clasp a flat 8-point box or an 8-ring disc capped by poles, the pin a box. The pouch
  mesh (CosmosLoot.mesh) waits for the cage made on a worker at the title (props_ec.warm adds "loot|ec").
- fx parts (`fx_cone`, `fx_ring`, `fx_disc`): rings of 8 smooth edges at level 2 (drawn at level 1) instead of 14-20 straight segments;
  corner colours bilinear (bright roots, clear tips); a disc a 2 x 2 pole grid.
- Quads.arrays never waits on a worker group from a worker thread (meshes its objects one after another there).
- LOD: `props_ec.lod(v)` (main thread) gives every mesh made by `commit` and every `soon()` value LodKit.later chains (the
  equipment is skinned into the characters' meshes, which have theirs).
- tools/ec_props_bench.gd now prints cold build times (plain mesher stand-in vs cage) with vertices, points and faces;
  tools/ec_props_sheet.gd uses `old()`.
Numbers (points of the cage; before = point-per-vertex Rec / EqRec): barge 2718 -> 2262, stop 299 -> 131, tiller 1984 -> 1574, harvester
2454 -> 2162, loader 1060 -> 892, crested helmet 1512 -> 664, plated vambraces 3256 -> 1168, aegis field 1139 -> 505, marksman
rifle 508 -> 144, labrys 850 -> 446, loot pouch 342 -> 90, waystone 200 (same), crate 48. Cold builds (a loaded machine, ms,
stand-in -> cage): barge 30 -> 260, tiller 63 -> 126, loader 30 -> 96, arm 50 -> 95, container 11 -> 80, crested helmet 25 -> 217,
vambraces 37 -> 344, rifle 77 -> 53, loot 75 -> 46, waystone 75 -> 26 - all on workers or cached.
Tests: test_ec_props 13/13 (rewritten: PEC.old(fn) is the reference; test_off_by_default -> test_always_on; loot winding checked
against the mesh's normals), test_loot 5/5 (small-mesh bound 400 -> 1200 vertices: the cage at level 1), test_equipment 5/5,
test_cargo_arm 5/5, test_loader 5/5, test_city_ports 6/6 (others: see the notes below).
Kept on purpose: `old()` and the plain EmpireKit.Mesher branches of the looks (SurfaceTool fx, plain loot) - they build the stand-in
a main-thread caller draws while its cage is made on a worker; deleting them would put a cage build (30-340 ms) in a frame.
Files: scripts/world/models/props_ec.gd, scripts/world/looks/loot_look.gd, scripts/world/life/cosmos_loot.gd, comment edits in the
looks / waystone, tests/test_ec_props.gd, tests/test_loot.gd, tools/ec_props_bench.gd, tools/ec_props_sheet.gd.
