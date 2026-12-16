@abstract
extends "res://scripts/world/space/cosmos/cw_foot.gd"
## Cosmos 5/10 - your ship left behind and recalled; dismissing and recalling it.
## Cosmos is one class in a chain of files, each extending the one before (scripts/world/space/cosmos/):
## cw_base < cw_orbits < cw_frame < cw_foot < cw_ship < cw_caves < cw_talk < cw_life < cw_traffic < cosmos.gd - the class the scene runs. A function may call any in
## its own file or below; one defined higher up but called lower down is declared @abstract at the end of cw_base.

# --- Your ship left behind; recalled ---------------------------------------------------


## A ship bought at a station's shipyard when you had none: yours - it comes down this port's lift.
func _bought_first_ship() -> void:
	if CosmosGame.has_ship() or str(CosmosGame.data.ship_class) == "" or int(CosmosGame.data.ship_value) <= 0:
		return
	CosmosGame.extra.erase("no_ship")
	CosmosGame.extra.erase("ship_at")
	ship.apply_upgrades()
	ship.hull = ship.max_hull
	ship.shield = ship.max_shield
	_recall = {"t": 2.0}
	note_event("ship_bought")
	hud.flash("Your first ship is yours - it's coming down this port's lift", 5.0)


## Leaving this system without your ship (aboard a trader through a gate): where it stays.
func _leave_ship_behind() -> void:
	if ship_elsewhere:
		return   # (already somewhere else: still there)
	if docked and dock_station:
		CosmosGame.extra["ship_at"] = {"system": system_id, "station": str(dock_station.record.get("id", "")), "pad": int(dock_pad.get("id", 0))}
	else:
		CosmosGame.extra["ship_at"] = {"system": system_id, "station": str(stations[0].record.get("id", "")) if not stations.is_empty() else "", "pad": -1}


## Your ship as the save left it, if not with you: in another system (not here at
## all), or docked at one of this system's stations. True if it was placed so.
func _place_ship_left() -> bool:
	var at: Dictionary = CosmosGame.extra.get("ship_at", {})
	if not CosmosGame.has_ship():
		at = {"system": ""}   # (none yet: nothing of it anywhere)
	if at.is_empty():
		return false
	if str(at.get("system", "")) != system_id:
		ship_elsewhere = true
		ship.visible = false
		ship.state = "elsewhere"
		ship.control = false
		ship.position = Vector3(0, -1e6, 0)
		return true
	CosmosGame.extra.erase("ship_at")
	var st := _station_by_id(str(at.get("station", "")))
	if st == null:
		return false
	var pd: Dictionary = {}
	for p in st.pads:
		if int(p.get("id", -1)) == int(at.get("pad", -1)):
			pd = p
	if pd.is_empty():
		pd = st.free_pad(ship.pad_need(), st.global_position)
	if pd.is_empty():
		return false
	dock_station = st
	dock_pad = pd
	pd["owner"] = ship
	var xf := st.pad_transform(pd)
	st.lower_pad(pd, lift_of(pd))
	st.set_hatch(pd, 1.0)
	ship.global_transform = Transform3D(_level(pad_nose(xf), xf.basis.y), xf.origin + xf.basis.y * (ship.gear_h() - lift_of(pd)))
	ship.state = "landed"
	ship.set_legs(true)
	ship.interior.ramp_end_y = -ship.gear_h()
	ship.velocity = Vector3.ZERO
	docked = true
	return true


## B in a port your ship isn't in: it comes to you - from its pad here, or from
## another system (longer: each jump on the way) - and down this port's lift.
func _recall_ship() -> void:
	if not _recall.is_empty():
		hud.flash("Your ship's on its way - %d s" % ceili(float(_recall["t"])))
		return
	var eta := 25.0
	var at: Dictionary = CosmosGame.extra.get("ship_at", {})
	if ship_elsewhere and not at.is_empty():
		eta = 40.0 + 45.0 * maxf(1.0, float(Galaxy.find_route(str(at.get("system", "")), system_id).size() - 1))   # (each jump on its way)
	elif docked and dock_station:
		eta = 20.0 + dock_station.global_position.distance_to(hangar.station.global_position) / 3000.0
	_recall = {"t": eta}
	hud.flash("Your ship is on its way from %s - about %d s" % [ship_where().trim_prefix("at "), ceili(eta)], 4.0)


