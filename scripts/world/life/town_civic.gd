extends RefCounted
## A town's civic buildings (CosmosTown; no class name - loaded by path: TownPlaces.CIVIC), on lots its plan gives
## over to them (TownPlaces.plan: "civic" - the houses there left off, the rest of the town as it was):
##   a city's palace - its government: no lot of its own (it stands at the city's middle - CosmosTown.Builder.palace),
##     its entry here only its people (town_palace.gd - PALACE): the king on his throne, his guards and courtiers, the
##     politicians on the assembly's benches and the speaker at its rostrum, bathers in its baths;
##   a village's mayor's hall - near its square: a porch of the empire's columns on a
##     stone platform, the hall behind it - a dais at its back with the mayor's chair and desk, a carpet up to it,
##     benches along its walls for those who come to petition, braziers, the empire's hangings (Minoa's: a fresco);
##     a gable and pediment over it all in Athens and Ionia, an attic storey in Minoa, Sparta and Mycenae, a blue
##     dome in the Cyclades;
##   the guardhouse - where the town's guards are based: crossed spears and a shield over its door, braziers on its
##     porch; inside, the front office (the captain's desk, a rack of spears, shields on the wall, a bench) and,
##     through a doorway in a stone partition, the jail: a corridor before a row of cells along the back wall -
##     iron bars, each a barred door (locked), a cot, a bucket, stone walls between them;
##   the market hall - a covered market: an arcade of arches along its front under striped awnings, a raised
##     lantern roof, stalls inside (the squares' - TownSquare.stall: pottery, fruit, cloth, bronze), jars and crates
##     along its walls.
## Their people (Cosmos._town_people asks people_tick): a city's king and his court (the town's law: a fine owed paid
## to him), a village's mayor in his hall, in finery; the guards at the
## guardhouse - its captain at his desk (he takes an empire's fine - CosmosLaw), two at its door, a city's one more
## in the jail's corridor; prisoners in drab in their cells; traders behind the market's stalls. Each stays at
## its post (a wait that never runs out), turns to you when you come near, and talks (prompt / talk: Cosmos).
## All plain data first (plan: their lots, their buildings' cells, where their people stand) - the builder (build)
## and the town's people read the same.
## Live: a town built before these were (no "civic_v" meta - or an older VERSION) is rebuilt in place by Cosmos.

const VERSION := 10   # (10: the roofs' parapets solid - open at the grand staircase's head, a slit by a taller wall bridged; 9: the spiral stairs' wells round - their corners filled, nowhere to be caught under the treads; 8: the temple, the palace (king, assembly, baths), lit windows, the spaceport; 7: houses with rooms - hall, living room, kitchen, study, bedrooms, bathrooms - spiral stairs, their households; 6: big houses, big offices, stairs never at a door; 5: the ore buyer's desk and chair; 2: towns on lava worlds rebuilt without their plants; 3: a city's ore buyer's and local pilot's houses; 4: Minoa's wider canals, their vaults and outlet to the rivers)
const C := 4.0                 # m: the building kit's cell (BuildKit.CELL)
const PALACE := preload("res://scripts/world/life/town_palace.gd")   # (a city's palace: its people's posts)
const SEATED := ["king", "politician", "bather_seated"]   # (sat where they are: the sit clip - a seat under them)
const POSE := {"speaker": "console"}   # (their own clip, standing: the speaker's hands on his lectern)
const ROLES := ["hall", "guard", "market"]
## A city's temple and its priests (town_temple.gd: its plan, its building, its people - asked from here).
const TEMPLE := preload("res://scripts/world/life/town_temple.gd")
## Each one's size in cells: [along its front least, most; deep least, most], and its porch (m before its front wall).
const SIZE := {"hall": [3, 5, 3, 4, 3.4], "guard": [3, 5, 3, 4, 1.8], "market": [3, 7, 2, 3, 0.6]}
const CEIL := 3.13             # m: a storey's ceiling (CosmosTown.FLOOR + BuildKit.WALL_H - BuildKit.SLAB)
const FL := 0.15               # m: its floor (CosmosTown.FLOOR)
const CELL_D := 2.6            # m: a jail cell's depth
const CORRIDOR := 1.9          # m: the jail's corridor before them
## Its people's dress: the mayor's finery, a prisoner's drab (CosmosModels' recolouring - main, accent, glow; alpha: how much).
const MAYOR_DRESS := [Color(0.92, 0.74, 0.32, 0.95), Color(0.42, 0.1, 0.5, 1.0), Color(1.0, 0.85, 0.45, 0.9)]   # (gold, purple)
const PRISONER_DRESS := [Color(0.4, 0.39, 0.36, 0.95), Color(0.55, 0.3, 0.14, 1.0), Color(0.25, 0.22, 0.2, 0.35)]   # (drab, rust)
const CRIMES := [["a cutpurse", "I found that purse on the ground, I swear it. Lying there in the market, waiting for me."],
	["a brawler", "He spilled my wine first. Ask anyone at the tavern - well, anyone who was still standing."],
	["a smuggler", "Salt fish. Barrels of salt fish, that's all they were. Who checks under salt fish?"],
	["a forger", "The seal was a good likeness. Too good, the magistrate said. A craftsman punished for his craft."],
	["a horse thief", "It followed me. I had an apple in my pocket and it followed me. Is that a crime now?"],
	["a deserter", "I stood my watch nine years. One night I walked away from it - and here I am, watched."],
	["a tax dodger", "The collector counted my olive trees twice. I only paid for the ones I could see from my door."]]
