extends RefCounted
## A city's palace (CosmosTown.Builder.palace builds its court, colonnade, gateways and staircase, then calls build; no
## class name - loaded by path: CosmosTown.PALACE, TownCivic.PALACE): one massive building round the court, where the
## city's king holds court and its politicians debate - the town's government (a village keeps its mayor's hall):
##   the west range (16 x 52 m, three storeys high) - the throne room in its middle (16 x 28 m, two storeys high under a
##     coffered ceiling, two rows of columns up to it): a dais of two steps at its back, the king's throne on it between two columns, the
##     royal hangings over it, a red carpet from the door to the dais, benches along its walls, braziers; its door
##     onto the court's colonnade. Either end an anteroom: the guard room (racks of shields, benches) and the
##     antechamber (couches, planters) - their doors out onto the city's street, a doorway into the throne room;
##   the east range (the same) - the assembly in its middle: tiers of stone benches (three, on three sides) round a
##     floor, the rostrum on it where the speaker stands at a lectern, facing the benches; its door onto the court.
##     Either end the archive (shelves of tablets) and the council chamber (a long table, benches);
##   the baths - the two north wings either side of the north gateway (12 x 12 m, two storeys high), each on a podium
##     (its floor a metre up, steps up to its door from the court): a pool sunk in the floor (7 x 5.4 m, waist deep -
##     waded: steps down into it at one end, its water's surface just under the floor), columns round it, benches,
##     a fresco of dolphins, oil jars, braziers, a coffered ceiling five metres over its floor, a light well on its roof.
## Each empire's own: the building kit's walls in its style (BuildKit), Athens' and Ionia's gables over the ranges,
## the Cyclades' blue domes, Sparta's shields, Mycenae's gold band, Minoa's painted walls, gilt windows, beam ends,
## horns and light wells.
## Its people (TownCivic.people_tick - posts): the king on his throne (seated), his guards by it and at the door, his
## courtiers before the dais, the politicians seated on the assembly's benches, the speaker at the rostrum, bathers.
## Plain data first (posts - where they are: the plan and the builder read the same), then the building (build: on
## the town's worker).

const C := 4.0                  # m: the building kit's cell (BuildKit.CELL)
const LV := 3.2                 # m: a storey (BuildKit.WALL_H)
const FL := 0.15                # m: a floor over the ground (CosmosTown.FLOOR)
const SLAB := 0.22              # m: a slab (BuildKit.SLAB)
## The halls (town-local, the palace at 0): [x0, z0 (the first cell's corner - the walls' middle lines), cells along x,
## cells along z, storeys, y0 (its floor's foot: a raised one is a podium), its coffered ceiling's underside (under the
## roof: what's under it indoors - CosmosSolids.indoors, a roof within 6 m: no rain in the throne room, nor in a pool)].
const WEST := [-34.15, -26.0, 4, 13, 3, 0.0, 6.0]
const EAST := [18.15, -26.0, 4, 13, 3, 0.0, 6.0]
const BATHS := [[-17.25, -26.0, 3, 3, 2, 0.9, 6.05], [5.25, -26.0, 3, 3, 2, 0.9, 6.05]]
const BEAM := 0.15              # m: the ceiling's beams under it (the columns up to them)
const PART := [3, 10]           # (the ranges' partitions: the cell lines at z = -14 and 14 - the great hall between)
## The throne room: its dais (two steps of 0.25), the throne's seat (its middle - the king's place, on the dais).
const DAIS_X := -29.4           # (the upper step's front; the lower step 0.5 m before it)
const DAIS_Y := FL + 0.5
const THRONE := Vector3(-32.55, DAIS_Y, 0.0)
## The assembly's tiers: three, each RISE up and TREAD deep, against its east wall and its north and south walls; the
## floor between (the rostrum on it).
const TIERS := 3
const RISE := 0.44
const TREAD := 1.4
const IN_E := 34.0              # (the east range's east wall's inner face)
const IN_Z := 13.85             # (the partitions' faces, either side of the assembly)
const SIDE_X := 21.0            # (the side tiers' west end)
const BENCH := 0.45             # m: a bench's depth; its seat 0.47 over what it stands on
const ROSTRUM := Vector3(23.3, FL + 0.3, 0.0)   # (where the speaker stands on it - facing the benches, +x)
## A bath's pool (town-local, from the bath's middle): half its size along x and z; its water's surface; its bottom.
const POOL := Vector2(3.5, 2.7)
const WATER_Y := 0.87
## Its people's dress (CosmosModels' recolouring - main, accent, glow; alpha: how much).
const KING_DRESS := [Color(0.42, 0.08, 0.5, 0.95), Color(0.95, 0.78, 0.3, 1.0), Color(1.0, 0.85, 0.45, 0.95)]   # (purple, gold)
const COURT_DRESS := [Color(0.85, 0.7, 0.4, 0.9), Color(0.5, 0.12, 0.1, 1.0), Color(0.95, 0.8, 0.45, 0.8)]   # (saffron, red)
const ROBE_DRESS := [Color(0.94, 0.92, 0.87, 0.92), Color(0.55, 0.12, 0.1, 1.0), Color(0.9, 0.85, 0.7, 0.6)]   # (white, a red border)
const BATH_DRESS := [Color(0.97, 0.96, 0.93, 0.9), Color(0.3, 0.55, 0.78, 1.0), Color(0.85, 0.92, 1.0, 0.5)]   # (linen, blue)


# --- Plain data -------------------------------------------------------------------------

