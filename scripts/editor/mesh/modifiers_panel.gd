class_name ModifiersPanel
extends VBoxContainer
## Morpheas's Modifiers tab (its top: the selected solid's stack - MeshMods): the solid's name, Add Modifier (Boolean,
## Mirror), then a card for each modifier in the order they're worked out. A card's header: fold, its kind's icon,
## its name, shown in the view or not, up / down, a menu (Apply, Duplicate, Delete) and remove. Its body - a Boolean:
## Intersect | Union | Difference, the operand (a list of the model's solids, an eyedropper - click it in the view -
## and the operand's eye); a Mirror: the axes, clipping, merge distance. A modifier that can't be worked out says why
## in red. The cards are made again when the stack's shape changes, otherwise only their values are brought up to date
## (a field being typed into keeps its focus).

var ed: Node                     # MeshEditor
var mods: MeshMods
var _title: Label
var _add: MenuButton
var _cards: VBoxContainer
var _empty: Label
var _key := ""


func setup(editor: Node) -> void:
	ed = editor
	mods = ed.mods
	mods.changed.connect(_on_changed)   # (a method, not a lambda: hot reload keeps it)


func _on_changed(_p) -> void:
	_refresh()


func _ready() -> void:
	name = "ModifierStack"
	add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	add_child(head)
	var ic := TextureRect.new()
	ic.texture = EditorIcons.get_icon("m_object")
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	head.add_child(ic)
	_title = UI.label("", 16, NeonTheme.HEAD)
	_title.name = "ModTarget"
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.clip_text = true
	head.add_child(_title)
	_add = MenuButton.new()
	_add.name = "AddModifier"
	_add.text = "Add Modifier"
	_add.icon = EditorIcons.get_icon("add")
	_add.flat = false
	_add.focus_mode = FOCUS_NONE
	_add.add_theme_font_size_override("font_size", 14)
	_add.tooltip_text = EditorIcons.tip("Add Modifier", "", "A modifier at the end of the selected ECurve object's stack: worked out on top of it, live -\nits own mesh stays as it is.")
	var pm := _add.get_popup()
	pm.add_theme_font_size_override("font_size", 14)
	for k in MeshMods.TYPES.size():
		var t: Array = MeshMods.TYPES[k]
		pm.add_icon_item(EditorIcons.get_icon(t[2]), t[1], k)
		pm.set_item_tooltip(k, t[3])
	pm.id_pressed.connect(func(id):
		if ed.part:
			mods.add(ed.part, MeshMods.TYPES[id][0]))
	head.add_child(_add)
	_empty = UI.label("Select an ECurve object to see its modifiers.", 14, UI.TEXT_DIM)
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_empty)
	_cards = VBoxContainer.new()
	_cards.name = "ModCards"
	_cards.add_theme_constant_override("separation", 6)
	add_child(_cards)
	_refresh()


func _process(_dt: float) -> void:
	if is_visible_in_tree() and Engine.get_process_frames() % 6 == 0:
		_refresh()


## What the cards are made from (the solid, its modifiers' kinds, folds and names, the model's solids' names, the
## eyedropper, the errors): the cards made again only when it changes.
func _shape() -> String:
	var p: MeshInstance3D = ed.part if ed and is_instance_valid(ed.part) else null
	if p == null:
		return "none"
	var k := [p.get_instance_id(), str(p.name)]
	var st: Array = MeshMods.stack_of(p)
	for i in st.size():
		var m: Dictionary = st[i]
		var q := mods.operand_named(p, str(m.get("object", ""))) if str(m.get("type", "")) == "boolean" else null
		k.append([m.get("type"), m.get("open", true), m.get("on", true), mods.error_of(p, i), q != null and q.visible])
	k.append(ed.parts().map(func(q): return str(q.name)))
	k.append(mods.picking.get("index", -1) if mods.picking.get("part") == p else -1)
	return str(k)


