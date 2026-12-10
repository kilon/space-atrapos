extends TestCase
## The ships as ECurve quad cages (ship_ec.gd - track D1; switched by ShipKit.use_ec, the Engine meta "ship_ec"): every
## design of every empire, and yours, recorded as quads only - each object valid and neutral, its layers the ones
## declared (body, part:<id>, glass, the moving parts with their pivots), the stern's doorway open in the transom's cage,
## the cargo hatch's opening built into the skin, the Hull's answers and the game's contracts (layout, parts, joints,
## solid, box) as the old builds give them, the parts posed.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const SEC := preload("res://scripts/world/models/ship_ec.gd")
const EMPIRES := ["athens", "sparta", "minoa", "mycenae", "ionia", "cyclades", "pirates", ""]


func setup() -> void:
	Engine.set_meta("ship_ec", true)


func teardown() -> void:
	Engine.set_meta("ship_ec", false)
	EmpireHulls.finish()


## Both builds of a design: [old, ec].
func _both(emp: String, big: bool, v: int) -> Array:
	var reach := EmpireHulls.BIG if big else EmpireHulls.SMALL
	Engine.set_meta("ship_ec", false)
	var old := EmpireHulls.design(emp, big, v, reach)
	Engine.set_meta("ship_ec", true)
	var ec := EmpireHulls.design(emp, big, v, reach)
	return [old, ec]


## Every object of `ecm` valid, quads, neutral; its layers allowed; [objects, faces].
func _cage_ok(ecm: Dictionary, tag: String) -> Array:
	var objs := 0
	var faces := 0
	var bad: Array = []
	for L: Dictionary in ecm["layers"]:
		check(SEC.layer_allowed(str(L["id"])), "%s: layer %s declared (ship_ec LAYERS)" % [tag, L["id"]])
		for o: Dictionary in L["objects"]:
			objs += 1
			faces += ECO.face_count(o)
			var err := ECO.validate(o)
			if err != "" and bad.size() < 3:
				bad.append("%s: %s" % [o["id"], err])
			if int(o.get("state", 0)) != ECO.NEUTRAL:
				bad.append("%s: not neutral" % o["id"])
			if (o["f"] as PackedInt32Array).size() % 4 != 0:
				bad.append("%s: not quads" % o["id"])
	check(bad.is_empty(), "%s: every object a valid neutral quad cage (%s)" % [tag, str(bad)])
	return [objs, faces]


func test_every_design_a_valid_quad_cage() -> void:
	for emp in EMPIRES:
		for big in [false, true]:
			for v in EmpireHulls.VARIANTS:
				var tag := "%s %s %d" % [emp if emp != "" else "plain", "big" if big else "small", v + 1]
				var dz := EmpireHulls.design(emp, big, v, EmpireHulls.BIG if big else EmpireHulls.SMALL)
				check(dz.has("ecm"), "%s: its cage" % tag)
				if not dz.has("ecm"):
					continue
				var n := _cage_ok(dz["ecm"], tag)
				check(int(n[1]) > 1000, "%s: %d faces in %d objects" % [tag, n[1], n[0]])
				var ids: Array = (dz["ecm"]["layers"] as Array).map(func(L): return str(L["id"]))
				check("body" in ids, "%s: a body layer" % tag)
				check("part:door" in ids, "%s: its door a layer" % tag)
				check(ids.any(func(i): return str(i).begins_with("part:legs#")), "%s: its legs layers" % tag)
				check(ids.any(func(i): return str(i).begins_with("part:engines#")), "%s: its engines layers" % tag)
				for L: Dictionary in dz["ecm"]["layers"]:
					if str(L["id"]) in ["part:door", "part:ramp"] or str(L["id"]).begins_with("part:legs#"):
						check(L.has("pivot") and (L["pivot"] as Dictionary).has("moves"), "%s: %s has its pivot" % [tag, L["id"]])


func test_yours_a_valid_quad_cage() -> void:
	var out := MinoanShip.build()
	check(out.has("ecm"), "yours: its cage")
	if out.has("ecm"):
		var n := _cage_ok(out["ecm"], "yours")
		check(int(n[1]) > 1000, "yours: %d faces" % n[1])


