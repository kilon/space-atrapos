## 2026-12-11 - S7: every effect mesh is a quad cage, by default (track S7 of "every asset as generator spline cages")
Asked: switch the D8 effect cages on, delete the switch "fx_ec" and the old mesh paths, fewest points (rings of 8 on arcs
with Catmull-Rom AUTO smooth edges; cards and strips flat quads at level 0), port the leftover primitive quads, fix the
twister funnel's main-thread cost; particles stay particles.
Done:
- fx_ec.gd: USE_EC / META / `on()` / `set_on()` / `tag()` deleted (always cages). New `Rec.smooth(only)` (AUTO smooth edges
  on every edge, or on the given rings' loops), `tube_rec` / `tube` (a cylinder or cone along Y: ring of 8 at each end,
  capped), `ball(radius, res, level)` (a cube-sphere cage, scaled mesh, shared). `cone_rec` now a ring of 8 on arcs at level 1
  (was 10 / 12 points straight, no smoothing).
- Old paths deleted: spell_look (old _ribbon, SphereMesh dome, QuadMesh glows), gas_lightning_look (the plain arrays
  accumulator; `_ribbon` writes into the Rec), star_look (SphereMesh / QuadMesh), solar_storm_look, twister_look (old
  grid funnel + `_mesh`), weather_look (old streaks, bolt SurfaceTool), ship_thrusters / cosmos_npc_ship cones (+ `_cone`
  statics), hyper_tunnel, flora_lods impostor (old `CosmosFlora.M` card path, `_imp_mesh`).
- Fewest points: twister funnel 3 shells of 8-point rings at level 2 (32 round): 240 points (was a 40 x 56 grid = ~4,700);
  thruster / plume cone 8 + 8 + cap (was 10 / 12 points); hyperspace tube 3 rings of 8 (24 points + cap, was 48 x 26 =
  1,250), meshed at level 2 (32 round).
- Ported leftovers (plain meshes made by code -> cages): fx.gd streak / quad / spark-length cards (FXC.card), cosmos_bolt
  and hyperdrive flash cards, spell_caster beam glows, NPC `_glow_quad`, the walker's heat-haze card, puff card and
  shield bubble (cube-sphere cage, 26 points, level 2), the walker's foot flame + vent (tube cages), cosmos_ship's engine
  glow cards + plume (tube cage), cosmos_arachne's glow + acid cards, mining and deposit beams (tube cages of 8) and
  flares (cube-sphere cages 26 points, level 1). Warm-up QuadMeshes in CosmosWarm (shader warm only) left.
- Twister funnel: in the game it is made on a worker (CosmosStorms `_twister_made`, and CosmosWarm runs `_storms` on a
  worker: ON_WORKER); the shared default funnel is built once (FX.shared). Level-2 build about 85 ms on a worker (5,400
  vertices; the first mesher use in a process also builds its tables, ~3 s once).
- Tests: tests/test_ec_effects.gd rewritten without the switch (channels, bounds, valid neutral cages, point counts,
  cones / tube / ball / shield). test_ec_effects 10/10, test_fx 7/7, test_spells 10/10, test_weather_storms 8/8.
Files: scripts/world/fx/{fx_ec,fx}.gd, scripts/world/looks/{spell,gas_lightning,star,solar_storm,twister,weather}_look.gd,
scripts/world/models/ship_thrusters.gd, scripts/world/space/{hyper_tunnel,cosmos_npc_ship,cosmos_bolt,hyperdrive,
cosmos_arachne,cosmos_mining,cosmos_deposits}.gd, scripts/world/player/{cosmos_walker,cosmos_ship,spell_caster}.gd,
scripts/world/life/flora_lods.gd (the impostor functions only), tests/test_ec_effects.gd.
