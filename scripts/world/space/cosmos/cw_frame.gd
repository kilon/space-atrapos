@abstract
extends "res://scripts/world/space/cosmos/cw_orbits.gd"
## Cosmos 3/10 - each frame (the floating origin, the LOD), what the ship and the HUD ask, the camera's clearance.
## Cosmos is one class in a chain of files, each extending the one before (scripts/world/space/cosmos/):
## cw_base < cw_orbits < cw_frame < cw_foot < cw_ship < cw_caves < cw_talk < cw_life < cw_traffic < cosmos.gd - the class the scene runs. A function may call any in
## its own file or below; one defined higher up but called lower down is declared @abstract at the end of cw_base.

# --- Each frame ---------------------------------------------------------------


## (fps_tour --timed) Each step of the frame timed: Cosmos.step_us {step: us}, summed while time_steps is on.
static var time_steps := false
static var step_us := {}
var _tt_last := 0


func _tt(k: String) -> void:
	if not time_steps:
		return
	var now := Time.get_ticks_usec()
	step_us[k] = int(step_us.get(k, 0)) + now - _tt_last
	_tt_last = now


func _process(delta: float) -> void:
	if not built or get_tree().paused:
		return
	if not has_node("QuickPause"):   # (P: the quick pause - made if missing, live code)
		var qp: Node = (load("res://scripts/world/player/quick_pause.gd") as GDScript).new()
		qp.name = "QuickPause"
		qp.set("cosmos", self)
		add_child(qp)
	if time_steps:
		_tt_last = Time.get_ticks_usec()
	if not _ship_parts and ship and CosmosGame.has_ship():
		_ship_parts = ship.parts_in()   # (your ship's hull and rooms put in as their workers finish - started now if they weren't)
	_orbit_tick(delta)
	_shift_origin()
	_tt("ship parts, orbit, origin")
	_deposits_here()
	_tt("deposits")
	# (the shadows' reach: short on foot - more detail, far fewer casters - longer flying)
	# (Settings > Shadows: the map's cascades - 4: sharp near you, steady as you move - their reach and blend)
	var ss: Dictionary = Settings.shadow_spec()
	var reach: float = float(ss["foot"]) if walker else float(ss["fly"]) * (0.5 if planet_below(ship.global_position, 300.0) else 1.0)
	light.shadow_enabled = bool(ss["on"])
	light.directional_shadow_max_distance = reach
	var mode := DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(ss["splits"]) >= 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if light.directional_shadow_mode != mode:
		light.directional_shadow_mode = mode
	# (the splits: on foot 5% / 15% / 40% of the reach - ~7 m, 22 m, 60 m at 150 m; flying the ship's own nearest)
	light.directional_shadow_split_1 = 0.05 if walker else 0.04
	light.directional_shadow_split_2 = 0.15 if walker else 0.12
	light.directional_shadow_split_3 = 0.4 if walker else 0.35
	light.directional_shadow_blend_splits = bool(ss["blend"])
	var ld := (focus().global_position - star.global_position).normalized()
	var inside_ship: bool = walker != null and walker.deck == ship.interior
	var hall := docked or in_port()   # (in a port's hall - docked, coming down its lift, aboard a trader there: its own lights, always)
	ship.interior.set_lit(inside_ship or walker == null, inside_ship)   # (at the controls too: the bridge lit behind its glass - no terminals' names)
	if inside_ship:
		ld = (-ship.global_basis.y + ship.global_basis.x * 0.2).normalized()   # (inside the ship: its ceiling's lights)
	elif hall and hangar:
		ld = (-hangar.global_basis.y + hangar.global_basis.x * 0.3 + hangar.global_basis.z * 0.2).normalized()   # (the hangar's lights: from overhead)
	# (on a planet's night side the sun is behind it: the light fades out)
	var day := 1.0
	var lp := life_planet() if walker or ship.state != "fly" else planet_below(ship.global_position, 3000.0)
	if lp and not hall and not inside_ship:
		var up := (focus().global_position - lp.global_position).normalized()
		day = smoothstep(-0.12, 0.12, up.dot(lp.sun_dir))
	light.light_energy = lerpf(0.04, 1.0, day) if not inside_ship else 0.9
	# (under the weather: the sun dimmed through its clouds - a storm's gloom)
	var wnow: Dictionary = weather_fx.now if weather_fx else {}
	var overcast := float(wnow.get("cover", 0.0)) * (1.0 - smoothstep(300.0, 1500.0, float(wnow.get("alt", 0.0))))
	if not inside_ship and not hall:
		light.light_energy *= 1.0 - 0.6 * overcast - 0.2 * float(wnow.get("storm", 0.0))
	# (the sun low, seen through the air: its light golden, orange, red - dawn and dusk)
	var dusk := 0.0
	if lp and not hall and not inside_ship and lp.atmo_radius > lp.radius:
		var up0 := (focus().global_position - lp.global_position)
		var near0 := 1.0 - smoothstep(0.2, 1.0, (up0.length() - lp.radius) / (lp.atmo_radius - lp.radius))
		dusk = (1.0 - smoothstep(0.0, 0.4, up0.normalized().dot(lp.sun_dir))) * near0
	var sun_col := Color(1.0, 0.97, 0.93).lerp(Color(1.0, 0.52, 0.28), dusk)
	var in_gas := gas != null and gas.inside > 0.0 and not inside_ship and not hall
	if in_gas:   # (in a gas giant's air: the sun through its clouds - dimmer and redder the deeper, none on its night side)
		light.light_energy *= gas.sun_k
		sun_col = sun_col.lerp(gas.sun_tint, gas.inside)
	if not light.light_color.is_equal_approx(sun_col):
		light.light_color = sun_col
	light.shadow_enabled = not inside_ship and not hall   # (the hull would shade it all; in a port, its roof)
	# (by night: the moons' light - moonlight.gd; it casts the shadows then, the sun's off)
	var moon_e: float = load("res://scripts/world/space/moonlight.gd").step(self, lp, day, not inside_ship and not hall and dungeon == null, bool(ss["on"]))
	if moon_e > 0.05 and day < 0.1 and bool(ss["on"]):
		light.shadow_enabled = false
	_tt("light")
	_god_rays(lp, wnow, inside_ship or hall)
	_tt("god rays")
	var below := dungeon != null
	if light.visible == below:
		light.visible = not below   # (in a dungeon: no sun - nor its shadow maps; the torches light it)
		_surface_shown(not below)
		star.visible = not below
	var shells_on := not hall or (walker != null and walker.deck != null and is_instance_valid(walker.deck) and walker.deck.has_meta("city"))   # (in your ship too: the sky through its ramp and canopy - the air stops at its hull, the depth buffer's; a megaship's city: the sky through its windows)
	if shells_on != _shells_on:
		_shells_on = shells_on   # (docked: no atmosphere or clouds drawn through the hangar)
		for p: CosmosPlanet in planets:
			for n in ["Atmosphere", "Clouds", "CloudsLow", "CloudsHigh"]:
				var sh := p.get_node_or_null(n)
				if sh:
					sh.visible = shells_on
	if _env:
		var amb := AMBIENT_IN if inside_ship else (AMBIENT_HALL if hall and hangar else AMBIENT_OUT)
		if not inside_ship and not hall and (below or _under_ground()):
			amb = AMBIENT_MAZE if below and dungeon.maze else AMBIENT_UNDER
		elif lp and not inside_ship and not hall:
			# (near the ground by night: the stars' and moons' light, dim and cool; under a
			# sky by day the shade is lit by it - the ambient brightens with the daylight,
			# both fading out as you climb away)
			var alt := (focus().global_position - lp.global_position).length() - lp.radius
			var air := lp.atmo_radius > lp.radius
			var near := 1.0 - smoothstep(0.2, 1.0, alt / ((lp.atmo_radius - lp.radius) if air else 1500.0))
			var night := AMBIENT_OUT.lerp(AMBIENT_NIGHT, near * (1.0 if air else 0.6))
			amb = night.lerp(AMBIENT_SKY, day * near) if air else night.lerp(AMBIENT_OUT, day)
			amb += Color(0.72, 0.8, 1.0) * moon_e * 0.35   # (a moon up: the night's shade lit by it too - moonlight.gd AMBIENT_K)
			if air:   # (twilight: the sky's light in the shade warm and rosy)
				var e := (focus().global_position - lp.global_position).normalized().dot(lp.sun_dir)
				amb = amb.lerp(AMBIENT_DUSK, exp(-pow((e - 0.03) / 0.16, 2.0)) * near * 0.7)
		if overcast > 0.0 and not inside_ship and not hall and not below:   # (overcast: the light in the shade even, grey)
			amb = amb.lerp(Color(0.3, 0.32, 0.35) * (0.5 + 0.5 * day), overcast * 0.6)
		if in_gas:   # (in a gas giant's air: its clouds' own light all round, darker with the depth)
			amb = amb.lerp(gas.ambient, gas.inside)
		_weather_fog(wnow, inside_ship or hall or below)
		if not _env.ambient_light_color.is_equal_approx(amb):
			_env.ambient_light_color = amb
			_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if inside_ship else Environment.REFLECTION_SOURCE_SKY
	light.global_basis = Basis.looking_at(ld, Vector3.UP if absf(ld.y) < 0.98 else Vector3.RIGHT)
	_tt("light, ambient, fog")
	_lod_t += delta
	# (the ground's refining: LOD_HZ moving fast, LOD_SLOW_HZ walking or slow -
	# a visit of the planet underfoot is ~1 ms of script: rarer, fewer long frames)
	var hz := LOD_HZ if ship.speed() > 60.0 and walker == null else LOD_SLOW_HZ
	# (on foot 60 times a second: what comes in or is handed over a frame later isn't seen)
	var lod_now: bool = walker == null or (load("res://scripts/core/pace.gd") as GDScript).due(self, delta, 60.0, &"_lod_pace") > 0.0
	if lod_now:
		_update_lod(_lod_t >= 1.0 / hz)
	_tt("ground LOD (visit, meshes)")
	LodKit.hold = CosmosPlanet.tasks > CosmosPlanet.MAX_TASKS / 2   # (the ground busy building: its work first - the big models' morphing chains wait; a patch or two building lets one go)
	LodKit.pump()   # (meshes' levels of detail made on workers: swapped in)
	_tt("LodKit.pump")
	LodDriver.frame(get_viewport())   # (the morphing levels' number: the main camera's - LodMorph)
	_tt("LodDriver.frame")
	if lod_now and _lod_t >= 1.0 / hz:
		_lod_t = 0.0
	if target != null and not is_instance_valid(target):
		target = null
	_star_heat(delta)
	_hyperdrive()   # (your hyperdrive: its node made if missing - it runs itself)
	_ramp_crossing()
	_npc_boarding()
	_tt("heat, ramp, boarding")
	_recalling(delta)
	_docking(delta)
	_ship_calling(delta)
	_huds_for_menus()
	_indoor_light()
	_tt("docking, calling, huds, indoor light")
	_life_t += delta
	if _life_t >= 0.5:
		_life_t = 0.0
		CosmosWarm.tick_loads()   # (the later background loads asked for and taken in)
		EmpireHulls.pump()   # (a browser: the ships' designs, one at a time)
		_tt("loads, hulls (2 Hz)")
		_life()
		_tt("life (2 Hz)")
		_towns_tick()
		_tt("towns (2 Hz)")
		_lairs_tick()
		_tt("lairs (2 Hz)")
	var _towns_us := Time.get_ticks_usec()
	for list in _towns.values():
		for t in list:
			if t != null and (not t.built or t.has_meta("remake")):   # (and one made again in place: CosmosTown.remake)
				t.poll()
				while Jobs.loading and not t.built and not t._blocks.is_empty() and Time.get_ticks_usec() - _towns_us < 12000:
					t.poll()   # (under the loading screen: more than a block a frame)
	_tt("towns poll")
	_traffic_t += delta
	_pirate_cd -= delta
	if _traffic_t >= 1.0:
		_traffic_t = 0.0
		_traffic()
	_tt("traffic")


