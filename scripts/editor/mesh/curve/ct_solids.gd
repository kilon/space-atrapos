@abstract
extends "res://scripts/editor/mesh/curve/ct_base.gd"
## CurveTools 2/11 - solids made from curves (extrude, revolve, loft, sweep, pipe, fill; booleans of curves) and the
## curves kept with the model (<model>.curves.json).
## CurveTools is one class in a chain of files, each extending the one before (scripts/editor/mesh/curve/):
## ct_base < ct_solids < ct_ecurve < ct_bake < ct_pick < ct_input < ct_ops < ct_mesh_ops < ct_view < ct_panel
## < curve_tools.gd - the class the editor makes and calls. A function may call any in its own file or below;
## one defined higher up but called lower down is declared @abstract at the end of ct_base.

## The 2D boolean of closed curves on one plane (static: tests call it): new closed line curves -
## outlines, and holes (wound the other way) where one's left inside another. [] - not on one plane,
## or nothing left.
static func curve_bool(cs: Array, op: String, ops := []) -> Array:
	if cs.size() < 2:
		return []
	# (worked out on the first curve's plane: the others projected onto it along its normal - on a
	# parallel plane, lifted or lowered, they land as they are; at an angle, as seen square-on from it;
	# edge-on, they'd be a line: left out - projectable() says which)
	var n: Vector3 = (cs[0].get("n", Vector3.UP) as Vector3).normalized()
	var o: Vector3 = (cs[0]["ctrl"] as PackedVector3Array)[0]
	var u := _any_perp(n)
	var v := n.cross(u)
	var polys := []
	var used := []
	for ci in cs.size():
		var c: Dictionary = cs[ci]
		var f := PackedVector2Array()
		for q in sample(c):
			f.append(Vector2((q - o).dot(u), (q - o).dot(v)))
		if ci > 0 and not projectable(c, n):
			continue
		polys.append(f)
		used.append(_flat_copy(c, n, o) if _parallel(c, n) else {})
	if polys.size() < 2:
		return []
	var outers: Array = [polys[0]]
	var holes: Array = []
	for k in range(1, polys.size()):
		var p: PackedVector2Array = polys[k]
		var next := []
		match (str(ops[k]) if k < ops.size() else op):
			"union":
				var merged := p
				for ol: PackedVector2Array in outers:
					var r := Geometry2D.merge_polygons(ol, merged)
					var outs := r.filter(func(q): return not Geometry2D.is_polygon_clockwise(q))
					if outs.size() == 1:
						merged = outs[0]
						holes.append_array(r.filter(func(q): return Geometry2D.is_polygon_clockwise(q)))
					else:
						next.append(ol)   # (apart: kept as it is)
				next.append(merged)
			"subtract":
				for ol: PackedVector2Array in outers:
					for q in Geometry2D.clip_polygons(ol, p):
						(holes if Geometry2D.is_polygon_clockwise(q) else next).append(q)
			"intersect":
				for ol: PackedVector2Array in outers:
					for q in Geometry2D.intersect_polygons(ol, p):
						if not Geometry2D.is_polygon_clockwise(q):
							next.append(q)
		outers = next
	var out := []
	for f: PackedVector2Array in outers + holes:
		# (one of the curves come through whole - a hole inside, an outline untouched: that curve
		# itself, as it was - a circle stays a circle)
		var same := _same_curve(f, polys, used)
		if not same.is_empty():
			out.append(same)
			continue
		var c := fit_path(_tidy(f))
		if c.is_empty():
			continue
		var k3 := PackedVector3Array()
		for q: Vector2 in c["pts"]:
			k3.append(o + u * q.x + v * q.y)
		var e := {"kind": "path" if c["curved"] else "line", "ctrl": k3, "closed": true, "n": n}
		if c["curved"]:
			e["sharp"] = c["sharp"]
		out.append(e)
	return out


## The curve of `cs` whose outline `f` is (its 2D outline in `polys`: the same area, every point of
## `f` on it) - a copy of it ({} - none).
static func _same_curve(f: PackedVector2Array, polys: Array, cs: Array) -> Dictionary:
	var af := absf(_area2(f))
	for i in polys.size():
		var pf: PackedVector2Array = polys[i]
		var ap := absf(_area2(pf))
		if absf(af - ap) > maxf(ap, 1e-9) * 1e-3:
			continue
		var on := true
		for q in f:
			var best := INF
			for k in pf.size():
				best = minf(best, Geometry2D.get_closest_point_to_segment(q, pf[k], pf[(k + 1) % pf.size()]).distance_squared_to(q))
			if best > 1e-8:
				on = false
				break
		if on and not (cs[i] as Dictionary).is_empty():
			return (cs[i] as Dictionary).duplicate(true)
	return {}


## `c` on a plane parallel to the one facing `n` through `o`: its points brought onto that plane (it
## keeps its shape - a lifted circle lands as the same circle).
static func _flat_copy(c: Dictionary, n: Vector3, o: Vector3) -> Dictionary:
	var out := c.duplicate(true)
	var k: PackedVector3Array = (c["ctrl"] as PackedVector3Array).duplicate()
	for j in k.size():
		k[j] -= n * (k[j] - o).dot(n)
	out["ctrl"] = k
	out["n"] = n if (c.get("n", Vector3.UP) as Vector3).dot(n) >= 0.0 else -n
	return out


static func _parallel(c: Dictionary, n: Vector3) -> bool:
	return absf((c.get("n", Vector3.UP) as Vector3).normalized().dot(n)) > 0.999


## `c` seen along `n` still has an area (it isn't standing edge-on to the plane).
static func projectable(c: Dictionary, n: Vector3) -> bool:
	var u := _any_perp(n)
	var v := n.cross(u)
	var f := PackedVector2Array()
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for q in sample(c):
		var p := Vector2(q.dot(u), q.dot(v))
		f.append(p)
		lo = lo.min(p)
		hi = hi.max(p)
	var size := maxf((hi - lo).length(), 1e-9)
	return absf(_area2(f)) > size * size * 1e-3


static func _area2(f: PackedVector2Array) -> float:
	var a := 0.0
	for i in f.size():
		a += f[i].cross(f[(i + 1) % f.size()])
	return a * 0.5


## A dense closed outline (from a boolean) as few points as keep its shape: its corners (a turn over
## 25°) and the ends of its straight sides kept and marked sharp; along a curved stretch a point each
## ~40° of turning (the path's spline runs smooth through them). {pts, sharp, curved} ({} - too small).
static func fit_path(f: PackedVector2Array) -> Dictionary:
	var m := f.size()
	if m < 3:
		return {}
	var turn := PackedFloat32Array()
	for i in m:
		var a := f[(i - 1 + m) % m]
		var b := f[i]
		var c := f[(i + 1) % m]
		turn.append((b - a).angle_to(c - b))
	# straight sides: corner to corner, or far longer than the sides beside it (a curve's sides are
	# about as long as their neighbours, however big it is), or barely turning at either end
	var lens := PackedFloat32Array()
	for i in m:
		lens.append(f[i].distance_to(f[(i + 1) % m]))
	var corner := deg_to_rad(25.0)
	var straight := PackedByteArray()
	for i in m:
		var j := (i + 1) % m
		var ends_corners := absf(turn[i]) > corner and absf(turn[j]) > corner
		# (compared with the sides it joins smoothly - not across a corner, where a boolean leaves slivers)
		var near := 0.0
		if absf(turn[i]) <= corner:
			near = maxf(near, lens[(i - 1 + m) % m])
		if absf(turn[j]) <= corner:
			near = maxf(near, lens[j])
		var longer := near > 0.0 and lens[i] > 3.0 * near
		var flat := absf(turn[i]) < deg_to_rad(1.0) and absf(turn[j]) < deg_to_rad(1.0)
		straight.append(1 if ends_corners or longer or flat else 0)
	var keep := PackedByteArray()
	keep.resize(m)
	var sharp := PackedByteArray()
	sharp.resize(m)
	var curved := false
	for i in m:
		var prev_straight := straight[(i - 1 + m) % m] == 1
		var next_straight := straight[i] == 1
		if absf(turn[i]) > deg_to_rad(25.0) or prev_straight != next_straight or (prev_straight and next_straight and absf(turn[i]) > deg_to_rad(1.0)):
			keep[i] = 1
			sharp[i] = 1
		if not next_straight:
			curved = true
	# each curved stretch (between two corners - or the whole loop if it has none) gets points spread
	# evenly along its turning: a point per ~35°, at least one in its middle (a short arc needs it to
	# stay round)
	var corners := PackedInt32Array()
	for i in m:
		if sharp[i] == 1:
			corners.append(i)
	if corners.is_empty():
		corners.append(0)
		keep[0] = 1
	for ci in corners.size():
		var a := corners[ci]
		var b := corners[(ci + 1) % corners.size()]
		var span := (b - a + m) % m
		if span == 0:
			span = m   # (one corner: the whole loop)
		if span < 2 or straight[a] == 1:
			continue
		# the turning so far at each point inside the stretch
		var cum := PackedFloat32Array()
		var tot := 0.0
		for t in range(1, span):
			tot += absf(turn[(a + t) % m])
			cum.append(tot)
		tot += absf(turn[b]) * 0.0
		var whole := tot + 1e-9
		var parts := maxi(2, int(ceil(whole / deg_to_rad(35.0))))
		# (a stretch on one circle - an arc of a circle the boolean cut: its two ends and its middle are
		# enough, the path draws it as that exact arc)
		var run := PackedVector3Array()
		for t in span + 1:
			var q := f[(a + t) % m]
			run.append(Vector3(q.x, q.y, 0.0))
		if not _arc_run(run).is_empty():
			parts = 2
		for j in range(1, parts):
			var want := whole * j / parts
			var best := 0
			for t in cum.size():
				if absf(cum[t] - want) < absf(cum[best] - want):
					best = t
			keep[(a + 1 + best) % m] = 1
	var pts := PackedVector2Array()
	var sh := PackedByteArray()
	for i in m:
		if keep[i] == 1:
			pts.append(f[i])
			sh.append(sharp[i])
	if pts.size() < 3:
		return {}
	return {"pts": pts, "sharp": sh, "curved": curved}


