extends RefCounted
## Morpheas's top toolbar (since 2026-12-10; the node "TopToolbar"): the old header and the viewport's toolbar merged into
## one bar - every control Morpheas has on top in it, nothing outside it, each BAR_H tall (double the old icon buttons,
## their glyphs ICON_PX): on the left the X, the tools' drop-down, the Object / Edit mode drop-down and - in Edit mode -
## the select modes (vertex, edge, face, auto), then the gizmo's toggle; Undo / Redo; the viewport's tools (ECurves' toolbar, in one row: what
## doesn't fit goes into More); Revert and Save (the model's Save while modelling) - every button one square,
## the drop-downs one width (the tools' and the mode's at their own sizes) (fit(): one rule, applied each frame); More (the least
## used: New asset, Duplicate, the panels' switches, the docs, the tutorial, the model's file and variant actions - and
## the viewport's tools that didn't fit); the FPS counter docked at the right end. The status line is under the viewport
## (beside the build's counts); the panels' captions are gone (nothing left for them to label).
## The code and the debugger's panels, the Modifiers tool and Cyclops's eye are gone from Morpheas (the asset's files
## kept out of sight - the builds read them). apply() lays it all out - on a Morpheas just built and, live, on
## one built by older code (Morpheas calls it while its meta "layout_bar" isn't VERSION); tick() (each frame, the link)
## keeps the tools' row to one line. No class name: loaded by path.
##   load("res://scripts/editor/morpheas/morpheas_bar.gd").apply(morpheas)

const VERSION := "bar_1210r"
## Every control's height in the bar and the icons' glyphs (halved 2026-12-10, the user: "decreas the button size in
## toolbars to half" - from 56 / 40; then "increase buttons size in toolbar by 30%": 36 / 26).
const BAR_H := 47    # (36, then 30% bigger - the user, 2026-12-10: "increase its items size by 30%")
const ICON_PX := 34
## The text in the bar: the tools' drop-down's, the other drop-downs' (the mode's, the falloff's).
const TITLE_PX := 20
const TEXT_PX := 18
## The FPS counter's slot: its readout (two lines), then its graph - both BAR_H tall.
const FPS_LABEL_W := 96.0
const FPS_GRAPH_W := 140.0
const FPS_PX := 14
## What goes into More (the least used): the header's own, by node name.
const TO_MORE := ["PanelSwitches", "DocsButton", "TutorialButton"]


## The bar laid out (idempotent): the panels retired, the rows merged, the sizes doubled.
static func apply(m: Control) -> void:
	m.set_meta("layout_bar", VERSION)
	var bar := _bar(m)
	var kept := m.get_node_or_null("KeptOutOfSight") as Control
	if bar == null or kept == null or m.get("model") == null or m.model.ed == null:
		return
	if m.has_meta("cyclops"):   # (a Cyclops left over the old code panel by older code: gone)
		var cy: Variant = m.get_meta("cyclops")
		if is_instance_valid(cy) and cy is Node:
			var panel := (cy as Node).get_parent()
			(panel if panel and panel.name == "CyclopsPanel" else cy as Node).queue_free()
		m.remove_meta("cyclops")
	_retire_panel(m, "code", kept, "")
	_retire_panel(m, "dock", kept, "MorpheasDebugger")
	_drop_search(m)
	_drop_modifiers(m, kept)
	_merge(m, bar)
	_status_line(m)
	_size(m, bar)
	_strips(m)


## The bar: the header, named TopToolbar (Header before 2026-12-10).
static func _bar(m: Control) -> HBoxContainer:
	var b := m.find_child("TopToolbar", true, false) as HBoxContainer
	if b == null:
		b = m.find_child("Header", true, false) as HBoxContainer
		if b:
			b.name = "TopToolbar"
	return b


