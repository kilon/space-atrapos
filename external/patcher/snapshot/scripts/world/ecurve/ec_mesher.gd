extends RefCounted
## The ECurve mesher (design.md §2): an ECurve object (ECO - a Dictionary of packed arrays, ec_object.gd) made into
## plain mesh arrays. Each face (always a quad) is a Coons patch over its 4 edge curves, an n x n grid with
## n = 2^level: its border rows are the edges' own samples (by arc length, shared by both faces of an edge - the same
## floats, so the mesh is watertight), the inside blended from them. `smooth` objects use bicubically blended Coons
## (Hermite blends, the cross-boundary derivatives at each smooth edge averaged from the two faces): tangent-continuous
## across smooth edges, sharp ones keep their crease.
## Static, plain data in and out, no nodes and no RenderingServer reads: safe on any worker. No class_name (live
## reload): `const Mesher := preload("res://scripts/world/ecurve/ec_mesher.gd")`.
##   mesh_object(o, opts) -> {surfaces: [{family, arrays, lods, format}], aabb, key, open_edges, bones, stats, error}
##   mesh_model(ecm, opts) -> {layers: [{id, name, part, pivot, xf, surfaces, aabb, key, refused, ignored}], merged, stats}
##   to_mesh(surfaces) -> ArrayMesh (surface names = families; no materials: ec_build sets the palettes')
## Vertex data (the shared contract): UV metres along the face (or `fuv`), UV2 the face's 0..1, COLOR `fa`,
## CUSTOM0 (RGBA float) = (material number, level, face, 0), bones/weights 4 (rigid `bone`, else `wb`/`ww` bilinear).
## N-gons (ng / ngc / ngm - the knife's triangles and n-gons, 2026-12-14): each split into quads round its centre
## (ec_ngon.gd) before meshing - its sides' halves sampled from the whole edge's own samples (every other one the same
## floats, the rest on the chords between: no crack against the quad across), their normals joined to that quad's;
## CUSTOM0's face is the n-gon's face index (quads first, then n-gons), a surface's `faces` the split cage's.

## Bumped whenever the output changes for the same input: every cache key carries it (old meshes miss).
const MESHER_V := 2
const LEVEL_MAX := 4
const OPAQUE := "opaque"
const GLASS := "glass"
## The surface format bits beyond the arrays themselves: CUSTOM0 as 4 floats.
const FORMAT := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
## Edge flags (ECO `e` values' `s`).
const SHARP := 1
const SEAM := 2
const AUTO := 4
## Point flags (`pf`): bit0 a corner - normals not averaged round it.
const CORNER := 1

const _MAT_PATH := "res://scripts/world/ecurve/ec_materials.gd"
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECC := preload("res://scripts/world/ecurve/ec_curve.gd")
const NG := preload("res://scripts/world/ecurve/ec_ngon.gd")


# --- objects -------------------------------------------------------------------------------------------------------

## `o` meshed. opts: level (overrides the object's), xf (Transform3D the output is placed by; default the identity -
## object space), lods (default true), bones (PackedStringArray: the skeleton's bone order the indices refer to; default
## the object's own list), split_material (default true: normals split where the material changes).
static func mesh_object(o: Dictionary, opts := {}) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var oo := o
	if int(o.get("mirror", 0)) != 0:
		oo = mirrored(o)
	var level := clampi(int(opts.get("level", oo.get("level", 2))), 0, LEVEL_MAX)
	if "mesh" in PackedStringArray(o.get("tags", PackedStringArray())):   # (a mesh object - Morpheas's morpheas_mesh_obj.gd)
		if not bool(o.get("smooth", false)):
			oo = _flat(oo)   # (Smooth off: flat shaded, every face its own normal; its level a plain grid on each)
		elif level > 0:
			oo = (load("res://scripts/world/ecurve/ec_subd.gd") as GDScript).call("catmull_clark", oo, level)   # (Smooth on: its level Catmull-Clark's)
			level = 0
	var n := 1 << level
	var src := oo   # (the cage the edges' curves are read from: the n-gons' own)
	var pre := {}    # (edges already sampled: the n-gons' half sides and spokes)
	var fmap := PackedInt32Array()   # (each meshed face -> the face it shows: an n-gon's quads -> the n-gon)
	var links: Array = []
	var ngs := ECO.ngon_count(oo)
	if ngs > 0:
		var xp := _expand(oo, n)
		oo = xp["o"]
		pre = xp["pre"]
		fmap = xp["fmap"]
		links = xp["links"]
	var pts: PackedVector3Array = oo.get("p", PackedVector3Array())
	var fc: PackedInt32Array = oo.get("f", PackedInt32Array())
	var nf := fc.size() / 4
	var out := {"surfaces": [], "aabb": AABB(), "key": "", "open_edges": 0, "bones": PackedStringArray(),
		"stats": {"faces": nf, "verts": 0, "tris": 0, "level": level, "us": 0}, "error": ""}
	if nf == 0 or fc.size() % 4 != 0:
		out["error"] = "no faces" if nf == 0 else "faces aren't quads"
		return out
	var smooth: bool = bool(oo.get("smooth", false))
	if not bool(opts.get("plain", false)) and _native(out, o, oo, src, opts, level, n, pre, fmap, links, smooth):   # (plain: the tests')
		out["stats"]["us"] = Time.get_ticks_usec() - t0
		return out
	var adj := adjacency(oo)
	out["open_edges"] = int(adj["open"])
	if ngs > 0:
		out["stats"]["faces"] = ECO.all_faces(src)
		out["open_edges"] = ECO.rim_edges(src).size()
	# (1) the edge table: n+1 samples a side, by arc length, from the edge's lower point to its higher
	var tm := [Time.get_ticks_usec()]   # (the stages' times: stats.parts)
	var etab := {}   # Vector2i -> [pos PackedVector3Array, tangent PackedVector3Array (d/dt, t 0..1), length]
	for e: Vector2i in adj["edges"]:
		etab[e] = pre[e] if pre.has(e) else edge_samples(src, e.x, e.y, n, adj)
	tm.append(Time.get_ticks_usec())
	# (2) the faces' grids
	var V := (n + 1) * (n + 1)
	var pos := PackedVector3Array()
	var du := PackedVector3Array()
	var dv := PackedVector3Array()
	pos.resize(nf * V)
	du.resize(nf * V)
	dv.resize(nf * V)
	var cross := {}
	if smooth and n > 1:
		cross = _cross_table(oo, fc, nf, n, etab, adj)
	for f in nf:
		if smooth and n > 1:
			_patch_cubic(fc, f, n, etab, cross, pos, du, dv)
		else:
			_patch(fc, f, n, etab, pos, du, dv)
	tm.append(Time.get_ticks_usec())
	# (3) normals: analytic, then averaged across smooth edges and round non-corner points
	var fm: PackedInt32Array = oo.get("fm", PackedInt32Array())
	var mats: PackedStringArray = oo.get("mats", PackedStringArray())
	var glass_tag := "glass" in (oo.get("tags", PackedStringArray()) as PackedStringArray)
	var fnum := PackedInt32Array()
	var fglass := PackedByteArray()
	fnum.resize(nf)
	fglass.resize(nf)
	var slot_num := PackedInt32Array()   # (each slot looked up once, not each face)
	var slot_glass := PackedByteArray()
	for mid in mats:
		slot_num.append(number_of(mid))
		slot_glass.append(1 if glass_tag or family_of(mid) == GLASS else 0)
	var def_num := -1
	for f in nf:
		var sl := fm[f] if f < fm.size() else -1
		if sl >= 0 and sl < mats.size():
			fnum[f] = slot_num[sl]
			fglass[f] = slot_glass[sl]
		else:
			if def_num < 0:
				def_num = number_of("default")
			fnum[f] = def_num
			fglass[f] = 1 if glass_tag else 0
	var extra: Array = []   # (an n-gon's half sides' samples joined to the whole side's on the quad across)
	for lk: Array in links:
		_link_pairs(oo, fc, n, adj, lk, extra)
	var nrm := _normals(oo, fc, nf, n, du, dv, adj, fnum, fglass, bool(opts.get("split_material", true)), extra)
	tm.append(Time.get_ticks_usec())
	# (4) the surfaces: opaque, then glass - each its own vertices (a face's grid), UVs, colours, CUSTOM0, weights
	var xf: Transform3D = opts.get("xf", Transform3D())
	var nb := xf.basis.inverse().transposed()
	var bone_names: PackedStringArray = opts.get("bones", oo.get("bones", PackedStringArray()))
	var rigid := str(oo.get("bone", ""))
	var bone_out := bone_names.duplicate()
	var rigid_i := -1
	if rigid != "":
		rigid_i = bone_out.find(rigid)
		if rigid_i < 0:
			bone_out.append(rigid)
			rigid_i = bone_out.size() - 1
	var wb: PackedInt32Array = oo.get("wb", PackedInt32Array())
	var ww: PackedFloat32Array = oo.get("ww", PackedFloat32Array())
	var own_bones: PackedStringArray = oo.get("bones", PackedStringArray())
	var weighted := rigid == "" and wb.size() == pts.size() * 4 and ww.size() == pts.size() * 4 and pts.size() > 0
	var bmap := PackedInt32Array()   # (the object's bone index -> the output list's)
	if weighted:
		for b in own_bones:
			var i := bone_out.find(b)
			if i < 0:
				bone_out.append(b)
				i = bone_out.size() - 1
			bmap.append(i)
	out["bones"] = bone_out
	var fa: PackedColorArray = oo.get("fa", PackedColorArray())
	var fuv: PackedFloat32Array = oo.get("fuv", PackedFloat32Array())
	var aabb := AABB()
	var first := true
	var tris := 0
	var verts := 0
	for fam in [0, 1]:
		var faces := PackedInt32Array()
		for f in nf:
			if fglass[f] == fam:
				faces.append(f)
		if faces.is_empty():
			continue
		var m := faces.size()
		var vp := PackedVector3Array()
		var vn := PackedVector3Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var col := PackedColorArray()
		var c0 := PackedFloat32Array()
		vp.resize(m * V)
		vn.resize(m * V)
		uv.resize(m * V)
		uv2.resize(m * V)
		col.resize(m * V)
		c0.resize(m * V * 4)
		var bo := PackedInt32Array()
		var wo := PackedFloat32Array()
		var skinned := rigid_i >= 0 or weighted
		if skinned:
			bo.resize(m * V * 4)
			wo.resize(m * V * 4)
		var inv := 1.0 / n
		for fi in m:
			var f := faces[fi]
			var base := f * V
			var ob := fi * V
			var c := fa[f] if f < fa.size() else Color.WHITE
			# (UV in metres: u along side 0 / side 2, v along side 3 / side 1 - each side's length blended)
			var a0 := fc[f * 4]
			var a1 := fc[f * 4 + 1]
			var a2 := fc[f * 4 + 2]
			var a3 := fc[f * 4 + 3]
			var l0: float = etab[_ek(a0, a1)][2]
			var l1: float = etab[_ek(a1, a2)][2]
			var l2: float = etab[_ek(a2, a3)][2]
			var l3: float = etab[_ek(a3, a0)][2]
			var has_fuv := fuv.size() >= (f + 1) * 8
			var q0 := Vector2.ZERO
			var q1 := Vector2.ZERO
			var q2 := Vector2.ZERO
			var q3 := Vector2.ZERO
			if has_fuv:
				q0 = Vector2(fuv[f * 8], fuv[f * 8 + 1])
				q1 = Vector2(fuv[f * 8 + 2], fuv[f * 8 + 3])
				q2 = Vector2(fuv[f * 8 + 4], fuv[f * 8 + 5])
				q3 = Vector2(fuv[f * 8 + 6], fuv[f * 8 + 7])
			for j in n + 1:
				var v := j * inv
				for i in n + 1:
					var u := i * inv
					var g := j * (n + 1) + i
					var p := pos[base + g]
					var w := xf * p
					vp[ob + g] = w
					vn[ob + g] = (nb * nrm[base + g]).normalized()
					if has_fuv:
						uv[ob + g] = q0 * ((1.0 - u) * (1.0 - v)) + q1 * (u * (1.0 - v)) + q2 * (u * v) + q3 * ((1.0 - u) * v)
					else:
						uv[ob + g] = Vector2(u * ((1.0 - v) * l0 + v * l2), v * ((1.0 - u) * l3 + u * l1))
					uv2[ob + g] = Vector2(u, v)
					col[ob + g] = c
					var k := (ob + g) * 4
					c0[k] = fnum[f]
					c0[k + 1] = level
					c0[k + 2] = fmap[f] if f < fmap.size() else f
					c0[k + 3] = 0.0
					if first:
						aabb = AABB(w, Vector3.ZERO)
						first = false
					else:
						aabb = aabb.expand(w)
					if rigid_i >= 0:
						bo[k] = rigid_i
						wo[k] = 1.0
					elif weighted:
						_blend_weights(wb, ww, bmap, [a0, a1, a2, a3],
							[(1.0 - u) * (1.0 - v), u * (1.0 - v), u * v, (1.0 - u) * v], bo, wo, k)
		var idx := _indices(m, n, 1, vp)
		var flip := xf.basis.determinant() < 0.0   # (placed mirrored: wound back so the faces still face out)
		if flip:
			_flip(idx)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vp
		arrays[Mesh.ARRAY_NORMAL] = vn
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_COLOR] = col
		arrays[Mesh.ARRAY_CUSTOM0] = c0
		if skinned:
			arrays[Mesh.ARRAY_BONES] = bo
			arrays[Mesh.ARRAY_WEIGHTS] = wo
		arrays[Mesh.ARRAY_INDEX] = idx
		var lods := {}
		if bool(opts.get("lods", true)) and level > 0:
			lods = _lods(m, n, level, vp)
			if flip:
				for e in lods:
					_flip(lods[e])
		out["surfaces"].append({"family": GLASS if fam == 1 else OPAQUE, "arrays": arrays, "lods": lods, "format": FORMAT,
			"faces": faces})
		tris += idx.size() / 3
		verts += vp.size()
	tm.append(Time.get_ticks_usec())
	out["aabb"] = aabb
	out["key"] = key(o, opts)
	tm.append(Time.get_ticks_usec())
	var parts := {}
	var names := ["edges", "patches", "normals", "surfaces", "key"]
	for q in names.size():
		parts[names[q]] = tm[q + 1] - tm[q]
	out["stats"]["parts"] = parts
	out["stats"]["verts"] = verts
	out["stats"]["tris"] = tris
	out["stats"]["us"] = Time.get_ticks_usec() - t0
	return out