func _recalling(delta: float) -> void:
	if _recall.is_empty():
		return
	_recall["t"] = float(_recall["t"]) - delta
	if float(_recall["t"]) > 0.0:
		return
	if walker == null or hangar == null or not is_instance_valid(hangar) or walker.deck != hangar:
		_recall["t"] = 3.0   # (you're not in a port: it waits until you are)
		return
	if ship_in_port(hangar):
		_recall = {}
		return
	var st := hangar.station
	var pd: Dictionary = {}
	for p in st.pads:
		if int(p.get("platform", -1)) == hangar.platform and float(p["size"]) >= ship.pad_need() \
				and (p.get("owner") == null or not is_instance_valid(p.get("owner")) or p.get("owner") == ship):
			pd = p
	if pd.is_empty() and st.has_meta("palace"):   # (a palace's hall: none in this bay that takes it - the nearest free one that does, a walk away)
		pd = st.free_pad(ship.pad_need(), walker.global_position)
	if pd.is_empty():
		_recall["t"] = 5.0   # (every pad of this port's taken: in a moment)
		if not _recall.has("waiting"):
			_recall["waiting"] = true
			hud.flash("Your ship's here - waiting for a pad of this port to come free")
		return
	if docked and dock_station and is_instance_valid(dock_station) and not dock_pad.is_empty():
		dock_station.lower_pad(dock_pad, 0.0)   # (off its old pad: up and away)
		dock_station.set_hatch(dock_pad, 0.0)
		if dock_pad.get("owner") == ship:
			dock_pad["owner"] = null
	docked = false
	ship_elsewhere = false
	CosmosGame.extra.erase("ship_at")
	dock_station = st
	dock_pad = pd
	pd["owner"] = ship
	var xf := st.pad_transform(pd)
	ship.global_transform = Transform3D(_level(pad_nose(xf), xf.basis.y), xf.origin + xf.basis.y * ship.gear_h())
	ship.visible = true
	ship.state = "landed"
	ship.set_legs(true)
	ship.velocity = Vector3.ZERO
	ship.set_process(true)
	ship.control = false
	_recall = {}
	_dock = {"phase": 2, "t": 0.0, "at": st.to_local(ship.global_position)}   # (down this port's lift)
	if lift_of(pd) <= 0.0:   # (a palace's hall: in through its mouth, set down on the pad)
		ship.global_transform = Transform3D(_level(pad_nose(xf), xf.basis.y), st.to_global(pd["inside"]) if pd.has("inside") else xf.origin + xf.basis.y * 60.0)
		ship.state = "docking"
		var inv := st.global_transform.affine_inverse()
		_dock = {"phase": 0, "t": 0.0, "from": inv * ship.global_transform,
			"to": inv * Transform3D(_level(pad_nose(xf), xf.basis.y), xf.origin + xf.basis.y * (ship.gear_h() + 4.0))}
		hud.flash("Your ship's here - setting down on pad %d" % int(pd.get("id", 0)), 4.0)
		return
	hud.flash("Your ship's here - down the lift onto pad %d" % int(pd.get("id", 0)), 4.0)


## Aboard a trader as it jumps out at its exit: the next system, you still aboard it - your ship left behind.
func _ride_through(s: CosmosNpcShip) -> void:
	if _jumping:
		return   # (once: on its way already)
	var to: String = str((s.dest as Node3D).get_meta("jump_to")) if is_exit(s.dest) else ""
	if to == "" or not Galaxy.systems.has(to):
		return
	_leave_ship_behind()
	CosmosGame.extra["riding"] = s.rec_id
	_recall = {}
	var r: Dictionary = Galaxy.traders.get(s.rec_id, {})
	r["live"] = false
	_flown.erase(s.rec_id)
	Galaxy.leg_done(s.rec_id)
	_jumping = true
	jumped_to = to
	if dry_run:
		return
	arrive_from = ""   # (your ship doesn't come through: you do, aboard)
	Galaxy.current_system = to
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hyperdrive().tunnel(to)   # (its jump's tunnel round you: over the scene change, till there)
	LoadVeil.change_to(SCENE, "Jumping to %s - aboard the %s" % [Galaxy.system(to).get("name", to), r.get("name", "trader")])


