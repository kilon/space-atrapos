extends TestCase
## The pirates' shock grenade (scripts/world/life/shock_grenade.gd, its look shock_grenade_look.gd): the lob lands where
## it's aimed, the look builds (quads, the pirates' materials), and going off it hurts you by distance, then its field
## electrocutes you a tick at a time while you're in it - and stops after FIELD_T.

const NADE := "res://scripts/world/life/shock_grenade.gd"
const LOOK := "res://scripts/world/looks/shock_grenade_look.gd"
const R := 1000.0

var _nodes: Array = []


func after_each() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()


func test_the_lob_lands_on_its_mark() -> void:
	var N = load(NADE)
	var a := Vector3(0, R + 1.7, 0)
	for b: Vector3 in [Vector3(8, R, 3), Vector3(-20, R, 6), Vector3(2, R + 1.0, -24)]:
		var up := ((a + b) * 0.5).normalized()
		var v: Vector3 = N.solve(a, b, up)
		var tt: float = N.flight_t(a, b)
		var p: Vector3 = a + v * tt - up * (0.5 * N.G * tt * tt)
		check(p.distance_to(b) < 0.01, "lands on its mark (%s for %s)" % [p, b])
		var apex: float = (v.dot(up)) * (v.dot(up)) / (2.0 * N.G)
		check(apex > 0.7, "a lob over cover, not a flat throw (%.1f m up)" % apex)


func test_the_look_builds() -> void:
	var res: Dictionary = load("res://scripts/world/ecurve/ec_build.gd").run(load(LOOK), 1, {}, {})
	check(not res.has("error"), "built (%s)" % res.get("error", ""))
	var body: ArrayMesh = res.get("body")
	check(body != null and body.get_surface_count() > 0, "a mesh to draw")
	var aabb := body.get_aabb() if body else AABB()
	check(aabb.size.y > 0.1 and aabb.size.y < 0.2 and aabb.size.x < 0.12, "palm-sized (%s)" % aabb.size)
	var ECO = load("res://scripts/world/ecurve/ec_object.gd")
	var objs: Array = load("res://scripts/world/ecurve/ec_model.gd").objects(res["model"])
	check(objs.size() >= 8, "the can, the stud, the prongs and their tips (%d objects)" % objs.size())
	for o in objs:
		check(ECO.validate(o) == "", "%s: a valid cage" % o.get("id", "?"))
		check((o["f"] as PackedInt32Array).size() % 4 == 0, "%s: quads" % o.get("id", "?"))


func test_blast_then_field() -> void:
	var pl := Node3D.new()
	pl.set_script(_script("extends Node3D\nvar radius := %s\nvar shape := RefCounted.new()\nfunc _init():\n\tshape = load(\"%s\").new()\n" % [R, _flat_path()]))
	tree.root.add_child(pl)
	_nodes.append(pl)
	var w := Node3D.new()
	w.set_script(_script("extends Node3D\nvar planet: Node3D\nvar deck = null\nvar downed := false\nvar took := 0.0\nvar hits := 0\nfunc hurt(d: float, _f = null) -> void:\n\ttook += d\n\thits += 1\n"))
	tree.root.add_child(w)
	_nodes.append(w)
	w.planet = pl
	var c := Node.new()
	c.set_script(_script("extends Node\nvar walker: Node3D\nvar npcs: Array = []\nvar cam = null\n"))
	tree.root.add_child(c)
	_nodes.append(c)
	c.walker = w
	var N = load(NADE)
	var g: Node3D = N.throw(c, pl, Vector3(0, R + 1.7, 0), Vector3(0, R, 0), 0.0)
	g.set_physics_process(false)
	g.position = Vector3(0, R + N.RAD, 0)
	g.resting = true
	w.global_position = Vector3(2.0, R, 0)
	g.t = N.FUSE
	g._physics_process(0.016)
	check(g.state == "field", "the fuse burnt down: it went off")
	check(w.took > N.BLAST_DMG * 0.35 and w.took < N.BLAST_DMG, "the blast hurt you by distance (%.1f)" % w.took)
	var after_blast: float = w.took
	for i in 30:   # (a second in the field)
		g._physics_process(1.0 / 30.0)
	check(w.took - after_blast > N.FIELD_DPS * 0.6, "the field electrocutes you a tick at a time (%.1f)" % (w.took - after_blast))
	check(Time.get_ticks_msec() / 1000.0 < float(w.get_meta("shock_until", 0.0)), "...and you tremble (shock_until)")
	w.global_position = Vector3(N.FIELD_R + 2.0, R, 0)
	var out_t: float = w.took
	for i in 30:
		g._physics_process(1.0 / 30.0)
	check(is_equal_approx(w.took, out_t), "out of its reach: no more")
	for i in 60:
		g._physics_process(1.0 / 30.0)
	check(g.state == "gone", "the field dies down after FIELD_T")


func _script(src: String) -> GDScript:
	var s := GDScript.new()
	s.source_code = src
	s.reload()
	return s


func _flat_path() -> String:
	var p := "user://test_flat_shape.gd"
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string("extends RefCounted\nfunc height(_d: Vector3) -> float:\n\treturn 0.0\n")
	f.close()
	return p
