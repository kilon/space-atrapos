extends TestCase
## The cities' farmland (town_farms.gd, farm_site.gd; farmland_look.gd, farm_hover_look.gd): every city has its fields
## round it - outside its streets, on dry ground, off its roads, each on the world's ground - its farmhouses and the
## farm market (walked into through their doors, the keeper reached at his counter), its farmers and their hover
## vehicles (the hover barges' family), working their fields' rows and parked by their houses; the market's prices.

const TF := preload("res://scripts/world/life/town_farms.gd")
const FS := preload("res://scripts/world/life/farm_site.gd")
const FL := preload("res://scripts/world/looks/farmland_look.gd")
const FHL := preload("res://scripts/world/looks/farm_hover_look.gd")
const BARGE := preload("res://scripts/world/looks/hover_barge_look.gd")
const FV := preload("res://scripts/world/life/farm_vehicle.gd")
const EMPIRES := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"]

static var _home := {}


func setup() -> void:
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)


## Amnissos (the home world) as CosmosPlanet makes it - towns levelled, its water, its roads: {sh, rec, towns, roads}.
func _amnissos() -> Dictionary:
	if _home.is_empty():
		for rec in Cosmos.planet_records(Galaxy.HOME):
			if str(rec.get("name", "")) == "Amnissos":
				var sh := PlanetShape.of(rec, false)
				var towns := CosmosTown.sites(sh, rec, Galaxy.owner_of(str(rec.get("system", Galaxy.HOME))))
				sh.set_flats(CosmosTown.flats_of(towns, sh.radius))
				sh.water = PlanetWater.make(sh)
				var roads := CosmosRoads.network(sh, towns)
				var pts: Array = []
				for rd in roads:
					pts.append(rd["pts"])
				_home = {"sh": sh, "rec": rec, "towns": towns, "roads": pts}
	return _home


## More inhabited worlds (their towns levelled; no roads made): [[shape, towns]...].
func _worlds(n: int) -> Array:
	var out: Array = []
	for sid in Galaxy.systems.keys().slice(0, 10):
		for rec in Cosmos.planet_records(sid):
			var sh := PlanetShape.of(rec, false)
			if sh.kind != "rocky":
				continue
			var s := CosmosTown.sites(sh, rec, Galaxy.owner_of(sid), Vector3(1, 0, 0))
			if s.is_empty():
				continue
			sh.set_flats(CosmosTown.flats_of(s, sh.radius))
			out.append([sh, s])
			if out.size() >= n:
				return out
	return out


