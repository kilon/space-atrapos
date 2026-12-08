extends TestCase
## A station port's warehouse (scripts/world/station/warehouse.gd, its look warehouse_look.gd) for you on foot: its
## doors open as you come to them (either side) and shut after you've gone; you walk in through the open doorway, not
## through its shut doors, its walls, its rack, its office's partitions or its hover loaders (parked or moving); its
## office in the back corner - clear of the loaders' places and ways - with its foreman at the desk, talked to from
## inside; its look with no two faces in one plane (the leaves in two tracks, a floor plate over the hall's marks); and
## an older warehouse remaking itself (live code).

const WH := "res://scripts/world/station/warehouse.gd"
const WLOOK := "res://scripts/world/looks/warehouse_look.gd"
const DT := 1.0 / 30.0

var _old_system := ""


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""


func teardown() -> void:
	Galaxy.current_system = _old_system


func _cosmos(sid := "atrapos") -> Cosmos:
	Galaxy.current_system = sid
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


## Docked, the port built and its people in, the warehouse made; you on foot (held still: placed by hand).
func _ashore(c: Cosmos) -> Node3D:
	c.dry_run = true
	check(c.request_dock(true), "a pad granted")
	for k in 900:
		c._docking(DT)
		c.ship._process(DT)
		if c.docked and c._dock.is_empty():
			break
	if not check(c.docked and c.hangar != null, "docked: in the port"):
		return null
	for k in patience(400):
		await tree.process_frame
		if c.hangar.built and c.hangar._spawned >= c.hangar._staff.size():
			break
	var wh: Node3D = (load(WH) as GDScript).call("of", c.hangar)
	wh.process_mode = Node.PROCESS_MODE_DISABLED   # (stepped by hand)
	c.disembark()
	if c.walker:
		c.walker.process_mode = Node.PROCESS_MODE_DISABLED
		c.walker.set_physics_process(false)
	return wh


## Where confine puts port-local `p` (you: the walker's margin).
func _moved(c: Cosmos, p: Vector3) -> float:
	var q: Vector3 = c.hangar.confine(p, 0.45)
	return Vector2(q.x - p.x, q.z - p.z).length()


func test_its_doors_open_for_you_and_let_you_through() -> void:
	var c := await _cosmos()
	var wh := await _ashore(c)
	if wh == null or c.walker == null:
		c.queue_free()
		return
	var WL := load(WLOOK) as GDScript
	var hz: float = float(WL.get("DEEP")) * 0.5
	var w := c.walker
	var at := func(l: Vector3) -> void: w.global_position = c.hangar.to_global(wh.call("to_port", l))
	var run := func(s: float) -> void:
		for k in int(s / DT):
			wh.call("_process", DT)
	# Far off: shut.
	at.call(Vector3(0, 0, -hz - 30.0))
	run.call(8.0)
	check(float(wh.get("door_k")) < 0.01, "shut with no one near")
	# Shut: a wall to your feet across the doorway.
	var leaf_z: float = (WL.call("leaf_at", 1.0, 0.0) as Vector3).z
	for x: float in [-4.0, -1.0, 0.0, 1.0, 4.0]:
		check(_moved(c, wh.call("to_port", Vector3(x, 0, leaf_z))) > 0.2, "shut leaves stop you (x %.0f)" % x)
	# Coming to it from outside: they open.
	at.call(Vector3(1.5, 0, -hz - 6.0))
	run.call(4.0)
	check(bool(wh.call("is_open")), "open for you, coming from outside (%.2f)" % float(wh.get("door_k")))
	# Open: a straight walk from outside in, nothing in the way.
	var clear := true
	for k in 41:
		var p: Vector3 = wh.call("to_port", Vector3(1.0, 0, lerpf(-hz - 6.0, -hz + 6.0, k / 40.0)))
		if _moved(c, p) > 0.02:
			clear = false
	check(clear, "through the open doorway you walk in")
	check(absf(float(c.hangar.floor_y(wh.call("to_port", Vector3(0, 0, 0)))) - float(WL.get("FLOOR_T"))) < 0.001, "its floor plate under you inside")
	var out_y := float(c.hangar.floor_y(wh.call("to_port", Vector3(0, 0, -hz - 6.0))))   # (a palace's hall: its walks' floor, station space back to the port's - level 0 to a float's rounding)
	check(absf(out_y) < 0.001, "the hall's floor outside (%.4f)" % out_y)
	# Inside, by the doorway: they stay open; far in, they shut after a while.
	at.call(Vector3(-1.0, 0, -hz + 4.0))
	run.call(10.0)
	check(bool(wh.call("is_open")), "held open while you're in its doorway")
	at.call(Vector3(0, 0, 3.0))
	run.call(float(wh.get("LINGER")) + float(wh.get("OPEN_TIME")) + 1.0)
	check(float(wh.get("door_k")) < 0.01, "shut once you're well inside")
	check(_moved(c, wh.call("to_port", Vector3(0.5, 0, leaf_z))) > 0.2, "shut again: no way out through them")
	# Coming to it from inside: they open for you to go out.
	at.call(Vector3(-2.0, 0, -hz + 5.0))
	run.call(4.0)
	check(bool(wh.call("is_open")), "open for you, from inside")
	at.call(Vector3(0, 0, -hz - 40.0))
	run.call(float(wh.get("LINGER")) + float(wh.get("OPEN_TIME")) + 1.0)
	check(float(wh.get("door_k")) < 0.01, "shut behind you after you've gone")
	c.queue_free()
	await tree.process_frame


