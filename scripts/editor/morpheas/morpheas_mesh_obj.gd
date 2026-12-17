extends RefCounted
## Mesh objects in Morpheas (2026-12-17, the user: "convert a procedural object to a mesh object, or an eCurve object to a
## mesh object ... in edit mode its own right-click menu ... all the known tools that go with mesh editing"): an object of
## the Layers tool like an ECurve object - the same ECO, tagged "mesh" (MESH_TAG) - whose cage IS its mesh: its polygons
## (quads in `f`, triangles and n-gons in `ng`), every edge straight, level 0 as converted. So the layers keep it, the
## recipe saves it, booleans take it and its Layers row has the same Mirror / Smooth / Level: Level its subdivision
## (0..4, the ECurve mesher's smooth patches when Smooth is on), Smooth its shading (off: every face flat - ec_mesher.gd).
## Edit mode (Tab) is the mesh editor's own (MeshEditor.enter_edit - EditMesh: extrude, inset, fillet, loop cut, merge,
## dissolve...) on its polygons as a plain mesh (edit_mesh_of: the faces kept exactly), written back when it's left
## (from_edit). No class name (live reload): `load("res://scripts/editor/morpheas/morpheas_mesh_obj.gd")`.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const MESH_TAG := "mesh"
## Node meta while a mesh object is in the mesh editor's Edit mode: its ECO as it went in.
const EDITING := "mesh_obj_editing"
const WELD := 1e4   # (points welded at 0.1 mm)


static func is_mesh(o: Dictionary) -> bool:
	return MESH_TAG in PackedStringArray(o.get("tags", PackedStringArray()))


## Node `n` an object of the Layers tool that's a mesh object.
static func is_mesh_node(n: Variant) -> bool:
	if n == null or not is_instance_valid(n) or not n is MeshInstance3D:
		return false
	if not (n as Node).has_meta("eco"):   # (get_meta with a null default still errs)
		return false
	var o: Variant = (n as Node).get_meta("eco")
	return o is Dictionary and is_mesh(o)


static func tagged(o: Dictionary) -> Dictionary:
	var t := PackedStringArray(o.get("tags", PackedStringArray()))
	if not MESH_TAG in t:
		t.append(MESH_TAG)
	o["tags"] = t
	return o


