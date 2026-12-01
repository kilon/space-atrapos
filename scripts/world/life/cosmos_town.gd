class_name CosmosTown
extends CosmosSolids
## A town on a planet (the 3D game): the Aegean towns of the 2D game in 3D -
## a city round a palace, or a village - in the empire's looks (its palette:
## BuildingLook's themes - Minoan ochre walls and red columns, Athenian white
## and blue, Spartan bronze...). Laid out from its look's models by its seed:
##   the palace - wings of 1-3 storeys round a central court (stepped
##     masses, fresco bands, cornices, windows, horns of consecration on the
##     roofs), a colonnade of Aegean columns (wider at the top, dark
##     capitals), a gateway, an altar, a grand staircase up onto the roofs;
##   houses - flat-roofed blocks of 1-3 storeys on lots along lanes, doors,
##     windows, parapets, now and then horns, a roof pergola;
##   a shrine (three rooms, the middle one tallest, columns in front), a
##     storehouse with its jars (pithoi), a landing field for your ship.
## Each empire builds its own way (from its tile sheet - data/sprites/tile_<empire>_*):
##   Minoa - plaster and timber, red columns wider at the top, horns of
##     consecration, running spirals;
##   Athens - marble ashlar, white Doric columns, the meander, tiled gable
##     roofs with pediments on its temple and its great hall, acroteria;
##   Sparta - grey limestone on a crimson base, bronze shields hung on its
##     walls, lambdas, plain flat roofs;
##   Mycenae - cyclopean masonry (great many-sided blocks), a gold band, the
##     relieving triangle over its doors, red columns, a beehive tholos for a
##     shrine;
##   Ionia - marble between lapis bands, slim lapis columns under gold
##     volutes, a gold armillary on a roof here and there, a temple;
##   the Cyclades - whitewashed cubes with blue bands and blue domes, square
##     pillars, a marble figure before the chapel.
## Every building is a model (TownLook: art/models/towns/<look>/ - ECurve
## objects edited in Morpheas, baked once from the old builder: on 2026-12-01) laid out here by the seed - a house of the look's six that fits
## each lot, its door to the street. All drawn as a mesh a block, colours in its
## vertices as slots (building shader: the palette's colours are shader
## parameters - recolour a town by setting them), put together on a worker.
## What's solid of each model (its parts' extras) is solid here (Cosmos:
## walker_bumps, the camera) and low ones are floors: stairs, roofs.
## The ground under a town is levelled (PlanetShape.flats).

const WALL_T := BuildKit.WALL_T   # m: the buildings' walls (the kit's)
const DOOR_W := BuildKit.DOOR_W
const DOOR_H := BuildKit.DOOR_H
const CELL := 8.0              # the solids' grid
const CHUNK := 48.0            # m: a mesh a block this size
const FLOOR := 0.15             # m: a building's floor over the ground
const STOREY := FLOOR + BuildKit.WALL_H   # (a storey's top: the kit's)
const SHADER := preload("res://shaders/world/building.gdshader")
## Slots (the vertices' red channel): the palette's parts.
enum { WALL, STONE, PALE, RED, BLACK, FRESCO, TRIM, DARK, HORNS, WOOD, JAR, ROOF }
## The empires' looks: [wall, stone, pale, column, capital, fresco, trim, dark, horns, wood, jar, roof],
## and the columns' taper (> 1: wider at the top, the Aegean way).
const LOOKS := {
	"minoa": [[0.93, 0.83, 0.64], [0.76, 0.72, 0.64], [0.9, 0.88, 0.82], [0.62, 0.1, 0.07], [0.08, 0.07, 0.07], [0.18, 0.42, 0.75],
		[0.55, 0.14, 0.08], [0.05, 0.04, 0.035], [0.93, 0.9, 0.84], [0.36, 0.22, 0.12], [0.7, 0.38, 0.2], [0.82, 0.74, 0.6], 1.35],
	"athens": [[0.94, 0.94, 0.95], [0.82, 0.82, 0.8], [0.95, 0.95, 0.96], [0.2, 0.33, 0.7], [0.86, 0.76, 0.48], [0.18, 0.32, 0.72],
		[0.84, 0.72, 0.42], [0.05, 0.05, 0.07], [0.97, 0.97, 0.97], [0.36, 0.24, 0.14], [0.72, 0.52, 0.4], [0.88, 0.88, 0.88], 0.8],
	"sparta": [[0.62, 0.58, 0.52], [0.52, 0.5, 0.46], [0.72, 0.68, 0.62], [0.5, 0.09, 0.06], [0.6, 0.4, 0.18], [0.55, 0.1, 0.06],
		[0.7, 0.45, 0.2], [0.06, 0.04, 0.03], [0.78, 0.7, 0.6], [0.3, 0.18, 0.1], [0.6, 0.4, 0.3], [0.56, 0.52, 0.47], 0.85],
	"mycenae": [[0.64, 0.62, 0.57], [0.5, 0.48, 0.45], [0.75, 0.72, 0.66], [0.45, 0.18, 0.1], [0.95, 0.76, 0.28], [0.5, 0.2, 0.12],
		[0.9, 0.72, 0.28], [0.05, 0.045, 0.04], [0.85, 0.82, 0.75], [0.33, 0.22, 0.13], [0.62, 0.36, 0.2], [0.55, 0.53, 0.5], 1.3],
	"ionia": [[0.95, 0.93, 0.88], [0.8, 0.78, 0.72], [0.93, 0.92, 0.88], [0.16, 0.24, 0.62], [0.95, 0.78, 0.35], [0.25, 0.4, 0.95],
		[0.95, 0.78, 0.35], [0.04, 0.05, 0.08], [0.96, 0.94, 0.9], [0.35, 0.23, 0.13], [0.7, 0.4, 0.22], [0.85, 0.82, 0.76], 0.85],
	"cyclades": [[0.98, 0.98, 0.97], [0.86, 0.85, 0.82], [0.97, 0.97, 0.96], [0.12, 0.42, 0.78], [0.95, 0.95, 0.95], [0.1, 0.5, 0.85],
		[0.12, 0.42, 0.78], [0.05, 0.08, 0.12], [0.98, 0.98, 0.98], [0.3, 0.24, 0.18], [0.72, 0.44, 0.26], [0.95, 0.95, 0.94], 1.25],
	"pirates": [[0.34, 0.32, 0.36], [0.3, 0.28, 0.3], [0.4, 0.38, 0.4], [0.35, 0.05, 0.08], [0.12, 0.1, 0.1], [1.0, 0.25, 0.15],
		[0.25, 0.08, 0.08], [0.03, 0.03, 0.03], [0.6, 0.55, 0.5], [0.2, 0.15, 0.1], [0.4, 0.25, 0.18], [0.3, 0.28, 0.3], 1.0],
	# (underground: the old labyrinths' dressed stone, a cave's rock - CosmosDungeon)
	"dungeon": [[0.36, 0.34, 0.31], [0.26, 0.24, 0.22], [0.5, 0.47, 0.42], [0.5, 0.1, 0.07], [0.08, 0.07, 0.06], [0.2, 0.3, 0.45],
		[0.55, 0.42, 0.2], [0.03, 0.03, 0.03], [0.7, 0.66, 0.58], [0.3, 0.2, 0.12], [0.5, 0.3, 0.18], [0.2, 0.19, 0.18], 1.35],
	"cave": [[0.33, 0.28, 0.23], [0.25, 0.21, 0.17], [0.4, 0.35, 0.29], [0.4, 0.3, 0.22], [0.1, 0.08, 0.07], [0.3, 0.32, 0.3],
		[0.3, 0.25, 0.2], [0.03, 0.03, 0.03], [0.5, 0.45, 0.4], [0.3, 0.2, 0.12], [0.45, 0.3, 0.2], [0.18, 0.16, 0.14], 1.0],
	"": [[0.9, 0.72, 0.48], [0.78, 0.64, 0.46], [0.9, 0.8, 0.64], [0.75, 0.4, 0.2], [0.25, 0.16, 0.1], [0.2, 0.6, 0.6],
		[0.7, 0.4, 0.2], [0.05, 0.04, 0.03], [0.92, 0.85, 0.72], [0.36, 0.22, 0.12], [0.7, 0.38, 0.2], [0.8, 0.66, 0.48], 1.2]}