func test_solid_inside_its_rack_its_office_its_loaders() -> void:
	var c := await _cosmos()
	var wh := await _ashore(c)
	if wh == null:
		c.queue_free()
		return
	var WL := load(WLOOK) as GDScript
	var x1: float = float(WL.get("LEN")) * 0.5 - float(WL.get("WALL"))
	var z1: float = float(WL.get("DEEP")) * 0.5 - float(WL.get("WALL"))
	var ox: float = WL.get("OFF_X0")
	var oz: float = WL.get("OFF_Z0")
	var door: Vector2 = WL.get("OFF_DOOR")
	check(_moved(c, wh.call("to_port", Vector3(0, 0, float(WL.get("RACK_Z"))))) > 0.5, "its rack stops you")
	check(_moved(c, wh.call("to_port", Vector3(ox, 0, (oz + z1) * 0.5))) > 0.2, "its office's glazed side stops you")
	check(_moved(c, wh.call("to_port", Vector3((door.y + x1) * 0.5, 0, oz))) > 0.2, "its office's front stops you")
	var mid := (door.x + door.y) * 0.5
	var through := true
	for k in 21:
		if _moved(c, wh.call("to_port", Vector3(mid, 0, lerpf(oz - 1.5, oz + 1.5, k / 20.0)))) > 0.02:
			through = false
	check(through, "through its office's doorway you walk in")
	var dp: Vector3 = wh.call("to_port", WL.get("DESK"))
	check(_moved(c, dp) > 0.2, "its desk stops you")
	check(_moved(c, wh.call("to_port", Vector3(15.9, 0, 8.0))) < 0.02, "the floor between the rack's end and the office walkable")
	# Its loaders: solid, parked and on the move.
	c._port_loader()
	await tree.process_frame
	await tree.process_frame
	var ld := c.hangar.get_node_or_null("Loader") as Node3D
	if not check(ld != null and ld.has_method("_discs"), "the port's hover loaders made"):
		c.queue_free()
		return
	var crew: Array = ld.call("crew")
	for h in crew:
		h.process_mode = Node.PROCESS_MODE_DISABLED
	var parked := true
	var inward: Vector3 = wh.call("inward")
	for h: Node3D in crew:   # (walked at from the aisle, a step at a time: never into its footprint)
		var p := h.position + inward * 5.0
		var closest := INF
		for k in 60:
			p = c.hangar.confine(p + (h.position - p).normalized() * minf(0.1, p.distance_to(h.position)), 0.45)
			for d: Array in h.call("_discs"):
				closest = minf(closest, Vector2(p.x - (d[0] as Vector3).x, p.z - (d[0] as Vector3).z).length() - float(d[1]))
		if closest < 0.3:
			parked = false
	check(parked, "parked loaders stop you (kept off their footprints)")
	var mover: Node3D = crew[crew.size() - 1]
	mover.position = wh.call("door_out", 0.0) + (wh.call("door_out", 0.0) - wh.call("door_in", 0.0)).normalized() * 8.0
	var p0 := mover.position
	var pushed := true
	for k in 30:
		mover.call("step", DT)
		wh.call("_process", DT)
		var mid_d: Vector3 = (mover.call("_discs") as Array)[1][0]
		if _moved(c, Vector3(mid_d.x, 0, mid_d.z)) < 1.0:
			pushed = false
	check(mover.position.distance_to(p0) > 0.1, "one on the move (%.2f m)" % mover.position.distance_to(p0))
	check(pushed, "a moving loader stops you (you're pushed out of its way)")
	c.queue_free()
	await tree.process_frame


