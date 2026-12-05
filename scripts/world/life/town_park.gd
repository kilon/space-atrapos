class_name TownPark
extends RefCounted
## A town's park (TownPlaces gives it its lots - a city's park, a village's green; CosmosTown's
## builder draws it into the town's one mesh): a low wall round it with gateways onto its
## streets, paths crossing it (a ring round the bigger ones), a pond or basin where they
## meet, lawns and flower beds, trees, benches along the paths, a pavilion, statues - each
## empire in its own taste:
##   Minoa - lawns edged with lilies, cypresses along the walls, a painted pavilion of red
##     columns, a lily pond;
##   Athens - an olive grove on pale earth, a marble exedra (a curved bench), statues;
##   Sparta - an austere exercise ground of packed earth, plane trees round it, a plain
##     shelter, a washing trough, a hoplite in bronze;
##   Mycenae - a walled grove: oaks inside high cyclopean walls, a spring basin, a porch;
##   Ionia - formal: square lawns and beds, gravel paths, a round basin, a pergola;
##   the Cyclades - terraces stepping up to its back, figs, a blue and white pergola.
## A cold world's: frosted gravel for lawns, stones for beds, dark conifers, ice in its pond.
##   TownPark.layout(pk, kind, emp, seed, plan)   # (the plan's: where things stand - plain data)
##   TownPark.build(b, pk, kind, emp, cold)       # (the builder's)

const Y := 0.06                 # its ground (over the town's paving 0.04)
const TREES := {"minoa": "cypress", "athens": "olive", "sparta": "plane", "mycenae": "oak", "ionia": "plane", "cyclades": "fig", "": "olive"}
const WALLS := {"minoa": 0.9, "athens": 0.75, "sparta": 0.4, "mycenae": 1.9, "ionia": 0.8, "cyclades": 0.95, "": 0.8}