## A panel taken off Morpheas's UI: its body kept out of sight (still the code's buffer the builds read / the debugger's
## tabs, unused), its frame gone, its switch with it.
static func _retire_panel(m: Control, id: String, kept: Control, body_name: String) -> void:
	var P = m.get("panels")
	if P == null or not P.panels.has(id):
		return
	var e: Dictionary = P.panels[id]
	var body: Control = e["body"]
	var wrap: Control = e["wrap"]
	if is_instance_valid(body):
		if body_name != "":
			body.name = body_name
		if body.get_parent():
			body.get_parent().remove_child(body)
		kept.add_child(body)
	if is_instance_valid(wrap) and wrap.get_parent():
		wrap.get_parent().remove_child(wrap)
		wrap.queue_free()
	P.panels.erase(id)
	P.order.erase(id)
	if P.maxed == id:
		P.maxed = ""
	var sw = P.get("_switches")
	if is_instance_valid(sw) and sw is Control:
		var b := (sw as Control).get_node_or_null("Switch_" + id)
		if b:
			b.get_parent().remove_child(b)
			b.queue_free()


## The old dock's find in files: gone.
static func _drop_search(m: Control) -> void:
	var d = m.get("_dock")
	if d != null and is_instance_valid(d) and d is TabContainer:
		var s := (d as TabContainer).get_node_or_null("Search")
		if s:
			s.get_parent().remove_child(s)
			s.queue_free()


## The Modifiers tool gone (its tab; the recipe's steps panel it held kept out of sight - the recipe runs on).
static func _drop_modifiers(m: Control, kept: Control) -> void:
	var tabs := m.find_child("ToolTabs", true, false) as TabContainer
	var mt := tabs.get_node_or_null("Modifiers") if tabs else null
	if mt == null:
		return
	var st = m.get("steps_panel")
	if is_instance_valid(st) and st is Control and mt.is_ancestor_of(st):
		st.get_parent().remove_child(st)
		kept.add_child(st)
	tabs.remove_child(mt)
	mt.queue_free()


## The Snap enable toggle (made when missing; "SnapToggle"): ec_actions.gd's entry "ec_snap" - its icon, words and key;
## toggled, CurveTools.set_snap (a method, not a lambda: a hot reload leaves nothing stale). Null: no ECurves editor.
static func _snap_toggle(bar: HBoxContainer, ed: Control) -> Button:
	var ct: Variant = ed.get("curve_tools")
	if ct == null or not is_instance_valid(ct) or not (ct as Object).has_method("set_snap"):
		return null
	var sn := bar.find_child("SnapToggle", true, false) as Button
	if sn == null:
		var A: GDScript = load("res://scripts/editor/ecurve/ec_actions.gd")
		var e: Array = A.find("ec_snap")
		if e.is_empty():
			return null
		sn = Button.new()
		sn.name = "SnapToggle"
		sn.toggle_mode = true
		sn.focus_mode = Control.FOCUS_NONE
		EditorIcons.dress(sn, str(e[A.ICON]), EditorIcons.tip(str(e[A.LABEL]), Keybinds.keys_text(str(e[A.KEY])), str(e[A.TIP])))
		sn.toggled.connect(Callable(ct, "set_snap"))
	sn.set_meta("keep_shown", true)
	sn.visible = true
	sn.set_pressed_no_signal(bool((ct as Object).get_meta("snap_on", true)))
	return sn


## The Occlude toggle (made when missing; "OccludeToggle" - the user, 2026-12-10: "i want the edges to be occluded by
## the geometry, add a button in toolbar that disables and enables this"): on, Edit mode's edges and vertices are hidden
## behind the geometry; off, drawn over everything. Toggled: CurveTools.set_occlude.
static func _occ_toggle(bar: HBoxContainer, ed: Control) -> Button:
	var ct: Variant = ed.get("curve_tools")
	if ct == null or not is_instance_valid(ct) or not (ct as Object).has_method("set_occlude"):
		return null
	var b := bar.find_child("OccludeToggle", true, false) as Button
	if b == null:
		b = Button.new()
		b.name = "OccludeToggle"
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		EditorIcons.dress(b, "m_cv_wire", EditorIcons.tip("Hide edges behind geometry", "", "On: Edit mode's edges and vertices are hidden where the geometry covers them. Off: drawn over everything (see-through)."))
		b.toggled.connect(Callable(ct, "set_occlude"))
	ed.set_meta("occ_btn", b)
	b.set_meta("keep_shown", true)
	b.visible = true
	b.set_pressed_no_signal(bool((ct as Object).call("occlude_on")))
	return b


