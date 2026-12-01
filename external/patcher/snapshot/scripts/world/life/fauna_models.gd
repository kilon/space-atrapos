class_name FaunaModels
extends RefCounted
## The living things' models - ECurve models the game loads (edited in Morpheas's modelling; their solids RingSolid's):
## each planet animal species its own (art/models/fauna/<species>.glb: the kit's species, the fox, the mushroom mammoth,
## the dragonfly, the aeromanta) and the sea's (art/models/sea/<thing>.glb). Each read as a glTF file on a worker (its
## own data: no renderer asked - "Keep file" imports, as the ships'), the active variant if Morpheas saved one
## (ModelOverride), its parts merged into the meshes the game draws - once a model, shared by all of its kind:
##   how "one"    - one surface (the fox, the aeromanta, the sea's)
##   how "lods"   - one, with its levels of detail (LodKit.lods - the mammoth's)
##   how "wings"  - two: the body, the parts named "Wing..." (the dragonfly's two shaders)
##   how "groups" - a surface a group, by each part's name up to "_" (the kit's species: Body, Head, Leg1, Tail...)
## start() at the title or when first wanted; is_ready() (main thread: polls); arrays() waits. forget() after a save
## in Morpheas (me_files._forget_game): the next made is the edited one.

const FAUNA := "res://art/models/fauna/%s.glb"
const SEA := "res://art/models/sea/%s.glb"
const ModelOverride := preload("res://scripts/world/models/model_override.gd")

static var _lock := Mutex.new()
static var _made := {}    # "path|how" -> its merged arrays (one: [arrays]; wings: [body, wings]; groups: {group: arrays})
static var _tasks := {}   # "path|how" -> Jobs id


static func fauna(id: String) -> String:
	return FAUNA % id


static func sea(id: String) -> String:
	return SEA % id


## Its meshes made on a worker now (nothing if made or under way).
static func start(path: String, how := "one") -> void:
	var key := path + "|" + how
	_lock.lock()
	var go := not _made.has(key) and not _tasks.has(key)
	if go:
		_tasks[key] = -2   # (asked: the job's id next)
	_lock.unlock()
	if not go:
		return
	var id := Jobs.add(func(): _make(path, how), false, "model " + path.get_file())
	_lock.lock()
	if _tasks.get(key, -1) == -2:
		_tasks[key] = id
	_lock.unlock()


## (Main thread) Made? (Its job collected if it's done.)
static func is_ready(path: String, how := "one") -> bool:
	var key := path + "|" + how
	_lock.lock()
	var made := _made.has(key)
	var id := int(_tasks.get(key, -1))
	_lock.unlock()
	if made:
		return true
	if id < 0:
		if id == -1:
			start(path, how)
		return false
	if not Jobs.done(id):
		return false
	Jobs.wait(id)
	_lock.lock()
	_tasks.erase(key)
	made = _made.has(key)
	_lock.unlock()
	return made


## Its arrays now (waits for its job, or makes them here).
static func arrays(path: String, how := "one") -> Variant:
	var key := path + "|" + how
	_lock.lock()
	var got: Variant = _made.get(key)
	var id := int(_tasks.get(key, -1))
	_lock.unlock()
	if got != null:
		return got
	if id >= 0:
		Jobs.wait(id)
		_lock.lock()
		_tasks.erase(key)
		got = _made.get(key)
		_lock.unlock()
		if got != null:
			return got
	_make(path, how)
	_lock.lock()
	got = _made.get(key)
	_lock.unlock()
	return got


## Every job waited for (at exit: a task never waited for aborts the quit).
static func wait_all() -> void:
	_lock.lock()
	var ids := _tasks.values()
	_tasks.clear()
	_lock.unlock()
	for id in ids:
		if int(id) >= 0:
			Jobs.wait(int(id))


## (A save in Morpheas: me_files._forget_game) Model `path` read again for the next one made ("" - all of them).
static func forget(path := "") -> void:
	_lock.lock()
	for k in _made.keys():
		if path == "" or str(k).begins_with(path + "|"):
			_made.erase(k)
	_lock.unlock()


static func _make(path: String, how: String) -> void:
	var parts := read(path)
	var out: Variant
	match how:
		"wings":
			out = [merge(parts.filter(func(p): return not str(p[0]).begins_with("Wing"))), merge(parts.filter(func(p): return str(p[0]).begins_with("Wing")))]
		"groups":
			var by := {}
			for p: Array in parts:
				var g := str(p[0]).get_slice("_", 0)
				if not by.has(g):
					by[g] = []
				(by[g] as Array).append(p)
			var d := {}
			for g in by:
				d[g] = merge(by[g])
			out = d
		"lods":
			var arr := merge(parts)
			out = [arr, LodKit.lods(arr, fmt(arr))]   # (its levels of detail made here too: on the worker)
		_:
			out = [merge(parts)]
	_lock.lock()
	_made[path + "|" + how] = out
	_lock.unlock()