const ROUGH := [0.85, 0.9, 0.7, 0.55, 0.5, 0.75, 0.6, 0.9, 0.8, 0.85, 0.8, 0.9]
## The fresco band's pattern (the building shader's band_style): 0 running spirals, 1 the meander, 2 lambdas, 3 rosettes, 4 egg and dart.
const BANDS := {"athens": 1, "sparta": 2, "mycenae": 3, "ionia": 4, "cyclades": 0, "minoa": 0}
const NAMES := ["Amnisos", "Phaistos", "Zakros", "Malia", "Gournia", "Tylissos", "Archanes", "Myrtos", "Pyrgos",
	"Palaikastro", "Kommos", "Mochlos", "Vathypetro", "Galatas", "Petras", "Sklavokampos", "Pseira", "Kato Zakros"]
## The other empires' towns: their own places (the Attic demes, Sparta's villages
## and Laconia's towns, the Argolid's, Ionia's cities, the Cyclades' old settlements).
const TOWN_NAMES := {
	"athens": ["Acharnai", "Kephisia", "Kolonos", "Melite", "Alopeke", "Kydathenaion", "Paiania", "Aixone", "Halai",
		"Lamptrai", "Anaphlystos", "Kollytos", "Skambonidai", "Probalinthos"],
	"sparta": ["Pitane", "Mesoa", "Limnai", "Kynosoura", "Aigys", "Leuktron", "Pharis", "Bryseai", "Thalamai", "Pephnos",
		"Krokeai", "Glympeis"],
	"mycenae": ["Midea", "Dendra", "Prosymna", "Berbati", "Asine", "Lerna", "Nauplion", "Kleonai", "Phlious", "Hysiai",
		"Zygouries", "Mases"],
	"ionia": ["Teos", "Priene", "Myous", "Kolophon", "Erythrai", "Klazomenai", "Phokaia", "Lebedos", "Magnesia", "Didyma",
		"Notion", "Larisa"],
	"cyclades": ["Phylakopi", "Ayia Irini", "Grotta", "Skarkos", "Markiani", "Daskalio", "Koukounaries", "Mikri Vigla",
		"Panormos", "Arkesine", "Aigiale", "Zas"],
}

var site := {}                 # {dir, h, r, kind, seed, yaw, empire, name}
var planet: CosmosPlanet
var spots: Array = []          # open ground (town-local): where people walk
var port := Vector3.ZERO       # the landing field's middle (town-local)
var doors: Array = []          # [threshold, out] (town-local): its buildings' doorways
var lamps: Array = []          # [flame, kind, light's place, ground] (town-local): its lamps (TownLamps)
var streets: Array = []        # its streets (TownStreets.pieces)
var lit := -1.0                # its lamps' light now (TownLamps.night_of: 0 day .. 1 night)
var built := false
var _task := -1
var _out := {}                 # the worker's: mesh, solids, grid, spots
var _stop := [false]            # (its build told to stop: the town leaving)
static var _mats := {}         # empire -> ShaderMaterial


## A planet's town sites: a city (with its palace) and a village or two, on
## dry ground level enough, apart. Ocean and ice worlds only (the inhabited
## kinds); none on a pirates' world.
## All within CosmosPlanet.LIVED_LAT of its equator (its local Y its axis: there
## a day and a night each at most 12 min - CosmosPlanet's day).
## `day` (tests): a direction (planet-local) the towns are kept towards - the city
## near it, the villages anywhere on that side.
static func sites(shape: PlanetShape, rec: Dictionary, empire: String, day := Vector3.ZERO) -> Array:
	var out: Array = []
	var type := str(rec.get("type", ""))
	if shape.kind != "rocky" or empire == "pirates" or type in ["moon", "volcanic", "akrotiri", "selene"]:
		return out
	if not (shape.sea in [1, 2] or type in ["ocean", "ice", "thalassa", "krystallos"]):
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = int(rec.get("seed", 1)) * 31 + 7
	var want := rng.randi_range(3, 5)
	var tries := 0
	while out.size() < want and tries < 400:   # (rugged worlds: few level spots - looked for longer)
		tries += 1
		var kind := "city" if out.is_empty() else "village"
		var r := 175.0 if kind == "city" else 130.0     # (the town, its landing field)
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if absf(d.y) > sin(CosmosPlanet.LIVED_LAT):   # (off its polar lands: within LIVED_LAT of the equator its days and nights each at most 12 min - CosmosPlanet's day)
			continue
		if day != Vector3.ZERO and d.dot(day) < (0.55 if kind == "city" else 0.15) - tries * 0.004:
			continue
		var far := true
		for o in out:
			if (o["dir"] as Vector3).dot(d) > cos(2500.0 / shape.radius):
				far = false
		if not far:
			continue
		var h0 := shape.raw_height(d)
		if h0 < 4.0 or h0 > shape.amp * 1.5:   # (lowlands and level highlands - the flatness below keeps them off the ranges)
			continue
		var t1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var t2 := d.cross(t1)
		var lo := h0
		var hi := h0
		var sum := h0
		for k in 8:
			var o := t1.rotated(d, k * TAU / 8.0) * r * (0.6 if k % 2 else 1.0)
			var hh := shape.raw_height((d * shape.radius + o).normalized())
			lo = minf(lo, hh)
			hi = maxf(hi, hh)
			sum += hh
		if hi - lo > 22.0 or lo < 2.5:   # (its ground levelled - PlanetShape.flats - blended back over 60 m)
			continue
		var h := sum / 9.0
		var names: Array = TOWN_NAMES.get(empire, NAMES)
		var name: String = names[(int(rec.get("seed", 1)) + out.size() * 7) % names.size()]
		out.append({"dir": d, "h": h, "r": r, "kind": kind, "seed": rng.randi(), "yaw": rng.randf() * TAU,
			"empire": empire, "name": name, "t1": t1, "t2": t2})
	_more_sites(shape, rec, empire, day, out)   # (roads: more cities and villages - CosmosRoads)
	_second_city(shape, rec, empire, out)   # (at least two cities a world, joined by a main road)
	return out