## Where a park's things stand (into `pk`): its gardens - a part each: {r, gates ([side 0 -x / 1 +x / 2 -z / 3 +z]),
## pond ([x, z, r] or []), paths ([Rect2]), beds ([Rect2]), lawns ([Rect2]), trees ([x, z, kind, size]), benches
## ([x, z, along x, look x, look z]), statues ([x, z, face x, face z]), pavilion ([Rect2, its open side] or []),
## terrace (Rect2 or none)} - where its people stroll, sit and stop.
static func layout(pk: Dictionary, kind: String, emp: String, seed: int, _plan: Dictionary) -> void:
	var gardens: Array = []
	var haunts: Array = []
	var walks: Array = []
	var gi := 0
	var small := str(pk["role"]) == "green"
	for r: Rect2 in pk["parts"]:
		gi += 1
		var G := {"r": r, "gates": [], "pond": [], "paths": [], "beds": [], "lawns": [], "trees": [], "benches": [], "statues": [], "pavilion": [], "terrace": null}
		var c := r.get_center()
		# Its gates: where a street runs by a side.
		var outs := [Vector2(r.position.x - 2.4, c.y), Vector2(r.end.x + 2.4, c.y), Vector2(c.x, r.position.y - 2.4), Vector2(c.x, r.end.y + 2.4)]
		for s in 4:
			if TownStreets.on_street(kind, emp, Vector3(outs[s].x, 0, outs[s].y), 0.5):
				G["gates"].append(s)
		if (G["gates"] as Array).is_empty():
			G["gates"].append(int(pk["front"]))
		# Its paths: a cross through its middle (from each gate), a ring round the bigger ones.
		var pw := 1.6 if not small else 1.3
		var pond_r := clampf(minf(r.size.x, r.size.y) * 0.13, 1.1, 3.0)
		G["paths"].append(Rect2(r.position.x + 0.6, c.y - pw * 0.5, r.size.x - 1.2, pw))
		G["paths"].append(Rect2(c.x - pw * 0.5, r.position.y + 0.6, pw, r.size.y - 1.2))
		var ring := not small and minf(r.size.x, r.size.y) > 20.0
		var inset := 3.4
		if ring:
			var q := r.grow(-inset)
			for e: Rect2 in [Rect2(q.position.x, q.position.y, q.size.x, pw), Rect2(q.position.x, q.end.y - pw, q.size.x, pw),
					Rect2(q.position.x, q.position.y + pw, pw, q.size.y - pw * 2.0), Rect2(q.end.x - pw, q.position.y + pw, pw, q.size.y - pw * 2.0)]:
				G["paths"].append(e)
		G["pond"] = [c.x, c.y, pond_r]
		# Its quarters (between the cross): lawns (Sparta's: earth - one ground), beds along the paths.
		var quarters: Array = []
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var x0 := c.x + pw * 0.5 + 0.2 if sx > 0.0 else r.position.x + 0.6
				var x1 := r.end.x - 0.6 if sx > 0.0 else c.x - pw * 0.5 - 0.2
				var z0 := c.y + pw * 0.5 + 0.2 if sz > 0.0 else r.position.y + 0.6
				var z1 := r.end.y - 0.6 if sz > 0.0 else c.y - pw * 0.5 - 0.2
				if x1 - x0 < 1.5 or z1 - z0 < 1.5:
					continue
				quarters.append(Rect2(x0, z0, x1 - x0, z1 - z0))
		G["lawns"] = quarters.duplicate()
		var bed_d := 0.9
		for q: Rect2 in quarters:
			if emp == "sparta" or emp == "mycenae":
				break
			# (a bed along the cross path's side of each quarter, clear of the pond)
			var along_x := q.size.x >= q.size.y
			var bx := Rect2(q.position.x + 0.3, (q.position.y if q.position.y > c.y else q.end.y - bed_d), q.size.x - 0.6, bed_d) if along_x \
				else Rect2((q.position.x if q.position.x > c.x else q.end.x - bed_d), q.position.y + 0.3, bed_d, q.size.y - 0.6)
			var pc := Vector2(c.x, c.y)
			if _rect_dist(pc, bx) < pond_r + 1.4:
				if along_x:
					var cut := pond_r + 1.6
					if bx.position.x < c.x:
						bx.size.x = maxf(0.0, (c.x - cut) - bx.position.x)
					else:
						var e := bx.end.x
						bx.position.x = c.x + cut
						bx.size.x = maxf(0.0, e - bx.position.x)
				else:
					var cut := pond_r + 1.6
					if bx.position.y < c.y:
						bx.size.y = maxf(0.0, (c.y - cut) - bx.position.y)
					else:
						var e := bx.end.y
						bx.position.y = c.y + cut
						bx.size.y = maxf(0.0, e - bx.position.y)
			if maxf(bx.size.x, bx.size.y) > 1.2 and minf(bx.size.x, bx.size.y) > 0.6:
				G["beds"].append(bx)
		# Its pavilion: in the quarter farthest from its first gate (the back), open to the cross.
		var back := Vector2.ZERO
		var g0: int = G["gates"][0]
		var gd: Vector2 = [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)][g0]
		var pq := Rect2()
		var best := -INF
		for q: Rect2 in quarters:
			var s := -(q.get_center() - c).normalized().dot(gd) + TownPlaces.roll(seed, 61, gi, roundi(q.position.x)) * 0.3
			if s > best and q.size.x > 4.2 and q.size.y > 4.2:
				best = s
				pq = q
		if pq.size.x > 0.0:
			var pwid := minf(minf(pq.size.x, pq.size.y) - 1.6, 6.5 if not small else 3.6)
			var pc := pq.get_center() + (pq.get_center() - c).normalized() * minf(1.2, (minf(pq.size.x, pq.size.y) - pwid) * 0.4)
			var pr := Rect2(pc.x - pwid * 0.5, pc.y - pwid * 0.5 * 0.75, pwid, pwid * 0.75)
			var open := 0
			var to := c - pc
			if absf(to.x) > absf(to.y):
				open = 1 if to.x > 0.0 else 0
			else:
				open = 3 if to.y > 0.0 else 2
			G["pavilion"] = [pr, open]
			back = pc
		else:   # (no quarter big enough: where a little one would go - Morpheas's "wherever one fits")
			var qb := Rect2()
			for q: Rect2 in quarters:
				if minf(q.size.x, q.size.y) > maxf(2.2, minf(qb.size.x, qb.size.y)):
					qb = q
			if qb.size.x > 0.0:
				var pw2 := minf(qb.size.x, qb.size.y) - 0.6
				var pc2 := qb.get_center()
				var to2 := c - pc2
				G["pavilion_any"] = [Rect2(pc2.x - pw2 * 0.5, pc2.y - pw2 * 0.375, pw2, pw2 * 0.75), (1 if to2.x > 0.0 else 0) if absf(to2.x) > absf(to2.y) else (3 if to2.y > 0.0 else 2)]
		# The Cyclades': its back half a terrace (steps up where the path crosses).
		if emp == "cyclades" and not small:
			var tz := Rect2(r.position.x + 0.4, c.y + pw * 0.5 + 2.0, r.size.x - 0.8, r.end.y - 0.4 - (c.y + pw * 0.5 + 2.0)) if gd.y <= 0.0 \
				else Rect2(r.position.x + 0.4, r.position.y + 0.4, r.size.x - 0.8, (c.y - pw * 0.5 - 2.0) - r.position.y - 0.4)
			if tz.size.y > 4.0:
				G["terrace"] = tz
		# Its trees: in its quarters on a loose grid, clear of its beds, its pavilion, its paths and its pond.
		var want := str(TREES.get(emp, "olive"))
		var gap := 4.2 if emp != "mycenae" else 3.4
		if emp == "minoa":
			gap = 3.2
		var ti := 0
		for q: Rect2 in quarters:
			var nx := maxi(1, int(q.size.x / gap))
			var nz := maxi(1, int(q.size.y / gap))
			for i in nx:
				for j in nz:
					ti += 1
					if emp == "minoa" and not (i == 0 or j == 0 or i == nx - 1 or j == nz - 1):
						continue   # (Minoa's cypresses: rows round its lawns)
					if emp == "sparta" and not (i == 0 or i == nx - 1 or j == 0 or j == nz - 1):
						continue   # (Sparta's: round its open ground)
					var jx := (TownPlaces.roll(seed, 62, gi, ti) - 0.5) * gap * 0.35
					var jz := (TownPlaces.roll(seed, 63, gi, ti) - 0.5) * gap * 0.35
					var p := Vector2(q.position.x + (i + 0.5) * q.size.x / nx + jx, q.position.y + (j + 0.5) * q.size.y / nz + jz)
					if p.distance_to(c) < pond_r + 2.2:
						continue
					if (G["beds"] as Array).any(func(bd: Rect2): return bd.grow(0.7).has_point(p)):
						continue
					if not (G["pavilion"] as Array).is_empty() and (G["pavilion"][0] as Rect2).grow(1.4).has_point(p):
						continue
					if (G["paths"] as Array).any(func(pp: Rect2): return pp.grow(0.9).has_point(p)):
						continue
					if p.x < r.position.x + 1.2 or p.x > r.end.x - 1.2 or p.y < r.position.y + 1.2 or p.y > r.end.y - 1.2:
						continue
					G["trees"].append([p.x, p.y, want, 0.85 + 0.3 * TownPlaces.roll(seed, 64, gi, ti)])
		# Its benches: by the pond along the cross, facing it; along the ring's inner side.
		var bdist := pond_r + 1.9
		for k in 4:
			var d: Vector2 = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)][k]
			var side := Vector2(-d.y, d.x) * (pw * 0.5 + 0.55)
			var p := c + d * (bdist + 0.6) + side
			if not r.grow(-1.0).has_point(p):
				continue
			if small and k > 1:
				break
			G["benches"].append([p.x, p.y, absf(d.x) > 0.5, c.x, c.y])
		# Its statues: at the ends of its cross path, before the walls (one in a green).
		var sn := 0
		for k in 4:
			var d: Vector2 = [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)][k]
			var reach := (r.size.y if absf(d.y) > 0.5 else r.size.x) * 0.5 - 2.2
			var p := c + d * reach
			var gside: int = [3, 2, 1, 0][k]
			if gside in G["gates"]:
				continue   # (a gateway there)
			if reach < pond_r + 3.0:
				continue
			sn += 1
			if small and sn > 1:
				break
			G["statues"].append([p.x, p.y, -d.x, -d.y])
		if not small and (G["statues"] as Array).is_empty():   # (gateways all round: two by its pond instead, on the diagonal)
			for k in 2:
				var d := Vector2(1, 1 if k == 0 else -1).normalized() * (pond_r + 2.4) * (1.0 if k == 0 else -1.0)
				G["statues"].append([c.x + d.x, c.y + d.y, -d.normalized().x, -d.normalized().y])
		if small and (G["statues"] as Array).is_empty():
			var q0: Rect2 = quarters[0] if not quarters.is_empty() else r.grow(-2.0)
			G["statues"].append([q0.get_center().x, q0.get_center().y, (c - q0.get_center()).normalized().x, (c - q0.get_center()).normalized().y])
		# Where its people go: its benches (sit), its pond (stand and look), its pavilion; its paths (stroll).
		for bn: Array in G["benches"]:
			var seat := Vector3(float(bn[0]), Y, float(bn[1]))
			var look := Vector3(float(bn[3]), Y, float(bn[4]))
			var dir := (look - seat).normalized()
			haunts.append([seat + dir * 0.75, look, 1, seat + dir * 0.12])
		for k in 2:
			var a := TAU * TownPlaces.roll(seed, 65, gi, k)
			var q := Vector3(c.x + cos(a) * (pond_r + 0.9), Y, c.y + sin(a) * (pond_r + 0.9))
			if not (G["benches"] as Array).any(func(bn: Array): return Vector2(float(bn[0]), float(bn[1])).distance_to(Vector2(q.x, q.z)) < 1.4):
				haunts.append([q, Vector3(c.x, Y, c.y), 0, q])
		if back != Vector2.ZERO:
			haunts.append([Vector3(back.x, Y, back.y), Vector3(c.x, Y, c.y), 0, Vector3(back.x, Y, back.y)])
		for pp: Rect2 in G["paths"]:
			walks.append(Vector3(pp.get_center().x, Y, pp.get_center().y))
		gardens.append(G)
	pk["gardens"] = gardens
	pk["haunts"] = haunts
	pk["walks"] = walks


