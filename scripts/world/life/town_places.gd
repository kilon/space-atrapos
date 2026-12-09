class_name TownPlaces
extends RefCounted
## A town's places (CosmosTown): its squares, its parks and - Minoa's - its canals,
## as part of its street plan (TownStreets): lots of its blocks given over to them,
## streets opening onto them, by the town's seed.
##   A city: a main square (an agora - TownSquare: a centrepiece, market stalls, a
##     stoa, benches, trees) on an avenue out of the palace's gate, a park
##     (TownPark: lawns and paths, a pond, a pavilion, the empire's trees) across
##     the town from it, now and then a small market square further out.
##   A village: a small square round its well at the middle crossing; the larger
##     ones a green.
##   Minoa's cities: canals (TownCanal) in the ring of streets round the palace -
##     water between quays, a stretch a street between two crossings (the crossings
##     stay ground: the streets pass over on them), a footbridge over each stretch.
## The plan is plain data, the same for a town's kind, empire and seed (cached,
## thread-safe: the town's worker and the planet's ground both read it):
##   TownPlaces.plan(kind, emp, seed, river)   # {squares, parks, canals, vaults, taken, water, haunts, civic}
##     taken  - the lots given over (Rect2s, town-local x, z): no houses there (CosmosTown's
##              builder lays the houses out as before - their dice thrown the same - and
##              leaves them off: the rest of the town as it was)
##     water  - the canals' water (Rect2s): the ground dug out under them (and under `vaults`: TownCanal's crossings over it)
##     (river: its world has rivers - a Minoan city's canals open out to them: TownCanal's outlet)
##     haunts - where its people stop: [stand at, look at, sit (1) or not (0), seat]
##     civic  - its civic buildings (town_civic.gd - CIVIC): the mayor's hall, the guardhouse with its jail, the
##              market hall - their lots, their cells, where their people stand
##   TownPlaces.ground(site, radius)    # the canals' dug ground, for the planet (PlanetShape.set_flats) - and a city's outlet's,
##                                      # the river's cut out of it (dug where the world has rivers)
## Their trees are the town's own (TownPlaces.tree: drawn in its mesh, the empire's kinds -
## a cold world's conifers).
## Their looks' tunables (Morpheas: the town's parts "plazas", "parks", "canals") are
## PLAZAS, PARKS and CANALS below - read through the builder (b.pv).

const LOT := 24.0               # m: a lot (CosmosTown's LAYOUT lot_size, lot_gap - the plan's are the game's)
const LOT_GAP := 2.0
const QUAY_Y := 0.075           # the streets' paving
# A canal's depth is set by what passes under its crossings' vaults (TownCanal.build_vault: their soffit SOFFIT_Y):
# the river barges (hover_barge_look.gd - its numbers here: tests/test_canal_ground.gd checks they agree) with
# people standing on their decks, and a margin.
const BOAT_HEAD := 3.0          # m over the water: the head of someone standing on a hover barge's deck (its tallest fixed part: 2.55)
const HEADROOM_MARGIN := 0.8    # m more over that, clear
const HEADROOM := BOAT_HEAD + HEADROOM_MARGIN   # m: the water to every vault's, bridge's underside at the least (3.8)
const SOFFIT_Y := QUAY_Y - 0.32 - 0.08          # a vault's underside: its deck (TownCanal.DECK) and the lintel band under it
const WATER_Y := SOFFIT_Y - HEADROOM - 0.025    # m: a canal's water, under the quays (-4.15: the barges and their people pass under the vaults)
const WADE := 1.0               # m of water over its bed (you wade)
const BED_Y := WATER_Y - WADE   # its bed
const DIG := QUAY_Y - BED_Y + 1.35   # m: the ground dug out under a canal (1.2 m deeper than its bed's foot: the far ground's coarse patches stay under it)
const DIG_GROW := 1.6           # m: ...and this far out under its quays (the ground's finest quads are 1.4 m)

