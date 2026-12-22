extends TestCase
## The cities' farmland (town_farms.gd, farm_site.gd; farmland_look.gd, farm_hover_look.gd): every city has its fields
## round it - outside its streets, on dry ground, off its roads, each on the world's ground - its farmhouses and the
## farm market (walked into through their doors, the keeper reached at his counter), its farmers and their hover
## vehicles (the hover barges' family), working their fields' rows and parked by their houses; the market's prices; the
## farmland on the city's map (planet_map_page.gd: bake_farms).

const TF := preload("res://scripts/world/life/town_farms.gd")
const FS := preload("res://scripts/world/life/farm_site.gd")
const FL := preload("res://scripts/world/looks/farmland_look.gd")
const FHL := preload("res://scripts/world/looks/farm_hover_look.gd")
const BARGE := preload("res://scripts/world/looks/hover_barge_look.gd")
const FV := preload("res://scripts/world/life/farm_vehicle.gd")
const FF := preload("res://scripts/world/life/farm_freight.gd")
const FWL := preload("res://scripts/world/looks/farm_warehouse_look.gd")
const SPL := preload("res://scripts/world/looks/spaceport_look.gd")
const WHL := preload("res://scripts/world/looks/warehouse_look.gd")
const BOXL := preload("res://scripts/world/looks/container_look.gd")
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
				var kind := int(cs[k].a * FL.KINDS)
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
	# Its city's port known: of the port's prices (the economy's) - under what the port asks, over what it pays (nothing
	# to be made carrying it from the gate to the port), and it pays you well under it.
	var CPS := load("res://scripts/sim/city_ports.gd")
	var port := ""
	for pid in CPS.ports():
		port = str(pid)
		break
	if port == "" and not Galaxy.stations.is_empty():
		port = str(Galaxy.stations.keys()[0])   # (no city ports catalogued here: any market's prices, by the same rule)
	if check(port != "" and Galaxy.has_market(port), "a market to price by"):
		for id in ["grain", "wine", "cheese"]:
			var gate := TF.price(id, true, port)
			check(gate <= Galaxy.buy_price(port, id) and gate >= Galaxy.sell_price(port, id) - 1, "%s: the gate's %d between the port's %d and %d" % [id, gate, Galaxy.sell_price(port, id), Galaxy.buy_price(port, id)])
			check(TF.price(id, false, port) < Galaxy.sell_price(port, id), "%s: it pays you less than the port" % id)
		check_eq(TF.price("grain", true, "no market"), TF.price("grain", true), "no port: of its value")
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


func test_farmland_on_the_city_map() -> void:
	var H := _amnissos()
	var city: Dictionary = {}
	for t: Dictionary in H["towns"]:
		if str(t["kind"]) == "city":
			city = t
			break
	check(not city.is_empty(), "a city on the home world")
	var P: Dictionary = TF.plan(H["sh"], city, H["towns"], H["roads"], false)
	var hands := (P["folk"] as Array).filter(func(x): return x["who"] == "hand").size()
	var vf := {}
	for v: Dictionary in P["vehicles"]:
		vf[int(v["field"])] = true
	check((P["vehicles"] as Array).size() >= 10 and hands >= 15, "busy farms: %d vehicles, %d hands, %d steads" % [(P["vehicles"] as Array).size(), hands, (P["steads"] as Array).size()])
	check_eq(vf.size(), (P["vehicles"] as Array).size(), "each vehicle its own field")
	var img: Image = PlanetMapPage.bake_farms(H["sh"], city, H["towns"], H["roads"], false)
	var f := float(img.get_meta("reach"))
	check(f > float(city["r"]) + TF.RING0 + TF.RINGS * TF.RING_D, "the picture takes in every ring (%.0f m)" % f)
	var steads: Array = img.get_meta("steads")
	check_eq(steads.size(), (P["steads"] as Array).size(), "its farmhouses and market marked")
	check(steads.any(func(st): return st[0] == "market"), "the farm market among them")
	var hit := 0
	for fd: Dictionary in P["fields"]:   # (each field's middle drawn)
		var a := (float(fd["a0"]) + float(fd["a1"])) * 0.5
		var q := Vector2(cos(a), sin(a)) * (float(fd["r0"]) + float(fd["r1"])) * 0.5
		var px := Vector2i(((q + Vector2(f, f)) * PlanetMapPage.FARM_PPM).floor())
		if img.get_pixelv(px).a > 0.5:
			hit += 1
	check(hit == (P["fields"] as Array).size() and hit > 5, "every field drawn (%d of %d)" % [hit, (P["fields"] as Array).size()])
	var vr := PlanetMapPage.view_rect(city)
	check(vr.has_point(Vector2(-f + 1.0, f - 1.0)) and vr.encloses(PlanetMapPage.plan_rect("city")), "the city's map takes in its farmland")



