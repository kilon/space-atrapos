@abstract
extends "res://scripts/world/space/cosmos/cw_life.gd"
## Cosmos 9/10 - traffic and space combat; the economy's traders flown here.
## Cosmos is one class in a chain of files, each extending the one before (scripts/world/space/cosmos/):
## cw_base < cw_orbits < cw_frame < cw_foot < cw_ship < cw_caves < cw_talk < cw_life < cw_traffic < cosmos.gd - the class the scene runs. A function may call any in
## its own file or below; one defined higher up but called lower down is declared @abstract at the end of cw_base.

# --- Traffic and space combat (stage 4) ------------------------------------------

func _traffic() -> void:
	npc_ships = npc_ships.filter(func(x): return is_instance_valid(x) and not x.dead)
	var f := focus().global_position
	for x in npc_ships:
		if x.global_position.distance_to(f) > TRAFFIC_GONE and x != target and x.rec_id == "":
			x.queue_free()   # (not the economy's own ships: they're its traders, wherever they are here)
		elif not x.has_meta("design_id") and x != target and x != riding() and x.hire.is_empty() and x.traffic == null \
				and x.global_position.distance_to(f) > 3000.0:
			x.queue_free()   # (made before ships flew designs - live code: out of sight it goes, flown again as one)
	_release_far()
	_sync_traders()   # (docked or on foot too: ships keep coming and going)
	_palace_watch()
	if walker or ship.state != "fly" or docked:
		return
	var count := {"trader": 0, "patrol": 0, "pirate": 0, "invader": 0}
	for x in npc_ships:
		count[x.kind] += 1
	var owner := Galaxy.owner_of(system_id)
	var rng := _life_rng

	# Patrols round the nearest station.
	var near_st: CosmosStation = null
	for st: CosmosStation in stations:
		if st.global_position.distance_to(f) < 25000.0:
			near_st = st
	var pd := _next_designs("patrol", owner, 1) if near_st and count["patrol"] < 2 and owner != "pirates" else []
	if not pd.is_empty():
		var p := CosmosNpcShip.new()
		p.setup("patrol", self, rng.randi(), owner, "", pd[0])
		world.add_child(p)
		p.global_position = near_st.global_position + Vector3(rng.randfn(), rng.randfn() * 0.2, rng.randfn()).normalized() * (near_st.reach + 1500.0)
		p.global_position = CosmosNpcShip.Nav.clear_of(self, p.global_position)
		p.home = near_st
		npc_ships.append(p)
	# Pirates: now and then, more in lawless systems.
	var raid := _next_designs("pirate", "pirates", rng.randi_range(1, 3)) if count["pirate"] == 0 and _pirate_cd <= 0.0 else []
	if not raid.is_empty():
		_pirate_cd = rng.randf_range(60.0, 140.0) / maxf(Galaxy.pirate_level(system_id), 0.2)
		var n := raid.size()
		var dir := Vector3(rng.randfn(), rng.randfn() * 0.3, rng.randfn()).normalized()
		for i in n:
			var pz := CosmosNpcShip.new()
			pz.setup("pirate", self, rng.randi(), "pirates", "", raid[i])
			world.add_child(pz)
			pz.global_position = ship.global_position + dir * 7000.0 + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 300.0
			pz.global_position = CosmosNpcShip.Nav.clear_of(self, pz.global_position)
			pz.look_at(ship.global_position, Vector3.UP)
			npc_ships.append(pz)
		hud.flash("Pirates! %d raider%s closing in" % [n, "s" if n > 1 else ""], 4.0)


## The designs the next `n` ships of kind `k` of `emp` fly (CosmosNpcShip.design_for) - drawn once and kept (a
## meta) till all their hulls are made (their builds started), then given out; [] while they're still being made.
func _next_designs(k: String, emp: String, n: int) -> Array:
	var key := "next_ships_%s_%s" % [k, emp if emp != "" else "independent"]
	var ds: Array = get_meta(key, [])
	if ds.is_empty():
		var dr := RandomNumberGenerator.new()
		dr.seed = _life_rng.randi()
		for i in n:
			ds.append(CosmosNpcShip.design_for(k, emp, dr))
		set_meta(key, ds)
	for d in ds:
		if not CosmosHull.ready_design(str(d)):
			return []
	remove_meta(key)
	return ds


