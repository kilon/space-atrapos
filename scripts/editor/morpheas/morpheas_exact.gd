extends RefCounted
## A look that gives meshes (not an ECurve model) opened in Morpheas as ECurve objects all the same - an exact
## conversion (the user, 2026-12-10: "every ecurve edge to correspond to the edges of the geometry ... close conversion
## that does not allow details undefined by ecurves edges, faces or vertices"): every point of the mesh an ECurve point
## (welded at 0.1 mm), every side an edge, two triangles in a row sharing a side one quad (their diagonal the only side
## gone), a lone triangle three quads round its middle; level 0 - the mesh is the cage, exactly as the look drew it.
## town_ec.gd's recorder (record / cages, `exact`: no fan re-gridded). An object a surface (its part's layer); terrain-
## sized meshes (over MAX_TRIS) left a reference. Any thread. No class_name: loaded by path.

const TOWN_EC := "res://scripts/world/life/town_ec.gd"
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const MAX_TRIS := 400000


## `res` - an adapter's {surfaces} or {node} - as an ECM ({} when there's nothing, or too much, to convert).
static func model_of(res: Dictionary, name := "look") -> Dictionary:
	var entries: Array = []   # [arrays (indexed, placed), layer id, layer name, part]
	if res.get("surfaces") is Array:
		for sf in res["surfaces"]:
			if not sf is Dictionary:
				continue
			var sc: Variant = sf.get("scale", 1.0)
			var xf := Transform3D(Basis.from_scale(sc if sc is Vector3 else Vector3.ONE * float(sc)), Vector3.ZERO)
			if sf.get("xform") is Transform3D:   # (as MorpheasParts places it: its xform, then its scale)
				xf = (sf["xform"] as Transform3D) * xf
			var lists: Array = []
			if sf.get("arrays") is Array:
				lists.append(sf["arrays"])
			elif sf.get("mesh") is Mesh:
				var m: Mesh = sf["mesh"]
				for i in m.get_surface_count():
					if not m is ArrayMesh or (m as ArrayMesh).surface_get_primitive_type(i) == Mesh.PRIMITIVE_TRIANGLES:
						lists.append(m.surface_get_arrays(i))
			var nm := str(sf.get("name", "Surface"))
			var part := str(sf.get("part", ""))
			for a in lists:
				entries.append([a, xf, part if part != "" else nm.to_snake_case(), nm, part])
	if entries.is_empty() and res.get("node") is Node:
		var root: Node = res["node"]
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = (mi as MeshInstance3D).mesh
			if m == null:
				continue
			var xf := Transform3D.IDENTITY
			var q: Node = mi
			while q != null and q != root:
				if q is Node3D:
					xf = (q as Node3D).transform * xf
				q = q.get_parent()
			for i in m.get_surface_count():
				if not m is ArrayMesh or (m as ArrayMesh).surface_get_primitive_type(i) == Mesh.PRIMITIVE_TRIANGLES:
					var nm := str(mi.name) + ("" if m.get_surface_count() == 1 else " %d" % (i + 1))
					entries.append([m.surface_get_arrays(i), xf, str(mi.name).to_snake_case(), nm, ""])
	var tris := 0
	for e: Array in entries:
		var a: Array = e[0]
		var n: int = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		tris += n / 3
	if entries.is_empty() or tris == 0 or tris > MAX_TRIS:
		return {}
	var TE: GDScript = load(TOWN_EC)
	var layers: Array = []
	var at := {}
	var ids := {}
	for e: Array in entries:
		var a := placed(e[0], e[1])
		if (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			continue
		var lid := str(e[2]) if str(e[2]) != "" else "body"
		var oid := "%s/%s" % [lid, str(e[3]).to_snake_case()]
		var k := 2
		while ids.has(oid):
			oid = "%s/%s.%d" % [lid, str(e[3]).to_snake_case(), k]
			k += 1
		ids[oid] = true
		var pr := paired(a)   # (the triangles in pairs that make the best quads - one after the other, for record)
		var r: Dictionary = TE.record(a, pr[0], oid, {"exact": true, "level": 0, "weld": pr[1], "mat_of": func(_c: Color) -> String: return "default"})
		if not at.has(lid):
			at[lid] = layers.size()
			layers.append(ECM.layer(lid, str(e[3]) if str(e[4]) == "" else str(e[3]), [], {"part": str(e[4])}))
		var j := 0
		for o: Dictionary in r["objects"]:
			o["name"] = str(e[3]) if j == 0 else "%s (painted)" % str(e[3])
			j += 1
			(layers[at[lid]]["objects"] as Array).append(o)
	if layers.is_empty():
		return {}
	return ECM.make(name, layers)


## Arrays `a` placed by `xf`, indexed (a mesh without an index: its points welded - so two triangles' shared sides are
## found), only what record reads.
static func placed(a: Array, xf: Transform3D) -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var V: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var N: PackedVector3Array = (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate() if a[Mesh.ARRAY_NORMAL] is PackedVector3Array and (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() == V.size() else PackedVector3Array()
	if xf != Transform3D.IDENTITY:
		var nb := xf.basis.inverse().transposed()
		for i in V.size():
			V[i] = xf * V[i]
		for i in N.size():
			N[i] = (nb * N[i]).normalized()
	var I := PackedInt32Array()
	if a[Mesh.ARRAY_INDEX] is PackedInt32Array and not (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		I = a[Mesh.ARRAY_INDEX]
	else:
		var weld := {}
		for i in V.size() - V.size() % 3:
			var key := Vector3i((V[i] * 1e4).round())
			if not weld.has(key):
				weld[key] = i
			I.append(int(weld[key]))
	out[Mesh.ARRAY_VERTEX] = V
	out[Mesh.ARRAY_NORMAL] = N if not N.is_empty() else null
	out[Mesh.ARRAY_COLOR] = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] is PackedColorArray and (a[Mesh.ARRAY_COLOR] as PackedColorArray).size() == V.size() else null
	out[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] is PackedVector2Array and (a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() == V.size() else null
	out[Mesh.ARRAY_INDEX] = I
	return out


## Every channel of `a` kept, its points, normals and tangents placed by `xf` (a source surface drawn where its converted
## object stands - morpheas_ecm.gd adopt).
static func placed_full(a: Array, xf: Transform3D) -> Array:
	var out := a.duplicate()
	if xf == Transform3D.IDENTITY:
		return out
	var V: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	for i in V.size():
		V[i] = xf * V[i]
	out[Mesh.ARRAY_VERTEX] = V
	var nb := xf.basis.inverse().transposed()
	if a[Mesh.ARRAY_NORMAL] is PackedVector3Array:
		var N: PackedVector3Array = (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
		for i in N.size():
			N[i] = (nb * N[i]).normalized()
		out[Mesh.ARRAY_NORMAL] = N
	if a[Mesh.ARRAY_TANGENT] is PackedFloat32Array:
		var T: PackedFloat32Array = (a[Mesh.ARRAY_TANGENT] as PackedFloat32Array).duplicate()
		for i in T.size() / 4:
			var t := (xf.basis * Vector3(T[i * 4], T[i * 4 + 1], T[i * 4 + 2])).normalized()
			T[i * 4] = t.x
			T[i * 4 + 1] = t.y
			T[i * 4 + 2] = t.z
		out[Mesh.ARRAY_TANGENT] = T
	return out


## The format flags surface `si` of `m` needs again when its arrays are added (its custom channels' formats, 8 weights).
static func keep_format(m: Mesh, si: int) -> int:
	if not m is ArrayMesh:
		return 0
	var keep := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	for k in 4:
		keep |= Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + k * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	return (m as ArrayMesh).surface_get_format(si) & keep



# --- Economise: faceted runs made a few smooth points --------------------------------------------------------------

## Turning past this (degrees) at a point of a run: a real corner - kept.
const CORNER_DEG := 25.0
## How far a dropped point may lie from its run's new curve: this (m), or this share of the object's size - the larger.
const TOL_M := 0.0005
const TOL_SIZE := 0.005   # (the user: "enough definition to represent the original procedural mesh" - the same at a glance)
## The level an economised object meshes at (its curved edges drawn smooth).
const SMOOTH_LEVEL := 2


## (the user, 2026-12-10: "too many edges ... every vertex appears to be sharp when it could have been smooth") Object `o`
## (quads, level 0 - record's) with its faceted runs made fewer smooth points: whole vertex loops dissolved across the
## quad grid - closed, or ending on the object's rim; every loop point of valence 4 (3 at a rim end), one material either
## side, no crease or corner at it - where every dropped point lies within the tolerance of the Bezier edge that replaces
## its run (the edge's handles along the original run's tangent at each kept end: tangent-continuous through it). Kept
## points stay as they are (smooth unless a crease's); the object meshes at SMOOTH_LEVEL. In place.
## -> {points_before, points, faces_before, faces, loops, max_dev, tol}.
static func economise(o: Dictionary, opts := {}) -> Dictionary:
	var P: PackedVector3Array = o["p"]
	var F: PackedInt32Array = o["f"]
	var st := {"points_before": P.size(), "faces_before": F.size() / 4, "loops": 0, "max_dev": 0.0, "tol": 0.0}
	if F.size() < 16:
		st.merge({"points": P.size(), "faces": F.size() / 4})
		return st
	var box := AABB(P[0], Vector3.ZERO)
	for q in P:
		box = box.expand(q)
	var tol := maxf(float(opts.get("tol_m", TOL_M)), box.size.length() * float(opts.get("tol_size", TOL_SIZE)))
	st["tol"] = tol
	var cos_corner := cos(deg_to_rad(float(opts.get("corner_deg", CORNER_DEG))))
	var E: Dictionary = o["e"]
	var pf: PackedByteArray = o.get("pf", PackedByteArray())
	var fm: PackedInt32Array = o.get("fm", PackedInt32Array())
	var nat: Variant = null if bool(opts.get("plain", false)) else (load("res://scripts/core/native.gd") as GDScript).call("make", &"AtrCage")
	if nat != null and _economise_native(nat, o, st, tol, cos_corner):
		return st
	var alive := PackedByteArray()
	alive.resize(F.size() / 4)
	alive.fill(1)
	# the original runs: at a point of valence 4, the point across from each neighbour
	var vf := _vfaces(F, alive, P.size())
	var opp := {}
	for v in P.size():
		var ns := _nbrs(F, vf[v], v)
		if ns.size() != 4:
			continue
		for n in ns:
			var x := _across(F, vf[v], v, n)
			if x >= 0:
				opp[Vector2i(v, n)] = x
	var runs := {}   # ekey -> [original points dropped along it, from its smaller end]
	var add_f := []   # [a, b, c, d, from face A, from face B] - the merged faces (applied at the end of each pass)
	var passes := 0
	var changed := true
	while changed and passes < 8:
		changed = false
		passes += 1
		vf = _vfaces(F, alive, P.size())
		var used := {}
		var tried := {}
		var nf := F.size() / 4
		for fi in nf:
			if alive[fi] == 0:
				continue
			for s in 4:
				var a := F[fi * 4 + s]
				var b := F[fi * 4 + (s + 1) % 4]
				if tried.has(ECO.ekey(a, b)):
					continue
				var loop := _trace(F, vf, a, b, tried)
				if loop.is_empty():
					continue
				var plan := _plan(F, vf, loop, used, E, runs, fm, pf)
				if plan.is_empty():
					continue
				var ok := true
				var worst := 0.0
				var curves := []
				for r: Array in plan["rails"]:   # [up, v, down]
					var d0 := (P[r[1]] - P[r[0]]).normalized()
					var d1 := (P[r[2]] - P[r[1]]).normalized()
					if d0.dot(d1) < cos_corner:
						ok = false
						break
					var seq: Array = _seq(runs, r[0], r[1]) + [r[1]] + _seq(runs, r[1], r[2])
					var t0 := _tangent(P, opp, r[0], seq[0], true)
					var t3 := _tangent(P, opp, r[2], seq[seq.size() - 1], false)
					var L := P[r[0]].distance_to(P[r[2]])
					var c1 := P[r[0]] + t0 * L / 3.0
					var c2 := P[r[2]] - t3 * L / 3.0
					var dev := 0.0
					for q in seq:
						dev = maxf(dev, _bez_dist(P[r[0]], c1, c2, P[r[2]], P[q]))
					if dev > tol:
						ok = false
						break
					worst = maxf(worst, dev)
					curves.append([r, seq, c1, c2])
				if not ok:
					continue
				for q: Array in plan["faces"]:   # [a1, a0, b0, b1, A, B]
					alive[q[4]] = 0
					alive[q[5]] = 0
					add_f.append(q)
				for k in plan["gone"]:
					E.erase(k)
					runs.erase(k)
				for c: Array in curves:
					var r: Array = c[0]
					E.erase(ECO.ekey(r[0], r[1]))
					E.erase(ECO.ekey(r[1], r[2]))
					runs.erase(ECO.ekey(r[0], r[1]))
					runs.erase(ECO.ekey(r[1], r[2]))
					ECO.set_edge(o, r[0], r[2], ECO.BEZIER, PackedVector3Array([c[2], c[3]]))
					var sq: Array = c[1]
					runs[ECO.ekey(r[0], r[2])] = sq if r[0] < r[2] else _reversed(sq)
				for v in loop:
					used[v] = true
				for q: Array in plan["faces"]:
					for i in 4:
						used[q[i]] = true
				st["loops"] = int(st["loops"]) + 1
				st["max_dev"] = maxf(float(st["max_dev"]), worst)
				changed = true
		# the merged faces in (each pass: new faces join the grid the next one walks)
		for q: Array in add_f:
			F.append_array(PackedInt32Array([q[0], q[1], q[2], q[3]]))
			alive.append(1)
			if not fm.is_empty():
				fm.append(fm[q[4]])
			if o.get("fa") is PackedColorArray:
				var fa: PackedColorArray = o["fa"]
				fa.append(fa[q[4]])
				o["fa"] = fa
			if o.get("fuv") is PackedFloat32Array:
				var fu: PackedFloat32Array = o["fuv"]
				fu.append_array(_corner_uvs(F, fu, q))
				o["fuv"] = fu
		add_f = []
	if int(st["loops"]) == 0:
		st.merge({"points": P.size(), "faces": F.size() / 4})
		return st
	o["f"] = F
	o["fm"] = fm
	_compact(o, alive)
	o["level"] = SMOOTH_LEVEL
	st["points"] = (o["p"] as PackedVector3Array).size()
	st["faces"] = (o["f"] as PackedInt32Array).size() / 4
	return st


## The same by the native library (native/src/cage.cpp: everything below, step for step - change both;
## tests/test_native_cage.gd): what it merged and the edges it bent put into `o`. False: the scripts must.
static func _economise_native(nat: RefCounted, o: Dictionary, st: Dictionary, tol: float, cos_corner: float) -> bool:
	var E: Dictionary = o["e"]
	var ek := PackedInt32Array()
	var es := PackedInt32Array()
	for k: Vector2i in E:
		ek.append(k.x)
		ek.append(k.y)
		es.append(int((E[k] as Dictionary).get("s", 0)))
	var F: PackedInt32Array = o["f"]
	var fm: PackedInt32Array = o.get("fm", PackedInt32Array())
	var r: Array = nat.economise([o["p"], F, fm, o.get("pf", PackedByteArray()), ek, es, tol, cos_corner])
	if r.is_empty():
		return false
	st["loops"] = int((r[4] as PackedFloat64Array)[0])
	st["max_dev"] = float((r[4] as PackedFloat64Array)[1])
	if int(st["loops"]) == 0:
		st.merge({"points": (o["p"] as PackedVector3Array).size(), "faces": F.size() / 4})
		return true
	var log: PackedInt32Array = r[2]
	var ctrl: PackedVector3Array = r[3]
	var at := 0
	for i in range(0, log.size(), 3):
		if log[i] == 0:
			E.erase(ECO.ekey(log[i + 1], log[i + 2]))
		else:
			ECO.set_edge(o, log[i + 1], log[i + 2], ECO.BEZIER, ctrl.slice(at, at + 2))
			at += 2
	var add: PackedInt32Array = r[1]
	var fa: Variant = o.get("fa")
	var fu: Variant = o.get("fuv")
	for i in range(0, add.size(), 6):
		F.append_array(add.slice(i, i + 4))
		if not fm.is_empty():
			fm.append(fm[add[i + 4]])
		if fa is PackedColorArray:
			fa.append(fa[add[i + 4]])
		if fu is PackedFloat32Array:
			fu.append_array(_corner_uvs(F, fu, Array(add.slice(i, i + 6))))
	if fa is PackedColorArray:
		o["fa"] = fa
	if fu is PackedFloat32Array:
		o["fuv"] = fu
	o["f"] = F
	o["fm"] = fm
	_compact(o, r[0])
	o["level"] = SMOOTH_LEVEL
	st["points"] = (o["p"] as PackedVector3Array).size()
	st["faces"] = (o["f"] as PackedInt32Array).size() / 4
	return true


static func _vfaces(F: PackedInt32Array, alive: PackedByteArray, n: int) -> Array:
	var vf: Array = []
	vf.resize(n)
	for i in n:
		vf[i] = PackedInt32Array()
	for fi in F.size() / 4:
		if alive[fi] == 0:
			continue
		for s in 4:
			var v := F[fi * 4 + s]
			var l: PackedInt32Array = vf[v]
			l.append(fi)
			vf[v] = l
	return vf


## Point v's neighbours over the faces `fs`.
static func _nbrs(F: PackedInt32Array, fs: PackedInt32Array, v: int) -> Array:
	var out: Array = []
	for fi in fs:
		for s in 4:
			if F[fi * 4 + s] == v:
				for n in [F[fi * 4 + (s + 1) % 4], F[fi * 4 + (s + 3) % 4]]:
					if not n in out:
						out.append(n)
	return out


## The neighbour of v across from n (the one sharing no face with v-n), -1 if there isn't exactly one.
static func _across(F: PackedInt32Array, fs: PackedInt32Array, v: int, n: int) -> int:
	var near := {}
	for fi in fs:
		var has_n := false
		for s in 4:
			has_n = has_n or F[fi * 4 + s] == n
		if has_n:
			for x in _nbrs(F, PackedInt32Array([fi]), v):
				near[x] = true
	var out := -1
	for x in _nbrs(F, fs, v):
		if not near.has(x):
			if out >= 0:
				return -1
			out = x
	return out


static func _faces_with(F: PackedInt32Array, fs: PackedInt32Array, a: int, b: int) -> Array:
	var out: Array = []
	for fi in fs:
		var has_b := false
		for s in 4:
			has_b = has_b or F[fi * 4 + s] == b
		if has_b:
			out.append(fi)
	return out


## The vertex loop through edge a-b: closed, or ending at rim points of valence 3; every inner point valence 4 and every
## loop edge between two faces. Its points in order ([] when it isn't one).
static func _trace(F: PackedInt32Array, vf: Array, a: int, b: int, tried: Dictionary) -> PackedInt32Array:
	tried[ECO.ekey(a, b)] = true
	if _faces_with(F, vf[a], a, b).size() != 2:
		return PackedInt32Array()
	var fwd := [a, b]
	var ends := [false, false]
	for dir in 2:
		var line: Array = fwd if dir == 0 else [b, a]
		while true:
			var cur: int = line[line.size() - 1]
			var prev: int = line[line.size() - 2]
			var ns := _nbrs(F, vf[cur], cur)
			if ns.size() == 3:   # (a rim end: its two other edges each on one face)
				var rim := true
				for n in ns:
					if n != prev and _faces_with(F, vf[cur], cur, n).size() != 1:
						rim = false
				if not rim:
					return PackedInt32Array()
				ends[dir] = true
				break
			if ns.size() != 4:
				return PackedInt32Array()
			var nxt := _across(F, vf[cur], cur, prev)
			if nxt < 0:
				return PackedInt32Array()
			if dir == 0 and nxt == a:
				return PackedInt32Array(fwd)   # (closed)
			if nxt in line or (dir == 1 and nxt in fwd):
				return PackedInt32Array()
			if _faces_with(F, vf[cur], cur, nxt).size() != 2:
				return PackedInt32Array()
			tried[ECO.ekey(cur, nxt)] = true
			line.append(nxt)
			if line.size() > 4096:
				return PackedInt32Array()
		if dir == 1:
			line.reverse()
			line.pop_back()
			line.pop_back()
			fwd = line + fwd
	if not (ends[0] and ends[1]):
		return PackedInt32Array()
	var out := PackedInt32Array(fwd)
	out.append(-1)   # (open: marked by a trailing -1)
	return out


## How loop `loop` dissolves: {faces: [[a1, a0, b0, b1, A, B]...] the merged quads, rails: [[up, v, down]...], gone: the
## loop's edge keys} - {} when it can't (a crease, a corner flag, two materials, a curved loop edge, a face or point used
## this pass, a face that wouldn't be a quad, the sides not consistent).
static func _plan(F: PackedInt32Array, vf: Array, loop: PackedInt32Array, used: Dictionary, E: Dictionary, runs: Dictionary,
		fm: PackedInt32Array, pf: PackedByteArray) -> Dictionary:
	var closed := loop[loop.size() - 1] != -1
	var pts: Array = Array(loop)
	if not closed:
		pts.pop_back()
	var n := pts.size()
	if n < 2:
		return {}
	var faces: Array = []
	var gone: Array = []
	var ups := {}
	var downs := {}
	var m := n if closed else n - 1
	for i in m:
		var v: int = pts[i]
		var w: int = pts[(i + 1) % n]
		var k := ECO.ekey(v, w)
		if runs.has(k) or E.has(k):   # (a curved or creased loop edge: its shape would go)
			return {}
		gone.append(k)
		var fs := _faces_with(F, vf[v], v, w)
		if fs.size() != 2:
			return {}
		var A := -1
		var B := -1
		for fi in fs:
			for s in 4:
				if F[fi * 4 + s] == v and F[fi * 4 + (s + 1) % 4] == w:
					A = fi
				if F[fi * 4 + s] == w and F[fi * 4 + (s + 1) % 4] == v:
					B = fi
		if A < 0 or B < 0 or used.has(-1 - A) or used.has(-1 - B):
			return {}
		if not fm.is_empty() and fm[A] != fm[B]:
			return {}
		var iv := _at(F, A, v)
		var iw := _at(F, A, w)
		var a1 := F[A * 4 + (iw + 1) % 4]
		var a0 := F[A * 4 + (iv + 3) % 4]
		var jv := _at(F, B, v)
		var jw := _at(F, B, w)
		var b0 := F[B * 4 + (jv + 1) % 4]
		var b1 := F[B * 4 + (jw + 3) % 4]
		if a0 == b0 or a1 == b1 or a0 == a1 or b0 == b1 or a0 in pts or a1 in pts or b0 in pts or b1 in pts:
			return {}
		for x in [a0, a1, b0, b1]:
			if used.has(x):
				return {}
		if (ups.has(v) and ups[v] != a0) or (downs.has(v) and downs[v] != b0) or (ups.has(w) and ups[w] != a1) or (downs.has(w) and downs[w] != b1):
			return {}
		ups[v] = a0
		downs[v] = b0
		ups[w] = a1
		downs[w] = b1
		faces.append([a1, a0, b0, b1, A, B])
	var rails: Array = []
	for v in pts:
		if not pf.is_empty() and v < pf.size() and (pf[v] & ECO.CORNER) != 0:
			return {}
		var u: int = ups[v]
		var d: int = downs[v]
		for k in [ECO.ekey(u, v), ECO.ekey(v, d)]:
			if E.has(k) and (int((E[k] as Dictionary).get("s", 0)) & ECO.SHARP) != 0:
				return {}
		rails.append([u, v, d])
	return {"faces": faces, "rails": rails, "gone": gone}


static func _at(F: PackedInt32Array, fi: int, v: int) -> int:
	for s in 4:
		if F[fi * 4 + s] == v:
			return s
	return -1


## The original points dropped along edge a-b, from a.
static func _seq(runs: Dictionary, a: int, b: int) -> Array:
	var r: Array = runs.get(ECO.ekey(a, b), [])
	return r.duplicate() if a < b else _reversed(r)


static func _reversed(a: Array) -> Array:
	var r := a.duplicate()
	r.reverse()
	return r


## The run's tangent at kept point `a` (unit): toward `toward` - along the original run through a (the point across a
## from toward), so both edges a run's kept point joins share it; `start` false: arriving at a from `toward`.
static func _tangent(P: PackedVector3Array, opp: Dictionary, a: int, toward: int, start: bool) -> Vector3:
	var x: Variant = opp.get(Vector2i(a, toward))
	var t: Vector3
	if x != null:
		t = (P[toward] - P[int(x)]).normalized()
	else:
		t = (P[toward] - P[a]).normalized()
	return t if start else -t


## The distance from `q` to the cubic Bezier p0 c1 c2 p3 (its 32-segment polyline).
static func _bez_dist(p0: Vector3, c1: Vector3, c2: Vector3, p3: Vector3, q: Vector3) -> float:
	var best := INF
	var prev := p0
	for i in range(1, 33):
		var t := i / 32.0
		var u := 1.0 - t
		var b := p0 * u * u * u + c1 * 3.0 * u * u * t + c2 * 3.0 * u * t * t + p3 * t * t * t
		var seg := b - prev
		var l2 := seg.length_squared()
		var h := clampf((q - prev).dot(seg) / l2, 0.0, 1.0) if l2 > 0.0 else 0.0
		best = minf(best, q.distance_to(prev + seg * h))
		prev = b
	return best


## A merged face's corner UVs: A's at a1, a0, B's at b0, b1.
static func _corner_uvs(F: PackedInt32Array, fu: PackedFloat32Array, q: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for e in [[q[0], q[4]], [q[1], q[4]], [q[2], q[5]], [q[3], q[5]]]:
		var s := _at(F, e[1], e[0])
		var i: int = e[1] * 8 + s * 2
		out.append(fu[i] if s >= 0 and i + 1 < fu.size() else 0.0)
		out.append(fu[i + 1] if s >= 0 and i + 1 < fu.size() else 0.0)
	return out


## Dead faces and the points no face uses taken out (edges, flags, materials, colours, UVs renumbered).
static func _compact(o: Dictionary, alive: PackedByteArray) -> void:
	var P: PackedVector3Array = o["p"]
	var F: PackedInt32Array = o["f"]
	var pf: PackedByteArray = o.get("pf", PackedByteArray())
	var fm: PackedInt32Array = o.get("fm", PackedInt32Array())
	var nf := PackedInt32Array()
	var nfm := PackedInt32Array()
	var fa: Variant = o.get("fa")
	var fu: Variant = o.get("fuv")
	var nfa := PackedColorArray()
	var nfu := PackedFloat32Array()
	var map := PackedInt32Array()
	map.resize(P.size())
	map.fill(-1)
	var np := PackedVector3Array()
	var npf := PackedByteArray()
	for fi in F.size() / 4:
		if alive[fi] == 0:
			continue
		for s in 4:
			var v := F[fi * 4 + s]
			if map[v] < 0:
				map[v] = np.size()
				np.append(P[v])
				npf.append(pf[v] if v < pf.size() else 0)
			nf.append(map[v])
		if fi < fm.size():
			nfm.append(fm[fi])
		if fa is PackedColorArray and fi < (fa as PackedColorArray).size():
			nfa.append((fa as PackedColorArray)[fi])
		if fu is PackedFloat32Array and fi * 8 + 7 < (fu as PackedFloat32Array).size():
			nfu.append_array((fu as PackedFloat32Array).slice(fi * 8, fi * 8 + 8))
	var ne := {}
	for k: Vector2i in (o["e"] as Dictionary):
		if map[k.x] >= 0 and map[k.y] >= 0:
			var r: Dictionary = (o["e"] as Dictionary)[k]
			var a := map[k.x]
			var b := map[k.y]
			var c := PackedVector3Array(r.get("c", PackedVector3Array()))
			if a > b:
				c.reverse()
			ne[ECO.ekey(a, b)] = {"k": int(r.get("k", 0)), "c": c, "s": int(r.get("s", 0))}
	o["p"] = np
	o["pf"] = npf
	o["f"] = nf
	o["fm"] = nfm
	o["e"] = ne
	if fa is PackedColorArray:
		o["fa"] = nfa
	if fu is PackedFloat32Array:
		o["fuv"] = nfu



## Arrays `a`'s triangles ordered so two that make a good quad come one after the other (record pairs neighbours in its
## list): first each triangle with the one across its longest side when that's theirs too (a quad's two halves - the
## diagonal the longest side), then what's left with the neighbour across its longest free side. Shared sides found by
## welded point (a seam's twins one). -> [first indices, weld ids].
static func paired(a: Array) -> Array:
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var W := PackedInt32Array()
	W.resize(V.size())
	var ids := {}
	for i in V.size():
		var k := Vector3i((V[i] * 1e4).round())
		if not ids.has(k):
			ids[k] = i
		W[i] = ids[k]
	var nt := I.size() / 3
	var dead := PackedByteArray()   # (a triangle two of whose corners weld into one: no area - left out)
	dead.resize(nt)
	for t in nt:
		var x := W[I[t * 3]]
		var y := W[I[t * 3 + 1]]
		var z := W[I[t * 3 + 2]]
		dead[t] = int(x == y or y == z or x == z)
	var by_side := {}   # Vector2i(welded a, b) sorted -> [triangles]
	var longest := PackedInt32Array()
	longest.resize(nt)
	for t in nt:
		if dead[t] == 1:
			continue
		var best := -1.0
		for e in 3:
			var x := W[I[t * 3 + e]]
			var y := W[I[t * 3 + (e + 1) % 3]]
			var key := Vector2i(mini(x, y), maxi(x, y))
			if not by_side.has(key):
				by_side[key] = []
			by_side[key].append(t)
			var l := V[x].distance_squared_to(V[y])
			if l > best:
				best = l
				longest[t] = e
	var mate := PackedInt32Array()
	mate.resize(nt)
	mate.fill(-1)
	var side_of := func(t: int, e: int) -> Vector2i:
		var x := W[I[t * 3 + e]]
		var y := W[I[t * 3 + (e + 1) % 3]]
		return Vector2i(mini(x, y), maxi(x, y))
	for rnd in 2:
		for t in nt:
			if mate[t] >= 0 or dead[t] == 1:
				continue
			var order: Array = [longest[t]] if rnd == 0 else [0, 1, 2]
			if rnd == 1:
				order.sort_custom(func(p, q): return V[W[I[t * 3 + p]]].distance_squared_to(V[W[I[t * 3 + (p + 1) % 3]]]) > V[W[I[t * 3 + q]]].distance_squared_to(V[W[I[t * 3 + (q + 1) % 3]]]))
			for e in order:
				var key: Vector2i = side_of.call(t, e)
				var ts: Array = by_side.get(key, [])
				if ts.size() != 2:
					continue
				var u: int = ts[0] if ts[1] == t else ts[1]
				if u == t or mate[u] >= 0:
					continue
				if rnd == 0 and side_of.call(u, longest[u]) != key:
					continue
				mate[t] = u
				mate[u] = t
				break
	var out := PackedInt32Array()
	for t in nt:
		if dead[t] == 1 or (mate[t] >= 0 and mate[t] < t):
			continue
		out.append(t * 3)
		if mate[t] >= 0:
			out.append(mate[t] * 3)
	return [out, W]
