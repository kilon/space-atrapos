@abstract
extends "res://scripts/editor/mesh/curve/ct_ecurve.gd"
## CurveTools 4/11 - bake: a solid's recipe worked out into edge curves of its own, its mesh moved with them, settled.
## CurveTools is one class in a chain of files, each extending the one before (scripts/editor/mesh/curve/):
## ct_base < ct_solids < ct_ecurve < ct_bake < ct_pick < ct_input < ct_ops < ct_mesh_ops < ct_view < ct_panel
## < curve_tools.gd - the class the editor makes and calls. A function may call any in its own file or below;
## one defined higher up but called lower down is declared @abstract at the end of ct_base.

## Baked solid `spec`'s faces: {face: [triangle indices]} and each triangle's face, flooded between
## its edges (mesh edges between neighbouring points of one curve, and real corners).
static func _faces_of(spec: Dictionary) -> Dictionary:
	# (kept for the last few meshes - the same lists (they're only ever replaced): a press on a face
	# worked them out four times over, 100 ms)
	for e in _faces_memo:
		if is_same(e[0], spec["mesh"]["v"]) and is_same(e[1], spec["mesh"]["t"]) and is_same(e[2], spec.get("fv")) and (is_same(e[3], spec.get("chains")) or e[3] == spec.get("chains")):
			return e[4]
	var fs := _faces_make(spec)
	_faces_ids(spec, fs)   # (every face's edges too, kept with them)
	_faces_memo.push_front([spec["mesh"]["v"], spec["mesh"]["t"], spec.get("fv"), spec.get("chains"), fs])
	if _faces_memo.size() > FACES_MEMO:
		_faces_memo.resize(FACES_MEMO)
	return fs


static var _faces_memo := []
const FACES_MEMO := 160   # (a character's ninety solids' faces kept - made ahead while nothing's going on)


static func _faces_make(spec: Dictionary) -> Dictionary:
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var mv: Array = spec["mesh"]["v"]
	var v := PackedVector3Array()
	for i in range(0, mv.size(), 3):
		v.append(Vector3(mv[i], mv[i + 1], mv[i + 2]))
	var t := PackedInt32Array(spec["mesh"]["t"])
	var feat := {}
	var by_c: Dictionary = EN._by_chain(spec.get("fv", []))
	var chains: Array = spec.get("chains", [])
	for ci in by_c:
		var lst: Array = by_c[ci]
		for m in lst.size() - 1:
			feat[EN._pk(int(lst[m][1]), int(lst[m + 1][1]))] = true
		if ci < chains.size() and bool(chains[ci].get("closed", false)) and lst.size() > 2:
			feat[EN._pk(int(lst[lst.size() - 1][1]), int(lst[0][1]))] = true
	EN.corner_edges(v, t, feat)
	var face: PackedInt32Array = EN.face_of(v, t, feat)
	return {"v": v, "t": t, "face": face, "feat": feat, "by_c": by_c}


## Every face's edges (curve ids along its rim, sorted) - _face_ids for all of them in one go (kept in
## `fs`).
static func _faces_ids(spec: Dictionary, fs: Dictionary) -> Array:
	if fs.has("ids_by_face"):
		return fs["ids_by_face"]
	var t: PackedInt32Array = fs["t"]
	var face: PackedInt32Array = fs["face"]
	var nf := 0
	for f in face:
		nf = maxi(nf, f + 1)
	var on := {}
	for e in spec.get("fv", []):
		if not on.has(int(e[0])):
			on[int(e[0])] = []
		on[int(e[0])].append(int(e[1]))
	var nv := 0
	for q in t:
		nv = maxi(nv, q + 1)
	var cnt := {}
	for ti in face.size():
		var f := face[ti]
		for j in 3:
			var a := t[ti * 3 + j]
			var b := t[ti * 3 + (j + 1) % 3]
			var key := (f * nv + mini(a, b)) * nv + maxi(a, b)
			cnt[key] = int(cnt.get(key, 0)) + 1
	var sets := []
	for f in nf:
		sets.append({})
	var chains: Array = spec.get("chains", [])
	for key in cnt:
		if int(cnt[key]) != 1:
			continue
		var b := int(key) % nv
		var a := (int(key) / nv) % nv
		var f := int(key) / nv / nv
		for ci in on.get(a, []):
			if ci in on.get(b, []) and ci < chains.size():
				(sets[f] as Dictionary)[int(chains[ci]["id"])] = true
	var out := []
	for f in nf:
		var ids: Array = (sets[f] as Dictionary).keys()
		ids.sort()
		out.append(ids)
	fs["ids_by_face"] = out
	return out


## After an edit lets go: the faces at the edges it moved laid out again by the topology rules (in the background).
const SETTLE_RELAYOUT := false   # (the user: no remesh after a vertex move - an edit only settles)


# --- bake: a solid's recipe worked out into curves of its own ------------------------------------

## Bake solid `p` (the selected one): its tools (the solids cut from it / joined to it / in common
## with it) and the curves it's made from worked out into the outlines they make together - new
## curves on its surfaces, one set a level (a pocket, a step: a level of its own), each level an
## extrusion of them. The tools go, and the curves they and it were made from (unless another solid
## uses them); the new curves are ordinary curves - reshape them and the solid follows. A tool that
## doesn't touch the solid isn't baked (it stays a step of it, its curves kept), nor one that's
## not an extrusion along the solid's own axis (it - and the steps after it - stay live). One undo step.
func bake_solid(p: MeshInstance3D = null) -> bool:
	return bake_edges(p)


## (The bake before its curves were the solid's edges: pieces between bottom and top curves.)
func bake_solid_pieces(p: MeshInstance3D = null) -> bool:
	if p == null:
		p = ed.part
	if p == null or not is_instance_valid(p) or not p.has_meta("curve_solid"):
		ed._say("Bake: select a solid made from edges.")
		return false
	var spec: Dictionary = p.get_meta("curve_solid")
	# (every other solid made from curves, where it is from this one: one touching it is baked in too)
	var extra := []
	for q: MeshInstance3D in ed.parts():
		if q != p and q.has_meta("curve_solid") and q.is_visible_in_tree():
			extra.append({"part": q, "b": q.get_meta("curve_solid"), "b_xf": xf_arr(p.global_transform.affine_inverse() * q.global_transform)})
	var plan := bake_plan(spec, extra)
	if plan.has("error"):
		ed._say("Bake: " + str(plan["error"]))
		return false
	var before := _state()
	var used_elsewhere := {}
	var merged: Array = plan.get("merged", [])
	for q: MeshInstance3D in ed.parts():
		if q != p and q.has_meta("curve_solid") and not q in merged:
			for id in spec_ids(q.get_meta("curve_solid")):
				used_elsewhere[int(id)] = true
	for id in plan["keep_ids"]:
		used_elsewhere[int(id)] = true
	var gone := {}
	for id in plan["gone_ids"]:
		if not used_elsewhere.has(int(id)):
			gone[int(id)] = true
	var kept := []
	for c in curves:
		if not gone.has(int(c.get("id", -1))):
			kept.append(c)
	# (one solid, its curves its edges: each piece of it - the body, a hole, a recess - a curve on its
	# bottom edge and one on its top edge; the piece made between them; the body's pieces joined, the
	# holes and recesses taken out)
	var ids := []
	var pieces := []
	var h0 := absf(float(plan["items"][0]["h"]))
	var old_name := str(p.name)
	var new_name := old_name
	if RegEx.create_from_string("^(Extrusion|Solid)\\d*$").search(old_name):
		new_name = str(ed._unique("Baked"))   # (its kind's name: a baked solid now)
	var counts := {}
	var nrm: Vector3 = Vector3.UP
	for item: Dictionary in plan["items"]:
		var c: Dictionary = item["c"]
		c.erase("hole")
		var hole: bool = item["role"] == "cut"
		var what: String = ("hole" if absf(absf(float(item["h"])) - h0) < 1e-6 else "recess") if hole else "outline"
		counts[what] = int(counts.get(what, 0)) + 1
		nrm = (c.get("n", Vector3.UP) as Vector3).normalized()
		var h := float(item["h"])
		var a := c.duplicate(true)   # (at its plane)
		var b := baked(c, Transform3D(Basis(), nrm * h))   # (the other end)
		b["n"] = c.get("n", Vector3.UP)
		var lo := a if h > 0.0 else b
		var hi := b if h > 0.0 else a
		var ends := []
		for e in [[lo, "bottom"], [hi, "top"]]:
			var nc := _fresh((e[0] as Dictionary).duplicate(true))
			nc["name"] = "%s %s %d %s" % [new_name, what, counts[what], e[1]]
			kept.append(nc)
			ids.append(int(nc["id"]))
			ends.append(int(nc["id"]))
		pieces.append({"role": item["role"], "loops": [ends]})
	var core := {"kind": "baked", "ids": ids, "pieces": pieces, "segs": int(plan["segs"]), "axis": -1}
	for st: Dictionary in plan["live"]:
		core = {"kind": "bool", "op": st["op"], "a": core, "b": st["b"], "b_xf": st["b_xf"]}
	curves = kept
	sel = []
	var after := _state()
	var out := []   # (the solids baked in: out of the model - undo puts them back where they were)
	for q: MeshInstance3D in merged:
		out.append([q, q.get_parent(), q.get_index()])
	_bake_set(p, after, core, new_name, out, true)
	ed._push("Bake solid", _bake_set.bind(p, before, spec, old_name, out, false), _bake_set.bind(p, after, core, new_name, out, true))
	var left := int(plan["skipped"])
	ed._say("Baked: one solid, its %d edges%s." % [ids.size(),
		(" - %d tool%s left live (not touching it, or not along its axis)" % [left, "" if left == 1 else "s"]) if left > 0 else ""])
	return true


## Solid `p` can be baked: any solid made from curves (a baked one: to take in solids touching it).
func can_bake(p: MeshInstance3D) -> bool:
	var spec: Dictionary = p.get_meta("curve_solid", {}) if is_instance_valid(p) else {}
	return not spec.is_empty()


