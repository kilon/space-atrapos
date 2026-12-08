class_name SeaPorts
extends RefCounted
## Where a sea world's harbours are (the 3D game) - the rule, and each one's plan. No nodes,
## no meshes: numbers from the world's ground (PlanetShape) and its towns (CosmosTown.sites),
## the same every time (the world's seed decides its ground; nothing here throws dice).
##
## The rule (sites): only worlds with a sea of water (PlanetShape.sea == 1). Each town looks
## round itself (BEARINGS ways, out to REACH m past its edge) for the nearest shore that
## makes a harbour: the land behind it low and level enough for a yard (levelled like a
## town's ground - flats_of; never a cliff cut into), water at the quay's front, water
## BERTH_DEPTH m deep within PIER_MAX m of it for the berths (the piers run out to it),
## and open water FAIR_DEPTH deep beyond the pier heads out to the harbour's mouth (a
## ship's room to turn and its way out). A city's is a harbour (two piers, four berths);
## a village's - or a city's where only one pier fits - a jetty (one pier, two berths).
## A world where fewer than two towns find one looks again further off (FAR_REACH): its
## coastal villages still get a jetty where the shore allows; a world without a sea, none.
##
## A harbour is laid out in its own flat "design" space - x along the shore, y up from the
## quay's level, z out to sea - and wrapped onto the round world (to_world / to_design:
## its floor everywhere QUAY_H m over the sea however far its piers run; on these small
## worlds a flat pier 120 m long would end metres above the water). plan() is the layout:
## the apron, the piers and their berths, the yard's buildings, the light, the gate.

const QUAY_H := 1.9             # m: the quays over the sea
const REACH := 650.0            # m past a town's edge its harbour is looked for
const FAR_REACH := 1500.0       # ...and when a world would have fewer than two
const BEARINGS := 32
const SCAN := 12.0              # m between the looks along a bearing
const YARD_Z := -30.0           # the yard's middle (design z: inland)
const YARD_R := 48.0            # m: its level ground
const YARD_BLEND := 14.0        # m: back to the land's own
const YARD_SINK := 0.4          # m: the yard's ground under its flagstones
const FRONT_Z := 34.0           # the quay's front (past the made ground: water at its foot)
const APRON_Z := 4.0            # where the stone apron starts
const PIER_W := 6.0
const PIER_MAX := 84.0          # m: the furthest a pier runs before its berths
const BERTH_LEN := 40.0
const BERTH_DEPTH := 3.2
const FAIR_DEPTH := 2.6         # m: the least water a ship's way has
const MOUTH := 170.0            # m past the pier heads: where the sea routes start
const APART := 700.0            # m between two harbours at least

static var _cache := {}         # world key -> its harbours
static var _towns_last: Array = []   # (the towns of() was last asked about: dry's river harbours named after them)


## A world's harbours (found once a session): `towns` its town sites.
static func of(shape: PlanetShape, rec: Dictionary, towns: Array) -> Array:
	var key := "%s:%d:%d" % [str(rec.get("id", rec.get("name", ""))), int(rec.get("seed", 0)), towns.size()]
	_towns_last = towns
	if not _cache.has(key):
		_cache[key] = sites(shape, towns)
	return _cache[key]


static func cached(rec: Dictionary, towns: Array) -> Variant:
	return _cache.get("%s:%d:%d" % [str(rec.get("id", rec.get("name", ""))), int(rec.get("seed", 0)), towns.size()])


static func store(rec: Dictionary, towns: Array, ports: Array) -> void:
	_cache["%s:%d:%d" % [str(rec.get("id", rec.get("name", ""))), int(rec.get("seed", 0)), towns.size()]] = ports


## The harbours of a world (worker-safe: reads the ground only): each {town (its index),
## dir (its origin: on the shore, a unit direction), x, z (unit: along the shore, out to sea),
## kind ("harbour" / "jetty"), run (m: its piers before their berths), empire, name, seed, off
## (m from its town's edge)}.
static func sites(shape: PlanetShape, towns: Array) -> Array:
	var out: Array = []
	if shape == null or shape.sea != 1 or shape.kind != "rocky" or towns.is_empty():
		return out
	for reach: float in [REACH, FAR_REACH]:
		for i in towns.size():
			if out.any(func(p): return int(p["town"]) == i):
				continue
			var s := _site_for(shape, towns, i, reach, out)
			if not s.is_empty():
				out.append(s)
		if out.size() >= 2:
			break
	out.sort_custom(func(a, b): return int(a["town"]) < int(b["town"]))
	return out


