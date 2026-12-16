@abstract
extends "res://scripts/world/space/cosmos/cw_frame.gd"
## Cosmos 4/10 - landing and on foot; landed ships' hulls made solid.
## Cosmos is one class in a chain of files, each extending the one before (scripts/world/space/cosmos/):
## cw_base < cw_orbits < cw_frame < cw_foot < cw_ship < cw_caves < cw_talk < cw_life < cw_traffic < cosmos.gd - the class the scene runs. A function may call any in
## its own file or below; one defined higher up but called lower down is declared @abstract at the end of cw_base.

# --- Landing, on foot (stage 2) ------------------------------------------------

## The planet (or moon) nearest `p` - its ground's distance - or null.
func nearest_planet(p: Vector3) -> CosmosPlanet:
	var best: CosmosPlanet = null
	var bd := INF
	for pl: CosmosPlanet in planets:
		var d := pl.global_position.distance_to(p) - pl.radius
		if d < bd:
			bd = d
			best = pl
	return best


## The planet the ship is low over, or null.
func planet_below(p: Vector3, within := 400.0) -> CosmosPlanet:
	var got: CosmosPlanet = null   # (the nearest of them: a moon within reach too isn't the one you're over)
	var best := within
	for pl: CosmosPlanet in planets:
		if pl.shape.kind == "gas":
			continue
		var local := pl.to_local(p)
		var r := local.length() - pl.radius
		if r - pl.shape.top() > best:
			continue   # (well above its highest ground: no need to sample it)
		var over := r - pl.ground_at(local)
		if over < best:
			best = over
			got = pl
	return got


## Whether the ship can set down here: "" if it can, else why not.
func landing_check() -> String:
	if ship.state != "fly":
		return "not flying"
	var pl := planet_below(ship.global_position, 160.0)
	if pl == null:
		return "too high: come within 160 m of the ground"
	if ship.speed() > 80.0:
		return "too fast: slow under 80 m/s"
	return "" if not land_spot(pl).is_empty() else _spot_why(pl, (ship.global_position - pl.global_position).normalized(), _ship_fwd(pl))


## The ground a ship sets down on at `u`: the land, or an ice sheet over a sea.
static func set_down_h(pl: CosmosPlanet, u: Vector3) -> float:
	var h := pl.shape.height(u)
	return maxf(h, 0.0) if pl.shape.sea == 2 else h


func _ship_fwd(pl: CosmosPlanet) -> Vector3:
	var u := (ship.global_position - pl.global_position).normalized()
	var f := -ship.global_basis.z
	f = (f - u * f.dot(u))
	return f.normalized() if f.length() > 0.1 else u.cross(Vector3.RIGHT if absf(u.x) < 0.9 else Vector3.UP).normalized()


## Why the ship can't set down at `u` facing `fwd` ("" if it can): water,
## lava, ground too steep under its hull, too uneven under its tail for the
## ramp, trees or boulders.
func _spot_why(pl: CosmosPlanet, u: Vector3, fwd: Vector3) -> String:
	var h := set_down_h(pl, pl.dir_local(u))   # (`u`, `fwd`: the world's; its ground asked in its own frame)
	if CosmosRoads.bridge_near(pl, pl.dir_local(u) * pl.radius, 14.0):
		return "a bridge below - land beside it"
	if pl.shape.sea == 1 and h < 0.6:
		return "water below - find dry land"
	if pl.shape.sea == 3 and h < 0.6:
		return "lava below"
	# Level enough under its hull (the legs' reach: 10 m round its middle).
	var t1 := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
	var t2 := u.cross(t1)
	var lo := h
	var hi := h
	for o in [t1, -t1, t2, -t2]:
		var hh := set_down_h(pl, pl.dir_local((u * pl.radius + o * 10.0).normalized()))
		lo = minf(lo, hh)
		hi = maxf(hi, hh)
	if hi - lo > 3.5:
		return "too steep here"
	var f := (fwd - u * fwd.dot(u)).normalized()
	var test_spot := Transform3D(Basis.looking_at(f, u), pl.global_position + u * (pl.radius + h + ship.gear_h()))
	var ry := ramp_ground(pl, test_spot)
	if ry < -ship.gear_h() - 2.6 or ry > float(ship.ramp_geom()[1]) - 0.25:
		return "the ground under the tail is too uneven for the ramp"
	for rk in pl.rocks_near(pl.dir_local(u) * pl.radius, 24.0):
		if float(rk[2]) > 1.0:
			return "trees or boulders in the way"
	return ""


