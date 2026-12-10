## 2026-12-10 - ECurves editor rebuilt on quad-only ECurve objects (track E)

Asked: Morpheas's ECurves editor reworked for the new ECO data (design.md §4): every edit an op on a cage of quads, the
right-click menu replaced by a toolbar and keys, one Snap enable switch, Blender-like gestures.

Done:
- Ops as pure functions (scripts/editor/ecurve/ops/, 17 files): extrude (region / individual), inset, loop cut,
  subdivide, bevel, bridge, grid fill, weld, collapse ring, dissolve loop, delete, edge shape (straight / arc / curve /
  auto / sharp / seam), flip, spherize / flatten, apply mirror, primitives (box, cube-sphere, tube, torus, plane).
  Each result is checked (ECO.validate) or refused with a reason. A fuzz of 500 random ops never makes an n-gon.
- ec_actions.gd: one registry (31 actions) for the toolbar (per mode, enabled by the selection), Layers' menus and keys;
  every old menu tool is mapped or listed as removed.
- CurveTools chain rewritten (ct_base < ct_pick < ct_input < ct_ops < ct_view < ct_panel < curve_tools.gd, ~2500
  lines, from ~17000 across 11 files).
  - Edit mode: vertex / edge / face / auto select, Alt+click loops, box select, A.
  - Gestures: a left drag moves the selection, a right drag turns it, both buttons scale it, a right-click cancels.
  - Double-click on selected faces extrudes them (one undo step).
  - Proportional editing and symmetry.
  - Snapping (§4.5): within 12 px onto another object's vertex, within 8 px lined up with a guide; Ctrl inverts.
- Snap enable toggle on Morpheas's bar beside the gizmo's (Shift+Tab).
- .ecm.json models open and save; a .glb save writes <file>.ecm.json beside it.
- Reference meshes (an unported look's) are never edited.
- Keys: Bevel Ctrl+B, Bridge Ctrl+E, Grid fill Shift+F, Subdivide Ctrl+Shift+D, Weld M, Dissolve loop Alt+X,
  Collapse ring Alt+C, Edge shape V, Sharp Shift+E, Flip Alt+N, Snap Shift+Tab.
- LiveLink pauses ec_cache while hot-reloading scripts/world/ecurve/*.gd. The export bakes ECurve models
  (tools/bake_ecurves.gd).

Removed (about 23900 lines):
- ct_solids, ct_ecurve, ct_bake, ct_mesh_ops, exact_skin.
- edge_net + edge_net/*, field_remesh, topo_score, auto_join, tools/topo_bench.
- The right-click menu (about 370 lines of me_input) and the double-click vertex insert / dissolve and knife drag.
- Tests: test_topology, test_topo_score, test_curve_bake / ecurve / overview / solids, test_field_remesh,
  test_mesh_symtopo, test_mesh_knife.

Tests:
- New: test_ec_ops, test_ec_input, test_ec_snap.
- Rewritten: test_curve_editing / modes / proportional, curve_case.

Files:
- scripts/editor/ecurve/**
- scripts/editor/mesh/curve/*, scripts/editor/mesh/curve_tools.gd
- scripts/editor/mesh_editor/me_{edit,files,input,model,screen}.gd
- scripts/editor/morpheas/morpheas_bar.gd
- scripts/core/keybinds.gd, scripts/core/live_link.gd
- scripts/world/models/ecurve_kit.gd
- tests listed above, test_morpheas / test_mesh_editor / test_mesh_ops / test_tooltips (menu checks dropped)

- 2026-12-10 (follow-up): the ECURVES panel section recognised by the side panel merge (me_base._section_title) - the Edit mesh box stays first; test_mesh_ops.test_double_click_vertex_on_a_mesh removed (double-click vertex insert/dissolve gone by design).
- 2026-12-10 (follow-up, the coordinator's open issues): the ECurves tools (extrude, inset, loop cut, bevel, bridge, grid fill, weld, dissolve, collapse, delete, edge shapes...) are now buttons in Morpheas's top toolbar at the bar's square size - Edit mode's in Edit mode, adding objects / duplicate in Object mode; what doesn't fit goes into More. The view's stats count the ECurve object's cage (points, edges, faces, selected of each) and its meshed triangles. The knife's button and key are gone (loop cut replaces it). The model list shows .ecm.json ECurve models (with pictures). One meshing job per object at a time (a drag no longer meshes twice). The header's Undo/Redo refresh no longer errors on a freed header. Files: ct_view.gd, curve_tools.gd, me_files.gd, me_edit.gd, me_input.gd, mesh_io.gd, morpheas_ecm.gd, ct_input.gd, talos_nav.gd; tests test_morpheas (test_top_toolbar), test_curve_editing, test_mesh_ops.
- 2026-12-10 (follow-up 2): Tab on a generated asset's part with shape curves opens them again (MorpheasCurves, through Morpheas's part_edit_mode) and closes them; a reference layer's parts (an unported look) can be picked and inspected - its lock only keeps them from being edited; the material panel's flag tooltips cover every flag (night, day_fold, lamp). Files: ct_pick.gd, ct_base.gd, ec_material_panel.gd.

## 2026-12-10 - Object-mode pivot at the objects' middle
Asked: transforms pivoted on the world origin; they should pivot on the object's centre (or the selected elements').
Done: Object mode's move/rotate/scale pivot, the gizmo and the drag-direction pick use the centre of the selected
objects' world bounds (MeshEditor.xf_centre) - ECurve objects' nodes sit at their layer's origin. Edit mode already used
the selected vertices / edges / faces' middle. Files: me_edit.gd, me_input.gd.
