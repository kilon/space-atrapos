class_name TownCanal
extends RefCounted
## Minoa's canals (TownPlaces; CosmosTown's builder draws them into the town's one mesh):
## stone-lined channels of still water down the middle of some of its streets - a city's
## in the ring of streets round the palace (its streets 11 m wide, the water 6.8 m: two
## river boats pass), a village's a single narrow channel down its main street. A city's
## ring is one loop of water: at each crossing the street goes over on a vault (its deck a
## slab over the water, the boats under it); on a world with rivers (PlanetWater) the ring
## opens west along its northern street, out past the town's edge to the river's cut that
## PlanetWater digs on to the nearest river (TownPlaces.ground: the outlet's dug ground) - the
## river boats (river_traffic.gd) come in by it, round the ring and moor at its quays
## (`berth`: beside each ring stretch's steps - a step level with a boat's deck, stepped onto it; you ride them:
## river_boats.gd). A village's channel ends in culverts. Each
## stretch: its walls of dressed stone down to its bed, a coping and a low parapet along its
## quays (gaps where steps go down to the water), an arched stone footbridge over its middle
## high enough for the boats (braziers at its ends), small boats moored along it, mooring
## posts, water lilies.
##   TownCanal.plan(kind, emp, seed, river)   # [{ax, c, a0, a1, w, hw, r, outer, water, open, outlet, bridges, steps, boats, posts, lilies, ways, haunts, berth}]
##   TownCanal.vaults(canals)                 # [{c, r, arms, hw, water}] - the crossings over the water
##   TownCanal.build(b, cn, kind, emp, cold)  # (the builder's) -> the lamps it lit
##   TownCanal.build_vault(b, v, emp, cold)
## The ground under it is dug out (TownPlaces.ground - PlanetShape's flats): its bed, its
## walls and the quays are the town's solids - you can step off a quay into the water and
## wade (the bed under the water), up a flight of steps out of it, or over a bridge; a cold
## world's canals are frozen (walked on). The people go over the bridges (CosmosTown.route).

const WALL := 0.3               # m: its walls' thickness
const QUAY := 0.075             # the streets' paving (its quays)
const WATER_Y := TownPlaces.WATER_Y
const BED_Y := TownPlaces.BED_Y
const RAISE := 0.8              # m: a parapet's height (canal_parapet x)
const FLIGHT := 16              # steps down to the water (its bed 5.2 m under the quays: TownPlaces.HEADROOM) - a river boat's berth beside them
const RUN := 0.5                # m: a step's tread
const CITY_HW := 4.0            # m: a city's canals' half width (8 m of water: two hover barges pass, alongside its steps and moored boats - its quays 1.2 m)
const VILLAGE_HW := 0.95        # ...a village's channel's
const DECK := 0.32              # m: a vault's deck (the street over a crossing): the boats pass under it (TownPlaces.SOFFIT_Y)
const LINTEL := 0.08            # m: the pale lintel band under a vault's deck over each opening
const TURN_R := CITY_HW         # m: a barge's way round a corner's basin (vaults: `basin`) - an arc this far from its inner corner (the canals' middles)
const OUT_END := 168.0          # m: a city's outlet runs west to x = -OUT_END (its level ground's edge: 175)
const OUT_CUT := 250.0          # m: ...and the river's cut on straight to x = -OUT_CUT before it follows the land (PlanetWater)
const CUT_DEPTH := 1.0          # m: the cut's water (a canal's: its bed 1 m under its water)
const BERTH := 11.5             # m of water a river boat's berth wants (alongside its stretch's steps)
const BERTH_STEP := 9           # the step level with a moored boat's deck (1.15 m over the water: stepped onto from it): the boat's middle beside it
const STEP_W := 0.95            # m: a city's steps out from the wall into the water
const FLOOR_V := 4              # their make (4: the town's jars with insides; 3: 8 m wide, basins at the corners, parapets never stepped onto; 2: deep enough for the hover barges and their people under the vaults, the vaults' decks solid): a town built before is made again in place (CosmosTown.remake)


## Along `a`, across `c` (the canal's own) in the town's frame at height y.
static func at(cn: Dictionary, a: float, c: float, y := 0.0) -> Vector3:
	return Vector3(a, y, c) if int(cn["ax"]) == 0 else Vector3(c, y, a)


static func rect(cn: Dictionary, a0: float, c0: float, a1: float, c1: float) -> Rect2:
	var p := at(cn, minf(a0, a1), minf(c0, c1))
	var q := at(cn, maxf(a0, a1), maxf(c0, c1))
	return Rect2(p.x, p.z, q.x - p.x, q.z - p.z)


## A city's outlet: the street (z) it runs west along - the ring's northern - or NAN (not a Minoan city).
static func out_z(kind: String, emp: String) -> float:
	if kind != "city" or emp != "minoa":
		return NAN
	var L := TownStreets.lines(kind, emp)
	return float((L["z"] as Array).filter(func(l): return float(l[0]) > 0.1)[0][0])


