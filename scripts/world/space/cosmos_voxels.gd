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
## The caves (PlanetShape.cav - PlanetCaves): their walls in cells of their own (CELL m - PlanetCaves.CELL), only
## those their walls cross: a passage's at 0.5 m voxels, a great cavern's alone at 1 m (its walls far apart: coarse
## enough, a fraction of the cost - meshed a voxel past where it meets a fine one, no gap between their steps);
## the cave's rock material (CaveLook, by its kind); their dripstone grown on the same worker from the cell's mesh
## (CaveLook.place: MultiMeshes of a few shared meshes - the big ones' solids to PlanetCaves.drips: they stop you,
## your bolts, the camera); each system's lakes, skylight and glow (`_props`) while you're near it.

const CHUNK := VoxelsLook.CHUNK   # (VoxelsLook's: the mesher - edited in Morpheas)
const VOXEL := VoxelsLook.VOXEL
const N := VoxelsLook.N          # voxels a chunk side
const NEAR := 220.0             # m: the carves round you whose chunks are made
const KEEP := 320.0
const AT_ONCE := 3              # chunks building at once
const DEEP_SEEN := 60.0        # m: a chunk deep under the ground (a cave's) drawn within this
const RIM := VoxelsLook.RIM

const CELL := PlanetCaves.CELL   # m: the caves' cells
const CAVE_NEAR := 60.0          # m: a passage's cells made within this of you (round their middles)
const CAVE_NEAR_BIG := 140.0     # m: a great cavern's
const CAVE_KEEP := 200.0
const CAVE_AT_ONCE := 3
const CAVE_SEEN := 90.0          # m: a passage's cell drawn within this
const CAVE_SEEN_BIG := 190.0
const CAVE_ROUGH_NEAR := 60.0     # m: a great cavern's (a "far" system's) cells further than this meshed at 2 m voxels
const DRIP_SEEN := 55.0          # m: its dripstone (the crystals further: they glow)
const PROPS_NEAR := 80.0         # m past a system's bounds: its lakes, skylight, glow there

var planet: CosmosPlanet
var chunks := {}                # Vector3i -> {mi, task, out, dirty}
var _queue: Array = []          # chunks to build (nearest first)
var _busy := 0
var _at := Vector3(INF, INF, INF)
var cells := {}                 # Vector3i (CELL) -> {nodes, task, out, dirty, how, si}: the caves'
var _cq: Array = []
var _cbusy := 0
var _how := {}                  # Vector3i -> [how, system] (every cell the caves' walls cross - PlanetCaves.cells_of)
var _mats := {}                 # kind -> [rock, dripstone, crystal]
var _props := {}                # system -> Node3D (its lakes, skylight, glow)
var _sun_t := 0.0


func _ready() -> void:
	name = "Voxels"
	RenderingServer.frame_pre_draw.connect(_pre_draw)


var _stop := [false]             # (the cave cells' workers: set as it goes)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_pre_draw):
		RenderingServer.frame_pre_draw.disconnect(_pre_draw)
	for k in chunks:
		if int(chunks[k]["task"]) != -1:
			WorkerThreadPool.wait_for_task_completion(chunks[k]["task"])
			chunks[k]["task"] = -1
	_stop[0] = true   # (the cave cells not started: nothing; those under way let go - Jobs collects them, no frame waits)
	for k in cells:
		if int(cells[k]["task"]) != -1:
			Jobs.adopt(int(cells[k]["task"]))
			cells[k]["task"] = -1
	for si in _props:   # (the glow-worms' placing, if under way)
		if (_props[si] as Node).has_meta("worms"):
			Jobs.adopt(int((_props[si] as Node).get_meta("worms")[0]))


## (Just before a frame's drawn) The caves' materials told where the world is (their noise is the rock's own, planet-local).
func _pre_draw() -> void:
	if _mats.is_empty() or not is_inside_tree():
		return
	var inv := Projection(planet.global_transform.affine_inverse())
	for k in _mats:
		for m: ShaderMaterial in _mats[k]:
			m.set_shader_parameter("planet_inv", inv)


