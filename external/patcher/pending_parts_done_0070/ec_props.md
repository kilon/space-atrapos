## 2026-12-10 - Vehicles and props as ECurve quad cages (track D4) - beside the old, switched off

Asked: port the vehicles and props to quad-only ECurve cages, beside the old code and switched off by default. The assets: hover barge and its stop, the farm vehicles, the cargo loader, the cargo arm, the container, the crates, equipment and weapons, the loot pouch, the waystone, the station props, and CustomAssets' build contract. Use layers "body" plus one for each moving piece, keep every object neutral, use no booleans, and keep every contract the game reads. Deliver before/after sheets, timings and tests.

Done:
- scripts/world/models/props_ec.gd (new, no class_name) holds the switch: `USE_EC := false`, with the Engine meta "props_ec" over it. `set_ec(on)` works live: every look's cache is keyed by it, and EquipRig forgets its looks. It also has:
  - `mesher()`: D1's Rec (ship_ec.gd), chunked into objects of about 160 faces so they mesh on workers side by side.
  - `commit(m)`: an ArrayMesh carrying its objects in meta "ec_objects".
  - `model(name, entries)`: the ECM.
  - `check`, `layers_ok`, `concat`, `prime`.
  - `Quads`: a recorder for raw arrays. Each face carries its corners' normals, colours and CUSTOM0, blended back over the face; a triangle becomes 3 quads.
  - `EqRec`: EquipmentLook.Mesher's drop-in, giving pbr_vc's arrays out.
- When the switch is on, each look gives the same keys and arrays as before plus "model": its ECM.
  - hover_barge_look (barge, stop) and farm_hover_look (4 kinds): one body layer each.
  - loader_look: body plus part:clamp#F and #R, with their pivots.
  - cargo_arm_look: body = housing, part:runway, part:stage#k, part:trolley#0/1, part:spreader, part:jaws#p/n, part:cable#0-3, placed at rest.
  - container_look: body.
  - EmpireKit.crate_mesh: its own cached cage mesh.
  - equipment_look: a layer per piece, objects carrying their bone.
  - weapon_look: the grip as body, each moving piece (gun.slide, gun.mag...) its own layer.
  - loot_look: sack plus part:clasp. The sack keeps its recorded normals, because its mouth folds back on itself.
  - waystone: the plinth as body, plus part:<id> for each part (a recorder per part when cages: 4x faster than its old single mesher).
  - Each of these looks declares `const LAYERS`.
- CustomAssets.make accepts a build that returns only {"model": ECM} (design §3.2), meshed by `model_surfaces()`: static layers merged, part layers placed. "model" is passed through.
- Station props: hover_loader.look_of keys its cache by the switch. cosmos_loot's shared pouch is rebuilt when the switch turns. The rest (box_carriers, cargo_arm.gd, hangar_loader, warehouse) draw through the looks above, unchanged.
- Shared edits (logged in external/reports/ecurve_quads/contracts_changes.md):
  - ship_ec Rec.ec_group: opt-in chunking via meta "ec_chunk" (ships unchanged).
  - material_ids.json: appended gear.* and loot.* (194-212).
  - EmpireKit.crate_mesh keyed by the switch.
- The glow and plume meshes (additive light cones) are effects, so they stay as they were (D0).