## Where the ship's lasers aim: a targeted ship ahead (led), else the sights' line.
func ship_aim() -> Vector3:
	var fwd := -cam.global_basis.z
	if is_instance_valid(target) and (target is CosmosNpcShip or target is CosmosMonster):
		var t = target
		var to: Vector3 = t.global_position - ship.global_position
		if to.normalized().dot(fwd) > 0.93 and to.length() < 3000.0:
			return t.global_position + (t.velocity - ship.velocity) * (to.length() / CosmosBolt.PULSE_SPEED)
	return cam.global_position + fwd * _aim_range(fwd)


## How far along the sights' line (from the camera, through the reticle's middle) the
## shots should meet: the nearest thing on that line - a ship, a monster, a rock, a world,
## a station - else 2.5 km. Fired from the ship below the line, they cross it there: what's
## in the middle of the reticle is what's hit, near or far.
func _aim_range(fwd: Vector3) -> float:
	var o := cam.global_position
	var best := 2500.0
	for b in bodies():
		if not is_instance_valid(b) or b == ship:
			continue
		var to: Vector3 = (b as Node3D).global_position - o
		var along := to.dot(fwd)
		if along < 30.0:
			continue
		var r: float = maxf(radius_of(b), 8.0)
		var off := (to - fwd * along).length()
		if off < r:
			best = minf(best, maxf(along - sqrt(maxf(r * r - off * off, 0.0)), 30.0))   # (where the line enters it)
	return best


func ship_destroyed(s: CosmosNpcShip) -> void:
	npc_ships.erase(s)
	if target == s:
		target = null
	if law:
		law.ship_destroyed(s)
	if s.rec_id != "":   # (a trader of the economy lost: its record gone, its people with it)
		_flown.erase(s.rec_id)
		People.ship_lost(s.rec_id, "Lost with the %s at %s" % [Galaxy.traders.get(s.rec_id, {}).get("name", "ship"), Galaxy.system(system_id).get("name", "?")])
		Galaxy.traders.erase(s.rec_id)
	if s.kind == "invader":
		pass
	elif s.kind == "pirate" and s.has_meta("fleet_hit") and not s.has_meta("player_hit"):
		hud.flash("The %s's escorts destroyed a raider" % str(s.get_meta("fleet_hit")), 3.0)   # (theirs: no bounty of yours)
	elif s.kind == "pirate":
		var b := 400 + _life_rng.randi_range(0, 400)
		bounty += b
		sandbox.add_bounty(b)   # (a voucher: handed in at a station's harbour office)
		note_event("pirate_killed")
		var msg := "Raider destroyed - a bounty voucher for %d dr: hand it in at a station's harbour office" % b
		var ct: Dictionary = CosmosGame.extra.get("contract", {})
		if not ct.is_empty() and ct.get("system", "") == system_id:
			ct["done"] = int(ct.get("done", 0)) + 1
			if ct["done"] >= int(ct["need"]):
				CosmosGame.data.add_credits(int(ct["reward"]))
				msg = "Contract fulfilled! %d dr paid" % int(ct["reward"])
				CosmosGame.extra.erase("contract")
		hud.flash(msg, 3.0)
	else:
		hud.flash("%s destroyed" % s.label, 3.0)


func trader_arrived(s: CosmosNpcShip) -> void:
	if riding() == s:
		ride_lands(s)   # (you're aboard: it sets you down rather than vanish with you)
		return
	npc_ships.erase(s)
	if s.rec_id != "":
		_flown.erase(s.rec_id)
		Galaxy.traders.get(s.rec_id, {})["live"] = false
	s.queue_free()


# --- The economy's traders, flown here ---------------------------------------------------


## The economy's ships flown near you, at most FLY_CAP: docked at a station within FLY_NEAR of you (on its pads),
## on their way within FLY_NEAR * 1.5; the rest go on in the economy's own reckoning (Galaxy) till you come near.
const FLY_NEAR := 12000.0      # m (2026-12-08: was 30 km - dozens of ships flying their AI out of sight halved the frame rate)
const FLY_CAP := 30
const FLY_GONE := 25000.0       # m: a flown one this far off handed back to the economy


