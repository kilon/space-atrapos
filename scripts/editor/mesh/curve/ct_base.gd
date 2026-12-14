@abstract
extends Node
## CurveTools 1/6 - the state (every member), ECurve objects in the scene (the ECO in a node's meta), their meshes made
## on workers, the selection, the legacy calls the old overview still makes.
## Since 2026-12-10 (design.md §4, the quad-only rebuild) the ECurves editor edits ECurve objects (ECO: a Dictionary of
## packed arrays, scripts/world/ecurve/ec_object.gd - every face a quad). In the scene an object is a MeshInstance3D with
## meta "eco" (the ECO) and "eco_key" (its mesh's key); a layer is a Node3D with meta "ec_layer" (its ECL without the
## objects). Edit mode works on the picked objects' cage: vertices, edges, faces; every operation is a pure function in
## scripts/editor/ecurve/ops/ and every edit one undo step of the model.
## CurveTools is one class in a chain of files, each extending the one before (scripts/editor/mesh/curve/):
## ct_base < ct_pick < ct_input < ct_ops < ct_view < ct_panel < curve_tools.gd - the class the editor makes and calls.
## A function may call any in its own file or below; one defined higher up but called lower down is declared @abstract
## at the end of this file. New state lives in metas (live reload: no new member variables).

const Shapes := preload("res://scripts/editor/mesh/shapes.gd")
const MeshIO := preload("res://scripts/editor/mesh/mesh_io.gd")
const EditMesh := preload("res://scripts/editor/mesh/edit_mesh.gd")
const MeshView := preload("res://scripts/editor/mesh/mesh_view.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECC := preload("res://scripts/world/ecurve/ec_curve.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const OPS := "res://scripts/editor/ecurve/ops/"
const MESHER := "res://scripts/world/ecurve/ec_mesher.gd"
const CACHE := "res://scripts/world/ecurve/ec_cache.gd"
const MATS := "res://scripts/world/ecurve/ec_materials.gd"
const ACTIONS := "res://scripts/editor/ecurve/ec_actions.gd"
const MECM_PATH := "res://scripts/editor/morpheas/morpheas_ecm.gd"

const KINDS := ["line", "spline", "circle", "arc", "bezier", "path"]
const TOOLS := {}
const PICK_PX := 9.0
const POINT_PX := 12.0
const HANDLE_PX := 10.0
## A dragged anchor this near another object's vertex on screen lands on it (§4.5); an axis this near a level lines up.
const SNAP_PX := 12.0
const GUIDE_PX := 8.0
const CURVE_COL := Color(0.45, 0.85, 1.0)
const PICKED_PT_COL := Color(1.0, 0.62, 0.15)
const SEL_COL := Color(1.0, 0.72, 0.38)

# (Every member the chain had before the rebuild is kept - a live editor's script keeps its layout through a hot
# reload; the unused ones go at a publish.)
var ed: Control
var layer: Control                 # (draws over the view: the cage, the selection, the snap marker, the guides)
var curves: Array = []:            # (unused since the rebuild - the old sketched curves)
	set(v):
		curves = v
		_id_index = {}
var sel: Array = []                # (unused - the old curves' selection)
## Object mode / Edit mode (Tab - as in Blender): in Object mode clicks pick whole objects; in Edit mode the edited
## objects' (ec_parts: the nodes) vertices, edges or faces, by ec_kind (0 / 1 / 2 - keys 1 / 2 / 3; 3 Auto: a vertex,
## else an edge, else the face under the mouse).
var ec_edit := false
var ec_kind := 3   # (Auto select: the default - the user's call, 2026-12-11)
var ec_parts: Array = []
var tool := ""                     # (unused: no sketch tools)
var placed := PackedVector3Array()
var cursor := Vector3.INF
var snap_kind := ""                # what the last snap landed on: "vertex", "align", "" (free)
var typed := ""                    # numbers typed while an operation runs
var sides := 6
var plane_mode := "auto"
var plane := {}
var grid_step := 0.05              # (unused: no grid snapping since 2026-12-10)
var snap_grid := true              # (unused)
var snap_points := true            # (unused: the Snap enable toggle is the meta "snap_on")
var pipe_r := 0.05
var segs := 32
var op := {}                       # the running operation (a transform, an op's drag): its state
var _drag := {}                    # a press waiting to become a drag (gestures): its state
var _cam_was := Transform3D()
var _vertex_cache := PackedVector3Array()
var _vertex_key := -1
var _preview: MeshInstance3D
var _panel_btns := {}
var _plane_btns := {}
var _info: Label
var _last_click := 0
var _id_index := {}
var _hover_plane := {}
static var _reveal_sh: Shader = null
static var _faces_memo := []


# --- ECurve objects in the scene ------------------------------------------------------------------------------------

static func is_eco(n: Variant) -> bool:
	return n is MeshInstance3D and is_instance_valid(n) and (n as Node).has_meta("eco") and not (n as Node).is_queued_for_deletion()


static func eco_of(n: Node) -> Dictionary:
	return n.get_meta("eco", {}) if n != null and is_instance_valid(n) else {}


static func is_layer(n: Variant) -> bool:
	return n is Node3D and is_instance_valid(n) and (n as Node).has_meta("ec_layer")


## Are ECOs `a` and `b` the same shape (points, faces, edges, materials, mirror)?
static func same_eco(a: Dictionary, b: Dictionary) -> bool:
	for k in ["p", "f", "e", "fm", "mirror", "mats", "ng", "ngm"]:
		if a.get(k) != b.get(k):
			return false
	return true


static func op_script(name: String) -> GDScript:
	return load(OPS + name + ".gd")


## Every ECurve object in the model (tree order).
func eco_nodes() -> Array:
	if ed == null or ed.model == null:
		return []
	return ed.model.find_children("*", "MeshInstance3D", true, false).filter(func(n): return (n as Node).has_meta("eco"))


## Object `n`'s ECO set - a new dictionary (undo keeps the old one) - and its mesh made again on a worker
## (morpheas_ecm.gd set_eco: the object and its layer's booleans).
func put_eco(n: MeshInstance3D, o: Dictionary) -> void:
	load(MECM_PATH).set_eco(n, o)
	if layer:
		layer.queue_redraw()
	if ed and ed.view:
		ed.view.request()


## The meshing jobs waited for (leaving, a hot reload: never a worker left running the old code).
func wait_jobs() -> void:
	if ed:
		load(MECM_PATH).settle(ed)


func live_busy() -> bool:
	return ed != null and bool(load(MECM_PATH).busy(ed))


func live_settle() -> void:
	wait_jobs()


## The layer new objects go into: Layers' active one (meta ec_active_layer on the model), else the top one that isn't
## the reference, else a model made for them (morpheas_ecm.gd ensure_root: a "Body" layer).
func target_layer() -> Node3D:
	var M: GDScript = load(MECM_PATH)
	var want := str(ed.model.get_meta("ec_active_layer", "")) if ed and ed.model else ""
	var ls: Array = M.layers(ed).filter(func(l): return not M.is_ref_layer(l))
	for l in ls:
		if str((l as Node).name) == want:
			return l
	if not ls.is_empty():
		return ls[ls.size() - 1]
	var r: Node3D = M.ensure_root(ed)
	for l in M.layers(ed):
		if not M.is_ref_layer(l) and r.is_ancestor_of(l):
			return l
	return null


# --- the selection (Edit mode) --------------------------------------------------------------------------------------

## Object `n`'s selection: {p, e, f} (op_util's form).
func sel_of(n: Node) -> Dictionary:
	var all: Dictionary = get_meta("ec_sel", {})
	var s: Variant = all.get(n.get_instance_id() if n else 0)
	if s is Dictionary:
		return s
	return {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array()}


func set_sel(n: Node, s: Dictionary) -> void:
	var all: Dictionary = get_meta("ec_sel", {})
	all[n.get_instance_id()] = s
	set_meta("ec_sel", all)
	n.set_meta("ec_sel_faces", PackedInt32Array(s.get("f", PackedInt32Array())))   # (track M's material panel reads it)
	if ed:
		ed._sel_version += 1
		ed.call_deferred("_sync_gizmo")
	if layer:
		layer.queue_redraw()


func clear_sel() -> void:
	for n in edit_nodes():
		(n as Node).set_meta("ec_sel_faces", PackedInt32Array())
	set_meta("ec_sel", {})
	if layer:
		layer.queue_redraw()


func has_selection() -> bool:
	for n in edit_nodes():
		var s := sel_of(n)
		if not (s["p"] as PackedInt32Array).is_empty() or not (s["e"] as Array).is_empty() or not (s["f"] as PackedInt32Array).is_empty():
			return true
	return false


## The points the selection moves (its points, edges' ends, faces' corners).
func sel_points(n: Node) -> PackedInt32Array:
	return load(OPS + "op_util.gd").points_of(eco_of(n), sel_of(n))


## The selection's middle (world; INF - nothing selected): Edit mode's selected points, else the selected objects.
func selection_centre() -> Vector3:
	var c := Vector3.ZERO
	var k := 0
	if ec_edit:
		for n: MeshInstance3D in edit_nodes():
			var p: PackedVector3Array = eco_of(n)["p"]
			for i in sel_points(n):
				c += n.global_transform * p[i]
				k += 1
	return c / k if k > 0 else Vector3.INF


# --- small things ---------------------------------------------------------------------------------------------------

func _mx() -> Transform3D:
	return ed.model.global_transform if ed and ed.model else Transform3D()


func _w(k: String) -> Variant:
	var c = _panel_btns.get("w_" + k)
	return c if c != null and is_instance_valid(c) else null


static func xf_arr(t: Transform3D) -> Array:
	return [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z]


static func xf_of(a: Variant) -> Transform3D:
	if not a is Array or (a as Array).size() < 12:
		return Transform3D()
	return Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])), Vector3(a[9], a[10], a[11]))


