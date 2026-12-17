extends TestCase
## The ECurve mesher (scripts/world/ecurve/ec_mesher.gd), its LODs and the mesh cache (ec_cache.gd) - over cages made
## here by hand (a box, a cylinder of arcs, a ball of arcs), so nothing depends on the kit.

const Mesher := preload("res://scripts/world/ecurve/ec_mesher.gd")
const Cache := preload("res://scripts/world/ecurve/ec_cache.gd")


# --- cages ---------------------------------------------------------------------------------------------------------

## A box: 8 points, 6 quads counter-clockwise from outside; `sharp`: every edge sharp.
static func box(size := Vector3(2, 2, 2), level := 2, sharp := true, at := Vector3.ZERO, mat := "test.a") -> Dictionary:
	var h := size * 0.5
	var p := PackedVector3Array()
	for c in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1),
			Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]:
		p.append(at + c * h)
	var f := PackedInt32Array([0, 3, 2, 1, 4, 5, 6, 7, 0, 1, 5, 4, 3, 7, 6, 2, 0, 4, 7, 3, 1, 2, 6, 5])
	var o := {"id": "box", "name": "Box", "state": 0, "level": level, "smooth": false, "xf": Transform3D(), "p": p,
		"pf": PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0]), "f": f, "fm": PackedInt32Array([0, 0, 0, 0, 0, 0]),
		"mats": PackedStringArray([mat]), "e": {}, "mirror": 0, "bone": "", "part": "", "tags": PackedStringArray(), "gen": ""}
	if sharp:
		for k in Mesher.adjacency(o)["edges"]:
			o["e"][k] = {"k": 0, "c": PackedVector3Array(), "s": Mesher.SHARP}
	return o


## A cylinder round Y: 4 points a ring, the rings' edges quarter arcs (so the caps are one quad each); the rims sharp.
static func cylinder(r := 1.0, h := 2.0, level := 3) -> Dictionary:
	var p := PackedVector3Array()
	for y in [-h * 0.5, h * 0.5]:
		for k in 4:
			var a := k * TAU / 4.0
			p.append(Vector3(cos(a) * r, y, -sin(a) * r))
	var f := PackedInt32Array()
	for k in 4:
		var k1 := (k + 1) % 4
		f.append_array([k, k1, 4 + k1, 4 + k])   # (sides: out)
	f.append_array([4, 5, 6, 7])   # (top, seen from above counter-clockwise)
	f.append_array([0, 3, 2, 1])   # (bottom)
	var pf := PackedByteArray()
	pf.resize(8)
	var o := {"id": "cyl", "name": "Cylinder", "state": 0, "level": level, "p": p, "pf": pf,
		"f": f, "fm": PackedInt32Array([0, 0, 0, 0, 0, 0]), "mats": PackedStringArray(["test.a"]), "e": {}, "mirror": 0}
	for ring in [0, 4]:
		for k in 4:
			var a: int = ring + k
			var b: int = ring + (k + 1) % 4
			var mid := (k + 0.5) * TAU / 4.0
			o["e"][Vector2i(mini(a, b), maxi(a, b))] = {"k": 2, "c": PackedVector3Array([Vector3(cos(mid) * r, p[a].y, -sin(mid) * r)]),
				"s": Mesher.SHARP}
	return o


## A ball: a cube's cage with every edge an arc on its circumscribed sphere (bilinear patches crease at the edges;
## smooth ones don't).
static func ball(level := 3, smooth := false) -> Dictionary:
	var o := box(Vector3(2, 2, 2), level, false)
	var R := sqrt(3.0)
	for k in Mesher.adjacency(o)["edges"]:
		var mid: Vector3 = ((o["p"][k.x] + o["p"][k.y]) * 0.5).normalized() * R
		o["e"][k] = {"k": 2, "c": PackedVector3Array([mid]), "s": 0}
	o["smooth"] = smooth
	return o


# --- helpers -------------------------------------------------------------------------------------------------------

