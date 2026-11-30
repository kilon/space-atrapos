extends "res://scripts/editor/mesh/edge_net/net_rims.gd"
## EdgeNet 7/7 (the class to call) - a solid's mesh laid out again as grids of quads (grid_faces, grid_any).
##
## A baked solid's edges as curves (Curve modeling's Bake): the finished mesh's sharp edges - where two
## faces meet at an angle, or a face ends - traced into curves, one from corner to corner (or a closed
## loop), each with as few points as keep its shape (a straight edge two, an arc three). The curves
## define the solid: move a point of one and the mesh's edge goes with it - every point of the mesh on
## that edge moves as the curve did there, the faces meeting at it follow.
##   var net := EdgeNet.trace(mesh)          -> {chains: [{pts, closed}...]}
##   var c := EdgeNet.chain_curve(pts, closed) -> a curve dict
##   EdgeNet.deform(base, chains, old_curves, new_curves) -> the mesh with its edges where the curves are
##   EdgeNet.faces(mesh, chains) -> its faces: flat ones and walls between two edges made again from
##     their edge curves each time (build), any other moved with its edges
##
## It is one class in a chain of files, each extending the one before: edge_net/net_trace < net_caps <
## net_tidy < net_quads < net_fill < net_rims < edge_net.gd. Call it all through edge_net.gd (EdgeNet / EN);
## a function may call any in its own file or the files below it. The settings (static vars) are in net_trace.

## grid_faces, face by face: a face that can't be a grid kept as it was (its rim's points kept, so its
## neighbours' grids meet it with no gap) and the rest laid out again - tried till it works. {v, t, fv,
## kept (how many faces were kept)} or {} (none could be).
static func grid_faces_best(v: PackedVector3Array, t: PackedInt32Array, fv: Array, chains: Array, L: float, fill := true, only := {}) -> Dictionary:
	var keep := {}
	fill_count = 0
	fill_log = []
	fill_cache = {}
	fill_won = 0
	for attempt in 400:
		var pt0 := Time.get_ticks_usec()
		_prog(0.05 + 0.2 * (1.0 - 1.0 / (1.0 + attempt * 0.3)), "laying grids")
		var r := grid_faces(v, t, fv, chains, L, keep, false, only)
		prof["grid_pass"] = float(prof.get("grid_pass", 0.0)) + (Time.get_ticks_usec() - pt0) / 1000.0
		prof["grid_passes"] = int(prof.get("grid_passes", 0)) + 1
		if not r.is_empty():
			r["kept"] = keep.size()
			if fill and (not keep.is_empty() or field_fill_all or fill_compare) and field_fill_on:
				# (the faces kept: laid out by the field-aligned fill, once the rest is settled - their rims sampled
				# like the others'; one the fill can't do that way filled on its own points next round)
				fill_fixed = {}
				var keep2 := keep.duplicate()
				for round in 60:
					fill_retry = []
					fill_count = 0
					var pt1 := Time.get_ticks_usec()
					var r2 := grid_faces(v, t, fv, chains, L, keep2, true, only)
					prof["fill_pass"] = float(prof.get("fill_pass", 0.0)) + (Time.get_ticks_usec() - pt1) / 1000.0
					prof["fill_passes"] = int(prof.get("fill_passes", 0)) + 1
					if r2.is_empty():
						# (a grid that fails with its neighbours' rims sampled: filled too)
						if grid_fail < 0 or keep2.has(grid_fail):
							break
						keep2[grid_fail] = true
						continue
					if fill_retry.is_empty():
						r2["kept"] = keep2.size()
						r2["filled"] = fill_count
						return r2
					for f in fill_retry:
						fill_fixed[f] = true
			return r
		if grid_fail < 0 or keep.has(grid_fail):
			return {}
		keep[grid_fail] = true
		kept_why[grid_why.get_slice("(", 0).left(40)] = int(kept_why.get(grid_why.get_slice("(", 0).left(40), 0)) + 1
	return {}


