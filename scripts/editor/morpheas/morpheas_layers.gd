extends VBoxContainer
## Morpheas's Tools > Layers (since 2026-12-09 - it replaces the recipe's steps): the selected object's layers. An
## object is one of the generator's parts (or an object of your own); its layers, top first:
##   the ECurve objects made from it (Convert to ECurve object - the base layer's right-click menu: a copy of the part
##   made an ECurve object, MorpheasModel.make_editable), each a layer of its own, in the order you drag them to;
##   the base layer - the part as the code makes it (always there, at the bottom to start with).
## The top layer that's on (its eye) is what shows: turn it off and the next one on below shows. With two or more on
## the morph slider mixes them - 0 the bottom one on, 1 the top one: the bottom one's mesh moved toward each one above
## it (every point to its nearest point on that layer's surface - LayerMorph, worked out on a worker; the slider then
## just weighs blend shapes, at once). The state is the scene's layer record (MorpheasModel.layer_info()["layers"]:
## {part path: {order: [names, bottom first - "" the base], off: [names], morph}}), saved with the recipe beside the
## model; the base shown or not is the record's "taken" - so the game (Recipes.apply_layer) shows what Morpheas shows,
## a morph too (Recipes.morph_part). Right-click a layer: Convert to ECurve object (the base), Delete layer, Revert
## back to procedural (every ECurve layer of the object gone), Revert back to default (the base as the code makes
## it). Changes are ECurves' undo steps. No class name: made by path (Morpheas._layers_tab).

const LM_PATH := "res://scripts/world/assets/layer_morph.gd"
const MENU_CONVERT := 0
const MENU_DELETE := 1
const MENU_PROCEDURAL := 2
const MENU_DEFAULT := 3
const MENU_UP := 4
const MENU_DOWN := 5
## How often the morphs shown are checked against their layers (s).
const CHECK_EVERY := 0.5

var m: Node                      # Morpheas
var tree: Tree
var head: Label
var morph_row: HBoxContainer
var morph: HSlider
var morph_val: Label
var menu: PopupMenu
var _sig := ""
var _obj: Node3D                 # the object shown (a generator's part, or one of yours)
var _menu_layer := ""
var _t_check := 0.0
var _jobs := {}                  # base path -> {task, out, sig}


func setup(host: Node) -> void:
	m = host
	add_to_group("live_settle")   # (LiveLink waits for its morphs' workers before a hot reload)
	name = "Layers"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 4)
	add_child(EditorIcons.tipped(UI.section("LAYERS"), EditorIcons.tip("Layers", "drag to reorder", "The selected object's layers, the top first: the ECurve objects made from it over its base (the\nobject as its code makes it). The top one on shows; right-click one for more.")))
	head = UI.label("", 14, NeonTheme.TEXT_DIM)
	head.name = "LayersHead"
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(head)
	tree = Tree.new()
	tree.name = "LayerTree"
	tree.hide_root = true
	tree.columns = 1
	tree.select_mode = Tree.SELECT_ROW
	tree.focus_mode = Control.FOCUS_NONE
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.custom_minimum_size.y = 120
	tree.add_theme_font_size_override("font_size", 14)
	tree.allow_rmb_select = true
	tree.button_clicked.connect(_on_button)
	tree.item_mouse_selected.connect(_on_mouse)
	tree.set_drag_forwarding(_drag_data, _can_drop, _drop)
	add_child(tree)
	morph_row = HBoxContainer.new()
	morph_row.name = "MorphRow"
	morph_row.add_theme_constant_override("separation", 6)
	var ml := UI.label("Morph", 14, NeonTheme.TEXT)
	ml.tooltip_text = EditorIcons.tip("Morph", "", "Mixes the layers that are on: 0 the bottom one, 1 the top one - in between, the bottom one's shape\nmoved toward the ones above it.")
	ml.mouse_filter = Control.MOUSE_FILTER_STOP
	morph_row.add_child(ml)
	morph = HSlider.new()
	morph.name = "MorphSlider"
	morph.min_value = 0.0
	morph.max_value = 1.0
	morph.step = 0.001
	morph.value = 1.0
	morph.focus_mode = Control.FOCUS_NONE
	morph.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	morph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	morph.tooltip_text = ml.tooltip_text
	morph.value_changed.connect(func(v): set_morph(v))
	morph_row.add_child(morph)
	morph_val = UI.label("1.00", 14, NeonTheme.TEXT_DIM)
	morph_val.custom_minimum_size.x = 44
	morph_row.add_child(morph_val)
	add_child(morph_row)
	# (the recipe's ways into the game, from the steps panel that's gone: the saved asset spawned, or applied wherever
	# the game builds its generator)
	var bar := HBoxContainer.new()
	bar.name = "LayersGame"
	bar.add_theme_constant_override("separation", 4)
	var sp := Button.new()
	sp.name = "LayersSpawn"
	sp.focus_mode = Control.FOCUS_NONE
	sp.pressed.connect(func(): if m.steps_panel: m.steps_panel._spawn())
	bar.add_child(EditorIcons.small(sp, "land", EditorIcons.tip("Spawn in game", "", "The saved asset - its layers as they are saved - in front of you in the game Talos is open over.")))
	var gl := Button.new()
	gl.name = "LayersGenLayer"
	gl.toggle_mode = true
	gl.focus_mode = Control.FOCUS_NONE
	gl.toggled.connect(func(on): if m.steps_panel: m.steps_panel._toggle_layer(on))
	bar.add_child(EditorIcons.small(gl, "ships", EditorIcons.tip("A layer of its generator", "", "These layers applied wherever the game builds this generator (every ship of its kind...).\nThe model saved first.")))
	add_child(bar)
	menu = PopupMenu.new()
	menu.name = "LayerMenu"
	menu.add_theme_font_size_override("font_size", 14)
	menu.id_pressed.connect(_on_menu)
	add_child(menu)
	_show()