# --- Roads (CosmosRoads): a world's further cities and villages -----------------------
## Up to two more cities and two more villages, appended after the first sites
## (those stay where they were: saves, the maps), from a seed of their own, on the
## same kind of ground - nearer each other (MORE_APART m): the road network's
## stops. A city's on the day side, a village anywhere it's light.
const MORE_APART := 1700.0


static func _more_sites(shape: PlanetShape, rec: Dictionary, empire: String, day: Vector3, out: Array) -> void:
	if out.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(rec.get("seed", 1)) * 53 + 19
	var cities := rng.randi_range(0, 2)
	var villages := rng.randi_range(1, 2)
	var used: Array = out.map(func(o): return str(o["name"]))
	var names: Array = TOWN_NAMES.get(empire, NAMES)
	var tries := 0
	while (cities > 0 or villages > 0) and tries < 300:
		tries += 1
		var kind := "city" if cities > 0 else "village"
		var r := 175.0 if kind == "city" else 130.0
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if absf(d.y) > sin(CosmosPlanet.LIVED_LAT):   # (off its polar lands, as the first)
			continue
		if day != Vector3.ZERO and d.dot(day) < (0.3 if kind == "city" else 0.05) - tries * 0.003:
			continue
		if out.any(func(o): return (o["dir"] as Vector3).dot(d) > cos(MORE_APART / shape.radius)):
			continue
		var h0 := shape.raw_height(d)
		if h0 < 4.0 or h0 > shape.amp * 1.5:
			continue
		var t1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var lo := h0
		var hi := h0
		var sum := h0
		for k in 8:
			var o := t1.rotated(d, k * TAU / 8.0) * r * (0.6 if k % 2 else 1.0)
			var hh := shape.raw_height((d * shape.radius + o).normalized())
			lo = minf(lo, hh)
			hi = maxf(hi, hh)
			sum += hh
		if hi - lo > 22.0 or lo < 2.5:
			if tries > 200 and kind == "city":
				cities -= 1   # (no room for another city: villages then)
			continue
		var name := ""
		for k in names.size():
			var nm: String = names[(int(rec.get("seed", 1)) * 3 + out.size() * 11 + k) % names.size()]
			if not nm in used:
				name = nm
				break
		if name == "":
			name = "%s %s" % [names[rng.randi() % names.size()], ["Kato", "Ano", "Nea"][out.size() % 3]]
		used.append(name)
		out.append({"dir": d, "h": sum / 9.0, "r": r, "kind": kind, "seed": rng.randi(), "yaw": rng.randf() * TAU,
			"empire": empire, "name": name, "t1": t1, "t2": d.cross(t1)})
		if kind == "city":
			cities -= 1
		else:
			villages -= 1


## A world with only one city gets a second (appended - the others stay where they
## were: saves, the maps), from a seed of its own: on the same kind of ground, apart
## from the others, and on the same land as the first - dry ground all the way
## between them (a main road joins them: CosmosRoads), or failing that, across a
## strait narrow enough for a causeway (CAUSEWAY m of water), then a long one
## (LONG_CAUSEWAY - the islands of an ocean world), then nearer, rougher ground.
const CAUSEWAY := 420.0
const LONG_CAUSEWAY := 1600.0


static func _second_city(shape: PlanetShape, rec: Dictionary, empire: String, out: Array) -> void:
	if out.is_empty():
		return
	var cities: Array = out.filter(func(o): return o["kind"] == "city")
	for a in cities:   # (two cities a main road can join already: none needed)
		for b in cities:
			if a != b and _joinable(shape, a["dir"], b["dir"]):
				return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(rec.get("seed", 1)) * 89 + 41
	var used: Array = out.map(func(o): return str(o["name"]))
	var names: Array = TOWN_NAMES.get(empire, NAMES)
	# (each pass: [water allowed, the ground's unevenness allowed, nearest, furthest] - dry land first;
	# by the first city, else by another - an island with no room for a second)
	for anchor in cities:
		var A: Vector3 = anchor["dir"]
		for ps in [[0.0, 22.0, MORE_APART, 6500.0], [CAUSEWAY, 22.0, MORE_APART, 6500.0], [LONG_CAUSEWAY, 30.0, 1200.0, 9000.0], [LONG_CAUSEWAY, 34.0, 800.0, 9000.0]]:
			var ax := A.cross(Vector3.UP if absf(A.y) < 0.9 else Vector3.RIGHT).normalized()
			for tries in 1000:   # (round the anchor, between the nearest and the furthest: few wasted)
				var d := A.rotated(ax.rotated(A, rng.randf() * TAU), rng.randf_range(float(ps[2]), float(ps[3])) / shape.radius).normalized()
				if absf(d.y) > sin(CosmosPlanet.LIVED_LAT):
					continue
				var dist := acos(clampf(A.dot(d), -1.0, 1.0)) * shape.radius
				if dist < float(ps[2]) or dist > float(ps[3]):
					continue
				if out.any(func(o): return (o["dir"] as Vector3).dot(d) > cos(float(ps[2]) / shape.radius)):
					continue
				var h0 := shape.raw_height(d)
				if h0 < 4.0 or h0 > shape.amp * 1.5:
					continue
				var t1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
				var lo := h0
				var hi := h0
				var sum := h0
				for k in 8:
					var o := t1.rotated(d, k * TAU / 8.0) * 175.0 * (0.6 if k % 2 else 1.0)
					var hh := shape.raw_height((d * shape.radius + o).normalized())
					lo = minf(lo, hh)
					hi = maxf(hi, hh)
					sum += hh
				if hi - lo > float(ps[1]) or lo < 2.5:
					continue
				if water_between(shape, A, d, float(ps[0])) > float(ps[0]):
					continue
				var name := ""
				for k in names.size():
					var nm: String = names[(int(rec.get("seed", 1)) * 5 + 3 + k) % names.size()]
					if not nm in used:
						name = nm
						break
				if name == "":
					name = "%s Nea" % names[rng.randi() % names.size()]
				out.append({"dir": d, "h": sum / 9.0, "r": 175.0, "kind": "city", "seed": rng.randi(), "yaw": rng.randf() * TAU,
					"empire": empire, "name": name, "t1": t1, "t2": d.cross(t1), "second": true})
				return


## Can a main road join cities at a and b (unit dirs)? Near enough, a causeway's water at most between.
static func _joinable(shape: PlanetShape, a: Vector3, b: Vector3) -> bool:
	return acos(clampf(a.dot(b), -1.0, 1.0)) * shape.radius < 9000.0 and water_between(shape, a, b, LONG_CAUSEWAY) <= LONG_CAUSEWAY


## Metres of sea (or a frozen sea's ice) along the great circle a..b (unit dirs), looked at every 40 m.
static func water_between(shape: PlanetShape, a: Vector3, b: Vector3, stop := INF) -> float:
	var L := acos(clampf(a.dot(b), -1.0, 1.0)) * shape.radius
	if shape.sea == 0:
		return 0.0
	var n := maxi(2, ceili(L / 40.0))
	var wet := 0.0
	for i in n + 1:
		if shape.raw_height(a.slerp(b, float(i) / n).normalized()) < 1.2:
			wet += L / n
			if wet > stop:
				return wet   # (more than asked about: no need to count on)
	return wet