func land_spot(pl: CosmosPlanet) -> Dictionary:
	var now := Time.get_ticks_msec()
	if not _land_cache.is_empty() and _land_cache["pl"] == pl and now - int(_land_cache["t"]) < 300 \
			and (_land_cache["at"] as Vector3).distance_to(pl.to_local(ship.global_position)) < 6.0:
		return {"spot": pl.global_transform * _land_cache["out"]["spot"]} if _land_cache["out"].has("spot") else {}   # (kept in its own frame: it's turned since)
	var local := pl.to_local(ship.global_position)
	var u := (ship.global_position - pl.global_position).normalized()
	var fwd := _ship_fwd(pl)
	var out := {}
	if _spot_why(pl, u, fwd) == "":
		out = {"spot": _spot_at(pl, u, fwd)}
	else:
		var e := fwd
		for ring in [15.0, 30.0, 50.0, 75.0, 110.0, 150.0]:
			for k in 12:
				var d: Vector3 = (u * pl.radius + e.rotated(u, TAU * k / 12.0) * ring).normalized()
				for f in [fwd, -fwd]:
					if _spot_why(pl, d, f) == "":
						out = {"spot": _spot_at(pl, d, f)}
						break
				if not out.is_empty():
					break
			if not out.is_empty():
				break
	_land_cache = {"pl": pl, "t": now, "at": local, "out": {"spot": pl.global_transform.affine_inverse() * out["spot"]} if out.has("spot") else {}}
	return out


func _spot_at(pl: CosmosPlanet, u: Vector3, fwd: Vector3) -> Transform3D:
	var f := (fwd - u * fwd.dot(u)).normalized()
	return Transform3D(Basis.looking_at(f, u), pl.global_position + u * (pl.radius + set_down_h(pl, pl.dir_local(u)) + ship.gear_h()))


## Where the ramp's foot meets the ground, for a ship set down at `spot`
## (ship-space height: the ramp's slope found by a few rounds - where it
## lands depends on how far it drops).
func ramp_ground(pl: CosmosPlanet, spot: Transform3D) -> float:
	var y := -ship.gear_h()
	var inv := spot.affine_inverse()
	var rg := ship.ramp_geom()   # (its hinge's z, the deck there, its length: your design's)
	for i in 4:
		var drop := float(rg[1]) - y
		var z := float(rg[0]) + sqrt(maxf(pow(float(rg[2]), 2.0) - drop * drop, 1.0))
		var w := spot * Vector3(0, y, z)
		var d := (w - pl.global_position).normalized()
		y = (inv * (pl.global_position + d * (pl.radius + pl.shape.surface(pl.dir_local(d))))).y
	return y


## Sets the ship down on the ground under it (L), level with the ground.
func land() -> bool:
	var why := landing_check()
	if why != "":
		hud.flash("Can't land: " + why)
		return false
	var pl := planet_below(ship.global_position, 160.0)
	var spot: Transform3D = land_spot(pl)["spot"]   # (under the ship, or the nearest good ground)
	ship.land_at(spot)
	ship.interior.ramp_end_y = ramp_ground(pl, spot)
	hud.flash("Landing on %s" % pl.rec.get("name", ""))
	return true


## Up from the pilot's seat (E): you on your feet in the cockpit - landed,
## docked or in flight (the ship flies on as it was: its deck carries you).
## Out you go down the ramp (lowered when landed).
func get_out() -> void:
	if walker or not ship.interior:
		return
	walker = CosmosWalker.new()
	walker.cosmos = self
	walker.planet = planet_below(ship.global_position, 300.0)
	world.add_child(walker)
	walker.global_position = ship.interior.to_global(ship.seat_point() + Vector3(0, 0, 1.6))
	walker.set_deck(ship.interior)
	walker.heading = ship.global_basis.z
	walker.facing = ship.global_basis.z
	cam.walker = walker
	_gauge_on_walker(true)
	ship.control = false
	ship.trigger = false
	ship.stick = Vector2.ZERO
	ship.roll = 0.0
	ship.interior.stack_cargo(_cargo_units())
	if ship.state == "landed":
		hud.flash("Up from the seat - the ramp's down at the back of the hold" if not docked else "Up from the seat - down the ramp into the hangar")
	else:
		hud.flash("Up from the seat - the ship flies on. Click at the seat: back to the controls")