## (Any thread) Model `path`'s parts: [[name, where (in the model), its surface's arrays]...] - its glTF parsed (the
## active variant's - ModelOverride - a mod's over the game's).
static func read(path: String) -> Array:
	var out := []
	var file: String = ModelOverride.read(path)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if not FileAccess.file_exists(file) or doc.append_from_file(file, st) != OK:
		push_error("FaunaModels: no model at " + file)
		return out
	var nodes := st.get_nodes()
	var meshes := st.get_meshes()
	for i in nodes.size():
		var n: GLTFNode = nodes[i]
		if n.mesh < 0 or n.mesh >= meshes.size():
			continue
		var xf := Transform3D.IDENTITY
		var k := i
		while k >= 0:
			xf = (nodes[k] as GLTFNode).xform * xf
			k = (nodes[k] as GLTFNode).parent
		var im: ImporterMesh = (meshes[n.mesh] as GLTFMesh).mesh
		for s in im.get_surface_count():
			if im.get_surface_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES:
				out.append([str(n.original_name if n.original_name != "" else n.resource_name), xf, im.get_surface_arrays(s)])
	return out


## Parts' surfaces (read()'s) as one, each where it is: positions, normals, colours (white where a part has none), UV,
## UV2, CUSTOM0 (its rest place, RGBA float: moved with the part), bones and weights - each kept where any part has it.
static func merge(parts: Array) -> Array:
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var X := PackedFloat32Array()
	var B := PackedInt32Array()
	var W := PackedFloat32Array()
	var I := PackedInt32Array()
	var has := {}
	for p: Array in parts:
		var a: Array = p[2]
		for k in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_BONES]:
			if a[k] != null and a[k].size() > 0:
				has[k] = true
	for p: Array in parts:
		var a: Array = p[2]
		var xf: Transform3D = p[1]
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nv := v.size()
		var base := V.size()
		V.append_array(xf * v)
		var nb := xf.basis.inverse().transposed()
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] is PackedVector3Array else PackedVector3Array()
		for i in nv:
			N.append((nb * n[i]).normalized() if i < n.size() else Vector3.UP)
		var col: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] is PackedColorArray else PackedColorArray()
		if col.size() != nv:
			col.resize(nv)
			col.fill(Color.WHITE)
		C.append_array(col)
		if has.has(Mesh.ARRAY_TEX_UV):
			U.append_array(_sized2(a[Mesh.ARRAY_TEX_UV], nv))
		if has.has(Mesh.ARRAY_TEX_UV2):
			U2.append_array(_sized2(a[Mesh.ARRAY_TEX_UV2], nv))
		if has.has(Mesh.ARRAY_CUSTOM0):
			var cu: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0] if a[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array else PackedFloat32Array()
			for i in nv:
				var q := Vector3(cu[i * 4], cu[i * 4 + 1], cu[i * 4 + 2]) if cu.size() >= nv * 4 else v[i]
				q = xf * q
				X.append_array([q.x, q.y, q.z, cu[i * 4 + 3] if cu.size() >= nv * 4 else 0.0])
		if has.has(Mesh.ARRAY_BONES):
			var bo: PackedInt32Array = a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES] is PackedInt32Array else PackedInt32Array()
			var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS] if a[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array else PackedFloat32Array()
			if bo.size() == nv * 4 and we.size() == nv * 4:
				B.append_array(bo)
				W.append_array(we)
			else:
				for i in nv:
					B.append_array([0, 0, 0, 0])
					W.append_array([1.0, 0.0, 0.0, 0.0])
		var ix: PackedInt32Array = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate() if a[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array(range(nv))
		for j in ix.size():
			ix[j] += base
		I.append_array(ix)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_COLOR] = C
	if has.has(Mesh.ARRAY_TEX_UV):
		arr[Mesh.ARRAY_TEX_UV] = U
	if has.has(Mesh.ARRAY_TEX_UV2):
		arr[Mesh.ARRAY_TEX_UV2] = U2
	if has.has(Mesh.ARRAY_CUSTOM0):
		arr[Mesh.ARRAY_CUSTOM0] = X
	if has.has(Mesh.ARRAY_BONES):
		arr[Mesh.ARRAY_BONES] = B
		arr[Mesh.ARRAY_WEIGHTS] = W
	arr[Mesh.ARRAY_INDEX] = I
	return arr


static func _sized2(src: Variant, n: int) -> PackedVector2Array:
	var p: PackedVector2Array = src if src is PackedVector2Array else PackedVector2Array()
	if p.size() != n:
		p = p.duplicate()
		p.resize(n)
	return p


## The format flags merge()'s arrays need (CUSTOM0 as RGBA floats).
static func fmt(arr: Array) -> int:
	return (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) if arr[Mesh.ARRAY_CUSTOM0] != null else 0


## A mesh of merge()'s arrays (main thread or a worker: the renderer's copy made as it's added).
static func mesh_of(arr: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	if (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return m
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt(arr))
	m.set_meta("arrays", arr)
	return m
