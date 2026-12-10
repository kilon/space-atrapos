
## 2026-12-10 - The view toggles back as buttons
Asked: "ungroup the show button". The Show drop-down (ground, bones, wireframe) taken apart: each a button of its own in the toolbar again (a running Morpheas takes it apart on reload). File: morpheas_bar.gd.

## 2026-12-10 - Edges hidden behind the geometry (a toggle)
Asked: "i want the edges to be occuluded by the geometry, add a button in toolbar that disables and enables this". Edit mode's edges (as they curve) and vertices are drawn in the view as depth-tested lines and points (lifted off their surface), hidden where the geometry covers them; the selected edges and vertices still drawn on top. A toolbar toggle beside Snap - "Hide edges behind geometry", on by default - turns it off (drawn over everything). The overlay is made again only when the cage, its place or the selection changes. Files: ct_view.gd, morpheas_bar.gd; test_curve_modes updated (Tab on a reference converts it).

## 2026-12-10 - Edges on the far side hidden, lifted off their own surface
Asked: "now hide even edges not occluded by the geometry, edges should draw above their geometry a tiny bit". The cage overlay's edges and vertices are lifted off their surface along its normal (0.15% of the object's size, 0.5 mm to 2 cm) instead of nudged toward the camera (which let back edges through thin parts), and those whose surface faces away from the view are hidden even where nothing covers them. The overlay draws with a plain unshaded material (a custom shader hid every edge); the far side is picked on the CPU from the camera's place, each time the view moves. Files: ct_view.gd.
- 2026-12-10 (the user: "bring back smooth, sharp and freestyle type of vertices in the right click menu as before"): Smooth / Sharp / Freestyle vertex back - in the right-click menu (Shape row) and a Vertex type drop-down on row 2 - on quad ECurve objects: a new op (ops/vertex_type.gd) sets the Bezier handle at each picked vertex on all its edges - smooth: one tangent through the vertex (along its loop, else its tangent plane at a corner of 3 or 5), sharp: straight at the edge (a corner; an edge straight at both ends a line again), freestyle: handles of its own; the picked vertices' handles drawn and dragged in Edit mode (vertex / auto select), one undo step a drag. The cage draws the curved edges and the mesher follows them at every level. Files: ops/vertex_type.gd (new), ec_actions.gd, ct_pick.gd, ct_input.gd, ct_view.gd, ec_menu.gd; test_curve_editing.test_vertex_types.

## 2026-12-10 - The wheel never zooms through the model

Asked: the view's camera clips the geometry when it gets close, especially zooming with the wheel. The wheel zoomed
towards the surface under the mouse - but over empty space towards the plane through the view's target (the model's
middle, inside it), so the camera flew through the hull and the near plane cut it open. Now a surface between the
camera and the point zoomed towards becomes that point (_zoom_toward / _first_hit): the camera closes on it by a share
a step and never reaches it. Checked live on the user's fighter: 30 steps at its middle - old code crossed the hull,
new code stops in front. File: scripts/editor/mesh_editor/me_input.gd.

## 2026-12-10 - The view's near plane from the model, not the target

Still cut open in the user's playtest after the zoom fix: the camera's near plane was 0.5% of the distance to the view's
target - the target had drifted ~950 m off (a zoom out / pan), so the plane sat 4.8 m ahead and sliced the engine 4.9 m
away. Now MeshView._near_plane: 5% of the distance to the nearest shown model's box (inside a box: 5 mm), never more
than before. The user's view: near 4.77 m -> 0.19 m, the engine whole. File: scripts/editor/mesh/mesh_view.gd.

## 2026-12-10 - Freestyle only where you make it