## Its levelled ground: PlanetShape.flats entries.
static func flats_of(towns: Array, radius: float) -> Array:
	var out: Array = []
	for s in towns:
		var r: float = s["r"]
		out.append([s["dir"], cos(r / radius), cos((r + 60.0) / radius), float(s["h"]), cos((r + 12.0) / radius)])
	return out


## The town's frame on its planet (planet-local).
static func frame(s: Dictionary, radius: float) -> Transform3D:
	var u: Vector3 = s["dir"]
	var x: Vector3 = (s["t1"] as Vector3).rotated(u, float(s["yaw"]))
	return Transform3D(Basis(x, u, x.cross(u)), u * (radius + float(s["h"])))


func setup(pl: CosmosPlanet, s: Dictionary) -> void:
	planet = pl
	site = s
	name = str(s["name"]).replace(" ", "_")
	add_to_group("cam_solid")
	set_meta("cam_reach", float(s["r"]) + 60.0)
	set_meta("edit_key", "town/%s/%s/%d" % [str(s.get("empire", "")), str(s["kind"]), int(s["seed"])])   # (the Live Editor's edits: this town - its seed lays it out)
	TownLook.request(TownLook.town_set(str(s.get("empire", ""))))   # (its models loading on workers as you come near its world)



## Its buildings wanted (near) or not (far): built on a worker, or let go.
func want(on: bool) -> void:
	if on and not built and _task < 0:
		if not TownLook.ready(TownLook.town_set(str(site["empire"]))):
			return   # (its buildings' models still coming in - read on workers: asked again next tick)
		var seed: int = site["seed"]
		var kind: String = site["kind"]
		var empire: String = site["empire"]
		_stop = [false]
		var stop := _stop
		var out := {}   # (the worker's: into this, not into the town - it may be gone first: _exit_tree lets the job go)
		_out = out
		_task = Jobs.add(func():
			if not stop[0]:
				out.merge(_make(kind, seed, empire, stop)), false, "town")
	elif not on and built:
		for ch in get_children():
			if not ch is OmniLight3D:
				ch.queue_free()
		_solids = []
		_grid = {}
		lamps = []
		lit = -1.0
		built = false


## Its name on the HUD: the palace's for a city.
func title() -> String:
	return ("Palace of %s" if str(site["kind"]) == "city" else "%s") % str(site["name"])


## Its meshes and solids in, once the worker's done (Cosmos checks).
func poll() -> bool:
	if built:
		return true
	if not _blocks.is_empty():
		_add_block()   # (its blocks put in one a frame: each a GPU upload - all at once, a long frame in a browser)
		if not _blocks.is_empty():
			return false
		built = true
		return true
	if _task < 0 or not Jobs.done(_task):
		return false
	Jobs.wait(_task)
	_task = -1
	_blocks = (_out["meshes"] as Array).duplicate()   # (a block of the town a mesh: off-screen ones and far shadows not drawn)
	_solids = _out["solids"]
	_grid = _out["grid"]
	SolidsEdit.installed(self)   # (its solids as edited in the Live Editor, if they were)
	spots = _out["spots"]
	port = _out["port"]
	doors = _out["doors"]
	lamps = _out.get("lamps", [])
	streets = _out.get("streets", [])
	_pools = _out.get("pools", [])
	_out = {}
	if not _blocks.is_empty():
		_add_block()
	if _blocks.is_empty():
		built = true
	return built


var _blocks: Array = []   # (the town's meshes still to put in - poll, one a frame)
var _block_n := 0
var _pools: Array = []    # (its lamps' glows on the ground: mesh arrays, made into a mesh here - with the last block)


func _add_block() -> void:
	var m: ArrayMesh = _blocks.pop_front()
	var mi := MeshInstance3D.new()
	mi.name = "Buildings%d" % _block_n
	mi.mesh = m
	mi.material_override = material(str(site["empire"]))
	mi.visibility_range_end = 6000.0
	if lit < 0.0:
		lit = TownLamps.night_of(self)
	mi.set_instance_shader_parameter("lamp_lit", lit)   # (its lamps' flames: lit by night)
	add_child(mi)
	LodDriver.bind(mi)   # (its levels' slide measured from its box)
	_block_n += 1
	if _blocks.is_empty() and not _pools.is_empty():
		var pm := ArrayMesh.new()
		pm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _pools)
		_pools = []
		var gi := MeshInstance3D.new()
		gi.name = "LampPools"
		gi.mesh = pm
		gi.material_override = TownLamps.pool_material()
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.visibility_range_end = 3000.0
		gi.set_instance_shader_parameter("lamp_lit", lit)
		gi.visible = lit > 0.005
		add_child(gi)


## Its lamps' light (TownLamps): 0 by day .. 1 by night - on its meshes' flames and its glows on the ground.
func set_lit(v: float) -> void:
	if absf(v - lit) < 0.004 and not (v == 0.0 and lit != 0.0) and not (v == 1.0 and lit != 1.0):
		return
	lit = v
	for ch in get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).set_instance_shader_parameter("lamp_lit", v)
			if ch.name == "LampPools":
				ch.visible = v > 0.005


func _exit_tree() -> void:
	_stop[0] = true   # (leaving: its build stops where it is - let go, not waited for: a wait on a job still queued
	if _task >= 0:    # behind the pool's others held a gate jump's frame 360 ms; Jobs collects it once done)
		Jobs.drop(_task)
		_task = -1


## The building shader with an empire's palette (shared by its towns).
## `kit`: the building kit's own (BuildKit.material) - its trim and its black
## always metal (bronze), its paints and its flames' glow.
static func material(empire: String, kit := false) -> ShaderMaterial:
	var mk := empire + ("|kit" if kit else "")
	if _mats.has(mk):
		return _mats[mk]
	var L: Array = LOOKS.get(empire, LOOKS[""])
	var cols := PackedColorArray()
	var looks := PackedVector4Array()
	for i in 12:
		var c: Array = L[i]
		cols.append(Color(c[0], c[1], c[2]).srgb_to_linear())
		var metal := (i == BLACK and empire in ["sparta", "mycenae", "ionia"]) or (i == TRIM and empire in ["sparta", "mycenae", "ionia", "athens"])
		if kit and i in [TRIM, BLACK]:
			looks.append(Vector4(0.34 if i == TRIM else 0.45, 0.92 if i == TRIM else 0.8, 0.0, 0.0))
			continue
		looks.append(Vector4(0.4 if metal else ROUGH[i], 0.85 if metal else 0.0, 0.0, 0.0))
	var lm: Array = TownLamps.METAL.get(empire, TownLamps.METAL[""])   # (12: the flames - lit, no colour of their own; 13: the lamps' metal)
	cols.append(Color(0.02, 0.02, 0.02))
	looks.append(Vector4(1.0, 0.0, 0.0, 0.0))
	cols.append(Color(lm[0][0], lm[0][1], lm[0][2]).srgb_to_linear())
	looks.append(Vector4(float(lm[1]), 0.92, 0.0, 0.0))
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("slot_color", cols)
	m.set_shader_parameter("slot_look", looks)
	var nz := Cosmos.noise_ready()
	if nz:
		m.set_shader_parameter("noise_tex", nz)
	# (cut stone: 1 the stone, 2 the walls too, 0 none - rough rock; Mycenae's: cyclopean)
	m.set_shader_parameter("ashlar", 0.0 if empire == "cave" else (2.0 if empire in ["dungeon", "athens", "ionia", "sparta", "mycenae"] else 1.0))
	m.set_shader_parameter("cyclopean", 1.0 if empire == "mycenae" else 0.0)
	m.set_shader_parameter("band_style", int(BANDS.get(empire, 0)))
	var ink: Array = L[TRIM] if empire in ["sparta", "mycenae"] else [0.93, 0.88, 0.74]
	m.set_shader_parameter("band_ink", Color(ink[0], ink[1], ink[2]).srgb_to_linear())
	if kit:
		var pc := PackedColorArray()
		for c in BuildKit.PAINTS:
			pc.append(Color(c.r, c.g, c.b).srgb_to_linear())
		m.set_shader_parameter("paint_color", pc)
		m.set_shader_parameter("glow_color", Color(1.0, 0.55, 0.18))
	_mats[mk] = m
	return m