## Aboard a hired ride (a landing pad's pilot's, a town's local pilot's) on its hyperdrive
## to system `to` (a jump or two on): there on foot in its first station's port - the
## pilot's set you down; your ship left behind.
func ride_jump(s: CosmosNpcShip, to: String) -> void:
	if _jumping or not Galaxy.systems.has(to):
		return
	_leave_ship_behind()
	CosmosGame.extra["foot_at"] = {"station": "", "platform": 0}
	_recall = {}
	_jumping = true
	jumped_to = to
	note_event("ride_done")
	if dry_run:
		return
	arrive_from = ""   # (your ship doesn't come through: you do, aboard)
	Galaxy.current_system = to
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hyperdrive().tunnel(to)
	LoadVeil.change_to(SCENE, "Jumping to %s - %s sets you down at its station" % [Galaxy.system(to).get("name", to), str(s.label)])


func _resume_on_foot() -> void:
	var rid := str(CosmosGame.extra.get("riding", ""))
	var foot: Dictionary = CosmosGame.extra.get("foot_at", {})
	var start := str(CosmosGame.extra.get("start", ""))
	var on_pl: Dictionary = CosmosGame.extra.get("on_planet", {})
	if start != "" or not on_pl.is_empty():
		_resuming = true
		CosmosGame.extra.erase("start")
		CosmosGame.extra.erase("on_planet")
		await _set_down_on_world(start if start != "" else str(on_pl.get("planet", "")), on_pl.get("at", []))
		_resuming = false
		return
	if rid == "" and foot.is_empty():
		return
	_resuming = true
	CosmosGame.extra.erase("riding")
	CosmosGame.extra.erase("foot_at")
	if rid != "":
		var s: CosmosNpcShip = null
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 15000:
			_sync_traders()
			if _flown.has(rid) and is_instance_valid(_flown[rid]):
				s = _flown[rid]
				break
			await get_tree().process_frame
		if s:
			s._make_gear()
			var inn := s.make_interior()
			while not inn.built:
				await get_tree().process_frame
			if inn.ok:
				var hold: Array = inn.rooms[inn.rooms.size() - 1]
				_make_walker(inn, inn.to_global(Vector3(0, inn.sill, float(hold[1]) + 2.0)), -s.global_basis.z)
				var r: Dictionary = Galaxy.traders.get(rid, {})
				hud.flash("Aboard the %s - bound for %s" % [r.get("name", "trader"), label_of(s.dest) if s.dest and not is_exit(s.dest) else "its next port"], 4.0)
				_resuming = false
				return
		foot = {"station": str(stations[0].record.get("id", "")) if not stations.is_empty() else "", "platform": 0}   # (its ship not to be found: set down in a port here)
	var st := _station_by_id(str(foot.get("station", "")))
	if st == null and not stations.is_empty():
		st = stations[0]
	if st:
		var plat := clampi(int(foot.get("platform", 0)), 0, maxi(st.platforms.size() - 1, 0))
		var pd: Dictionary = {}
		for p in st.pads:
			if int(p.get("platform", -1)) == plat:
				pd = p
		_open_port(st, pd if not pd.is_empty() else {"platform": plat})
		while not hangar.built:
			await get_tree().process_frame
		var at := hangar.to_global(Vector3(hangar.xa + 1.0 + CosmosHangar.CONC * 0.5, 0, 0))
		_make_walker(hangar, at, hangar.global_basis.x)
	_resuming = false


## On foot on the world named `planet`: at `at` (planet-local, a save's) or - a new
## game - by its first city's landing field, the city's people beside you.
func _set_down_on_world(pname: String, at: Array) -> void:
	var pl: CosmosPlanet = null
	for p: CosmosPlanet in planets:
		if str(p.rec.get("name", "")) == pname:
			pl = p
	if pl == null:
		for p: CosmosPlanet in planets:
			if not p.towns.is_empty():
				pl = p
				break
	if pl == null:
		return
	var local := Vector3.ZERO
	var face := Vector3.FORWARD
	if at.size() == 3:
		local = Vector3(float(at[0]), float(at[1]), float(at[2]))
	else:
		var site: Dictionary = pl.towns[0]
		for s in pl.towns:
			if str(s.get("kind", "")) == "city":
				site = s
				break
		var field := CosmosSandbox.field_of(pl, site)
		local = field * Vector3(-24.0, 0.0, 4.0)   # (on the field's edge, by the city's people)
		face = field.basis * Vector3(-1, 0, 0)
	var u := local.normalized()
	if walker == null:
		walker = CosmosWalker.new()
		walker.cosmos = self
		world.add_child(walker)
	walker.planet = pl
	walker.set_deck(null)
	walker.global_position = pl.to_global(u * (pl.radius + walker.floor_at(local) + 0.05))   # (`local`, `face`: its own frame)
	walker.heading = pl.dir_world((face - u * face.dot(u)).normalized())
	walker.facing = walker.heading
	walker.velocity = Vector3.ZERO
	cam.walker = walker
	_gauge_on_walker(true)
	ship.control = false
	_shift_origin(true)
	sandbox.holding(true)   # (a package you had: in your hands again)
	for i in 3:
		await get_tree().process_frame