## Open edges of the meshed surfaces (corners welded by exact position).
static func open_edges(res: Dictionary) -> int:
	var ids := {}
	var uses := {}
	for s: Dictionary in res["surfaces"]:
		var a: Array = s["arrays"]
		var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, idx.size(), 3):
			var w := []
			for c in 3:
				var p := vp[idx[t + c]]
				if not ids.has(p):
					ids[p] = ids.size()
				w.append(ids[p])
			for c in 3:
				var e := Vector2i(mini(w[c], w[(c + 1) % 3]), maxi(w[c], w[(c + 1) % 3]))
				uses[e] = int(uses.get(e, 0)) + 1
	var n := 0
	for e in uses:
		if uses[e] != 2:
			n += 1
	return n


## Signed volume of the surfaces (positive: facing out, Godot's clockwise front faces).
static func volume(surfaces: Array) -> float:
	var v := 0.0
	for s: Dictionary in surfaces:
		var a: Array = s["arrays"]
		var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, idx.size(), 3):
			var p0 := vp[idx[t]]
			var p1 := vp[idx[t + 2]]   # (clockwise -> counter-clockwise: positive outward volume)
			var p2 := vp[idx[t + 1]]
			v += p0.dot(p1.cross(p2)) / 6.0
	return v


func test_watertight_every_level() -> void:
	for lv in 5:
		for o in [box(Vector3(2, 1, 3), lv), cylinder(1.0, 2.0, lv), ball(lv), ball(lv, true)]:
			var r := Mesher.mesh_object(o)
			check_eq(r["error"], "", "%s L%d meshes" % [o["id"], lv])
			check_eq(open_edges(r), 0, "%s L%d: no open edges" % [o["id"], lv])
			check_eq(r["open_edges"], 0, "%s L%d: the cage is closed" % [o["id"], lv])


func test_quad_grid_counts() -> void:
	for lv in 5:
		var r := Mesher.mesh_object(box(Vector3(2, 2, 2), lv))
		var n := 1 << lv
		check_eq(r["stats"]["tris"], 6 * n * n * 2, "L%d triangles" % lv)
		check_eq(r["stats"]["verts"], 6 * (n + 1) * (n + 1), "L%d vertices" % lv)


func test_patch_rows_are_edge_samples() -> void:
	var o := cylinder(1.3, 2.0, 3)
	var n := 8
	var r := Mesher.mesh_object(o)
	var vp: PackedVector3Array = r["surfaces"][0]["arrays"][Mesh.ARRAY_VERTEX]
	var fc: PackedInt32Array = o["f"]
	var adj := Mesher.adjacency(o)
	var bad := 0
	var V := (n + 1) * (n + 1)
	for f in fc.size() / 4:
		for s in 4:
			var a := fc[f * 4 + s]
			var b := fc[f * 4 + (s + 1) % 4]
			var e := Vector2i(mini(a, b), maxi(a, b))
			var smp: PackedVector3Array = Mesher.edge_samples(o, e.x, e.y, n, adj)[0]
			for k in n + 1:
				var g := Mesher._grid_at(fc, [f, s], e, k, n)
				if vp[f * V + g] != smp[k]:   # (exactly: the same floats)
					bad += 1
	check_eq(bad, 0, "every face's border rows are its edges' samples, exactly")
	# (and the arc's samples are on the circle)
	var worst := 0.0
	var smp: PackedVector3Array = Mesher.edge_samples(o, 0, 1, 16, adj)[0]
	for p in smp:
		worst = maxf(worst, absf(Vector2(p.x, p.z).length() - 1.3))
	check_lt(worst, 1e-5, "arc samples on the circle")