Asked: the hull still shows handles on a picked vertex - "all vertices should be smooth or sharp by default depending on
the shape they define, only me will change something to freestyle". Edit mode drew handles for every curved edge with
handles of its own (every converted curve). Now an edge end is Freestyle only with its mark (edge flags 8 / 16 - the
lower / higher point's end, vertex_type.gd FREE_LO / FREE_HI), set only by the right-click menu's Freestyle (Smooth /
Sharp clear it); handles are drawn and dragged only there. Shapes unchanged. The user's Hull: 3 handles -> 0.
Files: scripts/editor/ecurve/ops/vertex_type.gd, scripts/editor/mesh/curve/ct_pick.gd.

## 2026-12-10 - The wireframe shows quads

Asked: the wireframe shows triangles though ECurve faces are quads. The wire hid a quad's diagonal only when it was the
longest side of both triangles - but the mesher splits each grid quad along its SHORTER diagonal, so on long thin quads
the diagonals were drawn. Now for an ECurve object (meta "eco") the side each triangle pair shares (ec_mesher._indices
writes a quad's two triangles in a row) is never drawn: the wire is the quad grid. Other meshes keep the old guess.
File: scripts/editor/mesh_editor/me_screen.gd.
(Follow-up: the old "longest side" guess still ran on ECurve objects and took real grid sides out - faces looked like
n-gons; it's off for them now: only the exact diagonals are left out.)

## 2026-12-10 - The mesh's lines flow across ECurve edges (no V's)

Asked: why the mesh's grid lines make V shapes at ECurve edges - "ecurves should be the guide for the mesh topology"
(a V at a Sharp vertex/edge is fine - "if a vertice is defined as sharp then i can understand"). Measured on the user's
fighter: smooth objects were exactly tangent-continuous at the edges, but each face's slope across an edge was the
average of the two faces' reach - a narrow face beside a wide one overshot and bent back just inside the edge. Now
(ec_mesher._cross_table) a line crossing a smooth edge heads along the curve through the far sides of both faces
(Bessel's tangent, each side weighted by the other's width) and each face's slope is as long as that face is wide;
still exactly smooth across. Fighter, all 56 objects at level 4: rows bending > 5 deg at smooth edges 1526 -> 26;
median 2.0 -> 0.1 deg; worst 5% 33.6 -> 2.1 deg. MESHER_V 1 -> 2 (caches remade). Tests: test_ec_mesher 12/12,
test_ec_bool 5/5, test_ec_kit 8/8, test_ec_ships 8/8. File: scripts/world/ecurve/ec_mesher.gd.

## 2026-12-10 - Bigger vertices in Edit mode

Asked: ECurve vertices 30% bigger ("i can barely see them"), then 30% more: the cage's points 5 -> 8.5 px (depth-tested
overlay), the 2D dots radius 2.5 -> 4.25, picked ones 4 -> 6.8. File: scripts/editor/mesh/curve/ct_view.gd.
(And their own colour: a paler, brighter blue than the edges and the wireframe - VERT_COL 0.82/0.96/1.0 - asked "slightly
different color than wireframe color for vertices".)
(And the ECurve edges too: a deeper, opaque azure (CAGE_COL 0.25/0.6/1.0) - three shades now: the wireframe light
see-through cyan, the edges azure, the vertices pale blue. Asked "apply the same rule for ecurve edges as well".)

## 2026-12-10 - Edit mode's look in Settings (vertices, edges, wireframe)

Asked: green ECurve vertices and edges ("more saturated"), edges thicker (+30%, twice), and "make vertex and edge size,
vertex and edge color customisable in settings" + "the color wireframe and its transparency". Done:
scripts/editor/mesh/curve/cage_prefs.gd (no class_name) holds them - vertex size (8.5 px), vertex colour (green
0.35/1/0.35), edge width (1.7 px), edge colour (saturated green 0/0.85/0.15), wireframe colour (light cyan) and opacity
(55%) - in user://editor_layout.cfg [edit_view]; a change bumps Engine meta "edit_view_ver" and the drawings follow
live. The controls (sliders, colour buttons, Reset) in a new Settings tab EDITOR and in Morpheas's Tools > Properties >
"Edit mode display". Edges wider than a pixel are camera-facing strips (GPU lines are 1 px); the cage drawn after the
wireframe (it washed the edges out) and its colours read as sRGB (the green had come out pastel).
Files: cage_prefs.gd (new), ct_view.gd, me_screen.gd (wire tint), morpheas.gd (_view_prefs_box), main_menu.gd
(SETTINGS_TABS + EDITOR page). Tests: test_tooltips 10/10, test_curve_editing 6/6, test_curve_modes 4/4, test_fonts 4/4.

## 2026-12-10 - The right-click menu lights what the selection already is
Asked: "when i open the right click menu you should highlight buttons that are enabled, like for example smooth vertex
when the vertex selected is set to smooth etc". Done: menu items carry an optional 7th element "active"; a lit item is
drawn as a pressed toggle (its button named Menu_<name>_On). Lit: the current select kind (Vertex / Edge / Face / Auto),
the vertex type every selected vertex shares (Freestyle - a Freestyle mark at it; Sharp - every edge leaves it straight;
else Smooth), and the edge shape / flag every selected edge shares (Straight, Arc, Curve, Auto smooth, Sharp edge, Seam).
Files: scripts/editor/mesh/ec_menu.gd (_active, _vertex_type, _edge_is; _page). Tests: test_ec_input 6/6,
test_curve_editing 6/6.

## 2026-12-10 - One state each: smooth, sharp or Freestyle, in every mode; Dissolve back
Asked: "selecting a ecurve face and marking it sharp marks all its edges as sharp and the face itself as sharp, the
same applies for the other modes too"; "an edge, vertex or face can be either sharp, smooth or free, only one state";
"right click menu being context sensitive display the options for the smooth mode only for the element selected";
"bring back to right click menu dissolve for vertices, edges and faces". Done:
- ops/element_state.gd (new): Smooth / Sharp / Freestyle on what's picked - vertices: their type (vertex_type); edges and
  faces (a face = its four sides): sharp = a crease, free = handles of its own at both ends (shape kept), smooth =
  neither. Setting one clears the others. state_of reads the selection's shared state.
- The menu shows one set, named for the pick ("Sharp face", "Smooth edge", "Freestyle vertex"), lit when it's the
  state already; "Sharp edge" and "Auto-smooth edge" items gone (Shift+E still toggles a crease, clearing Freestyle).
- op_util.edges_touched: the edges a pick touches in any mode; edge shapes (straight / arc / curve / seam) work on a
  face's sides too.
- ops/dissolve.gd (new, the menu's Dissolve): vertices in a row / edges - their loops; faces - the loops wholly between
  them (pole-ended ones kept); quads always.
Files: ops/element_state.gd, ops/dissolve.gd, ops/op_util.gd, ops/edge_shape.gd, ec_actions.gd, ec_menu.gd,
ct_ops.gd, ct_view.gd (toolbar groups), tests/test_ec_ops.gd, tests/test_morpheas.gd. Tests: test_ec_ops 7/7,
test_ec_input 6/6, test_curve_editing 6/6, test_top_toolbar pass.

## 2026-12-10 - Display settings in Settings only; wireframe width, face colour
Asked: "replace with color and width for wireframe and vertex, edge, faces, those should be in setting not in
properties tool". The "Edit mode display" section left Properties (Settings > Editor keeps them); new settings:
Wireframe width (pixels - strips opened out on screen by shaders/editor/wire_wide.gdshader, nothing rebuilt as the
camera moves), Face colour and Face opacity (the selected faces' fill). Files: cage_prefs.gd, me_screen.gd
(_wire_mesh), ct_view.gd, morpheas.gd, shaders/editor/wire_wide.gdshader (new).

## 2026-12-10 - Select loop and Select ring in the right-click menu
Asked: "in right click menu for edges add select loop and select ring". The selected edges' whole edge loops (along
them; they stop at poles - a box's corners) or edge rings (across the quads) added to the selection. Files:
ct_pick.gd (select_loop_ring), ec_actions.gd (ec_select_loop / ec_select_ring), tests/test_curve_editing.gd
(test_select_loop_and_ring). Tests: test_curve_editing 7/7, test_ec_input 6/6.

## 2026-12-10 - The right button is the view's again, in every mode
Asked: "remove the right click for rotating an element, and left and right for scale" ... "revert back to the old
behavior for right click ... meaning panning viewport and right plus wsad for the old fly navigation ... this applies
for any mode". No turn (right drag on the selection) or scale (both buttons) gestures in Object mode or Edit mode: a
right drag pans the view, the right button held with W A S D flies, a right click opens the menu. Files:
ct_input.gd, me_input.gd, tests/test_curve_editing.gd. Tests: test_curve_editing 7/7, test_ec_input 6/6,
test_mesh_editor 30/30.

## 2026-12-10 - Loop cut in every select mode
Asked: "add loop cut for all select modes". The edge under the mouse as before; with none there, a selected edge, a
selected face's first side (the cut runs across the face) or an edge of a selected vertex. Enabled in Edit mode
whatever is selected. Files: ct_input.gd (_cut_edge), ec_actions.gd, tests/test_curve_editing.gd
(test_loop_cut_every_mode). Tests: test_curve_editing 8/8, test_ec_input 6/6.
