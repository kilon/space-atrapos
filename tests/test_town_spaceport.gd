extends TestCase
## A city's spaceport (scripts/world/life/town_spaceport.gd, its look spaceport_look.gd): every city's landing field a
## port - its terminal (doors you walk through), its control tower (landmark-tall, its lobby walked into), floodlights
## round the field, the container warehouse where the field's first pad on that side was - all on the city's level
## ground, clear of the pads, the field's middle and the houses by it; in the game its solids in the town's, its doors
## opening for you, its lights by night, its people at their posts; your ship landed on the field, what you buy carried
## out of the warehouse to it in containers.

const PORT := "res://scripts/world/life/town_spaceport.gd"
const LOOK := "res://scripts/world/looks/spaceport_look.gd"
const WLOOK := "res://scripts/world/looks/warehouse_look.gd"
const BOX := "res://scripts/world/looks/container_look.gd"
const DT := 1.0 / 30.0
const EMPS := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"]

var _old_system := ""
var LF: GDScript


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""
	LF = load("res://scripts/world/life/cosmos_landing_field.gd")


func teardown() -> void:
	Galaxy.current_system = _old_system
	Cosmos.arrive_from = ""
	TownLamps.test_night = -1.0


func _cosmos() -> Cosmos:
	Galaxy.current_system = "atrapos"
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


func _city(c: Cosmos) -> Array:
	for k in c.planets.size():
		for s in c.planets[k].towns:
			if str(s["kind"]) == "city":
				return [k, s]
	return []


## On foot by the city's field (your ship landed on it), its town built: the town.
func _at_field(c: Cosmos, k: int, site: Dictionary) -> CosmosTown:
	var pl: CosmosPlanet = c.planets[k]
	var xf := CosmosTown.frame(site, pl.radius)
	c.warp_to(k, 30.0, 0.0, 0.0, pl.dir_world((xf * Vector3(123, 0, 0)).normalized()))
	c._towns_tick()
	var t: CosmosTown = null
	for x in c._towns[pl]:
		if x != null and x.site == site:
			t = x
	for i in patience(600):
		if t.poll():
			break
		await tree.process_frame
	c.land()
	for i in 200:
		c.ship._process(1.0 / 30.0)
	c.disembark()
	for i in 6:
		c._towns_tick()
	return t


## The city's spaceport, built and in (the landing field's meshes made first: it's made beside them).
func _port(c: Cosmos, t: CosmosTown) -> Node3D:
	var lf = LF.of(c)
	for i in patience(400):
		lf._meshes()
		var p := t.get_node_or_null("Spaceport")
		if p:
			p._process(1.0)
			if (p.get("st") as Dictionary).has("made") and (p.get("st") as Dictionary).has("solids_of"):
				return p
		await tree.process_frame
	return t.get_node_or_null("Spaceport")


static func _box_of(lo: Vector3, hi: Vector3) -> AABB:
	return AABB(lo, hi - lo)


