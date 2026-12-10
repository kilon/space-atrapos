## 2026-12-10 - Layers as collections (track L)

Asked: Morpheas's scene IS the ECurve model (design §4.2-4.4, §9.1, §10): Tools > Layers a tree of layers > ECurve
objects with the overview's features moved into it; no more base parts vs layers, no converting; generated objects'
edits kept as recipe format 2 overrides; Revert to generated; booleans by object state, live; the Sockets toggle and the
snapping-point drawing gone.

Done:
- **New: scripts/editor/morpheas/morpheas_ecm.gd** (904 lines, no class_name) - the scene as an ECM: layers are Node3Ds
  (meta `ec_layer` = the ECL record), objects MeshInstance3Ds (meta `eco` = the ECO, `eco_key` its mesh key); build /
  to_ecm both ways; each object meshed by ec_mesher through ec_cache (on Morpheas's build worker in parallel: premesh;
  after an edit on a worker job: remesh); a layer's booleans (positive / negative objects) by ec_bool on a worker, drawn
  in a "Booleans" child (meta `ec_view`, not an object), the operands' own drawing masked at the renderer, the cutters
  ghosted (still pickable); the weights blend like shape keys (ec_model.blend, cached a frame); a check every 0.2 s
  notices any changed ECO and remeshes it; recipe_of(root) = format 2 (overrides whole object or null, added, states,
  levels, layers visible/locked/order, weights); generated / edited / generated_now (Revert to generated);
  mark_reference (an unported look's meshes: a locked "Reference" layer); active_layer (where new objects go).
- **Rewritten: morpheas_layers.gd** (795 -> 1462 lines): a 3-column Tree, multi-select synced with the view - layer
  rows (eye, lock, name, weight slider, badge "∪n −m · count"), object rows (eye, lock, name, a Neutral / Positive /
  Negative drop-down - red with the reason when it can't take part, "L<level>" and "*" when edited); drag objects between layers,
  reorder layers; rename by double-click / F2; right-click menus from an actions table in design §4.6's format (ids
  ec_layer_* / ec_obj_*; ec_actions.gd's entries for the places "layers_layer" / "layers_object" join them); a
  properties box (name, state, level 0-4, smooth, mirror XYZ, bone; a layer's part and pivot); New layer, Spawn in game.
  Every change one undo step (a snapshot of the layers); a weight drag one step, the selection kept. Rebuilds itself
  when its layout version changes (meta layout_v) - live reload.
- **MorpheasModel** (morpheas_model.gd): the scene from the build's ECM (after_rebuild puts the stashed recipe on the
  new build); removed take_into_layer, make_editable, carry_part_tags, source_of, revert_to_procedural,
  revert_to_default, convert_to_ecurves and its helpers, record_layer, _keep_curve_edits (~674 lines);
  revert_asset rebuilds from the generated model (one undo step).
- **Removed**: scripts/world/assets/layer_morph.gd (210 lines - the weights are ec_model.blend now); ct_panel.gd's
  overview (build_overview, _fill_tree's body, tree_menu, the parts list's handlers... 1471 -> 674 lines); the view's
  snapping-point drawing (_draw_sockets, 137 lines) and the Sockets toggle - asset_sockets / asset_joints data kept.
- morpheas_build.gd: an ECM result is meshed on the worker (premesh) and shown as it is.
- morpheas_adapters.gd: the "Store crates" entry (ec_crate_look.gd) - the first ported look in Morpheas.
- Docs: data/docs/editor.md - Layers rewritten (the scene's tree), the overview section points to it, the build/your
  layer paragraph now "the scene is an ECurve model".
- Tests: new tests/test_morpheas_ecm.gd (look -> layers -> back, every object neutral and grouped, the recipe from
  edits and applied to the next build, revert, booleans live, weights blending, reference layer, active layer);
  test_morpheas.gd's old layer tests replaced (test_layers_tool on the crate, test_unported_look_is_reference);
  test_asset_parts: no snapping points drawn, their data kept.

- Fixes found on the way: an object's mesh key changed under it (the mesher filled fields into the ECO it was given -
  every object meshed twice, keys never matched): meshing works on a copy now; a look's objects marked as the look's
  (`gen`) when it leaves that blank; the build's meshing runs one by one (a pool of meshings waiting on their own LOD
  tasks hung); a rebuild no longer blocks the main thread on meshing jobs (let go, waited for later - it deadlocked
  the reroll); undo of a layer's record puts it back whole (a weight added by the change went on showing); the
  material table made before keys are worked out (its first creation moved every mesh key).
- The Layers tab sized to fit (380 px: name, eye, lock, state or weight, level); a layer's count beside its name; an
  edited object's level marked with *.
- test_recipes: test_reroll_keeps_the_layer rewritten for format 2 on the crate (moved / state / level / hidden
  overrides, your layer and object, the weights - all kept through a reroll); the guides-and-modifier test deleted
  (modifiers are gone). test_morpheas: test_modelling_is_part_of_morpheas checks ECO / reference parts (no curve_solid).

Numbers: the crate - 8 objects in 2 layers (body, part:lid), its build 65 ms, an object meshed in ~9 ms.

Files: scripts/editor/morpheas/{morpheas_ecm.gd (new), morpheas_layers.gd, morpheas_model.gd, morpheas_build.gd,
morpheas_view.gd, morpheas.gd, morpheas_local.gd, morpheas_recipe.gd, morpheas_adapters.gd},
scripts/editor/mesh/curve/ct_panel.gd, ct_ecurve.gd (one line), scripts/editor/mesh_editor/{me_model.gd, me_screen.gd},
scripts/world/assets/layer_morph.gd (deleted), tests/{test_morpheas_ecm.gd (new), test_morpheas.gd, test_asset_parts.gd},
data/docs/editor.md.
