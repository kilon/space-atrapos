extends TestCase
## The ships as ECurve models (art/models/ships/: every empire design the game flies - EmpireHulls - and your
## ship - MinoanShip): each design's file there, read into the hull and its glass (closed solids carrying their
## recipes - "atrapos_curves", "atrapos_ecurve" with its finish - in the file; their faces in the empire's zones,
## in the vertex colour), as light as the old shapes; opened in ECurves (Morpheas's modelling) an ECurve object -
## its solids made of its own curves, an edit to one remaking its solid with its finish.

const EMPIRES := ["athens", "sparta", "minoa", "mycenae", "ionia", "cyclades", "pirates", ""]
## Each design's triangles at most (the hull and its glass): the ships' budget.
const BUDGET := 6000   # (3700 as baked; a design opened in Morpheas has its details made ECurve solids - denser)
const MB_PATH := "res://scripts/editor/mesh/mesh_bool.gd"
const MeshIO := preload("res://scripts/editor/mesh/mesh_io.gd")


func teardown() -> void:
	EmpireHulls.finish()
	EmpireHulls._cache.clear()


func _tris(a: Array) -> int:
	return (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3


## Every design the game flies: its model's file, read into a hull (every vertex its zone) and its canopy's glass,
## within the budget, its nose forward at its nominal size.
func test_every_design_is_a_model() -> void:
	var n_models := 0
	for emp in EMPIRES:
		for big in [false, true]:
			if big and emp == Galaxy.HOME_EMPIRE:
				continue   # (the Minoan traders fly your ship's kind)
			for v in EmpireHulls.VARIANTS:
				var f := EmpireHulls.model_path(emp, big, v)
				var tag := f.get_file()
				check(FileAccess.file_exists(f), "%s: its model" % tag)
				n_models += 1
				var out: Array = EmpireHulls.read(emp, big, v)
				var n := _tris(out[0]) + _tris(out[1])
				check(n > 250 and n <= BUDGET, "%s: %d triangles (budget %d)" % [tag, n, BUDGET])
				check(_tris(out[1]) > 0, "%s: its canopy in the glass" % tag)
				check((out[0][Mesh.ARRAY_COLOR] as PackedColorArray).size() == (out[0][Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "%s: every vertex its zone" % tag)
				var box := AABB((out[0][Mesh.ARRAY_VERTEX] as PackedVector3Array)[0], Vector3.ZERO)
				for p: Vector3 in out[0][Mesh.ARRAY_VERTEX]:
					box = box.expand(p)
				var half := EmpireHulls.BIG if big else EmpireHulls.SMALL
				check(box.position.z < -half * 0.9 and box.end.z > half * 0.9 and box.end.z < half * 1.2, "%s: nose to nozzles its length (%.1f .. %.1f m)" % [tag, box.position.z, box.end.z])
	check(n_models == 30, "thirty designs (%d)" % n_models)


## A model's parts: each solid closed, its recipe in the file (ECurves' spec, the kit's recipe with its finish -
## zoned); its details a plain mesh beside them.
func test_designs_parts_carry_their_recipes() -> void:
	var MB: GDScript = load(MB_PATH)
	for f in [EmpireHulls.model_path("athens", false, 0), EmpireHulls.model_path("cyclades", true, 1), EmpireHulls.model_path("", true, 0), MinoanShip.MODEL]:
		var root: Node3D = MeshIO.read(f)
		check(root != null, "%s read" % f.get_file())
		if root == null:
			continue
		var kinds := {}
		var names := []
		var bad: Array = []
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			names.append(str(mi.name))
			var ex: Dictionary = mi.get_meta("extras", {})
			if not ex.has("atrapos_curves"):
				continue
			var rec: Dictionary = ex.get("atrapos_ecurve", {})
			kinds[str(rec.get("kind", ""))] = true
			check((rec.get("finish", []) as Array).size() == 3 and str(rec["finish"][0]) in [EmpireHulls.SELF, MinoanShip.SELF], "%s %s: its finish kept" % [f.get_file(), mi.name])
			if f != MinoanShip.MODEL or not str(mi.name) in ["Hull"]:   # (your ship's hull is open where its windows and tail door are)
				var p: String = MB.problem(mi.mesh, str(mi.name))
				if p != "":
					bad.append(p)
		check(kinds.has("loft") and kinds.has("revolve") and kinds.has("extrude"), "%s: lofts, revolves, extrusions (%s)" % [f.get_file(), kinds.keys()])
		check(names.has("Hull") and names.has("Glass") and names.has("Details"), "%s: its hull, glass and details (%s)" % [f.get_file(), names])
		check(bad.is_empty(), "%s: every solid closed (%s)" % [f.get_file(), str(bad)])
		root.free()


## The fuselage's faces keep their empire's zones (EmpireKit's paint: the band, the chamfers, the iron belly); an
## engine its gold ring, steel lip and lit throat.
func test_zones_kept() -> void:
	var root: Node3D = MeshIO.read(EmpireHulls.model_path("athens", false, 0))
	var fus := root.find_child("Hull", true, false) as MeshInstance3D
	var a := fus.mesh.surface_get_arrays(0)
	var seen := {}
	var cs: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var top := -1
	var belly := -1
	for i in cs.size():
		var z := roundi(cs[i].r * 16.0)
		seen[z] = true
		if ns[i].y > 0.95 and vs[i].z > 0.0 and vs[i].z < 7.0:
			top = z
		if ns[i].y < -0.95 and vs[i].z > 0.0 and vs[i].z < 7.0:
			belly = z
	check(seen.has(EmpireKit.MAIN) and seen.has(EmpireKit.ACCENT) and seen.has(EmpireKit.GOLD) and seen.has(EmpireKit.IRON), "Athens: marble, navy chamfers, a gold band, iron (%s)" % str(seen.keys()))
	check(top == EmpireKit.MAIN and belly == EmpireKit.IRON, "its top marble, its belly iron (%d, %d)" % [top, belly])
	var ez := {}
	for c in ((root.find_child("Engine1", true, false) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray):
		ez[roundi(c.r * 16.0)] = true
	check(ez.has(EmpireKit.GOLD) and ez.has(EmpireKit.LAMP) and ez.has(EmpireKit.STEEL), "an engine: its gold ring, steel lip, lit throat (%s)" % str(ez.keys()))
	root.free()


## A ship placed in the game: its model's mesh (its levels of detail coming), the glass apart, scaled to the ship.
func test_a_ship_wears_its_model() -> void:
	var root := Node3D.new()
	var noz := EmpireHulls.place(root, "sparta", "fighter", 13.0, 1)
	var body := root.find_child("Body", true, false) as MeshInstance3D
	check(body != null and body.mesh.get_surface_count() == 1 and (body.mesh.get_meta("verts") as PackedVector3Array).size() > 300, "its hull: one mesh, its shape kept for the rooms")
	check(root.get_child(0).get_child_count() == 2, "its glass apart")
	check(noz.size() == EmpireHulls.engines("sparta", false, 1).size(), "its nozzles' places")
	root.free()


## Your ship: its model read into the hull (every zone of its paint) and its windows, as light as before.
func test_your_ship_is_a_model() -> void:
	check(FileAccess.file_exists(MinoanShip.MODEL), "its model")
	var b := MinoanShip.build()
	var total: int = _tris(b["hull"])
	check(total > 2000 and total <= 3708, "the whole hull no heavier than before (%d triangles; was 3708)" % total)
	check(_tris(b["glass"]) == 12, "its windows (%d)" % _tris(b["glass"]))
	var zones := {}
	for c in (b["hull"][Mesh.ARRAY_COLOR] as PackedColorArray):
		zones[roundi(c.r * 16.0)] = true
	for z in [EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.IRON, EmpireKit.STEEL, EmpireKit.LAMP, EmpireKit.ROUNDEL]:
		check(zones.has(z), "its zones: %d" % z)
	var box := AABB((b["hull"][Mesh.ARRAY_VERTEX] as PackedVector3Array)[0], Vector3.ZERO)
	for p: Vector3 in b["hull"][Mesh.ARRAY_VERTEX]:
		box = box.expand(p)
	check(absf(box.position.z + 28.0) < 0.5 and absf(box.end.z - MinoanShip.NOZZLE_Z) < 0.5, "nose to nozzles as designed (%.1f .. %.1f m)" % [box.position.z, box.end.z])


## Opened in ECurves (Morpheas's modelling), a design is an ECurve object: its solids made of its own curves, their
## recipes back on them - an edit to a wing's outline remakes the wing, zoned by its finish.
func test_a_design_opens_as_ecurve_solids() -> void:
	var ed: Control = load("res://tests/ecurves_at.gd").open(tree)
	await tree.process_frame
	ed.open_now(EmpireHulls.model_path("sparta", false, 1))
	for i in 120:
		await tree.process_frame
		if not ed.curve_tools._converting():
			break
	var ct = ed.curve_tools
	var wing: MeshInstance3D = null
	for p in ed.parts():
		if str(p.name) == "Wing":
			wing = p
	check(wing != null and wing.has_meta("curve_solid") and wing.has_meta(ECurveKit.META), "the wing: an ECurve solid, its recipe on it")
	if wing:
		var was := wing.get_aabb().end.x
		var spec: Dictionary = wing.get_meta("curve_solid")
		var ci: int = ct._curve_index(int(spec["ids"][0]))
		var k: PackedVector3Array = ct.curves[ci]["ctrl"]
		var far := 0
		for i in k.size():
			if k[i].x > k[far].x:
				far = i
		k[far] = k[far] + Vector3(4.0, 0, 0)   # (its tip out 4 m)
		ct.curves[ci]["ctrl"] = k
		ct.refresh_solids()
		check(wing.get_aabb().end.x > was + 3.0, "its outline edited: the wing out with it (%.1f -> %.1f m)" % [was, wing.get_aabb().end.x])
		var zs := {}
		for c in (ECurveKit.arrays_of(wing.mesh)[Mesh.ARRAY_COLOR] as PackedColorArray):
			zs[roundi(c.r * 16.0)] = true
		check(zs.has(EmpireKit.ACCENT) and zs.has(EmpireKit.MAIN), "made again with its finish: its faces and rim zoned (%s)" % str(zs.keys()))
	ed.dirty = false
	ed.get_parent().queue_free()
	await tree.process_frame
