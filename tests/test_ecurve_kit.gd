extends TestCase
## Generators building ECurve solids (ECurveKit): a part's mesh is ECurves' own of its curves; the jump gate is
## a model of them (light as before), an ECurve object in ECurves; your edits to their curves - set in Morpheas, or read from a recipe registered
## as the generator's layer - made on every build, in the game too; in Morpheas the build's solids are live ECurve
## solids, an edit kept through a rebuild.


func teardown() -> void:
	ECurveKit.reload()
	Recipes.use_registry(Recipes.LAYERS_REGISTRY)


## A kit part's mesh is the very mesh ECurves makes of the same curves (so an edit in ECurves rebuilds it the same).
func test_meshes_are_ecurves_own() -> void:
	var CTS: GDScript = load("res://scripts/editor/mesh/curve/ct_solids.gd")
	var prof := ECurveKit.circle("Profile", Vector3(5, 0, 0), 1.0, Vector3.UP, 12)
	var p := ECurveKit.part("Tube", "revolve", [prof], 360.0, {"axis": [Vector3.ZERO, Vector3.FORWARD], "segs": 24})
	var direct: ArrayMesh = CTS.revolve_mesh([prof], TAU, 24, [Vector3.ZERO, Vector3.FORWARD, -1])
	check(p.mesh.get_faces() == direct.get_faces(), "a revolve: ECurves' revolve_mesh, the same triangles")
	var box := ECurveKit.part("Box", "extrude", [ECurveKit.rect("Outline", Vector3.ZERO, 2.0, 3.0)], 4.0, {"both": true})
	check(box.get_aabb().size.is_equal_approx(Vector3(2, 3, 4)), "an extrude both ways: 2 x 3 x 4 (%s)" % str(box.get_aabb().size))
	var rec: Dictionary = box.get_meta(ECurveKit.META)
	check(rec["kind"] == "extrude" and rec["name"] == "Box" and (rec["curves"] as Array).size() == 1, "its recipe on it")
	var again := ECurveKit.part("Box2", "extrude", [ECurveKit.rect("Outline", Vector3.ZERO, 2.0, 3.0)], 4.0, {"both": true})
	check(again.mesh == box.mesh, "the same recipe: the same (shared) mesh")
	for n in [p, box, again]:
		n.free()


## The jump gate: a model (art/models/gate/gate.glb - an ECurve object), loaded and dressed - its ring, band and pods
## closed solids, their recipes in the file; as light as its old shapes.
func test_the_gate_is_an_ecurve_model() -> void:
	check(ResourceLoader.exists(GateLook.MODEL), "the gate's model file")
	var g: Node3D = GateLook.build(1, {"accent": Color.RED})
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	var names := []
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		if str(mi.name) == "Field":
			continue
		names.append(str(mi.name))
		check(MB.problem(mi.mesh, str(mi.name)) == "", "%s: a closed solid" % mi.name)
		var ex: Dictionary = mi.get_meta("extras", {})
		check(ex.get("atrapos_curves") is Dictionary and ex.get("atrapos_ecurve") is Dictionary, "%s: its recipe in the file" % mi.name)
		check(mi.material_override != null, "%s: dressed" % mi.name)
	check(names.has("Ring") and names.has("Band") and names.filter(func(n): return n.begins_with("Pod")).size() == 8, "the ring, the band, eight pods (%s)" % str(names))
	var ring := g.find_child("Ring", true, false) as MeshInstance3D
	check(ring.mesh.get_faces().size() / 3 <= 3072 and ring.get_aabb().size.x > 700.0, "the ring: as light as its old torus (%d triangles), its size (%.0f m)" % [ring.mesh.get_faces().size() / 3, ring.get_aabb().size.x])
	check(g.find_child("Field", true, false) != null, "its field")
	g.free()