func _make_walker(deck: Node3D, at: Vector3, face: Vector3) -> void:
	if walker == null:
		walker = CosmosWalker.new()
		walker.cosmos = self
		world.add_child(walker)
	walker.global_position = at
	walker.set_deck(deck)
	walker.heading = face
	walker.facing = face
	cam.walker = walker
	_gauge_on_walker(true)
	ship.control = false
	_shift_origin(true)
	sandbox.holding(true)   # (a package you had: in your hands again)


## Saving: not aboard a moving ship (a moment, until it's down).
func can_save() -> bool:
	return riding() == null


## On foot on a planet: its deposits round you (made for the planet you're
## on; dropped once you've flown off).
func _deposits_here() -> void:
	var pl: CosmosPlanet = walker.planet if walker and walker.get("planet") else null
	if pl and (deposits == null or deposits.planet != pl):
		if deposits:
			deposits.queue_free()
		deposits = CosmosDeposits.new()
		deposits.cosmos = self
		deposits.planet = pl
		pl.add_child(deposits)
	elif deposits and walker == null and ship.state == "fly":
		deposits.queue_free()
		deposits = null


## Keeps the walker out of the landed ship and the boulders.
func walker_bumps(w: CosmosWalker) -> void:
	var u := w.up()
	if w.deck == ship.interior or w.deck is PreviewDeck:
		return   # (aboard - or walking a previewed model: its own walls hold you, nothing of the world round it)
	if w.deck == null or w.deck == hangar:
		_npc_bumps(w)
		_hull_bumps(w)   # (landed ships' hulls - yours too: solid as they're shaped)
		for x in creatures:   # (a mammoth's legs: pillars you walk between; a dinosaur's, and its bulk)
			if is_instance_valid(x) and x.reach > 3.0:
				x.push_walker(w, CosmosWalker.BODY_R)
	if (ship.state == "landed" or ship.state == "landing") and ship.interior:
		# (outside: the landing legs are solid; the hull itself - _hull_bumps)
		for leg: Vector3 in ship.leg_feet():   # (its design's legs)
			var d := w.global_position - ship.to_global(leg)
			d -= u * d.dot(u)
			if d.length() < 1.6 and d.length() > 0.01:
				w.global_position += d.normalized() * (1.6 - d.length())
	if w.deck:
		return
	var held_at := w.global_position   # (what holds you out from here on is a wall to climb - not people, not the ship's legs)
	var in_dg := false
	for d: CosmosDungeon in dungeons_live():   # (a dungeon's walls, its roof)
		if d.planet == w.planet:
			var dl := d.to_local(w.global_position)
			if d.inside(dl):
				in_dg = true
				dl += d.push(dl, CosmosWalker.BODY_R)
				var roof: float = d.ceiling_y(dl) - 1.85
				if dl.y > roof:
					dl.y = roof
					if w.velocity.dot(u) > 0.0:
						w.velocity -= u * w.velocity.dot(u)
				w.global_position = d.to_global(dl)
	var town := town_at(w.planet, w.global_position)
	if town:
		w.global_position += town.global_basis * town.push(town.to_local(w.global_position), CosmosWalker.BODY_R)
	if builds:
		builds.push_walker(w)
	var farms := get_node_or_null("Farmland")   # (the farmland's farmhouses, its market, its hover vehicles - town_farms.gd)
	if farms:
		farms.push_walker(w)
	var bp := CosmosRoads.deck_push(w.planet, w.planet.to_local(w.global_position), CosmosWalker.BODY_R)   # (a bridge's parapets, its piers and abutments)
	if bp != Vector3.ZERO:
		w.global_position += w.planet.dir_world(bp)
	CosmosSea.push_walker(w)   # (a harbour's buildings, its stacked cargo)
	if deposits and deposits.planet == w.planet:
		deposits.push(w)
	var pd := get_node_or_null("PirateDirector")   # (a pirate camp's palisade, its gates, its tents and shacks)
	if pd and pd.has_method("push_walker"):
		pd.push_walker(w)
	var lw := w.planet.to_local(w.global_position)   # (its ground in its own frame: `ul` your up there)
	var ul := w.planet.dir_local(u)
	if not in_dg and w.planet.shape.carved_near(lw):
		# (dug ground: kept out of its walls and ceilings - the knees and the head)
		for hgt: float in [0.55, 1.5]:
			var pt: Vector3 = lw + ul * hgt
			var mv: Vector3 = w.planet.shape.push_out(pt, CosmosWalker.BODY_R * 0.8) - pt
			lw += mv - ul * mv.dot(ul)   # (sideways: the floor's the floor's business - floor_at)
		# (under the ground - a tunnel, a cave: its ceiling holds you down - a jump, the jet, swimming up)
		var sh := w.planet.shape
		if lw.length() - w.planet.radius < sh.height(ul) - 0.5 and sh.density(lw + ul * 1.75) < 0.0:
			for k in 20:
				lw -= ul * 0.1
				if sh.density(lw + ul * 1.75) >= 0.0:
					break
			if w.velocity.dot(u) > 0.0:
				w.velocity -= u * w.velocity.dot(u)
		w.global_position = w.planet.to_global(lw)
	var local := w.planet.to_local(w.global_position)
	var col = load("res://scripts/world/collide/collide.gd").of(w.planet)   # (the hybrid: boulders, trunks, a camp's parts - Jolt bodies, one native query)
	var mv: Vector3 = col.push(local, CosmosWalker.BODY_R)
	if mv != Vector3.ZERO:
		w.global_position = w.planet.to_global(local + mv)
	if w.velocity.dot(u) > 0.0 and col.has_method("ceiling"):   # (going up under a roof - a camp's, a build's: the head stops under it)
		var lc := w.planet.to_local(w.global_position)
		var top: float = col.ceiling(lc, 1.95)
		if top < 1.9:
			w.global_position = w.planet.to_global(lc - lc.normalized() * (1.9 - top))
			w.velocity -= u * w.velocity.dot(u)
	var held := w.global_position - held_at
	w.note_wall(held - u * held.dot(u))
	if underwater and (w.swimming or w.diving):   # (the sea floor's boulders and corals: solid to a diver)
		for rk in underwater.rocks_near(local, 3.0):
			var d: Vector3 = w.planet.to_local(w.global_position) - (rk[0] as Vector3)
			var flat := d - ul * d.dot(ul)
			var need: float = float(rk[1]) + CosmosWalker.BODY_R
			if flat.length() < need and d.dot(ul) < float(rk[2]) and flat.length() > 0.001:
				w.global_position += w.planet.dir_world(flat.normalized() * (need - flat.length()))


