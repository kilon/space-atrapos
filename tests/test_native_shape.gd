extends "res://tests/curve_case.gd"
## Edit mode's picking and drawing in C++ (native/src/shape.cpp, curve.h) as the scripts do it: the same faces turned to the
## camera, the same thing under the mouse wherever it points, the same box selection, the same lines - to the last bit.

const NATIVE := preload("res://scripts/core/native.gd")
const ECOB := preload("res://scripts/world/ecurve/ec_object.gd")
const ECCV := preload("res://scripts/world/ecurve/ec_curve.gd")
const MESHER := preload("res://scripts/world/ecurve/ec_mesher.gd")


## A bent cage: a tube of quads whose edges are paths, arcs, handles worked out by themselves and lines, with n-gon ends.
static func _bent() -> Dictionary:
	var o: Dictionary = ECOB.make("bent", "Bent")
	var P := PackedVector3Array()
	var F := PackedInt32Array()
	var n := 10
	var m := 7
	for j in m + 1:
		for i in n:
			var a := TAU * i / n
			P.append(Vector3(cos(a) * (1.0 + 0.3 * sin(j * 1.3)), j * 0.45 - 1.5, sin(a) * (1.0 + 0.2 * j / m)))
	for j in m:
		for i in n:
			F.append_array([j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n])
	o["p"] = P
	o["f"] = F
	var fm := PackedInt32Array()
	fm.resize(F.size() / 4)
	o["fm"] = fm
	var pf := PackedByteArray()
	pf.resize(P.size())
	o["pf"] = pf
	o["level"] = 2
	var low := PackedInt32Array()
	var top := PackedInt32Array()
	for i in n:
		low.append(i)
		top.append(m * n + n - 1 - i)
	ECOB.add_poly(o, low)
	ECOB.add_poly(o, top)
	var at := 0
	for k: Vector2i in ECOB.edges(o):
		var a := P[k.x]
		var b := P[k.y]
		var out := ((a + b) * Vector3(0.5, 0, 0.5)).normalized() * a.distance_to(b)
		match at % 6:
			0: ECOB.set_edge(o, k.x, k.y, ECOB.BEZIER, PackedVector3Array([a.lerp(b, 0.3) + out * 0.2, a.lerp(b, 0.7) + out * 0.1]))
			1: ECOB.set_edge(o, k.x, k.y, ECOB.ARC, PackedVector3Array([a.lerp(b, 0.5) + out * 0.25]))
			2: ECOB.set_edge(o, k.x, k.y, ECOB.BEZIER, PackedVector3Array([a.lerp(b, 0.1) + out * 0.1, a.lerp(b, 0.3) - out * 0.1, a.lerp(b, 0.5), a.lerp(b, 0.7) + out * 0.2, a.lerp(b, 0.9)]), ECOB.SHARP)
			3: ECOB.set_edge(o, k.x, k.y, ECOB.BEZIER, PackedVector3Array(), ECOB.AUTO)
			4: ECOB.set_edge(o, k.x, k.y, ECOB.ARC, PackedVector3Array([a.lerp(b, 0.5)]))
		at += 1
	return o


func test_edge_samples_the_same() -> void:
	if not NATIVE.up() or not ClassDB.class_exists(&"AtrShape"):
		check(not OS.has_feature("linux"), "the library loads")
		return
	var o := _bent()
	var rec := ECCV.packed(o)
	for n: int in [1, 2, 4, 8, 16]:
		var got: Array = NATIVE.make(&"AtrCage").samples([o["p"], rec[0], rec[1], rec[2], rec[3], n])
		var bad := 0
		for i in (rec[1] as PackedInt32Array).size():
			var s := MESHER.edge_samples(o, rec[0][i * 2], rec[0][i * 2 + 1], n)
			if var_to_bytes([got[0].slice(i * (n + 1), (i + 1) * (n + 1)), got[1].slice(i * (n + 1), (i + 1) * (n + 1)), got[2][i]]) != var_to_bytes(s):
				bad += 1
		check(bad == 0, "%d steps: every edge's points the same (%d not)" % [n, bad])


func test_picking_the_same() -> void:
	if not NATIVE.up() or not ClassDB.class_exists(&"AtrShape"):
		check(not OS.has_feature("linux"), "the library loads")
		return
	var ed: Control = await _editor()
	var nd: MeshInstance3D = await _add(ed, "box")
	var ct: Object = ed.curve_tools
	nd.set_meta("eco", _bent())
	_edit(ed, nd)
	check(ECO_of(nd)["p"].size() == 80, "the bent cage in Edit mode")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var us := [0, 0]
	var hits := 0
	for turn in 5:
		nd.transform = Transform3D(Basis.from_euler(Vector3(turn * 0.7, turn * 1.1, 0.2)).scaled(Vector3(1, 1.0 + turn * 0.1, 0.8)), Vector3(0.1 * turn, 0, 0))
		var got := [[], []]
		var spots: Array = []
		var mid: Vector2 = ed.view.project(nd.global_position)
		for i in 16:
			spots.append(mid + Vector2(rng.randf_range(-260, 260), rng.randf_range(-260, 260)))
		for q in 2:
			if q == 1:
				ct.set_meta("plain", true)
			else:
				ct.remove_meta("plain")
			var wp: PackedVector3Array = ct.world_points(nd)
			var t := Time.get_ticks_usec()
			for s: Vector2 in spots:
				for kind in 4:
					var h: Dictionary = ct.edit_hit(s, kind)
					h.erase("node")   # (the object itself: never written out)
					got[q].append(h)
			us[q] += Time.get_ticks_usec() - t
			got[q].append(ct._facing(nd, wp))
			for kind in 3:
				ct.ec_kind = kind
				ct.box_select(Rect2(mid - Vector2(90, 60), Vector2(150, 170)))
				got[q].append(ct.sel_of(nd).duplicate(true))
			ct.ec_kind = 0
			var es := ECOB.edges(ECO_of(nd))
			for strip in [false, true]:
				for xr in [false, true]:
					got[q].append(ct._occ_lines(nd, ECO_of(nd), wp, {es[3]: true, es[20]: true}, {1: true, 2: true, 30: true}, nd.global_transform,
						ed.view.cam.global_position, xr, strip, 2.0, 0.002, true))
		for i in got[0].size():
			if got[1][i] is Dictionary and (got[1][i] as Dictionary).has("world"):
				hits += 1
			if not check(var_to_bytes(got[0][i]) == var_to_bytes(got[1][i]), "turn %d, %d: %s / %s" % [turn, i, str(got[0][i]).left(160), str(got[1][i]).left(160)]):
				break
	ct.remove_meta("plain")
	check(hits > 60, "things under the mouse (%d)" % hits)
	print("    picking: native %.1f ms, the scripts %.1f ms" % [us[0] / 1000.0, us[1] / 1000.0])
	await _done(ed)
