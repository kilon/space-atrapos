extends TestCase
## The ECurve construction kit (scripts/world/ecurve/ec_kit.gd; design §3.1, §4.4): every maker's and changer's
## result a valid quad cage (ECO.validate), closed where it should be, caps of quads, mirror welds, begin_layer
## grouping, every object neutral by default.

const K := preload("res://scripts/world/ecurve/ec_kit.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")


func _ok(o: Dictionary, what: String, closed := false) -> void:
	var err := ECO.validate(o)
	check(err == "", "%s: valid (%s)" % [what, err])
	check(ECO.face_count(o) > 0, "%s: has faces" % what)
	check_eq((o["f"] as PackedInt32Array).size() % 4, 0, "%s: quads" % what)
	check_eq(int(o["state"]), ECO.NEUTRAL, "%s: neutral" % what)
	if closed:
		check(ECO.is_closed(o), "%s: closed" % what)
		check_lt(-_volume(o), 0.0, "%s: wound outward (volume %.4f)" % [what, _volume(o)])


func _volume(o: Dictionary) -> float:
	var p: PackedVector3Array = o["p"]
	var f: PackedInt32Array = o["f"]
	var v := 0.0
	for fi in f.size() / 4:
		var a := p[f[fi * 4]]
		v += a.dot(p[f[fi * 4 + 1]].cross(p[f[fi * 4 + 2]])) + a.dot(p[f[fi * 4 + 2]].cross(p[f[fi * 4 + 3]]))
	return v / 6.0


func test_makers_valid_and_closed() -> void:
	var b := K.box("b", Vector3(2, 1, 3))
	_ok(b, "box", true)
	check_eq(ECO.face_count(b), 6, "box: 6 faces")
	check_eq((b["p"] as PackedVector3Array).size(), 8, "box: 8 points")
	check(absf(_volume(b) - 6.0) < 1e-4, "box: its volume (%.4f)" % _volume(b))
	check_eq((b["e"] as Dictionary).size(), 12, "box: its 12 edges sharp")
	var rb := K.box("rb", Vector3(2, 1, 3), Transform3D.IDENTITY, {"round": 0.2})
	_ok(rb, "rounded box", true)
	check_eq(ECO.face_count(rb), 54, "rounded box: 3 x 3 a side")
	var arcs := 0
	for k in (rb["e"] as Dictionary):
		if int(rb["e"][k]["k"]) == ECO.ARC:
			arcs += 1
	check(arcs > 0, "rounded box: its bands' edges arcs (%d)" % arcs)
	var s := K.quad_sphere("s", 1.5, Transform3D.IDENTITY, 3)
	_ok(s, "quad sphere", true)
	check_eq(ECO.face_count(s), 54, "quad sphere: 3 x 3 a side")
	for q in (s["p"] as PackedVector3Array):
		if absf(q.length() - 1.5) > 1e-4:
			check(false, "quad sphere: a point off the sphere")
			break
	var t := K.tube("t", Vector3.ZERO, Vector3(0, 2, 0), 0.5, 0.3, 16, {"rings": 2})
	_ok(t, "tube", true)
	check_eq(ECO.face_count(t), 16 * 2 + 2 * 16, "tube: sides + 4 x 4 caps")
	var to := K.tube("to", Vector3.ZERO, Vector3(1, 0, 0), 0.5, 0.5, 12, {"caps": "open"})
	_ok(to, "open tube")
	check(not ECO.is_closed(to), "open tube: open")
	var prof := PackedVector3Array([Vector3(0, -1, 0), Vector3(0.6, -0.8, 0), Vector3(1, 0, 0), Vector3(0.6, 0.8, 0), Vector3(0, 1, 0)])
	var r := K.revolve("r", prof, Vector3.UP, 16)
	_ok(r, "revolve (poles capped)", true)
	var ra := K.revolve("ra", PackedVector3Array([Vector3(1, 0, 0), Vector3(1, 1, 0)]), Vector3.UP, 8, {"angle": PI})
	_ok(ra, "half revolve")
	var secs := []
	for z in [-2.0, -1.0, 0.5, 2.0]:
		var ring := PackedVector3Array()
		for j in 8:
			var a := TAU * j / 8
			ring.append(Vector3(cos(a) * (1.0 - absf(z) * 0.2), sin(a) * 0.6, z))
		secs.append(ring)
	var l := K.loft("l", secs, {"caps": "quad", "slot_of": func(i: int, _j: int) -> int: return i % 2, "mats": PackedStringArray(["empire.main", "empire.accent"])})
	_ok(l, "loft", true)
	var bez := 0
	for k in (l["e"] as Dictionary):
		if int(l["e"][k]["k"]) == ECO.BEZIER:
			bez += 1
	check(bez > 0, "loft: rails curved (%d)" % bez)
	check((l["fm"] as PackedInt32Array).has(1), "loft: slot_of painted")
	var outline := PackedVector2Array([Vector2(-1, -1), Vector2(0, -1.2), Vector2(1, -1), Vector2(1.2, 0), Vector2(1, 1), Vector2(0, 1.2), Vector2(-1, 1), Vector2(-1.2, 0)])
	_ok(K.extrude("e", outline, Transform3D.IDENTITY, 0.5), "extrude", true)
	_ok(K.extrude("e2", outline, Transform3D.IDENTITY, 0.5, {"both": true, "caps": "open"}), "extrude open")
	var path := PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0.3, 0), Vector3(2, 1, 0.5), Vector3(3, 1, 1)])
	var ring2 := PackedVector2Array([Vector2(0.2, 0), Vector2(0, 0.2), Vector2(-0.2, 0), Vector2(0, -0.2)])
	_ok(K.sweep("sw", ring2, path, {"twist": 0.5}), "sweep", true)
	var surf := func(uv: Vector2) -> Array: return [Vector3(uv.x, sin(uv.x) * 0.3, uv.y), Vector3(-cos(uv.x) * 0.3, 1, 0).normalized()]
	var sq := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	_ok(K.plate("pl", sq, surf, 0.01, 0.03), "plate", true)
	var sheet := K.plate("pls", sq, surf, 0.01, 0.0)
	_ok(sheet, "plate sheet")
	check(K._newell_of(sheet, 0).y > 0.0, "plate sheet: facing the surface's normal")
	_ok(K.panel("pa", Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0), 0.05), "panel", true)
	_ok(K.panel("pa0", Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0)), "flat panel")