func _sym_on() -> bool:
	return ed != null and (ed.sym[0] or ed.sym[1] or ed.sym[2])


## Snap enable (§4.5): the toolbar's toggle (meta "snap_on", on unless turned off); Ctrl held inverts it.
func snap_enabled() -> bool:
	var on := bool(get_meta("snap_on", true))
	return not on if Input.is_key_pressed(KEY_CTRL) else on


func stop() -> void:
	tool = ""
	placed = PackedVector3Array()
	typed = ""
	if ed and ed.view:
		ed.view.hint = ""
		ed.view.queue_redraw()
	if layer:
		layer.queue_redraw()


## `n` - an object, or a layer it's in - not selectable (its lock).
func locked(n: Node) -> bool:
	var q := n
	while q != null and ed != null and q != ed.model:
		if q.has_meta("no_select"):
			return true
		if q.has_meta("eco") and bool(eco_of(q).get("locked", false)):
			return true
		if q.has_meta("ec_layer") and bool((q.get_meta("ec_layer") as Dictionary).get("locked", false)) \
				and not bool((q.get_meta("ec_layer") as Dictionary).get("reference", false)):
			return true   # (a locked layer: clicks go through. The reference layer - an unported look's - is locked against
			# editing only: its parts picked, inspected, their properties shown - never edited: is_mesh_object / set_edit_mode)
		q = q.get_parent()
	return false


