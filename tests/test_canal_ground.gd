extends TestCase
## The ground in and over a Minoan town's canals (TownCanal, CosmosTown.walk_floor, Cosmos.town_floor): walked
## every 0.25 m - along each canal's bed both ways (on under the crossings' vaults and the footbridges), across it
## from quay to quay (off the quay's edge into the water, down and up its steps), over the streets carried on the
## vaults - you never end up under its bed or under the paving (the void of the ground dug out under them); one
## fallen under the bed (an older town's gap) stood back on it. And the river barges with people standing on them
## pass under every vault and bridge and touch nothing: the canals deep and wide enough for them
## (TownPlaces.HEADROOM; hover_barge_look.gd's numbers).

const SEEDS := [1, 4, 9, 2687793323]
const DS := 0.25                 # m between the points walked


## A town as built (CosmosTown._make) - its solids, its water - and the world's ground under it: the town's level
## ground, dug out under its canals (TownPlaces.ground's rects, PlanetShape's flats: DIG down).
func _town(kind: String, seed: int, river: bool, cold := false) -> Dictionary:
	var m := CosmosTown._make(kind, seed, "minoa", [false], cold, false, river)
	var t := CosmosTown.new()
	t._solids = m["solids"]
	t._grid = m["grid"]
	t.wet = m["wet"]
	t.set_meta("canal_bed", float(m.get("canal_bed", -3.5)))
	t.set_meta("canal_v", int(m.get("canal_v", 0)))
	t.set_meta("canal_mended", true)
	var cns := TownCanal.plan(kind, "minoa", seed, river)
	t.set_meta("canal_floors", TownCanal.floors(cns))
	var dug: PackedFloat32Array = TownPlaces._dug(cns)
	return {"t": t, "cns": cns, "dug": dug, "m": m}


func _ground(T: Dictionary, x: float, z: float) -> float:
	var dug: PackedFloat32Array = T["dug"]
	for i in range(0, dug.size(), 4):
		if x >= dug[i] and z >= dug[i + 1] and x <= dug[i + 2] and z <= dug[i + 3]:
			return -TownPlaces.DIG
	return 0.0


## Walks `pts` (town-local x z, in order) from height `y0` every DS m: down onto what's under the feet, up a step
## (CosmosSolids.STEP) - the walker's floor (its world's ground, the town's: walk_floor); a wall (CosmosSolids.push)
## ends the walk there. The faults: where it ended up under the bed (in the water) or under the paving (out of it).
func _walk(T: Dictionary, pts: Array, y0: float, tag: String) -> Array:
	var t: CosmosTown = T["t"]
	var bad: Array = []
	var y := y0
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := maxi(1, ceili(a.distance_to(b) / DS))
		for k in n + 1:
			var q := a.lerp(b, float(k) / n)
			var p := Vector3(q.x, y, q.y)
			if t.push(p, 0.3).length() > 0.01:
				return bad   # (a wall - a parapet, the canal's side, a boat: held there)
			var f := maxf(_ground(T, q.x, q.y), t.walk_floor(p))
			y = f   # (fallen onto it - or stepped up onto it)
			var pit := t.in_canal(p)
			var low := TownPlaces.BED_Y - 0.05 if pit else TownCanal.QUAY - 0.1
			if y < low:
				bad.append("%s: at (%.2f, %.2f) %s, %.2f under its %s" % [tag, q.x, q.y, "in the water" if pit else "on the paving", low - y, "bed" if pit else "paving"])
				y = low + 0.05
	return bad


