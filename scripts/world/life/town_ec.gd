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
const FLAT_LOOPS := preload("res://scripts/world/life/flat_loops.gd")
const SELF := "res://scripts/world/life/town_ec.gd"
const EC := preload("res://scripts/world/models/ship_ec.gd")
const GAME_LEVEL := 1       # a level-2 (round) object's game mesh level (ship_cage.GAME_LEVEL's way; LodKit chains the rest)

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
	if bool(opts.get("threads", true)) and order.size() > 1 and OS.get_thread_caller_id() == OS.get_main_thread_id():   # (on a worker: one after another - never a wait on a group inside the pool)
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, order.size(), -1, true, "Town cages"))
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
		st["lone"] = int(st.get("lone", 0)) + int(res[gi]["lone"])
		st["rings"] = int(st.get("rings", 0)) + int(res[gi]["rings"])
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
	var game := bool(opts.get("game", false))   # (the game's: round things as their own level-2 object, rings kept to the fewest points)
	var plain := Acc.new(oid, level, has_uv)
	plain.hold = game
	var painted: Acc = null   # (corner colours: made when one comes)
	var rnd: Acc = Acc.new(oid + "~r", 2, false) if game else null   # (game: the smooth faces - lathes, tubes, discs - level 2, rings reduced, arcs round)
	var sm: Array = []        # (game: the smooth quads in order, [p0..p3, n0..n3, colour, material] each)
	var fl: Array = []        # (game: the flat quads - a wall's needless lines taken out before they're laid: flat_loops.gd)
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
			var pair := int(ha) + int(hb) + int(hc) == 2
			if pair and has_w:   # (joined by place, not by index: only two halves of one face - never over a crease)
				var nt1 := (V[b] - V[a]).cross(V[c] - V[a])
				var nt2 := (V[x1] - V[x0]).cross(V[x2] - V[x0])
				pair = nt1.length_squared() > 0.0 and nt2.length_squared() > 0.0 and nt1.normalized().dot(nt2.normalized()) > 0.9
			if pair:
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
		var smooth := false
		if game and not corner and not N.is_empty():
			smooth = _smooth(N[q4[0]], N[q4[1]], N[q4[2]], N[q4[nq - 1] if nq == 3 else q4[3]])
		if smooth and nq == 4:
			acc = rnd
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
						or not fan[0][0].is_equal_approx(V[q4[apex]]) or (fan[fan.size() - 1][3].dot(nf) < 0.4 if game and smooth else fan[0][3].dot(nf) < CREASE)):   # (a tip's sides turn round it)
					acc.fan(fan)
					fan = []
				fan.append([V[q4[apex]], x, y, nf, col, mid])
				fan_acc = acc
				continue
		if not fan.is_empty() and not (smooth and nq == 4):   # (a smooth quad between a disc's caps leaves the fan open)
			(_fan_target(fan, fan_acc, rnd) if game else fan_acc).fan(fan, game)
			fan = []
		if game and nq == 4 and acc == plain and hn and FLAT_LOOPS.whole(V[i0], V[i1], V[i2], V[i3]):
			fl.append([V[i0], V[i1], V[i2], V[i3], n0, n1, n2, n3, col, mid])
			continue
		if nq == 3:
			acc.tri3(V[i0], V[i1], V[i2], n0, n1, n2, u0, u1, u2, col, mid)
		elif smooth and acc == rnd:
			sm.append([V[i0], V[i1], V[i2], V[i3], n0, n1, n2, n3, col, mid])
		else:
			acc.face(V[i0], V[i1], V[i2], V[i3], n0, n1, n2, n3, u0, u1, u2, u3, col, mid)
	if not fan.is_empty():
		(_fan_target(fan, fan_acc, rnd) if game else fan_acc).fan(fan, game)
	if not sm.is_empty():
		_strips(sm, rnd)
	if game:   # (flat triangles side by side: one quad, not three each; a lone one its three)
		plain.hold = false
		var pr: Array = FLAT_LOOPS.pair(plain.tris)
		fl.append_array(pr[0])
		for q: Array in pr[1]:
			plain.tri3(q[0], q[1], q[2], q[3], q[3], q[3], Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, q[4], q[5])
	for q: Array in FLAT_LOOPS.run(fl, plain.weld):
		plain.face(q[0], q[1], q[2], q[3], q[4], q[5], q[6], q[7], Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, q[8], q[9])
	var out: Array = []
	var split := 0
	var unwelded := 0
	var fans := 0
	var lone := 0
	var rings := 0
	for acc: Acc in [plain, painted, rnd]:
		if acc == null or acc.f.is_empty():
			continue
		out.append(acc.eco())
		lone += acc.lone
		rings += acc.rings
		split += acc.split_tris
		unwelded += acc.unwelded
		fans += acc.fans
	return {"objects": out, "split_tris": split, "unwelded": unwelded, "fans": fans, "lone": lone, "rings": rings}