## Bake solid `p` (the selected one): the solid as it is - its tools worked in - and every other solid
## touching it (overlapping or meeting it) joined into one mesh, and that mesh's edges (where its faces
## meet at an angle) traced into curves - each edge one curve, corner to corner or a closed loop, with as
## few points as keep its shape. The curves are the solid's edges: move a point and that edge of the
## mesh moves, the faces at it follow; a corner shared by edges moves with all of them. Its old curves
## and the solids baked in go. One undo step.
func bake_edges(p: MeshInstance3D = null, guides := [], alone := false, only_guides := false) -> bool:
	if p == null:
		p = ed.part
	if p == null or not is_instance_valid(p) or not p.has_meta("curve_solid") or p.mesh == null:
		ed._say("Bake: select a solid made from edges.")
		return false
	var spec: Dictionary = p.get_meta("curve_solid")
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	var m: ArrayMesh = p.mesh
	var box := m.get_aabb()
	var merged := []
	for q: MeshInstance3D in ([] if alone else ed.parts()):   # (`alone`: none joined in - a primitive's own edges)
		if q == p or not q.has_meta("curve_solid") or not q.is_visible_in_tree() or q.mesh == null:
			continue
		var rel := p.global_transform.affine_inverse() * q.global_transform
		var qb: AABB = rel * q.mesh.get_aabb()
		if not box.grow(1e-3).intersects(qb):
			continue   # (nowhere near it: not part of the bake)
		var r: Dictionary = MB.run(m, q.mesh, rel, "union")
		var ms: Array = r.get("meshes", [])
		if str(r.get("error", "")) != "" or ms.is_empty():
			continue
		var u: ArrayMesh = ms[ms.size() - 1]
		var overlap := Shapes.volume(m) + Shapes.volume(q.mesh) - Shapes.volume(u)
		var touching := box.intersection(qb).get_volume() < 1e-9   # (only meeting - face to face)
		if overlap < 1e-9 and not touching:
			continue   # (near, not touching: not part of it)
		m = u
		box = m.get_aabb()
		merged.append(q)
	var base := auto_smooth(m) if not merged.is_empty() or str(spec.get("kind", "")) == "bool" else m
	for si in base.get_surface_count():
		base.surface_set_material(si, p.mesh.surface_get_material(mini(si, p.mesh.get_surface_count() - 1)))
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	# (`only_guides`: its edges are the ones given - a smooth sheet's folds between its strips aren't edges)
	var net: Dictionary = {"chains": guides.duplicate()} if only_guides else EN.trace(base)   # (given: kept as given - each its own edge)
	if not guides.is_empty() and not only_guides:
		net["chains"] = EN.tidy_chains((net["chains"] as Array) + guides)   # (lines drawn over its smooth walls too - each an edge)
	if (net["chains"] as Array).is_empty():
		ed._say("Bake: no curves to make edges of.")
		return false
	var before := _state()
	# the curves it and the solids baked in were made from go (unless another solid uses them)
	var used_elsewhere := {}
	for q: MeshInstance3D in ed.parts():
		if q != p and q.has_meta("curve_solid") and not q in merged:
			for id in spec_ids(q.get_meta("curve_solid")):
				used_elsewhere[int(id)] = true
	var gone := {}
	for id in spec_ids(spec):
		gone[int(id)] = true
	for q in merged:
		for id in spec_ids(q.get_meta("curve_solid")):
			gone[int(id)] = true
	var kept := []
	for c in curves:
		var id := int(c.get("id", -1))
		if not gone.has(id) or used_elsewhere.has(id):
			kept.append(c)
	var old_name := str(p.name)
	var new_name := old_name
	if RegEx.create_from_string("^(Extrusion|Solid|Baked)\\d*$").search(old_name):
		new_name = old_name if old_name.begins_with("Baked") else str(ed._unique("Baked"))
	var ids := []
	var chains := []
	var c0 := {}
	var i := 0
	# (the points two edges or more share: kept on every curve that has them - they stay joined)
	var must_keep: Dictionary = EN.shared_points(net["chains"])
	for ch: Dictionary in net["chains"]:
		var pts: PackedVector3Array = ch["pts"]
		var c: Dictionary = (ch["curve"] as Dictionary).duplicate(true) if ch.has("curve") else EN.chain_curve(pts, bool(ch["closed"]), must_keep)   # (a given edge's own curve - else fitted)
		c = _fresh(c)
		i += 1
		c["name"] = "%s edge %d" % [new_name, i]
		kept.append(c)
		var id := int(c["id"])
		ids.append(id)
		var pa := []
		for q in pts:
			pa.append([q.x, q.y, q.z])
		chains.append({"id": id, "pts": pa, "t": Array(EN.params(pts, c))})
		c0[str(id)] = to_json([c])[0]
	var net_id := int(Time.get_ticks_usec() % 2000000000)
	for ci in chains.size():
		chains[ci]["closed"] = bool(net["chains"][ci]["closed"])
	# (a clean, even mesh - its edges kept exactly;
	# each edge point placed along its curve)
	var area := 0.0
	for si in base.get_surface_count():
		var sa := base.surface_get_arrays(si)
		var sv: PackedVector3Array = sa[Mesh.ARRAY_VERTEX]
		var sx: PackedInt32Array = sa[Mesh.ARRAY_INDEX] if sa[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(sv.size()))
		for ti in range(0, sx.size(), 3):
			area += (sv[sx[ti + 1]] - sv[sx[ti]]).cross(sv[sx[ti + 2]] - sv[sx[ti]]).length() * 0.5
	var L := clampf(sqrt(area / 380.0), 0.003, 1.0)   # (a few thousand triangles, whatever its size - splitting leaves them about half this across)
	var rm: Dictionary = EN.quad_mesh(base, net["chains"], L * 0.6)   # (walls as rows of quads between their edges)
	var to_quads := false
	if rm.is_empty() or EN._open_edges(rm["t"]) > 0:
		# (not a solid standing along one axis - or its quads left holes: an even mesh - made grids of quads
		# following its edges below)
		rm = EN.remesh(base, net["chains"], L)
		to_quads = true
	var vv: PackedVector3Array = rm["v"]
	var fv := []
	for ci in chains.size():
		var vis: Array = (rm["chains"][ci] as Array).filter(func(x): return x >= 0)
		var pts := PackedVector3Array()
		for vi in vis:
			pts.append(vv[vi])
		var cur: Dictionary = from_json([c0[str(int(chains[ci]["id"]))]])[0]
		var ts: PackedFloat32Array = EN.params(pts, cur)
		for j in vis.size():
			fv.append([vis[j], ci, ts[j]])
	var tt: PackedInt32Array = rm["t"]
	var gridded := false
	if to_quads:
		# (the rules for any topology: quads, laid out evenly, following the edges - each face a grid between
		# its edges, mapped onto its surface)
		var gq: Dictionary = EN.grid_any(vv, tt, fv, chains, L * 0.55, false)   # (the quick layout: its facing, folds, holes, grids - the full one follows on a worker, remesh_after)
		if not gq.is_empty():
			vv = gq["v"]
			tt = gq["t"]
			fv = gq["fv"]
			gridded = true
	var thin := 0
	for ti in range(0, tt.size(), 3):
		if _min_angle(vv[tt[ti]], vv[tt[ti + 1]], vv[tt[ti + 2]]) < 15.0:
			thin += 1
	if not gridded and thin > tt.size() / 3 / 20:
		# (no grids possible - a face with a hole...: slivers cleared - points too close merged, the
		# triangles made even inside each face, its shape kept - then they pair into quads)
		var nowc := {}
		for ch in chains:
			nowc[int(ch["id"])] = from_json([c0[str(int(ch["id"]))]])[0]
		var td: Dictionary = EN.tidy_mesh(vv, tt, fv, chains, nowc, L * 0.6 * 0.35)
		var ev: Dictionary = EN.even_faces(vv, td["t"], td["fv"], 8, true)
		vv = ev["v"]
		tt = ev["t"]
		fv = td["fv"]
	var flat := []
	for q in vv:
		flat.append_array([q.x, q.y, q.z])
	for ch in chains:
		ch.erase("pts")
		ch.erase("t")
	var core := {"kind": "edges", "ids": ids, "net": net_id, "chains": chains, "c0": c0, "mesh": {"v": flat, "t": Array(tt)}, "fv": fv}
	if gridded:
		core["dense"] = 3   # (quads: its settles even it out without regridding or turning diagonals)
	if rm.has("axis"):
		core["up"] = rm["axis"]   # (the way it stands - its walls along it)
	for key in ["bone", "bone_name"]:
		if spec.has(key):
			core[key] = spec[key]   # (associated with bones: still, baked)
	curves = kept
	sel = []
	var after := _state()
	var out := []   # (the solids baked in: out of the model - undo puts them back where they were)
	for q: MeshInstance3D in merged:
		out.append([q, q.get_parent(), q.get_index()])
	_bake_set(p, after, core, new_name, out, true)
	ed._push("Bake solid", _bake_set.bind(p, before, spec, old_name, out, false), _bake_set.bind(p, after, core, new_name, out, true))
	if not alone:
		auto_join([], true, [p])   # (other solids meeting it along an edge: joined to it - a step of its own)
	if gridded:
		set_meta("remesh_after", p)
	ed._say("Baked: one solid, %d edges%s." % [ids.size(), (" - %d solid%s touching it joined in" % [merged.size(), "" if merged.size() == 1 else "s"]) if not merged.is_empty() else ""])
	return true


## A baked solid's mesh with its edges where its curves are now.
func edge_solid(p: MeshInstance3D, spec: Dictionary) -> ArrayMesh:
	if spec.has("mesh"):
		return _edge_mesh(p, spec)
	var bases := _edge_bases()
	var nid := int(spec.get("net", 0))
	if not bases.has(nid):
		bases[nid] = p.mesh   # (opened from a file: as it was saved - its curves then were its curves now)
	var old := _c0_curves(spec.get("c0", {}))
	var now := _curves_now(spec.get("ids", []))
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	if not spec.has("faces"):
		return EN.deform(bases[nid], spec.get("chains", []), old, now)
	var mat: Material = p.mesh.surface_get_material(0) if p.mesh and p.mesh.get_surface_count() > 0 else null
	var moved: Array = EN.moved_arrays(bases[nid], spec.get("chains", []), old, now)
	return EN.build(spec["faces"], spec.get("chains", []), now, moved, mat)


## A baked solid's even mesh with its edges where its curves are now: the edge points moved as their
## curves moved, every other point blended smoothly from them (from last time's blend: a drag is quick).
## A baked solid as its original bake: the same edges, its mesh, edge points and curves as baked
## (spec "orig") - every edit is bent from this, never from an earlier edit's result (nothing piles up).
func _orig_view(spec: Dictionary) -> Dictionary:
	var o: Dictionary = spec["orig"]
	var v := spec.duplicate()
	v.erase("orig")   # (the bake itself: no bake under it)
	v["mesh"] = o["mesh"]
	v["fv"] = o["fv"]
	v["c0"] = o["c0"]
	v["net"] = -absi(int(spec.get("net", 0))) - 1
	v["view"] = true
	for k in ["tied", "qcaps", "sealed", "oriented", "paired"]:
		v[k] = true
	return v


## Part `p`'s mesh at rest (kept as a drag began) still the one for recipe `spec` - its very mesh lists.
static func _rest_ok(p: MeshInstance3D, spec: Dictionary) -> bool:
	var r: Array = p.get_meta("rest_mesh", [])
	return r.size() == 3 and spec.has("mesh") and is_same(r[1], spec["mesh"]["v"]) and is_same(r[2], spec["mesh"]["t"])


## Its curves are not the ones its settled mesh was made for (a drag going on).
func _edges_moved(spec: Dictionary) -> bool:
	var c0: Dictionary = spec.get("c0", {})
	for id in spec.get("ids", []):
		var cv := curve_by_id(int(id))
		if not cv.is_empty() and c0.has(str(int(id))) and JSON.stringify(to_json([cv])[0]) != JSON.stringify(c0[str(int(id))]):
			return true
	return false


