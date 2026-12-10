extends Node
## Morpheas's top toolbar's helper (since 2026-12-10): a node of Morpheas's ("TopToolbarLink", made when missing - of()),
## running even while Talos has Morpheas parked:
## - each frame while Morpheas shows, the toolbar's tools kept to one line (morpheas_bar.gd tick());
## - the FPS counter docked in the toolbar's slot while Morpheas shows (back in its corner otherwise);
## - the toolbar's More menu (more_fill / more_pressed).
## (It was the link to Proteas, the code editor, until Proteas was taken out of Talos: its node "ProteasLink" renamed.)
## No class name: loaded by path.
##   load("res://scripts/editor/morpheas/morpheas_link.gd").of(morpheas)

const SELF := "res://scripts/editor/morpheas/morpheas_link.gd"
const BAR := "res://scripts/editor/morpheas/morpheas_bar.gd"

var m: Control
var _seen := {}            # (unused since Proteas went - kept for a live reload; drop at a publish)
var _exec := ["", 0]       # (unused, as above)
var _slot: Control         # the bar's FPS slot
var _fps: Node


## Morpheas `host`'s helper (made the first time; one made by older code, named ProteasLink, renamed).
static func of(host: Control) -> Node:
	var l := host.get_node_or_null("TopToolbarLink")
	if l == null:
		l = host.get_node_or_null("ProteasLink")
		if l:
			l.name = "TopToolbarLink"
	if l == null:
		l = (load(SELF) as GDScript).new()
		l.name = "TopToolbarLink"
		l.set("m", host)
		host.add_child(l)
	return l


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if m == null or not is_instance_valid(m):
		return
	var ov := m.get_node_or_null("ProteasOverlay")   # (a Proteas over Morpheas made by older code: gone)
	if ov:
		ov.queue_free()
	if m.is_visible_in_tree() and not m.has_meta("talos_parked"):
		load(BAR).tick(m)   # (the top toolbar's tools in one line)
		_dock_fps()
	else:
		_undock_fps()


func _exit_tree() -> void:
	_undock_fps()


# --- The top toolbar's More menu ---------------------------------------------------------------------------

## (More about to open) Its list: the least used (MoreKept: those of the stage shown), then the viewport's tools that
## don't fit in the bar - each with its icon, its name and keys, its state (a toggle ticked, disabled as it is).
func more_fill(btn: MenuButton) -> void:
	var pop := btn.get_popup()
	pop.clear(true)
	var items: Array = []
	var holder := btn.get_parent().get_node_or_null("MoreKept")
	var groups: Array = []
	if holder:
		for c in holder.get_children():
			var g := str(c.get_meta("bar_group", ""))
			if g != "":
				var gn := btn.get_parent().find_child(g, true, false) as Control
				if gn == null or not gn.visible:
					continue
			if c is Control and not (c as Control).visible:
				continue
			if c is Container and not c is Button:   # (the panels' switches: each)
				for k in c.get_children():
					if k is Button and (k as Control).visible:
						items.append(k)
			else:
				items.append(c)
	var spill: Array = load(BAR).hidden_tools(m)
	if not spill.is_empty() and not items.is_empty():
		items.append(null)
	items.append_array(spill)
	var map: Array = []
	for c in items:
		if c == null:
			pop.add_separator()
			continue
		var b := c as Button
		var title := Keybinds.fill(str(b.tooltip_text).split("\n")[0].strip_edges())   # (its name and keys, as bound now)
		if title == "":
			title = b.text if b.text != "" else str(b.name)
		if str(b.name).begins_with("Switch_"):
			title = "Panel: " + title
		var id := map.size()
		map.append(b)
		if b is OptionButton:   # (a list - the model's variants: its items as a submenu)
			var sub := PopupMenu.new()
			sub.name = "Sub%d" % id
			sub.add_theme_font_size_override("font_size", 18)
			var ob := b as OptionButton
			for i in ob.item_count:
				sub.add_radio_check_item(ob.get_item_text(i), i)
				sub.set_item_checked(i, i == ob.selected)
			sub.id_pressed.connect(_more_pick.bind(ob))
			pop.add_child(sub)
			pop.add_submenu_node_item(title, sub, id)
		elif b.toggle_mode:
			pop.add_icon_check_item(b.icon, title, id)
			pop.set_item_checked(pop.get_item_index(id), b.button_pressed)
		else:
			pop.add_icon_item(b.icon, title, id)
		var ix := pop.get_item_index(id)
		pop.set_item_disabled(ix, b.disabled)
		pop.set_item_tooltip(ix, b.tooltip_text)
	btn.set_meta("more_items", map)


