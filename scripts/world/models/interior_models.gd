class_name InteriorModels
extends RefCounted
## The walk-in interiors' models (ECurve objects, edited in Morpheas; baked once from the old build code -
## on 2026-12-01): art/models/interiors/ -
##   ports/<empire>_<big|small>.glb  - a station's port (HangarLook: its layout)
##   ship.glb, ship_door.glb, ship_ramp.glb - your ship's rooms, its tail's door, the ramp's second part (ShipInteriorLook)
##   traders/<design>_<kind>.glb     - a trader's rooms, fitted to its design's hull at its size (TraderInteriorLook)
##   props/<id>.glb                  - the furniture the layouts put about them (crates, plants, chairs, terminals...)
## A room's model and its props merged into one mesh (one draw, the empire's "inside" material) on a worker:
## loaded on workers first (ModelParts - a model's variant saved in Morpheas if there is one), their parts' arrays
## read off their meshes (the importer keeps them: tools/ecurve_import.gd) - no renderer asked. Each merged mesh
## made once a run and shared (forget: a model saved in Morpheas - made again for the next one).

const DIR := "res://art/models/interiors/"
## Every prop (props/<id>.glb).
const PROPS := ["crate", "crate_red", "plant", "chair", "armchair", "stool", "table", "low_table", "terminal", "bar", "desk", "rack",
	"seat", "seat_crest", "console", "bunk"]

static var _made := {}      # key -> ArrayMesh (a room's merged mesh: shared)


static func prop_path(id: String) -> String:
	return DIR + "props/" + id + ".glb"


## The props' paths for a list of [prop id, where] (each once).
static func prop_paths(props: Array) -> Array:
	var out: Array = []
	for p in props:
		var f := prop_path(str(p[0]))
		if not out.has(f):
			out.append(f)
	return out


static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Models `paths` asked for on workers (headless: loaded when they're wanted - the dummy renderer's meshes made on
## a worker race the main thread's).
static func request(paths: Array) -> void:
	if _headless():
		return
	for p in paths:
		ModelParts.request(str(p))


## (Main thread) Every one of `paths` loaded: path -> its parts (ModelParts.parts) - or {} while one still loads
## (`wait`: waits for them).
static func parts_of(paths: Array, wait := false) -> Dictionary:
	var out := {}
	for p in paths:
		var ps: PackedScene = ModelParts.now(p) if wait or _headless() else ModelParts.loaded(p)
		if ps == null:
			if not wait and not _headless():
				return {}
			continue
		out[p] = ModelParts.parts(ps)
	return out


## A room's merged mesh made before (key: its model's path and what made its props' places), or null.
static func made(key: String) -> ArrayMesh:
	return _made.get(key)


static func keep(key: String, m: ArrayMesh) -> void:
	_made[key] = m


## (Live reload: model `path` saved in Morpheas) The interiors made of it made again next time.
static func forget(path: String) -> void:
	if path == "" or path.begins_with(DIR):
		_made.clear()
		EmpireKit._crate_meshes.clear()


## (Any thread) One mesh of a room's model's parts (`shell` - ModelParts.parts) and its props' (`props`: [[prop id,
## where]...], `kit`: prop path -> its parts): position, normal, UV, colour (the zones) - as the parts carry them.
static func merge(shell: Array, props: Array, kit: Dictionary) -> ArrayMesh:
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var U := PackedVector2Array()
	var C := PackedColorArray()
	var I := PackedInt32Array()
	var add := func(parts: Array, at: Transform3D) -> void:
		for p: Array in parts:
			var a := ECurveKit.arrays_of(p[2])
			if a.is_empty():
				continue
			var xf: Transform3D = at * (p[1] as Transform3D)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var nv := v.size()
			var base := V.size()
			V.append_array(xf * v)
			var nb := xf.basis.inverse().transposed()
			var nn: PackedVector3Array = Transform3D(nb, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			if not xf.basis.is_conformal():   # (stretched - a crate, a rack: its normals made unit again)
				for k in nn.size():
					nn[k] = nn[k].normalized()
			elif not is_equal_approx(nb.x.length(), 1.0):
				nn = Transform3D(Basis.from_scale(Vector3.ONE / nb.x.length()), Vector3.ZERO) * nn
			N.append_array(nn)
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] is PackedVector2Array else PackedVector2Array()
			if uv.size() != nv:
				uv.resize(nv)
			U.append_array(uv)
			var col: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] is PackedColorArray else PackedColorArray()
			if col.size() != nv:
				col.resize(nv)
				col.fill(Color.WHITE)
			C.append_array(col)
			if a[Mesh.ARRAY_INDEX] is PackedInt32Array and not (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
				var ix: PackedInt32Array = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
				for j in ix.size():
					ix[j] += base
				I.append_array(ix)
			else:
				var from := I.size()
				I.resize(from + nv)
				for j in nv:
					I[from + j] = base + j
	add.call(shell, Transform3D())
	for pr in props:
		var parts: Array = kit.get(prop_path(str(pr[0])), [])
		add.call(parts, pr[1])
	var m := ArrayMesh.new()
	if V.is_empty():
		return m
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_INDEX] = I
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
