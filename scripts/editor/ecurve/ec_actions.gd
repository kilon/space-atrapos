extends RefCounted
## The ECurves editor's actions, one registry (design.md §4.6): what the right-click icon menu used to hold, now read by
## the top toolbar (Morpheas's merged bar: `for_place("toolbar", mode)`), the Layers tree's own menus (`layers_object`
## / `layers_layer`), the edge tools (`edge_menu`) and the keys (each entry's Keybinds action). The view has no menu:
## a right-click there only cancels.
## Each entry: [id, label, icon, keybind action ("" none), run: Callable(ctx), enabled: Callable(ctx) -> bool,
##   places: Array of "toolbar" / "layers_object" / "layers_layer" / "edge_menu", mode: "object" / "edit" / "" both,
##   tooltip text]
## `ctx` is the editor's CurveTools node (scripts/editor/mesh/curve_tools.gd): every run calls a method of it by name,
## so a hot reload of either side never leaves a stale lambda behind (the entries are made afresh on each call).
## No class name (live reload): `const Actions := preload("res://scripts/editor/ecurve/ec_actions.gd")`.

const ID := 0
const LABEL := 1
const ICON := 2
const KEY := 3
const RUN := 4
const ENABLED := 5
const PLACES := 6
const MODE := 7
const TIP := 8


static func _e(id: String, label: String, icon: String, key: String, method: String, args: Array, when: String, places: Array, mode: String, tip: String) -> Array:
	return [id, label, icon, key,
		func(ctx: Variant) -> void:
			var ct: Object = tools_of(ctx)
			if ct != null:
				ct.callv(method, args),
		func(ctx: Variant) -> bool:
			var ct: Object = tools_of(ctx, false)
			return ct != null and ct.has_method("action_ok") and bool(ct.call("action_ok", when)),
		places, mode, tip]


## The CurveTools an entry runs on: `ctx` itself, or - the Layers tree's menus pass {"ed", "objects", ...} - its editor's
## (`pick`: those objects selected first, so the action works on them).
static func tools_of(ctx: Variant, pick := true) -> Object:
	if ctx is Object:
		return ctx
	if not ctx is Dictionary:
		return null
	var ed: Variant = (ctx as Dictionary).get("ed")
	if ed == null or not is_instance_valid(ed):
		return null
	var objs: Array = (ctx as Dictionary).get("objects", [])
	if pick and not objs.is_empty() and ed.has_method("select_parts"):
		ed.call("select_parts", objs)
	return ed.get("curve_tools")


