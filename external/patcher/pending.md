# Pending changes (since patch 0035, 2026-12-01)

## 2026-12-01 - A saved character kept its ink; two ships' details are solids

- ECurves hides a character's ink shells by a surface override (ModelLooks.hide_ink); saving wrote that override instead
  of the ink's own material, and the game - knowing ink by its material - merged the shell into the body (twice the
  vertices). The hiding is taken off before a model is written and put back after (ModelLooks.strip / unstrip;
  me_files.write_to and the conversion's store). test_mesh_bind / test_mesh_bone_parts found it.
- Two ships (Athens big v1, Ionia small v1) had been opened in a playtest before the store fix: their plain "Details"
  meshes were made ECurve solids and stored over the models - denser (up to 5,532 triangles). Kept (correct, every part
  a solid); test_ecurve_ships' budget is 6,000 for designs whose details were made solids.
- Files: scripts/world/models/model_looks.gd, scripts/editor/mesh_editor/me_files.gd, tests/test_ecurve_ships.gd.

## 2026-12-01 - The web build: no instance uniforms for the stations' solids

The web build (Compatibility renderer) filled its instance-uniform buffer ("Too many instances using shader instance
variables": 16 of 4096 slots each, 256 in all) - a station is now hundreds of solids, each with the LOD morph's two
instance uniforms. On that renderer lod_morph.gdshaderinc has none (no morphing there - the engine's levels switch as
they are) and LodDriver doesn't bind. Checked in the Compatibility renderer on the desktop: none of the errors, the town
and the station drawn; the web build reached the game in a browser.
- Files: shaders/world/lod_morph.gdshaderinc, scripts/world/models/lod_driver.gd, scripts/editor/morpheas/morpheas_recipe.gd
  (ed() when Morpheas is being freed).
