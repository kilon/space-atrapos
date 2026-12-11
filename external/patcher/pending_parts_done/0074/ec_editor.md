
## 2026-12-10 - The right-click menu's categories in panels of their own, the menu in a sci-fi frame
Asked: "enclose each category in the right click menu in its own panel" ... (the look tuned: "brighten", "more orange",
"a gradient ... to something more blue", "left to right", "more futuristic lines") ... "use that reference for the border
of the right click menu". Each category a panel: a gradient fill from orange (left) to blue (right), a faint outline with
cut corners, bright corner brackets, a lit bar down the left, ticks along the top. The menu itself: a darker background
and, as its border, a frame after the user's reference picture - a glowing orange outer line, corners cut, the top,
bottom and sides stepping in along their middles, a broken cyan line inside, orange hazard stripes top right and bottom
left (ec_menu._frame / _frame_shape). Shape takes the new "Sharp face" / "Smooth edge"... names; Knife files under
Extrude & cut. File: scripts/editor/mesh/ec_menu.gd. Test: test_ec_input 6/6.

## 2026-12-10 - The right-click menu no longer resizes as it opens
Asked: "when the right click menu open seem to resize, fix that". Its unroll made the panel see-through with an empty
style of no margins (the content grew), then dropped the override (the theme's panel - another size, and the darker
look lost). Now the see-through style keeps the panel's margins and the menu's own style is put back at the end: one
size from the first frame (500 x 480 for 40 frames in the user's game). File: scripts/editor/mesh/ec_menu.gd.

## 2026-12-10 - Weld is Merge; Merge & delete in the order Delete, Dissolve, Merge
Asked: "in merge and delete, rename weld to merge and the order should be, delete, dissolved and merge". The action's
label, its key's name (Merge vertices, M) and the op's messages say Merge; the menu's Merge & delete panel sorts Delete,
Dissolve (and Dissolve loop), Collapse, Merge. Files: ec_actions.gd, keybinds.gd, ec_menu.gd (MERGE_ORDER), ops/weld.gd.
Tests: test_ec_ops 7/7, test_ec_input 7/7.

## 2026-12-10 - The knife is back, cutting only quads

Asked (the user): "add a knife tool as well for all select modes but the knife tools only produces quad faces, no ngons
or triangles, generate those quads automatically, bring back the old workflow for the knife tool".

Done:
- The old gestures restored for ECurve objects' Edit mode, in every select mode (vertex, edge, face, Auto): **K** starts
  the knife (**Shift+K** right through - the faces behind cut too), left clicks place points on the surface (snapped onto
  a vertex, an edge's middle, along an edge, a face's middle; Ctrl: free), the cut to come drawn on to the mouse (the
  snap target lit), **Backspace** takes a point back, **Enter / Space** (or a double-click) cuts, **right-click / Esc**
  stops; the knife pointer over the view. The toolbar's "Extrude and cut" group and the right-click menu have Knife
  (ec_actions entry, mode edit); keys ec_knife K and ec_knife_through Shift+K (free in Talos - ECurves).
- The cut: a new op, scripts/editor/ecurve/ops/knife.gd - pure, one undo step. Between two points the cut lies in the
  plane through them and the eye (a straight line on screen); the crossings on edges become points on the edges' curves
  (shared by both faces), kept between the points (the eye's wedge), only over the faces turned to the eye (through: all).
  Quads by rule: a face crossed side to opposite side -> 2 quads (a grid when opposite sides have as many points: n+1 x
  m+1); crossed round a corner -> 3 quads round an inner point (a point placed there, else just inside the cut); a cut
  ending inside a face -> points through the end on its other sides, 4 quads round it. Anything else is evened up: a
  side with fewer points than its opposite gets the missing ones, which land on the face across too - the cut carries on
  round its ring (as a loop cut) until it meets the cut, an open rim, or comes round. No 5-cornered face, no T-junction.
  New inner points on the face's Coons patch; new inner edges follow the surface (Bezier through the patch, lines on flat
  faces); split edges keep their shape; per-face material, colour and UVs (interpolated) kept.
- Refused with a reason: a point off the object, no way across the surface between two points, a cut that changes
  nothing (along an edge, corner to corner), or one running on without end (> 4000 new points).

Numbers: a box's face cut across: 6 -> 10 quads (the ring round); a quad turned at a corner: 1 -> 3; a cut ending
mid-face: 1 -> 4; a closed loop round an 8-sided tube: 8 -> 16. A knife-only fuzz (600 random cuts on a 24-quad box and
a quad sphere): 419 cut, 0 invalid, the rest refused with reasons; ~16 ms a cut.

Files: scripts/editor/ecurve/ops/knife.gd (new), scripts/editor/mesh/curve/ct_input.gd (the knife's gestures),
scripts/editor/mesh/curve/ct_view.gd (its drawing, toolbar group), scripts/editor/ecurve/ec_actions.gd (Knife, Knife
through; the old menu's Knife -> ec_knife), scripts/core/keybinds.gd (ec_knife, ec_knife_through), data/docs/editor.md
(the knife in Modelling: ECurves), tests/test_ec_knife.gd (new), tests/test_ec_ops.gd (knife in the fuzz),
tests/test_ec_input.gd (the knife's gestures), tests/test_keybinds.gd (ct_input's fixed Enter/Esc keys listed).

## 2026-12-10 - Top toolbar: one row, 30% bigger; symmetry, wireframe and edge occlusion in the right-click menu
Asked: "anything that appears in right click menu does not need to be also in top toolbar"; "move symetry buttons from
top toolbar to right click menu, make top toolbar one row again, increase its items size by 30%"; "move also wireframe
and hide edges behind geometry to the right click menu".
Done: the bar is one row again (morpheas_bar `_row2` gives none; an old TopToolbar2 is emptied into the bar), 47 px tall
with 34 px icons (was 36 / 26). Every tool the right-click menu holds is off the bar (ct_view `_sync_bar` - Engine meta
"bar_no_menu_twins", default on; buttons whose title is a menu item hidden): the tools' drop-downs and buttons, the select
modes, Object / Edit, the gizmo, Symmetry X / Y / Z, Wireframe and the occlusion toggle. The menu gains Symmetry X / Y / Z
+ Symmetrize (Symmetry panel, lit when on) and, under View, Wireframe and Hide edges behind the geometry (lit when on).
Files: scripts/editor/morpheas/morpheas_bar.gd, scripts/editor/mesh/curve/ct_view.gd, scripts/editor/mesh/ec_menu.gd,
tests/test_morpheas.gd (test_top_toolbar), tests/test_ec_input.gd (test_toolbar_from_the_registry).

## 2026-12-10 - Local view is Edit mode's
Asked: "in local view an object cannot move from the world origin point or be rotate or scaled"; "local view is used
only to edit an object in edit mode".
Done: Local view (Numpad /, the toolbar's toggle) now puts the picked objects in Edit mode as it opens - alone at the
world's origin, their vertices, edges and faces edited, the objects themselves staying put - and leaving Edit mode (Tab,
Object mode) goes back to the global view. An object whose shape can't be edited isn't taken into local view (a note says
why). Also: an asset opened in Morpheas that is replaced by spline cages no longer errors on the freed old base
(MorpheasModel._adopt), and the ship's automatic cages can be switched off for tests (Engine meta "morpheas_auto_cage").
Files: scripts/editor/morpheas/morpheas_local.gd, morpheas_model.gd, morpheas.gd; tests/test_morpheas.gd (test_local_view,
test_ship_opens_as_cages), the Morpheas tests' helpers.

## 2026-12-10 - Morpheas: other assets open again after a ship; no hang on closing
Found while testing: switching from a ship to another ported look (a store crate, an interior) left an empty scene - the
ship-cage rebuild (`_cage_after_build`) took any asset's top layer "asset" for a ship's and replaced the scene with a
ship's cages, deleting the new asset's base. Now only ships are treated as cage assets (`_cage_top`). Closing Morpheas
while ECurve objects were still meshing could hang (the Layers panel waited on the main thread for jobs that may need
it): it lets them go and they're collected as they finish (MECM.drop). MorpheasModel._adopt makes a fresh base root when
the old one was freed with the scene. Tests: the Morpheas tests' waits last as long as their frame counts at 60 fps
(headless runs far faster), the interiors' hull may be two pieces (a cage's curved skin + flat faces), local view's
test follows the object it converts into Edit mode.
Files: scripts/editor/morpheas/morpheas.gd, morpheas_layers.gd, morpheas_model.gd; tests/test_morpheas.gd.