## Each canal's walks (its bed both ways and on under the vaults, across it, its steps up, the vaults' streets).
func _walks(T: Dictionary, tag: String) -> Array:
	var bad: Array = []
	var t: CosmosTown = T["t"]
	for ci in (T["cns"] as Array).size():
		var cn: Dictionary = T["cns"][ci]
		var c: float = cn["c"]
		var hw: float = cn["hw"]
		var a0: float = cn["a0"]
		var a1: float = cn["a1"]
		var e0 := a0 - (4.0 if float(cn["x0"][1]) > 0.0 else -TownCanal.WALL - 0.3)   # (on under a vault at an open end - not out into the river's cut)
		var e1 := a1 + (4.0 if float(cn["x1"][1]) > 0.0 else -TownCanal.WALL - 0.3)
		if not bool(cn["open"][0]):
			e0 = a0 + TownCanal.WALL + 0.3
		if not bool(cn["open"][1]):
			e1 = a1 - TownCanal.WALL - 0.3
		var P := func(a: float, v: float) -> Vector2:
			var p := TownCanal.at(cn, a, v)
			return Vector2(p.x, p.z)
		var ct := "%s canal %d" % [tag, ci]
		# Along its bed, both ways - under its footbridge, on under the vaults at its open ends.
		for v: float in [-hw * 0.5, 0.0, hw * 0.5]:   # (clear of its moored boats by its walls)
			bad += _walk(T, [P.call(e0, c + v), P.call(e1, c + v)], TownPlaces.BED_Y + 0.05, ct + " along its bed")
			bad += _walk(T, [P.call(e1, c + v), P.call(e0, c + v)], TownPlaces.BED_Y + 0.05, ct + " along its bed back")
		# Across, quay to quay and back: at its steps (off the quay into the water there), its bridge, its ends, between.
		var across: Array = [float(cn["bridges"][0]), (a0 + a1) * 0.5, a0 + 1.0, a1 - 1.0]
		for st: Array in cn["steps"]:
			across += [float(st[0]) + 0.3, float(st[0]) + float(st[2]) * 3.0, float(st[0]) + float(st[2]) * (TownCanal.FLIGHT - 1)]
		var reach := hw + TownCanal.WALL + 2.0
		for u: float in across:
			bad += _walk(T, [P.call(u, c - reach), P.call(u, c + reach)], TownCanal.QUAY, ct + " across at %.1f" % u)
			bad += _walk(T, [P.call(u, c + reach), P.call(u, c - reach)], TownCanal.QUAY, ct + " across back at %.1f" % u)
		# Up its steps out of the water: along the flight from its foot, then off its top onto the quay.
		for st: Array in cn["steps"]:
			var sa: float = st[0]
			var sd: float = st[1]
			var v := c + sd * (hw - 0.4)
			var foot := sa + float(st[2]) * TownCanal.FLIGHT + 0.6
			var path: Array = [P.call(foot, v), P.call(sa + 0.25, v), P.call(sa + 0.25, c + sd * (hw + TownCanal.WALL + 0.8))]
			var y := TownPlaces.BED_Y + 0.05
			bad += _walk(T, path, y, ct + " up its steps")
			var end: Vector2 = path[2]
			var top := t.walk_floor(Vector3(end.x, TownCanal.QUAY, end.y))
			var up := _climb(T, path)
			if up < -0.1:
				bad.append("%s: up its steps - left at %.2f, not out on the quay (%.2f)" % [ct, up, top])
	# The streets over the vaults: across each, both ways - on their decks, never into the water under them.
	for v: Dictionary in TownCanal.vaults(T["cns"]):
		var r: Rect2 = v["r"]
		var mid := r.get_center()
		for off: float in [-1.5, 0.0, 1.5]:
			bad += _walk(T, [Vector2(r.position.x - 1.0, mid.y + off), Vector2(r.end.x + 1.0, mid.y + off)], TownCanal.QUAY, "%s vault %s across x" % [tag, mid])
			bad += _walk(T, [Vector2(mid.x + off, r.end.y + 1.0), Vector2(mid.x + off, r.position.y - 1.0)], TownCanal.QUAY, "%s vault %s across z" % [tag, mid])
	return bad


## Where a walk up a flight ends (its height).
func _climb(T: Dictionary, pts: Array) -> float:
	var t: CosmosTown = T["t"]
	var y := TownPlaces.BED_Y + 0.05
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := maxi(1, ceili(a.distance_to(b) / DS))
		for k in n + 1:
			var q := a.lerp(b, float(k) / n)
			y = maxf(_ground(T, q.x, q.y), t.walk_floor(Vector3(q.x, y, q.y)))
	return y


