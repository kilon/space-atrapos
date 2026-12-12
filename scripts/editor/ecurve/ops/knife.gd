extends RefCounted
## Knife (K; Shift+K right through - the user, 2026-12-10: "add a knife tool as well for all select modes but the knife
## tools only produces quad faces, no ngons or triangles, generate those quads automatically, bring back the old workflow
## for the knife tool"; 2026-12-12: "the knife tools restrictions are lifted now it can draw triangles and ngons"): a cut
## along points placed on the surface, the faces it crosses split - the shape drawn any, the result stored as quads only.
## A closed shape (a triangle, any n-gon): the path's last point is its first again (the same node); a path may cross
## itself; points may lie in faces, on edges, on vertices; a piece along an existing edge is simply nothing to cut.
##   run(o, sel, {path: [point...], eye: Vector3 (optional, object space), through: bool}) -> {o, sel, error}
##   A point: {v: int} a vertex | {e: Vector2i, t: float} on edge e, at arc-length share t from e.x | {f: int, uv: Vector2}
##   inside face f (its Coons patch: u along side 0, v along side 3). Each may carry its own `eye` (where it was placed
##   from): the cut to it lies in the plane through it, the point before and that eye - a straight line on the screen.
##   No eye: the plane through the two points along the surface's normal there.
## How the quads come (the golden rule - every face a quad):
##  1. The cut between two points: the plane crossing every edge (a crossing - a new point on that edge, on its curve,
##     shared by both its faces), the crossings paired up in each face along the plane's line, kept between the two points
##     (the wedge of the eye's lines through them); a piece stopping inside a face - an end point there. Only the piece
##     joined to the points over the faces turned to the eye - the surface they were placed on - unless `through`: every
##     piece in the wedge, the back too.
##  2. Each face then has some new points on each side. Opposite sides with as many (n0 == n2, n1 == n3): a grid of
##     (n0 + 1) x (n1 + 1) quads - straight across: 2 quads; points on all four sides: 4 round a centre. One point on each
##     of two neighbouring sides only (the cut turning that corner): 3 quads round an inner point (the corner's quad and
##     one either side; the inner point a point placed there, else just inside the cut). The cut ending inside a face:
##     points on its other sides through the end - the end a corner of the grid (4 quads round it).
##  3. Anything else is evened up: a side with fewer points than its opposite gets the missing ones (at the same shares),
##     and each new point lands on the face across that edge too - so the cut carries on round its ring, as a loop cut
##     does, till it meets the cut again, an open rim, or comes round. No face left with 5 corners, no T-junction.
##  4. New points inside a face sit on its surface (its Coons patch where the grid lines cross); new edges inside it
##     follow the surface (a curve through the patch - a line on a flat face); the cut edges are split, their shape kept.
##  5. A face the grid rules can't honour - a loop or two turns inside it, three cut lines meeting, cut lines crossing, a
##     turn with no point on any side, a pin with no room - is filled generally (knife_fill.gd): its patch (uv) cut by the
##     segments into regions (a planar arrangement, self-crossings included; loops and ends bridged to the sides), a
##     4-corner region stays a quad, odd regions paired along shared edges (a point at the edge's middle - or on the face's
##     side, which the evening-up carries to the neighbour face), every even one a fan or an inset ring of quads.
##     The cut's lines are edges of the result; inner points sit on the Coons patch.
## Refused: points off the object, a cut that can't get from one point to the next across the surface, one that changes
## nothing (along an edge, corner to corner), or one that would run on without end (over MAX_POINTS new points) - never
## for the shape drawn.
## The new selection: the cut's points. No class_name (loaded by path - ct_base.op_script).

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO
const ECC := U.ECC
const FILL := preload("res://scripts/editor/ecurve/ops/knife_fill.gd")
const K := U.K
## Samples along an edge looking for the plane's crossings.
const STEPS := 16
## Samples across a face looking for the wedge's sides.
const CLIP := 24
## An edge's share this near its end: the end (the vertex).
const XEPS := 0.002
const MAX_POINTS := 4000
## Each corner's (u, v) on a face's patch.
const CUV := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var path: Array = args.get("path", [])
	if path.size() < 2:
		return U.fail(o, sel, "Knife: place two points or more on the surface")
	if ECO.face_count(o) == 0:
		return U.fail(o, sel, "Knife: nothing to cut")
	var cut := {"nodes": {}, "on_edge": {}, "inner": {}, "segs": {}, "n": 0, "tol": _tol(o)}
	var keys: Array = []
	for i in path.size():
		# (the first point again - closing the shape: the same point, not a second one beside it)
		var k: String = keys[0] if i > 0 and path[i] is Dictionary and _same_spec(path[i], path[0]) else _click(o, cut, path[i], i)
		if k == "":
			return U.fail(o, sel, "Knife: point %d isn't on the object" % (i + 1))
		keys.append(k)
	var through := bool(args.get("through", false))
	for i in path.size() - 1:
		if keys[i] == keys[i + 1]:
			continue
		var pb: Variant = path[i + 1]
		var eye: Variant = (pb as Dictionary).get("eye", args.get("eye")) if pb is Dictionary else args.get("eye")
		var err := _piece(o, cut, keys[i], keys[i + 1], eye, through, i)
		if err != "":
			return U.fail(o, sel, err)
	if (cut["segs"] as Dictionary).is_empty():
		return U.fail(o, sel, "Knife: nothing to cut - the points lie along an edge, or across a face's corners")
	return _resolve(o, sel, cut)


# --- the surface ----------------------------------------------------------------------------------------------------

## The point at arc-length share x along edge a -> b (on its curve).
static func edge_at(o: Dictionary, a: int, b: int, x: float) -> Vector3:
	var p: PackedVector3Array = o["p"]
	var e := ECC.of(o, a, b)
	if int(e["k"]) == ECC.LINE:
		return p[a].lerp(p[b], x)
	return ECC.point(e, p[a], p[b], ECC.t_at(e, p[a], p[b], x))