# --- The freight: the farm warehouses, the city's warehouse, the loaders' runs ------------------------------------------

## A stead's footprint (its terrace, its yard) as town-local points, every 2 m.
func _foot_pts(st: Dictionary) -> Array:
	var fr := FWL.foot(str(st["kind"]))
	var out: Array = []
	var x := fr.position.x
	while x <= fr.end.x:
		var z := fr.position.y
		while z <= fr.end.y:
			out.append(FF.local_pt(float(st["a"]), Vector2(float(st["x"]), float(st["z"])), Vector2(x, z)))
			z += 2.0
		x += 2.0
	return out


## Is town-local `p` inside field `fd` (`m` m in from its edges)?
func _in_field(fd: Dictionary, p: Vector2, m := 0.0) -> bool:
	var r := p.length()
	var da := wrapf(atan2(p.y, p.x) - float(fd["a0"]), 0.0, TAU)
	return r > float(fd["r0"]) + m and r < float(fd["r1"]) - m and da * r > m and da < float(fd["a1"]) - float(fd["a0"]) and (float(fd["a1"]) - float(fd["a0"]) - da) * r > m


## Every city's freight where there's room for it (the home world's city always): two farm warehouses and the city's
## warehouse - off the fields, off the roads, on dry ground, the city's warehouse past its reach and short of its rings;
## the runs (a farm warehouse's to the city's, the city's to the spaceport) and their loaders.
func test_farm_warehouses_placed() -> void:
	var w := _amnissos()
	var all: Array = [[w["sh"], w["towns"], w["roads"]]]
	for x in _worlds(5):
		all.append([x[0], x[1], []])
	var cities := 0
	var with := 0
	for e in all:
		var sh: PlanetShape = e[0]
		for site: Dictionary in e[1]:
			if str(site["kind"]) != "city":
				continue
			cities += 1
			var P := TF.plan(sh, site, e[1], e[2], sh.sea == 2)
			var tag := "%s (%s)" % [str(site["name"]), str(site.get("empire", ""))]
			var kinds: Array = (P["steads"] as Array).map(func(st): return str(st["kind"]))
			if e == all[0]:
				check(kinds.has("depot"), "%s (the home world's): a city warehouse" % tag)
			if not kinds.has("depot"):
				continue
			with += 1
			check_eq(kinds.count("warehouse"), TF.WAREHOUSES, "%s: its farm warehouses" % tag)
			var xf := CosmosTown.frame(site, sh.radius)
			var inv := xf.affine_inverse()
			var road: Array = []
			for pts: PackedVector3Array in e[2]:
				for d in pts:
					var l := inv * (d * sh.radius)
					if Vector2(l.x, l.z).length() < 900.0:
						road.append(Vector2(l.x, l.z))
			for st: Dictionary in P["steads"]:
				if not str(st["kind"]) in ["warehouse", "depot"]:
					continue
				var on_field := 0
				var on_road := 0
				var wet := 0
				for p: Vector2 in _foot_pts(st):
					for fd: Dictionary in P["fields"]:
						if _in_field(fd, p, FL.WALL_IN):
							on_field += 1
					for q: Vector2 in road:
						if q.distance_to(p) < 6.0:
							on_road += 1
					if not FF._dry(sh, xf, p):
						wet += 1
				check_eq(on_field, 0, "%s: its %s off the fields" % [tag, st["kind"]])
				check_eq(on_road, 0, "%s: its %s off the roads" % [tag, st["kind"]])
				check_eq(wet, 0, "%s: its %s on dry ground" % [tag, st["kind"]])
				if str(st["kind"]) == "depot":
					check(float(st["r"]) > float(site["r"]) + 25.0 and float(st["r"]) < float(site["r"]) + TF.RING0 - 20.0, "%s: the city warehouse past its reach, short of its rings (%.0f m)" % [tag, float(st["r"])])
			var runs: Array = (P["routes"] as Array).map(func(r): return str(r["kind"]))
			check_eq(runs.count("farm"), TF.WAREHOUSES, "%s: a run from each farm warehouse" % tag)
			check_eq(runs.count("port"), 1, "%s: the run to the spaceport" % tag)
			check_eq((P["loaders"] as Array).size(), TF.WAREHOUSES * FF.FARM_EACH + FF.PORT_EACH, "%s: its loaders" % tag)
	check(cities >= 3 and with >= 2, "cities with their freight: %d of %d" % [with, cities])


