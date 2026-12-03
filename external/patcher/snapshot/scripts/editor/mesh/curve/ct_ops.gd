@abstract
extends "res://scripts/editor/mesh/curve/ct_input.gd"
## CurveTools 7/11 - operations: symmetry and mirroring, curve operations, the interactive ones (extrude, offset, fillet,
## revolve, pipe).
## CurveTools is one class in a chain of files, each extending the one before (scripts/editor/mesh/curve/):
## ct_base < ct_solids < ct_ecurve < ct_bake < ct_pick < ct_input < ct_ops < ct_mesh_ops < ct_view < ct_panel
## < curve_tools.gd - the class the editor makes and calls. A function may call any in its own file or below;
## one defined higher up but called lower down is declared @abstract at the end of ct_base.

## The points this drag moves: [[curve, point]...].
func _dragged_points() -> Array:
	var out := []
	if _drag.has("group"):
		for e in _drag["group"]:
			out.append([int(e[0]), int(e[1])])
	elif _drag.has("handle"):
		var h: Array = _drag["handle"]
		out.append([int(h[0]), int(h[1])])
		for e in _drag.get("multi", []):
			out.append([int(e[0]), int(e[1])])
	return out


## The model-space mirror of `q` across each symmetry axis that's on.
func _sym_mirror(q: Vector3) -> Vector3:
	var m := q
	for a in 3:
		if ed.sym[a]:
			m[a] = -m[a]
	return m


## Each dragged point's twin across the symmetry plane - the vertex (of any edge) where its mirror image is,
## within a millimetre or so: [[curve, point, its curve's placement, the dragged one (index into `pts`),
## on the plane]...]. A point on the plane is its own twin: kept on it.
func _find_twins(pts: Array) -> Array:
	var own := owner_xfs()
	var moving := {}
	for e in pts:
		moving[Vector2i(int(e[0]), int(e[1]))] = true
	var tol := 0.002
	var grid := {}   # (every vertex by place, a cell of `tol` - not a search over thousands each)
	for ci in curves.size():
		var x := cx(curves[ci], own)
		var k: PackedVector3Array = curves[ci]["ctrl"]
		for j in k.size():
			var w := x * k[j]
			var cell := Vector3i((w / tol).floor())
			if not grid.has(cell):
				grid[cell] = []
			grid[cell].append([ci, j, w])
	var out := []
	for n in pts.size():
		var ci: int = pts[n][0]
		var j: int = pts[n][1]
		var w: Vector3 = cx(curves[ci], own) * (curves[ci]["ctrl"] as PackedVector3Array)[j]
		var m := _sym_mirror(w)
		if m.distance_to(w) < tol:
			out.append([ci, j, cx(curves[ci], own), n, true])
			continue
		var c0 := Vector3i((m / tol).floor())
		var best = null
		var bd := tol
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					for e in grid.get(c0 + Vector3i(dx, dy, dz), []):
						if moving.has(Vector2i(int(e[0]), int(e[1]))):
							continue
						var dd: float = (e[2] as Vector3).distance_to(m)
						if dd < bd:
							bd = dd
							best = e
		if best != null:
			out.append([int(best[0]), int(best[1]), cx(curves[int(best[0])], own), n, false])
	return out


## The twins put where their dragged points' mirror images are now (a point on the plane kept on it).
func _move_twins(twins: Array) -> void:
	var pts := _dragged_points()
	var own := owner_xfs()
	for t in twins:
		var src: Array = pts[int(t[3])]
		var sx := cx(curves[int(src[0])], own)
		var w: Vector3 = sx * (curves[int(src[0])]["ctrl"] as PackedVector3Array)[int(src[1])]
		var x: Transform3D = t[2]
		var k: PackedVector3Array = curves[int(t[0])]["ctrl"]
		var was := k[int(t[1])]
		if bool(t[4]):
			for a in 3:
				if ed.sym[a]:
					w[a] = 0.0   # (on the mirror's plane: stays on it)
			k[int(t[1])] = sx.affine_inverse() * w
		else:
			k[int(t[1])] = x.affine_inverse() * _sym_mirror(w)
		curves[int(t[0])]["ctrl"] = k
		_move_corner(int(t[0]), was, k[int(t[1])])


## The symmetry tools for the right-click menu: X / Y / Z on or off, and the picked solids mirrored.
func sym_items() -> Array:
	var out := []
	for a in 3:
		var ax: int = a
		out.append(["m_sym_" + "xyz"[a], "Symmetry %s%s" % ["XYZ"[a], " (on)" if ed.sym[a] else ""], "",
			"Dragging a vertex moves its twin across the model's %s too (the vertex where its mirror image\nis); a vertex on the mirror's plane stays on it." % "XYZ"[a],
			func(): ed.sym[ax] = not ed.sym[ax]; ed._update_ui(), true])
	var targets := _mirror_targets()
	for a in 3:
		var ax: int = a
		out.append(["m_mirror_x", "Mirror solid%s across %s" % ["s" if targets.size() > 1 else "", "XYZ"[a]], "",
			"A copy of the picked solid on the other side of the model's %s - its own edges, mirrored\n(a left arm's copy is a right arm: bone and name too). Edit it as any solid." % "XYZ"[a],
			func(): mirror_solids(ax), not targets.is_empty()])
	return out


## The solids a Mirror would copy: the one picked whole, else the selected ECurve objects.
func _mirror_targets() -> Array:
	if picked_solid() != null:
		return [picked_solid()]
	return ed.selected_parts().filter(func(p): return (p as Node).has_meta("curve_solid"))


## The picked solids mirrored across the model's `axis` plane: each a copy beside it on the other side -
## its edges copied (new ones of its own), placed mirrored; a skinned one's bone and name swapped side
## (" L" / " R"). One undo step.
func mirror_solids(axis := 0) -> void:
	var targets := _mirror_targets()
	if targets.is_empty():
		ed._say("Mirror solid: pick a solid first.")
		return
	var scl := Vector3.ONE
	scl[axis] = -1.0
	var mg: Transform3D = ed.model.global_transform
	var mw := mg * Transform3D(Basis.from_scale(scl)) * mg.affine_inverse()
	var made := []   # [copy, parent, its new curves]
	for p: MeshInstance3D in targets:
		var spec: Dictionary = p.get_meta("curve_solid")
		var idmap := {}
		var new_cs := []
		for id in spec_ids(spec):
			var i := _curve_index(int(id))
			if i < 0:
				continue
			var c: Dictionary = (curves[i] as Dictionary).duplicate(true)
			_fresh(c)
			c["name"] = _side_swap(str(c.get("name", "Edge")))
			idmap[int(id)] = int(c["id"])
			new_cs.append(c)
		var sp := remap_spec(spec, idmap)
		sp["net"] = int(Time.get_ticks_usec() % 2000000000) + made.size()   # (its own edge net: worked out afresh)
		if sp.has("bone_name"):
			sp["bone_name"] = _side_swap(str(sp["bone_name"]))
		if str(sp.get("bone", "")) != "":
			sp["bone"] = "auto"   # (its weights from the bones on its own side when it's saved)
		var d := MeshInstance3D.new()
		d.name = ed._unique(_side_swap(str(p.name)) if _side_swap(str(p.name)) != str(p.name) else str(p.name) + " mirrored")
		d.mesh = p.mesh
		d.material_override = p.material_override
		for si in p.mesh.get_surface_count():
			if p.get_surface_override_material(si):
				d.set_surface_override_material(si, p.get_surface_override_material(si))
		var pg: Transform3D = p.get_parent().global_transform
		d.transform = pg.affine_inverse() * mw * pg * p.transform
		d.set_meta("curve_solid", sp)
		d.set_meta("curve_solid_key", _solid_key(sp))
		if p.has_meta("ecurve_skin"):
			d.set_meta("ecurve_skin", p.get_meta("ecurve_skin"))
		made.append([d, p.get_parent(), new_cs, p.get_index() + 1])
	var add := func():
		for e in made:
			var dn: MeshInstance3D = e[0]
			(e[1] as Node).add_child(dn)
			(e[1] as Node).move_child(dn, mini(int(e[3]), (e[1] as Node).get_child_count() - 1))
			dn.owner = ed.model
			for c in e[2]:
				curves.append(c)
		ed._fill_parts()
		refresh_solids()
		_refresh_panel()
		ed.view.request()
	var remove := func():
		var gone := {}
		for e in made:
			(e[1] as Node).remove_child(e[0])
			for c in e[2]:
				gone[int(c["id"])] = true
		curves = curves.filter(func(c): return not gone.has(int(c.get("id", -1))))
		sel.clear()
		ed._fill_parts()
		refresh_solids()
		_refresh_panel()
		ed.view.request()
	ed._do("Mirror solid", add, remove, made.map(func(e): return e[0]))
	ed._say("%d solid%s mirrored across %s." % [made.size(), "" if made.size() == 1 else "s", "XYZ"[axis]])


