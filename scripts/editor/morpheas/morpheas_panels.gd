class_name MorpheasPanels
extends RefCounted
## Morpheas's panels (the assets, the tools, the viewport, the dock, the code), framed: no buttons
## of their own, each under its title - a thin strip, its name; its tooltip says what the panel is
## (the tooltips over the panel's insides are about the things under the mouse, never the panel).
## Double-clicking a title - or a host row's empty part - maximises the panel or restores it.
##
## Open and closed: a row of switches (switches(), in Morpheas's header - always shown) - one a
## panel, lit while it's open. Dragging a splitter never stops at a neighbour: dragged past a
## panel's least size that panel closes (a column of panels at once - the browser over the tools,
## the viewport over the dock), and the drag goes on into the next one, and past the splitter's own
## container into the splitters around it - the dragged panel can take all of Morpheas. Dragged
## back, what the drag closed opens again, last closed first, once there's room for it.
##
##   var panels := MorpheasPanels.new()
##   split.add_child(panels.frame(code, "code", "Code", code.top_row))
##   ...
##   panels.settle(root)          # once built: remembers every splitter's default offset
##   header.add_child(panels.switches())

## A few pixels past a panel's least size before a drag closes it; a few past it before it opens again.
const CLOSE_PAST := 24
const OPEN_PAST := 8
const SWITCH_ICONS := {"assets": "m_pane_assets", "tools": "m_pane_tools", "preview": "m_pane_preview", "dock": "m_pane_dock", "code": "m_pane_code"}

## id -> {wrap, body, head, title, host, hidden (closed), min_size, name}
var panels := {}
var order: Array = []
## The maximised panel's id ("" none).
var maxed := ""
## Panels kept off the UI: always closed, no switch (Morpheas's code and its dock - the code is Proteas's now).
var retired: Array = []
var _root: Control
var _splits := {}   # SplitContainer -> its default split_offset
var _ancestors: Array = []   # every container between a panel and the root
var _switches: HBoxContainer
## The drag going on: {sp (the splitter dragged), ax, d0 (where its divider was, along ax), stack: [steps]} - a
## step {kind: "close", split, side, ids, least} or {kind: "up", split (the outer splitter), side, edge, div}.
var _drag := {}


## What each panel is: its title's tooltip.
const ABOUT := {
	"assets": "The browser of everything: the models, the generators (Code), the primitives and the materials -\neach tab with its search and its categories' drop-down.",
	"tools": "ECurves' modelling tools for the selection, and the inspector of the build's parts.",
	"preview": "The one viewport: the model or the generator's build, ECurves' toolbar over it.",
	"dock": "The output, the debugger (its stack, variables, watches) and find in files.",
	"code": "The generator's code: edits rebuild the viewport as you type."}


## `body` framed under a thin strip (its title; `host`, a row of its own inside it, double-clicked
## as the title). The frame takes the body's size flags, stretch ratio and minimum size (the body fills it).
func frame(body: Control, id: String, title: String, host: Container = null) -> Control:
	var wrap := VBoxContainer.new()
	wrap.name = "Panel_" + id
	wrap.add_theme_constant_override("separation", 2)
	wrap.size_flags_horizontal = body.size_flags_horizontal
	wrap.size_flags_vertical = body.size_flags_vertical
	wrap.size_flags_stretch_ratio = body.size_flags_stretch_ratio
	wrap.custom_minimum_size = body.custom_minimum_size
	body.custom_minimum_size = Vector2.ZERO
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var head := HBoxContainer.new()
	head.name = "Strip"
	var t := UI.label(title, 14, UI.TEXT_DIM)
	t.name = "Title"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.clip_text = true
	t.mouse_filter = Control.MOUSE_FILTER_STOP
	t.tooltip_text = EditorIcons.tip(title, "double-click", str(ABOUT.get(id, "This panel.")) + "\nDouble-click its title: maximise it, or restore it. Its switch in the top bar closes it.")
	t.gui_input.connect(func(e): _double_click(e, id))
	head.add_child(t)
	head.custom_minimum_size.y = 20
	wrap.add_child(head)
	wrap.add_child(body)
	if host:
		host.gui_input.connect(func(e): _double_click(e, id))   # (its empty part: as a title)
	panels[id] = {"wrap": wrap, "body": body, "head": head, "title": t, "host": host, "hidden": false,
		"min_size": wrap.custom_minimum_size, "name": title}
	order.append(id)
	return wrap