func _edge_mesh(p: MeshInstance3D, spec: Dictionary) -> ArrayMesh:
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	if not spec.get("view", false) and not (_drag.is_empty() and op.is_empty()) and p.mesh is ArrayMesh and spec.has("mesh") and not _rest_ok(p, spec):
		p.set_meta("rest_mesh", [p.mesh, spec["mesh"]["v"], spec["mesh"]["t"]])   # (a drag begins: the mesh at rest kept - a cancel puts it back as it is)
	var rigid := _rigid_drag(p, spec)
	if not rigid.is_empty():
		return rigid[0]   # (dragged whole: its settled mesh shifted, nothing solved)
	if spec.has("orig") and _edges_moved(spec):
		return _edge_mesh(p, _orig_view(spec))   # (bent from the bake, not from the last edit's mesh)
	var nid := int(spec.get("net", 0))
	var caches := _edge_bases()
	var c: Dictionary = caches.get(nid, {}) if caches.get(nid) is Dictionary else {}
	if has_meta("settling") and _drag.is_empty() and op.is_empty() and not bool(get_meta("cg_full", false)):
		if c.has("drag_job") or c.get("drag_mesh") is ArrayMesh:
			# (let go, settling on a worker: the last drag frame shown till it lands - not solved here meanwhile)
			return _drag_job_take(c) if c.has("drag_job") else c["drag_mesh"]
		if c.has("bw_job") or not c.has("bw"):
			return null   # (let go before its weights were ready: the settling makes its own - nothing made here meanwhile)
	var mv: Array = spec["mesh"]["v"]
	if c.is_empty() or int(c.get("n", -1)) != mv.size():
		var v := PackedVector3Array()
		for i in range(0, mv.size(), 3):
			v.append(Vector3(mv[i], mv[i + 1], mv[i + 2]))
		var t := PackedInt32Array(spec["mesh"]["t"])
		c = {"n": mv.size(), "v": v, "t": t, "last": PackedVector3Array()}   # (its neighbours made where they're wanted)
		caches[nid] = c
	var old := _c0_curves(spec.get("c0", {}))
	var now := _curves_now(spec.get("ids", []))
	var v0: PackedVector3Array = c["v"]
	if not spec.get("tied", false):
		# (points on its edges not yet theirs - a wall's rows up a side edge: made theirs, once)
		var tt: PackedInt32Array = c["t"]
		var tied = EN.tie_edges(v0, tt, spec.get("fv", []), spec.get("chains", []), old)
		if tied != null:
			tt = tied["t"]
			spec["fv"] = tied["fv"]
			spec["mesh"]["t"] = Array(tt)
			c["t"] = tt
			c["nb"] = EN.neighbours(tt, v0.size())
			c.erase("bw")
			c.erase("cg")
			c.erase("r_last")
		spec["tied"] = true
	if not spec.get("qcaps", false):
		# (flat faces made of quads, once: an edge moved, they follow cleanly - its seams closed first, so
		# each face's rim has every point its neighbours put on their shared edges)
		var cs0: Dictionary = EN.close_seams(v0, c["t"], spec.get("fv", []))
		if not cs0.is_empty():
			c["t"] = cs0["t"]
			spec["fv"] = cs0["fv"]
		var tt: PackedInt32Array = c["t"]
		var area := 0.0
		for i in range(0, tt.size(), 3):
			area += (v0[tt[i + 1]] - v0[tt[i]]).cross(v0[tt[i + 2]] - v0[tt[i]]).length() * 0.5
		var L := clampf(sqrt(area / 380.0), 0.003, 1.0) * 0.6
		var feat0: Dictionary = EN.feature_edges(v0, tt, spec.get("fv", []), spec.get("chains", []), old)
		var upa: Array = spec.get("up", [0, 0, 0])
		var rf: Dictionary = {} if EN._open_edges(tt) > 0 else EN.quad_caps(v0, tt, spec.get("fv", []), feat0, L, Vector3(upa[0], upa[1], upa[2]).normalized() if Vector3(upa[0], upa[1], upa[2]) != Vector3.ZERO else Vector3.ZERO, spec.get("chains", []))
		if not rf.is_empty():
			var csq: Dictionary = EN.close_seams(rf["v"], rf["t"], rf["fv"])
			if EN._open_edges(csq["t"] if not csq.is_empty() else rf["t"]) > 0:
				rf = {}   # (its flat faces' quads would leave holes: kept as they were)
		if not rf.is_empty():
			v0 = rf["v"]
			tt = rf["t"]
			spec["fv"] = rf["fv"]
			var flat := []
			for q in v0:
				flat.append_array([q.x, q.y, q.z])
			spec["mesh"]["v"] = flat
			spec["mesh"]["t"] = Array(tt)
			c["v"] = v0
			c["t"] = tt
			c["n"] = flat.size()
			c["nb"] = EN.neighbours(tt, v0.size())
			c.erase("bw")
			c.erase("cg")
			c.erase("r_last")
			c["last"] = PackedVector3Array()
		spec["qcaps"] = true
	if not spec.get("sealed", false):
		# (edges where the faces either side had their points in different places: closed, once)
		var cs: Dictionary = EN.close_seams(v0, c["t"], spec.get("fv", []))
		if not cs.is_empty():
			c["t"] = cs["t"]
			spec["fv"] = cs["fv"]
			spec["mesh"]["t"] = Array(cs["t"])
			c["nb"] = EN.neighbours(cs["t"], v0.size())
			c.erase("bw")
			c.erase("cg")
			c.erase("r_last")
		spec["sealed"] = true
	if not spec.get("paired", false):
		# (lone triangles side by side turned into quads where they can be, once - quads all over)
		var fs := _faces_of({"mesh": {"v": spec["mesh"]["v"], "t": Array(c["t"])}, "fv": spec.get("fv", []), "chains": spec.get("chains", [])})
		var pt: PackedInt32Array = EN.pair_quads(v0, c["t"], fs["feat"])
		if pt != (c["t"] as PackedInt32Array):
			c["t"] = pt
			spec["mesh"]["t"] = Array(pt)
			c["nb"] = EN.neighbours(pt, v0.size())
			c.erase("bw")
			c.erase("cg")
			c.erase("r_last")
			if c.has("bw_job"):
				WorkerThreadPool.wait_for_task_completion(int(c["bw_job"][0]))
				c.erase("bw_job")
		spec["paired"] = true
	if not spec.get("oriented", false):
		# (every triangle turned outwards, once - one turned inside out shows as a dark notch)
		var ot: PackedInt32Array = EN.orient(v0, c["t"])
		if ot != (c["t"] as PackedInt32Array):
			c["t"] = ot
			spec["mesh"]["t"] = Array(ot)
			c.erase("bw")
			c.erase("cg")
			c.erase("r_last")
			if c.has("bw_job"):
				WorkerThreadPool.wait_for_task_completion(int(c["bw_job"][0]))
				c.erase("bw_job")
		spec["oriented"] = true
	if not (_drag.is_empty() and op.is_empty()) and not bool(get_meta("cg_full", false)) and not c.has("bw") and not c.has("bw_job") and not c.has("look_job"):
		return _cold_drag(spec, c, v0, old)   # (a drag on a solid not edited yet: straight to its weights - its moves not worked out here for nothing)
	if c.has("bw_job") and not WorkerThreadPool.is_task_completed(int(c["bw_job"][0])) and not (_drag.is_empty() and op.is_empty()) and not bool(get_meta("cg_full", false)):
		c["bw_wait"] = true
		set_meta("edge_jobs", true)
		return null   # (a drag before its weights are worked out: the mesh as it is till they are - not waited for)
	if not (_drag.is_empty() and op.is_empty()) and not bool(get_meta("cg_full", false)) and c.has("bw") and c.has("cg") and c.has("edge") \
			and c.has("topo") and int(c.get("topo_n", -1)) == (c["t"] as PackedInt32Array).size() and not c.has("bw_job"):
		# (a drag with everything set up: even its edges' moves worked out on the worker - the frame here
		# only hands it the curves as they are now)
		var nd := {}
		for id in now:
			nd[id] = (now[id] as Dictionary).duplicate(true)
		return _drag_frame(c, {-2: hash(nd), -3: [spec.get("fv", []).duplicate(true), spec.get("chains", []).duplicate(true), old, nd]}, p.mesh.surface_get_material(0) if p.mesh and p.mesh.get_surface_count() > 0 else null, _patch_for(p, spec, c))
	var moves: Dictionary = EN.edge_moves(spec.get("fv", []), spec.get("chains", []), old, now, v0)
	var still := true
	for vi in moves:
		if (moves[vi] as Vector3).length_squared() > 1e-14:
			still = false
			break
	if still and _drag.is_empty() and op.is_empty() and not bool(get_meta("cg_full", false)) and not spec.get("view", false) and _rest_ok(p, spec):
		# (back where it was - a drag called off: the mesh it had then, not solved and shaded again)
		_drag_job_drop(c)
		c["last"] = PackedVector3Array()
		c["pv"] = v0
		c["t_draw"] = c["t"]
		c.erase("r_last")
		return p.get_meta("rest_mesh")[0]
	if c.has("bw_job") and (WorkerThreadPool.is_task_completed(int(c["bw_job"][0])) or not still):
		# (the weights worked out in the background: taken - waited for if a drag's already begun)
		WorkerThreadPool.wait_for_task_completion(int(c["bw_job"][0]))
		c["bw"] = c["bw_job"][1][0]
		if (c["bw_job"][1] as Array).size() > 1 and c["bw_job"][1][1] != null:
			c["cg"] = c["bw_job"][1][1]
		else:
			c.erase("cg")
		c.erase("bw_job")
		c.erase("bw_wait")
		c.erase("r_last")
	if not c.has("bw"):   # (each face's points, and each inside point's edge points and weights: once)
		var all_edge := {}
		var fvl: Array = spec.get("fv", [])
		for e in fvl:
			all_edge[int(e[0])] = true
		if still and has_meta("look_async") and not c.has("look_job") and not c.has("bw_job") and not bool(get_meta("cg_full", false)) and (c["t"] as PackedInt32Array).size() > LOOK_ASYNC_TRIS * 3 \
				or c.has("look_job"):
			return _look_async(p, spec, c, v0, all_edge, old)
		if not still and not c.has("bw_job") and not (_drag.is_empty() and op.is_empty()) and not bool(get_meta("cg_full", false)):
			return _cold_drag(spec, c, v0, old)
		# (the solid's edges: the mesh's own edges lying along a curve - between two of its points, its
		# middle on the curve too; the faces either side of an edge may each have their own points on it)
		var feat: Dictionary = EN.feature_edges(v0, c["t"], fvl, spec.get("chains", []), old)
		var ax: Array = spec.get("up", [0, 0, 0])
		c["edge"] = all_edge
		if still and not c.has("bw_job"):
			# (just settled - nothing moves yet: drawn as it is, the weights for the next drag worked out
			# on a worker meanwhile - letting go never waits for them)
			var holder := [null, null]
			var vv := v0.duplicate()
			var tt2: PackedInt32Array = (c["t"] as PackedInt32Array).duplicate()
			var up3 := Vector3(ax[0], ax[1], ax[2])
			var job := WorkerThreadPool.add_task(func():
				holder[0] = EN.blend_weights(vv, tt2, all_edge.duplicate(), feat.duplicate(), up3)
				holder[1] = EN.cg_setup(vv, tt2, holder[0]))   # (the solver set up there too - a drag's first frame doesn't)
			c["bw_job"] = [job, holder]
			c["last"] = PackedVector3Array()
			c["pv"] = v0
			var fo: PackedInt32Array = EN.face_of(v0, c["t"], feat)
			c["t_draw"] = c["t"]
			return EN.shaded(v0, c["t"], fo, p.mesh.surface_get_material(0) if p.mesh and p.mesh.get_surface_count() > 0 else null)
		if not c.has("bw"):
			c["bw"] = EN.blend_weights(v0, c["t"], all_edge, feat, Vector3(ax[0], ax[1], ax[2]))
	if not c.has("edge"):
		var all_e := {}
		for e in spec.get("fv", []):
			all_e[int(e[0])] = true
		c["edge"] = all_e
	if c.has("bw_job"):
		WorkerThreadPool.wait_for_task_completion(int(c["bw_job"][0]))
		c["bw"] = c["bw_job"][1][0]
		if (c["bw_job"][1] as Array).size() > 1 and c["bw_job"][1][1] != null:
			c["cg"] = c["bw_job"][1][1]
		else:
			c.erase("cg")
		c.erase("bw_job")
		c.erase("r_last")
	for vi in c["edge"]:
		if not moves.has(vi):
			moves[vi] = Vector3.ZERO   # (an edge point whose curve didn't move: held)
	if not c.has("cg"):
		c["cg"] = EN.cg_setup(v0, c["t"], c["bw"])
	# (solved smooth: a drag goes on from the last frame's solution, a few dozen rounds a frame; settling
	# - the drag let go - all the way)
	var full := bool(get_meta("cg_full", false))
	var mat: Material = p.mesh.surface_get_material(0) if p.mesh and p.mesh.get_surface_count() > 0 else null
	if not c.has("topo") or int(c.get("topo_n", -1)) != (c["t"] as PackedInt32Array).size():
		c["topo"] = EN.corner_topo(v0.size(), c["t"])
		c["topo_n"] = (c["t"] as PackedInt32Array).size()
	if full or (_drag.is_empty() and op.is_empty()):
		_drag_job_drop(c)   # (not dragging: worked out here and now)
	else:
		# (a drag: solved and shaded on a worker - the view keeps its frame rate; the newest move waits
		# for the one being worked out, the finished one shown as it comes)
		var out: ArrayMesh = null
		if c.has("drag_job"):
			if not WorkerThreadPool.is_task_completed(int(c["drag_job"][0])):
				c["drag_want"] = moves
				set_meta("edge_jobs", true)
				return null
			out = _drag_job_take(c)
		elif c.get("drag_mesh") is ArrayMesh:
			out = c["drag_mesh"]   # (nothing new worked out: the last frame's mesh still stands)
		if c.has("drag_want") or not c.has("drag_done_moves") or c["drag_done_moves"] != moves:
			c.erase("drag_want")
			_drag_job_start(c, moves, mat)
		return out
	var sol: Dictionary = EN.cg_moves(v0.size(), c["cg"], c["bw"], moves, c.get("r_last", PackedVector3Array()), 2000 if full else 8, 1e-6 if full else 1e-4, 6 if full else 1)
	var d: PackedVector3Array = sol["d"]
	c["r_last"] = sol["r"]
	c["last"] = d
	var pv := PackedVector3Array()
	pv.resize(v0.size())
	for i in v0.size():
		pv[i] = v0[i] + d[i]
	var td: PackedInt32Array = c["t"]
	if full:
		# (letting go: no triangle left turned over where an edge pushed in - not every drag frame, it's slow)
		if not c.has("nb"):
			c["nb"] = EN.neighbours(c["t"], v0.size())
		pv = EN.untangle(pv, v0, c["t"], c["nb"], c["edge"])
		td = EN.flip_fix(pv, v0, c["t"], c["bw"]["tri_face"])["t"]
	c["pv"] = pv
	c["t_draw"] = td
	if not c.has("topo") or int(c.get("topo_n", -1)) != td.size() or td != (c["t"] as PackedInt32Array):
		c["topo"] = EN.corner_topo(v0.size(), td)
		c["topo_n"] = td.size()
	# (smooth across curves, sharp at every real edge)
	return EN.shaded_fast(pv, td, c["topo"], p.mesh.surface_get_material(0) if p.mesh and p.mesh.get_surface_count() > 0 else null)