## Face fi's Coons patch at (u, v): u along side 0 (corner 0 -> 1), v along side 3 (corner 0 -> 3) - as the mesher
## lays it out.
static func coons(o: Dictionary, fi: int, uv: Vector2) -> Vector3:
	var f: PackedInt32Array = o["f"]
	var p: PackedVector3Array = o["p"]
	var c0 := f[fi * 4]
	var c1 := f[fi * 4 + 1]
	var c2 := f[fi * 4 + 2]
	var c3 := f[fi * 4 + 3]
	var u := uv.x
	var v := uv.y
	var C0 := edge_at(o, c0, c1, u)
	var C1 := edge_at(o, c3, c2, u)
	var D0 := edge_at(o, c0, c3, v)
	var D1 := edge_at(o, c1, c2, v)
	return C0 * (1.0 - v) + C1 * v + D0 * (1.0 - u) + D1 * u \
		- (p[c0] * ((1.0 - u) * (1.0 - v)) + p[c1] * (u * (1.0 - v)) + p[c3] * ((1.0 - u) * v) + p[c2] * (u * v))


## A face side's share xs (from corner s) as (u, v); and back: the share of side s at (u, v).
static func side_uv(s: int, xs: float) -> Vector2:
	match s:
		0:
			return Vector2(xs, 0.0)
		1:
			return Vector2(1.0, xs)
		2:
			return Vector2(1.0 - xs, 1.0)
	return Vector2(0.0, 1.0 - xs)


static func _proj(s: int, uv: Vector2) -> float:
	match s:
		0:
			return uv.x
		1:
			return uv.y
		2:
			return 1.0 - uv.x
	return 1.0 - uv.y


static func _same_spec(a: Dictionary, b: Dictionary) -> bool:
	if a.has("f") and b.has("f"):
		return int(a["f"]) == int(b["f"]) and (a.get("uv", Vector2(0.5, 0.5)) as Vector2).distance_to(b.get("uv", Vector2(0.5, 0.5))) < 1e-4
	return false


static func _tol(o: Dictionary) -> float:
	var p: PackedVector3Array = o["p"]
	if p.is_empty():
		return 1e-6
	var b := AABB(p[0], Vector3.ZERO)
	for q in p:
		b = b.expand(q)
	return maxf(b.size.length(), 1e-3) * 1e-5


# --- the cut's nodes ------------------------------------------------------------------------------------------------

## A placed point registered as a node: its key ("" - not on the object).
static func _click(o: Dictionary, cut: Dictionary, pt: Variant, i: int) -> String:
	if not pt is Dictionary:
		return ""
	var d: Dictionary = pt
	var p: PackedVector3Array = o["p"]
	if d.has("v"):
		var v := int(d["v"])
		return _vnode(o, cut, v) if v >= 0 and v < p.size() else ""
	if d.has("e"):
		var e: Vector2i = d["e"]
		var t := float(d.get("t", 0.5))
		if e.x > e.y:
			e = Vector2i(e.y, e.x)
			t = 1.0 - t
		if not (ECO.adj(o)["edge_faces"] as Dictionary).has(e):
			return ""
		if t <= XEPS:
			return _vnode(o, cut, e.x)
		if t >= 1.0 - XEPS:
			return _vnode(o, cut, e.y)
		return _enode(o, cut, e, t)
	if d.has("f"):
		var fi := int(d["f"])
		if fi < 0 or fi >= ECO.face_count(o):
			return ""
		var uv: Vector2 = d.get("uv", Vector2(0.5, 0.5))
		uv = uv.clamp(Vector2(0.01, 0.01), Vector2(0.99, 0.99))
		var key := "c:%d" % i
		cut["nodes"][key] = {"k": "i", "f": fi, "uv": uv, "pos": coons(o, fi, uv), "click": true}
		if not (cut["inner"] as Dictionary).has(fi):
			cut["inner"][fi] = []
		(cut["inner"][fi] as Array).append(key)
		return key
	return ""


static func _vnode(o: Dictionary, cut: Dictionary, v: int) -> String:
	var key := "v:%d" % v
	if not (cut["nodes"] as Dictionary).has(key):
		cut["nodes"][key] = {"k": "v", "i": v, "pos": (o["p"] as PackedVector3Array)[v]}
	return key


## The node at share x of edge k (canonical: from k.x) - one already within a little of it is that one.
static func _enode(o: Dictionary, cut: Dictionary, k: Vector2i, x: float) -> String:
	var on: Dictionary = cut["on_edge"]
	for key in on.get(k, []):
		if absf(float(cut["nodes"][key]["x"]) - x) < 2e-3:
			return key
	cut["n"] = int(cut["n"]) + 1
	var key := "e:%d" % int(cut["n"])
	cut["nodes"][key] = {"k": "e", "e": k, "x": x, "pos": edge_at(o, k.x, k.y, x)}
	if not on.has(k):
		on[k] = []
	(on[k] as Array).append(key)
	return key


## A piece's end inside face fi at uv: a placed point of this piece in that face near it is that point.
static func _inode(o: Dictionary, cut: Dictionary, fi: int, uv: Vector2, near: Array) -> String:
	var best := ""
	var bd := 0.3
	for key in near:
		var nd: Dictionary = cut["nodes"][key]
		if str(nd["k"]) == "i" and int(nd["f"]) == fi:
			var d := (nd["uv"] as Vector2).distance_to(uv)
			if d < bd:
				bd = d
				best = key
	if best != "":
		return best
	cut["n"] = int(cut["n"]) + 1
	var key := "i:%d" % int(cut["n"])
	uv = uv.clamp(Vector2(0.01, 0.01), Vector2(0.99, 0.99))
	cut["nodes"][key] = {"k": "i", "f": fi, "uv": uv, "pos": coons(o, fi, uv)}
	if not (cut["inner"] as Dictionary).has(fi):
		cut["inner"][fi] = []
	(cut["inner"][fi] as Array).append(key)
	return key


## The surface's normal at a node (no eye: the plane stands on it).
static func _normal_at(o: Dictionary, nd: Dictionary) -> Vector3:
	var faces := PackedInt32Array()
	match str(nd["k"]):
		"i":
			faces.append(int(nd["f"]))
		"e":
			var k: Vector2i = nd["e"]
			faces = (ECO.adj(o)["edge_faces"] as Dictionary).get(k, PackedInt32Array())
		"v":
			faces = ECO.adj(o)["point_faces"][int(nd["i"])]
	var n := Vector3.ZERO
	for fi in faces:
		n += U.normal(o, fi).normalized()
	return n


# --- one piece: from a point to the next ----------------------------------------------------------------------------

