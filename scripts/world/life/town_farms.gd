extends Node
## The cities' farmland (the 3D game; a child of the Cosmos, "Farmland" - made by Cosmos._towns_tick, after a hot
## reload too; no class name - loaded by path). Round every city, past its streets and its levelled ground, its
## fields in rings - each ring cut into plots along it, a track between the rings and between the plots, a low
## dry-stone wall round each with a gateway towards the city - on the world's own ground (following it: nothing
## levelled; none on water, on a road, on another town, on ground too steep), sown with the crops of its empire
## and its world (wheat, barley, olive groves, vines, greens - or lying fallow, or cut to stubble; a cold world's
## barley, greens and fallow); among them its farmhouses (farmland_look.gd: the city's building kit) where its
## farmers live, each with a hover vehicle (farm_hover_look.gd - the hover barges' family: a tiller, a harvester, a
## sprayer) that its farmer drives out to his fields, works up and down the rows and parks by his house again; his
## field hand on foot among the vines and olives; and by the road out of the city the farm market (its keeper
## behind his counter buys and sells the farms' produce - the game's own goods: grain, oil, wine, lentils, honey,
## cheese, figs, wool, at the farm gate's prices); its two farm warehouses out among the fields and the city's
## warehouse at its edge (farm_warehouse_look.gd), hover loaders carrying the harvest in containers from the farms to
## the city's warehouse and on to the spaceport's container warehouse, where its loaders take them out to the ships
## (farm_freight.gd: the runs, their loops a function of the galaxy's clock).
## One city's farmland a node of its own (farm_site.gd, a child of its planet in the city's frame), made within NEAR
## of you, let go past FAR - its plan and meshes on a worker. Talked to (Cosmos.terminal_here: prompt / use), walked
## on (Cosmos.town_floor: floor_at; walker_bumps: push_walker).
##   load("res://scripts/world/life/town_farms.gd").of(cosmos)
##   TF.plan(shape, site, towns, roads, cold)   # (static, a worker's) the city's farmland: {fields, steads, vehicles, folk, goods}

const SELF := "res://scripts/world/life/town_farms.gd"
const SITE := "res://scripts/world/life/farm_site.gd"
const FF := preload("res://scripts/world/life/farm_freight.gd")
const VERSION := 9              # (its plan's: a farm built from an older one is made again - live; 3: busier; 4: freight; 5: 2 m ground cells; 6: UVs from each field's corner; 7: blades of grass on the green rows; 8: every crop real plants in rows, olives in leaf; 9: plants, walls, hedges, olives on the LOD chain)
const NEAR := 2600.0            # m from the city: its farmland made (seen from the air)
const FAR := 3200.0             # ...let go past this
## The rings: the first starts RING0 m past the city's reach (its site's r: its streets, its levelled ground blended
## back over 60 m - CosmosTown.flats_of), each RING_D deep, RING_GAP between them (a track); each ring's plots about
## ARC m along it, SECTOR_GAP between them.
const RING0 := 75.0
const RING_D := 62.0
const RING_GAP := 7.0
const RINGS := 5                # (the inner first: a coast's city reaches further inland)
const ARC := 70.0
const SECTOR_GAP := 5.0
const MAX_FIELDS := 40
const HOUSES := 8               # farmhouses a city (busy: 16 vehicles out, 24 hands in the fields)
const VEHICLES_EACH := 2        # hover vehicles a farmhouse (each its farmer, each its own field)
const HANDS_EACH := 3           # field hands a farmhouse (on foot, each in a field of its own where it can)
const SLOPE := 14.0             # m: the most a field's ground rises across it
const STEAD_SLOPE := 4.5        # m: ...a farmhouse's (its terrace takes it up)
const ROAD_CLEAR := 9.0         # m: fields kept this far off a road
const MIN_ARC := 26.0           # m: the least of a plot along its ring a road leaves a field
const STEAD_APART := 70.0       # m: the least between two of a city's farm buildings
const PARK_OUT := 14.0          # m: a vehicle parked beside its farmhouse
const WAREHOUSES := 2           # farm warehouses a city (their harvest carried to the city's warehouse - farm_freight.gd)
const LANE_RINGS := 2           # the farm lane out from the city's warehouse crosses this many rings (to the next's track)
## Each crop's share of the fields, by world: warm (the sea worlds) and cold (the ice worlds); each empire leans
## its own way (EMPIRE_CROPS: more of these).
const WARM := {"wheat": 3.0, "barley": 2.0, "olives": 2.5, "vines": 2.5, "greens": 1.5, "fallow": 1.0, "stubble": 1.0}
const COLD := {"barley": 4.0, "wheat": 1.5, "greens": 2.0, "fallow": 1.5, "stubble": 1.0}
const EMPIRE_CROPS := {"athens": {"olives": 2.0}, "minoa": {"vines": 1.0, "olives": 1.0}, "sparta": {"barley": 2.0, "wheat": 1.0},
	"mycenae": {"wheat": 1.0, "vines": 1.0}, "ionia": {"vines": 2.0, "greens": 1.0}, "cyclades": {"vines": 1.0, "barley": 1.0}}