## A carve at `local`, `r` wide: every chunk it touches meshed again (a cave's cells too).
func carve(local: Vector3, r: float) -> void:
	var lo := ((local - Vector3.ONE * (r + 1.0)) / CHUNK).floor()
	var hi := ((local + Vector3.ONE * (r + 1.0)) / CHUNK).floor()
	for x in range(int(lo.x), int(hi.x) + 1):
		for y in range(int(lo.y), int(hi.y) + 1):
			for z in range(int(lo.z), int(hi.z) + 1):
				_want(Vector3i(x, y, z), true)
	lo = ((local - Vector3.ONE * (r + 1.0)) / CELL).floor()
	hi = ((local + Vector3.ONE * (r + 1.0)) / CELL).floor()
	for x in range(int(lo.x), int(hi.x) + 1):
		for y in range(int(lo.y), int(hi.y) + 1):
			for z in range(int(lo.z), int(hi.z) + 1):
				var k := Vector3i(x, y, z)
				if cells.has(k) and not cells[k]["dirty"]:
					cells[k]["dirty"] = true
					_cq.append(k)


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
			_free_chunk(ch)
			chunks.erase(k)
			_queue.erase(k)
	_caves_update(cam_local)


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
		var got: Array = ch["out"][0] if not (ch["out"] as Array).is_empty() else [[], [], false]
		var arr: Array = got[0]
		ch.erase("out")
		_free_chunk(ch)
		if not (got[1] as Array).is_empty():   # (a cave's mouth's rock: the caves' material, beside the dug ground)
			ch["mi2"] = _mesh_node(got[1], _mats_of(_kind_at(Vector3(k) * CHUNK))[0], Vector3(k) * CHUNK, DEEP_SEEN * 2.0)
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
	_caves_process(_delta)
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
			_free_chunk(ch)
			chunks.erase(k)
			continue
		var out := []
		ch["out"] = out
		var shape := planet.shape
		ch["task"] = WorkerThreadPool.add_task(func(): out.append(VoxelsLook.mesh_all(shape, o, pk, VOXEL, 0.0, CHUNK, null, 0, 1)), true, "voxel chunk")
		_busy += 1


## Chunks being made (tests: wait for them) - the caves' cells too.
func building() -> bool:
	return _busy > 0 or not _queue.is_empty() or _cbusy > 0 or not _cq.is_empty()


## (Worker) A chunk's mesh arrays (VoxelsLook's), [] if nothing of it's drawn.
static func mesh_chunk(shape: PlanetShape, o: Vector3, pk: PackedFloat64Array) -> Array:
	return VoxelsLook.mesh_chunk(shape, o, pk)


func _free_chunk(ch: Dictionary) -> void:
	for n in ["mi", "mi2"]:
		if ch.get(n) != null and is_instance_valid(ch[n]):
			(ch[n] as Node).queue_free()
		ch[n] = null


## A mesh's node (arrays `arr`, material `mat`) at `at`, drawn within `seen` m.
func _mesh_node(arr: Array, mat: Material, at: Vector3, seen: float) -> MeshInstance3D:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	mi.visibility_range_end = seen
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (in the dark: the lamp casts none)
	add_child(mi)
	return mi


# --- The caves ---------------------------------------------------------------------------------

## The materials of a cave of `kind` (made once a world): [its rock, its dripstone, its crystals].
func _mats_of(kind: String) -> Array:
	if not _mats.has(kind):
		var noise := Cosmos.noise_ready()
		var R := planet.radius
		_mats[kind] = [CaveLook.rock_material(kind, R, noise), CaveLook.drip_material(kind, R, noise), CaveLook.gem_material(R, noise)]
	return _mats[kind]


## The kind of cave round planet-local `p` (its cell's system's; the nearest mouth's past them).
func _kind_at(p: Vector3) -> String:
	var cv := planet.shape.cav
	if cv == null or cv.systems.is_empty():
		return "dry"
	_how_made()
	var e = _how.get(Vector3i((p / CELL).floor()))
	if e != null:
		return str(cv.systems[e[1]]["kind"])
	var best := 0
	for i in cv.systems.size():
		if (cv.systems[i]["mouth"] as Vector3).distance_to(p) < (cv.systems[best]["mouth"] as Vector3).distance_to(p):
			best = i
	return str(cv.systems[best]["kind"])


func _how_made() -> void:
	var cv := planet.shape.cav
	if not _how.is_empty() or cv == null:
		return
	for si in cv.systems.size():
		var l := cv.cells_of(si)
		for i in range(0, l.size(), 4):
			var k := Vector3i(l[i], l[i + 1], l[i + 2])
			if not _how.has(k):
				_how[k] = [l[i + 3], si]


