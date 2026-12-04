class_name MorpheasCurves
extends RefCounted
## A part's shape curves (AssetParts' cage) edited in the view: a generated part (or one on its own) picked, Tab - its
## Edit mode - opens them, drawn only then: guides on its skin - rings round it, lines along it, following its shape -
## their points dragged (click, Shift+click more;
## drag one: the picked ones move with it) and the part's skin follows them smoothly - its topology and materials as
## they were, its seams held. Tab again (or Done) closes them; Reset puts its curves back at rest. The curves are the
## part's values ("<part>.curves": the asset's knobs - remade as you drag - or a part on its own's), each drag one
## undo step. Its nodes carry meta "asset_cage" (MorpheasView, MorpheasParts: the cage in each one's space).

const PICK_PX := 14.0
const LIVE_S := 0.12      # (how often a drag rebuilds the asset, at most)

var m: Node               # Morpheas
var on := false
var id := ""              # the part's id ("wings#L")
var own: Node3D = null    # a part on its own (else: the generator's part `id`)
var picked := {}          # point index -> true
var _off := PackedFloat32Array()
var _cage := {}           # the cage, the scene's space (its frame there)
var _mark: MeshInstance3D
var _bar: PanelContainer
var _drag := false
var _moved := false
var _press_at := Vector2.ZERO
var _grab := Vector3.ZERO
var _start := PackedFloat32Array()
var _sent := 0
var _sig := 0
var _adapter := ""


func setup(morpheas: Node) -> void:
	m = morpheas


func _ed() -> Control:
	return m.model.ed if m and m.model else null


func key() -> String:
	return id + "." + AssetParts.CAGE_KEY


## Tab: the picked part's shape curves opened (true - they were, or closed: they were open).
func toggle() -> bool:
	if on:
		close()
		return true
	var ed := _ed()
	if ed == null or ed.part == null or not is_instance_valid(ed.part):
		return false
	return open(ed.part)


func open(node: Node) -> bool:
	if not node is Node3D or not node.has_meta("asset_part") or not node.has_meta("asset_cage"):
		return false
	id = str(node.get_meta("asset_part"))
	own = node if node.has_meta("asset_ref") else null
	_adapter = str(m.adapter.get("id", ""))
	on = true
	picked = {}
	_off = _values()
	_cage = {}
	_sig = 0
	_make_bar()
	_mode_ui(true)
	m._say("%s's shape curves: drag their points (Shift+click picks more) - Tab when done" % _label())
	return true


func close() -> void:
	on = false
	_drag = false
	if _mark and is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null
	if _bar and is_instance_valid(_bar):
		_bar.queue_free()
	_bar = null
	var ed := _ed()
	if ed:
		_mode_ui(false)
		ed.view.request()


## ECurves' Object / Edit switch showing this Edit mode (its own: the mesh's and the ECurve objects').
func _mode_ui(editing: bool) -> void:
	var ed := _ed()
	var b: Variant = ed.get("_mode_btn") if ed else null
	if b == null or not is_instance_valid(b):
		return
	if not editing:
		ed._sync_ec_mode()
	elif b is OptionButton:
		(b as OptionButton).select(1)
	else:
		(b as BaseButton).set_pressed_no_signal(true)


func _label() -> String:
	var s: Variant = m.prop_script
	if own:
		var ref: Dictionary = own.get_meta("asset_ref")
		s = load(str(ref["source"])) if ResourceLoader.exists(str(ref["source"])) else null
	return AssetParts.label_of(AssetParts.of(s), id) if s is Script else id


## The part's nodes now (a rebuild makes the generator's again).
func _nodes() -> Array:
	if own:
		return [own] if is_instance_valid(own) and own.is_inside_tree() else []
	var out: Array = []
	for p in m.view.parts:
		var n: Variant = p.get("node")
		if n is Node3D and is_instance_valid(n) and (n as Node).is_inside_tree() and str((n as Node).get_meta("asset_part", "")) == id and (n as Node).has_meta("asset_cage"):
			out.append(n)
	return out


func _values() -> PackedFloat32Array:
	var vals: Dictionary = (own.get_meta("asset_ref") as Dictionary)["params"] if own else m.params
	return AssetParts.cage_of(vals, id)