## The palace's entry in a city's civic plan (TownCivic.plan): its ground (the palace's - TownPlaces.built), its posts.
static func entry(seed: int) -> Dictionary:
	return {"role": "palace", "r": Rect2(-36, -30, 72, 60), "parts": [], "posts": posts(seed), "haunts": []}


## The bath `i`'s middle (town-local, the palace at `c`), its floor's height.
static func bath_mid(i: int, c := Vector3.ZERO) -> Vector3:
	var R: Array = BATHS[i]
	return c + Vector3(float(R[0]) + int(R[2]) * C * 0.5, float(R[5]) + FL, float(R[1]) + int(R[3]) * C * 0.5)


## Bath `i`'s pool (town-local Rect2, x z).
static func pool(i: int, c := Vector3.ZERO) -> Rect2:
	var m := bath_mid(i, c)
	return Rect2(m.x - POOL.x, m.z - POOL.y, POOL.x * 2.0, POOL.y * 2.0)


## Tier `j`'s top (0: the floor).
static func tier_y(j: int) -> float:
	return FL + j * RISE


## The assembly's seats: [at (on the tier, the seat's middle), facing] - the east rows first, then the side rows.
static func seats() -> Array:
	var out: Array = []
	for r in TIERS + 1:
		var y := tier_y(r)
		var xr := IN_E - (TIERS - r) * TREAD   # (this row's back: the next tier's riser - the wall for the top one)
		var zr := IN_Z - (TIERS - r) * TREAD
		for z: float in [-6.6, -3.3, 0.0, 3.3, 6.6]:
			out.append([Vector3(xr - BENCH * 0.5, y, z), Vector3.LEFT])
		for sd: float in [-1.0, 1.0]:
			for x: float in [22.6, 25.2, 27.8]:
				out.append([Vector3(x, y, sd * (zr - BENCH * 0.5)), Vector3(0, 0, -sd)])
	return out


## Where its people are: [who, at (town-local - on what they stand or sit on), facing (level)] - the same every visit
## (`seed`: the city's). Seated: the king, the politicians, a bather (TownCivic: SEATED).
static func posts(seed: int) -> Array:
	var out: Array = []
	out.append(["king", THRONE, Vector3.RIGHT])
	for sd: float in [-1.0, 1.0]:
		out.append(["royal_guard", Vector3(-31.0, DAIS_Y, sd * 2.4), Vector3.RIGHT])   # (by the throne)
	for sd: float in [-1.0, 1.0]:
		out.append(["royal_guard", Vector3(-17.05, 0.0, sd * 1.7), Vector3.RIGHT])   # (at the throne room's door, in the colonnade)
	for sd: float in [-1.0, 1.0]:
		out.append(["courtier", Vector3(-26.6, FL, sd * 2.5), Vector3(-0.6, 0.0, -sd * 0.8)])   # (before the dais, turned to the throne)
	out.append(["speaker", ROSTRUM, Vector3.RIGHT])
	var all := seats()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "assembly"])
	var pick: Array = []
	while pick.size() < 8:
		var k := rng.randi() % all.size()
		if not k in pick:
			pick.append(k)
	pick.sort()
	for k: int in pick:
		out.append(["politician", all[k][0], all[k][1]])
	var w := bath_mid(0)
	var e := bath_mid(1)
	out.append(["bather", Vector3(w.x - 1.4, FL, w.z), Vector3.RIGHT])   # (in the pool, waist deep)
	out.append(["bather_seated", Vector3(w.x - 1.75, w.y, w.z - 5.6), Vector3.BACK])   # (on the bench along its north wall)
	out.append(["bather", Vector3(e.x + 0.6, FL, e.z + 0.4), Vector3.LEFT])
	return out


# --- The building (CosmosTown.Builder `b` - on its worker) --------------------------------

## Built round the court (the palace at `c`): the ranges, the baths, what's in them.
static func build(b, c: Vector3) -> void:
	var pb: String = b._bid
	var gaps: Array = []   # (the politicians' places on the benches: no solid there - they sit in them)
	for e: Dictionary in (b.plan as Dictionary).get("civic", []):
		if str(e.get("role", "")) == "palace":
			for p: Array in e["posts"]:
				if str(p[0]) == "politician":
					gaps.append(c + (p[1] as Vector3))
	# The west range: the throne room between the guard room (north) and the antechamber (south).
	b.sub(pb, "throne_room", c + Vector3(-26.15, 0, 0))
	var wt := _shell(b, c, WEST, "throne", [[1, 6], [0, 1], [0, 11]], [[PART[0], 3], [PART[1], 3]])
	_throne_room(b, c, c.y + float(WEST[6]) - BEAM)
	_guard_room(b, c)
	_antechamber(b, c)
	# The east range: the assembly between the archive (north) and the council chamber (south).
	b.sub(pb, "assembly", c + Vector3(26.15, 0, 0))
	var et := _shell(b, c, EAST, "throne", [[0, 6], [1, 1], [1, 11]], [[PART[0], 0], [PART[1], 0]])
	_assembly(b, c, gaps)
	_archive(b, c)
	_council(b, c)
	_porch(b, c + Vector3(18.0, 0.08, 0.0), Vector3.LEFT)   # (the assembly's door: a porch of two columns onto the court)
	# The baths.
	for i in BATHS.size():
		b.sub(pb, "baths%d" % (i + 1), bath_mid(i, c))
		var bt := _shell(b, c, BATHS[i], "wing", [[3, 1]], [], pool(i, c))
		_bath(b, c, i, bt, c.y + float(BATHS[i][6]) - BEAM)
	# The ranges' roofs, the empire's way: Ionia's gables (Athens' the crown's); the Cyclades' domes.
	for ri in 2:
		var R: Array = [WEST, EAST][ri]
		var y: float = [wt, et][ri]
		var mn := Vector2(c.x + float(R[0]), c.z + float(R[1])) - Vector2(0.15, 0.15)
		var mx := mn + Vector2(int(R[2]) * C + 0.3, int(R[3]) * C + 0.3)
		match str(b.emp):
			"ionia":
				b.gable(mn, mx, y + 0.5, (mx.x - mn.x) * 0.2)
			"cyclades":
				b.dome(Vector3((mn.x + mx.x) * 0.5, y, (mn.y + mx.y) * 0.5), 5.2, CosmosTown.RED)
		(load(CosmosTown.FORM) as GDScript).call("range_roof", b, mn, mx, y)