## The runs: each loader from its bay (loaded there) to the other end's (set down there) and back empty - its container on
## its bed one way only; the farm runs' ways off the fields (the tracks between the rings, the lane) and clear of the
## farm buildings; the port run in through the spaceport warehouse's doorway, clear of the spaceport's walls, masts,
## pads and the houses by the field.
func test_loader_runs() -> void:
	var w := _amnissos()
	var site: Dictionary = (w["towns"] as Array).filter(func(s): return str(s["kind"]) == "city")[0]
	var P := TF.plan(w["sh"], site, w["towns"], w["roads"], false)
	var steads: Array = P["steads"]
	check(not (P["routes"] as Array).is_empty(), "the home city's runs")
	for rt: Dictionary in P["routes"]:
		var lp: Dictionary = rt["loop"]
		var line: Array = rt["line"]
		var tag := "the %s run (from %s)" % [rt["kind"], steads[int(rt["from"])]["kind"]]
		var per := float(lp["period"])
		check(per > 60.0 and per < 900.0, "%s: a round of %.0f s (%.0f m)" % [tag, per, float(lp["len"])])
		# (its stops: at the first bay, loading; at the other end, setting down)
		var st0: Dictionary = FF.at(lp, 1.0)
		check(str(st0["phase"]) == "load" and (st0["p"] as Vector2).distance_to(line[0]) < FF.LANE + 0.3, "%s: loading at its bay" % tag)
		var tu := float(lp["arrive"][int(lp["n_out"])]) + 1.0
		var st1: Dictionary = FF.at(lp, tu)
		check(str(st1["phase"]) == "unload" and (st1["p"] as Vector2).distance_to(line[line.size() - 1]) < FF.LANE + 0.3, "%s: setting down at its end" % tag)
		# (loaded one way only: on once, off once a round)
		var ons := 0
		var offs := 0
		var was := bool(FF.at(lp, 0.0)["loaded"])
		var t := 0.5
		var gap := 0.0
		var last: Vector2 = FF.at(lp, 0.0)["p"]
		while t <= per:
			var st: Dictionary = FF.at(lp, t)
			var ld := bool(st["loaded"])
			if ld and not was:
				ons += 1
			if was and not ld:
				offs += 1
			was = ld
			gap = maxf(gap, (st["p"] as Vector2).distance_to(last))
			last = st["p"]
			t += 0.5
		check(ons == 1 and offs == 1, "%s: its container on at the bay, off at the end (%d on, %d off)" % [tag, ons, offs])
		check(gap < FF.FAST * 0.5 + 0.2, "%s: no jumps along it (%.2f m in half a second at the most)" % [tag, gap])
		# (its ways: sampled every metre round the loop)
		var on_field := 0
		var in_bldg := 0
		var s := 0.0
		while s < float(lp["len"]):
			var p := FF.along(lp, s)
			s += 1.0
			for fd: Dictionary in P["fields"]:
				if _in_field(fd, p, FL.WALL_IN + 0.5):
					on_field += 1
			for b: Dictionary in steads:
				var c := Vector2(float(b["x"]), float(b["z"]))
				var a := float(b["a"])
				var bx := Vector2(-cos(a), -sin(a))
				var l := Vector2((p - c).dot(bx), (p - c).dot(Vector2(-bx.y, bx.x)))
				var fr: Rect2 = FWL.foot(str(b["kind"])) if str(b["kind"]) in ["warehouse", "depot"] else Rect2(-7.5, -5.5, 19.5, 11.0)
				if fr.grow(-0.3).has_point(l):
					in_bldg += 1
		check_eq(on_field, 0, "%s: never over a field" % tag)
		check_eq(in_bldg, 0, "%s: never through a farm building" % tag)
		if str(rt["kind"]) == "port":
			_port_run_clear(site, lp, line, tag)


