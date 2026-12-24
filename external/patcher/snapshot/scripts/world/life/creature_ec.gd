extends RefCounted
## The creatures and monsters as ECurve quad cages (design external/reports/ecurve_quads/design.md §2.1, §3.5, §10 -
## track D6): every animal kit's mesh (CreatureMesh's shapes, the fox's / mammoth's / dragonfly's / aeromanta's skinned
## bodies, the arachne, kraken, sky whale, fish, glowworms, CosmosMonster's lofted beasts) turned into ECurve objects
## (ec_object.gd: quads only, every object neutral) and meshed by the one shared mesher (ec_mesher.gd) - and handed back
## in the very array layout the kit gave (its channels, its index), so every game contract reading them is unchanged:
## the shaders' COLOR / UV / CUSTOM0, the bones and weights, the parts' marks, the LODs, the rigs and animations.
## On always (track S4, 2026-12-11: the switch, the Engine meta "creature_ec", and the kits' old mesh paths are gone).
##
## How a kit's mesh becomes cages (`to_cages`):
##   - grids: a kit declares the ring grids it lofts ([first vertex, rings, vertices a ring, wrap]) - each becomes ONE
##     smooth object (bicubically blended Coons, level 1): its rings and its sides thinned to every other where the
##     dropped one lies on the Catmull-Rom curve through the kept ones (within TOL of the ring's radius - ripples, ridges
##     and lips keep their rings), its edges Bezier spans through them (Catmull-Rom handles: the surface passes through
##     every kept point, tangent-continuous). A closed ring's poles (a radius 0 end) and its fan caps become a grid cap
##     (2(a + b) ring points, an a x b grid of quads lifted to the pole) - never a triangle;
##   - everything else (fins, blades, membranes, eyes made by hand): its triangles paired into quads where two make a
##     flat-enough quad, the rest each split in 3 quads (its corners, its sides' middles, its middle) - one object a part,
##     level 0 (flat: exactly the old shape).
## Attributes: each cage point keeps the dense vertex it came from (weights per point, `wb`/`ww`, blended bilinearly over
## each face by the mesher); every channel of the output (colour, UVs, CUSTOM0 - rest places, sway, masks) is read back
## from the dense mesh where the output vertex lies on it (a grid face: its ring/side parameters; any other: its corners'
## sources), normals the mesher's (a grid's smooth surface; `melt`: the kit's turned normals carried over as a delta).
## Plain data; any thread (the meshing on the worker pool). No class_name (loaded by path - live code).

const EDITED := preload("res://scripts/world/ecurve/ec_edited.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const MESH := preload("res://scripts/world/ecurve/ec_mesher.gd")
const CACHE := preload("res://scripts/world/ecurve/ec_cache.gd")

## A dropped ring (or side) must lie this near (x the ring's radius) the Catmull-Rom curve through its kept neighbours.
const TOL := 0.06
## How many times the kept rings are thinned again (each a half: a tube of 17 rings down toward 5).
const ROW_PASSES := 3
## Two triangles make one flat quad when their normals are at least this alike (else: the shared edge must be the
## quad's shorter diagonal - the mesher's split - so the old shape is kept).
const FLAT := 0.996
## Points welded on this grid (1/WELD) in a hand-made part.
const WELD := 1e5
## A grid's level (each face 2 x 2) - its cage at about half the rings and sides: the old vertex count.
const LEVEL := 1
## Grids thinner than this many sides aren't thinned round (a blade's 4 sides, a crystal's 5).
const MIN_SIDES := 8
## Sources a face corner may hold (a split triangle's middle: 3).
const K := 3




## A kit's shape arrays [vertices, normals, uvs, colours, indices] (CreatureMesh's) as cages: the same five back (and a
## sixth: [[ECO, Transform3D]...] its cages), `grids` as to_cages()'s.
static func shape(src: Array, grids: Array, opts := {}) -> Array:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = src[0]
	arr[Mesh.ARRAY_NORMAL] = src[1]
	arr[Mesh.ARRAY_TEX_UV] = src[2]
	arr[Mesh.ARRAY_COLOR] = src[3]
	arr[Mesh.ARRAY_INDEX] = src[4]
	var o := opts.duplicate()
	o["grids"] = grids
	var r := to_cages(arr, o)
	var a: Array = r["arrays"]
	var cages: Array = []
	for e: Dictionary in r["objects"]:
		cages.append([e, Transform3D.IDENTITY])
	return [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_TEX_UV], a[Mesh.ARRAY_COLOR], a[Mesh.ARRAY_INDEX], cages]


## (A kit's loft) The ring grid it just made in `part` (a CosmosDragonfly.Part or anything with
## metas): ring i's vertex j at `base` + i * `w` + j, `rows` rings (to_cages()'s grids).
## `keep`: the rings the kit's own control points are on (a tube's span ends): the cage is exactly those rings (and, a
## ring of 12 or more sides, every other side) - drawn smooth at level 1, never thinned by a fit.
static func note_grid(part: Object, base: int, rows: int, w: int, wrap := false, keep := []) -> void:
	var g: Array = part.get_meta("ec_grids", [])
	g.append([base, rows, w, wrap, keep])
	part.set_meta("ec_grids", g)


## note_grid() for a kit that builds into a Dictionary (FishLook's, the kraken's): its "ec_grids".
static func note_grid_d(m: Dictionary, base: int, rows: int, w: int, wrap := false) -> void:
	var g: Array = m.get("ec_grids", [])
	g.append([base, rows, w, wrap])
	m["ec_grids"] = g


## A round shape about y (rings of `sides` round `profile` [[y, radius]...], from its foot up; a radius 0 a pole) as
## arrays made of cages (one smooth object): vertices, normals, UV (round, up) - the glow-worms' capsule, thread and bead.
static func lathe(profile: Array, sides: int, name := "lathe") -> Dictionary:
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var U := PackedVector2Array()
	var I := PackedInt32Array()
	var rows := profile.size()
	for i in rows:
		var y := float(profile[i][0])
		var r := float(profile[i][1])
		var dy := float(profile[mini(i + 1, rows - 1)][0]) - float(profile[maxi(i - 1, 0)][0])
		var dr := float(profile[mini(i + 1, rows - 1)][1]) - float(profile[maxi(i - 1, 0)][1])
		for j in sides + 1:
			var a := TAU * j / sides
			var d := Vector3(cos(a), 0.0, sin(a))
			V.append(d * r + Vector3(0, y, 0))
			N.append((d * dy - Vector3(0, dr, 0)).normalized() if absf(dy) + absf(dr) > 1e-9 else Vector3.UP)
			U.append(Vector2(float(j) / sides, float(i) / maxf(rows - 1, 1)))
	for i in rows - 1:
		for j in sides:
			var a := i * (sides + 1) + j
			var b := a + sides + 1
			I.append_array([a, a + 1, b, a + 1, b + 1, b])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_INDEX] = I
	return to_cages(arr, {"grids": [[0, rows, sides + 1]], "name": name, "mat": "creature.glowworm"})


## (A worker: a kit's build done) `part`'s arrays (`arr`, else its arrays()) made cages - kept in its meta "ec"
## (to_cages()'s result) for arrays_of() / split_of(). opts as to_cages()'s (its grids and marks the part's own).
static func cage_part(part: Object, opts := {}, arr: Variant = null) -> Dictionary:
	var o := opts.duplicate()
	o["grids"] = part.get_meta("ec_grids", [])
	if not o.has("marks") and "marks" in part:
		o["marks"] = part.get("marks")
	var r := to_cages(arr if arr is Array else part.call("arrays"), o)
	part.set_meta("ec", r)
	return r


## Object `o` meshed - from the ECurve cache (ec_cache.gd, memory; keyed on the object, its weights and the options: the
## same limb, horn or eye made twice is meshed once) else made and kept. Any thread.
static func _meshed(o: Dictionary, opts: Dictionary, skinned: bool) -> Dictionary:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(var_to_bytes(ECO.canonical(o)))
	if skinned:
		ctx.update(var_to_bytes([o.get("wb"), o.get("ww"), opts.get("bones")]))
	ctx.update(("|creature|%d" % int(o.get("level", 0))).to_utf8_buffer())
	var key := ctx.finish().hex_encode()
	var hit: Resource = CACHE.peek(key)
	if hit != null:
		return hit.get_meta("r")
	var made: Dictionary = MESH.mesh_object(o, opts)
	if str(made.get("error", "")) == "":
		var r := Resource.new()
		r.set_meta("r", made)
		CACHE.put(key, r, false)
	return made


## `part`'s arrays: its cages' (cage_part made them).
static func arrays_of(part: Object) -> Array:
	return part.get_meta("ec")["arrays"]


## `part`'s arrays cut into its parts ({part id: arrays}): its cages' by their marks.
static func split_of(part: Object) -> Dictionary:
	var r: Dictionary = part.get_meta("ec")
	return split(r["arrays"], r["marks"])