## A hall of the palace (`R`: one of WEST / EAST / BATHS): the building kit's walls in the town's style, `R[4]` storeys
## high with no floors between (a band of stone where they'd be), a floor (a podium from the ground when raised, cut
## round `hole` - a pool), a coffered ceiling inside at `R[6]` (each room's, between its partitions), a flat roof, its
## parapet and crown. `doors`: [[side (0 -x, 1 +x, 2 -z,
## 3 +z), cell]...] - doorways (with their leaves: the town's doors); `parts`: partitions across it [[cell line along z,
## the doorway's cell]...]. Windows: a tall hall's (three storeys) top storey's every other cell - a lower one lit from
## its roof (nothing on its walls crosses an opening: Sparta's shields, Mycenae's band on its second storey). Its roof's
## height.
static func _shell(b, c: Vector3, R: Array, kind: String, doors: Array, parts: Array, hole := Rect2()) -> float:
	var x0 := c.x + float(R[0])
	var z0 := c.z + float(R[1])
	var nx := int(R[2])
	var nz := int(R[3])
	var lv := int(R[4])
	var y0 := float(R[5])
	var base := y0 + FL
	var top := base + lv * LV
	var mn := Vector2(x0, z0)
	var mx := mn + Vector2(nx * C, nz * C)
	var at := func(i: float, j: float, y: float) -> Vector3:
		return Vector3(x0 + i * C, y, z0 + j * C)
	var o3 := BuildKit.WALL_T * 0.5
	var f0 := mn - Vector2(o3, o3)
	var f1 := mx + Vector2(o3, o3)
	# Its floor (a raised one a podium on the ground: stone round its foot), its roof.
	var holes: Array = [] if hole.size == Vector2.ZERO else [hole]
	for q: Rect2 in TownPlaces.cut(Rect2(f0, f1 - f0), holes):
		b.box(Vector3(q.position.x, 0.0 if y0 > 0.0 else base - SLAB, q.position.y), Vector3(q.end.x, base, q.end.y), CosmosTown.PALE, true, 2)
	if y0 > 0.0:
		b.ring(f0, f1, 0.0, base - 0.05, 0.08, CosmosTown.STONE)
	b.box(Vector3(f0.x, top - SLAB, f0.y), Vector3(f1.x, top, f1.y), CosmosTown.ROOF, true)
	if R.size() > 6:   # (its ceiling, a room at a time between its partitions: a slab, beams under it both ways - coffers)
		var cy := c.y + float(R[6])
		var zs: Array = [mn.y + o3]
		for p: Array in parts:
			zs.append_array([z0 + int(p[0]) * C - o3, z0 + int(p[0]) * C + o3])
		zs.append(mx.y - o3)
		for k in range(0, zs.size(), 2):
			var za: float = zs[k]
			var zb: float = zs[k + 1]
			b.box(Vector3(mn.x + o3, cy, za), Vector3(mx.x - o3, cy + 0.24, zb), CosmosTown.PALE, true, 1)
			var nb := int((mx.x - mn.x) / 2.0)
			for i in range(1, nb):
				var x := mn.x + i * (mx.x - mn.x) / nb
				b.box(Vector3(x - 0.12, cy - BEAM, za), Vector3(x + 0.12, cy, zb), CosmosTown.WOOD, false, 1)
			var nz2 := int((zb - za) / 2.0)
			for i in range(1, nz2):
				var z := za + i * (zb - za) / nz2
				b.box(Vector3(mn.x + o3, cy - BEAM, z - 0.12), Vector3(mx.x - o3, cy, z + 0.12), CosmosTown.WOOD, false, 1)
	# Between its storeys: a band of stone round its walls and across its partitions (no floor).
	for st in range(1, lv):
		var y := base + st * LV
		var g := 0.04
		b.ring(f0 + Vector2(BuildKit.WALL_T, BuildKit.WALL_T), f1 - Vector2(BuildKit.WALL_T, BuildKit.WALL_T), y - SLAB, y, BuildKit.WALL_T + g, CosmosTown.PALE)
		for p: Array in parts:
			var z := z0 + int(p[0]) * C
			b.box(Vector3(f0.x, y - SLAB, z - o3 - g), Vector3(f1.x, y, z + o3 + g), CosmosTown.PALE, false)
	# Its walls: the kit's pieces, a storey at a time.
	var pcs: Array = []
	var names: Array = []
	for st in lv:
		var y := base + st * LV
		for side in 4:
			var n := nz if side < 2 else nx
			for k in n:
				var e: Vector3
				var r: int
				match side:
					0: e = at.call(0, k + 0.5, y); r = 9
					1: e = at.call(nx, k + 0.5, y); r = 3
					2: e = at.call(k + 0.5, 0, y); r = 6
					_: e = at.call(k + 0.5, nz, y); r = 0
				var t := "wall"
				if st == 0 and doors.any(func(d): return int(d[0]) == side and int(d[1]) == k):
					t = "doorway"
				elif st == lv - 1 and lv >= 3 and k % 2 == 1:
					t = "window"
				pcs.append({"t": t, "p": [e.x, e.y, e.z], "r": r, "m": 1, "s": b.emp, "c": 0})
				names.append([t, e, [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][side]])
		for p: Array in parts:
			for k in nx:
				var e2: Vector3 = at.call(k + 0.5, int(p[0]), y)
				var t2 := "doorway" if st == 0 and k == int(p[1]) else "wall"
				pcs.append({"t": t2, "p": [e2.x, e2.y, e2.z], "r": 0, "m": 1, "s": b.emp, "c": 0})
				names.append([t2, e2, Vector3.UP])
	var rich: bool = b.emp == "minoa"
	var hue: int = b._wall_hue(mn, kind) if rich else 0
	for qi in pcs.size():
		var q: Dictionary = pcs[qi]
		var v0: int = b.verts.size()
		var res := BuildKit.emit(b, q, false, false)
		for so in res["solids"]:
			b.solids.append(so)
		if str(q["t"]) == "window":
			TownLamps.window(b, names[qi][1], names[qi][2], 1.0, base)   # (lamplight behind some by night - TownLamps)
		if rich:
			b._repaint(v0, float(q["p"][1]), hue, str(q["t"]) != "wall")
			b._dress_piece(str(q["t"]), names[qi][1], names[qi][2], base, kind)
	for pt in BuildPlan.new(pcs, false).posts():
		var lb = CosmosTown.Builder.new()
		lb.rng.seed = b.rng.randi()
		BuildKit.post(lb, Vector3(0, (pt[0] as Vector3).y, 0), float(pt[1]), int(pt[2]), b.emp)
		BuildKit.merge(b, lb, int(pt[4]), pt[0])
	for d: Array in doors:   # (its doorways: the town's doors hang their leaves in them)
		var k := int(d[1])
		var dp: Vector3 = [at.call(0, k + 0.5, base), at.call(nx, k + 0.5, base), at.call(k + 0.5, 0, base), at.call(k + 0.5, nz, base)][int(d[0])]
		b.doors.append([dp, [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][int(d[0])], 1.0])
	for p: Array in parts:
		var dp2: Vector3 = at.call(int(p[1]) + 0.5, int(p[0]), base)
		b.doors.append([dp2, Vector3.BACK if int(p[0]) > nz / 2 else Vector3.FORWARD, 1.0])
	# Outside: the parapet (Minoa's frieze of beam ends under a pale coping), the beam ends, the empire's crown.
	var o := Vector2(o3, o3)
	if rich:
		b.ring(mn - o, mx + o, top, top + 0.3, 0.2, CosmosTown.FRIEZE)
		b.ring(mn - o, mx + o, top + 0.3, top + 0.5, 0.3, CosmosTown.PALE)
	else:
		b.ring(mn - o, mx + o, top, top + 0.5, 0.25, CosmosTown.ROOF)
	b._beam_ends(mn - o, mx + o, top - SLAB - 0.62)
	b._crown(mn - o, mx + o, base + LV if lv > 1 else base, top, kind)   # (Sparta's shields, Mycenae's band: on its second storey - over its doors)
	if not rich:
		(load(CosmosTown.FORM) as GDScript).call("walls", b, mn, mx, y0, base, top, names.filter(func(q: Array): return absf((q[2] as Vector3).y) < 0.5))
	if rich:   # (its outside's trim, towers, gallery, its roof's hall: town_facade.gd)
		var outer: Array = []
		for q: Array in names:
			if absf((q[2] as Vector3).y) < 0.5:
				outer.append([q[0], q[1], q[2]])
		var towers: Array = ([0, 1] if x0 < c.x - 20.0 else [2, 3]) if lv >= 3 else []   # (the ranges' outer corners)
		(load(CosmosTown.FACADE) as GDScript).call("range_of", b, mn, mx, y0, lv, top, doors, outer, towers)
		b._dress_block(mn, mx, y0, top, kind, -1, 0, true)
	return top


