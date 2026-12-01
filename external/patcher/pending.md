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