const LOOK_ASYNC_TRIS := 2000   # a big solid's first look after a change (its edges, faces, shading) made on a worker


## (a big solid changed - a knife's cut, a settle - and nothing moving) Its edges, faces and shading
## worked out on a worker, the mesh it shows now kept meanwhile (null) - then shown, and the weights for
## the next drag started on a worker as usual.
func _look_async(p: MeshInstance3D, spec: Dictionary, c: Dictionary, v0: PackedVector3Array, all_edge: Dictionary, old: Dictionary) -> ArrayMesh:
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var tt: PackedInt32Array = c["t"]
	if c.has("look_job"):
		var lj: Array = c["look_job"]
		if not WorkerThreadPool.is_task_completed(int(lj[0])):
			set_meta("edge_jobs", true)
			return null
		WorkerThreadPool.wait_for_task_completion(int(lj[0]))
		c.erase("look_job")
		var r: Dictionary = lj[1][0]
		if r["t"] == tt and r["v"] == v0:
			var feat: Dictionary = r["feat"]
			var holder := [null, null]
			var ax: Array = spec.get("up", [0, 0, 0])
			var up3 := Vector3(ax[0], ax[1], ax[2])
			var vv := v0.duplicate()
			var tt2 := tt.duplicate()
			var ae := all_edge.duplicate()
			var job := WorkerThreadPool.add_task(func():
				holder[0] = EN.blend_weights(vv, tt2, ae, feat.duplicate(), up3)
				holder[1] = EN.cg_setup(vv, tt2, holder[0]))
			c["bw_job"] = [job, holder]
			c["edge"] = all_edge
			c["last"] = PackedVector3Array()
			c["pv"] = v0
			c["t_draw"] = tt
			return r["mesh"]
	var hold := [null]
	var vw := v0.duplicate()
	var tw := tt.duplicate()
	var fvw: Array = (spec.get("fv", []) as Array).duplicate(true)
	var chw: Array = (spec.get("chains", []) as Array).duplicate(true)
	var mat: Material = p.mesh.surface_get_material(0) if p.mesh and p.mesh.get_surface_count() > 0 else null
	var lj2 := WorkerThreadPool.add_task(func():
		var feat: Dictionary = EN.feature_edges(vw, tw, fvw, chw, old)
		var fo: PackedInt32Array = EN.face_of(vw, tw, feat)
		hold[0] = {"v": vw, "t": tw, "feat": feat, "mesh": EN.shaded(vw, tw, fo, mat)})
	c["look_job"] = [lj2, hold]
	set_meta("edge_jobs", true)
	return null


## A solid being dragged whole (every edge of it moved by one same shift from where it settled): its
## settled mesh shifted on a worker - no solving, no edge matching. [] - not that (made the usual way);
## [mesh or null] - done here (null: still being worked out).
func _rigid_drag(p: MeshInstance3D, spec: Dictionary) -> Array:
	if (_drag.is_empty() and op.is_empty()) or bool(get_meta("cg_full", false)) or not spec.has("mesh"):
		return []
	var c = _edge_bases().get(int(spec.get("net", 0)))
	if not (c is Dictionary and (c as Dictionary).has("topo") and (c as Dictionary).has("v") and int(c.get("n", -1)) == (spec["mesh"]["v"] as Array).size()):
		return []
	var c0: Dictionary = spec.get("c0", {})
	var cc: Array = c.get("c0_ctrl", [])
	if cc.size() != 2 or not is_same(cc[0], c0):
		var ctrls := {}
		for k in c0:
			var cs := from_json([c0[k]])
			if not cs.is_empty():
				ctrls[int(k)] = cs[0]["ctrl"]
		cc = [c0, ctrls]
		c["c0_ctrl"] = cc
	var ctrls: Dictionary = cc[1]
	var shift := Vector3.INF
	for id in spec.get("ids", []):
		var cv := curve_by_id(int(id))
		if cv.is_empty() or not ctrls.has(int(id)):
			return []
		var a: PackedVector3Array = ctrls[int(id)]
		var b: PackedVector3Array = cv["ctrl"]
		if a.size() != b.size() or a.is_empty():
			return []
		if shift == Vector3.INF:
			shift = b[0] - a[0]
		for i in a.size():
			if (b[i] - a[i]).distance_squared_to(shift) > 1e-12:
				return []
	if shift == Vector3.INF or shift.length_squared() < 1e-14:
		return []
	var moves := {-1: shift}
	var mat: Material = p.mesh.surface_get_material(0) if p.mesh and p.mesh.get_surface_count() > 0 else null
	var out: ArrayMesh = null
	if c.has("drag_job"):
		if not WorkerThreadPool.is_task_completed(int(c["drag_job"][0])):
			c["drag_want"] = moves
			set_meta("edge_jobs", true)
			return [null]
		out = _drag_job_take(c)
	elif c.get("drag_mesh") is ArrayMesh:
		out = c["drag_mesh"]
	if c.has("drag_want") or c.get("drag_done_moves") != moves:
		c.erase("drag_want")
		_drag_job_start(c, moves, mat, _patch_for(p, spec, c))
	return [out]


## (a drag's first frame on a solid not edited yet) Its edges, weights and solver worked out on a worker -
## the mesh as it is till then; the edges move at once (made here they were a second's freeze). null.
func _cold_drag(spec: Dictionary, c: Dictionary, v0: PackedVector3Array, old: Dictionary) -> ArrayMesh:
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var all_edge := {}
	var fvl: Array = spec.get("fv", [])
	for e in fvl:
		all_edge[int(e[0])] = true
	var hold := [null, null]
	var vw := v0.duplicate()
	var tw: PackedInt32Array = (c["t"] as PackedInt32Array).duplicate()
	var fvw: Array = fvl.duplicate(true)
	var chw: Array = (spec.get("chains", []) as Array).duplicate(true)
	var aw := all_edge.duplicate()
	var axw: Array = spec.get("up", [0, 0, 0])
	var upw := Vector3(axw[0], axw[1], axw[2])
	var bj := WorkerThreadPool.add_task(func():
		var fw: Dictionary = EN.feature_edges(vw, tw, fvw, chw, old)
		hold[0] = EN.blend_weights(vw, tw, aw, fw, upw)
		hold[1] = EN.cg_setup(vw, tw, hold[0]))
	c["bw_job"] = [bj, hold]
	c["bw_wait"] = true
	c["edge"] = all_edge
	set_meta("edge_jobs", true)
	return null


## A drag's frame for cache `c` with `moves` (or what to work them out from): the newest one shown as it
## comes, the next started once the one being worked out is done (null: none ready yet).
func _drag_frame(c: Dictionary, moves: Dictionary, mat: Material, ptris := PackedInt32Array()) -> ArrayMesh:
	var want := moves.duplicate()
	want.erase(-3)   # (compared by what they'd make: the curves' hash)
	var out: ArrayMesh = null
	if c.has("drag_job"):
		if not WorkerThreadPool.is_task_completed(int(c["drag_job"][0])):
			c["drag_want"] = moves
			set_meta("edge_jobs", true)
			return null
		out = _drag_job_take(c)
	elif c.get("drag_mesh") is ArrayMesh:
		out = c["drag_mesh"]
	var done = c.get("drag_done_moves")
	if c.has("drag_want") or not (done is Dictionary) or done != want:
		c.erase("drag_want")
		_drag_job_start(c, moves, mat, ptris)   # (the newest: the curves as they are now)
		c["drag_job"][2] = want
	return out


