class_name MorpheasPanels
extends RefCounted
## Morpheas's panels (the code, the assets, the preview, the inspector, the dock):
## each with a cluster of three small buttons - minimise (folds it to its strip, its
## neighbour takes the room), maximise (it fills Morpheas, every other panel hidden;
## again: back) and restore (back to its default size: unfolded, not maximised, its
## splitter where it started). A panel with a row of its own on top (the code's tabs,
## the preview's toolbar, the dock's debugger buttons - `host`) has the cluster at that
## row's right end and no title strip; the others a thin strip (the title, the
## cluster). Folded, every panel shows its strip (the cluster moves there). Double-
## clicking a strip's title - or a host row's empty part - maximises or restores too.
##
##   var panels := MorpheasPanels.new()
##   split.add_child(panels.frame(code, "code", "Code", code.top_row))
##   ...
##   panels.settle(root)   # once built: remembers every splitter's default offset

const STRIP := 30   # (px: a folded panel's strip, across)
const BTN := 24     # (px: the cluster's buttons)
const FAR := 100000   # (a splitter pushed all the way: the engine clamps it to the neighbour's minimum)

## id -> {wrap, body, head, title, cluster, host, buttons: [min, max, restore], state: "normal"/"min", hidden (by its own toggle)}
var panels := {}
var order: Array = []
## The maximised panel's id ("" none).
var maxed := ""
var _root: Control
var _splits := {}   # SplitContainer -> its default split_offset
var _ancestors: Array = []   # every container between a panel and the root


## `body` framed: its cluster (minimise / maximise / restore) at the end of `host` (a row
## inside it), or in a thin strip over it (its title, the cluster). The frame takes the
## body's size flags, stretch ratio and minimum size (the body fills it).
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
	var head := BoxContainer.new()
	head.name = "Strip"
	head.add_theme_constant_override("separation", 4)
	var t := UI.label(title, 14, UI.TEXT_DIM)
	t.name = "Title"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.clip_text = true
	t.mouse_filter = Control.MOUSE_FILTER_STOP
	t.tooltip_text = EditorIcons.tip(title, "double-click", "This panel. Double-click its title: maximise it, or restore it.")
	t.gui_input.connect(func(e): _double_click(e, id))
	head.add_child(t)
	var cluster := BoxContainer.new()
	cluster.name = "Cluster"
	cluster.add_theme_constant_override("separation", 2)
	cluster.size_flags_horizontal = Control.SIZE_SHRINK_END
	cluster.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bmin := _small("m_minimize", EditorIcons.tip("Minimise " + title, "", "Folds this panel to its strip: the panels beside it take the room. Restore unfolds it."), func(): minimize(id))
	var bmax := _small("m_maximize", EditorIcons.tip("Maximise " + title, "double-click", "This panel fills Morpheas: every other panel hidden. Again (or Restore): they're back."), func(): restore(id) if maxed == id else maximize(id))
	var bres := _small("m_restore", EditorIcons.tip("Restore " + title, "", "Back to its default size: unfolded, not maximised, its splitter where it started."), func(): restore(id))
	for b in [bmin, bmax, bres]:
		cluster.add_child(b)
	head.add_child(cluster)
	wrap.add_child(head)
	wrap.add_child(body)
	if host:
		host.gui_input.connect(func(e): _double_click(e, id))   # (its empty part: as a title)
	panels[id] = {"wrap": wrap, "body": body, "head": head, "title": t, "cluster": cluster, "host": host,
		"buttons": [bmin, bmax, bres], "state": "normal", "hidden": false, "min_size": wrap.custom_minimum_size,
		"flags": [wrap.size_flags_horizontal, wrap.size_flags_vertical]}
	order.append(id)
	_place_cluster(id, false)
	return wrap


func _double_click(e: InputEvent, id: String) -> void:
	var mb := e as InputEventMouseButton
	if mb and mb.pressed and mb.double_click and mb.button_index == MOUSE_BUTTON_LEFT:
		restore(id) if maxed == id else maximize(id)


## The cluster at its host row's end (the strip hidden) - or, folded or with no host, in the strip.
func _place_cluster(id: String, folded: bool) -> void:
	var p: Dictionary = panels[id]
	var cluster: BoxContainer = p["cluster"]
	var host: Container = p["host"]
	var head: BoxContainer = p["head"]
	var into: Container = head if host == null or folded else host
	if cluster.get_parent() != into:
		if cluster.get_parent():
			cluster.get_parent().remove_child(cluster)
		into.add_child(cluster)
	elif into == host and cluster.get_index() != host.get_child_count() - 1:
		host.move_child(cluster, -1)   # (things added to the row since: the cluster stays last)
	head.visible = into == head


