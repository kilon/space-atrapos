@abstract
extends "res://scripts/editor/mesh/curve/ct_ops.gd"
## CurveTools 8/11 - operations on solids' meshes: auto join, merge by distance, extrude face, remesh by the topology rules.
## CurveTools is one class in a chain of files, each extending the one before (scripts/editor/mesh/curve/):
## ct_base < ct_solids < ct_ecurve < ct_bake < ct_pick < ct_input < ct_ops < ct_mesh_ops < ct_view < ct_panel
## < curve_tools.gd - the class the editor makes and calls. A function may call any in its own file or below;
## one defined higher up but called lower down is declared @abstract at the end of ct_base.

# --- auto join: solids meeting along one edge made one ---------------------------------------------

## Auto join: the solids (made from edges) that meet along an edge - an edge of each in nearly the same
## place, nearly the same shape, the surface stopping at it on both sides - made one solid each group: one
## of each pair of edges kept, the meshes welded along it (no gap, quads kept - auto_join.gd), each part of
## it its own material still, its bone weights from its old solid's. Only solids on the same bone join.
## Worked out on a worker; one undo step when it lands. `ps`: the solids to look at ([] - the selected, two
## or more, else all); `must`: only groups with one of these in. False - nothing to look at, or already going.
func auto_join(ps: Array = [], quiet := false, must: Array = []) -> bool:
	if ed == null or ed.model == null or has_meta("join_job"):
		return false
	if ps.is_empty():
		var sp0: Array = ed.selected_parts()
		ps = sp0 if sp0.size() >= 2 else ed.parts()
	var AJ: GDScript = load("res://scripts/editor/mesh/auto_join.gd")
	var inv := _mx().affine_inverse()
	var cand := []
	var solids := []
	var mats := []   # (every material, once: the solids' by their number in it)
	var users := {}   # curve id -> how many solids use it
	for q: MeshInstance3D in ed.parts():
		for id in spec_ids(q.get_meta("curve_solid", {})):
			users[int(id)] = int(users.get(int(id), 0)) + 1
	for p in ps:
		if not (p is MeshInstance3D) or not is_instance_valid(p) or not (p as Node).is_inside_tree() or not (p as Node3D).is_visible_in_tree():
			continue
		var sp: Dictionary = (p as Node).get_meta("curve_solid", {})
		if str(sp.get("kind", "")) != "edges" or not sp.has("mesh") or sp.has("faces") or (p as MeshInstance3D).mesh == null:
			continue
		if (sp.get("ids", []) as Array).any(func(id): return int(users.get(int(id), 0)) > 1):
			continue   # (an edge another solid uses too: left as it is)
		var cs := {}
		for id in sp.get("ids", []):
			cs[int(id)] = curve_by_id(int(id))
		var mat := _join_material(p)
		var mi := mats.find(mat)
		if mi < 0:
			mi = mats.size()
			mats.append(mat)
		var skinned: bool = (p as Node).has_meta("weight_src") or (p as MeshInstance3D).skin != null
		solids.append({"group": "%s|%s" % [str(sp.get("bone_name", "")), skinned], "xf": inv * (p as Node3D).global_transform, "spec": sp,
			"curves": cs, "mat": mi, "v": sp["mesh"]["v"], "t": sp["mesh"]["t"], "fv": sp.get("fv", []), "chains": sp.get("chains", []), "c0": sp.get("c0", {})})
		cand.append(p)
	if solids.size() < 2:
		if not quiet:
			ed._say("Auto join: no two solids made from edges to look at.")
		return false
	var must_i := {}
	for p in must:
		var i := cand.find(p)
		if i >= 0:
			must_i[i] = true
	var tol := merge_dist()
	var h := [null]
	var id := WorkerThreadPool.add_task(func(): h[0] = _join_compute(AJ, solids, tol, must_i), false, "ECurves: auto join")
	set_meta("join_job", [id, h, cand, solids, mats, quiet])
	if not quiet:
		ed._say("Auto join: looking for solids that meet...")
	return true


## A solid's material (what it's drawn with).
static func _join_material(p: MeshInstance3D) -> Material:
	if p.material_override:
		return p.material_override
	if p.mesh and p.mesh.get_surface_count() > 0:
		return p.get_surface_override_material(0) if p.get_surface_override_material(0) else p.mesh.surface_get_material(0)
	return null


