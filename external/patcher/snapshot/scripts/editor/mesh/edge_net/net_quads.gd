extends "res://scripts/editor/mesh/edge_net/net_tidy.gd"
## EdgeNet 4/7 - a quad mesh of walls between their edges (quad_mesh), a baked solid's chains split and merged,
## triangles paired into quads, faces evened out.
## EdgeNet is one class in a chain of files, each extending the one before: edge_net/net_trace < net_caps <
## net_tidy < net_quads < net_fill < net_rims < edge_net.gd. Call it all through edge_net.gd (EdgeNet / EN);
## a function may call any in its own file or the files below it. The settings (static vars) are in net_trace.

# --- a quad mesh: walls as rows of quads between their edges ----------------------------------------

## Mesh `m` (a solid standing along one axis - extrusions and their booleans) rebuilt quad by quad: each
## wall (a face standing along the axis) as columns from its bottom edge straight up to its top edge -
## at its corners, and every `L` along it - joined by rows of quads (two triangles each); a step in it (a
## recess's side) two columns at one place; flat faces filled from their edge points; any other face its
## own triangles. Points on an edge shared by the faces either side. {v, t, chains: [vertex indices along
## each chain]} - as remesh gives ({} - it isn't such a solid).
static func quad_mesh(m, chains: Array, L: float) -> Dictionary:
	# the mesh welded
	var wd := _weld(m)
	var V: Array = wd["V"]
	var idx: Dictionary = wd["idx"]
	var T: Array = wd["T"]
	var feat := {}
	var cpts := []   # each chain's points (3D)
	var ends := []
	for ci in chains.size():
		var pts := _pv(chains[ci]["pts"])
		cpts.append(pts)
		ends.append([key(pts[0]), key(pts[pts.size() - 1])])
		var closed := bool(chains[ci].get("closed", false))
		for j in pts.size() - (0 if closed else 1):
			var a: int = idx.get(key(pts[j]), -1)
			var b: int = idx.get(key(pts[(j + 1) % pts.size()]), -1)
			if a >= 0 and b >= 0:
				feat[_pk(a, b)] = ci
	# faces: triangles joined across edges that aren't the solid's
	var E := _edge_map(T)
	var face := PackedInt32Array()
	face.resize(T.size())
	face.fill(-1)
	var fl := []   # each face: {tris, n (area-weighted normal), chains: {ci: true}}
	for t0 in T.size():
		if face[t0] >= 0:
			continue
		var fi := fl.size()
		var f := {"tris": [], "n": Vector3.ZERO, "chains": {}}
		var todo := [t0]
		face[t0] = fi
		while not todo.is_empty():
			var ti: int = todo.pop_back()
			f["tris"].append(ti)
			var tri: PackedInt32Array = T[ti]
			f["n"] += ((V[tri[2]] as Vector3) - V[tri[0]]).cross((V[tri[1]] as Vector3) - V[tri[0]])
			for j in 3:
				var e := _pk(tri[j], tri[(j + 1) % 3])
				if feat.has(e):
					f["chains"][feat[e]] = true
					continue
				for o in E.get(e, []):
					if face[o] < 0:
						face[o] = fi
						todo.append(o)
		fl.append(f)
	# the axis: the way the biggest flat face faces
	var axis := Vector3.ZERO
	var best_a := 0.0
	for f in fl:
		var n: Vector3 = f["n"]
		if n.length() > best_a:
			var flat := true
			for ti in f["tris"]:
				var tri: PackedInt32Array = T[ti]
				var tn: Vector3 = ((V[tri[2]] as Vector3) - V[tri[0]]).cross((V[tri[1]] as Vector3) - V[tri[0]])
				if tn.length() > 1e-12 and tn.normalized().dot(n.normalized()) < 0.995:
					flat = false
					break
			if flat:
				best_a = n.length()
				axis = n.normalized()
	if axis == Vector3.ZERO:
		return {}
	var u := CT._any_perp(axis)
	var w := axis.cross(u)
	var to2 := func(p: Vector3) -> Vector2: return Vector2(p.dot(u), p.dot(w))
	# each chain's points (3D, keyed) - the walls add theirs
	var cps := []
	for ci in chains.size():
		var d := {}
		for q in cpts[ci]:
			d[key(q)] = q
		cps.append(d)
	# the walls and their footprints
	var walls := []
	for fi in fl.size():
		var f: Dictionary = fl[fi]
		var n: Vector3 = f["n"]
		if n.length() > 1e-9 and absf(n.normalized().dot(axis)) > 0.5:
			continue   # (not a wall)
		var fp := _footprint(f["chains"].keys(), cpts, chains, to2)
		if fp.is_empty():
			continue
		fp["face"] = fi
		# (its triangles laid flat - along it, up it: where columns are on it and where not - a hole, a notch)
		var tri2 := []
		var tot: float = fp["total"]
		for ti in f["tris"]:
			var tri: PackedInt32Array = T[ti]
			var t2 := PackedVector2Array()
			var ok := true
			for j in 3:
				var q: Vector3 = V[tri[j]]
				var st := _station_of(fp, to2.call(q))
				if st < 0.0:
					ok = false
					break
				t2.append(Vector2(st, q.dot(axis)))
			if not ok:
				continue
			if bool(fp["closed"]):
				var mn := minf(t2[0].x, minf(t2[1].x, t2[2].x))
				var mx := maxf(t2[0].x, maxf(t2[1].x, t2[2].x))
				if mx - mn > tot * 0.5:
					for j in 3:
						if t2[j].x < tot * 0.5:
							t2[j].x += tot
			tri2.append(t2)
		fp["tri2"] = tri2
		walls.append(fp)
	# columns: where every wall's columns are - each wall's own (corners, every L) and wherever another
	# face put a point on its edges - till they all agree
	for it in 5:
		var added := false
		for wl: Dictionary in walls:
			for s in _wall_stations(wl, cps, to2, L):
				for col in _columns_at(wl, s, cpts, to2, axis):
					for end in [col["lo"], col["hi"]]:
						var k := key(end[0])
						if not cps[int(end[1])].has(k):
							cps[int(end[1])][k] = end[0]
							added = true
		if not added:
			break
	# the vertices: every chain point (in order along its chain), then the walls' rows
	var OV := []
	var oidx := {}
	var add := func(p: Vector3) -> int:
		var k := key(p)
		if not oidx.has(k):
			oidx[k] = OV.size()
			OV.append(p)
		return oidx[k]
	var cv := []
	for ci in chains.size():
		var pts: Array = cps[ci].values()
		var poly: PackedVector3Array = cpts[ci]
		var closed := bool(chains[ci].get("closed", false))
		pts.sort_custom(func(a, b): return _along(poly, a, closed) < _along(poly, b, closed))
		var vis := []
		for q in pts:
			vis.append(add.call(q))
		if closed and not vis.is_empty():
			vis.append(vis[0])
		cv.append(vis)
	# rows at heights every wall shares (every L over the whole solid, and every column's ends): walls
	# meeting at an edge put their points on it in the same places
	var all_hs := []
	var g_min := INF
	var g_max := -INF
	for wl: Dictionary in walls:
		for st_ in _wall_stations(wl, cps, to2, L):
			for sg in _columns_at(wl, st_, cpts, to2, axis):
				for e in [sg["lo"][0], sg["hi"][0]]:
					var h := (e as Vector3).dot(axis)
					all_hs.append(h)
					g_min = minf(g_min, h)
					g_max = maxf(g_max, h)
	var g_levels := []
	if not all_hs.is_empty():
		var g_n := maxi(1, ceili((g_max - g_min) / L))
		var g_step := (g_max - g_min) / g_n
		for r in range(1, g_n):
			var h := g_min + g_step * r
			var near := false
			for e in all_hs:
				if absf(float(e) - h) < g_step * 0.35:
					near = true
					break
			if not near:
				g_levels.append(h)
		for e in all_hs:
			g_levels.append(e)
		g_levels.sort()
	var OT := PackedInt32Array()
	var done_faces := {}
	for wl: Dictionary in walls:
		var fi: int = wl["face"]
		var stations := []   # each: [its segments on the left, on the right] (the same where no step)
		var cols := []
		for st in _wall_stations(wl, cps, to2, L):
			var segs := _columns_at(wl, st, cpts, to2, axis)
			if segs.is_empty():
				continue
			var lft := []
			var rgt := []
			for sg in segs:
				cols.append(sg)
				if int(sg["side"]) <= 0:
					lft.append(sg)
				if int(sg["side"]) >= 0:
					rgt.append(sg)
			stations.append([lft, rgt])
		if stations.size() < 2:
			continue
		# (neighbouring columns meet row to row - quads - and where one column is taller (a step: a
		# recess's side) only the part they share is joined, so nothing runs from one's rows to the other's)
		var levels := g_levels
		var col_pts := func(col: Dictionary) -> Array:   # its vertices bottom to top, and their heights
			var lo: Vector3 = col["lo"][0]
			var hi: Vector3 = col["hi"][0]
			var h0 := lo.dot(axis)
			var h1 := hi.dot(axis)
			var cvs := PackedInt32Array([add.call(lo)])
			var hs := PackedFloat32Array([h0])
			for h in levels:
				if float(h) > h0 + 1e-5 and float(h) < h1 - 1e-5 and float(h) - hs[hs.size() - 1] > 1e-5:
					cvs.append(add.call(lo.lerp(hi, (float(h) - h0) / (h1 - h0))))
					hs.append(float(h))
			cvs.append(add.call(hi))
			hs.append(h1)
			return [cvs, hs]
		var n_st := stations.size()
		var tris := []
		for c in (n_st if bool(wl["closed"]) else n_st - 1):
			for ca in stations[c][1]:
				for cb in stations[(c + 1) % n_st][0]:
					var ga: Array = col_pts.call(ca)
					var gb: Array = col_pts.call(cb)
					var A: PackedInt32Array = ga[0]
					var Ah: PackedFloat32Array = ga[1]
					var B: PackedInt32Array = gb[0]
					var Bh: PackedFloat32Array = gb[1]
					var lo_h := maxf(Ah[0], Bh[0])
					var hi_h := minf(Ah[Ah.size() - 1], Bh[Bh.size() - 1])
					if hi_h - lo_h < 1e-5:
						continue
					var ia := 0
					var ib := 0
					while ia + 1 < Ah.size() and Ah[ia + 1] <= lo_h + 1e-5:
						ia += 1
					while ib + 1 < Bh.size() and Bh[ib + 1] <= lo_h + 1e-5:
						ib += 1
					var ea := ia
					var eb := ib
					while ea + 1 < Ah.size() and Ah[ea] < hi_h - 1e-5:
						ea += 1
					while eb + 1 < Bh.size() and Bh[eb] < hi_h - 1e-5:
						eb += 1
					# (zipped up: both on together where their rows match - a quad - else the lower one on)
					while ia < ea or ib < eb:
						if ia < ea and ib < eb and absf(Ah[ia + 1] - Bh[ib + 1]) < 1e-5:
							tris.append([A[ia], B[ib], B[ib + 1]])
							tris.append([A[ia], B[ib + 1], A[ia + 1]])
							ia += 1
							ib += 1
						elif ib < eb and (ia >= ea or Bh[ib + 1] < Ah[ia + 1]):
							tris.append([A[ia], B[ib], B[ib + 1]])
							ib += 1
						else:
							tris.append([A[ia], B[ib], A[ia + 1]])
							ia += 1
		# (which way round: as the face's own triangles face, near the first one that has an area)
		var flip := false
		for tr in tris:
			var qa: Vector3 = OV[tr[0]]
			var qn := ((OV[tr[2]] as Vector3) - qa).cross((OV[tr[1]] as Vector3) - qa)
			if qn.length() < 1e-12:
				continue
			var qc := (qa + (OV[tr[1]] as Vector3) + (OV[tr[2]] as Vector3)) / 3.0
			var bd := INF
			var ref := Vector3.ZERO
			for ti in fl[fi]["tris"]:
				var tri: PackedInt32Array = T[ti]
				var tc: Vector3 = ((V[tri[0]] as Vector3) + V[tri[1]] + V[tri[2]]) / 3.0
				if tc.distance_squared_to(qc) < bd:
					bd = tc.distance_squared_to(qc)
					ref = ((V[tri[2]] as Vector3) - V[tri[0]]).cross((V[tri[1]] as Vector3) - V[tri[0]])
			flip = qn.dot(ref) < 0.0
			break
		var wt := PackedInt32Array()
		for tr in tris:
			if tr[0] == tr[1] or tr[1] == tr[2] or tr[0] == tr[2]:
				continue
			var pa: Vector3 = OV[tr[0]]
			if ((OV[tr[2]] as Vector3) - pa).cross((OV[tr[1]] as Vector3) - pa).length() < 1e-12:
				continue   # (no area: along a step)
			if flip:
				wt.append_array(PackedInt32Array([tr[0], tr[2], tr[1]]))
			else:
				wt.append_array(PackedInt32Array([tr[0], tr[1], tr[2]]))
		# (a wall made right: its edges all along its footprint, its quads not lying over each other -
		# else it keeps its own triangles)
		var ok := true
		for ci in wl["rails"]:
			for q in (cpts[ci] as PackedVector3Array):
				if _station_of(wl, to2.call(q)) < 0.0:
					ok = false
					break
		if ok:
			var dire := {}
			for i in range(0, wt.size(), 3):
				for j in 3:
					var ek := str([key(OV[wt[i + j]]), key(OV[wt[i + (j + 1) % 3]])])
					if dire.has(ek):
						ok = false
						break
					dire[ek] = true
				if not ok:
					break
		if not ok:
			continue
		OT.append_array(wt)
		done_faces[fi] = true

	# flat faces: filled from their edge points; others: their own triangles
	var EM: GDScript = load("res://scripts/editor/mesh/edit_mesh.gd")
	for fi in fl.size():
		if done_faces.has(fi):
			continue
		var f: Dictionary = fl[fi]
		var n: Vector3 = f["n"]
		var flat := n.length() > 1e-9
		if flat:
			for ti in f["tris"]:
				var tri: PackedInt32Array = T[ti]
				var tn: Vector3 = ((V[tri[2]] as Vector3) - V[tri[0]]).cross((V[tri[1]] as Vector3) - V[tri[0]])
				if tn.length() > 1e-12 and tn.normalized().dot(n.normalized()) < 0.995:
					flat = false
					break
		var loops := _loops(f["chains"].keys(), ends, chains) if flat else []
		var rings := []
		for lp in loops:
			var ring := []
			for c in lp:
				var vis: Array = (cv[int(c[0])] as Array).duplicate()
				if bool(c[1]):
					vis.reverse()
				if lp.size() > 1 and vis.size() > 1:
					vis.pop_back()
				ring.append_array(vis)
			if bool(chains[int(lp[0][0])].get("closed", false)) and lp.size() == 1 and ring.size() > 1 and ring[0] == ring[ring.size() - 1]:
				ring.pop_back()
			if ring.size() >= 3:
				rings.append(ring)
		var filled := false
		if flat and not rings.is_empty():
			var nn := n.normalized()
			var fu := CT._any_perp(nn)
			var fw := nn.cross(fu)
			var r3 := []
			for ring in rings:
				var pts := PackedVector3Array()
				for vi in ring:
					pts.append(OV[vi])
				r3.append(pts)
			var order := range(r3.size())
			order.sort_custom(func(x, y): return absf(CT._winding(r3[x], nn)) > absf(CT._winding(r3[y], nn)))
			var outer: PackedVector3Array = r3[order[0]]
			if CT._winding(outer, nn) < 0.0:
				outer.reverse()
			var holes := []
			for oi in range(1, order.size()):
				var h: PackedVector3Array = r3[order[oi]]
				if CT._winding(h, nn) > 0.0:
					h.reverse()
				holes.append(h)
			var kh: PackedVector3Array = CT.keyhole(outer, holes)
			var flat2 := PackedVector2Array()
			for q in kh:
				flat2.append(Vector2(q.dot(fu), q.dot(fw)))
			var tris: PackedInt32Array = EM.ear_clip(flat2)
			if tris.size() >= 3:
				for k in range(0, tris.size(), 3):
					var ia: int = add.call(kh[tris[k]])
					var ib: int = add.call(kh[tris[k + 1]])
					var ic: int = add.call(kh[tris[k + 2]])
					var pa: Vector3 = OV[ia]
					if ((OV[ic] as Vector3) - pa).cross((OV[ib] as Vector3) - pa).dot(nn) < 0.0:
						OT.append_array(PackedInt32Array([ia, ic, ib]))
					else:
						OT.append_array(PackedInt32Array([ia, ib, ic]))
				filled = true
		if not filled:
			for ti in f["tris"]:
				var tri: PackedInt32Array = T[ti]
				OT.append_array(PackedInt32Array([add.call(V[tri[0]]), add.call(V[tri[1]]), add.call(V[tri[2]])]))
	var pv := PackedVector3Array()
	for q in OV:
		pv.append(q)
	return {"v": pv, "t": OT, "chains": cv, "axis": [axis.x, axis.y, axis.z]}


