extends RefCounted
## The river boats' network and timetable (the 3D game) - numbers only, like SeaTraffic: where every boat is
## at any time is a function of the galaxy's clock, so nothing of it is saved and a boat far from you costs
## nothing. (No class name: loaded by path - river_boats.gd sails them.)
##
## The network: a world's rivers (PlanetWater) as a graph of their points - each river's points in a chain
## (downstream), a tributary's, a cut's and an island's channel's last point linked to the point it runs into
## (`join`), a fork's first to the point it leaves (`from`), a river into a lake to the one out of it. A Minoan
## city's cut (its canals' outlet, dug on to a river) puts the city on it.
##
## The connections: two cities the rivers join (the shortest way along the graph - a fork's branch when it's
## shorter), and each city and the harbour at the mouth its way down reaches (SeaPorts: by the mouth - a river
## harbour of the city's own where there was none): BOATS barges each (SeaShipLook's "barge": oared, in the
## city's empire's look). A boat's round: moored at its berth in its city's canal ring (TownCanal's: each ring
## stretch's outer quay) - or at its harbour's quay - for STAY s, round the ring and out by the outlet, down its
## cut, along the rivers, up the other's cut and round its ring to its berth there; back. Downstream it rides the
## current (faster), upstream it rows against it (slower), in the canals and at sea it rows steady.
##   RT.graph(w)                      # [PackedInt32Array per point: its neighbours]
##   RT.route(w, G, a, b)             # point indices a .. b along the graph ([] - none)
##   RT.sea_mouth(w, G, ri)           # where cut `ri`'s way down reaches the sea (a point) or -1
##   RT.lines(shape, towns, ports)    # the boats: [{id, a, b, empire, name, tracks [2], times [2], trip [2], stay, cycle, phase}]
##   RT.state(ln, t)                  # {pos (planet-local, on the water), fwd, speed, moored, at ("a"/"b"/"")}

const PW := preload("res://scripts/world/space/planet_water.gd")
const LOOK := preload("res://scripts/world/looks/hover_barge_look.gd")
const FMT := 3                    # the lines' make (2: the hover barges' - smoothed ways, speed profiles; river_boats.gd's key)
const BOATS := 2                  # barges a connection
const STAY := 25.0                # s at each stop (its ends: a city's berth, a harbour's quay) - was 140
const ROW := 2.0                  # m/s: (the oared barges' - before 2026-12-08) rowing in still water
const CANAL := 1.3                # m/s: (theirs) in a town's canals
const SEA := 2.6                  # m/s: (theirs) along the shore to a harbour
const RIVER_V := 48.0             # m/s: a hover barge on a river (2026-12-08: 24, then doubled - the oared barges went 2: 0.7 upstream to 5 down)
const CANAL_V := 18.0             # m/s: ...in a town's canals, on the straight (the oared: 1.3)
const SEA_V := 56.0               # m/s: ...along the shore (2026-12-08: 28, then doubled; the oared: 2.6)
const CURRENT_K := 0.35           # of the river's current with it (or against it), at most CURRENT_MAX
const CURRENT_MAX := 3.0
const A_LAT := 2.2                # m/s2: the most it swings round a bend (its speed there: sqrt(A_LAT x the bend's radius))
const ACCEL := 4.0                # m/s2 away from a stop
const BRAKE := 4.0                # m/s2 into one, or a bend
const MIN_V := 2.0                # m/s: the least it goes under way (round the tightest corner)
const STEP := 3.0                 # m between a way's points (laid out again, smoothed)
const DOCK_T := 5.0               # s: its deck brought level with the landing over the last of a trip (and back after)
const MAX_TURN := 1.6             # rad/s: the most its heading swings (river_barge.gd holds it to this)
const TURN_ACC := 2.5             # rad/s2: how fast its swing itself picks up or dies away (no snap into a turn)
const HAIRPIN := 1.75             # rad: a way's points turning sharper than this left out (no doubling back)
const TURN_K := 3.0               # 1/s: its swing toward its way's heading (the error's share a second)
const LANE_MIN := 1.6             # m: its lane off the middle at the least (two pass, a hull's beam and some apart - on a
                                  # narrow stream hovering out over its bank a little; its middle kept 0.6 m in the water)
const LANE_SEA := 5.0             # m: ...on open water (the sea's ways: shared by both ways of a connection)
const LANE_GAP := 0.5             # m: kept off the river's edge (its lane: to the right of the middle, as far as the water allows)
const MOUTH_NEAR := 900.0         # m: a harbour this near a river's mouth is its
const COAST_MAX := 5000.0         # m: two cities' river mouths this near - a way along the shore between them
const BEAM := 2.8                 # m (the barge's - hover_barge_look.gd's BEAM: its berth beside the steps, its lane round the ring the outer side)
const LANE := TownCanal.CITY_HW - BEAM * 0.5 - 0.1   # m off a ring canal's middle: the boats under way keep to the outer side
const RAMP := 8.0                 # m along the canal to pull over to its berth
const NAMES := ["Kallirhoe", "Asopis", "Peneia", "Ladonis", "Acheloa", "Alpheia", "Kephissa", "Ismenis", "Strymonis", "Kaistria",
	"Meandra", "Hermia", "Eurotas", "Inachia", "Kladea", "Selinous"]


# --- The network ---------------------------------------------------------------------------

## Each point's neighbours along the rivers, their joins, forks and lakes.
static func graph(w) -> Array:
	var G: Array = []
	G.resize(w.pts.size())
	for i in w.pts.size():
		G[i] = PackedInt32Array()
	var link := func(a: int, b: int) -> void:
		if a < 0 or b < 0 or a == b:
			return
		var ga: PackedInt32Array = G[a]
		if not ga.has(b):
			ga.append(b)
			G[a] = ga
			var gb: PackedInt32Array = G[b]
			gb.append(a)
			G[b] = gb
	var into_lake := {}   # lake -> [last points of the rivers into it]
	var out_lake := {}    # lake -> [first points of the rivers out of it]
	for ri in w.rivers.size():
		var rv: Dictionary = w.rivers[ri]
		var f := int(rv["first"])
		var last := f + int(rv["count"]) - 1
		for i in range(f, last):
			link.call(i, i + 1)
		link.call(last, int(rv.get("join", -1)))
		link.call(f, int(rv.get("from", -1)))
		if str(rv["into"]) == "lake" and int(rv.get("into_lake", -1)) >= 0:
			var l: Array = into_lake.get(int(rv["into_lake"]), [])
			l.append(last)
			into_lake[int(rv["into_lake"])] = l
		if int(rv.get("from_lake", -1)) >= 0:
			var l: Array = out_lake.get(int(rv["from_lake"]), [])
			l.append(f)
			out_lake[int(rv["from_lake"])] = l
	for lk in into_lake:   # (across a lake: from each river into it to each out of it)
		for a: int in into_lake[lk]:
			for b: int in out_lake.get(lk, []):
				link.call(a, b)
	return G


