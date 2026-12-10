extends "res://scripts/editor/mesh/curve/ct_panel.gd"
## The mesh editor's ECURVES EDITOR (since 2026-12-10, design.md §4 - the quad-only rebuild): ECurve objects edited in
## the view. An object (ECO: scripts/world/ecurve/ec_object.gd) is a cage of quads whose edges are curves - straight,
## arcs, Beziers or auto-smooth; the mesher (ec_mesher.gd) makes its surface on workers.
##
## - **Object mode**: a click selects objects (Shift: more); a left drag on the selection moves it, a right drag turns
##   it, both buttons scale it (G / R / S, the gizmo too); moves snap to other objects' cage vertices and line up with
##   them (Snap enable on the toolbar, Shift+Tab; Ctrl held: the other way). The toolbar adds primitives (box, sphere,
##   tube, torus, plane), duplicates, applies a mirror. Reference meshes (a look not ported yet) are seen and snapped
##   to, never edited.
## - **Edit mode** (Tab; a double-click on an object): vertices / edges / faces / auto (1 2 3 4); click (Shift adds,
##   Alt: a loop), a box from the object, A / Alt+A. The same gestures move, turn and scale the selection, with
##   proportional editing and symmetry; a double-click on selected faces extrudes them (drag). Tools (ec_actions.gd,
##   ops/*.gd - pure functions): extrude, inset, loop cut, bevel (a drag sets how much, numbers typed), subdivide,
##   bridge, grid fill, weld, dissolve loop, collapse ring, delete, the edges' shape, flip, spherize, flatten.
## - **No menu in the view**: a right-click (no drag) cancels what's running.
## Each edit is one undo step of the model (an object's ECO replaced by a new one: undo puts the old back). The scene's
## objects, layers, meshing and recipes are morpheas_ecm.gd's.
##
## This file: the editor's hooks (setup, attach, _process, _exit_tree), the old undo state, opening a model.
## It is one class in a chain of files, each extending the one before (scripts/editor/mesh/curve/):
## ct_base < ct_pick < ct_input < ct_ops < ct_view < ct_panel < curve_tools.gd - the class the editor makes and calls.
## A function may call any in its own file or below; one defined higher up but called lower down is declared @abstract
## at the end of ct_base.

func setup(editor: Control) -> void:
	ed = editor
	name = "CurveTools"


## The overlay, once the view is made.
func attach(view: Control) -> void:
	layer = Control.new()
	layer.name = "CurveLayer"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.draw.connect(_draw_layer)
	view.add_child(layer)


func _ready() -> void:
	add_to_group("live_settle")   # (LiveLink waits for the meshing jobs before a hot reload)


func _process(_dt: float) -> void:
	if not is_in_group("live_settle"):
		add_to_group("live_settle")   # (an editor made before this: joins once)
	if layer == null or ed == null or ed.view == null or ed.view.cam == null:
		return
	# (the overlay drawn again when the view turns or an edited object changes)
	var c: Camera3D = ed.view.cam
	var sig := [c.global_transform, c.size, c.fov, ed.view.size, ec_edit, ec_kind]
	if ec_edit:
		for n in edit_nodes():
			sig.append((n as Node3D).global_transform)
			sig.append(hash(eco_of(n).get("p")))
	elif ec_edit == false and not ec_parts.is_empty():
		ec_parts = []
	var h := hash(sig)
	if h != int(get_meta("draw_sig", 0)):
		set_meta("draw_sig", h)
		layer.queue_redraw()
	if ec_edit and edit_nodes().is_empty():
		set_edit_mode(false)   # (what it edited deleted or gone: back to Object mode)
	if Engine.get_process_frames() % 15 == 0:
		_sync_bar()   # (the toolbar's buttons enabled as the selection allows - a few times a second)
		var ss := stats_sig()
		if ss != int(get_meta("stats_sig", 0)):
			set_meta("stats_sig", ss)
			if ed.has_method("show_stats"):
				ed.show_stats()   # (the counts as the cage and its meshing now are)