## The vehicles: a farmhouse's in turn; the crops each works (the first that's there, nearest its house - else any).
const VEHICLES := ["harvester", "tiller", "sprayer"]
const WORKS := {"harvester": ["wheat", "barley"], "tiller": ["fallow", "stubble", "olives"], "sprayer": ["vines", "greens", "olives"]}
const WIDTH := {"harvester": 5.0, "tiller": 3.2, "sprayer": 7.4}
## The market: what its fields give (a crop's goods), and what every farm market has; its prices of a good's value -
## yours to buy at the farm gate, theirs to pay you; how many it has of each, and how fast it's made up.
const CROP_GOODS := {"wheat": ["grain"], "barley": ["grain", "barley_beer"], "olives": ["olive_oil"], "vines": ["wine"], "greens": ["lentils"]}
const WARM_GOODS := ["honey", "cheese", "figs"]
const COLD_GOODS := ["honey", "cheese", "wool"]
const BUY_K := 0.8              # (you pay: x its value - the stations ask about 1.08 x theirs)
const SELL_K := 0.6             # (they pay you)
## ...or, its city's spaceport known (CityPorts - the economy's market of the city: its prices follow its stock), of
## that port's price: a little under what its port asks you (1.08 x), over what the port pays (0.92 x) - nothing to be
## made carrying it from the gate to the port; what they pay you, well under it.
const PORT_BUY_K := 0.98
const PORT_SELL_K := 0.62
const STOCK := 60               # units of each in store
const REFILL := 20.0            # s of the galaxy's clock for each unit made up
const LOT := 10                 # units bought at a time


static func of(c: Node) -> Node:
	var n := c.get_node_or_null("Farmland")
	if n == null:
		n = load(SELF).new()
		n.name = "Farmland"
		n.set_meta("cosmos", c)
		c.add_child(n)
	return n


func _cosmos() -> Node:
	var c: Variant = get_meta("cosmos") if has_meta("cosmos") else null
	return c if c != null and is_instance_valid(c) else get_parent()


# --- Each city's farmland made near, let go far --------------------------------------------------------------------

func _process(delta: float) -> void:
	var c := _cosmos()
	if c == null or not c.has_method("focus"):
		return
	var fnode: Node3D = c.focus()
	if fnode == null or not is_instance_valid(fnode):
		return
	var f := fnode.global_position
	var t := float(get_meta("t", 0.0)) - delta
	if t <= 0.0:
		t = 0.5
		_sites(c, f)
	set_meta("t", t)
	for s in _live():
		s.tick(delta, f)


## The farm sites alive now (each a child of its planet).
func _live() -> Array:
	var out: Array = []
	for s in get_meta("live", []):
		if is_instance_valid(s):
			out.append(s)
	return out


func _sites(c: Node, f: Vector3) -> void:
	var live := _live()
	for s in live.duplicate():   # (made from an older plan - or a stray of one, made again under another name: gone)
		if int(s.get_meta("v", 0)) != VERSION or not str(s.name).begins_with("Farms_"):
			s.name = str(s.name) + "_old"
			s.queue_free()
			live.erase(s)
	for pl in (c.get("planets") if c.get("planets") != null else []):
		if not is_instance_valid(pl) or pl.towns.is_empty() or pl.shape == null:
			continue
		if pl.global_position.distance_to(f) > pl.radius + FAR * 1.5:
			for s in live.filter(func(x): return x.get_parent() == pl):
				s.queue_free()
				live.erase(s)
			continue
		for i in pl.towns.size():
			var site: Dictionary = pl.towns[i]
			if str(site.get("kind", "")) != "city":
				continue
			var at: Vector3 = pl.to_global((site["dir"] as Vector3) * (pl.radius + float(site.get("h", 0.0))))
			var d := at.distance_to(f)
			var nm := "Farms_%d" % i
			var node: Node = pl.get_node_or_null(nm)
			if node != null and int(node.get_meta("v", 0)) != VERSION:   # (an older plan's: made again)
				node.name = nm + "_old"   # (its name free for the new one)
				node.queue_free()
				live.erase(node)
				node = null
			if node == null and d < NEAR:
				node = load(SITE).new()
				node.name = nm
				node.set_meta("v", VERSION)
				pl.add_child(node)
				node.setup(c, pl, site, i)
				live.append(node)
			elif node != null and d > FAR:
				node.queue_free()
				live.erase(node)
	set_meta("live", live)