# --- What's selected: the object and its layers ------------------------------------------------

func _ed() -> Control:
	if m == null or not is_instance_valid(m) or m.model == null or not is_instance_valid(m.model.ed):
		return null
	return m.model.ed


## The selected object: a generator's part (one of its ECurve layers picked: that part), or an object of yours.
func object() -> Node3D:
	var e := _ed()
	if e == null:
		return null
	for p in e.selected_parts():
		if not is_instance_valid(p):
			continue
		if MorpheasModel.is_base(p):
			return p
		var src: Node3D = m.model.source_of(p)
		if src == null:
			src = _owner_by_record(p)
		return src if src != null else p
	# (nothing picked - a conversion's swap, a click on empty space: the last object, while it's still in the scene)
	if _obj != null and is_instance_valid(_obj) and _obj.is_inside_tree() and e.model.is_ancestor_of(_obj):
		return _obj
	return null


## The generator's part whose record names `p` as a layer (a layer whose part isn't "taken" now: on top of it, the base).
func _owner_by_record(p: Node) -> Node3D:
	var li: Dictionary = m.model.layer_info()
	var lay: Dictionary = li.get("layers", {})
	var root: Node3D = m.view.root if m.view and m.view.placed() else null
	if root == null:
		return null
	for path in lay:
		if str(p.name) in (lay[path] as Dictionary).get("order", []):
			var b := root.get_node_or_null(NodePath(str(path))) as Node3D
			if b and MorpheasModel.is_base(b):
				return b
	return null


## Base part `b`'s path in the build ("" - not one of the generator's).
func _path(b: Node) -> String:
	if b == null or not MorpheasModel.is_base(b) or m.view == null or not m.view.placed() or not m.view.root.is_ancestor_of(b):
		return ""
	return str(m.view.root.get_path_to(b))


## Object `b`'s record ({order, off, morph}) - made (its base, then its ECurve layers as found) and kept up to date
## with what's there (layers made since appended on top, gone ones dropped).
func record(b: Node) -> Dictionary:
	var path := _path(b)
	if path == "":
		return {"order": [""], "off": [], "morph": 1.0}
	var li: Dictionary = m.model.layer_info()
	if not li.get("layers") is Dictionary:
		li["layers"] = {}
	var lay: Dictionary = li["layers"]
	var r: Dictionary = lay.get(path, {"order": [""], "off": [], "morph": 1.0})
	var order: Array = r.get("order", [""])
	var have := _copies(b, order)
	var keep: Array = order.filter(func(n): return str(n) == "" or have.has(str(n)))
	if not "" in keep:
		keep.insert(0, "")
	for n in have:
		if not n in keep:
			keep.append(n)   # (a layer made since: on top)
	r["order"] = keep
	r["off"] = (r.get("off", []) as Array).filter(func(n): return n in keep)
	r["morph"] = float(r.get("morph", 1.0))
	if keep.size() > 1 or not (r["off"] as Array).is_empty() or path in lay:
		lay[path] = r
	return r


