extends RefCounted
## A city's temple (CosmosTown; no class name - loaded by path: TownPlaces.CIVIC.TEMPLE), the house of its empire's
## god: on ground of its own at the end of the avenue out of the palace's west gate (RECT - the streets cut round it:
## TownStreets.keep_out; no houses there: TownPlaces.built, the plan's "taken"), its front to the palace (+x):
##   a platform of three steps all round (walked up anywhere), the hall on it - its walls stone, a great doorway in
##     its front (the kit's door DOOR_K times over: TownDoors hangs its leaf), a coffered ceiling, the roof;
##   Athens, Ionia, Sparta: a ring of columns round the hall (their own orders - CosmosTown.Builder.column), the
##     architrave, the frieze (Sparta's hung with bronze shields), a tiled gable with pediments over it all;
##     Minoa (and the independents): a porch of red columns before it, a fresco band, a flat roof crowned with gilt
##     horns of consecration, the double axe's banners by the steps; Mycenae: cyclopean walls, the relieving
##     triangle over the door with the column of the Lion Gate in it, a gold band; the Cyclades: whitewashed walls,
##     square pillars, a great blue dome;
##   inside, two rows of columns down the hall, a carpet from the door to the altar - offerings on it - and at the
##     back on its base the god (temple_statue_look.gd: HEIGHT m - a colossus), braziers either side of it (lit,
##     with two more on the platform outside - TownLamps), jars of offerings along the walls, hangings.
## Its people: three priests (Cosmos._town_people asks town_civic's people_tick, which asks of / dress here) - the high
## priest before the altar, two more about the hall - unarmed, robed in white and the god's colours; each at a post for
## good, talking of their god (prompt / talk: town_civic.gd hands them here). The town's people come to stand before the
## statue (haunts).
## All plain data first (plan: where it stands, its people's posts) - the builder (build) and the town's people read the
## same. Live: a town built before it (TownPlaces.CIVIC.VERSION - the civic buildings' rebuild) is rebuilt in place.

const STATUE := preload("res://scripts/world/looks/temple_statue_look.gd")
const RECT := Rect2(-84.0, -13.0, 34.0, 26.0)   # town-local: its ground (a city's; +x its front - at x -50)
const FRONT := 1               # (its front: +x, toward the palace)
const STEPS := 3               # its platform's steps
const RISE := 0.4              # m each
const RUN := 0.6               # m each
const FY := STEPS * RISE       # its floor (1.2)
const COL_H := 9.4             # m: its columns, its hall's ceiling over its floor
const WALL := 0.7              # m: its walls' thickness
const DOOR_K := 2.4            # its doorway: the building kit's (BuildKit.DOOR_W x DOOR_H) this many times over
const PEOPLE := ["priest", "priest", "priest"]
## Each empire's god: [name, who serves (a priest / a priestess), what they say of the god, what they ask of you].
const GODS := {
	"potnia": ["the Great Goddess", "priestess", "Potnia, the Lady - mother of the beasts, mistress of the snakes that guard the house. The labrys is her sign, the bull her gift.",
		"Leave her honey, or oil, or a little of your wine. She asks for nothing she did not give us first."],
	"athena": ["Athena", "priestess", "Pallas Athena, grey-eyed, wise in counsel and terrible in war. She gave this land the olive and won it from the sea god.",
		"Every fourth year the city carries her a new robe in procession. If you are here for it, walk with us."],
	"amyklaios": ["Apollo of Amyklai", "priest", "Apollo of Amyklai - bronze, armed, older than the city. He gave Sparta its laws through his oracle, and he stands guard over them still.",
		"At the Hyakinthia we mourn the boy he loved, then feast. Even Spartans feast, stranger, once a year."],
	"hera": ["Hera", "priestess", "Hera, queen of the gods, lady of Argos - she keeps the marriage vow and the house, and she does not forgive those who break them.",
		"Bring her a pomegranate. She holds one in her hand: a promise kept, many seeds in one."],
	"ephesia": ["Artemis of Ephesos", "priestess", "Artemis of Ephesos, mistress of the wild things and of the cities alike. Every beast on her robe is one she keeps.",
		"Her temple has burned and been built again, greater each time. So it will always be, whatever fools do with a torch."],
	"delios": ["Apollo of Delos", "priest", "Apollo of Delos, born on the floating island under the palm, lord of the lyre and the bow, of light and of healing.",
		"Sing for him, if you can carry a tune. If you cannot, he forgives - his sister is the hunter, not him."],
}
## Its signpost's words (TownSigns), by its god.
const SIGN := {"potnia": "Temple of Potnia", "athena": "Temple of Athena", "amyklaios": "Temple of Apollo", "hera": "Temple of Hera",
	"ephesia": "Temple of Artemis", "delios": "Temple of Apollo"}


