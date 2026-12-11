extends Node
## Local view (the viewport toolbar's Local / Global toggle, Numpad /): the selected objects alone, at the world's
## origin, the camera framing them - like a local view in other modellers. Global puts the viewport back as it was: the
## camera, the other objects (those you'd hidden yourself still hidden).
## Nothing of it is the scene's: the others are hidden from drawing only (RenderingServer - their `visible` untouched,
## so undo, saving, the recipe's records never see it) and the move to the origin is the view's world moved (ECurves'
## `view.world`, the model's parent - the model's and its parts' own places untouched). ECurves' clicks go through what
## it hides (its meta "local_keep": the nodes it shows). Editing works on the real objects, in their real places.
## Back to global by itself when the objects are gone (deleted - not while a rebuild brings them back) or the asset
## changes. Local view is Edit mode's (the user, 2026-12-10: "local view is used only to edit an object in edit mode";
## "in local view an object cannot move from the world origin point or be rotated or scaled"): entering it puts the picked
## objects in Edit mode - their vertices, edges and faces edited, the objects themselves staying at the origin - and leaving
## Edit mode (Tab, Object mode) goes back to global. A child of Morpheas ("LocalView", made when missing - no class name: loaded by path).
##   var lv: Node = load("res://scripts/editor/morpheas/morpheas_local.gd").of(morpheas)
##   lv.toggle()   # local <-> global

const NAME := "LocalView"
const BTN := "LocalView"
const TICK := 0.25

var m: Node                      # Morpheas
var on := false
var keep: Array = []             # the objects shown: their paths from the model's root
var hidden: Array = []           # [GeometryInstance3D] kept from drawing by the view
var was := {}                    # the viewport before: {yaw, pitch, dist, target, world}
var key := ""                    # the asset it was made on
var _t := 0.0


## Morpheas's local view (made when missing).
static func of(host: Node) -> Node:
	var n := host.get_node_or_null(NAME)
	if n == null:
		n = load("res://scripts/editor/morpheas/morpheas_local.gd").new()
		n.name = NAME
		n.m = host
		host.add_child(n)
	return n


func _ready() -> void:
	button()


func _ed() -> Control:
	if m == null or not is_instance_valid(m) or m.model == null or not is_instance_valid(m.model.ed):
		return null
	return m.model.ed


## The toolbar's toggle (made if missing: after Assets and Inside / Outside), lit in local view.
func button() -> Button:
	if m == null:
		return null
	var row := m.find_child("PreviewTools", true, false) as Container
	if row == null:
		return null
	var b := row.get_node_or_null(BTN) as Button
	if b == null:
		b = Button.new()
		b.name = BTN
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): toggle())
		EditorIcons.small(b, "m_local", "")
		row.add_child(b)
		var after := row.get_node_or_null("InsideOutside")
		if after == null:
			after = row.get_node_or_null("AssetBrowserButton")
		row.move_child(b, after.get_index() + 1 if after else 0)
	b.set_pressed_no_signal(on)
	b.remove_meta("tip")
	b.tooltip_text = EditorIcons.tip("Global view" if on else "Local view", Keybinds.ref("morpheas_local"),
		"Back to the whole scene, the camera where it was." if on else "Edit mode on the selected objects, alone at the world's origin, the camera on them: their vertices, edges and faces edited - the objects stay put. Object mode (Tab) goes back to global.")
	return b


## In Edit mode (an ECurve object's or a mesh object's).
func _editing(e: Control) -> bool:
	var ct: Variant = e.get("curve_tools")
	return (ct != null and is_instance_valid(ct) and bool((ct as Object).get("ec_edit"))) or str(e.get("mode")) == "edit"


func _asset_key() -> String:
	var e := _ed()
	if e == null:
		return ""
	return "%s|%s|%s|%d" % [m.adapter.get("id", ""), m.emp, e.path, e.model.get_instance_id() if e.model else 0]


## Local <-> global.
func toggle() -> void:
	if on:
		leave()
	else:
		enter()


## Into local view on the selected objects (none picked: a note, nothing changes). True - it's on.
func enter() -> bool:
	var e := _ed()
	if e == null or e.model == null or e.view == null or e.view.world == null:
		return false
	var sel: Array = e.selected_parts().filter(func(p): return is_instance_valid(p) and (p as Node).is_inside_tree())
	if sel.is_empty():
		button()
		m._say("Local view: pick an object first.")
		return false
	if on:
		leave()
	# (Edit mode's view: into Edit mode on them - an object of no editable shape: not local)
	if not _editing(e):
		var ct: Variant = e.get("curve_tools")
		if ct != null and (ct as Object).has_method("set_edit_mode"):
			(ct as Object).call("set_edit_mode", true, sel)
		if not _editing(e):
			button()
			m._say("Local view: only for Edit mode - this object's shape can't be edited.")
			return false
		var now: Array = (e.get("curve_tools") as Object).call("edit_nodes") if e.get("curve_tools") != null else []
		now = now.filter(func(p): return is_instance_valid(p) and (p as Node).is_inside_tree())
		if not now.is_empty():
			sel = now   # (a reference made an ECurve object on the way in: the new one)
	keep = []
	for p in sel:
		keep.append(str(e.model.get_path_to(p)))
	var v: Control = e.view
	was = {"yaw": v.yaw, "pitch": v.pitch, "dist": v.dist, "target": v.target, "world": v.world.position}
	key = _asset_key()
	on = true
	var shown := _shown()
	var box := _bounds(shown)
	var off := Vector3(-box.get_center().x, -box.position.y, -box.get_center().z)   # (its middle over the origin, on the ground)
	v.world.position = (was["world"] as Vector3) + off
	_hide(shown)
	if e.has_method("_place_ghosts"):
		e._place_ghosts()   # (a mirror's ghosts: placed again, where their parts are drawn now)
	v.frame(AABB(box.position + off, box.size))
	v.request()
	button()
	return true