## The squares' properties (the town's part "plazas").
const PLAZAS := [
	["Square", [
		["plaza_centre", 0, ["the empire's own", "a fountain", "a statue", "an altar", "none"], "What stands in the middle of a square."],
		["plaza_centre_size", 1.0, 0.6, 1.6, "How big its centrepiece is (x its own)."],
		["plaza_border", 1.0, 0.0, 3.0, "How wide the band inlaid round its paving is (x its own; 0 none)."],
		["plaza_raise", 0.0, 0.0, 0.3, "Its paving raised over the town's (m more than its own)."],
		["plaza_paving", 0, ["the empire's own", "grey stone", "white stone", "red stone"], "What its paving is laid with."],
		["plaza_band_inset", 1.0, 0.3, 3.0, "How far in from its edge the inlaid band runs (x its own)."],
	]],
	["Market", [
		["plaza_stalls", 1.0, 0.0, 1.0, "How many of its market stalls stand (of them)."],
		["plaza_stall_size", 1.0, 0.7, 1.4, "How big the stalls are (x their own)."],
		["plaza_goods", 1.0, 0.0, 2.0, "How much is set out on their counters (x their own)."],
		["plaza_benches", 1.0, 0.0, 1.0, "How many of its benches stand (of them)."],
		["plaza_stoa", 0, ["a city's main square", "never", "every square deep enough"], "A colonnade along the back of a square."],
		["plaza_tree_pits", 1.0, 0.5, 2.0, "How big the pits its trees grow in are (x their own)."],
	]],
	["Stalls and seats", [
		["plaza_awning", 0, ["the empire's own", "striped cloth", "painted cloth"], "What the stalls' awnings are made of."],
		["plaza_awning_height", 1.0, 0.8, 1.3, "How high the stalls' awnings stand (x their own)."],
		["plaza_tree_size", 1.0, 0.5, 1.6, "How big the trees in its pits grow (x their own)."],
		["plaza_bench_length", 1.0, 0.6, 1.5, "How long its benches are (x their own)."],
		["plaza_pit_kerb", 1.0, 0.0, 3.0, "How tall the kerbs round its tree pits stand (x their own)."],
	]],
]
## The parks' (the town's part "parks").
const PARKS := [
	["Garden", [
		["park_wall", 1.0, 0.0, 2.5, "How tall the wall round a park is (x its own; 0 none)."],
		["park_paths", 1.0, 0.6, 1.8, "How wide its paths are (x their own)."],
		["park_beds", 1.0, 0.0, 2.0, "How tall its flower beds stand (x their own; 0 none)."],
		["park_pond", 1.0, 0.5, 1.5, "How big its pond or basin is (x its own)."],
		["park_ground", 0, ["the empire's own", "lawn", "bare earth"], "What covers its ground between the paths."],
		["park_path_paint", 0, ["the empire's own", "grey stone", "gravel", "white stone"], "What its paths are laid with."],
		["park_coping", 1.0, 0.0, 3.0, "How thick the coping on its wall is (x its own)."],
		["park_gate_posts", 1.0, 0.0, 2.0, "How far its gateposts stand over the wall (x their own)."],
	]],
	["Plants", [
		["park_tree_size", 1.0, 0.5, 1.6, "How big its trees grow (x their own)."],
		["park_flowers", 1.0, 0.3, 2.0, "How thick the flowers stand in its beds (x their own)."],
		["park_flower_size", 1.0, 0.6, 1.6, "How big its flowers are (x their own)."],
		["park_lilies", 1.0, 0.0, 2.0, "How many lilies float on a Minoan pond (x their own)."],
	]],
	["Furniture", [
		["park_benches", 1.0, 0.0, 1.0, "How many of its benches stand (of them)."],
		["park_statues", 1.0, 0.0, 1.0, "How many of its statues stand (of them)."],
		["park_statue_size", 1.0, 0.6, 1.6, "How tall its statues are (x their own)."],
		["park_pavilion", 0, ["the empire's own", "none", "wherever one fits"], "Its pavilion, pergola or exedra."],
		["park_bench_length", 1.0, 0.6, 1.5, "How long its benches are (x their own)."],
	]],
]
## The canals' (the town's part "canals").
const CANALS := [
	["Quays", [
		["canal_parapet", 1.0, 0.0, 1.03, "How tall the parapets along the quays are (x their own; 0 none - you can walk off the edge)."],
		["canal_bridge", 1.0, 0.5, 1.6, "How wide the footbridges are (x their own)."],
		["canal_posts", 1.0, 0.0, 1.0, "How many of the mooring posts stand (of them)."],
		["canal_post_height", 1.0, 0.6, 1.8, "How tall the mooring posts are (x their own)."],
		["canal_coping", 1.0, 0.0, 3.0, "How thick the coping on the parapets is (x its own)."],
		["canal_coping_out", 1.0, 0.0, 3.0, "How far the coping juts out over the parapets (x its own)."],
		["canal_wall_paint", 0, ["the empire's own", "white stone", "red stone"], "What the canal's walls and parapets are built of."],
		["canal_step_width", 1.0, 0.6, 1.4, "How wide the flights of steps down to the water are (x their own)."],
		["canal_culvert", 1.0, 0.4, 1.3, "How wide the dark culverts at the canal's ends are (x their own)."],
	]],
	["Bridges", [
		["canal_bridge_rise", 1.0, 0.5, 1.5, "How high the footbridges arch over the water (x their own)."],
		["canal_bridge_rail", 1.0, 0.0, 2.0, "How tall the footbridges' parapets are (x their own; 0 none)."],
	]],
	["On the water", [
		["canal_boats", 1.0, 0.0, 1.0, "How many of the boats are moored (of them)."],
		["canal_boat_size", 1.0, 0.7, 1.3, "How big the boats are (x their own)."],
		["canal_lilies", 1.0, 0.0, 3.0, "How many water lilies float on them (x their own)."],
		["canal_lily_size", 1.0, 0.5, 2.0, "How big the water lilies are (x their own)."],
		["canal_boat_paint", 0, ["the boat's own", "a red band", "a blue band"], "The band painted round the boats."],
		["canal_water_level", 0.0, -0.3, 0.3, "The water's surface raised or lowered (m; how it looks only)."],
	]],
]

## Its civic buildings - the mayor's hall, the guardhouse and its jail, the market hall (no class name: loaded by path).
const CIVIC := preload("res://scripts/world/life/town_civic.gd")

static var _cache := {}
static var _cands := {}
static var _lock := Mutex.new()