## Writes the 4 strongest of the corners' bone weights blended by `bw` into bo/wo at `k`, renormalised.
## The same by the native library (native/src/mesher.cpp: everything below but the curved edges' samples, an n-gon's links and
## the key, step for step - change both; tests/test_native_mesher.gd), into `out`. False: the scripts must (no library, an object
## weighted to several bones, a face whose point isn't there).
static func _native(out: Dictionary, o: Dictionary, oo: Dictionary, src: Dictionary, opts: Dictionary, level: int, n: int, pre: Dictionary,
		fmap: PackedInt32Array, links: Array, smooth: bool) -> bool:
	var pts: PackedVector3Array = oo.get("p", PackedVector3Array())
	var bones: PackedStringArray = (opts.get("bones", oo.get("bones", PackedStringArray())) as PackedStringArray).duplicate()
	var rigid := str(oo.get("bone", ""))
	if rigid == "" and (oo.get("wb", PackedInt32Array()) as PackedInt32Array).size() == pts.size() * 4 \
			and (oo.get("ww", PackedFloat32Array()) as PackedFloat32Array).size() == pts.size() * 4:
		return false
	var nat: RefCounted = (load("res://scripts/core/native.gd") as GDScript).call("make", &"AtrMesher")
	if nat == null:
		return false
	var fc: PackedInt32Array = oo["f"]
	var fe := oo.get("e", {}) as Dictionary
	var curved: PackedInt32Array = nat.prepare([fc, pts.size(), fe.keys(), fe.values()])
	if curved.is_empty():
		return false
	var nf := fc.size() / 4
	var sk := PackedInt32Array()
	var sp := PackedVector3Array()
	var st := PackedVector3Array()
	var sl := PackedFloat64Array()
	for k: Vector2i in pre:
		sk.append(k.x)
		sk.append(k.y)
		sp.append_array(pre[k][0])
		st.append_array(pre[k][1])
		sl.append(pre[k][2])
	var bent := []   # (the curved ones all at once, by the library too: AtrCage's samples = edge_samples)
	for i in range(1, curved.size(), 2):
		var k := Vector2i(curved[i], curved[i + 1])
		if not pre.has(k) and (src.get("e", {}) as Dictionary).has(k):
			bent.append(k)
	var got: Array = []
	if not bent.is_empty():
		var cage: RefCounted = (load("res://scripts/core/native.gd") as GDScript).call("make", &"AtrCage")
		if cage != null:
			var rec := ECC.packed(src, bent)
			got = cage.samples([src["p"], rec[0], rec[1], rec[2], rec[3], n])
			if not got.is_empty():
				sk.append_array(rec[0])
				sp.append_array(got[0])
				st.append_array(got[1])
				sl.append_array(got[2])
	for i in range(1, curved.size(), 2):
		var k := Vector2i(curved[i], curved[i + 1])
		if pre.has(k) or (not got.is_empty() and (src.get("e", {}) as Dictionary).has(k)):
			continue
		var s := edge_samples(src, curved[i], curved[i + 1], n)
		sk.append(curved[i])
		sk.append(curved[i + 1])
		sp.append_array(s[0])
		st.append_array(s[1])
		sl.append(s[2])
	var fm: PackedInt32Array = oo.get("fm", PackedInt32Array())
	var glass_tag := "glass" in (oo.get("tags", PackedStringArray()) as PackedStringArray)
	var slot_num := PackedInt32Array()
	var slot_glass := PackedByteArray()
	for mid in oo.get("mats", PackedStringArray()) as PackedStringArray:
		slot_num.append(number_of(mid))
		slot_glass.append(1 if glass_tag or family_of(mid) == GLASS else 0)
	var extra := PackedInt32Array()
	if not links.is_empty():
		var adj := adjacency(oo)
		var ex: Array = []
		for lk: Array in links:
			_link_pairs(oo, fc, n, adj, lk, ex)
		for pr: Array in ex:
			extra.append_array(PackedInt32Array(pr))
		out["open_edges"] = ECO.rim_edges(src).size()
		out["stats"]["faces"] = ECO.all_faces(src)
	else:
		out["open_edges"] = curved[0]
	var rigid_i := -1
	if rigid != "":
		rigid_i = bones.find(rigid)
		if rigid_i < 0:
			bones.append(rigid)
			rigid_i = bones.size() - 1
	out["bones"] = bones
	var xf: Transform3D = opts.get("xf", Transform3D())
	var b := xf.basis
	var nb := b.inverse().transposed()
	var r: Array = nat.mesh([pts, int(smooth), n, level, sk, sp, st, sl, fm, slot_num, slot_glass, number_of("default"), int(glass_tag),
		int(bool(opts.get("split_material", true))), oo.get("pf", PackedByteArray()), extra,
		PackedFloat32Array([b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, xf.origin.x, xf.origin.y, xf.origin.z,
			nb.x.x, nb.x.y, nb.x.z, nb.y.x, nb.y.y, nb.y.z, nb.z.x, nb.z.y, nb.z.z]),
		oo.get("fa", PackedColorArray()), oo.get("fuv", PackedFloat32Array()), fmap, rigid_i, int(bool(opts.get("lods", true))),
		int(b.determinant() < 0.0)])
	var tris := 0
	var verts := 0
	for fam in 2:
		var at := 1 + fam * 12
		if (r[at] as PackedInt32Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = r[at + 1]
		arrays[Mesh.ARRAY_NORMAL] = r[at + 2]
		arrays[Mesh.ARRAY_TEX_UV] = r[at + 3]
		arrays[Mesh.ARRAY_TEX_UV2] = r[at + 4]
		arrays[Mesh.ARRAY_COLOR] = r[at + 5]
		arrays[Mesh.ARRAY_CUSTOM0] = r[at + 6]
		if rigid_i >= 0:
			arrays[Mesh.ARRAY_BONES] = r[at + 9]
			arrays[Mesh.ARRAY_WEIGHTS] = r[at + 10]
		arrays[Mesh.ARRAY_INDEX] = r[at + 7]
		var lods := {}
		var errs: PackedFloat64Array = r[at + 8]
		for i in errs.size():
			lods[errs[i]] = r[at + 11][i]
		out["surfaces"].append({"family": GLASS if fam == 1 else OPAQUE, "arrays": arrays, "lods": lods, "format": FORMAT, "faces": r[at]})
		tris += (r[at + 7] as PackedInt32Array).size() / 3
		verts += (r[at + 1] as PackedVector3Array).size()
	out["aabb"] = AABB(r[0][0], r[0][1])
	out["key"] = key(o, opts)
	out["stats"]["verts"] = verts
	out["stats"]["tris"] = tris
	return true


static func _blend_weights(wb: PackedInt32Array, ww: PackedFloat32Array, bmap: PackedInt32Array, corners: Array, bw: Array,
		bo: PackedInt32Array, wo: PackedFloat32Array, k: int) -> void:
	var acc := {}
	for c in 4:
		var s: float = bw[c]
		if s <= 0.0:
			continue
		var p: int = corners[c]
		for q in 4:
			var w := ww[p * 4 + q]
			if w <= 0.0:
				continue
			var b := wb[p * 4 + q]
			b = bmap[b] if b >= 0 and b < bmap.size() else 0
			acc[b] = float(acc.get(b, 0.0)) + w * s
	var keys := acc.keys()
	keys.sort_custom(func(x, y): return acc[x] > acc[y])
	var tot := 0.0
	for q in mini(4, keys.size()):
		tot += acc[keys[q]]
	for q in 4:
		if q < keys.size() and tot > 0.0:
			bo[k + q] = keys[q]
			wo[k + q] = acc[keys[q]] / tot
		else:
			bo[k + q] = 0
			wo[k + q] = 0.0


static func _ek(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


## The edges and who uses them: {edges: {Vector2i(min, max): [[face, side]...]}, nbr: {point: [points]}, open: count of
## edges with one face}.
static func adjacency(o: Dictionary) -> Dictionary:
	var fc: PackedInt32Array = o.get("f", PackedInt32Array())
	var edges := {}
	var nbr := {}
	for f in fc.size() / 4:
		for s in 4:
			var a := fc[f * 4 + s]
			var b := fc[f * 4 + (s + 1) % 4]
			var k := _ek(a, b)
			if not edges.has(k):
				edges[k] = []
				if not nbr.has(a):
					nbr[a] = []
				if not nbr.has(b):
					nbr[b] = []
				nbr[a].append(b)
				nbr[b].append(a)
			edges[k].append([f, s])
	var open := 0
	for k in edges:
		if (edges[k] as Array).size() == 1:
			open += 1
	return {"edges": edges, "nbr": nbr, "open": open}


# --- n-gons --------------------------------------------------------------------------------------------------------

## `o` (with n-gons) as a quads-only cage to mesh: each n-gon of k corners its k quads round its centre (ec_ngon.gd) -
## new points for its sides' middles (shared by two n-gons on one edge) and its centre. {o, pre: {edge: samples} - the
## half sides (from the whole edge's samples: even ones the very same, odd ones on the chord between) and the spokes
## (lines), fmap: each face -> the face it shows, links: [[edge, middle point]...] - whole edges a quad still has}.
static func _expand(o: Dictionary, n: int) -> Dictionary:
	var gs := ECO.ngons(o)
	var nq := ECO.face_count(o)
	var ox := o.duplicate()
	for k in ["ng", "ngc", "ngm"]:
		ox.erase(k)
	var p: PackedVector3Array = (o["p"] as PackedVector3Array).duplicate()
	var pf: PackedByteArray = (o.get("pf", PackedByteArray()) as PackedByteArray).duplicate()
	var f: PackedInt32Array = (o["f"] as PackedInt32Array).duplicate()
	var fm: PackedInt32Array = (o.get("fm", PackedInt32Array()) as PackedInt32Array).duplicate()
	var ngm: PackedInt32Array = o.get("ngm", PackedInt32Array())
	var e: Dictionary = (o.get("e", {}) as Dictionary).duplicate()
	var has_w := o.get("wb") is PackedInt32Array and o.get("ww") is PackedFloat32Array and (o["wb"] as PackedInt32Array).size() == p.size() * 4
	var wb: PackedInt32Array = (o["wb"] as PackedInt32Array).duplicate() if has_w else PackedInt32Array()
	var ww: PackedFloat32Array = (o["ww"] as PackedFloat32Array).duplicate() if has_w else PackedFloat32Array()
	var fmap := PackedInt32Array()
	for i in nq:
		fmap.append(i)
	var pre := {}
	var mid_of := {}   # whole edge -> its middle point
	var links: Array = []
	var addp := func(at: Vector3, like: int) -> int:
		p.append(at)
		pf.append(0)
		if has_w:
			wb.append_array(wb.slice(like * 4, like * 4 + 4))
			ww.append_array(ww.slice(like * 4, like * 4 + 4))
		return p.size() - 1
	for g in gs.size():
		var c: PackedInt32Array = gs[g]
		var k := c.size()
		var ms := PackedInt32Array()
		var mpos := PackedVector3Array()
		for i in k:
			var a := c[i]
			var b := c[(i + 1) % k]
			var key := _ek(a, b)
			if not mid_of.has(key):
				var whole := edge_samples(o, key.x, key.y, n)
				var wp: PackedVector3Array = whole[0]
				var wt: PackedVector3Array = whole[1]
				var at: Vector3 = wp[n / 2] if n % 2 == 0 else wp[0].lerp(wp[n], 0.5)
				var m: int = addp.call(at, key.x)
				mid_of[key] = m
				# (the halves: half-step h along the whole edge = sample h / 2, or the chord's middle between two)
				var halves := [[_ek(key.x, m), 0], [_ek(key.y, m), n]]
				for hv: Array in halves:
					var hp := PackedVector3Array()
					var ht := PackedVector3Array()
					for j in n + 1:
						var h: int = int(hv[1]) + j
						if h % 2 == 0:
							hp.append(wp[h / 2])
							ht.append(wt[h / 2] * 0.5)
						else:
							hp.append(wp[(h - 1) / 2].lerp(wp[(h + 1) / 2], 0.5))
							ht.append((wt[(h - 1) / 2] + wt[(h + 1) / 2]) * 0.25)
					if int(hv[1]) != 0:   # (the second half: from key.y to the middle - its key's order)
						hp.reverse()
						ht.reverse()
						for q in ht.size():
							ht[q] = -ht[q]
					hp[0] = p[(hv[0] as Vector2i).x]
					hp[n] = p[(hv[0] as Vector2i).y]
					pre[hv[0]] = [hp, ht, float(whole[2]) * 0.5]
					var fl := int((e.get(key, {}) as Dictionary).get("s", 0)) & (SHARP | SEAM)
					if fl != 0:
						e[hv[0]] = {"k": ECC.LINE, "c": PackedVector3Array(), "s": fl}
				links.append([key, m])
			ms.append(mid_of[key])
			mpos.append(p[mid_of[key]])
		var ctr: int = addp.call(NG.centre_of(o, c, mpos), c[0])
		for i in k:
			var m0: int = ms[i]
			var m1: int = ms[(i - 1 + k) % k]
			f.append_array(PackedInt32Array([c[i], m0, ctr, m1]))
			fm.append(ngm[g] if g < ngm.size() else 0)
			fmap.append(nq + g)
			for sp in [m0, m1]:
				var sk := _ek(sp, ctr)
				if not pre.has(sk):
					var lp := PackedVector3Array()
					var lt := PackedVector3Array()
					for j in n + 1:
						lp.append(p[sk.x].lerp(p[sk.y], float(j) / n))
						lt.append(p[sk.y] - p[sk.x])
					pre[sk] = [lp, lt, p[sk.x].distance_to(p[sk.y])]
	ox["p"] = p
	ox["pf"] = pf
	ox["f"] = f
	ox["fm"] = fm
	ox["e"] = e
	if has_w:
		ox["wb"] = wb
		ox["ww"] = ww
	return {"o": ox, "pre": pre, "fmap": fmap, "links": links}


## A whole edge a quad still has, beside an n-gon's two halves of it (link [edge, middle]): the grid pairs whose
## normals are one ([face, grid, face, grid] into `extra`) - unless the edge is sharp or a seam.
static func _link_pairs(o: Dictionary, fc: PackedInt32Array, n: int, adj: Dictionary, lk: Array, extra: Array) -> void:
	var key: Vector2i = lk[0]
	var m: int = lk[1]
	var users: Array = adj["edges"].get(key, [])
	if users.size() != 1:
		return
	if int(((o.get("e", {}) as Dictionary).get(key, {}) as Dictionary).get("s", 0)) & (SHARP | SEAM):
		return
	var pf: PackedByteArray = o.get("pf", PackedByteArray())
	var h1 := _ek(key.x, m)
	var h2 := _ek(key.y, m)
	var u1: Array = adj["edges"].get(h1, [])
	var u2: Array = adj["edges"].get(h2, [])
	if u1.size() != 1 or u2.size() != 1:
		return
	for k in n + 1:
		if k == 0 and key.x < pf.size() and pf[key.x] & CORNER:
			continue
		if k == n and key.y < pf.size() and pf[key.y] & CORNER:
			continue
		var ga := _grid_at(fc, users[0], key, k, n)
		var h := 2 * k
		if h <= n:   # (the first half, key.x -> middle: its own order)
			extra.append([users[0][0], ga, u1[0][0], _grid_at(fc, u1[0], h1, h, n)])
		if h >= n:   # (the second half, key.y -> middle in its own order)
			extra.append([users[0][0], ga, u2[0][0], _grid_at(fc, u2[0], h2, n - (h - n), n)])


# --- edge curves ---------------------------------------------------------------------------------------------------

## Edge (mn, mx)'s n+1 samples by arc length from point mn to point mx (ec_curve: lines, Bézier paths, exact arcs;
## AUTO edges' handles from the loop's neighbours - ECC.of): [positions, tangents (dC/dx with x the share of the arc
## length: the unit tangent times the length), length]. The ends are the points themselves (the same floats).
static func edge_samples(o: Dictionary, mn: int, mx: int, n: int, _adj := {}) -> Array:
	var pts: PackedVector3Array = o["p"]
	var a := pts[mn]
	var b := pts[mx]
	if not (o.get("e", {}) as Dictionary).has(Vector2i(mn, mx)):   # (no record: a plain line - most edges; no curve to ask)
		var lp := PackedVector3Array()
		var lt := PackedVector3Array()
		lp.resize(n + 1)
		lt.resize(n + 1)
		for k in n + 1:
			lp[k] = a.lerp(b, float(k) / n)
			lt[k] = b - a
		lp[0] = a
		lp[n] = b
		return [lp, lt, a.distance_to(b)]
	var e := ECC.of(o, mn, mx)
	var pos := PackedVector3Array()
	var tan := PackedVector3Array()
	pos.resize(n + 1)
	tan.resize(n + 1)
	var kind := int(e.get("k", ECC.LINE))
	var bez := kind == ECC.BEZIER and not ECC.spans(e, a, b).is_empty()
	var tb := ECC.table(e, a, b) if bez else {}
	var fr := ECC.arc_frame(a, b, (e["c"] as PackedVector3Array)[0]) if kind == ECC.ARC and (e.get("c", PackedVector3Array()) as PackedVector3Array).size() == 1 else {}
	var total := float((tb["s"] as PackedFloat64Array)[-1]) if bez else (float(fr["r"]) * float(fr["ang"]) if not fr.is_empty() else ECC.length(e, a, b))   # (a Bezier's: its table's - not measured twice)
	if kind == ECC.LINE or kind == ECC.ARC and fr.is_empty():
		var d := b - a
		for k in n + 1:
			pos[k] = a.lerp(b, float(k) / n)
			tan[k] = d
	elif not fr.is_empty():   # (an arc: its circle worked out once - ECC.point / tangent would each time)
		var ang := float(fr["ang"])
		var r := float(fr["r"])
		var ctr: Vector3 = fr["ctr"]
		var u: Vector3 = fr["u"]
		var v: Vector3 = fr["v"]
		for k in n + 1:
			var x := ang * float(k) / n
			pos[k] = ctr + (u * cos(x) + v * sin(x)) * r
			tan[k] = (v * cos(x) - u * sin(x)) * total
	else:
		for k in n + 1:
			var x := float(k) / n
			var t := ECC._t_of(tb, x) if bez else x
			pos[k] = ECC.point(e, a, b, t)
			var d := ECC.tangent(e, a, b, t)
			tan[k] = d.normalized() * total if d.length_squared() > 1e-24 else (b - a)
	pos[0] = a
	pos[n] = b
	return [pos, tan, total]


# --- patches -------------------------------------------------------------------------------------------------------

## The edge from point x to point y as [positions, tangents] running that way (the table keeps both ways).
static func _dir(etab: Dictionary, x: int, y: int) -> Array:
	var t: Array = etab[_ek(x, y)]
	if x < y:
		return [t[0], t[1]]
	if t.size() < 5:   # (the other way made once: the edge's second face asks for it too)
		var p: PackedVector3Array = (t[0] as PackedVector3Array).duplicate()
		var d: PackedVector3Array = (t[1] as PackedVector3Array).duplicate()
		p.reverse()
		d.reverse()
		for k in d.size():
			d[k] = -d[k]
		t.append(p)
		t.append(d)
	return [t[3], t[4]]


## The face's four boundary curves in patch terms: C0(u) = c0->c1 (v=0), C1(u) = c3->c2 (v=1), D0(v) = c0->c3 (u=0),
## D1(v) = c1->c2 (u=1). [C0, C0', C1, C1', D0, D0', D1, D1'].
static func _bounds(fc: PackedInt32Array, f: int, etab: Dictionary) -> Array:
	var c0 := fc[f * 4]
	var c1 := fc[f * 4 + 1]
	var c2 := fc[f * 4 + 2]
	var c3 := fc[f * 4 + 3]
	var s0 := _dir(etab, c0, c1)
	var s1 := _dir(etab, c1, c2)
	var s2 := _dir(etab, c3, c2)
	var s3 := _dir(etab, c0, c3)
	return [s0[0], s0[1], s2[0], s2[1], s3[0], s3[1], s1[0], s1[1]]


## The bilinearly blended Coons patch of face `f` into pos/du/dv (its grid at f*(n+1)^2): borders copied from the edge
## samples, the inside S = (1-v)C0 + vC1 + (1-u)D0 + uD1 - bilinear(corners); dS/du and dS/dv exact.
static func _patch(fc: PackedInt32Array, f: int, n: int, etab: Dictionary, pos: PackedVector3Array,
		du: PackedVector3Array, dv: PackedVector3Array) -> void:
	var bd := _bounds(fc, f, etab)
	var C0: PackedVector3Array = bd[0]
	var C0d: PackedVector3Array = bd[1]
	var C1: PackedVector3Array = bd[2]
	var C1d: PackedVector3Array = bd[3]
	var D0: PackedVector3Array = bd[4]
	var D0d: PackedVector3Array = bd[5]
	var D1: PackedVector3Array = bd[6]
	var D1d: PackedVector3Array = bd[7]
	var p00 := C0[0]
	var p10 := C0[n]
	var p01 := C1[0]
	var p11 := C1[n]
	var base := f * (n + 1) * (n + 1)
	var inv := 1.0 / n
	for j in n + 1:
		var v := j * inv
		for i in n + 1:
			var u := i * inv
			var g := base + j * (n + 1) + i
			var p: Vector3
			if j == 0:
				p = C0[i]
			elif j == n:
				p = C1[i]
			elif i == 0:
				p = D0[j]
			elif i == n:
				p = D1[j]
			else:
				p = C0[i] * (1.0 - v) + C1[i] * v + D0[j] * (1.0 - u) + D1[j] * u \
					- (p00 * ((1.0 - u) * (1.0 - v)) + p10 * (u * (1.0 - v)) + p01 * ((1.0 - u) * v) + p11 * (u * v))
			pos[g] = p
			du[g] = C0d[i] * (1.0 - v) + C1d[i] * v - D0[j] + D1[j] - ((p10 - p00) * (1.0 - v) + (p11 - p01) * v)
			dv[g] = C1[i] - C0[i] + D0d[j] * (1.0 - u) + D1d[j] * u - ((p01 - p00) * (1.0 - u) + (p11 - p10) * u)


## Hermite blends: h0 (1 at 0), h1 (1 at 1), g0 (slope 1 at 0), g1 (slope 1 at 1); and their derivatives.
static func _herm(t: float) -> Array:
	var t2 := t * t
	var t3 := t2 * t
	return [2.0 * t3 - 3.0 * t2 + 1.0, 3.0 * t2 - 2.0 * t3, t3 - 2.0 * t2 + t, t3 - t2]


static func _herm_d(t: float) -> Array:
	var t2 := t * t
	return [6.0 * t2 - 6.0 * t, 6.0 * t - 6.0 * t2, 3.0 * t2 - 4.0 * t + 1.0, 3.0 * t2 - 2.0 * t]


## Every face side's cross-boundary derivative (the patch's slope leaving the side, inwards), per edge sample in the
## edge's own order (mn -> mx): from the face's bilinear Coons patch, then at a smooth edge between two faces averaged
## so the two are exactly opposite (tangent continuity). {Vector2i(face, side): PackedVector3Array (n+1)}.
static func _cross_table(o: Dictionary, fc: PackedInt32Array, nf: int, n: int, etab: Dictionary, adj: Dictionary) -> Dictionary:
	var own := {}
	var far := {}   # (each side's opposite side, in the side's running order: where the face's lines across it go)
	var near := {}   # (each side's own samples, in its running order)
	for f in nf:
		var bd := _bounds(fc, f, etab)
		var C0: PackedVector3Array = bd[0]
		var C1: PackedVector3Array = bd[2]
		var D0: PackedVector3Array = bd[4]
		var D0d: PackedVector3Array = bd[5]
		var D1: PackedVector3Array = bd[6]
		var D1d: PackedVector3Array = bd[7]
		var C0d: PackedVector3Array = bd[1]
		var C1d: PackedVector3Array = bd[3]
		var p00 := C0[0]
		var p10 := C0[n]
		var p01 := C1[0]
		var p11 := C1[n]
		# Sv along v=0 (inwards from side 0) and v=1 (outwards from side 2); Su along u=0 (in from side 3) and u=1 (out
		# from side 1) - as the bilinear patch has them
		var sv0 := PackedVector3Array()
		var sv1 := PackedVector3Array()
		var su0 := PackedVector3Array()
		var su1 := PackedVector3Array()
		for k in n + 1:
			var t := float(k) / n
			sv0.append(C1[k] - C0[k] + D0d[0] * (1.0 - t) + D1d[0] * t - ((p01 - p00) * (1.0 - t) + (p11 - p10) * t))
			sv1.append(C1[k] - C0[k] + D0d[n] * (1.0 - t) + D1d[n] * t - ((p01 - p00) * (1.0 - t) + (p11 - p10) * t))
			su0.append(C0d[0] * (1.0 - t) + C1d[0] * t - D0[k] + D1[k] - ((p10 - p00) * (1.0 - t) + (p11 - p01) * t))
			su1.append(C0d[n] * (1.0 - t) + C1d[n] * t - D0[k] + D1[k] - ((p10 - p00) * (1.0 - t) + (p11 - p01) * t))
		# inwards, in the side's running order (corner s -> s+1)
		own[Vector2i(f, 0)] = sv0   # (side 0 runs with u: as is)
		own[Vector2i(f, 1)] = _neg(su1)   # (side 1 runs with v; inwards is -u)
		var s2 := _neg(sv1)
		s2.reverse()   # (side 2 runs against u)
		own[Vector2i(f, 2)] = s2
		var s3 := su0.duplicate()
		s3.reverse()   # (side 3 runs against v)
		own[Vector2i(f, 3)] = s3
		far[Vector2i(f, 0)] = C1
		far[Vector2i(f, 1)] = D0
		var f2 := C0.duplicate()
		f2.reverse()
		far[Vector2i(f, 2)] = f2
		var f3 := D1.duplicate()
		f3.reverse()
		far[Vector2i(f, 3)] = f3
		near[Vector2i(f, 0)] = C0
		near[Vector2i(f, 1)] = D1
		var n2 := C1.duplicate()
		n2.reverse()
		near[Vector2i(f, 2)] = n2
		var n3 := D0.duplicate()
		n3.reverse()
		near[Vector2i(f, 3)] = n3
	# smooth edges between two faces: each side's inward slope made the exact opposite of the other's
	var fe := o.get("e", {}) as Dictionary
	var out := own.duplicate()
	for e: Vector2i in adj["edges"]:
		var users: Array = adj["edges"][e]
		if users.size() != 2:
			continue
		if int((fe.get(e, {}) as Dictionary).get("s", 0)) & (SHARP | SEAM):
			continue
		var fa: Array = users[0]
		var fb: Array = users[1]
		var ka := Vector2i(fa[0], fa[1])
		var kb := Vector2i(fb[0], fb[1])
		var da: PackedVector3Array = own[ka]
		var db: PackedVector3Array = own[kb].duplicate()
		db.reverse()   # (the two faces run a shared edge in opposite directions)
		# The ECurves guide the lines across (the user, 2026-12-10: "ecurves should be the guide for the mesh topology"): a
		# line crossing the edge heads along the curve through the far side of one face, the edge and the far side of the
		# other (Bessel's tangent: each side weighed by the other's width - a narrow face beside a wide one doesn't
		# overshoot), and each face's slope is as long as that face is wide - the two exactly opposite in direction
		# (smooth across), neither pushing its face past where its own far side lies (the V-shaped rows the averaged
		# slope made: a narrow face given half a wide one's reach, bent back sharply just inside the edge).
		var fa_far: PackedVector3Array = far[ka]
		var fb_far: PackedVector3Array = (far[kb] as PackedVector3Array).duplicate()
		fb_far.reverse()
		var ne: PackedVector3Array = near[ka]
		var na := PackedVector3Array()
		na.resize(n + 1)
		var nb := PackedVector3Array()
		nb.resize(n + 1)
		for k in n + 1:
			var xa := fa_far[k] - ne[k]
			var xb := fb_far[k] - ne[k]
			var wa := xa.length()
			var wb := xb.length()
			if wa < 1e-12 or wb < 1e-12:
				var m := (da[k] - db[k]) * 0.5
				na[k] = m
				nb[n - k] = -m
				continue
			var dir := (xa * (wb / wa) - xb * (wa / wb)) / (wa + wb)
			if dir.length_squared() < 1e-24:
				dir = xa / wa
			dir = dir.normalized()
			na[k] = dir * wa
			nb[n - k] = -dir * wb
		# (the corners keep their own: there the cross slope is the neighbouring side's tangent - the boundary must agree)
		na[0] = da[0]
		na[n] = da[n]
		nb[0] = own[kb][0]
		nb[n] = own[kb][n]
		out[ka] = na
		out[kb] = nb
	return out


static func _neg(a: PackedVector3Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	o.resize(a.size())
	for k in a.size():
		o[k] = -a[k]
	return o


## Finite-difference slope of a sampled curve along its parameter (0..1 over n steps).
static func _slope(a: PackedVector3Array, n: int) -> PackedVector3Array:
	var o := PackedVector3Array()
	o.resize(n + 1)
	for k in n + 1:
		var lo := maxi(k - 1, 0)
		var hi := mini(k + 1, n)
		o[k] = (a[hi] - a[lo]) * (float(n) / (hi - lo))
	return o


## The bicubically blended Coons patch (smooth objects): S = Lu + Lv - Luv with Hermite blends of the boundary curves
## and their cross-boundary slopes (_cross_table); the tensor term from the same corner data, so the borders are
## the edge samples exactly.
static func _patch_cubic(fc: PackedInt32Array, f: int, n: int, etab: Dictionary, cross: Dictionary, pos: PackedVector3Array,
		du: PackedVector3Array, dv: PackedVector3Array) -> void:
	var bd := _bounds(fc, f, etab)
	var C0: PackedVector3Array = bd[0]
	var C0d: PackedVector3Array = bd[1]
	var C1: PackedVector3Array = bd[2]
	var C1d: PackedVector3Array = bd[3]
	var D0: PackedVector3Array = bd[4]
	var D0d: PackedVector3Array = bd[5]
	var D1: PackedVector3Array = bd[6]
	var D1d: PackedVector3Array = bd[7]
	# the slopes in patch terms: Tv0(u) = dS/dv on v=0, Tv1(u) on v=1, Tu0(v) = dS/du on u=0, Tu1(v) on u=1
	var Tv0: PackedVector3Array = cross[Vector2i(f, 0)]
	var Tu1 := _neg(cross[Vector2i(f, 1)])
	var Tv1 := _neg(cross[Vector2i(f, 2)])
	Tv1.reverse()
	var Tu0: PackedVector3Array = (cross[Vector2i(f, 3)] as PackedVector3Array).duplicate()
	Tu0.reverse()
	var Tv0d := _slope(Tv0, n)
	var Tv1d := _slope(Tv1, n)
	var Tu0d := _slope(Tu0, n)
	var Tu1d := _slope(Tu1, n)
	# corner data for the tensor term: M[a][b], a over the u-blends (h0 h1 g0 g1), b over the v-blends - positions and
	# slopes; the twists (a, b both slopes) Gregory's: each corner's blended from the two sides' own twist by the
	# distance to them, so every border's cross slope is the cross table's exactly (two sides disagreeing about a
	# corner's twist - the usual case - don't spoil the tangent continuity)
	var M := [[C0[0], C1[0], Tv0[0], Tv1[0]],
		[C0[n], C1[n], Tv0[n], Tv1[n]],
		[Tu0[0], Tu0[n], Vector3.ZERO, Vector3.ZERO],
		[Tu1[0], Tu1[n], Vector3.ZERO, Vector3.ZERO]]
	# [a, b, A (the v-side's twist), B (the u-side's), x is v (else 1-v), y is u (else 1-u)]
	var tws := [[2, 2, Tv0d[0], Tu0d[0], true, true], [3, 2, Tv0d[n], Tu1d[0], true, false],
		[2, 3, Tv1d[0], Tu0d[n], false, true], [3, 3, Tv1d[n], Tu1d[n], false, false]]
	var base := f * (n + 1) * (n + 1)
	var inv := 1.0 / n
	var hv := []
	var hvd := []
	for j in n + 1:
		hv.append(_herm(j * inv))
		hvd.append(_herm_d(j * inv))
	for i in n + 1:
		var u := i * inv
		var hu: Array = _herm(u)
		var hud: Array = _herm_d(u)
		for j in n + 1:
			var v := j * inv
			var hj: Array = hv[j]
			var hjd: Array = hvd[j]
			var g := base + j * (n + 1) + i
			var lu: Vector3 = D0[j] * hu[0] + D1[j] * hu[1] + Tu0[j] * hu[2] + Tu1[j] * hu[3]
			var lv: Vector3 = C0[i] * hj[0] + C1[i] * hj[1] + Tv0[i] * hj[2] + Tv1[i] * hj[3]
			var luv := Vector3.ZERO
			var luv_u := Vector3.ZERO
			var luv_v := Vector3.ZERO
			for a in 4:
				for b in 4:
					if a >= 2 and b >= 2:
						continue
					var m: Vector3 = M[a][b]
					luv += m * (hu[a] * hj[b])
					luv_u += m * (hud[a] * hj[b])
					luv_v += m * (hu[a] * hjd[b])
			for tw: Array in tws:
				var a: int = tw[0]
				var b: int = tw[1]
				var A: Vector3 = tw[2]
				var B: Vector3 = tw[3]
				var x := v if tw[4] else 1.0 - v
				var y := u if tw[5] else 1.0 - u
				var sx := 1.0 if tw[4] else -1.0
				var sy := 1.0 if tw[5] else -1.0
				var s := x + y
				var t: Vector3
				var t_u := Vector3.ZERO
				var t_v := Vector3.ZERO
				if s < 1e-9:
					t = (A + B) * 0.5
				else:
					t = (A * x + B * y) / s
					t_v = (A - B) * (y / (s * s)) * sx
					t_u = (B - A) * (x / (s * s)) * sy
				luv += t * (hu[a] * hj[b])
				luv_u += t * (hud[a] * hj[b]) + t_u * (hu[a] * hj[b])
				luv_v += t * (hu[a] * hjd[b]) + t_v * (hu[a] * hj[b])
			var p: Vector3
			if j == 0:
				p = C0[i]
			elif j == n:
				p = C1[i]
			elif i == 0:
				p = D0[j]
			elif i == n:
				p = D1[j]
			else:
				p = lu + lv - luv
			pos[g] = p
			var lu_u: Vector3 = D0[j] * hud[0] + D1[j] * hud[1] + Tu0[j] * hud[2] + Tu1[j] * hud[3]
			var lv_u: Vector3 = C0d[i] * hj[0] + C1d[i] * hj[1] + Tv0d[i] * hj[2] + Tv1d[i] * hj[3]
			var lu_v: Vector3 = D0d[j] * hu[0] + D1d[j] * hu[1] + Tu0d[j] * hu[2] + Tu1d[j] * hu[3]
			var lv_v: Vector3 = C0[i] * hjd[0] + C1[i] * hjd[1] + Tv0[i] * hjd[2] + Tv1[i] * hjd[3]
			du[g] = lu_u + lv_u - luv_u
			dv[g] = lu_v + lv_v - luv_v


# --- normals -------------------------------------------------------------------------------------------------------

## Every grid vertex's normal: dS/du x dS/dv, then averaged among the copies of one place that are joined by smooth
## edges (not sharp, not a seam, the same material and family) - along an edge, and round a point that isn't a corner.
static func _normals(o: Dictionary, fc: PackedInt32Array, nf: int, n: int, du: PackedVector3Array, dv: PackedVector3Array,
		adj: Dictionary, fnum: PackedInt32Array, fglass: PackedByteArray, split_mat: bool, extra := []) -> PackedVector3Array:
	var V := (n + 1) * (n + 1)
	var nrm := PackedVector3Array()
	nrm.resize(nf * V)
	for f in nf:
		var fnrm := _face_normal(o, fc, f)
		for g in V:
			var a := du[f * V + g]
			var b := dv[f * V + g]
			var c := a.cross(b)
			# (a straight corner - an edge split in its middle - has no direction of its own, only rounding noise: the face's)
			nrm[f * V + g] = c.normalized() if c.length_squared() > maxf(1e-24, 4e-4 * a.length_squared() * b.length_squared()) else fnrm
	var par := PackedInt32Array()
	par.resize(nf * V)
	for i in par.size():
		par[i] = i
	var pf: PackedByteArray = o.get("pf", PackedByteArray())
	var fe := o.get("e", {}) as Dictionary
	var joined := false
	for e: Vector2i in adj["edges"]:
		var users: Array = adj["edges"][e]
		if users.size() < 2:
			continue
		if int((fe.get(e, {}) as Dictionary).get("s", 0)) & (SHARP | SEAM):
			continue
		var fa: int = users[0][0]
		var fb: int = users[1][0]
		if fglass[fa] != fglass[fb] or (split_mat and fnum[fa] != fnum[fb]):
			continue
		for k in n + 1:
			if k == 0 and e.x < pf.size() and pf[e.x] & CORNER:
				continue
			if k == n and e.y < pf.size() and pf[e.y] & CORNER:
				continue
			var ga := fa * V + _grid_at(fc, users[0], e, k, n)
			var gb := fb * V + _grid_at(fc, users[1], e, k, n)
			_union(par, ga, gb)
			joined = true
	for pr: Array in extra:   # ([face a, grid a, face b, grid b]: n-gon sides - the caller checked flags and materials)
		var fa: int = pr[0]
		var fb: int = pr[2]
		if fglass[fa] != fglass[fb] or (split_mat and fnum[fa] != fnum[fb]):
			continue
		_union(par, fa * V + int(pr[1]), fb * V + int(pr[3]))
		joined = true
	if not joined:
		return nrm
	var acc := {}
	for i in par.size():
		var r := _find(par, i)
		if r != i:
			acc[r] = (acc.get(r, nrm[r]) as Vector3) + nrm[i]
	var out := nrm.duplicate()
	for i in par.size():
		var r := _find(par, i)
		if acc.has(r):
			var s: Vector3 = acc[r]
			out[i] = s.normalized() if s.length_squared() > 1e-24 else nrm[i]
	return out


## The grid index on face users[0] of edge e's sample k (k from e.x to e.y).
static func _grid_at(fc: PackedInt32Array, fs: Array, e: Vector2i, k: int, n: int) -> int:
	var f: int = fs[0]
	var s: int = fs[1]
	var t := k if fc[f * 4 + s] == e.x else n - k
	match s:
		0: return t
		1: return t * (n + 1) + n
		2: return n * (n + 1) + (n - t)
		_: return (n - t) * (n + 1)


static func _face_normal(o: Dictionary, fc: PackedInt32Array, f: int) -> Vector3:
	var p: PackedVector3Array = o["p"]
	var a := p[fc[f * 4]]
	var b := p[fc[f * 4 + 1]]
	var c := p[fc[f * 4 + 2]]
	var d := p[fc[f * 4 + 3]]
	var nn := (c - a).cross(d - b)
	return nn.normalized() if nn.length_squared() > 1e-24 else Vector3.UP


static func _find(par: PackedInt32Array, x: int) -> int:
	while par[x] != x:
		par[x] = par[par[x]]
		x = par[x]
	return x


static func _union(par: PackedInt32Array, a: int, b: int) -> void:
	var ra := _find(par, a)
	var rb := _find(par, b)
	if ra != rb:
		if ra < rb:
			par[rb] = ra
		else:
			par[ra] = rb


# --- triangles and LODs --------------------------------------------------------------------------------------------

## Triangles for `m` face grids of (n+1)^2 vertices, every `step`-th row and column (step 1: the full grid; 2^k: LOD
## k): each grid quad along its shorter diagonal, wound for Godot's front faces (clockwise seen from outside - the
## cage's faces go counter-clockwise).
static func _indices(m: int, n: int, step: int, vp: PackedVector3Array) -> PackedInt32Array:
	var V := (n + 1) * (n + 1)
	var c := n / step
	var idx := PackedInt32Array()
	idx.resize(m * c * c * 6)
	var w := 0
	for fi in m:
		var base := fi * V
		for jj in c:
			for ii in c:
				var i := ii * step
				var j := jj * step
				var q00 := base + j * (n + 1) + i
				var q10 := q00 + step
				var q01 := q00 + step * (n + 1)
				var q11 := q01 + step
				if vp[q00].distance_squared_to(vp[q11]) <= vp[q10].distance_squared_to(vp[q01]):
					idx[w] = q00; idx[w + 1] = q11; idx[w + 2] = q10
					idx[w + 3] = q00; idx[w + 4] = q01; idx[w + 5] = q11
				else:
					idx[w] = q00; idx[w + 1] = q01; idx[w + 2] = q10
					idx[w + 3] = q10; idx[w + 4] = q01; idx[w + 5] = q11
				w += 6
	return idx


static func _flip(idx: PackedInt32Array) -> void:
	for k in range(0, idx.size(), 3):
		var t := idx[k + 1]
		idx[k + 1] = idx[k + 2]
		idx[k + 2] = t


## The level LODs: k = 1..level, every 2^k-th row and column over the same vertices; each keyed by its error - the
## farthest a dropped vertex is from the coarser grid's bilinear surface there (strictly growing; > 0).
static func _lods(m: int, n: int, level: int, vp: PackedVector3Array) -> Dictionary:
	var V := (n + 1) * (n + 1)
	var lods := {}
	var prev := 0.0
	var size := 1e-6
	if vp.size() > 0:
		var bb := AABB(vp[0], Vector3.ZERO)
		for p in vp:
			bb = bb.expand(p)
		size = maxf(bb.get_longest_axis_size(), 1e-6)
	for k in range(1, level + 1):
		var step := 1 << k
		var err := 0.0
		for fi in m:
			var base := fi * V
			for j in n + 1:
				var j0 := (j / step) * step
				var j1 := mini(j0 + step, n)
				var fv := 0.0 if j1 == j0 else float(j - j0) / (j1 - j0)
				for i in n + 1:
					if i % step == 0 and j % step == 0:
						continue
					var i0 := (i / step) * step
					var i1 := mini(i0 + step, n)
					var fu := 0.0 if i1 == i0 else float(i - i0) / (i1 - i0)
					var a := vp[base + j0 * (n + 1) + i0]
					var b := vp[base + j0 * (n + 1) + i1]
					var c := vp[base + j1 * (n + 1) + i0]
					var d := vp[base + j1 * (n + 1) + i1]
					var q := a.lerp(b, fu).lerp(c.lerp(d, fu), fv)
					err = maxf(err, q.distance_to(vp[base + j * (n + 1) + i]))
		err = maxf(err, maxf(prev * 1.001, size * 1e-5))
		prev = err
		lods[err] = _indices(m, n, step, vp)
	return lods


# --- mirror --------------------------------------------------------------------------------------------------------

## `o` with its mirror made real (ec_object.mirrored: the cage mirrored across the object's own planes, faces wound
## back, points on a plane welded).
static func mirrored(o: Dictionary) -> Dictionary:
	return ECO.mirrored(o)


# --- materials -----------------------------------------------------------------------------------------------------

static var _mats: Variant = null   # (ec_materials.gd once it's there - track C3's; false while it isn't)
static var _mats_at := 0
static var _fallback := {}
static var _fallback_lock := Mutex.new()


static func _registry() -> Variant:
	# (workers mesh at once: the first look-up loads the script under the lock - two loads racing crashed the engine)
	_fallback_lock.lock()
	if _mats == null or (_mats is bool and Time.get_ticks_msec() - _mats_at > 2000):
		_mats_at = Time.get_ticks_msec()
		var r: Script = load(_MAT_PATH) if ResourceLoader.exists(_MAT_PATH) else null
		_mats = r if r != null and r.can_instantiate() else false   # (one that doesn't compile: as if it weren't there)
	var out: Variant = _mats if not (_mats is bool) else null
	_fallback_lock.unlock()
	return out


## A material id's permanent number (ec_materials.number_of); before that registry exists, a number of its own.
static func number_of(id: String) -> int:
	var r: Variant = _registry()
	if r != null:
		return int(r.number_of(id))
	_fallback_lock.lock()
	if not _fallback.has(id):
		_fallback[id] = _fallback.size()
	var k: int = _fallback[id]
	_fallback_lock.unlock()
	return k


## "glass" or "opaque": the registry's (ec_materials.is_glass) when it's there, else by the id.
static func family_of(id: String) -> String:
	var r: Variant = _registry()
	if r != null:
		return GLASS if bool(r.is_glass(id)) else OPAQUE
	return GLASS if id.begins_with("glass") or id.ends_with(".glass") or id.ends_with(".canopy") else OPAQUE


## The registry's table version (part of every key: a redefined material misses the old meshes).
static func table_version() -> int:
	var r: Variant = _registry()
	return int(r.table_version()) if r != null else 0


# --- keys ----------------------------------------------------------------------------------------------------------

## The object's mesh key: ec_object.key (an md5 of what the mesh is made from - not its id, name, state or place - and
## MESHER_V) salted with the material table's version and the options that change the output.
static func key(o: Dictionary, opts := {}) -> String:
	var salt := "%d|%s|%s|%s|%s" % [table_version(), opts.get("level", -1), opts.get("xf", Transform3D()), opts.get("lods", true),
		opts.get("bones", PackedStringArray())] + ("|nosplit" if not bool(opts.get("split_material", true)) else "")
	return ECO.key(o, salt)


static func _md5(b: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(b)
	return h.finish().hex_encode()


## A layer's key: its members' keys, states and places, and the boolean code's version.
static func layer_key(object_keys: Array, states: Array, xfs: Array, bool_v: int) -> String:
	return _md5(var_to_bytes([object_keys, states, xfs, bool_v, MESHER_V]))


# --- models --------------------------------------------------------------------------------------------------------

## A model (ECM) meshed: its visible layers (ec_model.flatten: weights blended, hidden objects out) each mesh_layer'd;
## static layers (no `part`) also merged into `merged` (model space: each layer by its xf); moving ones stay in their
## layers' space. opts: as mesh_object's, plus threads (default true), weights.
static func mesh_model(ecm: Dictionary, opts := {}) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var ECM: GDScript = load("res://scripts/world/ecurve/ec_model.gd")
	var out_layers := []
	var objects := 0
	for L: Dictionary in ECM.flatten(ecm, {"weights": opts.get("weights", {})}):
		out_layers.append(mesh_layer(L, opts))
		objects += (L["objects"] as Array).size()
	var stat := []
	for L: Dictionary in out_layers:
		if str(L["part"]) == "":
			stat.append(L)
	return {"layers": out_layers, "merged": merge(stat), "stats": {"objects": objects, "us": Time.get_ticks_usec() - t0}}


## The options mesh_object gets for object `o` in a layer (its place in the layer).
## `o` (a copy) with every side of every face a sharp edge: no normal averaged across any.
static func _flat(o: Dictionary) -> Dictionary:
	var c := ECO.copy(o)
	var e: Dictionary = c["e"]
	var F: PackedInt32Array = c.get("f", PackedInt32Array())
	var rings: Array = []
	for q in F.size() / 4:
		rings.append(F.slice(q * 4, q * 4 + 4))
	var NG: PackedInt32Array = c.get("ng", PackedInt32Array())
	var NGC: PackedInt32Array = c.get("ngc", PackedInt32Array())
	var s := 0
	for n in NGC:
		rings.append(NG.slice(s, s + n))
		s += n
	for r: PackedInt32Array in rings:
		for i in r.size():
			var k := ECO.ekey(r[i], r[(i + 1) % r.size()])
			var was: Dictionary = e.get(k, {"k": ECO.LINE, "c": PackedVector3Array(), "s": 0})
			e[k] = {"k": int(was.get("k", 0)), "c": was.get("c", PackedVector3Array()), "s": int(was.get("s", 0)) | ECO.SHARP}
	c["e"] = e
	return c


static func object_opts(o: Dictionary, opts := {}) -> Dictionary:
	var oo := {"xf": o.get("xf", Transform3D())}
	if o.has("split_material"):   # (an object's own word: false - its normals smooth across its paint, a ship's skin)
		oo["split_material"] = bool(o["split_material"])
	for k in ["level", "lods", "bones", "split_material"]:
		if opts.has(k):
			oo[k] = opts[k]
	return oo


## A layer's key before meshing it (what mesh_layer's result carries): its objects' keys, states and places.
static func layer_key_of(L: Dictionary, opts := {}) -> String:
	var EB: GDScript = load("res://scripts/world/ecurve/ec_bool.gd")
	var keys := []
	var states := []
	var xfs := []
	for o: Dictionary in L.get("objects", []):
		keys.append(key(o, object_opts(o, opts)))
		states.append(int(o.get("state", 0)))
		xfs.append(o.get("xf", Transform3D()))
	return layer_key(keys, states, xfs, int(EB.BOOL_V))


## One layer ({id, name, part, pivot, xf, objects} - as ec_model.flatten gives it) meshed: its objects (a worker task
## each when opts.threads, default true) placed by their `xf`, then its booleans (ec_bool.layer). {id, name, part, pivot,
## xf, surfaces, aabb, refused, ignored, error, bool_us, key}.
static func mesh_layer(L: Dictionary, opts := {}) -> Dictionary:
	var EB: GDScript = load("res://scripts/world/ecurve/ec_bool.gd")
	var objs: Array = L.get("objects", [])
	var res := []
	res.resize(objs.size())
	var one := func(i: int) -> void:
		var o: Dictionary = objs[i]
		res[i] = mesh_object(o, object_opts(o, opts))
	if bool(opts.get("threads", true)) and objs.size() > 1:
		Jobs.side_by_side(objs.size(), one, "ECurve mesher")
	else:
		for i in objs.size():
			one.call(i)
	var states := []
	var keys := []
	var xfs := []
	for i in objs.size():
		states.append(int((objs[i] as Dictionary).get("state", 0)))
		keys.append(res[i]["key"])
		xfs.append((objs[i] as Dictionary).get("xf", Transform3D()))
	var b: Dictionary = EB.layer(res, states, null)
	return {"id": str(L.get("id", "")), "name": str(L.get("name", "")), "part": str(L.get("part", "")), "pivot": L.get("pivot", {}),
		"xf": L.get("xf", Transform3D()), "surfaces": b["surfaces"], "aabb": _aabb_of(b["surfaces"]), "refused": b.get("refused", []),
		"ignored": b.get("ignored", []), "error": b.get("error", ""), "bool_us": b.get("us", {}),
		"key": layer_key(keys, states, xfs, int(EB.BOOL_V))}


## Layers' surfaces merged into one opaque and one glass surface (each placed by its layer's xf). LODs are kept only
## when every piece has the same number of them (their errors: the largest of each). {surfaces, aabb}.
static func merge(layers: Array) -> Dictionary:
	var by := {OPAQUE: [], GLASS: []}
	for L: Dictionary in layers:
		var xf: Transform3D = L.get("xf", Transform3D())
		for s: Dictionary in L["surfaces"]:
			by[str(s["family"])].append([s, xf])
	var out := []
	for fam in [OPAQUE, GLASS]:
		var list: Array = by[fam]
		if list.is_empty():
			continue
		if list.size() == 1 and list[0][1] == Transform3D():
			out.append(list[0][0])
			continue
		out.append(_concat(list, fam))
	return {"surfaces": out, "aabb": _aabb_of(out)}


static func _concat(list: Array, fam: String) -> Dictionary:
	var keys := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR,
		Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	# a channel is kept when every piece has it (else dropped: bones on some pieces only can't be drawn as one)
	var has := {}
	for k in keys:
		has[k] = true
		for it in list:
			if (it[0]["arrays"] as Array)[k] == null:
				has[k] = false
	for k in keys:
		if has[k]:
			arrays[k] = (list[0][0]["arrays"] as Array)[k].duplicate()
			arrays[k].clear()
	var idx := PackedInt32Array()
	var nl := -1
	for it in list:
		var nlod := (it[0]["lods"] as Dictionary).size()
		nl = nlod if nl < 0 else (nl if nl == nlod else 0)
	var lod_idx := []
	var lod_err := []
	for q in maxi(nl, 0):
		lod_idx.append(PackedInt32Array())
		lod_err.append(0.0)
	for it in list:
		var s: Dictionary = it[0]
		var xf: Transform3D = it[1]
		var a: Array = s["arrays"]
		var off: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if xf != Transform3D():
			var nb := xf.basis.inverse().transposed()
			var pv := PackedVector3Array()
			pv.resize(vp.size())
			for i in vp.size():
				pv[i] = xf * vp[i]
			arrays[Mesh.ARRAY_VERTEX].append_array(pv)
			var vn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var pn := PackedVector3Array()
			pn.resize(vn.size())
			for i in vn.size():
				pn[i] = (nb * vn[i]).normalized()
			arrays[Mesh.ARRAY_NORMAL].append_array(pn)
		else:
			arrays[Mesh.ARRAY_VERTEX].append_array(vp)
			arrays[Mesh.ARRAY_NORMAL].append_array(a[Mesh.ARRAY_NORMAL])
		for k in keys:
			if k != Mesh.ARRAY_VERTEX and k != Mesh.ARRAY_NORMAL and has[k]:
				arrays[k].append_array(a[k])
		var ia: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in ia:
			idx.append(i + off)
		if nl > 0:
			var lk := (s["lods"] as Dictionary).keys()
			lk.sort()
			for q in nl:
				var li: PackedInt32Array = s["lods"][lk[q]]
				for i in li:
					lod_idx[q].append(i + off)
				var sc := xf.basis.get_scale().abs()
				lod_err[q] = maxf(lod_err[q], float(lk[q]) * maxf(sc.x, maxf(sc.y, sc.z)))
	arrays[Mesh.ARRAY_INDEX] = idx
	var lods := {}
	var prev := 0.0
	for q in maxi(nl, 0):
		var e := maxf(lod_err[q], prev * 1.001 + 1e-9)
		lods[e] = lod_idx[q]
		prev = e
	return {"family": fam, "arrays": arrays, "lods": lods, "format": FORMAT}


static func _aabb_of(surfaces: Array) -> AABB:
	var bb := AABB()
	var first := true
	for s: Dictionary in surfaces:
		var vp: PackedVector3Array = (s["arrays"] as Array)[Mesh.ARRAY_VERTEX]
		for p in vp:
			if first:
				bb = AABB(p, Vector3.ZERO)
				first = false
			else:
				bb = bb.expand(p)
	return bb


## Surfaces as one ArrayMesh (any thread): each surface named by its family, its LODs handed to the engine. No
## materials (the caller sets the palette's: ec_build).
static func to_mesh(surfaces: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	for s: Dictionary in surfaces:
		var a: Array = s["arrays"]
		if a[Mesh.ARRAY_VERTEX] == null or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], s.get("lods", {}), int(s.get("format", FORMAT)))
		m.surface_set_name(m.get_surface_count() - 1, str(s["family"]))
	return m
