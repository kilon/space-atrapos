## 2026-12-10 - Effect meshes as ECurve quad cages (track D8) - beside the old, switched off

Asked: the design's §13 says "everything that is to become a mesh is an ECurve object". The effects' meshes (glows, ribbons, star and sun bodies, spell shapes, lightning, impostor cards...) were to become quad cages, built beside the old code and switched off. Particle systems stay particles. Shaders, blending and the vertex data the shaders read stay as they were.

Done:
- scripts/world/fx/fx_ec.gd (new, no class_name) holds the switch: `USE_EC := false`, with the Engine meta "fx_ec" over it.
  - `on()`; `set_on(b)`, which also drops the shared meshes, so it works live.
  - `shared(key, fn)`, under a lock; `cached_mesh(key, fn)` keeps big meshes in memory and in ec_cache on disk.
  - `Rec`: one ECurve object with explicit quads and UVs in `fuv`. Each face corner also carries side channels (normal, UV2, colour) for what an ECO has no key for. `arrays(channels)` gives exactly the channels asked for. Level-0 objects skip the mesher (each face its 4 corners, split as the mesher splits them); higher levels go through ec_mesher.
  - Builders: `card` / `own_card` (QuadMesh's layout); `strips` (crossed streaks); `cone_rec` (the tip is a tiny ring closed by a grid cap); `sphere_rec` (a cube-sphere with arc edges; `half` gives the upper half); `grid`; `close_ring`; `eye_ribbon` (camera-facing ribbons, connected strips); `ribbon_rails` (shader-expanded ribbons: the cage's sides sit 2e-5 apart so no edge has zero length).
  - Also `model` / `model_of` / `check` (layers "body" + "part:*", every object neutral) and `objects_of` (meta "ec_objects" on each mesh).
  - Material: `fx.glow` (236) everywhere.
- Ported, each behind `FX.on()`:
  - spell_look: arc and beam ribbons (the same draws from the rng), orb cards, and the Aegis dome (a half cube-sphere, 64 round, L3, cached).
  - gas_lightning_look: every channel is one cage. The arrays keep NORMAL as the segment direction, plus UV and UV2. "model" is added to the build.
  - star_look: the body is a shared unit cube-sphere (about `body_segments` round), sized by the node; the shader reads only directions. The glows are a shared unit card sized by the node.
  - solar_storm_look: the stream streak, the glint card and the static card.
  - twister_look: the funnel's 3 shells are tube cages, with UV2.x as the shell; the debris draw-pass is a card.
  - weather_look: the rain streaks (1, 2 or 3 strips), the flake / splash / ash cards, and the bolt ribbons.
  - flora_lods: the impostor's 2 cards (D5's file, a small edit).
  - ship_thrusters: the puff cone. cosmos_npc_ship: the plume cone. hyper_tunnel: the tube, whose far point is a capped ring.
  - Each look's root gets meta "ec_model" when on.
- Left as they are:
  - Particle systems.
  - The solar storm's sky shell (a sky, which is terrain).
  - sun_map_look (a 2D canvas shader; no mesh).
  - impostor_look (bakes images; its cards are in flora_lods, now ported).
  - Primitive glow/flash QuadMeshes elsewhere, not yet ported: fx.gd (CPU particle cards + the debris shard), cosmos_bolt, hyperdrive flash, spell_caster beam glows, cosmos_npc_ship `_glow_quad`, cosmos_walker puff + shield, cosmos_arachne glow/acid, cosmos_mining / cosmos_deposits beams, cosmos_underwater screen quads.

Numbers (headless, the user gaming on the machine):
| piece | time |
|---|---|
| spell arc remade | 0.5 ms |
| crawler bolt | 7.9 ms (on a worker) |
| star body sphere, first time | 21 ms (54 faces at L3; then the disk cache) |
| twister funnel, shared, first time | 58 ms on the main thread: should go to a worker or CosmosWarm before switching on |

Tests:
- tests/test_ec_effects.gd: 10 pass. They check that each cage is valid quads and neutral, that the channels are identical to the old mesh (tangents aside) and the bounds agree, that the particles stay particles, that the old meshes come back with the switch off, and the timings.
- The old tests pass with the switch off: test_gas_giants 10, test_trees 16, test_weather_storms 8, test_ships 16, test_morpheas 65.
- No sheets this round (headless only: the GPU was busy). Before/after sheets are owed before approval.

Files:
- New: scripts/world/fx/fx_ec.gd, tests/test_ec_effects.gd.
- Changed: scripts/world/looks/spell_look.gd, gas_lightning_look.gd, star_look.gd, solar_storm_look.gd, twister_look.gd, weather_look.gd; scripts/world/life/flora_lods.gd; scripts/world/models/ship_thrusters.gd; scripts/world/space/cosmos_npc_ship.gd, hyper_tunnel.gd.
