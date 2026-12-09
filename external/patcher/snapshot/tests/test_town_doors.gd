extends TestCase
## The towns' doors (scripts/world/life/town_doors.gd): every building's doorway recorded with its door's size; near you
## its leaf hung on the doorway's jamb, in the town's look (one shared mesh an empire), the far ones none; it swings
## open as you come up to it and shuts behind you; a far town's leaves let go.

const TownDoors := preload("res://scripts/world/life/town_doors.gd")
const FAKE := """extends Node3D
var _towns := {}
var walker: Node3D = null
var citizens: Array = []
func focus() -> Node3D:
	return walker
"""


func _cosmos() -> Node3D:
	var gd := GDScript.new()
	gd.source_code = FAKE
	gd.reload()
	var c: Node3D = Node3D.new()
	c.set_script(gd)
	tree.root.add_child(c)
	return c


## Waits (up to 3 s, frames being fast headless) till `cond` holds.
func _for(cond: Callable) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000 and not cond.call():
		await tree.process_frame


func test_doors_hung_open_and_shut() -> void:
	var m := CosmosTown._make("village", 3, "minoa")
	var doors: Array = m["doors"]
	check(doors.size() > 3, "the village's doorways (%d)" % doors.size())   # (big houses since 2026-12-09: fewer of them)
	check(doors.all(func(d): return (d as Array).size() == 3 and float(d[2]) > 0.5), "each with its door's size")
	var c := _cosmos()
	var t := CosmosTown.new()
	t.site = {"empire": "minoa", "r": 120.0}
	t.doors = doors
	t.built = true
	c.add_child(t)
	c._towns = {"here": [t]}
	var w := Node3D.new()
	c.add_child(w)
	c.walker = w
	var d0: Array = doors[0]
	var at: Vector3 = d0[0]
	var out: Vector3 = d0[1]
	w.position = at + out * 12.0   # (in the street, 12 m out)
	var n: Node = TownDoors.of(c)
	check(n != null and TownDoors.of(c) == n, "one doors node a Cosmos")
	for i in 30:
		await tree.process_frame
	var holder := t.get_node_or_null("Doors")
	check(holder != null, "the town's doors made")
	if holder == null:
		c.queue_free()
		return
	var leaf := holder.get_node_or_null("D0") as Node3D
	check(leaf != null and leaf.get_child_count() == 1, "the nearest doorway's leaf hung")
	var near := 0
	for i in doors.size():
		if (doors[i][0] as Vector3).distance_to(w.position) < TownDoors.NEAR:
			near += 1
	check_eq(holder.get_child_count(), near, "a leaf for every doorway near, none for the far ones")
	var other: Node3D = holder.get_child(holder.get_child_count() - 1)
	check(((leaf.get_child(0) as MeshInstance3D).mesh) == ((other.get_child(0) as MeshInstance3D).mesh), "one mesh shared by them all")
	check(leaf.position.distance_to(at) < BuildKit.DOOR_W, "on its doorway's jamb")
	var shut := leaf.basis
	# Walk up to it: it swings open (outwards); walk away: it shuts.
	w.position = at + out * 1.5
	await _for(func(): return float(leaf.get_meta("cur", 0.0)) == 1.0)
	check(bool(leaf.get_meta("open", false)) and float(leaf.get_meta("cur")) > 0.99, "open as you come up to it")
	var leaf_dir: Vector3 = leaf.basis.x
	check(leaf_dir.dot(out) < -0.8, "swung inwards, into the house (%s)" % leaf_dir)
	w.position = at + out * 12.0
	await _for(func(): return float(leaf.get_meta("cur", 1.0)) == 0.0)
	check(not bool(leaf.get_meta("open", false)) and leaf.basis.is_equal_approx(shut), "shut again behind you (open %s cur %s %s vs %s)" % [leaf.get_meta("open"), leaf.get_meta("cur"), leaf.basis, shut])
	# Far from the town: its leaves let go.
	w.position = at + out * 2000.0
	for i in 30:
		await tree.process_frame
	check(t.get_node_or_null("Doors") == null or t.get_node("Doors").is_queued_for_deletion(), "far away: the leaves let go")
	c.queue_free()
	await tree.process_frame