## The object a fan goes in (the game's): the round one when its rim is a circle (its edges arcs - one level with the walls
## it closes), else `acc`.
static func _fan_target(fan: Array, acc: Acc, rnd: Acc) -> Acc:
	return rnd if rnd.round_rim(fan) or acc == rnd else acc


## Whether a face's four corner normals differ (a lathe's, a tube's - drawn smooth) rather than being one (flat).
static func _smooth(n0: Vector3, n1: Vector3, n2: Vector3, n3: Vector3) -> bool:
	if n0.length_squared() < 1e-12:
		return false
	var a := n0.normalized()
	return a.dot(n1.normalized()) < CREASE or a.dot(n2.normalized()) < CREASE or a.dot(n3.normalized()) < CREASE


## The smooth quads `sm` ([p0..p3, n0..n3, colour, material] each, in the order drawn) into `acc`: a run that goes round -
## one row of a lathe, a tube or a disc's wall (each quad sharing a side with the next, the last with the first) - as a
## ring of the fewest points (every second or fourth side kept - Acc.stride; a ring of 6, 7 or an odd count as drawn), its edges arcs
## through the points left out (or, kept whole, through the ring's circle); any other quad as it is.
static func _strips(sm: Array, acc: Acc) -> void:
	var i := 0
	var n := sm.size()
	while i < n:
		var j := i
		while j + 1 < n and _joins(sm[j], sm[j + 1]):
			j += 1
		var cnt := j - i + 1
		var done := false
		if cnt >= 5 and _joins(sm[j], sm[i]) and (sm[i][8] as Color) == (sm[j][8] as Color) and sm[i][9] == sm[j][9]:
			done = _ring(sm, i, cnt, acc)
		if not done:
			var a := i   # (an open strip - a moulding's profile, part of a turn, an arch: cut where it's creased or its colour ends)
			while a <= j:
				var e := a
				while e < j and _flows(sm[e], sm[e + 1]):
					e += 1
				if e == a or not _open(sm, a, e - a + 1, acc):
					acc.lone += e - a + 1
					for k in range(a, e + 1):
						var q: Array = sm[k]
						acc.face(q[0], q[1], q[2], q[3], q[4], q[5], q[6], q[7], Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, q[8], q[9])
				a = e + 1
		i = j + 1


## Whether quad b goes on from quad a: they share a side (two points).
static func _joins(a: Array, b: Array) -> bool:
	var shared := 0
	for x in 4:
		if _near(a[x], b):
			shared += 1
	return shared == 2


## Whether quad b goes on smoothly from quad a: one colour, one material, the same normals on the side they share.
static func _flows(a: Array, b: Array) -> bool:
	if (a[8] as Color) != (b[8] as Color) or a[9] != b[9]:
		return false
	for x in 4:
		for y in 4:
			if (a[x] as Vector3).distance_squared_to(b[y]) < 1e-9 and (a[4 + x] as Vector3).dot(b[4 + y]) < CREASE:
				return false
	return true


