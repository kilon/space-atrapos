extends VBoxContainer
## Morpheas's Tools > Layers (rewritten 2026-12-10 - the quad-only ECurves, design external/reports/ecurve_quads §4.2,
## §9.1): layers are collections. The open scene is an ECurve model (morpheas_ecm.gd: layers - Node3Ds, meta "ec_layer" -
## of ECurve objects - MeshInstance3Ds, meta "eco"); this is its tree, the top layer first:
##   a layer's row: its eye and lock, its name, its weight (a slider on the row: 0..1 - the layer blends the ones under
##   it toward its own objects, matched by id with the same cage, like shape keys - ec_model.gd blend; one undo step a
##   drag, the selection kept), its booleans (∪ positives, − negatives - red when one can't take part) and how many
##   objects it holds;
##   an object's row under it: its eye and lock, its name, its state (column 1, a drop-down: Neutral, Positive -
##   unioned with the layer's other positives - or Negative - cut from them; red, with why, when it can't take part: an
##   open object), its level (L0..L4) and "edited" when it differs from what its look made (a recipe override).
## Click a row to select (Ctrl / Shift: more) - the same selection as the view's (a layer row: its objects); drag
## objects between layers (their place in the world kept) and layers to reorder them; double-click or F2 renames. Each
## row has a right-click menu (the only one left in the editor): a layer's - select its objects, rename, hide / show,
## solo, duplicate, merge into the layer below, delete with its objects, new layer; an object's - a new layer of the
## selection, move to a layer, hide / show, duplicate, delete, revert to generated, select its edges, rename (entries of
## scripts/editor/ecurve/ec_actions.gd's places "layers_layer" / "layers_object" join them when it's there).
## Under the tree, the selection's properties: name, state, level (0-4), smooth, mirror X / Y / Z, bone (a rigged
## model), and a layer's part and pivot. A look not ported yet shows as a "Reference" layer of its meshes - shown, never
## edited. Every change is one of ECurves' undo steps (the scene's layers and objects before and after it); booleans and
## blends are worked out again on workers as you change them (morpheas_ecm.gd). A Layers tab built before this layout
## (its meta "layout_v") builds itself again. No class name: made by path (Morpheas._layers_tab).

const MECM := preload("res://scripts/editor/morpheas/morpheas_ecm.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const ACTIONS := "res://scripts/editor/ecurve/ec_actions.gd"
## This tab's layout: a tab built with an older one (or none) builds itself again.
const LAYOUT_V := 5
const STATES := ["Neutral", "Positive", "Negative"]
const STATE_ICONS := ["m_cv_ol_ecurve", "m_union", "m_difference"]
const RED := Color(1.0, 0.36, 0.32)
## How often the tree is checked against the scene (s).
const CHECK_EVERY := 0.25
## The weight sliders' column (px).
const SLIDER_W := 150
## A reference layer lists at most this many meshes.
const REF_ROWS := 200

# (members kept from the tab before 2026-12-10 - a live tab keeps its layout of members; unused ones marked)
var m: Node                      # Morpheas
var tree: Tree
var head: Label
var morph_row: HBoxContainer     # (unused)
var morph: HSlider               # (unused)
var morph_val: Label             # (unused)
var menu: PopupMenu
var _sig := ""
var _obj: Node3D                 # (unused)
var _menu_layer := ""            # (unused)
var _t_check := 0.0
var _jobs := {}                  # (unused)


func setup(host: Node) -> void:
	m = host
	add_to_group("live_settle")   # (LiveLink waits for the meshing workers before a hot reload)
	name = "Layers"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 4)
	_build()


## The tab's pieces (made again from nothing - a tab built with an older layout).
func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	set_meta("layout_v", LAYOUT_V)
	_sig = ""
	MECM.warm_table()   # (before Morpheas's first build works out its keys)
	custom_minimum_size.x = 380   # (name, eye, lock, then a state or a weight and a level: the Tools dock as wide as that)
	add_child(EditorIcons.tipped(UI.section("LAYERS"), EditorIcons.tip("Layers", "drag · double-click: focus · F2: rename · right-click", "The model's layers, the top one first, and the ECurve objects in each: eye, lock, name;\na layer's weight and booleans, an object's state (Neutral / Positive / Negative) and level.")))
	head = UI.label("", 14, NeonTheme.TEXT_DIM)
	head.name = "LayersHead"
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(head)
	tree = Tree.new()
	tree.name = "LayerTree"
	tree.hide_root = true
	tree.columns = 3
	tree.select_mode = Tree.SELECT_MULTI
	tree.focus_mode = Control.FOCUS_CLICK
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.custom_minimum_size.y = 200
	tree.add_theme_font_size_override("font_size", 14)
	tree.allow_rmb_select = true
	tree.set_column_expand(0, true)
	tree.set_column_expand(1, false)
	tree.set_column_custom_minimum_width(1, 92)   # (an object's state; a layer's weight slider over this and the next)
	tree.set_column_expand(2, false)
	tree.set_column_custom_minimum_width(2, 58)
	tree.button_clicked.connect(_on_button)
	tree.item_mouse_selected.connect(_on_mouse)
	tree.multi_selected.connect(_on_selected)
	tree.item_edited.connect(_on_edited)
	tree.item_activated.connect(_on_activated)
	tree.gui_input.connect(_on_tree_key)
	tree.set_drag_forwarding(_drag_data, _can_drop, _drop)
	add_child(tree)
	var bar := HBoxContainer.new()
	bar.name = "LayersBar"
	bar.add_theme_constant_override("separation", 4)
	var nl := Button.new()
	nl.name = "NewLayer"
	nl.focus_mode = Control.FOCUS_NONE
	nl.pressed.connect(func(): new_layer())
	bar.add_child(EditorIcons.small(nl, "add", EditorIcons.tip("New layer", "", "An empty layer over the selected one: new objects go into it.")))
	add_child(bar)
	var props := VBoxContainer.new()
	props.name = "LayerProps"
	props.add_theme_constant_override("separation", 4)
	add_child(props)
	menu = PopupMenu.new()
	menu.name = "LayerMenu"
	menu.add_theme_font_size_override("font_size", 14)
	menu.id_pressed.connect(_on_menu)
	add_child(menu)
	var sub := PopupMenu.new()
	sub.name = "MoveTo"
	sub.add_theme_font_size_override("font_size", 14)
	sub.id_pressed.connect(_on_move_to)
	menu.add_child(sub)
	_show()


# --- The scene ----------------------------------------------------------------------------------------

func _ed() -> Control:
	if m == null or not is_instance_valid(m) or m.model == null or not is_instance_valid(m.model.ed):
		return null
	return m.model.ed


## The scene's layers, the top one first.
func layer_nodes() -> Array:
	var ls := MECM.layers(_ed())
	ls.reverse()
	return ls


## The ECM's root (made - your own model, its "body" layer - when asked to).
func root(make := false) -> Node3D:
	var e := _ed()
	return MECM.ensure_root(e) if make else MECM.root_of(e)


## The rows as the tree shows them (tests, the docs): [{kind "layer" | "object", node, name, visible, locked, ...}].
func rows() -> Array:
	var out: Array = []
	var top := tree.get_root() if tree else null
	var it := top.get_first_child() if top else null
	while it:
		var d: Variant = it.get_metadata(0)
		if d is Dictionary:
			var r: Dictionary = (d as Dictionary).duplicate()
			r["text"] = it.get_text(0)
			r["badge"] = it.get_text(2) if it.get_text(2) != "" else it.get_suffix(0)
			r["state_text"] = it.get_text(1) if it.get_cell_mode(1) == TreeItem.CELL_MODE_RANGE else ""
			r["state"] = int(it.get_range(1)) if it.get_cell_mode(1) == TreeItem.CELL_MODE_RANGE else -1
			r["red"] = it.get_custom_color(1) == RED or it.get_custom_color(2) == RED or it.get_custom_color(0) == RED
			out.append(r)
		it = it.get_next_in_tree()
	return out


## Row of `node` (null: none shown).
func row_of(node: Node) -> TreeItem:
	var top := tree.get_root() if tree else null
	var it := top.get_first_child() if top else null
	while it:
		var d: Variant = it.get_metadata(0)
		if d is Dictionary and d.get("node") == node:
			return it
		it = it.get_next_in_tree()
	return null


# --- Keeping up ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if m == null or not is_instance_valid(m):
		return
	if int(get_meta("layout_v", 0)) != LAYOUT_V:
		_build()   # (a tab from before: made again as it is now)
		return
	var e := _ed()
	if e != null:
		MECM.poll(e)
	_t_check -= delta
	if _t_check <= 0.0:
		_t_check = CHECK_EVERY
		var sig := _scene_sig()
		if sig != _sig:
			_sig = sig
			_show()
		else:
			_sync_selection()
	_place_sliders()


## What the tree shows, as one string: the layers and objects, their names, eyes, locks, states, levels, edits,
## booleans' problems.
func _scene_sig() -> String:
	var e := _ed()
	if e == null:
		return ""
	var parts: Array = []
	var all: Array = []
	for ln in layer_nodes():
		all.append(ln)
		if not MECM.is_ref_layer(ln):
			all.append_array(MECM.tree_layers(ln))
	for ln in all:
		var li := MECM.info(ln)
		var b: Dictionary = ln.get_meta("ec_bool", {})
		parts.append([ln.get_instance_id(), str(li.get("name", "")), ln.visible, bool(li.get("locked", false)), b.hash(), bool(ln.get_meta("ec_folded", false)), ln.get_parent().get_instance_id(), ln.get_index()])
		var objs := MECM.objects(ln)
		if MECM.is_ref_layer(ln):
			parts.append(objs.size())
			continue
		for mi in objs:
			var o := MECM.eco(mi)
			parts.append([mi.get_instance_id(), str(o.get("name", "")), (mi as Node3D).visible, bool(o.get("locked", false)), int(o.get("state", 0)),
				int(o.get("level", 2)), _edited(mi), int(mi.get_meta("ec_hash", 0))])
	return str(hash(parts))