## The curves set to `off` (the part made again with them).
func _put(off: PackedFloat32Array, live := false) -> void:
	_off = off
	var v: Array = Array(off) if not AssetParts.cage_of({key(): Array(off)}, id).is_empty() else []
	if own:
		if is_instance_valid(own):
			m.parts.set_prop(own, key(), v, false)
	elif live:
		m.params[key()] = v
		m.request_build(0.0)
	else:
		m._on_param_edited(key(), v)
	_sig = 0


## One undo step: the curves from `a` to `b`.
func _commit(a: PackedFloat32Array, b: PackedFloat32Array) -> void:
	var ed := _ed()
	ed._do("Shape curves", func(): _put(b), func(): _put(a))
	(ed._undo.back() as Dictionary)["base"] = false   # (kept through the rebuilds it makes: it's the knobs', not the parts')


func reset() -> void:
	if not _off.is_empty():
		_commit(_off.duplicate(), PackedFloat32Array())


# --- The frame: kept up, drawn -------------------------------------------------------------------

## (Morpheas's frame) Closed when another part is picked or the asset changes; drawn when anything moved.
func poll() -> void:
	if not on:
		return
	var ed := _ed()
	if ed == null or str(m.adapter.get("id", "")) != _adapter or (own != null and not is_instance_valid(own)):
		close()
		return
	if ed.mode == "edit" or ed.curve_tools.ec_edit:
		close()   # (ECurves' own Edit mode taken up)
		return
	var p: Variant = ed.part
	if p != null and is_instance_valid(p) and p is Node and str((p as Node).get_meta("asset_part", "")) != id:
		close()
		return
	var ns := _nodes()
	if not ns.is_empty():
		var n: Node3D = ns[0]
		var c: Dictionary = (n.get_meta("asset_cage") as Dictionary).duplicate()
		c["frame"] = n.global_transform * (c["frame"] as Transform3D)
		_cage = c
	if not _drag:
		_off = _values()   # (as the knobs have them: an undo, a reset, a reroll)
	var b: Variant = ed.get("_mode_btn")
	if b is OptionButton and is_instance_valid(b) and (b as OptionButton).selected != 1:
		_mode_ui(true)   # (a rebuild showed Object mode: still this part's Edit mode)
	_draw()


func points() -> PackedVector3Array:
	if _cage.is_empty():
		return PackedVector3Array()
	return AssetParts.cage_points(_cage, _off)


func _draw() -> void:
	var ed := _ed()
	var pts := points()
	var sig := hash([pts, picked.keys(), ed.view.cam.global_transform if ed else Transform3D()])
	if sig == _sig:
		return
	_sig = sig
	if pts.is_empty():
		return
	if _mark == null or not is_instance_valid(_mark):
		_mark = MeshInstance3D.new()
		_mark.name = "ShapeCurves"
		_mark.mesh = ImmediateMesh.new()
		_mark.material_override = MorpheasView.studio_materials()[3]
		_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.view.vp.add_child(_mark)
	var im := _mark.mesh as ImmediateMesh
	im.clear_surfaces()
	# (the guides on the part's skin: its cuts' outlines round it, lines along it through their points - its shape)
	var gp := AssetParts.guide_points(_cage, _off)
	var GZ := AssetParts.GZ
	var GA := AssetParts.GA
	var line := Color(0.35, 0.9, 1.0, 0.95)
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var any := false
	for seg: PackedVector3Array in AssetParts.ring_points(_cage, _off):
		for v in seg:
			im.surface_set_color(line)
			im.surface_add_vertex(v)
			any = true
	if gp.size() == GZ * GA:
		for ia in range(0, GA, 4):
			for iz in GZ - 1:
				var a := gp[iz * GA + ia]
				var b := gp[(iz + 1) * GA + ia]
				if is_nan(a.x) or is_nan(b.x):
					continue   # (a gap in the part: not bridged)
				for v in [a, b]:
					im.surface_set_color(Color(line, 0.6))
					im.surface_add_vertex(v)
					any = true
	if not any:
		im.surface_set_color(line)
		im.surface_add_vertex(Vector3.ZERO)
		im.surface_add_vertex(Vector3.ZERO)
	im.surface_end()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var cam: Camera3D = ed.view.cam
	for i in pts.size():   # (its points: a diamond each, the picked ones gold)
		if is_nan(pts[i].x):
			continue
		var s := 0.006 * cam.global_position.distance_to(pts[i]) * (1.5 if picked.has(i) else 1.0)
		var c := Color(1.0, 0.8, 0.25) if picked.has(i) else Color(0.85, 0.97, 1.0)
		var ax := [Vector3.RIGHT * s, Vector3.UP * s, Vector3.BACK * s]
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					for v in [pts[i] + ax[0] * sx, pts[i] + ax[1] * sy, pts[i] + ax[2] * sz]:
						im.surface_set_color(c)
						im.surface_add_vertex(v)
	im.surface_end()
	ed.view.request()