const GOODS := ["Fine pots, fired this week - jars for oil, cups for wine, lamps for the dark.",
	"Figs, olives, greens - picked at first light. Taste one; you'll come back for a basket.",
	"Wool and linen, dyed in the empire's colours. Feel the weave - nothing finer this side of the sea.",
	"Bronze: bowls, pins, a good knife - a shield, if you've enemies. Everyone has enemies."]


# --- The plan ----------------------------------------------------------------------------

## The civic buildings of a town of `kind` (P its places so far, `cands` the lots it could give over, `used` the
## ground taken - they join it): [{role, r (the lot, town-local Rect2), front (its street side: 0 -x, 1 +x, 2 -z,
## 3 +z), nl, nd (its cells along the front, deep), porch, o (its door: the front wall's middle), rt, in (its axes:
## along the front, in from it), mn, mx (its walls' footprint), posts ([who, at, facing]...), haunts}].
static func plan(kind: String, seed: int, P: Dictionary, cands: Array, used: Array) -> Array:
	var out: Array = []
	var sq: Array = P["squares"]
	var mid := (sq[0]["r"] as Rect2).get_center() if not sq.is_empty() else Vector2.ZERO
	var city := kind == "city"
	if city:
		out.append(PALACE.entry(seed))   # (a city's government: its palace - no mayor's hall)
	for role in ROLES:
		if role == "hall" and city:
			continue
		# (the hall and the market by the main square, the guardhouse nearer the middle of the town - a city's
		# palace: somewhere between)
		var at: Vector2 = mid if role != "guard" else mid * 0.35
		var e := _pick(role, cands, used, at, seed, city)
		if e.is_empty():
			continue
		used.append(e["r"])
		_geom(e)
		e["posts"] = _posts(e, city, seed)
		e["haunts"] = _haunts(e)
		out.append(e)
	return out


## The lot for `role`: the best of `cands` (single runs of lots on a street) clear of `used` that its building fits on
## (its least cells, odd along its front: its door in the middle) - near `at`, little ground left over; {} none.
static func _pick(role: String, cands: Array, used: Array, at: Vector2, seed: int, city: bool) -> Dictionary:
	var S: Array = SIZE[role]
	var porch: float = S[4]
	var best := {}
	var bs := -INF
	for c: Dictionary in cands:
		if (c["parts"] as Array).size() > 1:
			continue   # (two blocks either side of a street: not one building)
		var r: Rect2 = c["r"]
		if used.any(func(u: Rect2): return u.intersects(r.grow(1.0))):
			continue
		for s in 4:
			if not bool(c["sides"][s]):
				continue
			var F := TownPlaces.Frame.of(r, s)
			var nl := mini(floori((F.L + 0.8) / C), int(S[1]))
			if nl % 2 == 0:
				nl -= 1
			var nd := mini(floori((F.D - porch + 0.8) / C), int(S[3]))
			if nl < int(S[0]) or nd < int(S[2]):
				continue
			var area := nl * nd * C * C
			var waste := r.get_area() - area - nl * C * porch
			var sc := -TownPlaces._dist(at, r) * (0.6 if city else 1.2) - maxf(waste, 0.0) * 0.12 + area * 0.04 \
				+ TownPlaces._roll_rect(seed, r, 40 + ROLES.find(role)) * 6.0
			if sc > bs:
				bs = sc
				best = {"role": role, "r": r, "parts": [r], "front": s, "nl": nl, "nd": nd, "porch": porch}
	return best


## Its building's frame and footprint (whole cells, its front wall `porch` m in from the lot's street edge).
static func _geom(e: Dictionary) -> void:
	var F := TownPlaces.Frame.of(e["r"], int(e["front"]))
	var W: float = int(e["nl"]) * C
	var D: float = int(e["nd"]) * C
	var pr: float = e["porch"]
	var q := F.rect(-W * 0.5, pr, W * 0.5, pr + D)
	e["mn"] = q.position
	e["mx"] = q.end
	e["o"] = F.p(0.0, pr)
	e["rt"] = F.du()
	e["in"] = F.dv()


## A point of building `e` (town-local): `u` along its front from its middle, `v` in from its front wall, `y` up.
static func at(e: Dictionary, u: float, v: float, y := 0.0) -> Vector3:
	return (e["o"] as Vector3) + (e["rt"] as Vector3) * u + (e["in"] as Vector3) * v + Vector3(0, y, 0)


## Its jail's cells: [u of each cell's middle], their width.
static func cells(e: Dictionary) -> Array:
	var W: float = int(e["nl"]) * C
	var n := floori((W - 0.3) / 2.8)
	var cw := (W - 0.3) / n
	var out: Array = []
	for i in n:
		out.append(-W * 0.5 + 0.15 + (i + 0.5) * cw)
	return [out, cw]


## The market's stalls: [[u, v, what]...] - a row along its back wall, a deep hall's second row before it (a way
## left down its middle).
static func stalls(e: Dictionary) -> Array:
	var W: float = int(e["nl"]) * C
	var D: float = int(e["nd"]) * C
	var n := maxi(1, floori((W - 0.6) / (TownSquare.STALL_W + 0.9)))
	var step := (W - 0.6) / n
	var out: Array = []
	for i in n:
		out.append([(i - (n - 1) * 0.5) * step, D - 2.3, (i + absi(hash([roundi(e["o"].x), roundi(e["o"].z)]))) % 4])   # (each its own goods)
	if D >= 11.9:
		for i in n:
			var u := (i - (n - 1) * 0.5) * step
			if absf(u) < TownSquare.STALL_W * 0.5 + 1.0:
				continue
			out.append([u, 4.3, (i + 2 + absi(hash([roundi(e["o"].x), roundi(e["o"].z)]))) % 4])
	return out


