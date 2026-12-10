extends RefCounted
## The towns and their buildings as ECurve quad cages (design §3.3, §10 - track D3): `Rec`, a drop-in
## CosmosTown.Builder that keeps every face's part (the building it belongs to: Builder.split's runs - `begin`,
## `sub`, `use`), and `cages`, which reads any builder's faces - CosmosTown.Builder's quads, the harbour's, the
## farmland's, BuildKit's pieces merged in - as faces of ECurve objects (ec_object.gd: quads only, every object
## neutral): a layer per building ("part:houses#12", "part:shrine", "part:parks#2"...), part:streets, part:places
## (the square, the landing field, the ground), part:props (the lamps); a building's pieces (its rooms, its crown,
## its jars - Builder.sub / dsub) objects in its layer. They are meshed by the one shared mesher (ec_mesher.gd, a
## worker an object) back into the very arrays the town drew before (`stream`: a face's 4 vertices and 6 indices,
## vertex / normal / colour - so CosmosTown's blocks, LodKit's levels, the building shader and every contract that
## reads the builder - solids, doors, spots, homes, lamps - are unchanged); the ECurve shader's channels (UV, UV2,
## CUSTOM0) beside them.
## What a face becomes:
##   a quad                 - one face, its points welded within its object (0.1 mm); a face that would make the
##                            cage non-manifold (an edge a third time, wound against its neighbour) points of its own;
##   a triangle             - three quads (its corners, its sides' middles, its middle) - a fan's (a lathe's cap, a
##                            disc's face) included: never a triangle in a cage;
##   corner colours         - a picture's coordinates, a flame's height up it (the old shader reads them in COLOR.g/b,
##                            different at each corner): the face's `fuv` (tag "fuv_colour"), given back to COLOR from
##                            the patch's UV; the rest of a face's old colour its `fa` (slot / 255, variation, height,
##                            paint) and its slot its material ("building.<slot>": ec_materials.BUILDING_SLOTS).
## Shading as the builder drew it: an edge is sharp where the two faces' normals at its ends differed (a box's
## corners), smooth where they were one (a lathe's bands) - `split_material: false` (smooth across a column's paint).
## Plain data; any thread. No class_name (loaded by path - live code).

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const MESH := preload("res://scripts/world/ecurve/ec_mesher.gd")
const SELF := "res://scripts/world/life/town_ec.gd"

const WELD := 1e4          # points welded on a 0.1 mm grid within an object
const CREASE := 0.9995     # corner normals less alike than this (cos ~1.8 deg): the edge is sharp
## The layers a town's model may have (§10: the kit checks every layer the build uses is listed): ids, a trailing "*"
## any instance.
const LAYERS := [["part:houses*", "Houses"], ["part:gardens*", "Gardens"], ["part:shrine", "Shrine"],
	["part:storehouse*", "Storehouse"], ["part:offices*", "Offices"], ["part:plazas*", "Squares"], ["part:parks*", "Parks"],
	["part:canals*", "Canals"], ["part:streets", "Streets"], ["part:places", "Places"], ["part:props", "Lamps"],
	["body", "Building"]]
## Part kinds that are buildings / places of their own (a layer an instance); any other kind (the lamps' posts,
## sconces, hanging lamps, braziers, flames) goes to part:props.
const OWN := ["houses", "gardens", "shrine", "storehouse", "offices", "plazas", "parks", "canals"]


## Whether `layer_id` is one LAYERS allows.
static func layer_allowed(layer_id: String) -> bool:
	for d: Array in LAYERS:
		var pat := str(d[0])
		if pat.ends_with("*") and layer_id.begins_with(pat.trim_suffix("*")) or layer_id == pat:
			return true
	return false


## The layer a Builder part id is in: "houses#3-room2" -> "part:houses#3"; "shrine#column1" -> "part:shrine";
## "ground#street4" -> "part:streets"; "", "ground", "ground#field" -> "part:places"; a lamp's -> "part:props".
static func layer_of(part: String) -> String:
	var top := part.get_slice("-", 0)
	if top == "" or top == "ground":
		return "part:places"
	if top.begins_with("ground#"):
		return "part:streets" if top.begins_with("ground#street") else "part:places"
	var kind := top.get_slice("#", 0)
	if not kind in OWN:
		return "part:props"
	if kind in ["shrine"] or (kind == "storehouse" and top.begins_with("storehouse#") and top != "storehouse#logistics"):
		return "part:" + kind   # ("shrine#column1": the shrine's own piece - sub of a single part)
	return "part:" + top