func _exit_tree() -> void:
	for s in _live():
		s.queue_free()


# --- Walking: the buildings' floors and walls, the vehicles' bodies --------------------------------------------------

## The highest floor of the farms' buildings under planet-local `local` on `pl` (not above its feet + a step):
## metres over the radius, or -INF.
func floor_at(pl: Node, local: Vector3) -> float:
	var best := -INF
	for s in _live():
		if s.get_parent() != pl:
			continue
		for b in s.buildings():
			var g: Vector3 = pl.to_global(local)
			var bl: Vector3 = b.to_local(g)
			if absf(bl.x) > 30.0 or absf(bl.z) > 30.0 or absf(bl.y) > 20.0:
				continue
			var top: float = b.floor_top(bl)
			if top > -INF:
				best = maxf(best, (b.to_global(Vector3(bl.x, top, bl.z)) - pl.global_position).length() - pl.radius)
	return best


## You on foot (`w`) kept out of the farms' walls and the vehicles' bodies.
func push_walker(w: Node3D) -> void:
	var pl = w.get("planet")
	if pl == null:
		return
	for s in _live():
		if s.get_parent() != pl:
			continue
		for b in s.buildings():
			var bl: Vector3 = b.to_local(w.global_position)
			if absf(bl.x) > 30.0 or absf(bl.z) > 30.0 or absf(bl.y) > 20.0:
				continue
			var p: Vector3 = b.push(bl, CosmosWalker.BODY_R)
			if p != Vector3.ZERO:
				w.global_position += b.global_basis * p
		for v in s.vehicles():
			var vl: Vector3 = v.to_local(w.global_position)
			if vl.length() > 14.0:
				continue
			var bx: AABB = v.box().grow(CosmosWalker.BODY_R)
			if vl.y + 1.8 < bx.position.y or vl.y > bx.end.y - 0.3 or not (vl.x > bx.position.x and vl.x < bx.end.x and vl.z > bx.position.z and vl.z < bx.end.z):
				continue
			var dx0 := vl.x - bx.position.x
			var dx1 := bx.end.x - vl.x
			var dz0 := vl.z - bx.position.z
			var dz1 := bx.end.z - vl.z
			var m := minf(minf(dx0, dx1), minf(dz0, dz1))
			var out := Vector3.ZERO
			if m == dx0:
				out.x = -dx0
			elif m == dx1:
				out.x = dx1
			elif m == dz0:
				out.z = -dz0
			else:
				out.z = dz1
			w.global_position += v.global_basis * out


# --- Talking: the farmers, the hands, the market's keeper ------------------------------------------------------------

## What a click does by one of the farm folk (the nearest within reach of you on foot): [text, action] or [].
static func prompt(c: Node) -> Array:
	var w = c.get("walker")
	if w == null or not is_instance_valid(w) or w.get("deck") != null:
		return []
	var fm: Node = c.get_node_or_null("Farmland")
	if fm == null:
		return []
	var best: Node3D = null
	var bd := 3.0
	for s in fm._live():
		for x: Node3D in s.folk():
			if not x.visible or x.get_node_or_null("Model") == null:
				continue
			var d := x.global_position.distance_to(w.global_position)
			if d < bd:
				bd = d
				best = x
	if best == null:
		return []
	var who := str(best.get_meta("who", ""))
	return [("Talk to the market's keeper" if who == "keeper" else "Talk to %s" % str(best.get_meta("name", "the farmer"))), "farm:%d" % best.get_instance_id()]


## The action `id` ("farm:<its instance>"): a word with them.
static func use(c: Node, id: String) -> void:
	var x := instance_from_id(int(id.trim_prefix("farm:")))
	if x == null or not is_instance_valid(x):
		return
	talk(c, x)