func test_every_city_has_its_farmland() -> void:
	var cities := 0
	var w := _amnissos()
	var all: Array = [[w["sh"], w["towns"], w["roads"]]]
	for x in _worlds(5):
		all.append([x[0], x[1], []])
	for e in all:
		var sh: PlanetShape = e[0]
		for site: Dictionary in e[1]:
			if str(site["kind"]) != "city":
				continue
			cities += 1
			var P := TF.plan(sh, site, e[1], e[2], sh.sea == 2)
			var tag := "%s (%s)" % [str(site["name"]), str(site.get("empire", ""))]
			var F: Array = P["fields"]
			check(F.size() >= 8, "%s: fields round it (%d)" % [tag, F.size()])
			var area := 0.0
			for fd: Dictionary in F:
				area += (float(fd["a1"]) - float(fd["a0"])) * 0.5 * (pow(float(fd["r1"]), 2) - pow(float(fd["r0"]), 2))
				check(float(fd["r0"]) > float(site["r"]) + 60.0, "%s: its fields outside its streets and levelled ground" % tag)
				check(str(fd["crop"]) in TF.WARM.keys() + TF.COLD.keys(), "%s: a crop it knows" % tag)
				if sh.sea == 2:
					check(not str(fd["crop"]) in ["olives", "vines"], "%s: no olives or vines on a cold world" % tag)
			check(area > 80000.0, "%s: farmland - %.1f ha" % [tag, area / 10000.0])
			var kinds: Array = (P["steads"] as Array).map(func(s): return str(s["kind"]))
			check(kinds.has("market"), "%s: a farm market" % tag)
			check(kinds.count("house") >= 2, "%s: farmhouses (%d)" % [tag, kinds.count("house")])
			check((P["vehicles"] as Array).size() >= 2, "%s: hover vehicles (%d)" % [tag, (P["vehicles"] as Array).size()])
			var who: Array = (P["folk"] as Array).map(func(f): return str(f["who"]))
			check(who.has("keeper"), "%s: the market's keeper" % tag)
			check(who.count("farmer") == (P["vehicles"] as Array).size(), "%s: a farmer for each vehicle" % tag)
			for g in P["goods"]:
				check(Items.ITEMS.has(g) and str(Items.ITEMS[g].get("kind", "")) == "cargo", "%s: the market's %s a good of the game's" % [tag, g])
			# (fields apart from each other and from the buildings: no two on one sector)
			var keys := {}
			for fd: Dictionary in F:
				keys[str([fd["ring"], fd["k"]])] = true
			for s: Dictionary in P["steads"]:
				check(not keys.has(str([s["ring"], s["k"]])), "%s: its %s on a plot of its own" % [tag, s["kind"]])
	check(cities >= 3, "cities looked at (%d)" % cities)


## Fields keep off the roads, the water and the other towns; each on the world's ground (its mesh's ground a few
## centimetres over it, all over).
func test_fields_on_dry_ground_off_the_roads() -> void:
	var w := _amnissos()
	var sh: PlanetShape = w["sh"]
	var R := sh.radius
	for site: Dictionary in w["towns"]:
		if str(site["kind"]) != "city":
			continue
		var xf := CosmosTown.frame(site, R)
		var inv := xf.affine_inverse()
		var out := FS.make(sh, site, w["towns"], w["roads"], false, FL.SOIL_C, str(site["empire"]))
		var P: Dictionary = out["plan"]
		for i in (P["fields"] as Array).size():
			var fd: Dictionary = P["fields"][i]
			var am := (float(fd["a0"]) + float(fd["a1"])) * 0.5
			var rm := (float(fd["r0"]) + float(fd["r1"])) * 0.5
			for pts: PackedVector3Array in w["roads"]:
				for d in pts:
					var l := inv * (d * R)
					var p := Vector2(l.x, l.z)
					if p.length() < float(fd["r0"]) - 9.0 or p.length() > float(fd["r1"]) + 9.0:
						continue
					var da := absf(wrapf(atan2(p.y, p.x) - am, -PI, PI))
					check((da - (float(fd["a1"]) - float(fd["a0"])) * 0.5) * p.length() > TF.ROAD_CLEAR - 0.5, "%s: field %d off the road" % [site["name"], i])
			var mid := (xf * Vector3(cos(am) * rm, 0, sin(am) * rm)).normalized()
			check(sh.height(mid) > sh.water_level(mid), "%s: field %d on dry land" % [site["name"], i])
			# Its ground: every point of it just over the world's.
			var arr: Array = out["fields"][i]["far"]
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			var worst := 0.0
			var n := 0
			for k in range(0, vs.size(), 7):
				var kind := int(cs[k].a * 8.0)
				if kind == FL.GRAIN:
					continue
				var g := xf * vs[k]
				var over := g.length() - (R + sh.height(g.normalized()))
				worst = maxf(worst, absf(over - FL.LIFT))
				n += 1
			check(n > 20 and worst < 0.05, "%s: field %d's ground on the world's (%d points, %.3f m off at most)" % [site["name"], i, n, worst])
		# Its buildings on their terraces: none of it under the ground, the terrace's top over it all.
		for b: Dictionary in out["buildings"]:
			var bx: Transform3D = b["xf"]
			var top := (xf * bx.origin).length() - R
			check(top >= sh.height((xf * bx.origin).normalized()) - 0.01, "%s: its %s's terrace over its ground" % [site["name"], b["kind"]])
		break


