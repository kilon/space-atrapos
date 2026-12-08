extends TestCase
## A ship's cargo arm (scripts/world/station/cargo_arm.gd, its look cargo_arm_look.gd): every ship with a cargo hatch
## gets one; its pick point beside the hatch outside, level with its sill (the loader's deck brought up to it); a container
## taken from there into the hold's first empty slot (the ship's "hold_count" one up) and the last one brought out to the
## pick point; none taken in with the hold full; the hatch opened before it reaches out and shut after; nothing of it
## through the hull - only through the open hatch's doorway - nor through its leaves, its frame or its boarding stair
## outside, nor through the container it goes for; the container it carries never through the hold's walls, its ceiling
## or another container (swept every step, in the hold and out); set down on a loader's deck exactly at its top.

const ARM := "res://scripts/world/station/cargo_arm.gd"
const LOOK := "res://scripts/world/looks/cargo_arm_look.gd"
const EMPIRES := ["athens", "sparta", "minoa", "mycenae", "ionia", "cyclades", "pirates", ""]
const KINDS := ["shuttle", "trader", "freighter", "hauler"]
const DT := 1.0 / 30.0


func _ship(emp: String, kind: String) -> CosmosNpcShip:
	var s := CosmosNpcShip.new()
	tree.root.add_child(s)
	s.setup("trader", null, 5, emp, kind)
	return s


func _arm(s: Node3D) -> Node3D:
	var a: Node3D = (load(ARM) as GDScript).call("of", s)
	if a:
		a.process_mode = Node.PROCESS_MODE_DISABLED   # (stepped by hand: simulated time)
	return a


func test_its_look() -> void:
	var d: Dictionary = (load(LOOK) as GDScript).call("build", 0, {})
	for k in ["housing", "trolley", "spreader", "jaws_p", "jaws_n", "cable"]:
		check(d[k] is ArrayMesh and (d[k] as ArrayMesh).get_surface_count() > 0, "its %s" % k)
	check((d["stages"] as Array).size() == 3, "its stages")
	check(bool(d["fits"]), "a container through the hatch with the arm over it")
	check(float(d["zo"]) <= 1.3 and float(d["rail_top"]) < 2.2, "its rails inside the hatch's doorway")


func test_every_ship_with_a_hatch_gets_an_arm() -> void:
	for emp in EMPIRES:
		for kind in KINDS:
			var tag := "%s %s" % [emp if emp != "" else "plain", kind]
			var s := _ship(emp, kind)
			var cd := s.cargo_door()
			if cd.is_empty():
				check((load(ARM) as GDScript).call("of", s) == null, "%s: no hatch, no arm" % tag)
				s.free()
				continue
			var a := _arm(s)
			if not check(a != null and a.get_parent() == s and a.name == "CargoArm", "%s: its arm" % tag):
				s.free()
				continue
			check((load(ARM) as GDScript).call("of", s) == a, "%s: one arm a ship" % tag)
			a.set_meta("deck_h", 1.0)
			a.call("step", DT)
			var at: Vector3 = cd["at"]
			var pp: Transform3D = a.call("pick_point")
			check(pp.origin.x - 1.5 > (cd["lip"] as Vector3).x, "%s: the pick point outside, past the hatch's face (%.2f, its face at %.2f)" % [tag, pp.origin.x - 1.5, (cd["lip"] as Vector3).x])
			check(absf(pp.origin.z - at.z) < 0.01, "%s: beside the hatch" % tag)
			check(absf(pp.origin.y - at.y) < 0.005, "%s: the deck level with the sill (%.3f off)" % [tag, pp.origin.y - at.y])
			check(pp.basis.z.dot(Vector3.RIGHT) > 0.99, "%s: the container end-on to the hatch" % tag)
			check(bool(a.call("clear")) and not bool(a.call("busy")), "%s: at rest - clear, idle" % tag)
			var bx: Dictionary = a.call("boxes")
			check(bx.size() >= 9, "%s: its parts (%d)" % [tag, bx.size()])
			var out := -INF
			for k in bx:
				out = maxf(out, (bx[k] as AABB).end.x - at.x)
			var far := ""
			for k in bx:
				if (bx[k] as AABB).end.x - at.x >= out - 0.001:
					far = "%s %s" % [k, bx[k]]
			check(out < -0.4, "%s: at rest all of it in the hold (%.2f from the hull's face: %s)" % [tag, out, far])
			s.free()
	EmpireHulls.finish()
	await tree.process_frame


