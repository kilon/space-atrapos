class_name TownSquare
extends RefCounted
## A town's square (TownPlaces gives it its lots; CosmosTown's builder draws it into
## the town's one mesh): open paving with a band inlaid round it, a centrepiece,
## market stalls under striped awnings (pottery, fruit, cloth, bronze), benches, trees
## in pits (the world's own - planted: TownPlaces' trees), and along the back of a
## city's main square a stoa - each empire its own way:
##   Minoa - a fountain under gilt horns (or a great red column carrying the double
##     axe's horns) on a floor medallion, a colonnade of red columns with frescoes;
##   Athens - a marble statue on a tall plinth (or a fountain), a Doric stoa under tiles;
##   Sparta - a trophy: a stele hung with bronze shields, spears crossed (or an altar
##     with its fire), a plain pillared hall;
##   Mycenae - a circle of upright slabs round a stele with its gold mask, a porch of
##     red columns on cyclopean stone;
##   Ionia - a gold armillary on a lapis column (or a fountain), an Ionic stoa;
##   the Cyclades - a great marble figure on white steps (or a domed well), a pergola
##     on square pillars.
## A village's: its well, a stall or two, benches, a tree.
##   TownSquare.layout(sq, kind, emp, seed, plan)   # (the plan's: where things stand - plain data)
##   TownSquare.build(b, sq, kind, emp, cold)       # (the builder's) -> the lamps it lit

const FLOOR_Y := 0.065          # its paving (over the town's 0.04)
const STOA_D := 3.8             # m: a stoa's depth
const STALL_W := 2.7
const STALL_D := 1.7
const WANT := {"minoa": "palm", "athens": "plane", "sparta": "oak", "mycenae": "oak", "ionia": "plane", "cyclades": "fig"}
const CENTRES := {"minoa": ["fountain", "column"], "athens": ["statue", "fountain"], "sparta": ["trophy", "altar"],
	"mycenae": ["circle", "altar"], "ionia": ["armillary", "fountain"], "cyclades": ["figure", "well"], "": ["fountain", "altar"]}


## Where a square's things stand (into `sq`): its courts - a part of it each: {r, F (its frame), c (the
## centrepiece: u, v) and cr (its reach), what (the centrepiece), stoa ([u0, v0, u1, v1] or []), stalls ([u, v,
## facing: 0 +u / 1 -u / 2 -v], each), pits ([u, v] each), benches ([u, v, along u]...)} - its trees, the ground
## they grow in, where its people stand and sit.
static func layout(sq: Dictionary, _kind: String, emp: String, seed: int, _plan: Dictionary) -> void:
	var role := str(sq["role"])
	var front: int = sq["front"]
	var parts: Array = (sq["parts"] as Array).duplicate()
	parts.sort_custom(func(a: Rect2, b: Rect2): return a.get_center().length_squared() < b.get_center().length_squared())
	var courts: Array = []
	var greens: Array = []
	var trees: Array = []
	var haunts: Array = []
	var cs: Array = CENTRES.get(emp, CENTRES[""])
	for pi in parts.size():
		var r: Rect2 = parts[pi]
		var F := TownPlaces.Frame.of(r, front)
		var C := {"r": r, "F": F, "c": [], "cr": 0.0, "what": "", "stoa": [], "stalls": [], "pits": [], "benches": []}
		var L := F.L
		var D := F.D
		var free := D
		if role == "main" and pi == 0 and D >= 12.5 and L >= 16.0:
			var sl := minf(L - 3.0, 27.0)
			C["stoa"] = [-sl * 0.5, D - STOA_D - 0.4, sl * 0.5, D - 0.4]
			free = D - STOA_D - 0.9
		elif pi == 0 and D >= 7.5 and L >= 10.0:   # (where one would fit: Morpheas's "every square deep enough")
			var sl := minf(L - 3.0, 18.0)
			C["stoa_any"] = [-sl * 0.5, D - STOA_D * 0.8 - 0.4, sl * 0.5, D - 0.4]
		# The centrepiece (the first court's): in the middle of what's open.
		if pi == 0:
			var cr := clampf(minf(L, free) * 0.17, 1.1, 2.9)
			if role == "well":
				C["what"] = "well"
				cr = minf(cr, 1.5)
			elif role == "small":
				C["what"] = ["well", "statue", "altar"][int(TownPlaces.roll(seed, 21) * 3.0) % 3]
				cr = minf(cr, 1.6)
			else:
				C["what"] = cs[int(TownPlaces.roll(seed, 22) * cs.size()) % cs.size()]
			C["c"] = [0.0, free * 0.5 + (0.4 if free > 9.0 else 0.0)]
			C["cr"] = cr
		# The stalls: down its two ends, their fronts to the middle - a market court's (the second part) and a
		# shallow one's along its back.
		var cu: float = 0.0
		var crr: float = C["cr"]
		var stalls: Array = []
		if pi > 0 or (free < 9.0 and L >= 12.0):
			var n := int((L - 3.0) / (STALL_W + 0.9))
			for i in n:
				var u := (i - (n - 1) * 0.5) * (STALL_W + 0.9)
				if pi == 0 and absf(u - cu) < crr + STALL_W * 0.5 + 0.9:
					continue
				stalls.append([u, free - STALL_D * 0.5 - 0.5, 2])
		else:
			for sd: float in [-1.0, 1.0]:
				if L < 20.0 and sd > 0.0:
					continue
				var n := int((free - 2.6) / (STALL_W + 0.8))
				for i in n:
					var v := 1.9 + STALL_W * 0.5 + i * (STALL_W + 0.8) + (0.9 if role == "main" else 0.0)
					if v + STALL_W * 0.5 > free - 0.4:
						continue
					stalls.append([sd * (L * 0.5 - STALL_D * 0.5 - 0.7), v, 1 if sd > 0.0 else 0])
		# (a few left out, by the seed: a market not all alike)
		var kept: Array = []
		for i in stalls.size():
			if stalls.size() <= 2 or TownPlaces.roll(seed, 23, pi, i) < 0.82:
				kept.append(stalls[i])
		if role == "well" and kept.size() > 2:
			kept.resize(2)
		C["stalls"] = kept
		# Trees along its front, in pits - clear of the way in to its middle.
		var tn := int((L - 4.0) / 6.5) + 1
		for i in tn:
			var u := (i - (tn - 1) * 0.5) * minf(7.5, (L - 4.0) / maxf(tn - 1, 1))
			if absf(u) < 2.6 and pi == 0 and L > 14.0:
				continue
			if kept.any(func(s: Array): return absf(float(s[0]) - u) < STALL_D * 0.5 + 1.6 and float(s[1]) < 4.2):
				continue
			var at := [u, 1.45]
			C["pits"].append(at)
			var w := F.p2(u, 1.45)
			greens.append(Rect2(w.x - 0.8, w.y - 0.8, 1.6, 1.6))
			trees.append([w, str(WANT.get(emp, ""))])
		# Benches round the centrepiece (the way in from the front left open), by the stoa's ends.
		if pi == 0:
			var c: Array = C["c"]
			var br := crr + 2.3
			if L * 0.5 - br > 1.6 + (STALL_D + 1.6 if kept.any(func(s: Array): return int(s[2]) < 2) else 0.0):
				C["benches"].append([float(c[0]) - br, float(c[1]), false])
				C["benches"].append([float(c[0]) + br, float(c[1]), false])
			if free - float(c[1]) - br > 1.2 and not kept.any(func(s: Array): return int(s[2]) == 2 and absf(float(s[0])) < 2.2):
				C["benches"].append([float(c[0]), float(c[1]) + br, true])
			for bn: Array in C["benches"]:
				var seat := F.p(float(bn[0]), float(bn[1]))
				var look := F.p(float(c[0]), float(c[1]))
				haunts.append([seat + (look - seat).normalized() * 0.75, look, 1, seat + (look - seat).normalized() * 0.12])
			for k in 3:
				var a := PI * (0.25 + 0.75 * k) + TownPlaces.roll(seed, 24, k) * 0.5
				var q := F.p(float(c[0]) + cos(a) * (crr + 1.5), float(c[1]) - absf(sin(a)) * (crr + 1.5) * (1.0 if k != 1 else -0.2))
				haunts.append([q, F.p(float(c[0]), float(c[1])), 0, q])
		for s: Array in kept:
			var fd: Vector2 = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1)][int(s[2])]
			var q := F.p(float(s[0]) + fd.x * (STALL_D * 0.5 + 1.1), float(s[1]) + fd.y * (STALL_D * 0.5 + 1.1))
			haunts.append([q, F.p(float(s[0]), float(s[1])), 0, q])
		courts.append(C)
	sq["courts"] = courts
	sq["greens"] = greens
	sq["trees"] = trees
	sq["haunts"] = haunts