## Object `b`'s ECurve layers by name: {name: node} - those its record names and those made from it (source_of).
func _copies(b: Node, named: Array) -> Dictionary:
	var out := {}
	var e := _ed()
	if e == null or not MorpheasModel.is_base(b):
		return out
	for q in m.model.layer_parts():
		if not is_instance_valid(q):
			continue
		if str(q.name) in named or m.model.source_of(q) == b:
			out[str(q.name)] = q
	return out


## The node of layer `n` of object `b` ("" - the base itself).
func layer_node(b: Node, n: String) -> Node3D:
	if n == "":
		return b as Node3D
	return _copies(b, [n]).get(n)


## The selected object's layers, the top first: [{name, title, base, on, shown}].
func layers() -> Array:
	var b := object()
	if b == null:
		return []
	var r := record(b)
	var out: Array = []
	var top: Variant = _top(r)
	for i in range((r["order"] as Array).size() - 1, -1, -1):
		var n := str(r["order"][i])
		out.append({"name": n, "title": "Base - %s" % b.name if n == "" else n, "base": n == "", "on": not n in r["off"], "shown": n == top})
	return out


## The top layer that's on ("" the base, null none).
static func _top(r: Dictionary) -> Variant:
	var order: Array = r["order"]
	for i in range(order.size() - 1, -1, -1):
		if not order[i] in r["off"]:
			return str(order[i])
	return null


## The layers on, bottom first.
static func _on(r: Dictionary) -> Array:
	return (r["order"] as Array).filter(func(n): return not n in r["off"])


# --- Showing them ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if m == null or not is_instance_valid(m):
		return
	var b := object()
	var sig := ""
	if b != null:
		var r := record(b)
		sig = "%d|%s|%s|%.3f" % [b.get_instance_id(), var_to_str(r["order"]), var_to_str(r["off"]), float(r["morph"])]
	if sig != _sig:
		_sig = sig
		_obj = b
		_show()
	_t_check -= delta
	if _t_check <= 0.0:
		_t_check = CHECK_EVERY
		check_morphs()
		var gl := find_child("LayersGenLayer", true, false) as Button
		if gl and m.recipe:
			var tgt: String = m.recipe.layer_target()
			gl.visible = tgt != ""
			gl.set_pressed_no_signal(str(m.recipe.rec().get("layer_for", "")) != "")
	_poll_jobs()


## The list built again from the record.
func _show() -> void:
	if tree == null:
		return
	tree.clear()
	var root := tree.create_item()
	var b := object()
	var ls := layers()
	if b == null:
		head.text = "Select an object to see its layers."
		morph_row.visible = false
		return
	head.text = "%s: %d layer%s" % [b.name, ls.size(), "" if ls.size() == 1 else "s"]
	for l in ls:
		var it := tree.create_item(root)
		it.set_text(0, str(l["title"]))
		it.set_metadata(0, str(l["name"]))
		it.set_icon(0, EditorIcons.get_icon("morpheas" if l["base"] else "m_to_ecurve"))
		it.set_icon_max_width(0, 20)
		it.add_button(0, EditorIcons.get_icon("visible" if l["on"] else "eye_off"), 0, false, "Hide this layer" if l["on"] else "Show this layer")
		if l["shown"]:
			it.set_custom_color(0, m.ACCENT)
		elif not l["on"]:
			it.set_custom_color(0, NeonTheme.TEXT_DIM)
		it.set_tooltip_text(0, EditorIcons.tip(str(l["title"]), "right-click", ("The object as its code makes it." if l["base"] else "An ECurve object made from it.") + (" Showing now." if l["shown"] else "")))
	var r := record(b)
	var n_on := _on(r).size()
	morph_row.visible = n_on >= 2
	morph.set_value_no_signal(float(r["morph"]))
	morph_val.text = "%.2f" % float(r["morph"])