## The picked face's triangles when it's on part `p` and drawn from cache `c` (the same triangles as its
## recipe's) - its overlay made with the drag's frame; empty otherwise.
func _patch_for(p: MeshInstance3D, spec: Dictionary, c: Dictionary) -> PackedInt32Array:
	if spec.get("view", false) or not has_meta("patch") or (get_meta("patch") as Dictionary).is_empty():
		return PackedInt32Array()
	var pa := picked_patch()
	if pa.is_empty() or pa["part"] != p or (c["t"] as PackedInt32Array).size() != (spec["mesh"]["t"] as Array).size():
		return PackedInt32Array()
	return pa["tris"]


## (worker) Triangles `ptris` of mesh pv / t as an overlay's arrays: [ptris, points, smooth normals] ([] - none).
static func _patch_arrays(pv: PackedVector3Array, t: PackedInt32Array, ptris: PackedInt32Array) -> Array:
	if ptris.is_empty():
		return []
	var vn := {}
	for ti in ptris:
		var a := pv[t[ti * 3]]
		var fn := (pv[t[ti * 3 + 2]] - a).cross(pv[t[ti * 3 + 1]] - a)
		for j in 3:
			var vi := t[ti * 3 + j]
			vn[vi] = (vn.get(vi, Vector3.ZERO) as Vector3) + fn
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for ti in ptris:
		for j in 3:
			var vi := t[ti * 3 + j]
			verts.append(pv[vi])
			norms.append((vn[vi] as Vector3).normalized())
	return [ptris, verts, norms]


## A drag's frame for cache `c` started on a worker: the edges' `moves` solved (a few rounds from the last
## solution) and the mesh shaded - nothing in `c` written there (taken back by _drag_job_take).
func _drag_job_start(c: Dictionary, moves: Dictionary, mat: Material, ptris := PackedInt32Array()) -> void:
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var v0: PackedVector3Array = c["v"]
	var cg: Dictionary = c.get("cg", {})
	var bw: Dictionary = c.get("bw", {})
	var warm: PackedVector3Array = c.get("r_last", PackedVector3Array())
	var t: PackedInt32Array = c["t"]
	var topo: Dictionary = c["topo"]
	var edge: Dictionary = c.get("edge", {})
	var mv := moves.duplicate()
	var holder := [null]
	var job := WorkerThreadPool.add_task(func():
		var sol: Dictionary
		if mv.has(-1):
			# (dragged whole: every point the same shift - the solver's warm start dropped, it's not its)
			var dd := PackedVector3Array()
			dd.resize(v0.size())
			dd.fill(mv[-1])
			sol = {"d": dd, "r": PackedVector3Array()}
		elif mv.has(-3):
			# (the edges' moves worked out here too, from the curves as they were handed over)
			var src: Array = mv[-3]
			var em: Dictionary = EN.edge_moves(src[0], src[1], src[2], src[3], v0)
			for vi in edge:
				if not em.has(vi):
					em[vi] = Vector3.ZERO
			sol = EN.cg_moves(v0.size(), cg, bw, em, warm, 8, 1e-4, 1)
		else:
			sol = EN.cg_moves(v0.size(), cg, bw, mv, warm, 8, 1e-4, 1)
		var d: PackedVector3Array = sol["d"]
		var pv := PackedVector3Array()
		pv.resize(v0.size())
		for i in v0.size():
			pv[i] = v0[i] + d[i]
		holder[0] = {"r": sol["r"], "d": d, "pv": pv, "mesh": EN.shaded_fast(pv, t, topo, mat), "patch": _patch_arrays(pv, t, ptris)})
	c["drag_job"] = [job, holder, mv]
	set_meta("edge_jobs", true)


## A finished drag frame taken into cache `c`: its solution kept (the next goes on from it), its mesh.
func _drag_job_take(c: Dictionary) -> ArrayMesh:
	WorkerThreadPool.wait_for_task_completion(int(c["drag_job"][0]))
	var r: Dictionary = c["drag_job"][1][0]
	c["drag_done_moves"] = c["drag_job"][2]
	c.erase("drag_job")
	c["r_last"] = r["r"]
	c["last"] = r["d"]
	c["pv"] = r["pv"]
	c["t_draw"] = c["t"]
	c["drag_mesh"] = r["mesh"]
	if r["mesh"] is ArrayMesh:
		(r["mesh"] as ArrayMesh).set_meta("src", [r["pv"], c["t"]])   # (its points: a picked face's overlay made from them, not read back)
		if not (r.get("patch", []) as Array).is_empty():
			(r["mesh"] as ArrayMesh).set_meta("patch_arrays", r["patch"])   # (the picked face's overlay itself, made with it)
	return r["mesh"]


## (letting go) A drag frame still being worked out: waited for and left (the full solve goes on from it).
func _drag_job_drop(c: Dictionary) -> void:
	if c.has("drag_job"):
		_drag_job_take(c)
	c.erase("drag_want")
	c.erase("drag_mesh")


## After an edit (a drag let go, a point put in...): each baked solid whose edges changed settled - its
## mesh made from its shape now, even and fine enough, quads kept (EdgeNet.settle) - and that its new
## start (its curves now its curves as made).
func settle_edges() -> void:
	for job in _settle_inputs():
		_settle_apply(job, _settle_compute(job))
	refresh_solids()


## (settling, on the main thread) What each baked solid whose edges changed needs to be settled: its
## bake (made once, kept: every later edit bends from it), the solver ready for it, the edges' moves
## from the bake to now, its edge points' places carried over, which curves moved. [{p, spec, ...}].
func _settle_inputs() -> Array:
	var out := []
	if ed == null or ed.model == null:
		return out
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	for p: MeshInstance3D in ed.parts():
		var spec: Dictionary = p.get_meta("curve_solid", {})
		if str(spec.get("kind", "")) != "edges" or not spec.has("mesh"):
			continue
		# (its edges as they were when last found unmoved: not looked at again - ninety solids' edges
		# read back and compared at every let-go was 200 ms)
		var skey := _solid_key(spec)
		var forced := p.has_meta("force_settle")
		if str(p.get_meta("settled_key", "")) == skey and not forced:
			continue
		var c0: Dictionary = spec.get("c0", {})
		var now := {}
		var moved := false
		var c0p := _c0_curves(c0)
		for id in spec.get("ids", []):
			var cv := curve_by_id(int(id))
			if cv.is_empty():
				continue
			now[int(id)] = cv.duplicate(true)
			if c0p.has(int(id)) and not EN._same_curve(cv, c0p[int(id)]):
				moved = true
		if not moved and not (forced and spec.has("orig")):
			p.set_meta("settled_key", skey)
			continue
		# (a solid too coarse for its edges to bend it - a converted model's own triangles: made finer first,
		# its surface as it was)
		if int(spec.get("dense", 0)) < 3 and _from_model(p) and _densify_solid(p):
			spec = p.get_meta("curve_solid")
		# (the bake kept as it was - every later edit bent from it)
		if not spec.has("orig"):
			spec["orig"] = {"mesh": (spec["mesh"] as Dictionary).duplicate(true), "fv": (spec.get("fv", []) as Array).duplicate(true), "c0": c0.duplicate(true)}
		var base := _orig_view(spec)
		c0 = base["c0"]
		var bnet := int(base["net"])
		var cache: Dictionary = _edge_bases().get(bnet, {}) if _edge_bases().get(bnet) is Dictionary else {}
		if cache.has("bw_job") and WorkerThreadPool.is_task_completed(int(cache["bw_job"][0])):
			# (its weights done on a worker: taken)
			WorkerThreadPool.wait_for_task_completion(int(cache["bw_job"][0]))
			cache["bw"] = cache["bw_job"][1][0]
			if cache["bw_job"][1][1] != null:
				cache["cg"] = cache["bw_job"][1][1]
			cache.erase("bw_job")
			cache.erase("r_last")
		if cache.is_empty() or not cache.has("bw") or cache.has("bw_job") or not cache.has("edge"):
			# (its solver not made yet - a first edit, or let go before its weights were done: worked out
			# with the settling, on its worker - not here, it's a second's freeze on a big solid)
			var bm: Dictionary = base["mesh"]
			var bv := PackedVector3Array()
			var bflat: Array = bm["v"]
			for i in range(0, bflat.size(), 3):
				bv.append(Vector3(bflat[i], bflat[i + 1], bflat[i + 2]))
			var be := {}
			for e in base.get("fv", []):
				be[int(e[0])] = true
			var oldc := _c0_curves(c0)
			var upc: Array = spec.get("up", [0, 0, 0])
			p.remove_meta("force_settle")
			out.append({"p": p, "spec": spec, "EN": EN, "v0": bv, "t": PackedInt32Array(bm["t"]), "cold": true, "edge": be, "old": oldc,
				"fv0": base.get("fv", []), "warm": PackedVector3Array(), "chains": (spec.get("chains", []) as Array).duplicate(true),
				"now": now, "moved": {}, "up": Vector3(upc[0], upc[1], upc[2]),
				"mat": p.mesh.surface_get_material(0) if p.mesh and p.mesh.get_surface_count() > 0 else null})
			for id in now:
				if not oldc.has(int(id)) or not EN._same_curve(now[id], oldc[int(id)]):
					(out.back()["moved"] as Dictionary)[int(id)] = true
			continue
		if cache.has("drag_job"):
			# (a drag frame still being worked out: left to finish on its own - waited for later)
			_orphans().append(int(cache["drag_job"][0]))
			cache.erase("drag_job")
			cache.erase("drag_want")
		if not cache.has("cg"):
			cache["cg"] = EN.cg_setup(cache["v"], cache["t"], cache["bw"])
		var old := _c0_curves(c0)
		var v0: PackedVector3Array = cache["v"]
		var moved_ids := {}
		for id in now:
			if not old.has(int(id)) or not EN._same_curve(now[id], old[int(id)]):
				moved_ids[int(id)] = true
		var chs0: Array = spec.get("chains", [])
		var upa: Array = spec.get("up", [0, 0, 0])
		p.remove_meta("force_settle")   # (its forced settle made - till then kept: its solver may still be on its way)
		out.append({"p": p, "spec": spec, "EN": EN, "v0": v0, "t": cache["t"], "cg": cache["cg"], "bw": cache["bw"], "nb": cache.get("nb", []),
			"edge": cache["edge"], "old": old, "fv0": base.get("fv", []), "warm": cache.get("r_last", PackedVector3Array()), "chains": (chs0 as Array).duplicate(true),
			"now": now, "moved": moved_ids, "up": Vector3(upa[0], upa[1], upa[2]),
			"mat": p.mesh.surface_get_material(0) if p.mesh and p.mesh.get_surface_count() > 0 else null})
	return out


## Worker tasks no longer wanted, still to be waited for (in _process, once they're done).
func _orphans() -> Array:
	if not has_meta("orphans"):
		set_meta("orphans", [])
	return get_meta("orphans")


