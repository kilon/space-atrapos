extends RefCounted
## An ECurve object (ECO; design external/reports/ecurve_quads/design.md §1.1): a Dictionary of packed arrays, every face
## a quad of 4 cage points. Plain data - any thread, hashed and written as JSON directly, never a stale member layout on a
## hot reload. No class name: `const ECO := preload("res://scripts/world/ecurve/ec_object.gd")`.
##   id: String (unique in the model; generators "<part>/<name>")   name: String          state: NEUTRAL / POSITIVE / NEGATIVE
##   level: 0..4 (each face a 2^level grid)   smooth: bool   xf: Transform3D (the object in its layer)
##   p: PackedVector3Array (cage points)      pf: PackedByteArray (per point: bit0 CORNER)
##   f: PackedInt32Array (4 points a face, counter-clockwise from outside; corner 0 the face's UV origin)
##   fm: PackedInt32Array (per face: its material slot)   mats: PackedStringArray (slot -> material id "<family>.<name>")
##   fa: PackedColorArray (optional, per face aux colour)   fuv: PackedFloat32Array (optional, 8 a face: its corners' UVs)
##   e: {Vector2i(min, max): {k, c, s}} - only edges that aren't plain lines: k LINE / BEZIER (c: 2 handles a span, min to
##      max, 3n-1 points for n spans) / ARC (c: [a point on it]); s bits SHARP, SEAM, AUTO (Catmull-Rom from the loop)
##   mirror: bits MIRROR_X/Y/Z   bone: String   wb/ww (optional): 4 bone indices / weights a point, bones: PackedStringArray
##   part: String   tags: PackedStringArray   gen: String (the asset a generator made it for)
##   hidden / locked: bool (optional; the Layers tool's eye and lock - contracts_changes.md)
##   ng / ngc / ngm (optional - the knife's n-gons, 2026-12-14, the user: "i want the knife to be able to make triangles and
##      ngons"): faces of 3 or 5+ corners, ng their corners one after another (counter-clockwise from outside, like f),
##      ngc each one's corner count, ngm each one's material slot. No paint or UVs of their own. Quads stay in f (every quad
##      op works on those alone); a face index counts the quads first, then the n-gons: 0..face_count-1 quads,
##      face_count..all_faces-1 n-gons (ring() gives any face's corners). The mesher splits each n-gon into quads round its
##      middle (ec_ngon.gd).

const NATIVE := preload("res://scripts/core/native.gd")

## Where objects are made in the code (Morpheas's Code pane - ec_src.gd).
const EC_SRC := preload("res://scripts/world/ecurve/ec_src.gd")
const NEUTRAL := 0
const POSITIVE := 1
const NEGATIVE := 2
## pf bit: a corner (normals not averaged round it).
const CORNER := 1
## Edge kinds.
const LINE := 0
const BEZIER := 1
const ARC := 2
## Edge flags (s).
const SHARP := 1
const SEAM := 2
const AUTO := 4
const MIRROR_X := 1
const MIRROR_Y := 2
const MIRROR_Z := 4
const MAX_LEVEL := 4
## Points this near a mirror plane are welded to their mirror image (on it).
const WELD := 1e-4
## An edge shorter than this is degenerate.
const EPS := 1e-7
const MESHER := "res://scripts/world/ecurve/ec_mesher.gd"

static var _adj := {}          # hash of the faces -> adjacency (adj())
static var _adj_lock := Mutex.new()


# --- Making ---------------------------------------------------------------------------------------

## A new, empty object: neutral, level 2, every edge a line.
static func make(id: String, name := "", mats := PackedStringArray(["default"]), level := 2) -> Dictionary:
	var o := {"id": id, "name": name if name != "" else id.get_file(), "state": NEUTRAL, "level": clampi(level, 0, MAX_LEVEL), "smooth": false,
		"xf": Transform3D.IDENTITY, "p": PackedVector3Array(), "pf": PackedByteArray(), "f": PackedInt32Array(), "fm": PackedInt32Array(),
		"mats": PackedStringArray(mats), "e": {}, "mirror": 0, "bone": "", "part": "", "tags": PackedStringArray(), "gen": ""}
	if EC_SRC.on:
		EC_SRC.stamp(o)   # (Morpheas's Code pane open: where the code made it)
	return o