## A place's own frame: `o` the middle of its front edge (the street it faces), u along that
## edge (-L/2 .. L/2), v in from it (0 .. D) - all axis-aligned in the town's.
class Frame:
	var o := Vector2.ZERO
	var ux := Vector2.RIGHT
	var vx := Vector2.DOWN
	var L := 0.0
	var D := 0.0

	## Rect `r` seen from its side `front` (0 -x, 1 +x, 2 -z, 3 +z).
	static func of(r: Rect2, front: int) -> Frame:
		var f := Frame.new()
		var c := r.get_center()
		match front:
			0:
				f.o = Vector2(r.position.x, c.y)
				f.vx = Vector2(1, 0)
			1:
				f.o = Vector2(r.end.x, c.y)
				f.vx = Vector2(-1, 0)
			2:
				f.o = Vector2(c.x, r.position.y)
				f.vx = Vector2(0, 1)
			_:
				f.o = Vector2(c.x, r.end.y)
				f.vx = Vector2(0, -1)
		f.ux = Vector2(-f.vx.y, f.vx.x)
		f.L = r.size.y if front < 2 else r.size.x
		f.D = r.size.x if front < 2 else r.size.y
		return f

	func p2(u: float, v: float) -> Vector2:
		return o + ux * u + vx * v

	func p(u: float, v: float, y := 0.0) -> Vector3:
		var q := o + ux * u + vx * v
		return Vector3(q.x, y, q.y)

	## The town's rect of its own (u0, v0) .. (u1, v1).
	func rect(u0: float, v0: float, u1: float, v1: float) -> Rect2:
		var a := p2(u0, v0)
		var b := p2(u1, v1)
		return Rect2(minf(a.x, b.x), minf(a.y, b.y), absf(a.x - b.x), absf(a.y - b.y))

	func du() -> Vector3:
		return Vector3(ux.x, 0, ux.y)

	func dv() -> Vector3:
		return Vector3(vx.x, 0, vx.y)

	## Does its front edge run along the town's x?
	func along_x() -> bool:
		return absf(ux.x) > 0.5


## A block's lots (CosmosTown.Builder.blocks lays its houses on them): [across x, across z, a lot's width, depth].
static func lot_grid(r: Rect2, ls := LOT, lg := LOT_GAP) -> Array:
	var nx := mini(maxi(1, ceili((r.size.x + lg) / ls)), floori((r.size.x + lg) / 8.5))
	var nz := mini(maxi(1, ceili((r.size.y + lg) / ls)), floori((r.size.y + lg) / 8.5))
	if nx < 1 or nz < 1:
		return [0, 0, 0.0, 0.0]
	return [nx, nz, (r.size.x - (nx - 1) * lg) / nx, (r.size.y - (nz - 1) * lg) / nz]


## What's built on a town's ground before its houses (Rect2s: the palace, the shrine, the storehouse, a city's
## logistics house) - the builder's own keep-outs.
static func built(kind: String) -> Array:
	var lay := CosmosTown.layout(kind)
	var out: Array = []
	if kind == "city":
		out.append(Rect2(-36, -30, 72, 60))
		out.append(CIVIC.TEMPLE.RECT)   # (its temple - town_temple.gd)
	out.append(TownStreets.shrine_rect(lay["shrine"]))
	out.append(TownStreets.store_rect(lay["store"]))
	if lay.has("logistics"):
		out.append(TownStreets.logistics_rect(lay["logistics"]))
	return out


## A number 0 .. 1 from the town's seed and a few more (the plan's dice: no generator's state to keep).
static func roll(seed: int, a: int, b := 0, c := 0) -> float:
	return float(absi(hash([seed, a, b, c])) % 100003) / 100003.0


static func _roll_rect(seed: int, r: Rect2, salt: int) -> float:
	return roll(seed, salt, roundi(r.position.x * 10.0) * 7919 + roundi(r.position.y * 10.0), roundi(r.size.x * 10.0) * 31 + roundi(r.size.y * 10.0))


## Every place a town of this kind and empire could give over: runs of free lots in a block (each
## {r, parts: [r], sides: [a street on -x, +x, -z, +z]}), and two free blocks either side of a street.
static func _candidates(kind: String, emp: String) -> Array:
	var key := "%s|%s|%d" % [kind, emp, TownStreets.PLAN_V]   # (its streets' plan's version: lots cached before it not kept)
	if _cands.has(key):
		return _cands[key]
	var blt := built(kind)
	var out: Array = []
	var whole: Array = []
	for cell in TownStreets.cells(kind, emp):
		var r: Rect2 = cell["r"]
		var sides: Array = cell["sides"]
		var g := lot_grid(r)
		var nx: int = g[0]
		var nz: int = g[1]
		if nx < 1 or nz < 1:
			continue
		var lw: float = g[2]
		var ld: float = g[3]
		var free: Array = []
		var all := true
		for i in nx:
			for j in nz:
				var lot := Rect2(r.position.x + i * (lw + LOT_GAP), r.position.y + j * (ld + LOT_GAP), lw, ld)
				var ok := not blt.any(func(t: Rect2): return t.intersects(lot.grow(1.5)))
				free.append(ok)
				all = all and ok
		for i0 in nx:
			for i1 in range(i0, nx):
				for j0 in nz:
					for j1 in range(j0, nz):
						var ok := true
						for i in range(i0, i1 + 1):
							for j in range(j0, j1 + 1):
								ok = ok and free[i * nz + j]
						if not ok:
							continue
						var pr := Rect2(r.position.x + i0 * (lw + LOT_GAP), r.position.y + j0 * (ld + LOT_GAP),
							(i1 - i0 + 1) * lw + (i1 - i0) * LOT_GAP, (j1 - j0 + 1) * ld + (j1 - j0) * LOT_GAP)
						out.append({"r": pr, "parts": [pr], "sides": [i0 == 0 and bool(sides[0]), i1 == nx - 1 and bool(sides[1]), j0 == 0 and bool(sides[2]), j1 == nz - 1 and bool(sides[3])]})
		if all:
			whole.append([r, sides])
	for a in whole.size():
		for b in range(a + 1, whole.size()):
			var ra: Rect2 = whole[a][0]
			var rb: Rect2 = whole[b][0]
			var sa: Array = whole[a][1]
			var sb: Array = whole[b][1]
			if absf(ra.position.y - rb.position.y) < 0.1 and absf(ra.size.y - rb.size.y) < 0.1:
				if ra.position.x > rb.position.x:
					var t := ra
					ra = rb
					rb = t
					var ts := sa
					sa = sb
					sb = ts
				var gap := rb.position.x - ra.end.x
				if gap > 0.5 and gap < 10.6:
					out.append({"r": ra.merge(rb), "parts": [ra, rb], "sides": [sa[0], sb[1], bool(sa[2]) and bool(sb[2]), bool(sa[3]) and bool(sb[3])]})
			elif absf(ra.position.x - rb.position.x) < 0.1 and absf(ra.size.x - rb.size.x) < 0.1:
				if ra.position.y > rb.position.y:
					var t := ra
					ra = rb
					rb = t
					var ts := sa
					sa = sb
					sb = ts
				var gap := rb.position.y - ra.end.y
				if gap > 0.5 and gap < 10.6:
					out.append({"r": ra.merge(rb), "parts": [ra, rb], "sides": [bool(sa[0]) and bool(sb[0]), bool(sa[1]) and bool(sb[1]), sa[2], sb[3]]})
	_cands[key] = out
	return out