## Whether `mi` is edited (cached by its ECO and place: the comparison isn't free).
func _edited(mi: Node) -> bool:
	var k := [int(mi.get_meta("ec_hash", 0)), (mi as Node3D).transform, (mi as Node3D).visible, MECM.layer_of(mi).get_instance_id() if MECM.layer_of(mi) else 0]
	var c: Variant = mi.get_meta("ec_edited") if mi.has_meta("ec_edited") else null
	if c is Array and (c as Array).size() == 2 and c[0] == k:
		return bool(c[1])
	var v := MECM.edited(mi)
	mi.set_meta("ec_edited", [k, v])
	return v


## The tree built again from the scene (what was folded and selected kept).
func _show() -> void:
	if tree == null:
		return
	set_meta("filling", true)
	tree.clear()
	var top := tree.create_item()
	var e := _ed()
	var twins: Array = MECM.panel_twins(e)   # (ECurve objects Tab made of the code's parts: shown in "Made by code" where the parts were)
	var lns := layer_nodes().filter(func(l): return not MECM.panel_hidden(l) and not (MECM.is_ref_layer(l) and MECM.objects(l).is_empty() and not (l.has_meta(MECM.CODE_SRC) and not twins.is_empty())))
	var n_obj := 0
	var eye_on := EditorIcons.get_icon("visible")
	var eye_off := EditorIcons.get_icon("eye_off")
	var lock_on := EditorIcons.get_icon("lock")
	var lock_off := EditorIcons.get_icon("unlock")
	var sel: Array = e.selected_parts() if e else []
	for ln: Node3D in lns:
		n_obj += _layer_row(top, ln, sel)
	head.text = "" if lns.is_empty() else "%d layer%s · %d object%s" % [lns.size(), "" if lns.size() == 1 else "s", n_obj, "" if n_obj == 1 else "s"]
	set_meta("filling", false)
	remove_meta("sel_sig")
	_sync_selection()
	_place_sliders()
	_fill_props()


## Layer `ln`'s row under `top` (its sub-layers' rows, then its objects', under it): how many objects in all.
func _layer_row(top: TreeItem, ln: Node3D, sel: Array) -> int:
	var eye_on := EditorIcons.get_icon("visible")
	var eye_off := EditorIcons.get_icon("eye_off")
	var lock_on := EditorIcons.get_icon("lock")
	var lock_off := EditorIcons.get_icon("unlock")
	var li := MECM.info(ln)
	var ref := MECM.is_ref_layer(ln)
	var objs := MECM.objects(ln)
	var it := tree.create_item(top)
	var title := str(li.get("name", ln.name))
	if ref and m and m.get("model") and m.model.has_method("current_name") and m.model.current_name() != "":
		title = m.model.current_name()   # (the top layer: the asset's name)
	it.set_text(0, title)
	it.set_metadata(0, {"kind": "layer", "node": ln, "id": str(li.get("id", "")), "visible": ln.visible, "locked": bool(li.get("locked", false)), "reference": ref})
	it.set_icon(0, EditorIcons.get_icon("layers"))
	it.set_icon_max_width(0, 20)
	it.add_button(0, eye_on if ln.visible else eye_off, 0, false, "")
	it.add_button(0, lock_on if bool(li.get("locked", false)) else lock_off, 1, ref, "")
	it.set_selectable(1, false)
	it.set_selectable(2, false)
	var pos := 0
	var neg := 0
	var bad := false
	var all_objs: Array = objs if ref else MECM.unit_objects(ln)
	var n_all := objs.size()
	for q in ([] if ref else MECM.tree_layers(ln)):
		n_all += MECM.objects(q).size()
	for mi in ([] if ref else all_objs):
		var st := int(MECM.eco(mi).get("state", 0))
		pos += int(st == ECO.POSITIVE)
		neg += int(st == ECO.NEGATIVE)
		bad = bad or MECM.bool_problem(mi) != ""
	var badge := ("∪%d −%d · " % [pos, neg] if pos + neg > 0 else "") + str(n_all)
	it.set_suffix(0, badge)   # (beside the name: the weight slider is over columns 1-2)
	if bad:
		it.set_custom_color(0, RED)
	it.set_tooltip_text(2, "%d object%s%s" % [objs.size(), "" if objs.size() == 1 else "s", (", %d positive, %d negative%s" % [pos, neg, " - one can't take part" if bad else ""]) if pos + neg > 0 else ""])
	it.set_tooltip_text(0, EditorIcons.tip(str(li.get("name", ln.name)), "right-click", "A reference: what a look not ported yet draws - shown, not edited." if ref else "A layer: a collection of ECurve objects (and its sub-layers). Click: select it, its sub-layers and objects. Double-click: focus the view on it. Drag onto another layer: nest it."))
	if not ln.visible:
		it.set_custom_color(0, NeonTheme.TEXT_DIM)
	it.collapsed = bool(ln.get_meta("ec_folded", ref or MECM.parent_layer(ln) != null))   # (sub-layers folded at first)
	var subs: Array = [] if ref else MECM.sublayers(ln)
	subs.reverse()   # (the top one first, as the layers)
	for q in subs:
		_layer_row(it, q, sel)
	if ref:
		it.set_text(1, "reference")
		it.set_custom_color(1, NeonTheme.TEXT_DIM)
	if ref:
		if ln.has_meta(MECM.CODE_SRC):
			var tw: Array = MECM.panel_twins(_ed())
			objs = objs + tw
			objs.sort_custom(func(a, b): return _code_place(a)["order"] < _code_place(b)["order"])
			n_all += tw.size()
		_ref_groups(it, objs, sel)
		return n_all
	for i in objs.size():
		if ref and i >= REF_ROWS:
			var more := tree.create_item(it)
			more.set_text(0, "%d more" % (objs.size() - REF_ROWS))
			more.set_selectable(0, false)
			more.set_custom_color(0, NeonTheme.TEXT_DIM)
			break
		_object_row(it, objs[i], ref, sel)
	return n_all


## A group row folded or opened: kept for the next fill.
func _ref_fold(it: TreeItem) -> void:
	var d: Variant = it.get_metadata(0)
	if not (d is Dictionary) or bool(get_meta("filling", false)):
		return
	if d.get("kind") == "ref_group":
		var f: Dictionary = get_meta("ref_folded", {})
		f[d["path"]] = it.collapsed
		set_meta("ref_folded", f)
	elif d.get("kind") == "layer" and is_instance_valid(d.get("node")):
		(d["node"] as Node).set_meta("ec_folded", it.collapsed)   # (a layer's fold kept over the next fill)


## A reference layer's meshes in rows of their groups (ECM.group_path of each mesh's name: Fittings > Thrusters),
## every mesh in one; a group row is folded at first, its badge the count.
func _ref_groups(it: TreeItem, objs: Array, sel: Array) -> void:
	var ECMs: GDScript = load("res://scripts/world/ecurve/ec_model.gd")
	var rows := {}
	var folded: Dictionary = get_meta("ref_folded", {})
	if not tree.item_collapsed.is_connected(_ref_fold):
		tree.item_collapsed.connect(_ref_fold)
	for mi in objs:
		var gp: PackedStringArray = ECMs.group_path(str(_code_place(mi)["name"]))
		var at := it
		var path := ""
		for g in gp:
			path += "/" + g
			if not rows.has(path):
				var r := tree.create_item(at)
				r.set_text(0, g)
				r.set_icon(0, EditorIcons.get_icon("layers"))
				r.set_icon_max_width(0, 20)
				r.set_selectable(1, false)
				r.set_selectable(2, false)
				r.set_custom_color(0, NeonTheme.TEXT_DIM)
				r.set_metadata(0, {"kind": "ref_group", "path": path, "node": it.get_metadata(0).get("node"), "reference": true})
				r.collapsed = bool(folded.get(path, true))
				rows[path] = [r, 0]
			rows[path][1] += 1
			at = rows[path][0]
		_object_row(at, mi, MECM.is_reference(mi), sel)
	for path in rows:
		(rows[path][0] as TreeItem).set_suffix(0, str(rows[path][1]))


## A row's place in "Made by code": a plain piece's own, an ECurve object Tab made - the piece's it stands for.
func _code_place(mi: Node) -> Dictionary:
	if mi.has_meta(MECM.CODE_AT):
		return mi.get_meta(MECM.CODE_AT)
	return {"order": float(mi.get_meta(MECM.CODE_ORDER, 0.0)), "name": str(mi.name)}


