extends RefCounted
## The economy's freighters at a city's spaceport in the 3D game (static; no class name - the live-code rule:
## load("res://scripts/world/life/port_traffic.gd")). The economy (Galaxy.CityPorts - city_ports.gd) says which of its
## traders are down on a city's pads and which are due, on which pad, when; this is the 3D side of it:
##   - The field's pads (CosmosLandingField.tick): a pad a freighter is down on or due at flies that ship - its round
##     (slot_of: CosmosLandingField.slot's fields) from its schedule entry, a function of the galaxy's clock: down since
##     it landed (its trader's "cp_at"), off when its stay's done (the schedule's "leave"); due, it comes down from the
##     sky APPROACH s before its eta, onto the pad the schedule gave it. The other rounds (the town's own shuttles and
##     couriers) fill the pads between: a round that would still be on a pad when a freighter's due there isn't flown
##     (clashes), one already down is called off early (follow) - the freighter, held up, comes down once it's gone.
##     Its design: its trader's own if that's a trader's hull (the smallest with a hold of containers - a little longer
##     than a big pad), else its empire's of that size; on a small pad (a port from before they were a freighter's) a
##     courier's.
##   - Its cargo (town_spaceport.gd's freight crews): the port's hover loaders carry its containers off into the
##     warehouse and its next load out to it - the ship's metas "cargo_plan" ({unload, load}: units - the schedule's,
##     at most MAX_OFF / MAX_ON containers carried in the open: the rest counted in the economy) and "hold_count" (the
##     containers it comes down with); it waits for them before it lifts off (its meta "loading").
##   - A trader flown live in space (Cosmos._flown) bound for a city's field: its leg's end is that world
##     (Cosmos.leg_end); steer flies it there - round the world, never through it - to the point over the city its
##     approach to its pad starts from, and hands it to the field there (hand_over: its economy's leg left with APPROACH
##     s to go, the field's ship flown from that very point).

const APPROACH := 34.0          # (CosmosLandingField.APPROACH)
const LIFT := 26.0              # (CosmosLandingField.LIFT)
const HORIZON := 900.0          # s ahead the field looks at the schedule
const HAND_AT := 400.0          # m from its way in a flown trader's handed to the field
const CLEAR := 5000.0           # m over a world's ground a flown trader keeps going round it
const MAX_OFF := 6              # containers its loaders carry off a ship at the most
const MAX_ON := 6               # ...and onto it
const MAX_CREWS := 3            # freighters' crews at a spaceport at once (the warehouse's ten parking places: yours 3)
const CREW_N := 2               # loaders a freighter's crew
const LOAD_HOLD := 300.0        # s past its stay a ship waits for its loaders at the most


# --- The field's pads (CosmosLandingField.tick) ------------------------------------------------------------------------

## City `t`'s port: its market id ("" - not a city, or its port not known yet).
static func port_of(t: Node) -> String:
	if t == null or not is_instance_valid(t) or str(t.get("site").get("kind", "")) != "city":
		return ""
	var pl = t.get("planet")
	if pl == null or not is_instance_valid(pl):
		return ""
	var pid := str(pl.rec.get("id", ""))
	var id := str(Galaxy.CityPorts.port_id(pid, str(t.get("site").get("name", ""))))
	if id == "" and pl.get("towns") is Array and pl.get("shape") != null:
		Galaxy.CityPorts.know_sites(pl.rec, pl.get("towns"), int(pl.get("shape").get("sea")) == 2)   # (its world not catalogued yet: now)
		id = str(Galaxy.CityPorts.port_id(pid, str(t.get("site").get("name", ""))))
	return id


## Town `t`'s freighters now: {port, pad: {pad id: the first on it (docked, else the next due)}, by: {trader: entry}} -
## {} none (not a city, no port).
static func plan_of(t: Node) -> Dictionary:
	var id := port_of(t)
	if id == "":
		return {}
	var out := {"port": id, "pad": {}, "by": {}}
	for e: Dictionary in Galaxy.CityPorts.schedule(id, HORIZON):
		out["by"][str(e["trader"])] = e
		var k := int(e["pad"])
		if k > 0 and not (out["pad"] as Dictionary).has(k):
			out["pad"][k] = e
	return out


## A freighter's round code (CosmosLandingField.slot's "c": the hires' "pads_taken" - never a clock round's).
static func code_of(tid: String) -> int:
	return -1000 - absi(hash(tid)) % 100000000