## A solid's mesh made again as grids of quads that follow its edges - the rules for any topology made here:
## quads, laid out evenly, running along the edges. Each edge (between where edges meet) is sampled evenly
## once, so the faces either side share its points; each face (a region between edges, one boundary loop)
## is mapped onto a square - its boundary along the square's sides between four corners (its sharpest
## corners, opposite sides given the same number of points), its inside by a harmonic map - and a grid laid
## there is mapped back onto its surface. {v, t, fv} - or {} when a face can't be (a face with a hole,
## a corner count that won't balance, a grid that would fold): the mesh is left to other ways then.
## `L`: the quads' size.
static func grid_faces(v: PackedVector3Array, t: PackedInt32Array, fv: Array, chains: Array, L: float, keep := {}, fill_kept := false, only := {}) -> Dictionary:
	grid_fail = -1
	grid_log = []
	var nv0 := v.size()
	var on := {}   # vertex -> {chain: place}
	for e in fv:
		if not on.has(int(e[0])):
			on[int(e[0])] = {}
		on[int(e[0])][int(e[1])] = float(e[2])
	# each chain's points in order
	var by_c := _by_chain(fv)
	var feat := {}
	var ch_list := {}
	for ci in by_c:
		var lst: Array = by_c[ci]
		var vs := []
		for x in lst:
			if vs.is_empty() or vs.back() != int(x[1]):
				vs.append(int(x[1]))
		var closed: bool = ci < chains.size() and bool(chains[ci].get("closed", false))
		if closed and vs.size() > 1 and vs[0] == vs.back():
			vs.pop_back()
		ch_list[ci] = [vs, closed]
		for m in vs.size() - 1:
			feat[_pk(vs[m], vs[m + 1])] = true
		if closed and vs.size() > 2:
			feat[_pk(vs.back(), vs[0])] = true
	# where chains meet (and open chains' ends): the segments' ends
	var junction := {}
	for vi in on:
		if (on[vi] as Dictionary).size() > 1:
			junction[vi] = true
	for ci in ch_list:
		if not ch_list[ci][1] and not (ch_list[ci][0] as Array).is_empty():
			junction[ch_list[ci][0][0]] = true
			junction[ch_list[ci][0].back()] = true
	# (an edge's own sharp bends too: points of the mesh exactly - the samples of a stretch run between them,
	# never cutting a corner)
	for ci in ch_list:
		var vs: Array = ch_list[ci][0]
		var closed: bool = ch_list[ci][1]
		var m := vs.size()
		if m < 3:
			continue
		for i in m:
			if not closed and (i == 0 or i == m - 1):
				continue
			var p0: Vector3 = v[vs[(i - 1 + m) % m]]
			var p1: Vector3 = v[vs[i]]
			var p2: Vector3 = v[vs[(i + 1) % m]]
			if (p1 - p0).length_squared() < 1e-24 or (p2 - p1).length_squared() < 1e-24:
				continue
			if (p1 - p0).angle_to(p2 - p1) > deg_to_rad(50.0):
				junction[vs[i]] = true
	# segments: runs of a chain between junctions - [verts, chain, closed loop]
	var segs := []
	var edge_seg := {}   # "a_b" -> [segment, forward (a then b along it)]
	for ci in ch_list:
		var vs: Array = ch_list[ci][0]
		var closed: bool = ch_list[ci][1]
		if vs.size() < 2:
			continue
		var starts := []
		for m in vs.size():
			if junction.has(vs[m]):
				starts.append(m)
		if closed and starts.is_empty():
			segs.append([vs.duplicate(), ci, true])
		else:
			if not closed:
				pass
			var n := vs.size()
			var ks := starts if closed else starts
			if ks.is_empty():
				ks = [0]
			for si in ks.size():
				var a: int = ks[si]
				var b: int = ks[(si + 1) % ks.size()] if (closed or si + 1 < ks.size()) else -1
				if b < 0:
					break
				var run := []
				var m := a
				while true:
					run.append(vs[m])
					if m == b and run.size() > 1:
						break
					m = (m + 1) % n if closed else m + 1
					if not closed and m >= n:
						break
				if run.size() >= 2:
					segs.append([run, ci, false])
	for si in segs.size():
		var run: Array = segs[si][0]
		var lim := run.size() if segs[si][2] else run.size() - 1
		for m in lim:
			var a: int = run[m]
			var b: int = run[(m + 1) % run.size()]
			edge_seg[str(a) + "_" + str(b)] = [si, true]
			edge_seg[str(b) + "_" + str(a)] = [si, false]
	# segment lengths and point counts (closed loops: a multiple of four)
	var seg_len := []
	var seg_n := []
	for s in segs:
		var run: Array = s[0]
		var ln := 0.0
		var lim := run.size() if s[2] else run.size() - 1
		for m in lim:
			ln += v[run[m]].distance_to(v[run[(m + 1) % run.size()]])
		seg_len.append(ln)
		var n := maxi(1, roundi(ln / L))
		if s[2]:
			n = maxi(4, int(ceil(n / 4.0)) * 4)
		seg_n.append(n)
	# faces and their boundary loops as runs of segments
	var face: PackedInt32Array = face_of(v, t, feat)
	var nf := 0
	for f in face:
		nf = maxi(nf, f + 1)
	var f_tris := []
	for f in nf:
		f_tris.append([])
	for ti in face.size():
		(f_tris[face[ti]] as Array).append(ti)
	# (only: the triangles to lay out - a face with none of them frozen: its triangles and its edges' points as
	# they are, never filled)
	var frozen := {}
	if not only.is_empty():
		for f in nf:
			var any := false
			for ti in f_tris[f]:
				if only.has(ti):
					any = true
					break
			if not any:
				frozen[f] = true
		keep = keep.duplicate()
		keep.merge(frozen)
	# (a face an edge runs into and stops in - a knife's cut ending inside it: the edge's sides inside the face,
	# triangles of the face on both sides. Its rim's one loop can't follow that edge - laid out, the edge would
	# be left floating, its points in no triangle: such a face kept as it was, the edge's points with it)
	var slit := {}
	for f in nf:
		var cnt := {}
		for ti in f_tris[f]:
			for j in 3:
				var k := _pk(t[ti * 3 + j], t[ti * 3 + (j + 1) % 3])
				cnt[k] = int(cnt.get(k, 0)) + 1
		for k in cnt:
			if int(cnt[k]) == 2 and feat.has(k):
				slit[f] = true
				break
	if not slit.is_empty():
		keep = keep.duplicate()
		keep.merge(slit)
		frozen = frozen.duplicate()
		frozen.merge(slit)
	var f_loops := []   # each face: [[segment, forward]...] in loop order
	var f_loops2 := []   # (a ring-shaped face: its second loop's - else null)
	var kept_edges := []   # (the kept faces' rims: [a, b] - their segments keep their points)
	for f in nf:
		var cnt := {}
		for ti in f_tris[f]:
			for j in 3:
				var a := t[ti * 3 + j]
				var b := t[ti * 3 + (j + 1) % 3]
				var k := _pk(a, b)
				cnt[k] = int(cnt.get(k, 0)) + 1
		if keep.has(f) or (fill_kept and field_fill_all):
			for ti in f_tris[f]:
				for j in 3:
					var a := t[ti * 3 + j]
					var b := t[ti * 3 + (j + 1) % 3]
					if int(cnt[_pk(a, b)]) == 1 and (not fill_kept or fill_fixed.has(f) or frozen.has(f)):
						kept_edges.append([a, b])
					elif slit.has(f) and feat.has(_pk(a, b)):
						kept_edges.append([a, b])   # (the edge inside it: its points as they are)
			f_loops.append([])
			f_loops2.append(null)
			continue
		var nxt := {}
		for ti in f_tris[f]:
			for j in 3:
				var a := t[ti * 3 + j]
				var b := t[ti * 3 + (j + 1) % 3]
				if int(cnt[_pk(a, b)]) == 1:
					if nxt.has(a):
						grid_why = "a boundary touching itself"
						grid_fail = f
						return {}   # (a boundary touching itself)
					nxt[a] = b
		if nxt.is_empty():
			grid_why = "a closed face with no edges round it"
			grid_fail = f
			return {}   # (a closed face with no edges round it)
		# its boundary loops: one (a face), or two (a ring-shaped face - rows between them)
		var loops := _loops_of(nxt)
		for loop in loops:
			if int(nxt[loop.back()]) != int(loop[0]):
				grid_why = "a boundary that doesn't close"
				grid_fail = f
				return {}
		if loops.size() > 2:
			grid_why = "a face with more than one hole"
			grid_fail = f
			return {}
		var walked := []
		for loop in loops:
			var runs := _walk_loop(loop, junction, edge_seg, segs)
			if runs.is_empty():
				grid_fail = f
				return {}   # (grid_why says why)
			walked.append(runs)
		if walked.size() == 2:
			# (the longer loop first: the outer)
			var la := 0
			var lb := 0
			for r in walked[0]:
				la += (segs[r[0]][0] as Array).size()
			for r in walked[1]:
				lb += (segs[r[0]][0] as Array).size()
			if lb > la:
				walked.reverse()
		f_loops.append(walked[0])
		f_loops2.append(walked[1] if walked.size() == 2 else null)
	# (the kept faces' segments: their points as they are - their counts fixed)
	var fixed := {}
	for e in kept_edges:   # (the fill pass: only the faces filled on their own points - fill_fixed; the others' sampled like any)
		var es = edge_seg.get(str(e[0]) + "_" + str(e[1]))
		if es != null:
			fixed[int(es[0])] = true
	for si in fixed:
		var run: Array = segs[si][0]
		seg_n[si] = run.size() if segs[si][2] else run.size() - 1
	# balance: each face's loop count even, opposite sides equal at its sharp corners - segments' counts
	# raised where needed, a few rounds
	var turn_at := func(vi: int, prev: int, nxt2: int) -> float:
		var d0 := (v[vi] - v[prev]).normalized()
		var d1 := (v[nxt2] - v[vi]).normalized()
		return d0.angle_to(d1)
	# (each face's sharp corners - where its runs meet at a turn over 50 degrees: the four sharpest its grid's
	# corners, opposite sides given the same count - the shorter one's sparsest segment one more, rounds over)
	var f_corners := []   # each face: the run indices its four corners start (or [])
	var f_cc := []   # each face with 3, 5 or 6 corners: the run indices they start (or [])
	var f_ncand := []   # (each face: how many sharp corners it has)
	for f in nf:
		var runs: Array = f_loops[f]
		var cand := []
		if runs.size() >= 3 and f_loops2[f] == null:
			for ri in runs.size():
				var pr: Array = runs[(ri - 1 + runs.size()) % runs.size()]
				var cr: Array = runs[ri]
				var prun: Array = segs[pr[0]][0]
				var crun: Array = segs[cr[0]][0]
				var pv_prev: int = prun[prun.size() - 2] if pr[1] else prun[1]
				var here: int = crun[0] if cr[1] else crun.back()
				var nx: int = crun[1] if cr[1] else crun[crun.size() - 2]
				var ang: float = turn_at.call(here, pv_prev, nx)
				if ang > deg_to_rad(50.0):
					cand.append([ang, ri])
		f_ncand.append(cand.size())
		if cand.size() == 4:   # (exactly four corners: one grid; 3, 5 or 6 - that many grids round a pole; else rings)
			cand.sort_custom(func(x, y): return float(x[0]) > float(y[0]))
			var four := [int(cand[0][1]), int(cand[1][1]), int(cand[2][1]), int(cand[3][1])]
			four.sort()
			f_corners.append(four)
			f_cc.append([])
		else:
			f_corners.append([])
			if cand.size() in [3, 5, 6]:
				var cc := cand.map(func(x): return int(x[1]))
				cc.sort()
				f_cc.append(cc)
			else:
				f_cc.append([])
	var n_first := seg_n.duplicate()
	# (counts kept true to each edge's length: a face whose sides don't balance gets a plan that takes them as
	# they are - a pole, a corner moved - not its neighbours' edges made denser to suit it; only rings, whose
	# two loops must match, are balanced)
	for round_i in 30:
		var changed := false
		var over := false
		for si in seg_n.size():
			if int(seg_n[si]) > int(n_first[si]) * 2 + 4:
				over = true
		if over:
			break   # (won't balance without growing: the faces left unbalanced get rings instead)
		for f in nf:
			if f_loops2[f] == null:
				continue
			# (a ring-shaped face: both its loops the same count - its rows run from one to the other)
			var ta := 0
			var tb := 0
			for r in f_loops[f]:
				ta += int(seg_n[r[0]])
			for r in f_loops2[f]:
				tb += int(seg_n[r[0]])
			if ta == tb:
				continue
			var low: Array = f_loops[f] if ta < tb else f_loops2[f]
			var pick := -1
			for r in low:
				if fixed.has(r[0]):
					continue
				if pick < 0 or float(seg_len[r[0]]) / seg_n[r[0]] > float(seg_len[pick]) / seg_n[pick]:
					pick = r[0]
			if pick >= 0:
				seg_n[pick] = int(seg_n[pick]) + absi(ta - tb)
				changed = true
		for f in nf:
			var four: Array = f_corners[f]
			if four.is_empty() or grid_keep_counts:
				continue
			var runs: Array = f_loops[f]
			var sides := []
			for k in 4:
				var a: int = four[k]
				var b: int = four[(k + 1) % 4]
				var ids := []
				var r := a
				while r != b:
					ids.append(runs[r][0])
					r = (r + 1) % runs.size()
				sides.append(ids)
			for pair in [[0, 2], [1, 3]]:
				var c0 := 0
				var c1 := 0
				for si in sides[pair[0]]:
					c0 += int(seg_n[si])
				for si in sides[pair[1]]:
					c1 += int(seg_n[si])
				if c0 == c1:
					continue
				var low: Array = sides[pair[0]] if c0 < c1 else sides[pair[1]]
				var pick := -1
				for si in low:
					if not segs[si][2] and not fixed.has(si) and (pick < 0 or float(seg_len[si]) / seg_n[si] > float(seg_len[pick]) / seg_n[pick]):
						pick = si
				if pick >= 0:
					seg_n[pick] = int(seg_n[pick]) + absi(c1 - c0)
					changed = true
		for f in nf:
			var cc: Array = f_cc[f]
			if cc.is_empty() or grid_keep_counts:
				continue
			# (an n-sided face: its sides' counts such that each spoke is a whole number, one or more - a
			# spoke too short: the sides either side of it longer)
			var runs: Array = f_loops[f]
			var sides := []
			var e := []
			for k in cc.size():
				var a: int = cc[k]
				var b: int = cc[(k + 1) % cc.size()]
				var ids := []
				var r := a
				while r != b:
					ids.append(runs[r][0])
					r = (r + 1) % runs.size()
				sides.append(ids)
				var c := 0
				for si in ids:
					c += int(seg_n[si])
				e.append(c)
			var sf := cc_spokes(e, true)
			if sf.is_empty():
				continue
			var nn := cc.size()
			var grow := {}
			for i in nn:
				if float(sf[i]) < 1.0 - 1e-6:
					grow[(i - 1 + nn) % nn] = true
					grow[(i + 1) % nn] = true
			if grow.is_empty() and not cc_spokes(e).is_empty():
				continue
			if grow.is_empty():
				# (whole numbers only - six sides: each group of every other side even in total; a side of each
				# odd group a step longer)
				if nn == 6:
					for g0 in 2:
						if (int(e[g0]) + int(e[g0 + 2]) + int(e[g0 + 4])) % 2 == 1:
							var best_side := g0
							for k2 in [g0, g0 + 2, g0 + 4]:
								if int(e[k2]) < int(e[best_side]):
									best_side = k2
							grow[best_side] = true
				if grow.is_empty():
					continue
			for side in grow:
				var pick := -1
				for si in sides[side]:
					if segs[si][2] or fixed.has(si):
						continue
					if pick < 0 or float(seg_len[si]) / seg_n[si] > float(seg_len[pick]) / seg_n[pick]:
						pick = si
				if pick >= 0:
					seg_n[pick] = int(seg_n[pick]) + 1
					changed = true
		if not changed:
			break
	for round_i in 12:
		var changed := false
		for f in nf:
			var total := 0
			var longest := -1
			for r in f_loops[f]:
				total += int(seg_n[r[0]])
				if not fixed.has(r[0]) and (longest < 0 or float(seg_len[r[0]]) / seg_n[r[0]] > float(seg_len[longest]) / seg_n[longest]):
					longest = r[0]
			if total % 2 == 1 and longest >= 0 and not segs[longest][2]:
				seg_n[longest] = int(seg_n[longest]) + 1
				changed = true
		if not changed:
			break
	# (every point's normal, all its triangles - the rim's samples follow the surface's curve with it)
	var vnrm := _face_normals(v, t, range(t.size() / 3)) if phong_amount > 0.0 else {}
	# samples: shared vertices along each segment (junctions shared too)
	var out_v := PackedVector3Array()
	var new_of := {}   # old junction vertex -> new vertex
	var seg_pts := []   # each segment: its samples' new vertex ids, in its own order (closed: no repeat)
	var rim_split := {}   # (the fill pass: Vector2i(old a, old b) -> [[u, new id, point]...] - the samples on that side)
	var rim_inner := {}   # (old points inside a resampled segment: not samples themselves)
	var fv_out := []
	var fv_seen := {}
	var add_fv := func(nid: int, ci: int, tp: float):
		var key := str(nid) + "_" + str(ci)
		if not fv_seen.has(key):
			fv_seen[key] = true
			fv_out.append([nid, ci, tp])
	for si in segs.size():
		var run: Array = segs[si][0]
		var ci: int = segs[si][1]
		var closed_seg: bool = segs[si][2]
		var n: int = seg_n[si]
		var pts := []
		if fixed.has(si):
			# (a kept face's segment: its own points)
			for vi in run:
				if not new_of.has(vi):
					new_of[vi] = out_v.size()
					out_v.append(v[vi])
					for cj in on.get(vi, {}):
						add_fv.call(new_of[vi], int(cj), float(on[vi][cj]))
				pts.append(new_of[vi])
			seg_pts.append(pts)
			continue
		var path := PackedVector3Array()
		var tps := PackedFloat32Array()
		var pn := PackedVector3Array()   # (its points' normals: the rim's samples bent round with the surface)
		for vi in run:
			path.append(v[vi])
			tps.append(float(on[vi][ci]))
			pn.append(vnrm.get(vi, Vector3.ZERO))
		if closed_seg:
			path.append(v[run[0]])
			pn.append(vnrm.get(run[0], Vector3.ZERO))
			tps.append(tps[0] + 1.0)
		var lens := PackedFloat32Array([0.0])
		for m in range(1, path.size()):
			lens.append(lens[m - 1] + path[m - 1].distance_to(path[m]))
		if fill_kept:
			for m in range(0 if closed_seg else 1, run.size() if closed_seg else run.size() - 1):
				rim_inner[run[m]] = true
		var total := maxf(lens[lens.size() - 1], 1e-12)
		var count := n if closed_seg else n + 1
		for k in count:
			if not closed_seg and (k == 0 or k == n):
				var jv: int = run[0] if k == 0 else run.back()
				if not new_of.has(jv):
					new_of[jv] = out_v.size()
					out_v.append(v[jv])
					for cj in on[jv]:
						add_fv.call(new_of[jv], int(cj), float(on[jv][cj]))
				pts.append(new_of[jv])
				continue
			var d := total * k / float(n)
			var m := 1
			while m < lens.size() - 1 and lens[m] < d:
				m += 1
			var u := clampf((d - lens[m - 1]) / maxf(lens[m] - lens[m - 1], 1e-12), 0.0, 1.0)
			var q := path[m - 1].lerp(path[m], u)
			if phong_amount > 0.0 and pn[m - 1] != Vector3.ZERO and pn[m] != Vector3.ZERO and pn[m - 1].dot(pn[m]) > cos(deg_to_rad(35.0)):
				# (between its two points: pulled to the curve their normals describe - a round edge round, not chords)
				var qa := q - (q - path[m - 1]).dot(pn[m - 1]) * pn[m - 1]
				var qb := q - (q - path[m]).dot(pn[m]) * pn[m]
				q = q.lerp(qa.lerp(qb, u), phong_amount)
			var tp := lerpf(tps[m - 1], tps[m], u)
			if tp >= 1.0:
				tp -= 1.0
			var nid := out_v.size()
			out_v.append(q)
			add_fv.call(nid, ci, tp)
			pts.append(nid)
			if fill_kept:
				var sk := Vector2i(run[m - 1], run[m % run.size()])
				if not rim_split.has(sk):
					rim_split[sk] = []
				rim_split[sk].append([u, nid, q])
		seg_pts.append(pts)
	# the faces' grids
	var out_t := PackedInt32Array()
	var order := []   # (the fill pass: the faces filled last - after every grid's made, so a grid that fails costs no fill)
	var later := []
	for f in nf:
		if fill_kept and (keep.has(f) or field_fill_all) and not frozen.has(f):
			later.append(f)
		else:
			order.append(f)
	var all_f := order + later
	var tri_total := 0
	for f in all_f:
		tri_total += (f_tris[f] as Array).size()
	var tri_done := 0
	for fi in all_f.size():
		var f: int = all_f[fi]
		if fill_kept:
			# (by triangles: the big faces are the slow ones)
			_prog(0.25 + 0.75 * float(tri_done) / maxf(1.0, tri_total), "laying its faces along their flow")
		tri_done += (f_tris[f] as Array).size()
		if keep.has(f) or (fill_kept and field_fill_all):
			# (a face the templates can't lay out: filled by a field-aligned layout on the points its rim kept
			# (field_remesh) - else its triangles as they were)
			var tried := fill_kept and not frozen.has(f)
			if tried and _fill_kept_face(v, t, f_tris[f], on, new_of, add_fv, out_v, out_t, L, {} if fill_fixed.has(f) else rim_split, {} if fill_fixed.has(f) else rim_inner):
				out_v = fill_out_v
				out_t.append_array(fill_out_t)
				continue
			if tried:
				out_v = fill_out_v   # (the rim points the failed fill kept - new_of points at them; a frozen face: none, and
				# fill_out_v still an earlier face's - never taken)
			if fill_kept and not fill_fixed.has(f) and not frozen.has(f):
				fill_retry.append(f)   # (its rim resampled but no fill: again on its own points - grid_faces_best)
			for ti in f_tris[f]:
				for j in 3:
					var vi := t[ti * 3 + j]
					if not new_of.has(vi):
						new_of[vi] = out_v.size()
						out_v.append(v[vi])
						for cj in on.get(vi, {}):
							add_fv.call(new_of[vi], int(cj), float(on[vi][cj]))
					out_t.append(new_of[vi])
			continue
		var bpts := _loop_pts(f_loops[f], seg_pts, segs)   # the loop's samples, in loop order (each once)
		if f_loops2[f] != null:
			# (a ring-shaped face: rows of quads from one loop to the other)
			var ring := _face_annulus(v, t, f_tris[f], bpts, _loop_pts(f_loops2[f], seg_pts, segs), out_v, L)
			grid_log.append([f, "annulus" if not ring.is_empty() else "annulus failed", bpts.size(), grid_why, "", last_quality, last_counts.duplicate()])
			if ring.is_empty():
				grid_fail = f
				return {}   # (grid_why says why)
			if fill_kept and fill_compare and _fill_wins(v, t, f_tris[f], on, new_of, add_fv, out_v, out_t, L, rim_split, rim_inner, ring, f, fv_out, fv_seen):
				out_v = fill_out_v
				out_t.append_array(fill_out_t)
				continue
			out_v = ring["v"]
			out_t.append_array(ring["t"])
			continue
		var N := bpts.size()
		if N < 4 or N % 2 == 1:
			grid_why = "an odd count round a face"
			grid_fail = f
			return {}
		# the corners: i0, i1, i0 + N/2, i1 + N/2 - as sharp as the boundary's corners allow
		var sharp := PackedFloat32Array()
		sharp.resize(N)
		for k in N:
			var d0 := (out_v[bpts[k]] - out_v[bpts[(k - 1 + N) % N]]).normalized()
			var d1 := (out_v[bpts[(k + 1) % N]] - out_v[bpts[k]]).normalized()
			sharp[k] = d0.angle_to(d1)   # (the samples' own turn - new points)
		var best := -INF
		var bc := [-1, 0]
		var h := N / 2
		var four: Array = f_corners[f]
		if not four.is_empty():
			# (its sharp corners, if their sides balanced: their samples' places in the loop)
			var at_run := []
			var k := 0
			for ri in f_loops[f].size():
				at_run.append(k)
				k += (seg_pts[f_loops[f][ri][0]] as Array).size() - (0 if segs[f_loops[f][ri][0]][2] else 1)
			var c := [at_run[four[0]], at_run[four[1]], at_run[four[2]], at_run[four[3]]]
			if c[1] - c[0] == c[3] - c[2] and c[2] - c[1] == N - c[3] + c[0] and c[1] - c[0] >= 1 and c[2] - c[1] >= 1:
				bc = [c[0], c[1] - c[0]]
		for i0 in 0:
			for a in range(mini(2, h - 1), maxi(h - 1, mini(2, h - 1) + 1)):
				var i1 := (i0 + a) % N
				var cs := [i0, i1, (i0 + h) % N, (i1 + h) % N]
				var sc := 0.0
				for c in cs:
					sc += sharp[c] * 4.0
				sc -= absf(float(a) / h - 0.5) * 0.5   # (square-ish)
				if sc > best:
					best = sc
					bc = [i0, a]
		var grid := {}
		# (the plan: its sharp corners, a virtual one or two added where the rim bends most when that makes
		# fewer poles or squarer quads - a 4-corner plan one grid, 3, 5 or 6 that many round one pole; a
		# round dome: rings)
		var per0 := 0.0
		for k2 in N:
			per0 += out_v[bpts[k2]].distance_to(out_v[bpts[(k2 + 1) % N]])
		var ar0 := 0.0
		for ti in f_tris[f]:
			ar0 += (v[t[ti * 3 + 1]] - v[t[ti * 3]]).cross(v[t[ti * 3 + 2]] - v[t[ti * 3]]).length() * 0.5
		var bpos := PackedVector3Array()
		for k2 in N:
			bpos.append(out_v[bpts[k2]])
		var plan := _plan_corners(sharp, N, per0 * per0 / (4.0 * PI * maxf(ar0, 1e-12)), bpos)
		var plan_info := ""
		if plan.size() >= 3:
			var es := []
			var ls := []
			for pi in plan.size():
				var a0: int = plan[pi]
				var b0: int = plan[(pi + 1) % plan.size()]
				es.append((b0 - a0 + N) % N)
				var ln := 0.0
				var kk := a0
				while kk != b0:
					ln += out_v[bpts[kk]].distance_to(out_v[bpts[(kk + 1) % N]])
					kk = (kk + 1) % N
				ls.append(snappedf(ln / L, 0.1))
			plan_info = "counts %s, lengths/L %s, area/L2 %.0f" % [str(es), str(ls), ar0 / (L * L)]
		if plan.size() == 4:
			grid = _face_grid(v, t, f_tris[f], bpts, out_v, plan[0], plan[1] - plan[0], plan[2] - plan[1], L)
			grid_log.append([f, "plan grid" if not grid.is_empty() else "plan grid failed", 4, grid_why, plan_info, last_quality, last_counts.duplicate()])
		elif plan.size() >= 3:
			grid = _face_cc(v, t, f_tris[f], bpts, out_v, plan, L)
			grid_log.append([f, "plan cc" if not grid.is_empty() else "plan cc failed", plan.size(), grid_why, plan_info, last_quality, last_counts.duplicate()])
		var cc: Array = f_cc[f] if f < f_cc.size() and grid.is_empty() else []
		if not cc.is_empty():
			# (3, 5 or 6 corners: that many grids round one pole - the corners' places in the loop)
			var at_run := []
			var k := 0
			for ri in f_loops[f].size():
				at_run.append(k)
				k += (seg_pts[f_loops[f][ri][0]] as Array).size() - (0 if segs[f_loops[f][ri][0]][2] else 1)
			grid = _face_cc(v, t, f_tris[f], bpts, out_v, cc.map(func(x): return at_run[x]), L)
			grid_log.append([f, "cc" if not grid.is_empty() else "cc failed", cc.size(), grid_why])
		if grid.is_empty() and bc[0] >= 0 and plan.size() != 4:
			grid = _face_grid(v, t, f_tris[f], bpts, out_v, bc[0], bc[1], h - bc[1], L)
			grid_log.append([f, "grid" if not grid.is_empty() else "grid failed", 4, grid_why])
		if grid.is_empty():
			var per := 0.0
			for k2 in bpts.size():
				per += out_v[bpts[k2]].distance_to(out_v[bpts[(k2 + 1) % bpts.size()]])
			var ar := 0.0
			for ti in f_tris[f]:
				ar += (v[t[ti * 3 + 1]] - v[t[ti * 3]]).cross(v[t[ti * 3 + 2]] - v[t[ti * 3]]).length() * 0.5
			grid_log.append([f, "rings", "%d corners, %d runs, %s, round %.1f" % [int(f_ncand[f]), (f_loops[f] as Array).size(), "ring" if f_loops2[f] != null else "disc", per * per / (4.0 * PI * maxf(ar, 1e-12))], grid_why])
		if grid.is_empty() and per0 * per0 / (4.0 * PI * maxf(ar0, 1e-12)) > 1.6 and plan.size() >= 3:
			# (rings only suit a round face - a long or many-cornered one whose plan failed is better kept as
			# it was than wound round a circle)
			grid_fail = f
			return {}
		if grid.is_empty():
			grid = _face_rings(v, t, f_tris[f], bpts, out_v, L)   # (not four balanced corners - or not an even grid: rings)
			if not grid.is_empty():
				grid_log.append([f, "rings made", 0, "", "", last_quality, last_counts.duplicate()])
		if grid.is_empty():
			grid_fail = f
			return {}   # (grid_why says why)
		if fill_kept and fill_compare and _fill_wins(v, t, f_tris[f], on, new_of, add_fv, out_v, out_t, L, rim_split, rim_inner, grid, f, fv_out, fv_seen):
			out_v = fill_out_v
			out_t.append_array(fill_out_t)
			continue
		out_v = grid["v"]   # (its inner points added - a packed array comes back, not changed in place)
		out_t.append_array(grid["t"])
	return {"v": out_v, "t": out_t, "fv": fv_out}