# --- Dismissing and recalling the ship ------------------------------------------------


func ship_call() -> void:
	if not CosmosGame.has_ship():
		hud.flash("You have no ship yet - ride with a town's local pilot, or buy one at a station's shipyard")
		return
	if ship_elsewhere and walker and walker.deck != hangar:
		hud.flash("Your ship's %s - recall it from a station's port" % ship_where())
		return
	if walker and hangar and is_instance_valid(hangar) and walker.deck == hangar and not ship_in_port(hangar):
		_recall_ship()   # (in a port your ship isn't in: it comes to you)
		return
	if not _call.is_empty() or walker == null or walker.planet == null:
		return
	var pl: CosmosPlanet = walker.planet
	if walker.deck == null and not walker.on_ground and walker._flying and walker.height_above_ground() > PICK_ALT:
		# (flying free, high up or out in space: it comes to you, and you're aboard)
		if docked or (ship.state == "landed" and not ship_away and ship.global_position.distance_to(walker.global_position) < 60.0):
			return
		var inv := pl.global_transform.affine_inverse()
		var from := inv * ship.global_transform
		if ship_away:
			from = inv * Transform3D(ship.global_basis, walker.global_position + (walker.global_position - pl.global_position).normalized() * CALL_ALT * 2.0)
		ship.interior.set_ramp(false)
		ship.state = "remote"
		ship.set_legs(false)
		ship.visible = true
		_call = {"kind": "pick", "t": 0.0, "from": from, "pl": pl}
		hud.flash("Your ship is coming for you", 3.0)
		note_event("ship_called")
		return
	if not ship_away:
		if ship.state != "landed" or docked:
			hud.flash("Your ship isn't landed")
			return
		ship.interior.set_ramp(false)
		ship.state = "remote"
		ship.set_legs(false)
		var start := pl.global_transform.affine_inverse() * ship.global_transform
		_call = {"kind": "up", "t": 0.0, "from": start, "pl": pl}
		hud.flash("Your ship lifts off - B to call it back", 3.0)
		return
	var spot := _landing_spot_near(pl, pl.to_local(walker.global_position))
	if spot == Transform3D():
		hud.flash("No clear, level ground near you for your ship - move on a little")
		return
	ship.visible = true
	ship.state = "remote"
	_call = {"kind": "down", "t": 0.0, "to": spot, "pl": pl}
	hud.flash("Your ship is on its way down", 3.0)