## The object a Builder part id's faces go to (a building's pieces objects of their own; a lamp all one).
static func object_of(part: String) -> String:
	var lid := layer_of(part)
	if lid == "part:props":
		return lid.trim_prefix("part:") + "/" + part.get_slice("-", 0)
	if part == "" or part == "ground":
		return "places/ground"
	return lid.trim_prefix("part:") + "/" + (part.get_slice("-", 1) if part.contains("-") else (part.get_slice("#", 1) if part.contains("#") and lid != "part:" + part else "shell"))


## A recorder: CosmosTown.Builder with its faces' parts kept (split's runs - nothing else changes: the same dice, the
## same faces, solids, doors). CosmosTown._make's begin / begin_as / use calls file each building under its own part.
class Rec extends CosmosTown.Builder:
	func _init() -> void:
		split = true


## The faces of builder arrays `arr` (VERTEX, NORMAL, COLOR, INDEX; TEX_UV optional - then every face's `fuv`) as
## ECurve objects. `runs`: [[part id, first index (into INDEX)]...] in order (Builder._marks' [id, vertex, index]
## work too: their third) - every face is the part of the last run before it; [] all one part "".
## opts: name (the model's), layer_of (Callable(part) -> layer id; default `layer_of`), object_of (Callable(part) ->
## object id), mat_of (Callable(Color) -> material id; default the building slot in red), level (0), threads (true).
## -> {ecm, objects: [[layer id, ECO]...] (with their recording keys: `_corner` faces' colours...), stats}.
static func cages(arr: Array, runs: Array = [], opts := {}) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var I: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var lf: Callable = opts.get("layer_of", Callable())
	var of: Callable = opts.get("object_of", Callable())
	# (1) the triangles' objects: each run's triangles to its object (runs in index order; a part's runs gathered)
	var groups := {}    # object id -> [layer id, PackedInt32Array of first indices]
	var order: Array = []
	var bounds: Array = []
	for r: Array in runs:
		bounds.append([str(r[0]), int(r[r.size() - 1])])
	if bounds.is_empty() or int(bounds[0][1]) > 0:
		bounds.push_front(["", 0])
	bounds.append(["", I.size()])
	for k in bounds.size() - 1:
		var i0: int = int(bounds[k][1]) - int(bounds[k][1]) % 3
		var i1: int = int(bounds[k + 1][1]) - int(bounds[k + 1][1]) % 3
		if i1 <= i0:
			continue
		var part := str(bounds[k][0])
		var lid: String = lf.call(part) if lf.is_valid() else layer_of(part)
		var oid: String = of.call(part) if of.is_valid() else object_of(part)
		if not groups.has(oid):
			groups[oid] = [lid, PackedInt32Array()]
			order.append(oid)
		var g: PackedInt32Array = groups[oid][1]
		for t in range(i0, i1, 3):
			g.append(t)
		groups[oid][1] = g
	var t1 := Time.get_ticks_usec()
	# (2) each object recorded on a worker of its own
	var res: Array = []
	res.resize(order.size())
	var one := func(gi: int) -> void:
		var oid: String = order[gi]
		res[gi] = record(arr, groups[oid][1], oid, opts)
	if bool(opts.get("threads", true)) and order.size() > 1:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, order.size(), -1, false, "Town cages"))
	else:
		for gi in order.size():
			one.call(gi)
	var objects: Array = []
	var st := {"objects": 0, "faces": 0, "split_tris": 0, "unwelded": 0, "fans": 0, "group_us": t1 - t0, "record_us": 0}
	for gi in order.size():
		var lid: String = groups[order[gi]][0]
		for o: Dictionary in res[gi]["objects"]:
			objects.append([lid, o])
			st["objects"] += 1
			st["faces"] += ECO.face_count(o)
		st["split_tris"] += int(res[gi]["split_tris"])
		st["unwelded"] += int(res[gi]["unwelded"])
		st["fans"] += int(res[gi]["fans"])
	st["record_us"] = Time.get_ticks_usec() - t1
	return {"ecm": model(objects, str(opts.get("name", "town"))), "objects": objects, "stats": st}