static func _rect_dist(p: Vector2, r: Rect2) -> float:
	return Vector2(maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0), maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)).length()


## The park built into `b` (the town's builder; its dice put by - dress): each garden's ground, paths, wall and
## gateways, pond, beds, trees, benches, pavilion and statues.
static func build(b, pk: Dictionary, _kind: String, emp: String, cold: bool) -> void:
	var id: String = b.begin("parks", Vector3((pk["r"] as Rect2).get_center().x, 0, (pk["r"] as Rect2).get_center().y))
	b._bid_free = false
	var pwk := float(b.pv("park_paths", 1.0))
	for G: Dictionary in pk["gardens"]:
		var r: Rect2 = G["r"]
		var c := r.get_center()
		b.dress(Vector3(r.position.x, 0.7, r.position.y))
		b.use(id)
		# Its ground: lawns (a cold world's frosted gravel; Sparta's packed earth, Athens' pale earth under its olives).
		var ground := CosmosTown.LAWN
		var gg := 0.9 if cold else 0.2
		if emp == "sparta" or emp == "athens":
			ground = CosmosTown.EARTH
			gg = 0.45 if emp == "sparta" else 0.72
		match int(b.pv("park_ground", 0)):
			1:
				ground = CosmosTown.LAWN
				gg = 0.9 if cold else 0.2
			2:
				ground = CosmosTown.EARTH
				gg = 0.6
		TownPlaces.slab(b, r, 0.0, Y - 0.01, CosmosTown.EARTH, false, 2)   # (its bed of earth, over the paving)
		for q: Rect2 in G["lawns"]:
			TownPlaces.top(b, q, Y, ground, gg)
		# The Cyclades' terrace: its back raised, a whitewashed retaining wall, steps up the path.
		var tr: Variant = G["terrace"]
		var ty := 0.0
		if tr is Rect2:
			ty = 0.5
			var t: Rect2 = tr
			TownPlaces.slab(b, t, Y, Y + ty, CosmosTown.PALE, true)
			for q: Rect2 in G["lawns"]:
				var qi := q.intersection(t)
				if qi.size.x > 0.5 and qi.size.y > 0.5:
					TownPlaces.top(b, qi.grow(-0.15), Y + ty + 0.01, ground, gg)
			var front_z := t.position.y if t.position.y > c.y else t.end.y
			var dz := -1.0 if t.position.y > c.y else 1.0
			for k in 2:
				var sy := Y + ty * (k + 1) / 3.0
				b.box(Vector3(c.x - 1.0, Y, front_z + dz * (0.9 - k * 0.45)), Vector3(c.x + 1.0, sy, front_z + dz * (0.45 - k * 0.45)), CosmosTown.PALE, true, 2)
		# Its paths (the empire's paving; gravel for Ionia's and Sparta's).
		var pslot := CosmosTown.EARTH if emp in ["ionia", "sparta"] else (CosmosTown.PALE if emp in ["minoa", "cyclades"] else CosmosTown.STONE)
		pslot = [pslot, CosmosTown.STONE, CosmosTown.EARTH, CosmosTown.PALE][clampi(int(b.pv("park_path_paint", 0)), 0, 3)]
		var pg := 0.85 if pslot == CosmosTown.EARTH else -1.0
		for pp: Rect2 in G["paths"]:
			var q := pp
			if pwk != 1.0:
				var gx := (pp.size.x * (pwk - 1.0) * 0.5) if pp.size.x < pp.size.y else 0.0
				var gz := (pp.size.y * (pwk - 1.0) * 0.5) if pp.size.y < pp.size.x else 0.0
				q = pp.grow_individual(gx, gz, gx, gz)
			var py := Y + 0.012 + (ty if tr is Rect2 and (tr as Rect2).encloses(q) else 0.0)
			if tr is Rect2 and (tr as Rect2).intersects(q) and not (tr as Rect2).encloses(q):
				for part: Rect2 in TownPlaces.cut(q, [tr]):
					TownPlaces.top(b, part, Y + 0.012, pslot, pg)
				TownPlaces.top(b, q.intersection(tr), Y + ty + 0.012, pslot, pg)
			else:
				TownPlaces.top(b, q, py, pslot, pg)
		# Its wall round it, gateways onto the streets (posts either side, the empire's on them).
		var wh: float = float(WALLS.get(emp, 0.8)) * float(b.pv("park_wall", 1.0))
		if wh > 0.05:
			b.sub(id, "wall", Vector3(r.position.x, 0, c.y))
			_wall(b, r.grow(-0.35), G["gates"], wh, emp, cold, float(b.pv("park_coping", 1.0)), float(b.pv("park_gate_posts", 1.0)))
		# Its pond (or basin) where the paths meet.
		if not (G["pond"] as Array).is_empty():
			var pr := float(G["pond"][2]) * float(b.pv("park_pond", 1.0))
			var pc := Vector3(float(G["pond"][0]), Y, float(G["pond"][1]))
			b.sub(id, "pond", pc)
			_pond(b, pc, pr, emp, cold, float(b.pv("park_lilies", 1.0)))
		# Its beds: flowers (a cold world's: stones, a stone garden's), a kerb round each.
		var bk := float(b.pv("park_beds", 1.0))
		if bk > 0.01:
			var nbd := 0
			for bd: Rect2 in G["beds"]:
				nbd += 1
				b.sub(id, "bed%d" % nbd, Vector3(bd.get_center().x, Y, bd.get_center().y))
				var by := Y + 0.18 * bk
				TownPlaces.kerb(b, bd, Y, by + 0.04, 0.1, CosmosTown.STONE)
				TownPlaces.top(b, bd, by, CosmosTown.EARTH, 0.15)
				if cold:
					var n := int(bd.size.x * bd.size.y / 0.9)
					for i in n:
						var p := Vector3(bd.position.x + b.rng.randf() * bd.size.x, by, bd.position.y + b.rng.randf() * bd.size.y)
						var s: float = b.rng.randf_range(0.14, 0.3)
						b.lathe(p, [Vector2(s, 0.0), Vector2(s * 0.8, s * 0.6), Vector2(0.0, s * 0.9)], 5, CosmosTown.STONE, false)
				else:
					var along_x := bd.size.x >= bd.size.y
					var n := maxi(1, int((bd.size.x if along_x else bd.size.y) / 0.62 * float(b.pv("park_flowers", 1.0))))
					var fk := float(b.pv("park_flower_size", 1.0))
					for i in n:
						var t := (i + 0.5) / n
						var p := Vector3(bd.position.x + (bd.size.x * t if along_x else bd.size.x * 0.5), by, bd.position.y + (bd.size.y * 0.5 if along_x else bd.size.y * t))
						var s: float = b.rng.randf_range(0.22, 0.32) * fk
						b.lathe(p, [Vector2(s, 0.0), Vector2(s * 1.15, s * 0.7), Vector2(s * 0.7, s * 1.25), Vector2(0.0, s * 1.4)], 6,
							[CosmosTown.LEAF, CosmosTown.BLOOM, CosmosTown.BLOOM] if emp != "minoa" or i % 3 != 1 else [CosmosTown.LEAF, CosmosTown.LEAF, CosmosTown.BLOOM], false)
		# Its trees.
		var nt := 0
		for t: Array in G["trees"]:
			nt += 1
			var p := Vector3(float(t[0]), Y, float(t[1]))
			if tr is Rect2 and (tr as Rect2).has_point(Vector2(p.x, p.z)):
				p.y += ty
			b.sub(id, "tree%d" % nt, p)
			TownPlaces.tree(b, p, str(t[2]), float(t[3]) * float(b.pv("park_tree_size", 1.0)), cold)
		# Its benches.
		var bshare := float(b.pv("park_benches", 1.0))
		var nb := 0
		for bn: Array in G["benches"]:
			nb += 1
			if nb > roundi((G["benches"] as Array).size() * bshare):
				break
			var p := Vector3(float(bn[0]), Y, float(bn[1]))
			b.sub(id, "bench%d" % nb, p)
			b.bench(p, bool(bn[2]), 1.8 * float(b.pv("park_bench_length", 1.0)))
		# Its pavilion.
		var pv_k := int(b.pv("park_pavilion", 0))
		var pa: Array = G["pavilion"] if pv_k != 1 else []
		if pa.is_empty() and pv_k == 2:
			pa = G.get("pavilion_any", [])
		if not pa.is_empty():
			var pr: Rect2 = pa[0]
			var py := Y + (ty if tr is Rect2 and (tr as Rect2).intersects(pr) else 0.0)
			b.sub(id, "pavilion", Vector3(pr.get_center().x, py, pr.get_center().y))
			_pavilion(b, pr, int(pa[1]), emp, py)
		# Its statues.
		var sshare := float(b.pv("park_statues", 1.0))
		var ns := 0
		for st: Array in G["statues"]:
			ns += 1
			if ns > roundi((G["statues"] as Array).size() * sshare):
				break
			var p := Vector3(float(st[0]), Y, float(st[1]))
			if tr is Rect2 and (tr as Rect2).has_point(Vector2(p.x, p.z)):
				p.y += ty
			b.sub(id, "statue%d" % ns, p)
			var h := (2.0 if str(pk["role"]) == "park" else 1.7) * float(b.pv("park_statue_size", 1.0))
			TownPlaces.statue(b, p, h, TownLamps.BRONZE if emp in ["sparta", "mycenae"] else CosmosTown.PALE, Vector3(float(st[2]), 0, float(st[3])).normalized(), emp, 0.8)
		# Where people walk to: its paths' middles.
		for pp: Rect2 in G["paths"]:
			b.spots.append(Vector3(pp.get_center().x, 0, pp.get_center().y))
	b.dressed()
	b.use("ground")