## Talking to one of the farm folk (Cosmos.converse).
static func talk(c: Node, x: Node) -> void:
	var me := "%s, %s" % [str(x.get_meta("name", "")), str(x.get_meta("title", ""))]
	var site_node: Node = x.get_parent()
	var site: Dictionary = site_node.get("site") if site_node != null and site_node.get("site") is Dictionary else {}
	var town := str(site.get("name", ""))
	var emp := str(site.get("empire", ""))
	var plan: Dictionary = site_node.get("plan") if site_node != null and site_node.get("plan") is Dictionary else {}
	var bye := ["Farewell", func(): c.converse([[me, "Good harvest to you."]], [])]
	var lines: Array = []
	match str(x.get_meta("who", "")):
		"keeper":
			var no := CosmosLaw.refusal(emp, "cities") if emp != "" else ""
			if no != "":
				c.converse([[me, no]], [bye])
				return
			c.converse([[me, "The farm market of %s. Everything the fields round the city give, straight from the threshing floor and the press - and I buy what you bring, if it's good." % town]],
				market_choices(c, me, site, plan, port_of(site_node)))
			return
		"farmer":
			var kind := str(x.get_meta("vehicle", "tiller"))
			lines = [[me, _pick(x, [
				"My %s and I work the fields from here to the wall. It hums on its pads like a beehive - the soil hardly knows it's been there." % kind,
				"Up the rows and down again, every day the god sends. The %s does the heavy work; I keep it straight." % kind,
				"My father ploughed this ground with oxen. I ride a %s over it on a cushion of light. The ground's the same." % kind,
				"The city eats what we grow. Every loaf in %s's market started in a field like this one." % town])],
				[me, _pick(x, ["Take the market by the road - they pay fair for what's ours, and sell it cheaper than any station.",
					"Mind the walls - the tracks between the fields are for walking, the fields are for the crops.",
					"Rain would be welcome. Not too much. Never too much."], 7)]]
		_:
			var crop := str(x.get_meta("crop", "vines"))
			var said: Dictionary = {"vines": "The grapes need looking at, one by one - no machine has an eye for a bunch that's turning.",
				"olives": "Old trees, these. Older than the palace, some say. They give oil like a promise kept.",
				"greens": "Lentils, beans, greens - weeding them is back-breaking, but the city's stew pots are full.",
				"wheat": "The grain's standing tall. Another week of sun and the harvester can have it.",
				"barley": "Barley for bread and beer both. The beer's the better use, ask anyone."}
			lines = [[me, str(said.get(crop, "There's always something to do in a field."))], [me, _pick(x, ["The market by the road buys our harvest - and sells it, if your hold needs filling.",
				"Mind where you step.", "Will you tell the city the farms are doing well? Nobody ever thanks the hands."], 3)]]
	c.converse(lines, [])


static func _pick(x: Node, from: Array, salt := 0) -> String:
	return str(from[absi(int(x.get_meta("seed", 0)) + salt) % from.size()])


# --- The farm market: buying and selling the farms' produce -----------------------------------------------------------

## A farm market's goods (the plan's: its fields' crops' goods and the farms' own).
static func goods_of(plan: Dictionary) -> Array:
	return plan.get("goods", ["grain", "olive_oil", "wine", "honey", "cheese"])


## A good's price at the farm gate: what you pay (`buy`) - or what they pay you; of its city's port's price (`port`:
## its CityPorts id - the market's own), else of the good's value.
static func price(id: String, buy: bool, port := "") -> int:
	if port != "" and Galaxy.has_market(port):
		return maxi(1, roundi(Galaxy.price(port, id) * (PORT_BUY_K if buy else PORT_SELL_K)))
	var v := float(Items.info(id).get("value", 10))
	return maxi(1, roundi(v * (BUY_K if buy else SELL_K)))


## The city port (CityPorts id) of farm site node `n`'s city - "" not known.
static func port_of(n: Node) -> String:
	var pl = n.get("planet") if n != null else null
	var site = n.get("site") if n != null else null
	if pl == null or not is_instance_valid(pl) or not (site is Dictionary):
		return ""
	return str(Galaxy.CityPorts.port_id(str(pl.rec.get("id", "")), str(site.get("name", ""))))


## How many of `id` market `key` has in store now (STOCK, less what you've bought, made up over the galaxy's clock).
static func stock(key: String, id: String) -> int:
	var all: Dictionary = CosmosGame.extra.get("farm_market", {})
	var e: Array = (all.get(key, {}) as Dictionary).get(id, [])
	if e.is_empty():
		return STOCK
	var taken := maxf(0.0, float(e[0]) - (Galaxy.time - float(e[1])) / REFILL)
	return clampi(STOCK - int(ceil(taken)), 0, STOCK)


static func _take(key: String, id: String, n: int) -> void:
	var all: Dictionary = CosmosGame.extra.get("farm_market", {})
	var m: Dictionary = all.get(key, {})
	var taken := float(STOCK - stock(key, id)) + n
	m[id] = [taken, Galaxy.time]
	all[key] = m
	CosmosGame.extra["farm_market"] = all