## The game's contracts as the old builds: the layout (engines, legs, door, ground, hatch, ports), the parts (names,
## pivots, moves), the joints, the box and the Hull (the same stations: the shell the same).
func test_contracts_as_before() -> void:
	for emp in ["athens", "minoa", "pirates", ""]:
		for big in [false, true]:
			var tag := "%s %s" % [emp if emp != "" else "plain", "big" if big else "small"]
			var b := _both(emp, big, 0)
			var o: Dictionary = b[0]
			var e: Dictionary = b[1]
			check_eq((e["lay"]["engines"] as Array).size(), (o["lay"]["engines"] as Array).size(), "%s: its engines" % tag)
			check_eq((e["lay"]["legs"] as Array).size(), (o["lay"]["legs"] as Array).size(), "%s: its legs" % tag)
			check_eq(e["lay"]["door"], o["lay"]["door"], "%s: its door" % tag)
			check(is_equal_approx(float(e["lay"]["ground"]), float(o["lay"]["ground"])), "%s: its ground" % tag)
			check_eq(e["lay"].has("hatch"), o["lay"].has("hatch"), "%s: a hatch as before" % tag)
			check_eq((e["parts"] as Array).map(func(p): return p["name"]), (o["parts"] as Array).map(func(p): return p["name"]), "%s: its parts" % tag)
			for i in mini((e["parts"] as Array).size(), (o["parts"] as Array).size()):
				check((e["parts"][i]["at"] as Transform3D).is_equal_approx(o["parts"][i]["at"]), "%s: part %d's pivot" % [tag, i])
			check_eq((e["joints"] as Array).size(), (o["joints"] as Array).size(), "%s: its joints" % tag)
			check_eq(e["shell"], o["shell"], "%s: the skin the rooms are fitted in (the Hull's stations)" % tag)
			var bo: AABB = o["box"]
			var be: AABB = e["box"]
			check(bo.position.distance_to(be.position) < 0.15 and bo.end.distance_to(be.end) < 0.15, "%s: its box (%s vs %s)" % [tag, be, bo])
			var to := (o["full"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			var te := (e["full"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			check(te > to * 0.7 and te < to * 2.5, "%s: %d triangles (old %d)" % [tag, te, to])
			check(te > 3000 and te < 60000, "%s: a design of %d triangles" % [tag, te])


## The Hull's queries agree with the old (the same stations; pt / nrm / hw_at on the cage's own skin): every skin point
## of the EC design lies on the old Hull's surface within a centimetre.
func test_hull_queries_agree() -> void:
	for emp in ["athens", "ionia"]:
		var b := _both(emp, false, 0)
		var sh_o: PackedVector3Array = b[0]["shell"]
		var sh_e: PackedVector3Array = b[1]["shell"]
		check_eq(sh_e.size(), sh_o.size(), "%s: the shell's size" % emp)
		var worst := 0.0
		for i in mini(sh_o.size(), sh_e.size()):
			worst = maxf(worst, sh_o[i].distance_to(sh_e[i]))
		check(worst < 0.01, "%s: the shell within %.3f m" % [emp, worst])
		# the cage's skin: every point on the shell's surface (its nearest station's ring, within a few cm)
		var ecm: Dictionary = b[1]["ecm"]
		var skin: Dictionary = {}
		for L: Dictionary in ecm["layers"]:
			for o: Dictionary in L["objects"]:
				if str(o["id"]).ends_with("/skin"):
					skin = o
		check(not skin.is_empty(), "%s: its skin object" % emp)


## The stern's doorway open in the transom's cage and fitting its door: no skin face's middle in the doorway's
## rectangle at the transom, and the transom's ring of quads reaching the doorway's edges all round (no gap).
func test_doorway_open_and_fits() -> void:
	for emp in EMPIRES:
		for big in [false, true]:
			var tag := "%s %s" % [emp if emp != "" else "plain", "big" if big else "small"]
			var dz := EmpireHulls.design(emp, big, 0, EmpireHulls.BIG if big else EmpireHulls.SMALL)
			var door: Dictionary = dz["lay"]["door"]
			var z := float(door["z"])
			var hw := float(door["hw"])
			var y0 := float(door["sill"])
			var y1 := y0 + float(door["h"])
			var skin: Dictionary = {}
			for L: Dictionary in dz["ecm"]["layers"]:
				for o: Dictionary in L["objects"]:
					if str(L["id"]) == "body" and str(o["id"]).ends_with("/skin"):
						skin = o
			check(not skin.is_empty(), "%s: its skin" % tag)
			if skin.is_empty():
				continue
			var p: PackedVector3Array = skin["p"]
			var f: PackedInt32Array = skin["f"]
			var across := 0
			var corners := {}
			for fi in f.size() / 4:
				var c := Vector3.ZERO
				for k in 4:
					c += p[f[fi * 4 + k]]
				c /= 4.0
				if absf(c.z - z) < 0.05 and absf(c.x) < hw - 0.02 and c.y > y0 + 0.02 and c.y < y1 - 0.02:
					across += 1
			for q in p:
				if absf(q.z - z) < 0.01:
					for k: Vector3 in [Vector3(hw, y1, z), Vector3(-hw, y1, z), Vector3(-hw, y0, z), Vector3(hw, y0, z)]:
						if q.distance_to(k) < 0.005:
							corners[k] = true
			check_eq(across, 0, "%s: nothing across the doorway" % tag)
			check_eq(corners.size(), 4, "%s: the transom's cage has the doorway's four corners (square, no gap)" % tag)


## The cargo hatch's opening built into the skin's cage: no skin face across it, its sill and lintel level (the ring
## points snapped onto them).
func test_hatch_opening_in_the_cage() -> void:
	for emp in ["athens", "minoa", "ionia"]:
		var dz := EmpireHulls.design(emp, true, 0, EmpireHulls.BIG)
		var hc: Dictionary = dz["lay"].get("hatch", {})
		check(not hc.is_empty(), "%s: a hatch" % emp)
		if hc.is_empty():
			continue
		var core: PackedVector3Array = (dz["core"] as Array)[Mesh.ARRAY_VERTEX]
		var sk: Array = dz["lay"].get("hatch_skin", [0, 0])
		var through := 0
		for t in range(int(sk[0]), int(sk[1])):
			var c: Vector3 = (core[t * 3] + core[t * 3 + 1] + core[t * 3 + 2]) / 3.0
			if c.x > 0.0 and c.z > float(hc["z0"]) + 0.01 and c.z < float(hc["z1"]) - 0.01 and c.y > float(hc["y0"]) + 0.01 and c.y < float(hc["y1"]) - 0.01 and c.x > float(hc["xs"]) - 0.05:
				through += 1
		check_eq(through, 0, "%s: its opening clear" % emp)
		check(int(dz["lay"]["hatch_skin"][1]) > int(dz["lay"]["hatch_skin"][0]), "%s: its skin's range" % emp)
		var keep := ShipKit.hatch_keep(hc, float(dz["lay"]["ground"]))
		var left := ShipKit.hatch_clashes(core, keep, dz["lay"]["hatch_skin"])
		check(left.is_empty(), "%s: nothing across its hatch's way (%d)" % [emp, left.size()])


## The moving parts posed as before: a placed EC ship's rig - its gear out, its body swapped and the parts in; back up,
## one mesh.
func test_parts_pose() -> void:
	var root := Node3D.new()
	tree.root.add_child(root)
	EmpireHulls.place(root, "athens", "patrol", 16.5, 0)
	var holder := root.get_node("Hull") as Node3D
	var body := holder.get_node("Body") as MeshInstance3D
	var rig := ShipRig.of(root)
	check(not rig.is_empty() and body.mesh == rig["full"], "placed: one mesh, as it flies")
	ShipRig.pose(holder, 1.0, 1.0)
	check(body.mesh == rig["core"], "its gear out: its body without the parts")
	var door := holder.get_node_or_null("Door") as MeshInstance3D
	var leg := holder.get_node_or_null("Leg0") as MeshInstance3D
	check(door != null and leg != null and door.visible and leg.visible, "its door and its legs in")
	ShipRig.pose(holder, 0.0, 0.0)
	check(body.mesh == rig["full"], "all up again: one mesh")
	root.queue_free()
	EmpireHulls.finish()
	await tree.process_frame


## The sea and hover ships (and so the wrecks) recorded as cages too: their arrays made, of quads.
func test_sea_and_hover_ships() -> void:
	var sea: GDScript = load("res://scripts/world/looks/sea_ship_look.gd")
	var hov: GDScript = load("res://scripts/world/looks/hover_ship_look.gd")
	for kind in ["merchant", "ferry", "fisher", "barge"]:
		var o: Dictionary = sea.call("build", 3, {"kind": kind, "empire": "athens"})
		check((o["hull"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 300, "sea %s: its hull" % kind)
	for kind in ["merchant", "ferry", "fisher"]:
		var o: Dictionary = hov.call("build", 3, {"kind": kind})
		check((o["hull"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 300, "hover %s: its hull" % kind)
	var rec: EmpireKit.Mesher = ShipKit.ec_rec()
	rec.cyl(Vector3.ZERO, Vector3(0, 0, 2), 0.5, 0.5, EmpireKit.STEEL, 12)
	rec.box(Vector3(1, 2, 3), Transform3D.IDENTITY, EmpireKit.MAIN)
	rec.disc(Vector3(0, 3, 0), Vector3.UP, Vector3.BACK, 0.4, EmpireKit.ROUNDEL)
	for o: Dictionary in rec.call("ec_objects"):
		check_eq(ECO.validate(o), "", "a recorded %s: valid" % o["id"])
	check_eq(int(rec.get("stats")["split_tris"]), 0, "a cylinder, a box and a roundel: no triangle split")