## A porch before a door in a wall facing `out` (`at`: the wall's face at the door, on the ground): two columns either
## side of the way in, an entablature over them back to the wall, the empire's band on its face.
static func _porch(b, at: Vector3, out: Vector3) -> void:
	var rt := Vector3.UP.cross(out).normalized()
	var h := FL + LV - 0.08
	for sd: float in [-1.0, 1.0]:
		b.column(at + out * 1.4 + rt * (sd * 2.2), h, 0.32, b.emp == "minoa")
	var a := at + rt * 2.7 + Vector3(0, h, 0)
	var e := at - rt * 2.7 + out * 1.85 + Vector3(0, h + 0.4, 0)
	b.box(a, e, CosmosTown.PALE, false)
	b.box(at + rt * 2.7 + out * 1.85 + Vector3(0, h + 0.05, 0) + out * 0.02, at - rt * 2.7 + out * 1.83 + Vector3(0, h + 0.35, 0), CosmosTown.FRESCO, false)


## A row of seats: a bench along x (`along_x`) or z from `u0` to `u1` (on it), its middle line `w` across, standing on
## `y` - solid but where someone sits (`gaps`: points - the 0.8 m about each left free).
static func _benches(b, along_x: bool, u0: float, u1: float, w: float, y: float, gaps: Array) -> void:
	var P := func(u: float, v: float, h: float) -> Vector3:
		return Vector3(u, h, v) if along_x else Vector3(v, h, u)
	var hd := BENCH * 0.5
	b.box(P.call(u0, w - hd, y + 0.36), P.call(u1, w + hd, y + 0.47), CosmosTown.PALE, false)
	var n := maxi(1, int((u1 - u0) / 1.6))
	for i in n + 1:   # (its stone legs)
		var u := lerpf(u0 + 0.12, u1 - 0.12, float(i) / n)
		b.box(P.call(u - 0.1, w - hd + 0.06, y), P.call(u + 0.1, w + hd - 0.06, y + 0.36), CosmosTown.STONE, false, 1 | 2)
	var spans: Array = [[u0, u1]]
	for g: Vector3 in gaps:
		var gu := g.x if along_x else g.z
		var gw := g.z if along_x else g.x
		if absf(gw - w) > 0.3 or absf(g.y - y) > 0.2:
			continue
		var next: Array = []
		for s: Array in spans:
			if gu + 0.4 <= float(s[0]) or gu - 0.4 >= float(s[1]):
				next.append(s)
				continue
			if gu - 0.4 > float(s[0]):
				next.append([s[0], gu - 0.4])
			if gu + 0.4 < float(s[1]):
				next.append([gu + 0.4, s[1]])
		spans = next
	for s: Array in spans:
		var a: Vector3 = P.call(float(s[0]), w - hd, y)
		var e: Vector3 = P.call(float(s[1]), w + hd, y + 0.47)
		b.solids.append(AABB(a.min(e), (e - a).abs()))


