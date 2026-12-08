extends TestCase
## Every vessel's people and the river barges' ways (vessel_crew.gd, river_traffic.gd, river_barge.gd, river_boats.gd,
## vessel_space.gd, CosmosSea): the hover barges ten times the oared barges' speed, their headings never swung faster
## than RT.MAX_TURN, no stop but at their stops (and at each a wait, the deck level with the landing within 5 cm),
## their hulls over the water everywhere, two meeting on a river passing in their lanes, their harbour stops clear of
## the piers and the ships' berths; every kind of vessel - a barge, a merchantman, a ferry, a fishing boat, an NPC
## ship in flight - with a helmsman at its helm, still there after 10 s under way; a barge ridden: aboard by its gate,
## carried at full speed, off at its stop, its hull solid from outside, carried over onto new ways with you aboard.

const RT_PATH := "res://scripts/world/sea/river_traffic.gd"
const VS_PATH := "res://scripts/world/sea/vessel_space.gd"
const LOOK_PATH := "res://scripts/world/looks/hover_barge_look.gd"

var _old_system := ""
static var _made := {}


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""


func teardown() -> void:
	Galaxy.current_system = _old_system
	Cosmos.arrive_from = ""


func _amnissos() -> Dictionary:
	if not _made.is_empty():
		return _made
	for r in Cosmos.planet_records(Galaxy.HOME):
		if str(r.get("name", "")) == "Amnissos":
			var sh := PlanetShape.of(r, false)
			var towns := CosmosTown.sites(sh, r, Galaxy.owner_of(str(r.get("system", Galaxy.HOME))))
			sh.set_flats(CosmosTown.flats_of(towns, sh.radius))
			sh.water = PlanetWater.make(sh)
			var ports := SeaPorts.dry(sh, SeaPorts.of(sh, r, towns))
			sh.set_flats(CosmosTown.flats_of(towns, sh.radius) + SeaPorts.flats_of(ports, sh.radius))
			var RT: GDScript = load(RT_PATH)
			_made = {"rec": r, "shape": sh, "towns": towns, "ports": ports, "lines": RT.lines(sh, towns, ports)}
	return _made


## The heading's turn (rad) from `a` to `b` about `up`.
static func _turn(a: Vector3, b: Vector3, up: Vector3) -> float:
	a = (a - up * a.dot(up)).normalized()
	b = (b - up * b.dot(up)).normalized()
	return atan2(up.dot(a.cross(b)), clampf(a.dot(b), -1.0, 1.0))


## Ten times the oared barges' speed in the open; their headings eased (the per-frame turn of river_barge.gd's capped
## heading within RT.MAX_TURN, no jerk); never stalled but at a stop; a wait at each stop.
func test_hover_barges_fast_smooth_never_stuck() -> void:
	var A := _amnissos()
	var RT: GDScript = load(RT_PATH)
	var lines: Array = A["lines"]
	check(not lines.is_empty(), "barges on Amnissos (%d)" % lines.size())
	var top := 0.0
	var worst_rate := 0.0
	var worst_jerk := 0.0
	var worst_raw := 0.0
	var stalls := 0
	var off_way := 0.0
	var dt := 1.0 / 60.0
	for ln: Dictionary in lines:
		check(ln.has("vel"), "%s: a hover barge's way (FMT %d)" % [ln["id"], int(RT.FMT)])
		check(float(ln["stay"]) >= 8.0, "%s: a wait at its stops (%.0f s)" % [ln["id"], float(ln["stay"])])
		for leg in 2:
			for v in (ln["vel"][leg] as PackedFloat32Array):
				top = maxf(top, v)
		# (a round, frame by frame: river_barge.gd's capped heading)
		var t0 := -float(ln["phase"])
		var fw := Vector3.ZERO
		var prev_rate := 0.0
		var last_want := Vector3.ZERO
		var last_move := 0.0
		var last_p := Vector3.INF
		var t := 0.0
		var cyc := float(ln["cycle"])
		while t < cyc:
			var st: Dictionary = RT.state(ln, t0 + t)
			var p: Vector3 = st["pos"]
			var up := p.normalized()
			var want: Vector3 = st["fwd"]
			want = (want - up * want.dot(up)).normalized()
			if fw == Vector3.ZERO:
				fw = want
			if last_want != Vector3.ZERO and not bool(st["moored"]):
				worst_raw = maxf(worst_raw, absf(_turn(last_want, want, up)) / dt)
			last_want = want
			var sw: Array = RT.steer(fw, want, up, prev_rate, dt)
			var nf: Vector3 = sw[0]
			var rate := _turn(fw, nf, up) / dt
			worst_rate = maxf(worst_rate, absf(rate))
			worst_jerk = maxf(worst_jerk, absf(rate - prev_rate))
			prev_rate = rate
			fw = nf
			off_way = maxf(off_way, absf(_turn(fw, want, up)) if not bool(st["moored"]) else 0.0)
			if bool(st["moored"]) or (last_p != Vector3.INF and p.distance_to(last_p) > 0.0005):
				last_move = t
			elif t - last_move > 6.0:
				stalls += 1
				last_move = t
			last_p = p
			t += dt
	print("  hover barges: top speed %.1f m/s (the oared barges': 0.7 .. 5, 2 in still water); its way's turn at most %.2f rad/s a frame, its heading's held to %.2f (jerk %.3f rad/s a frame), at most %.2f rad off its way" % [top, worst_raw, worst_rate, worst_jerk, off_way])
	check(top >= 20.0, "ten times the oared barges' still-water speed and more in the open (%.1f m/s)" % top)
	check(worst_rate <= float(RT.MAX_TURN) + 1e-3, "its heading never swung faster than %.1f rad/s (%.3f)" % [float(RT.MAX_TURN), worst_rate])
	check(worst_jerk <= float(RT.TURN_ACC) * dt + 1e-3, "no snap in its turning: its swing changed %.3f rad/s from one frame to the next at most" % worst_jerk)
	check_lt(off_way, 0.6, "its heading never far off its way's (%.2f rad)" % off_way)
	check_eq(stalls, 0, "never 6 s without way on but at a stop")