## A polygon without repeated points or points on a straight line between their neighbours.
static func _tidy(f: PackedVector2Array) -> PackedVector2Array:
	# (points nearly on top of each other - an offset's or a clip's pairs, a fraction of a millimetre
	# apart - made one: each would read as a corner)
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for q in f:
		lo = lo.min(q)
		hi = hi.max(q)
	var tol := maxf(1e-6, (hi - lo).length() * 2e-3)
	var merged := PackedVector2Array()
	for q in f:
		if merged.is_empty() or q.distance_to(merged[merged.size() - 1]) >= tol:
			merged.append(q)
	while merged.size() > 3 and merged[0].distance_to(merged[merged.size() - 1]) < tol:
		merged.remove_at(merged.size() - 1)
	f = merged
	var out := PackedVector2Array()
	var m := f.size()
	for i in m:
		var a := f[(i - 1 + m) % m]
		var b := f[i]
		var c := f[(i + 1) % m]
		if b.distance_to(a) < 1e-6:
			continue
		if absf((b - a).normalized().cross((c - b).normalized())) < 1e-4 and (b - a).dot(c - b) > 0.0:
			continue
		out.append(b)
	return out


# --- solids from curves ----------------------------------------------------------------------

## The solid `kind` makes of the selected curves with value `v` (null: it can't).
func _solid(kind: String, v: float) -> ArrayMesh:
	return solid_of(spec_of(kind, v))


## The recipe for solid `kind` of the selected curves: {kind, ids, value, segs, axis}.
func spec_of(kind: String, v: float) -> Dictionary:
	var ids := []
	var axis := -1
	for i in sel:
		var c: Dictionary = curves[i]
		# (a revolve's axis: a straight two-point line picked with the profile)
		if kind == "revolve" and axis < 0 and sel.size() > 1 and str(c["kind"]) == "line" and (c["ctrl"] as PackedVector3Array).size() == 2:
			axis = int(c.get("id", -1))
			continue
		ids.append(int(c.get("id", -1)))
	return {"kind": kind, "ids": ids, "value": v, "segs": segs, "axis": axis}


## The mesh recipe `spec` makes of the curves as they are now (null: it can't - a curve gone...). `p`: the
## part it's for (a baked solid inside a boolean is moved with its edges through that part's cache).
func solid_of(spec: Dictionary, p: MeshInstance3D = null) -> ArrayMesh:
	if str(spec.get("kind", "")) == "edges":
		if p == null and ed and ed.model:
			for q: MeshInstance3D in ed.parts():
				if _holds_spec(q.get_meta("curve_solid", {}), int(spec.get("net", 0))):
					p = q
		return edge_solid(p, spec) if p else null
	if str(spec.get("kind", "")) == "bool":
		# (a live boolean: both solids made from their curves, then A op B - B where it was in A)
		var ma := solid_of(spec.get("a", {}), p)
		var mb := solid_of(spec.get("b", {}), p)
		if ma == null or mb == null:
			return null
		var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
		var r: Dictionary = MB.run(ma, mb, xf_of(spec.get("b_xf", [])), str(spec.get("op", "difference")))
		var ms: Array = r.get("meshes", [])
		return auto_smooth(ms[ms.size() - 1]) if str(r.get("error", "")) == "" and not ms.is_empty() else null
	var cs := curves_of(spec.get("ids", []))
	if cs.is_empty():
		return null
	var v := float(spec.get("value", 0.0))
	if str(spec.get("kind", "")) == "baked":
		return edge_mesh(spec) if spec.has("pieces") else baked_mesh(spec, cs)
	if str(spec.get("kind", "")) == "extrude":
		return _extrude_step(spec, cs, v)
	if str(spec.get("kind", "")) == "fill" and spec.get("roles") is Dictionary and cs.size() >= 2:
		cs = combined(cs, spec["roles"])
		if cs.is_empty():
			return null
	match str(spec.get("kind", "")):
		"revolve":
			var ax := curve_by_id(int(spec.get("axis", -1)))
			var axis: Array
			if not ax.is_empty() and (ax["ctrl"] as PackedVector3Array).size() >= 2:
				var k: PackedVector3Array = ax["ctrl"]
				axis = [k[0], (k[k.size() - 1] - k[0]).normalized(), -1]
			else:
				axis = default_axis(cs[0])
			return revolve_mesh(cs, deg_to_rad(v), int(spec.get("segs", segs)), axis)
		"pipe": return pipe_mesh(cs, v, 16)
		"loft": return loft_mesh(cs)
		"sweep": return sweep_mesh(cs[0], cs[1]) if cs.size() >= 2 else null
		"fill": return fill_mesh(cs)
	return null


## A baked solid made from its edges: each piece (pieces: [{role: add|cut, loops: [[bottom id, top id],
## ...]}] - the first loop its outline, the others holes in it) the solid between its bottom and top
## edge curves - walls from each point of the bottom edge to the same point of the top one, the ends
## filled; the adds joined, the cuts (made a hair longer each way: they cut cleanly through the faces
## they open from) taken out. Move a point of an edge and only that edge moves.
func edge_mesh(spec: Dictionary) -> ArrayMesh:
	var adds := []
	var cuts := []
	for pc: Dictionary in spec.get("pieces", []):
		var loops := []
		for pair in pc.get("loops", []):
			var b := curve_by_id(int(pair[0]))
			var t := curve_by_id(int(pair[1]))
			if b.is_empty() or t.is_empty():
				return null
			loops.append([b, t])
		var m := loft_piece(loops, 1e-3 if str(pc.get("role", "add")) == "cut" else 0.0)
		if m:
			(cuts if str(pc.get("role", "add")) == "cut" else adds).append(m)
	if adds.is_empty():
		return null
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	var m: ArrayMesh = adds[0]
	for i in range(1, adds.size()):
		var r: Dictionary = MB.run(m, adds[i], Transform3D(), "union")
		var ms: Array = r.get("meshes", [])
		if str(r.get("error", "")) == "" and not ms.is_empty():
			m = ms[ms.size() - 1]
	for k in cuts:
		var r: Dictionary = MB.run(m, k, Transform3D(), "difference")
		var ms: Array = r.get("meshes", [])
		if str(r.get("error", "")) == "" and not ms.is_empty():
			m = ms[ms.size() - 1]
	return auto_smooth(m) if adds.size() > 1 or not cuts.is_empty() else m