# --- The plan ----------------------------------------------------------------------------

## A town's temple (`used`: the ground the plan takes - it joins it; `P`: the plan so far - its haunts join them):
## [] (not a city's) or [{role "temple", r, front, emp, god, o, rt, in, peri, cw (its hall's half width outside),
## cv0, cv1 (its walls' front, back - v), vs (the statue's middle), va (the altar's), door (its threshold, town-local),
## posts ([who, at, facing]...), haunts}].
static func plan(kind: String, emp: String, _seed: int, P: Dictionary, used: Array) -> Array:
	if kind != "city" or emp in ["pirates", "dungeon", "cave"]:
		return []
	var F := TownPlaces.Frame.of(RECT, FRONT)
	var e := {"role": "temple", "r": RECT, "front": FRONT, "emp": emp, "god": STATUE.GOD_OF.get(emp, "potnia"),
		"o": F.p(0.0, 0.0), "rt": F.du(), "in": F.dv(), "peri": emp in ["athens", "ionia", "sparta"]}
	var peri: bool = e["peri"]
	e["cw"] = 7.4 if peri else 10.8
	e["cv0"] = 7.0
	e["cv1"] = 29.4 if peri else 31.6
	e["vs"] = float(e["cv1"]) - WALL - 2.6
	e["va"] = float(e["vs"]) - 5.0
	e["door"] = at(e, 0.0, float(e["cv0"]) + WALL * 0.5, FY)
	e["posts"] = _posts(e)
	e["haunts"] = _haunts(e)
	used.append(RECT)
	if P.has("haunts"):
		for h: Array in e["haunts"]:
			P["haunts"].append(h)
	return [e]


## Its middle (town-local, on the ground) - the town's map marks it there.
static func middle() -> Vector3:
	var c := RECT.get_center()
	return Vector3(c.x, 0, c.y)


## A point of temple `e` (town-local): `u` across its front from its middle, `v` in from its ground's front edge, `y` up.
static func at(e: Dictionary, u: float, v: float, y := 0.0) -> Vector3:
	return (e["o"] as Vector3) + (e["rt"] as Vector3) * u + (e["in"] as Vector3) * v + Vector3(0, y, 0)


## Its inner columns' places: [[u, v]...] - two rows down its hall, before the statue.
static func inner_columns(e: Dictionary) -> Array:
	var out: Array = []
	var u := 4.3 if bool(e["peri"]) else 7.2
	var v := float(e["cv0"]) + WALL + 3.0
	while v < float(e["vs"]) - 2.5:
		out.append([-u, v])
		out.append([u, v])
		v += 4.0
	return out


## Where its priests stand: [who, at (town-local, on its floor), facing (level)].
static func _posts(e: Dictionary) -> Array:
	var out_n: Vector3 = -(e["in"] as Vector3)
	var rt: Vector3 = e["rt"]
	var side := float(e["cw"]) - WALL - 1.1
	return [["priest", at(e, 0.0, float(e["va"]) - 1.5, FY), out_n],   # (the high priest: before the altar)
		["priest", at(e, -side, float(e["cv0"]) + WALL + 5.0, FY), rt],   # (one down the hall, by its wall)
		["priest", at(e, side, float(e["vs"]) - 1.0, FY), -rt]]           # (one by the god)


