@abstract
extends Control
## MeshEditor 1/7 - the state (every member) and small helpers every part uses (buttons, notes, undo steps, twins).
## MeshEditor is one class in a chain of files, each extending the one before (scripts/editor/mesh_editor/):
## me_base < me_model < me_files < me_edit < me_input < me_screen < mesh_editor.gd - the class the scene uses.
## A function may call any in its own file or below; one defined higher up but called lower down is declared
## @abstract at the end of me_base.

const FileBrowser := preload("res://scripts/ui/file_browser.gd")
const EditMesh := preload("res://scripts/editor/mesh/edit_mesh.gd")
const MeshView := preload("res://scripts/editor/mesh/mesh_view.gd")
const MeshIO := preload("res://scripts/editor/mesh/mesh_io.gd")
const ShapeTools := preload("res://scripts/editor/mesh/shape_tools.gd")
const MaterialTools := preload("res://scripts/editor/mesh/material_tools.gd")
const MeshOps := preload("res://scripts/editor/mesh/mesh_ops.gd")
const DeformTools := preload("res://scripts/editor/mesh/deform_tools.gd")
const RefImages := preload("res://scripts/editor/mesh/ref_images.gd")
const CurveTools := preload("res://scripts/editor/mesh/curve_tools.gd")
const ACCENT := Color(1.0, 0.72, 0.38)
const KINDS := ["Vertex", "Edge", "Face"]
## Over this many vertices a part's edit mode is prepared on a worker thread.
const BIG := 6000

var embedded := false
## The editor ECurves is a part of (Morpheas: ECurves is its modelling), or null on its own. Hosted, the screen's
## pieces - the header's actions, the browser, the toolbar, the side panel - sit in the host's panels, and the
## panel toggles (Ctrl+[ / Ctrl+] / Ctrl+M) are the host's (ecurves_panel). Set before it enters the tree.
var host: Node = null
var dirty := false
## The open model's res:// path ("": not saved yet).
var path := ""
var model: Node3D
var part: MeshInstance3D
var mode := "object"
var em = null                       # EditMesh while in edit mode
var sel_kind := 3                   # 0 vertex, 1 edge, 2 face, 3 Auto (by where you click: the default)
var sel_p := PackedByteArray()
var sel_e := PackedByteArray()
var sel_t := PackedByteArray()
var prop_on := false
var prop_falloff := "smooth"
var prop_radius := 0.5
var prop_connected := false
var sym := [false, false, false]
var loading := false
var view: MeshView
## The transform being dragged ({} - none).
var xf := {}
## Undo: [{name, undo, redo}] for the model, and one for edit mode's edits.
var _undo: Array = []
var _redo: Array = []
var _eundo: Array = []
var _eredo: Array = []
const UNDO_MAX := 80
const UNDO_BYTES := 200 << 20

var _note: Label
var _files: ItemList
var _filter: LineEdit
var _all_files := PackedStringArray()
var _parts: Tree
var _fields := {}
var _mode_btn: Button
var _kind_btns: Array = []
var _prop_btn: Button
var _falloff: OptionButton
var _radius: SpinBox
var _connected: Button
var _sym_btns: Array = []
var _mat := {}
var _save_btn: Button
var _edit_box: Control
var _syncing := false
var _mouse := Vector2.ZERO
var _press := Vector2(-1, -1)
var _drag := ""
var _task := -1
var _task_out: Array = []
var _task_kind := ""
var _task_part: MeshInstance3D
var _scan_task := -1
var _scan_out: Array = []
var _ghosts := {}                   # part -> [MeshInstance3D]
var _em_tm: TriangleMesh
var _part_mesh_before: Mesh         # the part's mesh when edit mode began
var _refill := false
var _art_ok := ""                   # (a character you agreed to save over)
var _model_mats: Array = []
var _tpose_btn: Button
var _revert_btn: Button
var variant := 0                     # the open variant of its override (0 - the original)
var _pending_variant := 0            # (the variant being opened)
var _variants: Array = []            # the open model's variants (ModelOverride.variants)
var _variant_opt: OptionButton
var _variant_btns: Array = []        # add, duplicate, erase
## The parts selected (Ctrl / Shift+click adds), in the order picked; `part` is the last (the active one).
var sel_parts: Array = []
## The part that was selected when another was right-clicked (a boolean's A).
var _menu_prev: MeshInstance3D
## The shape library, its browser and panel, the booleans (mesh/shape_tools.gd).
var shape_tools: ShapeTools
var mods: MeshMods   # (the solids' modifier stacks: booleans, mirrors - mesh_mods.gd; Morpheas's Modifiers tab)
var mat_tools: MaterialTools
## Duplicate, merge by distance, inset, loop cut, select loop / ring (mesh/mesh_ops.gd).
var mesh_ops: MeshOps
var deform: DeformTools   # (curve deform, flatten: deform_tools.gd)
var ref_images: RefImages   # (the view's reference images: ref_images.gd)
var curve_tools: CurveTools   # (the Curve modeling tab: sketched curves made into solids - curve_tools.gd)
var _right_tabs: TabContainer
var _menu_tab := 0   # (the right-click menu's tab: 0 Mesh, 1 Curve modeling)
var left_tab := "models"
var _models_box: VBoxContainer
var _tab_btns := {}
var _outlined_more: Array = []
var _weapons_btn: Button         # the open model's own materials


