# Pending changes (since patch 0045, 2026-12-05)

## 2026-12-05 - Clean characters and a more detailed automaton

Asked: "redo the automoton with more detail and i want clean texures with no darken areas or dirty areas", and every NPC with better graphics.

Every character the game merges (CosmosModels -> pbr_vc.gdshader) is now clean and new-looking: patch 0045's wear is gone - no darkened gaps, chipped edges, dirt lines, grime, dust or scratches - and each part shows exactly its own colour; lacquered plates with a clear coat, polished and brushed metal, rubber, cloth and bone each read as their own material (a fine relief fixed to the parts). The bake that drove the wear (ModelShade: a third of a second of a worker per model and 2-3x the vertices) is removed, with CUSTOM2 and LodKit's `pre` hook.

The automaton gets a detail layer built in Blender on its frame (kit.py: shell / bolt / bellows / vent / piston laid on the lofted parts): armour plates with bevelled edges and real panel gaps, bolts, ribbed knee gaiters, pistons at the joints, hoses, vents and grilles, glowing strips, more helmet plates. It is exported as a second skinned mesh "Detail" that the game merges into one surface, and grafted onto the user's own override model (ModelOverride._graft_layers - their override files untouched). All bone, part, material and clip names kept.

Numbers: export 35,654 -> 48,530 triangles; in game (override variant) 28,872 -> 41,748 triangles, 92,617 vertices, 1 surface, 49 clips; no bake on first load.

Files: shaders/pbr_vc.gdshader, scripts/world/models/{cosmos_models,lod_kit,stage3d,model_override}.gd, scripts/world/models/model_shade.gd removed, tests/test_model_shade.gd (now checks the shading is clean), external/blender/automaton/{kit,automaton,build}.py, art/player_3d/ (player.glb, model.json).