## The canals of a town of this kind, empire and seed (none but Minoa's); `river`: its world has rivers - a city's
## outlet out to them.
static func plan(kind: String, emp: String, seed: int, river := false) -> Array:
	if emp != "minoa":
		return []
	var L := TownStreets.lines(kind, emp)
	var H: float = CosmosTown.layout(kind)["half"]
	var segs: Array = []   # [ax (0: runs along x), its line's position, its width, from, to (the crossings' lines: [pos, w]), open at from, open at to, outlet]
	if kind == "city":
		var rx: Array = (L["x"] as Array).filter(func(l): return float(l[0]) > 0.1)[0]
		var rz: Array = (L["z"] as Array).filter(func(l): return float(l[0]) > 0.1)[0]
		var zc: Array = (L["z"] as Array).filter(func(l): return absf(float(l[0])) <= float(rz[0]) + 0.1)
		var xc: Array = (L["x"] as Array).filter(func(l): return absf(float(l[0])) <= float(rx[0]) + 0.1)
		for sd: float in [-1.0, 1.0]:
			for i in zc.size() - 1:   # (the ring's sides along z: x = +-rx - one loop of water, under the crossings' vaults)
				segs.append([1, sd * float(rx[0]), float(rx[1]), zc[i], zc[i + 1], true, true, false])
			for i in xc.size() - 1:   # (along x: z = +-rz)
				segs.append([0, sd * float(rz[0]), float(rz[1]), xc[i], xc[i + 1], true, true, false])
		if river:   # (its outlet: west along the northern street from the ring's corner, out past the town's edge)
			var xo: Array = (L["x"] as Array).filter(func(l): return float(l[0]) <= -float(rx[0]) + 0.1)
			segs.append([0, float(rz[0]), float(rz[1]), [-OUT_END, 0.0], xo[0], true, true, true])
			for i in xo.size() - 1:
				segs.append([0, float(rz[0]), float(rz[1]), xo[i], xo[i + 1], true, true, true])
	else:
		# A village's: down its main street (along x, z = 0) - west or east of the middle crossing, by the seed.
		var main: Array = (L["z"] as Array).filter(func(l): return absf(float(l[0])) < 0.1)
		var xs: Array = L["x"]
		if main.is_empty() or xs.size() < 2 or float(main[0][1]) < 5.5:
			return []
		var mid := 0
		for i in xs.size():
			if absf(float(xs[i][0])) < 0.1:
				mid = i
		var east := TownPlaces.roll(seed, 31) < 0.5
		var i0 := mid if east else mid - 1
		if i0 < 0 or i0 + 1 >= xs.size():
			return []
		segs.append([0, 0.0, float(main[0][1]), xs[i0], xs[i0 + 1], false, false, false])
	var out: Array = []
	var k := 0
	var city := kind == "city"
	for s: Array in segs:
		k += 1
		var cn := {"ax": int(s[0]), "c": float(s[1]), "w": float(s[2]), "city": city, "open": [bool(s[5]), bool(s[6])], "outlet": bool(s[7]),
			"x0": s[3], "x1": s[4]}
		var a0 := float(s[3][0]) + float(s[3][1]) * 0.5
		var a1 := float(s[4][0]) - float(s[4][1]) * 0.5
		if a1 - a0 < 12.0:
			continue
		var hw := CITY_HW if city else VILLAGE_HW
		hw = minf(hw, float(s[2]) * 0.5 - WALL - 1.2)   # (a quay a metre and more wide either side)
		var c := float(s[1])
		cn["a0"] = a0
		cn["a1"] = a1
		cn["hw"] = hw
		cn["r"] = rect(cn, a0, c - float(s[2]) * 0.5, a1, c + float(s[2]) * 0.5)
		cn["outer"] = rect(cn, a0, c - hw - WALL, a1, c + hw + WALL)
		cn["water"] = rect(cn, a0 + (0.0 if s[5] else WALL), c - hw, a1 - (0.0 if s[6] else WALL), c + hw)
		var in0 := maxf(a0, -H)   # (the part in the town: an outlet's runs on past its edge)
		var len := a1 - in0
		var inner := -signf(c) if city else (-1.0 if TownPlaces.roll(seed, 42, k) < 0.5 else 1.0)   # (a city's: toward the palace - its berths on the other)
		# Its bridge: about the middle of its part in the town.
		var bm := (in0 + a1) * 0.5 + (TownPlaces.roll(seed, 41, k) - 0.5) * len * 0.2
		cn["bridges"] = [bm]
		var bw := 2.6 if city else 1.8
		# Its steps down to the water: a flight against its inner wall, between an end and the bridge (where there's room).
		var side := inner
		var flen := RUN * FLIGHT
		var spans: Array = [[in0 + 0.8, bm - bw * 0.5 - flen - 0.6], [bm + bw * 0.5 + 0.6, a1 - flen - 0.8]]
		if TownPlaces.roll(seed, 44, k) >= 0.5:
			spans.reverse()
		var sa := in0 + 0.8
		for sp: Array in spans:
			if float(sp[1]) >= float(sp[0]):
				sa = lerpf(float(sp[0]), float(sp[1]), TownPlaces.roll(seed, 43, k))
				break
		cn["steps"] = [[sa, side, RUN]]
		# A river boat's berth (a city's ring): alongside its steps (on the inner wall), its deck level with one of them.
		cn["berth"] = []
		var bu := sa + RUN * (BERTH_STEP + 0.5)
		if city and not cn["outlet"]:
			bu = clampf(bu, in0 + WALL + BERTH * 0.5, a1 - WALL - BERTH * 0.5)
			if a1 - in0 - WALL * 2.0 >= BERTH and absf(bu - (sa + RUN * (BERTH_STEP + 0.5))) < RUN * 2.5:
				cn["berth"] = [bu, side]
		var bspan: Array = [bu - BERTH * 0.5 - 0.4, bu + BERTH * 0.5 + 0.4] if not (cn["berth"] as Array).is_empty() else [INF, -INF]
		# Its small boats, moored along the inner wall (clear of the bridge, the steps and the berth); posts by them; lilies.
		var boats: Array = []
		var posts: Array = []
		var lilies: Array = []
		var bl := 4.4 if city else 2.8
		var nb := (1 + int(TownPlaces.roll(seed, 45, k) * 2.0)) if city else 1
		var tries := 0
		while boats.size() < nb and tries < 12:
			tries += 1
			var u := lerpf(in0 + WALL + bl * 0.5 + 0.6, a1 - WALL - bl * 0.5 - 0.6, TownPlaces.roll(seed, 46, k, tries))
			var bs := inner if city else (-1.0 if TownPlaces.roll(seed, 47, k, tries) < 0.5 else 1.0)
			if absf(u - bm) < bw * 0.5 + bl * 0.5 + 0.8:
				continue
			if bs == side and u + bl * 0.5 > sa - 0.6 and u - bl * 0.5 < sa + flen + 0.6:
				continue
			if bs == side and u + bl * 0.5 > float(bspan[0]) and u - bl * 0.5 < float(bspan[1]):
				continue
			if boats.any(func(o: Array): return float(o[1]) == bs and absf(float(o[0]) - u) < bl + 0.8):
				continue
			boats.append([u, bs, bl, TownPlaces.roll(seed, 48, k, tries)])
			posts.append([u - bl * 0.32, bs])
			posts.append([u + bl * 0.32, bs])
		if not (cn["berth"] as Array).is_empty():   # (its posts: fore and aft of it on the quay)
			posts.append([bu - BERTH * 0.42, side])
			posts.append([bu + BERTH * 0.42, side])
		var nl := 5 + int(TownPlaces.roll(seed, 49, k) * 5.0)
		for i in nl:
			var u := lerpf(in0 + 1.0, a1 - 1.0, TownPlaces.roll(seed, 50, k, i))
			if absf(u - bm) < bw * 0.5 + 0.6 or boats.any(func(o: Array): return absf(float(o[0]) - u) < float(o[2]) * 0.5 + 0.3):
				continue
			if city and u > float(bspan[0]) and u < float(bspan[1]):
				continue   # (the berth's water clear)
			var vs := inner if city else (-1.0 if TownPlaces.roll(seed, 52, k, i) < 0.5 else 1.0)   # (a city's by its inner wall: the boats' way clear)
			var v := (hw - 0.35 - 0.3 * TownPlaces.roll(seed, 51, k, i)) * vs
			lilies.append([u, v, 0.5 + TownPlaces.roll(seed, 53, k, i)])
		cn["boats"] = boats
		cn["posts"] = posts
		cn["lilies"] = lilies
		# The ways over it (for the people's routes - CosmosTown.route): each bridge end to end, and at each end the
		# crossing (paved - over a vault, or the water under it in a culvert), quay to quay - not past the town's edge.
		var reach := hw + WALL + _ramp(cn) + 0.8
		var ways: Array = []
		for m: float in cn["bridges"]:
			ways.append([at(cn, m, c - reach), at(cn, m, c + reach)])
		if a0 > -H:
			ways.append([at(cn, a0 - 1.8, c - hw - 1.2), at(cn, a0 - 1.8, c + hw + 1.2)])
		ways.append([at(cn, a1 + 1.8, c - hw - 1.2), at(cn, a1 + 1.8, c + hw + 1.2)])
		cn["ways"] = ways
		# Where people stop: at the parapet looking at the water, on the bridge looking down the canal.
		var haunts: Array = []
		for i in 3:
			var u := lerpf(in0 + 3.0, a1 - 3.0, (i + 0.5) / 3.0)
			if absf(u - bm) < bw:
				continue
			var sd := -1.0 if i % 2 == 0 else 1.0
			haunts.append([at(cn, u, c + sd * (hw + WALL + 0.55)), at(cn, u, c), 0, at(cn, u, c + sd * (hw + WALL + 0.55))])
		haunts.append([at(cn, bm, c), at(cn, a1, c), 0, at(cn, bm, c)])
		cn["haunts"] = haunts
		out.append(cn)
	return out