## Every action, in the order the toolbar shows them.
static func entries() -> Array:
	return [
		# --- both modes
		_e("ec_snap", "Snap enable", "snap", "ec_snap", "toggle_snap", [], "always", ["toolbar"], "",
			"Moves snap to other objects' vertices (12 px) or line up with them (the dashed guides); Ctrl held: the other way."),
		# --- Object mode: add
		_e("ec_add_box", "Add a box", "m_box", "ec_add_box", "add_primitive", ["box"], "object", ["toolbar"], "object", "A new ECurve object: a box of 6 quads."),
		_e("ec_add_sphere", "Add a sphere", "m_sphere", "", "add_primitive", ["sphere"], "object", ["toolbar"], "object", "A new ECurve object: a cube-sphere (no poles)."),
		_e("ec_add_tube", "Add a tube", "m_cylinder", "", "add_primitive", ["tube"], "object", ["toolbar"], "object", "A new ECurve object: a cylinder with quad caps."),
		_e("ec_add_torus", "Add a torus", "m_torus", "", "add_primitive", ["torus"], "object", ["toolbar"], "object", "A new ECurve object: a torus of quads."),
		_e("ec_add_plane", "Add a plane", "m_plane", "", "add_primitive", ["plane"], "object", ["toolbar"], "object", "A new ECurve object: a flat grid of quads."),
		_e("ec_duplicate", "Duplicate", "duplicate", "ec_duplicate", "duplicate_objects", [], "object_sel", ["toolbar"], "object", "A copy of the selected objects, moving with the mouse: click to put it down, Esc or right-click to leave it in place."),
		_e("ec_duplicate_linked", "Linked duplicate", "linked", "ec_duplicate_linked", "duplicate_objects", [true, true], "object_sel", ["toolbar"], "object", "A linked copy of the selected objects, moving with the mouse: linked copies share one shape - edit any of them and they all change (Layers marks them with a chain; Make single unlinks one)."),
		_e("ec_to_code", "Convert back to procedural mesh", "m_revert", "", "to_code", [], "code_sel", ["toolbar", "layers_object"], "object",
			"The selected ECurve objects made from the code's parts given back as the code makes them - every edit on them dropped, the ECurve objects gone. Undo brings them back."),
		_e("ec_to_mesh", "Convert to mesh", "m_to_mesh", "", "to_mesh", [], "mesh_sel", ["toolbar", "layers_object"], "object",
			"The selected objects - a part as the code makes it, an ECurve object - made mesh objects: their polygons as they're drawn now, edited as a mesh (Tab: extrude, inset, bevel, loop cut...); Level subdivides it, Smooth shades it smooth. Undo brings them back."),
		_e("ec_import_mesh", "Import meshes", "open", "", "import_meshes", [], "object", ["toolbar", "layers_layer"], "object",
			"A model file (glb, gltf, obj) added to the asset as mesh objects - each of its meshes one, in the active layer, placed as in the file."),
		_e("ec_export_glb", "Export selected as GLB", "export", "", "export_selected", [], "part_sel", ["toolbar", "layers_object"], "object",
			"The selected objects saved as one glTF binary (.glb), as they look now - mesh objects, ECurve objects or the code's parts."),
		_e("ec_join", "Join", "join", "ec_join", "join_objects", [], "object_multi", ["toolbar", "layers_object"], "object", "The selected ECurve objects merged into one - the one picked last takes the rest: their shapes, materials and paint, where they are."),
		_e("ec_loft", "Loft", "loft", "", "loft_objects", [], "object_multi", ["toolbar", "layers_object"], "object", "A skin of quads through the selected objects' open rims (planes, discs, open tube ends) - each a section, in order along the way they're spread; a new object."),
		_e("ec_lathe", "Lathe", "lathe", "", "lathe_objects", [], "object_sel", ["toolbar", "layers_object"], "object", "Each selected object's open rim turned a full circle round the model's up axis: a disc beside it - a ring; a profile against it - a solid. A new object each."),
		# --- Edit mode: extrude and cut
		_e("ec_extrude", "Extrude", "m_extrude", "ec_extrude", "begin_op_drag", ["extrude"], "faces", ["toolbar"], "edit",
			"The selected faces pulled out (drag the depth; a click or Enter keeps it). Also: double-click on selected faces."),
		_e("ec_inset", "Inset", "m_inset", "ec_inset", "begin_op_drag", ["inset"], "faces", ["toolbar"], "edit", "A ring of quads round the selected faces - triangles and n-gons too (drag the width)."),
		_e("ec_loop_cut", "Loop cut", "m_loop_cut", "ec_loop_cut", "begin_op_drag", ["loop_cut"], "edit", ["toolbar", "edge_menu"], "edit",
			"The ring of quads across the picked edge cut (drag where; the wheel or + / -: how many cuts)."),
		_e("ec_knife", "Knife", "m_knife", "ec_knife", "begin_knife", [false], "knife", ["toolbar", "edge_menu"], "edit",
			"Cuts across the surface: click points along it (snapped onto vertices, edges, a face's middle - Ctrl: free), Enter or Space cuts,\nBackspace takes a point back, right-click or Esc stops. Shift+K: right through (the back too). The faces it crosses split\nas drawn - triangles and n-gons where the cut makes them. Any select mode."),
		_e("ec_knife_through", "Knife through", "m_knife", "ec_knife_through", "begin_knife", [true], "knife", [], "edit",
			"The knife cutting right through: the faces behind cut along the same line too."),
		_e("ec_bevel", "Bevel", "m_fillet", "ec_bevel", "begin_op_drag", ["bevel"], "edges", ["toolbar", "edge_menu"], "edit",
			"A chamfer strip along the picked edges (drag the width; the wheel or + / -: 1 flat, 2+ round)."),
		_e("ec_subdivide", "Subdivide", "m_subdivide", "ec_subdivide", "run_op", ["subdivide", {}], "faces", ["toolbar"], "edit", "The selected faces cut in four (the cuts run on through their rings); a triangle or n-gon into quads round its middle."),
		_e("ec_bridge", "Bridge", "m_cv_bridge", "ec_bridge", "run_op", ["bridge", {}], "edges", ["toolbar"], "edit", "Faces between two open edge loops: quads, and triangles where one loop has more points."),
		_e("ec_grid_fill", "Grid fill", "m_cv_fill", "ec_grid_fill", "run_op", ["grid_fill", {}], "edges", ["toolbar"], "edit", "A hole's rim filled: a grid of quads (an even count of points), else one face round it."),
		# --- Edit mode: merge and delete
		_e("ec_weld", "Merge", "m_merge", "ec_weld", "run_op", ["weld", {}], "points", ["toolbar"], "edit", "The selected vertices made one, at their middle (a face losing a corner becomes a triangle)."),
		_e("ec_dissolve", "Dissolve", "m_dissolve", "", "run_op", ["dissolve", {}], "points_any", ["edge_menu"], "edit", "What's picked taken out, the faces round it joined: whole loops where that keeps quads, else the faces merged into one\n(an n-gon). Vertices, edges, or faces side by side."),
		_e("ec_select_loop", "Select loop", "m_sel_loop", "", "select_loop_ring", [false], "edges", ["edge_menu"], "edit", "The selected edges' whole edge loops selected (along them, through the vertices)."),
		_e("ec_select_ring", "Select ring", "m_sel_ring", "", "select_loop_ring", [true], "edges", ["edge_menu"], "edit", "The selected edges' edge rings selected (across the quads: each one's opposite side)."),
		_e("ec_dissolve_loop", "Dissolve loop", "m_dissolve", "ec_dissolve_loop", "run_op", ["dissolve_loop", {}], "edges", ["toolbar", "edge_menu"], "edit", "The edge loop through the picked edge taken out; the faces either side joined (quads, or n-gons where they must be)."),
		_e("ec_collapse_ring", "Collapse ring", "m_sel_ring", "ec_collapse_ring", "run_op", ["collapse_ring", {}], "edges", ["toolbar", "edge_menu"], "edit", "The ring of quads across the picked edge taken out."),
		_e("ec_separate", "Separate", "separate", "ec_separate", "separate_selection", [], "faces", ["toolbar"], "edit", "The selected faces (or the faces all round the picked vertices / edges) taken out into an object of their own, in the same place."),
		_e("ec_delete", "Delete", "delete", "ec_delete", "delete_selection", [], "any", ["toolbar"], "", "Edit mode: the selected faces (or those on the selected edges / vertices) removed. Object mode: the objects."),
		# --- Edit mode: the edges' shapes
		_e("ec_edge_straight", "Straight edge", "m_cv_line", "", "run_op", ["edge_shape", {"shape": "straight"}], "edges_any", ["toolbar", "edge_menu"], "edit", "The picked edges made straight lines."),
		_e("ec_edge_arc", "Arc edge", "m_cv_arc", "", "run_op", ["edge_shape", {"shape": "arc"}], "edges_any", ["toolbar", "edge_menu"], "edit", "The picked edges made exact arcs."),
		_e("ec_edge_curve", "Curve edge", "m_cv_spline", "", "run_op", ["edge_shape", {"shape": "curve"}], "edges_any", ["toolbar", "edge_menu"], "edit", "The picked edges made Bezier curves (drag their handles)."),
		_e("ec_edge_shape", "Next edge shape", "m_curve", "ec_edge_shape", "run_op", ["edge_shape", {"shape": "cycle"}], "edges_any", [], "edit", "Straight, arc, curve, auto-smooth: the next."),
		_e("ec_edge_sharp", "Sharp edge", "m_cv_pt_sharp", "ec_edge_sharp", "run_op", ["edge_shape", {"shape": "sharp"}], "edges_any", [], "edit", "The picked edges sharp (a crease) or smooth again."),
		_e("ec_edge_seam", "Seam", "m_slice", "", "run_op", ["edge_shape", {"shape": "seam"}], "edges_any", ["toolbar", "edge_menu"], "edit", "The picked edges a UV seam, or not."),
		# --- Edit mode: shape and normals
		_e("ec_flip", "Flip normals", "m_flip", "ec_flip", "run_op", ["flip", {}], "edit", ["toolbar"], "edit", "The faces turned the other way (whole connected pieces)."),
		_e("ec_spherize", "Spherize", "m_spherize", "ec_spherize", "run_op", ["shape_points", {"kind": "spherize"}], "points", ["toolbar"], "edit", "The selected vertices pushed onto a sphere round their middle."),
		# One state for each vertex, edge and face - smooth, sharp or Freestyle (element_state.gd; the menu names them for what's
		# picked: "Sharp face"...).
		_e("ec_vertex_smooth", "Smooth", "m_cv_pt_smooth", "", "run_op", ["element_state", {"state": "smooth"}], "points_any", ["toolbar", "edge_menu"], "edit", "Smooth: vertices - one tangent through each; edges and faces' sides - no crease."),
		_e("ec_vertex_sharp", "Sharp", "m_cv_pt_sharp", "", "run_op", ["element_state", {"state": "sharp"}], "points_any", ["toolbar", "edge_menu"], "edit", "Sharp: vertices - a corner (their edges leave them straight); edges and faces' sides - a crease."),
		_e("ec_vertex_free", "Freestyle", "m_cv_pt_manual", "", "run_op", ["element_state", {"state": "free"}], "points_any", ["toolbar", "edge_menu"], "edit", "Freestyle: handles of their own to drag (shown on the picked vertices)."),
		_e("ec_flatten", "Flatten", "m_flatten", "ec_flatten", "run_op", ["shape_points", {"kind": "flatten"}], "points", ["toolbar"], "edit", "The selected vertices pressed onto their best-fit plane."),
		_e("ec_mirror_apply", "Apply mirror", "m_mirror_apply", "", "run_op", ["mirror_apply", {}], "mirrored", ["toolbar", "layers_object"], "", "The object's mirror made real geometry."),
	]