## A name with its side swapped: "Fore L Armor" <-> "Fore R Armor", "hand.L" <-> "hand.R", Left <-> Right.
static func _side_swap(n: String) -> String:
	var rx := RegEx.create_from_string("(?<![A-Za-z])([LR])(?![A-Za-z])|Left|Right|left|right")
	var out := ""
	var at := 0
	for m in rx.search_all(n):
		out += n.substr(at, m.get_start() - at)
		var t := m.get_string()
		out += {"L": "R", "R": "L", "Left": "Right", "Right": "Left", "left": "right", "right": "left"}.get(t, t)
		at = m.get_end()
	return out + n.substr(at)


## (while dragging) the axis it moves along, through where it started, and how far it's gone.
func _draw_drag() -> void:
	if _drag.is_empty() or not _drag.has("start") or not _drag.get("moved", false):
		return
	var mx := _mx()
	var o: Vector3 = _drag["start"]
	var f := layer.get_theme_default_font()
	var fs := maxi(Settings.MIN_FONT, 14)
	var d: Vector3 = _drag.get("delta", Vector3.ZERO)
	var txt := ""
	if _drag.has("axis"):
		var a: Vector3 = _drag["axis"]
		var k := [Vector3.RIGHT, Vector3.UP, Vector3.BACK].find(a)
		var col: Color = AXIS_COLS[k]
		var pts := PackedVector2Array()
		for t in [-50.0, -5.0, -1.0, 0.0, 1.0, 5.0, 50.0]:
			var w: Vector3 = mx * (o + a * float(t))
			if not ed.view.behind(w):
				pts.append(ed.view.project(w))
		if pts.size() >= 2:
			layer.draw_polyline(pts, Color(col, 0.75), 1.5, true)
		txt = "%s %+.3f m" % ["XYZ"[k], d.dot(a)]
	elif _drag.has("plane_n"):
		txt = "%+.3f  %+.3f  %+.3f m" % [d.x, d.y, d.z]
	# the guides it's lined up with: dashed, in the axis's colour, from what it lines up with
	var p := o + d
	var sp := _screen(p)
	var notes := []
	for g: Dictionary in _drag.get("guides", []):
		var k := int(g["k"])
		var col: Color = AXIS_COLS[k]
		var src: Vector3 = g["at"]
		if str(g["kind"]) == "face":
			# (a level line across the view through the point - the flat face's height)
			var other := (k + 1) % 3 if _axis_on_screen(p, (k + 1) % 3) != Vector2.ZERO else (k + 2) % 3
			var ax: Vector3 = [Vector3.RIGHT, Vector3.UP, Vector3.BACK][other]
			var a2 := _screen(p - ax * 0.3)
			var b2 := _screen(p + ax * 0.3)
			layer.draw_dashed_line(a2, b2, Color(col, 0.9), 1.5, 6.0)
			layer.draw_dashed_line(sp, _screen(src), Color(col, 0.45), 1.0, 4.0)
			notes.append("%s level with a flat face" % "XYZ"[k])
		else:
			var ss := _screen(src)
			layer.draw_dashed_line(ss, sp, Color(col, 0.95), 1.5, 6.0)
			layer.draw_arc(ss, 5.0, 0, TAU, 16, Color(col, 0.95), 1.5)
			notes.append("%s same as %s" % ["XYZ"[k], "a vertex on this edge" if str(g["kind"]) == "own" else "a vertex"])
	if not notes.is_empty():
		layer.draw_arc(sp, 6.0, 0, TAU, 16, Color(1, 0.92, 0.8), 1.5)
	if txt != "":
		layer.draw_string(f, sp + Vector2(14, -12), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.92, 0.8))
	for ni in notes.size():
		layer.draw_string(f, sp + Vector2(14, 8 + ni * (fs + 4)), notes[ni], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, AXIS_COLS[int(_drag["guides"][ni]["k"])])