## The solid between edge loops: loops [[bottom curve, top curve]...] (the first the outline, the rest
## holes); `ext`: each end pushed out that much further (a cutter's).
static func loft_piece(loops: Array, ext := 0.0) -> ArrayMesh:
	if loops.is_empty():
		return null
	var b := Shapes.B.new()
	var rings := []   # [bottom points, top points] each loop, matched point for point
	for L in loops:
		var sb := sample(L[0])
		var st := sample(L[1])
		if sb.size() < 3 or st.size() < 3:
			return null
		var m := maxi(sb.size(), st.size())
		if sb.size() != m:
			sb = _resample_loop(sb, m)
		if st.size() != m:
			st = _resample_loop(st, m)
		rings.append([sb, _matched(sb, st, (L[0].get("n", Vector3.UP) as Vector3).normalized())])
	var up := (_middle(rings[0][1]) - _middle(rings[0][0]))
	var n: Vector3 = (loops[0][0].get("n", Vector3.UP) as Vector3).normalized()
	if up.dot(n) < 0.0:
		n = -n
	if ext > 0.0:
		for r in rings:
			var lb: PackedVector3Array = r[0]
			var lt: PackedVector3Array = r[1]
			for i in lb.size():
				lb[i] -= n * ext
				lt[i] += n * ext
			r[0] = lb
			r[1] = lt
	var outer_b: PackedVector3Array
	var outer_t: PackedVector3Array
	var holes_b := []
	var holes_t := []
	for li in rings.size():
		var sb: PackedVector3Array = rings[li][0]
		var st: PackedVector3Array = rings[li][1]
		var hole := li > 0
		if (_winding(sb, n) < 0.0) != hole:   # (the outline turning left about up, its holes right: walls face out)
			sb.reverse()
			st.reverse()
		var P := []
		for i in sb.size():
			P.append(PackedVector3Array([sb[i], st[i]]))
		P.append(P[0])
		b.sheet(P, _creases(sb, true), PackedInt32Array(), true)
		if hole:
			holes_b.append(sb)
			holes_t.append(st)
		else:
			outer_b = sb
			outer_t = st
	var u := (outer_b[1] - outer_b[0]).normalized()
	cap(b, keyhole(outer_b, holes_b), -n, u)
	cap(b, keyhole(outer_t, holes_t), n, u)
	return _commit(b, true)


## Top loop `st` matched to bottom loop `sb` point for point: going round the same way, starting where
## it lines up best (each wall runs straight up, not twisted - however the two curves were drawn).
static func _matched(sb: PackedVector3Array, st: PackedVector3Array, n: Vector3) -> PackedVector3Array:
	var out := st.duplicate()
	if (_winding(sb, n) < 0.0) != (_winding(out, n) < 0.0):
		out.reverse()
	var m := out.size()
	var cb := _middle(sb)
	var ct := _middle(out)
	var best := 0
	var best_d := INF
	for off in m:
		var d := 0.0
		for i in m:
			var a := sb[i] - cb
			var b := out[(i + off) % m] - ct
			d += (a - n * a.dot(n)).distance_squared_to(b - n * b.dot(n))
			if d >= best_d:
				break
		if d < best_d:
			best_d = d
			best = off
	var r := PackedVector3Array()
	for i in m:
		r.append(out[(i + best) % m])
	return r


## A closed loop of points resampled to `m` points spread evenly along it.
static func _resample_loop(s: PackedVector3Array, m: int) -> PackedVector3Array:
	var lens := PackedFloat32Array([0.0])
	for i in s.size():
		lens.append(lens[i] + s[i].distance_to(s[(i + 1) % s.size()]))
	var total := lens[lens.size() - 1]
	var out := PackedVector3Array()
	var k := 0
	for j in m:
		var d := total * j / m
		while k < s.size() - 1 and lens[k + 1] < d:
			k += 1
		var w := (d - lens[k]) / maxf(lens[k + 1] - lens[k], 1e-9)
		out.append(s[k].lerp(s[(k + 1) % s.size()], w))
	return out


## A baked solid's mesh: its curves at their levels (each curve's plane up its height; outlines
## adding, holes - "cut" - taking away), the levels stacked: each level's walls, and its floor and
## roof only where the level below / above doesn't cover it - one closed solid, no booleans.
static func baked_mesh(spec: Dictionary, cs: Array) -> ArrayMesh:
	if cs.is_empty():
		return null
	var n: Vector3 = (cs[0].get("n", Vector3.UP) as Vector3).normalized()
	var u := _any_perp(n)
	var v := n.cross(u)
	var roles: Dictionary = spec.get("roles", {}) if spec.get("roles") is Dictionary else {}
	var per: Dictionary = spec.get("per", {}) if spec.get("per") is Dictionary else {}
	var prs := []   # each curve: its outline, the heights it spans, adds or cuts
	for c: Dictionary in cs:
		var s := sample(c)
		if s.size() < 3 or not c.get("closed", false):
			continue
		var f := PackedVector2Array()
		var off := PackedFloat32Array()   # (each point's height off the curve's plane - a point lifted or lowered)
		var s0 := _plane_height(s, n)
		for q in s:
			f.append(Vector2(q.dot(u), q.dot(v)))
			off.append(q.dot(n) - s0)
		if Geometry2D.is_polygon_clockwise(f):
			f.reverse()
			off.reverse()
		var id := str(int(c.get("id", -1)))
		var h := float((per.get(id, {}) as Dictionary).get("value", spec.get("value", 0.0)))
		if absf(h) < 1e-6:
			continue
		prs.append({"f": f, "off": off, "lo": minf(s0, s0 + h), "hi": maxf(s0, s0 + h), "cut": str(roles.get(id, "add")) == "cut"})
	# the levels: between each two heights where one starts or ends (the same curves at work: one level)
	var hs := []
	for pr: Dictionary in prs:
		for t in [pr["lo"], pr["hi"]]:
			if not hs.any(func(q): return absf(q - t) < 1e-6):
				hs.append(t)
	hs.sort()
	var levels := []
	for i in range(hs.size() - 1):
		var mid := (float(hs[i]) + float(hs[i + 1])) * 0.5
		var key := []
		for k in prs.size():
			if prs[k]["lo"] < mid and mid < prs[k]["hi"]:
				key.append(k)
		if not levels.is_empty() and levels.back()["key"] == key:
			levels.back()["hi"] = hs[i + 1]
			continue
		levels.append({"lo": hs[i], "hi": hs[i + 1], "key": key})
	for L: Dictionary in levels:
		var adds := []
		var cuts := []
		for k in L["key"]:
			(cuts if prs[k]["cut"] else adds).append({"o": prs[k]["f"], "h": []})
		L["r"] = _rs_sub(_rs_union([], adds), cuts)
	levels = levels.filter(func(L): return not (L["r"] as Array).is_empty())
	var b := Shapes.B.new()
	var to3 := func(f: PackedVector2Array, t: float) -> PackedVector3Array:
		var o := PackedVector3Array()
		for q in f:
			o.append(u * q.x + v * q.y + n * t)
		return o
	for i in levels.size():
		var L: Dictionary = levels[i]
		var lo: float = L["lo"]
		var hi: float = L["hi"]
		var h := hi - lo
		for r: Dictionary in L["r"]:   # (walls: the outline facing out, its holes in)
			var loops: Array = [[to3.call(r["o"], lo), false]]
			for hl in r["h"]:
				loops.append([to3.call(hl, lo), true])
			for lp in loops:
				var loop: PackedVector3Array = lp[0]
				if (_winding(loop, n) < 0.0) != bool(lp[1]):
					loop.reverse()
				var P := []
				for q in loop:
					P.append(PackedVector3Array([q, q + n * h]))
				P.append(P[0])
				b.sheet(P, _creases(loop, true), PackedInt32Array(), true)
		var below: Array = levels[i - 1]["r"] if i > 0 and absf(float(levels[i - 1]["hi"]) - lo) < 1e-5 else []
		var above: Array = levels[i + 1]["r"] if i + 1 < levels.size() and absf(float(levels[i + 1]["lo"]) - hi) < 1e-5 else []
		for side in [[_rs_sub(L["r"], below), lo, -n], [_rs_sub(L["r"], above), hi, n]]:
			for r: Dictionary in side[0]:
				var outer: PackedVector3Array = to3.call(r["o"], side[1])
				if _winding(outer, n) < 0.0:
					outer.reverse()
				var holes := []
				for hl in r["h"]:
					var h3: PackedVector3Array = to3.call(hl, side[1])
					if _winding(h3, n) > 0.0:
						h3.reverse()
					holes.append(h3)
				cap(b, keyhole(outer, holes), side[2], u)
	var m := _commit(b, true)
	var lifted := false
	for pr: Dictionary in prs:
		for o in (pr["off"] as PackedFloat32Array):
			if absf(o) > 1e-6:
				lifted = true
	return _lifted(m, prs, n, u, v) if m != null and lifted else m