func test_caps_are_quads() -> void:
	for n in [4, 8, 12, 16, 24]:
		var o := K.tube("t%d" % n, Vector3.ZERO, Vector3(0, 0, 1), 1.0, 1.0, n, {"caps": "open"})
		var ring := PackedInt32Array()
		for j in n:
			ring.append(j)
		var made := K.cap(o, ring)
		check_eq(made.size(), (n / 4) * (n / 4), "cap of %d: (n/4)^2 quads" % n)
		_ok(o, "cap of %d (one end)" % n)
		var err := ECO.validate(o)
		check(err == "", "cap of %d: wound with the tube (%s)" % [n, err])
	# an odd ring is refused, not an n-gon
	expect_errors = ["an even count"]
	var o2 := K.obj("x")
	for q in [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0)]:
		K.pt(o2, q)
	check(K.cap(o2, PackedInt32Array([0, 1, 2])).is_empty(), "a ring of 3: refused")


func test_bridge_inset_extrude_loop_cut() -> void:
	# bridge: two open rings joined into a closed band
	var o := K.obj("br")
	var a := PackedInt32Array()
	var b := PackedInt32Array()
	for j in 8:
		var t := TAU * j / 8
		a.append(K._add_point(o, Vector3(cos(t), sin(t), 0)))
	for j in 8:
		var t := TAU * j / 8
		b.append(K._add_point(o, Vector3(cos(t), sin(t), 2)))
	K.bridge(o, a, b, 3)
	_ok(o, "bridge")
	check_eq(ECO.face_count(o), 24, "bridge: 8 x 3")
	K.cap(o, a)
	K.cap(o, b)
	_ok(o, "bridge + caps", true)
	# inset
	var bx := K.box("ib", Vector3.ONE)
	K.inset(bx, PackedInt32Array([0, 2]), 0.1)
	_ok(bx, "inset", true)
	check_eq(ECO.face_count(bx), 6 + 8, "inset: +4 a face")
	# extrude one face, then a 2 x 2 region
	var e1 := K.box("e1", Vector3.ONE)
	var v0 := _volume(e1)
	K.extrude_faces(e1, PackedInt32Array([0]), 0.5)
	_ok(e1, "extrude 1 face", true)
	check_eq(ECO.face_count(e1), 10, "extrude 1 face: +4 sides")
	check(absf(_volume(e1) - v0 - 0.5) < 1e-4, "extrude 1 face: +0.5 m3 (%.4f)" % (_volume(e1) - v0))
	var e2 := K.box("e2", Vector3(2, 2, 2), Transform3D.IDENTITY, {"round": 0.0})
	K.loop_cut(e2, Vector2i((e2["f"] as PackedInt32Array)[0], (e2["f"] as PackedInt32Array)[1]), 1)
	_ok(e2, "loop cut", true)
	check_eq(ECO.face_count(e2), 10, "loop cut: 4 faces in the ring split")
	check(absf(_volume(e2) - 8.0) < 1e-4, "loop cut: the shape unchanged")
	var f0: PackedInt32Array = e2["f"]
	var p0: PackedVector3Array = e2["p"]
	var d0 := (p0[f0[1]] - p0[f0[0]]).normalized()
	var top := _faces_facing(e2, Vector3(1, 0, 0))
	check_eq(top.size(), 2, "one loop cut: the +X side 2 x 1")
	var fi := top[0]
	for sd in 4:
		var pa := f0[fi * 4 + sd]
		var pb := f0[fi * 4 + (sd + 1) % 4]
		if absf((p0[pb] - p0[pa]).normalized().dot(d0)) < 0.01:
			K.loop_cut(e2, Vector2i(pa, pb), 1)   # (across the first cut)
			break
	top = _faces_facing(e2, Vector3(1, 0, 0))
	check_eq(top.size(), 4, "two loop cuts: the +X side 2 x 2")
	var n0 := ECO.face_count(e2)
	K.extrude_faces(e2, top, 0.3)
	_ok(e2, "extrude a 2 x 2 region", true)
	check_eq(ECO.face_count(e2), n0 + 8, "extrude 2 x 2: +8 sides")
	# a curved edge keeps its shape through a loop cut
	var s := K.quad_sphere("lc", 1.0, Transform3D.IDENTITY, 2)
	var f2: PackedInt32Array = s["f"]
	K.loop_cut(s, Vector2i(f2[0], f2[1]), 2)
	_ok(s, "loop cut on a sphere", true)
	var off := 0.0
	for q in (s["p"] as PackedVector3Array):
		off = maxf(off, absf(q.length() - 1.0))
	check_lt(off, 1e-3, "loop cut on arcs: new points on the sphere")