static func _piece(o: Dictionary, cut: Dictionary, ka: String, kb: String, eye: Variant, through: bool, i: int) -> String:
	var na: Dictionary = cut["nodes"][ka]
	var nb: Dictionary = cut["nodes"][kb]
	var A: Vector3 = na["pos"]
	var B: Vector3 = nb["pos"]
	var tol: float = cut["tol"]
	if A.distance_to(B) < tol * 10.0:
		return ""
	var n: Vector3
	var has_eye := eye is Vector3
	if has_eye:
		n = (A - (eye as Vector3)).cross(B - (eye as Vector3))
	else:
		n = (B - A).cross(_normal_at(o, na) + _normal_at(o, nb))
	if str(na["k"]) == "i" and str(nb["k"]) == "i" and int(na["f"]) == int(nb["f"]):
		# (two points in one face: the cut between them is that segment - no plane to find, however close they are)
		var kk := "%d|%s|%s" % [int(na["f"]), ka if ka < kb else kb, kb if ka < kb else ka]
		cut["segs"][kk] = [int(na["f"]), ka, kb]
		return ""
	if n.length() < 1e-12:
		return "Knife: points %d and %d are in line with the view - turn it a little" % [i + 1, i + 2]
	n = n.normalized()
	var wedge := func(x: Vector3) -> float:
		if has_eye:
			var e: Vector3 = eye
			var da := (A - e).normalized()
			var db := (B - e).normalized()
			var dx := (x - e).normalized()
			if dx.dot(da + db) <= 0.0:
				return -1.0
			return minf(n.dot(da.cross(dx)), n.dot(dx.cross(db)))
		var dir := (B - A)
		var l2 := dir.length_squared()
		return minf((x - A).dot(dir) / l2, (B - x).dot(dir) / l2)
	var p: PackedVector3Array = o["p"]
	var f: PackedInt32Array = o["f"]
	# (where the plane crosses each edge: shares along it, from its key's first point)
	var onp := {}
	for v in p.size():
		if absf(n.dot(p[v] - A)) <= tol:
			onp[v] = true
	var cross := {}
	for k: Vector2i in (ECO.adj(o)["edge_faces"] as Dictionary):
		var xs := _crossings(o, k, n, A, tol, onp)
		if not xs.is_empty():
			cross[k] = xs
	var near: Array = [ka, kb]
	var segs: Array = []
	for fi in ECO.face_count(o):
		if has_eye and not through and U.normal(o, fi).dot((eye as Vector3) - U.centre(o, fi)) <= 0.0:
			continue   # (seen from the eye, only the faces turned to it: the surface the points were placed on)
		var c := f.slice(fi * 4, fi * 4 + 4)
		var on_c: Array = []
		for s in 4:
			if onp.has(c[s]):
				on_c.append(s)
		if on_c.size() >= 3:
			continue   # (the face lies in the plane)
		var skip := {}
		if on_c.size() == 2 and (absi(int(on_c[0]) - int(on_c[1])) == 1 or absi(int(on_c[0]) - int(on_c[1])) == 3):
			skip[on_c[0]] = true   # (the cut along this face's side: nothing to cut here)
			skip[on_c[1]] = true
		var items: Array = []   # [key, uv, pos]
		for s in 4:
			if onp.has(c[s]) and not skip.has(s):
				items.append([_vnode(o, cut, c[s]), CUV[s], p[c[s]]])
			var k := ECO.ekey(c[s], c[(s + 1) % 4])
			for x: float in cross.get(k, []):
				var xs: float = x if c[s] == k.x else 1.0 - x
				var key := _enode(o, cut, k, x)
				items.append([key, side_uv(s, xs), cut["nodes"][key]["pos"]])
		if items.size() < 2:
			continue
		var nf := U.normal(o, fi)
		var L := n.cross(nf)
		if L.length() < 1e-9:
			continue
		items.sort_custom(func(a, b): return L.dot(a[2]) < L.dot(b[2]))
		var holds := false   # (a placed point of this piece inside this face)
		for key in near:
			var nd: Dictionary = cut["nodes"][key]
			holds = holds or (str(nd["k"]) == "i" and int(nd["f"]) == fi)
		for j in range(0, items.size() - 1, 2):
			var a: Array = items[j]
			var b: Array = items[j + 1]
			if a[0] == b[0]:
				continue
			for run: Array in _clip(o, cut, fi, a, b, wedge, holds, near):
				segs.append([fi, run[0], run[1]])
	if segs.is_empty():
		if _along_edge(o, na, nb):
			return ""   # (a piece of a shape drawn along an existing edge: nothing to cut there)
		return "" if through else "Knife: no way across the surface from point %d to point %d (along an edge? across a gap?)" % [i + 1, i + 2]
	if not through:
		# (only the piece joined to the points placed: the surface they're on)
		var nb_of := {}
		for s: Array in segs:
			for pr in [[s[1], s[2]], [s[2], s[1]]]:
				if not nb_of.has(pr[0]):
					nb_of[pr[0]] = []
				(nb_of[pr[0]] as Array).append(pr[1])
		var seen := {ka: true}
		var todo: Array = [ka]
		while not todo.is_empty():
			var q: String = todo.pop_back()
			for r in nb_of.get(q, []):
				if not seen.has(r):
					seen[r] = true
					todo.append(r)
		if not seen.has(kb):
			return "Knife: no way across the surface from point %d to point %d (along an edge? across a gap?)" % [i + 1, i + 2]
		segs = segs.filter(func(s): return seen.has(s[1]))
	for s: Array in segs:
		var a: String = s[1]
		var b: String = s[2]
		var key := "%d|%s|%s" % [s[0], a if a < b else b, b if a < b else a]
		cut["segs"][key] = s
	return ""


## Both nodes on one existing edge (or a vertex pair joined by one): the piece between them runs along it.
static func _along_edge(o: Dictionary, na: Dictionary, nb: Dictionary) -> bool:
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	var ka := str(na["k"])
	var kb := str(nb["k"])
	if ka == "v" and kb == "v":
		return ef.has(ECO.ekey(int(na["i"]), int(nb["i"])))
	if ka == "e" and kb == "e":
		return na["e"] == nb["e"]
	if ka == "e" and kb == "v":
		return (na["e"] as Vector2i).x == int(nb["i"]) or (na["e"] as Vector2i).y == int(nb["i"])
	if ka == "v" and kb == "e":
		return (nb["e"] as Vector2i).x == int(na["i"]) or (nb["e"] as Vector2i).y == int(na["i"])
	return false