## (Once a world's lakes and rivers are known - CosmosPlanet) The harbours whose yards no river or lake
## runs through above the sea's level (levelled, its ground would sink under them): those kept - and a river
## harbour by each mouth its Minoan cities' boats come down to with none near (mouths).
static func dry(shape: PlanetShape, ports: Array) -> Array:
	if shape == null or shape.water == null:
		return ports
	var kept := _dry(shape, ports)
	return kept + mouths(shape, kept, _towns_last)


static func _dry(shape: PlanetShape, ports: Array) -> Array:
	var R := shape.radius
	return ports.filter(func(p: Dictionary) -> bool:
		for qx in range(-4, 5):   # (out past the levelling's blend: a river's bank there sunk too)
			for qz in range(-4, 5):
				var d := to_world(p, R, Vector3(qx * 20.0, 0, YARD_Z + qz * 20.0)).normalized()
				if shape.water.level(d, 1.6) > 0.5:
					return false
		return true)


const MOUTH_PORTS := 3          # river harbours a world at most
const MOUTH_NEAR := 900.0       # m: a harbour this near a river's mouth is its (river_traffic.gd's)
const RIVER_TRAFFIC := "res://scripts/world/sea/river_traffic.gd"


## The river harbours (river_traffic.gd's boats' ends) for a world's harbours `ports`: where a Minoan city's way
## down its cut and the rivers reaches the sea and no harbour is within MOUTH_NEAR of the mouth - the site found by
## it (mouth_sites: made with the water, on its worker), a jetty or a harbour on the shore by the mouth, its yard
## off the river: the city's own (its town), its goods shipped from there.
static func mouths(shape: PlanetShape, ports: Array, towns: Array) -> Array:
	var out: Array = []
	var w := shape.water
	if w == null or towns.is_empty():
		return out
	var R := shape.radius
	var taken: Array = ports.duplicate()
	for s0: Dictionary in w.stats.get("mouths", []):
		var md: Vector3 = s0["at"]
		var t := int(s0["town"])
		if t >= towns.size() or taken.any(func(p): return (p["dir"] as Vector3).dot(md) > cos(MOUTH_NEAR / R)):
			continue
		var site := s0.duplicate()
		site.erase("at")
		var town: Dictionary = towns[t]
		site["off"] = (site["dir"] as Vector3).angle_to(town["dir"]) * R - float(town["r"])
		site["empire"] = str(town.get("empire", ""))
		site["seed"] = int(town.get("seed", 0)) * 11 + 5
		site["name"] = "%s river %s" % [str(town.get("name", "")), "harbour" if site["kind"] == "harbour" else "jetty"]
		out.append(site)
		taken.append(site)
		if out.size() >= MOUTH_PORTS:
			break
	return out


## (Worker - PlanetWater.make's last step) For each Minoan city's cut whose way down reaches the sea: a harbour's
## site by the mouth (the nearest good shore within ~420 m, its yard clear of the water and the towns) -
## [{dir, x, z, kind, run, town, river (the mouth's point), at (the mouth)}].
static func mouth_sites(shape, w) -> Array:
	var out: Array = []
	var RT: GDScript = load(RIVER_TRAFFIC)
	var G: Array = []
	for ri in w.rivers.size():
		var rv: Dictionary = w.rivers[ri]
		if str(rv.get("kind", "")) != "cut" or int(rv.get("town", -1)) < 0:
			continue
		if G.is_empty():
			G = RT.graph(w)
		var m: int = RT.sea_mouth(w, G, ri)
		if m < 0 or out.any(func(o): return int(o["river"]) == m):
			continue
		var site := _mouth_site(shape, w, m, out)
		if site.is_empty():
			continue
		site["town"] = int(rv["town"])
		site["river"] = m
		site["at"] = w.pts[m].normalized()
		out.append(site)
	return out