## The round freighter `e` (a schedule entry of port `port`) makes on pad `p` (key `key`) of town `t` at `now` - as
## CosmosLandingField.slot's (busy, c, arrive, land, leave, gone, kind, hull, empire, seed, pilot, design) and its own
## (trader, port, ship_name). Held up over the field (a round on its pad called off for it - the town's meta
## "cp_wait"): from the sky from now.
static func slot_of(t: Node, key: String, p: Dictionary, e: Dictionary, now: float, port: String) -> Dictionary:
	var tid := str(e["trader"])
	var r: Dictionary = Galaxy.traders.get(tid, {})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tid)
	var town_emp := str(t.get("site").get("empire", ""))
	var emp := str(e.get("empire", ""))
	if not emp in CosmosLandingField.EMPS:
		emp = town_emp if town_emp in CosmosLandingField.EMPS else "minoa"
	var land := now + float(e["eta"])
	if str(e["state"]) == "docked":
		land = minf(float(r.get("cp_at", now - 60.0)), now)
	var leave := maxf(now + float(e["leave"]), land + 20.0)
	var arrive := land - APPROACH
	var waits: Dictionary = t.get_meta("cp_wait", {})
	if str(waits.get(key, "")) == tid and arrive < now:
		arrive = now   # (held over the field while its pad was cleared: down from now)
		land = now + APPROACH
		leave = maxf(leave, land + 30.0)
	var given: String = People.GIVEN[rng.randi() % People.GIVEN.size()]
	var family: String = People.FAMILY[rng.randi() % People.FAMILY.size()]
	var c := code_of(tid)
	var taken: Dictionary = CosmosGame.extra.get("pads_taken", {})
	var out := {"busy": int(taken.get(key, -999)) != c, "c": c, "arrive": arrive, "land": land, "leave": leave,
		"gone": leave + LIFT, "kind": "freighter", "hull": "trader" if bool(p["big"]) else "fighter", "empire": emp,
		"seed": rng.randi(), "pilot": "%s %s" % [given, family], "trader": tid, "port": port, "ship_name": str(e.get("name", ""))}
	var own := str(e.get("design", ""))
	if bool(p["big"]) and ShipDesigns.types().has(own) and str(ShipDesigns.hull_of(own)["kind"]) == "trader" and not bool(ShipDesigns.hull_of(own)["minoan"]):
		out["design"] = own   # (its own ship: a trader's hull, a hold of containers)
	else:
		CosmosLandingField._fly_design(out, rng)   # (its empire's of that size: a hold's freighter or hauler is far longer than a pad)
	return out


## Would round `s` (one of the town's own) still be on its pad when freighter `e` comes down on it?
static func clashes(e: Dictionary, s: Dictionary, now: float) -> bool:
	if e.is_empty():
		return false
	return now + float(e["eta"]) < float(s["gone"]) + 10.0


## Is trader `tid` flown on one of the field's pads already (another pad than the schedule's now)?
static func flying(lf: Node, tid: String) -> bool:
	for k in lf.get("live"):
		if str(((lf.get("live")[k] as Dictionary).get("slot", {}) as Dictionary).get("trader", "")) == tid:
			return true
	return false


## (Each tick) Pad `key`'s ship `r` (CosmosLandingField.live's), its pad's freighter `e` ({} none): a freighter's stay
## as its trader's (on longer while the economy has it docked; off once it's left - or gone); one of the town's own,
## down on a pad a freighter's due at, called off (and the freighter held over the field till it's off).
static func follow(t: Node, key: String, r: Dictionary, cp: Dictionary, e: Dictionary, now: float) -> void:
	var sl: Dictionary = r["slot"]
	if not sl.has("trader"):
		if not e.is_empty() and str(r["state"]) == "down" and clashes(e, sl, now):
			sl["leave"] = minf(float(sl["leave"]), now)
			var w: Dictionary = t.get_meta("cp_wait", {})
			w[key] = str(e["trader"])
			t.set_meta("cp_wait", w)
		return
	var w: Dictionary = t.get_meta("cp_wait", {})
	if w.has(key):
		w.erase(key)
	var me: Dictionary = (cp.get("by", {}) as Dictionary).get(str(sl["trader"]), {})
	if str(r["state"]) != "down":
		return
	if me.is_empty():
		sl["leave"] = minf(float(sl["leave"]), now)   # (its trader's gone from the field - lifted off in the economy, or lost)
	elif str(me["state"]) == "docked":
		sl["leave"] = now + maxf(float(me["leave"]), 0.0)
	sl["gone"] = float(sl["leave"]) + LIFT