## Keys (the editor asks first). True - taken.
func key(k: InputEventKey) -> bool:
	if has_meta("knife") and k.pressed and not k.echo:
		match k.keycode:
			KEY_ESCAPE:
				knife_stop(); return true
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				knife_cut(); return true   # (as the mesh's knife: Enter or Space cuts)
			KEY_BACKSPACE:
				knife_back(); return true
		return false
	if k.pressed and not k.echo and k.keycode == KEY_K and not k.ctrl_pressed and not k.alt_pressed and op.is_empty() and tool == "" \
			and ed.mode != "edit" and not ed.is_mesh_object(ed.part):   # (a mesh: its own knife, in its Edit mode - MeshEditor)
		begin_knife(); return true
	if not _drag.is_empty() and _drag.has("start") and k.pressed and not k.echo and not k.ctrl_pressed and k.keycode in [KEY_X, KEY_Y, KEY_Z]:
		# (a point or curve being dragged: along that axis - again: free on the plane facing the view)
		var a: Vector3 = {KEY_X: Vector3.RIGHT, KEY_Y: Vector3.UP, KEY_Z: Vector3.BACK}[k.keycode]
		if _drag.get("axis", Vector3.ZERO) == a:
			_drag.erase("axis")
			_drag["plane_n"] = _facing_axis()
		else:
			_drag.erase("plane_n")
			_drag["axis"] = a
		_drag_hint()
		_drag_to(ed._mouse, Input.is_key_pressed(KEY_CTRL))
		return true
	if not op.is_empty():
		match k.keycode:
			KEY_ESCAPE:
				cancel_op()
				return true
			KEY_ENTER, KEY_KP_ENTER:
				if typed != "" and typed.is_valid_float():
					op["value"] = float(typed)
					typed = ""
					_op_update()
				confirm_op()
				return true
			KEY_BACKSPACE:
				typed = typed.substr(0, maxi(0, typed.length() - 1))
				_op_hint()
				return true
			KEY_N:
				if str(op.get("kind", "")) == "extrude":
					op["neg"] = not bool(op.get("neg", false))
					_op_update()
					_op_hint()
					return true
			KEY_X, KEY_Y, KEY_Z:
				if str(op.get("kind", "")) in ["move", "turn", "scale"]:
					# (an axis: again - free again)
					var ax := [KEY_X, KEY_Y, KEY_Z].find(k.keycode)
					op["axis"] = -1 if int(op.get("axis", -1)) == ax else ax
					op.erase("delta")
					if typed == "":
						_xf_motion(ed._mouse)
					else:
						_op_update()
					_op_hint()
				return true   # (while an operation runs, X never reaches the editor's Delete)
		var ch := _typed_char(k)
		if ch != "":
			typed += ch
			if typed.is_valid_float():
				op["value"] = float(typed)
				op.erase("delta")   # (a typed amount: along the axis - X if none)
				_op_update()
			_op_hint()
			return true
		if op.get("kind", "") == "revolve" or op.get("kind", "") == "pipe":
			pass
		return false
	if tool != "":
		match k.keycode:
			KEY_ESCAPE:
				if not placed.is_empty():
					placed = PackedVector3Array()
					plane = {}
					_hint()
					layer.queue_redraw()
				else:
					stop()
				return true
			KEY_ENTER, KEY_KP_ENTER:
				if typed != "":
					apply_typed()
				elif tool in ["line", "spline"] and placed.size() >= 2:
					_finish(false)
				return true
			KEY_BACKSPACE:
				if typed != "":
					typed = typed.substr(0, typed.length() - 1)
				elif not placed.is_empty():
					placed.remove_at(placed.size() - 1)
				_hint()
				layer.queue_redraw()
				return true
			KEY_EQUAL, KEY_KP_ADD:
				sides = mini(sides + 1, 64)
				_hint()
				layer.queue_redraw()
				return true
			KEY_MINUS, KEY_KP_SUBTRACT:
				if typed == "" and tool == "polygon":
					sides = maxi(sides - 1, 3)
					_hint()
					layer.queue_redraw()
					return true
		var ch := _typed_char(k)
		if ch != "" and not placed.is_empty():
			typed += ch
			_hint()
			return true
	if k.pressed and k.ctrl_pressed and k.keycode == KEY_J and ed.curve_tab_shown() and (sel.size() >= 2 or picked_solid() != null):
		merge_curves_selected()
		return true
	# tool keys: only with the Curve modeling tab showing (so they don't clash with the mesh keys)
	if not ed.curve_tab_shown() or k.ctrl_pressed:
		return _sel_keys(k)
	match k.keycode:
		KEY_L:
			if not k.shift_pressed:
				begin("line"); return true
		KEY_P:
			begin("polygon" if k.shift_pressed else "spline"); return true
		KEY_C:
			begin("arc" if k.shift_pressed else "circle"); return true
		KEY_R:
			if k.shift_pressed:
				begin("rect"); return true
		KEY_E:
			if not picked_patch().is_empty() and picked_points().is_empty() and not k.shift_pressed:
				begin_face_extrude(); return true
			if not picked_points().is_empty() and not k.shift_pressed:
				extrude_points(); return true
			if not sel.is_empty() and not k.shift_pressed:
				begin_extrude(); return true
		KEY_M:
			if k.alt_pressed and not k.shift_pressed and not curves.is_empty():
				merge_by_distance(); return true
			if picked_points().size() >= 2 and not k.shift_pressed:
				merge_points(); return true
		KEY_Y:
			if not picked_points().is_empty() and not k.shift_pressed:
				separate_points(); return true
		KEY_F:
			if picked_points().size() == 2 and not k.shift_pressed:
				connect_points(); return true
	return _sel_keys(k)


## Keys on the selected curves (any tab): Delete / X, Shift+D, Esc.
func _sel_keys(k: InputEventKey) -> bool:
	if sel.is_empty() or k.ctrl_pressed:
		return false
	match k.keycode:
		KEY_DELETE, KEY_X:
			if not picked_points().is_empty():
				delete_points(); return true
			delete_selected(); return true
		KEY_D:
			if k.shift_pressed:
				duplicate_selected(); return true
		KEY_G:
			if not k.shift_pressed and not k.alt_pressed:
				begin_xf("move"); return true
		KEY_R:
			if not k.shift_pressed and not k.alt_pressed:
				begin_xf("turn"); return true
		KEY_S:
			if not k.shift_pressed and not k.alt_pressed:
				begin_xf("scale"); return true
		KEY_ESCAPE:
			select(-1); return true
	return false


static func _typed_char(k: InputEventKey) -> String:
	var u := k.unicode
	if u >= 48 and u <= 57:
		return char(u)
	if u in [46, 45, 32, 44]:   # . - space ,
		return char(u)
	return ""


func delete_selected() -> void:
	if not _need(1, "Delete"):
		return
	var before := _state()
	var keep := []
	for i in curves.size():
		if not i in sel:
			keep.append(curves[i])
	curves = keep
	sel = []
	_changed("Delete edges", before)


func duplicate_selected() -> void:
	if not _need(1, "Duplicate"):
		return
	var before := _state()
	var shift: Vector3 = Vector3.RIGHT * grid_step * 4.0
	var made := []
	var own := owner_xfs()
	for i in sel:
		var c: Dictionary = _fresh(baked(curves[i], cx(curves[i], own)))
		var k: PackedVector3Array = c["ctrl"]
		for j in k.size():
			k[j] += shift
		c["ctrl"] = k
		curves.append(c)
		made.append(curves.size() - 1)
	sel = made
	_changed("Duplicate edges", before)


## The selected curves mirrored across the model's `axis` plane (copies; `copy` false: in place).
func mirror_selected(axis := 0, copy := true) -> void:
	if not _need(1, "Mirror"):
		return
	var before := _state()
	var made := []
	var own := owner_xfs()
	for i in sel:
		var c: Dictionary = baked(curves[i], cx(curves[i], own)) if copy else curves[i].duplicate(true)
		var k: PackedVector3Array = c["ctrl"]
		for j in k.size():
			k[j][axis] = -k[j][axis]
		c["ctrl"] = k
		var n: Vector3 = c.get("n", Vector3.UP)
		n[axis] = -n[axis]
		c["n"] = n
		var ms := Vector3.ONE
		ms[axis] = -1.0
		_xf_tangents(c, Basis.from_scale(ms))
		if copy:
			curves.append(_fresh(c))
			made.append(curves.size() - 1)
		else:
			curves[i] = c
	if copy:
		sel = made
	_changed("Mirror edges", before)


## `count` copies of the selected curves round the model's Y axis (the originals among them).
func radial_array(count := 6, axis := Vector3.UP) -> void:
	if not _need(1, "Radial array"):
		return
	var before := _state()
	var src := sel.duplicate()
	var own := owner_xfs()
	for s in range(1, count):
		var ang := TAU * s / count
		for i in src:
			var c: Dictionary = _fresh(baked(curves[i], cx(curves[i], own)))
			var k: PackedVector3Array = c["ctrl"]
			for j in k.size():
				k[j] = k[j].rotated(axis, ang)
			c["ctrl"] = k
			c["n"] = (c.get("n", Vector3.UP) as Vector3).rotated(axis, ang)
			curves.append(c)
			sel.append(curves.size() - 1)
	_changed("Radial array", before)


func reverse_selected() -> void:
	if not _need(1, "Reverse"):
		return
	var before := _state()
	for i in sel:
		var c: Dictionary = curves[i]
		var k: PackedVector3Array = c["ctrl"]
		if str(c["kind"]) == "circle":
			continue
		k.reverse()
		c["ctrl"] = k
		if c.has("radii"):
			var r: PackedFloat32Array = c["radii"]
			r.reverse()
			c["radii"] = r
		if c.has("sharp"):
			var sh: PackedByteArray = c["sharp"]
			sh.reverse()
			c["sharp"] = sh
	_changed("Reverse edges", before)


func toggle_closed() -> void:
	if not _need(1, "Close / open"):
		return
	var before := _state()
	for i in sel:
		var c: Dictionary = curves[i]
		if str(c["kind"]) in ["line", "spline", "path"] and (c["ctrl"] as PackedVector3Array).size() >= 3:
			c["closed"] = not c.get("closed", false)
	_changed("Close / open edges", before)