## (settling - safe on a worker: it reads only what `job` holds) The bake bent to the edges now, solved
## all the way, nothing turned over, the walls' columns straightened, then settled (EdgeNet.settle).
## {v, t, fv}.
static func _settle_compute(job: Dictionary) -> Dictionary:
	var EN: GDScript = job["EN"]
	var v0: PackedVector3Array = job["v0"]
	var t: PackedInt32Array = job["t"]
	if not job.get("cold", false) and (job.get("nb", []) as Array).is_empty():
		job["nb"] = EN.neighbours(t, v0.size())   # (not made with its cache: made here)
	if job.get("cold", false):
		# (its solver made here first - the bake's edges, weights and set-up)
		job["nb"] = EN.neighbours(t, v0.size())
		var feat: Dictionary = EN.feature_edges(v0, t, job["fv0"], job["chains"], job["old"])
		job["bw"] = EN.blend_weights(v0, t, job["edge"], feat, job["up"])
		job["cg"] = EN.cg_setup(v0, t, job["bw"])
	var chs: Array = job["chains"]
	var now: Dictionary = job["now"]
	var old: Dictionary = job["old"]
	# the edges' moves from the bake to now (an unmoved edge point held)
	var moves: Dictionary = EN.edge_moves(job["fv0"], chs, old, now, v0)
	for vi in job["edge"]:
		if not moves.has(vi):
			moves[vi] = Vector3.ZERO
	# (each edge point's place carried over span by span - as the drag moved it)
	var fv_now: Array = (job["fv0"] as Array).duplicate(true)
	var maps := {}
	for e in fv_now:
		var cid := int(chs[int(e[1])]["id"]) if int(e[1]) < chs.size() else -1
		if not now.has(cid) or not old.has(cid):
			continue
		if not maps.has(cid):
			maps[cid] = EN.span_map(old[cid], now[cid])
		e[2] = EN.map_t(maps[cid], float(e[2]))
	var sol: Dictionary = EN.cg_moves(v0.size(), job["cg"], job["bw"], moves, job["warm"], 2000, 1e-6, 6)
	var d: PackedVector3Array = sol["d"]
	var pv := PackedVector3Array()
	pv.resize(v0.size())
	for i in v0.size():
		pv[i] = v0[i] + d[i]
	pv = EN.untangle(pv, v0, t, job["nb"], job["edge"])
	var td: PackedInt32Array = EN.flip_fix(pv, v0, t, job["bw"]["tri_face"])["t"]
	EN.straighten_columns(pv, fv_now, job["chains"], job["now"], job["moved"], job["bw"], job["up"], td)
	var area := 0.0
	for i in range(0, td.size(), 3):
		area += (pv[td[i + 1]] - pv[td[i]]).cross(pv[td[i + 2]] - pv[td[i]]).length() * 0.5
	var L := clampf(sqrt(area / 380.0), 0.003, 1.0) * 0.6
	# (a solid of a model's own triangles made finer: its faces not made again as grids where its edges
	# moved - fine enough to follow them already; on its thin shells the new grids folded, a saw-tooth)
	# (a solid of a model's own triangles made finer: its faces not made again as grids or cut through where
	# its edges moved - on its thin shells those folded, a saw-tooth - but its triangles made even inside
	# its faces, its shape kept: no long thin ones shading badly)
	var dense := int((job["spec"] as Dictionary).get("dense", 0)) >= 1
	var r: Dictionary = EN.settle(pv, td, fv_now, job["chains"], job["now"], 180.0, L * 0.35, {} if dense else job["moved"], L)   # (loop cuts off: they added rows on every edit, the mesh only grew)
	if dense:
		var ev: Dictionary = EN.even_faces(r["v"], r["t"], r["fv"], 6, false)   # (slid even, no flips: its quads kept)
		r["v"] = ev["v"]
		r["t"] = ev["t"]
	# (and what its first drawing and its next drag need, here too: turned outwards, its neighbours,
	# edges, weights and solver, the mesh shaded - letting go never waits on the main thread)
	var vv: PackedVector3Array = r["v"]
	# (each triangle facing the way the mesh it was bent from faces there - not turned outwards from one
	# triangle across the whole: a thin open shell, a converted plate, came out with its triangles facing
	# both ways along its folds - a saw-tooth)
	var tt: PackedInt32Array = _orient_like(vv, r["t"], pv, td) if dense and td.size() >= 3 else EN.orient(vv, r["t"])
	r["t"] = tt
	var all_edge := {}
	for e in r["fv"]:
		all_edge[int(e[0])] = true
	var feat: Dictionary = EN.feature_edges(vv, tt, r["fv"], job["chains"], job["now"])
	var bw: Dictionary = EN.blend_weights(vv, tt, all_edge, feat, job["up"])
	var topo: Dictionary = EN.corner_topo(vv.size(), tt)
	r["cache"] = {"n": vv.size() * 3, "v": vv, "t": tt, "nb": EN.neighbours(tt, vv.size()), "last": PackedVector3Array(), "edge": all_edge,
		"bw": bw, "cg": EN.cg_setup(vv, tt, bw), "pv": vv, "t_draw": tt, "topo": topo, "topo_n": tt.size()}
	r["mesh"] = with_lods(EN.shaded_fast(vv, tt, topo, null, 40.0, true), job.get("mat"))
	var flat := []
	flat.resize(vv.size() * 3)
	for i in vv.size():
		flat[i * 3] = vv[i].x
		flat[i * 3 + 1] = vv[i].y
		flat[i * 3 + 2] = vv[i].z
	r["flat"] = flat
	r["t_arr"] = Array(tt)
	# (its faces too - a press on one of them right after finds them ready)
	var fspec := {"mesh": {"v": flat, "t": r["t_arr"]}, "fv": r["fv"], "chains": job["chains"]}
	r["faces"] = _faces_make(fspec)
	_faces_ids(fspec, r["faces"])
	return r


## (worker) Mesh v / t's triangles each turned to face as the nearest triangle of mesh bv / bt faces (the one
## it was made from). A copy of t.
static func _orient_like(v: PackedVector3Array, t: PackedInt32Array, bv: PackedVector3Array, bt: PackedInt32Array) -> PackedInt32Array:
	var out := t.duplicate()
	if bv.is_empty():
		return out
	var box := AABB(bv[0], Vector3.ZERO)
	for q in bv:
		box = box.expand(q)
	# (cells about two of its triangles across - by its own edges' length, not a 24th of its size: a dense
	# solid's cells held hundreds of triangles each, every one looked at for every triangle - seconds)
	var el := 0.0
	var ne := 0
	for i in range(0, bt.size(), 3):
		el += bv[bt[i]].distance_to(bv[bt[i + 1]]) + bv[bt[i + 1]].distance_to(bv[bt[i + 2]]) + bv[bt[i + 2]].distance_to(bv[bt[i]])
		ne += 3
	var cell := maxf(el / maxf(ne, 1) * 2.0, box.size.length() / 200.0)
	var g := _tri_grid(bv, bt, maxf(minf(box.size.length(), cell * 24.0), 1e-4))
	for i in range(0, out.size(), 3):
		var a := v[out[i]]
		var b := v[out[i + 1]]
		var c := v[out[i + 2]]
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-24:
			continue
		var near := _nearest_on(g, bv, bt, (a + b + c) / 3.0)
		var bi := int(near[1])
		if bi < 0:
			continue
		var bn := (bv[bt[bi + 1]] - bv[bt[bi]]).cross(bv[bt[bi + 2]] - bv[bt[bi]])
		if n.dot(bn) < 0.0:
			var k := out[i + 1]
			out[i + 1] = out[i + 2]
			out[i + 2] = k
	return out


## (settling, on the main thread) A settled mesh `r` made the solid's new start: its mesh, edge points and
## curves now.
func _settle_apply(job: Dictionary, r: Dictionary) -> void:
	var p: MeshInstance3D = job["p"]
	if not is_instance_valid(p):
		return
	var spec: Dictionary = (job["spec"] as Dictionary).duplicate()   # (its arrays replaced below, not changed: a shallow copy)
	var flat: Array = r["flat"] if r.has("flat") else []
	if not r.has("flat"):
		for q in (r["v"] as PackedVector3Array):
			flat.append_array([q.x, q.y, q.z])
	spec["mesh"] = {"v": flat, "t": r["t_arr"] if r.has("t_arr") else Array(r["t"])}
	spec["fv"] = r["fv"]
	if r.get("faces") is Dictionary:
		_faces_memo.push_front([spec["mesh"]["v"], spec["mesh"]["t"], spec["fv"], spec.get("chains"), r["faces"]])
		if _faces_memo.size() > FACES_MEMO:
			_faces_memo.resize(FACES_MEMO)
	var cz := {}
	for id in job["now"]:
		cz[str(int(id))] = to_json([job["now"][id]])[0]
	spec["c0"] = cz
	spec["tied"] = true
	spec["qcaps"] = true
	spec["sealed"] = true
	if r.has("cache"):
		# (drawn and ready for the next drag already - worked out with it)
		spec["oriented"] = true
		_edge_bases()[int(spec.get("net", 0))] = r["cache"]
		p.set_meta("curve_solid", spec)
		var m: ArrayMesh = r["mesh"]
		if m and p.mesh and p.mesh.get_surface_count() > 0 and m.get_surface_count() > 0:
			m.surface_set_material(0, p.mesh.surface_get_material(0))
		p.mesh = m
		p.set_meta("curve_solid_key", _solid_key(spec))
		ed.view.request()
		return
	spec.erase("oriented")   # (turned outwards again on its next drawing)
	_edge_bases().erase(int(spec.get("net", 0)))
	p.set_meta("curve_solid", spec)
	p.remove_meta("curve_solid_key")


## An interactive edit let go (a drag): its undo step made once its baked solids have settled - worked
## out on a worker meanwhile (the view keeps its frame rate; the last drag frame shows till then). Any
## new edit first waits for it (_settle_finish).
func _changed_async(name: String, before: Array) -> void:
	_settle_finish()
	var jobs := _settle_inputs()
	if jobs.is_empty():
		_changed(name, before)
		return
	var holders := []
	for job in jobs:
		var h := [null]
		var j: Dictionary = job
		var id := WorkerThreadPool.add_task(func(): h[0] = _settle_compute(j))
		holders.append([id, h, job])
	set_meta("settling", {"name": name, "before": before, "jobs": holders})


## The settling started by _changed_async: taken when its work's done (`wait`: waited for) - the meshes
## applied and the undo step made. True - nothing left settling.
func _settle_finish(wait := true) -> bool:
	if not has_meta("settling"):
		return true
	var st: Dictionary = get_meta("settling")
	for h in st["jobs"]:
		if not wait and not WorkerThreadPool.is_task_completed(int(h[0])):
			return false
	remove_meta("settling")
	for h in st["jobs"]:
		WorkerThreadPool.wait_for_task_completion(int(h[0]))
		_settle_apply(h[2], h[1][0])
	refresh_solids()
	_record(str(st["name"]), st["before"])
	# (the faces at the edges it moved laid out again by the topology rules - the full layout, in the background,
	# put into this same undo step when it's done)
	if SETTLE_RELAYOUT:
		for h in st["jobs"]:
			var job: Dictionary = h[2]
			var p = job["p"]
			if not is_instance_valid(p) or int((job["spec"] as Dictionary).get("dense", 0)) >= 1 or (job.get("moved", {}) as Dictionary).is_empty():
				continue
			var chs: Array = ((p as Node).get_meta("curve_solid", {}) as Dictionary).get("chains", [])
			var idx := []
			for ci in chs.size():
				if (job["moved"] as Dictionary).has(int(chs[ci]["id"])):
					idx.append(ci)
			if not idx.is_empty():
				set_meta("remesh_after", p)
				set_meta("remesh_after_only", idx)
				set_meta("remesh_after_merge", true)
				break
	return true