## The market's choices (its keeper's: what you buy - a lot of each in store - what you sell, its prices: its city's
## port's, `port`).
static func market_choices(c: Node, me: String, site: Dictionary, plan: Dictionary, port := "") -> Array:
	var data: Object = CosmosGame.data
	var key := "%s:%s" % [str(site.get("name", "")), str(int(site.get("seed", 0)))]
	var goods := goods_of(plan)
	var bye := ["Farewell", func(): c.converse([[me, "Come back at the next harvest."]], [])]
	var again := func(words: String) -> void:
		c.converse([[me, words]], market_choices(c, me, site, plan, port))
	var out: Array = []
	if data == null:
		return [bye]
	out.append(["Buy produce", func():
		var ch: Array = []
		for id: String in goods:
			var n := mini(LOT, stock(key, id))
			if n <= 0:
				continue
			var p := price(id, true, port)
			ch.append(["%d %s - %d dr (%d dr each)" % [n, str(Items.info(id).get("name", id)), p * n, p], func():
				var room: int = data.room_for(id) if data.has_method("room_for") else n
				var k := mini(n, room)
				if k <= 0:
					again.call("Your hold's full - no room for it.")
					return
				if not data.spend(p * k):
					again.call("That's %d drachmas. Come back with them." % (p * k))
					return
				data.add_item(id, k)
				_take(key, id, k)
				GameLog.post("Bought %d %s at the farm market for %d dr" % [k, str(Items.info(id).get("name", id)), p * k], "loot")
				again.call("%d %s, weighed and loaded. Anything else?" % [k, str(Items.info(id).get("name", id))])])
		ch.append(["Not now", func(): c.converse([[me, "As you like."]], market_choices(c, me, site, plan, port))])
		c.converse([[me, "Fresh from the fields - what will it be?"]], ch)])
	var total := 0
	var units := 0
	for id: String in goods:
		var n: int = data.count(id)
		if n > 0:
			total += price(id, false, port) * n
			units += n
	if units > 0:
		out.append(["Sell your produce (%d units: %d dr)" % [units, total], func():
			var sold := 0
			for id: String in goods:
				var n: int = data.count(id)
				if n > 0 and data.remove_item(id, n):
					sold += price(id, false, port) * n
			data.add_credits(sold)
			GameLog.post("Sold produce at the farm market for %d dr" % sold, "loot")
			again.call("%d drachmas - counted out. Good stuff, that." % sold)])
	out.append(["Your prices?", func():
		var list: Array = []
		for id: String in goods:
			list.append("%s %d / %d" % [str(Items.info(id).get("name", id)), price(id, true, port), price(id, false, port)])
		again.call("Per unit, mine to sell / mine to pay: " + ", ".join(list) + ".")])
	out.append(bye)
	return out


# --- The plan (a worker's) -------------------------------------------------------------------------------------------