## At each stop its deck level with the landing within 5 cm: a city's berth's step (TownCanal's flight), a harbour's
## quay (SeaPorts.QUAY_H); its deck brought there over its last seconds in.
func test_stops_deck_level_with_the_landing() -> void:
	var RT: GDScript = load(RT_PATH)
	var LOOK: GDScript = load(LOOK_PATH)
	var town_h: float = RT.dock_town()
	var best := INF
	for k in int(TownCanal.FLIGHT):
		var h := float(TownCanal.QUAY) - (k + 1) * (float(TownCanal.QUAY) - float(TownPlaces.BED_Y)) / (int(TownCanal.FLIGHT) + 1) - float(TownPlaces.WATER_Y)
		best = minf(best, absf(h - town_h))
	check_lt(best, 0.05, "a city's stop: its deck level with a step (%.3f m off)" % best)
	check_lt(absf(float(RT.dock_h(["port", 0, 0])) - float(SeaPorts.QUAY_H)), 0.05, "a harbour's stop: its deck level with the quay")
	check(town_h >= float(LOOK.DECK_MIN) and town_h <= float(LOOK.DECK_MAX), "within its reach (%.2f m)" % town_h)
	var A := _amnissos()
	for ln: Dictionary in A["lines"]:
		var st: Dictionary = RT.state(ln, -float(ln["phase"]) + 1.0)
		check(bool(st["moored"]) and float(st["dk"]) >= 0.999, "%s: at its stop, its deck at the landing's height" % ln["id"])
		var st2: Dictionary = RT.state(ln, -float(ln["phase"]) + float(ln["stay"]) + float(ln["trip"][0]) * 0.5)
		check(not bool(st2["moored"]) and float(st2["dk"]) < 0.01, "%s: under way, cruising height" % ln["id"])