## Two open curves joined into one at their nearest ends (a line and a spline: a spline).
func join_selected() -> void:
	if not _need(2, "Join"):
		return
	var a: Dictionary = curves[sel[0]]
	var b: Dictionary = curves[sel[1]]
	if not (str(a["kind"]) in ["line", "spline"] and str(b["kind"]) in ["line", "spline"]) or a.get("closed", false) or b.get("closed", false):
		ed._say("Join: two open lines or splines.")
		return
	var before := _state()
	var own := owner_xfs()
	var c := join(baked(a, cx(a, own)), baked(b, cx(b, own)))
	var keep := []
	for i in curves.size():
		if not i in [sel[0], sel[1]]:
			keep.append(curves[i])
	keep.append(_fresh(c))
	curves = keep
	sel = [curves.size() - 1]
	_changed("Join edges", before)


static func join(a: Dictionary, b: Dictionary) -> Dictionary:
	var ka: PackedVector3Array = (a["ctrl"] as PackedVector3Array).duplicate()
	var kb: PackedVector3Array = (b["ctrl"] as PackedVector3Array).duplicate()
	var ends := [[ka[ka.size() - 1], kb[0], false, false], [ka[ka.size() - 1], kb[kb.size() - 1], false, true],
		[ka[0], kb[0], true, false], [ka[0], kb[kb.size() - 1], true, true]]
	var best: Array = ends[0]
	for e in ends:
		if (e[0] as Vector3).distance_to(e[1]) < (best[0] as Vector3).distance_to(best[1]):
			best = e
	if best[2]:
		ka.reverse()
	if best[3]:
		kb.reverse()
	var start := 1 if ka[ka.size() - 1].distance_to(kb[0]) < 1e-5 else 0
	for j in range(start, kb.size()):
		ka.append(kb[j])
	var kind := "line" if str(a["kind"]) == "line" and str(b["kind"]) == "line" else "spline"
	var closed := ka.size() >= 4 and ka[0].distance_to(ka[ka.size() - 1]) < 1e-5
	if closed:
		ka.remove_at(ka.size() - 1)
	return {"kind": kind, "ctrl": ka, "closed": closed, "n": a.get("n", Vector3.UP), "name": a.get("name", "Curve")}


## The picked closed curves combined on their plane - "union" (one outline), "subtract" (the first
## picked minus the others: what's inside it becomes holes), "intersect" (what they all share) - the
## results (outlines and holes, as closed lines) in place of them. One undo step.
func curve_boolean(op: String) -> void:
	var what: String = {"union": "Union edges", "subtract": "Subtract edges", "intersect": "Intersect edges"}[op]
	if not _need(2, what):
		return
	var own := owner_xfs()
	var cs := []
	for i in sel:
		if not curves[i].get("closed", false):
			ed._say("%s: closed edges only (%s is open)." % [what, curves[i].get("name", "an edge")])
			return
		cs.append(baked(curves[i], cx(curves[i], own)))
	var out := curve_bool(cs, op)
	# (what was brought onto the first one's plane, and what couldn't be)
	var n0: Vector3 = (cs[0].get("n", Vector3.UP) as Vector3).normalized()
	var o0: Vector3 = (cs[0]["ctrl"] as PackedVector3Array)[0]
	var lifted := 0
	var angled := 0
	var edge := []
	for ci in range(1, cs.size()):
		var c: Dictionary = cs[ci]
		if not projectable(c, n0):
			edge.append(str(c.get("name", "an edge")))
		elif not _parallel(c, n0):
			angled += 1
		elif not coplanar([cs[0], c]):
			lifted += 1
	var note := ""
	if lifted > 0:
		note += " %d on %s brought onto the first's plane." % [lifted, "a parallel plane" if lifted == 1 else "parallel planes"]
	if angled > 0:
		note += " %d at an angle projected onto it (as seen square-on from it)." % angled
	if not edge.is_empty():
		note += " Left out, edge-on to it: %s." % ", ".join(edge)
	if out.is_empty():
		ed._say("%s: nothing is left.%s" % [what, note])
		return
	var before := _state()
	var keep := []
	for i in curves.size():
		if not i in sel:
			keep.append(curves[i])
	sel = []
	for c in out:
		c["name"] = "%s %d" % [{"union": "Union", "subtract": "Cut", "intersect": "Common"}[op], _nid()]
		keep.append(_fresh(c))
		sel.append(keep.size() - 1)
	curves = keep
	_changed(what, before)
	ed._say("%s: %d edge%s made on the first picked edge's plane (holes among them: extrude or fill them all together).%s" % [what, out.size(), "" if out.size() == 1 else "s", note])


## The picked closed curves with many points (a boolean's result from before, a dense outline) made
## lean: their corners and straight sides kept, a point every ~40° along their bends (a path). Their
## ids stay: the solids made from them follow. One undo step.
func simplify_selected() -> void:
	if not _need(1, "Simplify edge"):
		return
	var before := _state()
	var done := 0
	var was := 0
	var now_n := 0
	for i in sel:
		var c: Dictionary = curves[i]
		var lean := simplified(c)
		if lean.is_empty():
			continue
		was += (c["ctrl"] as PackedVector3Array).size()
		now_n += (lean["ctrl"] as PackedVector3Array).size()
		for k in ["kind", "ctrl", "sharp", "closed"]:
			if lean.has(k):
				c[k] = lean[k]
		if not lean.has("sharp"):
			c.erase("sharp")
		for k in ["radii", "tin", "tout"]:
			c.erase(k)
		_reparam_holding(int(c.get("id", -1)))   # (a baked solid's edge: its mesh kept, its edge points placed along it anew)
		done += 1
	if done == 0:
		ed._say("Simplify edge: pick closed lines or paths with more vertices than they need.")
		return
	_changed("Simplify edge", before)
	ed._say("Simplified %d edge%s: %d vertices -> %d." % [done, "" if done == 1 else "s", was, now_n])


## `c` (a closed line or path with many points) as a lean line or path ({} - nothing to gain): its vertices
## that matter kept (in 3D - a rim round a curved solid isn't flat), the corners sharp, the bends smooth;
## checked against the edge as it was and made finer till it keeps its shape within half a percent of its size.
static func simplified(c: Dictionary) -> Dictionary:
	if not c.get("closed", false) or not str(c["kind"]) in ["line", "path"] or (c["ctrl"] as PackedVector3Array).size() < 7:
		return {}
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var k: PackedVector3Array = c["ctrl"]
	var n := k.size()
	var orig := sample(c)
	var box := AABB(k[0], Vector3.ZERO)
	for q in k:
		box = box.expand(q)
	var size := maxf(box.size.length(), 1e-6)
	# (split at the vertex farthest from the first: two runs, each made lean on its own)
	var far := 0
	for i in n:
		if k[i].distance_to(k[0]) > k[far].distance_to(k[0]):
			far = i
	var loop := k.duplicate()
	loop.append(k[0])
	var tol := size * 0.06   # (loose first - a smooth path through few vertices follows a bend chords can't - then finer till it fits)
	for attempt in 9:
		var keep := PackedByteArray()
		keep.resize(loop.size())
		keep[0] = 1
		keep[far] = 1
		keep[loop.size() - 1] = 1
		EN._dp(loop, 0, far, tol, keep)
		EN._dp(loop, far, loop.size() - 1, tol, keep)
		var idx := []
		for i in n:
			if keep[i] == 1:
				idx.append(i)
		if idx.size() < 3 or idx.size() >= n:
			return {}
		var pts := PackedVector3Array()
		var sh := PackedByteArray()
		var any_smooth := false
		for i in idx:
			pts.append(k[i])
			# (a corner of the edge as it was - a turn over 40 degrees at that vertex: kept sharp)
			var d0 := (k[i] - k[(i - 1 + n) % n]).normalized()
			var d1 := (k[(i + 1) % n] - k[i]).normalized()
			var corner := d0.angle_to(d1) > deg_to_rad(40.0)
			sh.append(1 if corner else 0)
			any_smooth = any_smooth or not corner
		var e := {"kind": "path" if any_smooth else "line", "ctrl": pts, "closed": true}
		if any_smooth:
			e["sharp"] = sh
		# (its shape checked: every point of the edge as it was near the new one)
		var s := sample(e)
		s.append(s[0])
		var worst := 0.0
		for q in orig:
			var best := INF
			for j in range(1, s.size()):
				best = minf(best, Geometry3D.get_closest_point_to_segment(q, s[j - 1], s[j]).distance_to(q))
			worst = maxf(worst, best)
		if worst <= size * 0.005:
			return e
		tol *= 0.5
	return {}


