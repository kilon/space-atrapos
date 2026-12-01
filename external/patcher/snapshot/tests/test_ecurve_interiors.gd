extends TestCase
## The walk-in interiors are ECurve models (InteriorModels: art/models/interiors/ - each empire's station port under a
## big platform and a small one, your ship's rooms, door and ramp, each trader design's rooms at each size it flies at,
## and the furniture the layouts put about them): every solid closed, made of the model's own curves (its recipe and
## finish in the file), painted by its zones. The game merges a room's model and its furniture into one mesh on a
## worker - the ports, your ship, the traders built of them; opened in ECurves they're live ECurve solids.

const EMPIRES := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades", "pirates", ""]


static func _zones(m: Mesh) -> Dictionary:
	var out := {}
	if m == null or m.get_surface_count() == 0:
		return out
	var cs: Variant = m.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	if cs == null:
		return out
	for c in cs:
		out[int(round(c.r * 16.0))] = true
	return out


## Every model of the family (the traders' as baked: each design at each size there's room in).
static func _models() -> Array:
	var out: Array = []
	for id in InteriorModels.PROPS:
		out.append(InteriorModels.prop_path(id))
	out.append_array(ShipInteriorLook.MODELS)
	for emp in EMPIRES:
		for big in [true, false]:
			out.append(HangarLook.model_path(emp, big))
	for f in DirAccess.get_files_at(InteriorModels.DIR + "traders"):
		if f.ends_with(".glb"):
			out.append(InteriorModels.DIR + "traders/" + f)
	return out


## Every model: there, loads, each solid closed with its recipe in the file and its zones painted.
func test_every_interior_is_an_ecurve_model() -> void:
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	var traders := 0
	for path: String in _models():
		check(ResourceLoader.exists(path), "%s: its model file" % path.get_file())
		if not ResourceLoader.exists(path):
			continue
		traders += 1 if path.contains("/traders/") else 0
		var root := (load(path) as PackedScene).instantiate() as Node3D
		var tris := 0
		var n := 0
		var bad := 0
		var unpainted := 0
		var bare := 0
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			n += 1
			tris += mi.mesh.get_faces().size() / 3
			if MB.problem(mi.mesh, str(mi.name)) != "":
				bad += 1
			var ex: Dictionary = mi.get_meta("extras", {})
			if not (ex.get("atrapos_curves") is Dictionary and ex.get("atrapos_ecurve") is Dictionary):
				bare += 1
			if _zones(mi.mesh).is_empty():
				unpainted += 1
			check(mi.mesh.has_meta("arrays"), "%s/%s: its data kept on its mesh (the importer's)" % [path.get_file(), mi.name])
		root.free()
		print("    %s: %d solids, %d triangles" % [path.trim_prefix(InteriorModels.DIR), n, tris])
		check(n >= 1 and bad == 0 and bare == 0 and unpainted == 0, "%s: %d ECurve solids - %d not closed, %d without their recipe, %d unpainted" % [path.get_file(), n, bad, bare, unpainted])
	check(traders >= 40, "the traders' rooms: every design at every size (%d)" % traders)
	for emp in ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades", ""]:
		for kind in TraderInteriorLook.KINDS:
			var design := "minoan_ship" if emp == Galaxy.HOME_EMPIRE else EmpireHulls.model_path(emp, true, 0).get_file().get_basename()
			check(ResourceLoader.exists(TraderInteriorLook.model_path(design, kind)), "%s as a %s: its rooms' model" % [design, kind])