## Where point `p` is along chain polyline `poly` (its distance along it).
static func _along(poly: PackedVector3Array, p: Vector3, closed: bool) -> float:
	var best := INF
	var at_ := 0.0
	var run := 0.0
	var n := poly.size()
	for i in (n if closed else n - 1):
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var c := Geometry3D.get_closest_point_to_segment(p, a, b)
		var d := c.distance_squared_to(p)
		if d < best - 1e-14:
			best = d
			at_ = run + a.distance_to(c)
		run += a.distance_to(b)
	return at_


## A wall's footprint - its edges seen along the axis: the nodes in order along it (2D keys and
## points), and its rails (the chains round it that run along it, not up it). {} - not one line.
static func _footprint(cis: Array, cpts: Array, chains: Array, to2: Callable) -> Dictionary:
	# (the rails - the edges running along the wall, not up it - seen along the axis; the footprint:
	# the longest one, carried on by any that goes on from its ends; the rest lie along it)
	var rails := []
	var lines := {}
	for ci in cis:
		var pts: PackedVector3Array = cpts[ci]
		var p2 := PackedVector2Array()
		for q in pts:
			var v2: Vector2 = to2.call(q)
			if p2.is_empty() or p2[p2.size() - 1].distance_to(v2) > 1e-6:
				p2.append(v2)
		var closed := bool(chains[ci].get("closed", false))
		if closed and p2.size() > 1:
			p2.append(p2[0])
		var extent := 0.0
		for k in p2.size() - 1:
			extent += p2[k].distance_to(p2[k + 1])
		if extent < 1e-4:
			continue   # (it runs up the wall: a side)
		rails.append(ci)
		lines[ci] = [p2, extent]
	if rails.is_empty():
		return {}
	var longest: int = rails[0]
	for ci in rails:
		if lines[ci][1] > lines[longest][1]:
			longest = ci
	var fp: PackedVector2Array = (lines[longest][0] as PackedVector2Array).duplicate()
	var used := {longest: true}
	var grew := true
	while grew:
		grew = false
		if fp.size() > 2 and fp[0].distance_to(fp[fp.size() - 1]) < 1e-5:
			break   # (round: closed)
		for ci in rails:
			if used.has(ci):
				continue
			var l: PackedVector2Array = lines[ci][0]
			var a := l[0]
			var b := l[l.size() - 1]
			var head := fp[0]
			var tail := fp[fp.size() - 1]
			# (only one that goes beyond: its middle and far end off the footprint so far - one lying
			# along it, a rail above or below, isn't a continuation)
			var mid_off := _off_line(fp, l[l.size() / 2])
			if not mid_off:
				continue
			var ext := PackedVector2Array()
			if a.distance_to(tail) < 1e-5:
				ext = l.slice(1)
				fp.append_array(ext)
			elif b.distance_to(tail) < 1e-5:
				var r := l.duplicate()
				r.reverse()
				fp.append_array(r.slice(1))
				ext = r
			elif b.distance_to(head) < 1e-5:
				var nf := l.slice(0, l.size() - 1)
				nf.append_array(fp)
				fp = nf
				ext = l
			elif a.distance_to(head) < 1e-5:
				var r := l.duplicate()
				r.reverse()
				var nf := r.slice(0, r.size() - 1)
				nf.append_array(fp)
				fp = nf
				ext = r
			if not ext.is_empty():
				used[ci] = true
				grew = true
	var closed := fp.size() > 2 and fp[0].distance_to(fp[fp.size() - 1]) < 1e-5
	if closed:
		fp.remove_at(fp.size() - 1)
	var s := PackedFloat32Array([0.0])
	for k in range(1, fp.size()):
		s.append(s[k - 1] + fp[k - 1].distance_to(fp[k]))
	var total := s[s.size() - 1] + (fp[fp.size() - 1].distance_to(fp[0]) if closed else 0.0)
	var rclosed := {}
	for ci in rails:
		rclosed[ci] = bool(chains[ci].get("closed", false))
	return {"nodes": fp, "s": s, "total": total, "closed": closed, "rails": rails, "rclosed": rclosed}