## Its hull over the water everywhere along its ways: the water to be seen under its four corners never higher than its
## underside less 5 cm (a river's steps in its level, its banks) - its height river_barge.gd's (RT.water_top, eased up
## to 0.3 m behind).
func test_hulls_over_the_water_everywhere() -> void:
	var A := _amnissos()
	var sh: PlanetShape = A["shape"]
	var LOOK: GDScript = load(LOOK_PATH)
	var RT: GDScript = load(RT_PATH)
	var worst := INF
	var where := ""
	for ln: Dictionary in A["lines"]:
		for leg in 2:
			var tr: PackedVector3Array = ln["tracks"][leg]
			var tan: PackedVector3Array = ln["tan"][leg]
			var tw: PackedInt32Array = ln["town"][leg]
			for i in range(0, tr.size(), 2):
				if tw[i] >= 0:
					continue   # (a city's canals: its water level, the same all round)
				var p := tr[i]
				var up := p.normalized()
				var lv := sh.water_level(up)
				if lv == -INF:
					continue
				var top: float = RT.water_top(sh, p, tan[i], LOOK.LEN * 0.5, LOOK.BEAM * 0.5)
				var base := maxf(top, p.length() - sh.radius) if absf(top - lv) <= 8.0 else maxf(lv, p.length() - sh.radius)
				var r := tan[i].cross(up).normalized()
				for c: Vector3 in [tan[i] * LOOK.LEN * 0.5 + r * LOOK.BEAM * 0.5, tan[i] * LOOK.LEN * 0.5 - r * LOOK.BEAM * 0.5, -tan[i] * LOOK.LEN * 0.5 + r * LOOK.BEAM * 0.5, -tan[i] * LOOK.LEN * 0.5 - r * LOOK.BEAM * 0.5]:
					var d := (p + c).normalized()
					var w := sh.water_level(d)
					if w == -INF or w <= sh.height(d):
						continue   # (no water to be seen there: dry land over it)
					var gap := base + float(LOOK.HOVER) - 0.3 - w
					if gap < worst:
						worst = gap
						where = "%s leg %d point %d" % [ln["id"], leg, i]
	print("  the least room under a hull's corner: %.2f m (%s)" % [worst, where])
	check(worst >= 0.05, "the water never up to a hull: %.2f m under its corners at the least (%s)" % [worst, where])


## All of a world's barges sailing together for a full round (as in the game: river_barge.gd's poses, vessel_space.gd's
## giving way and its safety net, every quarter second): their hulls never through each other - meeting head on on a
## river or the sea in their lanes, crossing at a harbour's mouth or pulling out of a city's berth the one giving way -
## and none ever 6 s without way on but at its stops.
func test_barges_pass_each_other() -> void:
	var A := _amnissos()
	var VS: GDScript = load(VS_PATH)
	var BM: GDScript = load("res://scripts/world/sea/barge_meshes.gd")
	var lines: Array = A["lines"]
	var root := Node3D.new()
	tree.root.add_child(root)
	var pl := Node3D.new()   # (a stand-in world: its ways' own water)
	root.add_child(pl)
	var bs: Array = []
	for ln: Dictionary in lines:
		var b: Node3D = load("res://scripts/world/sea/river_barge.gd").new()
		b.setup(pl, ln, BM.barge_now(str(ln["empire"])))
		pl.add_child(b)
		bs.append(b)
	var span := 0.0
	for ln: Dictionary in lines:
		span = maxf(span, float(ln["cycle"]))
	var dt := 0.25
	var meets := 0
	var hits := 0
	var worst := 0.0
	var stalls := 0
	var last := {}
	var t := 0.0
	while t < span * 1.5:
		for b: Node3D in bs:
			b.pose(t)
		VS.step(bs, [], t, dt)
		for b: Node3D in bs:
			b.pose(t)
		for i in bs.size():
			var a: Dictionary = VS.box(bs[i])
			for j in range(i + 1, bs.size()):
				var c: Dictionary = VS.box(bs[j])
				if (a["c"] as Vector3).distance_to(c["c"]) < 20.0:
					meets += 1
					var mv: Vector3 = VS.apart(a, c, -0.2)
					if mv != Vector3.ZERO:
						hits += 1
						worst = maxf(worst, mv.length())
						if hits < 4:
							var dd: Vector3 = (c["c"] as Vector3) - (a["c"] as Vector3)
							print("  %s and %s through each other at t %.1f (%.2f m) side %.2f along %.2f facing %.2f; moored %s %s, yielding %s %s, hold %.1f %.1f cool %.1f %.1f, late %.1f %.1f, town %d %d, speed %.1f %.1f, shove %.2f %.2f dodge %.2f %.2f" % [bs[i].ln["id"], bs[j].ln["id"], t, mv.length(), dd.dot(a["r"]), dd.dot(a["f"]), (a["f"] as Vector3).dot(c["f"]), bs[i].moored(), bs[j].moored(), bs[i].get_meta("yielding", false), bs[j].get_meta("yielding", false), bs[i].get_meta("hold_t", 0.0), bs[j].get_meta("hold_t", 0.0), bs[i].get_meta("hold_cool", 0.0), bs[j].get_meta("hold_cool", 0.0), bs[i].get_meta("late", 0.0), bs[j].get_meta("late", 0.0), bs[i].st.get("town", -1), bs[j].st.get("town", -1), bs[i].st.get("speed", 0.0), bs[j].st.get("speed", 0.0), (bs[i].get_meta("shove", Vector3.ZERO) as Vector3).length(), (bs[j].get_meta("shove", Vector3.ZERO) as Vector3).length(), bs[i].get_meta("dodge", 0.0), bs[j].get_meta("dodge", 0.0)])
		for b: Node3D in bs:
			var id := str(b.ln["id"])
			if b.moored() or not last.has(id) or b.position.distance_to(last[id][0]) > 0.05:
				last[id] = [b.position, t]
			elif t - float(last[id][1]) > 6.0:
				stalls += 1
				last[id] = [b.position, t]
		t += dt
	root.queue_free()
	print("  barges meeting: %d times within 20 m, through each other %d (%.2f m at most); stalled %d" % [meets, hits, worst, stalls])
	check(meets > 0, "barges meet on their ways (%d)" % meets)
	check_eq(hits, 0, "they pass each other - never through each other")
	check_eq(stalls, 0, "none ever 6 s without way on but at its stops")