func _update_lod(visit: bool) -> void:
	# (meshes from built patches: a frame's budget of them - flying fast the ground must keep up; on foot
	# or slow it comes in a little at a time, no frame much longer than the rest)
	var fast := ship.speed() > 60.0 and walker == null
	CosmosPlanet.deadline_us = Time.get_ticks_usec() + (CosmosPlanet.MESH_BUDGET_US if fast else CosmosPlanet.MESH_BUDGET_SLOW_US)
	CosmosPlanet.visit_budget_us = CosmosPlanet.VISIT_BUDGET_US if fast else CosmosPlanet.VISIT_BUDGET_SLOW_US
	if Jobs.loading:   # (nobody playing yet: the ground as fast as it comes - 0.35 ms a frame on foot was half of a load's wait for it)
		CosmosPlanet.deadline_us = Time.get_ticks_usec() + 8000
		CosmosPlanet.visit_budget_us = CosmosPlanet.VISIT_BUDGET_US * 10
	var eye := cam.global_position if cam else ship.global_position
	var turn := int(get_meta("visit_turn", 0)) + int(visit)   # (on foot, the worlds you're not at: every fourth visit - nothing of theirs refines)
	set_meta("visit_turn", turn)
	var late: Array = []   # (far worlds with builds under way: one of them looked at a frame, below)
	for p: CosmosPlanet in planets:
		var local := p.to_local(eye)   # (in its own frame: its quadtree turns with it)
		if local.length() > p.radius * 3.0 and p.working():
			late.append(p)
		if walker != null and turn % 4 != 0 and local.length() > p.radius * 3.0 and p.settled() and not p.visiting():
			continue
		# (a far planet stays as it is - a few coarse patches: only those near are visited)
		if dungeon != null and p.settled():
			p.collect_only()   # (in a dungeon: the ground overhead unseen - not refined meanwhile)
		elif p.visiting() or (visit and (local.length() < p.radius * 25.0 or not p.settled() or p.deepest_hint > 1)):
			p.update_lod(local)   # (a visit begun goes on, a slice a frame, till it's done)
		elif visit or local.length() < p.radius * 25.0 or not p.settled():   # (the one you're at every frame - its plants near you handed over;
		                                                                     # a far, settled one: looked in on with the visits)
			p.collect_only()
	# (whatever the world you're at left of the frame's budget: else a far one's finished ground was never taken - and each
	# still counted against MAX_TASKS: after a jump the new world's ground came in a patch at a time)
	if not late.is_empty():
		CosmosPlanet.deadline_us = maxi(CosmosPlanet.deadline_us, Time.get_ticks_usec() + 300)
		(late[Engine.get_process_frames() % late.size()] as CosmosPlanet).collect_only()