## Where its people stand: [who, at (town-local, on the ground), facing (town-local, level)].
static func _posts(e: Dictionary, city: bool, seed: int) -> Array:
	var W: float = int(e["nl"]) * C
	var D: float = int(e["nd"]) * C
	var out_n: Vector3 = -(e["in"] as Vector3)
	var out: Array = []
	match str(e["role"]):
		"hall":
			out.append(["mayor", at(e, 0.0, D - 1.75), out_n])
		"guard":
			out.append(["captain", at(e, -W * 0.5 + 2.1, D - 4.65 - 1.7), out_n])
			for sd: float in [-1.0, 1.0]:
				out.append(["guard", at(e, sd * 2.5, -1.25), out_n])   # (clear of what stands by its door - Minoa's planters, braziers)
			if city:
				out.append(["guard", at(e, -W * 0.5 + 1.0, D - CELL_D - 0.15 - CORRIDOR * 0.5), e["rt"]])
			var cs := cells(e)
			var us: Array = cs[0]
			var cw: float = cs[1]
			var n := mini(3 if city else 2, us.size())
			for k in n:
				var i := (k * 2 + absi(seed) % 2) % us.size() if us.size() > n else k
				out.append(["prisoner", at(e, float(us[i]) - cw * 0.5 + cw * 0.36, D - 0.15 - CELL_D * 0.55), out_n])
		"market":
			var st := stalls(e)
			var n := mini(3 if city else 2, st.size())
			for k in n:
				out.append(["trader", at(e, float(st[k][0]), float(st[k][1]) + 1.45), out_n])
	return out


## Where the town's people stop in it (TownPlaces' haunts: [stand at, look at, 0, -]): before the market's stalls.
static func _haunts(e: Dictionary) -> Array:
	if str(e["role"]) != "market":
		return []
	var out: Array = []
	for s: Array in stalls(e):
		if float(s[1]) > 5.0:   # (the back row: the front row's buyers stand in the way out)
			out.append([at(e, float(s[0]) + 0.4, float(s[1]) - 1.75), at(e, float(s[0]), float(s[1])), 0, Vector3.ZERO])
	return out


# --- The buildings (the town's builder: CosmosTown.Builder - on its worker) ------------------

static func build(b, e: Dictionary, kind: String, emp: String) -> void:
	if str(e["role"]) == "palace":
		return   # (the palace: the city's own - CosmosTown.Builder.palace)
	b.begin("houses", at(e, 0.0, int(e["nd"]) * C * 0.5))
	var was: String = b._bp
	b._bp = ""
	match str(e["role"]):
		"hall":
			_hall(b, e, kind, emp)
		"guard":
			_guardhouse(b, e, kind, emp)
		"market":
			_market(b, e, emp)
	b._bp = was


## The box from `u0, v0, y0` to `u1, v1, y1` in building `e`'s frame.
static func _box(b, e: Dictionary, u0: float, v0: float, y0: float, u1: float, v1: float, y1: float, slot: int, solid := true, skip := 0) -> void:
	b.box(at(e, u0, v0, y0), at(e, u1, v1, y1), slot, solid, skip)


## Its porch: a stone platform before its front wall (the floor's height), a step down to the street.
static func _porch(b, e: Dictionary) -> void:
	var W: float = int(e["nl"]) * C
	var pr: float = e["porch"]
	_box(b, e, -W * 0.5 - 0.3, -pr, 0.0, W * 0.5 + 0.3, 0.0, FL, CosmosTown.STONE, true, 2)