## A baked solid holding the curve with id `id` (its points just changed in number and place - simplified):
## its mesh kept as it is, its edge points on that curve placed along it anew (by where they are), the
## curves as they are now its start.
func _reparam_holding(id: int) -> void:
	var p := _edges_part_of(id)
	if p == null:
		return
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var spec := _rebase_part(p)
	var chs: Array = spec.get("chains", [])
	var ci := -1
	for j in chs.size():
		if int(chs[j].get("id", -1)) == id:
			ci = j
	var cv := curve_by_id(id)
	if ci < 0 or cv.is_empty():
		_set_edges_spec(p, spec)
		return
	var flat: Array = spec["mesh"]["v"]
	var fv: Array = (spec.get("fv", []) as Array).duplicate(true)
	var on := []
	var pts := PackedVector3Array()
	for e in fv:
		if int(e[1]) == ci:
			var vi := int(e[0])
			on.append(e)
			pts.append(Vector3(flat[vi * 3], flat[vi * 3 + 1], flat[vi * 3 + 2]))
	var ts: PackedFloat32Array = EN.params(pts, cv)
	for j in on.size():
		on[j][2] = ts[j]
	spec["fv"] = fv
	_set_edges_spec(p, spec)


## The closed curves `cs` (placed) all on the first one's plane.
static func coplanar(cs: Array) -> bool:
	var n: Vector3 = (cs[0].get("n", Vector3.UP) as Vector3).normalized()
	var o: Vector3 = (cs[0]["ctrl"] as PackedVector3Array)[0]
	for c in cs:
		if absf((c.get("n", Vector3.UP) as Vector3).normalized().dot(n)) < 0.999:
			return false
		for q in sample(c):
			if absf((q - o).dot(n)) > 1e-3:
				return false
	return true


## A bezier between the nearest ends of two selected curves, leaving each along its own direction.
func bridge_selected() -> void:
	if not _need(2, "Bridge"):
		return
	var own := owner_xfs()
	var ca := baked(curves[sel[0]], cx(curves[sel[0]], own))
	var sa := sample(ca)
	var sb := sample(baked(curves[sel[1]], cx(curves[sel[1]], own)))
	var c := bridge(sa, sb)
	if c.is_empty():
		return
	c["n"] = ca.get("n", Vector3.UP)
	add_curve(c)


static func bridge(sa: PackedVector3Array, sb: PackedVector3Array) -> Dictionary:
	if sa.size() < 2 or sb.size() < 2:
		return {}
	var best := INF
	var pick := [0, 0]
	for ea in [0, sa.size() - 1]:
		for eb in [0, sb.size() - 1]:
			var d := sa[ea].distance_to(sb[eb])
			if d < best:
				best = d
				pick = [ea, eb]
	var a := sa[pick[0]]
	var b := sb[pick[1]]
	var ta := (a - sa[1 if pick[0] == 0 else sa.size() - 2]).normalized()
	var tb := (b - sb[1 if pick[1] == 0 else sb.size() - 2]).normalized()
	var L := maxf(a.distance_to(b) / 3.0, 1e-4)
	return {"kind": "bezier", "ctrl": PackedVector3Array([a, a + ta * L, b + tb * L, b]), "closed": false}


## Curve `c` offset by `d` in its plane (outward for a closed one turning left): a line's corners
## mitred, a circle's radius, a spline's points moved along the curve's side.
static func offset(c: Dictionary, d: float) -> Dictionary:
	var out := c.duplicate(true)
	var k: PackedVector3Array = (c["ctrl"] as PackedVector3Array).duplicate()
	var n: Vector3 = (c.get("n", Vector3.UP) as Vector3).normalized()
	var closed: bool = c.get("closed", false)
	match str(c["kind"]):
		"circle":
			var r := k[0].distance_to(k[1])
			k[1] = k[0] + (k[1] - k[0]).normalized() * maxf(r + d, 1e-4)
		"line", "spline", "path":
			var m := k.size()
			var s := _side_sign(k, n, closed)
			var res := PackedVector3Array()
			for i in m:
				var has_prev := closed or i > 0
				var has_next := closed or i < m - 1
				var e0 := (k[i] - k[(i - 1 + m) % m]).normalized() if has_prev else Vector3.ZERO
				var e1 := (k[(i + 1) % m] - k[i]).normalized() if has_next else Vector3.ZERO
				var n0 := e0.cross(n) * s
				var n1 := e1.cross(n) * s
				if not has_prev:
					n0 = n1
				if not has_next:
					n1 = n0
				var bis := (n0 + n1)
				if bis.length() < 1e-6:
					bis = n0
				bis = bis.normalized()
				var cosh := maxf(bis.dot(n0), 0.2)
				res.append(k[i] + bis * (d / cosh))
			k = res
		_:
			var s2 := sample(c)
			k = s2
			out["kind"] = "spline"
			return offset(out.merged({"ctrl": s2}, true), d)
	out["ctrl"] = k
	if out.has("radii"):
		var rr: PackedFloat32Array = (out["radii"] as PackedFloat32Array).duplicate()
		for i in rr.size():
			rr[i] = maxf(0.0, rr[i] + d) if rr[i] > 0.0 else 0.0
		out["radii"] = rr
	return out


## +1 if the edge x normal points outward of closed loop `k` (it turns left about `n`), else -1.
static func _side_sign(k: PackedVector3Array, n: Vector3, closed: bool) -> float:
	if not closed:
		return 1.0
	var a := 0.0
	for i in k.size():
		a += k[i].cross(k[(i + 1) % k.size()]).dot(n)
	return 1.0 if a > 0.0 else -1.0


# --- interactive operations: extrude, offset, fillet corners, revolve, pipe -----------------------

## The picked curves moved (G), turned (R) or scaled (S) in 3D with the mouse - X / Y / Z: along /
## about an axis, a typed number: exactly that far / many degrees / times; click keeps it. The solids
## made from them follow. (A placed curve - its solid moved - turns where it shows.)
func begin_xf(mode: String) -> void:
	var pts := _xf_points()
	if not pts.is_empty():
		# (picked points - or a picked patch's every point: moved, turned or scaled about their middle;
		# a baked solid's edges joined to them follow at the corners they share)
		stop()
		var own0 := owner_xfs()
		var c0 := Vector3.ZERO
		for e in pts:
			c0 += cx(curves[int(e[0])], own0) * (curves[int(e[0])]["ctrl"][int(e[1])] as Vector3)
		c0 /= pts.size()
		op = {"kind": mode, "value": 1.0 if mode == "scale" else 0.0, "start": 0.0, "before": _state(), "pivot": c0,
			"axis": -1, "m0": ed._mouse, "orig": curves.duplicate(true), "own": own0, "centre": c0, "n": Vector3.UP, "points": pts}
		typed = ""
		_op_update()
		_op_hint()
		return
	if not _need(1, {"move": "Move edges", "turn": "Turn edges", "scale": "Scale edges"}[mode]):
		return
	if _any_baked(sel):
		ed._say("A baked solid's edges are part of it: drag their vertices to reshape it (move the solid to move them).")
		return
	stop()
	var own := owner_xfs()
	var centre := Vector3.ZERO
	var cnt := 0
	for i in sel:
		for q in sample(baked(curves[i], cx(curves[i], own))):
			centre += q
			cnt += 1
	centre /= maxf(1, cnt)
	op = {"kind": mode, "value": 1.0 if mode == "scale" else 0.0, "start": 0.0, "before": _state(), "pivot": centre,
		"axis": -1, "m0": ed._mouse, "orig": curves.duplicate(true), "own": own, "centre": centre, "n": Vector3.UP}
	typed = ""
	_op_update()
	_op_hint()