## An icon button (its name, keys and help in its tooltip - no words on it: a compact screen).
func _btn(name: String, icon: String, keys: String, help: String, cb: Callable) -> Button:
	var b := UI.button("", cb, 14)
	b.focus_mode = Control.FOCUS_NONE
	EditorIcons.dress(b, icon, EditorIcons.tip(name, keys, help))
	return _compact(b)


## The tool buttons' icons, by their name (the rest keep their word).
const ICON_OF := {"Vertex": "m_vertex", "Edge": "m_edge", "Face": "m_face", "Front": "m_front", "Side": "m_side", "Top": "m_top",
	"Ortho": "m_ortho", "Frame": "m_frame", "T-pose": "m_tpose", "Weapons": "m_weapons", "X": "m_sym_x", "Y": "m_sym_y", "Z": "m_sym_z",
	"Symmetrize": "m_symmetrize", "Symmetrize topology": "m_symmetrize_topo", "Apply": "m_mirror_apply", "Box": "m_box", "Cylinder": "m_cylinder", "Cone": "m_cone",
	"Sphere": "m_sphere", "Plane": "m_plane", "Torus": "m_torus", "Extrude": "m_extrude", "Delete": "delete", "Merge": "m_merge",
	"Subdivide": "m_subdivide", "Dissolve": "m_dissolve", "Flip normals": "m_flip", "Recalc normals": "m_normals", "Select all": "m_sel_all",
	"Object mode": "m_object", "Edit mode": "m_edit", "Material island": "m_sel_material", "Spherize": "m_spherize", "Curve deform": "m_curve", "Flatten": "m_flatten"}


func _small(text: String, tip: String, cb: Callable, toggle := false) -> Button:
	var b := UI.button(text, cb, 14)
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = toggle
	b.tooltip_text = tip
	if ICON_OF.has(text):
		b.icon = EditorIcons.get_icon(ICON_OF[text])
		b.text = ""
		IconAnim.attach(b, ICON_OF[text])
		_compact(b)
	return b


func _compact(b: Button) -> Button:
	b.text = ""
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if host != null:
		b.custom_minimum_size = Vector2(28, 28)   # (in Morpheas: its small icons, one row)
		EditorIcons.compact(b, 2)
	else:
		b.custom_minimum_size = Vector2(32, 30)
	return b


## The side panel's sections in order: the mesh's and Curve modeling's on one page (no tabs), each shown
## only when it's about what's selected (update_side_panel).
const SIDE_ORDER := ["EDIT MESH", "OVERVIEW", "ECURVE OBJECT", "RECIPE", "EDGES", "SKETCH", "ECURVE OBJECTS FROM EDGES", "SHAPE",
	"MATERIAL", "REFERENCE IMAGES"]


