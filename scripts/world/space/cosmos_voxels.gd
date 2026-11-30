class_name CosmosVoxels
extends Node3D
## A planet's ground where it's been carved (digging, its caves), as voxels: the ground
## is solid below the heightfield except inside the carves (PlanetShape.
## density), sampled every VOXEL m in CHUNK m cubes on a grid fixed to the
## planet, and meshed by surface nets (a vertex in each voxel the surface
## crosses, at the mean of its crossings; a quad across each crossed edge) -
## pits, trenches, tunnels, overhangs. Only round the carves: a chunk's quads
## away from every carve are left out (the heightfield draws the ground there,
## and isn't drawn inside the carves - the terrain shader's `cuts`), so the two
## meet at the carves' rims. Drawn with the planet's own terrain material.
## Chunks built on workers (a few at once), again when a carve touches them;
## kept within KEEP of you (CosmosPlanet.update_lod: update), made for the
## carves within NEAR.

const CHUNK := VoxelsLook.CHUNK   # (VoxelsLook's: the mesher - edited in Morpheas)
const VOXEL := VoxelsLook.VOXEL
const N := VoxelsLook.N          # voxels a chunk side
const NEAR := 220.0             # m: the carves round you whose chunks are made
const KEEP := 320.0
const AT_ONCE := 3              # chunks building at once
const DEEP_SEEN := 60.0        # m: a chunk deep under the ground (a cave's) drawn within this
const RIM := VoxelsLook.RIM

var planet: CosmosPlanet
var chunks := {}                # Vector3i -> {mi, task, out, dirty}
var _queue: Array = []          # chunks to build (nearest first)
var _busy := 0
var _at := Vector3(INF, INF, INF)


func _ready() -> void:
	name = "Voxels"


func _exit_tree() -> void:
	for k in chunks:
		if int(chunks[k]["task"]) != -1:
			WorkerThreadPool.wait_for_task_completion(chunks[k]["task"])
			chunks[k]["task"] = -1


## A carve at `local`, `r` wide: every chunk it touches meshed again.
func carve(local: Vector3, r: float) -> void:
	var lo := ((local - Vector3.ONE * (r + 1.0)) / CHUNK).floor()
	var hi := ((local + Vector3.ONE * (r + 1.0)) / CHUNK).floor()
	for x in range(int(lo.x), int(hi.x) + 1):
		for y in range(int(lo.y), int(hi.y) + 1):
			for z in range(int(lo.z), int(hi.z) + 1):
				_want(Vector3i(x, y, z), true)


func _want(key: Vector3i, again: bool) -> void:
	if not chunks.has(key):
		chunks[key] = {"mi": null, "task": -1, "dirty": true}
		_queue.append(key)
	elif again:
		if not chunks[key]["dirty"]:
			chunks[key]["dirty"] = true
			_queue.append(key)


## A few times a second (the planet's LOD visit): the chunks round you - made
## for the carves near, dropped far off.
func update(cam_local: Vector3) -> void:
	if cam_local.distance_to(_at) < 25.0:
		return
	_at = cam_local
	for c in planet.shape.cuts_near(cam_local, NEAR, 100000):
		carve_chunks(c[1], float(c[2]))
	for k in chunks.keys():
		var ch: Dictionary = chunks[k]
		if ((Vector3(k) + Vector3(0.5, 0.5, 0.5)) * CHUNK).distance_to(cam_local) > KEEP and int(ch["task"]) == -1:
			if ch["mi"]:
				(ch["mi"] as Node).queue_free()
			chunks.erase(k)
			_queue.erase(k)