## Straight out of the ship and down its ramp (the door and ramp opened at
## once): you standing just off the ramp's foot (tests, shots, the tour).
func disembark() -> void:
	if walker == null:
		get_out()
	var inside := ship.interior
	inside.set_ramp(true)
	inside.door_t = 1.0
	inside.ramp_t = 1.0
	inside._process(0.0)
	var foot: Vector3 = inside.ramp_foot() + Vector3(0, 0, 1.2)
	walker.global_position = inside.to_global(foot)
	if docked and hangar:
		walker.set_deck(hangar)
	else:
		walker.planet = planet_below(walker.global_position, 80.0)
		walker.set_deck(null)
		var l := walker.planet.to_local(walker.global_position)
		walker.global_position = walker.planet.to_global(l.normalized() * (walker.planet.radius + walker.floor_at(l) + 0.05))


## Back aboard and in the pilot's seat at once (tests, shots, the tour).
func embark() -> bool:
	if walker == null:
		return false
	walker.global_position = ship.interior.to_global(ship.seat_point() + Vector3(0, 0, 0.5))
	walker.set_deck(ship.interior)
	return board()


func _cargo_units() -> int:
	var n := 0
	for c in Galaxy.COMMODITIES:
		n += CosmosGame.data.count(c)
	return n


## Back at the controls (E at the pilot's seat).
func board() -> bool:
	if walker == null:
		return false
	if walker.deck != ship.interior or not ship.interior.at_seat(ship.interior.to_local(walker.global_position)):
		hud.flash("The pilot's seat is in the cockpit, at the nose" if walker.deck == ship.interior else "Board up the ramp, under the ship's tail")
		return false
	walker.queue_free()
	walker = null
	_gauge_on_walker(false)
	cam.to_ship()
	ship.control = true
	note_event("at_controls")
	_shift_origin(true)
	hud.flash("At the controls" + (" - L or Space: %s" % ("undock" if docked else "take off") if ship.state == "landed" else ""))
	return true


## Walking in and out by the ramp: off its foot onto the ground (or the
## hangar's deck), and onto it from there.
func _ramp_crossing() -> void:
	if walker == null or not ship.interior:
		return
	var inside := ship.interior
	var l := inside.to_local(walker.global_position)
	# (its cargo hatch open: in and out through it too - at its threshold, the way you're going)
	var hs := ship.to_local(walker.global_position)
	var outward := walker.velocity.dot(ship.global_basis.x)
	if walker.deck == inside and outward > 0.2 and load(HATCH).walked_out(ship, hs):
		if docked and hangar:
			walker.set_deck(hangar)
		else:
			walker.planet = planet_below(walker.global_position, 50.0)
			walker.set_deck(null)
		return
	if walker.deck != inside and outward < -0.2 and load(HATCH).walked_in(ship, hs):
		walker.set_deck(inside)
		inside.stack_cargo(_cargo_units())
		return
	# (which way you're going decides it: off the ramp walking away, onto it walking in)
	var aft := walker.velocity.dot(ship.global_basis.z)
	if walker.deck == inside:
		if inside.ramp_down and l.z > inside.foot_z() - 0.2 and aft > 0.2:
			if docked and hangar:
				walker.set_deck(hangar)
			else:
				walker.planet = planet_below(walker.global_position, 50.0)
				walker.set_deck(null)
	elif inside.ramp_down and aft < -0.2 and absf(l.x) < float(inside.ramp_half_w()) and l.z > inside.foot_z() - 0.9 and l.z < inside.foot_z() + 0.5 and absf(l.y - inside.ramp_end_y) < 0.8:
		walker.set_deck(inside)
		inside.stack_cargo(_cargo_units())
	elif inside.ramp_down and absf(l.x) < float(inside.ramp_half_w()) - 0.05 and l.z < inside.foot_z() and inside.on_ramp(Vector3(0.0, l.y, l.z)) \
			and walker.velocity.dot(walker.up()) <= 0.5 and l.y > float(inside.floor_y(Vector3(0.0, l.y, l.z))) - 0.45 \
			and l.y < float(inside.floor_y(Vector3(0.0, l.y, l.z))) + 0.6:
		walker.set_deck(inside)   # (onto it from its side: stepped up where it's low, jumped onto where it's high)
		inside.stack_cargo(_cargo_units())