## The throne room (the west range's middle, its ceiling's beams at `top`): the dais, the throne, the columns, the carpet.
static func _throne_room(b, c: Vector3, top: float) -> void:
	var red := CosmosTown.RED
	# The dais: two steps across the back wall, a band of the empire's pattern round the upper one.
	b.box(c + Vector3(-34.0, FL, -5.6), c + Vector3(DAIS_X + 0.5, FL + 0.25, 5.6), CosmosTown.STONE, true, 2)
	b.box(c + Vector3(-34.0, FL + 0.25, -5.0), c + Vector3(DAIS_X, DAIS_Y, 5.0), CosmosTown.STONE, true, 2)
	b.box(c + Vector3(DAIS_X - 0.01, FL + 0.3, -5.01), c + Vector3(DAIS_X + 0.01, DAIS_Y - 0.04, 5.01), CosmosTown.FRESCO, false, 1 | 2)
	# The throne: a gypsum seat (the king in it - not solid there), its high back with a gilt crest, arms, a red cushion.
	var s := c + THRONE
	b.box(s + Vector3(-0.32, 0, -0.42), s + Vector3(0.3, 0.42, 0.42), CosmosTown.PALE, false)
	b.box(s + Vector3(-0.3, 0.42, -0.38), s + Vector3(0.28, 0.47, 0.38), red, false, 2)
	b.box(s + Vector3(-0.56, 0, -0.55), s + Vector3(-0.32, 2.3, 0.55), CosmosTown.PALE)
	b.lathe(s + Vector3(-0.44, 2.3, 0), [Vector2(0.5, 0.0), Vector2(0.42, 0.18), Vector2(0.12, 0.42), Vector2(0.0, 0.5)], 8, CosmosTown.GILT, false)
	for sd: float in [-1.0, 1.0]:
		b.box(s + Vector3(-0.32, 0, sd * 0.42), s + Vector3(0.32, 0.72, sd * 0.56), CosmosTown.PALE)
		b.box(s + Vector3(-0.34, 0.72, sd * 0.4), s + Vector3(0.36, 0.78, sd * 0.58), CosmosTown.GILT, false)
	# Either side of it a column up to the roof; over it the royal hangings (Minoa's: the bull leapers).
	for sd: float in [-1.0, 1.0]:
		b.column(c + Vector3(-33.0, DAIS_Y, sd * 3.5), top - c.y - DAIS_Y, 0.34, b.emp == "minoa")
	var wall := c + Vector3(-34.0 + 0.02, 0, 0)
	if b.emp == "minoa":
		b.hang(CosmosTown.P_BULL, wall + Vector3(0, 4.5, 0), 4.0, 2.0, Vector3.RIGHT)
	else:
		b.shield(wall + Vector3(0.04, 4.5, 0), Vector3.RIGHT, 0.8)
	for sd: float in [-1.0, 1.0]:
		b.hang(CosmosTown.P_BANNER if b.emp == "minoa" else CosmosTown.P_CLOTH, wall + Vector3(0, 4.5, sd * 2.4), 1.0, 2.4, Vector3.RIGHT)
	# Two rows of columns down the hall, up to the roof.
	for x: float in [-30.2, -26.2, -22.2]:
		for sd: float in [-1.0, 1.0]:
			b.column(c + Vector3(x, FL, sd * 6.5), top - c.y - FL, 0.42, b.emp == "minoa")
	# The carpet from the door to the dais, a medallion in it; braziers before the dais; benches along the walls,
	# hangings over them.
	b.box(c + Vector3(DAIS_X + 0.5, FL, -0.9), c + Vector3(-18.3, FL + 0.02, 0.9), red, false, 2)
	var mc := c + Vector3(-23.6, FL + 0.03, 0)
	b.picture(CosmosTown.P_MEDALLION, mc + Vector3(-0.85, 0, 0.85), mc + Vector3(0.85, 0, 0.85), mc + Vector3(0.85, 0, -0.85), mc + Vector3(-0.85, 0, -0.85), Vector3.UP)
	for sd: float in [-1.0, 1.0]:
		b.brazier(c + Vector3(-28.3, FL, sd * 4.4), 1.0)
		for x: float in [-29.6, -22.8]:
			b.bench(c + Vector3(x, FL, sd * (IN_Z - 0.4)), true, 4.2)
			b.hang(CosmosTown.P_CLOTH if b.emp != "minoa" else CosmosTown.P_LILIES, c + Vector3(x, 2.4, sd * (IN_Z - 0.02)), 3.0 if b.emp == "minoa" else 1.0, 1.5 if b.emp == "minoa" else 2.0, Vector3(0, 0, -sd))