## Before a save: each baked solid's edges made its own again from where they are now (its mesh as it
## is, its curves as they are) - what's saved opens as it was.
func rebase_edges() -> void:
	if ed == null or ed.model == null:
		return
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	for p: MeshInstance3D in ed.parts():
		var spec: Dictionary = p.get_meta("curve_solid", {})
		if str(spec.get("kind", "")) != "edges":
			continue
		spec = spec.duplicate(true)
		if spec.has("mesh"):
			# (the even mesh as it is now - its points where they've been moved - and its curves now)
			var cache: Dictionary = _edge_bases().get(int(spec.get("net", 0)), {}) if _edge_bases().get(int(spec.get("net", 0))) is Dictionary else {}
			if not cache.is_empty() and not (cache["last"] as PackedVector3Array).is_empty():
				var v0: PackedVector3Array = cache["v"]
				var d: PackedVector3Array = cache["last"]
				var flat := []
				for i in v0.size():
					var q := v0[i] + d[i]
					flat.append_array([q.x, q.y, q.z])
				spec["mesh"]["v"] = flat
				_edge_bases().erase(int(spec.get("net", 0)))
			var cz := {}
			for id in spec.get("ids", []):
				var cv := curve_by_id(int(id))
				if not cv.is_empty():
					cz[str(int(id))] = to_json([cv])[0]
			spec["c0"] = cz
			p.set_meta("curve_solid", spec)
			p.set_meta("curve_solid_key", _solid_key(spec))
			continue
		var c0: Dictionary = spec.get("c0", {})
		for ch: Dictionary in spec.get("chains", []):
			var id := int(ch["id"])
			var c := curve_by_id(id)
			var olds := from_json([c0.get(str(id), {})]) if c0.has(str(id)) else []
			if c.is_empty() or olds.is_empty():
				continue
			var pts: Array = ch["pts"]
			for i in pts.size():
				var q: Vector3 = EN._v3(pts[i]) + (EN.at(c, float(ch["t"][i])) - EN.at(olds[0], float(ch["t"][i])))
				pts[i] = [q.x, q.y, q.z]
			c0[str(id)] = to_json([c])[0]
		spec["c0"] = c0
		_edge_bases()[int(spec.get("net", 0))] = p.mesh
		p.set_meta("curve_solid", spec)
		p.set_meta("curve_solid_key", _solid_key(spec))


func _bake_btn() -> void:
	bake_solid()


func _bake_set(p: MeshInstance3D, st: Array, spec: Dictionary, nm := "", parts_out := [], gone := false) -> void:
	for e in parts_out:
		var q: Node = e[0]
		if not is_instance_valid(q):
			continue
		if gone and q.get_parent():
			q.get_parent().remove_child(q)
		elif not gone and q.get_parent() == null and is_instance_valid(e[1]):
			(e[1] as Node).add_child(q)
			(e[1] as Node).move_child(q, mini(int(e[2]), (e[1] as Node).get_child_count() - 1))
	if gone and not parts_out.is_empty():
		ed.sel_parts = (ed.sel_parts as Array).filter(func(q): return is_instance_valid(q) and q.is_inside_tree())
		if is_instance_valid(p):
			ed.select_part(p)
	if is_instance_valid(p):
		p.set_meta("curve_solid", spec)
		if nm != "":
			p.name = nm
		ed._fill_parts()
	_set_state(st)
	var t = _w("tree")
	if t:
		(t as Node).set_meta("sig", 0)
	_refresh_panel()


## What baking recipe `spec` makes: {levels: [{lo, hi, curves}], live: [steps kept], gone_ids, keep_ids,
## skipped, segs} or {error}.
func bake_plan(spec: Dictionary, extra := []) -> Dictionary:
	var chain := []   # the steps on top of the base, first to last: {op, b, b_xf}
	var base := spec
	while str(base.get("kind", "")) == "bool":
		chain.push_front({"op": str(base.get("op", "difference")), "b": base.get("b", {}), "b_xf": base.get("b_xf", [])})
		base = base.get("a", {})
	if base.has("pieces"):
		if chain.is_empty() and extra.is_empty():
			return {"error": "it's baked already - its edges are its own: reshape them."}
		return {"error": "it's baked already: its edges are its own (bake the other solids into it from them)."}
	if not str(base.get("kind", "")) in ["extrude", "baked"]:
		return {"error": "only extrusions bake (this solid is a %s)." % str(base.get("kind", "?"))}
	var cs0 := curves_of(base.get("ids", []))
	if cs0.is_empty():
		return {"error": "its edges are gone."}
	var n: Vector3 = (cs0[0].get("n", Vector3.UP) as Vector3).normalized()
	var u := _any_perp(n)
	var v := n.cross(u)
	var bk := {"n": n, "u": u, "v": v, "prisms": []}
	var bt = _bake_leaf(base, Transform3D(), bk)
	if bt == null:
		return {"error": "its edges must be closed and flat across its axis."}
	var gone := spec_ids(base)
	var keep := []
	var live := []
	var skipped := 0
	var stop := false
	for st: Dictionary in chain:
		var b_tree = null if stop else _bake_tree(st["b"], xf_of(st["b_xf"]), bk)
		if b_tree == null:
			stop = true   # (not along the axis / not an extrusion: it - and all after it - stay live)
		elif not _bake_touch(bt, b_tree, bk):
			b_tree = null   # (it doesn't touch the solid: not part of the bake)
		if b_tree == null:
			live.append(st)
			keep.append_array(spec_ids(st["b"]))
			skipped += 1
			continue
		bt = {"op": st["op"], "a": bt, "b": b_tree}
		gone.append_array(spec_ids(st["b"]))
	# other solids touching it (or touching one that does): joined in - their parts go
	var merged := []
	var more := true
	while more:
		more = false
		for e: Dictionary in extra:
			if e["part"] in merged:
				continue
			var n0: int = bk["prisms"].size()
			var e_tree = _bake_tree(e["b"], xf_of(e["b_xf"]), bk)
			if e_tree == null or not _bake_touch(bt, e_tree, bk):
				bk["prisms"].resize(n0)   # (not part of it: its prisms forgotten)
				continue
			bt = {"op": "union", "a": bt, "b": e_tree}
			gone.append_array(spec_ids(e["b"]))
			merged.append(e["part"])
			more = true
	# the levels: between each two heights where a curve's extrusion starts or ends - the same curves
	# at work: one level
	var cuts := []
	for pr: Dictionary in bk["prisms"]:
		for h in [pr["lo"], pr["hi"]]:
			if not cuts.any(func(q): return absf(q - h) < 1e-6):
				cuts.append(h)
	cuts.sort()
	var levels := []
	for i in range(cuts.size() - 1):
		var lo: float = cuts[i]
		var hi: float = cuts[i + 1]
		var mid := (lo + hi) * 0.5
		var key := []
		for k in bk["prisms"].size():
			if bk["prisms"][k]["lo"] < mid and mid < bk["prisms"][k]["hi"]:
				key.append(k)
		if not levels.is_empty() and levels.back()["key"] == key and absf(levels.back()["hi"] - lo) < 1e-6:
			levels.back()["hi"] = hi
		else:
			levels.append({"lo": lo, "hi": hi, "key": key})
	if chain.size() == skipped and merged.is_empty() and not base.has("roles") and not base.has("per") and cs0.size() == 1:
		return {"error": "nothing to bake - it's made of one edge already."}
	var items := _bake_features(bt, bk)   # (its features: one body outline, the cuts in it)
	if items.is_empty():
		for lv: Dictionary in levels:   # (else: a set of curves a level)
			var rs := _bake_eval(bt, (float(lv["lo"]) + float(lv["hi"])) * 0.5, bk)
			for c: Dictionary in _bake_curves(rs, float(lv["lo"]), bk):
				items.append({"c": c, "role": "cut" if c.get("hole", false) else "add", "h": float(lv["hi"]) - float(lv["lo"])})
	if items.is_empty():
		return {"error": "nothing's left of it to bake."}
	return {"items": items, "live": live, "gone_ids": gone, "keep_ids": keep, "skipped": skipped, "merged": merged, "segs": int(base.get("segs", segs))}