## (on a worker) The pairs of edges, the groups of solids they join, each group joined. [{members (solids by
## number, the first kept), rels (each one's place in the first's), r (auto_join.join's result)}...].
static func _join_compute(AJ: GDScript, solids: Array, tol: float, must_i: Dictionary) -> Array:
	var pairs: Array = AJ.find_pairs(solids, tol)
	if pairs.is_empty():
		return []
	# groups: solids linked by pairs
	var root := range(solids.size())
	var find := func(x: int, rt: Array) -> int:
		while int(rt[x]) != x:
			x = int(rt[x])
		return x
	for pr in pairs:
		var a: int = find.call(int(pr[0]), root)
		var b: int = find.call(int(pr[2]), root)
		if a != b:
			root[b] = a
	var groups := {}
	for pr in pairs:
		var g: int = find.call(int(pr[0]), root)
		if not groups.has(g):
			groups[g] = {"members": [], "pairs": []}
		for k in [int(pr[0]), int(pr[2])]:
			if not k in groups[g]["members"]:
				(groups[g]["members"] as Array).append(k)
		(groups[g]["pairs"] as Array).append(pr)
	var out := []
	for g in groups:
		var mem: Array = groups[g]["members"]
		if not must_i.is_empty() and not mem.any(func(k): return must_i.has(int(k))):
			continue
		# (the one with the most triangles kept - the others brought into its place)
		mem.sort_custom(func(x, y): return (solids[x]["t"] as Array).size() > (solids[y]["t"] as Array).size())
		var a_xf: Transform3D = solids[mem[0]]["xf"]
		var parts := []
		var rels := {}
		var where := {}
		for li in mem.size():
			var s: Dictionary = solids[mem[li]]
			where[int(mem[li])] = li
			var rel: Transform3D = a_xf.affine_inverse() * (s["xf"] as Transform3D)
			rels[int(mem[li])] = rel
			var mv: Array = s["v"]
			var v := PackedVector3Array()
			v.resize(mv.size() / 3)
			for i in v.size():
				v[i] = rel * Vector3(mv[i * 3], mv[i * 3 + 1], mv[i * 3 + 2])
			var c0 := {}
			var src_c0: Dictionary = s["c0"]
			for k in src_c0:
				var cs := from_json([src_c0[k]])
				if not cs.is_empty():
					c0[k] = to_json([baked(cs[0], rel) if li > 0 else cs[0]])[0]
			parts.append({"v": v, "t": PackedInt32Array(s["t"]), "fv": s["fv"], "chains": s["chains"], "c0": c0, "mat": int(s["mat"])})
		var jp := []
		for pr in groups[g]["pairs"]:
			var ca := _chain_at(solids[int(pr[0])]["chains"], int(pr[1]))
			var cb := _chain_at(solids[int(pr[2])]["chains"], int(pr[3]))
			var la: int = where[int(pr[0])]
			var lb: int = where[int(pr[2])]
			if lb < la:
				# (the kept solid's edge kept: the pair turned round)
				jp.append([lb, cb, la, ca])
			else:
				jp.append([la, ca, lb, cb])
		jp.sort_custom(func(x, y): return int(x[2]) < int(y[2]))
		out.append({"members": mem, "rels": rels, "r": AJ.join(parts, jp)})
	return out


static func _chain_at(chains: Array, id: int) -> int:
	for ci in chains.size():
		if int(chains[ci]["id"]) == id:
			return ci
	return -1


## (each frame) An auto join worked out: put in - one undo step for all its groups.
func _join_step() -> void:
	var j: Array = get_meta("join_job")
	if not WorkerThreadPool.is_task_completed(int(j[0])):
		return
	WorkerThreadPool.wait_for_task_completion(int(j[0]))
	remove_meta("join_job")
	var res = j[1][0]
	var cand: Array = j[2]
	var solids: Array = j[3]
	var mats: Array = j[4]
	var quiet: bool = j[5]
	var groups := []
	var failed := 0
	for g: Dictionary in (res if res is Array else []):
		if (g["r"] as Dictionary).has("error"):
			failed += 1
			continue
		var ok := true
		for k in g["members"]:
			var p = cand[int(k)]
			# (changed since it was looked at - edited, deleted: that group left out)
			if not is_instance_valid(p) or not (p as Node).is_inside_tree() or (p as Node).get_meta("curve_solid", {}) != solids[int(k)]["spec"]:
				ok = false
		if ok:
			groups.append(g)
	if groups.is_empty():
		if not quiet or failed > 0:
			ed._say("Auto join: no solids meet along an edge%s." % ((" (%d group%s couldn't be welded)" % [failed, "" if failed == 1 else "s"]) if failed > 0 else ""))
		return
	var before := _state()
	var rows_before := []
	var rows_after := []
	var outs := []
	var n_parts := 0
	var n_shared := 0
	for g: Dictionary in groups:
		var mem: Array = g["members"]
		var r: Dictionary = g["r"]
		var a: MeshInstance3D = cand[int(mem[0])]
		var keep_ids := {}
		for id in r["ids"]:
			keep_ids[int(id)] = true
		# the others' edges brought into the kept one's place (it carries them now); the dropped ones gone
		var dropped := {}
		for li in range(1, mem.size()):
			var rel: Transform3D = g["rels"][int(mem[li])]
			for id in (solids[int(mem[li])]["spec"] as Dictionary).get("ids", []):
				var ci := _curve_index(int(id))
				if ci < 0:
					continue
				if keep_ids.has(int(id)):
					curves[ci] = baked(curves[ci], rel)
				else:
					dropped[int(id)] = true
		for id in (solids[int(mem[0])]["spec"] as Dictionary).get("ids", []):
			if not keep_ids.has(int(id)):
				dropped[int(id)] = true
		curves = curves.filter(func(c): return not dropped.has(int(c.get("id", -1))))
		n_shared += dropped.size()
		# the materials: the kept one's first
		var local := []
		var gl := []
		for k in mem:
			var gi: int = solids[int(k)]["mat"]
			if not gi in gl:
				gl.append(gi)
				local.append(mats[gi])
		var flat := []
		for q in (r["v"] as PackedVector3Array):
			flat.append_array([q.x, q.y, q.z])
		var a_spec: Dictionary = solids[int(mem[0])]["spec"]
		var spec := {"kind": "edges", "ids": r["ids"], "net": int(Time.get_ticks_usec() % 2000000000) + n_parts, "chains": r["chains"], "c0": r["c0"],
			"mesh": {"v": flat, "t": Array(r["t"])}, "fv": r["fv"], "tied": true, "qcaps": true, "sealed": false, "paired": false,
			"dense": (mem.map(func(k): return int((solids[int(k)]["spec"] as Dictionary).get("dense", 0))) as Array).max(), "joined": mem.size()}
		for key in ["converted", "up", "bone", "bone_name"]:
			if a_spec.has(key):
				spec[key] = a_spec[key]
		if local.size() > 1:
			spec["mats"] = {"anchors": (r["anchors"] as Array).map(func(an): return [an[0], gl.find(int(an[1]))]),
				"seams": r["seams"]}
		var metas_before := {}
		var metas_after := {}
		for key in ["ecurve_mats", "mats_mesh", "weight_src", "ecurve_skin", "weighted"]:
			metas_before[key] = a.get_meta(key) if a.has_meta(key) else null
			metas_after[key] = null
		metas_after["ecurve_mats"] = local if local.size() > 1 else null
		var wm := _joined_weights(a, mem.map(func(k): return cand[int(k)]), mem.map(func(k): return g["rels"][int(k)]))
		for key in ["weight_src", "ecurve_skin"]:
			metas_after[key] = wm.get(key, metas_before[key])
		rows_before.append([a, a_spec, metas_before, a.mesh])
		rows_after.append([a, spec, metas_after, null])
		for li in range(1, mem.size()):
			var q: MeshInstance3D = cand[int(mem[li])]
			outs.append([q, q.get_parent(), q.get_index()])
		n_parts += mem.size()
	sel = []
	_join_set(rows_after, [], outs, true)
	var after := _state()
	_join_set(rows_after, after, outs, true)
	ed._push("Auto join", _join_set.bind(rows_before, before, outs, false), _join_set.bind(rows_after, after, outs, true))
	ed._say("Auto join: %d solids made %d - %d shared edge%s welded%s." % [n_parts, groups.size(), n_shared, "" if n_shared == 1 else "s",
		(" (%d group%s couldn't be welded)" % [failed, "" if failed == 1 else "s"]) if failed > 0 else ""])


