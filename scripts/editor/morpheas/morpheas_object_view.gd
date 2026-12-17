extends VBoxContainer
## Tools > Object's View section (the user, 2026-12-17: "add the object views ... wireframe, solid or rendered view, which
## is how the object is displayed in the viewport, together with ... the wire color ... synchronized well with the
## right-click menu"): the selected ECurve objects drawn rendered, solid or as a wireframe - each object its own, whatever
## the view's shading - and their wire colour. The same calls as the right-click menu's "Object: ..." entries
## (ct_ops.gd set_display / pick_wire_color / display_is), and both read the objects themselves: one state, always alike.
## No class name (live reload): loaded by path, made by Morpheas when its Object tab lacks it (morpheas.gd _process).

const MODES := [["rendered", "visible", "Rendered", "The selected objects drawn with their materials, as the game shows them."],
	["solid", "m_cv_ol_solid", "Solid", "The selected objects drawn plain white under the lights - their shape alone."],
	["wire", "m_cv_wire", "Wireframe", "The selected objects drawn as their lines alone, seen through - the rest as the view shows them."]]

var m: Control   # Morpheas


func setup(morpheas: Control) -> void:
	m = morpheas
	name = "ObjectView"
	add_theme_constant_override("separation", 3)
	add_child(EditorIcons.tipped(UI.section("VIEW"), EditorIcons.tip("Object view", "", "How the selected ECurve objects are drawn in the viewport - each object its own, whatever the view's shading. The right-click menu has the same.")))
	var row := HBoxContainer.new()
	row.name = "Modes"
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	for md in MODES:
		var b := Button.new()
		b.name = str(md[0]).capitalize()
		b.text = str(md[2])
		b.icon = EditorIcons.get_icon(str(md[1]))
		b.expand_icon = false
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 14)
		b.tooltip_text = EditorIcons.tip("Object view: " + str(md[2]).to_lower(), "", str(md[3]))
		b.pressed.connect(func(): _set_mode(str(md[0])))
		row.add_child(b)
	var wr := HBoxContainer.new()
	wr.name = "Wire"
	wr.add_theme_constant_override("separation", 6)
	add_child(wr)
	var wb := Button.new()
	wb.name = "WireColour"
	wb.text = "Wire colour"
	wb.icon = EditorIcons.get_icon("paint")
	wb.focus_mode = Control.FOCUS_NONE
	wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wb.add_theme_font_size_override("font_size", 14)
	wb.tooltip_text = EditorIcons.tip("Wire colour", "", "The colour of the selected objects' lines when they're drawn as a wireframe - a colour picker, shown live.")
	wb.pressed.connect(func():
		var ct := _ct()
		if ct:
			ct.pick_wire_color())
	wr.add_child(wb)
	var sw := ColorRect.new()
	sw.name = "Swatch"
	sw.custom_minimum_size = Vector2(28, 20)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.tooltip_text = wb.tooltip_text
	wr.add_child(sw)
	var t := Timer.new()   # (the selection or the right-click menu changed it: the buttons follow - a few times a second, cheap)
	t.wait_time = 0.2
	t.autostart = true
	t.timeout.connect(sync)
	add_child(t)
	sync()


func _ct() -> Object:
	var ed: Variant = m.model.ed if m and m.get("model") and m.model.get("ed") else null
	return ed.get("curve_tools") if is_instance_valid(ed) and ed is Object else null


func _set_mode(mode: String) -> void:
	var ct := _ct()
	if ct and not ct.set_display(mode) and m.model.ed.has_method("_say"):
		m.model.ed._say("Object view: select objects first." if (ct.view_targets() as Array).is_empty() else "Object view: %s already." % mode)
	sync()


