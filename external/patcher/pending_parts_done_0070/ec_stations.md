## 2026-12-10 - Stations, ports and the ships' insides as ECurve quad cages (track D2) - beside the old, switched off

Asked: port every empire's stations (CosmosStation, the Minoan palace), the station ports (HangarLook / CosmosHangar),
your ship's insides (ShipInteriorLook, your hull's terminals, CosmosShipInterior), the traders' insides
(TraderInteriorLook, CosmosNpcInterior's rooms), the spaceports, the landing fields, the dungeons and the gates to
quad-only ECurve cages - layers body / part:<module>#n / a room a layer, every object neutral, no booleans, doorways in
the cage - beside the old code, switched off until the user approves, every contract the game reads kept.

Done:
- scripts/world/models/station_ec.gd (new, no class_name): the switch (`USE_EC := false` + the Engine meta
  "station_ec", `set_on(v)` - live, the next builds), `mesher(part)` (the old EmpireKit.Mesher when off; a recorder of
  quads when on - `StRec`, ship_ec.gd's Rec unchanged underneath), `part(m, id)` (the layer what's drawn next goes to),
  `model(name, recs)` (the recorders' objects as one ECM: "body", "part:<id>", "glass"; ids unique; all neutral),
  `LAYERS` / `layer_allowed`, `count`, `stats`, and the small shared meshes made once a size on the main thread
  (`box_mesh`, `cyl_mesh`, `quad_mesh`, `cached(key, make)`). StRec: a part's loose object closed past ~1200 faces (the
  objects meshed a worker each), and a concave slab (the palace's horns) drawn as its triangulation's triangles paired
  into convex quads - not each triangle as 3 quads.
- CosmosStation: the bake records the parts by their tag (hub -> "body", "ring", "spokes#0", "platforms#1",
  "pads#3", "port#1", "lamps#1_2"...; a palace by its look's sections - "palace#front", "palace#roof"...), the node's
  meta "ec_model" once it's in, "bake_us" its worker time; the pads' decks, markings, rims, the shutters' slats
  (`_box`), `_cyl`, the turrets (`gun_meshes`) and the ports' windows as cages when on. The pads' solids read the deck
  mesh's bounds (`get_aabb`) instead of BoxMesh.size - the same numbers for both.
- Palace look: `plan` records its sections (meta "sections"); `column_mesh`, `lamp_mesh`, `stairs_mesh` and `build`
  ("ecm") through the switch.
- HangarLook (the ports): the hall "part:rooms#hall", the walls "body", each room "part:rooms#<kind><i>" (named by the
  room), the terminals "part:terminals" - the Port's meta "ec_model"; CosmosHangar's window panes cages.
- ShipInteriorLook: `dress(lay, ec)` - the shell "body", the bridge, quarters, lounge, hold, engine room and the
  boarding bay each a "part:rooms#..." layer (build's "ecm"); the lift's platform and gate, the door, the plank and the
  inner door's leaves cages (kept a size). Morpheas's split build (pieces cut by triangle) stays on the old Mesher. The
  hold's containers: drawn by this file's own primitives when recording (container_look.gd's triangles aren't copied
  into a cage - D4's container port will give its own).
- TraderInteriorLook: the shell "body", each room's furniture "part:rooms#<room><deck>_<n>" (the mesh's meta
  "ec_model"); the cockpit's furniture and the leaves too. CosmosNpcInterior and the cabin doors get them through it.
- Your hull's terminals, the holds' container stand-in (CosmosShipInterior), spaceport_look.gd (terminal, tower,
  masts#n, markings; lamps and glass recorded too; "ecm"), landing_field_look.gd (each pad, beacon, the tower a layer;
  `_Lamps` records its quads as cages too - `LandingFieldLook.lamps()`; "ecm"), the dungeons' gateways and the
  Labyrinth's gate (cw_caves.gd - CosmosStation._box / _cyl).
- Not ported here: dungeon_look.gd draws through CosmosTown.Builder (track D3's - it gets cages when D3's Builder
  recorder lands); the jump gates are gone from the game (only their unused member left); the star map's hologram
  (an effect: SphereMesh / TorusMesh).
- tools/station_sheet.gd (new): old | cages | cages + wire, every station, port, interior, spaceport, field.
- tests/test_ec_stations.gd (new, 6 tests): valid neutral quad cages in declared layers; parts, pads, solids, joints,
  platforms, push_out identical for every empire; ports' rooms / walks / blocks / seats / glass / lamps identical and a
  layer a room; your insides' layout identical, a layer a room, split build untouched; traders' layouts identical;
  spaceport / field solids, doors, posts identical; the small meshes cages (a box's bounds its size), off = BoxMesh.

Numbers (headless, this machine, worker unless said): station bakes old 25-76 ms -> cages 131-373 ms (palace 126-164 ->
~1090 ms after the StRec changes, from 2318); the drawn triangles +0..+5% (ionia +41%: its roundels at level 3, palace
+40%); cages 3.5k-9k quads a station (palace 26k). Ports 239 -> 1400 ms, your insides 64 -> 362 ms, a trader's big
insides 155 -> 724 ms, spaceport 9 -> 86 ms, field 3 -> 16 ms. Main thread: a station's setup 12-24 ms either way once the
shared boxes exist (the first EC station in a run +65 ms: the ECurve scripts' first use - a CosmosWarm entry for track M);
the lift / door / leaf meshes 0.4-25 ms each as cages the first time a size, then 0 (kept).

Files: scripts/world/models/station_ec.gd (new), scripts/world/space/cosmos_station.gd,
scripts/world/looks/minoan_palace_station_look.gd, hangar_look.gd, ship_interior_look.gd, trader_interior_look.gd,
spaceport_look.gd, landing_field_look.gd, scripts/world/station/cosmos_hangar.gd,
scripts/world/player/your_hull_interior.gd, cosmos_ship_interior.gd, scripts/world/space/cosmos/cw_caves.gd,
tools/station_sheet.gd (new), tests/test_ec_stations.gd (new). Sheets: external/reports/ecurve_quads/stations/.