## The camera in the open port's hall (its floor to its ceiling, within its rooms
## and halls): lit by the port's own lights whether you're docked yet or not -
## coming down the lift, aboard a trader in it, walking it.
func in_port() -> bool:
	if walker and walker.deck != null and is_instance_valid(walker.deck) and walker.deck.has_meta("city"):
		return true   # (a megaship's city decks: indoors, their own lights)
	if hangar == null or not is_instance_valid(hangar) or cam == null:
		return false
	if not _dock.is_empty() and int(_dock["phase"]) in [2, 5] and dock_station == hangar.station:
		return true   # (your ship on the lift, down into the hall or up out of it: lit all the way)
	var r := riding()
	if r and r._pad_phase == 3 and r.dest == hangar.station:
		return true   # (aboard a trader on its lift, the camera up the shaft behind it)
	if walker and walker.deck != null and is_instance_valid(walker.deck):
		var wp: Vector3 = hangar.to_local(walker.global_position)
		if wp.y > -3.0 and wp.y < CosmosHangar.HALL_H - 2.0:   # (you down in its hall: lit, however high the camera's up its shafts)
			var wc: Vector3 = hangar.inside(wp, 0.0, false)   # (the hall's floor - not held off the ships down their lifts: under one's hull you're still in the hall)
			if Vector2(wc.x - wp.x, wc.z - wp.z).length() < 6.0:
				return true
	var p: Vector3 = hangar.to_local(cam.global_position)
	if p.y < -3.0 or p.y > CosmosHangar.HALL_H + 8.0:   # (the top of its lift shaft too: coming down - not the open pad over it)
		return false
	var c: Vector3 = hangar.inside(p, 0.0, false)
	return Vector2(c.x - p.x, c.z - p.z).length() < 6.0


## What the world centres on: you on foot, else the ship.
func focus() -> Node3D:
	return walker if walker else ship


## Where the ship (you) is in the system's own frame (the world's origin moves).
func system_position() -> Vector3:
	if docked and dock_station:
		return dock_station.global_position + origin
	return ship.global_position + origin


func _shift_origin(force := false) -> void:
	var off := focus().global_position
	if not force and off.length() < SHIFT_AT:
		return
	origin += off
	for c in world.get_children():
		(c as Node3D).position -= off
	for m in monsters:
		if is_instance_valid(m):
			m.lair -= off
	if ship:
		ship._land_from.origin -= off   # (a landing or take-off under way: its ends move too)
		ship._land_to.origin -= off


## The hyperdrive's jump done (Hyperdrive, under its tunnel): the next system,
## built the same way, the tunnel over it till it's there.
func jump(to: String) -> void:
	if _jumping or not Galaxy.systems.has(to):
		return
	_jumping = true
	jumped_to = to
	if dry_run:
		return
	arrive_from = system_id
	Galaxy.jumps += 1
	Galaxy.current_system = to
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	LoadVeil.change_to(SCENE, "Jumping to %s" % Galaxy.system(to).get("name", to))


