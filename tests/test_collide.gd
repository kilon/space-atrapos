extends TestCase
## The world's collisions (scripts/world/collide/collide.gd - the hybrid: things on the ground as Jolt bodies in a planet's
## own space): a body held out of a boulder sideways, stood on a low one's top, a steep side no floor, a camp box's top a
## floor and its side a wall, a body dropped no longer there.

const C := "res://scripts/world/collide/collide.gd"
const R := 1000.0   # (a "planet" of this radius: its up at (0, R, 0) is +y)


func _col() -> Node:
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var col = load(C).of(holder)
	col.set_process(false)   # (no walker: the near sweep idle)
	return col


func test_held_out_and_stood_on() -> void:
	var col := _col()
	var at := Vector3(0, R, 0)
	# a big boulder (a ball 1.6 m across, sunk): its middle 0.6 m under the ground
	col.put("rock", [[col.sphere(1.6), Transform3D(Basis(), at + Vector3(0, -0.6, 0))]])
	var mv: Vector3 = col.push(at + Vector3(1.2, 0, 0), 0.45)
	check(mv.x > 0.1 and absf(mv.y) < 0.01, "pushed out sideways, away from it (%s)" % mv)
	var out: Vector3 = at + Vector3(1.2, 0, 0) + mv
	check(col.push(out, 0.45).length() < 0.01, "clear once pushed (%s)" % col.push(out, 0.45))
	var top: float = col.floor_top(at + Vector3(0, 0.9, 0), R)
	check(absf(top - 1.0) < 0.05, "its top stood on from a step under it (%.2f)" % top)
	check(col.floor_top(at + Vector3(1.55, 0.0, 0), R) == -INF, "its steep side is no floor")
	check(col.floor_top(at + Vector3(5, 0, 0), R) == -INF, "nothing under bare ground")
	col.drop("rock")
	check(col.push(at + Vector3(1.2, 0, 0), 0.45) == Vector3.ZERO, "dropped: nothing holds you")
	col.get_parent().queue_free()


func test_a_box_wall_and_floor() -> void:
	var col := _col()
	var at := Vector3(0, R, 0)
	col.put("camp:x/props", [[col.box(Vector3(2, 1.2, 2)), Transform3D(Basis(), at + Vector3(0, 0.6, 0))],
		[col.box(Vector3(2, 0.3, 2)), Transform3D(Basis(), at + Vector3(4, 0.15, 0))]])
	var mv: Vector3 = col.push(at + Vector3(1.3, 0, 0), 0.45)
	check(mv.x > 0.1, "the tall box a wall (%s)" % mv)
	check(col.push(at + Vector3(4, 0, 0), 0.45).length() < 0.01, "the low box (a tread) no wall")
	check(absf(col.floor_top(at + Vector3(4, 0, 0), R) - 0.3) < 0.02, "...its top a floor")
	col.drop_prefix("camp:x/")
	check(col.bodies.is_empty(), "the camp's bodies dropped with it")
	col.get_parent().queue_free()


## A roof met from under it (a jump, the jet): its underside found within the head's reach - push() alone (sideways)
## let you through a flat one; a wall beside you is no ceiling, nor a roof out of reach.
func test_a_roof_from_under() -> void:
	var col := _col()
	var at := Vector3(0, R, 0)
	col.put("camp:x/props", [[col.box(Vector3(6, 0.2, 6)), Transform3D(Basis(), at + Vector3(0, 3.6, 0))],
		[col.box(Vector3(0.3, 3, 4)), Transform3D(Basis(), at + Vector3(10, 1.5, 0))]])
	check(col.ceiling(at, 1.95) == INF, "standing under it, out of reach: no ceiling")
	var c: float = col.ceiling(at + Vector3(0, 1.8, 0), 1.95)
	check(absf(c - 1.7) < 0.03, "jumped up under it: its underside over the feet (%.2f)" % c)
	check(col.ceiling(at + Vector3(9.7, 0, 0), 1.95) == INF, "a wall beside you: no ceiling")
	col.get_parent().queue_free()


## The view's ships: a hull grid's skin cells (inside, beside the outside) - a solid 4x4x4 block in a 6x6x6 grid: its
## 56 outer cells, not its 8 inner ones; gathered in slices (a layer range at a time) the same as at once.
func test_hull_view_skin() -> void:
	var g := RefCounted.new()
	var s := GDScript.new()
	s.source_code = "extends RefCounted\nvar nx := 6\nvar ny := 6\nvar nz := 6\nvar cell := 0.4\nvar org := Vector3.ZERO\nvar sdf := PackedByteArray()\n"
	s.reload()
	g.set_script(s)
	var sdf := PackedByteArray()
	sdf.resize(216)
	for k in 6:
		for j in 6:
			for i in 6:
				var inside := i >= 1 and i <= 4 and j >= 1 and j <= 4 and k >= 1 and k <= 4
				sdf[i + 6 * j + 36 * k] = 256 - 8 if inside else 8
	g.set("sdf", sdf)
	var HV: GDScript = load("res://scripts/world/collide/hull_view.gd")
	var all := PackedFloat32Array()
	check_eq(HV.skin(g, 0, all), 6, "all layers done")
	check_eq(all.size() / 12, 56, "the block's skin: 64 - 8 inner")
	var sliced := PackedFloat32Array()
	var k := 0
	while k < 6:
		k = HV.skin(g, k, sliced, Time.get_ticks_usec() - 1)   # (out of time at once: a layer a call)
	check_eq(sliced, all, "in slices the same")