## (The LOD visit) The caves' cells round you wanted - a passage's nearer, a great cavern's further; far ones
## dropped; each system's lakes and lights while you're near it.
func _caves_update(cam: Vector3) -> void:
	var cv := planet.shape.cav
	if cv == null:
		return
	if planet.has_meta("lab_regrow"):
		return   # (its Labyrinth growing again: its caves' cells made again once it's in)
	_how_made()
	for si in cv.systems.size():
		var b: Array = cv.systems[si]["bound"]
		var gap := cam.distance_to(b[0]) - float(b[1])
		var near_big := maxf(CAVE_NEAR_BIG, float(cv.systems[si].get("far", 0.0)))   # (the Labyrinth's cavern: seen from across its valley)
		if gap < near_big:
			var l := cv.cells_of(si)
			for i in range(0, l.size(), 4):
				var k := Vector3i(l[i], l[i + 1], l[i + 2])
				var d := ((Vector3(k) + Vector3.ONE * 0.5) * CELL).distance_to(cam)
				var fine: bool = l[i + 3] == 1 and d < CAVE_NEAR   # (a passage's far off: coarse too, till you come near - no hole in a great cavern's far wall)
				if cells.has(k):
					var c: Dictionary = cells[k]
					var sharpen: bool = c.get("rough", false) and d < CAVE_ROUGH_NEAR   # (a great cavern's far cell, come near: its 1 m voxels now)
					if (fine and not c["fine"]) or sharpen:
						c["fine"] = c["fine"] or fine
						if not c["dirty"]:
							c["dirty"] = true
							_cq.append(k)
					continue
				if d < near_big:
					cells[k] = {"nodes": [], "task": -1, "dirty": true, "how": l[i + 3], "si": si, "fine": fine}
					_cq.append(k)
		if gap < PROPS_NEAR and not _props.has(si):
			_props[si] = _make_props(si)
		if _props.has(si) and cv.systems[si].get("labyrinth", false):
			_glow_worms(_props[si] as Node3D, si)
		elif gap > PROPS_NEAR * 1.5 and _props.has(si):
			if (_props[si] as Node).has_meta("worms"):
				Jobs.adopt(int((_props[si] as Node).get_meta("worms")[0]))
			(_props[si] as Node).queue_free()
			_props.erase(si)
	for k in cells.keys():
		var c: Dictionary = cells[k]
		var keep := maxf(CAVE_KEEP, float(cv.systems[int(c["si"])].get("far", 0.0)) + 60.0)
		if ((Vector3(k) + Vector3.ONE * 0.5) * CELL).distance_to(cam) > keep and int(c["task"]) == -1:
			for n in c["nodes"]:
				if is_instance_valid(n):
					(n as Node).queue_free()
			cv.set_drips(k, PackedFloat32Array())
			cells.erase(k)
			_cq.erase(k)