## Object `b`'s layers shown as its record says: the top one on (the base: not "taken"), the rest hidden - or, a morph
## under 1 with two or more on, its morph (check_morphs).
func apply(b: Node) -> void:
	var path := _path(b)
	if path == "":
		return
	var r := record(b)
	var li: Dictionary = m.model.layer_info()
	var top: Variant = _top(r)
	var morphing := _on(r).size() >= 2 and float(r["morph"]) < 0.999
	var copies := _copies(b, r["order"])
	for n in copies:
		var q: Node3D = copies[n]
		q.visible = not morphing and top != null and str(top) == str(n)
	var base_shown: bool = not morphing and top != null and str(top) == ""
	(b as Node3D).visible = base_shown
	var taken: Array = li.get("taken", [])
	if base_shown:
		taken.erase(path)
		b.remove_meta("morpheas_taken")
	else:
		if not path in taken:
			taken.append(path)
		b.set_meta("morpheas_taken", true)
		var keys: Dictionary = li.get("keys", {})
		if not keys.has(path):
			keys[path] = MorpheasModel._key(m.view.root, b)
			li["keys"] = keys
	li["taken"] = taken
	check_morphs()
	var e := _ed()
	if e:
		e._fill_parts()
		e.view.request()


## A change to object `b`'s record, as one undo step: `change` edits the record; apply() shows it.
func _change(b: Node, title: String, change: Callable) -> void:
	var e := _ed()
	if e == null or _path(b) == "":
		return
	var r := record(b)
	var before: Dictionary = r.duplicate(true)
	change.call(r)
	var after: Dictionary = r.duplicate(true)
	r.merge(before, true)   # (back as it was: the step does it)
	var path := _path(b)
	var put := func(st: Dictionary):
		var li: Dictionary = m.model.layer_info()
		var lay: Dictionary = li.get("layers", {})
		lay[path] = st.duplicate(true)
		li["layers"] = lay
		var bb: Node = m.view.root.get_node_or_null(NodePath(path)) if m.view.placed() else null
		if bb:
			apply(bb)
		_sig = ""
	e._do(title, put.bind(after), put.bind(before), [b])


# --- What you do with them -----------------------------------------------------------------------

## Layer `n` of the selected object on or off (its eye).
func set_on(n: String, on: bool) -> void:
	var b := object()
	if b == null:
		return
	_change(b, "Layer %s" % ("shown" if on else "hidden"), func(r):
		var off: Array = r["off"]
		if on:
			off.erase(n)
		elif not n in off:
			off.append(n))


## Layer `n` moved to place `to` of the order (bottom first: 0 the bottom).
func move_layer(n: String, to: int) -> void:
	var b := object()
	if b == null:
		return
	_change(b, "Move layer", func(r):
		var order: Array = r["order"]
		if not n in order:
			return
		order.erase(n)
		order.insert(clampi(to, 0, order.size()), n))


## The morph value (0 the bottom layer on, 1 the top one) - no undo step a move of the slider (the model marked changed).
func set_morph(v: float) -> void:
	var b := object()
	var path := _path(b)
	if path == "":
		return
	var r := record(b)
	var was := float(r["morph"])
	r["morph"] = clampf(v, 0.0, 1.0)
	morph_val.text = "%.2f" % float(r["morph"])
	if (was < 0.999) != (float(r["morph"]) < 0.999):
		apply(b)   # (into the morph, or out of it: the layers shown or hidden)
	else:
		_weigh(path, r)
	var e := _ed()
	if e:
		e.dirty = true


## Convert to ECurve object (the base layer's menu): the object's part copied and made an ECurve object - a new layer
## on top (MorpheasModel.make_editable; one undo step). A mesh object of yours: made an ECurve object where it is.
func convert_base() -> bool:
	var b := object()
	var e := _ed()
	if b == null or e == null:
		return false
	if MorpheasModel.is_base(b):
		var ok: bool = m.model.make_editable([b])
		_sig = ""
		return ok
	if e.has_method("is_mesh_object") and e.is_mesh_object(b):
		e.curve_tools.convert_to_ecurves([b])
		return true
	e._say("%s is an ECurve object already." % b.name)
	return false


