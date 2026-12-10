@abstract
extends "res://scripts/editor/mesh/curve/ct_bake.gd"
## CurveTools 5/11 - picking and dragging: curves, points (one or many) and the tools on them, patches of a baked solid.
## CurveTools is one class in a chain of files, each extending the one before (scripts/editor/mesh/curve/):
## ct_base < ct_solids < ct_ecurve < ct_bake < ct_pick < ct_input < ct_ops < ct_mesh_ops < ct_view < ct_panel
## < curve_tools.gd - the class the editor makes and calls. A function may call any in its own file or below;
## one defined higher up but called lower down is declared @abstract at the end of ct_base.

# --- picking and dragging ----------------------------------------------------------------------

## The curve whose line passes nearest `at` (-1: none within PICK_PX; a run behind the solid isn't picked).
func pick(at: Vector2) -> int:
	return int(pick_at(at).get("i", -1))


## pick()'s curve and where on it: {i, p - the point (the curve's own space)} ({}: none). `only`: just
## these curve ids ({id: true}; empty - any).
func pick_at(at: Vector2, only := {}) -> Dictionary:
	var best := PICK_PX
	var got := {}
	var own := owner_xfs()
	var mx := _mx()
	_begin_occ(false)
	var gone := _solid_curve_ids()
	gone.merge(_locked_ids())   # (a solid that can't be picked: its edges neither)
	for i in curves.size():
		if curves[i].get("hidden", false) or gone.has(int(curves[i].get("id", -1))):
			continue
		if not only.is_empty() and not only.has(int(curves[i].get("id", -1))):
			continue
		var x := cx(curves[i], own)
		if not _near_on_screen(curves[i], mx * x, at, best):
			continue   # (nowhere near the mouse: not sampled, nor its points put on screen)
		var s := sample(curves[i])
		if curves[i].get("closed", false) and s.size() > 1:
			s.append(s[0])
		for k in s.size() - 1:
			var a := _screen(x * s[k])
			var b := _screen(x * s[k + 1])
			var q := Geometry2D.get_closest_point_to_segment(at, a, b)
			var d := q.distance_to(at)
			if d < best:
				var ab := b - a
				var t := clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0) if ab.length_squared() > 1e-9 else 0.0
				var p := s[k].lerp(s[k + 1], t)
				if _hidden(mx * (x * p)):
					continue
				best = d
				got = {"i": i, "p": p}
	_end_occ()
	return got


## Whether curve `c` (placed by `wx`, its space -> the view's world) may come within `px` of `at` on
## screen: the box round its points (and handles; a circle or an arc its radius round them) - its eight
## corners on screen. True when unsure (a corner behind the camera).
func _near_on_screen(c: Dictionary, wx: Transform3D, at: Vector2, px: float) -> bool:
	var k: PackedVector3Array = c["ctrl"]
	if k.is_empty():
		return false
	var b := AABB(k[0], Vector3.ZERO)
	for q in k:
		b = b.expand(q)
	var kind := str(c.get("kind", ""))
	if kind in ["circle", "arc"]:
		b = b.grow(b.size.length() + (k[0].distance_to(k[1]) if k.size() > 1 else 0.0))
	elif kind == "path":
		for key in ["tin", "tout"]:
			var tg: PackedVector3Array = c.get(key, PackedVector3Array())
			for j in mini(tg.size(), k.size()):
				b = b.expand(k[j] + tg[j])
		b = b.grow(b.size.length() * 0.15)
	else:
		b = b.grow(b.size.length() * 0.15)   # (a spline's swing past its points)
	var lo := Vector2(INF, INF)
	var hi := -lo
	for n in 8:
		var w := wx * b.get_endpoint(n)
		if ed.view.behind(w):
			return true
		var sp: Vector2 = ed.view.project(w)
		lo = lo.min(sp)
		hi = hi.max(sp)
	return at.x >= lo.x - px and at.x <= hi.x + px and at.y >= lo.y - px and at.y <= hi.y + px


## Double-click on a curve: a point put into it there (a circle, an arc or a bezier becomes a path of
## points first - the same shape). False: not one to add to.
func insert_point(at: Vector2) -> bool:
	var hit := pick_at(at)
	if hit.is_empty():
		return false
	var i := int(hit["i"])
	var c: Dictionary = curves[i]
	var p: Vector3 = hit["p"]
	var before := _state()
	var e := as_points(c)
	if e.is_empty():
		return false
	if str(c["kind"]) in ["circle"]:
		var k0: PackedVector3Array = c["ctrl"]
		var n := (c.get("n", Vector3.UP) as Vector3).normalized()
		var off := p - k0[0]
		off -= n * off.dot(n)
		if off.length() > 1e-9:
			p = k0[0] + off.normalized() * k0[0].distance_to(k0[1])   # (exactly on the circle)
	var k: PackedVector3Array = e["ctrl"]
	var closed: bool = e.get("closed", false)
	var spans := k.size() if closed else k.size() - 1
	var at_j := -1
	var cost := INF
	for j in spans:
		var a := k[j]
		var b := k[(j + 1) % k.size()]
		var dc := a.distance_to(p) + p.distance_to(b) - a.distance_to(b)   # (the detour: least where it lies between them)
		if dc < cost:
			cost = dc
			at_j = j
	if at_j < 0:
		return false
	for q in k:
		if q.distance_to(p) < 1e-4:
			return false   # (a point's already there)
	k.insert(at_j + 1, p)
	e["ctrl"] = k
	if str(e["kind"]) == "line":
		# (a new vertex smooth: the edge a path through it - its old points kept corners, as the line had them)
		e["kind"] = "path"
		var sh0 := PackedByteArray()
		sh0.resize(k.size() - 1)
		sh0.fill(1)
		e["sharp"] = sh0
	if e.has("radii"):
		var r: PackedFloat32Array = e["radii"]
		if r.size() >= at_j + 1:
			r.insert(at_j + 1, 0.0)
		e["radii"] = r
	if str(e["kind"]) == "path":
		var sh: PackedByteArray = e.get("sharp", PackedByteArray())
		sh.resize(k.size() - 1)
		sh.insert(at_j + 1, 0)
		e["sharp"] = sh
	for key_ in ["tin", "tout"]:
		if e.has(key_):
			var tv: PackedVector3Array = e[key_]
			tv.resize(k.size() - 1)
			tv.insert(at_j + 1, Vector3.ZERO)
			e[key_] = tv
	curves[i] = e
	if not i in sel:
		sel = [i]
	_changed("Insert edge vertex", before)
	return true


## Double-click on a point: it's taken out - the curve runs on between its neighbours (an arc's middle
## point: a straight line between its ends). Not when that leaves too few (2 for an open curve, 3 for a
## closed one), nor a baked solid's edge end (a corner other edges share). One undo step.
func dissolve_point(ci: int, j: int) -> bool:
	if ci < 0 or ci >= curves.size():
		return false
	var c: Dictionary = curves[ci]
	var k: PackedVector3Array = c["ctrl"]
	var closed := bool(c.get("closed", false))
	var kind := str(c["kind"])
	var e := c.duplicate(true)
	if kind == "arc":
		if j != 1 or k.size() < 3:
			return false
		e["kind"] = "line"
		e["ctrl"] = PackedVector3Array([k[0], k[2]])
	elif kind in ["line", "spline", "path"]:
		if k.size() <= (3 if closed else 2) or j < 0 or j >= k.size():
			return false
		if not closed and (j == 0 or j == k.size() - 1) and _any_baked([ci]):
			return false
		var nk := k.duplicate()
		nk.remove_at(j)
		e["ctrl"] = nk
		for key_ in ["sharp", "radii", "tin", "tout"]:
			if e.has(key_):
				var a = e[key_]
				if j < a.size():
					a.remove_at(j)
				e[key_] = a
	else:
		return false
	var before := _state()
	curves[ci] = e
	_changed("Dissolve edge vertex", before)
	return true


## The menu's items for a picked curve's point under `at` - Smooth point / Sharp point ([]: none there).
func point_items(at: Vector2) -> Array:
	var h := pick_handle(at) if at.x > -1e5 else []
	if h.is_empty() and at.x > -1e5:
		h = _any_handle(at)
	if h.is_empty():
		return []
	var c: Dictionary = curves[int(h[0])]
	var j := int(h[1])
	var n := (c["ctrl"] as PackedVector3Array).size()
	# (an edge's end too: a corner where edges meet - smoothed through to the edge carrying on, _corner_smooth)
	var can := str(c["kind"]) in ["line", "spline", "path", "arc"] and (bool(c.get("closed", false)) or (j > 0 and j < n - 1) or str(c["kind"]) != "arc")
	var mode := point_mode(c, j)
	return [
		["m_cv_pt_smooth", "Smooth vertex", "", "The edge runs through this vertex in a smooth bend (curved either side of it).", set_point_sharp.bind(int(h[0]), j, false), can and mode != 0],
		["m_cv_pt_sharp", "Sharp vertex", "", "A corner at this vertex: the edge runs straight to it and straight on from it.", set_point_sharp.bind(int(h[0]), j, true), can and mode != 1],
	]


# --- points picked: one, or many (Shift+click a point); the tools that work on them ----------------

## The picked points, [[curve index, point index]...] (meta "points" keeps them by curve id - they
## survive curves added or taken out before them).
func picked_points() -> Array:
	var out := []
	for e in get_meta("points", []):
		var ci := _curve_index(int(e[0]))
		if ci >= 0 and int(e[1]) < (curves[ci]["ctrl"] as PackedVector3Array).size():
			out.append([ci, int(e[1])])
	return out


func _set_points(pts: Array) -> void:
	var keep := []
	for e in pts:
		if int(e[0]) >= 0 and int(e[0]) < curves.size():
			keep.append([int(curves[int(e[0])].get("id", -1)), int(e[1])])
	set_meta("points", keep)
	if layer:
		layer.queue_redraw()
	_refresh_panel()


func point_picked(ci: int, j: int) -> bool:
	for e in picked_points():
		if int(e[0]) == ci and int(e[1]) == j:
			return true
	return false


## Point `j` of curve `ci` picked (`add`: added to the picked ones - again: left out).
func pick_point(ci: int, j: int, add := false) -> void:
	var pts := picked_points() if add else []
	var at := -1
	for i in pts.size():
		if int(pts[i][0]) == ci and int(pts[i][1]) == j:
			at = i
	if at >= 0:
		pts.remove_at(at)
	else:
		pts.append([ci, j])
		if not ci in sel:
			sel.append(ci)
	set_meta("last_handle", [ci, j])
	_set_points(pts)


## The picked points by curve: {curve index: [point indices, in order]}.
func _points_by_curve() -> Dictionary:
	var by := {}
	for e in picked_points():
		if not by.has(int(e[0])):
			by[int(e[0])] = []
		if not int(e[1]) in by[int(e[0])]:
			by[int(e[0])].append(int(e[1]))
	for ci in by:
		(by[ci] as Array).sort()
	return by


## The baked solid (part) whose edges curve id `id` is one of (null - none).
func _edges_part_of(id: int) -> MeshInstance3D:
	if ed == null or ed.model == null:
		return null
	for p: MeshInstance3D in ed.parts():
		var spec: Dictionary = p.get_meta("curve_solid", {})
		if str(spec.get("kind", "")) == "edges" and id in (spec.get("ids", []) as Array).map(func(x): return int(x)):
			return p
	return null


## A baked solid made its own again from how it is now: its mesh as settled, its curves now its start
## (no bake under it) - so its edges can be split or joined, and later edits bend from here.
func _rebase_part(p: MeshInstance3D) -> Dictionary:
	var spec: Dictionary = (p.get_meta("curve_solid", {}) as Dictionary).duplicate(true)
	spec.erase("orig")
	var cz := {}
	for id in spec.get("ids", []):
		var cv := curve_by_id(int(id))
		if not cv.is_empty():
			cz[str(int(id))] = to_json([cv])[0]
	spec["c0"] = cz
	return spec


func _set_edges_spec(p: MeshInstance3D, spec: Dictionary) -> void:
	_edge_bases().erase(int(spec.get("net", 0)))
	p.set_meta("curve_solid", spec)
	p.remove_meta("curve_solid_key")


## The baked solids holding curves `ids` rebased (their curves' points changed in number - an inserted
## or taken out point: places along them carry over point by point from here).
func _rebase_holding(ids: Array) -> void:
	var done := {}
	for id in ids:
		var p := _edges_part_of(int(id))
		if p != null and not done.has(p):
			done[p] = true
			_set_edges_spec(p, _rebase_part(p))


