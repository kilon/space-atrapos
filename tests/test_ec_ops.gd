extends TestCase
## The ECurves editor's operations (scripts/editor/ecurve/ops/*.gd; design §4.1, §4.7): each op's result valid
## (ECO.validate) and quads wherever the quad way can be taken, the object given never changed, refusals with their
## reasons, extrude of 1 face and of a 2 x 2 region, the n-gon ways (since 2026-12-18 - the user: "N-gons is fine, is
## allowed it for all edit modes": where the quad way can't be done an op makes triangles / n-gons instead of refusing),
## and a fuzz of 500 random ops that never makes an invalid cage.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const K := preload("res://scripts/world/ecurve/ec_kit.gd")
const OPS := "res://scripts/editor/ecurve/ops/"


static func op(name: String) -> GDScript:
	return load(OPS + name + ".gd")


static func run(name: String, o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	return op(name).run(o, sel, args)


static func _sel(p := [], e := [], f := []) -> Dictionary:
	return {"p": PackedInt32Array(p), "e": e, "f": PackedInt32Array(f)}


func _quads_ok(o: Dictionary, what: String) -> void:
	check_eq(ECO.validate(o), "", what + ": valid")
	check_eq((o["f"] as PackedInt32Array).size() % 4, 0, what + ": quads only")


static func _box() -> Dictionary:
	var b := K.box("b", Vector3(2, 2, 2))
	K._unemit(b)
	return b


## A box with every face cut 2 x 2 (a 24-quad cage: regular points, rings round it).
static func _box4() -> Dictionary:
	var r: Dictionary = op("subdivide").run(_box(), _sel([], [], [0, 1, 2, 3, 4, 5]), {})
	return r["o"]


static func _top_face(o: Dictionary) -> int:
	var best := -1
	var by := -INF
	for fi in ECO.face_count(o):
		var p: PackedVector3Array = o["p"]
		var f: PackedInt32Array = o["f"]
		var y := (p[f[fi * 4]] + p[f[fi * 4 + 1]] + p[f[fi * 4 + 2]] + p[f[fi * 4 + 3]]).y
		var n := K._newell_of(o, fi).normalized()
		if n.y > 0.9 and y > by:
			by = y
			best = fi
	return best


func test_box_and_subdivide() -> void:
	var b := _box()
	_quads_ok(b, "box")
	var b4 := _box4()
	_quads_ok(b4, "subdivided box")
	check_eq(ECO.face_count(b4), 24, "subdivide: 6 faces in 4 each")
	check(ECO.is_closed(b4), "subdivide: still closed")


## Join of a cage with its own UVs and one without: valid, the first's kept, the other's faces the mesher's own (metres).
func test_join_mixed_uvs() -> void:
	var a := _box()
	var b := ECO.copy(_box())
	var nf := ECO.face_count(b)
	var u := PackedFloat32Array()
	for i in nf * 8:
		u.append(0.25)
	b["fuv"] = u
	a.erase("fuv")
	var r: Dictionary = op("join").run(a, [[b, Transform3D(Basis(), Vector3(5, 0, 0))]])
	check_eq(str(r["error"]), "", "joined")
	_quads_ok(r["o"], "joined")
	var M: GDScript = load("res://scripts/world/ecurve/ec_mesher.gd")
	var got: PackedVector2Array = M.mesh_object(r["o"])["surfaces"][0]["arrays"][Mesh.ARRAY_TEX_UV]
	var was: PackedVector2Array = M.mesh_object(a)["surfaces"][0]["arrays"][Mesh.ARRAY_TEX_UV]
	var off := 0
	for i in was.size():
		off += int(not got[got.size() - was.size() + i].is_equal_approx(was[i]))
	check(got.size() == 2 * was.size() and off == 0 and got[0].is_equal_approx(Vector2(0.25, 0.25)), "both keep their UVs (%d off of %d)" % [off, was.size()])


## Join of pieces on different bones: each stays on its own; on one bone: that bone; one bound, one not: refused.
func test_join_keeps_bones() -> void:
	var a := _box()
	var b := ECO.copy(_box())
	a["bone"] = "upper.L"
	b["bone"] = "fore.L"
	var r: Dictionary = op("join").run(a, [[b, Transform3D()]])
	check_eq(str(r["error"]), "", "joined")
	var o: Dictionary = r["o"]
	var n := (a["p"] as PackedVector3Array).size()
	check_eq(Array(o.get("bones", [])), ["upper.L", "fore.L"], "both bones")
	check(str(o["bone"]) == "" and o["wb"][0] == 0 and o["wb"][n * 4] == 1 and o["ww"][n * 4] == 1.0, "each piece on its own")
	var w: Dictionary = op("join").run(b, [[o, Transform3D()]])   # (one weighted already, its bones in another order)
	check(str(w["error"]) == "" and w["o"]["bones"][w["o"]["wb"][n * 4]] == "upper.L" and w["o"]["bones"][w["o"]["wb"][n * 8]] == "fore.L", "a weighted one: remapped (%s)" % w["error"])
	b["bone"] = "upper.L"
	r = op("join").run(a, [[b, Transform3D()]])
	check(str(r["o"]["bone"]) == "upper.L" and r["o"].get("wb") == null, "one bone: kept as it is")
	b["bone"] = ""
	check(str(op("join").run(a, [[b, Transform3D()]])["error"]) != "", "one bound, one not: refused")


func test_extrude_one_face_and_a_region() -> void:
	var b := _box()
	b["mats"] = PackedStringArray(["default", "empire.accent"])
	var fm: PackedInt32Array = b["fm"]
	var top := _top_face(b)
	fm[top] = 1
	b["fm"] = fm
	var before := ECO.copy(b)
	var r := run("extrude", b, _sel([], [], [top]), {"depth": 0.5})
	check_eq(r["error"], "", "extrude 1 face: done")
	_quads_ok(r["o"], "extrude 1 face")
	check_eq(ECO.face_count(r["o"]), 6 + 4, "extrude 1 face: +4 side quads")
	check(ECO.is_closed(r["o"]), "extrude 1 face: closed")
	var sides := 0
	for fi in range(6, 10):
		if (r["o"]["fm"] as PackedInt32Array)[fi] == 1:
			sides += 1
	check_eq(sides, 4, "extrude: the sides take the face's material")
	check(b == before, "extrude: the object given is untouched")
	var b4 := _box4()
	var tops := PackedInt32Array()
	for fi in ECO.face_count(b4):
		if K._newell_of(b4, fi).normalized().y > 0.9:
			tops.append(fi)
	check_eq(tops.size(), 4, "the 2 x 2 top")
	var r2 := run("extrude", b4, _sel([], [], tops), {"depth": 0.3})
	_quads_ok(r2["o"], "extrude a 2 x 2 region")
	check_eq(ECO.face_count(r2["o"]), 24 + 8, "extrude 2 x 2: +8 side quads (the region's rim)")
	var r3 := run("extrude", b4, _sel([], [], tops), {"depth": 0.3, "mode": "individual"})
	_quads_ok(r3["o"], "extrude individual")
	check_eq(ECO.face_count(r3["o"]), 24 + 16, "extrude individual: +4 a face")


func test_inset_loopcut_bevel() -> void:
	var b := _box()
	var top := _top_face(b)
	var r := run("inset", b, _sel([], [], [top]), {"width": 0.2})
	_quads_ok(r["o"], "inset")
	check_eq(ECO.face_count(r["o"]), 10, "inset: a ring of 4 round it")
	var b4 := _box4()
	var tops := PackedInt32Array()
	for fi in ECO.face_count(b4):
		if K._newell_of(b4, fi).normalized().y > 0.9:
			tops.append(fi)
	var ri := run("inset", b4, _sel([], [], tops), {"width": 0.1})
	_quads_ok(ri["o"], "region inset")
	check_eq(ECO.face_count(ri["o"]), 24 + 8, "region inset: a ring of 8 round the 2 x 2")
	var e := ECO.side(b, 0, 0)
	var lc := run("loop_cut", b, _sel(), {"edge": e, "cuts": 2})
	_quads_ok(lc["o"], "loop cut")
	check_eq(ECO.face_count(lc["o"]), 6 + 4 * 2, "loop cut x2: each of the ring's 4 quads in 3")
	var bv := run("bevel", b, _sel([], [ECO.ekey(e.x, e.y)]), {"width": 0.2, "segments": 1})
	check_eq(bv["error"], "", "bevel: done")
	_quads_ok(bv["o"], "bevel")
	check(ECO.is_closed(bv["o"]), "bevel: closed")
	var br := run("bevel", b, _sel([], [ECO.ekey(e.x, e.y)]), {"width": 0.2, "segments": 3})
	_quads_ok(br["o"], "round bevel")
	var arcs := 0
	for k in (br["o"]["e"] as Dictionary):
		if int(br["o"]["e"][k]["k"]) == ECO.ARC:
			arcs += 1
	check(arcs >= 4, "round bevel: its strip's edges arcs (%d)" % arcs)


func test_loops_rings_weld_delete_shape() -> void:
	var b4 := _box4()
	# a loop round the box's middle (8 edges): dissolving it joins the quads either side
	var mid_e := Vector2i(-1, -1)
	var p: PackedVector3Array = b4["p"]
	for k: Vector2i in ECO.edges(b4):
		if absf(p[k.x].y) < 1e-4 and absf(p[k.y].y) < 1e-4 and absf(p[k.x].x - p[k.y].x) > 0.5:
			mid_e = k
			break
	check(mid_e.x >= 0, "the middle loop's edge found")
	var dl := run("dissolve_loop", b4, _sel([], [mid_e]))
	check_eq(dl["error"], "", "dissolve loop: done")
	_quads_ok(dl["o"], "dissolve loop")
	check_eq(ECO.face_count(dl["o"]), 24 - 16 + 8, "dissolve loop: the 16 quads either side of its 8 edges made 8")
	var cr := run("collapse_ring", b4, _sel([], [mid_e]))
	_quads_ok(cr["o"], "collapse ring")
	check(ECO.face_count(cr["o"]) < 24, "collapse ring: a ring of quads gone (%d)" % ECO.face_count(cr["o"]))
	# weld: two corners of one face merged - that face and the one across the edge become triangles (no refusal)
	var f: PackedInt32Array = b4["f"]
	var wr := run("weld", b4, _sel([f[0], f[1]]))
	check_eq(wr["error"], "", "weld: two corners of one face merged")
	check_eq(ECO.validate(wr["o"]), "", "weld into triangles: valid")
	check_eq(ECO.ngon_count(wr["o"]), 2, "weld: the two faces on that edge are triangles now")
	check_eq(ECO.face_count(wr["o"]), 22, "weld: the other 22 stay quads")
	var del := run("delete", b4, _sel([], [], [0]))
	_quads_ok(del["o"], "delete a face")
	check_eq(ECO.face_count(del["o"]), 23, "delete: one face gone")
	check(not ECO.is_closed(del["o"]), "delete: an open rim left (neutral: fine)")
	var pos := ECO.copy(b4)
	pos["state"] = ECO.POSITIVE
	check(str(run("delete", pos, _sel([], [], [0]))["error"]).contains("closed"), "delete on a positive object: refused")
	# edge shapes
	var e := ECO.side(b4, 0, 0)
	for sh in ["arc", "curve", "auto", "straight", "sharp", "seam", "cycle"]:
		var r := run("edge_shape", b4, _sel([], [ECO.ekey(e.x, e.y)]), {"shape": sh})
		check_eq(r["error"], "", "edge shape %s: done" % sh)
		_quads_ok(r["o"], "edge shape " + sh)
	var arc := run("edge_shape", b4, _sel([], [ECO.ekey(e.x, e.y)]), {"shape": "arc"})
	check_eq(int(ECO.edge(arc["o"], e.x, e.y)["k"]), ECO.ARC, "edge shape: an arc")
	# every mode (the user, 2026-12-10): a face made sharp - its four sides sharp, and the menu sees the face as sharp;
	# a vertex type on a face - its four corners
	var fs := run("edge_shape", b4, _sel([], [], [0]), {"shape": "sharp", "on": true})
	check_eq(fs["error"], "", "edge shape on a face: done")
	var f0: PackedInt32Array = b4["f"]
	for c in 4:
		check(int(ECO.edge(fs["o"], f0[c], f0[(c + 1) % 4])["s"]) & ECO.SHARP, "sharp face: side %d sharp" % c)
	var U := load(OPS + "op_util.gd")
	check_eq((U.edges_touched(b4, _sel([], [], [0])) as Array).size(), 4, "a face touches its 4 edges")
	var M := load("res://scripts/editor/mesh/ec_menu.gd")
	var all_sharp := true
	for k: Vector2i in U.edges_touched(fs["o"], _sel([], [], [0])):
		all_sharp = all_sharp and bool(M._edge_is(fs["o"], k, "sharp"))
	check(all_sharp, "the menu reads the face as sharp")
	# one state each (smooth / sharp / free): a face's sides set together, the others cleared
	var ES := load(OPS + "element_state.gd")
	for st in ["sharp", "free", "smooth"]:
		var r := run("element_state", b4, _sel([], [], [0]), {"state": st})
		check_eq(r["error"], "", "state %s on a face: done" % st)
		check_eq(ES.state_of(r["o"], _sel([], [], [0])), st, "the face reads %s" % st)
		_quads_ok(r["o"], "state " + st)
	var ev := run("element_state", b4, _sel([f0[0]]), {"state": "sharp"})
	check_eq(ES.state_of(ev["o"], _sel([f0[0]])), "sharp", "a vertex made sharp reads sharp")
	# dissolve: edges - their loop; faces across a whole loop - merged; two faces of a longer loop - one n-gon
	var ds := run("dissolve", b4, _sel([], [mid_e]))
	check_eq(ds["error"], "", "dissolve an edge: done")
	check_eq(ECO.face_count(ds["o"]), 16, "dissolve an edge: its loop gone (24 -> 16)")
	var ef4: Dictionary = ECO.adj(b4)["edge_faces"]
	var pair: PackedInt32Array = ef4[mid_e]
	var d2 := run("dissolve", b4, _sel([], [], [pair[0], pair[1]]))
	check_eq(d2["error"], "", "dissolve two faces of a longer loop: done (the n-gon way)")
	check_eq(ECO.validate(d2["o"]), "", "dissolve two faces: valid")
	check_eq(ECO.all_faces(d2["o"]), 23, "dissolve two faces: one face where there were two")
	check_eq(ECO.ngon_count(d2["o"]), 1, "dissolve two faces: an n-gon (6 sides: the loop runs on past them)")
	var ring: Array = []
	var lp: Dictionary = load(OPS + "op_util.gd").edge_loop(b4, mid_e.x, mid_e.y)
	var lpts: PackedInt32Array = lp["pts"]
	for i in lpts.size():
		for fi in (ef4[ECO.ekey(lpts[i], lpts[(i + 1) % lpts.size()])] as PackedInt32Array):
			if not fi in ring:
				ring.append(fi)
	var dfr := run("dissolve", b4, _sel([], [], PackedInt32Array(ring)))
	check_eq(dfr["error"], "", "dissolve the faces round a whole loop: done")
	check_eq(ECO.face_count(dfr["o"]), 16, "the faces either side merged (24 -> 16)")
	var vs := run("vertex_type", b4, _sel([], [], [0]), {"type": "sharp"})
	check_eq(vs["error"], "", "vertex type on a face: done")
	var fl := run("flip", b4, _sel([], [], [0]))
	_quads_ok(fl["o"], "flip")


func test_bridge_and_grid_fill() -> void:
	# a tube with open ends: grid fill one end; bridge two open rims of equal count
	var t := K.tube("t", Vector3.ZERO, Vector3(0, 2, 0), 0.5, 0.5, 8, {"caps": "open"})
	K._unemit(t)
	_quads_ok(t, "open tube")
	var rims := ECO.rim_edges(t)
	var p: PackedVector3Array = t["p"]
	var bottom: Array = rims.filter(func(k): return p[k.x].y < 0.5)
	var gf := run("grid_fill", t, _sel([], bottom))
	check_eq(gf["error"], "", "grid fill: done")
	_quads_ok(gf["o"], "grid fill")
	var g := K.tube("g", Vector3.ZERO, Vector3(0, 1, 0), 0.5, 0.5, 8, {"caps": "open"})
	K._unemit(g)
	var g2 := K.tube("g2", Vector3(0, 2, 0), Vector3(0, 3, 0), 0.5, 0.5, 8, {"caps": "open"})
	K._unemit(g2)
	var both := K.merge(g, g2)
	var pp: PackedVector3Array = both["p"]
	var inner: Array = ECO.rim_edges(both).filter(func(k): return absf(pp[k.x].y - 1.0) < 1e-3 or absf(pp[k.x].y - 2.0) < 1e-3)
	var br := run("bridge", both, _sel([], inner))
	check_eq(br["error"], "", "bridge: done")
	_quads_ok(br["o"], "bridge")
	check_eq(ECO.face_count(br["o"]), ECO.face_count(both) + 8, "bridge: a band of 8 quads")


func test_refusals() -> void:
	var b := _box()
	check(str(run("extrude", b, _sel())["error"]) != "", "extrude with nothing: refused")
	check(str(run("loop_cut", b, _sel())["error"]) != "", "loop cut with no edge: refused")
	var t := K.tube("t", Vector3.ZERO, Vector3(0, 2, 0), 0.5, 0.5, 8, {"caps": "open"})
	K._unemit(t)
	var bevel_rim := run("bevel", t, _sel([], [ECO.rim_edges(t)[0]]))
	check(str(bevel_rim["error"]).contains("open rim"), "bevel of a rim edge: refused (%s)" % bevel_rim["error"])
	# an odd hole: a grid of 3 x 1 quads deleted... a rim of 3 points isn't possible with quads - make an odd ring by
	# loop cutting one side of an open tube's rim
	var oc := run("loop_cut", t, _sel(), {"edge": ECO.rim_edges(t)[0], "cuts": 1})
	var p: PackedVector3Array = oc["o"]["p"]
	var bottom: Array = ECO.rim_edges(oc["o"]).filter(func(k): return p[k.x].y < 0.5 and p[k.y].y < 0.5)
	if bottom.size() % 2 == 1:
		var gfo := run("grid_fill", oc["o"], _sel([], bottom))
		check_eq(gfo["error"], "", "grid fill of an odd hole: filled with one face")
		check_eq(ECO.validate(gfo["o"]), "", "odd grid fill: valid")
		check_eq(ECO.ngon_count(gfo["o"]), 1, "odd grid fill: one n-gon")
	var g := K.tube("g", Vector3.ZERO, Vector3(0, 1, 0), 0.5, 0.5, 8, {"caps": "open"})
	K._unemit(g)
	var g2 := K.tube("g2", Vector3(0, 2, 0), Vector3(0, 3, 0), 0.5, 0.5, 12, {"caps": "open"})
	K._unemit(g2)
	var both := K.merge(g, g2)
	var pp: PackedVector3Array = both["p"]
	var inner: Array = ECO.rim_edges(both).filter(func(k): return absf(pp[k.x].y - 1.0) < 1e-3 or absf(pp[k.x].y - 2.0) < 1e-3)
	var b812 := run("bridge", both, _sel([], inner))
	check_eq(b812["error"], "", "bridge of 8 to 12: done")
	check_eq(ECO.validate(b812["o"]), "", "bridge 8 to 12: valid")
	check_eq(ECO.all_faces(b812["o"]) - ECO.all_faces(both), 12, "bridge 8 to 12: a band of 12 faces")
	check_eq(ECO.ngon_count(b812["o"]), 4, "bridge 8 to 12: 8 quads and 4 triangles")
	# a pole: the box's corner points are poles of valence 3 - dissolving a loop through one: the n-gon way
	var dlp := run("dissolve_loop", b, _sel([], [ECO.side(b, 0, 0)]))
	check_eq(dlp["error"], "", "dissolve loop through poles: done the n-gon way")
	check_eq(ECO.validate(dlp["o"]), "", "dissolve loop through poles: valid")


## The n-gon ways (2026-12-18): a box with a triangle and a pentagon on it (two corners of a face merged, one more
## corner on a side), then every face op on them - valid, and the corner counts as each op promises.
func test_ngon_ops() -> void:
	var b4 := _box4()
	var f: PackedInt32Array = b4["f"]
	var o: Dictionary = run("weld", b4, _sel([f[0], f[1]]))["o"]
	check_eq(ECO.ngon_count(o), 2, "two triangles to work on")
	var nq := ECO.face_count(o)
	var tri := nq   # (the first n-gon)
	check_eq(ECO.ring(o, tri).size(), 3, "a triangle")
	# extrude a triangle: 3 side quads, the top still a triangle
	var ex := run("extrude", o, _sel([], [], [tri]), {"depth": 0.3})
	check_eq(ex["error"], "", "extrude a triangle: done")
	check_eq(ECO.validate(ex["o"]), "", "extrude a triangle: valid")
	check_eq(ECO.all_faces(ex["o"]), ECO.all_faces(o) + 3, "extrude a triangle: 3 sides")
	check_eq(ECO.ngon_count(ex["o"]), 2, "extrude a triangle: the top a triangle still")
	# inset a triangle: a ring of 3 quads, a smaller triangle
	var ins := run("inset", o, _sel([], [], [tri]), {"width": 0.05})
	check_eq(ins["error"], "", "inset a triangle: done")
	check_eq(ECO.validate(ins["o"]), "", "inset a triangle: valid")
	check_eq(ECO.all_faces(ins["o"]), ECO.all_faces(o) + 3, "inset a triangle: a ring of 3")
	# subdivide a triangle: 3 quads round its middle; the faces beside gain a corner each
	var sd := run("subdivide", o, _sel([], [], [tri]))
	check_eq(sd["error"], "", "subdivide a triangle: done")
	check_eq(ECO.validate(sd["o"]), "", "subdivide a triangle: valid")
	check_eq(ECO.all_faces(sd["o"]), ECO.all_faces(o) + 2, "subdivide a triangle: into 3")
	# flip the whole piece: n-gons turned too (a valid cage - wound alike)
	var fl := run("flip", o, _sel([], [], [tri]))
	check_eq(fl["error"], "", "flip with n-gons: done")
	check_eq(ECO.validate(fl["o"]), "", "flip with n-gons: valid")
	# bevel an edge beside a triangle: a local chamfer
	var tr := ECO.ring(o, tri)
	var be := run("bevel", o, _sel([], [ECO.ekey(tr[0], tr[1])]), {"width": 0.05})
	check_eq(be["error"], "", "bevel beside a triangle: done")
	check_eq(ECO.validate(be["o"]), "", "bevel beside a triangle: valid")
	check(ECO.all_faces(be["o"]) > ECO.all_faces(o), "bevel beside a triangle: a strip added")
	# dissolve one vertex alone (the quad way needs two in a row): its faces merged into one
	var ad := ECO.adj(b4)
	var mid := -1
	for q in (b4["p"] as PackedVector3Array).size():
		if (ad["point_edges"][q] as PackedInt32Array).size() == 4:
			mid = q
			break
	var dv := run("dissolve", b4, _sel([mid]))
	check_eq(dv["error"], "", "dissolve one vertex: done")
	check_eq(ECO.validate(dv["o"]), "", "dissolve one vertex: valid")
	check_eq(ECO.all_faces(dv["o"]), 21, "dissolve one vertex: its 4 faces one")
	# merge three points of one quad: a face of two corners goes, no refusal
	var w3 := run("weld", b4, _sel([f[0], f[1], f[2]]))
	check_eq(w3["error"], "", "merge 3 corners of a face: done")
	check_eq(ECO.validate(w3["o"]), "", "merge 3 corners of a face: valid")


## 500 random ops on random selections: never an invalid cage (since 2026-12-18 any op may make triangles and n-gons
## where its quad way can't be taken - the cage starts again when they pile up).
func test_fuzz_always_valid() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1210
	var names := ["extrude", "inset", "loop_cut", "subdivide", "bevel", "weld", "collapse_ring", "dissolve_loop", "delete",
		"edge_shape", "element_state", "dissolve", "flip", "shape_points", "grid_fill", "bridge", "knife"]
	var o := _box4()
	var done := 0
	var refused := 0
	for i in 500:
		var name: String = names[rng.randi() % names.size()]
		var nf := ECO.face_count(o)
		var np := (o["p"] as PackedVector3Array).size()
		var edges := ECO.edges(o)
		var sel := _sel()
		match rng.randi() % 3:
			0:
				for k in 1 + rng.randi() % 3:
					(sel["f"] as PackedInt32Array).append(rng.randi() % ECO.all_faces(o))
			1:
				for k in 1 + rng.randi() % 2:
					(sel["e"] as Array).append(edges[rng.randi() % edges.size()])
			2:
				for k in 2 + rng.randi() % 3:
					(sel["p"] as PackedInt32Array).append(rng.randi() % np)
		if name == "grid_fill" or name == "bridge":
			sel = _sel([], ECO.rim_edges(o))
		var args := {"depth": rng.randf_range(-0.3, 0.5), "width": rng.randf_range(0.02, 0.2), "cuts": 1 + rng.randi() % 2,
			"segments": 1 + rng.randi() % 3, "shape": ["arc", "curve", "auto", "straight", "sharp", "cycle"][rng.randi() % 6],
			"kind": ["spherize", "flatten"][rng.randi() % 2], "amount": rng.randf()}
		if name == "knife":
			# (a random path: 2-3 points, each a vertex, a point on an edge or inside a face; seen from a random eye or none)
			var path: Array = []
			for k in 2 + rng.randi() % 2:
				match rng.randi() % 3:
					0:
						path.append({"v": rng.randi() % np})
					1:
						path.append({"e": edges[rng.randi() % edges.size()], "t": rng.randf_range(0.1, 0.9)})
					2:
						path.append({"f": rng.randi() % nf, "uv": Vector2(rng.randf_range(0.1, 0.9), rng.randf_range(0.1, 0.9))})
			args["path"] = path
			args["through"] = rng.randi() % 4 == 0
			if rng.randi() % 2 == 0:
				args["eye"] = Vector3(rng.randf_range(-6, 6), rng.randf_range(-6, 6), rng.randf_range(-6, 6))
		var r := run(name, o, sel, args)
		if str(r["error"]) != "":
			refused += 1
			check_eq(r["o"], o, "%d %s refused: the object given back as it was" % [i, name])
			continue
		var nxt: Dictionary = r["o"]
		if ECO.face_count(nxt) == 0:
			continue
		var err := ECO.validate(nxt)
		if err != "" or (nxt["f"] as PackedInt32Array).size() % 4 != 0:
			check(false, "%d %s: an invalid cage (%s)" % [i, name, err])
			return
		o = nxt
		done += 1
		if ECO.face_count(o) > 3000 or ECO.ngon_count(o) > 40:
			o = _box4()   # (kept small: the fuzz is about rules, not size)
	check(done > 100, "fuzz: %d ops done, %d refused" % [done, refused])
