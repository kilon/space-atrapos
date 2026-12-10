extends RefCounted
## An ECurve layer's booleans (design.md §2.4): its objects already meshed (ec_mesher.mesh_object, in the layer's
## space) put together by their states - neutral (0) appended as they are; positive (1) unioned with the layer's other
## positives; negative (2) subtracted from them. One solver pass (MeshBool.run_many) for each cluster of operands
## whose bounds meet: positives first, then the negatives; a positive meeting nothing is passed through untouched; a
## negative with no positive to cut is ignored. Open objects (a cage with a rim) and skinned layers can't take part:
## refused (a refused positive is drawn as a neutral, a refused negative isn't drawn).
## The solver's triangles get their vertex data back from the operands' own: a corner that is an operand's vertex
## takes that vertex's data, any other the data interpolated on the nearest operand triangle of the same material
## facing the same way (a negative's normals turned: its faces are the cut's walls). The material numbers ride through
## the solver as stand-in materials (meta "ecm").
## Static, plain data; on a worker the solver's roots come from MeshBool.roots_here (the main thread a moment).
##   layer(meshes, states, roots = null) -> {surfaces, refused: [index], ignored: [index], error}

const Mesher := preload("res://scripts/world/ecurve/ec_mesher.gd")
const MeshBool := preload("res://scripts/editor/mesh/mesh_bool.gd")

## Bumped whenever the booleans' output changes: part of every layer key.
const BOOL_V := 1
const NEUTRAL := 0
const POSITIVE := 1
const NEGATIVE := 2



static func layer(meshes: Array, states: Array, roots: Variant = null) -> Dictionary:
	var plain := {Mesher.OPAQUE: [], Mesher.GLASS: []}   # family -> [[surface, xf]] (as meshed: their LODs kept)
	var cut := {Mesher.OPAQUE: [], Mesher.GLASS: []}     # (the solver's: no LODs)
	var refused := []
	var ignored := []
	var errors := []
	var skinned := false
	for m: Dictionary in meshes:
		for s: Dictionary in m.get("surfaces", []):
			if (s["arrays"] as Array)[Mesh.ARRAY_BONES] != null:
				skinned = true
	var pos := []
	var neg := []
	for i in meshes.size():
		var m: Dictionary = meshes[i]
		var st := int(states[i]) if i < states.size() else NEUTRAL
		if st == NEUTRAL or (m.get("surfaces", []) as Array).is_empty():
			_add(plain, m)
		elif int(m.get("open_edges", 0)) > 0 or str(m.get("error", "")) != "" or skinned:
			refused.append(i)
			if st == POSITIVE:
				_add(plain, m)
		elif st == POSITIVE:
			pos.append(i)
		else:
			neg.append(i)
	if skinned and not refused.is_empty():
		errors.append("a skinned layer can't hold booleans")
	if pos.is_empty():
		ignored.append_array(neg)
		neg = []
	# clusters: operands whose bounds meet, transitively
	var ops := pos + neg
	var par := PackedInt32Array()
	par.resize(ops.size())
	for i in ops.size():
		par[i] = i
	for i in ops.size():
		var bi: AABB = (meshes[ops[i]]["aabb"] as AABB).grow(1e-4)
		for j in range(i + 1, ops.size()):
			if bi.intersects((meshes[ops[j]]["aabb"] as AABB).grow(1e-4)):
				Mesher._union(par, i, j)
	var groups := {}
	for i in ops.size():
		var r := Mesher._find(par, i)
		if not groups.has(r):
			groups[r] = []
		groups[r].append(ops[i])
	var solve := []
	for r in groups:
		var g: Array = groups[r]
		var gp := g.filter(func(x): return int(states[x]) == POSITIVE)
		if gp.is_empty():
			ignored.append_array(g)
		elif g.size() == 1:
			_add(plain, meshes[g[0]])
		else:
			g.sort_custom(func(a, b): return int(states[a]) < int(states[b]) or (int(states[a]) == int(states[b]) and a < b))
			solve.append(g)
	var us := {}
	if not solve.is_empty():
		var rs: Variant = roots
		if rs == null:
			rs = MeshBool.roots_here(solve.size())
		if rs == null:
			errors.append("the main thread was busy: booleans left for later")
			for g: Array in solve:
				for i in g:
					if int(states[i]) == POSITIVE:
						_add(plain, meshes[i])
		else:
			var rl: Array = rs
			for k in solve.size():
				var g: Array = solve[k]
				var root: Array = [rl[k]] if k < rl.size() else []
				var got := _solve(meshes, states, g, root)
				for k2 in (got.get("us", {}) as Dictionary):
					us[k2] = int(us.get(k2, 0)) + int(got["us"][k2])
				if str(got["error"]) != "":
					errors.append(got["error"])
					for i in g:
						if int(states[i]) == POSITIVE:
							_add(plain, meshes[i])
					continue
				for s: Dictionary in got["surfaces"]:
					cut[str(s["family"])].append([s, Transform3D()])
			for k in range(solve.size(), rl.size()):
				(rl[k] as Node).free()
	var out := []
	for fam in [Mesher.OPAQUE, Mesher.GLASS]:
		for list: Array in [plain[fam], cut[fam]]:
			if list.size() == 1:
				out.append(list[0][0])
			elif list.size() > 1:
				out.append(Mesher._concat(list, fam))
	return {"surfaces": out, "refused": refused, "ignored": ignored, "error": "; ".join(errors), "us": us}


