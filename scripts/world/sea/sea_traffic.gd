class_name SeaTraffic
extends RefCounted
## The ships of a world's sea routes and their timetable (the 3D game) - numbers only: where
## every ship is at any time is a function of the galaxy's clock (state), so nothing of it
## is saved and a ship far from you costs nothing.
##
## Two ships a route (SeaRoutes): a merchantman (broad, slow: the towns' goods) and a ferry
## (a galley: quicker, its passengers) - each with its own berth at both its harbours, in
## the look of the empire whose town it sails from. A ship's round: moored at its first
## harbour (`stay` s: loading, boarding), the crossing, moored at the other, back. A
## crossing is one track - out of its berth astern, round on its heel in the harbour (a
## turn in two arcs: its stern swung out, then ahead), out by the harbour's mouth, the sea
## route at its cruising speed, in by the other mouth and alongside its pier, slowing all
## the way. `late` (s, a ship's own: CosmosSea's - a ship that waited) shifts its clock.
## Each harbour's two fishing boats lie at its quay, go out past the pier heads to their
## grounds, drift there and come home (boats, boat_state).
##
## Goods (the caravans' stocks - CosmosCaravans.stock_of): load takes what its harbour's
## town has most of and the other lacks, unload sets it down there - nothing made or lost.
##   SeaTraffic.lines(shape, ports, routes)      # the ships
##   SeaTraffic.state(line, Galaxy.time)         # {moored, port, dir, fwd, speed...}

const KINDS := {
	"merchant": {"len": 28.0, "beam": 8.0, "cruise": 60.0, "was": 6.0, "acc": 2.5, "stay": 300.0, "hold": 36, "title": "merchantman"},
	"ferry": {"len": 32.0, "beam": 7.0, "cruise": 90.0, "was": 9.0, "acc": 5.0, "stay": 240.0, "hold": 8, "title": "ferry"},
	"fisher": {"len": 9.0, "beam": 3.2, "cruise": 40.0, "was": 3.2, "acc": 6.0, "stay": 260.0, "hold": 0, "title": "fishing boat"},
}
## (2026-12-08: the hover ships - hover_ship_look.gd - ten times their sails' and oars' speeds ("was") and more; their
## crossings timed by a speed profile: slow in harbour, eased round every bend, accelerating and braking at "acc")
const FMT := 3                  # the lines' make (2: timed by their speed profile - retime() brings older ones up)
const HARBOUR_V := 14.0         # m/s: inside a harbour, ahead
const ASTERN_V := 5.0           # m/s: astern out of its berth
const A_LAT := 6.0              # m/s2: the most it swings round a bend (its speed there: sqrt(A_LAT x its radius))
const SMOOTH := 24              # passes of smoothing over a route's points (only where it stays over deep water)
const PAUSE := 3.0              # s: stopped between going astern and ahead
const V_MAN := 1.8              # m/s: astern out of a berth
const TURN_R := 34.0            # m: the arcs of the turn in the harbour
const NAMES := ["Argo", "Thetis", "Galene", "Nereis", "Halia", "Doris", "Kymo", "Pontia", "Eudora", "Amphitrite", "Leukothea", "Thalassa",
	"Halkyon", "Delphis", "Okeanis", "Euploia", "Pelagia", "Kymothoe", "Glauke", "Speio", "Aktaia", "Proto", "Sao", "Panope", "Ianeira", "Kallianassa"]
const RESERVE := 6.0            # of a good a town keeps (never shipped out)
const LOT := 14                 # of a good a ship takes at most
const WANT := 4.0               # ...and only where the other town has this much less of it