## The curve's height on its plane (most of its points': one point lifted doesn't move the plane).
static func _plane_height(s: PackedVector3Array, n: Vector3) -> float:
	var hs := []
	for q in s:
		hs.append(q.dot(n))
	hs.sort()
	return hs[hs.size() / 2]


## A baked solid's mesh with its curves' lifted points: every point of it on a curve's edge (in the
## heights that curve's extrusion spans) moved up / down as much as the curve is there - its walls
## follow the point, the faces beside it tilt to meet it. Shaded again.
static func _lifted(m: ArrayMesh, prs: Array, n: Vector3, u: Vector3, v: Vector3) -> ArrayMesh:
	var a: Array = m.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in vs.size():
		var q := vs[i]
		var p2 := Vector2(q.dot(u), q.dot(v))
		var t := q.dot(n)
		var best := 1e-4
		var lift := 0.0
		for pr: Dictionary in prs:
			if t < float(pr["lo"]) - 1e-5 or t > float(pr["hi"]) + 1e-5:
				continue
			var f: PackedVector2Array = pr["f"]
			var off: PackedFloat32Array = pr["off"]
			for k in f.size():
				var a2 := f[k]
				var b2 := f[(k + 1) % f.size()]
				var c2 := Geometry2D.get_closest_point_to_segment(p2, a2, b2)
				var d := c2.distance_to(p2)
				if d < best:
					best = d
					var w := c2.distance_to(a2) / maxf(a2.distance_to(b2), 1e-9)
					lift = lerpf(off[k], off[(k + 1) % f.size()], w)
		if lift != 0.0:
			vs[i] = q + n * lift
	a[Mesh.ARRAY_VERTEX] = vs
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	out.surface_set_material(0, m.surface_get_material(0))
	return auto_smooth(out)


## Curves `cs` combined by their roles (curve id -> "add" / "cut"; add if not given) into the outlines
## (and holes) they make together: the added ones joined, the cut ones taken away - on the first added
## one's plane. (An extrusion or fill with roles: one clean solid, made again from them live.)
static func combined(cs: Array, roles: Dictionary) -> Array:
	var adds := []
	var cuts := []
	for c in cs:
		if str(roles.get(str(int(c.get("id", -1))), "add")) == "cut":
			cuts.append(c)
		else:
			adds.append(c)
	if adds.is_empty():
		return []
	if adds.size() == 1 and cuts.is_empty():
		return adds
	var ops := ["union"]
	for i in range(1, adds.size()):
		ops.append("union")
	for i in cuts.size():
		ops.append("subtract")
	return curve_bool(adds + cuts, "union", ops)


## An extrusion step: the curves sharing its height combined by their roles (in 2D) and extruded; each
## curve with a height of its own ("per": {id: {value, both}}) extruded alone and joined to it / cut from
## it (a 3D boolean, made again live) - a cut curve can be a shallow pocket or go right through.
func _extrude_step(spec: Dictionary, cs: Array, v: float) -> ArrayMesh:
	var roles: Dictionary = spec.get("roles", {}) if spec.get("roles") is Dictionary else {}
	var per: Dictionary = spec.get("per", {}) if spec.get("per") is Dictionary else {}
	var both := bool(spec.get("both", false))
	if per.is_empty():
		# (one height for all: worked out in 2D - the cleanest solid)
		var flat := combined(cs, roles) if not roles.is_empty() and cs.size() >= 2 else cs
		return _ext(flat, v, both) if not flat.is_empty() else null
	# Heights of their own: everything that adds first, then everything that cuts - in that order,
	# whatever height each has (an added curve never fills a cut back in).
	var add_same := []
	var cut_same := []
	var add_own := []
	var cut_own := []
	for c in cs:
		var id := str(int(c.get("id", -1)))
		var cut := str(roles.get(id, "add")) == "cut"
		if per.has(id):
			(cut_own if cut else add_own).append(c)
		else:
			(cut_same if cut else add_same).append(c)
	var adds := []   # meshes
	if not add_same.is_empty():
		adds.append(_ext(_joined(add_same), v, both))
	for c in add_own:
		var o: Dictionary = per[str(int(c.get("id", -1)))]
		adds.append(_ext([c], float(o.get("value", v)), bool(o.get("both", both))))
	var cuts := []
	if not cut_same.is_empty():
		cuts.append(_ext(_joined(cut_same), v, both))
	for c in cut_own:
		var o: Dictionary = per[str(int(c.get("id", -1)))]
		cuts.append(_ext([c], float(o.get("value", v)), bool(o.get("both", both))))
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	var m: ArrayMesh = null
	for a in adds:
		if a == null:
			continue
		if m == null:
			m = a
			continue
		var r: Dictionary = MB.run(m, a, Transform3D(), "union")
		var ms: Array = r.get("meshes", [])
		if str(r.get("error", "")) == "" and not ms.is_empty():
			m = ms[ms.size() - 1]
	if m == null:
		return null
	for k in cuts:
		if k == null:
			continue
		var r: Dictionary = MB.run(m, k, Transform3D(), "difference")
		var ms: Array = r.get("meshes", [])
		if str(r.get("error", "")) == "" and not ms.is_empty():
			m = ms[ms.size() - 1]
	return auto_smooth(m) if (adds.size() > 1 or not cuts.is_empty()) else m


## Curves joined into the outlines they make together (overlapping ones as one, so their extrusion is a
## clean solid); one curve as it is.
static func _joined(cs: Array) -> Array:
	if cs.size() < 2:
		return cs
	var j := combined(cs, {})
	return j if not j.is_empty() else cs


## A boolean's mesh shaded again (its faces come out lit flat - a round wall faceted): faces meeting at
## under `deg` share their normals (smooth), sharper edges stay crisp. Each surface kept (its material).
static func auto_smooth(m: ArrayMesh, deg := 35.0) -> ArrayMesh:
	if m == null:
		return null
	var lim := cos(deg_to_rad(deg))
	var out := ArrayMesh.new()
	for si in m.get_surface_count():
		var a: Array = m.surface_get_arrays(si)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var tn := PackedVector3Array()   # each triangle's normal
		var ang := PackedFloat32Array()   # each triangle's angle at each corner
		var at := {}   # position -> its triangles' corners (triangle * 3 + corner)
		for t in range(0, ix.size(), 3):
			var p0 := v[ix[t]]
			var p1 := v[ix[t + 1]]
			var p2 := v[ix[t + 2]]
			tn.append((p2 - p0).cross(p1 - p0).normalized())   # (Godot's clockwise fronts: this points out)
			var ps := [p0, p1, p2]
			for k in 3:
				var e1: Vector3 = ps[(k + 1) % 3] - ps[k]
				var e2: Vector3 = ps[(k + 2) % 3] - ps[k]
				ang.append(e1.angle_to(e2) if e1.length() > 1e-12 and e2.length() > 1e-12 else 0.0)
				var key := Vector3i((v[ix[t + k]] * 1e5).round())
				if not at.has(key):
					at[key] = PackedInt32Array()
				(at[key] as PackedInt32Array).append(t + k)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in range(0, ix.size(), 3):
			var own := tn[t / 3]
			for k in 3:
				var key := Vector3i((v[ix[t + k]] * 1e5).round())
				var n := Vector3.ZERO
				for o in (at[key] as PackedInt32Array):
					# (each face at this point counted by its angle there - a long thin sliver, its
					# corner a sliver of an angle, hardly at all - if it's near enough this face)
					var fo := tn[o / 3]
					if fo.dot(own) >= lim:
						n += fo * ang[o]
				st.set_normal(n.normalized() if n.length() > 1e-12 else own)
				if not uv.is_empty():
					st.set_uv(uv[ix[t + k]])
				st.add_vertex(v[ix[t + k]])
		st.index()
		if not uv.is_empty():
			st.generate_tangents()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
		out.surface_set_material(out.get_surface_count() - 1, m.surface_get_material(si))
	return out