# --- The mouse -----------------------------------------------------------------------------------

## The point under `at` (the view's pixels): its index, -1 none.
func pick(at: Vector2) -> int:
	var ed := _ed()
	var pts := points()
	var best := -1
	var bd := PICK_PX
	for i in pts.size():
		if is_nan(pts[i].x) or not ed.view.cam.is_position_in_frustum(pts[i]):
			continue
		var d: float = (ed.view.project(pts[i]) as Vector2).distance_to(at)
		if d < bd:
			bd = d
			best = i
	return best


## (MorpheasView's input, first) A point picked, dragged; anything else - ECurves'.
func view_input(e: InputEvent) -> bool:
	if not on:
		return false
	var mb := e as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			var i := pick(mb.position)
			if i < 0:
				return false
			if mb.shift_pressed:
				if picked.has(i):
					picked.erase(i)
				else:
					picked[i] = true
			elif not picked.has(i):
				picked = {i: true}
			_drag = picked.has(i)
			_moved = false
			_press_at = mb.position
			_grab = points()[i]
			_start = _off.duplicate()
			_sig = 0
			return true
		if not _drag:
			return false
		_drag = false
		if _moved:
			var b := _off.duplicate()
			_off = _start
			_commit(_start, b)
		return true
	var mm := e as InputEventMouseMotion
	if mm and _drag:
		if not _moved and mm.position.distance_to(_press_at) < 3.0:
			return true
		_moved = true
		drag_to(mm.position)
		return true
	return false


## The picked points moved as the grabbed one follows the mouse at `at` (in the plane through it facing you).
func drag_to(at: Vector2) -> void:
	var ed := _ed()
	var ray: Array = ed.view.ray(at)
	var nrm: Vector3 = -ed.view.cam.global_transform.basis.z
	var hit: Variant = Plane(nrm, _grab).intersects_ray(ray[0], ray[1])
	if hit == null:
		return
	move_by((hit as Vector3) - _grab)


## The picked points moved by `d` (the scene's space) from where the drag began.
func move_by(d: Vector3) -> void:
	var off := _start.duplicate()
	for i: int in picked.keys():
		off = AssetParts.cage_drag(_cage, off, i, d)
	_off = off
	_sig = 0
	if own == null and Time.get_ticks_msec() - _sent > int(LIVE_S * 1000.0) and m._task < 0:
		_sent = Time.get_ticks_msec()
		_put(off, true)   # (the asset made again as you drag)
	_draw()


# --- Its bar --------------------------------------------------------------------------------------

func _make_bar() -> void:
	var ed := _ed()
	if _bar and is_instance_valid(_bar):
		_bar.queue_free()
	_bar = PanelContainer.new()
	_bar.name = "ShapeCurvesBar"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var lb := Label.new()
	lb.text = "Shape curves: %s" % _label()
	lb.add_theme_font_size_override("font_size", 14)
	row.add_child(lb)
	for b: Array in [["Reset", "Every point of its curves back where it was: the part as its properties make it.", reset], ["Done", "Back to Object mode (Tab).", close]]:
		var bt := Button.new()
		bt.text = str(b[0])
		bt.focus_mode = Control.FOCUS_NONE
		bt.add_theme_font_size_override("font_size", 14)
		bt.tooltip_text = EditorIcons.tip(str(b[0]), "", str(b[1]))
		bt.pressed.connect(b[2])
		row.add_child(bt)
	_bar.add_child(row)
	ed.view.add_child(_bar)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 8)