## The square built into `b` (the town's builder; its dice put by - dress): each court's paving, its centrepiece,
## stoa, stalls, benches and tree pits. The lamps it lit: [[flame, kind, light's place, ground]...] (TownLamps').
static func build(b, sq: Dictionary, _kind: String, emp: String, cold: bool) -> Array:
	var lamps: Array = []
	var role := str(sq["role"])
	var id: String = b.begin("plazas", Vector3((sq["r"] as Rect2).get_center().x, 0, (sq["r"] as Rect2).get_center().y))
	b._bid_free = false
	var raise := float(b.pv("plaza_raise", 0.0))
	var y := FLOOR_Y + raise
	for C: Dictionary in sq["courts"]:
		var r: Rect2 = C["r"]
		var F: TownPlaces.Frame = C["F"]
		b.dress(Vector3(r.position.x, 0.5, r.position.y))
		b.use(id)
		# Its paving, a band inlaid round it.
		var floor_slot := CosmosTown.PALE if emp in ["minoa", "cyclades", ""] else CosmosTown.STONE
		floor_slot = [floor_slot, CosmosTown.STONE, CosmosTown.PALE, CosmosTown.RED][clampi(int(b.pv("plaza_paving", 0)), 0, 3)]
		TownPlaces.slab(b, r, 0.03, y, floor_slot, false, 2)
		var bw := 0.42 * float(b.pv("plaza_border", 1.0))
		if bw > 0.01 and r.size.x > 6.0 and r.size.y > 6.0:
			var q := r.grow(-1.1 * float(b.pv("plaza_band_inset", 1.0)))
			var band := CosmosTown.RED if emp in ["minoa", "sparta", "cyclades", "ionia"] else CosmosTown.TRIM
			for e: Rect2 in [Rect2(q.position.x, q.position.y, q.size.x, bw), Rect2(q.position.x, q.end.y - bw, q.size.x, bw),
					Rect2(q.position.x, q.position.y + bw, bw, q.size.y - bw * 2.0), Rect2(q.end.x - bw, q.position.y + bw, bw, q.size.y - bw * 2.0)]:
				TownPlaces.top(b, e, y + 0.006, band)
		if not (C["c"] as Array).is_empty():
			var c := F.p(float(C["c"][0]), float(C["c"][1]), y)
			var cr: float = float(C["cr"]) * float(b.pv("plaza_centre_size", 1.0))
			var what := str(C["what"])
			match int(b.pv("plaza_centre", 0)):
				1: what = "fountain"
				2: what = "statue"
				3: what = "altar"
				4: what = ""
			if what != "":
				b.sub(id, "centrepiece", c)
				# (a roundel in the paving under it: Minoa's medallion, the others' pebble floor)
				var mr := cr + 1.7
				b.picture(CosmosTown.P_MEDALLION if emp == "minoa" else CosmosTown.P_ROUNDEL, c + Vector3(-mr, 0.012, mr), c + Vector3(mr, 0.012, mr), c + Vector3(mr, 0.012, -mr), c + Vector3(-mr, 0.012, -mr), Vector3.UP)
				_centre(b, c, cr, what, emp, -F.dv(), cold, lamps, role)
		var so := int(b.pv("plaza_stoa", 0))
		var sa: Array = C["stoa"] if so != 1 else []
		if sa.is_empty() and so == 2:
			sa = C.get("stoa_any", [])
		if not sa.is_empty():
			var s: Array = sa
			b.sub(id, "stoa", F.p((float(s[0]) + float(s[2])) * 0.5, float(s[3]), y))
			stoa(b, F.rect(s[0], s[1], s[2], s[3]), -F.dv(), emp, y, id)
		var sn := 0
		var share := float(b.pv("plaza_stalls", 1.0))
		for s: Array in C["stalls"]:
			sn += 1
			if sn > roundi((C["stalls"] as Array).size() * share):
				break
			var fd: Vector3 = [F.du(), -F.du(), -F.dv()][int(s[2])]
			var at := F.p(float(s[0]), float(s[1]), y)
			b.sub(id, "stall%d" % sn, at)
			b.dress(at)
			stall(b, at, fd, emp, absi(hash([roundi(at.x * 10.0), roundi(at.z * 10.0)])) % 4)
		b.dress(Vector3(r.end.x, 0.5, r.end.y))
		var bn := 0
		for e: Array in C["benches"]:
			bn += 1
			if bn > roundi((C["benches"] as Array).size() * float(b.pv("plaza_benches", 1.0))):
				break
			var at := F.p(float(e[0]), float(e[1]), y)
			b.sub(id, "bench%d" % bn, at)
			b.bench(at, bool(e[2]) == F.along_x(), 2.0 * float(b.pv("plaza_bench_length", 1.0)))
		var pk := 0.75 * float(b.pv("plaza_tree_pits", 1.0))
		var pn := 0
		for e: Array in C["pits"]:
			pn += 1
			var at := F.p2(float(e[0]), float(e[1]))
			var pr := Rect2(at.x - pk, at.y - pk, pk * 2.0, pk * 2.0)
			b.sub(id, "tree_pit%d" % pn, Vector3(at.x, y, at.y))
			TownPlaces.top(b, pr, y + 0.02, CosmosTown.LAWN if not cold else CosmosTown.EARTH, 0.9 if cold else 0.2)
			var kh := 0.16 * float(b.pv("plaza_pit_kerb", 1.0))
			if kh > 0.01:
				TownPlaces.kerb(b, pr, y, y + kh, 0.16, CosmosTown.STONE)
			TownPlaces.tree(b, Vector3(at.x, y + 0.02, at.y), str(WANT.get(emp, "olive")), 0.9 * float(b.pv("plaza_tree_size", 1.0)), cold)
		# Where people walk to: before its centrepiece, by its ends.
		b.spots.append(F.p(0.0, 1.2))
		if F.L > 14.0:
			b.spots.append(F.p(-F.L * 0.28, F.D * 0.45))
			b.spots.append(F.p(F.L * 0.28, F.D * 0.45))
	b.dressed()
	b.use("ground")
	return lamps