## Each empire's port, under a big platform and a small one, built of its models: one mesh of the port's model and its
## furniture (a chair where each seat is, a terminal at each terminal), in the empire's inside look; the same port model
## shared by the next.
func test_ports_built_of_models() -> void:
	for emp: String in EMPIRES:
		var st := CosmosStation.new()
		st.setup({"id": "port:" + emp, "name": "Test", "empire": emp, "economy": "trade", "health": 100.0})
		tree.root.add_child(st)
		for i in 2:
			var h := CosmosHangar.new()
			h.setup(st, i)
			st.add_child(h)
			var t0 := Time.get_ticks_msec()
			while not h.built and Time.get_ticks_msec() - t0 < patience(15000):
				await tree.process_frame
			var tag := "%s %s" % [emp if emp != "" else "plain", "big" if st.platforms[i]["big"] else "small"]
			var bay := h.get_node_or_null("Bay") as MeshInstance3D
			check(bay != null and bay.mesh != null and bay.mesh.get_surface_count() == 1, "%s: its port one mesh" % tag)
			if bay == null or bay.mesh.get_surface_count() == 0:
				continue
			var a: Array = bay.mesh.surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var z := _zones(bay.mesh)
			check(z.has(EmpireKit.SCREEN) and z.has(EmpireKit.ROUNDEL) and z.has(EmpireKit.FRIEZE) and z.has(EmpireKit.WOOD) and z.has(EmpireKit.LAMP),
				"%s: its zones - screens, emblems, friezes, wood, lamps (%s)" % [tag, str(z.keys())])
			check((a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() == v.size(), "%s: its decals' UV" % tag)
			var box := bay.mesh.get_aabb()
			check(box.position.x > -h.H - 1.0 and box.end.x < h.xr + 1.0 and absf(box.position.z) < h.W + 1.0 and box.end.y < HangarLook.HALL_H + 1.0,
				"%s: inside its walls (%s)" % [tag, str(box)])
			check(h._look.props.size() > 100, "%s: its furniture (%d pieces)" % [tag, h._look.props.size()])
			var near := func(p: Vector3, r: float) -> bool:
				for q in v.size():
					if v[q].distance_to(p) < r:
						return true
				return false
			var seat: Dictionary = h.seats[0]
			var best := INF
			for q in v:
				best = minf(best, q.distance_to((seat["at"] as Vector3) + Vector3(0, 0.45, 0)))
			check(best < 0.6, "%s: a seat where its first seat is (%s, %s, nearest %.2f m)" % [tag, seat["at"], seat["kind"], best])
			check(near.call((h.terminals[0][4] as Vector3) + Vector3(0, 1.0, 0), 1.0), "%s: a terminal where its first is" % tag)
			print("    %s: %d triangles, %d pieces of furniture" % [tag, (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, h._look.props.size()])
			if i == 0:
				var h2 := CosmosHangar.new()
				h2.setup(st, 2)   # (the other big platform: the same model)
				st.add_child(h2)
				t0 = Time.get_ticks_msec()
				while not h2.built and Time.get_ticks_msec() - t0 < patience(15000):
					await tree.process_frame
				check(h2.get_node_or_null("Bay") != null and (h2.get_node("Bay") as MeshInstance3D).mesh == bay.mesh, "%s: the next port of its kind shares the mesh" % tag)
				h2.free()
			h.free()
		st.free()


## Your ship's insides: its rooms', door's and ramp's models merged once (shared), inside its rooms' walls; the door the
## tail's opening's size, the ramp's part its length.
func test_ship_interior_models() -> void:
	var ms: Array = CosmosShipInterior.dress_meshes()
	check(ms.size() == 3 and ms.all(func(m): return m is ArrayMesh and (m as ArrayMesh).get_surface_count() == 1), "the rooms, the door, the ramp: a mesh each")
	if ms.size() < 3 or not ms.all(func(m): return m is ArrayMesh and (m as ArrayMesh).get_surface_count() == 1):
		return
	check(CosmosShipInterior.dress_meshes()[0] == ms[0], "made once: shared")
	var rooms: AABB = (ms[0] as Mesh).get_aabb()
	check(rooms.position.z > -26.0 and rooms.end.z < 23.0 and absf(rooms.position.x) < 5.8 and rooms.position.y > ShipInteriorLook.FLOOR - 0.5,
		"the rooms inside their walls (%s)" % str(rooms))
	var z := _zones(ms[0])
	check(z.has(EmpireKit.LEATHER) and z.has(EmpireKit.SCREEN) and z.has(EmpireKit.BANNER) and z.has(EmpireKit.ROUNDEL) and z.has(EmpireKit.LEAVES),
		"its zones: seats, screens, banners, the crest, plants (%s)" % str(z.keys()))
	var aft: Array = ShipInteriorLook.ROOMS[ShipInteriorLook.ROOMS.size() - 1]
	var door: AABB = (ms[1] as Mesh).get_aabb()
	check(absf(door.size.x - float(aft[1]) * 2.0) < 0.05 and absf(door.size.z - (float(aft[4]) - ShipInteriorLook.FLOOR)) < 0.05, "the door the tail's opening (%s)" % str(door.size))
	var plank: AABB = (ms[2] as Mesh).get_aabb()
	check(absf(plank.size.z - ShipInteriorLook.ext_len()) < 0.05, "the ramp's second part its length (%.2f)" % plank.size.z)


## The traders' insides: each empire's trader walked into - its rooms fitted to its hull, its look its design's rooms'
## model at its size with its furniture, one mesh; a ship of the same design and size shares it.
func test_trader_interiors_built_of_models() -> void:
	for emp in ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades", ""]:
		var meshes: Array = []
		for k in 2:
			var s := CosmosNpcShip.new()
			tree.root.add_child(s)
			s.setup("trader", null, 3, emp, "trader")
			s._make_gear()
			var inn := s.make_interior()
			var t0 := Time.get_ticks_msec()
			while not inn.built and Time.get_ticks_msec() - t0 < patience(15000):
				await tree.process_frame
			var tag := "%s trader" % (emp if emp != "" else "independent")
			check(inn.ok, "%s: rooms fitted in its hull" % tag)
			var rooms := inn.get_node_or_null("Rooms") as MeshInstance3D
			check(rooms != null and rooms.mesh != null and rooms.mesh.get_surface_count() == 1, "%s: its rooms one mesh" % tag)
			if rooms and rooms.mesh.get_surface_count() == 1:
				meshes.append(rooms.mesh)
				var z := _zones(rooms.mesh)
				check(z.has(EmpireKit.LEATHER) and z.has(EmpireKit.SCREEN), "%s: its seats, its screens (%s)" % [tag, str(z.keys())])
				var box: AABB = rooms.mesh.get_aabb()
				check(box.position.z > inn.z_fore - 0.5 and box.end.z < inn.z_aft + 0.5, "%s: its rooms between its bridge and its door" % tag)
			s.free()
		check(meshes.size() == 2 and meshes[0] == meshes[1], "%s: the next of its design and size shares the mesh" % emp)


## A prop opened in ECurves (Morpheas's modelling): ECurve objects, their solids made of their own curves -
## an edit to a chair's seat outline remakes it, painted.
func test_an_interior_opens_as_ecurve_solids() -> void:
	var ed: Control = load("res://tests/ecurves_at.gd").open(tree)
	await tree.process_frame
	ed.open_now(InteriorModels.prop_path("chair"))
	for i in 240:
		await tree.process_frame
		if not ed.curve_tools._converting():
			break
	check(not ed.parts().is_empty() and ed.parts().all(func(p): return p.has_meta("curve_solid") and p.has_meta(ECurveKit.META)), "the chair: every solid made of curves, its recipe on it")
	var ct = ed.curve_tools
	var seat: MeshInstance3D = null
	for p: MeshInstance3D in ed.parts():
		if (p.get_meta(ECurveKit.META) as Dictionary).get("kind") == "extrude" and seat == null and _zones(p.mesh).has(EmpireKit.ACCENT):
			seat = p
	check(seat != null, "its cushion (an extrude, in the accent)")
	if seat:
		var w := seat.get_aabb().size.x
		var spec: Dictionary = seat.get_meta("curve_solid")
		var ci: int = ct._curve_index(int(spec["ids"][0]))
		var wide := PackedVector3Array()
		for q: Vector3 in ct.curves[ci]["ctrl"]:
			wide.append(Vector3(q.x * 2.0, q.y, q.z))
		ct.curves[ci]["ctrl"] = wide
		ct.refresh_solids()
		check(seat.get_aabb().size.x > w * 1.5, "its outline twice as wide: the cushion too (%.2f -> %.2f m)" % [w, seat.get_aabb().size.x])
		check(_zones(seat.mesh).has(EmpireKit.ACCENT), "still painted by its zones (the finish)")
	ed.get_parent().queue_free()
	await tree.process_frame


## The interiors are models now: no generator entries for them in Morpheas.
func test_no_interior_generators() -> void:
	var ids: Array = MorpheasAdapters.all().map(func(a): return str(a["id"]))
	for id in ["hangar", "ship_interior", "trader_interior"]:
		check(not ids.has(id), "no %s generator" % id)
	check(not ClassDB.class_exists("HangarLook") and not HangarLook.new().has_method("build") and not (HangarLook.Port.new() as Object).has_method("make"), "HangarLook: the layout only")