## The OBJECT heading says what the selected object is - "OBJECT · PROCEDURAL" (a part as its code makes it) or
## "OBJECT · ECURVE" - and an ECurve object made from a code part gets "Revert to procedural object" under it: the
## right-click menus' "Convert back to procedural mesh" (the user, 2026-12-17).
func _kind_head(ct: Object) -> void:
	var head := get_parent().get_node_or_null("Transform") if get_parent() else null
	if head == null:
		return
	var lab := head.get_child(0) as Label if head.get_child_count() > 0 else null
	var ed: Variant = m.model.ed if is_instance_valid(m) and m.get("model") else null
	var p: Variant = ed.get("part") if is_instance_valid(ed) else null
	var kind := ""
	if is_instance_valid(p) and p is Node:   # (validity first: a part freed a moment ago can't even be asked its type)
		if (p as Node).has_meta("eco"):
			kind = "MESH" if load("res://scripts/editor/morpheas/morpheas_mesh_obj.gd").is_mesh_node(p) else "ECURVE"
		elif (p as Node).has_meta("ec_reference") or (p as Node).has_meta("morpheas_part"):
			kind = "PROCEDURAL"
	if lab:
		var t := "OBJECT" + ("  ·  " + kind if kind != "" else "")
		if lab.text != t:
			lab.text = t
			lab.tooltip_text = EditorIcons.tip("Object" + (" - " + kind.to_lower() if kind != "" else ""), "",
				{"PROCEDURAL": "A part as the asset's code makes it (a plain mesh). Tab: made an ECurve object to edit.",
				"ECURVE": "An ECurve object - its vertices, edges and faces edited in Edit mode (Tab).",
				"MESH": "A mesh object - its polygons edited as a mesh in Edit mode (Tab): extrude, inset, bevel, loop cut... Level subdivides it, Smooth shades it smooth."}.get(kind, "The selected object's name, where it is (location), how it's turned (rotation) and its size (scale)."))
	var b := head.get_node_or_null("ToCode") as Button
	if b == null:
		b = Button.new()
		b.name = "ToCode"
		b.text = "Revert to procedural object"
		b.icon = EditorIcons.get_icon("m_revert")
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		b.tooltip_text = EditorIcons.tip("Revert to procedural object", "", "The selected ECurve objects made from the code's parts given back as the code makes them - every edit on them dropped, the ECurve objects gone. The same as the right-click menus' Convert back to procedural mesh; undo brings them back.")
		b.pressed.connect(func():
			var c := _ct()
			if c:
				c.to_code())
		head.add_child(b)
		head.move_child(b, mini(1, head.get_child_count() - 1))
	b.visible = ct != null and ct.has_method("action_ok") and bool(ct.action_ok("code_sel"))
	var bm := head.get_node_or_null("ToMesh") as Button   # (Convert to mesh - the right-click menus' too)
	if bm == null:
		bm = Button.new()
		bm.name = "ToMesh"
		bm.text = "Convert to mesh"
		bm.icon = EditorIcons.get_icon("m_to_mesh")
		bm.focus_mode = Control.FOCUS_NONE
		bm.add_theme_font_size_override("font_size", 14)
		bm.tooltip_text = EditorIcons.tip("Convert to mesh", "", "The selected objects - a part as the code makes it, an ECurve object - made mesh objects: their polygons as they're drawn now, edited as a mesh (Tab). The same as the right-click menus' Convert to mesh; undo brings them back.")
		bm.pressed.connect(func():
			var c := _ct()
			if c:
				c.to_mesh())
		head.add_child(bm)
		head.move_child(bm, mini(b.get_index() + 1, head.get_child_count() - 1))
	bm.visible = ct != null and ct.has_method("action_ok") and bool(ct.action_ok("mesh_sel"))


## The buttons as the selected objects are (lit: the view they all have; none lit - a mix, or nothing picked).
func sync() -> void:
	if not is_visible_in_tree():
		return
	var ct := _ct()
	_kind_head(ct)
	var objs: Array = ct.view_targets() if ct and ct.has_method("view_targets") else []
	var row := get_node_or_null("Modes")
	for md in MODES:
		var b := row.get_node_or_null(str(md[0]).capitalize()) as Button if row else null
		if b:
			b.disabled = objs.is_empty()
			b.set_pressed_no_signal(not objs.is_empty() and bool(ct.display_is(str(md[0]))))
	var wb := get_node_or_null("Wire/WireColour") as Button
	var sw := get_node_or_null("Wire/Swatch") as ColorRect
	if wb:
		wb.disabled = objs.is_empty()
	if sw:
		sw.visible = not objs.is_empty()
		if not objs.is_empty():
			sw.color = load("res://scripts/editor/mesh/object_display.gd").wire_color_of(objs.back())