## Curves extruded `v` (both ways: half each side of their plane).
static func _ext(cs: Array, v: float, both: bool) -> ArrayMesh:
	if both:
		var mid := []
		for c in cs:
			var n: Vector3 = (c.get("n", Vector3.UP) as Vector3).normalized()
			mid.append(baked(c, Transform3D(Basis(), -n * v * 0.5)))
		return extrude_mesh(mid, v)
	return extrude_mesh(cs, v)


## The axis a profile revolves about with no axis line picked: the model's Y through the origin -
## or, for a curve drawn flat on the ground, the X line at its height.
static func default_axis(c: Dictionary) -> Array:
	var n: Vector3 = c.get("n", Vector3.UP)
	if absf(n.normalized().dot(Vector3.UP)) > 0.9:
		var k0: Vector3 = (c["ctrl"] as PackedVector3Array)[0]
		return [Vector3(0, k0.y, 0), Vector3.RIGHT, -1]
	return [Vector3.ZERO, Vector3.UP, -1]


## What a solid's mesh is made from, as text (the same text: no need to make it again).
## A recipe (a boolean's sides too) holding the baked solid whose net is `net`.
static func _holds_spec(spec: Dictionary, net: int) -> bool:
	if str(spec.get("kind", "")) == "bool":
		return _holds_spec(spec.get("a", {}), net) or _holds_spec(spec.get("b", {}), net)
	return str(spec.get("kind", "")) == "edges" and int(spec.get("net", 0)) == net


func _solid_key(spec: Dictionary) -> String:
	if str(spec.get("kind", "")) == "bool":
		# (a live boolean: each side's own key - a baked side by its brief, not its whole mesh)
		return "bool %s %s %s %s" % [str(spec.get("op", "")), str(spec.get("b_xf", [])), _solid_key(spec.get("a", {})), _solid_key(spec.get("b", {}))]
	if str(spec.get("kind", "")) == "edges":
		# (its edges by a hash of what they are, not written out as text: 91 solids' keys were 120 ms a frame)
		return "edges %d %d %d %d" % [int(spec.get("net", 0)), (spec.get("faces", []) as Array).size(), (spec.get("mesh", {}).get("v", []) as Array).size(), hash(curves_of(spec.get("ids", [])))]
	var cs := []
	for id in spec_ids(spec):
		var c := curve_by_id(int(id))
		if not c.is_empty():
			cs.append(c)
	return JSON.stringify([spec, to_json(cs)])


## Every procedural part made again whose curves or recipe changed (a part being edited in edit mode,
## or one whose curves are gone, is left as it is).
func refresh_solids() -> void:
	if ed == null or ed.model == null:
		return
	var any := false
	var now := Time.get_ticks_msec()
	var only: Dictionary = _drag.get("solids_only", {})
	for p: MeshInstance3D in ed.parts():
		if not p.has_meta("curve_solid") or (ed.mode == "edit" and p == ed.part):
			continue
		var spec: Dictionary = p.get_meta("curve_solid")
		if not only.is_empty() and not only.has(p) and str(spec.get("kind", "")) != "bool":
			continue   # (a drag: only the solids its points can change looked at - not ninety keys a frame, twice)
		var key := _solid_key(spec)
		if key == str(p.get_meta("curve_solid_key", "")):
			continue
		# (made again at once, live booleans too - no waiting while a curve's dragged)
		var m: ArrayMesh
		if str(spec.get("kind", "")) == "edges":
			m = edge_solid(p, spec)
		elif p.has_meta(ECurveKit.META):
			# (a generator's ECurve object: made again by its kit - its finishing step (zones, colours) too)
			m = ECurveKit.rebuild(p.get_meta(ECurveKit.META), curves_of(spec.get("ids", [])))
		else:
			m = solid_of(spec, p)
		if m == null:
			continue
		# (each surface keeps its material - a boolean's B faces theirs)
		for si in m.get_surface_count():
			var mat: Material = null
			if p.mesh and p.mesh.get_surface_count() > 0:
				mat = p.mesh.surface_get_material(mini(si, p.mesh.get_surface_count() - 1))
			m.surface_set_material(si, mat if mat else MeshIO.default_material())
		p.mesh = m
		p.set_meta("curve_solid_key", key)
		any = true
	if any:
		_vertex_key = -1
		ed._outline_part()
		ed.show_stats()
		ed.view.request()


## Makes the solid as a new part (one undo step).
func make_part(kind: String, v := 0.0) -> MeshInstance3D:
	if sel.is_empty():
		_need(1, kind.capitalize())
		return null
	var spec := spec_of(kind, v)
	var m := solid_of(spec)
	if m == null or m.get_surface_count() == 0:
		var why := {"loft": "Loft: select two or more edges, in the order to go through.", "sweep": "Sweep: select the profile (a closed edge) first, then the path.",
			"fill": "Fill: select closed edges.", "extrude": "Extrude: select edges (closed ones make solids).", "revolve": "Revolve: select a profile (and a two-vertex line as the axis, if not the model's Y)."}
		ed._say(why.get(kind, "%s: that didn't make anything." % kind.capitalize()))
		return null
	# (placed where its curves are: the part their first one belongs to, if it's been moved)
	return add_part(m, {"extrude": "Extrusion", "revolve": "Revolve", "pipe": "Pipe", "loft": "Loft", "sweep": "Sweep", "fill": "Fill"}.get(kind, "Solid"), spec, cx(curves[sel[0]], owner_xfs()))


func add_part(m: ArrayMesh, base: String, spec := {}, place := Transform3D()) -> MeshInstance3D:
	if ed.mode == "edit":
		ed._leave_edit(true)
	if ed.model == null:
		ed.new_model(true)
	m.surface_set_material(0, MeshIO.default_material())
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.name = ed._unique(base)
	mi.transform = place
	if not spec.is_empty():
		mi.set_meta("curve_solid", spec)   # (procedural: made again when its curves change)
		mi.set_meta("curve_solid_key", _solid_key(spec))
	var model: Node3D = ed.model
	# (into the part (group) the selected solid's in, if any - placed as it would be in the model)
	var home: Node3D = group_of(ed.part) if ed.part and is_instance_valid(ed.part) else null
	if home:
		mi.transform = ((model.global_transform.affine_inverse() * home.global_transform).affine_inverse()) * place
	var holder: Node3D = home if home else model
	var add := func():
		holder.add_child(mi)
		mi.owner = model
		ed._bind_new(mi)
		ed._fill_parts()
		ed.select_part(mi)
	var remove := func():
		holder.remove_child(mi)
		if ed.part == mi:
			ed.part = null
		ed._fill_parts()
		ed._show_part()
		ed._update_ui()
		ed.view.request()
	ed._do(base, add, remove, [mi])
	_vertex_key = -1
	ed._say("%s made: a new collection (%d triangles)." % [base, m.surface_get_array_index_len(0) / 3])
	return mi


## A builder's mesh, turned outward (a closed one by its volume's sign).
static func _commit(b: Shapes.B, closed: bool) -> ArrayMesh:
	if b.idx.is_empty():
		return null
	if closed:
		var vol := 0.0
		for t in range(0, b.idx.size(), 3):
			vol += b.v[b.idx[t]].dot(b.v[b.idx[t + 1]].cross(b.v[b.idx[t + 2]]))
		if vol < 0.0:
			for t in range(0, b.idx.size(), 3):
				var x := b.idx[t + 1]
				b.idx[t + 1] = b.idx[t + 2]
				b.idx[t + 2] = x
			for i in b.n.size():
				b.n[i] = -b.n[i]
	var a := b.commit()
	if a.is_empty():
		return null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.set_meta("arrays", a)   # (its data, as made: read on a worker without asking the renderer - ECurveKit.arrays_of)
	return m