## The vehicles: each kind in each empire's look a hover vessel of the barges' family - its pads lit under it, thruster
## pods, a helm (its farmer's place), its hull over the ground.
func test_vehicles_are_hover_vessels() -> void:
	for emp in EMPIRES:
		for kind in FHL.KINDS:
			var d: Dictionary = FHL.build(3, {"kind": kind, "empire": emp})
			var tag := "%s %s" % [emp, kind]
			var vs: PackedVector3Array = d["hull"][Mesh.ARRAY_VERTEX]
			check(vs.size() > 500, "%s: a hull (%d vertices)" % [tag, vs.size()])
			var cs: PackedColorArray = d["hull"][Mesh.ARRAY_COLOR]
			var zones := {}
			var lowest := INF
			for k in vs.size():
				zones[roundi(cs[k].r * 16.0)] = true
				lowest = minf(lowest, vs[k].y)
			for z in [EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.LAMP, EmpireKit.ROUNDEL, EmpireKit.SCREEN]:
				check(zones.has(z), "%s: the barges' zones - %d" % [tag, z])
			check(lowest >= 0.0, "%s: nothing of it in the ground (%.2f)" % [tag, lowest])
			check(not (d["glow"][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty(), "%s: its pads' and pods' light" % tag)
			var dk: Dictionary = d["deck"]
			check(not (dk["helm"] as Dictionary).is_empty(), "%s: a helm for its farmer" % tag)
			check(float(dk["hover"]) >= 0.5 and float(dk["hover"]) <= BARGE.HOVER * 1.5, "%s: riding its hover (%.2f m)" % [tag, float(dk["hover"])])
	check(FHL.GLOW == BARGE.GLOW, "the barges' light")


## Their rounds: out of the farmyard to the field's gateway, up and down its rows inside it, home again - parked at the
## end, the next cycle's passes further across.
func test_vehicles_work_their_fields() -> void:
	var w := _amnissos()
	var site: Dictionary = (w["towns"] as Array).filter(func(s): return str(s["kind"]) == "city")[0]
	var P := TF.plan(w["sh"], site, w["towns"], w["roads"], false)
	for vd: Dictionary in P["vehicles"]:
		var fd: Dictionary = P["fields"][int(vd["field"])]
		var tag := "%s's %s" % [site["name"], vd["kind"]]
		var r0 := FV.round_of(vd, fd, 0)
		var r1 := FV.round_of(vd, fd, 1)
		check(float(r0["period"]) > FV.PARK and float(r0["drive"]) > 30.0, "%s: a round (%.0f s)" % [tag, float(r0["period"])])
		check(str(FV.at(r0, float(r0["drive"]) + 1.0)["phase"]) == "park", "%s: parked at the end" % tag)
		check((FV.at(r0, 0.0)["p"] as Vector2).distance_to(vd["park"]) < 0.01, "%s: from its place by the house" % tag)
		var worked := 0
		var t := 0.0
		while t < float(r0["drive"]):
			var st: Dictionary = FV.at(r0, t)
			if str(st["phase"]) == "work":
				worked += 1
				var p: Vector2 = st["p"]
				var a := atan2(p.y, p.x)
				check(p.length() > float(fd["r0"]) + 1.0 and p.length() < float(fd["r1"]) - 1.0, "%s: working inside its field" % tag)
				check(absf(wrapf(a - (float(fd["a0"]) + float(fd["a1"])) * 0.5, -PI, PI)) < (float(fd["a1"]) - float(fd["a0"])) * 0.5, "%s: between its walls" % tag)
			t += 3.0
		check(worked > 10, "%s: up and down the rows (%d)" % [tag, worked])
		check(r0["pts"] != r1["pts"] or FV.lanes_of(fd, float(vd["width"])).size() <= FV.PASSES, "%s: the next rows the next time" % tag)


## The farm market and the farmhouses: walked into through their doors - the keeper reached at his counter, the
## farmhouse's hall; the market's prices under the stations', what it pays under what it asks; its stock.
func test_market_and_houses_walked_into() -> void:
	for emp in ["minoa", "athens", "cyclades"]:
		for kind in ["market", "farmhouse"]:
			var d: Dictionary = FL.market(emp, 7, 1.2) if kind == "market" else FL.farmhouse(emp, 7, 1.2)
			var b: Node3D = FB_new()
			b._solids = d["solids"]
			b._grid = CosmosSolids.grid_of(d["solids"])
			b.ground = -INF
			check(not (d["doors"] as Array).is_empty(), "%s %s: a door" % [emp, kind])
			var posts: Dictionary = d["posts"]
			var start: Vector3 = posts["door"]
			var seen := _walk(b, start)
			var goal: Vector3 = posts["keeper"] if kind == "market" else posts["inside"]
			check(_near(seen, goal), "%s %s: from its door to %s" % [emp, kind, "the keeper behind the counter" if kind == "market" else "its hall"])
			check(b.push(Vector3(goal.x, b.floor_top(goal + Vector3(0, 0.3, 0)), goal.z), 0.3).length() < 0.05, "%s %s: room to stand there" % [emp, kind])
			check(b.indoors(goal + Vector3(0, 0.2, 0)), "%s %s: under its roof" % [emp, kind])
			b.free()
	for id in ["grain", "olive_oil", "wine", "honey", "cheese", "lentils"]:
		var v := float(Items.info(id).get("value", 10))
		check(TF.price(id, true) < v * 1.08, "%s: cheaper at the farm gate than a station asks" % id)
		check(TF.price(id, false) < TF.price(id, true), "%s: it pays less than it asks" % id)
	var old: Variant = CosmosGame.extra.get("farm_market")
	var t0 := Galaxy.time
	check_eq(TF.stock("test:1", "grain"), TF.STOCK, "a full store")
	TF._take("test:1", "grain", 10)
	check_eq(TF.stock("test:1", "grain"), TF.STOCK - 10, "ten bought")
	Galaxy.time = t0 + TF.REFILL * 5.0
	check_eq(TF.stock("test:1", "grain"), TF.STOCK - 5, "made up over time")
	Galaxy.time = t0
	if old == null:
		CosmosGame.extra.erase("farm_market")
	else:
		CosmosGame.extra["farm_market"] = old


func FB_new() -> Node3D:
	return (load("res://scripts/world/life/farm_building.gd") as GDScript).new()


const STEP := 0.5


## The floor walked from `start` (a grid of STEP m, its cells' floor heights - steps up within 0.45 m).
func _walk(b: Node3D, start: Vector3) -> Dictionary:
	var seen := {}
	var c0 := Vector2i(roundi(start.x / STEP), roundi(start.z / STEP))
	seen[c0] = b.floor_top(Vector3(start.x, 0.5, start.z))
	var todo: Array = [c0]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		var h: float = seen[c]
		for dd: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q := c + dd
			if seen.has(q) or absi(q.x) > 40 or absi(q.y) > 30:
				continue
			var p := Vector3(q.x * STEP, h, q.y * STEP)
			var f: float = b.floor_top(p)
			if f == -INF or f > h + 0.45 or f < h - 1.0:
				continue
			if b.push(Vector3(p.x, f, p.z), 0.3).length() > 0.05:
				continue
			seen[q] = f
			todo.append(q)
	return seen


func _near(seen: Dictionary, p: Vector3) -> bool:
	var c := Vector2i(roundi(p.x / STEP), roundi(p.z / STEP))
	for i in range(-1, 2):
		for j in range(-1, 2):
			if seen.has(c + Vector2i(i, j)):
				return true
	return false
