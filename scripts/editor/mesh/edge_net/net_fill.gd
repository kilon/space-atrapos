extends "res://scripts/editor/mesh/edge_net/net_quads.gd"
## EdgeNet 5/7 - one face filled with quads: grids, rings, annuli, an n-sided face round one pole, and the
## harmonic maps that lay them on the surface.
## EdgeNet is one class in a chain of files, each extending the one before: edge_net/net_trace < net_caps <
## net_tidy < net_quads < net_fill < net_rims < edge_net.gd. Call it all through edge_net.gd (EdgeNet / EN);
## a function may call any in its own file or the files below it. The settings (static vars) are in net_trace.

## (grid_faces, the fill pass) The field-aligned fill tried on a face the templates laid out (`grid`: {v, t}):
## true - it scores better by fill_margin (fill_out_v / fill_out_t hold it); else everything as it was.
static func _fill_wins(v: PackedVector3Array, t: PackedInt32Array, tris: Array, on: Dictionary, new_of: Dictionary, add_fv: Callable, out_v: PackedVector3Array, out_t: PackedInt32Array, L: float, rim_split: Dictionary, rim_inner: Dictionary, grid: Dictionary, f: int, fv_out: Array, fv_seen: Dictionary) -> bool:
	var gs := _local_score(grid["v"], grid["t"])
	if gs >= fill_skip_above:
		return false   # (a grid already that clean: kept, no fill tried)
	var had := new_of.duplicate()
	var fv_had := fv_out.size()
	if _fill_kept_face(v, t, tris, on, new_of, add_fv, out_v, out_t, L, rim_split, rim_inner):
		var fs := _local_score(fill_out_v, fill_out_t)
		grid_log.append([f, "fill vs grid", 0, "", "", "fill %.1f grid %.1f" % [fs, gs], [0, 0, 0]])
		if fs > gs + fill_margin:
			fill_won += 1
			return true
	if new_of.size() != had.size():
		new_of.clear()   # (rim points the fill added: gone with it)
		new_of.merge(had)
	for i in range(fv_had, fv_out.size()):
		fv_seen.erase(str(fv_out[i][0]) + "_" + str(fv_out[i][1]))   # (and their places on the edges - else they'd
	fv_out.resize(fv_had)   # name points the grid gives other ids, or none)
	return false


## (grid_faces) A face's layout scored on its own (topo_score: its rim samples count as edge points): triangles
## `tt` (vertex ids into vv).
static func _local_score(vv: PackedVector3Array, tt: PackedInt32Array) -> float:
	var loc := {}
	var lv := PackedVector3Array()
	var lt := PackedInt32Array()
	for x in tt:
		if not loc.has(x):
			loc[x] = lv.size()
			lv.append(vv[x])
		lt.append(loc[x])
	var fv := []
	# (the rim's points: edge points)
	var cnt := {}
	for i in range(0, lt.size(), 3):
		for j in 3:
			var a := lt[i + j]
			var b := lt[i + (j + 1) % 3]
			var k := Vector2i(mini(a, b), maxi(a, b))
			cnt[k] = int(cnt.get(k, 0)) + 1
	var seen := {}
	for e in fv:
		seen[e[0]] = true
	for k: Vector2i in cnt:
		if int(cnt[k]) == 1:
			for x in [k.x, k.y]:
				if not seen.has(x):
					seen[x] = true
					fv.append([x, 0, 0.0])
	var TS: GDScript = load("res://scripts/editor/mesh/topo_score.gd")
	var pt0 := Time.get_ticks_usec()
	var sc := float(TS.score(lv, lt, fv, [{"id": 0, "closed": true}])["score"])
	prof["local_score"] = float(prof.get("local_score", 0.0)) + (Time.get_ticks_usec() - pt0) / 1000.0
	return sc


static func _rev(ps: Array, closed: bool) -> Array:
	var r := ps.duplicate()
	r.reverse()
	if closed:
		# (a loop the other way round, from the same first point)
		r.push_front(r.pop_back())
	return r


## (grid_faces) One face's grid: the face's triangles `tris` of v / t mapped onto a square (its boundary
## samples `bpts` - vertices of out_v - along its sides: na from bpts[i0], nb, na, nb), a grid of na x nb
## quads laid there and mapped back onto the face. {t, v: out_v with its inner points added} ({} - none).
static func _face_grid(v: PackedVector3Array, t: PackedInt32Array, tris: Array, bpts: Array, out_v: PackedVector3Array, i0: int, na: int, nb: int, L: float) -> Dictionary:
	var N := bpts.size()
	# (a face whose boundary is short for its size - a dome round a small rim - can't be one even grid: its
	# rows end on the boundary. Not made so: {})
	var area := 0.0
	for ti in tris:
		area += (v[t[ti * 3 + 1]] - v[t[ti * 3]]).cross(v[t[ti * 3 + 2]] - v[t[ti * 3]]).length() * 0.5
	if float(na * nb) < 0.5 * area / (L * L) and mini(na, nb) > 3:   # (a strip: its width is its width)
		grid_why = "too coarse: %d x %d for %.0f" % [na, nb, area / (L * L)]
		return {}
	# the face's own vertices; its boundary loop (old vertices) by place along the samples
	var verts := {}
	for ti in tris:
		for j in 3:
			verts[t[ti * 3 + j]] = true
	var loc := _face_local(t, tris)
	var bnd: Dictionary = loc["bnd"]
	var nbrs: Dictionary = loc["nbrs"]
	# each sample's place on a rectangle shaped like the grid (na by nb - a unit square squeezes a long face
	# and its points miss it): side 0 along u from (0, 0), side 1 up v, ...
	var rx := float(na) / maxi(na, nb)
	var ry := float(nb) / maxi(na, nb)
	var sq := PackedVector2Array()
	sq.resize(N)
	for k in N:
		var r := (k - i0 + N) % N
		if r <= na:
			sq[k] = Vector2(float(r) / na * rx, 0.0)
		elif r <= na + nb:
			sq[k] = Vector2(rx, float(r - na) / nb * ry)
		elif r <= 2 * na + nb:
			sq[k] = Vector2((1.0 - float(r - na - nb) / na) * rx, ry)
		else:
			sq[k] = Vector2(0.0, (1.0 - float(r - 2 * na - nb) / nb) * ry)
	# the old rim's points placed along the new rim by how far along it they are
	var rp := _rim_places(v, t, tris, bpts, out_v)
	var uv := {}
	for vi in bnd:
		if rp.has(vi):
			var kk := int(rp[vi].x)
			uv[vi] = sq[kk].lerp(sq[(kk + 1) % N], rp[vi].y)
		else:
			var q := v[vi]
			var bestd := INF
			var place := Vector2.ZERO
			for k in N:
				var a := out_v[bpts[k]]
				var b := out_v[bpts[(k + 1) % N]]
				var ab := b - a
				var s := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1e-18), 0.0, 1.0)
				var d := (a + ab * s).distance_squared_to(q)
				if d < bestd:
					bestd = d
					place = sq[k].lerp(sq[(k + 1) % N], s)
			uv[vi] = place   # (a hole's rim: by nearness)
	# the inside: by cotangent weights (a plain average warps an uneven triangulation)
	_harmonic_cot(v, t, tris, bnd, uv)
	# the face's triangles in the square, bucketed for finding the one under a grid point
	var B := 24
	var buckets := {}
	for ti in tris:
		var a: Vector2 = uv[t[ti * 3]]
		var b: Vector2 = uv[t[ti * 3 + 1]]
		var c: Vector2 = uv[t[ti * 3 + 2]]
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		for bx in range(clampi(int(lo.x * B), 0, B - 1), clampi(int(hi.x * B), 0, B - 1) + 1):
			for by in range(clampi(int(lo.y * B), 0, B - 1), clampi(int(hi.y * B), 0, B - 1) + 1):
				var key := bx * B + by
				if not buckets.has(key):
					buckets[key] = []
				buckets[key].append(ti)
	var fnrm := _face_normals(v, t, tris)
	var surf := func(p: Vector2) -> Vector3:
		var key := clampi(int(p.x * B), 0, B - 1) * B + clampi(int(p.y * B), 0, B - 1)
		var hit := _uv_nearest(uv, t, buckets.get(key, []), p)
		var best_ti: int = hit[0]
		var best_w: Vector3 = hit[1]
		var best_out: float = hit[2]
		if best_ti < 0:
			return Vector3.INF
		var w := best_w.clamp(Vector3.ZERO, Vector3.ONE)
		w /= maxf(w.x + w.y + w.z, 1e-12)
		return _on_surface(v, t, best_ti, w, fnrm)   # (on the smooth surface, not its facets)
	# the grid's points: its border the samples, its inside mapped back
	var gid := func(i: int, j: int) -> int:
		if j == 0:
			return bpts[(i0 + i) % N]
		if i == na:
			return bpts[(i0 + na + j) % N]
		if j == nb:
			return bpts[(i0 + na + nb + (na - i)) % N]
		if i == 0:
			return bpts[(i0 + 2 * na + nb + (nb - j)) % N]
		return -1
	var inner_id := {}
	for i in range(1, na):
		for j in range(1, nb):
			var q: Vector3 = surf.call(Vector2(float(i) / na * rx, float(j) / nb * ry))
			if q == Vector3.INF:
				var ulo := Vector2(INF, INF)
				var uhi := -ulo
				for vi in uv:
					ulo = ulo.min(uv[vi])
					uhi = uhi.max(uv[vi])
				grid_why = "a grid point off the face (%d, %d of %d x %d; map %s..%s; %d tris, %d inner)" % [i, j, na, nb, str(ulo), str(uhi), tris.size(), uv.size() - bnd.size()]
				return {}
			inner_id[i * (nb + 1) + j] = out_v.size()
			out_v.append(q)
	var at := func(i: int, j: int) -> int:
		var g: int = gid.call(i, j)
		return g if g >= 0 else int(inner_id[i * (nb + 1) + j])
	# facing: as the face's own triangles do
	var fn := Vector3.ZERO
	for ti in tris:
		fn += (v[t[ti * 3 + 1]] - v[t[ti * 3]]).cross(v[t[ti * 3 + 2]] - v[t[ti * 3]])
	var gn := Vector3.ZERO
	var quads := []
	for i in na:
		for j in nb:
			var q4 := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			quads.append(q4)
			gn += (out_v[q4[1]] - out_v[q4[0]]).cross(out_v[q4[2]] - out_v[q4[0]])
	var flip := gn.dot(fn) < 0.0
	# (even: no quad over four times the face's mean size - else it isn't an even layout)
	var mean := area / maxf(quads.size(), 1)
	for q4 in quads:
		var qa: float = ((out_v[q4[1]] - out_v[q4[0]]).cross(out_v[q4[2]] - out_v[q4[0]]).length() + (out_v[q4[2]] - out_v[q4[0]]).cross(out_v[q4[3]] - out_v[q4[0]]).length()) * 0.5
		if qa > mean * uneven_limit and mini(na, nb) > 2:   # (a strip a quad or two wide: uneven as its width is - still far better than rings)
			grid_why = "uneven: a quad %.1f x the mean, %d x %d grid, area %.3f, N %d" % [qa / mean, na, nb, area, N]
			return {}
	_note_quality(out_v, quads)
	var out := PackedInt32Array()
	for q4 in quads:
		var a: int = q4[0]
		var b: int = q4[1]
		var c: int = q4[2]
		var d: int = q4[3]
		if flip:
			var tmp := b
			b = d
			d = tmp
		# (split along a diagonal inside it, both triangles facing its way - the longer when both are)
		var qn := (out_v[c] - out_v[a]).cross(out_v[b] - out_v[d])
		var ac_ok := _tri_face(out_v, a, b, c).dot(qn) > 0.0 and _tri_face(out_v, a, c, d).dot(qn) > 0.0
		var bd_ok := _tri_face(out_v, a, b, d).dot(qn) > 0.0 and _tri_face(out_v, b, c, d).dot(qn) > 0.0
		var use_ac := out_v[a].distance_squared_to(out_v[c]) >= out_v[b].distance_squared_to(out_v[d])
		if use_ac and not ac_ok and bd_ok:
			use_ac = false
		elif not use_ac and not bd_ok and ac_ok:
			use_ac = true
		if use_ac:
			out.append_array(PackedInt32Array([a, b, c, a, c, d]))
		else:
			out.append_array(PackedInt32Array([a, b, d, b, c, d]))
	return {"t": out, "v": out_v}