## Rows of [solid, recipe, metas ({name: value or null - none}), mesh or null] put in; `outs` taken out of the
## model (`gone`) or put back; then the edges as in state `st` (when it's given).
func _join_set(rows: Array, st: Array, outs: Array, gone: bool) -> void:
	for e in outs:
		var q: Node = e[0]
		if not is_instance_valid(q):
			continue
		if gone and q.get_parent():
			q.get_parent().remove_child(q)
		elif not gone and q.get_parent() == null and is_instance_valid(e[1]):
			(e[1] as Node).add_child(q)
			(e[1] as Node).move_child(q, mini(int(e[2]), (e[1] as Node).get_child_count() - 1))
	if gone:
		ed.sel_parts = (ed.sel_parts as Array).filter(func(q): return is_instance_valid(q) and q.is_inside_tree())
		if ed.part != null and (not is_instance_valid(ed.part) or not (ed.part as Node).is_inside_tree()):
			ed.select_part(null)
	for row in rows:
		var p: MeshInstance3D = row[0]
		if not is_instance_valid(p):
			continue
		p.set_meta("curve_solid", row[1])
		p.remove_meta("curve_solid_key")
		for key in (row[2] as Dictionary):
			if row[2][key] == null:
				p.remove_meta(key)
			else:
				p.set_meta(key, row[2][key])
		if row[3] != null:
			p.mesh = row[3]
	remove_meta("mat_parts_at")   # (the solids with materials of their own: looked for again)
	if not st.is_empty():
		_set_state(st)
	else:
		refresh_solids()
	ed._fill_parts()
	var t = _w("tree")
	if t:
		(t as Node).set_meta("sig", 0)
	_refresh_panel()


## The joined solid's bone weights: the solids' old meshes (where their weights come from) as one, in the
## kept one's place, their bones numbered as the kept one's skin numbers them (a bone it hasn't, added).
## {weight_src, ecurve_skin} - or {} (no weights).
func _joined_weights(a: MeshInstance3D, members: Array, rels: Array) -> Dictionary:
	var skin_of := func(q: MeshInstance3D) -> Skin:
		if q.has_meta("ecurve_skin"):
			return q.get_meta("ecurve_skin")
		if q.has_meta("src_skin"):
			return q.get_meta("src_skin")
		return q.skin
	if not members.any(func(q): return (q as Node).has_meta("weight_src")):
		return {}
	var base: Skin = skin_of.call(a)
	var skin: Skin = base.duplicate() if base else Skin.new()
	var bind_key := func(s: Skin, i: int) -> String:
		var nm := str(s.get_bind_name(i))
		return nm if nm != "" else "#%d" % s.get_bind_bone(i)
	var index := {}
	for i in skin.get_bind_count():
		index[bind_key.call(skin, i)] = i
	var out := ArrayMesh.new()
	for mi in members.size():
		var q: MeshInstance3D = members[mi]
		if not q.has_meta("weight_src"):
			continue
		var src: Mesh = q.get_meta("weight_src")
		var qs: Skin = skin_of.call(q)
		var remap := PackedInt32Array()
		if qs:
			for i in qs.get_bind_count():
				var k: String = bind_key.call(qs, i)
				if not index.has(k):
					index[k] = skin.get_bind_count()
					if str(qs.get_bind_name(i)) != "":
						skin.add_named_bind(qs.get_bind_name(i), qs.get_bind_pose(i))
					else:
						skin.add_bind(qs.get_bind_bone(i), qs.get_bind_pose(i))
				remap.append(int(index[k]))
		var rel: Transform3D = rels[mi]
		for si in src.get_surface_count():
			if src.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arr := src.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for i in v.size():
				v[i] = rel * v[i]
			arr[Mesh.ARRAY_VERTEX] = v
			if arr[Mesh.ARRAY_NORMAL] != null:
				var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				for i in n.size():
					n[i] = (rel.basis * n[i]).normalized()
				arr[Mesh.ARRAY_NORMAL] = n
			arr[Mesh.ARRAY_TANGENT] = null
			var flags := 0
			if arr[Mesh.ARRAY_BONES] != null and not remap.is_empty():
				var b: PackedInt32Array = arr[Mesh.ARRAY_BONES]
				for i in b.size():
					b[i] = remap[b[i]] if b[i] >= 0 and b[i] < remap.size() else b[i]
				arr[Mesh.ARRAY_BONES] = b
				if b.size() == v.size() * 8:
					flags = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
	return {"weight_src": out, "ecurve_skin": skin}