## Where the town's people stop in it (TownPlaces' haunts: [stand at, look at, 0, -]): before the god, on the carpet's sides.
static func _haunts(e: Dictionary) -> Array:
	var face := at(e, 0.0, float(e["vs"]), FY + STATUE.PLINTH + STATUE.HEIGHT * 0.85)
	var out: Array = []
	for u: float in [-1.7, 1.7]:
		out.append([at(e, u, float(e["va"]) - 3.2, FY), face, 0, Vector3.ZERO])
	out.append([at(e, -1.2, float(e["va"]) - 5.6, FY), face, 0, Vector3.ZERO])
	return out


## Town `t`'s temple, as its plan lays it out ([] none).
static func of(t: Node) -> Array:
	if not is_instance_valid(t) or not t.get("site") is Dictionary:
		return []
	var s: Dictionary = t.site
	if str(s.get("kind", "")) != "city":
		return []
	var pl = t.get("planet")
	var river: bool = pl != null and is_instance_valid(pl) and pl.shape != null and pl.shape.sea == 1 and pl.shape.kind == "rocky"
	return TownPlaces.plan(str(s["kind"]), str(s.get("empire", "")), int(s["seed"]), river).get("temple", [])


# --- The building (the town's builder: CosmosTown.Builder - on its worker) ------------------

static func build(b, e: Dictionary, _kind: String, emp: String) -> void:
	b.begin("houses", at(e, 0.0, RECT.size.x * 0.5))
	var was: String = b._bp
	b._bp = ""
	var peri: bool = e["peri"]
	var cw: float = e["cw"]
	var cv0: float = e["cv0"]
	var cv1: float = e["cv1"]
	var top := FY + COL_H
	var out_n: Vector3 = -(e["in"] as Vector3)
	var rt: Vector3 = e["rt"]
	var stone := CosmosTown.STONE
	# The platform: three steps all round, each a block walked up onto.
	for k in STEPS:
		var g := k * RUN
		_box(b, e, -12.6 + g, 0.6 + g, k * RISE, 12.6 - g, 33.4 - g, (k + 1) * RISE, stone, true, 2)
	var wall_slot := CosmosTown.STONE if emp == "mycenae" else CosmosTown.WALL
	_hall(b, e, cw, cv0, cv1, top, wall_slot)
	if emp == "minoa":   # (its long walls' piers, frescoes and windows: town_facade.gd)
		(load(CosmosTown.FACADE) as GDScript).call("temple", b, e, at, _box, cw, cv0, cv1, FY, top)
	(load(CosmosTown.FORM) as GDScript).call("temple", b, e, at, cw, cv0, cv1, FY, top)   # (Mycenae's, the Cyclades': curved)
	_door(b, e, cv0, top, emp)
	if peri:
		_peristyle(b, e, top, emp)
	else:
		_porch(b, e, top, emp)
	# Inside: the coffered ceiling (beams across under it), the columns down the hall, the carpet, the altar, the god.
	var iw := cw - WALL
	var v := cv0 + WALL + 1.2
	while v < cv1 - WALL - 0.5:
		_box(b, e, -iw, v - 0.18, top - 0.45, iw, v + 0.18, top, CosmosTown.WOOD if emp != "athens" and emp != "ionia" else CosmosTown.PALE, false, 1)
		v += 2.4
	for c: Array in inner_columns(e):
		b.column(at(e, float(c[0]), float(c[1]), FY), COL_H, 0.42, emp == "minoa" or emp == "")
	var va: float = e["va"]
	var vs: float = e["vs"]
	_box(b, e, -1.0, cv0 + WALL + 0.4, FY, 1.0, va - 0.9, FY + 0.02, CosmosTown.RED, false, 2)   # (the carpet)
	_altar(b, e, va, emp)
	STATUE.draw(b, at(e, 0.0, vs, FY), out_n, STATUE.HEIGHT, emp)
	for sd: float in [-1.0, 1.0]:   # (braziers either side of the god, lit; jars of offerings along the walls; hangings)
		var p := at(e, sd * 3.3, vs - 2.4, FY)
		var fl := TownLamps.brazier(b, p, emp)
		b.place_lamps.append([fl, TownLamps.BRAZIER, fl + Vector3(0, 0.55, 0), p])
		for k in 3:
			b._jar_k = 0.85
			b._jar(at(e, sd * (iw - 0.55), cv0 + WALL + 3.3 + k * 4.0, FY))
		b._jar_k = 1.0
		var pic: int = CosmosTown.P_DOLPHINS if emp == "minoa" or emp == "" else CosmosTown.P_CLOTH
		for k in 2:
			b.hang(pic, at(e, sd * (iw - 0.02), cv0 + WALL + 5.3 + k * 8.0, FY + 3.6), 3.0, 1.5, -rt * sd)
		if emp == "sparta":
			for k in 3:
				b.shield(at(e, sd * (iw - 0.05), cv0 + WALL + 3.3 + k * 4.0, FY + 2.4), -rt * sd, 0.5)
	if emp == "minoa" or emp == "":
		b.hang(CosmosTown.P_BULL, at(e, 0.0, cv1 - WALL - 0.02, FY + 8.0), 4.0, 2.0, out_n)
	# Outside: braziers on the platform's front corners, lit; a spot before its steps.
	for sd: float in [-1.0, 1.0]:
		var p := at(e, sd * (8.4 if peri else 4.5), 2.25, FY)
		var fl := TownLamps.brazier(b, p, emp)
		b.place_lamps.append([fl, TownLamps.BRAZIER, fl + Vector3(0, 0.55, 0), p])
	b.spots.append(at(e, 0.0, -2.0))
	b._bp = was