func set_selectable(n: Node, on: bool) -> void:
	var put := func(v: bool):
		if v:
			n.remove_meta("no_select")
		else:
			n.set_meta("no_select", true)
		_refresh_panel()
	ed._do("Selectable" if on else "Not selectable", put.bind(on), put.bind(not on))


# --- groups (the old overview's collections: Node3Ds in the model) ---------------------------------------------------

static func is_group(n: Node) -> bool:
	if n == null or not n is Node3D or n is MeshInstance3D:
		return false
	if n.has_meta("part_group") or n.has_meta("ec_layer"):
		return true
	var ex = n.get_meta("extras", {})
	return ex is Dictionary and bool(ex.get("atrapos_group", false))


func group_of(p: Node) -> Node3D:
	var n := p.get_parent() if p else null
	while n and ed and n != ed.model:
		if is_group(n):
			return n
		n = n.get_parent()
	return null


func group_parts(g: Node) -> Array:
	return ed.parts().filter(func(p): return g.is_ancestor_of(p))


func _mark_group(g: Node3D) -> void:
	g.set_meta("part_group", true)
	var ex: Dictionary = (g.get_meta("extras", {}) as Dictionary).duplicate() if g.get_meta("extras", {}) is Dictionary else {}
	ex["atrapos_group"] = true
	g.set_meta("extras", ex)