## The shortest way from point `a` to point `b` along graph `G` (point indices, both ends in) - [] if none.
## `goal` (instead of `b`): a Callable(i) -> bool - the nearest point it holds for.
static func route(w, G: Array, a: int, b: int, goal: Callable = Callable()) -> PackedInt32Array:
	var n: int = w.pts.size()
	var dist := PackedFloat32Array()
	dist.resize(n)
	dist.fill(INF)
	var prev := PackedInt32Array()
	prev.resize(n)
	prev.fill(-1)
	var hf := PackedFloat32Array()
	var hk := PackedInt32Array()
	dist[a] = 0.0
	PW._push(hf, hk, 0.0, a)
	var found := -1
	while hk.size() > 0:
		var c := hk[0]
		var dc := hf[0]
		PW._pop(hf, hk)
		if dc > dist[c]:
			continue
		if c == b or (goal.is_valid() and goal.call(c)):
			found = c
			break
		for nb: int in G[c]:
			var nd: float = dc + w.pts[c].distance_to(w.pts[nb])
			if nd < dist[nb]:
				dist[nb] = nd
				prev[nb] = c
				PW._push(hf, hk, nd, nb)
	var out := PackedInt32Array()
	if found < 0:
		return out
	var k := found
	while k >= 0:
		out.append(k)
		k = prev[k]
	out.reverse()
	return out


## Where cut `ri`'s way down the rivers reaches the sea (the last point of a river into it - the nearest along
## the graph), or -1.
static func sea_mouth(w, G: Array, ri: int) -> int:
	var ends := {}
	for rv: Dictionary in w.rivers:
		if str(rv["into"]) == "sea":
			ends[int(rv["first"]) + int(rv["count"]) - 1] = true
	if ends.is_empty():
		return -1
	var r := route(w, G, int(w.rivers[ri]["first"]), -1, func(i: int) -> bool: return ends.has(i))
	return r[r.size() - 1] if not r.is_empty() else -1


# --- The boats ------------------------------------------------------------------------------

## The boats of a world (worker-safe): `towns` its town sites, `ports` its harbours (SeaPorts).
static func lines(shape, towns: Array, ports: Array) -> Array:
	var out: Array = []
	var w = shape.water
	if w == null or towns.is_empty():
		return out
	var cuts: Array = []   # [river, town]
	for ri in w.rivers.size():
		var rv: Dictionary = w.rivers[ri]
		if str(rv["kind"]) == "cut" and int(rv["town"]) >= 0 and int(rv["town"]) < towns.size():
			cuts.append([ri, int(rv["town"])])
	if cuts.is_empty():
		return out
	var G := graph(w)
	var R: float = shape.radius
	var used := {}   # town -> berths given out
	var named := {}
	var conns: Array = []   # [kind a, index a, kind b, index b, legs ({river: point indices} / {sea: unit directions})]
	var mouth: Array = []   # each cut's mouth (a point; -1: none)
	for x in cuts.size():
		mouth.append(sea_mouth(w, G, int(cuts[x][0])))
	for x in cuts.size():
		var ra: Dictionary = w.rivers[int(cuts[x][0])]
		for y in range(x + 1, cuts.size()):
			var rb: Dictionary = w.rivers[int(cuts[y][0])]
			var way := route(w, G, int(ra["first"]), int(rb["first"]))
			if not way.is_empty():
				conns.append(["town", int(cuts[x][1]), "town", int(cuts[y][1]), [{"river": way}]])
				continue
			# (two cities whose rivers reach the sea apart: down one, along the shore, up the other)
			var ma: int = mouth[x]
			var mb: int = mouth[y]
			if ma < 0 or mb < 0 or (w.pts[ma] as Vector3).distance_to(w.pts[mb]) > COAST_MAX:
				continue
			var sw := _sea_way(shape, (w.pts[ma] as Vector3).normalized(), (w.pts[mb] as Vector3).normalized())
			if sw.is_empty():
				continue
			var down := route(w, G, int(ra["first"]), ma)
			var up := route(w, G, mb, int(rb["first"]))
			if down.is_empty() or up.is_empty():
				continue
			conns.append(["town", int(cuts[x][1]), "town", int(cuts[y][1]), [{"river": down}, {"sea": sw}, {"river": up}]])
		var m: int = mouth[x]
		if m < 0:
			continue
		var md: Vector3 = w.pts[m].normalized()
		var best := -1
		var bd := MOUTH_NEAR
		for pi in ports.size():
			var dd: float = acos(clampf((ports[pi]["dir"] as Vector3).dot(md), -1.0, 1.0)) * R
			if dd < bd:
				bd = dd
				best = pi
		if best >= 0:
			conns.append(["town", int(cuts[x][1]), "port", best, [{"river": route(w, G, int(ra["first"]), m)}]])
	for ci in conns.size():
		var cn: Array = conns[ci]
		for k in BOATS:
			var seed := absi(hash("%d|%s%d|%s%d|%d" % [ci, cn[0], cn[1], cn[2], cn[3], k]))
			var ends: Array = []
			var ok := true
			for e in 2:
				var kind: String = cn[e * 2]
				var idx: int = cn[e * 2 + 1]
				if kind == "town":
					var bs := berths(towns[idx])
					if bs.is_empty():
						ok = false
						break
					var nu := int(used.get(idx, 0))
					used[idx] = nu + 1
					ends.append(["town", idx, bs[nu % bs.size()]])
				else:
					var slot := int(used.get("p%d" % idx, 0))
					used["p%d" % idx] = slot + 1
					ends.append(["port", idx, slot])
			if not ok:
				continue
			var legs: Array = cn[4]
			var fwd := _track2(shape, towns, ports, ends[0], legs, ends[1], false)
			var back := _track2(shape, towns, ports, ends[1], legs, ends[0], true)
			if fwd.is_empty() or back.is_empty():
				continue
			var name := ""
			for q in NAMES.size():
				var nm: String = NAMES[(seed + q * 5) % NAMES.size()]
				if not named.has(nm):
					name = nm
					break
			if name == "":
				name = "%s II" % NAMES[seed % NAMES.size()]
			named[name] = true
			var home: Dictionary = towns[int(cn[1])]
			var ln := {"id": "rb%d_%d" % [ci, k], "a": [cn[0], cn[1]], "b": [cn[2], cn[3]], "empire": str(home.get("empire", "minoa")),
				"name": name, "seed": seed, "tracks": [fwd["pts"], back["pts"]], "times": [fwd["t"], back["t"]],
				"trip": [float(fwd["t"][fwd["t"].size() - 1]), float(back["t"][back["t"].size() - 1])], "stay": STAY, "kind": "hover_barge",
				"length": [fwd["len"], back["len"]], "fmt": FMT, "tan": [fwd["tan"], back["tan"]], "vel": [fwd["vel"], back["vel"]],
				"bank": [fwd["bank"], back["bank"]], "town": [fwd["town"], back["town"]], "ends": [ends[0], ends[1]]}
			ln["cycle"] = STAY * 2.0 + float(ln["trip"][0]) + float(ln["trip"][1])
			ln["phase"] = float(k) / BOATS * float(ln["cycle"]) + float(seed % 97)
			out.append(ln)
	return out


