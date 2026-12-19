class_name CosmosRingFields
extends Node3D
## The ringed gas giants' rings full of ice asteroids, round you (Cosmos makes one; a child of its world, by the name
## "RingFields"). Each ring is cut into sectors (RingIceLook.cells_near) and the ones within NEAR of you are made -
## each a CosmosRocks field (RingIceLook.build on a worker, its MultiMesh buffers in; the node put in a frame later) -
## and let go past FAR. They're Cosmos.fields like any other: the ship bumps into them (cw_frame - only near one:
## its "reach"), the mining beam cuts them (CosmosMining) and what's mined stays mined (the save, by each sector's
## key: system, giant, band, cell). They stand still round their giant (each frame where the giant is now): its
## turn doesn't carry them - the ring is the same all round.

const MMC := preload("res://scripts/world/models/mm_compat.gd")   # (MultiMeshes with custom data in the web's renderer: white colours too)
const TICK := 0.5               # s: who's near looked at again this often
const NEAR := 3200.0            # m: a sector this near you (its middle) is made
const FAR := 4800.0             # m: ... further than this, let go (not the one you're mining)

var cosmos: Node
var sectors := {}               # key -> CosmosRocks
var _pending := {}              # key -> {task, out, planet, c}
var _t := 0.0

static var _meshes: Array = []  # RingIceLook.meshes(): shared by every ring
static var _mesh_task := -1
static var _mesh_out: Array = []
static var _mats: Array = []    # [ice, odd] (RingIceLook.material)


func _ready() -> void:
	name = "RingFields"


func _exit_tree() -> void:
	# (let go, not waited for - each writes only into the array it captured)
	for k in _pending:
		Jobs.adopt(int(_pending[k]["task"]))
	_pending.clear()
	if _mesh_task != -1:
		Jobs.adopt(_mesh_task)
		_mesh_task = -1
		_mesh_out = []   # (a fresh one: the task let go may still fill the old)


func _process(delta: float) -> void:
	if cosmos == null or not is_instance_valid(cosmos):
		return
	_place()
	_collect()
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK
	_look()


## The ring's own frame of giant `pl`: its equator's plane (y = 0), as its rings are drawn (CosmosPlanet._add_rings).
static func ring_frame(pl: CosmosPlanet) -> Basis:
	var par := pl.get_parent_node_3d()
	return (par.global_basis if par else Basis.IDENTITY) * pl.tilt_basis


## Giant `pl`'s ring: [inner, outer] (m), or [] (no rings).
static func ring_of(pl: CosmosPlanet) -> Array:
	if pl.shape == null or pl.shape.kind != "gas":
		return []
	var L: Dictionary = pl.shape.look
	if float(L.get("rings", 0.0)) <= 0.0:
		return []
	return [float(L.get("ring_inner", 1.4)) * pl.radius, float(L.get("ring_outer", 2.2)) * pl.radius, float(L.get("rings", 1.0))]


func _place() -> void:
	for k in sectors.keys():
		var s: CosmosRocks = sectors[k]
		var at: Array = s.get_meta("at")
		var pl: CosmosPlanet = at[0] if is_instance_valid(at[0]) else null
		if pl == null:
			_drop(k)
			continue
		s.global_position = pl.global_position + ring_frame(pl) * (at[1] as Vector3)


