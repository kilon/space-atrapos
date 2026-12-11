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
##   fuselage     - (ec_fuselage) a grid of the stations and ring points it needs - RING_COLS round, more where its paint
##                  or glass changes, the stations within ROW_TOL - its edges Catmull-Rom curves through them, smooth;
##                  a hatch or windows cut in it: ship_ec.gd's (every station kept).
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
const RING_COLS := 8        # a fuselage's ring points at the least
const ROW_TOL := 0.012      # m: a fuselage's station dropped within this of its neighbours' line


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
		var keep := MCage.blade_sections(path, BLADE_TOL)
		var sub: Array = []
		for i: int in keep:
			sub.append(path[i])
		var il: Array = inlay
		if inlay.size() >= 3 and keep.size() > 1:   # (its inlay's span as a share of the sections kept)
			il = inlay.duplicate()
			var n := float(path.size() - 1)
			for s in [1, 2]:
				var f := float(inlay[s]) * n
				var at := 0.0
				for k in keep.size() - 1:
					if f >= float(keep[k]) and f <= float(keep[k + 1]):
						at = (k + (f - float(keep[k])) / maxf(float(keep[k + 1] - keep[k]), 1.0)) / float(keep.size() - 1)
						break
					at = 1.0 if f > float(keep[k + 1]) else at
				il[s] = at
		set_meta("ec_raw", true)
		ShipKit.blade(self, sub, zone, edge, il, flat)
		set_meta("ec_raw", false)

	## ShipKit.fuselage's skin: the stations and ring points it needs (every one where a hatch or windows are cut).
	func ec_fuselage(d: Object, h: Object, rings: Array, norms: Array, hatch: Array, ports: Array, zone_of: Callable, flat: bool, opts: Dictionary) -> void:
		if not hatch.is_empty() or not ports.is_empty() or flat:
			EC.fuselage(d, h, rings, norms, hatch, ports, zone_of, flat, opts)
			return
		var n: int = h.n
		var S: float = d.S
		var gl: Rec = d.glass
		var nr := rings.size()
		var Z: Array = []   # (each fine face's zone, as the old skin had it)
		for i in nr - 1:
			var zm := (float(h.st[i]["z"]) + float(h.st[i + 1]["z"])) * 0.5
			var row := PackedInt32Array()
			for j in n:
				var j1 := (j + 1) % n
				row.append(int(zone_of.call(zm / S, (j + 0.5) / n, (rings[i][j].y + rings[i][j1].y + rings[i + 1][j1].y + rings[i + 1][j].y) * 0.25)))
			Z.append(row)
		var cols := {}
		for k in RING_COLS:
			cols[roundi(float(k) * n / RING_COLS) % n] = true
		for i in nr - 1:   # (where the paint or the glass changes round it)
			for j in n:
				if Z[i][j] != Z[i][(j + n - 1) % n]:
					cols[j] = true
		var J: Array = cols.keys()
		J.sort()
		var rows := {0: true, nr - 1: true}
		for i in range(1, nr - 1):
			if Z[i] != Z[i - 1]:
				rows[i] = true
		MCage.rows_dp(rings, J, 0, nr - 1, ROW_TOL, rows)
		var I: Array = rows.keys()
		I.sort()
		J = MCage.cols_fit(rings, I, J, n, ROW_TOL)   # (round it: the ring points its curves need - a chine, a flat)
		MCage.rows_dp(rings, J, 0, nr - 1, ROW_TOL, rows)
		I = rows.keys()
		I.sort()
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
		var G: Array = []
		var GN: Array = []
		for i: int in I:
			var gr: Array = []
			var gn: Array = []
			for j: int in J:
				gr.append(rings[i][j])
				gn.append(norms[i][j])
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
		for rec: Rec in [self, gl]:   # (its grid's edges curves through its points: Catmull-Rom round and along)
			var o: Dictionary = rec._obj()
			o["smooth"] = true
			for a in G.size():
				for b in m:
					var p0: Vector3 = G[a][b]
					var pr: Vector3 = G[a][(b + m - 1) % m]
					var p1: Vector3 = G[a][(b + 1) % m]
					var p2: Vector3 = G[a][(b + 2) % m]
					rec._curve(o, p0, p1, pr, p2, a == 0 or a == G.size() - 1)   # (its nose's and transom's rims creases: the caps flat)
					if a + 1 < G.size():
						rec._curve(o, p0, G[a + 1][b], G[a - 1][b] if a > 0 else Vector3.INF, G[a + 2][b] if a + 2 < G.size() else Vector3.INF)
		ec_end_object()
		gl.ec_end_object()
		d.set_meta("ec_skin", {"hole": 0, "ported": 0, "cage": [I.size(), m], "object": skin})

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

	## The edge p0 -> p1 (if this object has it) a Catmull-Rom curve with its neighbours prev / next (INF: none); `sharp`: a crease.
	func _curve(o: Dictionary, p0: Vector3, p1: Vector3, prev: Vector3, next: Vector3, sharp := false) -> void:
		var ia := _have(o, p0)
		var ib := _have(o, p1)
		if ia < 0 or ib < 0 or not _edge_in(o, ia, ib):
			return
		ECO.set_edge(o, ia, ib, ECO.BEZIER, ECC.auto_handles(prev, p0, p1, next), (int(ECO.edge(o, ia, ib)["s"]) & ~ECO.SHARP) | (ECO.SHARP if sharp else 0))


