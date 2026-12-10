@abstract
extends "res://scripts/editor/mesh/curve/ct_pick.gd"
## CurveTools 3/6 - the mouse and the keys in Edit mode (§11's gestures), and the running operation: a move / turn /
## scale of the selection (keys, the gizmo, a drag) with proportional editing, symmetry and snapping, or a tool's drag
## (extrude, inset, loop cut, bevel - the pure op run again from where it began on every move).
## Gestures: a left drag on the selection moves it, a right drag turns it, both buttons scale it; a right-click
## without a drag cancels; a left click selects (Shift: adds / takes off; Alt: a loop); a drag from the object off
## the selection draws a box; a double-click on already-selected faces extrudes them (drag; one undo step) - on others
## it only selects; on empty space it's back to Object mode.

const DRAG_PX := 5.0


# --- the mouse ------------------------------------------------------------------------------------------------------

## The view's mouse in Edit mode (and a running operation in either mode). True: taken.
func view_input(e: InputEvent) -> bool:
	if ed == null or ed.view == null or ed.view.cam == null:
		return false
	var mm := e as InputEventMouseMotion
	var mb := e as InputEventMouseButton
	if not op.is_empty():
		return _op_input(e)
	if not ec_edit:
		return false
	if mm:
		if _drag.is_empty():
			return false
		if _drag.has("handle"):
			_handle_move(mm.position)
			return true
		if not bool(_drag.get("moved", false)) and mm.position.distance_to(_drag["at"]) < DRAG_PX:
			return true
		_drag["moved"] = true
		if bool(_drag.get("box", false)):
			ed.view.box = Rect2(_drag["at"], mm.position - (_drag["at"] as Vector2))
			ed.view.queue_redraw()
			return true
		# (a drag from the selection with the left button moves it; the right button is the view's - it pans and flies
		# (W A S D), its click opens the menu - no turn or scale gestures since 2026-12-10, the user: "remove the right
		# click for rotating an element, and left and right for scale")
		if int(_drag["btn"]) == MOUSE_BUTTON_RIGHT:
			return true
		var at: Vector2 = _drag["at"]
		_drag = {}
		begin_xf("G", Vector3.ZERO, at, "gesture")
		if not op.is_empty():
			ed._mouse = mm.position
			_op_motion(mm.position, mm.ctrl_pressed)
		return true
	if mb == null:
		return false
	if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_MIDDLE]:
		return false
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.alt_pressed and not mb.pressed and _drag.is_empty():
		return false
	if mb.pressed and mb.double_click and mb.button_index == MOUSE_BUTTON_LEFT:
		return double_click(mb.position)
	if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and _drag.has("handle"):
		_handle_done()
		return true
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			var hh := handle_hit(mb.position)   # (a picked vertex's Bezier handle: dragged on its own - freestyle)
			if not hh.is_empty():
				_drag = {"handle": hh, "at": mb.position, "o0": eco_of(hh["node"]), "btn": MOUSE_BUTTON_LEFT}
				return true
			var g: Dictionary = ed.view.gizmo_pick(mb.position) if bool(ed.get("gizmo_on")) else {}
			if not g.is_empty() and has_selection():
				begin_xf(str(g.get("kind", "G")), g.get("axis", Vector3.ZERO), mb.position, "gizmo")
				if not op.is_empty():
					var hid := str(g.get("id", ""))
					if hid.length() == 2:
						op["axis_k"] = "xyz".find(hid[1])
				return true
			var h := edit_hit(mb.position)
			set_meta("press_was_sel", hit_selected(h))
			if not h.is_empty():
				var was := hit_selected(h)
				if mb.alt_pressed and int(h["kind"]) == 1:
					edit_click(h, mb.shift_pressed, true)
					return true
				if mb.shift_pressed or not was:
					edit_click(h, mb.shift_pressed)
				_drag = {"at": mb.position, "btn": MOUSE_BUTTON_LEFT, "hit": h, "pick_alone": was and not mb.shift_pressed}
				return true
			if mb.shift_pressed or ed._pick_part(mb.position) != null:
				_drag = {"at": mb.position, "btn": MOUSE_BUTTON_LEFT, "box": true, "add": mb.shift_pressed}
				return true
			return false   # (empty space: the view turns - the editor's; a click there lets the selection go - click_select)
		# (let go)
		if _drag.is_empty():
			return false
		var d := _drag
		_drag = {}
		if bool(d.get("box", false)):
			if bool(d.get("moved", false)):
				box_select(Rect2(d["at"], mb.position - (d["at"] as Vector2)).abs(), bool(d.get("add", false)))
			elif not bool(d.get("add", false)):
				edit_click({})
			ed.view.box = Rect2()
			ed.view.queue_redraw()
		elif bool(d.get("pick_alone", false)) and not bool(d.get("moved", false)):
			edit_click(d["hit"])   # (a click on what's selected: it alone)
		return true
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if mb.pressed:
			if not _drag.is_empty() and int(_drag.get("btn", 0)) == MOUSE_BUTTON_LEFT and not bool(_drag.get("box", false)):
				return true   # (the right button during a left press: nothing - no scale gesture)
			return false   # (the view's - the editor's: a drag pans, held with W A S D flies, a click opens the menu)
		if not _drag.is_empty() and int(_drag.get("btn", 0)) == MOUSE_BUTTON_RIGHT:
			var moved := bool(_drag.get("moved", false))
			_drag = {}   # (a right-click on the selection, no drag: the icon menu)
			if not moved and ed.has_method("menu"):
				ed.menu(mb.position)
			return true
	return false


