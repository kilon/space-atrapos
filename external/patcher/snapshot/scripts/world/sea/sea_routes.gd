class_name SeaRoutes
extends RefCounted
## The sea routes between a world's harbours (SeaPorts) - found over its water, never its
## land. No nodes: made once a world a session, on a worker (network), then only read.
##
## The search: the sea as cells CELL m across - the cubes of a lattice in the planet's own
## space that its surface passes through (no poles, no seams: every cell much like the
## next) - a cell is a ship's water where the sea is DEEP m deep at its middle and
## SeaPorts.FAIR_DEPTH at four points half a cell round it (so the cells' checks leave no gap
## a spit of land could hide in). From each harbour's mouth outward (Dijkstra, shallow
## water dear: the ways keep off the shores), until the other harbours' mouths are reached
## or the way is longer than MAX_ROUTE: islands and separate seas give no route. The
## harbours are then joined, shortest ways first, each taking no more routes than its
## berths allow (a harbour two, a jetty one - two ships a route: SeaTraffic). A way is
## smoothed and laid out a point every STEP m (unit directions).
##   SeaRoutes.network(shape, ports)   # [{a, b, pts, cum, length}] (a < b: harbour indices)
##   SeaRoutes.point(route, s)         # the unit direction s m along it

const CELL := 64.0
const DEEP := 3.6               # m at a cell's middle
const STEP := 16.0              # m between a route's points
const MAX_ROUTE := 12000.0      # m: the longest way a route may be
const NEAREST := 3              # harbours a search goes on to (its nearest by sea)
const MAX_CELLS := 36000        # cells a search looks at, at most
const ROUTES := {"harbour": 2, "jetty": 1}

static var _cache := {}         # world key -> its routes


static func cached(key: String) -> Variant:
	return _cache.get(key)


static func store(key: String, routes: Array) -> void:
	_cache[key] = routes


## The routes of a world's harbours (worker-safe). `stop` [true]: given up where it is.
static func network(shape: PlanetShape, ports: Array, stop: Array = [false]) -> Array:
	var out: Array = []
	if ports.size() < 2:
		return out
	var R := shape.radius
	var water := {}   # cell -> its cost (x its length; 0: not a ship's water)
	var sea := _native(shape)   # (the same, native: AtrSea - null without the library)
	var mouths: Array = []
	for p in ports:
		var m := SeaPorts.to_world(p, R, SeaPorts.plan(p)["mouth"]).normalized()
		if sea != null:
			var c: PackedInt32Array = sea.near(m)
			mouths.append(Vector3i(c[0], c[1], c[2]) if c.size() == 3 else null)
		else:
			mouths.append(_near_water(shape, water, m))
	var found := {}   # "a:b" -> [length, cells]
	for a in ports.size():
		if stop[0]:
			return []
		if mouths[a] == null:
			continue
		var want := {}
		for b in ports.size():
			if b != a and mouths[b] != null and not found.has("%d:%d" % [mini(a, b), maxi(a, b)]):
				want[mouths[b]] = b
		if want.is_empty():
			continue
		var res := _spread(shape, water, mouths[a], want, stop) if sea == null else _spread_native(sea, mouths[a], want, stop)
		for b in res:
			found["%d:%d" % [mini(a, b), maxi(a, b)]] = [res[b][0], res[b][1] if a < b else _reversed(res[b][1])]
	# Joined, the shortest ways first - each harbour as many routes as it has berths for.
	var keys: Array = found.keys()
	keys.sort_custom(func(k1, k2): return float(found[k1][0]) < float(found[k2][0]))
	var used := {}
	for k: String in keys:
		var a := int(k.get_slice(":", 0))
		var b := int(k.get_slice(":", 1))
		if int(used.get(a, 0)) >= int(ROUTES[ports[a]["kind"]]) or int(used.get(b, 0)) >= int(ROUTES[ports[b]["kind"]]):
			continue
		var pts := PackedVector3Array()
		pts.append(SeaPorts.to_world(ports[a], R, SeaPorts.plan(ports[a])["mouth"]).normalized())
		var ma := pts[0]
		var mb := SeaPorts.to_world(ports[b], R, SeaPorts.plan(ports[b])["mouth"]).normalized()
		for c: Vector3i in found[k][1]:   # (not the cells right at the mouths: a mouth is open water, the way straight on from it)
			var d := Vector3(c).normalized()
			if d.distance_to(ma) * R > CELL * 2.4 and d.distance_to(mb) * R > CELL * 2.4:
				pts.append(d)
		pts.append(SeaPorts.to_world(ports[b], R, SeaPorts.plan(ports[b])["mouth"]).normalized())
		var laid := resample(smooth(pts, 3), R, STEP)
		if not _all_water(shape, laid):
			laid = resample(pts, R, STEP)   # (smoothed across a point of land: the cells' own way)
		used[a] = int(used.get(a, 0)) + 1
		used[b] = int(used.get(b, 0)) + 1
		out.append(_route(a, b, laid, R))
	return out