## Corners sharper than 35° in a loop of points (their indices): they crease.
static func _creases(s: PackedVector3Array, closed: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	var m := s.size()
	for k in m:
		if not closed and (k == 0 or k == m - 1):
			continue
		var a := (s[k] - s[(k - 1 + m) % m]).normalized()
		var b := (s[(k + 1) % m] - s[k]).normalized()
		if a.dot(b) < cos(deg_to_rad(35.0)):
			out.append(k)
	return out


## Each curve pushed `h` along its plane's normal: a closed one a capped solid, an open one a wall.
static func extrude_mesh(cs: Array, h: float) -> ArrayMesh:
	if absf(h) < 1e-5:
		return null
	var b := Shapes.B.new()
	var all_closed := true
	var closed_cs := []
	for c in cs:
		if c.get("closed", false):
			closed_cs.append(c)
			continue
		all_closed = false
		var s := sample(c)   # (an open curve: a wall)
		if s.size() < 2:
			continue
		var n: Vector3 = (c.get("n", Vector3.UP) as Vector3).normalized()
		var P := []
		for q in s:
			P.append(PackedVector3Array([q, q + n * h]))
		b.sheet(P, _creases(s, false), PackedInt32Array(), false)
	for r in regions(closed_cs):
		var n: Vector3 = r["n"]
		var outer: PackedVector3Array = r["s"]
		# (the outline turning left about the way it's pushed, its holes right: every wall faces out of
		# the solid, as the caps do)
		if _winding(outer, n) * h < 0.0:
			outer.reverse()
		var holes := []
		for hs: PackedVector3Array in r["holes"]:
			if _winding(hs, n) * h > 0.0:
				hs.reverse()
			holes.append(hs)
		for loop: PackedVector3Array in [outer] + holes:
			var P := []
			for q in loop:
				P.append(PackedVector3Array([q, q + n * h]))
			P.append(P[0])
			b.sheet(P, _creases(loop, true), PackedInt32Array(), true)
		var base := keyhole(outer, holes)
		var top := PackedVector3Array()
		for q in base:
			top.append(q + n * h)
		var u := (outer[1] - outer[0]).normalized()
		cap(b, base, -n * signf(h), u)
		cap(b, top, n * signf(h), u)
	return _commit(b, all_closed)


## Closed curves sorted into regions: each outline with the curves inside it (in its plane) as its holes
## - a curve inside a hole is an outline again. [{s: points, n: normal, holes: [points...]}...]
static func regions(cs: Array) -> Array:
	var loops := []
	for c in cs:
		var s := sample(c)
		if s.size() < 3:
			continue
		var n: Vector3 = (c.get("n", Vector3.UP) as Vector3).normalized()
		loops.append({"s": s, "n": n, "area": absf(_winding(s, n)), "parent": -1})
	for j in loops.size():
		var best := -1
		for i in loops.size():
			if i == j or loops[i]["area"] <= loops[j]["area"]:
				continue
			var ni: Vector3 = loops[i]["n"]
			if absf(ni.dot(loops[j]["n"])) < 0.999:
				continue
			var si: PackedVector3Array = loops[i]["s"]
			var sj: PackedVector3Array = loops[j]["s"]
			if absf((sj[0] - si[0]).dot(ni)) > 1e-4:
				continue
			var u := _any_perp(ni)
			var v := ni.cross(u)
			var flat := PackedVector2Array()
			for q in si:
				flat.append(Vector2((q - si[0]).dot(u), (q - si[0]).dot(v)))
			var inside := true
			for q in [sj[0], sj[sj.size() / 2]]:
				if not Geometry2D.is_point_in_polygon(Vector2((q - si[0]).dot(u), (q - si[0]).dot(v)), flat):
					inside = false
			if inside and (best < 0 or loops[i]["area"] < loops[best]["area"]):
				best = i
		loops[j]["parent"] = best
	var depth := []
	for j in loops.size():
		var d := 0
		var k: int = loops[j]["parent"]
		while k >= 0 and d < 64:
			d += 1
			k = loops[k]["parent"]
		depth.append(d)
	var out := []
	var at := {}
	for j in loops.size():
		if depth[j] % 2 == 0:
			at[j] = out.size()
			out.append({"s": loops[j]["s"], "n": loops[j]["n"], "holes": []})
	for j in loops.size():
		if depth[j] % 2 == 1 and at.has(loops[j]["parent"]):
			out[at[loops[j]["parent"]]]["holes"].append(loops[j]["s"])
	return out


## A flat polygon (an outline joined to its holes by slits - keyhole()) as faces facing `normal`:
## cut into triangles by the editor's own ear clipping, which keeps to a slit's two sides (the
## engine's triangulator strays into holes).
static func cap(b: Shapes.B, pts: PackedVector3Array, normal: Vector3, tex_u: Vector3) -> void:
	if pts.size() < 3:
		return
	var EM: GDScript = load("res://scripts/editor/mesh/edit_mesh.gd")
	var u := tex_u.normalized()
	var v := normal.normalized().cross(u)
	var flat := PackedVector2Array()
	for q in pts:
		flat.append(Vector2(q.dot(u), q.dot(v)))
	var area := 0.0
	for i in flat.size():
		area += flat[i].cross(flat[(i + 1) % flat.size()])
	var order := PackedInt32Array()
	for i in pts.size():
		order.append(i if area > 0.0 else pts.size() - 1 - i)
	var ccw := PackedVector2Array()
	for i in order:
		ccw.append(flat[i])
	var t: PackedInt32Array = EM.ear_clip(ccw)
	var base := b.v.size()
	for q in pts:
		b.add(q, normal.normalized(), Vector2(q.dot(u), q.dot(v)))
	for k in range(0, t.size(), 3):
		b.tri_facing(base + order[t[k]], base + order[t[k + 1]], base + order[t[k + 2]], normal)


## One outline with its holes as a single loop: each hole joined to the outline by a slit from its
## nearest point (a hole winds the other way round; the result triangulates as a plain polygon).
static func keyhole(outer: PackedVector3Array, holes: Array) -> PackedVector3Array:
	var poly := outer.duplicate()
	for hs: PackedVector3Array in holes:
		var best := INF
		var pi := 0
		var hj := 0
		for i in poly.size():
			for j in hs.size():
				var d := poly[i].distance_squared_to(hs[j])
				if d < best:
					best = d
					pi = i
					hj = j
		var np := PackedVector3Array()
		for i in pi + 1:
			np.append(poly[i])
		for k in hs.size() + 1:
			np.append(hs[(hj + k) % hs.size()])
		for i in range(pi, poly.size()):
			np.append(poly[i])
		poly = np
	return poly


## A profile revolved `angle` about the line through `axis[0]` along `axis[1]` in `steps` steps
## (the axis line itself, if one of the curves, left out). Closed profiles make closed solids
## (a full turn); an open one reaching the axis closes there.
static func revolve_mesh(cs: Array, angle: float, steps: int, axis: Array) -> ArrayMesh:
	var b := Shapes.B.new()
	var o: Vector3 = axis[0]
	var ax: Vector3 = (axis[1] as Vector3).normalized()
	var full := angle >= TAU - 1e-4
	var n_steps := maxi(3, int(ceil(steps * angle / TAU)))
	var any_closed := false
	for ci in cs.size():
		var c: Dictionary = cs[ci]
		var s := sample(c)
		var closed: bool = c.get("closed", false)
		any_closed = any_closed or closed
		if s.size() < 2:
			continue
		if not closed:
			# (an end a hair off the axis - a thousandth of the profile's size - put on it: the turn closes there
			# to a point, not a pinhole a boolean can't use as a solid)
			var ext := AABB(s[0], Vector3.ZERO)
			for q in s:
				ext = ext.expand(q)
			var tol := maxf(ext.size.length() * 1e-3, 1e-6)
			for e in [0, s.size() - 1]:
				var off: Vector3 = (s[e] - o) - ax * (s[e] - o).dot(ax)
				if off.length() < tol:
					s[e] -= off
		if closed:
			s.append(s[0])
		var P := []
		for j in n_steps + 1:
			var a := angle * j / n_steps
			var col := PackedVector3Array()
			for q in s:
				col.append(o + (q - o).rotated(ax, a))
			P.append(col)
		var crease := _creases(s, false)
		b.sheet(P, PackedInt32Array(), crease, full, closed)
		if closed and not full:
			# (a partial turn: the profile's two flat ends)
			var p0 := PackedVector3Array()
			var p1 := PackedVector3Array()
			for k in s.size() - 1:
				p0.append(o + (s[k] - o))
				p1.append(o + (s[k] - o).rotated(ax, angle))
			var cn := ((s[1] - s[0]).cross(s[2 % s.size()] - s[0])).normalized()
			var u := (s[1] - s[0]).normalized()
			b.cap(p0, -cn if cn.dot(ax.cross(s[0] - o)) > 0 else cn, u, cn.cross(u))
			var cn1 := cn.rotated(ax, angle)
			b.cap(p1, cn1 if cn.dot(ax.cross(s[0] - o)) > 0 else -cn1, u.rotated(ax, angle), cn1.cross(u.rotated(ax, angle)))
	return _commit(b, any_closed or full)


## Curves resampled to `n` points each, evenly along their length (closed: a loop).
static func resample(s: PackedVector3Array, closed: bool, n: int) -> PackedVector3Array:
	var pts := s.duplicate()
	if closed:
		pts.append(pts[0])
	var L := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		L.append(L[i - 1] + pts[i].distance_to(pts[i - 1]))
	var total := L[L.size() - 1]
	var out := PackedVector3Array()
	var cnt := n if closed else n
	var j := 0
	for i in cnt:
		var d := total * i / (float(n) if closed else maxf(1.0, n - 1.0))
		while j < L.size() - 2 and L[j + 1] < d:
			j += 1
		var seg := maxf(L[j + 1] - L[j], 1e-9)
		out.append(pts[j].lerp(pts[j + 1], clampf((d - L[j]) / seg, 0.0, 1.0)))
	return out


## A surface through the curves in order (each resampled to the same count, the loops turned to
## start near each other); closed ones capped at both ends.
static func loft_mesh(cs: Array) -> ArrayMesh:
	if cs.size() < 2:
		return null
	var closed: bool = cs[0].get("closed", false)
	var n := 48
	# (every section a straight-sided polygon with the same corners: those corners, not 48 points - an octagon is
	# eight; corners sharper than 35 degrees creased, so its sides stay flat)
	var corners := -1
	for c in cs:
		var k: PackedVector3Array = c.get("ctrl", PackedVector3Array())
		var radii: PackedFloat32Array = c.get("radii", PackedFloat32Array())
		var round_ := false
		for r in radii:
			round_ = round_ or r > 0.0
		if str(c.get("kind", "")) != "line" or round_ or (corners >= 0 and k.size() != corners) or k.size() < 3:
			corners = -1
			break
		corners = k.size()
	# (every section a circle with the same points round it - a tapered stem, a limb: those points, smooth - not 48)
	var rounds := -1
	if corners < 3:
		for c in cs:
			var st := int(c.get("steps", 64))
			if str(c.get("kind", "")) != "circle" or (rounds >= 0 and st != rounds) or st < 3:
				rounds = -1
				break
			rounds = st
	if corners >= 3:
		n = corners
	elif rounds >= 3:
		n = rounds
	var rows := []
	for c in cs:
		var s := sample(c) if corners >= 3 or rounds >= 3 else resample(sample(c), closed, n)
		if not rows.is_empty():
			var prev: PackedVector3Array = rows[rows.size() - 1]
			if closed:
				# (the loop turned and started where it's nearest the one before; reversed if it runs the other way)
				var best := INF
				var best_s := s
				for rev in 2:
					var t := s.duplicate()
					if rev == 1:
						t.reverse()
					for k in n:
						var d := 0.0
						for q in range(0, n, 4):
							d += t[(q + k) % n].distance_squared_to(prev[q])
						if d < best:
							best = d
							var r := PackedVector3Array()
							for q in n:
								r.append(t[(q + k) % n])
							best_s = r
				s = best_s
			elif s[0].distance_to(prev[0]) > s[s.size() - 1].distance_to(prev[0]):
				s.reverse()
		rows.append(s)
	if closed:
		# (the loops turning left about the way the loft goes: its sides face out, as its caps do)
		var dirn := _middle(rows[rows.size() - 1]) - _middle(rows[0])
		if _winding(rows[0], dirn) < 0.0:
			for r in rows:
				(r as PackedVector3Array).reverse()
	var P := []
	for i in n + (1 if closed else 0):
		var col := PackedVector3Array()
		for r in rows:
			col.append((r as PackedVector3Array)[i % n])
		P.append(col)
	var b := Shapes.B.new()
	b.sheet(P, _creases(rows[0], closed) if corners >= 3 else PackedInt32Array(), PackedInt32Array(), closed)
	if closed:
		var dirn := (_middle(rows[rows.size() - 1]) - _middle(rows[0])).normalized()
		for e in [0, rows.size() - 1]:
			var r: PackedVector3Array = rows[e]
			var nn := -dirn if e == 0 else dirn
			var u := (r[1] - r[0]).normalized()
			b.cap(r, nn, u, nn.cross(u))
	return _commit(b, closed)


static func _middle(s: PackedVector3Array) -> Vector3:
	var c := Vector3.ZERO
	for q in s:
		c += q
	return c / maxf(1, s.size())


## How loop `s` turns about `n` (+: left / counter-clockwise looking down `n`).
static func _winding(s: PackedVector3Array, n: Vector3) -> float:
	var c := _middle(s)
	var a := 0.0
	for k in s.size():
		a += (s[k] - c).cross(s[(k + 1) % s.size()] - c).dot(n)
	return a


## Profile `prof` (a closed curve: a solid; open: a sheet) carried along `path`, turned with it
## (frames that don't twist), its plane square to the path.
static func sweep_mesh(prof: Dictionary, path: Dictionary) -> ArrayMesh:
	var ps := sample(path)
	var pclosed: bool = path.get("closed", false)
	if ps.size() < 2:
		return null
	var s := sample(prof)
	var closed: bool = prof.get("closed", false)
	if s.size() < 2:
		return null
	# the profile in its own plane's coordinates round its middle
	var pn: Vector3 = (prof.get("n", Vector3.UP) as Vector3).normalized()
	var c := Vector3.ZERO
	for q in s:
		c += q
	c /= s.size()
	var pu := _any_perp(pn)
	var pv := pn.cross(pu)
	var flat := PackedVector2Array()
	for q in s:
		flat.append(Vector2((q - c).dot(pu), (q - c).dot(pv)))
	return _tube(ps, pclosed, flat, closed)


## Points `flat` (2D) carried along `ps` by rotation-minimising frames.
static func _tube(ps: PackedVector3Array, pclosed: bool, flat: PackedVector2Array, closed: bool) -> ArrayMesh:
	if closed and Shapes._area(flat) < 0.0:
		flat = flat.duplicate()
		flat.reverse()   # (turning left about the path: the sides face out, as the ends do)
	var m := ps.size()
	var T := PackedVector3Array()
	for i in m:
		var a := ps[maxi(i - 1, 0)] if not pclosed else ps[(i - 1 + m) % m]
		var b := ps[mini(i + 1, m - 1)] if not pclosed else ps[(i + 1) % m]
		T.append((b - a).normalized())
	var N := _any_perp(T[0])
	var rows := []
	for i in m + (1 if pclosed else 0):
		var t := T[i % m]
		if i > 0:
			var tp := T[(i - 1) % m]
			var ax := tp.cross(t)
			if ax.length() > 1e-6:
				N = N.rotated(ax.normalized(), tp.angle_to(t))
			N = (N - t * N.dot(t)).normalized()
		var Bn := t.cross(N)
		var row := PackedVector3Array()
		for q in flat:
			row.append(ps[i % m] + N * q.x + Bn * q.y)
		rows.append(row)
	var P := []
	var k := flat.size()
	for j in k + (1 if closed else 0):
		var col := PackedVector3Array()
		for r in rows:
			col.append((r as PackedVector3Array)[j % k])
		P.append(col)
	var b := Shapes.B.new()
	var crease := PackedInt32Array()
	if closed:
		var fl3 := PackedVector3Array()
		for q in flat:
			fl3.append(Vector3(q.x, q.y, 0))
		crease = _creases(fl3, true)
	b.sheet(P, crease, PackedInt32Array(), closed, pclosed)
	if closed and not pclosed:
		for e in [0, rows.size() - 1]:
			var r: PackedVector3Array = rows[e]
			var tt := T[0] if e == 0 else T[m - 1]
			b.cap(r, -tt if e == 0 else tt, _any_perp(tt), tt.cross(_any_perp(tt)))
	return _commit(b, closed)


## A round tube of radius `r` along each curve (open ones capped).
static func pipe_mesh(cs: Array, r: float, around := 16) -> ArrayMesh:
	var flat := PackedVector2Array()
	for i in around:
		flat.append(Vector2(cos(TAU * i / around), sin(TAU * i / around)) * r)
	var out: ArrayMesh = null
	var b := Shapes.B.new()
	for c in cs:
		var m := _tube(sample(c), c.get("closed", false), flat, true)
		if m == null:
			continue
		var a: Array = m.surface_get_arrays(0)
		var base := b.v.size()
		b.v.append_array(a[Mesh.ARRAY_VERTEX])
		b.n.append_array(a[Mesh.ARRAY_NORMAL])
		b.uv.append_array(a[Mesh.ARRAY_TEX_UV])
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):   # (back to the builder's order: commit turns them again)
			b.idx.append(base + ix[t]); b.idx.append(base + ix[t + 2]); b.idx.append(base + ix[t + 1])
	var arr := b.commit()
	if arr.is_empty():
		return null
	out = ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.set_meta("arrays", arr)
	return out