static func _hall(b, e: Dictionary, kind: String, emp: String) -> void:
	var W: float = int(e["nl"]) * C
	var D: float = int(e["nd"]) * C
	var pr: float = e["porch"]
	var out_n: Vector3 = -(e["in"] as Vector3)
	var gabled := emp in ["athens", "ionia"]
	var top: float = b.block(e["mn"], e["mx"], 1, 0.0, int(e["front"]), not gabled, false, "civic")
	_porch(b, e)
	# The porch's columns (none before the door) under an entablature, the empire's frieze on its face.
	var n := int(e["nl"]) + 1
	for i in n:
		var u := -W * 0.5 + 0.6 + i * (W - 1.2) / (n - 1)
		b.column(at(e, u, -pr + 0.6, FL), top - FL, 0.3, emp == "minoa")
	_box(b, e, -W * 0.5 - 0.3, -pr, top, W * 0.5 + 0.3, 0.0, top + 0.3, CosmosTown.PALE)
	_box(b, e, -W * 0.5 - 0.3, -pr - 0.04, top + 0.3, W * 0.5 + 0.3, -pr + 0.3, top + 0.62, CosmosTown.FRESCO, false)
	_box(b, e, -W * 0.5 - 0.45, -pr - 0.15, top + 0.62, W * 0.5 + 0.45, 0.0, top + 0.74, CosmosTown.TRIM, false)
	# Over the door: a plaque; either side, the empire's hangings on the wall (Minoa's: the double axe).
	_box(b, e, -1.3, -0.24, FL + BuildKit.DOOR_H + 0.12, 1.3, -0.15, FL + BuildKit.DOOR_H + 0.55, CosmosTown.TRIM, false)
	_box(b, e, -1.15, -0.27, FL + BuildKit.DOOR_H + 0.2, 1.15, -0.2, FL + BuildKit.DOOR_H + 0.47, CosmosTown.PALE, false)
	for sd: float in [-1.0, 1.0]:
		b.hang(CosmosTown.P_BANNER if emp == "minoa" else CosmosTown.P_CLOTH, at(e, sd * 1.9, -0.17, 1.75), 0.9, 2.0, out_n)
		b.brazier(at(e, sd * (W * 0.5 - 0.2), -pr - 0.75, 0.0), 0.9)
	# The roof: Athens' and Ionia's gable over the hall and its porch; a dome in the Cyclades; an attic storey
	# (Minoa's horns on it, Sparta's shields, Mycenae's gold band) - the crown.
	if gabled:
		var g: Rect2 = Rect2(at(e, -W * 0.5 - 0.3, -pr - 0.15).x, at(e, -W * 0.5 - 0.3, -pr - 0.15).z, 0, 0).expand(Vector2(at(e, W * 0.5 + 0.3, D).x, at(e, W * 0.5 + 0.3, D).z))
		b.gable(g.position, g.end, top + 0.74, minf(g.size.x, g.size.y) * 0.18)
	elif emp == "cyclades":
		b.dome(at(e, 0.0, D * 0.5, top), minf(W, D) * 0.26, CosmosTown.RED)
	else:
		var wa := C * (3 if int(e["nl"]) >= 5 else 2)
		var q := Rect2(at(e, -wa * 0.5, D - 2.0 * C).x, at(e, -wa * 0.5, D - 2.0 * C).z, 0, 0).expand(Vector2(at(e, wa * 0.5, D).x, at(e, wa * 0.5, D).z))
		b.block(q.position, q.end, 1, top - FL, -1, true, false, "civic")
	# Inside: the dais across its back, the mayor's chair on it, his desk before it.
	_box(b, e, -W * 0.5 + 0.15, D - 3.4, FL, W * 0.5 - 0.15, D - 0.15, FL + 0.2, CosmosTown.STONE, true, 2)
	var dy := FL + 0.2
	_box(b, e, -0.5, D - 1.3, dy, 0.5, D - 0.6, dy + 0.48, CosmosTown.PALE)   # (the chair: gypsum, a gilt crest, a red cushion)
	_box(b, e, -0.5, D - 0.6, dy, 0.5, D - 0.42, dy + 1.75, CosmosTown.PALE)
	_box(b, e, -0.55, D - 0.64, dy + 1.75, 0.55, D - 0.38, dy + 1.88, CosmosTown.GILT, false)
	_box(b, e, -0.46, D - 1.26, dy + 0.48, 0.46, D - 0.64, dy + 0.55, CosmosTown.RED, false)
	_box(b, e, -1.4, D - 2.9, dy, 1.4, D - 2.25, dy + 0.78, CosmosTown.STONE)   # (the desk: stone, a band of the empire's pattern, a top)
	_box(b, e, -1.42, D - 2.92, dy + 0.3, 1.42, D - 2.23, dy + 0.62, CosmosTown.FRESCO, false, 3)
	_box(b, e, -1.5, D - 2.95, dy + 0.78, 1.5, D - 2.2, dy + 0.85, CosmosTown.TRIM, false)
	_box(b, e, -0.9, D - 2.75, dy + 0.85, -0.3, D - 2.4, dy + 0.9, CosmosTown.PALE, false, 2)   # (tablets, a seal)
	_box(b, e, 0.2, D - 2.8, dy + 0.85, 0.55, D - 2.5, dy + 0.88, CosmosTown.PALE, false, 2)
	b.lathe(at(e, 0.95, D - 2.6, dy + 0.85), [Vector2(0.06, 0.0), Vector2(0.09, 0.08), Vector2(0.05, 0.16), Vector2(0.06, 0.2)], 7, CosmosTown.GILT, false)
	# (on the back wall over his chair: Minoa's bull-leapers; the others' shield between their hangings)
	if emp == "minoa":
		b.hang(CosmosTown.P_BULL, at(e, 0.0, D - 0.17, 2.3), 2.6, 1.3, out_n)
	else:
		b.shield(at(e, 0.0, D - 0.2, 2.35), out_n, 0.5)
		for sd: float in [-1.0, 1.0]:
			b.hang(CosmosTown.P_CLOTH, at(e, sd * 1.7, D - 0.17, 1.95), 0.85, 1.9, out_n)
	# The carpet from the door to the dais, a medallion in the floor; benches along the walls; braziers by the dais.
	_box(b, e, -0.75, 0.5, FL, 0.75, D - 3.4, FL + 0.02, CosmosTown.RED, false, 2)
	var mc := at(e, 0.0, (D - 3.4) * 0.5 + 0.2, FL + 0.03)
	var a := (e["rt"] as Vector3) * 0.65
	var f := (e["in"] as Vector3) * 0.65
	b.picture(CosmosTown.P_MEDALLION, mc - a - f, mc + a - f, mc + a + f, mc - a + f, Vector3.UP)
	var bl := minf(D - 5.0, 4.0)
	if bl > 1.2:
		for sd: float in [-1.0, 1.0]:
			b.bench(at(e, sd * (W * 0.5 - 0.42), (D - 3.4) * 0.5 + 0.3, FL), absf((e["in"] as Vector3).x) > 0.5, bl)
	for sd: float in [-1.0, 1.0]:
		b.brazier(at(e, sd * (W * 0.5 - 0.75), D - 4.0, FL), 0.8)