static func _route(a: int, b: int, pts: PackedVector3Array, R: float) -> Dictionary:
	var cum := PackedFloat32Array()
	cum.resize(pts.size())
	var L := 0.0
	for i in pts.size():
		if i > 0:
			L += pts[i - 1].distance_to(pts[i]) * R
		cum[i] = L
	return {"a": a, "b": b, "pts": pts, "cum": cum, "length": L}


static func _reversed(cells: Array) -> Array:
	var out := cells.duplicate()
	out.reverse()
	return out


## The unit direction `s` m along a route (or any track of {pts, cum, length}).
static func point(route: Dictionary, s: float) -> Vector3:
	var pts: PackedVector3Array = route["pts"]
	var cum: PackedFloat32Array = route["cum"]
	var i := seg(cum, s)
	var d := cum[i + 1] - cum[i]
	return pts[i].lerp(pts[i + 1], clampf((s - cum[i]) / maxf(d, 1e-6), 0.0, 1.0)).normalized()


## The stretch of `cum` that `s` is on: its first point's index.
static func seg(cum: PackedFloat32Array, s: float) -> int:
	var lo := 0
	var hi := cum.size() - 2
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if cum[mid] <= s:
			lo = mid
		else:
			hi = mid - 1
	return lo


## Whether `d` (a unit direction) is a ship's water: the sea, `depth` m deep at least.
static func is_water(shape: PlanetShape, d: Vector3, depth := 1.5) -> bool:
	return shape.raw_height(d) < -depth


static func _all_water(shape: PlanetShape, pts: PackedVector3Array) -> bool:
	for i in pts.size():
		if shape.raw_height(pts[i]) > -2.0:
			return false
	return true


## A cell's cost (0: not a ship's water): looked up once.
static func _cost(shape: PlanetShape, water: Dictionary, c: Vector3i) -> float:
	var got: Variant = water.get(c)
	if got != null:
		return got
	var R := shape.radius
	var d := Vector3(c).normalized()
	var k := 0.0
	var depth := -shape.raw_height(d)
	if depth >= DEEP:
		k = 1.0 + 2.0 * clampf((12.0 - depth) / 8.0, 0.0, 1.0)
		var a := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var b := d.cross(a)
		for o: Vector3 in [a, -a, b, -b]:
			if -shape.raw_height((d * R + o * CELL * 0.5).normalized()) < SeaPorts.FAIR_DEPTH:
				k = 0.0
				break
	water[c] = k
	return k


## The cell of `d`, or the nearest one round it that's water (null: none within two cells).
static func _near_water(shape: PlanetShape, water: Dictionary, d: Vector3) -> Variant:
	var c := Vector3i((d * shape.radius / CELL).round())
	if _cost(shape, water, c) > 0.0:
		return c
	var best: Variant = null
	var bd := INF
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			for dz in range(-2, 3):
				var n := c + Vector3i(dx, dy, dz)
				if not _on_shell(n, shape.radius):
					continue
				var dist := (Vector3(n).normalized() - d).length()
				if dist < bd and _cost(shape, water, n) > 0.0:
					bd = dist
					best = n
	return best


static func _on_shell(c: Vector3i, R: float) -> bool:
	return absf(Vector3(c).length() * CELL - R) <= CELL * 0.62


