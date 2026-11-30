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
## Dragging a splitter so a panel would be narrower (or, in a column, shorter) than its least
## size folds it, as Minimise does - live, as the drag crosses (a few pixels past the least: no
## flicker at the edge), pushed to its strip when the drag ends; dragged back out past its least
## size it unfolds there. A side of a splitter that holds several panels (the browser over the
## tools, a column) folds as one: each to an upright strip, the column narrowed to them.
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
## Folding by dragging: a few pixels past a panel's least size before it folds, a few past it before it unfolds.
const FOLD_PAST := 24
const UNFOLD_PAST := 8
var _drag_fold := {}   # SplitContainer -> the side (0 / 1) folded by its drag now (-1: none)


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
				_hook_drag(n as SplitContainer)
			if n is Control and not _ancestors.has(n) and n != root:
				_ancestors.append(n)
			if n == root:
				break
			n = n.get_parent()


# --- Folding by dragging a splitter -------------------------------------------------------

func _hook_drag(sp: SplitContainer) -> void:
	var d := func(_o): _dragged(sp)
	if not sp.has_meta("fold_hooked"):
		sp.set_meta("fold_hooked", true)
		sp.dragged.connect(d)
		sp.drag_started.connect(func(): sp.set_meta("drag0", [sp.split_offset, _mouse_at(sp)]))
		sp.drag_ended.connect(func(): _drag_done(sp))
		# (where the drag's mouse is - the splitter itself stops at the panels' least sizes: from its grabber's input)
		for g in sp.get_children(true):
			if g is Control and not g in sp.get_children():
				var gc := g as Control
				gc.gui_input.connect(func(e):
					if e is InputEventMouseMotion:
						sp.set_meta("drag_at", gc.position + (e as InputEventMouseMotion).position))


## The drag's mouse along `sp` (its local position).
func _mouse_at(sp: SplitContainer) -> float:
	return (sp.get_meta("drag_at", sp.get_local_mouse_position()) as Vector2)[1 if sp.vertical else 0]


## The panels on side `k` of `sp` (the panel itself, or each panel in the container there).
func side_panels(sp: SplitContainer, k: int) -> Array:
	var kids := sp.get_children().filter(func(c): return c is Control and not (c as Control).top_level)
	if k >= kids.size():
		return []
	var c: Control = kids[k]
	var out: Array = []
	for id in order:
		var w: Control = panels[id]["wrap"]
		if w == c or c.is_ancestor_of(w):
			out.append(id)
	return out


## Side `k`'s least size along the splitter (unfolded: the container's own least, or its panels' biggest).
func _least(sp: SplitContainer, k: int) -> float:
	var ax := 1 if sp.vertical else 0
	var kids := sp.get_children().filter(func(c): return c is Control and not (c as Control).top_level)
	var c: Control = kids[k]
	var ids := side_panels(sp, k)
	var folded := not ids.is_empty() and ids.all(func(id): return panels[id]["state"] == "min")
	if folded and c.has_meta("fold_least"):
		return float(c.get_meta("fold_least"))   # (folded by a drag: its least as it was then)
	c.remove_meta("fold_least")
	# (unfolded: what the splitter stops it at; folded by Minimise: its panels' own least)
	var m: float = c.get_combined_minimum_size()[ax] if not folded else (c.get_meta("fold_min", c.custom_minimum_size) as Vector2)[ax]
	for id in ids:
		m = maxf(m, (panels[id]["min_size"] as Vector2)[ax])
	return m