## A freighter's ship just put on the field (CosmosLandingField._launch): its name and calling, its hold's containers.
static func launched(r: Dictionary) -> void:
	var sl: Dictionary = r["slot"]
	var sh: Node3D = r["ship"]
	if not sl.has("trader") or sh == null:
		return
	var short := str(Galaxy.EMPIRES.get(str(sl["empire"]), {}).get("short", "Independent"))
	var nm := str(sl.get("ship_name", ""))
	sh.set("label", "%s freighter%s - %s" % [short, (" " + nm) if nm != "" else "", sl["pilot"]])
	sh.set_meta("cp_trader", str(sl["trader"]))
	var e: Dictionary = {}
	for x: Dictionary in Galaxy.CityPorts.schedule(str(sl["port"]), HORIZON):
		if str(x["trader"]) == str(sl["trader"]):
			e = x
	sh.set_meta("hold_count", mini(int(e.get("containers_in", 0)), MAX_OFF))


## (Each frame, a pad's ship down on it) Its loaders still at work (their meta "loading", set each frame they are):
## it waits - LOAD_HOLD s past its stay at the most.
static func loading(r: Dictionary, s: Node) -> bool:
	if bool(s.get_meta("loading", false)):
		s.set_meta("loading", false)
		r["loading_t"] = Galaxy.time
	return Galaxy.time - float(r.get("loading_t", -INF)) < 0.6 and Galaxy.time < float((r["slot"] as Dictionary)["leave"]) + LOAD_HOLD


# --- Its loaders (town_spaceport.gd) -----------------------------------------------------------------------------------

## The freighters down on town `t`'s pads its loaders serve now: {pad id: ship} (MAX_CREWS at most, the lowest pads) -
## each with its "cargo_plan" (its trader's, docked: what it sold carried off, its next load on - capped).
static func crews_wanted(c: Node, t: Node) -> Dictionary:
	var lf: Node = c.get_node_or_null("LandingField") if c != null and is_instance_valid(c) else null
	if lf == null:
		return {}
	var live: Dictionary = lf.get("live")
	var pads: Array = []
	for key in live:
		var r: Dictionary = live[key]
		if r.get("town") != t or not (r.get("slot", {}) as Dictionary).has("trader") or not str(r.get("state", "")) in ["down", "call"]:
			continue
		var s = r.get("ship")
		if s == null or not is_instance_valid(s) or not bool((s as Node).get_meta("field_down", false)):
			continue
		if not (s as Node).has_meta("cargo_plan"):
			var plan := plan_for(str(r["slot"]["trader"]))
			if plan.is_empty():
				continue   # (its trader not docked in the economy yet - or gone)
			(s as Node).set_meta("cargo_plan", plan)
		pads.append([int(r["pad"]["id"]), s])
	pads.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	var out := {}
	for p in pads.slice(0, MAX_CREWS):
		out[int(p[0])] = p[1]
	return out


## Trader `tid`'s manifest for the loaders: {unload: {good: units}, load: {good: units}} - its containers' worth, at
## most MAX_OFF / MAX_ON containers each way (the economy has the rest); {} not docked at a city's field.
static func plan_for(tid: String) -> Dictionary:
	var plan: Dictionary = Galaxy.CityPorts.plan_now(tid)
	if plan.is_empty():
		return {}
	return {"unload": cap(plan.get("unload", {}), MAX_OFF), "load": cap(plan.get("load", {}), MAX_ON)}


## Goods `m` ({good: units}) in whole containers (CityPorts.UNITS each), `most` containers at the most.
static func cap(m: Dictionary, most: int) -> Dictionary:
	var out := {}
	var n := 0
	var keys := m.keys()
	keys.sort()
	for g in keys:
		var k := mini(Galaxy.CityPorts.containers(int(m[g])), most - n)
		if k <= 0:
			continue
		out[g] = k * int(Galaxy.CityPorts.UNITS)
		n += k
	return out


# --- A flown trader bound for a city's field (CosmosNpcShip, its dest the city's world) --------------------------------

## The city's site on world `pl` for port `p` (by its name; else its index).
static func site_of(pl: Node, p: Dictionary) -> Dictionary:
	var towns: Array = pl.get("towns")
	for s: Dictionary in towns:
		if str(s.get("kind", "")) == "city" and str(s.get("name", "")) == str(p.get("city", "")):
			return s
	var i := int(p.get("index", -1))
	return towns[i] if i >= 0 and i < towns.size() and str(towns[i].get("kind", "")) == "city" else {}


## The world of this system port `id` is on (a CosmosPlanet of Cosmos `c`) - null if none here.
static func planet_of(c: Node, id: String) -> Node3D:
	var p: Dictionary = Galaxy.CityPorts.port(id)
	if p.is_empty() or str(p.get("system", "")) != str(c.get("system_id")):
		return null
	for pl in c.get("planets"):
		if is_instance_valid(pl) and str(pl.rec.get("id", "")) == str(p["planet"]):
			return pl
	return null