static func _guardhouse(b, e: Dictionary, kind: String, emp: String) -> void:
	var W: float = int(e["nl"]) * C
	var D: float = int(e["nd"]) * C
	var pr: float = e["porch"]
	var out_n: Vector3 = -(e["in"] as Vector3)
	var rt: Vector3 = e["rt"]
	b.block(e["mn"], e["mx"], 1, 0.0, int(e["front"]), true, false, "civic")
	_porch(b, e)
	# Over its door: two spears crossed behind a shield; braziers at the porch's ends.
	var sy := FL + BuildKit.DOOR_H + 0.38
	for sd: float in [-1.0, 1.0]:
		var p0 := at(e, sd * 1.0, -0.22, sy - 0.32)
		var p1 := at(e, -sd * 1.0, -0.22, sy + 0.32)
		b.tube([p0, p1], [0.03, 0.03], 5, CosmosTown.WOOD)
		b.lathe(p1, [Vector2(0.05, 0.0), Vector2(0.0, 0.2)], 5, CosmosTown.TRIM, false)
	b.shield(at(e, 0.0, -0.26, sy), out_n, 0.34)
	for sd: float in [-1.0, 1.0]:
		b.brazier(at(e, sd * (W * 0.5 - 0.5), -pr * 0.5, FL), 0.8)
		b.hang(CosmosTown.P_BANNER if emp == "minoa" else CosmosTown.P_CLOTH, at(e, sd * 1.55, -0.17, 1.6), 0.7, 1.6, out_n)
	# Its watchtower: a storey more over its front corner, the guard's lookout over the streets.
	var tq := Rect2(at(e, W * 0.5 - C, 0.0).x, at(e, W * 0.5 - C, 0.0).z, 0, 0).expand(Vector2(at(e, W * 0.5, C).x, at(e, W * 0.5, C).z))
	var tt: float = b.block(tq.position, tq.end, 1, CEIL + 0.22 - FL, -1, true, false, "civic")
	if emp in ["athens", "ionia"]:
		b.gable(tq.position, tq.end, tt + 0.5, 1.2)
	# The jail: a stone partition across the hall (a doorway in its middle), the corridor, the cells along the back.
	var vb := D - 0.15 - CELL_D          # (the cells' bars)
	var vp := vb - CORRIDOR              # (the partition)
	_box(b, e, -W * 0.5 + 0.15, vp - 0.1, FL, -0.8, vp + 0.1, CEIL, CosmosTown.STONE)
	_box(b, e, 0.8, vp - 0.1, FL, W * 0.5 - 0.15, vp + 0.1, CEIL, CosmosTown.STONE)
	_box(b, e, -0.8, vp - 0.1, FL + BuildKit.DOOR_H, 0.8, vp + 0.1, CEIL, CosmosTown.STONE)
	_box(b, e, -0.9, vp - 0.14, FL, -0.8, vp + 0.14, FL + BuildKit.DOOR_H + 0.1, CosmosTown.BLACK, false)   # (its iron frame)
	_box(b, e, 0.8, vp - 0.14, FL, 0.9, vp + 0.14, FL + BuildKit.DOOR_H + 0.1, CosmosTown.BLACK, false)
	var cs := cells(e)
	var us: Array = cs[0]
	var cw: float = cs[1]
	for i in us.size():
		var uc: float = us[i]
		var u0 := uc - cw * 0.5
		var u1 := uc + cw * 0.5
		if i > 0:   # (the stone wall between it and the last)
			_box(b, e, u0 - 0.1, vb, FL, u0 + 0.1, D - 0.15, CEIL, CosmosTown.STONE)
		var a0 := u0 + (0.1 if i > 0 else 0.0)
		var a1 := u1 - (0.1 if i < us.size() - 1 else 0.0)
		_bars(b, e, a0, a1, vb, uc)
		# (inside: a cot along its wall, a blanket on it; a bucket in the corner)
		_box(b, e, u1 - 0.95, D - 2.45, FL, u1 - 0.15, D - 0.3, FL + 0.42, CosmosTown.WOOD, false)
		_box(b, e, u1 - 0.9, D - 2.3, FL + 0.42, u1 - 0.2, D - 0.45, FL + 0.5, CosmosTown.PALE if i % 2 == 0 else CosmosTown.RED, false, 2)
		b.solids.append(_aabb(at(e, u1 - 0.95, D - 2.45, FL), at(e, u1 - 0.15, D - 0.3, FL + 0.5)))
		b.lathe(at(e, u0 + 0.45, D - 0.55, FL), [Vector2(0.15, 0.0), Vector2(0.19, 0.36), Vector2(0.2, 0.38)], 7, CosmosTown.WOOD, false)
	# The front office: the captain's desk (tablets, a lamp), a rack of spears and shields on the far wall, a bench.
	var dx := -W * 0.5 + 2.1
	_box(b, e, dx - 1.1, vp - 3.4, FL, dx + 1.1, vp - 2.7, FL + 0.78, CosmosTown.WOOD)
	_box(b, e, dx - 1.2, vp - 3.45, FL + 0.78, dx + 1.2, vp - 2.65, FL + 0.85, CosmosTown.STONE, false)
	_box(b, e, dx - 0.7, vp - 3.2, FL + 0.85, dx - 0.1, vp - 2.9, FL + 0.9, CosmosTown.PALE, false, 2)
	b.lathe(at(e, dx + 0.6, vp - 3.0, FL + 0.85), [Vector2(0.08, 0.0), Vector2(0.1, 0.05), Vector2(0.03, 0.12), Vector2(0.02, 0.18)], 6, TownLamps.BRONZE, false)
	var rx := W * 0.5 - 0.15
	_box(b, e, rx - 0.25, 1.0, FL + 1.85, rx, vp - 2.2, FL + 1.95, CosmosTown.WOOD, false)   # (the rack's rail)
	_box(b, e, rx - 0.25, 1.0, FL, rx, vp - 2.2, FL + 0.12, CosmosTown.WOOD, false)
	var v := 1.25
	while v < vp - 2.3:
		var p0 := at(e, rx - 0.14, v, FL + 0.1)
		b.tube([p0, p0 + Vector3(0, 2.4, 0)], [0.025, 0.022], 4, CosmosTown.WOOD)
		b.lathe(p0 + Vector3(0, 2.4, 0), [Vector2(0.045, 0.0), Vector2(0.0, 0.24)], 4, TownLamps.BRONZE, false)
		v += 0.42
	b.solids.append(_aabb(at(e, rx - 0.3, 1.0, FL), at(e, rx, vp - 2.2, FL + 2.7)))
	for k in 2:
		b.shield(at(e, rx - 0.02, vp - 1.6 + k * 0.0 - k * 0.0, 1.3 + k * 1.05), -rt, 0.38)
	b.bench(at(e, -2.4, 0.55, FL), absf(rt.x) > 0.5, 2.0)


