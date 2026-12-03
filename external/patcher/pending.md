# Pending changes (since patch 0041, 2026-12-03)

## 2026-12-03 - Booleans as modifiers (Morpheas)
Asked: booleans for both mesh and ECurve objects with procedural objects - union, difference, intersection - done
"the Blender way" through a modifier list with an easy GUI in Morpheas, in a tool sub tab of its own; remove the old
ways (including ECurves' negative extrusions) and any sub tabs no longer needed.
Done:
- A modifier stack on every part (MeshMods, scripts/editor/mesh/mesh_mods.gd): Boolean (Union / Difference /
  Intersection against another object - the operand, hidden while it's used, shown again when no modifier uses it)
  and Mirror (axes X/Y/Z, clipping, merge distance). Evaluated top to bottom on a worker (one job at a time, checked
  every 0.1 s, only when an input changed - signature of each mesh and stack); the result drawn by a stand-in while
  the part keeps its own mesh as its base, so the operand or the base stays editable and the result follows live.
  Apply a modifier (it becomes the mesh - a generated part copied into the model first), Duplicate, Delete, move
  Up/Down, toggle in the viewport, rename, fold. All undoable. Works on mesh objects and ECurve objects alike (an
  ECurve object's base is its recipe's mesh: edit its curves, the boolean follows).
- The GUI (ModifiersPanel, scripts/editor/mesh/modifiers_panel.gd): a card per modifier like Blender's - header
  (fold, name, eye, up, down, more: Apply / Duplicate / Delete, remove), Boolean body (operation buttons, operand
  drop-down, an eyedropper to pick the operand in the viewport, operand visibility), Mirror body (axes, Clip, Merge),
  errors in red. Add Modifier menu. Right-click menu: Union / Difference / Intersection (modifier) with the other
  selected part.
- Morpheas's tool tabs: Object, View, Modifiers (new - the modifier stack, with the recipe steps under it), Materials.
  The Steps tab is gone (its list lives under Modifiers).
- Removed: shape tools' BOOLEAN section (Keep B, Slice), the old MIRROR MODIFIER panel (the mirror is a modifier
  now; edit-mode clipping and ghosts read the stack's first mirror), ECurves' solid roles, negative extrusions (N key),
  tools attached to solids, live boolean steps in recipes, step ghosts / picking / dragging.
  Kept: per-edge Cut / Add roles inside one extrusion (holes, pockets), 2D edge booleans, Bake joining touching solids.
- Saving: the glb holds the result (what the game draws); bases, operands and stacks go in a sidecar
  `<model>.mods.scn` beside it, read back when the model opens.
- Bugs fixed on the way: re-baking a baked ECurve object put its old recipe back over the new one (its edges gone);
  the curve-id lookup gave "no such curve" after an undo swapped in a list of the same size; the mirror's right-click
  axis toggle used numbers where the stack keeps booleans.
Numbers: mesh_mods.gd 739 lines, modifiers_panel.gd 344, tests/test_modifiers.gd 221 (5 tests); the ECurves boolean
code removed: ~1,500 lines across ct_*.gd and shape_tools.gd (30 files, +1,704 / -1,578). Curve tests rewritten
(111 pass), one re-bake regression test added.
Files: scripts/editor/mesh/mesh_mods.gd (new), modifiers_panel.gd (new), shape_tools.gd, mesh_editor/me_*.gd,
mesh/curve/ct_*.gd, morpheas/morpheas.gd, editor_icons.gd (m_modifiers icon), data/docs/editor.md, tests
(test_modifiers new; test_curve_*, test_mesh_shapes, test_morpheas), CLAUDE.md, Cyclops notes of the changed files.
