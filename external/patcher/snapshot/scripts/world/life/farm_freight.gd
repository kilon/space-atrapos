extends RefCounted
## The farms' freight (town_farms.gd's plan lays it out, farm_site.gd runs it near you; no class name - loaded by path):
## the harvest carried in containers (the spaceport's own - container_look.gd) by hover loaders (farm_hover_look.gd
## "loader", farm_vehicle.gd the node, a driver at each one's helm) -
##   the farm run - from each farm warehouse (two a city, out among the fields) to the city warehouse (the "depot", at
##     the city's edge on the spaceport's side): out of the warehouse's yard to the track between its ring and the next
##     in, round the track to the farm lane (a way kept clear of fields - the plan's fields keep off it as off a road),
##     down it to the depot's yard; loaded on the way in, empty back;
##   the port run - from the depot to the spaceport's container warehouse (warehouse.gd - its doors called open as a
##     loader comes, the container it brings set down in its rack: what its own loaders carry out to the ships): round
##     the city's edge, in along the corridor east of the warehouse (CORRIDOR), in through its doorway in its way-in lane,
##     round in its aisle and out in its way-out lane; loaded on the way there, empty back.
## Each run a loop (a centre line `c`, its two ways LANE either side of it - keep right - swung round at each end), its
## stops at the ends (loaded at the first, set down at the last); where a loader is on it a function of the galaxy's
## clock (no saved state): loop(c) once, at(loop, t) for any t. Town-local 2D (x, z: CosmosTown's frame).
##   FF.depot_pick(shape, xf, rt, road, others)   # (the plan's) the depot's place: {a, r, x, z} or {}
##   FF.loop(c)                                    # {pts, cum, arrive, depart, period, n_out, len}
##   FF.at(lp, t)                                  # {p, fwd, phase "drive" / "load" / "unload", loaded, s}

const FWL := preload("res://scripts/world/looks/farm_warehouse_look.gd")
const SPL := preload("res://scripts/world/looks/spaceport_look.gd")
const WHL := preload("res://scripts/world/looks/warehouse_look.gd")
const FAST := 6.0              # m/s along the tracks and the lane
const SLOW := 2.5              # m/s near a stop (and in the warehouse)
const SLOW_R := 16.0           # m from a stop: slow
const DWELL := 14.0            # s at a stop (a container lifted on - or set down)
const LANE := 2.6              # m either side of a run's centre line (the spaceport warehouse's lanes too: warehouse.gd LANE)
const APRON := 7.0             # m out from a bay: where a loader comes in from
const LOOK_AHEAD := 2.6        # m: its heading the way from this far behind to this far ahead
const FARM_EACH := 2           # loaders a farm warehouse's run
const PORT_EACH := 2           # loaders on the port run
const CORRIDOR := Vector2(141.5, -50.0)   # (town-local: east of the spaceport's warehouse, between it and the masts)
const EDGE := 8.0              # m past the city's reach: the port run's way round its edge
const DEPOT_IN := 40.0         # m past the city's reach: the depot's middle
const STEP := 8.0              # m between the points of a curved way


## (The plan's, a worker's) Where the city's depot goes: past its reach (`rt`) on the spaceport's side, a little round
## from where the port run leaves the city's edge (its yard toward it), on dry, fairly level ground off the roads
## (`road`: polar [angle, r]) and the other towns (`others`: [Vector2, r]) - with the way from it to the city's edge dry
## too. {a, r, x, z} (its middle) or {}.
static func depot_pick(shape: PlanetShape, xf: Transform3D, rt: float, road: Array, others: Array) -> Dictionary:
	var e := edge_point(rt)
	var ae := atan2(e.y, e.x)
	var rc := rt + DEPOT_IN
	var fr := FWL.foot("depot")
	var bays: Dictionary = FWL.bays("depot")
	var rpts: Array = road.map(func(p: Vector2) -> Vector2: return Vector2(cos(p.x), sin(p.x)) * p.y)
	var da := 0.14
	while da < 0.62:
		var a := ae - da
		da += 0.03
		var c := Vector2(cos(a), sin(a)) * rc
		var pts: Array = []
		for i in 5:
			for j in 4:
				pts.append(local_pt(a, c, Vector2(lerpf(fr.position.x, fr.end.x, i / 4.0), lerpf(fr.position.y, fr.end.y, j / 3.0))))
		for k in bays:
			pts.append(local_pt(a, c, (bays[k] as Vector2) + Vector2(0, -APRON)))
		var ok := true
		var lo := INF
		var hi := -INF
		for p: Vector2 in pts:
			if not _dry(shape, xf, p):
				ok = false
				break
			var h := shape.height((xf * Vector3(p.x, 0, p.y)).normalized())
			lo = minf(lo, h)
			hi = maxf(hi, h)
			for q: Vector2 in rpts:
				if q.distance_to(p) < 14.0:
					ok = false
			for o: Array in others:
				if (o[0] as Vector2).distance_to(p) < float(o[1]) + 30.0:
					ok = false
			if not ok:
				break
		if not ok or hi - lo > 8.0:
			continue
		# (its way to the city's edge: round it to the corridor's end)
		var arc := _arc(rt + EDGE, a, ae)
		for p: Vector2 in arc:
			if not _dry(shape, xf, p):
				ok = false
		if ok:
			return {"a": a, "r": rc, "x": c.x, "z": c.y}
	return {}