## (CosmosWalker) Off a ramp over its side edge - no rail there: down onto the world's ground (or the port's floor).
func off_ramp_side(w: CosmosWalker) -> void:
	var pl := planet_below(w.global_position, 60.0)
	if pl:
		w.planet = pl
		w.set_deck(null)
	elif hangar and is_instance_valid(hangar) and w.deck != hangar:
		w.set_deck(hangar)


## Up a trader's ramp into its insides (CosmosNpcInterior) from the port's
## floor, and down it again - and aboard it wherever it goes: off its pad, across
## the system, through the gates; the port under whatever pad it goes down on
## opened for you to walk out into. Your ship stays where you left it.
func _npc_boarding() -> void:
	if walker == null:
		return
	if typeof(walker.deck) == TYPE_OBJECT and not is_instance_valid(walker.deck):   # (the deck under you gone - never left standing on nothing)
		walker.seat = {}
		passenger_view(false)
		_lost_aboard()
		return
	if _passenger and (walker.seat.is_empty() or not walker.deck is CosmosNpcInterior):
		passenger_view(false)   # (up from the seat: your own eyes again)
	if walker.deck is CosmosNpcInterior and walker.deck != ship.interior:   # (a trader's - your own ship's, a fitted hull's: _ramp_crossing)
		var inn := walker.deck as CosmosNpcInterior
		if not is_instance_valid(inn) or not is_instance_valid(inn.ship) or inn.ship.dead:
			passenger_view(false)
			_lost_aboard()
			return
		var s: CosmosNpcShip = inn.ship
		if s._pad_phase == 3 and s.dest is CosmosStation and not s.pad.is_empty():
			var p := int(s.pad.get("platform", 0))
			if hangar == null or not is_instance_valid(hangar) or hangar.station != s.dest or hangar.platform != p:
				_open_port(s.dest, s.pad)   # (going down into a port: it's there to walk out into)
		var l := inn.to_local(walker.global_position)
		if walker.velocity.dot(s.global_basis.x) > 0.2 and load(HATCH).walked_out(s, s.to_local(walker.global_position)):   # (out through its open cargo hatch, onto its stair)
			if s.hire_open() or _field_open(s):
				var gpl: CosmosPlanet = s.hire["pl"] if s.hire_open() else planet_below(walker.global_position, 50.0)
				if gpl:
					walker.set_deck(null)
					walker.planet = gpl
					hud.flash("Out through the cargo hatch onto %s" % gpl.rec.get("name", ""))
				return
			if s._pad_phase == 3 and hangar and is_instance_valid(hangar) and hangar.station == s.dest:
				walker.set_deck(hangar)
				hud.flash("Out through the cargo hatch into the port of %s" % label_of(hangar.station))
			return
		if (s.hire_open() or _field_open(s)) and l.z > inn.foot.z - 0.3 and walker.velocity.dot(inn.global_basis.z) > 0.2:   # (a hired ride, a town's field's ship, down on its pad: off onto the ground)
			var hpl: CosmosPlanet = s.hire["pl"] if s.hire_open() else planet_below(walker.global_position, 50.0)
			if hpl:
				walker.set_deck(null)
				walker.planet = hpl
				hud.flash("Down the ramp onto %s" % hpl.rec.get("name", ""))
				if s.hire_open():
					note_event("ride_done" if s.hire_state() == "landed" else "ride_left")
				return
		if s._ramp_k > 0.99 and s._pad_phase == 3 and hangar and is_instance_valid(hangar) and hangar.station == s.dest \
				and l.z > inn.foot.z - 0.3 and walker.velocity.dot(inn.global_basis.z) > 0.2:
			walker.set_deck(hangar)
			hud.flash("Down the ramp into the port of %s" % label_of(hangar.station))
		return
	if walker.deck == null and walker.planet:   # (on a world's ground: a hired ride down on its field, a town's pad's ship - their ramps down)
		for x in npc_ships:
			if not is_instance_valid(x) or not (x.hire_open() or _field_open(x)) or walker.global_position.distance_to(x.global_position) > x.reach * 2.5 + 20.0:
				continue
			var inn: CosmosNpcInterior = x.make_interior()
			if inn == null or not inn.ok:
				continue
			if _hatch_in(x):
				walker.set_deck(inn)
				hud.flash("In through the cargo hatch of the %s" % str(x.label).get_slice(" - ", 0))
				return
			if _steps_aboard(inn, x):
				walker.set_deck(inn)
				if x.hire_open():
					hud.flash("Up the ramp of the local pilot's ship - it lifts off once you're in and he's at the controls")
					note_event("ride_boarded")
				else:
					hud.flash("Up the ramp of the %s" % str(x.label).get_slice(" - ", 0))
				return
		return
	if hangar == null or not is_instance_valid(hangar) or walker.deck != hangar:
		return
	for x in npc_ships:
		if not is_instance_valid(x) or x._pad_phase != 3 or (x._ramp_k < 0.99 and float(x.get_meta("cargo_k", 0.0)) < 0.999) or x.dest != hangar.station or int(x.pad.get("platform", -1)) != hangar.platform:
			continue   # (its ramp down - or its cargo hatch open)
		if walker.global_position.distance_to(x.global_position) > x.reach * 2.5 + 20.0:
			continue
		var inn: CosmosNpcInterior = x.make_interior()   # (near it: its insides made, on a worker)
		if inn == null or not inn.ok:
			continue
		if _hatch_in(x):
			walker.set_deck(inn)
			var rh: Dictionary = Galaxy.traders.get(str(x.rec_id), {})
			hud.flash("In through the cargo hatch of the %s - aboard, it takes you where it goes" % rh.get("name", "trader"))
			return
		if x._ramp_k >= 0.99 and _steps_aboard(inn, x):
			walker.set_deck(inn)
			var r: Dictionary = Galaxy.traders.get(str(x.rec_id), {})
			hud.flash("Up the ramp of the %s - aboard, it takes you where it goes" % r.get("name", "trader"))
			return