## The ships of a world's routes (worker-safe): each {id, route, kind, a, b (harbours), berth
## [at a, at b], empire, name, seed, len, beam, cruise, stay, tracks [a to b, b to a], legs
## [[s of each leg's end...] x 2], times [[s each leg takes...] x 2], trip [s, s], cycle, phase}.
static func lines(shape: PlanetShape, ports: Array, routes: Array) -> Array:
	var out: Array = []
	var slot := {}   # harbour -> routes given berths so far
	var named := {}
	for ri in routes.size():
		var r: Dictionary = routes[ri]
		var a := int(r["a"])
		var b := int(r["b"])
		var sa := int(slot.get(a, 0))
		var sb := int(slot.get(b, 0))
		slot[a] = sa + 1
		slot[b] = sb + 1
		for ki in 2:
			var kind: String = ["merchant", "ferry"][ki]
			var K: Dictionary = KINDS[kind]
			var seed := absi(hash("%s|%s|%d|%s" % [str(ports[a]["name"]), str(ports[b]["name"]), ri, kind]))
			var home := a if ki == 0 else b   # (the merchantman its first harbour's, the ferry the other's: both towns' colours on the route)
			var name := ""
			for k in NAMES.size():
				var nm: String = NAMES[(seed + k * 7) % NAMES.size()]
				if not named.has(nm):
					name = nm
					break
			if name == "":
				name = "%s II" % NAMES[seed % NAMES.size()]
			named[name] = true
			var ln := {"id": "r%d%s" % [ri, kind[0]], "route": ri, "kind": kind, "a": a, "b": b, "berth": [sa * 2 + ki, sb * 2 + ki],
				"empire": str(ports[home]["empire"]), "name": name, "seed": seed, "len": K["len"], "beam": K["beam"], "cruise": K["cruise"], "stay": K["stay"]}
			var way := _smooth_wet(shape, PackedVector3Array(r["pts"]), SMOOTH)
			var rev := way.duplicate()
			rev.reverse()
			ln["tracks"] = [trip_track(shape, ports[a], int(ln["berth"][0]), way, ports[b], int(ln["berth"][1]), float(K["beam"])),
				trip_track(shape, ports[b], int(ln["berth"][1]), rev, ports[a], int(ln["berth"][0]), float(K["beam"]))]
			var times: Array = []
			var trip: Array = []
			ln["fmt"] = FMT
			for tr: Dictionary in ln["tracks"]:
				_profile(tr, K, shape.radius)
				var tt := leg_times(tr, float(K["cruise"]))
				times.append(tt)
				trip.append(tt[0] + tt[1] + tt[2] + tt[3])
			ln["times"] = times
			ln["trip"] = trip
			ln["cycle"] = float(K["stay"]) * 2.0 + float(trip[0]) + float(trip[1])
			ln["phase"] = float(seed % 10007) / 10007.0 * float(ln["cycle"])
			out.append(ln)
	return out


