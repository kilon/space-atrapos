## 2026-12-10 - ECurves quads only, core track C2: the mesher, booleans, cache, LOD, the game's build entry

Asked: the shared mesher every ECurve asset is drawn by, in the game and in Morpheas (design.md §2, §3.2, §6, §7 C2).

Done:
- **ec_mesher.gd** (scripts/world/ecurve/, no class_name): each quad face a Coons patch over its four edge curves,
  a 2^level grid. Edge samples come from ec_curve by arc length and are reused bit-for-bit by both faces, so the mesh
  is watertight at every level. Analytic normals (dS/du x dS/dv), averaged across smooth edges and round points
  without the corner flag; split at sharp edges, seams and where the material changes. UV in metres along the face (or
  `fuv`), UV2 the face's 0..1, COLOR = `fa`, CUSTOM0 = (material number, level, face, 0); bones rigid (`bone`) or
  blended bilinearly (`wb`/`ww`, top 4). Grid quads split along the shorter diagonal. Level LODs: every 2^k-th row and
  column over the same vertices, keyed by the measured error. Mirror through ec_object. Opaque / glass surfaces.
  `smooth: true`: bicubically blended Coons with cross slopes averaged across smooth edges and Gregory twists - tangent
  continuous (a ball of arcs: the crease across its edges goes from >5 deg to under 1 deg).
- **ec_bool.gd**: a layer's neutral / positive / negative objects; one CSG pass a cluster (MeshBool.run_many, new);
  vertex data carried back from the operands (exact vertices first, else the nearest triangle facing the same way);
  material numbers ride through as stand-in materials. Open operands and skinned layers refused.
- **ec_cache.gd**: memory LRU, then res://art/ecurves (the bake), then user://cache/ecurves, else built; pause/resume
  for hot reloads.
- **ec_build.gd**: look -> recipe -> layers meshed and cached on a worker -> nodes a piece a frame.
- **tools/bake_ecurves.gd**: bakes every look declaring `const EC_BAKE` (none yet - the ports add them); `--test` bakes
  a test model. art/ecurves/ git-ignored.
- **mesh_bool.gd**: `run_many` beside `run` (run unchanged).

Numbers (design.md §6, measured): 6-6.5 us a vertex on one thread + ~0.2 ms an object; a ship-sized cage set (2358
faces -> 21.3k vertices / 21.3k triangles) 127-140 ms on one thread, 66-135 ms on the pool; smooth ~3.5x; the cache
file 340 KB, written in 6 ms, read in 2 ms; a boolean layer of 12.3k triangles 210-370 ms (CSG 100-155, carrying the
data back 63-107 - down from 185 with flat arrays).

Tests: tests/test_ec_mesher.gd (12: watertight L0-4, grid counts, border rows = edge samples exactly, normals smooth /
sharp / corner / material split, faces out, vertex data, mirror welds, LODs valid and watertight, smooth tangent
continuity, cache hits by key, the bench, the build entry), tests/test_ec_bool.gd (5: union 12 m3, difference 4 m3,
materials kept, open refused, neutrals untouched, the cost).

Files: scripts/world/ecurve/ec_mesher.gd, ec_bool.gd, ec_cache.gd, ec_build.gd (new); scripts/editor/mesh/mesh_bool.gd;
tools/bake_ecurves.gd (new); tests/test_ec_mesher.gd, tests/test_ec_bool.gd (new); .gitignore (art/ecurves/).