## The guard room (the west range's north end): shields on its walls, benches, a rack of spears, braziers.
static func _guard_room(b, c: Vector3) -> void:
	var z0 := -25.85
	var z1 := -14.15
	for x: float in [-32.0, -28.0, -24.0, -20.0]:
		b.shield(c + Vector3(x, 2.2, z0 + 0.05), Vector3.BACK, 0.55)
	b.bench(c + Vector3(-26.0, FL, z0 + 0.4), true, 6.0)
	b.bench(c + Vector3(-18.7, FL, -20.0), false, 4.0)
	for k in 6:   # (the rack: a beam on two posts, spears leant on it)
		var x := -31.0 + k * 0.5
		b.box(c + Vector3(x - 0.02, FL, z1 - 0.55), c + Vector3(x + 0.02, FL + 2.4, z1 - 0.5), CosmosTown.WOOD, false)
		b.box(c + Vector3(x - 0.05, FL + 2.2, z1 - 0.56), c + Vector3(x + 0.05, FL + 2.45, z1 - 0.49), CosmosTown.TRIM, false)
	b.box(c + Vector3(-31.4, FL + 1.5, z1 - 0.5), c + Vector3(-28.1, FL + 1.6, z1 - 0.3), CosmosTown.WOOD)
	for sd: float in [-1.0, 1.0]:
		b.brazier(c + Vector3(-26.0 + sd * 5.0, FL, -20.0), 0.9)


## The antechamber (the west range's south end): couches along its walls, planters, hangings, a brazier.
static func _antechamber(b, c: Vector3) -> void:
	var z1 := 25.85
	for x: float in [-30.5, -23.5]:
		b.bench(c + Vector3(x, FL, z1 - 0.4), true, 4.0)
		b.box(c + Vector3(x - 2.0, FL + 0.47, z1 - 0.62), c + Vector3(x + 2.0, FL + 0.52, z1 - 0.18), CosmosTown.RED, false, 2)   # (cushions)
		b.hang(CosmosTown.P_LILIES if b.emp == "minoa" else CosmosTown.P_CLOTH, c + Vector3(x, 2.3, z1 - 0.02), 3.0 if b.emp == "minoa" else 1.0, 1.5 if b.emp == "minoa" else 2.0, Vector3.FORWARD)
	for x: float in [-33.2, -18.9]:
		b.planter(c + Vector3(x, FL, 15.0), 1, 1.0)
		b.planter(c + Vector3(x, FL, 25.0), 0, 1.0)
	b.brazier(c + Vector3(-26.0, FL, 20.0), 1.0)


## The assembly (the east range's middle): its tiers of benches round the floor, the rostrum and its lectern.
static func _assembly(b, c: Vector3, gaps: Array) -> void:
	var st := CosmosTown.STONE
	for j in range(1, TIERS + 1):
		var y := tier_y(j)
		var xe := IN_E - (TIERS - j + 1) * TREAD
		var zs := IN_Z - (TIERS - j + 1) * TREAD
		b.box(c + Vector3(xe, FL, -IN_Z), c + Vector3(IN_E, y, IN_Z), st, true, 2)
		for sd: float in [-1.0, 1.0]:
			b.box(c + Vector3(SIDE_X, FL, sd * zs), c + Vector3(xe, y, sd * IN_Z), st, true, 2)
		b.box(c + Vector3(xe - 0.01, y - 0.12, -zs - 0.01), c + Vector3(xe + 0.01, y - 0.02, zs + 0.01), CosmosTown.FRESCO, false, 1 | 2)   # (a band on each riser)
	for r in TIERS + 1:   # (a row of benches on each, against the riser behind it - the wall for the top one)
		var y := tier_y(r)
		var xr := IN_E - (TIERS - r) * TREAD
		var zr := IN_Z - (TIERS - r) * TREAD
		_benches(b, false, c.z - zr + BENCH, c.z + zr - BENCH, c.x + xr - BENCH * 0.5, c.y + y, gaps)
		for sd: float in [-1.0, 1.0]:
			_benches(b, true, c.x + SIDE_X + 0.3, c.x + xr - BENCH - 0.1, c.z + sd * (zr - BENCH * 0.5), c.y + y, gaps)
	# The rostrum: a low platform, steps all round (0.3 up), the lectern before the speaker (solid only at its far side).
	var R := c + Vector3(ROSTRUM.x, FL, 0)
	b.box(R + Vector3(-1.1, 0, -1.3), R + Vector3(1.3, 0.3, 1.3), st, true, 2)
	b.box(R + Vector3(-1.12, 0.22, -1.32), R + Vector3(1.32, 0.3, 1.32), CosmosTown.FRESCO, false, 1 | 2)
	b.box(R + Vector3(0.28, 0.3, -0.42), R + Vector3(0.62, 1.22, 0.42), CosmosTown.WOOD, false)
	b.box(R + Vector3(0.22, 1.22, -0.48), R + Vector3(0.66, 1.3, 0.48), CosmosTown.TRIM, false)
	b.solids.append(AABB(R + Vector3(0.48, 0.3, -0.42), Vector3(0.14, 1.0, 0.84)))
	# Braziers on the floor; the empire's hangings on the wall behind the speaker.
	for sd: float in [-1.0, 1.0]:
		b.brazier(c + Vector3(19.4, FL, sd * 7.6), 1.0)
		b.hang(CosmosTown.P_BANNER if b.emp == "minoa" else CosmosTown.P_CLOTH, c + Vector3(18.3 + 0.02, 2.4, sd * 4.0), 1.0, 2.2, Vector3.RIGHT)
	b.hang(CosmosTown.P_SHIELDS if b.emp == "minoa" else CosmosTown.P_CLOTH, c + Vector3(IN_E - 0.02, 4.3, 0), 4.0 if b.emp == "minoa" else 1.2, 2.0 if b.emp == "minoa" else 2.6, Vector3.LEFT)