## What stands in a square's middle, on `c` (`cr` its reach, `face` the way it looks - the square's front).
static func _centre(b, c: Vector3, cr: float, what: String, emp: String, face: Vector3, cold: bool, lamps: Array, role: String) -> void:
	match what:
		"fountain":
			fountain(b, c, cr, emp, cold)
		"well":
			well(b, c, emp, cr / 1.5)
		"statue":
			var h := clampf(cr * 1.25, 1.9, 3.4)
			_steps(b, c, cr * 0.75, 2, CosmosTown.STONE)
			TownPlaces.statue(b, c + Vector3(0, 0.36, 0), h, CosmosTown.PALE if emp != "sparta" else TownLamps.BRONZE, face, emp, 1.5 if role == "main" else 1.0)
		"altar":
			_steps(b, c, cr * 0.8, 2, CosmosTown.STONE)
			var a := c + Vector3(0, 0.36, 0)
			var w := cr * 0.42
			b.box(a + Vector3(-w, 0, -w * 0.7), a + Vector3(w, 0.5, w * 0.7), CosmosTown.FRESCO, true, 2)
			b.box(a + Vector3(-w - 0.08, 0.5, -w * 0.7 - 0.08), a + Vector3(w + 0.08, 0.95, w * 0.7 + 0.08), CosmosTown.HORNS, false)
			b.box(a + Vector3(-w - 0.14, 0.95, -w * 0.7 - 0.14), a + Vector3(w + 0.14, 1.06, w * 0.7 + 0.14), CosmosTown.TRIM, false)
			b._sacred(a + Vector3(0, 1.06, 0))
			for sd: float in [-1.0, 1.0]:
				var at := c + Vector3(sd * (cr + 0.5), 0, 0) if absf(face.z) > 0.5 else c + Vector3(0, 0, sd * (cr + 0.5))
				var fl := TownLamps.brazier(b, at, emp)
				lamps.append([fl, TownLamps.BRAZIER, fl + Vector3(0, 0.55, 0), at])
		"column":
			# Minoa's: a great red column on steps, the horns of consecration gilt on it.
			_steps(b, c, cr * 0.8, 3, CosmosTown.STONE)
			var f := c + Vector3(0, 0.54, 0)
			b.box(f + Vector3(-0.75, 0, -0.75), f + Vector3(0.75, 0.5, 0.75), CosmosTown.FRESCO, true, 2)
			b.box(f + Vector3(-0.82, 0.5, -0.82), f + Vector3(0.82, 0.62, 0.82), CosmosTown.PALE, false)
			b.column(f + Vector3(0, 0.62, 0), 4.6, 0.42, true)
			b.horns(f + Vector3(0, 5.22, 0), absf(face.z) > 0.5, CosmosTown.GILT, 8)
			for sd: float in [-1.0, 1.0]:
				var at := c + Vector3(sd * (cr + 0.6), 0, 0) if absf(face.z) > 0.5 else c + Vector3(0, 0, sd * (cr + 0.6))
				var fl := TownLamps.brazier(b, at, emp)
				lamps.append([fl, TownLamps.BRAZIER, fl + Vector3(0, 0.55, 0), at])
		"trophy":
			# Sparta's: a stele on a crimson base, bronze shields hung on its faces, spears crossed behind it.
			_steps(b, c, cr * 0.8, 2, CosmosTown.STONE)
			var f := c + Vector3(0, 0.36, 0)
			b.box(f + Vector3(-0.8, 0, -0.55), f + Vector3(0.8, 0.5, 0.55), CosmosTown.RED, true, 2)
			b.box(f + Vector3(-0.6, 0.5, -0.36), f + Vector3(0.6, 3.6, 0.36), CosmosTown.STONE, true, 2)
			b.box(f + Vector3(-0.66, 2.9, -0.4), f + Vector3(0.66, 3.4, 0.4), CosmosTown.FRESCO, false)
			b.box(f + Vector3(-0.72, 3.6, -0.44), f + Vector3(0.72, 3.78, 0.44), CosmosTown.TRIM, false)
			for sd: float in [-1.0, 1.0]:
				b.shield(f + Vector3(0, 1.75, sd * 0.36), Vector3(0, 0, sd), 0.56)
				b.tube([f + Vector3(sd * 1.0, 0.0, -0.5), f + Vector3(-sd * 1.0, 4.6, -0.5)], [0.03, 0.03], 4, CosmosTown.WOOD)
				b.lathe(f + Vector3(-sd * 1.0, 4.6, -0.5), [Vector2(0.06, 0.0), Vector2(0.0, 0.34)], 4, TownLamps.BRONZE, false)
			var fl := TownLamps.brazier(b, c + Vector3(0, 0, cr + 0.4), emp)
			lamps.append([fl, TownLamps.BRAZIER, fl + Vector3(0, 0.55, 0), c + Vector3(0, 0, cr + 0.4)])
		"circle":
			# Mycenae's: a ring of upright slabs, a way in through it, the stele with its gold mask in the middle.
			var R := cr + 0.5
			var n := int(TAU * R / 1.05)
			var open := atan2(face.z, face.x)
			for i in n:
				var a := TAU * i / n
				if absf(angle_difference(a, open)) < 0.42:
					continue
				var d := Vector3(cos(a), 0, sin(a))
				var t := Vector3(-d.z, 0, d.x)
				var p0 := c + d * R
				var col := Color(CosmosTown.STONE / 255.0, b.rng.randf(), 0.0)
				var hh: float = 1.15 + 0.12 * b.rng.randf()
				var a0 := p0 - t * 0.44 - d * 0.09
				var a1 := p0 + t * 0.44 - d * 0.09
				var b0 := p0 - t * 0.44 + d * 0.09
				var b1 := p0 + t * 0.44 + d * 0.09
				var up := Vector3(0, hh, 0)
				b.quad(b0, b1, b1 + up, b0 + up, d, col)
				b.quad(a1, a0, a0 + up, a1 + up, -d, col)
				b.quad(a0 + up, b0 + up, b1 + up, a1 + up, Vector3.UP, col)
				b.quad(a0, b0, b0 + up, a0 + up, -t, col)
				b.quad(b1, a1, a1 + up, b1 + up, t, col)
				b.solids.append(AABB(p0 - Vector3(0.3, 0, 0.3), Vector3(0.6, hh, 0.6)))
			b.box(c + Vector3(-0.7, 0, -0.5), c + Vector3(0.7, 0.3, 0.5), CosmosTown.STONE, true, 2)
			b.box(c + Vector3(-0.45, 0.3, -0.16), c + Vector3(0.45, 2.3, 0.16), CosmosTown.STONE, true, 2)
			b.box(c + Vector3(-0.48, 1.5, -0.18), c + Vector3(0.48, 1.72, 0.18), CosmosTown.TRIM, false)
			b._sacred(c + Vector3(0, 2.3, 0))
		"armillary":
			# Ionia's: a lapis column on a marble drum, a gold armillary turning its rings over it.
			_steps(b, c, cr * 0.8, 2, CosmosTown.PALE)
			var f := c + Vector3(0, 0.36, 0)
			b.lathe(f, [Vector2(0.8, 0.0), Vector2(0.8, 0.5), Vector2(0.7, 0.58)], 14, [CosmosTown.FRESCO, CosmosTown.PALE])
			b.column(f + Vector3(0, 0.58, 0), 3.2, 0.36)
			var top := f + Vector3(0, 3.78 + 1.25, 0)
			for k in 3:
				var pts: Array = []
				var radii: Array = []
				var bs := Basis(Vector3(1, 0, 0.4 * k).normalized(), 0.5 + 0.7 * k)
				for j in 15:
					pts.append(top + bs * (Vector3(cos(TAU * j / 14.0), 0, sin(TAU * j / 14.0)) * (1.1 - 0.12 * k)))
					radii.append(0.04)
				b.tube(pts, radii, 5, CosmosTown.GILT)
			b.lathe(top - Vector3(0, 0.16, 0), [Vector2(0.0, 0.0), Vector2(0.15, 0.08), Vector2(0.16, 0.2), Vector2(0.0, 0.32)], 8, CosmosTown.GILT, false)
			b.box(top + Vector3(-0.03, -1.25, -0.03), top + Vector3(0.03, -0.1, 0.03), CosmosTown.GILT, false, 1 | 2)
		"figure":
			# The Cyclades': a great marble figure, arms folded, on white steps; blue jars at its feet.
			_steps(b, c, cr * 0.8, 3, CosmosTown.PALE)
			b._figure(c + Vector3(0, 0.54, 0), 2.6)
			b.solids.append(AABB(c + Vector3(-0.6, 0.54, -0.3), Vector3(1.2, 4.6, 0.6)))
		_:
			fountain(b, c, cr, emp, cold)