func _object_row(parent: TreeItem, mi: Node, ref: bool, sel: Array) -> void:
	var o := MECM.eco(mi)
	var it := tree.create_item(parent)
	var nm := str(o.get("name", mi.name)) if not ref else str(mi.name)
	it.set_text(0, nm)
	it.set_metadata(0, {"kind": "object", "node": mi, "id": str(o.get("id", "")), "visible": (mi as Node3D).visible, "locked": bool(o.get("locked", false)), "reference": ref})
	var linked := not ref and _link_count(mi) > 1
	var mesh_obj: bool = not ref and MECM.MO().is_mesh(o)   # (a mesh object - morpheas_mesh_obj.gd: its own icon)
	it.set_icon(0, EditorIcons.get_icon("m_cv_ol_mesh" if ref else ("linked" if linked else ("m_cv_ol_meshobj" if mesh_obj else "m_cv_ol_ecurve"))))
	it.set_icon_max_width(0, 20)
	it.add_button(0, EditorIcons.get_icon("visible" if (mi as Node3D).visible else "eye_off"), 0, ref, "")
	it.add_button(0, EditorIcons.get_icon("lock" if bool(o.get("locked", false)) or ref else "unlock"), 1, ref, "")
	if ref:
		it.set_custom_color(0, NeonTheme.TEXT_DIM)
		it.set_selectable(1, false)
		it.set_selectable(2, false)
		it.set_tooltip_text(0, EditorIcons.tip(nm, "", "A reference mesh: shown, not edited."))
		return
	var st := int(o.get("state", 0))
	var why := MECM.bool_problem(mi)
	it.set_cell_mode(1, TreeItem.CELL_MODE_RANGE)
	it.set_text(1, ",".join(STATES))
	it.set_range_config(1, 0, 2, 1)
	it.set_range(1, st)
	it.set_editable(1, true)
	it.set_icon(1, EditorIcons.get_icon(STATE_ICONS[clampi(st, 0, 2)]))
	it.set_icon_max_width(1, 18)
	it.set_custom_color(1, RED if why != "" else NeonTheme.TEXT)
	it.set_tooltip_text(1, EditorIcons.tip("State: %s" % STATES[clampi(st, 0, 2)], "", ("Can't take part - %s." % why) if why != "" else "Neutral: as it is. Positive: unioned with the layer's other positives. Negative: cut from them."))
	var ed := _edited(mi)
	it.set_text(2, "L%d%s" % [int(o.get("level", 2)), " *" if ed else ""])
	it.set_text_alignment(2, HORIZONTAL_ALIGNMENT_RIGHT)
	it.set_custom_color(2, m.ACCENT if ed else NeonTheme.TEXT_DIM)
	it.set_tooltip_text(2, "Level %d: each face a %d x %d grid.%s" % [int(o.get("level", 2)), 1 << int(o.get("level", 2)), 1 << int(o.get("level", 2)), " Edited: it differs from what its look made (Revert to generated puts it back)." if ed else ""])
	it.set_tooltip_text(0, EditorIcons.tip(nm, "double-click: focus · F2: rename", "An ECurve object%s.%s" % [" made by its look" if str(o.get("gen", "")) != "" else " of yours",
		(" Linked: it shares its shape with %d other%s - edit one, they all change (Make single unlinks it)." % [_link_count(mi) - 1, "" if _link_count(mi) == 2 else "s"]) if linked else ""]))
	if not (mi as Node3D).visible or bool(o.get("locked", false)):
		it.set_custom_color(0, NeonTheme.TEXT_DIM)


# --- The selection: the view's -------------------------------------------------------------------------

## The tree's selection made the view's (a layer row: its objects; the layer the one new objects go into).
func _on_selected(_it: TreeItem, _col: int, _on: bool) -> void:
	if bool(get_meta("filling", false)) or bool(get_meta("syncing", false)) or bool(get_meta("apply_due", false)):
		return
	set_meta("apply_due", true)
	(func(): _apply_selection()).call_deferred()   # (once, after the click's whole change)


func _apply_selection() -> void:
	set_meta("apply_due", false)
	var e := _ed()
	if e == null or tree == null:
		return
	var objs: Array = []
	var rows: Array = []
	var it := tree.get_next_selected(null)
	while it:
		rows.append(it)
		it = tree.get_next_selected(it)
	set_meta("syncing", true)
	for r: TreeItem in rows:
		var d: Variant = r.get_metadata(0)
		if not d is Dictionary:
			continue
		if d["kind"] == "layer" and is_instance_valid(d.get("node")):
			e.model.set_meta("ec_active_layer", str((d["node"] as Node).name))
		if d["kind"] in ["layer", "ref_group"]:
			# (a layer picked: every sub-layer and object under it picked too - in the tree and the view)
			var q := r.get_first_child()
			while q != null and _under(q, r):
				q.select(0)
				var qd: Variant = q.get_metadata(0)
				if qd is Dictionary and qd["kind"] == "object" and is_instance_valid(qd.get("node")) and not qd["node"] in objs:
					objs.append(qd["node"])
				q = q.get_next_in_tree()
			if d["kind"] == "layer" and is_instance_valid(d.get("node")):
				for o in MECM.objects(d["node"]):   # (a reference layer's meshes past its rows)
					if not o in objs:
						objs.append(o)
				for sub in MECM.tree_layers(d["node"]):
					for o in MECM.objects(sub):
						if not o in objs:
							objs.append(o)
		elif is_instance_valid(d.get("node")) and not d["node"] in objs:
			objs.append(d["node"])
	if objs.is_empty():
		e.select_part(null)
	else:
		e.select_parts(objs)
	set_meta("syncing", false)
	set_meta("sel_sig", _sel_sig(e.selected_parts()))
	_fill_props()


## Whether row `q` is under row `r`.
static func _under(q: TreeItem, r: TreeItem) -> bool:
	var p := q.get_parent()
	while p != null:
		if p == r:
			return true
		p = p.get_parent()
	return false


static func _sel_sig(ps: Array) -> int:
	return hash(ps.map(func(p): return p.get_instance_id() if is_instance_valid(p) else 0))


## The view's selection shown on the tree (its rows lit; nothing changed when it's the same).
func _sync_selection() -> void:
	var e := _ed()
	if e == null or tree == null:
		return
	var sel: Array = e.selected_parts()
	var s := _sel_sig(sel)
	if has_meta("sel_sig") and int(get_meta("sel_sig")) == s:
		return
	set_meta("sel_sig", s)
	set_meta("syncing", true)
	if not tree.item_collapsed.is_connected(_ref_fold):
		tree.item_collapsed.connect(_ref_fold)
	var top := tree.get_root()
	var it := top.get_first_child() if top else null
	var first: TreeItem = null
	while it:
		var d: Variant = it.get_metadata(0)
		if d is Dictionary and d["kind"] == "object":
			if d["node"] in sel:
				it.select(0)
				# every folder holding it opened (and kept open - _ref_fold), so the picked row shows
				var up := it.get_parent()
				while up and up != top:
					if up.collapsed:
						up.collapsed = false
					up = up.get_parent()
				if first == null:
					first = it
			else:
				it.deselect(0)
		elif d is Dictionary:
			it.deselect(0)
		it = it.get_next_in_tree()
	set_meta("syncing", false)
	if first:
		tree.scroll_to_item(first)
	_fill_props()


## The rows picked: [layer nodes], [object nodes].
func picked() -> Array:
	var ls: Array = []
	var os: Array = []
	var it := tree.get_next_selected(null) if tree else null
	while it:
		var d: Variant = it.get_metadata(0)
		if d is Dictionary and is_instance_valid(d.get("node")):
			(ls if d["kind"] == "layer" else os).append(d["node"])
		it = tree.get_next_selected(it)
	var e := _ed()
	if e:
		for q in e.selected_parts():
			if MECM.is_object(q) and not q in os:
				os.append(q)
	return [ls, os]


## The objects selected (eco nodes, the active one last).
func selected_objects() -> Array:
	var e := _ed()
	return e.selected_parts().filter(func(q): return MECM.is_object(q)) if e else []


# --- Undo: the scene's layers and objects before and after a change -----------------------------------

## The layers and objects as they are now (nodes, their records, places, order) - put back by _restore.
func _state() -> Array:
	var r := root()
	if r == null:
		return []
	var out: Array = []
	for ln in MECM.tree_layers(r):   # (parents before their sub-layers)
		var objs: Array = []
		for mi in MECM.objects(ln):
			objs.append([mi, MECM.eco(mi), (mi as Node3D).transform, str(mi.name)])
		out.append([ln, MECM.info(ln), (ln as Node3D).transform, objs, ln.get_parent()])
	return [r, out]


## The scene put back as `st` said (layers and objects that weren't in it taken out - kept for a redo).
func _restore(st: Array) -> void:
	if st.is_empty() or not is_instance_valid(st[0]):
		return
	var r: Node3D = st[0]
	var keep := {}
	for L: Array in st[1]:
		keep[L[0]] = true
		for O: Array in L[3]:
			keep[O[0]] = true
	var now := MECM.tree_layers(r)
	now.reverse()   # (sub-layers before their parents)
	for ln in now:
		for mi in MECM.objects(ln):
			if not keep.has(mi):
				ln.remove_child(mi)
		if not keep.has(ln):
			ln.get_parent().remove_child(ln)
	var at := {}   # (each parent's next place for a layer)
	for L: Array in st[1]:
		var ln: Node3D = L[0]
		var p: Node = L[4] if L.size() > 4 and is_instance_valid(L[4]) else r
		if ln.get_parent() != p:
			if ln.get_parent():
				ln.get_parent().remove_child(ln)
			p.add_child(ln)
			ln.owner = r.owner if r.owner else r
		var i: int = at.get(p, 0)
		at[p] = i + 1
		p.move_child(ln, i)
		ln.transform = L[2]
		ln.set_meta(MECM.LAYER_META, (L[1] as Dictionary).duplicate(true))   # (whole: a key the change added - a weight - goes)
		MECM.set_layer_info(ln, {})
		ln.remove_meta("ec_bool_sig")
		var j := 0
		for O: Array in L[3]:
			var mi: MeshInstance3D = O[0]
			if mi.get_parent() != ln:
				if mi.get_parent():
					mi.get_parent().remove_child(mi)
				ln.add_child(mi)
				mi.owner = ln.owner
			ln.move_child(mi, j)
			mi.transform = O[2]
			if MECM.eco(mi) != O[1]:
				MECM.set_eco(mi, O[1])
			else:
				MECM._follow(mi, O[1])
			if str(mi.name) != str(O[3]):
				mi.name = str(O[3])
			j += 1
	_after_change()


## A change as one undo step: `change` does it (on the scene's nodes); its before and after kept.
func _change(title: String, change: Callable) -> void:
	var e := _ed()
	if e == null or root() == null:
		return
	var before := _state()
	change.call()
	var after := _state()
	var nodes: Array = []
	for st in [before, after]:
		for L: Array in st[1]:
			nodes.append(L[0])
			for O: Array in L[3]:
				nodes.append(O[0])
	e._push(title, _restore.bind(before), _restore.bind(after), nodes)
	_after_change()


