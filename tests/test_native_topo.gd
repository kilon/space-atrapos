extends TestCase
## Who's next to whom, in C++ (native/src/topo.cpp) as the scripts have it: an ECurve cage's adjacency and check, a mesh
## object's triangles, edges and faces in Edit mode - the same lists in the same order.

const NATIVE := preload("res://scripts/core/native.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const EM := preload("res://scripts/editor/mesh/edit_mesh.gd")
const SHAPE := preload("res://tests/test_native_shape.gd")
const KEPT := ["tris", "tri_surf", "tri_at", "tri_face", "pv_start", "pv", "edges", "edge_of", "edge_tris", "edge_tn", "edge_more",
	"tri_edges", "adj_start", "adj", "edge_inner", "face_n", "face_live"]


func test_a_cage() -> void:
	if not NATIVE.up() or not ClassDB.class_exists(&"AtrTopo"):
		check(not OS.has_feature("linux"), "the library loads")
		return
	var o: Dictionary = SHAPE._bent()
	var nat: RefCounted = NATIVE.make(&"AtrTopo")
	var ask := func(c: Dictionary) -> Array:
		return [c["f"], (c["p"] as PackedVector3Array).size(), c.get("ng", PackedInt32Array()), c.get("ngc", PackedInt32Array())]
	var got: Array = nat.adj(ask.call(o))
	var made: Dictionary = ECO._adj_made(o, (o["p"] as PackedVector3Array).size())
	check(var_to_bytes(got) == var_to_bytes([made["edge_faces"], made["point_faces"], made["point_edges"]]), "the same adjacency")
	check(ECO.validate(o) == "", "right: %s" % ECO.validate(o))
	# What's wrong is still said (the script's words): a flipped face, a point that isn't there, a corner twice, no length.
	for bad in ["wound", "point", "same", "zero"]:
		var c := o.duplicate(true)
		var f: PackedInt32Array = c["f"]
		match bad:
			"wound":
				var x := f[1]
				f[1] = f[3]
				f[3] = x
			"point": f[2] = 5000
			"same": f[1] = f[0]
			"zero":
				var p: PackedVector3Array = c["p"]
				p[f[0]] = p[f[1]]
				c["p"] = p
		c["f"] = f
		check(ECO.validate(c) != "", "%s: found" % bad)


func test_subdivide_keeps_its_lists() -> void:
	var SUB: GDScript = load("res://scripts/editor/ecurve/ops/subdivide.gd")
	var P: GDScript = load("res://scripts/editor/ecurve/ops/primitive.gd")
	for kind in ["torus", "sphere", "plane", "box"]:
		var o: Dictionary = P.make(kind, {})
		var nf := ECO.face_count(o)
		for some: Array in [range(nf), range(nf / 3, nf / 2 + 1), [0]]:
			for cuts in [1, 3]:
				var got := []
				for anew in [false, true]:
					var args := {"cuts": cuts}
					if anew:
						args["anew"] = true
					var r: Dictionary = SUB.run(o.duplicate(true), {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array(some)}, args)
					got.append(var_to_bytes(r))
				check(got[0] == got[1], "%s, %d faces, %d cuts: the same as with every list made anew" % [kind, some.size(), cuts])


func _derived(em: Object, label: String) -> void:
	var faces: Array = em.surfs.map(func(s): return s.face.duplicate())
	var got := [[], []]
	for q in 2:
		for i in faces.size():
			em.surfs[i].face = faces[i].duplicate()
		if q == 0:
			em.derive()
		else:
			em._derive_made()
		for k: String in KEPT:
			got[q].append(var_to_bytes(em.get(k)))
		got[q].append(var_to_bytes(em.surfs.map(func(s): return s.face)))
	for i in got[0].size():
		check(got[0][i] == got[1][i], "%s: %s the same" % [label, KEPT[i] if i < KEPT.size() else "the surfaces' faces"])


func test_a_mesh() -> void:
	if not NATIVE.up() or not ClassDB.class_exists(&"AtrTopo"):
		return
	var ms := {"box": BoxMesh.new(), "sphere": SphereMesh.new(), "torus": TorusMesh.new(), "prism": PrismMesh.new(), "tube": CylinderMesh.new()}
	(ms["box"] as BoxMesh).subdivide_width = 3
	for k: String in ms:
		var am := ArrayMesh.new()
		for i in (ms[k] as Mesh).get_surface_count():
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (ms[k] as Mesh).surface_get_arrays(i))
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())   # (two surfaces)
		var em: Object = EM.new()
		em.build(am)
		_derived(em, k)
		em.derive()
		var some := PackedByteArray()
		some.resize(em.tri_count())
		for i in range(0, some.size(), 5):
			some[i] = 1
		em.subdivide(some)
		_derived(em, k + ", subdivided")
		some.resize(em.tri_count())
		em.extrude(some)
		_derived(em, k + ", extruded")
	# Three triangles on one edge.
	var fan := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.UP, Vector3.RIGHT, Vector3.ZERO, Vector3.UP, Vector3.BACK, Vector3.ZERO, Vector3.UP, Vector3.LEFT])
	fan.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var em3: Object = EM.new()
	em3.build(fan)
	_derived(em3, "three on an edge")