## Shares along edge k (from k.x) where the plane (normal n through A) crosses it - not at its ends (those are the
## vertices on the plane, `onp`; a crossing that near an end marks that vertex so).
static func _crossings(o: Dictionary, k: Vector2i, n: Vector3, A: Vector3, tol: float, onp: Dictionary) -> Array:
	var p: PackedVector3Array = o["p"]
	var e := ECC.of(o, k.x, k.y)
	var line := int(e["k"]) == ECC.LINE
	var pts := PackedVector3Array([p[k.x], p[k.y]]) if line else ECC.sample(e, p[k.x], p[k.y], STEPS)
	var m := pts.size() - 1
	var d := PackedFloat32Array()
	for q in pts:
		var dd := n.dot(q - A)
		d.append(0.0 if absf(dd) <= tol else dd)
	var out: Array = []
	for j in m:
		var x0 := float(j) / m
		var x1 := float(j + 1) / m
		if j > 0 and d[j] == 0.0 and (d[j - 1] * d[j + 1] < 0.0):
			out.append(x0)
			continue
		if d[j] * d[j + 1] >= 0.0:
			continue
		var lo := x0
		var hi := x1
		var dlo := d[j]
		for it in 30:
			var mid := (lo + hi) * 0.5
			var dm := n.dot(edge_at(o, k.x, k.y, mid) - A)
			if (dm < 0.0) == (dlo < 0.0):
				lo = mid
				dlo = dm
			else:
				hi = mid
		var x := (lo + hi) * 0.5
		if x <= XEPS:
			onp[k.x] = true
		elif x >= 1.0 - XEPS:
			onp[k.y] = true
		else:
			out.append(x)
	return out


## The pair a - b ([key, uv, pos]) across face fi kept where it's inside the wedge: [[key, key]...] - a piece stopping
## inside the face ends at a node there.
static func _clip(o: Dictionary, cut: Dictionary, fi: int, a: Array, b: Array, wedge: Callable, holds: bool, near: Array) -> Array:
	var wt := -1e-4
	var ia: bool = float(wedge.call(a[2])) >= wt
	var ib: bool = float(wedge.call(b[2])) >= wt
	if not holds:
		if ia and ib:
			return [[a[0], b[0]]]
		if not ia and not ib:
			return []
	var uva: Vector2 = a[1]
	var uvb: Vector2 = b[1]
	var ins: Array = []
	for j in CLIP + 1:
		if j == 0:
			ins.append(ia)
		elif j == CLIP:
			ins.append(ib)
		else:
			ins.append(float(wedge.call(coons(o, fi, uva.lerp(uvb, float(j) / CLIP)))) >= wt)
	var edge_s := func(j_out: int, j_in: int) -> Vector2:
		var lo := float(j_out) / CLIP
		var hi := float(j_in) / CLIP
		for it in 20:
			var mid := (lo + hi) * 0.5
			if float(wedge.call(coons(o, fi, uva.lerp(uvb, mid)))) >= wt:
				hi = mid
			else:
				lo = mid
		return uva.lerp(uvb, (lo + hi) * 0.5)
	var out: Array = []
	var j := 0
	while j <= CLIP:
		if not ins[j]:
			j += 1
			continue
		var j0 := j
		while j + 1 <= CLIP and ins[j + 1]:
			j += 1
		var j1 := j
		j += 1
		if j1 == j0:
			continue
		var k0: String = a[0] if j0 == 0 else _inode(o, cut, fi, edge_s.call(j0 - 1, j0), near)
		var k1: String = b[0] if j1 == CLIP else _inode(o, cut, fi, edge_s.call(j1 + 1, j1), near)
		if k0 != k1:
			out.append([k0, k1])
	return out


# --- the quads ------------------------------------------------------------------------------------------------------