func test_normals_smooth_and_sharp() -> void:
	# a sharp box: each face flat, its own normal at the corners
	var r := Mesher.mesh_object(box(Vector3(2, 2, 2), 1, true))
	var a: Array = r["surfaces"][0]["arrays"]
	var vn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var worst := 0.0
	for i in vp.size():
		if vp[i] == Vector3(1, 1, 1):
			worst = maxf(worst, minf(minf(absf(vn[i].x), absf(vn[i].y)), absf(vn[i].z)))
	check_lt(worst, 1e-5, "sharp edges: normals split (axis-aligned at the corner)")
	# a box with smooth edges: one normal at a corner, the diagonal
	r = Mesher.mesh_object(box(Vector3(2, 2, 2), 1, false))
	a = r["surfaces"][0]["arrays"]
	vn = a[Mesh.ARRAY_NORMAL]
	vp = a[Mesh.ARRAY_VERTEX]
	var diag := Vector3(1, 1, 1).normalized()
	var off := 0.0
	var count := 0
	for i in vp.size():
		if vp[i] == Vector3(1, 1, 1):
			off = maxf(off, 1.0 - vn[i].dot(diag))
			count += 1
	check_eq(count, 3, "three copies of the corner")
	check_lt(off, 1e-5, "smooth edges: the corner's normals averaged")
	# a corner-flagged point keeps its faces' own normals
	var o := box(Vector3(2, 2, 2), 1, false)
	o["pf"][6] = Mesher.CORNER
	r = Mesher.mesh_object(o)
	vn = r["surfaces"][0]["arrays"][Mesh.ARRAY_NORMAL]
	vp = r["surfaces"][0]["arrays"][Mesh.ARRAY_VERTEX]
	off = 1.0
	for i in vp.size():
		if vp[i] == Vector3(1, 1, 1):
			off = minf(off, 1.0 - vn[i].dot(diag))
	check(off > 0.1, "a corner point: normals not averaged round it")
	# where the material changes, normals split too (edges otherwise smooth)
	o = box(Vector3(2, 2, 2), 1, false)
	o["mats"] = PackedStringArray(["test.a", "test.b"])
	o["fm"] = PackedInt32Array([0, 1, 0, 0, 0, 0])   # (+z face another material)
	r = Mesher.mesh_object(o)
	vn = r["surfaces"][0]["arrays"][Mesh.ARRAY_NORMAL]
	vp = r["surfaces"][0]["arrays"][Mesh.ARRAY_VERTEX]
	var c0: PackedFloat32Array = r["surfaces"][0]["arrays"][Mesh.ARRAY_CUSTOM0]
	var zface := 1.0
	for i in vp.size():
		if vp[i] == Vector3(0, 1, 1) and int(c0[i * 4 + 2]) == 1:
			zface = vn[i].dot(Vector3(0, 0, 1))
	check(zface > 0.999, "material change: the +z face's edge keeps its own normal (%.4f)" % zface)
	# the cylinder's sides: continuous across their (smooth) vertical edges
	r = Mesher.mesh_object(cylinder(1.0, 2.0, 2))
	vn = r["surfaces"][0]["arrays"][Mesh.ARRAY_NORMAL]
	vp = r["surfaces"][0]["arrays"][Mesh.ARRAY_VERTEX]
	worst = 0.0
	for i in vp.size():
		if absf(vp[i].y) < 0.99:   # (off the rims)
			var radial := Vector3(vp[i].x, 0, vp[i].z).normalized()
			worst = maxf(worst, 1.0 - vn[i].dot(radial))
	check_lt(worst, 1e-4, "cylinder sides: radial normals")


func test_faces_point_out() -> void:
	var r := Mesher.mesh_object(box(Vector3(2, 2, 2), 2))
	check(absf(volume(r["surfaces"]) - 8.0) < 1e-4, "a 2 m box holds 8 m3 facing out (%.4f)" % volume(r["surfaces"]))
	# Godot's own box: the same sign
	var bm := BoxMesh.new()
	var arr := bm.get_mesh_arrays()
	check(volume([{"arrays": arr}]) > 0.0, "Godot's BoxMesh has the same winding")
	var mr := Mesher.mesh_object(box(Vector3(2, 2, 2), 1), {"xf": Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)})
	check(volume(mr["surfaces"]) > 7.99, "placed mirrored (a negative scale): still facing out")
	var c := Mesher.mesh_object(cylinder(1.0, 2.0, 4))
	var disc := 32.0 * sin(TAU / 64.0)   # (the caps' 64-gon: its area)
	check(absf(volume(c["surfaces"]) - disc * 2.0) < 1e-3, "cylinder volume %.4f ~ 2 x the 64-gon" % volume(c["surfaces"]))