## Back to global: the viewport as it was.
func leave() -> void:
	var e := _ed()
	_unhide()
	if e and e.view and e.view.world and not was.is_empty():
		var v: Control = e.view
		v.world.position = was["world"]
		v.yaw = was["yaw"]
		v.pitch = was["pitch"]
		v.dist = was["dist"]
		v.target = was["target"]
		v.update_camera()
		v.request()
		if e.has_method("_place_ghosts"):
			e._place_ghosts()
	if e:
		e.remove_meta("local_keep")
	on = false
	keep = []
	was = {}
	key = ""
	button()


## The objects shown now: those picked (found again by path - a rebuild's new parts too), the layers drawn for them
## (their ECurve layers, a morph), and all under them.
func _shown() -> Array:
	var e := _ed()
	var out: Array = []
	if e == null or e.model == null:
		return out
	for path in keep:
		var n := e.model.get_node_or_null(NodePath(str(path))) as Node3D
		if n == null:
			continue
		out.append(n)
		if n.has_meta("eco") and n.get_parent() != null and n.get_parent().has_node("Booleans"):
			var bv: Node = n.get_parent().get_node("Booleans")   # (its layer's booleans drawn: the drawing it's in)
			if not bv in out:
				out.append(bv)
	return out


## The world box of `nodes`' meshes (and all under them).
func _bounds(nodes: Array) -> AABB:
	var box := AABB()
	var first := true
	for n in nodes:
		var gs: Array = [n] + (n as Node).find_children("*", "GeometryInstance3D", true, false)
		for g in gs:
			if not g is VisualInstance3D or not (g as Node3D).is_visible_in_tree():
				continue
			var a: AABB = (g as Node3D).global_transform * (g as VisualInstance3D).get_aabb()
			box = a if first else box.merge(a)
			first = false
	if first:
		var n0 := nodes[0] as Node3D if not nodes.is_empty() else null
		return AABB(n0.global_position if n0 else Vector3.ZERO, Vector3.ZERO)
	return box


## Everything of the scene but `shown` (and what's under it) kept from drawing; ECurves told what's shown.
func _hide(shown: Array) -> void:
	var e := _ed()
	if e == null:
		return
	var keep_set := {}
	for n in shown:
		keep_set[n] = true
		for c in (n as Node).find_children("*", "", true, false):
			keep_set[c] = true
	var now: Array = []
	# (the scene's objects - not the editing aids in the view's world: previews, curves, markers)
	var all: Array = e.model.find_children("*", "GeometryInstance3D", true, false)
	var ghosts: Variant = e.get("_ghosts")   # (a mirror's ghosts - drawn beside the model, a part's own)
	if ghosts is Dictionary:
		for p in ghosts:
			if is_instance_valid(p) and not keep_set.has(p):
				all.append_array((ghosts[p] as Array).filter(func(g): return is_instance_valid(g)))
	for g in all:
		if keep_set.has(g):
			continue
		RenderingServer.instance_set_visible((g as VisualInstance3D).get_instance(), false)
		now.append(g)
	for g in hidden:   # (hidden before, shown now - a layer that became the object's: drawn as the node says)
		if is_instance_valid(g) and not g in now:
			RenderingServer.instance_set_visible((g as VisualInstance3D).get_instance(), (g as Node3D).is_visible_in_tree())
	hidden = now
	e.set_meta("local_keep", keep_set.keys())


## Everything the view hid drawn again - as its node says (one you'd hidden stays hidden).
func _unhide() -> void:
	for g in hidden:
		if is_instance_valid(g) and (g as Node).is_inside_tree():
			RenderingServer.instance_set_visible((g as VisualInstance3D).get_instance(), (g as Node3D).is_visible_in_tree())
	hidden = []


func _process(delta: float) -> void:
	if not on:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK
	var e := _ed()
	if e == null or e.model == null or _asset_key() != key:
		leave()   # (another asset: global)
		return
	if not _editing(e) and not (m.view and m.view.busy()):
		leave()   # (out of Edit mode - Tab, Object mode: local view is Edit mode's)
		return
	var shown := _shown()
	if shown.is_empty():
		if not (m.view and m.view.busy()):
			leave()   # (the objects deleted - not a rebuild still bringing them back)
		return
	_hide(shown)   # (again: a node shown or hidden since sets its own drawing - a rebuild's new parts too)


func _exit_tree() -> void:
	if on:
		_unhide()
		var e := _ed()
		if e:
			e.remove_meta("local_keep")