# --- What the ship and the HUD ask ------------------------------------------------

## Metres from `p` to the nearest thing the Hyperion drive must slow for
## (`skip`: the target it's flying to, counted apart).
## `ahead`: only what lies ahead along it (the drive's way) - or very close - counts.
func clearance(p: Vector3, skip: Node3D = null, ahead := Vector3.ZERO) -> float:
	var best := INF
	if star and star != skip and _ahead(p, star.global_position, star.radius, ahead):
		best = p.distance_to(star.global_position) - star.radius * 1.3
	for pl: CosmosPlanet in planets:
		if pl == skip or not _ahead(p, pl.global_position, pl.radius, ahead):
			continue
		var d := pl.global_position.distance_to(p)
		if d < pl.radius * 3.0:
			d -= pl.radius + pl.ground_at(pl.to_local(p))
		else:
			d -= pl.radius
		if ahead != Vector3.ZERO:
			d -= CosmosShip.HYPER_ARRIVE - CosmosShip.CRUISE_DROP   # (the drive keeps clear of planets by more)
		best = minf(best, d)
	for s: CosmosStation in stations:
		if s != skip and _ahead(p, s.global_position, s.reach, ahead):
			best = minf(best, s.global_position.distance_to(p) - s.reach)
	return best


## The way to fly from `p` toward `dir` (the target `skip`) round anything
## in between: a body ahead whose clearance zone the line would cross pushes
## the way out sideways (the Hyperion drive's assist).
func steer(p: Vector3, dir: Vector3, skip: Node3D) -> Vector3:
	var out := dir
	var obstacles: Array = []
	for s in stations:
		obstacles.append([s.global_position, (s as CosmosStation).reach + 900.0])
	for pl: CosmosPlanet in planets:
		obstacles.append([pl.global_position, pl.radius + CosmosShip.HYPER_ARRIVE + 800.0, pl])
	for o in obstacles:
		if o.size() > 2 and o[2] == skip:
			continue
		var to: Vector3 = o[0] - p
		var along := to.dot(dir)
		if along <= 0.0 or along > float(o[1]) * 6.0:
			continue
		var side := to - dir * along
		var miss := side.length()
		if miss < float(o[1]):
			var away := -side.normalized() if miss > 1.0 else dir.cross(Vector3.UP).normalized()
			out += away * (float(o[1]) - miss) / maxf(along, 1.0) * 2.0
	return out.normalized()


## Whether a body at `at` (of radius r) is in the way along `dir` from `p`:
## within the cone its size makes ahead, or close enough to matter anyway.
func _ahead(p: Vector3, at: Vector3, r: float, dir: Vector3) -> bool:
	if dir == Vector3.ZERO:
		return true
	var to := at - p
	var d := to.length()
	if d - r < 600.0:
		return true
	return to.dot(dir) > 0.0 and (to - dir * to.dot(dir)).length() < r * 2.5 + 2000.0


## Metres from `p` to body `b`'s surface (a planet's ground, a station's reach...).
func surface_distance(b: Node3D, p: Vector3) -> float:
	var d := b.global_position.distance_to(p)
	if b is CosmosPlanet:
		return d - (b as CosmosPlanet).radius - maxf((b as CosmosPlanet).ground_at(b.to_local(p)), 0.0)
	if b is CosmosStar:
		return d - (b as CosmosStar).radius * 1.3
	if b is CosmosStation:
		return d - (b as CosmosStation).reach
	return d


func gravity(p: Vector3) -> Array:
	var best := 1.0
	var who: Node3D = null
	var bodies_: Array = planets.duplicate()
	if star:
		bodies_.append(star)
	for b: Node3D in bodies_:
		var r: float
		var w: float
		if b is CosmosStar:
			r = (b as CosmosStar).radius
			w = r * WELL["star"]
		else:
			var pl := b as CosmosPlanet
			r = pl.radius
			w = r * (WELL["gas"] if pl.shape.kind == "gas" else (WELL["moon"] if str(pl.rec.get("moon_of", "")) != "" else WELL["planet"]))
		var d := b.global_position.distance_to(p)
		if d >= w:
			continue
		var f := pow(clampf((d - r) / (w - r), 0.04, 1.0), 0.6)
		if f < best:
			best = f
			who = b
	return [best, who]


## The Hyperion drive dropped out: at its target, or for something in the way.
func hyper_dropped(at: Node3D) -> void:
	if hud == null:
		return
	if at:
		hud.flash("Arrived: %s" % label_of(at))
	else:
		hud.flash("Hyperion drive: dropped out - something close")


