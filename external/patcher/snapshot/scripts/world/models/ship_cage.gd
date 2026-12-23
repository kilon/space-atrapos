extends RefCounted
## The ships as spline cages: ship_ec.gd's recorder (`Rec` - every primitive a ShipKit / EmpireHulls build draws, filed
## by part, each face its zone's material and colour) with the round and long primitives laid down the way a modeller
## would, the fewest points that keep the shape - not a point a mesh vertex (the user, 2026-12-10: "why i still see one
## ecurve vertex for every mesh vertex"; then the whole fighter "to use the new ecurves conversion workflow").
##   cyl          - rings of RING points, their edges exact arcs; its ends grid-filled;
##   lathe        - (ShipKit.lathe's hook ec_lathe) a ring of RING at each section its profile needs (Douglas-Peucker
##                  within LATHE_TOL of its radius), arcs round, sharp at the profile's creases; a pole a 2 x 2 grid;
##   dome         - (ec_dome) two rings of RING and a 2 x 2 crown, arcs round and over;
##   blade        - (ec_blade: wings, fins, rims, horns) the sections its path needs (within BLADE_TOL), the old
##                  six-sided section and its bevels kept;
##   fuselage     - (ec_fuselage) a grid of the stations and ring points it needs - where its paint, its glass or an
##                  opening (the hatch, windows) changes, and where the curves between would leave the skin -, its edges
##                  curves on the hull's own slopes, smooth.
## Boxes, plates, panels, discs, slabs: ship_ec.gd's (already the fewest). Used by ShipKit.Design when Engine meta
## "ship_ec_rec" names this script (MorpheasCage: Morpheas's conversion). No class_name (loaded by path).

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECC := preload("res://scripts/world/ecurve/ec_curve.gd")
const EC := preload("res://scripts/world/models/ship_ec.gd")

const GAME_LEVEL := 1       # the game's meshes (ShipKit.finish: meta "mesh_level") of level-2 objects (4x fewer triangles than their cages' own: LodKit chains of
                            # the 130k-triangle ships took minutes) - a cage keeps its level 2 for Morpheas; discs, flats as theirs
const RING := 8             # points round a round thing
const LATHE_TOL := 0.01     # a lathe's profile point dropped within this share of its radius of its neighbours' line
const BLADE_TOL := 0.012    # m: a blade's section dropped within this of its neighbours' blend