func _faces_facing(o: Dictionary, n: Vector3) -> PackedInt32Array:
	var out := PackedInt32Array()
	for fi in ECO.face_count(o):
		if K._newell_of(o, fi).normalized().dot(n) > 0.99:
			out.append(fi)
	return out


func test_mirror_welds_and_copies() -> void:
	# a half box on the X = 0 plane, open there: mirrored, it welds into one closed box
	var o := K.obj("half")
	var p := [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(0, 1, 1)]
	for q in p:
		K._add_point(o, q)
	for c in [[1, 2, 6, 5], [0, 1, 5, 4], [3, 7, 6, 2], [0, 3, 2, 1], [4, 5, 6, 7]]:
		K._add_face(o, c[0], c[1], c[2], c[3])
	_ok(o, "half box")
	K.mirror(o, ECO.MIRROR_X)
	var m := ECO.mirrored(o)
	_ok(m, "mirrored", true)
	check_eq((m["p"] as PackedVector3Array).size(), 12, "mirror: the 4 points on the plane welded")
	o["state"] = ECO.POSITIVE
	check_eq(ECO.validate(o), "", "a mirrored half closes: it can be positive")
	o["state"] = ECO.NEUTRAL
	var wing := K.box("wing#L", Vector3(1, 0.1, 0.5), Transform3D(Basis(Vector3.UP, 0.3), Vector3(2, 0, 0)))
	var w2 := K.mirrored_copy(wing)
	_ok(w2, "mirrored copy", true)
	check_eq(str(w2["id"]), "wing#R", "mirrored copy: L -> R")
	var x0 := (wing["xf"] as Transform3D) * (wing["p"] as PackedVector3Array)[0]
	var x1 := (w2["xf"] as Transform3D) * (w2["p"] as PackedVector3Array)[0]
	check(x1.is_equal_approx(Vector3(-x0.x, x0.y, x0.z)), "mirrored copy: across the layer's X plane (%s / %s)" % [x0, x1])