## A cell's front: iron bars from `a0` to `a1` (u) at `v`, top and bottom rails and a band across, its door in the
## middle (`uc`: a heavier frame, the lock, the hinges) - shut: one solid.
static func _bars(b, e: Dictionary, a0: float, a1: float, v: float, uc: float) -> void:
	_box(b, e, a0, v - 0.05, FL, a1, v + 0.05, FL + 0.1, CosmosTown.BLACK, false, 2)
	_box(b, e, a0, v - 0.05, CEIL - 0.12, a1, v + 0.05, CEIL, CosmosTown.BLACK, false, 1)
	_box(b, e, a0, v - 0.04, FL + 1.1, a1, v + 0.04, FL + 1.17, CosmosTown.BLACK, false)
	var d0 := uc - 0.48
	var d1 := uc + 0.48
	for u: float in [d0, d1]:   # (the door's frame)
		_box(b, e, u - 0.05, v - 0.06, FL + 0.1, u + 0.05, v + 0.06, FL + 2.2, CosmosTown.BLACK, false, 1 | 2)
	_box(b, e, d0, v - 0.06, FL + 2.12, d1, v + 0.06, FL + 2.2, CosmosTown.BLACK, false)
	_box(b, e, d1 - 0.2, v - 0.1, FL + 0.95, d1 - 0.06, v + 0.1, FL + 1.25, TownLamps.BRONZE, false)   # (the lock)
	for y: float in [0.45, 1.75]:
		_box(b, e, d0 - 0.09, v - 0.08, FL + y, d0 + 0.02, v + 0.08, FL + y + 0.1, TownLamps.BRONZE, false)
	var u := a0 + 0.12
	while u < a1 - 0.06:
		if absf(u - d0) > 0.08 and absf(u - d1) > 0.08:
			_box(b, e, u - 0.022, v - 0.022, FL + 0.1, u + 0.022, v + 0.022, CEIL - 0.12, CosmosTown.BLACK, false, 1 | 2)
		u += 0.16
	b.solids.append(_aabb(at(e, a0, v - 0.15, FL), at(e, a1, v + 0.15, CEIL)))   # (as thick as a wall: no reaching through)


static func _market(b, e: Dictionary, emp: String) -> void:
	var W: float = int(e["nl"]) * C
	var D: float = int(e["nd"]) * C
	var pr: float = e["porch"]
	var out_n: Vector3 = -(e["in"] as Vector3)
	var nl := int(e["nl"])
	var dcell := (nl - 1) / 2
	var arches: Array = []
	for k in nl:
		if k != dcell:
			arches.append(k)
	var top: float = b.block(e["mn"], e["mx"], 1, 0.0, int(e["front"]), true, false, "civic", 0.5, arches)
	_porch(b, e)
	# Awnings over its arches and its door: the squares' stalls' cloth (Minoa's stripes, the others' their empire's colours).
	var cloth := CosmosTown.P_AWNING if emp == "minoa" else CosmosTown.P_CLOTH
	for k in nl:
		var u := (k - (nl - 1) * 0.5) * C
		_awning(b, at(e, u, -0.17, FL + BuildKit.DOOR_H + 0.45), out_n, 3.0, 1.2, cloth)
	# Its lantern: a raised roof along its middle, louvred - light down onto the stalls.
	var lw := minf(D * 0.5 - 1.5, 2.2)
	var cv := D * 0.5
	_box(b, e, -W * 0.5 + 1.5, cv - lw, top, W * 0.5 - 1.5, cv + lw, top + 1.3, CosmosTown.WALL)
	var u := -W * 0.5 + 2.3
	while u < W * 0.5 - 2.6:
		for sd: float in [-1.0, 1.0]:
			_box(b, e, u, cv + sd * lw - 0.03, top + 0.4, u + 1.2, cv + sd * lw + 0.03, top + 1.05, CosmosTown.DARK, false)
		u += 1.8
	_box(b, e, -W * 0.5 + 1.2, cv - lw - 0.3, top + 1.3, W * 0.5 - 1.2, cv + lw + 0.3, top + 1.55, CosmosTown.ROOF)
	# Inside: the stalls; jars and crates along its end walls.
	for s: Array in stalls(e):
		TownSquare.stall(b, at(e, float(s[0]), float(s[1]), FL), out_n, emp, int(s[2]))
	for sd: float in [-1.0, 1.0]:
		var ux := sd * (W * 0.5 - 0.75)
		b._jar_k = 0.75
		b._jar(at(e, ux, 1.4, FL))
		b._jar_k = 1.0
		b._crate(at(e, ux, 2.6, FL), Vector3(0.75, 0.62, 0.75), true)
		b._crate(at(e, ux + sd * 0.05, 2.6, FL + 0.62), Vector3(0.6, 0.5, 0.6), false)


## An awning out from a wall (the builder's awning, its cloth `cloth` - a picture): from `at` (its top edge's middle
## on the wall's face) out along `n` and down a little, `w` wide, `d` out, on two struts.
static func _awning(b, at_: Vector3, n: Vector3, w: float, d: float, cloth: int) -> void:
	var rt := Vector3.UP.cross(n).normalized() * (w * 0.5)
	var drop := Vector3(0, -0.42, 0)
	var a := at_ - rt
	var c := at_ + rt
	var f := c + n * d + drop
	var g := a + n * d + drop
	var nn := (Vector3.UP * d + n * 0.42).normalized()
	b.picture(cloth, g, f, c, a, nn)
	b.picture(cloth, g, f, c, a, -nn)
	for q in [[a, g], [c, f]]:
		b.tube([(q[0] as Vector3) - Vector3(0, 0.95, 0), (q[1] as Vector3)], [0.03, 0.025], 4, CosmosTown.WOOD)


