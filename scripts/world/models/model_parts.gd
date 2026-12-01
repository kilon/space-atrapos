class_name ModelParts
extends RefCounted
## A model the game loads (art/models/...: an ECurve object - its solids edited in Morpheas) read as parts: loaded on
## a worker (request / loaded / now), its parts listed from the scene's data (no nodes made: any thread), their surfaces
## merged into one (the space monsters, the deposits: one draw a model). A part's arrays are read off its mesh where
## the importer kept them (tools/ecurve_import.gd - meta "arrays": any thread); without them only on the main thread.

## A model saved in Morpheas is a variant of it (ModelOverride - res://art/overrides/...): the game reads that file's
## glTF as it runs (it isn't imported) - on a worker (not headless: the dummy renderer's meshes made on a worker race the
## main thread's), its parts' arrays kept on their meshes as the importer's are. forget(path) after a save: read again.

const ModelOverride := preload("res://scripts/world/models/model_override.gd")

static var _asked := {}       # path -> a threaded load asked for
static var _got := {}         # path -> its scene, loaded
static var _reads := {}       # path -> [worker task, [its scene]] - a variant read at run time


## The file the game reads for model `path`: its active variant (saved in Morpheas) - else the model itself.
static func source(path: String) -> String:
	var f := ModelOverride.read(path)
	return f if f != path and FileAccess.file_exists(f) else path


## Its file loaded on a worker now (at the title, or when it's first wanted).
static func request(path: String) -> void:
	if _got.has(path) or _asked.has(path) or _reads.has(path):
		return
	var src := source(path)
	if src != path:
		if DisplayServer.get_name() != "headless":
			var out: Array = []
			_reads[path] = [WorkerThreadPool.add_task(func(): out.append(read_gltf(src)), false, "model variant"), out]
		return
	if not ResourceLoader.exists(path) or DisplayServer.get_name() == "headless":
		return   # (headless: the dummy renderer's meshes made on a worker race the main thread's - now() loads it there)
	_asked[path] = ResourceLoader.load_threaded_request(path) == OK


## (Main thread) Its scene if it's in - null while it loads (never waits).
static func loaded(path: String) -> PackedScene:
	if _got.has(path):
		return _got[path]
	request(path)
	if _reads.has(path):
		return now(path) if WorkerThreadPool.is_task_completed(int(_reads[path][0])) else null
	if source(path) != path or DisplayServer.get_name() == "headless":
		return now(path)   # (headless: read here)
	if not bool(_asked.get(path, false)):
		return null
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return null
	return now(path)


## (Main thread) Its scene now (waits for its load if it's under way; loads it if it wasn't asked for).
static func now(path: String) -> PackedScene:
	if _got.has(path):
		return _got[path]
	var ps: PackedScene = null
	if _reads.has(path):
		var r: Array = _reads[path]
		_reads.erase(path)
		WorkerThreadPool.wait_for_task_completion(int(r[0]))
		ps = (r[1] as Array)[0] if not (r[1] as Array).is_empty() else null
	elif source(path) != path:
		ps = read_gltf(source(path))
	elif bool(_asked.get(path, false)):
		ps = ResourceLoader.load_threaded_get(path) as PackedScene
	if ps == null and ResourceLoader.exists(path):
		ps = load(path) as PackedScene
	_asked.erase(path)
	if ps == null:
		push_error("ModelParts: no model " + path)
		return null
	_got[path] = ps
	return ps


## (Live reload: a model saved again) Read afresh next time.
static func forget(path := "") -> void:
	for p in _reads.keys():
		if path == "" or p == path:
			WorkerThreadPool.wait_for_task_completion(int(_reads[p][0]))
			_reads.erase(p)
	if path == "":
		_got.clear()
	else:
		_got.erase(path)


## (Any thread) A glTF read as the game runs (a variant: not imported) - its parts' arrays kept on their meshes (meta
## "arrays", from the file's data: no renderer asked), its nodes' extras on them. Null: unreadable.
static func read_gltf(file: String) -> PackedScene:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(file, st) != OK:
		return null
	var arrays := {}   # node name -> its mesh's arrays
	var meshes := st.get_meshes()
	for gn: GLTFNode in st.get_nodes():
		if gn.mesh >= 0 and gn.mesh < meshes.size():
			var im: ImporterMesh = (meshes[gn.mesh] as GLTFMesh).mesh
			if im and im.get_surface_count() > 0:
				arrays[str(gn.resource_name)] = im.get_surface_arrays(0)
	var root := doc.generate_scene(st)
	if root == null:
		return null
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and arrays.has(str(mi.name)):
			mi.mesh.set_meta("arrays", arrays[str(mi.name)])
	for n in root.find_children("*", "", true, false):
		n.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps


## Its parts: [[name, where (in the model), mesh, extras (the glTF's: "atrapos_curves", "atrapos_ecurve")]...].
static func parts(ps: PackedScene) -> Array:
	var st := ps.get_state()
	var at := {".": Transform3D()}   # node path -> where it is in the model
	var out := []
	for i in range(1, st.get_node_count()):
		var xf := Transform3D()
		var mesh: Mesh = null
		var ex := {}
		for q in st.get_node_property_count(i):
			match str(st.get_node_property_name(i, q)):
				"transform": xf = st.get_node_property_value(i, q)
				"mesh": mesh = st.get_node_property_value(i, q)
				"metadata/extras": ex = st.get_node_property_value(i, q)
		xf = (at.get(str(st.get_node_path(i, true)), Transform3D()) as Transform3D) * xf
		at[str(st.get_node_path(i))] = xf
		if mesh:
			out.append([str(st.get_node_name(i)), xf, mesh, ex])
	return out


## Its parts' data kept on their meshes (the importer's): read on any thread.
static func kept(parts_: Array) -> bool:
	return parts_.all(func(p): return (p[2] as Mesh).has_meta("arrays"))


## A part's finish's arguments (its extras' "atrapos_ecurve" - ECurveKit.lean): {} for none.
static func finish_args(ex: Dictionary) -> Dictionary:
	var e = ex.get("atrapos_ecurve")
	if e is Dictionary and (e as Dictionary).get("finish") is Array and (e["finish"] as Array).size() > 2:
		var d = str_to_var(str(e["finish"][2]))
		if d is Dictionary:
			return d
	return {}


## The parts' surfaces as one, each where it is: vertex, normal, colour (white where a part has none), index - and
## CUSTOM0 (RGBA float; zero where a part has none) if `custom`. No UVs.
static func merged(parts_: Array, custom := false) -> Array:
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var X := PackedFloat32Array()
	var I := PackedInt32Array()
	for p: Array in parts_:
		var a := ECurveKit.arrays_of(p[2])
		if a.is_empty():
			continue
		var xf: Transform3D = p[1]
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nv := v.size()
		var base := V.size()
		V.append_array(xf * v)
		N.append_array(Transform3D(xf.basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		var col: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] is PackedColorArray else PackedColorArray()
		if col.size() != nv:
			col.resize(nv)
			col.fill(Color.WHITE)
		C.append_array(col)
		if custom:
			var cu: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0] if a[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array else PackedFloat32Array()
			if cu.size() != nv * 4:
				cu.resize(nv * 4)
				cu.fill(0.0)
			X.append_array(cu)
		var ix: PackedInt32Array = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate() if a[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array(range(nv))
		for j in ix.size():
			ix[j] += base
		I.append_array(ix)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_COLOR] = C
	if custom:
		arr[Mesh.ARRAY_CUSTOM0] = X
	arr[Mesh.ARRAY_INDEX] = I
	return arr