## Point `p` isn't on polyline `fp` (beyond a hair).
static func _off_line(fp: PackedVector2Array, p: Vector2) -> bool:
	for k in fp.size() - 1:
		if Geometry2D.get_closest_point_to_segment(p, fp[k], fp[k + 1]).distance_to(p) < 1e-5:
			return false
	return true


## The places along a wall where it has columns: its nodes (corners, and where its edges bend), every
## `L` between them, and wherever its edges have a point already (another face's).
static func _wall_stations(wl: Dictionary, cps: Array, to2: Callable, L: float) -> PackedFloat32Array:
	var nodes: PackedVector2Array = wl["nodes"]
	var s: PackedFloat32Array = wl["s"]
	var total: float = wl["total"]
	var st := []
	for x in s:
		st.append(x)
	var n := nodes.size()
	var segs := n if bool(wl["closed"]) else n - 1
	for i in segs:
		var a := s[i]
		var b := total if i == n - 1 else s[i + 1]
		var cnt := maxi(1, ceili((b - a) / L))
		for k in range(1, cnt):
			st.append(a + (b - a) * k / cnt)
	for ci in wl["rails"]:
		for q in (cps[ci] as Dictionary).values():
			var x := _station_of(wl, to2.call(q))
			if x >= 0.0:
				st.append(x)
	st.sort()
	var out := PackedFloat32Array()
	for x in st:
		if out.is_empty() or x - out[out.size() - 1] > 1e-5:
			out.append(x)
	if bool(wl["closed"]) and out.size() > 1 and total - out[out.size() - 1] < 1e-5:
		out.remove_at(out.size() - 1)
	return out


