## 2026-12-10 - Creatures and monsters as ECurve quad cages (track D6) - beside the old, switched off

Asked: port the animals (CreatureLook's kit, the rigged fox / mammoth, dragonfly, aeromanta), the space monsters, and the
sea and sky creatures (sky whale, Arachne + web + cocoon, fish, kraken, glow-worms) to ECurve quad cages: smooth bodies,
weights per point, every contract kept (joints, bones, parts, animations, collision), layers a part, all neutral; off by
default.

Done:
- scripts/world/life/creature_ec.gd (new, no class_name): the switch (`USE_EC := false` over the Engine meta
  "creature_ec"; `set_on()` drops every kit's cached meshes - live). The converter `to_cages`: the makers note their lofts
  and tubes as grids (`note_grid`); each grid becomes one quad object - columns and rows thinned where a Catmull-Rom
  through the kept ones stays within 3.5% of the radius, then drawn smooth at level 1; a grid that can't thin enough is
  kept as it is at level 0 (exactly the old shape). Poles and fan ends become quad caps; hand-made parts (fins, plates,
  teeth) are paired into quads (convex, flat), leftovers split in three. Every face wound outward (a band by its dense
  normals' vote, caps by the band, loose pieces by area vote). Back to arrays: positions from the mesher, every other
  channel (colours, UVs, sway data, bones and weights) read off the old mesh under each vertex, so shaders, rigs and
  animations run unchanged; parts come back under the same names.
- Hooks (only when on): creature_mesh / creature_look (a body's meta "ec_model"), cosmos_fox, cosmos_mammoth,
  cosmos_dragonfly, cosmos_aeromanta (build_parts' "ecm"), cosmos_monster (Body.ec_cages / ec_model, by_part),
  sky_whale_look, arachne_look, fish_look, kraken_look (build's "ecm"), glowworm_look (lathed cages for the worm, thread
  and bead). Inner classes reach creature_ec by preload (a class-name const broke hot reload).
- data/ecurve/material_ids.json 224-235 (creature.*, monster.skin); ec_materials `_creature()` (monster.skin "sway").
- tests/test_ec_creatures.gd (7 tests): valid neutral quad cages, layers, same parts and joints, weights summing to 1.
  The old tests pass with the switch off (fox, mammoth, dragonfly, aeromanta, monster_looks, kraken, fishing,
  animal_models, lod_kit).
- tools/ec_creature_sheet.gd (a node, run in the bot window): old | EC | EC + cage wire, every species and monster.

Numbers (old -> EC, cold, one thread + workers): all 60 species, 9 monsters, fish, sky whale, Arachne, kraken -
1.3 s -> 23.9 s built (median 18x; hydra 49 -> 933 ms, a goat 6 -> 246 ms); triangles 528k -> 678k (+28%); bounds within
3% everywhere; area facing against its normals under 0.4% on every monster.