## Each frame: the caves' cells done put in (their rock, their dripstone, its solids), new ones started (the
## nearest first); the skylights' light with the day.
func _caves_process(delta: float) -> void:
	if planet.shape.labyrinth_here:   # (its Labyrinth made the old way: grown again - live code)
		load("res://scripts/world/space/labyrinth_regrow.gd").poll(planet)
		if planet.has_meta("lab_regrow"):
			return
	var cv := planet.shape.cav
	if cv == null:
		return
	if int(get_meta("cave_gen", 0)) != VoxelsLook.CAVE_GEN:   # (the meshing's changed - live: every cell made again)
		set_meta("cave_gen", VoxelsLook.CAVE_GEN)
		for k in cells:
			if not cells[k]["dirty"]:
				cells[k]["dirty"] = true
				_cq.append(k)
	var vcam := get_viewport().get_camera_3d()
	var near_cam: Vector3 = planet.to_local(vcam.global_position) if vcam else _at
	for k in cells.keys():
		var c: Dictionary = cells[k]
		if int(c["task"]) == -1 or not WorkerThreadPool.is_task_completed(c["task"]):
			continue
		WorkerThreadPool.wait_for_task_completion(c["task"])
		c["task"] = -1
		_cbusy -= 1
		var got: Dictionary = c["out"][0] if not (c["out"] as Array).is_empty() else {}
		c.erase("out")
		for n in c["nodes"]:
			if is_instance_valid(n):
				(n as Node).queue_free()
		c["nodes"] = []
		cv.set_drips(k, PackedFloat32Array())
		if got.is_empty():
			continue
		var mats := _mats_of(str(cv.systems[int(c["si"])]["kind"]))
		var o := Vector3(k) * CELL
		var big: bool = not c["fine"]
		if not (got["rock"] as Array).is_empty():
			var far := float(cv.systems[int(c["si"])].get("far", 0.0))
			(c["nodes"] as Array).append(_mesh_node(got["rock"], mats[0], o, maxf(CAVE_SEEN_BIG, far + 50.0) if big else CAVE_SEEN))
		var ms := CaveLook.meshes()
		for name in ["cone", "column", "curtain", "gem"]:
			var buf: PackedFloat32Array = got["drips"][name]
			if buf.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = ms[name]
			mm.instance_count = buf.size() / 12
			mm.buffer = buf
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = mats[2] if name == "gem" else mats[1]
			mmi.position = o
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = DRIP_SEEN * (2.0 if name == "gem" or big else 1.0)
			add_child(mmi)
			(c["nodes"] as Array).append(mmi)
		var sol: PackedFloat32Array = got["drips"]["solids"]
		cv.set_drips(k, sol)
		if not c["dirty"] and c.get("rough", false) and ((Vector3(k) + Vector3.ONE * 0.5) * CELL).distance_to(near_cam) < CAVE_ROUGH_NEAR:
			c["dirty"] = true   # (its first build rough, but you're near it already - arrived there, not walked in: sharpened now,
								# not only once you've moved 25 m - _caves_update)
		if c["dirty"]:
			_cq.append(k)
	_sun_t -= delta
	if _sun_t <= 0.0:
		_sun_t = 0.5
		_props_light()
	var at_once := CAVE_AT_ONCE * (3 if _cq.size() > 60 else 1)   # (a great cavern's hundreds of cells: more at once - the workers' to share)
	if _cq.is_empty() or _cbusy >= at_once:
		return
	var cam := get_viewport().get_camera_3d()
	var here: Vector3 = planet.to_local(cam.global_position) if cam else _at
	var first := func(k: Vector3i) -> float:   # (nearest first - a great cavern's cells still unbuilt before those sharpened)
		var c = cells.get(k)
		return (Vector3(k) * CELL).distance_squared_to(here) + (1.0e7 if c != null and c.get("rough", false) else 0.0)
	_cq.sort_custom(func(a, b): return first.call(a) < first.call(b))
	while not _cq.is_empty() and _cbusy < at_once:
		var k: Vector3i = _cq.pop_front()
		if not cells.has(k):
			continue
		var c: Dictionary = cells[k]
		if int(c["task"]) != -1:
			continue
		c["dirty"] = false
		var o := Vector3(k) * CELL
		var how := 1 if c["fine"] else 2
		# (a great cavern's cell far off - the Labyrinth's dome: 2 m voxels, eight times quicker - the whole of it up soon,
		# not a patch at a time; sharpened to 1 m once you come near - _caves_update)
		var rough: bool = how == 2 and float(cv.systems[int(c["si"])].get("far", 0.0)) > 0.0 and (not c.has("rough") or o.distance_to(here) > CAVE_ROUGH_NEAR + CELL)   # (its first build always rough: the whole dome up first)
		c["rough"] = rough
		if rough:
			how = 3
		var ext := 0
		if how >= 2:   # (its sides where a fine cell's next to it: meshed a voxel past - the two overlap)
			var sides := [Vector3i(-1, 0, 0), Vector3i(1, 0, 0), Vector3i(0, -1, 0), Vector3i(0, 1, 0), Vector3i(0, 0, -1), Vector3i(0, 0, 1)]
			for b in 6:
				var e = _how.get(k + sides[b])
				var nc = cells.get(k + sides[b])
				if e != null and int(e[0]) == 1 and (nc == null or nc["fine"]):
					ext |= 1 << b
		if how == 3:
			ext = 63   # (a rough cell: meshed a voxel past every side - no crack where it meets a sharp one)
		var shape := planet.shape
		var kind := str(cv.systems[int(c["si"])]["kind"])
		var pk := shape.digs_near(o + Vector3.ONE * CELL * 0.5, CELL * 0.87 + 1.0)
		var out := []
		c["out"] = out
		var stop := _stop
		c["task"] = WorkerThreadPool.add_task(func():
			if not stop[0]:   # (let go: one not started yet does nothing)
				out.append(cell_mesh(shape, o, pk, how, ext, kind)), false, "cave cell")
		_cbusy += 1