## Where 2D point `p` is along a wall's footprint (-1: not on it).
static func _station_of(wl: Dictionary, p: Vector2) -> float:
	var nodes: PackedVector2Array = wl["nodes"]
	var s: PackedFloat32Array = wl["s"]
	var n := nodes.size()
	var best := 1e-4
	var out := -1.0
	for i in (n if bool(wl["closed"]) else n - 1):
		var a := nodes[i]
		var b := nodes[(i + 1) % n]
		var c := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := c.distance_to(p)
		if d < best:
			best = d
			out = s[i] + a.distance_to(c)
	return out


## The 2D point at station `x` along a wall's footprint, and its segment.
static func _footprint_at(wl: Dictionary, x: float) -> Array:
	var nodes: PackedVector2Array = wl["nodes"]
	var s: PackedFloat32Array = wl["s"]
	var n := nodes.size()
	var total: float = wl["total"]
	for i in (n if bool(wl["closed"]) else n - 1):
		var a := s[i]
		var b := total if i == n - 1 else s[i + 1]
		if x <= b + 1e-7:
			var t := clampf((x - a) / maxf(b - a, 1e-9), 0.0, 1.0)
			return [nodes[i].lerp(nodes[(i + 1) % n], t), i]
	return [nodes[n - 1], n - 1]