## Object `oid`'s faces: the triangles starting at `tris` (first indices into `arr`'s INDEX), paired into quads
## where two in a row share a side, a lone one three quads. -> {objects: [ECO (plain), ECO (corner colours - fuv)],
## split_tris, unwelded}.
static func record(arr: Array, tris: PackedInt32Array, oid: String, opts := {}) -> Dictionary:
	var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var C: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var UV: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var I: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var has_uv := UV.size() == V.size() and not UV.is_empty()
	var mat_of: Callable = opts.get("mat_of", Callable())
	var level := int(opts.get("level", 0))
	var exact := bool(opts.get("exact", false))
	var W: PackedInt32Array = opts.get("weld", PackedInt32Array())
	var has_w := W.size() == V.size()   # (no fan made a grid over its rim: every point and side kept - Morpheas)
	var plain := Acc.new(oid, level, has_uv)
	var painted: Acc = null   # (corner colours: made when one comes)
	var mats := {}            # (colour's red -> material id, looked up once)
	if not mat_of.is_valid() and not Engine.has_meta("ec_building_slots"):
		slot_mat(0)
	var slots: Array = Engine.get_meta("ec_building_slots", ["default"])
	var k := 0
	var nt := tris.size()
	var q4 := PackedInt32Array([0, 0, 0, 0])
	var fan: Array = []       # (a fan's triangles so far: [apex, rim from, rim to, normal, colour, material])
	var fan_acc: Acc = null
	while k < nt:
		var t := tris[k]
		var a := I[t]
		var b := I[t + 1]
		var c := I[t + 2]
		var nq := 3
		if k + 1 < nt:
			var u := tris[k + 1]
			var x0 := I[u]
			var x1 := I[u + 1]
			var x2 := I[u + 2]
			# (by welded point when given - opts weld: a seam's twin points one; else by index)
			var ka := W[a] if has_w else a
			var kb := W[b] if has_w else b
			var kc := W[c] if has_w else c
			var k0 := W[x0] if has_w else x0
			var k1 := W[x1] if has_w else x1
			var k2 := W[x2] if has_w else x2
			var ha := ka == k0 or ka == k1 or ka == k2
			var hb := kb == k0 or kb == k1 or kb == k2
			var hc := kc == k0 or kc == k1 or kc == k2
			if int(ha) + int(hb) + int(hc) == 2:
				var other := x0
				if k0 == ka or k0 == kb or k0 == kc:
					other = x1 if not (k1 == ka or k1 == kb or k1 == kc) else x2
				# (t1 a, b, c; the side both share - the one t1's corner not in t2 faces): the quad round both
				if not ha:
					q4[0] = a; q4[1] = b; q4[2] = other; q4[3] = c
				elif not hb:
					q4[0] = b; q4[1] = c; q4[2] = other; q4[3] = a
				else:
					q4[0] = c; q4[1] = a; q4[2] = other; q4[3] = b
				nq = 4
				k += 2
				if exact:   # (bent: kept a pair only if the mesher's split - the shorter diagonal - is their shared side)
					var p0 := V[q4[0]]
					var p1 := V[q4[1]]
					var p2 := V[q4[2]]
					var p3 := V[q4[3]]
					var na := (p1 - p0).cross(p3 - p0)
					var nb := (p3 - p2).cross(p1 - p2)
					var flat := na.length_squared() > 0.0 and nb.length_squared() > 0.0 and na.normalized().dot(nb.normalized()) > 0.99999
					var w0 := Vector3i((p0 * WELD).round())   # (two corners one point once welded: no quad - each triangle its own)
					var w1 := Vector3i((p1 * WELD).round())
					var w2 := Vector3i((p2 * WELD).round())
					var w3 := Vector3i((p3 * WELD).round())
					var same := w0 == w1 or w0 == w2 or w0 == w3 or w1 == w2 or w1 == w3 or w2 == w3
					if same or (not flat and bool(opts.get("exact_split", false)) and p1.distance_squared_to(p3) > p0.distance_squared_to(p2)):
						nq = 3
						k -= 2   # (the first alone: the nq == 3 step below takes it)
		if nq == 3:
			q4[0] = a; q4[1] = b; q4[2] = c; q4[3] = c
			k += 1
		var col: Color = C[q4[0]] if q4[0] < C.size() else Color.WHITE
		var corner := false
		if not has_uv and not C.is_empty():
			for q in range(1, nq):
				var cq := C[q4[q]]
				if absf(cq.g - col.g) > 1e-4 or absf(cq.b - col.b) > 1e-4:
					corner = true
		var acc := plain
		if corner and not exact:   # (exact: one object a surface - its own colours drawn from the source mesh: Morpheas)
			if painted == null:
				painted = Acc.new(oid + "~c", level, true)
				painted.gb = true
			acc = painted
		var i0 := q4[0]
		var i1 := q4[1]
		var i2 := q4[2]
		var i3 := q4[3]
		var hn := not N.is_empty()
		var n0 := N[i0] if hn else Vector3.ZERO
		var n1 := N[i1] if hn else Vector3.ZERO
		var n2 := N[i2] if hn else Vector3.ZERO
		var n3 := N[i3] if hn else Vector3.ZERO
		var u0 := Vector2.ZERO
		var u1 := Vector2.ZERO
		var u2 := Vector2.ZERO
		var u3 := Vector2.ZERO
		if has_uv:
			u0 = UV[i0]; u1 = UV[i1]; u2 = UV[i2]; u3 = UV[i3]
		elif corner:
			u0 = Vector2(C[i0].g, C[i0].b); u1 = Vector2(C[i1].g, C[i1].b); u2 = Vector2(C[i2].g, C[i2].b); u3 = Vector2(C[i3].g, C[i3].b)
		var mid: String
		if mat_of.is_valid():
			mid = mat_of.call(col)
		else:
			var r8 := roundi(col.r * 255.0)
			mid = str(slots[r8]) if r8 >= 0 and r8 < slots.size() else str(slots[0])
		if nq == 4 and not corner and not exact:   # (a fan's triangle drawn as a quad with two corners one point: a lathe's cap, a disc)
			var apex := -1
			for q in 4:
				if V[q4[q]].is_equal_approx(V[q4[(q + 1) % 4]]):
					apex = q
			if apex >= 0:
				var x := V[q4[(apex + 2) % 4]]
				var y := V[q4[(apex + 3) % 4]]
				var nf := (n0 + n1 + n2 + n3).normalized()
				if (x - V[q4[apex]]).cross(y - V[q4[apex]]).dot(nf) < 0.0:   # (each the same way round its normal)
					var sw := x
					x = y
					y = sw
				if not fan.is_empty() and (acc != fan_acc or col != fan[0][4] \
						or not (fan[fan.size() - 1][2].is_equal_approx(x) or fan[fan.size() - 1][1].is_equal_approx(y)) \
						or not fan[0][0].is_equal_approx(V[q4[apex]]) or fan[0][3].dot(nf) < CREASE):
					acc.fan(fan)
					fan = []
				fan.append([V[q4[apex]], x, y, nf, col, mid])
				fan_acc = acc
				continue
		if not fan.is_empty():
			fan_acc.fan(fan)
			fan = []
		if nq == 3:
			acc.tri3(V[i0], V[i1], V[i2], n0, n1, n2, u0, u1, u2, col, mid)
		else:
			acc.face(V[i0], V[i1], V[i2], V[i3], n0, n1, n2, n3, u0, u1, u2, u3, col, mid)
	if not fan.is_empty():
		fan_acc.fan(fan)
	var out: Array = []
	var split := 0
	var unwelded := 0
	var fans := 0
	for acc: Acc in [plain, painted]:
		if acc == null or acc.f.is_empty():
			continue
		out.append(acc.eco())
		split += acc.split_tris
		unwelded += acc.unwelded
		fans += acc.fans
	return {"objects": out, "split_tris": split, "unwelded": unwelded, "fans": fans}