static func _dist(at: Vector2, r: Rect2) -> float:
	return Vector2(maxf(maxf(r.position.x - at.x, at.x - r.end.x), 0.0), maxf(maxf(r.position.y - at.y, at.y - r.end.y), 0.0)).length()


## The best of `cands` for want `w` ({min, max, ideal (m2), wide, deep (m at most: its longer, its shorter side), at
## (near here), reach (m from it at most), far (points lost a metre from it), jitter, salt}) clear of `used` - or {}.
static func _pick(cands: Array, used: Array, w: Dictionary, seed: int) -> Dictionary:
	var best := {}
	var bs := -INF
	var at: Vector2 = w["at"]
	for c: Dictionary in cands:
		var r: Rect2 = c["r"]
		var a := r.get_area()
		if a < float(w["min"]) or a > float(w["max"]):
			continue
		var lo := minf(r.size.x, r.size.y)
		var hi := maxf(r.size.x, r.size.y)
		if lo > float(w["deep"]) or hi > float(w["wide"]) or lo < 6.5:
			continue
		var ns := (c["sides"] as Array).count(true)
		if ns == 0:
			continue
		var d := _dist(at, r)
		if d > float(w["reach"]):
			continue
		if used.any(func(u: Rect2): return u.intersects(r.grow(1.0))):
			continue
		var s := -absf(a - float(w["ideal"])) / float(w["ideal"]) * 30.0 - d * float(w["far"]) + ns * 4.0 \
			- ((c["parts"] as Array).size() - 1) * 6.0 + _roll_rect(seed, r, int(w["salt"])) * float(w["jitter"])
		if s > bs:
			bs = s
			best = c
	return best


## Place `c` taken as `role`, facing the street nearest `toward` (its longer sides first): the plan's entry.
static func _taken(c: Dictionary, role: String, toward: Vector2, used: Array) -> Dictionary:
	var r: Rect2 = c["r"]
	var ctr := r.get_center()
	var best := 0
	var bs := -INF
	for s in 4:
		if not bool(c["sides"][s]):
			continue
		var n: Vector2 = [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)][s]
		var sc := n.dot((toward - ctr).normalized()) * 8.0 + (r.size.y if s < 2 else r.size.x) * 0.5
		if sc > bs:
			bs = sc
			best = s
	for p: Rect2 in c["parts"]:
		used.append(p)
	return {"r": r, "parts": (c["parts"] as Array).duplicate(), "sides": (c["sides"] as Array).duplicate(), "role": role, "front": best}


## The town's places: see the header. The same for a kind, an empire and a seed.
static func plan(kind: String, emp: String, seed: int, river := false) -> Dictionary:
	var key := "%s|%s|%d|c%d|%s|s%d" % [kind, emp, seed, CIVIC.VERSION, river, TownStreets.PLAN_V]   # (its civic buildings' and streets' versions: a plan made before them not kept)
	_lock.lock()
	if _cache.has(key):
		var got: Dictionary = _cache[key]
		_lock.unlock()
		return got
	var P := _plan(kind, emp, seed, river)
	if _cache.size() > 96:
		_cache.clear()
	_cache[key] = P
	_lock.unlock()
	return P