## The box from `u0, v0, y0` to `u1, v1, y1` in temple `e`'s frame.
static func _box(b, e: Dictionary, u0: float, v0: float, y0: float, u1: float, v1: float, y1: float, slot: int, solid := true, skip := 0) -> void:
	b.box(at(e, u0, v0, y0), at(e, u1, v1, y1), slot, solid, skip)


## Its hall's walls (`cw` its half width outside, `cv0`..`cv1` front to back) up to its ceiling `top`; the doorway in
## its front wall left open (_door frames it).
static func _hall(b, e: Dictionary, cw: float, cv0: float, cv1: float, top: float, slot: int) -> void:
	var dw := BuildKit.DOOR_W * 0.5 * DOOR_K
	var dh := BuildKit.DOOR_H * DOOR_K
	_box(b, e, -cw, cv1 - WALL, FY, cw, cv1, top, slot, true, 2)                 # (the back)
	for sd: float in [-1.0, 1.0]:
		_box(b, e, sd * (cw - WALL), cv0 + WALL, FY, sd * cw, cv1 - WALL, top, slot, true, 2)   # (the sides)
		_box(b, e, sd * dw, cv0, FY, sd * cw, cv0 + WALL, top, slot, true, 2)       # (the front, either side of the door)
	_box(b, e, -dw, cv0, FY + dh, dw, cv0 + WALL, top, slot, true)                # (over the door)
	# (a stone foot round it outside, a band of the empire's pattern under its top)
	for q: Array in [[-cw - 0.06, cv1 - 0.06, cw + 0.06, cv1 + 0.06], [-cw - 0.06, cv0 - 0.06, -cw + 0.06, cv1 + 0.06], [cw - 0.06, cv0 - 0.06, cw + 0.06, cv1 + 0.06]]:
		_box(b, e, q[0], q[1], FY, q[2], q[3], FY + 0.5, CosmosTown.STONE, false, 2)
		_box(b, e, q[0], q[1], top - 1.1, q[2], q[3], top - 0.5, CosmosTown.FRESCO, false)
	_box(b, e, -cw + 0.06, cv0 - 0.06, top - 1.1, cw - 0.06, cv0, top - 0.5, CosmosTown.FRESCO, false)
	for sd: float in [-1.0, 1.0]:
		_box(b, e, sd * (dw + 0.55), cv0 - 0.06, FY, sd * (cw - 0.06), cv0, FY + 0.5, CosmosTown.STONE, false, 2)