## A Minoan city's river boats' berths (TownCanal: beside each ring stretch's steps), round its ring in the boats'
## way: each {u (along its loop: m from the outlet's end), at (town-local, on the water), side}.
static func berths(site: Dictionary) -> Array:
	var cs := TownCanal.plan(str(site["kind"]), str(site.get("empire", "")), int(site["seed"]), true)
	var loop := ring_loop(str(site["kind"]), str(site.get("empire", "")))
	if loop.is_empty():
		return []
	var L := TownStreets.lines(str(site["kind"]), str(site.get("empire", "")))
	var leg := TownCanal.OUT_END - float((L["x"] as Array).filter(func(l): return float(l[0]) > 0.1)[0][0]) - 1.0   # (the outlet's way in: not the ring's)
	var out: Array = []
	for cn: Dictionary in cs:
		var b: Array = cn.get("berth", [])
		if b.is_empty():
			continue
		var c := float(cn["c"])
		var mid := TownCanal.at(cn, float(b[0]), c)
		var s := _on_loop(loop, Vector2(mid.x, mid.z), leg)
		var off := float(cn["hw"]) - TownCanal.STEP_W - 0.1 - BEAM * 0.5   # (alongside the steps)
		out.append({"u": s, "at": TownCanal.at(cn, float(b[0]), c + float(b[1]) * off), "side": float(b[1])})
	out.sort_custom(func(x, y): return float(x["u"]) < float(y["u"]))
	return out


## The boats' way round a city's canals (town-local x z, every ~2 m): in from the outlet's end, east along its
## street to the ring's corner, round the ring (east, south, west, north - its corners rounded) and back out west.
static func ring_loop(kind: String, emp: String) -> PackedVector2Array:
	var oz := TownCanal.out_z(kind, emp)
	if is_nan(oz):
		return PackedVector2Array()
	var L := TownStreets.lines(kind, emp)
	var rx := float((L["x"] as Array).filter(func(l): return float(l[0]) > 0.1)[0][0]) + LANE   # (the outer side of the water)
	var rz := oz + LANE
	var corners: Array = [Vector2(-TownCanal.OUT_END, rz), Vector2(-rx, rz), Vector2(rx, rz), Vector2(rx, -rz), Vector2(-rx, -rz),
		Vector2(-rx, rz), Vector2(-TownCanal.OUT_END, rz)]
	var out := PackedVector2Array()
	var rr := 2.6   # (m: its turns' radius - under the corners' vaults)
	for i in corners.size() - 1:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[i + 1]
		var d := (b - a).normalized()
		var L0 := a.distance_to(b)
		var s0 := rr if i > 0 else 0.0
		var s1 := L0 - (rr if i < corners.size() - 2 else 0.0)
		var n := maxi(1, int((s1 - s0) / 2.0))
		for k in n + 1:
			out.append(a + d * lerpf(s0, s1, float(k) / n))
		if i < corners.size() - 2:   # (round the corner: a quarter arc to the next leg - or straight on)
			var d2: Vector2 = (corners[i + 2] - b).normalized()
			if absf(d.dot(d2)) < 0.5:
				for k in range(1, 4):
					var t := float(k) / 4.0
					var p0 := b - d * rr
					var p2: Vector2 = b + d2 * rr
					out.append(p0.lerp(b, t).lerp(b.lerp(p2, t), t))
	return out