## The mouse while an operation runs: it follows; a left click (or letting go of a drag's button) confirms; a right
## click cancels.
func _op_input(e: InputEvent) -> bool:
	var mm := e as InputEventMouseMotion
	if mm:
		ed._mouse = mm.position
		_op_motion(mm.position, mm.ctrl_pressed)
		return true
	var mb := e as InputEventMouseButton
	if mb == null:
		return false
	if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if prop_live() and mb.pressed:
			ed.set_radius(float(ed.prop_radius) * (1.0 / 1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.15))
			prop_restep()
			return true
		return false
	if mb.button_index == MOUSE_BUTTON_MIDDLE:
		return false
	var how := str(op.get("how", ""))
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			confirm_op()
		elif how in ["gesture", "gizmo", "held"]:
			if how == "held" and not bool(op.get("moved", false)):
				cancel_op()   # (a double-click let go without dragging: no extrusion)
			else:
				confirm_op()
		return true
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if mb.pressed:
			cancel_op()
			ed._say("Cancelled.")
		return true
	return false


## The edge a loop cut runs across when no edge is under the mouse - in every select mode (the user, 2026-12-10: "add
## loop cut for all select modes"): a selected edge, else a selected face's first side (the cut runs across the face),
## else an edge of a selected vertex (between two selected ones first). Vector2i(-1, -1): none.
func _cut_edge(o: Dictionary, s: Dictionary) -> Vector2i:
	var U: GDScript = load(OPS + "op_util.gd")
	var es: Array = U.edges_touched(o, s)
	if not es.is_empty():
		return es[0]
	var pts: PackedInt32Array = U.points_of(o, s)
	if not pts.is_empty():
		var pe: Array = ECO.adj(o)["point_edges"]
		var nbs: PackedInt32Array = pe[pts[0]]
		if not nbs.is_empty():
			return ECO.ekey(pts[0], nbs[0])
	return Vector2i(-1, -1)


## A double-click in Edit mode at `at`: on faces that were selected before it - extrude them (drag; letting go
## confirms, one undo step); on anything else it only selects (its first click did); on empty space - Object mode.
func double_click(at: Vector2) -> bool:
	_drag = {}
	var h := edit_hit(at, 2 if ec_kind == 2 or ec_kind == 3 else ec_kind)
	if h.is_empty():
		var any := edit_hit(at, 3)
		if any.is_empty() and ed._pick_part(at) == null:
			set_edit_mode(false)
		return true
	if int(h["kind"]) != 2:
		return true   # (a vertex or an edge: selected - nothing added)
	if not bool(get_meta("press_was_sel", false)):
		return true   # (a face that wasn't selected: the first click selected it, that's all)
	begin_op_drag("extrude", at, "held")
	return true


# --- the keys -------------------------------------------------------------------------------------------------------

## A key for Edit mode (and a running operation: X / Y / Z lock an axis, numbers typed, Enter confirms, Esc cancels).
## True: taken.
func key(k: InputEventKey) -> bool:
	if not k.pressed:
		return false
	if not op.is_empty():
		match k.keycode:
			KEY_ESCAPE:
				cancel_op()
				ed._say("Cancelled.")
				return true
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				confirm_op()
				return true
			KEY_X, KEY_Y, KEY_Z:
				if str(op.get("kind", "")) == "xf":
					var ax := [KEY_X, KEY_Y, KEY_Z].find(k.keycode)
					op["axis"] = -1 if int(op.get("axis", -1)) == ax else ax
					_op_motion(ed._mouse, false)
					return true
			KEY_BACKSPACE:
				typed = typed.substr(0, maxi(0, typed.length() - 1))
				_op_motion(ed._mouse, false)
				return true
		var ch := char(k.unicode) if k.unicode > 0 else ""
		if ch != "" and ch in "0123456789.-":
			typed += ch
			_op_motion(ed._mouse, false)
			return true
		return true   # (nothing else while it runs)
	var A: GDScript = load(ACTIONS)
	if Keybinds.pressed(k, "ec_snap"):
		A.run("ec_snap", self)
		return true
	if not ec_edit:
		return false
	var a: Array = A.for_key(k)
	if not a.is_empty() and str(a[A.MODE]) in ["", "edit"]:
		if not A.run(str(a[A.ID]), self):
			ed._say("%s: select %s first." % [a[A.LABEL], _needs(str(a[A.ID]))])
		return true
	return false