## (each frame) Joined solids with more than one material: each time its mesh is made (one surface, as every
## solid made from edges is), split into a surface a material - every triangle the material of the solid it
## came from (found from its anchors, so edits and settles keep it).
func _mats_step() -> void:
	if not has_meta("mat_parts_at") or Time.get_ticks_msec() >= int(get_meta("mat_parts_at")):
		set_meta("mat_parts_at", Time.get_ticks_msec() + 500)   # (looked for twice a second - a model opened, an undo)
		var lst := []
		if ed.model:
			for p: MeshInstance3D in ed.parts():
				if (p.get_meta("curve_solid", {}) as Dictionary).has("mats"):
					lst.append(p)
		set_meta("mat_parts", lst)
	for p in get_meta("mat_parts", []):
		if is_instance_valid(p) and (p as Node).is_inside_tree():
			_mats_apply(p)


func _mats_apply(p: MeshInstance3D) -> void:
	var sp: Dictionary = p.get_meta("curve_solid", {})
	var md = sp.get("mats")
	var m := p.mesh as ArrayMesh
	if not (md is Dictionary) or m == null or (p.has_meta("mats_mesh") and p.get_meta("mats_mesh") == m):
		return
	var n := 0
	for an in md.get("anchors", []):
		n = maxi(n, int(an[1]) + 1)
	var mats: Array = p.get_meta("ecurve_mats") if p.has_meta("ecurve_mats") else []
	if mats.size() != n:
		# (opened from a file: saved a surface a material, in order - its materials from there)
		if m.get_surface_count() == n:
			mats = []
			for si in n:
				mats.append(m.surface_get_material(si))
			p.set_meta("ecurve_mats", mats)
		p.set_meta("mats_mesh", m)
		return
	if m.get_surface_count() != 1:
		p.set_meta("mats_mesh", m)
		return
	var AJ: GDScript = load("res://scripts/editor/mesh/auto_join.gd")
	var t: Array = sp["mesh"]["t"]
	var key := [int(sp.get("net", 0)), t.size(), hash(t)]
	var lab: PackedInt32Array
	var cached = p.get_meta("mats_lab") if p.has_meta("mats_lab") else null
	if cached is Array and (cached as Array)[0] == key:
		lab = cached[1]
	else:
		var mv: Array = sp["mesh"]["v"]
		var v := PackedVector3Array()
		v.resize(mv.size() / 3)
		for i in v.size():
			v[i] = Vector3(mv[i * 3], mv[i * 3 + 1], mv[i * 3 + 2])
		var seam := {}
		var chains: Array = sp.get("chains", [])
		for ci in chains.size():
			if int(chains[ci]["id"]) in (md.get("seams", []) as Array).map(func(x): return int(x)):
				seam[ci] = true
		lab = AJ.tri_materials(v, PackedInt32Array(t), sp.get("fv", []), seam, md.get("anchors", []))
		p.set_meta("mats_lab", [key, lab])
	var nt := 0
	var idx = m.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	nt = (idx as PackedInt32Array).size() / 3 if idx != null else 0
	if nt != lab.size():
		return   # (drawn from other triangles than its recipe's - a moment mid-edit: split once they agree)
	var out: ArrayMesh = AJ.split_by(m, lab, mats)
	p.mesh = out
	p.set_meta("mats_mesh", out)


# --- merge by distance ---------------------------------------------------------------------------------