## Where the port run leaves the city's edge (town-local): on the corridor's line, EDGE m past its reach.
static func edge_point(rt: float) -> Vector2:
	var r := rt + EDGE
	return Vector2(sqrt(maxf(r * r - CORRIDOR.y * CORRIDOR.y, 1.0)), CORRIDOR.y)


## A stead's local point `l` (building-local x, z: x toward the city - farm_site.stead_frame) in town-local 2D; `a` its
## angle round the city's middle, `c` its middle.
static func local_pt(a: float, c: Vector2, l: Vector2) -> Vector2:
	var bx := Vector2(-cos(a), -sin(a))
	var bz := Vector2(-bx.y, bx.x)
	return c + bx * l.x + bz * l.y


## Dry ground at town-local `p` (over the sea's level, no lake or river on it).
static func _dry(shape: PlanetShape, xf: Transform3D, p: Vector2) -> bool:
	var d := (xf * Vector3(p.x, 0.0, p.y)).normalized()
	var wl := shape.water_level(d) if shape.sea == 1 else (0.0 if shape.sea > 0 else -INF)
	if shape.height(d) < wl + 0.8:
		return false
	return shape.water == null or not shape.water.covered(d)


## Is a `kind` stead `st`'s footprint (its terrace, its yard, its bays and aprons) all on dry ground?
static func foot_dry(shape: PlanetShape, xf: Transform3D, st: Dictionary, kind: String) -> bool:
	var fr := FWL.foot(kind)
	var a := float(st["a"])
	var c := Vector2(float(st["x"]), float(st["z"]))
	var pts: Array = []
	for i in 6:
		for j in 5:
			pts.append(Vector2(lerpf(fr.position.x, fr.end.x, i / 5.0), lerpf(fr.position.y, fr.end.y, j / 4.0)))
	var bays: Dictionary = FWL.bays(kind)
	for k in bays:
		pts.append(bays[k])
		pts.append((bays[k] as Vector2) + Vector2(0, -APRON))
	for l: Vector2 in pts:
		if not _dry(shape, xf, local_pt(a, c, l)):
			return false
	return true


## Points round the city's middle at `r` from angle `a0` to `a1` (the short way; neither end's point), STEP m apart.
static func _arc(r: float, a0: float, a1: float) -> Array:
	var span := wrapf(a1 - a0, -PI, PI)
	var n := maxi(1, ceili(absf(span) * r / STEP))
	var out: Array = []
	for i in range(1, n):
		var a := a0 + span * i / n
		out.append(Vector2(cos(a), sin(a)) * r)
	return out


## (The plan's) A farm warehouse's run's centre line: from its bay (`w`: its stead, its ring's inner track at `rt_w`) out
## to its apron, in to the track, round the track to the lane (angle `al`), down the lane to the depot's apron and in to
## its farm bay (`d`: the depot's stead). Its way round the track the short way - or the long, if the short crosses water.
static func farm_line(shape: PlanetShape, xf: Transform3D, w: Dictionary, d: Dictionary, rt_w: float) -> Array:
	var wa := float(w["a"])
	var wc := Vector2(float(w["x"]), float(w["z"]))
	var bay: Vector2 = FWL.bays("warehouse")["farm"]
	var b0 := local_pt(wa, wc, bay)
	var ap := local_pt(wa, wc, bay + Vector2(0, -APRON))
	var da := float(d["a"])
	var dc := Vector2(float(d["x"]), float(d["z"]))
	var dbay: Vector2 = FWL.bays("depot")["farm"]
	var d0 := local_pt(da, dc, dbay)
	var dap := local_pt(da, dc, dbay + Vector2(0, -APRON))
	var al := atan2(dap.y, dap.x)
	var a0 := atan2(ap.y, ap.x)
	var t0 := Vector2(cos(a0), sin(a0)) * rt_w
	var t1 := Vector2(cos(al), sin(al)) * rt_w
	var way := _arc(rt_w, a0, al)
	for p: Vector2 in way:
		if not _dry(shape, xf, p):   # (the other way round)
			var span := wrapf(al - a0, -PI, PI)
			var other := a0 + span - signf(span) * TAU
			way = []
			var n := maxi(1, ceili(absf(other - a0) * rt_w / STEP))
			for i in range(1, n):
				var a := lerpf(a0, other, float(i) / n)
				way.append(Vector2(cos(a), sin(a)) * rt_w)
			break
	var line: Array = [b0, ap, t0]
	line.append_array(way)
	line.append(t1)
	var lane := _lane(dap.length(), rt_w, al)
	lane.reverse()
	line.append_array(lane)
	line.append(dap)
	line.append(d0)
	return _dedup(line)