func _axis_dir(ax: int) -> Vector3:
	return [Vector3.RIGHT, Vector3.UP, Vector3.BACK][ax]


## The move / turn / scale from the mouse at `at` (from where it was when it started).
func _xf_motion(at: Vector2) -> void:
	var mode: String = op["kind"]
	var mx := _mx()
	var pv: Vector3 = op["pivot"]
	var pw := mx * pv
	var ps: Vector2 = ed.view.project(pw)
	var m0: Vector2 = op["m0"]
	var ax: int = op.get("axis", -1)
	var free := Input.is_key_pressed(KEY_CTRL)
	match mode:
		"move":
			if ax >= 0:
				var dw: Vector3 = (mx.basis * _axis_dir(ax)).normalized()
				var d: float = (ed.view.on_line(at, pw, dw) - ed.view.on_line(m0, pw, dw)).dot(dw) / maxf(mx.basis.get_scale().x, 1e-6)
				op["value"] = d if free else snappedf(d, grid_step)
				op.erase("delta")
			else:
				# (over the plane facing the view, through the curves' middle)
				var dw: Vector3 = ed.view.on_view_plane(at, pw) - ed.view.on_view_plane(m0, pw)
				var d: Vector3 = mx.basis.inverse() * dw
				if not free:
					d = d.snapped(Vector3.ONE * grid_step)
				op["delta"] = d
				op["value"] = d.length()
		"turn":
			var a0 := (m0 - ps).angle()
			var a1 := (at - ps).angle()
			var deg := rad_to_deg(wrapf(a1 - a0, -PI, PI))
			op["value"] = deg if free else snappedf(deg, 15.0)
		"scale":
			var f := (at - ps).length() / maxf((m0 - ps).length(), 1.0)
			op["value"] = f if free else snappedf(f, 0.05)
	_op_update()
	_op_hint()


## The transform (model space, about the pivot) the operation makes now.
func _xf_now() -> Transform3D:
	var mode: String = op["kind"]
	var pv: Vector3 = op["pivot"]
	var ax: int = op.get("axis", -1)
	var v: float = op["value"]
	match mode:
		"move":
			var d: Vector3 = op["delta"] if op.has("delta") else _axis_dir(maxi(ax, 0)) * v
			return Transform3D(Basis(), d)
		"turn":
			# (about the axis, or the line of sight - turning the way the mouse goes round on screen)
			var dir: Vector3
			if ax >= 0:
				dir = _axis_dir(ax)
				var vz: Vector3 = _mx().basis.inverse() * ed.view.cam.global_basis.z
				if dir.dot(vz) < 0.0:
					dir = -dir
			else:
				dir = (_mx().basis.inverse() * ed.view.cam.global_basis.z).normalized()
			var b := Basis(dir.normalized(), deg_to_rad(-v))
			return Transform3D(b, pv - b * pv)
		"scale":
			var s := Vector3.ONE * v
			if ax >= 0:
				s = Vector3.ONE
				s[ax] = v
			var b := Basis.from_scale(s)
			return Transform3D(b, pv - b * pv)
	return Transform3D()


## The picked curves (from where they were) put through the operation's transform.
func _xf_apply() -> void:
	var t := _xf_now()
	var own: Dictionary = op.get("own", {})
	if op.has("points"):
		var moved := []
		for e in op["points"]:
			var c: Dictionary = curves[int(e[0])]
			var x := cx(c, own)
			var k: PackedVector3Array = c["ctrl"]
			var was := k[int(e[1])]
			k[int(e[1])] = x.affine_inverse() * (t * (x * was))
			c["ctrl"] = k
			moved.append([int(e[0]), was, k[int(e[1])]])
		for m in moved:
			_move_corner(int(m[0]), m[1], m[2])
		return
	for i in sel:
		var c: Dictionary = curves[i]
		var x := cx(c, own)
		var xi := x.affine_inverse()
		var k: PackedVector3Array = (c["ctrl"] as PackedVector3Array).duplicate()
		for j in k.size():
			k[j] = xi * (t * (x * k[j]))
		c["ctrl"] = k
		_xf_tangents(c, xi.basis * t.basis * x.basis)
		var n: Vector3 = c.get("n", Vector3.UP)
		var nw: Vector3 = (x.basis * n)
		nw = (t.basis.inverse().transposed() * nw).normalized()
		c["n"] = (xi.basis * nw).normalized()
		if c.has("radii") and str(op["kind"]) == "scale" and int(op.get("axis", -1)) < 0:
			var r: PackedFloat32Array = (c["radii"] as PackedFloat32Array).duplicate()
			for j in r.size():
				r[j] *= absf(float(op["value"]))
			c["radii"] = r


## The solid an extrusion of height `v` cuts when negative: the one its middle is inside (else the one
## its box overlaps most) - op["target"].
func _neg_target(v: float) -> void:
	if not op.get("neg", false):
		op["target"] = null
		return
	var x := xf_of(op.get("x", []))
	var c: Vector3 = op["centre"]
	var n: Vector3 = op["n"]
	var mid := c + n * v * 0.5
	var t := part_containing(mid)
	if t == null:
		var m := _solid("extrude", v)
		if m:
			t = part_overlapping(x * m.get_aabb())
	op["target"] = t


## The visible part model-space point `pm` is inside (null: none) - a ray from it crosses its skin an
## odd number of times. `skip`: parts not to count.
func part_containing(pm: Vector3, skip := []) -> MeshInstance3D:
	var inv := _mx().affine_inverse()
	for p: MeshInstance3D in ed.parts():
		if p in skip or not p.visible or p.mesh == null:
			continue
		var lp: Vector3 = (inv * p.global_transform).affine_inverse() * pm
		if not p.mesh.get_aabb().grow(1e-4).has_point(lp):
			continue
		var tm := _tri_mesh(p)
		if tm == null:
			continue
		var d := Vector3(0.5773, 0.5774, 0.5772)
		var q := lp
		var hits := 0
		for i in 64:
			var h := tm.intersect_ray(q, d)
			if h.is_empty():
				break
			hits += 1
			q = (h["position"] as Vector3) + d * 1e-5
		if hits % 2 == 1:
			return p
	return null


## The visible part whose box (model space) overlaps `box` most (null: none).
func part_overlapping(box: AABB, skip := []) -> MeshInstance3D:
	var inv := _mx().affine_inverse()
	var best: MeshInstance3D = null
	var most := 0.0
	for p: MeshInstance3D in ed.parts():
		if p in skip or not p.visible or p.mesh == null:
			continue
		var pb: AABB = (inv * p.global_transform) * p.mesh.get_aabb()
		var i := pb.intersection(box)
		var vol := i.size.x * i.size.y * i.size.z
		if vol > most:
			most = vol
			best = p
	return best


func _tri_mesh(p: MeshInstance3D) -> TriangleMesh:
	var cache: Dictionary = get_meta("tri_cache", {})
	var k := p.mesh.get_instance_id()
	if not cache.has(k):
		if cache.size() > 32:
			cache.clear()
		cache[k] = p.mesh.generate_triangle_mesh()
		set_meta("tri_cache", cache)
	return cache[k]