## Separate: each curve's picked points made a curve of their own - a run of picked points one curve,
## the rest of it the curves either side (a single picked point: the curve split there). The pieces
## meet where they were cut, so nothing moves; a baked solid's edge split the same way, its mesh as it
## is - each piece still shapes it.
func separate_points() -> bool:
	var by := _points_by_curve()
	if by.is_empty():
		ed._say("Separate: pick vertices of an edge first (click a vertex; Shift+click more).")
		return false
	var before := _state()
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var made := []
	var cis := by.keys()
	cis.sort()
	cis.reverse()   # (from the last: the indices before stay as they are)
	var any := false
	for ci in cis:
		var c0: Dictionary = curves[ci]
		if not str(c0["kind"]) in ["line", "spline", "path"]:
			continue   # (a circle's, an arc's points are its centre, ends... - not points along it)
		var c := as_points(c0)
		if c.is_empty():
			continue
		var k: PackedVector3Array = c["ctrl"]
		var n := k.size()
		var closed := bool(c.get("closed", false))
		var picked: Array = by[ci]
		# the cuts: where each run of picked points starts and ends
		var cuts := []
		for j in picked:
			var prev: int = (j - 1 + n) % n if closed else j - 1
			var nxt: int = (j + 1) % n if closed else j + 1
			if not prev in picked or picked.size() == 1:
				cuts.append(j)
			if not nxt in picked:
				cuts.append(j)
		var cs := {}
		for j in cuts:
			if closed or (j > 0 and j < n - 1):
				cs[j] = true
		cuts = cs.keys()
		cuts.sort()
		if cuts.is_empty() or (closed and cuts.size() < 1):
			continue
		# the pieces: from cut to cut (an open curve: from its start and to its end too)
		var ranges := []
		if closed:
			if cuts.size() == 1:
				ranges.append([cuts[0], cuts[0] + n])
			else:
				for m in cuts.size():
					var a: int = cuts[m]
					var b: int = cuts[(m + 1) % cuts.size()]
					ranges.append([a, b if b > a else b + n])
		else:
			var marks := [0] + cuts + [n - 1]
			for m in marks.size() - 1:
				if int(marks[m + 1]) > int(marks[m]):
					ranges.append([marks[m], marks[m + 1]])
		if ranges.size() < 2 and not closed:
			continue
		var sharp: PackedByteArray = c.get("sharp", PackedByteArray())
		var line := str(c["kind"]) == "line"
		var fr: PackedFloat32Array = EN.params(k, c)
		var pieces := []
		var new_curves := []
		for r in ranges:
			var pk := PackedVector3Array()
			var sh := PackedByteArray()
			var ti := PackedVector3Array()
			var to := PackedVector3Array()
			var tin0: PackedVector3Array = c.get("tin", PackedVector3Array())
			var tout0: PackedVector3Array = c.get("tout", PackedVector3Array())
			for j in range(int(r[0]), int(r[1]) + 1):
				pk.append(k[j % n])
				sh.append(1 if line else (sharp[j % n] if j % n < sharp.size() else (1 if str(c["kind"]) == "line" else 0)))
				ti.append(tin0[j % n] if j % n < tin0.size() else Vector3.ZERO)
				to.append(tout0[j % n] if j % n < tout0.size() else Vector3.ZERO)
			var pc := {"kind": "line" if line else "path", "ctrl": pk, "closed": false}
			if not tin0.is_empty():
				pc["tin"] = ti
				pc["tout"] = to
			for key_ in ["n", "owner", "hidden", "name"]:
				if c0.has(key_) and key_ != "name":
					pc[key_] = c0[key_]
			if not line:
				pc["sharp"] = sh
			new_curves.append(pc)
			var fa: float = fr[int(r[0]) % n]
			var fb: float = fr[int(r[1]) % n]
			if not closed and int(r[1]) == n - 1:
				fb = 1.0
			if int(r[0]) == 0 and not closed:
				fa = 0.0
			pieces.append([fa, fb])
		# the first piece keeps the curve's id (and name), the rest get new ones
		var id0 := int(c0.get("id", -1))
		var pdesc := []
		for m in new_curves.size():
			var pc: Dictionary = new_curves[m]
			if m == 0:
				pc["id"] = id0
				if c0.has("name"):
					pc["name"] = c0["name"]
				curves[ci] = pc
			else:
				_fresh(pc)
				curves.append(pc)
				made.append(curves.size() - 1)
			pdesc.append([int(pc["id"]), pieces[m][0], pieces[m][1]])
		# its baked solid: the edge split the same way, the mesh as it is
		var bp := _edges_part_of(id0)
		if bp != null:
			var spec := _rebase_part(bp)
			var chs: Array = spec["chains"]
			for cj in chs.size():
				if int(chs[cj]["id"]) == id0:
					EN.split_chain(spec, cj, pdesc)
					break
			var cz := {}
			for id in spec["ids"]:
				var cv := curve_by_id(int(id))
				if not cv.is_empty():
					cz[str(int(id))] = to_json([cv])[0]
			spec["c0"] = cz
			_set_edges_spec(bp, spec)
		any = true
	if not any:
		ed._say("Separate: pick vertices inside an edge (not only its ends).")
		return false
	sel = made.duplicate()
	set_meta("points", [])
	_changed("Separate vertices", before)
	ed._say("Separated: %d new edge%s." % [made.size(), "" if made.size() == 1 else "s"])
	return true


## Merge: two picked curve ends (one on each of two curves) - the two curves made one, running on
## through where they met (a corner there: neither changes shape); both ends of one curve - closed.
## Other points picked: moved together to their middle (welded). A baked solid's two edges joined the
## same way - its mesh as it is.
func merge_points() -> bool:
	var pts := picked_points()
	if pts.size() < 2:
		ed._say("Merge: pick two vertices (Shift+click the second).")
		return false
	var before := _state()
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var own := owner_xfs()
	var end_of := func(e: Array) -> int:   # 0: start, 1: end, -1: inside (or a closed curve)
		var c: Dictionary = curves[int(e[0])]
		if bool(c.get("closed", false)) or not str(c["kind"]) in ["line", "spline", "path", "arc", "bezier"]:
			return -1
		var n := (as_points(c)["ctrl"] as PackedVector3Array).size() if str(c["kind"]) in ["arc", "bezier"] else (c["ctrl"] as PackedVector3Array).size()
		var j := int(e[1])
		if str(c["kind"]) == "arc":
			return 0 if j == 0 else (1 if j == 1 else -1)
		if str(c["kind"]) == "bezier":
			return 0 if j == 0 else (1 if j == 3 else -1)
		return 0 if j == 0 else (1 if j == n - 1 else -1)
	if pts.size() == 2 and int(end_of.call(pts[0])) >= 0 and int(end_of.call(pts[1])) >= 0:
		var ca := int(pts[0][0])
		var cb := int(pts[1][0])
		var ea := int(end_of.call(pts[0]))
		var eb := int(end_of.call(pts[1]))
		if ca == cb:
			if ea == eb:
				return false
			_close_ends(ca)
			set_meta("points", [])
			_changed("Close edge", before)
			return true
		if not _join_ends(ca, ea, cb, eb):
			return false
		sel = [ca if ca < cb else ca - 1]
		set_meta("points", [])
		_changed("Merge edges", before)
		ed._say("Merged: one edge.")
		return true
	# any other points: welded at their middle
	var mid := Vector3.ZERO
	for e in pts:
		mid += cx(curves[int(e[0])], own) * (curves[int(e[0])]["ctrl"][int(e[1])] as Vector3)
	mid /= pts.size()
	for e in pts:
		var x := cx(curves[int(e[0])], own)
		var k: PackedVector3Array = curves[int(e[0])]["ctrl"]
		var was := k[int(e[1])]
		k[int(e[1])] = x.affine_inverse() * mid
		curves[int(e[0])]["ctrl"] = k
		_move_corner(int(e[0]), was, k[int(e[1])])
	_changed("Merge vertices", before)
	return true


## Curve `ca`'s two ends made one point (their middle): closed - a baked solid's edge closed with it.
func _close_ends(ca: int) -> void:
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var c := as_points(curves[ca])
	var k: PackedVector3Array = c["ctrl"]
	var mid := (k[0] + k[k.size() - 1]) * 0.5
	k.remove_at(k.size() - 1)
	k[0] = mid
	c["ctrl"] = k
	c["closed"] = true
	if c.has("sharp"):
		var sh: PackedByteArray = c["sharp"]
		sh.resize(k.size())
		sh[0] = 1
		c["sharp"] = sh
	curves[ca] = c
	var bp := _edges_part_of(int(c.get("id", -1)))
	if bp != null:
		var spec := _rebase_part(bp)
		for cj in (spec["chains"] as Array).size():
			if int(spec["chains"][cj]["id"]) == int(c["id"]):
				EN.merge_chains(spec, cj, cj, false, false, 1.0, 0.0, int(c["id"]))
		spec["c0"][str(int(c["id"]))] = to_json([c])[0]
		_set_edges_spec(bp, spec)


## Curves `ca` and `cb` made one where end `ea` of the one meets end `eb` of the other (0 its start, 1
## its end): their points in a row, a corner where they met (neither changes shape) - `cb` taken out; a
## baked solid's two edges joined the same way. False - not done (they shape different solids).
func _join_ends(ca: int, ea: int, cb: int, eb: int) -> bool:
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var own := owner_xfs()
	# two curves: A run so it ends at its picked end, B so it starts at its
	var A := as_points(curves[ca])
	var B := as_points(curves[cb])
	var xa := cx(curves[ca], own)
	var xb := cx(curves[cb], own)
	var ka: PackedVector3Array = (A["ctrl"] as PackedVector3Array).duplicate()
	var kb := PackedVector3Array()
	for q in (B["ctrl"] as PackedVector3Array):
		kb.append(xa.affine_inverse() * (xb * q))   # (in A's space)
	var sa: PackedByteArray = A.get("sharp", PackedByteArray())
	var sb: PackedByteArray = B.get("sharp", PackedByteArray())
	var line_a := str(A["kind"]) == "line"
	var line_b := str(B["kind"]) == "line"
	sa = _sharp_of(A, ka.size())
	sb = _sharp_of(B, kb.size())
	var ra := ea == 0
	var rb := eb == 1
	if ra:
		ka.reverse()
		sa.reverse()
	if rb:
		kb.reverse()
		sb.reverse()
	var meet := (ka[ka.size() - 1] + kb[0]) * 0.5
	ka[ka.size() - 1] = meet
	var k := ka.duplicate()
	var sh := sa.duplicate()
	sh[sh.size() - 1] = 1   # (a corner where they met: each keeps its shape)
	for m in range(1, kb.size()):
		k.append(kb[m])
		sh.append(sb[m])
	var la := 0.0
	var lb := 0.0
	var pa := sample(A)
	for m in range(1, pa.size()):
		la += pa[m - 1].distance_to(pa[m])
	var pb := sample(B)
	for m in range(1, pb.size()):
		lb += pb[m - 1].distance_to(pb[m])
	var M := {"kind": "line" if line_a and line_b else "path", "ctrl": k, "closed": false, "id": int(curves[ca].get("id", -1))}
	if not (line_a and line_b):
		M["sharp"] = sh
	for key_ in ["owner", "hidden", "name", "n"]:
		if curves[ca].has(key_):
			M[key_] = curves[ca][key_]
	var ida := int(curves[ca].get("id", -1))
	var idb := int(curves[cb].get("id", -1))
	var pa_ := _edges_part_of(ida)
	var pb_ := _edges_part_of(idb)
	if (pa_ != null or pb_ != null) and pa_ != pb_:
		ed._say("Merge: those two edges shape different ECurve objects.")
		return false
	curves[ca] = M
	curves.remove_at(cb)
	if pa_ != null:
		var spec := _rebase_part(pa_)
		var ia := -1
		var ib := -1
		for cj in (spec["chains"] as Array).size():
			if int(spec["chains"][cj]["id"]) == ida:
				ia = cj
			if int(spec["chains"][cj]["id"]) == idb:
				ib = cj
		if ia >= 0 and ib >= 0:
			EN.merge_chains(spec, ia, ib, ra, rb, la, lb, ida)
			spec["chains"] = (spec["chains"] as Array).duplicate()   # (a new list: what was worked out for the old one - its faces - not taken for it)
			_faces_memo.clear()   # (the old list changed in place: no faces found by it)
			spec["c0"].erase(str(idb))
			spec["c0"][str(ida)] = to_json([M])[0]
			_set_edges_spec(pa_, spec)
	return true