## Round steps up to a centrepiece: `n` of them, the top `r` across - stood on.
static func _steps(b, c: Vector3, r: float, n: int, slot: int) -> void:
	for k in n:
		var rr := r + (n - 1 - k) * 0.42
		b.box(c + Vector3(-rr, k * 0.18, -rr), c + Vector3(rr, (k + 1) * 0.18, rr), slot, true, 2)


## A fountain on `c`, `r` its basin's reach: a round basin of stone (its wall banded the empire's way), still
## water in it, a pedestal carrying a bowl that brims over - and the empire's own on top (gilt horns, a tripod, a
## gold finial). A cold world's: its water ice.
static func fountain(b, c: Vector3, r: float, emp: String, cold: bool) -> void:
	var seg := 16
	b.lathe(c, [Vector2(r + 0.34, 0.0), Vector2(r + 0.34, 0.16), Vector2(r + 0.1, 0.16)], seg, CosmosTown.STONE, false)
	b.lathe(c, [Vector2(r + 0.1, 0.16), Vector2(r + 0.1, 0.3)], seg, CosmosTown.STONE, false)
	b.lathe(c + Vector3(0, 0.3, 0), [Vector2(r + 0.04, 0.0), Vector2(r + 0.04, 0.5)], seg, CosmosTown.FRESCO, false)   # (its band: the empire's pattern)
	b.lathe(c, [Vector2(r + 0.04, 0.8), Vector2(r + 0.12, 0.84), Vector2(r + 0.12, 0.93), Vector2(r - 0.2, 0.93), Vector2(r - 0.2, 0.55)], seg, CosmosTown.PALE, false)
	b.lathe(c, [Vector2(r - 0.2, 0.74), Vector2(0.0, 0.74)], seg, CosmosTown.WATER, false)
	_recolour(b, seg, 0.9 if cold else 0.1)
	# (the pedestal, its bowl, the water in it)
	var pr := maxf(0.2, r * 0.13)
	b.lathe(c, [Vector2(pr * 1.7, 0.6), Vector2(pr * 1.7, 0.9), Vector2(pr * 1.1, 1.0), Vector2(pr, 1.7), Vector2(pr * 1.3, 1.78)], 10, CosmosTown.PALE, false)
	var bowl := r * 0.42
	b.lathe(c, [Vector2(pr * 1.3, 1.78), Vector2(bowl * 0.7, 1.9), Vector2(bowl, 2.08), Vector2(bowl + 0.05, 2.14), Vector2(bowl - 0.08, 2.14), Vector2(bowl - 0.08, 2.08)], 12,
		CosmosTown.GILT if emp in ["minoa", "ionia", "mycenae"] else CosmosTown.PALE, false)
	b.lathe(c, [Vector2(bowl - 0.08, 2.09), Vector2(0.0, 2.09)], 12, CosmosTown.WATER, false)
	_recolour(b, 12, 0.9 if cold else 0.1)
	var top := c + Vector3(0, 2.09, 0)
	match emp:
		"minoa", "":
			b.box(top + Vector3(-0.1, 0, -0.1), top + Vector3(0.1, 0.4, 0.1), CosmosTown.PALE, false, 2)
			b.horns(top + Vector3(0, 0.4, 0), true, CosmosTown.GILT, 6)
		"athens", "ionia":
			b.lathe(top, [Vector2(0.1, 0.0), Vector2(0.07, 0.45), Vector2(0.3, 0.62), Vector2(0.33, 0.74)], 8, CosmosTown.GILT)
		"sparta":
			b.box(top + Vector3(-0.06, 0, -0.06), top + Vector3(0.06, 0.9, 0.06), TownLamps.BRONZE, false, 2)
			b.shield(top + Vector3(0, 0.6, 0.07), Vector3(0, 0, 1), 0.36)
			b.shield(top + Vector3(0, 0.6, -0.07), Vector3(0, 0, -1), 0.36)
		"mycenae":
			b.lathe(top, [Vector2(0.08, 0.0), Vector2(0.06, 0.4), Vector2(0.24, 0.5), Vector2(0.3, 0.74), Vector2(0.22, 0.98), Vector2(0.0, 1.06)], 8, CosmosTown.GILT, false)
		"cyclades":
			b._figure(top, 0.8)
	b.solids.append(AABB(c - Vector3(r + 0.1, 0, r + 0.1), Vector3((r + 0.1) * 2.0, 0.93, (r + 0.1) * 2.0)))