## (grid_faces) A face that isn't one even grid - a dome round a small rim, a face of many corners: rings of
## quads following its boundary inwards (as many as its size needs), and a grid of quads filling the middle.
## The face mapped onto a disc (its boundary samples on the circle by length, its inside by a harmonic map,
## then evened out by area - a dome's far side isn't squeezed into the middle); the rings' points between the
## boundary's and the middle grid's edge. {t, v: out_v with its new points} ({} - none).
static func _face_rings(v: PackedVector3Array, t: PackedInt32Array, tris: Array, bpts: Array, out_v: PackedVector3Array, L: float) -> Dictionary:
	var N := bpts.size()
	if N < 4 or N % 2 == 1:
		grid_why = "rings: an odd count round a face"
		return {}
	var fl := _face_local(t, tris)
	var bnd: Dictionary = fl["bnd"]
	var nbrs: Dictionary = fl["nbrs"]
	# the boundary samples round the circle, by length
	var cum := PackedFloat64Array([0.0])
	for k in N:
		cum.append(cum[k] + out_v[bpts[k]].distance_to(out_v[bpts[(k + 1) % N]]))
	var per := maxf(cum[N], 1e-12)
	var ang := PackedFloat64Array()
	for k in N:
		ang.append(TAU * cum[k] / per)
	var uv := {}
	for vi in bnd:
		var q := v[vi]
		var bestd := INF
		var a := 0.0
		for k in N:
			var p0 := out_v[bpts[k]]
			var p1 := out_v[bpts[(k + 1) % N]]
			var ab := p1 - p0
			var s := clampf((q - p0).dot(ab) / maxf(ab.length_squared(), 1e-18), 0.0, 1.0)
			var d := (p0 + ab * s).distance_squared_to(q)
			if d < bestd:
				bestd = d
				a = ang[k] + (TAU * (cum[k + 1] - cum[k]) / per) * s
		uv[vi] = Vector2(cos(a), sin(a))
	_harmonic_cot(v, t, tris, bnd, uv)
	# evened out by area: each point's radius r made sqrt(the share of the face's area nearer the middle)
	var tr := []
	var area := 0.0
	for ti in tris:
		var a3 := (v[t[ti * 3 + 1]] - v[t[ti * 3]]).cross(v[t[ti * 3 + 2]] - v[t[ti * 3]]).length() * 0.5
		var c2: Vector2 = ((uv[t[ti * 3]] as Vector2) + (uv[t[ti * 3 + 1]] as Vector2) + (uv[t[ti * 3 + 2]] as Vector2)) / 3.0
		tr.append([c2.length(), a3])
		area += a3
	tr.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
	var rs := PackedFloat64Array([0.0])
	var fs := PackedFloat64Array([0.0])
	var acc := 0.0
	for e in tr:
		acc += float(e[1])
		rs.append(float(e[0]))
		fs.append(acc / maxf(area, 1e-18))
	rs.append(1.0)
	fs.append(1.0)
	for vi in uv:
		var p: Vector2 = uv[vi]
		var r := p.length()
		if r < 1e-12:
			continue
		var j := rs.bsearch(r)
		j = clampi(j, 1, rs.size() - 1)
		var w := clampf((r - rs[j - 1]) / maxf(rs[j] - rs[j - 1], 1e-12), 0.0, 1.0)
		var f := lerpf(fs[j - 1], fs[j], w)
		uv[vi] = p / r * sqrt(clampf(f, 0.0, 1.0))
	var look := _uv_index(t, tris, uv, Vector2(-1.05, -1.05), Vector2(1.05, 1.05), 32)
	look["nrm"] = _face_normals(v, t, tris)
	# the layout: a middle grid m1 x m2 (its edge N points), R rings round it
	var m1 := int(ceil(N / 4.0))
	var m2 := N / 2 - m1
	if m2 < 1:
		grid_why = "rings: too few points round a face"
		return {}
	var sp3 := per / N   # (the boundary's spacing on the surface: the quads' size)
	var len3 := func(p0: Vector2, p1: Vector2, n: int) -> float:
		var tot := 0.0
		var last = null
		for i in n + 1:
			var h: Array = _uv_at(v, t, uv, look, p0.lerp(p1, float(i) / n))
			if h.is_empty():
				continue
			if last != null:
				tot += (h[0] as Vector3).distance_to(last)
			last = h[0]
		return tot
	# (the middle grid sized on the surface: its quads about the boundary's spacing across)
	var hw := 0.3
	var hh := 0.3 * m2 / float(m1)
	for it in 4:
		var w3: float = len3.call(Vector2(-hw, -hh), Vector2(hw, -hh), 12)
		var h3: float = len3.call(Vector2(-hw, -hh), Vector2(-hw, hh), 12)
		if w3 > 1e-9:
			hw *= clampf(m1 * sp3 / w3, 0.5, 2.0)
		if h3 > 1e-9:
			hh *= clampf(m2 * sp3 / h3, 0.5, 2.0)
		var dg := sqrt(hw * hw + hh * hh)
		if dg > 0.8:
			hw *= 0.8 / dg
			hh *= 0.8 / dg
	# its edge's points, round from a corner the same way as the boundary (counter-clockwise)
	var rect := PackedVector2Array()
	for i in m1:
		rect.append(Vector2(-hw + 2.0 * hw * i / m1, -hh))
	for i in m2:
		rect.append(Vector2(hw, -hh + 2.0 * hh * i / m2))
	for i in m1:
		rect.append(Vector2(hw - 2.0 * hw * i / m1, hh))
	for i in m2:
		rect.append(Vector2(-hw, hh - 2.0 * hh * i / m2))
	# the boundary sample each edge point faces (the best turn of one against the other)
	var best_o := 0
	var best_s := INF
	for o in N:
		var s := 0.0
		for k in N:
			var ra := atan2(rect[k].y, rect[k].x)
			var d := absf(wrapf(ang[(k + o) % N] - ra, -PI, PI))
			s += d
		if s < best_s:
			best_s = s
			best_o = o
	var rim2 := PackedVector2Array()
	var rim_id := []
	for k in N:
		var a := ang[(k + best_o) % N]
		rim2.append(Vector2(cos(a), sin(a)))
		rim_id.append(bpts[(k + best_o) % N])
	# the rings: as many as make their rows about the boundary's spacing deep; each spoke (a boundary sample
	# to its middle-edge point) cut at equal lengths on the surface - the rows even, not the map's
	var SS := 32
	var spokes := []   # each: [map places, lengths along it]
	var mean_len := 0.0
	for k in N:
		var sp := _spoke(v, t, uv, look, rim2[k], rect[k], SS)
		spokes.append(sp)
		mean_len += (sp[1] as PackedFloat64Array)[SS]
	mean_len /= N
	var R := maxi(0, roundi(mean_len / sp3) - 1)
	var nv := out_v
	var levels := [rim_id]
	var miss := false
	for j in range(1, R + 2):
		var lev := []
		for k in N:
			var ps: PackedVector2Array = spokes[k][0]
			var ls: PackedFloat64Array = spokes[k][1]
			var want_l := ls[SS] * float(j) / (R + 1)
			var i := clampi(ls.bsearch(want_l), 1, SS)
			var w := clampf((want_l - ls[i - 1]) / maxf(ls[i] - ls[i - 1], 1e-12), 0.0, 1.0)
			var p := ps[i - 1].lerp(ps[i], w) if j <= R else rect[k]
			var hit: Array = _uv_at(v, t, uv, look, p)
			if hit.is_empty():
				miss = true
				break
			lev.append(nv.size())
			nv.append(hit[0])
		if miss:
			break
		levels.append(lev)
	if miss:
		grid_why = "rings: a point off the face"
		return {}
	var edge: Array = levels.back()   # (the middle grid's edge: N points, from the corner (-hw, -hh))
	var gid := {}
	var g := func(i: int, j: int) -> int:
		if j == 0:
			return edge[i]
		if i == m1:
			return edge[m1 + j]
		if j == m2:
			return edge[m1 + m2 + (m1 - i)]
		if i == 0:
			return edge[2 * m1 + m2 + (m2 - j)] if j > 0 else edge[0]
		return int(gid[i * (m2 + 1) + j])
	for i in range(1, m1):
		for j in range(1, m2):
			var p := Vector2(-hw + 2.0 * hw * i / m1, -hh + 2.0 * hh * j / m2)
			var hit: Array = _uv_at(v, t, uv, look, p)
			if hit.is_empty():
				grid_why = "rings: a middle point off the face"
				return {}
			gid[i * (m2 + 1) + j] = nv.size()
			nv.append(hit[0])
	var quads := []
	for j in levels.size() - 1:
		var a: Array = levels[j]
		var b: Array = levels[j + 1]
		for k in N:
			quads.append([a[k], a[(k + 1) % N], b[(k + 1) % N], b[k]])
	for i in m1:
		for j in m2:
			quads.append([g.call(i, j), g.call(i + 1, j), g.call(i + 1, j + 1), g.call(i, j + 1)])
	return _quads_out(v, t, uv, look, nv, quads, tris)