## Arrays `arr` cut by `marks` ([[first vertex, part id]...], in order) into {part id: arrays} - every per-vertex channel
## by its stride, the triangles on each part's vertices.
static func split(arr: Array, marks: Array) -> Dictionary:
	var n := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var owner := PackedInt32Array()
	owner.resize(n)
	var ids: Array = []
	for k in marks.size():
		var id := str(marks[k][1])
		if not id in ids:
			ids.append(id)
		var to: int = int(marks[k + 1][0]) if k + 1 < marks.size() else n
		for i in range(int(marks[k][0]), to):
			owner[i] = ids.find(id)
	if ids.is_empty():
		ids.append("body")
	var out := {}
	var nat: RefCounted = (load("res://scripts/world/looks/skin_blend.gd") as GDScript).call("_nat")
	if nat and arr[Mesh.ARRAY_INDEX] is PackedInt32Array:
		var cut: Array = nat.split(arr, owner, ids.size(), true)
		for pk in ids.size():
			out[ids[pk]] = cut[pk]
		return out
	for pk in ids.size():
		var remap := PackedInt32Array()
		remap.resize(n)
		var keep := PackedInt32Array()
		for i in n:
			remap[i] = -1
			if owner[i] == pk:
				remap[i] = keep.size()
				keep.append(i)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		for slot in Mesh.ARRAY_MAX:
			var src: Variant = arr[slot]
			if src == null or slot == Mesh.ARRAY_INDEX:
				continue
			var stride: int = (src.size() / n) if n > 0 else 1
			var dst: Variant = src.duplicate()
			dst.resize(keep.size() * stride)
			for j in keep.size():
				for s in stride:
					dst[j * stride + s] = src[keep[j] * stride + s]
			a[slot] = dst
		var ix := PackedInt32Array()
		var src_i: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for t in range(0, src_i.size(), 3):
			if owner[src_i[t]] == pk:
				ix.append_array([remap[src_i[t]], remap[src_i[t + 1]], remap[src_i[t + 2]]])
		a[Mesh.ARRAY_INDEX] = ix
		out[ids[pk]] = a
	return out