## The bake as the solid's features (what it was made as - one body, the cuts in it), not slices:
## the added outlines that span the same heights joined into one body outline (a cut going right
## through it: a hole or bite of that outline); each other cut trimmed to the body (the part of it
## that cuts) - its curve on the surface it enters from (a pocket from the top: on the top, cut
## down). [{c: curve dict at its plane, role: add|cut, h: height from its plane (minus: down)}]
## ([] - it can't be said so: a common part, or the result isn't the same - then levels).
func _bake_features(bt: Dictionary, bk: Dictionary) -> Array:
	var adds := []
	var cuts := []
	if not _feat_walk(bt, 1, adds, cuts, bk):
		return []
	if adds.is_empty():
		return []
	var groups := {}
	for k in adds:
		var pr: Dictionary = bk["prisms"][k]
		var key := "%.5f|%.5f" % [pr["lo"], pr["hi"]]
		if not groups.has(key):
			groups[key] = {"lo": pr["lo"], "hi": pr["hi"], "r": [], "r0": []}
		groups[key]["r"] = _rs_union(groups[key]["r"], [{"o": pr["f"], "h": []}])
	for g: Dictionary in groups.values():
		g["r0"] = g["r"].duplicate()
	var top := -INF
	var bottom := INF
	for g: Dictionary in groups.values():
		top = maxf(top, g["hi"])
		bottom = minf(bottom, g["lo"])
	var kept_cuts := []
	for k in cuts:
		var pr: Dictionary = bk["prisms"][k]
		var cut := [{"o": pr["f"], "h": []}]
		var touched := []
		var all_through := true
		for g: Dictionary in groups.values():
			if pr["hi"] <= g["lo"] + 1e-6 or pr["lo"] >= g["hi"] - 1e-6 or _rs_and(g["r0"], cut).is_empty():
				continue
			touched.append(g)
			if pr["lo"] <= g["lo"] + 1e-6 and pr["hi"] >= g["hi"] - 1e-6:
				g["r"] = _rs_sub(g["r"], cut)   # (right through: part of its outline)
			else:
				all_through = false
		if touched.is_empty() or all_through:
			continue
		var body := []
		var lo := INF
		var hi := -INF
		for g: Dictionary in touched:
			body = _rs_union(body, g["r0"])
			lo = minf(lo, g["lo"])
			hi = maxf(hi, g["hi"])
		# (trimmed to the body grown a hair: its edge just outside the body's, never along it - two
		# outlines drawn along the same edge leave slivers between them)
		var size := 0.0
		for r: Dictionary in body:
			size = maxf(size, sqrt(absf(_area2(r["o"]))))
		var grown := []
		for r: Dictionary in body:
			for g: PackedVector2Array in Geometry2D.offset_polygon(r["o"], maxf(1e-3, size * 0.005)):
				if not Geometry2D.is_polygon_clockwise(g):
					grown.append({"o": g, "h": []})
		var trimmed := _rs_and(cut, grown)
		for r: Dictionary in trimmed:
			if not (r["h"] as Array).is_empty():
				return []   # (a cut with an island left in it: not a feature)
		kept_cuts.append({"r": trimmed, "lo": maxf(pr["lo"], lo), "hi": minf(pr["hi"], hi), "bottom": lo, "top": hi})
	var polys := []
	var used := []
	for pr: Dictionary in bk["prisms"]:
		polys.append(pr["f"])
		used.append(pr["c"])
	var out := []
	for g: Dictionary in groups.values():
		for r: Dictionary in g["r"]:
			out.append({"f": r["o"], "role": "add", "lo": g["lo"], "hi": g["hi"], "at": g["lo"]})
			for hl in r["h"]:
				out.append({"f": hl, "role": "cut", "lo": g["lo"], "hi": g["hi"], "at": g["lo"]})
	for kc: Dictionary in kept_cuts:
		# (on the surface it enters from: the top - cut down; else the bottom - cut up)
		var from_top: bool = not (kc["lo"] <= kc["bottom"] + 1e-5)   # (open at the bottom of what it cuts: there; else the top)
		for r: Dictionary in kc["r"]:
			out.append({"f": r["o"], "role": "cut", "lo": kc["lo"], "hi": kc["hi"], "at": kc["hi"] if from_top else kc["lo"]})
	# the same solid? (each height's cross-section as the tree makes it, against the features')
	var hs := []
	for it: Dictionary in out:
		hs.append_array([it["lo"], it["hi"]])
	for pr: Dictionary in bk["prisms"]:
		hs.append_array([pr["lo"], pr["hi"]])
	hs.sort()
	for i in range(hs.size() - 1):
		if hs[i + 1] - hs[i] < 1e-6:
			continue
		var t := (float(hs[i]) + float(hs[i + 1])) * 0.5
		var want := _bake_eval(bt, t, bk)
		var a := []
		var c := []
		for it: Dictionary in out:
			if it["lo"] < t and t < it["hi"]:
				(a if it["role"] == "add" else c).append({"o": it["f"], "h": []})
		var got := _rs_sub(_rs_union([], a), c)
		var size := _rs_area(want)
		var diff := _rs_area(_rs_sub(want, got)) + _rs_area(_rs_sub(got, want))
		if diff > maxf(size * 0.01, 1e-7):
			return []
	var items := []
	for it: Dictionary in out:
		var e := _loop_curve(it["f"], float(it["at"]), bk, polys, used)
		if e.is_empty():
			continue
		var h: float = float(it["hi"]) - float(it["lo"])
		items.append({"c": e, "role": it["role"], "h": -h if absf(float(it["at"]) - float(it["hi"])) < 1e-6 and absf(float(it["at"]) - float(it["lo"])) > 1e-6 else h})
	return items


## The tree's prisms by what they end up doing: adds and cuts (false: a common part - not features).
func _feat_walk(node: Dictionary, sign: int, adds: Array, cuts: Array, bk: Dictionary) -> bool:
	if node.has("adds"):
		for k in node["adds"]:
			(adds if sign > 0 else cuts).append(k)
		for k in node["cuts"]:
			(cuts if sign > 0 else adds).append(k)
		return true
	match str(node["op"]):
		"union":
			return _feat_walk(node["a"], sign, adds, cuts, bk) and _feat_walk(node["b"], sign, adds, cuts, bk)
		"difference":
			return _feat_walk(node["a"], sign, adds, cuts, bk) and _feat_walk(node["b"], -sign, adds, cuts, bk)
	return false


static func _rs_area(rs: Array) -> float:
	var a := 0.0
	for r: Dictionary in rs:
		a += absf(_area2(r["o"]))
		for hl in r["h"]:
			a -= absf(_area2(hl))
	return a


## Loop `f` (the bake's 2D) as a curve on the plane at height `t`: one of the old curves come through
## whole - that curve (a circle stays a circle); else a lean path through its corners.
func _loop_curve(f: PackedVector2Array, t: float, bk: Dictionary, polys: Array, used: Array) -> Dictionary:
	var n: Vector3 = bk["n"]
	var e := _same_curve(f, polys, used)
	if not e.is_empty():
		e = _flat_copy(e, n, n * t)
		e["n"] = n
		return e
	var c := fit_path(_tidy(f))
	if c.is_empty():
		return {}
	var k3 := PackedVector3Array()
	for q: Vector2 in c["pts"]:
		k3.append(bk["u"] * q.x + bk["v"] * q.y + n * t)
	e = {"kind": "path" if c["curved"] else "line", "ctrl": k3, "closed": true, "n": n}
	if c["curved"]:
		e["sharp"] = c["sharp"]
	return e


## Recipe `spec` placed by `xf` as the bake's tree (null: it can't bake - not extrusions along the axis).
func _bake_tree(spec: Dictionary, xf: Transform3D, bk: Dictionary):
	if str(spec.get("kind", "")) == "bool":
		var a = _bake_tree(spec.get("a", {}), xf, bk)
		var b = _bake_tree(spec.get("b", {}), xf * xf_of(spec.get("b_xf", [])), bk)
		if a == null or b == null:
			return null
		return {"op": str(spec.get("op", "difference")), "a": a, "b": b}
	if not str(spec.get("kind", "")) in ["extrude", "baked"] or spec.has("pieces"):
		return null
	return _bake_leaf(spec, xf, bk)


## An extrusion step as prisms (each curve's outline and the heights along the axis it spans):
## {adds: [prism index...], cuts: [...]} (null: a curve open, gone, or not across the axis).
func _bake_leaf(spec: Dictionary, xf: Transform3D, bk: Dictionary):
	var cs := curves_of(spec.get("ids", []))
	if cs.is_empty():
		return null
	var n: Vector3 = bk["n"]
	var roles: Dictionary = spec.get("roles", {}) if spec.get("roles") is Dictionary else {}
	var per: Dictionary = spec.get("per", {}) if spec.get("per") is Dictionary else {}
	var leaf := {"adds": [], "cuts": []}
	for c0: Dictionary in cs:
		var c := baked(c0, xf)
		var cn: Vector3 = (c.get("n", Vector3.UP) as Vector3).normalized()
		if not c.get("closed", false) or absf(cn.dot(n)) < 0.999:
			return null
		var s := sample(c)
		if s.size() < 3:
			return null
		var f := PackedVector2Array()
		for q in s:
			f.append(Vector2(q.dot(bk["u"]), q.dot(bk["v"])))
		if Geometry2D.is_polygon_clockwise(f):
			f.reverse()
		var id := str(int(c0.get("id", -1)))
		var o: Dictionary = per.get(id, {})
		var h := float(o.get("value", spec.get("value", 0.0)))
		var both := bool(o.get("both", spec.get("both", false)))
		var s0 := _plane_height(s, n)
		var lo := s0 - absf(h) * 0.5 if both else minf(s0, s0 + h * signf(cn.dot(n)))
		var hi := s0 + absf(h) * 0.5 if both else maxf(s0, s0 + h * signf(cn.dot(n)))
		if hi - lo < 1e-6:
			continue
		var flat := c.duplicate(true)
		flat.erase("id")
		flat.erase("name")
		flat.erase("hidden")
		bk["prisms"].append({"f": f, "lo": lo, "hi": hi, "c": flat})
		var k: int = bk["prisms"].size() - 1
		(leaf["cuts"] if str(roles.get(id, "add")) == "cut" else leaf["adds"]).append(k)
	return leaf


## The bake tree's cross-section at height `t` along the axis: regions [{o: outline, h: [holes]}].
func _bake_eval(node: Dictionary, t: float, bk: Dictionary, g := 0.0) -> Array:
	if node.has("adds"):
		var adds := []
		var cuts := []
		for k in node["adds"]:
			if bk["prisms"][k]["lo"] - g < t and t < bk["prisms"][k]["hi"] + g:
				adds.append({"o": bk["prisms"][k]["f"], "h": []})
		for k in node["cuts"]:
			if bk["prisms"][k]["lo"] - g < t and t < bk["prisms"][k]["hi"] + g:
				cuts.append({"o": bk["prisms"][k]["f"], "h": []})
		return _rs_sub(_rs_union([], adds), cuts)
	var a := _bake_eval(node["a"], t, bk, g)
	var b := _bake_eval(node["b"], t, bk, g)
	match str(node["op"]):
		"union": return _rs_union(a, b)
		"intersection": return _rs_and(a, b)
	return _rs_sub(a, b)


## Tool tree `b` touches (overlaps, or meets) solid tree `a` somewhere.
func _bake_touch(a: Dictionary, b: Dictionary, bk: Dictionary) -> bool:
	var hs := []
	for pr: Dictionary in bk["prisms"]:
		hs.append_array([pr["lo"], pr["hi"]])
	hs.sort()
	var ts := hs.duplicate()   # (every height where one starts or ends - one stacked on another touches - and between them)
	for i in range(hs.size() - 1):
		ts.append((float(hs[i]) + float(hs[i + 1])) * 0.5)
	for t in ts:
		var ra := _bake_eval(a, t, bk, 1e-4)
		var rb := _bake_eval(b, t, bk, 1e-4)
		for x in ra:
			for y in rb:
				for gp: PackedVector2Array in Geometry2D.offset_polygon(_rs_key(y), 1e-4):
					if not Geometry2D.intersect_polygons(_rs_key(x), gp).is_empty():
						return true
	return false


## Regions as curves on the plane at height `lo` (an outline or hole that is one of the curves come
## through whole: that curve - a circle stays a circle; otherwise a lean path through its corners).
func _bake_curves(rs: Array, lo: float, bk: Dictionary) -> Array:
	var n: Vector3 = bk["n"]
	var u: Vector3 = bk["u"]
	var v: Vector3 = bk["v"]
	var polys := []
	var used := []
	for pr: Dictionary in bk["prisms"]:
		polys.append(pr["f"])
		used.append(pr["c"])
	var out := []
	for r: Dictionary in rs:
		var loops: Array = [[r["o"], false]]
		for hl in r["h"]:
			loops.append([hl, true])
		for L in loops:
			var f: PackedVector2Array = L[0]
			var e := _same_curve(f, polys, used)
			if not e.is_empty():
				e = _flat_copy(e, n, n * lo)
				e["n"] = n
			else:
				var c := fit_path(_tidy(f))
				if c.is_empty():
					continue
				var k3 := PackedVector3Array()
				for q: Vector2 in c["pts"]:
					k3.append(u * q.x + v * q.y + n * lo)
				e = {"kind": "path" if c["curved"] else "line", "ctrl": k3, "closed": true, "n": n}
				if c["curved"]:
					e["sharp"] = c["sharp"]
			e["hole"] = L[1]
			out.append(e)
	return out


# (regions - outlines with their holes - combined: each as one outline cut to its holes (a keyhole),
# the result's outlines given back their holes)


static func _rs_and(a: Array, b: Array) -> Array:
	var out := []
	for s: Dictionary in a:
		for t: Dictionary in b:
			out.append_array(_rs_group(Geometry2D.intersect_polygons(_rs_key(s), _rs_key(t))))
	return out