func _port_run_clear(site: Dictionary, lp: Dictionary, line: Array, tag: String) -> void:
	var W: Array = SPL.WAREHOUSE
	var wxf := Transform3D(Basis(W[1], Vector3.UP, W[2]), W[0])
	var end: Vector2 = line[line.size() - 1]
	var el := wxf.affine_inverse() * Vector3(end.x, 0, end.y)
	check(absf(el.x) < WHL.LEN * 0.5 - 4.0 and absf(el.z) < WHL.DEEP * 0.5 - 2.0, "%s: setting down inside the spaceport's warehouse" % tag)
	var blocks: Array = []
	for seed in [3, 7, 11, 19]:
		var s := site.duplicate()
		s["seed"] = seed
		for pd: Dictionary in CosmosLandingField.pads_of(s):
			var c: Vector3 = pd["at"]
			var sz: Vector2 = pd["size"]
			blocks.append(Rect2(c.x - sz.x * 0.5, c.z - sz.y * 0.5, sz.x, sz.y))
	for a: AABB in (SPL.build(0, {"site": site})["solids"] as Array):
		if a.position.y < 3.0 and a.end.y > 0.3:
			blocks.append(Rect2(a.position.x, a.position.z, a.size.x, a.size.z))
	for r: Array in WHL.walls():
		var p0: Vector3 = wxf * Vector3(r[0], 0, r[1])
		var p1: Vector3 = wxf * Vector3(r[2], 0, r[3])
		blocks.append(Rect2(minf(p0.x, p1.x), minf(p0.z, p1.z), absf(p0.x - p1.x), absf(p0.z - p1.z)))
	for o: Array in CosmosSandbox.OFFICES:
		blocks.append(Rect2(o[1], (o[2] as Vector2) - (o[1] as Vector2)))
	for k in 4:   # (the field's corner lights)
		blocks.append(Rect2(123.0 + 32.0 * (1 if k % 2 else -1) - 0.4, 32.0 * (1 if k < 2 else -1) - 0.4, 0.8, 0.8))
	var half := 1.4   # (a loader's half beam)
	var hits := 0
	var s := 0.0
	while s < float(lp["len"]):
		var p := FF.along(lp, s)
		s += 0.5
		for b: Rect2 in blocks:
			if b.grow(half).has_point(p):
				hits += 1
				break
	check_eq(hits, 0, "%s: clear of the spaceport's walls, masts, pads and the houses by the field" % tag)
	var door := FF.port_door()
	var through := false
	s = 0.0
	while s < float(lp["len"]):
		var p := FF.along(lp, s)
		s += 0.5
		var l := wxf.affine_inverse() * Vector3(p.x, 0, p.y)
		if absf(l.z + WHL.DEEP * 0.5) < 0.6 and absf(l.x) < WHL.DOOR_W * 0.5 - half:
			through = true
	check(through and door.distance_to(end) < WHL.DEEP, "%s: in through the warehouse's doorway" % tag)