## The helpers (static: the recorder calls them by MCage - this script).
class MCage:
	## Object `o`'s curved edges whose handles are the ones the loop gives (Catmull-Rom through its neighbours - what the
	## recorder computed) made Smooth (AUTO: the handles follow the points as they move, none drawn to drag) rather than
	## Freestyle (handles of their own - only the user makes those; the user, 2026-12-10: "why is that?"). The shape is
	## unchanged. In place; how many edges changed.
	static func smooth_auto(o: Dictionary) -> int:
		var p: PackedVector3Array = o.get("p", PackedVector3Array())
		if p.is_empty() or not (o.get("e") is Dictionary):
			return 0
		var box := AABB(p[0], Vector3.ZERO)
		for q in p:
			box = box.expand(q)
		var tol := maxf(box.get_longest_axis_size() * 1e-5, 1e-6)
		var n := 0
		var es: Dictionary = o["e"]
		for k: Vector2i in es.keys():
			var e: Dictionary = es[k]
			var c: PackedVector3Array = e.get("c", PackedVector3Array())
			var fl := int(e.get("s", 0))
			if int(e.get("k", 0)) != 1 or c.size() != 2 or fl & 4:   # (BEZIER, one span, not AUTO yet)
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

	## A blade path's section indices it needs: a section dropped when its centre, half chord and thickness are within
	## tol of the blend of its kept neighbours (by its place between them along the path).
	static func blade_sections(path: Array, tol: float) -> Array:
		var n := path.size()
		if n <= 2:
			return range(n)
		var keep := {0: true, n - 1: true}
		_bdp(path, 0, n - 1, tol, keep)
		var out: Array = keep.keys()
		out.sort()
		return out

	static func _bdp(path: Array, a: int, b: int, tol: float, keep: Dictionary) -> void:
		var worst := -1
		var far := tol
		var la := 0.0
		var lens := PackedFloat32Array([0.0])
		for i in range(a + 1, b + 1):
			la += (path[i][0] as Vector3).distance_to(path[i - 1][0])
			lens.append(la)
		for i in range(a + 1, b):
			var t := lens[i - a] / maxf(la, 1e-9)
			var c: Vector3 = (path[a][0] as Vector3).lerp(path[b][0], t)
			var h: Vector3 = (path[a][1] as Vector3).lerp(path[b][1], t)
			var th := lerpf(float(path[a][2]), float(path[b][2]), t)
			var dd := maxf(maxf((path[i][0] as Vector3).distance_to(c) + ((path[i][1] as Vector3) - h).length(), 0.0), absf(float(path[i][2]) - th) * 0.5)
			if dd > far:
				far = dd
				worst = i
		if worst < 0:
			return
		keep[worst] = true
		_bdp(path, a, worst, tol, keep)
		_bdp(path, worst, b, tol, keep)

	## The ring points (columns of `rings`, n round) a fuselage's curves need: J and, one at a time, the point farthest off
	## the Catmull-Rom curve through the kept ones (in rows I) while one's farther than tol. Sorted.
	static func cols_fit(rings: Array, I: Array, J: Array, n: int, tol: float) -> Array:
		var out: Array = J.duplicate()
		out.sort()
		for guard in n:
			var worst := -1
			var far := tol
			var m := out.size()
			for i: int in I:
				for b in m:
					var ja: int = out[b]
					var jb: int = out[(b + 1) % m]
					var span := (jb - ja + n) % n
					if span < 2:
						continue
					var h := ECC.auto_handles(rings[i][out[(b + m - 1) % m]], rings[i][ja], rings[i][jb], rings[i][out[(b + 2) % m]])
					var p0: Vector3 = rings[i][ja]
					var p3: Vector3 = rings[i][jb]
					for k in range(1, span):
						var q: Vector3 = rings[i][(ja + k) % n]
						var dd := INF
						for st in 25:
							var t := st / 24.0
							var u := 1.0 - t
							var c := p0 * (u * u * u) + h[0] * (3.0 * u * u * t) + h[1] * (3.0 * u * t * t) + p3 * (t * t * t)
							dd = minf(dd, q.distance_to(c))
						if dd > far:
							far = dd
							worst = (ja + k) % n
			if worst < 0:
				break
			out.append(worst)
			out.sort()
		return out

	## A fuselage's stations (rows of `rings`) between a and b kept where a ring's points in columns J are off the
	## line between its kept neighbours' by more than tol (Douglas-Peucker on the rings).
	static func rows_dp(rings: Array, J: Array, a: int, b: int, tol: float, keep: Dictionary) -> void:
		if b - a < 2:
			return
		var worst := -1
		var far := tol
		for i in range(a + 1, b):
			var dd := 0.0
			for j: int in J:
				var pa: Vector3 = rings[a][j]
				var pb: Vector3 = rings[b][j]
				var pi: Vector3 = rings[i][j]
				var seg := pb - pa
				var t := clampf((pi - pa).dot(seg) / maxf(seg.length_squared(), 1e-12), 0.0, 1.0)
				dd = maxf(dd, pi.distance_to(pa + seg * t))
			if dd > far:
				far = dd
				worst = i
		if worst < 0:
			return
		keep[worst] = true
		rows_dp(rings, J, a, worst, tol, keep)
		rows_dp(rings, J, worst, b, tol, keep)
