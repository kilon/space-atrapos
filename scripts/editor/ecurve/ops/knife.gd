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
## How the faces come (Blender's knife; 2026-12-14, the user: "Knife tool ... is still limited by the only quads rule, so it
## tries to generate quads, as i said previously i want the knife to be able to make triangles and ngons" - the quads-only
## rule's one exception: ECO ng / ngc / ngm, a face index past the quads an n-gon):
##  1. The cut between two points: the plane crossing every edge (a crossing - a new point on that edge, on its curve,
##     shared by both its faces), the crossings paired up in each face along the plane's line, kept between the two points
##     (the wedge of the eye's lines through them); a piece stopping inside a face - an end point there. Only the piece
##     joined to the points over the faces turned to the eye - the surface they were placed on - unless `through`: every
##     piece in the wedge, the back too. Quads and n-gons alike (an n-gon's patch: ec_ngon.gd's domain).
##  2. Only the faces the cut crosses are split - along the cut, into whatever it makes: a cut side to side, two faces; one
##     across a corner, a triangle and a 5-gon; a closed shape inside a face, that shape (a triangle, any n-gon) and the
##     faces round it (each of its corners bridged to the nearest side point it sees - a face can't hold a hole); a path
##     crossing itself, split where it crosses (knife_fill.arrange: the planar arrangement's regions, kept as they come).
##     A face of 4 corners is a quad, any other an n-gon. Nothing is evened up and nothing runs on round a ring.
##  3. A face beside the cut whose edge got a new point just gains it as a corner (a quad becomes a 5-gon): no T-junction.
##  4. New points inside a face sit on its surface (a quad's Coons patch, an n-gon's sub-quads); new edges inside it
##     follow the surface (a curve through the patch - a line on a flat face); the cut edges are split, their shape kept.
## Refused: points off the object, a cut that can't get from one point to the next across the surface, one that changes
## nothing (along an edge) - never for the shape drawn.
## The new selection: the cut's points. No class_name (loaded by path - ct_base.op_script).

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO
const ECC := U.ECC
const FILL := preload("res://scripts/editor/ecurve/ops/knife_fill.gd")
const NG := preload("res://scripts/world/ecurve/ec_ngon.gd")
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
	if ECO.all_faces(o) == 0:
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


## Face fi's surface at domain point uv: a quad's Coons patch at (u, v) - u along side 0 (corner 0 -> 1), v along side 3
## (corner 0 -> 3), as the mesher lays it out; an n-gon's (fi past the quads) at that point of its regular polygon
## (ec_ngon.gd).
static func coons(o: Dictionary, fi: int, uv: Vector2) -> Vector3:
	if fi >= ECO.face_count(o):
		return NG.point(o, ECO.ring(o, fi), uv)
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


## Domain point uv kept a little inside face fi's domain (a quad's square, an n-gon's polygon).
static func _inside(o: Dictionary, fi: int, uv: Vector2) -> Vector2:
	if fi < ECO.face_count(o):
		return uv.clamp(Vector2(0.01, 0.01), Vector2(0.99, 0.99))
	var k := ECO.ring(o, fi).size()
	var hit := NG.dom_sub(k, uv)
	return NG.sub_dom(k, int(hit[0]), (hit[1] as Vector2).clamp(Vector2(0.02, 0.02), Vector2(1.0, 1.0)))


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
		if fi < 0 or fi >= ECO.all_faces(o):
			return ""
		var uv: Vector2 = d.get("uv", Vector2(0.5, 0.5))
		uv = _inside(o, fi, uv)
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
	uv = _inside(o, fi, uv)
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
	for fi in ECO.all_faces(o):
		if has_eye and not through and U.normal(o, fi).dot((eye as Vector3) - U.centre(o, fi)) <= 0.0:
			continue   # (seen from the eye, only the faces turned to it: the surface the points were placed on)
		var c := ECO.ring(o, fi)
		var nc := c.size()
		var dc := NG.dom_corners(nc)
		var on_c: Array = []
		for s in nc:
			if onp.has(c[s]):
				on_c.append(s)
		if on_c.size() == nc or (nc == 4 and on_c.size() >= 3):
			continue   # (the face lies in the plane)
		var skip := {}
		if on_c.size() == 2 and (absi(int(on_c[0]) - int(on_c[1])) == 1 or absi(int(on_c[0]) - int(on_c[1])) == nc - 1):
			skip[on_c[0]] = true   # (the cut along this face's side: nothing to cut here)
			skip[on_c[1]] = true
		var items: Array = []   # [key, uv, pos]
		for s in nc:
			if onp.has(c[s]) and not skip.has(s):
				items.append([_vnode(o, cut, c[s]), dc[s], p[c[s]]])
			var k := ECO.ekey(c[s], c[(s + 1) % nc])
			for x: float in cross.get(k, []):
				var xs: float = x if c[s] == k.x else 1.0 - x
				var key := _enode(o, cut, k, x)
				items.append([key, NG.dom_side(nc, s, xs), cut["nodes"][key]["pos"]])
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