static func _plan(kind: String, emp: String, seed: int, river := false) -> Dictionary:
	var P := {"squares": [], "parks": [], "canals": [], "vaults": [], "taken": [], "water": [], "haunts": [], "civic": []}
	if emp in ["pirates", "dungeon", "cave"]:
		return P
	var cands := _candidates(kind, emp)
	var used: Array = []
	if kind == "city":
		var L := TownStreets.lines(kind, emp)
		var rx: float = (L["x"] as Array).filter(func(l): return float(l[0]) > 0.1)[0][0]
		var rz: float = (L["z"] as Array).filter(func(l): return float(l[0]) > 0.1)[0][0]
		# The main square: by an avenue out of the palace - north, south or west of it (the east is the landing field's).
		var anchors := [Vector2(0, rz + 14.0), Vector2(0, -rz - 14.0), Vector2(-rx - 14.0, 0)]
		var a0 := int(roll(seed, 11) * 3.0) % 3
		var main := {}
		for k in 3:
			var at: Vector2 = anchors[(a0 + k) % 3]
			var c := _pick(cands, used, {"min": 250.0, "max": 1000.0, "ideal": 760.0, "wide": 40.0, "deep": 27.0, "at": at, "reach": 24.0, "far": 1.4, "jitter": 5.0, "salt": 1}, seed)
			if not c.is_empty():
				main = _taken(c, "main", Vector2.ZERO, used)
				break
		if not main.is_empty():
			P["squares"].append(main)
		# The park: across the town from it.
		var away: Vector2 = -(main["r"] as Rect2).get_center() if not main.is_empty() else anchors[(a0 + 1) % 3]
		var pc := _pick(cands, used, {"min": 330.0, "max": 1400.0, "ideal": 820.0, "wide": 44.0, "deep": 36.0, "at": away, "reach": 1e9, "far": 0.3, "jitter": 10.0, "salt": 2}, seed)
		if not pc.is_empty():
			P["parks"].append(_taken(pc, "park", Vector2.ZERO, used))
		# A small market square further out, most of the time.
		if roll(seed, 13) < 0.7:
			var q := int(roll(seed, 14) * 4.0) % 4
			var at := Vector2((rx + 14.0) * (1.0 if q % 2 == 0 else -1.0), (rz + 16.0) * (1.0 if q < 2 else -1.0))
			var sc := _pick(cands, used, {"min": 80.0, "max": 330.0, "ideal": 190.0, "wide": 24.0, "deep": 18.0, "at": at, "reach": 34.0, "far": 0.7, "jitter": 8.0, "salt": 3}, seed)
			if not sc.is_empty():
				P["squares"].append(_taken(sc, "small", Vector2.ZERO, used))
	else:
		# A village: its square at the middle crossing, round its well; the larger ones a green.
		var vc := _pick(cands, used, {"min": 100.0, "max": 340.0, "ideal": 200.0, "wide": 27.0, "deep": 20.0, "at": Vector2.ZERO, "reach": 9.5, "far": 2.0, "jitter": 6.0, "salt": 4}, seed)
		if not vc.is_empty():
			P["squares"].append(_taken(vc, "well", Vector2.ZERO, used))
		if true:   # (every village its green, where a lot is free)
			var sx := -signf((vc["r"] as Rect2).get_center().x) if not vc.is_empty() else 1.0
			var gc := _pick(cands, used, {"min": 60.0, "max": 290.0, "ideal": 150.0, "wide": 26.0, "deep": 16.0, "at": Vector2(sx * 20.0, 30.0), "reach": 1e9, "far": 0.4, "jitter": 8.0, "salt": 5}, seed)
			if not gc.is_empty():
				P["parks"].append(_taken(gc, "green", Vector2.ZERO, used))
	# Its civic buildings (town_civic.gd - CIVIC): the mayor's hall and the market by its square, the guardhouse - on lots of
	# their own, after the places (those where they were).
	P["temple"] = CIVIC.TEMPLE.plan(kind, emp, seed, P, used)   # (a city's temple - town_temple.gd: its own ground, kept out of the rest)
	P["civic"] = CIVIC.plan(kind, seed, P, cands, used)
	P["taken"] = used
	P["canals"] = TownCanal.plan(kind, emp, seed, river)
	P["vaults"] = TownCanal.vaults(P["canals"])
	for c: Dictionary in P["canals"]:
		P["water"].append(c["water"])
	# Each place laid out (plain data: where its lawns, its trees, its seats are - the builder draws them, its
	# people go there).
	for sq: Dictionary in P["squares"]:
		TownSquare.layout(sq, kind, emp, seed, P)
	for pk: Dictionary in P["parks"]:
		TownPark.layout(pk, kind, emp, seed, P)
	for pl: Dictionary in (P["squares"] as Array) + (P["parks"] as Array):
		for h: Array in pl.get("haunts", []):
			P["haunts"].append(h)
	for c: Dictionary in P["canals"]:
		for h: Array in c.get("haunts", []):
			P["haunts"].append(h)
	for cv: Dictionary in P["civic"]:
		for h: Array in cv.get("haunts", []):
			P["haunts"].append(h)
	return P


## A town's canals for its planet's ground (a PlanetShape.set_flats entry's sixth item): its frame's x and z
## (planet-local unit axes), where the ground is dug out under its canals (`dug`: x0, z0, x1, z1 each, town-local
## m - their water DIG_GROW out: the ground's coarse quads stay under the walls), `depth` m down - or null (none).
## A Minoan city's also (dug only on a world with rivers - PlanetShape): `out` (its canals as they are there, the
## outlet with them: x0, z0, x1, z1 each, `depth` down), `cut` (the river's cut on from the outlet's end, past the
## town's level ground: x0, z0, x1, z1, its bed's height over the radius) and `mouth` ([its start, its straight run's
## end (town-local x z), its water's height over the radius, its half width, its depth]: PlanetWater's cut from there).
## Only the canals' plan is needed (cheap: no lots looked at).
static func ground(site: Dictionary, radius: float) -> Variant:
	var kind := str(site["kind"])
	var emp := str(site.get("empire", ""))
	var cs := TownCanal.plan(kind, emp, int(site["seed"]))
	if cs.is_empty():
		return null
	var xf := CosmosTown.frame(site, radius)
	var g := {"x": xf.basis.x.normalized(), "z": xf.basis.z.normalized(), "dug": _dug(cs), "depth": DIG}
	var oz := TownCanal.out_z(kind, emp)
	if not is_nan(oz):
		g["out"] = _dug(TownCanal.plan(kind, emp, int(site["seed"]), true))
		var Rh := radius + float(site["h"])
		var lvl0 := sqrt(Rh * Rh + TownCanal.OUT_END * TownCanal.OUT_END + oz * oz) - radius + WATER_Y   # (the canal's water at the outlet's end, on the town's plane)
		var hw := TownCanal.CITY_HW
		g["cut"] = PackedFloat32Array([-TownCanal.OUT_CUT - 12.0, oz - hw - 1.2, -TownCanal.OUT_END + 2.0, oz + hw + 1.2, lvl0 - TownCanal.CUT_DEPTH])
		g["mouth"] = [Vector2(-TownCanal.OUT_END, oz), Vector2(-TownCanal.OUT_CUT, oz), lvl0, hw, TownCanal.CUT_DEPTH]
	return g