## A crossing's track: out of berth `ba` of harbour `pa`, `sea` (the route's points, unit
## directions, from pa's mouth to pb's), in to berth `bb` of `pb` - {pts (unit directions),
## hull (the bow's way at each: planet-local, unit), cum, length, marks [s at the astern
## run's end, at pa's mouth, at pb's mouth]}.
static func trip_track(shape: PlanetShape, pa: Dictionary, ba: int, sea: PackedVector3Array, pb: Dictionary, bb: int, beam: float) -> Dictionary:
	var R := shape.radius
	var pts := PackedVector3Array()
	var hull := PackedVector3Array()
	var marks: Array = []
	# Out of its berth (design space: x along the shore, z out to sea).
	var A := SeaPorts.plan(pa)
	var ha := float(A["head"])
	var be: Dictionary = A["berths"][ba]
	var xc := float(be["edge"]) + float(be["side"]) * (beam * 0.5 + 0.7)
	var sg := 1.0 if xc >= 0.0 else -1.0
	var dep: Array = []      # [Vector2 (x, z), the bow's way]
	var z := float(be["z"])
	while z < ha + 22.0:
		dep.append([Vector2(xc, z), Vector2(0, -1)])
		z += 4.0
	var c1 := Vector2(xc + sg * TURN_R, ha + 22.0)   # (astern, its stern swung out: a quarter round c1)
	for k in 9:
		var ang := k * PI * 0.5 / 8.0
		var pt := c1 + Vector2(-sg * cos(ang), sin(ang)) * TURN_R
		dep.append([pt, Vector2(-sg * sin(ang), -cos(ang))])
	var n_astern := dep.size()
	var c2 := Vector2(xc + sg * TURN_R, ha + 22.0 + TURN_R * 2.0)   # (ahead: a quarter round c2, its bow to the sea)
	for k in range(1, 9):
		var ang := k * PI * 0.5 / 8.0
		var pt := c2 + Vector2(-sg * sin(ang), -cos(ang)) * TURN_R
		dep.append([pt, Vector2(-sg * cos(ang), sin(ang))])
	var p0 := Vector2(xc, ha + 22.0 + TURN_R * 2.0)
	var m := Vector2(0, float((A["mouth"] as Vector3).z))
	for k in range(1, 9):   # (out to the mouth: an easy S)
		var u := k / 8.0
		var q := _bez(p0, p0 + Vector2(0, 26), m - Vector2(0, 30), m, u)
		var q2 := _bez(p0, p0 + Vector2(0, 26), m - Vector2(0, 30), m, minf(u + 0.02, 1.0))
		var q1 := _bez(p0, p0 + Vector2(0, 26), m - Vector2(0, 30), m, maxf(u - 0.02, 0.0))
		dep.append([q, (q2 - q1).normalized()])
	for i in dep.size():
		var d2: Vector2 = dep[i][0]
		var w2: Vector2 = dep[i][1]
		var d3 := Vector3(d2.x, 0, d2.y)
		pts.append(SeaPorts.to_world(pa, R, d3).normalized())
		hull.append(SeaPorts.dir_world(pa, R, d3, Vector3(w2.x, 0, w2.y)))
	# The sea route.
	var first_sea := pts.size()
	for i in range(1, sea.size() - 1):
		pts.append(sea[i])
		hull.append(Vector3.ZERO)
	# In to its berth: from the mouth, lined up with its pier, alongside.
	var B := SeaPorts.plan(pb)
	var hb := float(B["head"])
	var bf: Dictionary = B["berths"][bb]
	var xb := float(bf["edge"]) + float(bf["side"]) * (beam * 0.5 + 0.7)
	var mb := Vector2(0, float((B["mouth"] as Vector3).z))
	var first_arr := pts.size()
	var arr: Array = []
	var e := Vector2(xb, hb + 56.0)
	for k in 13:
		var u := k / 12.0
		var q := _bez(mb, mb - Vector2(0, 44), e + Vector2(0, 40), e, u)
		var q2 := _bez(mb, mb - Vector2(0, 44), e + Vector2(0, 40), e, minf(u + 0.02, 1.0))
		var q1 := _bez(mb, mb - Vector2(0, 44), e + Vector2(0, 40), e, maxf(u - 0.02, 0.0))
		arr.append([q, (q2 - q1).normalized()])
	z = hb + 52.0
	while z > float(bf["z"]) + 0.5:
		arr.append([Vector2(xb, z), Vector2(0, -1)])
		z -= 4.0
	arr.append([Vector2(xb, float(bf["z"])), Vector2(0, -1)])
	for i in arr.size():
		var d2: Vector2 = arr[i][0]
		var w2: Vector2 = arr[i][1]
		var d3 := Vector3(d2.x, 0, d2.y)
		pts.append(SeaPorts.to_world(pb, R, d3).normalized())
		hull.append(SeaPorts.dir_world(pb, R, d3, Vector3(w2.x, 0, w2.y)))
	# The mouths: a harbour's way and the sea route's meet at any angle - eased round; along
	# the sea the bow's way is the track's own.
	var lo := maxi(first_sea - 7, n_astern + 9)
	var hi := mini(first_arr + 8, pts.size() - 2)
	for n in 48:
		var sm := pts.duplicate()
		var sharp := 0.0
		for w: int in [first_sea, first_arr]:
			for i in range(maxi(w - 7, lo), mini(w + 10, hi)):
				sm[i] = (pts[i - 1] + pts[i] * 2.0 + pts[i + 1]).normalized()
				sharp = maxf(sharp, (pts[i] - pts[i - 1]).angle_to(pts[i + 1] - pts[i]))
		if n >= 8 and sharp < 0.3:
			break
		pts = sm
	for i in range(lo, hi):
		var t := pts[i + 1] - pts[i - 1]
		t -= pts[i] * t.dot(pts[i])
		if t.length() > 1e-9:
			hull[i] = t.normalized()
	for _n in 2:
		var sm := hull.duplicate()
		for i in range(lo, hi):
			sm[i] = (hull[i - 1] + hull[i] * 2.0 + hull[i + 1]).normalized()
		hull = sm
	var cum := PackedFloat32Array()
	cum.resize(pts.size())
	var L := 0.0
	for i in pts.size():
		if i > 0:
			L += pts[i - 1].distance_to(pts[i]) * R
		cum[i] = L
	marks = [cum[n_astern - 1], cum[first_sea - 1], cum[first_arr]]
	return {"pts": pts, "hull": hull, "cum": cum, "length": L, "marks": marks}