## Keeps the ship out of the ground, stations, rocks and the star.
func bump(s: CosmosShip) -> void:
	if s.state != "fly":
		return
	var p := s.global_position
	for pl: CosmosPlanet in planets:
		var local := pl.to_local(p)   # (its ground in its own frame)
		var r := local.length()
		if r > pl.radius + pl.shape.top() + 50.0 or pl.shape.kind == "gas":
			continue   # (a gas giant: no ground - the ship dives into its air; CosmosGas: its pressure)
		var up := (p - pl.global_position) / r
		var ground := pl.radius + pl.ground_at(local) + s.hull_r() * 0.4
		if r < ground:
			s.global_position = pl.global_position + up * ground
			var vn := s.velocity.dot(up)
			if vn < 0.0:
				s.velocity -= up * vn
				s.velocity *= 0.985
			if s.cruise != 0:
				s.cruise = 0
		# Low over the ground: the trees, the boulders and the towns' buildings are solid
		# (the hull's nose, middle, tail and wingtips - balls of HULL_BALL m).
		if r < pl.radius + pl.ground_at(local) + 90.0:
			var fw := -s.global_basis.z
			var sd := s.global_basis.x
			var pts := [p, p + fw * 18.0, p - fw * 16.0, p + sd * 12.0, p - sd * 12.0]
			var rocks := pl.rocks_near(local, 30.0, "ship")
			for pt: Vector3 in pts:
				var lp := pl.to_local(pt)
				for rk in rocks:
					var c: Vector3 = rk[0]
					var v := lp - c
					var cu := c.normalized()
					var hgt := v.dot(cu)
					if hgt < -1.0 or hgt > float(rk[2]) + HULL_BALL:
						continue
					var flat := v - cu * hgt
					var need := float(rk[1]) + HULL_BALL
					if flat.length() < need and flat.length() > 0.001:
						_ship_push(s, pl.dir_world(flat / flat.length() * (need - flat.length())))
				var t := town_at(pl, pt)
				if t:
					var pb := t.push_ball(t.to_local(pt), HULL_BALL)
					if pb != Vector3.ZERO:
						_ship_push(s, t.global_basis * pb)
				if builds and builds.planet == pl:
					var bb := builds.push_ball(pt, HULL_BALL)
					if bb != Vector3.ZERO:
						_ship_push(s, bb)
	for st: CosmosStation in stations:
		if p.distance_to(st.global_position) > st.reach + 1500.0:
			continue
		var f := -s.global_basis.z
		for k in [-1.0, 0.0, 1.0]:
			var push := st.push_out(s.global_position + f * (k * 18.0), 7.0)
			if push != Vector3.ZERO:
				_ship_push(s, push)
	for f: CosmosRocks in fields:
		var lp := p - f.global_position
		if lp.length() > float(f.get_meta("reach", CosmosRocks.SPREAD * 2.5)):   # (a ring's sector: only near it)
			continue
		for rk in f.rocks:
			_push(s, f.global_position + rk[0], rk[1] * 0.9 + s.hull_r() * 0.6)
	if star:
		_push(s, star.global_position, star.radius * 1.12)


## The ship moved out of something solid by `push`: its speed into it taken
## away - and a crash (faster than 40 m/s into it) hurts.
func _ship_push(s: CosmosShip, push: Vector3) -> void:
	s.global_position += push
	var n := push.normalized()
	var vn := s.velocity.dot(n)
	if vn < 0.0:
		if vn < -40.0:
			s.hurt(-vn * 0.5)
		s.velocity -= n * vn
		s.velocity *= 0.98
	if s.cruise != 0:
		s.cruise = 0


func _push(s: CosmosShip, at: Vector3, r: float) -> void:
	var d := s.global_position - at
	var l := d.length()
	if l >= r or l < 0.001:
		return
	var n := d / l
	s.global_position = at + n * r
	var vn := s.velocity.dot(n)
	if vn < 0.0:
		s.velocity -= n * vn * 1.4
	if s.cruise != 0:
		s.cruise = 0
		if hud:
			hud.flash("Collision - cruise drive off")


# --- The camera's clearance ----------------------------------------------------

## The "cam_solid" nodes that can reach a camera `L` m from `pivot`: picked out of them all 4 times a second, with a
## margin (SOLID_NEAR m) for how you and they move meanwhile - moved further, at once.
const SOLID_NEAR := 60.0
func _cam_solids(pivot: Vector3, L: float) -> Array:
	var c: Array = get_meta("cam_solids", [])
	var now := Time.get_ticks_msec()
	if not c.is_empty() and now - int(c[0]) < 250 and (c[1] as Vector3).distance_to(pivot) + maxf(L - float(c[2]), 0.0) < SOLID_NEAR * 0.5:
		return c[3]
	var near: Array = []
	for n in get_tree().get_nodes_in_group("cam_solid"):
		var n3 := n as Node3D
		if n3 != null and n3.global_position.distance_to(pivot) <= float(n3.get_meta("cam_reach", 600.0)) + L + SOLID_NEAR:
			near.append(n3)
	set_meta("cam_solids", [now, pivot, L, near])
	return near