## A clear, level spot for the ship 30-150 m from planet-local `at` (a town's
## landing field first, if you're in or by a town), as its landed transform
## (planet-local), or Transform3D() if there's none.
func _landing_spot_near(pl: CosmosPlanet, at: Vector3) -> Transform3D:
	var u := at.normalized()
	var t := town_at(pl, pl.to_global(at))
	if t:
		var field: Vector3 = (pl.global_transform.affine_inverse() * t.global_transform) * t.port
		var fu := field.normalized()
		return Transform3D(_level(pl.dir_local(t.global_basis.x), fu), fu * (pl.radius + set_down_h(pl, fu) + ship.gear_h()))
	var e := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
	for ring in [40.0, 70.0, 100.0, 140.0]:
		for k in 10:
			var dir: Vector3 = e.rotated(u, TAU * k / 10.0)
			var d: Vector3 = (at + dir * ring).normalized()
			if pl.shape.cleared(d) and town_at(pl, pl.to_global(d * pl.radius)) != null:
				continue
			if _spot_why(pl, pl.dir_world(d), pl.dir_world(-dir)) == "":
				return pl.global_transform.affine_inverse() * _spot_at(pl, pl.dir_world(d), pl.dir_world(-dir))   # (planet-local; its tail toward you: the ramp)
	return Transform3D()


func _ship_calling(delta: float) -> void:
	if _call.is_empty():
		return
	var pl: CosmosPlanet = _call["pl"]
	if not is_instance_valid(pl):
		_call = {}
		return
	_call["t"] += delta
	var k := minf(float(_call["t"]) / CALL_TIME, 1.0)
	if _call["kind"] == "pick":
		var from: Transform3D = pl.global_transform * (_call["from"] as Transform3D)
		if walker == null:
			_call = {}
			return
		var wu: Vector3 = walker.up()
		var to := walker.global_position - walker.facing * 22.0 - wu * 6.0
		var e := smoothstep(0.0, 1.0, k)
		var b := from.basis.slerp(_level(walker.facing, wu), e).orthonormalized()
		ship.global_transform = Transform3D(b, from.origin.lerp(to, e))
		ship._engines(delta)
		if k >= 1.0:
			_call = {}
			ship.state = "fly"
			ship.velocity = Vector3.ZERO
			ship.throttle = 0.0
			ship_away = false
			embark()
			hud.flash("Aboard - at the controls", 3.0)
		return
	if _call["kind"] == "up":
		var from: Transform3D = _call["from"]
		var up := from.origin.normalized()
		var e := k * k
		ship.global_transform = pl.global_transform * Transform3D(from.basis.rotated(from.basis.x, -0.6 * smoothstep(0.0, 0.4, k)),
			from.origin + up * CALL_ALT * e + (-from.basis.z) * CALL_ALT * 0.6 * e)
		ship._engines(delta)
		if k >= 1.0:
			ship.visible = false
			ship_away = true
			_call = {}
	else:
		var to: Transform3D = _call["to"]
		var up := to.origin.normalized()
		var e := 1.0 - (1.0 - k) * (1.0 - k)
		var pos := to.origin + up * CALL_ALT * (1.0 - e) + (to.basis.z) * CALL_ALT * 0.4 * (1.0 - e)
		ship.global_transform = pl.global_transform * Transform3D(to.basis, pos)
		if k >= 1.0:
			ship.global_transform = pl.global_transform * to
			ship.state = "landed"
			ship.set_legs(true)
			ship._land_to = ship.global_transform
			ship.interior.ramp_end_y = ramp_ground(pl, ship.global_transform)
			ship.interior.set_ramp(true)
			ship_away = false
			_call = {}
			hud.flash("Your ship has landed - its ramp is down")