## Ready-made solids of curves - the whole of each shape as edges (prim_guides): [kind, icon, name, what it is].
const CURVE_PRIMS := [
	["box", "m_box", "Box", "A 1 m cube on the ground: its 12 edges curves."],
	["cylinder", "m_cylinder", "Cylinder", "1 m across, 1 m high: its two rims and four lines down its side curves."],
	["prism", "m_cv_polygon", "Prism", "A hexagon 1 m across, 1 m high: every edge of it curves."],
	["cone", "m_cone", "Cone", "1 m across, 1 m high: its rim and four lines to its tip curves."],
	["sphere", "m_sphere", "Sphere", "1 m across: its equator and four meridians curves."],
	["torus", "m_torus", "Torus", "1 m across, its tube 0.3 m: four rings round it and four circles of its tube curves."],
]


## A ready-made solid of curves (CURVE_PRIMS' `kind`) at the model's middle, on the ground: made from one
## curve (extruded, turned), then baked - every edge of it a curve, lines drawn over its round walls - one
## undo step. The new part (null - none).
func add_curve_primitive(kind: String, at := Vector3.INF) -> MeshInstance3D:
	var c := {}
	var op := "extrude"
	var v := 1.0
	match kind:
		"box":
			c = {"kind": "line", "ctrl": PackedVector3Array([Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5)]), "closed": true, "n": Vector3.UP}
		"cylinder":
			c = {"kind": "circle", "ctrl": PackedVector3Array([Vector3.ZERO, Vector3(0.5, 0, 0)]), "closed": true, "n": Vector3.UP}
		"prism":
			var k := PackedVector3Array()
			for j in 6:
				k.append(Vector3(0.5, 0, 0).rotated(Vector3.UP, TAU * j / 6.0))
			c = {"kind": "line", "ctrl": k, "closed": true, "n": Vector3.UP}
		"cone":
			c = {"kind": "line", "ctrl": PackedVector3Array([Vector3.ZERO, Vector3(0.5, 0, 0), Vector3(0, 1, 0)]), "closed": false, "n": Vector3.BACK}
			op = "revolve"
			v = 360.0
		"sphere":
			c = {"kind": "arc", "ctrl": PackedVector3Array([Vector3.ZERO, Vector3(0.5, 0.5, 0), Vector3(0, 1, 0)]), "closed": false, "n": Vector3.BACK}
			op = "revolve"
			v = 360.0
		"torus":
			c = {"kind": "circle", "ctrl": PackedVector3Array([Vector3(0.35, 0.15, 0), Vector3(0.5, 0.15, 0)]), "closed": true, "n": Vector3.BACK}
			op = "revolve"
			v = 360.0
		_:
			return null
	stop()
	c["name"] = "%s edge" % kind.capitalize()
	var n0: int = ed._undo.size()
	add_curve(c)
	var p := make_part(op, v)
	if p:
		var nm: String = ed._unique(kind.capitalize())
		p.name = nm
		# (every edge of it a curve - each face framed, its round walls drawn over - not just the one it was made
		# from: a box's 12 edges, a sphere's meridians and equator...)
		bake_edges(p, prim_guides(kind), true)
		p.name = nm
		_one_step(n0, "Add " + kind)
		_refresh_panel()
		if at != Vector3.INF:
			p.position = at   # (dropped in the view: standing where it was dropped - its edge goes with it)
		ed._fill_parts()
		ed._say("%s added: its edges curves - move them and its faces follow." % kind.capitalize())
	return p


## A loft through the selected edges (in the order picked), made as an ECurve object of edges (as the primitives
## are): lofted, then baked at once - the edges it went through kept as its edges (they're its own curves now;
## move them and its faces follow), its rims and corners edges too - so the knife, a double-click and every edge
## tool work on it. One undo step. The new object (null - none).
func make_loft() -> MeshInstance3D:
	var n0: int = ed._undo.size()
	var p := make_part("loft")
	if p == null:
		return null
	loft_to_edges(p)
	# (soft by default: its sides run on smoothly through where the sections between meet them)
	var spl: Dictionary = p.get_meta("curve_solid", {})
	var corners := {}
	for id in spl.get("ids", []):
		var k: PackedVector3Array = curve_by_id(int(id)).get("ctrl", PackedVector3Array())
		if k.size() >= 2:
			for q in [k[0], k[k.size() - 1]]:
				corners[str((q * 1000.0).round())] = q
	for key in corners:
		smooth_through(corners[key])
	_one_step(n0, "Loft")
	return p


## A loft (made from its edges, as a recipe) made an ECurve object of edges: the edges it goes through kept as its
## edges (its own from now on) and its rims - an open loft's sides, read off its mesh's border; a closed one's four
## lines from ring to ring - those only: a smooth sheet's folds between its strips aren't edges (traced, a twisted
## loft's folds became dozens of slivers). One undo step. False: not a loft.
func loft_to_edges(p: MeshInstance3D) -> bool:
	var spec: Dictionary = p.get_meta("curve_solid", {}) if is_instance_valid(p) else {}
	if str(spec.get("kind", "")) != "loft":
		return false
	var own := owner_xfs()
	var inv := p.global_transform.affine_inverse()
	var secs := []   # (each section's points, in the loft's space, in its order)
	var closed := false
	for id in spec_ids(spec):
		var c := curve_by_id(int(id))
		if c.is_empty():
			continue
		closed = bool(c.get("closed", false))
		var x := inv * _mx() * cx(c, own)
		var pts := PackedVector3Array()
		for q in sample(c):
			pts.append(x * q)
		if pts.size() >= 2:
			secs.append(pts)
	if secs.size() < 2:
		return false
	var guides := []
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	# (made on the loft made fine - its border read off that one, the one the new mesh is laid on: the whole
	# border on its edges, none of it left between them)
	var fine := _fine_loft(secs, closed)
	if not closed:
		# (its border, chained round, cut at every section's ends: the end sections and the sides between each two
		# sections - each its own edge; the sections between drawn across from side to side, their ends the very
		# points the sides are cut at - every vertex a corner where edges meet)
		var loop := _border_loop(fine if fine != null else p.mesh)
		var cut_of := []   # [section, its start's index on the loop, its end's]
		for si in secs.size():
			var sec: PackedVector3Array = secs[si]
			var ij := []
			for e: Vector3 in [sec[0], sec[sec.size() - 1]]:
				var bi := -1
				var bd := INF
				for i in loop.size():
					var d := loop[i].distance_to(e)
					if d < bd:
						bd = d
						bi = i
				ij.append(bi)
			cut_of.append(ij)
		var cuts := []
		for ij in cut_of:
			for i in ij:
				if i >= 0 and not i in cuts:
					cuts.append(i)
		cuts.sort()
		if loop.size() >= 4 and cuts.size() == secs.size() * 2:
			var pieces := []
			for k in cuts.size():
				var piece := PackedVector3Array()
				var i: int = cuts[k]
				while true:
					piece.append(loop[i])
					if i == cuts[(k + 1) % cuts.size()]:
						break
					i = (i + 1) % loop.size()
				if piece.size() >= 2:
					pieces.append(piece)
			for pc in pieces:
				guides.append({"pts": pc, "closed": false})
			for si in range(1, secs.size() - 1):
				var sec: PackedVector3Array = (secs[si] as PackedVector3Array).duplicate()
				sec[0] = loop[int(cut_of[si][0])]
				sec[sec.size() - 1] = loop[int(cut_of[si][1])]
				guides.append({"pts": sec, "closed": false})
		else:
			for sec in secs:
				guides.append({"pts": sec, "closed": false})
		# (each edge one curve from corner to corner - no vertices along it: a line, or a bend shaped by its
		# ends' handles; one that bends too much for that keeps the points it needs)
		for g in guides:
			var c2: Dictionary = EN.two_point_curve(g["pts"])
			if not c2.is_empty():
				g["curve"] = c2
	else:
		for s in secs:
			guides.append({"pts": s, "closed": true})
		# (four lines from ring to ring - straight, as the loft runs between them - each from the point a quarter
		# round the first ring to the nearest of the next's)
		var r0: PackedVector3Array = secs[0]
		for q4 in 4:
			var line := PackedVector3Array([r0[(r0.size() * q4) / 4]])
			for k in range(1, secs.size()):
				var rk: PackedVector3Array = secs[k]
				var best := rk[0]
				for q in rk:
					if q.distance_to(line[line.size() - 1]) < best.distance_to(line[line.size() - 1]):
						best = q
				line.append(best)
			guides.append({"pts": line, "closed": false})
	var nm := str(p.name)
	# (baked from the same loft made fine - sections put in between, straight from one to the next as it runs:
	# its strips' folds gone, the surface smooth for the new mesh to lie on)
	if fine != null:
		p.mesh = fine
	if not bake_edges(p, guides, true, true):
		return false
	p.name = nm
	ed._say("%s made of edges: move them and its faces follow - the knife and every edge tool work on it." % nm)
	return true


## The loft through sections `secs` (points, in order) made fine: each resampled to 48 points, lined up as the loft
## lines them up, and 12 sections between each two (straight from one to the next, as the loft runs) - the same
## surface, without the folds of its few strips. Null: can't.
func _fine_loft(secs: Array, closed: bool) -> ArrayMesh:
	var n := 48
	var rows := []
	for s: PackedVector3Array in secs:
		var r := resample(s, closed, n)
		if r.size() != n:
			return null
		if not rows.is_empty():
			var prev: PackedVector3Array = rows[rows.size() - 1]
			if closed:
				var best := INF
				var best_r := r
				for rev in 2:
					var t := r.duplicate()
					if rev == 1:
						t.reverse()
					for k in n:
						var d := 0.0
						for q in range(0, n, 4):
							d += t[(q + k) % n].distance_squared_to(prev[q])
						if d < best:
							best = d
							var o := PackedVector3Array()
							for q in n:
								o.append(t[(q + k) % n])
							best_r = o
				r = best_r
			elif r[0].distance_to(prev[0]) > r[n - 1].distance_to(prev[0]):
				r.reverse()
		rows.append(r)
	var cs := []
	for i in rows.size():
		if i > 0:
			for j in range(1, 13):
				var mid := PackedVector3Array()
				for q in n:
					mid.append((rows[i - 1] as PackedVector3Array)[q].lerp((rows[i] as PackedVector3Array)[q], j / 13.0))
				cs.append({"kind": "line", "ctrl": mid, "closed": closed})
		cs.append({"kind": "line", "ctrl": rows[i], "closed": closed})
	return loft_mesh(cs)


## Mesh `m`'s border (the edges of one triangle only, welded by place), chained round: its points in order ([] -
## none, or not one loop).
static func _border_loop(m: Mesh) -> PackedVector3Array:
	var pos := {}
	var cnt := {}
	for si in m.get_surface_count():
		var a := m.surface_get_arrays(si)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
		for t in range(0, ix.size(), 3):
			for j in 3:
				var pa := vs[ix[t + j]]
				var pb := vs[ix[t + (j + 1) % 3]]
				var ka := Vector3i((pa * 1e4).round())
				var kb := Vector3i((pb * 1e4).round())
				if ka == kb:
					continue
				pos[ka] = pa
				pos[kb] = pb
				var key := [ka, kb] if str(ka) < str(kb) else [kb, ka]
				cnt[key] = int(cnt.get(key, 0)) + 1
	var nb := {}
	for key in cnt:
		if int(cnt[key]) == 1:
			for j in 2:
				var a: Vector3i = key[j]
				if not nb.has(a):
					nb[a] = []
				(nb[a] as Array).append(key[1 - j])
	if nb.is_empty():
		return PackedVector3Array()
	var start: Vector3i = nb.keys()[0]
	var out := PackedVector3Array([pos[start]])
	var prev := start
	var cur: Vector3i = nb[start][0]
	while cur != start and out.size() <= nb.size():
		out.append(pos[cur])
		var nx: Array = nb[cur]
		var nxt: Vector3i = nx[0] if nx[0] != prev else (nx[1] if nx.size() > 1 else prev)
		prev = cur
		cur = nxt
	return out if out.size() == nb.size() else PackedVector3Array()