## The crossings over a city's water (its canals' open ends: the ring's corners, where an avenue crosses it, the
## outlet's): each {c (its middle, town-local x z), r (the crossing: the street over it - a vault's deck), arms (unit
## Vector2s: the ways the water runs out of it), hw, water [Rect2...], basin (the water turns there - a ring's corner,
## the outlet's: under the whole crossing, its walls at its edges - a barge LEN long turns in it on TURN_R round the
## inner corner)}.
static func vaults(canals: Array) -> Array:
	var by := {}
	for cn: Dictionary in canals:
		for e in 2:
			if not bool(cn["open"][e]):
				continue
			var xl: Array = cn["x0"] if e == 0 else cn["x1"]
			if float(xl[1]) <= 0.0:
				continue   # (the outlet's far end: open to the river's cut)
			var ax := int(cn["ax"])
			var ctr := Vector2(float(xl[0]), float(cn["c"])) if ax == 0 else Vector2(float(cn["c"]), float(xl[0]))
			var wx := float(xl[1]) if ax == 0 else float(cn["w"])
			var wz := float(cn["w"]) if ax == 0 else float(xl[1])
			var key := "%d|%d" % [roundi(ctr.x), roundi(ctr.y)]
			if not by.has(key):
				by[key] = {"c": ctr, "r": Rect2(ctr.x - wx * 0.5, ctr.y - wz * 0.5, wx, wz), "arms": [], "hw": float(cn["hw"])}
			var arm := Vector2(1, 0) if ax == 0 else Vector2(0, 1)
			(by[key]["arms"] as Array).append(arm if e == 0 else -arm)
	var out: Array = []
	for key in by:
		var v: Dictionary = by[key]
		var ctr: Vector2 = v["c"]
		var hw: float = v["hw"]
		var r: Rect2 = v["r"]
		var wat: Array = [Rect2(ctr.x - hw, ctr.y - hw, hw * 2.0, hw * 2.0)]
		var arms: Array = v["arms"]
		v["basin"] = arms.any(func(a: Vector2): return arms.any(func(b: Vector2): return absf(a.dot(b)) < 0.1))
		if v["basin"]:   # (the whole crossing's - its walls at its edges, open to its arms)
			var bw: Array = [r.grow(-WALL)]
			for a: Vector2 in arms:
				var half := r.size.x * 0.5 if a.x != 0.0 else r.size.y * 0.5
				bw.append(_vrect(ctr, a, half - WALL - 0.01, half, -hw, hw))
			v["water"] = bw
			out.append(v)
			continue
		for a: Vector2 in v["arms"]:
			var half := r.size.x * 0.5 if a.x != 0.0 else r.size.y * 0.5
			if half <= hw:
				continue
			if a.x != 0.0:
				wat.append(Rect2(minf(ctr.x + a.x * hw, ctr.x + a.x * half), ctr.y - hw, half - hw, hw * 2.0))
			else:
				wat.append(Rect2(ctr.x - hw, minf(ctr.y + a.y * hw, ctr.y + a.y * half), hw * 2.0, half - hw))
		v["water"] = wat
		out.append(v)
	return out