# (Walking, the ship's and the camera's obstacles: CosmosSolids - floor_top, push, indoors, push_ball, cam_hit.)

func is_built() -> bool:
	return built


# --- The layout and its mesh (on a worker) --------------------------------------------

## Everything built: {meshes, solids, grid, spots, port, doors, lamps, pools, streets, plan} - its buildings the models
## of its empire's look (TownLook: art/models/towns/<look>/ - ECurve objects, edited in Morpheas), laid out here: the
## palace (a city's) in the middle, the shrine, the storehouse and a city's logistics house where layout() says, a house
## (or a garden) on each lot between the streets - the one that fits it, its door to the street; the streets, the
## square and the landing field's stone paved (the town's ground), its lamps round it all (TownLamps.place). Its models
## read first (TownLook.ready / now: this only looks them up - any thread).
static func _make(kind: String, seed: int, empire: String, stop: Array = [false]) -> Dictionary:
	var lk := TownLook.look_of(empire)
	var T := Plan.new()
	T.rng.seed = seed
	T.emp = empire
	var lay := layout(kind)
	var half: float = lay["half"]
	if kind == "city":
		T.put(TownLook.building(lk, "palace"), Transform3D())
		T.taken.append(PALACE_RECT)
	T.put(TownLook.building(lk, "shrine"), Transform3D(Basis(), lay["shrine"]))
	T.taken.append(TownStreets.shrine_rect(lay["shrine"]))
	T.put(TownLook.building(lk, "storehouse"), Transform3D(Basis(), lay["store"]))
	T.taken.append(TownStreets.store_rect(lay["store"]))
	if lay.has("logistics"):
		T.put(TownLook.building(lk, "logistics"), Transform3D(Basis(), lay["logistics"]))
		T.taken.append(TownStreets.logistics_rect(lay["logistics"]))
	if stop[0]:
		return {}
	_streets(T, kind)
	_lots(T, kind, lk)
	if stop[0]:
		return {}
	# The paved square and the landing field beyond the houses.
	var port: Vector3 = lay["port"]
	T.box(Vector3(-half, -0.6, -half), Vector3(half, 0.04, half), PALE, false)
	T.box(port - Vector3(34, 0.6, 34), port + Vector3(34, 0.05, 34), STONE, false)
	for k in 4:   # (its corner lights: dark posts with red tops - solid: you walk round them, not through)
		T.put(TownLook.building(lk, "field_post"), Transform3D(Basis(), port + Vector3(32.0 * (1 if k % 2 else -1), 0, 32.0 * (1 if k < 2 else -1))))
	T.spots.append(port + Vector3(-36, 0, 0))
	var n0 := T.solids.size()
	if stop[0]:
		return {}
	var lmp := TownLamps.place(T, kind, empire)   # (round what's built: its lamps)
	if stop[0]:
		return {}
	var plan := CosmosSolids.merge_boxes(T.solids.slice(0, n0))   # (its buildings' boxes made long blocks: fewer to look through)
	T.solids = plan + T.solids.slice(n0)   # (and the lamps' posts, each its own)
	return {"meshes": T.meshes(), "solids": T.solids, "grid": T.grid(), "spots": T.spots, "port": port, "doors": T.doors,
		"lamps": lmp["lamps"], "pools": lmp["pools"], "streets": TownStreets.pieces(kind, empire), "plan": plan}


## The palace's ground (town-local: its court, its wings, the way round it) - no house on it.
const PALACE_RECT := Rect2(-36, -30, 72, 60)
## The houses (each look's: TownLook.BUILDINGS' house_a..f): [model, cells along its front (x, the door's side +z), cells deep].
const HOUSES := [["house_a", 2, 2], ["house_b", 2, 2], ["house_c", 3, 2], ["house_d", 3, 2], ["house_e", 3, 3], ["house_f", 2, 3]]
## A garden's (common/garden_a, _b): its width and depth - its wall along its -z side.
const GARDEN := Vector2(7.0, 7.0)


## Its streets (TownStreets): paved, a little over the square - the people's spots along them.
static func _streets(T: Plan, kind: String) -> void:
	for st in TownStreets.pieces(kind, T.emp):
		var r: Rect2 = st["r"]
		T.box(Vector3(r.position.x, -0.3, r.position.y), Vector3(r.end.x, 0.075, r.end.y), STONE, false, 2)
		var ax: int = st["along"]
		var n := maxi(1, int(r.size[ax] / 14.0))
		for k in n:
			var t := (k + 0.5) / n
			var p := Vector2(r.position.x + r.size.x * t, r.get_center().y) if ax == 0 else Vector2(r.get_center().x, r.position.y + r.size.y * t)
			T.spots.append(Vector3(p.x, 0, p.y))


## Houses on the lots of each block between the streets (TownStreets.cells), round
## what's taken (the palace, the shrine, the storehouse) - their doors onto a street
## where the lot has one; now and then a garden.
static func _lots(T: Plan, kind: String, lk: String) -> void:
	for cell in TownStreets.cells(kind, T.emp):
		var r: Rect2 = cell["r"]
		var sides: Array = cell["sides"]
		var nx := mini(maxi(1, ceili((r.size.x + 2.0) / 15.0)), floori((r.size.x + 2.0) / 8.5))
		var nz := mini(maxi(1, ceili((r.size.y + 2.0) / 15.0)), floori((r.size.y + 2.0) / 8.5))
		if nx < 1 or nz < 1:
			continue
		var lw := (r.size.x - (nx - 1) * 2.0) / nx
		var ld := (r.size.y - (nz - 1) * 2.0) / nz
		for i in nx:
			for j in nz:
				var lot := Rect2(r.position.x + i * (lw + 2.0), r.position.y + j * (ld + 2.0), lw, ld)
				if T.taken.any(func(t: Rect2): return t.intersects(lot.grow(1.5))):
					continue
				var ways: Array = []
				if i == 0 and sides[0]:
					ways.append(0)
				if i == nx - 1 and sides[1]:
					ways.append(1)
				if j == 0 and sides[2]:
					ways.append(2)
				if j == nz - 1 and sides[3]:
					ways.append(3)
				var door: int = ways[T.rng.randi() % ways.size()] if not ways.is_empty() else T.rng.randi() % 4
				if T.rng.randf() >= 0.86 or not _house(T, lk, lot, door):
					_garden(T, lot)


