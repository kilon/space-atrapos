## 2026-12-10 - Nature as ECurve quad cages (track D5; switched off - awaiting approval)

Asked: port the rocks, deposits, veins, ring ice and every plant to quad-only ECurve cages beside the old code, off by
default, triangle counts at or below the old.

Done:
- The switch: `scripts/world/models/nature_ec.gd` (`USE_EC := false`, Engine meta "nature_ec" - set live, the next
  build uses it). Helpers there: quad balls (rhombic dodecahedron / cube cut k x k, points on the surface, arc edges
  through the surface at level 1), tube cages, merged meshes with level LODs.
- Rocks (asteroids, the ring ice, the ground's boulders - CosmosRocks._rock_mesh; the 3 of a belt built on workers):
  a rhombic dodecahedron cut 2 x 2 (48 faces) at level 1 - 384 triangles (old 440), its LOD the cage; as close to the
  rock's surface as the old (mean gap 0.050-0.059 vs 0.049-0.055). A carved rock (_fine_arrays): 4 x 4 (192 faces),
  1536 triangles (old 2304).
- Deposits (DepositsLook): ore lump 48 faces / 384 tris (old 448); crystal cluster 105 faces / 354 tris (old 386) -
  prisms with a 3-quad tip.
- Veins' hologram (VeinsLook.holo_mesh): a tube cage a chain, 6 round at level 1 (12), skin + its wire; 2064 / 2400 /
  4128 tris vs 3440 / 4000 / 6880; 12-25 ms (old ~7 ms; on workers).
- Plants (CosmosFlora + FloraLods): flora_ec.gd's FRec records every face of the old makers as a quad cage, the same
  arrays FloraLods and the shaders read. Lone triangles gone: clumps are quad balls (a pentagonal trapezohedron for
  the 20-triangle icosphere, it cut 2 x 2 for the 80 - the same triangles), fans and frond halves paired, a blossom a
  hexagon of 2 quads, grass blades 2 quads (x0.75 of them, x0.68 with seed heads), seed heads / reed leaves / a daisy's
  eye quads, tube and spire ends a tiny ring. Every species within its old triangles (trees identical; broom 448->392,
  thistle 514->514, golden 138->138, reeds 280->260, asphodel 69->60); its LOD chain within 1%.
- Materials: nature.* / flora.* ids 213-223, builtins with the wind flag on leaves, cards, grass and blossoms.
- Tests: tests/test_ec_nature.gd (cages valid, neutral, layer body, budgets, wind flags, timings).
- Sheets: tools/nature_sheet.gd (old | EC | EC wire, one PNG a thing) -> external/reports/ecurve_quads/nature/.

Files: scripts/world/models/nature_ec.gd (new), scripts/world/life/flora_ec.gd (new), tools/nature_sheet.gd (new),
tests/test_ec_nature.gd (new), scripts/world/space/cosmos_rocks.gd, scripts/world/looks/ring_ice_look.gd,
scripts/world/looks/deposits_look.gd, scripts/world/space/cosmos_deposits.gd, scripts/world/looks/veins_look.gd,
scripts/world/life/cosmos_flora.gd, scripts/world/life/flora_lods.gd, scripts/world/ecurve/ec_mesher.gd,
scripts/world/ecurve/ec_materials.gd, data/ecurve/material_ids.json.