## The undo steps made since there were `n0` of them, one step (`name`): undone together, last first.
func _one_step(n0: int, name: String) -> void:
	var u: Array = ed._undo
	if u.size() - n0 < 2:
		return
	var es: Array = u.slice(n0)
	u.resize(n0)
	var nodes := []
	for e in es:
		nodes.append_array(e.get("nodes", []))
	var und := func():
		for j in range(es.size() - 1, -1, -1):
			(es[j]["undo"] as Callable).call()
	var red := func():
		for e in es:
			(e["redo"] as Callable).call()
	ed._push(name, und, red, nodes)


## The lines drawn over a ready-made solid's smooth walls (part space) - edges of it besides its sharp ones,
## so the whole of its shape is curves: a cylinder's and a cone's sides, a sphere's meridians and equator, a
## torus's rings and its tube's circles. [{pts, closed}...]
func prim_guides(kind: String) -> Array:
	var out := []
	var ring := func(c: Vector3, r: float, n: int) -> PackedVector3Array:   # (a level circle)
		var q := PackedVector3Array()
		for j in n:
			q.append(c + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * j / n))
		return q
	match kind:
		"cylinder", "cone":
			for a in 4:
				var b := Vector3(0.5, 0, 0).rotated(Vector3.UP, TAU * a / 4.0)
				out.append({"pts": PackedVector3Array([b, Vector3(b.x, 1, b.z) if kind == "cylinder" else Vector3(0, 1, 0)]), "closed": false})
		"sphere":
			out.append({"pts": ring.call(Vector3(0, 0.5, 0), 0.5, 32), "closed": true})
			for a in 4:
				var q := PackedVector3Array()
				for j in 17:
					q.append(Vector3(0, 0.5, 0) + Vector3(0, -0.5, 0).rotated(Vector3.BACK, PI * j / 16.0).rotated(Vector3.UP, TAU * a / 4.0))
				out.append({"pts": q, "closed": false})
		"torus":
			for r in [[0.5, 0.15], [0.2, 0.15], [0.35, 0.3], [0.35, 0.0]]:
				out.append({"pts": ring.call(Vector3(0, r[1], 0), r[0], 32), "closed": true})
			for a in 4:
				var q := PackedVector3Array()
				for j in 16:
					q.append((Vector3(0.35, 0.15, 0) + Vector3(0.15, 0, 0).rotated(Vector3.BACK, TAU * j / 16.0)).rotated(Vector3.UP, TAU * a / 4.0))
				out.append({"pts": q, "closed": true})
	return out


func prim_items() -> Array:
	var out := []
	for d in CURVE_PRIMS:
		out.append([d[1], "Add " + str(d[2]).to_lower(), "", "%s\nAn ECurve object made of edges: drag an edge's vertices and its faces follow." % d[3], add_curve_primitive.bind(str(d[0])), true])
	return out


## Recipe `spec` with its curve ids renamed by `idmap` (old -> new) - an object's edges brought into
## another, made new. A copy.
static func remap_spec(spec: Dictionary, idmap: Dictionary) -> Dictionary:
	var sp := spec.duplicate(true)
	var mp := func(x): return idmap.get(int(x), int(x))
	if sp.has("ids"):
		sp["ids"] = (sp["ids"] as Array).map(mp)
	if sp.has("axis") and int(sp["axis"]) >= 0:
		sp["axis"] = mp.call(sp["axis"])
	if sp.has("chains"):
		for ch in sp["chains"]:
			ch["id"] = mp.call(ch["id"])
	for key_ in ["c0"]:
		if sp.has(key_):
			var nc := {}
			for k in sp[key_]:
				nc[str(mp.call(int(k)))] = sp[key_][k]
			sp[key_] = nc
	if sp.has("orig") and (sp["orig"] as Dictionary).has("c0"):
		var oc := {}
		for k in sp["orig"]["c0"]:
			oc[str(mp.call(int(k)))] = sp["orig"]["c0"][k]
		sp["orig"]["c0"] = oc
	for key_ in ["a", "b"]:
		if sp.get(key_) is Dictionary:
			sp[key_] = remap_spec(sp[key_], idmap)
	if sp.has("res_stack"):
		sp["res_stack"] = []
	return sp


## The merge distance: ends this close count as one point (Merge curves).
func merge_dist() -> float:
	return float(get_meta("merge_dist", 0.001))


func set_merge_dist(v: float) -> void:
	set_meta("merge_dist", maxf(v, 0.0))


## Merge curves: the picked curves (the picked solid's, when it's picked whole) joined wherever their ends
## meet - a point they share, or ends within the merge distance: the two that run on straightest through
## each such point made one curve (a corner there - neither changes shape), again till none meet; a
## curve whose own two ends meet is closed. Baked solids' edges are joined the same way, their meshes as
## they are. One undo step. How many joins were made.
func merge_curves_selected() -> int:
	var ids := []
	for i in sel:
		ids.append(int(curves[i].get("id", -1)))
	if ids.size() < 2 and picked_solid() != null:
		ids = ((picked_solid().get_meta("curve_solid") as Dictionary).get("ids", []) as Array).map(func(x): return int(x))
	if ids.size() < 2:
		ed._say("Merge edges: pick two edges or more (or a whole ECurve object).")
		return 0
	var before := _state()
	var md := maxf(merge_dist(), 1e-6)
	var own := owner_xfs()
	var joins := 0
	for guard in 500:
		# every open curve's two ends (world), and the way it runs into each
		var ends := []   # [curve index, end (0 start / 1 end), position, the way out of the curve there]
		for id in ids:
			var ci := _curve_index(int(id))
			if ci < 0:
				continue
			var c: Dictionary = curves[ci]
			if bool(c.get("closed", false)) or not str(c["kind"]) in ["line", "spline", "path", "arc", "bezier"]:
				continue
			var e := as_points(c)
			var s := sample(e)
			if s.size() < 2:
				continue
			var x := cx(c, own)
			var a := x * s[0]
			var b := x * s[s.size() - 1]
			ends.append([ci, 0, a, (a - x * s[1]).normalized()])
			ends.append([ci, 1, b, (b - x * s[s.size() - 2]).normalized()])
		var best := []
		var best_score := INF
		for m in ends.size():
			for n in range(m + 1, ends.size()):
				var p: Array = ends[m]
				var q: Array = ends[n]
				if (p[2] as Vector3).distance_to(q[2]) > md:
					continue
				var score := 0.0
				if int(p[0]) == int(q[0]):
					var c: Dictionary = curves[int(p[0])]
					if (as_points(c)["ctrl"] as PackedVector3Array).size() < 3:
						continue   # (a two-point line's ends: nothing to close)
					score = 1.5   # (a curve closing on itself: after any straight join)
				else:
					# (running on straight through the point: one's way out opposite the other's)
					score = 1.0 + (p[3] as Vector3).dot(q[3])
				if score < best_score:
					best_score = score
					best = [p, q]
		if best.is_empty():
			break
		var p: Array = best[0]
		var q: Array = best[1]
		if int(p[0]) == int(q[0]):
			_close_ends(int(p[0]))
		elif not _join_ends(int(p[0]), int(p[1]), int(q[0]), int(q[1])):
			ids.erase(int(curves[int(q[0])].get("id", -1)))   # (different solids: left apart)
			continue
		joins += 1
	if joins == 0:
		ed._say("Merge edges: no ends meet within %s m." % String.num(md, 4))
		return 0
	sel = []
	for id in ids:
		var ci := _curve_index(int(id))
		if ci >= 0:
			sel.append(ci)
	set_meta("points", [])
	_changed("Merge edges", before)
	ed._say("Merged: %d join%s - %d edge%s now." % [joins, "" if joins == 1 else "s", sel.size(), "" if sel.size() == 1 else "s"])
	return joins


## A curve's corners as flags, one a point (a line: all; a spline: none; a path: as marked).
static func _sharp_of(c: Dictionary, n: int) -> PackedByteArray:
	var sh := PackedByteArray()
	sh.resize(n)
	for j in n:
		sh[j] = 1 if point_sharp(c, j) else 0
	if not bool(c.get("closed", false)) and n > 0:
		sh[0] = 1
		sh[n - 1] = 1
	return sh


## Extrude: each picked point pulled out into a new one, then moved with the mouse (click keeps,
## right-click takes it back): an open curve's end (not a baked solid's edge) grows on from it; any other
## point - a new line starts from it.
func extrude_points() -> bool:
	var pts := picked_points()
	if pts.is_empty():
		ed._say("Extrude: pick vertices first.")
		return false
	var before := _state()
	var own := owner_xfs()
	var grown := []
	for e in pts:
		var ci := int(e[0])
		var j := int(e[1])
		var c: Dictionary = curves[ci]
		var k: PackedVector3Array = c["ctrl"]
		var x := cx(c, own)
		var at_end := not bool(c.get("closed", false)) and str(c["kind"]) in ["line", "spline", "path"] and (j == 0 or j == k.size() - 1) and not _any_baked([ci])
		if at_end:
			var nk := k.duplicate()
			if j == 0:
				nk.insert(0, k[0])
			else:
				nk.append(k[j])
			c["ctrl"] = nk
			if c.has("sharp"):
				var sh: PackedByteArray = c["sharp"]
				if j == 0:
					sh.insert(0, 1)
				else:
					sh.append(1)
				c["sharp"] = sh
			if c.has("radii"):
				var r: PackedFloat32Array = c["radii"]
				if j == 0:
					r.insert(0, 0.0)
				else:
					r.append(0.0)
				c["radii"] = r
			for key_ in ["tin", "tout"]:
				if c.has(key_):
					var tv: PackedVector3Array = c[key_]
					tv.resize(k.size())
					if j == 0:
						tv.insert(0, Vector3.ZERO)
					else:
						tv.append(Vector3.ZERO)
					c[key_] = tv
			curves[ci] = c
			grown.append([ci, 0 if j == 0 else nk.size() - 1, x])
		else:
			var w := x * k[j]
			var nc := {"kind": "line", "ctrl": PackedVector3Array([w, w]), "closed": false}
			_fresh(nc)
			curves.append(nc)
			grown.append([curves.size() - 1, 1, Transform3D()])
	var multi := []
	for g in grown:
		multi.append([int(g[0]), int(g[1]), (g[2] as Transform3D) * (curves[int(g[0])]["ctrl"][int(g[1])] as Vector3), g[2]])
	var pts2 := []
	for g in grown:
		pts2.append([int(g[0]), int(g[1])])
		if not int(g[0]) in sel:
			sel.append(int(g[0]))
	_set_points(pts2)
	var h: Array = pts2[0]
	_drag = {"handle": h, "before": before, "x": multi[0][3], "own": own, "press": ed._mouse, "start": multi[0][2], "moved": true,
		"grab": "Extrude vertices", "multi": multi.slice(1)}
	ed.view.hint = "Extrude: move the mouse - click keeps it, right-click takes it back (X / Y / Z: along an axis)."
	layer.queue_redraw()
	return true


## Subdivide: a new point on the curve between each two picked points next to each other (on one
## curve) - its shape as it was.
func subdivide_points() -> bool:
	var by := _points_by_curve()
	var before := _state()
	var any := false
	var touched := []
	for ci in by:
		var c := as_points(curves[ci])
		if c.is_empty():
			continue
		var k: PackedVector3Array = c["ctrl"]
		var n := k.size()
		var closed := bool(c.get("closed", false))
		var picked: Array = by[ci]
		var s := sample(c)
		var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
		var fr: PackedFloat32Array = EN.params(k, c)
		var adds := []
		for j in picked:
			var nx: int = (j + 1) % n if closed else j + 1
			if nx < n and nx in picked:
				var fa: float = fr[j]
				var fb: float = fr[nx] if fr[nx] > fa else fr[nx] + 1.0
				adds.append([j, EN.at(c, fposmod((fa + fb) * 0.5, 1.0))])
		if adds.is_empty():
			continue
		adds.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
		var sh := _sharp_of(c, n) if str(c["kind"]) != "spline" else PackedByteArray()
		if str(c["kind"]) == "path" and c.has("sharp"):
			sh = (c["sharp"] as PackedByteArray).duplicate()   # (its vertices' own ways - a hand-shaped one's handles kept)
			sh.resize(n)
		if str(c["kind"]) == "spline":
			sh.resize(n)
		var tvs := {}
		for key_ in ["tin", "tout"]:
			if c.has(key_):
				var tv0: PackedVector3Array = c[key_]
				tv0.resize(n)
				tvs[key_] = tv0
		for a in adds:
			k.insert(int(a[0]) + 1, a[1])
			sh.insert(int(a[0]) + 1, 0)   # (a new vertex smooth - on a line too: the line a path, its old points corners)
			for key_ in tvs:
				(tvs[key_] as PackedVector3Array).insert(int(a[0]) + 1, Vector3.ZERO)
		for key_ in tvs:
			c[key_] = tvs[key_]
		c["ctrl"] = k
		c["kind"] = "path"
		c["sharp"] = sh
		curves[ci] = c
		touched.append(int(c.get("id", -1)))
		any = true
	if not any:
		ed._say("Subdivide: pick two or more vertices next to each other on an edge.")
		return false
	set_meta("points", [])
	_changed("Subdivide vertices", before)
	_rebase_holding(touched)
	return true