## An open strip of `cnt` smooth quads from `at` in `sm` kept to the fewest faces: every fourth side when four of its
## quads lie on one arc (a quarter turn at the most), else every second; its long edges arcs through the points left out.
## False: an odd count, or not a plain strip - left to the caller.
static func _open(sm: Array, at: int, cnt: int, acc: Acc) -> bool:
	if cnt % 2 != 0:
		return false
	var L := _lanes(sm, at, cnt)
	if L.is_empty():
		return false
	var A: Array = L[0]
	var B: Array = L[1]
	var s := 4 if cnt % 4 == 0 and _on_arcs(A) and _on_arcs(B) else 2
	var z := Vector2.ZERO
	acc.rings += 1
	for c0 in range(0, cnt, s):
		var c1 := c0 + s
		acc.face(A[c0], A[c1], B[c1], B[c0], L[2][c0], L[2][c1], L[3][c1], L[3][c0], z, z, z, z, sm[at][8], sm[at][9])
		for S: Array in [A, B]:
			var p: Vector3 = S[c0]
			var q: Vector3 = S[c1]
			var m: Vector3 = S[c0 + s / 2]
			if (m - p).cross(q - p).length() > 0.004 * (q - p).length_squared():   # (straight: a line)
				acc.arc(p, q, m)
	return true


## Whether each four sides of lane `P` lie on one arc of a quarter turn or less (or are straight).
static func _on_arcs(P: Array) -> bool:
	for k in range(0, P.size() - 1, 4):
		var a: Vector3 = P[k]
		var m: Vector3 = P[k + 2]
		var c: Vector3 = P[k + 4]
		var u := m - a
		var v := c - a
		var w := u.cross(v)
		var chord := v.length()
		if chord < 1e-4:
			if u.length() < 1e-4:   # (all one point)
				continue
			return false
		if w.length() < 0.004 * chord * chord:
			for i in [1, 3]:
				if (P[k + i] as Vector3).distance_to(Geometry3D.get_closest_point_to_segment(P[k + i], a, c)) > 0.01 * chord:
					return false
			continue
		var o := a + (v.cross(w) * u.length_squared() + w.cross(u) * v.length_squared()) / (2.0 * w.length_squared())   # (the circle through the three)
		var rad := o.distance_to(a)
		if absf(o.distance_to(c) - rad) > 0.01 * rad or chord > rad * 1.45:
			return false
		for i in [1, 3]:
			if absf((P[k + i] as Vector3).distance_to(o) - rad) > 0.03 * chord:
				return false
	return true


## The two long edges of a strip of `cnt` quads from `at` in `sm`: [A, B, A's normals, B's] (cnt + 1 points each; [] when
## it isn't a plain strip).
static func _lanes(sm: Array, at: int, cnt: int) -> Array:
	var A: Array = []
	var B: Array = []
	var NA: Array = []
	var NB: Array = []
	var q0: Array = sm[at]
	var sh: Array = []
	for x in 4:
		if _near(q0[x], sm[at + 1]):
			sh.append(x)
	if sh.size() != 2:
		return []
	var ca: int = sh[0]
	var cb: int = sh[1]
	if (ca + 1) % 4 != cb and (cb + 1) % 4 != ca:
		return []
	var la := (ca + 3) % 4 if (ca + 1) % 4 == cb else (ca + 1) % 4
	var lb := (cb + 3) % 4 if (cb + 1) % 4 == ca else (cb + 1) % 4
	A.append(q0[la]); B.append(q0[lb]); NA.append(q0[4 + la]); NB.append(q0[4 + lb])
	var qk := q0
	for k in cnt:
		A.append(qk[ca]); B.append(qk[cb]); NA.append(qk[4 + ca]); NB.append(qk[4 + cb])
		if k == cnt - 1:
			break
		var nx: Array = sm[at + k + 1]
		var ia := -1
		var ib := -1
		for x in 4:
			if (nx[x] as Vector3).distance_squared_to(qk[ca]) < 1e-9:
				ia = x
			if (nx[x] as Vector3).distance_squared_to(qk[cb]) < 1e-9:
				ib = x
		if ia < 0 or ib < 0 or ia == ib or ((ia + 1) % 4 != ib and (ib + 1) % 4 != ia):
			return []
		ca = (ia + 3) % 4 if (ia + 1) % 4 == ib else (ia + 1) % 4
		cb = (ib + 3) % 4 if (ib + 1) % 4 == ia else (ib + 1) % 4
		qk = nx
	return [A, B, NA, NB]