## Canals `cs`' dug ground (their water and their vaults', DIG_GROW out): x0, z0, x1, z1 each.
static func _dug(cs: Array) -> PackedFloat32Array:
	var dug := PackedFloat32Array()
	var rs: Array = []
	for c: Dictionary in cs:
		rs.append(c["water"])
	for v: Dictionary in TownCanal.vaults(cs):
		for w: Rect2 in v["water"]:
			var q := w.intersection(v["r"])
			if q.size.x > 0.01 and q.size.y > 0.01:
				rs.append(q)
	for r: Rect2 in rs:
		var q := r.grow(DIG_GROW)
		dug.append_array([q.position.x, q.position.y, q.end.x, q.end.y])
	return dug


## `r` less `holes` (Rect2s): the rects left - a grid over their edges, its free cells joined in runs.
static func cut(r: Rect2, holes: Array) -> Array:
	var hs: Array = holes.filter(func(h: Rect2): return h.intersects(r))
	if hs.is_empty():
		return [r]
	var xs: Array = [r.position.x, r.end.x]
	var zs: Array = [r.position.y, r.end.y]
	for h: Rect2 in hs:
		for x: float in [h.position.x, h.end.x]:
			if x > r.position.x + 0.001 and x < r.end.x - 0.001:
				xs.append(x)
		for z: float in [h.position.y, h.end.y]:
			if z > r.position.y + 0.001 and z < r.end.y - 0.001:
				zs.append(z)
	xs.sort()
	zs.sort()
	var out: Array = []
	var open := {}
	for j in zs.size() - 1:
		var z0: float = zs[j]
		var z1: float = zs[j + 1]
		if z1 - z0 < 0.001:
			continue
		var zc := (z0 + z1) * 0.5
		var now := {}
		var i := 0
		while i < xs.size() - 1:
			var xc: float = (float(xs[i]) + float(xs[i + 1])) * 0.5
			if float(xs[i + 1]) - float(xs[i]) < 0.001 or hs.any(func(h: Rect2): return h.has_point(Vector2(xc, zc))):
				i += 1
				continue
			var i1 := i
			while i1 + 2 < xs.size():
				var xn: float = (float(xs[i1 + 1]) + float(xs[i1 + 2])) * 0.5
				if hs.any(func(h: Rect2): return h.has_point(Vector2(xn, zc))):
					break
				i1 += 1
			var k := "%d|%d" % [roundi(float(xs[i]) * 1000.0), roundi(float(xs[i1 + 1]) * 1000.0)]
			if open.has(k):
				var q: Rect2 = out[open[k]]
				q.size.y = z1 - q.position.y
				out[open[k]] = q
				now[k] = open[k]
			else:
				out.append(Rect2(float(xs[i]), z0, float(xs[i1 + 1]) - float(xs[i]), z1 - z0))
				now[k] = out.size() - 1
			i = i1 + 1
		open = now
	return out


# --- What the builders share ---------------------------------------------------------------

## A flat face over `r` at `y` (no sides: paving on paving, a lawn, water in its basin): slot, its green (-1: the
## builder's dice).
static func top(b, r: Rect2, y: float, slot: int, g := -1.0) -> void:
	var col := Color(slot / 255.0, b.rng.randf() if g < 0.0 else g, 0.0)
	b.quad(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y), Vector3.UP, col)


## A slab over `r`, y0 .. y1 (a box; `solid`: stood on, walked into).
static func slab(b, r: Rect2, y0: float, y1: float, slot: int, solid := false, skip := 0) -> void:
	b.box(Vector3(r.position.x, y0, r.position.y), Vector3(r.end.x, y1, r.end.y), slot, solid, skip)


## A kerb round `r` (out from it `t`, y0 .. y1): four low boxes.
static func kerb(b, r: Rect2, y0: float, y1: float, t: float, slot: int) -> void:
	b.box(Vector3(r.position.x - t, y0, r.position.y - t), Vector3(r.end.x + t, y1, r.position.y), slot, false, 2)
	b.box(Vector3(r.position.x - t, y0, r.end.y), Vector3(r.end.x + t, y1, r.end.y + t), slot, false, 2)
	b.box(Vector3(r.position.x - t, y0, r.position.y), Vector3(r.position.x, y1, r.end.y), slot, false, 2 | 4 | 8)
	b.box(Vector3(r.end.x, y0, r.position.y), Vector3(r.end.x + t, y1, r.end.y), slot, false, 2 | 4 | 8)


