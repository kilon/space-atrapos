extends VBoxContainer
## Proteas's Object Inspector (Delphi's): the running game's scene tree on top (folders open as you expand them), and
## for the node picked in it two tabs - Properties (each one's value, edited in place: a tick for a bool, text for the
## rest, read as GDScript - 3, 0.5, "text", Vector3(1, 2, 3), Color(1, 0, 0)...) and Events (the node's signals and
## what each is connected to; double-click one and Proteas writes a handler func in the open unit and connects it).
## Values are read again every second while it shows. No class_name (made by proteas_editor.gd by path).

signal event_picked(node: Object, sig: String)
signal said(text: String, kind: String)

const SKIP_TYPES := [TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID]

var scene: Tree
var props: Tree
var events: Tree
var tabs: TabContainer
var node: Node = null
var _t := 0.0


func _ready() -> void:
	name = "ObjectInspector"
	add_theme_constant_override("separation", 4)
	var head := HBoxContainer.new()
	head.add_child(UI.label("Object Inspector", 15, NeonTheme.TEXT_DIM))
	var sp := Control.new()
	sp.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(sp)
	var rb := UI.button("", refresh_scene, 14)
	rb.focus_mode = FOCUS_NONE
	EditorIcons.dress(rb, "reload", EditorIcons.tip("Read the scene again", "", "The running game's scene tree read again (nodes come and go as you play)."))
	head.add_child(rb)
	add_child(head)
	var split := VSplitContainer.new()
	split.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(split)
	scene = _tree("SceneTree", ["Node"])
	scene.custom_minimum_size.y = 160
	scene.tooltip_text = EditorIcons.tip("The running game's nodes", "", "Every node of the game as it runs: open a branch to see its children, pick one to inspect it.")
	scene.item_collapsed.connect(func(it: TreeItem): if not it.collapsed: _fill_children(it))
	scene.item_selected.connect(func():
		var it := scene.get_selected()
		if it:
			var n: Variant = instance_from_id(int(it.get_metadata(0)))
			inspect(n as Node if n is Node else null))
	split.add_child(scene)
	tabs = TabContainer.new()
	tabs.name = "InspectorTabs"
	tabs.size_flags_vertical = SIZE_EXPAND_FILL
	tabs.add_theme_font_size_override("font_size", 14)
	tabs.tooltip_text = EditorIcons.tip("Properties / Events", "", "The picked node's properties (edit them in place) and its signals (double-click for a handler).")
	split.add_child(tabs)
	props = _tree("Properties", ["Property", "Value"])
	props.tooltip_text = EditorIcons.tip("Properties", "", "The node's properties as they are now. Click a value to edit it (GDScript values: 3, \"text\",\nVector3(1, 2, 3)...); Enter sets it on the running node. Objects show, but aren't edited here.")
	props.item_edited.connect(_edited)
	tabs.add_child(props)
	events = _tree("Events", ["Event", "Connected to"])
	events.tooltip_text = EditorIcons.tip("Events", "", "The node's signals and the functions they call. Double-click one: a handler func written into\nthe open unit (saved and reloaded) and connected to the signal - Delphi's event handlers.")
	events.item_activated.connect(func():
		var it := events.get_selected()
		if it and node:
			event_picked.emit(node, str(it.get_metadata(0))))
	tabs.add_child(events)
	for i in tabs.get_tab_count():
		tabs.get_tab_bar().set_tab_tooltip(i, tabs.get_tab_control(i).tooltip_text)
	refresh_scene()


func _tree(n: String, cols: Array) -> Tree:
	var t := Tree.new()
	t.name = n
	t.columns = cols.size()
	t.hide_root = true
	t.column_titles_visible = cols.size() > 1
	for i in cols.size():
		t.set_column_title(i, cols[i])
		t.set_column_expand_ratio(i, 2 if i == 0 else 3)
	t.add_theme_font_size_override("font_size", 14)
	t.add_theme_font_size_override("title_button_font_size", 14)
	t.size_flags_vertical = SIZE_EXPAND_FILL
	return t


# --- The scene ---------------------------------------------------------------------------------------------------------

## The game's scene tree from the root again (its first level; the rest as it's opened).
func refresh_scene() -> void:
	if scene == null or not is_inside_tree():
		return
	scene.clear()
	var r := scene.create_item()
	_add_node(r, get_tree().root)
	var top := r.get_first_child()
	if top:
		top.collapsed = false
		_fill_children(top)


func _add_node(parent: TreeItem, n: Node) -> TreeItem:
	var it := scene.create_item(parent)
	it.set_text(0, "%s  (%s)" % [n.name, n.get_class()])
	it.set_metadata(0, n.get_instance_id())
	it.set_tooltip_text(0, str(n.get_path()) + ("\nscript: " + str(n.get_script().resource_path) if n.get_script() else ""))
	if n.get_child_count() > 0:
		scene.create_item(it).set_text(0, "...")   # (a placeholder: filled when opened)
		it.collapsed = true
	return it


func _fill_children(it: TreeItem) -> void:
	var n: Variant = instance_from_id(int(it.get_metadata(0)))
	if not (n is Node):
		return
	for c in it.get_children():
		c.free()
	for ch in (n as Node).get_children():
		_add_node(it, ch)