## The lane's points (angle `al`) from `r0` out to `r1`, STEP m apart (neither end's).
static func _lane(r0: float, r1: float, al: float) -> Array:
	var out: Array = []
	var n := maxi(1, ceili(absf(r1 - r0) / STEP))
	for i in range(1, n):
		out.append(Vector2(cos(al), sin(al)) * lerpf(r0, r1, float(i) / n))
	return out


## The lane as the plan's fields see it (polar [angle, r] - kept off like a road): from the depot's apron out to `r1`.
static func lane_polar(d: Dictionary, r1: float) -> Array:
	var dap := local_pt(float(d["a"]), Vector2(float(d["x"]), float(d["z"])), (FWL.bays("depot")["farm"] as Vector2) + Vector2(0, -APRON))
	var al := atan2(dap.y, dap.x)
	var out: Array = []
	var r := dap.length()
	while r < r1 + STEP:
		out.append(Vector2(al, r))
		r += 4.0
	return out


## (The plan's) The port run's centre line: from the depot's port bay out to its apron, in past its front, round the
## city's edge to the corridor, up it to the spaceport warehouse's apron, in through its doorway to its aisle (`rt` the
## city's reach).
static func port_line(d: Dictionary, rt: float) -> Array:
	var da := float(d["a"])
	var dc := Vector2(float(d["x"]), float(d["z"]))
	var bay: Vector2 = FWL.bays("depot")["port"]
	var fr := FWL.foot("depot")
	var b0 := local_pt(da, dc, bay)
	var ap := local_pt(da, dc, bay + Vector2(0, -APRON))
	var front := local_pt(da, dc, Vector2(fr.end.x + 12.0, bay.y - APRON))
	var e := edge_point(rt)
	var line: Array = [b0, ap, front]
	line.append_array(_arc(rt + EDGE, atan2(front.y, front.x), atan2(e.y, e.x)))
	line.append(e)
	var W: Array = SPL.WAREHOUSE
	var wxf := Transform3D(Basis(W[1], Vector3.UP, W[2]), W[0])
	var hd := float(WHL.DEEP) * 0.5
	var out3: Vector3 = wxf * Vector3(0, 0, -hd - 6.0)
	var in3: Vector3 = wxf * Vector3(0, 0, -hd + 6.5)
	var drop3: Vector3 = wxf * Vector3(0, 0, 0.0)
	line.append(CORRIDOR)
	line.append(Vector2(CORRIDOR.x, out3.z))
	line.append(Vector2(out3.x, out3.z))
	line.append(Vector2(in3.x, in3.z))
	line.append(Vector2(drop3.x, drop3.z))
	return _dedup(line)


## The spaceport warehouse's doorway (town-local 2D): its middle on the apron outside.
static func port_door() -> Vector2:
	var W: Array = SPL.WAREHOUSE
	var p: Vector3 = Transform3D(Basis(W[1], Vector3.UP, W[2]), W[0]) * Vector3(0, 0, -float(WHL.DEEP) * 0.5)
	return Vector2(p.x, p.z)


static func _dedup(line: Array) -> Array:
	var out: Array = []
	for p: Vector2 in line:
		if out.is_empty() or (out[out.size() - 1] as Vector2).distance_to(p) > 0.5:
			out.append(p)
	return out


# --- A run's loop: its two ways, its stops, its clock ------------------------------------------------------------------