func test_vertex_data() -> void:
	var o := box(Vector3(2, 4, 2), 1)
	o["fa"] = PackedColorArray([Color.RED, Color.GREEN, Color.BLUE, Color.WHITE, Color.WHITE, Color.WHITE])
	o["bone"] = "upper.L"
	var r := Mesher.mesh_object(o)
	var a: Array = r["surfaces"][0]["arrays"]
	var c0: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var V := 9
	check_eq(col[0], Color.RED, "COLOR = fa")
	check_eq(col[V], Color.GREEN, "COLOR = fa (face 1)")
	check_eq(int(c0[1]), 1, "CUSTOM0.y = the level")
	check_eq(int(c0[V * 4 + 2]), 1, "CUSTOM0.z = the face")
	check_eq(int(c0[0]), Mesher.number_of("test.a"), "CUSTOM0.x = the material number")
	check_eq(uv2[V - 1], Vector2(1, 1), "UV2 0..1")
	# face 0 (-z): side 0 runs p0 -> p3 (4 m), side 3 p1 -> p0 (2 m): UV metres
	check(uv[V - 1].distance_to(Vector2(4, 2)) < 1e-5, "UV in metres along the face (%s)" % uv[V - 1])
	check_eq(r["bones"], PackedStringArray(["upper.L"]), "the rigid bone")
	var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var wo: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	check(bo[0] == 0 and wo[0] == 1.0 and wo[1] == 0.0, "rigid: on its bone at 1")
	# weights blended bilinearly between the corners
	o = box(Vector3(2, 2, 2), 1)
	o["bones"] = PackedStringArray(["a", "b"])
	var wb := PackedInt32Array()
	var ww := PackedFloat32Array()
	for i in 8:
		wb.append_array([0 if (o["p"][i] as Vector3).y < 0 else 1, 0, 0, 0])
		ww.append_array([1.0, 0, 0, 0])
	o["wb"] = wb
	o["ww"] = ww
	r = Mesher.mesh_object(o)
	a = r["surfaces"][0]["arrays"]
	var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	bo = a[Mesh.ARRAY_BONES]
	wo = a[Mesh.ARRAY_WEIGHTS]
	var mid_ok := false
	for i in vp.size():
		if absf(vp[i].y) < 1e-6:
			mid_ok = absf(wo[i * 4] - 0.5) < 1e-5 and absf(wo[i * 4 + 1] - 0.5) < 1e-5
			break
	check(mid_ok, "half way up: half on each bone")


func test_mirror_welds() -> void:
	# half a box (x >= 0), mirrored across x: a closed 2-wide box, the plane's points shared
	var o := box(Vector3(1, 2, 2), 1, true, Vector3(0.5, 0, 0))
	# drop the face on the plane (-x side: face 4) - the mirror closes it
	var f: PackedInt32Array = o["f"]
	var nf := PackedInt32Array()
	for k in 6:
		if k != 4:
			nf.append_array(f.slice(k * 4, k * 4 + 4))
	o["f"] = nf
	o["fm"] = PackedInt32Array([0, 0, 0, 0, 0])
	o["e"] = {}
	o["mirror"] = 1
	var m := Mesher.mirrored(o)
	check_eq((m["p"] as PackedVector3Array).size(), 12, "4 points on the plane shared, 4 mirrored")
	var r := Mesher.mesh_object(o)
	check_eq(r["open_edges"], 0, "mirrored half: closed")
	check_eq(open_edges(r), 0, "mirrored half: watertight")
	check(absf(volume(r["surfaces"]) - 8.0) < 1e-4, "mirrored half: 8 m3 facing out (%.4f)" % volume(r["surfaces"]))