## Its great doorway: the frame inside it (the leaf - TownDoors' - shut against it, flush: nothing over its swing), a
## carved surround and lintel outside, the empire's sign over it; its threshold one of the town's doors.
static func _door(b, e: Dictionary, cv0: float, top: float, emp: String) -> void:
	var dw := BuildKit.DOOR_W * 0.5 * DOOR_K
	var dh := BuildKit.DOOR_H * DOOR_K
	var leaf := (BuildKit.DOOR_W * 0.5 - 0.09) * DOOR_K   # (the leaf's half width: its edges)
	var vm := cv0 + WALL * 0.5
	var lt := (BuildKit.DOOR_H - 0.06) * DOOR_K + 0.01     # (its top, and a hair)
	for sd: float in [-1.0, 1.0]:   # (the jambs: the wall's outer half, the leaf shut against their backs)
		_box(b, e, sd * dw, cv0, FY, sd * leaf, vm - 0.07, FY + dh, CosmosTown.TRIM, false, 2)
	_box(b, e, -dw, cv0, FY + lt, dw, vm - 0.07, FY + dh, CosmosTown.TRIM, false)
	# (outside: the surround, the lintel - Mycenae's great stone and the relieving triangle; the others' a gilt band)
	var sw := dw + 0.55
	for sd: float in [-1.0, 1.0]:
		_box(b, e, sd * dw, cv0 - 0.16, FY, sd * sw, cv0, FY + dh + 0.55, CosmosTown.PALE if emp != "mycenae" else CosmosTown.STONE, false, 2)
	_box(b, e, -sw - 0.2, cv0 - 0.22, FY + dh, sw + 0.2, cv0, FY + dh + 0.75, CosmosTown.PALE if emp != "mycenae" else CosmosTown.STONE, false)
	_box(b, e, -sw - 0.25, cv0 - 0.26, FY + dh + 0.75, sw + 0.25, cv0, FY + dh + 0.9, CosmosTown.GILT, false)
	if emp == "mycenae":
		var y0 := FY + dh + 0.9
		var y1 := minf(y0 + 2.3, top - 1.2)
		var n := -(e["in"] as Vector3)
		b.quad(at(e, -dw, cv0 - 0.02, y0), at(e, dw, cv0 - 0.02, y0), at(e, 0.0, cv0 - 0.02, y1), at(e, 0.0, cv0 - 0.02, y1), n, Color(CosmosTown.RED / 255.0, b.rng.randf(), 0.0))
		var c := at(e, 0.0, cv0 - 0.06, y0)   # (the Lion Gate's column, on its altar, in the triangle)
		b.box(c + Vector3(-0.35, 0, -0.35), c + Vector3(0.35, 0.25, 0.35), CosmosTown.STONE, false)
		b.lathe(c + Vector3(0, 0.25, 0), [Vector2(0.12, 0.0), Vector2(0.18, 1.05), Vector2(0.28, 1.15), Vector2(0.22, 1.3)], 10, CosmosTown.STONE, false)
	elif emp == "sparta":
		b.shield(at(e, 0.0, cv0 - 0.3, FY + dh + 1.6), -(e["in"] as Vector3), 0.6)
	b.doors.append([e["door"], -(e["in"] as Vector3), DOOR_K])