## Solid `cutter` made negative: cut from `target` - a live subtraction when both are made from curves
## (`target` keeps the recipe "it minus the cutter", following both's curves; the cutter's part goes,
## its curves stay). One undo step (with the cutter's own: two).
func cut_from(cutter: MeshInstance3D, target: MeshInstance3D) -> bool:
	if cutter == null or target == null or cutter == target:
		return false
	var keep: bool = ed.shape_tools.keep_b
	ed.shape_tools.keep_b = false
	var ok: bool = ed.shape_tools.boolean("difference", target, cutter, true)
	ed.shape_tools.keep_b = keep
	return ok


const SOLID_ROLES := ["new", "difference", "union", "intersection"]


## The selected solid's role toward the solid it's in: "new" (a solid of its own - positive), or cut /
## join / common with it (a live boolean: the solid it's in keeps the recipe, its role switchable there).
func set_solid_role(i: int) -> void:
	var role: String = SOLID_ROLES[i]
	if role == "new":
		return
	var p: MeshInstance3D = ed.part
	if p == null or not p.has_meta("curve_solid"):
		return
	var inv := _mx().affine_inverse()
	var box: AABB = (inv * p.global_transform) * p.mesh.get_aabb()
	var t := part_containing(box.get_center(), [p])
	if t == null:
		t = part_overlapping(box, [p])
	if t == null:
		ed._say("%s isn't in another solid - nothing to %s." % [p.name, {"difference": "cut", "union": "join", "intersection": "share"}[role]])
		_refresh_panel()
		return
	var keep: bool = ed.shape_tools.keep_b
	ed.shape_tools.keep_b = false
	ed.shape_tools.boolean(role, t, p, true)
	ed.shape_tools.keep_b = keep


func _add_role() -> String:
	var o = _w("add_role")
	return ["difference", "union", "intersection"][(o as OptionButton).selected if o else 0]


## The selected solid's first extrusion height found in its recipe (else 0.5): a new tool's height.
static func _spec_height(spec: Dictionary) -> float:
	if str(spec.get("kind", "")) == "bool":
		return _spec_height(spec.get("a", {}))
	if str(spec.get("kind", "")) in ["extrude", "baked"]:
		return absf(float(spec.get("value", 0.5)))
	return 0.5


## The picked curves added to the selected solid as a new step (extruded both ways from their plane to
## the solid's height), cutting / joined / in common as the Add row says. One undo step.
func add_tool_curves(role := "") -> void:
	var p: MeshInstance3D = ed.part
	var spec := part_spec()
	if p == null or spec.is_empty():
		ed._say("Add: select a solid made from edges first (and pick the edges to add).")
		return
	if role == "":
		role = _add_role()
	var mine := spec_ids(spec)
	var ids := []
	for i in sel:
		var id := int(curves[i].get("id", -1))
		if not id in mine:
			ids.append(id)
	if ids.is_empty():
		ed._say("Add: pick the edges to add (edges this solid isn't made from).")
		return
	var own := owner_xfs()
	var cx0 := cx(curve_by_id(ids[0]), own)
	var inv := _mx().affine_inverse()
	var px: Transform3D = inv * p.global_transform
	var tool := {"kind": "extrude", "ids": ids, "value": _spec_height(spec), "both": true, "segs": segs, "axis": -1}
	var new := {"kind": "bool", "op": role, "a": spec, "b": tool, "b_xf": xf_arr(px.affine_inverse() * cx0)}
	set_recipe(new, {"difference": "Add a cut", "union": "Add a join", "intersection": "Add a common part"}[role])
	sel = []
	_refresh_panel()
	ed._say("%s: %d edge%s added as a %s - its height and role in the recipe." % [p.name, ids.size(), "" if ids.size() == 1 else "s", {"difference": "cut", "union": "join", "intersection": "common part"}[role]])


## The other selected solid added to the selected one as a new step (as the Add row says).
func add_tool_solid(role := "") -> void:
	var p: MeshInstance3D = ed.part
	if p == null:
		ed._say("Add: select the solid, then Ctrl+click the solid to add to it.")
		return
	var other: MeshInstance3D = null
	for q in ed.selected_parts():
		if q != p:
			other = q
	if other == null:
		ed._say("Add: Ctrl+click the other solid too (in the view or the overview) - the last one clicked is this one.")
		return
	if role == "":
		role = _add_role()
	var keep: bool = ed.shape_tools.keep_b
	ed.shape_tools.keep_b = false
	ed.shape_tools.boolean(role, p, other, true)
	ed.shape_tools.keep_b = keep


## The selected solid made negative: cut from the solid it's in (live, both made from curves).
func make_negative() -> void:
	var p: MeshInstance3D = ed.part
	if p == null or not p.has_meta("curve_solid"):
		ed._say("Negative: select a solid made from edges.")
		return
	var inv := _mx().affine_inverse()
	var box: AABB = (inv * p.global_transform) * p.mesh.get_aabb()
	var t := part_containing(box.get_center(), [p])
	if t == null:
		t = part_overlapping(box, [p])
	if t == null:
		ed._say("Negative: %s isn't in another solid - nothing to cut." % p.name)
		return
	cut_from(p, t)


## The latest cut of the selected solid made positive again: it gets back what it was before that cut,
## and the cutter its own part (where it was) - one undo step.
func make_positive() -> void:
	var p: MeshInstance3D = ed.part
	var spec := part_spec()
	if p == null or str(spec.get("kind", "")) != "bool" or str(spec.get("op", "")) != "difference":
		ed._say("Make the cut positive: select a solid with a cut in it.")
		return
	var a_spec: Dictionary = spec["a"]
	var b_spec: Dictionary = spec["b"]
	var ma := solid_of(a_spec)
	var mb := solid_of(b_spec)
	if ma == null or mb == null:
		ed._say("Make the cut positive: its edges are gone.")
		return
	var mat: Material = p.mesh.surface_get_material(0) if p.mesh.get_surface_count() > 0 else null
	ma.surface_set_material(0, mat if mat else MeshIO.default_material())
	mb.surface_set_material(0, MeshIO.default_material())
	var cutter := MeshInstance3D.new()
	cutter.mesh = mb
	cutter.name = ed._unique("Extrusion" if str(b_spec.get("kind", "")) == "extrude" else "Solid")
	cutter.transform = p.transform * xf_of(spec.get("b_xf", []))
	cutter.set_meta("curve_solid", b_spec)
	cutter.set_meta("curve_solid_key", _solid_key(b_spec))
	var old_mesh: Mesh = p.mesh
	var old_key: String = p.get_meta("curve_solid_key", "")
	var model: Node3D = ed.model
	var do_it := func():
		p.mesh = ma
		p.set_meta("curve_solid", a_spec)
		p.set_meta("curve_solid_key", _solid_key(a_spec))
		model.add_child(cutter)
		cutter.owner = model
		ed._fill_parts()
		ed.select_part(cutter)
	var undo_it := func():
		p.mesh = old_mesh
		p.set_meta("curve_solid", spec)
		p.set_meta("curve_solid_key", old_key)
		if cutter.get_parent():
			cutter.get_parent().remove_child(cutter)
		ed._fill_parts()
		ed.select_part(p)
	ed._do("Make the cut positive", do_it, undo_it, [cutter])
	ed._say("%s is a positive solid again (%s no longer cut by it)." % [cutter.name, p.name])


func begin_extrude() -> void:
	if not _need(1, "Extrude"):
		return
	_begin_op("extrude", 0.2)


func begin_offset() -> void:
	if not _need(1, "Offset"):
		return
	_begin_op("offset", 0.05)


func begin_fillet_corners() -> void:
	if not _need(1, "Fillet corners"):
		return
	for i in sel:
		if str(curves[i]["kind"]) == "line":
			_begin_op("fillet", 0.05)
			return
	ed._say("Fillet corners: select a line, rectangle or polygon (edges with corners).")


func begin_revolve() -> void:
	if not _need(1, "Revolve"):
		return
	_begin_op("revolve", 360.0)