## The last `quads` quads' green set to `g` (a slot that reads it: water's ice, a lawn's frost).
static func _recolour(b, quads: int, g: float) -> void:
	for k in range(maxi(0, b.cols.size() - quads * 4), b.cols.size()):
		var col: Color = b.cols[k]
		if absf(col.r * 255.0 - CosmosTown.WATER) < 0.5:
			b.cols[k] = Color(col.r, g, col.b, col.a)


## A well on `c`: a stone ring banded the empire's way, two posts and a beam over it, its bucket on a rope -
## the Cyclades' under a little blue dome on four pillars.
static func well(b, c: Vector3, emp: String, k := 1.0) -> void:
	var r := 0.95 * k
	b.lathe(c, [Vector2(r + 0.45, 0.0), Vector2(r + 0.45, 0.14), Vector2(r + 0.12, 0.14)], 12, CosmosTown.STONE, false)
	b.lathe(c + Vector3(0, 0.14, 0), [Vector2(r, 0.0), Vector2(r, 0.5)], 12, CosmosTown.FRESCO, false)
	b.lathe(c, [Vector2(r, 0.64), Vector2(r + 0.08, 0.68), Vector2(r + 0.08, 0.84), Vector2(r - 0.22, 0.84), Vector2(r - 0.22, 0.3)], 12, CosmosTown.PALE, false)
	b.lathe(c, [Vector2(r - 0.22, 0.3), Vector2(0.0, 0.3)], 12, CosmosTown.DARK, false)
	b.solids.append(AABB(c - Vector3(r, 0, r), Vector3(r * 2.0, 0.84, r * 2.0)))
	if emp == "cyclades":
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var p := c + Vector3(sx * (r + 0.2), 0, sz * (r + 0.2))
				b.box(p - Vector3(0.13, 0, 0.13), p + Vector3(0.13, 2.3, 0.13), CosmosTown.PALE, true, 2)
		b.box(c + Vector3(-r - 0.42, 2.3, -r - 0.42), c + Vector3(r + 0.42, 2.5, r + 0.42), CosmosTown.PALE, false)
		b.dome(c + Vector3(0, 2.5, 0), r + 0.2, CosmosTown.RED, 0.8)
	else:
		var post := CosmosTown.WOOD if emp in ["minoa", "", "mycenae"] else CosmosTown.PALE
		for sx: float in [-1.0, 1.0]:
			var p := c + Vector3(sx * (r + 0.16), 0, 0)
			b.box(p - Vector3(0.1, 0, 0.1), p + Vector3(0.1, 2.25, 0.1), post, true, 2)
		b.box(c + Vector3(-r - 0.42, 2.25, -0.12), c + Vector3(r + 0.42, 2.42, 0.12), CosmosTown.WOOD, false)
		if emp in ["minoa", ""]:
			b.horns(c + Vector3(0, 2.42, 0), true, CosmosTown.HORNS, 5)
		elif emp == "athens" or emp == "ionia":
			b.box(c + Vector3(-r - 0.5, 2.42, -0.3), c + Vector3(r + 0.5, 2.5, 0.3), CosmosTown.JAR, false)
	b.tube([c + Vector3(0.2, 2.25, 0), c + Vector3(0.2, 1.35, 0)], [0.015, 0.015], 3, CosmosTown.WOOD)
	b.lathe(c + Vector3(0.2, 1.0, 0), [Vector2(0.13, 0.0), Vector2(0.17, 0.3), Vector2(0.18, 0.35)], 6, CosmosTown.WOOD)