## The wall's columns at station `x`: [{lo: [point, chain], hi: [point, chain]}] - one, or two where it
## steps (just before and just after: the edges either side of the station).
static func _columns_at(wl: Dictionary, x: float, cpts: Array, to2: Callable, axis: Vector3) -> Array:
	var total: float = wl["total"]
	var per_side := []
	for dx in [-1e-4, 1e-4]:
		var xs: float = x + dx
		if bool(wl["closed"]):
			xs = fposmod(xs, total)
		elif xs < 0.0 or xs > total:
			per_side.append([])
			continue
		var q: Vector2 = _footprint_at(wl, xs)[0]
		var q0: Vector2 = _footprint_at(wl, x)[0]
		var hits := []   # [point, chain, height] - every edge crossing this spot
		for ci in wl["rails"]:
			var pts: PackedVector3Array = cpts[ci]
			var rc := bool(wl["rclosed"].get(ci, false))
			for i in pts.size() - (0 if rc else 1):
				var a: Vector3 = pts[i]
				var b: Vector3 = pts[(i + 1) % pts.size()]
				var a2: Vector2 = to2.call(a)
				var b2: Vector2 = to2.call(b)
				var c := Geometry2D.get_closest_point_to_segment(q, a2, b2)
				if c.distance_to(q) > 2e-4:
					continue
				var t := clampf((q0 - a2).dot(b2 - a2) / maxf((b2 - a2).length_squared(), 1e-18), 0.0, 1.0)
				var p := a.lerp(b, t)
				hits.append([p, ci, p.dot(axis)])
		hits.sort_custom(func(u, v): return float(u[2]) < float(v[2]))
		var uniq := []
		for hp in hits:
			if uniq.is_empty() or float(hp[2]) - float(uniq[uniq.size() - 1][2]) > 1e-6:
				uniq.append(hp)
		# (each stretch between two crossings that's on the face: a column - none across a hole or a notch)
		var segs := []
		var tri2: Array = wl.get("tri2", [])
		for k in uniq.size() - 1:
			var h0 := float(uniq[k][2])
			var h1 := float(uniq[k + 1][2])
			if tri2.is_empty() or _on_face2(tri2, xs, (h0 + h1) * 0.5, total, bool(wl["closed"])):
				segs.append({"lo": [uniq[k][0], uniq[k][1]], "hi": [uniq[k + 1][0], uniq[k + 1][1]]})
		if tri2.is_empty() and segs.size() > 1:
			segs = [{"lo": segs[0]["lo"], "hi": segs[segs.size() - 1]["hi"]}]
		per_side.append(segs)
	var same: bool = per_side[0].size() == per_side[1].size()
	if same:
		for k in per_side[0].size():
			if (per_side[0][k]["lo"][0] as Vector3).distance_to(per_side[1][k]["lo"][0]) > 1e-6 or (per_side[0][k]["hi"][0] as Vector3).distance_to(per_side[1][k]["hi"][0]) > 1e-6:
				same = false
				break
	var out := []
	if same:
		for sg in per_side[0]:
			sg["side"] = 0   # (no step here: one column)
			out.append(sg)
		return out
	for k in 2:
		for sg in per_side[k]:
			sg["side"] = -1 if k == 0 else 1
			out.append(sg)
	return out


## (s, h) - along a wall, up it - on its flattened triangles.
static func _on_face2(tri2: Array, s: float, h: float, total: float, closed: bool) -> bool:
	for t2: PackedVector2Array in tri2:
		for sx in ([s, s + total] if closed else [s]):
			if Geometry2D.point_is_inside_triangle(Vector2(sx, h), t2[0], t2[1], t2[2]):
				return true
	return false


# --- a baked solid's edges split and joined (its curves separated or merged: its mesh as it is) ------