## Merge by distance: the vertices within the merge distance of each other made one - next to each other
## on one edge: the later one dissolved (its edge keeps its shape through the other); on different edges:
## moved together to their middle, so the edges meet there (the solids made from them follow). The picked
## vertices (two or more), else the picked edges', else the picked solid's, else every edge's. One undo
## step. How many vertices were merged away or welded.
func merge_by_distance() -> int:
	var md := maxf(merge_dist(), 1e-6)
	var scope := {}   # curve index -> {j: true} (or true: all its points)
	var pp := picked_points()
	if pp.size() >= 2:
		for e in pp:
			if not scope.has(int(e[0])):
				scope[int(e[0])] = {}
			scope[int(e[0])][int(e[1])] = true
	elif not sel.is_empty():
		for ci in sel:
			scope[int(ci)] = true
	elif picked_solid() != null:
		for id in spec_ids(picked_solid().get_meta("curve_solid", {})):
			var ci := _curve_index(int(id))
			if ci >= 0:
				scope[ci] = true
	else:
		for ci in curves.size():
			scope[ci] = true
	var own := owner_xfs()
	var pts := []   # [curve, point, position in the model]
	for ci in scope:
		var c: Dictionary = curves[ci]
		if not str(c.get("kind", "")) in ["line", "spline", "path"]:
			continue   # (a circle's, an arc's points aren't its vertices along it)
		var x := cx(c, own)
		var k: PackedVector3Array = c["ctrl"]
		for j in k.size():
			if scope[ci] is Dictionary and not (scope[ci] as Dictionary).has(j):
				continue
			pts.append([ci, j, x * k[j]])
	if pts.size() < 2:
		ed._say("Merge by distance: no vertices to merge.")
		return 0
	# groups of points within the distance of each other (a grid of cells the distance across)
	var root := range(pts.size())
	var find := func(i: int) -> int:
		while int(root[i]) != i:
			root[i] = root[int(root[i])]
			i = int(root[i])
		return i
	var grid := {}
	for i in pts.size():
		var cell := Vector3i(((pts[i][2] as Vector3) / md).floor())
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					for o in grid.get(cell + Vector3i(dx, dy, dz), []):
						if (pts[o][2] as Vector3).distance_to(pts[i][2]) <= md:
							var a: int = find.call(i)
							var b: int = find.call(o)
							if a != b:
								root[b] = a
		if not grid.has(cell):
			grid[cell] = []
		(grid[cell] as Array).append(i)
	var groups := {}
	for i in pts.size():
		var g: int = find.call(i)
		if not groups.has(g):
			groups[g] = []
		(groups[g] as Array).append(i)
	var before := _state()
	var merged := 0
	var drop := {}   # curve -> [points to dissolve]
	for g in groups:
		var mem: Array = groups[g]
		if mem.size() < 2:
			continue
		# (on one edge, next to each other: the later ones dissolved - each edge keeps one point here)
		var kept := []
		var by_curve := {}
		for i in mem:
			var ci: int = pts[i][0]
			if not by_curve.has(ci):
				by_curve[ci] = []
			(by_curve[ci] as Array).append(int(pts[i][1]))
		for ci in by_curve:
			var js: Array = by_curve[ci]
			js.sort()
			var c: Dictionary = curves[ci]
			var n: int = (c["ctrl"] as PackedVector3Array).size()
			var closed := bool(c.get("closed", false))
			var keep: int = js[0]
			if closed and js.size() > 1 and js.has(0) and js.has(n - 1) and not js.has(1):
				keep = n - 1   # (round a closed edge's start: its last point next to its first)
			for j in js:
				if j == keep:
					continue
				var nb: bool = absi(j - keep) == 1 or (closed and absi(j - keep) == n - 1) or js.has(j - 1) or js.has(j + 1)
				var ends_baked: bool = not closed and (j == 0 or j == n - 1) and _any_baked([ci])
				if nb and not ends_baked:
					if not drop.has(ci):
						drop[ci] = []
					(drop[ci] as Array).append(j)
				else:
					kept.append([ci, j])
			kept.append([ci, keep])
		if kept.size() < 2:
			continue
		# (on different edges: together at their middle)
		var mid := Vector3.ZERO
		for e in kept:
			mid += cx(curves[e[0]], own) * (curves[e[0]]["ctrl"][e[1]] as Vector3)
		mid /= kept.size()
		var apart := false
		for e in kept:
			if (cx(curves[e[0]], own) * (curves[e[0]]["ctrl"][e[1]] as Vector3)).distance_to(mid) > 1e-9:
				apart = true
		if not apart:
			continue   # (in one place already: welded before)
		for e in kept:
			var x := cx(curves[e[0]], own)
			var k: PackedVector3Array = curves[e[0]]["ctrl"]
			var was := k[e[1]]
			k[e[1]] = x.affine_inverse() * mid
			curves[e[0]]["ctrl"] = k
			_move_corner(int(e[0]), was, k[e[1]])
			merged += 1
		merged -= 1
	for ci in drop:
		var js: Array = drop[ci]
		js.sort()
		js.reverse()
		var c: Dictionary = (curves[ci] as Dictionary).duplicate(true)
		var closed := bool(c.get("closed", false))
		for j in js:
			var k: PackedVector3Array = c["ctrl"]
			if k.size() <= (3 if closed else 2):
				break
			k.remove_at(j)
			c["ctrl"] = k
			for key_ in ["sharp", "radii", "tin", "tout"]:
				if c.has(key_) and j < (c[key_] as Variant).size():
					var arr = c[key_]
					arr.remove_at(j)
					c[key_] = arr
			merged += 1
		curves[ci] = c
	if merged == 0:
		ed._say("Merge by distance: no vertices within %s m of each other." % String.num(md, 4))
		return 0
	set_meta("points", [])
	_changed("Merge by distance", before)
	ed._say("Merge by distance: %d vertex%s merged (within %s m)." % [merged, "" if merged == 1 else "es", String.num(md, 4)])
	return merged


## The menu's Merge by distance.
func merge_dist_item() -> Array:
	return ["m_cv_pt_merge", "Merge by distance", "Alt+M", "Vertices within the merge distance (the Mirror box's Merge) of each other made one: next to\neach other on one edge - one dissolved; on different edges - moved together to their middle,\nso the edges meet there. The picked vertices, else the picked edges' or solid's, else all.", func(): merge_by_distance(), not curves.is_empty()]


# --- extrude face ------------------------------------------------------------------------------------------