## Layer `n` deleted (an ECurve layer: its object and the edges only it used gone - one undo step; the base stays).
func delete_layer(n: String) -> bool:
	var b := object()
	var e := _ed()
	if b == null or e == null or n == "":
		return false
	var q := layer_node(b, n)
	if q == null:
		return false
	var par := q.get_parent()
	var at := q.get_index()
	var ct = e.curve_tools
	var edges_before: Array = ct._state() if ct else []
	var path := _path(b)
	var r := record(b)
	var before: Dictionary = r.duplicate(true)
	var after: Dictionary = r.duplicate(true)
	(after["order"] as Array).erase(n)
	(after["off"] as Array).erase(n)
	var put := func(st: Dictionary):
		var li: Dictionary = m.model.layer_info()
		var lay: Dictionary = li.get("layers", {})
		lay[path] = st.duplicate(true)
		li["layers"] = lay
		var bb: Node = m.view.root.get_node_or_null(NodePath(path)) if m.view.placed() else null
		if bb:
			apply(bb)
		_sig = ""
	var do_it := func():
		if q.get_parent():
			q.get_parent().remove_child(q)
		if ct:
			ct.drop_edges_of([q])
		put.call(after)
		e.select_part(b as MeshInstance3D)
	var undo_it := func():
		if q.get_parent() == null and is_instance_valid(par):
			par.add_child(q)
			par.move_child(q, mini(at, par.get_child_count() - 1))
			q.owner = e.model
		if ct and not edges_before.is_empty():
			ct._set_state(edges_before)
		put.call(before)
	e._do("Delete layer", do_it, undo_it, [q])
	return true


## Revert back to procedural (an ECurve layer's menu): every ECurve layer of the object gone, its base shown.
func revert_procedural(n: String) -> bool:
	var b := object()
	var q := layer_node(b, n) if b else null
	if q == null or n == "":
		return false
	var ok: bool = m.model.revert_to_procedural(q)
	if ok:
		var r := record(b)
		r["order"] = [""]
		r["off"] = []
		r["morph"] = 1.0
		apply(b)
	_sig = ""
	return ok


## Revert back to default (the base layer's menu): the base as the code makes it (MorpheasModel.revert_to_default).
func reset_base() -> bool:
	var b := object()
	if b == null or not MorpheasModel.is_base(b):
		return false
	var ok: bool = m.model.revert_to_default(b)
	_sig = ""
	return ok


# --- The list's clicks, menu and drags --------------------------------------------------------------

func _on_button(it: TreeItem, _col: int, _id: int, mb: int) -> void:
	if mb != MOUSE_BUTTON_LEFT or it == null:
		return
	var n := str(it.get_metadata(0))
	var b := object()
	if b == null:
		return
	set_on(n, n in record(b)["off"])


func _on_mouse(at: Vector2, mb: int) -> void:
	var it := tree.get_item_at_position(at)
	if it == null:
		return
	var n := str(it.get_metadata(0))
	if mb == MOUSE_BUTTON_LEFT:
		var b := object()
		var q := layer_node(b, n) if b else null
		var e := _ed()
		if q and e and q is MeshInstance3D and q.is_visible_in_tree():
			e.select_part(q as MeshInstance3D)   # (a layer showing picked: the object it is, to edit)
		return
	if mb != MOUSE_BUTTON_RIGHT:
		return
	_menu_layer = n
	menu.clear()
	var b2 := object()
	if n == "":
		if b2 != null and MorpheasModel.is_base(b2):
			menu.add_icon_item(EditorIcons.get_icon("m_to_ecurve"), "Convert to ECurve object", MENU_CONVERT)
			menu.add_icon_item(EditorIcons.get_icon("m_revert"), "Revert back to default", MENU_DEFAULT)
		elif b2 != null and _ed().has_method("is_mesh_object") and _ed().is_mesh_object(b2):
			menu.add_icon_item(EditorIcons.get_icon("m_to_ecurve"), "Convert to ECurve object", MENU_CONVERT)
	else:
		menu.add_icon_item(EditorIcons.get_icon("delete"), "Delete layer", MENU_DELETE)
		menu.add_icon_item(EditorIcons.get_icon("m_revert"), "Revert back to procedural", MENU_PROCEDURAL)
	if b2 != null and (record(b2)["order"] as Array).size() > 1:
		menu.add_separator()
		menu.add_icon_item(EditorIcons.get_icon("up"), "Move up", MENU_UP)
		menu.add_icon_item(EditorIcons.get_icon("down"), "Move down", MENU_DOWN)
	if menu.item_count == 0:
		return
	menu.reset_size()
	menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i.ZERO))


func _on_menu(id: int) -> void:
	var n := _menu_layer
	var b := object()
	match id:
		MENU_CONVERT:
			convert_base()
		MENU_DELETE:
			delete_layer(n)
		MENU_PROCEDURAL:
			revert_procedural(n)
		MENU_DEFAULT:
			reset_base()
		MENU_UP, MENU_DOWN:
			if b:
				var order: Array = record(b)["order"]
				move_layer(n, order.find(n) + (1 if id == MENU_UP else -1))