func _after_change() -> void:
	var e := _ed()
	_sig = ""
	if e:
		MECM.check(e)
		e._fill_parts()
		if e.view:
			e.view.request()
		e.dirty = true


# --- What you do with them ------------------------------------------------------------------------------

## Node `n`'s eye (a layer or an object).
func set_shown(n: Node3D, on: bool) -> void:
	if n == null or MECM.is_reference(n):
		return
	_change("%s %s" % ["Show" if on else "Hide", n.name], func():
		if MECM.is_layer(n):
			MECM.set_layer_info(n, {"visible": on})
		else:
			MECM.set_eco(n, MECM.with(MECM.eco(n), {"hidden": not on})))


## Node `n`'s lock (a layer or an object): locked - nothing in it can be picked.
func set_locked(n: Node3D, on: bool) -> void:
	if n == null or MECM.is_ref_layer(n) or MECM.is_reference(n):
		return
	_change("%s %s" % ["Lock" if on else "Unlock", n.name], func():
		if MECM.is_layer(n):
			MECM.set_layer_info(n, {"locked": on})
		else:
			MECM.set_eco(n, MECM.with(MECM.eco(n), {"locked": on})))


## A layer or an object renamed.
func rename(n: Node3D, to: String) -> void:
	to = to.strip_edges()
	if n == null or to == "" or MECM.is_ref_layer(n):
		return
	_change("Rename %s" % n.name, func():
		if MECM.is_layer(n):
			MECM.set_layer_info(n, {"name": to})
		else:
			MECM.set_eco(n, MECM.with(MECM.eco(n), {"name": to})))


## Objects `objs`' state (0 neutral, 1 positive, 2 negative) - one undo step.
func set_state(objs: Array, st: int) -> void:
	objs = objs.filter(func(q): return MECM.is_object(q) and int(MECM.eco(q).get("state", 0)) != st)
	if objs.is_empty():
		return
	_change("State: %s" % STATES[clampi(st, 0, 2)], func():
		for q in objs:
			MECM.set_eco(q, MECM.with(MECM.eco(q), {"state": clampi(st, 0, 2)})))


## Objects `objs`' properties `changes` (level, smooth, mirror, bone, name...) - one undo step.
func set_props(objs: Array, changes: Dictionary, title := "Properties") -> void:
	objs = objs.filter(func(q): return MECM.is_object(q))
	if objs.is_empty():
		return
	_change(title, func():
		for q in objs:
			MECM.set_eco(q, MECM.with(MECM.eco(q), changes)))


## Mirror axis `k` (0 X, 1 Y, 2 Z) turned on or off on `objs` - one undo step. An object mirrors across its own origin
## (its pivot); a generated part's origin is the model's (its cage made in the model's space), so the first axis turned
## on moves the origin to the middle of the object's cage first (the shape stays where it is - Blender's Origin to
## Geometry): the mirror goes across the object's middle, where the gizmo stands, on every axis.
func set_mirror(objs: Array, k: int, on: bool) -> void:
	objs = objs.filter(func(q): return MECM.is_object(q))
	if objs.is_empty():
		return
	_change("Mirror %s" % "XYZ"[k], func():
		for q: Node3D in objs:
			var o: Dictionary = MECM.eco(q)
			var bits := int(o.get("mirror", 0))
			var nb := (bits | (1 << k)) if on else (bits & ~(1 << k))
			if nb == bits:
				continue
			var o2: Dictionary = MECM.with(o, {"mirror": nb})
			if bits == 0:
				var c := cage_centre(o)
				if c.length() > 1e-5:
					o2 = ECO.moved(o2, Transform3D(Basis(), -c))
					q.transform.origin = q.transform * c
			MECM.set_eco(q, o2))


## The middle of ECO `o`'s cage (its points' box), in the object's space.
static func cage_centre(o: Dictionary) -> Vector3:
	var p: PackedVector3Array = o.get("p", PackedVector3Array())
	if p.is_empty():
		return Vector3.ZERO
	var bb := AABB(p[0], Vector3.ZERO)
	for v in p:
		bb = bb.expand(v)
	return bb.get_center()


## Layer `ln`'s record `changes` (part, pivot) - one undo step.
func set_layer_props(ln: Node3D, changes: Dictionary, title := "Layer") -> void:
	if not MECM.is_layer(ln) or MECM.is_ref_layer(ln):
		return
	_change(title, func(): MECM.set_layer_info(ln, changes))


## Layer `ln`'s weight (0..1) - one undo step.
func set_weight(ln: Node3D, w: float) -> void:
	if not MECM.is_layer(ln) or MECM.is_ref_layer(ln):
		return
	var v := clampf(w, 0.0, 1.0)
	_change("Layer weight", func(): MECM.set_layer_info(ln, {"weight": v}))


## Layer `ln`'s weight shown as it's dragged (no undo step: the drag's end makes one).
func preview_weight(ln: Node3D, w: float) -> void:
	if not MECM.is_layer(ln):
		return
	MECM.set_layer_info(ln, {"weight": clampf(w, 0.0, 1.0)})
	var e := _ed()
	if e:
		MECM.check(e)
		e.dirty = true


## Objects `objs` moved into layer `to` (at `index` among its objects; -1 the end), each where it was in the world -
## one undo step.
func move_objects(objs: Array, to: Node3D, index := -1) -> void:
	objs = objs.filter(func(q): return MECM.is_object(q))
	if objs.is_empty() or not MECM.is_layer(to) or MECM.is_ref_layer(to):
		return
	_change("Move to %s" % to.name, func():
		var at := index
		for q: Node3D in objs:
			var gx := q.global_transform if q.is_inside_tree() else (MECM.layer_of(q) as Node3D).transform * q.transform
			var from := q.get_parent()
			if from == to and at >= 0 and q.get_index() < at:
				at -= 1
			from.remove_child(q)
			to.add_child(q)
			q.owner = to.owner
			if at >= 0:
				to.move_child(q, mini(at, to.get_child_count() - 1))
				at += 1
			if q.is_inside_tree():
				q.global_transform = gx
			else:
				q.transform = to.transform.affine_inverse() * gx)


## Layer `ln` moved to place `index` of the stack (0 the bottom) - one undo step.
func move_layer(ln: Node3D, index: int) -> void:
	var r := root()
	if r == null or not MECM.is_layer(ln):
		return
	var p := ln.get_parent()   # (among its siblings: the top layers, or its parent's sub-layers)
	var lns: Array = p.get_children().filter(func(c): return MECM.is_layer(c))
	var to_child: int = lns[clampi(index, 0, lns.size() - 1)].get_index()
	if to_child == ln.get_index():
		return
	_change("Move layer %s" % ln.name, func(): p.move_child(ln, to_child))


## Layer `ln` put into layer `into` (null: the top) as its sub-layer, at place `index` of its layers (0 the bottom; past
## the end: on top), where it is in the world kept - one undo step.
func nest_layer(ln: Node3D, into: Node3D, index := 1 << 20) -> void:
	var r := root()
	if r == null or not MECM.is_layer(ln) or MECM.is_ref_layer(ln) or ln == into:
		return
	var p: Node3D = into if into != null else r
	if into != null and (MECM.is_ref_layer(into) or ln.is_ancestor_of(into)):
		return
	_change("Nest layer %s" % ln.name, func():
		var gx := ln.global_transform if ln.is_inside_tree() else (ln.get_parent() as Node3D).transform * ln.transform
		ln.get_parent().remove_child(ln)
		p.add_child(ln)
		ln.owner = r.owner if r.owner else r
		if ln.is_inside_tree():
			ln.global_transform = gx
		var lns: Array = p.get_children().filter(func(c): return MECM.is_layer(c) and not MECM.is_ref_layer(c))
		var tgt: Node = lns[clampi(index, 0, lns.size() - 1)]
		p.move_child(ln, tgt.get_index())
		var li := MECM.info(ln)
		if into != null:
			li["parent"] = str(MECM.info(into).get("id", ""))
		else:
			li.erase("parent")
		ln.set_meta(MECM.LAYER_META, li)
		MECM.set_layer_info(ln, {}))


## A new empty sub-layer of layer `ln` (on top of its sub-layers) - one undo step. Its node.
func new_sub_layer(ln: Node3D) -> Node3D:
	if not MECM.is_layer(ln) or MECM.is_ref_layer(ln):
		return null
	return new_layer(null, "", ln)


## A new empty layer (over `over`, else the selected objects' layer, else at the top) - one undo step. Its node.
func new_layer(over: Node3D = null, title := "", parent: Node3D = null) -> Node3D:
	var r := root(true)
	if r == null:
		return null
	if over == null and parent == null:
		var so := selected_objects()
		over = MECM.layer_of(so.back()) if not so.is_empty() else null
	var ids := {}
	for ln in MECM.tree_layers(root()):
		ids[str(MECM.info(ln).get("id", ""))] = true
	var n := 1
	while ids.has("layer#%d" % n):
		n += 1
	var made: Array = []
	_change("New layer", func():
		var ln := MECM.add_layer(r, ECM.layer("layer#%d" % n, title if title != "" else "Layer %d" % n, [], {"parent": str(MECM.info(parent).get("id", ""))} if parent != null else {}))
		if parent != null and ln.get_parent() != parent:
			ln.get_parent().remove_child(ln)
			parent.add_child(ln)
			ln.owner = r.owner if r.owner else r
		if over != null and over.get_parent() == ln.get_parent():
			ln.get_parent().move_child(ln, over.get_index() + 1)
		made.append(ln))
	var e := _ed()
	if e and not made.is_empty():
		e.model.set_meta("ec_active_layer", str((made[0] as Node).name))
	return made[0] if not made.is_empty() else null