## Chain `ci` of baked solid `spec` split into pieces, its mesh untouched: `pieces` [[curve id, from,
## to]...] - each piece's stretch of the old chain as places along it (to < from: round past its start,
## a closed chain). The first piece takes the chain's place, the rest are added. Each edge point on a
## piece is put on it at its place within the piece (a point where two pieces meet: on both). The
## spec's ids follow; its c0 is the caller's (the curves now).
static func split_chain(spec: Dictionary, ci: int, pieces: Array) -> void:
	var chains: Array = spec["chains"]
	var old: Dictionary = chains[ci]
	var closed := bool(old.get("closed", false))
	var fv: Array = spec["fv"]
	var out := []
	var on_old := []
	for e in fv:
		if int(e[1]) == ci:
			on_old.append(e)
		else:
			out.append(e)
	var cis := []
	for k in pieces.size():
		var nci := ci if k == 0 else chains.size()
		var ch := {"id": int(pieces[k][0]), "closed": false, "pts": [], "t": []}
		if k == 0:
			chains[ci] = ch
		else:
			chains.append(ch)
		cis.append(nci)
	var span := func(t: float, a: float, b: float) -> float:
		# (t's place within a..b, -1: outside it)
		var bb := b if b > a else b + 1.0
		var tt := t
		if closed and tt < a - 1e-6:
			tt += 1.0
		if tt < a - 1e-6 or tt > bb + 1e-6:
			return -1.0
		return clampf((tt - a) / maxf(bb - a, 1e-9), 0.0, 1.0)
	for k in pieces.size():
		var a := float(pieces[k][0 + 1])
		var b := float(pieces[k][2])
		for e in on_old:
			var w: float = span.call(float(e[2]), a, b)
			if w >= 0.0:
				out.append([int(e[0]), int(cis[k]), w])
		# (the traced points too, as the bake had them)
		var pts: Array = old.get("pts", [])
		var ts: Array = old.get("t", [])
		for m in mini(pts.size(), ts.size()):
			var w: float = span.call(float(ts[m]), a, b)
			if w >= 0.0:
				(chains[cis[k]]["pts"] as Array).append(pts[m])
				(chains[cis[k]]["t"] as Array).append(w)
	spec["fv"] = out
	var ids := []
	for ch in chains:
		ids.append(int(ch["id"]))
	spec["ids"] = ids


## Chains `ca` and `cb` of baked solid `spec` made one (`id`), its mesh untouched: `ca` run forwards
## (backwards when `ra`) then `cb` (backwards when `rb`) - where they meet one point; `la`, `lb`: their
## lengths (each one's share of the joined chain). `cb` taken out (the chains after it move up one).
## Both the same chain: closed (its ends one point).
static func merge_chains(spec: Dictionary, ca: int, cb: int, ra: bool, rb: bool, la: float, lb: float, id: int) -> void:
	var chains: Array = spec["chains"]
	var fv: Array = spec["fv"]
	if ca == cb:
		chains[ca]["closed"] = true
		chains[ca]["id"] = id
		var seen := {}
		var keep := []
		for e in fv:
			if int(e[1]) == ca:
				var tt := float(e[2])
				if tt > 1.0 - 1e-6:
					tt = 0.0
				if seen.has(int(e[0])):
					continue
				seen[int(e[0])] = true
				keep.append([int(e[0]), ca, tt])
			else:
				keep.append(e)
		spec["fv"] = keep
	else:
		var s := la / maxf(la + lb, 1e-9)
		var out := []
		var seen := {}
		for e in fv:
			var c := int(e[1])
			var tt := float(e[2])
			if c == ca:
				tt = (1.0 - tt if ra else tt) * s
			elif c == cb:
				tt = s + (1.0 - tt if rb else tt) * (1.0 - s)
			else:
				out.append([int(e[0]), c if c < cb else c - 1, tt])
				continue
			if seen.has(int(e[0])):
				continue   # (the point where they meet: once)
			seen[int(e[0])] = true
			out.append([int(e[0]), ca if ca < cb else ca - 1, tt])
		var A: Dictionary = chains[ca]
		var B: Dictionary = chains[cb]
		var pts := []
		var ts := []
		for pr in [[A, ra, 0.0, s], [B, rb, s, 1.0 - s]]:
			var P: Array = (pr[0] as Dictionary).get("pts", [])
			var T: Array = (pr[0] as Dictionary).get("t", [])
			for m in mini(P.size(), T.size()):
				pts.append(P[m])
				ts.append(float(pr[2]) + (1.0 - float(T[m]) if pr[1] else float(T[m])) * float(pr[3]))
		A["id"] = id
		A["pts"] = pts
		A["t"] = ts
		A["closed"] = false
		chains.remove_at(cb)
		spec["fv"] = out
	var ids := []
	for ch in chains:
		ids.append(int(ch["id"]))
	spec["ids"] = ids


