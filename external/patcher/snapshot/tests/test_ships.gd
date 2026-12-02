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
			check(is_equal_approx(inn.floor_y(Vector3(0, 0, inn.z_aft - 0.5)), inn.sill), "%s: its floor at the sill" % kind)
			check(inn.room_at(Vector3(0, inn.sill, inn.z_aft - 1.0)) == "boarding bay", "%s: in at the boarding bay (%s)" % [kind, inn.room_at(Vector3(0, inn.sill, inn.z_aft - 1.0))])
			check(inn.pilot_pos != Vector3.INF and inn.pilot_pos.z < inn.lock_z, "%s: the pilot's seat forward of the bay" % kind)
			check(inn._leaves.size() == 2, "%s: the inner door's two leaves" % kind)
			inn._process(0.5)
			inn._process(0.5)
			check((inn._leaves[0] as Node3D).position.x > 0.5, "%s: the ramp down - the inner door open" % kind)
			check(not s.door_box().has_point(Vector3(0, inn.sill + 1.0, inn.z_aft - 3.0)) and s.door_box().has_point(Vector3(0, inn.sill + 1.0, inn.z_aft + 0.5)), "%s: the hull's solid open at the doorway" % kind)
		s.queue_free()
		await tree.process_frame
	EmpireHulls.finish()