# --- the faces ------------------------------------------------------------------------------------------------------

## The cut's segments made into faces: the edges split at their new points, the faces the cut crosses split along it,
## the faces beside it given the new points on their sides as corners.
static func _resolve(o: Dictionary, sel: Dictionary, cut: Dictionary) -> Dictionary:
	var nodes: Dictionary = cut["nodes"]
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	var elist := {}   # (every edge's new points: shares from its key's first point, ascending)
	var touched := {}
	for s: Array in (cut["segs"] as Dictionary).values():
		touched[int(s[0])] = true
		for key: String in [s[1], s[2]]:
			var nd: Dictionary = nodes[key]
			if str(nd["k"]) == "e":
				_add_x(elist, nd["e"], float(nd["x"]))
	for k: Vector2i in elist:
		for fi in (ef.get(k, PackedInt32Array()) as PackedInt32Array):
			touched[fi] = true
	return _build(o, sel, cut, elist, touched)


static func _add_x(elist: Dictionary, k: Vector2i, x: float) -> void:
	if not elist.has(k):
		elist[k] = []
	var l: Array = elist[k]
	for y in l:
		if absf(float(y) - x) < 1e-3:
			return
	l.append(x)
	l.sort()


## The cage made: the edges split at their new points, each touched face made into its new faces.
static func _build(o: Dictionary, sel: Dictionary, cut: Dictionary, elist: Dictionary, touched: Dictionary) -> Dictionary:
	var w := ECO.copy(o)
	var nq0 := ECO.face_count(o)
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
	var by := {}   # face -> its segments
	for s: Array in (cut["segs"] as Dictionary).values():
		if not by.has(int(s[0])):
			by[int(s[0])] = []
		(by[int(s[0])] as Array).append(s)
	var made := {}   # node key -> point
	var keys: Array = touched.keys()
	keys.sort()
	for fi: int in keys:
		var r := _face(o, w, fi, ids, elist, by.get(fi, []), made, cut)
		if r != "":
			return U.fail(o, sel, r)
	# (the old faces out: quads keep their indices, the old n-gons sit after the quads now in w)
	var gone := {}
	var nq := ECO.face_count(w)
	for fi: int in keys:
		gone[fi if fi < nq0 else nq + (fi - nq0)] = true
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
	if ECO.rings(w) == ECO.rings(o) and (w["p"] as PackedVector3Array).size() == (o["p"] as PackedVector3Array).size():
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