## The economy's ships flown far from you (not yours to ride, not your target): back to the economy's reckoning.
func _release_far() -> void:
	var f := focus().global_position
	for id in _flown.keys():
		var s = _flown[id]
		if not is_instance_valid(s) or s == target or s == riding():
			continue
		if (s as Node3D).global_position.distance_to(f) < FLY_GONE:
			continue
		var r: Dictionary = Galaxy.traders.get(id, {})
		r["live"] = false
		if r.get("state", "") == "travel":
			var ends := leg_nodes(r)
			if not ends.is_empty():
				var a: Vector3 = (ends[0] as Node3D).global_position
				var b: Vector3 = (ends[1] as Node3D).global_position
				r["t"] = clampf(((s as Node3D).global_position - a).dot(b - a) / maxf((b - a).length_squared(), 1.0), 0.0, 0.99)
		(s as CosmosNpcShip)._leave_pad()
		npc_ships.erase(s)
		_flown.erase(id)
		(s as Node).queue_free()


## A Minoan station built by an older look (or the ring's days) rebuilt as its palace - live - when you're well off
## it: not docked at it, no pad of it yours, its port not open. One a tick.
func _palace_watch() -> void:
	var f := focus().global_position
	for st: CosmosStation in stations:
		st.palace_stairs()   # (a palace built before its stairs: made now, on a worker)
		if not st.palace_stale():
			continue
		if dock_station == st and (docked or not dock_pad.is_empty() or not _dock.is_empty()):
			continue
		if hangar and is_instance_valid(hangar) and hangar.station == st:
			continue
		if st.global_position.distance_to(f) < st.reach + 4000.0:
			continue
		st.rebuild()
		for b in _bodies:   # (its clearance: its new reach)
			if b[0] == st:
				b[4] = st.reach + 2500.0
		return


## Every trader of the economy that's in this system now flown as a ship:
## on its way (along its leg, from where it came in to where it's going) or
## down on a station's lift. Each its own record - its route, its people.
func _sync_traders() -> void:
	for id in _flown.keys():
		if not is_instance_valid(_flown[id]) or (_flown[id] as Node).is_queued_for_deletion():
			_flown.erase(id)   # (its ship gone - back to the economy's own reckoning)
			Galaxy.traders.get(id, {})["live"] = false
	var t0 := Time.get_ticks_usec()
	for id in Galaxy.traders:
		var r: Dictionary = Galaxy.traders[id]
		if _flown.has(id) or str(r.get("system", "")) != system_id:
			continue
		if _flown.size() >= FLY_CAP:
			break
		if not _near_enough(r):
			continue
		if Time.get_ticks_usec() - t0 > 2000:
			_traffic_t = 0.9   # (a few a frame: the rest a tenth of a second on - no frame spent building them all)
			break
		var emp := str(r.get("empire", ""))
		var design := str(r.get("type", ""))   # (its class: the ship its record flies - ShipDesigns's, as yours)
		if not ShipDesigns.types().has(design):
			var dr := RandomNumberGenerator.new()
			dr.seed = hash(str(id))
			design = CosmosNpcShip.design_for("trader", emp, dr)
		if not CosmosHull.ready_design(design):
			continue   # (its hull still being made: next time)
		var s := CosmosNpcShip.new()
		s.rec_id = str(id)
		s.setup("trader", self, hash(str(id)), emp, "", design)
		s.label = "%s - the %s" % [s.label, r["name"]]
		world.add_child(s)
		if r["state"] == "docked":
			var st := _station_by_id(str(r["station"]))
			var p: Dictionary = st.free_pad(s.reach * 1.7) if st else {}
			if st == null or p.is_empty():
				s.queue_free()
				continue
			s.park(st, p)
		else:
			var ends := leg_nodes(r)
			if ends.is_empty():
				s.queue_free()
				continue
			var a: Vector3 = (ends[0] as Node3D).global_position
			var b: Vector3 = (ends[1] as Node3D).global_position
			s.global_position = a.lerp(b, clampf(float(r.get("t", 0.0)), 0.02, 0.98)) + Vector3(0, 120.0, 0)
			s.global_position = CosmosNpcShip.Nav.clear_of(self, s.global_position)   # (its line can cross a world)
			s.dest = ends[1]
			s.look_at(b, Vector3.UP)
			if is_exit(ends[0]) and float(r.get("t", 0.0)) < 0.03 and built:
				_hyperdrive().npc_flash(s.global_position, -s.global_basis.z, s.reach)   # (just out of its jump)
		r["live"] = true
		_flown[id] = s
		npc_ships.append(s)


