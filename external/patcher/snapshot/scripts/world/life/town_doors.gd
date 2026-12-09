extends Node
## The towns' doors: a hinged leaf in every building's doorway (the door the building kit hangs - BuildKit._door_leaf,
## in the town's empire's look), swinging open (inwards) as you or a townsman comes up to it and shut again behind (the game's
## door sounds). Made only near you: the doorways within NEAR of where you are get their leaves (a few a frame), the far
## ones let go. A town's doorways are its `doors` ([threshold, out (, size)] town-local - CosmosTown); each leaf is a
## child of its town (its node "Doors"), so it moves with it.
## One node, a child of the Cosmos (made by Cosmos._towns_tick - after a hot reload too); no class name (loaded by path).

const NEAR := 70.0            # (m: doorways nearer than this have their leaves)
const OPEN_R := 3.4           # (m: someone this near its threshold opens it)
const SWING := 3.2            # (1/s: a leaf's swing, as the built doors')
const OPEN_DEG := 100.0       # (how far it swings, inwards)
const PICK_EVERY := 0.25      # (s: who's near which door, looked at this often)
const MAKE_A_FRAME := 6       # (leaves made at most a frame - no hitch)

static var _meshes := {}      # empire -> the leaf's ArrayMesh (shared)

var cosmos: Node = null
var _t := 0.0
var _want := []               # [[town, door index]] - leaves still to make
var _moving := []             # [pivot] - leaves swinging now


static func of(c: Node) -> Node:
	var n := c.get_node_or_null("TownDoors")
	if n == null:
		n = load("res://scripts/world/life/town_doors.gd").new()
		n.name = "TownDoors"
		n.cosmos = c
		c.add_child(n)
	return n


func _process(dt: float) -> void:
	if cosmos == null or not is_instance_valid(cosmos):
		return
	_t -= dt
	if _t <= 0.0:
		_t = PICK_EVERY
		_pick()
	var made := 0
	while not _want.is_empty() and made < MAKE_A_FRAME:
		var w: Array = _want.pop_front()
		if is_instance_valid(w[0]):
			_leaf(w[0], int(w[1]))
			made += 1
	for p in _moving.duplicate():   # (untyped: a leaf freed with its town - checked, not cast)
		if not is_instance_valid(p):
			_moving.erase(p)
			continue
		var cur := float(p.get_meta("cur", 0.0))
		var to := 1.0 if bool(p.get_meta("open", false)) else 0.0
		cur = move_toward(cur, to, dt * SWING)
		p.set_meta("cur", cur)
		var b: Basis = p.get_meta("rest")
		p.basis = b * Basis(Vector3.UP, deg_to_rad(OPEN_DEG) * _ease(cur))   # (inwards: into the house, out of the way of who's coming)
		if cur == to:
			_moving.erase(p)


static func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


## Who's where: the towns about you get their near doorways' leaves (the far ones freed); each leaf opens or shuts
## for whoever's at it.
func _pick() -> void:
	var f: Variant = _focus()
	var towns: Dictionary = cosmos.get("_towns") if cosmos.get("_towns") != null else {}
	var openers := _openers()
	for pl in towns:
		for t in towns[pl]:
			if t == null or not is_instance_valid(t) or not t.built:
				continue
			var holder := t.get_node_or_null("Doors") as Node3D
			if f == null:
				if holder:
					holder.queue_free()
				continue
			var lf: Vector3 = t.to_local(f)
			var r := float(t.site.get("r", 100.0))
			if absf(lf.x) > r + NEAR or absf(lf.z) > r + NEAR or absf(lf.y) > 120.0:
				if holder:
					holder.queue_free()   # (far from this town: its leaves let go)
				continue
			if holder == null:
				holder = Node3D.new()
				holder.name = "Doors"
				t.add_child(holder)
			var doors: Array = t.doors
			var local_openers: Array = openers.map(func(o): return t.to_local(o))
			for i in doors.size():
				var d: Array = doors[i]
				var at: Vector3 = d[0]
				var near := at.distance_to(lf) < NEAR
				var p := holder.get_node_or_null("D%d" % i) as Node3D
				if not near:
					if p:
						_moving.erase(p)
						p.queue_free()
					continue
				if p == null:
					if not _want.any(func(w): return w[0] == t and int(w[1]) == i):
						_want.append([t, i])
					continue
				var open := false
				for o: Vector3 in local_openers:
					if Vector2(o.x - at.x, o.z - at.z).length() < OPEN_R and absf(o.y - at.y) < 2.6:
						open = true
						break
				if open != bool(p.get_meta("open", false)):
					p.set_meta("open", open)
					if not p in _moving:
						_moving.append(p)
					_sound(open, at.distance_to(lf))