func test_walked_in_and_over_every_canal() -> void:
	var walked := 0
	for seed: int in SEEDS:
		for kind in ["city", "village"]:
			for river: bool in [false, true]:
				if kind == "village" and river:
					continue
				var T := _town(kind, seed, river)
				if (T["cns"] as Array).is_empty():
					(T["t"] as Node).free()
					continue
				walked += 1
				var bad := _walks(T, "%s %d%s" % [kind, seed, " (rivers)" if river else ""])
				check(bad.is_empty(), "%s %d%s: never under its bed or its paving - %d faults %s" % [kind, seed, " (rivers)" if river else "", bad.size(), bad.slice(0, 6)])
				(T["t"] as Node).free()
	check(walked >= 6, "towns with canals walked (%d)" % walked)


## A frozen world's canals: their ice walked on, the same ground round them.
func test_walked_on_ice() -> void:
	var T := _town("city", 4, false, true)
	var bad := _walks(T, "city 4 (ice)")
	check(bad.is_empty(), "on ice: never under its bed or its paving - %d faults %s" % [bad.size(), bad.slice(0, 6)])
	(T["t"] as Node).free()


## Under its bed (fallen through an older town's gap, or set down there): its bed is the floor - stood back on it.
func test_fallen_under_the_bed_stood_back_on_it() -> void:
	var T := _town("city", 2687793323, true)
	var t: CosmosTown = T["t"]
	var n := 0
	for pit: Rect2 in TownCanal.floors(T["cns"])["pits"]:
		var q := pit.get_center()
		var f := t.walk_floor(Vector3(q.x, TownPlaces.BED_Y - 1.4, q.y))
		check(absf(f - TownPlaces.BED_Y) < 0.05 or f > TownPlaces.BED_Y, "under the bed at %s: its bed under the feet (%.2f)" % [q, f])
		n += 1
	check(n > 10, "its stretches and the water under its vaults (%d)" % n)
	t.free()


## The hover barge's numbers (hover_barge_look.gd - once it's there; else the ones TownPlaces was made for).
func _barge() -> Dictionary:
	var B := {"LEN": 11.0, "BEAM": 2.8, "HOVER": 0.7, "HEAD": 3.0}
	if ResourceLoader.exists("res://scripts/world/looks/hover_barge_look.gd"):
		var s: Script = load("res://scripts/world/looks/hover_barge_look.gd")
		var k: Dictionary = s.get_script_constant_map() if s else {}
		for n in ["LEN", "BEAM", "HOVER"]:
			if k.has(n):
				B[n] = float(k[n])
		if k.has("DECK_Y"):
			B["HEAD"] = maxf(B["HEAD"], float(k["DECK_Y"]) + 1.85)
	return B