## A point added (its index).
static func add_point(o: Dictionary, at: Vector3, flags := 0) -> int:
	var p: PackedVector3Array = o["p"]
	var pf: PackedByteArray = o["pf"]
	p.append(at)
	pf.append(flags)
	o["p"] = p   # (packed arrays are values: put back)
	o["pf"] = pf
	return p.size() - 1


## A quad added on points a, b, c, d (counter-clockwise from outside), material slot `slot` (its index).
static func add_face(o: Dictionary, a: int, b: int, c: int, d: int, slot := 0) -> int:
	var f: PackedInt32Array = o["f"]
	var fm: PackedInt32Array = o["fm"]
	f.append_array(PackedInt32Array([a, b, c, d]))
	fm.append(slot)
	o["f"] = f
	o["fm"] = fm
	if o.get("fa") is PackedColorArray:
		var fa: PackedColorArray = o["fa"]
		fa.append(Color.WHITE)
		o["fa"] = fa
	if o.get("fuv") is PackedFloat32Array:
		var fuv: PackedFloat32Array = o["fuv"]
		fuv.append_array(PackedFloat32Array([0, 0, 1, 0, 1, 1, 0, 1]))
		o["fuv"] = fuv
	return face_count(o) - 1


static func face_count(o: Dictionary) -> int:
	return (o["f"] as PackedInt32Array).size() / 4


## Face `fi`'s 4 points.
static func face(o: Dictionary, fi: int) -> PackedInt32Array:
	return (o["f"] as PackedInt32Array).slice(fi * 4, fi * 4 + 4)


# --- N-gons (the knife's triangles and n-gons) ------------------------------------------------------------------

## How many n-gons (faces of 3 or 5+ corners) the object has.
static func ngon_count(o: Dictionary) -> int:
	var c: Variant = o.get("ngc")
	return (c as PackedInt32Array).size() if c is PackedInt32Array else 0


## Every face: the quads and the n-gons.
static func all_faces(o: Dictionary) -> int:
	return face_count(o) + ngon_count(o)


## The n-gons' corner lists, in order (n-gon g is face face_count(o) + g).
static func ngons(o: Dictionary) -> Array:
	var out: Array = []
	if ngon_count(o) == 0:
		return out
	var ng: PackedInt32Array = o["ng"]
	var at := 0
	for c in (o["ngc"] as PackedInt32Array):
		out.append(ng.slice(at, at + c))
		at += c
	return out


## Any face's corners (a quad's 4, an n-gon's all), counter-clockwise from outside.
static func ring(o: Dictionary, fi: int) -> PackedInt32Array:
	var nq := face_count(o)
	if fi < nq:
		return face(o, fi)
	var g := fi - nq
	var ngc: PackedInt32Array = o["ngc"]
	var at := 0
	for i in g:
		at += ngc[i]
	return (o["ng"] as PackedInt32Array).slice(at, at + ngc[g])


## Any face's material slot.
static func face_slot(o: Dictionary, fi: int) -> int:
	var nq := face_count(o)
	if fi < nq:
		return (o["fm"] as PackedInt32Array)[fi]
	return (o["ngm"] as PackedInt32Array)[fi - nq]


## A face of any corner count added (4: a quad in f; else an n-gon) - its face index (an n-gon's counts the quads
## first: added quads move every n-gon's index up by one).
static func add_poly(o: Dictionary, corners: PackedInt32Array, slot := 0) -> int:
	if corners.size() == 4:
		return add_face(o, corners[0], corners[1], corners[2], corners[3], slot)
	var ng: PackedInt32Array = o.get("ng", PackedInt32Array())
	var ngc: PackedInt32Array = o.get("ngc", PackedInt32Array())
	var ngm: PackedInt32Array = o.get("ngm", PackedInt32Array())
	ng.append_array(corners)
	ngc.append(corners.size())
	ngm.append(slot)
	o["ng"] = ng
	o["ngc"] = ngc
	o["ngm"] = ngm
	return all_faces(o) - 1