static func _add(to: Dictionary, m: Dictionary) -> void:
	for s: Dictionary in m.get("surfaces", []):
		to[str(s["family"])].append([s, Transform3D()])


# --- the solver ----------------------------------------------------------------------------------------------------

static var _stand := {}   # material number * 2 + glass -> its stand-in Material
static var _stand_lock := Mutex.new()


## A stand-in material carrying a material number (and family) through the solver.
static func stand_in(number: int, glass: bool) -> Material:
	var k := number * 2 + (1 if glass else 0)
	_stand_lock.lock()
	var m: Material = _stand.get(k)
	if m == null:
		m = StandardMaterial3D.new()
		m.set_meta("ecm", number)
		m.set_meta("glass", glass)
		_stand[k] = m
	_stand_lock.unlock()
	return m


## One cluster solved: its operands (positives first) as meshes split by material number, through run_many, the vertex
## data carried back. {surfaces: [{family, arrays, lods: {}, format}], error}.
static func _solve(meshes: Array, states: Array, g: Array, roots: Array) -> Dictionary:
	var src := []   # per operand: {arrays: [surface arrays], sign}
	var ins := []
	var opn := []
	for i in g:
		var m: Dictionary = meshes[i]
		var am := ArrayMesh.new()
		var by := {}   # (material number*2+glass -> [vertex positions as triangles])
		for s: Dictionary in m["surfaces"]:
			var a: Array = s["arrays"]
			var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var c0: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var glass := str(s["family"]) == Mesher.GLASS
			for t in range(0, idx.size(), 3):
				var num := int(c0[idx[t] * 4])
				var k := num * 2 + (1 if glass else 0)
				if not by.has(k):
					by[k] = PackedVector3Array()
				by[k].append_array([vp[idx[t]], vp[idx[t + 1]], vp[idx[t + 2]]])
		for k: int in by:
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = by[k]
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(am.get_surface_count() - 1, stand_in(k / 2, k % 2 == 1))
		ins.append(am)
		opn.append("union" if int(states[i]) == POSITIVE else "difference")
		src.append({"surfaces": m["surfaces"], "sign": 1.0 if int(states[i]) == POSITIVE else -1.0})
	var t0 := Time.get_ticks_usec()
	var r: Dictionary = MeshBool.run_many(ins, opn, roots, [], true)
	var t1 := Time.get_ticks_usec()
	if str(r["error"]) != "":
		return {"surfaces": [], "error": r["error"]}
	var baked: Mesh = r["mesh"]
	if baked == null:
		return {"surfaces": [], "error": ""}
	var out := _carry(baked, src)
	return {"surfaces": out, "error": "", "us": {"solve": t1 - t0, "carry": Time.get_ticks_usec() - t1}}