func test_its_foreman_at_his_desk() -> void:
	var c := await _cosmos()
	var wh := await _ashore(c)
	if wh == null:
		c.queue_free()
		return
	wh.call("_foreman")
	var fi := -1
	for i in c.hangar.people.size():
		if str(c.hangar.people[i]["role"]) == "foreman":
			fi = i
	if not check(fi >= 0, "its foreman brought in"):
		c.queue_free()
		return
	wh.call("_foreman")
	check_eq(c.hangar.people.filter(func(q): return q["role"] == "foreman").size(), 1, "one foreman")
	var p: Dictionary = c.hangar.people[fi]
	var seat: Dictionary = wh.call("office_seat")
	check(p.get("seat") == seat and seat["who"] == p["node"], "in the office's seat")
	check(c.hangar.seats.has(seat), "his seat one of the port's")
	check(str(p["stand"]) == "sit" or not (p["anim"] as AnimationPlayer).has_animation("sit"), "sitting (%s)" % str(p["stand"]))
	var WL := load(WLOOK) as GDScript
	var n: Node3D = p["node"]
	check(bool(wh.call("in_office", n.position, 0.2)), "inside the office")
	check(absf(n.position.y - float(WL.get("FLOOR_T"))) < 0.01, "on its floor plate")
	var desk: Vector3 = wh.call("to_port", WL.get("DESK"))
	check(Vector2(n.position.x - desk.x, n.position.z - desk.z).length() < 1.3, "at the desk")
	# Talked to across the desk from inside - not through the glass.
	var front: Vector3 = wh.call("to_port", WL.get("DESK") + Vector3(-0.85, 0, 0))
	check(c.hangar.person_near(front, 3.8) == fi, "talkable across the desk")
	c.walker.global_position = c.hangar.to_global(front)
	var tp: Array = c.terminal_here()
	check(tp.size() > 1 and str(tp[1]) == "talk:port:%d" % fi and str(tp[0]).contains("foreman"), "E: talk to the warehouse foreman (%s)" % str(tp))
	var outside: Vector3 = wh.call("to_port", Vector3(float(WL.get("OFF_X0")) - 0.5, 0, float(WL.get("DESK").z)))
	check(c.hangar.person_near(outside, 3.8) != fi, "not through the office's glass")
	var hello := c._port_line("hello", "foreman")
	var racked := (wh.get("rack") as Array).filter(func(v): return int(v) == 1 or int(v) == 2).size()
	check(hello.contains("%d containers in the rack" % racked), "he tells you the rack's stock (%s)" % hello)
	check(c._port_line("who", "foreman").contains("of %d places full" % (wh.get("rack") as Array).size()), "and who he is")
	check(c._port_line("hello", "bartender") != hello, "the others' lines their own")
	c.queue_free()
	await tree.process_frame