## A section heading's text ("" - not one): a heading label, or a box that starts with one.
func _section_title(c: Node) -> String:
	var l: Node = c
	if c is VBoxContainer and c.get_child_count() > 0:
		l = c.get_child(0)
	if l is Label and str((l as Label).text) in SIDE_ORDER + ["ON THE MESH", "PART", "CURVES", "ECURVE OBJECTS FROM CURVES", "ECURVES"]:
		return str((l as Label).text)
	return ""


## The selected points (ids).
func selected_points() -> PackedInt32Array:
	var out := PackedInt32Array()
	if em == null:
		return out
	for p in sel_p.size():
		if sel_p[p]:
			out.append(p)
	return out


## The points as they were when the two sides last matched (edit mode began, or the last
## symmetrize, or the mesh's points were added or removed): twins are paired there.
var _ref_pts := PackedVector3Array()
var _last_hit := Vector3.ZERO


func _pick_tri(at: Vector2) -> int:
	if _em_tm == null:
		_wait_tm()
	if _em_tm == null:
		_em_tm = em.triangle_mesh()
	var r := view.ray(at)
	var inv := part.global_transform.affine_inverse()
	var hit := _em_tm.intersect_ray(inv * (r[0] as Vector3), (inv.basis * (r[1] as Vector3)).normalized())
	if not hit.is_empty():
		_last_hit = hit["position"]
	return int(hit.get("face_index", -1)) if not hit.is_empty() else -1


func _screen(p: int) -> Vector2:
	return view.project(part.global_transform * (em.points[p] as Vector3))


## (The elements _twins set last: one and its mirror twins.)
var _twin_set := {}


## Symmetry on: element `idx` (`kind` 0 point / 1 edge / 2 face) has its mirror twin across
## each symmetry axis (and across two or three of them) set to `state` too.
func _twins(kind: int, idx: int, state: int) -> void:
	if not sym.has(true) or em == null:
		return
	var group := [idx]
	for a in 3:
		if not sym[a]:
			continue
		var m := _mirror_map(a)
		var more := []
		for i in group:
			var j := _twin_of(kind, i, m)
			if j >= 0 and not j in group and not j in more:
				more.append(j)
		group += more
	var arr: PackedByteArray = [sel_p, sel_e, sel_t][kind]
	_twin_set.clear()
	for i in group:
		arr[i] = state
		_twin_set[i] = true
	match kind:
		0: sel_p = arr
		1: sel_e = arr
		2: sel_t = arr


func _twin_of(kind: int, i: int, m: PackedInt32Array) -> int:
	match kind:
		0:
			return m[i]
		1:
			var a: int = m[em.edges[i * 2]]
			var b: int = m[em.edges[i * 2 + 1]]
			return em.edge(a, b) if a >= 0 and b >= 0 else -1
		2:
			var k := []
			for c in 3:
				var q: int = m[em.tris[i * 3 + c]]
				if q < 0:
					return -1
				k.append(q)
			var ks := k.duplicate()
			ks.sort()
			var exact: int = int(_tri_index().get(Vector3i(ks[0], ks[1], ks[2]), -1))
			if exact >= 0:
				return exact
			# (its mirror split into triangles the other way: the triangle sharing most of the
			# twinned points, then the nearest to the mirror image's middle)
			var want: Vector3 = (em.points[k[0]] + em.points[k[1]] + em.points[k[2]]) / 3.0
			var best := -1
			var best_score := -INF
			for q in k:
				for t in _tris_at.get(q, []):
					var shared := 0
					for c in 3:
						if em.tris[t * 3 + c] in k:
							shared += 1
					var mid: Vector3 = (em.points[em.tris[t * 3]] + em.points[em.tris[t * 3 + 1]] + em.points[em.tris[t * 3 + 2]]) / 3.0
					var score := shared * 1000.0 - mid.distance_to(want)
					if score > best_score:
						best_score = score
						best = t
			return best
	return -1


var _mm := {}           # axis -> the points' mirror map (for the mesh as it is now)
var _tri_of := {}       # Vector3i(sorted points) -> triangle


func _sym_key() -> String:
	return "%d|%d|%d|%s" % [em.get_instance_id(), em.topo, em.points.size(), em.points[0] if em.points.size() > 0 else Vector3.ZERO]