## Connect: a straight line between the two picked points (a new curve, its ends on them).
func connect_points() -> bool:
	var pts := picked_points()
	if pts.size() != 2:
		ed._say("Connect: pick two vertices.")
		return false
	var own := owner_xfs()
	var before := _state()
	var a: Vector3 = cx(curves[int(pts[0][0])], own) * (curves[int(pts[0][0])]["ctrl"][int(pts[0][1])] as Vector3)
	var b: Vector3 = cx(curves[int(pts[1][0])], own) * (curves[int(pts[1][0])]["ctrl"][int(pts[1][1])] as Vector3)
	var nc := {"kind": "line", "ctrl": PackedVector3Array([a, b]), "closed": false}
	_fresh(nc)
	curves.append(nc)
	sel = [curves.size() - 1]
	set_meta("points", [])
	_changed("Connect vertices", before)
	return true


## Delete points: the picked points taken out of their curves (each runs on between its neighbours).
func delete_points() -> bool:
	var pts := picked_points()
	if pts.is_empty():
		return false
	pts.sort_custom(func(a, b): return int(a[1]) > int(b[1]))
	var before := _state()
	var touched := []
	var n_done := 0
	for e in pts:
		var c: Dictionary = curves[int(e[0])]
		var k: PackedVector3Array = c["ctrl"]
		var j := int(e[1])
		var closed := bool(c.get("closed", false))
		if not str(c["kind"]) in ["line", "spline", "path"] or k.size() <= (3 if closed else 2):
			continue
		if not closed and (j == 0 or j == k.size() - 1) and _any_baked([int(e[0])]):
			continue
		var e2 := c.duplicate(true)
		var nk := k.duplicate()
		nk.remove_at(j)
		e2["ctrl"] = nk
		for key_ in ["sharp", "radii", "tin", "tout"]:
			if e2.has(key_) and j < (e2[key_] as Variant).size():
				var a = e2[key_]
				a.remove_at(j)
				e2[key_] = a
		curves[int(e[0])] = e2
		touched.append(int(c.get("id", -1)))
		n_done += 1
	if n_done == 0:
		ed._say("Delete vertices: none of those can go (a baked ECurve object's edge keeps its ends).")
		return false
	set_meta("points", [])
	_changed("Delete vertices", before)
	_rebase_holding(touched)
	return true


## What a move / turn / scale works on when it's not the picked curves: the picked points, else the
## picked patch's every point ([] - neither).
func _xf_points() -> Array:
	var pts := picked_points()
	if not pts.is_empty():
		return pts
	var pa := picked_patch()
	var ps := picked_solid()
	if pa.is_empty() and ps == null:
		return []
	var out := []
	for id in (pa["ids"] if not pa.is_empty() else (ps.get_meta("curve_solid") as Dictionary).get("ids", [])):
		var ci := _curve_index(int(id))
		if ci >= 0:
			for j in (curves[ci]["ctrl"] as PackedVector3Array).size():
				out.append([ci, j])
	return out


# --- patches: a baked solid's face between its edges, picked by clicking on it -------------------

## The picked patch: {part, ids (its edges' curve ids), tris (its triangles in the part's mesh now)} -
## {} none. (Meta "patch" keeps the part and the ids; its triangles found again as the mesh changes.)
func picked_patch() -> Dictionary:
	var m: Dictionary = get_meta("patch", {})
	if m.is_empty():
		return {}
	var p = instance_from_id(int(m.get("part", 0)))
	if not (p is MeshInstance3D) or not is_instance_valid(p) or not (p as Node).is_inside_tree():
		return {}
	var spec: Dictionary = (p as MeshInstance3D).get_meta("curve_solid", {})
	if str(spec.get("kind", "")) != "edges" or not spec.has("mesh"):
		return {}
	# (its triangles worked out once for the mesh as it is - kept till the mesh changes)
	var pc: Dictionary = get_meta("patch_cache", {})
	var tris: PackedInt32Array
	if pc.get("m") == m and is_same(pc.get("t"), spec["mesh"]["t"]) and is_same(pc.get("fv"), spec.get("fv")):
		tris = pc["tris"]   # (the same mesh: its arrays the very same ones)
	else:
		tris = _patch_tris(spec, m["ids"], m.get("seed", Vector3.INF))
		set_meta("patch_cache", {"m": m.duplicate(true), "t": spec["mesh"]["t"], "fv": spec.get("fv"), "tris": tris})
	if tris.is_empty():
		return {}
	return {"part": p, "ids": m["ids"], "tris": tris, "spec": spec}


## Solid `spec`'s faces already worked out (in the memo).
static func _faces_known(spec: Dictionary) -> bool:
	for e in _faces_memo:
		if is_same(e[0], spec["mesh"]["v"]) and is_same(e[1], spec["mesh"]["t"]) and is_same(e[2], spec.get("fv")) and (is_same(e[3], spec.get("chains")) or e[3] == spec.get("chains")):
			return true
	return false


## (nothing being dragged) The next solid's faces worked out on a worker, one at a time - a press on a
## face finds them ready (worked out then, a big solid's were 50 ms).
func _warm_faces() -> bool:
	if has_meta("faces_job"):
		var fj: Array = get_meta("faces_job")
		if not WorkerThreadPool.is_task_completed(int(fj[0])):
			return true
		WorkerThreadPool.wait_for_task_completion(int(fj[0]))
		remove_meta("faces_job")
		var key: Array = fj[2]
		if fj[1][0] is Dictionary:
			_faces_memo.push_front([key[0], key[1], key[2], key[3], fj[1][0]])
			if _faces_memo.size() > FACES_MEMO:
				_faces_memo.resize(FACES_MEMO)   # (the oldest - most likely meshes since replaced - let go)
		return true
	if not _drag.is_empty() or not op.is_empty():
		return true
	for p: MeshInstance3D in ed.parts():
		var sp: Dictionary = p.get_meta("curve_solid", {})
		if str(sp.get("kind", "")) != "edges" or not sp.has("mesh"):
			continue
		# (looked up once a mesh: its lists noted on the part - each frame's look is four comparisons a solid)
		var fw: Array = p.get_meta("faces_warm", [])
		if fw.size() == 4 and is_same(fw[0], sp["mesh"]["v"]) and is_same(fw[1], sp["mesh"]["t"]) and is_same(fw[2], sp.get("fv")) and is_same(fw[3], sp.get("chains")):
			continue
		p.set_meta("faces_warm", [sp["mesh"]["v"], sp["mesh"]["t"], sp.get("fv"), sp.get("chains")])
		if _faces_known(sp):
			continue
		var work := {"mesh": {"v": sp["mesh"]["v"], "t": sp["mesh"]["t"]}, "fv": sp.get("fv", []), "chains": (sp.get("chains", []) as Array).duplicate(true)}
		var hold := [null]
		var id := WorkerThreadPool.add_task(func():
			hold[0] = _faces_make(work)
			_faces_ids(work, hold[0]))   # (every face's edges too)
		set_meta("faces_job", [id, hold, [sp["mesh"]["v"], sp["mesh"]["t"], sp.get("fv"), sp.get("chains")]])
		return true
	return _drag.is_empty() and not _warm_face_levels_done()


## A face's edges: the curve ids of the chains along its rim.
static func _face_ids(spec: Dictionary, fs: Dictionary, f: int) -> Array:
	var all_ids := _faces_ids(spec, fs)   # (every face's at once, kept with the faces)
	return (all_ids[f] as Array).duplicate() if f >= 0 and f < all_ids.size() else []


## The triangles of the face of `spec` whose edges are `ids` (the one nearest `seed` when several).
static func _patch_tris(spec: Dictionary, ids: Array, seed := Vector3.INF) -> PackedInt32Array:
	var fs := _faces_of(spec)
	var face: PackedInt32Array = fs["face"]
	var nf := 0
	for f in face:
		nf = maxi(nf, f + 1)
	var want := ids.duplicate()
	want.sort()
	var best := -1
	var best_d := INF
	var v: PackedVector3Array = fs["v"]
	var t: PackedInt32Array = fs["t"]
	var all_ids := _faces_ids(spec, fs)
	for f in nf:
		if all_ids[f] != want:
			continue
		var d := 0.0
		if seed != Vector3.INF:
			d = INF
			for ti in face.size():
				if face[ti] == f:
					d = minf(d, ((v[t[ti * 3]] + v[t[ti * 3 + 1]] + v[t[ti * 3 + 2]]) / 3.0).distance_to(seed))
		if d < best_d:
			best_d = d
			best = f
	var out := PackedInt32Array()
	if best < 0:
		return out
	for ti in face.size():
		if face[ti] == best:
			out.append(ti)
	return out


## The baked solid's surface under `at`: {part, tri, at (the part's own space), world} ({} - none).
func _baked_hit(at: Vector2) -> Dictionary:
	if ed == null or ed.model == null:
		return {}
	var o: Vector3 = ed.view.cam.project_ray_origin(at)
	var dir: Vector3 = ed.view.cam.project_ray_normal(at)
	var best := INF
	var hit := {}
	for p: MeshInstance3D in ed.parts():
		var spec: Dictionary = p.get_meta("curve_solid", {})
		if str(spec.get("kind", "")) != "edges" or not spec.has("mesh") or not p.is_visible_in_tree() or p.mesh == null or locked(p):
			continue
		var inv := p.global_transform.affine_inverse()
		var lo := inv * o
		var ld := (inv.basis * dir).normalized()
		var t: Array = spec["mesh"]["t"]
		# (the drawn mesh's triangles, found by the engine - each is the solid's own triangle when it's
		# drawn as settled; else - mid-edit - looked for one by one)
		var tmc: Array = p.get_meta("hit_tm", [])
		if tmc.is_empty() or tmc[0] != p.mesh:
			tmc = [p.mesh, p.mesh.generate_triangle_mesh()]
			p.set_meta("hit_tm", tmc)
		var r: Dictionary = (tmc[1] as TriangleMesh).intersect_ray(lo, ld) if tmc[1] != null else {}
		if r.is_empty():
			continue
		var w := p.global_transform * (r["position"] as Vector3)
		var dd := w.distance_to(o)
		if dd >= best:
			continue
		var tri := int(r.get("face_index", -1))
		if p.mesh.get_surface_count() != 1 or LodKit.indices(p.mesh, 0) != t.size() or tri < 0:
			tri = _nearest_tri(spec, r["position"])
		best = dd
		hit = {"part": p, "tri": tri, "at": r["position"], "world": w}
	return hit


## The solid's triangle nearest `q` (its own space) - by their middles.
static func _nearest_tri(spec: Dictionary, q: Vector3) -> int:
	var mv: Array = spec["mesh"]["v"]
	var t: Array = spec["mesh"]["t"]
	var best := INF
	var bi := 0
	for i in range(0, t.size(), 3):
		var c := Vector3.ZERO
		for j in 3:
			var vi := int(t[i + j])
			c += Vector3(mv[vi * 3], mv[vi * 3 + 1], mv[vi * 3 + 2])
		var d := (c / 3.0).distance_squared_to(q)
		if d < best:
			best = d
			bi = i / 3
	return bi