## A new layer of the selected objects (moved into it, in place) - one undo step.
func new_layer_from(objs: Array) -> Node3D:
	objs = objs.filter(func(q): return MECM.is_object(q))
	if objs.is_empty():
		return null
	var r := root()
	var ids := {}
	for ln in MECM.tree_layers(root()):
		ids[str(MECM.info(ln).get("id", ""))] = true
	var n := 1
	while ids.has("layer#%d" % n):
		n += 1
	var made: Array = []
	var over := MECM.layer_of(objs.back())
	_change("New layer from the selection", func():
		var ln := MECM.add_layer(r, ECM.layer("layer#%d" % n, "Layer %d" % n))
		if over != null and over.get_parent() == r:
			r.move_child(ln, over.get_index() + 1)
		for q: Node3D in objs:
			var gx := (MECM.layer_of(q) as Node3D).transform * q.transform
			q.get_parent().remove_child(q)
			ln.add_child(q)
			q.owner = ln.owner
			q.transform = ln.transform.affine_inverse() * gx
		made.append(ln))
	return made[0] if not made.is_empty() else null


## Objects taken away - one undo step.
func delete_objects(objs: Array) -> void:
	objs = objs.filter(func(q): return MECM.is_object(q))
	if objs.is_empty():
		return
	var e := _ed()
	_change("Delete %d object%s" % [objs.size(), "" if objs.size() == 1 else "s"], func():
		if e:
			e.select_part(null)
		for q in objs:
			q.get_parent().remove_child(q))


## A layer taken away with its objects - one undo step.
func delete_layer(ln: Node3D) -> void:
	if not MECM.is_layer(ln) or MECM.is_ref_layer(ln):
		return
	var e := _ed()
	_change("Delete layer %s" % ln.name, func():
		if e:
			e.select_part(null)
		ln.get_parent().remove_child(ln))


## A copy of each object (in its own layer, a new id) - one undo step; the copies selected.
func duplicate_objects(objs: Array, linked := false) -> Array:
	objs = objs.filter(func(q): return MECM.is_object(q))
	var made: Array = []
	if objs.is_empty():
		return made
	_change("Linked duplicate" if linked else "Duplicate", func():
		for q: Node3D in objs:
			var o := MECM.object_record(q)
			o["id"] = _free_id(str(o.get("id", "object")))
			o["gen"] = ""
			if linked:
				var lk := str(MECM.eco(q).get("link", ""))
				if lk == "":
					lk = "link_%s_%d" % [str(MECM.eco(q).get("id", "object")).get_file(), randi() % 100000]
					MECM.set_eco(q, MECM.with(MECM.eco(q), {"link": lk}))
				o["link"] = lk
			else:
				o.erase("link")
			made.append(MECM.add_object(q.get_parent(), o)))
	var e := _ed()
	if e:
		e.select_parts(made)
	return made


## Objects made single (Blender's Make Single User): out of their link group, keeping the shape they have - one undo step.
func unlink(objs: Array) -> void:
	objs = objs.filter(func(q): return MECM.is_object(q) and str(MECM.eco(q).get("link", "")) != "")
	if objs.is_empty():
		return
	_change("Make single", func():
		for q in objs:
			var o: Dictionary = MECM.with(MECM.eco(q), {})
			o.erase("link")
			MECM.set_eco(q, o))


## How many objects share `mi`'s shape (its link group's size; 1 - not linked).
func _link_count(mi: Node) -> int:
	var lk := str(MECM.eco(mi).get("link", ""))
	if lk == "":
		return 1
	var memo: Array = get_meta("link_memo", [-1, {}])
	if int(memo[0]) != Engine.get_process_frames():   # (worked out once a frame: a tree fill asks for every row)
		memo = [Engine.get_process_frames(), MECM.link_groups(root())]
		set_meta("link_memo", memo)
	var g: Array = (memo[1] as Dictionary).get(lk, [])
	return maxi(1, g.size())


## A copy of a layer and its objects (new ids), over it - one undo step.
func duplicate_layer(ln: Node3D) -> Node3D:
	if not MECM.is_layer(ln) or MECM.is_ref_layer(ln):
		return null
	var r := root()
	var made: Array = []
	_change("Duplicate layer %s" % ln.name, func():
		var l := MECM.layer_record(ln)
		var ids := {}
		for x in MECM.tree_layers(r):
			ids[str(MECM.info(x).get("id", ""))] = true
		var lid := str(l.get("id", "layer"))
		var k := 2
		while ids.has("%s.%d" % [lid, k]):
			k += 1
		l["id"] = "%s.%d" % [lid, k]
		l["name"] = "%s %d" % [str(l.get("name", lid)), k]
		var objs: Array = l["objects"]
		l["objects"] = []
		var nl := MECM.add_layer(r, l)
		if nl.get_parent() == ln.get_parent():
			nl.get_parent().move_child(nl, ln.get_index() + 1)
		for o: Dictionary in objs:
			o["id"] = _free_id(str(o.get("id", "object")))
			o["gen"] = ""
			MECM.add_object(nl, o)
		made.append(nl))
	return made[0] if not made.is_empty() else null


## Layer `ln`'s objects moved into the layer under it (in place), the layer gone - one undo step.
func merge_down(ln: Node3D) -> void:
	var r := root()
	if r == null or not MECM.is_layer(ln) or MECM.is_ref_layer(ln):
		return
	var below := _below(ln)
	if below == null:
		return
	_change("Merge %s into %s" % [ln.name, below.name], func():
		for q: Node3D in MECM.objects(ln) + MECM.sublayers(ln):
			var gx := ln.transform * q.transform
			ln.remove_child(q)
			below.add_child(q)
			q.owner = below.owner
			q.transform = below.transform.affine_inverse() * gx
		ln.get_parent().remove_child(ln))


## Layer `ln` alone shown (every other hidden) - again: every layer shown. One undo step.
func solo(ln: Node3D) -> void:
	var r := root()
	if r == null or not MECM.is_layer(ln):
		return
	var others: Array = (r.get_children().filter(func(c): return MECM.is_ref_layer(c)) + MECM.tree_layers(r)).filter(func(c): return c != ln and not c.is_ancestor_of(ln) and not ln.is_ancestor_of(c))
	var alone: bool = ln.visible and others.all(func(c): return not (c as Node3D).visible)
	_change("Solo %s" % ln.name, func():
		MECM.set_layer_info(ln, {"visible": true})
		for a in MECM.tree_layers(r).filter(func(c): return c.is_ancestor_of(ln)):
			MECM.set_layer_info(a, {"visible": true})
		for c in others:
			MECM.set_layer_info(c, {"visible": alone}))


## Objects put back as their look made them (their overrides dropped: cage, place, state, level; one moved to a layer
## of yours goes home) - one undo step. How many.
func revert(objs: Array) -> int:
	var r := root()
	var todo: Array = []
	for q in objs:
		if not MECM.is_object(q):
			continue
		var g := MECM.generated_now(q)
		if not g.is_empty():
			todo.append([q, g])
	if todo.is_empty():
		var e0 := _ed()
		if e0:
			e0._say("Nothing to revert: %s." % ("not made by its look" if objs.all(func(q): return MECM.generated(r, str(MECM.eco(q).get("id", ""))).is_empty()) else "as generated already"))
		return 0
	_change("Revert to generated", func():
		for t: Array in todo:
			var q: MeshInstance3D = t[0]
			var g: Dictionary = t[1]
			var home := MECM.generated_home(r, str(g.get("id", "")))
			var gl := MECM.generated_layer(r, str(MECM.info(home).get("id", ""))) if home else {}
			if home != null and q.get_parent() != home:
				q.get_parent().remove_child(q)
				home.add_child(q)
				q.owner = home.owner
			var lx: Transform3D = (gl.get("xf", Transform3D.IDENTITY) as Transform3D) if not gl.is_empty() else Transform3D.IDENTITY
			q.transform = (q.get_parent() as Node3D).transform.affine_inverse() * lx * (g.get("xf", Transform3D.IDENTITY) as Transform3D)
			MECM.set_eco(q, g))
	return todo.size()


## Object `mi`'s edges selected: Edit mode on it, edge select.
func select_edges(mi: Node) -> void:
	var e := _ed()
	if e == null or not MECM.is_object(mi):
		return
	e.select_parts([mi])
	var ct: Object = e.get("curve_tools")
	if ct == null:
		return
	if ct.has_method("set_edit_mode"):
		ct.call("set_edit_mode", true)
	if ct.has_method("set_ec_kind"):
		ct.call("set_ec_kind", 1)
	elif "ec_kind" in ct:
		ct.set("ec_kind", 1)


## Select a layer's objects.
func select_layer(ln: Node3D) -> void:
	var e := _ed()
	if e == null:
		return
	var objs := MECM.objects(ln)
	for q in MECM.tree_layers(ln):   # (and its sub-layers')
		objs.append_array(MECM.objects(q))
	e.model.set_meta("ec_active_layer", str(ln.name))
	if objs.is_empty():
		e.select_part(null)
	else:
		e.select_parts(objs)


func _free_id(base: String) -> String:
	var r := root()
	var have := {}
	if r:
		for ln in MECM.tree_layers(r):
			for q in MECM.objects(ln):
				have[str(MECM.eco(q).get("id", ""))] = true
	var stem := base
	var dot := base.rfind(".")
	if dot > 0 and base.substr(dot + 1).is_valid_int():
		stem = base.substr(0, dot)
	var k := 2
	while have.has("%s.%d" % [stem, k]):
		k += 1
	return "%s.%d" % [stem, k]


# --- The tree's own input -------------------------------------------------------------------------------

func _on_button(it: TreeItem, _col: int, id: int, mb: int) -> void:
	if mb != MOUSE_BUTTON_LEFT:
		return
	var d: Variant = it.get_metadata(0)
	if not d is Dictionary or not is_instance_valid(d.get("node")):
		return
	if id == 0:
		set_shown(d["node"], not bool(d["visible"]))
	elif id == 1:
		set_locked(d["node"], not bool(d["locked"]))