## The loop round centre line `c` (its ways LANE either side - keep right - swung round at each end), the loaded way
## first: {pts, cum (m along), arrive / depart (s: at each point), period, n_out (the unload stop's index), len}.
static func loop(c: Array) -> Dictionary:
	var out := _offset(c, LANE)
	var back := _offset(c, -LANE)
	back.reverse()
	var pts: Array = out.duplicate()
	var n_out := out.size() - 1
	var de := ((c[c.size() - 1] as Vector2) - (c[c.size() - 2] as Vector2)).normalized()
	pts.append_array(_swing(c[c.size() - 1], de, 1.0))
	pts.append_array(back)
	var d0 := ((c[1] as Vector2) - (c[0] as Vector2)).normalized()
	pts.append_array(_swing(c[0], d0, -1.0))
	var cum: Array = [0.0]
	for i in range(1, pts.size() + 1):
		cum.append(float(cum[i - 1]) + (pts[i % pts.size()] as Vector2).distance_to(pts[i - 1]))
	var total := float(cum[pts.size()])
	var s_un := float(cum[n_out])
	var arrive: Array = []
	var depart: Array = []
	var t := 0.0
	for i in pts.size():
		arrive.append(t)
		if i == 0 or i == n_out:
			t += DWELL
		depart.append(t)
		var sm := (float(cum[i]) + float(cum[i + 1])) * 0.5
		var near := minf(minf(sm, total - sm), absf(sm - s_un))
		var sp := SLOW if near < SLOW_R else FAST
		t += (float(cum[i + 1]) - float(cum[i])) / sp
	return {"pts": pts, "cum": cum, "arrive": arrive, "depart": depart, "period": t, "n_out": n_out, "len": total}


## A line `c` shifted `o` m to its right (each point along the mean of its two legs' sides; its corners mitred).
static func _offset(c: Array, o: float) -> Array:
	var out: Array = []
	var n := c.size()
	for i in n:
		var p: Vector2 = c[i]
		var d0: Vector2 = (p - (c[i - 1] as Vector2)).normalized() if i > 0 else ((c[1] as Vector2) - p).normalized()
		var d1: Vector2 = ((c[i + 1] as Vector2) - p).normalized() if i < n - 1 else d0
		var r0 := Vector2(-d0.y, d0.x)
		var r1 := Vector2(-d1.y, d1.x)
		var m := (r0 + r1)
		if m.length() < 1e-3:
			m = r0
		m = m.normalized()
		var k := clampf(1.0 / maxf(m.dot(r0), 0.5), 1.0, 2.0)
		out.append(p + m * o * k)
	return out


## The swing round at an end (`p`, the line's way `d` there): a half circle of LANE from one way to the other - past the
## end (`ahead` 1: the far end) or behind it (-1: the start).
static func _swing(p: Vector2, d: Vector2, ahead: float) -> Array:
	var r := Vector2(-d.y, d.x)
	var out: Array = []
	for i in range(1, 6):
		var th := PI * i / 6.0
		out.append(p + (r * cos(th) * ahead + d * sin(th) * ahead) * LANE)
	return out


## Where it is `t` s round loop `lp` (any t: taken round its period): {p, fwd, phase, loaded, s}.
static func at(lp: Dictionary, t: float) -> Dictionary:
	var pts: Array = lp["pts"]
	var cum: Array = lp["cum"]
	var arr: Array = lp["arrive"]
	var dep: Array = lp["depart"]
	var n := pts.size()
	var n_out := int(lp["n_out"])
	t = fposmod(t, float(lp["period"]))
	var lo := 0
	var hi := n - 1
	while lo < hi:   # (the last point it has reached)
		var mid := (lo + hi + 1) / 2
		if float(arr[mid]) <= t:
			lo = mid
		else:
			hi = mid - 1
	var i := lo
	var s: float
	var phase := "drive"
	var loaded := i < n_out
	if t < float(dep[i]):   # (stopped there)
		s = float(cum[i])
		var half := t - float(arr[i]) > DWELL * 0.5
		if i == 0:
			phase = "load"
			loaded = half
		elif i == n_out:
			phase = "unload"
			loaded = not half
	else:
		var t1 := float(arr[i + 1]) if i + 1 < n else float(lp["period"])
		var u := clampf((t - float(dep[i])) / maxf(t1 - float(dep[i]), 1e-4), 0.0, 1.0)
		s = lerpf(float(cum[i]), float(cum[i + 1]), u)
	var p := along(lp, s)
	var f := along(lp, s + LOOK_AHEAD) - along(lp, s - LOOK_AHEAD)
	if f.length() < 1e-3:
		f = (pts[(i + 1) % n] as Vector2) - (pts[i] as Vector2)
	return {"p": p, "fwd": f.normalized() if f.length() > 1e-4 else Vector2(1, 0), "phase": phase, "loaded": loaded, "s": s, "i": i}


## The point `s` m round loop `lp` (taken round it).
static func along(lp: Dictionary, s: float) -> Vector2:
	var pts: Array = lp["pts"]
	var cum: Array = lp["cum"]
	var n := pts.size()
	s = fposmod(s, float(lp["len"]))
	var lo := 0
	var hi := n - 1
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if float(cum[mid]) <= s:
			lo = mid
		else:
			hi = mid - 1
	var a: Vector2 = pts[lo]
	var b: Vector2 = pts[(lo + 1) % n]
	var L := float(cum[lo + 1]) - float(cum[lo])
	return a.lerp(b, clampf((s - float(cum[lo])) / maxf(L, 1e-4), 0.0, 1.0))