func test_lods_valid() -> void:
	for o in [cylinder(1.0, 2.0, 4), ball(3), box(Vector3(2, 2, 2), 2)]:
		var r := Mesher.mesh_object(o)
		var s: Dictionary = r["surfaces"][0]
		var nv: int = (s["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var lv: int = r["stats"]["level"]
		var lods: Dictionary = s["lods"]
		check_eq(lods.size(), lv, "%s: a LOD a level" % o["id"])
		var keys := lods.keys()
		keys.sort()
		var prev := 0.0
		for q in keys.size():
			var e: float = keys[q]
			check(e > prev, "%s: LOD errors grow" % o["id"])
			prev = e
			var idx: PackedInt32Array = lods[e]
			var cells := 1 << (lv - q - 1)
			check_eq(idx.size(), (o["f"] as PackedInt32Array).size() / 4 * cells * cells * 6, "%s LOD %d: its triangles" % [o["id"], q + 1])
			var bad := 0
			for i in idx:
				if i < 0 or i >= nv:
					bad += 1
			check_eq(bad, 0, "%s LOD %d: indices in range" % [o["id"], q + 1])
		# the LODs are watertight too (every LOD drops the same edge samples on both faces)
		for q in keys.size():
			var r2 := r.duplicate(true)
			r2["surfaces"][0]["arrays"][Mesh.ARRAY_INDEX] = lods[keys[q]]
			check_eq(open_edges(r2), 0, "%s LOD %d watertight" % [o["id"], q + 1])
	# a curved one's first LOD error is real, a flat one's is a hair
	var c := Mesher.mesh_object(cylinder(1.0, 2.0, 4))
	var ck: Array = (c["surfaces"][0]["lods"] as Dictionary).keys()
	ck.sort()
	check(float(ck[0]) > 1e-4 and float(ck[ck.size() - 1]) > 0.05, "cylinder LOD errors measure the bend (%s)" % [ck])
	var m := Mesher.to_mesh(c["surfaces"])
	check_eq(m.get_surface_count(), 1, "to_mesh: one surface")
	check_eq(m.surface_get_name(0), "opaque", "surface named by family")


func test_smooth_tangent_continuous() -> void:
	# normals each face's patch has on its own (before averaging), at shared edge samples: bilinear creases at the
	# ball's edges, smooth ones meet
	var gaps := {}
	for sm in [false, true]:
		var o := ball(3, sm)
		var n := 8
		var V := (n + 1) * (n + 1)
		var oo := o
		var adj := Mesher.adjacency(oo)
		var etab := {}
		for e: Vector2i in adj["edges"]:
			etab[e] = Mesher.edge_samples(oo, e.x, e.y, n, adj)
		var fc: PackedInt32Array = oo["f"]
		var nf := fc.size() / 4
		var pos := PackedVector3Array()
		var du := PackedVector3Array()
		var dv := PackedVector3Array()
		pos.resize(nf * V)
		du.resize(nf * V)
		dv.resize(nf * V)
		var cross := Mesher._cross_table(oo, fc, nf, n, etab, adj) if sm else {}
		for f in nf:
			if sm:
				Mesher._patch_cubic(fc, f, n, etab, cross, pos, du, dv)
			else:
				Mesher._patch(fc, f, n, etab, pos, du, dv)
		var worst := 0.0
		for e: Vector2i in adj["edges"]:
			var users: Array = adj["edges"][e]
			for k in range(1, n):
				var ga: int = users[0][0] * V + Mesher._grid_at(fc, users[0], e, k, n)
				var gb: int = users[1][0] * V + Mesher._grid_at(fc, users[1], e, k, n)
				var na := du[ga].cross(dv[ga]).normalized()
				var nb := du[gb].cross(dv[gb]).normalized()
				worst = maxf(worst, rad_to_deg(na.angle_to(nb)))
		gaps[sm] = worst
		# and the smooth ball is rounder: its middle points near the sphere
		var r := Mesher.mesh_object(o)
		var vp: PackedVector3Array = r["surfaces"][0]["arrays"][Mesh.ARRAY_VERTEX]
		var dev := 0.0
		for p in vp:
			dev = maxf(dev, absf(p.length() - sqrt(3.0)))
		gaps["dev%s" % sm] = dev
		check_eq(open_edges(r), 0, "ball (smooth %s) watertight" % sm)
	check(gaps[false] > 5.0, "bilinear patches crease at the ball's edges (%.2f deg)" % gaps[false])
	check_lt(gaps[true], 1.0, "smooth patches: tangent-continuous across smooth edges (deg)")
	check(gaps["devtrue"] < gaps["devfalse"], "the smooth ball is rounder (%.4f < %.4f)" % [gaps["devtrue"], gaps["devfalse"]])
	# a sharp edge keeps its crease in smooth mode
	var o := ball(2, true)
	for k in o["e"]:
		o["e"][k]["s"] = Mesher.SHARP
	var r := Mesher.mesh_object(o)
	check_eq(open_edges(r), 0, "smooth with sharp edges: watertight")


func test_cache_hits_by_key() -> void:
	Cache.clear(false)
	var o := cylinder(1.0, 2.0, 2)
	var k := Mesher.key(o)
	check_eq(k, Mesher.key(cylinder(1.0, 2.0, 2)), "the same cage: the same key")
	var o2 := cylinder(1.0, 2.0, 2)
	o2["id"] = "other"
	o2["name"] = "Other"
	o2["xf"] = Transform3D(Basis(), Vector3(5, 0, 0))
	check_eq(Mesher.key(o2), k, "id, name and place don't change the key")
	check(Mesher.key(cylinder(1.0, 2.0, 3)) != k, "another level: another key")
	var calls := [0]
	var fn := func() -> Resource:
		calls[0] += 1
		return Mesher.to_mesh(Mesher.mesh_object(o)["surfaces"])
	var m1 := Cache.get_or_build(k, fn)
	var m2 := Cache.get_or_build(k, fn)
	check_eq(calls[0], 1, "built once")
	check(m1 == m2 and m1 != null, "the memory hit is the same mesh")
	check(FileAccess.file_exists(Cache.path_user(k)), "written to the user cache")
	Cache.clear(true)
	var m3 := Cache.get_or_build(k, fn)
	check_eq(calls[0], 1, "after memory's cleared: read from disk, not built")
	check_eq(int(Cache.hits["user"]), 1, "a user-cache hit")
	check(m3 is ArrayMesh and (m3 as ArrayMesh).get_surface_count() == 1, "the disk copy is the mesh")
	check_eq((m3 as ArrayMesh).surface_get_name(0), "opaque", "the disk copy keeps its surface's family")
	# paused: pause() with nothing running returns at once
	check(Cache.pause(100), "paused with nothing building")
	Cache.resume()
	Cache.clear(false)


func test_bench() -> void:
	# a ship-sized cage set (design §6): a skin of 384 faces at L2 (a loft: 24 round x 16 along), wings 96 at L2,
	# nacelles 384 at L1, ~1.5k greeble faces at L0 (250 boxes)
	var objs := []
	objs.append(_loft("skin", 24, 16, 2))
	objs.append(_loft("wings", 8, 12, 2))
	objs.append(_loft("nacelles", 16, 24, 1))
	for i in 250:
		var b := box(Vector3(0.2, 0.1, 0.3), 0, true, Vector3(i % 10, 2, i / 10) * 0.4)
		b["id"] = "g%d" % i
		objs.append(b)
	var t0 := Time.get_ticks_usec()
	var verts := 0
	var tris := 0
	var faces := 0
	var per := {}
	for o in objs:
		var r := Mesher.mesh_object(o)
		verts += int(r["stats"]["verts"])
		tris += int(r["stats"]["tris"])
		faces += int(r["stats"]["faces"])
		var g := str(o["id"]) if not str(o["id"]).begins_with("g") else "greebles"
		per[g] = int(per.get(g, 0)) + int(r["stats"]["us"])
	var cpu := Time.get_ticks_usec() - t0
	var ecm := {"format": "ecm", "v": 2, "name": "bench", "layers": [{"id": "body", "name": "Body", "visible": true,
		"xf": Transform3D(), "objects": objs}]}
	var t1 := Time.get_ticks_usec()
	var mm := Mesher.mesh_model(ecm)
	var wall := Time.get_ticks_usec() - t1
	var t2 := Time.get_ticks_usec()
	var mesh := Mesher.to_mesh(mm["merged"]["surfaces"])
	var upload := Time.get_ticks_usec() - t2
	var t3 := Time.get_ticks_usec()
	var path := OS.get_user_data_dir() + "/bench_ec.res"
	ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	var save := Time.get_ticks_usec() - t3
	var t4 := Time.get_ticks_usec()
	var back := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var read := Time.get_ticks_usec() - t4
	# the smooth version of the skin
	var sk: Dictionary = objs[0].duplicate()
	sk["smooth"] = true
	var t5 := Time.get_ticks_usec()
	Mesher.mesh_object(sk)
	var smooth_us := Time.get_ticks_usec() - t5
	print("ec_mesher bench: %d faces -> %d verts, %d tris; one thread %.1f ms (%.2f us/vert) %s; mesh_model on the pool %.1f ms; to_mesh %.1f ms; save %.1f ms; read %.1f ms (%d B); smooth skin %.1f ms vs %.1f" % [
		faces, verts, tris, cpu / 1000.0, float(cpu) / verts, per, wall / 1000.0, upload / 1000.0, save / 1000.0,
		read / 1000.0, FileAccess.get_file_as_bytes(path).size(), smooth_us / 1000.0, per["skin"] / 1000.0])
	check(back is ArrayMesh, "the bench mesh reads back")
	check_lt(float(cpu) / verts, 40.0, "under 40 us a vertex on one thread")


## A closed tube: `round` points a ring, `rings` rings, quad ends (round/2 x 2 grid caps) - a loft as a ship's skin is.
static func _loft(id: String, round: int, rings: int, level: int) -> Dictionary:
	var p := PackedVector3Array()
	for j in rings:
		var z := float(j) / (rings - 1) * 8.0
		var r := 1.0 + 0.5 * sin(PI * float(j) / (rings - 1))
		for k in round:
			var a := k * TAU / round
			p.append(Vector3(cos(a) * r, sin(a) * r * 0.7, z))
	var f := PackedInt32Array()
	for j in rings - 1:
		for k in round:
			var k1 := (k + 1) % round
			f.append_array([j * round + k, j * round + k1, (j + 1) * round + k1, (j + 1) * round + k])
	# ends: fans of quads round a middle point would be poles; a strip of quads across instead (round even)
	for end in [0, rings - 1]:
		var b: int = end * round
		var h := round / 2
		for k in range(0, h - 1):
			var q := [b + k, b + k + 1, b + round - k - 2, b + round - k - 1]
			if (k + 1) % round == 0:
				continue
			if end == 0:
				f.append_array([q[0], q[3], q[2], q[1]])
			else:
				f.append_array(q)
	var nf := f.size() / 4
	var fm := PackedInt32Array()
	fm.resize(nf)
	var pf := PackedByteArray()
	pf.resize(p.size())
	return {"id": id, "name": id, "state": 0, "level": level, "p": p, "pf": pf, "f": f, "fm": fm,
		"mats": PackedStringArray(["test.a"]), "e": {}, "mirror": 0}


func test_build_entry() -> void:
	var ECB: GDScript = load("res://scripts/world/ecurve/ec_build.gd")
	Cache.clear(false)
	var look := func(seed: int, _params: Dictionary) -> Dictionary:
		var b := box(Vector3(2, 1, 3), 2)
		var c := cylinder(0.5, 1.0, 2)
		c["id"] = "body/cyl"
		c["xf"] = Transform3D(Basis(), Vector3(0, 1 + seed, 0))
		var g := box(Vector3(1, 1, 1), 1, true, Vector3.ZERO, "glass.test")
		g["id"] = "body/glass"
		g["tags"] = PackedStringArray(["glass"])
		g["xf"] = Transform3D(Basis(), Vector3(0, 3, 0))
		var arm := box(Vector3(0.3, 0.3, 2), 1)
		arm["id"] = "arm/beam"
		return {"model": {"format": "ecm", "v": 2, "name": "probe", "layers": [
			{"id": "body", "name": "Body", "visible": true, "xf": Transform3D(), "part": "", "pivot": {}, "objects": [b, c, g]},
			{"id": "part:arm", "name": "Arm", "visible": true, "xf": Transform3D(Basis(), Vector3(1, 0.5, 0)), "part": "arm",
				"pivot": {}, "objects": [arm]}], "guides": [], "rig": {}}, "size": 3.0}
	var r: Dictionary = ECB.run(look, 0, {}, {})
	check(not r.has("error"), "built (%s)" % r.get("error", ""))
	if r.has("error"):
		return
	var body: ArrayMesh = r["body"]
	check(body != null and body.get_surface_count() == 2, "the body: an opaque and a glass surface")
	if body != null and body.get_surface_count() == 2:
		check_eq([body.surface_get_name(0), body.surface_get_name(1)], ["opaque", "glass"], "surfaces named by family")
		var vp: PackedVector3Array = body.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var top := -INF
		for p in vp:
			top = maxf(top, p.y)
		check(absf(top - 1.5) < 1e-4, "objects placed by their xf in the layer (top %.4f)" % top)
	check_eq((r["parts"] as Array).size(), 1, "one moving part")
	check_eq(r["parts"][0]["part"], "arm", "the arm's layer")
	check_eq(r["extras"], {"size": 3.0}, "the look's extras passed on")
	check_eq(int(r["stats"]["built"]), 2, "two meshes built")
	var again: Dictionary = ECB.run(look, 0, {}, {})
	check_eq(int(again["stats"]["cached"]), 2, "the same model again: both from the cache")
	check(again["body"] == body, "the very same mesh shared")
	var other: Dictionary = ECB.run(look, 1, {}, {})
	check(other["body"] != body and other["parts"][0]["mesh"] == r["parts"][0]["mesh"],
		"another seed moves the cylinder: a new body, the same arm")
	# the async path: a worker job, then nodes a piece a frame
	Cache.clear(true)
	var job: Dictionary = ECB.build(look, 2, {}, {})
	await ECB.wait(job, tree)
	check_eq(job["state"], "done", "the job finished (%s)" % job["error"])
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var node: Node3D = await ECB.nodes(job, holder, {"material": func(_f, _l): return null})
	check(node != null and node.get_node_or_null("Body") is MeshInstance3D, "a Body node")
	var arm_node := node.get_node_or_null("arm") if node else null
	check(arm_node != null and arm_node.get_meta("ec_layer", "") == "part:arm", "the part's pivot node, with its layer id")
	check(arm_node != null and arm_node.position == Vector3(1, 0.5, 0), "placed by its layer's xf")
	check(node != null and not node.has_meta("ec_model"), "the game keeps meshes, not the ECurve model (the user, 2026-12-17)")
	holder.queue_free()
	# a look that isn't an ECurve one
	var bad: Dictionary = ECB.run(func(_s, _p): return {"surfaces": []}, 0, {}, {})
	check(str(bad.get("error", "")).contains("not an ECurve look"), "an old look refused")
	Cache.clear(false)