## Where a ship's way down to pad `pad` of city `site` on `pl` starts (the world's frame): CosmosLandingField.fly's
## "in" - 1500 m over its pad, 2600 m out past the town's far side.
static func way_in(pl: Node3D, site: Dictionary, pad: int) -> Vector3:
	var pads: Array = CosmosLandingField.pads_of(site)
	var txf: Transform3D = pl.global_transform * CosmosTown.frame(site, float(pl.get("radius")))
	if pads.is_empty():
		return txf * Vector3(0, 1500.0, 0)
	var p: Dictionary = pads[clampi(pad - 1, 0, pads.size() - 1)]
	var deck := txf * CosmosLandingField.pad_frame(p)
	return deck.origin + deck.basis.y.normalized() * 1500.0 + txf.basis.x.normalized() * 2600.0


## (CosmosNpcShip, each frame) Trader ship `s` (the economy's, flown) bound for a city's field on its dest's world: on
## to its way in - round the world, CLEAR m over its ground, never through it - and there handed to the field. False:
## not one of those (its own flight goes on).
static func steer(s: Node3D, delta: float) -> bool:
	var c: Node = s.get("cosmos")
	var pl := s.get("dest") as Node3D
	var tid := str(s.get("rec_id"))
	var r: Dictionary = Galaxy.traders.get(tid, {})
	if c == null or pl == null or r.is_empty() or (r.get("legs", []) as Array).size() > 1:
		return false
	var p: Dictionary = Galaxy.CityPorts.port(str(r.get("dest", "")))
	if p.is_empty() or str(p.get("planet", "")) != str(pl.get("rec").get("id", "")):
		return false
	var site := site_of(pl, p)
	if site.is_empty():
		return false
	var pad := int(s.get_meta("cp_pad", 0))
	if pad <= 0:
		pad = 1
		for e: Dictionary in Galaxy.CityPorts.schedule(str(p["id"]), 100000.0):
			if str(e["trader"]) == tid and int(e["pad"]) > 0:
				pad = int(e["pad"])
		s.set_meta("cp_pad", pad)
		r["cp_pad_want"] = pad   # (the schedule keeps it there: the field's ship comes down on it)
	var to := way_in(pl, site, pad)
	var at := s.global_position
	var ctr := pl.global_position
	var rad := float(pl.get("radius"))
	var goal := to
	if _through(at, to, ctr, rad + 600.0):   # (the world between: over its ground first, round toward the city)
		var a := (at - ctr).normalized()
		var b := (to - ctr).normalized()
		var mid := a + b
		mid = mid.normalized() if mid.length() > 0.2 else a.cross(b).cross(a).normalized()
		goal = ctr + (a.slerp(mid, 0.5) if a.dot(b) < 0.0 else mid) * (rad + CLEAR)
	if at.distance_to(to) < HAND_AT:
		hand_over(c, s, pad)
		return true
	var go := goal - at
	var spd := clampf(go.length() * 0.4, float(s.get("speed_max")), 30000.0)
	s.call("_turn_and_fly", go.normalized(), spd, delta)
	c.call("bump_npc", s)
	return true


## Does the way from `a` to `b` pass within `r` of `c`?
static func _through(a: Vector3, b: Vector3, c: Vector3, r: float) -> bool:
	var ab := b - a
	var k := clampf((c - a).dot(ab) / maxf(ab.length_squared(), 1.0), 0.0, 1.0)
	return (a + ab * k).distance_to(c) < r


## Flown trader `s` at its way in: back to the economy's reckoning with APPROACH s of its leg to go (its pad the one it
## came for: "cp_pad_want"), its ship let go - the field's flies it down from here (asked now: no frame without it).
static func hand_over(c: Node, s: Node3D, pad: int) -> void:
	var tid := str(s.get("rec_id"))
	var r: Dictionary = Galaxy.traders.get(tid, {})
	if not r.is_empty():
		r["live"] = false
		r["cp_pad_want"] = pad
		var legs: Array = r.get("legs", [])
		if not legs.is_empty():
			var leg: Dictionary = legs[0]
			var length := maxf(Vector2(leg["from"][0], leg["from"][1]).distance_to(Vector2(leg["to"][0], leg["to"][1])) + float(leg.get("pad", 0.0)), 1.0)
			r["t"] = clampf(1.0 - APPROACH * Galaxy.TRADER_SPEED / length, 0.0, 0.999)   # (its flight was its own: the economy's t stood still)
		Galaxy.CityPorts.index_dirty()
	(c.get("npc_ships") as Array).erase(s)
	(c.get("_flown") as Dictionary).erase(tid)
	s.queue_free()
	var lf: Node = c.get_node_or_null("LandingField")
	if lf != null and lf.has_method("tick"):
		lf.call("tick")