## A press on a face (or a baked edge) turned into a drag: what's picked there moved with the mouse -
## the picked solid or patch if the press is on it, else the patch under it (picked now) - or the
## pressed edge's points.
func _begin_group_drag() -> void:
	var d := _drag
	var pts := []
	var what := "patch"
	if d.has("baked_curve"):
		var ci := int(d["baked_curve"])
		if not ci in sel:
			select(ci)
		for j in (curves[ci]["ctrl"] as PackedVector3Array).size():
			pts.append([ci, j])
		what = "curve"
	else:
		var sh := _baked_hit(d["press"])
		var ps := picked_solid()
		if ps != null and not sh.is_empty() and sh["part"] == ps:
			what = "solid"
		else:
			var pa := picked_patch()
			var on_it := false
			if not pa.is_empty() and not sh.is_empty() and pa["part"] == sh["part"]:
				on_it = int(sh["tri"]) in (pa["tris"] as PackedInt32Array)
			if not on_it:
				set_meta("patch", {})
				set_meta("solid", 0)
				pick_patch(d["press"])
		pts = _xf_points()
	var own := owner_xfs()
	var group := []
	for e in pts:
		var x := cx(curves[int(e[0])], own)
		group.append([int(e[0]), int(e[1]), x * (curves[int(e[0])]["ctrl"][int(e[1])] as Vector3), x])
	d.erase("surface")
	d.erase("baked_curve")
	d.erase("grow_c")
	d["group"] = group
	d["what"] = what
	d["before"] = _state()   # (the pick as it is now: undo leaves it so)
	_drag = d
	_drag["solids_only"] = _drag_solids()   # (worked out now: the lines' first drawing already knows them)


## A click at `at` on a baked solid's surface (no curve there): the face under it picked as a patch -
## its edges' curves picked with it. True - one was.
## `cycle`: clicked again, bigger (the solid, its collection) - off in Edit mode's face select (a face is a face).
func pick_patch(at: Vector2, cycle := true) -> bool:
	if ed == null or ed.model == null:
		return false
	var hit := _baked_hit(at)
	if hit.is_empty():
		return false
	var hp: MeshInstance3D = hit["part"]
	var hs: Dictionary = hp.get_meta("curve_solid")
	var fs := _faces_of(hs)
	var f: int = (fs["face"] as PackedInt32Array)[int(hit["tri"])]
	var ids := _face_ids(hs, fs, f)
	if ids.is_empty():
		return false
	var was := picked_patch()
	if not cycle:
		pass
	elif picked_group() != null and picked_group().is_ancestor_of(hp):
		pass   # (its collection picked, clicked again: down to the face)
	elif picked_solid() == hp and group_of(hp) != null:
		pick_group(group_of(hp))   # (the picked solid clicked again: its whole collection)
		return true
	elif not was.is_empty() and was["part"] == hp and (was["ids"] as Array) == ids and picked_solid() == null:
		pick_solid(hp)   # (the picked patch clicked again: the whole solid)
		return true
	set_meta("group_pick", 0)
	set_meta("solid", 0)
	set_meta("patch", {"part": hp.get_instance_id(), "ids": ids, "seed": hit["at"]})
	set_meta("points", [])
	sel = []
	for id in ids:
		var ci := _curve_index(int(id))
		if ci >= 0:
			sel.append(ci)
	if ed.part != hp:
		ed.select_part(hp)
	_refresh_panel()
	layer.queue_redraw()
	ed._say("Face: %d edges - G / R / S move, turn, scale it; its resolution in the panel (or the menu)." % ids.size())
	return true


## The curve ids of the solid picked whole ({} - none): not drawn, not picked.
func _solid_curve_ids() -> Dictionary:
	var out := {}
	var ps := picked_solid()
	if ps != null:
		for id in (ps.get_meta("curve_solid") as Dictionary).get("ids", []):
			out[int(id)] = true
	# (and a hidden solid's - its eye shut, a weapon hidden: its edges neither drawn nor picked)
	if ed and ed.model:
		for p: MeshInstance3D in ed.parts():
			if p.has_meta("curve_solid") and not p.is_visible_in_tree():
				for id in spec_ids(p.get_meta("curve_solid")):
					out[int(id)] = true
	return out


## Solid or collection `n` made selectable or not (a collection: everything in it). One undo step.
func set_selectable(n: Node, on: bool) -> void:
	var put := func(v: bool):
		if v:
			n.remove_meta("no_select")
		else:
			n.set_meta("no_select", true)
		var t = _w("tree")
		if t:
			(t as Node).set_meta("sig", 0)
		_refresh_panel()
		layer.queue_redraw()
	ed._do("Selectable" if on else "Not selectable", put.bind(on), put.bind(not on))
	ed._say("%s: %s." % [n.name, "selectable again" if on else "can't be picked or let go now (its arrow in the overview)"])


## Whether `n` (a solid) can't be picked or let go - it, or a collection it's in, made not selectable.
func locked(n: Node) -> bool:
	var q := n
	while q != null and ed != null and q != ed.model:
		if q.has_meta("no_select"):
			return true
		q = q.get_parent()
	return false


## The solid under `at` that can't be picked (the nearest one hit, if it's not selectable) - null: none.
func _locked_hit(at: Vector2) -> MeshInstance3D:
	if ed == null or ed.model == null or _locked_ids().is_empty() and not ed.parts().any(func(q): return locked(q)):
		return null
	var r: Array = ed.view.ray(at)
	var best: MeshInstance3D = null
	var bd := INF
	for p: MeshInstance3D in ed.parts():
		if not p.is_visible_in_tree() or p.mesh == null:
			continue
		var tm: TriangleMesh = p.mesh.generate_triangle_mesh()
		if tm == null:
			continue
		var inv := p.global_transform.affine_inverse()
		var hit := tm.intersect_ray(inv * (r[0] as Vector3), (inv.basis * (r[1] as Vector3)).normalized())
		if hit.is_empty():
			continue
		var d: float = (p.global_transform * (hit["position"] as Vector3)).distance_to(r[0])
		if d < bd:
			bd = d
			best = p
	return best if best != null and locked(best) else null


## The edges of solids that can't be picked: {id: true}.
func _locked_ids() -> Dictionary:
	var out := {}
	if ed == null or ed.model == null:
		return out
	for p: MeshInstance3D in ed.parts():
		if p.has_meta("curve_solid") and locked(p):
			for id in spec_ids(p.get_meta("curve_solid")):
				out[int(id)] = true
	return out


## The picked edges that stay picked whatever's clicked: those of solids that can't be let go.
func _kept_sel() -> Array:
	var lk := _locked_ids()
	if lk.is_empty():
		return []
	return sel.filter(func(i): return i < curves.size() and lk.has(int(curves[i].get("id", -1))))


## The collection picked whole (its row in the overview, or a picked solid clicked again) - null: none.
func picked_group() -> Node3D:
	var g = instance_from_id(int(get_meta("group_pick", 0))) if int(get_meta("group_pick", 0)) != 0 else null
	if g is Node3D and is_instance_valid(g) and (g as Node).is_inside_tree() and is_group(g):
		return g
	return null


## Collection `g` picked whole: all its solids selected (outlined), moved as one - drag any of them in
## the view, or G / R / S.
func pick_group(g: Node3D) -> void:
	sel = []
	set_meta("points", [])
	set_meta("patch", {})
	set_meta("solid", 0)
	set_meta("group_pick", g.get_instance_id())
	var ps := group_parts(g)
	if not ps.is_empty():
		ed.select_parts(ps)   # (all at once: the panels filled once)
	_refresh_panel()
	_sync_pick_overlay()
	layer.queue_redraw()
	ed.view.request()
	ed._say("Collection %s: %d ECurve objects - drag any of them to move it whole (G / R / S too); click again for a face." % [g.name, ps.size()])


## (dragging a collection) the line chunks made only of its edges moved with it as they are - a move of the
## whole player was every edge sampled again, ~400 ms a frame; the rest left. Made again where they are
## once it's let go (a few a frame).
func _coll_lines(mi: MeshInstance3D) -> void:
	var g: Node3D = _drag["coll"]
	if not _drag.has("coll_chunks"):
		var ids := {}
		for p in group_parts(g):
			for id in spec_ids((p as Node).get_meta("curve_solid", {})):
				ids[int(id)] = true
		var parts := mi.get_children()
		var inside := []
		for k in parts.size():
			var all_in := true
			for i in range(k * LINE_CHUNK, mini((k + 1) * LINE_CHUNK, curves.size())):
				if not curves[i].get("hidden", false) and not ids.has(int(curves[i].get("id", -1))):
					all_in = false
					break
			if all_in:
				inside.append([parts[k], (parts[k] as Node3D).transform])
		var pg: Transform3D = g.get_parent().global_transform if g.get_parent() is Node3D else Transform3D()
		_drag["coll_chunks"] = inside
		_drag["coll_g0"] = pg * (_drag["orig"] as Transform3D)
	var d: Transform3D = g.global_transform * (_drag["coll_g0"] as Transform3D).affine_inverse()   # (the move, in the world)
	var m := mi.global_transform
	var local := m.affine_inverse() * d * m
	for e in _drag["coll_chunks"]:
		var cm = e[0]
		if is_instance_valid(cm):
			(cm as Node3D).transform = local * (e[1] as Transform3D)


## (dragging a picked collection) the collection moved with the mouse - along an axis or on the plane facing
## you, as an edge's drag (X / Y / Z, Ctrl: grid steps).
func _coll_to(at: Vector2, stepped: bool) -> void:
	var d := _drag_delta(at, stepped)
	if d == Vector3.INF:
		return
	_drag["moved"] = true
	_drag["delta"] = d
	var g: Node3D = _drag["coll"]
	var o: Transform3D = _drag["orig"]
	var pb: Basis = g.get_parent().global_transform.basis if g.get_parent() is Node3D else Basis()
	g.transform = Transform3D(o.basis, o.origin + pb.inverse() * (_mx().basis * d))
	layer.queue_redraw()
	ed.view.request()


## The part (any mesh) under `at` - null: none.
func _part_hit(at: Vector2) -> Node3D:
	return ed._pick_part(at)


## The baked solid picked whole (a patch of it clicked again) - null: none.
func picked_solid() -> MeshInstance3D:
	var p = instance_from_id(int(get_meta("solid", 0))) if int(get_meta("solid", 0)) != 0 else null
	if p is MeshInstance3D and is_instance_valid(p) and (p as Node).is_inside_tree() and str(((p as MeshInstance3D).get_meta("curve_solid", {}) as Dictionary).get("kind", "")) == "edges":
		return p
	return null


## A part chosen as a whole (clicked in the view's object mode, or its row in a parts list): a baked
## solid - picked as the solid alone; anything else (null: several) - the solid pick let go.
func solid_chosen(p: MeshInstance3D) -> void:
	if p != null and str((p.get_meta("curve_solid", {}) as Dictionary).get("kind", "")) == "edges":
		pick_solid(p)
	elif picked_solid() != null:
		set_meta("solid", 0)
		_sync_pick_overlay()
		_refresh_panel()
		layer.queue_redraw()


## Baked solid `p` picked whole: only the solid - its edges and their points hidden (G / R / S move,
## turn, scale it all).
func pick_solid(p: MeshInstance3D) -> void:
	set_meta("patch", {})
	set_meta("points", [])
	set_meta("solid", p.get_instance_id())
	sel = []   # (the solid alone - its edges and their points not picked, not even shown)
	if ed.part != p:
		ed.select_part(p)
	_refresh_panel()
	_sync_pick_overlay()
	layer.queue_redraw()
	ed._say("The whole ECurve object - G / R / S move, turn, scale it; click its face: a face of it.")


## How many times the picked patch has been made finer (0: as baked).
func patch_level() -> int:
	var pa := picked_patch()
	if pa.is_empty():
		return 0
	var n := 0
	for e in (pa["spec"] as Dictionary).get("res_stack", []):
		if (e["ids"] as Array) == pa["ids"]:
			n += 1
	return n


