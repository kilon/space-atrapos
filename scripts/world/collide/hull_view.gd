extends RefCounted
## The collision view's ships (Proteas: Game.collisions()): a landed ship's hull is held solid by its CosmosHullGrid (a
## signed-distance grid of the hull, 0.4 m cells - not a Jolt body), so the view draws that: a small box at every cell on
## the grid's skin (inside, with an outside neighbour) - one MultiMesh a ship, its buffer made on a worker, a child
## "HullView" of the ship (it moves with it). No class_name: loaded by path (Collide._view calls sync).

const NAME := "HullView"
const META := "hull_view_ships"   # (Engine meta: the ships drawn)


## The views made for the landed ships within `r` m of `w` (cw: the Cosmos), the others' dropped; `on` false: all gone.
static func sync(cw: Node, w: Node3D, on: bool, r := 100.0) -> void:
	var drawn: Array = Engine.get_meta(META, [])
	var want := []
	if on and cw != null and w != null:
		var ships: Array = []   # (as the walking pass has them - cw_foot._hulls_near - but out to `r` m)
		var aboard: Node = w.get("deck") if is_instance_valid(w.get("deck")) else null
		for x in cw.get("npc_ships"):
			if is_instance_valid(x) and not x.get("_gear").is_empty() and not (aboard != null and aboard == x.get("interior")) \
					and w.global_position.distance_to(x.global_position) - float(x.get("reach")) < r:
				ships.append(x)
		var mine: Node3D = cw.get("ship")
		if mine and mine.visible and not cw.get("ship_elsewhere") and mine.get("state") != "fly" and not (aboard != null and aboard == mine.get("interior")) \
				and w.global_position.distance_to(mine.global_position) - float(mine.call("hull_r")) < r:
			ships.append(mine)
		for x in ships:
			var g = CosmosHullGrid.of(x)
			if g != null:
				want.append(x)
				_ensure(x, g)
	for x in drawn:
		if is_instance_valid(x) and not want.has(x):
			var v: Node = x.get_node_or_null(NAME)
			if v:
				v.queue_free()
	Engine.set_meta(META, want)


## (Main thread, a few ms a call - never a worker: a worker running this script's code when it's hot-reloaded crashes
## the game) The ship's view made, or carried on a slice: its skin cells gathered a few layers at a time, then drawn.
static func _ensure(x: Node3D, g: RefCounted) -> void:
	var v := x.get_node_or_null(NAME) as MultiMeshInstance3D
	var key := int(g.call("digest"))
	if v and int(v.get_meta("digest", 0)) != key:
		v.free()
		v = null
	if v == null:
		v = MultiMeshInstance3D.new()
		v.name = NAME
		v.set_meta("digest", key)
		v.set_meta("k", 0)
		v.set_meta("buf", PackedFloat32Array())
		v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.material_override = load("res://scripts/world/collide/collide.gd")._view_mat(false)
		x.add_child(v)
	if not v.has_meta("k"):
		return   # (drawn)
	var buf: PackedFloat32Array = v.get_meta("buf")
	var k := skin(g, int(v.get_meta("k")), buf, Time.get_ticks_usec() + 3000)
	v.set_meta("buf", buf)
	if k < int(g.get("nz")):
		v.set_meta("k", k)
		Engine.set_meta("hull_view_busy", true)   # (Collide calls again next frame)
		return
	v.remove_meta("k")
	v.remove_meta("buf")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3.ONE * float(g.get("cell")) * 0.92
	mm.mesh = box
	mm.instance_count = buf.size() / 12
	if mm.instance_count > 0:
		mm.buffer = buf
	v.multimesh = mm


## The grid's skin cells (inside, an outside neighbour) from layer `k0` on, appended to `out` as MultiMesh transforms
## (12 floats a cell, ship space) till `until` (usec) - the next layer to do returned (nz: done).
static func skin(g: RefCounted, k0: int, out: PackedFloat32Array, until := 0) -> int:
	var nx := int(g.get("nx"))
	var ny := int(g.get("ny"))
	var nz := int(g.get("nz"))
	var cell := float(g.get("cell"))
	var org: Vector3 = g.get("org")
	var sdf: PackedByteArray = g.get("sdf")
	var sxy := nx * ny
	var k := k0
	while k < nz:
		for j in ny:
			for i in nx:
				var n := i + nx * j + sxy * k
				var b := sdf[n]
				if b > 0 and b < 128:
					continue   # (outside)
				if i == 0 or j == 0 or k == 0 or i == nx - 1 or j == ny - 1 or k == nz - 1 \
						or _out(sdf[n + 1]) or _out(sdf[n - 1]) or _out(sdf[n + nx]) or _out(sdf[n - nx]) \
						or _out(sdf[n + sxy]) or _out(sdf[n - sxy]):
					var c := org + (Vector3(i, j, k) + Vector3.ONE * 0.5) * cell
					out.append_array([1.0, 0.0, 0.0, c.x, 0.0, 1.0, 0.0, c.y, 0.0, 0.0, 1.0, c.z])
		k += 1
		if until > 0 and Time.get_ticks_usec() > until:
			break
	return k


static func _out(b: int) -> bool:
	return b > 0 and b < 128