## (More's item `id` picked) Its button pressed - a toggle switched - as a click would.
func more_pressed(id: int, btn: MenuButton) -> void:
	var map: Array = btn.get_meta("more_items", [])
	if id < 0 or id >= map.size() or not is_instance_valid(map[id]):
		return
	var b := map[id] as Button
	if b.disabled or b is OptionButton:
		return
	if b.toggle_mode:
		if b.toggled.get_connections().is_empty():
			b.set_pressed_no_signal(not b.button_pressed)
			b.pressed.emit()
		else:
			b.button_pressed = not b.button_pressed
	else:
		b.pressed.emit()


func _more_pick(i: int, ob: OptionButton) -> void:
	if is_instance_valid(ob) and i != ob.selected:
		ob.select(i)
		ob.item_selected.emit(i)


# --- The FPS counter in the bar ----------------------------------------------------------------------------

func _dock_fps() -> void:
	if _slot == null or not is_instance_valid(_slot):
		_slot = m.find_child("FpsSlot", true, false) as Control
	if _fps == null or not is_instance_valid(_fps):
		_fps = null
		for n in get_tree().root.get_children():
			if n is FpsCounter:
				_fps = n
	var want_w: float = (load(BAR).FPS_LABEL_W + load(BAR).FPS_GRAPH_W + 4.0) if Settings.fps_counter else 0.0
	if _slot and absf(_slot.custom_minimum_size.x - want_w) > 0.5:
		_slot.custom_minimum_size.x = want_w
	if _slot == null or _fps == null or not Settings.fps_counter or not _slot.is_visible_in_tree():
		_undock_fps()
		return
	var label: Label = _fps.get("label")
	var graph: Control = _fps.get("graph")
	if label == null or graph == null:
		return
	if not _fps.has_meta("corner"):
		_fps.set_meta("corner", [label.offset_left, label.offset_right, label.offset_top, label.offset_bottom,
			graph.offset_left, graph.offset_right, graph.offset_top, graph.offset_bottom, label.vertical_alignment,
			label.get_theme_font_size("font_size"), label.autowrap_mode])
	_fps.set_meta("docked_by", m.get_instance_id())
	var r := _slot.get_global_rect()
	var vw := label.get_viewport_rect().size.x
	var lw: float = load(BAR).FPS_LABEL_W
	_offsets(label, r.position.x - vw, r.position.x + lw - vw, r.position.y, r.end.y)
	_offsets(graph, r.position.x + lw + 4.0 - vw, r.end.x - vw, r.position.y, r.end.y)
	if label.autowrap_mode != TextServer.AUTOWRAP_WORD or label.vertical_alignment != VERTICAL_ALIGNMENT_CENTER \
			or label.get_theme_font_size("font_size") != int(load(BAR).FPS_PX):
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD   # (two lines: the frames a second over the frame time)
		label.add_theme_font_size_override("font_size", int(load(BAR).FPS_PX))


static func _offsets(c: Control, l: float, r: float, t: float, b: float) -> void:
	if absf(c.offset_left - l) > 0.5 or absf(c.offset_right - r) > 0.5 or absf(c.offset_top - t) > 0.5 or absf(c.offset_bottom - b) > 0.5:
		c.offset_left = l
		c.offset_right = r
		c.offset_top = t
		c.offset_bottom = b


## The FPS counter back in its corner (if this Morpheas had it).
func _undock_fps() -> void:
	if _fps == null or not is_instance_valid(_fps) or int(_fps.get_meta("docked_by", 0)) != (m.get_instance_id() if m and is_instance_valid(m) else -1):
		return
	var c: Array = _fps.get_meta("corner", [])
	var label: Label = _fps.get("label")
	var graph: Control = _fps.get("graph")
	if c.size() == 11 and label and graph:
		_offsets(label, c[0], c[1], c[2], c[3])
		_offsets(graph, c[4], c[5], c[6], c[7])
		label.vertical_alignment = c[8]
		label.add_theme_font_size_override("font_size", int(c[9]))
		label.autowrap_mode = c[10]
	_fps.remove_meta("docked_by")