## A wall round `r`, `h` tall, a gateway (2.6 m) in the middle of each side in `gates`: posts either side, the
## empire's on them (Minoa's horns, Athens' and Ionia's urns, Mycenae's great lintel over its gateways).
static func _wall(b, r: Rect2, gates: Array, h: float, emp: String, _cold: bool, cope := 1.0, posts := 1.0) -> void:
	var t := 0.35 if emp != "mycenae" else 0.7
	var slot := CosmosTown.WALL if emp in ["minoa", "cyclades", "athens", "ionia"] else CosmosTown.STONE
	var gw := 2.6
	var sides := [[Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y), 0], [Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), 1],
		[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), 2], [Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), 3]]
	for sd: Array in sides:
		var a: Vector2 = sd[0]
		var e: Vector2 = sd[1]
		var s: int = sd[2]
		var along_x := s >= 2
		var spans: Array = []
		var mid := (a + e) * 0.5
		if s in gates:
			spans.append([a, mid - (Vector2(gw * 0.5, 0) if along_x else Vector2(0, gw * 0.5))])
			spans.append([mid + (Vector2(gw * 0.5, 0) if along_x else Vector2(0, gw * 0.5)), e])
		else:
			spans.append([a, e])
		for sp: Array in spans:
			var p0: Vector2 = sp[0]
			var p1: Vector2 = sp[1]
			var o := Vector2(0, t * 0.5) if along_x else Vector2(t * 0.5, 0)
			var mn := p0.min(p1) - o
			var mx := p0.max(p1) + o
			if along_x:
				mn.x -= t * 0.5
				mx.x += t * 0.5
			else:
				mn.y -= t * 0.5
				mx.y += t * 0.5
			b.box(Vector3(mn.x, 0.0, mn.y), Vector3(mx.x, h, mx.y), slot, h > 0.6, 2)
			if cope > 0.01:
				b.box(Vector3(mn.x - 0.05, h, mn.y - 0.05), Vector3(mx.x + 0.05, h + 0.1 * cope, mx.y + 0.05), CosmosTown.PALE if emp != "mycenae" else CosmosTown.STONE, false)
			if emp in ["minoa", "ionia", "athens"] and h > 0.5:   # (a band of the empire's pattern along it)
				b.box(Vector3(mn.x - 0.01, h * 0.45, mn.y - 0.01), Vector3(mx.x + 0.01, h * 0.45 + minf(0.5, h * 0.4), mx.y + 0.01), CosmosTown.FRESCO, false, 1 | 2)
		if s in gates:
			for k: float in [-1.0, 1.0]:
				var p := mid + (Vector2(k * (gw * 0.5 + 0.2), 0) if along_x else Vector2(0, k * (gw * 0.5 + 0.2)))
				var ph := h + 0.6 * posts
				b.box(Vector3(p.x - 0.3, 0, p.y - 0.3), Vector3(p.x + 0.3, ph, p.y + 0.3), slot, true, 2)
				b.box(Vector3(p.x - 0.36, ph, p.y - 0.36), Vector3(p.x + 0.36, ph + 0.12, p.y + 0.36), CosmosTown.TRIM if emp in ["mycenae", "ionia"] else CosmosTown.PALE, false)
				var top := Vector3(p.x, ph + 0.12, p.y)
				match emp:
					"minoa":
						b.horns(top, along_x, CosmosTown.HORNS, 5)
					"athens", "ionia":
						b.lathe(top, [Vector2(0.1, 0.0), Vector2(0.22, 0.2), Vector2(0.2, 0.42), Vector2(0.1, 0.5), Vector2(0.14, 0.56)], 7, CosmosTown.PALE if emp == "athens" else CosmosTown.GILT, false)
					"cyclades":
						b.dome(top, 0.3, CosmosTown.RED, 0.8)
			if emp == "mycenae":   # (a great lintel over the gateway)
				var q0 := mid - (Vector2(gw * 0.5 + 0.5, 0.45) if along_x else Vector2(0.45, gw * 0.5 + 0.5))
				var q1 := mid + (Vector2(gw * 0.5 + 0.5, 0.45) if along_x else Vector2(0.45, gw * 0.5 + 0.5))
				b.box(Vector3(q0.x, h + 0.72, q0.y), Vector3(q1.x, h + 1.3, q1.y), CosmosTown.STONE, true)