## The ring of `cnt` quads from `at` in `sm` laid down (true), or false (not a plain ring: left to the caller). Two lanes,
## A and B: the ring's corners along its two edges (A[k], B[k] the side between quad k - 1 and k).
static func _ring(sm: Array, at: int, cnt: int, acc: Acc) -> bool:
	var L := _lanes(sm, at, cnt)
	if L.is_empty():
		return false
	var A: Array = L[0]
	var B: Array = L[1]
	var NA: Array = L[2]
	var NB: Array = L[3]
	if not (A[cnt] as Vector3).is_equal_approx(A[0]) or not (B[cnt] as Vector3).is_equal_approx(B[0]):
		return false
	A.pop_back(); B.pop_back(); NA.pop_back(); NB.pop_back()   # (the closing point is the first)
	acc.rings += 1
	var s := Acc.stride(cnt)
	var ma: Array = _mids(A, s)
	var mb: Array = _mids(B, s)
	var col: Color = sm[at][8]
	var mid: String = sm[at][9]
	var z := Vector2.ZERO
	for k in cnt / s:
		var c0 := k * s
		var c1 := (k * s + s) % cnt
		acc.face(A[c0], A[c1], B[c1], B[c0], NA[c0], NA[c1], NB[c1], NB[c0], z, z, z, z, col, mid)
		if not ma.is_empty():
			acc.arc(A[c0], A[c1], ma[k])
		if not mb.is_empty():
			acc.arc(B[c0], B[c1], mb[k])
	return true


## Whether corner `p` is one of quad `q`'s (q[0..3]).
static func _near(p: Vector3, q: Array) -> bool:
	for y in 4:
		if p.distance_squared_to(q[y]) < 1e-9:
			return true
	return false