func test_paint_place_merge() -> void:
	var b := K.box("p", Vector3.ONE, Transform3D.IDENTITY, {"slots": [0, 0, 1, 0, 0, 0], "mats": PackedStringArray(["empire.main", "empire.steel"])})
	check_eq((b["fm"] as PackedInt32Array).count(1), 1, "box slots: the top")
	K.paint(b, PackedInt32Array([0]), "empire.gold")
	check_eq(PackedStringArray(b["mats"])[(b["fm"] as PackedInt32Array)[0]], "empire.gold", "paint by id")
	K.paint_by(b, func(_c: Vector3, n: Vector3) -> Variant: return "empire.lamp" if n.y < -0.5 else 0)
	check_eq((b["fm"] as PackedInt32Array).count(PackedStringArray(b["mats"]).find("empire.lamp")), 1, "paint_by: the bottom")
	_ok(b, "painted")
	K.place(b, Transform3D(Basis.IDENTITY, Vector3(0, 2, 0)))
	check((b["xf"] as Transform3D).origin.is_equal_approx(Vector3(0, 2, 0)), "placed")
	# two open halves of a tube welded where their rims meet
	var t1 := K.tube("m1", Vector3.ZERO, Vector3(0, 1, 0), 0.5, 0.5, 8, {"caps": "open"})
	var t2 := K.tube("m2", Vector3(0, 1, 0), Vector3(0, 2, 0), 0.5, 0.5, 8, {"caps": "open"})
	K.merge(t1, t2)
	_ok(t1, "merged")
	check_eq((t1["p"] as PackedVector3Array).size(), 24, "merge: the shared rim welded (8 points once)")
	check_eq(ECO.face_count(t1), 16, "merge: both bands")