## A pond or a basin on `c` (`r` across): Minoa's an irregular lily pond (a kerb of stones), the others' a basin of
## dressed stone (Ionia's round, the rest square - Sparta's a long trough); water (a cold world's ice).
static func _pond(b, c: Vector3, r: float, emp: String, cold: bool, lilies := 1.0) -> void:
	var g := 0.9 if cold else 0.1
	if emp in ["minoa", "ionia", "cyclades", ""]:
		var seg := 14
		b.lathe(c, [Vector2(r + 0.4, 0.0), Vector2(r + 0.4, 0.3), Vector2(r + 0.05, 0.36), Vector2(r, 0.2)], seg, [CosmosTown.STONE, CosmosTown.PALE, CosmosTown.PALE], false)
		b.lathe(c, [Vector2(r, 0.12), Vector2(0.0, 0.12)], seg, CosmosTown.WATER, false)
		TownSquare._recolour(b, seg, g)
		if emp == "minoa" and not cold:
			var nl := roundi(7.0 * lilies)
			for k in nl:
				var a: float = TAU * k / maxf(nl, 1.0) + b.rng.randf() * 0.4
				var q: Vector3 = c + Vector3(cos(a), 0, sin(a)) * r * b.rng.randf_range(0.35, 0.8) + Vector3(0, 0.13, 0)
				var s: float = b.rng.randf_range(0.18, 0.3)
				b.lathe(q, [Vector2(s, 0.0), Vector2(0.0, 0.004)], 6, CosmosTown.LEAF, false)
				if k % 2 == 0:
					b.lathe(q, [Vector2(0.03, 0.0), Vector2(0.08, 0.06), Vector2(0.05, 0.09)], 5, CosmosTown.BLOOM, false)
		elif emp == "ionia":   # (a jet: a gilt pine cone on a pedestal)
			b.lathe(c, [Vector2(0.2, 0.0), Vector2(0.14, 0.8), Vector2(0.24, 0.9)], 8, CosmosTown.PALE)
			b.lathe(c + Vector3(0, 0.9, 0), [Vector2(0.14, 0.0), Vector2(0.18, 0.15), Vector2(0.0, 0.5)], 8, CosmosTown.GILT, false)
		b.solids.append(AABB(c - Vector3(r + 0.4, 0, r + 0.4), Vector3((r + 0.4) * 2.0, 0.36, (r + 0.4) * 2.0)))
		return
	var hx := r * (1.6 if emp == "sparta" else 1.0)
	var hz := r * (0.55 if emp == "sparta" else 1.0)
	var q := Rect2(c.x - hx, c.z - hz, hx * 2.0, hz * 2.0)
	TownPlaces.kerb(b, q, 0.0, 0.45, 0.3, CosmosTown.STONE)
	TownPlaces.top(b, q, 0.32, CosmosTown.WATER, g)
	b.solids.append(AABB(Vector3(q.position.x - 0.3, 0, q.position.y - 0.3), Vector3(q.size.x + 0.6, 0.45, q.size.y + 0.6)))
	if emp == "mycenae":   # (the spring: a lion's head spout on a stele at its back)
		b.box(c + Vector3(-0.5, 0, hz + 0.3), c + Vector3(0.5, 1.5, hz + 0.6), CosmosTown.STONE, true, 2)
		b.lathe(c + Vector3(0, 1.0, hz + 0.3), [Vector2(0.14, 0.0), Vector2(0.0, 0.2)], 6, CosmosTown.GILT, false)