# --- grids for any solid: facing made one way, faces with holes cut into pieces -----------------------------

## A solid's mesh laid out again as grids of quads that follow its edges - any solid: its triangles turned
## to face one way, each face with more than one hole cut into two pieces (a line from its rim through each
## hole and out again - the cut's points let go of after, so no new edges), then every face a grid
## (grid_faces_best: one that still can't be kept as it was, with no gap). {v, t, fv, kept, cuts} or {}.
## full = false: the grid templates only (no field-aligned fill, one try at the crease lines) - quick (a tenth of
## a second for a few thousand triangles), for a layout made on the main thread; the full one on a worker.
## (the layout's progress) `f` of the way through the current run, doing `what` - never going back.
static func _prog(f: float, what := "") -> void:
	progress[0] = maxf(float(progress[0]), _pbase + _pspan * clampf(f, 0.0, 1.0))
	if what != "":
		progress[1] = what


## only: the triangles to lay out (their faces) - the other faces kept exactly as they are; empty: all.
static func grid_any(v: PackedVector3Array, t: PackedInt32Array, fv: Array, chains: Array, L: float, full := true, only := {}) -> Dictionary:
	progress[0] = 0.0
	progress[1] = "starting"
	_pbase = 0.0
	_pspan = 1.0
	if not full or not crease_both or not crease_on:
		var r0 := _grid_any(v, t, fv, chains, L, crease_min_len, full, only)
		progress[0] = 1.0
		return r0
	# (the mesh's own sharp bends followed as lines - or not: on a clean shape they keep the shading crisp, on
	# a messy one they're noise cutting little faces - both laid out, the better kept)
	_pspan = 0.5
	var a := _grid_any(v, t, fv, chains, L, crease_short, true, only)
	_pbase = 0.5
	var b := _grid_any(v, t, fv, chains, L, crease_long, true, only)
	_pbase = 0.0
	_pspan = 1.0
	_prog(1.0, "choosing the cleaner")
	if a.is_empty() or b.is_empty():
		return b if a.is_empty() else a
	var TS: GDScript = load("res://scripts/editor/mesh/topo_score.gd")
	var sa := float(TS.score(a["v"], a["t"], a["fv"], chains)["score"])
	var sb := float(TS.score(b["v"], b["t"], b["fv"], chains)["score"])
	return a if sa >= sb else b