## What's stood on in and over a town's canals (town-local Rect2s): `pits` - their water, the stretches' and under the
## crossings' vaults (down in it: its bed, its steps - never the dug ground under them), `decks` - the streets carried
## over the water on the vaults (their decks, at the quays' paving).
static func floors(canals: Array) -> Dictionary:
	var pits: Array = []
	var decks: Array = []
	for cn: Dictionary in canals:
		pits.append(cn["water"])
	for v: Dictionary in vaults(canals):
		decks.append(v["r"])
		for w: Rect2 in v["water"]:
			var q := w.intersection(v["r"])
			if q.size.x > 0.01 and q.size.y > 0.01:
				pits.append(q)
	return {"pits": pits, "decks": decks}


## The ways along it for boats `beam` m wide (barges under way), off its middle (m, its `c`): [the outer - clear of its
## wall by OUT_CLEAR, the far side from its steps and moored boats; the inner - beside the outer one, a gap between]:
## two pass there. One alone keeps to its middle (0).
const OUT_CLEAR := 0.3
static func lanes(cn: Dictionary, beam: float) -> Array:
	var side := float((cn["steps"] as Array)[0][1]) if not (cn["steps"] as Array).is_empty() else 1.0   # (its steps' side: its moored boats' too)
	var outer := -side * (float(cn["hw"]) - OUT_CLEAR - beam * 0.5)
	return [outer, outer + side * (beam + OUT_CLEAR)]


## A vault's deck as a solid (town-local `r`: vaults()' rect): the street over the water, DECK thick at the paving.
static func deck_solid(r: Rect2) -> AABB:
	return AABB(Vector3(r.position.x, QUAY - DECK, r.position.y), Vector3(r.size.x, DECK, r.size.y))


## Half the way its bridge's ramps run out over the quays.
## Where its bridges are walked onto: points at each ramp's foot, on the quay (kept clear - no lamp post in the way).
static func approaches(cn: Dictionary) -> Array:
	var out: Array = []
	var reach: float = float(cn["hw"]) + WALL + _ramp(cn) + 0.15
	for m: float in cn["bridges"]:
		for sd: float in [-1.0, 1.0]:
			for u: float in [-0.7, 0.0, 0.7]:
				out.append(at(cn, m + u, float(cn["c"]) + sd * reach))
	return out


static func _ramp(cn: Dictionary) -> float:
	return 1.0 if bool(cn["city"]) else 0.8   # (a city's: its foot on its quay - 1.2 m wide, the street's edge past it)


## How high its bridge's deck rises over the quays (a city's: a river boat under its arch - 3.3 m over the water).
static func _rise(cn: Dictionary) -> float:
	return 1.6 if bool(cn["city"]) else 0.6


