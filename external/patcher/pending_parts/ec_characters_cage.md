## Characters and gear always quad cages, the old mesh path and the switch deleted (S8)
2026-12-11. Asked: every character and its gear as ECurve quad cages, on by default, switch deleted, old mesh path
deleted, contract kept (bones, materials, nodes, tracks, weights), the bake's signature changed.
Done: char_ec.gd is the only build - `USE_EC` / `on()` / `set_on()` / Engine meta "char_ec" gone; build.gd lost
`mesh_node` (PolyMesh.surfaces drawing), `triangles`, every `ec.is_empty()` branch (it always returns `ecm` + info["ec"]);
characters.gd's `stale()` no longer watches a mode flip, the signature is `<16 hex>-ec<8 hex>` always (folders of
other signatures wiped, so the old plain mesh bakes are dropped; tools/test.py's `characters_baked` computes the same
name); tools/bake_characters.gd lost `--ec`; tools/char_sheet.gd (old | EC picture sheet) deleted - it needed the old path.
The conversion stays the after-the-fact one (triangles paired, parity paths, fans, weights carried per point, one object
a bone, cloth in a weighted object, game level 0 = the cage's own quads, LOD by the shared chains): the kit makers (kit.gd
box / loft / tube / ball / plate) are not yet recording cage shapes - their output goes through poly.gd bevel / solidify /
shrinkwrap / merge before it is a mesh, so a maker-level cage needs a Rec per maker and is left (see below).
Numbers (points of the cages vs the old drawn triangles): player 17956 pts / 32448 old tris, pirate 18456 / 33542,
kilon 18135 / 34552, minoan 10842 / 18498, guard 10560 / 18088, athenian 9410 / 15506, spartan 8648 / 14764, mycenaean
10136 / 16320, ionian 9549 / 16196, cycladic 9351 / 15644, skeleton 5490 / 9708, demon 3712 / 6608, minotaur 11363 / 19070;
gear: rifle 2576 / 4780, minotaur_labrys 714 / 1116, minoan_axe 388 / 500, minoan_bow 268 / 500, quiver 96 / 152, fishing
rod 700 / 1224, empire rifles 732 / 1400. Cage meshing 4-830 ms a character on a worker; a character's whole bake step
under a minute. Contract checks in tests/test_ec_characters.gd (rewritten: no old-vs-new comparison any more).
Tests: test_ec_characters 6/6, test_characters 5/5, test_equipment 5/5, test_model_shade 4/4.
Files: scripts/world/models/android/ec/char_ec.gd, build.gd, characters.gd, tools/bake_characters.gd, tools/test.py,
tools/char_sheet.gd (deleted), tests/test_ec_characters.gd, tests/test_characters.gd.
Left: kit makers recording cage shapes (rings of 8, 8-corner boxes, 2x2-pole balls, Catmull-Rom AUTO edges) - a redesign
of kit.gd / poly.gd; would cut points further and give editable cages in Morpheas.