## (Worker) A cave's cell at corner `o`: {rock: its walls' arrays (VoxelsLook.mesh_all - the caves' own, 0.5 m voxels or
## 1 m - `how` 2 - or 2 m - `how` 3, a great cavern's far off - meshed past the sides of `ext`), drips: its dripstone (CaveLook.place)}.
static func cell_mesh(shape: PlanetShape, o: Vector3, pk: PackedFloat64Array, how: int, ext: int, kind: String) -> Dictionary:
	var vox := 2.0 if how == 3 else (1.0 if how == 2 else VOXEL)
	var cand := shape.cav.shapes_in(o, CELL)
	var got: Array = VoxelsLook.mesh_all(shape, o, pk, vox, 0.0, CELL, cand, ext if how >= 2 else 0, 2)
	var rock: Array = got[1]
	var drips := {"cone": PackedFloat32Array(), "column": PackedFloat32Array(), "curtain": PackedFloat32Array(), "gem": PackedFloat32Array(), "solids": PackedFloat32Array()}
	if not rock.is_empty():
		drips = CaveLook.place(shape.cav, o, vox, rock[Mesh.ARRAY_VERTEX], rock[Mesh.ARRAY_NORMAL], kind)
	return {"rock": rock, "drips": drips}


## A system's lakes (their water, lava or ice), its skylight (the beam, the daylight at its foot, plants under it) and
## the faint light of its glow-worms or crystals - planet-local, under this node.
func _make_props(si: int) -> Node3D:
	var cv := planet.shape.cav
	var sys: Dictionary = cv.systems[si]
	var kind := str(sys["kind"])
	var n := Node3D.new()
	n.name = "CaveProps%d" % si
	add_child(n)
	var noise := Cosmos.noise_ready()
	for lk: Dictionary in sys.get("lakes", []):
		var m := CaveLook.water_material(str(lk["kind"]))
		m.set_shader_parameter("noise_tex", noise)
		var mi := MeshInstance3D.new()
		mi.mesh = CaveLook.lake_mesh(float(lk["r"]))
		mi.material_override = m
		var up: Vector3 = lk["up"]
		var c: Vector3 = cv.unwarped(lk["c"])
		c = c.normalized() * (lk["c"] as Vector3).length()
		mi.transform = Transform3D(_frame(up), c)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = CAVE_SEEN_BIG
		n.add_child(mi)
		if str(lk["kind"]) == "lava":   # (its glow on the roof over it)
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.42, 0.12)
			l.light_energy = 2.2
			l.omni_range = float(lk["r"]) * 2.5 + 8.0
			l.shadow_enabled = false
			l.position = c + up * 2.0
			n.add_child(l)
	for sk: Dictionary in sys.get("skylights", []):
		var top: Vector3 = sk["top"]
		var up := top.normalized()
		var foot: Vector3 = cv.unwarped(sk["foot"])
		var len := (top.length() - foot.length()) + 2.0
		var m := CaveLook.shaft_material()
		m.set_shader_parameter("noise_tex", noise)
		var beam := MeshInstance3D.new()
		beam.name = "Shaft"
		beam.mesh = CaveLook.shaft_mesh(float(sk["r"]) * 0.85, len)
		beam.material_override = m
		beam.transform = Transform3D(_frame(up), foot.normalized() * top.length())
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(beam)
		var sun := SpotLight3D.new()   # (the daylight down the shaft, on the floor under it)
		sun.name = "Daylight"
		sun.light_color = Color(1.0, 0.95, 0.85)
		sun.spot_range = len + 6.0
		sun.spot_angle = clampf(rad_to_deg(atan(float(sk["r"]) * 2.2 / len)), 8.0, 40.0)
		sun.spot_attenuation = 0.6
		sun.shadow_enabled = false
		sun.transform = Transform3D(Basis.looking_at(-up, _side(up)), foot.normalized() * (top.length() - 1.0))
		n.add_child(sun)
		var fill := OmniLight3D.new()   # (and what it throws round the cavern off the floor)
		fill.name = "Bounce"
		fill.light_color = Color(0.85, 0.82, 0.74)
		fill.omni_range = 26.0
		fill.omni_attenuation = 1.6
		fill.shadow_enabled = false
		fill.position = foot + up * 2.5
		n.add_child(fill)
		_plants(n, foot, up, int(sys["seed"]))
	for rm: Dictionary in sys.get("rooms", []):   # (the glow-worms', the crystals' faint light: the great caverns')
		if rm["cls"] != "great" or not (kind == "karst" or kind == "crystal" or kind == "ice"):
			continue
		var l := OmniLight3D.new()
		l.light_color = Color(0.3, 0.75, 1.0) if kind != "crystal" else CaveLook.CRYSTAL_COL
		l.light_energy = 0.35 if kind == "karst" else 0.5
		l.omni_range = float(rm["rh"]) * 1.2
		l.omni_attenuation = 0.8
		l.shadow_enabled = false
		l.position = cv.unwarped(rm["c"]) + (rm["up"] as Vector3) * float(rm["rv"]) * 0.9
		n.add_child(l)
	return n