## The camera's place on the line from `pivot` (what it looks at) to `want`,
## stopped short of anything solid in between - hulls, stations, a camp's
## crates, the hangar's walls (every lit part of the nodes in the "cam_solid"
## group, as boxes), tree trunks and big boulders, the ground. `skip`: the
## node the camera follows from outside (its own hull doesn't block it).
func camera_clear(pivot: Vector3, want: Vector3, skip: Node = null) -> Vector3:
	var seg := want - pivot
	var L := seg.length()
	if L < 0.01:
		return want
	var dir := seg / L
	var t := L
	if walker and walker.planet and dungeon == null and walker.planet.shape.carved_near(walker.planet.to_local(pivot)):
		# (dug ground: the camera stops short of a tunnel's or a pit's walls)
		var pl: CosmosPlanet = walker.planet
		# (every 0.5 m along, then the wall found by halving to 6 cm - a cave's rock is far thicker than a step;
		# a density sample is costly: 0.25 m steps were ~20 of them a frame)
		var s := 0.5
		while s < t:
			if pl.shape.density(pl.to_local(pivot + dir * s)) < 0.25:
				var a := s - 0.5
				var b := s
				for k in 3:
					var m := (a + b) * 0.5
					if pl.shape.density(pl.to_local(pivot + dir * m)) < 0.25:
						b = m
					else:
						a = m
				t = maxf(b - 0.3, 0.2)
				break
			s += 0.5
	for n in _cam_solids(pivot, L):
		if not is_instance_valid(n):
			continue
		var n3 := n as Node3D
		if n3 == null or n3 == skip or not n3.is_visible_in_tree():
			continue
		if walker and is_instance_valid(walker.deck) and walker.deck is CosmosNpcInterior and n3 == (walker.deck as CosmosNpcInterior).ship:
			continue   # (aboard it: its rooms keep the camera in, not its hull)
		var reach: float = float(n3.get_meta("cam_reach", 600.0))
		if n3.global_position.distance_to(pivot) > reach + L:
			continue
		if n3.has_meta("hull_grid"):   # (a ship's hull, as it's shaped - CosmosHullGrid; then its legs, as parts)
			t = minf(t, hull_ray(n3, pivot, dir, t))
		if n3.has_method("cam_hit"):   # (its own parts: a station)
			t = minf(t, n3.cam_hit(pivot, dir, t))
			continue
		if not n3.has_meta("cam_parts"):
			var parts: Array = []
			for mi in n3.find_children("*", "MeshInstance3D", true, false):
				if (mi as MeshInstance3D).material_override is StandardMaterial3D and mi.mesh:
					var box: AABB = mi.mesh.get_aabb()
					parts.append([mi, box.get_center(), box.size.length() * 0.5])
			n3.set_meta("cam_parts", parts)
		for part: Array in n3.get_meta("cam_parts"):
			if not is_instance_valid(part[0]):
				continue   # (a part since gone - not typed until it's known to be there)
			var mi: MeshInstance3D = part[0]
			if not mi.is_visible_in_tree():
				continue
			if (mi.global_transform * (part[1] as Vector3)).distance_to(pivot) > float(part[2]) + t:
				continue
			var hit := _seg_box(mi, pivot, dir, t)
			if hit < t:
				t = hit
	# Trunks and boulders (vertical cylinders), and the ground, sampled along.
	var pl := planet_below(pivot, 80.0)
	if pl:
		var local0 := pl.to_local(pivot)   # (all in its own frame)
		var rocks := pl.rocks_near(local0, L + 2.0, "cam")
		var steps := clampi(ceili(L / 1.2), 3, 10)   # (a sample every ~1.2 m along it: on foot a few, not ten)
		for i in range(1, steps + 1):
			var d := t * i / steps
			var p := pivot + dir * d
			var lp := pl.to_local(p)
			var up := lp.normalized()
			if lp.length() < pl.radius + pl.ground_at(lp) + 0.35 and not pl.shape.carved_near(lp):   # (dug ground - a cave, a tunnel: its rock's own, above)
				t = maxf(d - t / steps, 0.0)
				break
			if CosmosRoads.deck_solid(pl, lp, 0.3):   # (a bridge's deck, parapets, piers)
				t = maxf(d - t / steps, 0.0)
				break
			var blocked := false
			for rk in rocks:
				var c: Vector3 = rk[0]
				var v := lp - c
				var hgt := v.dot(up)
				if hgt > -0.5 and hgt < float(rk[2]) and (v - up * hgt).length() < float(rk[1]) + 0.25:
					blocked = true
					break
			if blocked:
				t = maxf(d - t / steps, 0.0)
				break
	var got := want if t >= L else pivot + dir * maxf(t - 0.35, minf(0.6, L))
	if dungeon != null and is_instance_valid(dungeon):   # (in a dungeon: clear of its walls all round, not only along the line)
		got = dungeon.cam_keep(got, CAM_KEEP, pivot)
	return got


const CAM_KEEP := 0.55   # m the camera's kept from a dungeon's walls (its near plane's corners reach ~0.4 m out)


## Where the ray pivot + dir * s (s up to `limit`) enters a mesh's box, or INF.
static func _seg_box(mi: MeshInstance3D, o: Vector3, dir: Vector3, limit: float) -> float:
	var inv := mi.global_transform.affine_inverse()
	var lo := inv * o
	var ld := inv.basis * dir
	var box := mi.mesh.get_aabb()
	var t0 := 0.0
	var t1 := limit
	for a in 3:
		var bmin := box.position[a]
		var bmax := box.position[a] + box.size[a]
		if absf(ld[a]) < 1e-8:
			if lo[a] < bmin or lo[a] > bmax:
				return INF
			continue
		var ta := (bmin - lo[a]) / ld[a]
		var tb := (bmax - lo[a]) / ld[a]
		if ta > tb:
			var x := ta
			ta = tb
			tb = x
		t0 = maxf(t0, ta)
		t1 = minf(t1, tb)
		if t0 > t1:
			return INF
	return t0 if t0 > 0.0 else INF


## `p` moved up to `m` metres over the ground if it's lower (the camera; aboard a ship it's kept in its rooms instead -
## aboard_cam).
func keep_above_ground(p: Vector3, m: float) -> Vector3:
	if walker and is_instance_valid(walker.deck) and walker.deck is PreviewDeck:
		return p   # (walking a previewed model, high over the world: its walls keep the camera in - cam_hit)
	return keep_over_ground(p, m)


## `p` moved up to `m` metres over the ground under it - a world's, the hangar's deck - if it's lower (the camera; aboard
## a ship, out past its door: aboard_reach's).
func keep_over_ground(p: Vector3, m: float) -> Vector3:
	if docked and hangar:
		return hangar.to_global(hangar.inside(hangar.to_local(p), maxf(m, 0.8), false))   # (the ships down their lifts: their hulls keep the camera out - hull_ray - not a ring round them)
	for pl: CosmosPlanet in planets:
		var local := pl.to_local(p)   # (its ground in its own frame)
		var r := local.length()
		if r > pl.radius + pl.shape.top() + m + 10.0 or pl.shape.kind == "gas":
			continue
		if pl.shape.carved_near(local):
			if dungeon != null and dungeon.planet == pl:
				return p   # (in a dungeon: its walls and roof keep the camera in - camera_clear)
			return pl.to_global(pl.shape.push_out(local, m))   # (dug ground: out of its walls - into a pit, a tunnel)
		var under := walker != null and walker.diving and walker.planet == pl   # (diving: the camera goes under the sea with you - down to its floor)
		var g := pl.radius + (pl.shape.height(local / r) if under else pl.ground_at(local)) + m
		if r < g:
			return pl.to_global(local / r * g)
	return p


# --- The camera aboard a ship: in its rooms ----------------------------------------------------------------------------

const ABOARD_KEEP := 0.3   # m the camera's kept clear of a ship's walls, floors and ceilings aboard (its near plane's corners)
const ABOARD_STEP := 0.2   # m between the looks along its line (under the thinnest wall's width with ABOARD_KEEP either side)
const STAIR_KEEP := 0.15   # m in from a stair's sides: its well open over its treads (a wall along one side, often)