func begin_pipe() -> void:
	if not _need(1, "Pipe"):
		return
	_begin_op("pipe", pipe_r)


func _begin_op(kind: String, value: float) -> void:
	stop()
	var x := cx(curves[sel[0]], owner_xfs())
	var c := baked(curves[sel[0]], x)
	var centre := Vector3.ZERO
	var s := sample(c)
	for q in s:
		centre += q
	centre /= maxf(1, s.size())
	op = {"kind": kind, "value": value, "start": value, "before": _state(), "centre": centre, "x": xf_arr(x),
		"n": (c.get("n", Vector3.UP) as Vector3).normalized(), "m0": ed._mouse, "orig": curves.duplicate(true)}
	typed = ""
	_op_update()
	_op_hint()


func _op_hint() -> void:
	if str(op.get("kind", "")) in ["move", "turn", "scale"]:
		var ax: int = op.get("axis", -1)
		var what: String = {"move": "Move edges: %.3f m", "turn": "Turn edges: %.1f°", "scale": "Scale edges: x%.3f"}[op["kind"]] % op["value"]
		ed.view.hint = what + ("  along " + "XYZ"[ax] if ax >= 0 and op["kind"] != "turn" else ("  about " + "XYZ"[ax] if ax >= 0 else "")) \
			+ "   (X / Y / Z: an axis · type a number · Ctrl: no snapping · click or Enter: done · Esc: cancel)" + (("   typed: " + typed) if typed != "" else "")
		ed.view.queue_redraw()
		return
	if str(op.get("kind", "")) == "extrude":
		var t = op.get("target")
		var cut := ""
		if op.get("neg", false):
			cut = "   NEGATIVE: cuts %s (N: positive)" % (t.name if t and is_instance_valid(t) else "nothing here - it's in no solid")
		else:
			cut = "   positive (N: negative - cut it from the solid it's in)"
		ed.view.hint = "Extrude: %.3f m%s   (mouse / type a number · click or Enter: done · Esc: cancel)%s" % [op["value"], cut, ("   typed: " + typed) if typed != "" else ""]
		ed.view.queue_redraw()
		return
	var names := {"face_extrude": "Extrude face: %.3f m (minus: pushed in)", "extrude": "Extrude: %.3f m", "offset": "Offset: %.3f m", "fillet": "Fillet corners: radius %.3f m", "revolve": "Revolve: %.0f°", "pipe": "Pipe: radius %.3f m"}
	ed.view.hint = (names[op["kind"]] % op["value"]) + "   (mouse / type a number · click or Enter: done · Esc: cancel)" + (("   typed: " + typed) if typed != "" else "")
	ed.view.queue_redraw()


func _op_motion(at: Vector2) -> void:
	if typed != "":
		return
	if str(op.get("kind", "")) in ["move", "turn", "scale"]:
		_xf_motion(at)
		return
	var kind: String = op["kind"]
	var mx := _mx()
	var c: Vector3 = mx * (op["centre"] as Vector3)
	var a: Vector2 = ed.view.project(c)
	var m0: Vector2 = op["m0"]
	match kind:
		"extrude", "face_extrude":
			# (along the curve's normal: how far the mouse went along the normal's line on screen)
			var hit: Vector3 = ed.view.on_line(at, c, (mx.basis * (op["n"] as Vector3)).normalized())
			op["value"] = snappedf((hit - c).dot((mx.basis * (op["n"] as Vector3)).normalized()), grid_step if snap_grid and not Input.is_key_pressed(KEY_CTRL) else 0.0)
		"revolve":
			# (from a whole turn: the mouse to the left takes degrees off - a degree a pixel, by 15°; Ctrl: by 1°)
			op["value"] = clampf(snappedf(360.0 + (at.x - m0.x), 1.0 if Input.is_key_pressed(KEY_CTRL) else 15.0), 1.0, 360.0)
		_:
			var d0 := a.distance_to(m0)
			var d1 := a.distance_to(at)
			var px_m: float = maxf(ed.view.project(c + ed.view.cam.global_basis.x * 1.0).distance_to(a), 1.0)
			var v: float = op["start"] + (d1 - d0) / px_m
			if kind == "pipe" or kind == "fillet":
				v = maxf(v, 0.001)
			op["value"] = snappedf(v, 0.005 if not Input.is_key_pressed(KEY_CTRL) else 0.0)
	_op_update()
	_op_hint()


## The operation's preview: curves changed in place; solids shown as a preview part.
func _op_update() -> void:
	var kind: String = op["kind"]
	var v: float = op["value"]
	curves = op["orig"].duplicate(true)
	if kind in ["move", "turn", "scale"]:
		_xf_apply()
		refresh_solids()
		layer.queue_redraw()
		return
	match kind:
		"face_extrude":
			_face_extrude_preview(v)
			layer.queue_redraw()
			return
		"offset":
			var made := []
			var nid := _nid()
			var own := owner_xfs()
			for i in sel:
				var oc := offset(baked(curves[i], cx(curves[i], own)), v)
				oc["id"] = nid
				nid += 1
				curves.append(oc)
				made.append(curves.size() - 1)
			op["made"] = made
		"fillet":
			for i in sel:
				var c: Dictionary = curves[i]
				if str(c["kind"]) == "line":
					var r := PackedFloat32Array()
					r.resize((c["ctrl"] as PackedVector3Array).size())
					r.fill(v)
					c["radii"] = r
		_:
			if kind == "extrude":
				_neg_target(v)
			_show_preview(_solid(kind, v))
	if kind in ["fillet", "offset"]:
		refresh_solids()
	layer.queue_redraw()


func confirm_op() -> void:
	if op.is_empty():
		return
	var neg := bool(op.get("neg", false))   # (an extrusion made negative: it cuts this solid)
	var target = op.get("target") if neg else null
	var kind: String = op["kind"]
	var v: float = op["value"]
	var before: Array = op["before"]
	if kind == "face_extrude":
		set_meta("face_op", op)   # (what it pulls out, for the apply - op is cleared first)
	_clear_preview()
	op = {}
	ed.view.hint = ""
	ed.view.queue_redraw()
	match kind:
		"move", "turn", "scale":
			_changed_async({"move": "Move edges", "turn": "Turn edges", "scale": "Scale edges"}[kind], before)
		"offset":
			_set_nid(_nid() + sel.size())
			_changed("Offset edge", before)
		"fillet":
			_changed("Fillet corners", before)
		"face_extrude":
			_face_extrude_apply(v, before)
			remove_meta("face_op")
		_:
			curves = before[0].duplicate(true)
			if kind == "pipe":
				pipe_r = v
			var made := make_part(kind, v)
			if made and neg and target and is_instance_valid(target):
				cut_from(made, target)


func cancel_op() -> void:
	if op.is_empty():
		return
	curves = op["before"][0].duplicate(true)
	sel = op["before"][1].duplicate()
	refresh_solids()
	_clear_preview()
	op = {}
	typed = ""
	ed.view.hint = ""
	ed.view.queue_redraw()
	layer.queue_redraw()


func _show_preview(m: ArrayMesh) -> void:
	if _preview == null or not is_instance_valid(_preview):
		_preview = MeshInstance3D.new()
		_preview.name = "CurvePreview"
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.72, 0.38, 0.55)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_preview.material_override = mat
		ed.view.world.add_child(_preview)
	# (a negative solid - it cuts: red)
	(_preview.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.25, 0.2, 0.55) if op.get("neg", false) else Color(1.0, 0.72, 0.38, 0.55)
	_preview.global_transform = _mx() * xf_of(op.get("x", []))
	_preview.mesh = m
	ed.view.request()


func _clear_preview() -> void:
	if _preview and is_instance_valid(_preview):
		_preview.queue_free()
	_preview = null
	ed.view.request()