## In through `x`'s open cargo hatch from its stair and sill: in its passage past the skin, walking in.
func _hatch_in(x: CosmosNpcShip) -> bool:
	return walker.velocity.dot(x.global_basis.x) < -0.2 and load(HATCH).walked_in(x, x.to_local(walker.global_position))


## A town's landing pad's ship (CosmosLandingField), down on its pad with its ramp down: walked into.
func _field_open(x: CosmosNpcShip) -> bool:
	return x.traffic != null and x.hire.is_empty() and x._ramp_k > 0.99


## Onto a ship's ramp from the ground or a port's floor: over it and no lower than a
## step under its top face - walking up at its foot, or standing on it once a little way up.
func _steps_aboard(inn: CosmosNpcInterior, x: CosmosNpcShip) -> bool:
	var l := inn.to_local(walker.global_position)
	if not inn.steps_on(l):
		return false
	return walker.velocity.dot(x.global_basis.z) < -0.2 or l.z < inn.foot.z - 0.6   # (not on the way off it)


## Off a ship, its ramp and legs are solid: the ramp's sides where it stands higher
## than a step (stepped onto where it's low: _npc_boarding), each leg's foot.
func _npc_bumps(w: CosmosWalker) -> void:
	for x0 in npc_ships:
		if not is_instance_valid(x0):
			continue   # (one gone this frame: not typed till it's known to be there)
		var x: CosmosNpcShip = x0
		if x._gear.is_empty() or w.global_position.distance_to(x.global_position) > x.reach * 2.5 + 20.0:
			continue
		if x._gear_k > 0.5:
			for g in x._gear:
				var foot: Node3D = g[2]
				var d := w.global_position - foot.global_position
				d -= x.global_basis.y * d.dot(x.global_basis.y)
				var need := foot.scale.x * 0.5 + CosmosWalker.BODY_R
				if d.length() < need and d.length() > 0.01:
					w.global_position += d.normalized() * (need - d.length())
		var inn: CosmosNpcInterior = x.interior
		if inn == null or not inn.ok or x._ramp_k < 0.3:
			continue
		var l := inn.to_local(w.global_position)
		var hw := inn.ramp_hw + CosmosWalker.BODY_R
		if absf(l.x) >= hw or l.z < inn.z_aft - 0.5 or l.z > inn.foot.z + 0.3:
			continue
		var f := inn.floor_y(Vector3(0, inn.sill, clampf(l.z, inn.z_aft, inn.foot.z)))
		if l.y > f - 0.7 or l.y + 1.9 < f - 0.25:
			continue   # (on it, about to step on - or under its high end, the head clear of its underside)
		l.x = hw * (1.0 if l.x >= 0.0 else -1.0)   # (out to its nearer side)
		w.global_position = inn.to_global(l)