## A gate saved in Morpheas is a variant of its model (ModelOverride): the next gate built is that (read as the game
## runs - not imported); forgotten (ModelParts.forget: what a save calls), read again.
func test_the_gate_built_from_its_saved_variant() -> void:
	var MO: GDScript = load("res://scripts/world/models/model_override.gd")
	var was: String = MO.dir
	MO.dir = "user://override_test/"
	ModelParts.forget(GateLook.MODEL)
	var n: int = MO.add(GateLook.MODEL)
	var root := Node3D.new()
	root.name = "Gate"
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var bm := BoxMesh.new()
	bm.size = Vector3(10, 10, 10)
	ring.mesh = bm
	root.add_child(ring)
	ring.owner = root
	var MeshIO: GDScript = load("res://scripts/editor/mesh/mesh_io.gd")
	check(MeshIO.write(root, ProjectSettings.globalize_path(MO.file_of(GateLook.MODEL, n))) == OK, "a variant written")
	root.free()
	ModelParts.forget(GateLook.MODEL)
	var g := GateLook.build(1, {})
	var r := g.find_child("Ring", true, false) as MeshInstance3D
	check(r != null and r.get_aabb().size.x < 20.0, "the next gate built is the variant (its ring %s)" % (str(r.get_aabb().size) if r else "none"))
	check(r != null and r.mesh.has_meta("arrays"), "its parts' data kept for workers")
	g.free()
	MO.erase(GateLook.MODEL, n)
	ModelParts.forget(GateLook.MODEL)
	var g2 := GateLook.build(1, {})
	check((g2.find_child("Ring", true, false) as MeshInstance3D).get_aabb().size.x > 700.0, "the variant gone: the model again")
	g2.free()
	MO.dir = was
	ModelParts.forget()


## Opened in ECurves (Morpheas's modelling), the gate is an ECurve object: its solids made of its own curves, their
## recipes (a revolve's axis, a finish) back on them - an edit to a curve remakes its solid.
func test_the_gate_opens_as_ecurve_solids() -> void:
	var ed: Control = load("res://tests/ecurves_at.gd").open(tree)
	await tree.process_frame
	ed.open_now(GateLook.MODEL)
	for i in 120:
		await tree.process_frame
		if not ed.curve_tools._converting():
			break
	var ct = ed.curve_tools
	var ring: MeshInstance3D = null
	for p in ed.parts():
		if str(p.name) == "Ring":
			ring = p
	check(ring != null and ring.has_meta("curve_solid") and ring.has_meta(ECurveKit.META), "the ring: an ECurve solid, its recipe on it")
	check(ct.curves.size() == 12, "the model's curves: two profiles, their axes, eight outlines (%d)" % ct.curves.size())
	if ring:
		var t := ring.get_aabb().size.z
		var spec: Dictionary = ring.get_meta("curve_solid")
		var ci: int = ct._curve_index(int(spec["ids"][0]))
		var k: PackedVector3Array = ct.curves[ci]["ctrl"]
		ct.curves[ci]["ctrl"] = PackedVector3Array([k[0], k[0] + (k[1] - k[0]) * 2.0])
		ct.refresh_solids()
		check(absf(ring.get_aabb().size.z - t * 2.0) < 1.0, "its profile twice as big: the ring twice as thick (%.1f -> %.1f m)" % [t, ring.get_aabb().size.z])
	ed.get_parent().queue_free()
	await tree.process_frame


## Your edits (by "<part>/<curve>") made on every build of a generator's ECurve solids (set in Morpheas: set_edits).
func test_edits_made_on_every_build() -> void:
	var prof := ECurveKit.circle("Profile", Vector3(10, 0, 0), 2.0, Vector3.UP, 12)
	var opts := {"axis": [Vector3.ZERO, Vector3.FORWARD], "segs": 24}
	var t: float = ECurveKit.part("Ring", "revolve", [prof], 360.0, opts, "test_asset").get_aabb().size.z
	var k: PackedVector3Array = prof["ctrl"]
	var fat := PackedVector3Array([k[0], k[0] + (k[1] - k[0]) * 2.0])
	ECurveKit.set_edits("test_asset", {"Ring/Profile": fat})
	var ring := ECurveKit.part("Ring", "revolve", [prof], 360.0, opts, "test_asset")
	check(absf(ring.get_aabb().size.z - t * 2.0) < 0.2, "an edit set: the ring twice as thick (%.1f -> %.1f m)" % [t, ring.get_aabb().size.z])
	var rec: Dictionary = ring.get_meta(ECurveKit.META)
	check((rec["curves"][0] as Dictionary)["orig"] == k, "the generator's own points kept beside it")
	check(ECurveKit.unlean(ECurveKit.lean(rec))["axis"] == rec["axis"], "its recipe kept in a file as it was")
	ring.free()