## Everything into the bar, in its order; the least used into More's holder.
static func _merge(m: Control, bar: HBoxContainer) -> void:
	bar.add_theme_constant_override("separation", 6)
	var ed: Control = m.model.ed
	var tb: Control = ed.get("_toolbar")
	var mode: Control = ed.get("_mode_btn")
	var link: Node = m.call("_link")
	# (the old gaps that kept the FPS counter's corner clear, Cyclops's eye, Edit source code - their tools gone from Talos)
	for n in ["FpsGapBefore", "FpsGapAfter", "CyclopsGap", "CyclopsButton", "EditSource"]:
		var g := bar.find_child(n, true, false)
		if g:
			g.get_parent().remove_child(g)
			g.queue_free()
	for c in bar.get_children():
		if c is Button and (c as Button).icon == EditorIcons.get_icon("docs"):
			c.name = "DocsButton"
	# The tools' row: one line in a clip (what doesn't fit, More lists - hidden_tools()).
	var clip := m.find_child("ToolsClip", true, false) as Control   # (in the second row since 2026-12-10)
	if clip == null:
		clip = Control.new()
		clip.name = "ToolsClip"
		clip.clip_contents = true
		clip.mouse_filter = Control.MOUSE_FILTER_PASS
		clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip.custom_minimum_size = Vector2(BAR_H, BAR_H)   # (each time: one made at the old size takes the new)
	if tb and tb.get_parent() != clip:
		tb.get_parent().remove_child(tb)
		clip.add_child(tb)
		tb.position = Vector2.ZERO
	# The second row (2026-12-10, the user: "add also a second row to the toolbar"): the mode's tools - the select modes
	# (one drop-down) and the tools' row. Under the bar, made if missing.
	var row2 := _row2(bar)
	var picks: Array = []
	var sel: Array = []
	var kinds: Variant = ed.get("_kind_btns")   # (ECurves' own - by reference: a fresh build's aren't found by name yet)
	for b in (kinds if kinds is Array else []) + [ed.get("_auto_btn")]:
		if is_instance_valid(b) and b is Button:
			sel.append(b)
	var BG: GDScript = load(BAR_GROUP)
	# (the select modes: four toggles in a row again - the user: "ungroud the select mode buttons"; a drop-down of them
	# made before taken apart)
	var old_grp := (row2 if row2 else bar).get_node_or_null("SelectModes")
	if old_grp:
		for b in BG.held(old_grp):
			b.get_parent().remove_child(b)
			(row2 if row2 else bar).add_child(b)
		old_grp.get_parent().remove_child(old_grp)
		old_grp.queue_free()
	var sel_grp: Control = null
	if not sel.is_empty():
		sel_grp = (row2 if row2 else bar).get_node_or_null("SelectButtons") as Control
		if sel_grp == null:
			sel_grp = HBoxContainer.new()
			sel_grp.name = "SelectButtons"
		for b in sel:
			if (b as Node).get_parent() != sel_grp:
				if (b as Node).get_parent():
					(b as Node).get_parent().remove_child(b)
				sel_grp.add_child(b)
	# The gizmo's toggle (ECurves' own: the move arrows, turn rings and scale boxes on the selection - Object and Edit
	# mode) beside them, always shown (the right-click menu has it too: kept from being hidden as its twin).
	var gz: Variant = ed.get("_gizmo_btn")
	if is_instance_valid(gz) and gz is Button:
		(gz as Button).name = "GizmoToggle"
		(gz as Button).set_meta("keep_shown", true)
		(gz as Button).visible = true
		(gz as Button).set_pressed_no_signal(bool(ed.get("gizmo_on")))
		picks.append(gz)
	# Snap enable (§4.5 - ECurves' one snapping switch: moves land on other objects' vertices and line up with them;
	# Ctrl held: the other way) beside the gizmo's toggle, in its style - from the action registry's entry.
	var sn := _snap_toggle(bar, ed)
	if sn != null:
		picks.append(sn)
	var oc := _occ_toggle(bar, ed)
	if oc != null:
		picks.append(oc)
	var more := _more(bar, link)
	var holder := _holder(bar)
	var seq: Array = [bar.get_node_or_null("TalosExit"), bar.get_node_or_null("TalosTitle"), mode]
	seq.append_array(picks)
	var pt0 := m.find_child("PreviewTools", true, false)   # (the view's items - assets, ground, bones, local view, inside: row 1)
	seq.append_array([_sep(bar, "SepMode"), bar.get_node_or_null("TalosUndo"), bar.get_node_or_null("TalosRedo"), _sep(bar, "SepUndo"),
		pt0, _sep(bar, "SepView"), clip if row2 == null else _fill(bar), _sep(bar, "SepTools"), bar.find_child("CodeActions", true, false),
		bar.find_child("ModelActions", true, false), _sep(bar, "SepActs"), more, _fps_slot(bar), holder])
	if row2 != null:
		for c in [sel_grp, _sep(row2, "SepSelect"), clip]:
			if c == null:
				continue
			if c.get_parent() != row2:
				if c.get_parent():
					c.get_parent().remove_child(c)
				row2.add_child(c)
		if sel_grp:
			row2.move_child(sel_grp, 0)
			row2.move_child(row2.get_node("SepSelect"), 1)
		row2.move_child(clip, row2.get_child_count() - 1)
	elif sel_grp:
		picks.push_front(sel_grp)
	# What the right-click menu has is off the bar (the user, 2026-12-10: "anything that appears in right click menu does
	# not need to be also in top toolbar"): the select modes, Object / Edit, the gizmo's toggle (the tools: ct_view._sync_bar).
	if bool(Engine.get_meta("bar_no_menu_twins", true)):
		# (the Object / Edit mode drop-down stays on the bar: the user, 2026-12-11 - "no object and edit mode" - it's how
		# you see which mode you're in and the way into Edit mode)
		for c in [sel_grp, row2.get_node_or_null("SepSelect") if row2 else null, gz, oc]:   # (and the occlusion
			# toggle - "move also wireframe and hide edges behind geometry to the right click menu")
			if c is CanvasItem and is_instance_valid(c):
				(c as CanvasItem).visible = false
	var i := 0
	for c in seq:
		if c == null or not is_instance_valid(c):
			continue
		if c.get_parent() != bar:
			if c.get_parent():
				c.get_parent().remove_child(c)
			bar.add_child(c)
		bar.move_child(c, i)
		i += 1
	# The least used into More: the panels' switches, the docs, the tutorial; New asset and Duplicate; the model's
	# file and variant actions but its Save.
	for n in TO_MORE:
		var c := bar.get_node_or_null(n)
		if c:
			_to_holder(c, holder, "")
	var acts := bar.find_child("CodeActions", true, false)
	if acts:
		for c in acts.get_children():
			var tip := str((c as Control).tooltip_text) if c is Control else ""
			if c is Button and (tip.begins_with("New asset") or tip.begins_with("Duplicate as new asset")):
				_to_holder(c, holder, "CodeActions")
	var macts := bar.find_child("ModelActions", true, false)
	var save_btn: Variant = ed.get("_save_btn")
	if macts:
		for c in macts.get_children():
			if c != save_btn:
				_to_holder(c, holder, "ModelActions")
	# (the proportional group - its falloff and radius aren't buttons More could list - first in the tools' row after
	# the generator's: what's last goes into More first)
	# The view toggles (ground, bones, wireframe) buttons of their own among the view's items (the user, 2026-12-10:
	# "ungroup the show button" - a Show drop-down made before is taken apart, its buttons put back where it was).
	if pt0 is Control:
		var g := pt0.get_node_or_null("ViewToggles")
		if g:
			var at_g: int = g.get_index()
			for b in BG.held(g):
				b.get_parent().remove_child(b)
				pt0.add_child(b)
				pt0.move_child(b, at_g)
				at_g += 1
				(b as Control).visible = true
			pt0.remove_child(g)
			g.queue_free()
	if tb:
		var at := 0
		var pt := tb.get_node_or_null("PreviewTools")
		if pt:
			at = pt.get_index() + 1
		for c in [ed.get("_prop_btn"), ed.get("_falloff"), ed.get("_radius"), ed.get("_connected")]:
			if is_instance_valid(c) and c is Control and (c as Node).get_parent() == tb:
				tb.move_child(c, at)
				at += 1
	var pb := m.find_child("PreviewBar", true, false) as Control
	if pb:
		pb.visible = false   # (emptied: the viewport's tools are the bar's)