static func _resolve(o: Dictionary, sel: Dictionary, cut: Dictionary) -> Dictionary:
	var nodes: Dictionary = cut["nodes"]
	var f: PackedInt32Array = o["f"]
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	var deg := {}
	var partner := {}
	for s: Array in (cut["segs"] as Dictionary).values():
		for pr in [[s[1], s[2]], [s[2], s[1]]]:
			deg[pr[0]] = int(deg.get(pr[0], 0)) + 1
			partner[pr[0]] = pr[1]
	# (every edge's new points: shares from its key's first point, ascending)
	var elist := {}
	for key: String in deg:
		var nd: Dictionary = nodes[key]
		if str(nd["k"]) == "e":
			_add_x(elist, nd["e"], float(nd["x"]))
	# (an end inside a face: points on the face's other sides through it - it'll be a corner of the grid there)
	var gen := _structural(o, cut)   # faces the grid rules can't honour: filled generally (knife_fill.gd)
	var pins := {}   # face -> [[target uv, uv, key]...]
	var bends := {}  # face -> [[uv, key]...] (a placed point the cut runs through: a corner turn's inner point)
	for key: String in deg:
		var nd: Dictionary = nodes[key]
		if str(nd["k"]) != "i":
			continue
		var fi := int(nd["f"])
		if gen.has(fi):
			continue
		var uv: Vector2 = nd["uv"]
		if int(deg[key]) != 1:
			if not bends.has(fi):
				bends[fi] = []
			(bends[fi] as Array).append([uv, key])
			continue
		var pn: Dictionary = nodes[partner[key]]
		var sides := [0, 1, 2, 3]
		var target := uv
		match str(pn["k"]):
			"e":
				var ps := _side_of_edge(f, fi, pn["e"])
				if ps >= 0:
					sides.erase(ps)
			"i":
				var puv: Vector2 = pn["uv"]
				if absf(puv.x - uv.x) >= absf(puv.y - uv.y):
					target = Vector2(uv.x, (uv.y + puv.y) * 0.5)
				else:
					target = Vector2((uv.x + puv.x) * 0.5, uv.y)
		for s: int in sides:
			var k := ECO.ekey(f[fi * 4 + s], f[fi * 4 + (s + 1) % 4])
			var xs := _proj(s, target)
			_add_x(elist, k, xs if f[fi * 4 + s] == k.x else 1.0 - xs)
		if not pins.has(fi):
			pins[fi] = []
		(pins[fi] as Array).append([target, uv, key])
	# (evened up: each face's opposite sides with as many points - or a corner turn - the new ones carried on across)
	var queue: Array = []
	var queued := {}
	for k: Vector2i in elist:
		for fi in (ef.get(k, PackedInt32Array()) as PackedInt32Array):
			if not queued.has(fi):
				queued[fi] = true
				queue.append(fi)
	for fi in pins:
		if not queued.has(fi):
			queued[fi] = true
			queue.append(fi)
	for fi in gen:
		if not queued.has(fi):
			queued[fi] = true
			queue.append(fi)
	var touched := queued.duplicate()
	var added := 0
	var rounds := 0
	while true:
		while not queue.is_empty():
			var fi: int = queue.pop_back()
			queued.erase(fi)
			if gen.has(fi):
				continue
			var sd := _sides(f, fi, elist)
			var cnt := [(sd[0] as Array).size(), (sd[1] as Array).size(), (sd[2] as Array).size(), (sd[3] as Array).size()]
			if cnt[0] == cnt[2] and cnt[1] == cnt[3]:
				continue
			if _corner(cnt) >= 0 and not pins.has(fi):
				continue
			for s in 2:
				if cnt[s] == cnt[s + 2]:
					continue
				var big := s if cnt[s] > cnt[s + 2] else s + 2
				var small := s + 2 if big == s else s
				var bl := _common(sd[big], big)
				var sl := _common(sd[small], small)
				for val: float in _fill(bl, sl):
					var xs: float = val if small < 2 else 1.0 - val
					var k := ECO.ekey(f[fi * 4 + small], f[fi * 4 + (small + 1) % 4])
					_add_x(elist, k, xs if f[fi * 4 + small] == k.x else 1.0 - xs)
					added += 1
					for g in (ef.get(k, PackedInt32Array()) as PackedInt32Array):
						touched[g] = true
						if g != fi and not queued.has(g):
							queued[g] = true
							queue.append(g)
			if added > MAX_POINTS:
				return U.fail(o, sel, "Knife: refused - the cut would run on without end (over %d new points)" % MAX_POINTS)
		# (a face the grid can't honour - a pin with no room, a corner turn with a pin: filled generally from now on)
		var more := false
		for fi: int in touched.keys():
			if gen.has(fi):
				continue
			var sd := _sides(f, fi, elist)
			var cnt := [(sd[0] as Array).size(), (sd[1] as Array).size(), (sd[2] as Array).size(), (sd[3] as Array).size()]
			var np := (pins.get(fi, []) as Array).size()
			var bad := false
			if cnt[0] == cnt[2] and cnt[1] == cnt[3]:
				bad = np > (cnt[0] as int) * (cnt[1] as int)
			else:
				bad = not (_corner(cnt) >= 0 and np == 0 and (bends.get(fi, []) as Array).size() <= 1)
			if bad:
				gen[fi] = true
				more = true
		# (each general face planned: the points it asks of its sides, carried to the faces across them)
		for fi: int in gen.keys():
			touched[fi] = true
			var pl := _plan_face(o, cut, fi, _sides(f, fi, elist))
			if pl.has("error"):
				return U.fail(o, sel, "Knife: refused - face %d: %s" % [fi, pl["error"]])
			for nd: Array in pl.get("need", []):
				var k := ECO.ekey(f[fi * 4 + int(nd[0])], f[fi * 4 + (int(nd[0]) + 1) % 4])
				var xs: float = nd[1]
				_add_x(elist, k, xs if f[fi * 4 + int(nd[0])] == k.x else 1.0 - xs)
				added += 1
				more = true
				for g in (ef.get(k, PackedInt32Array()) as PackedInt32Array):
					touched[g] = true
					if not queued.has(g):
						queued[g] = true
						queue.append(g)
		rounds += 1
		if (not more and queue.is_empty()) or rounds > 200 or added > MAX_POINTS:
			break
	if added > MAX_POINTS:
		return U.fail(o, sel, "Knife: refused - the cut would run on without end (over %d new points)" % MAX_POINTS)
	return _build(o, sel, cut, elist, touched, pins, bends, gen)


static func _add_x(elist: Dictionary, k: Vector2i, x: float) -> void:
	if not elist.has(k):
		elist[k] = []
	var l: Array = elist[k]
	for y in l:
		if absf(float(y) - x) < 1e-3:
			return
	l.append(x)
	l.sort()


static func _side_of_edge(f: PackedInt32Array, fi: int, k: Vector2i) -> int:
	for s in 4:
		if ECO.ekey(f[fi * 4 + s], f[fi * 4 + (s + 1) % 4]) == k:
			return s
	return -1


## Face fi's sides' new points: [4 Arrays of shares from each side's first corner, ascending].
static func _sides(f: PackedInt32Array, fi: int, elist: Dictionary) -> Array:
	var out: Array = []
	for s in 4:
		var a := f[fi * 4 + s]
		var k := ECO.ekey(a, f[fi * 4 + (s + 1) % 4])
		var l: Array = []
		for x in elist.get(k, []):
			l.append(float(x) if a == k.x else 1.0 - float(x))
		l.sort()
		out.append(l)
	return out


## The shares of side s in the face's common run (sides 0 and 2 both along u, 1 and 3 both along v), ascending.
static func _common(l: Array, s: int) -> Array:
	var out: Array = l.map(func(x): return float(x) if s < 2 else 1.0 - float(x))
	out.sort()
	return out


## One point on each of two neighbouring sides, none on the others: the first of the two (else -1).
static func _corner(cnt: Array) -> int:
	for s in 4:
		if cnt[s] == 1 and cnt[(s + 1) % 4] == 1 and cnt[(s + 2) % 4] == 0 and cnt[(s + 3) % 4] == 0:
			return s
	return -1