## City `site`'s farmland on the world `shape` (its other towns `towns`, its roads [{pts}...] - unit dirs - kept off,
## a `cold` world's crops): {v, fields [{a0, a1, r0, r1, crop, ripe, seed, ring}], steads [{kind, a, r, x, z, seed}],
## vehicles [{kind, stead, field, park, out, width, seed}], folk [{who, stead, field, seed}], goods [ids], routes [{kind
## "farm" / "port", from, to (steads), line, loop}], loaders [{route, k, n, seed}]} - its
## sectors (a0..a1 radians round the city's middle, r0..r1 m out from it, in the city's frame: CosmosTown.frame).
static func plan(shape: PlanetShape, site: Dictionary, towns: Array, roads: Array, cold: bool) -> Dictionary:
	var R := shape.radius
	var xf := CosmosTown.frame(site, R)
	var inv := xf.affine_inverse()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(site.get("seed", 0)), "farms"])
	var rt := float(site["r"])
	var rmax := rt + RING0 + RINGS * (RING_D + RING_GAP)
	var sd: Vector3 = site["dir"]
	var road: Array = []   # (its roads' points near: town-local polar [angle, r])
	for rd in roads:
		var pts: PackedVector3Array = rd.get("pts", PackedVector3Array()) if rd is Dictionary else rd
		for d in pts:
			if d.dot(sd) < cos((rmax + 40.0) / R):
				continue
			var l := inv * (d * R)
			road.append(Vector2(atan2(l.z, l.x), Vector2(l.x, l.z).length()))
	var others: Array = []
	for o: Dictionary in towns:
		if o == site or (o["dir"] as Vector3).is_equal_approx(sd):
			continue
		if (o["dir"] as Vector3).dot(sd) < cos((rmax + 600.0) / R):
			continue
		var l := inv * ((o["dir"] as Vector3) * R)
		others.append([Vector2(l.x, l.z), float(o["r"]) * 1.42 + 40.0])
	# The city's warehouse (the farms' freight gathered for the spaceport - FF) and the farm lane out from it through the
	# inner rings: the fields keep off the lane as off a road.
	var depot := FF.depot_pick(shape, xf, rt, road, others)
	var cut: Array = road
	if not depot.is_empty():
		cut = road + FF.lane_polar(depot, rt + RING0 + LANE_RINGS * (RING_D + RING_GAP) - RING_GAP * 0.5)
	var cands: Array = []
	for ring in RINGS:
		var r0 := rt + RING0 + ring * (RING_D + RING_GAP)
		var r1 := r0 + RING_D
		var rm := (r0 + r1) * 0.5
		var n := maxi(6, roundi(TAU * rm / (ARC + SECTOR_GAP)))
		var off := rng.randf() * TAU
		var da := TAU / n
		var gap := SECTOR_GAP * 0.5 / rm
		for k in n:
			var c := {"ring": ring, "k": k * 2, "a0": off + k * da + gap, "a1": off + (k + 1) * da - gap, "r0": r0, "r1": r1, "seed": rng.randi()}
			var parts: Array = [c]
			if _ground(shape, xf, c, others, cut).is_empty():   # (else its halves - smaller fields on a hillside)
				var am := (float(c["a0"]) + float(c["a1"])) * 0.5
				var h0 := c.duplicate()
				h0["a1"] = am - gap
				var h1 := c.duplicate()
				h1["a0"] = am + gap
				h1["k"] = k * 2 + 1
				h1["seed"] = int(c["seed"]) + 1
				parts = [h0, h1]
			for p: Dictionary in parts:
				var g := _ground(shape, xf, p, others, cut)
				if g.is_empty():
					continue
				p["rise"] = g["rise"]
				p["a0"] = g["a0"]
				p["a1"] = g["a1"]
				cands.append(p)
	# The market by the road out of the city (the plot of the first ring nearest where a road leaves it), the
	# farmhouses on the flattest plots of the middle ring, spread round; the rest its fields.
	var steads: Array = []
	var used := {}
	var exit_a := INF
	var best_r := INF
	for p: Vector2 in road:
		if p.y > rt + RING0 and p.y < best_r:
			best_r = p.y
			exit_a = p.x
	var mk := _stead_pick(shape, xf, cands.filter(func(c): return int(c["ring"]) == 0), exit_a, used)
	if mk.is_empty():
		mk = _stead_pick(shape, xf, cands.filter(func(c): return int(c["ring"]) <= 2), exit_a, used)
	if not mk.is_empty():
		mk["kind"] = "market"
		steads.append(mk)
	for i in HOUSES:
		var h := _stead_pick(shape, xf, cands.filter(func(c): return int(c["ring"]) >= 1), INF, used, steads)
		if h.is_empty():
			h = _stead_pick(shape, xf, cands, INF, used, steads)
		if h.is_empty():
			continue
		h["kind"] = "house"
		steads.append(h)
	# The city's warehouse, and the farm warehouses on the rings the lane reaches, either side of it, spread round.
	var di := -1
	if not depot.is_empty():
		depot.merge({"kind": "depot", "ring": -1, "k": -1, "seed": hash([int(site.get("seed", 0)), "depot"])})
		di = steads.size()
		steads.append(depot)
		var al := atan2(float(depot["z"]), float(depot["x"]))
		for i in WAREHOUSES:
			var toward := wrapf(al + (0.95 if i % 2 == 0 else -0.95), -PI, PI)
			var w := {}
			for ring in [1, 2, 0]:
				if ring > LANE_RINGS:
					continue
				for tries in 6:   # (its yard and its bay on dry ground too - else the next best)
					w = _stead_pick(shape, xf, cands.filter(func(c): return int(c["ring"]) == ring and (float(c["a1"]) - float(c["a0"])) * float(c["r0"]) > 58.0), toward, used, steads)
					if w.is_empty() or FF.foot_dry(shape, xf, w, "warehouse"):
						break
					w = {}
				if not w.is_empty():
					break
			if w.is_empty():
				continue
			w["kind"] = "warehouse"
			steads.append(w)
	var fields: Array = []
	var crops := (COLD if cold else WARM).duplicate()
	for k in EMPIRE_CROPS.get(str(site.get("empire", "")), {}):
		if crops.has(k):
			crops[k] = float(crops[k]) + float(EMPIRE_CROPS[site["empire"]][k])
	var rest := cands.filter(func(c): return not used.has(str([c["ring"], c["k"]])))
	rest.sort_custom(func(a, b): return int(a["ring"]) < int(b["ring"]) or (int(a["ring"]) == int(b["ring"]) and float(a["rise"]) < float(b["rise"])))
	for c: Dictionary in rest.slice(0, MAX_FIELDS):
		var fr := RandomNumberGenerator.new()
		fr.seed = int(c["seed"])
		c["crop"] = _weighted(crops, fr)
		c["ripe"] = fr.randf_range(0.45, 1.0)
		fields.append(c)
	# Each farmhouse's vehicles (VEHICLES_EACH, their kinds in turn), the field each works (its crops' - nearest the
	# house, one a vehicle while there are enough), where each is parked (either side of the house, facing the way out
	# to its field); a farmer each; its field hands (HANDS_EACH, spread over the fields near); the market's keeper.
	var vehicles: Array = []
	var folk: Array = []
	var hn := 0
	var worked := {}   # (fields a vehicle works: each its own while there are enough)
	var tended := {}   # (fields a hand is in)
	for si in steads.size():
		var s: Dictionary = steads[si]
		if s["kind"] == "market":
			folk.append({"who": "keeper", "stead": si, "seed": int(s["seed"]) + 1})
			continue
		if s["kind"] != "house":
			continue   # (the warehouses: their loaders' drivers aboard - farm_freight.gd)
		var a := float(s["a"])
		var hc := Vector2(cos(a), sin(a)) * float(s["r"])
		var tng := Vector2(-sin(a), cos(a))
		for vk in VEHICLES_EACH:
			var kind: String = VEHICLES[hn % VEHICLES.size()]
			hn += 1
			var fi := _nearest_field(fields, s, WORKS[kind], worked)
			if fi < 0:
				fi = _nearest_field(fields, s, [], worked)
			if fi < 0:
				fi = _nearest_field(fields, s, [])
			if fi < 0:
				continue
			worked[fi] = true
			var fd: Dictionary = fields[fi]
			var fa := (float(fd["a0"]) + float(fd["a1"])) * 0.5
			var gate := Vector2(cos(fa), sin(fa)) * (float(fd["r0"]) - 2.0)
			var side := 1.0 if tng.dot(gate - hc) >= 0.0 else -1.0
			if vk % 2 == 1:
				side = -side   # (the second on the house's other side)
			var park := hc + tng * side * PARK_OUT
			vehicles.append({"kind": kind, "stead": si, "field": fi, "park": park, "out": (gate - park).normalized(), "width": WIDTH[kind], "seed": int(s["seed"]) * 7 + 3 + vk * 101})
			folk.append({"who": "farmer", "stead": si, "vehicle": vehicles.size() - 1, "seed": int(s["seed"]) + 2 + vk * 37})
		for hk in HANDS_EACH:
			var hf := _nearest_field(fields, s, ["vines", "olives", "greens"], tended)
			if hf < 0:
				hf = _nearest_field(fields, s, [], tended)
			if hf < 0:
				hf = _nearest_field(fields, s, [])
			if hf < 0:
				continue
			tended[hf] = true
			folk.append({"who": "hand", "stead": si, "field": hf, "seed": int(s["seed"]) + 3 + hk * 53})
	var goods: Array = []
	for f: Dictionary in fields:
		for g in CROP_GOODS.get(str(f["crop"]), []):
			if not g in goods:
				goods.append(g)
	for g in (COLD_GOODS if cold else WARM_GOODS):
		if not g in goods:
			goods.append(g)
	# The freight's runs (a farm warehouse's to the city's warehouse, the city's to the spaceport) and their loaders.
	var routes: Array = []
	var loaders: Array = []
	if di >= 0:
		for si in steads.size():
			var s: Dictionary = steads[si]
			if s["kind"] != "warehouse":
				continue
			var rt_w := rt + RING0 + int(s["ring"]) * (RING_D + RING_GAP) - RING_GAP * 0.5
			var line := FF.farm_line(shape, xf, s, steads[di], rt_w)
			routes.append({"kind": "farm", "from": si, "to": di, "line": line, "loop": FF.loop(line)})
		var pl := FF.port_line(steads[di], rt)
		routes.append({"kind": "port", "from": di, "to": -1, "line": pl, "loop": FF.loop(pl)})
		for ri in routes.size():
			var n: int = FF.PORT_EACH if routes[ri]["kind"] == "port" else FF.FARM_EACH
			for j in n:
				loaders.append({"route": ri, "k": j, "n": n, "seed": hash([int(site.get("seed", 0)), "loader", ri, j])})
	return {"v": VERSION, "fields": fields, "steads": steads, "vehicles": vehicles, "folk": folk, "goods": goods, "cold": cold,
		"routes": routes, "loaders": loaders}