# --- Landed ships' hulls: solid (CosmosHullGrid) ---------------------------------------------


const HATCH := "res://scripts/world/models/cargo_hatch.gd"   # (a ship's cargo hatch: its leaves, its stair, its passage)


## A ship's open cargo hatch's way through its hull's solid for someone at `l` (ship space) near it - AABB() none.
func _hatch_way(x: Node3D, l: Vector3) -> AABB:
	if not x.has_method("cargo_door") or float(x.get_meta("cargo_k", 0.0)) < 0.999:
		return AABB()
	return load(HATCH).way(x, l)


## The landed ships within HULL_NEAR of the walker whose hulls are in (and their grids
## started within HULL_MAKE) - not one you're aboard. Gone over five times a second.
func _hulls_near(w: CosmosWalker) -> Array:
	var now := Time.get_ticks_msec()
	if now - _hulls_at < 200:
		return _hulls
	_hulls_at = now
	_hulls = []
	var at := w.global_position
	var aboard: Node = w.deck if is_instance_valid(w.deck) else null
	for x0 in npc_ships:
		if not is_instance_valid(x0):
			continue
		var x: CosmosNpcShip = x0
		if x._gear.is_empty() or (aboard != null and aboard == x.interior):
			continue   # (in flight - or you're in it)
		var d := at.distance_to(x.global_position) - x.reach
		if d > HULL_MAKE:
			continue
		var g := CosmosHullGrid.of(x)
		if g != null and d < HULL_NEAR:
			_hulls.append([x, g])
	if ship and ship.visible and not ship_elsewhere and ship.state != "fly" and (aboard == null or aboard != ship.interior):
		var d := at.distance_to(ship.global_position) - ship.hull_r()
		if d < HULL_MAKE:
			var g := CosmosHullGrid.of(ship)
			if g != null and d < HULL_NEAR:
				_hulls.append([ship, g])
	return _hulls


## Off a ship, its hull is solid - as it's shaped: you walk round it, under a wing or a belly
## that's over your head, up to its doorway (its ramp down: cut through it - CosmosHullGrid's
## door), never through it. Balls up your body held out across its skin, along the ground.
func _hull_bumps(w: CosmosWalker) -> void:
	for e in _hulls_near(w):
		if not is_instance_valid(e[0]):
			continue   # (gone this frame: not typed till it's known to be there)
		var x: Node3D = e[0]
		var g: CosmosHullGrid = e[1]
		var xf := x.global_transform
		var inv := xf.affine_inverse()
		var l := inv * w.global_position
		var up := (inv.basis * w.up()).normalized()
		var door: AABB = x.door_box()
		var hw: AABB = _hatch_way(x, l)
		if hw.has_volume():
			door = hw   # (by its open cargo hatch: its passage the way through - CargoHatch.way)
		var moved := Vector3.ZERO
		for h: float in HULL_PROBES:
			moved += g.push(l + moved + up * h, CosmosWalker.BODY_R, up, door)
		if x.has_method("cargo_door"):   # (its cargo hatch's leaves, wherever they are on their swing, and its frame)
			moved += load(HATCH).push(x, l + moved, CosmosWalker.BODY_R)
		if moved != Vector3.ZERO:
			w.global_position = xf * (l + moved)
			var into := w.velocity.dot((xf.basis * moved).normalized())
			if into < 0.0:
				w.velocity -= (xf.basis * moved).normalized() * into   # (stopped at its skin, not bounced off it)