## A harbour's stop for the barges clear of its piers and of the ships lying at their berths (the widest's beam).
func test_harbour_stops_clear_of_piers_and_ships() -> void:
	var RT: GDScript = load(RT_PATH)
	for kind in ["harbour", "jetty"]:
		for run in [0.0, 20.0, 84.0]:
			var p := {"kind": kind, "run": run, "dir": Vector3.UP, "seed": 1}
			var P := SeaPorts.plan(p)
			var solids: Array = []
			for px: float in P["piers"]:
				solids.append(Rect2(px - SeaPorts.PIER_W * 0.5, SeaPorts.FRONT_Z - 2.0, SeaPorts.PIER_W, float(P["head"]) - SeaPorts.FRONT_Z + 2.0))
			for be: Dictionary in P["berths"]:
				var bw := 7.6 * 1.04 + 1.0
				var x0 := float(be["edge"])
				var x1 := x0 + float(be["side"]) * bw
				solids.append(Rect2(minf(x0, x1), float(be["z"]) - 17.0, absf(x1 - x0), 34.0))
			for slot in 4:
				for r: Rect2 in RT.stop_rects(p, slot):
					for s: Rect2 in solids:
						check(not r.intersects(s), "%s (run %.0f), slot %d: its barges' stop and lanes %s clear of %s" % [kind, run, slot, r, s])
					check(absf(r.position.x) <= float(P["hw"]) + 0.01 and absf(r.end.x) <= float(P["hw"]) + 0.01, "%s slot %d: within the quay's front" % [kind, slot])


## Every kind of vessel with its helmsman at the helm: a hover barge, a merchantman, a ferry, a fishing boat - his place
## at its helm, a child of it (moved with it: after 10 s under way, where he was on it).
func test_every_vessel_has_a_helmsman() -> void:
	var A := _amnissos()
	var RT: GDScript = load(RT_PATH)
	var BM: GDScript = load("res://scripts/world/sea/barge_meshes.gd")
	var VC: GDScript = load("res://scripts/world/life/vessel_crew.gd")
	var root := Node3D.new()
	tree.root.add_child(root)
	# A hover barge (river_barge.gd): its helmsman at the helm console.
	var ln: Dictionary = A["lines"][0]
	var b: Node3D = load("res://scripts/world/sea/river_barge.gd").new()
	b.setup(null, ln, BM.barge_now(str(ln["empire"])))
	root.add_child(b)
	_helm(b, VC, "a hover barge", "console")
	# The sea's ships: their helmsman aft at the tiller.
	var sea: Node = load("res://scripts/world/sea/cosmos_sea.gd").new()
	root.add_child(sea)
	for kind in ["merchant", "ferry", "fisher"]:
		var m := CosmosSea.meshes_now("minoa", kind)
		var s := SeaShip.new()
		s.sea = sea
		var line := {"id": "t_" + kind, "empire": "minoa", "kind": kind, "seed": 7, "name": "Test"}
		s.setup(null, line, m, kind == "fisher")
		root.add_child(s)
		sea._ship_crew(s)
		_helm(s, VC, "a " + kind, "console")
	root.queue_free()
	await tree.process_frame