## A statue on a plinth at `at` (the figure `h` tall, of `slot` - marble, bronze, gilt): a draped figure turned on
## the lathe, its head, an arm raised or a spear in hand - facing `face` (level). The empires' own on it (a shield
## and a spear, a crest, a staff).
static func statue(b, at: Vector3, h: float, slot: int, face: Vector3, emp: String, plinth := 0.9) -> void:
	var pw := 0.42 * h / 2.0 + 0.2
	b.box(at + Vector3(-pw - 0.08, 0, -pw - 0.08), at + Vector3(pw + 0.08, 0.14, pw + 0.08), CosmosTown.STONE, false, 2)
	b.box(at + Vector3(-pw, 0.14, -pw), at + Vector3(pw, plinth - 0.1, pw), CosmosTown.PALE if emp != "sparta" else CosmosTown.STONE, false, 2)
	b.box(at + Vector3(-pw - 0.05, plinth - 0.1, -pw - 0.05), at + Vector3(pw + 0.05, plinth, pw + 0.05), CosmosTown.TRIM, false)
	b.solids.append(AABB(at - Vector3(pw, 0, pw), Vector3(pw * 2.0, plinth + h, pw * 2.0)))
	var f := at + Vector3(0, plinth, 0)
	var k := h / 2.0
	# (the robe from its hem to the shoulders, the neck; the head)
	b.lathe(f, [Vector2(0.3 * k, 0.0), Vector2(0.27 * k, 0.5 * k), Vector2(0.2 * k, 1.02 * k), Vector2(0.25 * k, 1.38 * k), Vector2(0.27 * k, 1.56 * k),
		Vector2(0.09 * k, 1.66 * k), Vector2(0.08 * k, 1.72 * k)], 8, slot, false)
	b.lathe(f + Vector3(0, 1.7 * k, 0) + face * (0.02 * k), [Vector2(0.06 * k, 0.0), Vector2(0.13 * k, 0.08 * k), Vector2(0.14 * k, 0.19 * k), Vector2(0.09 * k, 0.29 * k), Vector2(0.0, 0.31 * k)], 8, slot, false)
	var rt := Vector3.UP.cross(face).normalized()
	var sh := f + Vector3(0, 1.5 * k, 0)
	match emp:
		"sparta", "mycenae":
			# (a spear held upright, a round shield on the other arm)
			b.tube([sh + rt * (0.27 * k), sh + rt * (0.4 * k) + Vector3(0, -0.35 * k, 0) + face * (0.12 * k)], [0.06 * k, 0.05 * k], 5, slot)
			b.tube([f + rt * (0.42 * k) + face * (0.12 * k), f + rt * (0.42 * k) + face * (0.12 * k) + Vector3(0, 2.5 * k, 0)], [0.02 * k, 0.02 * k], 4, CosmosTown.WOOD)
			b.lathe(f + rt * (0.42 * k) + face * (0.12 * k) + Vector3(0, 2.5 * k, 0), [Vector2(0.045 * k, 0.0), Vector2(0.0, 0.26 * k)], 4, CosmosTown.TRIM, false)
			b.tube([sh - rt * (0.27 * k), sh - rt * (0.36 * k) + Vector3(0, -0.4 * k, 0) + face * (0.1 * k)], [0.06 * k, 0.05 * k], 5, slot)
			b.shield(sh - rt * (0.4 * k) + Vector3(0, -0.42 * k, 0) + face * (0.16 * k), face, 0.36 * k)
			b.box(f + Vector3(-0.02 * k, 1.98 * k, -0.02 * k) - face * (0.14 * k), f + Vector3(0.02 * k, 2.16 * k, 0.02 * k) + face * (0.16 * k), CosmosTown.RED, false)   # (the helmet's crest)
		"athens", "ionia":
			# (an arm raised, holding a gold bowl; the other at its side)
			b.tube([sh + rt * (0.27 * k), sh + rt * (0.46 * k) + Vector3(0, 0.18 * k, 0) + face * (0.1 * k), sh + rt * (0.5 * k) + Vector3(0, 0.5 * k, 0) + face * (0.16 * k)], [0.06 * k, 0.05 * k, 0.04 * k], 5, slot)
			b.lathe(sh + rt * (0.5 * k) + Vector3(0, 0.5 * k, 0) + face * (0.16 * k), [Vector2(0.02 * k, 0.0), Vector2(0.11 * k, 0.07 * k), Vector2(0.12 * k, 0.1 * k)], 6, CosmosTown.GILT)
			b.tube([sh - rt * (0.27 * k), sh - rt * (0.33 * k) + Vector3(0, -0.55 * k, 0)], [0.06 * k, 0.045 * k], 5, slot)
		_:
			# (both arms raised: the Minoans' salute; the Cyclades' and the others': folded)
			if emp == "cyclades":
				b.box(f + Vector3(-0.27 * k, 1.12 * k, -0.05 * k) + face * (0.2 * k), f + Vector3(0.27 * k, 1.22 * k, 0.05 * k) + face * (0.2 * k), slot, false)
			else:
				for sd: float in [-1.0, 1.0]:
					b.tube([sh + rt * (sd * 0.27 * k), sh + rt * (sd * 0.44 * k) + Vector3(0, 0.1 * k, 0) + face * (0.08 * k), sh + rt * (sd * 0.4 * k) + Vector3(0, 0.46 * k, 0) + face * (0.12 * k)],
						[0.06 * k, 0.05 * k, 0.04 * k], 5, slot)
				b.lathe(f + Vector3(0, 1.0 * k, 0), [Vector2(0.215 * k, 0.0), Vector2(0.215 * k, 0.07 * k)], 8, CosmosTown.GILT, false)   # (a gold belt)