## Its walls, bed, water, steps, bridge, boats, posts and lilies built into `b` (the town's builder). The lamps it lit.
static func build(b, cn: Dictionary, _kind: String, emp: String, cold: bool) -> Array:
	var lamps: Array = []
	var c: float = cn["c"]
	var hw: float = cn["hw"]
	var a0: float = cn["a0"]
	var a1: float = cn["a1"]
	var water: Rect2 = cn["water"]
	var id: String = b.begin("canals", at(cn, (a0 + a1) * 0.5, c))
	b._bid_free = false
	b.dress(at(cn, a0, c, 0.3))
	b.use(id)
	# Its walls, down to the bed (solid: the quays' edge, a wader's walls), the ends across it.
	var by := BED_Y - 0.15
	var stone: int = [CosmosTown.STONE, CosmosTown.PALE, CosmosTown.RED][clampi(int(b.pv("canal_wall_paint", 0)), 0, 2)]
	for sd: float in [-1.0, 1.0]:
		var r := rect(cn, a0, c + sd * hw, a1, c + sd * (hw + WALL))
		b.box(Vector3(r.position.x, by, r.position.y), Vector3(r.end.x, QUAY, r.end.y), stone, true, 2)
	for e: float in [a0, a1 - WALL]:
		if bool(cn["open"][0 if e == a0 else 1]):
			continue   # (open: the water runs on under a vault - or out to the river's cut)
		var r := rect(cn, e, c - hw, e + WALL, c + hw)
		b.box(Vector3(r.position.x, by, r.position.y), Vector3(r.end.x, QUAY, r.end.y), stone, true, 2)
		# (the culvert the water runs on through, under the crossing: a dark arch in the end wall, its voussoirs pale)
		var inward := 1.0 if e == a0 else -1.0
		var face := e + (WALL if e == a0 else 0.0) + inward * 0.01
		var n := at(cn, inward, 0.0).normalized()
		var ow := minf(hw * 0.72 * float(b.pv("canal_culvert", 1.0)), hw - 0.05)
		b.quad(at(cn, face, c - ow, BED_Y), at(cn, face, c + ow, BED_Y), at(cn, face, c + ow, WATER_Y + 0.42), at(cn, face, c - ow, WATER_Y + 0.42), n,
			Color(CosmosTown.DARK / 255.0, 0.2, 0.0))
		var arch := Color(CosmosTown.PALE / 255.0, 0.5, 0.0)
		b.quad(at(cn, face + inward * 0.01, c - ow - 0.14, WATER_Y + 0.42), at(cn, face + inward * 0.01, c + ow + 0.14, WATER_Y + 0.42),
			at(cn, face + inward * 0.01, c + ow + 0.14, WATER_Y + 0.62), at(cn, face + inward * 0.01, c - ow - 0.14, WATER_Y + 0.62), n, arch)
	# An outlet's quays past the town's edge (its paving ends there): a paved towpath each side, out to its end.
	var H: float = CosmosTown.layout("city" if bool(cn["city"]) else "village")["half"]
	if a0 < -H:
		for sd: float in [-1.0, 1.0]:
			var r := rect(cn, a0, c + sd * (hw + WALL), -H, c + sd * float(cn["w"]) * 0.5)
			b.box(Vector3(r.position.x, -0.3, r.position.y), Vector3(r.end.x, QUAY, r.end.y), CosmosTown.STONE, false, 2)
	# The quays: solid floors over the dug ground round it (the streets' paving drawn over them).
	for q: Rect2 in TownPlaces.cut((cn["water"] as Rect2).grow(TownPlaces.DIG_GROW + 0.2), [cn["outer"]]):
		b.solids.append(AABB(Vector3(q.position.x, -0.3, q.position.y), Vector3(q.size.x, 0.3 + QUAY, q.size.y)))
	# Its bed (stood on, wading) and the water over it - a cold world's frozen (stood on).
	TownPlaces.slab(b, water, by, BED_Y, CosmosTown.STONE, true, 2 | 4 | 8 | 16 | 32)
	TownPlaces.top(b, water, WATER_Y + float(b.pv("canal_water_level", 0.0)), CosmosTown.WATER, 0.9 if cold else 0.1)
	if cold:
		b.solids.append(AABB(Vector3(water.position.x, WATER_Y - 0.1, water.position.y), Vector3(water.size.x, 0.1, water.size.y)))
	# Its coping and the parapet along the quays (gaps over the steps).
	var ph := RAISE * float(b.pv("canal_parapet", 1.0))
	var gaps: Array = []
	for st: Array in cn["steps"]:
		gaps.append([float(st[0]) - 0.2, float(st[0]) + float(st[2]) * 1.6, float(st[1])])
	var bw := (2.6 if bool(cn["city"]) else 1.8) * float(b.pv("canal_bridge", 1.0))
	for m: float in cn["bridges"]:
		for sd: float in [-1.0, 1.0]:
			gaps.append([m - bw * 0.5, m + bw * 0.5, sd])
	b.sub(id, "parapets", at(cn, a0, c, QUAY))
	for sd: float in [-1.0, 1.0]:
		var spans: Array = [[a0, a1]]
		for g: Array in gaps:
			if float(g[2]) != sd:
				continue
			var nxt: Array = []
			for s: Array in spans:
				if float(g[1]) <= float(s[0]) or float(g[0]) >= float(s[1]):
					nxt.append(s)
					continue
				if float(g[0]) > float(s[0]):
					nxt.append([s[0], g[0]])
				if float(g[1]) < float(s[1]):
					nxt.append([g[1], s[1]])
			spans = nxt
		for s: Array in spans:
			if float(s[1]) - float(s[0]) < 0.2:
				continue
			var r := rect(cn, float(s[0]), c + sd * (hw - 0.04), float(s[1]), c + sd * (hw + WALL + 0.04))
			if ph > 0.05:
				var cp := minf(0.1 * float(b.pv("canal_coping", 1.0)), ph * 0.5)
				var co := 0.05 * float(b.pv("canal_coping_out", 1.0))
				b.box(Vector3(r.position.x, QUAY, r.position.y), Vector3(r.end.x, QUAY + ph - cp, r.end.y), stone, false, 2)
				if ph > 0.3:   # (solid to its coping's top: higher than a step - never stepped up onto, off it into the water)
					b.solids.append(AABB(Vector3(r.position.x, QUAY, r.position.y), Vector3(r.size.x, ph, r.size.y)))
				if cp > 0.005:
					b.box(Vector3(r.position.x - co, QUAY + ph - cp, r.position.y - co), Vector3(r.end.x + co, QUAY + ph, r.end.y + co), CosmosTown.PALE, false, 2)
			else:
				b.box(Vector3(r.position.x, QUAY, r.position.y), Vector3(r.end.x, QUAY + 0.09, r.end.y), CosmosTown.PALE, false, 2)
	# The steps down to the water: a flight against a wall, going down along it.
	var nst := 0
	for st: Array in cn["steps"]:
		nst += 1
		var sa: float = st[0]
		var sd: float = st[1]
		var run: float = st[2]
		b.sub(id, "steps%d" % nst, at(cn, sa, c + sd * hw, QUAY))
		for k in FLIGHT:
			var top := QUAY - (k + 1) * (QUAY - BED_Y) / (FLIGHT + 1)
			var r := rect(cn, sa + k * run, c + sd * (hw - minf(STEP_W * float(b.pv("canal_step_width", 1.0)), hw * 1.6)), sa + (k + 1) * run, c + sd * hw)
			b.box(Vector3(r.position.x, by, r.position.y), Vector3(r.end.x, top, r.end.y), stone, true, 2)
	# The bridge (and its braziers).
	var nbr := 0
	for m: float in cn["bridges"]:
		nbr += 1
		b.sub(id, "bridge%d" % nbr, at(cn, m, c, QUAY))
		_bridge(b, cn, m, bw, emp)
		for sd: float in [-1.0, 1.0]:   # (on the parapets' ends by it, a corner each side - the quays' walk by them left clear)
			var p := at(cn, m + sd * (bw * 0.5 + 0.45), c + sd * (hw + WALL * 0.5), QUAY + (ph if ph > 0.05 else 0.09))
			var fl := TownLamps.brazier(b, p, emp)
			lamps.append([fl, TownLamps.BRAZIER, fl + Vector3(0, 0.55, 0), p])
	# Its boats, moored.
	var nboat := 0
	var share := float(b.pv("canal_boats", 1.0))
	for bt: Array in cn["boats"]:
		nboat += 1
		if nboat > roundi((cn["boats"] as Array).size() * share):
			break
		var sd: float = bt[1]
		var bl: float = float(bt[2]) * float(b.pv("canal_boat_size", 1.0))
		var bcw := minf(bl * 0.26, hw - 0.15)
		var u: float = bt[0]
		b.sub(id, "boat%d" % nboat, at(cn, u, c + sd * (hw - bcw * 0.5 - 0.12), WATER_Y))
		boat(b, cn, u, c + sd * (hw - bcw * 0.5 - 0.12), bl, bcw, float(bt[3]), cold, int(b.pv("canal_boat_paint", 0)))
	# Mooring posts on the quays' edge.
	var np := 0
	var pshare := float(b.pv("canal_posts", 1.0))
	for pt: Array in cn["posts"]:
		np += 1
		if np > roundi((cn["posts"] as Array).size() * pshare):
			break
		var p := at(cn, float(pt[0]), c + float(pt[1]) * (hw + WALL + 0.3), QUAY)
		b.sub(id, "post%d" % np, p)
		var pk := float(b.pv("canal_post_height", 1.0))
		b.lathe(p, [Vector2(0.13, 0.0), Vector2(0.13, 0.55 * pk), Vector2(0.16, 0.6 * pk), Vector2(0.15, 0.68 * pk), Vector2(0.0, 0.72 * pk)], 7, CosmosTown.WOOD, false)
		b.solids.append(AABB(p - Vector3(0.13, 0, 0.13), Vector3(0.26, 0.72 * pk, 0.26)))
	# Water lilies: pads and their flowers (none on ice).
	if not cold:
		var lk := float(b.pv("canal_lilies", 1.0))
		var nl := roundi((cn["lilies"] as Array).size() * lk)
		b.sub(id, "lilies", at(cn, a0, c, WATER_Y))
		for i in nl:
			var e: Array = cn["lilies"][i % (cn["lilies"] as Array).size()]
			var u := float(e[0]) + (0.0 if i < (cn["lilies"] as Array).size() else 0.7 * float(i / (cn["lilies"] as Array).size()))
			if u > a1 - WALL - 0.4:
				continue
			var p := at(cn, u, c + float(e[1]), WATER_Y + 0.01)
			var s: float = float(e[2]) * float(b.pv("canal_lily_size", 1.0))
			for j in 3:
				var o := Vector3(cos(j * 2.1 + s * 5.0), 0, sin(j * 2.1 + s * 5.0)) * 0.28 * s
				b.lathe(p + o, [Vector2(0.2 * s, 0.0), Vector2(0.0, 0.004)], 6, CosmosTown.LEAF, false)
			b.lathe(p + Vector3(0, 0.0, 0), [Vector2(0.03, 0.0), Vector2(0.09, 0.07), Vector2(0.06, 0.1)], 5, CosmosTown.BLOOM, false)
	b.dressed()
	b.use("ground")
	return lamps