## A building slot's material ("building.<slot>"; past the table - BuildKit's codes - its walls).
static func slot_mat(slot: int) -> String:
	if not Engine.has_meta("ec_building_slots"):
		var s: GDScript = load("res://scripts/world/ecurve/ec_materials.gd")
		Engine.set_meta("ec_building_slots", s.get_script_constant_map()["BUILDING_SLOTS"] if s else ["default"])
	var t: Array = Engine.get_meta("ec_building_slots")
	return str(t[slot]) if slot >= 0 and slot < t.size() else str(t[0])


## One object being recorded (its own arrays: appended in place - then made an ECO, `eco`).
class Acc:
	const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
	const WELD := 1e4
	const CREASE := 0.9995
	var id := ""
	var name := ""
	var level := 0
	var corner := false      # (every face its fuv)
	var gb := false          # (the fuv the old colour's corner green / blue: tag fuv_colour)
	var p := PackedVector3Array()
	var f := PackedInt32Array()
	var fm := PackedInt32Array()
	var fa := PackedColorArray()
	var fn := PackedVector3Array()
	var fuv := PackedFloat32Array()
	var mats := PackedStringArray()
	var slots := {}
	var weld := {}
	var dir := {}
	var split_tris := 0
	var unwelded := 0
	var fans := 0

	func _init(oid: String, lv: int, with_uv: bool) -> void:
		var lid := oid.get_slice("/", 0)
		var nm := oid.get_slice("/", 1) if oid.contains("/") else oid
		corner = with_uv
		id = lid + "/" + nm.replace("~c", "_painted")
		name = nm.replace("~c", " (painted)")
		level = lv

	func pt(q: Vector3, fresh: bool) -> int:
		var key := Vector3i(roundi(q.x * WELD), roundi(q.y * WELD), roundi(q.z * WELD))
		if not fresh:
			var had: Variant = weld.get(key)
			if had != null:
				return had
		p.append(q)
		if not fresh:
			weld[key] = p.size() - 1
		return p.size() - 1

	## A face on p0..p3 (round it, either way), facing its normals n0..n3 (wound counter-clockwise seen from them -
	## the cage's way), its colour `col`, material `mid`, corner UVs u0..u3.
	func face(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n0: Vector3, n1: Vector3, n2: Vector3, n3: Vector3,
			u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2, col: Color, mid: String) -> void:
		var nw := (p2 - p0).cross(p3 - p1)   # (a quad's area normal - Newell's for four points)
		var nsum := n0 + n1 + n2 + n3
		if nsum.length_squared() < 1e-12:
			nsum = nw
		if nw.dot(nsum) < 0.0:   # (wound the other way: b a d c - its side 3 still a to d, a wall's up)
			var t := p0; p0 = p1; p1 = t
			t = p2; p2 = p3; p3 = t
			t = n0; n0 = n1; n1 = t
			t = n2; n2 = n3; n3 = t
			var w := u0; u0 = u1; u1 = w
			w = u2; u2 = u3; u3 = w
			nw = -nw
		var i0 := pt(p0, false)
		var i1 := pt(p1, false)
		var i2 := pt(p2, false)
		var i3 := pt(p3, false)
		if i0 == i1 or i0 == i2 or i0 == i3 or i1 == i2 or i1 == i3 or i2 == i3:
			# (two corners one point: a triangle - three quads; fewer: nothing)
			if i0 == i1 and i2 != i3 and i2 != i0 and i3 != i0:
				tri3(p0, p2, p3, n0, n2, n3, u0, u2, u3, col, mid)
			elif i1 == i2 and i0 != i3 and i0 != i1 and i3 != i1:
				tri3(p0, p1, p3, n0, n1, n3, u0, u1, u3, col, mid)
			elif i2 == i3 and i0 != i1 and i0 != i2 and i1 != i2:
				tri3(p0, p1, p2, n0, n1, n2, u0, u1, u2, col, mid)
			elif i3 == i0 and i1 != i2 and i1 != i0 and i2 != i0:
				tri3(p0, p1, p2, n0, n1, n2, u0, u1, u2, col, mid)
			return
		if dir.has(Vector2i(i0, i1)) or dir.has(Vector2i(i1, i2)) or dir.has(Vector2i(i2, i3)) or dir.has(Vector2i(i3, i0)):
			unwelded += 1
			i0 = pt(p0, true)
			i1 = pt(p1, true)
			i2 = pt(p2, true)
			i3 = pt(p3, true)
		dir[Vector2i(i0, i1)] = true
		dir[Vector2i(i1, i2)] = true
		dir[Vector2i(i2, i3)] = true
		dir[Vector2i(i3, i0)] = true
		f.append(i0)
		f.append(i1)
		f.append(i2)
		f.append(i3)
		var sl: Variant = slots.get(mid)
		if sl == null:
			mats.append(mid)
			sl = mats.size() - 1
			slots[mid] = sl
		fm.append(sl)
		fa.append(col)
		var fnw := nw.normalized()
		fn.append(n0 if n0.length_squared() > 1e-12 else fnw)
		fn.append(n1 if n1.length_squared() > 1e-12 else fnw)
		fn.append(n2 if n2.length_squared() > 1e-12 else fnw)
		fn.append(n3 if n3.length_squared() > 1e-12 else fnw)
		if corner:
			fuv.append(u0.x); fuv.append(u0.y)
			fuv.append(u1.x); fuv.append(u1.y)
			fuv.append(u2.x); fuv.append(u2.y)
			fuv.append(u3.x); fuv.append(u3.y)

	## A triangle as three quads (its corners, its sides' middles, its middle).
	func tri3(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ua: Vector2, ub: Vector2, uc: Vector2,
			col: Color, mid: String) -> void:
		if (b - a).cross(c - a).length_squared() < 1e-14:
			return
		split_tris += 1
		var ab := (a + b) * 0.5
		var bc := (b + c) * 0.5
		var ca := (c + a) * 0.5
		var m := (a + b + c) / 3.0
		var nab := (na + nb).normalized()
		var nbc := (nb + nc).normalized()
		var nca := (nc + na).normalized()
		var nm := (na + nb + nc).normalized()
		var uab := (ua + ub) * 0.5
		var ubc := (ub + uc) * 0.5
		var uca := (uc + ua) * 0.5
		var um := (ua + ub + uc) / 3.0
		face(a, ab, m, ca, na, nab, nm, nca, ua, uab, um, uca, col, mid)
		face(b, bc, m, ab, nb, nbc, nm, nab, ub, ubc, um, uab, col, mid)
		face(c, ca, m, bc, nc, nca, nm, nbc, uc, uca, um, ubc, col, mid)

	## A fan's triangles ([apex, rim from, rim to, normal, colour, material]...): a flat one closed round its apex (an
	## even count, 4 or more) one grid of quads over its rim (ship_ec.cap_quads - a disc, a lathe's top); else each
	## three quads.
	func fan(tris: Array) -> void:
		var n := tris.size()
		var apex: Vector3 = tris[0][0]
		var nr: Vector3 = tris[0][3]
		var flat := n >= 4 and n % 2 == 0 and ((tris[n - 1][2] as Vector3).is_equal_approx(tris[0][1]) or (tris[n - 1][1] as Vector3).is_equal_approx(tris[0][2]))
		if flat:
			for t: Array in tris:
				if absf(((t[1] as Vector3) - apex).dot(nr)) > 1e-4:
					flat = false
					break
		var col: Color = tris[0][4]
		var mid: String = tris[0][5]
		if flat:
			var ring: Array = []
			for t: Array in tris:
				ring.append(t[1])
			var SEC: GDScript = load("res://scripts/world/models/ship_ec.gd")
			var qs: Array = SEC.cap_quads(ring, nr)
			if not qs.is_empty():
				fans += 1
				for q: Array in qs:
					var ps: Array = q[0]
					face(ps[0], ps[1], ps[2], ps[3], nr, nr, nr, nr, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, col, mid)
				return
		for t: Array in tris:
			var tn: Vector3 = t[3]
			tri3(t[0], t[1], t[2], tn, tn, tn, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, t[4], t[5])

	## The ECO: the crease rule (an edge sharp where its two faces' corner normals differ), its arrays put in.
	func eco() -> Dictionary:
		var o := ECO.make(id, name, mats, level)
		o["split_material"] = false   # (smooth across a column's paint, as the builder drew it: ec_mesher.object_opts)
		o["p"] = p
		var pf := PackedByteArray()
		pf.resize(p.size())
		o["pf"] = pf
		o["f"] = f
		o["fm"] = fm
		o["fa"] = fa
		if corner:
			o["fuv"] = fuv
		if gb:
			o["tags"] = PackedStringArray(["fuv_colour"])
		var e := {}
		var seen := {}
		for fi in f.size() / 4:
			for s in 4:
				var a := f[fi * 4 + s]
				var b := f[fi * 4 + (s + 1) % 4]
				var k := Vector2i(mini(a, b), maxi(a, b))
				var j: Variant = seen.get(k)
				if j == null:
					seen[k] = fi * 4 + s
					continue
				var fj: int = j / 4
				var sj: int = j % 4
				if fn[fi * 4 + s].dot(fn[fj * 4 + (sj + 1) % 4]) < CREASE or fn[fi * 4 + (s + 1) % 4].dot(fn[fj * 4 + sj]) < CREASE:
					e[k] = {"k": ECO.LINE, "c": PackedVector3Array(), "s": ECO.SHARP}
		o["e"] = e
		return o


