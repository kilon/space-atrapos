extends TestCase
## Mesh objects (morpheas_mesh_obj.gd - the user, 2026-12-17: "convert a procedural object to a mesh object, or an eCurve
## object to a mesh object", edited with the mesh tools, a subdivision level, smooth shading, mirror): a drawn mesh made
## one exactly (its polygons, its hard edges), edited as a plain mesh and written back, meshed flat or smooth, subdivided.

const MO := preload("res://scripts/editor/morpheas/morpheas_mesh_obj.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const MESHER := preload("res://scripts/world/ecurve/ec_mesher.gd")
const EM := preload("res://scripts/editor/mesh/edit_mesh.gd")


func _box_mesh() -> ArrayMesh:
	var b := BoxMesh.new()   # (a plain mesh: 6 faces, hard edges - what a look draws)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b.get_mesh_arrays())
	return m


func _faces(o: Dictionary) -> int:
	return (o["f"] as PackedInt32Array).size() / 4 + (o.get("ngc", PackedInt32Array()) as PackedInt32Array).size()


func test_a_mesh_made_a_mesh_object_exactly() -> void:
	var o := MO.from_mesh(_box_mesh(), {"id": "box", "name": "Box"})
	check(MO.is_mesh(o), "tagged a mesh object")
	check_eq(_faces(o), 6, "a box: 6 faces")
	check_eq((o["f"] as PackedInt32Array).size() / 4, 6, "all quads")
	check_eq((o["p"] as PackedVector3Array).size(), 8, "8 corners (welded)")
	check_eq((o["e"] as Dictionary).size(), 12, "its 12 hard edges sharp")
	check_eq(int(o["level"]), 0, "level 0: the mesh is the cage")
	var r: Dictionary = MESHER.mesh_object(o, {"lods": false})
	check_eq(str(r["error"]), "", "meshed")
	var tris := 0
	for sf: Dictionary in r["surfaces"]:
		tris += ((sf["arrays"] as Array)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	check_eq(tris, 12, "drawn as 12 triangles")


func test_edit_round_trip_keeps_the_polygons() -> void:
	var o := MO.from_mesh(_box_mesh(), {"id": "box", "name": "Box"})
	var m := MO.edit_mesh_of(o)
	var em = EM.from_mesh(m)
	check_eq(int(em.poly_count()), 6, "the mesh editor sees its 6 faces")
	check_eq((em.points as PackedVector3Array).size(), 8, "and its 8 points")
	var back := MO.from_edit(em, o)
	check_eq(_faces(back), 6, "written back: 6 faces")
	check_eq((back["f"] as PackedInt32Array).size() / 4, 6, "quads still")
	check_eq((back["e"] as Dictionary).size(), 12, "its sharp edges kept")
	# an edit: a face extruded - more faces written back
	var tsel := PackedByteArray()
	tsel.resize(em.tri_count())
	for t in em.poly_tris(0):
		tsel[t] = 1
	em.extrude(tsel)
	em.derive()
	var ext := MO.from_edit(em, o)
	check_eq(_faces(ext), 10, "a face extruded: 4 sides more")


func test_smooth_level_and_flat_shading() -> void:
	var o := MO.from_mesh(_box_mesh(), {"id": "box", "name": "Box"})
	o["e"] = {}   # (no hard edges)
	o["smooth"] = false
	var flat: Dictionary = MESHER.mesh_object(o, {"lods": false})
	var n0: PackedVector3Array = (flat["surfaces"][0]["arrays"] as Array)[Mesh.ARRAY_NORMAL]
	var axis := 0
	for nv in n0:
		if absf(absf(nv.x) - 1.0) < 1e-3 or absf(absf(nv.y) - 1.0) < 1e-3 or absf(absf(nv.z) - 1.0) < 1e-3:
			axis += 1
	check_eq(axis, n0.size(), "Smooth off: every normal its face's (flat)")
	o["smooth"] = true
	o["level"] = 2
	var sm: Dictionary = MESHER.mesh_object(o, {"lods": false})
	var tris := 0
	for sf: Dictionary in sm["surfaces"]:
		tris += ((sf["arrays"] as Array)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	check_eq(tris, 6 * 16 * 2, "level 2: each face a 4 x 4 grid")
	var V: PackedVector3Array = (sm["surfaces"][0]["arrays"] as Array)[Mesh.ARRAY_VERTEX]
	var far := 0.0
	for v in V:
		far = maxf(far, v.length())
	check(far < Vector3(0.5, 0.5, 0.5).length() - 0.01, "smooth and subdivided: the corners rounded in (%.3f)" % far)


## Export selected / Import meshes (ct_ops.gd export_parts / import_mesh_file): a glb written from a drawn part and read
## back is the same mesh object - 6 quads, 8 corners, where it was.
func test_glb_out_and_back_in() -> void:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Crate"
	mi.mesh = _box_mesh()
	mi.position = Vector3(2, 0, 0)
	root.add_child(mi)
	mi.owner = root
	var f := "user://test_mesh_obj.glb"
	var MIO: GDScript = load("res://scripts/editor/mesh/mesh_io.gd")
	check_eq(MIO.write(root, ProjectSettings.globalize_path(f)), OK, "written")
	root.free()
	var back: Node3D = MIO.read(ProjectSettings.globalize_path(f))
	check(back != null, "read back")
	var found: Array = back.find_children("*", "MeshInstance3D", true, false)
	check_eq(found.size(), 1, "one mesh in it")
	var m: MeshInstance3D = found[0]
	var o := MO.from_mesh(m.mesh, {"id": "crate", "name": "crate", "xf": m.transform})
	check_eq(_faces(o), 6, "6 faces")
	check_eq((o["p"] as PackedVector3Array).size(), 8, "8 corners")
	check((o["xf"] as Transform3D).origin.is_equal_approx(Vector3(2, 0, 0)), "where it was")
	back.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