## The Labyrinth's great cavern's glow-worms (GlowwormLook): placed on a worker, put in when that's done - made if
## missing (live code: a cavern made before them gets them too).
func _glow_worms(props: Node3D, si: int) -> void:
	if props.has_node("GlowWorms"):
		return
	var job: Variant = props.get_meta("worms") if props.has_meta("worms") else null   # (get_meta's null default still complains)
	var look: GDScript = load("res://scripts/world/looks/glowworm_look.gd")
	if job == null:
		var cv := planet.shape.cav
		var H: Dictionary = cv.systems[si]["hall"]
		var R := planet.radius
		var sd := int(cv.systems[si]["seed"])
		var out := []
		props.set_meta("worms", [WorkerThreadPool.add_task(func(): out.append(look.plan(cv, H, R, sd)), false, "glow-worms"), out])
		return
	if not WorkerThreadPool.is_task_completed(job[0]):
		return
	WorkerThreadPool.wait_for_task_completion(job[0])
	props.remove_meta("worms")
	if not (job[1] as Array).is_empty():
		props.add_child(look.build((job[1] as Array)[0]))


## Ferns and moss under a skylight (the daylight's): small plants in a ring round its rock fall.
func _plants(n: Node3D, foot: Vector3, up: Vector3, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 77
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = CaveLook.meshes()["curtain"]
	var xs: Array = []
	var t1 := _side(up)
	for k in 40:
		var d := t1.rotated(up, rng.randf() * TAU) * rng.randf_range(1.5, 9.0)
		var p := foot + d
		var fl := planet.shape.floor_below(p + up * 3.0)
		var at := p.normalized() * (planet.radius + fl)
		var s := rng.randf_range(0.25, 0.7)
		var b := Basis(up, rng.randf() * TAU) * _frame(up)
		b = Basis(b.x * s, b.z * s * 0.9 + up * s * 0.2, -b.y * s * 0.7)
		if b.determinant() < 0.0:
			b.x = -b.x
		xs.append(Transform3D(b, at - foot))
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.22, 0.42, 0.16)
	m.roughness = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.position = foot
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mmi)


## The skylights' light with the day: the sun over their world's face there, or not.
func _props_light() -> void:
	if _props.is_empty():
		return
	var sun := planet.sun_local
	for si in _props:
		for ch in (_props[si] as Node).get_children():
			if ch.name == "Shaft" or ch.name == "Daylight" or ch.name == "Bounce":
				var up := (ch as Node3D).position.normalized()
				var k := clampf(up.dot(sun) * 3.0 + 0.1, 0.0, 1.0)
				if ch is MeshInstance3D:
					((ch as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("strength", k)
				elif ch.name == "Daylight":
					(ch as Light3D).light_energy = 6.0 * k
				else:
					(ch as Light3D).light_energy = 0.9 * k
				(ch as Node3D).visible = k > 0.01


## A basis whose y is `up`.
static func _frame(up: Vector3) -> Basis:
	var x := _side(up)
	return Basis(x, up, x.cross(up))


static func _side(up: Vector3) -> Vector3:
	return up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