## (grid_faces) The face's local make-up: its vertices' neighbours and which are on its boundary.
static func _face_local(t: PackedInt32Array, tris: Array) -> Dictionary:
	var cnt := {}
	for ti in tris:
		for j in 3:
			var k := _pk(t[ti * 3 + j], t[ti * 3 + (j + 1) % 3])
			cnt[k] = int(cnt.get(k, 0)) + 1
	var bnd := {}
	var nbrs := {}
	for ti in tris:
		for j in 3:
			var a := t[ti * 3 + j]
			var b := t[ti * 3 + (j + 1) % 3]
			if int(cnt[_pk(a, b)]) == 1:
				bnd[a] = true
				bnd[b] = true
			if not nbrs.has(a):
				nbrs[a] = {}
			if not nbrs.has(b):
				nbrs[b] = {}
			nbrs[a][b] = true
			nbrs[b][a] = true
	return {"bnd": bnd, "nbrs": nbrs}


## (grid_faces) The face's inner points placed each at its neighbours' middle - a harmonic map, `uv` holding
## the boundary's places (conjugate gradients, both axes).
static func _harmonic(nbrs: Dictionary, bnd: Dictionary, uv: Dictionary) -> void:
	var inner := []
	var idx := {}
	for vi in nbrs:
		if not bnd.has(vi):
			idx[vi] = inner.size()
			inner.append(vi)
	var n_in := inner.size()
	if n_in == 0:
		return
	for axis in 2:
		var bvec := PackedFloat64Array()
		bvec.resize(n_in)
		for i in n_in:
			var s := 0.0
			for o in nbrs[inner[i]]:
				if bnd.has(o):
					s += (uv[o] as Vector2)[axis]
			bvec[i] = s
		var x := PackedFloat64Array()
		x.resize(n_in)
		var apply := func(p: PackedFloat64Array) -> PackedFloat64Array:
			var o2 := PackedFloat64Array()
			o2.resize(n_in)
			for i in n_in:
				var nb2: Dictionary = nbrs[inner[i]]
				var s := float(nb2.size()) * p[i]
				for o in nb2:
					if idx.has(o):
						s -= p[idx[o]]
				o2[i] = s
			return o2
		var r := bvec.duplicate()
		var p := r.duplicate()
		var rr := 0.0
		for i in n_in:
			rr += r[i] * r[i]
		for it in 800:
			if rr < 1e-16:
				break
			var ap: PackedFloat64Array = apply.call(p)
			var pap := 0.0
			for i in n_in:
				pap += p[i] * ap[i]
			if absf(pap) < 1e-30:
				break
			var al := rr / pap
			var rr2 := 0.0
			for i in n_in:
				x[i] += al * p[i]
				r[i] -= al * ap[i]
				rr2 += r[i] * r[i]
			var be := rr2 / rr
			rr = rr2
			for i in n_in:
				p[i] = r[i] + be * p[i]
		for i in n_in:
			var cur: Vector2 = uv.get(inner[i], Vector2.ZERO)
			cur[axis] = x[i]
			uv[inner[i]] = cur


## (grid_faces) The face's triangles in its map, bucketed: {lo, hi, B, cells}.
static func _uv_index(t: PackedInt32Array, tris: Array, uv: Dictionary, lo: Vector2, hi: Vector2, B: int) -> Dictionary:
	var cells := {}
	var sz := hi - lo
	for ti in tris:
		var a: Vector2 = uv[t[ti * 3]]
		var b: Vector2 = uv[t[ti * 3 + 1]]
		var c: Vector2 = uv[t[ti * 3 + 2]]
		var l := (a.min(b).min(c) - lo) / sz
		var h := (a.max(b).max(c) - lo) / sz
		for bx in range(clampi(int(l.x * B), 0, B - 1), clampi(int(h.x * B), 0, B - 1) + 1):
			for by in range(clampi(int(l.y * B), 0, B - 1), clampi(int(h.y * B), 0, B - 1) + 1):
				var key := bx * B + by
				if not cells.has(key):
					cells[key] = []
				cells[key].append(ti)
	return {"lo": lo, "hi": hi, "B": B, "cells": cells}


## A spoke across a face's map from `a` to `b` in `n` steps: [its places, the length along it on the
## surface at each (PackedFloat64Array, from 0)] - for cutting it at even lengths.
static func _spoke(v: PackedVector3Array, t: PackedInt32Array, uv: Dictionary, look: Dictionary, a: Vector2, b: Vector2, n: int) -> Array:
	var ps := PackedVector2Array()
	var ls := PackedFloat64Array([0.0])
	var last = null
	for i in n + 1:
		var pp := a.lerp(b, float(i) / n)
		var h: Array = _uv_at(v, t, uv, look, pp)
		ps.append(pp)
		if i > 0:
			ls.append(ls[i - 1] + ((h[0] as Vector3).distance_to(last) if not h.is_empty() and last != null else 0.0))
		if not h.is_empty():
			last = h[0]
	return [ps, ls]