func _double_click(e: InputEvent, id: String) -> void:
	var mb := e as InputEventMouseButton
	if mb and mb.pressed and mb.double_click and mb.button_index == MOUSE_BUTTON_LEFT:
		restore(id) if maxed == id else maximize(id)


## Once every panel is in the tree under `root`: remembers the splitters' default offsets
## and the containers a maximised panel hides around it.
func settle(root: Control) -> void:
	_root = root
	_splits.clear()
	_ancestors.clear()
	for id in order:
		var n: Node = (panels[id]["wrap"] as Control).get_parent()
		while n and n != root.get_parent():
			if n is SplitContainer and not _splits.has(n):
				_splits[n] = (n as SplitContainer).split_offset
				_hook_drag(n as SplitContainer)
			if n is Control and not _ancestors.has(n) and n != root:
				_ancestors.append(n)
			if n == root:
				break
			n = n.get_parent()
	_apply()


## The switches: one a panel (in `order`), lit while it's open - pressed, it opens or closes it.
func switches() -> HBoxContainer:
	if _switches:
		return _switches
	_switches = HBoxContainer.new()
	_switches.name = "PanelSwitches"
	_switches.add_theme_constant_override("separation", 2)
	for id in order:
		if id in retired:
			continue
		var b := Button.new()
		b.name = "Switch_" + str(id)
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = is_shown(id)
		b.toggled.connect(func(on): open(id, on))
		var nm: String = panels[id]["name"]
		_switches.add_child(EditorIcons.small(b, SWITCH_ICONS.get(id, "m_panel_left"), EditorIcons.tip(nm, "",
			"Opens or closes this panel: the panels beside it take its room.\n(Dragging a divider past a panel closes it too.)")))
	return _switches


# --- Dragging a splitter: what it's dragged over closes ------------------------------------

func _hook_drag(sp: SplitContainer) -> void:
	if sp.has_meta("close_hooked"):
		return
	sp.set_meta("close_hooked", true)
	sp.drag_started.connect(func(): drag_begin(sp))


## A drag of `sp` begun: followed every frame till the mouse is let go (`poll` false: a test steps it with drag_to()).
func drag_begin(sp: SplitContainer, poll := true) -> void:
	drag_end()
	var ax := 1 if sp.vertical else 0
	_drag = {"sp": sp, "ax": ax, "d0": _divider(sp), "stack": []}
	if poll and sp.is_inside_tree():
		sp.get_tree().process_frame.connect(_poll)


func _poll() -> void:
	if _drag.is_empty() or not is_instance_valid(_drag["sp"]) or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		drag_end()
		return
	drag_to((_drag["sp"] as Control).get_global_mouse_position())


func drag_end() -> void:
	if not _drag.is_empty() and is_instance_valid(_drag["sp"]) and (_drag["sp"] as Node).is_inside_tree():
		var t := (_drag["sp"] as Node).get_tree()
		if t.process_frame.is_connected(_poll):
			t.process_frame.disconnect(_poll)
	_drag = {}


func dragging() -> bool:
	return not _drag.is_empty()


## (a drag going on) The mouse at `g` (global): panels it's past the least size of closed, the ones it closed
## opened again when there's room, the divider (or the outer one it's moved on to) under the mouse.
func drag_to(g: Vector2) -> void:
	if _drag.is_empty() or maxed != "":
		return
	var ax: int = _drag["ax"]
	var gx: float = g[ax]
	var stack: Array = _drag["stack"]
	# Back the way it came: what it closed opens again, last first, once there's room for it.
	while not stack.is_empty():
		var st: Dictionary = stack.back()
		var sp: SplitContainer = st["split"]
		var s: int = st["side"]
		if st["kind"] == "up":
			var back: bool = gx > float(st["edge"]) if s == 0 else gx < float(st["edge"])
			if not back:
				break
			stack.pop_back()
			_set_divider(sp, float(st["div"]))
			continue
		var others := not _open_blocks(sp, s).is_empty()
		var need: float = float(st["least"]) + (_least(sp, s) + _sep(sp) if others else 0.0)
		if _room(sp, s, gx) <= need + OPEN_PAST:
			break
		stack.pop_back()
		for id in st["ids"]:
			panels[id]["hidden"] = false
		_apply()
	# Which way: the side the mouse went into (from the last step, or from where the divider started).
	var active: SplitContainer = _drag["sp"]
	var side: int
	if stack.is_empty():
		var d0: float = _drag["d0"]
		if absf(gx - d0) < 1.0:
			_set_divider(active, gx)
			return
		side = 0 if gx < d0 else 1
	else:
		active = (stack.back() as Dictionary)["split"]
		side = (stack.back() as Dictionary)["side"]
	# Forward: the block nearest the divider closes when the mouse is past its least size; a side all closed,
	# the drag moves on to the splitter around it (once the mouse has left this one).
	for _guard in 16:
		var blocks := _open_blocks(active, side)
		if blocks.is_empty():
			var up := _outer(active, side)
			if up.is_empty():
				break
			var edge := _edge(active, side)
			var beyond: bool = gx < edge if side == 0 else gx > edge
			if not beyond:
				break
			var outer: SplitContainer = up[0]
			stack.append({"kind": "up", "split": outer, "side": side, "edge": edge, "div": _divider(outer)})
			active = outer
			continue
		if _room(active, side, gx) >= _least(active, side) - CLOSE_PAST:
			break
		var b: Control = blocks[0]
		var ids := _ids_in(b).filter(func(id): return not panels[id]["hidden"])
		stack.append({"kind": "close", "split": active, "side": side, "ids": ids, "least": _block_least(b, ax)})
		for id in ids:
			panels[id]["hidden"] = true
		_apply()
	_set_divider(active, gx)