static func _grid_any(v: PackedVector3Array, t: PackedInt32Array, fv: Array, chains: Array, L: float, min_len: float, full: bool, only := {}) -> Dictionary:
	_prog(0.0, "following its edges")
	var t2 := oriented(t)
	fv = chain_paths(v, t2, fv, chains) if paths_on else clean_edge_points(t2, fv, chains)   # (each edge's points in the order its path runs through the mesh)
	var creased := crease_chains(v, t2, fv, chains, L, min_len) if crease_on else {"fv": fv, "chains": chains}   # (sharp bends that aren't edges: rows of mesh along them)
	var halves := split_closed(v, t2, creased["fv"], creased["chains"]) if split_closed_on else creased   # (a closed shape with no edges: cut across its middle)
	var prep := cut_holes(v, t2, halves["fv"], halves["chains"])
	if big_face > 0.0:
		var sp := split_big(v, prep["t"], prep["fv"], prep["chains"], L)   # (a big face in pieces, each flattened with less distortion)
		prep["fv"] = sp["fv"]
		prep["chains"] = sp["chains"]   # (rim_chains - bare open borders as edges - made things worse: their open sides are mostly seams, to look at)
	_prog(0.05, "laying grids")
	var r := grid_faces_best(v, prep["t"], prep["fv"], prep["chains"], L, full, only)
	_prog(1.0)
	if r.is_empty():
		return {}
	var real := chains.size()
	r["fv"] = (r["fv"] as Array).filter(func(e): return int(e[1]) < real)   # (the cuts' points: plain points again)
	r["cuts"] = int(prep["cuts"])
	return r