## The solver's mesh with every corner's data taken from the operands (`src`): per material number, the exact vertex
## when the corner is one, else interpolated on the nearest operand triangle facing the same way. The operands'
## vertices are numbered together (one flat array a channel) so a lookup is a few packed reads.
static func _carry(baked: Mesh, src: Array) -> Array:
	var bb := baked.get_aabb()
	var size := maxf(bb.get_longest_axis_size(), 1e-6)
	var q := 1.0 / (size * 1e-5)
	var cell := size / 24.0
	var G := {"p": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(),
		"col": PackedColorArray(), "c0": PackedFloat32Array()}
	var gp: PackedVector3Array = G["p"]
	var gn: PackedVector3Array = G["n"]
	var guv: PackedVector2Array = G["uv"]
	var guv2: PackedVector2Array = G["uv2"]
	var gcol: PackedColorArray = G["col"]
	var gc0: PackedFloat32Array = G["c0"]
	var verts := {}   # Vector3i -> [global vertex ids]
	var tri_v := {}   # material number -> [3 global ids a triangle] (packed below)
	var tri_n := {}   # material number -> [each triangle's outward normal, a negative's turned]
	var grid := {}    # material number -> {Vector3i cell: [triangle numbers]}
	# (Arrays while they grow - a packed array taken out of a Dictionary copies itself on every append)
	for oi in src.size():
		var sg: float = src[oi]["sign"]
		for s: Dictionary in src[oi]["surfaces"]:
			var a: Array = s["arrays"]
			var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var c0: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var off := gp.size()
			gp.append_array(vp)
			var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			if sg < 0.0:
				nn = nn.duplicate()
				for i in nn.size():
					nn[i] = -nn[i]
			gn.append_array(nn)
			guv.append_array(a[Mesh.ARRAY_TEX_UV])
			guv2.append_array(a[Mesh.ARRAY_TEX_UV2])
			gcol.append_array(a[Mesh.ARRAY_COLOR])
			gc0.append_array(c0)
			for vi in vp.size():
				var key := Vector3i((vp[vi] * q).round())
				if not verts.has(key):
					verts[key] = []
				verts[key].append(off + vi)
			for t in range(0, idx.size(), 3):
				var num := int(c0[idx[t] * 4])
				var p0 := vp[idx[t]]
				var p1 := vp[idx[t + 1]]
				var p2 := vp[idx[t + 2]]
				var fn := (p2 - p0).cross(p1 - p0)
				if fn.length_squared() < 1e-30:
					continue
				if not tri_v.has(num):
					tri_v[num] = []
					tri_n[num] = []
					grid[num] = {}
				var tvl: Array = tri_v[num]
				var ti := tvl.size() / 3
				tvl.append_array([off + idx[t], off + idx[t + 1], off + idx[t + 2]])
				(tri_n[num] as Array).append(fn.normalized() * sg)
				var lo := Vector3i((p0.min(p1).min(p2) / cell).floor())
				var hi := Vector3i((p0.max(p1).max(p2) / cell).floor())
				var gd: Dictionary = grid[num]
				for x in range(lo.x, hi.x + 1):
					for y in range(lo.y, hi.y + 1):
						for z in range(lo.z, hi.z + 1):
							var c := Vector3i(x, y, z)
							if not gd.has(c):
								gd[c] = []
							gd[c].append(ti)
	for num in tri_v:
		tri_v[num] = PackedInt32Array(tri_v[num])
		tri_n[num] = PackedVector3Array(tri_n[num])
	var out := []
	for s in baked.get_surface_count():
		var mat := baked.surface_get_material(s)
		var num := int(mat.get_meta("ecm", 0)) if mat else 0
		var glass := bool(mat.get_meta("glass", false)) if mat else false
		var arr := baked.surface_get_arrays(s)
		var bv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bi := PackedInt32Array()
		if arr[Mesh.ARRAY_INDEX] != null:
			bi = arr[Mesh.ARRAY_INDEX]
		else:
			bi.resize(bv.size())
			for k in bv.size():
				bi[k] = k
		var vp := PackedVector3Array()
		var vn := PackedVector3Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var col := PackedColorArray()
		var c0 := PackedFloat32Array()
		var idx := PackedInt32Array()
		var of_gid := {}   # global id -> its output vertex
		var of_new := {}   # [position, triangle] -> its output vertex (corners not an operand's)
		var tv: PackedInt32Array = tri_v.get(num, PackedInt32Array())
		var tn: PackedVector3Array = tri_n.get(num, PackedVector3Array())
		var gd: Dictionary = grid.get(num, {})
		for t in range(0, bi.size(), 3):
			var p0 := bv[bi[t]]
			var p1 := bv[bi[t + 1]]
			var p2 := bv[bi[t + 2]]
			var fnn := (p2 - p0).cross(p1 - p0)
			if fnn.length_squared() < 1e-30:
				continue
			var fn := fnn.normalized()
			for p: Vector3 in [p0, p1, p2]:
				# an operand's own vertex there, of this material, facing this way
				var best := -1
				var best_dot := 0.3
				for gid: int in verts.get(Vector3i((p * q).round()), []):
					if int(gc0[gid * 4]) != num:
						continue
					var dd := gn[gid].dot(fn)
					if dd > best_dot:
						best_dot = dd
						best = gid
				if best >= 0:
					var at: int = of_gid.get(best, -1)
					if at < 0:
						at = vp.size()
						of_gid[best] = at
						vp.append(p)
						vn.append(gn[best])
						uv.append(guv[best])
						uv2.append(guv2[best])
						col.append(gcol[best])
						c0.append_array([num, gc0[best * 4 + 1], gc0[best * 4 + 2], gc0[best * 4 + 3]])
					idx.append(at)
					continue
				# else the nearest operand triangle of this material facing this way: its data there
				var ti := _nearest(p, fn, gp, tv, tn, gd, cell)
				var nk := [p, ti]
				var at2: int = of_new.get(nk, -1)
				if at2 < 0:
					at2 = vp.size()
					of_new[nk] = at2
					vp.append(p)
					if ti < 0:
						vn.append(fn)
						uv.append(Vector2.ZERO)
						uv2.append(Vector2.ZERO)
						col.append(Color.WHITE)
						c0.append_array([num, 0.0, 0.0, 0.0])
					else:
						var i0 := tv[ti * 3]
						var i1 := tv[ti * 3 + 1]
						var i2 := tv[ti * 3 + 2]
						var cp := _closest_on_tri(p, gp[i0], gp[i1], gp[i2])
						var w := Geometry3D.get_triangle_barycentric_coords(cp, gp[i0], gp[i1], gp[i2])
						var nn := gn[i0] * w.x + gn[i1] * w.y + gn[i2] * w.z
						vn.append(nn.normalized() if nn.length_squared() > 1e-20 else fn)
						uv.append(guv[i0] * w.x + guv[i1] * w.y + guv[i2] * w.z)
						uv2.append(guv2[i0] * w.x + guv2[i1] * w.y + guv2[i2] * w.z)
						col.append(gcol[i0] * w.x + gcol[i1] * w.y + gcol[i2] * w.z)
						# (the face's level and number from its nearest corner: whole numbers, not blended)
						var near := i0 if w.x >= w.y and w.x >= w.z else (i1 if w.y >= w.z else i2)
						c0.append_array([num, gc0[near * 4 + 1], gc0[near * 4 + 2], gc0[near * 4 + 3]])
				idx.append(at2)
		if idx.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vp
		arrays[Mesh.ARRAY_NORMAL] = vn
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_COLOR] = col
		arrays[Mesh.ARRAY_CUSTOM0] = c0
		arrays[Mesh.ARRAY_INDEX] = idx
		out.append({"family": Mesher.GLASS if glass else Mesher.OPAQUE, "arrays": arrays, "lods": {}, "format": Mesher.FORMAT})
	return out