## A trader of this system near enough you to fly: docked at a station within FLY_NEAR (a pad free for it there),
## or on its way within FLY_NEAR * 1.5.
func _near_enough(r: Dictionary) -> bool:
	var f := focus().global_position
	if r["state"] == "docked":
		var st := _station_by_id(str(r["station"]))
		if st == null or st.global_position.distance_to(f) > FLY_NEAR + st.reach:
			return false
		var reach := float(ShipDesigns.hull_of(str(r.get("type", ""))).get("reach", 30.0)) if ShipDesigns.types().has(str(r.get("type", ""))) else 30.0
		return not st.free_pad(reach * 1.7).is_empty()
	var ends := leg_nodes(r)
	if ends.is_empty():
		return false
	var a: Vector3 = (ends[0] as Node3D).global_position
	var b: Vector3 = (ends[1] as Node3D).global_position
	var at := a.lerp(b, clampf(float(r.get("t", 0.0)), 0.0, 1.0))
	if ends[1] is CosmosPlanet and at.distance_to(b) < (ends[1] as CosmosPlanet).radius + 5000.0:
		return false   # (bound for a city's field, already down in its world's air: the field's to fly - port_traffic.gd)
	return at.distance_to(f) < FLY_NEAR * 1.5


func _station_by_id(sid: String) -> CosmosStation:
	for st: CosmosStation in stations:
		if str(st.record.get("id", "")) == sid:
			return st
	return null


## Where a trader's current leg in this system runs: [from, to] - a station or
## the exit it jumped in at, its destination or the exit it jumps out from. [] if unknown.
func leg_nodes(r: Dictionary) -> Array:
	var legs: Array = r.get("legs", [])
	if legs.is_empty():
		return []
	var start: Node3D = exit_to(str(r.get("from_sys", ""))) if str(r.get("from_sys", "")) != "" and str(r.get("from_sys", "")) != system_id else null
	if start == null:
		start = _station_by_id(str(r.get("station", "")))
	var end := leg_end(str(r["id"]))
	return [start, end] if start and end else []


## Where a trader's leg in this system ends: the exit on to its next system, or its destination station - or, bound for
## a city's spaceport (Galaxy.CityPorts), that city's world (its ship flown down to it: port_traffic.gd's steer).
func leg_end(id: String) -> Node3D:
	var r: Dictionary = Galaxy.traders.get(id, {})
	var legs: Array = r.get("legs", [])
	if legs.is_empty():
		return null
	if legs.size() > 1:
		return exit_to(str(legs[1]["system"]))
	var st := _station_by_id(str(r.get("dest", "")))
	if st == null and Galaxy.is_city_port(str(r.get("dest", ""))):
		return (load("res://scripts/world/life/port_traffic.gd") as GDScript).call("planet_of", self, str(r.get("dest", "")))
	return st


## A trader at its exit, its hyperdrive's flash: on in the economy - the next system's leg its own.
func trader_jumped(s: CosmosNpcShip) -> void:
	if riding() == s:
		_ride_through(s)   # (you're aboard: on with it)
		return
	_hyperdrive().npc_flash(s.global_position, -s.global_basis.z, s.reach)
	npc_ships.erase(s)
	_flown.erase(s.rec_id)
	var r: Dictionary = Galaxy.traders.get(s.rec_id, {})
	if not r.is_empty():
		r["live"] = false
		Galaxy.leg_done(s.rec_id)
	s.queue_free()


## Leaving the system: the traders flown here back to the economy, each where it had got to.
func _release_traders() -> void:
	for id in _flown:
		var s = _flown[id]
		var r: Dictionary = Galaxy.traders.get(id, {})
		if r.is_empty():
			continue
		r["live"] = false
		if is_instance_valid(s) and r["state"] == "travel":
			var ends := leg_nodes(r)
			if not ends.is_empty():   # (positions in the world node: the scene's leaving, out of the tree)
				var a: Vector3 = (ends[0] as Node3D).position
				var b: Vector3 = (ends[1] as Node3D).position
				r["t"] = clampf(((s as Node3D).position - a).dot(b - a) / maxf((b - a).length_squared(), 1.0), 0.0, 0.99)
	_flown = {}