## The picked patch made finer: every quad of it cut in four - each cut a loop running on through the
## quads beyond it (the surface stays quads, no triangles to join the finer part to the rest). Its
## mesh before kept (Coarser puts it back).
func patch_finer() -> bool:
	var pa := picked_patch()
	if pa.is_empty():
		ed._say("Subdivide face: click on a baked ECurve object's face first.")
		return false
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var p: MeshInstance3D = pa["part"]
	var before := _state()
	var spec := _rebase_part(p)
	var fs := _faces_of(spec)
	var vv: PackedVector3Array = fs["v"]
	var tt: PackedInt32Array = fs["t"]
	var v := []
	for q in vv:
		v.append(q)
	var t := []
	for i in range(0, tt.size(), 3):
		t.append([tt[i], tt[i + 1], tt[i + 2]])
	var fv: Array = (spec["fv"] as Array).duplicate(true)
	var seeds := {}
	for ti in pa["tris"]:
		for j in 3:
			var k: String = EN._pk(int(t[ti][j]), int(t[ti][(j + 1) % 3]))
			seeds[k] = true
	var now := _curves_now(spec["ids"])
	var chains: Array = spec["chains"]
	if not EN._split_bent(v, t, fv, chains, now, EN._feat_now(v, t, fv, chains, now), 180.0, 0.0, seeds):
		ed._say("Subdivide face: nothing to cut there.")
		return false
	var vp := PackedVector3Array()
	for q in v:
		vp.append(q)
	var tp := PackedInt32Array()
	for tr in t:
		tp.append_array(PackedInt32Array(tr))
	var cs: Dictionary = EN.close_seams(vp, tp, fv)
	if not cs.is_empty():
		tp = cs["t"]
		fv = cs["fv"]
	if EN._open_edges(tp) > 0:
		ed._say("Subdivide face: that would leave holes - kept as it was.")
		return false
	var st: Array = (spec.get("res_stack", []) as Array).duplicate(true)
	st.append({"ids": (pa["ids"] as Array).duplicate(), "mesh": (spec["mesh"] as Dictionary).duplicate(true), "fv": (spec["fv"] as Array).duplicate(true),
		"c0": (spec["c0"] as Dictionary).duplicate(true), "chains": (spec["chains"] as Array).duplicate(true)})
	spec["res_stack"] = st
	var flat := []
	for q in vp:
		flat.append_array([q.x, q.y, q.z])
	spec["mesh"] = {"v": flat, "t": Array(tp)}
	spec["fv"] = fv
	spec.erase("oriented")
	spec.erase("paired")
	_set_edges_spec(p, spec)
	_changed("Subdivide face", before)
	return true


## The picked patch back as it was before it was last made finer (its edges' shapes now kept: the
## mesh then bent to them).
func patch_coarser() -> bool:
	var pa := picked_patch()
	if pa.is_empty():
		return false
	var p: MeshInstance3D = pa["part"]
	var spec: Dictionary = (p.get_meta("curve_solid") as Dictionary).duplicate(true)
	var st: Array = spec.get("res_stack", [])
	var at := -1
	for i in st.size():
		if (st[i]["ids"] as Array) == pa["ids"]:
			at = i
	if at < 0:
		ed._say("Unsubdivide face: this face isn't subdivided.")
		return false
	var e: Dictionary = st[at]
	if JSON.stringify((e["chains"] as Array).map(func(ch): return int(ch["id"]))) != JSON.stringify((spec["chains"] as Array).map(func(ch): return int(ch["id"]))):
		ed._say("Unsubdivide face: its edges have been split or joined since - kept as it is.")
		return false
	var before := _state()
	st.remove_at(at)
	spec["res_stack"] = st
	spec["mesh"] = e["mesh"]
	spec["fv"] = e["fv"]
	spec["c0"] = e["c0"]
	spec.erase("orig")
	spec.erase("oriented")
	_set_edges_spec(p, spec)
	_changed("Unsubdivide face", before)   # (settled to the curves as they are now)
	return true


## The patch resolution spin set to `lv`: made finer or coarser till it's there.
func set_patch_level(lv: float) -> void:
	var want := int(lv)
	for guard in 6:
		var now := patch_level()
		if now == want:
			break
		if (patch_finer() if now < want else patch_coarser()) == false:
			break
	_refresh_panel()


func patch_items() -> Array:
	var on := not picked_patch().is_empty()
	return [
		["m_cv_patch_finer", "Subdivide face", "", "The picked face subdivided: each of its quads cut in four - the cuts run on as loops\nthrough the quads beyond (quads kept everywhere), the new points on the surface. More points\nto shape detail with; the layout itself isn't changed (Remesh does that). Unsubdivide face\ntakes it back.", patch_finer, on],
		["m_extrude", "Extrude face", Keybinds.ref("ec_extrude"), "The picked face pulled out along its normal - the mouse sets how far (or type it; minus:\npushed in) - walls of quads from its old rim to its new one; its edges copied at the new rim and\na straight edge up each corner, so the ECurve object stays made of its edges. Click or Enter: done.", begin_face_extrude, on],
		["m_cv_patch_coarser", "Unsubdivide face", "", "The picked face as it was before it was last subdivided.", patch_coarser, on and patch_level() > 0],
	]


## A vertex of any shown edge under `at` (not only a picked edge's) - [curve, vertex] or [].
func _any_handle(at: Vector2) -> Array:
	var own := owner_xfs()
	var gone := _solid_curve_ids()
	gone.merge(_locked_ids())
	var best := HANDLE_PX
	var got := []
	for i in curves.size():
		if curves[i].get("hidden", false) or gone.has(int(curves[i].get("id", -1))):
			continue
		var k: PackedVector3Array = curves[i]["ctrl"]
		var x := cx(curves[i], own)
		for j in k.size():
			var d := _screen(x * k[j]).distance_to(at)
			if d < best:
				best = d
				got = [i, j]
	return got


## The menu's tools for the picked points.
func points_items() -> Array:
	var pts := picked_points()
	var n := pts.size()
	return [
		["m_cv_pt_separate", "Separate vertices", Keybinds.ref("cv_separate"), "The picked vertices made an edge of their own (a run of them one edge; one vertex: the edge split\nthere) - nothing moves, a baked ECurve object's edge splits with it and each piece still shapes it.", separate_points, n >= 1],
		["m_cv_pt_merge", "Merge vertices", Keybinds.ref("ec_merge"), "Two edge ends picked: their edges made one (both ends of one edge: closed) - a baked ECurve object's\nedges joined with them. Other vertices: moved together to their middle.", merge_points, n >= 2],
		["m_cv_pt_extrude", "Extrude vertices", Keybinds.ref("ec_extrude"), "Each picked vertex pulled out into a new one, moved with the mouse: an open edge grows from its\nend; from any other vertex a new line starts.", extrude_points, n >= 1],
		["m_cv_pt_subdivide", "Subdivide vertices", "", "A new vertex on the edge between each two picked vertices next to each other.", subdivide_points, n >= 2],
		["m_cv_pt_connect", "Connect vertices", Keybinds.ref("cv_connect"), "A straight line between the two picked vertices.", connect_points, n == 2],
		["m_cv_pt_delete", "Delete vertices", Keybinds.ref("ec_delete"), "The picked vertices taken out (each edge runs on between its neighbours).", delete_points, n >= 1],
		["m_cv_pt_smooth", "Smooth vertex", "", "The edge runs through the picked vertices in a smooth bend (curved either side of each).", set_points_mode.bind(0), n >= 1],
		["m_cv_pt_sharp", "Sharp vertex", "", "A corner at each picked vertex: the edge runs straight to it and straight on from it.", set_points_mode.bind(1), n >= 1],
	]


## The picked vertices all made smooth (0), sharp (1) or manual (2) - one undo step.
func set_points_mode(mode: int) -> void:
	var pts := picked_points()
	if pts.is_empty():
		return
	var before := _state()
	var any := false
	var corners := {}
	for e in pts:
		var c: Dictionary = curves[int(e[0])] if int(e[0]) < curves.size() else {}
		var nk := (c.get("ctrl", PackedVector3Array()) as PackedVector3Array).size()
		if mode != 2 and not c.is_empty() and not bool(c.get("closed", false)) and (int(e[1]) == 0 or int(e[1]) == nk - 1) and str(c["kind"]) in ["line", "path", "spline"]:
			# (an edge's end - a corner where edges meet: smoothed through to the edge carrying on, or sharp - once a corner)
			var key := str(((c["ctrl"] as PackedVector3Array)[int(e[1])] * 1e4).round())
			if not corners.has(key):
				corners[key] = true
				any = _corner_smooth(int(e[0]), int(e[1]), mode == 0) or any
			continue
		any = _point_mode_to(int(e[0]), int(e[1]), mode) or any
	if any:
		_changed(["Smooth vertex", "Sharp vertex", "Manual vertex"][mode], before)


## Curve `ci`'s point `j` given mode `mode` (no undo step of its own): the curve a path of points if it
## isn't one; a manual point's tangents as the edge runs there now. True - done.
func _point_mode_to(ci: int, j: int, mode: int) -> bool:
	if ci < 0 or ci >= curves.size():
		return false
	var e := _as_path(curves[ci])
	if e.is_empty() or j >= (e["ctrl"] as PackedVector3Array).size():
		return false
	var k: PackedVector3Array = e["ctrl"]
	var sh: PackedByteArray = e.get("sharp", PackedByteArray())
	sh.resize(k.size())
	if mode == 2:
		var tt := _tangents_now(e, sh, j)
		e["tin"] = tt[0]
		e["tout"] = tt[1]
	sh[j] = mode
	e["sharp"] = sh
	curves[ci] = e
	return true


## Curve `c` as a path of points (a copy): a line's or a spline's points marked sharp / smooth, any
## other kind as_points.
static func _as_path(c: Dictionary) -> Dictionary:
	match str(c["kind"]):
		"line", "spline":
			var e := c.duplicate(true)
			var sh0 := PackedByteArray()
			sh0.resize((c["ctrl"] as PackedVector3Array).size())
			sh0.fill(1 if str(c["kind"]) == "line" else 0)
			e["kind"] = "path"
			e["sharp"] = sh0
			e.erase("radii")
			return e
	return as_points(c)


## Path `e`'s point `j` given tangents as the edge runs there now (marks `sh`): [tin, tout] - the
## path's own, resized to its points, with point j's set.
static func _tangents_now(e: Dictionary, sh: PackedByteArray, j: int) -> Array:
	var k: PackedVector3Array = e["ctrl"]
	var tin: PackedVector3Array = e.get("tin", PackedVector3Array())
	var tout: PackedVector3Array = e.get("tout", PackedVector3Array())
	tin.resize(k.size())
	tout.resize(k.size())
	var closed := bool(e.get("closed", false))
	tin[j] = _path_tangent(k, sh, closed, tin, tout, j, false)
	tout[j] = _path_tangent(k, sh, closed, tin, tout, j, true)
	return [tin, tout]


## Point `j` of curve `c` a corner (a line's every point; a spline's none; a path's as marked).
## A point's mode: 0 smooth, 1 sharp (a corner), 2 shaped by hand (manual).
static func point_mode(c: Dictionary, j: int) -> int:
	if str(c["kind"]) == "path":
		var sh: PackedByteArray = c.get("sharp", PackedByteArray())
		return int(sh[j]) if j < sh.size() else 0
	return 1 if point_sharp(c, j) else 0


## Curve `ci`'s point `j` shaped by hand: the edge's bend into it set by dragging the part of the edge
## beside it - each side on its own (its tangents start as the edge runs there now: nothing moves).
func set_point_manual(ci: int, j: int) -> void:
	if ci < 0 or ci >= curves.size():
		return
	var before := _state()
	var e := _as_path(curves[ci])
	if e.is_empty():
		return
	var k: PackedVector3Array = e["ctrl"]
	if j >= k.size():
		return
	var sh: PackedByteArray = e.get("sharp", PackedByteArray())
	sh.resize(k.size())
	var tt := _tangents_now(e, sh, j)
	sh[j] = 2
	e["sharp"] = sh
	e["tin"] = tt[0]
	e["tout"] = tt[1]
	curves[ci] = e
	_changed("Manual vertex", before)


static func point_sharp(c: Dictionary, j: int) -> bool:
	match str(c["kind"]):
		"line", "rect", "polygon":
			return true
		"path":
			var sh: PackedByteArray = c.get("sharp", PackedByteArray())
			return j < sh.size() and sh[j] == 1
	return false