static func _mouth_site(shape, w, m: int, taken: Array) -> Dictionary:
	var R: float = shape.radius
	var md: Vector3 = w.pts[m].normalized()
	var a := md.cross(Vector3.UP if absf(md.y) < 0.9 else Vector3.RIGHT).normalized()
	var RT: GDScript = load(RIVER_TRAFFIC)
	for ring in range(3, 11):
		var r := ring * 42.0
		var ring_sites: Array = []
		for k in 32:
			var q := (md * R + a.rotated(md, k * TAU / 32.0) * r).normalized()
			var h: float = shape.raw_height(q)
			if absf(h) > 1.0:
				continue
			if taken.any(func(p): return (p["dir"] as Vector3).dot(q) > cos(APART * 0.6 / R)):
				continue
			var near_town := false
			for ti in shape._fdir.size():
				if (shape._fdir[ti] as Vector3).dot(q) > cos(acos(clampf(shape._fout[ti], -1.0, 1.0)) + (18.0 + YARD_R) / R):
					near_town = true
			if near_town:
				continue
			var site := _judge(shape, q, "harbour")
			if site.is_empty():
				continue
			var clear := true   # (its yard off the river - out past the levelling's blend - and the cut)
			for qx in range(-4, 5):
				for qz in range(-4, 5):
					if clear and w.level(to_world(site, R, Vector3(qx * 20.0, 0, YARD_Z + qz * 20.0)).normalized(), 1.6) > 0.5:
						clear = false
			if not clear:
				continue
			site["_d"] = (site["dir"] as Vector3).angle_to(md) * R
			ring_sites.append(site)
		# (the nearest whose quay a barge can reach from the mouth over the water - RiverTraffic's way)
		ring_sites.sort_custom(func(x, y): return float(x["_d"]) < float(y["_d"]))
		for site: Dictionary in ring_sites:
			var off := to_world(site, R, Vector3(0, -QUAY_H, FRONT_Z + 40.0)).normalized()
			if not RT.call("_sea_way", shape, md, off, w).is_empty():
				site.erase("_d")
				return site
	return {}


## Their levelled yards: PlanetShape.flats entries (round: one height over the sea).
static func flats_of(ports: Array, radius: float) -> Array:
	var out: Array = []
	for p in ports:
		var c := to_world(p, radius, Vector3(0, 0, YARD_Z)).normalized()
		out.append([c, cos(YARD_R / radius), cos((YARD_R + YARD_BLEND) / radius), QUAY_H - YARD_SINK, cos((YARD_R + 30.0) / radius), true])
	return out


## A harbour's frame on its planet (planet-local): x along the shore, y up, z out to sea, at the quay's level.
static func frame(p: Dictionary, radius: float) -> Transform3D:
	var u: Vector3 = p["dir"]
	return Transform3D(Basis(p["x"], u, p["z"]), u * (radius + QUAY_H))


## Design space -> planet-local: `d` (x along the shore, y over the quay's level, z out to sea).
static func to_world(p: Dictionary, radius: float, d: Vector3) -> Vector3:
	var R := radius + QUAY_H
	return ((p["dir"] as Vector3) * R + (p["x"] as Vector3) * d.x + (p["z"] as Vector3) * d.z).normalized() * (R + d.y)


## Planet-local -> design space (Vector3.INF on the world's far side).
static func to_design(p: Dictionary, radius: float, local: Vector3) -> Vector3:
	var R := radius + QUAY_H
	var L := local.length()
	var c := local.dot(p["dir"]) / maxf(L, 0.001)
	if c < 0.5:
		return Vector3.INF
	var q := local * (R / (L * c))
	return Vector3(q.dot(p["x"]), L - R, q.dot(p["z"]))


## A design-space direction along the ground at design point `d` -> planet-local (unit).
static func dir_world(p: Dictionary, radius: float, d: Vector3, v: Vector3) -> Vector3:
	var a := to_world(p, radius, Vector3(d.x, 0, d.z))
	var b := to_world(p, radius, Vector3(d.x + v.x, 0, d.z + v.z))
	return (b - a).normalized() if a.distance_squared_to(b) > 1e-10 else (p["z"] as Vector3)


# --- The plan --------------------------------------------------------------------------