## The state drop-down (column 1) or a rename (column 0) typed in.
func _on_edited() -> void:
	var it := tree.get_edited()
	var col := tree.get_edited_column()
	if it == null:
		return
	var d: Variant = it.get_metadata(0)
	if not d is Dictionary or not is_instance_valid(d.get("node")):
		return
	if col == 1 and d["kind"] == "object":
		var objs: Array = [d["node"]]
		for q in selected_objects():
			if not q in objs and d["node"] in selected_objects():
				objs.append(q)   # (a selection: each takes the state)
		set_state(objs, int(it.get_range(1)))
	elif col == 0:
		it.set_editable(0, false)
		rename(d["node"], it.get_text(0))


## A double-click on a row: the view focused on it - an object, or a layer's (a group's) objects with every
## sub-layer's, framed. (F2 renames.)
func _on_activated() -> void:
	var it := tree.get_selected()
	if it == null:
		return
	_keep_fold(it, it.collapsed)
	var nodes: Array = []
	var d: Variant = it.get_metadata(0)
	if d is Dictionary and d["kind"] == "object" and is_instance_valid(d.get("node")):
		nodes.append(d["node"])
	var q := it.get_first_child()
	while q != null and _under(q, it):
		var qd: Variant = q.get_metadata(0)
		if qd is Dictionary and qd["kind"] == "object" and is_instance_valid(qd.get("node")):
			nodes.append(qd["node"])
		q = q.get_next_in_tree()
	if d is Dictionary and d["kind"] == "layer" and is_instance_valid(d.get("node")):
		for o in MECM.objects(d["node"]):
			if not o in nodes:
				nodes.append(o)
	focus_on(nodes)


## A double-click folds or opens a row too (the Tree's own): put it back as it was - the arrow folds, a double-click
## focuses. (`was` - the row's fold when the double-click came: the Tree may fold it before or after.)
func _keep_fold(it: TreeItem, was: bool) -> void:
	await get_tree().process_frame
	if it == null or not is_instance_valid(tree) or it.get_tree() != tree:
		return
	if it.get_child_count() > 0:
		it.collapsed = was if it.collapsed != was else not was


## The view framed on `nodes` (their meshes' bounds in the world).
func focus_on(nodes: Array) -> void:
	var e := _ed()
	if e == null or e.get("view") == null:
		return
	var box := AABB()
	var got := false
	for n in nodes:
		if n is VisualInstance3D and (n as Node3D).is_inside_tree():
			var b: AABB = (n as Node3D).global_transform * (n as VisualInstance3D).get_aabb()
			box = b if not got else box.merge(b)
			got = true
	if got:
		e.view.frame(box.grow(maxf(0.02, box.get_longest_axis_size() * 0.05)))


func _start_rename(it: TreeItem) -> void:
	var d: Variant = it.get_metadata(0)
	if not d is Dictionary or bool(d.get("reference", false)):
		return
	it.set_editable(0, true)
	tree.set_selected(it, 0)
	tree.edit_selected(true)


## F2 (ECurves' rename - ct_panel.rename_selected forwards here): the selected row renamed.
func rename_selected() -> void:
	var it := tree.get_selected() if tree else null
	if it == null:
		var so := selected_objects()
		it = row_of(so.back()) if not so.is_empty() else null
	if it:
		_start_rename(it)