## Closed curves filled: flat faces (one-sided, facing their plane's normal).
static func fill_mesh(cs: Array) -> ArrayMesh:
	var b := Shapes.B.new()
	var closed_cs := []
	for c in cs:
		if c.get("closed", false):
			closed_cs.append(c)
	for r in regions(closed_cs):
		var n: Vector3 = r["n"]
		var outer: PackedVector3Array = r["s"]
		if _winding(outer, n) < 0.0:
			outer.reverse()
		var holes := []
		for hs: PackedVector3Array in r["holes"]:
			if _winding(hs, n) > 0.0:
				hs.reverse()
			holes.append(hs)
		var u := (outer[1] - outer[0]).normalized()
		cap(b, keyhole(outer, holes), n, u)
	return _commit(b, false)


# --- keeping them with the model --------------------------------------------------------------

static func to_json(cs: Array) -> Array:
	var out := []
	for c in cs:
		var k := []
		for q in (c["ctrl"] as PackedVector3Array):
			k.append([q.x, q.y, q.z])
		var n: Vector3 = c.get("n", Vector3.UP)
		var e := {"kind": c["kind"], "ctrl": k, "closed": c.get("closed", false), "n": [n.x, n.y, n.z], "name": c.get("name", ""), "id": int(c.get("id", -1))}
		if c.has("radii"):
			e["radii"] = Array(c["radii"])
		if c.has("sharp"):
			e["sharp"] = Array(c["sharp"])
		for key_ in ["tin", "tout"]:   # (a manual vertex's tangents)
			if c.has(key_):
				var tv := []
				for q in (c[key_] as PackedVector3Array):
					tv.append([q.x, q.y, q.z])
				e[key_] = tv
		if c.get("hidden", false):
			e["hidden"] = true
		out.append(e)
	return out