## A house on lot `r`, its door on side `door` (0 -x, 1 +x, 2 -z, 3 +z): one of the look's that fits, turned to it,
## its front on the lot's edge. False: none fits.
static func _house(T: Plan, lk: String, r: Rect2, door: int) -> bool:
	var front := r.size.x if door >= 2 else r.size.y
	var deep := r.size.y if door >= 2 else r.size.x
	var fits := HOUSES.filter(func(h): return int(h[1]) * BuildKit.CELL <= front + 1.0 and int(h[2]) * BuildKit.CELL <= deep + 1.0)
	if fits.is_empty():
		return false
	var h: Array = fits[T.rng.randi() % fits.size()]
	var w := int(h[1]) * BuildKit.CELL
	var d := int(h[2]) * BuildKit.CELL
	var size := Vector2(w, d) if door >= 2 else Vector2(d, w)
	var mn := r.position + Vector2(T.rng.randf() * maxf(r.size.x - size.x, 0.0), T.rng.randf() * maxf(r.size.y - size.y, 0.0))
	match door:   # (its front on the lot's street side)
		0: mn.x = r.position.x
		1: mn.x = r.end.x - size.x
		2: mn.y = r.position.y
		3: mn.y = r.end.y - size.y
	var yaw: float = [-PI * 0.5, PI * 0.5, PI, 0.0][door]   # (the model's door faces +z)
	var c := mn + size * 0.5
	T.put(TownLook.building(lk, str(h[0])), Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, 0, c.y)))
	return true


## A garden: storage jars and a low wall (common/garden_a or _b), on the lot's middle.
static func _garden(T: Plan, r: Rect2) -> void:
	var c := r.get_center()
	var flip := T.rng.randf() < 0.5
	T.put(TownLook.building("", "garden_b" if T.rng.randf() < 0.5 else "garden_a"),
		Transform3D(Basis(Vector3.UP, PI if flip else 0.0), Vector3(c.x, 0, c.y)))


## A town as it's laid out (on its worker): its pieces' faces in a builder for each block of CHUNK m (a mesh a block:
## off-screen ones and far shadows not drawn), its solids, spots, doorways, the ground taken.
class Plan:
	var rng := RandomNumberGenerator.new()
	var emp := ""
	var bins := {}             # Vector2i -> Builder
	var solids: Array = []
	var spots: Array = []
	var doors: Array = []      # [threshold, out]
	var taken: Array = []      # Rect2s

	func _bin(at: Vector3) -> Builder:
		var key := Vector2i(floori(at.x / CHUNK), floori(at.z / CHUNK))
		if not bins.has(key):
			var b := Builder.new()
			b.morph = true
			b.rng.seed = rng.randi()
			bins[key] = b
		return bins[key]

	## Model `path`'s piece `name` where `xf` puts it: its faces, its solids, its doorways and spots.
	func put(path: String, xf: Transform3D, name := "") -> Dictionary:
		var pc := TownLook.piece(path, name)
		if pc.is_empty():
			push_error("CosmosTown: no model %s %s (read first: TownLook.ready)" % [path, name])
			return pc
		TownLook.into(_bin(xf.origin), pc, xf)
		solids.append_array(TownLook.solids_at(pc, xf))
		var ex: Dictionary = pc.get("ex", {})
		for d in ex.get("doors", []):
			doors.append([xf * TownLook.vec(d[0]), xf.basis * TownLook.vec(d[1])])
		for sp in ex.get("spots", []):
			spots.append(xf * TownLook.vec(sp))
		return pc

	## A paving box a..b (the ground's: the streets, the square, the field's stone).
	func box(a: Vector3, b: Vector3, slot: int, solid := true, skip := 0) -> void:
		_bin((a + b) * 0.5).box(a, b, slot, false, skip)
		if solid:
			solids.append(AABB(a.min(b), (a.max(b) - a.min(b))))

	func meshes() -> Array:
		var out: Array = []
		for k in bins:
			if (bins[k] as Builder).verts.size() > 0:
				out.append((bins[k] as Builder).mesh())
		return out

	func grid() -> Dictionary:
		return CosmosSolids.grid_of(solids)


## Where a town's parts stand (town-local, y up): its square's half-size,
## the landing field's middle, the shrine, the storehouse and a city's logistics
## house - its warehouse of parcels, by the field (_make builds them there; the
## planet map's town plans label them).
static func layout(kind: String) -> Dictionary:
	var half := 85.0 if kind == "city" else 45.0
	if kind == "city":   # (on blocks of their own between the streets - TownStreets)
		return {"half": half, "port": Vector3(half + 38.0, 0, 0), "shrine": Vector3(-21, 0, 52), "store": Vector3(21, 0, -50), "logistics": LOGISTICS}
	return {"half": half, "port": Vector3(half + 38.0, 0, 0), "shrine": Vector3(-15.5, 0, -19), "store": Vector3(15.5, 0, -20)}


## A town's points of interest for its map: [id, name, town-local position] -
## the palace (a city's), the shrine, the storehouse, the landing field and,
## by a city's field, its logistics house (named at its clerk: the courier's
## office), its ore buyer and local pilot (CosmosSandbox.spots).
static func places(kind: String) -> Array:
	var lay := layout(kind)
	var out: Array = []
	if kind == "city":
		out.append(["palace", "Palace", Vector3.ZERO])
	out.append(["shrine", "Shrine", lay["shrine"]])
	out.append(["store", "Storehouse", lay["store"]])
	out.append(["field", "Landing field", lay["port"]])
	if kind == "city":   # (the logistics house named where its clerk stands: the courier's office)
		var names := {"vendor": "Ore buyer", "courier": "Logistics - courier's office", "pilot": "Local pilot"}
		for sp in CosmosSandbox.spots():
			out.append([str(sp[0]), str(names.get(sp[0], sp[0])), (lay["port"] as Vector3) + (sp[1] as Vector3)])
	return out


## A city's logistics house (town-local): its middle; where the couriers set their
## parcels down (on its pallet, inside its loading arch); the step outside that arch.
const LOGISTICS := Vector3(75, 0, 19)
const PALLET := Vector3(80.1, 0, 25.1)     # (the pallet's middle: the parcels stacked on it - CosmosLandingField)
const DROP := Vector3(82.0, 0, 25.0)       # (where a courier stands to set one down on it)


## Where a courier sets a parcel down in town `kind` (town-local): a city's logistics
## house's pallet, a village's storehouse door.
static func drop_of(kind: String) -> Vector3:
	var lay := layout(kind)
	return DROP if lay.has("logistics") else (lay["store"] as Vector3) + Vector3(0, 0, 9)


## A town's plan (for its map - on a worker): its buildings' solids (AABBs,
## town-local), as _make lays them out for its seed.
static func plan_of(kind: String, seed: int, empire: String) -> Array:
	return _make(kind, seed, empire)["plan"]