## Triangles turned so neighbours agree (each side run opposite ways by the two triangles at it) - each
## piece of the mesh kept the way most of its triangles already faced.
static func oriented(t_in: PackedInt32Array) -> PackedInt32Array:
	var t := t_in.duplicate()
	var nt := t.size() / 3
	var by_e := _tri_sides(t)
	var seen := PackedByteArray()
	seen.resize(nt)
	var flip := PackedByteArray()
	flip.resize(nt)
	var has_dir := func(ti: int, a: int, b: int) -> bool:
		for j in 3:
			if t[ti * 3 + j] == a and t[ti * 3 + (j + 1) % 3] == b:
				return true
		return false
	for t0 in nt:
		if seen[t0] == 1:
			continue
		var comp := []
		seen[t0] = 1
		var todo := [t0]
		while not todo.is_empty():
			var ti: int = todo.pop_back()
			comp.append(ti)
			for j in 3:
				var a := t[ti * 3 + j]
				var b := t[ti * 3 + (j + 1) % 3]
				if flip[ti] == 1:
					var tmp := a
					a = b
					b = tmp
				var nb: Array = by_e[_pk(a, b)]
				if nb.size() != 2:
					continue   # (an open side or one three faces meet at: not followed)
				var o: int = nb[0] if nb[1] == ti else nb[1]
				if seen[o] == 1:
					continue
				seen[o] = 1
				# (agreeing: the neighbour runs the side b -> a)
				flip[o] = 0 if has_dir.call(o, b, a) else 1
				todo.append(o)
		var flipped := 0
		for ti in comp:
			flipped += flip[ti]
		var undo := flipped * 2 > comp.size()   # (most of it faced the other way: that's its way)
		for ti in comp:
			if (flip[ti] == 1) != undo:
				var x := t[ti * 3 + 1]
				t[ti * 3 + 1] = t[ti * 3 + 2]
				t[ti * 3 + 2] = x
	return t