## A crossing over the water (`v`: vaults()) built into `b`: the street carried over it on a stone deck (its soffit
## seen from the water, a pale lintel over each opening, a parapet along its edge there), the walls round the water
## under it down to the bed, the bed and the water - the boats pass under (DECK: 1.6 m clear over the water).
static func build_vault(b, v: Dictionary, _emp: String, cold: bool) -> void:
	var ctr: Vector2 = v["c"]
	var r: Rect2 = v["r"]
	var hw: float = v["hw"]
	var id: String = b.begin("canals", Vector3(ctr.x, 0, ctr.y))
	b._bid_free = false
	b.dress(Vector3(ctr.x, 0.3, ctr.y))
	b.use(id)
	var by := BED_Y - 0.15
	var low := QUAY - DECK
	var stone: int = [CosmosTown.STONE, CosmosTown.PALE, CosmosTown.RED][clampi(int(b.pv("canal_wall_paint", 0)), 0, 2)]
	# The deck: the street's paving over the water, its soffit under it - solid (walked over; the boats and a wader pass under).
	b.box(Vector3(r.position.x, low, r.position.y), Vector3(r.end.x, QUAY, r.end.y), b.paint("street_paint", CosmosTown.STONE), false, 0)
	b.solids.append(deck_solid(r))
	var arms: Array = v["arms"]
	var clip := func(q: Rect2) -> Rect2: return q.intersection(r)
	for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var has := arms.any(func(a: Vector2): return a.is_equal_approx(d))
		var half := r.size.x * 0.5 if d.x != 0.0 else r.size.y * 0.5
		var walls: Array = []
		if has:
			if half > hw and not bool(v.get("basin", false)):   # (an arm's sides, out to the crossing's edge)
				for sd: float in [-1.0, 1.0]:
					walls.append(_vrect(ctr, d, hw, half, sd * hw, sd * (hw + WALL)))
			# (over its opening: a pale lintel under the deck, a parapet on its edge)
			var lt: Rect2 = clip.call(_vrect(ctr, d, half - 0.3, half, -(hw + WALL), hw + WALL))
			b.box(Vector3(lt.position.x, low - LINTEL, lt.position.y), Vector3(lt.end.x, low, lt.end.y), CosmosTown.PALE, false, 0)
			var ph := RAISE * float(b.pv("canal_parapet", 1.0))
			if ph > 0.05:
				var pr: Rect2 = clip.call(_vrect(ctr, d, half - 0.26, half, -(hw + WALL), hw + WALL))
				b.box(Vector3(pr.position.x, QUAY, pr.position.y), Vector3(pr.end.x, QUAY + ph, pr.end.y), stone, ph > 0.3, 2)
		elif bool(v.get("basin", false)):   # (a basin: its wall at the crossing's edge)
			walls.append(_vrect(ctr, d, half - WALL, half, -half, half))
		else:   # (no water that way: a wall across)
			walls.append(_vrect(ctr, d, hw, hw + WALL, -(hw + WALL), hw + WALL))
		if has and bool(v.get("basin", false)) and half - WALL > hw + WALL:   # (a basin's edge either side of an arm)
			for sd: float in [-1.0, 1.0]:
				walls.append(_vrect(ctr, d, half - WALL, half, sd * (hw + WALL), sd * half))
		for wr: Rect2 in walls:
			var q: Rect2 = clip.call(wr)
			if q.size.x > 0.01 and q.size.y > 0.01:
				b.box(Vector3(q.position.x, by, q.position.y), Vector3(q.end.x, low, q.end.y), stone, true, 2)
	# The ground dug out round a basin past the crossing (TownPlaces.ground: DIG_GROW): the streets' floor over it - not
	# over its arms' water.
	if bool(v.get("basin", false)):
		var holes: Array = [r]
		for a: Vector2 in arms:
			var half := r.size.x * 0.5 if a.x != 0.0 else r.size.y * 0.5
			holes.append(_vrect(ctr, a, half - 0.01, half + TownPlaces.DIG_GROW + 0.5, -(hw + WALL), hw + WALL))
		for q: Rect2 in TownPlaces.cut(r.grow(TownPlaces.DIG_GROW + 0.2), holes):
			b.solids.append(AABB(Vector3(q.position.x, -0.3, q.position.y), Vector3(q.size.x, 0.3 + QUAY, q.size.y)))
	# Its bed and its water (a cold world's frozen).
	for wr: Rect2 in v["water"]:
		var q: Rect2 = clip.call(wr)
		if q.size.x < 0.01 or q.size.y < 0.01:
			continue
		TownPlaces.slab(b, q, by, BED_Y, CosmosTown.STONE, true, 2 | 4 | 8 | 16 | 32)
		TownPlaces.top(b, q, WATER_Y + float(b.pv("canal_water_level", 0.0)), CosmosTown.WATER, 0.9 if cold else 0.1)
	b.dressed()
	b.use("ground")