func _needs(id: String) -> String:
	if id in ["ec_extrude", "ec_inset", "ec_subdivide", "ec_flip"]:
		return "faces"
	if id in ["ec_weld", "ec_spherize", "ec_flatten"]:
		return "vertices"
	return "edges"


# --- the running operation: a transform -----------------------------------------------------------------------------

## A move ("G"), turn ("R") or scale ("S") of Edit mode's selection, from the mouse at `at` (`how`: "" keys - a click
## confirms; "gesture" / "gizmo" - letting go does). `axis`: a direction to keep to (the gizmo's).
func begin_xf(t: String, axis := Vector3.ZERO, at := Vector2.INF, how := "") -> void:
	if not op.is_empty():
		cancel_op()
	if not ec_edit:
		return
	if t not in ["G", "R", "S"]:
		return
	if at == Vector2.INF:
		at = ed._mouse
	var nodes: Array = []
	var base := {}
	var pivot := Vector3.ZERO
	var count := 0
	for n: MeshInstance3D in edit_nodes():
		var pts := sel_points(n)
		if pts.is_empty():
			continue
		nodes.append(n)
		base[n.get_instance_id()] = {"o": eco_of(n), "sel": sel_of(n), "w": _weights(n, pts)}
		var p: PackedVector3Array = eco_of(n)["p"]
		for i in pts:
			pivot += n.global_transform * p[i]
			count += 1
	if count == 0:
		ed._say("Select something first.")
		return
	typed = ""
	op = {"kind": "xf", "t": t, "axis": -1, "dir": axis, "m0": at, "pivot": pivot / count, "nodes": nodes, "base": base,
		"how": how, "moved": false, "now": {}}
	op["anchor"] = _anchor_near(at, nodes)
	_op_motion(ed._mouse if how == "" else at, false)


## How much each point of `n` moves (1 - the selection and its symmetry twins, less - proportional editing's falloff):
## {point: [weight, twin mirror (Vector3: -1 on the mirrored axes) or Vector3.ONE]}.
func _weights(n: Node, pts: PackedInt32Array) -> Dictionary:
	var o := eco_of(n)
	var p: PackedVector3Array = o["p"]
	var out := {}
	for i in pts:
		out[i] = [1.0, Vector3.ONE]
	if _sym_on():
		var at := {}
		for i in p.size():
			at[_cell(p[i])] = i
		for i in pts:
			for m in _mirrors():
				var j: Variant = at.get(_cell(p[i] * m))
				if j != null and not out.has(int(j)):
					out[int(j)] = [1.0, m]
	if prop_live():
		var r: float = maxf(1e-4, float(ed.prop_radius))
		var reach := {}
		if bool(ed.prop_connected):
			reach = _connected_to(o, out.keys())
		var seeds: Array = out.keys()
		for i in p.size():
			if out.has(i) or (bool(ed.prop_connected) and not reach.has(i)):
				continue
			var best := INF
			var bm := Vector3.ONE
			for s in seeds:
				var m: Vector3 = out[s][1]
				var d := p[i].distance_to(p[s] * m) if m != Vector3.ONE else p[i].distance_to(p[s])
				if d < best:
					best = d
					bm = m
			if best < r:
				out[i] = [EditMesh.falloff(str(ed.prop_falloff), best, r), bm]
	return out


static func _cell(v: Vector3) -> Vector3i:
	return Vector3i(roundi(v.x * 1e4), roundi(v.y * 1e4), roundi(v.z * 1e4))


## The mirrors symmetry asks for (the toolbar's X / Y / Z): each a Vector3 of 1 / -1.
func _mirrors() -> Array:
	var out: Array = []
	var axes: Array = []
	for k in 3:
		if ed.sym[k]:
			axes.append(k)
	for mask in range(1, 1 << axes.size()):
		var m := Vector3.ONE
		for b in axes.size():
			if mask & (1 << b):
				m[axes[b]] = -1.0
		out.append(m)
	return out


static func _connected_to(o: Dictionary, seeds: Array) -> Dictionary:
	var pe: Array = ECO.adj(o)["point_edges"]
	var seen := {}
	var todo: Array = seeds.duplicate()
	for s in seeds:
		seen[s] = true
	while not todo.is_empty():
		var i: int = todo.pop_back()
		if i >= pe.size():
			continue
		for j in (pe[i] as PackedInt32Array):
			if not seen.has(j):
				seen[j] = true
				todo.append(j)
	return seen


func prop_live() -> bool:
	return ed != null and bool(ed.get("prop_on"))


func prop_moving() -> bool:
	return prop_live() and str(op.get("kind", "")) == "xf"


## Proportional editing's radius changed mid-move: the weights worked out again.
func prop_restep() -> void:
	if str(op.get("kind", "")) != "xf":
		return
	for n: MeshInstance3D in op["nodes"]:
		var b: Dictionary = op["base"][n.get_instance_id()]
		var o0: Dictionary = b["o"]
		b["w"] = _weights_from(n, o0, b["sel"])
	_op_motion(ed._mouse, false)