func _refresh() -> void:
	if ed == null or not is_inside_tree():
		return
	var key := _shape()
	if key != _key:
		_key = key
		_build()
	_values()


func _build() -> void:
	for c in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	var p: MeshInstance3D = ed.part if is_instance_valid(ed.part) else null
	_add.disabled = p == null
	_title.text = str(p.name) if p else "(no ECurve object)"
	var st: Array = MeshMods.stack_of(p) if p else []
	_empty.visible = p == null or st.is_empty()
	_empty.text = "Select an ECurve object to see its modifiers." if p == null else "No modifiers: Add Modifier puts one on %s." % p.name
	for i in st.size():
		_cards.add_child(_card(p, i, st[i]))


func _card(p: MeshInstance3D, i: int, m: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.name = "Mod%d" % i
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(NeonTheme.BG_LIGHT, 0.85)
	sb.border_color = Color(NeonTheme.CYAN, 0.45 if m.get("on", true) else 0.18)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(6)
	card.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	card.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 3)
	col.add_child(head)
	var open: bool = m.get("open", true)
	head.add_child(_icon("Fold", "down" if open else "next", "Fold" if open else "Unfold", "Its settings shown or folded away.", func(): mods.set_open(p, i, not open)))
	var ic := TextureRect.new()
	ic.texture = EditorIcons.get_icon(MeshMods.type_icon(m))
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.tooltip_text = MeshMods.type_name(str(m.get("type", "")))
	ic.mouse_filter = Control.MOUSE_FILTER_STOP
	head.add_child(ic)
	var nm := LineEdit.new()
	nm.name = "Name"
	nm.text = str(m.get("name", ""))
	nm.add_theme_font_size_override("font_size", 14)
	nm.size_flags_horizontal = SIZE_EXPAND_FILL
	nm.custom_minimum_size.x = 60
	nm.tooltip_text = EditorIcons.tip("Name", "Enter", "The modifier's name (yours to choose).")
	var was := str(m.get("name", ""))   # (its name when the card was made: a card made stale by a rebuild renames nothing)
	var mine := func() -> bool: return is_instance_valid(p) and i < MeshMods.stack_of(p).size() and str(MeshMods.stack_of(p)[i].get("name", "")) == was
	nm.text_submitted.connect(func(t):
		if mine.call():
			mods.set_field(p, i, "name", t.strip_edges())
		nm.release_focus())
	nm.focus_exited.connect(func():
		if mine.call() and nm.text.strip_edges() != was:
			mods.set_field(p, i, "name", nm.text.strip_edges()))
	head.add_child(nm)
	var on := _icon("Show", "visible" if m.get("on", true) else "eye_off", "Show in the view", "The modifier on (worked out, shown and saved) or off (skipped).", func():
		if is_instance_valid(p) and i < MeshMods.stack_of(p).size():
			mods.set_field(p, i, "on", not MeshMods.stack_of(p)[i].get("on", true)))
	head.add_child(on)
	head.add_child(_icon("Up", "up", "Move up", "Worked out earlier.", func(): mods.move(p, i, -1)))
	head.add_child(_icon("Down", "down", "Move down", "Worked out later.", func(): mods.move(p, i, 1)))
	var more := MenuButton.new()
	more.name = "More"
	EditorIcons.small(more, "menu", EditorIcons.tip("More", "", "Apply (made part of the ECurve object's own mesh), Duplicate, Delete."))
	var pm := more.get_popup()
	pm.add_theme_font_size_override("font_size", 14)
	pm.add_icon_item(EditorIcons.get_icon("apply"), "Apply", 0)
	pm.set_item_tooltip(0, "Made part of the ECurve object's own mesh, and taken off the stack (Ctrl+Z undoes it).")
	pm.add_icon_item(EditorIcons.get_icon("duplicate"), "Duplicate", 1)
	pm.add_icon_item(EditorIcons.get_icon("delete"), "Delete", 2)
	pm.id_pressed.connect(_more.bind(p, i))
	head.add_child(more)
	head.add_child(_icon("Remove", "delete", "Delete", "The modifier taken off the stack.", func(): mods.remove(p, i)))
	if not open:
		return card
	match str(m.get("type", "")):
		"boolean":
			_boolean_body(col, p, i, m)
		"mirror":
			_mirror_body(col, p, i, m)
	var err := mods.error_of(p, i)
	if err != "":
		var e := UI.label("Can't: " + err + ".", 14, Color(1.0, 0.45, 0.4))
		e.name = "Error"
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.custom_minimum_size.x = 160
		col.add_child(e)
	return card