func _exit_tree() -> void:
	if not op.is_empty():
		cancel_op()
	# (the meshing jobs are morpheas_ecm.gd's - Morpheas settles them as it leaves: a worker meshing may wait on the
	# main thread itself, so none is waited for here)


func active() -> bool:
	return not op.is_empty() or not _drag.is_empty()


# --- undo (the old sketched curves' state - kept for old callers; the ECurve objects' edits are undo steps of their
# own: CurveTools.commit) ------------------------------------------------------------------------------------------

func _state() -> Array:
	return [[], [], {}]


func _set_state(_st: Array) -> void:
	_refresh_panel()


func _changed(name: String, before: Array) -> void:
	_record(name, before)


func _record(_name: String, _before: Array) -> void:
	_refresh_panel()


## A model opened (its file `res_path`): Object mode, nothing selected; its ECurve model (an .ecm.json opened, or the
## one saved beside a .glb) put in the scene once it's there.
func model_opened(res_path: String) -> void:
	if not op.is_empty():
		cancel_op()
	ec_edit = false
	ec_parts = []
	set_meta("ec_sel", {})
	_drag = {}
	_refresh_panel()
	if res_path != "":
		call_deferred("_open_ecm", res_path)


## The ECurve model of `res_path` (itself when it's an .ecm.json; else <file>.ecm.json beside it) built into the scene:
## its own root ("ECM", morpheas_ecm.gd) - a glb's baked copy of it (a node "ECM") replaced.
func _open_ecm(res_path: String) -> void:
	if ed == null or ed.model == null or str(ed.path) != res_path:
		return
	var IO: GDScript = load("res://scripts/world/ecurve/ec_io.gd")
	var src: String = res_path if res_path.ends_with(IO.SUFFIX) else res_path.get_basename() + IO.SUFFIX
	var ecm: Dictionary = IO.read(src)
	if ecm.is_empty():
		return
	var M: GDScript = load(MECM_PATH)
	var old: Node = ed.model.get_node_or_null("ECM")
	if old != null and not (old as Node).has_meta("ec_model"):
		ed.model.remove_child(old)
		old.queue_free()   # (the glb's baked meshes of it: the model itself is built instead)
	var r: Node3D = M.ensure_root(ed)
	M.build(r, ecm)
	ed.dirty = false
	if ed.has_method("_fill_parts"):
		ed._fill_parts()
	ed._say("%s: %d ECurve objects." % [src.get_file(), eco_nodes().size()])


## The model's own ECurve model (not a generated asset's - its recipe is morpheas_ecm.gd's) written to `file`'s
## .ecm.json (`file` a .glb just saved: beside it). OK, or an error; nothing to write: OK.
func save_beside(file: String) -> int:
	var M: GDScript = load(MECM_PATH)
	var r: Node3D = M.root_of(ed)
	if r == null or r.has_meta("ec_gen"):
		return OK
	var IO: GDScript = load("res://scripts/world/ecurve/ec_io.gd")
	var to: String = file if file.ends_with(IO.SUFFIX) else file.get_basename() + IO.SUFFIX
	return IO.write(to, M.to_ecm(r))


## The scene's ECurve model (the editor's own root's, else the generated one's) - for saving or a test.
func scene_ecm() -> Dictionary:
	var M: GDScript = load(MECM_PATH)
	var r: Node3D = M.root_of(ed)
	return M.to_ecm(r) if r != null else {}


static func sample(c: Dictionary, per := 12) -> PackedVector3Array:
	return load("res://scripts/editor/mesh/curve/curve_meshes.gd").sample(c, per)


static func _own(spec: Dictionary, xf: Transform3D, out: Dictionary) -> void:
	load("res://scripts/editor/mesh/curve/curve_meshes.gd")._own(spec, xf, out)


static func _fresh(_p: Variant = null) -> bool:
	return false


func add_curve(_c: Dictionary) -> int:
	return -1