func _look() -> void:
	if _meshes.is_empty():
		if _mesh_task == -1:
			var out := _mesh_out
			out.clear()
			_mesh_task = WorkerThreadPool.add_task(func(): out.append(RingIceLook.meshes()), false, "ring ice meshes")
		elif WorkerThreadPool.is_task_completed(_mesh_task):
			WorkerThreadPool.wait_for_task_completion(_mesh_task)
			_mesh_task = -1
			_take_meshes()
		return
	var fc: Node3D = cosmos.focus()
	if fc == null:
		fc = cosmos.ship
	if fc == null or not is_instance_valid(fc):
		return
	var you: Vector3 = fc.global_position
	var want := {}
	for pl: CosmosPlanet in cosmos.planets:
		if not is_instance_valid(pl):
			continue
		var ring := ring_of(pl)
		if ring.is_empty():
			continue
		var fr := ring_frame(pl)
		var q := fr.inverse() * (you - pl.global_position)
		var r := Vector2(q.x, q.z).length()
		if absf(q.y) > NEAR or r < float(ring[0]) - NEAR or r > float(ring[1]) + NEAR:
			continue
		for c: Dictionary in RingIceLook.cells_near(ring[0], ring[1], q, NEAR):
			var key := "%s:ring:%s:%d:%d" % [Galaxy.current_system, str(pl.rec.get("id", pl.name)), int(c["k"]), int(c["j"])]
			want[key] = [pl, c, fr, float(ring[2])]
	for k in sectors.keys():
		if want.has(k):
			continue
		var s: CosmosRocks = sectors[k]
		if s.global_position.distance_to(you) > FAR and not (cosmos.mining and cosmos.mining.field == s):
			_drop(k)
	for k in want:
		if sectors.has(k) or _pending.has(k):
			continue
		var pl: CosmosPlanet = want[k][0]
		var c: Dictionary = want[k][1]
		var th := float(c["theta"])
		var out_d := Vector3(cos(th), 0.0, sin(th))
		var frame: Basis = (want[k][2] as Basis) * Basis(out_d, Vector3.UP, out_d.cross(Vector3.UP))
		var params := {"frame": frame, "width": float(c["width"]), "length": float(c["length"]), "density": clampf(float(want[k][3]), 0.3, 1.5)}
		var sd := hash(k)
		var out: Array = []
		var task := WorkerThreadPool.add_task(func(): out.append(RingIceLook.build(sd, params)), false, "ring ice sector")
		_pending[k] = {"task": task, "out": out, "planet": pl, "c": c["c"], "reach": maxf(float(c["width"]), float(c["length"])) * 0.75 + 200.0}


## (The mesh worker done) the shared meshes and the materials.
func _take_meshes() -> void:
	if _mesh_out.is_empty():
		return
	_meshes = _mesh_out[0]
	_mesh_out = []
	if _mats.is_empty():
		_mats = [RingIceLook.material(cosmos.noise), RingIceLook.material(cosmos.noise, true)]


## Sectors whose workers are done: in, one a frame.
func _collect() -> void:
	for k in _pending.keys():
		var p: Dictionary = _pending[k]
		if not WorkerThreadPool.is_task_completed(p["task"]):
			continue
		WorkerThreadPool.wait_for_task_completion(p["task"])
		_pending.erase(k)
		if not is_instance_valid(p["planet"]) or (p["out"] as Array).is_empty():
			return
		var d: Dictionary = p["out"][0]
		var mms: Array = []
		var shape: Array = []
		var seeds: Array = []
		for m in RingIceLook.MESHES + 1:
			var made: Array = _meshes[mini(m, RingIceLook.MESHES - 1) if m < RingIceLook.MESHES else 0]
			shape.append([made[1], made[2]])
			seeds.append(made[3])
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			MMC.prep(mm)
			mm.mesh = made[0]
			mm.instance_count = int(d["counts"][m])
			if mm.instance_count > 0:
				mm.buffer = MMC.buffer(d["buffers"][m])
			mms.append(mm)
		var s := CosmosRocks.new()
		s.setup_ring({"name": "RingIce", "key": k, "rocks": d["rocks"], "inst": d["inst"], "odd": d["odd"], "shape": shape, "seeds": seeds,
			"mms": mms, "mats": [_mats[0], _mats[0], _mats[0], _mats[1]], "reach": p["reach"]})
		s.set_meta("at", [p["planet"], p["c"]])
		add_sibling(s)
		s.global_position = (p["planet"] as CosmosPlanet).global_position + ring_frame(p["planet"]) * (p["c"] as Vector3)
		cosmos.fields.append(s)
		sectors[k] = s
		return


func _drop(k: String) -> void:
	var s: CosmosRocks = sectors[k]
	sectors.erase(k)
	cosmos.fields.erase(s)
	if is_instance_valid(s):
		s.queue_free()
