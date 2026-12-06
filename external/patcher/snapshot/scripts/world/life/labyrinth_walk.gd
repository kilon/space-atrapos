extends Node
## The Labyrinth's walk (CosmosDungeon makes it, a child "Walk", when the Labyrinth is built - CosmosDungeon.walk()):
## its treasure rooms' chests (opened or not - Cosmos.open_dungeon_chest), Ariadne's thread - a golden rope tied at its
## doorway, paid out along its floor the way you came and up, taut, to where it's tied at your back, so you can find
## your way out - and its chart: the places
## you've seen in it (where you are and down each way on from there), kept in the save (CosmosGame.extra
## "labyrinth_seen": the planet map's plan of it, LabyrinthPlan). A script of its own, no class name: loaded by path.

const THREAD_STEP := 0.7       # m between the thread's points
const THREAD_MAX := 6000       # (its points at most: the oldest let go)
const THREAD_W := 0.028        # m: the rope's radius
const ROPE_SIDES := 6          # (round: its sides)
const ROPE_CHUNK := 100        # points a piece of it (each its own mesh: only the newest built again as you go)
const BACK := Vector3(0.0, 1.12, 0.26)   # where it's tied on you: up your back (m - up, behind)
const SEEN_S := 0.3            # s between looks round (the chart)

var dungeon: CosmosDungeon
var chests: Array = []         # the treasure rooms' chests (dungeon-local) ...
var chests_open: Array = []    # ... opened (bools)
var thread := PackedVector3Array()   # (dungeon-local, on the floor)
var seen := {}                 # Vector2i -> true
var links := {}                # its plan's ways: Vector2i -> [Vector2i]
var mesh: MeshInstance3D = null
var _seen_t := 0.0


func setup(d: CosmosDungeon, chest_spots: Array) -> void:
	dungeon = d
	chests = chest_spots
	chests_open = []
	for c in chests:
		chests_open.append(false)
	var L := CosmosDungeon.layout(int(d.site["seed"]), true)
	for c in L["parent"]:
		var p: Vector2i = L["parent"][c]
		(links.get_or_add(c, []) as Array).append(p)
		(links.get_or_add(p, []) as Array).append(c)
	for k in (CosmosGame.extra.get("labyrinth_seen", {}) as Dictionary).get(chart_key(d.planet), []):
		seen[Vector2i(int(k) / CosmosDungeon.MAZE, int(k) % CosmosDungeon.MAZE)] = true
	mesh = MeshInstance3D.new()
	mesh.name = "AriadnesThread"
	mesh.mesh = ImmediateMesh.new()
	mesh.material_override = thread_material()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.add_child.call_deferred(mesh)


## Ariadne's thread's look: a rope of spun gold - metal, a soft sheen, a faint glow of its own (it reads in the dark).
static func thread_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.76, 0.3)
	m.metallic = 0.75
	m.roughness = 0.38
	m.emission_enabled = true
	m.emission = Color(1.0, 0.68, 0.22)
	m.emission_energy_multiplier = 0.35
	return m


## The chart's key in the save: its world's name.
static func chart_key(pl: Node) -> String:
	return str(pl.rec.get("name", pl.name)) if pl else "?"


## The places of world `pl`'s Labyrinth you've seen (from the save: Vector2i list).
static func seen_of(pl: Node) -> Array:
	return (CosmosGame.extra.get("labyrinth_seen", {}) as Dictionary).get(chart_key(pl), []).map(
		func(k): return Vector2i(int(k) / CosmosDungeon.MAZE, int(k) % CosmosDungeon.MAZE))


func _process(delta: float) -> void:
	if dungeon == null or not dungeon.built:
		return
	var c: Node = dungeon.get_meta("cosmos", null)
	if c == null or not is_instance_valid(c):
		return
	var w: Node3D = c.get("walker")
	if w == null or not is_instance_valid(w) or c.get("dungeon") != dungeon:
		return
	follow(dungeon.to_local(w.global_position), delta)
	_draw_tail(w)