## Every empire's city (seeds with five pads - the most a city has now): everything on its level ground; clear of its
## pads, of the field's stone (your ship's place) and of the houses by the field; the tower landmark-tall, its doors
## clear, the floodlights' masts, the warehouse.
func test_every_citys_port_plan() -> void:
	var LK := load(LOOK) as GDScript
	var WL := load(WLOOK) as GDScript
	for emp in EMPS:
		for seed in [3, 7, 11]:
			var site := {"kind": "city", "seed": seed, "r": 175.0, "empire": emp, "name": "Test"}
			var tag := "%s %d" % [emp, seed]
			var out: Dictionary = LK.call("build", 0, {"site": site})
			var pads: Array = LF.pads_of(site)
			check(pads.size() >= 3 and pads.size() <= 5, "%s: 3-5 pads (%d)" % [tag, pads.size()])
			# The tower: landmark-tall over its lobby.
			var tw: Vector3 = LK.get("TOWER")
			var top := 0.0
			for v: Vector3 in out["body"][Mesh.ARRAY_VERTEX]:
				if Vector2(v.x - tw.x, v.z - tw.z).length() < 8.0:
					top = maxf(top, v.y)
			check(top > 55.0, "%s: the tower %.0f m tall" % [tag, top])
			check(LF.tower_of(site) == tw, "%s: the field's tower its spaceport's" % tag)
			check_eq((out["doors"] as Array).size(), 3, "%s: the terminal's two doorways and the tower's" % tag)
			check_eq((out["floods"] as Array).size(), (LK.get("MASTS") as Array).size(), "%s: a bank of floodlights a mast" % tag)
			for f: Array in out["floods"]:
				check((f[0] as Vector3).y > 28.0, "%s: a floodlight high over the field (%.0f m)" % [tag, (f[0] as Vector3).y])
			check((out["posts"] as Array).size() >= 7, "%s: its people's places (%d)" % [tag, (out["posts"] as Array).size()])
			# Its blocks and the warehouse's: on the level ground, clear of the pads, the field's stone and the houses by it.
			var W: Array = LK.get("WAREHOUSE")
			var wxf := Transform3D(Basis(W[1], Vector3.UP, W[2]), W[0])
			var hl: float = float(WL.get("LEN")) * 0.5
			var hd: float = float(WL.get("DEEP")) * 0.5
			var wa: Vector3 = wxf * Vector3(-hl, 0, -hd)
			var wb: Vector3 = wxf * Vector3(hl, float(WL.get("HEIGHT")), hd)
			var wh := _box_of(Vector3(minf(wa.x, wb.x), 0, minf(wa.z, wb.z)), Vector3(maxf(wa.x, wb.x), wb.y, maxf(wa.z, wb.z)))
			var all: Array = (out["solids"] as Array).duplicate()
			all.append(wh)
			var stone := AABB(Vector3(89.0, -0.1, -34.0), Vector3(68.0, 30.0, 68.0))
			var off_level := 0
			var on_pad := 0
			var on_stone := 0
			var on_house := 0
			for a: AABB in all:
				for cx in [a.position.x, a.end.x]:
					for cz in [a.position.z, a.end.z]:
						if Vector2(cx, cz).length() > float(site["r"]) - 1.0:
							off_level += 1
				for p: Dictionary in pads:
					var c: Vector3 = p["at"]
					var sz: Vector2 = p["size"]
					if a.intersects(AABB(Vector3(c.x - sz.x * 0.5 - 1.0, -1.0, c.z - sz.y * 0.5 - 1.0), Vector3(sz.x + 2.0, 60.0, sz.y + 2.0))):
						on_pad += 1
				if a.position.y < 0.5 and a.intersects(stone):
					on_stone += 1
				for o: Array in CosmosSandbox.OFFICES:
					var lo: Vector2 = o[1]
					var hi: Vector2 = o[2]
					if a.intersects(AABB(Vector3(lo.x - 1.0, -1.0, lo.y - 1.0), Vector3(hi.x - lo.x + 2.0, 20.0, hi.y - lo.y + 2.0))):
						on_house += 1
			check_eq(off_level, 0, "%s: all on the city's level ground" % tag)
			check_eq(on_pad, 0, "%s: clear of the pads" % tag)
			check_eq(on_stone, 0, "%s: clear of the field's stone (your ship's place)" % tag)
			check_eq(on_house, 0, "%s: clear of the ore buyer's and the pilot's houses" % tag)
			# Its doorways: nothing in their openings.
			for d: Dictionary in out["doors"]:
				var inn: Vector3 = d["in"]
				var along := Vector3.UP.cross(inn)
				var hw := float(d["w"]) * 0.5 - 0.06
				var at: Vector3 = d["at"]
				var p0 := at - inn * 0.6 - along * hw + Vector3(0, 0.2, 0)
				var p1 := at + inn * 0.4 + along * hw + Vector3(0, float(d["h"]) - 0.1, 0)
				var opening := _box_of(Vector3(minf(p0.x, p1.x), p0.y, minf(p0.z, p1.z)), Vector3(maxf(p0.x, p1.x), p1.y, maxf(p0.z, p1.z)))
				var hits := (out["solids"] as Array).filter(func(a: AABB): return a.intersects(opening))
				check(hits.is_empty(), "%s: the doorway at %s clear (%d in it)" % [tag, str(at), hits.size()])
				check(not wh.intersects(opening), "%s: the warehouse clear of a doorway" % tag)