## The splitter around `sp` along the same axis with something open on `side` beyond `sp`: [it] or [].
func _outer(sp: SplitContainer, side: int) -> Array:
	var child: Node = sp
	var n := sp.get_parent()
	while n and _root and n != _root.get_parent():
		if n is SplitContainer and (n as SplitContainer).vertical == sp.vertical:
			var at := _kids(n as SplitContainer).find(child)
			if at == 1 - side and not _open_blocks(n as SplitContainer, side).is_empty():
				return [n]
		if n == _root:
			break
		child = n
		n = n.get_parent()
	return []


func _kids(sp: SplitContainer) -> Array:
	return sp.get_children().filter(func(c): return c is Control and not (c as Control).top_level)


## The open panels' blocks on `side` of `sp`, nearest the divider first: a splitter along the same axis
## opened up into its sides; anything else (a panel, a column of them) one block.
func _open_blocks(sp: SplitContainer, side: int) -> Array:
	var kids := _kids(sp)
	if side >= kids.size():
		return []
	return _blocks_of(kids[side], sp.vertical, side)


func _blocks_of(c: Control, vertical: bool, side: int) -> Array:
	if c is SplitContainer and (c as SplitContainer).vertical == vertical:
		var ks := _kids(c as SplitContainer)
		if side == 0:
			ks.reverse()   # (the mouse coming from the end: the last one nearest)
		var out: Array = []
		for k in ks:
			out.append_array(_blocks_of(k, vertical, side))
		return out
	return [c] if _ids_in(c).any(func(id): return not panels[id]["hidden"]) else []


## The panels in `c` (the panel itself, or each one inside it).
func _ids_in(c: Control) -> Array:
	var out: Array = []
	for id in order:
		var w: Control = panels[id]["wrap"]
		if w == c or c.is_ancestor_of(w):
			out.append(id)
	return out


## A block's least size along the axis (what the engine says, and at least its open panels' own).
func _block_least(b: Control, ax: int) -> float:
	var m: float = b.get_combined_minimum_size()[ax]
	for id in _ids_in(b):
		if not panels[id]["hidden"]:
			m = maxf(m, (panels[id]["min_size"] as Vector2)[ax])
	return m


## The least size of `side` of `sp`: its open blocks' least sizes and the gaps between them.
func _least(sp: SplitContainer, side: int) -> float:
	var ax := 1 if sp.vertical else 0
	var bs := _open_blocks(sp, side)
	var m := 0.0
	for b in bs:
		m += _block_least(b, ax)
	return m + maxf(bs.size() - 1, 0) * _sep(sp)


func _sep(sp: SplitContainer) -> float:
	return float(sp.get_theme_constant("separation"))


## The room the mouse at `gx` leaves `side` of `sp`.
func _room(sp: SplitContainer, side: int, gx: float) -> float:
	var ax := 1 if sp.vertical else 0
	var a: float = sp.global_position[ax]
	return gx - a if side == 0 else a + sp.size[ax] - gx