## Athens', Ionia's and Sparta's: the ring of columns round the hall, the architrave, frieze and cornice, the gable.
static func _peristyle(b, e: Dictionary, top: float, emp: String) -> void:
	var cu := 10.5
	var v0 := 2.7
	var v1 := 31.3
	var pts: Array = []
	for i in 6:
		var u := -cu + i * (cu * 2.0 / 5.0)
		pts.append([u, v0])
		pts.append([u, v1])
	for j in range(1, 7):
		var v := v0 + j * (v1 - v0) / 7.0
		pts.append([-cu, v])
		pts.append([cu, v])
	for p: Array in pts:
		b.column(at(e, float(p[0]), float(p[1]), FY), COL_H, 0.8)
	_box(b, e, -11.6, 1.6, top, 11.6, 32.4, top + 0.9, CosmosTown.PALE)                       # (the architrave: the ceiling over all)
	_box(b, e, -11.5, 1.7, top + 0.9, 11.5, 32.3, top + 1.6, CosmosTown.FRESCO if emp != "sparta" else CosmosTown.STONE, false, 3)
	_box(b, e, -11.9, 1.3, top + 1.6, 11.9, 32.7, top + 1.8, CosmosTown.TRIM, false)            # (the cornice)
	if emp == "sparta":   # (its frieze hung with bronze shields)
		var n := -(e["in"] as Vector3)
		for i in 5:
			b.shield(at(e, -8.0 + i * 4.0, 1.66, top + 1.25), n, 0.32)
	var a := at(e, -11.9, 1.3)
	var c := at(e, 11.9, 32.7)
	b.gable(Vector2(minf(a.x, c.x), minf(a.z, c.z)), Vector2(maxf(a.x, c.x), maxf(a.z, c.z)), top + 1.8, 3.6)


## The others': a porch of columns before the hall under a flat roof over all; Minoa's horns and banners, Mycenae's
## gold band, the Cyclades' dome.
static func _porch(b, e: Dictionary, top: float, emp: String) -> void:
	for u: float in [-9.9, -6.3, -2.7, 2.7, 6.3, 9.9]:   # (the middle way wider: the door's)
		b.column(at(e, u, 3.0, FY), COL_H, 0.7, emp == "minoa" or emp == "")
	_box(b, e, -11.6, 1.6, top, 11.6, 32.4, top + 0.9, CosmosTown.PALE if emp != "mycenae" else CosmosTown.STONE)   # (the roof: the ceiling over all)
	var band := CosmosTown.FRESCO if emp in ["minoa", ""] else (CosmosTown.TRIM if emp == "mycenae" else CosmosTown.RED)
	_box(b, e, -11.65, 1.55, top + 0.9, 11.65, 32.45, top + 1.35, band, false, 3)
	_box(b, e, -11.8, 1.4, top + 1.35, 11.8, 32.6, top + 1.55, CosmosTown.TRIM if emp != "cyclades" else CosmosTown.PALE, false)
	var n := -(e["in"] as Vector3)
	match emp:
		"cyclades":
			b.dome(at(e, 0.0, float(e["vs"]) - 6.0, top + 1.55), 7.0, CosmosTown.RED)
		"mycenae":
			pass
		_:
			var along_x := absf((e["rt"] as Vector3).x) > 0.5
			for i in 7:
				b.horns(at(e, -9.0 + i * 3.0, 2.2, top + 1.55), along_x, CosmosTown.GILT, 6)
			b.horns(at(e, 0.0, float(e["vs"]), top + 1.55), along_x, CosmosTown.GILT, 8)
			if emp == "minoa":   # (its roof: plastered inside its red edge, a lantern of blue glass down its middle)
				(load(CosmosTown.FACADE) as GDScript).call("temple_roof", b, e, at, _box, top + 1.55)
			for sd: float in [-1.0, 1.0]:
				b.banner(at(e, sd * 6.0, 0.3, 0.0), n, 5.2)