## The ship's insides you're walking - your own (CosmosShipInterior), a trader's (CosmosNpcInterior) - or null.
func aboard_deck() -> Node3D:
	if walker == null or not is_instance_valid(walker.deck):
		return null
	var d: Node3D = walker.deck
	return d if d == ship.interior or d is CosmosNpcInterior else null


## The camera's place aboard (CosmosCam._follow_walker): on the line from `pivot` (by your head) to `want`, drawn in to
## where the rooms end (aboard_reach) - never sideways, never through a wall; out past the door, over the ground too.
## (The camera eases back out by itself once there's room again: no jumps passing a doorway, a stair's well.)
func aboard_cam(pivot: Vector3, want: Vector3) -> Vector3:
	var L := pivot.distance_to(want)
	var pos := pivot + (want - pivot) / maxf(L, 0.001) * aboard_reach(pivot, want)
	var d := aboard_deck()
	if d and (d.to_local(pos).z > (d as CosmosNpcInterior).z_aft if d is CosmosNpcInterior else d.to_local(pos).z > float(ShipInteriorLook.RAMP[1])):
		pos = keep_over_ground(pos, 0.6)   # (out past its door: over the ground)
	return pos


## How far the camera may sit from `pivot` (by your head) towards `want` (where it would be) aboard the ship you walk:
## along that line - never sideways - up to the first place that isn't open air of its rooms (ABOARD_KEEP clear of their
## walls, floors and ceilings), its stairwells or its lift's shaft; out past its open door, up to its hull's solid.
## Each room read at its own deck's height - not yours: on a stair the camera's in the space the stair climbs through.
func aboard_reach(pivot: Vector3, want: Vector3) -> float:
	var d := aboard_deck()
	var L := pivot.distance_to(want)
	if d == null or L < 0.01:
		return L
	var plan := _aboard_plan(d)
	var a: Vector3 = d.to_local(pivot)
	var dir: Vector3 = (d.to_local(want) - a) / L
	if not _aboard_open(d, plan, a):
		return 0.0   # (your head itself in a tight spot: the camera at it)
	var s := ABOARD_STEP
	while s < L + ABOARD_STEP:
		var t := minf(s, L)
		if not _aboard_open(d, plan, a + dir * t):
			var lo := t - ABOARD_STEP
			var hi := t
			for k in 4:   # (the edge to 1.25 cm)
				var mid := (lo + hi) * 0.5
				if _aboard_open(d, plan, a + dir * mid):
					lo = mid
				else:
					hi = mid
			return maxf(lo, 0.0)
		s += ABOARD_STEP
	return L


## What aboard_reach reads of deck `d` once a frame: its decks' floors, its stairs, its lift, its door and its hull.
func _aboard_plan(d: Node3D) -> Dictionary:
	var floors: Array = []
	var stairs: Array = []
	if d is CosmosNpcInterior:
		var inn := d as CosmosNpcInterior
		for k in inn.deck_count():
			floors.append(inn.deck_y(k))
			if k >= 1 and not inn.stair_to(k).is_empty():
				stairs.append(inn.stair_to(k))
	else:
		floors = [ShipInteriorLook.FLOOR, ShipInteriorLook.UP]
		stairs = [d.stair_w()]
	var s: Node3D = (d as CosmosNpcInterior).ship if d is CosmosNpcInterior else ship
	return {"floors": floors, "stairs": stairs, "lift": d.lift_w(), "lift_y": float(d.lift_y()), "ship": s,
		"hinge": (d as CosmosNpcInterior).z_aft if d is CosmosNpcInterior else float(ShipInteriorLook.RAMP[1]),
		"open": (d as CosmosNpcInterior).ramp_open() if d is CosmosNpcInterior else bool(d.ramp_down),
		"grid": s.get_meta("hull_grid") if s.has_meta("hull_grid") else null, "door": s.door_box()}


## Deck-space `p` open air the camera may be in (ABOARD_KEEP clear of everything): a deck's room, a stairwell over its
## treads, the lift's shaft over its platform - or out past the open door and clear of the hull.
func _aboard_open(d: Node3D, plan: Dictionary, p: Vector3) -> bool:
	var m := ABOARD_KEEP
	if p.z > float(plan["hinge"]):
		if not bool(plan["open"]):
			return false   # (its door shut: its inside's end)
		var g: CosmosHullGrid = plan["grid"]
		var s: Node3D = plan["ship"]
		return g == null or not g.hits(s.to_local(d.to_global(p)), m, plan["door"])
	for st: Array in plan["stairs"]:   # (over a stair: from its treads up to the ceiling over the deck it climbs to)
		if ShipInteriorLook.over_stair(st, p) and p.x > float(st[0]) + STAIR_KEEP and p.x < float(st[1]) - STAIR_KEEP \
				and p.y > ShipInteriorLook.stair_y(st, p.z) + 0.1 and p.y < float(d.ceiling_y(Vector3(p.x, float(st[5]) + 0.7, p.z))) - m:
			return true
	var lf: Array = plan["lift"]
	if not lf.is_empty() and ShipInteriorLook.in_shaft(lf, p) and p.y > float(plan["lift_y"]) + m and p.y < float(d.ceiling_y(p)) - m:
		return true
	var floors: Array = plan["floors"]
	for k in range(floors.size() - 1, -1, -1):   # (the deck whose floor's under it)
		var y := float(floors[k])
		if p.y < y:
			continue
		if p.y < y + m:
			return false
		var q := Vector3(p.x, y + 0.7, p.z)   # (its rooms read at that deck: clear of a stair's treads)
		var c: Vector3 = d.confine(q, m)
		return absf(c.x - q.x) + absf(c.z - q.z) < 0.01 and p.y < float(d.ceiling_y(q)) - m
	return false