## A vault's rect: out from its middle `ctr` along `d` from `u0` to `u1`, across it from `v0` to `v1`.
static func _vrect(ctr: Vector2, d: Vector2, u0: float, u1: float, v0: float, v1: float) -> Rect2:
	var n := Vector2(-d.y, d.x)
	var a := ctr + d * u0 + n * v0
	var c := ctr + d * u1 + n * v1
	return Rect2(minf(a.x, c.x), minf(a.y, c.y), absf(a.x - c.x), absf(a.y - c.y))


## An arched stone footbridge over the canal at `m` (along it), `bw` wide: a deck rising from the quays in ramps to a
## level top, an arch under it, parapets along it, the empire's pattern banded along its sides. Its deck a slope you
## walk up (a Prism: two planes, the lowest), the parapets solid.
static func _bridge(b, cn: Dictionary, m: float, bw: float, emp: String) -> void:
	var c: float = cn["c"]
	var hw: float = cn["hw"]
	var S := hw + WALL + _ramp(cn)        # (its half span: quay to quay, the ramps)
	var F := hw * 0.45                     # (its level top's half)
	var rise := _rise(cn) * float(b.pv("canal_bridge_rise", 1.0))
	var top := QUAY + rise
	var deck := func(t: float) -> float:
		return QUAY + rise * clampf((S - absf(t)) / (S - F), 0.0, 1.0)
	var under := func(t: float) -> float:
		return arch_under(cn, t, top)
	var N := 14
	var u0 := m - bw * 0.5
	var u1 := m + bw * 0.5
	var stone := CosmosTown.PALE if emp in ["minoa", "cyclades"] else CosmosTown.STONE
	for i in N:
		var t0 := -S + 2.0 * S * i / N
		var t1 := -S + 2.0 * S * (i + 1) / N
		var d0: float = deck.call(t0)
		var d1: float = deck.call(t1)
		var w0: float = under.call(t0)
		var w1: float = under.call(t1)
		# (its deck)
		_skew(b, cn, t0, t1, w0, w1, d0, d1, u0, u1, stone, i == 0, i == N - 1)
		# (its parapets, over the water only - its ramps open to the quays either side: a band of the empire's pattern)
		var pr := 0.62 * float(b.pv("canal_bridge_rail", 1.0))
		if minf(absf(t0), absf(t1)) >= hw + WALL or pr < 0.02:   # (every piece over the water or its walls guarded)
			continue
		for sd: float in [-1.0, 1.0]:
			var p0 := u0 if sd < 0.0 else u1 - 0.24
			var first := absf(t0) > hw + WALL - 0.4 and t0 < 0.0
			var last := absf(t1) > hw + WALL - 0.4 and t1 > 0.0
			_skew(b, cn, t0, t1, d0, d1, d0 + pr, d1 + pr, p0, p0 + 0.24, CosmosTown.FRESCO if emp == "minoa" else stone, first, last, true)
			var lo := minf(d0, d1)
			var hi := maxf(d0, d1) + pr
			var r := rect(cn, p0, c + t0, p0 + 0.24, c + t1)
			b.solids.append(AABB(Vector3(r.position.x, lo, r.position.y), Vector3(r.size.x, hi - lo, r.size.y)))
	# Its deck to walk on: ramps up from each quay, level over the water.
	var k := rise / (S - F)
	var poly := PackedVector2Array()
	for q: Vector3 in [at(cn, u0, c - S), at(cn, u1, c - S), at(cn, u1, c + S), at(cn, u0, c + S)]:
		poly.append(Vector2(q.x, q.z))
	var planes: Array = []
	# (height = a x + b z + c: rising across the canal from its - side, and from its + side)
	if int(cn["ax"]) == 0:   # (across is z)
		planes.append(Vector3(0, k, QUAY - k * (c - S)))
		planes.append(Vector3(0, -k, QUAY + k * (c + S)))
	else:
		planes.append(Vector3(k, 0, QUAY - k * (c - S)))
		planes.append(Vector3(-k, 0, QUAY + k * (c + S)))
	b.solids.append(CosmosSolids.Prism.new(poly, QUAY, top, planes, 1))


## Its bridge's underside at `t` across the canal (its deck's top `top`): a flat arch springing from its walls at
## TownPlaces.HEADROOM over the water (the barges and the people on them pass under it anywhere across), the quays'
## paving past them.
static func arch_under(cn: Dictionary, t: float, top: float) -> float:
	var hw: float = cn["hw"]
	if absf(t) >= hw:
		return QUAY
	var q := t / hw
	var spring := minf(WATER_Y + TownPlaces.HEADROOM, top - 0.35)
	return spring + (top - 0.3 - spring) * sqrt(maxf(0.0, 1.0 - q * q))