static func _to_holder(c: Node, holder: Node, group: String) -> void:
	if c.get_parent() == holder:
		return
	c.set_meta("bar_group", group)
	c.get_parent().remove_child(c)
	holder.add_child(c)


static func _holder(bar: Control) -> Control:
	var h := bar.get_node_or_null("MoreKept") as Control
	if h == null:
		h = Control.new()
		h.name = "MoreKept"
		h.visible = false   # (out of sight: More's menu presses them - their tooltips, keys and states as they are)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


const BAR_GROUP := "res://scripts/editor/morpheas/bar_group.gd"


## The bar's second row (the mode's tools) under it - null where the bar isn't in a column (it stays one row).
static func _row2(bar: Control) -> HBoxContainer:
	var col := bar.get_parent()
	if not col is VBoxContainer:
		return null
	if bool(Engine.get_meta("bar_one_row", true)):   # (one row again - the user, 2026-12-10: "make top toolbar one row
		var old := col.get_node_or_null("TopToolbar2")   # again"): a second row made before emptied into the first, gone
		if old != null:
			for c in old.get_children():
				old.remove_child(c)
				if c.name == "SepSelect":
					c.queue_free()
				else:
					bar.add_child(c)
			col.remove_child(old)
			old.queue_free()
		return null
	var r := col.get_node_or_null("TopToolbar2") as HBoxContainer
	if r == null:
		r = HBoxContainer.new()
		r.name = "TopToolbar2"
		col.add_child(r)
	r.add_theme_constant_override("separation", 6)
	if r.get_index() != bar.get_index() + 1:
		col.move_child(r, bar.get_index() + 1)
	return r