func _helm(v: Node3D, VC: GDScript, what: String, clip: String) -> void:
	var c: Node3D = VC.of(v)
	check(c != null, "%s: its crew aboard" % what)
	if c == null:
		return
	var spots: Array = c.get_meta("spots", [])
	check(not spots.is_empty() and str(spots[0]["role"]) == "helm", "%s: its helmsman first" % what)
	check_eq(str(spots[0]["clip"]), clip, "%s: at the helm, his hands on it" % what)
	check(c.get_parent() == v, "%s: its crew a child of it (moved with it)" % what)
	# (his model, if the character's made: placed at the helm on the vessel)
	if Stage3D.has_model(CosmosNpc.people_id("minoa", RandomNumberGenerator.new())):
		c._make(0, spots[0])
		var m := c.get_node_or_null("M0") as Node3D
		check(m != null, "%s: its helmsman made" % what)
		if m:
			var before := m.transform
			v.global_transform = Transform3D(Basis(Vector3.UP, 0.7), Vector3(40, 2, -15))
			check(m.transform.is_equal_approx(before) and m.global_position.distance_to(v.to_global(spots[0]["at"])) < 0.01, "%s: still at the helm, moved with it" % what)


## A barge ridden in the game: its helmsman made at its helm and there 10 s on; aboard by its gate at its stop; carried at
## full speed staying put on its deck; its hull solid from outside (from 8 ways); off at its stop onto the landing; carried
## over onto new ways (its world's water made again) with you aboard - still moving.
func test_ride_a_hover_barge() -> void:
	var A := _amnissos()
	var RT: GDScript = load(RT_PATH)
	var VC: GDScript = load("res://scripts/world/life/vessel_crew.gd")
	var ln: Dictionary = {}
	for l: Dictionary in A["lines"]:
		if l["a"][0] == "town" and ln.is_empty():
			ln = l
	check(not ln.is_empty(), "a barge from a city")
	if ln.is_empty():
		return
	var stay := float(ln["stay"])
	var cyc := float(ln["cycle"])
	var t_at := cyc * 40.0 - float(ln["phase"])
	Galaxy.time = t_at + 2.0
	Galaxy.current_system = Galaxy.HOME
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	var pl: CosmosPlanet = null
	for p: CosmosPlanet in c.planets:
		if str(p.rec.get("name", "")) == "Amnissos":
			pl = p
	while Time.get_ticks_msec() - t0 < patience(60000) and not pl.water_ready:
		await tree.process_frame
	var berth: Vector3 = RT.state(ln, Galaxy.time)["pos"]
	c.call("_set_down_on_world", "Amnissos", [berth.x, berth.y + 3.0, berth.z])
	var rv: Node = null
	var b: Node3D = null
	while Time.get_ticks_msec() - t0 < patience(150000):
		Galaxy.time = t_at + 2.0
		await tree.process_frame
		rv = c.get_node_or_null("Sea/Rivers")
		if rv and rv._w.has(pl) and (rv._w[pl]["boats"] as Dictionary).has(str(ln["id"])):
			b = rv._w[pl]["boats"][str(ln["id"])]
			if b.has_meta("hover"):
				break
	check(b != null and b.has_meta("hover"), "its hover barge there at its stop")
	if b == null:
		c.queue_free()
		await tree.process_frame
		return
	while Time.get_ticks_msec() - t0 < patience(150000) and CosmosPlanet.tasks > 0:
		Galaxy.time = t_at + 2.0
		await tree.process_frame
	for i in 90:
		Galaxy.time = t_at + 2.0 + i * 0.01
		await tree.process_frame
	check(b.moored(), "moored at its stop")
	var crew: Node3D = VC.of(b)
	check(crew != null and str((crew.get_meta("spots", []) as Array)[0]["role"]) == "helm", "its helmsman aboard")
	var w := c.walker
	var dy := float(b.deck["y"])
	# Its hull solid from outside: from 8 ways round, at its middle's height - put out of it.
	var hb: AABB = b.hull_box()
	var outs := 0
	w.set_deck(null)
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0   # (round it, off its gates - walked through at a stop)
		var l := Vector3(cos(a) * hb.size.x * 0.3, (hb.position.y + dy) * 0.5, sin(a) * hb.size.z * 0.3)
		w.global_position = b.to_global(l)
		rv._hull_out(w, b)
		var l2: Vector3 = b.to_local(w.global_position)
		if absf(l2.x) >= hb.size.x * 0.5 + 0.4 or absf(l2.z - (hb.position.z + hb.size.z * 0.5)) >= hb.size.z * 0.5 + 0.4:
			outs += 1
	check_eq(outs, 8, "its hull solid from outside: put out of it from 8 ways")
	# Aboard by its gate, from the landing's level; off onto the landing at its stop (the steps' side) - its ground made.
	var deck_h: float = pl.to_local(b.to_global(Vector3(0, dy, 0))).length() - pl.radius
	var t3 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t3 < patience(60000):
		var ok := false
		for sd: float in [-1.0, 1.0]:
			var fh: float = w.floor_at(pl.to_local(b.to_global(Vector3(sd * (SeaShipLook.deck_half(b.deck, 0.0) + 0.45), dy, 0.0))))
			ok = ok or absf(fh - deck_h) < 0.5
		if ok:
			break
		Galaxy.time = t_at + 2.0
		await tree.process_frame
	var off := 0
	for sd: float in [-1.0, 1.0]:
		w.planet = pl
		w.set_deck(b)
		w.global_position = b.to_global(Vector3(sd * (SeaShipLook.deck_half(b.deck, 0.0) - 0.3), dy, 0.0))
		w.set_deck(b)
		w.velocity = b.global_basis.x * sd * 1.2
		rv._walker(0.016)
		if w.deck == null:
			off += 1
			var l3: Vector3 = b.to_local(w.global_position)
			check_lt(absf(l3.y - dy), 0.06, "off onto the landing level with its deck (%.3f m)" % (l3.y - dy))
			w.global_position = b.to_global(Vector3(sd * (SeaShipLook.deck_half(b.deck, 0.0) - 0.4), dy + 0.05, 0.0))
			rv._walker(0.016)
			check(w.deck == b, "back aboard by its gate from the landing")
	check_eq(off, 1, "the landing on one side: stepped off onto it there only")
	# Its helmsman made at the helm, and there under way.
	w.set_deck(b)
	w.global_position = b.to_global(Vector3(0.0, dy, -1.5))
	w.set_deck(b)
	var t1 := Time.get_ticks_msec()
	while crew and crew.get_node_or_null("M0") == null and Time.get_ticks_msec() - t1 < patience(60000):
		await tree.process_frame
	var m0: Node3D = crew.get_node_or_null("M0") if crew else null
	check(m0 != null, "its helmsman made, at the helm")
	# Under way at full speed: you stay where you stood on its deck.
	var lt: PackedFloat32Array = ln["vel"][0]
	var fast := 0
	for i in lt.size():
		if lt[i] > lt[fast]:
			fast = i
	var t_fast := t_at + stay + float((ln["times"][0] as PackedFloat32Array)[fast])
	var at0 := Vector3(0.3, dy, -1.5)
	w.global_position = b.to_global(at0)
	w.set_deck(b)
	w.velocity = Vector3.ZERO
	var drift := 0.0
	for k in 60:
		Galaxy.time = t_fast - 1.0 + k / 60.0
		await tree.process_frame
		if not is_instance_valid(b) or w.deck != b:
			break
		drift = maxf(drift, Vector2(b.to_local(w.global_position).x - at0.x, b.to_local(w.global_position).z - at0.z).length())
	check(is_instance_valid(b) and w.deck == b, "still aboard at %.0f m/s" % lt[fast])
	check_lt(drift, 0.1, "carried with its deck at full speed, no sliding (%.3f m)" % drift)
	if m0 and is_instance_valid(m0):
		check(m0.position.distance_to(crew.get_meta("spots")[0]["at"]) < 0.01, "its helmsman still at the helm 10 s on")
	# Carried over onto new ways (its world's water made again, its lines with it) - you aboard, still moving.
	rv._retire(pl)
	var t2 := Time.get_ticks_msec()
	var k2 := 0
	while Time.get_ticks_msec() - t2 < patience(60000) and not (rv.get_meta("carry", []) as Array).is_empty():
		k2 += 1
		Galaxy.time = t_fast + k2 / 60.0
		await tree.process_frame
	var nb: Variant = w.deck
	check(nb != null and is_instance_valid(nb) and nb != b and (nb as Node).has_meta("hover"), "carried across onto its new barge")
	if nb != null and is_instance_valid(nb):
		var p0: Vector3 = (nb as Node3D).global_position
		for k in 60:
			Galaxy.time = t_fast + (k2 + k) / 60.0 + 0.5
			await tree.process_frame
		check(is_instance_valid(nb) and w.deck == nb, "still aboard it")
		check((nb as Node3D).global_position.distance_to(p0) > 1.0, "and it goes on (%.1f m in a second)" % (nb as Node3D).global_position.distance_to(p0))
	c.queue_free()
	await tree.process_frame
	await tree.process_frame