static func _aabb(a: Vector3, c: Vector3) -> AABB:
	var mn := a.min(c)
	return AABB(mn, a.max(c) - mn)


# --- Its people (Cosmos's: _town_people, the prompt, the talk) --------------------------------

## Town `t`'s civic buildings, as its plan lays them out ([] none).
static func of(t: Node) -> Array:
	if not is_instance_valid(t) or not t.get("site") is Dictionary:
		return []
	var s: Dictionary = t.site
	var pl = t.get("planet")   # (the plan the town was built from - a river world's its own: else a cache miss, 19 ms of planning
	var river: bool = pl != null and is_instance_valid(pl) and pl.shape != null and pl.shape.sea == 1 and pl.shape.kind == "rocky"   # each call)
	return TownPlaces.plan(str(s["kind"]), str(s.get("empire", "")), int(s["seed"]), river).get("civic", [])


## Is town `t` built as an older plan had it (before its civic buildings, or an older VERSION of them)? Cosmos then
## rebuilds it in place (CosmosTown.want off, then on).
static func stale(t: Node) -> bool:
	return t.built and int(t.get_meta("civic_v", 0)) != VERSION


## Town `t`'s civic people: one missing put at its post (true - one a tick, each made in a frame of its own).
## `mine`: its people about (Cosmos.citizens of it).
static func people_tick(cosmos: Node, t: Node, mine: Array) -> bool:
	if not t.built or stale(t):
		return false
	var turn := not bool(t.get_meta("civic_turn", false))   # (every other tick: the town's own people out meanwhile - a city's palace alone has a score of posts)
	t.set_meta("civic_turn", turn)
	if not turn:
		return false
	var emp := str(t.site.get("empire", ""))
	var name := str(t.site.get("name", ""))
	for e: Dictionary in of(t) + TEMPLE.of(t):   # (and a city's temple's priests)
		var posts: Array = e.get("posts", [])
		for i in posts.size():
			var key := "%s:%d" % [str(e["role"]), i]
			if mine.any(func(x): return str(x.get_meta("civic", "")) == key):
				continue
			var p: Array = posts[i]
			var who := str(p[0])
			var npc := CosmosNpc.new()
			npc.cosmos = cosmos
			var seed := hash("%s#%s" % [name, key])
			npc.citizen_of(t, seed)
			npc.set_meta("civic", key)
			npc.set_meta("civic_who", who)
			npc.name = who.capitalize()
			var rng := RandomNumberGenerator.new()
			rng.seed = seed
			match who:
				"mayor":
					npc.role = "mayor"
					npc.weapon = ""
					npc.set_meta("attire", MAYOR_DRESS)
					npc.label = "%s, mayor of %s" % [_name(name, "mayor"), name]
				"king":
					npc.role = "king"
					npc.weapon = ""
					npc.set_meta("attire", PALACE.KING_DRESS)
					npc.label = "%s, king of %s" % [_name(name, "king"), name]
				"royal_guard":
					if npc.weapon == "":
						npc.weapon = "rifle"
					npc.label = "A royal guard of %s" % name
				"courtier", "politician", "speaker", "bather", "bather_seated":
					npc.role = who.trim_suffix("_seated")
					npc.weapon = ""
					npc.set_meta("attire", {"courtier": PALACE.COURT_DRESS, "bather": PALACE.BATH_DRESS, "bather_seated": PALACE.BATH_DRESS}.get(who, PALACE.ROBE_DRESS))
					npc.label = {"courtier": "%s, a courtier" % _name(name, key), "politician": "%s, of the assembly of %s" % [_name(name, key), name],
						"speaker": "%s, speaking to the assembly" % _name(name, key)}.get(who, "A bather")
				"captain", "guard":
					if npc.weapon == "":
						npc.weapon = "rifle"
					npc.label = ("%s, captain of the guard of %s" % [_name(name, "captain"), name]) if who == "captain" else "A guard of %s" % name
				"prisoner":
					npc.role = "prisoner"
					npc.weapon = ""
					npc.set_meta("attire", PRISONER_DRESS)
					var cr: Array = CRIMES[absi(seed) % CRIMES.size()]
					npc.set_meta("crime", cr)
					npc.label = "A prisoner (%s)" % str(cr[0])
				"trader":
					npc.role = "trader"
					npc.weapon = ""
					npc.set_meta("attire", own_dress(npc.model_id, emp))
					npc.set_meta("goods", _goods_of(e, i))
					npc.label = "%s, a trader" % _name(name, "trader%d" % i)
				"priest":
					TEMPLE.dress(npc, t, i)
			npc.set("_wait", INF)   # (at its post for good: no wandering off - CosmosNpc._citizen)
			if who in SEATED:
				npc.set("_sit", true)   # (sat: the sit clip - its feet on what it stands on, the seat under it)
			if POSE.has(who):
				npc.set_meta("pose", POSE[who])
			npc.facing = p[2]
			cosmos.world.add_child(npc)
			npc.global_position = t.to_global(p[1])
			cosmos.citizens.append(npc)
			return true
	return false


## A trader's line: the goods on the stall before him.
static func _goods_of(e: Dictionary, i: int) -> String:
	var st := stalls(e)
	return GOODS[int(st[mini(i, st.size() - 1)][2])]