## Each face with more than one hole cut into two pieces: a line along its mesh from its rim to the nearest
## hole, from that hole's far side to the next, ... and from the last back to the rim - each a chain of its
## own (appended after `chains`, for grid_faces to cut there). {t, fv, chains, cuts}.
static func cut_holes(v: PackedVector3Array, t: PackedInt32Array, fv_in: Array, chains_in: Array) -> Dictionary:
	var fv := fv_in.duplicate(true)
	var chains := chains_in.duplicate(true)
	var cuts := 0
	# the faces as grid_faces sees them: split at the chains' sides
	var feat := _chain_sides(fv, chains)
	var face: PackedInt32Array = face_of(v, t, feat)
	var nf := 0
	for f in face:
		nf = maxi(nf, f + 1)
	var f_tris := []
	for f in nf:
		f_tris.append([])
	for ti in face.size():
		(f_tris[face[ti]] as Array).append(ti)
	for f in nf:
		var tris: Array = f_tris[f]
		var cnt := {}
		var adj := {}
		for ti in tris:
			for j in 3:
				var a := t[ti * 3 + j]
				var b := t[ti * 3 + (j + 1) % 3]
				var k := _pk(a, b)
				cnt[k] = int(cnt.get(k, 0)) + 1
				if not adj.has(a):
					adj[a] = {}
				if not adj.has(b):
					adj[b] = {}
				adj[a][b] = true
				adj[b][a] = true
		# its rims: the boundary's pieces, each a loop
		var bnd := {}
		for k in cnt:
			if int(cnt[k]) == 1:
				var ab := _unpk(k)
				for x in ab:
					if not bnd.has(x):
						bnd[x] = []
				(bnd[ab[0]] as Array).append(ab[1])
				(bnd[ab[1]] as Array).append(ab[0])
		var comp_of := {}
		var comps := []   # [vertices, length]
		for s in bnd:
			if comp_of.has(s):
				continue
			var cv := []
			var ln := 0.0
			var st := [s]
			comp_of[s] = comps.size()
			while not st.is_empty():
				var x: int = st.pop_back()
				cv.append(x)
				for y in bnd[x]:
					ln += v[x].distance_to(v[y]) * 0.5
					if not comp_of.has(y):
						comp_of[y] = comps.size()
						st.append(y)
			comps.append([cv, ln])
		if comps.size() <= 1:
			continue   # (a face: grid_faces lays it out as it is)
		if comps.size() == 2 and not ring_cut_on:
			continue
		if comps.size() == 2:
			var l0: float = comps[0][1]
			var l1: float = comps[1][1]
			if maxf(l0, l1) < minf(l0, l1) * 1.4:
				continue   # (a ring with its two rims alike: rows from one to the other)
			# (a ring with one rim much longer: cut in two - each piece a patch whose poles take up the
			# difference; rows would have to squeeze)
		var outer := 0
		for ci in comps.size():
			if float(comps[ci][1]) > float(comps[outer][1]):
				outer = ci
		# the cut: rim -> nearest hole -> its far side -> next hole ... -> rim
		var used := {}
		var left := {}
		for ci in comps.size():
			if ci != outer:
				left[ci] = true
		var from: Array = comps[outer][0]
		var first_start := -1
		var path_ok := true
		var pieces := []
		while true:
			var targets := {}
			var to_rim := left.is_empty()
			if to_rim:
				for x in comps[outer][0]:
					if not used.has(x) and (first_start < 0 or v[x].distance_to(v[first_start]) > 1e-9):
						targets[x] = true
				# (back to the rim away from where the cut began: the face in two)
				if first_start >= 0:
					var far := {}
					var dd := []
					for x in targets:
						dd.append([v[x].distance_to(v[first_start]), x])
					dd.sort_custom(func(p, q): return p[0] > q[0])
					for i in maxi(1, dd.size() / 2):
						far[dd[i][1]] = true
					targets = far
			else:
				for ci in left:
					for x in comps[ci][0]:
						targets[x] = true
			var path := _shortest(v, adj, from, targets, used, bnd)
			if path.is_empty():
				path_ok = false
				break
			if first_start < 0:
				first_start = path[0]
			pieces.append(path)
			for x in path:
				used[x] = true
			if to_rim:
				break
			var hole: int = comp_of[path.back()]
			left.erase(hole)
			# (out of this hole from its far side: the points of its rim farthest from where the cut came in)
			var entry: int = path.back()
			var hv: Array = comps[hole][0]
			var dd := []
			for x in hv:
				dd.append([v[x].distance_to(v[entry]), x])
			dd.sort_custom(func(p, q): return p[0] > q[0])
			from = []
			for i in maxi(1, dd.size() / 3):
				from.append(dd[i][1])
		if not path_ok:
			continue   # (no way through: the face left to be kept as it is)
		for path in pieces:
			var ci := chains.size()
			chains.append({"id": -1000 - ci, "closed": false})
			var total := 0.0
			for i in range(1, path.size()):
				total += v[path[i - 1]].distance_to(v[path[i]])
			var acc := 0.0
			for i in path.size():
				if i > 0:
					acc += v[path[i - 1]].distance_to(v[path[i]])
				fv.append([int(path[i]), ci, acc / maxf(total, 1e-12)])
			cuts += 1
	return {"t": t, "fv": fv, "chains": chains, "cuts": cuts}