## The top of a landed ship's hull under global `p` (`up` its up) - its back, a wing - if it's
## no higher than a step over `p`: a world point, or Vector3.INF (none: the ground's).
func hull_top(p: Vector3, up: Vector3) -> Vector3:
	if walker == null or _hulls.is_empty():
		return Vector3.INF
	var best := Vector3.INF
	var hb := -INF
	for e in _hulls:
		if not is_instance_valid(e[0]):
			continue   # (gone this frame: not typed till it's known to be there)
		var x: Node3D = e[0]
		var g: CosmosHullGrid = e[1]
		var inv := x.global_transform.affine_inverse()
		var l := inv * p
		var hw: AABB = _hatch_way(x, l)
		var y := g.top_below(l, HULL_STEP, hw if hw.has_volume() else x.door_box())
		if x.has_method("cargo_door"):   # (its cargo hatch open: its stair let down, its sill - stepped up onto)
			var hy: float = load(HATCH).floor_at(x, l)
			if hy > y and hy <= l.y + HULL_STEP:
				y = hy
		if y > -INF:
			var top := x.global_transform * Vector3(l.x, y, l.z)
			var hgt := (top - p).dot(up)
			if hgt > hb:
				hb = hgt
				best = top
	return best


## (CosmosWalker.floor_at) A landed ship's top under planet-local `local`: metres over the
## planet's radius, or -INF.
func hull_floor(pl: CosmosPlanet, local: Vector3) -> float:
	if _hulls.is_empty():
		return -INF
	var top := hull_top(pl.to_global(local), pl.dir_world(local.normalized()))
	return pl.to_local(top).length() - pl.radius if top != Vector3.INF else -INF


## (CosmosWalker, on a port's floor) A ship's top under deck-local `l`: deck-local y, or -INF.
func hull_deck_floor(d: Node3D, l: Vector3) -> float:
	if _hulls.is_empty() or d != hangar:
		return -INF
	var top := hull_top(d.to_global(l), d.global_basis.y.normalized())
	return d.to_local(top).y if top != Vector3.INF else -INF


## A landed ship's hull in the way of the line `o` + `dir` t (world, `dir` a unit) within
## `limit`: where it meets it, or INF (the camera; a bolt, stopped by it). Not the one you're aboard.
func hull_ray(n: Node3D, o: Vector3, dir: Vector3, limit: float) -> float:
	var g: CosmosHullGrid = n.get_meta("hull_grid")
	if walker and is_instance_valid(walker.deck) and (walker.deck == n.get("interior")):
		return INF
	var inv := n.global_transform.affine_inverse()
	return g.ray(inv * o, (inv.basis * dir).normalized(), limit, n.door_box())


## (CosmosBolt) Where a bolt's segment this frame (`a` + `dir` t, t up to `L`) first meets a
## landed ship's hull near you, or INF: stopped there - not through it at what's behind.
func hull_hit(a: Vector3, dir: Vector3, L: float) -> float:
	var best := INF
	for e in _hulls:
		if is_instance_valid(e[0]):
			best = minf(best, hull_ray(e[0], a, dir, minf(L, best)))
	return best


func passenger_view(on: bool) -> void:
	var s := riding()
	if on and s:
		_passenger = true
		cam.walker = null
		cam.target = s
		cam.zoom = clampf(s.reach / 22.0, 1.0, 6.0) * 1.35
		cam.set_meta("zoom_home", cam.zoom)   # (a middle click comes back to this, the ship's own)
		cam.zoom_max = maxf(4.0, cam.zoom * 3.0)
		cam._q = s.global_basis.get_rotation_quaternion()
		cam.free_look = true   # (the mouse turns the view round the ship, as on foot)
		hud.flash("In the passenger seat - the %s from outside" % Galaxy.traders.get(str(s.rec_id), {}).get("name", "ship"))
	elif _passenger:
		_passenger = false
		cam.target = ship
		cam.zoom = 1.35
		cam.remove_meta("zoom_home")
		cam.zoom_max = 4.0
		cam.free_look = false
		cam._look = Vector2.ZERO
		if walker:
			cam.walker = walker