func _mirror_map(a: int) -> PackedInt32Array:
	_sym_ref()   # (twins paired where the sides last matched - not where one side's been moved to)
	if not _mm.has(a):
		var size: float = em.aabb().size.length()
		var now: PackedVector3Array = em.points
		em.points = _ref_pts
		_mm[a] = em.mirror_map(a, maxf(size * 0.0005, 0.0005))
		em.points = now
	return _mm[a]


func _tri_index() -> Dictionary:
	if _tri_of.is_empty():
		_tris_at.clear()
		for t in em.tri_count():
			var k := [em.tris[t * 3], em.tris[t * 3 + 1], em.tris[t * 3 + 2]]
			for q in k:
				if not _tris_at.has(q):
					_tris_at[q] = []
				_tris_at[q].append(t)
			k.sort()
			_tri_of[Vector3i(k[0], k[1], k[2])] = t
	return _tri_of


var _tris_at := {}      # point -> its triangles


# --- undo ---------------------------------------------------------------------

## Does a change and records it (`nodes`: nodes it adds or removes - freed
## once no undo step can bring them back).
func _do(name: String, do_it: Callable, undo_it: Callable, nodes := []) -> void:
	do_it.call()
	_push(name, undo_it, do_it, nodes)


func _push(name: String, undo_it: Callable, redo_it: Callable, nodes := []) -> void:
	# ("base": made on a generator's part - dropped when a rebuild replaces those: base_parts_gone)
	var on_base := nodes.any(func(n): return is_instance_valid(n) and n is Node and (n as Node).has_meta("morpheas_part")) \
		or selected_parts().any(func(n): return (n as Node).has_meta("morpheas_part"))
	_undo.append({"name": name, "undo": undo_it, "redo": redo_it, "nodes": nodes, "base": on_base})
	if _undo.size() > UNDO_MAX:
		_drop_entries([_undo.pop_front()])
	_drop_entries(_redo)
	_redo.clear()
	dirty = true
	_update_ui()


## Frees the nodes of dropped undo steps that aren't in the model.
func _drop_entries(entries: Array) -> void:
	for e in entries:
		for n in e.get("nodes", []):
			if is_instance_valid(n) and not n.is_inside_tree() and n.get_parent() == null:
				n.free()


func _surface_index() -> int:
	return (_mat["surface"] as OptionButton).selected


func _ask_unsaved(next: Callable) -> void:
	guard(next)


# --- status -------------------------------------------------------------------

func _say(t: String) -> void:
	if _note:
		_note.text = t + "    ·    saving to " + EditTarget.label()


## The selected parts still in the model (in the order picked; the active one last).
func selected_parts() -> Array:
	var out := []
	for p in sel_parts:
		if is_instance_valid(p) and p.is_inside_tree() and model and model.is_ancestor_of(p) and not p.has_meta("gen_locked"):
			out.append(p)
	if part and is_instance_valid(part) and part.is_inside_tree() and not part in out and not part.has_meta("gen_locked"):
		out.append(part)
	return out


# --- defined in the files above, called from below them ----------------------------------------
@abstract func fill_variant_browser(res_path := "") -> void
@abstract func toggle_wire() -> void
@abstract func update_side_panel() -> void
@abstract func _leave_edit(keep := true) -> void
@abstract func _overlays() -> void
@abstract func _wait_tm() -> void
@abstract func _sym_ref() -> void
@abstract func _cancel_xf() -> void
@abstract func _material_follows_selection() -> void
@abstract func frame_all() -> void
@abstract func _perspective_step(pivot: Vector3, m0: Vector2, m: Vector2) -> Vector3
@abstract func _sync_sel_coords(force := false) -> void
@abstract func _sync_gizmo() -> void
@abstract func _outline_part() -> void
@abstract func _model_source(res_path: String, v: int) -> String
@abstract func _variant_to_open(res_path: String, v: int) -> int
@abstract func _refresh_variants(res_path := path) -> void
@abstract func guard(next: Callable) -> void
@abstract func _update_ui() -> void
@abstract func _ecurve_skin(p: MeshInstance3D) -> void
@abstract func knife_cancel() -> void
@abstract func model_category(res_path: String) -> String
@abstract func _model_cats_bar() -> void