## A skewed box between across t0 .. t1 (its foot w0 .. w1, its top d0 .. d1) and along u0 .. u1: its top, its
## two sides along the canal, its underside; its ends (`e0`, `e1`) where asked.
static func _skew(b, cn: Dictionary, t0: float, t1: float, w0: float, w1: float, d0: float, d1: float,
		u0: float, u1: float, slot: int, e0: bool, e1: bool, rail := false) -> void:
	var c: float = cn["c"]
	var col := Color(slot / 255.0, b.rng.randf(), 0.0)
	var A := func(u: float, t: float, y: float) -> Vector3: return at(cn, u, c + t, y)
	var nt := at(cn, 0.0, 1.0).normalized()
	var nu := at(cn, 1.0, 0.0).normalized()
	var up := Vector3(0, 1, 0)
	var tn := (Vector3.UP * (t1 - t0) - nt * (d1 - d0)).normalized()
	b.quad(A.call(u0, t0, d0), A.call(u1, t0, d0), A.call(u1, t1, d1), A.call(u0, t1, d1), tn, col)
	b.quad(A.call(u0, t0, w0), A.call(u0, t1, w1), A.call(u0, t1, d1), A.call(u0, t0, d0), -nu, col)
	b.quad(A.call(u1, t0, w0), A.call(u1, t1, w1), A.call(u1, t1, d1), A.call(u1, t0, d0), nu, col)
	if not rail and (w0 < d0 - 0.05 or w1 < d1 - 0.05):
		var bn := (-up * (t1 - t0) + nt * (w1 - w0)).normalized()
		b.quad(A.call(u0, t0, w0), A.call(u1, t0, w0), A.call(u1, t1, w1), A.call(u0, t1, w1), bn, col)
	if e0:
		b.quad(A.call(u0, t0, w0), A.call(u1, t0, w0), A.call(u1, t0, d0), A.call(u0, t0, d0), -nt, col)
	if e1:
		b.quad(A.call(u0, t1, w1), A.call(u1, t1, w1), A.call(u1, t1, d1), A.call(u0, t1, d1), nt, col)


## A small boat moored at along `u`, across `v` (its middle), `bl` long, `bw` wide: a hull of planks (its sides
## curving up to a raised prow and stern), a painted band, thwarts, an oar laid in it. A cold world's: in the ice.
static func boat(b, cn: Dictionary, u: float, v: float, bl: float, bw: float, dice: float, cold: bool, paint := 0) -> void:
	var y := WATER_Y - 0.12
	var N := 6
	var secs: Array = []   # [along, half width, keel depth, gunwale]
	for i in N + 1:
		var s := float(i) / N * 2.0 - 1.0
		var hwid := bw * 0.5 * sqrt(maxf(0.0, 1.0 - pow(absf(s), 2.6)))
		var gun := 0.42 + 0.34 * pow(absf(s), 3.0) + (0.12 if s > 0.0 else 0.0) * pow(absf(s), 4.0)
		secs.append([u + s * bl * 0.5, maxf(hwid, 0.02), 0.06 + 0.12 * (1.0 - s * s), gun])
	var hull := Color(CosmosTown.WOOD / 255.0, 0.3 + 0.4 * dice, 0.0)
	var band := Color(([CosmosTown.FRESCO if dice < 0.5 else CosmosTown.RED, CosmosTown.RED, CosmosTown.FRESCO][clampi(paint, 0, 2)]) / 255.0, 0.5, 0.0)
	var inner := Color(CosmosTown.WOOD / 255.0, 0.15, 0.0)
	var up := Vector3.UP
	for i in N:
		var a: Array = secs[i]
		var e: Array = secs[i + 1]
		for sd: float in [-1.0, 1.0]:
			var n := (at(cn, 0.0, sd) + up * 0.25).normalized()
			# (its side: keel to the band, the band to the gunwale)
			var k0 := at(cn, a[0], v, y - float(a[2]))
			var k1 := at(cn, e[0], v, y - float(e[2]))
			var m0 := at(cn, a[0], v + sd * float(a[1]), y + float(a[3]) * 0.62)
			var m1 := at(cn, e[0], v + sd * float(e[1]), y + float(e[3]) * 0.62)
			var g0 := at(cn, a[0], v + sd * float(a[1]) * 1.02, y + float(a[3]))
			var g1 := at(cn, e[0], v + sd * float(e[1]) * 1.02, y + float(e[3]))
			b.quad(k0, k1, m1, m0, n, hull)
			b.quad(m0, m1, g1, g0, n, band)
			# (inside: the planks seen over the side)
			var f0 := at(cn, a[0], v, y + 0.04)
			var f1 := at(cn, e[0], v, y + 0.04)
			b.quad(f0, f1, g1 - up * 0.03, g0 - up * 0.03, -n + up * 0.6, inner)
	# (thwarts across it, an oar along it)
	for s: float in [-0.3, 0.25]:
		var q := u + s * bl * 0.5
		var hwq := bw * 0.5 * sqrt(maxf(0.0, 1.0 - pow(absf(s), 2.6)))
		var r := rect(cn, q - 0.12, v - hwq, q + 0.12, v + hwq)
		b.box(Vector3(r.position.x, y + 0.28, r.position.y), Vector3(r.end.x, y + 0.33, r.end.y), CosmosTown.WOOD, false, 2)
	b.tube([at(cn, u - bl * 0.42, v + bw * 0.15, y + 0.36), at(cn, u + bl * 0.38, v - bw * 0.1, y + 0.4)], [0.025, 0.025], 4, CosmosTown.WOOD)
	if not cold:   # (ripples round it: a ring of darker water - none; its painted eye at the prow)
		var p := secs[N] as Array
		b.box(at(cn, float(p[0]) - 0.12, v - 0.03, y + float(p[3]) - 0.02), at(cn, float(p[0]) + 0.02, v + 0.03, y + float(p[3]) + 0.14), CosmosTown.RED, false, 2)
	var r2 := rect(cn, u - bl * 0.5, v - bw * 0.5, u + bl * 0.5, v + bw * 0.5)
	b.solids.append(AABB(Vector3(r2.position.x, y - 0.1, r2.position.y), Vector3(r2.size.x, 0.6, r2.size.y)))