## Where `p` (town-local x z) lies along the ring of `loop` (m from its start) - `leg` m in from each end (the outlet's
## ways in and out along the same street) not looked at.
static func _on_loop(loop: PackedVector2Array, p: Vector2, leg: float) -> float:
	var best := 0.0
	var bd := INF
	var s := 0.0
	var total := _loop_len(loop)
	for i in loop.size() - 1:
		var a := loop[i]
		var b := loop[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		var dd := p.distance_to(a + ab * t)
		var at := s + ab.length() * t
		if dd < bd and at > leg and at < total - leg:
			bd = dd
			best = at
		s += ab.length()
	return best


## A loop's points from `s0` to `s1` (m along it).
static func _loop_span(loop: PackedVector2Array, s0: float, s1: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var s := 0.0
	for i in loop.size() - 1:
		var a := loop[i]
		var b := loop[i + 1]
		var l := a.distance_to(b)
		if s + l >= s0 and s <= s1:
			if out.is_empty():
				out.append(a.lerp(b, clampf((s0 - s) / maxf(l, 1e-4), 0.0, 1.0)))
			if s + l <= s1:
				out.append(b)
			else:
				out.append(a.lerp(b, clampf((s1 - s) / maxf(l, 1e-4), 0.0, 1.0)))
				break
		s += l
	return out


static func _loop_len(loop: PackedVector2Array) -> float:
	var s := 0.0
	for i in loop.size() - 1:
		s += loop[i].distance_to(loop[i + 1])
	return s


## A city's part of a trip (planet-local points on its water, [speed] each): out from berth `bt` round the rest of
## its ring to the outlet's end (`out`), or in from it round to its berth.
static func _town_leg(shape, site: Dictionary, bt: Dictionary, out: bool) -> Array:
	var loop := ring_loop(str(site["kind"]), str(site.get("empire", "")))
	var xf := CosmosTown.frame(site, shape.radius)
	var u := float(bt["u"])
	var at: Vector3 = bt["at"]
	var pts := PackedVector3Array()
	var sp := PackedFloat32Array()
	var put := func(q: Vector2) -> void:
		pts.append(xf * Vector3(q.x, TownPlaces.WATER_Y, q.y))
		sp.append(CANAL)
	var tg := _loop_span(loop, u, u + 2.0)   # (the canal's way at its berth: moored along it)
	var dir := (tg[tg.size() - 1] - tg[0]).normalized() if tg.size() > 1 else Vector2.RIGHT
	var a2 := Vector2(at.x, at.z)
	if out:
		put.call(a2)
		put.call(a2 + dir * 2.5)
		for q in _loop_span(loop, u + RAMP, _loop_len(loop)):
			put.call(q)
	else:
		for q in _loop_span(loop, 0.0, u - RAMP):
			put.call(q)
		put.call(a2 - dir * 2.5)
		put.call(a2)
	return [pts, sp]


## A harbour's part of a trip: from the river's mouth (`m`, its point) along the shore to the harbour's quay
## (slot `slot`: between its piers) - or back; [] where no way over the water was found (_sea_way).
static func _port_leg(shape, p: Dictionary, slot: int, mouth: Vector3, out: bool) -> Array:
	var R: float = shape.radius
	var big := str(p.get("kind", "jetty")) == "harbour"
	var xs: Array = [-8.0, 8.0] if big else [-12.0, 12.0]
	var bx: float = xs[slot % 2] + (2.0 if slot >= 2 else 0.0) * signf(xs[slot % 2])
	var quay := SeaPorts.to_world(p, R, Vector3(bx, -SeaPorts.QUAY_H, SeaPorts.FRONT_Z + 2.4)).normalized()
	var off := SeaPorts.to_world(p, R, Vector3(0.0, -SeaPorts.QUAY_H, SeaPorts.FRONT_Z + 40.0)).normalized()   # (its mouth's way: SeaPorts.mouth_sites')
	var way := _sea_way(shape, mouth, off)
	if way.is_empty():
		return []
	var pts := PackedVector3Array()
	for q in way:
		pts.append(q * R)
	pts.append(SeaPorts.to_world(p, R, Vector3(bx, -SeaPorts.QUAY_H, SeaPorts.FRONT_Z + 24.0)).normalized() * R)
	pts.append(quay * R)
	var sp := PackedFloat32Array()
	sp.resize(pts.size())
	sp.fill(SEA)
	if out:
		pts.reverse()
	return [pts, sp]


## A way over the sea from `a` to `b` (unit directions, a few km apart at most): a grid of SEA_CELL m cells on the
## plane touching the planet between them, each water where the sea is SEA_DEPTH m deep (the ends' cells let be
## shallow - a river's mouth, a quay), searched (8 ways round, the shore dear) and pulled straight where the water
## lets it - unit directions, [] if none. `wt`: the rivers (PlanetWater; else the shape's) - their water is a way too.
const SEA_CELL := 10.0
const SEA_DEPTH := 0.45          # m (the barge draws 0.5 - its keel in the silt at worst)
const SEA_ENDS := 260.0           # m round the ends: any water (a mouth's shallows)
const SEA_MARGIN := 240.0

static func _sea_way(shape, a: Vector3, b: Vector3, wt = null) -> Array:
	var R: float = shape.radius
	var c := (a + b).normalized()
	var ex := (b - a - c * (b - a).dot(c))
	if ex.length_squared() < 1e-12:
		ex = c.cross(Vector3.UP if absf(c.y) < 0.9 else Vector3.RIGHT)
	ex = ex.normalized()
	var ez := c.cross(ex).normalized()
	var to2 := func(d: Vector3) -> Vector2:
		var q := d * (R / maxf(d.dot(c), 1e-3)) - c * R
		return Vector2(q.dot(ex), q.dot(ez))
	var to3 := func(v: Vector2) -> Vector3:
		return (c * R + ex * v.x + ez * v.y).normalized()
	var pa: Vector2 = to2.call(a)
	var pb: Vector2 = to2.call(b)
	if wt == null:
		wt = shape.water
	if PlanetWater._reads and shape._nat != null and (wt == null or wt._nat != null):   # (native/src/ways.cpp's sea_way: the grid, the search, the pulling straight)
		return _laid(PlanetShape.NATIVE.make(&"AtrWays").sea_way([shape._nat.handle(), wt._nat.handle() if wt != null else 0, c, ex, ez, R, pa, pb,
			SEA_CELL, SEA_DEPTH, SEA_ENDS, SEA_MARGIN]), to3, b)
	var lo := Vector2(minf(pa.x, pb.x), minf(pa.y, pb.y)) - Vector2.ONE * SEA_MARGIN
	var hi := Vector2(maxf(pa.x, pb.x), maxf(pa.y, pb.y)) + Vector2.ONE * SEA_MARGIN
	var cs := maxf(SEA_CELL, maxf(hi.x - lo.x, hi.y - lo.y) / 280.0)   # (m: a long way's cells coarser)
	var nx := int((hi.x - lo.x) / cs) + 1
	var nz := int((hi.y - lo.y) / cs) + 1
	if nx * nz > 120000:
		return []
	var cell := func(v: Vector2) -> int:
		return clampi(int((v.x - lo.x) / cs), 0, nx - 1) + clampi(int((v.y - lo.y) / cs), 0, nz - 1) * nx
	var mid := func(i: int) -> Vector2:
		return lo + Vector2((i % nx) + 0.5, (i / nx) + 0.5) * cs
	var depth := PackedFloat32Array()
	depth.resize(nx * nz)
	if wt == null:
		wt = shape.water
	for i in nx * nz:
		var q: Vector3 = to3.call(mid.call(i))
		depth[i] = -shape.raw_height(q)
		if depth[i] < SEA_DEPTH + 0.1 and wt != null and wt.level(q, 2.0) > -1e8:
			depth[i] = SEA_DEPTH + 0.1   # (a river's water: its carved bed)
	var s: int = cell.call(pa)
	var g: int = cell.call(pb)
	var wet := func(i: int) -> bool:
		return depth[i] > SEA_DEPTH or i == s or i == g
	var near_s := (mid.call(s) as Vector2).distance_to(pa)
	var dist := PackedFloat32Array()
	dist.resize(nx * nz)
	dist.fill(INF)
	var prev := PackedInt32Array()
	prev.resize(nx * nz)
	prev.fill(-1)
	var hf := PackedFloat32Array()
	var hk := PackedInt32Array()
	dist[s] = 0.0
	PW._push(hf, hk, 0.0, s)
	var found := false
	while hk.size() > 0:
		var ci := hk[0]
		var dc := hf[0]
		PW._pop(hf, hk)
		if dc > dist[ci]:
			continue
		if ci == g:
			found = true
			break
		var cx := ci % nx
		var cz := ci / nx
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var x := cx + dx
				var z := cz + dz
				if x < 0 or z < 0 or x >= nx or z >= nz:
					continue
				var ni := x + z * nx
				# (near the ends - a mouth's shallows - any wet cell; elsewhere deep enough, the shallows dear)
				var ok: bool = wet.call(ni) or (depth[ni] > 0.02 and ((mid.call(ni) as Vector2).distance_to(pa) < SEA_ENDS + near_s or (mid.call(ni) as Vector2).distance_to(pb) < SEA_ENDS))
				if not ok:
					continue
				var step := cs * (1.4142 if dx != 0 and dz != 0 else 1.0) * (1.0 + 2.0 / maxf(depth[ni], 0.5))
				var nd := dc + step
				if nd < dist[ni]:
					dist[ni] = nd
					prev[ni] = ci
					PW._push(hf, hk, nd, ni)
	if not found:
		return []
	var cells: Array = []
	var k := g
	while k >= 0:
		cells.append(k)
		k = prev[k]
	cells.reverse()
	# (pulled straight: from each kept point on to the furthest the water reaches in a line)
	var pts2: Array = [pa]
	var at := 0
	while at < cells.size() - 1:
		var nxt := at + 1
		for j in range(cells.size() - 1, at + 1, -1):
			var p0: Vector2 = mid.call(cells[at])
			var p1: Vector2 = mid.call(cells[j])
			var clear := true
			var n := int(p0.distance_to(p1) / (cs * 0.5)) + 1
			for q in range(1, n):
				var ii: int = cell.call(p0.lerp(p1, float(q) / n))
				if not wet.call(ii) and not (depth[ii] > 0.02 and (p0.lerp(p1, float(q) / n).distance_to(pa) < SEA_ENDS + near_s or p0.lerp(p1, float(q) / n).distance_to(pb) < SEA_ENDS)):
					clear = false
					break
			if clear:
				nxt = j
				break
		at = nxt
		if at < cells.size() - 1:
			pts2.append(mid.call(cells[at]))
	pts2.append(pb)
	return _laid(pts2, to3, b)


## A way's corners on its plane as unit directions, one every ~16 m ([]: none) - `to3` back onto the sphere, `b` its end.
static func _laid(pts2: Variant, to3: Callable, b: Vector3) -> Array:
	var out: Array = []
	if pts2.is_empty():
		return out
	for i in pts2.size() - 1:
		var p0: Vector2 = pts2[i]
		var p1: Vector2 = pts2[i + 1]
		var n := maxi(1, int(p0.distance_to(p1) / 16.0))
		for q in n:
			out.append(to3.call(p0.lerp(p1, float(q) / n)))
	out.append(b)
	return out


## One way of a boat's round: from end `a` along `legs` (the rivers' points - {river: point indices} - and the
## shore's - {sea: unit directions}; `rev`: all run backwards) to end `b` - {pts (planet-local, on the water),
## t (s at each), len (m)} or {}.
static func _track(shape, towns: Array, ports: Array, a: Array, legs: Array, b: Array, rev: bool) -> Dictionary:
	var w = shape.water
	var R: float = shape.radius
	var L2: Array = []
	for lg: Dictionary in legs:
		var l: Array = Array(lg["river"]) if lg.has("river") else (lg["sea"] as Array).duplicate()   # (a copy: the legs are shared)
		if rev:
			l.reverse()
		L2.append({"river": l} if lg.has("river") else {"sea": l})
	if rev:
		L2.reverse()
	if L2.is_empty() or not L2[0].has("river") or not L2[L2.size() - 1].has("river"):
		return {}
	var first: Array = L2[0]["river"]
	var last: Array = L2[L2.size() - 1]["river"]
	if first.is_empty() or last.is_empty():
		return {}
	var pts := PackedVector3Array()
	var sp := PackedFloat32Array()
	# (its start: the city's berth round its ring and out, or the harbour's quay back to the mouth)
	var head: Array = _town_leg(shape, towns[int(a[1])], a[2], true) if a[0] == "town" else _port_leg(shape, ports[int(a[1])], int(a[2]), w.pts[first[0]].normalized(), true)
	if head.is_empty():
		return {}
	pts.append_array(head[0])
	sp.append_array(head[1])
	for lg: Dictionary in L2:
		if lg.has("sea"):   # (along the shore, at the sea's level)
			for q: Vector3 in lg["sea"]:
				pts.append(q * R)
				sp.append(SEA)
			continue
		# (the rivers: with the current - faster - or against it, slower)
		var ids: Array = lg["river"]
		for q in ids.size():
			var i: int = ids[q]
			var nx: int = ids[mini(q + 1, ids.size() - 1)]
			var down: bool = w.rid[nx] == w.rid[i] and nx > i or (w.rid[nx] != w.rid[i] and w.lvl[nx] <= w.lvl[i])
			var v: float = w.spd[i]
			pts.append(w.pts[i].normalized() * (R + w.lvl[i]))
			sp.append(clampf(ROW + v * 0.7, 1.2, 5.0) if down else clampf(ROW - v * 0.45, 0.7, 2.4))
	var tail: Array = _town_leg(shape, towns[int(b[1])], b[2], false) if b[0] == "town" else _port_leg(shape, ports[int(b[1])], int(b[2]), w.pts[last[last.size() - 1]].normalized(), false)
	if tail.is_empty():
		return {}
	pts.append_array(tail[0])
	sp.append_array(tail[1])
	var t := PackedFloat32Array([0.0])
	var L := 0.0
	for i in range(1, pts.size()):
		var d := pts[i].distance_to(pts[i - 1])
		L += d
		t.append(t[i - 1] + d / maxf((sp[i] + sp[i - 1]) * 0.5, 0.3))
	return {"pts": pts, "t": t, "len": L}


## Where boat `ln` is at time `t` (the galaxy's clock): {pos (planet-local, on the water), fwd (unit), speed (m/s),
## moored, at ("a" / "b" moored there, "" under way)}.
static func state(ln: Dictionary, t: float) -> Dictionary:
	if ln.has("vel"):
		return state2(ln, t)
	var cyc := float(ln["cycle"])
	var e := fposmod(t + float(ln["phase"]), cyc)
	var stay := float(ln["stay"])
	for leg in 2:
		var tr: PackedVector3Array = ln["tracks"][leg]
		if e < stay:
			var f := (tr[1] - tr[0]) if tr.size() > 1 else Vector3.FORWARD
			return {"pos": tr[0], "fwd": f.normalized(), "speed": 0.0, "moored": true, "at": "a" if leg == 0 else "b"}
		e -= stay
		var trip := float(ln["trip"][leg])
		if e < trip:
			return _along(tr, ln["times"][leg], e)
		e -= trip
	var tr0: PackedVector3Array = ln["tracks"][0]
	return {"pos": tr0[0], "fwd": (tr0[1] - tr0[0]).normalized(), "speed": 0.0, "moored": true, "at": "a"}


static func _along(tr: PackedVector3Array, times: PackedFloat32Array, e: float) -> Dictionary:
	var lo := 0
	var hi := times.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if times[mid] <= e:
			lo = mid
		else:
			hi = mid
	var dt := maxf(times[hi] - times[lo], 1e-4)
	var k := clampf((e - times[lo]) / dt, 0.0, 1.0)
	var seg := tr[hi] - tr[lo]
	return {"pos": tr[lo].lerp(tr[hi], k), "fwd": seg.normalized() if seg.length_squared() > 1e-6 else Vector3.FORWARD,
		"speed": seg.length() / dt, "moored": false, "at": ""}


# --- The hover barges' ways (FMT 2): laid out evenly, smoothed, a lane each way, a speed for every point ----------

## The deck's height over the water at a city's berth: level with the step of its flight beside the barge's middle
## (TownCanal.BERTH_STEP - or the one nearest the deck's own height, within its reach) - read from the canals' numbers
## now (they may change live).
static func dock_town() -> float:
	var q := float(TownCanal.QUAY)
	var bed := float(TownPlaces.BED_Y)
	var wy := float(TownPlaces.WATER_Y)
	var n := int(TownCanal.FLIGHT)
	var best := LOOK.DECK_Y
	var bd := INF
	for k in n:
		var h := q - (k + 1) * (q - bed) / (n + 1) - wy
		if h < LOOK.DECK_MIN or h > LOOK.DECK_MAX:
			continue
		var d := absf(k - int(TownCanal.BERTH_STEP)) * 10.0 + absf(h - LOOK.DECK_Y)   # (its berth's step first)
		if d < bd:
			bd = d
			best = h
	return best


## The deck's height over the water at the stop of end `e` (["town", i, berth] / ["port", i, slot]).
static func dock_h(e: Array) -> float:
	return dock_town() if str(e[0]) == "town" else clampf(float(SeaPorts.QUAY_H), LOOK.DECK_MIN, LOOK.DECK_MAX)


## A city's part of a trip for a hover barge: as _town_leg (its berth, round its ring, the outlet) - the outlet's way out
## kept to its own side of the water (inbound the outer, outbound the other: they pass). [pts, speed, half width (-1:
## no lane of its own), town].
static func _town_leg2(shape, site: Dictionary, ti: int, bt: Dictionary, out: bool) -> Array:
	var r: Array = _town_leg(shape, site, bt, out)
	var pts: PackedVector3Array = r[0]
	var xf := CosmosTown.frame(site, shape.radius)
	var inv := xf.affine_inverse()
	var oz := TownCanal.out_z(str(site["kind"]), str(site.get("empire", "")))
	var L := TownStreets.lines(str(site["kind"]), str(site.get("empire", "")))
	var rx := float((L["x"] as Array).filter(func(l): return float(l[0]) > 0.1)[0][0])
	var sp := PackedFloat32Array()
	var hw := PackedFloat32Array()
	var tw := PackedInt32Array()
	for i in pts.size():
		var l := inv * pts[i]
		if out and not is_nan(oz) and l.x < -rx - 0.5 and absf(l.z - oz) < TownCanal.CITY_HW + 1.0:   # (out along the outlet - past the ring: over to its other side)
			var k := clampf((-rx - 3.0 - l.x) / 20.0, 0.0, 1.0)
			k = k * k * (3.0 - 2.0 * k)
			l.z = lerpf(oz + LANE, oz - LANE, k)
			pts[i] = xf * l
		sp.append(CANAL_V)
		hw.append(-1.0)
		tw.append(ti)
	return [pts, sp, hw, tw]


## A harbour's part of a trip for a hover barge: from the river's mouth along the shore, in by its own lane between
## the piers and the ships' berths (stop_of: clear of them), round alongside the quay's front - its side to it, level -
## and out again by its other lane past the pier heads. [pts, speed, half width (-1: kept to the line), town] - [] where
## no way.
static func _port_leg2(shape, p: Dictionary, slot: int, mouth: Vector3, out: bool) -> Array:
	var R: float = shape.radius
	var st := stop_of(p, slot)
	var x0: float = st["x"]
	var g: float = st["g"]
	var zq: float = st["z"]
	var head := float(SeaPorts.plan(p)["head"])
	var y := -SeaPorts.QUAY_H
	var xl := x0 + g * 5.0 if out else x0 - g * 6.5   # (its lane: in on one side of its stop, out on the other)
	var off := SeaPorts.to_world(p, R, Vector3(xl, y, head + 30.0)).normalized()
	var way := _sea_way(shape, mouth, off)
	if way.is_empty():
		return []
	var near: Array = []   # (design space, in its order of sailing)
	if out:
		near = [Vector3(x0, y, zq), Vector3(x0 + g * 1.5, y, zq), Vector3(x0 + g * 3.8, y, zq + 0.8), Vector3(x0 + g * 5.0, y, zq + 3.5), Vector3(xl, y, zq + 7.0), Vector3(xl, y, head + 12.0)]
	else:
		near = [Vector3(xl, y, head + 12.0), Vector3(xl, y, zq + 7.0), Vector3(xl + g * 0.6, y, zq + 3.0), Vector3(x0 - g * 3.6, y, zq + 0.6), Vector3(x0 - g * 2.0, y, zq), Vector3(x0, y, zq)]
	var pts := PackedVector3Array()
	var hw := PackedFloat32Array()
	var sp := PackedFloat32Array()
	if out:
		for q: Vector3 in near:
			pts.append(SeaPorts.to_world(p, R, q).normalized() * R)
			hw.append(-1.0)
			sp.append(CANAL_V)
		var wr := way.duplicate()
		wr.reverse()
		for q: Vector3 in wr:
			pts.append(q * R)
			hw.append(40.0)
			sp.append(SEA_V)
	else:
		for q: Vector3 in way:
			pts.append(q * R)
			hw.append(40.0)
			sp.append(SEA_V)
		for q: Vector3 in near:
			pts.append(SeaPorts.to_world(p, R, q).normalized() * R)
			hw.append(-1.0)
			sp.append(CANAL_V)
	var tw := PackedInt32Array()
	tw.resize(pts.size())
	tw.fill(-1)
	return [pts, sp, hw, tw]


## A harbour's stop for the hover barges (design space): {x (its middle along the quay), z (its middle out from the
## quay's front: its side against it), g (the way it heads there: +1 / -1)} - where its lanes in (x - g 6.5) and out
## (x + g 5) and its turn alongside keep clear of the piers and of the ships lying at their berths (SeaTraffic's widest
## beam), within the quay's front. A harbour's: between its piers' inner berths; a jetty's: past its pier's ships,
## heading away from it.
static func stop_of(p: Dictionary, slot := 0) -> Dictionary:
	var P := SeaPorts.plan(p)
	var big := str(P["kind"]) == "harbour"
	var zq := SeaPorts.FRONT_Z + LOOK.BEAM * 0.5 + 0.12
	if big:
		return {"x": 0.0, "z": zq, "g": 1.0 if slot % 2 == 0 else -1.0}
	var sx := 1.0 if slot % 2 == 0 else -1.0
	var hw := float(P["hw"])
	var x0 := minf(20.0, hw - 7.0)
	return {"x": sx * x0, "z": zq, "g": sx}


## (Tests) The hover barges' stop at `p` as boxes of design space (x, z): what its hull sweeps there - [Rect2...].
static func stop_rects(p: Dictionary, slot := 0) -> Array:
	var st := stop_of(p, slot)
	var x0: float = st["x"]
	var g: float = st["g"]
	var head := float(SeaPorts.plan(p)["head"])
	var hb := LOOK.BEAM * 0.5 + 0.1
	var lo := minf(x0 - g * 6.5, x0 + g * 5.0) - hb
	var hi := maxf(x0 - g * 6.5, x0 + g * 5.0) + hb
	return [Rect2(x0 - LOOK.LEN * 0.5, SeaPorts.FRONT_Z, LOOK.LEN, LOOK.BEAM + 0.3), Rect2(lo, SeaPorts.FRONT_Z + 1.0, hi - lo, head + 12.0 - SeaPorts.FRONT_Z)]


## One way of a hover barge's round (as _track): {pts, t, len, tan, vel, bank, town} - every STEP m, smoothed.
static func _track2(shape, towns: Array, ports: Array, a: Array, legs: Array, b: Array, rev: bool) -> Dictionary:
	var w = shape.water
	var R: float = shape.radius
	var L2: Array = []
	for lg: Dictionary in legs:
		var l: Array = Array(lg["river"]) if lg.has("river") else (lg["sea"] as Array).duplicate()
		if rev:
			l.reverse()
		L2.append({"river": l} if lg.has("river") else {"sea": l})
	if rev:
		L2.reverse()
	if L2.is_empty() or not L2[0].has("river") or not L2[L2.size() - 1].has("river"):
		return {}
	var first: Array = L2[0]["river"]
	var last: Array = L2[L2.size() - 1]["river"]
	if first.is_empty() or last.is_empty():
		return {}
	var P := PackedVector3Array()
	var S := PackedFloat32Array()
	var H := PackedFloat32Array()
	var T := PackedInt32Array()
	var put := func(r: Array) -> void:
		P.append_array(r[0])
		S.append_array(r[1])
		H.append_array(r[2])
		T.append_array(r[3])
	var head: Array = _town_leg2(shape, towns[int(a[1])], int(a[1]), a[2], true) if a[0] == "town" else _port_leg2(shape, ports[int(a[1])], int(a[2]), w.pts[first[0]].normalized(), true)
	if head.is_empty():
		return {}
	put.call(head)
	for lg: Dictionary in L2:
		if lg.has("sea"):
			for q: Vector3 in lg["sea"]:
				P.append(q * R)
				S.append(SEA_V)
				H.append(40.0)
				T.append(-1)
			continue
		var ids: Array = lg["river"]
		for q in ids.size():
			var i: int = ids[q]
			var nx: int = ids[mini(q + 1, ids.size() - 1)]
			var down: bool = w.rid[nx] == w.rid[i] and nx > i or (w.rid[nx] != w.rid[i] and w.lvl[nx] <= w.lvl[i])
			var cur := minf(float(w.spd[i]) * CURRENT_K, CURRENT_MAX)
			P.append(w.pts[i].normalized() * (R + w.lvl[i]))
			S.append(RIVER_V + (cur if down else -cur))
			H.append(float(w.hw[i]))
			T.append(-1)
	var tail: Array = _town_leg2(shape, towns[int(b[1])], int(b[1]), b[2], false) if b[0] == "town" else _port_leg2(shape, ports[int(b[1])], int(b[2]), w.pts[last[last.size() - 1]].normalized(), false)
	if tail.is_empty():
		return {}
	put.call(tail)
	return _finish(P, S, H, T, shape)


## A way's raw points (planet-local, on the water), their speeds, half widths of their water (-1: keep to the point -
## a canal's lane, a berth) and towns: laid out every STEP m, smoothed (its ends kept: the berths, the quays), each
## point moved over to its lane (right of the middle, as far as its water's half width lets it), then its speeds - none
## faster than its bends allow (A_LAT), into and out of its stops (BRAKE, ACCEL) - and its times.
static func _finish(P: PackedVector3Array, S: PackedFloat32Array, H: PackedFloat32Array, T: PackedInt32Array, shape = null) -> Dictionary:
	# (no doubling back: a point its way turns sharper than HAIRPIN at - a sea way's last cell past where it joins a
	# harbour's lane, a river's point behind a mouth - left out; its ends kept)
	var cut := true
	while cut and P.size() > 3:
		cut = false
		for i in range(1, P.size() - 1):
			var d0 := P[i] - P[i - 1]
			var d1 := P[i + 1] - P[i]
			if d0.length_squared() < 1e-6 or d1.length_squared() < 1e-6 or d0.angle_to(d1) > HAIRPIN:
				P.remove_at(i)
				S.remove_at(i)
				H.remove_at(i)
				T.remove_at(i)
				cut = true
				break
	var n0 := P.size()
	if n0 < 2:
		return {}
	# (laid out evenly: STEP m apart along it)
	var pts := PackedVector3Array([P[0]])
	var sp := PackedFloat32Array([S[0]])
	var hw := PackedFloat32Array([H[0]])
	var tw := PackedInt32Array([T[0]])
	var carry := 0.0
	for i in range(1, n0):
		var a := P[i - 1]
		var b := P[i]
		var d := a.distance_to(b)
		var s := STEP - carry
		while s < d:
			var k := s / d
			pts.append(a.lerp(b, k))
			sp.append(minf(S[i - 1], S[i]))
			hw.append(minf(H[i - 1], H[i]) if H[i - 1] >= 0.0 and H[i] >= 0.0 else -1.0)
			tw.append(T[i - 1] if T[i - 1] >= 0 and T[i] >= 0 else -1)
			s += STEP
		carry = d - (s - STEP)
	if pts[pts.size() - 1].distance_to(P[n0 - 1]) > 0.3:
		pts.append(P[n0 - 1])
		sp.append(S[n0 - 1])
		hw.append(H[n0 - 1])
		tw.append(T[n0 - 1])
	else:
		pts[pts.size() - 1] = P[n0 - 1]
	var n := pts.size()
	var raw := pts.duplicate()
	var rad := PackedFloat32Array()
	for i in n:
		rad.append(pts[i].length())
	# (its lane: off the middle to its right - smoothed along, so it eases over)
	var off := PackedFloat32Array()
	off.resize(n)
	for i in n:
		off[i] = 0.0 if hw[i] < 0.0 else clampf(hw[i] - LOOK.BEAM * 0.5 - LANE_GAP, clampf(hw[i] - 0.6, 0.0, LANE_MIN), LANE_SEA if hw[i] >= 20.0 else LOOK.BEAM * 0.5 + 0.45)
	for i in range(1, n):   # (eased over: 1 m across in 12 along at the most)
		off[i] = minf(off[i], off[i - 1] + STEP / 12.0)
	for i in range(n - 2, -1, -1):
		off[i] = minf(off[i], off[i + 1] + STEP / 12.0)
	for _p in 8:
		var o2 := off.duplicate()
		for i in range(1, n - 1):
			o2[i] = (off[i - 1] + off[i] * 2.0 + off[i + 1]) * 0.25 if hw[i] >= 0.0 else 0.0
		off = o2
	var keep := 2   # (its ends: the berth's line, the quay's)
	for pass_ in 6:
		var q := pts.duplicate()
		for i in range(keep, n - keep):
			q[i] = pts[i] * 0.5 + (pts[i - 1] + pts[i + 1]) * 0.25
		pts = q
	for i in n:
		pts[i] = pts[i].normalized() * rad[i]
	var tan := _tangents(pts)
	for i in n:
		if off[i] > 0.0:
			var up := pts[i].normalized()
			pts[i] += tan[i].cross(up).normalized() * off[i]
	for pass_ in 2:
		var q := pts.duplicate()
		for i in range(keep, n - keep):
			q[i] = pts[i] * 0.5 + (pts[i - 1] + pts[i + 1]) * 0.25
		pts = q
	for i in n:
		pts[i] = pts[i].normalized() * rad[i]
	# (smoothed round a headland, a river's inner bank onto the land: drawn back toward its water's line there)
	if shape != null:
		for _it in 5:
			var moved := false
			for i in n:
				if hw[i] < 0.0 or tw[i] >= 0:
					continue
				var d := pts[i].normalized()
				if shape.height(d) > rad[i] - shape.radius - 0.1:
					pts[i] = pts[i].lerp(raw[i], 0.5).normalized() * rad[i]
					moved = true
			if not moved:
				break
		for i in n:   # (still over a shoal, a sea way's corner of land: it hovers over it - never through it)
			if tw[i] >= 0:
				continue
			var d := pts[i].normalized()
			var g: float = shape.height(d)
			if g > pts[i].length() - shape.radius - 0.05:
				pts[i] = d * (shape.radius + g + 0.05)
	tan = _tangents(pts)
	# (its bends: how sharp, over a boat's length; signed - left positive)
	var kap := PackedFloat32Array()
	kap.resize(n)
	for i in range(1, n - 1):
		var up := pts[i].normalized()
		var a := tan[i - 1]
		var b := tan[i + 1]
		var ang := atan2(up.dot(a.cross(b)), a.dot(b))
		kap[i] = ang / maxf(pts[i - 1].distance_to(pts[i + 1]), 0.1)
	var kav := PackedFloat32Array()
	kav.resize(n)
	for i in n:
		var m := 0.0
		for j in range(maxi(i - 2, 0), mini(i + 3, n)):
			m = maxf(m, absf(kap[j]))
		kav[i] = m
	var vel := PackedFloat32Array()
	vel.resize(n)
	for i in n:
		vel[i] = maxf(minf(sp[i], sqrt(A_LAT / maxf(kav[i], 1e-5))), MIN_V)
	vel[0] = 0.0
	vel[n - 1] = 0.0
	for i in range(1, n):
		vel[i] = minf(vel[i], sqrt(vel[i - 1] * vel[i - 1] + 2.0 * ACCEL * pts[i].distance_to(pts[i - 1])))
	for i in range(n - 2, -1, -1):
		vel[i] = minf(vel[i], sqrt(vel[i + 1] * vel[i + 1] + 2.0 * BRAKE * pts[i].distance_to(pts[i + 1])))
	var t := PackedFloat32Array([0.0])
	var L := 0.0
	var bank := PackedFloat32Array()
	bank.resize(n)
	for i in n:
		bank[i] = clampf(vel[i] * vel[i] * kap[i] / 9.8 * 0.7, -0.12, 0.12)
	for i in range(1, n):
		var d := pts[i].distance_to(pts[i - 1])
		L += d
		t.append(t[i - 1] + 2.0 * d / maxf(vel[i] + vel[i - 1], 0.4))
	return {"pts": pts, "t": t, "len": L, "tan": tan, "vel": vel, "bank": bank, "town": tw}


## Each point's way ahead (unit, along the water): its neighbours' difference.
static func _tangents(pts: PackedVector3Array) -> PackedVector3Array:
	var n := pts.size()
	var out := PackedVector3Array()
	out.resize(n)
	for i in n:
		var d := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		var up := pts[i].normalized()
		d -= up * d.dot(up)
		out[i] = d.normalized() if d.length_squared() > 1e-8 else (out[i - 1] if i > 0 else Vector3.FORWARD)
	return out


## Where a hover barge `ln` (FMT 2) is at `t`: {pos (planet-local, on the water's line), fwd, speed, bank (rad, into its
## turn), moored, at ("a"/"b" at that stop, "" under way), to (the end it's bound for), eta (s to it), left (s till it
## leaves, at a stop), dk (0 cruising .. 1 its deck level with the landing), end (the end whose landing that is), town
## (its point's town: -1 none), leg, k (where along: its point's index)}.
static func state2(ln: Dictionary, t: float) -> Dictionary:
	var cyc := float(ln["cycle"])
	var e := fposmod(t + float(ln["phase"]), cyc)
	var stay := float(ln["stay"])
	for leg in 2:
		var tr: PackedVector3Array = ln["tracks"][leg]
		var me := "a" if leg == 0 else "b"
		var other := "b" if leg == 0 else "a"
		if e < stay:
			return {"pos": tr[0], "fwd": (ln["tan"][leg] as PackedVector3Array)[0], "speed": 0.0, "bank": 0.0, "moored": true, "at": me, "to": other,
				"eta": 0.0, "left": stay - e, "dk": 1.0, "end": me, "town": int((ln["town"][leg] as PackedInt32Array)[0]), "leg": leg, "k": 0}
		e -= stay
		var trip := float(ln["trip"][leg])
		if e < trip:
			var s := _along2(ln, leg, e)
			var k0 := clampf(1.0 - e / DOCK_T, 0.0, 1.0)
			var k1 := clampf(1.0 - (trip - e) / DOCK_T, 0.0, 1.0)
			s["dk"] = maxf(k0 * k0 * (3.0 - 2.0 * k0), k1 * k1 * (3.0 - 2.0 * k1))
			s["end"] = me if e < trip * 0.5 else other
			s["to"] = other
			s["eta"] = trip - e
			s["left"] = 0.0
			s["leg"] = leg
			return s
		e -= trip
	return state2(ln, t + 0.001)


static func _along2(ln: Dictionary, leg: int, e: float) -> Dictionary:
	var tr: PackedVector3Array = ln["tracks"][leg]
	var times: PackedFloat32Array = ln["times"][leg]
	var lo := 0
	var hi := times.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if times[mid] <= e:
			lo = mid
		else:
			hi = mid
	var dt := maxf(times[hi] - times[lo], 1e-4)
	var k := clampf((e - times[lo]) / dt, 0.0, 1.0)
	var tan: PackedVector3Array = ln["tan"][leg]
	var vel: PackedFloat32Array = ln["vel"][leg]
	var bank: PackedFloat32Array = ln["bank"][leg]
	var tw: PackedInt32Array = ln["town"][leg]
	return {"pos": tr[lo].lerp(tr[hi], k), "fwd": tan[lo].slerp(tan[hi], k) if tan[lo].dot(tan[hi]) > -0.9 else tan[hi], "speed": lerpf(vel[lo], vel[hi], k),
		"bank": lerpf(bank[lo], bank[hi], k), "moored": false, "at": "", "town": int(tw[lo]) if tw[lo] == tw[hi] else -1, "k": lo}


## Its heading a frame on (river_barge.gd; the tests): from `pf` toward its way's `want` about `up`, swinging at `w`
## rad/s - the swing eased toward TURN_K x the angle off (MAX_TURN at most), changed TURN_ACC x dt at most a frame: no
## snap, no jerk. Returns [heading, swing]. (Turned right round - a stop's new leg - it's set at once: moored, unseen.)
static func steer(pf: Vector3, want: Vector3, up: Vector3, w: float, dt: float) -> Array:
	pf = (pf - up * pf.dot(up)).normalized()
	want = (want - up * want.dot(up)).normalized()
	if pf.length_squared() < 0.5:
		return [want, 0.0]
	var err := atan2(up.dot(pf.cross(want)), clampf(pf.dot(want), -1.0, 1.0))
	if absf(err) > 2.6:
		return [want, 0.0]
	var wd := clampf(err * TURN_K, -MAX_TURN, MAX_TURN)
	# (braking in time: never more swing than can die away over the angle that's left)
	var stop_w := sqrt(2.0 * TURN_ACC * absf(err))
	wd = clampf(wd, -stop_w, stop_w)
	w = move_toward(w, wd, TURN_ACC * dt)
	return [pf.rotated(up, w * dt).normalized(), w]


## The water's top under a hull `hl` x `hw` (half length, half beam) at `pos` (planet-local) heading `fwd`: the highest
## of the water's surface under its middle and its four corners where the water's to be seen (over the ground there) -
## m above the radius; -INF where there's none.
static func water_top(shape, pos: Vector3, fwd: Vector3, hl: float, hw: float) -> float:
	var up := pos.normalized()
	var f := (fwd - up * fwd.dot(up)).normalized()
	var r := f.cross(up).normalized()
	var top: float = shape.water_level(up)
	for c: Vector3 in [f * hl + r * hw, f * hl - r * hw, -f * hl + r * hw, -f * hl - r * hw]:
		var d := (pos + c).normalized()
		var w: float = shape.water_level(d)
		if w > top and w > shape.height(d):
			top = w
	return top