## Row 1's stretch (where the tools' row was before the second row): the file actions, More and the FPS at its end.
static func _fill(bar: Control) -> Control:
	var f := bar.get_node_or_null("BarFill") as Control
	if f == null:
		f = Control.new()
		f.name = "BarFill"
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return f


## More: the least used and the tools that didn't fit (morpheas_link.gd fills its menu when it opens).
static func _more(bar: Control, link: Node) -> MenuButton:
	var b := bar.get_node_or_null("MoreButton") as MenuButton
	if b == null:
		b = MenuButton.new()
		b.name = "MoreButton"
		b.flat = false
		b.focus_mode = Control.FOCUS_NONE
		b.icon = EditorIcons.get_icon("menu")
		b.tooltip_text = EditorIcons.tip("More", "", "The rest of the top toolbar: New asset, Duplicate as new asset, the panels (tools, viewport),\nthe docs, the tutorial, the model's files and variants - and the viewport's tools that don't fit in the bar.")
		b.get_popup().add_theme_font_size_override("font_size", 18)
	if link and b.about_to_popup.get_connections().is_empty() and link.has_method("more_fill"):
		b.about_to_popup.connect(Callable(link, "more_fill").bind(b))
		b.get_popup().id_pressed.connect(Callable(link, "more_pressed").bind(b))
	return b


static func _sep(bar: Control, n: String) -> VSeparator:
	var s := bar.get_node_or_null(n) as VSeparator
	if s == null:
		s = VSeparator.new()
		s.name = n
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.custom_minimum_size = Vector2(8, BAR_H)
	return s


## The FPS counter's place in the bar (morpheas_link.gd docks the counter over it while Morpheas shows).
static func _fps_slot(bar: Control) -> Control:
	var s := bar.get_node_or_null("FpsSlot") as Control
	if s == null:
		s = Control.new()
		s.name = "FpsSlot"
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.custom_minimum_size = Vector2((FPS_LABEL_W + FPS_GRAPH_W + 4.0) if Settings.fps_counter else 0.0, BAR_H)
	return s