## A finishing step reads its mesh's data from the builder (arrays_of - never the renderer: on a worker that would wait
## for a main thread waiting for the worker - a hang); built on a worker while the main thread waits: done, not hung.
func test_finish_on_a_worker_never_hangs() -> void:
	var rec := ECurveKit.recipe("Box", "extrude", [ECurveKit.rect("Outline", Vector3.ZERO, 2.0, 2.0)], 1.0,
		{"finish": ["res://tests/test_ecurve_kit.gd", "_paint", {"c": 0.5}]})
	var out := []
	var id := WorkerThreadPool.add_task(func(): out.append(ECurveKit.mesh_of(rec)), false, "test finish")
	WorkerThreadPool.wait_for_task_completion(id)
	check(out.size() == 1 and out[0] is ArrayMesh, "built on a worker, the main thread waiting: done")
	var a := ECurveKit.arrays_of(out[0])
	check(a.size() == Mesh.ARRAY_MAX and a[Mesh.ARRAY_COLOR] is PackedColorArray and (a[Mesh.ARRAY_COLOR] as PackedColorArray).size() > 0, "its finish ran: coloured, its data kept on it")


static func _paint(m: ArrayMesh, args: Dictionary) -> Array:
	var a := ECurveKit.arrays_of(m).duplicate()
	var cols := PackedColorArray()
	cols.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	cols.fill(Color(float(args["c"]), 0, 0))
	a[Mesh.ARRAY_COLOR] = cols
	return a


## A loft through straight-sided sections (polygons with the same corners): their own corners kept (not resampled to 48
## points - an octagon is eight), its ends capped facing out (a solid: positive volume, every face outward).
func test_loft_of_polygons() -> void:
	var secs := []
	for z in [0.0, 2.0, 4.0]:
		var w: float = 1.0 + float(z) * 0.25
		secs.append(ECurveKit.rect("S%d" % int(z), Vector3(0, 0, z), w, w, Vector3.BACK))
	var p := ECurveKit.part("Box", "loft", secs, 0.0)
	var a := ECurveKit.arrays_of(p.mesh)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var tris := ix.size() / 3
	check(tris <= 24, "four corners a section kept: %d triangles (2 x 4 x 2 sides + 2 x 2 caps = 20)" % tris)
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	check(MB.problem(p.mesh) == "", "closed: %s" % MB.problem(p.mesh))
	var vol := 0.0
	var inward := 0
	var c := Vector3(0, 0, 2)
	for t in range(0, ix.size(), 3):
		var A := v[ix[t]]
		var B := v[ix[t + 1]]
		var C := v[ix[t + 2]]
		vol += A.dot(B.cross(C)) / 6.0
		var fn := (B - A).cross(C - A)
		if fn.dot((A + B + C) / 3.0 - c) > 0.0:   # (Godot's front faces wind clockwise: an outward face's cross points in)
			pass
		else:
			inward += 1
	check(absf(vol) > 1.0, "it holds something (%.2f)" % vol)
	check(inward == 0 or inward == tris, "every face the same way round (%d of %d otherwise)" % [inward, tris])
	p.free()


## A loft through circles with the same points round them (a tapered stem): those points kept, not 48.
func test_loft_of_circles_tapers_cheaply() -> void:
	var secs := []
	for i in 4:
		secs.append(ECurveKit.circle("S%d" % i, Vector3(0, 0, i), 1.0 - i * 0.2, Vector3.BACK, 6))
	var p := ECurveKit.part("Stem", "loft", secs, 0.0)
	var tris: int = (ECurveKit.arrays_of(p.mesh)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	check(tris <= 6 * 3 * 2 + 2 * 6, "six points round kept: %d triangles" % tris)
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	check(MB.problem(p.mesh) == "", "closed: %s" % MB.problem(p.mesh))
	p.free()