func _on_tree_key(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if Keybinds.pressed(ev, "ec_rename"):   # (F2 - yours to rebind)
			rename_selected()
			tree.accept_event()
		elif Keybinds.pressed(ev, "ec_delete"):   # (X / Delete)
			var pk := picked()
			if not (pk[1] as Array).is_empty():
				delete_objects(pk[1])
			elif not (pk[0] as Array).is_empty():
				delete_layer(pk[0][0])
			tree.accept_event()


## A right-click: the row's menu (a layer's or an object's).
func _on_mouse(at: Vector2, mb: int) -> void:
	if mb != MOUSE_BUTTON_RIGHT:
		return
	var it := tree.get_item_at_position(at)
	if it == null:
		return
	var d: Variant = it.get_metadata(0)
	if not d is Dictionary or not is_instance_valid(d.get("node")):
		return
	if d["kind"] == "object" and not d["node"] in selected_objects():
		var e := _ed()
		if e:
			e.select_parts([d["node"]])
	var pm := menu_for(d["node"])
	pm.position = Vector2i(tree.get_screen_position() + at)
	pm.reset_size()
	pm.popup()


## The context a menu entry gets.
func _ctx(n: Node) -> Dictionary:
	var objs := selected_objects() if MECM.is_object(n) else []
	if MECM.is_object(n) and not n in objs:
		objs = [n]
	return {"layers": self, "ed": _ed(), "layer": n if MECM.is_layer(n) else MECM.layer_of(n), "objects": objs, "node": n}


## The menus' entries (design §4.6's format): [id, label, icon, keybind action, callable(ctx), enabled(ctx), place].
func actions() -> Array:
	var out: Array = [
		["ec_layer_select", "Select its objects", "select", "", func(c): select_layer(c["layer"]), func(c): return not MECM.objects(c["layer"]).is_empty(), "layers_layer"],
		["ec_layer_rename", "Rename", "rename", "", func(c): _start_rename(row_of(c["layer"])), func(c): return not MECM.is_ref_layer(c["layer"]), "layers_layer"],
		["ec_layer_hide", "Hide / show", "visible", "", func(c): set_shown(c["layer"], not (c["layer"] as Node3D).visible), func(c): return true, "layers_layer"],
		["ec_layer_solo", "Solo", "visible", "", func(c): solo(c["layer"]), func(c): return true, "layers_layer"],
		["ec_layer_duplicate", "Duplicate", "duplicate", "", func(c): duplicate_layer(c["layer"]), func(c): return not MECM.is_ref_layer(c["layer"]), "layers_layer"],
		["ec_layer_merge_down", "Merge into the layer below", "down", "", func(c): merge_down(c["layer"]), func(c): return _below(c["layer"]) != null, "layers_layer"],
		["ec_layer_delete", "Delete (with its objects)", "delete", "", func(c): delete_layer(c["layer"]), func(c): return not MECM.is_ref_layer(c["layer"]), "layers_layer"],
		["ec_layer_new", "New layer", "add", "", func(c): new_layer(c["layer"] if not MECM.is_ref_layer(c["layer"]) else null), func(c): return true, "layers_layer"],
		["ec_layer_new_sub", "New sub-layer", "add", "", func(c): new_sub_layer(c["layer"]), func(c): return not MECM.is_ref_layer(c["layer"]), "layers_layer"],
		["ec_obj_new_layer", "New layer from the selection", "layers", "", func(c): new_layer_from(c["objects"]), func(c): return not (c["objects"] as Array).is_empty(), "layers_object"],
		["ec_obj_move_to", "Move to layer", "forward", "", func(_c): pass, func(c): return MECM.tree_layers(root()).size() > 1, "layers_object"],
		["ec_obj_hide", "Hide / show", "visible", "", func(c): toggle_objects(c["objects"]), func(c): return true, "layers_object"],
		["ec_obj_duplicate", "Duplicate", "duplicate", "", func(c): duplicate_objects(c["objects"]), func(c): return true, "layers_object"],
		["ec_obj_duplicate_linked", "Linked duplicate", "linked", "", func(c): duplicate_objects(c["objects"], true), func(c): return true, "layers_object"],
		["ec_obj_unlink", "Make single (unlink)", "duplicate", "", func(c): unlink(c["objects"]), func(c): return (c["objects"] as Array).any(func(q): return _link_count(q) > 1), "layers_object"],
		["ec_obj_delete", "Delete", "delete", "", func(c): delete_objects(c["objects"]), func(c): return true, "layers_object"],
		["ec_obj_revert", "Revert to generated", "m_revert", "", func(c): revert(c["objects"]), func(c): return (c["objects"] as Array).any(func(q): return _edited(q)), "layers_object"],
		["ec_obj_edges", "Select its edges", "m_edge", "", func(c): select_edges(c["node"]), func(c): return true, "layers_object"],
		["ec_obj_rename", "Rename", "rename", "", func(c): _start_rename(row_of(c["node"])), func(c): return true, "layers_object"],
	]
	# (the action registry's own entries for these places - track E's - join them, by id)
	if ResourceLoader.exists(ACTIONS):
		var A: Script = load(ACTIONS)
		if A != null and A.can_instantiate() and A.has_method("for_place"):
			var have := {}
			for a in out:
				have[str(a[0])] = true
			for place in ["layers_layer", "layers_object"]:
				var got: Variant = A.call("for_place", place)
				if got is Array:
					for a in got:
						if a is Array and (a as Array).size() >= 7 and not have.has(str(a[0])):
							have[str(a[0])] = true
							out.append(a)
	return out


## Objects' eyes turned (each the other way) - one undo step.
func toggle_objects(objs: Array) -> void:
	objs = objs.filter(func(q): return MECM.is_object(q))
	if objs.is_empty():
		return
	_change("Hide / show", func():
		for q: Node3D in objs:
			MECM.set_eco(q, MECM.with(MECM.eco(q), {"hidden": q.visible})))


static func _has_place(p: Variant, place: String) -> bool:
	if p is Array or p is PackedStringArray:
		return place in Array(p)
	return place in str(p).split(",")


func _below(ln: Node3D) -> Node3D:
	var r := root()
	if r == null or not MECM.is_layer(ln):
		return null
	var lns: Array = ln.get_parent().get_children().filter(func(c): return MECM.is_layer(c) and not MECM.is_ref_layer(c))
	var i := lns.find(ln)
	return lns[i - 1] if i > 0 else null


## The right-click menu of row node `n` (a layer or an object), filled: its entries, the disabled ones greyed.
func menu_for(n: Node) -> PopupMenu:
	var place := "layers_layer" if MECM.is_layer(n) else "layers_object"
	var c := _ctx(n)
	menu.clear()
	var sub := menu.get_node("MoveTo") as PopupMenu
	sub.clear()
	var acts := actions().filter(func(a): return _has_place(a[6], place))
	set_meta("menu_acts", acts)
	set_meta("menu_ctx", c)
	for i in acts.size():
		var a: Array = acts[i]
		var ok: bool = false
		if a[5] is Callable:
			ok = (a[5] as Callable).call(c) == true   # (a lambda that forgot its `return` gives null: off, not a crash)
		if MECM.is_reference(n) or MECM.is_ref_layer(c["layer"]):
			ok = ok and str(a[0]) in ["ec_layer_select", "ec_layer_hide", "ec_layer_solo", "ec_layer_new"]
		var ic: Texture2D = EditorIcons.get_icon(str(a[2]))
		if str(a[0]) == "ec_obj_move_to":
			var lns: Array = []
			for t in layer_nodes().filter(func(l): return not MECM.is_ref_layer(l)):
				lns.append(t)
				var subs := MECM.tree_layers(t)
				lns.append_array(subs)
			set_meta("move_targets", lns)
			for k in lns.size():
				var depth := 0
				var q: Node = MECM.parent_layer(lns[k])
				while q != null:
					depth += 1
					q = MECM.parent_layer(q)
				sub.add_item("    ".repeat(depth) + str(MECM.info(lns[k]).get("name", lns[k].name)), k)
				sub.set_item_disabled(k, lns[k] == c["layer"])
			menu.add_submenu_node_item(str(a[1]), sub, i)
			menu.set_item_disabled(menu.get_item_count() - 1, not ok)
			continue
		if ic:
			menu.add_icon_item(ic, str(a[1]), i)
		else:
			menu.add_item(str(a[1]), i)
		menu.set_item_disabled(menu.get_item_count() - 1, not ok)
	return menu


func _on_menu(id: int) -> void:
	var acts: Array = get_meta("menu_acts", [])
	if id < 0 or id >= acts.size():
		return
	var a: Array = acts[id]
	if a[4] is Callable:
		(a[4] as Callable).call(get_meta("menu_ctx", {}))


func _on_move_to(k: int) -> void:
	var lns: Array = get_meta("move_targets", [])
	var c: Dictionary = get_meta("menu_ctx", {})
	if k >= 0 and k < lns.size() and is_instance_valid(lns[k]):
		move_objects(c.get("objects", []), lns[k])


# --- Drag and drop: objects between layers, layers in the stack -------------------------------------------

func _drag_data(at: Vector2) -> Variant:
	var it := tree.get_item_at_position(at)
	if it == null:
		return null
	var d: Variant = it.get_metadata(0)
	if not d is Dictionary or bool(d.get("reference", false)) or not is_instance_valid(d.get("node")):
		return null
	var lb := UI.label(it.get_text(0), 14, NeonTheme.TEXT)
	set_drag_preview(lb)
	if d["kind"] == "layer":
		return {"kind": "layers", "node": d["node"]}
	var objs := selected_objects()
	if not d["node"] in objs:
		objs = [d["node"]]
	return {"kind": "objects", "nodes": objs}


func _can_drop(at: Vector2, data: Variant) -> bool:
	if not data is Dictionary or not str(data.get("kind", "")) in ["layers", "objects"]:
		return false
	tree.drop_mode_flags = Tree.DROP_MODE_INBETWEEN | Tree.DROP_MODE_ON_ITEM   # (a layer onto a layer: nested in it)
	var it := tree.get_item_at_position(at)
	if it == null:
		return true
	var d: Variant = it.get_metadata(0)
	return d is Dictionary and not bool(d.get("reference", false))


func _drop(at: Vector2, data: Variant) -> void:
	var it := tree.get_item_at_position(at)
	var sec := tree.get_drop_section_at_position(at)
	var d: Variant = it.get_metadata(0) if it else null
	if data["kind"] == "objects":
		var target: Node3D = null
		var index := -1
		if d is Dictionary:
			if d["kind"] == "layer":
				target = d["node"]
			else:
				target = MECM.layer_of(d["node"])
				index = (d["node"] as Node).get_index() + (1 if sec > 0 else 0)
		if target == null:
			var lns := layer_nodes().filter(func(l): return not MECM.is_ref_layer(l))
			target = lns[0] if not lns.is_empty() else null
		if target != null:
			move_objects(data["nodes"], target, index)
		return
	# a layer: onto a layer - nested in it; between rows - beside that row's layer (in its parent; the tree shows the top
	# first: above a row puts it over that layer)
	var ln: Node3D = data["node"]
	if not d is Dictionary:
		nest_layer(ln, null)
		return
	var over: Node3D = d["node"] if d["kind"] == "layer" else MECM.layer_of(d["node"])
	if over == null or over == ln or ln.is_ancestor_of(over):
		return
	if sec == 0 and d["kind"] == "layer":
		nest_layer(ln, over)
		return
	var p := MECM.parent_layer(over)
	var sibs: Array = over.get_parent().get_children().filter(func(c): return MECM.is_layer(c) and not MECM.is_ref_layer(c))
	var to: int = sibs.find(over) + (1 if sec < 0 else 0)   # (above it: over it in the stack)
	if ln.get_parent() == over.get_parent():
		var j := sibs.find(ln)
		if j < to:
			to -= 1
		move_layer(ln, to)
	else:
		nest_layer(ln, p, to)


# --- Each layer's weight: a slider on its row ------------------------------------------------------------

func _sliders() -> Control:
	var o := tree.get_node_or_null("WeightSliders") as Control
	if o == null:
		o = Control.new()
		o.name = "WeightSliders"
		o.mouse_filter = Control.MOUSE_FILTER_IGNORE
		o.clip_contents = true
		tree.add_child(o)
	return o


func _slider_row(o: Control, ln: Node3D) -> HBoxContainer:
	for c in o.get_children():
		if c is HBoxContainer and c.get_meta("layer") == ln and not c.is_queued_for_deletion():
			return c
	var row := HBoxContainer.new()
	row.name = ("W_%d" % ln.get_instance_id())
	row.set_meta("layer", ln)
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := HSlider.new()
	s.name = "Weight"
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = 1.0
	s.focus_mode = Control.FOCUS_NONE
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.tooltip_text = EditorIcons.tip("Weight - %s" % ln.name, "drag", "How much of this layer is in the final shape: 0 none, 1 all of it. Its objects blend the same\nobjects (by id, the same cage) in the layers under it toward their own shape, like shape keys.")
	s.value_changed.connect(_on_weight.bind(ln, s))
	s.drag_started.connect(_on_weight_drag.bind(ln, s))
	s.drag_ended.connect(_on_weight_drop.bind(ln, s))
	row.add_child(s)
	var lb := UI.label("1.00", 14, NeonTheme.TEXT)
	lb.name = "Val"
	lb.custom_minimum_size.x = 36
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(lb)
	o.add_child(row)
	return row


## Layer `ln`'s slider (null: none - a reference layer, not shown).
func weight_slider(ln: Node) -> HSlider:
	var o := tree.get_node_or_null("WeightSliders") if tree else null
	if o == null:
		return null
	for c in o.get_children():
		if c.get_meta("layer") == ln and not c.is_queued_for_deletion():
			return c.get_node("Weight") as HSlider
	return null


## The sliders put on their rows (every frame: the list scrolls), showing their layers' weights (not one being dragged).
func _place_sliders() -> void:
	if tree == null:
		return
	var o := _sliders()
	o.position = Vector2.ZERO
	o.size = tree.size
	var rows_at := {}
	var top := tree.get_root()
	var todo: Array = [top] if top else []
	while not todo.is_empty():   # (the layer rows shown: a sub-layer's when its parents are open)
		var p: TreeItem = todo.pop_back()
		var it := p.get_first_child()
		while it:
			var d: Variant = it.get_metadata(0)
			if d is Dictionary and d["kind"] == "layer" and not bool(d.get("reference", false)) and is_instance_valid(d["node"]):
				rows_at[d["node"]] = it
				if not it.collapsed:
					todo.append(it)
			it = it.get_next()
	for c in o.get_children():
		if not rows_at.has(c.get_meta("layer")):
			o.remove_child(c)
			c.queue_free()
	var scroll := tree.get_scroll()
	for ln in rows_at:
		var row := _slider_row(o, ln)
		var rect: Rect2 = tree.get_item_area_rect(rows_at[ln], 1).merge(tree.get_item_area_rect(rows_at[ln], 2))
		rect.position -= scroll
		var h := row.get_combined_minimum_size().y
		row.size = Vector2(maxf(rect.size.x - 8.0, 40.0), h)
		row.position = Vector2(rect.position.x + 4.0, rect.position.y + (rect.size.y - h) * 0.5)
		row.visible = rect.size.x > 0.0
		var s := row.get_node("Weight") as HSlider
		if not s.get_meta("dragging", false):
			var w := ECM.weight_of(MECM.info(ln))
			if absf(s.value - w) > 0.0001:
				s.set_value_no_signal(w)
			(row.get_node("Val") as Label).text = "%.2f" % w


func _on_weight(v: float, ln: Node3D, s: HSlider) -> void:
	var lb := s.get_parent().get_node_or_null("Val") as Label
	if lb:
		lb.text = "%.2f" % v
	if not s.get_meta("dragging", false) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_on_weight_drag(ln, s)   # (a click on the track: the drag that follows it one change with it)
	if s.get_meta("dragging", false):
		preview_weight(ln, v)
	else:
		set_weight(ln, v)   # (the wheel: a step each)


func _on_weight_drag(ln: Node3D, s: HSlider) -> void:
	if s.get_meta("dragging", false):
		return
	s.set_meta("dragging", true)
	s.set_meta("from", ECM.weight_of(MECM.info(ln)))
	s.set_meta("sel", _ed().selected_parts() if _ed() else [])


func _on_weight_drop(_changed: bool, ln: Node3D, s: HSlider) -> void:
	if not s.get_meta("dragging", false):
		return
	s.set_meta("dragging", false)
	var from := float(s.get_meta("from", s.value))
	if absf(from - s.value) > 0.0005:
		preview_weight(ln, from)   # (back as it was: the step does it)
		set_weight(ln, s.value)
	var e := _ed()
	var was: Array = s.get_meta("sel", [])
	if e and not was.is_empty() and was.all(func(q): return is_instance_valid(q)):
		e.select_parts(was)   # (the selection kept)


# --- The selection's properties ---------------------------------------------------------------------------

## The box under the tree: the selected objects' name, state, level, smooth, mirror, bone - or the selected layer's
## name, part and pivot (none selected: empty).
func _fill_props() -> void:
	var box := get_node_or_null("LayerProps") as VBoxContainer
	if box == null:
		return
	var objs := selected_objects()
	var pk := picked()
	var ln: Node3D = pk[0][0] if (pk[1] as Array).is_empty() and not (pk[0] as Array).is_empty() else null
	var sig := hash([objs.map(func(q): return [q.get_instance_id(), MECM.eco(q).hash()]), ln.get_instance_id() if ln else 0, MECM.info(ln).hash() if ln else 0])
	if int(box.get_meta("sig", 0)) == sig and box.get_child_count() > 0:
		return
	box.set_meta("sig", sig)
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	if objs.is_empty() and ln == null:
		return
	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)
	var lab := func(t: String) -> void:
		var l := UI.label(t, 14, NeonTheme.TEXT_DIM)
		grid.add_child(l)
	if ln != null and objs.is_empty():
		var li := MECM.info(ln)
		lab.call("Layer")
		var nm := LineEdit.new()
		nm.name = "Name"
		nm.text = str(li.get("name", ln.name))
		nm.add_theme_font_size_override("font_size", 14)
		nm.text_submitted.connect(func(t): rename(ln, t))
		nm.focus_exited.connect(func(): if nm.text != str(MECM.info(ln).get("name", "")): rename(ln, nm.text))
		grid.add_child(nm)
		lab.call("Part")
		var pt := LineEdit.new()
		pt.name = "Part"
		pt.text = str(li.get("part", ""))
		pt.add_theme_font_size_override("font_size", 14)
		pt.text_submitted.connect(func(t): set_layer_props(ln, {"part": t.strip_edges()}, "Layer part"))
		grid.add_child(pt)
		var pv: Dictionary = li.get("pivot", {}) if li.get("pivot") is Dictionary else {}
		var at: Vector3 = pv.get("at", Vector3.ZERO) if pv.get("at") is Vector3 else Vector3.ZERO
		lab.call("Pivot")
		var row := HBoxContainer.new()
		row.name = "Pivot"
		for k in 3:
			var sb := SpinBox.new()
			sb.step = 0.01
			sb.min_value = -10000
			sb.max_value = 10000
			sb.value = at[k]
			sb.custom_minimum_size.x = 64
			sb.get_line_edit().add_theme_font_size_override("font_size", 14)
			sb.value_changed.connect(func(v):
				var p2: Dictionary = (MECM.info(ln).get("pivot", {}) as Dictionary).duplicate() if MECM.info(ln).get("pivot") is Dictionary else {}
				var a2: Vector3 = p2.get("at", Vector3.ZERO) if p2.get("at") is Vector3 else Vector3.ZERO
				a2[k] = v
				p2["at"] = a2
				set_layer_props(ln, {"pivot": p2}, "Layer pivot"))
			row.add_child(sb)
		grid.add_child(row)
		_tip_grid(grid)
		return
	var o := MECM.eco(objs.back())
	var many := objs.size() > 1
	lab.call("Name")
	var nm2 := LineEdit.new()
	nm2.name = "Name"
	nm2.text = str(o.get("name", "")) if not many else ""
	nm2.placeholder_text = "%d objects" % objs.size() if many else ""
	nm2.editable = not many
	nm2.add_theme_font_size_override("font_size", 14)
	nm2.text_submitted.connect(func(t): rename(objs.back(), t))
	grid.add_child(nm2)
	lab.call("State")
	var so := OptionButton.new()
	so.name = "State"
	so.add_theme_font_size_override("font_size", 14)
	for i in STATES.size():
		so.add_icon_item(EditorIcons.get_icon(STATE_ICONS[i]), STATES[i], i)
	so.select(clampi(int(o.get("state", 0)), 0, 2))
	so.item_selected.connect(func(i): set_state(selected_objects(), i))
	var why := MECM.bool_problem(objs.back())
	if why != "":
		so.add_theme_color_override("font_color", RED)
		so.tooltip_text = EditorIcons.tip("Can't take part", "", why)
	grid.add_child(so)
	lab.call("Level")
	var lv := HBoxContainer.new()
	lv.name = "Level"
	var sl := HSlider.new()
	sl.name = "Slider"
	sl.min_value = 0
	sl.max_value = ECO.MAX_LEVEL
	sl.step = 1
	sl.value = int(o.get("level", 2))
	sl.custom_minimum_size.x = 90
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.focus_mode = Control.FOCUS_NONE
	var lvv := UI.label(str(int(o.get("level", 2))), 14, NeonTheme.TEXT)
	sl.value_changed.connect(func(v): lvv.text = str(int(v)))
	sl.drag_ended.connect(func(_c): set_props(selected_objects(), {"level": int(sl.value)}, "Level"))
	lv.add_child(sl)
	lv.add_child(lvv)
	grid.add_child(lv)
	lab.call("Smooth")
	var sm := CheckBox.new()
	sm.name = "Smooth"
	sm.button_pressed = bool(o.get("smooth", false))
	sm.focus_mode = Control.FOCUS_NONE
	sm.toggled.connect(func(on): set_props(selected_objects(), {"smooth": on}, "Smooth"))
	grid.add_child(sm)
	lab.call("Mirror")
	var mr := HBoxContainer.new()
	mr.name = "Mirror"
	var bits := int(o.get("mirror", 0))
	for k in 3:
		var b := Button.new()
		b.name = "XYZ"[k]
		b.text = "XYZ"[k]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		b.button_pressed = (bits & (1 << k)) != 0
		b.toggled.connect(func(on): set_mirror(selected_objects(), k, on))
		mr.add_child(b)
	grid.add_child(mr)
	var rigged: bool = not (_root_ecm().get("rig", {}) as Dictionary).is_empty() or objs.any(func(q): return str(MECM.eco(q).get("bone", "")) != "")
	if rigged:
		lab.call("Bone")
		var bn := LineEdit.new()
		bn.name = "Bone"
		bn.text = str(o.get("bone", ""))
		bn.add_theme_font_size_override("font_size", 14)
		bn.text_submitted.connect(func(t): set_props(selected_objects(), {"bone": t.strip_edges()}, "Bone"))
		grid.add_child(bn)
	_tip_grid(grid)