## `id`'s own colours in `emp`'s town (as CosmosNpc.dress gives them: the Minoan android standing in for another
## empire's in its colours) - [] its own.
static func own_dress(id: String, emp: String) -> Array:
	if id != "minoan" or emp == "minoa" or not CosmosNpc.PEOPLE.has(emp):
		return []
	var L: Array = CosmosTown.LOOKS.get(emp, CosmosTown.LOOKS[""])
	var main: Array = L[CosmosTown.WALL]
	var acc: Array = L[CosmosTown.RED]
	return [Color(main[0], main[1], main[2], 0.85), Color(acc[0], acc[1], acc[2], 1.0), Color(Galaxy.empire_color(emp), 0.8)]


## A name for one of town `town`'s people (`what`: who - the same every visit).
static func _name(town: String, what: String) -> String:
	var h := absi(hash(town + "#" + what))
	return "%s %s" % [People.GIVEN[h % People.GIVEN.size()], People.FAMILY[absi(hash(what + "@" + town)) % People.FAMILY.size()]]


## What a left click does by civic person `x` ([] - not one, or too far): the prompt's [text, action].
static func prompt(x: Node) -> Array:
	var who := str(x.get_meta("civic_who", ""))
	var text: String = {"mayor": "Talk to the mayor", "captain": "Talk to the captain of the guard", "guard": "Talk to the guard",
		"prisoner": "Talk to the prisoner", "trader": "Talk to the trader", "priest": TEMPLE.prompt_text(x), "king": "Speak to the king",
		"royal_guard": "Talk to the royal guard", "courtier": "Talk to the courtier", "politician": "Talk to the politician",
		"speaker": "Talk to the speaker", "bather": "Talk to the bather", "bather_seated": "Talk to the bather"}.get(who, "Talk")
	return [text, "civic:%d" % x.get_instance_id()]


## Talking to civic person `x` (Cosmos.converse: lines, then choices).
static func talk(cosmos: Node, x: Node) -> void:
	var t: Node = x.get("town")
	if not is_instance_valid(t):
		return
	var who := str(x.get_meta("civic_who", ""))
	var me := str(x.label)
	var town := str(t.site.get("name", ""))
	var emp := str(t.site.get("empire", ""))
	var bye := ["Farewell", func(): cosmos.converse([[me, "Go well."]], [])]
	match who:
		"priest":   # (a city's temple's - town_temple.gd)
			TEMPLE.talk(cosmos, x, t)
		"king", "royal_guard", "courtier", "politician", "speaker", "bather", "bather_seated":   # (a city's palace's - town_palace.gd)
			PALACE.talk(cosmos, x, t)
		"mayor":
			var no := CosmosSandbox.refused_in(t)
			if no != "":
				cosmos.converse([[me, no], [me, "Settle it with the captain of the guard - his house is not far."]], [bye])
				return
			cosmos.converse([[me, "Welcome to the hall of %s. I am its mayor: the roads, the market, the guard - and every quarrel between neighbours - end up on this desk." % town]],
				[["Who are you?", func(): cosmos.converse([[me, "%s. The people of %s chose me; the %s confirmed it. I keep the town's peace and its accounts - the second is harder." % [str(me.get_slice(",", 0)), town, CosmosLaw.people_of(emp)]]], [bye])],
				["How fares the town?", func(): cosmos.converse([[me, "The market's busy, the cells are not empty, the harvest will do."], [me, cosmos.call("_port_news")]], [bye])],
				bye])
		"captain":
			var choices: Array = CosmosLaw.pay_choices(emp, func(words: String): cosmos.converse([[me, words]], []))
			choices.append(["Who's locked up?", func(): cosmos.converse([[me, _prisoners_line(t)]], [bye])])
			choices.append(bye)
			var owed := CosmosLaw.empire_fine(emp)
			var hello := ("You owe the %s %d drachmas. Pay it here and you're free to deal with our people again." % [CosmosLaw.people_of(emp), owed]) if owed > 0 \
				else "The guard of %s. We keep its streets quiet and the cells behind me full of those who didn't." % town
			cosmos.converse([[me, hello]], choices)
		"guard":
			cosmos.converse([[me, "Move along. If you've business with the guard, the captain's inside at his desk."]], [])
		"prisoner":
			var cr: Array = x.get_meta("crime", CRIMES[0])
			cosmos.converse([[me, str(cr[1])], [me, "You don't have a key on you, by any chance?"]], [])
		"trader":   # (the goods on his stall as the town's built now)
			var key := str(x.get_meta("civic", "market:0"))
			var line := str(x.get_meta("goods", GOODS[0]))
			for e: Dictionary in of(t):
				if str(e["role"]) == "market":
					line = _goods_of(e, int(key.get_slice(":", 1)))
			cosmos.converse([[me, line]], load("res://scripts/sim/fish.gd").trader_choices(cosmos, func(words: String): cosmos.converse([[me, words]], [])))   # (a fishing rod for sale, your catch bought)


## The captain's word on who's in his cells (the town's prisoners as they stand).
static func _prisoners_line(t: Node) -> String:
	var names: Array = []
	for e: Dictionary in of(t):
		for i in (e.get("posts", []) as Array).size():
			var p: Array = e["posts"][i]
			if str(p[0]) == "prisoner":
				var seed := hash("%s#%s" % [str(t.site.get("name", "")), "%s:%d" % [str(e["role"]), i]])
				names.append(str(CRIMES[absi(seed) % CRIMES.size()][0]))
	if names.is_empty():
		return "Nobody, for once. Don't spoil it."
	var said := ", ".join(names)
	return "%s%s. They'll stay till the magistrate sits - longer, if they keep talking." % [said.left(1).to_upper(), said.substr(1)]