## From cell `from` out over the water (Dijkstra) till the NEAREST of `want`'s cells (cell -> harbour)
## are reached, or the way's too long: harbour -> [m, the cells of the way there].
static func _spread(shape: PlanetShape, water: Dictionary, from: Vector3i, want: Dictionary, stop: Array) -> Dictionary:
	var R := shape.radius
	var dist := {from: 0.0}
	var prev := {}
	var done := {}
	var hf := PackedFloat32Array()
	var hk: Array = []
	_push(hf, hk, 0.0, from)
	var left := want.size()
	var out := {}
	var seen := 0
	while not hf.is_empty() and left > 0 and out.size() < NEAREST and seen < MAX_CELLS:
		var f := hf[0]
		var c: Vector3i = hk[0]
		_pop(hf, hk)
		if done.has(c):
			continue
		done[c] = true
		seen += 1
		if seen % 512 == 0 and stop[0]:
			return {}
		if f > MAX_ROUTE * 1.6:
			break
		if want.has(c):
			var cells: Array = []
			var at: Variant = c
			var L := 0.0
			while at != null:
				cells.append(at)
				var pv: Variant = prev.get(at)
				if pv != null:
					L += (Vector3(at as Vector3i).normalized() - Vector3(pv as Vector3i).normalized()).length() * R
				at = pv
			cells.reverse()
			if L <= MAX_ROUTE:
				out[want[c]] = [L, cells]
			left -= 1
			continue   # (a harbour's mouth: the ways to the others don't run through it)
		var pc := Vector3(c).normalized()
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					if dx == 0 and dy == 0 and dz == 0:
						continue
					var n := c + Vector3i(dx, dy, dz)
					if done.has(n) or not _on_shell(n, R):
						continue
					var k := _cost(shape, water, n)
					if k <= 0.0:
						continue
					var nd := f + (Vector3(n).normalized() - pc).length() * R * k
					if nd < float(dist.get(n, INF)):
						dist[n] = nd
						prev[n] = c
						_push(hf, hk, nd, n)
	return out


## The sea as the native search has it (native/src/ways.cpp: _spread, _cost, _near_water step by step - a formula changed here
## is changed there too, tests/test_native_ways.gd), or null.
static func _native(shape: PlanetShape) -> RefCounted:
	if shape._nat == null:
		return null
	var s := PlanetShape.NATIVE.make(&"AtrSea")
	if s != null:
		s.setup([shape._nat.handle(), shape.radius, CELL, DEEP, SeaPorts.FAIR_DEPTH])
	return s


static func _spread_native(sea: RefCounted, from: Vector3i, want: Dictionary, stop: Array) -> Dictionary:
	var to := PackedInt32Array()
	for c: Vector3i in want:
		to.append(c.x); to.append(c.y); to.append(c.z)
	var got: Array = sea.spread([PackedInt32Array([from.x, from.y, from.z]), to, NEAREST, MAX_CELLS, MAX_ROUTE, stop])
	var who: Array = want.values()
	var out := {}
	for i in range(0, got.size(), 3):
		var l: PackedInt32Array = got[i + 2]
		var cells: Array = []
		for k in range(0, l.size(), 3):
			cells.append(Vector3i(l[k], l[k + 1], l[k + 2]))
		out[who[got[i]]] = [got[i + 1], cells]
	return out


static func _push(hf: PackedFloat32Array, hk: Array, f: float, k: Vector3i) -> void:
	hf.append(f)
	hk.append(k)
	var i := hf.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if hf[p] <= hf[i]:
			break
		var tf := hf[p]
		hf[p] = hf[i]
		hf[i] = tf
		var tk: Vector3i = hk[p]
		hk[p] = hk[i]
		hk[i] = tk
		i = p


static func _pop(hf: PackedFloat32Array, hk: Array) -> void:
	var n := hf.size() - 1
	hf[0] = hf[n]
	hk[0] = hk[n]
	hf.resize(n)
	hk.resize(n)
	var i := 0
	while true:
		var l := i * 2 + 1
		var r := l + 1
		var m := i
		if l < n and hf[l] < hf[m]:
			m = l
		if r < n and hf[r] < hf[m]:
			m = r
		if m == i:
			break
		var tf := hf[m]
		hf[m] = hf[i]
		hf[i] = tf
		var tk: Vector3i = hk[m]
		hk[m] = hk[i]
		hk[i] = tk
		i = m


## A way's corners cut (Chaikin, `n` times): its ends kept.
static func smooth(pts: PackedVector3Array, n: int) -> PackedVector3Array:
	var cur := pts
	for k in n:
		if cur.size() < 3:
			break
		var nx := PackedVector3Array()
		nx.append(cur[0])
		for i in cur.size() - 1:
			nx.append(cur[i].lerp(cur[i + 1], 0.25).normalized())
			nx.append(cur[i].lerp(cur[i + 1], 0.75).normalized())
		nx.append(cur[cur.size() - 1])
		cur = nx
	return cur


## A way laid out a point every `step` m (its ends kept).
static func resample(pts: PackedVector3Array, radius: float, step: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	if pts.is_empty():
		return out
	out.append(pts[0])
	var carry := 0.0
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var L := a.distance_to(b) * radius
		var s := step - carry
		while s <= L:
			out.append(a.lerp(b, s / L).normalized())
			s += step
		carry = L - (s - step)
	if out[out.size() - 1].distance_to(pts[pts.size() - 1]) * radius > step * 0.3:
		out.append(pts[pts.size() - 1])
	else:
		out[out.size() - 1] = pts[pts.size() - 1]
	return out