# --- legacy: what the old overview (ct_panel's, track L's - being removed) and old callers still call ------------------
# (The sketched curves, their solids' recipes, baking, converting and remeshing are gone since 2026-12-10: these answer
# "nothing" so what still calls them runs on.)

static func spec_ids(spec: Dictionary) -> Array:
	var out: Array = (spec.get("ids", []) as Array).duplicate()
	if int(spec.get("axis", -1)) >= 0:
		out.append(spec["axis"])
	return out


static func node_at(spec: Dictionary, path: Array) -> Dictionary:
	var n := spec
	for k in path:
		n = n.get(k, {})
	return n


static func to_json(_cs: Array) -> Array:
	return []


static func from_json(_arr: Variant) -> Array:
	return []


static func remap_spec(spec: Dictionary, _idmap: Dictionary) -> Dictionary:
	return spec


static func _all_ink(_p: MeshInstance3D) -> bool:
	return false


func part_spec() -> Dictionary:
	return {}


func _curve_index(_id: int) -> int:
	return -1


func drop_edges_of(_gone: Array) -> int:
	return 0


func curve_by_id(_id: int) -> Dictionary:
	return {}


func owner_xfs() -> Dictionary:
	return {}


func _converting() -> bool:
	return false


func convert_progress() -> Dictionary:
	return {}


func convert_parts(_ps: Array, _batch := {}) -> void:
	pass


func convert_to_ecurves(_ps: Array = []) -> void:
	if ed:
		ed._say("Conversion to ECurve objects is gone: a mesh is a reference now (visible and snappable, not editable).")


func convert_item(_p: MeshInstance3D) -> Array:
	return []


func make_ecurve(_p: MeshInstance3D = null) -> void:
	convert_to_ecurves()


func unlink_part() -> void:
	pass


func auto_join(_ps: Array = [], _quiet := false, _must: Array = []) -> bool:
	return false


func merge_by_distance() -> int:
	return 0


func bake_solid(_p = null, _quiet := false) -> bool:
	return false


func can_bake(_p = null) -> bool:
	return false


func remesh_solid(_p = null, _what := "", _only: Array = [], _merge := false) -> void:
	pass


func set_recipe(_new: Dictionary, _what: String) -> void:
	pass


func pick_group(g: Node3D) -> void:
	if ed and g:
		ed.select_parts(group_parts(g))


func pick_part_curves() -> void:
	pass


func select(_i: int, _add := false) -> void:
	pass


func pick_point(_ci: int, _j: int, _add := false) -> void:
	pass


func delete_selected() -> void:
	pass


func duplicate_selected() -> void:
	pass


func rebase_edges() -> void:
	pass


func _settle_finish(_wait := true) -> bool:
	return true


func _knife_step(_all := false) -> void:
	pass


func every_menu_item() -> Array:
	return []


func update_ghosts() -> void:
	pass


func refresh_solids() -> void:
	pass


func ghosts_on() -> bool:
	return false


func guides_on() -> bool:
	return true


# --- defined in the files above, called from below them ---------------------------------------------------------------
@abstract func _state() -> Array
@abstract func _set_state(st: Array) -> void
@abstract func _changed(name: String, before: Array) -> void
@abstract func _record(name: String, before: Array) -> void
@abstract func _refresh_panel() -> void
@abstract func _fill_tree() -> void
@abstract func solid_chosen(p: MeshInstance3D) -> void
@abstract func set_edit_mode(on: bool, parts: Array = []) -> void
@abstract func cancel_op() -> void
@abstract func confirm_op() -> void
@abstract func apply_eco(n: MeshInstance3D, o: Dictionary, name: String, new_sel: Variant = null) -> void
@abstract func run_op(name: String, args := {}) -> bool
@abstract func edit_nodes() -> Array