## The warehouses' look: walked into from the loading bay through the door; the containers in the yard the spaceport's,
## clear of the bays; the loader a flatbed whose bed takes a container.
func test_warehouse_and_loader_looks() -> void:
	for emp in ["minoa", "athens", "sparta"]:
		for kind in ["warehouse", "depot"]:
			var d: Dictionary = FWL.warehouse(emp, 5, 1.4, kind)
			var tag := "%s %s" % [emp, kind]
			var b: Node3D = FB_new()
			b._solids = d["solids"]
			b._grid = CosmosSolids.grid_of(d["solids"])
			b.ground = -INF
			check(not (d["doors"] as Array).is_empty(), "%s: a door" % tag)
			var seen := _walk(b, d["posts"]["door"])
			check(_near(seen, d["posts"]["inside"]), "%s: from its yard through its door into its hall" % tag)
			check((d["stack"] as Array).size() >= 4, "%s: containers in its yard (%d)" % [tag, (d["stack"] as Array).size()])
			var fr: Rect2 = d["foot"]
			for xf: Transform3D in d["stack"]:
				check(fr.has_point(Vector2(xf.origin.x, xf.origin.z)), "%s: its containers on its terrace" % tag)
			for k in d["bays"]:
				var bay: Vector2 = d["bays"][k]
				check(bay.y < fr.position.y - FF.LANE - 2.0, "%s: its %s bay off the yard's edge (room to swing round)" % [tag, k])
			b.free()
	var L: Dictionary = FHL.build(2, {"kind": "loader", "empire": "minoa"})
	var dk: Dictionary = L["deck"]
	check(dk.has("bed"), "the loader's bed")
	check(float(dk["beam"]) >= BOXL.SIZE.x and float(dk["len"]) > BOXL.SIZE.z + 3.0, "a container fits on its bed")
	check(float(dk["bed"]["y"]) >= float(dk["y"]), "its container on its deck")


## How they ride (hover_ride.gd): level going straight, leaning into a turn - the way it turns - never far; dust while one
## moves near you, none parked or far. Their cabs: the farmer's room inside, its lift fans inside its width.
func test_vehicles_ride() -> void:
	var HR: GDScript = load("res://scripts/world/life/hover_ride.gd")
	for sd: float in [-1.0, 1.0]:
		var v := Node3D.new()
		var b := Basis()
		var p := Vector2.ZERO
		for i in 60:   # (straight on at 5 m/s)
			p += Vector2(0, -5.0 / 60.0)
			b = HR.lean(v, p, Vector2(0, -1), i / 60.0, i == 0)
		check(absf(b.get_euler().z) < 0.005, "level going straight (%.3f)" % b.get_euler().z)
		var f := Vector2(0, -1)
		for i in 60:   # (then round to a side, a radian a second)
			f = f.rotated(sd / 60.0)
			p += f * 5.0 / 60.0
			b = HR.lean(v, p, f, 1.0 + i / 60.0, false)
		var r := b.get_euler().z
		check(r * sd < -0.03 and absf(r) <= HR.MAX_ROLL + 0.001, "leaning into its turn (%.3f, turning %s)" % [r, "right" if sd > 0.0 else "left"])
		HR.dust(v, true, 500.0)
		check(v.get_node_or_null("Dust") == null, "no dust made far off")
		HR.dust(v, true, 20.0)
		check((v.get_node("Dust") as GPUParticles3D).emitting, "dust near you")
		HR.dust(v, false, 20.0)
		check(not (v.get_node("Dust") as GPUParticles3D).emitting, "none standing")
		v.free()
	for kind in FHL.KINDS:
		var K: Dictionary = FHL.KINDS[kind]
		var cb: Array = FHL._cab(K)
		var hz := float(K["helm"]) * float(K["len"])
		check(float(cb[0]) >= 0.75 and hz - 0.5 > float(cb[1]) and hz + 0.3 < float(cb[2]) and FHL.CANOPY >= 2.0, "%s: its farmer has room in the cab" % kind)
		for q: Array in K["pads"]:
			check(absf(float(q[0])) * float(K["beam"]) * 0.5 + float(K["pad_r"]) * 1.35 < float(K["beam"]) * 0.5 + 0.7, "%s: its fans near its sides" % kind)