## A mesh's triangles made even inside its faces, its shape kept: `rounds` of (1) flipping the diagonal of two
## triangles whose opposite corners together pass 180 degrees (never across an edge of the solid - both its
## ends edge points - and only when neither triangle turns over), and (2) sliding each point that isn't an edge
## point towards its neighbours' middle along the surface (not off it). Long thin triangles - a converted
## model's, made finer - become even ones; nothing folds. `fv` the edge points. {v, t}.
static func even_faces(v_in: PackedVector3Array, t_in: PackedInt32Array, fv: Array, rounds := 4, flips := true) -> Dictionary:
	var v := v_in.duplicate()
	var t := t_in.duplicate()
	var fixed := {}
	for e in fv:
		fixed[int(e[0])] = true
	# (the open border's points stay too)
	var cnt := {}
	for i in range(0, t.size(), 3):
		for j in 3:
			var k := _pk(t[i + j], t[i + (j + 1) % 3])
			cnt[k] = int(cnt.get(k, 0)) + 1
	for k in cnt:
		if int(cnt[k]) == 1:
			var ab := _unpk(k)
			fixed[ab[0]] = true
			fixed[ab[1]] = true
	for round_ in rounds:
		# (1) flips (not on a mesh of quads: a flip breaks two of them)
		for pass_ in (2 if flips else 0):
			var by_e := {}
			for i in range(0, t.size(), 3):
				for j in 3:
					var k := _pk(t[i + j], t[i + (j + 1) % 3])
					if not by_e.has(k):
						by_e[k] = []
					by_e[k].append(i)
			var flipped := 0
			var done := {}
			for k in by_e:
				var ts: Array = by_e[k]
				if ts.size() != 2 or done.has(ts[0]) or done.has(ts[1]):
					continue
				var ab := _unpk(k)
				var a := ab[0]
				var b := ab[1]
				if fixed.has(a) and fixed.has(b):
					continue   # (an edge of the solid, or its border: kept)
				var i0: int = ts[0]
				var i1: int = ts[1]
				var c := -1
				var d := -1
				for j in 3:
					if t[i0 + j] != a and t[i0 + j] != b:
						c = t[i0 + j]
					if t[i1 + j] != a and t[i1 + j] != b:
						d = t[i1 + j]
				if c < 0 or d < 0 or c == d:
					continue
				var ang_c := (v[a] - v[c]).angle_to(v[b] - v[c])
				var ang_d := (v[a] - v[d]).angle_to(v[b] - v[d])
				if ang_c + ang_d <= PI + 0.05:
					continue
				# the two triangles as they'd be: c d a and d c b, each turned as its old one was
				var n0 := (v[t[i0 + 1]] - v[t[i0]]).cross(v[t[i0 + 2]] - v[t[i0]])
				var n1 := (v[t[i1 + 1]] - v[t[i1]]).cross(v[t[i1 + 2]] - v[t[i1]])
				var x0 := PackedInt32Array([c, d, a])
				var x1 := PackedInt32Array([d, c, b])
				var m0 := (v[x0[1]] - v[x0[0]]).cross(v[x0[2]] - v[x0[0]])
				if m0.dot(n0 + n1) < 0.0:
					x0 = PackedInt32Array([c, a, d])
					x1 = PackedInt32Array([d, b, c])
					m0 = (v[x0[1]] - v[x0[0]]).cross(v[x0[2]] - v[x0[0]])
				var m1 := (v[x1[1]] - v[x1[0]]).cross(v[x1[2]] - v[x1[0]])
				var nn := (n0 + n1).normalized()
				if m0.length_squared() < 1e-24 or m1.length_squared() < 1e-24 or m0.normalized().dot(nn) < 0.5 or m1.normalized().dot(nn) < 0.5:
					continue
				for j in 3:
					t[i0 + j] = x0[j]
					t[i1 + j] = x1[j]
				done[i0] = true
				done[i1] = true
				flipped += 1
			if flipped == 0:
				break
		# (2) slides along the surface
		var nb := {}
		var vn := PackedVector3Array()
		vn.resize(v.size())
		for i in range(0, t.size(), 3):
			var n := (v[t[i + 1]] - v[t[i]]).cross(v[t[i + 2]] - v[t[i]])
			for j in 3:
				vn[t[i + j]] += n
				var a := t[i + j]
				if not nb.has(a):
					nb[a] = {}
				nb[a][t[i + (j + 1) % 3]] = true
				nb[a][t[i + (j + 2) % 3]] = true
		var nv := v.duplicate()
		for a in nb:
			if fixed.has(a):
				continue
			var acc := Vector3.ZERO
			for o in nb[a]:
				acc += v[o]
			var target: Vector3 = acc / (nb[a] as Dictionary).size()
			var n := vn[a].normalized()
			var dv: Vector3 = target - v[a]
			dv -= n * dv.dot(n)   # (along the surface)
			nv[a] = v[a] + dv * 0.5
		v = nv
	return {"v": v, "t": t}


## A mesh made of quads (each two triangles sharing their longest side, lying nearly flat), its shape kept:
## its triangles paired into quads wherever two lie flat together across their longest side (not across an
## edge of the solid), then split as a subdivision surface's first step without its smoothing - a point at
## each side's middle and each face's middle: a quad four quads, a lone triangle three - every face a quad;
## again while a side's longer than `max_len` (up to `max_quads`). A new point at the middle of an edge's side
## (both its ends that edge's points) joins it. `closed`: each edge closed. [v, t, fv].
static func quadify(v_in: PackedVector3Array, t_in: PackedInt32Array, fv_in: Array, closed: Array, max_len: float, max_quads: int) -> Array:
	var v := v_in.duplicate()
	var fv := fv_in.duplicate(true)
	var faces := _pair_faces(v, t_in, fv)
	for level in 4:
		var longest := 0.0
		for f in faces:
			for j in (f as Array).size():
				longest = maxf(longest, v[f[j]].distance_to(v[f[(j + 1) % (f as Array).size()]]))
		var n_after := 0
		for f in faces:
			n_after += (f as Array).size()
		if level > 0 and (longest <= max_len or n_after > max_quads):
			break
		var on := {}
		for e in fv:
			if not on.has(int(e[0])):
				on[int(e[0])] = {}
			on[int(e[0])][int(e[1])] = float(e[2])
		var mid := {}
		var mid_of := func(a: int, b: int) -> int:
			var k := _pk(a, b)
			if mid.has(k):
				return mid[k]
			var m := v.size()
			v.append((v[a] + v[b]) * 0.5)
			mid[k] = m
			if on.has(a) and on.has(b):
				var best_c := -1
				var best_d := INF
				var best_t := 0.0
				for ci in on[a]:
					if not (on[b] as Dictionary).has(ci):
						continue
					var ta: float = on[a][ci]
					var tb: float = on[b][ci]
					var d := absf(ta - tb)
					var tm := (ta + tb) * 0.5
					if int(ci) < closed.size() and bool(closed[int(ci)]) and d > 0.5:
						d = 1.0 - d
						tm = fposmod(tm + 0.5, 1.0)
					if d < best_d:
						best_d = d
						best_c = int(ci)
						best_t = tm
				if best_c >= 0:
					fv.append([m, best_c, best_t])
			return m
		var nf := []
		for f: Array in faces:
			var c := Vector3.ZERO
			for x in f:
				c += v[x]
			v.append(c / f.size())
			var fc := v.size() - 1
			var n := f.size()
			for j in n:
				var a: int = f[j]
				var prev: int = mid_of.call(f[(j - 1 + n) % n], a)
				var nxt: int = mid_of.call(a, f[(j + 1) % n])
				nf.append([a, nxt, fc, prev])
		faces = nf
	return [v, _faces_to_tris(v, faces), fv]