class Rec extends "res://scripts/world/models/ship_ec.gd".Rec:

	func _init(glass := false) -> void:
		super._init(glass)

	## Every object at level 2 at the least (its arcs and curves drawn as curves - a disc keeps its 3); the part's
	## "flat" object - every flat face: boxes, plates, panels, flat bands - level 0 (a flat face needs no more).
	func _new_obj(name: String, level := 0) -> Dictionary:
		return super._new_obj(name, 0 if name == "flat" else maxi(level, 2))

	## A new group: nothing welds onto what came before - nor in the flat objects.
	func ec_group() -> void:
		super.ec_group()
		if has_meta("flat_weld"):
			get_meta("flat_weld").clear()

	## A flat face goes to the part's flat object (level 0), welded within its group there.
	func _flat(ps: Array, zone: int, inner: Vector3, g := 0.0, group := 0) -> void:
		if cur >= 0:   # (an object of its own - a roundel's - or already in the flat one)
			super._flat(ps, zone, inner, g, group)
			return
		if not has_meta("flat_objs"):
			set_meta("flat_objs", {})
			set_meta("flat_weld", {})
		var fo: Dictionary = get_meta("flat_objs")
		var fw: Dictionary = get_meta("flat_weld")
		if not fo.has(part):
			objs.append(_new_obj("flat"))
			fo[part] = objs.size() - 1
		if not fw.has(part):
			fw[part] = {}
		var was := weld
		cur = int(fo[part])
		weld = fw[part]
		super._flat(ps, zone, inner, g, group)
		cur = -1
		weld = was

	## A cylinder or cone: rings of RING (a thinner one - a 6-sided strut - as drawn), arcs round, ends filled.
	func cyl(a: Vector3, b: Vector3, ra: float, rb: float, zone: int, seg := 12, caps := true, phase := 0.0) -> void:
		if seg < 6 or a.distance_squared_to(b) < 1e-8:
			super.cyl(a, b, ra, rb, zone, seg, caps, phase)
			return
		ec_group()
		var ax := (b - a).normalized()
		var side := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := ax.cross(side)
		var L := a.distance_to(b)
		var rn := int(get_meta("ring", RING))   # (a look's own count - meta "ring": 4 arcs are a circle too, 2026-12-11)
		var ra_p: Array = []
		var rb_p: Array = []
		var ns: Array = []
		for i in rn:
			var t := TAU * i / rn + phase
			var dd := side * cos(t) + up * sin(t)
			ra_p.append(a + dd * ra)
			rb_p.append(b + dd * rb)
			ns.append((dd * L - ax * (rb - ra)).normalized())
		for i in rn:
			var j := (i + 1) % rn
			quad_n(ra_p[i], ra_p[j], rb_p[j], rb_p[i], ns[i], ns[j], ns[j], ns[i], zone)
		if caps:
			if ra > 1e-5:
				ec_cap(ra_p, zone, -ax)
			if rb > 1e-5:
				ec_cap(rb_p, zone, ax)
		_arcs(ra_p, a, ra, side, up, phase)
		_arcs(rb_p, b, rb, side, up, phase)
		ec_group()

	## The ring `ring` (RING points round `c`, radius r, in the frame side / up from `phase`): its edges exact arcs.
	func _arcs(ring: Array, c: Vector3, r: float, side: Vector3, up: Vector3, phase: float) -> void:
		if r < 1e-5:
			return
		var o := _obj()
		for i in ring.size():
			var ia := _have(o, ring[i])
			var ib := _have(o, ring[(i + 1) % ring.size()])
			if ia < 0 or ib < 0 or not _edge_in(o, ia, ib):
				continue
			var t := TAU * (i + 0.5) / ring.size() + phase
			var e := ECO.edge(o, ia, ib)
			ECO.set_edge(o, ia, ib, ECO.ARC, PackedVector3Array([c + (side * cos(t) + up * sin(t)) * r]), int(e["s"]))

	## The point at q in this group of object o (-1: none).
	func _have(_o: Dictionary, q: Vector3) -> int:
		var k := Vector3i(roundi(q.x * EC.WELD), roundi(q.y * EC.WELD), roundi(q.z * EC.WELD))
		return int(weld.get(k, -1))

	func _edge_in(o: Dictionary, a: int, b: int) -> bool:
		var dir: Dictionary = o["_dir"]
		return dir.has(Vector2i(a, b)) or dir.has(Vector2i(b, a))

	## ShipKit.lathe's: round z at (x, y), profile [[z, r, zone]...] (this recorder's tone set) - the sections it needs.
	func ec_lathe(x: float, y: float, prof: Array, _seg := 20) -> void:
		var rmax := 0.0
		for p: Array in prof:
			rmax = maxf(rmax, float(p[1]))
		if rmax <= 0.0:
			return
		var keep := MCage.sections(prof, rmax * LATHE_TOL)
		var c0 := Vector3(x, y, 0)
		var side := Vector3.RIGHT
		var up := Vector3.UP
		for k in keep.size() - 1:
			var p0: Array = prof[keep[k]]
			var p1: Array = prof[keep[k + 1]]
			var z0 := float(p0[0])
			var z1 := float(p1[0])
			var r0 := float(p0[1])
			var r1 := float(p1[1])
			if absf(z1 - z0) < 1e-6 and absf(r1 - r0) < 1e-6:
				continue
			var zone := int(p1[2])
			var dz := z1 - z0
			var dr := r1 - r0
			if r0 < 1e-6 or r1 < 1e-6:   # (a pole: a 2 x 2 grid on its centre - a disc, or a cone to its apex)
				var rz := z1 if r0 < 1e-6 else z0
				var rr := r1 if r0 < 1e-6 else r0
				var pole := Vector3(x, y, z0 if r0 < 1e-6 else z1)
				var pn := Vector3(0, 0, -dr).normalized() if absf(dr) > 1e-9 else Vector3(0, 0, signf(dz))
				for j in RING / 2:
					var q: Array = [pole]
					var nq: Array = [pn]
					for s in 3:
						var t := TAU * (2 * j + s) / RING
						var dd := Vector3(cos(t), sin(t), 0)
						q.append(Vector3(x, y, rz) + dd * rr)
						nq.append((dd * dz - Vector3(0, 0, dr)).normalized())
					quad_n(q[0], q[1], q[2], q[3], nq[0], nq[1], nq[2], nq[3], zone)
				continue
			var a0: Array = []
			var a1: Array = []
			var nn: Array = []
			for i in RING:
				var t := TAU * i / RING
				var dd := Vector3(cos(t), sin(t), 0)
				a0.append(Vector3(x, y, z0) + dd * r0)
				a1.append(Vector3(x, y, z1) + dd * r1)
				nn.append((dd * dz - Vector3(0, 0, dr)).normalized())
			for i in RING:
				var j := (i + 1) % RING
				quad_n(a0[i], a0[j], a1[j], a1[i], nn[i], nn[j], nn[j], nn[i], zone)
		for k in keep.size():   # (each ring's edges arcs)
			var p: Array = prof[keep[k]]
			c0.z = float(p[0])
			var ring: Array = []
			for i in RING:
				var t := TAU * i / RING
				ring.append(c0 + Vector3(cos(t), sin(t), 0) * float(p[1]))
			_arcs(ring, c0, float(p[1]), side, up, 0.0)

	## ShipKit.dome's: a half sphere on `at`, radius r, its pole along `up` (squashed by `squash`).
	func ec_dome(at: Vector3, r: float, zone: int, up := Vector3.UP, squash := 1.0) -> void:
		var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		var fwd := up.cross(side)
		var P := func(lat: float, ang: float) -> Vector3:
			return at + ((side * cos(ang) + fwd * sin(ang)) * cos(lat) + up * sin(lat) * squash) * r
		var N := func(lat: float, ang: float) -> Vector3:
			return ((side * cos(ang) + fwd * sin(ang)) * cos(lat) + up * sin(lat) * squash).normalized()
		var lats := [0.0, PI * 0.25]
		for i in RING:
			var t0 := TAU * i / RING
			var t1 := TAU * (i + 1) / RING
			quad_n(P.call(lats[0], t0), P.call(lats[0], t1), P.call(lats[1], t1), P.call(lats[1], t0),
				N.call(lats[0], t0), N.call(lats[0], t1), N.call(lats[1], t1), N.call(lats[1], t0), zone)
		var top := at + up * r * squash
		for j in RING / 2:
			var q: Array = [top]
			var nq: Array = [up]
			for s in 3:
				var t := TAU * (2 * j + s) / RING
				q.append(P.call(lats[1], t))
				nq.append(N.call(lats[1], t))
			quad_n(q[0], q[1], q[2], q[3], nq[0], nq[1], nq[2], nq[3], zone)
		var o := _obj()   # (its rings and meridians arcs: the sphere's own curves)
		for lat: float in lats:
			for i in RING:
				var ia := _have(o, P.call(lat, TAU * i / RING))
				var ib := _have(o, P.call(lat, TAU * (i + 1) / RING))
				if ia >= 0 and ib >= 0 and _edge_in(o, ia, ib):
					ECO.set_edge(o, ia, ib, ECO.ARC, PackedVector3Array([P.call(lat, TAU * (i + 0.5) / RING)]), int(ECO.edge(o, ia, ib)["s"]))
		for i in RING:
			var t := TAU * i / RING
			var arcs := [[P.call(0.0, t), P.call(lats[1], t), P.call(PI * 0.125, t)]]
			if i % 2 == 0:
				arcs.append([P.call(lats[1], t), top, P.call(PI * 0.375, t)])
			for e: Array in arcs:
				var ia := _have(o, e[0])
				var ib := _have(o, e[1])
				if ia >= 0 and ib >= 0 and _edge_in(o, ia, ib):
					ECO.set_edge(o, ia, ib, ECO.ARC, PackedVector3Array([e[2]]), int(ECO.edge(o, ia, ib)["s"]))

	## ShipKit.blade's: the sections of `path` ([[centre, half chord, thickness]...]) it needs, drawn as before.
	func ec_blade(path: Array, zone: int, edge: int, inlay := [], flat := 0.55) -> void:
		# (its six lines along it curves on the drawn path's own slopes, a section only where they'd leave it by over
		# BLADE_TOL or it turns a corner - since 2026-12-23: before, straight lines through a section a bend)
		var n := path.size()
		ec_group()
		var rings: Array = []
		var ups: Array = []
		for i in n:   # (the sections ShipKit.blade draws)
			var c: Vector3 = path[i][0]
			var hc: Vector3 = path[i][1]
			var along: Vector3 = (path[mini(i + 1, n - 1)][0] as Vector3) - (path[maxi(i - 1, 0)][0] as Vector3)
			var up := hc.cross(along).normalized()
			if up.y < 0.0:
				up = -up
			ups.append(up)
			var t: float = float(path[i][2]) * 0.5
			rings.append([c - hc, c - hc * flat + up * t, c + hc * flat + up * t, c + hc, c + hc * flat - up * t, c - hc * flat - up * t])
		var keep := MCage.fit_path(rings, clampf(MCage.path_len(path) * 0.002, BLADE_TOL, 0.06))
		var zones := [edge, zone, edge, edge, zone, edge]
		for k in keep.size() - 1:
			var i: int = keep[k]
			var i1: int = keep[k + 1]
			for f in 6:
				var g := (f + 1) % 6
				var n0 := ShipKit._face_n(rings[i][f], rings[i][g], rings[mini(i + 1, n - 1)][f], rings[maxi(i - 1, 0)][f], path[i][0])
				var n1 := ShipKit._face_n(rings[i1][f], rings[i1][g], rings[mini(i1 + 1, n - 1)][f], rings[maxi(i1 - 1, 0)][f], path[i1][0])
				quad_n(rings[i][f], rings[i][g], rings[i1][g], rings[i1][f], n0, n0, n1, n1, zones[f])
		for e in [0, n - 1]:
			ec_cap(rings[e], edge, ((path[e][0] as Vector3) - (path[1 if e == 0 else n - 2][0] as Vector3)).normalized())
		for k in keep.size() - 1:
			for f in 6:
				_bez(rings[keep[k]][f], rings[keep[k + 1]][f], MCage.path_handles(rings, keep[k], keep[k + 1], f))
		if inlay.size() < 3:
			return
		# The panel set on its top and bottom: its own span of the path, curved the same.
		var w: float = inlay[3] if inlay.size() > 3 else 0.4
		var lift: float = inlay[4] if inlay.size() > 4 else 0.02
		var a := -1
		var b := -1
		for i in n - 1:   # (the sections ShipKit.blade lays it on)
			if not (float(i + 1) / (n - 1) <= float(inlay[1]) or float(i) / (n - 1) >= float(inlay[2])):
				a = i if a < 0 else a
				b = i + 1
		if a < 0:
			return
		var ks := {a: true, b: true}
		for k: int in keep:
			if k > a and k < b:
				ks[k] = true
		var ka: Array = ks.keys()
		ka.sort()
		for sgn: float in [1.0, -1.0]:
			ec_group()
			var rs: Array = []
			for i in n:
				var c: Vector3 = path[i][0]
				var hc: Vector3 = path[i][1]
				var off: Vector3 = (ups[i] as Vector3) * (float(path[i][2]) * 0.5 + lift) * sgn
				rs.append([c - hc * w + off, c + hc * w + off])
			for k in ka.size() - 1:
				var u0: Vector3 = (ups[ka[k]] as Vector3) * sgn
				var u1: Vector3 = (ups[ka[k + 1]] as Vector3) * sgn
				quad_n(rs[ka[k]][0], rs[ka[k]][1], rs[ka[k + 1]][1], rs[ka[k + 1]][0], u0, u0, u1, u1, int(inlay[0]))
			for k in ka.size() - 1:
				for f in 2:
					_bez(rs[ka[k]][f], rs[ka[k + 1]][f], MCage.path_handles(rs, ka[k], ka[k + 1], f))

	## ShipKit.fuselage's skin: the stations and ring points it needs (every one where a hatch or windows are cut).
	func ec_fuselage(d: Object, h: Object, rings: Array, norms: Array, hatch: Array, ports: Array, zone_of: Callable, flat: bool, opts: Dictionary) -> void:
		# (a light cage, its openings with it, since 2026-12-23 - a hull with a hatch or windows kept every station and ring
		# point before: a point a mesh vertex. A ring or a line stays only where its paint or an opening changes, or where
		# the curves through the ones kept - on the hull's own slopes - would leave the skin by more than `tol`)
		var n: int = h.n
		var S: float = d.S
		var tol := clampf(S * 0.0016, 0.015, 0.12)
		var gl: Rec = d.glass
		var nr := rings.size()
		var R: Array = []
		var NR: Array = []
		var T: Array = []    # (each ring point's way round, 0 .. 1: moved where an opening's edges take it)
		var snapped := {}    # (Vector2i(ring, point): on an opening's level edge)
		for i in nr:
			R.append((rings[i] as PackedVector3Array).duplicate())
			NR.append((norms[i] as PackedVector3Array).duplicate())
			var tr := PackedFloat32Array()
			for j in n:
				tr.append(float(j) / n)
			T.append(tr)
		var zs := PackedFloat32Array()
		for st: Dictionary in h.st:
			zs.append(float(st["z"]))
		var fz := {}         # (faces of an opening: -1 the hatch's hole; a window's glass and frame)
		var bars: Array = []   # (the posts between a window's panes [z, top, bottom]: strips on the glass - cut into the skin, each took two rings right round the ship)
		var holes := 0
		var ported := 0
		if not hatch.is_empty():
			var js: Array = EC._snap(h, R, NR, float(hatch[0]), float(hatch[1]), [float(hatch[3]), float(hatch[2])], false)
			if js.size() == 2:
				_note_snap(h, T, snapped, zs, hatch, js, [float(hatch[3]), float(hatch[2])], false)
				for i in nr - 1:
					var zm := (zs[i] + zs[i + 1]) * 0.5
					if zm > float(hatch[0]) and zm < float(hatch[1]):
						for j in range(js[0], js[1]):
							fz[Vector2i(i, j)] = -1
							holes += 1
		for pt: Array in ports:
			var y0 := float(pt[2])
			var y1 := float(pt[3])
			var pf: float = ShipKit.PORT_FRAME
			var js: Array = EC._snap(h, R, NR, float(pt[0]), float(pt[1]), [y1 + pf, y1, y0, y0 - pf], true)
			if js.size() != 4:
				continue
			_note_snap(h, T, snapped, zs, pt, js, [y1 + pf, y1, y0, y0 - pf], true)
			bars.append_array(ShipKit._mullions(pt).map(func(zk: float) -> Array: return [zk, y1, y0]))
			for i in nr - 1:
				var zm := (zs[i] + zs[i + 1]) * 0.5
				if zm <= float(pt[0]) or zm >= float(pt[1]):
					continue
				for j in range(js[0], js[3]):
					var zone: int = EmpireKit.STEEL if j < js[1] or j >= js[2] else -2
					fz[Vector2i(i, j)] = zone
					fz[Vector2i(i, n - 1 - j)] = zone
					ported += 2
		var Z: Array = []   # (each fine face's zone, as the old skin had it)
		for i in nr - 1:
			var zm := (zs[i] + zs[i + 1]) * 0.5
			var row := PackedInt32Array()
			for j in n:
				var j1 := (j + 1) % n
				var key := Vector2i(i, j)
				row.append(int(fz[key]) if fz.has(key) else int(zone_of.call(zm / S, (j + 0.5) / n, (R[i][j].y + R[i][j1].y + R[i + 1][j1].y + R[i + 1][j].y) * 0.25)))
			Z.append(row)
		var rows := {0: true, nr - 1: true}
		var cols := {0: true, n / 2: true}
		for i in nr - 1:
			if i > 0 and Z[i] != Z[i - 1]:
				rows[i] = true
			for j in n:
				if Z[i][j] != Z[i][(j + n - 1) % n]:
					cols[j] = true
		# (round it: each stretch halved till its curve holds the skin at the rings; along it the same; round again at the new rings)
		var I: Array = rows.keys()
		for turn in 2:
			var J0: Array = cols.keys()
			J0.sort()
			for k in J0.size():
				MCage.fit_cols(rings, norms, I if turn > 0 else range(0, nr, maxi(nr / 12, 1)), int(J0[k]), int(J0[k + 1]) if k + 1 < J0.size() else n, n, tol, cols, flat)
			var I0: Array = rows.keys()
			I0.sort()
			for k in I0.size() - 1:
				MCage.fit_rows(rings, norms, zs, cols.keys(), int(I0[k]), int(I0[k + 1]), tol, rows, flat)
			I = rows.keys()
			I.sort()
		var J: Array = cols.keys()
		J.sort()
		if J.size() % 2 == 1:   # (an even count: its ends grid-filled)
			var best := 0
			var gap := 0
			for b in J.size():
				var g: int = (int(J[(b + 1) % J.size()]) - int(J[b]) + n) % n
				if g > gap:
					gap = g
					best = b
			J.append((int(J[best]) + gap / 2) % n)
			J.sort()
		for i: int in I:   # (a line of points an opening's edge was slid past: put back between its neighbours - never a fold)
			var tr: PackedFloat32Array = T[i]
			var lo := 0.0
			for b in range(1, J.size()):
				var j: int = J[b]
				if not snapped.has(Vector2i(i, j)):
					var c := b + 1
					while c < J.size() and not snapped.has(Vector2i(i, int(J[c]))):
						c += 1
					var hi: float = tr[J[c]] if c < J.size() else 1.0
					if tr[j] <= lo + 0.002 or tr[j] >= hi - 0.002:
						tr[j] = lerpf(lo, hi, 1.0 / (c - b + 1))
						R[i][j] = ShipKit.Hull.at(h.st[i], tr[j])
						NR[i][j] = h.nrm(zs[i], tr[j])
				lo = tr[j]
			T[i] = tr
		var G: Array = []
		var GN: Array = []
		for i: int in I:
			var gr: Array = []
			var gn: Array = []
			for j: int in J:
				gr.append(R[i][j])
				gn.append(NR[i][j])
			G.append(gr)
			GN.append(gn)
		var m := J.size()
		var grp := 1 << 21   # (one smooth group: no creases across its skin)
		var skin := ec_begin_object("skin")
		gl.ec_begin_object("skin_glass")
		for a in I.size() - 1:
			for b in m:
				var b1 := (b + 1) % m
				var zone: int = Z[I[a]][J[b]]
				if zone == -1:
					continue
				var rec: Rec = gl if zone == -2 else self
				var ps := [G[a][b], G[a][b1], G[a + 1][b1], G[a + 1][b]]
				var nn := [GN[a][b], GN[a][b1], GN[a + 1][b1], GN[a + 1][b]]
				if rec._newell(ps).dot(nn[0] + nn[1] + nn[2] + nn[3]) < 0.0:
					ps = [ps[0], ps[3], ps[2], ps[1]]
					nn = [nn[0], nn[3], nn[2], nn[1]]
				if flat and zone != -2:   # (a faceted design: flat faces, straight edges)
					rec._flat(ps, zone, Vector3(0, float(h.st[I[a]]["mid"]), zs[I[a]]))
				else:
					rec.ec_face(ps, nn, maxi(zone, 0), 0.0, grp)
		var s0: Dictionary = h.st[0]
		for q: Array in EC.cap_quads(G[0], Vector3(0, 0, -1)):   # (the nose's tip)
			var mid: Vector3 = (q[0][0] + q[0][1] + q[0][2] + q[0][3]) * 0.25
			var t := fposmod(atan2(mid.x, mid.y - float(s0["mid"])) / TAU, 1.0)
			var zone := int(zone_of.call(float(s0["z"]) / S, t, float(s0["mid"])))
			var rec: Rec = gl if zone == -2 else self
			var qn: Vector3 = q[1]
			rec.ec_face(q[0], [qn, qn, qn, qn], maxi(zone, 0), 0.0, grp)
		var last: Array = G[G.size() - 1]
		var sl: Dictionary = h.st[h.st.size() - 1]
		var door: Array = opts.get("door", [])
		var tz := int(opts.get("transom", EmpireKit.IRON))
		if door.is_empty():
			for q: Array in EC.cap_quads(last, Vector3(0, 0, 1)):
				var qn: Vector3 = q[1]
				ec_face(q[0], [qn, qn, qn, qn], tz, 0.0, grp + 1)
		else:
			for q: Array in EC.door_ring(last, float(door[0]), float(door[2]), float(door[2]) + float(door[1]), float(sl["z"])):
				_flat(q, tz, Vector3(0, sl["mid"], sl["z"]) - Vector3(0, 0, 1))
		for rec: Rec in [self, gl]:   # (its grid's edges curves on the hull's own slopes, round and along)
			var o: Dictionary = rec._obj()
			o["smooth"] = not flat or rec == gl
			for a in (0 if flat else G.size()):
				var i: int = I[a]
				var st: Dictionary = h.st[i]
				for b in m:
					var j: int = J[b]
					var jn: int = J[(b + 1) % m]
					var t0: float = T[i][j]
					var dt := fposmod(float(T[i][jn]) - t0, 1.0)
					if dt > 0.5:   # (two of an opening's levels at one place, where the skin doesn't reach them)
						dt = 0.0
					var e := 1.0 / n   # (as fit_cols: a squarish section turns too sharply for a finer look)
					var v0: Vector3 = (ShipKit.Hull.at(st, fposmod(t0 + e, 1.0)) - ShipKit.Hull.at(st, fposmod(t0 - e, 1.0))) / (2.0 * e)
					var t1 := t0 + dt
					var v1: Vector3 = (ShipKit.Hull.at(st, fposmod(t1 + e, 1.0)) - ShipKit.Hull.at(st, fposmod(t1 - e, 1.0))) / (2.0 * e)
					var q0: Vector3 = G[a][b]
					var q1: Vector3 = G[a][(b + 1) % m]
					var fit := 1.0   # (its slopes shortened where the whole of them would swing past the section)
					var off := INF
					for f: float in [1.0, 0.75, 0.5, 0.25, 0.0]:
						var w := 0.0
						for u: float in [0.25, 0.5, 0.75]:
							var tu := fposmod(t0 + dt * u, 1.0)
							w = maxf(w, absf((MCage.hermite(q0, v0 * dt * f, q1, v1 * dt * f, u) - ShipKit.Hull.at(st, tu)).dot(h.nrm(zs[i], tu))))
						if w < off - 0.001:
							off = w
							fit = f
						if off <= tol:
							break
					rec._bez(q0, q1, PackedVector3Array([q0 + v0 * dt * fit / 3.0, q1 - v1 * dt * fit / 3.0]), a == 0 or a == G.size() - 1)   # (its nose's and transom's rims creases: the caps flat)
					if a + 1 < G.size():
						var i1: int = I[a + 1]
						var dz := zs[i1] - zs[i]
						var w0 := MCage.slope_along(rings, zs, i, j)
						var w1 := MCage.slope_along(rings, zs, i1, j)
						if range(i, i1 + 1).all(func(q: int) -> bool: return snapped.has(Vector2i(q, j))):   # (an opening's edge: level, on the skin)
							w0 = ((R[i + 1][j] as Vector3) - R[i][j]) / maxf(zs[i + 1] - zs[i], 1e-5)
							w1 = ((R[i1][j] as Vector3) - R[i1 - 1][j]) / maxf(zs[i1] - zs[i1 - 1], 1e-5)
						rec._bez(G[a][b], G[a + 1][b], PackedVector3Array([(G[a][b] as Vector3) + w0 * dz / 3.0, (G[a + 1][b] as Vector3) - w1 * dz / 3.0]))
			if not flat:   # (Smooth where that's as good: its handles then follow a point you move)
				MCage.smooth_auto(o, tol * 0.6, true)
		ec_end_object()
		gl.ec_end_object()
		for bar: Array in bars:
			var zk: float = bar[0]
			var w: float = ShipKit.PORT_MULLION
			var t0 := float(h.t_at(zk, bar[1]))
			var t1 := float(h.t_at(zk, bar[2]))
			for side: float in [1.0, -1.0]:
				var up: Vector3 = ShipKit.Hull.at(h.sec(zk), t0 if side > 0.0 else 1.0 - t0)
				var dn: Vector3 = ShipKit.Hull.at(h.sec(zk), t1 if side > 0.0 else 1.0 - t1)
				var mid: Vector3 = ShipKit.Hull.at(h.sec(zk), (t0 + t1) * 0.5 if side > 0.0 else 1.0 - (t0 + t1) * 0.5)
				var o := Vector3(side * (0.02 + maxf(0.0, absf(mid.x) - absf(up.x + dn.x) * 0.5)), 0, 0)   # (over the glass's bulge)
				var dz := Vector3(0, 0, w)
				_flat([up + o - dz, up + o + dz, dn + o + dz, dn + o - dz], EmpireKit.STEEL, Vector3(0, mid.y, zk))
		if not hatch.is_empty():
			d.set_meta("hatch_skin", [get_instance_id(), "ec", skin])
		d.set_meta("ec_skin", {"hole": holes, "ported": ported, "cage": [I.size(), m], "object": skin})

	## The ring points EC._snap slid onto an opening's levels `ys` (`js`: which), their ways round kept in `T`.
	func _note_snap(h: Object, T: Array, snapped: Dictionary, zs: PackedFloat32Array, span: Array, js: Array, ys: Array, both: bool) -> void:
		for i in zs.size():
			if zs[i] < float(span[0]) - 0.001 or zs[i] > float(span[1]) + 0.001:
				continue
			for k in js.size():
				var t := float(h.t_at(zs[i], ys[k]))
				var tr: PackedFloat32Array = T[i]
				tr[int(js[k])] = t
				snapped[Vector2i(i, int(js[k]))] = true
				if both:
					tr[h.n - int(js[k])] = 1.0 - t
					snapped[Vector2i(i, h.n - int(js[k]))] = true
				T[i] = tr

	## A loft (a hull of sections, 8 round): a section dropped where its ring lies within BLADE_TOL of its kept
	## neighbours' blend and the paint (zone_of) is the same either side of it - a long straight run one band.
	func loft(sections: Array, zone_of: Callable, cap_front := true, cap_back := true) -> void:
		var n := sections.size()
		if n < 3:
			super.loft(sections, zone_of, cap_front, cap_back)
			return
		var rings: Array = []
		for sc in sections:
			rings.append(EmpireKit.Mesher.ring(sc))
		var keep: Array = [0]
		var a := 0
		while a < n - 1:
			var b := a + 1
			while b + 1 < n and _loft_fits(rings, sections, zone_of, a, b + 1):
				b += 1
			keep.append(b)
			a = b
		ec_group()
		for ki in keep.size() - 1:
			var k0: int = keep[ki]
			var k1: int = keep[ki + 1]
			var inner := Vector3(0, (float(sections[k0][2]) + float(sections[k0][3])) * 0.5, (float(sections[k0][0]) + float(sections[k1][0])) * 0.5)
			for f in 8:
				var z: int = zone_of.call(k0, f)
				if z < 0:
					continue
				var j: int = (f + 1) % 8
				quad(rings[k0][f], rings[k0][j], rings[k1][j], rings[k1][f], z, inner)
		for e in ([0] if cap_front else []) + ([n - 1] if cap_back else []):
			ec_cap(rings[e], EmpireKit.IRON if e > 0 else maxi(int(zone_of.call(0, 2)), 0), Vector3(0, 0, -1.0 if e == 0 else 1.0))
		ec_group()

	## Sections a..b one band: every section between within BLADE_TOL of the line between the two, one paint through.
	func _loft_fits(rings: Array, sections: Array, zone_of: Callable, a: int, b: int) -> bool:
		var za := float(sections[a][0])
		var zb := float(sections[b][0])
		if absf(zb - za) < 1e-6:
			return false
		for k in range(a, b):
			for f in 8:
				if int(zone_of.call(k, f)) != int(zone_of.call(a, f)):
					return false
		for k in range(a + 1, b):
			var t := (float(sections[k][0]) - za) / (zb - za)
			for f in 8:
				if (rings[a][f] as Vector3).lerp(rings[b][f], t).distance_to(rings[k][f]) > BLADE_TOL:
					return false
		return true

	## A slab cut to an outline: a ragged one (a tattered sail) in quads where two of its triangles make a convex one,
	## three quads each where one stands alone; else ship_ec's grid fill.
	func slab(pts: PackedVector2Array, xf: Transform3D, t: float, zone: int, edge: int) -> void:
		if Geometry2D.convex_hull(pts).size() >= pts.size() + 1:
			super.slab(pts, xf, t, zone, edge)
			return
		ec_group()
		var idx := Geometry2D.triangulate_polygon(pts)
		var u := xf.basis.y.normalized() * t * 0.5
		var p3: Array = []
		var c := Vector3.ZERO
		for q in pts:
			p3.append(xf * Vector3(q.x, 0, q.y))
			c += p3[p3.size() - 1]
		c /= maxf(1.0, pts.size())
		var tris: Array = []
		for i in range(0, idx.size(), 3):
			tris.append([idx[i], idx[i + 1], idx[i + 2]])
		var used := {}
		var quads: Array = []
		for i in tris.size():   # (two triangles sharing a side, their union a convex quad: one face)
			if used.has(i):
				continue
			for j in range(i + 1, tris.size()):
				if used.has(j):
					continue
				var q := _tri_pair(tris[i], tris[j], pts)
				if not q.is_empty():
					used[i] = true
					used[j] = true
					quads.append(q)
					break
		for i in tris.size():
			if used.has(i):
				continue
			var a: Vector3 = p3[tris[i][0]]
			var b: Vector3 = p3[tris[i][1]]
			var e: Vector3 = p3[tris[i][2]]
			var m3 := (a + b + e) / 3.0
			tri(a + u, b + u, e + u, zone, m3 - u)
			tri(a - u, b - u, e - u, zone, m3 + u)
		for q: Array in quads:
			var a: Vector3 = p3[q[0]]
			var b: Vector3 = p3[q[1]]
			var e: Vector3 = p3[q[2]]
			var d: Vector3 = p3[q[3]]
			_flat([a + u, b + u, e + u, d + u], zone, c - u)
			_flat([a - u, b - u, e - u, d - u], zone, c + u)
		for i in pts.size():
			var a: Vector3 = p3[i]
			var b: Vector3 = p3[(i + 1) % pts.size()]
			quad(a - u, b - u, b + u, a + u, edge, c)
		ec_group()

	## Triangles ta and tb (indices into pts) sharing a side: their four corners in order when they make a convex quad, else [].
	func _tri_pair(ta: Array, tb: Array, pts: PackedVector2Array) -> Array:
		var shared: Array = []
		for v in ta:
			if v in tb:
				shared.append(v)
		if shared.size() != 2:
			return []
		var oa: int = ta.filter(func(v: int) -> bool: return not v in shared)[0]
		var ob: int = tb.filter(func(v: int) -> bool: return not v in shared)[0]
		var q := [oa, shared[0], ob, shared[1]]
		var sgn := 0.0
		for k in 4:
			var a := pts[q[k]]
			var b := pts[q[(k + 1) % 4]]
			var cc := pts[q[(k + 2) % 4]]
			var cr := (b - a).cross(cc - b)
			if absf(cr) < 1e-9:
				return []
			if sgn == 0.0:
				sgn = signf(cr)
			elif signf(cr) != sgn:
				return []
		return q

	## Each object's creases found as ever, then its Catmull-Rom edges made Smooth (AUTO: the handles follow the points).
	func _finalize(o: Dictionary) -> void:
		if o.get("_done", false):
			return
		super._finalize(o)
		MCage.smooth_auto(o)

	## An armoured body (ship_armour.gd's shell: its hook ec_shell): a ring at each plate's either end, a point a corner of
	## it, every edge round it and along it one curve - the subdivision makes the roundness, not points (the user,
	## 2026-12-23: "the whole point of e-curves is to be a definition of a much more complex geometry"). A groove is one row
	## of faces, its edges along dipping `depth` in; sharp only at its lips.
	func ec_shell(rings: Array, zones: Array, skip: Array, caps: Array, cap_zone: int, groove: float, depth: float) -> void:
		ec_group()
		var A: GDScript = load("res://scripts/world/models/ship_armour.gd")
		var n := (rings[0] as Array).size()
		var last := rings.size() - 2
		sg += 1
		var grp := sg
		var prev := {}
		for i in last + 1:
			var g := minf(groove / maxf((A.call("_mid", rings[i]) as Vector3).distance_to(A.call("_mid", rings[i + 1])), 0.01), 0.3)
			var f0 := 0.0 if i == 0 else g
			var f1 := 1.0 if i == last else 1.0 - g
			var at := func(f: float) -> Dictionary: return A.call("cage_ring", A.call("_at", rings, i, f), skip)
			var a: Dictionary = at.call(f0)
			var b: Dictionary = at.call(f1)
			if not prev.is_empty():   # (the groove before it)
				var c0: Vector3 = A.call("_mid", prev["p"])
				var c1: Vector3 = A.call("_mid", a["p"])
				var dip: Array = []
				for j in n:
					var p0: Vector3 = prev["p"][j]
					var p1: Vector3 = a["p"][j]
					dip.append(PackedVector3Array([p0.lerp(p1, 0.25) + (c0 - p0).normalized() * depth * 1.33, p0.lerp(p1, 0.75) + (c1 - p1).normalized() * depth * 1.33]))
				_band(prev, a, dip, EmpireKit.IRON, skip, grp)
			var e := 0.02
			var a2: Dictionary = at.call(f0 + e)
			var b2: Dictionary = at.call(f1 - e)
			var along: Array = []
			for j in n:
				var k := (f1 - f0) / 3.0 / e
				along.append(PackedVector3Array([(a["p"][j] as Vector3) + ((a2["p"][j] as Vector3) - (a["p"][j] as Vector3)) * k, (b["p"][j] as Vector3) + ((b2["p"][j] as Vector3) - (b["p"][j] as Vector3)) * k]))
			_band(a, b, along, zones[i], skip, grp)
			_ring_edges(a, skip, i > 0)
			_ring_edges(b, skip, i < last)
			if i == 0 and caps[0]:
				_shell_end(a, cap_zone, ((A.call("_mid", rings[0]) as Vector3) - (A.call("_mid", rings[1]) as Vector3)).normalized())
			if i == last and caps[1]:
				_shell_end(b, cap_zone, ((A.call("_mid", rings[last + 1]) as Vector3) - (A.call("_mid", rings[last]) as Vector3)).normalized())
			prev = b
		ec_group()

	## One row of a shell's faces between its rings `a` and `b`, `along`: each corner's curve from one to the other.
	func _band(a: Dictionary, b: Dictionary, along: Array, zone: Variant, skip: Array, grp: int) -> void:
		var n := (a["p"] as Array).size()
		var mid := Vector3.ZERO
		for j in n:
			mid += ((a["p"][j] as Vector3) + (b["p"][j] as Vector3)) / (2.0 * n)
		for j in n:
			if j in skip:
				continue
			var k := (j + 1) % n
			var ps := [a["p"][j], a["p"][k], b["p"][k], b["p"][j]]
			var nr := _newell(ps).normalized()
			if nr.dot(((ps[0] as Vector3) + ps[1] + ps[2] + ps[3]) * 0.25 - mid) < 0.0:
				ps = [ps[0], ps[3], ps[2], ps[1]]
				nr = -nr
			ec_face(ps, [nr, nr, nr, nr], int(zone[j]) if zone is Array else int(zone), 0.0, grp)
		for j in n:
			_bez(a["p"][j], b["p"][j], along[j])

	func _ring_edges(r: Dictionary, skip: Array, sharp: bool) -> void:
		var n := (r["p"] as Array).size()
		for j in n:
			if not j in skip:
				_bez(r["p"][j], r["p"][(j + 1) % n], r["c"][j], sharp)

	## A shell's end closed: its ring filled with quads (five corners: a point in the middle of its hidden side).
	func _shell_end(r: Dictionary, zone: int, out: Vector3) -> void:
		var p: Array = r["p"]
		if p.size() != 5:
			ec_cap(p, zone, out)
			return
		var h: PackedVector3Array = r["c"][4]
		var m := ((p[4] as Vector3) + (p[0] as Vector3)) * 0.5
		if h.size() == 2:
			m = ((p[4] as Vector3) + (h[0] + h[1]) * 3.0 + (p[0] as Vector3)) / 8.0
		sg += 1
		for q: Array in [[p[0], p[1], p[2], m], [m, p[2], p[3], p[4]]]:
			if _newell(q).dot(out) < 0.0:
				q = [q[0], q[3], q[2], q[1]]
			ec_face(q, [out, out, out, out], zone, 0.0, sg)

	## ShipKit.loft's: the rings its shape needs (within a hair of the drawn ones), RING points round each, curved round
	## and along - a few points for a smooth body.
	func ec_loft(keys: Array, zone: Variant, caps: Array, glow := 0.0) -> void:
		ec_group()
		var rings: Array = []
		var big := 0.0
		for k: Array in keys:
			var ring: Array = []
			for j in RING:
				var q: Vector2 = ShipKit.round_at(TAU * j / RING, k[3])
				ring.append((k[0] as Vector3) + (k[1] as Vector3) * q.x + (k[2] as Vector3) * q.y)
			rings.append(ring)
			big = maxf(big, maxf((k[1] as Vector3).length(), (k[2] as Vector3).length()))
		var last := keys.size() - 1
		var keep: Array = []
		var from := 0
		for i in last:   # (each run of one colour its own rings)
			if i == last - 1 or (zone is Array and int(zone[i + 1]) != int(zone[i])):
				for k: int in MCage.fit_path(rings.slice(from, i + 2), maxf(big * 0.03, 0.004)):
					if keep.is_empty() or int(keep[-1]) != from + k:
						keep.append(from + k)
				from = i + 1
		for w in keep.size() - 1:
			var a: int = keep[w]
			var b: int = keep[w + 1]
			var ca: Vector3 = keys[a][0]
			var cb: Vector3 = keys[b][0]
			for j in RING:
				var g := (j + 1) % RING
				var n0 := ((rings[a][j] as Vector3) - ca).normalized()
				var n1 := ((rings[a][g] as Vector3) - ca).normalized()
				quad_n(rings[a][j], rings[a][g], rings[b][g], rings[b][j], n0, n1, ((rings[b][g] as Vector3) - cb).normalized(), ((rings[b][j] as Vector3) - cb).normalized(), int(zone[a]) if zone is Array else int(zone), glow)
		if caps[0]:
			ec_cap(rings[0], int(zone[0]) if zone is Array else int(zone), ((keys[0][0] as Vector3) - keys[1][0]).normalized())
		if caps[1]:
			ec_cap(rings[last], int(zone[last - 1]) if zone is Array else int(zone), ((keys[last][0] as Vector3) - keys[last - 1][0]).normalized())
		for w in keep.size():
			var a: int = keep[w]
			var h := MCage.round_handles(keys[a][3])
			for j in RING:   # (round it: each eighth of the section's own curve)
				var g := (j + 1) % RING
				var hs := PackedVector3Array()
				for e in 2:
					var q: Vector2 = h[e] if j % 2 == 0 else h[1 - e]
					if j % 2 == 1:
						q = Vector2(q.y, q.x)
					q = q.rotated(PI * 0.5 * (j / 2))
					hs.append((keys[a][0] as Vector3) + (keys[a][1] as Vector3) * q.x + (keys[a][2] as Vector3) * q.y)
				_bez(rings[a][j], rings[a][g], hs, (w == 0 and caps[0]) or (w == keep.size() - 1 and caps[1]))
			if w < keep.size() - 1:
				for j in RING:
					_bez(rings[a][j], rings[keep[w + 1]][j], MCage.path_handles(rings, a, keep[w + 1], j))
		ec_group()

	## The edge p0 -> p1 (if this object has it) a curve with handles `h`.
	func _bez(p0: Vector3, p1: Vector3, h: PackedVector3Array, sharp := false) -> void:
		var o := _obj()
		var ia := _have(o, p0)
		var ib := _have(o, p1)
		if ia < 0 or ib < 0 or ia == ib or h.size() != 2 or not _edge_in(o, ia, ib):
			return
		ECO.set_edge(o, ia, ib, ECO.BEZIER, h, int(ECO.edge(o, ia, ib)["s"]) | (ECO.SHARP if sharp else 0))

	## A bent plate (ShipKit._petal's: `pt`.call(u, v, up), each -1 .. 1): six faces, its long edges curves.
	func ec_bent(pt: Callable, zone: int, _inner: Vector3) -> void:
		ec_group()
		var P := func(u: float, v: float, w: float) -> Vector3: return pt.call(u, v, w)
		var c: Vector3 = P.call(0.0, 0.0, 0.0)
		for q: Array in [[[-1, -1, 1], [1, -1, 1], [1, 1, 1], [-1, 1, 1]], [[-1, -1, -1], [-1, 1, -1], [1, 1, -1], [1, -1, -1]],
				[[-1, -1, 1], [-1, -1, -1], [1, -1, -1], [1, -1, 1]], [[-1, 1, 1], [1, 1, 1], [1, 1, -1], [-1, 1, -1]],
				[[-1, -1, 1], [-1, 1, 1], [-1, 1, -1], [-1, -1, -1]], [[1, -1, 1], [1, -1, -1], [1, 1, -1], [1, 1, 1]]]:
			var ps: Array = q.map(func(k: Array) -> Vector3: return P.call(k[0], k[1], k[2]))
			var nr := _newell(ps).normalized()
			if nr.dot(((ps[0] as Vector3) + ps[1] + ps[2] + ps[3]) * 0.25 - c) < 0.0:
				ps = [ps[0], ps[3], ps[2], ps[1]]
				nr = -nr
			ec_face(ps, [nr, nr, nr, nr], zone)
		for w: float in [-1.0, 1.0]:
			for e: float in [-1.0, 1.0]:
				for k: Array in [[P.call(-1.0, e, w), P.call(0.0, e, w), P.call(1.0, e, w)], [P.call(e, -1.0, w), P.call(e, 0.0, w), P.call(e, 1.0, w)]]:
					var m: Vector3 = (k[1] as Vector3) * 2.0 - ((k[0] as Vector3) + (k[2] as Vector3)) * 0.5
					_bez(k[0], k[2], PackedVector3Array([(k[0] as Vector3).lerp(m, 2.0 / 3.0), (k[2] as Vector3).lerp(m, 2.0 / 3.0)]))
		ec_group()

	## The edge p0 -> p1 (if this object has it) a Catmull-Rom curve with its neighbours prev / next (INF: none); `sharp`: a crease.
	func _curve(o: Dictionary, p0: Vector3, p1: Vector3, prev: Vector3, next: Vector3, sharp := false) -> void:
		var ia := _have(o, p0)
		var ib := _have(o, p1)
		if ia < 0 or ib < 0 or not _edge_in(o, ia, ib):
			return
		ECO.set_edge(o, ia, ib, ECO.BEZIER, ECC.auto_handles(prev, p0, p1, next), (int(ECO.edge(o, ia, ib)["s"]) & ~ECO.SHARP) | (ECO.SHARP if sharp else 0))


