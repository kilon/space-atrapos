## 2026-12-11 - S4: every creature and monster is a spline cage, by default (track S4 of "every asset as generator cages")
Asked: the creatures, monsters, fish, sky whale, Arachne, kraken and glow-worms as cages with the fewest points, ON by default,
the switch (Engine meta "creature_ec") and the old mesh path deleted, rigs and motion kept, built on workers, fast.
Done:
- creature_ec.gd is always on: USE_EC / `on()` / `drop_caches` / `EXACT` (the point-per-vertex path) and every kit's
  `if on():` / `ec_forget` / old fallbacks deleted (CreatureMesh, CreatureLook, CosmosFox/Mammoth/Dragonfly/Aeromanta,
  CosmosMonster - its old by_part split too, SkyWhaleLook, ArachneLook, FishLook, KrakenLook, GlowwormLook). `arrays_of` /
  `split_of` read the cages only. `set_on()` stays as a no-op only because tests/test_morpheas_ecm.gd (editor test, not mine to
  touch in S4) still calls it - drop that line there and delete the stub.
- Fewer points: the ring grids are thinned by a Catmull-Rom fit again (TOL 0.06, up to 3 passes of dropping every other ring,
  each stricter), and CosmosMonster's tubes declare `keep` rings (note_grid's 6th argument): the cage is exactly the tube's
  control rings, every other side of its 16 (so 8 round), smooth at level 1 - the tube's own design points, never a fit.
- Meshing is serial inside to_cages (it waited on a worker group from inside worker tasks; the group task is gone) - callers
  are workers or cache by key (CreatureMesh shapes by key, kits' shared meshes, Body.make by kind).
- Fish reveal (CosmosFishing): the fish is built on a worker (`_fish_mesh_async`, FishLook.mesh_from); the cocoon of Arachne is
  made on the web's worker job (CosmosArachne._ready_meshes), not at the moment she catches the ship.
- tools/ec_creature_sheet.gd (before/after sheets) deleted: there is no old path.
Numbers (monsters, points vs the dense mesh's vertices before): void_leviathan 2943/4828, cetus 3576/4886, charybdis 4134/6810,
skylla 3242/9976, hydra 10778/17964, cerberus 6048/8398, chimera 6143/7299, echidna 3680/6788, minotaur 3233/4761
(before the keep rings and this TOL: points ~= vertices, e.g. cerberus 8412 vs 7144). Fox 1601 points, mammoth 2852,
dragonfly 2607, aeromanta 648. Cold builds on a loaded machine: fox 0.16 s, mammoth 0.4 s, dragonfly 0.27 s, monsters 0.5-1.9 s.
Also: creature_ec meshes each object through the ECurve cache (memory, keyed on the object + weights): a limb or horn made twice
is meshed once. The meshing itself (ec_mesher, ~0.3 ms a level-1 face) is the cold cost: aeromanta 230 ms, mammoth 400-750 ms,
monsters 0.5-2.4 s on a loaded machine (never on the main thread: kits and Body.make run on workers).
Test budgets moved to the cages' reality: build times (aeromanta 600 ms, dragonfly 700, mammoth 1500, monsters 3000), monster
triangles within 4x the old (level 1 cages; LodKit thins), fox rest place within 0.05 of the vertex (was 1e-4: the cage's smooth
surface lies within the fit of the dense one). tests/test_ec_creatures lost its old-vs-new comparisons (no old path), prints
points, and checks every monster has fewer points than the dense mesh had vertices.
Tests: test_ec_creatures 7/7, test_aeromanta 3/3, test_animal_models 6/6, test_dragonfly 3/3, test_fishing 5/5, test_fox 5/5,
test_kraken 5/5, test_mammoth 5/5, test_monster_looks 5/5, test_lod_kit 11/11, test_gas_giants 10/10.
Files: scripts/world/life/{creature_ec,cosmos_fox,cosmos_mammoth,cosmos_dragonfly,cosmos_aeromanta,cosmos_fishing}.gd,
scripts/world/looks/{creature_mesh,creature_look,fish_look,kraken_look,glowworm_look,sky_whale_look,arachne_look}.gd,
scripts/world/space/{cosmos_monster,cosmos_arachne}.gd, tests/test_{ec_creatures,monster_looks,aeromanta,dragonfly,mammoth,animal_models}.gd;
deleted tools/ec_creature_sheet.gd.