## Its creak, as loud as it's near you (`dist` m; past 30 m unheard) - the sounds are flat (Sfx).
func _sound(open: bool, dist: float) -> void:
	if dist > 30.0:
		return
	var sfx: Node = get_tree().root.get_node_or_null("Sfx") if is_inside_tree() else null
	if sfx:
		sfx.play("surface/door_open" if open else "surface/door_close", -6.0 - 20.0 * log(maxf(1.0, dist / 2.5)) / log(10.0), 0.08)


## Where you are (the walker on foot, else the ship / the camera) - null when there's nothing.
func _focus() -> Variant:
	if cosmos.has_method("focus"):
		var n = cosmos.focus()
		if n is Node3D and is_instance_valid(n):
			return (n as Node3D).global_position
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	return cam.global_position if cam else null


## Who opens doors: you on foot, and the townsfolk (global positions).
func _openers() -> Array:
	var out: Array = []
	var w = cosmos.get("walker")
	if w is Node3D and is_instance_valid(w) and (w as Node3D).is_inside_tree() and (w as Node3D).visible:
		out.append((w as Node3D).global_position)
	var cs = cosmos.get("citizens")
	if cs is Array:
		for c in cs:
			if is_instance_valid(c) and c is Node3D and (c as Node3D).is_inside_tree():   # (freed first: a freed one never tested with `is`)
				out.append((c as Node3D).global_position)
	return out


## Town `t`'s doorway `i` given its leaf: a pivot on the doorway's left jamb (its outside facing `out`), the leaf on it.
func _leaf(t: Node3D, i: int) -> void:
	var holder := t.get_node_or_null("Doors") as Node3D
	var doors: Array = t.doors
	if holder == null or i >= doors.size() or holder.get_node_or_null("D%d" % i):
		return
	var d: Array = doors[i]
	var at: Vector3 = d[0]
	var out: Vector3 = (d[1] as Vector3).normalized()
	var k := float(d[2]) if d.size() > 2 else 1.0
	var x := Vector3.UP.cross(out).normalized()
	var rest := Basis(x, Vector3.UP, out)
	var p := Node3D.new()
	p.name = "D%d" % i
	p.basis = rest
	p.position = at + x * ((-BuildKit.DOOR_W * 0.5 + 0.08) * k)
	p.set_meta("rest", rest)
	p.set_meta("cur", 0.0)
	var mi := MeshInstance3D.new()
	mi.name = "Leaf"
	var emp := str(t.site.get("empire", ""))
	mi.mesh = mesh_of(emp)
	mi.material_override = CosmosTown.material(emp)
	mi.scale = Vector3(k, k, 1.0)
	mi.visibility_range_end = NEAR + 20.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	p.add_child(mi)
	holder.add_child(p)


## The leaf's mesh in `emp`'s look (made once, shared): the building kit's door - planks, battens, a bronze ring.
static func mesh_of(emp: String) -> ArrayMesh:
	if _meshes.has(emp):
		return _meshes[emp]
	var res := {"solids": [], "movers": [], "lights": [], "uses": [], "leaves": true}
	BuildKit._door_leaf(0.0, 1, emp, res)
	var m: ArrayMesh = (res["movers"][0]["lb"] as CosmosTown.Builder).mesh()
	_meshes[emp] = m
	return m