## The archive (the east range's north end): shelves of clay tablets along its walls, a table, a lamp.
static func _archive(b, c: Vector3) -> void:
	var z0 := -25.85
	for x0: float in [20.0, 26.5]:
		for k in 4:   # (a shelf: four boards on end posts, tablets on them)
			var y := FL + 0.3 + k * 0.5
			b.box(c + Vector3(x0, y, z0), c + Vector3(x0 + 5.5, y + 0.05, z0 + 0.5), CosmosTown.WOOD, false)
			for i in 9:
				var x := x0 + 0.3 + i * 0.6
				b.box(c + Vector3(x, y + 0.05, z0 + 0.1), c + Vector3(x + 0.35, y + 0.3, z0 + 0.4), CosmosTown.PALE, false, 2)
		for x: float in [x0, x0 + 5.45]:
			b.box(c + Vector3(x, FL, z0), c + Vector3(x + 0.05, FL + 2.2, z0 + 0.5), CosmosTown.WOOD, false)
		b.solids.append(AABB(c + Vector3(x0, FL, z0), Vector3(5.5, 2.2, 0.5)))
	b.box(c + Vector3(24.0, FL, -20.8), c + Vector3(28.0, FL + 0.78, -19.2), CosmosTown.STONE)
	b.box(c + Vector3(24.5, FL + 0.78, -20.5), c + Vector3(25.3, FL + 0.82, -19.9), CosmosTown.PALE, false, 2)
	b.brazier(c + Vector3(31.5, FL, -16.5), 0.9)


## The council chamber (the east range's south end): a long table, benches either side of it, hangings, braziers.
static func _council(b, c: Vector3) -> void:
	b.box(c + Vector3(22.0, FL, 19.3), c + Vector3(31.0, FL + 0.76, 20.7), CosmosTown.STONE)
	b.box(c + Vector3(21.9, FL + 0.76, 19.2), c + Vector3(31.1, FL + 0.82, 20.8), CosmosTown.TRIM, false)
	for sd: float in [-1.0, 1.0]:
		b.bench(c + Vector3(26.5, FL, 20.0 + sd * 1.45), true, 8.0)
	for x: float in [24.0, 29.0]:
		b.hang(CosmosTown.P_SHIELDS if b.emp == "minoa" else CosmosTown.P_CLOTH, c + Vector3(x, 2.4, 25.83), 3.0 if b.emp == "minoa" else 1.0, 1.5 if b.emp == "minoa" else 2.0, Vector3.FORWARD)
	b.brazier(c + Vector3(20.0, FL, 24.6), 0.9)
	b.brazier(c + Vector3(33.0, FL, 24.6), 0.9)


## Bath `i` (its roof `top`, its ceiling's beams at `beams`): the pool sunk in its floor - its lining, a coping round it, the steps down at its far end,
## its water -, columns round it, a bench along the back wall, a fresco of dolphins over it, jars, braziers, the steps up
## to its door from the court, a light well on its roof.
static func _bath(b, c: Vector3, i: int, top: float, beams: float) -> void:
	var m := bath_mid(i, c)
	var fy := m.y   # (its floor)
	var P := pool(i, c)
	var x0 := P.position.x
	var x1 := P.end.x
	var z0 := P.position.y
	var z1 := P.end.y
	var sd := 1.0 if i == 0 else -1.0   # (the steps down: at its end by the gateway)
	b.box(Vector3(x0, 0.0, z0), Vector3(x1, FL, z1), CosmosTown.PALE, true, 2)   # (its bottom)
	var t := 0.03   # (a band of the empire's pattern round its sides, under the edge)
	b.ring(Vector2(x0 + t, z0 + t), Vector2(x1 - t, z1 - t), fy - 0.3, fy - 0.02, t, CosmosTown.FRESCO)
	b.ring(Vector2(x0, z0), Vector2(x1, z1), fy, fy + 0.04, 0.3, CosmosTown.TRIM)   # (the coping)
	var sx := x0 if sd < 0.0 else x1   # (the steps: two treads down from the floor at that end)
	b.box(Vector3(sx - sd * 1.5, FL, z0), Vector3(sx, 0.42, z1), CosmosTown.PALE, true, 2)
	b.box(Vector3(sx - sd * 0.9, 0.42, z0), Vector3(sx, 0.73, z1), CosmosTown.PALE, true, 2)
	var col := Color(CosmosTown.WATER / 255.0, 0.2, 0.0)
	b.quad(Vector3(x0, WATER_Y, z0), Vector3(x1, WATER_Y, z0), Vector3(x1, WATER_Y, z1), Vector3(x0, WATER_Y, z1), Vector3.UP, col)
	# Columns round the pool, up to the roof.
	for qx: float in [x0 - 0.9, x1 + 0.9]:
		for qz: float in [z0 - 0.9, z1 + 0.9]:
			b.column(Vector3(qx, fy, qz), beams - fy, 0.3, b.emp == "minoa")
	# The bench along the back wall (a bather on it - not solid there), the dolphins over it; jars and braziers.
	var bz := m.z - 5.85 + 0.25
	var seated := Vector3(m.x - 1.75, fy, bz) if i == 0 else Vector3.INF
	_benches(b, true, m.x - 4.0, m.x + 4.0, bz, fy, [seated])
	b.hang(CosmosTown.P_DOLPHINS, Vector3(m.x, fy + 2.4, m.z - 5.85 + 0.02), 5.0, 2.5, Vector3.BACK)
	for qx: float in [m.x - 5.2, m.x + 5.2]:
		b._jar(Vector3(qx, fy, m.z + 5.1))
		b.brazier(Vector3(qx, fy, m.z - 5.0), 0.85)
	if b.emp != "minoa":   # (Minoa's: the light well its roof's dress gives it)
		b.skylight(Vector3(m.x, top, m.z), 1.4)
	# The steps up to its door from the court.
	var dz := m.z + 6.0 + BuildKit.WALL_T * 0.5
	b.stairs(Vector3(m.x, 0.0, dz + 2.0), Vector3(0, 0, -1), 5, 3.0, fy / 5.0, 0.4)   # (five low steps: easy going)