## The helpers (static: the recorder calls them by MCage - this script).
class MCage:
	## The handles of a section's first eighth (from its side to its corner), `sq` square: on the curve at its ends and middle.
	static func round_handles(sq: float) -> Array:
		var p1: Vector2 = ShipKit.round_at(PI * 0.25, sq)
		var d: Vector2 = (ShipKit.round_at(PI * 0.125, sq) - (Vector2(1, 0) + p1) * 0.5) * 8.0 / 3.0
		var h1 := maxf(d.x, 0.02)
		return [Vector2(1, maxf(d.y + d.x, 0.02)), p1 + Vector2(h1, -h1)]

	## The skin's slope along the ship (a metre of z) at ring `i`, point `j`.
	static func slope_along(rings: Array, zs: PackedFloat32Array, i: int, j: int) -> Vector3:
		var i0 := maxi(i - 1, 0)
		var i1 := mini(i + 1, rings.size() - 1)
		return ((rings[i1][j] as Vector3) - rings[i0][j]) / maxf(zs[i1] - zs[i0], 1e-5)

	static func hermite(p0: Vector3, m0: Vector3, p1: Vector3, m1: Vector3, u: float) -> Vector3:
		var u2 := u * u
		var u3 := u2 * u
		return p0 * (2.0 * u3 - 3.0 * u2 + 1.0) + m0 * (u3 - 2.0 * u2 + u) + p1 * (3.0 * u2 - 2.0 * u3) + m1 * (u3 - u2)

	## The lines along needed between ring points a and b (b may be n: the first): halved while the curves between them leave
	## the skin by over `tol` at any of the rings `at` (or turn over a quarter round). The left side's mirror the right's.
	static func fit_cols(rings: Array, norms: Array, at: Array, a: int, b: int, n: int, tol: float, cols: Dictionary, flat := false) -> void:
		if b - a < 2:
			return
		var worst := INF if b - a > n / 4 else 0.0
		if worst == 0.0:
			for i: int in at:
				var r: PackedVector3Array = rings[i]
				var m0 := (r[(a + 1) % n] - r[(a + n - 1) % n]) * 0.5 * (b - a)
				var m1 := (r[(b + 1) % n] - r[(b + n - 1) % n]) * 0.5 * (b - a)
				if flat:
					m0 = r[b % n] - r[a]
					m1 = m0
				for k in range(a + 1, b):
					worst = maxf(worst, absf((hermite(r[a], m0, r[b % n], m1, float(k - a) / (b - a)) - r[k]).dot(norms[i][k])))
		if worst <= tol:
			return
		var c := (a + b) / 2 if a < n / 2 else (a + b + 1) / 2
		cols[c] = true
		fit_cols(rings, norms, at, a, c, n, tol, cols, flat)
		fit_cols(rings, norms, at, c, b, n, tol, cols, flat)

	## The rings needed between rings a and b: split where the curves along leave the skin most, while by over `tol`.
	static func fit_rows(rings: Array, norms: Array, zs: PackedFloat32Array, cols: Array, a: int, b: int, tol: float, rows: Dictionary, flat := false) -> void:
		if b - a < 2:
			return
		var dz := zs[b] - zs[a]
		var worst := 0.0
		var at := -1
		for k in range(a + 1, b):
			for j: int in cols:
				var u := (zs[k] - zs[a]) / dz
				var q: Vector3 = (rings[a][j] as Vector3).lerp(rings[b][j], u) if flat else hermite(rings[a][j], slope_along(rings, zs, a, j) * dz, rings[b][j], slope_along(rings, zs, b, j) * dz, u)
				var e := absf((q - rings[k][j]).dot(norms[k][j]))
				if e > worst:
					worst = e
					at = k
		if worst <= tol:
			return
		rows[at] = true
		fit_rows(rings, norms, zs, cols, a, at, tol, rows, flat)
		fit_rows(rings, norms, zs, cols, at, b, tol, rows, flat)

	## Object `o`'s curved edges whose handles are the ones the loop gives (Catmull-Rom through its neighbours - what the
	## recorder computed) made Smooth (AUTO: the handles follow the points as they move, none drawn to drag) rather than
	## Freestyle (handles of their own - only the user makes those; the user, 2026-12-10: "why is that?"). The shape is
	## unchanged. In place; how many edges changed.
	## `within`: also those whose Catmull-Rom handles are that near their own (m); `inner`: not on an open rim (two objects
	## meeting along it keep the very same curve).
	static func smooth_auto(o: Dictionary, within := 0.0, inner := false) -> int:
		var p: PackedVector3Array = o.get("p", PackedVector3Array())
		if p.is_empty() or not (o.get("e") is Dictionary):
			return 0
		var box := AABB(p[0], Vector3.ZERO)
		for q in p:
			box = box.expand(q)
		var tol := maxf(maxf(box.get_longest_axis_size() * 1e-5, 1e-6), within)
		var n := 0
		var uses := {}
		if inner:
			var fs: PackedInt32Array = o["f"]
			for q in fs.size():   # (4 a face)
				var a := fs[q]
				var b := fs[q - 3 if q % 4 == 3 else q + 1]
				var key := Vector2i(mini(a, b), maxi(a, b))
				uses[key] = int(uses.get(key, 0)) + 1
		var es: Dictionary = o["e"]
		for k: Vector2i in es.keys():
			var e: Dictionary = es[k]
			var c: PackedVector3Array = e.get("c", PackedVector3Array())
			var fl := int(e.get("s", 0))
			if int(e.get("k", 0)) != 1 or c.size() != 2 or fl & 4:   # (BEZIER, one span, not AUTO yet)
				continue
			if inner and int(uses.get(Vector2i(mini(k.x, k.y), maxi(k.x, k.y)), 0)) < 2:
				continue
			var auto: Dictionary = ECC.of({"p": p, "f": o["f"], "e": {k: {"k": 1, "c": PackedVector3Array(), "s": fl | 4}}}, k.x, k.y)
			var ac: PackedVector3Array = auto["c"]
			if ac.size() == 2 and ac[0].distance_to(c[0]) <= tol and ac[1].distance_to(c[1]) <= tol:
				es[k] = {"k": 1, "c": PackedVector3Array(), "s": fl | 4}
				n += 1
		return n

	## A lathe profile's indices a cage needs: its ends, every point off its kept neighbours' line by more than tol
	## (Douglas-Peucker on (z, r)); a point repeating its neighbour dropped.
	static func sections(prof: Array, tol: float) -> Array:
		var idx: Array = []
		var pts: Array = []
		for i in prof.size():
			var q := Vector2(float(prof[i][0]), float(prof[i][1]))
			if pts.is_empty() or q.distance_to(pts.back()) > 1e-6:
				pts.append(q)
				idx.append(i)
		if pts.size() < 3:
			return idx
		var keep := {0: true, pts.size() - 1: true}
		_dp(pts, 0, pts.size() - 1, tol, keep)
		var out: Array = []
		for k in pts.size():
			if keep.has(k):
				out.append(idx[k])
		return out

	static func _dp(pts: Array, a: int, b: int, tol: float, keep: Dictionary) -> void:
		var worst := -1
		var far := tol
		for i in range(a + 1, b):
			var c := Geometry2D.get_closest_point_to_segment(pts[i], pts[a], pts[b])
			var dd := (pts[i] as Vector2).distance_to(c)
			if dd > far:
				far = dd
				worst = i
		if worst < 0:
			return
		keep[worst] = true
		_dp(pts, a, worst, tol, keep)
		_dp(pts, worst, b, tol, keep)

	static func path_len(path: Array) -> float:
		var l := 0.0
		for i in range(1, path.size()):
			l += (path[i][0] as Vector3).distance_to(path[i - 1][0])
		return l

	## Does line `f` of the sections `rings` turn a corner at section `i` (over 35 degrees)?
	static func path_corner(rings: Array, i: int, f: int) -> bool:
		if i <= 0 or i >= rings.size() - 1:
			return true
		var u: Vector3 = (rings[i][f] as Vector3) - rings[i - 1][f]
		var v: Vector3 = (rings[i + 1][f] as Vector3) - rings[i][f]
		return u.length_squared() > 1e-8 and v.length_squared() > 1e-8 and u.angle_to(v) > 0.61

	## Line f's slope (a section on) at section i as seen from the span towards `to`: its own side only at a corner.
	static func path_slope(rings: Array, i: int, to: int, f: int) -> Vector3:
		var n := rings.size()
		if not path_corner(rings, i, f):
			return ((rings[i + 1][f] as Vector3) - rings[i - 1][f]) * 0.5
		var d := 1 if to > i else -1
		var p0: Vector3 = rings[i][f]
		var p1: Vector3 = rings[i + d][f]
		if absi(to - i) < 2:
			return (p1 - p0) * float(d)
		var p2: Vector3 = rings[clampi(i + 2 * d, 0, n - 1)][f]
		return (p1 * 4.0 - p2 - p0 * 3.0) * 0.5 * float(d)

	## The handles of line f's curve from section a to b.
	static func path_handles(rings: Array, a: int, b: int, f: int) -> PackedVector3Array:
		return PackedVector3Array([(rings[a][f] as Vector3) + path_slope(rings, a, b, f) * (b - a) / 3.0,
			(rings[b][f] as Vector3) - path_slope(rings, b, a, f) * (b - a) / 3.0])

	## The sections (rings of points, one after another) a run needs for its lines' curves to hold within `tol`.
	static func fit_path(rings: Array, tol: float) -> Array:
		var n := rings.size()
		var keep := {0: true, n - 1: true}
		for i in range(1, n - 1):
			for f in (rings[i] as Array).size():
				if path_corner(rings, i, f) and (rings[i][f] as Vector3).distance_to(rings[i - 1][f]) > tol * 2.0 and (rings[i][f] as Vector3).distance_to(rings[i + 1][f]) > tol * 2.0:
					keep[i] = true
		var k0: Array = keep.keys()
		k0.sort()
		for k in k0.size() - 1:
			_fit_span(rings, k0[k], k0[k + 1], tol, keep)
		var out: Array = keep.keys()
		out.sort()
		return out

	static func _fit_span(rings: Array, a: int, b: int, tol: float, keep: Dictionary) -> void:
		if b - a < 2:
			return
		var worst := -1
		var far := tol
		for f in (rings[a] as Array).size():
			var m0 := path_slope(rings, a, b, f) * (b - a)
			var m1 := path_slope(rings, b, a, f) * (b - a)
			for i in range(a + 1, b):
				var q := hermite(rings[a][f], m0, rings[b][f], m1, float(i - a) / (b - a))
				var along: Vector3 = ((rings[i + 1][f] as Vector3) - rings[i - 1][f]).normalized()
				var dv: Vector3 = q - rings[i][f]
				var dd := (dv - along * dv.dot(along)).length() + dv.length() * 0.1
				if dd > far:
					far = dd
					worst = i
		if worst < 0:
			return
		keep[worst] = true
		_fit_span(rings, a, worst, tol, keep)
		_fit_span(rings, worst, b, tol, keep)