## Extrude face (the picked face's menu, E): the face pulled out along its normal - the mouse sets how far
## (or a typed number; minus: pushed in) - walls of quads from its old rim to its new one, rows about as tall
## as its quads are wide; a copy of each of its edges at the new rim and a straight edge up each corner, so
## the solid stays made of its edges. One undo step.
func begin_face_extrude() -> void:
	var pa := picked_patch()
	if pa.is_empty():
		ed._say("Extrude face: click on a baked solid's face first.")
		return
	stop()
	var p: MeshInstance3D = pa["part"]
	var spec := _rebase_part(p)
	var fs := _faces_of(spec)
	var vv: PackedVector3Array = fs["v"]
	var tt: PackedInt32Array = fs["t"]
	var n := Vector3.ZERO
	var ctr := Vector3.ZERO
	var area := 0.0
	for ti in pa["tris"]:
		var a := vv[tt[ti * 3]]
		var b := vv[tt[ti * 3 + 1]]
		var c := vv[tt[ti * 3 + 2]]
		var cr := (c - a).cross(b - a)   # (Godot's front faces wind the other way round: outwards)
		n += cr
		ctr += (a + b + c) / 3.0 * cr.length()
		area += cr.length()
	if n.length() < 1e-12 or area <= 0.0:
		ed._say("Extrude face: that face has no area.")
		return
	n = n.normalized()
	ctr /= area
	var px := _mx().affine_inverse() * p.global_transform
	op = {"kind": "face_extrude", "value": 0.0, "start": 0.0, "before": _state(), "centre": px * ctr, "x": xf_arr(px),
		"n": (px.basis * n).normalized(), "n_local": n, "m0": ed._mouse, "orig": curves.duplicate(true),
		"part": p, "spec": spec, "v": vv, "t": tt, "tris": pa["tris"], "ids": (pa["ids"] as Array).duplicate()}
	typed = ""
	_op_update()
	_op_hint()


## The picked face pulled out by `d` (part space): {v, t, fv, new: [[old chain index, new chain index]...],
## corners: [[bottom point, top point]...], rows} - the face's points moved (its rim's copied), walls of
## `rows` quads high from the old rim to the new.
static func face_extruded(v0: PackedVector3Array, t0: PackedInt32Array, fv0: Array, chains: Array, tris: PackedInt32Array, ids: Array, n: Vector3, d: float) -> Dictionary:
	var in_f := {}
	for ti in tris:
		in_f[ti] = true
	var dir_e := {}   # "a_b" (as the face's triangles run) -> true
	var fverts := {}
	for ti in tris:
		for j in 3:
			var a := t0[ti * 3 + j]
			var b := t0[ti * 3 + (j + 1) % 3]
			dir_e[Vector2i(a, b)] = true
			fverts[a] = true
	var rim := []   # the face's rim, as its triangles run: [a, b]
	var rim_v := {}
	for e in dir_e:
		if not dir_e.has(Vector2i(e.y, e.x)):
			rim.append([e.x, e.y])
			rim_v[e.x] = true
			rim_v[e.y] = true
	if rim.is_empty():
		return {}
	var L := 0.0
	for e in rim:
		L += v0[e[0]].distance_to(v0[e[1]])
	L /= rim.size()
	var rows := clampi(roundi(absf(d) / maxf(L, 1e-6)), 1, 64)
	var v := v0.duplicate()
	var off := n * d
	# (inside the face: its points moved; on its rim: copied, a copy a row)
	var top := {}
	var layer := []   # each row's copy of the rim, rows 1 .. rows - 1
	for k in range(1, rows):
		var lk := {}
		for vi in rim_v:
			lk[vi] = v.size()
			v.append(v0[vi] + off * float(k) / rows)
		layer.append(lk)
	for vi in fverts:
		if rim_v.has(vi):
			top[vi] = v.size()
			v.append(v0[vi] + off)
		else:
			v[vi] = v0[vi] + off
			top[vi] = vi
	var t := t0.duplicate()
	for ti in tris:
		for j in 3:
			t[ti * 3 + j] = top[t0[ti * 3 + j]]
	var at := func(vi: int, k: int) -> int:   # (rim point vi at row k: 0 the old rim, rows the new)
		if k == 0:
			return vi
		if k == rows:
			return top[vi]
		return layer[k - 1][vi]
	for e in rim:
		for k in rows:
			var a0: int = at.call(e[0], k)
			var b0: int = at.call(e[1], k)
			var a1: int = at.call(e[0], k + 1)
			var b1: int = at.call(e[1], k + 1)
			t.append_array(PackedInt32Array([a0, b0, b1, a0, b1, a1]))
	# its edges: each of the face's edges again at the new rim; a straight edge up each corner
	var fv := fv0.duplicate(true)
	var face_ci := {}
	for ci in chains.size():
		if int(chains[ci]["id"]) in ids:
			face_ci[ci] = chains.size() + face_ci.size()
	var on := {}
	for e in fv0:
		if rim_v.has(int(e[0])) and face_ci.has(int(e[1])):
			fv.append([top[int(e[0])], face_ci[int(e[1])], float(e[2])])
			if not on.has(int(e[0])):
				on[int(e[0])] = {}
			on[int(e[0])][int(e[1])] = true
	var corners := []
	var nci := chains.size() + face_ci.size()
	for vi in on:
		if (on[vi] as Dictionary).size() < 2:
			continue
		fv.append([vi, nci, 0.0])
		for k in range(1, rows):
			fv.append([layer[k - 1][vi], nci, float(k) / rows])
		fv.append([top[vi], nci, 1.0])
		corners.append([v0[vi], v0[vi] + off])
		nci += 1
	var made := []
	for ci in face_ci:
		made.append([ci, face_ci[ci]])
	made.sort_custom(func(x, y): return int(x[1]) < int(y[1]))
	return {"v": v, "t": t, "fv": fv, "new": made, "corners": corners, "rows": rows}