## The office clear of the loaders: their parking places (and the turn out of each), the rack, the lanes through the
## doorway and every straight line from a parking place's turn to a rack column's line-up (swept by a loader's length).
func test_the_office_clear_of_the_loaders() -> void:
	var WL := load(WLOOK) as GDScript
	var ox: float = WL.get("OFF_X0")
	var oz: float = WL.get("OFF_Z0")
	var x1: float = float(WL.get("LEN")) * 0.5
	var z1: float = float(WL.get("DEEP")) * 0.5
	var turn := 2.75 + 0.15   # (a loader turning on the spot: its nose's circle's edge - hover_loader's _discs)
	var gap := func(p: Vector3) -> float:   # (from the office's rect, its partitions' outer faces in)
		var dx := maxf(ox - 0.1 - p.x, maxf(p.x - x1, 0.0))
		var dz := maxf(oz - 0.1 - p.z, maxf(p.z - z1, 0.0))
		return Vector2(dx, dz).length()
	var swept := func(a: Vector3, b: Vector3) -> float:   # (a loader driving from a to b, nose first: its three circles, 1.15 m - carrying)
		var h := (b - a).normalized()
		var g := INF
		for s in 41:
			var p := a.lerp(b, s / 40.0)
			for f: float in [-1.4, 0.0, 1.75]:
				g = minf(g, float(gap.call(p + h * f)) - 1.15)
		return g
	var levels: int = WL.get("LEVELS")
	var worst := INF
	var at := ""
	for k in int(WL.get("PARK_N")):
		var pk: Vector3 = WL.call("park_local", k)
		var out := pk + Vector3(0, 0, 5.0)   # (hover_loader's PARK_OUT: straight out of its place toward the rack, then it turns)
		for q: Vector3 in [pk, out]:
			if float(gap.call(q)) - turn < worst:
				worst = float(gap.call(q)) - turn
				at = "parking place %d" % k
		for col in int(WL.get("COLS")):
			var slot: Vector3 = WL.call("slot_local", col * levels)
			var in_at := Vector3(slot.x, 0, slot.z - 0.45)   # (in the rack: its deck under the place - LoaderLook.DECK_Z)
			var off := in_at - Vector3(0, 0, 4.0)            # (its line-up: BACK m out)
			for e: Array in [[swept.call(out, off), "park %d to column %d" % [k, col]], [float(gap.call(off)) - turn, "column %d's line-up" % col], [swept.call(off, in_at), "into column %d" % col]]:
				if float(e[0]) < worst:
					worst = e[0]
					at = e[1]
	for lane in [-1.0, 1.0]:   # (the lanes in from the doorway: warehouse.gd's door_in, then on to any column)
		var din := Vector3(lane * 2.6, 0, -z1 + 6.5)
		for col in int(WL.get("COLS")):
			var slot: Vector3 = WL.call("slot_local", col * levels)
			var g: float = swept.call(din, Vector3(slot.x, 0, slot.z - 4.45))
			if g < worst:
				worst = g
				at = "lane %d to column %d" % [lane, col]
	check(worst > 0.3, "the office clear of every loader's way (%.2f m at the closest: %s)" % [worst, at])
	var rx := float(WL.call("col_x", int(WL.get("COLS")) - 1)) + float(WL.get("COL_W")) * 0.5
	check(ox - rx > 2.0, "a walkway between the rack's end and the office (%.1f m)" % (ox - rx))
	var desk: Vector3 = WL.get("DESK")
	check(bool(WL.call("in_office", desk, 0.5)) and bool(WL.call("in_office", (WL.call("office_seat") as Array)[0], 0.5)), "its desk and chair inside it")