## [[layer id, ECO]...] -> an ECM (layers in first-seen order, objects neutral, ids unique).
static func model(objects: Array, name := "town") -> Dictionary:
	var layers := {}
	var order: Array = []
	var taken := {}
	for e: Array in objects:
		var lid: String = e[0]
		var o: Dictionary = e[1]
		if not layers.has(lid):
			layers[lid] = ECM.layer(lid, lid.trim_prefix("part:").capitalize(), [], {"part": ""})
			order.append(lid)
		var id := str(o["id"])
		if taken.has(id):
			var k := 2
			while taken.has("%s.%d" % [id, k]):
				k += 1
			id = "%s.%d" % [id, k]
			o["id"] = id
		taken[id] = true
		o["state"] = ECO.NEUTRAL
		(layers[lid]["objects"] as Array).append(o)
	var ls: Array = []
	for lid in order:
		ls.append(layers[lid])
	return ECM.make(name, ls)


## The objects `objects` ([[layer id, ECO]...] or [ECO...]) meshed - a worker each - into one stream in the builder's
## layout (a face: its own vertices, (n+1)^2 - 4 at level 0 - and 6 n^2 indices, in order): {verts, norms, cols, idx,
## uv, uv2, c0 (CUSTOM0, 4 a vertex), glass (per face: 1 the see-through family), per (vertices a face), stats}.
## A "fuv_colour" object's colours get their corners' green / blue back from the patch's UV (the old shader reads them).
static func stream(objects: Array, opts := {}) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var objs: Array = objects.map(func(e): return e[1] if e is Array else e)
	var res: Array = []
	res.resize(objs.size())
	var one := func(i: int) -> void:
		res[i] = MESH.mesh_object(objs[i], {"lods": false, "split_material": false})
	if bool(opts.get("threads", true)) and objs.size() > 1:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, objs.size(), -1, false, "Town meshes"))
	else:
		for i in objs.size():
			one.call(i)
	var t1 := Time.get_ticks_usec()
	var out := {"verts": PackedVector3Array(), "norms": PackedVector3Array(), "cols": PackedColorArray(), "idx": PackedInt32Array(),
		"uv": PackedVector2Array(), "uv2": PackedVector2Array(), "c0": PackedFloat32Array(), "glass": PackedByteArray(), "per": 4}
	var mesh_us := 0
	var tris := 0
	var errors: Array = []
	for i in objs.size():
		var r: Dictionary = res[i]
		mesh_us += int(r["stats"].get("us", 0))
		if str(r.get("error", "")) != "":
			errors.append("%s: %s" % [objs[i]["id"], r["error"]])
			continue
		var gb := "fuv_colour" in (objs[i].get("tags", PackedStringArray()) as PackedStringArray)
		var lv := int(r["stats"]["level"])
		out["per"] = (1 + (1 << lv)) * (1 + (1 << lv))
		for s: Dictionary in r["surfaces"]:
			var a: Array = s["arrays"]
			var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var vc: PackedColorArray = a[Mesh.ARRAY_COLOR]
			var vu: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			if gb:
				vc = vc.duplicate()
				for q in vc.size():
					vc[q] = Color(vc[q].r, vu[q].x, vu[q].y, vc[q].a)
			var base: int = (out["verts"] as PackedVector3Array).size()
			out["verts"].append_array(vp)
			out["norms"].append_array(a[Mesh.ARRAY_NORMAL])
			out["cols"].append_array(vc)
			out["uv"].append_array(vu)
			out["uv2"].append_array(a[Mesh.ARRAY_TEX_UV2])
			out["c0"].append_array(a[Mesh.ARRAY_CUSTOM0])
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			if base != 0:
				ix = ix.duplicate()
				for q in ix.size():
					ix[q] += base
			out["idx"].append_array(ix)
			tris += ix.size() / 3
			var fam := 1 if str(s["family"]) == MESH.GLASS else 0
			var nfs: int = (s["faces"] as PackedInt32Array).size()
			var gl: PackedByteArray = out["glass"]
			var g0 := gl.size()
			gl.resize(g0 + nfs)
			for q in nfs:
				gl[g0 + q] = fam
			out["glass"] = gl
	if not errors.is_empty():
		push_error("town_ec: %d objects not meshed: %s" % [errors.size(), str(errors.slice(0, 3))])
	out["stats"] = {"objects": objs.size(), "mesh_wall_us": t1 - t0, "mesh_us": mesh_us, "gather_us": Time.get_ticks_usec() - t1,
		"tris": tris, "verts": (out["verts"] as PackedVector3Array).size(), "errors": errors.size()}
	return out