# --- The node --------------------------------------------------------------------------------------------------------

## The node shown (null: nothing).
func inspect(n: Node) -> void:
	node = n
	_fill_props()
	_fill_events()


## The node's editable properties: [{name, type}...] (the editor's and its script's variables).
static func properties_of(o: Object) -> Array:
	var out: Array = []
	if o == null:
		return out
	for p: Dictionary in o.get_property_list():
		var u := int(p["usage"])
		if not (u & PROPERTY_USAGE_EDITOR or u & PROPERTY_USAGE_SCRIPT_VARIABLE) or u & PROPERTY_USAGE_CATEGORY \
				or u & PROPERTY_USAGE_GROUP or u & PROPERTY_USAGE_SUBGROUP:
			continue
		out.append({"name": str(p["name"]), "type": int(p["type"])})
	return out


func _fill_props() -> void:
	props.clear()
	var r := props.create_item()
	if node == null or not is_instance_valid(node):
		return
	for p in properties_of(node):
		var it := props.create_item(r)
		var nm := str(p["name"])
		it.set_text(0, nm)
		it.set_metadata(0, nm)
		it.set_tooltip_text(0, "%s: %s" % [nm, type_string(int(p["type"]))])
		_show_value(it, node.get(nm), int(p["type"]))


func _show_value(it: TreeItem, v: Variant, t: int) -> void:
	if t == TYPE_BOOL:
		it.set_cell_mode(1, TreeItem.CELL_MODE_CHECK)
		it.set_checked(1, bool(v))
		it.set_editable(1, true)
		it.set_text(1, "true" if v else "false")
	else:
		it.set_cell_mode(1, TreeItem.CELL_MODE_STRING)
		var whole := typeof(v) in SKIP_TYPES or typeof(v) >= TYPE_DICTIONARY
		it.set_text(1, shown(v))
		it.set_editable(1, not whole and t != TYPE_NIL)
	it.set_tooltip_text(1, shown(v))


## A value as one short line - never written out whole: a collection (an Array, a Dictionary, a packed array) is its
## type and size (one of the game's can be huge or hold itself - writing it out froze the game), an object its brief.
static func shown(v: Variant) -> String:
	var t := typeof(v)
	if t in SKIP_TYPES:
		return MorpheasDebugPanel.brief(v)
	if t == TYPE_DICTIONARY:
		return "Dictionary (%d)" % (v as Dictionary).size()
	if t >= TYPE_ARRAY:
		return "%s (%d)" % [type_string(t), v.size()]
	return var_to_str(v).left(300)


func _edited() -> void:
	var it := props.get_edited()
	if it == null or node == null:
		return
	var nm := str(it.get_metadata(0))
	var text := ("true" if it.is_checked(1) else "false") if it.get_cell_mode(1) == TreeItem.CELL_MODE_CHECK else it.get_text(1)
	set_value(nm, text)


## A property set on the node from its text (GDScript: 3, "a", Vector3(1, 2, 3)...) - false when it can't be read.
func set_value(prop: String, text: String) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var old: Variant = node.get(prop)
	var v: Variant = str_to_var(text)
	if v == null and text.strip_edges() != "null":
		if old is String or old is StringName:
			v = text   # (plain text for a string)
		else:
			said.emit("%s: can't read %s as a value" % [prop, text], "error")
			_fill_props()
			return false
	if old is float and v is int:
		v = float(v)
	node.set(prop, v)
	said.emit("%s.%s = %s" % [node.name, prop, var_to_str(node.get(prop)).left(200)], "print")
	_refresh_values()
	return true


func _refresh_values() -> void:
	if node == null or not is_instance_valid(node):
		return
	var r := props.get_root()
	if r == null:
		return
	for it in r.get_children():
		var nm := str(it.get_metadata(0))
		_show_value(it, node.get(nm), typeof(node.get(nm)) if it.get_cell_mode(1) != TreeItem.CELL_MODE_CHECK else TYPE_BOOL)


func _fill_events() -> void:
	events.clear()
	var r := events.create_item()
	if node == null or not is_instance_valid(node):
		return
	for s: Dictionary in node.get_signal_list():
		var it := events.create_item(r)
		var nm := str(s["name"])
		var args := (s["args"] as Array).map(func(a): return str(a["name"]))
		it.set_text(0, "%s(%s)" % [nm, ", ".join(args)])
		it.set_metadata(0, nm)
		var to: Array = []
		for c: Dictionary in node.get_signal_connection_list(nm):
			var cb: Callable = c["callable"]
			to.append(str(cb.get_method()))
		it.set_text(1, ", ".join(to))
		it.set_tooltip_text(0, "%s - double-click: a handler for it in the open unit" % nm)
		it.set_tooltip_text(1, "\n".join(to) if not to.is_empty() else "(nothing connected)")


func refresh_events() -> void:
	_fill_events()


func _process(delta: float) -> void:
	_t += delta
	if _t < 1.0 or not is_visible_in_tree():
		return
	_t = 0.0
	if node != null and not is_instance_valid(node):
		inspect(null)
	elif node != null and props.get_edited() == null and not props.has_focus():
		_refresh_values()