## The hatch's parts outside (ship space): its leaves, its stair's sections - as they stand now.
static func _hatch_parts(s: Node3D) -> Dictionary:
	var out := {}
	var doors := s.find_child("CargoDoors", true, false) as Node3D
	if doors == null:
		return out
	for n in doors.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.is_visible_in_tree() and mi.mesh:
			out[str(mi.name)] = (s.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
	return out


## What's wrong with the arm's pose now (`at` the hatch's sill middle at its face, `cd` its door), or "".
## The box `b` in by `by` each way - a flat one's thin side kept (never a negative size).
func _shrunk(b: AABB, by: float) -> AABB:
	var sh := Vector3(minf(b.size.x * 0.5, by), minf(b.size.y * 0.5, by), minf(b.size.z * 0.5, by))
	return AABB(b.position + sh, b.size - 2.0 * sh)


func _crossing(a: Node3D, cd: Dictionary, free_box: AABB, s: Node3D = null) -> String:
	var at: Vector3 = cd["at"]
	var y1 := at.y + float(cd["h"])
	var hw := float(cd["w"]) * 0.5
	var xs := float(cd.get("xs", at.x - 1.0))
	var bx: Dictionary = a.call("boxes")
	var parts := _hatch_parts(s) if s else {}
	var frame: Array = load("res://scripts/world/models/cargo_hatch.gd").frame_boxes(ShipRig.layout(s).get("hatch", {})) if s and ShipRig.layout(s).has("hatch") else []
	for k in bx:
		var b: AABB = bx[k]
		if b.end.x > xs - 0.2 and b.position.x < at.x + 0.02:   # (through the hull's skin and its frame: only in the doorway)
			if b.position.y < at.y - 0.01 or b.end.y > y1 - 0.015 or absf(b.position.z - at.z) > hw - 0.02 or absf(b.end.z - at.z) > hw - 0.02:
				return "%s across the hull outside the doorway (%s)" % [k, b]
		for pk in parts:   # (outside: the leaves folded back, the stair let down)
			if b.intersects(_shrunk(parts[pk], 0.005)):
				return "%s through the hatch's %s (%s - %s)" % [k, pk, b, parts[pk]]
		for fb: AABB in frame:
			if b.intersects(_shrunk(fb, 0.005)):
				return "%s through the hatch's frame (%s - %s)" % [k, b, fb]
		var roof := free_box.position.y + 1.9   # (its roof - container_look's SIZE.y: its lifting eyes stand up between the spreader's bars and spine)
		if free_box.has_volume() and str(k) == "Spreader" and b.position.y < roof - 0.002 and b.intersects(free_box.grow(0.05)):
			return "the spreader into the container on the deck (%.3f)" % [b.position.y - roof]
	return ""


func _run(s: CosmosNpcShip, a: Node3D, secs: float, free_box := AABB(), stop := Callable(), standing := []) -> Dictionary:
	var cd := s.cargo_door()
	var at: Vector3 = cd["at"]
	var r := {"bad": "", "shut_out": false, "t": 0.0, "opened": false}
	for k in int(secs / DT):
		a.call("step", DT)
		s._cargo_step(DT)
		r["t"] = float(r["t"]) + DT
		if s.cargo_open_k() > 0.98:
			r["opened"] = true
		var far := -INF
		var bx: Dictionary = a.call("boxes")
		for n in bx:
			if not str(n).begins_with("container"):
				far = maxf(far, (bx[n] as AABB).end.x)
		if far > at.x - 0.3 and s.cargo_open_k() < 0.98:
			r["shut_out"] = true
		if str(r["bad"]) == "":
			r["bad"] = _crossing(a, cd, free_box, s)
		if str(r["bad"]) == "" and s.has_meta("hold_aisle") and not (s.get_meta("hold_aisle") as Dictionary).is_empty():
			r["bad"] = _sweep(s, a, standing)
		if stop.is_valid() and stop.call():
			break
	return r


## Its rooms in (the hold's slots told: the ship's metas) - false if they don't come.
func _inside(s: CosmosNpcShip) -> bool:
	s._make_gear()
	var inn := s.make_interior()
	if inn == null:
		return false
	var t0 := Time.get_ticks_msec()
	while not inn.built and Time.get_ticks_msec() - t0 < patience(15000):
		await tree.process_frame
	return inn.ok and s.has_meta("hold_slots")


## A slot's container's box (ship space): its length across the ship.
static func _slot_box(p: Vector3, size: Vector3) -> AABB:
	return AABB(p - Vector3(size.z * 0.5, 0, size.x * 0.5), Vector3(size.z, size.y, size.x))


## What the container it carries (and the arm's working parts) run into now: another container standing in a slot, the
## hold's walls (but through the hatch's opening), its ceiling - "" if nothing.
func _sweep(s: Node3D, a: Node3D, standing: Array) -> String:
	var aisle: Dictionary = s.get_meta("hold_aisle", {})
	var cd: Dictionary = s.call("cargo_door")
	var at: Vector3 = cd["at"]
	var hw := float(cd["w"]) * 0.5
	var bx: Dictionary = a.call("boxes")
	for k in bx:
		var b: AABB = bx[k]
		var carried := str(k).begins_with("container")
		if carried or str(k) in ["Spreader", "JawsP", "JawsN"] or str(k).begins_with("Trolley"):
			for sb: AABB in standing:
				if b.intersects(_shrunk(sb, 0.02)):
					return "%s into a container standing in the hold (%s - %s)" % [k, b, sb]
		if not carried:
			continue
		if b.end.y > float(aisle["ceiling"]) + 0.001:
			return "the container through the ceiling (%.2f over)" % [b.end.y - float(aisle["ceiling"])]
		if b.position.x < float(aisle["wall0"]) - 0.001:
			return "the container through the port wall (%s)" % b
		if b.end.x > float(aisle["wall1"]) + 0.001 and b.position.x < at.x - 0.001:   # (through the starboard wall and the hull: only in the hatch's opening)
			if b.position.z < at.z - hw - 0.001 or b.end.z > at.z + hw + 0.001 or b.position.y < at.y - 0.01 or b.end.y > at.y + float(aisle.get("hatch_h", cd["h"])) + 0.001:
				return "the container through the starboard wall, outside the hatch's opening (%s)" % b
	return ""


func test_a_container_in_and_one_out() -> void:
	for pair in [["athens", "freighter"], ["mycenae", "hauler"], ["pirates", "freighter"], ["", "freighter"], ["cyclades", "trader"]]:
		var tag := "%s %s" % [pair[0] if pair[0] != "" else "plain", pair[1]]
		var s := _ship(pair[0], pair[1])
		var a := _arm(s)
		if not check(a != null, "%s: an arm" % tag):
			s.free()
			continue
		if not check(await _inside(s), "%s: its hold's slots told" % tag):
			s.free()
			continue
		a.set_meta("deck_h", 1.0)
		var slots: Array = s.get_meta("hold_slots")
		var cap := int(a.call("free_slots")) + int(a.call("stocked"))
		if cap == 0:   # (a hold with no room for containers: none taken)
			check(not bool(a.call("take_in", Node3D.new())), "%s: no slots - nothing taken in" % tag)
			s.free()
			continue
		var size: Vector3 = load("res://scripts/world/looks/container_look.gd").SIZE
		s.set_meta("hold_count", cap - 1)   # (all but one slot full: the crowded way in)
		var standing: Array = []
		for i in cap - 1:
			standing.append(_slot_box(slots[i], size))
		var cd := s.cargo_door()
		s.set_cargo_open(true)   # (the loader has it opened before it comes in: the leaves sweep the deck in front of it)
		for k in int(6.0 / DT):
			s._cargo_step(DT)
		# In: a container on the loader's deck at the pick point.
		var c := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://scripts/world/looks/container_look.gd").build(0, {})["mesh"]
		c.add_child(mi)
		c.set_meta("container", true)
		s.add_child(c)
		var pp: Transform3D = a.call("pick_point")
		c.transform = pp
		var on_deck := c.transform * mi.get_aabb()
		check(bool(a.call("take_in", c)), "%s: taken" % tag)
		check(not bool(a.call("take_in", Node3D.new())) and not bool(a.call("bring_out")), "%s: busy - no other job" % tag)
		var r := _run(s, a, 160.0, on_deck, func() -> bool: return not bool(a.call("busy")), standing)
		check(str(r["bad"]) == "", "%s: in - %s" % [tag, r["bad"]])
		check(bool(r["opened"]) and not bool(r["shut_out"]), "%s: the hatch open before it reached out" % tag)
		check(not bool(a.call("busy")) and bool(a.call("clear")), "%s: done, clear" % tag)
		check(float(r["t"]) > 12.0 and float(r["t"]) < 145.0, "%s: the trip in %.1f s (the far end of its hold)" % [tag, r["t"]])
		check_eq(int(s.get_meta("hold_count")), cap, "%s: set down in the last empty slot - the hold's count one up" % tag)
		await tree.process_frame
		check(not is_instance_valid(c), "%s: the hold's now (drawn by its interior, the node gone)" % tag)
		check_eq(int(a.call("free_slots")), 0, "%s: the hold full" % tag)
		var c2 := Node3D.new()
		s.add_child(c2)
		c2.transform = pp
		check(not bool(a.call("take_in", c2)), "%s: full - no more taken in" % tag)
		c2.free()
		# The hatch shut after.
		_run(s, a, 8.0)
		check(s.cargo_open_k() < 0.02, "%s: the hatch shut after (%.2f)" % [tag, s.cargo_open_k()])
		# Out: the last one brought to the pick point.
		standing.resize(cap - 1)
		check(bool(a.call("bring_out")), "%s: one out" % tag)
		check(a.call("delivered") == null, "%s: nothing delivered yet" % tag)
		r = _run(s, a, 160.0, AABB(), func() -> bool: return not bool(a.call("busy")), standing)
		check(str(r["bad"]) == "", "%s: out - %s" % [tag, r["bad"]])
		check(bool(r["opened"]) and not bool(r["shut_out"]), "%s: the hatch open before it brought it out" % tag)
		check_eq(int(s.get_meta("hold_count")), cap - 1, "%s: taken out - the count one down" % tag)
		var dv: Node3D = a.call("delivered")
		if check(dv != null and dv.has_meta("container"), "%s: delivered" % tag):
			check(dv.transform.origin.distance_to(pp.origin) < 0.02 and dv.transform.basis.z.dot(Vector3.RIGHT) > 0.99, "%s: at the pick point (%.3f off)" % [tag, dv.transform.origin.distance_to(pp.origin)])
			check(bool(a.call("clear")), "%s: the arm up and in" % tag)
		_run(s, a, 8.0)
		check(s.cargo_open_k() < 0.02, "%s: shut again" % tag)
		s.free()
	EmpireHulls.finish()
	await tree.process_frame


## Your ship's hold (ShipInteriorLook.hold_plan): its slots beside an aisle clear down the middle, every slot reached
## from the aisle at its own height with nothing between, the arm's bridge (wall to wall) along the container area clear
## of the stair, the lift and the hold's terminal.
func test_your_holds_slots_and_aisle() -> void:
	var plan := ShipInteriorLook.hold_plan()
	var a: Dictionary = plan["aisle"]
	var bays: Array = plan["bays"]
	var size := ShipInteriorLook.CONTAINER
	check(bays.size() >= 4, "its slots (%d)" % bays.size())
	check(float(a["x1"]) - float(a["x0"]) >= size.z + 0.6, "the aisle wide enough for a container across it (%.2f)" % [float(a["x1"]) - float(a["x0"])])
	var lvl := float(a["hatch_h"])
	for b: Vector3 in bays:
		var bb := _slot_box(b, size)
		check(bb.end.x <= float(a["x0"]) + 0.001 or bb.position.x >= float(a["x1"]) - 0.001, "a slot beside the aisle, not in it (%s)" % b)
		check(bb.position.x >= float(a["wall0"]) and bb.end.x <= float(a["wall1"]), "a slot inside the hold's walls (%s)" % b)
		check(b.y - float(a["floor"]) + 2.30 <= lvl + 0.001, "a slot under the rig's reach (%s)" % b)
		check(b.z >= float(a["z0"]) and b.z <= float(a["z1"]), "a slot's row in the aisle's run (%s)" % b)
	# The bridge's way: the hold's width along the aisle's run - nothing standing there to the ceiling.
	var zo := 1.3
	var way := [float(a["wall0"]), float(a["z0"]) - zo, float(a["wall1"]), float(a["z1"]) + zo]
	var keep := [["the stair", ShipInteriorLook.STAIR[0], ShipInteriorLook.STAIR[2], ShipInteriorLook.STAIR[1], ShipInteriorLook.STAIR[3]],
		["the lift", ShipInteriorLook.LIFT[0], ShipInteriorLook.LIFT[2], ShipInteriorLook.LIFT[1], ShipInteriorLook.LIFT[3]]]
	for k: Array in keep:
		check(not (float(k[1]) < float(way[2]) and float(k[3]) > float(way[0]) and float(k[2]) < float(way[3]) and float(k[4]) > float(way[1])), "the bridge's way clear of %s" % k[0])
	for rk: Array in plan["racks"]:
		check(not (float(rk[1]) < float(way[3]) and float(rk[3]) > float(way[1])), "the bridge's way clear of the box racks")
	check(float(way[1]) >= ShipInteriorLook.ROOMS[3][2] - 0.001 and float(way[3]) <= ShipInteriorLook.ROOMS[3][3], "the bridge's way inside the hold's length")


## The loader's deck one height for the arm: what the loader says its deck's top is ("deck_gy" - world y, while it's at
## the hatch) is where the arm sets a container down and takes one off - its bottom on the deck's top, never in it -
## for a low sill and a tall hold's 7 m hatch; with no loader's word, the sill's height (the hold's floor's).
func test_set_down_on_the_loaders_deck() -> void:
	for spec in [["", "trader", "traced_drifter"], ["minoa", "trader", "traced_minoa_lily"]]:
		var tag := str(spec[2])
		var s := CosmosNpcShip.new()
		tree.root.add_child(s)
		s.setup("trader", null, 5, spec[0], spec[1], spec[2])
		var a := _arm(s)
		if not check(a != null, "%s: an arm" % tag) or not check(await _inside(s), "%s: its hold's slots told" % tag):
			s.free()
			continue
		var cd := s.cargo_door()
		var sill := (cd["at"] as Vector3).y
		check(absf((a.call("pick_point") as Transform3D).origin.y - sill) < 0.005, "%s: no loader's word - the pick point at the sill's height" % tag)
		var deck := s.global_transform * Vector3(0, sill + 0.04, 0)   # (a loader's deck a little high: its word is the truth)
		a.set_meta("deck_gy", deck.y)
		var cap := int(a.call("free_slots")) + int(a.call("stocked"))
		if not check(cap > 0, "%s: room for containers" % tag):
			s.free()
			continue
		s.set_meta("hold_count", 1)
		check(bool(a.call("bring_out")), "%s: one out" % tag)
		_run(s, a, 160.0, AABB(), func() -> bool: return not bool(a.call("busy")))
		var dv: Node3D = a.call("delivered")
		if check(dv != null, "%s: delivered" % tag):
			var bottom := dv.global_position.y
			check(bottom >= deck.y - 0.001 and bottom - deck.y < 0.03, "%s: set down on the deck's top (%.3f off it)" % [tag, bottom - deck.y])
			dv.free()
		_run(s, a, 8.0)
		var c := Node3D.new()   # (one on the deck: taken from its top)
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://scripts/world/looks/container_look.gd").mesh_of(0)
		c.add_child(mi)
		c.set_meta("container", true)
		s.add_child(c)
		s.set_cargo_open(true)
		for k in int(6.0 / DT):
			s._cargo_step(DT)
		c.transform = a.call("pick_point")
		check(absf(c.global_position.y - deck.y) < 0.005, "%s: the pick point at the deck's top" % tag)
		check(bool(a.call("take_in", c)), "%s: taken in" % tag)
		var lowest := INF
		for k in int(40.0 / DT):
			a.call("step", DT)
			s._cargo_step(DT)
			if is_instance_valid(c) and c.is_inside_tree() and float(a.get("jaw")) > 0.0 and float(a.get("jaw")) < 1.0:
				lowest = minf(lowest, c.global_position.y)
			if float(a.get("jaw")) >= 1.0 and float(a.get("lower")) < 0.01:
				break
		check(lowest == INF or (lowest >= deck.y - 0.001 and lowest - deck.y < 0.03), "%s: gripped where it stood on the deck (%.3f off it)" % [tag, lowest - deck.y])
		s.free()
	EmpireHulls.finish()
	await tree.process_frame