static func _bez(a: Vector2, b: Vector2, c: Vector2, d: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return a * (u * u * u) + b * (3.0 * u * u * t) + c * (3.0 * u * t * t) + d * (t * t * t)


## A sea route's points (unit directions) eased round: `passes` of smoothing, a point moved only where it stays over
## deep water (the hover ships' long sweeping turns at speed, never over land).
static func _smooth_wet(shape: PlanetShape, pts: PackedVector3Array, passes: int) -> PackedVector3Array:
	var n := pts.size()
	for _p in passes:
		var q := pts.duplicate()
		for i in range(1, n - 1):
			var c := (pts[i - 1] + pts[i] * 2.0 + pts[i + 1]).normalized()
			if shape.raw_height(c) < -1.5:
				q[i] = c
		pts = q
	return pts


## A crossing's speed profile (its track `tr` given "tt": the time at each of its points, from rest at its berth, at
## rest where it stops going astern - point "i0" - and at rest alongside at the end; PAUSE not in it): ASTERN_V astern,
## HARBOUR_V ahead in harbour, its cruise at sea - never faster round a bend than A_LAT lets it, picking up and slowing
## at its kind's "acc".
static func _profile(tr: Dictionary, K: Dictionary, R: float) -> void:
	var pts: PackedVector3Array = tr["pts"]
	var cum: PackedFloat32Array = tr["cum"]
	var mk: Array = tr["marks"]
	var n := pts.size()
	var i0 := 0
	while i0 < n - 1 and cum[i0] < float(mk[0]) - 1e-3:
		i0 += 1
	var acc := float(K.get("acc", 3.0))
	var v := PackedFloat32Array()
	v.resize(n)
	for i in n:
		var s := cum[i]
		var lim := ASTERN_V if i <= i0 else (float(K["cruise"]) if s >= float(mk[1]) and s <= float(mk[2]) else HARBOUR_V)
		if i > 0 and i < n - 1 and i != i0:
			var ia := maxi(i - 3, 0) if i > i0 else maxi(i - 1, 0)   # (its bend over a few points: not the points' own jitter)
			var ib := mini(i + 3, n - 1) if i > i0 else mini(i + 1, i0)
			if i > i0:
				ia = maxi(ia, i0)
			var a := pts[i] - pts[ia]
			var b := pts[ib] - pts[i]
			var ds := maxf((cum[ib] - cum[ia]) * 0.5, 0.5)
			if a.length_squared() > 1e-14 and b.length_squared() > 1e-14:
				var kap := a.angle_to(b) / ds
				lim = minf(lim, sqrt(A_LAT / maxf(kap, 1e-6)))
		v[i] = maxf(lim, 1.0)
	v[0] = 0.0
	v[i0] = 0.0
	v[n - 1] = 0.0
	for i in range(1, n):
		v[i] = minf(v[i], sqrt(v[i - 1] * v[i - 1] + 2.0 * acc * (cum[i] - cum[i - 1])))
	for i in range(n - 2, -1, -1):
		v[i] = minf(v[i], sqrt(v[i + 1] * v[i + 1] + 2.0 * acc * (cum[i + 1] - cum[i])))
	var tt := PackedFloat32Array([0.0])
	for i in range(1, n):
		tt.append(tt[i - 1] + 2.0 * (cum[i] - cum[i - 1]) / maxf(v[i] + v[i - 1], 0.3))
	tr["tt"] = tt
	tr["vv"] = v
	tr["i0"] = i0


## (A profiled track) the time it's at `s` m along, and where it is `t` s in (PAUSE not counted).
static func _t_at(tr: Dictionary, s: float) -> float:
	var cum: PackedFloat32Array = tr["cum"]
	var tt: PackedFloat32Array = tr["tt"]
	var i := SeaRoutes.seg(cum, s)
	var f := clampf((s - cum[i]) / maxf(cum[i + 1] - cum[i], 1e-6), 0.0, 1.0)
	return lerpf(tt[i], tt[i + 1], f)


static func _s_at(tr: Dictionary, t: float) -> float:
	var cum: PackedFloat32Array = tr["cum"]
	var tt: PackedFloat32Array = tr["tt"]
	var lo := 0
	var hi := tt.size() - 1
	if t <= 0.0:
		return 0.0
	if t >= tt[hi]:
		return cum[hi]
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if tt[mid] <= t:
			lo = mid
		else:
			hi = mid
	var f := clampf((t - tt[lo]) / maxf(tt[hi] - tt[lo], 1e-6), 0.0, 1.0)
	return lerpf(cum[lo], cum[hi], f)


## A line made before its kind's speeds were (FMT older, or none): its crossings timed again by the speed profile -
## its clock's phase set so that where it is in its round now (moored: the same wait left; under way: as far through
## its crossing) carries on. (CosmosSea: lines out of your sight, or moored.)
static func retime(ln: Dictionary, shape_radius: float, t: float) -> void:
	if int(ln.get("fmt", 0)) == FMT:
		return
	var old := phase_at(ln, t)
	var K: Dictionary = KINDS.get(str(ln["kind"]), KINDS["merchant"])
	ln["cruise"] = K["cruise"]
	var times: Array = []
	var trip: Array = []
	for tr: Dictionary in ln["tracks"]:
		_profile(tr, K, shape_radius)
		var tt := leg_times(tr, float(K["cruise"]))
		times.append(tt)
		trip.append(tt[0] + tt[1] + tt[2] + tt[3])
	var ot: Array = ln["trip"]
	ln["times"] = times
	ln["trip"] = trip
	ln["cycle"] = float(ln["stay"]) * 2.0 + float(trip[0]) + float(trip[1])
	ln["fmt"] = FMT
	var stay := float(ln["stay"])
	var k := int(old[0])
	var into := float(old[1])
	var tau := 0.0
	match k:
		0: tau = into
		1: tau = stay + into / maxf(float(ot[0]), 1.0) * float(trip[0])
		2: tau = stay + float(trip[0]) + into
		_: tau = stay * 2.0 + float(trip[0]) + into / maxf(float(ot[1]), 1.0) * float(trip[1])
	var cyc := float(ln["cycle"])
	ln["phase"] = fposmod(tau - t, cyc)


## A fishing boat made before its kind's speeds were: timed again (its way out and home at its new cruise), its phase
## carrying on.
static func retime_boat(bt: Dictionary, t: float) -> void:
	if int(bt.get("fmt", 0)) == FMT:
		return
	var K: Dictionary = KINDS["fisher"]
	var stay := float(bt["stay"])
	var fish := float(bt["fish"])
	var old_trip := float(bt["trip"])
	var cyc0 := stay + old_trip * 2.0 + fish
	var tau := fposmod(t + float(bt["phase"]), cyc0)
	var trip := float((bt["track"] as Dictionary)["length"]) / float(K["cruise"]) * 1.5 + 4.0
	var nt := tau
	if tau >= stay:
		var x := tau - stay
		if x < old_trip:
			nt = stay + x / old_trip * trip
		elif x < old_trip + fish:
			nt = stay + trip + (x - old_trip)
		else:
			nt = stay + trip + fish + (x - old_trip - fish) / old_trip * trip
	bt["cruise"] = K["cruise"]
	bt["trip"] = trip
	bt["fmt"] = FMT
	bt["phase"] = fposmod(nt - t, stay + trip * 2.0 + fish)


## How long each leg of a crossing takes (s): astern out of the berth (from rest to rest),
## ahead out to the mouth (from rest to its cruising speed), the sea, in (slowing to rest).
static func leg_times(tr: Dictionary, cruise: float) -> Array:
	if tr.has("tt"):
		var mk0: Array = tr["marks"]
		var tt: PackedFloat32Array = tr["tt"]
		var T0 := tt[int(tr["i0"])]
		var t1 := _t_at(tr, float(mk0[1]))
		var t2 := _t_at(tr, float(mk0[2]))
		return [T0 + PAUSE, maxf(t1 - T0, 0.01), maxf(t2 - t1, 0.01), maxf(tt[tt.size() - 1] - t2, 0.01)]
	var mk: Array = tr["marks"]
	var L := float(tr["length"])
	return [1.5 * float(mk[0]) / V_MAN + 3.0, 2.0 * (float(mk[1]) - float(mk[0])) / cruise, (float(mk[2]) - float(mk[1])) / cruise, 2.0 * (L - float(mk[2])) / cruise]


## How far along its track a ship is `t` s into a crossing.
static func along(tr: Dictionary, times: Array, t: float) -> float:
	if tr.has("tt"):
		var T0 := float(times[0]) - PAUSE
		if t < T0:
			return _s_at(tr, t)
		if t < T0 + PAUSE:
			return float((tr["marks"] as Array)[0])
		return _s_at(tr, t - PAUSE)
	var mk: Array = tr["marks"]
	var L := float(tr["length"])
	var t0 := float(times[0])
	if t < t0:
		var u := clampf(t / (t0 - 3.0), 0.0, 1.0)
		return float(mk[0]) * u * u * (3.0 - 2.0 * u)
	t -= t0
	if t < float(times[1]):
		var u := t / float(times[1])
		return float(mk[0]) + (float(mk[1]) - float(mk[0])) * u * u
	t -= float(times[1])
	if t < float(times[2]):
		return float(mk[1]) + (float(mk[2]) - float(mk[1])) * t / float(times[2])
	t -= float(times[2])
	var u := clampf(t / float(times[3]), 0.0, 1.0)
	return float(mk[2]) + (L - float(mk[2])) * (1.0 - (1.0 - u) * (1.0 - u))


## Where on its round a ship is at time `t` (its clock `late` s behind): [phase (0 moored at
## a, 1 a to b, 2 moored at b, 3 b to a), s into it, s left of it, the round's number].
static func phase_at(ln: Dictionary, t: float, late := 0.0) -> Array:
	var cyc := float(ln["cycle"])
	var x := t + float(ln["phase"]) - late
	var n := floori(x / cyc)
	var tau := x - n * cyc
	var stay := float(ln["stay"])
	var trip: Array = ln["trip"]
	var ends := [stay, stay + float(trip[0]), stay * 2.0 + float(trip[0]), cyc]
	var from := 0.0
	for k in 4:
		if tau < float(ends[k]) or k == 3:
			return [k, tau - from, float(ends[k]) - tau, n]
		from = float(ends[k])
	return [0, 0.0, stay, n]


## A ship at time `t`: {moored, port (where it lies, or is bound), from (where it sailed
## from), dir (unit: where it is), fwd (its bow's way: planet-local, unit, along the
## water), speed (m/s over the water; astern: negative), into (s into this stay or
## crossing), left (s of it left), leg (0 moored, 1 astern, 2 out, 3 the sea, 4 in), k (the crossing's number)}.
static func state(ln: Dictionary, t: float, late := 0.0) -> Dictionary:
	var ph := phase_at(ln, t, late)
	var k := int(ph[0])
	var a := int(ln["a"])
	var b := int(ln["b"])
	if k == 0 or k == 2:
		var tr: Dictionary = ln["tracks"][1 if k == 0 else 0]   # (where the crossing that brought it ended)
		var pts: PackedVector3Array = tr["pts"]
		var hull: PackedVector3Array = tr["hull"]
		return {"moored": true, "port": a if k == 0 else b, "from": b if k == 0 else a, "dir": pts[pts.size() - 1], "fwd": hull[hull.size() - 1],
			"speed": 0.0, "into": ph[1], "left": ph[2], "leg": 0, "k": int(ph[3]) * 2 + (0 if k == 0 else 1)}
	var di := 0 if k == 1 else 1
	var tr: Dictionary = ln["tracks"][di]
	var times: Array = ln["times"][di]
	var s := along(tr, times, float(ph[1]))
	var s2 := along(tr, times, float(ph[1]) + 0.25)
	var cum: PackedFloat32Array = tr["cum"]
	var i := SeaRoutes.seg(cum, s)
	var f := clampf((s - cum[i]) / maxf(cum[i + 1] - cum[i], 1e-6), 0.0, 1.0)
	var pts: PackedVector3Array = tr["pts"]
	var hull: PackedVector3Array = tr["hull"]
	var d := pts[i].lerp(pts[i + 1], f).normalized()
	var fw := hull[i].lerp(hull[i + 1], f)
	fw = (fw - d * fw.dot(d)).normalized()
	var mk: Array = tr["marks"]
	var leg := 1 if s < float(mk[0]) - 0.01 and float(ph[1]) < float(times[0]) else (2 if s < float(mk[1]) else (3 if s < float(mk[2]) else 4))
	var sp := (s2 - s) / 0.25
	return {"moored": false, "port": b if di == 0 else a, "from": a if di == 0 else b, "dir": d, "fwd": fw, "speed": -sp if leg == 1 else sp,
		"into": ph[1], "left": ph[2], "leg": leg, "s": s, "k": int(ph[3]) * 2 + di}


## When a ship next casts off from harbour `port` (one of its two), at or after `t`.
static func next_sailing(ln: Dictionary, port: int, t: float, late := 0.0) -> float:
	var ph := phase_at(ln, t, late)
	var k := int(ph[0])
	var mine := 0 if port == int(ln["a"]) else 2
	var left := float(ph[2])
	var stay := float(ln["stay"])
	var trip: Array = ln["trip"]
	var durs := [stay, float(trip[0]), stay, float(trip[1])]
	if k == mine:
		return t + left
	var at := t + left
	var j := (k + 1) % 4
	while j != mine:
		at += float(durs[j])
		j = (j + 1) % 4
	return at + stay


## What a ship does between `t0` and `t1` (t0 < the event <= t1), in order: [time, "depart" or "arrive", harbour, the crossing's number].
static func events(ln: Dictionary, t0: float, t1: float, late := 0.0) -> Array:
	var out: Array = []
	var t := t0
	var guard := 0
	while guard < 64:
		guard += 1
		var ph := phase_at(ln, t, late)
		var at := t + float(ph[2])
		if at > t1:
			break
		var k := int(ph[0])
		var n := int(ph[3])
		match k:
			0: out.append([at, "depart", int(ln["a"]), n * 2])
			1: out.append([at, "arrive", int(ln["b"]), n * 2])
			2: out.append([at, "depart", int(ln["b"]), n * 2 + 1])
			3: out.append([at, "arrive", int(ln["a"]), n * 2 + 1])
		t = at + 0.001
	return out


## The fare of a passage on `ln` (drachmas): by how far it is, a ferry's dearer.
static func fare(ln: Dictionary) -> int:
	var km := float((ln["tracks"][0] as Dictionary)["length"]) / 1000.0
	return roundi(8.0 + 5.0 * km) if str(ln["kind"]) == "ferry" else roundi(5.0 + 3.0 * km)


# --- Goods -----------------------------------------------------------------------------

## A ship loaded at a town: of what it makes (`makes`), what it has most of over what the
## other town has (`here`, `there`: their stocks, good -> how much) - up to LOT of each,
## `hold` in all, never below RESERVE. Taken out of `here`; what was loaded.
static func load(here: Dictionary, there: Dictionary, makes: Array, hold: int) -> Dictionary:
	var cargo := {}
	var goods: Array = makes.duplicate()
	goods.sort_custom(func(a, b): return float(here.get(a, 0.0)) - float(there.get(a, 0.0)) > float(here.get(b, 0.0)) - float(there.get(b, 0.0)))
	var room := hold
	for good in goods:
		if room <= 0:
			break
		var have := float(here.get(good, 0.0))
		if have - float(there.get(good, 0.0)) < WANT:
			continue
		var n := mini(mini(int(have - RESERVE), LOT), room)
		if n <= 0:
			continue
		here[good] = have - n
		cargo[good] = n
		room -= n
	return cargo


## Its load into a town's stock (`cargo` emptied).
static func unload(cargo: Dictionary, there: Dictionary) -> void:
	for good in cargo:
		there[good] = float(there.get(good, 0.0)) + float(cargo[good])
	cargo.clear()


# --- Fishing boats ---------------------------------------------------------------------

## A harbour's fishing boats (worker-safe): each {id, port, kind "fisher", empire, name, seed,
## len, beam, track {pts, hull, cum, length} (from its mooring out to its grounds), cycle,
## phase} - only those whose way out is all water.
static func boats(shape: PlanetShape, ports: Array) -> Array:
	var out: Array = []
	var R := shape.radius
	for pi in ports.size():
		var p: Dictionary = ports[pi]
		var P := SeaPorts.plan(p)
		var head := float(P["head"])
		var moor: Array = P["boats"]
		for bi in moor.size():
			var at: Vector3 = moor[bi][0]
			var sg := 1.0 if at.x >= 0.0 else -1.0
			var seed := absi(hash("%s|boat%d" % [str(p["name"]), bi]))
			var gz := head + 70.0 + float(seed % 60)
			var way: Array = [Vector2(at.x, at.z), Vector2(at.x + sg * 3.0, at.z + 14.0), Vector2(sg * (float(P["hw"]) - 4.0), FRONT + 34.0),
				Vector2(sg * (float(P["hw"]) + 2.0), head * 0.5 + FRONT * 0.5 + 10.0), Vector2(sg * 46.0, head + 16.0), Vector2(sg * 40.0, gz)]
			var pts := PackedVector3Array()
			for q: Vector2 in way:
				pts.append(SeaPorts.to_world(p, R, Vector3(q.x, 0, q.y)).normalized())
			pts = SeaRoutes.resample(SeaRoutes.smooth(pts, 2), R, 5.0)
			var wet := true
			for d in pts:
				if shape.raw_height(d) > -0.9:
					wet = false
					break
			if not wet:
				continue
			var hull := PackedVector3Array()
			var cum := PackedFloat32Array()
			var L := 0.0
			for i in pts.size():
				var t := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
				hull.append((t - pts[i] * t.dot(pts[i])).normalized())
				if i > 0:
					L += pts[i - 1].distance_to(pts[i]) * R
				cum.append(L)
			var K: Dictionary = KINDS["fisher"]
			var trip := L / float(K["cruise"]) * 1.5 + 4.0
			out.append({"id": "p%db%d" % [pi, bi], "port": pi, "kind": "fisher", "empire": str(p["empire"]), "seed": seed,
				"name": "%s's boat" % str(People.GIVEN[seed % People.GIVEN.size()]), "len": K["len"], "beam": K["beam"], "cruise": K["cruise"],
				"track": {"pts": pts, "hull": hull, "cum": cum, "length": L}, "trip": trip, "stay": float(K["stay"]) + float(seed % 90),
				"fish": 200.0 + float(seed % 120), "phase": float(seed % 7919), "fmt": FMT})
	return out


const FRONT := SeaPorts.FRONT_Z


## A fishing boat at time `t` (as state): moored at its quay, on its way out, drifting on its grounds, coming home.
static func boat_state(bt: Dictionary, t: float) -> Dictionary:
	var stay := float(bt["stay"])
	var trip := float(bt["trip"])
	var fish := float(bt["fish"])
	var cyc := stay + trip * 2.0 + fish
	var tau := fposmod(t + float(bt["phase"]), cyc)
	var tr: Dictionary = bt["track"]
	var L := float(tr["length"])
	var pts: PackedVector3Array = tr["pts"]
	var hull: PackedVector3Array = tr["hull"]
	var s := 0.0
	var back := false
	var leg := 0
	if tau < stay:
		return {"moored": true, "port": int(bt["port"]), "dir": pts[0], "fwd": hull[0], "speed": 0.0, "into": tau, "left": stay - tau, "leg": 0}
	tau -= stay
	if tau < trip:
		var u := tau / trip
		s = L * u * u * (3.0 - 2.0 * u)
		leg = 3
	elif tau < trip + fish:
		s = L
		leg = 5   # (on its grounds: drifting, its sail down)
	else:
		var u := (tau - trip - fish) / trip
		s = L * (1.0 - u * u * (3.0 - 2.0 * u))
		back = true
		leg = 3
	var cum: PackedFloat32Array = tr["cum"]
	var i := SeaRoutes.seg(cum, s)
	var f := clampf((s - cum[i]) / maxf(cum[i + 1] - cum[i], 1e-6), 0.0, 1.0)
	var d := pts[i].lerp(pts[i + 1], f).normalized()
	var fw := hull[i].lerp(hull[i + 1], f)
	fw = (fw - d * fw.dot(d)).normalized()
	var sp := 0.0
	if leg == 3:
		var u2 := (tau if not back else tau - trip - fish) / trip
		sp = L * 6.0 * u2 * (1.0 - u2) / trip
	# (home again it comes in bow first and lies as it went out: turned round at its quay while it's moored)
	var turn := smoothstep(0.0, 0.25, (tau - trip - fish) / trip) if back else 0.0
	if back:
		fw = fw.rotated(d, PI * turn)
	return {"moored": false, "port": int(bt["port"]), "dir": d, "fwd": fw, "speed": sp, "into": tau, "left": 0.0, "leg": leg}