## The values to add to `sl` (fewer) so it matches `bl` point for point: those of bl no point of sl answers (matched
## in order, nearest), kept between their neighbours.
static func _fill(bl: Array, sl: Array) -> Array:
	var n := bl.size()
	var m := sl.size()
	# (cost[i][j]: the first i of sl matched into the first j of bl)
	var cost: Array = []
	for i in m + 1:
		var row: Array = []
		row.resize(n + 1)
		row.fill(INF)
		cost.append(row)
	for j in n + 1:
		cost[0][j] = 0.0
	for i in range(1, m + 1):
		for j in range(i, n + 1):
			var skip: float = cost[i][j - 1]
			var take: float = cost[i - 1][j - 1] + absf(float(sl[i - 1]) - float(bl[j - 1]))
			cost[i][j] = minf(skip, take)
	var matched := {}
	var i := m
	var j := n
	while i > 0 and j > 0:
		if is_equal_approx(cost[i][j], cost[i][j - 1]) and j - 1 >= i:
			j -= 1
		else:
			matched[j - 1] = sl[i - 1]
			i -= 1
			j -= 1
	var fin: Array = []
	for q in n:
		fin.append(matched.get(q, null))
	var out: Array = []
	var q := 0
	while q < n:
		if fin[q] != null:
			q += 1
			continue
		var q0 := q
		while q < n and fin[q] == null:
			q += 1
		var lo: float = fin[q0 - 1] if q0 > 0 else 0.0
		var hi: float = fin[q] if q < n else 1.0
		var ok := true
		var last := lo
		for r in range(q0, q):
			var v := float(bl[r])
			ok = ok and v > last + 0.01 and v < hi - 0.01
			last = v
		for r in range(q0, q):
			var v: float = float(bl[r]) if ok else lo + (hi - lo) * float(r - q0 + 1) / float(q - q0 + 1)
			fin[r] = v
			out.append(v)
	return out


# --- faces the grid rules can't honour: the general fill ----------------------------------------------------------------

## Node `key`'s (u, v) on face fi (a vertex node: its corner; an edge node: its share on that side).
static func _node_uv(o: Dictionary, cut: Dictionary, fi: int, key: String) -> Vector2:
	var nd: Dictionary = cut["nodes"][key]
	var f: PackedInt32Array = o["f"]
	match str(nd["k"]):
		"i":
			return nd["uv"]
		"v":
			for j in 4:
				if f[fi * 4 + j] == int(nd["i"]):
					return CUV[j]
		"e":
			var s := _side_of_edge(f, fi, nd["e"])
			if s >= 0:
				var x: float = nd["x"]
				return side_uv(s, x if f[fi * 4 + s] == (nd["e"] as Vector2i).x else 1.0 - x)
	return Vector2(0.5, 0.5)


## The faces whose cut the grid rules can't honour by structure: a loop or two turns inside the face, a point where
## three cut lines meet, cut lines crossing each other there (a path that crosses itself).
static func _structural(o: Dictionary, cut: Dictionary) -> Dictionary:
	var by := {}   # face -> its segments
	for s: Array in (cut["segs"] as Dictionary).values():
		if not by.has(int(s[0])):
			by[int(s[0])] = []
		(by[int(s[0])] as Array).append(s)
	var out := {}
	for fi: int in by:
		var segs: Array = by[fi]
		var deg := {}
		for s: Array in segs:
			for kk: String in [s[1], s[2]]:
				deg[kk] = int(deg.get(kk, 0)) + 1
		var bends := 0
		for kk: String in deg:
			if str(cut["nodes"][kk]["k"]) == "i":
				if int(deg[kk]) >= 3:
					out[fi] = true
				elif int(deg[kk]) == 2:
					bends += 1
		var enodes := 0
		for kk: String in deg:
			enodes += 1 if str(cut["nodes"][kk]["k"]) == "e" else 0
		if bends >= 2 or (bends >= 1 and enodes == 0):
			out[fi] = true   # (a loop, two turns - or a turn with no point on any side: no grid to turn in)
		for i in segs.size():
			for j in range(i + 1, segs.size()):
				var a: Array = segs[i]
				var b: Array = segs[j]
				if a[1] == b[1] or a[1] == b[2] or a[2] == b[1] or a[2] == b[2]:
					continue
				var h := FILL._xseg(_node_uv(o, cut, fi, a[1]), _node_uv(o, cut, fi, a[2]), _node_uv(o, cut, fi, b[1]), _node_uv(o, cut, fi, b[2]))
				if not h.is_empty():
					out[fi] = true
	return out


## Face fi's general plan (knife_fill.gd) from its sides' points `sd` (_sides): the plan's result - its ring points are the sides
## points in order (corner 0 first), as _face lays them out.
static func _plan_face(o: Dictionary, cut: Dictionary, fi: int, sd: Array) -> Dictionary:
	var f: PackedInt32Array = o["f"]
	var ring: Array = []
	var base: Array = []
	for s in 4:
		base.append(ring.size())
		ring.append({"uv": CUV[s], "side": s, "share": 0.0})
		for x: float in sd[s]:
			ring.append({"uv": side_uv(s, x), "side": s, "share": x})
	var R := ring.size()
	var inner: Array = []
	var ids := {}
	var segs: Array = []
	for sg: Array in (cut["segs"] as Dictionary).values():
		if int(sg[0]) != fi:
			continue
		var pair: Array = []
		for kk: String in [sg[1], sg[2]]:
			var nd: Dictionary = cut["nodes"][kk]
			var id := -1
			match str(nd["k"]):
				"v":
					for j in 4:
						if f[fi * 4 + j] == int(nd["i"]):
							id = base[j]
				"e":
					var s := _side_of_edge(f, fi, nd["e"])
					if s >= 0:
						var x: float = nd["x"]
						var xs := x if f[fi * 4 + s] == (nd["e"] as Vector2i).x else 1.0 - x
						var bd := 1e9
						for r in R:
							if int(ring[r]["side"]) == s and absf(float(ring[r]["share"]) - xs) < bd:
								bd = absf(float(ring[r]["share"]) - xs)
								id = r
				"i":
					if not ids.has(kk):
						ids[kk] = R + inner.size()
						inner.append({"uv": nd["uv"], "key": kk})
					id = ids[kk]
			if id < 0:
				return {"error": "a cut point isn't on the face"}
			pair.append(id)
		segs.append(pair)
	return FILL.plan(ring, inner, segs)