## (the operation) The extruded face shown over its solid.
func _face_extrude_preview(d: float) -> void:
	var r := face_extruded(op["v"], op["t"], (op["spec"] as Dictionary).get("fv", []), (op["spec"] as Dictionary).get("chains", []), op["tris"], op["ids"], op["n_local"], d)
	if r.is_empty() or absf(d) < 1e-6:
		_clear_preview()
		return
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	_show_preview(EN.shaded(r["v"], r["t"], PackedInt32Array(), null))


## (the operation, let go) The face extruded into its solid: its mesh, its new edges. One undo step.
func _face_extrude_apply(d: float, before: Array) -> void:
	var p = op.get("part") if not op.is_empty() else null
	var o: Dictionary = get_meta("face_op", {})
	if absf(d) < 1e-6 or o.is_empty():
		return
	p = o["part"]
	var spec: Dictionary = o["spec"]
	var chains: Array = (spec.get("chains", []) as Array).duplicate(true)
	var r := face_extruded(o["v"], o["t"], spec.get("fv", []), chains, o["tris"], o["ids"], o["n_local"], d)
	if r.is_empty() or not is_instance_valid(p):
		ed._say("Extrude face: nothing to pull out there.")
		return
	var off: Vector3 = (o["n_local"] as Vector3) * d
	var ids: Array = (spec.get("ids", []) as Array).duplicate()
	var c0: Dictionary = (spec.get("c0", {}) as Dictionary).duplicate()
	for pr in r["new"]:
		var src := curve_by_id(int(chains[int(pr[0])]["id"]))
		if src.is_empty():
			continue
		var nc := _fresh(baked(src, Transform3D(Basis(), off)))
		nc["name"] = "%s %s" % [str(src.get("name", "Edge")), "pulled out"]
		curves.append(nc)
		ids.append(int(nc["id"]))
		chains.append({"id": int(nc["id"]), "closed": bool(src.get("closed", false))})
		c0[str(int(nc["id"]))] = to_json([nc])[0]
	var nf: Vector3 = o["n_local"]
	for cn in r["corners"]:
		var a: Vector3 = cn[0]
		var b: Vector3 = cn[1]
		var side := nf.cross(Vector3.UP if absf(nf.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
		var lc := _fresh({"kind": "line", "ctrl": PackedVector3Array([a, b]), "closed": false, "n": side})
		lc["name"] = "%s side edge" % str(p.name)
		curves.append(lc)
		ids.append(int(lc["id"]))
		chains.append({"id": int(lc["id"]), "closed": false})
		c0[str(int(lc["id"]))] = to_json([lc])[0]
	var flat := []
	for q in (r["v"] as PackedVector3Array):
		flat.append_array([q.x, q.y, q.z])
	spec = spec.duplicate()
	spec["mesh"] = {"v": flat, "t": Array(r["t"])}
	spec["fv"] = r["fv"]
	spec["chains"] = chains
	spec["ids"] = ids
	spec["c0"] = c0
	spec.erase("oriented")
	spec.erase("paired")
	spec.erase("res_stack")
	_set_edges_spec(p, spec)
	set_meta("patch", {})
	_changed("Extrude face", before)
	ed._say("Extruded: %.3f m, %d row%s of quads, %d new edges." % [d, int(r["rows"]), "" if int(r["rows"]) == 1 else "s", (r["new"] as Array).size() + (r["corners"] as Array).size()])


# --- remesh: a solid laid out again by the topology rules ---------------------------------------------------

## The menu's Remesh.
func remesh_item() -> Array:
	return ["m_cv_patch_finer", "Remesh", "", "The selected solid's mesh laid out again by the topology rules (the editor manual's \"How\nECurves lays out its quads\"): each face between its edges quads in grids that follow them,\nfew poles, even and square; sharp folds followed by rows. Its edges stay as they are. Worked\nout in the background; one undo step.", func(): remesh_solid(ed.part), ed.part != null and str((ed.part.get_meta("curve_solid", {}) as Dictionary).get("kind", "")) == "edges"]


## Remesh for solid `p` (the picked face's or the picked solid's) - else the selected one.
func _remesh_of(p) -> Array:
	var it := remesh_item()
	if p is MeshInstance3D and is_instance_valid(p):
		it[4] = func(): remesh_solid(p)
		it[5] = str(((p as Node).get_meta("curve_solid", {}) as Dictionary).get("kind", "")) == "edges"
	return it


## The part the picked face is on (or null).
func _patch_part():
	var pa: Dictionary = get_meta("patch", {})
	if pa.is_empty():
		return null
	var o = instance_from_id(int(pa.get("part", 0)))
	return o if o is MeshInstance3D else null


## Solid `p` (made of edges) laid out again by EdgeNet.grid_any - on a worker; put in when done, one undo step.
## only_chains: only the faces along those edges (chain indices) laid out - the rest kept exactly.
## merge: put into the undo step on top now (the edit it follows) rather than one of its own.
func remesh_solid(p, label := "Remesh", only_chains := [], merge := false) -> void:
	if not (p is MeshInstance3D) or not is_instance_valid(p) or str(((p as Node).get_meta("curve_solid", {}) as Dictionary).get("kind", "")) != "edges":
		ed._say("Remesh: select a solid made of edges.")
		return
	if has_meta("remesh_job"):
		ed._say("Remesh: one is still being worked out.")
		return
	var spec := _rebase_part(p)
	var fs := _faces_of(spec)
	var v: PackedVector3Array = fs["v"]
	var t: PackedInt32Array = fs["t"]
	var fv: Array = (spec.get("fv", []) as Array).map(func(e): return [int(e[0]), int(e[1]), float(e[2])])
	var chains: Array = spec.get("chains", [])
	var area := 0.0
	for i in range(0, t.size(), 3):
		area += (v[t[i + 1]] - v[t[i]]).cross(v[t[i + 2]] - v[t[i]]).length() * 0.5
	var L := clampf(sqrt(area / 380.0), 0.003, 1.0) * 0.55
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var only := {}
	if not only_chains.is_empty():
		var on_cut := {}
		for e in fv:
			if only_chains.has(int(e[1])):
				on_cut[int(e[0])] = true
		for i in range(0, t.size(), 3):
			if on_cut.has(t[i]) or on_cut.has(t[i + 1]) or on_cut.has(t[i + 2]):
				only[i / 3] = true
		if only.is_empty():
			return
	var h := [null]
	var id := WorkerThreadPool.add_task(func(): h[0] = EN.grid_any(v, t, fv, chains, L, true, only), false, "ECurves: remesh")
	var top = null
	if merge:
		var stack: Array = ed._eundo if ed.mode == "edit" else ed._undo
		top = stack.back() if not stack.is_empty() else null
	set_meta("remesh_job", [id, h, p, spec, _state(), label, str((p as Node).get_meta("curve_solid", {})).hash(), top])
	if not merge:
		ed._say("%s: laying %s out..." % [label, (p as Node).name])


## The remesh going on (`j`: its job; empty: none - the bar taken away) shown in the view's lower left corner:
## the solid, what the layout's doing and a bar of how far it's got (EdgeNet.progress).
func _remesh_bar(j: Array) -> void:
	var box: Control = get_meta("remesh_bar") if has_meta("remesh_bar") and is_instance_valid(get_meta("remesh_bar")) else null
	if j.is_empty() or ed == null or ed.view == null:
		if box:
			box.queue_free()
			remove_meta("remesh_bar")
		return
	if box == null:
		box = PanelContainer.new()
		box.name = "RemeshProgress"
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.035, 0.015, 0.85)
		sb.border_color = Color(1.0, 0.55, 0.15, 0.7)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 6
		sb.content_margin_bottom = 8
		box.add_theme_stylebox_override("panel", sb)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(vb)
		var l := UI.label("", 14)
		l.name = "What"
		vb.add_child(l)
		var l2 := UI.label("", 14, UI.TEXT_DIM)
		l2.name = "Stage"
		vb.add_child(l2)
		var bar := ProgressBar.new()
		bar.name = "Bar"
		bar.min_value = 0.0
		bar.max_value = 1.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(280, 12)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(bar)
		ed.view.add_child(box)
		set_meta("remesh_bar", box)
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var pr: Array = EN.get("progress")
	var p = j[2]
	var lab: Label = box.find_child("What", true, false)
	var lab2: Label = box.find_child("Stage", true, false)
	var bar: ProgressBar = box.find_child("Bar", true, false)
	var label := str(j[5]) if j.size() > 5 else "Remesh"
	lab.text = "%s: %s  %d%%" % [label, (p as Node).name if is_instance_valid(p) else "", roundi(float(pr[0]) * 100.0)]
	var st := str(pr[1])
	lab2.text = (st.left(1).to_upper() + st.substr(1)) if st != "" else ""
	bar.value = float(pr[0])
	# (the view's lower left corner, a margin in)
	box.reset_size()
	box.position = Vector2(12.0, ed.view.size.y - box.size.y - 12.0)


## (each frame) A remesh worked out: put in.
func _remesh_step() -> void:
	var j: Array = get_meta("remesh_job")
	if not WorkerThreadPool.is_task_completed(int(j[0])):
		_remesh_bar(j)
		return
	WorkerThreadPool.wait_for_task_completion(int(j[0]))
	remove_meta("remesh_job")
	_remesh_bar([])
	var g = j[1][0]
	var p = j[2]
	if not is_instance_valid(p) or not (p as Node).is_inside_tree():
		return
	if not (g is Dictionary) or (g as Dictionary).is_empty():
		ed._say("Remesh: %s couldn't be laid out again - kept as it was." % (p as Node).name)
		return
	if j.size() > 6 and str((p as Node).get_meta("curve_solid", {})).hash() != int(j[6]):
		ed._say("Remesh: %s was changed meanwhile - kept as you left it (Remesh it again)." % (p as Node).name)
		return
	var spec: Dictionary = j[3]
	var flat := []
	for q in (g["v"] as PackedVector3Array):
		flat.append_array([q.x, q.y, q.z])
	spec["mesh"] = {"v": flat, "t": Array(g["t"])}
	spec["fv"] = g["fv"]
	for k in ["oriented", "paired", "res_stack", "orig"]:
		spec.erase(k)
	_set_edges_spec(p, spec)
	refresh_solids()
	var top = j[7] if j.size() > 7 else null
	var stack: Array = ed._eundo if ed.mode == "edit" else ed._undo
	if top != null and not stack.is_empty() and is_same(stack.back(), top):
		# (the edit it follows still the last step: its redo now ends with this layout - one step)
		(top as Dictionary)["redo"] = _set_state.bind(_state())
		refresh_solids()
		_refresh_panel()
		layer.queue_redraw()
		return
	_record(str(j[5]) if j.size() > 5 else "Remesh", j[4])
	ed._say("Remeshed %s: %d triangles%s." % [(p as Node).name, (g["t"] as PackedInt32Array).size() / 3, (", %d faces kept as they were" % int(g.get("kept", 0))) if int(g.get("kept", 0)) > 0 else ""])
