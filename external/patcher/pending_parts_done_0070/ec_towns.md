## 2026-12-10 - Towns and their buildings as ECurve quad cages (track D3) - beside the old, switched off

Asked: port the towns (CosmosTown.Builder and every town_*.gd drawn through it, house_rooms, farm_building) and the
looks built in the town's kit (warehouse, farm warehouse, farmland's farmhouse and market, harbour, road, temple
statue) to quad-only ECurve cages - a layer per building, every object neutral, no booleans - beside the old code and
switched off, every contract kept, with before/after sheets, timings and tests.

Done:
- scripts/world/life/town_ec.gd (new, no class_name): `Rec`, a drop-in CosmosTown.Builder that keeps each face's part
  (Builder.split's runs - the same dice, faces, solids, doors); `cages(arrays, runs)` reads any builder's faces
  (CosmosTown.Builder's quad stream, the harbour's _B, BuildKit's pieces merged in) as ECurve objects: two triangles in a
  row sharing a side one quad, a lone triangle three quads, a flat closed fan (a lathe's top, a disc's face) one grid of
  quads (ship_ec.cap_quads); points welded per object (0.1 mm), non-manifold faces given points of their own; the
  old shading kept by the crease rule (an edge sharp where its faces' recorded normals differ), `split_material: false`;
  the slot in COLOR.r -> the face's material "building.<slot>", the whole old colour -> `fa`; corner-varying colours
  (pictures' coordinates, flames' height) -> `fuv` with tag "fuv_colour". Layers: a building each
  ("part:houses#12", "part:houses#palace", "part:shrine", "part:storehouse", "part:storehouse#logistics",
  "part:offices#n", "part:gardens#n", "part:plazas#n", "part:parks#n", "part:canals#n"), part:streets, part:places,
  part:props (the lamps) - declared in town_ec.LAYERS; a building's pieces (rooms, crown, jars, columns) objects in its
  layer. Meshed by ec_mesher (a worker an object) into the builder's own layout (4 vertices / 6 indices a face), so the
  blocks (CHUNK), LodKit / LodMorph and building.gdshader are as before; or (Engine meta "town_ec_shader" = "ec") with
  CUSTOM0 / UV / UV2 for the ECurve shader in the town's palette (ec_materials.palette_mat(empire, "town"/"town_glass")).
- CosmosTown: `USE_EC := false` + Engine meta "town_ec" (`use_ec()`), `ec_shader()`, `new_builder(ec)`; `_make` files
  each building under its part (begin / begin_as / use - no-ops for the plain builder) and returns "ecm" / "ec_stats";
  `_add_block` gives an "ec" block its palette materials. No new member variables (live reload).
- The looks: farmland_look / farm_warehouse_look `_arrays_of`, temple_statue_look, harbour_look (the harbour and its
  crane) go through `town_ec.look_arrays` when on; warehouse_look's three meshers are ship_ec's Rec when on (cache keyed
  by the switch). house_rooms and farm_building need nothing (they draw into / read the same builder arrays).
- ECurve shader: town lamps by night - ec_materials FLAGS + "night", "day_fold", "lamp"; `instance uniform lamp_lit`
  in ec_layers.gdshaderinc; building.lamp_flame glows by night and sinks into its bowl by day, building.lit_window
  folds away by day (track M's gap).
- tools/town_sheet.gd (new): old | cages | cages + wire (| ECurve shader) for each empire's city - overview and each
  kind of building, by day and by night; sheets in external/reports/ecurve_quads/towns/.
- tests/test_ec_towns.gd (6): every empire's town valid neutral quad cages in declared layers, all contracts equal to
  the old build (solids, doors, spots, homes, lamps, streets, haunts, canals, ways, plan, grid, blocks); a city's
  layers per building, same surface area (within 0.2%), triangles < +20%; lamps' corner colours kept; the shader
  switch; the looks.

Numbers (headless, this machine with other agents running): village old 170-220 ms, cages 730-860 ms (record 140 ms,
mesh 300-370 ms wall / 2.0-2.4 s CPU on the pool); city old 1.2 s, cages 4.6 s (record 0.5 s, mesh 2.0 s wall /
12.7 s CPU, gather 0.9 s) - all on the town's worker (Jobs) and the pool; the main thread's part unchanged (a block a
frame). Village: 28.2k quads -> 31.7k faces in 384 objects / 20 layers, 63.4k triangles (+12.5%); city: 148k quads ->
~170k faces in ~1.8k objects / 61 layers, ~+12% triangles after grid caps.

Dungeons (track D2's handover): dungeon_look.gd's halls and torches through `town_ec.builder_mesh` when on - every
contract (solids, grid, spots, rooms, start/exit, chest, lights, rocks, chests, throne) equal, the caves' rebuild-in-place
unchanged (make() runs again; only the meshes differ); test_dungeons_from_cages; tools/town_sheet.gd --dungeon.

Not ported (terrain-like, left as they are): farmland's fields (Faces - ground-following strips with per-vertex UVs and
tangents) and road_look's road pieces (planet-hugging strips, per-vertex paving colour).

Files: scripts/world/life/town_ec.gd (new), cosmos_town.gd; scripts/world/looks/farmland_look.gd,
farm_warehouse_look.gd, temple_statue_look.gd, harbour_look.gd, warehouse_look.gd, dungeon_look.gd; scripts/world/ecurve/ec_materials.gd;
shaders/world/ecurve/ec_layers.gdshaderinc, ec_body.gdshaderinc; tools/town_sheet.gd (new); tests/test_ec_towns.gd (new).