func _weights_from(n: Node, o0: Dictionary, s: Dictionary) -> Dictionary:
	var keep := eco_of(n)
	n.set_meta("eco", o0)
	var w := _weights(n, load(OPS + "op_util.gd").points_of(o0, s))
	n.set_meta("eco", keep)
	return w


## The moving point nearest the mouse at `at` (world) - what snapping lands on things.
func _anchor_near(at: Vector2, nodes: Array) -> Vector3:
	var best := INF
	var got := Vector3.INF
	for n: MeshInstance3D in nodes:
		var p: PackedVector3Array = eco_of(n)["p"]
		for i in sel_points(n):
			var w := n.global_transform * p[i]
			if ed.view.behind(w):
				continue
			var d: float = (ed.view.project(w) as Vector2).distance_to(at)
			if d < best:
				best = d
				got = w
	return got


## The operation following the mouse at `m` (`ctrl`: Ctrl held - snapping the other way).
func _op_motion(m: Vector2, ctrl: bool) -> void:
	if op.is_empty():
		return
	if m.distance_to(op.get("m0", m)) >= DRAG_PX:
		op["moved"] = true
	if str(op["kind"]) == "tool":
		_tool_motion(m)
		return
	var t := _xf_world(m, ctrl)
	for n: MeshInstance3D in op["nodes"]:
		var b: Dictionary = op["base"][n.get_instance_id()]
		var g := n.global_transform
		var local := g.affine_inverse() * t * g
		var o := _moved(b["o"], b["w"], local)
		op["now"][n.get_instance_id()] = o
		_show(n, o)
		n.set_meta("ec_moving", true)
	if ed.view:
		ed.view.request()
	if layer:
		layer.queue_redraw()


## The transform (world) the mouse at `m` makes from where it began - axis-locked, typed, snapped.
func _xf_world(m: Vector2, ctrl: bool) -> Transform3D:
	var view = ed.view
	var pivot: Vector3 = op["pivot"]
	var m0: Vector2 = op["m0"]
	var ax := int(op.get("axis", -1))
	var lock: Vector3 = op.get("dir", Vector3.ZERO)
	if ax >= 0:
		lock = Vector3.ZERO
		lock[ax] = 1.0
	var ps: Vector2 = view.project(pivot)
	var num := typed.to_float() if typed != "" and typed != "-" and typed != "." else NAN
	snap_kind = ""
	op["guides"] = []
	var hint := ""
	var t := Transform3D()
	match str(op["t"]):
		"G":
			var d: Vector3
			if lock != Vector3.ZERO:
				d = view.on_line(m, pivot, lock) - view.on_line(m0, pivot, lock)
				if not is_nan(num):
					d = lock.normalized() * num
			else:
				d = view.on_view_plane(m, pivot) - view.on_view_plane(m0, pivot)
				if not is_nan(num) and d.length() > 1e-6:
					d = d.normalized() * num
			if is_nan(num) and snap_on_now(ctrl):
				d = snap_delta(op, d, op["nodes"], lock)
			t = Transform3D(Basis(), d)
			hint = "Move  %.3f, %.3f, %.3f" % [d.x, d.y, d.z]
		"R":
			var ang := (m - ps).angle() - (m0 - ps).angle()
			var vz: Vector3 = view.cam.global_basis.z
			var axis := vz if lock == Vector3.ZERO else lock * (1.0 if lock.dot(vz) >= 0.0 else -1.0)
			if not is_nan(num):
				ang = -deg_to_rad(num)
			var bs := Basis(axis.normalized(), -ang)
			t = Transform3D(bs, pivot - bs * pivot)
			hint = "Rotate  %.1f°" % rad_to_deg(-ang)
		"S":
			var f := (m - ps).length() / maxf(1.0, (m0 - ps).length())
			if not is_nan(num):
				f = num
			var bs := Basis.from_scale(Vector3(f, f, f))
			if lock != Vector3.ZERO:
				var l := lock.normalized()
				bs = Basis(Vector3.RIGHT + l * ((f - 1.0) * l.x), Vector3.UP + l * ((f - 1.0) * l.y), Vector3.BACK + l * ((f - 1.0) * l.z))
			t = Transform3D(bs, pivot - bs * pivot)
			hint = "Scale  %.3f" % f
	if lock != Vector3.ZERO:
		var col := Color(1, 1, 1, 0.9)
		for k in 3:
			if absf(absf(lock.normalized()[k]) - 1.0) < 0.001:
				col = MeshView.AXIS_COL[k]
		view.axis_line = {"at": pivot, "dir": lock.normalized(), "col": col}
	else:
		view.axis_line = {}
	view.hint = hint + ("   axis " + "XYZ"[ax] if ax >= 0 else "") + ("   [%s]" % typed if typed != "" else "") \
		+ ("   snapped to a vertex" if snap_kind == "vertex" else ("   lined up" if snap_kind == "align" else "")) \
		+ "   (X / Y / Z: an axis · numbers: exact · click / Enter: done · right-click / Esc: cancel%s)" % (" · wheel: radius" if prop_live() else "")
	return t