func _boolean_body(col: VBoxContainer, p: MeshInstance3D, i: int, m: Dictionary) -> void:
	var ops := HBoxContainer.new()
	ops.name = "Operation"
	ops.add_theme_constant_override("separation", 2)
	var grp := ButtonGroup.new()
	for op in MeshMods.OPS:
		var b := Button.new()
		b.name = str(op).capitalize()
		b.toggle_mode = true
		b.button_group = grp
		b.focus_mode = FOCUS_NONE
		b.text = MeshMods.OP_LABEL[op]
		b.icon = EditorIcons.get_icon({"intersection": "m_intersect", "union": "m_union", "difference": "m_difference"}[op])
		b.add_theme_font_size_override("font_size", 14)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.tooltip_text = EditorIcons.tip(MeshMods.OP_LABEL[op], "", {"intersection": "Only what this ECurve object and the operand share.",
			"union": "This ECurve object and the operand made one.", "difference": "The operand taken away from this ECurve object."}[op])
		b.set_meta("op", op)
		b.pressed.connect(func(): mods.set_field(p, i, "op", op))
		ops.add_child(b)
	col.add_child(ops)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var l := UI.label("Operand", 14, UI.TEXT_DIM)
	row.add_child(l)
	var ob := OptionButton.new()
	ob.name = "Operand"
	ob.focus_mode = FOCUS_NONE
	ob.size_flags_horizontal = SIZE_EXPAND_FILL
	ob.clip_text = true
	ob.custom_minimum_size.x = 80
	ob.add_theme_font_size_override("font_size", 14)
	ob.get_popup().add_theme_font_size_override("font_size", 14)
	ob.tooltip_text = EditorIcons.tip("Operand", "", "The ECurve object it works with (hidden when picked: it's part of this one now - its eye shows it).")
	ob.add_item("(none)")
	ob.set_item_metadata(0, "")
	for q: MeshInstance3D in ed.parts():
		if q != p:
			ob.add_item(str(q.name))
			ob.set_item_metadata(ob.item_count - 1, str(q.name))
	ob.item_selected.connect(func(k): mods.set_field(p, i, "object", str(ob.get_item_metadata(k))))
	row.add_child(ob)
	var pick := _icon("Eyedropper", "picker", "Eyedropper", "Click it, then the ECurve object in the view (or the ECurve objects list) to use as the operand.", func(): mods.pick_operand(p, i))
	pick.toggle_mode = true
	pick.set_pressed_no_signal(mods.picking.get("part") == p and int(mods.picking.get("index", -1)) == i)
	row.add_child(pick)
	var q := mods.operand_named(p, str(m.get("object", "")))
	var eye := _icon("OperandEye", "visible" if q and q.visible else "eye_off", "Show the operand", "The operand shown in the view (to move or reshape it) or hidden.", func():
		var o := mods.operand_named(p, str(MeshMods.stack_of(p)[i].get("object", "")))
		if o:
			o.visible = not o.visible
			ed._fill_parts()
			ed.view.request()
			_key = ""
			_refresh())
	eye.disabled = q == null
	row.add_child(eye)
	col.add_child(row)