## Plot `c`'s ground (sampled over it): {rise} if fields go there - dry land (no sea, lake, river, town, harbour),
## off the roads and the other towns, not too steep; {} if not.
static func _ground(shape: PlanetShape, xf: Transform3D, c: Dictionary, others: Array, road: Array) -> Dictionary:
	var a0 := float(c["a0"])
	var a1 := float(c["a1"])
	var r0 := float(c["r0"])
	var r1 := float(c["r1"])
	var mid := Vector2(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5)) * (r0 + r1) * 0.5
	for o: Array in others:
		if (o[0] as Vector2).distance_to(mid) < float(o[1]) + 50.0:
			return {}
	# A road through it: the plot cut back to the wider side of it (the road's span over the plot, ROAD_CLEAR
	# either side) - none left worth a field (MIN_ARC m along), no field.
	var am := (a0 + a1) * 0.5
	var blo := INF
	var bhi := -INF
	for p: Vector2 in road:
		if p.y < r0 - ROAD_CLEAR or p.y > r1 + ROAD_CLEAR:
			continue
		var da := wrapf(p.x - am, -PI, PI)
		var clr := ROAD_CLEAR / maxf(p.y, 1.0)
		if absf(da) - clr > (a1 - a0) * 0.5:
			continue
		blo = minf(blo, da - clr)
		bhi = maxf(bhi, da + clr)
	if blo != INF:
		var left := blo - (a0 - am)
		var right := (a1 - am) - bhi
		if maxf(left, right) * r0 < MIN_ARC:
			return {}
		if left >= right:
			a1 = am + blo
		else:
			a0 = am + bhi
	var lo := INF
	var hi := -INF
	for i in 4:
		for j in 3:
			var a := lerpf(a0, a1, i / 3.0)
			var r := lerpf(r0, r1, j / 2.0)
			var d := (xf * Vector3(cos(a) * r, 0.0, sin(a) * r)).normalized()
			if shape.cleared(d):
				return {}
			var h := shape.height(d)
			var wl := shape.water_level(d) if shape.sea == 1 else (0.0 if shape.sea > 0 else -INF)
			if h < wl + 0.8:
				return {}
			lo = minf(lo, h)
			hi = maxf(hi, h)
	if hi - lo > SLOPE:
		return {}
	return {"rise": hi - lo, "a0": a0, "a1": a1}