static var _sea := {}

func _sea_world() -> Dictionary:
	if _sea.is_empty():
		var A := _amnissos()
		var sh: PlanetShape = A["shape"]
		var ports := SeaPorts.sites(sh, A["towns"])
		var routes := SeaRoutes.network(sh, ports)
		_sea = {"shape": sh, "ports": ports, "lines": SeaTraffic.lines(sh, ports, routes), "boats": SeaTraffic.boats(sh, ports)}
	return _sea


## Every sea vessel a hover vessel (hover_ship_look.gd): a skiff, a freighter, a ferry - its pads' light, its hull HOVER
## over the water, its deck and rail, its crew's places (the helmsman first, at a console), seats; its hull solid
## from outside from 8 ways round (CosmosSea._hull_out: put out of it).
func test_hover_ships_every_kind() -> void:
	var root := Node3D.new()
	tree.root.add_child(root)
	var sea: Node = load("res://scripts/world/sea/cosmos_sea.gd").new()
	root.add_child(sea)
	for kind in ["fisher", "merchant", "ferry"]:
		var m := CosmosSea.meshes_now("minoa", kind)
		check(m.has("glow"), "%s: a hover vessel (its pads' and thrusters' light)" % kind)
		var dk: Dictionary = m["deck"]
		check(float(dk.get("hover", 0.0)) >= 0.6, "%s: hovering over the water (%.2f m)" % [kind, float(dk.get("hover", 0.0))])
		check(float(dk["y"]) > float(dk.get("hover", 0.0)), "%s: its deck over its underside" % kind)
		check(not (dk["crew"] as Array).is_empty(), "%s: its crew's places" % kind)
		check(kind == "fisher" or (dk["seats"] as Array).size() >= 2, "%s: seats aboard" % kind)
		var s := SeaShip.new()
		s.sea = sea
		s.setup(null, {"id": "t_" + kind, "empire": "minoa", "kind": kind, "seed": 3, "name": "Test"}, m, kind == "fisher")
		root.add_child(s)
		check(s.has_meta("hover"), "%s: SeaShip knows it hovers" % kind)
		s.global_transform = Transform3D(Basis(Vector3.UP, 0.4), Vector3(20, 0, -30))
		var w := Node3D.new()
		root.add_child(w)
		var outs := 0
		for k in 8:
			var a := TAU * (k + 0.5) / 8.0
			var l := Vector3(cos(a) * float(dk["beam"]) * 0.3, float(dk["y"]) * 0.5, sin(a) * float(dk["len"]) * 0.3)
			w.global_position = s.to_global(l)
			sea._hull_out(w, s)
			var l2 := s.to_local(w.global_position)
			if absf(l2.x) >= float(dk["beam"]) * 0.5 or absf(l2.z) >= float(dk["len"]) * 0.5:
				outs += 1
		check_eq(outs, 8, "%s: its hull solid from outside - put out of it from 8 ways" % kind)
		print("  %s: %.1f x %.1f m, hovering %.2f m, its deck %.2f m; %d crew places, %d seats" % [dk["title"], dk["len"], dk["beam"], dk["hover"], dk["y"], (dk["crew"] as Array).size(), (dk["seats"] as Array).size()])
	root.queue_free()
	await tree.process_frame