## The nearest triangle (of `tv` / `tn`, by the grid `gd`) to `p` facing within ~25 deg of `fn`; -1 when none is near.
static func _nearest(p: Vector3, fn: Vector3, gp: PackedVector3Array, tv: PackedInt32Array, tn: PackedVector3Array,
		gd: Dictionary, cell: float) -> int:
	var c := Vector3i((p / cell).floor())
	var bt := -1
	var bd := INF
	for r in 2:
		for x in range(c.x - r, c.x + r + 1):
			for y in range(c.y - r, c.y + r + 1):
				for z in range(c.z - r, c.z + r + 1):
					if r == 1 and x == c.x and y == c.y and z == c.z:
						continue
					for ti: int in gd.get(Vector3i(x, y, z), []):
						if tn[ti].dot(fn) < 0.9:
							continue
						var cp := _closest_on_tri(p, gp[tv[ti * 3]], gp[tv[ti * 3 + 1]], gp[tv[ti * 3 + 2]])
						var dd := cp.distance_squared_to(p)
						if dd < bd:
							bd = dd
							bt = ti
		if bt >= 0:
			break
	return bt


static func _closest_on_tri(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-30:
		return a
	n = n.normalized()
	var qq := p - n * (p - a).dot(n)
	var w := Geometry3D.get_triangle_barycentric_coords(qq, a, b, c)
	if w.x >= 0.0 and w.y >= 0.0 and w.z >= 0.0:
		return qq
	var best := Geometry3D.get_closest_point_to_segment(p, a, b)
	for e in [[b, c], [c, a]]:
		var x := Geometry3D.get_closest_point_to_segment(p, e[0], e[1])
		if p.distance_squared_to(x) < p.distance_squared_to(best):
			best = x
	return best