## The flattest of `pool` for a building (its middle's ground within STEAD_SLOPE over its footprint) - nearest angle
## `toward` if given - apart from `steads`: {kind, ring, k, a, r, x, z, seed, a0, a1, r0, r1} (marked `used`), or {}.
static func _stead_pick(shape: PlanetShape, xf: Transform3D, pool: Array, toward: float, used: Dictionary, steads: Array = []) -> Dictionary:
	var best := {}
	var bs := INF
	for c: Dictionary in pool:
		var key := str([c["ring"], c["k"]])
		if used.has(key):
			continue
		var a := (float(c["a0"]) + float(c["a1"])) * 0.5
		var tng := Vector2(-sin(a), cos(a))
		var rad := Vector2(cos(a), sin(a))
		for dr: float in [0.0, -14.0, 14.0]:   # (its middle, else nearer the city or further out in the plot)
			var r := (float(c["r0"]) + float(c["r1"])) * 0.5 + dr
			var apart := true
			for s: Dictionary in steads:
				if (rad * r).distance_to(Vector2(float(s["x"]), float(s["z"]))) < STEAD_APART:
					apart = false
			if not apart:
				continue
			var lo := INF
			var hi := -INF
			for o: Vector2 in [Vector2.ZERO, Vector2(9, 7), Vector2(-9, 7), Vector2(9, -7), Vector2(-9, -7), Vector2(0, -12), Vector2(-14, 0), Vector2(14, 0)]:
				var p := rad * (r + o.y) + tng * o.x
				var h := shape.height((xf * Vector3(p.x, 0.0, p.y)).normalized())
				lo = minf(lo, h)
				hi = maxf(hi, h)
			if hi - lo > STEAD_SLOPE:
				continue
			var score := hi - lo + absf(dr) * 0.05 + int(c["ring"]) * 0.5
			for s: Dictionary in steads:   # (spread round: the closer to another, the worse)
				score += 400.0 / maxf((rad * r).distance_to(Vector2(float(s["x"]), float(s["z"]))), 1.0)
			if toward != INF:
				score += absf(wrapf(a - toward, -PI, PI)) * 40.0
			if score < bs:
				bs = score
				best = c.duplicate()
				best["a"] = a
				best["r"] = r
				best["x"] = cos(a) * r
				best["z"] = sin(a) * r
	if not best.is_empty():
		used[str([best["ring"], best["k"]])] = true
	return best


## The field (its index in `fields`) of one of `crops` ([]: any) nearest stead `s` - -1 none.
static func _nearest_field(fields: Array, s: Dictionary, crops: Array, taken: Dictionary = {}) -> int:
	var at := Vector2(float(s["x"]), float(s["z"]))
	var bi := -1
	var bd := INF
	for i in fields.size():
		var f: Dictionary = fields[i]
		if taken.has(i) or (not crops.is_empty() and not str(f["crop"]) in crops):
			continue
		var fa := (float(f["a0"]) + float(f["a1"])) * 0.5
		var d := (Vector2(cos(fa), sin(fa)) * (float(f["r0"]) + float(f["r1"])) * 0.5).distance_to(at)
		if d < bd:
			bd = d
			bi = i
	return bi


static func _weighted(w: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in w:
		total += float(w[k])
	var x := rng.randf() * total
	for k in w:
		x -= float(w[k])
		if x <= 0.0:
			return str(k)
	return str(w.keys()[0])