## Its altar before the god: a block, the empire's band round it, a gilt top; offerings on it - a gold bowl, fruit, a
## lamp - and its sacred sign.
static func _altar(b, e: Dictionary, va: float, emp: String) -> void:
	_box(b, e, -1.15, va - 0.55, FY, 1.15, va + 0.55, FY + 0.95, CosmosTown.STONE, true, 2)
	_box(b, e, -1.18, va - 0.58, FY + 0.45, 1.18, va + 0.58, FY + 0.75, CosmosTown.FRESCO, false, 3)
	_box(b, e, -1.25, va - 0.62, FY + 0.95, 1.25, va + 0.62, FY + 1.05, CosmosTown.GILT, false)
	var y := FY + 1.05
	b.lathe(at(e, -0.6, va, y), [Vector2(0.06, 0.0), Vector2(0.24, 0.1), Vector2(0.26, 0.13)], 10, CosmosTown.GILT, false)   # (the bowl)
	b.lathe(at(e, -0.6, va, y + 0.06), [Vector2(0.18, 0.0), Vector2(0.0, 0.05)], 8, CosmosTown.RED, false)                   # (its wine)
	b.lathe(at(e, 0.65, va + 0.1, y), [Vector2(0.08, 0.0), Vector2(0.1, 0.05), Vector2(0.03, 0.12), Vector2(0.02, 0.18)], 6, TownLamps.BRONZE, false)   # (an oil lamp)
	b.lathe(at(e, 0.65, va + 0.1, y + 0.18), [Vector2(0.03, 0.0), Vector2(0.025, 0.06), Vector2(0.0, 0.14)], 5, BuildKit.FLAME, false)
	for k in 3:   # (fruit in a heap)
		b.lathe(at(e, 0.1 + k * 0.17, va - 0.25, y), [Vector2(0.0, 0.0), Vector2(0.07, 0.03), Vector2(0.075, 0.07), Vector2(0.0, 0.13)], 6, CosmosTown.JAR if k != 1 else CosmosTown.RED, false)
	b._sacred(at(e, 0.0, va + 0.25, y))


# --- Its people (Cosmos's: town_civic.gd's people_tick, prompt, talk) ------------------------------

## Priest `x` of town `t` (made by town_civic's people_tick - its post `i`): unarmed, robed, named.
static func dress(x: Node, t: Node, i: int) -> void:
	var emp := str(t.site.get("empire", ""))
	var g: Array = GODS.get(STATUE.GOD_OF.get(emp, "potnia"), GODS["potnia"])
	x.role = "priest"
	x.weapon = ""
	x.set_meta("attire", robe(emp))
	var town := str(t.site.get("name", ""))
	var h := absi(hash(town + "#temple%d" % i))
	var nm := "%s %s" % [People.GIVEN[h % People.GIVEN.size()], People.FAMILY[absi(hash("temple%d@" % i + town)) % People.FAMILY.size()]]
	x.label = ("%s, high %s of %s" if i == 0 else "%s, %s of %s") % [nm, str(g[1]), str(g[0])]


## The words on `emp`'s temple's signpost.
static func sign_name(emp: String) -> String:
	return str(SIGN.get(STATUE.GOD_OF.get(emp, "potnia"), "Temple"))


## A priest's robe in `emp`'s temple: white linen, the empire's colour, gold (CosmosModels' recolouring).
static func robe(emp: String) -> Array:
	var c := Galaxy.empire_color(emp) if emp != "" else Color(0.7, 0.2, 0.15)
	return [Color(0.95, 0.93, 0.88, 0.95), Color(c.r, c.g, c.b, 1.0), Color(1.0, 0.85, 0.45, 0.85)]


## The prompt's words by priest `x`.
static func prompt_text(x: Node) -> String:
	var l := str(x.label)
	return "Talk to the priestess" if l.contains("priestess") else "Talk to the priest"


## Talking to priest `x` of town `t` (Cosmos.converse: lines, then choices).
static func talk(cosmos: Node, x: Node, t: Node) -> void:
	var me := str(x.label)
	var emp := str(t.site.get("empire", ""))
	var g: Array = GODS.get(STATUE.GOD_OF.get(emp, "potnia"), GODS["potnia"])
	var town := str(t.site.get("name", ""))
	var bye := ["Farewell", func(): cosmos.converse([[me, "Go with %s's favour." % str(g[0])]], [])]
	cosmos.converse([[me, "Be welcome in the house of %s, the god of %s. Speak softly - %s hears everything said under this roof." % [str(g[0]), town, str(g[0])]]],
		[["Who is your god?", func(): cosmos.converse([[me, str(g[2])]], [bye])],
		["What does the god ask?", func(): cosmos.converse([[me, str(g[3])]], [bye])],
		bye])