func _drag_data(at: Vector2) -> Variant:
	var it := tree.get_item_at_position(at)
	if it == null:
		return null
	var l := UI.label(it.get_text(0), 14, NeonTheme.TEXT)
	set_drag_preview(l)
	tree.drop_mode_flags = Tree.DROP_MODE_INBETWEEN
	return {"morpheas_layer": str(it.get_metadata(0))}


func _can_drop(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and (data as Dictionary).has("morpheas_layer")


## A layer dropped between two others: put there (the list is top first, the order bottom first).
func _drop(at: Vector2, data: Variant) -> void:
	tree.drop_mode_flags = Tree.DROP_MODE_DISABLED
	var n := str(data["morpheas_layer"])
	var b := object()
	if b == null:
		return
	var it := tree.get_item_at_position(at)
	var order: Array = record(b)["order"]
	var rows: Array = order.duplicate()
	rows.reverse()   # (as the list shows them: the top first)
	rows.erase(n)
	var row := rows.size()
	if it != null:
		row = rows.find(str(it.get_metadata(0)))
		if row < 0:
			row = rows.size()
		elif tree.get_drop_section_at_position(at) > 0:
			row += 1
	rows.insert(clampi(row, 0, rows.size()), n)
	rows.reverse()
	move_layer(n, rows.find(n))


# --- The morph --------------------------------------------------------------------------------------

## Where the morphs are drawn (beside the model in its world - never in the model, never saved).
func _holder() -> Node3D:
	var e := _ed()
	if e == null or e.model == null or e.model.get_parent() == null:
		return null
	var w: Node = e.model.get_parent()
	var h := w.get_node_or_null("LayerMorphs") as Node3D
	if h == null:
		h = Node3D.new()
		h.name = "LayerMorphs"
		w.add_child(h)
	return h


## Base path `path`'s morph (null: none shown).
func morph_node(path: String) -> MeshInstance3D:
	var h := _holder()
	if h == null:
		return null
	for c in h.get_children():
		if c is MeshInstance3D and str(c.get_meta("layer_path", "")) == path:
			return c
	return null


## Every object with a morph under 1: its morph drawn (made on a worker when its layers changed - their meshes, their
## places), the rest taken away.
func check_morphs() -> void:
	var h := _holder()
	if h == null or m.view == null:
		return
	var want := {}
	var li: Dictionary = m.model.layer_info()
	var lay: Dictionary = li.get("layers", {}) if li.get("layers") is Dictionary else {}
	if m.view.placed():
		for path in lay:
			var r: Dictionary = lay[path]
			if _on(r).size() < 2 or float(r.get("morph", 1.0)) >= 0.999:
				continue
			var b := m.view.root.get_node_or_null(NodePath(str(path))) as Node3D
			if b == null or not MorpheasModel.is_base(b):
				continue
			want[str(path)] = [b, r]
	for c in h.get_children():
		if not want.has(str(c.get_meta("layer_path", ""))):
			h.remove_child(c)
			c.queue_free()
	for path in want:
		var b: Node3D = want[path][0]
		var r: Dictionary = want[path][1]
		var nodes: Array = []
		for n in _on(r):
			var q := layer_node(b, str(n))
			if q == null or not q is MeshInstance3D or (q as MeshInstance3D).mesh == null:
				nodes = []
				break
			nodes.append(q)
		if nodes.size() < 2:
			continue
		var sig := ""
		for q: MeshInstance3D in nodes:
			sig += "%d:%d:%s;" % [q.get_instance_id(), q.mesh.get_rid().get_id(), var_to_str(q.global_transform)]
		var mi := morph_node(str(path))
		if mi != null and str(mi.get_meta("sig", "")) == sig:
			mi.global_transform = (nodes[0] as Node3D).global_transform
			_weigh(str(path), r)
			continue
		if _jobs.has(path) and str(_jobs[path]["sig"]) == sig:
			continue
		_start_job(str(path), nodes, sig)


## The morph's matches worked out on a worker: the bottom layer's surfaces, each layer above's triangles in its space.
func _start_job(path: String, nodes: Array, sig: String) -> void:
	var bottom: MeshInstance3D = nodes[0]
	var inv := bottom.global_transform.affine_inverse()
	var surfs: Array = []
	for s in bottom.mesh.get_surface_count():
		if bottom.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var a := bottom.mesh.surface_get_arrays(s)
		var mat: Material = bottom.material_override if bottom.material_override else bottom.mesh.surface_get_material(s)
		surfs.append([a, mat])
	var targets: Array = []
	for i in range(1, nodes.size()):
		var q: MeshInstance3D = nodes[i]
		var am := q.mesh
		var arrs: Array = []
		for s in am.get_surface_count():
			if am.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES:
				arrs.append(am.surface_get_arrays(s))
		targets.append([arrs, inv * q.global_transform])
	var out := {}
	var LM: GDScript = load(LM_PATH)
	var task := WorkerThreadPool.add_task(func():
		var res: Array = []
		var tris: Array = []
		for t in targets:
			var tt := PackedVector3Array()
			for a in t[0]:
				tt.append_array(LM.tris_of(a, t[1]))
			tris.append(tt)
		for sf in surfs:
			var a: Array = sf[0]
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var shapes: Array = []
			for tt in tris:
				var pts: PackedVector3Array = LM.nearest_points(v, tt)
				var na := a.duplicate()
				na[Mesh.ARRAY_VERTEX] = pts
				shapes.append([pts, LM.normals_of(na)])
			res.append([a, sf[1], shapes])
		out["surfs"] = res, false, "layer morph")
	_jobs[path] = {"task": task, "out": out, "sig": sig, "xf": bottom.global_transform}


## Finished matches made a mesh of blend shapes (a shape a layer above the bottom one), drawn at the bottom one's place.
func _poll_jobs() -> void:
	for path in _jobs.keys():
		var j: Dictionary = _jobs[path]
		if not WorkerThreadPool.is_task_completed(int(j["task"])):
			continue
		WorkerThreadPool.wait_for_task_completion(int(j["task"]))
		_jobs.erase(path)
		var surfs: Array = (j["out"] as Dictionary).get("surfs", [])
		if surfs.is_empty():
			continue
		var am := ArrayMesh.new()
		am.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		var n_shapes: int = (surfs[0][2] as Array).size()
		for k in n_shapes:
			am.add_blend_shape("Layer %d" % (k + 1))
		for sf in surfs:
			var a: Array = (sf[0] as Array).duplicate()
			for c in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
				a[c] = null
			var has_n: bool = a[Mesh.ARRAY_NORMAL] is PackedVector3Array and not (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).is_empty()
			var bs: Array = []
			for sh in sf[2]:
				var ba: Array = []
				ba.resize(Mesh.ARRAY_MAX)
				ba[Mesh.ARRAY_VERTEX] = sh[0]
				if has_n:
					ba[Mesh.ARRAY_NORMAL] = sh[1]
				bs.append(ba)
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, bs)
			if sf[1]:
				am.surface_set_material(am.get_surface_count() - 1, sf[1])
		var mi := morph_node(str(path))
		var h := _holder()
		if h == null:
			continue
		if mi == null:
			mi = MeshInstance3D.new()
			mi.name = "Morph"
			mi.set_meta("layer_path", str(path))
			h.add_child(mi)
		mi.mesh = am
		mi.set_meta("sig", str(j["sig"]))
		mi.global_transform = j["xf"]
		var li: Dictionary = m.model.layer_info()
		var r: Variant = (li.get("layers", {}) as Dictionary).get(path)
		if r is Dictionary:
			_weigh(str(path), r)


## The morph's blend shapes weighed for the record's morph value.
func _weigh(path: String, r: Dictionary) -> void:
	var mi := morph_node(path)
	if mi == null or mi.mesh == null:
		return
	var n := _on(r).size()
	var w: PackedFloat32Array = load(LM_PATH).weights(float(r.get("morph", 1.0)), n)
	for k in mini(mi.mesh.get_blend_shape_count(), n - 1):
		mi.set_blend_shape_value(k, w[k + 1])


## (Tests) A morph being worked out.
func busy() -> bool:
	return not _jobs.is_empty()


## (LiveLink, before a hot reload) The morphs being worked out finished first; made again on the next check.
func live_settle() -> void:
	for path in _jobs:
		WorkerThreadPool.wait_for_task_completion(int(_jobs[path]["task"]))
	_jobs.clear()


func _exit_tree() -> void:
	for path in _jobs:
		WorkerThreadPool.wait_for_task_completion(int(_jobs[path]["task"]))
	_jobs.clear()