## The bone names of a kit's BONES table ([[name, parent, rest]...]).
static func bone_names(table: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for b: Array in table:
		out.append(str(b[0]))
	return out


# --- the conversion ------------------------------------------------------------------------------------------------

## Mesh arrays `arr` (Mesh.ARRAY_MAX layout, indexed or not; triangles front clockwise - Godot's) as ECurve cages, meshed
## back into the same layout. opts:
##   grids: [[first vertex, rings, vertices a ring, wrap := false]...] - ring grids (ring i's vertex j at first + i *
##          count + j; `wrap`: the ring's last vertex joins its first - else a closed ring repeats its first at its end);
##   marks: [[first vertex, part id]...] (the kit's parts: what's made after a mark is that part's) - default all "body";
##   bones: PackedStringArray - the skeleton's bone names in index order (skinned arrays; default "0", "1"...);
##   mat: the material id of every face ("creature.skin") or mat_of: Callable(part id) -> id;
##   melt: the kit turned its normals (keep the turn: the mesher's normal + the kit's - the kit's own untouched);
##   nearest: {channel slot: [components]} - packed numbers (a group, a kind) taken from the strongest source, not blended;
##   name: the objects' names' stem; level: the grids' (LEVEL); tol: TOL.
## Returns {arrays, objects: [ECO...] (each its "part"), marks: [[first vertex, part id]...] of the output, stats}.
static func to_cages(arr: Array, opts := {}) -> Dictionary:
	if not EDITED.cages():   # (the game: the kit's own mesh as it is - no cages; ECurve objects only in Morpheas, ec_edited.gd)
		return _plain(arr, opts)
	var t0 := Time.get_ticks_usec()
	var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nv := V.size()
	var idx: PackedInt32Array
	if arr[Mesh.ARRAY_INDEX] is PackedInt32Array and not (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		idx = arr[Mesh.ARRAY_INDEX]
	else:
		idx = PackedInt32Array()
		idx.resize(nv - nv % 3)
		for i in idx.size():
			idx[i] = i
	var N: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] is PackedVector3Array and (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() == nv else _area_normals(V, idx)
	var stats := {"dense_verts": nv, "dense_tris": idx.size() / 3, "objects": 0, "faces": 0, "grids": 0, "thinned_rows": 0,
		"thinned_sides": 0, "caps": 0, "paired": 0, "split_tris": 0, "unwelded": 0, "grid_failed": 0}
	# the parts
	var owner := PackedInt32Array()
	owner.resize(nv)
	var part_ids: Array = []
	var marks: Array = opts.get("marks", [])
	if marks.is_empty():
		part_ids.append(str(opts.get("part", "body")))
	else:
		for k in marks.size():
			var id := str(marks[k][1])
			if not id in part_ids:
				part_ids.append(id)
			var to: int = int(marks[k + 1][0]) if k + 1 < marks.size() else nv
			for i in range(clampi(int(marks[k][0]), 0, nv), clampi(to, 0, nv)):
				owner[i] = part_ids.find(id)
	# the bones
	var skinned := arr[Mesh.ARRAY_BONES] is PackedInt32Array and (arr[Mesh.ARRAY_BONES] as PackedInt32Array).size() == nv * 4 \
		and arr[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array and (arr[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).size() == nv * 4
	var bones := PackedStringArray()
	if skinned:
		bones = opts.get("bones", PackedStringArray())
		var top := 0
		for b in (arr[Mesh.ARRAY_BONES] as PackedInt32Array):
			top = maxi(top, b)
		while bones.size() <= top:
			bones.append(str(bones.size()))
	var ctx := {"V": V, "N": N, "idx": idx, "arr": arr, "skinned": skinned, "bones": bones, "opts": opts,
		"level": int(opts.get("level", LEVEL)), "tol": float(opts.get("tol", TOL)), "stats": stats,
		"name": str(opts.get("name", "skin"))}
	# the grids: their cages (a grid whose shape can't be caged - a pole in its middle - left to the hand-made path)
	var gof := PackedInt32Array()
	gof.resize(nv)
	gof.fill(-1)
	var grids: Array = []
	for g: Array in opts.get("grids", []):
		var base := int(g[0])
		var rows := int(g[1])
		var w := int(g[2])
		if rows < 2 or w < 3 or base < 0 or base + rows * w > nv:
			continue
		var gi := grids.size()
		grids.append({"base": base, "rows": rows, "w": w, "wrap": bool(g[3]) if g.size() > 3 else false, "keep": g[4] if g.size() > 4 else [], "caps": [-1, -1], "part": owner[base]})
		for i in range(base, base + rows * w):
			gof[i] = gi
	# the triangles: a grid's own (dropped: its cage makes them), a grid end's fan (its cap), the rest hand-made
	var nt := idx.size() / 3
	var tgrid := PackedInt32Array()   # (per triangle: the grid it's of - its own or its fan's - else -1)
	tgrid.resize(nt)
	tgrid.fill(-1)
	var tm0 := Time.get_ticks_usec()
	for t in nt:
		var a := idx[t * 3]
		var b := idx[t * 3 + 2]   # (counter-clockwise from outside: Godot's front is clockwise)
		var c := idx[t * 3 + 1]
		if a >= nv or b >= nv or c >= nv:
			tgrid[t] = -2
			continue
		var ga := gof[a]
		var gb := gof[b]
		var gc := gof[c]
		if ga >= 0 and ga == gb and gb == gc:
			tgrid[t] = ga
			continue
		if ga < 0 and gb < 0 or gb < 0 and gc < 0 or gc < 0 and ga < 0:
			continue
		for q in [[a, b, c], [b, c, a], [c, a, b]]:
			var g0 := gof[q[0]]
			if g0 >= 0 and g0 == gof[q[1]] and gof[q[2]] != g0:
				var G: Dictionary = grids[g0]
				var r0 := (int(q[0]) - int(G["base"])) / int(G["w"])
				var r1 := (int(q[1]) - int(G["base"])) / int(G["w"])
				if r0 == r1 and (r0 == 0 or r0 == int(G["rows"]) - 1):
					var end := 0 if r0 == 0 else 1
					if int(G["caps"][end]) < 0:
						G["caps"][end] = int(q[2])
					if int(G["caps"][end]) == int(q[2]):
						tgrid[t] = g0
				break
	# the cages
	var objs: Array = []   # ECOs with their recording keys ("_ft", "_fp", "_si", "_sw", "_ps", "_part", "_g*")
	var failed := {}
	for gi in grids.size():
		var G: Dictionary = grids[gi]
		var o := _grid_cage(ctx, G, gi)
		if o.is_empty():
			stats["grid_failed"] += 1
			failed[gi] = true
			continue
		o["_part"] = int(G["part"])
		objs.append(o)
		stats["grids"] += 1
	var tm1 := Time.get_ticks_usec()
	# the rest, by part (a counting sort: each part's triangles together)
	var tpart := PackedInt32Array()
	tpart.resize(nt)
	var counts := PackedInt32Array()
	counts.resize(part_ids.size() + 1)
	for t in nt:
		var g := tgrid[t]
		if g == -2 or g >= 0 and not failed.has(g):
			tpart[t] = -1
			continue
		var pa := owner[idx[t * 3]]
		tpart[t] = pa
		counts[pa + 1] += 1
	for p in part_ids.size():
		counts[p + 1] += counts[p]
	var flat := PackedInt32Array()
	flat.resize(counts[part_ids.size()] * 3)
	var cur := counts.duplicate()
	for t in nt:
		var pa := tpart[t]
		if pa < 0:
			continue
		var k := cur[pa] * 3
		flat[k] = idx[t * 3]
		flat[k + 1] = idx[t * 3 + 2]
		flat[k + 2] = idx[t * 3 + 1]
		cur[pa] += 1
	for p in part_ids.size():
		if counts[p + 1] == counts[p]:
			continue
		var o := _loose_cage(ctx, flat.slice(counts[p] * 3, counts[p + 1] * 3), "%s/%s" % [part_ids[p], "plates"])
		if not o.is_empty():
			o["_part"] = p
			objs.append(o)
	stats["grid_us"] = tm1 - tm0
	stats["loose_us"] = Time.get_ticks_usec() - tm1
	# the sourced faces (caps, hand-made parts) wound outward: as the dense mesh's normals under their corners say
	for o: Dictionary in objs:
		stats["turned"] = int(stats.get("turned", 0)) + _orient_by_normals(o, N)
	# their materials, parts and names
	var mat_of: Variant = opts.get("mat_of")
	var named := {}
	for o: Dictionary in objs:
		var pid := str(part_ids[int(o["_part"])])
		o["part"] = pid
		var mid := str(opts.get("mat", "creature.skin"))
		if mat_of is Callable and (mat_of as Callable).is_valid():
			mid = str((mat_of as Callable).call(pid))
		o["mats"] = PackedStringArray([mid])
		var stem := pid + "/" + str(o["name"])
		var k := int(named.get(stem, 0)) + 1
		named[stem] = k
		o["id"] = stem if k == 1 else "%s.%d" % [stem, k]
	# the points' bones and weights (each its dense vertices' blended: the 4 strongest)
	if skinned:
		var DB: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var DW: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		for o: Dictionary in objs:
			var ps: Array = o["_ps"]
			var wb := PackedInt32Array()
			var ww := PackedFloat32Array()
			wb.resize(ps.size() * 4)
			ww.resize(ps.size() * 4)
			for pi in ps.size():
				var acc := {}
				for e: Array in ps[pi]:
					var dv := int(e[0])
					for m in 4:
						var w := DW[dv * 4 + m] * float(e[1])
						if w > 0.0:
							acc[DB[dv * 4 + m]] = float(acc.get(DB[dv * 4 + m], 0.0)) + w
				var keys := acc.keys()
				keys.sort_custom(func(x, y): return acc[x] > acc[y])
				var tot := 0.0
				for m in mini(4, keys.size()):
					tot += float(acc[keys[m]])
				for m in 4:
					if m < keys.size() and tot > 0.0:
						wb[pi * 4 + m] = int(keys[m])
						ww[pi * 4 + m] = float(acc[keys[m]]) / tot
				if tot <= 0.0:
					ww[pi * 4] = 1.0
			o["bones"] = bones
			o["wb"] = wb
			o["ww"] = ww
	# meshed: a worker each
	var res: Array = []
	res.resize(objs.size())
	var mesh_opts := {"lods": false, "split_material": false}
	if skinned:
		mesh_opts["bones"] = bones
	var one := func(i: int) -> void:
		var oi: Dictionary = objs[i]
		res[i] = _flat_mesh(oi, skinned) if int(oi["level"]) == 0 else _meshed(oi, mesh_opts, skinned)
	var tm := Time.get_ticks_usec()
	# (one after another, here: callers run on workers - never wait on a worker group from inside a worker task)
	for i in objs.size():
		one.call(i)
	stats["mesh_us"] = Time.get_ticks_usec() - tm
	# the output: the parts in order, each its objects' vertices with the dense mesh's channels read back
	var tm2 := Time.get_ticks_usec()
	var out := _assemble(ctx, objs, res, part_ids)
	stats["assemble_us"] = Time.get_ticks_usec() - tm2
	var clean: Array = []
	for o: Dictionary in objs:
		stats["faces"] += ECO.face_count(o)
		stats["points"] = int(stats.get("points", 0)) + (o["p"] as PackedVector3Array).size()
		if not o.has("_gbase"):
			stats["loose_points"] = int(stats.get("loose_points", 0)) + (o["p"] as PackedVector3Array).size()
		clean.append(strip(o))
	stats["objects"] = clean.size()
	stats["verts"] = (out["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	stats["tris"] = (out["arrays"][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	stats["us"] = Time.get_ticks_usec() - t0
	return {"arrays": out["arrays"], "objects": clean, "marks": out["marks"], "stats": stats}


## The game's route (no cages): the kit's arrays as built (indexed), no objects, its marks (or the one part).
static func _plain(arr: Array, opts: Dictionary) -> Dictionary:
	var a := arr
	if not (arr[Mesh.ARRAY_INDEX] is PackedInt32Array and not (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty()):
		a = arr.duplicate()
		var nv := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var idx := PackedInt32Array()
		idx.resize(nv - nv % 3)
		for i in idx.size():
			idx[i] = i
		a[Mesh.ARRAY_INDEX] = idx
	var marks: Array = opts.get("marks", [])
	if marks.is_empty():
		marks = [[0, str(opts.get("part", "body"))]]
	return {"arrays": a, "objects": [], "marks": marks, "stats": {}}


## An object without its recording keys (those starting "_").
static func strip(o: Dictionary) -> Dictionary:
	var c := {}
	for k in o:
		if not str(k).begins_with("_"):
			c[k] = o[k]
	return c


static func _area_normals(V: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(V.size())
	for i in range(0, idx.size() - 2, 3):
		var a := idx[i]
		var b := idx[i + 1]
		var c := idx[i + 2]
		var f := (V[c] - V[a]).cross(V[b] - V[a])
		n[a] += f
		n[b] += f
		n[c] += f
	for i in n.size():
		n[i] = n[i].normalized() if n[i].length_squared() > 1e-20 else Vector3.UP
	return n


# --- a ring grid's cage --------------------------------------------------------------------------------------------

## A level-0 object drawn as the mesher would (a face its 4 corners, UV2 the corners' (u, v), bones and weights the
## points') - without its edge table and patches: nothing between the corners to work out. A grid's faces share their
## corners' vertices (a corner the same point at the same grid parameter: the seam's two sides kept apart), as the old
## mesh did; hand-made faces each their own. "vface": each vertex's face. The normals left to the sources (`_assemble`).
static func _flat_mesh(o: Dictionary, skinned: bool) -> Dictionary:
	var pts: PackedVector3Array = o["p"]
	var fc: PackedInt32Array = o["f"]
	var ft: PackedByteArray = o["_ft"]
	var fp: PackedVector2Array = o["_fp"]
	var nf := fc.size() / 4
	var vp := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var vface := PackedInt32Array()
	var vpt := PackedInt32Array()
	var idx := PackedInt32Array()
	idx.resize(nf * 6)
	var shared := {}   # Vector3(point, grid parameter) -> vertex
	const UVS := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var q := PackedInt32Array([0, 0, 0, 0])
	for f in nf:
		for c in 4:
			var pi := fc[f * 4 + c]
			var vi := -1
			if ft[f] == 0:
				var key := Vector3(pi, fp[f * 4 + c].x, fp[f * 4 + c].y)
				vi = shared.get(key, -1)
				if vi < 0:
					vi = vp.size()
					shared[key] = vi
			if vi < 0 or vi == vp.size():
				vi = vp.size()
				vp.append(pts[pi])
				uv2.append(UVS[c])
				vface.append(f)
				vpt.append(pi)
			q[c] = vi
		# (counter-clockwise from outside -> Godot's clockwise fronts; split along the shorter diagonal)
		if vp[q[0]].distance_squared_to(vp[q[2]]) <= vp[q[1]].distance_squared_to(vp[q[3]]):
			idx[f * 6] = q[0]; idx[f * 6 + 1] = q[2]; idx[f * 6 + 2] = q[1]
			idx[f * 6 + 3] = q[0]; idx[f * 6 + 4] = q[3]; idx[f * 6 + 5] = q[2]
		else:
			idx[f * 6] = q[0]; idx[f * 6 + 1] = q[3]; idx[f * 6 + 2] = q[1]
			idx[f * 6 + 3] = q[1]; idx[f * 6 + 4] = q[3]; idx[f * 6 + 5] = q[2]
	var vn := PackedVector3Array()
	vn.resize(vp.size())
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vp
	a[Mesh.ARRAY_NORMAL] = vn
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	if skinned:
		var wb: PackedInt32Array = o.get("wb", PackedInt32Array())
		var ww: PackedFloat32Array = o.get("ww", PackedFloat32Array())
		var bo := PackedInt32Array()
		var wo := PackedFloat32Array()
		bo.resize(vp.size() * 4)
		wo.resize(vp.size() * 4)
		for v in vp.size():
			var pi := vpt[v]
			for m in 4:
				bo[v * 4 + m] = wb[pi * 4 + m] if wb.size() > pi * 4 + m else 0
				wo[v * 4 + m] = ww[pi * 4 + m] if ww.size() > pi * 4 + m else (1.0 if m == 0 else 0.0)
		a[Mesh.ARRAY_BONES] = bo
		a[Mesh.ARRAY_WEIGHTS] = wo
	return {"surfaces": [{"arrays": a, "faces": PackedInt32Array(), "vface": vface}], "stats": {"level": 0}, "error": ""}


## The new object (recording keys: _ft face kinds (0 grid, 1 sources), _fp 4 grid parameters a face, _si / _sw K
## sources a face corner).
static func _new_obj(ctx: Dictionary, name: String, level: int, smooth: bool) -> Dictionary:
	var o := ECO.make(name, name.get_file(), PackedStringArray(["creature.skin"]), level)
	o["smooth"] = smooth
	o["split_material"] = false
	o["fa"] = PackedColorArray()
	o["_ft"] = PackedByteArray()
	o["_fp"] = PackedVector2Array()
	o["_si"] = PackedInt32Array()
	o["_sw"] = PackedFloat32Array()
	o["_ps"] = []   # (per point: its sources [[dense vertex, weight]...] - its weights)
	return o


static func _pt(o: Dictionary, q: Vector3, src: Array) -> int:
	var p: PackedVector3Array = o["p"]
	var pf: PackedByteArray = o["pf"]
	o["p"] = null   # (the object's hold let go: the arrays appended in place, not copied - copy on write)
	o["pf"] = null
	p.append(q)
	pf.append(0)
	o["p"] = p
	o["pf"] = pf
	(o["_ps"] as Array).append(src)
	return p.size() - 1


## A face on cage points a b c d (counter-clockwise from outside): a grid face (`params`: its corners' ring/side
## parameters) or a sourced one (`srcs`: per corner [[dense vertex, weight]...]).
static func _face(o: Dictionary, q: Array, params: Variant, srcs: Variant, colour: Color) -> void:
	# (each array taken out of the object while it grows: appended in place, not copied - copy on write)
	var f: PackedInt32Array = o["f"]
	o["f"] = null
	f.append_array(PackedInt32Array(q))
	o["f"] = f
	var fm: PackedInt32Array = o["fm"]
	o["fm"] = null
	fm.append(0)
	o["fm"] = fm
	var fa: PackedColorArray = o["fa"]
	o["fa"] = null
	fa.append(colour)
	o["fa"] = fa
	var ft: PackedByteArray = o["_ft"]
	var fp: PackedVector2Array = o["_fp"]
	var si: PackedInt32Array = o["_si"]
	var sw: PackedFloat32Array = o["_sw"]
	o["_ft"] = null
	o["_fp"] = null
	o["_si"] = null
	o["_sw"] = null
	if params is Array:
		ft.append(0)
		for k in 4:
			fp.append(params[k])
		for k in 4 * K:
			si.append(0)
			sw.append(0.0)
	else:
		ft.append(1)
		for k in 4:
			fp.append(Vector2.ZERO)
			var s: Array = srcs[k]
			for m in K:
				if m < s.size():
					si.append(int(s[m][0]))
					sw.append(float(s[m][1]))
				else:
					si.append(0)
					sw.append(0.0)
	o["_ft"] = ft
	o["_fp"] = fp
	o["_si"] = si
	o["_sw"] = sw


## Catmull-Rom's midpoint of p1 -> p2 (p0 before, p3 after).
static func _cr_mid(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> Vector3:
	return (-p0 + p1 * 9.0 + p2 * 9.0 - p3) / 16.0


## Grid `G`'s cage: one smooth object, or {} when it can't be caged (a pole between its ends, too few rings).
static func _grid_cage(ctx: Dictionary, G: Dictionary, gi: int) -> Dictionary:
	var V: PackedVector3Array = ctx["V"]
	var stats: Dictionary = ctx["stats"]
	var base: int = G["base"]
	var R: int = G["rows"]
	var W: int = G["w"]
	# the grid's size, each ring's middle and radius
	var lo := V[base]
	var hi := V[base]
	for k in R * W:
		lo = lo.min(V[base + k])
		hi = hi.max(V[base + k])
	var scale := maxf((hi - lo).length(), 1e-6)
	var mids := PackedVector3Array()
	var rad := PackedFloat32Array()
	for i in R:
		var m := Vector3.ZERO
		for j in W:
			m += V[base + (i) * W + (j)]
		m /= W
		var r := 0.0
		for j in W:
			r = maxf(r, (V[base + (i) * W + (j)] as Vector3).distance_to(m))
		mids.append(m)
		rad.append(r)
	var pole_eps := scale * 1e-5 + 1e-9
	# closed round? (wrap: the last joins the first; else the first repeated at the end - a seam)
	var S := W
	var closed := bool(G["wrap"])
	if not closed:
		closed = true
		for i in R:
			if (V[base + (i) * W + (0)] as Vector3).distance_to(V[base + (i) * W + (W - 1)]) > pole_eps * 10.0 and rad[i] > pole_eps:
				closed = false
				break
		S = W - 1 if closed else W
	# the rings that are rings (poles at either end dropped: capped)
	var i0 := 0
	var i1 := R - 1
	while i0 < R and rad[i0] <= pole_eps:
		i0 += 1
	while i1 >= 0 and rad[i1] <= pole_eps:
		i1 -= 1
	if i1 - i0 < 1:
		return {}
	for i in range(i0, i1 + 1):
		if rad[i] <= pole_eps:
			return {}
	var tol: float = ctx["tol"]
	# the sides kept: every other where each dropped one lies on the curve through its neighbours
	var cols: Array = []
	var ncol := S if closed else W
	for j in ncol:
		cols.append(j)
	var try_cols := (closed and S % 2 == 0 and S >= MIN_SIDES) or (not closed and W >= 5 and (W - 1) % 2 == 0)
	if try_cols:
		var ok := true
		for i in range(i0, i1 + 1):
			var lim := tol * maxf(rad[i], scale * 0.02)
			for j in range(1, ncol, 2):
				if not closed and j >= W - 1:
					continue
				var jm3 := (j - 3 + S) % S if closed else maxi(j - 3, 0)
				var jp3 := (j + 3) % S if closed else mini(j + 3, W - 1)
				var jm1 := (j - 1 + S) % S if closed else j - 1
				var jp1 := (j + 1) % S if closed else j + 1
				var pred := _cr_mid(V[base + (i) * W + (jm3)], V[base + (i) * W + (jm1)], V[base + (i) * W + (jp1)], V[base + (i) * W + (jp3)])
				if pred.distance_to(V[base + (i) * W + (j)]) > lim:
					ok = false
					break
			if not ok:
				break
		if ok:
			cols = []
			for j in range(0, ncol, 2):
				cols.append(j)
			if not closed and cols[cols.size() - 1] != W - 1:
				cols.append(W - 1)
			stats["thinned_sides"] += 1
	# the rings kept: every other (from the first), each dropped one on the curve through its neighbours - then again on
	# what is kept (up to ROW_PASSES, each one stricter: the dropped rings' own curve moves as the handles are re-made)
	var rows: Array = range(i0, i1 + 1)
	for pass_i in ROW_PASSES:
		var nrows: Array = [rows[0]]
		var m := 1
		var last := rows.size() - 1
		var ptol := tol * (1.0 if pass_i == 0 else 0.6)
		while m < last:
			var drop := false
			if m + 1 <= last and last >= 3 and rows[m] - rows[m - 1] == rows[m + 1] - rows[m]:
				drop = true
				var rm: int = rows[m]
				var lim := ptol * maxf(rad[rm], scale * 0.01)
				var rm3: int = rows[maxi(m - 3, 0)]
				var rp3: int = rows[mini(m + 3, last)]
				var rm1: int = rows[m - 1]
				var rp1: int = rows[m + 1]
				for j: int in range(ncol):
					var pred := _cr_mid(V[base + (rm3) * W + (j)], V[base + (rm1) * W + (j)], V[base + (rp1) * W + (j)], V[base + (rp3) * W + (j)])
					if pred.distance_to(V[base + (rm) * W + (j)]) > lim:
						drop = false
						break
			if drop:
				stats["thinned_rows"] += 1
				nrows.append(rows[m + 1])
				m += 2
			else:
				nrows.append(rows[m])
				m += 1
		if nrows[nrows.size() - 1] != rows[last]:
			nrows.append(rows[last])
		if nrows.size() == rows.size():
			break
		rows = nrows
	var forced := false
	var keep: Array = G.get("keep", [])
	if not keep.is_empty():
		forced = true
		rows = []
		for r: int in keep:
			if r >= i0 and r <= i1 and (rows.is_empty() or r > int(rows[rows.size() - 1])):
				rows.append(r)
		if rows.is_empty() or int(rows[0]) != i0:
			rows.push_front(i0)
		if int(rows[rows.size() - 1]) != i1:
			rows.append(i1)
		if closed and S % 2 == 0 and S >= 12:
			cols = range(0, S, 2)
	# thinned enough to be drawn smooth at the level (about the old count of faces)? Else the grid as it is, flat (level
	# 0: exactly the old shape - no more faces than it had)
	var level: int = ctx["level"]
	var dense_faces := (i1 - i0) * (ncol if closed else ncol - 1)
	var cage_faces := (rows.size() - 1) * (cols.size() if closed else cols.size() - 1)
	if not forced and cage_faces * (1 << (2 * level)) > dense_faces * 1.6:
		level = 0
		rows = range(i0, i1 + 1)
		cols = range(ncol)
	# the points
	var o := _new_obj(ctx, "%s#%d" % [ctx["name"], gi], level, level > 0)
	o["_gbase"] = base
	o["_gR"] = R
	o["_gW"] = W
	o["_gS"] = W if bool(G["wrap"]) else -1
	var pid := {}   # Vector2i(row, col) -> point
	var nc := cols.size()
	for r: int in rows:
		for j: int in cols:
			pid[Vector2i(r, j)] = _pt(o, V[base + (r) * W + (j)], [[base + r * W + j, 1.0]])
	# the faces: round each ring (wound later), and their edges' handles (Catmull-Rom through the kept points)
	var C: PackedColorArray = ctx["arr"][Mesh.ARRAY_COLOR] if ctx["arr"][Mesh.ARRAY_COLOR] is PackedColorArray and (ctx["arr"][Mesh.ARRAY_COLOR] as PackedColorArray).size() == V.size() else PackedColorArray()
	var spans := nc if closed else nc - 1
	var faces: Array = []
	for ri in rows.size() - 1:
		var ra: int = rows[ri]
		var rb: int = rows[ri + 1]
		for ci in spans:
			var ca: int = cols[ci]
			var cb: int = cols[(ci + 1) % nc]
			var jb := cb if ci + 1 < nc else S   # (the seam: the far corner's parameter the ring's end)
			var q := [pid[Vector2i(ra, ca)], pid[Vector2i(ra, cb)], pid[Vector2i(rb, cb)], pid[Vector2i(rb, ca)]]
			var params := [Vector2(ra, ca), Vector2(ra, jb), Vector2(rb, jb), Vector2(rb, ca)]
			faces.append([q, params])
	# wound outward: as the dense mesh's normals say (most of its faces)
	var N: PackedVector3Array = ctx["N"]
	var vote := 0.0
	var pts: PackedVector3Array = o["p"]
	for fd: Array in faces:
		var q: Array = fd[0]
		var nr := _newell([pts[q[0]], pts[q[1]], pts[q[2]], pts[q[3]]])
		var dn := Vector3.ZERO
		for k in 4:
			var src: Array = (o["_ps"] as Array)[q[k]]
			dn += N[int(src[0][0])]
		vote += signf(nr.dot(dn))
	var flip := vote < 0.0
	for fd: Array in faces:
		var q: Array = fd[0]
		var pr: Array = fd[1]
		var col := Color.WHITE
		if not C.is_empty():
			col = C[base + int((pr[0] as Vector2).x) * W + int((pr[0] as Vector2).y) % W]
		if flip:
			_face(o, [q[0], q[3], q[2], q[1]], [pr[0], pr[3], pr[2], pr[1]], null, col)
		else:
			_face(o, q, pr, null, col)
	# the edges: Bezier spans with Catmull-Rom handles - round the rings and along the rails
	for ri in rows.size():
		var r: int = rows[ri]
		for ci in spans:
			var cpv := ci - 1
			var cnx := ci + 2
			var p1: Vector3 = V[base + (r) * W + (cols[ci])]
			var p2: Vector3 = V[base + (r) * W + (cols[(ci + 1) % nc])]
			var p0: Vector3
			var p3: Vector3
			if closed:
				p0 = V[base + (r) * W + (cols[(cpv + nc) % nc])]
				p3 = V[base + (r) * W + (cols[cnx % nc])]
			else:
				p0 = V[base + (r) * W + (cols[cpv])] if cpv >= 0 else p1 * 2.0 - p2
				p3 = V[base + (r) * W + (cols[cnx])] if cnx < nc else p2 * 2.0 - p1
			ECO.set_edge(o, pid[Vector2i(r, cols[ci])], pid[Vector2i(r, cols[(ci + 1) % nc])], ECO.BEZIER,
				PackedVector3Array([p1 + (p2 - p0) / 6.0, p2 - (p3 - p1) / 6.0]))
	for ci in nc:
		var j: int = cols[ci]
		for ri in rows.size() - 1:
			var p1: Vector3 = V[base + (rows[ri]) * W + (j)]
			var p2: Vector3 = V[base + (rows[ri + 1]) * W + (j)]
			var p0: Vector3 = V[base + (rows[ri - 1]) * W + (j)] if ri > 0 else p1 * 2.0 - p2
			var p3: Vector3 = V[base + (rows[ri + 2]) * W + (j)] if ri + 2 < rows.size() else p2 * 2.0 - p1
			ECO.set_edge(o, pid[Vector2i(rows[ri], j)], pid[Vector2i(rows[ri + 1], j)], ECO.BEZIER,
				PackedVector3Array([p1 + (p2 - p0) / 6.0, p2 - (p3 - p1) / 6.0]))
	# the ends: a pole or a fan made a grid cap
	if closed:
		for end in 2:
			var r: int = rows[0] if end == 0 else rows[rows.size() - 1]
			var nxt: int = rows[1] if end == 0 else rows[rows.size() - 2]
			var apex: Variant = null
			var apex_src := []   # (per kept side: its pole's dense vertex)
			if end == 0 and i0 > 0 or end == 1 and i1 < R - 1:
				var pr := i0 - 1 if end == 0 else i1 + 1
				apex = V[base + (pr) * W + (0)]
				for j: int in cols:
					apex_src.append(base + pr * W + j)
			elif int(G["caps"][end]) >= 0:
				var cv: int = G["caps"][end]
				apex = V[cv]
				for j: int in cols:
					apex_src.append(cv)
			if apex == null:
				continue
			var ring: Array = []
			var rsrc: Array = []
			for j: int in cols:
				ring.append(pid[Vector2i(r, j)])
				rsrc.append(base + r * W + j)
			_cap(o, ring, rsrc, apex, apex_src, (mids[r] - mids[nxt]).normalized(), C)
			stats["caps"] += 1
	else:   # (an open sheet - a wing - narrowing to a point: its last strip a fan of split triangles)
		for end in 2:
			if not (end == 0 and i0 > 0 or end == 1 and i1 < R - 1):
				continue
			var r: int = rows[0] if end == 0 else rows[rows.size() - 1]
			var pr := i0 - 1 if end == 0 else i1 + 1
			var ai := _pt(o, V[base + (pr) * W + (0)], [[base + pr * W, 1.0]])
			var col := C[base + r * W] if not C.is_empty() else Color.WHITE
			for ci in nc - 1:
				var ja: int = cols[ci]
				var jb: int = cols[ci + 1]
				_tri3(o, ai, pid[Vector2i(r, ja)], pid[Vector2i(r, jb)], [[base + pr * W + ja, 1.0]], [[base + r * W + ja, 1.0]],
					[[base + r * W + jb, 1.0]], Vector3.ZERO, col)
			stats["caps"] += 1
	_orient_caps(o, faces.size())
	return o


static func _newell(q: Array) -> Vector3:
	var nr := Vector3.ZERO
	for i in q.size():
		var a: Vector3 = q[i]
		var b: Vector3 = q[(i + 1) % q.size()]
		nr += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	return nr


## A ring of cage points `ring` (its dense vertices `rsrc`) closed by a grid of quads (2(a + b) points: an a x b grid,
## a = count / 4) lifted to `apex` (each interior point's sources: the ring's nearest and the apex's) facing `out`; an
## odd ring: each fan triangle split in 3 quads.
static func _cap(o: Dictionary, ring: Array, rsrc: Array, apex: Vector3, asrc: Array, out: Vector3, C: PackedColorArray) -> void:
	var nn := ring.size()
	var pts: PackedVector3Array = o["p"]
	var c := Vector3.ZERO
	for k in ring:
		c += pts[k]
	c /= nn
	var rr := 0.0
	for k in ring:
		rr += pts[k].distance_to(c)
	rr /= nn
	var col := C[int(rsrc[0])] if not C.is_empty() else Color.WHITE
	if nn % 2 != 0 or nn < 4:
		var ai := _pt(o, apex, [[asrc[0], 1.0]])
		for k in nn:
			var a: int = ai
			var b: int = ring[k]
			var d: int = ring[(k + 1) % nn]
			_tri3(o, a, b, d, [[asrc[0], 1.0]], [[rsrc[k], 1.0]], [[rsrc[(k + 1) % nn], 1.0]], Vector3.ZERO, col)
		return
	var a := maxi(1, nn / 4)
	var b := nn / 2 - a
	var RP := func(k: int) -> Vector3: return pts[ring[k % nn]]
	var gi: Array = []
	var gsrc: Array = []
	for i in a + 1:
		var colm: Array = []
		var cs: Array = []
		for j in b + 1:
			var k := -1
			if j == 0:
				k = i
			elif i == a:
				k = a + j
			elif j == b:
				k = a + b + (a - i)
			elif i == 0:
				k = (nn - j) % nn
			if k >= 0:
				colm.append(ring[k])
				cs.append(null)
				continue
			var u := float(i) / a
			var v := float(j) / b
			var q: Vector3 = (1.0 - v) * (RP.call(i) as Vector3) + v * (RP.call(a + b + (a - i)) as Vector3) \
				+ (1.0 - u) * (RP.call(nn - j) as Vector3) + u * (RP.call(a + j) as Vector3) \
				- ((1.0 - u) * (1.0 - v) * (RP.call(0) as Vector3) + u * (1.0 - v) * (RP.call(a) as Vector3) \
				+ u * v * (RP.call(a + b) as Vector3) + (1.0 - u) * v * (RP.call(2 * a + b) as Vector3))
			var lift := clampf(1.0 - q.distance_to(c) / maxf(rr, 1e-9), 0.0, 1.0)
			q += (apex - c) * lift
			# (its sources: the ring point nearest it in angle, the apex)
			var best := 0
			var bd := INF
			for kk in nn:
				var dd := pts[ring[kk]].distance_squared_to(q)
				if dd < bd:
					bd = dd
					best = kk
			var src := [[rsrc[best], 1.0 - lift], [asrc[best], lift]]
			colm.append(_pt(o, q, src))
			cs.append(src)
		gi.append(colm)
		gsrc.append(cs)
	var SR := func(i: int, j: int) -> Array:
		var s: Variant = gsrc[i][j]
		if s is Array:
			return s
		return [[rsrc[ring.find(gi[i][j])], 1.0]]
	for i in a:
		for j in b:
			var q := [gi[i][j], gi[i + 1][j], gi[i + 1][j + 1], gi[i][j + 1]]
			var ss := [SR.call(i, j), SR.call(i + 1, j), SR.call(i + 1, j + 1), SR.call(i, j + 1)]
			_face(o, q, null, ss, col)   # (all one way round: _orient_caps turns the cap as its band)


## A triangle a b c (cage points; their sources) as 3 quads (its corners, its sides' middles, its middle), facing `out`
## (Vector3.ZERO: as given).
static func _tri3(o: Dictionary, a: int, b: int, c: int, sa: Array, sb: Array, sc: Array, out: Vector3, col: Color) -> void:
	var p: PackedVector3Array = o["p"]
	var A := p[a]
	var B := p[b]
	var Cc := p[c]
	if (B - A).cross(Cc - A).length_squared() < 1e-24:
		return
	# (as good as flat, one corner in the middle of the side across: its middle would fall on that side's - a side of no length)
	var mid := (A + B + Cc) / 3.0
	for e: Vector3 in [(A + B) * 0.5, (B + Cc) * 0.5, (Cc + A) * 0.5]:
		if mid.distance_to(e) < 1e-6:
			return
	if out != Vector3.ZERO and (B - A).cross(Cc - A).dot(out) < 0.0:
		var t := b
		b = c
		c = t
		var ts := sb
		sb = sc
		sc = ts
		B = p[b]
		Cc = p[c]
	var mix := func(x: Array, y: Array, z: Array) -> Array:
		var acc := {}
		var parts: Array = [x, y] if z.is_empty() else [x, y, z]
		var k := 1.0 / parts.size()
		for s: Array in parts:
			for e: Array in s:
				acc[int(e[0])] = float(acc.get(int(e[0]), 0.0)) + float(e[1]) * k
		var res: Array = []
		for key in acc:
			res.append([key, acc[key]])
		res.sort_custom(func(m, n): return m[1] > n[1])
		res.resize(mini(res.size(), K))
		return res
	var s_ab: Array = mix.call(sa, sb, [])
	var s_bc: Array = mix.call(sb, sc, [])
	var s_ca: Array = mix.call(sc, sa, [])
	var s_m: Array = mix.call(sa, sb, sc)
	var ab := _pt(o, (A + B) * 0.5, s_ab)
	var bc := _pt(o, (B + Cc) * 0.5, s_bc)
	var ca := _pt(o, (Cc + A) * 0.5, s_ca)
	var m := _pt(o, (A + B + Cc) / 3.0, s_m)
	_face(o, [a, ab, m, ca], null, [sa, s_ab, s_m, s_ca], col)
	_face(o, [b, bc, m, ab], null, [sb, s_bc, s_m, s_ab], col)
	_face(o, [c, ca, m, bc], null, [sc, s_ca, s_m, s_bc], col)
	o["_tri3"] = int(o.get("_tri3", 0)) + 1


## A grid's caps (faces from `from` on) wound as its band: flipped if they share an edge's direction with it.
static func _orient_caps(o: Dictionary, from: int) -> void:
	var f: PackedInt32Array = o["f"]
	var nf := f.size() / 4
	if from >= nf:
		return
	var band := {}
	for fi in from:
		for s in 4:
			band[Vector2i(f[fi * 4 + s], f[fi * 4 + (s + 1) % 4])] = true
	# each cap separately: its faces joined by edges (an edge -> the cap faces on it)
	var by_edge := {}
	for fi in range(from, nf):
		for s in 4:
			var u := f[fi * 4 + s]
			var v := f[fi * 4 + (s + 1) % 4]
			var key := Vector2i(mini(u, v), maxi(u, v))
			if by_edge.has(key):
				(by_edge[key] as Array).append(fi)
			else:
				by_edge[key] = [fi]
	var seen := {}
	for fi in range(from, nf):
		if seen.has(fi):
			continue
		var group := [fi]
		seen[fi] = true
		var k := 0
		while k < group.size():
			var g: int = group[k]
			k += 1
			for s in 4:
				var u := f[g * 4 + s]
				var v := f[g * 4 + (s + 1) % 4]
				for fj: int in by_edge[Vector2i(mini(u, v), maxi(u, v))]:
					if not seen.has(fj):
						seen[fj] = true
						group.append(fj)
		var bad := false
		for g: int in group:
			for s in 4:
				if band.has(Vector2i(f[g * 4 + s], f[g * 4 + (s + 1) % 4])):
					bad = true
		if bad:
			for g: int in group:
				_flip_face(o, g)
			f = o["f"]


## The sourced faces of `o` (kind 1: hand-made parts' quads, a cap's) turned round, a joined piece at a time, when
## most of the piece (by area) faces against the dense normals `N` of its corners' sources - a piece joined to a grid's
## band (a cap) left as the band winds it (_orient_caps). The count of faces turned.
static func _orient_by_normals(o: Dictionary, N: PackedVector3Array) -> int:
	var ft: PackedByteArray = o["_ft"]
	var p: PackedVector3Array = o["p"]
	var f: PackedInt32Array = o["f"]
	var si: PackedInt32Array = o["_si"]
	var sw: PackedFloat32Array = o["_sw"]
	var nf := ft.size()
	var by_edge := {}   # undirected edge -> faces on it
	for fi in nf:
		for s in 4:
			var u := f[fi * 4 + s]
			var v := f[fi * 4 + (s + 1) % 4]
			var key := Vector2i(mini(u, v), maxi(u, v))
			if by_edge.has(key):
				(by_edge[key] as Array).append(fi)
			else:
				by_edge[key] = [fi]
	var seen := PackedByteArray()
	seen.resize(nf)
	var flips: Array = []
	for f0 in nf:
		if ft[f0] != 1 or seen[f0] != 0:
			continue
		var group := [f0]
		seen[f0] = 1
		var banded := false
		var vote := 0.0
		var k := 0
		while k < group.size():
			var g: int = group[k]
			k += 1
			var nr := _newell([p[f[g * 4]], p[f[g * 4 + 1]], p[f[g * 4 + 2]], p[f[g * 4 + 3]]])
			var dn := Vector3.ZERO
			for m in 4 * K:
				dn += N[si[g * 4 * K + m]] * sw[g * 4 * K + m]
			vote += nr.length() * signf(nr.dot(dn))
			for s in 4:
				var u := f[g * 4 + s]
				var v := f[g * 4 + (s + 1) % 4]
				for h: int in by_edge[Vector2i(mini(u, v), maxi(u, v))]:
					if ft[h] != 1:
						banded = true
					elif seen[h] == 0:
						seen[h] = 1
						group.append(h)
		if not banded and vote < 0.0:
			flips.append_array(group)
	for g: int in flips:
		_flip_face(o, g)
	return flips.size()


static func _flip_face(o: Dictionary, fi: int) -> void:
	var f: PackedInt32Array = o["f"]
	o["f"] = null
	var b := f[fi * 4 + 1]
	f[fi * 4 + 1] = f[fi * 4 + 3]
	f[fi * 4 + 3] = b
	o["f"] = f
	var fp: PackedVector2Array = o["_fp"]
	o["_fp"] = null
	var t := fp[fi * 4 + 1]
	fp[fi * 4 + 1] = fp[fi * 4 + 3]
	fp[fi * 4 + 3] = t
	o["_fp"] = fp
	var si: PackedInt32Array = o["_si"]
	var sw: PackedFloat32Array = o["_sw"]
	o["_si"] = null
	o["_sw"] = null
	for m in K:
		var x := si[(fi * 4 + 1) * K + m]
		si[(fi * 4 + 1) * K + m] = si[(fi * 4 + 3) * K + m]
		si[(fi * 4 + 3) * K + m] = x
		var y := sw[(fi * 4 + 1) * K + m]
		sw[(fi * 4 + 1) * K + m] = sw[(fi * 4 + 3) * K + m]
		sw[(fi * 4 + 3) * K + m] = y
	o["_si"] = si
	o["_sw"] = sw


# --- a hand-made part's cage ---------------------------------------------------------------------------------------

## Triangles `tris` (counter-clockwise from outside, dense vertices) as one flat object (level 0): pairs that make a
## flat-enough quad joined, the rest each 3 quads. Points welded by place; a face that would make the cage non-manifold
## (an edge a third time, wound against its neighbour) gets points of its own.
static func _loose_cage(ctx: Dictionary, tris: PackedInt32Array, name: String) -> Dictionary:
	var V: PackedVector3Array = ctx["V"]
	var stats: Dictionary = ctx["stats"]
	var C: PackedColorArray = ctx["arr"][Mesh.ARRAY_COLOR] if ctx["arr"][Mesh.ARRAY_COLOR] is PackedColorArray and (ctx["arr"][Mesh.ARRAY_COLOR] as PackedColorArray).size() == V.size() else PackedColorArray()
	var o := _new_obj(ctx, name, 0, false)
	var weld := {}
	var dir := {}
	var nt := tris.size() / 3
	# triangles by their edges, for pairing
	var tri_n := PackedVector3Array()
	tri_n.resize(nt)
	var dead := PackedByteArray()
	dead.resize(nt)
	var by_edge := {}   # directed Vector2i(a, b) -> triangle (dense vertices: seams make two of a place - joined by place)
	var key := func(i: int) -> Vector3i:
		var q := V[i]
		return Vector3i(roundi(q.x * WELD), roundi(q.y * WELD), roundi(q.z * WELD))
	var kid := {}   # Vector3i -> a place number
	var place := PackedInt32Array()
	place.resize(V.size())
	place.fill(-1)
	for t in nt:
		for e in 3:
			var vi := tris[t * 3 + e]
			if place[vi] < 0:
				var k: Vector3i = key.call(vi)
				if not kid.has(k):
					kid[k] = kid.size()
				place[vi] = kid[k]
	for t in nt:
		var a := tris[t * 3]
		var b := tris[t * 3 + 1]
		var c := tris[t * 3 + 2]
		var nr := (V[b] - V[a]).cross(V[c] - V[a])
		if nr.length_squared() < 1e-24 or place[a] == place[b] or place[b] == place[c] or place[c] == place[a]:
			dead[t] = 1
			continue
		tri_n[t] = nr.normalized()
		for e in 3:
			var x := place[tris[t * 3 + e]]
			var y := place[tris[t * 3 + (e + 1) % 3]]
			by_edge[Vector2i(x, y)] = t
	var mate := PackedInt32Array()
	mate.resize(nt)
	mate.fill(-1)
	# pairs: the next triangle first (a kit's strips come in pairs), then any neighbour
	var try_pair := func(t: int, u: int) -> bool:
		if u < 0 or u >= nt or u == t or dead[u] or mate[u] >= 0 or dead[t] or mate[t] >= 0:
			return false
		for e in 3:
			var x := tris[t * 3 + e]
			var y := tris[t * 3 + (e + 1) % 3]
			var z := tris[t * 3 + (e + 2) % 3]
			for f in 3:
				var x2 := tris[u * 3 + f]
				var y2 := tris[u * 3 + (f + 1) % 3]
				var z2 := tris[u * 3 + (f + 2) % 3]
				if place[x2] == place[y] and place[y2] == place[x] and place[z2] != place[z]:
					# quad z, x, z2, y (t = z x y, u = y x z2 rotated)
					var flat: bool = tri_n[t].dot(tri_n[u]) >= FLAT
					var diag_xy := V[x].distance_squared_to(V[y])
					var diag_zz := V[z].distance_squared_to(V[z2])
					# (convex: the other diagonal crosses inside)
					var nq := tri_n[t] + tri_n[u]
					var s1 := (V[x] - V[z]).cross(V[z2] - V[z]).dot(nq)
					var s2 := (V[z2] - V[x]).cross(V[y] - V[x]).dot(nq)
					var s3 := (V[y] - V[z2]).cross(V[z] - V[z2]).dot(nq)
					var s4 := (V[z] - V[y]).cross(V[x] - V[y]).dot(nq)
					var convex := s1 > 0.0 and s2 > 0.0 and s3 > 0.0 and s4 > 0.0
					if convex and (flat or diag_xy <= diag_zz):
						mate[t] = u
						mate[u] = t
						return true
					return false
		return false
	for t in range(0, nt - 1):
		try_pair.call(t, t + 1)
	for t in nt:
		if dead[t] or mate[t] >= 0:
			continue
		for e in 3:
			var x := place[tris[t * 3 + e]]
			var y := place[tris[t * 3 + (e + 1) % 3]]
			if try_pair.call(t, int(by_edge.get(Vector2i(y, x), -1))):
				break
	# the faces
	var pt_of := func(vi: int, fresh: bool) -> int:
		var k: Vector3i = key.call(vi)
		if not fresh and weld.has(k):
			return weld[k]
		var i := _pt(o, V[vi], [[vi, 1.0]])
		if not fresh:
			weld[k] = i
		return i
	var put := func(dv: Array) -> void:   # (dense vertices, counter-clockwise; 4 a quad)
		var q: Array = []
		for vi: int in dv:
			q.append(pt_of.call(vi, false))
		var clash := false
		for k in q.size():
			if dir.has(Vector2i(q[k], q[(k + 1) % q.size()])) or q.count(q[k]) > 1:
				clash = true
		if clash:
			stats["unwelded"] += 1
			q = []
			for vi: int in dv:
				q.append(pt_of.call(vi, true))
		var col := C[dv[0]] if not C.is_empty() else Color.WHITE
		if q.size() == 4:
			for k in 4:
				dir[Vector2i(q[k], q[(k + 1) % 4])] = true
			_face(o, q, null, [[[dv[0], 1.0]], [[dv[1], 1.0]], [[dv[2], 1.0]], [[dv[3], 1.0]]], col)
		else:
			var f0 := (o["f"] as PackedInt32Array).size() / 4
			_tri3(o, q[0], q[1], q[2], [[dv[0], 1.0]], [[dv[1], 1.0]], [[dv[2], 1.0]], Vector3.ZERO, col)
			var f: PackedInt32Array = o["f"]
			for fi in range(f0, f.size() / 4):
				for k in 4:
					dir[Vector2i(f[fi * 4 + k], f[fi * 4 + (k + 1) % 4])] = true
			stats["split_tris"] += 1
	for t in nt:
		if dead[t]:
			continue
		var u := mate[t]
		if u >= 0 and u < t:
			continue
		if u < 0:
			put.call([tris[t * 3], tris[t * 3 + 1], tris[t * 3 + 2]])
			continue
		var done := false
		for e in 3:
			if done:
				break
			var x := tris[t * 3 + e]
			var y := tris[t * 3 + (e + 1) % 3]
			var z := tris[t * 3 + (e + 2) % 3]
			for f in 3:
				var x2 := tris[u * 3 + f]
				var y2 := tris[u * 3 + (f + 1) % 3]
				var z2 := tris[u * 3 + (f + 2) % 3]
				if place[x2] == place[y] and place[y2] == place[x]:
					put.call([z, x, z2, y])
					stats["paired"] += 1
					done = true
					break
	if (o["f"] as PackedInt32Array).is_empty():
		return {}
	return o


# --- back into the kit's arrays ------------------------------------------------------------------------------------

## The objects' meshes `res` in the dense mesh's layout: positions and normals the mesher's, every other channel read
## off the dense mesh where each vertex lies; bones and weights the mesher's (the points' blended). Parts in order.
static func _assemble(ctx: Dictionary, objs: Array, res: Array, part_ids: Array) -> Dictionary:
	var arr: Array = ctx["arr"]
	var Vd: PackedVector3Array = ctx["V"]
	var Nd: PackedVector3Array = ctx["N"]
	var nv := Vd.size()
	var melt := bool(ctx["opts"].get("melt", false))
	var nearest: Dictionary = ctx["opts"].get("nearest", {})
	var raw_n := _area_normals(Vd, ctx["idx"]) if melt else PackedVector3Array()
	# the channels to carry (each with its stride)
	var chans: Array = []   # [slot, stride]
	for slot in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_TANGENT]:
		var s: Variant = arr[slot]
		if s == null or nv == 0:
			continue
		var sz: int = s.size()
		if sz == 0 or sz % nv != 0:
			continue
		chans.append([slot, sz / nv])
	var outV := PackedVector3Array()
	var outN := PackedVector3Array()
	var outI := PackedInt32Array()
	var outB := PackedInt32Array()
	var outW := PackedFloat32Array()
	var outC: Array = []
	for ch: Array in chans:
		var d: Variant = arr[ch[0]].duplicate()
		d.resize(0)
		outC.append(d)
	var skinned: bool = ctx["skinned"]
	var marks: Array = []
	var srcI := PackedInt32Array()   # (each output vertex's dense sources, SL slots each: their indices and weights)
	var srcW := PackedFloat32Array()
	const SL := 4 * K
	for p in part_ids.size():
		var first := outV.size()
		for oi in objs.size():
			var o: Dictionary = objs[oi]
			if int(o["_part"]) != p or res[oi] == null:
				continue
			var r: Dictionary = res[oi]
			if str(r.get("error", "")) != "":
				push_error("creature_ec: %s: %s" % [o["id"], r["error"]])
				continue
			var n := 1 << int(r["stats"]["level"])
			var flat := n == 1   # (level 0: no smooth surface of its own - the dense mesh's normals, as it was drawn)
			var VV := (n + 1) * (n + 1)
			var ft: PackedByteArray = o["_ft"]
			var fp: PackedVector2Array = o["_fp"]
			var si: PackedInt32Array = o["_si"]
			var sw: PackedFloat32Array = o["_sw"]
			var gbase := int(o.get("_gbase", 0))
			var gR := int(o.get("_gR", 0))
			var gW := int(o.get("_gW", 0))
			var gS := int(o.get("_gS", 0))
			for s: Dictionary in r["surfaces"]:
				var a: Array = s["arrays"]
				var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var vn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				var faces: PackedInt32Array = s["faces"]
				var vface: PackedInt32Array = s.get("vface", PackedInt32Array())
				var base := outV.size()
				outV.append_array(vp)
				for k in ix.size():
					outI.append(base + ix[k])
				if skinned:
					if a[Mesh.ARRAY_BONES] is PackedInt32Array:
						outB.append_array(a[Mesh.ARRAY_BONES])
						outW.append_array(a[Mesh.ARRAY_WEIGHTS])
					else:
						var zb := PackedInt32Array()
						zb.resize(vp.size() * 4)
						var zw := PackedFloat32Array()
						zw.resize(vp.size() * 4)
						for k in vp.size():
							zw[k * 4] = 1.0
						outB.append_array(zb)
						outW.append_array(zw)
				var nsrc := (outV.size() - vp.size()) * SL
				srcI.resize(outV.size() * SL)
				srcW.resize(outV.size() * SL)
				for k in vp.size():
					var f := vface[k] if not vface.is_empty() else faces[k / VV]
					var uv := uv2[k]
					var b0 := (1.0 - uv.x) * (1.0 - uv.y)
					var b1 := uv.x * (1.0 - uv.y)
					var b2 := uv.x * uv.y
					var b3 := (1.0 - uv.x) * uv.y
					var o0 := nsrc + k * SL
					var cnt := 0
					if ft[f] == 0:
						var q: Vector2 = fp[f * 4] * b0 + fp[f * 4 + 1] * b1 + fp[f * 4 + 2] * b2 + fp[f * 4 + 3] * b3
						var ri := clampi(int(floor(q.x)), 0, gR - 2)
						var fi := clampf(q.x - ri, 0.0, 1.0)
						var maxj := gW - 1
						var cj := clampi(int(floor(q.y)), 0, maxi(maxj - 1, 0))
						var fj := clampf(q.y - cj, 0.0, 1.0)
						var cj1 := cj + 1
						if gS == gW:   # (a wrapped ring: its last side back to the first vertex)
							cj = clampi(int(floor(q.y)), 0, gS - 1)
							fj = clampf(q.y - cj, 0.0, 1.0)
							cj1 = (cj + 1) % gS
						srcI[o0] = gbase + ri * gW + cj
						srcW[o0] = (1.0 - fi) * (1.0 - fj)
						srcI[o0 + 1] = gbase + ri * gW + cj1
						srcW[o0 + 1] = (1.0 - fi) * fj
						srcI[o0 + 2] = gbase + (ri + 1) * gW + cj
						srcW[o0 + 2] = fi * (1.0 - fj)
						srcI[o0 + 3] = gbase + (ri + 1) * gW + cj1
						srcW[o0 + 3] = fi * fj
						cnt = 4
					else:
						var bc := [b0, b1, b2, b3]
						for c in 4:
							var bw: float = bc[c]
							if bw <= 0.0:
								continue
							for m in K:
								var w := sw[(f * 4 + c) * K + m]
								if w > 0.0:
									srcI[o0 + cnt] = si[(f * 4 + c) * K + m]
									srcW[o0 + cnt] = w * bw
									cnt += 1
					for m in range(cnt, SL):
						srcI[o0 + m] = 0
						srcW[o0 + m] = 0.0
					# normal: the mesher's (a grid's smooth surface) or the sources' (a flat hand-made face: as drawn)
					var nr := vn[k]
					if ft[f] != 0 or melt or flat:
						var acc := Vector3.ZERO
						var raw := Vector3.ZERO
						for m in cnt:
							acc += Nd[srcI[o0 + m]] * srcW[o0 + m]
							if melt:
								raw += raw_n[srcI[o0 + m]] * srcW[o0 + m]
						if ft[f] != 0 or flat:
							if acc.length_squared() > 1e-12:
								nr = acc.normalized()
						elif melt and acc.length_squared() > 1e-12 and raw.length_squared() > 1e-12:
							nr = (nr + acc.normalized() - raw.normalized()).normalized()
					outN.append(nr)
		if outV.size() > first:
			marks.append([first, part_ids[p]])
	# the channels, each in one typed pass over every output vertex's sources
	var nout := outV.size()
	for ci in chans.size():
		var slot: int = chans[ci][0]
		var st: int = chans[ci][1]
		var src: Variant = arr[slot]
		if src is PackedColorArray:
			var sc: PackedColorArray = src
			var dc := PackedColorArray()
			dc.resize(nout)
			for k in nout:
				var cc := Color(0, 0, 0, 0)
				for m in SL:
					var w := srcW[k * SL + m]
					if w > 0.0:
						cc += sc[srcI[k * SL + m]] * w
				dc[k] = cc
			outC[ci] = dc
		elif src is PackedVector2Array:
			var s2: PackedVector2Array = src
			var d2 := PackedVector2Array()
			d2.resize(nout)
			for k in nout:
				var tv := Vector2.ZERO
				for m in SL:
					var w := srcW[k * SL + m]
					if w > 0.0:
						tv += s2[srcI[k * SL + m]] * w
				d2[k] = tv
			outC[ci] = d2
		elif src is PackedFloat32Array:
			var sf: PackedFloat32Array = src
			var df := PackedFloat32Array()
			df.resize(nout * st)
			var near: Array = nearest.get(slot, [])
			for k in nout:
				var top := srcI[k * SL]
				var tw := -1.0
				for m in SL:
					if srcW[k * SL + m] > tw:
						tw = srcW[k * SL + m]
						top = srcI[k * SL + m]
				for c in st:
					if c in near:   # (packed numbers - a group, a kind: the strongest source's, never blended)
						df[k * st + c] = sf[top * st + c]
						continue
					var x := 0.0
					for m in SL:
						var w := srcW[k * SL + m]
						if w > 0.0:
							x += sf[srcI[k * SL + m] * st + c] * w
					df[k * st + c] = x
			outC[ci] = df
		else:   # (anything else - bytes: the strongest source's)
			var d: Variant = src.duplicate()
			d.resize(nout * st)
			for k in nout:
				var top := srcI[k * SL]
				var tw := -1.0
				for m in SL:
					if srcW[k * SL + m] > tw:
						tw = srcW[k * SL + m]
						top = srcI[k * SL + m]
				for c in st:
					d[k * st + c] = src[top * st + c]
			outC[ci] = d
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = outV
	out[Mesh.ARRAY_NORMAL] = outN
	for ci in chans.size():
		out[chans[ci][0]] = outC[ci]
	if skinned:
		out[Mesh.ARRAY_BONES] = outB
		out[Mesh.ARRAY_WEIGHTS] = outW
	out[Mesh.ARRAY_INDEX] = outI
	return {"arrays": out, "marks": marks}


# --- models (Morpheas, the tests) ----------------------------------------------------------------------------------

## The layer a part goes in (§10: the body's mass "body", each other part "part:<id>").
static func layer_of(part: String, body_ids := ["body", "torso", "thorax", "disc", "hull", ""]) -> String:
	return "body" if part in body_ids else "part:" + part


## An ECM of `objects` ([ECO...] each its "part" - or [[ECO, Transform3D]...] placed): a layer a part, every object neutral.
static func model(name: String, objects: Array, body_ids := ["body", "torso", "thorax", "disc", "hull", ""]) -> Dictionary:
	var layers := {}
	var order: Array = []
	var taken := {}
	for e: Variant in objects:
		var o: Dictionary
		var xf := Transform3D.IDENTITY
		if e is Array:
			o = (e[0] as Dictionary).duplicate()
			xf = e[1]
		else:
			o = (e as Dictionary).duplicate()
		if xf != Transform3D.IDENTITY:
			o["xf"] = xf * (o.get("xf", Transform3D.IDENTITY) as Transform3D)
		var pid := str(o.get("part", ""))
		var lid := layer_of(pid, body_ids)
		if not layers.has(lid):
			layers[lid] = ECM.layer(lid, "Body" if lid == "body" else pid, [], {"part": "" if lid == "body" else pid})
			order.append(lid)
		var id := str(o["id"])
		if taken.has(id):
			var k := 2
			while taken.has("%s.%d" % [id, k]):
				k += 1
			id = "%s.%d" % [id, k]
		taken[id] = true
		o["id"] = id
		o["state"] = ECO.NEUTRAL
		(layers[lid]["objects"] as Array).append(o)
	var ls: Array = []
	for lid in order:
		ls.append(layers[lid])
	return ECM.make(name, ls)
