class_name SeaHarbour
extends Node3D
## A harbour near you (CosmosSea makes it within NEAR_PORT of you, frees it past GONE_PORT):
## HarbourLook's mesh (made on a worker) in its empire's town palette, its cranes (their jibs
## swung while a ship loads at their berth - CosmosSea), its lamps and lighthouse lit by night;
## solid to walk on and against - its quays, piers, steps and buildings as boxes in SeaPorts'
## design space (floor_top, push, cam_hit). A child of its world, placed on its frame
## (SeaPorts.frame: planet-local).

const STEP := 0.7

var planet: CosmosPlanet
var port: Dictionary
var index := -1                  # (its harbour's number on its world)
var built := false
var solids: Array = []           # [AABB] (design space)
var cranes: Array = []           # [[pivot Node3D, side, berth]]
var _mi: MeshInstance3D
var _job := -1
var _out := {}
var _night_t := 0.0


func setup(pl: CosmosPlanet, p: Dictionary, i: int) -> void:
	planet = pl
	port = p
	index = i
	name = "Harbour_%d" % i
	transform = SeaPorts.frame(p, pl.radius)


## Its mesh made on a worker (its paved way up to its town worked out there too).
func start() -> void:
	if _job >= 0 or built:
		return
	var p := port
	var sh := planet.shape
	var R := planet.radius
	var towns: Array = planet.towns
	var out := _out
	var seed := int(p.get("seed", 1))
	_job = Jobs.add(func():
		var way := way_of(sh, p, towns[int(p["town"])], R)
		out["d"] = HarbourLook.make(p, R, str(p["empire"]), seed, way), false, "harbour")


## The paved way from its gate up to its town: design points on the ground, every 10 m.
static func way_of(sh: PlanetShape, p: Dictionary, town: Dictionary, R: float) -> Array:
	var gate: Vector3 = SeaPorts.plan(p)["gate"]
	var a := SeaPorts.to_world(p, R, gate).normalized()
	var b: Vector3 = town["dir"]
	var total := a.angle_to(b) * R - float(town["r"]) * 0.8
	var out: Array = [gate]
	if total <= 10.0:
		return out
	var s := 10.0
	while s < minf(total, 900.0):
		var d := a.slerp(b, s / (a.angle_to(b) * R))
		var g := d * (R + sh.height(d))
		var q := SeaPorts.to_design(p, R, g)
		if q == Vector3.INF:
			break
		out.append(q)
		s += 10.0
	return out


## (Main) Its mesh in once its worker's done: true when built.
func finish() -> bool:
	if built:
		return true
	if _job < 0 or not Jobs.done(_job):
		return false
	Jobs.wait(_job)
	_job = -1
	var d: Dictionary = _out.get("d", {})
	if d.is_empty():
		return false
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d["arrays"])
	_mi = MeshInstance3D.new()
	_mi.mesh = am
	_mi.material_override = CosmosTown.material(str(port["empire"]))
	_mi.visibility_range_end = 2400.0
	add_child(_mi)
	solids = d["solids"]
	var cm := CosmosSea.crane_mesh(str(port["empire"]))
	var bi := 0
	for c: Array in d["cranes"]:
		var at: Vector3 = c[0]
		var pv := Node3D.new()
		pv.transform = transform.affine_inverse() * Transform3D(SeaPorts.frame(port, planet.radius).basis, SeaPorts.to_world(port, planet.radius, at + Vector3(0, 0.0, 0)))
		add_child(pv)
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = _mi.material_override
		mi.visibility_range_end = 1200.0
		pv.add_child(mi)
		cranes.append([pv, float(c[1]), bi])
		bi += 1
	add_to_group("cam_solid")
	set_meta("cam_reach", float(SeaPorts.plan(port)["head"]) + 120.0)
	built = true
	_lit()
	return true


func _exit_tree() -> void:
	if _job >= 0:
		Jobs.drop(_job)
		_job = -1


func tick(delta: float) -> void:
	_night_t -= delta
	if _night_t <= 0.0:
		_night_t = 2.0
		_lit()


func _lit() -> void:
	if _mi:
		_mi.set_instance_shader_parameter("lamp_lit", TownLamps.night_of(self))


## Planet-local `local` in its design space.
func design_of(local: Vector3) -> Vector3:
	return SeaPorts.to_design(port, planet.radius, local)


## The highest top of its stone under design point `d` that isn't above its feet + a step: its
## y (design), or -INF.
func floor_top(d: Vector3) -> float:
	var best := -INF
	for b: AABB in solids:
		var top := b.end.y
		if top > d.y + STEP or top <= best:
			continue
		if d.x >= b.position.x and d.x <= b.end.x and d.z >= b.position.z and d.z <= b.end.z:
			best = top
	return best


## How far (design x, z) a body of radius `r` at design `d` (its feet) is moved out of its solids.
func push(d: Vector3, r: float) -> Vector3:
	var mv := Vector3.ZERO
	for b: AABB in solids:
		if b.end.y <= d.y + STEP or b.position.y >= d.y + 1.8:
			continue
		var x := d.x + mv.x
		var z := d.z + mv.z
		if x < b.position.x - r or x > b.end.x + r or z < b.position.z - r or z > b.end.z + r:
			continue
		var opts := [b.position.x - r - x, b.end.x + r - x, b.position.z - r - z, b.end.z + r - z]
		var k := 0
		for i in 4:
			if absf(float(opts[i])) < absf(float(opts[k])):
				k = i
		if k < 2:
			mv.x += float(opts[k])
		else:
			mv.z += float(opts[k])
	return mv


## Whether design point `d` is over its stone (a quay, a pier, the yard) - not the open water.
func over_stone(d: Vector3) -> bool:
	return floor_top(Vector3(d.x, 0.5, d.z)) > -1.0


## The camera's way blocked by its buildings and stone: where (along `dir` from `o`), or INF.
func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	if not built:
		return INF
	var a := design_of(planet.to_local(o))
	var b := design_of(planet.to_local(o + dir * limit))
	if a == Vector3.INF or b == Vector3.INF:
		return INF
	var best := INF
	var L := a.distance_to(b)
	for bx: AABB in solids:
		if bx.size.y < 1.2:
			continue
		if bx.has_point(a):
			continue
		var hit: Variant = bx.intersects_segment(a, b)
		if hit != null:
			best = minf(best, maxf(a.distance_to(hit) / maxf(L, 0.001) * limit - 0.3, 0.1))
	return best