## In the game: the city's spaceport built beside its field - its solids the town's (walls stop you, a doorway lets you
## through), its warehouse, its doors opening for you, its lights by night, its people at their posts (talked to).
func test_the_spaceport_in_the_city() -> void:
	var c := await _cosmos()
	var e := _city(c)
	if not check(not e.is_empty(), "a city in the home system"):
		c.queue_free()
		return
	var t: CosmosTown = await _at_field(c, e[0], e[1])
	var p := await _port(c, t)
	if not check(p != null and (p.get("st") as Dictionary).has("made"), "the spaceport built"):
		c.queue_free()
		await tree.process_frame
		return
	check(t.has_node("LandingField"), "its pads still there")
	check((p.get_node("Body") as MeshInstance3D).mesh.get_surface_count() == 1, "one mesh of its buildings")
	var tris := ((p.get_node("Body") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	check(tris < 40000, "lean: %d triangles" % tris)
	var wh := p.get_node_or_null("Warehouse")
	check(wh != null and (wh.get("rack") as Array).size() > 0, "its container warehouse, its rack stocked")
	var LK := load(LOOK) as GDScript
	var x1: float = LK.get("T_X1")
	check(t.push(Vector3(x1 - 0.2, 1.0, 0.0), 0.3).length() > 0.1, "the terminal's back wall solid")
	var d0: Dictionary = (p.get("st")["doors"] as Array)[0]
	var thr: Vector3 = (d0["at"] as Vector3) - (d0["in"] as Vector3) * 0.2 + Vector3(0, 0.3, 0)
	check(t.push(thr, 0.3).length() < 0.05, "through its doorway you walk in")
	var tw: Vector3 = LK.get("TOWER")
	check(t.push(tw + Vector3(LK.get("LOBBY") - 0.2, 1.0, 0.0), 0.3).length() > 0.1, "the tower's lobby walls solid")
	check(t.floor_top(Vector3(tw.x, 0.3, tw.z)) > 0.0, "its lobby's floor walked on")
	check(t.push(tw + Vector3(0, 20.0, 0), 0.3).length() > 0.1, "its shaft solid")
	# Its doors: shut; you at one - open, nothing in the opening; you gone - shut again.
	var w := c.walker
	check(float(d0["k"]) < 0.01, "its doors shut")
	w.global_position = t.to_global((d0["at"] as Vector3) - (d0["in"] as Vector3) * 2.0)
	for i in 40:
		p._doors_step(0.1)
	check(float(d0["k"]) > 0.99, "open as you come")
	var opening := float(d0["w"]) * 0.5 - 0.05
	for lf: Node3D in d0["leaves"]:
		var off := Vector3.UP.cross(d0["in"] as Vector3).dot(lf.position - (d0["at"] as Vector3))
		check(absf(off) - float(d0["lw"]) * 0.5 >= opening - 0.02, "a leaf slid clear of the opening (%.2f m out)" % absf(off))
	w.global_position = t.to_global(Vector3(123.0, 0.5, 0.0))
	for i in 60:
		p._doors_step(0.1)
	check(float(d0["k"]) < 0.01, "shut again after you've gone")
	# By night: its lamps lit, its glows on the ground, real lights at the masts near you.
	TownLamps.test_night = 1.0
	t.set_lit(1.0)
	p._process(1.0)
	check((p.get_node("Pools") as Node3D).visible, "the floodlights' glows on the ground by night")
	var lights: Array = (p.get("st") as Dictionary).get("lights", [])
	check(lights.size() >= 1 and lights.size() <= 3, "a few real floodlights near you (%d)" % lights.size())
	for i in 30:
		p._lights_fade(0.1)
	check(lights.any(func(L): return (L["o"] as OmniLight3D).visible and (L["o"] as OmniLight3D).light_energy > 0.5), "a floodlight lit")
	TownLamps.test_night = 0.0
	t.set_lit(0.0)
	p._process(1.0)
	for i in 40:
		p._lights_fade(0.1)
	check(lights.all(func(L): return not (L["o"] as OmniLight3D).visible), "none by day")
	TownLamps.test_night = -1.0
	# Its people at their posts, talked to.
	for i in 20:
		p._process(1.0)
		await tree.process_frame
	var people: Dictionary = (p.get("st") as Dictionary).get("people", {})
	var whos := {}
	for k in people:
		if is_instance_valid(people[k]):
			whos[str(people[k].get_meta("port_who"))] = people[k]
	for who in ["clerk", "guide", "traveller", "controller", "foreman"]:
		check(whos.has(who), "its %s at a post" % who)
	if whos.has("clerk"):
		var ck: Node3D = whos["clerk"]
		w.global_position = ck.global_position + t.global_basis * Vector3(-3.0, 0, 0)
		var pr: Array = (load(PORT) as GDScript).call("prompt", c)
		check(not pr.is_empty() and str(pr[1]).begins_with("spaceport:"), "the clerk talked to (%s)" % str(pr))
	if whos.has("foreman"):
		check(bool(wh.call("in_office", t.to_local(whos["foreman"].global_position), -0.2)), "the foreman in the warehouse's office")
	c.queue_free()
	await tree.process_frame


## Your ship landed on the city's field: the loaders out of the warehouse; a purchase - three containers' worth -
## carried to it, a container a trip, into its hold.
func test_containers_carried_to_your_landed_ship() -> void:
	var c := await _cosmos()
	var e := _city(c)
	if not check(not e.is_empty(), "a city"):
		c.queue_free()
		return
	var t: CosmosTown = await _at_field(c, e[0], e[1])
	var p := await _port(c, t)
	if not check(p != null, "the spaceport built"):
		c.queue_free()
		return
	check(bool(p.call("ship_on_field")), "your ship on the field")
	p._loaders_step()
	var ld := p.get_node_or_null("Loader") as Node3D
	if not check(ld != null and ld.has_meta("field"), "its loaders out for your ship"):
		c.queue_free()
		return
	await tree.process_frame
	var cr: Array = ld.call("crew")
	check(cr.size() == 3, "a crew of three (%d)" % cr.size())
	for h in cr:
		h.process_mode = Node.PROCESS_MODE_DISABLED
	var wh := p.get_node("Warehouse") as Node3D
	wh.process_mode = Node.PROCESS_MODE_DISABLED
	p.process_mode = Node.PROCESS_MODE_DISABLED
	check(cr.all(func(h): return bool(wh.call("contains", h.position, 1.0))), "they park inside the warehouse")
	var racked := func() -> int: return (wh.get("rack") as Array).filter(func(v): return int(v) == 1 or int(v) == 2).size()
	var r0: int = racked.call()
	var arm: Node = load("res://scripts/world/station/cargo_arm.gd").of(c.ship)
	var held0 := int(arm.call("stocked")) if arm else 0
	var room := int(arm.call("free_slots")) if arm else 3
	var n := mini(3, room)
	check(n >= 1, "room in your hold (%d)" % room)
	ld.call("_watch")
	var per: int = (load(BOX) as GDScript).get("UNITS")
	CosmosGame.data.add_item(str(Galaxy.COMMODITIES[0]), per * n)
	ld.call("_watch")
	var handed := 0
	var last := {}
	for k in int(320.0 / DT):
		for h in cr:
			h.call("step", DT)
			var ph := str(h.get("_phase"))
			if ph != str(last.get(h, "")) and str(last.get(h, "")) == "hand":
				handed += 1
			last[h] = ph
		wh.call("_process", DT)
		if arm:
			arm.process_mode = Node.PROCESS_MODE_DISABLED
			arm.call("step", DT)
		c.ship._process(DT)
		if cr.all(func(h): return not h.call("busy")) and (arm == null or not bool(arm.call("busy"))):
			break
	check_eq(handed, n, "containers across to your ship")
	check_eq(r0 - int(racked.call()), n, "taken from the warehouse's rack")
	if arm:
		check_eq(int(arm.call("stocked")) - held0, n, "in your hold")
	# Lifted off: the loaders go home and away.
	c.ship.state = "fly"
	p._loaders_step()
	await tree.process_frame
	check(p.get_node_or_null("Loader") == null, "your ship gone: its loaders let go")
	CosmosGame.data.remove_item(str(Galaxy.COMMODITIES[0]), per * n)
	c.queue_free()
	await tree.process_frame