## The point each kept side of a lane (a ring's corners, n round, kept every `s`th) has its arc pass through: s > 1 the
## corner left out between (exact); s 1: the ring's circle (centre the mean) when its radius is within 4% all round -
## else []. A ring that has shrunk to a point: [].
static func _mids(L: Array, s: int) -> Array:
	var n := L.size()
	var out: Array = []
	if s > 1:
		for k in n / s:
			out.append(L[k * s + s / 2])
		return out
	var c := Vector3.ZERO
	for p: Vector3 in L:
		c += p
	c /= n
	var r := 0.0
	for p: Vector3 in L:
		r += p.distance_to(c)
	r /= n
	if r < 1e-4 or n < 6:
		return []
	for p: Vector3 in L:
		if absf(p.distance_to(c) - r) > 0.04 * r:
			return []
	for k in n:
		var a: Vector3 = L[k]
		var b: Vector3 = L[(k + 1) % n]
		out.append(c + ((a + b) * 0.5 - c).normalized() * ((a.distance_to(c) + b.distance_to(c)) * 0.5))
	return out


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
	var arcs := {}           # edge (min, max point) -> the point its arc passes through (a ring's edges, drawn round)
	var split_tris := 0
	var unwelded := 0
	var fans := 0
	var lone := 0            # (game: smooth quads not in a ring)
	var rings := 0           # (game: ring rows laid down)
	var hold := false        # (game: flat triangles kept in `tris`, paired at the end - record)
	var tris: Array = []     # [a, b, c, normal, colour, material] each

	func _init(oid: String, lv: int, with_uv: bool) -> void:
		var lid := oid.get_slice("/", 0)
		var nm := oid.get_slice("/", 1) if oid.contains("/") else oid
		corner = with_uv
		id = lid + "/" + nm.replace("~c", "_painted").replace("~r", "_round")
		name = nm.replace("~c", " (painted)").replace("~r", " (round)")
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
		if hold and na.dot(nb) > 0.99999 and na.dot(nc) > 0.99999:
			tris.append([a, b, c, na, col, mid])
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

	## The edge between points pa and pb (if this object has it) an arc through `mid`.
	func arc(pa: Vector3, pb: Vector3, mid: Vector3) -> void:
		var ia: Variant = weld.get(Vector3i(roundi(pa.x * WELD), roundi(pa.y * WELD), roundi(pa.z * WELD)))
		var ib: Variant = weld.get(Vector3i(roundi(pb.x * WELD), roundi(pb.y * WELD), roundi(pb.z * WELD)))
		if ia == null or ib == null or ia == ib:
			return
		if dir.has(Vector2i(ia, ib)) or dir.has(Vector2i(ib, ia)):
			arcs[Vector2i(mini(ia, ib), maxi(ia, ib))] = mid

	## A fan's triangles ([apex, rim from, rim to, normal, colour, material]...): a flat one closed round its apex (an
	## even count, 4 or more) one grid of quads over its rim (ship_ec.cap_quads - a disc, a lathe's top); else each
	## three quads. `reduce` (the game's): a closed round rim of many sides kept to every second (fourth) point, its
	## edges arcs - the same points the walls beside it keep (_strips).
	func fan(tris: Array, reduce := false) -> void:
		if reduce and tris.size() >= 4 and tris.size() % 2 == 0 and _tip(tris):
			return
		if reduce and tris.size() >= 6:
			var r := _rim(tris)
			if not r.is_empty():
				var s: int = r["s"]
				var m := tris.size() / s
				var red: Array = []
				for k in m:
					var t: Array = tris[k * s].duplicate()
					t[2] = tris[(k * s + s) % tris.size()][1]
					red.append(t)
				fan(red, false)
				for k in m:
					var t: Array = red[k]
					arc(t[1], t[2], r["mids"][k])
				return
			if r.is_empty() and _circle(tris):   # (a ring of 6, 7 or an odd count as drawn: its edges arcs through the circle)
				_fan_faces(tris)
				var c: Vector3 = tris[0][0]
				for t: Array in tris:
					var a: Vector3 = t[1]
					var b: Vector3 = t[2]
					arc(a, b, c + (((a + b) * 0.5) - c).normalized() * (((a - c).length() + (b - c).length()) * 0.5))
				return
		_fan_faces(tris)

	## A tip (the game's): a fan round an apex off its rim's plane - a dome's, a bud's, a bay roof's - as a face for each
	## side the row under it keeps: the apex, the side's two ends and the point between them, its rim edges arcs of the
	## rim's circle. False: flat, or not round - drawn the other ways.
	func _tip(tris: Array) -> bool:
		var n := tris.size()
		var apex: Vector3 = tris[0][0]
		var P: Array = []
		var back: bool = not (tris[0][2] as Vector3).is_equal_approx(tris[1][1])   # (the rim run the other way round)
		for t: Array in tris:
			P.append(t[2] if back else t[1])
		P.append(tris[n - 1][1] if back else tris[n - 1][2])
		var a: Vector3 = P[0]
		var u: Vector3 = P[n / 4 if n >= 4 else 1] - a
		var v: Vector3 = P[n / 2] - a
		var w := u.cross(v)
		if w.length_squared() < 1e-12:
			return false
		var o := a + (v.cross(w) * u.length_squared() + w.cross(u) * v.length_squared()) / (2.0 * w.length_squared())
		var r := o.distance_to(a)
		if absf((apex - o).dot(w.normalized())) < 0.02 * r:   # (flat: a disc)
			return false
		for k in n + 1:
			var p: Vector3 = P[k]
			if absf(p.distance_to(o) - r) > 0.03 * r or (k < n and not (tris[k][0] as Vector3).is_equal_approx(apex)) \
					or (k > 0 and k < n and not p.is_equal_approx(tris[k - 1][1] if back else tris[k - 1][2])):
				return false
		var closed: bool = (P[n] as Vector3).is_equal_approx(P[0])
		var s := stride(n) if closed else (4 if n % 4 == 0 and u.length() < r * 0.8 and n >= 8 else 2)
		if s == 1:
			return false
		var N: Array = []   # (smooth round the rim)
		for k in n + 1:
			var n0: Vector3 = tris[k - 1][3] if k > 0 else (tris[n - 1][3] if closed else tris[0][3])
			var n1: Vector3 = tris[k][3] if k < n else (tris[0][3] if closed else tris[n - 1][3])
			N.append((n0 + n1).normalized())
		var z := Vector2.ZERO
		for c0 in range(0, n, s):
			var cm := c0 + s / 2
			var c1 := c0 + s
			face(apex, P[c0], P[cm], P[c1], ((N[c0] as Vector3) + N[cm] + N[c1]).normalized(), N[c0], N[cm], N[c1], z, z, z, z, tris[0][4], tris[0][5])
			for e: Array in [[c0, cm], [cm, c1]]:
				var m: Vector3 = (P[e[0]] + P[e[1]]) * 0.5
				arc(P[e[0]], P[e[1]], o + (m - o).normalized() * r)
		rings += 1
		return true

	## Whether the fan's rim is one the game draws round: closed, continuous, kept to fewer points or a circle round its apex.
	func round_rim(tris: Array) -> bool:
		return tris.size() >= 6 and (not _rim(tris).is_empty() or _circle(tris))

	## Whether the fan's rim is a closed circle round its apex (every point within 3% of the mean radius).
	func _circle(tris: Array) -> bool:
		var n := tris.size()
		var c: Vector3 = tris[0][0]
		var r := 0.0
		for k in n:
			if not (tris[k][2] as Vector3).is_equal_approx(tris[(k + 1) % n][1]) or not (tris[k][0] as Vector3).is_equal_approx(c):
				return false
			r += (tris[k][1] as Vector3).distance_to(c)
		r /= n
		if r < 1e-4:
			return false
		for k in n:
			if absf((tris[k][1] as Vector3).distance_to(c) - r) > 0.03 * r:
				return false
		return true

	## The static: how many sides of a ring of n the game keeps to one (8 to 14 every second, 16 up every fourth: a circle four to seven arcs).
	static func stride(n: int) -> int:
		if n >= 16 and n % 4 == 0:
			return 4
		if n >= 8 and n % 2 == 0:
			return 2
		return 1

	func _fan_faces(tris: Array) -> void:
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
		for k: Vector2i in arcs:   # (a ring's edges: arcs - keeping a crease where one is)
			var was: Dictionary = e.get(k, {})
			e[k] = {"k": ECO.ARC, "c": PackedVector3Array([arcs[k]]), "s": int(was.get("s", 0))}
		o["e"] = e
		return o

	## A fan's rim as the game keeps it: {s: the stride (2 or 4), mids: [the arc's point a kept side passes through]} - or {}
	## when the rim isn't one closed, continuous circle round the apex.
	func _rim(tris: Array) -> Dictionary:
		var n := tris.size()
		var s := stride(n)
		if s == 1:
			return {}
		var apex: Vector3 = tris[0][0]
		for k in n:
			if not (tris[k][2] as Vector3).is_equal_approx(tris[(k + 1) % n][1]) or not (tris[k][0] as Vector3).is_equal_approx(apex):
				return {}
		var mids: Array = []
		for k in n / s:
			mids.append(tris[k * s + s / 2][1])
		return {"s": s, "mids": mids}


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