## A tree standing at `at` (its foot), `k` its size, of kind `want` - the empire's: a cypress (a dark spire), an olive
## (a gnarled trunk, a low silvery crown in clumps), a plane or an oak (a tall trunk, a broad crown of clumps), a fig
## (low and wide), a palm (a leaning trunk, fronds) - a cold world's a conifer. Solid at its trunk.
static func tree(b, at: Vector3, want: String, k := 1.0, cold := false) -> void:
	if b.get("hot") == true:
		return   # (a lava world's town: no trees - their pits and beds left bare)
	if cold:
		want = "pine"
	var r: RandomNumberGenerator = b.rng
	match want:
		"cypress":
			b.cypress(at, 5.2 * k)
			return
		"pine":
			var h := 6.0 * k
			b.box(at + Vector3(-0.12, 0, -0.12) * k, at + Vector3(0.12 * k, h * 0.25, 0.12 * k), CosmosTown.WOOD, false, 1 | 2)
			for i in 3:
				var y0 := h * (0.18 + 0.24 * i)
				var w := h * (0.26 - 0.06 * i)
				b.lathe(at + Vector3(0, y0, 0), [Vector2(0.1, 0.0), Vector2(w, h * 0.06), Vector2(w * 0.55, h * 0.2), Vector2(0.0, h * 0.34)], 7, CosmosTown.LEAF, false)
			b.solids.append(AABB(at - Vector3(0.2, 0, 0.2), Vector3(0.4, h * 0.6, 0.4)))
			return
		"palm":
			var h := 5.0 * k
			var lean := Vector3(r.randf_range(-0.6, 0.6), 0, r.randf_range(-0.6, 0.6))
			var top := at + Vector3(0, h, 0) + lean
			b.tube([at, at + Vector3(0, h * 0.5, 0) + lean * 0.3, top], [0.2 * k, 0.15 * k, 0.12 * k], 6, CosmosTown.WOOD)
			var col := Color(CosmosTown.LEAF / 255.0, r.randf(), 0.0)
			for i in 8:
				var a := TAU * i / 8.0 + r.randf() * 0.3
				var d := Vector3(cos(a), 0, sin(a))
				var sd := Vector3(-d.z, 0, d.x) * 0.28 * k
				var tip := top + d * (2.1 * k) + Vector3(0, -0.9 * k, 0)
				var mid := top + d * (1.1 * k) + Vector3(0, 0.25 * k, 0)
				b.quad(top, mid - sd, tip, mid + sd, Vector3.UP, col)
				b.quad(top, mid + sd, tip, mid - sd, Vector3.DOWN, col)
			b.solids.append(AABB(at - Vector3(0.25, 0, 0.25), Vector3(0.5, h * 0.6, 0.5)))
			return
	# (the broad-crowned ones: a trunk branching, clumps of leaves)
	var spec := {"olive": [1.7, 0.16, 1.6, 0.9, 3], "plane": [3.6, 0.24, 2.5, 1.5, 4], "oak": [2.8, 0.28, 2.6, 1.6, 4], "fig": [1.5, 0.18, 2.1, 1.05, 3]}
	var s: Array = spec.get(want, spec["olive"])
	var th: float = float(s[0]) * k
	var tr: float = float(s[1]) * k
	var cr: float = float(s[2]) * k
	var ch: float = float(s[3]) * k
	var bend := Vector3(r.randf_range(-0.3, 0.3), 0, r.randf_range(-0.3, 0.3)) * (2.0 if want == "olive" else 1.0)
	var fork := at + Vector3(0, th, 0) + bend
	b.tube([at, at + Vector3(0, th * 0.5, 0) + bend * 0.6, fork], [tr * 1.3, tr, tr * 0.8], 6, CosmosTown.WOOD)
	var n: int = s[4]
	for i in n:
		var a := TAU * i / n + r.randf() * 0.8
		var d := Vector3(cos(a), 0, sin(a))
		var o := d * cr * (0.45 if i > 0 else 0.0) + Vector3(0, ch * (0.35 + 0.35 * r.randf()), 0)
		if i > 0:
			b.tube([fork, fork + o * 0.8], [tr * 0.7, tr * 0.4], 4, CosmosTown.WOOD)
		var rr := cr * (0.62 if i > 0 else 0.75) * r.randf_range(0.85, 1.1)
		var hh := ch * r.randf_range(0.8, 1.05)
		b.lathe(fork + o - Vector3(0, hh * 0.35, 0), [Vector2(rr * 0.35, 0.0), Vector2(rr * 0.92, hh * 0.3), Vector2(rr, hh * 0.55), Vector2(rr * 0.7, hh * 0.9), Vector2(0.0, hh * 1.1)], 7, CosmosTown.LEAF, false)
	b.solids.append(AABB(at - Vector3(tr + 0.1, 0, tr + 0.1), Vector3((tr + 0.1) * 2.0, th, (tr + 0.1) * 2.0)))


## The way from `a` to `b` (town-local) over canals `wet` (their water, Rect2s) by `ways` ([[p, q]...]: a bridge's ends,
## a crossing's quays): [] when nothing's in the way - else the ends of the cheapest way over the first water it crosses,
## in the order to walk them (from there, asked again: the next canal's).
static func route(wet: Array, ways: Array, a: Vector3, b: Vector3) -> Array:
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var first: Variant = null
	var ft := INF
	for w: Rect2 in wet:
		var t := seg_hit(a2, b2, w.grow(0.4))
		if t < ft:
			ft = t
			first = w
	if first == null:
		return []
	var near := (first as Rect2).grow(3.0)
	var best: Array = []
	var bc := INF
	for wy: Array in ways:
		var p: Vector3 = wy[0]
		var q: Vector3 = wy[1]
		if not near.has_point(Vector2((p.x + q.x) * 0.5, (p.z + q.z) * 0.5)):
			continue
		var c1 := a.distance_to(p) + q.distance_to(b)
		var c2 := a.distance_to(q) + p.distance_to(b)
		if minf(c1, c2) < bc:
			bc = minf(c1, c2)
			best = [p, q] if c1 <= c2 else [q, p]
	return best


## Where segment `a` - `b` first enters `r` (0 .. 1 along it), INF if it doesn't.
static func seg_hit(a: Vector2, b: Vector2, r: Rect2) -> float:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for ax in 2:
		var lo: float = r.position[ax]
		var hi: float = r.end[ax]
		if absf(d[ax]) < 1e-6:
			if a[ax] < lo or a[ax] > hi:
				return INF
			continue
		var u0: float = (lo - a[ax]) / d[ax]
		var u1: float = (hi - a[ax]) / d[ax]
		if u0 > u1:
			var tmp := u0
			u0 = u1
			u1 = tmp
		t0 = maxf(t0, u0)
		t1 = minf(t1, u1)
		if t0 > t1:
			return INF
	return t0