## Of triangles `cands` (indices into `t`, laid out flat at `uv`), the one point `p` is in - or the
## nearest to being in it: [triangle (-1: none), its barycentric weights there, how far outside (0: in)].
static func _uv_nearest(uv: Dictionary, t: PackedInt32Array, cands: Array, p: Vector2) -> Array:
	var best_ti := -1
	var best_w := Vector3.ZERO
	var best_out := INF
	for ti in cands:
		var a: Vector2 = uv[t[ti * 3]]
		var b: Vector2 = uv[t[ti * 3 + 1]]
		var c: Vector2 = uv[t[ti * 3 + 2]]
		var den := (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
		if absf(den) < 1e-20:
			continue
		var w0 := ((b.y - c.y) * (p.x - c.x) + (c.x - b.x) * (p.y - c.y)) / den
		var w1 := ((c.y - a.y) * (p.x - c.x) + (a.x - c.x) * (p.y - c.y)) / den
		var w2 := 1.0 - w0 - w1
		var outside := maxf(0.0, -minf(w0, minf(w1, w2)))
		if outside < best_out:
			best_out = outside
			best_ti = ti
			best_w = Vector3(w0, w1, w2)
	return [best_ti, best_w, best_out]


## (grid_faces) The surface point at map place `p`: [point, triangle] ([] - off the face).
static func _uv_at(v: PackedVector3Array, t: PackedInt32Array, uv: Dictionary, look: Dictionary, p: Vector2) -> Array:
	var B: int = look["B"]
	var q := (p - (look["lo"] as Vector2)) / ((look["hi"] as Vector2) - (look["lo"] as Vector2))
	var key := clampi(int(q.x * B), 0, B - 1) * B + clampi(int(q.y * B), 0, B - 1)
	var hit := _uv_nearest(uv, t, (look["cells"] as Dictionary).get(key, []), p)
	var best_ti: int = hit[0]
	var best_w: Vector3 = hit[1]
	var best_out: float = hit[2]
	if best_ti < 0 or best_out > 0.05:
		return []
	var w := best_w.clamp(Vector3.ZERO, Vector3.ONE)
	w /= maxf(w.x + w.y + w.z, 1e-12)
	return [_on_surface(v, t, best_ti, w, look.get("nrm", {})), best_ti]


## A point of triangle `ti` (weights `w`) on the smooth surface its corners' normals describe (Phong
## tessellation: the flat point pulled to each corner's tangent plane, blended) - a finer grid laid over a
## coarse face isn't left on its flat facets, creased where they meet. `nrm`: {vertex: normal} ({} - flat).
static func _on_surface(v: PackedVector3Array, t: PackedInt32Array, ti: int, w: Vector3, nrm: Dictionary) -> Vector3:
	var a := t[ti * 3]
	var b := t[ti * 3 + 1]
	var c := t[ti * 3 + 2]
	var p := v[a] * w.x + v[b] * w.y + v[c] * w.z
	if nrm.is_empty() or not (nrm.has(a) and nrm.has(b) and nrm.has(c)):
		return p
	var na: Vector3 = nrm[a]
	var nb: Vector3 = nrm[b]
	var nc: Vector3 = nrm[c]
	var lim := cos(deg_to_rad(35.0))
	if na.dot(nb) < lim or nb.dot(nc) < lim or na.dot(nc) < lim:
		return p   # (a sharp bend inside the face, not one of its edges: left as it is - rounding it would bulge)
	var pa := p - (p - v[a]).dot(na) * na
	var pb := p - (p - v[b]).dot(nb) * nb
	var pc := p - (p - v[c]).dot(nc) * nc
	var ph := pa * w.x + pb * w.y + pc * w.z
	return p.lerp(ph, phong_amount)


## A face's vertex normals, its own triangles only (smooth across the face, its edges left sharp): each the
## triangles round it by their angle there. {vertex: normal}.
static func _face_normals(v: PackedVector3Array, t: PackedInt32Array, tris: Array) -> Dictionary:
	var out := {}
	for ti in tris:
		var ia := t[ti * 3]
		var ib := t[ti * 3 + 1]
		var ic := t[ti * 3 + 2]
		var n := (v[ic] - v[ia]).cross(v[ib] - v[ia])
		if n.length_squared() < 1e-30:
			continue
		n = n.normalized()
		var ids := [ia, ib, ic]
		for j in 3:
			var p0 := v[ids[j]]
			var e1 := v[ids[(j + 1) % 3]] - p0
			var e2 := v[ids[(j + 2) % 3]] - p0
			var ang := e1.angle_to(e2) if e1.length_squared() > 1e-30 and e2.length_squared() > 1e-30 else 0.0
			out[ids[j]] = (out.get(ids[j], Vector3.ZERO) as Vector3) + n * ang
	for k in out:
		out[k] = (out[k] as Vector3).normalized()
	return out


## (grid_faces) Quads [a, b, c, d] (round the same way in the map) as triangles facing as the surface under
## each does, each split along its longer diagonal; {} when many would turn over (a folded layout).
static func _quads_out(v: PackedVector3Array, t: PackedInt32Array, _uv: Dictionary, _look: Dictionary, nv: PackedVector3Array, quads: Array, tris: Array) -> Dictionary:
	# (which way round: the surface's own facing, by how most quads agree with the triangles nearest them)
	var fn := Vector3.ZERO
	var agree := 0
	var disagree := 0
	var cen := PackedVector3Array()
	for ti in tris:
		cen.append((v[t[ti * 3]] + v[t[ti * 3 + 1]] + v[t[ti * 3 + 2]]) / 3.0)
	var step := maxi(1, quads.size() / 200)
	for qi in range(0, quads.size(), step):
		var q4: Array = quads[qi]
		var qc := (nv[q4[0]] + nv[q4[1]] + nv[q4[2]] + nv[q4[3]]) / 4.0
		var qn := (nv[q4[2]] - nv[q4[0]]).cross(nv[q4[3]] - nv[q4[1]])
		var bi := 0
		var bd := INF
		for k in cen.size():
			var d := cen[k].distance_squared_to(qc)
			if d < bd:
				bd = d
				bi = k
		var ti: int = tris[bi]
		var tn := (v[t[ti * 3 + 1]] - v[t[ti * 3]]).cross(v[t[ti * 3 + 2]] - v[t[ti * 3]])
		if qn.dot(tn) >= 0.0:
			agree += 1
		else:
			disagree += 1
	var flip := disagree > agree
	_note_quality(nv, quads)
	if mini(agree, disagree) * 10 > agree + disagree:
		grid_why = "a layout that folds (%d of %d quads turned over)" % [mini(agree, disagree), agree + disagree]
		return {}
	var out := PackedInt32Array()
	for q4 in quads:
		var a: int = q4[0]
		var b: int = q4[1]
		var c: int = q4[2]
		var d: int = q4[3]
		if flip:
			var tmp := b
			b = d
			d = tmp
		# (split along a diagonal inside the quad - both triangles facing its way; of two such, the longer:
		# a dented quad's longer diagonal runs outside it and turns one triangle over)
		var qn := (nv[c] - nv[a]).cross(nv[b] - nv[d])
		var ac_ok := _tri_face(nv, a, b, c).dot(qn) > 0.0 and _tri_face(nv, a, c, d).dot(qn) > 0.0
		var bd_ok := _tri_face(nv, a, b, d).dot(qn) > 0.0 and _tri_face(nv, b, c, d).dot(qn) > 0.0
		var use_ac := nv[a].distance_squared_to(nv[c]) >= nv[b].distance_squared_to(nv[d])
		if use_ac and not ac_ok and bd_ok:
			use_ac = false
		elif not use_ac and not bd_ok and ac_ok:
			use_ac = true
		if use_ac:
			out.append_array(PackedInt32Array([a, b, c, a, c, d]))
		else:
			out.append_array(PackedInt32Array([a, b, d, b, c, d]))
	return {"t": out, "v": nv}


## A triangle's facing (as the mesh draws it: Godot's front faces wind the other way round).
static func _tri_face(nv: PackedVector3Array, a: int, b: int, c: int) -> Vector3:
	return (nv[c] - nv[a]).cross(nv[b] - nv[a])


## (grid_faces) A boundary loop as runs of segments, from a junction (or one closed segment as it is):
## [[segment, forward]...] ([] - grid_why says why).
static func _walk_loop(loop: Array, junction: Dictionary, edge_seg: Dictionary, segs: Array) -> Array:
	var j0 := -1
	for m in loop.size():
		if junction.has(loop[m]):
			j0 = m
			break
	var runs := []
	if j0 < 0:
		var es = edge_seg.get(str(loop[0]) + "_" + str(loop[1]))
		if es == null or not segs[es[0]][2]:
			grid_why = "a loop not one closed edge"
			return []
		runs.append(es)
		return runs
	var m := 0
	while m < loop.size():
		var a: int = loop[(j0 + m) % loop.size()]
		var b: int = loop[(j0 + m + 1) % loop.size()]
		var es = edge_seg.get(str(a) + "_" + str(b))
		if es == null:
			grid_why = "a boundary edge on no chain"
			no_chain_side = [a, b, junction.has(a), junction.has(b)]
			return []
		runs.append(es)
		m += (segs[es[0]][0] as Array).size() - 1
	return runs


## (grid_faces) A loop's samples in its order, each once.
static func _loop_pts(runs: Array, seg_pts: Array, segs: Array) -> Array:
	var out := []
	for r in runs:
		var ps: Array = seg_pts[r[0]]
		var seq: Array = ps.duplicate() if r[1] else _rev(ps, segs[r[0]][2])
		if segs[r[0]][2]:
			out.append_array(seq)
		else:
			out.append_array(seq.slice(0, seq.size() - 1))
	return out


## (grid_faces) A ring-shaped face - between two loops of the same count: rows of quads running round it,
## each sample of one loop joined to its partner on the other (the pairing that doesn't twist), the rows
## at equal lengths along those joins on the surface. The face mapped onto a flat ring for that (loop A on
## the outer circle, B on the inner, a harmonic map between). {t, v} ({} - none).
static func _face_annulus(v: PackedVector3Array, t: PackedInt32Array, tris: Array, ba: Array, bb: Array, out_v: PackedVector3Array, L: float) -> Dictionary:
	var N := ba.size()
	if N < 3 or bb.size() != N:
		grid_why = "a ring-shaped face whose loops' counts differ (%d, %d)" % [N, bb.size()]
		return {}
	# the pairing: B's sample for A's k - an offset and a way round, the nearest overall
	var best := INF
	var bo := 0
	var bdir := 1
	for dir in [1, -1]:
		for o in N:
			var sd := 0.0
			for k in N:
				sd += out_v[ba[k]].distance_to(out_v[bb[(o + dir * k + N * 2) % N]])
			if sd < best:
				best = sd
				bo = o
				bdir = dir
	var bpair := []
	for k in N:
		bpair.append(bb[(bo + bdir * k + N * 2) % N])
	var fl := _face_local(t, tris)
	var bnd: Dictionary = fl["bnd"]
	var nbrs: Dictionary = fl["nbrs"]
	# A round the outer circle by length; B's partners at the same angles on the inner one
	var cum := PackedFloat64Array([0.0])
	for k in N:
		cum.append(cum[k] + out_v[ba[k]].distance_to(out_v[ba[(k + 1) % N]]))
	var per := maxf(cum[N], 1e-12)
	var rho := 0.45
	var pa := PackedVector2Array()
	var pb := PackedVector2Array()
	for k in N:
		var a := TAU * cum[k] / per
		pa.append(Vector2(cos(a), sin(a)))
		pb.append(Vector2(cos(a), sin(a)) * rho)
	# the face's own rims: each old loop on the new loop it lies along (as a whole - point by point, a
	# narrow band's points could land on the wrong one and fold the map), placed along it by length
	var uv := {}
	for loop in _loops_of(_open_next(t, tris)):
		# (which new loop: the nearer on average)
		var da := 0.0
		var db := 0.0
		for vi in loop:
			var ma := INF
			var mb := INF
			for k in N:
				ma = minf(ma, v[vi].distance_squared_to(out_v[ba[k]]))
				mb = minf(mb, v[vi].distance_squared_to(out_v[bpair[k]]))
			da += sqrt(ma)
			db += sqrt(mb)
		var on_a := da <= db
		var ids: Array = ba if on_a else bpair
		var pp: PackedVector2Array = pa if on_a else pb
		var lp := _loop_places(v, loop, ids, out_v)
		for vi in loop:
			if not lp.has(vi):
				continue
			var k := int(lp[vi].x)
			var u0 := pp[k]
			var u1 := pp[(k + 1) % N]
			# (along the arc, not across it)
			var a0 := atan2(u0.y, u0.x)
			var a1 := a0 + wrapf(atan2(u1.y, u1.x) - a0, -PI, PI)
			uv[vi] = Vector2(cos(lerpf(a0, a1, lp[vi].y)), sin(lerpf(a0, a1, lp[vi].y))) * u0.length()
	for vi in bnd:
		if not uv.has(vi):
			uv[vi] = Vector2.ZERO   # (shouldn't be: every rim point is on one of its two loops)
	_harmonic_cot(v, t, tris, bnd, uv)
	var look := _uv_index(t, tris, uv, Vector2(-1.05, -1.05), Vector2(1.05, 1.05), 32)
	# the joins: each sampled along on the surface; the rows at equal lengths along them
	var SS := 32
	var spokes := []
	var mean_len := 0.0
	for k in N:
		var sp := _spoke(v, t, uv, look, pa[k], pb[k], SS)
		spokes.append(sp)
		mean_len += (sp[1] as PackedFloat64Array)[SS]
	mean_len /= N
	var sp3 := per / N
	var R := maxi(0, roundi(mean_len / sp3) - 1)
	var nv := out_v
	var levels := [ba]
	for j in range(1, R + 1):
		var lev := []
		for k in N:
			var ps: PackedVector2Array = spokes[k][0]
			var ls: PackedFloat64Array = spokes[k][1]
			var want_l := ls[SS] * float(j) / (R + 1)
			var i := clampi(ls.bsearch(want_l), 1, SS)
			var w := clampf((want_l - ls[i - 1]) / maxf(ls[i] - ls[i - 1], 1e-12), 0.0, 1.0)
			var hit: Array = _uv_at(v, t, uv, look, ps[i - 1].lerp(ps[i], w))
			if hit.is_empty():
				grid_why = "a ring-shaped face: a point off it"
				return {}
			lev.append(nv.size())
			nv.append(hit[0])
		levels.append(lev)
	levels.append(bpair)
	var quads := []
	for j in levels.size() - 1:
		var a: Array = levels[j]
		var b: Array = levels[j + 1]
		for k in N:
			quads.append([a[k], a[(k + 1) % N], b[(k + 1) % N], b[k]])
	return _quads_out(v, t, uv, look, nv, quads, tris)


# --- an n-sided face: n grids round one pole --------------------------------------------------------------

## The spokes of an n-sided patch with side counts `e` (each side split where a spoke meets it: side i is
## s[i-1] edges from its first corner, then s[i+1] - so e[i] = s[i-1] + s[i+1]), or [] when there's no
## whole positive answer (Tarini, "Closed-form quadrangulation of n-sided patches"). n = 4: the middle of
## each side.
static func cc_spokes(e: Array, as_float := false) -> Array:
	var n := e.size()
	if n < 3:
		return []
	if n == 4 and not as_float:
		if int(e[0]) != int(e[2]) or int(e[1]) != int(e[3]) or int(e[0]) < 2 or int(e[1]) < 2:
			return []
		return [int(e[1]) / 2, int(e[0]) / 2, int(e[1]) - int(e[1]) / 2, int(e[0]) - int(e[0]) / 2]
	# (e[i] = s[i-1] + s[i+1]: solved exactly, n unknowns - n small)
	var m := []
	for i in n:
		var row := []
		row.resize(n + 1)
		row.fill(0.0)
		row[(i - 1 + n) % n] = 1.0
		row[(i + 1) % n] = 1.0
		row[n] = float(e[i])
		m.append(row)
	for c in n:
		var piv := -1
		var best := 1e-9
		for r in range(c, n):
			if absf(m[r][c]) > best:
				best = absf(m[r][c])
				piv = r
		if piv < 0:
			return []   # (n a multiple of 4 but 4: not solved here)
		var tmp = m[c]
		m[c] = m[piv]
		m[piv] = tmp
		for r in n:
			if r != c and absf(m[r][c]) > 0.0:
				var f: float = m[r][c] / m[c][c]
				for k in range(c, n + 1):
					m[r][k] -= f * m[c][k]
	var s := []
	for i in n:
		s.append(m[i][n] / m[i][i])
	if as_float:
		return s
	var si := []
	for x in s:
		if absf(float(x) - roundf(x)) > 1e-6 or roundf(x) < 1.0:
			return []
		si.append(int(roundf(x)))
	return si


## (grid_faces) An n-sided face (3 to 6 corners - `cut` their places in `bpts`, in order) laid out as n grids
## meeting at one pole in its middle: mapped flat onto a regular n-gon (its rim on the n-gon's sides, its
## inside by a harmonic map - a convex rim: no folds), the grids laid there and mapped back onto its surface.
## {t, v} or {} (grid_why says why).
static func _face_cc(v: PackedVector3Array, t: PackedInt32Array, tris: Array, bpts: Array, out_v: PackedVector3Array, cut: Array, L: float) -> Dictionary:
	var N := bpts.size()
	var n := cut.size()
	var e := []
	for i in n:
		e.append((int(cut[(i + 1) % n]) - int(cut[i]) + N) % N)
	var s := cc_spokes(e)
	if s.is_empty():
		grid_why = "cc: sides %s don't make %d grids" % [str(e), n]
		return {}
	var fl := _face_local(t, tris)
	var bnd: Dictionary = fl["bnd"]
	var nbrs: Dictionary = fl["nbrs"]
	# the flat n-gon: the face's own shape - its sides as long as they are, its corners as sharp (a regular
	# n-gon squashes a long thin face, and its grids come back as long thin quads); the rim's samples evenly
	# along its sides
	var C := _flat_polygon(v, t, tris, bpts, out_v, cut)
	var O := Vector2.ZERO   # (the pole: the polygon's middle)
	for q in C:
		O += q
	O /= maxf(C.size(), 1)
	var flat := PackedVector2Array()
	flat.resize(N)
	for i in n:
		for k in int(e[i]):
			flat[(int(cut[i]) + k) % N] = (C[i] as Vector2).lerp(C[(i + 1) % n], float(k) / int(e[i]))
	# the face's own rim points placed between the samples nearest them, the rest by the harmonic map
	var uv := {}
	var rp := _rim_places(v, t, tris, bpts, out_v)
	for vi in bnd:
		if rp.has(vi):
			var kk := int(rp[vi].x)
			uv[vi] = flat[kk].lerp(flat[(kk + 1) % N], rp[vi].y)
			continue
		var q := v[vi]
		var bestd := INF
		var place := Vector2.ZERO
		for k in N:
			var p0 := out_v[bpts[k]]
			var p1 := out_v[bpts[(k + 1) % N]]
			var ab := p1 - p0
			var u := clampf((q - p0).dot(ab) / maxf(ab.length_squared(), 1e-18), 0.0, 1.0)
			var d := (p0 + ab * u).distance_squared_to(q)
			if d < bestd:
				bestd = d
				place = flat[k].lerp(flat[(k + 1) % N], u)
		uv[vi] = place
	_harmonic_cot(v, t, tris, bnd, uv)
	var look := _uv_index(t, tris, uv, Vector2(-1.01, -1.01), Vector2(1.01, 1.01), 32)
	look["nrm"] = _face_normals(v, t, tris)   # (new points on the smooth surface, not its facets)
	var nv := out_v
	var made := {}   # point key -> vertex
	var at_flat := func(key: String, p: Vector2) -> int:
		if made.has(key):
			return made[key]
		var hit: Array = _uv_at(v, t, uv, look, p)
		if hit.is_empty():
			return -1
		made[key] = nv.size()
		nv.append(hit[0])
		return made[key]
	# each side's split point (where its spoke meets it), the middle
	var P := []
	for i in n:
		P.append((C[i] as Vector2).lerp(C[(i + 1) % n], float(s[(i - 1 + n) % n]) / int(e[i])))
	var quads := []
	for i in n:
		# the grid at corner i: a along side i (from the corner), b along side i-1 (back from the corner)
		var sa: int = s[(i - 1 + n) % n]
		var sb: int = s[i]
		var ip := (i - 1 + n) % n
		var c0: Vector2 = C[i]
		var p1: Vector2 = P[i]
		var p3: Vector2 = P[ip]
		var id := func(a: int, b: int) -> int:
			if b == 0:
				return bpts[(int(cut[i]) + a) % N]
			if a == 0:
				return bpts[(int(cut[i]) - b + N) % N]
			if a == sa and b == sb:
				return at_flat.call("o", O)
			if a == sa:
				return at_flat.call("s%d_%d" % [i, b], p1.lerp(O, float(b) / sb))
			if b == sb:
				return at_flat.call("s%d_%d" % [ip, a], p3.lerp(O, float(a) / sa))
			var u := float(a) / sa
			var w := float(b) / sb
			var pt := c0 * (1.0 - u) * (1.0 - w) + p1 * u * (1.0 - w) + O * u * w + p3 * (1.0 - u) * w
			return at_flat.call("r%d_%d_%d" % [i, a, b], pt)
		for a in sa:
			for b in sb:
				var q4 := [id.call(a, b), id.call(a + 1, b), id.call(a + 1, b + 1), id.call(a, b + 1)]
				if q4.has(-1):
					grid_why = "cc: a point off the face"
					return {}
				quads.append(q4)
	return _quads_out(v, t, uv, look, nv, quads, tris)


## (grid_faces) A face's inner points placed by cotangent weights - each pulled to its neighbours by how its
## triangles' angles lie, so a flat patch maps exactly flat and a curved one keeps its angles nearly (a plain
## average of neighbours warps an uneven triangulation). Weights kept positive (an obtuse triangle's would go
## negative and fold the map). `uv` holds the rim's places; solved by conjugate gradients, both axes.
static func _harmonic_cot(v: PackedVector3Array, t: PackedInt32Array, tris: Array, bnd: Dictionary, uv: Dictionary) -> void:
	var w := {}   # Vector2i(lo, hi) -> weight
	var total := 0.0
	for ti in tris:
		for j in 3:
			var a := t[ti * 3 + j]
			var b := t[ti * 3 + (j + 1) % 3]
			var c := t[ti * 3 + (j + 2) % 3]   # (the corner opposite side a-b)
			var e1 := v[a] - v[c]
			var e2 := v[b] - v[c]
			var cr := e1.cross(e2).length()
			var cot := e1.dot(e2) / maxf(cr, 1e-18)
			var k := Vector2i(mini(a, b), maxi(a, b))
			w[k] = float(w.get(k, 0.0)) + 0.5 * cot
			total += absf(0.5 * cot)
	var floor_w := maxf(total / maxf(w.size(), 1) * 0.02, 1e-9)
	var nb := {}   # vertex -> {neighbour: weight}
	for k in w:
		var ww := maxf(float(w[k]), floor_w)
		if not nb.has(k.x):
			nb[k.x] = {}
		if not nb.has(k.y):
			nb[k.y] = {}
		nb[k.x][k.y] = ww
		nb[k.y][k.x] = ww
	var inner := []
	var idx := {}
	for vi in nb:
		if not bnd.has(vi):
			idx[vi] = inner.size()
			inner.append(vi)
	var n_in := inner.size()
	if n_in == 0:
		return
	var diag := PackedFloat64Array()
	diag.resize(n_in)
	for i in n_in:
		var s := 0.0
		for o in nb[inner[i]]:
			s += float(nb[inner[i]][o])
		diag[i] = s
	for axis in 2:
		var bvec := PackedFloat64Array()
		bvec.resize(n_in)
		for i in n_in:
			var s := 0.0
			for o in nb[inner[i]]:
				if bnd.has(o):
					s += float(nb[inner[i]][o]) * (uv[o] as Vector2)[axis]
			bvec[i] = s
		var x := PackedFloat64Array()
		x.resize(n_in)
		for i in n_in:
			x[i] = bvec[i] / maxf(diag[i], 1e-18)   # (a first guess: its rim neighbours' pull)
		var apply := func(p: PackedFloat64Array) -> PackedFloat64Array:
			var o2 := PackedFloat64Array()
			o2.resize(n_in)
			for i in n_in:
				var row: Dictionary = nb[inner[i]]
				var s := diag[i] * p[i]
				for o in row:
					if idx.has(o):
						s -= float(row[o]) * p[idx[o]]
				o2[i] = s
			return o2
		var ax: PackedFloat64Array = apply.call(x)
		var r := PackedFloat64Array()
		r.resize(n_in)
		var rr := 0.0
		for i in n_in:
			r[i] = bvec[i] - ax[i]
			rr += r[i] * r[i]
		var p := r.duplicate()
		var tol := 1e-14 * maxf(rr, 1e-30)   # (relative: settled whatever the face's size)
		for it in maxi(1500, n_in * 4):   # (a long thin face settles slowly - as many steps as it takes)
			if rr < tol:
				break
			var ap: PackedFloat64Array = apply.call(p)
			var pap := 0.0
			for i in n_in:
				pap += p[i] * ap[i]
			if absf(pap) < 1e-30:
				break
			var al := rr / pap
			var rr2 := 0.0
			for i in n_in:
				x[i] += al * p[i]
				r[i] -= al * ap[i]
				rr2 += r[i] * r[i]
			var be := rr2 / rr
			rr = rr2
			for i in n_in:
				p[i] = r[i] + be * p[i]
		for i in n_in:
			var cur: Vector2 = uv.get(inner[i], Vector2.ZERO)
			cur[axis] = x[i]
			uv[inner[i]] = cur


## (grid_faces) A face's corners - places in its rim's samples (`turn`: each sample's turn), in order: its
## sharp corners (over 50 degrees; the six sharpest if more), and if it makes a better layout one or two more
## where the rim bends most - a 4-corner plan opposite sides equal (one grid), 3, 5 or 6 a whole answer for
## that many grids round one pole. Scored: a pole costs, a corner on a straight stretch costs, uneven grids
## cost. [] - a round dome with no corners to speak of: rings (`roundness`: its rim squared over 4 pi its area).
	# (folded anywhere - a triangle turned over in the map: the plain average instead, which can't fold
	# inside a convex rim - a little less true to the angles, but every point found where it belongs)
	var pos_n := 0
	var neg_n := 0
	for ti in tris:
		var pa: Vector2 = uv.get(t[ti * 3], Vector2.ZERO)
		var pb: Vector2 = uv.get(t[ti * 3 + 1], Vector2.ZERO)
		var pc: Vector2 = uv.get(t[ti * 3 + 2], Vector2.ZERO)
		var ar := (pb - pa).cross(pc - pa)
		if ar > 1e-14:
			pos_n += 1
		elif ar < -1e-14:
			neg_n += 1
	if mini(pos_n, neg_n) > 0 and fold_fallback_on:
		var nbrs := {}
		for ti in tris:
			for j in 3:
				var x := t[ti * 3 + j]
				var y := t[ti * 3 + (j + 1) % 3]
				if not nbrs.has(x):
					nbrs[x] = {}
				if not nbrs.has(y):
					nbrs[y] = {}
				nbrs[x][y] = true
				nbrs[y][x] = true
		_harmonic(nbrs, bnd, uv)


static func _plan_corners(turn: PackedFloat32Array, N: int, roundness: float, pos := PackedVector3Array()) -> Array:
	var sharp_min := deg_to_rad(50.0)
	var base := []
	for k in N:
		if turn[k] > sharp_min:
			base.append(k)
	if base.size() > 6:
		base.sort_custom(func(a, b): return turn[a] > turn[b])
		base = base.slice(0, 6)
	base.sort()
	if base.size() < 2 and roundness < 1.6 and not dome_as_grid:
		return []   # (a dome or a round cap: rings round a middle grid)
	var res := {"best": [], "sc": INF}   # (a lambda keeps its own copies of plain variables: kept in here)
	# (the rim's length up to each sample: a stretch's length in real units)
	var cum := PackedFloat64Array([0.0])
	for k in N:
		cum.append(cum[k] + (pos[k].distance_to(pos[(k + 1) % N]) if pos.size() == N else 1.0))
	var span := func(a: int, b: int) -> float:   # (from sample a on to sample b)
		if b >= a:
			return cum[b] - cum[a]
		return cum[N] - cum[a] + cum[b]
	var try_set := func(cs: Array, virt: Array) -> void:
		var n := cs.size()
		var dropped := 0.0
		for k in base:
			if not k in cs:
				dropped += clampf(turn[k] / (PI * 0.5), 0.0, 1.5) * 0.9   # (a sharp corner left bending a side)
		if n < 3 or n > 6:
			return
		var e := []
		for i in n:
			var g: int = (int(cs[(i + 1) % n]) - int(cs[i]) + N) % N
			if g < 1:
				return
			e.append(g)
		var sc := dropped
		var ln := []
		for i in n:
			ln.append(maxf(float(span.call(int(cs[i]), int(cs[(i + 1) % n]))), 1e-9))
		if n == 4:
			if int(e[0]) != int(e[2]) or int(e[1]) != int(e[3]):
				return
			# (square quads: the spacing along one way like the other; opposite sides alike - not a wedge)
			var da: float = (float(ln[0]) + float(ln[2])) * 0.5 / int(e[0])
			var db: float = (float(ln[1]) + float(ln[3])) * 0.5 / int(e[1])
			sc += absf(log(da / db)) * 1.5
			sc += (absf(log(float(ln[0]) / float(ln[2]))) + absf(log(float(ln[1]) / float(ln[3])))) * 0.3
		else:
			var sp := cc_spokes(e)
			if sp.is_empty():
				return
			sc += 1.0 if n != 6 else 1.4   # (a pole)
			# (each grid square: its two rim stretches spaced alike - a thin face's far-off middle makes long quads)
			var worst := 0.0
			var mean := 0.0
			for i in n:
				var sa: int = sp[(i - 1 + n) % n]
				var sb: int = sp[i]
				var split_a: int = (int(cs[i]) + sa) % N
				var split_b: int = (int(cs[i]) - sb + N) % N
				var la: float = maxf(float(span.call(int(cs[i]), split_a)), 1e-9)
				var lb: float = maxf(float(span.call(split_b, int(cs[i]))), 1e-9)
				var an: float = absf(log((la / sa) / (lb / sb)))
				worst = maxf(worst, an)
				mean += an / n
			sc += mean * 1.5 + worst * 0.5
		for k in virt:
			sc += (1.0 - clampf(turn[k] / (PI * 0.5), 0.0, 1.0)) * 0.8   # (a corner where the rim runs straight)
		if sc < float(res["sc"]):
			res["sc"] = sc
			res["best"] = cs.duplicate()
	try_set.call(base, [])
	var step := maxi(1, N / 48)
	var cand := []
	for k in range(0, N, step):
		if not k in base:
			cand.append(k)
	# (four corners, opposite ones half way round from each other - so opposite sides match: from each sharp
	# corner or pair of them, the rest worked out; the other sharp corners left on the sides)
	var h := N / 2
	if N % 2 == 0 and h >= 2:
		var anchors := []
		for x in base:
			anchors.append([x])
		for i in base.size():
			for j in range(i + 1, base.size()):
				anchors.append([base[i], base[j]])
		for an in anchors:
			var firsts := []
			if an.size() == 2:
				var d: int = (int(an[1]) - int(an[0]) + N) % N
				if d == h:
					for p in range(0, N, maxi(1, N / 64)):
						firsts.append([an[0], p])
				else:
					firsts.append([an[0], an[1]])
			else:
				for p in range(0, N, maxi(1, N / 64)):
					firsts.append([an[0], p])
			for fp in firsts:
				var c0: int = fp[0]
				var c1: int = fp[1]
				var cs := [c0, c1, (c0 + h) % N, (c1 + h) % N]
				var uniq := {}
				for x in cs:
					uniq[x] = true
				if uniq.size() != 4:
					continue
				cs.sort()
				var virt := cs.filter(func(x): return not x in base)
				try_set.call(cs, virt)
	if base.size() + 1 <= 6:
		for k in cand:
			var cs := base.duplicate()
			cs.append(k)
			cs.sort()
			try_set.call(cs, [k])
	if base.size() + 2 <= 6 and base.size() + 2 >= 3:
		var step2 := maxi(1, N / 28)
		var c2 := []
		for k in range(0, N, step2):
			if not k in base:
				c2.append(k)
		for i in c2.size():
			for j in range(i + 1, c2.size()):
				var cs := base.duplicate()
				cs.append(c2[i])
				cs.append(c2[j])
				cs.sort()
				try_set.call(cs, [c2[i], c2[j]])
	var best: Array = res["best"]
	if best.is_empty() and base.size() <= 2:
		# (a long face with no corners to speak of: four, opposite sides equal, at its sharpest turns)
		var bsc := -INF
		for i0 in range(0, h, step):
			for a in range(maxi(1, step), h, step):
				var cs := [i0, i0 + a, i0 + h, (i0 + h + a) % N]
				var sc := turn[cs[0]] + turn[cs[1]] + turn[cs[2]] + turn[cs[3]]
				if sc > bsc:
					bsc = sc
					cs.sort()
					best = cs
	return best


## (grid_faces) A face's corners laid flat with its real proportions: each side as long as its rim stretch,
## each corner as wide as on the surface (the turns scaled to make one whole turn - a curved face's don't),
## the small gap left at the end spread back along the sides; fitted inside the unit square. [Vector2...].
static func _flat_polygon(v: PackedVector3Array, t: PackedInt32Array, tris: Array, bpts: Array, out_v: PackedVector3Array, cut: Array) -> Array:
	var N := bpts.size()
	var n := cut.size()
	var fn := Vector3.ZERO
	for ti in tris:
		fn += (v[t[ti * 3 + 2]] - v[t[ti * 3]]).cross(v[t[ti * 3 + 1]] - v[t[ti * 3]])
	fn = fn.normalized()
	var lens := []
	for i in n:
		var a: int = cut[i]
		var b: int = cut[(i + 1) % n]
		var ln := 0.0
		var k := a
		while k != b:
			ln += out_v[bpts[k]].distance_to(out_v[bpts[(k + 1) % N]])
			k = (k + 1) % N
		lens.append(maxf(ln, 1e-9))
	# each corner's turn (signed by the face's facing), from a couple of samples either side
	var turns := []
	var tsum := 0.0
	for i in n:
		var k: int = cut[i]
		var reach := mini(2, maxi(1, N / (4 * n)))
		var din := (out_v[bpts[k]] - out_v[bpts[(k - reach + N) % N]]).normalized()
		var dout := (out_v[bpts[(k + reach) % N]] - out_v[bpts[k]]).normalized()
		var tr := atan2(din.cross(dout).dot(fn), din.dot(dout))
		turns.append(tr)
		tsum += tr
	if absf(tsum) < 1e-6:
		tsum = TAU
	var scale := TAU / absf(tsum)
	var sgn := 1.0 if tsum > 0.0 else -1.0
	var P := [Vector2.ZERO]
	var ang := 0.0
	var total := 0.0
	for i in n:
		total += float(lens[i])
	for i in n - 1:
		P.append((P[i] as Vector2) + Vector2(cos(ang), sin(ang)) * float(lens[i]))
		ang += float(turns[(i + 1) % n]) * scale * sgn
	var end: Vector2 = (P[n - 1] as Vector2) + Vector2(cos(ang), sin(ang)) * float(lens[n - 1])
	var gap: Vector2 = end - (P[0] as Vector2)
	var acc := 0.0
	for i in range(1, n):
		acc += float(lens[i - 1])
		P[i] = (P[i] as Vector2) - gap * (acc / total)
	var lo: Vector2 = P[0]
	var hi: Vector2 = P[0]
	for q in P:
		lo = lo.min(q)
		hi = hi.max(q)
	var mid := (lo + hi) * 0.5
	var sz := maxf(hi.x - lo.x, hi.y - lo.y) * 0.5
	var out := []
	for q in P:
		out.append(((q as Vector2) - mid) / maxf(sz, 1e-12))
	return out


## (grid_faces) Where each of a face's own rim points falls along its new rim (`bpts`, samples of out_v):
## by how far along the rim it is - both rims walked from the same place the same way round, their lengths
## matched (a nearest-stretch guess goes wrong on a coarse face: its far ends got no points at all).
## {old rim vertex: Vector2(sample k, fraction on to k + 1)}; {} when its rim can't be followed.
static func _rim_places(v: PackedVector3Array, t: PackedInt32Array, tris: Array, bpts: Array, out_v: PackedVector3Array) -> Dictionary:
	var N := bpts.size()
	var nxt := _open_next(t, tris)
	if nxt.is_empty():
		return {}
	# its outer rim: the longest loop
	var loops := _loops_of(nxt)
	var rim: Array = loops[0]
	var rim_len := 0.0
	for lp in loops:
		var ln := 0.0
		for i in lp.size():
			ln += v[lp[i]].distance_to(v[lp[(i + 1) % lp.size()]])
		if ln > rim_len:
			rim_len = ln
			rim = lp
	return _loop_places(v, rim, bpts, out_v)


## (grid_faces) Where each point of the old loop `rim` (in order) falls along the new loop `bpts` (samples of
## out_v): both walked from the same place the same way round, by length. {vertex: Vector2(k, fraction)}.
static func _loop_places(v: PackedVector3Array, rim_in: Array, bpts: Array, out_v: PackedVector3Array) -> Dictionary:
	var rim := rim_in.duplicate()
	var N := bpts.size()
	var M := rim.size()
	if M < 3 or N < 3:
		return {}
	# where the new rim starts on the old: the old rim's nearest point to sample 0 (stretch m, fraction u)
	var p0 := out_v[bpts[0]]
	var best := INF
	var m0 := 0
	var u0 := 0.0
	for m in M:
		var a := v[rim[m]]
		var b := v[rim[(m + 1) % M]]
		var ab := b - a
		var u := clampf((p0 - a).dot(ab) / maxf(ab.length_squared(), 1e-18), 0.0, 1.0)
		var d := (a + ab * u).distance_squared_to(p0)
		if d < best:
			best = d
			m0 = m
			u0 = u
	# which way round the samples run along it: where sample 1 lands - just ahead of the start, or behind
	var p1 := out_v[bpts[1 % N]]
	var best1 := INF
	var m1 := 0
	var u1 := 0.0
	for m in M:
		var a := v[rim[m]]
		var b := v[rim[(m + 1) % M]]
		var ab := b - a
		var u := clampf((p1 - a).dot(ab) / maxf(ab.length_squared(), 1e-18), 0.0, 1.0)
		var d := (a + ab * u).distance_squared_to(p1)
		if d < best1:
			best1 = d
			m1 = m
			u1 = u
	var pos0 := float(m0) + u0
	var pos1 := float(m1) + u1
	var fwd := fposmod(pos1 - pos0, float(M)) <= float(M) * 0.5
	if not fwd:
		rim.reverse()
		# (the same start, now on the reversed rim)
		m0 = (M - 1 - m0 - 1 + M) % M
		u0 = 1.0 - u0
	# old rim: each vertex's distance along from the start
	var start := v[rim[m0]].lerp(v[rim[(m0 + 1) % M]], u0)
	var along := {}
	var acc := start.distance_to(v[rim[(m0 + 1) % M]])
	var old_total := 0.0
	for i in M:
		old_total += v[rim[i]].distance_to(v[rim[(i + 1) % M]])
	for step in M:
		var vi: int = rim[(m0 + 1 + step) % M]
		along[vi] = acc
		acc += v[vi].distance_to(v[rim[(m0 + 2 + step) % M]])
	# new rim: each sample's distance along
	var cum := PackedFloat64Array([0.0])
	for k in N:
		cum.append(cum[k] + out_v[bpts[k]].distance_to(out_v[bpts[(k + 1) % N]]))
	var new_total := maxf(cum[N], 1e-18)
	var out := {}
	var k := 0
	var order := along.keys()
	order.sort_custom(func(x, y): return float(along[x]) < float(along[y]))
	for vi in order:
		var s := fposmod(float(along[vi]) / maxf(old_total, 1e-18), 1.0) * new_total
		while k < N - 1 and cum[k + 1] < s:
			k += 1
		var seg := maxf(cum[k + 1] - cum[k], 1e-18)
		out[vi] = Vector2(k, clampf((s - cum[k]) / seg, 0.0, 1.0))
	return out
## (tuning) A layout's quads measured: last_quality / last_counts - how square, how many slivers.
static func _note_quality(nv: PackedVector3Array, quads: Array) -> void:
	var asp_sum := 0.0
	var slv := 0
	for q4 in quads:
		var ls := []
		for m in 4:
			ls.append(nv[q4[m]].distance_to(nv[q4[(m + 1) % 4]]))
		var asp: float = float(ls.max()) / maxf(float(ls.min()), 1e-12)
		asp_sum += asp
		var bad := asp > 3.0
		for m in 4:
			var d0 := nv[q4[(m + 3) % 4]] - nv[q4[m]]
			var d1 := nv[q4[(m + 1) % 4]] - nv[q4[m]]
			if d0.length_squared() > 1e-30 and d1.length_squared() > 1e-30 and rad_to_deg(d0.angle_to(d1)) < 30.0:
				bad = true
		if bad:
			slv += 1
	# (folded: a quad's two halves turned more than 30 degrees from each other, either way it's split)
	var folded := 0
	for q4 in quads:
		var n1 := (nv[q4[1]] - nv[q4[0]]).cross(nv[q4[2]] - nv[q4[0]])
		var n2 := (nv[q4[2]] - nv[q4[0]]).cross(nv[q4[3]] - nv[q4[0]])
		var n3 := (nv[q4[1]] - nv[q4[0]]).cross(nv[q4[3]] - nv[q4[0]])
		var n4 := (nv[q4[2]] - nv[q4[1]]).cross(nv[q4[3]] - nv[q4[1]])
		if n1.length_squared() > 1e-30 and n2.length_squared() > 1e-30 and n3.length_squared() > 1e-30 and n4.length_squared() > 1e-30:
			if minf(rad_to_deg(n1.angle_to(n2)), rad_to_deg(n3.angle_to(n4))) > 30.0:
				folded += 1
	last_quality = "aspect %.2f, slivers %d of %d, folded %d" % [asp_sum / maxf(quads.size(), 1), slv, quads.size(), folded]
	last_counts = [quads.size(), slv, folded]


## (grid_faces) A kept face filled by field_remesh.fill_face, its rim the points it already has (`new_of`: old
## vertex -> new; each rim point added if it isn't yet): the fill's quads split along an inside diagonal, its
## new points added (fill_out_v, fill_out_t - packed arrays come back, not changed in place). False - it couldn't.
static func _fill_kept_face(v: PackedVector3Array, t: PackedInt32Array, tris: Array, on: Dictionary, new_of: Dictionary, add_fv: Callable, out_v: PackedVector3Array, out_t: PackedInt32Array, L: float, rim_split := {}, rim_inner := {}) -> bool:
	fill_out_t = PackedInt32Array()
	# its rim's samples: the old points kept (junctions, open sides' points - new_of), the resampled edges' new ones
	var keep_pts := {}
	var scnt := {}
	for ti in tris:
		for j in 3:
			var k := _pk(t[ti * 3 + j], t[ti * 3 + (j + 1) % 3])
			scnt[k] = int(scnt.get(k, 0)) + 1
	for ti in tris:
		for j in 3:
			var x := t[ti * 3 + j]
			if int(scnt[_pk(x, t[ti * 3 + (j + 1) % 3])]) != 1:
				continue   # (rim points only)
			if not rim_inner.has(x) and not keep_pts.has(x):
				if not new_of.has(x):
					new_of[x] = out_v.size()
					out_v.append(v[x])
					for cj in on.get(x, {}):
						add_fv.call(new_of[x], int(cj), float(on[x][cj]))
				keep_pts[x] = new_of[x]
	# (the same face with the same rim samples filled before - an earlier round: that fill again)
	var slist := []
	var sig := PackedStringArray([str(tris.size()), str(tris[0]), str(tris.back())])
	for ti in tris:
		for j in 3:
			var x := t[ti * 3 + j]
			var y := t[ti * 3 + (j + 1) % 3]
			if keep_pts.has(x):
				slist.append(keep_pts[x])
			for sk in [Vector2i(x, y), Vector2i(y, x)]:
				for e in rim_split.get(sk, []):
					slist.append(int(e[1]))
	for id in slist:
		sig.append(str(out_v[id]))
	var key := "|".join(sig).hash()
	var FR: GDScript = load("res://scripts/editor/mesh/field_remesh.gd")
	var res: Dictionary
	var was_cached := fill_cache.has(key)
	if was_cached:
		var c: Dictionary = fill_cache[key]
		res = {"pts": c["pts"], "faces": []}
		for f in c["faces"]:
			res["faces"].append((f as Array).map(func(x): return -1 - int(slist[-1 - int(x)]) if int(x) < 0 else int(x)))
	else:
		var pt0 := Time.get_ticks_usec()
		res = FR.fill_face(v, t, tris, [], L, true, {"keep": keep_pts, "split": rim_split})
		prof["fill"] = float(prof.get("fill", 0.0)) + (Time.get_ticks_usec() - pt0) / 1000.0
		if not res.is_empty():
			var at := {}
			for i in slist.size():
				if not at.has(slist[i]):
					at[slist[i]] = i
			var faces := []
			for f in res["faces"]:
				faces.append((f as Array).map(func(x): return -1 - int(at[-1 - int(x)]) if int(x) < 0 else int(x)))
			fill_cache[key] = {"pts": res["pts"], "faces": faces}
	var nq := 0
	for f in res.get("faces", []):
		nq += 1 if (f as Array).size() == 4 else 0
	fill_log.append([tris.size(), not res.is_empty(), str(FR.get("why")), nq, res.get("faces", []).size() - nq, "cached" if was_cached else int(FR.get("stats").get("ms", 0))])
	if res.is_empty() and tris.size() <= 64:
		# (a small face the fill can't do: its rim's samples cut into triangles across it, flat)
		var st := _small_fill(v, t, tris, keep_pts, rim_split, out_v)
		fill_log.append(["small", small_why if st.is_empty() else "ok"])
		if not st.is_empty():
			fill_out_t = st
			fill_out_v = out_v
			fill_count += 1
			return true
	if res.is_empty():
		fill_out_v = out_v
		return false
	var base := out_v.size()
	for q in (res["pts"] as PackedVector3Array):
		out_v.append(q)
	var idx := func(x: int) -> int:
		return -1 - x if x < 0 else base + x
	for f in res["faces"]:
		var c := (f as Array).map(func(x): return idx.call(int(x)))
		if c.size() == 3:
			fill_out_t.append_array(PackedInt32Array(c))
		else:
			var a: int = c[0]
			var b: int = c[1]
			var cc: int = c[2]
			var d: int = c[3]
			var qn := (out_v[cc] - out_v[a]).cross(out_v[b] - out_v[d])
			var ac_ok := _tri_face(out_v, a, b, cc).dot(qn) > 0.0 and _tri_face(out_v, a, cc, d).dot(qn) > 0.0
			var bd_ok := _tri_face(out_v, a, b, d).dot(qn) > 0.0 and _tri_face(out_v, b, cc, d).dot(qn) > 0.0
			var use_ac := out_v[a].distance_squared_to(out_v[cc]) >= out_v[b].distance_squared_to(out_v[d])
			if use_ac and not ac_ok and bd_ok:
				use_ac = false
			elif not use_ac and not bd_ok and ac_ok:
				use_ac = true
			if use_ac:
				fill_out_t.append_array(PackedInt32Array([a, b, cc, a, cc, d]))
			else:
				fill_out_t.append_array(PackedInt32Array([a, b, d, b, cc, d]))
	fill_count += 1
	fill_out_v = out_v
	return true


## (_fill_kept_face) A small face's rim samples - its kept points and the samples on its sides, in order round
## it - cut into triangles (ear by ear, in the plane it faces), wound as its triangles are. Empty: it couldn't
## (more than one rim loop, a rim touching itself).
static func _small_fill(v: PackedVector3Array, t: PackedInt32Array, tris: Array, keep_pts: Dictionary, rim_split: Dictionary, out_v: PackedVector3Array) -> PackedInt32Array:
	var cnt := {}
	var n := Vector3.ZERO
	for ti in tris:
		n += _tri_face(v, t[ti * 3], t[ti * 3 + 1], t[ti * 3 + 2])
		for j in 3:
			var k := _pk(t[ti * 3 + j], t[ti * 3 + (j + 1) % 3])
			cnt[k] = int(cnt.get(k, 0)) + 1
	if n.length_squared() < 1e-30:
		small_why = "no normal"
		return PackedInt32Array()
	n = n.normalized()
	var nxt := {}
	for ti in tris:
		for j in 3:
			var a := t[ti * 3 + j]
			var b := t[ti * 3 + (j + 1) % 3]
			if int(cnt[_pk(a, b)]) == 1:
				if nxt.has(a):
					small_why = "rim touches itself"
					return PackedInt32Array()
				nxt[a] = b
	if nxt.is_empty():
		small_why = "no rim"
		return PackedInt32Array()
	# its rim loops as sample ids
	var loops := []
	var left_s := nxt.duplicate()
	while not left_s.is_empty():
		var st: int = left_s.keys()[0]
		var lp := []
		var cur := st
		while true:
			if not left_s.has(cur):
				small_why = "rim breaks"
				return PackedInt32Array()
			var b2: int = left_s[cur]
			left_s.erase(cur)
			if keep_pts.has(cur):
				lp.append(int(keep_pts[cur]))
			var lst := []
			for e in rim_split.get(Vector2i(cur, b2), []):
				lst.append([float(e[0]), int(e[1])])
			for e in rim_split.get(Vector2i(b2, cur), []):
				lst.append([1.0 - float(e[0]), int(e[1])])
			lst.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
			for e in lst:
				lp.append(int(e[1]))
			cur = b2
			if cur == st:
				break
		if lp.size() < 2:
			small_why = "a loop of too few samples"
			return PackedInt32Array()
		loops.append(lp)
	# ears, in the plane: e1, e2 with the face's normal
	var e1 := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var e2 := n.cross(e1)
	var p2 := {}
	for lp in loops:
		for id in lp:
			p2[id] = Vector2(out_v[id].dot(e1), out_v[id].dot(e2))
	# (holes bridged into the outer loop - the biggest - at their nearest points: one polygon)
	var areas := []
	for lp in loops:
		var ar := 0.0
		for k in lp.size():
			ar += (p2[lp[k]] as Vector2).cross(p2[lp[(k + 1) % lp.size()]])
		areas.append(absf(ar))
	var oi := 0
	for k in loops.size():
		if float(areas[k]) > float(areas[oi]):
			oi = k
	var poly: Array = loops[oi]
	for k in loops.size():
		if k == oi:
			continue
		var hole: Array = loops[k]
		var bi := 0
		var bj := 0
		var bd := INF
		for i2 in poly.size():
			for j2 in hole.size():
				var d := (p2[poly[i2]] as Vector2).distance_squared_to(p2[hole[j2]])
				if d < bd:
					bd = d
					bi = i2
					bj = j2
		var spliced := poly.slice(0, bi + 1)
		spliced.append_array(hole.slice(bj))
		spliced.append_array(hole.slice(0, bj + 1))
		spliced.append_array(poly.slice(bi))
		poly = spliced
	if poly.size() < 3:
		small_why = "too few samples"
		return PackedInt32Array()
	var area := 0.0
	for i in poly.size():
		var a: Vector2 = p2[poly[i]]
		var b: Vector2 = p2[poly[(i + 1) % poly.size()]]
		area += a.cross(b)
	var ccw := area > 0.0
	var left := poly.duplicate()
	var out := PackedInt32Array()
	var guard := 0
	while left.size() > 3 and guard < 4000:
		guard += 1
		var best := -1
		var best_q := -INF
		for i in left.size():
			var a: Vector2 = p2[left[(i - 1 + left.size()) % left.size()]]
			var b: Vector2 = p2[left[i]]
			var c: Vector2 = p2[left[(i + 1) % left.size()]]
			var cr := (b - a).cross(c - b)
			if (cr > 0.0) != ccw or absf(cr) < 1e-20:
				continue
			var inside := false
			for q in left:
				var pq: Vector2 = p2[q]
				if q == left[i] or q == left[(i - 1 + left.size()) % left.size()] or q == left[(i + 1) % left.size()]:
					continue
				var d1 := (b - a).cross(pq - a)
				var d2 := (c - b).cross(pq - b)
				var d3 := (a - c).cross(pq - c)
				if (d1 > 0.0) == ccw and (d2 > 0.0) == ccw and (d3 > 0.0) == ccw:
					inside = true
					break
			if inside:
				continue
			# (the roundest ear first)
			var la := a.distance_to(b)
			var lb := b.distance_to(c)
			var lc := c.distance_to(a)
			var q := absf(cr) / maxf(la * la + lb * lb + lc * lc, 1e-30)
			if q > best_q:
				best_q = q
				best = i
		if best < 0:
			small_why = "no ear"
			return PackedInt32Array()
		var ia: int = left[(best - 1 + left.size()) % left.size()]
		var ib: int = left[best]
		var ic: int = left[(best + 1) % left.size()]
		out.append_array(PackedInt32Array([ia, ib, ic]))
		left.remove_at(best)
	if left.size() == 3:
		out.append_array(PackedInt32Array([left[0], left[1], left[2]]))
	# (wound as the face's triangles: facing n)
	if out.size() >= 3 and _tri_face(out_v, out[0], out[1], out[2]).dot(n) < 0.0:
		for i in range(0, out.size(), 3):
			var x := out[i + 1]
			out[i + 1] = out[i + 2]
			out[i + 2] = x
	return out