## A stream's faces as builder arrays (VERTEX, NORMAL, COLOR, INDEX - the building shader's; `extra`: TEX_UV, TEX_UV2,
## CUSTOM0 too - the ECurve shader's).
static func arrays(s: Dictionary, extra := false) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = s["verts"]
	a[Mesh.ARRAY_NORMAL] = s["norms"]
	a[Mesh.ARRAY_COLOR] = s["cols"]
	a[Mesh.ARRAY_INDEX] = s["idx"]
	if extra:
		a[Mesh.ARRAY_TEX_UV] = s["uv"]
		a[Mesh.ARRAY_TEX_UV2] = s["uv2"]
		a[Mesh.ARRAY_CUSTOM0] = s["c0"]
	return a


## The stream's faces in blocks `size` m square (by where each face's first vertex stands: CosmosTown.Builder.meshes_by's
## way) - a mesh a block: `extra` false the building shader's (one surface, levels that morph - LodKit / LodMorph, as
## the town's always were), true the ECurve shader's (an "opaque" and a "glass" surface, CUSTOM0, LodKit's levels;
## mesh meta "ec").
static func meshes_by(s: Dictionary, size: float, extra := false) -> Array:
	var per: int = s["per"]
	var ipf: int = (s["idx"] as PackedInt32Array).size() / maxi(1, (s["verts"] as PackedVector3Array).size() / per)
	var V: PackedVector3Array = s["verts"]
	var nf := V.size() / per
	var bins := {}
	var keys: Array = []
	var G: PackedByteArray = s["glass"]
	for f in nf:
		var v0 := V[f * per]
		var key := Vector3i(floori(v0.x / size), floori(v0.z / size), G[f] if extra and f < G.size() else 0)
		if not bins.has(key):
			bins[key] = PackedInt32Array()
			keys.append(key)
		var b: PackedInt32Array = bins[key]
		b.append(f)
		bins[key] = b
	var by_block := {}
	var bkeys: Array = []
	for key: Vector3i in keys:
		var bk := Vector2i(key.x, key.y)
		if not by_block.has(bk):
			by_block[bk] = []
			bkeys.append(bk)
		(by_block[bk] as Array).append(key)
	var out: Array = []
	for bk: Vector2i in bkeys:
		var m := ArrayMesh.new()
		var surfs: Array = []
		for key: Vector3i in by_block[bk]:
			var a := _pick(s, bins[key], per, ipf, extra)
			surfs.append(a)
			if extra:
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, MESH.FORMAT)
				m.surface_set_name(m.get_surface_count() - 1, MESH.GLASS if key.z == 1 else MESH.OPAQUE)
			else:
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		if extra:
			m.set_meta("ec", true)
			LodKit.later(m, surfs, MESH.FORMAT, false)
		else:
			LodKit.later(m, surfs, 0, true)   # (its levels of detail - LodKit; a town's blocks morphing - LodMorph)
		out.append(m)
	return out