## ECO `o0` with its points moved by `local` (object space) as `w` weighs them ({point: [weight, mirror]}); the edges'
## controls follow their ends; points on a symmetry plane kept on it.
static func _moved(o0: Dictionary, w: Dictionary, local: Transform3D) -> Dictionary:
	var o := ECO.copy(o0)
	var p: PackedVector3Array = o["p"]
	var p0: PackedVector3Array = o0["p"]
	var mv := func(v: Vector3, ww: Array) -> Vector3:
		var m: Vector3 = ww[1]
		var q := v * m
		var r := q.lerp(local * q, float(ww[0]))
		var out := r * m
		for k in 3:
			if m[k] < 0.0 and absf(v[k]) < 1e-5:
				out[k] = 0.0
		return out
	for i in w:
		p[int(i)] = mv.call(p0[int(i)], w[i])
	o["p"] = p
	var es: Dictionary = (o["e"] as Dictionary).duplicate()
	for k: Vector2i in es:
		var r: Dictionary = es[k]
		var c: PackedVector3Array = r.get("c", PackedVector3Array())
		if c.is_empty() or (not w.has(k.x) and not w.has(k.y)):
			continue
		var wa: Array = w.get(k.x, [0.0, Vector3.ONE])
		var wb: Array = w.get(k.y, [0.0, Vector3.ONE])
		var nc := PackedVector3Array(c)
		if c.size() == 2:
			nc[0] = mv.call(c[0], wa)
			nc[1] = mv.call(c[1], wb)
		else:
			var avg := [(float(wa[0]) + float(wb[0])) * 0.5, wa[1] if float(wa[0]) >= float(wb[0]) else wb[1]]
			for j in c.size():
				nc[j] = mv.call(c[j], avg)
		var nr := r.duplicate()
		nr["c"] = nc
		es[k] = nr
	o["e"] = es
	return o


## Object `n` shown as `o` while an operation runs: its cage at the drag's level (1 at most - its own level once it's
## done), re-meshed on a worker - one job an object at a time (morpheas_ecm.gd puts the newest in when that one's done).
func _show(n: MeshInstance3D, o: Dictionary) -> void:
	var M: GDScript = load(MECM_PATH)
	var show := o
	if int(o.get("level", 2)) > 1:
		show = o.duplicate(false)
		show["level"] = 1
	n.set_meta("eco", show)
	M.remesh(n)   # (one job an object at a time - morpheas_ecm.gd: a job on its way, the next when it's done)


# --- snapping (§4.5) ------------------------------------------------------------------------------------------------

## Snapping now: the Snap enable toggle, Ctrl held turning it the other way.
func snap_on_now(ctrl: bool) -> bool:
	var on := bool(get_meta("snap_on", true))
	return not on if ctrl else on


## Move `d` (world) of what `state` moves (its "anchor": the moving vertex nearest the mouse when it began) snapped:
## the anchor brought within SNAP_PX (on screen) of another object's cage vertex lands on it; else each axis within
## GUIDE_PX of another vertex's level lines up with it (a guide drawn). `moving`: the objects moving (theirs - in Edit
## mode, their selected points - aren't targets). `lock`: an axis the move keeps to. Sets snap_kind and state.guides.
func snap_delta(state: Dictionary, d: Vector3, moving: Array, lock := Vector3.ZERO) -> Vector3:
	var a: Vector3 = state.get("anchor", Vector3.INF)
	if a == Vector3.INF:
		return d
	var view = ed.view
	if not state.has("cands"):
		state["cands"] = _snap_targets(moving)
	var cands: PackedVector3Array = state["cands"]
	var to := a + d
	if view.behind(to):
		return d
	var st: Vector2 = view.project(to)
	var best := SNAP_PX
	var hit := Vector3.INF
	for c in cands:
		if view.behind(c):
			continue
		var dd: float = (view.project(c) as Vector2).distance_to(st)
		if dd < best:
			best = dd
			hit = c
	if hit != Vector3.INF:
		var nd := hit - a
		if lock != Vector3.ZERO:
			var l := lock.normalized()
			nd = l * nd.dot(l)   # (kept to the axis: as near as it gets)
		snap_kind = "vertex"
		state["snapped"] = hit
		return nd
	state.erase("snapped")
	var guides: Array = []
	var out := d
	for k in 3:
		if lock != Vector3.ZERO and absf(lock.normalized()[k]) < 0.999:
			continue   # (a locked move lines up only along its own axis)
		var bk := GUIDE_PX
		var level := NAN
		var from := Vector3.INF
		for c in cands:
			var q := a + out
			q[k] = c[k]
			if view.behind(q):
				continue
			var dd: float = (view.project(q) as Vector2).distance_to(view.project(a + out))
			if dd < bk:
				bk = dd
				level = c[k]
				from = c
		if not is_nan(level):
			out[k] = level - a[k]
			guides.append([from, k])
	if not guides.is_empty():
		snap_kind = "align"
		var lines: Array = []
		for g in guides:
			lines.append([g[0], a + out, int(g[1])])
		state["guides"] = lines
	return out