func test_the_barges_pass_under_every_vault_and_bridge() -> void:
	var B := _barge()
	check(TownPlaces.BOAT_HEAD >= float(B["HEAD"]) - 0.01, "the canals made for the barge as it is: someone on its deck %.2f m over the water (TownPlaces.BOAT_HEAD %.2f)" % [B["HEAD"], TownPlaces.BOAT_HEAD])
	check(TownPlaces.SOFFIT_Y - TownPlaces.WATER_Y >= 3.8 - 0.01, "a vault's underside 3.8 m over the water at least (%.2f)" % (TownPlaces.SOFFIT_Y - TownPlaces.WATER_Y))
	var top := TownPlaces.WATER_Y + float(B["HEAD"])
	var foot := TownPlaces.WATER_Y + float(B["HOVER"])
	for seed: int in SEEDS:
		var T := _town("city", seed, true)
		var t: CosmosTown = T["t"]
		var cns: Array = T["cns"]
		var ways: Array = []   # [[centre (x z), heading (x z)]...] - where a barge's middle goes
		for cn: Dictionary in cns:
			check(float(cn["hw"]) * 2.0 >= float(B["BEAM"]) * 2.0 + 1.2 - 0.01, "seed %d: two barges pass (%.1f m of water)" % [seed, float(cn["hw"]) * 2.0])
			for m: float in cn["bridges"]:
				for k in 21:
					var tt := lerpf(-float(cn["hw"]), float(cn["hw"]), k / 20.0)
					check_lt(TownPlaces.WATER_Y + TownPlaces.HEADROOM - 0.01, TownCanal.arch_under(cn, tt, TownCanal.QUAY + TownCanal._rise(cn)), "seed %d: a footbridge's underside 3.8 m over the water at %.1f across" % [seed, tt])
			# (along it: in the middle, and two passing - from end to end, its boat's ends within its water)
			var dir3 := TownCanal.at(cn, 1.0, 0.0) - TownCanal.at(cn, 0.0, 0.0)
			var dir := Vector2(dir3.x, dir3.z)
			var u0 := float(cn["a0"]) + float(B["LEN"]) * 0.5 + (0.0 if bool(cn["open"][0]) else TownCanal.WALL + 0.3)
			var u1 := float(cn["a1"]) - float(B["LEN"]) * 0.5 - (0.0 if bool(cn["open"][1]) else TownCanal.WALL + 0.3)
			for off: float in TownCanal.lanes(cn, float(B["BEAM"])) + [0.0]:
				var u := u0
				while u <= u1:
					var p := TownCanal.at(cn, u, float(cn["c"]) + off)
					ways.append([Vector2(p.x, p.z), dir])
					u += 0.5
		# (through the crossings: straight on under them, and round their basins' corners on TURN_R)
		for v: Dictionary in TownCanal.vaults(cns):
			var ctr: Vector2 = v["c"]
			var arms: Array = v["arms"]
			for a: Vector2 in arms:
				for b: Vector2 in arms:
					if a.dot(b) < -0.9:
						for k in 41:
							ways.append([ctr + a * lerpf(-6.0, 6.0, k / 40.0), -a])
					elif absf(a.dot(b)) < 0.1 and bool(v.get("basin", false)):
						var P := ctr + (a + b) * float(v["hw"])
						for k in 31:
							var th := PI * 0.5 * k / 30.0
							var at := P - b * TownCanal.TURN_R * cos(th) - a * TownCanal.TURN_R * sin(th)
							var hd := (b * sin(th) - a * cos(th)).normalized()
							ways.append([at, hd])
		var hits: Array = []
		for wy: Array in ways:
			var c: Vector2 = wy[0]
			var d: Vector2 = wy[1]
			var nrm := Vector2(-d.y, d.x)
			# (its hull's footprint, and anyone standing on it: from its foot over the water to their heads)
			for u: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
				for w: float in [-0.5, 0.0, 0.5]:
					var q := c + d * u * float(B["LEN"]) + nrm * w * float(B["BEAM"])
					var lid := _overhead(cns, q)
					if top > lid:
						hits.append("seed %d: at (%.1f, %.1f) its people's heads %.2f over an underside" % [seed, q.x, q.y, top - lid])
					for y: float in [foot, (foot + top) * 0.5, top]:
						if _solid_at(t, Vector3(q.x, y, q.y)):
							hits.append("seed %d: at (%.1f, %.2f, %.1f) into the town's stone (its middle at %s going %s)" % [seed, q.x, y, q.y, c, d])
		check(ways.size() > 500, "seed %d: the barges' ways looked along (%d)" % [seed, ways.size()])
		check(hits.is_empty(), "seed %d: the barges touch nothing - %d hits %s" % [seed, hits.size(), hits.slice(0, 6)])
		t.free()


## The lowest underside over town-local `q` at a canal: a vault's deck, a footbridge's arch - INF if open sky.
func _overhead(cns: Array, q: Vector2) -> float:
	var lid := INF
	for v: Dictionary in TownCanal.vaults(cns):
		if (v["r"] as Rect2).has_point(q):
			lid = minf(lid, TownPlaces.SOFFIT_Y)
	for cn: Dictionary in cns:
		var p := Vector3(q.x, 0, q.y)
		var along := p.x if int(cn["ax"]) == 0 else p.z
		var across := (p.z if int(cn["ax"]) == 0 else p.x) - float(cn["c"])
		for m: float in cn["bridges"]:
			var bw := 2.6 if bool(cn["city"]) else 1.8
			if absf(along - m) <= bw * 0.5 and absf(across) < float(cn["hw"]):
				lid = minf(lid, TownCanal.arch_under(cn, across, TownCanal.QUAY + TownCanal._rise(cn)))
	return lid


