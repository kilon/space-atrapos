extends TestCase
## The space stations are ECurve models (StationLook: art/models/stations/ - each empire's station, the independents',
## the landing platforms, the gun): every solid closed, made of the model's own curves (its recipe and finish in the
## file), painted by its zones; their solid parts kept on them; CosmosStation builds each station of them - pads,
## platforms, guns, solid where the parts are; opened in ECurves they're live ECurve solids.

const EMPIRES := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades", "pirates", ""]


static func _zones(m: Mesh) -> Dictionary:
	var out := {}
	var cs: Variant = m.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	if cs == null:
		return out
	for c in cs:
		out[int(round(c.r * 16.0))] = true
	return out


## Every model: there, loads, each solid closed with its recipe in the file and its zones painted; the stations'
## solids carry their parts.
func test_every_station_is_an_ecurve_model() -> void:
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	for id: String in StationLook.MODELS:
		check(ResourceLoader.exists(StationLook.path_of(id)), "%s: its model file" % id)
		var root := (load(StationLook.path_of(id)) as PackedScene).instantiate() as Node3D
		var tris := 0
		var n := 0
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			n += 1
			tris += mi.mesh.get_faces().size() / 3
			check(MB.problem(mi.mesh, str(mi.name)) == "", "%s/%s: a closed solid" % [id, mi.name])
			var ex: Dictionary = mi.get_meta("extras", {})
			check(ex.get("atrapos_curves") is Dictionary and ex.get("atrapos_ecurve") is Dictionary, "%s/%s: its recipe in the file" % [id, mi.name])
			if not str(mi.name).begins_with("Windows"):
				check(not _zones(mi.mesh).is_empty(), "%s/%s: painted by zones" % [id, mi.name])
		root.free()
		var hits := 0
		for s in StationLook.solids(id):
			hits += (s[3] as Array).size()
		print("    %s: %d solids, %d triangles, %d solid parts" % [id, n, tris, hits])
		check(n >= 5, "%s: its solids (%d)" % [id, n])
		if id != "turret":
			check(hits >= (20 if id.begins_with("platform") else 50), "%s: its solid parts (%d)" % [id, hits])


## Each empire's station built of its models: its pads, platforms and guns, solid where its parts are, clear off it.
func test_stations_built_of_models() -> void:
	for emp: String in EMPIRES:
		var label: String = emp if emp != "" else "plain"
		var st := CosmosStation.new()
		st.setup({"id": "ecurve:" + emp, "name": "Test", "empire": emp, "economy": "trade", "health": 100.0})
		tree.root.add_child(st)
		var body := st.get_node_or_null("Body")
		var want: int = StationLook.solids(emp).size() + 2 * StationLook.solids("platform_big").size() + 2 * StationLook.solids("platform_small").size()
		check(body != null and body.get_child_count() == want, "%s: its model's and its platforms' solids in (%d of %d)" % [label, body.get_child_count() if body else 0, want])
		check(body != null and body.get_children().all(func(m): return m is MeshInstance3D and m.mesh != null and m.material_override != null), "%s: each drawn, dressed" % label)
		check(st.pads.size() == 8 and st.turrets.size() == 8, "%s: 8 pads, 8 guns (%d, %d)" % [label, st.pads.size(), st.turrets.size()])
		check(st._solids.size() > 200, "%s: its parts solid (%d)" % [label, st._solids.size()])
		check(st.push_out(st.to_global(Vector3(0, -30, 0)), 5.0) != Vector3.ZERO, "%s: its middle is solid" % label)
		check(st.push_out(st.to_global(Vector3(0, 0, 5000)), 5.0) == Vector3.ZERO, "%s: far off it, clear" % label)
		var pf: Dictionary = st.platforms[0]
		var deck: Vector3 = (pf["centre"] as Vector3) + Basis(Vector3.UP, float(pf["yaw"])) * Vector3(-float(pf["pd"]) * 0.5 + 6.0, 0, 0)
		check(st.push_out(st.to_global(deck), 2.0) != Vector3.ZERO, "%s: a platform's deck is solid" % label)
		check(st.cam_hit(st.to_global(Vector3(0, 3000, 0)), st.global_basis * Vector3.DOWN, 5000.0) < 3000.0, "%s: the camera's line meets it" % label)
		st.free()