## The objects `objects` ([[layer id, ECO]...] or [ECO...]) meshed into one stream, each face its own vertices ((n+1)^2
## at its object's level, n = 2^level) and 6 n^2 indices: {verts, norms, cols, idx, fv (the face's first vertex), fp (its
## vertices), fi (its first index), fc (its indices), stats}. A level-2 object (a round one) is drawn at level GAME_LEVEL
## (1; the meshes go through LodKit anyway), a flat one at level 0. Through ec_cache (an object made twice is meshed once).
## A "fuv_colour" object's colours get their corners' green / blue back from the patch's UV (the building shader reads them).
## On a worker the objects are meshed one after another (a task waiting on a worker group inside the pool starved it - the
## station bake's lesson); on the main thread over the workers.
static func stream(objects: Array, opts := {}) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var objs: Array = objects.map(func(e): return e[1] if e is Array else e)
	var res: Array = []
	res.resize(objs.size())
	var salt := EC.Rec._salt()
	var game_lv := int(opts.get("game_level", GAME_LEVEL))
	var one := func(i: int) -> void:
		var o: Dictionary = objs[i]
		res[i] = EC.Rec._meshed(o, game_lv if int(o.get("level", 0)) == 2 else -1, salt)
	var main := OS.get_thread_caller_id() == OS.get_main_thread_id()
	if main and bool(opts.get("threads", true)) and objs.size() > 1:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, objs.size(), -1, true, "Town meshes"))
	else:
		for i in objs.size():
			one.call(i)
	var t1 := Time.get_ticks_usec()
	var out := {"verts": PackedVector3Array(), "norms": PackedVector3Array(), "cols": PackedColorArray(), "idx": PackedInt32Array(),
		"fv": PackedInt32Array(), "fp": PackedInt32Array(), "fi": PackedInt32Array(), "fc": PackedInt32Array()}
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
		var per := (1 + (1 << lv)) * (1 + (1 << lv))
		var ipf := 6 * (1 << lv) * (1 << lv)
		for sf: Dictionary in r["surfaces"]:
			var a: Array = sf["arrays"]
			var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var vc: PackedColorArray = a[Mesh.ARRAY_COLOR]
			if gb:
				var vu: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
				vc = vc.duplicate()
				for q in vc.size():
					vc[q] = Color(vc[q].r, vu[q].x, vu[q].y, vc[q].a)
			var base: int = (out["verts"] as PackedVector3Array).size()
			var ibase: int = (out["idx"] as PackedInt32Array).size()
			out["verts"].append_array(vp)
			out["norms"].append_array(a[Mesh.ARRAY_NORMAL])
			out["cols"].append_array(vc)
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			if base != 0:
				ix = ix.duplicate()
				for q in ix.size():
					ix[q] += base
			out["idx"].append_array(ix)
			tris += ix.size() / 3
			var nfs := vp.size() / per
			var fv: PackedInt32Array = out["fv"]
			var fp: PackedInt32Array = out["fp"]
			var fi: PackedInt32Array = out["fi"]
			var fc: PackedInt32Array = out["fc"]
			var f0 := fv.size()
			fv.resize(f0 + nfs)
			fp.resize(f0 + nfs)
			fi.resize(f0 + nfs)
			fc.resize(f0 + nfs)
			for q in nfs:
				fv[f0 + q] = base + q * per
				fp[f0 + q] = per
				fi[f0 + q] = ibase + q * ipf
				fc[f0 + q] = ipf
			out["fv"] = fv
			out["fp"] = fp
			out["fi"] = fi
			out["fc"] = fc
	if not errors.is_empty():
		push_error("town_ec: %d objects not meshed: %s" % [errors.size(), str(errors.slice(0, 3))])
	out["stats"] = {"objects": objs.size(), "mesh_wall_us": t1 - t0, "mesh_us": mesh_us, "gather_us": Time.get_ticks_usec() - t1,
		"tris": tris, "verts": (out["verts"] as PackedVector3Array).size(), "errors": errors.size(), "faces": (out["fv"] as PackedInt32Array).size()}
	return out


