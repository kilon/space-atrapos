
## 2026-12-10 - Every look opens in Morpheas as exact ECurve objects (Edit mode works)

Asked (the user): "edit mode does not work at all" (the Minoan fighter opened as a locked Reference layer), then: "i want
every ecurve edge to correspond to the edges of the geometry i want close conversion that does not allow details
undefined by ecurves edges, faces or vertices".

Done:
- Tab on a look's reference mesh (any look not made of ECurve objects - ships, stations, characters, rocks...) now
  converts it, where it stands, into ECurve objects in a layer "Converted" (MorpheasECM.adopt; the reference hidden) and
  enters Edit mode on them. The conversion (morpheas_exact.gd, new, no class_name) is exact: every point of the mesh an
  ECurve point (welded at 0.1 mm), every side an edge, two triangles in a row sharing a side one quad (their shared side
  the diagonal - kept only when flat or it's the mesher's own split, the shorter diagonal), any other triangle three
  quads round its middle; level 0, so the mesh is the cage exactly as the look drew it. (Converting every look at build
  time was tried and dropped: it broke the previews' parts, clips and interiors - 30 of test_morpheas's tests.)
- town_ec.record: `exact` option (Morpheas): no fan re-gridded over its rim, no pair kept whose corners weld together
  or whose shared side the mesher wouldn't split on.
- creature_ec: EXACT - no ring grid thinned through a Catmull-Rom curve (TOL 3.5 %), no level-1 smoothing: every part by
  the triangles path at level 0 (only when its switch is on - the game is unchanged).
- The game's looks and switches untouched.

Numbers (test_morpheas_ecm.test_looks_open_as_exact_cages - each the same build converted): ship (small Minoan)
5484 mesh points -> 11049 cage points, 9479 quads; station 27954 -> 68212, 61365 quads; village 35098 -> 50166, 38736
quads; fox 1676 -> 2583, 2331 quads; the automaton 17017 -> 39764, 35967 quads; rock 202 -> 387, 345 quads; loader
2413 -> 3493, 2556 quads; twister 3848 -> 3848, 3744 quads. Every mesh point a cage point, every side a cage edge (or a
quad's diagonal, or halved at a split triangle's middle), level 0, area and bounds the same (within 0.011 %).

Files: scripts/editor/morpheas/morpheas_exact.gd (new), morpheas_build.gd, scripts/world/life/town_ec.gd,
creature_ec.gd, tests/test_morpheas_ecm.gd.

## 2026-12-10 - A converted part draws as its look drew it

