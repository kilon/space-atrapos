extends CosmosSolids
## A building of a city's farmland (town_farms.gd - farm_site.gd makes them): a farmhouse or the farm market
## (farmland_look.gd's, in the city's building kit) - its mesh in the town's material, its blocks solid (walked into
## through its door, its floors and terrace walked on - the farmland's floor_at / push_walker; the camera kept out:
## cam_hit), its door a hinged leaf (TownDoors' mesh) swinging open inwards as you or one of its people come up to it.
## Its frame: y up (the world's up at its middle), its door in its +x wall, the terrace's top at 0. No class name
## (loaded by path); everything it knows in metas (kind, posts, doors) - nothing added to live nodes.

const OPEN_R := 3.2            # m: someone this near its threshold opens its door
const SWING := 3.2             # 1/s
const OPEN_DEG := 100.0


## Made from its look's build (farmland_look.gd farmhouse / market: {arrays, solids, doors, posts}) in `emp`'s look.
func setup(d: Dictionary, emp: String, kind: String) -> void:
	ground = -INF   # (no floor of its own past its blocks: the world's ground)
	_solids = d["solids"]
	_grid = CosmosSolids.grid_of(_solids)
	set_meta("kind", kind)
	set_meta("posts", d.get("posts", {}))
	set_meta("doors", d.get("doors", []))
	set_meta("emp", emp)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	var m := ArrayMesh.new()
	var arr: Array = d["arrays"]
	if arr[Mesh.ARRAY_VERTEX] != null and not (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = m
	mi.material_override = CosmosTown.material(emp)
	mi.visibility_range_end = 2600.0
	add_child(mi)
	add_to_group("cam_solid")
	add_to_group("farm_building")
	set_meta("cam_reach", 24.0)


## Its doors' leaves (made when you're near - `near`), swung open for whoever's at them (`openers`: global points).
func doors_tick(near: bool, openers: Array, dt: float) -> void:
	var holder := get_node_or_null("Doors") as Node3D
	if not near:
		if holder:
			holder.queue_free()
		return
	var doors: Array = get_meta("doors", [])
	if holder == null:
		holder = Node3D.new()
		holder.name = "Doors"
		add_child(holder)
		var emp := str(get_meta("emp", ""))
		for i in doors.size():
			var dd: Array = doors[i]
			var out: Vector3 = (dd[1] as Vector3).normalized()
			var k := float(dd[2]) if dd.size() > 2 else 1.0
			var x := Vector3.UP.cross(out).normalized()
			var rest := Basis(x, Vector3.UP, out)
			var p := Node3D.new()
			p.name = "D%d" % i
			p.basis = rest
			p.position = (dd[0] as Vector3) + x * ((-BuildKit.DOOR_W * 0.5 + 0.08) * k)
			p.set_meta("rest", rest)
			p.set_meta("cur", 0.0)
			var leaf := MeshInstance3D.new()
			leaf.name = "Leaf"
			leaf.mesh = load("res://scripts/world/life/town_doors.gd").mesh_of(emp)
			leaf.material_override = CosmosTown.material(emp)
			leaf.scale = Vector3(k, k, 1.0)
			leaf.visibility_range_end = 120.0
			p.add_child(leaf)
			holder.add_child(p)
	for i in doors.size():
		var p := holder.get_node_or_null("D%d" % i) as Node3D
		if p == null:
			continue
		var at: Vector3 = doors[i][0]
		var open := false
		for o: Vector3 in openers:
			var l := to_local(o)
			if Vector2(l.x - at.x, l.z - at.z).length() < OPEN_R and absf(l.y - at.y) < 2.6:
				open = true
				break
		var cur := float(p.get_meta("cur", 0.0))
		var to := 1.0 if open else 0.0
		if cur != to:
			if (to > cur) != bool(p.get_meta("opening", false)) or not p.has_meta("opening"):
				p.set_meta("opening", to > cur)
				_sound(to > cur, l_dist(at, openers))
			cur = move_toward(cur, to, dt * SWING)
			p.set_meta("cur", cur)
			p.basis = (p.get_meta("rest") as Basis) * Basis(Vector3.UP, deg_to_rad(OPEN_DEG) * cur * cur * (3.0 - 2.0 * cur))


func l_dist(at: Vector3, openers: Array) -> float:
	var best := INF
	for o: Vector3 in openers:
		best = minf(best, to_local(o).distance_to(at))
	return best


func _sound(open: bool, dist: float) -> void:
	if dist > 30.0 or not is_inside_tree():
		return
	var sfx: Node = get_tree().root.get_node_or_null("Sfx")
	if sfx:
		sfx.play("surface/door_open" if open else "surface/door_close", -6.0 - 20.0 * log(maxf(1.0, dist / 2.5)) / log(10.0), 0.08)


## Where its post `key` is in its farm's frame (town-local - its parent's): Vector3.INF if it has none.
func post(key: String) -> Vector3:
	var p: Dictionary = get_meta("posts", {})
	return transform * (p[key] as Vector3) if p.has(key) else Vector3.INF