## The pieces, as they're laid out: vertex arrays and solids.
class Builder:
	var rng := RandomNumberGenerator.new()
	var taper := 1.3
	var emp := ""                # (whose town: its own columns, roofs, ornaments)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var solids: Array = []
	var spots: Array = []
	var taken: Array = []        # Rect2s (ground taken)
	var doors: Array = []        # [threshold (town-local), out] - each building's way in
	var morph := false           # (a town's blocks: levels of detail that morph - LodMorph)

	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		LodKit.later(m, [arr], 0, morph)   # (its levels of detail - LodKit; a town's blocks morphing - LodMorph)
		return m

	func grid() -> Dictionary:
		return CosmosSolids.grid_of(solids)


	## (the dungeons' - still code, like the caves)
	## An Aegean column on `at` (a lathe): a dark stone base, the red shaft
	## (wider at the top when taper > 1), the round cushion capital and its
	## square block - dark, the Minoan way.
	func column(at: Vector3, h: float, r := 0.32) -> void:
		match emp:
			"athens", "sparta":
				# Doric: no base, a white shaft narrowing upward with a little swell, the echinus, a square abacus.
				var top := r * 0.8
				lathe(at, [Vector2(r, 0.0), Vector2(r * 0.99, h * 0.3), Vector2(r * 0.93, h * 0.6), Vector2(top, h - 0.5)], 14, PALE, false)
				lathe(at, [Vector2(top, h - 0.5), Vector2(top * 1.05, h - 0.44), Vector2(top * 1.5, h - 0.28), Vector2(top * 1.55, h - 0.24)], 14,
					TRIM if emp == "sparta" else PALE)
				box(at + Vector3(-top * 1.7, h - 0.24, -top * 1.7), at + Vector3(top * 1.7, h, top * 1.7), PALE, false)
				solids.append(AABB(at - Vector3(r, 0, r), Vector3(r * 2.0, h, r * 2.0)))
				return
			"ionia":
				# Ionic: a moulded base, a slim lapis shaft, gold volutes either side under the abacus.
				var rs := r * 0.78
				lathe(at, [Vector2(rs * 1.5, 0.0), Vector2(rs * 1.5, 0.1), Vector2(rs * 1.25, 0.16), Vector2(rs * 1.4, 0.24), Vector2(rs * 1.1, 0.32)], 14, PALE)
				lathe(at, [Vector2(rs, 0.32), Vector2(rs * 0.88, h - 0.5)], 14, RED, false)
				box(at + Vector3(-rs * 1.5, h - 0.5, -rs * 1.2), at + Vector3(rs * 1.5, h - 0.2, rs * 1.2), BLACK, false)
				for sx in [-1.0, 1.0]:
					for sz in [-1.0, 1.0]:
						disc(at + Vector3(sx * rs * 1.55, h - 0.4, sz * rs * 1.05), Vector3(0, 0, sz), rs * 0.62, 0.12, BLACK, 10)
				box(at + Vector3(-rs * 1.7, h - 0.2, -rs * 1.4), at + Vector3(rs * 1.7, h, rs * 1.4), PALE, false)
				solids.append(AABB(at - Vector3(r, 0, r), Vector3(r * 2.0, h, r * 2.0)))
				return
			"cyclades":
				# A plain square pillar of marble, a blue band low on it.
				box(at + Vector3(-r, 0, -r), at + Vector3(r, h, r), PALE)
				box(at + Vector3(-r * 1.06, 0.5, -r * 1.06), at + Vector3(r * 1.06, 0.72, r * 1.06), RED, false)
				box(at + Vector3(-r * 1.3, h - 0.22, -r * 1.3), at + Vector3(r * 1.3, h, r * 1.3), PALE, false)
				return
		var r1 := r * taper
		var shaft := h - 0.75
		lathe(at, [Vector2(r * 1.45, 0.0), Vector2(r * 1.45, 0.14), Vector2(r * 1.15, 0.2)], 12, BLACK)
		lathe(at, [Vector2(r, 0.2), Vector2(lerpf(r, r1, 0.5), 0.2 + shaft * 0.5), Vector2(r1, 0.2 + shaft)], 12, RED, false)
		var cy := 0.2 + shaft
		var cap: Array = [Vector2(r1, cy), Vector2(r1 * 1.25, cy + 0.04)]
		for k in 5:   # (the cushion: a round roll)
			var a := PI * (0.25 + 0.5 * k / 4.0)
			cap.append(Vector2(r1 * 1.05 + r1 * 0.35 * sin(a), cy + 0.12 - 0.12 * cos(a) + 0.04))
		cap.append(Vector2(r1 * 1.1, cy + 0.3))
		lathe(at, cap, 12, BLACK)
		box(at + Vector3(-r1 * 1.55, cy + 0.3, -r1 * 1.55), at + Vector3(r1 * 1.55, h, r1 * 1.55), BLACK, false)
		solids.append(AABB(at - Vector3(r1, 0, r1), Vector3(r1 * 2.0, h, r1 * 2.0)))

	## A tiled gable roof over mn..mx from `y`: two slopes (their eaves a
	## little out), the pediments at its ends - the ridge along its longer side.


	## Horns of consecration at `at` (facing along x or z): a base, two horns
	## curving up and out from it (tubes).
	func horns(at: Vector3, along_x: bool) -> void:
		var w := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
		var t := Vector3(0, 0, 0.2) if along_x else Vector3(0.2, 0, 0)
		box(at - w * 0.85 - t, at + w * 0.85 + t + Vector3(0, 0.28, 0), HORNS, false)
		for s in [-1.0, 1.0]:
			var pts: Array = []
			var radii: Array = []
			for k in 6:
				var q := k / 5.0
				pts.append(at + w * s * (0.45 + 0.22 * q * q) + Vector3(0, 0.24 + 0.85 * q, 0))
				radii.append(lerpf(0.17, 0.05, q))
			tube(pts, radii, 8, HORNS)

	## A building of `storeys` from y0 put together from the building kit's
	## pieces (BuildKit - the same pieces you build with) in the town's style -
	## walk in: its footprint whole 4 m cells within mn..mx (held to its door's
	## side), a floor, walls round each storey with a doorway on side `door` (0
	## -x, 1 +x, 2 -z, 3 +z; -1 none) at `door_at` along it and windows, `rooms`:
	## partitions across its length with doorways, upper floors with stairs up to
	## them in a corner cell, a flat roof; a low parapet, the empire's crown on it
	## (horns, shields, a gold band...), its furniture (`kind`). Its roof's height.


	## A pithos: a storage jar on the lathe, its rope bands (the trim).
	func _jar(at: Vector3) -> void:
		var h := rng.randf_range(1.1, 1.6)
		var R := h * 0.34
		var pr: Array = [Vector2(R * 0.45, 0.0), Vector2(R * 0.8, h * 0.18), Vector2(R, h * 0.42), Vector2(R * 0.96, h * 0.58),
			Vector2(R * 0.75, h * 0.8), Vector2(R * 0.5, h * 0.9), Vector2(R * 0.52, h * 0.95), Vector2(R * 0.62, h)]
		lathe(at, pr, 10, [JAR, JAR, TRIM, JAR, JAR, JAR, TRIM], false)
		solids.append(AABB(at - Vector3(R, 0, R), Vector3(R * 2.0, h, R * 2.0)))

	## What stands on an altar: the Minoans' horns; Athens' and Ionia's gold
	## tripod bowl; Sparta's shield on a post; Mycenae's gold mask; the
	## Cyclades' marble figure.

	## A quad a, b, c, d (in order round it) facing `n`.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
		var base := verts.size()
		verts.append_array([a, b, c, d])
		for k in 4:
			norms.append(n)
			cols.append(col)
		if (b - a).cross(c - a).dot(n) > 0.0:   # (Godot's front faces wind clockwise)
			idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
		else:
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

	## A quad with a normal at each corner (smooth shading: lathes, tubes).
	func quad_n(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, col: Color) -> void:
		var base := verts.size()
		verts.append_array([a, b, c, d])
		norms.append_array([na, nb, nc, nd])
		for k in 4:
			cols.append(col)
		if (b - a).cross(c - a).dot(na + nb + nc + nd) > 0.0:
			idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
		else:
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

	## A shape turned on a lathe round the vertical through `at`: `profile` is
	## [Vector2(radius, height)...] from the bottom up, `segs` round; each
	## stretch's slot (one for all, or one per stretch). Smooth normals.
	func lathe(at: Vector3, profile: Array, segs: int, slots, cap := true) -> void:
		var nrm2: Array = []   # (each profile point's 2D normal: averaged from its stretches)
		for i in profile.size():
			var a: Vector2 = profile[maxi(i - 1, 0)]
			var b: Vector2 = profile[mini(i + 1, profile.size() - 1)]
			var t := (b - a).normalized()
			nrm2.append(Vector2(t.y, -t.x))
		for i in profile.size() - 1:
			var p0: Vector2 = profile[i]
			var p1: Vector2 = profile[i + 1]
			if p0.distance_to(p1) < 0.0001:
				continue
			var sl: int = slots if slots is int else slots[mini(i, slots.size() - 1)]
			var col := Color(sl / 255.0, rng.randf(), 0.0)
			var n0: Vector2 = nrm2[i]
			var n1: Vector2 = nrm2[i + 1]
			if absf(p1.x - p0.x) > 2.0 * absf(p1.y - p0.y):   # (a flat ledge: its own normal, crisp)
				var t := (p1 - p0).normalized()
				n0 = Vector2(t.y, -t.x)
				n1 = n0
			for k in segs:
				var a0 := TAU * k / segs
				var a1 := TAU * (k + 1) / segs
				var d0 := Vector3(cos(a0), 0, sin(a0))
				var d1 := Vector3(cos(a1), 0, sin(a1))
				quad_n(at + d0 * p0.x + Vector3(0, p0.y, 0), at + d1 * p0.x + Vector3(0, p0.y, 0),
					at + d1 * p1.x + Vector3(0, p1.y, 0), at + d0 * p1.x + Vector3(0, p1.y, 0),
					(d0 * n0.x + Vector3(0, n0.y, 0)).normalized(), (d1 * n0.x + Vector3(0, n0.y, 0)).normalized(),
					(d1 * n1.x + Vector3(0, n1.y, 0)).normalized(), (d0 * n1.x + Vector3(0, n1.y, 0)).normalized(), col)
		var last: Vector2 = profile[profile.size() - 1]
		if cap and last.x > 0.001:   # (its top, flat)
			var sl: int = slots if slots is int else slots[slots.size() - 1]
			var col := Color(sl / 255.0, rng.randf(), 0.0)
			var c := at + Vector3(0, last.y, 0)
			for k in segs:
				var a0 := TAU * k / segs
				var a1 := TAU * (k + 1) / segs
				var e0 := c + Vector3(cos(a0), 0, sin(a0)) * last.x
				var e1 := c + Vector3(cos(a1), 0, sin(a1)) * last.x
				quad(c, e0, e1, c, Vector3.UP, col)

	## A tube along `pts` (radius `radii[i]` at each), `segs` round (horns).
	func tube(pts: Array, radii: Array, segs: int, slot: int) -> void:
		var col := Color(slot / 255.0, rng.randf(), 0.0)
		var rings: Array = []
		for i in pts.size():
			var t: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
			var u := t.cross(Vector3.FORWARD if absf(t.z) < 0.9 else Vector3.RIGHT).normalized()
			var v := t.cross(u)
			var ring: Array = []
			for k in segs:
				var a := TAU * k / segs
				ring.append(u * cos(a) + v * sin(a))
			rings.append(ring)
		for i in pts.size() - 1:
			for k in segs:
				var k1 := (k + 1) % segs
				var n00: Vector3 = rings[i][k]
				var n01: Vector3 = rings[i][k1]
				var n11: Vector3 = rings[i + 1][k1]
				var n10: Vector3 = rings[i + 1][k]
				quad_n(pts[i] + n00 * radii[i], pts[i] + n01 * radii[i], pts[i + 1] + n11 * radii[i + 1], pts[i + 1] + n10 * radii[i + 1],
					n00, n01, n11, n10, col)

	## A round end standing out of a wall at `at` along `n` (a beam's end, a rosette).
	func disc(at: Vector3, n: Vector3, r: float, depth: float, slot: int, segs := 8) -> void:
		var col := Color(slot / 255.0, rng.randf(), 0.0)
		var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := n.cross(u)
		var f := at + n * depth
		for k in segs:
			var a0 := TAU * k / segs
			var a1 := TAU * (k + 1) / segs
			var e0 := u * cos(a0) + v * sin(a0)
			var e1 := u * cos(a1) + v * sin(a1)
			quad_n(at + e0 * r, at + e1 * r, f + e1 * r, f + e0 * r, e0, e1, e1, e0, col)
			quad(f, f + e0 * r, f + e1 * r, f, n, col)

	## A box a..b in palette slot `slot`; `skip`: faces never seen, left out
	## (1 top, 2 foot, 4 -z, 8 +z, 16 +x, 32 -x).
	func box(a: Vector3, b: Vector3, slot: int, solid := true, skip := 0) -> void:
		var mn := a.min(b)   # (its corners in any order)
		var mx := a.max(b)
		var col := Color(slot / 255.0, rng.randf(), fposmod(mn.y, 8.0) / 8.0)   # (b: its base's height, for the frescoes' bands)
		var p := [Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mn.x, mn.y, mx.z),
			Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z)]
		if not skip & 1:
			quad(p[4], p[5], p[6], p[7], Vector3.UP, col)
		if mn.y > -0.5 and not skip & 2:
			quad(p[0], p[3], p[2], p[1], Vector3.DOWN, col)
		if not skip & 4:
			quad(p[0], p[1], p[5], p[4], Vector3.FORWARD, col)
		if not skip & 8:
			quad(p[2], p[3], p[7], p[6], Vector3.BACK, col)
		if not skip & 16:
			quad(p[1], p[2], p[6], p[5], Vector3.RIGHT, col)
		if not skip & 32:
			quad(p[3], p[0], p[4], p[7], Vector3.LEFT, col)
		if solid:
			solids.append(AABB(mn, mx - mn))