## Its look: the leaves in two tracks never meet each other or the shell's parts along their whole slide; its floor
## plate over the hall's floor marks (theirs reach 6 cm), its own marks proud of it; decals off their faces.
func test_its_look_has_no_faces_fighting() -> void:
	var WL := load(WLOOK) as GDScript
	var d: Dictionary = WL.call("build", 0, {})
	var leaf: AABB = (d["door"] as ArrayMesh).get_aabb()
	check(float(WL.get("FLOOR_T")) >= 0.08, "its floor plate's top %.2f m over the hall's marks (0.06)" % float(WL.get("FLOOR_T")))
	var zl: float = WL.call("track_z", -1.0)
	var zr: float = WL.call("track_z", 1.0)
	check(absf(zl - zr) > leaf.size.z + 0.04, "the two leaves in tracks of their own (%.2f m apart, %.2f deep)" % [absf(zl - zr), leaf.size.z])
	# The shell's faces near the leaves' way (not the track over them, the rail under them: what holds them).
	var faces: PackedVector3Array = (d["shell"] as ArrayMesh).get_faces()
	var door_h: float = WL.get("DOOR_H")
	var hit := ""
	for k in 11:
		var ok := k / 10.0
		var boxes: Array = []
		for side in [-1.0, 1.0]:
			var b := leaf
			b.position += WL.call("leaf_at", side, ok)
			boxes.append(b)
		if boxes[0].intersects(boxes[1]):
			hit = "the leaves meet each other (%.1f open)" % ok
			break
		for b: AABB in boxes:
			var g := AABB(Vector3(b.position.x - 0.02, 0.09, b.position.z - 0.02), Vector3(b.size.x + 0.04, door_h + 0.1 - 0.09, b.size.z + 0.04))   # (its body, 2 cm round, under the track, over the rail)
			for i in range(0, faces.size(), 3):
				var t := AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])
				if t.position.y >= door_h + 0.1 or t.end.y <= 0.09:
					continue
				if g.intersects(t):
					hit = "a leaf %.1f open meets the shell at %s" % [ok, str(t.get_center())]
					break
			if hit != "":
				break
		if hit != "":
			break
	check(hit == "", hit if hit != "" else "the leaves clear of each other and the shell all the way")
	# Nothing of the shell in the plane of the hall's floor marks' tops (0.04, 0.05, 0.06, 0.08), its marks over its plate.
	var tops := {}
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		if absf(a.y - faces[i + 1].y) < 1e-4 and absf(a.y - faces[i + 2].y) < 1e-4 and a.y < 0.2:
			tops[snappedf(a.y, 0.001)] = true
	for y: float in [0.04, 0.05, 0.06, 0.08]:
		check(not tops.has(snappedf(y, 0.001)), "no floor face of its at %.2f m (the hall's marks)" % y)
	check(tops.has(snappedf(float(WL.get("FLOOR_T")) + 0.008, 0.001)), "its marks 8 mm proud of its plate")


## No two faces of its shell in one plane, facing the same way, over each other (they'd flicker - its paint draws both
## sides) - round its doorway (its jambs, lintel, walls, sill, track, rail, decals) and anywhere on its floor (the plate,
## the sill, the marks); the faces down on the hall's floor (y 0, facing down: never seen) aside.
func test_no_faces_over_each_other_at_its_doorway_and_floor() -> void:
	var WL := load(WLOOK) as GDScript
	var d: Dictionary = WL.call("build", 0, {})
	var hz: float = float(WL.get("DEEP")) * 0.5
	check(_fights((d["shell"] as ArrayMesh).get_faces(), func(mid: Vector3) -> bool: return (mid.z < -hz + 1.5 and absf(mid.x) < 13.0 and mid.y < 9.0) or mid.y < 0.2) == [],
		"the shell: no faces over each other in one plane round its doorway and on its floor (%s)" % str(_fights((d["shell"] as ArrayMesh).get_faces(), func(mid: Vector3) -> bool: return (mid.z < -hz + 1.5 and absf(mid.x) < 13.0 and mid.y < 9.0) or mid.y < 0.2).slice(0, 4)))
	var lf := _fights((d["door"] as ArrayMesh).get_faces(), func(_m: Vector3) -> bool: return true)
	check(lf.is_empty(), "a leaf: no faces over each other in one plane (%s)" % str(lf.slice(0, 4)))