## Triangles `t` as faces: two paired into a quad (sharing their longest side, lying nearly flat together,
## that side not one of the solid's edges), the rest left triangles. [[corners in order]...].
static func _pair_faces(v: PackedVector3Array, t: PackedInt32Array, fv: Array) -> Array:
	# (triangles side by side made quads - best first: across each side that isn't one of the solid's edges,
	# the two triangles there scored by how square the quad they'd make is (convex, nearly flat), and the
	# squarest pairs taken first, each triangle once)
	var nt := t.size() / 3
	# (the solid's edges as sides of the mesh: points next to each other along each one - a side between two
	# points of one edge that aren't neighbours along it, a corner quad's diagonal, isn't one of them)
	var edge_sides := _chain_sides_round(fv)
	var by_e := {}
	var nrm := []
	for i in nt:
		for j in 3:
			var k := _pk(t[i * 3 + j], t[i * 3 + (j + 1) % 3])
			if not by_e.has(k):
				by_e[k] = []
			by_e[k].append(i)
		var n := (v[t[i * 3 + 1]] - v[t[i * 3]]).cross(v[t[i * 3 + 2]] - v[t[i * 3]])
		nrm.append(n.normalized() if n.length_squared() > 1e-24 else Vector3.ZERO)
	var cands := []   # [score, i, partner, x, q, y, pp]
	for k in by_e:
		var tl: Array = by_e[k]
		if tl.size() != 2:
			continue
		var i: int = tl[0]
		var o: int = tl[1]
		if (nrm[i] as Vector3).dot(nrm[o]) < 0.85:
			pair_why["bent"] = int(pair_why.get("bent", 0)) + 1
			continue
		var ab := _unpk(k)
		var feature := edge_sides.has(k)   # (one of the solid's edges: not a quad's diagonal)
		if feature:
			pair_why["edge"] = int(pair_why.get("edge", 0)) + 1
			continue
		# (triangle i: x -> y shared, pp its third point; the partner's third point q: the quad x q y pp)
		var x := -1
		var y := -1
		var pp := -1
		for j in 3:
			var a := t[i * 3 + j]
			var b := t[i * 3 + (j + 1) % 3]
			if _pk(a, b) == k:
				x = a
				y = b
				pp = t[i * 3 + (j + 2) % 3]
		var q := -1
		for j in 3:
			var c := t[o * 3 + j]
			if c != x and c != y:
				q = c
		var quad := [x, q, y, pp]
		var worst := 0.0
		var convex := true
		var qn: Vector3 = (nrm[i] as Vector3) + (nrm[o] as Vector3)
		for m in 4:
			var p0: Vector3 = v[quad[(m + 3) % 4]]
			var p1: Vector3 = v[quad[m]]
			var p2: Vector3 = v[quad[(m + 1) % 4]]
			var d0 := p0 - p1
			var d1 := p2 - p1
			if d0.length_squared() < 1e-24 or d1.length_squared() < 1e-24:
				convex = false
				break
			worst = maxf(worst, absf(rad_to_deg(d0.angle_to(d1)) - 90.0))
			if d1.cross(d0).dot(qn) < 0.0:
				convex = false
		if not convex or worst > 80.0:
			pair_why["dented" if not convex else "skewed"] = int(pair_why.get("dented" if not convex else "skewed", 0)) + 1
			continue
		# (the side shared the longest of both triangles - how a quad's own diagonal looks: those first)
		var kl := v[ab[0]].distance_squared_to(v[ab[1]])
		var diag := true
		for tt in [i, o]:
			for j in 3:
				if v[t[tt * 3 + j]].distance_squared_to(v[t[tt * 3 + (j + 1) % 3]]) > kl * 1.0001:
					diag = false
		cands.append([worst - (1000.0 if diag else 0.0), i, o, x, q, y, pp])
	cands.sort_custom(func(p, r): return float(p[0]) < float(r[0]))
	var used := PackedByteArray()
	used.resize(nt)
	var faces := []
	for c in cands:
		if used[c[1]] == 1 or used[c[2]] == 1:
			continue
		used[c[1]] = 1
		used[c[2]] = 1
		faces.append([c[3], c[4], c[5], c[6]])
	for i in nt:
		if used[i] == 0:
			faces.append([t[i * 3], t[i * 3 + 1], t[i * 3 + 2]])
	return faces


## Faces (quads, triangles; corners in order) as triangles - a quad two, split along its longer diagonal (so
## it reads as one quad: two triangles sharing their longest side).
static func _faces_to_tris(v: PackedVector3Array, faces: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for f: Array in faces:
		if f.size() == 3:
			out.append_array(PackedInt32Array([f[0], f[1], f[2]]))
		elif f.size() == 4:
			if v[f[0]].distance_squared_to(v[f[2]]) >= v[f[1]].distance_squared_to(v[f[3]]):
				out.append_array(PackedInt32Array([f[0], f[1], f[2], f[0], f[2], f[3]]))
			else:
				out.append_array(PackedInt32Array([f[1], f[2], f[3], f[1], f[3], f[0]]))
	return out