func _solid_at(t: CosmosTown, p: Vector3) -> bool:
	for i in t._cell(p):
		var s = t._solids[i]
		if s is AABB:
			if (s as AABB).grow(-0.01).has_point(p):
				return true
		else:
			var pr: CosmosSolids.Prism = s
			if pr.rect.has_point(Vector2(p.x, p.z)) and pr.has(p.x, p.z) and p.y > pr.y0 and p.y < pr.top_at(p.x, p.z):
				return true
	return false


# --- The real walker, on Amnissos (the canal city Mochlos - where the user fell) ----------------------------------

func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func test_walker_in_mochlos_canals() -> void:
	Galaxy.current_system = Galaxy.HOME
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	var pl: CosmosPlanet = null
	var site: Dictionary = {}
	for p: CosmosPlanet in c.planets:
		for s: Dictionary in p.towns:
			if str(s.get("empire", "")) == "minoa" and str(s.get("kind", "")) == "city":
				if pl == null or str(s.get("name", "")) == "Mochlos":
					pl = p
					site = s
	check(pl != null, "a Minoan city in the home system")
	if pl == null:
		c.queue_free()
		await _frames(3)
		return
	var fr: Transform3D = CosmosTown.frame(site, pl.radius)
	var at0 := fr * Vector3(0, 2, 0)
	c.call("_set_down_on_world", str(pl.rec.get("name", "")), [at0.x, at0.y, at0.z])
	var w: CosmosWalker = c.walker
	var town: CosmosTown = null
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < patience(120000):
		await tree.process_frame
		town = c.town_at(pl, w.global_position) if w else null
		if town and town.built and CosmosPlanet.tasks == 0 and not town.has_meta("remake"):
			break
	check(town != null and town.built, "the city built round you")
	if town == null or not town.built:
		c.queue_free()
		await _frames(3)
		return
	var cns: Array = TownCanal.plan("city", "minoa", int(site["seed"]), pl.shape.water != null)
	var falls: Array = []
	var walks := 0
	for ci in cns.size():
		var cn: Dictionary = cns[ci]
		var hw: float = cn["hw"]
		# (along its bed from end to end and on under the vaults; then straight across it, off the quay into it)
		var ea := float(cn["a0"]) - (3.0 if float(cn["x0"][1]) > 0.0 else -1.0)   # (on under a vault - not out into the river's cut)
		var eb := float(cn["a1"]) + (3.0 if float(cn["x1"][1]) > 0.0 else -1.0)
		var ways: Array = [[TownCanal.at(cn, ea, float(cn["c"]) + hw * 0.5), TownCanal.at(cn, eb, float(cn["c"]) + hw * 0.5), TownPlaces.BED_Y + 0.1],
			[TownCanal.at(cn, (float(cn["a0"]) + float(cn["a1"])) * 0.5 + 2.0, float(cn["c"]) - hw - 2.0), TownCanal.at(cn, (float(cn["a0"]) + float(cn["a1"])) * 0.5 + 2.0, float(cn["c"]) + hw * 0.6), 0.3]]
		for way: Array in ways:
			var a: Vector3 = way[0]
			var b: Vector3 = way[1]
			var start := pl.to_local(town.to_global(Vector3(a.x, float(way[2]), a.z)))
			w.velocity = Vector3.ZERO
			w.global_position = pl.to_global(start)
			var ga := town.to_global(Vector3(a.x, 0.0, a.z))
			var gb := town.to_global(Vector3(b.x, 0.0, b.z))
			var up := (w.global_position - pl.global_position).normalized()
			var f := (gb - ga)
			f = (f - up * f.dot(up)).normalized()
			w.heading = f
			w.facing = f
			w.global_basis = Basis.looking_at(f, up)
			if w.cosmos and w.cosmos.cam:
				w.cosmos.cam.global_basis = w.global_basis
			w.drive = {"move": Vector2(0, 1), "run": false}
			walks += 1
			for i in 900:
				w._process(1.0 / 30.0)
				var tl := town.to_local(w.global_position)
				if tl.y < TownPlaces.BED_Y - 0.1:
					falls.append("canal %d: at (%.1f, %.1f) %.2f - under its bed" % [ci, tl.x, tl.z, tl.y])
					break
				if Vector2(tl.x - b.x, tl.z - b.z).length() < 0.6:
					break
			w.drive = {}
	check(walks >= 16, "walks in its canals (%d)" % walks)
	check(falls.is_empty(), "never under a canal's bed: %d falls %s" % [falls.size(), falls.slice(0, 6)])
	# Made again in place (its canals built as an older FLOOR_V had them - a running game's): you, standing in the
	# water on its bed, held there all the while; the town never let go (built), its new canals in at the end.
	var cn0: Dictionary = cns[0]
	var bed_at := TownCanal.at(cn0, (float(cn0["a0"]) + float(cn0["a1"])) * 0.5, float(cn0["c"]))
	w.velocity = Vector3.ZERO
	w.global_position = town.to_global(Vector3(bed_at.x, TownPlaces.BED_Y + 0.05, bed_at.z))
	for i in 10:
		await tree.process_frame
	town.set_meta("canal_v", 0)
	var held := true
	var always := true
	var began := false
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < patience(60000):
		await tree.process_frame
		began = began or town.has_meta("remake")
		always = always and town.built
		var tl := town.to_local(w.global_position)
		if tl.y < TownPlaces.BED_Y - 0.1:
			held = false
		if began and not town.has_meta("remake"):
			break
	check(began, "an older town made again")
	check(always, "never let go while made again")
	check(held, "you held on its bed all the while")
	check_eq(int(town.get_meta("canal_v", 0)), TownCanal.FLOOR_V, "its canals as they are now")
	check(town.get_children().filter(func(ch): return ch is MeshInstance3D).size() > 0, "its meshes in")
	c.queue_free()
	await _frames(3)