func _mirror_body(col: VBoxContainer, p: MeshInstance3D, i: int, m: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.name = "Axes"
	row.add_theme_constant_override("separation", 2)
	row.add_child(UI.label("Axis", 14, UI.TEXT_DIM))
	for a in 3:
		var b := Button.new()
		b.name = "XYZ"[a]
		b.text = "XYZ"[a]
		b.toggle_mode = true
		b.focus_mode = FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_pressed_color", EditorIcons.AX[a])
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.tooltip_text = EditorIcons.tip("Mirror across " + "XYZ"[a], "", "Mirrored across the ECurve object's own %s axis." % "XYZ"[a])
		b.toggled.connect(func(v):
			var ax: Array = (MeshMods.stack_of(p)[i].get("axes", [false, false, false]) as Array).duplicate()
			ax[a] = v
			mods.set_field(p, i, "axes", ax))
		row.add_child(b)
	col.add_child(row)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	var clip := CheckBox.new()
	clip.name = "Clip"
	clip.text = "Clipping"
	clip.focus_mode = FOCUS_NONE
	clip.add_theme_font_size_override("font_size", 14)
	clip.tooltip_text = EditorIcons.tip("Clipping", "", "Points can't cross the mirror's plane; points on it stay on it.")
	clip.toggled.connect(func(v): mods.set_field(p, i, "clip", v))
	row2.add_child(clip)
	row2.add_child(UI.label("Merge", 14, UI.TEXT_DIM))
	var merge := SpinBox.new()
	merge.name = "Merge"
	merge.min_value = 0.0
	merge.max_value = 1.0
	merge.step = 0.0001
	merge.custom_minimum_size.x = 80
	merge.size_flags_horizontal = SIZE_EXPAND_FILL
	merge.tooltip_text = EditorIcons.tip("Merge distance", "", "Points this close to the mirror's plane are joined with their twins (no seam).")
	merge.value_changed.connect(func(v): mods.set_field(p, i, "merge", v))
	row2.add_child(merge)
	col.add_child(row2)


## The cards' values brought up to date (no signals: nothing is set back).
func _values() -> void:
	var p: MeshInstance3D = ed.part if is_instance_valid(ed.part) else null
	if p == null:
		return
	var st: Array = MeshMods.stack_of(p)
	for i in mini(st.size(), _cards.get_child_count()):
		var m: Dictionary = st[i]
		var card := _cards.get_child(i)
		var nm := card.find_child("Name", true, false) as LineEdit
		if nm and not nm.has_focus():
			nm.text = str(m.get("name", ""))
		var on := card.find_child("Show", true, false) as Button
		if on:
			on.icon = EditorIcons.get_icon("visible" if m.get("on", true) else "eye_off")
		var ops := card.find_child("Operation", true, false)
		if ops:
			for b: Button in ops.get_children():
				b.set_pressed_no_signal(str(b.get_meta("op")) == str(m.get("op", "")))
		var ob := card.find_child("Operand", true, false) as OptionButton
		if ob:
			for k in ob.item_count:
				if str(ob.get_item_metadata(k)) == str(m.get("object", "")):
					ob.select(k)
		var ax := card.find_child("Axes", true, false)
		if ax:
			for a in 3:
				(ax.get_node("XYZ"[a]) as Button).set_pressed_no_signal(bool((m.get("axes", [false, false, false]) as Array)[a]))
		var clip := card.find_child("Clip", true, false) as CheckBox
		if clip:
			clip.set_pressed_no_signal(bool(m.get("clip", true)))
		var merge := card.find_child("Merge", true, false) as SpinBox
		if merge and not merge.get_line_edit().has_focus():
			merge.set_value_no_signal(float(m.get("merge", 0.001)))


## The card's menu: Apply, Duplicate, Delete.
func _more(id: int, p: MeshInstance3D, i: int) -> void:
	match id:
		0:
			mods.apply(p, i)
		1:
			mods.duplicate_mod(p, i)
		2:
			mods.remove(p, i)


func _icon(nm: String, icon: String, title: String, help: String, cb: Callable) -> Button:
	var b := Button.new()
	b.name = nm
	EditorIcons.small(b, icon, EditorIcons.tip(title, "", help), 26)
	b.pressed.connect(cb)
	return b