## A stream's faces as builder arrays (VERTEX, NORMAL, COLOR, INDEX - the building shader's).
static func arrays(s: Dictionary) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = s["verts"]
	a[Mesh.ARRAY_NORMAL] = s["norms"]
	a[Mesh.ARRAY_COLOR] = s["cols"]
	a[Mesh.ARRAY_INDEX] = s["idx"]
	return a


## The stream's faces in blocks `size` m square (by where each face's first vertex stands: CosmosTown.Builder.meshes_by's
## way) - a mesh a block, the building shader's: one surface, levels of detail that morph (LodKit / LodMorph).
static func meshes_by(s: Dictionary, size: float) -> Array:
	var V: PackedVector3Array = s["verts"]
	var FV: PackedInt32Array = s["fv"]
	var bins := {}
	var keys: Array = []
	for f in FV.size():
		var v0 := V[FV[f]]
		var key := Vector2i(floori(v0.x / size), floori(v0.z / size))
		if not bins.has(key):
			bins[key] = PackedInt32Array()
			keys.append(key)
		var b: PackedInt32Array = bins[key]
		b.append(f)
		bins[key] = b
	var out: Array = []
	for key: Vector2i in keys:
		var a := _pick(s, bins[key])
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		LodKit.later(m, [a], 0, true)
		out.append(m)
	return out