# --- Its people's talk (TownCivic.talk asks: Cosmos.converse - lines, then choices) -----------

const COURT := ["The king rose early today. A good sign - or a very bad one. We'll know by supper.",
	"Have you tried the baths? Warm water at dawn, the city's gossip by noon - the best-kept secret of the court.",
	"The assembly has argued over the harbour dues for a week. The king will settle it in a sentence.",
	"Bow when you reach the carpet's end, not before. Visitors who bow at the door look like they've dropped something."]
const DEBATE := ["The harbour dues must come down - every ship we turn away docks with our rivals instead.",
	"More guards on the roads, I say. A caravan that never arrives pays no taxes.",
	"The aqueduct first, the new walls after. A city dies of thirst before it dies of siege.",
	"My colleague across the floor would sell the grain stores to buy a statue of himself.",
	"Mining rights in the hills should go to the city, not to whoever digs first.",
	"The temple asks for more silver every season. The gods, I notice, never ask in person."]
const MOTION := ["Citizens of %s! The motion before the assembly: that the harbour dues be halved for a year. Who speaks against?",
	"Order! Order. The motion before the assembly of %s: two hundred drachmas for the roads. The benches will hear both sides.",
	"The assembly of %s will come to order. Today's motion: a new well in the lower town. Speakers, keep it short."]
const BATH := ["Mind the steps - the bottom one's slippery. Then lie back and forget the city for an hour.",
	"The king's own water, warmed over braziers since dawn. Best thing in the palace, and nobody guards it.",
	"Half the city's business is settled in this pool. The other half in the assembly - and that's the louder half."]


## Talking to one of the palace's people `x` (town `t`).
static func talk(cosmos: Node, x: Node, t: Node) -> void:
	var who := str(x.get_meta("civic_who", ""))
	var me := str(x.label)
	var town := str(t.site.get("name", ""))
	var emp := str(t.site.get("empire", ""))
	var k := absi(hash(str(x.get_meta("civic", ""))))
	var bye := ["Farewell", func(): cosmos.converse([[me, "Go well."]], [])]
	match who:
		"king":   # (the town's law: what you owe its empire paid to him - CosmosLaw)
			var owed := CosmosLaw.empire_fine(emp)
			if owed > 0:
				var choices: Array = CosmosLaw.pay_choices(emp, func(words: String): cosmos.converse([[me, words]], []))
				choices.append(bye)
				cosmos.converse([[me, "You stand before my throne owing the %s %d drachmas. Pay my treasury and %s deals with you again." % [CosmosLaw.people_of(emp), owed, town]]], choices)
				return
			cosmos.converse([[me, "Welcome to the palace of %s. I am its king: its roads, its market, its guard and its law are mine to keep - and every quarrel in the city ends before this throne." % town]],
				[["Who are you?", func(): cosmos.converse([[me, "%s. My fathers sat on this throne before me, and the %s confirm each of us in turn. I keep the city's peace and its accounts - the second is harder." % [str(me.get_slice(",", 0)), CosmosLaw.people_of(emp)]]], [bye])],
				["How fares the city?", func(): cosmos.converse([[me, "The market's busy, the cells are not empty, the harvest will do."], [me, cosmos.call("_port_news")]], [bye])],
				["The assembly?", func(): cosmos.converse([[me, "Across the court my politicians argue the city's business from dawn to dusk. They advise; I decide - and most evenings they find they agreed with me all along."]], [bye])],
				bye])
		"royal_guard":
			cosmos.converse([[me, "The king holds court. Keep your voice low and your hands where I can see them."]], [])
		"courtier":
			cosmos.converse([[me, COURT[k % COURT.size()]]], [])
		"politician":
			cosmos.converse([[me, DEBATE[k % DEBATE.size()]], [me, "Now hush - the speaker's looking this way."]], [])
		"speaker":
			cosmos.converse([[me, MOTION[k % MOTION.size()] % town]], [])
		_:
			cosmos.converse([[me, BATH[k % BATH.size()]]], [])