Numbers (headless, warm, median of 5, the machine shared with other agents' tests), old vs cages:
| asset | old | cages |
|---|---|---|
| barge | 11 ms | 65 ms |
| stop | 0.9 ms | 10 ms |
| tiller | 10 ms | 52 ms |
| harvester | 14 ms | 74 ms |
| loader | 4.5 ms | 32 ms |
| cargo arm | 5 ms | 52 ms |
| container | 4 ms | 33 ms |
| crested helmet | 8 ms | 54 ms |
| plated vambraces | 12 ms | 102 ms |
| aegis field | 5 ms | 62 ms |
| rifle | 1.7 ms | 39 ms |
| labrys | 2.3 ms | 52 ms |
| loot | 0.4 ms | 15 ms |
| waystone | 1.1 ms | 12 ms |
| crate | 0.3 ms | 2.6 ms |

Most of the cost is ec_mesher at about 10 µs a vertex; chunking halved it. The cargo arm, a loader's first look, EquipRig's look_of fallback and the crate are built on the main thread, so before switching on, these need ec_cache (disk/bake) or a worker.

Sheets: external/reports/ecurve_quads/props/<asset>_<front|rear>.png, 20 assets x 2 views, old | cages | cages + wire (tools/ec_props_sheet.gd).

Tests: tests/test_ec_props.gd (11). The old tests pass with the switch off: cargo_arm, equipment, loader, holds, freighter_holds, warehouse, city_ports, canal_ground, town_farms, town_spaceport, vessel_crew, ec_ships. test_recipes has 2 failures from the Recipes format-2 rewrite (meta morpheas_xf), not from this track.

Files: scripts/world/models/props_ec.gd (new), looks/hover_barge_look.gd, farm_hover_look.gd, loader_look.gd, cargo_arm_look.gd, container_look.gd, equipment_look.gd, weapon_look.gd, loot_look.gd, assets/waystone.gd, assets/custom_assets.gd, models/empire_kit.gd (crate_mesh), models/ship_ec.gd (ec_group), station/hover_loader.gd (look_of), life/cosmos_loot.gd (mesh), data/ecurve/material_ids.json, tests/test_ec_props.gd (new), tools/ec_props_sheet.gd (new), tools/ec_props_bench.gd (new).

## 2026-12-10 (follow-up) - The props' light shapes as ECurve quads; the cages the game made in a frame now made on workers

Asked: (1) design §13 says every mesh is an ECurve object, so the hover barges', farm vehicles' and loader's glow cones, plumes and ripple rings, and the barge stop's halo, become quads too. Their additive materials and vertex-colour light stay the same; particle systems are not touched. (2) Switching the cages on must cause no hitch, so the props built on the main thread now come from workers. The switch stays off.

Done:
- props_ec.gd:
  - The effect builders: `fx()` (a level-0 recorder) and `fx_cone`, `fx_ring` and `fx_disc` (the halo's discs: each slice a triangle as 3 quads).
  - The effect outputs: `fx_arrays` (the old SurfaceTool's channels: vertex and colour, unindexed) and `fx_mesh`. Every effect face uses material "fx.glow" (id 236).
  - The effect layer: in each look's model, an effect is a still layer "glow"; LAYERS gained it (barge, farm, loader). `model()` now treats any layer id without "part:" as still.
- Off the main thread:
  - `props_ec.soon(key, fn)` makes a build on a worker (Jobs) and returns null until it's done.
  - `props_ec.old(fn)` builds the old way, with the switch off on the calling thread only. It is what's drawn meanwhile: the same shape and numbers.
  - Converted to this pattern:
    - hover_loader.look_of: the loader's nodes swap to the cage meshes once made (`_ec_swap`).
    - cargo_arm._parts: the parts are made again once the cage is ready.
    - ContainerLook.mesh_of and EmpireKit.crate_mesh: later calls get the cage.
    - EquipRig.look_of: an old look worn meanwhile is not kept, so the next dress gets the cage.
  - `props_ec.warm()` starts all of these at the title (CosmosWarm._walker) and on `set_ec(true)`. With the switch off it does nothing.
- The barge and farm-vehicle mesh caches (barge_meshes, farm_site.vmesh), already built on workers, are now keyed by the switch, with the seeds unchanged.
- Speed: a level-0 recorder with its own normals (effects, the loot pouch) skips the mesher and is drawn straight from its corners, as D6's creature_ec does.

Tests: test_ec_props has 13 tests, all passing. Added test_glow_cages (each effect a valid "glow" layer in fx.glow, as bright as before) and test_main_thread_builds_on_workers (old first, the cage once made, for the loader, a container, a crate and an equipment look); test_loot now also checks winding. The old tests of the touched files pass with the switch off: test_equipment, test_cargo_arm, test_loader, test_town_farms, test_canal_ground and test_vessel_crew. Headless only; no sheets this round (the GPU was not to be used).

Files: scripts/world/models/props_ec.gd, looks/hover_barge_look.gd, farm_hover_look.gd, loader_look.gd, container_look.gd, cargo_arm_look.gd ("uncached" param), models/empire_kit.gd, models/equip_rig.gd (warm_cages, look_of), station/hover_loader.gd, station/cargo_arm.gd, sea/barge_meshes.gd, life/farm_site.gd, models/cosmos_warm.gd (one line), data/ecurve/material_ids.json (fx.glow 236), tests/test_ec_props.gd.