## (dragging `sp`) Each side as big as the mouse makes it: under its least size (by FOLD_PAST) - folded;
## a folded one dragged past its least (by UNFOLD_PAST) - unfolded there.
func _dragged(sp: SplitContainer, to := NAN) -> void:
	if maxed != "":
		return
	var ax := 1 if sp.vertical else 0
	var at: float = to if not is_nan(to) else _mouse_at(sp)   # (`to`: a drag played by a test)
	var sizes := [at, sp.size[ax] - at]
	var now := int(_drag_fold.get(sp, -1))
	for k in 2:
		var ids := side_panels(sp, k)
		if ids.is_empty():
			continue
		var least := _least(sp, k)
		var folded := ids.all(func(id): return panels[id]["state"] == "min")
		if not folded and sizes[k] < least - FOLD_PAST:
			var kids := sp.get_children().filter(func(c): return c is Control and not (c as Control).top_level)
			(kids[k] as Control).set_meta("fold_least", least)
			_fold_side(sp, k, true)
			_drag_fold[sp] = k
		elif folded and sizes[k] > least + UNFOLD_PAST:
			var kids2 := sp.get_children().filter(func(c): return c is Control and not (c as Control).top_level)
			(kids2[k] as Control).remove_meta("fold_least")
			_fold_side(sp, k, false)
			_drag_fold[sp] = -1
			if sp.has_meta("drag0"):   # (unfolded where the mouse is: the splitter moved as far as the mouse since the drag began)
				var d0: Array = sp.get_meta("drag0")
				sp.split_offset = int(d0[0]) + int(at - float(d0[1]))
	for k in 2:   # (a folded side stays at its strip while the drag goes on: the neighbour has the room)
		var ids2 := side_panels(sp, k)
		if not ids2.is_empty() and ids2.all(func(id): return panels[id]["state"] == "min"):
			sp.split_offset = -FAR if k == 0 else FAR
			sp.clamp_split_offset()
	if now != int(_drag_fold.get(sp, -1)):
		sp.queue_sort()


## (the drag let go) A side folded by it pushed to its strip.
func _drag_done(sp: SplitContainer) -> void:
	_drag_fold.erase(sp)
	var k := -1
	for side in 2:   # (folded by this drag, or before it and left so)
		var ids := side_panels(sp, side)
		if not ids.is_empty() and ids.all(func(id): return panels[id]["state"] == "min"):
			k = side
	if k < 0:
		return
	sp.split_offset = -FAR if k == 0 else FAR
	if sp.is_visible_in_tree() and sp.size.x > 0.0 and sp.size.y > 0.0:
		sp.clamp_split_offset()


## Side `k` of `sp` folded (`on`) or unfolded - its panel, or each panel there (a column of several:
## each an upright strip in a row - the column's own least size let go while it's folded).
func _fold_side(sp: SplitContainer, k: int, on: bool) -> void:
	var ids := side_panels(sp, k)
	var kids := sp.get_children().filter(func(c): return c is Control and not (c as Control).top_level)
	var c: Control = kids[k]
	var group: bool = ids.size() > 1 or (ids.size() == 1 and panels[ids[0]]["wrap"] != c)
	for id in ids:
		panels[id]["state"] = "min" if on else "normal"
		if group:
			if on:
				panels[id]["fold_across"] = not sp.vertical   # (folded across the drag: upright strips in a row)
				panels[id]["fold_group"] = [sp, k]
			else:
				panels[id].erase("fold_across")
				panels[id].erase("fold_group")
	if group:
		if on and not c.has_meta("fold_min"):
			c.set_meta("fold_min", c.custom_minimum_size)
			c.custom_minimum_size = Vector2.ZERO
		elif not on and c.has_meta("fold_min"):
			c.custom_minimum_size = c.get_meta("fold_min")
			c.remove_meta("fold_min")
	_apply()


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
		if sp.is_visible_in_tree() and sp.size.x > 0.0 and sp.size.y > 0.0:
			sp.clamp_split_offset()   # (not laid out yet - parked, hidden: its layout clamps it)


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
	if panels[id].has("fold_group"):   # (folded with its column by a drag: the column back, its splitter too)
		var fg: Array = panels[id]["fold_group"]
		var gsp: SplitContainer = fg[0]
		_fold_side(gsp, int(fg[1]), false)
		if _splits.has(gsp):
			gsp.split_offset = int(_splits[gsp])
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
		if panels[id].has("fold_group"):
			var fg: Array = panels[id]["fold_group"]
			_fold_side(fg[0], int(fg[1]), false)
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
		var across: bool = w.get_parent() is HSplitContainer or w.get_parent() is HBoxContainer or bool(p.get("fold_across", false))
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
