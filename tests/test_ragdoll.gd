extends TestCase
## Ragdolls (scripts/world/life/ragdoll.gd): a dead character falls as Jolt bodies in its planet's Collide space, onto a
## patch of the planet's ground, pulled to the planet's centre - lies there, still, its bodies freed; the walking queries
## never see a corpse or its ground patch; stop() gives the animation back.

const RAG := "res://scripts/world/life/ragdoll.gd"
const C := "res://scripts/world/collide/collide.gd"
const R := 1000.0

var _nodes: Array = []


func after_each() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()


func test_falls_lies_and_settles() -> void:
	var pl := Node3D.new()
	pl.set_script(_script("extends Node3D\nvar radius := %s\nvar shape := RefCounted.new()\nfunc _init():\n\tshape = load(\"%s\").new()\n" % [R, _flat_path()]))
	tree.root.add_child(pl)
	_nodes.append(pl)
	var who := Node3D.new()
	pl.add_child(who)
	who.position = Vector3(0, R, 0)
	var skel := _skeleton()
	who.add_child(skel)
	var ap := AnimationPlayer.new()
	who.add_child(ap)
	await tree.process_frame
	var r: Node = load(RAG).start(who, skel, pl, Vector3(2.0, 0.5, 0))
	check(r != null and load(RAG).lying(who), "a ragdoll made")
	check(not ap.active, "the animation held while it lies")
	var col: Node = load(C).of(pl)
	check(int(col.get_meta("ragdolls", 0)) == 1, "the space counts it")
	# the walking queries ignore it: a corpse (layer 2) and its ground (4) are not the world's (1)
	check(col.push(Vector3(0, R, 0), 0.3) == Vector3.ZERO, "push(): no corpse to bump")
	check(col.floor_top(Vector3(0, R + 0.2, 0), R) == -INF, "floor_top(): no corpse to stand on")
	var pel := skel.find_bone("pelvis")
	var start_h := (skel.global_transform * skel.get_bone_global_pose(pel).origin).length() - R
	var t := 0.0
	while r.call("falling") and t < 12.0:
		await tree.physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	var h := (skel.global_transform * skel.get_bone_global_pose(pel).origin).length() - R
	check(not r.call("falling"), "still within the time (%.1f s)" % t)
	check(start_h > 0.8 and h < 0.4 and h > -0.05, "fell from %.2f m and lies on the ground (pelvis %.2f m over it)" % [start_h, h])
	check(int(col.get_meta("ragdolls", 1)) == 0, "its bodies freed, the space quiet")
	var head := (skel.global_transform * skel.get_bone_global_pose(skel.find_bone("head")).origin).length() - R
	check(head < 0.6, "lying, not standing: the head %.2f m up" % head)
	load(RAG).stop(who)
	await tree.process_frame
	check(not load(RAG).lying(who) and ap.active, "stop(): the animation back")


func test_no_planet_no_ragdoll() -> void:
	var who := Node3D.new()
	tree.root.add_child(who)
	_nodes.append(who)
	var skel := _skeleton()
	who.add_child(skel)
	check(load(RAG).start(who, skel, null) == null, "no planet: none (the clip plays)")
	var w2 := Node3D.new()
	w2.set_script(_script("extends Node3D\nvar deck = 1\n"))
	tree.root.add_child(w2)
	_nodes.append(w2)
	check(load(RAG).fall(w2, who, null, 10.0) == null, "aboard: none")


## A standing body's skeleton with the androids' bone names (Y up, metres).
func _skeleton() -> Skeleton3D:
	var s := Skeleton3D.new()
	s.name = "Skeleton3D"
	var bones := [["pelvis", "", Vector3(0, 0.97, 0)], ["spine", "pelvis", Vector3(0, 0.13, 0)], ["chest", "spine", Vector3(0, 0.16, 0)],
		["head", "chest", Vector3(0, 0.34, 0)], ["upper.L", "chest", Vector3(0.235, 0.24, 0)], ["fore.L", "upper.L", Vector3(0, -0.3, 0)],
		["hand.L", "fore.L", Vector3(0, -0.27, 0)], ["upper.R", "chest", Vector3(-0.235, 0.24, 0)], ["fore.R", "upper.R", Vector3(0, -0.3, 0)],
		["hand.R", "fore.R", Vector3(0, -0.27, 0)], ["thigh.L", "pelvis", Vector3(0.105, 0.02, 0)], ["shin.L", "thigh.L", Vector3(0, -0.45, 0)],
		["foot.L", "shin.L", Vector3(0, -0.43, 0)], ["thigh.R", "pelvis", Vector3(-0.105, 0.02, 0)], ["shin.R", "thigh.R", Vector3(0, -0.45, 0)],
		["foot.R", "shin.R", Vector3(0, -0.43, 0)]]
	for b: Array in bones:
		var i := s.add_bone(str(b[0]))
		if str(b[1]) != "":
			s.set_bone_parent(i, s.find_bone(str(b[1])))
		s.set_bone_rest(i, Transform3D(Basis(), b[2]))
	s.reset_bone_poses()
	return s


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