## Every face's corners (quads, then n-gons) - what adjacency and checks walk.
static func rings(o: Dictionary) -> Array:
	var out: Array = []
	var f: PackedInt32Array = o["f"]
	for fi in f.size() / 4:
		out.append(f.slice(fi * 4, fi * 4 + 4))
	out.append_array(ngons(o))
	return out


## A deep copy (safe to change).
static func copy(o: Dictionary) -> Dictionary:
	return o.duplicate(true)


# --- Edges ----------------------------------------------------------------------------------------

## The key of the edge between points a and b (the smaller first).
static func ekey(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


## The edge from a to b: {k, c, s}, its controls running from a to b (a plain line when it has no record).
static func edge(o: Dictionary, a: int, b: int) -> Dictionary:
	var r: Variant = (o["e"] as Dictionary).get(ekey(a, b))
	if not r is Dictionary:
		return {"k": LINE, "c": PackedVector3Array(), "s": 0}
	var c := PackedVector3Array(r.get("c", PackedVector3Array()))
	if a > b:
		c.reverse()
	return {"k": int(r.get("k", LINE)), "c": c, "s": int(r.get("s", 0))}


## The edge from a to b set (controls `c` running from a to b); a plain line with no flags: its record removed.
static func set_edge(o: Dictionary, a: int, b: int, k: int, c := PackedVector3Array(), s := 0) -> void:
	var key := ekey(a, b)
	if k == LINE and s == 0:
		(o["e"] as Dictionary).erase(key)
		return
	var cc := PackedVector3Array(c) if k != LINE else PackedVector3Array()
	if a > b:
		cc.reverse()
	(o["e"] as Dictionary)[key] = {"k": k, "c": cc, "s": s}


## Face `fi`'s side `s` (0..3) as a directed pair: corner s to corner s+1.
static func side(o: Dictionary, fi: int, s: int) -> Vector2i:
	var f: PackedInt32Array = o["f"]
	return Vector2i(f[fi * 4 + s], f[fi * 4 + (s + 1) % 4])


## Face `fi`'s edges' keys, in side order (a quad's 4, an n-gon's all).
static func face_edges(o: Dictionary, fi: int) -> Array:
	var out: Array = []
	var c := ring(o, fi)
	for s in c.size():
		out.append(ekey(c[s], c[(s + 1) % c.size()]))
	return out


## Every edge's key once (faces' sides; in face order).
static func edges(o: Dictionary) -> Array:
	return (adj(o)["edge_faces"] as Dictionary).keys()


# --- Adjacency ------------------------------------------------------------------------------------

## The object's adjacency (shared by everyone asking with the same faces: don't change it):
## {edge_faces: {Vector2i: PackedInt32Array faces}, point_faces: [PackedInt32Array a point],
##  point_edges: [PackedInt32Array - the points joined to each point]}.
static func adj(o: Dictionary) -> Dictionary:
	var f: PackedInt32Array = o["f"]
	var np := (o["p"] as PackedVector3Array).size()
	var h := hash([f, np, o.get("ng"), o.get("ngc")])
	_adj_lock.lock()
	var hit: Variant = _adj.get(h)
	_adj_lock.unlock()
	if hit is Dictionary:
		return hit
	var nat: RefCounted = NATIVE.make(&"AtrTopo")
	var got: Array = nat.adj([f, np, o.get("ng", PackedInt32Array()), o.get("ngc", PackedInt32Array())]) if nat != null else []
	var out := {"edge_faces": got[0], "point_faces": got[1], "point_edges": got[2]} if not got.is_empty() else _adj_made(o, np)
	_adj_lock.lock()
	if _adj.size() > 256:
		_adj.clear()
	_adj[h] = out
	_adj_lock.unlock()
	return out


## adj worked out (native/src/topo.cpp's the same, step for step - change both; tests/test_native_topo.gd).
static func _adj_made(o: Dictionary, np: int) -> Dictionary:
	var ef := {}
	var pfa: Array = []
	var pe: Array = []
	pfa.resize(np)
	pe.resize(np)
	for i in np:
		pfa[i] = PackedInt32Array()
		pe[i] = PackedInt32Array()
	var all := rings(o)
	for fi in all.size():
		var c: PackedInt32Array = all[fi]
		for s in c.size():
			var a := c[s]
			var b := c[(s + 1) % c.size()]
			if a < 0 or b < 0 or a >= np or b >= np:
				continue
			var k := ekey(a, b)
			if not ef.has(k):
				ef[k] = PackedInt32Array()
				var la: PackedInt32Array = pe[a]
				la.append(b)
				pe[a] = la
				var lb: PackedInt32Array = pe[b]
				lb.append(a)
				pe[b] = lb
			var l: PackedInt32Array = ef[k]
			l.append(fi)
			ef[k] = l
			if not (pfa[a] as PackedInt32Array).has(fi):
				var q: PackedInt32Array = pfa[a]
				q.append(fi)
				pfa[a] = q
	return {"edge_faces": ef, "point_faces": pfa, "point_edges": pe}


## Every edge on two faces (no open rim).
static func is_closed(o: Dictionary) -> bool:
	var ef: Dictionary = adj(o)["edge_faces"]
	for k in ef:
		if (ef[k] as PackedInt32Array).size() != 2:
			return false
	return true


## The edges on one face only (open rims).
static func rim_edges(o: Dictionary) -> Array:
	var ef: Dictionary = adj(o)["edge_faces"]
	return ef.keys().filter(func(k): return (ef[k] as PackedInt32Array).size() == 1)


## The point after b on the edge loop running a -> b (the one edge at b that shares no face with a-b - a regular
## point's opposite edge, or the next edge along an open rim); -1 when there's none or it isn't clear (a pole).
static func loop_next(o: Dictionary, a: int, b: int) -> int:
	var ad := adj(o)
	var ef: Dictionary = ad["edge_faces"]
	var mine: PackedInt32Array = ef.get(ekey(a, b), PackedInt32Array())
	var found := -1
	for x in (ad["point_edges"][b] as PackedInt32Array):
		if x == a:
			continue
		var fs: PackedInt32Array = ef.get(ekey(b, x), PackedInt32Array())
		var shares := false
		for fi in fs:
			if mine.has(fi):
				shares = true
				break
		if shares:
			continue
		if found != -1:
			return -1
		found = x
	return found


# --- Checking -------------------------------------------------------------------------------------

## What's wrong with `o` ("" - valid): its keys, faces of 4 distinct points (n-gons: 3 or 5+), at most 2 faces an edge, faces wound alike,
## no zero-length edge, edge records on edges that exist and well formed, the per-face / per-point arrays' sizes; a
## positive or negative object closed (after its mirror).
static func validate(o: Dictionary) -> String:
	for k in ["id", "p", "pf", "f", "fm", "mats", "e"]:
		if not o.has(k):
			return "no \"%s\"" % k
	if not o["p"] is PackedVector3Array or not o["f"] is PackedInt32Array or not o["fm"] is PackedInt32Array or not o["pf"] is PackedByteArray:
		return "p / pf / f / fm of the wrong type"
	if not o["e"] is Dictionary:
		return "e isn't a Dictionary"
	var p: PackedVector3Array = o["p"]
	var f: PackedInt32Array = o["f"]
	var np := p.size()
	if f.size() % 4 != 0:
		return "faces: %d indices, not 4 a face" % f.size()
	var nf := f.size() / 4
	if (o["pf"] as PackedByteArray).size() != np:
		return "pf: %d flags for %d points" % [(o["pf"] as PackedByteArray).size(), np]
	if (o["fm"] as PackedInt32Array).size() != nf:
		return "fm: %d slots for %d faces" % [(o["fm"] as PackedInt32Array).size(), nf]
	var nm := (o["mats"] as PackedStringArray).size() if o["mats"] is PackedStringArray else (o["mats"] as Array).size() if o["mats"] is Array else 0
	for fi in nf:
		var sl := (o["fm"] as PackedInt32Array)[fi]
		if sl < 0 or sl >= nm:
			return "face %d: material slot %d of %d" % [fi, sl, nm]
	var st := int(o.get("state", NEUTRAL))
	if st < NEUTRAL or st > NEGATIVE:
		return "state %d" % st
	var lv := int(o.get("level", 2))
	if lv < 0 or lv > MAX_LEVEL:
		return "level %d (0..%d)" % [lv, MAX_LEVEL]
	if o.has("fa") and o["fa"] != null and (o["fa"] as PackedColorArray).size() != nf:
		return "fa: %d colours for %d faces" % [(o["fa"] as PackedColorArray).size(), nf]
	if o.has("fuv") and o["fuv"] != null and (o["fuv"] as PackedFloat32Array).size() != nf * 8:
		return "fuv: %d numbers for %d faces (8 each)" % [(o["fuv"] as PackedFloat32Array).size(), nf]
	if o.has("wb") and o["wb"] != null and (o["wb"] as PackedInt32Array).size() != np * 4:
		return "wb: %d for %d points (4 each)" % [(o["wb"] as PackedInt32Array).size(), np]
	if o.has("ww") and o["ww"] != null and (o["ww"] as PackedFloat32Array).size() != np * 4:
		return "ww: %d for %d points (4 each)" % [(o["ww"] as PackedFloat32Array).size(), np]
	var ngn := ngon_count(o)
	if ngn > 0 or o.get("ng") != null or o.get("ngm") != null:
		if not o.get("ng") is PackedInt32Array or not o.get("ngc") is PackedInt32Array or not o.get("ngm") is PackedInt32Array:
			return "ng / ngc / ngm: all three, of the wrong type or missing"
		if (o["ngm"] as PackedInt32Array).size() != ngn:
			return "ngm: %d slots for %d n-gons" % [(o["ngm"] as PackedInt32Array).size(), ngn]
		var tot := 0
		for g in ngn:
			var cn := (o["ngc"] as PackedInt32Array)[g]
			if cn < 3 or cn == 4:
				return "n-gon %d: %d corners (3, or 5 and more - a quad belongs in f)" % [g, cn]
			tot += cn
			var sl := (o["ngm"] as PackedInt32Array)[g]
			if sl < 0 or sl >= nm:
				return "n-gon %d: material slot %d of %d" % [g, sl, nm]
		if tot != (o["ng"] as PackedInt32Array).size():
			return "ng: %d corners, the counts say %d" % [(o["ng"] as PackedInt32Array).size(), tot]
	var directed := {}
	var uses := {}
	var nat: RefCounted = NATIVE.make(&"AtrTopo")   # (every face right: said at once - else found, and said, here)
	var sound: bool = nat != null and int(nat.sound([p, f, o.get("ng", PackedInt32Array()), o.get("ngc", PackedInt32Array()), EPS])) == 1
	if sound:
		uses = adj(o)["edge_faces"]
	var all := rings(o) if not sound else []
	for fi in all.size():
		var c: PackedInt32Array = all[fi]
		var cn := c.size()
		for s in cn:
			var a := c[s]
			if a < 0 or a >= np:
				return "face %d: point %d of %d" % [fi, a, np]
		for s in cn:
			for t in range(s + 1, cn):
				if c[s] == c[t]:
					return "face %d: corners %d and %d are the same point" % [fi, s, t]
		for s in cn:
			var a := c[s]
			var b := c[(s + 1) % cn]
			if p[a].distance_to(p[b]) < EPS:
				return "face %d: a zero-length edge %d-%d" % [fi, a, b]
			var dk := Vector2i(a, b)
			if directed.has(dk):
				return "edge %d-%d: faces %d and %d wound alike (flip one)" % [a, b, directed[dk], fi]
			directed[dk] = fi
			var k := ekey(a, b)
			uses[k] = int(uses.get(k, 0)) + 1
			if int(uses[k]) > 2:
				return "edge %d-%d on more than 2 faces" % [k.x, k.y]
	for k in (o["e"] as Dictionary):
		if not k is Vector2i or k.x >= k.y:
			return "edge record %s: not a Vector2i(min, max)" % str(k)
		if not uses.has(k):
			return "edge record %d-%d: no face has that edge" % [k.x, k.y]
		var r: Variant = o["e"][k]
		if not r is Dictionary or not (r as Dictionary).get("c", PackedVector3Array()) is PackedVector3Array:
			return "edge record %d-%d: not {k, c, s}" % [k.x, k.y]
		var kind := int(r.get("k", LINE))
		var nc := (r.get("c", PackedVector3Array()) as PackedVector3Array).size()
		var flags := int(r.get("s", 0))
		if kind == BEZIER and nc % 3 != 2 and not (flags & AUTO and nc == 0):
			return "edge %d-%d: a Bezier path with %d controls (3n-1 for n spans)" % [k.x, k.y, nc]
		if kind == ARC and nc != 1:
			return "edge %d-%d: an arc with %d controls (1: a point on it)" % [k.x, k.y, nc]
		if kind == LINE and nc != 0:
			return "edge %d-%d: a line with controls" % [k.x, k.y]
		if kind < LINE or kind > ARC:
			return "edge %d-%d: kind %d" % [k.x, k.y, kind]
	if st != NEUTRAL:
		var m := mirrored(o) if int(o.get("mirror", 0)) != 0 else o
		if nf + ngn == 0 or not is_closed(m):
			return "a %s object must be closed (every edge on 2 faces)" % ("positive" if st == POSITIVE else "negative")
	return ""


# --- Keys -----------------------------------------------------------------------------------------

## What the mesh is made from, in a fixed order (no id, name, state, place, gen, eye or lock: identical cages share).
static func canonical(o: Dictionary) -> Array:
	var ek: Array = (o["e"] as Dictionary).keys()
	ek.sort()
	var es: Array = []
	for k in ek:
		var r: Dictionary = o["e"][k]
		es.append([k, int(r.get("k", 0)), r.get("c", PackedVector3Array()), int(r.get("s", 0))])
	var out: Array = [o["p"], o["pf"], o["f"], o["fm"], PackedStringArray(o["mats"]), es, int(o.get("level", 2)), bool(o.get("smooth", false)),
		int(o.get("mirror", 0)), str(o.get("bone", "")), o.get("fa"), o.get("fuv"), o.get("wb"), o.get("ww"), o.get("bones"),
		PackedStringArray(o.get("tags", PackedStringArray()))]
	if ngon_count(o) > 0:   # (n-gons only when there are some: every quad-only object's key stays as it was)
		out.append_array([o["ng"], o["ngc"], o["ngm"]])
	return out


## The object's key: md5 of its canonical bytes + the mesher's version (+ `salt`: the cache adds the material table's).
static func key(o: Dictionary, salt := "") -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(var_to_bytes(canonical(o)))
	ctx.update(("|%d|%s" % [mesher_v(), salt]).to_utf8_buffer())
	return ctx.finish().hex_encode()


## ec_mesher.gd's MESHER_V (0 while there's no mesher; read each time - a cached load - so a hot reload's new version
## counts at once).
static func mesher_v() -> int:
	var s: Script = load(MESHER) if ResourceLoader.exists(MESHER) else null
	return int(s.get_script_constant_map().get("MESHER_V", 0)) if s else 0


# --- Mirror and moves -----------------------------------------------------------------------------

## The object with its mirror made real (design §2.2): for each axis bit (X, then Y, then Z) the cage mirrored across
## the object's own plane - the new faces wound the other way (corner 0 kept), points within WELD of the plane welded
## onto it (their copies are themselves), faces lying in the plane not doubled. Its `mirror` 0. A copy.
static func mirrored(o: Dictionary) -> Dictionary:
	var out := copy(o)
	var bits := int(o.get("mirror", 0))
	out["mirror"] = 0
	for ax in 3:
		if bits & (1 << ax):
			_mirror_axis(out, ax)
	return out


static func _mirror_axis(o: Dictionary, ax: int) -> void:
	var p: PackedVector3Array = o["p"]
	var pf: PackedByteArray = o["pf"]
	var np := p.size()
	var on := PackedByteArray()
	on.resize(np)
	var to := PackedInt32Array()
	to.resize(np)
	var flip := Vector3.ONE
	flip[ax] = -1.0
	var has_w := o.get("wb") is PackedInt32Array and o.get("ww") is PackedFloat32Array
	var wb: PackedInt32Array = o["wb"] if has_w else PackedInt32Array()
	var ww: PackedFloat32Array = o["ww"] if has_w else PackedFloat32Array()
	for i in np:
		if absf(p[i][ax]) < WELD:
			var q := p[i]
			q[ax] = 0.0
			p[i] = q
			on[i] = 1
			to[i] = i
		else:
			to[i] = p.size()
			p.append(p[i] * flip)
			pf.append(pf[i])
			if has_w:
				wb.append_array(wb.slice(i * 4, i * 4 + 4))
				ww.append_array(ww.slice(i * 4, i * 4 + 4))
	o["p"] = p
	o["pf"] = pf
	if has_w:
		o["wb"] = wb
		o["ww"] = ww
	var f: PackedInt32Array = o["f"]
	var fm: PackedInt32Array = o["fm"]
	var has_fa := o.get("fa") is PackedColorArray
	var has_uv := o.get("fuv") is PackedFloat32Array
	var fa: PackedColorArray = o["fa"] if has_fa else PackedColorArray()
	var u: PackedFloat32Array = o["fuv"] if has_uv else PackedFloat32Array()
	var nf := f.size() / 4
	for fi in nf:
		var c := f.slice(fi * 4, fi * 4 + 4)
		if on[c[0]] and on[c[1]] and on[c[2]] and on[c[3]]:
			continue   # (in the plane: its own mirror image)
		f.append_array(PackedInt32Array([to[c[0]], to[c[3]], to[c[2]], to[c[1]]]))   # (wound the other way, corner 0 kept)
		fm.append(fm[fi])
		if has_fa:
			fa.append(fa[fi])
		if has_uv:
			for k in [0, 3, 2, 1]:
				u.append(u[fi * 8 + k * 2])
				u.append(u[fi * 8 + k * 2 + 1])
	o["f"] = f
	o["fm"] = fm
	if has_fa:
		o["fa"] = fa
	if has_uv:
		o["fuv"] = u
	var gs := ngons(o)
	for g in gs.size():
		var c: PackedInt32Array = gs[g]
		var all_on := true
		for q in c:
			all_on = all_on and on[q] == 1
		if all_on:
			continue
		var r := PackedInt32Array([to[c[0]]])   # (wound the other way, corner 0 kept)
		for q in range(c.size() - 1, 0, -1):
			r.append(to[c[q]])
		var ng: PackedInt32Array = o["ng"]
		var ngc: PackedInt32Array = o["ngc"]
		var ngm: PackedInt32Array = o["ngm"]
		ng.append_array(r)
		ngc.append(r.size())
		ngm.append(ngm[g])
		o["ng"] = ng
		o["ngc"] = ngc
		o["ngm"] = ngm
	var e: Dictionary = o["e"]
	for k in e.keys():
		if on[k.x] and on[k.y]:
			continue   # (along the plane: one edge)
		var r: Dictionary = e[k]
		var c := PackedVector3Array()
		for q in (r.get("c", PackedVector3Array()) as PackedVector3Array):
			c.append(q * flip)
		set_edge(o, to[k.x], to[k.y], int(r.get("k", LINE)), c, int(r.get("s", 0)))


## The object's points and edge controls moved by `t` (its `xf` kept). A copy.
static func moved(o: Dictionary, t: Transform3D) -> Dictionary:
	var out := copy(o)
	var p: PackedVector3Array = out["p"]
	for i in p.size():
		p[i] = t * p[i]
	out["p"] = p
	for k in (out["e"] as Dictionary):
		var c: PackedVector3Array = out["e"][k].get("c", PackedVector3Array())
		for i in c.size():
			c[i] = t * c[i]
		out["e"][k]["c"] = c
	return out


## Whether a and b have the same cage: as many points, the same faces (layer weights blend such objects).
static func same_cage(a: Dictionary, b: Dictionary) -> bool:
	return (a["p"] as PackedVector3Array).size() == (b["p"] as PackedVector3Array).size() and a["f"] == b["f"] and a.get("ng") == b.get("ng")