## The properties under the layers: what each is, on its name and on its field (the user, 2026-12-17: "none of those
## elements have any tooltip").
const PROP_TIPS := {
	"Layer": ["Layer name", "The layer's name, as the list shows it. Enter: renamed."],
	"Part": ["Part", "The ship or asset part this layer is - what moves, swaps or is hidden as one (a door, a leg, a wing). Enter: set."],
	"Pivot": ["Pivot", "The point the layer turns about, X Y Z in metres - a door's hinge, a leg's joint."],
	"Name": ["Name", "The ECurve object's name, as the list shows it. Enter: renamed (one object picked)."],
	"State": ["State", "How the object takes part in its layer: Neutral - drawn as it is; Positive - added to the layer's other objects; Negative - cut out of them (booleans)."],
	"Level": ["Level", "Subdivision: each quad face drawn as a 2^level grid - 0 the cage's own faces (flat, fastest), higher smoother and heavier. Let go: set."],
	"Smooth": ["Smooth", "On: the surface shaded smooth across its faces; off: each face lit on its own except where the edges are curves."],
	"Mirror": ["Mirror", "X, Y, Z: the object mirrored across that axis of its own - what you edit on one side is made on the other too."],
	"Bone": ["Bone", "The bone of the character's skeleton this object moves with. Enter: set."],
}


func _tip_grid(grid: GridContainer) -> void:
	var kids := grid.get_children()
	for i in range(0, kids.size() - 1, 2):
		var l := kids[i] as Label
		if l == null or not PROP_TIPS.has(l.text):
			continue
		var t: Array = PROP_TIPS[l.text]
		var tip := EditorIcons.tip(str(t[0]), "", str(t[1]))
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.tooltip_text = tip
		var c := kids[i + 1] as Control
		if c.tooltip_text == "":
			c.tooltip_text = tip
		for q in c.get_children():   # (the level's slider, the mirror's X Y Z)
			if q is Control and (q as Control).tooltip_text == "":
				(q as Control).tooltip_text = tip if not (q is Button) else EditorIcons.tip("Mirror " + (q as Button).text, "", "The object mirrored across its own %s axis." % (q as Button).text)


func _root_ecm() -> Dictionary:
	var r := root()
	return r.get_meta(MECM.ROOT_META, {}) if r else {}


# --- Live -------------------------------------------------------------------------------------------------

## (Tests) Meshing or booleans being worked out.
func busy() -> bool:
	return MECM.busy(_ed())


## (LiveLink, before a hot reload) The meshing workers finished first.
func live_settle() -> void:
	MECM.settle(_ed())


func _exit_tree() -> void:
	MECM.drop(_ed())   # (let go, waited for as they finish - settle() here waited on the main thread a mesh job may need: a hang)