## The entries for `place` ("toolbar", "layers_object", "layers_layer", "edge_menu") in `mode` ("object" / "edit";
## "" - every mode).
static func for_place(place: String, mode := "") -> Array:
	return entries().filter(func(e): return place in (e[PLACES] as Array) and (mode == "" or str(e[MODE]) == "" or str(e[MODE]) == mode))


static func find(id: String) -> Array:
	for e in entries():
		if e[ID] == id:
			return e
	return []


## Runs action `id` on `ctx` if it can run now. True: it ran.
static func run(id: String, ctx: Variant) -> bool:
	var e := find(id)
	if e.is_empty() or not (e[ENABLED] as Callable).call(ctx):
		return false
	(e[RUN] as Callable).call(ctx)
	return true


## The action whose key `k` is (its entry; [] - none). Only entries with a key.
static func for_key(k: InputEventKey) -> Array:
	for e in entries():
		if str(e[KEY]) != "" and Keybinds.pressed(k, e[KEY]):
			return e
	return []


## What became of each category and tool of the old right-click menu (me_input's MENU_CATS): an action id, a place
## ("keys", "layers", "material tool", "view") or "removed".
const FORMER := {
	"Select": "keys", "Object mode": "ec_edit_mode", "Edit mesh": "removed", "Auto select": "keys", "Vertex select": "keys",
	"Edge select": "keys", "Face select": "keys", "Invert selection": "keys", "Material island": "material tool",
	"Transform": "keys", "Move": "ec_move", "Turn": "ec_rotate", "Scale": "ec_scale", "Smart axis move": "toolbar",
	"Perspective move": "toolbar", "Show the gizmo": "toolbar", "Hide the gizmo": "toolbar",
	"Add": "ec_add_box", "Line": "removed", "Spline": "removed", "Circle": "removed", "Arc": "ec_edge_arc", "Rectangle": "removed",
	"Polygon": "removed", "Duplicate": "ec_duplicate",
	"Extrude & cut": "ec_extrude", "Extrude": "ec_extrude", "Push / pull": "removed", "Inset": "ec_inset", "Knife": "ec_knife",
	"Loop cut": "ec_loop_cut", "Subdivide": "ec_subdivide", "Unsubdivide": "removed", "Fillet": "ec_bevel", "Offset edge": "removed",
	"Bridge edge": "ec_bridge", "Connect vertices": "removed", "Revolve": "removed", "Loft": "removed", "Sweep": "removed",
	"Pipe": "removed", "Fill": "ec_grid_fill",
	"Merge & delete": "ec_weld", "Merge": "ec_weld", "Auto merge": "removed", "Auto join": "removed", "Join edges": "removed",
	"Separate vertices": "ec_separate", "Dissolve": "ec_dissolve", "Delete": "ec_delete",
	"Booleans": "layers", "Union": "layers", "Difference": "layers", "Intersection": "layers", "Subtract edges": "removed",
	"Intersect edges": "removed",
	"Shape": "ec_edge_shape", "Spherize": "ec_spherize", "Curve deform": "removed", "Flatten": "ec_flatten", "Smooth vertex": "ec_vertex_smooth",
	"Sharp vertex": "ec_vertex_sharp", "Manual vertex": "ec_vertex_free", "Simplify edge": "removed", "Reverse edge": "removed",
	"Close / open": "removed", "Radial array": "removed",
	"Normals": "ec_flip", "Flip normals": "ec_flip", "Recalculate normals": "removed",
	"Symmetry": "toolbar", "Symmetrize": "toolbar", "Mirror": "layers", "Apply the mirror": "ec_mirror_apply",
	"Proportional editing": "toolbar", "Falloff": "toolbar", "Connected only": "toolbar",
	"Rig": "toolbar", "T-pose": "toolbar", "Hide weapons": "toolbar", "Show weapons": "toolbar", "Auto-bind": "layers",
	"Bind to bone": "layers", "Unbind": "layers", "ECurve object from bone": "removed", "ECurve objects from": "removed",
	"Object": "layers", "Rename": "layers", "Hide / show": "layers", "Make ": "removed", "Convert": "removed", "Bake": "removed",
	"Remesh": "removed",
	"View": "view", "Frame": "view", "Front view": "view", "Side view": "view", "Top view": "view",
	"Perspective / orthographic": "view", "Show triangles": "removed", "Show faces": "removed",
}