## A harbour's layout (design space): {kind, hw (the apron's half width), head (its pier
## heads' z), piers [x...], berths [{pier, side, edge (the pier's edge: x), z (a moored
## ship's middle)}], mouth (Vector3: where its sea routes start), gate (its landward way
## out), master (where the harbourmaster stands), office, stores [[mn, mx] (Vector2 x, z)...],
## light (its lighthouse's foot), steps (down to the water), wait [where passengers wait],
## stacks [where cargo is stacked: one a berth], boats [where its fishing boats lie: [Vector3, yaw]]}.
static func plan(p: Dictionary) -> Dictionary:
	var big := str(p.get("kind", "jetty")) == "harbour"
	var hw := 46.0 if big else 27.0
	var head := FRONT_Z + float(p.get("run", 0.0)) + BERTH_LEN
	var piers: Array = [-20.0, 20.0] if big else [0.0]
	var berths: Array = []
	var stacks: Array = []
	for i in piers.size():
		for side: float in [-1.0, 1.0]:
			berths.append({"pier": i, "side": side, "edge": float(piers[i]) + side * PIER_W * 0.5, "z": head - BERTH_LEN * 0.5 - 1.0})
			stacks.append(Vector3(float(piers[i]) + side * 9.0, 0, FRONT_Z - 8.0))
	var out := {"kind": "harbour" if big else "jetty", "hw": hw, "head": head, "piers": piers, "berths": berths, "stacks": stacks,
		"mouth": Vector3(0, -QUAY_H, head + MOUTH), "gate": Vector3(0, 0, -64.0)}
	if big:
		out["office"] = [Vector2(20.0, -14.0), Vector2(28.0, -6.0)]
		out["master"] = Vector3(18.4, 0, -10.0)
		out["stores"] = [[Vector2(-28.0, -44.0), Vector2(-12.0, -20.0)], [Vector2(12.0, -46.0), Vector2(28.0, -26.0)]]
		out["light"] = Vector3(-39.0, 0, 27.0)
		out["steps"] = Vector3(0.0, 0, FRONT_Z)
		out["wait"] = [Vector3(-9.0, 0, 28.0), Vector3(9.0, 0, 28.0)]
		out["boats"] = [[Vector3(-37.0, 0, FRONT_Z + 2.6), 0.0], [Vector3(37.0, 0, FRONT_Z + 2.6), PI]]
	else:
		out["office"] = [Vector2(10.0, -12.0), Vector2(18.0, -4.0)]
		out["master"] = Vector3(8.4, 0, -8.0)
		out["stores"] = [[Vector2(-22.0, -30.0), Vector2(-10.0, -14.0)]]
		out["light"] = Vector3(-22.0, 0, 29.0)
		out["steps"] = Vector3(14.0, 0, FRONT_Z)
		out["wait"] = [Vector3(-7.0, 0, 28.0)]
		out["boats"] = [[Vector3(-17.0, 0, FRONT_Z + 2.6), 0.0], [Vector3(20.0, 0, FRONT_Z + 2.6), PI]]
	return out


# --- Finding them ----------------------------------------------------------------------

static func _site_for(shape: PlanetShape, towns: Array, i: int, reach: float, taken: Array) -> Dictionary:
	var t: Dictionary = towns[i]
	var d: Vector3 = t["dir"]
	var R := shape.radius
	var t1: Vector3 = t.get("t1", d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized())
	var r0 := float(t["r"]) + 70.0
	# Each bearing's first shore (the land's end, walking out from the town).
	var shores: Array = []   # [m out, unit dir]
	for k in BEARINGS:
		var way := t1.rotated(d, k * TAU / BEARINGS)
		var x := r0
		var was := shape.raw_height((d * R + way * x).normalized())
		if was < 0.5:
			continue   # (water - or its edge - right at the town: no room for a yard this way)
		while x < float(t["r"]) + reach:
			x += SCAN
			var h := shape.raw_height((d * R + way * x).normalized())
			if h < 0.0:
				var lo := x - SCAN   # (the shore itself: between the last two looks)
				var hi := x
				for n in 4:
					var mid := (lo + hi) * 0.5
					if shape.raw_height((d * R + way * mid).normalized()) < 0.0:
						hi = mid
					else:
						lo = mid
				shores.append([hi, (d * R + way * hi).normalized()])
				break
			was = h
	shores.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var kind := "harbour" if str(t.get("kind", "")) == "city" else "jetty"
	var fallback := {}
	for s in shores:
		var at: Vector3 = s[1]
		if taken.any(func(p): return (p["dir"] as Vector3).dot(at) > cos(APART / R)):
			continue
		var near_town := false
		for o in towns:
			if (o["dir"] as Vector3).dot(at) > cos((float(o["r"]) + 78.0 + YARD_R) / R):
				near_town = true
		if near_town:
			continue
		var site := _judge(shape, at, kind)
		if site.is_empty():
			continue
		site["town"] = i
		site["off"] = float(s[0]) - float(t["r"])
		site["empire"] = str(t.get("empire", ""))
		site["seed"] = int(t.get("seed", 0)) * 7 + 3
		site["name"] = "%s %s" % [str(t.get("name", "")), "harbour" if site["kind"] == "harbour" else "jetty"]
		if str(site["kind"]) == kind:
			return site
		if fallback.is_empty():
			fallback = site   # (a city's shore with room for one pier only: kept if no better is found)
	return fallback