## `sp`'s outer edge on `side` (global, along its axis).
func _edge(sp: SplitContainer, side: int) -> float:
	var ax := 1 if sp.vertical else 0
	return sp.global_position[ax] + (0.0 if side == 0 else sp.size[ax])


func _both_open(sp: SplitContainer) -> bool:
	var kids := _kids(sp)
	return kids.size() == 2 and (kids[0] as Control).visible and (kids[1] as Control).visible


## Where `sp`'s divider is (global, along its axis).
func _divider(sp: SplitContainer) -> float:
	var ax := 1 if sp.vertical else 0
	var kids := _kids(sp)
	if kids.is_empty():
		return sp.global_position[ax]
	return (kids[0] as Control).global_position[ax] + (kids[0] as Control).size[ax] + _sep(sp) * 0.5


## `sp`'s divider moved to `gx` (global) - as near as the panels' least sizes let it.
func _set_divider(sp: SplitContainer, gx: float) -> void:
	if not _both_open(sp) or not sp.is_visible_in_tree():
		return
	for _i in 3:   # (the offset's meaning depends on the children's sizes: moved, laid out, measured again)
		var d := gx - _divider(sp)
		if absf(d) < 1.0:
			break
		sp.split_offset += int(roundf(d))
		sp.clamp_split_offset()
		sp.notification(Container.NOTIFICATION_SORT_CHILDREN)


# --- Open, closed, maximised ---------------------------------------------------------------

## "max" (it fills Morpheas), "closed" or "normal".
func state(id: String) -> String:
	if not panels.has(id):
		return ""
	if maxed == id:
		return "max"
	return "closed" if panels[id]["hidden"] else "normal"


## Opens (`on`) or closes `id` - its switch. Opened into a side that was all closed: that splitter at its default.
func open(id: String, on := true) -> void:
	if not panels.has(id) or (on and id in retired):
		return
	if on and maxed != "" and maxed != id:
		maxed = ""
	var was: Array = _closed_sides(id) if on else []
	panels[id]["hidden"] = not on
	if not on and maxed == id:
		maxed = ""
	_apply()
	for sp in was:
		if is_instance_valid(sp) and _splits.has(sp):
			(sp as SplitContainer).split_offset = int(_splits[sp])


## The splitters whose side holding `id` has nothing open.
func _closed_sides(id: String) -> Array:
	var out: Array = []
	var w: Control = panels[id]["wrap"]
	for sp in _splits:
		if not is_instance_valid(sp) or not (sp as Node).is_ancestor_of(w):
			continue
		var kids := _kids(sp)
		for k in kids.size():
			if (kids[k] == w or (kids[k] as Node).is_ancestor_of(w)) and _open_blocks(sp, k).is_empty():
				out.append(sp)
	return out


## Closes `id` (as its switch does).
func close(id: String) -> void:
	open(id, false)


## `id` fills Morpheas: every other panel (and the containers left empty) hidden.
func maximize(id: String) -> void:
	if not panels.has(id) or id in retired:
		return
	maxed = id
	panels[id]["hidden"] = false
	_apply()


## `id` open and not maximised (the others back).
func restore(id: String) -> void:
	if not panels.has(id):
		return
	maxed = ""
	open(id, true)


## Every panel open at its default: nothing closed or maximised, every splitter where it started.
func restore_all() -> void:
	maxed = ""
	for id in order:
		panels[id]["hidden"] = id in retired
	_apply()
	for sp in _splits:
		if is_instance_valid(sp):
			(sp as SplitContainer).split_offset = int(_splits[sp])


## Opens or closes a panel (the assets' Ctrl+B, ECurves' Ctrl+[ / Ctrl+]).
func set_hidden(id: String, on: bool) -> void:
	open(id, not on)


func is_shown(id: String) -> bool:
	return panels.has(id) and (panels[id]["wrap"] as Control).visible


func _apply() -> void:
	for id in order:
		var p: Dictionary = panels[id]
		(p["wrap"] as Control).visible = not p["hidden"] and (maxed == "" or maxed == id)
	# The containers around the panels: shown only while a panel in them is.
	for a in _ancestors:
		if not is_instance_valid(a):
			continue
		var any := false
		for id in order:
			var w: Control = panels[id]["wrap"]
			if w.visible and (a as Node).is_ancestor_of(w):
				any = true
				break
		(a as Control).visible = any
	if _switches:
		for id in order:
			var b := _switches.get_node_or_null("Switch_" + str(id)) as Button
			if b:
				b.set_pressed_no_signal(is_shown(id))