## Zones as the boxes had them: Athens' ring its marble, navy roof and gold cornices; the Minoans' red segments; a frieze
## its pattern's UV and repeats.
func test_zones_and_decals() -> void:
	var ring: Array = StationLook.solids("athens").filter(func(s): return s[0] == "Ring")
	check(ring.size() == 1, "Athens' ring")
	if ring.size() == 1:
		var z := _zones(ring[0][1])
		check(z.has(EmpireKit.MAIN) and z.has(EmpireKit.ACCENT) and z.has(EmpireKit.GOLD), "Athens' ring: marble, roof, cornices (%s)" % str(z.keys()))
	ring = StationLook.solids("minoa").filter(func(s): return s[0] == "Ring")
	if ring.size() == 1:
		var a: Array = (ring[0][1] as Mesh).surface_get_arrays(0)
		var red := 0
		var faces := (ring[0][1] as Mesh).get_faces().size() / 3
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
		for t in range(0, idx.size(), 3):
			if int(round(a[Mesh.ARRAY_COLOR][idx[t]].r * 16.0)) == EmpireKit.ACCENT:
				red += 1
		check(red > 32 and red < faces / 2, "the Minoans' ring: some segments red (%d of %d faces)" % [red, faces])
	var fr: Array = StationLook.solids("athens").filter(func(s): return str(s[0]).begins_with("Frieze"))
	check(not fr.is_empty(), "Athens' friezes")
	if not fr.is_empty():
		var a: Array = (fr[0][1] as Mesh).surface_get_arrays(0)
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var spread := Rect2(uv[0], Vector2.ZERO)
		for q in uv:
			spread = spread.expand(q)
		check(spread.position.x > -0.05 and spread.end.x < 1.05 and spread.size.x > 0.9 and spread.size.y > 0.9, "a frieze's UV across it (%s)" % str(spread))
		check(a[Mesh.ARRAY_COLOR][0].g > 0.05, "its repeats in green (%.2f)" % a[Mesh.ARRAY_COLOR][0].g)


## Opened in ECurves (Morpheas's modelling) a station is an ECurve object: its solids made of its own curves, their
## recipes (a revolve's axis, the zones' finish) back on them - an edit to the ring's section remakes the ring, painted.
func test_a_station_opens_as_ecurve_solids() -> void:
	var ed: Control = load("res://tests/ecurves_at.gd").open(tree)
	await tree.process_frame
	ed.open_now(StationLook.path_of("plain"))
	for i in 240:
		await tree.process_frame
		if not ed.curve_tools._converting():
			break
	var ct = ed.curve_tools
	var ring: MeshInstance3D = null
	for p in ed.parts():
		if str(p.name) == "Ring":
			ring = p
	check(ring != null and ring.has_meta("curve_solid") and ring.has_meta(ECurveKit.META), "the ring: an ECurve solid, its recipe on it")
	check(ed.parts().all(func(p): return p.has_meta("curve_solid")), "every solid of it made of curves")
	if ring:
		var h := ring.get_aabb().size.y
		var spec: Dictionary = ring.get_meta("curve_solid")
		var ci: int = ct._curve_index(int(spec["ids"][0]))
		var tall := PackedVector3Array()
		for q: Vector3 in ct.curves[ci]["ctrl"]:
			tall.append(Vector3(q.x, q.y * 2.0, q.z))
		ct.curves[ci]["ctrl"] = tall
		ct.refresh_solids()
		check(absf(ring.get_aabb().size.y - h * 2.0) < 1.0, "its section twice as tall: the ring too (%.0f -> %.0f m)" % [h, ring.get_aabb().size.y])
		check(_zones(ring.mesh).has(EmpireKit.ACCENT), "still painted by its zones (the finish)")
	ed.get_parent().queue_free()
	await tree.process_frame