## Its pavilion over `r` (open to `open`: 0 -x, 1 +x, 2 -z, 3 +z), on `y`: Minoa's painted - red columns, a flat roof
## under the frieze of beam ends and horns; Athens' a marble exedra (a curved bench); Sparta's a plain shelter; Mycenae's a
## porch of red columns on cyclopean stone; Ionia's a pergola of lapis columns; the Cyclades' blue and white.
static func _pavilion(b, r: Rect2, open: int, emp: String, y: float) -> void:
	var c := Vector3(r.get_center().x, y, r.get_center().y)
	var n: Vector3 = [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 0, 1)][open]
	var rt := Vector3.UP.cross(n).normalized()
	var W := r.size.x if absf(n.z) > 0.5 else r.size.y
	var D := r.size.y if absf(n.z) > 0.5 else r.size.x
	TownPlaces.slab(b, r.grow(0.2), y, y + 0.2, CosmosTown.STONE, true, 2)
	var fy := y + 0.2
	if emp == "athens":
		# (an exedra: a curved marble bench round the back, a statue's plinth in its middle)
		var R := minf(W, D * 1.6) * 0.45
		var bc := c + n * (D * 0.3)
		var steps := 10
		for i in steps:
			var a0 := PI * i / steps
			var a1 := PI * (i + 1) / steps
			var d0 := -n * sin(a0) + rt * cos(a0)
			var d1 := -n * sin(a1) + rt * cos(a1)
			var p0 := bc + d0 * R
			var p1 := bc + d1 * R
			var col := Color(CosmosTown.PALE / 255.0, b.rng.randf(), 0.0)
			for e: Array in [[R, R + 0.5, 0.45], [R + 0.45, R + 0.62, 1.15]]:
				var a := bc + d0 * float(e[0]) + Vector3(0, fy - bc.y, 0)
				var bb := bc + d1 * float(e[0]) + Vector3(0, fy - bc.y, 0)
				var cc := bc + d1 * float(e[1]) + Vector3(0, fy - bc.y, 0)
				var dd := bc + d0 * float(e[1]) + Vector3(0, fy - bc.y, 0)
				var up := Vector3(0, float(e[2]), 0)
				b.quad(a + up, bb + up, cc + up, dd + up, Vector3.UP, col)
				b.quad(a, bb, bb + up, a + up, -(d0 + d1).normalized(), col)
				b.quad(dd, cc, cc + up, dd + up, (d0 + d1).normalized(), col)
			b.solids.append(AABB((p0.min(p1)) + Vector3(-0.3, fy - p0.y, -0.3), (p1 - p0).abs() + Vector3(0.6, 0.45, 0.6)))
		return
	var ch := 2.6
	var pillars := emp in ["sparta", "cyclades"]
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p := c + rt * (sx * (W * 0.5 - 0.35)) + n * (sz * (D * 0.5 - 0.35))
			if pillars:
				b.box(Vector3(p.x - 0.2, fy, p.z - 0.2), Vector3(p.x + 0.2, fy + ch, p.z + 0.2), CosmosTown.PALE, true, 2)
			else:
				b.column(Vector3(p.x, fy, p.z), ch, 0.24, emp == "minoa")
	var ry := fy + ch
	var rr := r.grow(0.3)
	if emp in ["ionia", "cyclades"]:
		# (a pergola: beams across, a vine over them)
		for sd: float in [-1.0, 1.0]:
			var q := c + n * (sd * (D * 0.5 - 0.35))
			b.box(Vector3(q.x, ry, q.z) - rt * (W * 0.5 + 0.2) - n.abs() * 0.12, Vector3(q.x, ry + 0.25, q.z) + rt * (W * 0.5 + 0.2) + n.abs() * 0.12,
				CosmosTown.PALE if emp == "cyclades" else CosmosTown.TRIM, false)
		var nbm := int(W / 0.7)
		for i in nbm:
			var u := (i - (nbm - 1) * 0.5) * 0.7
			var q := Vector3(c.x, ry + 0.25, c.z) + rt * u
			b.box(q - rt * 0.05 - n.abs() * (D * 0.5 + 0.25), q + rt * 0.05 + n.abs() * (D * 0.5 + 0.25) + Vector3(0, 0.12, 0), CosmosTown.RED if emp == "cyclades" else CosmosTown.WOOD, false, 2)
		b.box(Vector3(c.x, ry + 0.38, c.z) - rt * (W * 0.38) - n.abs() * (D * 0.36), Vector3(c.x, ry + 0.55, c.z) + rt * (W * 0.38) + n.abs() * (D * 0.36), CosmosTown.LEAF, false)
	else:
		TownPlaces.slab(b, rr, ry, ry + 0.24, CosmosTown.ROOF, true)
		if emp == "minoa":
			b.ring(rr.position, rr.end, ry + 0.24, ry + 0.5, 0.1, CosmosTown.FRIEZE)
			b.ring(rr.position, rr.end, ry + 0.5, ry + 0.64, 0.16, CosmosTown.PALE)
			b.horns(Vector3(c.x, ry + 0.64, c.z) + n * (D * 0.5), absf(n.z) > 0.5, CosmosTown.HORNS, 5)
		elif emp == "mycenae":
			b.ring(rr.position, rr.end, ry + 0.24, ry + 0.5, 0.12, CosmosTown.TRIM)
		else:
			b.ring(rr.position, rr.end, ry + 0.24, ry + 0.42, 0.12, CosmosTown.STONE)
	# (a bench inside along its back)
	b.bench(Vector3(c.x, fy, c.z) - n * (D * 0.5 - 0.6), absf(n.z) > 0.5, minf(W - 1.4, 3.0))