static func from_json(arr: Variant) -> Array:
	var out := []
	if not arr is Array:
		return out
	for e in arr:
		if not e is Dictionary or not KINDS.has(str(e.get("kind", ""))):
			continue
		var k := PackedVector3Array()
		for q in e.get("ctrl", []):
			if q is Array and q.size() >= 3:
				k.append(Vector3(q[0], q[1], q[2]))
		if k.size() < 2:
			continue
		var n: Array = e.get("n", [0, 1, 0])
		var c := {"kind": str(e["kind"]), "ctrl": k, "closed": bool(e.get("closed", false)), "n": Vector3(n[0], n[1], n[2]), "name": str(e.get("name", ""))}
		if e.has("radii"):
			c["radii"] = PackedFloat32Array(e["radii"])
		if e.has("sharp"):
			c["sharp"] = PackedByteArray(e["sharp"])
		for key_ in ["tin", "tout"]:
			if e.get(key_) is Array:
				var tv := PackedVector3Array()
				for q in e[key_]:
					tv.append(Vector3(q[0], q[1], q[2]) if q is Array and q.size() >= 3 else Vector3.ZERO)
				c[key_] = tv
		if e.get("hidden", false):
			c["hidden"] = true
		if int(e.get("id", -1)) > 0:
			c["id"] = int(e["id"])
		out.append(c)
	return out


## A baked solid's curves as they were baked (its spec's c0: {id: curve's json}): {id: curve}.
static func _c0_curves(c0: Dictionary) -> Dictionary:
	var old := {}
	for k in c0:
		var cs := from_json([c0[k]])
		if not cs.is_empty():
			old[int(k)] = cs[0]
	return old


## Curves `ids` as they are now: {id: curve} (the model's own dictionaries; ids it hasn't left out).
func _curves_now(ids: Variant) -> Dictionary:
	var now := {}
	for id in ids:
		var c := curve_by_id(int(id))
		if not c.is_empty():
			now[int(id)] = c
	return now


## The model `res_path` opened: its curves read ("" - a new model: none).
func model_opened(res_path: String) -> void:
	cancel_op()
	if tool != "":
		stop()
	curves = []
	sel = []
	_vertex_key = -1
	if res_path != "":
		var f: String = ed._read_source(res_path, res_path.get_file() + ".curves.json")
		if FileAccess.file_exists(f):
			var j = JSON.parse_string(FileAccess.get_file_as_string(f))
			if j is Dictionary:
				curves = from_json(j.get("curves", []))
	# (ids: past every one in use - by a curve, or by a solid's recipe - and given to curves without one)
	var nid := 1
	for c in curves:
		nid = maxi(nid, int(c.get("id", 0)) + 1)
	if ed.model:
		for p: MeshInstance3D in ed.model.find_children("*", "MeshInstance3D", true, false):
			var ex = p.get_meta("extras", {})
			if ex is Dictionary and ex.get("atrapos_curves") is Dictionary:
				for id in ex["atrapos_curves"].get("ids", []) + [ex["atrapos_curves"].get("axis", -1)]:
					nid = maxi(nid, int(id) + 1)
	_set_nid(nid)
	for c in curves:
		if not c.has("id"):
			_fresh(c)
	refresh_solids.call_deferred()
	_refresh_panel()
	if layer:
		layer.queue_redraw()


## Saved beside model file `file` (none: any old file removed).
func save_beside(file: String) -> void:
	var f := file + ".curves.json"
	if curves.is_empty():
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
		return
	var fa := FileAccess.open(f, FileAccess.WRITE)
	if fa:
		fa.store_string(JSON.stringify({"curves": to_json(curves)}, "\t"))

static func _rs_key(r: Dictionary) -> PackedVector2Array:
	if (r["h"] as Array).is_empty():
		return r["o"]
	var o3 := PackedVector3Array()
	for q: Vector2 in r["o"]:
		o3.append(Vector3(q.x, q.y, 0))
	var hs := []
	for hl: PackedVector2Array in r["h"]:
		var h3 := PackedVector3Array()
		for q in hl:
			h3.append(Vector3(q.x, q.y, 0))
		hs.append(h3)
	var out := PackedVector2Array()
	for q in keyhole(o3, hs):
		out.append(Vector2(q.x, q.y))
	return out


static func _rs_group(ps: Array) -> Array:
	var outs := []
	var holes := []
	for p: PackedVector2Array in ps:
		if p.size() < 3 or _sliver(p):
			continue
		if Geometry2D.is_polygon_clockwise(p):
			holes.append(p)
		else:
			outs.append({"o": p, "h": [], "a": absf(_area2(p))})
	for hl: PackedVector2Array in holes:
		var best := -1
		for i in outs.size():
			if Geometry2D.is_point_in_polygon(hl[0], outs[i]["o"]) and (best < 0 or outs[i]["a"] < outs[best]["a"]):
				best = i
		if best >= 0:
			outs[best]["h"].append(hl)
	for o in outs:
		o.erase("a")
	return outs


## A hair-thin piece left between two edges drawn almost alike (its area tiny for its length).
static func _sliver(p: PackedVector2Array) -> bool:
	var per := 0.0
	for i in p.size():
		per += p[i].distance_to(p[(i + 1) % p.size()])
	return per <= 0.0 or 2.0 * absf(_area2(p)) / per < 1e-3   # (under a millimetre thick, on average)


static func _rs_union(a: Array, b: Array) -> Array:
	var all := a.duplicate()
	for t: Dictionary in b:
		var cur := t
		var rest := []
		for s: Dictionary in all:
			var g := _rs_group(Geometry2D.merge_polygons(_rs_key(s), _rs_key(cur)))
			if g.size() == 1:
				cur = g[0]
			else:
				rest.append(s)
		rest.append(cur)
		all = rest
	return all


static func _rs_sub(a: Array, b: Array) -> Array:
	var cur := a
	for t: Dictionary in b:
		var nx := []
		for s: Dictionary in cur:
			nx.append_array(_rs_group(Geometry2D.clip_polygons(_rs_key(s), _rs_key(t))))
		cur = nx
	return cur