## The status text (what's open, where it saves, what happened) moved to the line under the viewport, after the
## build's counts.
static func _status_line(m: Control) -> void:
	var note = m.get("_note")
	var stats = m.get("_stats")
	if not (note is Label and stats is Label) or not is_instance_valid(note) or not is_instance_valid(stats):
		return
	var line := (stats as Node).get_parent() as Control
	if line == null:
		return
	if line.name != "StatusLine":
		var row := HBoxContainer.new()
		row.name = "StatusLine"
		row.add_theme_constant_override("separation", 16)
		line.add_child(row)
		line.move_child(row, (stats as Node).get_index())
		line.remove_child(stats)
		row.add_child(stats)
		line = row
	if (note as Node).get_parent() != line:
		(note as Node).get_parent().remove_child(note)
		line.add_child(note)
	(stats as Label).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	(note as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(note as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	(note as Label).add_theme_font_size_override("font_size", 14)
	_one_line(note)


## Edit mode only with something selected (the user's call, 2026-12-10): the mode drop-down's Edit greyed out while
## nothing is - ECurves' own way in (Tab) refuses then too, saying why - and Edit mode left when what it edits is gone.
static func _edit_needs_selection(m: Control) -> void:
	var mdl: Variant = m.get("model")
	var ed: Variant = mdl.get("ed") if mdl else null
	if ed == null or not is_instance_valid(ed):
		return
	var ob := ed.get("_mode_btn") as OptionButton
	if ob == null or not is_instance_valid(ob) or ob.item_count < 2:
		return
	var ct: Variant = ed.get("curve_tools")
	var p: Variant = ed.get("part")
	var any: bool = (is_instance_valid(p) and p != null) or not (ed.call("selected_parts") as Array).is_empty() \
		or (ct != null and not (ct.call("edit_parts") as Array).is_empty())
	if ob.is_item_disabled(1) == any:
		ob.set_item_disabled(1, not any)
	var editing: bool = str(ed.get("mode")) == "edit" or (ct != null and bool(ct.get("ec_edit")))
	if editing and not any and ct != null:
		ct.call("set_edit_mode", false)   # (what it edited deselected or gone: back to Object mode)


## The status line kept to one line: its lines joined, what doesn't fit cut with an ellipsis - the whole of it in its
## tooltip.
static func _one_line(note: Variant) -> void:
	if not is_instance_valid(note) or not note is Label:
		return
	var l := note as Label
	if l.text.contains("\n"):
		l.text = " - ".join(Array(l.text.split("\n", false)).map(func(x): return str(x).strip_edges()))
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.max_lines_visible = 1
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	l.custom_minimum_size.x = 0
	if l.tooltip_text != l.text:
		l.tooltip_text = l.text
		l.mouse_filter = Control.MOUSE_FILTER_PASS


# --- Sizes: one rule for every control of the bar ----------------------------------------------------------

## The sizes fit() gives (a control fitted to other sizes is fitted again).
const FIT := "47/34/260/d"
## The other drop-downs' width (the falloff's...): all one.
const DROP_W := 260
## At their own widths and text (the user's call, 2026-12-10), the bar's height: the tools' drop-down (TalosNav's) and the
## Object / Edit mode's.
const OWN_SIZE := ["TalosTitle", "ModePick"]


## Every control of the bar fitted (fit()) - the tools' row and More's kept ones too. Run by apply() and each frame by
## tick(): a control added to the bar later fits by itself.
static func _size(m: Control, bar: HBoxContainer) -> void:
	var r2 := bar.get_parent().get_node_or_null("TopToolbar2") if bar.get_parent() else null
	for c in bar.get_children() + (r2.get_children() if r2 else []):
		if c is Control:
			fit(c as Control)


## The bar's one rule: an icon button BAR_H square, its glyph ICON_PX, the same padding (no text - its name's in its
## tooltip); a drop-down BAR_H tall and DROP_W wide (its text TEXT_PX) - but the tools' and the mode's (OWN_SIZE), left
## at their own widths and text, BAR_H tall; a field BAR_H tall; a row or group - each of its own fitted.
static func fit(c: Control) -> void:
	if c is Container and not c is Button:
		if c is BoxContainer:
			c.add_theme_constant_override("separation", 6)
		elif c is FlowContainer:
			c.add_theme_constant_override("h_separation", 6)
			c.add_theme_constant_override("v_separation", 0)
		for k in c.get_children():
			if k is Control:
				fit(k as Control)
		return
	if str(c.get_meta("bar_fit", "")) == FIT:
		return
	c.set_meta("bar_fit", FIT)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if c.name == "ToolsClip":
		c.size_flags_vertical = Control.SIZE_FILL
		for k in c.get_children():
			if k is Control:
				fit(k as Control)
		c.set_meta("bar_fit", "")   # (its row checked each time)
	elif c.name == "MoreKept":
		for k in c.get_children():
			if k is Control:
				fit(k as Control)
		c.set_meta("bar_fit", "")
	elif c.name in OWN_SIZE:
		_own_size(c as Button)
	elif c is OptionButton or (c is MenuButton and (c as Button).text != ""):
		var d := c as Button
		var title := c.name == "TalosTitle"
		_boxes(d, 4, 10)
		d.add_theme_font_size_override("font_size", TITLE_PX if title else TEXT_PX)
		d.add_theme_constant_override("icon_max_width", ICON_PX if title else 28)
		d.clip_text = true
		d.custom_minimum_size = Vector2(DROP_W, BAR_H)
		if title:
			if c.has_meta("arrow_room"):   # (its arrow's room on the right: TalosNav's, kept)
				for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
					var sb := d.get_theme_stylebox(st)
					if sb:
						sb.content_margin_right = 10 + TalosNav.ARROW_W
			var ic := TalosNav.big_icon(TalosNav.tool_icon(d.text), ICON_PX)
			if ic:
				d.icon = ic
	elif c is Button:
		var b := c as Button
		b.text = ""
		var pad := (BAR_H - ICON_PX) / 2
		_boxes(b, pad, pad)
		b.expand_icon = true   # (the glyph drawn ICON_PX: the icons' high-density pictures)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", ICON_PX)
		b.custom_minimum_size = Vector2(BAR_H, BAR_H)
	elif c is SpinBox:
		c.custom_minimum_size = Vector2(120, BAR_H)
		(c as SpinBox).get_line_edit().add_theme_font_size_override("font_size", TEXT_PX)
	elif c is VSeparator:
		c.custom_minimum_size = Vector2(8, BAR_H)
	elif c.name == "FpsSlot":
		c.set_meta("bar_fit", "")   # (its width follows the FPS counter's switch)
		c.custom_minimum_size = Vector2((FPS_LABEL_W + FPS_GRAPH_W + 4.0) if Settings.fps_counter else 0.0, BAR_H)
	else:
		c.custom_minimum_size.y = BAR_H


## Its boxes (the compact look) with `v` px above and below the content, `h` beside it.
static func _boxes(b: Button, v: int, h: int) -> void:
	EditorIcons.compact(b, 2)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb := b.get_theme_stylebox(st)
		if sb:
			sb = sb.duplicate()
			sb.content_margin_top = v
			sb.content_margin_bottom = v
			sb.content_margin_left = h
			sb.content_margin_right = h
			b.add_theme_stylebox_override(st, sb)


## The panels' captions ("Tools", "Viewport") gone: the tools' tabs and the viewport say what they are.
## The tools' drop-down and the mode's as they were made (TalosNav.header's; ECurves' toolbar's) - a bar fitted by an
## older version that sized them gets them back.
static func _own_size(d: Button) -> void:
	d.custom_minimum_size = Vector2(0, BAR_H)   # (their own width and text; the bar's height, the text centred in it)
	d.clip_text = false
	d.remove_theme_constant_override("icon_max_width")
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		d.remove_theme_stylebox_override(st)
	if d.name == "TalosTitle":
		d.add_theme_font_size_override("font_size", TITLE_PX)
		if d.has_meta("arrow_room"):   # (its arrow's room: TalosNav's own, made again on the theme's boxes)
			for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
				var sb := d.get_theme_stylebox(st)
				if sb:
					sb = sb.duplicate()
					sb.content_margin_right = maxf(sb.content_margin_right, 0.0) + TalosNav.ARROW_W
					d.add_theme_stylebox_override(st, sb)
		if not d.disabled:
			TalosNav.set_title(d, d.text)
		var tic := TalosNav.big_icon(TalosNav.tool_icon(d.text), ICON_PX)   # (the bar's glyph size, not the header's)
		if tic:
			d.icon = tic
		d.add_theme_constant_override("icon_max_width", ICON_PX)
		var tar := d.get_node_or_null("Arrow") as TextureRect
		if tar:
			tar.texture = TalosNav.big_icon("down", 16)
	else:   # (the mode's: its text as big as the tools' drop-down's, its icons to match - as wide as that text needs)
		d.add_theme_font_size_override("font_size", TITLE_PX)
		EditorIcons.compact(d, 2)
		if d is OptionButton:
			var ob := d as OptionButton
			var icons := ["m_object", "m_edit"]
			var names := ["Object", "Edit"]   # (short: the drop-down as wide as "Object" needs - ECurves names them so too)
			for i in mini(ob.item_count, icons.size()):
				ob.set_item_text(i, names[i])
				var ic := TalosNav.big_icon(icons[i], ICON_PX)
				if ic:
					ob.set_item_icon(i, ic)
			ob.get_popup().add_theme_font_size_override("font_size", TITLE_PX)
			# (the tools' drop-down's arrow - TalosNav's, its size and place - for the OptionButton's own small one)
			var none := Image.create(1, 1, false, Image.FORMAT_RGBA8)
			ob.add_theme_icon_override("arrow", ImageTexture.create_from_image(none))
			ob.add_theme_constant_override("arrow_margin", 0)
			for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
				var sb := ob.get_theme_stylebox(st)
				if sb:
					sb = sb.duplicate()
					sb.content_margin_right = maxf(sb.content_margin_right, 0.0) + TalosNav.ARROW_W
					ob.add_theme_stylebox_override(st, sb)
			var arrow := ob.get_node_or_null("Arrow") as TextureRect
			if arrow == null:
				arrow = TextureRect.new()
				arrow.name = "Arrow"
				arrow.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
				arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
				ob.add_child(arrow)
			arrow.texture = TalosNav.big_icon("down", 16)
			arrow.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
			arrow.offset_left = -TalosNav.ARROW_W
			arrow.offset_right = -6
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:   # (thin above and below: BAR_H tall)
		var sb := d.get_theme_stylebox(st)
		if sb and (sb.content_margin_top > 2.0 or sb.content_margin_bottom > 2.0):
			sb = sb.duplicate()
			sb.content_margin_top = 2
			sb.content_margin_bottom = 2
			d.add_theme_stylebox_override(st, sb)


static func _strips(m: Control) -> void:
	var P = m.get("panels")
	if P == null:
		return
	for id in P.panels:
		var head = P.panels[id].get("head")
		if is_instance_valid(head) and head is Control:
			(head as Control).visible = false


# --- Each frame: the tools' row one line ------------------------------------------------------------------

## The tools' row laid out in its clip: one line (what wraps is out of sight - More lists it).
static func tick(m: Control) -> void:
	_one_line(m.get("_note"))
	var top := m.find_child("TopToolbar", true, false) as Control
	var pt := m.find_child("PreviewTools", true, false) as Control
	if top and pt and pt.get_parent() != top and top.get_node_or_null("SepView"):   # (the view's items: row 1, whoever moved them)
		pt.get_parent().remove_child(pt)
		top.add_child(pt)
		top.move_child(pt, top.get_node("SepView").get_index())
	_edit_needs_selection(m)
	var bar := m.find_child("TopToolbar", true, false) as Control
	var clip := m.find_child("ToolsClip", true, false) as Control if bar else null
	if clip == null or clip.get_child_count() == 0:
		return
	_size(m, bar as HBoxContainer)   # (the one rule, each frame: what's added later fits too)
	if clip.custom_minimum_size.y != BAR_H:
		clip.custom_minimum_size = Vector2(BAR_H, BAR_H)
	var tb := clip.get_child(0) as Control
	var want := Vector2(clip.size.x, maxf(tb.get_combined_minimum_size().y, BAR_H))
	if tb.size != want or tb.position != Vector2.ZERO:
		tb.position = Vector2.ZERO
		tb.size = want


## The buttons of the tools' row that wrapped out of sight (More lists them), in order.
static func hidden_tools(m: Control) -> Array:
	var out: Array = []
	var bar := m.find_child("TopToolbar", true, false) as Control
	var clip := m.find_child("ToolsClip", true, false) as Control if bar else null
	if clip == null or clip.get_child_count() == 0:
		return out
	var tb := clip.get_child(0) as Control
	for c in tb.get_children():
		if not (c is Control and (c as Control).visible):
			continue
		if c is Container and not c is Button:
			for k in c.get_children():
				if k is Button and (k as Control).visible and (k as Control).position.y + (c as Control).position.y >= BAR_H * 0.5:
					out.append(k)
		elif c is Button and (c as Control).position.y >= BAR_H * 0.5:
			out.append(c)
	# (a drop-down out of sight: its buttons listed one by one - bar_group.gd)
	var flat: Array = []
	for b in out:
		flat.append_array(load(BAR_GROUP).held(b) if (b as Node).has_node("Held") else [b])
	return flat