## The shore at `at` judged: a harbour's (or a jetty's) site there, or {}.
static func _judge(shape: PlanetShape, at: Vector3, want: String) -> Dictionary:
	var R := shape.radius
	var a := at.cross(Vector3.UP if absf(at.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := at.cross(a)
	# Out to sea: down the ground's slope here (looked at 26 m either side).
	var g := a * (shape.raw_height((at * R + a * 26.0).normalized()) - shape.raw_height((at * R - a * 26.0).normalized())) \
		+ b * (shape.raw_height((at * R + b * 26.0).normalized()) - shape.raw_height((at * R - b * 26.0).normalized()))
	if g.length() < 0.2:
		return {}
	var z := (-g).normalized()
	var x := at.cross(z).normalized()
	z = x.cross(at).normalized()
	var p := {"dir": at, "x": x, "z": z}
	var H := func(dx: float, dz: float) -> float:
		return shape.raw_height((at * R + x * dx + z * dz).normalized())
	# The shore along this line exactly: the origin on it.
	var lo := -24.0
	var hi := 24.0
	if H.call(0.0, lo) < 0.0 or H.call(0.0, hi) > 0.0:
		return {}
	for n in 5:
		var mid := (lo + hi) * 0.5
		if H.call(0.0, mid) < 0.0:
			hi = mid
		else:
			lo = mid
	at = (at * R + z * hi).normalized()
	x = (x - at * x.dot(at)).normalized()
	z = x.cross(at).normalized()
	p = {"dir": at, "x": x, "z": z}
	# The yard: land, low and level enough behind the shore.
	if H.call(0.0, YARD_Z) < 0.3:
		return {}
	for q: Vector2 in [Vector2(0, YARD_Z), Vector2(-30, YARD_Z), Vector2(30, YARD_Z), Vector2(0, -60), Vector2(-28, -56), Vector2(28, -56), Vector2(-40, -10), Vector2(40, -10), Vector2(0, -76)]:
		var h: float = H.call(q.x, q.y)
		if h < -0.8 or h > 9.0:
			return {}
	var site := {}
	for kind: String in ([want, "jetty"] if want == "harbour" else ["jetty"]):
		var big := kind == "harbour"
		var hw := 46.0 if big else 27.0
		# The apron's sides low (its stone covers them), water at its front.
		var ok := true
		for sx: float in [-1.0, 1.0]:
			for dz: float in [0.0, 12.0, 24.0, FRONT_Z]:
				if H.call(sx * hw, dz) > 1.2:
					ok = false
		var fx := -hw + 6.0
		while fx <= hw - 5.9 and ok:
			if H.call(fx, FRONT_Z + 1.0) > -0.4:
				ok = false
			fx += (hw - 6.0) * 0.5
		if not ok:
			continue
		# The berths: deep water within a pier's run of the front.
		var piers: Array = [-20.0, 20.0] if big else [0.0]
		var run := -1.0
		var r := 0.0
		while r <= PIER_MAX and run < 0.0:
			var deep := true
			for px: float in piers:
				var dz := FRONT_Z + r
				while dz <= FRONT_Z + r + BERTH_LEN + 0.1 and deep:
					for sx: float in [-9.0, 9.0]:
						if -float(H.call(px + sx, dz)) < BERTH_DEPTH:
							deep = false
					dz += 10.0
			if deep:
				run = r
			r += 8.0
		if run < 0.0:
			continue
		# Past the pier heads: room to turn, and a way out to the mouth.
		var head := FRONT_Z + run + BERTH_LEN
		var dz := head
		while dz <= head + MOUTH + 40.0 and ok:
			var w := 60.0 if dz < head + 110.0 else 36.0
			for sx: float in [-1.0, 0.0, 1.0]:
				if -float(H.call(sx * w, dz)) < FAIR_DEPTH:
					ok = false
			dz += 20.0
		if not ok:
			continue
		site = p
		site["kind"] = kind
		site["run"] = run
		break
	return site