## The sea's vessels ten times their sails' and oars' speeds and more, timed by their speed profile: at their cruise on
## the open sea, slow in harbour, never round a bend harder than SeaTraffic.A_LAT, their headings eased (RT.steer: no
## faster than MAX_TURN, no snap), from rest at their berths and back to rest alongside; a place for every moment
## (never jumping further in a second than their speed); old lines brought up to the new timing (retime) carrying on
## where they were.
func test_sea_vessels_fast_and_smooth() -> void:
	var W := _sea_world()
	var RT: GDScript = load(RT_PATH)
	var R: float = (W["shape"] as PlanetShape).radius
	var lines: Array = W["lines"]
	check(not lines.is_empty(), "ships on Amnissos's routes (%d)" % lines.size())
	for kind in SeaTraffic.KINDS:
		var K: Dictionary = SeaTraffic.KINDS[kind]
		print("  %s: %.1f m/s (its sails' and oars': %.1f) - x%.1f" % [K["title"], K["cruise"], K["was"], float(K["cruise"]) / float(K["was"])])
		check(float(K["cruise"]) >= float(K["was"]) * 10.0, "%s: ten times its old speed and more" % kind)
	var dt := 1.0 / 30.0
	for ln: Dictionary in lines:
		var top := 0.0
		var lat := 0.0
		var jump := 0.0
		var rate := 0.0
		var jerk := 0.0
		var fw := Vector3.ZERO
		var w := 0.0
		var prev := {}
		var t0 := -float(ln["phase"]) + 5.0
		var t := t0
		while t < t0 + float(ln["cycle"]):
			var st := SeaTraffic.state(ln, t)
			var up: Vector3 = st["dir"]
			top = maxf(top, absf(float(st["speed"])))
			if not prev.is_empty():
				jump = maxf(jump, (st["dir"] as Vector3).distance_to(prev["dir"]) * R / dt)
				if not st["moored"] and absf(float(st["speed"])) > 1.0:
					var turn := _turn(prev["fwd"], st["fwd"], up) / dt
					lat = maxf(lat, absf(turn * float(st["speed"])))
			if fw == Vector3.ZERO or st["moored"]:
				fw = st["fwd"]
				w = 0.0
			else:
				var sw: Array = RT.steer(fw, st["fwd"], up, w, dt)
				var r := _turn(fw, sw[0], up) / dt
				rate = maxf(rate, absf(r))
				jerk = maxf(jerk, absf(float(sw[1]) - w))
				fw = sw[0]
				w = sw[1]
			prev = st
			t += dt if not st["moored"] else 5.0
		print("  %s (%s): top %.1f m/s, at most %.1f m/s across a second; swung %.2f rad/s at most (the way's turn x speed %.1f m/s2)" % [ln["name"], ln["kind"], top, jump, rate, lat])
		check(top >= float(ln["cruise"]) * 0.7, "%s: near its cruise at sea - as its route's bends and length let it (%.1f of %.1f m/s)" % [ln["name"], top, float(ln["cruise"])])
		check_lt(jump, float(ln["cruise"]) * 1.2 + 1.0, "%s: never jumps" % ln["name"])
		check_lt(lat, float(SeaTraffic.A_LAT) * 2.5 + 1.0, "%s: eased round its bends (%.1f m/s2 across)" % [ln["name"], lat])
		check(rate <= float(RT.MAX_TURN) + 1e-3 and jerk <= float(RT.TURN_ACC) * dt + 1e-3, "%s: its heading swung smoothly (%.2f rad/s, %.3f a frame)" % [ln["name"], rate, jerk])
	# (a line of the sailing ships' timing brought up to the hover ships' - carrying on where it was)
	var ln0: Dictionary = (lines[0] as Dictionary).duplicate(true)
	ln0.erase("fmt")
	for tr: Dictionary in ln0["tracks"]:
		tr.erase("tt")
	var K0: Dictionary = SeaTraffic.KINDS[str(ln0["kind"])]
	var times: Array = []
	var trip: Array = []
	for tr: Dictionary in ln0["tracks"]:
		var tt := SeaTraffic.leg_times(tr, float(K0["was"]))
		times.append(tt)
		trip.append(tt[0] + tt[1] + tt[2] + tt[3])
	ln0["times"] = times
	ln0["trip"] = trip
	ln0["cycle"] = float(ln0["stay"]) * 2.0 + float(trip[0]) + float(trip[1])
	var tm := -float(ln0["phase"]) + 30.0   # (moored, 30 s into its wait)
	var before := SeaTraffic.state(ln0, tm)
	SeaTraffic.retime(ln0, R, tm)
	var after := SeaTraffic.state(ln0, tm)
	check(bool(before["moored"]) and bool(after["moored"]) and absf(float(before["left"]) - float(after["left"])) < 0.01 and int(before["port"]) == int(after["port"]), "retimed at its berth: still there, the same wait left")
	check_eq(int(ln0["fmt"]), int(SeaTraffic.FMT), "retimed: the new timing")
	# (the fishing boats: out and home at their new speed)
	for bt: Dictionary in W["boats"]:
		check(float(bt["cruise"]) >= 32.0, "%s: a quick skiff (%.0f m/s)" % [bt["name"], float(bt["cruise"])])