static func _pick(s: Dictionary, faces: PackedInt32Array) -> Array:
	var V: PackedVector3Array = s["verts"]
	var N: PackedVector3Array = s["norms"]
	var C: PackedColorArray = s["cols"]
	var I: PackedInt32Array = s["idx"]
	var FV: PackedInt32Array = s["fv"]
	var FP: PackedInt32Array = s["fp"]
	var FI: PackedInt32Array = s["fi"]
	var FC: PackedInt32Array = s["fc"]
	var nv := 0
	var ni := 0
	for f in faces:
		nv += FP[f]
		ni += FC[f]
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	v.resize(nv)
	nn.resize(nv)
	c.resize(nv)
	ix.resize(ni)
	var dv := 0
	var di := 0
	for f in faces:
		var src := FV[f]
		var per := FP[f]
		for j in per:
			v[dv + j] = V[src + j]
			nn[dv + j] = N[src + j]
			c[dv + j] = C[src + j]
		var i0 := FI[f]
		for j in FC[f]:
			ix[di + j] = I[i0 + j] - src + dv
		dv += per
		di += FC[f]
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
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


## Arrays `a` (+ parts `runs`) as cages, meshed: {ecm, stream, stats}. The game's cages (`game`: round things rings of the
## fewest points, level 2 objects meshed at level 1) unless opts "game" is false.
static func of_arrays(a: Array, runs: Array = [], opts := {}) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var o: Dictionary = {"game": true}
	o.merge(opts, true)
	var cg := cages(a, runs, o)
	var s := stream(cg["objects"], o)
	var st: Dictionary = cg["stats"].duplicate()
	st.merge(s["stats"])
	st["us"] = Time.get_ticks_usec() - t0
	st["old_tris"] = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else 0
	st["points"] = 0
	for e: Array in cg["objects"]:
		st["points"] += (e[1]["p"] as PackedVector3Array).size()
	return {"ecm": cg["ecm"], "stream": s, "stats": st}


## (The looks drawn in the town's builder - farm_warehouse_look, farmland_look's farmhouse and market, temple_statue_look,
## the harbour's) A builder's faces as one mesh's arrays: ECurve cages meshed (the building shader's channels); `ecm_out`
## given the model.
static func look_arrays(a: Array, ecm_out := {}, name := "building") -> Array:
	if a[Mesh.ARRAY_VERTEX] == null or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return a
	if not (load("res://scripts/world/ecurve/ec_edited.gd") as GDScript).call("cages"):
		return a   # (the game: the builder's own arrays - ECurve cages only in Morpheas, ec_edited.gd)
	var r := of_arrays(a, [], {"name": name, "threads": false, "layer_of": func(_p: String) -> String: return "body",
		"object_of": func(_p: String) -> String: return "body/" + name})
	ecm_out.merge(r["ecm"], true)
	return arrays(r["stream"])


## (dungeon_look - a dungeon's halls / torches) A builder's `mesh()` as ECurve cages meshed (the same layout, LodKit's
## morphing levels as Builder.mesh).
static func builder_mesh(b: Object, name := "dungeon") -> ArrayMesh:
	if (b.get("verts") as PackedVector3Array).is_empty() or not (load("res://scripts/world/ecurve/ec_edited.gd") as GDScript).call("cages"):
		return b.call("mesh")   # (the game: the builder's own mesh - cages only in Morpheas)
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