## Face fi (of `o`) made into its new faces in `w`: its ring (corners and the new points on its sides) cut by its
## segments `segs` into regions (knife_fill.arrange) - each a face of as many corners as it has; no segments: the ring
## alone (a face beside the cut, with new corners). "" - done; else why not.
static func _face(o: Dictionary, w: Dictionary, fi: int, ids: Dictionary, elist: Dictionary, segs: Array, made: Dictionary,
		cut: Dictionary) -> String:
	var c := ECO.ring(o, fi)
	var nc := c.size()
	var ring: Array = []   # [{uv, mask, pid}] counter-clockwise from corner 0
	var base: Array = []   # each corner's place in it
	var uvs := {}          # point -> its domain point on this face
	var mask := {}         # point -> the sides it's on (bits)
	for s in nc:
		var a := c[s]
		var k := ECO.ekey(a, c[(s + 1) % nc])
		var l: PackedInt32Array = ids.get(k, PackedInt32Array([k.x, k.y]))
		var xs: Array = [0.0]
		xs.append_array(elist.get(k, []))
		xs.append(1.0)
		if a != k.x:
			l = l.duplicate()
			l.reverse()
			xs = xs.map(func(x): return 1.0 - float(x))
			xs.reverse()
		base.append(ring.size())
		for q in l.size() - 1:
			var d := NG.dom_side(nc, s, float(xs[q]))
			var bits := (1 << s) | ((1 << ((s - 1 + nc) % nc)) if q == 0 else 0)
			ring.append({"uv": d, "mask": bits, "pid": l[q], "share": float(xs[q]), "side": s})
			uvs[l[q]] = d
			mask[l[q]] = bits
	var polys: Array = []   # [PackedInt32Array points]
	var inner_ids := {}
	if segs.is_empty():
		var one := PackedInt32Array()
		for r: Dictionary in ring:
			one.append(int(r["pid"]))
		polys.append(one)
	else:
		var R := ring.size()
		var inner: Array = []
		var local := {}
		var pairs: Array = []
		for sg: Array in segs:
			var pair: Array = []
			for kk: String in [sg[1], sg[2]]:
				var nd: Dictionary = cut["nodes"][kk]
				var id := -1
				match str(nd["k"]):
					"v":
						var j := Array(c).find(int(nd["i"]))
						if j >= 0:
							id = base[j]
					"e":
						var k: Vector2i = nd["e"]
						var s := _side_of(c, k)
						if s >= 0:
							var x: float = nd["x"]
							var xs := x if c[s] == k.x else 1.0 - x
							var bd := 1e9
							for r in R:
								if int(ring[r]["side"]) == s and absf(float(ring[r]["share"]) - xs) < bd:
									bd = absf(float(ring[r]["share"]) - xs)
									id = r
					"i":
						if not local.has(kk):
							local[kk] = R + inner.size()
							inner.append({"uv": nd["uv"], "key": kk})
						id = local[kk]
				if id < 0:
					return "Knife: refused - face %d: a cut point isn't on the face" % fi
				pair.append(id)
			pairs.append(pair)
		var ar := FILL.arrange(ring, inner, pairs)
		if ar.has("error"):
			return "Knife: refused - face %d: %s" % [fi, ar["error"]]
		var V: Array = ar["V"]
		var vkeys: Array = ar["keys"]
		var pid := {}
		for v in V.size():
			if v < R:
				pid[v] = int(ring[v]["pid"])
		for poly: Array in ar["regions"]:
			var one := PackedInt32Array()
			for v: int in poly:
				if not pid.has(v):
					var np := _add_pt(w, coons(o, fi, V[v]), c[0], c[0], 0.0)
					pid[v] = np
					uvs[np] = V[v]
					mask[np] = 0
					inner_ids[np] = true
					if str(vkeys[v]) != "":
						made[str(vkeys[v])] = np
				var q: int = pid[v]
				if one.is_empty() or (one[one.size() - 1] != q and one[0] != q):
					one.append(q)
			if one.size() >= 3:
				polys.append(one)
	# (the faces in, the face's own data on each; the new edges inside it along its surface)
	var slot := ECO.face_slot(o, fi)
	var fuv: Variant = o.get("fuv")
	var quad := fi < ECO.face_count(o)
	for one: PackedInt32Array in polys:
		var nf := ECO.add_poly(w, one, slot)
		if one.size() == 4 and quad:
			K._copy_fa(w, fi, nf)
			if fuv is PackedFloat32Array and (fuv as PackedFloat32Array).size() >= fi * 8 + 8:
				var src: PackedFloat32Array = fuv
				var cuv := [Vector2(src[fi * 8], src[fi * 8 + 1]), Vector2(src[fi * 8 + 2], src[fi * 8 + 3]),
					Vector2(src[fi * 8 + 4], src[fi * 8 + 5]), Vector2(src[fi * 8 + 6], src[fi * 8 + 7])]
				var dst: PackedFloat32Array = w["fuv"]
				for q in 4:
					var t: Vector2 = uvs[one[q]]
					var m: Vector2 = cuv[0] * ((1.0 - t.x) * (1.0 - t.y)) + cuv[1] * (t.x * (1.0 - t.y)) + cuv[2] * (t.x * t.y) + cuv[3] * ((1.0 - t.x) * t.y)
					dst[nf * 8 + q * 2] = m.x
					dst[nf * 8 + q * 2 + 1] = m.y
				w["fuv"] = dst
		for q in one.size():
			var x: int = one[q]
			var y: int = one[(q + 1) % one.size()]
			if int(mask.get(x, 0)) & int(mask.get(y, 0)):
				continue   # (on the face's side: the split edge, its shape kept)
			if ECO.ekey(x, y) in (w["e"] as Dictionary):
				continue   # (made already from the region on its other side)
			_inner_edge(o, w, fi, x, y, uvs[x], uvs[y])
	return ""


## Which side of ring `c` edge k is (-1: none).
static func _side_of(c: PackedInt32Array, k: Vector2i) -> int:
	for s in c.size():
		if ECO.ekey(c[s], c[(s + 1) % c.size()]) == k:
			return s
	return -1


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