## The ship lost: an explosion, and you back by the first station in a whole ship.
func ship_lost() -> void:
	CosmosBoom.at(self, ship.global_position, 14.0)
	if law:
		law.ship_lost()
	hud.flash("Your ship was destroyed - recovered at %s" % (label_of(stations[0]) if not stations.is_empty() else "the star"), 4.0)
	ship.hull = ship.max_hull
	ship.shield = ship.max_shield
	ship.velocity = Vector3.ZERO
	ship.cruise = 0
	for x in npc_ships:
		if x.kind == "pirate":
			x.queue_free()
	npc_ships = npc_ships.filter(func(x): return x.kind != "pirate")
	_place_ship()


## Keeps the other ships out of planets and stations.
func bump_npc(s: Node3D) -> void:
	for pl: CosmosPlanet in planets:
		var d := s.global_position - pl.global_position
		var r := pl.radius + pl.shape.top() + 300.0
		if pl.shape.kind == "gas":   # (a gas giant: down into its safe layer - its floating bases - never the depths)
			r = pl.radius * (1.0 - GasGiants.NPC_DEPTH)
			if s.get("kind") == "pirate" and d.normalized().dot(pl.sun_dir) < 0.0:
				r = pl.radius * (1.0 + GasGiants.HAZE)   # (its night side: no pirate dares its air - Arachne's dark)
		if d.length() < r:
			s.global_position = pl.global_position + d.normalized() * r
	if s is CosmosNpcShip and not (s as CosmosNpcShip).pad.is_empty():
		return   # (setting down on a pad, or lifting off one)
	# Never inside your ship: pushed off it (and it off them).
	if ship and ship.state == "fly" and s != ship:
		var dd := s.global_position - ship.global_position
		var need: float = (s.get("reach") if s.get("reach") != null else 12.0) * 0.8 + ship.hull_r()
		if dd.length() < need and dd.length() > 0.01:
			s.global_position = ship.global_position + dd.normalized() * need
	var r: float = s.get("reach") if s.get("reach") != null else 12.0
	for st: CosmosStation in stations:
		if s.global_position.distance_to(st.global_position) < st.reach + 1500.0:
			s.global_position += st.push_out(s.global_position, r * 0.6)


## A trader's next stop after `from` (another station or planet).
## Where a ship you've stayed aboard goes from station `from`: a hired pilot's
## home world (his town's field), else a world with a town, else another station.
func ride_next(s: CosmosNpcShip, from: Node3D) -> Node3D:
	var home: Variant = s.get_meta("home") if s.has_meta("home") else null
	if is_instance_valid(home) and home is CosmosPlanet and not (home as CosmosPlanet).towns.is_empty():
		return home
	var stops: Array = stations + planets.filter(func(p): return not p.towns.is_empty())
	stops.erase(from)
	return stops[_life_rng.randi() % stops.size()] if not stops.is_empty() else from


## A ship you're aboard come to a world: down on its town's field (a city's if it
## has one), its ramp down for you to walk off - as a hired ride lands. A world
## with no town: on to a station instead.
func ride_lands(s: CosmosNpcShip) -> void:
	var pl := s.dest as CosmosPlanet
	var site: Dictionary = {}
	if pl:
		for t in pl.towns:
			if site.is_empty() or str(t.get("kind", "")) == "city":
				site = t
	if site.is_empty():
		s.dest = ride_next(s, s.dest)
		if s.dest is CosmosPlanet:
			s.dest = stations[0] if not stations.is_empty() else null
		return
	var field: Transform3D = CosmosSandbox.field_of(pl, site)
	s.dest = null
	s._make_gear()
	s.hire = {"state": "in", "t": 0.0, "pl": pl, "field": field, "to": {"pl": pl, "field": field}}
	hud.flash("Coming down on %s's field on %s - walk off down the ramp" % [site.get("name", "the town"), pl.rec.get("name", "")], 4.0)


func trader_next(from: Node3D) -> Node3D:
	var stops: Array = stations + planets.filter(func(p): return p.shape.kind != "gas")
	stops.erase(from)
	return stops[_life_rng.randi() % stops.size()] if not stops.is_empty() else null