## The cage made: the edges split at their new points, each touched face made into its quads.
static func _build(o: Dictionary, sel: Dictionary, cut: Dictionary, elist: Dictionary, touched: Dictionary, pins: Dictionary,
		bends: Dictionary, gen: Dictionary) -> Dictionary:
	var w := ECO.copy(o)
	var f0: PackedInt32Array = o["f"]
	var ids := {}   # edge key -> its points, k.x first, k.y last
	for k: Vector2i in elist:
		var xs: Array = elist[k]
		var cur := ECO.edge(w, k.x, k.y)
		var auto := int(cur["s"]) & ECC.AUTO
		var from := k.x
		var list := PackedInt32Array([k.x])
		var done := 0.0
		for x: float in xs:
			var rel := clampf((x - done) / maxf(1.0 - done, 1e-6), 1e-4, 1.0 - 1e-4)
			var pw: PackedVector3Array = w["p"]
			var sp := ECC.split(cur, pw[from], pw[k.y], rel)
			var at: Vector3 = edge_at(o, k.x, k.y, x) if auto else sp["point"]
			var m := _add_pt(w, at, k.x, k.y, x)
			var ed: Dictionary = sp["first"]
			ECO.set_edge(w, from, m, int(ed["k"]), ed["c"], int(ed["s"]))
			list.append(m)
			from = m
			cur = sp["second"]
			done = x
		(w["e"] as Dictionary).erase(k)
		ECO.set_edge(w, from, k.y, int(cur["k"]), cur["c"], int(cur["s"]))
		list.append(k.y)
		ids[k] = list
	var gone := {}
	var made := {}   # node key -> point
	for fi: int in touched:
		var r := _face(o, w, fi, ids, elist, pins.get(fi, []), bends.get(fi, []), made, cut, gen.has(fi))
		if r != "":
			return U.fail(o, sel, r)
		gone[fi] = true
	U.remove_faces(w, gone)
	U.drop_dead_edges(w)
	# (the new selection: the cut's points)
	var pts := PackedInt32Array()
	for key: String in cut["nodes"]:
		var nd: Dictionary = cut["nodes"][key]
		var id := -1
		match str(nd["k"]):
			"v":
				id = int(nd["i"])
			"e":
				var k: Vector2i = nd["e"]
				if elist.has(k):
					var xs: Array = elist[k]
					var best := 1e9
					for q in xs.size():
						var d := absf(float(xs[q]) - float(nd["x"]))
						if d < best and d < 1e-3:
							best = d
							id = (ids[k] as PackedInt32Array)[q + 1]
			"i":
				id = int(made.get(key, -1))
		if id >= 0 and not pts.has(id):
			pts.append(id)
	if f0.size() == (w["f"] as PackedInt32Array).size() and (w["p"] as PackedVector3Array).size() == (o["p"] as PackedVector3Array).size():
		return U.fail(o, sel, "Knife: nothing to cut")
	return U.checked(w, {"p": pts, "e": [], "f": PackedInt32Array()}, o, sel, "Knife")


## A point added at `at` (weights - if the object has them - from the nearer of a and b).
static func _add_pt(w: Dictionary, at: Vector3, a: int, b: int, x: float) -> int:
	var src := a if x < 0.5 else b
	var id := ECO.add_point(w, at)
	for key in ["wb", "ww"]:
		var arr: Variant = w.get(key)
		if arr is PackedInt32Array:
			var l: PackedInt32Array = arr
			l.append_array(l.slice(src * 4, src * 4 + 4))
			w[key] = l
		elif arr is PackedFloat32Array:
			var l: PackedFloat32Array = arr
			l.append_array(l.slice(src * 4, src * 4 + 4))
			w[key] = l
	return id