## Curve `ci`'s point `j` made a corner (`sharp`) or a smooth bend: the curve becomes a path of points -
## sharp ones joined by straight sides, smooth ones bent through. One undo step.
func set_point_sharp(ci: int, j: int, sharp: bool) -> void:
	if ci < 0 or ci >= curves.size():
		return
	var c: Dictionary = curves[ci]
	var nk := (c["ctrl"] as PackedVector3Array).size()
	if not bool(c.get("closed", false)) and (j == 0 or j == nk - 1) and str(c["kind"]) in ["line", "path", "spline"]:
		# (an edge's end - a corner where edges meet: smooth through it, or sharp)
		var b0 := _state()
		if _corner_smooth(ci, j, not sharp):
			_changed("Sharp vertex" if sharp else "Smooth vertex", b0)
		return
	var before := _state()
	var e: Dictionary
	match str(c["kind"]):
		"line", "spline":
			e = c.duplicate(true)
			var sh := PackedByteArray()
			sh.resize((c["ctrl"] as PackedVector3Array).size())
			sh.fill(1 if str(c["kind"]) == "line" else 0)
			e["kind"] = "path"
			e["sharp"] = sh
			e.erase("radii")
		_:
			e = as_points(c)
	if e.is_empty() or j >= (e["ctrl"] as PackedVector3Array).size():
		return
	var sh: PackedByteArray = e.get("sharp", PackedByteArray())
	sh.resize((e["ctrl"] as PackedVector3Array).size())
	sh[j] = 1 if sharp else 0
	e["sharp"] = sh
	curves[ci] = e
	_changed("Sharp vertex" if sharp else "Smooth vertex", before)


## Smooth (`on`) or sharp a corner where edges end - curve `ci`'s end `j`: smooth, it and the edge that carries on
## straightest from it there (within 70 degrees of straight) leave the corner along one line, each its end shaped by
## hand along it (the others meeting there as they were); sharp, the ends there let go of their handles. (No undo
## step of its own.) True - done.
func _corner_smooth(ci: int, j: int, on: bool) -> bool:
	var q: Vector3 = (curves[ci]["ctrl"] as PackedVector3Array)[j]
	var ends := []   # [curve, end index, the way it leaves the corner]
	for i in curves.size():
		var c: Dictionary = curves[i]
		if bool(c.get("closed", false)) or not str(c["kind"]) in ["line", "path", "spline"]:
			continue
		var k: PackedVector3Array = c["ctrl"]
		var s := sample(c)
		if s.size() < 2:
			continue
		for e in [0, k.size() - 1]:
			if k[e].distance_to(q) < 1e-4:
				var d: Vector3 = (s[1] - s[0]) if e == 0 else (s[s.size() - 2] - s[s.size() - 1])
				ends.append([i, e, d.normalized()])
	var mine := []
	for x in ends:
		if int(x[0]) == ci and int(x[1]) == j:
			mine = x
	if mine.is_empty():
		return false
	var pick := []
	if on:
		# (the two edges there that carry on straightest through it - whichever the vertex was picked by: a cut
		# ending on a side, smoothed, is the side running on smoothly; the picked edge's pair first)
		var best := -0.34   # (carrying on: within 70 degrees of straight)
		var pair := []
		for x in ends:
			for y in ends:
				if x == y:
					continue
				var dd: float = (x[2] as Vector3).dot(y[2])
				var bonus := 0.05 if x == mine else 0.0
				if dd - bonus < best:
					best = dd - bonus
					pair = [x, y]
		if pair.is_empty():
			ed._say("Smooth vertex: no two edges carry on through this corner.")
			return false
		mine = pair[0]
		pick = pair[1]
	var axis: Vector3 = ((mine[2] as Vector3) - (pick[2] as Vector3)).normalized() if on else Vector3.ZERO
	var todo := [mine, pick] if on else ends
	for x in todo:
		var i: int = x[0]
		var e: int = x[1]
		var c: Dictionary = curves[i].duplicate(true)
		var k: PackedVector3Array = c["ctrl"]
		var n := k.size()
		if str(c["kind"]) != "path":
			var sh0 := PackedByteArray()
			sh0.resize(n)
			sh0.fill(1 if str(c["kind"]) == "line" else 0)
			sh0[0] = 1
			sh0[n - 1] = 1
			c["kind"] = "path"
			c["sharp"] = sh0
			c.erase("radii")
		var sh: PackedByteArray = c["sharp"]
		sh.resize(n)
		if on:
			var leave: Vector3 = axis if x == mine else -axis
			var length := k[0].distance_to(k[n - 1]) if n == 2 else k[e].distance_to(k[1 if e == 0 else n - 2])
			var tin: PackedVector3Array = c.get("tin", PackedVector3Array())
			var tout: PackedVector3Array = c.get("tout", PackedVector3Array())
			tin.resize(n)
			tout.resize(n)
			if e == 0:
				tout[0] = leave * length
			else:
				tin[n - 1] = -leave * length
			sh[e] = 2
			c["tin"] = tin
			c["tout"] = tout
		elif sh[e] == 2:
			sh[e] = 1
		c["sharp"] = sh
		curves[i] = c
	return true


## Every corner at `q` (model space) smooth by default: the edges ending there paired - the two carrying on
## straightest first (within 30 degrees of straight: a corner the shape turns at is kept), then the next two of the rest - each pair leaving the corner
## along one line (their ends there shaped by hand along it); an edge carrying on into none stays as it is. Its own
## Sharp vertex makes it a corner again. (No undo step of its own.) How many pairs.
func smooth_through(q: Vector3) -> int:
	var ends := []
	for i in curves.size():
		var c: Dictionary = curves[i]
		if bool(c.get("closed", false)) or not str(c["kind"]) in ["line", "path", "spline"]:
			continue
		var k: PackedVector3Array = c["ctrl"]
		var smp := sample(c)
		if smp.size() < 2:
			continue
		for e in [0, k.size() - 1]:
			if k[e].distance_to(q) < 1e-3:
				var d: Vector3 = (smp[1] - smp[0]) if e == 0 else (smp[smp.size() - 2] - smp[smp.size() - 1])
				ends.append([i, e, d.normalized()])
	var pairs := []
	for a in ends.size():
		for b in range(a + 1, ends.size()):
			var dd: float = (ends[a][2] as Vector3).dot(ends[b][2])
			if dd < -0.866:   # (carrying on - within 30 degrees of straight: a corner the shape turns at kept)
				pairs.append([dd, a, b])
	pairs.sort_custom(func(x, y): return x[0] < y[0])
	var taken := {}
	var n := 0
	for pr in pairs:
		if taken.has(pr[1]) or taken.has(pr[2]):
			continue
		taken[pr[1]] = true
		taken[pr[2]] = true
		if float(pr[0]) < -0.9995:
			continue   # (running on straight through it already: smooth as it is)
		_smooth_pair(ends[pr[1]], ends[pr[2]])
		n += 1
	return n


## Two edge ends at one corner ([curve, end index, the way it leaves]) made to leave it along one line - each end
## shaped by hand along it, as long a handle as the span it ends.
func _smooth_pair(mine: Array, pick: Array) -> void:
	var axis: Vector3 = ((mine[2] as Vector3) - (pick[2] as Vector3)).normalized()
	for x in [mine, pick]:
		var i: int = x[0]
		var e: int = x[1]
		var c: Dictionary = curves[i].duplicate(true)
		var k: PackedVector3Array = c["ctrl"]
		var n := k.size()
		if str(c["kind"]) != "path":
			var sh0 := PackedByteArray()
			sh0.resize(n)
			sh0.fill(1 if str(c["kind"]) == "line" else 0)
			sh0[0] = 1
			sh0[n - 1] = 1
			c["kind"] = "path"
			c["sharp"] = sh0
			c.erase("radii")
		var sh: PackedByteArray = c["sharp"]
		sh.resize(n)
		var leave: Vector3 = axis if x == mine else -axis
		var length := k[0].distance_to(k[n - 1]) if n == 2 else k[e].distance_to(k[1 if e == 0 else n - 2])
		var tin: PackedVector3Array = c.get("tin", PackedVector3Array())
		var tout: PackedVector3Array = c.get("tout", PackedVector3Array())
		tin.resize(n)
		tout.resize(n)
		if sh[e] == 2:
			# (shaped by hand already - a curve's own bend: only its way turned, its handle's length kept)
			var had: float = (tout[0] if e == 0 else tin[n - 1]).length()
			if had > 1e-6:
				length = had
		if e == 0:
			tout[0] = leave * length
		else:
			tin[n - 1] = -leave * length
		sh[e] = 2
		c["tin"] = tin
		c["tout"] = tout
		c["sharp"] = sh
		curves[i] = c


## Curve `c` as points (line, spline, path as they are; a circle or an arc as a path through points on it
## - drawn as the same exact arcs; a bezier as a path through points along it).
static func as_points(c: Dictionary) -> Dictionary:
	var e := c.duplicate(true)
	var k: PackedVector3Array = c["ctrl"]
	match str(c["kind"]):
		"line", "spline", "path":
			return e
		"circle":
			if k.size() < 2:
				return {}
			var n := (c.get("n", Vector3.UP) as Vector3).normalized()
			var r0 := k[1] - k[0]
			var s := sample(c)
			var turn := 1.0   # (the way it's drawn round)
			if s.size() > 2 and s[1].distance_to(k[0] + r0.rotated(n, TAU / 64.0)) > s[1].distance_to(k[0] + r0.rotated(n, -TAU / 64.0)):
				turn = -1.0
			var pts := PackedVector3Array()
			for j in 8:
				pts.append(k[0] + r0.rotated(n, turn * TAU * j / 8.0))   # (from its start round, as it's drawn)
			e["kind"] = "path"
			e["ctrl"] = pts
			e["closed"] = true
			e["sharp"] = PackedByteArray([1, 0, 0, 0, 1, 0, 0, 0])   # (two halves, each one exact arc)
		"arc":
			if k.size() < 3:
				return {}
			e["kind"] = "path"
			e["ctrl"] = PackedVector3Array([k[0], k[1], k[2]])   # (start, a point on it, end - in order)
			e["closed"] = false
			e["sharp"] = PackedByteArray([0, 0, 0])
		"bezier":
			var s := sample(c)
			var pts := PackedVector3Array()
			for j in 9:
				pts.append(s[int(round(j * (s.size() - 1) / 8.0))])
			e["kind"] = "path"
			e["ctrl"] = pts
			e["closed"] = false
			e["sharp"] = PackedByteArray()
			e["sharp"].resize(pts.size())
		_:
			return {}
	e.erase("radii")
	return e


## Where the view turns round (world space; INF - nothing picked here): the curve point last pressed
## (while its curve is still picked), else the middle of the picked curves.
func selection_centre() -> Vector3:
	if ed == null or ed.model == null or sel.is_empty():
		return Vector3.INF
	var own := owner_xfs()
	var lh: Array = get_meta("last_handle", [])
	if lh.size() == 2 and int(lh[0]) in sel and int(lh[0]) < curves.size():
		var k: PackedVector3Array = curves[int(lh[0])]["ctrl"]
		if int(lh[1]) < k.size():
			return _mx() * (cx(curves[int(lh[0])], own) * k[int(lh[1])])
	var box := AABB()
	var first := true
	for i in sel:
		if int(i) >= curves.size():
			continue
		var x := cx(curves[int(i)], own)
		for q in sample(curves[int(i)]):
			var w := _mx() * (x * q)
			box = AABB(w, Vector3.ZERO) if first else box.expand(w)
			first = false
	return box.get_center() if not first else Vector3.INF


## A selected curve's control point under `at`: [curve, point] ([] - none).
func pick_handle(at: Vector2) -> Array:
	var own := owner_xfs()
	var lk := _locked_ids()
	for i in sel:
		if lk.has(int(curves[i].get("id", -1))):
			continue
		var k: PackedVector3Array = curves[i]["ctrl"]
		var x := cx(curves[i], own)
		for j in k.size():
			if _screen(x * k[j]).distance_to(at) < HANDLE_PX:
				return [i, j]
	return []


func select(i: int, add := false) -> void:
	if i >= 0 and i < curves.size() and _locked_ids().has(int(curves[i].get("id", -1))):
		return   # (an edge of a solid that can't be picked: left as it is)
	if not add:
		sel = _kept_sel()
		remove_meta("last_handle")
		set_meta("points", [])
		set_meta("patch", {})
		set_meta("solid", 0)
		set_meta("group_pick", 0)
	if i >= 0:
		if i in sel:
			if add:
				sel.erase(i)
		else:
			sel.append(i)
		_finer_for_edit(_edges_part_of(int(curves[i].get("id", -1))))
	_refresh_panel()
	_sync_pick_overlay()   # (a picked solid's or patch's shading gone at once)
	layer.queue_redraw()


## The curves as lines in the 3D view (shaders/curve_line.gdshader): each sampled curve a strip of screen-
## wide quads, picked ones amber and wider, with a dark rim - drawn with the scene, so solids hide what's
## behind them (the GPU's depth, not a ray a point). Kept beside the model (never saved); made again only
## when the curves, the picks or the solids' places change - turning the view costs nothing.
const LINE_CHUNK := 96