## A market stall, its counter's middle at `at`, its front (where the buyers stand) to `n`: four posts, an
## awning of striped cloth sloping to the front, the counter, and its goods - `what`: 0 pottery, 1 fruit and
## greens in baskets, 2 bolts of cloth, 3 bronze (bowls, a shield or two); crates and a jar behind it.
static func stall(b, at: Vector3, n: Vector3, emp: String, what: int) -> void:
	var k := float(b.pv("plaza_stall_size", 1.0))
	var w := STALL_W * k
	var d := STALL_D * k
	var rt := Vector3.UP.cross(n).normalized()
	var hw := rt.abs() * (w * 0.5)
	var hd := n.abs() * (d * 0.5)
	var cloth: int = [CosmosTown.P_AWNING if emp == "minoa" else CosmosTown.P_CLOTH, CosmosTown.P_CLOTH, CosmosTown.P_AWNING][clampi(int(b.pv("plaza_awning", 0)), 0, 2)]
	var ah := float(b.pv("plaza_awning_height", 1.0))
	for sx: float in [-1.0, 1.0]:
		for sf: float in [-1.0, 1.0]:
			var p := at + rt * (sx * (w * 0.5 - 0.07)) + n * (sf * (d * 0.5 - 0.07))
			b.box(p - Vector3(0.05, 0, 0.05), p + Vector3(0.05, (2.15 if sf > 0.0 else 2.6) * ah, 0.05), CosmosTown.WOOD, false, 1 | 2)
	# (the awning: from over the back posts down past the front ones)
	var a := at - rt * (w * 0.5 + 0.2) - n * (d * 0.5 + 0.1) + Vector3(0, 2.62 * ah, 0)
	var a2 := at + rt * (w * 0.5 + 0.2) - n * (d * 0.5 + 0.1) + Vector3(0, 2.62 * ah, 0)
	var c := at + rt * (w * 0.5 + 0.2) + n * (d * 0.5 + 0.55) + Vector3(0, 2.05 * ah, 0)
	var e := at - rt * (w * 0.5 + 0.2) + n * (d * 0.5 + 0.55) + Vector3(0, 2.05 * ah, 0)
	var nn := (Vector3.UP * (d + 0.65) + n * 0.57).normalized()
	b.picture(cloth, e, c, a2, a, nn)
	b.picture(cloth, e, c, a2, a, -nn)
	b.picture(cloth, e + Vector3(0, -0.24, 0), c + Vector3(0, -0.24, 0), c, e, n)   # (its valance)
	b.picture(cloth, e + Vector3(0, -0.24, 0), c + Vector3(0, -0.24, 0), c, e, -n)
	# (the counter: boards on trestles, a cloth down its front)
	var top := at + Vector3(0, 0.86, 0)
	b.box(at - hw * 0.94 - hd * 0.5 + Vector3(0, 0.8, 0), at + hw * 0.94 + hd * 0.72 + Vector3(0, 0.86, 0), CosmosTown.WOOD, false)
	b.box(at - hw * 0.9 + hd * 0.62 + n * 0.0, at + hw * 0.9 + hd * 0.7 + Vector3(0, 0.8, 0), CosmosTown.FRESCO if emp in ["minoa", "cyclades", "ionia"] else CosmosTown.RED, false, 1 | 2)
	for sx: float in [-0.8, 0.8]:
		var lp := at + rt * (sx * w * 0.5) - n * (d * 0.12)
		b.box(lp - Vector3(0.05, 0, 0.05), lp + Vector3(0.05, 0.8, 0.05), CosmosTown.WOOD, false, 1 | 2)
	b.solids.append(AABB((at - hw - hd * 0.5).min(at + hw + hd * 0.72), (hw * 2.0 + hd * 1.22).abs() + Vector3(0, 0.9, 0)))
	var goods := float(b.pv("plaza_goods", 1.0))
	var n_goods := roundi(4.0 * goods)
	for i in n_goods:
		var u := ((i + 0.5) / maxf(n_goods, 1.0) - 0.5) * (w - 0.5)
		var p: Vector3 = top + rt * u + n * (0.08 + 0.1 * b.rng.randf())
		match what:
			0:
				if i % 2 == 0:
					b._amphora(p, b.rng.randf_range(0.5, 0.7))
				else:
					b.lathe(p, [Vector2(0.09, 0.0), Vector2(0.2, 0.12), Vector2(0.21, 0.26), Vector2(0.12, 0.34), Vector2(0.14, 0.4)], 7, [CosmosTown.JAR, CosmosTown.TRIM, CosmosTown.JAR, CosmosTown.JAR], false)
			1:
				b.lathe(p, [Vector2(0.14, 0.0), Vector2(0.24, 0.16), Vector2(0.25, 0.2)], 7, CosmosTown.WOOD, false)
				b.lathe(p + Vector3(0, 0.17, 0), [Vector2(0.23, 0.0), Vector2(0.15, 0.12), Vector2(0.0, 0.17)], 7, CosmosTown.BLOOM if i % 3 != 2 else CosmosTown.LEAF, false)
			2:
				var q := rt.abs() * 0.18 + n.abs() * 0.3
				b.box(p - q, p + q + Vector3(0, 0.14, 0), [CosmosTown.RED, CosmosTown.FRESCO, CosmosTown.PALE, CosmosTown.TRIM][i % 4], false, 2)
				b.box(p - q * 0.85 + Vector3(0, 0.14, 0), p + q * 0.85 + Vector3(0, 0.26, 0), [CosmosTown.FRESCO, CosmosTown.PALE, CosmosTown.RED, CosmosTown.RED][i % 4], false, 2)
			_:
				if i % 2 == 0:
					b.lathe(p, [Vector2(0.06, 0.0), Vector2(0.08, 0.05), Vector2(0.22, 0.15), Vector2(0.23, 0.19)], 8, TownLamps.BRONZE, false)
				else:
					b.lathe(p, [Vector2(0.07, 0.0), Vector2(0.05, 0.2), Vector2(0.13, 0.32), Vector2(0.1, 0.42)], 7, CosmosTown.GILT if emp in ["minoa", "mycenae", "ionia"] else TownLamps.BRONZE, false)
	if what == 3 and goods > 0.0:   # (a shield hung at its back)
		b.shield(at - n * (d * 0.5 - 0.02) + Vector3(0, 1.75, 0), n, 0.4)
	if what == 2 and goods > 0.0:   # (a length of cloth hung at its back)
		var hp := at - n * (d * 0.5 - 0.03) + Vector3(0, 1.55, 0)
		b.picture(cloth, hp - rt * (w * 0.3) - Vector3(0, 0.55, 0), hp + rt * (w * 0.3) - Vector3(0, 0.55, 0), hp + rt * (w * 0.3) + Vector3(0, 0.55, 0), hp - rt * (w * 0.3) + Vector3(0, 0.55, 0), n)
	if goods > 0.0:   # (behind it: a crate, a jar)
		b._crate(at - rt * (w * 0.5 - 0.5) - n * (d * 0.5 - 0.42), Vector3(0.6, 0.5, 0.6), false)
		if what < 2:
			b._jar_k = 0.62
			b._jar(at + rt * (w * 0.5 - 0.42) - n * (d * 0.5 - 0.42))
			b._jar_k = 1.0


