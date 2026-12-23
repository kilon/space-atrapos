extends TestCase
## The ships (ShipKit, EmpireHulls, ShipRig, TraderInteriorLook): every empire's designs at every class's
## size - a hull you could board (engines, legs, a doorway in the stern its ramp reaches the ground from),
## their moving parts posed (legs out, the ramp down, back to one mesh in flight), rooms fitted inside
## every one of them with a boarding bay at the door.

const EMPIRES := ["athens", "sparta", "minoa", "mycenae", "ionia", "cyclades", "pirates", ""]
const KINDS := ["fighter", "patrol", "shuttle", "trader", "freighter", "hauler"]


func _kinds(emp: String) -> Array:
	return ["pirate", "trader"] if emp == "pirates" else KINDS


func test_every_design_is_a_ship_you_could_board() -> void:
	for emp in EMPIRES:
		for kind in _kinds(emp):
			var reach := CosmosHull.size_of(kind, emp) * 11.0
			var big: bool = CosmosHull.DESIGN.get(kind, kind) in EmpireHulls.BIG_KINDS
			for v in EmpireHulls.VARIANTS:
				var tag := "%s %s %d" % [emp if emp != "" else "plain", kind, v + 1]
				var dz := EmpireHulls.design(emp, big, v, reach)
				var n := (dz["full"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
				check(n > 3000 and n < 60000, "%s: a design of %d triangles" % [tag, n])
				var lay: Dictionary = dz["lay"]
				check((lay["engines"] as Array).size() >= 2, "%s: its engines" % tag)
				check((lay["legs"] as Array).size() >= 3, "%s: three legs or more to stand on" % tag)
				var box: AABB = dz["box"]
				check(absf(box.position.z + reach) < reach * 0.25 and absf(box.end.z - reach) < reach * 0.12, "%s: its length as asked (%.1f .. %.1f of %.1f)" % [tag, box.position.z, box.end.z, reach])
				var door: Dictionary = lay["door"]
				check(not door.is_empty(), "%s: a doorway in its stern" % tag)
				if door.is_empty():
					continue
				check(float(door["h"]) >= 1.9 and float(door["hw"]) >= 0.5, "%s: a doorway to walk through (%.2f x %.2f m)" % [tag, float(door["hw"]) * 2.0, door["h"]])
				check(float(door["ang"]) < ShipKit.RAMP_SLOPE + 0.01, "%s: a ramp to walk up (%.0f degrees)" % [tag, rad_to_deg(door["ang"])])
				check(float(lay["ground"]) < box.position.y - 0.2 or (lay["legs"] as Array).size() > 0, "%s: stands clear of the ground" % tag)
				# Its ramp, down: its far end on the ground.
				var fr := ShipKit.frames(dz["parts"], {"gear": 1.0, "ramp": 1.0})
				var names: Array = (dz["parts"] as Array).map(func(p): return str(p["name"]))
				var di := names.find("Door")
				check(di >= 0, "%s: its door a part of its own" % tag)
				var ri := names.find("Ramp")
				var tip: Vector3 = (fr[di] as Transform3D) * Vector3(0, 0, door["h"])
				if ri >= 0:
					var ext := 0.0
					for p3: Vector3 in (dz["parts"][ri]["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array):
						ext = maxf(ext, p3.z)
					tip = (fr[ri] as Transform3D) * Vector3(0, 0.04, ext)
				check(absf(tip.y - float(lay["ground"])) < 0.2, "%s: the ramp's end on the ground (%.2f over it)" % [tag, tip.y - float(lay["ground"])])
				# Its legs, down: their feet on the ground too; up: inside its box.
				for i in names.size():
					if not str(names[i]).begins_with("Leg"):
						continue
					var lo := INF
					for p3: Vector3 in (dz["parts"][i]["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array):
						lo = minf(lo, ((fr[i] as Transform3D) * p3).y)
					check(absf(lo - float(lay["ground"])) < 0.05, "%s: %s's foot on the ground (%.2f)" % [tag, names[i], lo - float(lay["ground"])])


func test_rooms_fit_every_ship_with_a_boarding_bay() -> void:
	for emp in EMPIRES:
		for kind in _kinds(emp):
			var reach := CosmosHull.size_of(kind, emp) * 11.0
			var big: bool = CosmosHull.DESIGN.get(kind, kind) in EmpireHulls.BIG_KINDS
			for v in EmpireHulls.VARIANTS:
				var tag := "%s %s %d" % [emp if emp != "" else "plain", kind, v + 1]
				var dz := EmpireHulls.design(emp, big, v, reach)
				var door: Dictionary = dz["lay"]["door"]
				var out := TraderInteriorLook.make([dz["shell"], Transform3D.IDENTITY, dz["box"], float(door["sill"]), float(door["z"]), float(door["hw"]), float(door["h"])])
				if not check(not out.is_empty(), "%s: rooms fitted inside it" % tag):
					continue
				var rooms: Array = out["rooms"]
				check(str(rooms[-1][0]) in ["Boarding bay", "Cabin"] and rooms.size() >= (2 if reach > 12.5 else 1), "%s: its boarding bay at the door (%s)" % [tag, rooms.map(func(r): return r[0])])
				check(is_equal_approx(float(rooms[-1][2]), float(door["z"])), "%s: the bay reaches the door" % tag)
				check(out.has("pilot"), "%s: a pilot's seat" % tag)
				var low := INF
				for c in out["ceils"]:
					low = minf(low, float(c) - float(door["sill"]))
				check(low >= minf(2.1, float(door["h"])), "%s: standing room everywhere (%.2f m at the lowest)" % [tag, low])
				if rooms.size() > 1:
					check(out["leaf"] != null and float(out["lock"]) < float(door["z"]) - 2.0, "%s: an inner door to its bay" % tag)


func test_rig_poses_the_parts_and_goes_back_to_one_mesh() -> void:
	var root := Node3D.new()
	tree.root.add_child(root)
	EmpireHulls.place(root, "athens", "patrol", 16.5, 0)
	var holder := root.get_node("Hull") as Node3D
	var body := holder.get_node("Body") as MeshInstance3D
	var rig := ShipRig.of(root)
	check(not rig.is_empty() and body.mesh == rig["full"], "placed: one mesh, as it flies")
	var kids := holder.get_child_count()
	ShipRig.pose(holder, 1.0, 1.0)
	check(body.mesh == rig["core"] and holder.get_child_count() > kids + 4, "its gear out: its body and its parts (%d)" % (holder.get_child_count() - kids))
	var door := holder.get_node_or_null("Door") as MeshInstance3D
	var leg := holder.get_node_or_null("Leg0") as MeshInstance3D
	check(door != null and leg != null and door.visible and leg.visible, "its door and its legs in")
	var down := door.transform
	ShipRig.pose(holder, 1.0, 0.0)
	check(not door.transform.is_equal_approx(down) and absf(door.transform.basis.z.y - 1.0) < 0.01, "the ramp up: the door standing in its doorway")
	ShipRig.pose(holder, 0.0, 0.0)
	check(body.mesh == rig["full"] and not door.visible, "all up again: one mesh")
	check((rig["full"] as Mesh).get_meta("solid_id") == (rig["core"] as Mesh).get_meta("solid_id"), "one solid for both its bodies")
	root.queue_free()
	EmpireHulls.finish()
	await tree.process_frame


func test_a_landed_ship_walks_from_ramp_to_cockpit() -> void:
	for kind in ["patrol", "trader"]:
		var s := CosmosNpcShip.new()
		tree.root.add_child(s)
		s.setup("patrol" if kind == "patrol" else "trader", null, 5, "sparta", kind)
		s._make_gear()
		check(not s.ramp_info().is_empty() and s._gear.size() >= 3, "%s: its ramp and legs noted" % kind)
		var inn := s.make_interior()
		var t0 := Time.get_ticks_msec()
		while not inn.built and Time.get_ticks_msec() - t0 < patience(10000):
			await tree.process_frame
		if check(inn.ok, "%s: its rooms in" % kind):
			s._ramp_k = 1.0
			s._gear_k = 1.0
			s._gear_show()
			check(absf(inn.foot.y + s.rest_height()) < 0.05, "%s: the ramp's foot on the deck it stands on" % kind)
			check(inn.steps_on(Vector3(0, inn.foot.y + 0.1, inn.foot.z - 0.2)), "%s: stepped onto from its foot" % kind)
			check(is_equal_approx(inn.floor_y(Vector3(0, inn.sill, inn.z_aft - 0.5)), inn.sill), "%s: its floor at the sill" % kind)
			check(inn.room_at(Vector3(0, inn.sill, inn.z_aft - 1.0)) == "boarding bay", "%s: in at the boarding bay (%s)" % [kind, inn.room_at(Vector3(0, inn.sill, inn.z_aft - 1.0))])
			check(inn.pilot_pos != Vector3.INF and inn.pilot_pos.z < inn.lock_z, "%s: the pilot's seat forward of the bay" % kind)
			check(inn._leaves.size() == 2, "%s: the inner door's two leaves" % kind)
			inn._process(0.5)
			inn._process(0.5)
			check((inn._leaves[0] as Node3D).position.x > 0.5, "%s: the ramp down - the inner door open" % kind)
			check(not s.door_box().has_point(Vector3(0, inn.sill + 1.0, inn.z_aft - 3.0)) and s.door_box().has_point(Vector3(0, inn.sill + 1.0, inn.z_aft + 0.5)), "%s: the hull's solid open at the doorway" % kind)
			if kind == "trader":
				_two_decks(inn)
		s.queue_free()
		await tree.process_frame
	EmpireHulls.finish()


## A trader's two decks: the works under (the engine room, the hold), the bridge over; the stair walked up, the lift
## ridden, neither its well nor its shaft fallen into.
func _two_decks(inn: CosmosNpcInterior) -> void:
	var st := inn.stair_w()
	var lf := inn.lift_w()
	if not check(not st.is_empty() and not lf.is_empty(), "trader: two decks - a stair and a lift"):
		return
	var up: Dictionary = inn.get_meta("up")
	var y := float(up["y"])
	check(y - inn.sill >= 2.5 and y - inn.sill <= 2.9, "a storey between its decks (%.2f m)" % (y - inn.sill))
	check(inn.rooms.map(func(r): return r[0]).has("Engine room") and (up["rooms"] as Array)[0][0] == "Bridge", "the engine room under, the bridge over (%s / %s)" % [str(inn.rooms), str(up["rooms"])])
	check(inn.level_of(inn.pilot_pos) == 1, "the pilot's seat off the upper deck (the bridge's, under its glass)")
	var low_ceil := float(inn.ceiling_y(Vector3(0, inn.sill, (float(up["z0"]) + float(up["z1"])) * 0.5)))
	check(low_ceil - inn.sill >= 2.3 and low_ceil < y, "the lower deck's ceiling under the upper's floor (%.2f m)" % (low_ceil - inn.sill))
	check(float(inn.ceiling_y(Vector3(0, y, (float(up["z0"]) + float(up["z1"])) * 0.5))) - y >= 2.15, "standing room on the upper deck")
	# Up the stair: from its foot, along it, its floor rising under you - at its top on the upper deck.
	var xs := (float(st[0]) + float(st[1])) * 0.5
	var p := Vector3(xs, inn.sill, float(st[3]) + 0.6)
	var rose := true
	var last := p.y
	for k in 60:
		p.z -= 0.1
		p = inn.confine(p, 0.45)
		p.y = inn.floor_y(p)
		rose = rose and p.y >= last - 0.001
		last = p.y
	check(rose and absf(p.y - y) < 0.01 and inn.level_of(p) == 1 and p.z < float(st[2]), "up the stair onto the upper deck (%s)" % str(p))
	check(inn.room_at(Vector3(xs, ShipInteriorLook.stair_y(st, (float(st[2]) + float(st[3])) * 0.5), (float(st[2]) + float(st[3])) * 0.5)) == "the stair", "on the stair")
	# Its well and its shaft: never walked into from the upper deck.
	var well := inn.confine(Vector3(xs, y, (float(st[2]) + float(st[3])) * 0.5 + 0.8), 0.45)
	check(well.x > float(st[1]) or inn.level_of(well) == 0 or ShipInteriorLook.on_stair(st, Vector3(well.x, ShipInteriorLook.stair_y(st, well.z), well.z)), "the stairwell railed off (%s)" % str(well))
	var mid := Vector3((float(lf[0]) + float(lf[1])) * 0.5, y, (float(lf[2]) + float(lf[3])) * 0.5)
	check(not ShipInteriorLook.in_shaft(lf, inn.confine(mid, 0.45)), "the lift's shaft gated while its platform's down")
	# The lift: stood on at the lower deck - up it goes, you with it; at the top its gate open, the upper deck walked off onto.
	var on := Vector3(mid.x, inn.sill, mid.z)
	check(absf(inn.floor_y(on) - inn.sill) < 0.01, "its platform at the lower deck")
	for k in 200:
		ShipInteriorLook.lift_step(inn, lf, on, 0.05)
		on.y = inn.floor_y(on)
	check(absf(inn.lift_y() - y) < 0.01 and absf(on.y - y) < 0.01, "ridden up to the upper deck (%.2f)" % on.y)
	var off := inn.confine(Vector3(float(lf[0]) - 1.2, on.y, on.z), 0.45)
	check(off.x < float(lf[0]) and inn.level_of(off) == 1, "off it onto the upper deck")
	check(inn.confine(Vector3(mid.x, inn.sill, mid.z), 0.45).distance_to(Vector3(mid.x, inn.sill, mid.z)) > 0.3, "its shaft gated at the lower deck while it's up")
	# Its pilot's way to his seat: in at the door, up the stair.
	var path := CosmosNpc.deck_path(inn, Vector3(0, inn.sill, inn.z_aft - 0.6), CosmosNpc.beside_seat(inn))
	check(path.any(func(q): return absf(q.x - xs) < 0.01 and q.z > float(st[3])) and path.any(func(q): return absf(q.x - xs) < 0.01 and q.z < float(st[2])), "its pilot's way to his seat up the stair (%s)" % str(path))


## One bridge a ship (2026-12-09): the seats under its canopy one set - the pilot's (and a passenger's beside him where
## there's room) on their dais, made once (TraderInteriorLook._nose: the hull's "Cockpit" flying, the same aboard); the
## pilot's eyes under the glass - first person in flight sits there (CosmosShip.pilot_eye); its room walked into from
## the bridge's deck.
func test_one_bridge_under_the_canopy() -> void:
	for emp in EMPIRES:
		for kind in _kinds(emp):
			var reach := CosmosHull.size_of(kind, emp) * 11.0
			var big: bool = CosmosHull.DESIGN.get(kind, kind) in EmpireHulls.BIG_KINDS
			var tag := "%s %s" % [emp if emp != "" else "plain", kind]
			var dz := EmpireHulls.design(emp, big, 0, reach)
			var lay: Dictionary = dz["lay"]
			var ck: Dictionary = lay.get("canopy", {})
			var n: Dictionary = lay.get("cockpit", {})
			if not check(not ck.is_empty() and not n.is_empty(), "%s: a bridge under its canopy" % tag):
				continue
			var seats: Array = n["seats"]
			check(seats.size() >= 1 and seats.size() <= 2, "%s: one pilot's seat (and a passenger's) - %d" % [tag, seats.size()])
			check(not ck.has("well") and (dz["cockpit"] as Array).size() > 0, "%s: its seats made once, the hull's own furniture gone" % tag)
			var eye: Vector3 = lay["pilot"]
			check(eye == n["eye"] and is_equal_approx(eye.y, (seats[0] as Vector3).y + TraderInteriorLook.SEATED_EYE), "%s: the pilot's eyes over his seat" % tag)
			check(eye.z > float(ck["a"]) and eye.z < float(ck["b"]), "%s: his eyes under the glass (%.2f in %.2f .. %.2f)" % [tag, eye.z, ck["a"], ck["b"]])
			var gm := ArrayMesh.new()
			gm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dz["glass"])
			var tm := TriangleMesh.new()
			tm.create_from_faces(gm.get_faces())
			var hit: Dictionary = tm.intersect_ray(eye, Vector3.UP)
			var top := (hit["position"] as Vector3).y if not hit.is_empty() else -INF
			check(top > eye.y + 0.1, "%s: the glass over his head (%.2f m)" % [tag, top - eye.y])
			var con: Array = n["console"]
			check(float(con[1]) < eye.y - 0.3, "%s: its console low, under his sightline" % tag)
	EmpireHulls.finish()


## A wide spread of designs (the user's: "a wide diversity of design" - not every hull a tube): every fleet's designs of
## different body kinds (ShipKit.PROFILES), most of the kinds used, no plain round tube left; engine clusters of many
## sizes (one big one up to six), outrigger engine pods on pylons on some; and every ship its manoeuvring thrusters -
## firing up, down and to both sides (ShipKit.rcs - ship_thrusters.gd fires them).
func test_a_wide_diversity_of_designs() -> void:
	var profiles := {}
	var counts := {}
	var pods := 0
	var looks := {}
	for emp in EMPIRES:
		var mine := {}
		for big: bool in [false, true]:
			for v in EmpireHulls.VARIANTS:
				var tag := "%s %s %d" % [emp if emp != "" else "plain", "big" if big else "small", v]
				var dz := EmpireHulls.design(emp, big, v, 40.0 if big else 14.0)
				var lay: Dictionary = dz["lay"]
				var prof := str(lay.get("profile", "round"))
				check(prof != "round" and prof in ShipKit.PROFILES, "%s: a body of its own shape, not a plain tube (%s)" % [tag, prof])
				profiles[prof] = true
				mine[prof] = true
				var n := (lay.get("engines", []) as Array).size()
				counts[n] = true
				check(n >= 1 and n <= 8, "%s: 1 to 8 engines (%d)" % [tag, n])
				if not (lay.get("pods", []) as Array).is_empty():
					pods += 1
				looks["%s %d" % [prof, n]] = looks.get("%s %d" % [prof, n], 0) + 1
				var dirs := {}
				for r: Array in lay.get("rcs", []):
					var w: Vector3 = r[1]
					dirs[Vector3(signf(roundf(w.x)), signf(roundf(w.y)), 0)] = true
				for want: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]:
					check(dirs.has(want), "%s: a thruster firing %s" % [tag, want])
		check(mine.size() >= 2, "%s: its designs of more than one shape" % (emp if emp != "" else "plain"))
	check(profiles.size() >= 5, "five body kinds or more across the fleets (%s)" % [profiles.keys()])
	check(counts.size() >= 4 and counts.has(6), "engine clusters of many sizes, six among them (%s)" % [counts.keys()])
	check(pods >= 8, "outrigger engine pods on many designs (%d)" % pods)
	EmpireHulls.finish()


## The bridge's cockpit walked into from its room, to the pilot's seat (CosmosNpc's way); the camera aboard never through
## its walls.
func test_a_clear_walk_from_the_bridge_to_its_seat() -> void:
	for emp in EMPIRES.slice(0, EMPIRES.size() - 1):   # (the plain designs: no ship of the game's flies them alone)
		for kind in (["pirate", "trader"] if emp == "pirates" else ["fighter", "trader", "freighter"]):
			var s := CosmosNpcShip.new()
			tree.root.add_child(s)
			s.setup({"fighter": "patrol", "pirate": "pirate"}.get(kind, "trader"), null, 4, emp, kind)
			s._make_gear()
			var tag := "%s %s" % [emp if emp != "" else "plain", kind]
			var inn := s.make_interior()
			if not check(inn != null, "%s: its ramp, its rooms" % tag):
				s.queue_free()
				continue
			var t0 := Time.get_ticks_msec()
			while not inn.built and Time.get_ticks_msec() - t0 < patience(10000):
				await tree.process_frame
			var n := inn.nose()
			if check(inn.ok and not n.is_empty(), "%s: its rooms in, a cockpit under its glass" % tag):
				check(inn.pilot_pos == (n["seats"] as Array)[0], "%s: the pilot's seat the cockpit's" % tag)
				var eye: Vector3 = inn.get_meta("eye")
				check(eye.is_equal_approx(ShipRig.layout(s).get("pilot", Vector3.INF)), "%s: first person in flight from that seat (its layout's pilot - CosmosShip.pilot_eye, CosmosSea's pilots)" % tag)
				var k := int(n["k"])
				var p := Vector3(0, float(n["yb"]), maxf(float(n["z1"]), inn.pilot_pos.z + 0.6) + 1.0)   # (in the room, aft of a seat that stands in it)
				p = inn.confine(p, 0.4)
				p.y = inn.floor_y(p)
				check(inn.level_of(p) == k, "%s: in the bridge's room (%s)" % [tag, str(p)])
				var goal := CosmosNpc.beside_seat(inn)
				var path := CosmosNpc.deck_path(inn, p, goal)
				for q: Vector3 in path:
					for i in 400:
						var d := Vector2(q.x - p.x, q.z - p.z)
						if d.length() < 0.05:
							break
						var step := d.limit_length(0.1)
						p = inn.confine(Vector3(p.x + step.x, p.y, p.z + step.y), 0.3)
						p.y = inn.floor_y(p)
				check(Vector2(p.x - goal.x, p.z - goal.z).length() < 0.35 and absf(p.y - goal.y) < 0.3, "%s: walked from the bridge to beside the seat (%s, %s)" % [tag, str(p), str(goal)])
				check(p.y + 1.7 < inn.ceiling_y(p) + 0.05, "%s: standing room there (%.2f m)" % [tag, inn.ceiling_y(p) - p.y])
			s.queue_free()
			await tree.process_frame
	EmpireHulls.finish()


## Decks by a hull's size: a shuttle two, a trader two or three, a freighter four - the lower one the engine room and
## the hold, the top the bridge, the crew's quarters (their mess) between or beside it; one lift through them all.
func test_decks_by_their_size() -> void:
	for emp in ["athens", "sparta", "minoa", "mycenae", "ionia", "cyclades", "pirates"]:
		for kind in ["shuttle", "trader", "freighter"]:
			var reach := CosmosHull.size_of(kind, emp) * 11.0
			var dz := EmpireHulls.design(emp, true, 0, reach)
			var door: Dictionary = dz["lay"]["door"]
			var out := TraderInteriorLook.make([dz["shell"], Transform3D.IDENTITY, dz["box"], float(door["sill"]), float(door["z"]), float(door["hw"]), float(door["h"]), dz["lay"].get("hatch", {})])
			var tag := "%s %s" % [emp, kind]
			if not check(not out.is_empty(), "%s: rooms in it" % tag):
				continue
			var ds: Array = out["decks"]
			var n := ds.size() + 1
			var want: Array = {"shuttle": [2, 2], "trader": [2, 3], "freighter": [4, 4]}[kind]
			check(n >= int(want[0]) and n <= int(want[1]), "%s: %d decks (%d..%d by its size)" % [tag, n, want[0], want[1]])
			if ds.is_empty():
				continue
			check((out["rooms"] as Array).map(func(r): return r[0]).has("Engine room"), "%s: the engine room on the lower deck" % tag)
			check(((ds.back()["rooms"] as Array)[0][0]) == "Bridge", "%s: the bridge on the top deck" % tag)
			var names: Array = []
			for d: Dictionary in ds:
				names.append_array((d["rooms"] as Array).map(func(r): return r[0]))
			check(names.has("Crew quarters"), "%s: the crew's quarters (%s)" % [tag, names])
			check(ShipInteriorLook.lift_levels(ds[0]["lift"]).size() == n, "%s: its lift serves every deck" % tag)
			var kinds: Array = (out["posts"] as Array).map(func(q): return q[0])
			for k in ["helm", "engine", "rest"]:
				check(kinds.has(k), "%s: a station for its %s (%s)" % [tag, k, kinds])
			for q: Array in out["posts"]:   # (each on a deck's floor - a bunk's on one)
				var y := float(q[1].y)
				var on := func(f: float) -> bool: return absf(y - f) < 0.01 if str(q[0]) != "bed" else (y - f > 0.3 and y - f < 2.0)
				check(on.call(float(door["sill"])) or ds.any(func(d): return on.call(float(d["y"]))), "%s: its %s on a deck" % [tag, q[0]])
	EmpireHulls.finish()
	await tree.process_frame


## Your crew's stations: each on its deck's floor, in a room, clear of what stands there (but a seat).
func test_your_crew_stations() -> void:
	for q: Array in ShipInteriorLook.CREW_POSTS:
		var p: Vector3 = q[1]
		var deck := 1 if p.y > 0.0 else 0
		var inside := ShipInteriorLook.ROOMS.any(func(r): return int(r[5]) == deck and absf(p.x) < float(r[1]) and p.z > float(r[2]) and p.z < float(r[3]))
		inside = inside or (deck == 1 and ShipInteriorLook.nooks().any(func(n): return p.x > float(n[0]) and p.x < float(n[2]) and p.z > float(n[1]) and p.z < float(n[3])))   # (a window bay's bench)
		check(inside, "%s: in a room on its deck (%s)" % [q[0], p])
		var clear := not ShipInteriorLook.BLOCKS.any(func(b): return int(b[4]) == deck and p.x > float(b[0]) and p.x < float(b[2]) and p.z > float(b[1]) and p.z < float(b[3]))
		check(clear or str(q[3]) in ["sit", "stool", "sleep"], "%s: clear of the furniture (or sat or lying on it)" % q[0])


## A freighter's crew: made as you come aboard - six of them in its empire's dress, at their stations - about their
## rounds (the stairs, the lift - to every deck it serves), and let go once you're far.
func test_a_crew_aboard_then_let_go() -> void:
	var s := CosmosNpcShip.new()
	tree.root.add_child(s)
	s.setup("trader", null, 11, "athens", "freighter")
	s._make_gear()
	var inn := s.make_interior()
	var t0 := Time.get_ticks_msec()
	while not inn.built and Time.get_ticks_msec() - t0 < patience(15000):
		await tree.process_frame
	if not check(inn.ok and inn.deck_count() == 4, "its four decks in (%d)" % inn.deck_count()):
		s.queue_free()
		return
	s.set_process(false)
	inn.set_process(false)
	var fake := GDScript.new()
	fake.source_code = "extends Node3D\nvar walker: Node3D\nvar deck: Node\nfunc focus() -> Node3D:\n\treturn walker\n"
	fake.reload()
	var c: Node3D = fake.new()
	var w: Node3D = fake.new()
	tree.root.add_child(c)
	tree.root.add_child(w)
	c.set("walker", w)
	s.cosmos = c
	w.global_position = inn.to_global(Vector3(0, inn.sill, inn.z_aft - 1.0))
	w.set("deck", inn)
	# The lift: sent to each deck in turn - there.
	for k in inn.deck_count():
		inn.lift_go(k)
		for j in 200:
			inn._lift_process(0.05)
		check(absf(inn.lift_y() - inn.deck_y(k)) < 0.01, "the lift to deck %d (%.2f / %.2f)" % [k, inn.lift_y(), inn.deck_y(k)])
	var CREW: GDScript = load("res://scripts/world/life/ship_crew.gd")
	for j in 80:
		CREW.tick(inn, "athens", 0.05)
	var crew := inn.get_node_or_null("Crew")
	if not check(crew != null, "its crew made as you come aboard"):
		s.queue_free()
		c.queue_free()
		w.queue_free()
		return
	var ms: Array = crew.get("members")
	check_eq(ms.size(), 7, "six of them on a freighter's four decks, the barman besides")
	var posts: Array = inn.get_meta("posts")
	for m: Dictionary in ms:
		var x: CosmosNpc = m["npc"]
		if not check(x != null and is_instance_valid(x), "%s made" % m["home"]):
			continue
		check(x.position.distance_to(posts[int(m["post"])][1]) < 0.01, "the %s at his station" % m["home"])
		check(x.model_id in ["athenian", "minoan"] and x.get_child_count() > 0, "in the empire's dress (%s)" % x.model_id)
	# One of them from the engine room up to the bridge by the lift: on at its gate, carried, off at the top.
	var eng: Dictionary = ms.filter(func(m): return m["home"] == "engine")[0]
	var helm := posts.find(posts.filter(func(q): return q[0] == "sensors" or q[0] == "comms")[0])
	var lf := inn.lift_w()
	var lv := ShipInteriorLook.lift_levels(lf)
	var x0: CosmosNpc = eng["npc"]
	var to: Vector3 = posts[helm][1]
	crew.call("_take", ms.find(eng), helm)
	eng["legs"] = [["walk", crew.call("_path", x0.position, crew.call("_gate", lf, lv[0]))], ["lift", lv[0], lv[3]], ["walk", crew.call("_path", crew.call("_gate", lf, lv[3]), to)]]
	eng["leg"] = 0
	eng["sub"] = ""
	var rode := false
	var off_floor := 0.0
	for j in 3000:
		CREW.tick(inn, "athens", 0.05)
		inn._lift_process(0.05)
		if str(eng["sub"]) == "ride":
			rode = true
		elif (eng["legs"] as Array).size() > 0 and str(eng["sub"]) == "" and not ShipInteriorLook.in_shaft(lf, x0.position, 0.1):
			off_floor = maxf(off_floor, absf(x0.position.y - inn.floor_y(x0.position)))
		if (eng["legs"] as Array).is_empty():
			break
	check(rode, "he rode the lift")
	check(x0.position.distance_to(to) < 0.05 and inn.level_of(x0.position) == 3, "up on the bridge at his new station (%s)" % x0.position)
	check(off_floor < 0.05, "on the floor all the way (%.2f m off at most)" % off_floor)
	# Their rounds a while: each on a deck's floor (or a stair, the lift's platform) all along.
	var bad := 0
	var moved := 0
	for j in 4000:
		CREW.tick(inn, "athens", 0.1)
		inn._lift_process(0.1)
		if j % 20 == 0:
			for m: Dictionary in ms:
				var x: CosmosNpc = m["npc"]
				if not (m["legs"] as Array).is_empty():
					moved += 1
				var abed: bool = (m["legs"] as Array).is_empty() and int(m["post"]) >= 0 and str(posts[int(m["post"])][0]) == "bed"   # (asleep on his bunk)
				if str(m["sub"]) == "" and not abed and not ShipInteriorLook.in_shaft(lf, x.position, 0.1) and absf(x.position.y - inn.floor_y(x.position)) > 0.05:
					bad += 1
	check(moved > 0, "about their rounds")
	check_eq(bad, 0, "never off a floor")
	# Far off: let go.
	w.set("deck", null)
	w.global_position = inn.to_global(Vector3(0, 0, 600.0))
	CREW.tick(inn, "athens", 0.05)
	check(inn.get_node_or_null("Crew") == null, "let go once you're far")
	s.queue_free()
	c.queue_free()
	w.queue_free()
	await tree.process_frame
	EmpireHulls.finish()


## Your ship's cabins: one a crewman (a bunk each - every one of your crew, the barman too), the captain's (yours) the
## largest, off the corridor; the corridor itself clear (no beds, no sofas in it); the lounge's windows open through to the
## hull's glass, its bar with the barman's place behind it.
func test_your_cabins_and_lounge() -> void:
	var area := func(c: Array) -> float: return absf(float(c[3]) - float(c[1])) * absf(float(c[4]) - float(c[2]))
	var cap: Array = ShipInteriorLook.CABINS.filter(func(c): return str(c[0]) == "captain")
	if not check_eq(cap.size(), 1, "the captain's cabin"):
		return
	for c: Array in ShipInteriorLook.CABINS:
		if c != cap[0]:
			check(area.call(cap[0]) > area.call(c) * 2.0, "the captain's the largest (%.1f m2 / %s %.1f)" % [area.call(cap[0]), c[0], area.call(c)])
	var beds := ShipInteriorLook.CREW_POSTS.filter(func(q): return str(q[0]) == "bed")
	check(beds.size() >= 4, "a bunk for each of your crew and the barman (%d)" % beds.size())
	for q: Array in beds:
		var p: Vector3 = q[1]
		var inside := ShipInteriorLook.CABINS.any(func(c): return str(c[0]) != "captain" and p.x > minf(float(c[1]), float(c[3])) and p.x < maxf(float(c[1]), float(c[3])) and p.z > float(c[2]) and p.z < float(c[4]))
		check(inside, "a bunk in a crewman's cabin (%s)" % p)
		check(q.size() > 4 and (q[4] as Array).size() >= 2, "a way in to it through its door")
	for b: Array in ShipInteriorLook.BLOCKS:   # (the corridor down the middle of the quarters: clear)
		if int(b[4]) == 1 and float(b[3]) > -9.0 and float(b[1]) < 2.0:
			check(float(b[0]) >= ShipInteriorLook.HALL - 0.01 or float(b[2]) <= -ShipInteriorLook.HALL + 0.01, "nothing in the corridor (%s)" % str(b))
	check(ShipInteriorLook.CREW_POSTS.any(func(q): return str(q[0]) == "bar"), "the barman's place behind the bar")
	var h := MinoanShip.build()
	var ports: Array = h["lay"].get("ports", [])
	check(not ports.is_empty() and (h["glass"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 0, "the hull's windows - its glass")
	var cut := ShipInteriorLook.window_cut(ShipInteriorLook.layout())
	check(float(cut[1]) - float(cut[0]) > 3.0 and float(cut[5]) > float(cut[4]) + 1.0, "the lounge's bays out to them (%s)" % str(cut))
	for n: Array in ShipInteriorLook.nooks():
		check(absf(float(n[2]) - float(n[0])) > 1.5, "a bay to walk out into")


## Every trading ship's quarters: a cabin each for its crew (two to a cabin, bunks two-high, on the smallest), the
## captain's the largest; a lounge aft of them, its bar and the barman's place, chairs to rest in; windows through its
## walls where the hull has them.
func test_every_ship_cabins_and_lounge() -> void:
	for emp: String in EMPIRES:
		for kind: String in ["shuttle", "trader", "freighter"]:
			var dz := EmpireHulls.design(emp, true, 0, CosmosHull.size_of(kind, emp) * 11.0)
			var door: Dictionary = dz["lay"]["door"]
			var out := TraderInteriorLook.make([dz["shell"], Transform3D.IDENTITY, dz["box"], float(door["sill"]), float(door["z"]), float(door["hw"]), float(door["h"]), dz["lay"].get("hatch", {}), dz["lay"].get("ports", [])])
			var tag := "%s %s" % [emp, kind]
			if not check(not out.is_empty(), "%s: rooms" % tag):
				continue
			var posts: Array = out["posts"]
			var decks := 1 + (out.get("decks", []) as Array).size()
			var want: int = TraderInteriorLook.CREW[decks] + 1
			var beds := posts.filter(func(q): return str(q[0]) == "bed").size()
			check(beds >= (want if kind != "shuttle" else 2), "%s: bunks for its crew (%d for %d)" % [tag, beds, want])
			var cabs: Array = out["cabins"]
			var cap: Array = cabs.filter(func(c): return str(c[0]) == "captain")
			if check_eq(cap.size(), 1, "%s: the captain's cabin" % tag):
				var area := func(c: Array) -> float: return (float(c[3]) - float(c[1])) * (float(c[4]) - float(c[2]))
				check(cabs.all(func(c): return c == cap[0] or area.call(c) < area.call(cap[0])), "%s: the captain's the largest" % tag)
			check(posts.any(func(q): return str(q[0]) == "bar"), "%s: the lounge's bar" % tag)
			check(posts.filter(func(q): return str(q[0]) == "rest").size() >= 3, "%s: seats in the lounge" % tag)
			if not (dz["lay"].get("ports", []) as Array).is_empty() and decks > 1:
				check((out["decks"] as Array).any(func(d): return not (d.get("win", []) as Array).is_empty()), "%s: the lounge's windows" % tag)


## A crewman's watch over: off to his own cabin, laid on his bunk asleep - and back to his station for his next.
func test_a_crewman_to_bed_after_his_watch() -> void:
	var s := CosmosNpcShip.new()
	tree.root.add_child(s)
	s.setup("trader", null, 7, "athens", "trader")
	s._make_gear()
	var inn := s.make_interior()
	var t0 := Time.get_ticks_msec()
	while not inn.built and Time.get_ticks_msec() - t0 < patience(15000):
		await tree.process_frame
	if not check(inn.ok, "its rooms in"):
		s.queue_free()
		return
	s.set_process(false)
	inn.set_process(false)
	var fake := GDScript.new()
	fake.source_code = "extends Node3D\nvar walker: Node3D\nvar deck: Node\nfunc focus() -> Node3D:\n\treturn walker\n"
	fake.reload()
	var c: Node3D = fake.new()
	var w: Node3D = fake.new()
	tree.root.add_child(c)
	tree.root.add_child(w)
	c.set("walker", w)
	s.cosmos = c
	w.global_position = inn.to_global(Vector3(0, inn.sill, inn.z_aft - 1.0))
	w.set("deck", inn)
	var keep := Galaxy.time
	var CREW: GDScript = load("res://scripts/world/life/ship_crew.gd")
	var sh: float = CREW.SHIFT
	Galaxy.time = sh * 1.5   # (watch 0 on duty, 1 asleep - 2 at ease)
	for j in 60:
		CREW.tick(inn, "athens", 0.05)
	var crew := inn.get_node_or_null("Crew")
	var ms: Array = crew.get("members") if crew else []
	var posts: Array = inn.get_meta("posts")
	var m0: Array = ms.filter(func(m): return int(m["watch"]) == 0 and int(m["bed"]) >= 0)
	if not check(not m0.is_empty(), "a crewman with a bunk of his own"):
		Galaxy.time = keep
		s.queue_free()
		c.queue_free()
		w.queue_free()
		return
	var m: Dictionary = m0[0]
	var x: CosmosNpc = m["npc"]
	check(str(posts[int(m["post"])][0]) != "bed", "on his watch: at a station")
	Galaxy.time = sh * 2.95   # (his watch over: off - past his time at ease)
	for j in 6000:
		CREW.tick(inn, "athens", 0.1)
		Galaxy.time = sh * 2.95
		if (m["legs"] as Array).is_empty() and int(m["post"]) == int(m["bed"]):
			break
	var bed: Array = posts[int(m["bed"])]
	check_eq(str(m["mode"]), "sleep", "his watch over: asleep")
	check(x.position.distance_to(bed[1]) < 0.05, "on his own bunk (%s / %s)" % [x.position, bed[1]])
	check_eq(str(x.get_meta("crew_mode", "")), "sleep", "lying asleep")
	Galaxy.time = sh * 3.1   # (his next watch: up and back to it)
	for j in 6000:
		CREW.tick(inn, "athens", 0.1)
		Galaxy.time = sh * 3.1
		if (m["legs"] as Array).is_empty() and int(m["post"]) != int(m["bed"]):
			break
	check(str(posts[int(m["post"])][0]) != "bed", "up for his next watch, at a station")
	Galaxy.time = keep
	s.queue_free()
	c.queue_free()
	w.queue_free()


## Every design with a cargo hatch (every ShipDesigns design's hull - each empire's, each kind's, the tall holds', your
## own Atrapos): its opening cut square in its skin, a flat frame round it (one plane, outside the skin), and nothing
## of the hull's outside - plates, pods, boxes, its moving parts at rest and landed - across the opening, its frame,
## its doors' swing, its boarding stair's way down or the loader's lane in front of it (ShipKit.hatch_keep).
func test_cargo_hatches_kept_clear() -> void:
	var seen := {}
	var checked := 0
	var cleared := 0
	var named: Array = []
	for id in ShipDesigns.ids():
		var h := ShipDesigns.hull_of(id)
		var key := "minoan"
		if not h["minoan"]:
			var big: bool = CosmosHull.DESIGN.get(h["kind"], h["kind"]) in EmpireHulls.BIG_KINDS
			key = "%s|%d|%d|%.1f" % [EmpireHulls._emp(str(h["emp"])), int(big), int(h["variant"]), float(h["reach"])]
		if seen.has(key):
			continue
		seen[key] = id
		var d: Dictionary
		if h["minoan"]:
			d = MinoanShip.build()
		else:
			d = EmpireHulls.design(EmpireHulls._emp(str(h["emp"])), CosmosHull.DESIGN.get(h["kind"], h["kind"]) in EmpireHulls.BIG_KINDS, int(h["variant"]), float(h["reach"]))
		var lay: Dictionary = d["lay"]
		if not lay.has("hatch"):
			continue
		checked += 1
		var hc: Dictionary = lay["hatch"]
		if int(lay.get("hatch_cleared", 0)) > 0:
			cleared += 1
		for b: AABB in lay.get("hatch_dropped", []):
			if maxf(b.size.x, maxf(b.size.y, b.size.z)) > 3.0:
				print("  %s dropped a big piece: %s" % [id, b])
		check(float(hc["x"]) > float(hc["xf"]) and float(hc["xf"]) >= float(hc["xs"]), "%s: its frame's face out past the skin (%.2f, the skin %.2f..%.2f)" % [id, hc["x"], hc["xs"], hc["xf"]])
		var keep := ShipKit.hatch_keep(hc, float(lay.get("ground", float(hc["y0"]) - 3.0)))
		var left := ShipKit.hatch_clashes((d["core"] as Array)[Mesh.ARRAY_VERTEX], keep, lay.get("hatch_skin", [0, 0]))
		var parts: Array = d["parts"]
		for state: Dictionary in [{}, {"gear": 1.0}]:
			var fr := ShipKit.frames(parts, state)
			for i in parts.size():
				var sa: Array = parts[i]["skin_arrays"]
				if sa.is_empty() or (state.is_empty() and str(parts[i]["name"]).begins_with("Leg")):
					continue
				for c: Array in ShipKit.hatch_clashes(ShipKit.placed(sa, fr[i])[Mesh.ARRAY_VERTEX], keep if not state.is_empty() else keep.slice(0, 1)):   # (in flight: its doors shut - only the opening and its frame)
					left.append(c + [parts[i]["name"], "landed" if not state.is_empty() else "flying"])
		if not check(left.is_empty(), "%s: nothing across its hatch's way (%d: %s)" % [id, left.size(), str(left.slice(0, 3))]):
			named.append(id)
		# The cut square: no skin over the opening (its own triangles - the shell's - none inside the doorway's rectangle).
		var sh: PackedVector3Array = d["shell"]
		var through := 0
		var core: PackedVector3Array = (d["core"] as Array)[Mesh.ARRAY_VERTEX]
		var sk: Array = lay.get("hatch_skin", [0, 0])
		for t in range(int(sk[0]), int(sk[1])):
			var c: Vector3 = (core[t * 3] + core[t * 3 + 1] + core[t * 3 + 2]) / 3.0
			if c.x > 0.0 and c.z > float(hc["z0"]) + 0.01 and c.z < float(hc["z1"]) - 0.01 and c.y > float(hc["y0"]) + 0.01 and c.y < float(hc["y1"]) - 0.01 and c.x > float(hc["xs"]) - 0.05:
				through += 1
		check(through == 0, "%s: its opening clear - no skin across it (%d faces)" % [id, through])
	check(checked >= 40, "every hull with a cargo hatch looked at (%d)" % checked)
	print("cargo hatches: %d designs checked, %d had parts across the way (cleared), %d left with any%s" % [checked, cleared, named.size(), (": " + ", ".join(named)) if not named.is_empty() else ""])


## Every cargo hatch: no two faces on one plane facing one way and overlapping (they'd flicker - z-fighting) round its
## doorway - its frame, the skin about it, its two leaves shut and folded back, its stair stowed in the sill's slot and
## let down: everything 1 cm apart at least.
func test_cargo_hatches_no_flicker() -> void:
	var CH: GDScript = load("res://scripts/world/models/cargo_hatch.gd")
	var seen := {}
	var checked := 0
	var bad: Array = []
	for id in ShipDesigns.ids():
		var h := ShipDesigns.hull_of(id)
		var key := "minoan"
		if not h["minoan"]:
			var big: bool = CosmosHull.DESIGN.get(h["kind"], h["kind"]) in EmpireHulls.BIG_KINDS
			key = "%s|%d|%d|%.1f" % [EmpireHulls._emp(str(h["emp"])), int(big), int(h["variant"]), float(h["reach"])]
		if seen.has(key):
			continue
		seen[key] = id
		var d: Dictionary = MinoanShip.build() if h["minoan"] else EmpireHulls.design(EmpireHulls._emp(str(h["emp"])), CosmosHull.DESIGN.get(h["kind"], h["kind"]) in EmpireHulls.BIG_KINDS, int(h["variant"]), float(h["reach"]))
		var lay: Dictionary = d["lay"]
		if not lay.has("hatch"):
			continue
		checked += 1
		var hc: Dictionary = lay["hatch"]
		var ground := float(lay.get("ground", float(hc["y0"]) - 3.0))
		var near := AABB(Vector3(float(hc["xs"]) - 0.3, float(hc["y0"]) - 1.0, float(hc["z0"]) - 3.0), Vector3(float(hc["x"]) - float(hc["xs"]) + 1.0, float(hc["y1"]) - float(hc["y0"]) + 2.0, float(hc["z1"]) - float(hc["z0"]) + 6.0))
		var body: Array = []
		var v: PackedVector3Array = (d["core"] as Array)[Mesh.ARRAY_VERTEX]
		for t in v.size() / 3:
			if near.intersects(AABB(v[t * 3], Vector3.ZERO).expand(v[t * 3 + 1]).expand(v[t * 3 + 2]).grow(0.01)):
				body.append([v[t * 3], v[t * 3 + 1], v[t * 3 + 2]])
		var sets: Array = [["body", body]]
		var ls: Vector3 = CH.leaf_size(hc)
		for kk: float in [0.0, 1.0]:
			var tris: Array = []
			for fore in [true, false]:
				tris.append_array(_tris_of(CH.leaf_mesh(ls.x, ls.y, 1.0 if fore else -1.0), CH.leaf_xf(hc, fore, kk)))
			var st: Dictionary = CH.stair_of(hc, ground)
			var sp: Dictionary = CH.stair_pose(hc, st, float(CH.get("SLIDE_K")) if kk == 0.0 else kk, ground)   # (shut it's out of sight: slid out of its slot, then)
			var reach := (float(st["len"]) - float(st["sec"])) / maxf(int(st["n"]) - 1, 1)
			for i in int(st["n"]):
				var xf := Transform3D(Basis(Vector3.BACK, -float(sp["a"])), (sp["o"] as Vector3) + (sp["dir"] as Vector3) * reach * i * float(sp["ext"]) + Vector3(0, -0.012 * i, 0))
				tris.append_array(_tris_of(CH.stair_mesh(float(st["sec"]), float(st["w"]) - 0.06 * i, float(st["slope"])), xf))
			sets.append(["doors %s" % ("shut" if kk == 0.0 else "open"), tris])
		var fw := ShipKit.HATCH_FRAME_W + 0.03
		var frame := AABB(Vector3(float(hc["xs"]) - 0.12, float(hc["y0"]) - fw, float(hc["z0"]) - fw), Vector3(float(hc["x"]) - float(hc["xs"]) + 0.15, float(hc["y1"]) - float(hc["y0"]) + 2.0 * fw, float(hc["z1"]) - float(hc["z0"]) + 2.0 * fw))
		var found := _flicker(sets, frame)
		if not check(found.is_empty(), "%s: no faces flickering round its cargo hatch (%d: %s)" % [id, found.size(), str(found.slice(0, 2))]):
			bad.append(id)
	check(checked >= 40, "every hull with a cargo hatch looked at (%d)" % checked)
	print("cargo hatches, flicker: %d designs checked, %d with faces on one plane%s" % [checked, bad.size(), (": " + ", ".join(bad)) if not bad.is_empty() else ""])


func _tris_of(mesh: ArrayMesh, xf: Transform3D) -> Array:
	var out: Array = []
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx = a[Mesh.ARRAY_INDEX]
		if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
			for t in (idx as PackedInt32Array).size() / 3:
				out.append([xf * v[idx[t * 3]], xf * v[idx[t * 3 + 1]], xf * v[idx[t * 3 + 2]]])
		else:
			for t in v.size() / 3:
				out.append([xf * v[t * 3], xf * v[t * 3 + 1], xf * v[t * 3 + 2]])
	return out


## Pairs of triangles (the body's - one of them its hatch's frame's, in `frame` - with each other's and the doors' - shut,
## open) facing one way on one plane (within 1 cm) and overlapping: [[set, set, centre, centre, normal]...].
func _flicker(sets: Array, frame: AABB) -> Array:
	var out: Array = []
	var planes := {}
	for si in sets.size():
		for tr: Array in sets[si][1]:
			var n: Vector3 = ((tr[1] as Vector3) - tr[0]).cross((tr[2] as Vector3) - tr[0])
			if n.length() < 1e-5:
				continue
			n = n.normalized()
			var k := Vector3i(roundi(n.x * 40.0), roundi(n.y * 40.0), roundi(n.z * 40.0))
			if not planes.has(k):
				planes[k] = []
			planes[k].append([si, tr, n, n.dot(tr[0])])
	for k in planes:
		var l: Array = planes[k]
		l.sort_custom(func(p, q): return float(p[3]) < float(q[3]))
		for i in l.size():
			for j in range(i + 1, l.size()):
				if float(l[j][3]) - float(l[i][3]) > 0.01:
					break
				var a: Array = l[i]
				var b: Array = l[j]
				if int(a[0]) != 0 and int(a[0]) == int(b[0]):
					continue   # (one door's own pose with itself: its own mesh - built clean)
				if int(a[0]) != 0 and int(b[0]) != 0:
					continue   # (shut with open: never at once)
				if (a[2] as Vector3).dot(b[2]) < 0.999:
					continue
				if int(a[0]) == 0 and int(b[0]) == 0 and not (_framed(a, frame) or _framed(b, frame)):
					continue   # (the hull's own details on one another: not the hatch's)
				if _overlap2(a[1], b[1], a[2]):
					out.append([sets[a[0]][0], sets[b[0]][0], ((a[1][0] as Vector3) + a[1][1] + a[1][2]) / 3.0, ((b[1][0] as Vector3) + b[1][1] + b[1][2]) / 3.0, a[2]])
	return out


func _framed(e: Array, frame: AABB) -> bool:
	var n: Vector3 = e[2]
	var c: Vector3 = ((e[1][0] as Vector3) + e[1][1] + e[1][2]) / 3.0
	return maxf(absf(n.x), maxf(absf(n.y), absf(n.z))) > 0.9999 and frame.has_point(c)


## Two triangles on (nearly) one plane, normal `n`, overlapping - by more than a hair (each shrunk 3 mm).
func _overlap2(p: Array, q: Array, n: Vector3) -> bool:
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := n.cross(u)
	var P: Array = []
	var Q: Array = []
	for pair: Array in [[p, P], [q, Q]]:
		var c: Vector3 = ((pair[0][0] as Vector3) + pair[0][1] + pair[0][2]) / 3.0
		for x: Vector3 in pair[0]:
			var y := x + (c - x).normalized() * minf(0.003, (c - x).length() * 0.5)
			(pair[1] as Array).append(Vector2(y.dot(u), y.dot(w)))
	for poly: Array in [P, Q]:
		for e in 3:
			var a: Vector2 = poly[e]
			var b: Vector2 = poly[(e + 1) % 3]
			var ax := Vector2(-(b - a).y, (b - a).x)
			if ax.length_squared() < 1e-14:
				continue
			var lo1 := INF
			var hi1 := -INF
			var lo2 := INF
			var hi2 := -INF
			for s: Vector2 in P:
				lo1 = minf(lo1, s.dot(ax))
				hi1 = maxf(hi1, s.dot(ax))
			for s: Vector2 in Q:
				lo2 = minf(lo2, s.dot(ax))
				hi2 = maxf(hi2, s.dot(ax))
			if hi1 <= lo2 or hi2 <= lo1:
				return false
	return true


## Every cargo hatch fitted in, not cut out: where the flank's modules were taken off for it, its surround fills their
## place flush - from outside (a line in at any spot of it meets something within 0.3 m of their old face) and from
## below (a line up meets its underside within 0.3 m) - no hole, no void left round its frame.
func test_cargo_hatches_no_voids() -> void:
	var seen := {}
	var checked := 0
	var filled: Array = []
	var bad: Array = []
	for id in ShipDesigns.ids():
		var h := ShipDesigns.hull_of(id)
		var key := "minoan"
		if not h["minoan"]:
			var big: bool = CosmosHull.DESIGN.get(h["kind"], h["kind"]) in EmpireHulls.BIG_KINDS
			key = "%s|%d|%d|%.1f" % [EmpireHulls._emp(str(h["emp"])), int(big), int(h["variant"]), float(h["reach"])]
		if seen.has(key):
			continue
		seen[key] = id
		var d: Dictionary = MinoanShip.build() if h["minoan"] else EmpireHulls.design(EmpireHulls._emp(str(h["emp"])), CosmosHull.DESIGN.get(h["kind"], h["kind"]) in EmpireHulls.BIG_KINDS, int(h["variant"]), float(h["reach"]))
		var lay: Dictionary = d["lay"]
		if not lay.has("hatch"):
			continue
		checked += 1
		if not lay.has("hatch_fill"):
			continue
		filled.append(id)
		var hc: Dictionary = lay["hatch"]
		var fill: AABB = lay["hatch_fill"]
		var near: Array = []
		var v: PackedVector3Array = (d["core"] as Array)[Mesh.ARRAY_VERTEX]
		var zone := fill.grow(0.5)
		zone.size.x += 2.0
		for t in v.size() / 3:
			if zone.intersects(AABB(v[t * 3], Vector3.ZERO).expand(v[t * 3 + 1]).expand(v[t * 3 + 2])):
				near.append([v[t * 3], v[t * 3 + 1], v[t * 3 + 2]])
		var g := ShipKit.HATCH_FRAME_W + 0.02
		var holes := 0
		var spots := 0
		var y := fill.position.y + 0.1
		while y < fill.end.y - 0.05:
			var z := fill.position.z + 0.1
			while z < fill.end.z - 0.05:
				if not (z > float(hc["z0"]) - g and z < float(hc["z1"]) + g and y > float(hc["y0"]) - g and y < float(hc["y1"]) + g):
					spots += 1
					var hit := _first_hit(near, Vector3(fill.end.x + 1.0, y, z), Vector3.LEFT)
					# (since 2026-12-23 its surround swells out of the skin in a curve, a quarter of its depth at its ends)
					if hit == INF or hit - 1.0 > fill.size.x * 0.75 + 0.05:
						holes += 1
				z += 0.25
			y += 0.25
		var x := fill.position.x + 0.1
		while x < fill.position.x + fill.size.x * 0.25 - 0.05:   # (its foot: where it's solid all along)
			var z := fill.position.z + 0.1
			while z < fill.end.z - 0.05:
				if z > float(hc["z0"]) - g and z < float(hc["z1"]) + g:
					z += 0.25
					continue   # (under the doorway: its sill's - the way in, not a hole)
				spots += 1
				var hit := _first_hit(near, Vector3(x, fill.position.y - 1.0, z), Vector3.UP)
				if hit == INF or hit - 1.0 > 0.3:
					holes += 1
				z += 0.25
			x += 0.25
		if not check(holes == 0, "%s: its hatch's surround filled flush (%d of %d spots open, fill %s)" % [id, holes, spots, fill]):
			bad.append(id)
	print("cargo hatches, voids: %d designs checked, %d filled where modules stood (%s), %d with holes%s" % [checked, filled.size(), ", ".join(filled), bad.size(), (": " + ", ".join(bad)) if not bad.is_empty() else ""])


## How far along `dir` from `from` the first of the triangles `tris` is (INF none).
func _first_hit(tris: Array, from: Vector3, dir: Vector3) -> float:
	var best := INF
	for tr: Array in tris:
		var p = Geometry3D.ray_intersects_triangle(from, dir, tr[0], tr[1], tr[2])
		if p != null:
			best = minf(best, from.distance_to(p))
	return best