## The chunks round a carve at `local`, `r` wide, all built (none waiting, none
## being made) - its dug ground drawn.
func ready_at(local: Vector3, r: float) -> bool:
	var lo := ((local - Vector3.ONE * (r + 1.0)) / CHUNK).floor()
	var hi := ((local + Vector3.ONE * (r + 1.0)) / CHUNK).floor()
	for x in range(int(lo.x), int(hi.x) + 1):
		for y in range(int(lo.y), int(hi.y) + 1):
			for z in range(int(lo.z), int(hi.z) + 1):
				var ch = chunks.get(Vector3i(x, y, z))
				if ch != null and (int(ch["task"]) != -1 or bool(ch["dirty"])):
					return false
	return true


func carve_chunks(local: Vector3, r: float) -> void:
	var lo := ((local - Vector3.ONE * (r + 1.0)) / CHUNK).floor()
	var hi := ((local + Vector3.ONE * (r + 1.0)) / CHUNK).floor()
	for x in range(int(lo.x), int(hi.x) + 1):
		for y in range(int(lo.y), int(hi.y) + 1):
			for z in range(int(lo.z), int(hi.z) + 1):
				_want(Vector3i(x, y, z), false)


func _process(_delta: float) -> void:
	# Done ones in; new ones started (the nearest the camera first).
	for k in chunks.keys():
		var ch: Dictionary = chunks[k]
		if int(ch["task"]) == -1 or not WorkerThreadPool.is_task_completed(ch["task"]):
			continue
		WorkerThreadPool.wait_for_task_completion(ch["task"])
		ch["task"] = -1
		_busy -= 1
		var arr: Array = ch["out"][0] if not (ch["out"] as Array).is_empty() else []
		ch.erase("out")
		if ch["mi"]:
			(ch["mi"] as Node).queue_free()
			ch["mi"] = null
		if not arr.is_empty():
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.material_override = planet.material
			mi.position = Vector3(k) * CHUNK
			var mid := mi.position + Vector3.ONE * CHUNK * 0.5
			if planet.radius + planet.shape.height(mid.normalized()) - mid.length() > CHUNK * 1.5:
				mi.visibility_range_end = DEEP_SEEN   # (all of it under the ground - a cave's: drawn only from near)
			add_child(mi)
			if not CosmosPlanet.COMPAT:
				mi.set_instance_shader_parameter("patch_info", Vector4(mi.position.x, mi.position.y, mi.position.z, 0.0))   # (its centre; the dug ground says so in its UVs)
			ch["mi"] = mi
		if ch["dirty"]:
			_queue.append(k)
	planet.cuts_settle()
	if _queue.is_empty() or _busy >= AT_ONCE:
		return
	var cam := get_viewport().get_camera_3d()
	var here: Vector3 = planet.to_local(cam.global_position) if cam else _at
	_queue.sort_custom(func(a, b): return (Vector3(a) * CHUNK).distance_squared_to(here) < (Vector3(b) * CHUNK).distance_squared_to(here))
	while not _queue.is_empty() and _busy < AT_ONCE:
		var k: Vector3i = _queue.pop_front()
		if not chunks.has(k):
			continue
		var ch: Dictionary = chunks[k]
		if int(ch["task"]) != -1:
			continue   # (still building: it goes again when done - dirty)
		ch["dirty"] = false
		var o := Vector3(k) * CHUNK
		var pk := planet.shape.digs_near(o + Vector3.ONE * CHUNK * 0.5, CHUNK + 1.0)
		if pk.is_empty():
			if ch["mi"]:
				(ch["mi"] as Node).queue_free()
			chunks.erase(k)
			continue
		var out := []
		ch["out"] = out
		var shape := planet.shape
		ch["task"] = WorkerThreadPool.add_task(func(): out.append(mesh_chunk(shape, o, pk)), true, "voxel chunk")
		_busy += 1


## Chunks being made (tests: wait for them).
func building() -> bool:
	return _busy > 0 or not _queue.is_empty()


## (Worker) A chunk's mesh arrays (VoxelsLook's), [] if nothing of it's drawn.
static func mesh_chunk(shape: PlanetShape, o: Vector3, pk: PackedFloat64Array) -> Array:
	return VoxelsLook.mesh_chunk(shape, o, pk)
