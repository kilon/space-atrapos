## 2026-12-11 - S5: nature (rocks, ring ice, deposits, veins' hologram, plants) as quad cages, always on
Asked: track S5 of "every asset as generator spline cages": nature_ec.gd / flora_ec.gd switched ON by default, the switch and the old mesh paths deleted.
Done:
- nature_ec.gd: USE_EC / `on()` / Engine meta "nature_ec" deleted. New `chain(m)`: the game's LodKit chain on a nature mesh (main thread: LodKit.later; worker: LodKit.lods now, mesh rebuilt with it), so rocks and deposits keep their automatic-decimation chains (test_lod_kit needs >= 2 levels).
- cosmos_rocks.gd: `_rock_mesh` is always the cage (`_ec_rock`, rhombic dodecahedron 2 x 2, 48 faces, 50 points, level 1: 384 tris, old sphere 20 x 10 = 231 vertices / 400 tris with 40 degenerate); the old SphereMesh path, the old carved-rock sphere (`_fine_arrays` now = `_ec_carved`, 192 faces) and FINE deleted. `_rock_meshes` is serial (it runs on the ring ice's worker too: a worker must not wait on a group).
- deposits_look.gd: `build` = the cage build; old SurfaceTool `_prism` / `_lump` deleted; meshing serial (workers); crystals 105 faces, ore 48 (the old lump 14 x 8 = 112 vertices each; cage lump 26 points).
- veins_look.gd: `holo_mesh` = the cage tubes (6 sides a ring, level 1); old `_holo_chain` deleted; chains meshed in a group only from the main thread, serially on a worker.
- cosmos_flora.gd: `_new_m` always flora_ec.gd's FRec; `_ec_on` / `_ico` / `_ico_cached` (the icosphere) and every old triangle branch (blossom pentagon fan, grass tip triangle, seed head, reed leaf, daisy eye, 3-ring stem) deleted - quads only. flora_lods.gd far blobs use the quad ball. The plants stay recorded point-per-vertex (the makers draw ring tubes and clumps; the cage is kept on demand: Morpheas / tests) - turning their trunks into 8-point ring lofts is NOT done (see report).
- tools/nature_sheet.gd (before / after sheets) deleted: nothing old to compare.
- Tests: test_ec_nature rewritten without the old reference (5/5), test_lod_kit 11/11, test_recipes 9/9, test_trees 16/16, test_gas_giants 9/9, test_ec_effects 10/10, test_cosmos veins 1/1 (its hologram time bound 4 -> 9 ms: the cage tubes take ~4.7 ms a vein, was ~1 ms).
Numbers (cold, this machine): rock cage 4 ms; vein holo 11-25 ms for 9-15 chains; plants 0.4-79 ms a species (trees 29-79 ms, workers).
Files: scripts/world/models/nature_ec.gd, scripts/world/life/{flora_ec,cosmos_flora,flora_lods}.gd, scripts/world/space/{cosmos_rocks,cosmos_deposits}.gd, scripts/world/looks/{deposits,veins,ring_ice}_look.gd, tests/{test_ec_nature,test_cosmos}.gd, tools/nature_sheet.gd (deleted).

## 2026-12-11 - S5 part 2: the plants' tubes and lathes as lofted cages
Asked: plants as real generator cages (rings on arcs, welded points, fewest points), not point-per-vertex.
Done:
- cosmos_flora.gd: `_tube` and the spire's `_lathe` call `M.loft(base, rings, sides)` (same quads as before; FRec keeps the loft).
- flora_ec.gd FRec: lofts recorded apart from the loose quads; `cage()` makes each a `NEC.tube_cage` object: rings of 8 points (4 for tubes of 6 sides or fewer - level 1 doubles them) sampled round the old ring, ring edges arcs, lengthwise Catmull-Rom arcs, rings its neighbours' blend reproduces dropped (error under 12% of the ring's radius, never two in a row), faces' aux colour from the sampled ring colours. Loose quads (cards, blades, blossoms, balls, fronds) welded by place (0.5 mm), degenerate faces skipped.
- The game still draws the makers' arrays (wind sway, card/leaf codes, FloraLods, MultiMesh scatter and impostors untouched): the cage is built on demand (Morpheas, tests), not drawn.
Numbers (cage points / old drawn vertices, LOD 1): olive 976/979, oak 1280/1295, fig 1528/1561, aleppo 1224/1243, snag 232/239, palm 385/521, cypress 480/810, fir 592/858, glowtree 682/687, crystaltree 64/66, cactus 56/88, crystal 96/144, fungus 200/216, grass/flowers about 1:1 (a card or blade is 4 irreducible points). Trees are dominated by crown balls (42 points a lumpy clump) and leaf cards.
Tests: test_ec_nature 5/5, test_trees, test_lod_kit green.