static func _pick(s: Dictionary, faces: PackedInt32Array, per: int, ipf: int, extra: bool) -> Array:
	var V: PackedVector3Array = s["verts"]
	var N: PackedVector3Array = s["norms"]
	var C: PackedColorArray = s["cols"]
	var I: PackedInt32Array = s["idx"]
	var n := faces.size()
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	v.resize(n * per)
	nn.resize(n * per)
	c.resize(n * per)
	ix.resize(n * ipf)
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var c0 := PackedFloat32Array()
	var U: PackedVector2Array = s["uv"]
	var U2: PackedVector2Array = s["uv2"]
	var C0: PackedFloat32Array = s["c0"]
	if extra:
		u.resize(n * per)
		u2.resize(n * per)
		c0.resize(n * per * 4)
	for k in n:
		var f := faces[k]
		var src := f * per
		var dst := k * per
		for j in per:
			v[dst + j] = V[src + j]
			nn[dst + j] = N[src + j]
			c[dst + j] = C[src + j]
			if extra:
				u[dst + j] = U[src + j]
				u2[dst + j] = U2[src + j]
				for q in 4:
					c0[(dst + j) * 4 + q] = C0[(src + j) * 4 + q]
		for j in ipf:
			ix[k * ipf + j] = I[f * ipf + j] - src + dst
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
	if extra:
		a[Mesh.ARRAY_TEX_UV] = u
		a[Mesh.ARRAY_TEX_UV2] = u2
		a[Mesh.ARRAY_CUSTOM0] = c0
	return a