## You at dungeon-local `hl`: the thread drawn on behind you; where you are and the ways on from it charted.
func follow(hl: Vector3, delta: float) -> void:
	var at := Vector3(hl.x, dungeon.floor_top(hl + Vector3(0, 0.5, 0)) + THREAD_W, hl.z)
	if thread.is_empty():
		thread.append(Vector3(dungeon.exit_at.x, THREAD_W, dungeon.exit_at.z))   # (tied at its doorway)
	if thread[thread.size() - 1].distance_to(at) >= THREAD_STEP:
		thread.append(at)
		if thread.size() > THREAD_MAX:
			thread = thread.slice(thread.size() - THREAD_MAX)
			_draw_thread(true)
		else:
			_draw_thread()
	_seen_t -= delta
	if _seen_t > 0.0:
		return
	_seen_t = SEEN_S
	var cell := CosmosDungeon.maze_cell(hl)
	var n := CosmosDungeon.MAZE
	if cell.x < 0 or cell.y < 0 or cell.x >= n or cell.y >= n:
		return
	var grew := false
	if not links.has(cell):
		return   # (the rock round its hall: no place of its own)
	for k: Vector2i in [cell] + (links.get(cell, []) as Array):
		if not seen.has(k):
			seen[k] = true
			grew = true
	if grew:
		var all: Dictionary = CosmosGame.extra.get("labyrinth_seen", {})
		all[chart_key(dungeon.planet)] = seen.keys().map(func(k: Vector2i): return k.x * n + k.y)
		CosmosGame.extra["labyrinth_seen"] = all


## The rope along its points: in pieces of ROPE_CHUNK (children of `mesh`) - the newest built again (all of them
## when its oldest are let go).
func _draw_thread(all := false) -> void:
	if mesh == null or thread.size() < 2:
		return
	if (mesh.mesh as ImmediateMesh).get_surface_count() > 0:
		(mesh.mesh as ImmediateMesh).clear_surfaces()   # (the old flat ribbon's)
	if not mesh.has_node("Rope0"):
		all = true   # (none of it made yet - or made by the code before: all of it now)
	var last := (thread.size() - 2) / ROPE_CHUNK
	for ci in range(0 if all else last, last + 1):
		var mi := _piece("Rope%d" % ci)
		var im: ImmediateMesh = mi.mesh
		im.clear_surfaces()
		var pts := thread.slice(ci * ROPE_CHUNK, mini(ci * ROPE_CHUNK + ROPE_CHUNK + 1, thread.size()))
		_rope(im, pts)
	for k in range(last + 1, last + 64):   # (pieces past its end - its oldest let go: gone)
		var old := mesh.get_node_or_null("Rope%d" % k)
		if old == null:
			break
		old.queue_free()


## Its last stretch: from where it lies on the floor up to your back, taut (a little sag) - every frame.
func _draw_tail(w: Node3D) -> void:
	if mesh == null or thread.is_empty():
		return
	var mi := _piece("Tail")
	var im: ImmediateMesh = mi.mesh
	im.clear_surfaces()
	var a := thread[thread.size() - 1]
	var hd: Vector3 = w.get("heading") if w.get("heading") != null else -w.global_basis.z
	var up: Vector3 = w.call("up") if w.has_method("up") else w.global_basis.y
	var back := w.global_position + up * BACK.y - hd.normalized() * BACK.z
	var b := dungeon.to_local(back)
	var pts := PackedVector3Array()
	for i in 9:
		var t := i / 8.0
		pts.append(a.lerp(b, t) - Vector3(0, 0.12 * 4.0 * t * (1.0 - t), 0))
	_rope(im, pts)


## A rope's piece (made the first time, the rope's look on it).
func _piece(nm: String) -> MeshInstance3D:
	var mi := mesh.get_node_or_null(nm) as MeshInstance3D
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = nm
		mi.mesh = ImmediateMesh.new()
		if not mesh.has_meta("rope_mat"):
			mesh.set_meta("rope_mat", thread_material())
		mi.material_override = mesh.get_meta("rope_mat")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.add_child(mi)
	return mi


## A round rope through `pts` (its sides lit), a twist of gold.
func _rope(im: ImmediateMesh, pts: PackedVector3Array) -> void:
	if pts.size() < 2:
		return
	var rings: Array = []
	for i in pts.size():
		var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)])
		if t.length() < 0.0001:
			t = Vector3.RIGHT
		t = t.normalized()
		var sd := t.cross(Vector3.UP)
		if sd.length() < 0.01:
			sd = t.cross(Vector3.RIGHT)
		sd = sd.normalized()
		var uv := sd.cross(t)
		var ring: Array = []
		for k in ROPE_SIDES:
			var a := TAU * k / ROPE_SIDES
			ring.append(sd * cos(a) + uv * sin(a))
		rings.append(ring)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() - 1:
		var ra: Array = rings[i]
		var rb: Array = rings[i + 1]
		for k in ROPE_SIDES:
			var k2 := (k + 1) % ROPE_SIDES
			for v: Array in [[ra[k], pts[i]], [rb[k], pts[i + 1]], [rb[k2], pts[i + 1]], [ra[k], pts[i]], [rb[k2], pts[i + 1]], [ra[k2], pts[i]]]:
				im.surface_set_normal(v[0])
				im.surface_add_vertex(v[1] + (v[0] as Vector3) * THREAD_W)
	im.surface_end()