func test_layers_by_code() -> void:
	const LAYERS := [["body", "Hull"], ["part:lid", "Lid"]]
	var M := K.start("crate", LAYERS)
	K.box("shell", Vector3.ONE)
	var L := K.begin_layer(M, "part:lid", "", {"pivot": {"axis": Vector3.RIGHT}})
	check_eq(str(L["name"]), "Lid", "the layer's name from LAYERS")
	K.panel("plank", Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 1, -1), Vector3(0, 1, -1), 0.05)
	K.panel("plank", Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 1, -1), Vector3(0, 1, -1), 0.05)
	K.end_layer(M)
	K.tube("post", Vector3.ZERO, Vector3.UP, 0.1, 0.1, 8)
	var out := K.finish(M)
	var ids := []
	for l2: Dictionary in out["layers"]:
		ids.append(l2["id"])
	check_eq(ids, ["body", "part:lid"], "layers in order")
	var body: Array = out["layers"][0]["objects"]
	var lid: Array = out["layers"][1]["objects"]
	check_eq(body.map(func(o): return o["id"]), ["body/shell", "body/post"], "body's objects (ids with their part)")
	check_eq(lid.map(func(o): return o["id"]), ["lid/plank", "lid/plank.2"], "lid's objects, ids unique")
	check_eq(str(out["layers"][1]["part"]), "lid", "the part layer's part")
	check(ECM.validate(out) == "", "the model valid (%s)" % ECM.validate(out))
	for l2: Dictionary in out["layers"]:
		for o: Dictionary in l2["objects"]:
			check_eq(int(o["state"]), ECO.NEUTRAL, "%s neutral" % o["id"])
	# after finish nothing more lands in it
	K.box("stray", Vector3.ONE)
	check_eq((out["layers"][0]["objects"] as Array).size(), 2, "finished: no more objects")
	# an undeclared layer is reported
	var M2 := K.start("x", [["body", "Body"]])
	K.begin_layer(M2, "part:oops")
	K.box("b", Vector3.ONE)
	check(K.check_layers(M2, [["body", "Body"]]).contains("part:oops"), "an undeclared layer named")
	expect_errors = ["layers not in LAYERS"]
	K.finish(M2)
	# a merged object leaves the layer
	var M3 := K.start("m")
	var a := K.tube("a", Vector3.ZERO, Vector3.UP, 0.5, 0.5, 8, {"caps": "open"})
	var b := K.tube("b", Vector3.UP, Vector3.UP * 2, 0.5, 0.5, 8, {"caps": "open"})
	K.merge(a, b)
	check_eq((K.finish(M3)["layers"][0]["objects"] as Array).size(), 1, "merged: one object in the layer")


func test_layers_per_thread() -> void:
	# looks build on workers at once: each thread its own current model
	var res := []
	res.resize(4)
	var job := func(i: int) -> void:
		var M := K.start("w%d" % i)
		for k in 20:
			K.box("b", Vector3.ONE * (k + 1))
		res[i] = K.finish(M)
	var tid := WorkerThreadPool.add_group_task(job, 4)
	WorkerThreadPool.wait_for_group_task_completion(tid)
	for i in 4:
		check_eq((res[i]["layers"][0]["objects"] as Array).size(), 20, "worker %d: its own 20 objects" % i)


func test_crate_look() -> void:
	# the kit's example look (§3.2): grouped, neutral, valid, and meshed by the mesher with the materials' numbers
	var look: Script = load("res://scripts/world/looks/ec_crate_look.gd")
	var out: Dictionary = look.build(1, {})
	var m: Dictionary = out["model"]
	check_eq(ECM.validate(m), "", "the crate's model valid")
	check_eq((m["layers"] as Array).map(func(L): return L["id"]), ["body", "part:lid"], "its layers: body + the lid")
	check_eq(K.check_layers(m, look.LAYERS), "", "every layer declared")
	for L: Dictionary in m["layers"]:
		for o: Dictionary in L["objects"]:
			check_eq(int(o["state"]), ECO.NEUTRAL, "%s neutral" % o["id"])
			check(ECO.is_closed(o), "%s closed" % o["id"])
	var MESHER: Script = load("res://scripts/world/ecurve/ec_mesher.gd")
	var MAT: Script = load("res://scripts/world/ecurve/ec_materials.gd")
	var mm: Dictionary = MESHER.mesh_model(m, {"threads": false})
	var surf: Array = mm["merged"]["surfaces"]
	check_eq(surf.size(), 1, "one opaque surface for the static layers")
	var nums := {}
	if surf.size() > 0:
		var c0: PackedFloat32Array = surf[0]["arrays"][Mesh.ARRAY_CUSTOM0]
		for i in range(0, c0.size(), 4):
			nums[int(c0[i])] = true
	for id in ["empire.accent", "empire.steel", "empire.roundel"]:
		check(nums.has(MAT.number_of(id)), "the body wears %s" % id)
	var lid: Array = mm["layers"].filter(func(L): return L["id"] == "part:lid")
	check(lid.size() == 1 and not (lid[0]["surfaces"] as Array).is_empty(), "the lid its own mesh (a moving part)")