## Face fi (of `o`) made into its quads in `w`: a grid when its opposite sides have as many points, else a corner turn's
## 3 quads. "" - done; else why not.
static func _face(o: Dictionary, w: Dictionary, fi: int, ids: Dictionary, elist: Dictionary, pins: Array, bends: Array,
		made: Dictionary, cut: Dictionary, general := false) -> String:
	var f: PackedInt32Array = o["f"]
	var c := f.slice(fi * 4, fi * 4 + 4)
	var spts: Array = []   # each side's points, corner s first, corner s + 1 last
	var sxs: Array = []    # their shares from corner s
	for s in 4:
		var a := c[s]
		var k := ECO.ekey(a, c[(s + 1) % 4])
		var l: PackedInt32Array = ids.get(k, PackedInt32Array([k.x, k.y]))
		var xs: Array = [0.0]
		xs.append_array(elist.get(k, []))
		xs.append(1.0)
		if a != k.x:
			l = l.duplicate()
			l.reverse()
			xs = xs.map(func(x): return 1.0 - float(x))
			xs.reverse()
		spts.append(l)
		sxs.append(xs)
	var cnt := [(spts[0] as PackedInt32Array).size() - 2, (spts[1] as PackedInt32Array).size() - 2,
		(spts[2] as PackedInt32Array).size() - 2, (spts[3] as PackedInt32Array).size() - 2]
	var uv := {}     # point -> its (u, v) on this face
	var mask := {}   # point -> the sides it's on (bits)
	for s in 4:
		var l: PackedInt32Array = spts[s]
		for q in l.size():
			uv[l[q]] = side_uv(s, float(sxs[s][q]))
			mask[l[q]] = int(mask.get(l[q], 0)) | (1 << s)
	var quads: Array = []
	if general:
		var pl := _plan_face(o, cut, fi, _sides(f, fi, elist))
		if pl.has("error") or not pl.has("quads"):
			return "Knife: refused - face %d: %s" % [fi, pl.get("error", "its cut changed while it was laid out")]
		var rid: Array = []
		for s in 4:
			for q in (spts[s] as PackedInt32Array).size() - 1:
				rid.append((spts[s] as PackedInt32Array)[q])
		var pid: Array = []
		for vd: Dictionary in pl["verts"]:
			if int(vd["ring"]) >= 0:
				pid.append(rid[int(vd["ring"])])
			else:
				var np := _add_pt(w, coons(o, fi, vd["uv"]), c[0], c[0], 0.0)
				uv[np] = vd["uv"]
				mask[np] = 0
				if str(vd["key"]) != "":
					made[str(vd["key"])] = np
				pid.append(np)
		for q: Array in pl["quads"]:
			quads.append([pid[q[0]], pid[q[1]], pid[q[2]], pid[q[3]]])
	elif cnt[0] == cnt[2] and cnt[1] == cnt[3]:
		var nu: int = cnt[0] + 1   # (quads along u)
		var nv: int = cnt[1] + 1
		var bot: PackedInt32Array = spts[0]
		var top: PackedInt32Array = (spts[2] as PackedInt32Array).duplicate()
		top.reverse()
		var lef: PackedInt32Array = (spts[3] as PackedInt32Array).duplicate()
		lef.reverse()
		var rig: PackedInt32Array = spts[1]
		var G: Array = []   # [i][j] -> point
		var GUV: Array = []
		for i in nu + 1:
			var col: Array = []
			col.resize(nv + 1)
			var cuv: Array = []
			cuv.resize(nv + 1)
			G.append(col)
			GUV.append(cuv)
		for i in nu + 1:
			G[i][0] = bot[i]
			GUV[i][0] = uv[bot[i]]
			G[i][nv] = top[i]
			GUV[i][nv] = uv[top[i]]
		for j in nv + 1:
			G[0][j] = lef[j]
			GUV[0][j] = uv[lef[j]]
			G[nu][j] = rig[j]
			GUV[nu][j] = uv[rig[j]]
		for i in range(1, nu):
			for j in range(1, nv):
				var ub: float = (GUV[i][0] as Vector2).x
				var ut: float = (GUV[i][nv] as Vector2).x
				var vl: float = (GUV[0][j] as Vector2).y
				var vr: float = (GUV[nu][j] as Vector2).y
				var den := 1.0 - (ut - ub) * (vr - vl)
				var u := (ub + (ut - ub) * vl) / den if absf(den) > 1e-6 else (ub + ut) * 0.5
				var v := vl + (vr - vl) * u
				GUV[i][j] = Vector2(u, v)
		# (an end inside the face: the grid's inner point nearest it moved onto it)
		var pinned := {}
		for pn: Array in pins:
			var bi := -1
			var bj := -1
			var bd := INF
			for i in range(1, nu):
				for j in range(1, nv):
					var d := (GUV[i][j] as Vector2).distance_to(pn[0])
					if d < bd and not pinned.has(Vector2i(i, j)):
						bd = d
						bi = i
						bj = j
			if bi >= 0:
				pinned[Vector2i(bi, bj)] = pn[2]
				GUV[bi][bj] = pn[1]
		for i in range(1, nu):
			for j in range(1, nv):
				var q := _add_pt(w, coons(o, fi, GUV[i][j]), c[0], c[0], 0.0)
				G[i][j] = q
				uv[q] = GUV[i][j]
				mask[q] = 0
				if pinned.has(Vector2i(i, j)):
					made[pinned[Vector2i(i, j)]] = q
		for i in nu:
			for j in nv:
				quads.append([G[i][j], G[i + 1][j], G[i + 1][j + 1], G[i][j + 1]])
	else:
		var s := _corner(cnt)
		if s < 0 or not pins.is_empty():
			return "Knife: refused - face %d can't be made quads (%d, %d, %d, %d points on its sides)" % [fi, cnt[0], cnt[1], cnt[2], cnt[3]]
		var a := c[s]
		var b := c[(s + 1) % 4]
		var cc := c[(s + 2) % 4]
		var d := c[(s + 3) % 4]
		var P: int = (spts[s] as PackedInt32Array)[1]
		var Q: int = (spts[(s + 1) % 4] as PackedInt32Array)[1]
		var mid: Vector2 = ((uv[P] as Vector2) + (uv[Q] as Vector2)) * 0.5
		var muv: Vector2 = mid + (mid - (CUV[(s + 1) % 4] as Vector2)) * 0.35
		var bkey := ""
		var bd := 0.35
		for bn: Array in bends:
			var dd := (bn[0] as Vector2).distance_to(mid)
			if dd < bd:
				bd = dd
				muv = bn[0]
				bkey = bn[1]
		muv = muv.clamp(Vector2(0.02, 0.02), Vector2(0.98, 0.98))
		var M := _add_pt(w, coons(o, fi, muv), c[0], c[0], 0.0)
		uv[M] = muv
		mask[M] = 0
		if bkey != "":
			made[bkey] = M
		quads = [[P, b, Q, M], [a, P, M, d], [M, Q, cc, d]]
	# (the quads in, the face's own data on each; the new edges inside it along its surface)
	var slot := (o["fm"] as PackedInt32Array)[fi]
	var fuv: Variant = o.get("fuv")
	for qd: Array in quads:
		var nf := ECO.add_face(w, qd[0], qd[1], qd[2], qd[3], slot)
		K._copy_fa(w, fi, nf)
		if fuv is PackedFloat32Array and (fuv as PackedFloat32Array).size() >= fi * 8 + 8:
			var src: PackedFloat32Array = fuv
			var cuv := [Vector2(src[fi * 8], src[fi * 8 + 1]), Vector2(src[fi * 8 + 2], src[fi * 8 + 3]),
				Vector2(src[fi * 8 + 4], src[fi * 8 + 5]), Vector2(src[fi * 8 + 6], src[fi * 8 + 7])]
			var dst: PackedFloat32Array = w["fuv"]
			for q in 4:
				var t: Vector2 = uv[qd[q]]
				var m: Vector2 = cuv[0] * ((1.0 - t.x) * (1.0 - t.y)) + cuv[1] * (t.x * (1.0 - t.y)) + cuv[2] * (t.x * t.y) + cuv[3] * ((1.0 - t.x) * t.y)
				dst[nf * 8 + q * 2] = m.x
				dst[nf * 8 + q * 2 + 1] = m.y
			w["fuv"] = dst
		for q in 4:
			var x: int = qd[q]
			var y: int = qd[(q + 1) % 4]
			if int(mask[x]) & int(mask[y]):
				continue   # (on the face's side: the split edge, its shape kept)
			_inner_edge(o, w, fi, x, y, uv[x], uv[y])
	return ""


## The new edge x - y inside face fi along its surface: a curve through the patch's points at its thirds (a line when
## the patch is flat there).
static func _inner_edge(o: Dictionary, w: Dictionary, fi: int, x: int, y: int, ux: Vector2, uy: Vector2) -> void:
	var p: PackedVector3Array = w["p"]
	var P0 := p[x]
	var P3 := p[y]
	var q1 := coons(o, fi, ux.lerp(uy, 1.0 / 3.0))
	var q2 := coons(o, fi, ux.lerp(uy, 2.0 / 3.0))
	var dev := maxf(q1.distance_to(P0.lerp(P3, 1.0 / 3.0)), q2.distance_to(P0.lerp(P3, 2.0 / 3.0)))
	if dev <= P0.distance_to(P3) * 1e-3:
		return
	var r1 := q1 * 27.0 - P0 * 8.0 - P3
	var r2 := q2 * 27.0 - P0 - P3 * 8.0
	var c1 := (r1 * 2.0 - r2) / 18.0
	var c2 := (r2 * 2.0 - r1) / 18.0
	ECO.set_edge(w, x, y, ECO.BEZIER, PackedVector3Array([c1, c2]), 0)