## A builder's (CosmosTown.Builder or the like - verts, norms, cols, idx; Rec's parts) faces as ECurve cages, meshed:
## {ecm, stream, stats}. opts as `cages` (+ "runs": [] - the builder's own _marks when it has them).
static func of_builder(b: Object, opts := {}) -> Dictionary:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = b.get("verts")
	a[Mesh.ARRAY_NORMAL] = b.get("norms")
	a[Mesh.ARRAY_COLOR] = b.get("cols")
	a[Mesh.ARRAY_INDEX] = b.get("idx")
	var runs: Array = opts.get("runs", b.get("_marks") if b.get("split") == true else [])
	return of_arrays(a, runs, opts)


## Arrays `a` (+ parts `runs`) as cages, meshed: {ecm, stream, stats}.
static func of_arrays(a: Array, runs: Array = [], opts := {}) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var cg := cages(a, runs, opts)
	var s := stream(cg["objects"], opts)
	var st: Dictionary = cg["stats"].duplicate()
	st.merge(s["stats"])
	st["us"] = Time.get_ticks_usec() - t0
	st["old_tris"] = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else 0
	return {"ecm": cg["ecm"], "stream": s, "stats": st}


## (The looks drawn in the town's builder - farm_warehouse_look, farmland_look's farmhouse and market,
## temple_statue_look, the harbour's) A builder's faces as one mesh's arrays: when CosmosTown.use_ec, as ECurve cages
## meshed (the building shader's channels; `ecm_out` given the model); else `a` as it was.
static func look_arrays(a: Array, ecm_out := {}, name := "building") -> Array:
	if not CosmosTown.use_ec() or a[Mesh.ARRAY_VERTEX] == null or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return a
	var r := of_arrays(a, [], {"name": name, "threads": false, "layer_of": func(_p: String) -> String: return "body",
		"object_of": func(_p: String) -> String: return "body/" + name})
	ecm_out.merge(r["ecm"], true)
	return arrays(r["stream"])


## (dungeon_look - a dungeon's halls / torches, track D2's handover) A builder's `mesh()` - as ECurve cages meshed when
## CosmosTown.use_ec (the same layout, LodKit's morphing levels as Builder.mesh), else its own.
static func builder_mesh(b: Object, name := "dungeon") -> ArrayMesh:
	if not CosmosTown.use_ec() or (b.get("verts") as PackedVector3Array).is_empty():
		return b.call("mesh")
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = b.get("verts")
	a[Mesh.ARRAY_NORMAL] = b.get("norms")
	a[Mesh.ARRAY_COLOR] = b.get("cols")
	a[Mesh.ARRAY_INDEX] = b.get("idx")
	var arr := look_arrays(a, {}, name)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	LodKit.later(m, [arr], 0, bool(b.get("morph")))
	return m