## A jar, an amphora, a cup: seen from above into its mouth there's always a face turned to you - no hole through to the
## ground - and the inside takes nothing from the dice (a town stays laid out as it was).
func test_open_pots_have_insides() -> void:
	for deep: float in [0.0, 0.45]:
		var b := CosmosTown.Builder.new()
		b.nat = null
		b.rng.seed = 3
		var prof := [Vector2(0.2, 0.0), Vector2(0.45, 0.6), Vector2(0.23, 1.25), Vector2(0.28, 1.4)]
		b.pot(Vector3(5, 2, 5), prof, 10, [CosmosTown.JAR, CosmosTown.JAR, CosmosTown.TRIM], deep)
		var after := b.rng.randf()
		b.rng.seed = 3
		b.lathe(Vector3(5, 2, 5), prof, 10, [CosmosTown.JAR, CosmosTown.JAR, CosmosTown.TRIM], false)
		check_eq(after, b.rng.randf(), "the dice as they were")
		var c := CosmosTown.Builder.new()
		c.nat = null
		c.pot(Vector3(5, 2, 5), prof, 10, CosmosTown.JAR, deep)
		for slant: float in [0.0, 0.3, 0.8]:
			for r: float in [0.0, 0.1, 0.2]:
				var to := Vector3(5 + r, 3.4, 5.02)
				var dir := Vector3(slant, -1, 0.1).normalized()
				var hit := 0
				for i in range(0, c.idx.size(), 3):
					var p0: Vector3 = c.verts[c.idx[i]]
					var p1: Vector3 = c.verts[c.idx[i + 1]]
					var p2: Vector3 = c.verts[c.idx[i + 2]]
					if (p1 - p0).cross(p2 - p0).dot(dir) > 0.0 and Geometry3D.ray_intersects_triangle(to, dir, p0, p1, p2) != null:   # (its front: clockwise)
						hit += 1
				check(hit > 0, "a face to see at slant %.1f, %.1f out, deep %.2f" % [slant, r, deep])