func _small(icon: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.name = icon.trim_prefix("m_").capitalize()
	b.pressed.connect(cb)
	return EditorIcons.small(b, icon, tip, BTN)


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
			if n is Control and not _ancestors.has(n) and n != root:
				_ancestors.append(n)
			if n == root:
				break
			n = n.get_parent()


func state(id: String) -> String:
	if maxed == id:
		return "max"
	return str(panels[id]["state"]) if panels.has(id) else ""


## Folds `id` to its strip (a maximised panel is restored first: the others come back).
func minimize(id: String) -> void:
	if not panels.has(id):
		return
	if maxed != "":
		maxed = ""
	panels[id]["state"] = "min"
	_apply()
	var w: Control = panels[id]["wrap"]
	var sp := w.get_parent() as SplitContainer
	if sp:
		# The folded panel's side of its splitter pushed all the way (clamped to its strip).
		sp.split_offset = -FAR if w.get_index() == 0 else FAR
		sp.clamp_split_offset()


## `id` fills Morpheas: every other panel (and the containers left empty) hidden.
func maximize(id: String) -> void:
	if not panels.has(id):
		return
	maxed = id
	panels[id]["state"] = "normal"
	panels[id]["hidden"] = false
	_apply()


## `id` back to its default size: unfolded, not maximised, its splitter at its default.
func restore(id: String) -> void:
	if not panels.has(id):
		return
	maxed = ""
	panels[id]["state"] = "normal"
	panels[id]["hidden"] = false
	_apply()
	var sp := (panels[id]["wrap"] as Control).get_parent() as SplitContainer
	if sp and _splits.has(sp):
		# (unless its neighbour is folded: then that one keeps its fold)
		var other_min := false
		for o in order:
			if o != id and (panels[o]["wrap"] as Control).get_parent() == sp and panels[o]["state"] == "min":
				other_min = true
		if not other_min:
			sp.split_offset = int(_splits[sp])


## Every panel at its default: nothing folded or maximised, every splitter where it started.
func restore_all() -> void:
	maxed = ""
	for id in order:
		panels[id]["state"] = "normal"
		panels[id]["hidden"] = false
	_apply()
	for sp in _splits:
		if is_instance_valid(sp):
			(sp as SplitContainer).split_offset = int(_splits[sp])


## Shows or hides a panel by its own toggle (the assets' Ctrl+B), a fold and a maximise aside.
func set_hidden(id: String, on: bool) -> void:
	if panels.has(id):
		panels[id]["hidden"] = on
		_apply()


func is_shown(id: String) -> bool:
	return panels.has(id) and (panels[id]["wrap"] as Control).visible


func _apply() -> void:
	for id in order:
		var p: Dictionary = panels[id]
		var w: Control = p["wrap"]
		var folded: bool = p["state"] == "min" and maxed != id
		w.visible = not p["hidden"] and (maxed == "" or maxed == id)
		(p["body"] as Control).visible = not folded
		# A folded panel in a row (a horizontal splitter): a narrow upright strip, its title hidden.
		var across := w.get_parent() is HSplitContainer or w.get_parent() is HBoxContainer
		_place_cluster(id, folded)
		var head: BoxContainer = p["head"]
		head.vertical = folded and across
		(p["cluster"] as BoxContainer).vertical = folded and across
		(p["title"] as Control).visible = not (folded and across)
		var fl: Array = p["flags"]
		if folded:
			w.custom_minimum_size = Vector2(STRIP, 0) if across else Vector2(0, STRIP)
			if across:
				w.size_flags_horizontal = Control.SIZE_FILL
			else:
				w.size_flags_vertical = Control.SIZE_FILL
		else:
			w.custom_minimum_size = p["min_size"]
			w.size_flags_horizontal = fl[0]
			w.size_flags_vertical = fl[1]
		var bs: Array = p["buttons"]
		(bs[0] as Control).visible = not folded and maxed != id
		(bs[1] as Button).icon = EditorIcons.get_icon("m_restore" if maxed == id else "m_maximize")
		(bs[1] as Control).visible = not folded
		(bs[2] as Control).visible = true   # (always: a dragged splitter comes back too)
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