Asked (the user, on the Minoan fighter's engine after Tab): "why some area of the geometry appear orange even though not
selected and some faces appear as invisible". The converted objects were drawn by the mesher in a stand-in material
(culling back faces where the ship's own shader draws both).
Done: each source surface becomes one object (town_ec.record `exact`: no separate "painted" object) carrying its
source (meta ec_source: the surface placed where it stands, its material, overlay, shadows). Unedited at level 0 it is
drawn as that very surface - its material (so its culling and glow), colours, UVs, custom channels, normals; once its
cage is edited, the mesher's shape is drawn in the source's material - never a stand-in. (morpheas_ecm.gd _as_source,
adopt; morpheas_exact.gd placed_full, keep_format.) Test: test_morpheas_ecm.test_converted_part_draws_as_its_source
(the ship's engine: the same material and shader, triangles, colours, UVs; edited - the source's material).

## 2026-12-10 - Tab makes a spline cage, not a copy of the mesh

Asked (the user): "i think you use too many edges ... every vertex appears to be sharp when it could have been smooth",
then "i am not intersted in turning the ecurve object to the mesh object, that defies its purpose, i just wanted enough
definition to represet the original procedural mesh".
Done (morpheas_exact.gd; overrides the exact copy above):
- Better quads first: the triangles paired by shared side (by welded point - a seam's twins one), each with the one
  across its longest side when that's mutual (a quad's two halves), then the rest with a neighbour; triangles with no
  area dropped - far fewer lone triangles split in three (town_ec.record takes the order and the weld ids).
- economise (the main conversion now): whole vertex loops dissolved across the quad grid (closed, or ending on the rim;
  one material either side; no crease) where every dropped point lies within 0.5 % of the object's size of the Bezier
  edge replacing its run - handles along the original run's tangent at each kept point (tangent-continuous); turns over
  25 degrees, material borders and creases stay corners. Quads only; the object meshes at level 2.
- Unedited, a converted part is still drawn as its source surface (materials, colours, culling, glow).
Numbers (points -> points, quads -> quads; worst fit; area / bounds): ship 7561 -> 6420, 5039 -> 3978 (from 13075 points
before the pairing), 108 mm on 29 m, 0.14 % / 0.65 %; village 37289 -> 33868, 26856 -> 23443; automaton 24891 -> 22996,
20823 -> 18983, 6 mm; fox 2008 -> 1979; loader 3589 -> 3517; station 70557 -> 70125 (boxes); rock and twister unchanged
(noise, ribbons). Every sampled original point within 1 % of the meshed surface. Test:
test_morpheas_ecm.test_looks_convert_to_spline_cages.

## 2026-12-10 - The engine's spline cage from its generator (Tab on the Minoan fighter's engine)
Asked (the user): "why i still see one ecurve vertex for every mesh vertex" - start with the selected object (the
fighter's Engines_(1)), and once it's good, the same workflow for the other assets.
Done: Tab on a part whose generator says how it made it now builds the cage from that, not from its triangles.
ShipKit.nacelle records what it's made of in lay["gen"][engines#N] (its two lathes' profiles, the petals' and fins'
boxes); the ship adapter passes it on as a surface's "gen", Morpheas puts it on the part (meta asset_gen), and
MorpheasECM.adopt makes it into one smooth ECurve object (new scripts/editor/morpheas/morpheas_gen_cage.gd):
- a lathe becomes a ring of 8 points at each section its profile needs (Douglas-Peucker, 1% of its radius). The ring
  edges are exact arcs, flagged sharp at the profile's creases, and the meridians are lines, so each band is a true
  cone. Each pole is a 2 x 2 quad grid on one centre point (a disc, or a cone to its apex);
- a box becomes 8 corners and 6 quads with sharp edges; level 2.
Drawn by the mesher in the source's material. Each face takes the COLOR of the source triangle nearest its middle
(about 40 ms), so the zones, lamps and glow keep their colours.
Numbers (the fighter's engine): the source has 3240 vertices and 1080 triangles. The cage before was 823 points
(mesh-based), or 667 after economising. Now: 308 points, 544 edges and 272 quads - the lathes 180, the 10 petals and
6 fins 128. At level 2 it is at most 11.3 mm from the source (mean 2.3 mm). The 11.3 mm is the 20-sided source's
facet sag against the true circle.
Files: scripts/world/models/ship_kit.gd (nacelle records gen), scripts/editor/morpheas/morpheas_adapters.gd (_ship:
sf "gen"), morpheas_view.gd (meta asset_gen), morpheas_ecm.gd (adopt: the gen path; _as_source: "sample"), new
morpheas_gen_cage.gd; tests/test_morpheas_ecm.gd test_engine_cage_from_its_generator.

## 2026-12-10 - A converted object keeps its selection outline
Asked: "engine is selected but there is no highlight of selection". The selection outline is a material overlay; a converted object put its source's overlay back on every remesh (wiping the outline), and a reference converted while selected took the outline as its own overlay. Both now go through the outline's saved overlay. File: morpheas_ecm.gd.

## 2026-12-10 - The original removed once converted
Asked: "remove the old version of the engine so we dont have such conflict". A converted part's original (reference) mesh is taken out of the scene, not hidden - a rebuild (e.g. on a mode change) brought it back visible over its converted twin; a rebuilt reference loses any mesh that already has a converted twin (MorpheasECM.hide_adopted / _drop_ref). File: morpheas_ecm.gd; test_morpheas updated.

## 2026-12-10 - The whole fighter made of spline cages (its old parts replaced)
Asked (the user): "in my current scene convert the entire asset spaceship to use the new ecurves conversion workflow"
and "delete its old parts and replace them with the new ones".
Done: new recorder scripts/world/models/ship_cage.gd. It extends ship_ec.gd's Rec, so every face keeps its zone's
material and colour; nothing is sampled or grey. Its primitives:
- cylinders: rings of 8 with exact arcs;
- lathes: the sections the profile needs, rings of 8 arcs, 2 x 2 pole grids;
- domes: two rings and a crown of arcs;
- blades (wings, fins, rims, horns): Douglas-Peucker on their sections;
- the fuselage: a grid of the stations and ring points it needs. It keeps 8 points round, plus where the paint or
  glass changes, plus where its Catmull-Rom curves stray more than 12 mm. The rows are within 12 mm, every edge is a
  curve through the points, the object is smooth, and the nose and transom rims are creased.
Every object is at level 2. ShipKit hooks: lathe, blade, dome, fuselage and band (fewer rows) defer to the recorder
when it has them. Design picks the recorder by Engine meta "ship_ec_rec". Its inner class no longer names ShipKit,
which fixes ship_kit.gd's hot reload.
scripts/editor/morpheas/morpheas_cage.gd: design(ctx) builds the shown ship with that recorder. replace(ed, ecm,
title) drops every reference mesh, older "Converted" objects and earlier runs, names each part as its reference was,
groups by kind under one top layer and renames layer ids that would clash with your own layers.
Numbers (Minoan fighter, design 1):

| Part | Mesh vertices | Cage points |
|---|---|---|
| hull | 5184 | 659 |
| engines | 6480 | 616 |
| plating | 5880 | 788 |
| cockpit | 1368 | 348 |
| horns | 960 | 224 |
| emblems | 1296 | 60 |
| fins | 360 | 24 |
| fittings | ~6100 | 1233 |

Glass, door, ramp, rams and legs (moving parts) come to 920 points. The whole ship: 27462 mesh vertices became about
4900 points (the old per-vertex EC cage had 6492). The worst two-way distance from the source is 24.6 mm (the horns);
the hull is 23.8 mm (mean 5 mm), the engines 11.4 mm (the 20-sided facets' sag), everything else 11.4 mm or less.
Files: ship_cage.gd (new), ship_kit.gd, morpheas_cage.gd (new), tests/test_morpheas_ecm.gd
test_ship_made_of_its_generator_cages.

## 2026-12-10 - The picked object shown in Layers

Asked: selecting an object should show it in the Layers tool - every folder holding it opened. Done: the selection sync
opens every layer, sub-layer and group above a picked object (not just its parent), scrolls the tree to the first one,
and a layer's fold (opened or closed by hand or by a pick) is kept over the tree's next fill (meta ec_folded), as the
reference groups' were. File: scripts/editor/morpheas/morpheas_layers.gd.

## 2026-12-10 - The ship cage's curves Smooth, not Freestyle

Asked: why a picked vertex on the converted hull shows handles. The cage recorder gave each curved edge Catmull-Rom
handles computed once and stored (Freestyle in the data - handles drawn on a picked vertex, kinks when a point moves).
Now MorpheasCage.smooth_auto makes every edge whose handles equal the loop's Catmull-Rom ones Smooth (AUTO: handles
follow the points), the shape unchanged; run on each object as the cage goes into the scene. The user's fighter: 1256
edges made Smooth (Hull 1028, Glass 228); 164 left Freestyle where the curve isn't the loop's (rim creases, ends).
File: scripts/editor/morpheas/morpheas_cage.gd.
(Follow-up: the live conversion of the user's fighter was first done outside the undo history, so the next undo/redo put
the old edges back; redone as an undo step "Smooth curves" - Hull 1018, Glass 228 edges Smooth.)

## 2026-12-10 - The old generated ship gone; Revert makes the spline cages again
Asked: "remove the old version from my current playtest keep the new one around only make sure the revert button reverts
back to the new one". The fighter's old generated meshes ("Empire ships (generated)", 42 meshes) were still in the scene
beside its 56 spline-cage objects; Revert rebuilt the old ones. Now: Morpheas.drop_old_parts takes the generated parts'
groups out; Revert on an asset made of spline cages (a top layer "asset") builds its cages again from its design
(MorpheasCage.design + replace, smooth edges AUTO) and drops the old parts - one undo step. File: scripts/editor/morpheas/
morpheas.gd (_cage_revert, drop_old_parts).

## 2026-12-10 - Ships open as spline cages; their properties back
Asked: "bring back to properties tool all the relevant procedural generation properties for the selected object";
"why my playtest still shows the engine with the old ecurve layout?". The cages were made once by hand and lost when the
fighter was opened again (the generated meshes came back), and a cage object read as "an object of your own" (no
properties). Now every build of an empire ship in Morpheas (opening it, a knob changed) is made of spline cages
(MorpheasCage) and the generated meshes dropped; picking a cage object shows its part's properties (its layer's part;
the body - the hull's). Files: morpheas.gd (_cage_after_build, _cage_top, _cage_part, _props_heal).