## A mesh object (an ECO tagged "mesh") from `m`'s triangle surfaces (in the object's own space): its points welded,
## two triangles across their longest side one quad, the rest triangles; edges where the shading breaks (two normals at
## a point) marked sharp; each face's material slot by `slot_of(surface, first vertex's CUSTOM0)` - the ECurve mesher's
## face index there (-1: none) - else its surface's. `base`: the object it replaces (id, name, state, place, mats...).
static func from_mesh(m: Mesh, base: Dictionary, slot_of := Callable()) -> Dictionary:
	var MX: GDScript = load("res://scripts/editor/morpheas/morpheas_exact.gd")
	var o := ECO.make(str(base.get("id", "mesh")), str(base.get("name", "")), PackedStringArray(base.get("mats", PackedStringArray(["default"]))), 0)
	for k in ["state", "xf", "part", "gen", "bone", "hidden", "locked", "display", "wire_color", "link"]:
		if base.has(k):
			o[k] = base[k]
	o["tags"] = PackedStringArray(base.get("tags", PackedStringArray()))
	tagged(o)
	o["smooth"] = true   # (its shading as it was: the breaks kept as sharp edges)
	o["level"] = 0
	o["mirror"] = 0
	if (o["mats"] as PackedStringArray).is_empty():
		o["mats"] = PackedStringArray(["default"])
	var P := PackedVector3Array()
	var at := {}
	var F := PackedInt32Array()
	var FM := PackedInt32Array()
	var FUV := PackedFloat32Array()
	var NG := PackedInt32Array()
	var NGC := PackedInt32Array()
	var NGM := PackedInt32Array()
	var any_uv := false
	var by_edge := {}   # welded Vector2i -> [[vertex at min, vertex at max, surface]...] (the shading's breaks)
	var nrms: Array = []
	if m == null:
		return o
	for si in m.get_surface_count():
		if m is ArrayMesh and (m as ArrayMesh).surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var a: Array = m.surface_get_arrays(si)
		if a[Mesh.ARRAY_VERTEX] == null:
			continue
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] is PackedVector3Array else PackedVector3Array()
		var UV: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] is PackedVector2Array else PackedVector2Array()
		var C0: Variant = a[Mesh.ARRAY_CUSTOM0]
		var I := PackedInt32Array()
		if a[Mesh.ARRAY_INDEX] is PackedInt32Array and not (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			I = a[Mesh.ARRAY_INDEX]
		else:
			for i in V.size() - V.size() % 3:
				I.append(i)
		nrms.append(N)
		var W := PackedInt32Array()   # vertex -> point
		W.resize(V.size())
		for i in V.size():
			var key := Vector3i((V[i] * WELD).round())
			var id: int = at.get(key, -1)
			if id < 0:
				id = P.size()
				at[key] = id
				P.append(V[i])
			W[i] = id
		var pr: Array = MX.paired(_arrs(V, I))
		var firsts: PackedInt32Array = pr[0]
		var used := {}
		var k := 0
		while k < firsts.size():
			var t1 := firsts[k] / 3
			var t2 := -1
			if k + 1 < firsts.size():
				var c := firsts[k + 1] / 3
				if _shares(W, I, t1, c):
					t2 = c
			k += 2 if t2 >= 0 else 1
			used[t1] = true
			var slot := _slot(slot_of, si, C0, I[t1 * 3])
			var corners: PackedInt32Array   # (vertex ids, Godot's order: clockwise from outside)
			if t2 >= 0:
				used[t2] = true
				corners = _quad(W, I, t1, t2)
			else:
				corners = PackedInt32Array([I[t1 * 3], I[t1 * 3 + 1], I[t1 * 3 + 2]])
			corners.reverse()   # (an ECO's faces counter-clockwise from outside)
			var n := corners.size()
			for q in n:
				var va := corners[q]
				var vb := corners[(q + 1) % n]
				var ek := ECO.ekey(W[va], W[vb])
				var lo := va if W[va] == ek.x else vb
				var hi := vb if lo == va else va
				by_edge.get_or_add(ek, []).append([lo, hi, nrms.size() - 1])
			if n == 4:
				for q in 4:
					F.append(W[corners[q]])
				FM.append(slot)
				for q in 4:
					var uv: Vector2 = UV[corners[q]] if corners[q] < UV.size() else Vector2.ZERO
					FUV.append(uv.x)
					FUV.append(uv.y)
				any_uv = any_uv or not UV.is_empty()
			else:
				for q in n:
					NG.append(W[corners[q]])
				NGC.append(n)
				NGM.append(slot)
		for t in I.size() / 3:   # (any the pairing left out - none, normally)
			if not used.has(t) and W[I[t * 3]] != W[I[t * 3 + 1]] and W[I[t * 3 + 1]] != W[I[t * 3 + 2]] and W[I[t * 3]] != W[I[t * 3 + 2]]:
				for q in [2, 1, 0]:
					NG.append(W[I[t * 3 + q]])
				NGC.append(3)
				NGM.append(_slot(slot_of, si, C0, I[t * 3]))
	o["p"] = P
	var pf := PackedByteArray()
	pf.resize(P.size())
	o["pf"] = pf
	o["f"] = F
	o["fm"] = FM
	if any_uv:
		o["fuv"] = FUV
	if not NGC.is_empty():
		o["ng"] = NG
		o["ngc"] = NGC
		o["ngm"] = NGM
	var e := {}
	for ek: Vector2i in by_edge:   # (the shading broken along it: sharp)
		var uses: Array = by_edge[ek]
		if uses.size() != 2:
			continue
		var na: PackedVector3Array = nrms[int(uses[0][2])]
		var nb: PackedVector3Array = nrms[int(uses[1][2])]
		if na.is_empty() or nb.is_empty():
			continue
		var x0: Vector3 = na[int(uses[0][0])] if int(uses[0][0]) < na.size() else Vector3.ZERO
		var x1: Vector3 = nb[int(uses[1][0])] if int(uses[1][0]) < nb.size() else Vector3.ZERO
		var y0: Vector3 = na[int(uses[0][1])] if int(uses[0][1]) < na.size() else Vector3.ZERO
		var y1: Vector3 = nb[int(uses[1][1])] if int(uses[1][1]) < nb.size() else Vector3.ZERO
		if x0.dot(x1) < 0.995 or y0.dot(y1) < 0.995:
			e[ek] = {"k": ECO.LINE, "c": PackedVector3Array(), "s": ECO.SHARP}
	o["e"] = e
	return o


static func _arrs(V: PackedVector3Array, I: PackedInt32Array) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = V
	a[Mesh.ARRAY_INDEX] = I
	return a


static func _slot(slot_of: Callable, si: int, c0: Variant, v: int) -> int:
	var face := -1
	if c0 is PackedFloat32Array and (c0 as PackedFloat32Array).size() > v * 4 + 2:
		face = int((c0 as PackedFloat32Array)[v * 4 + 2])
	if slot_of.is_valid():
		return int(slot_of.call(si, face))
	return 0


## Triangles t1 and t2 share a side (by welded point).
static func _shares(W: PackedInt32Array, I: PackedInt32Array, t1: int, t2: int) -> bool:
	var n := 0
	for i in 3:
		for j in 3:
			if W[I[t1 * 3 + i]] == W[I[t2 * 3 + j]]:
				n += 1
	return n == 2


## The quad of triangles t1 and t2 (sharing a side), its corners in their order round it.
static func _quad(W: PackedInt32Array, I: PackedInt32Array, t1: int, t2: int) -> PackedInt32Array:
	for e in 3:
		var a := I[t1 * 3 + e]
		var b := I[t1 * 3 + (e + 1) % 3]
		var c := I[t1 * 3 + (e + 2) % 3]
		var wa := W[a]
		var wb := W[b]
		var other := -1
		var hits := 0
		for j in 3:
			var v := I[t2 * 3 + j]
			if W[v] == wa or W[v] == wb:
				hits += 1
			else:
				other = v
		if hits == 2 and other >= 0:
			return PackedInt32Array([a, other, b, c])
	return PackedInt32Array([I[t1 * 3], I[t1 * 3 + 1], I[t1 * 3 + 2]])


## Mesh object `o`'s polygons as a plain mesh for the mesh editor's Edit mode (no mirror, no subdivision - the base):
## a surface a material slot, every face fanned into triangles and kept as one face (EditMesh._keep_faces); `mat`
## each surface's material.
static func edit_mesh_of(o: Dictionary, mat: Material = null) -> ArrayMesh:
	var P: PackedVector3Array = o.get("p", PackedVector3Array())
	var polys: Array = []   # [corners (counter-clockwise from outside), slot, uvs]
	var F: PackedInt32Array = o.get("f", PackedInt32Array())
	var FM: PackedInt32Array = o.get("fm", PackedInt32Array())
	var FUV: PackedFloat32Array = o.get("fuv", PackedFloat32Array())
	for q in F.size() / 4:
		var uv := PackedVector2Array()
		if FUV.size() >= (q + 1) * 8:
			for c in 4:
				uv.append(Vector2(FUV[q * 8 + c * 2], FUV[q * 8 + c * 2 + 1]))
		polys.append([F.slice(q * 4, q * 4 + 4), FM[q] if q < FM.size() else 0, uv])
	var NG: PackedInt32Array = o.get("ng", PackedInt32Array())
	var NGC: PackedInt32Array = o.get("ngc", PackedInt32Array())
	var NGM: PackedInt32Array = o.get("ngm", PackedInt32Array())
	var s := 0
	for i in NGC.size():
		polys.append([NG.slice(s, s + NGC[i]), NGM[i] if i < NGM.size() else 0, PackedVector2Array()])
		s += NGC[i]
	var by_slot := {}
	for pg: Array in polys:
		by_slot.get_or_add(int(pg[1]), []).append(pg)
	var m := ArrayMesh.new()
	var faces: Array = []
	var slots: Array = by_slot.keys()
	slots.sort()
	for sl in slots:
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var UV := PackedVector2Array()
		var I := PackedInt32Array()
		var fid := PackedInt32Array()
		var fi := 0
		for pg: Array in by_slot[sl]:
			var cs: PackedInt32Array = pg[0]
			var uvs: PackedVector2Array = pg[2]
			var n := cs.size()
			var nrm := Vector3.ZERO   # (Newell's: the polygon's normal, outward)
			for q in n:
				var p0: Vector3 = P[cs[q]]
				var p1: Vector3 = P[cs[(q + 1) % n]]
				nrm += Vector3((p0.y - p1.y) * (p0.z + p1.z), (p0.z - p1.z) * (p0.x + p1.x), (p0.x - p1.x) * (p0.y + p1.y))
			nrm = nrm.normalized()
			var v0 := V.size()
			for q in n:
				V.append(P[cs[q]])
				N.append(nrm)
				UV.append(uvs[q] if q < uvs.size() else Vector2.ZERO)
			for q in range(1, n - 1):   # (a fan, wound as Godot draws a face from outside: clockwise)
				I.append_array([v0, v0 + q + 1, v0 + q])
				fid.append(fi)
			fi += 1
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = V
		arr[Mesh.ARRAY_NORMAL] = N
		arr[Mesh.ARRAY_TEX_UV] = UV
		arr[Mesh.ARRAY_INDEX] = I
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_name(m.get_surface_count() - 1, "slot%d" % int(sl))
		if mat:
			m.surface_set_material(m.get_surface_count() - 1, mat)
		faces.append(fid)
	(load("res://scripts/editor/mesh/edit_mesh.gd") as GDScript).call("_keep_faces", m, faces)
	return m


## Mesh object `base` with the mesh editor's edit `em` (EditMesh) written back: its faces' outlines (a face's triangles'
## way round), their surfaces' slots (by name "slot<n>"; a surface it made itself: 0); sharp edges where they were.
static func from_edit(em: RefCounted, base: Dictionary) -> Dictionary:
	var o := ECO.copy(base)
	var pts: PackedVector3Array = em.get("points")
	var tris: PackedInt32Array = em.get("tris")
	var tri_face: PackedInt32Array = em.get("tri_face")
	var tri_surf: PackedInt32Array = em.get("tri_surf")
	var surfs: Array = em.get("surfs")
	var remap := {}   # point -> new index (only the points faces use)
	var P := PackedVector3Array()
	var F := PackedInt32Array()
	var FM := PackedInt32Array()
	var NG := PackedInt32Array()
	var NGC := PackedInt32Array()
	var NGM := PackedInt32Array()
	var done := {}
	for t in tris.size() / 3:
		var fc := tri_face[t] if t < tri_face.size() else -1
		if fc >= 0 and done.has(fc):
			continue
		if fc >= 0:
			done[fc] = true
		var loop: PackedInt32Array = em.call("poly_loop", t) if fc >= 0 else PackedInt32Array()
		if loop.size() < 3:
			loop = PackedInt32Array([tris[t * 3], tris[t * 3 + 1], tris[t * 3 + 2]])
		loop.reverse()   # (Godot's way round -> an ECO's)
		var cs := PackedInt32Array()
		for p in loop:
			if not remap.has(p):
				remap[p] = P.size()
				P.append(pts[p])
			cs.append(int(remap[p]))
		var slot := 0
		var si := tri_surf[t] if t < tri_surf.size() else 0
		if si < surfs.size():
			var nm := str((surfs[si] as Object).get("name"))
			if nm.begins_with("slot") and nm.substr(4).is_valid_int():
				slot = int(nm.substr(4))
		if cs.size() == 4:
			F.append_array(cs)
			FM.append(slot)
		else:
			NG.append_array(cs)
			NGC.append(cs.size())
			NGM.append(slot)
	# (sharp edges kept where both ends are still there: by place)
	var sharp := {}
	var oldp: PackedVector3Array = base.get("p", PackedVector3Array())
	for ek: Vector2i in (base.get("e", {}) as Dictionary):
		if ek.x < oldp.size() and ek.y < oldp.size():
			sharp[[Vector3i((oldp[ek.x] * WELD).round()), Vector3i((oldp[ek.y] * WELD).round())]] = base["e"][ek]
	var where := {}
	for i in P.size():
		where[Vector3i((P[i] * WELD).round())] = i
	var e := {}
	for k: Array in sharp:
		if where.has(k[0]) and where.has(k[1]):
			e[ECO.ekey(int(where[k[0]]), int(where[k[1]]))] = sharp[k]
	o["p"] = P
	var pf := PackedByteArray()
	pf.resize(P.size())
	o["pf"] = pf
	o["f"] = F
	o["fm"] = FM
	o.erase("fuv")   # (its UVs: the mesher's own from here - the editor's moved points would stretch the old ones)
	o.erase("fa")
	if NGC.is_empty():
		o.erase("ng")
		o.erase("ngc")
		o.erase("ngm")
	else:
		o["ng"] = NG
		o["ngc"] = NGC
		o["ngm"] = NGM
	o["e"] = e
	tagged(o)
	return o


## Object node `mi`'s mesh as a mesh object's ECO (`o`: its ECO now - {} a plain part's): the ECurve mesher's faces'
## material slots kept (CUSTOM0's face index), a plain mesh's one material.
static func convert_node(mi: MeshInstance3D, o: Dictionary) -> Dictionary:
	var fm: PackedInt32Array = o.get("fm", PackedInt32Array())
	var ngm: PackedInt32Array = o.get("ngm", PackedInt32Array())
	var nq := (o.get("f", PackedInt32Array()) as PackedInt32Array).size() / 4
	var slot_of := func(_si: int, face: int) -> int:
		if face < 0:
			return 0
		if face < nq:
			return fm[face] if face < fm.size() else 0
		return ngm[face - nq] if face - nq < ngm.size() else 0
	var base := o if not o.is_empty() else {"id": str(mi.name).to_snake_case(), "name": str(mi.name)}
	return from_mesh(mi.mesh, base, slot_of)
