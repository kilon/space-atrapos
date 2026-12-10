## 2026-12-10 - ECurves quads only, track M: materials as stacks of generator layers, and Morpheas's material tool

Asked: the quad-only ECurve overhaul's materials track (design external/reports/ecurve_quads/design.md §5, §7 Phase 2 M):
every layer kind in the one ECurve shader, every empire / building / character material a stack in palette slots so each
empire's look is kept, the user's own materials, and Morpheas's Materials tool rewritten for ECurve objects (per-face
assignment, the library, the stack editor, a preview ball and a palette drop-down).

Done:
- shaders/world/ecurve/ec_layers.gdshaderinc: all 19 layer kinds evaluated from the table row - solid, gradient (linear /
  radial over UV, UV2, the object's plane, height, x, z), noise (fbm, cellular, ridged, value; object space, a distance
  fade that stops sampling octaves finer than ~8 px), rect, circle, stripes, grid (seams and panels - empire.gdshader's on
  the palette's `panel`, masonry's courses and block tones), hazard, dots, emblem (roundel or banner), frieze (the
  palette's, or a town's fresco band), ashlar (courses or Mycenae's great blocks; a town's stone / walls), marble, picture
  (the towns' frescoes), wear (grime, streaks, chips along the seams; never on `clean`), plaster (spalls showing the
  bricks), wood, flame (lamps, beacons by the face's aux colour, fires flickering), screen (the radar). Blends mix,
  multiply, add, screen, overlay, height; masks (facing up, height, noise, the shapes, grime); a height channel that
  bends the normal (one derivative bump, no extra lookups). Vertex sway (banners) and wind (leaves) by the material's
  flags. Ported as they are: empire.gdshader's devices -> ec_devices.gdshaderinc, building.gdshader's pictures ->
  ec_pictures.gdshaderinc.
- scripts/world/ecurve/ec_materials.gd: KINDS / PARAMS appended (plaster, wood, flame, screen; each kind's rough / metal
  after its params), DEFAULTS, KIND_LOOK, MASK_KINDS; `layer()`, `mask()`; stacks for every empire.* (15 + glass,
  canopy), building.* (26) and char.* (150, from the android kit) id; palettes for towns (`palette_mat(town, "town")`:
  CosmosTown.LOOKS's 12 colours, its cut stone, its band) and characters (`palette_mat(skin, "char")`: AUT_Armor /
  AUT_Red / AUT_Glow and the rifle's colours as slots - CHAR_SLOTS); the user's materials (data/ecurve/materials.json:
  mine_ids, save_mine, to_json / of_json, undefine); face assignment for the editor (assign_faces(eco, faces, id) -> eco,
  assign_all, replace, faces_using, used_ids); a new number past the table's end grows the table; a running game picks up
  ids added to material_ids.json (live reload).
- tools/ec_char_materials.py (new): the android skins' materials -> data/ecurve/char_materials.json + their ids appended
  to data/ecurve/material_ids.json (150 ids, 44..193).
- Morpheas > Materials: scripts/editor/morpheas/ec_material_panel.gd (new, no class_name; made by the tab when missing):
  the picked object's materials as swatches, Assign (the selected faces of an ECO, else in place of the swatch's material
  on the whole object - one undo step), Select faces using it; the library (all / this model / game / mine, search, drag
  onto a face in the view); the stack's cards (fold, the kind's icon, eye, blend, opacity, up / down, duplicate /
  delete; parameters, colours with a palette-slot drop-down, channels, a mask sub-card; Add layer); the base card; a
  preview ball and the palette drop-down (every empire, town and character). Edits rewrite the table row: live on every
  model wearing the material. morpheas_material_tab.gd hosts it (the old standard-material section and shader
  parameters only for models that aren't ECurve objects); material_tools.gd passes ECurve materials dropped on the view
  to it.

Numbers: 19 layer kinds, 8 a material; 41 game + 150 character materials defined; 7 empire + 8 town + 9 character
palettes. The empire board (8 zones x 8 empires) and the town board (10 slots x 6 towns) match today's EmpireKit and
CosmosTown materials side by side (the towns' colours kept as the game draws them: made linear twice).

Shader cost (not measured - "optimise" does that): per pixel, one table fetch of 4 base texels + 4-6 a layer; solid,
shapes and seams are a few ALU ops; noise 1-6 3D texture taps (faded out with distance, then none); cellular 27 hash
cells; ashlar / plaster ~6-8 2D value-noise evaluations (the old building shader evaluated them 3x for its finite
differences - here once, the bump from screen derivatives); pictures / emblems as in the old shaders. The empire's
painted plates are 6 layers (solid, mottle, roughness noise, seams, marble, wear): about the old empire.gdshader's cost
plus the loop's fetches.

Tests: tests/test_ec_materials.gd (13: every id defined and round-tripped, every kind's row, every kind in the shader and
it compiles, town / character palettes, char_materials.json current, assign_faces, the user's JSON),
tests/test_mesh_materials.gd (+3: the panel builds - fonts, tooltips, Add layer's kinds; per-face and whole-object
assignment with undo and the worker re-mesh; live edits with one undo step a drag).

Files: shaders/world/ecurve/ec_layers.gdshaderinc, ec_body.gdshaderinc, ec_devices.gdshaderinc (new),
ec_pictures.gdshaderinc (new); scripts/world/ecurve/ec_materials.gd; data/ecurve/material_ids.json (char.* appended),
data/ecurve/char_materials.json (new), data/ecurve/materials.json (new, empty); tools/ec_char_materials.py (new);
scripts/editor/morpheas/ec_material_panel.gd (new), morpheas_material_tab.gd; scripts/editor/mesh/material_tools.gd;
tests/test_ec_materials.gd, tests/test_mesh_materials.gd.

Left for track E: the ECurve editor's face selection should set the part's meta "ec_sel_faces" (PackedInt32Array) and
keep its ECO in meta "eco" (the tool reads both); optional hooks it may define on the MeshEditor: ec_object_changed(part,
eco) (after an assignment) and ec_select_faces(part, faces) ("Select faces using it"). A per-face material is then
ec_materials.assign_faces(eco, faces, id).

## 2026-12-10 - The material registry safe on many workers
Workers meshing at once crashed the engine on the registry's first look-ups: the character materials' table, kept in an
Engine meta, and the mesher's lazy load of ec_materials.gd were both made without a lock. They now take one each.
A test asks the registry from 16 workers at once.
Files: scripts/world/ecurve/ec_materials.gd, ec_mesher.gd, tests/test_ec_materials.gd.