func bodies() -> Array:
	var out: Array = [star]
	out.append_array(planets)
	out.append_array(stations)
	if walker and ship.visible:
		out.append(ship)
	for x in npc_ships:
		if is_instance_valid(x) and not x.dead and x.global_position.distance_to(focus().global_position) < 20000.0:
			out.append(x)
	for lr in lairs:
		if is_instance_valid(lr) and not is_instance_valid(lr.monster):
			out.append(lr)
	for m in monsters:
		if is_instance_valid(m) and not m.dead and m.global_position.distance_to(focus().global_position) < 30000.0:
			out.append(m)
	if gas:
		for w in gas.whales:   # (the sky whales of the gas giant you're in)
			if is_instance_valid(w) and not w.dead:
				out.append(w)
	if mining and is_instance_valid(mining.proxy):
		out.append(mining.proxy)   # (the rock you're mining)
	for list in _towns.values():   # (the towns of the planet you're near)
		for t in list:
			if t != null and is_instance_valid(t):
				out.append(t)
	return out


func label_of(b: Node3D) -> String:
	if b is CosmosPlanet:
		return str(b.rec.get("name", "?"))
	if b is CosmosStation:
		return str(b.record.get("name", "Station"))
	if b is CosmosStar:
		return str(Galaxy.system(system_id).get("name", "Star"))
	if b is CosmosShip:
		return "Your ship"
	if b is CosmosNpcShip:
		return b.label
	if b is CosmosTown:
		return b.title()
	if b is CosmosLair:
		return b.title()
	if b is CosmosMonster or b is CosmosSkyWhale:
		return b.label
	return b.name


func radius_of(b: Node3D) -> float:
	if b is CosmosPlanet:
		return b.radius
	if b is CosmosStar:
		return b.radius
	if b is CosmosStation:
		return b.reach * 0.5
	if b is CosmosNpcShip or b is CosmosMonster or b is CosmosSkyWhale:
		return b.reach
	if b.has_meta("rock_radius"):
		return float(b.get_meta("rock_radius"))
	return 0.0


func system_title() -> String:
	var sys: Dictionary = Galaxy.system(system_id)
	return "%s system - %s" % [sys.get("name", system_id), Galaxy.empire_name(str(sys.get("owner", "")))]


## The nearest planet, and how high over its ground (the HUD's line).
func where_text() -> String:
	if walker and walker.deck == ship.interior:
		return "Aboard your ship" + ("" if ship.state == "landed" else " - in flight")
	if walker and dungeon:
		return "Below %s - in %s" % [dungeon.planet.rec.get("name", ""), dungeon.site.get("name", "the dark")]
	if walker and walker.deck is CosmosNpcInterior:
		var inn := walker.deck as CosmosNpcInterior
		var r: Dictionary = Galaxy.traders.get(str(inn.ship.get("rec_id")), {})
		var who: String = ("the " + str(r["name"])) if r.has("name") else str(inn.ship.get("label")).to_lower()
		return "Aboard %s - %s" % [who, inn.room_at(inn.to_local(walker.global_position))]
	if walker and walker.deck and port_station():
		return "In the hangar of %s" % label_of(port_station())
	if walker:
		var t0: Dictionary = Planets.TYPES.get(str(walker.planet.rec.get("type", "")), {})
		return "On foot on %s (%s)%s" % [walker.planet.rec.get("name", ""), t0.get("label", "planet"), " - diving" if walker.diving else (" - swimming" if walker.swimming else "")]
	var best: CosmosPlanet = null
	var bd := INF
	for pl: CosmosPlanet in planets:
		var d := pl.global_position.distance_to(ship.global_position) - pl.radius
		if d < bd:
			bd = d
			best = pl
	if best == null:
		return ""
	var t: Dictionary = Planets.TYPES.get(str(best.rec.get("type", "")), {})
	var kind := str(t.get("label", "planet"))
	if best.shape.kind == "gas" and bd < best.radius * 0.6:   # (no ground: over its cloud tops, or so deep in its air)
		if bd >= 0.0:
			return "Altitude %s over the cloud tops of %s (%s)" % [CosmosHud._dist(bd), best.rec.get("name", ""), kind]
		return "In the clouds of %s (%s) - %s deep" % [best.rec.get("name", ""), kind, CosmosHud._dist(-bd)]
	if bd < best.radius * 0.6:
		var alt := ship.global_position.distance_to(best.global_position) - best.radius - best.ground_at(best.to_local(ship.global_position))
		return "Altitude %s over %s (%s)" % [CosmosHud._dist(alt), best.rec.get("name", ""), kind]
	return "Nearest: %s (%s) %s" % [best.rec.get("name", ""), kind, CosmosHud._dist(bd)]


## The body nearest the middle of the view.
func pick_target() -> void:
	var fwd := -cam.global_basis.z
	if walker == null and mining:   # (an asteroid under the sights: it, to mine and scan)
		var h: Array = mining.rock_under(cam.global_position, fwd, CosmosMining.SCAN_REACH)
		if not h.is_empty() and not (is_instance_valid(mining.proxy) and target == mining.proxy and mining.field == h[0] and mining.rock == h[1]):
			mining.lock(h[0], h[1])
			return
	var best: Node3D = null
	var bd := 0.0
	for b: Node3D in bodies():
		var d := (b.global_position - cam.global_position).normalized().dot(fwd)
		if d > bd and b != target:
			bd = d
			best = b
	target = best


func _star_heat(delta: float) -> void:
	if star == null or ship.state != "fly":
		ship.heat = 0.0
		return
	var d := ship.global_position.distance_to(star.global_position) - star.radius
	var k := clampf(1.0 - d / (star.radius * HEAT_FROM), 0.0, 1.0)
	ship.heat = k
	if k <= 0.0:
		_heat_warned = false
		return
	if not _heat_warned and k > 0.15:
		_heat_warned = true
		hud.flash("Hull heating - too close to the star")
	ship.burn(HEAT_DPS * k * k * delta)