## Faces (triangles) of `faces` where `keep` says (their middles), axis-aligned, facing the same way in one plane and
## over each other: where they are ([] none). The faces down on the hall's floor (y 0) aside.
func _fights(faces: PackedVector3Array, keep: Callable) -> Array:
	var groups := {}
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var n := (b - a).cross(c - a)
		if n.length() < 1e-8:
			continue
		n = n.normalized()
		var ax := -1
		for k in 3:
			if absf(n[k]) > 0.999:
				ax = k
		if ax < 0:
			continue
		var mid := (a + b + c) / 3.0
		if not keep.call(mid) or (absf(a[ax]) < 0.001 and ax == 1):
			continue   # (not asked for; or down on the hall's floor)
		var key := "%d|%d|%d" % [ax, signi(int(signf(n[ax]))), roundi(a[ax] * 2000.0)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append([a, b, c, ax])
	var inside := func(p: Vector3, t: Array) -> bool:   # (p strictly inside triangle t, in its plane)
		var u := (int(t[3]) + 1) % 3
		var v := (int(t[3]) + 2) % 3
		var q := Vector2(p[u], p[v])
		var A := Vector2(t[0][u], t[0][v])
		var B := Vector2(t[1][u], t[1][v])
		var C := Vector2(t[2][u], t[2][v])
		var d := (B - A).cross(C - A)
		if absf(d) < 1e-9:
			return false
		var l1 := (B - q).cross(C - q) / d
		var l2 := (C - q).cross(A - q) / d
		var l3 := 1.0 - l1 - l2
		return l1 > 1e-3 and l2 > 1e-3 and l3 > 1e-3
	var bad: Array = []
	for key in groups:
		var g: Array = groups[key]
		for i in g.size():
			for j in range(i + 1, g.size()):
				var ti: Array = g[i]
				var tj: Array = g[j]
				var hit := false
				for pr: Array in [[ti, tj], [tj, ti]]:   # (its middle, and points just in from its corners and edges)
					var t: Array = pr[0]
					var cm: Vector3 = (t[0] + t[1] + t[2]) / 3.0
					for q: Vector3 in [cm, t[0], t[1], t[2], (t[0] + t[1]) * 0.5, (t[1] + t[2]) * 0.5, (t[2] + t[0]) * 0.5]:
						if inside.call(q.lerp(cm, 0.1), pr[1]):
							hit = true
				if hit:
					bad.append("%s at %s" % [key, str((ti[0] + ti[1] + ti[2]) / 3.0)])
	return bad


## An older warehouse (a running game's, before its office): its script's plan stale - it remakes itself, its office
## solid, its seat the port's, a foreman sat down.
func test_an_older_warehouse_remakes_itself() -> void:
	var c := await _cosmos()
	var wh := await _ashore(c)
	if wh == null:
		c.queue_free()
		return
	var n0: int = c.hangar._blocks.size()
	wh.set_meta("plan", "old")
	wh.call("_process", DT)
	check(str(wh.get_meta("plan")) == str(wh.call("_plan")), "remade: its plan current")
	check_eq(c.hangar._blocks.size(), n0, "its blocks put back, not doubled")
	check_eq(c.hangar.seats.filter(func(s): return s.get("office", false)).size(), 1, "one office seat in the port's")
	check(wh.get_node_or_null("OfficeGlass") != null, "its office's glass")
	c.queue_free()
	await tree.process_frame