## The trader you're aboard (or null).
func riding() -> CosmosNpcShip:
	if walker and is_instance_valid(walker.deck) and walker.deck is CosmosNpcInterior and is_instance_valid((walker.deck as CosmosNpcInterior).ship):
		return (walker.deck as CosmosNpcInterior).ship as CosmosNpcShip
	return null


## The ship you were aboard destroyed under you.
func _lost_aboard() -> void:
	var at := walker.global_position
	walker.set_deck(null)
	walker.planet = nearest_planet(at)
	walker.global_position = at
	walker.hurt(walker.hp + 1.0)


## Why the port's station won't deal with you - "" if it will (no fine owed to its empire:
## CosmosLaw.empire_fine). Docking, and its harbour office's taking the fine, aside.
func port_refusal() -> String:
	var st := port_station()
	return CosmosLaw.refusal(str(st.record.get("empire", "")), "stations") if st else ""


## The station whose port you're in (or your ship's, docked).
func port_station() -> CosmosStation:
	if hangar and is_instance_valid(hangar):
		return hangar.station
	return dock_station


## Your ship's in the port you're in (docked under one of its pads).
func ship_in_port(h: CosmosHangar) -> bool:
	return h != null and is_instance_valid(h) and not ship_elsewhere and docked and dock_station == h.station \
		and int(dock_pad.get("platform", -1)) == h.platform


## The second line of the panel on foot, about your ship when it's not with you ("" if it is).
func ship_note() -> String:
	var s := riding()
	if s:
		if s._pad_phase == 3 and s._ramp_k > 0.99:
			return "In port - the ramp's down, aft: off it into the port"
		if not s.hire.is_empty():   # (a hired ride: where you paid to go)
			var to: Dictionary = s.hire["to"]
			if to.has("exit") or to.has("gate"):
				return "Bound out to jump - on to %s" % Galaxy.system(str(to["sys"])).get("name", "?")
			return "Bound for %s" % (label_of(to["station"]) if to.has("station") else str((to["pl"] as CosmosPlanet).rec.get("name", "")))
		var d: Node3D = s.dest
		return "Bound for %s" % (label_of(d) if d and not is_exit(d) else ("the %s system" % Galaxy.system(str(d.get_meta("jump_to"))).get("name", "?") if is_exit(d) else "its next port"))
	if walker and walker.deck == null and ship_elsewhere:   # (on a world's ground, your ship not here - or none yet)
		return "You have no ship yet - a station's shipyard sells them" if not CosmosGame.has_ship() else "Your ship: %s" % ship_where()
	if walker == null or walker.deck != hangar or hangar == null or ship_in_port(hangar):
		return ""
	if int(_dock.get("phase", -1)) == 2 and dock_station == hangar.station:
		return "Your ship: coming down the lift"
	if not _recall.is_empty():
		return "Your ship: here, waiting for a free pad" if _recall.has("waiting") else "Your ship: on its way to you - %d s" % ceili(float(_recall["t"]))
	if not CosmosGame.has_ship():
		return "You have no ship yet - the shipyard (the services hall) sells them"
	return "Your ship: %s - %s: recall it" % [ship_where(), Keybinds.keys_text("ship_call")]


## Where your ship is, in words.
func ship_where() -> String:
	if not CosmosGame.has_ship():
		return "none yet"
	var at: Dictionary = CosmosGame.extra.get("ship_at", {})
	if ship_elsewhere and not at.is_empty():
		var st: Dictionary = Galaxy.stations.get(str(at.get("station", "")), {})
		return "at %s, %s" % [st.get("name", "a station"), Galaxy.system(str(at.get("system", ""))).get("name", "?")]
	if docked and dock_station:
		return "at %s, pad %d" % [label_of(dock_station), int(dock_pad.get("id", 0))]
	return "out there"