## A stoa over `r`, open to `open` (level: its columns along that side): a step up, the empire's columns in a
## row under an architrave, a back wall (a band of the empire's pattern along it, Minoa's hung with frescoes),
## end walls, a roof (tiles sloping to the front - Athens', Ionia's, Sparta's; flat under a parapet - the
## others'; the Cyclades': a pergola's beams), benches along the wall.
static func stoa(b, r: Rect2, open: Vector3, emp: String, y: float, id: String) -> void:
	var along_x := absf(open.z) > 0.5
	var L := r.size.x if along_x else r.size.y
	var D := r.size.y if along_x else r.size.x
	var back := -open
	var c := Vector3(r.get_center().x, y, r.get_center().y)
	var rt := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var h := 3.1
	var fy := y + 0.18
	TownPlaces.slab(b, r.grow(0.25), y - 0.02, fy, CosmosTown.STONE, true, 2)
	var pergola := emp == "cyclades"
	var wall_c := c + back * (D * 0.5 - 0.17)
	var v0: int = b.verts.size()
	if not pergola:
		b.box(wall_c - rt * (L * 0.5) - back.abs() * 0.15 + Vector3(0, 0.18 - 0.02, 0), wall_c + rt * (L * 0.5) + back.abs() * 0.15 + Vector3(0, 0.18 + h - y + y * 0.0, 0) , CosmosTown.WALL, true, 2)
		for sd: float in [-1.0, 1.0]:   # (its end walls: half its depth)
			var ec := c + rt * (sd * (L * 0.5 - 0.15)) + back * (D * 0.22)
			b.box(ec - rt * 0.15 - back.abs() * (D * 0.26) + Vector3(0, 0.16, 0), ec + rt * 0.15 + back.abs() * (D * 0.26) + Vector3(0, 0.18 + h - y, 0), CosmosTown.WALL, true, 2)
		if emp == "minoa":
			b._repaint(v0, fy, 1, false)
		# (inside, along the wall: the band - or Minoa's frescoes -, benches under it)
		var face := wall_c + open * 0.16
		if emp == "minoa":
			var n := int((L - 2.0) / 3.2)
			for i in n:
				var u := (i - (n - 1) * 0.5) * 3.2
				b.sub(id, "stoa_fresco%d" % (i + 1), face + rt * u + Vector3(0, 1.7, 0), open)
				b.hang([CosmosTown.P_DOLPHINS, CosmosTown.P_BULL, CosmosTown.P_LILIES, CosmosTown.P_SHIELDS][i % 4], face + rt * u + Vector3(0, 1.7 + 0.18 - y + y, 0) + open * 0.005, 2.4, 1.2, open)
		else:
			b.box(face - rt * (L * 0.5 - 0.3) - open.abs() * 0.012 + Vector3(0, 1.5, 0), face + rt * (L * 0.5 - 0.3) + open.abs() * 0.012 + Vector3(0, 2.0, 0), CosmosTown.FRESCO, false, 1 | 2)
		b.sub(id, "stoa_benches", face)
		var nb := int(L / 6.5)
		for i in nb:
			var u := (i - (nb - 1) * 0.5) * 6.5
			b.bench(Vector3(face.x, fy, face.z) + rt * u + open * 0.32, along_x, 2.2)
	# (the columns along its open side, the beam on them)
	b.sub(id, "stoa_columns", c + open * (D * 0.5 - 0.4))
	var cn := maxi(2, int(L / 3.0) + 1)
	var ch := h - 0.42
	for i in cn:
		var u := (i / float(cn - 1) - 0.5) * (L - 0.9)
		var cp := c + open * (D * 0.5 - 0.45) + rt * u
		b.column(Vector3(cp.x, fy, cp.z), ch, 0.3, emp == "minoa")
		if pergola:
			var bp := c + back * (D * 0.5 - 0.45) + rt * u
			b.column(Vector3(bp.x, fy, bp.z), ch, 0.3)
	var beam_c := c + open * (D * 0.5 - 0.45)
	b.sub(id, "stoa_roof", Vector3(c.x, fy + ch, c.z))
	b.box(Vector3(beam_c.x, fy + ch, beam_c.z) - rt * (L * 0.5) - open.abs() * 0.3, Vector3(beam_c.x, fy + ch + 0.42, beam_c.z) + rt * (L * 0.5) + open.abs() * 0.3,
		CosmosTown.TRIM if emp in ["minoa", "mycenae", ""] else CosmosTown.PALE, false)
	var ry := fy + ch + 0.42
	if pergola:
		# (the Cyclades': beams across, blue, a vine over them)
		var bc := c + back * (D * 0.5 - 0.45)
		b.box(Vector3(bc.x, fy + ch, bc.z) - rt * (L * 0.5) - open.abs() * 0.2, Vector3(bc.x, fy + ch + 0.3, bc.z) + rt * (L * 0.5) + open.abs() * 0.2, CosmosTown.PALE, false)
		var nbm := int(L / 0.9)
		for i in nbm:
			var u := (i - (nbm - 1) * 0.5) * 0.9
			var q := Vector3(c.x, ry - 0.1, c.z) + rt * u
			b.box(q - rt * 0.06 - open.abs() * (D * 0.5 + 0.2), q + rt * 0.06 + open.abs() * (D * 0.5 + 0.2) + Vector3(0, 0.14, 0), CosmosTown.RED, false, 2)
		b.box(Vector3(c.x, ry + 0.05, c.z) - rt * (L * 0.36) - open.abs() * (D * 0.4), Vector3(c.x, ry + 0.22, c.z) + rt * (L * 0.36) + open.abs() * (D * 0.4), CosmosTown.LEAF, false)
		b.bench(Vector3(c.x, fy, c.z) + back * (D * 0.5 - 0.5), along_x, minf(L - 2.0, 5.0))
		return
	if emp in ["athens", "ionia", "sparta"]:
		# (a frieze, then tiles sloping from the wall's top down to the front)
		b.box(Vector3(beam_c.x, ry, beam_c.z) - rt * (L * 0.5) - open.abs() * 0.3, Vector3(beam_c.x, ry + 0.3, beam_c.z) + rt * (L * 0.5) + open.abs() * 0.3, CosmosTown.FRESCO if emp != "sparta" else CosmosTown.RED, false, 2)
		var e0 := c + open * (D * 0.5 + 0.35) - rt * (L * 0.5 + 0.3)
		var e1 := c + open * (D * 0.5 + 0.35) + rt * (L * 0.5 + 0.3)
		var r0 := c + back * (D * 0.5 + 0.1) - rt * (L * 0.5 + 0.3)
		var r1 := c + back * (D * 0.5 + 0.1) + rt * (L * 0.5 + 0.3)
		var ye := ry + 0.3
		var yr := ry + 1.25
		var col := Color(CosmosTown.JAR / 255.0, b.rng.randf(), 0.0)
		var sn := (Vector3.UP * (D + 0.45) + open * (yr - ye)).normalized()
		b.quad(Vector3(e0.x, ye, e0.z), Vector3(e1.x, ye, e1.z), Vector3(r1.x, yr, r1.z), Vector3(r0.x, yr, r0.z), sn, col)
		b.quad(Vector3(e0.x, ye - 0.02, e0.z), Vector3(e1.x, ye - 0.02, e1.z), Vector3(r1.x, yr - 0.02, r1.z), Vector3(r0.x, yr - 0.02, r0.z), -sn, Color(CosmosTown.WOOD / 255.0, 0.4, 0.0))
		var pale := Color(CosmosTown.PALE / 255.0, b.rng.randf(), 0.0)
		for sd: float in [-1.0, 1.0]:   # (the gable ends: a triangle of wall either side)
			var q0 := c + rt * (sd * (L * 0.5)) + open * (D * 0.5 - 0.15)
			var q1 := c + rt * (sd * (L * 0.5)) + back * (D * 0.5)
			b.quad(Vector3(q0.x, ry + 0.3, q0.z), Vector3(q1.x, ry + 0.3, q1.z), Vector3(q1.x, yr - 0.05, q1.z), Vector3(q1.x, yr - 0.05, q1.z), rt * sd, pale)
			b.quad(Vector3(q0.x, ry + 0.3, q0.z), Vector3(q1.x, ry + 0.3, q1.z), Vector3(q1.x, ry - 0.5, q1.z), Vector3(q0.x, ry - 0.5, q0.z), rt * sd, pale)
		# (the wall up to the ridge)
		b.box(wall_c - rt * (L * 0.5) - back.abs() * 0.15 + Vector3(0, 0.18 + h - y, 0), wall_c + rt * (L * 0.5) + back.abs() * 0.15 + Vector3(0, yr - 0.04 - wall_c.y + y, 0), CosmosTown.WALL, false, 2)
		b.solids.append(AABB(Vector3(r.position.x, ry, r.position.y), Vector3(r.size.x, 0.4, r.size.y)))
	else:
		# (a flat roof: its slab, Minoa's frieze of beam ends under a pale coping - the others' a cornice)
		TownPlaces.slab(b, r.grow(0.3), ry, ry + 0.2, CosmosTown.ROOF, true)
		var mn := Vector2(r.position.x - 0.3, r.position.y - 0.3)
		var mx := Vector2(r.end.x + 0.3, r.end.y + 0.3)
		if emp == "minoa":
			b.ring(mn, mx, ry + 0.2, ry + 0.5, 0.12, CosmosTown.FRIEZE)
			b.ring(mn, mx, ry + 0.5, ry + 0.66, 0.2, CosmosTown.PALE)
			b.sub(id, "stoa_horns", Vector3(c.x, ry + 0.66, c.z))
			var hn := int(L / 5.0)
			for i in hn:
				var u := (i - (hn - 1) * 0.5) * 5.0
				var hp := c + open * (D * 0.5 + 0.1) + rt * u
				b.horns(Vector3(hp.x, ry + 0.66, hp.z), along_x, CosmosTown.HORNS, 5)
		else:
			b.ring(mn, mx, ry + 0.2, ry + 0.5, 0.15, CosmosTown.STONE)
			b.ring(mn, mx, ry + 0.26, ry + 0.4, 0.17, CosmosTown.TRIM)