## The vertices a move can land on (world): every ECurve object's cage but the moving ones' moving points, and the
## reference meshes' vertices (a look not ported yet - snappable, not editable; their first 20000).
func _snap_targets(moving: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var moving_pts := {}
	for n in moving:
		if ec_edit and is_eco(n):
			var s := {}
			var b: Dictionary = (op.get("base", {}) as Dictionary).get((n as Object).get_instance_id(), {})
			for i in (b["w"] as Dictionary).keys() if b.has("w") else Array(sel_points(n)):
				s[int(i)] = true
			moving_pts[n] = s
	for n: MeshInstance3D in eco_nodes():
		if not n.is_visible_in_tree():
			continue
		var whole := n in moving and not moving_pts.has(n)
		if whole or _under_any(n, moving):
			continue
		var p: PackedVector3Array = eco_of(n)["p"]
		var skip: Dictionary = moving_pts.get(n, {})
		var g := n.global_transform
		for i in p.size():
			if not skip.has(i):
				out.append(g * p[i])
	var left := 20000
	for r in _references():
		if left <= 0:
			break
		var mi := r as MeshInstance3D
		if mi in moving or _under_any(mi, moving) or not mi.is_visible_in_tree():
			continue
		var g := mi.global_transform
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var seen := {}
			for v in vs:
				if left <= 0:
					break
				var c := _cell(v)
				if seen.has(c):
					continue
				seen[c] = true
				out.append(g * v)
				left -= 1
	return out


static func _under_any(n: Node, roots: Array) -> bool:
	for r in roots:
		if r is Node and is_instance_valid(r) and (r as Node).is_ancestor_of(n):
			return true
	return false


## The reference meshes in the scene (a look not ported: meta ec_reference; plain meshes too - anything not an ECurve
## object with a mesh).
func _references() -> Array:
	if ed == null or ed.model == null:
		return []
	return ed.parts().filter(func(p): return not (p as Node).has_meta("eco") and (p as MeshInstance3D).mesh != null)


## Object mode's move (MeshEditor._xf_update, "G"): `d` snapped as snap_delta does, the moving objects' cage vertex
## nearest where the drag began the anchor (`x`: the editor's transform state - what's worked out once is kept there).
func snap_object_move(x: Dictionary, d: Vector3) -> Vector3:
	snap_kind = ""
	if not snap_on_now(Input.is_key_pressed(KEY_CTRL)):
		x.erase("guides")
		return d
	var nodes: Array = x.get("nodes", [])
	if not x.has("anchor"):
		var m0: Vector2 = x.get("m0", Vector2.ZERO)
		var best := INF
		var got := Vector3.INF
		var origs: Array = x.get("origs", [])
		for i in nodes.size():
			var root: Node3D = nodes[i]
			var ms: Array = [root] if is_eco(root) else []
			ms.append_array(root.find_children("*", "MeshInstance3D", true, false).filter(func(q): return is_eco(q)))
			for n: MeshInstance3D in ms:
				# (where it was when the move began: the root's origin then, as the node's relative place is fixed)
				var g := (origs[i] as Transform3D) * (root.global_transform.affine_inverse() * n.global_transform) if i < origs.size() else n.global_transform
				var p: PackedVector3Array = eco_of(n)["p"]
				for v in p:
					var w := g * v
					if ed.view.behind(w):
						continue
					var dd: float = (ed.view.project(w) as Vector2).distance_to(m0)
					if dd < best:
						best = dd
						got = w
		x["anchor"] = got
	x["guides"] = []
	var lock := Vector3.ZERO
	if int(x.get("axis", -1)) >= 0:
		lock[int(x["axis"])] = 1.0
	elif x.get("dir", Vector3.ZERO) != Vector3.ZERO:
		lock = x["dir"]
	var out := snap_delta(x, d, nodes, lock)
	set_meta("obj_guides", x.get("guides", []))
	set_meta("obj_snapped", x.get("snapped", Vector3.INF))
	if layer:
		layer.queue_redraw()
	return out


# --- the running operation: a tool's drag ---------------------------------------------------------------------------

## A tool's drag (extrude, inset, loop cut, bevel) on Edit mode's selection, from the mouse at `at` (`how` "held": a
## double-click's - letting go confirms). The op is run again from where it began on every move; a click confirms.
func begin_op_drag(name: String, at := Vector2.INF, how := "") -> void:
	if not op.is_empty():
		cancel_op()
	if not ec_edit:
		return
	if at == Vector2.INF:
		at = ed._mouse
	var nodes: Array = []
	var base := {}
	var pivot := Vector3.ZERO
	var nrm := Vector3.ZERO
	var count := 0
	var U: GDScript = load(OPS + "op_util.gd")
	var hover := {}
	if name == "loop_cut":
		hover = edit_hit(at, 1)
	for n: MeshInstance3D in edit_nodes():
		var o := eco_of(n)
		var s := sel_of(n)
		var use := false
		match name:
			"extrude", "inset":
				use = not (U.faces_of(o, s) as PackedInt32Array).is_empty()
			"bevel":
				use = not (U.edges_of(o, s) as Array).is_empty()
			"loop_cut":
				use = (not hover.is_empty() and hover["node"] == n) or (hover.is_empty() and _cut_edge(o, s).x >= 0)
		if not use:
			continue
		nodes.append(n)
		base[n.get_instance_id()] = {"o": o, "sel": s}
		var g := n.global_transform
		var pts: PackedInt32Array = U.points_of(o, s)
		var p: PackedVector3Array = o["p"]
		for i in pts:
			pivot += g * p[i]
			count += 1
		for fi in (U.faces_of(o, s) as PackedInt32Array):
			nrm += g.basis * U.normal(o, fi)
		if name == "loop_cut":
			var k: Vector2i = hover["e"] if not hover.is_empty() else _cut_edge(o, s)
			base[n.get_instance_id()]["edge"] = k
			if count == 0:
				pivot = g * ((p[k.x] + p[k.y]) * 0.5)
				count = 1
	if nodes.is_empty():
		ed._say({"extrude": "Extrude: select faces first.", "inset": "Inset: select faces first.", "bevel": "Bevel: select edges first.",
			"loop_cut": "Loop cut: point at an edge (or select one) first."}.get(name, "Select something first."))
		return
	typed = ""
	op = {"kind": "tool", "name": name, "m0": at, "pivot": pivot / maxi(1, count), "normal": nrm.normalized() if nrm.length() > 1e-6 else Vector3.UP,
		"nodes": nodes, "base": base, "how": how, "moved": false, "results": {}}
	_tool_motion(at)


## A tool's drag following the mouse at `m`: its amount from the mouse (or typed), the op run on each object.
func _tool_motion(m: Vector2) -> void:
	var view = ed.view
	var name := str(op["name"])
	var pivot: Vector3 = op["pivot"]
	var m0: Vector2 = op["m0"]
	var ps: Vector2 = view.project(pivot)
	var px_m := maxf(1e-3, (view.project(pivot + view.cam.global_basis.x) as Vector2).distance_to(ps))   # (pixels a metre, there)
	var num := typed.to_float() if typed != "" and typed != "-" and typed != "." else NAN
	var args := {}
	var hint := ""
	match name:
		"extrude":
			var nrm: Vector3 = op["normal"]
			var d: float = (view.on_line(m, pivot, nrm) - view.on_line(m0, pivot, nrm)).dot(nrm)
			if not is_nan(num):
				d = num
			args = {"depth": d, "mode": "region"}
			hint = "Extrude  %.3f" % d
		"inset":
			var w := absf((m - ps).length() - (m0 - ps).length()) / px_m
			if not is_nan(num):
				w = num
			args = {"width": w}
			hint = "Inset  %.3f" % w
		"bevel":
			var w := absf((m - ps).length() - (m0 - ps).length()) / px_m
			var segs_n := 1
			if not is_nan(num):
				segs_n = maxi(1, int(num))
			args = {"width": w, "segments": segs_n}
			hint = "Bevel  %.3f  (%d segment%s - type a number)" % [w, segs_n, "" if segs_n == 1 else "s"]
		"loop_cut":
			var cuts := 1 if is_nan(num) else clampi(int(num), 1, 64)
			args = {"cuts": cuts}
			hint = "Loop cut  %d cut%s (type a number)" % [cuts, "" if cuts == 1 else "s"]
	var why := ""
	for n: MeshInstance3D in op["nodes"]:
		var b: Dictionary = op["base"][n.get_instance_id()]
		var a := args.duplicate()
		if name == "loop_cut":
			var k: Vector2i = b["edge"]
			a["edge"] = k
			var p: PackedVector3Array = (b["o"] as Dictionary)["p"]
			var g := n.global_transform
			var sa: Vector2 = view.project(g * p[k.x])
			var sb: Vector2 = view.project(g * p[k.y])
			var q := Geometry2D.get_closest_point_to_segment(m, sa, sb)
			a["t"] = clampf(sa.distance_to(q) / maxf(1.0, sa.distance_to(sb)), 0.05, 0.95) if a["cuts"] == 1 else 0.5
		var r: Dictionary = op_script(name).run(b["o"], b["sel"], a)
		if str(r.get("error", "")) != "":
			why = str(r["error"])
			_show(n, b["o"])
			(op["results"] as Dictionary).erase(n.get_instance_id())
		else:
			_show(n, r["o"])
			op["results"][n.get_instance_id()] = r
		n.set_meta("ec_moving", true)
	if ed.view:
		ed.view.request()
	view.hint = hint + ("   [%s]" % typed if typed != "" else "") + ("   - " + why if why != "" else "") \
		+ "   (click / Enter: done · right-click / Esc: cancel)"
	if layer:
		layer.queue_redraw()


## The running operation kept - one undo step for every object it changed.
func confirm_op() -> void:
	if op.is_empty():
		return
	var o := op
	op = {}
	typed = ""
	ed.view.hint = ""
	ed.view.axis_line = {}
	snap_kind = ""
	var changes: Array = []
	for n: MeshInstance3D in o["nodes"]:
		if not is_instance_valid(n):
			continue
		n.remove_meta("ec_moving")
		var b: Dictionary = o["base"][n.get_instance_id()]
		var now: Dictionary = o.get("now", {}).get(n.get_instance_id(), b["o"])
		var new_sel: Dictionary = sel_of(n)
		if str(o["kind"]) == "tool":
			var r: Dictionary = o["results"].get(n.get_instance_id(), {})
			if r.is_empty():
				n.set_meta("eco", b["o"])
				continue
			now = r["o"]
			new_sel = r.get("sel", new_sel)
		n.set_meta("eco", b["o"])
		if not same_eco(now, b["o"]):
			changes.append([n, b["o"], now, b["sel"], new_sel])
	var name: String = {"G": "Move", "R": "Rotate", "S": "Scale"}.get(str(o.get("t", "")), str(o.get("name", "Edit")).capitalize())
	commit(name, changes)
	ed.call_deferred("_sync_gizmo")


## The running operation dropped: everything as it was.
func cancel_op() -> void:
	if op.is_empty():
		return
	var o := op
	op = {}
	typed = ""
	snap_kind = ""
	ed.view.hint = ""
	ed.view.axis_line = {}
	for n: MeshInstance3D in o.get("nodes", []):
		if is_instance_valid(n):
			n.remove_meta("ec_moving")
			var b: Dictionary = o["base"][n.get_instance_id()]
			n.set_meta("eco", b["o"])
			put_eco(n, b["o"])
			set_sel(n, b["sel"])
	if layer:
		layer.queue_redraw()
	ed.call_deferred("_sync_gizmo")


## Edits as one undo step: `changes` [[node, ECO before, ECO after, selection before, selection after]...].
## A dragged handle moved to the mouse (over the plane facing the view through where it was) - shown at once.
func _handle_move(at: Vector2) -> void:
	var h: Dictionary = _drag["handle"]
	var n: Node3D = h["node"]
	if not is_instance_valid(n):
		_drag = {}
		return
	var wpos: Vector3 = ed.view.on_view_plane(at, h["world"])
	var o := ECO.copy(_drag["o0"])
	var e := ECO.edge(o, int(h["v"]), int(h["nb"]))
	var c := PackedVector3Array(e["c"])
	c[0] = n.global_transform.affine_inverse() * wpos
	ECO.set_edge(o, int(h["v"]), int(h["nb"]), ECO.BEZIER, c, int(e["s"]))
	_drag["now"] = o
	_show(n as MeshInstance3D, o)
	if layer:
		layer.queue_redraw()


## The handle let go: one undo step.
func _handle_done() -> void:
	var h: Dictionary = _drag["handle"]
	var n: Variant = h["node"]
	var now: Variant = _drag.get("now")
	var o0: Dictionary = _drag["o0"]
	_drag = {}
	if not is_instance_valid(n) or not now is Dictionary:
		return
	n.set_meta("eco", o0)
	var s := sel_of(n)
	commit("Move handle", [[n, o0, now, s, s]])


func commit(name: String, changes: Array) -> void:
	if changes.is_empty():
		return
	var undo := changes.map(func(c): return [c[0], c[1], c[3]])
	var redo := changes.map(func(c): return [c[0], c[2], c[4]])
	_put_states(redo)
	ed._push(name, _put_states.bind(undo), _put_states.bind(redo))
	ed.dirty = true
	if ed.has_method("_update_ui"):
		ed._update_ui()


## [[node, ECO, selection]...] put back (undo / redo).
func _put_states(states: Array) -> void:
	for s in states:
		var n: Variant = s[0]
		if not is_eco(n):
			continue
		put_eco(n, s[1])
		if ec_edit and (n as Object).get_instance_id() in ec_parts.map(func(v): return int(v) if v is int else (v as Object).get_instance_id()):
			set_sel(n, s[2])
	_refresh_panel()


## One object's ECO changed (an op, a material) - one undo step. `new_sel`: its selection after (null: kept).
func apply_eco(n: MeshInstance3D, o: Dictionary, name: String, new_sel: Variant = null) -> void:
	var s := sel_of(n)
	commit(name, [[n, eco_of(n), o, s, new_sel if new_sel is Dictionary else s]])
